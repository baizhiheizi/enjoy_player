import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_input_dock.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/gestures.dart'
    show TapGestureRecognizer, kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../fakes/fakes.dart';
import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';
import '../helpers/fake_craft_card_audio_engine.dart';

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
        voices: [
          ...kFallbackCraftVoices,
          CraftVoiceSpec(
            id: 'English_expressive_narrator',
            label: 'MiniMax Pro Narrator',
            locale: 'en-US',
            provider: 'minimax',
            tier: 'pro',
            gender: 'male',
            proRequired: true,
          ),
        ],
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
    final now = DateTime.now().toUtc();
    yield CraftEntryCreatedEvent(id: 'stream-1', createdAt: now);
    yield CraftSourceEvent(
      sourceText: text,
      detectedLanguage: 'zh',
      inputMode: CraftInputMode.l2Polish,
    );
    yield const CraftRewriteDoneEvent(
      inputMode: CraftInputMode.l2Polish,
      naturalText: 'Let us push the schedule back two days.',
      conciseText: 'Push back two days.',
      formalText: 'Could we postpone the schedule by two days?',
      highlights: [CraftHighlight(phrase: 'push back', note: '推迟')],
      tip: 'Use push back for deadlines.',
    );
    yield const CraftAudioReadyEvent(
      variant: CraftVariant.natural,
      voice: 'en-US-AvaMultilingualNeural',
      speed: 1.0,
      audioUrl: 'https://enjoy.test/files/s.mp3',
      durationMs: 1000,
    );
    yield CraftDoneEvent(
      entry: CraftEntryModel(
        id: 'stream-1',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.l2Polish,
        sourceText: text,
        targetLanguage: targetLanguage,
        naturalText: 'Let us push the schedule back two days.',
        conciseText: 'Push back two days.',
        formalText: 'Could we postpone the schedule by two days?',
        highlights: const [CraftHighlight(phrase: 'push back', note: '推迟')],
        tip: 'Use push back for deadlines.',
        voice: 'en-US-AvaMultilingualNeural',
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/files/s.mp3',
            durationMs: 1000,
          ),
        },
        createdAt: now,
        updatedAt: now,
      ),
      creditsCharged: 160,
    );
  }
}

void main() {
  testWidgets(
    'CraftScreen renders Duet single-screen workbench, inspiration chips, streaming card, and Pro gate',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_screen_test_');
      addTearDown(() => deleteTempDir(tempDir));
      final engine = FakeCraftCardAudioEngine();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            authCtrlProvider.overrideWith(
              () => FakeAuthCtrl.signedIn(
                profile: const UserProfile(
                  id: 'u1',
                  email: 'u1@example.com',
                  name: 'U1',
                ),
              ),
            ),
            appPreferencesCtrlProvider.overrideWith(
              () => FakeAppPreferencesCtrl(
                initial: const AppPreferencesState(
                  locale: Locale('en'),
                  learningLanguage: 'en-US',
                  nativeLanguage: 'zh-CN',
                ),
              ),
            ),
            craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
            craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
            craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
            craftAudioCacheProvider.overrideWithValue(
              CraftAudioCache(
                httpClient: MockClient(
                  (_) async => http.Response.bytes([73, 68, 51, 1], 200),
                ),
                resolveCacheDir: () async => tempDir,
              ),
            ),
            craftEntryAlignmentRunnerProvider.overrideWithValue(
              ({required audioFile, required text, required language}) async =>
                  null,
            ),
            craftCardAudioEngineFactoryProvider.overrideWithValue(() => engine),
            syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
            vocabularyRepositoryProvider.overrideWithValue(
              VocabularyRepository(db),
            ),
          ],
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

      expect(find.byType(CraftInputDock), findsOneWidget);
      expect(find.byType(EnjoySegmentedControl), findsNothing);
      expect(find.byKey(const ValueKey('craft-ipa-toggle')), findsOneWidget);
      expect(
        find.text(
          "This schedule feels too tight, let's push it back two days.",
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.text(
          "This schedule feels too tight, let's push it back two days.",
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CraftScreen)),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump();
        final current = container.read(craftEntriesControllerProvider);
        if (find.byType(CraftEntryCard).evaluate().isNotEmpty &&
            current.streamingEntry == null &&
            current.loadingAudioEntryId == null) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
      await tester.pumpAndSettle();

      expect(find.byType(CraftEntryCard), findsOneWidget);
      expect(
        find.text('Let us push the schedule back two days.'),
        findsOneWidget,
      );
      expect(find.text('Upgraded from your phrasing'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('craft-lang-voice-pill')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('MiniMax Pro Narrator'));
      await tester.pump();
      await tester.tap(find.text('MiniMax Pro Narrator'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Available with Enjoy Pro'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('craft-ipa-toggle')));
      await tester.pump();
      expect(
        ProviderScope.containerOf(tester.element(find.byType(CraftScreen)))
            .read(craftEntriesControllerProvider)
            .showIpa,
        isFalse,
      );

      await tester.tap(find.byKey(const ValueKey('craft-open-text-composer')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Write a thought'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('leaving the screen mid-Mini-Echo cancels the recording', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final tempDir = Directory.systemTemp.createTempSync('craft_screen_test_');
    addTearDown(() => deleteTempDir(tempDir));
    final originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(tempDir.path);
    addTearDown(() => PathProviderPlatform.instance = originalPathProvider);
    addTearDown(() => craftCaptureActive.value = false);

    final entry = CraftEntryModel(
      id: 'entry-echo',
      inputKind: CraftInputKind.text,
      inputMode: CraftInputMode.nativeOrMixed,
      sourceText: '时间太紧了',
      targetLanguage: 'en-US',
      naturalText: 'The timeline is too tight.',
      conciseText: 'Too tight.',
      formalText: '',
      createdAt: DateTime.utc(2026, 12, 7, 9),
      updatedAt: DateTime.utc(2026, 12, 7, 9),
    );
    await db.craftEntryDao.insertRow(entry.toRow());

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(
          () => FakeAuthCtrl.signedIn(
            profile: const UserProfile(
              id: 'u1',
              email: 'u1@example.com',
              name: 'U1',
            ),
          ),
        ),
        appPreferencesCtrlProvider.overrideWith(
          () => FakeAppPreferencesCtrl(
            initial: const AppPreferencesState(
              locale: Locale('en'),
              learningLanguage: 'en-US',
              nativeLanguage: 'zh-CN',
            ),
          ),
        ),
        craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
        craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
        craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
        craftAudioCacheProvider.overrideWithValue(
          CraftAudioCache(
            httpClient: MockClient(
              (_) async => http.Response.bytes([73, 68, 51, 1], 200),
            ),
            resolveCacheDir: () async => tempDir,
          ),
        ),
        craftEntryAlignmentRunnerProvider.overrideWithValue(
          ({required audioFile, required text, required language}) async =>
              null,
        ),
        craftCardAudioEngineFactoryProvider.overrideWithValue(
          FakeCraftCardAudioEngine.new,
        ),
        syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
        vocabularyRepositoryProvider.overrideWithValue(
          VocabularyRepository(db),
        ),
        micCaptureSessionFactoryProvider.overrideWithValue(
          () => MicCaptureSession(recorderFactory: FakeMicRecorder.new),
        ),
      ],
    );
    addTearDown(container.dispose);
    final keepAlive = container.listen(
      craftEntriesControllerProvider,
      (_, _) {},
    );
    addTearDown(keepAlive.close);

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

    final ctrl = container.read(craftEntriesControllerProvider.notifier);
    await tester.runAsync(() => ctrl.startMiniEcho(entry));
    await tester.pump();
    expect(ctrl.state.recordingEchoEntryId, entry.id);
    expect(craftCaptureActive.value, isTrue);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SizedBox.shrink(),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 50 && ctrl.state.recordingEchoEntryId != null; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }

    expect(ctrl.state.recordingEchoEntryId, isNull);
    expect(craftCaptureActive.value, isFalse);
  });

  testWidgets('leaving mid-startup discards the late-starting recording', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final tempDir = Directory.systemTemp.createTempSync('craft_screen_test_');
    addTearDown(() => deleteTempDir(tempDir));
    final originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(tempDir.path);
    addTearDown(() => PathProviderPlatform.instance = originalPathProvider);
    addTearDown(() => craftCaptureActive.value = false);

    final entry = CraftEntryModel(
      id: 'entry-echo',
      inputKind: CraftInputKind.text,
      inputMode: CraftInputMode.nativeOrMixed,
      sourceText: '时间太紧了',
      targetLanguage: 'en-US',
      naturalText: 'The timeline is too tight.',
      conciseText: 'Too tight.',
      formalText: '',
      createdAt: DateTime.utc(2026, 12, 7, 9),
      updatedAt: DateTime.utc(2026, 12, 7, 9),
    );
    await db.craftEntryDao.insertRow(entry.toRow());
    final recorder = GatedFakeMicRecorder();

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(
          () => FakeAuthCtrl.signedIn(
            profile: const UserProfile(
              id: 'u1',
              email: 'u1@example.com',
              name: 'U1',
            ),
          ),
        ),
        appPreferencesCtrlProvider.overrideWith(
          () => FakeAppPreferencesCtrl(
            initial: const AppPreferencesState(
              locale: Locale('en'),
              learningLanguage: 'en-US',
              nativeLanguage: 'zh-CN',
            ),
          ),
        ),
        craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
        craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
        craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
        craftAudioCacheProvider.overrideWithValue(
          CraftAudioCache(
            httpClient: MockClient(
              (_) async => http.Response.bytes([73, 68, 51, 1], 200),
            ),
            resolveCacheDir: () async => tempDir,
          ),
        ),
        craftEntryAlignmentRunnerProvider.overrideWithValue(
          ({required audioFile, required text, required language}) async =>
              null,
        ),
        craftCardAudioEngineFactoryProvider.overrideWithValue(
          FakeCraftCardAudioEngine.new,
        ),
        syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
        vocabularyRepositoryProvider.overrideWithValue(
          VocabularyRepository(db),
        ),
        micCaptureSessionFactoryProvider.overrideWithValue(
          () => MicCaptureSession(recorderFactory: () => recorder),
        ),
      ],
    );
    addTearDown(container.dispose);
    final keepAlive = container.listen(
      craftEntriesControllerProvider,
      (_, _) {},
    );
    addTearDown(keepAlive.close);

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

    final ctrl = container.read(craftEntriesControllerProvider.notifier);
    await tester.runAsync(() async {
      unawaited(ctrl.startMiniEcho(entry));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(ctrl.state.startingEchoEntryId, entry.id);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SizedBox.shrink(),
      ),
    );
    await tester.pump();

    recorder.startGate.complete();
    for (var i = 0; i < 200 && recorder.stopCalls == 0; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }

    expect(ctrl.state.recordingEchoEntryId, isNull);
    expect(ctrl.state.startingEchoEntryId, isNull);
    expect(craftCaptureActive.value, isFalse);
    expect(recorder.stopCalls, greaterThanOrEqualTo(1));
  });

  testWidgets(
    'leaving CraftScreen stops active take playback and cancels pending voice capture',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_screen_leave_',
      );
      addTearDown(() => deleteTempDir(tempDir));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(tempDir.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);
      addTearDown(() => craftCaptureActive.value = false);

      final takeFile = File('${tempDir.path}/take.wav')
        ..writeAsBytesSync(buildPcm16Wav(const [100, -100]));
      final entry = CraftEntryModel(
        id: 'entry-playback',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: '时间太紧了',
        targetLanguage: 'en-US',
        naturalText: 'The timeline is too tight.',
        conciseText: 'Too tight.',
        formalText: '',
        lastTakePath: takeFile.path,
        createdAt: DateTime.utc(2026, 12, 7, 9),
        updatedAt: DateTime.utc(2026, 12, 7, 9),
      );
      await db.craftEntryDao.insertRow(entry.toRow());
      final recorder = GatedFakeMicRecorder();
      final preview = FakeRecordingPreviewPlayer(emitPlayingOnActions: true);
      addTearDown(preview.dispose);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(
              profile: const UserProfile(
                id: 'u1',
                email: 'u1@example.com',
                name: 'U1',
              ),
            ),
          ),
          appPreferencesCtrlProvider.overrideWith(
            () => FakeAppPreferencesCtrl(
              initial: const AppPreferencesState(
                locale: Locale('en'),
                learningLanguage: 'en-US',
                nativeLanguage: 'zh-CN',
              ),
            ),
          ),
          craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
          craftAudioCacheProvider.overrideWithValue(
            CraftAudioCache(
              httpClient: MockClient(
                (_) async => http.Response.bytes([73, 68, 51, 1], 200),
              ),
              resolveCacheDir: () async => tempDir,
            ),
          ),
          craftEntryAlignmentRunnerProvider.overrideWithValue(
            ({required audioFile, required text, required language}) async =>
                null,
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(
            FakeCraftCardAudioEngine.new,
          ),
          recordingPreviewPlayerProvider.overrideWithValue(preview),
          syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
          ),
          micCaptureSessionFactoryProvider.overrideWithValue(
            () => MicCaptureSession(recorderFactory: () => recorder),
          ),
        ],
      );
      addTearDown(container.dispose);
      final keepAlive = container.listen(
        craftEntriesControllerProvider,
        (_, _) {},
      );
      addTearDown(keepAlive.close);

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

      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await tester.runAsync(() => ctrl.toggleTakePlayback(entry));
      await tester.pump();
      expect(ctrl.state.playingTakeEntryId, entry.id);

      await tester.runAsync(() async {
        unawaited(ctrl.startVoiceCapture());
        while (recorder.startedPaths.isEmpty) {
          await pumpEventQueue();
        }
      });
      await tester.pump();
      expect(ctrl.state.isStartingCapture, isTrue);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SizedBox.shrink(),
        ),
      );
      await tester.pump();

      recorder.startGate.complete();
      for (var i = 0; i < 200 && recorder.stopCalls == 0; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }

      expect(preview.stopCalls, greaterThanOrEqualTo(1));
      expect(ctrl.state.playingTakeEntryId, isNull);
      expect(ctrl.state.isStartingCapture, isFalse);
      expect(ctrl.state.isCapturing, isFalse);
      expect(recorder.stopCalls, greaterThanOrEqualTo(1));
    },
  );

  testWidgets(
    'mobile 180s limit in cancel zone stops recorder without uploading until release',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_screen_cancel_cap_',
      );
      addTearDown(() => deleteTempDir(tempDir));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(tempDir.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);
      addTearDown(() => craftCaptureActive.value = false);

      final voiceFile = File('${tempDir.path}/voice_cap_cancel.wav')
        ..writeAsBytesSync(List<int>.filled(512, 7));
      final recorder = FakeMicRecorder()..stopResult = () => voiceFile.path;
      final voiceApi = _VoiceCountingCraftAiApi();

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(
              profile: const UserProfile(
                id: 'u1',
                email: 'u1@example.com',
                name: 'U1',
              ),
            ),
          ),
          appPreferencesCtrlProvider.overrideWith(
            () => FakeAppPreferencesCtrl(
              initial: const AppPreferencesState(
                locale: Locale('en'),
                learningLanguage: 'en-US',
                nativeLanguage: 'zh-CN',
              ),
            ),
          ),
          craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(voiceApi),
          craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
          craftAudioCacheProvider.overrideWithValue(
            CraftAudioCache(
              httpClient: MockClient(
                (_) async => http.Response.bytes([73, 68, 51, 1], 200),
              ),
              resolveCacheDir: () async => tempDir,
            ),
          ),
          craftEntryAlignmentRunnerProvider.overrideWithValue(
            ({required audioFile, required text, required language}) async =>
                null,
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(
            FakeCraftCardAudioEngine.new,
          ),
          syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
          ),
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

      await tester.runAsync(() => container.read(authCtrlProvider.future));
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      final timers = <_ScreenTimer>[];
      ctrl.setVoiceCaptureLimitTimerFactory((duration, callback) {
        final timer = _ScreenTimer(duration, callback);
        timers.add(timer);
        return timer;
      });

      final holdButton = find.text('Hold to talk');
      expect(holdButton, findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(holdButton));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 200));
      for (var i = 0; i < 20 && timers.isEmpty; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }
      expect(timers, hasLength(1));

      expect(find.text('Release to send'), findsOneWidget);

      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(find.text('Release to cancel'), findsAtLeastNWidgets(1));

      await tester.runAsync(() async {
        timers.single.fire();
        for (var i = 0; i < 200 && recorder.stopCalls == 0; i++) {
          await pumpEventQueue();
        }
      });
      await tester.pump();
      await tester.pump();

      expect(recorder.stopCalls, 1);
      expect(voiceApi.voiceCalls, 0);
      expect(find.text('Release to cancel'), findsAtLeastNWidgets(1));
      expect(find.text('3:00 / 3:00'), findsOneWidget);
      expect(ctrl.state.isCapturing, isTrue);
      expect(ctrl.state.isVoiceLimitReached, isTrue);

      await gesture.up();
      for (
        var i = 0;
        i < 200 &&
            (ctrl.state.isCapturing ||
                ctrl.state.isVoiceLimitReached ||
                voiceFile.existsSync());
        i++
      ) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }

      expect(voiceApi.voiceCalls, 0);
      expect(ctrl.state.isCapturing, isFalse);
      expect(ctrl.state.isVoiceLimitReached, isFalse);
      expect(voiceFile.existsSync(), isFalse);
    },
  );

  testWidgets(
    'tapping a sentence while paused at 0.85x seeks and resumes at 0.85x without re-synthesizing',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_paused_sent_85_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final alignmentJson = jsonEncode([
        {'word': 'First', 'startMs': 0, 'endMs': 300},
        {'word': 'one', 'startMs': 300, 'endMs': 600},
        {'word': 'Second', 'startMs': 1100, 'endMs': 1500},
        {'word': 'part', 'startMs': 1500, 'endMs': 1900},
      ]);
      final now = DateTime.utc(2026, 12, 20, 9);
      final entry = CraftEntryModel(
        id: 'entry-paused-85',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'First one. Second part!',
        targetLanguage: 'en-US',
        naturalText: 'First one. Second part!',
        conciseText: '',
        formalText: '',
        voice: 'en-US-AvaMultilingualNeural',
        alignmentJson: alignmentJson,
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/files/s-85.mp3',
            durationMs: 2400,
          ),
        },
        createdAt: now,
        updatedAt: now,
      );
      await tester.runAsync(() => db.craftEntryDao.insertRow(entry.toRow()));

      final entriesApi = FakeCraftEntriesApi();
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(
              profile: const UserProfile(
                id: 'u1',
                email: 'u1@example.com',
                name: 'U1',
              ),
            ),
          ),
          appPreferencesCtrlProvider.overrideWith(
            () => FakeAppPreferencesCtrl(
              initial: const AppPreferencesState(
                locale: Locale('en'),
                learningLanguage: 'en-US',
                nativeLanguage: 'zh-CN',
              ),
            ),
          ),
          craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(entriesApi),
          craftAudioCacheProvider.overrideWithValue(
            CraftAudioCache(
              httpClient: MockClient(
                (_) async => http.Response.bytes([73, 68, 51, 1], 200),
              ),
              resolveCacheDir: () async => tempDir,
            ),
          ),
          craftEntryAlignmentRunnerProvider.overrideWithValue(
            ({required audioFile, required text, required language}) async =>
                null,
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(() => engine),
          syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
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
      await tester.pump();
      await tester.pump();

      await tester.runAsync(() => container.read(authCtrlProvider.future));
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await tester.runAsync(() => ctrl.togglePlay(entry, speed: 0.85));
      await tester.runAsync(() => ctrl.togglePlay(entry, speed: 0.85));
      await tester.pump();
      await tester.pump();

      expect(ctrl.pausedEntryId(), entry.id);
      expect(engine.playedPaths, hasLength(1));
      expect(container.read(craftEntriesControllerProvider).playingSpeed, 0.85);

      final card = tester.widget<CraftEntryCard>(find.byType(CraftEntryCard));
      card.onTapSentence!(const Duration(milliseconds: 1100));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump();

      expect(entriesApi.synthesizeCalls, 0);
      expect(engine.playedPaths, hasLength(1));
      expect(engine.seekPositions, [const Duration(milliseconds: 1100)]);
      expect(engine.resumeCount, 1);
      final after = container.read(craftEntriesControllerProvider);
      expect(after.playingEntryId, entry.id);
      expect(after.playingSpeed, 0.85);
      expect(ctrl.pausedEntryId(), isNull);

      await tester.runAsync(() => ctrl.togglePlay(entry, speed: 0.85));
      await tester.pump();
      await tester.pump();
      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      final sentenceSpans = selectable.textSpan!.children!
          .whereType<TextSpan>()
          .where((span) => span.recognizer != null)
          .toList();
      expect(sentenceSpans, hasLength(2));
      (sentenceSpans[0].recognizer! as TapGestureRecognizer).onTap!();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump();

      expect(entriesApi.synthesizeCalls, 0);
      expect(engine.playedPaths, hasLength(1));
      expect(engine.seekPositions.last, Duration.zero);
      expect(engine.resumeCount, 2);
      expect(container.read(craftEntriesControllerProvider).playingSpeed, 0.85);
    },
  );

  testWidgets(
    'paused 0.85x switched to 1.0x via speed pill plays tapped sentence at 1.0x',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_paused_switch_100_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final alignmentJson = jsonEncode([
        {'word': 'First', 'startMs': 0, 'endMs': 300},
        {'word': 'one', 'startMs': 300, 'endMs': 600},
        {'word': 'Second', 'startMs': 1100, 'endMs': 1500},
        {'word': 'part', 'startMs': 1500, 'endMs': 1900},
      ]);
      final now = DateTime.utc(2026, 12, 20, 9);
      final entry = CraftEntryModel(
        id: 'entry-paused-85-to-100',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'First one. Second part!',
        targetLanguage: 'en-US',
        naturalText: 'First one. Second part!',
        conciseText: '',
        formalText: '',
        voice: 'en-US-AvaMultilingualNeural',
        alignmentJson: alignmentJson,
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/files/s-85.mp3',
            durationMs: 2400,
          ),
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/files/s-100.mp3',
            durationMs: 2000,
          ),
        },
        createdAt: now,
        updatedAt: now,
      );
      await tester.runAsync(() => db.craftEntryDao.insertRow(entry.toRow()));

      final entriesApi = FakeCraftEntriesApi();
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(
            () => FakeAuthCtrl.signedIn(
              profile: const UserProfile(
                id: 'u1',
                email: 'u1@example.com',
                name: 'U1',
              ),
            ),
          ),
          appPreferencesCtrlProvider.overrideWith(
            () => FakeAppPreferencesCtrl(
              initial: const AppPreferencesState(
                locale: Locale('en'),
                learningLanguage: 'en-US',
                nativeLanguage: 'zh-CN',
              ),
            ),
          ),
          craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(entriesApi),
          craftAudioCacheProvider.overrideWithValue(
            CraftAudioCache(
              httpClient: MockClient(
                (_) async => http.Response.bytes([73, 68, 51, 1], 200),
              ),
              resolveCacheDir: () async => tempDir,
            ),
          ),
          craftEntryAlignmentRunnerProvider.overrideWithValue(
            ({required audioFile, required text, required language}) async =>
                null,
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(() => engine),
          syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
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
      await tester.pump();
      await tester.pump();

      await tester.runAsync(() => container.read(authCtrlProvider.future));
      final ctrl = container.read(craftEntriesControllerProvider.notifier);

      await tester.runAsync(() => ctrl.togglePlay(entry, speed: 0.85));
      await tester.pump();
      await tester.pump();
      expect(find.text('0.85×'), findsOneWidget);

      await tester.runAsync(() => ctrl.togglePlay(entry, speed: 0.85));
      await tester.pump();
      await tester.pump();
      expect(ctrl.pausedEntryId(), entry.id);
      expect(find.text('0.85×'), findsOneWidget);

      await tester.tap(find.text('0.85×'));
      await tester.pump();
      expect(find.text('1.0×'), findsOneWidget);

      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      final sentenceSpans = selectable.textSpan!.children!
          .whereType<TextSpan>()
          .where((span) => span.recognizer != null)
          .toList();
      expect(sentenceSpans, hasLength(2));
      (sentenceSpans[1].recognizer! as TapGestureRecognizer).onTap!();
      for (var i = 0; i < 40; i++) {
        await tester.pump();
        if (container.read(craftEntriesControllerProvider).playingEntryId ==
            entry.id) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
      await tester.pump();

      final afterSwitch = container.read(craftEntriesControllerProvider);
      expect(afterSwitch.playingEntryId, entry.id);
      expect(afterSwitch.playingSpeed, 1.0);
      expect(ctrl.pausedEntryId(), isNull);
      expect(engine.playedPaths, hasLength(2));
      expect(engine.resumeCount, 0);
      expect(engine.seekPositions.last, const Duration(milliseconds: 1100));

      (sentenceSpans[0].recognizer! as TapGestureRecognizer).onTap!();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      expect(engine.playedPaths, hasLength(2));
      expect(engine.seekPositions.last, Duration.zero);
      expect(container.read(craftEntriesControllerProvider).playingSpeed, 1.0);
    },
  );
}

class _VoiceCountingCraftAiApi extends _FakeCraftAiApi {
  int voiceCalls = 0;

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
  }
}

class _ScreenTimer implements Timer {
  _ScreenTimer(this.duration, this.callback);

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
