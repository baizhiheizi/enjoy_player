import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/dexie_target_type_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/features/transcript/application/active_transcript_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const int _kWarmupPasses = 20;
const int _kSamples = 15;
const int _kRounds = 3;

AppDatabase _memoryDb() => AppDatabase(executor: NativeDatabase.memory());

Future<void> _seedAudioMedia(AppDatabase db, String mediaId) async {
  final now = DateTime.now();
  await db.audioDao.insertRow(
    AudioRow(
      id: mediaId,
      aid: 'f',
      provider: 'user',
      title: 't',
      description: null,
      thumbnailUrl: null,
      durationSeconds: 0,
      language: 'und',
      translationKey: null,
      sourceText: null,
      voice: null,
      source: null,
      localUri: 'file:///a.mp3',
      md5: null,
      size: 1,
      mediaUrl: null,
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

Future<void> _seedTranscript(AppDatabase db, String id, String mediaId) async {
  final now = DateTime.now();
  await db.transcriptDao.upsert(
    TranscriptRow(
      id: id,
      targetType: 'Audio',
      targetId: mediaId,
      language: 'en',
      source: 'user',
      timelineJson: '{"v":1,"lines":[]}',
      referenceId: null,
      label: 'en',
      trackIndex: null,
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

Future<void> _seedEchoSession(
  AppDatabase db,
  String mediaId, {
  required String? primaryId,
  required String? secondaryId,
}) async {
  final now = DateTime.now();
  await db.echoSessionDao.upsert(
    EchoSessionRow(
      id: 'echo-1',
      targetType: 'Audio',
      targetId: mediaId,
      language: 'und',
      currentTimeMs: 0,
      playbackRate: 1,
      volume: 1,
      echoStartMs: null,
      echoEndMs: null,
      transcriptId: primaryId,
      secondaryTranscriptId: secondaryId,
      recordingsCount: 0,
      recordingsDurationMs: 0,
      lastRecordingAt: null,
      currentSegmentIndex: -1,
      echoActive: false,
      echoStartLine: -1,
      echoEndLine: -1,
      blurActive: false,
      startedAt: now,
      lastActiveAt: now,
      completedAt: null,
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

Future<AppDatabase> _seedOpen() async {
  final db = _memoryDb();
  await _seedAudioMedia(db, 'media-1');
  await _seedTranscript(db, 'tr-1', 'media-1');
  await _seedTranscript(db, 'tr-2', 'media-1');
  await _seedEchoSession(db, 'media-1', primaryId: 'tr-1', secondaryId: 'tr-2');
  return db;
}

void main() {
  test('the three per-open providers resolve the target type once', () async {
    final db = await _seedOpen();
    addTearDown(db.close);

    var resolutions = 0;
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dexieTargetTypeForMediaProvider.overrideWith((ref, mediaId) async {
          resolutions++;
          return dexieTargetTypeForId(db, mediaId);
        }),
      ],
    );
    addTearDown(container.dispose);

    container.listen(activeTranscriptIdProvider('media-1'), (_, _) {});
    container.listen(secondaryTranscriptIdProvider('media-1'), (_, _) {});
    container.listen(transcriptHasLinesForMediaProvider('media-1'), (_, _) {});

    expect(
      await container.read(activeTranscriptIdProvider('media-1').future),
      'tr-1',
    );
    expect(
      await container.read(secondaryTranscriptIdProvider('media-1').future),
      'tr-2',
    );
    expect(
      await container.read(
        transcriptHasLinesForMediaProvider('media-1').future,
      ),
      isTrue,
    );
    expect(resolutions, 1);
  });

  test('media absent from both tables resolves null and no lines', () async {
    final db = _memoryDb();
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    container.listen(activeTranscriptIdProvider('gone'), (_, _) {});
    container.listen(secondaryTranscriptIdProvider('gone'), (_, _) {});
    container.listen(transcriptHasLinesForMediaProvider('gone'), (_, _) {});

    expect(
      await container.read(activeTranscriptIdProvider('gone').future),
      isNull,
    );
    expect(
      await container.read(secondaryTranscriptIdProvider('gone').future),
      isNull,
    );
    expect(
      await container.read(transcriptHasLinesForMediaProvider('gone').future),
      isFalse,
    );
  });

  test(
    'a live echo-session update re-notifies only the changed projection',
    () async {
      final db = await _seedOpen();
      addTearDown(db.close);
      await _seedTranscript(db, 'tr-3', 'media-1');

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      var primaryEmissions = 0;
      var secondaryEmissions = 0;
      container.listen(activeTranscriptIdProvider('media-1'), (_, _) {
        primaryEmissions++;
      });
      container.listen(secondaryTranscriptIdProvider('media-1'), (_, _) {
        secondaryEmissions++;
      });
      expect(
        await container.read(activeTranscriptIdProvider('media-1').future),
        'tr-1',
      );
      expect(
        await container.read(secondaryTranscriptIdProvider('media-1').future),
        'tr-2',
      );
      final primaryAfterSame = primaryEmissions;
      final secondaryAfterSame = secondaryEmissions;

      await _seedEchoSession(
        db,
        'media-1',
        primaryId: 'tr-1',
        secondaryId: 'tr-2',
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(primaryEmissions, primaryAfterSame);
      expect(secondaryEmissions, secondaryAfterSame);

      await _seedEchoSession(
        db,
        'media-1',
        primaryId: 'tr-3',
        secondaryId: 'tr-2',
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(
        await container.read(activeTranscriptIdProvider('media-1').future),
        'tr-3',
      );
      expect(
        await container.read(secondaryTranscriptIdProvider('media-1').future),
        'tr-2',
      );
      expect(primaryEmissions, greaterThan(primaryAfterSame));
      expect(secondaryEmissions, secondaryAfterSame);
    },
  );

  test('has-lines flips live when the first transcript row lands', () async {
    final db = _memoryDb();
    addTearDown(db.close);
    await _seedAudioMedia(db, 'media-1');
    await _seedEchoSession(db, 'media-1', primaryId: 'tr-1', secondaryId: null);

    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    container.listen(transcriptHasLinesForMediaProvider('media-1'), (_, _) {});
    expect(
      await container.read(
        transcriptHasLinesForMediaProvider('media-1').future,
      ),
      isFalse,
    );

    await _seedTranscript(db, 'tr-1', 'media-1');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      await container.read(
        transcriptHasLinesForMediaProvider('media-1').future,
      ),
      isTrue,
    );
  });

  test(
    'per-open probe A/B (local only)',
    () async {
      final db = await _seedOpen();
      addTearDown(db.close);
      final mode =
          Platform.environment['MEDIA_OPEN_PROBE_BENCH_MODE'] ?? 'shared';
      final pass = mode == 'legacy'
          ? () => _benchLegacyPass(db)
          : () => _benchSharedPass(db);

      final medians = <double>[];
      for (var round = 0; round < _kRounds; round++) {
        for (var i = 0; i < _kWarmupPasses; i++) {
          await pass();
        }
        final samples = <double>[];
        for (var i = 0; i < _kSamples; i++) {
          final sw = Stopwatch()..start();
          await pass();
          sw.stop();
          samples.add(sw.elapsedMicroseconds / 1000);
        }
        samples.sort();
        medians.add(samples[samples.length ~/ 2]);
      }

      // ignore: avoid_print
      print(
        'media-open probe bench ($mode): '
        '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/open '
        'sink=$_benchSink',
      );
      expect(medians, isNotEmpty);
    },
    tags: 'perf',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
  );
}

int _benchSink = 0;

Future<void> _benchSharedPass(AppDatabase db) async {
  final container = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  final subs = <ProviderSubscription>[
    container.listen(activeTranscriptIdProvider('media-1'), (_, _) {}),
    container.listen(secondaryTranscriptIdProvider('media-1'), (_, _) {}),
    container.listen(transcriptHasLinesForMediaProvider('media-1'), (_, _) {}),
  ];
  final primary = await container.read(
    activeTranscriptIdProvider('media-1').future,
  );
  final secondary = await container.read(
    secondaryTranscriptIdProvider('media-1').future,
  );
  final hasLines = await container.read(
    transcriptHasLinesForMediaProvider('media-1').future,
  );
  _benchSink += (primary?.length ?? 0) + (secondary?.length ?? 0);
  _benchSink += hasLines ? 1 : 0;
  for (final sub in subs) {
    sub.close();
  }
  container.dispose();
}

Future<void> _benchLegacyPass(AppDatabase db) async {
  final legacyActive = StreamProvider.autoDispose.family<String?, String>((
    ref,
    mediaId,
  ) {
    final target = ref.watch(appDatabaseProvider);
    return Stream.fromFuture(dexieTargetTypeForId(target, mediaId))
        .asyncExpand((tt) {
          if (tt == null) return Stream<String?>.value(null);
          return target.echoSessionDao
              .watchActiveTranscriptIds(tt, mediaId)
              .map((row) => row?.transcriptId)
              .distinct();
        });
  });
  final legacySecondary = StreamProvider.autoDispose.family<String?, String>((
    ref,
    mediaId,
  ) {
    final target = ref.watch(appDatabaseProvider);
    return Stream.fromFuture(dexieTargetTypeForId(target, mediaId))
        .asyncExpand((tt) {
          if (tt == null) return Stream<String?>.value(null);
          return target.echoSessionDao
              .watchActiveTranscriptIds(tt, mediaId)
              .map((row) => row?.secondaryTranscriptId)
              .distinct();
        });
  });
  final legacyHasLines = StreamProvider.autoDispose.family<bool, String>((
    ref,
    mediaId,
  ) {
    final target = ref.watch(appDatabaseProvider);
    return Stream.fromFuture(dexieTargetTypeForId(target, mediaId))
        .asyncExpand((tt) {
          if (tt == null) return Stream.value(false);
          return target.transcriptDao.watchExistsForTarget(tt, mediaId);
        });
  });
  final container = ProviderContainer(
    overrides: [appDatabaseProvider.overrideWithValue(db)],
  );
  final subs = <ProviderSubscription>[
    container.listen(legacyActive('media-1'), (_, _) {}),
    container.listen(legacySecondary('media-1'), (_, _) {}),
    container.listen(legacyHasLines('media-1'), (_, _) {}),
  ];
  final primary = await container.read(legacyActive('media-1').future);
  final secondary = await container.read(legacySecondary('media-1').future);
  final hasLines = await container.read(legacyHasLines('media-1').future);
  _benchSink += (primary?.length ?? 0) + (secondary?.length ?? 0);
  _benchSink += hasLines ? 1 : 0;
  for (final sub in subs) {
    sub.close();
  }
  container.dispose();
}
