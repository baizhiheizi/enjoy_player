import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_input_dock.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../support/test_path_provider.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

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

class _FakeCraftEntriesApi extends CraftEntriesApi {
  _FakeCraftEntriesApi()
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );
}

void main() {
  testWidgets(
    'CraftScreen renders Duet single-screen workbench, inspiration chips, streaming card, and Pro gate',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_screen_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final engine = FakeCraftCardAudioEngine();

      await tester.pumpWidget(
        ProviderScope(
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
      await tester.pumpAndSettle();

      expect(find.byType(CraftEntryCard), findsOneWidget);
      expect(
        find.text('Let us push the schedule back two days.'),
        findsOneWidget,
      );
      expect(find.text('Upgraded from your phrasing'), findsOneWidget);

      await tester.tap(find.text('Ava (US · Natural)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('MiniMax Pro Narrator'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Available with Enjoy Pro'), findsOneWidget);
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
    addTearDown(() => tempDir.deleteSync(recursive: true));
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
        authCtrlProvider.overrideWith(_SignedInAuth.new),
        appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
        craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
        craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
        craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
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
          () => FakeCraftCardAudioEngine(),
        ),
        syncEnqueueProvider.overrideWithValue((_, _, _) async {}),
        vocabularyRepositoryProvider.overrideWithValue(
          VocabularyRepository(db),
        ),
        micCaptureSessionFactoryProvider.overrideWithValue(
          () => MicCaptureSession(recorderFactory: () => FakeMicRecorder()),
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
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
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
    addTearDown(() => tempDir.deleteSync(recursive: true));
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
        authCtrlProvider.overrideWith(_SignedInAuth.new),
        appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
        craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
        craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
        craftEntriesApiProvider.overrideWithValue(_FakeCraftEntriesApi()),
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
          () => FakeCraftCardAudioEngine(),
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
    late final Future<void> startFuture;
    await tester.runAsync(() async {
      startFuture = ctrl.startMiniEcho(entry);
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

    await tester.runAsync(() async {
      recorder.startGate.complete();
      await startFuture;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(ctrl.state.recordingEchoEntryId, isNull);
    expect(ctrl.state.startingEchoEntryId, isNull);
    expect(craftCaptureActive.value, isFalse);
    expect(recorder.stopCalls, greaterThanOrEqualTo(1));
  });
}
