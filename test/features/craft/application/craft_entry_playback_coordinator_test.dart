import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_playback_coordinator.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../fakes/fakes.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../helpers/fake_craft_card_audio_engine.dart';

final class _GatedEntriesApi extends CraftEntriesApi {
  _GatedEntriesApi(this.synthesizeGate)
    : super(
        ApiClient(
          httpClient: http.Client(),
          getBaseUrl: () async => 'https://enjoy.test',
          getAccessToken: () async => 'tok',
        ),
      );

  final Completer<Map<String, dynamic>> synthesizeGate;
  final Completer<void> synthesizeStarted = Completer<void>();

  @override
  Future<Map<String, dynamic>> synthesize(
    String id, {
    required String variant,
    String? voice,
    double speed = 1.0,
  }) {
    if (!synthesizeStarted.isCompleted) synthesizeStarted.complete();
    return synthesizeGate.future;
  }
}

final class _GatedPlayEngine implements CraftCardAudioEngine {
  _GatedPlayEngine({this.playGate});

  final Completer<void>? playGate;
  final Completer<void> playStarted = Completer<void>();
  final _complete = StreamController<void>.broadcast();
  final List<String> playedPaths = [];
  final List<Duration> seekPositions = [];
  int pauseCount = 0;
  int resumeCount = 0;
  int stopCount = 0;
  bool throwOnNextPause = false;
  bool throwOnNextResume = false;
  bool throwOnNextStop = false;

  @override
  Stream<void> get onComplete => _complete.stream;

  @override
  Future<bool> playFile(String path) async {
    if (!playStarted.isCompleted) playStarted.complete();
    if (playGate != null) await playGate!.future;
    playedPaths.add(path);
    return true;
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    if (throwOnNextPause) {
      throwOnNextPause = false;
      throw StateError('pause failed');
    }
  }

  @override
  Future<bool> resume() async {
    resumeCount++;
    if (throwOnNextResume) {
      throwOnNextResume = false;
      throw StateError('resume failed');
    }
    return true;
  }

  @override
  Future<void> seek(Duration position) async {
    seekPositions.add(position);
  }

  @override
  Future<void> stop() async {
    stopCount++;
    if (throwOnNextStop) {
      throwOnNextStop = false;
      throw StateError('stop failed');
    }
  }

  void emitComplete() {
    if (!_complete.isClosed) _complete.add(null);
  }

  @override
  Future<void> dispose() async {
    await _complete.close();
  }
}

CraftEntryModel _entryWithAudio(String id) => CraftEntryModel(
  id: id,
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'schedule is tight',
  targetLanguage: 'en-US',
  naturalText: 'The timeline is too tight.',
  conciseText: 'Too tight.',
  formalText: 'Our timeline is quite constrained.',
  voice: 'en-US-AvaMultilingualNeural',
  audioVariants: const {
    'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
      audioUrl: 'https://enjoy.test/audio/natural.mp3',
      durationMs: 1000,
    ),
  },
  createdAt: DateTime.utc(2026, 12, 7, 9),
  updatedAt: DateTime.utc(2026, 12, 7, 9),
);

CraftEntryModel _entryWithoutAudio(String id) => CraftEntryModel(
  id: id,
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: 'schedule is tight',
  targetLanguage: 'en-US',
  naturalText: 'The timeline is too tight.',
  conciseText: 'Too tight.',
  formalText: 'Our timeline is quite constrained.',
  voice: 'en-US-AvaMultilingualNeural',
  createdAt: DateTime.utc(2026, 12, 7, 9),
  updatedAt: DateTime.utc(2026, 12, 7, 9),
);

void main() {
  test('stopPlayback and account switch abort in-flight synthesize before DB write, download, or play', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_synth_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithoutAudio('entry-synth');
    await db.craftEntryDao.insertRow(entry.toRow());

    final env = FakeCraftSessionEnv(db);
    final synthGate = Completer<Map<String, dynamic>>();
    final entriesApi1 = _GatedEntriesApi(synthGate);
    var httpDownloads = 0;
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => entriesApi1,
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient((_) async {
          httpDownloads++;
          return http.Response.bytes([73, 68, 51, 1], 200);
        }),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    final playFuture = coordinator.playEntryAudioAndAlign(entry);
    await entriesApi1.synthesizeStarted.future;
    expect(env.state.loadingAudioEntryId, entry.id);

    await coordinator.stopPlayback();
    expect(env.state.loadingAudioEntryId, isNull);

    synthGate.complete({
      'audioUrl': 'https://enjoy.test/audio/new.mp3',
      'durationMs': 900,
      'entry': {
        'id': entry.id,
        'inputKind': 'text',
        'inputMode': 'native_or_mixed',
        'sourceText': 'schedule is tight',
        'targetLanguage': 'en-US',
        'naturalText': 'Changed on server.',
        'conciseText': 'Too tight.',
        'formalText': 'Our timeline is quite constrained.',
        'createdAt': '2026-12-07T09:00:00.000000Z',
        'updatedAt': '2026-12-07T09:05:00.000000Z',
      },
    });
    await playFuture;

    expect(httpDownloads, 0);
    expect(engine.playedPaths, isEmpty);
    expect(env.state.playingEntryId, isNull);
    final row = await db.craftEntryDao.getById(entry.id);
    expect(row!.naturalText, 'The timeline is too tight.');

    final synthGate2 = Completer<Map<String, dynamic>>();
    final entriesApi2 = _GatedEntriesApi(synthGate2);
    final coordinator2 = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => entriesApi2,
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient((_) async {
          httpDownloads++;
          return http.Response.bytes([73, 68, 51, 1], 200);
        }),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator2.dispose);

    final switchFuture = coordinator2.playEntryAudioAndAlign(entry);
    await entriesApi2.synthesizeStarted.future;
    env.userId = 'u2';
    coordinator2.handleAccountSwitch();
    synthGate2.complete({
      'audioUrl': 'https://enjoy.test/audio/u1.mp3',
      'durationMs': 900,
    });
    await switchFuture;

    expect(httpDownloads, 0);
    expect(engine.playedPaths, isEmpty);
    expect(env.state.playingEntryId, isNull);
  });

  test('stopPlayback and account switch abort in-flight audio download before engine play', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_dl_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-dl');
    final env = FakeCraftSessionEnv(db);
    final dlStarted1 = Completer<void>();
    final dlGate1 = Completer<http.Response>();
    final dlStarted2 = Completer<void>();
    final dlGate2 = Completer<http.Response>();
    var callIndex = 0;
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient((_) {
          final idx = callIndex++;
          if (idx == 0) {
            if (!dlStarted1.isCompleted) dlStarted1.complete();
            return dlGate1.future;
          }
          if (!dlStarted2.isCompleted) dlStarted2.complete();
          return dlGate2.future;
        }),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    final play1 = coordinator.playEntryAudioAndAlign(entry);
    await dlStarted1.future;
    await coordinator.stopPlayback();
    dlGate1.complete(http.Response.bytes([73, 68, 51, 1], 200));
    await play1;
    expect(engine.playedPaths, isEmpty);
    expect(env.state.playingEntryId, isNull);

    final entry2 = _entryWithAudio('entry-dl-2').copyWith(
      audioVariants: const {
        'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
          audioUrl: 'https://enjoy.test/audio/natural2.mp3',
          durationMs: 1000,
        ),
      },
    );
    final play2 = coordinator.playEntryAudioAndAlign(entry2);
    await dlStarted2.future;
    env.userId = 'u2';
    dlGate2.complete(http.Response.bytes([73, 68, 51, 2], 200));
    await play2;
    expect(engine.playedPaths, isEmpty);
    expect(env.state.playingEntryId, isNull);
  });

  test('stopPlayback during engine.playFile stops engine and account switch aborts background alignment DB write', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_align_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-align');
    await db.craftEntryDao.insertRow(entry.toRow());
    final env = FakeCraftSessionEnv(db);

    final playGate = Completer<void>();
    final gatedEngine = _GatedPlayEngine(playGate: playGate);
    addTearDown(gatedEngine.dispose);

    final coordStopDuringPlay = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => gatedEngine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordStopDuringPlay.dispose);

    final p1 = coordStopDuringPlay.playEntryAudioAndAlign(entry);
    await gatedEngine.playStarted.future;
    await coordStopDuringPlay.stopPlayback();
    playGate.complete();
    await p1;
    expect(gatedEngine.stopCount, greaterThanOrEqualTo(2));
    expect(env.state.playingEntryId, isNull);

    final alignStarted = Completer<void>();
    final alignGate = Completer<List<Map<String, Object>>?>();
    final readyEngine = FakeCraftCardAudioEngine();
    addTearDown(readyEngine.dispose);

    final coordAlign = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => readyEngine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) {
            if (!alignStarted.isCompleted) alignStarted.complete();
            return alignGate.future;
          },
    );
    addTearDown(coordAlign.dispose);

    await coordAlign.playEntryAudioAndAlign(entry);
    expect(env.state.playingEntryId, entry.id);
    await alignStarted.future;

    env.userId = 'u2';
    coordAlign.handleAccountSwitch();
    alignGate.complete([
      {'word': 'The', 'startMs': 0, 'endMs': 200},
    ]);
    await pumpEventQueue();

    final row = await db.craftEntryDao.getById(entry.id);
    expect(row!.alignmentJson, isNull);
  });

  test('togglePlay pauses on second toggle and resumes without re-calling playFile', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_toggle_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-toggle');
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    await coordinator.togglePlay(entry);
    expect(engine.playedPaths, hasLength(1));
    expect(env.state.playingEntryId, entry.id);

    await coordinator.togglePlay(entry);
    expect(engine.pauseCount, 1);
    expect(engine.stopCount, 0);
    expect(engine.isPaused, isTrue);
    expect(env.state.playingEntryId, isNull);
    expect(coordinator.pausedEntryId, entry.id);

    await coordinator.togglePlay(entry);
    expect(engine.resumeCount, 1);
    expect(engine.playedPaths, hasLength(1));
    expect(engine.isPlaying, isTrue);
    expect(engine.isPaused, isFalse);
    expect(env.state.playingEntryId, entry.id);
    expect(coordinator.pausedEntryId, isNull);
  });

  test(
    'switching entry, variant, or speed clears paused state and starts fresh',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_switch_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-a').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/a-natural-100.mp3',
            durationMs: 1000,
          ),
          'natural:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/a-natural-85.mp3',
            durationMs: 1200,
          ),
          'concise:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/a-concise-100.mp3',
            durationMs: 700,
          ),
        },
      );
      final entryB = _entryWithAudio('entry-b').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/b-natural-100.mp3',
            durationMs: 1000,
          ),
          'natural:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/b-natural-85.mp3',
            durationMs: 1200,
          ),
        },
      );
      await db.craftEntryDao.insertRow(entryA.toRow());
      await db.craftEntryDao.insertRow(entryB.toRow());

      final env = FakeCraftSessionEnv(db);
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entryA);
      await coordinator.togglePlay(entryA);
      expect(coordinator.pausedEntryId, entryA.id);

      await coordinator.togglePlay(entryB);
      expect(engine.resumeCount, 0);
      expect(engine.playedPaths, hasLength(2));
      expect(env.state.playingEntryId, entryB.id);

      await coordinator.togglePlay(entryB);
      expect(coordinator.pausedEntryId, entryB.id);

      await coordinator.togglePlay(entryB, speed: 0.85);
      expect(engine.resumeCount, 0);
      expect(engine.playedPaths, hasLength(3));
      expect(env.state.playingSpeed, 0.85);

      await coordinator.togglePlay(entryA);
      await coordinator.togglePlay(entryA);
      await coordinator.switchVariant(entryA, CraftVariant.concise);
      expect(engine.resumeCount, 0);
      expect(engine.playedPaths, hasLength(5));
      expect(coordinator.pausedEntryId, isNull);
    },
  );

  test(
    'onComplete, stopPlayback, and handleAccountSwitch clear paused state',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_clear_');
      addTearDown(() => deleteTempDir(root));

      final entry = _entryWithAudio('entry-clear');
      final env = FakeCraftSessionEnv(db);
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entry);
      await coordinator.togglePlay(entry);
      engine.emitComplete();
      await pumpEventQueue();
      expect(coordinator.pausedEntryId, isNull);
      await coordinator.togglePlay(entry);
      expect(engine.resumeCount, 0);
      expect(engine.playedPaths, hasLength(2));

      await coordinator.togglePlay(entry);
      await coordinator.stopPlayback();
      expect(coordinator.pausedEntryId, isNull);
      await coordinator.togglePlay(entry);
      expect(engine.resumeCount, 0);
      expect(engine.playedPaths, hasLength(3));

      await coordinator.togglePlay(entry);
      coordinator.handleAccountSwitch();
      expect(coordinator.pausedEntryId, isNull);
      await coordinator.togglePlay(entry);
      expect(engine.resumeCount, 0);
      expect(engine.playedPaths, hasLength(4));
    },
  );

  test('pause and resume keep in-flight background alignment valid', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_pause_aln_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-pause-align');
    await db.craftEntryDao.insertRow(entry.toRow());
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);
    final alignStarted = Completer<void>();
    final alignGate = Completer<List<Map<String, Object>>?>();

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) {
            if (!alignStarted.isCompleted) alignStarted.complete();
            return alignGate.future;
          },
    );
    addTearDown(coordinator.dispose);

    await coordinator.playEntryAudioAndAlign(entry);
    await alignStarted.future;
    await coordinator.pausePlayback();
    expect(coordinator.pausedEntryId, entry.id);

    await coordinator.togglePlay(entry);
    expect(coordinator.pausedEntryId, isNull);
    expect(env.state.playingEntryId, entry.id);
    expect(engine.resumeCount, 1);

    alignGate.complete([
      {'word': 'The', 'startMs': 0, 'endMs': 200},
    ]);
    await pumpEventQueue();

    final row = await db.craftEntryDao.getById(entry.id);
    expect(row!.alignmentJson, contains('"word":"The"'));
  });

  test('playing Formal first does not backfill Natural alignmentJson, while subsequent Natural play does', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_formal_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-formal-first').copyWith(
      activeVariant: CraftVariant.formal,
      audioVariants: const {
        'formal:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
          audioUrl: 'https://enjoy.test/audio/formal.mp3',
          durationMs: 1100,
        ),
        'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
          audioUrl: 'https://enjoy.test/audio/natural.mp3',
          durationMs: 1000,
        ),
      },
    );
    await db.craftEntryDao.insertRow(entry.toRow());
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);
    var alignCalls = 0;

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async {
            alignCalls++;
            return const [
              {'word': 'The', 'startMs': 0, 'endMs': 200},
            ];
          },
    );
    addTearDown(coordinator.dispose);

    await coordinator.playEntryAudioAndAlign(
      entry,
      variant: CraftVariant.formal,
    );
    await pumpEventQueue();

    expect(alignCalls, 0);
    final afterFormal = await db.craftEntryDao.getById(entry.id);
    expect(afterFormal!.alignmentJson, isNull);

    await coordinator.playEntryAudioAndAlign(
      entry,
      variant: CraftVariant.natural,
    );
    await pumpEventQueue();

    expect(alignCalls, 1);
    final afterNatural = await db.craftEntryDao.getById(entry.id);
    expect(afterNatural!.alignmentJson, contains('"word":"The"'));
  });

  test('pause and resume failures clear paused state cleanly', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_pr_err_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-pr-err');
    final env = FakeCraftSessionEnv(db);
    final engine = _GatedPlayEngine();
    addTearDown(engine.dispose);

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    await coordinator.togglePlay(entry);
    engine.throwOnNextPause = true;
    await coordinator.pausePlayback();
    expect(engine.stopCount, 1);
    expect(env.state.playingEntryId, isNull);
    expect(coordinator.pausedEntryId, isNull);
    expect(env.state.failure, isA<CraftTtsFailure>());

    await coordinator.togglePlay(entry);
    expect(env.state.failure, isNull);
    engine.throwOnNextPause = true;
    engine.throwOnNextStop = true;
    await coordinator.pausePlayback();
    expect(engine.stopCount, 2);
    expect(env.state.playingEntryId, isNull);
    expect(coordinator.pausedEntryId, isNull);
    expect(env.state.failure, isA<CraftTtsFailure>());

    await coordinator.togglePlay(entry);
    expect(engine.playedPaths, hasLength(3));
    await coordinator.togglePlay(entry);
    engine.throwOnNextResume = true;
    await coordinator.togglePlay(entry);
    expect(env.state.playingEntryId, isNull);
    expect(coordinator.pausedEntryId, isNull);
    expect(env.state.failure, isA<CraftTtsFailure>());
  });

  test('FakeCraftCardAudioEngine.seek records and updates position and CraftPreviewController.seek is safe without player', () async {
    final fakeEngine = FakeCraftCardAudioEngine();
    addTearDown(fakeEngine.dispose);
    expect(fakeEngine.position, Duration.zero);
    await fakeEngine.seek(const Duration(milliseconds: 1450));
    expect(fakeEngine.position, const Duration(milliseconds: 1450));
    expect(fakeEngine.seekPositions, [const Duration(milliseconds: 1450)]);
    await fakeEngine.stop();
    expect(fakeEngine.position, Duration.zero);

    final preview = CraftPreviewController();
    await preview.seek(const Duration(milliseconds: 500));
    await preview.dispose();
    await preview.seek(const Duration(milliseconds: 800));
  });

  test('stopPlayback during beforePlay aborts pending resume without resuming engine', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_rsm_abort_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-rsm-abort');
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);
    final beforePlayStarted = Completer<void>();
    final beforePlayGate = Completer<void>();
    var gateNextBeforePlay = false;

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
      beforePlay: () async {
        if (!gateNextBeforePlay) return true;
        if (!beforePlayStarted.isCompleted) beforePlayStarted.complete();
        await beforePlayGate.future;
        return true;
      },
    );
    addTearDown(coordinator.dispose);

    await coordinator.togglePlay(entry);
    await coordinator.togglePlay(entry);
    expect(coordinator.pausedEntryId, entry.id);

    gateNextBeforePlay = true;
    final resumeFuture = coordinator.togglePlay(entry);
    await beforePlayStarted.future;
    await coordinator.stopPlayback();
    beforePlayGate.complete();
    await resumeFuture;

    expect(engine.resumeCount, 0);
    expect(env.state.playingEntryId, isNull);
    expect(coordinator.pausedEntryId, isNull);
  });

  test(
    'stopPlayback clears state and local playing flag when engine.stop throws',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_stop_err_');
      addTearDown(() => deleteTempDir(root));

      final entry = _entryWithAudio('entry-stop-err');
      final env = FakeCraftSessionEnv(db);
      final engine = _GatedPlayEngine();
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entry);
      expect(env.state.playingEntryId, entry.id);
      expect(engine.playedPaths, hasLength(1));

      engine.throwOnNextStop = true;
      await expectLater(coordinator.stopPlayback(), throwsStateError);
      expect(env.state.playingEntryId, isNull);

      await coordinator.togglePlay(entry);
      expect(engine.playedPaths, hasLength(2));
      expect(env.state.playingEntryId, entry.id);
    },
  );

  test(
    'ensureEntryAudioFile caches MP3 without disturbing active playback',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_ensure_');
      addTearDown(() => deleteTempDir(root));

      final entry = _entryWithAudio('entry-ensure');
      final env = FakeCraftSessionEnv(db);
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 9], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entry);
      expect(env.state.playingEntryId, entry.id);

      final result = await coordinator.ensureEntryAudioFile(entry);
      expect(result, isNotNull);
      final (resolvedEntry, file) = result!;
      expect(resolvedEntry.id, entry.id);
      expect(await file.exists(), isTrue);
      expect(await file.readAsBytes(), [73, 68, 51, 9]);
      expect(env.state.playingEntryId, entry.id);
      expect(engine.stopCount, 0);
    },
  );

  test('playFromOffset seeks in place when playing, seeks+resumes when paused, and loads+seeks otherwise', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_offset_');
    addTearDown(() => deleteTempDir(root));

    final entryA = _entryWithAudio('entry-off-a');
    final entryB = _entryWithAudio('entry-off-b').copyWith(
      audioVariants: const {
        'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
          audioUrl: 'https://enjoy.test/audio/off-b.mp3',
          durationMs: 2000,
        ),
      },
    );
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    await coordinator.playFromOffset(
      entryA,
      const Duration(milliseconds: 1200),
    );
    expect(engine.playedPaths, hasLength(1));
    expect(engine.seekPositions, [const Duration(milliseconds: 1200)]);
    expect(env.state.playingEntryId, entryA.id);

    await coordinator.playFromOffset(entryA, const Duration(milliseconds: 450));
    expect(engine.playedPaths, hasLength(1));
    expect(engine.seekPositions.last, const Duration(milliseconds: 450));

    await coordinator.pausePlayback();
    expect(coordinator.pausedEntryId, entryA.id);
    await coordinator.playFromOffset(entryA, const Duration(milliseconds: 800));
    expect(engine.playedPaths, hasLength(1));
    expect(engine.resumeCount, 1);
    expect(engine.seekPositions.last, const Duration(milliseconds: 800));
    expect(env.state.playingEntryId, entryA.id);

    await coordinator.playFromOffset(entryB, const Duration(milliseconds: -50));
    expect(engine.playedPaths, hasLength(2));
    expect(env.state.playingEntryId, entryB.id);
  });

  test('playFromOffset while paused at 0.85 seeks and resumes at 0.85 without re-synthesizing', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_off_85_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-off-85').copyWith(
      audioVariants: const {
        'natural:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
          audioUrl: 'https://enjoy.test/audio/off-85.mp3',
          durationMs: 2400,
        ),
      },
    );
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine();
    addTearDown(engine.dispose);

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1], 200),
        ),
        resolveCacheDir: () async => root,
      ),
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    await coordinator.togglePlay(entry, speed: 0.85);
    await coordinator.pausePlayback();
    expect(coordinator.pausedEntryId, entry.id);
    expect(env.state.playingSpeed, 0.85);

    await coordinator.playFromOffset(
      entry,
      const Duration(milliseconds: 900),
      speed: 0.85,
    );
    expect(engine.playedPaths, hasLength(1));
    expect(engine.seekPositions, [const Duration(milliseconds: 900)]);
    expect(engine.resumeCount, 1);
    expect(env.state.playingEntryId, entry.id);
    expect(env.state.playingSpeed, 0.85);
  });

  test(
    'stale onComplete from previous track does not clear newly started track',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_stale_cmp_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-stale-a');
      final entryB = _entryWithAudio('entry-stale-b').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/stale-b.mp3',
            durationMs: 1000,
          ),
        },
      );
      final env = FakeCraftSessionEnv(db);
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);
      final dlBStarted = Completer<void>();
      final dlBGate = Completer<http.Response>();

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient((request) async {
            if (request.url.path.endsWith('stale-b.mp3')) {
              if (!dlBStarted.isCompleted) dlBStarted.complete();
              return dlBGate.future;
            }
            return http.Response.bytes([73, 68, 51, 1], 200);
          }),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.playEntryAudioAndAlign(entryA);
      expect(env.state.playingEntryId, entryA.id);

      final playB = coordinator.playEntryAudioAndAlign(entryB);
      await dlBStarted.future;
      expect(env.state.loadingAudioEntryId, entryB.id);

      engine.emitComplete();
      await pumpEventQueue();
      expect(env.state.playingEntryId, entryA.id);
      expect(env.state.loadingAudioEntryId, entryB.id);

      dlBGate.complete(http.Response.bytes([73, 68, 51, 2], 200));
      await playB;
      expect(env.state.playingEntryId, entryB.id);

      engine.emitComplete();
      await pumpEventQueue();
      expect(env.state.playingEntryId, isNull);
    },
  );

  test('denied focus on playFile and resume clears playback state and releases oversized leases', () async {
    final db = AppDatabase(executor: NativeDatabase.memory());
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('craft_pb_deny_');
    addTearDown(() => deleteTempDir(root));

    final entry = _entryWithAudio('entry-deny-focus');
    final env = FakeCraftSessionEnv(db);
    final engine = FakeCraftCardAudioEngine()..allowPlay = false;
    addTearDown(engine.dispose);
    final cache = CraftAudioCache(
      httpClient: MockClient(
        (_) async => http.Response.bytes(List<int>.filled(64, 7), 200),
      ),
      resolveCacheDir: () async => root,
      maxBytes: 16,
    );

    final coordinator = CraftEntryPlaybackCoordinator(
      env: env,
      readEntriesApi: () => _GatedEntriesApi(Completer()),
      readAudioCache: () => cache,
      readEngineFactory: () =>
          () => engine,
      readAlignEntry: () =>
          ({required audioFile, required text, required language}) async =>
              null,
    );
    addTearDown(coordinator.dispose);

    await coordinator.playEntryAudioAndAlign(entry);
    await pumpEventQueue();
    expect(env.state.playingEntryId, isNull);
    expect(env.state.loadingAudioEntryId, isNull);
    expect(env.state.failure, isNull);
    expect(cache.activeOversizedFileCount, 0);

    engine.allowPlay = true;
    await coordinator.playEntryAudioAndAlign(entry);
    expect(env.state.playingEntryId, entry.id);
    expect(cache.activeOversizedFileCount, 1);

    await coordinator.pausePlayback();
    expect(coordinator.pausedEntryId, entry.id);
    expect(cache.activeOversizedFileCount, 1);

    engine.allowResume = false;
    await coordinator.togglePlay(entry);
    await pumpEventQueue();
    expect(env.state.playingEntryId, isNull);
    expect(coordinator.pausedEntryId, isNull);
    expect(env.state.failure, isNull);
    expect(cache.activeOversizedFileCount, 0);
  });

  test(
    'switchVariant preserves active 0.85x speed instead of resetting to 1.0x',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_var_spd_');
      addTearDown(() => deleteTempDir(root));

      final entry = _entryWithAudio('entry-var-spd').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/natural-85.mp3',
            durationMs: 1200,
          ),
          'concise:en-US-AvaMultilingualNeural:85': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/concise-85.mp3',
            durationMs: 850,
          ),
        },
      );
      await db.craftEntryDao.insertRow(entry.toRow());
      final env = FakeCraftSessionEnv(db);
      final engine = FakeCraftCardAudioEngine();
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entry, speed: 0.85);
      expect(env.state.playingSpeed, 0.85);

      await coordinator.switchVariant(entry, CraftVariant.concise);
      expect(env.state.playingSpeed, 0.85);
      expect(engine.playedPaths, hasLength(2));
    },
  );

  test(
    'delayed seek from superseded card A does not stop newer card B',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_race_seek_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-race-a');
      final entryB = _entryWithAudio('entry-race-b').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/race-b.mp3',
            durationMs: 1200,
          ),
        },
      );
      final env = FakeCraftSessionEnv(db);
      final seekAStarted = Completer<void>();
      final seekAGate = Completer<void>();
      final engine = _GatedPlaybackEngine(
        onSeek: (_) {
          if (!seekAStarted.isCompleted) {
            seekAStarted.complete();
            return seekAGate.future;
          }
          return Future<void>.value();
        },
      );
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      final playAFuture = coordinator.playFromOffset(
        entryA,
        const Duration(milliseconds: 500),
      );
      await seekAStarted.future;

      await coordinator.togglePlay(entryB);
      expect(env.state.playingEntryId, entryB.id);
      expect(engine.isPlaying, isTrue);

      seekAGate.complete();
      await playAFuture;

      expect(engine.stopCount, 0);
      expect(engine.isPlaying, isTrue);
      expect(env.state.playingEntryId, entryB.id);
    },
  );

  test(
    'delayed playFile from superseded card A does not stop newer card B',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_race_play_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-race-play-a');
      final entryB = _entryWithAudio('entry-race-play-b').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/race-play-b.mp3',
            durationMs: 1200,
          ),
        },
      );
      final env = FakeCraftSessionEnv(db);
      final playAStarted = Completer<void>();
      final playAGate = Completer<void>();
      final engine = _GatedPlaybackEngine(
        onPlayFile: (_) {
          if (!playAStarted.isCompleted) {
            playAStarted.complete();
            return playAGate.future;
          }
          return Future<void>.value();
        },
      );
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      final playAFuture = coordinator.togglePlay(entryA);
      await playAStarted.future;

      await coordinator.togglePlay(entryB);
      expect(env.state.playingEntryId, entryB.id);
      expect(engine.isPlaying, isTrue);

      playAGate.complete();
      await playAFuture;

      expect(engine.stopCount, 0);
      expect(engine.isPlaying, isTrue);
      expect(env.state.playingEntryId, entryB.id);
    },
  );

  test(
    'delayed resumePlayback seek/resume from card A does not stop newer card B',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_race_res_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-race-res-a');
      final entryB = _entryWithAudio('entry-race-res-b').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/race-res-b.mp3',
            durationMs: 1200,
          ),
        },
      );
      final env = FakeCraftSessionEnv(db);
      final resumeSeekStarted = Completer<void>();
      final resumeSeekGate = Completer<void>();
      final engine = _GatedPlaybackEngine(
        onSeek: (_) {
          if (!resumeSeekStarted.isCompleted) {
            resumeSeekStarted.complete();
            return resumeSeekGate.future;
          }
          return Future<void>.value();
        },
      );
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entryA);
      await coordinator.pausePlayback();
      expect(coordinator.pausedEntryId, entryA.id);

      final resumeAFuture = coordinator.playFromOffset(
        entryA,
        const Duration(milliseconds: 600),
      );
      await resumeSeekStarted.future;

      await coordinator.togglePlay(entryB);
      expect(env.state.playingEntryId, entryB.id);
      expect(engine.isPlaying, isTrue);

      resumeSeekGate.complete();
      await resumeAFuture;

      expect(engine.stopCount, 0);
      expect(engine.isPlaying, isTrue);
      expect(env.state.playingEntryId, entryB.id);
    },
  );

  test(
    'delayed resumePlayback resume() from card A does not stop newer card B',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_race_r2_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-race-res2-a');
      final entryB = _entryWithAudio('entry-race-res2-b').copyWith(
        audioVariants: const {
          'natural:en-US-AvaMultilingualNeural:100': CraftAudioVariantMeta(
            audioUrl: 'https://enjoy.test/audio/race-res2-b.mp3',
            durationMs: 1200,
          ),
        },
      );
      final env = FakeCraftSessionEnv(db);
      final resumeStarted = Completer<void>();
      final resumeGate = Completer<void>();
      final engine = _GatedPlaybackEngine(
        onResume: () {
          if (!resumeStarted.isCompleted) {
            resumeStarted.complete();
            return resumeGate.future;
          }
          return Future<void>.value();
        },
      );
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      await coordinator.togglePlay(entryA);
      await coordinator.pausePlayback();
      expect(coordinator.pausedEntryId, entryA.id);

      final resumeAFuture = coordinator.togglePlay(entryA);
      await resumeStarted.future;

      await coordinator.togglePlay(entryB);
      expect(env.state.playingEntryId, entryB.id);
      expect(engine.isPlaying, isTrue);

      resumeGate.complete();
      await resumeAFuture;

      expect(engine.stopCount, 0);
      expect(engine.isPlaying, isTrue);
      expect(env.state.playingEntryId, entryB.id);
    },
  );

  test(
    'delayed playFile still stops the engine when cancelled by stopPlayback',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('craft_pb_race_stp_');
      addTearDown(() => deleteTempDir(root));

      final entryA = _entryWithAudio('entry-race-stop-a');
      final env = FakeCraftSessionEnv(db);
      final playAStarted = Completer<void>();
      final playAGate = Completer<void>();
      final engine = _GatedPlaybackEngine(
        onPlayFile: (_) {
          if (!playAStarted.isCompleted) {
            playAStarted.complete();
            return playAGate.future;
          }
          return Future<void>.value();
        },
      );
      addTearDown(engine.dispose);

      final coordinator = CraftEntryPlaybackCoordinator(
        env: env,
        readEntriesApi: () => _GatedEntriesApi(Completer()),
        readAudioCache: () => CraftAudioCache(
          httpClient: MockClient(
            (_) async => http.Response.bytes([73, 68, 51, 1], 200),
          ),
          resolveCacheDir: () async => root,
        ),
        readEngineFactory: () =>
            () => engine,
        readAlignEntry: () =>
            ({required audioFile, required text, required language}) async =>
                null,
      );
      addTearDown(coordinator.dispose);

      final playAFuture = coordinator.togglePlay(entryA);
      await playAStarted.future;

      await coordinator.stopPlayback();
      expect(engine.stopCount, 1);

      playAGate.complete();
      await playAFuture;

      expect(engine.stopCount, 2);
      expect(engine.isPlaying, isFalse);
      expect(env.state.playingEntryId, isNull);
    },
  );
}

final class _GatedPlaybackEngine implements CraftCardAudioEngine {
  _GatedPlaybackEngine({this.onPlayFile, this.onSeek, this.onResume});

  final Future<void> Function(String path)? onPlayFile;
  final Future<void> Function(Duration position)? onSeek;
  final Future<void> Function()? onResume;

  final FakeCraftCardAudioEngine _inner = FakeCraftCardAudioEngine();

  int get stopCount => _inner.stopCount;
  bool get isPlaying => _inner.isPlaying;
  List<String> get playedPaths => _inner.playedPaths;
  List<Duration> get seekPositions => _inner.seekPositions;

  @override
  Stream<void> get onComplete => _inner.onComplete;

  @override
  Future<bool> playFile(String path) async {
    if (onPlayFile != null) await onPlayFile!(path);
    return _inner.playFile(path);
  }

  @override
  Future<void> pause() => _inner.pause();

  @override
  Future<bool> resume() async {
    if (onResume != null) await onResume!();
    return _inner.resume();
  }

  @override
  Future<void> seek(Duration position) async {
    if (onSeek != null) await onSeek!(position);
    return _inner.seek(position);
  }

  @override
  Future<void> stop() => _inner.stop();

  @override
  Future<void> dispose() => _inner.dispose();
}
