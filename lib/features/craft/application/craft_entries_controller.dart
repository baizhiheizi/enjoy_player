/// Craft 2.0 single-screen state controller: streaming, playback, alignment, Mini-Echo, sync.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_playback_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_service_providers.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/features/craft/application/craft_target_locale.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/domain/word_boundary_segmenter.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';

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

class CraftEntriesController extends Notifier<CraftEntriesState> {
  static const _uuid = Uuid();

  CraftCaptureSession? _voiceCapture;
  CraftCaptureSession? _echoCapture;
  CraftEntryPlaybackCoordinator? _playback;
  CraftStreamSession? _streamSession;
  final Map<String, Timer> _pendingDeleteTimers = <String, Timer>{};
  bool _voicesLoaded = false;

  CraftCaptureSession get _voiceChannel =>
      _voiceCapture ??= _newCaptureChannel();

  CraftCaptureSession get _echoChannel => _echoCapture ??= _newCaptureChannel();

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
    updateState: (patch) {
      if (!ref.mounted) return;
      state = patch(state);
    },
    readEntriesApi: () => ref.read(craftEntriesApiProvider),
    readAudioCache: () => ref.read(craftAudioCacheProvider),
    readEngineFactory: () => ref.read(craftCardAudioEngineFactoryProvider),
    readDatabase: () => ref.read(appDatabaseProvider),
    enqueueSync: (type, id, action) =>
        ref.read(syncEnqueueProvider)(type, id, action),
    readAlignEntry: () => ref.read(craftEntryAlignmentRunnerProvider),
  );

  @override
  CraftEntriesState build() {
    final prefs = ref.read(appPreferencesCtrlProvider).valueOrNull;
    final initialLearn = canonicalCraftTargetLocale(
      prefs?.effectiveLearningLanguage ?? 'en',
    );
    ref.onDispose(_disposeResources);
    ref.listen(authCtrlProvider, (previous, next) {
      if (next.valueOrNull is AuthSignedIn && !_voicesLoaded) {
        unawaited(loadVoices());
      }
    });
    unawaited(Future<void>.microtask(_hydrateAndLoadVoices));
    return CraftEntriesState(targetLanguage: initialLearn);
  }

  void _publishCapturing(bool capturing) {
    if (craftCaptureActive.value == capturing) return;
    craftCaptureActive.value = capturing;
  }

  Future<void> _disposeResources() async {
    _publishCapturing(false);
    await _streamSession?.cancel();
    _streamSession = null;
    await _voiceCapture?.dispose();
    _voiceCapture = null;
    await _echoCapture?.dispose();
    _echoCapture = null;
    await _playback?.dispose();
    for (final entry in _pendingDeleteTimers.entries.toList()) {
      entry.value.cancel();
      unawaited(_flushPendingDelete(entry.key));
    }
    _pendingDeleteTimers.clear();
  }

  Future<void> _flushPendingDelete(String id) async {
    try {
      await ref.read(syncEnqueueProvider)(
        SyncEntityType.craftEntry,
        id,
        SyncAction.delete,
      );
    } on Object catch (e, st) {
      _log.fine('flushPendingDelete failed: $e', e, st);
    }
  }

  Future<void> _hydrateAndLoadVoices() async {
    if (!ref.mounted) return;
    final prefs = await ref.read(craftPreferencesCtrlProvider.notifier).load();
    if (!ref.mounted) return;
    final base = craftBaseLanguage(state.targetLanguage);
    final savedVoice = prefs.voices[base];
    if (savedVoice != null && state.selectedVoiceId == null) {
      state = state.copyWith(selectedVoiceId: savedVoice);
    }
    await loadVoices();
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
    await _runSseStream(
      inputKind: CraftInputKind.text,
      initialSourceText: normalized,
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
      final timelineJson030 = await buildCraftPrimaryTimelineJsonGated(
        synth.wordBoundaries,
        language: state.targetLanguage,
      );
      final enriched = await ref
          .read(craftTimelineEnricherProvider)
          .enrich(
            timelineJson: timelineJson030,
            audioBytes: synth.audioBytes,
            language: state.targetLanguage,
          );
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
      state = state.copyWith(isRoutingLongText: false);
      return mediaId;
    } on Object catch (e, st) {
      _log.warning('long-text library route failed: $e', e, st);
      state = state.copyWith(
        isRoutingLongText: false,
        failure: mapCraftFailure(e, isVoice: false),
      );
      return null;
    }
  }

  Future<void> startVoiceCapture() async {
    if (state.isCapturing) return;
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) {
      state = state.copyWith(failure: const CraftSignInRequiredFailure());
      return;
    }
    try {
      await _voiceChannel.start(
        filename: 'craft_voice_${_uuid.v4()}.m4a',
        buildConfig: buildCraftMicRecordConfig,
        onAmplitude: (amp) {
          if (!ref.mounted) return;
          state = state.copyWith(captureAmplitudeDb: amp.current);
        },
      );
      state = state.copyWith(
        isCapturing: true,
        captureAmplitudeDb: -60,
        clearFailure: true,
      );
      _publishCapturing(true);
    } on MicPermissionDeniedException {
      state = state.copyWith(
        isCapturing: false,
        failure: const CraftAsrFailure(),
      );
      _publishCapturing(false);
    } on Object catch (e, st) {
      _log.warning('startVoiceCapture failed: $e', e, st);
      state = state.copyWith(
        isCapturing: false,
        failure: const CraftAsrFailure(),
      );
      _publishCapturing(false);
    }
  }

  Future<void> stopAndSubmitVoice() async {
    if (!state.isCapturing) return;
    final path = await _voiceChannel.stop();
    state = state.copyWith(isCapturing: false, captureAmplitudeDb: -60);
    _publishCapturing(false);
    if (path == null || path.isEmpty) return;

    final file = File(path);
    if (!await file.exists() || await file.length() < 128) {
      unawaited(deleteFileIfExists(path, log: _log));
      return;
    }

    final nativeLang = ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    try {
      await _runSseStream(
        inputKind: CraftInputKind.voice,
        initialSourceText: '...',
        streamFactory: () => ref
            .read(craftAiApiProvider)
            .streamCraftVoice(
              audioFilePath: path,
              audioFilename: p.basename(path),
              targetLanguage: state.targetLanguage,
              nativeLanguage: nativeLang,
              voice: state.selectedVoiceId,
            ),
      );
    } finally {
      unawaited(deleteFileIfExists(path, log: _log));
    }
  }

  Future<void> cancelCapture() async {
    if (!state.isCapturing) return;
    await _voiceChannel.cancel();
    state = state.copyWith(isCapturing: false, captureAmplitudeDb: -60);
    _publishCapturing(false);
  }

  Future<void> _runSseStream({
    required CraftInputKind inputKind,
    required String initialSourceText,
    required Stream<CraftStreamEvent> Function() streamFactory,
  }) async {
    await _streamSession?.cancel();
    final initialEntry = pendingCraftStreamEntry(
      inputKind: inputKind,
      sourceText: initialSourceText,
      targetLanguage: state.targetLanguage,
    );
    state = state.copyWith(
      streamingEntry: initialEntry,
      streamingStatus: inputKind == CraftInputKind.voice
          ? kCraftStreamStatusTranscribing
          : kCraftStreamStatusRewriting,
      clearFailure: true,
    );

    final session = CraftStreamSession(
      inputKind: inputKind,
      initialEntry: initialEntry,
      streamFactory: streamFactory,
      onStep: _onStreamStep,
      onFailure: _onStreamFailure,
    );
    _streamSession = session;
    try {
      final outcome = await session.run();
      if (!ref.mounted) return;

      switch (outcome) {
        case CraftStreamDone(:final entry):
          await ref
              .read(appDatabaseProvider)
              .craftEntryDao
              .insertRow(entry.toRow(serverUpdatedAt: entry.updatedAt));
          if (!ref.mounted) return;
          state = state.copyWith(
            clearStreamingEntry: true,
            clearStreamingStatus: true,
          );
          unawaited(
            _playbackCoordinator.playEntryAudioAndAlign(entry, speed: 1.0),
          );
        case CraftStreamIncomplete():
          if (state.streamingEntry != null) {
            state = state.copyWith(
              clearStreamingEntry: true,
              clearStreamingStatus: true,
            );
          }
      }
    } on Object catch (e, st) {
      _log.warning('Craft stream setup failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(
          clearStreamingEntry: true,
          clearStreamingStatus: true,
          failure: mapCraftFailure(
            e,
            isVoice: inputKind == CraftInputKind.voice,
          ),
        );
      }
    }
  }

  void _onStreamStep(CraftStreamStep step) {
    if (!ref.mounted) return;
    state = state.copyWith(
      streamingEntry: step.entry,
      streamingStatus: step.status,
    );
  }

  void _onStreamFailure(CraftFailure failure) {
    if (!ref.mounted) return;
    state = state.copyWith(
      clearStreamingEntry: true,
      clearStreamingStatus: true,
      failure: failure,
    );
  }

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) => _playbackCoordinator.togglePlay(entry, variant: variant, speed: speed);

  Future<void> stopPlayback() => _playbackCoordinator.stopPlayback();

  Future<void> switchVariant(CraftEntryModel entry, CraftVariant variant) =>
      _playbackCoordinator.switchVariant(entry, variant);

  Future<void> startMiniEcho(CraftEntryModel entry) async {
    if (state.recordingEchoEntryId != null) return;
    await stopPlayback();
    try {
      await _echoChannel.start(filename: 'craft_echo_${entry.id}.wav');
      state = state.copyWith(
        recordingEchoEntryId: entry.id,
        clearFailure: true,
      );
    } on Object catch (e, st) {
      _log.warning('startMiniEcho failed: $e', e, st);
      state = state.copyWith(
        clearRecordingEchoEntryId: true,
        failure: const CraftAsrFailure(),
      );
    }
  }

  Future<CraftMiniEchoFeedback?> stopMiniEchoAndAssess(
    CraftEntryModel entry,
  ) async {
    if (state.recordingEchoEntryId != entry.id) return null;
    final wavPath = await _echoChannel.stop();
    state = state.copyWith(
      clearRecordingEchoEntryId: true,
      assessingEchoEntryId: entry.id,
    );
    if (wavPath == null || wavPath.isEmpty) {
      state = state.copyWith(clearAssessingEchoEntryId: true);
      return null;
    }

    try {
      final result = await ref
          .read(assessmentServiceProvider)
          .assess(
            AssessmentRequest(
              audioPath: wavPath,
              referenceText: entry.activeText,
              language: entry.targetLanguage,
            ),
          );
      if (!ref.mounted) return null;
      final feedback = _buildFeedback(entry.id, result);
      final prevBest = entry.bestPronunciationScore;
      final nextBest = prevBest == null || feedback.score > prevBest
          ? feedback.score
          : prevBest;
      final updated = entry.copyWith(
        bestPronunciationScore: nextBest,
        practiceCount: entry.practiceCount + 1,
        updatedAt: DateTime.now().toUtc(),
      );
      await ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateRow(updated.toRow(syncStatus: 'pending'));
      unawaited(
        ref.read(syncEnqueueProvider)(
          SyncEntityType.craftEntry,
          entry.id,
          SyncAction.update,
        ),
      );
      if (!ref.mounted) return feedback;
      state = state.copyWith(
        clearAssessingEchoEntryId: true,
        echoFeedbackByEntry: {...state.echoFeedbackByEntry, entry.id: feedback},
      );
      return feedback;
    } on Object catch (e, st) {
      _log.warning('Mini-Echo assessment failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(
          clearAssessingEchoEntryId: true,
          failure: mapCraftFailure(e, isVoice: true),
        );
      }
      return null;
    } finally {
      unawaited(deleteFileIfExists(wavPath, log: _log));
    }
  }

  CraftMiniEchoFeedback _buildFeedback(
    String entryId,
    AssessmentResult result,
  ) {
    final nb = result.detail.primaryNBest;
    final score = (nb?.pronunciationAssessment.pronScore ?? 0).toDouble();
    final map = <String, ({double accuracy, String errorType})>{};
    for (final w in nb?.words ?? const []) {
      map[w.word.toLowerCase()] = (
        accuracy: w.pronunciationAssessment.accuracyScore,
        errorType: w.pronunciationAssessment.errorType,
      );
    }
    return CraftMiniEchoFeedback(
      entryId: entryId,
      score: score,
      wordScores: map,
    );
  }

  Future<bool> saveHighlightChunk(
    CraftEntryModel entry,
    CraftHighlight highlight,
  ) async {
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
    try {
      final json = await ref.read(craftEntriesApiProvider).update(entry.id, {
        'sourceText': normalized,
        'reRewrite': true,
      });
      if (!ref.mounted) return false;
      final refreshed = CraftEntryModel.fromWireJson(json);
      await ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateRow(refreshed.toRow(serverUpdatedAt: refreshed.updatedAt));
      unawaited(
        _playbackCoordinator.playEntryAudioAndAlign(refreshed, speed: 1.0),
      );
      return true;
    } on Object catch (e, st) {
      _log.warning('updateSourceAndReRewrite failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(failure: mapCraftFailure(e, isVoice: false));
      }
      return false;
    }
  }

  Future<void> softDeleteEntry(CraftEntryModel entry) async {
    if (state.playingEntryId == entry.id) {
      await stopPlayback();
    }
    await ref.read(appDatabaseProvider).craftEntryDao.markTombstone(entry.id);
    _pendingDeleteTimers[entry.id]?.cancel();
    _pendingDeleteTimers[entry.id] = Timer(const Duration(seconds: 5), () {
      _pendingDeleteTimers.remove(entry.id);
      if (!ref.mounted) return;
      unawaited(
        ref.read(syncEnqueueProvider)(
          SyncEntityType.craftEntry,
          entry.id,
          SyncAction.delete,
        ),
      );
    });
  }

  Future<void> undoDelete(String entryId) async {
    _pendingDeleteTimers.remove(entryId)?.cancel();
    await ref.read(appDatabaseProvider).craftEntryDao.restoreTombstone(entryId);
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
    );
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
    for (final entry in visibleEntries) {
      if (entry.id == nextId) {
        await _playbackCoordinator.playEntryAudioAndAlign(entry, speed: 1.0);
        return;
      }
    }
  }

  void stopDailyEcho() {
    state = state.copyWith(dailyEchoIds: const [], dailyEchoIndex: 0);
  }
}
