import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cross_file/cross_file.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '_library_repository_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MediaLibraryRepository import coverage', () {
    late LibraryTestEnv env;

    setUp(() {
      env = LibraryTestEnv.create();
    });

    tearDown(() async {
      await env.dispose();
    });

    group('importMedia video', () {
      test('imports video file and returns deterministic id', () async {
        final bytes = utf8.encode('video-content-bytes');
        final hash = sha256.convert(bytes).toString();
        final expectedVid = enjoyLocalVideoVid(
          contentHashHex: hash,
          userId: kLibraryTestUserId,
        );
        final expectedId = enjoyVideoId(vid: expectedVid);

        final src = File(p.join(env.root.path, 'clip.mp4'));
        await src.writeAsBytes(bytes);

        final id = await env.repo.importMedia(
          XFile(src.path),
          signedInUserId: kLibraryTestUserId,
        );
        expect(id, expectedId);

        final media = await MediaRegistry(env.db).getById(id);
        expect(media, isNotNull);
        expect(media!.kind, MediaKind.video);
      });

      test('re-importing same video reuses row id', () async {
        final bytes = utf8.encode('same-video-twice');
        final src = File(p.join(env.root.path, 'same.mp4'));
        await src.writeAsBytes(bytes);

        final id1 = await env.repo.importMedia(
          XFile(src.path, name: 'same.mp4'),
          signedInUserId: kLibraryTestUserId,
        );
        final id2 = await env.repo.importMedia(
          XFile(src.path, name: 'same.mp4'),
          signedInUserId: kLibraryTestUserId,
        );
        expect(id1, id2);
        expect(await env.db.videoDao.watchAll().first, hasLength(1));
      });

      test(
        'enqueues sync create on first import and update on re-import',
        () async {
          final syncLog = <(SyncEntityType, String, SyncAction)>[];
          final syncRepo = env.buildRepo(syncLog: syncLog);

          final bytes = utf8.encode('sync-video-test');
          final src = File(p.join(env.root.path, 'sync.mp4'));
          await src.writeAsBytes(bytes);

          final id = await syncRepo.importMedia(
            XFile(src.path, name: 'sync.mp4'),
            signedInUserId: kLibraryTestUserId,
          );
          expect(
            syncLog,
            contains((SyncEntityType.video, id, SyncAction.create)),
          );

          syncLog.clear();
          await syncRepo.importMedia(
            XFile(src.path, name: 'sync.mp4'),
            signedInUserId: kLibraryTestUserId,
          );
          expect(
            syncLog,
            contains((SyncEntityType.video, id, SyncAction.update)),
          );
        },
      );
    });

    group('importYoutubeVideo', () {
      test('throws FileFailure for invalid URL', () async {
        await expectLater(
          env.repo.importYoutubeVideo('not-a-valid-url'),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure for empty input', () async {
        await expectLater(
          env.repo.importYoutubeVideo(''),
          throwsA(isA<FileFailure>()),
        );
      });

      test('uses oEmbed title when no prefetched title', () async {
        const vid = 'dQw4w9WgXcQ';
        final oembedClient = MockClient((request) async {
          return http.Response(
            '{"title":"OEmbed Title","thumbnail_url":"https://i.ytimg.com/vi/$vid/hq.jpg"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final ytRepo = env.buildRepo(oembedClient: oembedClient);

        final id = await ytRepo.importYoutubeVideo(vid);
        final row = await env.db.videoDao.getById(id);
        expect(row!.title, 'OEmbed Title');
        expect(row.thumbnailUrl, 'https://i.ytimg.com/vi/$vid/hq.jpg');
      });

      test(
        'falls back to placeholder when oEmbed fails and no prefetched',
        () async {
          const vid = 'dQw4w9WgXcQ';
          final oembedClient = MockClient((_) async => http.Response('', 500));

          final ytRepo = env.buildRepo(oembedClient: oembedClient);

          final id = await ytRepo.importYoutubeVideo(vid);
          final row = await env.db.videoDao.getById(id);
          expect(row!.title, youtubeImportPlaceholderTitle(vid));
        },
      );

      test('ignores prefetched title that is a placeholder', () async {
        const vid = 'dQw4w9WgXcQ';
        final oembedClient = MockClient((_) async {
          return http.Response(
            '{"title":"Real From OEmbed","thumbnail_url":"https://thumb.jpg"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final ytRepo = env.buildRepo(oembedClient: oembedClient);

        final id = await ytRepo.importYoutubeVideo(
          vid,
          prefetchedTitle: youtubeImportPlaceholderTitle(vid),
        );
        final row = await env.db.videoDao.getById(id);
        expect(row!.title, 'Real From OEmbed');
      });

      test('enqueues sync create for new youtube import', () async {
        const vid = 'dQw4w9WgXcQ';
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final ytRepo = env.buildRepo(
          oembedClient: MockClient((_) async => http.Response('', 500)),
          syncLog: syncLog,
        );

        final id = await ytRepo.importYoutubeVideo(
          vid,
          prefetchedTitle: 'Test',
        );
        expect(
          syncLog,
          contains((SyncEntityType.video, id, SyncAction.create)),
        );
      });

      test(
        'duplicate import patches metadata when title is placeholder',
        () async {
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

          final oembedClient = MockClient((_) async {
            return http.Response(
              '{"title":"Patched Title","thumbnail_url":"https://patched.jpg"}',
              200,
              headers: {'content-type': 'application/json'},
            );
          });

          final ytRepo = env.buildRepo(oembedClient: oembedClient);

          final id = await ytRepo.importYoutubeVideo(vid);
          expect(id, mediaId);

          final row = await env.db.videoDao.getById(mediaId);
          expect(row!.title, 'Patched Title');
          expect(row.thumbnailUrl, 'https://patched.jpg');
        },
      );

      test(
        'duplicate import does not patch when metadata is complete',
        () async {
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
              thumbnailUrl: 'https://good-thumb.jpg',
              durationSeconds: 120,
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
            fail('oEmbed should not be called for complete metadata');
          });

          final ytRepo = env.buildRepo(oembedClient: oembedClient);

          final id = await ytRepo.importYoutubeVideo(vid);
          expect(id, mediaId);

          final row = await env.db.videoDao.getById(mediaId);
          expect(row!.title, 'Good Title');
          expect(row.thumbnailUrl, 'https://good-thumb.jpg');
        },
      );

      test('accepts full youtube watch URL', () async {
        const vid = 'dQw4w9WgXcQ';
        final ytRepo = env.buildRepo(
          oembedClient: MockClient((_) async => http.Response('', 500)),
        );

        final id = await ytRepo.importYoutubeVideo(
          'https://www.youtube.com/watch?v=$vid',
          prefetchedTitle: 'From URL',
        );
        final row = await env.db.videoDao.getById(id);
        expect(row!.vid, vid);
      });
    });

    group('importMedia error wrapping', () {
      test('wraps unexpected errors in FileFailure', () async {
        final src = File(p.join(env.root.path, 'nonexistent_dir', 'gone.mp3'));

        await expectLater(
          env.repo.importMedia(
            XFile(src.path, name: 'gone.mp3'),
            signedInUserId: kLibraryTestUserId,
          ),
          throwsA(isA<FileFailure>()),
        );
      });
    });

    group('importMedia audio sync enqueue', () {
      test('enqueues create for new audio and update for re-import', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final bytes = utf8.encode('sync-audio-test');
        final src = File(p.join(env.root.path, 'sync.mp3'));
        await src.writeAsBytes(bytes);

        final id = await syncRepo.importMedia(
          XFile(src.path, name: 'sync.mp3'),
          signedInUserId: kLibraryTestUserId,
        );
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.create)),
        );

        syncLog.clear();
        await syncRepo.importMedia(
          XFile(src.path, name: 'sync.mp3'),
          signedInUserId: kLibraryTestUserId,
        );
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.update)),
        );
      });
    });

    group('importMedia re-import field preservation', () {
      test(
        're-importing video and audio preserves server-linked and existing fields',
        () async {
          final createdAt = DateTime.utc(2024, 1, 1);
          final serverUpdatedAt = DateTime.utc(2024, 2, 1);

          final videoBytes = utf8.encode('preserve-video-bytes');
          final videoHash = sha256.convert(videoBytes).toString();
          final vid = enjoyLocalVideoVid(
            contentHashHex: videoHash,
            userId: kLibraryTestUserId,
          );
          final videoId = enjoyVideoId(vid: vid);
          await env.db.videoDao.insertRow(
            VideoRow(
              id: videoId,
              vid: vid,
              provider: 'user',
              title: 'Old Video',
              description: 'Video desc',
              thumbnailUrl: 'https://example.com/v.jpg',
              durationSeconds: 180,
              language: 'und',
              source: 'cloud',
              localUri: null,
              md5: videoHash,
              size: videoBytes.length,
              mediaUrl: 'https://cdn.example.com/v.mp4',
              syncStatus: 'synced',
              serverUpdatedAt: serverUpdatedAt,
              createdAt: createdAt,
              updatedAt: createdAt,
            ),
          );

          final videoFile = File(p.join(env.root.path, 'preserved.mp4'));
          await videoFile.writeAsBytes(videoBytes);
          await env.repo.importMedia(
            XFile(videoFile.path, name: 'preserved.mp4'),
            signedInUserId: kLibraryTestUserId,
            contentLanguage: 'en-US',
          );

          final updatedVideo = await env.db.videoDao.getById(videoId);
          expect(updatedVideo, isNotNull);
          expect(updatedVideo!.description, 'Video desc');
          expect(updatedVideo.thumbnailUrl, 'https://example.com/v.jpg');
          expect(updatedVideo.durationSeconds, 180);
          expect(updatedVideo.source, 'cloud');
          expect(updatedVideo.mediaUrl, 'https://cdn.example.com/v.mp4');
          expect(
            updatedVideo.serverUpdatedAt!.isAtSameMomentAs(serverUpdatedAt),
            isTrue,
          );
          expect(updatedVideo.createdAt.isAtSameMomentAs(createdAt), isTrue);
          expect(updatedVideo.syncStatus, 'pending');

          final audioBytes = utf8.encode('preserve-audio-bytes');
          final audioHash = sha256.convert(audioBytes).toString();
          final aid = enjoyLocalAudioAid(
            contentHashHex: audioHash,
            userId: kLibraryTestUserId,
          );
          final audioId = enjoyAudioId(aid: aid);
          await env.db.audioDao.insertRow(
            AudioRow(
              id: audioId,
              aid: aid,
              provider: 'user',
              title: 'Old Audio',
              description: 'Audio desc',
              thumbnailUrl: 'https://example.com/a.jpg',
              durationSeconds: 240,
              language: 'und',
              translationKey: 'tk-1',
              sourceText: 'hello world',
              voice: 'alloy',
              source: 'craft',
              localUri: null,
              md5: audioHash,
              size: audioBytes.length,
              mediaUrl: 'https://cdn.example.com/a.mp3',
              syncStatus: 'synced',
              serverUpdatedAt: serverUpdatedAt,
              createdAt: createdAt,
              updatedAt: createdAt,
            ),
          );

          final audioFile = File(p.join(env.root.path, 'preserved.mp3'));
          await audioFile.writeAsBytes(audioBytes);
          await env.repo.importMedia(
            XFile(audioFile.path, name: 'preserved.mp3'),
            signedInUserId: kLibraryTestUserId,
            contentLanguage: 'en-US',
          );

          final updatedAudio = await env.db.audioDao.getById(audioId);
          expect(updatedAudio, isNotNull);
          expect(updatedAudio!.description, 'Audio desc');
          expect(updatedAudio.thumbnailUrl, 'https://example.com/a.jpg');
          expect(updatedAudio.durationSeconds, 240);
          expect(updatedAudio.translationKey, 'tk-1');
          expect(updatedAudio.sourceText, 'hello world');
          expect(updatedAudio.voice, 'alloy');
          expect(updatedAudio.source, 'craft');
          expect(updatedAudio.mediaUrl, 'https://cdn.example.com/a.mp3');
          expect(
            updatedAudio.serverUpdatedAt!.isAtSameMomentAs(serverUpdatedAt),
            isTrue,
          );
          expect(updatedAudio.createdAt.isAtSameMomentAs(createdAt), isTrue);
          expect(updatedAudio.syncStatus, 'pending');
        },
      );
    });
  });
}
