import 'dart:convert';
import 'dart:math' as math;

import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_http_client.dart';
import 'package:http/http.dart' as http;

/// Lists models from an OpenAI-compatible `GET /models` endpoint.
Future<List<String>> fetchOpenAiCompatibleModels({
  required String baseUrl,
  required String apiKey,
  http.Client? client,
  Duration timeout = kRestRequestTimeout,
  int maxRetries = kDefaultGetMaxRetries,
  HttpCancelToken? cancelToken,
  RetryDelayFn? retryDelay,
  math.Random? random,
}) async {
  final uri = guardByokBaseUrl(
    baseUrl: baseUrl,
    path: 'models',
    purpose: 'model fetch',
  );

  final httpClient = client ?? http.Client();
  try {
    final response = await sendGetWithRetry(
      client: httpClient,
      uri: uri,
      headers: byokBearerHeaders(apiKey: apiKey),
      timeout: timeout,
      maxRetries: maxRetries,
      cancelToken: cancelToken,
      retryDelay: retryDelay,
      random: random,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throwByokHttpError(
        purpose: 'Failed to fetch models',
        statusCode: response.statusCode,
        body: response.body,
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final data = decoded['data'];
    if (data is! List) return const [];

    final ids =
        data
            .map((row) => (row as Map)['id']?.toString())
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toList()
          ..sort();
    return ids;
  } finally {
    if (client == null) {
      httpClient.close();
    }
  }
}
