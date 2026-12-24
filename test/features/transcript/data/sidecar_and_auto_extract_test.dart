import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/subtitle/embedded_subtitle_service.dart';
import 'package:enjoy_player/features/transcript/data/sidecar_subtitle_discovery.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/data/transcript_timeline_codec.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/temp_dir_cleanup.dart';

final DateTime _epoch = DateTime.utc(2024);

void main() {
  late AppDatabase db;
  late Directory tempDir;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('sidecar_ass_');
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempDir);
  });

  test(
    'discoverSidecarSubtitleFiles finds srt, vtt, ass, and ssa files',
    () async {
      final videoFile = File('${tempDir.path}/episode.mkv');
      await videoFile.writeAsBytes(const [0, 1, 2]);
      await File('${tempDir.path}/episode.srt').writeAsString('');
      await File('${tempDir.path}/episode.en.vtt').writeAsString('');
      await File('${tempDir.path}/episode.zh.ass').writeAsString('');
      await File('${tempDir.path}/episode.ssa').writeAsString('');
      await File('${tempDir.path}/other.ass').writeAsString('');

      final found = await discoverSidecarSubtitleFiles(
        videoFile.uri.toString(),
      );
      final names = found.map((f) => f.uri.pathSegments.last).toList();
      expect(
        names,
        orderedEquals([
          'episode.en.vtt',
          'episode.srt',
          'episode.ssa',
          'episode.zh.ass',
        ]),
      );
    },
  );

  test(
    'resolveOnOpen auto-splits bilingual ASS sidecar into primary and secondary tracks',
    () async {
      final videoFile = File('${tempDir.path}/lesson.mkv');
      await videoFile.writeAsBytes(const [0, 1, 2]);
      final assFile = File('${tempDir.path}/lesson.ass');
      await assFile.writeAsString('''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,你好世界\\NHello world
Dialogue: 0,0:00:04.00,0:00:06.00,Default,,0,0,0,,请等一下\\NPlease wait a second
''');

      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-1',
          vid: 'local-1',
          provider: 'user',
          title: 'Lesson',
          durationSeconds: 30,
          language: 'en',
          localUri: videoFile.uri.toString(),
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );

      final repo = TranscriptRepository(db);
      final result = await repo.resolveOnOpen(
        'vid-1',
        fetchCloud: false,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );
      expect(result.hasTracks, isTrue);

      final session = await db.echoSessionDao.getLatestForTarget(
        'Video',
        'vid-1',
      );
      expect(session?.transcriptId, isNotNull);
      expect(session?.secondaryTranscriptId, isNotNull);

      final primary = await db.transcriptDao.getById(session!.transcriptId!);
      final secondary = await db.transcriptDao.getById(
        session.secondaryTranscriptId!,
      );
      expect(primary?.language, 'en');
      expect(secondary?.language, 'zh');
      expect(repo.linesForRow(primary!).map((l) => l.text), [
        'Hello world',
        'Please wait a second',
      ]);
      expect(repo.linesForRow(secondary!).map((l) => l.text), ['你好世界', '请等一下']);

      await repo.setActiveTranscript('vid-1', secondary.id);
      await repo.setSecondaryTranscript('vid-1', primary.id);
      await repo.resolveOnOpen(
        'vid-1',
        fetchCloud: false,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );
      final afterReopen = await db.echoSessionDao.getLatestForTarget(
        'Video',
        'vid-1',
      );
      expect(afterReopen?.transcriptId, secondary.id);
      expect(afterReopen?.secondaryTranscriptId, primary.id);
    },
  );

  test('importSubtitle decodes GBK/GB18030 external subtitle bytes', () async {
    final gbkSrt = File('${tempDir.path}/gbk.srt');
    await gbkSrt.writeAsBytes([
      ...'1\n00:00:01,000 --> 00:00:03,000\n'.codeUnits,
      0xC4,
      0xE3,
      0xBA,
      0xC3,
      0x0A,
    ]);

    await db.videoDao.insertRow(
      VideoRow(
        id: 'vid-gbk',
        vid: 'local-gbk',
        provider: 'user',
        title: 'GBK',
        durationSeconds: 10,
        language: 'zh',
        localUri: '${tempDir.path}/gbk.mp4',
        createdAt: _epoch,
        updatedAt: _epoch,
      ),
    );

    final repo = TranscriptRepository(db);
    await repo.importSubtitle(
      mediaId: 'vid-gbk',
      file: XFile(gbkSrt.path, name: 'gbk.srt'),
      language: 'zh',
    );
    final rows = await db.transcriptDao.listForTarget('Video', 'vid-gbk');
    expect(rows, hasLength(1));
    expect(repo.linesForRow(rows.single).single.text, '你好');
  });

  test(
    'monolingual and bilingual sidecars preserve existing active tracks and fallback status',
    () async {
      final monoVideo = File('${tempDir.path}/mono.mkv');
      await monoVideo.writeAsBytes(const [0, 1, 2]);
      await File(
        '${tempDir.path}/mono.fr.srt',
      ).writeAsString('1\n00:00:01,000 --> 00:00:02,000\nBonjour\n');
      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-mono',
          vid: 'local-mono',
          provider: 'user',
          title: 'Mono',
          durationSeconds: 30,
          language: 'en',
          localUri: monoVideo.uri.toString(),
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );
      final monoOfficialId = enjoyTranscriptId(
        targetType: 'Video',
        targetId: 'vid-mono',
        language: 'en',
        source: 'official',
      );
      await db.transcriptDao.upsert(
        buildTranscriptRow(
          id: monoOfficialId,
          targetType: 'Video',
          targetId: 'vid-mono',
          language: 'en',
          source: 'official',
          timelineJson: encodeTimelineJson(const [
            TranscriptLine(text: 'Official line', startMs: 0, durationMs: 1000),
          ]),
          label: 'Official EN',
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );
      final repo = TranscriptRepository(db);
      await repo.setActiveTranscript('vid-mono', monoOfficialId);
      await db.transcriptFetchStateDao.upsertOutcome(
        targetType: 'Video',
        targetId: 'vid-mono',
        lastFetchedAt: _epoch,
        lastStatus: 'fallback',
      );

      await repo.resolveOnOpen('vid-mono', fetchCloud: false);

      final monoRows = await db.transcriptDao.listForTarget(
        'Video',
        'vid-mono',
      );
      expect(
        monoRows.any((r) => r.source == 'user' && r.language == 'fr'),
        isTrue,
      );
      final monoSession = await db.echoSessionDao.getLatestForTarget(
        'Video',
        'vid-mono',
      );
      expect(monoSession?.transcriptId, monoOfficialId);
      final monoFetchState = await db.transcriptFetchStateDao.getForTarget(
        'Video',
        'vid-mono',
      );
      expect(monoFetchState?.lastStatus, 'fallback');

      final biVideo = File('${tempDir.path}/bi.mkv');
      await biVideo.writeAsBytes(const [0, 1, 2]);
      await File('${tempDir.path}/bi.ass').writeAsString('''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,你好世界\\NHello world
Dialogue: 0,0:00:04.00,0:00:06.00,Default,,0,0,0,,请等一下\\NPlease wait a second
''');
      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-bi',
          vid: 'local-bi',
          provider: 'user',
          title: 'Bi',
          durationSeconds: 30,
          language: 'en',
          localUri: biVideo.uri.toString(),
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );
      final biOfficialId = enjoyTranscriptId(
        targetType: 'Video',
        targetId: 'vid-bi',
        language: 'en',
        source: 'official',
      );
      final biSecondaryId = enjoyTranscriptId(
        targetType: 'Video',
        targetId: 'vid-bi',
        language: 'ja',
        source: 'ai',
      );
      await db.transcriptDao.upsert(
        buildTranscriptRow(
          id: biOfficialId,
          targetType: 'Video',
          targetId: 'vid-bi',
          language: 'en',
          source: 'official',
          timelineJson: encodeTimelineJson(const [
            TranscriptLine(text: 'Official EN', startMs: 0, durationMs: 1000),
          ]),
          label: 'Official EN',
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );
      await db.transcriptDao.upsert(
        buildTranscriptRow(
          id: biSecondaryId,
          targetType: 'Video',
          targetId: 'vid-bi',
          language: 'ja',
          source: 'ai',
          timelineJson: encodeTimelineJson(const [
            TranscriptLine(text: 'AI JA', startMs: 0, durationMs: 1000),
          ]),
          label: 'AI JA',
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );
      await repo.setActiveTranscript('vid-bi', biOfficialId);
      await repo.setSecondaryTranscript('vid-bi', biSecondaryId);
      await db.transcriptFetchStateDao.upsertOutcome(
        targetType: 'Video',
        targetId: 'vid-bi',
        lastFetchedAt: _epoch,
        lastStatus: 'fallback',
      );

      await repo.resolveOnOpen(
        'vid-bi',
        fetchCloud: false,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );

      final biRows = await db.transcriptDao.listForTarget('Video', 'vid-bi');
      expect(
        biRows.any((r) => r.source == 'user' && r.language == 'en'),
        isTrue,
      );
      expect(
        biRows.any((r) => r.source == 'user' && r.language == 'zh'),
        isTrue,
      );
      final biSession = await db.echoSessionDao.getLatestForTarget(
        'Video',
        'vid-bi',
      );
      expect(biSession?.transcriptId, biOfficialId);
      expect(biSession?.secondaryTranscriptId, biSecondaryId);
      final biFetchState = await db.transcriptFetchStateDao.getForTarget(
        'Video',
        'vid-bi',
      );
      expect(biFetchState?.lastStatus, 'fallback');
    },
  );

  test(
    'bare local paths work for sidecar discovery and embedded subtitle auto-extract',
    () async {
      final sidecarVideo = File('${tempDir.path}/bare_sidecar.mkv');
      await sidecarVideo.writeAsBytes(const [0, 1, 2]);
      await File(
        '${tempDir.path}/bare_sidecar.en.srt',
      ).writeAsString('1\n00:00:01,000 --> 00:00:02,000\nBare path\n');
      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-bare-sidecar',
          vid: 'local-bare-sidecar',
          provider: 'user',
          title: 'Bare sidecar',
          durationSeconds: 10,
          language: 'en',
          localUri: sidecarVideo.path,
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );

      final probeInputs = <String>[];
      final stubEmbedded = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        loadIdentifyStderr: (exe, input) async {
          probeInputs.add(input);
          return 'Stream #0:1(eng): Subtitle: subrip\n';
        },
        runFfmpegProcess: (exe, args) async => ProcessResult(
          0,
          0,
          '1\n00:00:01,000 --> 00:00:02,000\nEmbedded line\n',
          '',
        ),
      );
      final repo = TranscriptRepository(
        db,
        embeddedSubtitleService: stubEmbedded,
      );

      final sidecarResult = await repo.resolveOnOpen(
        'vid-bare-sidecar',
        fetchCloud: false,
      );
      expect(sidecarResult.hasTracks, isTrue);
      final sidecarRows = await db.transcriptDao.listForTarget(
        'Video',
        'vid-bare-sidecar',
      );
      expect(sidecarRows, hasLength(1));
      expect(repo.linesForRow(sidecarRows.single).single.text, 'Bare path');

      final embeddedVideo = File('${tempDir.path}/bare_embedded.mkv');
      await embeddedVideo.writeAsBytes(const [0, 1, 2]);
      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-bare-embedded',
          vid: 'local-bare-embedded',
          provider: 'user',
          title: 'Bare embedded',
          durationSeconds: 10,
          language: 'en',
          localUri: embeddedVideo.path,
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );

      final autoCount = await repo.autoDetectLocalSubtitlesIfMissing(
        'vid-bare-embedded',
      );
      expect(autoCount, 1);
      expect(probeInputs, [embeddedVideo.path]);
      final embeddedRows = await db.transcriptDao.listForTarget(
        'Video',
        'vid-bare-embedded',
      );
      expect(embeddedRows, hasLength(1));
      expect(
        repo.linesForRow(embeddedRows.single).single.text,
        'Embedded line',
      );
    },
  );

  for (final savedLanguage in ['en', 'zh']) {
    test(
      'sidecar adds missing track without replacing selected $savedLanguage',
      () async {
        final videoFile = File('${tempDir.path}/reread.mkv');
        await videoFile.writeAsBytes(const [0, 1, 2]);
        await File('${tempDir.path}/reread.en.ass').writeAsString('''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,你好世界\\NHello world
Dialogue: 0,0:00:04.00,0:00:06.00,Default,,0,0,0,,请等一下\\NPlease wait a second
''');
        await db.videoDao.insertRow(
          VideoRow(
            id: 'vid-reread',
            vid: 'local-reread',
            provider: 'user',
            title: 'Reread',
            durationSeconds: 30,
            language: 'en',
            localUri: videoFile.path,
            createdAt: _epoch,
            updatedAt: _epoch,
          ),
        );

        var readCount = 0;
        final repo = TranscriptRepository(
          db,
          readSidecarBytes: (path) async {
            readCount++;
            return File(path).readAsBytes();
          },
        );

        Future<void> save(String text) => repo.importSubtitleLines(
          mediaId: 'vid-reread',
          primaryLanguage: savedLanguage,
          primaryLabel: 'Personal',
          primaryLines: [
            TranscriptLine(text: text, startMs: 0, durationMs: 1000),
          ],
        );
        await save('我的字幕');
        final saved = (await db.transcriptDao.listForTarget(
          'Video',
          'vid-reread',
        )).single;
        expect(
          await db.transcriptDao.insertIfAbsent(
            saved.copyWith(label: 'Collision'),
          ),
          isFalse,
        );
        expect(await db.transcriptDao.getById(saved.id), saved);
        await repo.resolveOnOpen(
          'vid-reread',
          fetchCloud: false,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        );
        expect(readCount, 1);

        readCount = 0;
        await repo.resolveOnOpen(
          'vid-reread',
          fetchCloud: false,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        );
        expect(readCount, 0);
        final rows = await db.transcriptDao.listForTarget(
          'Video',
          'vid-reread',
        );
        expect(rows.map((row) => row.language), unorderedEquals(['en', 'zh']));
        expect(await db.transcriptDao.getById(saved.id), saved);
        final session = await db.echoSessionDao.getLatestForTarget(
          'Video',
          'vid-reread',
        );
        expect(session?.transcriptId, saved.id);
        expect(session?.secondaryTranscriptId, isNot(saved.id));
        if (savedLanguage == 'en') {
          expect(
            session?.secondaryTranscriptId,
            rows.singleWhere((r) => r.language == 'zh').id,
          );
        }
        await save('新版');
        expect(
          repo
              .linesForRow((await db.transcriptDao.getById(saved.id))!)
              .single
              .text,
          '新版',
        );
      },
    );
  }
  test(
    'reopening media with a language-less bilingual sidecar does not re-read it',
    () async {
      final videoFile = File('${tempDir.path}/reread.mkv');
      await videoFile.writeAsBytes(const [0, 1, 2]);
      await File('${tempDir.path}/reread.ass').writeAsString('''
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,你好世界\\NHello world
Dialogue: 0,0:00:04.00,0:00:06.00,Default,,0,0,0,,请等一下\\NPlease wait a second
''');
      await db.videoDao.insertRow(
        VideoRow(
          id: 'vid-reread',
          vid: 'local-reread',
          provider: 'user',
          title: 'Reread',
          durationSeconds: 30,
          language: 'en',
          localUri: videoFile.path,
          createdAt: _epoch,
          updatedAt: _epoch,
        ),
      );

      var readCount = 0;
      final repo = TranscriptRepository(
        db,
        readSidecarBytes: (path) async {
          readCount++;
          return File(path).readAsBytes();
        },
      );

      await repo.resolveOnOpen(
        'vid-reread',
        fetchCloud: false,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );
      expect(readCount, 1);

      readCount = 0;
      await repo.resolveOnOpen(
        'vid-reread',
        fetchCloud: false,
        learningLanguage: 'en',
        nativeLanguage: 'zh',
      );
      expect(readCount, 0);
    },
  );
}
