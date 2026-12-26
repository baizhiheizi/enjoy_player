/// Craft 2.0 single-screen state controller: streaming, playback, alignment, Mini-Echo, sync.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_arbiter.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_playback_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_tombstone_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_service.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_service_providers.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/application/craft_sse_stream_runner.dart';
import 'package:enjoy_player/features/craft/application/craft_target_locale.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';

import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/domain/craft_sentence_splitter.dart';
import 'package:enjoy_player/features/craft/domain/word_boundary_segmenter.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';

export 'package:enjoy_player/features/craft/application/craft_capture_coordinator.dart'
    show kCraftMaxVoiceDuration;

part 'craft_entries_controller_actions.dart';
part 'craft_entries_controller_lifecycle.dart';

final _log = logNamed('craft.entries');

final craftEntriesStreamProvider = StreamProvider<List<CraftEntryModel>>((ref) {
  final dao = ref.watch(appDatabaseProvider).craftEntryDao;
  return dao
      .watchActiveEntries()
      .map((rows) => rows.map(CraftEntryModel.fromRow).toList(growable: false))
      .distinctBy(listEquals);
});

final craftEntriesControllerProvider =
    NotifierProvider<CraftEntriesController, CraftEntriesState>(
      CraftEntriesController.new,
    );

final ValueNotifier<bool> craftCaptureActive = ValueNotifier<bool>(false);

/// Live voice-capture amplitude in dBFS, forwarded at 10 Hz by the mic.
///
/// Deliberately NOT part of [CraftEntriesState]: every tick used to replace
/// the whole state, rebuild CraftScreen, and re-build every feed card just
/// to move the dock meter. Only the meter widgets listen to this.
final ValueNotifier<double> craftCaptureAmplitudeDb = ValueNotifier<double>(
  -60,
);

final class _ControllerSessionEnv implements CraftSessionEnv {
  _ControllerSessionEnv(this._controller);

  final CraftEntriesController _controller;

  @override
  int get accountEpoch =>
      _controller._ref.read(accountSessionCtrlProvider).epoch;
  @override
  bool get isMounted => _controller._ref.mounted;

  @override
  String? get currentUserId => _controller._currentUserId();

  @override
  AppDatabase readDatabase() => _controller._ref.read(appDatabaseProvider);

  @override
  void patchState(CraftEntriesState Function(CraftEntriesState current) patch) {
    _controller._applyStatePatch(patch);
  }

  @override
  Future<void> enqueueSync(
    SyncEntityType type,
    String id,
    SyncAction action,
  ) async {
    if (!_controller._ref.mounted) return;
    await _controller._ref.read(syncEnqueueProvider)(type, id, action);
  }
}

class CraftEntriesController extends Notifier<CraftEntriesState> {
  /// Timer seam for the tombstone debounce; tests substitute a fake clock.
  Timer Function(Duration, void Function()) tombstoneTimerFactory = Timer.new;

  /// Timer seam for the maximum voice capture duration limit.
  Timer Function(Duration, void Function()) voiceCaptureLimitTimerFactory =
      Timer.new;

  /// Export seam for handing a cached Craft MP3 to the platform share/save UI.
  Future<FileShareOutcome> Function({
    required String sourcePath,
    required String fileName,
    required String mimeType,
    String? dialogTitle,
  })
  saveOrShareFileFn = saveOrShareFile;

  late final CraftSessionEnv _sessionEnv = _ControllerSessionEnv(this);
  CraftEntryPlaybackCoordinator? _playback;
  CraftSseStreamRunner? _streamRunner;
  CraftEntryTombstoneCoordinator? _tombstones;
  CraftCaptureCoordinator? _capture;
  CraftMiniEchoService? _miniEcho;
  Map<String, CraftEntryModel> _knownEntries = const {};
  bool _voicesLoaded = false;

  Ref get _ref => ref;

  CraftEntriesState get _state => state;

  void _setState(CraftEntriesState next) {
    state = next;
  }

  void _applyStatePatch(
    CraftEntriesState Function(CraftEntriesState current) patch,
  ) {
    if (!ref.mounted) return;
    state = patch(state);
  }

  late final _audio = CraftAudioArbiter(
    state: () => _state,
    pausedId: () => pausedEntryId,
    stopCard: stopPlayback,
    stopTake: stopTakePlayback,
    capturing: () => _capture?.isBusy ?? false,
  );
  CraftCaptureCoordinator get _captureCoordinator =>
      _capture ??= CraftCaptureCoordinator(
        env: _sessionEnv,
        newCaptureChannel: _newCaptureChannel,
        beforeCapture: _audio.beforeCapture,
        publishAmplitude: _publishCaptureAmplitude,
        publishCaptureActive: _publishCapturing,
        focusEntry: focusEntry,
        readTimerFactory: () => voiceCaptureLimitTimerFactory,
        isAssessmentBusy: () => _miniEcho?.isAssessing ?? false,
      );

  CraftMiniEchoService get _miniEchoService =>
      _miniEcho ??= CraftMiniEchoService(
        env: _sessionEnv,
        readPreviewPlayer: () => _ref.read(recordingPreviewPlayerProvider),
        readAssessmentService: () => _ref.read(assessmentServiceProvider),
        beforePreview: _audio.beforePreview,
        focusEntry: focusEntry,
        readKnownEntry: (id) => _knownEntries[id],
        updateKnownEntry: (entry) =>
            _knownEntries = {..._knownEntries, entry.id: entry},
        isCaptureBusy: () => _capture?.isBusy ?? false,
        hasPendingTombstoneTimer: (id) =>
            _tombstoneCoordinator.hasPendingTimer(id),
        recoverPendingTombstones: _recoverPendingTombstones,
      );

  CraftSseStreamRunner get _sseRunner => _streamRunner ??= CraftSseStreamRunner(
    env: _sessionEnv,
    onStreamDone: _persistStreamDone,
  );

  CraftEntryTombstoneCoordinator get _tombstoneCoordinator =>
      _tombstones ??= CraftEntryTombstoneCoordinator(
        markTombstone: (id) =>
            _ref.read(appDatabaseProvider).craftEntryDao.markTombstone(id),
        restoreTombstone: (id) =>
            _ref.read(appDatabaseProvider).craftEntryDao.restoreTombstone(id),
        enqueueDelete: (id) => _sessionEnv.enqueueSync(
          SyncEntityType.craftEntry,
          id,
          SyncAction.delete,
        ),
        timerFactory: (duration, callback) =>
            tombstoneTimerFactory(duration, callback),
        onDeleteFinalized: (id) => _miniEchoService.deleteRetainedTakeFile(id),
      );

  CraftEntryPlaybackCoordinator get _playbackCoordinator =>
      _playback ??= CraftEntryPlaybackCoordinator(
        env: _sessionEnv,
        readEntriesApi: () => _ref.read(craftEntriesApiProvider),
        readAudioCache: () => _ref.read(craftAudioCacheProvider),
        readEngineFactory: () => _ref.read(craftCardAudioEngineFactoryProvider),
        readAlignEntry: () => _ref.read(craftEntryAlignmentRunnerProvider),
        beforePlay: _audio.beforeCard,
      );

  CraftCaptureSession _newCaptureChannel() => CraftCaptureSession(
    micFactory: _ref.read(micCaptureSessionFactoryProvider),
    resolveDevice: () =>
        _ref.read(recordingInputDeviceCtrlProvider).valueOrNull?.selectedDevice,
  );

  @override
  CraftEntriesState build() {
    final prefs = ref.read(appPreferencesCtrlProvider).valueOrNull;
    final initialLearn = canonicalCraftTargetLocale(
      prefs?.effectiveLearningLanguage ?? 'en',
    );
    ref.onDispose(_disposeResources);
    ref.listen(craftEntriesStreamProvider, (_, next) {
      final entries = next.valueOrNull;
      if (entries == null || !ref.mounted) return;
      _knownEntries = {for (final e in entries) e.id: e};
      final focusedId = state.focusedEntryId;
      if (entries.isEmpty) {
        if (focusedId != null) {
          state = state.copyWith(clearFocusedEntryId: true);
        }
      } else if (focusedId == null || !_knownEntries.containsKey(focusedId)) {
        state = state.copyWith(focusedEntryId: entries.first.id);
      }
    });
    ref.listen(authCtrlProvider, (_, next) {
      if (next.valueOrNull is AuthSignedIn) {
        unawaited(
          Future<void>.microtask(() async {
            if (ref.mounted) await _miniEchoService.sweepOrphanedTakes();
          }),
        );
      }
    });
    ref.listen(accountSessionCtrlProvider, (_, next) {
      _handleAuthUpdate(next.userId);
    });
    unawaited(Future<void>.microtask(_hydrateAndLoadVoices));
    return CraftEntriesState(targetLanguage: initialLearn);
  }

  void _publishCapturing(bool capturing) {
    if (craftCaptureActive.value == capturing) return;
    craftCaptureActive.value = capturing;
  }

  void _publishCaptureAmplitude(double db) {
    if (craftCaptureAmplitudeDb.value == db) return;
    craftCaptureAmplitudeDb.value = db;
  }

  String? _currentUserId() => ref.read(accountSessionCtrlProvider).userId;
  Future<void> _disposeResources() async {
    _publishCapturing(false);
    await _miniEcho?.dispose();
    await _streamRunner?.cancel();
    await _capture?.dispose();
    await _playback?.dispose();
    _tombstones?.dispose();
    _tombstones = null;
  }

  void focusEntry(String entryId) {
    if (state.focusedEntryId == entryId) return;
    state = state.copyWith(focusedEntryId: entryId);
  }

  Future<CraftEntryModel?> resolveEntry(String entryId) =>
      _resolveEntryImpl(entryId);

  bool hasTakeFor(String entryId) => _hasTakeForImpl(entryId);

  bool hasViewableAssessmentFor(String entryId) =>
      _hasViewableAssessmentForImpl(entryId);

  Future<void> toggleShowIpa() => _toggleShowIpaImpl();

  Future<void> loadVoices({bool force = false}) =>
      _loadVoicesImpl(force: force);

  void setTargetLanguage(String locale) => _setTargetLanguageImpl(locale);

  void setSelectedVoice(String voiceId) => _setSelectedVoiceImpl(voiceId);

  void clearFailure() {
    state = state.copyWith(clearFailure: true);
  }

  Future<String?> submitText(String rawText) => _submitTextImpl(rawText);

  Future<void> startVoiceCapture() async {
    if (!_state.voiceBlocked) await _captureCoordinator.startVoice();
  }

  Future<void> stopAndSubmitVoice() =>
      _captureCoordinator.stopAndSubmitVoice(_submitVoiceStream);

  Future<void> cancelCapture() => _captureCoordinator.cancelVoice();

  Future<void> cancelActiveCapture() => _captureCoordinator.cancelActive();

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) => _togglePlayImpl(entry, variant: variant, speed: speed);

  String? get pausedEntryId => _playback?.pausedEntryId;

  Future<void> playFromOffset(
    CraftEntryModel entry,
    Duration offset, {
    CraftVariant? variant,
    double? speed,
  }) => _playFromOffsetImpl(
    entry,
    offset,
    variant: variant,
    speed: speed ?? _audio.continuationSpeed(entry.id),
  );

  Future<String?> saveEntryToLibrary(CraftEntryModel entry) =>
      _saveEntryToLibraryImpl(entry);

  Future<FileShareOutcome> exportEntryAudio(CraftEntryModel entry) =>
      _exportEntryAudioImpl(entry);

  Future<void> stopPlayback() =>
      _playback?.stopPlayback() ?? Future<void>.value();

  Future<void> stopAllPlayback() async {
    await stopTakePlayback();
    await stopPlayback();
  }

  Future<void> switchVariant(CraftEntryModel entry, CraftVariant variant) =>
      _switchVariantImpl(entry, variant);

  Future<void> startMiniEcho(CraftEntryModel entry) async {
    if (_state.canToggleEcho(entry.id)) {
      await _captureCoordinator.startEcho(entry);
    }
  }

  Future<void> toggleMiniEcho(CraftEntryModel entry) async {
    if (!_state.canToggleEcho(entry.id)) return;
    if (_state.startingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
    } else if (_state.recordingEchoEntryId == entry.id) {
      await stopMiniEchoAndAssess(entry);
    } else {
      await startMiniEcho(entry);
    }
  }

  Future<void> cancelMiniEcho(String entryId) =>
      _captureCoordinator.cancelEcho(entryId);

  Future<CraftMiniEchoFeedback?> stopMiniEchoAndAssess(CraftEntryModel entry) =>
      _miniEchoService.stopAndAssess(
        entry,
        isRecordingEntry: () => _captureCoordinator.isRecordingEcho(entry.id),
        stopCapture: () => _captureCoordinator.stopEcho(entry),
      );

  Future<CraftMiniEchoFeedback?> assessRetainedTake(CraftEntryModel entry) =>
      _miniEchoService.assessRetained(entry);

  Future<void> stopTakePlayback() =>
      _miniEcho?.stopTakePreview() ?? Future<void>.value();

  Future<void> toggleTakePlayback(CraftEntryModel entry) async {
    if (_state.canPreviewTake && !(_capture?.isBusy ?? false)) {
      await _miniEchoService.toggleTakePreview(entry);
    }
  }

  Future<void> toggleFocusedPlay() => _toggleFocusedPlayImpl();

  Future<void> toggleFocusedMiniEcho() => _toggleFocusedMiniEchoImpl();

  Future<void> toggleFocusedTakePlayback() => _toggleFocusedTakePlaybackImpl();

  void requestFocusedAssessment() {
    state = state.copyWith(
      assessmentRequestTick: state.assessmentRequestTick + 1,
    );
  }

  Future<bool> saveHighlightChunk(
    CraftEntryModel entry,
    CraftHighlight highlight,
  ) => _saveHighlightChunkImpl(entry, highlight);

  Future<bool> updateSourceAndReRewrite(
    CraftEntryModel entry,
    String newSourceText,
  ) => _updateSourceAndReRewriteImpl(entry, newSourceText);

  Future<void> softDeleteEntry(CraftEntryModel entry) =>
      _softDeleteEntryImpl(entry);

  Future<void> undoDelete(String entryId) {
    _miniEchoService.clearPendingDelete(entryId);
    return _tombstoneCoordinator.undo(entryId);
  }

  Future<void> startDailyEcho() => _startDailyEchoImpl();

  Future<void> nextDailyEcho(List<CraftEntryModel> visibleEntries) =>
      _nextDailyEchoImpl(visibleEntries);

  void stopDailyEcho() {
    state = state.copyWith(dailyEchoIds: const [], dailyEchoIndex: 0);
  }
}
