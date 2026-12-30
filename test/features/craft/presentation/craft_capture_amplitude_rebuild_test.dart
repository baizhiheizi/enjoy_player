import 'dart:async';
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
import 'package:enjoy_player/features/craft/presentation/widgets/craft_input_dock.dart';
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
import 'package:record/record.dart';

import '../../../helpers/fake_mic_recorder.dart';
import '../../../support/test_path_provider.dart';
import '../../../helpers/temp_dir_cleanup.dart';

class _AmpRecorder extends FakeMicRecorder {
  final amplitudeController = StreamController<Amplitude>.broadcast();

  @override
  Stream<Amplitude> onAmplitudeChanged([Duration? interval]) =>
      amplitudeController.stream;

  @override
  Future<void> dispose() async {
    await amplitudeController.close();
    await super.dispose();
  }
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

void main() {
  testWidgets(
    'capture amplitude ticks do not rebuild the feed, meter still updates',
    (tester) async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = Directory.systemTemp.createTempSync(
        'craft_amplitude_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));
      final originalPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = TestPathProvider(tempDir.path);
      addTearDown(() => PathProviderPlatform.instance = originalPathProvider);
      addTearDown(() => craftCaptureActive.value = false);
      addTearDown(() => craftCaptureAmplitudeDb.value = -60);

      for (var i = 0; i < 30; i++) {
        final at = DateTime.utc(2026, 12, 7, 9, i);
        await db.craftEntryDao.insertRow(
          CraftEntryModel(
            id: 'entry-$i',
            inputKind: CraftInputKind.text,
            inputMode: CraftInputMode.nativeOrMixed,
            sourceText: '源文本 $i',
            targetLanguage: 'en-US',
            naturalText: 'Seed sentence number $i.',
            conciseText: '',
            formalText: '',
            createdAt: at,
            updatedAt: at,
          ).toRow(),
        );
      }

      final recorder = _AmpRecorder();
      addTearDown(() => recorder.amplitudeController.close());

      var emissions = 0;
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
            () => MicCaptureSession(recorderFactory: () => recorder),
          ),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(craftEntriesControllerProvider, (_, _) {
        emissions++;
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
      expect(find.byType(CraftDayGroupedFeed), findsOneWidget);

      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await tester.runAsync(() => ctrl.startVoiceCapture());
      await tester.pump();
      expect(ctrl.state.isCapturing, isTrue);

      emissions = 0;
      final feedBefore = tester.widget(find.byType(CraftDayGroupedFeed));

      const ticks = 20;
      for (var i = 0; i < ticks; i++) {
        recorder.amplitudeController.add(
          Amplitude(current: -50.0 + i, max: -5),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(emissions, 0);
      expect(
        identical(feedBefore, tester.widget(find.byType(CraftDayGroupedFeed))),
        isTrue,
      );

      final meter = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byType(CraftInputDock),
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect(meter.value, closeTo(((-50.0 + (ticks - 1)) + 60) / 60, 1e-9));
    },
  );
}
