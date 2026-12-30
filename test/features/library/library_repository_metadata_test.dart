import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/library/application/library_repository_provider.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '_library_repository_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MediaLibraryRepository metadata updates', () {
    late LibraryTestEnv env;

    setUp(() {
      env = LibraryTestEnv.create();
    });

    tearDown(() async {
      await env.dispose();
    });

    group('updateMediaLanguage', () {
      test('updates audio row and enqueues sync', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final now = DateTime.now();
        const id = 'aud-lang';
        await env.db.audioDao.insertRow(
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
        final row = await env.db.audioDao.getById(id);
        expect(row!.language, 'ja-JP');
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.update)),
        );
      });

      test('skips update when language is already the same', () async {
        var syncCalls = 0;
        final syncRepo = env.buildRepo(
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        final now = DateTime.now();
        const id = 'vid-same-lang';
        await env.db.videoDao.insertRow(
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
        final syncRepo = env.buildRepo(
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        final now = DateTime.now();
        const id = 'aud-same-lang';
        await env.db.audioDao.insertRow(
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
          env.repo.updateMediaLanguage('missing-id', 'fr'),
          throwsA(isA<FileFailure>()),
        );
      });
    });

    group('updateMediaTitle', () {
      test('updates video row title and enqueues sync', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final now = DateTime.now();
        const id = 'vid-title';
        await env.db.videoDao.insertRow(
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
        final row = await env.db.videoDao.getById(id);
        expect(row!.title, 'New title');
        expect(
          syncLog,
          contains((SyncEntityType.video, id, SyncAction.update)),
        );
      });

      test('updates audio row title and enqueues sync', () async {
        final syncLog = <(SyncEntityType, String, SyncAction)>[];
        final syncRepo = env.buildRepo(syncLog: syncLog);

        final now = DateTime.now();
        const id = 'aud-title';
        await env.db.audioDao.insertRow(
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
        final row = await env.db.audioDao.getById(id);
        expect(row!.title, 'Renamed audio');
        expect(
          syncLog,
          contains((SyncEntityType.audio, id, SyncAction.update)),
        );
      });

      test('trims the title before writing', () async {
        final now = DateTime.now();
        const id = 'vid-trim';
        await env.db.videoDao.insertRow(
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

        await env.repo.updateMediaTitle(id, '  Padded');
        final row = await env.db.videoDao.getById(id);
        expect(row!.title, 'Padded');
      });

      test('skips update when the title is unchanged', () async {
        var syncCalls = 0;
        final syncRepo = env.buildRepo(
          enqueueSync: (_, _, _) async {
            syncCalls++;
          },
        );

        final now = DateTime.now();
        const id = 'vid-same-title';
        await env.db.videoDao.insertRow(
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
          env.repo.updateMediaTitle('any-id', '   '),
          throwsA(isA<FileFailure>()),
        );
      });

      test('throws FileFailure for non-existent media', () async {
        await expectLater(
          env.repo.updateMediaTitle('missing-id', 'New title'),
          throwsA(isA<FileFailure>()),
        );
      });
    });

    group('updateMediaDetails', () {
      test(
        'updates title and language in one sync enqueue and clears video fetch state',
        () async {
          final syncLog = <(SyncEntityType, String, SyncAction)>[];
          final syncRepo = env.buildRepo(syncLog: syncLog);
          final now = DateTime.now();
          const id = 'vid-details';
          await env.db.videoDao.insertRow(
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
          await env.db.transcriptFetchStateDao.upsertOutcome(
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

          final row = await env.db.videoDao.getById(id);
          expect(row!.title, 'Renamed');
          expect(row.language, 'en-US');
          expect(syncLog, [(SyncEntityType.video, id, SyncAction.update)]);
          expect(
            await env.db.transcriptFetchStateDao.getForTarget('Video', id),
            isNull,
          );
        },
      );

      test(
        'title-only change preserves video transcript fetch state',
        () async {
          final now = DateTime.now();
          const id = 'vid-title-only';
          await env.db.videoDao.insertRow(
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
          await env.db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: id,
            lastFetchedAt: now,
            lastStatus: 'empty',
          );

          await env.repo.updateMediaDetails(
            id,
            title: 'New',
            language: 'en-US',
          );

          expect(
            await env.db.transcriptFetchStateDao.getForTarget('Video', id),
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
          final syncRepo = env.buildRepo(syncLog: syncLog);
          final now = DateTime.now();
          await env.db.videoDao.insertRow(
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
          await env.db.videoDao.insertRow(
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
          expect(
            (await env.db.videoDao.getById('v-synced'))!.language,
            'en-US',
          );
          expect(syncLog, [
            (SyncEntityType.video, 'v-synced', SyncAction.update),
          ]);

          syncLog.clear();
          expect(
            await syncRepo.patchVideoLanguageIfUnknown('v-local', 'ja'),
            'ja-JP',
          );
          expect((await env.db.videoDao.getById('v-local'))!.language, 'ja-JP');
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
          final syncRepo = env.buildRepo(syncLog: syncLog);
          final now = DateTime.now();
          await env.db.videoDao.insertRow(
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
          await env.db.audioDao.insertRow(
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
            (await env.db.videoDao.getById('v-dur-synced'))!.durationSeconds,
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
            (await env.db.audioDao.getById('a-dur-local'))!.durationSeconds,
            45,
          );
          expect(syncLog, isEmpty);
        },
      );
    });

    group('updateMediaLanguage and provider wiring', () {
      test(
        'updateMediaLanguage clears Video transcriptFetchState with Dexie targetType',
        () async {
          const videoId = 'vid-lang-clear';
          final now = DateTime.now();
          await env.db.videoDao.insertRow(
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
          await env.db.transcriptFetchStateDao.upsertOutcome(
            targetType: 'Video',
            targetId: videoId,
            lastFetchedAt: now,
            lastStatus: 'success',
          );
          expect(
            await env.db.transcriptFetchStateDao.getForTarget('Video', videoId),
            isNotNull,
          );

          await env.repo.updateMediaLanguage(videoId, 'ja');

          expect(
            await env.db.transcriptFetchStateDao.getForTarget('Video', videoId),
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
              appDatabaseProvider.overrideWithValue(env.db),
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
