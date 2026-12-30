import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/dexie_target_type_provider.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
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

String _timeline(List<String> texts) =>
    '[${[for (var i = 0; i < texts.length; i++) '{"text":"${texts[i]}","start":${i * 100},"duration":100}'].join(',')}]';

Future<void> _seedTranscript(
  AppDatabase db,
  String id,
  String mediaId, {
  required List<String> lines,
}) async {
  final now = DateTime.now();
  await db.transcriptDao.upsert(
    TranscriptRow(
      id: id,
      targetType: 'Audio',
      targetId: mediaId,
      language: 'en',
      source: 'user',
      timelineJson: _timeline(lines),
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
  await _seedTranscript(db, 'tr-1', 'media-1', lines: ['a1', 'a2']);
  await _seedTranscript(db, 'tr-2', 'media-1', lines: ['b1']);
  await _seedEchoSession(db, 'media-1', primaryId: 'tr-1', secondaryId: 'tr-2');
  return db;
}

void main() {
  test(
    'the three per-open watch surfaces resolve the target type once',
    () async {
      final db = await _seedOpen();
      addTearDown(db.close);

      var resolutions = 0;
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(
            TranscriptRepository(db),
          ),
          dexieTargetTypeForMediaProvider.overrideWith((ref, mediaId) async {
            resolutions++;
            return dexieTargetTypeForId(db, mediaId);
          }),
        ],
      );
      addTearDown(container.dispose);

      container.listen(transcriptLinesForMediaProvider('media-1'), (_, _) {});
      container.listen(
        secondaryTranscriptLinesForMediaProvider('media-1'),
        (_, _) {},
      );
      container.listen(allTranscriptsForMediaProvider('media-1'), (_, _) {});

      expect(
        await container.read(transcriptLinesForMediaProvider('media-1').future),
        hasLength(2),
      );
      expect(
        await container.read(
          secondaryTranscriptLinesForMediaProvider('media-1').future,
        ),
        hasLength(1),
      );
      expect(
        await container.read(allTranscriptsForMediaProvider('media-1').future),
        hasLength(2),
      );
      expect(resolutions, 1);
    },
  );

  test(
    'media absent from both tables resolves empty lines and tracks',
    () async {
      final db = _memoryDb();
      addTearDown(db.close);

      var resolutions = 0;
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          transcriptRepositoryProvider.overrideWithValue(
            TranscriptRepository(db),
          ),
          dexieTargetTypeForMediaProvider.overrideWith((ref, mediaId) async {
            resolutions++;
            return dexieTargetTypeForId(db, mediaId);
          }),
        ],
      );
      addTearDown(container.dispose);

      container.listen(transcriptLinesForMediaProvider('gone'), (_, _) {});
      container.listen(
        secondaryTranscriptLinesForMediaProvider('gone'),
        (_, _) {},
      );
      container.listen(allTranscriptsForMediaProvider('gone'), (_, _) {});

      expect(
        await container.read(transcriptLinesForMediaProvider('gone').future),
        isEmpty,
      );
      expect(
        await container.read(
          secondaryTranscriptLinesForMediaProvider('gone').future,
        ),
        isEmpty,
      );
      expect(
        await container.read(allTranscriptsForMediaProvider('gone').future),
        isEmpty,
      );
      expect(resolutions, 1);
    },
  );

  test('a live primary reassignment re-emits only the primary lines', () async {
    final db = await _seedOpen();
    addTearDown(db.close);
    await _seedTranscript(db, 'tr-3', 'media-1', lines: ['c1', 'c2', 'c3']);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        transcriptRepositoryProvider.overrideWithValue(
          TranscriptRepository(db),
        ),
      ],
    );
    addTearDown(container.dispose);

    var primaryEmissions = 0;
    container.listen(transcriptLinesForMediaProvider('media-1'), (_, _) {
      primaryEmissions++;
    });
    container.listen(
      secondaryTranscriptLinesForMediaProvider('media-1'),
      (_, _) {},
    );
    expect(
      await container.read(transcriptLinesForMediaProvider('media-1').future),
      hasLength(2),
    );
    expect(
      await container.read(
        secondaryTranscriptLinesForMediaProvider('media-1').future,
      ),
      hasLength(1),
    );
    final primaryAfterSame = primaryEmissions;

    await _seedEchoSession(
      db,
      'media-1',
      primaryId: 'tr-1',
      secondaryId: 'tr-2',
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      await container.read(transcriptLinesForMediaProvider('media-1').future),
      hasLength(2),
    );
    expect(
      await container.read(
        secondaryTranscriptLinesForMediaProvider('media-1').future,
      ),
      hasLength(1),
    );

    await _seedEchoSession(
      db,
      'media-1',
      primaryId: 'tr-3',
      secondaryId: 'tr-2',
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      await container.read(transcriptLinesForMediaProvider('media-1').future),
      hasLength(3),
    );
    expect(
      await container.read(
        secondaryTranscriptLinesForMediaProvider('media-1').future,
      ),
      hasLength(1),
    );
    expect(primaryEmissions, greaterThan(primaryAfterSame));
  });

  test('the track list re-emits when a transcript row lands', () async {
    final db = await _seedOpen();
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        transcriptRepositoryProvider.overrideWithValue(
          TranscriptRepository(db),
        ),
      ],
    );
    addTearDown(container.dispose);

    var emissions = 0;
    container.listen(allTranscriptsForMediaProvider('media-1'), (_, _) {
      emissions++;
    });
    expect(
      await container.read(allTranscriptsForMediaProvider('media-1').future),
      hasLength(2),
    );
    final afterSame = emissions;

    await _seedTranscript(db, 'tr-3', 'media-1', lines: ['c1']);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      await container.read(allTranscriptsForMediaProvider('media-1').future),
      hasLength(3),
    );
    expect(emissions, greaterThan(afterSame));
  });

  test(
    'per-open probe A/B (local only)',
    () async {
      final db = await _seedOpen();
      addTearDown(db.close);
      final mode =
          Platform.environment['LINE_TRACK_PROBE_BENCH_MODE'] ?? 'shared';
      final repo = TranscriptRepository(db);
      final pass = mode == 'legacy'
          ? () => _benchLegacyPass(repo)
          : () => _benchSharedPass(repo, db);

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
        'line/track probe bench ($mode): '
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

Future<void> _benchSharedPass(TranscriptRepository repo, AppDatabase db) async {
  final targetType = dexieTargetTypeForId(db, 'media-1');
  final results = await Future.wait<List<Object?>>([
    repo.watchPrimaryLines('media-1', targetTypeFuture: targetType).first,
    repo.watchSecondaryLines('media-1', targetTypeFuture: targetType).first,
    repo.watchTracks('media-1', targetTypeFuture: targetType).first,
  ]);
  _benchSink += (results[0] as List).length;
  _benchSink += (results[1] as List).length;
  _benchSink += (results[2] as List).length;
}

Future<void> _benchLegacyPass(TranscriptRepository repo) async {
  final results = await Future.wait<List<Object?>>([
    repo.watchPrimaryLines('media-1').first,
    repo.watchSecondaryLines('media-1').first,
    repo.watchTracks('media-1').first,
  ]);
  _benchSink += (results[0] as List).length;
  _benchSink += (results[1] as List).length;
  _benchSink += (results[2] as List).length;
}
