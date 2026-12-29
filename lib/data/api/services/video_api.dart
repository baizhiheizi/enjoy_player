/// Video endpoints (ported from `@enjoy/api` video service).
library;

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

class VideoApi extends RestApi {
  VideoApi(super.client);

  static const _minePath = '/api/v1/mine/videos';

  Future<List<JsonMap>> videos({
    String? provider,
    int? limit,
    int? page,
    String? sort,
    String? direction,
    bool? includeDeleted,
    String? updatedAfter,
  }) => listResource(_minePath, {
    'provider': provider,
    'limit': limit,
    'page': page,
    'sort': sort,
    'direction': direction,
    'includeDeleted': includeDeleted,
    'updatedAfter': updatedAfter,
  });

  Future<JsonMap> video(String id) => client.getJson('$_minePath/$id');

  Future<JsonMap> uploadVideo(JsonMap video) =>
      client.postJson(_minePath, body: {'video': video});

  Future<JsonMap> deleteVideo(String id) => client.deleteJson('$_minePath/$id');
}
