/// Tests for [sync_queue_job.dart] — the typed enqueue seam (issue #718).
///
/// Pins both halves of the seam contract:
///   * `decode` owns row interpretation: every persisted `(entityType,
///     action)` pair maps to exactly one variant (or null when the row is
///     undecodable — dropped by the drain).
///   * `encode` reproduces the pre-seam wire columns byte-for-byte, so rows
///     written before/after the seam are indistinguishable.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/youtube_subscription_source.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';

SyncQueueRow _row({
  required String entityType,
  required String entityId,
  required String action,
  String? payloadJson,
}) => SyncQueueRow(
  id: 1,
  entityType: entityType,
  entityId: entityId,
  action: action,
  payloadJson: payloadJson,
  retryCount: 0,
  lastAttempt: null,
  error: null,
  createdAt: DateTime.utc(2026, 9, 16),
);

void main() {
  group('SyncQueueJob.decode', () {
    test('maps every delete wire pair to its Delete variant', () {
      expect(
        SyncQueueJob.decode(
          _row(entityType: 'audio', entityId: 'a1', action: 'delete'),
        ),
        isA<SyncAudioDelete>().having((j) => j.id, 'id', 'a1'),
      );
      expect(
        SyncQueueJob.decode(
          _row(entityType: 'video', entityId: 'v1', action: 'delete'),
        ),
        isA<SyncVideoDelete>().having((j) => j.id, 'id', 'v1'),
      );
      expect(
        SyncQueueJob.decode(
          _row(entityType: 'recording', entityId: 'r1', action: 'delete'),
        ),
        isA<SyncRecordingDelete>().having((j) => j.id, 'id', 'r1'),
      );
      expect(
        SyncQueueJob.decode(
          _row(
            entityType: 'youtube_subscription',
            entityId: 'ch-1',
            action: 'delete',
          ),
        ),
        isA<SyncYoutubeSubscriptionDelete>().having((j) => j.id, 'id', 'ch-1'),
      );
      expect(
        SyncQueueJob.decode(
          _row(
            entityType: 'vocabulary_item',
            entityId: 'vi1',
            action: 'delete',
          ),
        ),
        isA<SyncVocabularyItemDelete>().having((j) => j.id, 'id', 'vi1'),
      );
      expect(
        SyncQueueJob.decode(
          _row(
            entityType: 'vocabulary_context',
            entityId: 'vc1',
            action: 'delete',
          ),
        ),
        isA<SyncVocabularyContextDelete>().having((j) => j.id, 'id', 'vc1'),
      );
    });

    test('maps every upsert wire pair to its Upsert variant', () {
      for (final action in [SyncAction.create, SyncAction.update]) {
        expect(
          SyncQueueJob.decode(
            _row(entityType: 'audio', entityId: 'a1', action: action.wireName),
          ),
          isA<SyncAudioUpsert>()
              .having((j) => j.id, 'id', 'a1')
              .having((j) => j.action, 'action', action),
        );
        expect(
          SyncQueueJob.decode(
            _row(entityType: 'video', entityId: 'v1', action: action.wireName),
          ),
          isA<SyncVideoUpsert>()
              .having((j) => j.id, 'id', 'v1')
              .having((j) => j.action, 'action', action),
        );
        expect(
          SyncQueueJob.decode(
            _row(
              entityType: 'recording',
              entityId: 'r1',
              action: action.wireName,
            ),
          ),
          isA<SyncRecordingUpsert>()
              .having((j) => j.id, 'id', 'r1')
              .having((j) => j.action, 'action', action),
        );
        expect(
          SyncQueueJob.decode(
            _row(
              entityType: 'youtube_subscription',
              entityId: 'ch-1',
              action: action.wireName,
            ),
          ),
          isA<SyncYoutubeSubscriptionUpsert>()
              .having((j) => j.id, 'id', 'ch-1')
              .having((j) => j.action, 'action', action),
        );
        expect(
          SyncQueueJob.decode(
            _row(
              entityType: 'vocabulary_item',
              entityId: 'vi1',
              action: action.wireName,
            ),
          ),
          isA<SyncVocabularyItemUpsert>()
              .having((j) => j.id, 'id', 'vi1')
              .having((j) => j.action, 'action', action),
        );
        expect(
          SyncQueueJob.decode(
            _row(
              entityType: 'vocabulary_context',
              entityId: 'vc1',
              action: action.wireName,
            ),
          ),
          isA<SyncVocabularyContextUpsert>()
              .having((j) => j.id, 'id', 'vc1')
              .having((j) => j.action, 'action', action),
        );
      }
    });

    test('unknown entityType or action is undecodable (null)', () {
      expect(
        SyncQueueJob.decode(
          _row(entityType: 'bogus', entityId: 'x', action: 'create'),
        ),
        isNull,
      );
      expect(
        SyncQueueJob.decode(
          _row(entityType: 'audio', entityId: 'x', action: 'bogus'),
        ),
        isNull,
      );
    });

    test('video upsert rows decode without parsing the payload; the retry '
        'resolves lazily', () async {
      final payloadJson = jsonEncode({
        'kind': 'youtube_upload',
        'videoId': 'dQw4w9WgXcQ',
        'language': 'en',
        'source': 'official',
        'timeline': [
          {'text': 'hello', 'start': 0, 'duration': 1000},
        ],
      });
      final decoded = SyncQueueJob.decode(
        _row(
          entityType: 'video',
          entityId: 'dQw4w9WgXcQ/en',
          action: 'update',
          payloadJson: payloadJson,
        ),
      );
      expect(
        decoded,
        isA<SyncVideoUpsert>().having(
          (j) => j.payloadJson,
          'payload',
          payloadJson,
        ),
      );

      final retry = await SyncQueueJob.decodeYoutubeUploadRetry(payloadJson);
      expect(retry, isNotNull);
      expect(retry!.videoId, 'dQw4w9WgXcQ');
      expect(retry.language, 'en');
      expect(retry.source, 'official');
      expect(retry.timeline, [
        {'text': 'hello', 'start': 0, 'duration': 1000},
      ]);
    });

    test(
      'malformed youtube_upload payloads resolve to no retry (dropped)',
      () async {
        expect(
          SyncQueueJob.decode(
            _row(
              entityType: 'video',
              entityId: 'broken/en',
              action: 'update',
              payloadJson: jsonEncode({'kind': 'youtube_upload'}),
            ),
          ),
          isA<SyncVideoUpsert>(),
        );
        expect(
          await SyncQueueJob.decodeYoutubeUploadRetry(
            jsonEncode({'kind': 'youtube_upload'}),
          ),
          isNull,
        );
        expect(
          await SyncQueueJob.decodeYoutubeUploadRetry(
            jsonEncode({
              'kind': 'youtube_upload',
              'videoId': 'v',
              'language': 'en',
              'source': 'official',
              'timeline': <Object>[],
            }),
          ),
          isNull,
        );
        expect(
          await SyncQueueJob.decodeYoutubeUploadRetry(
            jsonEncode({
              'kind': 'youtube_upload',
              'videoId': 'v',
              'language': 'en',
              'source': 'official',
              'timeline': <Object>[
                {'text': 'a', 'start': 0, 'duration': 1},
                7,
              ],
            }),
          ),
          isNull,
        );
        expect(
          SyncQueueJob.decode(
            _row(
              entityType: 'video',
              entityId: 'broken/en',
              action: 'update',
              payloadJson: 'not json',
            ),
          ),
          isA<SyncVideoUpsert>(),
        );
        expect(await SyncQueueJob.decodeYoutubeUploadRetry('not json'), isNull);
      },
    );

    test(
      'plain video payloads skip the retry resolver without a JSON parse',
      () async {
        expect(await SyncQueueJob.decodeYoutubeUploadRetry(null), isNull);
        expect(
          await SyncQueueJob.decodeYoutubeUploadRetry(
            jsonEncode({'title': 'plain video snapshot'}),
          ),
          isNull,
        );
      },
    );

    test(
      'plain video payloads whose text mentions youtube_upload stay plain',
      () async {
        final payloadJson = jsonEncode(<String, dynamic>{
          'id': 'media-1',
          'provider': 'youtube',
          'title': 'how I uploaded to youtube_upload',
          'description': 'my youtube_upload workflow, part 2',
          'tags': <String>['youtube_upload', 'uploading'],
          'source': 'youtube_upload',
        });
        expect(
          await SyncQueueJob.decodeYoutubeUploadRetry(payloadJson),
          isNull,
        );
      },
    );

    test(
      'whitespace between the kind key and value still resolves as a retry',
      () async {
        final payloadJson = '''{
  "kind" : "youtube_upload",
  "videoId": "dQw4w9WgXcQ",
  "language": "en",
  "source": "official",
  "timeline": [
    {"text": "hello", "start": 0, "duration": 1000}
  ]
}''';
        final retry = await SyncQueueJob.decodeYoutubeUploadRetry(payloadJson);
        expect(retry, isNotNull);
        expect(retry!.videoId, 'dQw4w9WgXcQ');
        expect(retry.language, 'en');
      },
    );

    test(
      'delete wins over a youtube_upload payload (payload only rides upserts)',
      () {
        final job = SyncQueueJob.decode(
          _row(
            entityType: 'video',
            entityId: 'v-gone',
            action: 'delete',
            payloadJson: jsonEncode({
              'kind': 'youtube_upload',
              'videoId': 'v',
              'language': 'en',
              'source': 'official',
              'timeline': [
                {'text': 'hello', 'start': 0, 'duration': 1000},
              ],
            }),
          ),
        );
        expect(job, isA<SyncVideoDelete>());
      },
    );
  });

  group('SyncQueueJob.encode', () {
    test('upsert variants reproduce the pre-seam wire columns', () {
      expect(
        const SyncAudioUpsert(
          id: 'a1',
          action: SyncAction.create,
          payloadJson: '{"id":"a1"}',
        ).encode(),
        const SyncQueueJobWire(
          entityType: 'audio',
          entityId: 'a1',
          action: 'create',
          payloadJson: '{"id":"a1"}',
        ),
      );
      expect(
        const SyncVocabularyContextUpsert(
          id: 'vc1',
          action: SyncAction.update,
        ).encode(),
        const SyncQueueJobWire(
          entityType: 'vocabulary_context',
          entityId: 'vc1',
          action: 'update',
        ),
      );
    });

    test('every upsert variant encodes its own entity type', () {
      final wires = <SyncQueueJobWire>[
        const SyncAudioUpsert(id: 'x', action: SyncAction.create).encode(),
        const SyncVideoUpsert(id: 'x', action: SyncAction.create).encode(),
        const SyncRecordingUpsert(id: 'x', action: SyncAction.create).encode(),
        const SyncYoutubeSubscriptionUpsert(
          id: 'x',
          action: SyncAction.create,
        ).encode(),
        const SyncVocabularyItemUpsert(
          id: 'x',
          action: SyncAction.create,
        ).encode(),
        const SyncVocabularyContextUpsert(
          id: 'x',
          action: SyncAction.create,
        ).encode(),
      ];

      expect(wires.map((w) => w.entityType), <String>[
        'audio',
        'video',
        'recording',
        'youtube_subscription',
        'vocabulary_item',
        'vocabulary_context',
      ]);
      expect(wires.map((w) => w.entityId), everyElement('x'));
      expect(wires.map((w) => w.action), everyElement('create'));
    });

    test('delete variants emit a null payload', () {
      for (final wire in [
        const SyncAudioDelete(id: 'a1'),
        const SyncVideoDelete(id: 'v1'),
        const SyncRecordingDelete(id: 'r1'),
        const SyncYoutubeSubscriptionDelete(id: 'ch1'),
        const SyncVocabularyItemDelete(id: 'vi1'),
        const SyncVocabularyContextDelete(id: 'vc1'),
      ]) {
        final encoded = wire.encode();
        expect(encoded.action, 'delete', reason: wire.runtimeType.toString());
        expect(
          encoded.payloadJson,
          isNull,
          reason: wire.runtimeType.toString(),
        );
      }
    });

    test('every delete variant encodes its own entity type', () {
      final wires = <SyncQueueJobWire>[
        const SyncAudioDelete(id: 'x').encode(),
        const SyncVideoDelete(id: 'x').encode(),
        const SyncRecordingDelete(id: 'x').encode(),
        const SyncYoutubeSubscriptionDelete(id: 'x').encode(),
        const SyncVocabularyItemDelete(id: 'x').encode(),
        const SyncVocabularyContextDelete(id: 'x').encode(),
      ];

      expect(wires.map((w) => w.entityType), <String>[
        'audio',
        'video',
        'recording',
        'youtube_subscription',
        'vocabulary_item',
        'vocabulary_context',
      ]);
      expect(wires.map((w) => w.entityId), everyElement('x'));
      expect(wires.map((w) => w.action), everyElement('delete'));
      expect(wires.map((w) => w.payloadJson), everyElement(isNull));
    });

    test('upsert constructors reject delete actions (loud, not silent)', () {
      expect(
        () => SyncAudioUpsert(id: 'a1', action: SyncAction.delete),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
      'SyncYoutubeUploadRetry reproduces the #726 producer payload byte-for-byte',
      () {
        const timeline = [
          {'text': 'hello', 'start': 0, 'duration': 1000},
          {'text': 'world', 'start': 1000, 'duration': 1500},
        ];
        final encoded = const SyncYoutubeUploadRetry(
          videoId: 'dQw4w9WgXcQ',
          language: 'en',
          source: 'official',
          timeline: timeline,
        ).encode();
        expect(encoded.entityType, 'video');
        expect(encoded.entityId, 'dQw4w9WgXcQ/en');
        expect(encoded.action, 'update');
        expect(
          encoded.payloadJson,
          jsonEncode({
            'kind': 'youtube_upload',
            'videoId': 'dQw4w9WgXcQ',
            'language': 'en',
            'source': 'official',
            'timeline': timeline,
          }),
        );
      },
    );

    test('encode/decode round-trips the youtube_upload retry row', () async {
      const retry = SyncYoutubeUploadRetry(
        videoId: 'dQw4w9WgXcQ',
        language: 'en',
        source: 'official',
        timeline: [
          {'text': 'hello', 'start': 0, 'duration': 1000},
        ],
      );
      final wire = retry.encode();
      final roundTripped = await SyncQueueJob.decodeYoutubeUploadRetry(
        wire.payloadJson,
      );
      expect(roundTripped, isNotNull);
      expect(roundTripped!.videoId, retry.videoId);
      expect(roundTripped.language, retry.language);
      expect(roundTripped.source, retry.source);
      expect(roundTripped.timeline, retry.timeline);
    });

    test('encode is byte-stable: same content → same bytes, decode → encode '
        'reproduces them (issue #749)', () async {
      const retry = SyncYoutubeUploadRetry(
        videoId: 'dQw4w9WgXcQ',
        language: 'en',
        source: 'official',
        timeline: [
          {'text': 'hello', 'start': 0, 'duration': 1000},
          {'text': 'world', 'start': 1000, 'duration': 1500},
        ],
      );
      final original = retry.encode().payloadJson;

      final rebuilt = const SyncYoutubeUploadRetry(
        videoId: 'dQw4w9WgXcQ',
        language: 'en',
        source: 'official',
        timeline: [
          {'text': 'hello', 'start': 0, 'duration': 1000},
          {'text': 'world', 'start': 1000, 'duration': 1500},
        ],
      ).encode().payloadJson;
      expect(rebuilt, original);

      final decoded = await SyncQueueJob.decodeYoutubeUploadRetry(original);
      expect(decoded, isNotNull);
      expect(decoded!.encode().payloadJson, original);
    });
  });

  group('SyncYoutubeUploadRetry.processRetry (issue #749)', () {
    const retry = SyncYoutubeUploadRetry(
      videoId: 'dQw4w9WgXcQ',
      language: 'en',
      source: 'official',
      timeline: [
        {'text': 'hello', 'start': 0, 'duration': 1000},
      ],
    );

    test('passes the stored row payload through to the race guard', () async {
      final stored = retry.encode().payloadJson;
      var removedId = -1;
      String? removedPayload;

      await retry.processRetry(
        rowId: 7,
        storedPayloadJson: stored,
        upload: Future<bool>.value(true),
        removeByIdIfPayload: (id, expectedPayloadJson) async {
          removedId = id;
          removedPayload = expectedPayloadJson;
        },
      );

      expect(removedId, 7);
      expect(removedPayload, stored);
    });

    test(
      'race guard receives the exact stored bytes, not a re-encode',
      () async {
        const stored =
            '{"kind":"youtube_upload","videoId":"legacy","language":"en",'
            '"source":"official","timeline":[{"text":"old order"}]}';
        var removedPayload = '';

        await retry.processRetry(
          rowId: 7,
          storedPayloadJson: stored,
          upload: Future<bool>.value(true),
          removeByIdIfPayload: (id, expectedPayloadJson) async {
            removedPayload = expectedPayloadJson;
          },
        );

        expect(removedPayload, stored);
        expect(removedPayload, isNot(retry.encode().payloadJson));
      },
    );

    test(
      'upload returning false throws and never reaches the remove',
      () async {
        var removed = false;

        await expectLater(
          retry.processRetry(
            rowId: 7,
            storedPayloadJson: retry.encode().payloadJson,
            upload: Future<bool>.value(false),
            removeByIdIfPayload: (id, expectedPayloadJson) async {
              removed = true;
            },
          ),
          throwsA(isA<StateError>()),
        );
        expect(removed, isFalse);
      },
    );

    test(
      'missing stored payload throws and never reaches the remove',
      () async {
        var removed = false;

        await expectLater(
          retry.processRetry(
            rowId: 7,
            storedPayloadJson: null,
            upload: Future<bool>.value(true),
            removeByIdIfPayload: (id, expectedPayloadJson) async {
              removed = true;
            },
          ),
          throwsA(isA<StateError>()),
        );
        expect(removed, isFalse);
      },
    );
  });

  group('SyncQueueJob.deleteFor', () {
    test('builds a null-payload delete job for every entity type', () {
      final cases = <SyncEntityType, Matcher>{
        SyncEntityType.audio: isA<SyncAudioDelete>(),
        SyncEntityType.video: isA<SyncVideoDelete>(),
        SyncEntityType.recording: isA<SyncRecordingDelete>(),
        SyncEntityType.youtubeSubscription:
            isA<SyncYoutubeSubscriptionDelete>(),
        SyncEntityType.vocabularyItem: isA<SyncVocabularyItemDelete>(),
        SyncEntityType.vocabularyContext: isA<SyncVocabularyContextDelete>(),
      };
      cases.forEach((type, matcher) {
        final job = SyncQueueJob.deleteFor(type, 'entity-1');
        expect(job, matcher, reason: type.name);
        expect(job.encode().payloadJson, isNull, reason: type.name);
        expect(job.encode().action, 'delete', reason: type.name);
        expect(job.encode().entityId, 'entity-1', reason: type.name);
      });
    });

    test('decode builds the same delete job as deleteFor', () {
      for (final type in SyncEntityType.values) {
        final decoded = SyncQueueJob.decode(
          _row(
            entityType: type.wireName,
            entityId: 'entity-1',
            action: SyncAction.delete.wireName,
          ),
        );
        final built = SyncQueueJob.deleteFor(type, 'entity-1');

        expect(decoded, isA<SyncDeleteJob>(), reason: type.name);
        final deleteJob = decoded! as SyncDeleteJob;
        expect(deleteJob.id, 'entity-1', reason: type.name);
        expect(deleteJob.runtimeType, built.runtimeType, reason: type.name);
        expect(deleteJob.encode(), built.encode(), reason: type.name);
      }
    });
  });

  group('SyncQueueJob.snapshotUpsert (absorbed enqueuePendingSync)', () {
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
        await SyncQueueJob.snapshotUpsert(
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

        final job = await SyncQueueJob.snapshotUpsert(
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

      final job = await SyncQueueJob.snapshotUpsert(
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
