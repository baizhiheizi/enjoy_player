/// `/api/v1/mine/craft_entries` client for sync, edit, delete, and synthesis.
library;

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

class CraftEntriesApi extends RestApi {
  CraftEntriesApi(super.client);

  static const _path = '/api/v1/mine/craft_entries';

  Future<List<JsonMap>> list({
    int? limit,
    String? updatedAfter,
    bool includeDeleted = true,
  }) => listResource(_path, {
    'limit': limit,
    'updatedAfter': updatedAfter,
    if (includeDeleted) 'includeDeleted': 'true',
  });

  Future<JsonMap> get(String id) => client.getJson('$_path/$id');

  Future<JsonMap> update(String id, JsonMap craftEntry) =>
      client.patchJson('$_path/$id', body: {'craftEntry': craftEntry});

  Future<JsonMap> delete(String id) => client.deleteJson('$_path/$id');

  Future<JsonMap> synthesize(
    String id, {
    required String variant,
    String? voice,
    double speed = 1.0,
  }) => client.postJson(
    '$_path/$id/synthesize',
    body: {
      'variant': variant,
      if (voice != null && voice.isNotEmpty) 'voice': voice,
      'speed': speed,
    },
  );
}
