import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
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
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import '../helpers/fake_craft_card_audio_engine.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_day_grouped_feed.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_wide_input_row.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';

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
        voices: [...kFallbackCraftVoices],
        proUnlocked: false,
        defaultVoice: 'en-US-AvaMultilingualNeural',
        canonicalLocale: 'en-US',
      );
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

CraftEntryModel _makeEntry(int i, {DateTime? at}) {
  final ts = at ?? DateTime.utc(2026, 12, 7, 9, i % 60);
  return CraftEntryModel(
    id: 'entry-$i',
    inputKind: CraftInputKind.text,
    inputMode: CraftInputMode.nativeOrMixed,
    sourceText: '源文本 $i',
    targetLanguage: 'en-US',
    naturalText: 'Seed sentence number $i.',
    conciseText: 'Seed $i.',
    formalText: 'Seed sentence $i.',
    highlights: const [CraftHighlight(phrase: 'seed', note: 'noun')],
    audioVariants: const {
      'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
        audioUrl: 'https://cdn.test/a.mp3',
        format: 'mp3',
      ),
    },
    contextRef: const {'kind': 'topic', 'id': 't1'},
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  test('CraftEntryModel and CraftAudioVariantMeta value equality', () {
    final a = _makeEntry(1);
    final b = _makeEntry(1);
    final c = a.copyWith(naturalText: 'Changed sentence.');

    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));
    expect(a, isNot(equals(c)));

    const m1 = CraftAudioVariantMeta(
      audioUrl: 'https://cdn.test/a.mp3',
      r2Key: 'k1',
      durationMs: 1200,
      provider: 'azure',
      format: 'mp3',
    );
    const m2 = CraftAudioVariantMeta(
      audioUrl: 'https://cdn.test/a.mp3',
      r2Key: 'k1',
      durationMs: 1200,
      provider: 'azure',
      format: 'mp3',
    );
    const m3 = CraftAudioVariantMeta(
      audioUrl: 'https://cdn.test/b.mp3',
      r2Key: 'k1',
      durationMs: 1200,
      provider: 'azure',
      format: 'mp3',
    );
    expect(m1, equals(m2));
    expect(m1.hashCode, equals(m2.hashCode));
    expect(m1, isNot(equals(m3)));
  });

  testWidgets(
    'keystrokes and no-op DB writes do not rebuild CraftDayGroupedFeed or cards',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_rebuild_iso_');
      addTearDown(() => deleteTempDir(tempDir));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(tempDir.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

      final seeded = [for (var i = 0; i < 6; i++) _makeEntry(i)];
      for (final entry in seeded) {
        await db.craftEntryDao.insertRow(entry.toRow());
      }

      var streamEmissions = 0;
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
                (_) async => http.Response.bytes(const [73, 68, 51, 1], 200),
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
            () => MicCaptureSession(recorderFactory: FakeMicRecorder.new),
          ),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(craftEntriesStreamProvider, (_, _) {
        streamEmissions++;
      });
      addTearDown(sub.close);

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

      expect(find.byType(CraftWideInputRow), findsOneWidget);
      expect(find.byType(CraftDayGroupedFeed), findsOneWidget);
      final feedBefore = tester.widget(find.byType(CraftDayGroupedFeed));
      final firstCardBefore = tester.widget<CraftEntryCard>(
        find.byType(CraftEntryCard).first,
      );

      final field = find.descendant(
        of: find.byType(CraftWideInputRow),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, 'Hello world');
      await tester.pump();
      await tester.enterText(field, 'Hello world again with more typing');
      await tester.pump();

      expect(
        identical(feedBefore, tester.widget(find.byType(CraftDayGroupedFeed))),
        isTrue,
      );
      expect(
        identical(
          firstCardBefore,
          tester.widget<CraftEntryCard>(find.byType(CraftEntryCard).first),
        ),
        isTrue,
      );

      final baselineEmissions = streamEmissions;
      await tester.runAsync(() async {
        await db.craftEntryDao.insertRow(seeded.first.toRow());
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(streamEmissions, baselineEmissions);
      expect(
        identical(feedBefore, tester.widget(find.byType(CraftDayGroupedFeed))),
        isTrue,
      );
      expect(
        identical(
          firstCardBefore,
          tester.widget<CraftEntryCard>(find.byType(CraftEntryCard).first),
        ),
        isTrue,
      );
    },
  );

  testWidgets('500-entry CraftScreen builds and flings cleanly', (
    tester,
  ) async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final tempDir = Directory.systemTemp.createTempSync('craft_500_fling_');
    addTearDown(() => deleteTempDir(tempDir));
    final originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(tempDir.path);
    addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

    final base = DateTime.utc(2026, 12, 7, 12, 0);
    await db.batch((b) {
      b.insertAll(db.craftEntries, [
        for (var i = 0; i < 500; i++)
          _makeEntry(i, at: base.subtract(Duration(hours: i * 4))).toRow(),
      ]);
    });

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
              (_) async => http.Response.bytes(const [73, 68, 51, 1], 200),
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
          () => MicCaptureSession(recorderFactory: FakeMicRecorder.new),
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

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(CraftEntryCard), findsWidgets);
    expect(find.byType(CraftEntryCard).evaluate().length, lessThan(50));

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -4000),
      8000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
