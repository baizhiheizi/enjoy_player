import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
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
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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

void main() {
  test(
    'submitText streams, persists to Drift, auto-plays, switches variant, saves chunk, and supports undo delete',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_cache_test_',
      );
      addTearDown(() => tempDir.deleteSync(recursive: true));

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
      addTearDown(() => tempDir.deleteSync(recursive: true));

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
}
