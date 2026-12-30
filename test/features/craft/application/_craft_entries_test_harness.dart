import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:azure_speech/azure_speech.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/assessment_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_service_providers.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_synthesizer.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../fakes/fake_app_preferences_ctrl.dart';
import '../../../fakes/fake_auth_ctrl.dart';
import '../../../fakes/fake_craft_apis.dart';
import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '../helpers/fake_craft_card_audio_engine.dart';

const kCraftDefaultAppPrefs = AppPreferencesState(
  locale: Locale('en'),
  learningLanguage: 'en-US',
  nativeLanguage: 'zh-CN',
);

const kCraftPaddedUserProfile = UserProfile(
  id: ' u1 ',
  email: 'u1@example.com',
  name: 'U1',
);

const kCraftPrimaryUserProfile = UserProfile(
  id: 'u1',
  email: 'u1@example.com',
  name: 'U1',
);

FakeAuthCtrl newSignedInCraftAuth() =>
    FakeAuthCtrl.signedIn(profile: kCraftPaddedUserProfile);

FakeAuthCtrl newMutableCraftAuth() =>
    FakeAuthCtrl.signedIn(profile: kCraftPrimaryUserProfile);

FakeAppPreferencesCtrl newCraftAppPrefs() =>
    FakeAppPreferencesCtrl(initial: kCraftDefaultAppPrefs);

class StubCraftPrefs extends CraftPreferencesCtrl {
  @override
  CraftPreferences build() => CraftPreferences.defaults;

  @override
  Future<CraftPreferences> load() async => state;

  @override
  Future<void> setVoice(String baseLang, String? voiceId) async {}
}

class FailingAssessmentCapability implements AssessmentCapability {
  @override
  Future<AssessmentResult> assess(AssessmentRequest request) async =>
      throw const ApiException(
        message: 'assessment unavailable',
        statusCode: 500,
      );
}

const _kEchoAssessmentJson = '''
{
  "RecognitionStatus": "Success",
  "Offset": 0,
  "Duration": 10000000,
  "DisplayText": "The timeline is too tight.",
  "NBest": [
    {
      "Confidence": 0.9,
      "Lexical": "the timeline is too tight",
      "ITN": "the timeline is too tight",
      "MaskedITN": "the timeline is too tight",
      "Display": "The timeline is too tight.",
      "PronunciationAssessment": {
        "AccuracyScore": 90,
        "FluencyScore": 88,
        "CompletenessScore": 95,
        "PronScore": 91,
        "ProsodyScore": 80
      },
      "Words": [
        {
          "Word": "timeline",
          "Offset": 0,
          "Duration": 10000000,
          "PronunciationAssessment": {
            "AccuracyScore": 90,
            "ErrorType": "None"
          }
        },
        {
          "Word": "tight",
          "Offset": 10000000,
          "Duration": 5000000,
          "PronunciationAssessment": {
            "AccuracyScore": 55,
            "ErrorType": "Mispronunciation"
          }
        }
      ]
    }
  ]
}''';

AssessmentResult succeedingAssessmentResult() {
  final map = jsonDecode(_kEchoAssessmentJson) as Map<String, dynamic>;
  return AssessmentResult(
    detail: AzurePronunciationAssessmentResult.fromJson(map),
    rawJson: map,
  );
}

final class SucceedingAssessmentCapability implements AssessmentCapability {
  int calls = 0;

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) async {
    calls++;
    return succeedingAssessmentResult();
  }
}

final class GatedAssessmentCapability implements AssessmentCapability {
  final gate = Completer<AssessmentResult>();

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) => gate.future;
}

final class FlakyAssessmentCapability implements AssessmentCapability {
  bool failFirst = true;
  int calls = 0;

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) async {
    calls++;
    if (failFirst) {
      failFirst = false;
      throw const ApiException(
        message: 'assessment unavailable',
        statusCode: 500,
      );
    }
    return succeedingAssessmentResult();
  }
}

final class FakeTakePreview implements RecordingPreviewPlayback {
  final _playing = StreamController<bool>.broadcast();

  String? _loadedPath;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  String? get loadedPath => _loadedPath;

  @override
  Stream<Duration> get position => const Stream.empty();

  @override
  Stream<Duration> get duration => const Stream.empty();

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Future<void> play(String path) async {
    playCalls++;
    _loadedPath = path;
    _playing.add(true);
  }

  @override
  Future<void> playOrPauseTake(String path) async {
    pauseCalls++;
    _playing.add(false);
  }

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> stop() async {
    stopCalls++;
    _loadedPath = null;
    _playing.add(false);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
  }
}

Future<void> awaitCraftPlay(
  Future<String> play, {
  Duration timeout = const Duration(seconds: 20),
}) => play.timeout(
  timeout,
  onTimeout: () => fail('No playback started within $timeout'),
);

ProviderContainer craftTestContainer(
  AppDatabase db, {
  required Directory cacheDir,
  CraftAiApi? craftAiApi,
  CraftEntriesApi? craftEntriesApi,
  CraftSynthesizer? synthesizer,
  CraftLibraryRepository? libraryRepository,
  CraftCardAudioEngine? engine,
  MicCaptureSession Function()? micFactory,
  AssessmentCapability? assessment,
  RecordingPreviewPlayback? takePreview,
  AuthCtrl? auth,
}) => ProviderContainer(
  overrides: [
    appDatabaseProvider.overrideWithValue(db),
    authCtrlProvider.overrideWith(() => auth ?? newSignedInCraftAuth()),
    appPreferencesCtrlProvider.overrideWith(newCraftAppPrefs),
    craftPreferencesCtrlProvider.overrideWith(StubCraftPrefs.new),
    craftAiApiProvider.overrideWithValue(craftAiApi ?? FakeCraftAiApi()),
    craftEntriesApiProvider.overrideWithValue(
      craftEntriesApi ?? FakeCraftEntriesApi(),
    ),
    if (synthesizer != null)
      craftSynthesizerProvider.overrideWithValue(synthesizer),
    if (libraryRepository != null)
      craftLibraryRepositoryProvider.overrideWithValue(libraryRepository),
    craftAudioCacheProvider.overrideWithValue(
      CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1, 2], 200),
        ),
        resolveCacheDir: () async => cacheDir,
      ),
    ),
    craftEntryAlignmentRunnerProvider.overrideWithValue(
      ({required audioFile, required text, required language}) async => null,
    ),
    craftCardAudioEngineFactoryProvider.overrideWithValue(
      () => engine ?? FakeCraftCardAudioEngine(),
    ),
    syncEnqueueProvider.overrideWithValue((type, id, action) async {}),
    vocabularyRepositoryProvider.overrideWithValue(VocabularyRepository(db)),
    if (micFactory != null)
      micCaptureSessionFactoryProvider.overrideWithValue(micFactory),
    if (assessment != null)
      assessmentCapabilityProvider.overrideWithValue(assessment),
    if (takePreview != null)
      recordingPreviewPlayerProvider.overrideWithValue(takePreview),
  ],
);

CraftEntryModel craftEchoEntry(String id) => CraftEntryModel(
  id: id,
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'schedule is tight',
  targetLanguage: 'en-US',
  naturalText: 'The timeline is too tight.',
  conciseText: 'Too tight.',
  formalText: 'Our timeline is quite constrained.',
  createdAt: DateTime.now().toUtc(),
  updatedAt: DateTime.now().toUtc(),
);

Future<void> awaitFileRemoved(File file) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (await file.exists() && DateTime.now().isBefore(deadline)) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

typedef CraftEchoHarness = ({
  AppDatabase db,
  Directory root,
  ProviderContainer container,
  CraftEntriesController ctrl,
  CraftEntryModel model,
  File tempTake,
});

Future<CraftEchoHarness> createCraftEchoHarness({
  AssessmentCapability? assessment,
  RecordingPreviewPlayback? takePreview,
  FakeCraftCardAudioEngine? engine,
  String entryId = 'entry-echo',
  FakeMicRecorder? recorder,
  AuthCtrl? auth,
}) async {
  final db = AppDatabase(executor: NativeDatabase.memory());
  addTearDown(db.close);
  final root = await Directory.systemTemp.createTemp('craft_echo_test_');
  addTearDown(() => deleteTempDir(root));
  final originalPathProvider = PathProviderPlatform.instance;
  PathProviderPlatform.instance = TestPathProvider(root.path);
  addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

  final entry = craftEchoEntry(entryId);
  await db.craftEntryDao.insertRow(entry.toRow());

  final tempTake = File(p.join(root.path, 'echo_take.wav'));
  await tempTake.writeAsBytes(buildPcm16Wav([1000, -1000, 1000]));

  final container = craftTestContainer(
    db,
    cacheDir: root,
    engine: engine,
    micFactory: () => MicCaptureSession(
      recorderFactory: () =>
          recorder ?? (FakeMicRecorder()..stopResult = () => tempTake.path),
    ),
    assessment: assessment,
    takePreview: takePreview,
    auth: auth,
  );
  addTearDown(container.dispose);

  await container.read(authCtrlProvider.future);
  final ctrl = container.read(craftEntriesControllerProvider.notifier);
  final model = CraftEntryModel.fromRow(
    (await db.craftEntryDao.getById(entryId))!,
  );
  return (
    db: db,
    root: root,
    container: container,
    ctrl: ctrl,
    model: model,
    tempTake: tempTake,
  );
}

final class CompleterCraftEntriesApi extends FakeCraftEntriesApi {
  CompleterCraftEntriesApi(this._completer);

  final Completer<Map<String, dynamic>> _completer;

  @override
  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> craftEntry,
  ) => _completer.future;
}

final class CompleterCraftSynthesizer implements CraftSynthesizer {
  CompleterCraftSynthesizer(this._completer);

  final Completer<CraftSynthesisResult> _completer;

  @override
  Future<CraftSynthesisResult> synthesize({
    required String text,
    required String language,
    String? voice,
  }) => _completer.future;
}

final class TrackingCraftLibraryRepository extends CraftLibraryRepository {
  TrackingCraftLibraryRepository(AppDatabase db)
    : super(db, FileStorage(), enqueueSync: (_, _, _) async {});

  int importCalls = 0;

  @override
  Future<String> importCraftedFromText({
    required Uint8List audioBytes,
    required String audioFormat,
    required String learningLanguage,
    String? sourceLanguage,
    required String text,
    required String normalizedText,
    String? primaryTimelineJson,
    String? voice,
    String? titleOverride,
    required String sourceFlag,
    required String signedInUserId,
  }) async {
    importCalls++;
    return 'media-1';
  }
}

final class VoiceRecordingCraftAiApi extends FakeCraftAiApi {
  int voiceCalls = 0;
  int prepareCalls = 0;

  @override
  Future<CraftPreparedDraft> prepareDraft({
    String? text,
    String? audioFilePath,
    List<int>? audioBytes,
    String audioFilename = 'voice.wav',
    required String targetLanguage,
    String? nativeLanguage,
    String? sourceLanguage,
    String? voice,
  }) async {
    prepareCalls++;
    return const CraftPreparedDraft(
      rawText: 'raw voice',
      cleanedText: 'cleaned voice',
      detectedLanguage: 'zh',
      inputMode: CraftInputMode.nativeOrMixed,
      suggestedRoute: CraftSuggestedRoute.card,
      estimatedCredits: CraftEstimatedCredits(
        card: 120,
        libraryAudio: 450,
        extractCards: 380,
      ),
    );
  }

  @override
  Stream<CraftStreamEvent> streamCraftVoice({
    String? audioFilePath,
    List<int>? audioBytes,
    String audioFilename = 'voice.wav',
    required String targetLanguage,
    String? nativeLanguage,
    String? sourceLanguage,
    String? voice,
    String? rawSourceText,
    String? contextNote,
    String? contextChunk,
    Map<String, dynamic>? contextRef,
  }) async* {
    voiceCalls++;
    yield CraftDoneEvent(
      entry: CraftEntryModel(
        id: 'entry-voice-1',
        inputKind: CraftInputKind.voice,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'hello',
        targetLanguage: targetLanguage,
        naturalText: 'Hello there.',
        conciseText: 'Hi.',
        formalText: 'Greetings.',
        createdAt: DateTime.utc(2026, 12, 7, 9),
        updatedAt: DateTime.utc(2026, 12, 7, 9),
      ),
      creditsCharged: 100,
    );
  }
}

final class ControlledStreamCraftAiApi extends FakeCraftAiApi {
  ControlledStreamCraftAiApi(this._stream);

  final Stream<CraftStreamEvent> _stream;

  @override
  Stream<CraftStreamEvent> streamCraftText({
    required String text,
    required String targetLanguage,
    String? nativeLanguage,
    String? voice,
    String? rawSourceText,
    String? contextNote,
    String? contextChunk,
    Map<String, dynamic>? contextRef,
  }) => _stream;
}

final class DraftCapableCraftAiApi extends FakeCraftAiApi {
  int prepareCalls = 0;
  String? lastRawSourceText;
  String? lastContextNote;

  @override
  Future<CraftPreparedDraft> prepareDraft({
    String? text,
    String? audioFilePath,
    List<int>? audioBytes,
    String audioFilename = 'voice.wav',
    required String targetLanguage,
    String? nativeLanguage,
    String? sourceLanguage,
    String? voice,
  }) async {
    prepareCalls++;
    final value = text ?? 'voice text';
    return CraftPreparedDraft(
      rawText: 'raw: $value',
      cleanedText: value,
      detectedLanguage: 'zh',
      inputMode: CraftInputMode.nativeOrMixed,
      suggestedRoute: value.length > 250
          ? CraftSuggestedRoute.longLibrary
          : CraftSuggestedRoute.card,
      estimatedCredits: const CraftEstimatedCredits(
        card: 120,
        libraryAudio: 450,
        extractCards: 380,
      ),
    );
  }

  @override
  Future<CraftLongPassageResult> runLongPassage({
    required String text,
    required String targetLanguage,
    required String mode,
    String? nativeLanguage,
    String? sourceLanguage,
    String? contextNote,
    String? voice,
    String? inputKind,
    String? rawSourceText,
  }) async {
    if (mode == 'library_script') {
      return CraftLongLibraryScriptResult(
        title: 'Adapted Title',
        sourceText: text,
        translatedText: 'Adapted spoken English script.',
        targetLanguage: targetLanguage,
        sentenceCount: 4,
        estimatedTtsCredits: 220,
      );
    }
    final now = DateTime.utc(2026, 12, 29, 10);
    return CraftLongExtractCardsResult(
      entries: [
        CraftEntryModel(
          id: 'extracted-1',
          inputKind: CraftInputKind.text,
          inputMode: CraftInputMode.nativeOrMixed,
          sourceText: 'point one',
          rawSourceText: rawSourceText,
          contextNote: contextNote,
          reRewriteWaiverAvailable: true,
          targetLanguage: targetLanguage,
          naturalText: 'First natural line.',
          conciseText: 'First line.',
          formalText: 'First formal line.',
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
  }

  @override
  Stream<CraftStreamEvent> streamCraftText({
    required String text,
    required String targetLanguage,
    String? nativeLanguage,
    String? voice,
    String? rawSourceText,
    String? contextNote,
    String? contextChunk,
    Map<String, dynamic>? contextRef,
  }) {
    lastRawSourceText = rawSourceText;
    lastContextNote = contextNote;
    return super.streamCraftText(
      text: text,
      targetLanguage: targetLanguage,
      nativeLanguage: nativeLanguage,
      voice: voice,
      rawSourceText: rawSourceText,
      contextNote: contextNote,
      contextChunk: contextChunk,
      contextRef: contextRef,
    );
  }
}

final class RecordingUpdateCraftEntriesApi extends FakeCraftEntriesApi {
  Map<String, dynamic>? lastBody;

  @override
  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> craftEntry,
  ) async {
    lastBody = craftEntry;
    final now = DateTime.utc(2026, 12, 29, 10, 5).toIso8601String();
    return {
      'id': id,
      'input_kind': 'text',
      'input_mode': 'native_or_mixed',
      'source_text': craftEntry['sourceText'],
      'context_note': craftEntry['contextNote'],
      'target_language': 'en-US',
      'natural_text': 'Updated line.',
      'concise_text': 'Updated.',
      'formal_text': 'Updated formally.',
      'created_at': now,
      'updated_at': now,
    };
  }
}

final class GatedStopFakeMicRecorder extends FakeMicRecorder {
  GatedStopFakeMicRecorder(this.stopGate);

  final Completer<void> stopGate;

  @override
  Future<String?> stop() async {
    await stopGate.future;
    return super.stop();
  }
}

final class FakeTimer implements Timer {
  FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _active = true;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }

  @override
  int get tick => 0;

  @override
  void cancel() {
    _active = false;
  }

  @override
  bool get isActive => _active;
}
