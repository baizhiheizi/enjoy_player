import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/transcript/data/sidecar_subtitle_discovery.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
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
}
