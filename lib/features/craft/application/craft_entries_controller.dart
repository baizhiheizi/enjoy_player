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
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_playback_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_tombstone_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_service_providers.dart';
import 'package:enjoy_player/features/craft/application/craft_sse_stream_runner.dart';
import 'package:enjoy_player/features/craft/application/craft_take_playback_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_take_store.dart';
import 'package:enjoy_player/features/craft/application/craft_target_locale.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/application/craft_voice_capture_coordinator.dart';

import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/domain/word_boundary_segmenter.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
export 'package:enjoy_player/features/craft/application/craft_voice_capture_coordinator.dart'
    show kCraftMaxVoiceDuration;

final _log = logNamed('craft.entries');

final craftEntriesStreamProvider = StreamProvider<List<CraftEntryModel>>((ref) {
  final dao = ref.watch(appDatabaseProvider).craftEntryDao;
  return dao.watchActiveEntries().map(
    (rows) => rows.map(CraftEntryModel.fromRow).toList(growable: false),
  );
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

class CraftEntriesController extends Notifier<CraftEntriesState> {
  /// Timer seam for the tombstone debounce; tests substitute a fake clock.
  Timer Function(Duration, void Function()) tombstoneTimerFactory = Timer.new;

  /// Timer seam for the maximum voice capture duration limit.
  Timer Function(Duration, void Function()) voiceCaptureLimitTimerFactory =
      Timer.new;

  CraftEntryPlaybackCoordinator? _playback;
  CraftSseStreamRunner? _streamRunner;
  CraftEntryTombstoneCoordinator? _tombstones;
  CraftTakeStore? _takes;
  CraftTakePlaybackCoordinator? _takePlayback;
  CraftVoiceCaptureCoordinator? _voiceCaptures;
  CraftMiniEchoCoordinator? _miniEcho;
  String? _lastAuthUserId;
  Map<String, CraftEntryModel> _knownEntries = const {};
  bool _voicesLoaded = false;

  void _applyStatePatch(
    CraftEntriesState Function(CraftEntriesState current) patch,
  ) {
    if (!ref.mounted) return;
    state = patch(state);
  }

  CraftTakeStore get _takeStore => _takes ??= CraftTakeStore(
    scope: CraftTakeScope(
      isMounted: () => ref.mounted,
      readCurrentUserId: _currentUserId,
      readDatabase: () => ref.read(appDatabaseProvider),
      hasPendingTombstoneTimer: (id) =>
          _tombstoneCoordinator.hasPendingTimer(id),
      recoverPendingTombstones: _recoverPendingTombstones,
    ),
  );

  CraftTakePlaybackCoordinator get _takePlaybackCoordinator =>
      _takePlayback ??= CraftTakePlaybackCoordinator(
        scope: CraftTakePlaybackScope(
          isMounted: () => ref.mounted,
          readCurrentUserId: _currentUserId,
          readState: () => state,
          updateState: _applyStatePatch,
          readPreviewPlayer: () => ref.read(recordingPreviewPlayerProvider),
          stopPlayback: stopPlayback,
          focusEntry: focusEntry,
          readKnownEntry: (id) => _knownEntries[id],
        ),
      );

  CraftVoiceCaptureCoordinator get _voiceCaptureCoordinator =>
      _voiceCaptures ??= CraftVoiceCaptureCoordinator(
        scope: CraftVoiceCaptureScope(
          isMounted: () => ref.mounted,
          readCurrentUserId: _currentUserId,
          readState: () => state,
          updateState: _applyStatePatch,
          publishCaptureAmplitude: _publishCaptureAmplitude,
          syncCaptureActive: _syncCaptureActive,
          newCaptureChannel: _newCaptureChannel,
          readTimerFactory: () => voiceCaptureLimitTimerFactory,
          stopPlayback: stopPlayback,
          stopTakePreview: () => _takePlaybackCoordinator.stop(),
          submitVoiceStream: _submitVoiceStream,
          isStoppingEcho: () => _miniEchoCoordinator.isStoppingEcho,
        ),
      );

  CraftMiniEchoCoordinator get _miniEchoCoordinator =>
      _miniEcho ??= CraftMiniEchoCoordinator(
        scope: CraftMiniEchoScope(
          isMounted: () => ref.mounted,
          readCurrentUserId: _currentUserId,
          readState: () => state,
          updateState: _applyStatePatch,
          syncCaptureActive: _syncCaptureActive,
          newCaptureChannel: _newCaptureChannel,
          stopPlayback: stopPlayback,
          stopTakePreview: () => _takePlaybackCoordinator.stop(),
          retainTake: _takeStore.retainEchoTake,
          readAssessmentService: () => ref.read(assessmentServiceProvider),
          readDatabase: () => ref.read(appDatabaseProvider),
          enqueueSync: (type, id, action) =>
              ref.read(syncEnqueueProvider)(type, id, action),
          focusEntry: focusEntry,
          readKnownEntry: (id) => _knownEntries[id],
          updateKnownEntry: (entry) =>
              _knownEntries = {..._knownEntries, entry.id: entry},
          isStoppingVoice: () => _voiceCaptureCoordinator.isStoppingVoice,
        ),
      );

  CraftSseStreamRunner get _sseRunner => _streamRunner ??= CraftSseStreamRunner(
    scope: CraftSseStreamScope(
      isMounted: () => ref.mounted,
      readCurrentUserId: _currentUserId,
      readState: () => state,
      updateState: _applyStatePatch,
      onStreamDone: _persistStreamDone,
    ),
  );

  CraftEntryTombstoneCoordinator get _tombstoneCoordinator =>
      _tombstones ??= CraftEntryTombstoneCoordinator(
        markTombstone: (id) =>
            ref.read(appDatabaseProvider).craftEntryDao.markTombstone(id),
        restoreTombstone: (id) =>
            ref.read(appDatabaseProvider).craftEntryDao.restoreTombstone(id),
        enqueueDelete: (id) async {
          if (!ref.mounted) return;
          await ref.read(syncEnqueueProvider)(
            SyncEntityType.craftEntry,
            id,
            SyncAction.delete,
          );
        },
        timerFactory: (duration, callback) =>
            tombstoneTimerFactory(duration, callback),
        onDeleteFinalized: _takeStore.deleteRetainedTakeFile,
      );

  CraftCaptureSession _newCaptureChannel() => CraftCaptureSession(
    micFactory: ref.read(micCaptureSessionFactoryProvider),
    resolveDevice: () =>
        ref.read(recordingInputDeviceCtrlProvider).valueOrNull?.selectedDevice,
  );

  CraftEntryPlaybackCoordinator get _playbackCoordinator =>
      _playback ??= CraftEntryPlaybackCoordinator(scope: _playbackScope());

  CraftPlaybackScope _playbackScope() => CraftPlaybackScope(
    isMounted: () => ref.mounted,
    readSelectedVoiceId: () => state.selectedVoiceId,
    readActiveVoice: () => state.activeVoice,
    readPlayingEntryId: () => state.playingEntryId,
    readPlayingSpeed: () => state.playingSpeed,
    updateState: _applyStatePatch,
    readEntriesApi: () => ref.read(craftEntriesApiProvider),
    readAudioCache: () => ref.read(craftAudioCacheProvider),
    readEngineFactory: () => ref.read(craftCardAudioEngineFactoryProvider),
    readDatabase: () => ref.read(appDatabaseProvider),
    enqueueSync: (type, id, action) =>
        ref.read(syncEnqueueProvider)(type, id, action),
    readAlignEntry: () => ref.read(craftEntryAlignmentRunnerProvider),
    beforePlay: () => _takePlaybackCoordinator.stop(),
  );

  @override
  CraftEntriesState build() {
    final prefs = ref.read(appPreferencesCtrlProvider).valueOrNull;
    final initialLearn = canonicalCraftTargetLocale(
      prefs?.effectiveLearningLanguage ?? 'en',
    );
    _lastAuthUserId = _currentUserId();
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
    ref.listen(authCtrlProvider, (previous, next) {
      final nextAuth = next.valueOrNull;
      final nextUserId = nextAuth is AuthSignedIn ? nextAuth.profile.id : null;
      if (nextUserId != _lastAuthUserId) {
        _lastAuthUserId = nextUserId;
        _voicesLoaded = false;
        _voiceCaptureCoordinator.handleAccountSwitch();
        unawaited(_sseRunner.cancel());
        if (nextUserId == null) {
          _knownEntries = const {};
        }
        state = state.copyWith(
          echoFeedbackByEntry: const {},
          isRoutingLongText: false,
          clearStreamingEntry: true,
          clearStreamingStatus: true,
          clearFocusedEntryId: nextUserId == null,
        );
        unawaited(stopAllPlayback());
        if (state.isCapturing ||
            state.isStartingCapture ||
            _voiceCaptureCoordinator.hasCappedOrInFlightStop) {
          unawaited(cancelCapture());
        }
        final activeEchoId =
            state.recordingEchoEntryId ?? state.startingEchoEntryId;
        if (activeEchoId != null) {
          unawaited(cancelMiniEcho(activeEchoId));
        }
      }
      if (nextUserId != null) {
        unawaited(_takeStore.sweepOrphanedTakes());
        if (!_voicesLoaded) {
          unawaited(loadVoices());
        }
      }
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

  void _syncCaptureActive() {
    if (!ref.mounted) {
      _publishCapturing(false);
      return;
    }
    _publishCapturing(
      state.isCapturing ||
          state.isStartingCapture ||
          _voiceCaptureCoordinator.isStoppingVoice ||
          state.recordingEchoEntryId != null ||
          state.startingEchoEntryId != null ||
          _miniEchoCoordinator.isStoppingEcho,
    );
  }

  String? _currentUserId() {
    final auth = ref.read(authCtrlProvider).valueOrNull;
    return auth is AuthSignedIn ? auth.profile.id : null;
  }

  Future<void> _recoverPendingTombstones(String userId, AppDatabase db) async {
    final pending = await db.craftEntryDao.listPendingTombstones();
    for (final row in pending) {
      if (_tombstoneCoordinator.hasPendingTimer(row.id)) continue;
      if (!ref.mounted || _currentUserId() != userId) return;
      _takeStore.clearPendingDelete(row.id);
      final takePath = row.lastTakePath;
      if (takePath != null && takePath.isNotEmpty) {
        await deleteFileIfExists(takePath, log: _log);
        await db.craftEntryDao.clearRetainedTake(row.id);
      }
      if (row.syncStatus == 'pending' &&
          ref.mounted &&
          _currentUserId() == userId) {
        await ref.read(syncEnqueueProvider)(
          SyncEntityType.craftEntry,
          row.id,
          SyncAction.delete,
        );
      }
    }
  }

  void focusEntry(String entryId) {
    if (state.focusedEntryId == entryId) return;
    state = state.copyWith(focusedEntryId: entryId);
  }

  CraftEntryModel? cachedEntry(String entryId) => _knownEntries[entryId];

  Future<CraftEntryModel?> resolveEntry(String entryId) async {
    final cached = _knownEntries[entryId];
    if (cached != null) return cached;
    final row = await ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .getById(entryId);
    if (row == null || row.deletedAt != null) return null;
    final model = CraftEntryModel.fromRow(row);
    _knownEntries = {..._knownEntries, entryId: model};
    return model;
  }

  bool hasTakeFor(String entryId) {
    final live = state.echoFeedbackByEntry[entryId]?.takePath;
    if (live != null && live.isNotEmpty) return true;
    final stored = _knownEntries[entryId]?.lastTakePath;
    return stored != null && stored.isNotEmpty;
  }

  bool hasViewableAssessmentFor(String entryId) {
    final entry = _knownEntries[entryId];
    if (entry == null) return false;
    if (miniEchoFeedbackFor(state, entry)?.detail != null) return true;
    if (!hasTakeFor(entryId)) return false;
    final storedVariant = entry.lastAssessmentVariant;
    return storedVariant == null || storedVariant == entry.activeVariant;
  }

  Future<void> _disposeResources() async {
    _publishCapturing(false);
    await _takePlaybackCoordinator.dispose();
    await _sseRunner.cancel();
    await _voiceCaptureCoordinator.dispose();
    await _miniEchoCoordinator.dispose();
    await _playback?.dispose();
    _tombstones?.dispose();
    _tombstones = null;
  }

  Future<void> _hydrateAndLoadVoices() async {
    if (!ref.mounted) return;
    final prefs = await ref.read(craftPreferencesCtrlProvider.notifier).load();
    if (!ref.mounted) return;
    final base = craftBaseLanguage(state.targetLanguage);
    final savedVoice = prefs.voices[base];
    state = state.copyWith(
      selectedVoiceId: (savedVoice != null && state.selectedVoiceId == null)
          ? savedVoice
          : null,
      showIpa: prefs.showIpa,
    );
    unawaited(_takeStore.sweepOrphanedTakes());
    await loadVoices();
  }

  Future<void> toggleShowIpa() async {
    final next = !state.showIpa;
    state = state.copyWith(showIpa: next);
    await ref.read(craftPreferencesCtrlProvider.notifier).setShowIpa(next);
  }

  Future<void> loadVoices({bool force = false}) async {
    if (_voicesLoaded && !force) return;
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) return;
    _voicesLoaded = true;
    try {
      final catalog = await ref
          .read(craftAiApiProvider)
          .fetchVoices(targetLanguage: state.targetLanguage);
      if (!ref.mounted || catalog.voices.isEmpty) return;
      final currentVoice = state.selectedVoiceId;
      final hasCurrent =
          currentVoice != null &&
          catalog.voices.any((v) => v.id == currentVoice);
      state = state.copyWith(
        voices: catalog.voices,
        proUnlocked: catalog.proUnlocked,
        targetLanguage: catalog.canonicalLocale ?? state.targetLanguage,
        selectedVoiceId: hasCurrent
            ? currentVoice
            : (catalog.defaultVoice ?? catalog.voices.first.id),
      );
    } on Object catch (e, st) {
      _log.fine('fetchVoices skipped/failed: $e', e, st);
    }
  }

  void setTargetLanguage(String locale) {
    final canonical = canonicalCraftTargetLocale(locale);
    if (canonical == state.targetLanguage) return;
    _voicesLoaded = false;
    state = state.copyWith(
      targetLanguage: canonical,
      clearSelectedVoice: true,
      clearFailure: true,
    );
    unawaited(loadVoices(force: true));
  }

  void setSelectedVoice(String voiceId) {
    state = state.copyWith(selectedVoiceId: voiceId, clearFailure: true);
    unawaited(
      ref
          .read(craftPreferencesCtrlProvider.notifier)
          .setVoice(craftBaseLanguage(state.targetLanguage), voiceId),
    );
  }

  void clearFailure() {
    state = state.copyWith(clearFailure: true);
  }

  Future<String?> submitText(String rawText) async {
    final normalized = normalizeCraftText(rawText);
    if (!meetsCraftMinTextLength(normalized)) return null;

    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) {
      state = state.copyWith(failure: const CraftSignInRequiredFailure());
      return null;
    }

    if (isCraftLongText(normalized)) {
      return _routeLongTextToLibrary(normalized, auth.profile.id);
    }

    final nativeLang = ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    await _sseRunner.run(
      inputKind: CraftInputKind.text,
      initialSourceText: normalized,
      originatingUserId: auth.profile.id,
      streamFactory: () => ref
          .read(craftAiApiProvider)
          .streamCraftText(
            text: normalized,
            targetLanguage: state.targetLanguage,
            nativeLanguage: nativeLang,
            voice: state.selectedVoiceId,
          ),
    );
    return null;
  }

  Future<String?> _routeLongTextToLibrary(String text, String userId) async {
    state = state.copyWith(isRoutingLongText: true, clearFailure: true);
    try {
      final truncated = text.length > craftMaxTextLength
          ? text.substring(0, craftMaxTextLength)
          : text;
      final synth = await ref
          .read(craftSynthesizerProvider)
          .synthesize(
            text: truncated,
            language: state.targetLanguage,
            voice: state.selectedVoiceId,
          );
      if (!ref.mounted || _currentUserId() != userId) return null;
      final timelineJson030 = await buildCraftPrimaryTimelineJsonGated(
        synth.wordBoundaries,
        language: state.targetLanguage,
      );
      if (!ref.mounted || _currentUserId() != userId) return null;
      final enriched = await ref
          .read(craftTimelineEnricherProvider)
          .enrich(
            timelineJson: timelineJson030,
            audioBytes: synth.audioBytes,
            language: state.targetLanguage,
          );
      if (!ref.mounted || _currentUserId() != userId) return null;
      final mediaId = await ref
          .read(craftLibraryRepositoryProvider)
          .importCraftedFromText(
            audioBytes: synth.audioBytes,
            audioFormat: synth.format,
            learningLanguage: state.targetLanguage,
            text: truncated,
            normalizedText: truncated,
            primaryTimelineJson: enriched,
            voice: state.selectedVoiceId,
            sourceFlag: 'craft-direct',
            signedInUserId: userId,
          );
      if (!ref.mounted || _currentUserId() != userId) return null;
      state = state.copyWith(isRoutingLongText: false);
      return mediaId;
    } on Object catch (e, st) {
      _log.warning('long-text library route failed: $e', e, st);
      if (ref.mounted && _currentUserId() == userId) {
        state = state.copyWith(
          isRoutingLongText: false,
          failure: mapCraftFailure(e, isVoice: false),
        );
      }
      return null;
    }
  }

  Future<void> startVoiceCapture() => _voiceCaptureCoordinator.start();

  Future<void> stopAndSubmitVoice() => _voiceCaptureCoordinator.stopAndSubmit();

  Future<void> cancelCapture() => _voiceCaptureCoordinator.cancel();

  Future<void> _submitVoiceStream(
    String audioPath,
    String originatingUserId,
  ) async {
    final nativeLang = ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    await _sseRunner.run(
      inputKind: CraftInputKind.voice,
      initialSourceText: '...',
      originatingUserId: originatingUserId,
      streamFactory: () => ref
          .read(craftAiApiProvider)
          .streamCraftVoice(
            audioFilePath: audioPath,
            audioFilename: p.basename(audioPath),
            targetLanguage: state.targetLanguage,
            nativeLanguage: nativeLang,
            voice: state.selectedVoiceId,
          ),
    );
  }

  Future<void> _persistStreamDone(CraftEntryModel entry, String ownerId) async {
    await ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .insertRow(entry.toRow(serverUpdatedAt: entry.updatedAt));
    if (!ref.mounted || _currentUserId() != ownerId) return;
    _knownEntries = {..._knownEntries, entry.id: entry};
    state = state.copyWith(
      clearStreamingEntry: true,
      clearStreamingStatus: true,
      focusedEntryId: entry.id,
    );
    unawaited(_playbackCoordinator.playEntryAudioAndAlign(entry, speed: 1.0));
  }

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    focusEntry(entry.id);
    await _takePlaybackCoordinator.stop();
    await _playbackCoordinator.togglePlay(
      entry,
      variant: variant,
      speed: speed,
    );
  }

  Future<void> stopPlayback() => _playbackCoordinator.stopPlayback();

  Future<void> stopAllPlayback() async {
    await _takePlaybackCoordinator.stop();
    await stopPlayback();
  }

  Future<void> switchVariant(
    CraftEntryModel entry,
    CraftVariant variant,
  ) async {
    focusEntry(entry.id);
    await _playbackCoordinator.switchVariant(entry, variant);
    final current = _knownEntries[entry.id] ?? entry;
    _knownEntries = {
      ..._knownEntries,
      entry.id: current.copyWith(activeVariant: variant),
    };
  }

  Future<void> startMiniEcho(CraftEntryModel entry) =>
      _miniEchoCoordinator.start(entry);

  Future<void> cancelMiniEcho(String entryId) =>
      _miniEchoCoordinator.cancel(entryId);

  Future<CraftMiniEchoFeedback?> stopMiniEchoAndAssess(CraftEntryModel entry) =>
      _miniEchoCoordinator.stopAndAssess(entry);

  Future<CraftMiniEchoFeedback?> assessRetainedTake(CraftEntryModel entry) =>
      _miniEchoCoordinator.assessRetained(entry);

  Future<void> stopTakePlayback() => _takePlaybackCoordinator.stop();

  Future<void> toggleTakePlayback(CraftEntryModel entry) =>
      _takePlaybackCoordinator.toggle(entry);

  Future<void> toggleFocusedPlay() async {
    final entryId = state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !ref.mounted) return;
    if (state.playingEntryId == entry.id) {
      await stopPlayback();
      return;
    }
    await togglePlay(entry, speed: 1.0);
  }

  Future<void> toggleFocusedMiniEcho() async {
    final entryId = state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !ref.mounted) return;
    if (state.startingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
      return;
    }
    if (state.recordingEchoEntryId == entry.id) {
      await stopMiniEchoAndAssess(entry);
      return;
    }
    await startMiniEcho(entry);
  }

  Future<void> toggleFocusedTakePlayback() async {
    final entryId = state.effectiveFocusedEntryId;
    if (entryId == null) return;
    final entry = await resolveEntry(entryId);
    if (entry == null || !ref.mounted) return;
    await toggleTakePlayback(entry);
  }

  Future<bool> saveHighlightChunk(
    CraftEntryModel entry,
    CraftHighlight highlight,
  ) async {
    focusEntry(entry.id);
    final nativeLang =
        ref
            .read(appPreferencesCtrlProvider)
            .valueOrNull
            ?.effectiveNativeLanguage ??
        'en';
    try {
      await ref
          .read(vocabularyRepositoryProvider)
          .addWord(
            word: highlight.phrase,
            language: canonicalMediaLanguageTag(nativeLang),
            targetLanguage: canonicalMediaLanguageTag(entry.targetLanguage),
          );
      return true;
    } on Object catch (e, st) {
      _log.warning('saveHighlightChunk failed: $e', e, st);
      return false;
    }
  }

  Future<bool> updateSourceAndReRewrite(
    CraftEntryModel entry,
    String newSourceText,
  ) async {
    final normalized = normalizeCraftText(newSourceText);
    if (!meetsCraftMinTextLength(normalized)) return false;
    final originatingUserId = _currentUserId();
    if (originatingUserId == null) return false;
    try {
      final json = await ref.read(craftEntriesApiProvider).update(entry.id, {
        'sourceText': normalized,
        'reRewrite': true,
      });
      if (!ref.mounted || _currentUserId() != originatingUserId) return false;
      final refreshed = CraftEntryModel.fromWireJson(json);
      await ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateRow(refreshed.toRow(serverUpdatedAt: refreshed.updatedAt));
      if (!ref.mounted || _currentUserId() != originatingUserId) return false;
      _knownEntries = {..._knownEntries, refreshed.id: refreshed};
      focusEntry(refreshed.id);
      if (state.playingTakeEntryId == refreshed.id) {
        await _takePlaybackCoordinator.stop();
        if (!ref.mounted || _currentUserId() != originatingUserId) return false;
      }
      unawaited(
        _takeStore.deleteRetainedTake(
          entry,
          feedbackTakePath: state.echoFeedbackByEntry[entry.id]?.takePath,
        ),
      );
      if (!ref.mounted || _currentUserId() != originatingUserId) return false;
      state = state.copyWith(
        echoFeedbackByEntry: {...state.echoFeedbackByEntry}
          ..remove(refreshed.id),
      );
      unawaited(
        _playbackCoordinator.playEntryAudioAndAlign(refreshed, speed: 1.0),
      );
      return true;
    } on Object catch (e, st) {
      _log.warning('updateSourceAndReRewrite failed: $e', e, st);
      if (ref.mounted && _currentUserId() == originatingUserId) {
        state = state.copyWith(failure: mapCraftFailure(e, isVoice: false));
      }
      return false;
    }
  }

  Future<void> softDeleteEntry(CraftEntryModel entry) async {
    if (state.playingEntryId == entry.id) {
      await stopPlayback();
    }
    if (state.playingTakeEntryId == entry.id) {
      await _takePlaybackCoordinator.stop();
    }
    if (state.recordingEchoEntryId == entry.id ||
        state.startingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
    }
    final takePathToDelete =
        entry.lastTakePath ??
        state.echoFeedbackByEntry[entry.id]?.takePath ??
        _knownEntries[entry.id]?.lastTakePath;
    _takeStore.recordPendingDelete(
      entry.id,
      userId: _currentUserId(),
      takePath: takePathToDelete,
    );
    _knownEntries = {..._knownEntries}..remove(entry.id);
    if (ref.mounted) {
      state = state.copyWith(
        echoFeedbackByEntry: {...state.echoFeedbackByEntry}..remove(entry.id),
        clearFocusedEntryId: state.focusedEntryId == entry.id,
      );
    }
    await _tombstoneCoordinator.softDelete(entry.id);
  }

  Future<void> undoDelete(String entryId) {
    _takeStore.clearPendingDelete(entryId);
    return _tombstoneCoordinator.undo(entryId);
  }

  Future<void> startDailyEcho() async {
    final todayRows = await ref
        .read(appDatabaseProvider)
        .craftEntryDao
        .listTodayActiveEntries();
    if (!ref.mounted || todayRows.isEmpty) return;
    final entries = todayRows.map(CraftEntryModel.fromRow).toList();
    state = state.copyWith(
      dailyEchoIds: entries.map((e) => e.id).toList(growable: false),
      dailyEchoIndex: 0,
      focusedEntryId: entries.first.id,
    );
    await _takePlaybackCoordinator.stop();
    await _playbackCoordinator.playEntryAudioAndAlign(
      entries.first,
      speed: 1.0,
    );
  }

  Future<void> nextDailyEcho(List<CraftEntryModel> visibleEntries) async {
    if (!state.isDailyEchoActive) return;
    final next = state.dailyEchoIndex + 1;
    if (next >= state.dailyEchoIds.length) {
      stopDailyEcho();
      return;
    }
    state = state.copyWith(dailyEchoIndex: next);
    final nextId = state.dailyEchoIds[next];
    focusEntry(nextId);
    for (final entry in visibleEntries) {
      if (entry.id == nextId) {
        await _takePlaybackCoordinator.stop();
        await _playbackCoordinator.playEntryAudioAndAlign(entry, speed: 1.0);
        return;
      }
    }
  }

  void stopDailyEcho() {
    state = state.copyWith(dailyEchoIds: const [], dailyEchoIndex: 0);
  }
}
