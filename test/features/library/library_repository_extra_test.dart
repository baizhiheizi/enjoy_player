import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cross_file/cross_file.dart';
import 'package:drift/native.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../support/test_path_provider.dart';
import '../../helpers/temp_dir_cleanup.dart';

const _testUserId = 'test-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MediaLibraryRepository additional coverage', () {
    late PathProviderPlatform original;
    late Directory root;
    late AppDatabase db;
    late MediaLibraryRepository repo;

    setUp(() {
      original = PathProviderPlatform.instance;
      root = Directory.systemTemp.createTempSync('enjoy_lib_repo_extra_test');
      PathProviderPlatform.instance = TestPathProvider(root.path);
      db = AppDatabase(executor: NativeDatabase.memory());
      repo = MediaLibraryRepository(db, FileStorage());
    });

    tearDown(() async {
      PathProviderPlatform.instance = original;
      await db.close();
      deleteTempDir(root);
    });

    group('getById', () {
      test('returns audio media when row is audio', () async {
        final now = DateTime.now();
        const id = 'audio-1';
        await db.audioDao.insertRow(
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

        final media = await MediaRegistry(db).getById(id);
        expect(media, isNotNull);
        expect(media!.kind, MediaKind.audio);
        expect(media.title, 'Song');
        expect(media.durationMs, 30_000);
        expect(media.fileSize, 500);
        expect(media.contentHash, 'aid-1');
      });

      test('returns null when neither video nor audio exists', () async {
        final media = await MediaRegistry(db).getById('nonexistent-id');
        expect(media, isNull);
      });

      test(
        'maps mediaUrl fallback for sourceUri when localUri is null',
        () async {
          final now = DateTime.now();
          const id = 'remote-vid';
          await db.videoDao.insertRow(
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

          final media = await MediaRegistry(db).getById(id);
          expect(media!.sourceUri, 'https://www.youtube.com/watch?v=abc');
          expect(media.mediaUrl, 'https://www.youtube.com/watch?v=abc');
          expect(media.fileSize, 0);
        },
      );
    });

    group('importMedia video', () {
      test('imports video file and returns deterministic id', () async {
        final bytes = utf8.encode('video-content-bytes');
        final hash = sha256.convert(bytes).toString();
        final expectedVid = enjoyLocalVideoVid(
          contentHashHex: hash,
          userId: _testUserId,
        );
        final expectedId = enjoyVideoId(vid: expectedVid);

        final src = File(p.join(root.path, 'clip.mp4'));
        await src.writeAsBytes(bytes);

        final id = await repo.importMedia(
          XFile(src.path),
          signedInUserId: _testUserId,
        );
        expect(id, expectedId);

        final media = await MediaRegistry(db).getById(id);
        expect(media, isNotNull);
        expect(media!.kind, MediaKind.video);
      });

      test('re-importing same video reuses row id', () async {
        final bytes = utf8.encode('same-video-twice');
        final src = File(p.join(root.path, 'same.mp4'));
        await src.writeAsBytes(bytes);

        final id1 = await repo.importMedia(
          XFile(src.path, name: 'same.mp4'),
          signedInUserId: _testUserId,
        );
        final id2 = await repo.importMedia(
          XFile(src.path, name: 'same.mp4'),
          signedInUserId: _testUserId,
        );
        expect(id1, id2);
        expect(await db.videoDao.watchAll().first, hasLength(1));
      });

      test(
        'enqueues sync create on first import and update on re-import',
        () async {
          final syncLog = <(SyncEntityType, String, SyncAction)>[];
          final syncRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            enqueueSync: (type, id, action) async {
              syncLog.add((type, id, action));
            },
          );

          final bytes = utf8.encode('sync-video-test');
          final src = File(p.join(root.path, 'sync.mp4'));
          await src.writeAsBytes(bytes);

          final id = await syncRepo.importMedia(
            XFile(src.path, name: 'sync.mp4'),
            signedInUserId: _testUserId,
          );
          expect(
            syncLog,
            contains((SyncEntityType.video, id, SyncAction.create)),
          );

          syncLog.clear();
          await syncRepo.importMedia(
            XFile(src.path, name: 'sync.mp4'),
            signedInUserId: _testUserId,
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
          repo.importYoutubeVideo('not-a-valid-url'),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure for empty input', () async {
        await expectLater(
          repo.importYoutubeVideo(''),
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

        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: oembedClient,
        );

        final id = await ytRepo.importYoutubeVideo(vid);
        final row = await db.videoDao.getById(id);
        expect(row!.title, 'OEmbed Title');
        expect(row.thumbnailUrl, 'https://i.ytimg.com/vi/$vid/hq.jpg');
      });

      test(
        'falls back to placeholder when oEmbed fails and no prefetched',
        () async {
          const vid = 'dQw4w9WgXcQ';
          final oembedClient = MockClient((_) async => http.Response('', 500));

          final ytRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            oembedClient: oembedClient,
          );

          final id = await ytRepo.importYoutubeVideo(vid);
          final row = await db.videoDao.getById(id);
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

        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: oembedClient,
        );

        final id = await ytRepo.importYoutubeVideo(
          vid,
          prefetchedTitle: youtubeImportPlaceholderTitle(vid),
        );
        final row = await db.videoDao.getById(id);
        expect(row!.title, 'Real From OEmbed');
      });

      test('enqueues sync create for new youtube import', () async {
        const vid = 'dQw4w9WgXcQ';
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: MockClient((_) async => http.Response('', 500)),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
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

          await db.videoDao.insertRow(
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

          final ytRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            oembedClient: oembedClient,
          );

          final id = await ytRepo.importYoutubeVideo(vid);
          expect(id, mediaId);

          final row = await db.videoDao.getById(mediaId);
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

          await db.videoDao.insertRow(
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

          final ytRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            oembedClient: oembedClient,
          );

          final id = await ytRepo.importYoutubeVideo(vid);
          expect(id, mediaId);

          final row = await db.videoDao.getById(mediaId);
          expect(row!.title, 'Good Title');
          expect(row.thumbnailUrl, 'https://good-thumb.jpg');
        },
      );

      test('accepts full youtube watch URL', () async {
        const vid = 'dQw4w9WgXcQ';
        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: MockClient((_) async => http.Response('', 500)),
        );

        final id = await ytRepo.importYoutubeVideo(
          'https://www.youtube.com/watch?v=$vid',
          prefetchedTitle: 'From URL',
        );
        final row = await db.videoDao.getById(id);
        expect(row!.vid, vid);
      });
    });

    group('touchMediaUpdatedAt', () {
      test('bumps audio row', () async {
        final oldUpdated = DateTime.utc(2024, 1, 1);
        const id = 'audio-touch';
        await db.audioDao.insertRow(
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

        await repo.touchMediaUpdatedAt(id);
        final row = await db.audioDao.getById(id);
        expect(row!.updatedAt.isAfter(oldUpdated), isTrue);
      });

      test('does not throw for non-existent id', () async {
        await expectLater(
          repo.touchMediaUpdatedAt('does-not-exist'),
          completes,
        );
      });
    });

    group('deleteMedia', () {
      test('removes video row and enqueues sync delete', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final now = DateTime.now();
        const id = 'vid-del';
        await db.videoDao.insertRow(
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
        expect(await MediaRegistry(db).getById(id), isNull);
        expect(
          syncLog,
          contains((SyncEntityType.video, id, SyncAction.delete)),
        );
      });

      test('enqueues audio sync delete', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final now = DateTime.now();
        const id = 'aud-del';
        await db.audioDao.insertRow(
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
        expect(await MediaRegistry(db).getById(id), isNull);
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.delete)),
        );
      });

      test('no-op for non-existent id', () async {
        await expectLater(repo.deleteMedia('ghost-id'), completes);
      });

      test(
        'removes orphaned transcripts, transcript_fetch_states, and echo_sessions atomically',
        () async {
          final now = DateTime.now();
          const id = 'vid-clean';
          await db.videoDao.insertRow(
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
          await db.transcriptDao.upsert(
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
          await db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: id,
            lastFetchedAt: now,
            lastStatus: 'success',
          );
          await db.echoSessionDao.getOrCreateLatestForTarget('Video', id);

          await repo.deleteMedia(id);

          expect(await db.videoDao.getById(id), isNull);
          expect(await db.transcriptDao.listForTarget('Video', id), isEmpty);
          expect(
            await db.transcriptFetchStateDao.getForTarget('Video', id),
            isNull,
          );
          expect(
            await db.echoSessionDao.getLatestForTarget('Video', id),
            isNull,
          );
        },
      );
    });

    group('updateMediaLanguage', () {
      test('updates audio row and enqueues sync', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final now = DateTime.now();
        const id = 'aud-lang';
        await db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'a-lang',
            provider: 'user',
            title: 'Audio lang',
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

        await syncRepo.updateMediaLanguage(id, 'ja');
        final row = await db.audioDao.getById(id);
        expect(row!.language, 'ja-JP');
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.update)),
        );
      });

      test('skips update when language is already the same', () async {
        var syncCalls = 0;
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        final now = DateTime.now();
        const id = 'vid-same-lang';
        await db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-same',
            provider: 'user',
            title: 'Same lang',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'ja-JP',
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

        await syncRepo.updateMediaLanguage(id, 'ja');
        expect(syncCalls, 0);
      });

      test('skips audio update when language is already the same', () async {
        var syncCalls = 0;
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        final now = DateTime.now();
        const id = 'aud-same-lang';
        await db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'a-same',
            provider: 'user',
            title: 'Same',
            description: null,
            thumbnailUrl: null,
            durationSeconds: 0,
            language: 'en-US',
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

        await syncRepo.updateMediaLanguage(id, 'en');
        expect(syncCalls, 0);
      });

      test('throws FileFailure for non-existent media', () async {
        await expectLater(
          repo.updateMediaLanguage('missing-id', 'fr'),
          throwsA(isA<FileFailure>()),
        );
      });
    });

    group('updateMediaTitle', () {
      test('updates video row title and enqueues sync', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final now = DateTime.now();
        const id = 'vid-title';
        await db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-title',
            provider: 'user',
            title: 'Old title',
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

        await syncRepo.updateMediaTitle(id, 'New title');
        final row = await db.videoDao.getById(id);
        expect(row!.title, 'New title');
        expect(
          syncLog,
          contains((SyncEntityType.video, id, SyncAction.update)),
        );
      });

      test('updates audio row title and enqueues sync', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final now = DateTime.now();
        const id = 'aud-title';
        await db.audioDao.insertRow(
          AudioRow(
            id: id,
            aid: 'a-title',
            provider: 'user',
            title: 'Old title',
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

        await syncRepo.updateMediaTitle(id, 'Renamed audio');
        final row = await db.audioDao.getById(id);
        expect(row!.title, 'Renamed audio');
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.update)),
        );
      });

      test('trims the title before writing', () async {
        final now = DateTime.now();
        const id = 'vid-trim';
        await db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-trim',
            provider: 'user',
            title: 'Padded ',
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

        await repo.updateMediaTitle(id, '  Padded');
        final row = await db.videoDao.getById(id);
        expect(row!.title, 'Padded');
      });

      test('skips update when the title is unchanged', () async {
        var syncCalls = 0;
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        final now = DateTime.now();
        const id = 'vid-same-title';
        await db.videoDao.insertRow(
          VideoRow(
            id: id,
            vid: 'v-same-title',
            provider: 'user',
            title: 'Same title',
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

        await syncRepo.updateMediaTitle(id, 'Same title');
        expect(syncCalls, 0);
      });

      test('throws FileFailure for a blank title', () async {
        await expectLater(
          repo.updateMediaTitle('any-id', '   '),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure for non-existent media', () async {
        await expectLater(
          repo.updateMediaTitle('missing-id', 'New title'),
          throwsA(isA<FileFailure>()),
        );
      });
    });

    group('updateMediaDetails', () {
      test(
        'updates title and language in one sync enqueue and clears video fetch state',
        () async {
          final syncLog = <(SyncEntityType, String, SyncAction)>[];
          final syncRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            enqueueSync: (type, id, action) async {
              syncLog.add((type, id, action));
            },
          );
          final now = DateTime.now();
          const id = 'vid-details';
          await db.videoDao.insertRow(
            VideoRow(
              id: id,
              vid: 'v-details',
              provider: 'youtube',
              title: 'Old',
              description: null,
              thumbnailUrl: null,
              durationSeconds: 0,
              language: 'und',
              source: 'youtube',
              localUri: null,
              md5: null,
              size: null,
              mediaUrl: null,
              syncStatus: 'synced',
              serverUpdatedAt: null,
              createdAt: now,
              updatedAt: now,
            ),
          );
          await db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: id,
            lastFetchedAt: now,
            lastStatus: 'empty',
          );

          await syncRepo.updateMediaDetails(
            id,
            title: '  Renamed  ',
            language: 'en',
          );

          final row = await db.videoDao.getById(id);
          expect(row!.title, 'Renamed');
          expect(row.language, 'en-US');
          expect(syncLog, [(SyncEntityType.video, id, SyncAction.update)]);
          expect(
            await db.transcriptFetchStateDao.getForTarget('Video', id),
            isNull,
          );
        },
      );

      test(
        'title-only change preserves video transcript fetch state',
        () async {
          final now = DateTime.now();
          const id = 'vid-title-only';
          await db.videoDao.insertRow(
            VideoRow(
              id: id,
              vid: 'v-title-only',
              provider: 'youtube',
              title: 'Old',
              description: null,
              thumbnailUrl: null,
              durationSeconds: 0,
              language: 'en-US',
              source: 'youtube',
              localUri: null,
              md5: null,
              size: null,
              mediaUrl: null,
              syncStatus: 'synced',
              serverUpdatedAt: null,
              createdAt: now,
              updatedAt: now,
            ),
          );
          await db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: id,
            lastFetchedAt: now,
            lastStatus: 'empty',
          );

          await repo.updateMediaDetails(id, title: 'New', language: 'en-US');

          expect(
            await db.transcriptFetchStateDao.getForTarget('Video', id),
            isNotNull,
          );
        },
      );
    });

    group('patchVideoLanguageIfUnknown', () {
      test(
        'canonicalizes unknown language and enqueues sync only when synced',
        () async {
          final syncLog = <(SyncEntityType, String, SyncAction)>[];
          final syncRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            enqueueSync: (type, id, action) async {
              syncLog.add((type, id, action));
            },
          );
          final now = DateTime.now();
          await db.videoDao.insertRow(
            VideoRow(
              id: 'v-synced',
              vid: 'yt-s',
              provider: 'youtube',
              title: 'Synced',
              durationSeconds: 0,
              language: 'und',
              syncStatus: 'synced',
              createdAt: now,
              updatedAt: now,
            ),
          );
          await db.videoDao.insertRow(
            VideoRow(
              id: 'v-local',
              vid: 'yt-l',
              provider: 'youtube',
              title: 'Local',
              durationSeconds: 0,
              language: 'und',
              syncStatus: null,
              createdAt: now,
              updatedAt: now,
            ),
          );

          expect(
            await syncRepo.patchVideoLanguageIfUnknown('v-synced', 'en'),
            'en-US',
          );
          expect((await db.videoDao.getById('v-synced'))!.language, 'en-US');
          expect(syncLog, [
            (SyncEntityType.video, 'v-synced', SyncAction.update),
          ]);

          syncLog.clear();
          expect(
            await syncRepo.patchVideoLanguageIfUnknown('v-local', 'ja'),
            'ja-JP',
          );
          expect((await db.videoDao.getById('v-local'))!.language, 'ja-JP');
          expect(syncLog, isEmpty);

          expect(
            await syncRepo.patchVideoLanguageIfUnknown('v-synced', 'fr'),
            isNull,
          );
          expect(
            await syncRepo.patchVideoLanguageIfUnknown('v-local', 'und'),
            isNull,
          );
        },
      );
    });

    group('patchMediaDurationIfZero', () {
      test(
        'enqueues update when synced row transitions from 0 to >0',
        () async {
          final syncLog = <(SyncEntityType, String, SyncAction)>[];
          final syncRepo = MediaLibraryRepository(
            db,
            FileStorage(),
            enqueueSync: (type, id, action) async {
              syncLog.add((type, id, action));
            },
          );
          final now = DateTime.now();
          await db.videoDao.insertRow(
            VideoRow(
              id: 'v-dur-synced',
              vid: 'v-d1',
              provider: 'youtube',
              title: 'Synced',
              durationSeconds: 0,
              language: 'en-US',
              syncStatus: 'synced',
              createdAt: now,
              updatedAt: now,
            ),
          );
          await db.audioDao.insertRow(
            AudioRow(
              id: 'a-dur-local',
              aid: 'a-d1',
              provider: 'user',
              title: 'Local',
              durationSeconds: 0,
              language: 'en-US',
              syncStatus: null,
              createdAt: now,
              updatedAt: now,
            ),
          );

          await syncRepo.patchMediaDurationIfZero('v-dur-synced', 120);
          expect(
            (await db.videoDao.getById('v-dur-synced'))!.durationSeconds,
            120,
          );
          expect(syncLog, [
            (SyncEntityType.video, 'v-dur-synced', SyncAction.update),
          ]);

          syncLog.clear();
          await syncRepo.patchMediaDurationIfZero('v-dur-synced', 999);
          expect(syncLog, isEmpty);

          await syncRepo.patchMediaDurationIfZero('a-dur-local', 45);
          expect(
            (await db.audioDao.getById('a-dur-local'))!.durationSeconds,
            45,
          );
          expect(syncLog, isEmpty);
        },
      );
    });

    group('relocateLocalFile', () {
      test('relocates audio file when hash matches', () async {
        final bytes = utf8.encode('audio-relocate-body');
        final hash = sha256.convert(bytes).toString();
        final id = enjoyAudioId(aid: hash);
        final src = File(p.join(root.path, 'track.mp3'));
        await src.writeAsBytes(bytes);

        final now = DateTime.now();
        await db.audioDao.insertRow(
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

        await repo.relocateLocalFile(
          mediaId: id,
          picked: XFile(src.path, name: 'track.mp3'),
        );

        final row = await db.audioDao.getById(id);
        expect(row!.localUri, Uri.file(src.path).toString());
        expect(row.size, bytes.length);
      });

      test('throws FileFailure for non-existent media', () async {
        final src = File(p.join(root.path, 'any.mp4'));
        await src.writeAsBytes([1, 2, 3]);

        await expectLater(
          repo.relocateLocalFile(
            mediaId: 'no-such-media',
            picked: XFile(src.path, name: 'any.mp4'),
          ),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure when md5 is null', () async {
        final now = DateTime.now();
        const id = 'no-hash';
        await db.videoDao.insertRow(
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

        final src = File(p.join(root.path, 'x.mp4'));
        await src.writeAsBytes([1]);

        await expectLater(
          repo.relocateLocalFile(
            mediaId: id,
            picked: XFile(src.path, name: 'x.mp4'),
          ),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure when md5 is empty string', () async {
        final now = DateTime.now();
        const id = 'empty-hash';
        await db.audioDao.insertRow(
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

        final src = File(p.join(root.path, 'y.mp3'));
        await src.writeAsBytes([2]);

        await expectLater(
          repo.relocateLocalFile(
            mediaId: id,
            picked: XFile(src.path, name: 'y.mp3'),
          ),
          throwsA(isA<FileFailure>()),
        );
      });

      test('enqueues sync update after successful relocation', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final bytes = utf8.encode('sync-relocate');
        final hash = sha256.convert(bytes).toString();
        final id = enjoyVideoId(vid: hash);
        final src = File(p.join(root.path, 'synced.mp4'));
        await src.writeAsBytes(bytes);

        final now = DateTime.now();
        await db.videoDao.insertRow(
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
        final mediaDir = Directory(p.join(root.path, 'media'))
          ..createSync(recursive: true);
        final managed = File(p.join(mediaDir.path, 'old-copy.mp3'));
        final bytes = utf8.encode('relocate-cleanup-body');
        await managed.writeAsBytes(bytes);
        final oldUri = Uri.file(managed.path).toString();

        final hash = sha256.convert(bytes).toString();
        final id = enjoyAudioId(aid: hash);
        final src = File(p.join(root.path, 'new-location.mp3'));
        await src.writeAsBytes(bytes);

        final now = DateTime.now();
        await db.audioDao.insertRow(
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

        await repo.relocateLocalFile(
          mediaId: id,
          picked: XFile(src.path, name: 'new-location.mp3'),
        );

        final row = await db.audioDao.getById(id);
        expect(row!.localUri, Uri.file(src.path).toString());
        expect(managed.existsSync(), isFalse);
      });
    });

    group('watchAll', () {
      test('merges video and audio sorted by createdAt descending', () async {
        final older = DateTime.utc(2024, 1, 1);
        final newer = DateTime.utc(2024, 6, 15);

        await db.videoDao.insertRow(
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
        await db.audioDao.insertRow(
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
        final sub = MediaRegistry(db).watchAll().listen(emissions.add);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(emissions, isNotEmpty);
        final merged = emissions.last;
        expect(merged, hasLength(2));
        expect(merged.first.title, 'New Audio');
        expect(merged.last.title, 'Old Video');

        await sub.cancel();
      });
    });

    group('refreshYoutubeMetadataIfNeeded', () {
      test('returns null for non-youtube provider', () async {
        final now = DateTime.now();
        const id = 'user-vid';
        await db.videoDao.insertRow(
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

        final result = await repo.refreshYoutubeMetadataIfNeeded(id);
        expect(result, isNull);
      });

      test('returns null for non-existent media id', () async {
        final result = await repo.refreshYoutubeMetadataIfNeeded('missing');
        expect(result, isNull);
      });

      test('returns null when oEmbed request fails', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();

        await db.videoDao.insertRow(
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

        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: MockClient((_) async => http.Response('', 404)),
        );

        final result = await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(result, isNull);
      });

      test('refreshes when thumbnail is empty string', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();

        await db.videoDao.insertRow(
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

        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: oembedClient,
        );

        final patch = await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(patch, isNotNull);
        expect(patch!.thumbnailUrl, 'https://new-thumb.jpg');
      });

      test('enqueues sync update after metadata refresh', () async {
        const vid = 'dQw4w9WgXcQ';
        final mediaId = enjoyVideoId(provider: 'youtube', vid: vid);
        final now = DateTime.now();
        final syncLog = <(SyncEntityType, String, SyncAction)>[];

        await db.videoDao.insertRow(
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

        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: oembedClient,
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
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

        await db.videoDao.insertRow(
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

        final ytRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          oembedClient: oembedClient,
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        await ytRepo.refreshYoutubeMetadataIfNeeded(mediaId);
        expect(syncCalls, 0);
      });
    });

    group('importMedia error wrapping', () {
      test('wraps unexpected errors in FileFailure', () async {
        final src = File(p.join(root.path, 'nonexistent_dir', 'gone.mp3'));

        await expectLater(
          repo.importMedia(
            XFile(src.path, name: 'gone.mp3'),
            signedInUserId: _testUserId,
          ),
          throwsA(isA<FileFailure>()),
        );
      });
    });

    group('importMedia audio sync enqueue', () {
      test('enqueues create for new audio and update for re-import', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = MediaLibraryRepository(
          db,
          FileStorage(),
          enqueueSync: (type, id, action) async {
            syncLog.add((type, id, action));
          },
        );

        final bytes = utf8.encode('sync-audio-test');
        final src = File(p.join(root.path, 'sync.mp3'));
        await src.writeAsBytes(bytes);

        final id = await syncRepo.importMedia(
          XFile(src.path, name: 'sync.mp3'),
          signedInUserId: _testUserId,
        );
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.create)),
        );

        syncLog.clear();
        await syncRepo.importMedia(
          XFile(src.path, name: 'sync.mp3'),
          signedInUserId: _testUserId,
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
            userId: _testUserId,
          );
          final videoId = enjoyVideoId(vid: vid);
          await db.videoDao.insertRow(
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

          final videoFile = File(p.join(root.path, 'preserved.mp4'));
          await videoFile.writeAsBytes(videoBytes);
          await repo.importMedia(
            XFile(videoFile.path, name: 'preserved.mp4'),
            signedInUserId: _testUserId,
            contentLanguage: 'en-US',
          );

          final updatedVideo = await db.videoDao.getById(videoId);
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
            userId: _testUserId,
          );
          final audioId = enjoyAudioId(aid: aid);
          await db.audioDao.insertRow(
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

          final audioFile = File(p.join(root.path, 'preserved.mp3'));
          await audioFile.writeAsBytes(audioBytes);
          await repo.importMedia(
            XFile(audioFile.path, name: 'preserved.mp3'),
            signedInUserId: _testUserId,
            contentLanguage: 'en-US',
          );

          final updatedAudio = await db.audioDao.getById(audioId);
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

    group('updateMediaLanguage and provider wiring', () {
      test(
        'updateMediaLanguage clears Video transcriptFetchState with Dexie targetType',
        () async {
          const videoId = 'vid-lang-clear';
          final now = DateTime.now();
          await db.videoDao.insertRow(
            VideoRow(
              id: videoId,
              vid: 'yt-1',
              provider: 'youtube',
              title: 'Sample',
              durationSeconds: 60,
              language: 'en',
              createdAt: now,
              updatedAt: now,
            ),
          );
          await db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: videoId,
            lastFetchedAt: now,
            lastStatus: 'success',
          );
          expect(
            await db.transcriptFetchStateDao.getForTarget('Video', videoId),
            isNotNull,
          );

          await repo.updateMediaLanguage(videoId, 'ja');

          expect(
            await db.transcriptFetchStateDao.getForTarget('Video', videoId),
            isNull,
          );
        },
      );

      test(
        'mediaLibraryRepositoryProvider wires shared httpClientProvider as oembedClient',
        () {
          final sharedClient = MockClient(
            (_) async => http.Response('{}', 200),
          );
          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              httpClientProvider.overrideWithValue(sharedClient),
            ],
          );
          addTearDown(container.dispose);

          final provided = container.read(mediaLibraryRepositoryProvider);
          expect(identical(provided.oembedClient, sharedClient), isTrue);
        },
      );
    });
  });
}
