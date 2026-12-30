import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '_library_repository_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MediaLibraryRepository queries and lifecycle', () {
    late LibraryTestEnv env;

    setUp(() {
      env = LibraryTestEnv.create();
    });

    tearDown(() async {
      await env.dispose();
    });

    group('getById', () {
      test('returns audio media when row is audio', () async {
        final now = DateTime.now();
        const id = 'audio-1';
        await env.db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'aid-1',
            provider: 'user',
            title: 'Song',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 30,
            language: 'en-US',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: 'file:///song.mp3',
            md5: null,
            size: 500,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final media = await MediaRegistry(env.db).getById(id);
        expect(media, isNotNull);
        expect(media!.kind, MediaKind.audio);
        expect(media.title, 'Song');
        expect(media.durationMs, 30_000);
        expect(media.fileSize, 500);
        expect(media.contentHash, 'aid-1');
      });

      test('returns null when neither video nor audio exists', () async {
        final media = await MediaRegistry(env.db).getById('nonexistent-id');
        expect(media, isNull);
      });

      test(
        'maps mediaUrl fallback for sourceUri when localUri is null',
        () async {
          final now = DateTime.now();
          const id = 'remote-vid';
          await env.db.videoDao.insertRow(
            VideoRow(
              id: id,
              vid: 'v1',
              provider: 'youtube',
              title: 'Remote',
              description: null,
              thumbnailUrl: null,
              durationSeconds: 0,
              language: 'und',
              source: 'youtube',
              localUri: null,
              md5: null,
              size: null,
              mediaUrl: 'https://www.youtube.com/watch?v=abc',
              syncStatus: null,
              serverUpdatedAt: null,
              createdAt: now,
              updatedAt: now,
            ),
          );

          final media = await MediaRegistry(env.db).getById(id);
          expect(media!.sourceUri, 'https://www.youtube.com/watch?v=abc');
          expect(media.mediaUrl, 'https://www.youtube.com/watch?v=abc');
          expect(media.fileSize, 0);
        },
      );
    });

    group('touchMediaUpdatedAt', () {
      test('bumps audio row', () async {
        final oldUpdated = DateTime.utc(2024, 1, 1);
        const id = 'audio-touch';
        await env.db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'a-touch',
            provider: 'user',
            title: 'Audio',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: oldUpdated,
            updatedAt: oldUpdated,
          ),
        );

        await env.repo.touchMediaUpdatedAt(id);
        final row = await env.db.audioDao.getById(id);
        expect(row!.updatedAt.isAfter(oldUpdated), isTrue);
      });

      test('does not throw for non-existent id', () async {
        await expectLater(
          env.repo.touchMediaUpdatedAt('does-not-exist'),
          completes,
        );
      });
    });

    group('deleteMedia', () {
      test('removes video row and enqueues sync delete', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final now = DateTime.now();
        const id = 'vid-del';
        await env.db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-del',
            provider: 'user',
            title: 'Delete me',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            source: null,
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await syncRepo.deleteMedia(id);
        expect(await MediaRegistry(env.db).getById(id), isNull);
        expect(
          syncLog,
          contains((SyncEntityType.video, id, SyncAction.delete)),
        );
      });

      test('enqueues audio sync delete', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final now = DateTime.now();
        const id = 'aud-del';
        await env.db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'a-del',
            provider: 'user',
            title: 'Delete audio',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await syncRepo.deleteMedia(id);
        expect(await MediaRegistry(env.db).getById(id), isNull);
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.delete)),
        );
      });

      test('no-op for non-existent id', () async {
        await expectLater(env.repo.deleteMedia('ghost-id'), completes);
      });

      test(
        'removes orphaned transcripts, transcript_fetch_states, and echo_sessions atomically',
        () async {
          final now = DateTime.now();
          const id = 'vid-clean';
          await env.db.videoDao.insertRow(
            VideoRow(
              id: id,
              vid: 'v-clean',
              provider: 'user',
              title: 'Clean me',
              description: null,
              thumbnailUrl: null,
              durationSeconds: 0,
              language: 'en-US',
              source: null,
              localUri: null,
              md5: null,
              size: null,
              mediaUrl: null,
              syncStatus: null,
              serverUpdatedAt: null,
              createdAt: now,
              updatedAt: now,
            ),
          );
          await env.db.transcriptDao.upsert(
            buildTranscriptRow(
              id: 't-clean',
              targetType: 'Video',
              targetId: id,
              language: 'en-US',
              source: 'ai',
              timelineJson: '[]',
              createdAt: now,
            ),
          );
          await env.db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: id,
            lastFetchedAt: now,
            lastStatus: 'success',
          );
          await env.db.echoSessionDao.getOrCreateLatestForTarget('Video', id);

          await env.repo.deleteMedia(id);

          expect(await env.db.videoDao.getById(id), isNull);
          expect(
            await env.db.transcriptDao.listForTarget('Video', id),
            isEmpty,
          );
          expect(
            await env.db.transcriptFetchStateDao.getForTarget('Video', id),
            isNull,
          );
          expect(
            await env.db.echoSessionDao.getLatestForTarget('Video', id),
            isNull,
          );
        },
      );
    });

    group('watchAll', () {
      test('merges video and audio sorted by createdAt descending', () async {
        final older = DateTime.utc(2024, 1, 1);
        final newer = DateTime.utc(2024, 6, 15);

        await env.db.videoDao.insertRow(
          VideoRow(
            id: 'v-old',
            vid: 'v1',
            provider: 'user',
            title: 'Old Video',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            source: null,
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: older,
            updatedAt: older,
          ),
        );
        await env.db.audioDao.insertRow(
          AudioRow(
            id: 'a-new',
            aid: 'a1',
            provider: 'user',
            title: 'New Audio',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: newer,
            updatedAt: newer,
          ),
        );

        final emissions = <List<Media>>[];
        final sub = MediaRegistry(env.db).watchAll().listen(emissions.add);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(emissions, isNotEmpty);
        final merged = emissions.last;
        expect(merged, hasLength(2));
        expect(merged.first.title, 'New Audio');
        expect(merged.last.title, 'Old Video');

        await sub.cancel();
      });
    });
  });
}
