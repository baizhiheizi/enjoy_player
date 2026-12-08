/// Craft 2.0 single-screen state controller: streaming, playback, alignment, Mini-Echo, sync.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/audio/pcm16k_mono.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_service_providers.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/domain/word_boundary_segmenter.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';

final _log = logNamed('craft.entries');

const List<CraftVoiceSpec> kFallbackCraftVoices = [
  CraftVoiceSpec(
    id: 'en-US-AvaMultilingualNeural',
    label: 'Ava (US · Natural)',
    locale: 'en-US',
    provider: 'azure',
    tier: 'default',
    gender: 'female',
    proRequired: false,
  ),
  CraftVoiceSpec(
    id: 'en-US-AndrewMultilingualNeural',
    label: 'Andrew (US · Warm)',
    locale: 'en-US',
    provider: 'azure',
    tier: 'default',
    gender: 'male',
    proRequired: false,
  ),
  CraftVoiceSpec(
    id: 'en-GB-SoniaNeural',
    label: 'Sonia (UK · Crisp)',
    locale: 'en-GB',
    provider: 'azure',
    tier: 'default',
    gender: 'female',
    proRequired: false,
  ),
];

@immutable
final class CraftMiniEchoFeedback {
  const CraftMiniEchoFeedback({
    required this.entryId,
    required this.score,
    required this.wordScores,
  });

  final String entryId;
  final double score;
  final Map<String, ({double accuracy, String errorType})> wordScores;
}

@immutable
final class CraftEntriesState {
  const CraftEntriesState({
    this.targetLanguage = 'en-US',
    this.selectedVoiceId,
    this.voices = kFallbackCraftVoices,
    this.proUnlocked = false,
    this.streamingEntry,
    this.streamingStatus,
    this.isCapturing = false,
    this.captureAmplitudeDb = -60,
    this.playingEntryId,
    this.playingSpeed = 1.0,
    this.loadingAudioEntryId,
    this.recordingEchoEntryId,
    this.assessingEchoEntryId,
    this.echoFeedbackByEntry = const {},
    this.dailyEchoIds = const [],
    this.dailyEchoIndex = 0,
    this.isRoutingLongText = false,
    this.failure,
  });

  final String targetLanguage;
  final String? selectedVoiceId;
  final List<CraftVoiceSpec> voices;
  final bool proUnlocked;
  final CraftEntryModel? streamingEntry;
  final String? streamingStatus;
  final bool isCapturing;
  final double captureAmplitudeDb;
  final String? playingEntryId;
  final double playingSpeed;
  final String? loadingAudioEntryId;
  final String? recordingEchoEntryId;
  final String? assessingEchoEntryId;
  final Map<String, CraftMiniEchoFeedback> echoFeedbackByEntry;
  final List<String> dailyEchoIds;
  final int dailyEchoIndex;
  final bool isRoutingLongText;
  final CraftFailure? failure;

  bool get isDailyEchoActive => dailyEchoIds.isNotEmpty;
  String? get currentDailyEchoId =>
      isDailyEchoActive && dailyEchoIndex < dailyEchoIds.length
      ? dailyEchoIds[dailyEchoIndex]
      : null;

  CraftVoiceSpec? get activeVoice {
    if (voices.isEmpty) return null;
    if (selectedVoiceId != null) {
      for (final v in voices) {
        if (v.id == selectedVoiceId) return v;
      }
    }
    return voices.first;
  }

  CraftEntriesState copyWith({
    String? targetLanguage,
    String? selectedVoiceId,
    bool clearSelectedVoice = false,
    List<CraftVoiceSpec>? voices,
    bool? proUnlocked,
    CraftEntryModel? streamingEntry,
    bool clearStreamingEntry = false,
    String? streamingStatus,
    bool clearStreamingStatus = false,
    bool? isCapturing,
    double? captureAmplitudeDb,
    String? playingEntryId,
    bool clearPlayingEntryId = false,
    double? playingSpeed,
    String? loadingAudioEntryId,
    bool clearLoadingAudioEntryId = false,
    String? recordingEchoEntryId,
    bool clearRecordingEchoEntryId = false,
    String? assessingEchoEntryId,
    bool clearAssessingEchoEntryId = false,
    Map<String, CraftMiniEchoFeedback>? echoFeedbackByEntry,
    List<String>? dailyEchoIds,
    int? dailyEchoIndex,
    bool? isRoutingLongText,
    CraftFailure? failure,
    bool clearFailure = false,
  }) => CraftEntriesState(
    targetLanguage: targetLanguage ?? this.targetLanguage,
    selectedVoiceId: clearSelectedVoice
        ? null
        : (selectedVoiceId ?? this.selectedVoiceId),
    voices: voices ?? this.voices,
    proUnlocked: proUnlocked ?? this.proUnlocked,
    streamingEntry: clearStreamingEntry
        ? null
        : (streamingEntry ?? this.streamingEntry),
    streamingStatus: clearStreamingStatus
        ? null
        : (streamingStatus ?? this.streamingStatus),
    isCapturing: isCapturing ?? this.isCapturing,
    captureAmplitudeDb: captureAmplitudeDb ?? this.captureAmplitudeDb,
    playingEntryId: clearPlayingEntryId
        ? null
        : (playingEntryId ?? this.playingEntryId),
    playingSpeed: playingSpeed ?? this.playingSpeed,
    loadingAudioEntryId: clearLoadingAudioEntryId
        ? null
        : (loadingAudioEntryId ?? this.loadingAudioEntryId),
    recordingEchoEntryId: clearRecordingEchoEntryId
        ? null
        : (recordingEchoEntryId ?? this.recordingEchoEntryId),
    assessingEchoEntryId: clearAssessingEchoEntryId
        ? null
        : (assessingEchoEntryId ?? this.assessingEchoEntryId),
    echoFeedbackByEntry: echoFeedbackByEntry ?? this.echoFeedbackByEntry,
    dailyEchoIds: dailyEchoIds ?? this.dailyEchoIds,
    dailyEchoIndex: dailyEchoIndex ?? this.dailyEchoIndex,
    isRoutingLongText: isRoutingLongText ?? this.isRoutingLongText,
    failure: clearFailure ? null : (failure ?? this.failure),
  );
}

final craftEntriesStreamProvider = StreamProvider<List<CraftEntryModel>>((ref) {
  final dao = ref.watch(appDatabaseProvider).craftEntryDao;
  return dao.watchActiveEntries().map(
    (rows) => rows.map(CraftEntryModel.fromRow).toList(growable: false),
  );
});

typedef CraftEntryAlignFn =
    Future<List<Map<String, Object>>?> Function({
      required File audioFile,
      required String text,
      required String language,
    });

Future<List<Map<String, Object>>?> _defaultCraftEntryAligner({
  required File audioFile,
  required String text,
  required String language,
}) async {
  final alignLang = alignmentLanguageForCraft(language);
  if (alignLang == null) return null;
  final bytes = await audioFile.readAsBytes();
  final pcm = await decodeToPcm16kMono(bytes);
  if (pcm.isEmpty) return null;
  final durationSec = pcm.length / 16000.0;
  final outcome = await alignSegments(
    sourcePcm16k: pcm,
    language: alignLang,
    segments: [
      AlignmentSegment(text: text, startTime: 0, endTime: durationSec),
    ],
  );
  if (outcome case AlignmentSuccess(:final result)) {
    return [
      for (final w in result.wordTimeline)
        {
          'word': w.text,
          'startMs': (w.startTime * 1000).round(),
          'endMs': (w.endTime * 1000).round(),
        },
    ];
  }
  return null;
}

final craftEntryAlignmentRunnerProvider = Provider<CraftEntryAlignFn>(
  (ref) => _defaultCraftEntryAligner,
);

final craftEntriesControllerProvider =
    NotifierProvider<CraftEntriesController, CraftEntriesState>(
      CraftEntriesController.new,
    );

class CraftCaptureActivity extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool active) {
    if (state == active) return;
    state = active;
  }
}

final craftCaptureActiveProvider = NotifierProvider<CraftCaptureActivity, bool>(
  CraftCaptureActivity.new,
);

class CraftEntriesController extends Notifier<CraftEntriesState> {
  static const _uuid = Uuid();

  MicCaptureSession? _voiceMic;
  MicCaptureSession? _echoMic;
  StreamSubscription<dynamic>? _ampSub;
  CraftCardAudioEngine? _audioEngine;
  StreamSubscription<void>? _audioCompleteSub;
  StreamSubscription<CraftStreamEvent>? _streamSub;
  final Map<String, Timer> _pendingDeleteTimers = <String, Timer>{};
  bool _voicesLoaded = false;
  CraftCaptureActivity? _captureActivity;

  @override
  CraftEntriesState build() {
    final prefs = ref.read(appPreferencesCtrlProvider).valueOrNull;
    final initialLearn = _canonicalTargetLocale(
      prefs?.effectiveLearningLanguage ?? 'en',
    );
    _captureActivity = ref.read(craftCaptureActiveProvider.notifier);
    ref.onDispose(_disposeResources);
    ref.listen(authCtrlProvider, (previous, next) {
      if (next.valueOrNull is AuthSignedIn && !_voicesLoaded) {
        unawaited(loadVoices());
      }
    });
    unawaited(Future<void>.microtask(_hydrateAndLoadVoices));
    return CraftEntriesState(targetLanguage: initialLearn);
  }

  void _publishCapturing(bool capturing) => _captureActivity?.set(capturing);

  Future<void> _disposeResources() async {
    _captureActivity?.set(false);
    await _ampSub?.cancel();
    _ampSub = null;
    await _streamSub?.cancel();
    _streamSub = null;
    await _audioCompleteSub?.cancel();
    _audioCompleteSub = null;
    await _voiceMic?.dispose();
    _voiceMic = null;
    await _echoMic?.dispose();
    _echoMic = null;
    await _audioEngine?.dispose();
    _audioEngine = null;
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
    final base = _baseLanguage(state.targetLanguage);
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
    final canonical = _canonicalTargetLocale(locale);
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
          .setVoice(_baseLanguage(state.targetLanguage), voiceId),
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
        failure: _mapFailure(e, isVoice: false),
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
      await _voiceMic?.dispose();
      final mic = ref.read(micCaptureSessionFactoryProvider)();
      _voiceMic = mic;
      final device = ref
          .read(recordingInputDeviceCtrlProvider)
          .valueOrNull
          ?.selectedDevice;
      final dir = await _tempCaptureDir();
      await mic.start(
        directory: dir,
        filename: 'craft_voice_${_uuid.v4()}.m4a',
        device: device,
        config: buildCraftMicRecordConfig(device),
      );
      _ampSub = mic.amplitudeEvents().listen((amp) {
        if (!ref.mounted) return;
        state = state.copyWith(captureAmplitudeDb: amp.current);
      });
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
    await _ampSub?.cancel();
    _ampSub = null;
    final path = await _voiceMic?.stop();
    state = state.copyWith(isCapturing: false, captureAmplitudeDb: -60);
    _publishCapturing(false);
    if (path == null || path.isEmpty) return;

    final file = File(path);
    if (!await file.exists() || await file.length() < 128) {
      unawaited(_deleteTempFile(path));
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
      unawaited(_deleteTempFile(path));
    }
  }

  Future<void> cancelCapture() async {
    if (!state.isCapturing) return;
    await _ampSub?.cancel();
    _ampSub = null;
    await _voiceMic?.cancel();
    state = state.copyWith(isCapturing: false, captureAmplitudeDb: -60);
    _publishCapturing(false);
  }

  Future<void> _runSseStream({
    required CraftInputKind inputKind,
    required String initialSourceText,
    required Stream<CraftStreamEvent> Function() streamFactory,
  }) async {
    await _streamSub?.cancel();
    _streamSub = null;

    var current = CraftEntryModel(
      id: 'pending-${_uuid.v4()}',
      inputKind: inputKind,
      inputMode: CraftInputMode.nativeOrMixed,
      sourceText: initialSourceText,
      targetLanguage: state.targetLanguage,
      naturalText: '',
      conciseText: '',
      formalText: '',
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
      isStreaming: true,
    );
    state = state.copyWith(
      streamingEntry: current,
      streamingStatus: inputKind == CraftInputKind.voice
          ? 'transcribing'
          : 'rewriting',
      clearFailure: true,
    );

    final completer = Completer<void>();
    CraftEntryModel? persistedEntry;

    try {
      _streamSub = streamFactory().listen(
        (event) {
          if (!ref.mounted) return;
          switch (event) {
            case CraftEntryCreatedEvent(:final id, :final createdAt):
              current = CraftEntryModel(
                id: id,
                inputKind: inputKind,
                inputMode: current.inputMode,
                sourceText: current.sourceText,
                targetLanguage: state.targetLanguage,
                naturalText: '',
                conciseText: '',
                formalText: '',
                createdAt: createdAt,
                updatedAt: createdAt,
                isStreaming: true,
              );
              state = state.copyWith(streamingEntry: current);
            case CraftSourceEvent(
              :final sourceText,
              :final detectedLanguage,
              :final inputMode,
            ):
              current = current.copyWith(
                sourceText: sourceText,
                sourceLanguage: detectedLanguage,
                inputMode: inputMode,
              );
              state = state.copyWith(
                streamingEntry: current,
                streamingStatus: 'rewriting',
              );
            case CraftRewriteDoneEvent(
              :final inputMode,
              :final naturalText,
              :final conciseText,
              :final formalText,
              :final highlights,
              :final tip,
            ):
              current = current.copyWith(
                inputMode: inputMode,
                naturalText: naturalText,
                conciseText: conciseText,
                formalText: formalText,
                highlights: highlights,
                tip: tip,
              );
              state = state.copyWith(
                streamingEntry: current,
                streamingStatus: 'synthesizing',
              );
            case CraftAudioReadyEvent(
              :final variant,
              :final voice,
              :final speed,
              :final audioUrl,
              :final durationMs,
            ):
              final key = CraftEntryModel.audioVariantKey(
                variant: variant,
                voice: voice,
                speed: speed,
              );
              current = current.copyWith(
                voice: voice,
                audioVariants: {
                  ...current.audioVariants,
                  key: CraftAudioVariantMeta(
                    audioUrl: audioUrl,
                    durationMs: durationMs,
                  ),
                },
              );
              state = state.copyWith(streamingEntry: current);
            case CraftDoneEvent(:final entry):
              persistedEntry = entry.copyWith(isStreaming: false);
            case CraftErrorEvent(:final message, :final statusCode):
              state = state.copyWith(
                failure: _failureFromSseError(message, statusCode),
                clearStreamingEntry: true,
                clearStreamingStatus: true,
              );
          }
        },
        onError: (Object error, StackTrace st) {
          _log.warning('Craft SSE stream failed: $error', error, st);
          if (ref.mounted) {
            state = state.copyWith(
              clearStreamingEntry: true,
              clearStreamingStatus: true,
              failure: _mapFailure(
                error,
                isVoice: inputKind == CraftInputKind.voice,
              ),
            );
          }
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: true,
      );

      await completer.future;
      if (!ref.mounted) return;

      final done = persistedEntry;
      if (done != null) {
        await ref
            .read(appDatabaseProvider)
            .craftEntryDao
            .insertRow(done.toRow(serverUpdatedAt: done.updatedAt));
        if (!ref.mounted) return;
        state = state.copyWith(
          clearStreamingEntry: true,
          clearStreamingStatus: true,
        );
        unawaited(_playEntryAudioAndAlign(done, speed: 1.0));
      } else if (state.streamingEntry != null) {
        state = state.copyWith(
          clearStreamingEntry: true,
          clearStreamingStatus: true,
        );
      }
    } on Object catch (e, st) {
      _log.warning('Craft stream setup failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(
          clearStreamingEntry: true,
          clearStreamingStatus: true,
          failure: _mapFailure(e, isVoice: inputKind == CraftInputKind.voice),
        );
      }
    }
  }

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    final targetSpeed = (speed - 0.85).abs() < 0.01 ? 0.85 : 1.0;
    if (state.playingEntryId == entry.id &&
        (state.playingSpeed - targetSpeed).abs() < 0.01 &&
        variant == null) {
      await stopPlayback();
      return;
    }
    await _playEntryAudioAndAlign(entry, variant: variant, speed: targetSpeed);
  }

  Future<void> stopPlayback() async {
    await _audioEngine?.stop();
    if (!ref.mounted) return;
    state = state.copyWith(
      clearPlayingEntryId: true,
      clearLoadingAudioEntryId: true,
    );
  }

  Future<void> _playEntryAudioAndAlign(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    final activeVariant = variant ?? entry.activeVariant;
    final desiredVoice =
        entry.voice ?? state.selectedVoiceId ?? state.activeVoice?.id;
    var meta = entry.resolveAudioVariant(
      variant: activeVariant,
      voiceOverride: desiredVoice,
      speed: speed,
    );

    var currentEntry = entry;
    if (meta == null) {
      state = state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true);
      try {
        final res = await ref
            .read(craftEntriesApiProvider)
            .synthesize(
              entry.id,
              variant: activeVariant.wireName,
              voice: desiredVoice,
              speed: speed,
            );
        if (!ref.mounted) return;
        final updatedMap = res['entry'];
        if (updatedMap is Map<String, dynamic>) {
          currentEntry = CraftEntryModel.fromWireJson(
            updatedMap,
          ).copyWith(alignmentJson: entry.alignmentJson);
          await ref
              .read(appDatabaseProvider)
              .craftEntryDao
              .updateRow(
                currentEntry.toRow(serverUpdatedAt: currentEntry.updatedAt),
              );
        }
        meta = CraftAudioVariantMeta(
          audioUrl: (res['audioUrl'] ?? res['audio_url'] ?? '').toString(),
          durationMs: (res['durationMs'] ?? res['duration_ms']) is num
              ? ((res['durationMs'] ?? res['duration_ms']) as num).toInt()
              : null,
        );
      } on Object catch (e, st) {
        _log.warning('on-demand synthesize failed: $e', e, st);
        if (ref.mounted) {
          state = state.copyWith(
            clearLoadingAudioEntryId: true,
            failure: _mapFailure(e, isVoice: false),
          );
        }
        return;
      }
    }

    if (meta.audioUrl.isEmpty) {
      if (ref.mounted) {
        state = state.copyWith(clearLoadingAudioEntryId: true);
      }
      return;
    }

    state = state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true);
    try {
      final file = await ref
          .read(craftAudioCacheProvider)
          .getOrDownload(meta.audioUrl);
      if (!ref.mounted) return;
      final engine = _ensureAudioEngine();
      await engine.playFile(file.path);
      if (!ref.mounted) return;
      state = state.copyWith(
        playingEntryId: currentEntry.id,
        playingSpeed: speed,
        clearLoadingAudioEntryId: true,
      );
      if (currentEntry.alignmentJson == null) {
        unawaited(_alignEntryAudioInBackground(currentEntry, file));
      }
    } on Object catch (e, st) {
      _log.warning('playEntryAudio failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(
          clearPlayingEntryId: true,
          clearLoadingAudioEntryId: true,
          failure: const CraftTtsFailure(),
        );
      }
    }
  }

  CraftCardAudioEngine _ensureAudioEngine() {
    final existing = _audioEngine;
    if (existing != null) return existing;
    final engine = ref.read(craftCardAudioEngineFactoryProvider)();
    _audioEngine = engine;
    _audioCompleteSub = engine.onComplete.listen((_) {
      if (!ref.mounted) return;
      state = state.copyWith(clearPlayingEntryId: true);
    });
    return engine;
  }

  Future<void> _alignEntryAudioInBackground(
    CraftEntryModel entry,
    File mp3File,
  ) async {
    final text = entry.textForVariant(CraftVariant.natural);
    if (text.isEmpty) return;
    try {
      final words = await ref.read(craftEntryAlignmentRunnerProvider)(
        audioFile: mp3File,
        text: text,
        language: entry.targetLanguage,
      );
      if (!ref.mounted || words == null) return;
      final payload = jsonEncode(words);
      await ref
          .read(appDatabaseProvider)
          .craftEntryDao
          .updateAlignmentJson(entry.id, payload);
    } on Object catch (e, st) {
      _log.fine('background alignment skipped: $e', e, st);
    }
  }

  Future<void> switchVariant(
    CraftEntryModel entry,
    CraftVariant variant,
  ) async {
    if (entry.activeVariant == variant) {
      await togglePlay(entry, variant: variant, speed: state.playingSpeed);
      return;
    }
    final updated = entry.copyWith(
      activeVariant: variant,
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
    await _playEntryAudioAndAlign(updated, variant: variant, speed: 1.0);
  }

  Future<void> startMiniEcho(CraftEntryModel entry) async {
    if (state.recordingEchoEntryId != null) return;
    await stopPlayback();
    try {
      await _echoMic?.dispose();
      final mic = ref.read(micCaptureSessionFactoryProvider)();
      _echoMic = mic;
      final device = ref
          .read(recordingInputDeviceCtrlProvider)
          .valueOrNull
          ?.selectedDevice;
      final dir = await _tempCaptureDir();
      await mic.start(
        directory: dir,
        filename: 'craft_echo_${entry.id}.wav',
        device: device,
      );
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
    final wavPath = await _echoMic?.stop();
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
          failure: _mapFailure(e, isVoice: true),
        );
      }
      return null;
    } finally {
      unawaited(_deleteTempFile(wavPath));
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
      unawaited(_playEntryAudioAndAlign(refreshed, speed: 1.0));
      return true;
    } on Object catch (e, st) {
      _log.warning('updateSourceAndReRewrite failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(failure: _mapFailure(e, isVoice: false));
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
    await _playEntryAudioAndAlign(entries.first, speed: 1.0);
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
        await _playEntryAudioAndAlign(entry, speed: 1.0);
        return;
      }
    }
  }

  void stopDailyEcho() {
    state = state.copyWith(dailyEchoIds: const [], dailyEchoIndex: 0);
  }

  CraftFailure _failureFromSseError(String message, int? statusCode) {
    if (statusCode == 402 || message.toLowerCase().contains('credit')) {
      return CraftCreditsFailure(CreditsFailure(message));
    }
    if (statusCode == 422 || statusCode == 400) {
      return const CraftEmptyTranscriptFailure();
    }
    return const CraftTranslateFailure();
  }

  CraftFailure _mapFailure(Object error, {required bool isVoice}) {
    if (error is CreditsFailure) return CraftCreditsFailure(error);
    if (error is ApiException && error.statusCode == 402) {
      return CraftCreditsFailure(CreditsFailure.fromApiException(error));
    }
    if (error is SocketException) return const CraftOfflineFailure();
    if (error is ApiException && error.statusCode == 401) {
      return const CraftSignInRequiredFailure();
    }
    return isVoice ? const CraftAsrFailure() : const CraftTranslateFailure();
  }

  static String _baseLanguage(String tag) => tag.split('-').first.toLowerCase();

  Future<Directory> _tempCaptureDir() async {
    final tmp = await getTemporaryDirectory();
    final dir = Directory(p.join(tmp.path, 'craft_captures'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _deleteTempFile(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } on Object {
      return;
    }
  }

  static String _canonicalTargetLocale(String raw) {
    final tag = canonicalMediaLanguageTag(raw);
    return switch (tag) {
      'en' => 'en-US',
      'ja' => 'ja-JP',
      'zh' || 'zh-cn' => 'zh-CN',
      'ko' => 'ko-KR',
      'fr' => 'fr-FR',
      'de' => 'de-DE',
      'es' => 'es-ES',
      'pt' => 'pt-BR',
      'it' => 'it-IT',
      'ru' => 'ru-RU',
      'nb' || 'no' => 'nb-NO',
      _ => tag.contains('-') ? tag : '$tag-${tag.toUpperCase()}',
    };
  }
}
