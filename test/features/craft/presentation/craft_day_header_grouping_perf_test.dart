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
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen_day_header.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_day_grouped_feed.dart';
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

bool _legacyIsSameLocalDay(DateTime a, DateTime b) =>
    craftLocalDayKey(a) == craftLocalDayKey(b);

String _legacyDayHeaderFor(
  BuildContext context,
  DateTime createdAt,
  AppLocalizations l10n,
) {
  return craftDayHeaderForLocal(context, createdAt.toLocal(), l10n);
}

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

CraftEntryModel _entryAt(int i, DateTime at) => CraftEntryModel(
  id: 'entry-$i',
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'src $i',
  targetLanguage: 'en-US',
  naturalText: 'Sentence $i.',
  conciseText: 'Short $i.',
  formalText: 'Formal $i.',
  highlights: const [],
  audioVariants: const {},
  contextRef: const {},
  createdAt: at,
  updatedAt: at,
);

void main() {
  test(
    'countCraftEntriesOnLocalDay matches legacy day comparison across days',
    () {
      final nowLocal = DateTime(2026, 12, 16, 14, 30);
      final entries = [
        _entryAt(0, DateTime(2026, 12, 16, 0, 5).toUtc()),
        _entryAt(1, DateTime(2026, 12, 16, 23, 55).toUtc()),
        _entryAt(2, DateTime(2026, 12, 15, 23, 59).toUtc()),
        _entryAt(3, DateTime(2026, 12, 14, 12, 0).toUtc()),
        _entryAt(4, DateTime(2026, 12, 16, 12, 0).toUtc()),
      ];

      final fast = countCraftEntriesOnLocalDay(entries, reference: nowLocal);
      final legacy = entries
          .where((e) => _legacyIsSameLocalDay(e.createdAt, nowLocal))
          .length;

      expect(fast, 3);
      expect(fast, legacy);
    },
  );

  testWidgets(
    'CraftDayGroupedFeed formats headers once per day and retains across rebuilds',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync('craft_day_hdr_');
      addTearDown(() => deleteTempDir(tempDir));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(tempDir.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);

      final now = DateTime.now();
      final todayNoon = DateTime(now.year, now.month, now.day, 12);
      final yesterdayNoon = todayNoon.subtract(const Duration(days: 1));
      final olderNoon = todayNoon.subtract(const Duration(days: 3));
      final feed = [
        _entryAt(0, todayNoon),
        _entryAt(1, todayNoon.subtract(const Duration(minutes: 10))),
        _entryAt(2, yesterdayNoon),
        _entryAt(3, yesterdayNoon.subtract(const Duration(minutes: 10))),
        _entryAt(4, olderNoon),
        _entryAt(5, olderNoon.subtract(const Duration(minutes: 10))),
      ];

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
                (_) async => http.Response.bytes(const [1], 200),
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

      Widget buildWithPlaying(String? playingEntryId) {
        final state = CraftEntriesState(playingEntryId: playingEntryId);
        return UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            theme: buildAppTheme(),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  CraftDayGroupedFeed(
                    feed: feed,
                    state: state,
                    isWide: true,
                    todayCount: 2,
                  ),
                ],
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildWithPlaying(null));
      await tester.pumpAndSettle();

      expect(find.text('Today · 2'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);

      await tester.pumpWidget(buildWithPlaying('entry-0'));
      await tester.pump();
      expect(find.text('Today · 2'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
    },
  );

  testWidgets(
    'Craft day-header + today-count A/B microbenchmark (500 entries x 300 passes)',
    tags: 'perf',
    skip: true,
    (tester) async {
      final mode = Platform.environment['CRAFT_DAY_BENCH_MODE'] ?? 'fast';
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 12);
      final entries = List<CraftEntryModel>.generate(500, (i) {
        final dayOffset = i ~/ 5;
        return _entryAt(i, today.subtract(Duration(days: dayOffset)));
      });

      late BuildContext capturedContext;
      late AppLocalizations l10n;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              capturedContext = context;
              l10n = AppLocalizations.of(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();

      const passes = 300;
      var sink = 0;

      void runPass() {
        if (mode == 'legacy') {
          var todayCount = 0;
          for (final e in entries) {
            if (_legacyIsSameLocalDay(e.createdAt, now)) todayCount++;
          }
          sink += todayCount;
          String? lastHeader;
          for (final e in entries) {
            final header = _legacyDayHeaderFor(
              capturedContext,
              e.createdAt,
              l10n,
            );
            if (header != lastHeader) {
              lastHeader = header;
              sink += header.length;
            }
          }
        } else {
          final nowLocal = DateTime.now();
          final todayKey = craftLocalDayKey(nowLocal);
          final yesterdayKey = craftLocalDayKey(
            nowLocal.subtract(const Duration(days: 1)),
          );
          final localeTag = Localizations.localeOf(
            capturedContext,
          ).toLanguageTag();
          sink += countCraftEntriesOnLocalDay(entries, reference: nowLocal);
          int? lastDayKey;
          String? lastHeader;
          final headers = <int, String>{};
          for (final e in entries) {
            final local = e.createdAt.toLocal();
            final dayKey = local.year * 10000 + local.month * 100 + local.day;
            if (dayKey != lastDayKey) {
              lastDayKey = dayKey;
              final header = headers[dayKey] ??= craftDayHeaderForLocal(
                capturedContext,
                local,
                l10n,
                todayDayKey: todayKey,
                yesterdayDayKey: yesterdayKey,
                localeTag: localeTag,
              );
              if (header != lastHeader) {
                lastHeader = header;
                sink += header.length;
              }
            }
          }
        }
      }

      for (var w = 0; w < 20; w++) {
        runPass();
      }
      final sw = Stopwatch()..start();
      for (var p = 0; p < passes; p++) {
        runPass();
      }
      sw.stop();

      // ignore: avoid_print
      print(
        'CRAFT_DAY_BENCH[$mode]: ${sw.elapsedMicroseconds} us total '
        '(${(sw.elapsedMicroseconds / passes).toStringAsFixed(1)} us/pass, '
        'sink=$sink)',
      );
    },
  );
}
