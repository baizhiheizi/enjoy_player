/// `/api/v1/mine/speech_dna` REST service for pronunciation checkups.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

class SpeechDnaApi extends RestApi {
  SpeechDnaApi(super.client);

  static const _path = '/api/v1/mine/speech_dna';

  Future<JsonMap> overview({String language = 'en-US'}) =>
      client.getJson(_path, queryParameters: {'language': language});

  Future<JsonMap> createRound({String language = 'en-US'}) =>
      client.postJson('$_path/rounds', body: {'language': language});

  Future<JsonMap> updateRound(
    String id, {
    List<JsonMap>? drillsJson,
    num? retestScore,
    String? retestRecordingId,
    String? status,
  }) => client.patchJson(
    '$_path/rounds/${Uri.encodeComponent(id)}',
    body: {
      if (drillsJson != null) 'drillsJson': drillsJson,
      if (retestScore != null) 'retestScore': retestScore,
      if (retestRecordingId != null) 'retestRecordingId': retestRecordingId,
      if (status != null) 'status': status,
    },
  );

  Future<JsonMap> ingest({
    required String language,
    required List<JsonMap> items,
  }) => client.postJson(
    '$_path/ingest',
    body: {'language': language, 'items': items},
  );
}
