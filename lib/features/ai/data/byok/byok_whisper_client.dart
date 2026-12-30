import 'dart:async' show TimeoutException;
import 'dart:convert';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_http_client.dart';
import 'package:http/http.dart' as http;

/// OpenAI-compatible Whisper `POST /audio/transcriptions` with user credentials.
Future<Map<String, dynamic>> postWhisperTranscription({
  required String baseUrl,
  required String apiKey,
  List<int>? audioBytes,
  String? audioPath,
  required String filename,
  String? model,
  String? language,
  String? prompt,
  String responseFormat = 'json',
  http.Client? client,
  Duration timeout = kUploadRequestTimeout,
  HttpCancelToken? cancelToken,
}) async {
  final uri = guardByokBaseUrl(
    baseUrl: baseUrl,
    path: 'audio/transcriptions',
    purpose: 'Whisper transcription',
  );

  final abort = createAttemptAbort(cancelToken: cancelToken);
  final request = http.AbortableMultipartRequest(
    'POST',
    uri,
    abortTrigger: abort.trigger,
  );
  request.headers.addAll(byokBearerHeaders(apiKey: apiKey));
  if (audioPath != null && audioPath.isNotEmpty) {
    request.files.add(
      await http.MultipartFile.fromPath('file', audioPath, filename: filename),
    );
  } else {
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        audioBytes ?? const [],
        filename: filename,
      ),
    );
  }

  final fields = <String, String>{
    'response_format': responseFormat,
    if (model != null && model.isNotEmpty) 'model': model,
    if (language != null && language.isNotEmpty) 'language': language,
    if (prompt != null && prompt.isNotEmpty) 'prompt': prompt,
  };
  request.fields.addAll(fields);

  final httpClient = client ?? http.Client();
  try {
    final streamed = await sendWithTimeout(
      httpClient,
      request,
      timeout: timeout,
      onTimeoutAbort: abort.abort,
      cancelToken: cancelToken,
    );
    final bodyBytes = await streamed.stream.toBytes().timeout(
      timeout,
      onTimeout: () {
        abort.abort();
        throw TimeoutException(
          'Whisper response body timed out after ${timeout.inMilliseconds}ms',
          timeout,
        );
      },
    );
    final body = utf8.decode(bodyBytes);

    if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
      if (responseFormat == 'text') {
        return {'text': body.trim()};
      }
      final decoded = await decodeJsonGated(body);
      if (decoded is! Map) {
        throw ApiException(
          message: 'Expected JSON object from Whisper',
          statusCode: streamed.statusCode,
        );
      }
      return Map<String, dynamic>.from(
        decoded.map((k, v) => MapEntry(k.toString(), v)),
      );
    }

    throwByokHttpError(
      purpose: 'Whisper transcription',
      statusCode: streamed.statusCode,
      body: body,
    );
  } finally {
    abort.dispose();
    if (client == null) {
      httpClient.close();
    }
  }
}
