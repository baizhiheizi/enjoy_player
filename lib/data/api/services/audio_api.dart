/// `/api/v1/mine/audios` (ported from `@enjoy/api` audio service).
library;

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

class AudioApi extends RestApi {
  AudioApi(super.client);

  static const _path = '/api/v1/mine/audios';

  Future<List<JsonMap>> audios({
    String? provider,
    int? limit,
    int? page,
    String? sort,
    String? direction,
    String? updatedAfter,
  }) => listResource(_path, {
    'provider': provider,
    'limit': limit,
    'page': page,
    'sort': sort,
    'direction': direction,
    'updatedAfter': updatedAfter,
  });

  Future<JsonMap> audio(String id) => client.getJson('$_path/$id');

  Future<JsonMap> uploadAudio(JsonMap audio) =>
      client.postJson(_path, body: {'audio': audio});

  Future<JsonMap> deleteAudio(String id) => client.deleteJson('$_path/$id');
}
