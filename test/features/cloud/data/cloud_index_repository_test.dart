import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/features/cloud/data/cloud_index_repository.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

final _dummyClient = ApiClient(
  httpClient: http.Client(),
  getBaseUrl: () async => 'http://localhost',
  getAccessToken: () async => null,
);

class _FakeAudioApi extends AudioApi {
  _FakeAudioApi(this._rows) : super(_dummyClient);

  final List<Map<String, dynamic>> _rows;

  @override
  Future<List<Map<String, dynamic>>> audios({
    String? provider,
    int? limit,
    int? page,
    String? sort,
    String? direction,
    String? updatedAfter,
  }) async {
    return _rows;
  }
}

class _FakeVideoApi extends VideoApi {
  _FakeVideoApi(this._rows) : super(_dummyClient);

  final List<Map<String, dynamic>> _rows;

  @override
  Future<List<Map<String, dynamic>>> videos({
    String? provider,
    int? limit,
    int? page,
    String? sort,
    String? direction,
    bool? includeDeleted,
    String? updatedAfter,
  }) async {
    return _rows;
  }
}

Map<String, dynamic> _audioJson(
  String id, {
  String? createdAt,
  String? updatedAt,
  String? deletedAt,
}) => {
  'id': id,
  'aid': 'aid_$id',
  'provider': 'local',
  'title': 'Audio $id',
  'duration': 120,
  'updatedAt': updatedAt ?? '2026-01-01T00:00:00.000Z',
  'createdAt': createdAt ?? '2026-01-01T00:00:00.000Z',
  'deletedAt': ?deletedAt,
};

Map<String, dynamic> _videoJson(
  String id, {
  String? createdAt,
  String? updatedAt,
  String? deletedAt,
}) => {
  'id': id,
  'vid': 'vid_$id',
  'provider': 'youtube',
  'title': 'Video $id',
  'duration': 360,
  'updatedAt': updatedAt ?? '2026-01-01T00:00:00.000Z',
  'createdAt': createdAt ?? '2026-01-01T00:00:00.000Z',
  'deletedAt': ?deletedAt,
};

void main() {
  group('CloudIndexRepository.fetchAudios', () {
    test('maps audio rows including timestamps to RemoteLibraryItem', () async {
      final repo = CloudIndexRepository(
        audioApi: _FakeAudioApi(<Map<String, dynamic>>[
          _audioJson(
            'a1',
            createdAt: '2026-02-01T10:00:00.000Z',
            updatedAt: '2026-02-02T12:00:00.000Z',
          ),
        ]),
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[]),
      );

      final items = await repo.fetchAudios();
      expect(items, hasLength(1));
      expect(items.first.id, 'a1');
      expect(items.first.isVideo, isFalse);
      expect(items.first.title, 'Audio a1');
      expect(items.first.durationSeconds, 120);
      expect(items.first.provider, 'local');
      expect(items.first.rawJson['id'], 'a1');
      expect(items.first.createdAt, DateTime.parse('2026-02-01T10:00:00.000Z'));
      expect(items.first.updatedAt, DateTime.parse('2026-02-02T12:00:00.000Z'));
    });

    test('passes default newestFirst sort and page=1 to audio API', () async {
      ({int? limit, int? page, String? sort, String? direction})? captured;
      final fake = _CapturingAudioApi((args) => captured = args);
      final repo = CloudIndexRepository(
        audioApi: fake,
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[]),
      );

      await repo.fetchAudios();
      expect(captured, (
        limit: 200,
        page: 1,
        sort: 'updated_at',
        direction: 'desc',
      ));
    });

    test('forwards custom page and sort order to audio API', () async {
      ({int? limit, int? page, String? sort, String? direction})? captured;
      final fake = _CapturingAudioApi((args) => captured = args);
      final repo = CloudIndexRepository(
        audioApi: fake,
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[]),
      );

      await repo.fetchAudios(page: 3, sortOrder: CloudSortOrder.titleAsc);
      expect(captured, (limit: 200, page: 3, sort: 'title', direction: 'asc'));
    });

    test('returns empty list when no audios', () async {
      final repo = CloudIndexRepository(
        audioApi: _FakeAudioApi(<Map<String, dynamic>>[]),
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[]),
      );
      expect(await repo.fetchAudios(), isEmpty);
    });

    test('pageSize is 200', () {
      expect(CloudIndexRepository.pageSize, 200);
    });
  });

  group('CloudIndexRepository.fetchVideos', () {
    test('maps video rows including timestamps to RemoteLibraryItem', () async {
      final repo = CloudIndexRepository(
        audioApi: _FakeAudioApi(<Map<String, dynamic>>[]),
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[
          _videoJson(
            'v1',
            createdAt: '2026-03-01T08:00:00.000Z',
            updatedAt: '2026-03-02T09:00:00.000Z',
          ),
        ]),
      );

      final items = await repo.fetchVideos();
      expect(items, hasLength(1));
      expect(items.first.id, 'v1');
      expect(items.first.isVideo, isTrue);
      expect(items.first.title, 'Video v1');
      expect(items.first.durationSeconds, 360);
      expect(items.first.provider, 'youtube');
      expect(items.first.createdAt, DateTime.parse('2026-03-01T08:00:00.000Z'));
      expect(items.first.updatedAt, DateTime.parse('2026-03-02T09:00:00.000Z'));
    });

    test(
      'passes default newestFirst sort, page=1, and includeDeleted=false to video API',
      () async {
        ({
          int? limit,
          int? page,
          String? sort,
          String? direction,
          bool? includeDeleted,
        })?
        captured;
        final fake = _CapturingVideoApi((args) => captured = args);
        final repo = CloudIndexRepository(
          audioApi: _FakeAudioApi(<Map<String, dynamic>>[]),
          videoApi: fake,
        );

        await repo.fetchVideos();
        expect(captured, (
          limit: 200,
          page: 1,
          sort: 'updated_at',
          direction: 'desc',
          includeDeleted: false,
        ));
      },
    );

    test('forwards custom page and sort order to video API', () async {
      ({
        int? limit,
        int? page,
        String? sort,
        String? direction,
        bool? includeDeleted,
      })?
      captured;
      final fake = _CapturingVideoApi((args) => captured = args);
      final repo = CloudIndexRepository(
        audioApi: _FakeAudioApi(<Map<String, dynamic>>[]),
        videoApi: fake,
      );

      await repo.fetchVideos(page: 2, sortOrder: CloudSortOrder.titleDesc);
      expect(captured, (
        limit: 200,
        page: 2,
        sort: 'title',
        direction: 'desc',
        includeDeleted: false,
      ));
    });

    test('filters out soft-deleted tombstones from video responses', () async {
      final repo = CloudIndexRepository(
        audioApi: _FakeAudioApi(<Map<String, dynamic>>[]),
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[
          _videoJson('active-1'),
          _videoJson('deleted-1', deletedAt: '2026-03-03T10:00:00.000Z'),
          _videoJson('empty-deleted', deletedAt: '   '),
        ]),
      );

      final items = await repo.fetchVideos();
      expect(items.map((e) => e.id).toList(), ['active-1', 'empty-deleted']);
    });

    test('returns empty list when no videos', () async {
      final repo = CloudIndexRepository(
        audioApi: _FakeAudioApi(<Map<String, dynamic>>[]),
        videoApi: _FakeVideoApi(<Map<String, dynamic>>[]),
      );
      expect(await repo.fetchVideos(), isEmpty);
    });
  });
}

class _CapturingAudioApi extends AudioApi {
  _CapturingAudioApi(this._onCall) : super(_dummyClient);

  final void Function(
    ({int? limit, int? page, String? sort, String? direction}),
  )
  _onCall;

  @override
  Future<List<Map<String, dynamic>>> audios({
    String? provider,
    int? limit,
    int? page,
    String? sort,
    String? direction,
    String? updatedAfter,
  }) async {
    _onCall((limit: limit, page: page, sort: sort, direction: direction));
    return const <Map<String, dynamic>>[];
  }
}

class _CapturingVideoApi extends VideoApi {
  _CapturingVideoApi(this._onCall) : super(_dummyClient);

  final void Function(
    ({
      int? limit,
      int? page,
      String? sort,
      String? direction,
      bool? includeDeleted,
    }),
  )
  _onCall;

  @override
  Future<List<Map<String, dynamic>>> videos({
    String? provider,
    int? limit,
    int? page,
    String? sort,
    String? direction,
    bool? includeDeleted,
    String? updatedAfter,
  }) async {
    _onCall((
      limit: limit,
      page: page,
      sort: sort,
      direction: direction,
      includeDeleted: includeDeleted,
    ));
    return const <Map<String, dynamic>>[];
  }
}
