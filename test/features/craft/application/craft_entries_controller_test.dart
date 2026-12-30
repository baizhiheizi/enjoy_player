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
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/application/ai_result_cache.dart';
import 'package:enjoy_player/features/ai/domain/ai_kind.dart';
import 'package:enjoy_player/features/ai/domain/models/translation_result.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/application/tier_reconcile_provider.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/assessment_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_arbiter.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import '../helpers/fake_craft_card_audio_engine.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_service_providers.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_synthesizer.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:record/record.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';

class _SignedInAuth extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: ' u1 ', email: 'u1@example.com', name: 'U1'),
  );
}

class _MutableAuthCtrl extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'u1@example.com', name: 'U1'),
  );

  void switchTo(String userId) {
    state = AsyncData<AuthState>(
      AuthSignedIn(
        profile: UserProfile(
          id: userId,
          email: '$userId@example.com',
          name: userId,
        ),
      ),
    );
  }

  void forceSignOut() {
    state = const AsyncData<AuthState>(AuthSignedOut());
  }
}

class _FakeAppPrefs extends AppPreferencesCtrl {
  @override
  Future<AppPreferencesState> build() async => const AppPreferencesState(
    locale: Locale('en'),
    learningLanguage: 'en-US',
    nativeLanguage: 'zh-CN',
  );
}

class _StubCraftPrefs extends CraftPreferencesCtrl {
  @override
  CraftPreferences build() => CraftPreferences.defaults;

  @override
  Future<CraftPreferences> load() async => state;

  @override
  Future<void> setVoice(String baseLang, String? voiceId) async {}
}

class _FakeCraftAiApi extends CraftAiApi {
  _FakeCraftAiApi()
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );

  @override
  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async =>
      const CraftVoicesCatalog(
        voices: kFallbackCraftVoices,
        proUnlocked: false,
        defaultVoice: 'en-US-AvaMultilingualNeural',
        canonicalLocale: 'en-US',
      );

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
  }) async* {
    final now = DateTime.utc(2026, 12, 7, 9);
    yield CraftEntryCreatedEvent(id: 'entry-1', createdAt: now);
    yield CraftSourceEvent(
      sourceText: text,
      detectedLanguage: 'zh',
      inputMode: CraftInputMode.nativeOrMixed,
    );
    yield const CraftRewriteDoneEvent(
      inputMode: CraftInputMode.nativeOrMixed,
      naturalText: 'The timeline is too tight.',
      conciseText: 'Too tight.',
      formalText: 'Our timeline is quite constrained.',
      highlights: [CraftHighlight(phrase: 'too tight', note: '时间太紧')],
      tip: 'Use tight for deadlines.',
    );
    yield const CraftAudioReadyEvent(
      variant: CraftVariant.natural,
      voice: 'en-US-AvaMultilingualNeural',
      speed: 1.0,
      audioUrl: 'https://enjoy.test/audio/natural.mp3',
      durationMs: 1100,
    );
    yield CraftDoneEvent(
      entry: CraftEntryModel(
        id: 'entry-1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: text,
        targetLanguage: targetLanguage,
        naturalText: 'The timeline is too tight.',
        conciseText: 'Too tight.',
        formalText: 'Our timeline is quite constrained.',
        highlights: const [CraftHighlight(phrase: 'too tight', note: '时间太紧')],
        tip: 'Use tight for deadlines.',
        voice: 'en-US-AvaMultilingualNeural',
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/natural.mp3',
            durationMs: 1100,
          ),
        },
        createdAt: now,
        updatedAt: now,
      ),
      creditsCharged: 168,
    );
  }
}

class _ScriptedCraftAiApi extends CraftAiApi {
  _ScriptedCraftAiApi({this.events = const [], this.throwAfterEvents = false})
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );

  final List<CraftStreamEvent> events;
  final bool throwAfterEvents;

  @override
  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async =>
      const CraftVoicesCatalog(
        voices: kFallbackCraftVoices,
        proUnlocked: false,
        defaultVoice: 'en-US-AvaMultilingualNeural',
        canonicalLocale: 'en-US',
      );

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
  }) async* {
    for (final event in events) {
      yield event;
    }
    if (throwAfterEvents) {
      throw const SocketException('transport dropped mid-stream');
    }
  }
}

class _FailingAssessmentCapability implements AssessmentCapability {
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

AssessmentResult _succeedingAssessmentResult() {
  final map = jsonDecode(_kEchoAssessmentJson) as Map<String, dynamic>;
  return AssessmentResult(
    detail: AzurePronunciationAssessmentResult.fromJson(map),
    rawJson: map,
  );
}

final class _SucceedingAssessmentCapability implements AssessmentCapability {
  int calls = 0;

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) async {
    calls++;
    return _succeedingAssessmentResult();
  }
}

final class _GatedAssessmentCapability implements AssessmentCapability {
  final gate = Completer<AssessmentResult>();

  @override
  Future<AssessmentResult> assess(AssessmentRequest request) => gate.future;
}

final class _FlakyAssessmentCapability implements AssessmentCapability {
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
    return _succeedingAssessmentResult();
  }
}

final class _FakeTakePreview implements RecordingPreviewPlayback {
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

class _FakeCraftEntriesApi extends CraftEntriesApi {
  _FakeCraftEntriesApi()
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );

  @override
  Future<Map<String, dynamic>> synthesize(
    String id, {
    required String variant,
    String? voice,
    double speed = 1.0,
  }) async {
    return {
      'variant': variant,
      'audioUrl': 'https://enjoy.test/audio/$variant.mp3',
      'durationMs': 800,
    };
  }
}

Future<void> _awaitPlay(
  Future<String> play, {
  Duration timeout = const Duration(seconds: 20),
}) => play.timeout(
  timeout,
  onTimeout: () => fail('No playback started within $timeout'),
);

ProviderContainer _craftContainer(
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
    authCtrlProvider.overrideWith(() => auth ?? _SignedInAuth()),
    appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
    craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
    craftAiApiProvider.overrideWithValue(craftAiApi ?? _FakeCraftAiApi()),
    craftEntriesApiProvider.overrideWithValue(
      craftEntriesApi ?? _FakeCraftEntriesApi(),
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

CraftEntryModel _echoEntry(String id) => CraftEntryModel(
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

Future<void> _awaitFileRemoved(File file) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (await file.exists() && DateTime.now().isBefore(deadline)) {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  test('Mini-Echo blocks the voice prompt and preserves text input', () {
    const state = CraftEntriesState(recordingEchoEntryId: 'take');
    expect(state.voiceBlocked, isTrue);
    expect(state.textBlocked, isFalse);
  });

  test(
    'submitText streams, persists to Drift, auto-plays, switches variant, saves chunk, and supports undo delete',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_cache_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final engine = FakeCraftCardAudioEngine();
      final syncCalls = <(SyncEntityType, String, SyncAction)>[];
      final cache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1, 2], 200),
        ),
        resolveCacheDir: () async => tempDir,
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuth.new),
          appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
          craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
          craftAudioCacheProvider.overrideWithValue(cache),
          craftEntryAlignmentRunnerProvider.overrideWithValue(
            ({required audioFile, required text, required language}) async =>
                null,
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(() => engine),
          syncEnqueueProvider.overrideWithValue((type, id, action) async {
            syncCalls.add((type, id, action));
          }),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);

      final autoPlay = engine.played.first;
      await ctrl.submitText('排期太紧');
      await _awaitPlay(autoPlay);

      final saved = await db.craftEntryDao.getById('entry-1');
      expect(saved, isNotNull);
      expect(saved!.naturalText, 'The timeline is too tight.');
      expect(engine.playedPaths.length, 1);

      final model = CraftEntryModel.fromRow(saved);
      final variantPlay = engine.played.first;
      await ctrl.switchVariant(model, CraftVariant.concise);
      await _awaitPlay(variantPlay);
      final switched = await db.craftEntryDao.getById('entry-1');
      expect(switched!.activeVariant, 'concise');
      expect(engine.playedPaths.length, 2);

      final ok = await ctrl.saveHighlightChunk(
        model,
        const CraftHighlight(phrase: 'too tight', note: '时间太紧'),
      );
      expect(ok, isTrue);
      final vocab = await db.vocabularyItemDao.listAll();
      expect(vocab.any((v) => v.word == 'too tight'), isTrue);

      await ctrl.softDeleteEntry(CraftEntryModel.fromRow(switched));
      expect((await db.craftEntryDao.listActiveEntries()), isEmpty);
      await ctrl.undoDelete('entry-1');
      expect((await db.craftEntryDao.listActiveEntries()).length, 1);
    },
  );

  test(
    'disposing the controller clears the capture flag without throwing',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_dispose_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(_SignedInAuth.new),
          appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
          craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
          craftAudioCacheProvider.overrideWithValue(
            CraftAudioCache(
              httpClient: MockClient(
                (_) async => http.Response.bytes([73, 68, 51], 200),
              ),
              resolveCacheDir: () async => tempDir,
            ),
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(
            FakeCraftCardAudioEngine.new,
          ),
          syncEnqueueProvider.overrideWithValue((type, id, action) async {}),
        ],
      );

      container.read(craftEntriesControllerProvider.notifier);
      craftCaptureActive.value = true;
      addTearDown(() => craftCaptureActive.value = false);

      container.dispose();

      expect(craftCaptureActive.value, isFalse);
    },
  );

  test(
    'a CraftErrorEvent maps 402 to the credits failure and clears the streaming card',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_sse_error_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final container = _craftContainer(
        db,
        cacheDir: tempDir,
        craftAiApi: _ScriptedCraftAiApi(
          events: [
            CraftEntryCreatedEvent(
              id: 'entry-err',
              createdAt: DateTime.utc(2026, 12, 7, 10),
            ),
            const CraftErrorEvent(
              error: 'insufficient_credits',
              message: 'not enough credits',
              statusCode: 402,
            ),
          ],
        ),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await ctrl.submitText('排期太紧');

      final state = container.read(craftEntriesControllerProvider);
      expect(state.failure, isA<CraftCreditsFailure>());
      expect(state.streamingEntry, isNull);
      expect(state.streamingStatus, isNull);
      expect(await db.craftEntryDao.getById('entry-err'), isNull);
    },
  );

  test(
    'a transport failure mid-stream maps SocketException to the offline failure',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_sse_offline_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final container = _craftContainer(
        db,
        cacheDir: tempDir,
        craftAiApi: _ScriptedCraftAiApi(
          events: [
            CraftEntryCreatedEvent(
              id: 'entry-net',
              createdAt: DateTime.utc(2026, 12, 7, 10),
            ),
          ],
          throwAfterEvents: true,
        ),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await ctrl.submitText('排期太紧');

      final state = container.read(craftEntriesControllerProvider);
      expect(state.failure, isA<CraftOfflineFailure>());
      expect(state.streamingEntry, isNull);
      expect(state.streamingStatus, isNull);
      expect(await db.craftEntryDao.getById('entry-net'), isNull);
    },
  );

  test(
    'denied mic permission fails capture with the ASR failure and releases the global capture flag',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp(
        'craft_capture_perm_test_',
      );
      addTearDown(() => deleteTempDir(root));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

      final container = _craftContainer(
        db,
        cacheDir: root,
        micFactory: () => MicCaptureSession(
          recorderFactory: () => FakeMicRecorder()..permissionGranted = false,
        ),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await ctrl.startVoiceCapture();

      final state = container.read(craftEntriesControllerProvider);
      expect(state.isCapturing, isFalse);
      expect(state.failure, isA<CraftAsrFailure>());
      expect(craftCaptureActive.value, isFalse);
    },
  );

  test(
    'a failed Mini-Echo assessment surfaces the ASR failure and clears assessing state',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp(
        'craft_echo_assess_test_',
      );
      addTearDown(() => deleteTempDir(root));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(root.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

      final entry = _echoEntry('entry-echo');
      await db.craftEntryDao.insertRow(entry.toRow());

      final tempTake = File(p.join(root.path, 'echo_take.wav'));
      await tempTake.writeAsBytes(buildPcm16Wav(const [1000, -1000, 1000]));

      final container = _craftContainer(
        db,
        cacheDir: root,
        micFactory: () => MicCaptureSession(
          recorderFactory: () =>
              FakeMicRecorder()..stopResult = () => tempTake.path,
        ),
        assessment: _FailingAssessmentCapability(),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      final model = CraftEntryModel.fromRow(
        (await db.craftEntryDao.getById('entry-echo'))!,
      );

      await ctrl.startMiniEcho(model);
      expect(
        container.read(craftEntriesControllerProvider).recordingEchoEntryId,
        'entry-echo',
      );

      final feedback = await ctrl.stopMiniEchoAndAssess(model);

      expect(feedback, isNull);
      final state = container.read(craftEntriesControllerProvider);
      expect(state.assessingEchoEntryId, isNull);
      expect(state.recordingEchoEntryId, isNull);
      expect(state.failure, isA<CraftAsrFailure>());
      final row = await db.craftEntryDao.getById('entry-echo');
      expect(row!.bestPronunciationScore, isNull);
      expect(row.practiceCount, 0);
    },
  );

  test(
    'daily echo steps through today entries and stops after the last one',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_daily_echo_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final nowLocal = DateTime.now().toLocal();
      final todayStart = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
      final first = _echoEntry('entry-d1').copyWith(
        createdAt: todayStart.add(const Duration(seconds: 1)).toUtc(),
        updatedAt: todayStart.add(const Duration(seconds: 1)).toUtc(),
      );
      final second = _echoEntry('entry-d2').copyWith(
        createdAt: todayStart.add(const Duration(seconds: 2)).toUtc(),
        updatedAt: todayStart.add(const Duration(seconds: 2)).toUtc(),
      );
      await db.craftEntryDao.insertRow(first.toRow());
      await db.craftEntryDao.insertRow(second.toRow());

      final engine = FakeCraftCardAudioEngine();
      final container = _craftContainer(db, cacheDir: tempDir, engine: engine);
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      final models = [
        CraftEntryModel.fromRow((await db.craftEntryDao.getById('entry-d1'))!),
        CraftEntryModel.fromRow((await db.craftEntryDao.getById('entry-d2'))!),
      ];

      final firstPlay = engine.played.first;
      await ctrl.startDailyEcho();
      var state = container.read(craftEntriesControllerProvider);
      expect(state.isDailyEchoActive, isTrue);
      expect(state.dailyEchoIds, ['entry-d1', 'entry-d2']);
      expect(state.dailyEchoIndex, 0);
      await _awaitPlay(firstPlay);

      final secondPlay = engine.played.first;
      await ctrl.nextDailyEcho(models);
      state = container.read(craftEntriesControllerProvider);
      expect(state.dailyEchoIndex, 1);
      await _awaitPlay(secondPlay);
      expect(engine.playedPaths.length, 2);

      await ctrl.nextDailyEcho(models);
      state = container.read(craftEntriesControllerProvider);
      expect(state.isDailyEchoActive, isFalse);
      expect(state.dailyEchoIndex, 0);
    },
  );

  group('Mini-Echo take retention and focused hotkey actions', () {
    Future<
      ({
        AppDatabase db,
        Directory root,
        ProviderContainer container,
        CraftEntriesController ctrl,
        CraftEntryModel model,
        File tempTake,
      })
    >
    echoHarness({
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

      final entry = _echoEntry(entryId);
      await db.craftEntryDao.insertRow(entry.toRow());

      final tempTake = File(p.join(root.path, 'echo_take.wav'));
      await tempTake.writeAsBytes(buildPcm16Wav([1000, -1000, 1000]));

      final container = _craftContainer(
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

    test(
      'successful Mini-Echo retains the take and persists the full assessment',
      () async {
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
        );

        await h.ctrl.startMiniEcho(h.model);
        final feedback = await h.ctrl.stopMiniEchoAndAssess(h.model);

        expect(feedback, isNotNull);
        expect(feedback!.score, 91);
        expect(feedback.detail, isNotNull);
        expect(feedback.wordScores['tight']?.accuracy, 55);
        expect(feedback.takePath, isNotNull);
        expect(await File(feedback.takePath!).exists(), isTrue);
        expect(feedback.takePath, contains('craft_takes'));
        expect(await h.tempTake.exists(), isFalse);

        final row = await h.db.craftEntryDao.getById('entry-echo');
        expect(row!.bestPronunciationScore, 91);
        expect(row.practiceCount, 1);
        expect(row.lastAssessmentJson, contains('PronScore'));
        expect(row.lastAssessmentVariant, 'natural');
        expect(row.lastTakePath, feedback.takePath);

        final reloaded = CraftEntryModel.fromRow(row);
        final stored = craftStoredMiniEchoFeedback(reloaded);
        expect(stored, isNotNull);
        expect(stored!.detail, isNotNull);
        expect(stored.score, 91);

        final state = h.container.read(craftEntriesControllerProvider);
        expect(miniEchoFeedbackFor(state, reloaded)?.score, 91);
        expect(
          miniEchoFeedbackFor(
            state,
            reloaded.copyWith(activeVariant: CraftVariant.concise),
          ),
          isNull,
        );

        await h.ctrl.switchVariant(reloaded, CraftVariant.concise);
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (h.ctrl.hasViewableAssessmentFor('entry-echo') &&
            DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }
        expect(h.ctrl.hasViewableAssessmentFor('entry-echo'), isFalse);
        expect(h.ctrl.hasTakeFor('entry-echo'), isTrue);
      },
    );

    test(
      'failed assessment still retains the take and can be re-scored later',
      () async {
        final h = await echoHarness(assessment: _FlakyAssessmentCapability());

        await h.ctrl.startMiniEcho(h.model);
        final failed = await h.ctrl.stopMiniEchoAndAssess(h.model);

        expect(failed, isNull);
        final row = await h.db.craftEntryDao.getById('entry-echo');
        expect(row!.lastAssessmentJson, isNull);
        expect(row.lastTakePath, isNotNull);
        expect(await File(row.lastTakePath!).exists(), isTrue);
        expect(row.practiceCount, 0);

        final rescored = await h.ctrl.assessRetainedTake(h.model);
        expect(rescored?.score, 91);
        final rescoredRow = await h.db.craftEntryDao.getById('entry-echo');
        expect(rescoredRow!.lastAssessmentJson, contains('PronScore'));
        expect(rescoredRow.practiceCount, 1);
      },
    );

    test(
      'focused entry drives toggle play and recording equivalents',
      () async {
        final engine = FakeCraftCardAudioEngine();
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
          engine: engine,
        );

        final play = engine.played.first;
        h.ctrl.focusEntry(h.model.id);
        await h.ctrl.toggleFocusedPlay();
        await _awaitPlay(play);
        var state = h.container.read(craftEntriesControllerProvider);
        expect(state.focusedEntryId, h.model.id);
        expect(state.playingEntryId, h.model.id);

        await h.ctrl.toggleFocusedPlay();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingEntryId, isNull);
        expect(engine.pauseCount, 1);
        expect(engine.stopCount, 0);
        expect(engine.isPaused, isTrue);

        await h.ctrl.toggleFocusedPlay();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingEntryId, h.model.id);
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(1));
        expect(engine.isPaused, isFalse);

        await h.ctrl.toggleFocusedPlay();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingEntryId, isNull);
        expect(engine.pauseCount, 2);

        await h.ctrl.toggleFocusedMiniEcho();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, h.model.id);
        expect(craftCaptureActive.value, isTrue);
        expect(engine.stopCount, 1);

        await h.ctrl.cancelMiniEcho(h.model.id);
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, isNull);
        expect(craftCaptureActive.value, isFalse);

        final replay = engine.played.first;
        await h.ctrl.toggleFocusedPlay();
        await _awaitPlay(replay);
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(2));
      },
    );

    test(
      'toggleFocusedPlay scopes 0.85 speed to the active or paused entry',
      () async {
        final engine = FakeCraftCardAudioEngine();
        final h = await echoHarness(engine: engine);
        final entryB = _echoEntry('entry-b');
        await h.db.craftEntryDao.insertRow(entryB.toRow());
        final modelB = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-b'))!,
        );

        final playA = engine.played.first;
        await h.ctrl.togglePlay(h.model, speed: 0.85);
        await _awaitPlay(playA);
        expect(
          h.container.read(craftEntriesControllerProvider).playingSpeed,
          0.85,
        );

        await h.ctrl.togglePlay(h.model, speed: 0.85);
        expect(engine.isPaused, isTrue);

        h.ctrl.focusEntry(h.model.id);
        await h.ctrl.toggleFocusedPlay();
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(1));
        expect(
          h.container.read(craftEntriesControllerProvider).playingSpeed,
          0.85,
        );

        await h.ctrl.toggleFocusedPlay();
        expect(engine.isPaused, isTrue);

        final playB = engine.played.first;
        h.ctrl.focusEntry(modelB.id);
        await h.ctrl.toggleFocusedPlay();
        await _awaitPlay(playB);
        expect(engine.resumeCount, 1);
        expect(engine.playedPaths, hasLength(2));
        final stateB = h.container.read(craftEntriesControllerProvider);
        expect(stateB.playingEntryId, modelB.id);
        expect(stateB.playingSpeed, 1.0);
      },
    );

    test(
      'soft deleting a paused entry stops playback and clears paused state',
      () async {
        final engine = FakeCraftCardAudioEngine();
        final h = await echoHarness(engine: engine);

        final play = engine.played.first;
        await h.ctrl.togglePlay(h.model);
        await _awaitPlay(play);
        await h.ctrl.togglePlay(h.model);
        expect(engine.pauseCount, 1);
        expect(engine.stopCount, 0);

        await h.ctrl.softDeleteEntry(h.model);
        expect(engine.stopCount, 1);
        expect(engine.isPaused, isFalse);
      },
    );

    test(
      'toggleTakePlayback plays the retained take and toggles pause',
      () async {
        final preview = _FakeTakePreview();
        addTearDown(preview.dispose);
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
          takePreview: preview,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final model = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-echo'))!,
        );

        await h.ctrl.toggleTakePlayback(model);
        expect(preview.playCalls, 1);
        expect(preview.loadedPath, model.lastTakePath);
        var state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingTakeEntryId, model.id);

        await h.ctrl.toggleTakePlayback(model);
        expect(preview.pauseCalls, 1);
        await pumpEventQueue();
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.playingTakeEntryId, isNull);
      },
    );

    test('finalized delete removes the retained take; undo keeps it', () async {
      final timers = <_FakeTimer>[];
      final h = await echoHarness(
        assessment: _SucceedingAssessmentCapability(),
      );
      h.ctrl.tombstoneTimerFactory = (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      };

      await h.ctrl.startMiniEcho(h.model);
      await h.ctrl.stopMiniEchoAndAssess(h.model);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      final takeFile = File(row!.lastTakePath!);
      expect(await takeFile.exists(), isTrue);

      await h.ctrl.softDeleteEntry(h.model);
      expect(await takeFile.exists(), isTrue);

      await h.ctrl.undoDelete(h.model.id);
      timers.single.fire();
      await pumpEventQueue();
      expect(await takeFile.exists(), isTrue);

      await h.ctrl.softDeleteEntry(h.model);
      timers.last.fire();
      await _awaitFileRemoved(takeFile);
      expect(await takeFile.exists(), isFalse);
    });

    test('a hostile entry id cannot escape the takes directory', () async {
      final h = await echoHarness(
        assessment: _SucceedingAssessmentCapability(),
        entryId: '../evil',
      );

      await h.ctrl.startMiniEcho(h.model);
      final feedback = await h.ctrl.stopMiniEchoAndAssess(h.model);

      expect(feedback?.takePath, isNotNull);
      final takesDir = p.join(h.root.path, 'craft_takes');
      expect(p.isWithin(takesDir, feedback!.takePath!), isTrue);
      expect(await File(feedback.takePath!).exists(), isTrue);
    });

    test(
      'cancelling a pending Mini-Echo start discards the late start',
      () async {
        final recorder = GatedFakeMicRecorder();
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
          recorder: recorder,
        );

        final startFuture = h.ctrl.startMiniEcho(h.model);
        final started = DateTime.now().add(const Duration(seconds: 5));
        while (recorder.startedPaths.isEmpty &&
            DateTime.now().isBefore(started)) {
          await pumpEventQueue();
        }
        var state = h.container.read(craftEntriesControllerProvider);
        expect(state.startingEchoEntryId, h.model.id);
        expect(craftCaptureActive.value, isTrue);
        expect(recorder.startedPaths, hasLength(1));

        await h.ctrl.startMiniEcho(h.model);
        expect(recorder.startedPaths, hasLength(1));

        await h.ctrl.cancelMiniEcho(h.model.id);
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.startingEchoEntryId, isNull);
        expect(craftCaptureActive.value, isFalse);

        recorder.startGate.complete();
        await startFuture;
        state = h.container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, isNull);
        expect(state.startingEchoEntryId, isNull);
        expect(recorder.stopCalls, greaterThanOrEqualTo(1));
      },
    );

    test('an assessment landing after delete does not resurrect', () async {
      final gated = _GatedAssessmentCapability();
      final h = await echoHarness(assessment: gated);

      await h.ctrl.startMiniEcho(h.model);
      final stopFuture = h.ctrl.stopMiniEchoAndAssess(h.model);
      await pumpEventQueue();
      expect(
        h.container.read(craftEntriesControllerProvider).assessingEchoEntryId,
        h.model.id,
      );

      await h.ctrl.softDeleteEntry(h.model);
      gated.gate.complete(_succeedingAssessmentResult());
      final feedback = await stopFuture;

      expect(feedback, isNull);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      expect(row!.deletedAt, isNotNull);
      expect(row.lastAssessmentJson, isNull);
      expect(row.bestPronunciationScore, isNull);
    });

    test('an assessment landing after account switch is discarded', () async {
      final gated = _GatedAssessmentCapability();
      final auth = _MutableAuthCtrl();
      final h = await echoHarness(assessment: gated, auth: auth);

      await h.ctrl.startMiniEcho(h.model);
      final stopFuture = h.ctrl.stopMiniEchoAndAssess(h.model);
      await pumpEventQueue();
      expect(
        h.container.read(craftEntriesControllerProvider).assessingEchoEntryId,
        h.model.id,
      );

      auth.switchTo('u2');
      gated.gate.complete(_succeedingAssessmentResult());
      final feedback = await stopFuture;

      expect(feedback, isNull);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      expect(row!.lastAssessmentJson, isNull);
      expect(row.bestPronunciationScore, isNull);
      expect(row.practiceCount, 0);
    });

    test(
      'A-B-A resets billing and lookup state and discards the earlier Craft assessment',
      () async {
        final gated = _GatedAssessmentCapability();
        final auth = _MutableAuthCtrl();
        final h = await echoHarness(assessment: gated, auth: auth);

        final c = h.container;
        c.read(storeIapCtrlProvider);
        final tier = c.read(tierReconcileCtrlProvider.notifier);
        tier.markPurchasePending();
        final cache = c.read(aiTranslationCacheProvider);
        await cache.remember(
          kind: AiKind.translation,
          key: 'a',
          value: const TranslationResult(
            translatedText: 'A',
            targetLanguage: 'en',
          ),
        );
        final session = c.read(accountSessionCtrlProvider);
        await h.ctrl.startMiniEcho(h.model);
        final stopFuture = h.ctrl.stopMiniEchoAndAssess(h.model);
        await pumpEventQueue();
        expect(
          h.container.read(craftEntriesControllerProvider).assessingEchoEntryId,
          h.model.id,
        );

        auth.switchTo('u2');
        expect(session.isCurrent, isFalse);
        expect(tier.hasPendingPurchase, isFalse);
        expect(cache.peek(kind: AiKind.translation, key: 'a'), isNull);
        auth.switchTo('u1');
        expect(c.read(accountSessionCtrlProvider).epoch, session.epoch + 2);
        gated.gate.complete(_succeedingAssessmentResult());
        final feedback = await stopFuture;

        expect(feedback, isNull);
        final row = await h.db.craftEntryDao.getById('entry-echo');
        expect(row!.lastAssessmentJson, isNull);
        expect(row.bestPronunciationScore, isNull);
        expect(row.practiceCount, 0);
      },
    );

    test('a failed take keeps its recorded variant for later retry', () async {
      final capability = _FlakyAssessmentCapability();
      final h = await echoHarness(assessment: capability);

      await h.ctrl.startMiniEcho(h.model);
      final failed = await h.ctrl.stopMiniEchoAndAssess(h.model);
      expect(failed, isNull);

      var row = await h.db.craftEntryDao.getById('entry-echo');
      expect(row!.lastAssessmentVariant, 'natural');
      expect(row.lastTakePath, isNotNull);

      await h.ctrl.switchVariant(
        CraftEntryModel.fromRow(row),
        CraftVariant.concise,
      );
      row = await h.db.craftEntryDao.getById('entry-echo');
      final switched = CraftEntryModel.fromRow(row!);
      final retry = await h.ctrl.assessRetainedTake(switched);
      expect(retry, isNull);
      expect(capability.calls, 1);
    });

    test(
      'active Mini-Echo excludes card, take preview and voice capture',
      () async {
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
        );
        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.togglePlay(h.model);
        await h.ctrl.toggleTakePlayback(h.model);
        await h.ctrl.startVoiceCapture();
        final current = h.container.read(craftEntriesControllerProvider);
        expect(current.recordingEchoEntryId, h.model.id);
        expect(current.playingEntryId, isNull);
        expect(current.playingTakeEntryId, isNull);
        expect(current.isCapturing, isFalse);
        await h.ctrl.cancelMiniEcho(h.model.id);
      },
    );
    test('orphaned takes are swept on sign-in while referenced '
        'takes survive', () async {
      final auth = _MutableAuthCtrl();
      final h = await echoHarness(
        assessment: _SucceedingAssessmentCapability(),
        auth: auth,
      );

      await h.ctrl.startMiniEcho(h.model);
      await h.ctrl.stopMiniEchoAndAssess(h.model);
      final row = await h.db.craftEntryDao.getById('entry-echo');
      final referenced = File(row!.lastTakePath!);
      final orphan = File(
        p.join(h.root.path, 'craft_takes', 'u1', 'craft_echo_orphan.wav'),
      );
      await orphan.parent.create(recursive: true);
      await orphan.writeAsBytes(const [9]);

      auth.switchTo('u1');
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (await orphan.exists() && DateTime.now().isBefore(deadline)) {
        await pumpEventQueue();
      }

      expect(await orphan.exists(), isFalse);
      expect(await referenced.exists(), isTrue);
    });

    test(
      'orphan sweep is scoped per account and preserves other users takes',
      () async {
        final auth = _MutableAuthCtrl();
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
          auth: auth,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final u1Row = await h.db.craftEntryDao.getById('entry-echo');
        final u1Take = File(u1Row!.lastTakePath!);
        expect(
          p.isWithin(p.join(h.root.path, 'craft_takes', 'u1'), u1Take.path),
          isTrue,
        );
        expect(await u1Take.exists(), isTrue);

        final u2Orphan = File(
          p.join(h.root.path, 'craft_takes', 'u2', 'craft_echo_stale.wav'),
        );
        await u2Orphan.parent.create(recursive: true);
        await u2Orphan.writeAsBytes(const [7]);

        auth.switchTo('u2');
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await u2Orphan.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await u2Orphan.exists(), isFalse);
        expect(await u1Take.exists(), isTrue);
      },
    );

    test(
      'voice capture records WAV and release or cancel mid-startup discards late recorder',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_pending_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final gated1 = GatedFakeMicRecorder();
        final gated2 = GatedFakeMicRecorder();
        final ready = FakeMicRecorder();
        var micIndex = 0;
        final sessionRecorders = [gated1, gated2, ready];

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final assigned = micIndex < sessionRecorders.length
                ? sessionRecorders[micIndex++]
                : FakeMicRecorder();
            var used = false;
            return MicCaptureSession(
              recorderFactory: () {
                if (!used) {
                  used = true;
                  return assigned;
                }
                return FakeMicRecorder();
              },
            );
          },
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final releaseStartFuture = ctrl.startVoiceCapture();
        while (gated1.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        var state = container.read(craftEntriesControllerProvider);
        expect(state.isStartingCapture, isTrue);
        expect(state.isCapturing, isFalse);
        expect(craftCaptureActive.value, isTrue);
        expect(gated1.lastConfig?.encoder, AudioEncoder.wav);
        expect(gated1.startedPaths.single, endsWith('.wav'));

        await ctrl.stopAndSubmitVoice();
        state = container.read(craftEntriesControllerProvider);
        expect(state.isStartingCapture, isFalse);
        expect(state.isCapturing, isFalse);
        expect(craftCaptureActive.value, isFalse);

        gated1.startGate.complete();
        await releaseStartFuture;
        expect(gated1.stopCalls, greaterThanOrEqualTo(1));
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isFalse,
        );

        final cancelStartFuture = ctrl.startVoiceCapture();
        while (gated2.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        expect(
          container.read(craftEntriesControllerProvider).isStartingCapture,
          isTrue,
        );

        await ctrl.cancelCapture();
        expect(
          container.read(craftEntriesControllerProvider).isStartingCapture,
          isFalse,
        );

        gated2.startGate.complete();
        await cancelStartFuture;
        expect(gated2.stopCalls, greaterThanOrEqualTo(1));
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isFalse,
        );

        await ctrl.startVoiceCapture();
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isTrue,
        );
        expect(ready.startedPaths.single, endsWith('.wav'));
      },
    );

    test(
      'restarting Mini-Echo after cancelling a pending start does not kill the new recorder',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_restart_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = _echoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());
        final gated = GatedFakeMicRecorder();
        final fresh = FakeMicRecorder();
        var micIndex = 0;
        final sessionRecorders = [gated, fresh];

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final assigned = micIndex < sessionRecorders.length
                ? sessionRecorders[micIndex++]
                : FakeMicRecorder();
            var used = false;
            return MicCaptureSession(
              recorderFactory: () {
                if (!used) {
                  used = true;
                  return assigned;
                }
                return FakeMicRecorder();
              },
            );
          },
          assessment: _SucceedingAssessmentCapability(),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final firstStart = ctrl.startMiniEcho(entry);
        while (gated.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        await ctrl.cancelMiniEcho(entry.id);

        await ctrl.startMiniEcho(entry);
        expect(
          container.read(craftEntriesControllerProvider).recordingEchoEntryId,
          entry.id,
        );
        expect(fresh.stopCalls, 0);

        gated.startGate.complete();
        await firstStart;

        expect(
          container.read(craftEntriesControllerProvider).recordingEchoEntryId,
          entry.id,
        );
        expect(fresh.stopCalls, 0);
        expect(gated.stopCalls, greaterThanOrEqualTo(1));
      },
    );

    test(
      'starting Mini-Echo on another entry is blocked while an assessment is running',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_overlap_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entryA = _echoEntry('entry-a');
        final entryB = _echoEntry('entry-b');
        await db.craftEntryDao.insertRow(entryA.toRow());
        await db.craftEntryDao.insertRow(entryB.toRow());

        final gatedAssessment = _GatedAssessmentCapability();
        final recorder = FakeMicRecorder()
          ..stopResult = () {
            final file = File(p.join(root.path, 'take_a.wav'));
            file.writeAsBytesSync(buildPcm16Wav(const [100, -100]));
            return file.path;
          };

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          assessment: gatedAssessment,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entryA);
        final stopFuture = ctrl.stopMiniEchoAndAssess(entryA);
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).assessingEchoEntryId,
          entryA.id,
        );

        await ctrl.startMiniEcho(entryB);
        var state = container.read(craftEntriesControllerProvider);
        expect(state.recordingEchoEntryId, isNull);
        expect(state.startingEchoEntryId, isNull);
        expect(state.assessingEchoEntryId, entryA.id);

        gatedAssessment.gate.complete(_succeedingAssessmentResult());
        await stopFuture;
        state = container.read(craftEntriesControllerProvider);
        expect(state.assessingEchoEntryId, isNull);
      },
    );

    test(
      'sign-out and account switch stop active take playback cleanly',
      () async {
        final preview = _FakeTakePreview();
        addTearDown(preview.dispose);
        final auth = _MutableAuthCtrl();
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
          takePreview: preview,
          auth: auth,
        );

        await h.ctrl.startMiniEcho(h.model);
        await h.ctrl.stopMiniEchoAndAssess(h.model);
        final model = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-echo'))!,
        );

        await h.ctrl.toggleTakePlayback(model);
        expect(
          h.container.read(craftEntriesControllerProvider).playingTakeEntryId,
          model.id,
        );
        final initialStops = preview.stopCalls;

        auth.forceSignOut();
        await pumpEventQueue();
        expect(preview.stopCalls, greaterThan(initialStops));
        expect(
          h.container.read(craftEntriesControllerProvider).playingTakeEntryId,
          isNull,
        );
      },
    );

    test(
      'flat legacy take deleted before sign-out is still removed when tombstone fires',
      () async {
        final timers = <_FakeTimer>[];
        final auth = _MutableAuthCtrl();
        final h = await echoHarness(
          assessment: _SucceedingAssessmentCapability(),
          auth: auth,
        );
        h.ctrl.tombstoneTimerFactory = (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        final flatDir = Directory(p.join(h.root.path, 'craft_takes'))
          ..createSync(recursive: true);
        final flatTake = File(p.join(flatDir.path, 'craft_echo_entry-echo.wav'))
          ..writeAsBytesSync(buildPcm16Wav(const [12, 34]));
        await h.db.craftEntryDao.updateLastAssessment(
          'entry-echo',
          assessmentJson: null,
          assessmentVariant: 'natural',
          takePath: flatTake.path,
        );
        final model = CraftEntryModel.fromRow(
          (await h.db.craftEntryDao.getById('entry-echo'))!,
        );

        await h.ctrl.softDeleteEntry(model);
        auth.forceSignOut();
        await pumpEventQueue();

        timers.single.fire();
        await _awaitFileRemoved(flatTake);
        expect(await flatTake.exists(), isFalse);
      },
    );

    test(
      'flat legacy take is still removed when signed-out enqueue throws and recovers delete on sign-in',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_tombstone_throw_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final flatDir = Directory(p.join(root.path, 'craft_takes'))
          ..createSync(recursive: true);
        final flatTake = File(p.join(flatDir.path, 'craft_echo_entry-echo.wav'))
          ..writeAsBytesSync(buildPcm16Wav(const [12, 34]));
        final entry = _echoEntry('entry-echo').copyWith(
          lastTakePath: flatTake.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(entry.toRow());

        final auth = _MutableAuthCtrl();
        final enqueued = <(SyncEntityType, String, SyncAction)>[];
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
            craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
            syncEnqueueProvider.overrideWithValue((type, id, action) async {
              if (auth.state.asData?.value is! AuthSignedIn) {
                throw StateError('enqueue blocked while signed out');
              }
              enqueued.add((type, id, action));
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        final timers = <_FakeTimer>[];
        ctrl.tombstoneTimerFactory = (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        await ctrl.softDeleteEntry(entry);
        auth.forceSignOut();
        await pumpEventQueue();

        timers.single.fire();
        await _awaitFileRemoved(flatTake);

        expect(await flatTake.exists(), isFalse);
        expect(enqueued, isEmpty);

        auth.switchTo('u1');
        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (enqueued.isEmpty && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }
        expect(
          enqueued,
          contains((
            SyncEntityType.craftEntry,
            'entry-echo',
            SyncAction.delete,
          )),
        );
      },
    );

    test(
      'voice capture stops at 180s limit without auto-uploading and honors explicit submit or cancel',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_cap_test_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final voiceFile = File(p.join(root.path, 'long_voice.wav'))
          ..writeAsBytesSync(List<int>.filled(512, 7));
        final recorder = FakeMicRecorder()..stopResult = () => voiceFile.path;
        final timers = <_FakeTimer>[];
        final fakeApi = _VoiceRecordingCraftAiApi();

        final container = _craftContainer(
          db,
          cacheDir: root,
          craftAiApi: fakeApi,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        ctrl.voiceCaptureLimitTimerFactory = (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        await ctrl.startVoiceCapture();
        expect(timers.single.duration, kCraftMaxVoiceDuration);
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isTrue,
        );

        timers.single.fire();
        await pumpEventQueue();
        await pumpEventQueue();

        final cappedState = container.read(craftEntriesControllerProvider);
        expect(recorder.stopCalls, 1);
        expect(fakeApi.prepareCalls, 0);
        expect(fakeApi.voiceCalls, 0);
        expect(cappedState.isCapturing, isTrue);
        expect(cappedState.isVoiceLimitReached, isTrue);
        expect(await voiceFile.exists(), isTrue);

        await ctrl.stopAndSubmitVoice();

        final doneState = container.read(craftEntriesControllerProvider);
        expect(recorder.stopCalls, 1);
        expect(fakeApi.prepareCalls, 1);
        expect(fakeApi.voiceCalls, 0);
        expect(doneState.draftReview, isNotNull);
        expect(doneState.isCapturing, isFalse);
        expect(doneState.isVoiceLimitReached, isFalse);
        expect(await voiceFile.exists(), isFalse);
      },
    );

    test(
      'cancelling after 180s limit discards the recorded clip without uploading',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_cap_cancel_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final voiceFile = File(p.join(root.path, 'capped_cancel.wav'))
          ..writeAsBytesSync(List<int>.filled(512, 7));
        final recorder = FakeMicRecorder()..stopResult = () => voiceFile.path;
        final timers = <_FakeTimer>[];
        final fakeApi = _VoiceRecordingCraftAiApi();

        final container = _craftContainer(
          db,
          cacheDir: root,
          craftAiApi: fakeApi,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        ctrl.voiceCaptureLimitTimerFactory = (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        };

        await ctrl.startVoiceCapture();
        timers.single.fire();
        await pumpEventQueue();
        await pumpEventQueue();

        expect(
          container.read(craftEntriesControllerProvider).isVoiceLimitReached,
          isTrue,
        );
        expect(fakeApi.voiceCalls, 0);

        await ctrl.cancelCapture();

        final state = container.read(craftEntriesControllerProvider);
        expect(state.isCapturing, isFalse);
        expect(state.isVoiceLimitReached, isFalse);
        expect(fakeApi.voiceCalls, 0);
        expect(await voiceFile.exists(), isFalse);
      },
    );

    test(
      'account switch while stopAndSubmitVoice awaits stop discards WAV without uploading',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_voice_stop_switch_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final voiceFile = File(p.join(root.path, 'u1_voice.wav'))
          ..writeAsBytesSync(List<int>.filled(512, 9));
        final stopGate = Completer<void>();
        final recorder = _GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () => voiceFile.path;
        final auth = _MutableAuthCtrl();
        final fakeApi = _VoiceRecordingCraftAiApi();

        final container = _craftContainer(
          db,
          cacheDir: root,
          craftAiApi: fakeApi,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          auth: auth,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startVoiceCapture();
        final submitFuture = ctrl.stopAndSubmitVoice();
        await pumpEventQueue();

        auth.switchTo('u2');
        await pumpEventQueue();
        stopGate.complete();
        await submitFuture;

        expect(fakeApi.voiceCalls, 0);
        expect(await voiceFile.exists(), isFalse);
        expect(await db.craftEntryDao.listActiveEntries(), isEmpty);
      },
    );

    test(
      'startVoiceCapture is blocked while stopMiniEchoAndAssess awaits native stop',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_stop_guard_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = _echoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());

        final stopGate = Completer<void>();
        final echoRecorder = _GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () {
            final f = File(p.join(root.path, 'echo_take.wav'))
              ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
            return f.path;
          };
        final voiceRecorder = FakeMicRecorder();
        var micIndex = 0;

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final rec = micIndex++ == 0 ? echoRecorder : voiceRecorder;
            return MicCaptureSession(recorderFactory: () => rec);
          },
          assessment: _SucceedingAssessmentCapability(),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entry);
        final stopFuture = ctrl.stopMiniEchoAndAssess(entry);
        await pumpEventQueue();

        expect(craftCaptureActive.value, isTrue);
        await ctrl.startVoiceCapture();
        expect(voiceRecorder.startedPaths, isEmpty);
        expect(
          container.read(craftEntriesControllerProvider).isCapturing,
          isFalse,
        );
        expect(
          container.read(craftEntriesControllerProvider).isStartingCapture,
          isFalse,
        );

        stopGate.complete();
        await stopFuture;
        expect(craftCaptureActive.value, isFalse);
      },
    );

    test(
      'gated Mini-Echo restart uses unique temp files so late cancel preserves new take',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_unique_temp_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = _echoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());
        final gated = GatedFakeMicRecorder();
        final fresh = FakeMicRecorder();
        String? freshWrittenPath;
        var micIndex = 0;

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () {
            final isFirst = micIndex++ == 0;
            final assigned = isFirst ? gated : fresh;
            if (!isFirst) {
              fresh.stopResult = () {
                final path = fresh.startedPaths.single;
                File(path)
                  ..parent.createSync(recursive: true)
                  ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
                freshWrittenPath = path;
                return path;
              };
            }
            var used = false;
            return MicCaptureSession(
              recorderFactory: () {
                if (!used) {
                  used = true;
                  return assigned;
                }
                return FakeMicRecorder();
              },
            );
          },
          assessment: _SucceedingAssessmentCapability(),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final firstStart = ctrl.startMiniEcho(entry);
        while (gated.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
        final staleTempPath = gated.startedPaths.single;
        gated.stopResult = () {
          File(staleTempPath)
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(buildPcm16Wav(const [1, 2]));
          return staleTempPath;
        };

        await ctrl.cancelMiniEcho(entry.id);
        await ctrl.startMiniEcho(entry);
        expect(fresh.startedPaths.single, isNot(equals(staleTempPath)));

        gated.startGate.complete();
        await firstStart;
        expect(await File(staleTempPath).exists(), isFalse);

        final feedback = await ctrl.stopMiniEchoAndAssess(entry);
        expect(feedback, isNotNull);
        expect(freshWrittenPath, isNotNull);
        expect(await File(feedback!.takePath!).exists(), isTrue);
      },
    );

    test(
      'assessRetainedTake is blocked while another card is recording or stopping',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_retry_race_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final takeB = File(p.join(root.path, 'retained_b.wav'))
          ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
        final entryA = _echoEntry('entry-a');
        final entryB = _echoEntry('entry-b').copyWith(
          lastTakePath: takeB.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(entryA.toRow());
        await db.craftEntryDao.insertRow(entryB.toRow());

        final stopGate = Completer<void>();
        final recorder = _GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () {
            final f = File(p.join(root.path, 'take_a.wav'))
              ..writeAsBytesSync(buildPcm16Wav(const [200, -200]));
            return f.path;
          };
        final assessment = _SucceedingAssessmentCapability();

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          assessment: assessment,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entryA);
        expect(await ctrl.assessRetainedTake(entryB), isNull);
        expect(assessment.calls, 0);

        final stopFuture = ctrl.stopMiniEchoAndAssess(entryA);
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).assessingEchoEntryId,
          entryA.id,
        );
        expect(await ctrl.assessRetainedTake(entryB), isNull);

        stopGate.complete();
        final feedback = await stopFuture;
        expect(feedback, isNotNull);
        expect(feedback!.entryId, entryA.id);
        expect(assessment.calls, 1);
      },
    );

    test(
      'account switch during stopMiniEchoAndAssess discards take without copying to new user',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_echo_stop_switch_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final entry = _echoEntry('entry-echo');
        await db.craftEntryDao.insertRow(entry.toRow());

        final stopGate = Completer<void>();
        final recorder = _GatedStopFakeMicRecorder(stopGate)
          ..stopResult = () {
            final f = File(p.join(root.path, 'temp_u1.wav'))
              ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
            return f.path;
          };
        final auth = _MutableAuthCtrl();
        final assessment = _SucceedingAssessmentCapability();

        final container = _craftContainer(
          db,
          cacheDir: root,
          micFactory: () => MicCaptureSession(recorderFactory: () => recorder),
          assessment: assessment,
          auth: auth,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.startMiniEcho(entry);
        final stopFuture = ctrl.stopMiniEchoAndAssess(entry);
        await pumpEventQueue();

        auth.switchTo('u2');
        stopGate.complete();
        final feedback = await stopFuture;

        expect(feedback, isNull);
        expect(assessment.calls, 0);
        expect(
          Directory(p.join(root.path, 'craft_takes', 'u2')).existsSync(),
          isFalse,
        );
        expect(await File(p.join(root.path, 'temp_u1.wav')).exists(), isFalse);
      },
    );

    test(
      'expired persisted tombstones are cleaned up and enqueued on sign-in sweep',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_expired_tombstone_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final staleTake =
            File(p.join(root.path, 'craft_takes', 'u1', 'craft_echo_stale.wav'))
              ..parent.createSync(recursive: true)
              ..writeAsBytesSync(buildPcm16Wav(const [50, -50]));
        final staleRow = _echoEntry('entry-stale').copyWith(
          lastTakePath: staleTake.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(staleRow.toRow());
        await db.craftEntryDao.markTombstone(
          'entry-stale',
          deletedAt: DateTime.now().toUtc().subtract(
            const Duration(seconds: 30),
          ),
        );

        expect(await db.craftEntryDao.listTakePaths(), isEmpty);

        final auth = _MutableAuthCtrl();
        final enqueued = <(SyncEntityType, String, SyncAction)>[];
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
            craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
            syncEnqueueProvider.overrideWithValue((type, id, action) async {
              enqueued.add((type, id, action));
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        container.read(craftEntriesControllerProvider);

        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await staleTake.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await staleTake.exists(), isFalse);
        final updatedRow = await db.craftEntryDao.getById('entry-stale');
        expect(updatedRow!.lastTakePath, isNull);
        expect(
          enqueued,
          contains((
            SyncEntityType.craftEntry,
            'entry-stale',
            SyncAction.delete,
          )),
        );
      },
    );

    test(
      'persisted tombstone younger than 5s without a live timer is recovered on sign-in sweep',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_young_tombstone_',
        );
        addTearDown(() => deleteTempDir(root));
        final originalPathProvider = PathProviderPlatform.instance;
        PathProviderPlatform.instance = TestPathProvider(root.path);
        addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

        final recentTake =
            File(
                p.join(root.path, 'craft_takes', 'u1', 'craft_echo_recent.wav'),
              )
              ..parent.createSync(recursive: true)
              ..writeAsBytesSync(buildPcm16Wav(const [50, -50]));
        final recentRow = _echoEntry('entry-recent').copyWith(
          lastTakePath: recentTake.path,
          lastAssessmentVariant: CraftVariant.natural,
        );
        await db.craftEntryDao.insertRow(recentRow.toRow());
        await db.craftEntryDao.markTombstone(
          'entry-recent',
          deletedAt: DateTime.now().toUtc().subtract(
            const Duration(seconds: 1),
          ),
        );

        final auth = _MutableAuthCtrl();
        final enqueued = <(SyncEntityType, String, SyncAction)>[];
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(() => auth),
            appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
            craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
            syncEnqueueProvider.overrideWithValue((type, id, action) async {
              enqueued.add((type, id, action));
            }),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        container.read(craftEntriesControllerProvider);

        final deadline = DateTime.now().add(const Duration(seconds: 5));
        while (await recentTake.exists() && DateTime.now().isBefore(deadline)) {
          await pumpEventQueue();
        }

        expect(await recentTake.exists(), isFalse);
        final updatedRow = await db.craftEntryDao.getById('entry-recent');
        expect(updatedRow!.lastTakePath, isNull);
        expect(
          enqueued,
          contains((
            SyncEntityType.craftEntry,
            'entry-recent',
            SyncAction.delete,
          )),
        );
      },
    );

    test(
      'account switch cancels active Craft SSE stream and skips persistence',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_sse_account_switch_',
        );
        addTearDown(() => deleteTempDir(root));

        final streamController = StreamController<CraftStreamEvent>();
        addTearDown(streamController.close);
        final auth = _MutableAuthCtrl();

        final container = _craftContainer(
          db,
          cacheDir: root,
          auth: auth,
          craftAiApi: _ControlledStreamCraftAiApi(streamController.stream),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final submitFuture = ctrl.submitText('hello world');
        await pumpEventQueue();
        streamController.add(
          CraftEntryCreatedEvent(
            id: 'entry-u1',
            createdAt: DateTime.utc(2026, 12, 7, 9),
          ),
        );
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).streamingEntry?.id,
          'entry-u1',
        );

        auth.switchTo('u2');
        await pumpEventQueue();
        await submitFuture;

        expect(
          container.read(craftEntriesControllerProvider).streamingEntry,
          isNull,
        );
        expect(await db.craftEntryDao.getById('entry-u1'), isNull);
      },
    );

    test(
      'account switch during updateSourceAndReRewrite discards response without writing to DB or mutating state',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_rewrite_switch_',
        );
        addTearDown(() => deleteTempDir(root));

        final updateCompleter = Completer<Map<String, dynamic>>();
        final auth = _MutableAuthCtrl();
        final container = _craftContainer(
          db,
          cacheDir: root,
          auth: auth,
          craftEntriesApi: _CompleterCraftEntriesApi(updateCompleter),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        final entry = _echoEntry('entry-u1');

        final future = ctrl.updateSourceAndReRewrite(entry, 'updated text');
        await pumpEventQueue();

        auth.switchTo('u2');
        await pumpEventQueue();

        updateCompleter.complete(<String, dynamic>{
          'id': 'entry-u1',
          'inputKind': 'text',
          'inputMode': 'native_or_mixed',
          'sourceText': 'updated text',
          'targetLanguage': 'en-US',
          'naturalText': 'Updated natural text.',
          'conciseText': 'Updated concise.',
          'formalText': 'Updated formal.',
          'createdAt': '2026-12-07T09:00:00.000000Z',
          'updatedAt': '2026-12-07T09:05:00.000000Z',
        });

        final ok = await future;
        expect(ok, isFalse);
        expect(await db.craftEntryDao.getById('entry-u1'), isNull);
        final state = container.read(craftEntriesControllerProvider);
        expect(state.focusedEntryId, isNull);
        expect(state.failure, isNull);
      },
    );

    test(
      'account switch during long-text library routing aborts before importCraftedFromText',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_long_text_switch_',
        );
        addTearDown(() => deleteTempDir(root));

        final synthCompleter = Completer<CraftSynthesisResult>();
        final libraryRepo = _TrackingCraftLibraryRepository(db);
        final auth = _MutableAuthCtrl();
        final draftApi = _DraftCapableCraftAiApi();
        final container = _craftContainer(
          db,
          cacheDir: root,
          auth: auth,
          craftAiApi: draftApi,
          synthesizer: _CompleterCraftSynthesizer(synthCompleter),
          libraryRepository: libraryRepo,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        final longText = List.filled(60, 'sentence').join(' ');

        await ctrl.submitText(longText);
        expect(
          container.read(craftEntriesControllerProvider).draftReview,
          isNotNull,
        );

        final future = ctrl.confirmDraftToLibrary(
          CraftDraftReviewSubmitPayload(
            editedText: longText,
            rawText: longText,
            contextNote: 'Presentation',
          ),
        );
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).isRoutingLongText,
          isTrue,
        );

        auth.switchTo('u2');
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).isRoutingLongText,
          isFalse,
        );

        synthCompleter.complete(
          CraftSynthesisResult(
            audioBytes: Uint8List.fromList(<int>[1, 2, 3]),
            format: 'mp3',
          ),
        );

        final mediaId = await future;
        expect(mediaId, isNull);
        expect(libraryRepo.importCalls, 0);
        expect(
          container.read(craftEntriesControllerProvider).isRoutingLongText,
          isFalse,
        );
        expect(container.read(craftEntriesControllerProvider).failure, isNull);
      },
    );

    test(
      'reviewBeforeCraft, handoff, extractCards, and contextNote re-rewrite wire through',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp('craft_draft_ctrl_');
        addTearDown(() => deleteTempDir(root));
        final draftApi = _DraftCapableCraftAiApi();
        final libraryRepo = _TrackingCraftLibraryRepository(db);
        final entriesApi = _RecordingUpdateCraftEntriesApi();
        final container = _craftContainer(
          db,
          cacheDir: root,
          craftAiApi: draftApi,
          craftEntriesApi: entriesApi,
          libraryRepository: libraryRepo,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.toggleReviewBeforeCraft();
        expect(
          container.read(craftEntriesControllerProvider).reviewBeforeCraft,
          isTrue,
        );
        await ctrl.submitText('我想改天再聊');
        expect(draftApi.prepareCalls, 1);
        final review = container
            .read(craftEntriesControllerProvider)
            .draftReview;
        expect(review, isNotNull);

        await ctrl.confirmDraftAsCard(
          const CraftDraftReviewSubmitPayload(
            editedText: '改天再聊',
            rawText: '呃，我想改天再聊',
            contextNote: 'Casual',
          ),
        );
        expect(draftApi.lastRawSourceText, '呃，我想改天再聊');
        expect(draftApi.lastContextNote, 'Casual');
        expect(
          container.read(craftEntriesControllerProvider).draftReview,
          isNull,
        );

        await ctrl.submitText('One. Two. Three. Four.');
        final count = await ctrl.confirmDraftExtractCards(
          const CraftDraftReviewSubmitPayload(
            editedText: 'One. Two. Three. Four.',
            rawText: 'One. Two. Three. Four.',
            contextNote: 'Workplace',
          ),
        );
        expect(count, 1);
        expect(await db.craftEntryDao.getById('extracted-1'), isNotNull);

        final saved = CraftEntryModel.fromRow(
          (await db.craftEntryDao.getById('extracted-1'))!,
        );
        await ctrl.updateSourceAndReRewrite(
          saved,
          'Updated source line',
          contextNote: 'More polite',
          includeContextNote: true,
        );
        expect(entriesApi.lastBody?['contextNote'], 'More polite');
        expect(entriesApi.lastBody?['reRewrite'], isTrue);
      },
    );
  });
}

final class _CompleterCraftEntriesApi extends _FakeCraftEntriesApi {
  _CompleterCraftEntriesApi(this._completer);

  final Completer<Map<String, dynamic>> _completer;

  @override
  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> craftEntry,
  ) => _completer.future;
}

final class _CompleterCraftSynthesizer implements CraftSynthesizer {
  _CompleterCraftSynthesizer(this._completer);

  final Completer<CraftSynthesisResult> _completer;

  @override
  Future<CraftSynthesisResult> synthesize({
    required String text,
    required String language,
    String? voice,
  }) => _completer.future;
}

final class _TrackingCraftLibraryRepository extends CraftLibraryRepository {
  _TrackingCraftLibraryRepository(AppDatabase db)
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

final class _VoiceRecordingCraftAiApi extends _FakeCraftAiApi {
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

final class _ControlledStreamCraftAiApi extends _FakeCraftAiApi {
  _ControlledStreamCraftAiApi(this._stream);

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

final class _DraftCapableCraftAiApi extends _FakeCraftAiApi {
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

final class _RecordingUpdateCraftEntriesApi extends _FakeCraftEntriesApi {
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

final class _GatedStopFakeMicRecorder extends FakeMicRecorder {
  _GatedStopFakeMicRecorder(this.stopGate);

  final Completer<void> stopGate;

  @override
  Future<String?> stop() async {
    await stopGate.future;
    return super.stop();
  }
}

final class _FakeTimer implements Timer {
  _FakeTimer(this.duration, this.callback);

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
