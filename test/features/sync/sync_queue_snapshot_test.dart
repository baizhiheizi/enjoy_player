import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/youtube_subscription_source.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_snapshot.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('snapshotUpsert', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    Future<AudioRow> insertAudio(String id) async {
      final now = DateTime.utc(2026, 9, 16);
      final row = AudioRow(
        id: id,
        aid: id,
        provider: 'user',
        title: 't',
        description: null,
        thumbnailUrl: null,
        durationSeconds: 1,
        language: 'en',
        translationKey: null,
        sourceText: null,
        voice: null,
        source: null,
        localUri: null,
        md5: null,
        size: null,
        localMtimeMs: null,
        mediaUrl: null,
        syncStatus: 'synced',
        serverUpdatedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      await db.audioDao.insertRow(row);
      return row;
    }

    test('missing row returns null (caller must not enqueue)', () async {
      expect(
        await snapshotUpsert(
          db,
          SyncEntityType.audio,
          'missing',
          SyncAction.create,
        ),
        isNull,
      );
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });

    test(
      'flips syncStatus to pending without serializing a snapshot payload',
      () async {
        await insertAudio('aud-1');

        final job = await snapshotUpsert(
          db,
          SyncEntityType.audio,
          'aud-1',
          SyncAction.update,
        );

        expect(job, isA<SyncAudioUpsert>());
        final wire = job!.encode();
        expect(wire.entityType, 'audio');
        expect(wire.entityId, 'aud-1');
        expect(wire.action, 'update');
        expect(wire.payloadJson, isNull);

        final row = await db.audioDao.getById('aud-1');
        expect(row!.syncStatus, 'pending');
      },
    );

    test('youtube_subscription snapshots without a status flip', () async {
      final now = DateTime.utc(2026, 9, 16);
      await db.youtubeChannelSubscriptionDao.upsert(
        YoutubeChannelSubscriptionRow(
          channelId: 'ch-1',
          displayName: 'd',
          thumbnailUrl: null,
          source: YoutubeSubscriptionSource.user,
          sourceType: YoutubeSourceType.channel,
          feedUrl: null,
          language: 'en',
          subscribedAt: now,
          lastFetchedAt: null,
        ),
      );

      final job = await snapshotUpsert(
        db,
        SyncEntityType.youtubeSubscription,
        'ch-1',
        SyncAction.create,
      );

      expect(job, isA<SyncYoutubeSubscriptionUpsert>());
      final payload =
          jsonDecode(job!.encode().payloadJson!) as Map<String, dynamic>;
      expect(payload['channelId'], 'ch-1');
    });
  });
}
