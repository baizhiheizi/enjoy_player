import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:record/record.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/asr_api.dart';
import 'package:enjoy_player/data/api/services/ai/asr_media_upload_api.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capturing_row.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_input_device_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '../helpers/fake_craft_card_audio_engine.dart';

final _dummyClient = ApiClient(
  httpClient: http.Client(),
  getBaseUrl: () async => 'https://enjoy.test',
  getAccessToken: () async => 'tok',
);

class _SignedInAuth extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'u1@example.com', name: 'U1'),
  );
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
  Future<void> setReviewBeforeCraft(bool value) async {
    state = state.copyWith(reviewBeforeCraft: value);
  }
}

class _DraftCraftAiApi extends CraftAiApi {
  _DraftCraftAiApi({
    this.longPassageError,
    this.capabilities = CraftVoicesCapabilities.defaults,
  }) : super(_dummyClient);

  Object? longPassageError;
  final CraftVoicesCapabilities capabilities;
  int prepareCalls = 0;
  String? lastContextNote;

  @override
  Future<CraftVoicesCatalog> fetchVoices({String? targetLanguage}) async =>
      CraftVoicesCatalog(
        voices: kFallbackCraftVoices,
        proUnlocked: false,
        defaultVoice: 'en-US-AvaMultilingualNeural',
        canonicalLocale: 'en-US',
        capabilities: capabilities,
      );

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
    final cleaned = (text ?? 'Dictated sentence.').trim();
    return CraftPreparedDraft(
      rawText: 'um $cleaned',
      cleanedText: cleaned,
      detectedLanguage: 'zh',
      inputMode: CraftInputMode.nativeOrMixed,
      ambiguityHint: 'Check the intended subject.',
      suggestedRoute: cleaned.length > 250
          ? CraftSuggestedRoute.longLibrary
          : CraftSuggestedRoute.card,
      estimatedCredits: const CraftEstimatedCredits(
        card: 120,
        libraryAudio: 420,
        extractCards: 360,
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
    final err = longPassageError;
    if (err != null) throw err;
    final now = DateTime.utc(2026, 12, 29, 10);
    return CraftLongExtractCardsResult(
      entries: [
        CraftEntryModel(
          id: 'ext-card-1',
          inputKind: CraftInputKind.text,
          inputMode: CraftInputMode.nativeOrMixed,
          sourceText: 'extracted point',
          targetLanguage: targetLanguage,
          naturalText: 'Extracted natural expression.',
          conciseText: 'Extracted.',
          formalText: 'Extracted formal line.',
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
  }) async* {
    lastContextNote = contextNote;
    final now = DateTime.utc(2026, 12, 29, 10);
    yield CraftDoneEvent(
      entry: CraftEntryModel(
        id: 'draft-confirmed-1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: text,
        rawSourceText: rawSourceText,
        contextNote: contextNote,
        targetLanguage: targetLanguage,
        naturalText: 'Confirmed expression.',
        conciseText: 'Confirmed.',
        formalText: 'Confirmed formally.',
        createdAt: now,
        updatedAt: now,
      ),
      creditsCharged: 120,
    );
  }
}

class _FailingUploadApi extends AsrMediaUploadApi {
  _FailingUploadApi() : super(_dummyClient);

  @override
  Future<({String mediaReference, int byteLength})> upload({
    required String mediaReference,
    List<int>? bytes,
    String? filePath,
    String contentType = 'audio/wav',
  }) async {
    throw const ApiException(message: 'upload failed', statusCode: 500);
  }
}

class _NoopAsrApi extends AsrApi {
  _NoopAsrApi() : super(_dummyClient);

  @override
  Future<AsrLongFormJob> submitLongForm({
    required String mediaReference,
    required double durationSeconds,
    required String idempotencyKey,
    String? language,
    String? source,
  }) async => const AsrLongFormJob(
    jobId: 'job-1',
    status: AsrLongFormJobStatus.accepted,
  );
}

class _NoopEntriesApi extends CraftEntriesApi {
  _NoopEntriesApi() : super(_dummyClient);
}

Future<ProviderContainer> _pumpCraftScreen(
  WidgetTester tester, {
  required AppDatabase db,
  required Directory tempDir,
  required _DraftCraftAiApi aiApi,
  FakeMicRecorder? recorder,
  AsrMediaUploadApi? uploadApi,
  AsrApi? asrApi,
  RecordingInputDeviceCtrl Function()? inputDeviceOverride,
  CraftCardAudioEngine Function()? audioEngineFactory,
  Size viewport = const Size(1200, 900),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final originalPathProvider = PathProviderPlatform.instance;
  PathProviderPlatform.instance = TestPathProvider(tempDir.path);
  addTearDown(() => PathProviderPlatform.instance = originalPathProvider);
  addTearDown(() => craftCaptureActive.value = false);

  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      authCtrlProvider.overrideWith(_SignedInAuth.new),
      appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
      craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
      craftAiApiProvider.overrideWithValue(aiApi),
      craftEntriesApiProvider.overrideWithValue(_NoopEntriesApi()),
      if (uploadApi != null)
        asrMediaUploadApiProvider.overrideWithValue(uploadApi),
      if (asrApi != null) asrApiProvider.overrideWithValue(asrApi),
      craftAudioCacheProvider.overrideWithValue(
        CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => tempDir,
        ),
      ),
      craftEntryAlignmentRunnerProvider.overrideWithValue(
        ({required audioFile, required text, required language}) async => null,
      ),
      craftCardAudioEngineFactoryProvider.overrideWithValue(
        audioEngineFactory ?? FakeCraftCardAudioEngine.new,
      ),
      if (inputDeviceOverride != null)
        recordingInputDeviceCtrlProvider.overrideWith(inputDeviceOverride),
      syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
      vocabularyRepositoryProvider.overrideWithValue(VocabularyRepository(db)),
      if (recorder != null)
        micCaptureSessionFactoryProvider.overrideWithValue(
          () => MicCaptureSession(recorderFactory: () => recorder),
        ),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        theme: buildAppTheme(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CraftScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets(
    'slide left to lock transitions to inline capturing row with pause and resume',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_lock_');
      addTearDown(() => deleteTempDir(tempDir));
      final voiceFile = File('${tempDir.path}/lock.wav')
        ..writeAsBytesSync(List<int>.filled(512, 1));
      final recorder = FakeMicRecorder()..stopResult = () => voiceFile.path;

      final container = await _pumpCraftScreen(
        tester,
        db: db,
        tempDir: tempDir,
        aiApi: _DraftCraftAiApi(),
        recorder: recorder,
        viewport: const Size(390, 844),
      );
      await tester.runAsync(() => container.read(authCtrlProvider.future));

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Hold to talk')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 200));
      expect(
        find.byKey(const ValueKey('craft-hold-lock-pill')),
        findsOneWidget,
      );

      await gesture.moveBy(const Offset(-90, 0));
      await tester.pump();
      expect(find.text('Release to keep recording'), findsAtLeastNWidgets(1));

      await gesture.up();
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        if (container.read(craftEntriesControllerProvider).isCapturing) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(find.byType(CraftCapturingRow), findsOneWidget);
      expect(
        container.read(craftEntriesControllerProvider).isCapturing,
        isTrue,
      );

      await tester.tap(
        find.byKey(const ValueKey('craft-capture-pause-toggle')),
      );
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        if (recorder.pauseCalls == 1 &&
            container.read(craftEntriesControllerProvider).isVoicePaused) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(recorder.pauseCalls, 1);

      await tester.tap(
        find.byKey(const ValueKey('craft-capture-pause-toggle')),
      );
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        if (recorder.resumeCalls == 1 &&
            !container.read(craftEntriesControllerProvider).isVoicePaused) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(recorder.resumeCalls, 1);

      await tester.tap(find.byTooltip('Cancel'));
      await tester.pump();
    },
  );

  testWidgets(
    'review toggle opens Draft Review modal for short input and sends context note',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_draft_short_');
      addTearDown(() => deleteTempDir(tempDir));
      final aiApi = _DraftCraftAiApi();

      final container = await _pumpCraftScreen(
        tester,
        db: db,
        tempDir: tempDir,
        aiApi: aiApi,
      );
      await tester.runAsync(() => container.read(authCtrlProvider.future));

      await tester.tap(find.byKey(const ValueKey('craft-review-toggle')));
      await tester.pump();
      expect(
        container.read(craftEntriesControllerProvider).reviewBeforeCraft,
        isTrue,
      );

      await tester.enterText(find.byType(TextField).first, '我想提前开会');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(aiApi.prepareCalls, 1);
      expect(find.text('Review before crafting'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('craft-draft-ambiguity-hint')),
        findsOneWidget,
      );
      await tester.tap(find.text('Workplace'));
      await tester.pump();
      await tester.tap(find.text('Confirm & Craft'));
      await tester.pumpAndSettle();

      expect(aiApi.lastContextNote, 'Workplace');
      expect(find.text('Confirmed expression.'), findsOneWidget);
    },
  );

  testWidgets(
    'long Draft Review enforces 10k char guard, shows inline error, and extracts cards',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_draft_long_');
      addTearDown(() => deleteTempDir(tempDir));
      final aiApi = _DraftCraftAiApi(
        longPassageError: const ApiException(message: 'boom', statusCode: 500),
      );

      final container = await _pumpCraftScreen(
        tester,
        db: db,
        tempDir: tempDir,
        aiApi: aiApi,
      );
      await tester.runAsync(() => container.read(authCtrlProvider.future));

      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await tester.runAsync(() => ctrl.submitText('One. Two. Three. Four.'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('craft-draft-edited-text')),
        'a' * 10001,
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('craft-draft-long-limit-warning')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('craft-draft-edited-text')),
        'One. Two. Three. Four.',
      );
      await tester.pump();
      await tester.tap(find.text('Extract Key Cards (3–5)'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-draft-review-error')),
        findsOneWidget,
      );

      aiApi.longPassageError = null;
      await tester.tap(find.text('Extract Key Cards (3–5)'));
      await tester.pumpAndSettle();
      expect(find.text('Extracted natural expression.'), findsOneWidget);
    },
  );

  testWidgets('composer inline dictation appends cleaned text', (tester) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final tempDir = Directory.systemTemp.createTempSync('craft_composer_dict_');
    addTearDown(() => deleteTempDir(tempDir));
    final dictated = File('${tempDir.path}/dictated.wav')
      ..writeAsBytesSync(List<int>.filled(512, 3));
    final recorder = FakeMicRecorder()..stopResult = () => dictated.path;
    final aiApi = _DraftCraftAiApi();

    final container = await _pumpCraftScreen(
      tester,
      db: db,
      tempDir: tempDir,
      aiApi: aiApi,
      recorder: recorder,
      viewport: const Size(390, 844),
    );
    await tester.runAsync(() => container.read(authCtrlProvider.future));

    await tester.tap(find.byKey(const ValueKey('craft-open-text-composer')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('craft-composer-mic')));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      if (recorder.startedPaths.isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pump();
    expect(
      find.byKey(const ValueKey('craft-composer-dictation-status')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('craft-composer-mic')));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      if (find.text('Dictated sentence.').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(find.text('Dictated sentence.'), findsOneWidget);
  });

  testWidgets(
    'live ASR cost pill, extend-limit hint, and retry/discard banner render',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_live_cost_');
      addTearDown(() => deleteTempDir(tempDir));
      final file = File('${tempDir.path}/long_retry.wav')
        ..writeAsBytesSync(List<int>.filled(512, 8));

      final container = await _pumpCraftScreen(
        tester,
        db: db,
        tempDir: tempDir,
        aiApi: _DraftCraftAiApi(),
        uploadApi: _FailingUploadApi(),
        asrApi: _NoopAsrApi(),
      );
      await tester.runAsync(() => container.read(authCtrlProvider.future));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CraftCapturingRow(
                amplitude: ValueNotifier<double>(-30),
                maxSeconds: 180,
                asrCreditsPerMinute: 640,
                hasExtendedVoiceLimit: false,
                getElapsedMs: () => 155000,
                onPause: () {},
                onResume: () {},
                onUpgradeVoiceLimit: () {},
                onCancel: () {},
                onStop: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('craft-live-asr-cost')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('craft-extend-voice-hint')),
        findsOneWidget,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CraftScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final recorder = FakeMicRecorder()..stopResult = () => file.path;
      final retryDb = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(retryDb.close);
      final retryContainer = await _pumpCraftScreen(
        tester,
        db: retryDb,
        tempDir: tempDir,
        aiApi: _DraftCraftAiApi(
          capabilities: const CraftVoicesCapabilities(
            maxVoiceDurationSeconds: 600,
            asyncAsrThresholdSeconds: 180,
            maxSyncAudioBytes: 100,
          ),
        ),
        recorder: recorder,
        uploadApi: _FailingUploadApi(),
        asrApi: _NoopAsrApi(),
      );
      await tester.runAsync(() => retryContainer.read(authCtrlProvider.future));
      final retryCtrl = retryContainer.read(
        craftEntriesControllerProvider.notifier,
      );
      retryCtrl.voiceCaptureLimitTimerFactory = (d, cb) => _NoopTimer(d, cb);
      await tester.runAsync(() async {
        await retryCtrl.startVoiceCapture();
        await retryCtrl.stopAndSubmitVoice();
      });
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-retry-long-audio')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('craft-discard-long-audio')),
        findsOneWidget,
      );
      expect(file.existsSync(), isTrue);

      await tester.tap(find.byKey(const ValueKey('craft-discard-long-audio')));
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        if (!file.existsSync()) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('craft-retry-long-audio')),
        findsNothing,
      );
      expect(file.existsSync(), isFalse);
    },
  );

  testWidgets(
    'composer dictation stops active playback and forwards selected input device',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_composer_dev_',
      );
      addTearDown(() => deleteTempDir(tempDir));
      final dictated = File('${tempDir.path}/dictated.wav')
        ..writeAsBytesSync(List<int>.filled(512, 3));
      final recorder = FakeMicRecorder()..stopResult = () => dictated.path;
      final engine = FakeCraftCardAudioEngine();
      const selectedDevice = InputDevice(id: 'usb-mic-1', label: 'USB Mic');
      final now = DateTime.utc(2026, 12, 29, 10);
      final seeded = CraftEntryModel(
        id: 'seed-play-1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'hello',
        targetLanguage: 'en-US',
        naturalText: 'Hello there.',
        conciseText: 'Hi.',
        formalText: 'Greetings.',
        voice: 'en-US-AvaMultilingualNeural',
        audioVariants: {
          'natural:en-US-AvaMultilingualNeural:100':
              const CraftAudioVariantMeta(
                audioUrl: 'https://enjoy.test/seed.mp3',
              ),
        },
        createdAt: now,
        updatedAt: now,
      );

      final container = await _pumpCraftScreen(
        tester,
        db: db,
        tempDir: tempDir,
        aiApi: _DraftCraftAiApi(),
        recorder: recorder,
        audioEngineFactory: () => engine,
        inputDeviceOverride: () => _FixedInputDeviceCtrl(selectedDevice),
        viewport: const Size(390, 844),
      );
      await tester.runAsync(() async {
        await container.read(authCtrlProvider.future);
        await container.read(recordingInputDeviceCtrlProvider.future);
        await container
            .read(craftEntriesControllerProvider.notifier)
            .togglePlay(seeded);
      });
      expect(engine.isPlaying, isTrue);

      await tester.tap(find.byKey(const ValueKey('craft-open-text-composer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('craft-composer-mic')));
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        if (recorder.startedPaths.isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump();

      expect(engine.stopCount, greaterThan(0));
      expect(engine.isPlaying, isFalse);
      expect(recorder.lastConfig?.device?.id, 'usb-mic-1');
    },
  );

  testWidgets(
    'dismissing composer while stop is pending deletes the temp WAV file',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_composer_cleanup_',
      );
      addTearDown(() => deleteTempDir(tempDir));
      final orphanedWav = File('${tempDir.path}/orphan.wav')
        ..writeAsBytesSync(List<int>.filled(512, 4));
      final stopCompleter = Completer<String?>();
      final recorder = _GatedStopMicRecorder(stopCompleter);
      final aiApi = _DraftCraftAiApi();

      final container = await _pumpCraftScreen(
        tester,
        db: db,
        tempDir: tempDir,
        aiApi: aiApi,
        recorder: recorder,
        viewport: const Size(390, 844),
      );
      await tester.runAsync(() => container.read(authCtrlProvider.future));

      await tester.tap(find.byKey(const ValueKey('craft-open-text-composer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('craft-composer-mic')));
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        if (recorder.startedPaths.isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('craft-composer-mic')));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      stopCompleter.complete(orphanedWav.path);
      for (var i = 0; i < 40; i++) {
        if (!orphanedWav.existsSync()) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }

      expect(orphanedWav.existsSync(), isFalse);
      expect(aiApi.prepareCalls, 0);
    },
  );
}

class _FixedInputDeviceCtrl extends RecordingInputDeviceCtrl {
  _FixedInputDeviceCtrl(this._device);

  final InputDevice _device;

  @override
  Future<RecordingInputDeviceState> build() async => RecordingInputDeviceState(
    devices: [_device],
    selectedId: _device.id,
    persistedId: _device.id,
  );
}

final class _GatedStopMicRecorder extends FakeMicRecorder {
  _GatedStopMicRecorder(this._stopCompleter);

  final Completer<String?> _stopCompleter;

  @override
  Future<String?> stop() {
    stopCalls++;
    isPaused = false;
    return _stopCompleter.future;
  }
}

final class _NoopTimer implements Timer {
  _NoopTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;

  @override
  int get tick => 0;

  @override
  void cancel() {}

  @override
  bool get isActive => false;
}
