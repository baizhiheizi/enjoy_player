import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:crypto/crypto.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '_library_repository_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MediaLibraryRepository relocate and oEmbed refresh', () {
    late LibraryTestEnv env;

    setUp(() {
      env = LibraryTestEnv.create();
    });

    tearDown(() async {
      await env.dispose();
    });

    group('relocateLocalFile', () {
      test('relocates audio file when hash matches', () async {
        final bytes = utf8.encode('audio-relocate-body');
        final hash = sha256.convert(bytes).toString();
        final id = enjoyAudioId(aid: hash);
        final src = File(p.join(env.root.path, 'track.mp3'));
        await src.writeAsBytes(bytes);

        final now = DateTime.now();
        await env.db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: hash,
            provider: 'user',
            title: 'Track',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: null,
            md5: hash,
            size: bytes.length,
            mediaUrl: null,
            syncStatus: 'synced',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await env.repo.relocateLocalFile(
          mediaId: id,
          picked: XFile(src.path, name: 'track.mp3'),
        );

        final row = await env.db.audioDao.getById(id);
        expect(row!.localUri, Uri.file(src.path).toString());
        expect(row.size, bytes.length);
      });

      test('throws FileFailure for non-existent media', () async {
        final src = File(p.join(env.root.path, 'any.mp4'));
        await src.writeAsBytes([1, 2, 3]);

        await expectLater(
          env.repo.relocateLocalFile(
            mediaId: 'no-such-media',
            picked: XFile(src.path, name: 'any.mp4'),
          ),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure when md5 is null', () async {
        final now = DateTime.now();
        const id = 'no-hash';
        await env.db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-nohash',
            provider: 'user',
            title: 'No hash',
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

        final src = File(p.join(env.root.path, 'x.mp4'));
        await src.writeAsBytes([1]);

        await expectLater(
          env.repo.relocateLocalFile(
            mediaId: id,
            picked: XFile(src.path, name: 'x.mp4'),
          ),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure when md5 is empty string', () async {
        final now = DateTime.now();
        const id = 'empty-hash';
        await env.db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'a-empty',
            provider: 'user',
            title: 'Empty hash',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: null,
            md5: '',
            size: null,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final src = File(p.join(env.root.path, 'y.mp3'));
        await src.writeAsBytes([2]);

        await expectLater(
          env.repo.relocateLocalFile(
            mediaId: id,
            picked: XFile(src.path, name: 'y.mp3'),
          ),
          throwsA(isA<FileFailure>()),
        );
      });

      test('enqueues sync update after successful relocation', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final bytes = utf8.encode('sync-relocate');
        final hash = sha256.convert(bytes).toString();
        final id = enjoyVideoId(vid: hash);
        final src = File(p.join(env.root.path, 'synced.mp4'));
        await src.writeAsBytes(bytes);

        final now = DateTime.now();
        await env.db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: hash,
            provider: 'user',
            title: 'Synced',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            source: null,
            localUri: null,
            md5: hash,
            size: bytes.length,
            mediaUrl: null,
            syncStatus: 'synced',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await syncRepo.relocateLocalFile(
          mediaId: id,
          picked: XFile(src.path, name: 'synced.mp4'),
        );

        expect(
          syncLog,
          contains((SyncEntityType.video, id, SyncAction.update)),
        );
      });

      test('cleans previous app-managed file on relocation', () async {
        final mediaDir = Directory(p.join(env.root.path, 'media'))
          ..createSync(recursive: true);
        final managed = File(p.join(mediaDir.path, 'old-copy.mp3'));
        final bytes = utf8.encode('relocate-cleanup-body');
        await managed.writeAsBytes(bytes);
        final oldUri = Uri.file(managed.path).toString();

        final hash = sha256.convert(bytes).toString();
        final id = enjoyAudioId(aid: hash);
        final src = File(p.join(env.root.path, 'new-location.mp3'));
        await src.writeAsBytes(bytes);

        final now = DateTime.now();
        await env.db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: hash,
            provider: 'user',
            title: 'Cleanup',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            translationKey: null,
            sourceText: null,
            voice: null,
            source: null,
            localUri: oldUri,
            md5: hash,
            size: bytes.length,
            mediaUrl: null,
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await env.repo.relocateLocalFile(
          mediaId: id,
          picked: XFile(src.path, name: 'new-location.mp3'),
        );

        final row = await env.db.audioDao.getById(id);
        expect(row!.localUri, Uri.file(src.path).toString());
        expect(managed.existsSync(), isFalse);
      });
    });

    group('refreshYoutubeMetadataIfNeeded', () {
      test('returns null for non-youtube provider', () async {
        final now = DateTime.now();
        const id = 'user-vid';
        await env.db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-user',
            provider: 'user',
            title: youtubeImportPlaceholderTitle('v-user'),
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

        final result = await env.repo.refreshYoutubeMetadataIfNeeded(id);
        expect(result, isNull);
      });

      test('returns null for non-existent media id', () async {
        final result = await env.repo.refreshYoutubeMetadataIfNeeded('missing');
        expect(result, isNull);
      });

      test('returns null when oEmbed request fails', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();

        await env.db.videoDao.insertRow(
          VideoRow(
            id: mediaId,
            vid: vid,
            provider: 'youtube',
            title: youtubeImportPlaceholderTitle(vid),
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            source: 'youtube',
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: 'https://www.youtube.com/watch?v=$vid',
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final ytRepo = env.buildRepo(
          oembedClient: MockClient((_) async => http.Response('', 404)),
        );

        final result = await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(result, isNull);
      });

      test('refreshes when thumbnail is empty string', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();

        await env.db.videoDao.insertRow(
          VideoRow(
            id: mediaId,
            vid: vid,
            provider: 'youtube',
            title: 'Good Title',
            description: null,
            thumbnailUrl: '  ',
            durationSeconds: 60,
            language: 'und',
            source: 'youtube',
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: 'https://www.youtube.com/watch?v=$vid',
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final oembedClient = MockClient((_) async {
          return http.Response(
            '{"title":"Good Title","thumbnail_url":"https://new-thumb.jpg"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final ytRepo = env.buildRepo(oembedClient: oembedClient);

        final patch = await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(patch, isNotNull);
        expect(patch!.thumbnailUrl, 'https://new-thumb.jpg');
      });

      test('enqueues sync update after metadata refresh', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();
        final syncLog = <(SyncEntityType, String, SyncAction)>[];

        await env.db.videoDao.insertRow(
          VideoRow(
            id: mediaId,
            vid: vid,
            provider: 'youtube',
            title: youtubeImportPlaceholderTitle(vid),
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            source: 'youtube',
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: 'https://www.youtube.com/watch?v=$vid',
            syncStatus: 'pending',
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final oembedClient = MockClient((_) async {
          return http.Response(
            '{"title":"Synced Title","thumbnail_url":"https://t.jpg"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final ytRepo = env.buildRepo(
          oembedClient: oembedClient,
          syncLog: syncLog,
        );

        await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(
          syncLog,
          contains((SyncEntityType.video, mediaId, SyncAction.update)),
        );
      });

      test('skips sync enqueue when syncStatus is null', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();
        var syncCalls = 0;

        await env.db.videoDao.insertRow(
          VideoRow(
            id: mediaId,
            vid: vid,
            provider: 'youtube',
            title: youtubeImportPlaceholderTitle(vid),
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'und',
            source: 'youtube',
            localUri: null,
            md5: null,
            size: null,
            mediaUrl: 'https://www.youtube.com/watch?v=$vid',
            syncStatus: null,
            serverUpdatedAt: null,
            createdAt: now,
            updatedAt: now,
          ),
        );

        final oembedClient = MockClient((_) async {
          return http.Response(
            '{"title":"No Sync","thumbnail_url":"https://t.jpg"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final ytRepo = env.buildRepo(
          oembedClient: oembedClient,
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(syncCalls, 0);
      });
    });
  });
}
