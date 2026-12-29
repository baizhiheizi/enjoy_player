/// `POST /api/v1/ai/audio/transcriptions` (short-clip + long-form ASR).
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/data/api/rest_api.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_models.dart';

class AsrApi extends RestApi {
  AsrApi(super.client);

  static const _path = '/api/v1/ai/audio/transcriptions';

  /// Short-clip Whisper path (`multipart/form-data`).
  Future<JsonMap> transcribe({
    List<int>? audioBytes,
    String? audioPath,
    required String filename,
    String? model,
    String? language,
    String? prompt,
    String responseFormat = 'json',
    double? durationSeconds,
  }) {
    final fields = <String, String>{
      'response_format': responseFormat,
      if (model != null && model.isNotEmpty) 'model': model,
      if (language != null && language.isNotEmpty) 'language': language,
      if (prompt != null && prompt.isNotEmpty) 'prompt': prompt,
      if (durationSeconds != null) 'duration_seconds': '$durationSeconds',
    };
    return client.postMultipartJson(
      _path,
      fileFieldName: 'file',
      fileBytes: audioBytes,
      filePath: audioPath,
      fileFilename: filename,
      fields: fields,
    );
  }

  /// Long-form Deepgram job submit (`application/json`).
  Future<AsrLongFormJob> submitLongForm({
    required String mediaReference,
    required double durationSeconds,
    required String idempotencyKey,
    String? language,
    String? source,
  }) async {
    final map = await client.postJson(
      _path,
      body: {
        'mediaReference': mediaReference,
        'durationSeconds': durationSeconds,
        'idempotencyKey': idempotencyKey,
        if (language != null && language.isNotEmpty) 'language': language,
        if (source != null && source.isNotEmpty) 'source': source,
      },
    );
    return AsrLongFormJob.fromJson(map);
  }

  /// Poll long-form job status.
  Future<AsrLongFormJob> getTranscriptionJob(String jobId) async {
    final map = await client.getJson('$_path/$jobId');
    return AsrLongFormJob.fromJson(map);
  }
}
