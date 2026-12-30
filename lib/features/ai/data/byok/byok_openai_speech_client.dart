import 'dart:async' show TimeoutException;
import 'dart:convert';
import 'dart:typed_data';

import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_http_client.dart';
import 'package:http/http.dart' as http;

/// OpenAI-compatible `POST /audio/speech` with user credentials.
Future<Uint8List> postOpenAiSpeech({
  required String baseUrl,
  required String apiKey,
  required String model,
  required String input,
  String voice = 'alloy',
  http.Client? client,
  Duration timeout = kRestRequestTimeout,
  HttpCancelToken? cancelToken,
}) async {
  final uri = guardByokBaseUrl(
    baseUrl: baseUrl,
    path: 'audio/speech',
    purpose: 'OpenAI speech synthesis',
  );
  final httpClient = client ?? http.Client();
  final abort = createAttemptAbort(cancelToken: cancelToken);
  final request =
      http.AbortableRequest('POST', uri, abortTrigger: abort.trigger)
        ..headers.addAll({
          ...byokBearerHeaders(apiKey: apiKey, accept: 'audio/mpeg'),
          'Content-Type': 'application/json',
        })
        ..body = jsonEncode(<String, Object>{
          'model': model,
          'input': input,
          'voice': voice,
        });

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
          'Speech synthesis body timed out after ${timeout.inMilliseconds}ms',
          timeout,
        );
      },
    );
    final response = http.Response.bytes(
      bodyBytes,
      streamed.statusCode,
      headers: streamed.headers,
      request: request,
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return Uint8List.fromList(response.bodyBytes);
    }

    throwByokHttpError(
      purpose: 'Speech synthesis',
      statusCode: response.statusCode,
      body: response.body,
    );
  } finally {
    abort.dispose();
    if (client == null) {
      httpClient.close();
    }
  }
}
