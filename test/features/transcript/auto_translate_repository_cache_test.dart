import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/transcript_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _GetByIdSpyTranscriptDao extends TranscriptDao {
  _GetByIdSpyTranscriptDao(super.db);

  final List<String> getByIdCalls = <String>[];

  @override
  Future<TranscriptRow?> getById(String id) {
    getByIdCalls.add(id);
    return super.getById(id);
  }
}

class _GetByIdSpyDatabase extends AppDatabase {
  _GetByIdSpyDatabase() : super(executor: NativeDatabase.memory());

  late final _GetByIdSpyTranscriptDao _spyDao = _GetByIdSpyTranscriptDao(this);

  List<String> get getByIdCalls => _spyDao.getByIdCalls;

  @override
  TranscriptDao get transcriptDao => _spyDao;
}

Future<String> _seedVideoAndPrimary(
  AppDatabase db, {
  required String mediaId,
  required List<TranscriptLine> lines,
}) async {
  final now = DateTime.now();
  await db.videoDao.insertRow(
    VideoRow(
      id: mediaId,
      vid: 'vid12345678',
      provider: 'user',
      title: 'Test',
      description: null,
      thumbnailUrl: null,
      durationSeconds: 60,
      language: 'en',
      source: 'local',
      localUri: '/tmp/test.mp4',
      md5: null,
      size: null,
      mediaUrl: null,
      syncStatus: null,
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
  final primaryId = enjoyTranscriptId(
    targetType: 'Video',
    targetId: mediaId,
    language: 'en',
    source: 'user',
  );
  await db.transcriptDao.upsert(
    TranscriptRow(
      id: primaryId,
      targetType: 'Video',
      targetId: mediaId,
      language: 'en',
      source: 'user',
      timelineJson: jsonEncode(lines.map((e) => e.toJson()).toList()),
      referenceId: null,
      label: 'English',
      trackIndex: null,
      syncStatus: 'local',
      serverUpdatedAt: null,
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.echoSessionDao.updatePrimaryTranscriptForTarget(
    'Video',
    mediaId,
    primaryId,
  );
  return primaryId;
}

void main() {
  test(
    'auto-translate flush caches post-nudge updatedAt so contentById hits',
    () async {
      final db = _GetByIdSpyDatabase();
      addTearDown(db.close);
      final repo = TranscriptRepository(db);
      const mediaId = 'media-cache-hit';
      const lines = [
        TranscriptLine(text: 'Hello', startMs: 0, durationMs: 1000),
      ];
      final primaryId = await _seedVideoAndPrimary(
        db,
        mediaId: mediaId,
        lines: lines,
      );
      final aiId = (await repo.ensureAutoTranslateTrack(
        mediaId: mediaId,
        primaryTranscriptId: primaryId,
        targetLanguage: 'zh-CN',
        primaryLines: lines,
      ))!;

      await repo.updateAutoTranslateLineText(
        aiTranscriptId: aiId,
        lineIndex: 0,
        text: '你好',
        sourceKey: autoTranslateSourceKey(
          primaryText: 'Hello',
          sourceLanguage: 'en',
          targetLanguage: 'zh-CN',
        ),
      );
      await repo.flushAutoTranslateWrites();
      db.getByIdCalls.clear();

      final content = await repo.contentById(aiId);
      expect(content, isNotNull);
      expect(content!.lines.single.text, '你好');
      expect(db.getByIdCalls, isEmpty);
    },
  );

  test(
    'cloud fetch upsertAll invalidates cached lines for updated rows',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final t0 = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      await db.audioDao.insertRow(
        AudioRow(
          id: 'a-cache',
          aid: 'aid-cache',
          provider: 'user',
          title: 'Audio',
          description: null,
          thumbnailUrl: null,
          durationSeconds: 60,
          language: 'en',
          translationKey: null,
          sourceText: null,
          voice: null,
          source: null,
          localUri: 'file:///tmp/a-cache.mp3',
          md5: null,
          size: 100,
          mediaUrl: null,
          syncStatus: null,
          serverUpdatedAt: null,
          createdAt: t0,
          updatedAt: t0,
        ),
      );
      final api = TranscriptApi(
        ApiClient(
          httpClient: MockClient((_) async {
            return http.Response(
              jsonEncode([
                {
                  'id': 'srv-cache-1',
                  'targetType': 'Audio',
                  'targetId': 'a-cache',
                  'language': 'en',
                  'source': 'official',
                  'timeline': [
                    {'text': 'bbb', 'start': 0, 'duration': 100},
                  ],
                  'createdAt': t0.toUtc().toIso8601String(),
                  'updatedAt': t0.toUtc().toIso8601String(),
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
          getBaseUrl: () async => 'https://fake.test',
          getAccessToken: () async => 'token',
        ),
      );
      final repo = TranscriptRepository(db, transcriptApi: api);
      final cachedRow = TranscriptRow(
        id: 'srv-cache-1',
        targetType: 'Audio',
        targetId: 'a-cache',
        language: 'en',
        source: 'official',
        timelineJson: jsonEncode([
          const TranscriptLine(
            text: 'aaa',
            startMs: 0,
            durationMs: 100,
          ).toJson(),
        ]),
        referenceId: null,
        label: 'English',
        trackIndex: null,
        syncStatus: 'synced',
        serverUpdatedAt: t0,
        createdAt: t0,
        updatedAt: t0,
      );
      expect(repo.linesForRow(cachedRow).single.text, 'aaa');

      await repo.fetchCloudTranscripts('a-cache', force: true);

      final sameRevisionDifferentPayload = cachedRow.copyWith(
        timelineJson: jsonEncode([
          const TranscriptLine(
            text: 'ccc',
            startMs: 0,
            durationMs: 100,
          ).toJson(),
        ]),
      );
      expect(repo.linesForRow(sameRevisionDifferentPayload).single.text, 'ccc');
    },
  );
}
