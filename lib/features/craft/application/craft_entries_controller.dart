/// Craft 2.0 single-screen state controller: streaming, playback, alignment, Mini-Echo, sync.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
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
import 'package:enjoy_player/features/craft/application/craft_entry_tombstone_coordinator.dart';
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

  /// Timer seam for the tombstone debounce; tests substitute a fake clock.
  Timer Function(Duration, void Function()) tombstoneTimerFactory = Timer.new;

  CraftCaptureSession? _voiceCapture;
  CraftCaptureSession? _echoCapture;
  CraftEntryPlaybackCoordinator? _playback;
  CraftStreamSession? _streamSession;
  CraftEntryTombstoneCoordinator? _tombstones;
  RecordingPreviewPlayback? _takePreview;
  StreamSubscription<bool>? _takePlayingSub;
  int _echoStartGeneration = 0;
  String? _echoReferenceEntryId;
  CraftVariant? _echoReferenceVariant;
  String? _echoReferenceText;
  Map<String, CraftEntryModel> _knownEntries = const {};
  bool _voicesLoaded = false;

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
        onDeleteFinalized: _deleteRetainedTakeFile,
      );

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
    beforePlay: _stopTakePreview,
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
    ref.listen(authCtrlProvider, (previous, next) {
      if (next.valueOrNull is AuthSignedIn) {
        unawaited(_sweepOrphanedTakes());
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

  void _syncCaptureActive() {
    _publishCapturing(
      state.isCapturing ||
          state.recordingEchoEntryId != null ||
          state.startingEchoEntryId != null,
    );
  }

  String? _currentUserId() {
    final auth = ref.read(authCtrlProvider).valueOrNull;
    return auth is AuthSignedIn ? auth.profile.id : null;
  }

  Future<void> _sweepOrphanedTakes() async {
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory(p.join(support.path, 'craft_takes'));
      if (!await dir.exists()) return;
      final referenced = <String>{
        for (final path
            in await ref
                .read(appDatabaseProvider)
                .craftEntryDao
                .listTakePaths())
          p.basename(path),
      };
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        final isTake = name.endsWith('.wav') || name.endsWith('.wav.part');
        if (isTake && !referenced.contains(name)) {
          await deleteFileIfExists(entity.path, log: _log);
        }
      }
    } on Object catch (e, st) {
      _log.fine('sweep orphaned Mini-Echo takes failed: $e', e, st);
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
    await _takePlayingSub?.cancel();
    _takePlayingSub = null;
    _takePreview = null;
    await _streamSession?.cancel();
    _streamSession = null;
    await _voiceCapture?.dispose();
    _voiceCapture = null;
    await _echoCapture?.dispose();
    _echoCapture = null;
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
    if (savedVoice != null && state.selectedVoiceId == null) {
      state = state.copyWith(selectedVoiceId: savedVoice);
    }
    unawaited(_sweepOrphanedTakes());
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
    if (!ref.mounted) {
      _publishCapturing(false);
      return;
    }
    state = state.copyWith(isCapturing: false, captureAmplitudeDb: -60);
    _syncCaptureActive();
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
          _knownEntries = {..._knownEntries, entry.id: entry};
          state = state.copyWith(
            clearStreamingEntry: true,
            clearStreamingStatus: true,
            focusedEntryId: entry.id,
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
  }) async {
    focusEntry(entry.id);
    await _stopTakePreview();
    await _playbackCoordinator.togglePlay(
      entry,
      variant: variant,
      speed: speed,
    );
  }

  Future<void> stopPlayback() => _playbackCoordinator.stopPlayback();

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

  Future<void> startMiniEcho(CraftEntryModel entry) async {
    if (state.recordingEchoEntryId != null ||
        state.startingEchoEntryId != null) {
      return;
    }
    focusEntry(entry.id);
    final generation = ++_echoStartGeneration;
    _echoReferenceEntryId = entry.id;
    _echoReferenceVariant = entry.activeVariant;
    _echoReferenceText = entry.activeText;
    state = state.copyWith(startingEchoEntryId: entry.id, clearFailure: true);
    _syncCaptureActive();
    await stopPlayback();
    await _stopTakePreview();
    if (!ref.mounted || generation != _echoStartGeneration) return;
    try {
      await _echoChannel.start(
        filename: 'craft_echo_${_safeTakeComponent(entry.id)}.wav',
      );
    } on Object catch (e, st) {
      if (!ref.mounted || generation != _echoStartGeneration) return;
      _log.warning('startMiniEcho failed: $e', e, st);
      state = state.copyWith(
        clearStartingEchoEntryId: true,
        failure: const CraftAsrFailure(),
      );
      _syncCaptureActive();
      return;
    }
    if (!ref.mounted) return;
    if (generation != _echoStartGeneration ||
        state.startingEchoEntryId != entry.id) {
      await _echoChannel.cancel();
      return;
    }
    state = state.copyWith(
      recordingEchoEntryId: entry.id,
      clearStartingEchoEntryId: true,
    );
    _syncCaptureActive();
  }

  Future<void> cancelMiniEcho(String entryId) async {
    if (state.startingEchoEntryId == entryId) {
      _echoStartGeneration++;
      state = state.copyWith(clearStartingEchoEntryId: true);
      _syncCaptureActive();
      return;
    }
    if (state.recordingEchoEntryId != entryId) return;
    await _echoChannel.cancel();
    if (!ref.mounted) return;
    state = state.copyWith(clearRecordingEchoEntryId: true);
    _syncCaptureActive();
  }

  Future<CraftMiniEchoFeedback?> stopMiniEchoAndAssess(
    CraftEntryModel entry,
  ) async {
    if (state.recordingEchoEntryId != entry.id) return null;
    focusEntry(entry.id);
    final wavPath = await _echoChannel.stop();
    state = state.copyWith(
      clearRecordingEchoEntryId: true,
      assessingEchoEntryId: entry.id,
      echoFeedbackByEntry: {...state.echoFeedbackByEntry}..remove(entry.id),
    );
    _syncCaptureActive();
    if (wavPath == null || wavPath.isEmpty) {
      state = state.copyWith(clearAssessingEchoEntryId: true);
      return null;
    }

    final referenceVariant = _echoReferenceEntryId == entry.id
        ? (_echoReferenceVariant ?? entry.activeVariant)
        : entry.activeVariant;
    final referenceText = _echoReferenceEntryId == entry.id
        ? (_echoReferenceText ?? entry.textForVariant(referenceVariant))
        : entry.textForVariant(referenceVariant);
    final retainedPath = await _retainEchoTake(entry.id, wavPath);
    try {
      await ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateLastAssessment(
            entry.id,
            assessmentJson: null,
            assessmentVariant: referenceVariant.wireName,
            takePath: retainedPath,
          );
      final feedback = await _assessTake(
        entry,
        retainedPath ?? wavPath,
        takePath: retainedPath,
        referenceVariant: referenceVariant,
        referenceText: referenceText,
      );
      if (feedback == null) {
        _knownEntries = {
          ..._knownEntries,
          entry.id: entry.copyWith(
            clearLastAssessment: true,
            lastAssessmentVariant: referenceVariant,
            lastTakePath: retainedPath,
          ),
        };
      }
      return feedback;
    } finally {
      unawaited(deleteFileIfExists(wavPath, log: _log));
      if (ref.mounted) {
        state = state.copyWith(clearAssessingEchoEntryId: true);
      }
    }
  }

  Future<CraftMiniEchoFeedback?> assessRetainedTake(
    CraftEntryModel entry,
  ) async {
    if (entry.lastAssessmentVariant != null &&
        entry.lastAssessmentVariant != entry.activeVariant) {
      return null;
    }
    final takePath =
        state.echoFeedbackByEntry[entry.id]?.takePath ??
        entry.lastTakePath ??
        _knownEntries[entry.id]?.lastTakePath;
    if (takePath == null || takePath.isEmpty) return null;
    if (!await File(takePath).exists()) return null;
    if (state.assessingEchoEntryId != null) return null;
    focusEntry(entry.id);
    state = state.copyWith(assessingEchoEntryId: entry.id, clearFailure: true);
    try {
      final variant = entry.lastAssessmentVariant ?? entry.activeVariant;
      return await _assessTake(
        entry,
        takePath,
        takePath: takePath,
        referenceVariant: variant,
        referenceText: entry.textForVariant(variant),
      );
    } finally {
      if (ref.mounted) {
        state = state.copyWith(clearAssessingEchoEntryId: true);
      }
    }
  }

  Future<CraftMiniEchoFeedback?> _assessTake(
    CraftEntryModel entry,
    String audioPath, {
    required String? takePath,
    required CraftVariant referenceVariant,
    required String referenceText,
  }) async {
    final userId = _currentUserId();
    try {
      final AssessmentResult result;
      try {
        result = await ref
            .read(assessmentServiceProvider)
            .assess(
              AssessmentRequest(
                audioPath: audioPath,
                referenceText: referenceText,
                language: entry.targetLanguage,
              ),
            );
      } on Object catch (e, st) {
        _log.warning('Mini-Echo assessment failed: $e', e, st);
        if (ref.mounted) {
          state = state.copyWith(failure: mapCraftFailure(e, isVoice: true));
        }
        return null;
      }
      if (!ref.mounted) return null;
      if (_currentUserId() != userId) {
        _log.info('discarding Mini-Echo result after account switch');
        return null;
      }
      final dao = ref.read(appDatabaseProvider).craftEntryDao;
      final row = await dao.getById(entry.id);
      if (row == null || row.deletedAt != null) {
        _log.info('discarding Mini-Echo result for deleted entry');
        return null;
      }
      final current = CraftEntryModel.fromRow(row);
      if (current.textForVariant(referenceVariant) != referenceText) {
        _log.info('discarding Mini-Echo result after reference change');
        return null;
      }
      final feedback = craftMiniEchoFeedbackFromDetail(
        entryId: entry.id,
        variant: referenceVariant,
        detail: result.detail,
        takePath: takePath,
        referenceText: referenceText,
      );
      final assessmentJson = jsonEncode(result.rawJson);
      final now = DateTime.now().toUtc();
      final affected = await dao.updateMiniEchoResult(
        entry.id,
        score: feedback.score,
        assessmentJson: assessmentJson,
        assessmentVariant: referenceVariant.wireName,
        takePath: takePath,
        updatedAt: now,
      );
      if (affected == 0) {
        _log.info('discarding Mini-Echo result: entry no longer live');
        return null;
      }
      final prevBest = current.bestPronunciationScore;
      final nextBest = prevBest == null || feedback.score > prevBest
          ? feedback.score
          : prevBest;
      final updated = current.copyWith(
        bestPronunciationScore: nextBest,
        practiceCount: current.practiceCount + 1,
        clearLastAssessment: true,
        lastAssessmentJson: assessmentJson,
        lastAssessmentVariant: referenceVariant,
        lastTakePath: takePath,
        updatedAt: now,
      );
      _knownEntries = {..._knownEntries, entry.id: updated};
      unawaited(
        ref.read(syncEnqueueProvider)(
          SyncEntityType.craftEntry,
          entry.id,
          SyncAction.update,
        ),
      );
      if (!ref.mounted) return feedback;
      state = state.copyWith(
        echoFeedbackByEntry: {...state.echoFeedbackByEntry, entry.id: feedback},
      );
      return feedback;
    } on Object catch (e, st) {
      _log.warning('Mini-Echo result persist failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(failure: mapCraftFailure(e, isVoice: true));
      }
      return null;
    }
  }

  static String _safeTakeComponent(String entryId) {
    final sanitized = entryId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return sanitized.isEmpty ? 'entry' : sanitized;
  }

  Future<String> _retainedTakePath(String entryId) async {
    final support = await getApplicationSupportDirectory();
    return p.join(
      support.path,
      'craft_takes',
      'craft_echo_${_safeTakeComponent(entryId)}.wav',
    );
  }

  Future<String?> _retainEchoTake(String entryId, String tempPath) async {
    String? stagedPath;
    try {
      final destPath = await _retainedTakePath(entryId);
      stagedPath = '$destPath.part';
      final staged = File(stagedPath);
      await staged.parent.create(recursive: true);
      await File(tempPath).copy(staged.path);
      final dest = File(destPath);
      if (await dest.exists()) await dest.delete();
      await staged.rename(destPath);
      return destPath;
    } on Object catch (e, st) {
      _log.warning('retain Mini-Echo take failed: $e', e, st);
      await deleteFileIfExists(stagedPath, log: _log);
      return null;
    }
  }

  Future<void> _deleteRetainedTakeFile(String entryId) async {
    try {
      await deleteFileIfExists(await _retainedTakePath(entryId), log: _log);
    } on Object catch (e, st) {
      _log.warning('delete retained Mini-Echo take failed: $e', e, st);
    }
  }

  Future<void> _deleteRetainedTake(CraftEntryModel entry) async {
    final path =
        entry.lastTakePath ?? state.echoFeedbackByEntry[entry.id]?.takePath;
    if (path == null || path.isEmpty) return;
    await deleteFileIfExists(path, log: _log);
  }

  RecordingPreviewPlayback _ensureTakePreview() {
    final existing = _takePreview;
    if (existing != null) return existing;
    final preview = ref.read(recordingPreviewPlayerProvider);
    _takePreview = preview;
    _takePlayingSub = preview.playing.listen((playing) {
      if (!ref.mounted || playing) return;
      if (state.playingTakeEntryId != null) {
        state = state.copyWith(clearPlayingTakeEntryId: true);
      }
    });
    return preview;
  }

  Future<void> _stopTakePreview() async {
    final preview = _takePreview;
    if (preview == null) return;
    await preview.stop();
    if (ref.mounted && state.playingTakeEntryId != null) {
      state = state.copyWith(clearPlayingTakeEntryId: true);
    }
  }

  Future<void> stopTakePlayback() => _stopTakePreview();

  Future<void> toggleTakePlayback(CraftEntryModel entry) async {
    focusEntry(entry.id);
    await stopPlayback();
    final takePath =
        state.echoFeedbackByEntry[entry.id]?.takePath ??
        entry.lastTakePath ??
        _knownEntries[entry.id]?.lastTakePath;
    if (takePath == null || takePath.isEmpty) return;
    if (!await File(takePath).exists()) return;
    final preview = _ensureTakePreview();
    try {
      if (state.playingTakeEntryId == entry.id &&
          preview.loadedPath != null &&
          p.equals(p.absolute(preview.loadedPath!), p.absolute(takePath))) {
        await preview.playOrPauseTake(takePath);
        return;
      }
      await preview.play(takePath);
      if (!ref.mounted) return;
      state = state.copyWith(playingTakeEntryId: entry.id);
    } on Object catch (e, st) {
      _log.warning('Mini-Echo take playback failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(clearPlayingTakeEntryId: true);
      }
    }
  }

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
      _knownEntries = {..._knownEntries, refreshed.id: refreshed};
      focusEntry(refreshed.id);
      if (state.playingTakeEntryId == refreshed.id) {
        await _stopTakePreview();
      }
      unawaited(_deleteRetainedTake(entry));
      if (ref.mounted) {
        state = state.copyWith(
          echoFeedbackByEntry: {...state.echoFeedbackByEntry}
            ..remove(refreshed.id),
        );
      }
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
    if (state.playingTakeEntryId == entry.id) {
      await _stopTakePreview();
    }
    if (state.recordingEchoEntryId == entry.id) {
      await cancelMiniEcho(entry.id);
    }
    _knownEntries = {..._knownEntries}..remove(entry.id);
    if (ref.mounted) {
      state = state.copyWith(
        echoFeedbackByEntry: {...state.echoFeedbackByEntry}..remove(entry.id),
        clearFocusedEntryId: state.focusedEntryId == entry.id,
      );
    }
    await _tombstoneCoordinator.softDelete(entry.id);
  }

  Future<void> undoDelete(String entryId) =>
      _tombstoneCoordinator.undo(entryId);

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
    await _stopTakePreview();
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
        await _stopTakePreview();
        await _playbackCoordinator.playEntryAudioAndAlign(entry, speed: 1.0);
        return;
      }
    }
  }

  void stopDailyEcho() {
    state = state.copyWith(dailyEchoIds: const [], dailyEchoIndex: 0);
  }
}
