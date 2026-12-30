import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forced_alignment/forced_alignment.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import '../helpers/fake_craft_card_audio_engine.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_library_repository_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_preferences.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

import '../../../helpers/temp_dir_cleanup.dart';
import '../../../support/test_path_provider.dart';

class _SignedInAuth extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedIn(
    profile: UserProfile(id: 'u1', email: 'u1@example.com', name: 'U1'),
  );
}

class _SignedOutAuth extends AuthCtrl {
  @override
  Future<AuthState> build() async => const AuthSignedOut();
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
}

class _FakeEntriesApi extends CraftEntriesApi {
  _FakeEntriesApi()
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );
}

class _StubRecordingPreviewPlayer implements RecordingPreviewPlayback {
  @override
  String? get loadedPath => null;

  @override
  Stream<Duration> get position => const Stream.empty();

  @override
  Stream<Duration> get duration => const Stream.empty();

  @override
  Stream<bool> get playing => const Stream.empty();

  @override
  Future<void> play(String path) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> playOrPauseTake(String path) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

CraftEntryModel _sampleEntry({
  String naturalText = 'First sentence. Second sentence!',
  String id = 'entry-card-1',
}) => CraftEntryModel(
  id: id,
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: '第一句。第二句！',
  targetLanguage: 'en-US',
  naturalText: naturalText,
  conciseText: 'Short.',
  formalText: 'First formal. Second formal.',
  voice: 'en-US-AvaMultilingualNeural',
  audioVariants: const {
    'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
      audioUrl: 'https://enjoy.test/audio/card.mp3',
      durationMs: 2000,
    ),
  },
  createdAt: DateTime.utc(2026, 12, 20, 10),
  updatedAt: DateTime.utc(2026, 12, 20, 10),
);

Future<Float32List> _dummyPcm(Uint8List _) async =>
    Float32List(kAlignmentSampleRate);

AlignmentSuccess _successFor(List<AlignmentSegment> segments) {
  return AlignmentSuccess(
    AlignmentResult(
      timeline: [
        for (final s in segments)
          TimelineEntry(
            type: TimelineEntryType.segment,
            text: s.text,
            startTime: s.startTime,
            endTime: s.endTime,
            id: s.id,
            timeline: [
              TimelineEntry(
                type: TimelineEntryType.word,
                text: s.text.split(' ').first,
                startTime: s.startTime,
                endTime: s.endTime,
                timeline: [
                  TimelineEntry(
                    type: TimelineEntryType.phone,
                    text: 'ə',
                    startTime: s.startTime,
                    endTime: s.endTime,
                  ),
                ],
              ),
            ],
          ),
      ],
      wordTimeline: const [],
      transcript: segments.map((s) => s.text).join(' '),
      language: 'en-US',
      durationSeconds: 2,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<
    ({
      ProviderContainer container,
      AppDatabase db,
      Directory root,
      List<(SyncEntityType, String, SyncAction)> syncEvents,
    })
  >
  setUpEnv({
    required bool signedIn,
    required CraftTimelineEnricher enricher,
  }) async {
    final root = await Directory.systemTemp.createTemp('craft_lib_export_');
    addTearDown(() => deleteTempDir(root));
    final prevPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(root.path);
    addTearDown(() => PathProviderPlatform.instance = prevPathProvider);

    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);

    final syncEvents = <(SyncEntityType, String, SyncAction)>[];
    Future<void> enqueueSync(
      SyncEntityType type,
      String id,
      SyncAction action,
    ) async {
      syncEvents.add((type, id, action));
    }

    final storage = FileStorage();
    final repo = CraftLibraryRepository(db, storage, enqueueSync: enqueueSync);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authCtrlProvider.overrideWith(
          signedIn ? _SignedInAuth.new : _SignedOutAuth.new,
        ),
        appPreferencesCtrlProvider.overrideWith(_FakeAppPrefs.new),
        craftPreferencesCtrlProvider.overrideWith(_StubCraftPrefs.new),
        craftAiApiProvider.overrideWithValue(_FakeCraftAiApi()),
        craftEntriesApiProvider.overrideWithValue(_FakeEntriesApi()),
        craftAudioCacheProvider.overrideWithValue(
          CraftAudioCache(
            httpClient: MockClient(
              (_) async => http.Response.bytes([73, 68, 51, 3, 0, 1, 2], 200),
            ),
            resolveCacheDir: () async => root,
          ),
        ),
        craftCardAudioEngineFactoryProvider.overrideWithValue(() => engine),
        craftTimelineEnricherProvider.overrideWithValue(enricher),
        craftLibraryRepositoryProvider.overrideWithValue(repo),
        syncEnqueueProvider.overrideWithValue(enqueueSync),
        recordingPreviewPlayerProvider.overrideWithValue(
          _StubRecordingPreviewPlayer(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authCtrlProvider.future);
    await container.read(appPreferencesCtrlProvider.future);
    container.read(craftEntriesControllerProvider);

    return (container: container, db: db, root: root, syncEvents: syncEvents);
  }

  test(
    'saveEntryToLibrary imports provider=craft, enqueues sync, and stores aligned transcript',
    () async {
      final segmentsCaptured = <List<AlignmentSegment>>[];
      final env = await setUpEnv(
        signedIn: true,
        enricher: CraftTimelineEnricher(
          enabled: true,
          decodePcm: _dummyPcm,
          alignSegmentsFn:
              ({
                required sourcePcm16k,
                required language,
                required segments,
              }) async {
                segmentsCaptured.add(segments);
                return _successFor(segments);
              },
        ),
      );

      final ctrl = env.container.read(craftEntriesControllerProvider.notifier);
      final mediaId = await ctrl.saveEntryToLibrary(_sampleEntry());

      expect(mediaId, isNotNull);
      final audio = await MediaRegistry(env.db).getAudioById(mediaId!);
      expect(audio, isNotNull);
      expect(audio!.provider, 'craft');
      expect(audio.source, 'craft-card');
      expect(audio.syncStatus, 'pending');
      expect(
        env.syncEvents.any(
          (e) => e.$1 == SyncEntityType.audio && e.$2 == mediaId,
        ),
        isTrue,
      );

      expect(segmentsCaptured, hasLength(1));
      expect(segmentsCaptured.single.map((s) => s.text).toList(), [
        'First sentence.',
        'Second sentence!',
      ]);

      final transcripts = await env.db.transcriptDao.listForTarget(
        'Audio',
        mediaId,
      );
      expect(transcripts, hasLength(1));
      final decoded = jsonDecode(transcripts.single.timelineJson) as List;
      expect(decoded, hasLength(2));
      expect((decoded.first as Map)['timeline'], isNotEmpty);
    },
  );

  test(
    'saveEntryToLibrary fails closed with null timeline when alignment rejects or is disabled',
    () async {
      final env = await setUpEnv(
        signedIn: true,
        enricher: CraftTimelineEnricher(
          enabled: true,
          decodePcm: _dummyPcm,
          alignSegmentsFn:
              ({
                required sourcePcm16k,
                required language,
                required segments,
              }) async => const AlignmentFailed(
                AlignmentFailure(
                  reason: AlignmentFailureReason.spokenReferenceUnavailable,
                ),
              ),
        ),
      );

      final ctrl = env.container.read(craftEntriesControllerProvider.notifier);
      final mediaId = await ctrl.saveEntryToLibrary(_sampleEntry());

      expect(mediaId, isNotNull);
      final audio = await MediaRegistry(env.db).getAudioById(mediaId!);
      expect(audio, isNotNull);
      expect(audio!.provider, 'craft');

      final transcripts = await env.db.transcriptDao.listForTarget(
        'Audio',
        mediaId,
      );
      expect(transcripts, isEmpty);
    },
  );

  test(
    'saveEntryToLibrary requires signed-in user and emits CraftSignInRequiredFailure',
    () async {
      final env = await setUpEnv(
        signedIn: false,
        enricher: CraftTimelineEnricher(enabled: false),
      );

      final ctrl = env.container.read(craftEntriesControllerProvider.notifier);
      final mediaId = await ctrl.saveEntryToLibrary(_sampleEntry());

      expect(mediaId, isNull);
      expect(
        env.container.read(craftEntriesControllerProvider).failure,
        isA<CraftSignInRequiredFailure>(),
      );
    },
  );

  test(
    'exportEntryAudio invokes injected saveOrShareFileFn with sanitized mp3 filename and mimeType',
    () async {
      final env = await setUpEnv(
        signedIn: true,
        enricher: CraftTimelineEnricher(enabled: false),
      );

      String? capturedPath;
      String? capturedName;
      String? capturedMime;
      final ctrl = env.container.read(craftEntriesControllerProvider.notifier);
      ctrl.saveOrShareFileFn =
          ({
            required sourcePath,
            required fileName,
            required mimeType,
            dialogTitle,
          }) async {
            capturedPath = sourcePath;
            capturedName = fileName;
            capturedMime = mimeType;
            return FileShareOutcome.saved;
          };

      final outcome = await ctrl.exportEntryAudio(
        _sampleEntry(naturalText: 'Hello/world: test?  Yes!'),
      );

      expect(outcome, FileShareOutcome.saved);
      expect(capturedPath, isNotNull);
      expect(await File(capturedPath!).exists(), isTrue);
      expect(capturedName, 'Hello world test Yes!.mp3');
      expect(capturedMime, 'audio/mpeg');
    },
  );

  test(
    'exportEntryAudio returns cancelled outcome from saveOrShareFileFn',
    () async {
      final env = await setUpEnv(
        signedIn: true,
        enricher: CraftTimelineEnricher(enabled: false),
      );

      final ctrl = env.container.read(craftEntriesControllerProvider.notifier);
      ctrl.saveOrShareFileFn =
          ({
            required sourcePath,
            required fileName,
            required mimeType,
            dialogTitle,
          }) async => FileShareOutcome.cancelled;

      final outcome = await ctrl.exportEntryAudio(_sampleEntry());
      expect(outcome, FileShareOutcome.cancelled);
    },
  );

  test(
    'exportEntryAudio truncates filename by code points without splitting emoji surrogate pairs',
    () async {
      final env = await setUpEnv(
        signedIn: true,
        enricher: CraftTimelineEnricher(enabled: false),
      );

      String? capturedName;
      final ctrl = env.container.read(craftEntriesControllerProvider.notifier);
      ctrl.saveOrShareFileFn =
          ({
            required sourcePath,
            required fileName,
            required mimeType,
            dialogTitle,
          }) async {
            capturedName = fileName;
            return FileShareOutcome.saved;
          };

      final textWithStraddlingEmoji = '${'a' * 39}😀${'b' * 10}';
      final outcome = await ctrl.exportEntryAudio(
        _sampleEntry(naturalText: textWithStraddlingEmoji),
      );

      expect(outcome, FileShareOutcome.saved);
      expect(capturedName, '${'a' * 39}😀.mp3');
      final hasLoneSurrogate = capturedName!.codeUnits.asMap().entries.any((e) {
        final unit = e.value;
        if (unit >= 0xD800 && unit <= 0xDBFF) {
          return e.key + 1 >= capturedName!.codeUnits.length ||
              capturedName!.codeUnits[e.key + 1] < 0xDC00 ||
              capturedName!.codeUnits[e.key + 1] > 0xDFFF;
        }
        if (unit >= 0xDC00 && unit <= 0xDFFF) {
          return e.key == 0 ||
              capturedName!.codeUnits[e.key - 1] < 0xD800 ||
              capturedName!.codeUnits[e.key - 1] > 0xDBFF;
        }
        return false;
      });
      expect(hasLoneSurrogate, isFalse);
    },
  );
}
