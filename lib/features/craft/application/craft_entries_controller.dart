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
import 'package:enjoy_player/core/utils/stream_distinct.dart';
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

part 'craft_entries_controller_actions.dart';
part 'craft_entries_controller_coordinators.dart';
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
    ref.listen(authCtrlProvider, (_, next) {
      _handleAuthUpdate(next.valueOrNull);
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

  void focusEntry(String entryId) {
    if (state.focusedEntryId == entryId) return;
    state = state.copyWith(focusedEntryId: entryId);
  }

  CraftEntryModel? cachedEntry(String entryId) => _knownEntries[entryId];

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

  Future<void> startVoiceCapture() => _voiceCaptureCoordinator.start();

  Future<void> stopAndSubmitVoice() => _voiceCaptureCoordinator.stopAndSubmit();

  Future<void> cancelCapture() => _voiceCaptureCoordinator.cancel();

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) => _togglePlayImpl(entry, variant: variant, speed: speed);

  Future<void> stopPlayback() => _playbackCoordinator.stopPlayback();

  Future<void> stopAllPlayback() async {
    await _takePlaybackCoordinator.stop();
    await stopPlayback();
  }

  Future<void> switchVariant(CraftEntryModel entry, CraftVariant variant) =>
      _switchVariantImpl(entry, variant);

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

  Future<void> toggleFocusedPlay() => _toggleFocusedPlayImpl();

  Future<void> toggleFocusedMiniEcho() => _toggleFocusedMiniEchoImpl();

  Future<void> toggleFocusedTakePlayback() => _toggleFocusedTakePlaybackImpl();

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
    _takeStore.clearPendingDelete(entryId);
    return _tombstoneCoordinator.undo(entryId);
  }

  Future<void> startDailyEcho() => _startDailyEchoImpl();

  Future<void> nextDailyEcho(List<CraftEntryModel> visibleEntries) =>
      _nextDailyEchoImpl(visibleEntries);

  void stopDailyEcho() {
    state = state.copyWith(dailyEchoIds: const [], dailyEchoIndex: 0);
  }
}
