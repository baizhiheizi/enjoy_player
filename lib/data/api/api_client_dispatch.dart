part of 'api_client.dart';

const int _kIsolateJsonEncodeByteEstimateThreshold = 16 * 1024;
const int _kIsolateJsonEstimateMaxDepth = 16;

final JsonUtf8Encoder _jsonUtf8Encoder = JsonUtf8Encoder();

List<int> _encodeSnakeJsonBody(Object? body) =>
    _jsonUtf8Encoder.convert(convertKeysToSnake(body));

int _estimateJsonBytes(Object? value, int budget, {int depth = 0}) {
  if (budget <= 0) return 0;
  if (value == null || value is bool || value is num) return 8;
  if (value is String) return value.length + 2;
  if (depth >= _kIsolateJsonEstimateMaxDepth) return 64;
  if (value is List) {
    var total = 2 + value.length;
    for (final item in value) {
      total += _estimateJsonBytes(item, budget - total, depth: depth + 1);
      if (total > budget) return total;
    }
    return total;
  }
  if (value is Map) {
    var total = 2 + value.length * 4;
    for (final entry in value.entries) {
      final k = entry.key;
      total += (k is String ? k.length : 12) + 4;
      total += _estimateJsonBytes(
        entry.value,
        budget - total,
        depth: depth + 1,
      );
      if (total > budget) return total;
    }
    return total;
  }
  return 32;
}

bool _shouldEncodeJsonInIsolate(Object? body) =>
    _estimateJsonBytes(body, _kIsolateJsonEncodeByteEstimateThreshold) >
    _kIsolateJsonEncodeByteEstimateThreshold;

@visibleForTesting
bool shouldEncodeJsonInIsolateForTest(Object? body) =>
    _shouldEncodeJsonInIsolate(body);

mixin _ApiClientDispatch on _ApiClientDecoding {
  http.Client get _client;
  GetBaseUrl get getBaseUrl;
  GetAccessToken get getAccessToken;
  RefreshAccessToken? get refreshAccessToken;
  GetSessionGeneration? get getSessionGeneration;
  Duration get requestTimeout;
  Duration get uploadTimeout;
  Duration get sseIdleTimeout;
  int get maxRetries;
  RetryDelayFn? get retryDelay;
  math.Random? get random;
  HttpCancelToken? get defaultCancelToken;
  InFlightOp<bool> get _refreshFlight;

  /// Resolves a relative API [path] against the configured base URL.
  Future<Uri> _resolveApiUrl(String path) async {
    final base = trimTrailingSlashes(await getBaseUrl());
    final uriBase = Uri.parse(base);
    final pathUri = Uri.parse(path);
    return uriBase.resolveUri(pathUri);
  }

  /// Coalesces concurrent 401 refresh attempts on this client instance.
  Future<bool> _refreshOnce() {
    final refresh = refreshAccessToken;
    if (refresh == null) return Future<bool>.value(false);
    return _refreshFlight.run((_) => refresh());
  }

  int? _captureSessionGeneration() => getSessionGeneration?.call();

  bool _isSessionChanged(int? originGeneration) =>
      originGeneration != null &&
      getSessionGeneration?.call() != originGeneration;

  void _throwIfSessionChanged(int? originGeneration) {
    if (_isSessionChanged(originGeneration)) {
      throw const ApiException(message: 'Session changed', statusCode: 401);
    }
  }

  void _throwIfCancelled(HttpCancelToken? cancelToken, [Uri? uri]) {
    cancelToken?.throwIfCancelled(uri);
    defaultCancelToken?.throwIfCancelled(uri);
  }

  /// Returns a bearer token to attach to the outgoing request, or `null`
  /// when auth is disabled / not required for this call.
  ///
  /// When the cached token is missing or empty, attempts a single
  /// [refreshAccessToken] and re-reads the token. If no usable token is
  /// available after that, throws [ApiException] with status 401.
  Future<String?> _ensureAuthenticated(
    bool requireAuth, {
    int? originGeneration,
    HttpCancelToken? cancelToken,
    Uri? uri,
  }) async {
    _throwIfCancelled(cancelToken, uri);
    if (!requireAuth) return null;

    final token = await getAccessToken();
    _throwIfCancelled(cancelToken, uri);
    _throwIfSessionChanged(originGeneration);
    if (token != null && token.isNotEmpty) return token;

    if (refreshAccessToken != null) {
      final ok = await _refreshOnce();
      _throwIfCancelled(cancelToken, uri);
      _throwIfSessionChanged(originGeneration);
      if (ok) {
        final newToken = await getAccessToken();
        _throwIfCancelled(cancelToken, uri);
        _throwIfSessionChanged(originGeneration);
        if (newToken != null && newToken.isNotEmpty) return newToken;
      }
    }

    throw const ApiException(message: 'Not authenticated', statusCode: 401);
  }

  Future<JsonMap> _sendMapWithOptionalRefresh({
    required String method,
    required String path,
    Map<String, String>? queryParameters,
    JsonMap? body,
    required bool requireAuth,
    bool allowEmptyBody = false,
    bool allowRefreshRetry = true,
    HttpCancelToken? cancelToken,
    int? originGeneration,
  }) async {
    final sessionGen = originGeneration ?? _captureSessionGeneration();
    _throwIfCancelled(cancelToken);
    final response = await _dispatch(
      method: method,
      path: path,
      queryParameters: queryParameters,
      body: body,
      requireAuth: requireAuth,
      cancelToken: cancelToken,
      originGeneration: sessionGen,
    );

    if (response.statusCode == 401 &&
        requireAuth &&
        allowRefreshRetry &&
        refreshAccessToken != null) {
      // Reject stale 401s before refreshing or replaying under a new account.
      _throwIfSessionChanged(sessionGen);
      final refreshed = await _refreshOnce();
      _throwIfSessionChanged(sessionGen);
      if (refreshed) {
        return _sendMapWithOptionalRefresh(
          method: method,
          path: path,
          queryParameters: queryParameters,
          body: body,
          requireAuth: requireAuth,
          allowEmptyBody: allowEmptyBody,
          allowRefreshRetry: false,
          cancelToken: cancelToken,
          originGeneration: sessionGen,
        );
      }
    }

    return _decodeMapResponse(response, allowEmptyBody: allowEmptyBody);
  }

  Future<List<JsonMap>> _sendList({
    required String method,
    required String path,
    Map<String, String>? queryParameters,
    JsonMap? body,
    required bool requireAuth,
    bool allowRefreshRetry = true,
    HttpCancelToken? cancelToken,
    int? originGeneration,
  }) async {
    final sessionGen = originGeneration ?? _captureSessionGeneration();
    _throwIfCancelled(cancelToken);
    final response = await _dispatch(
      method: method,
      path: path,
      queryParameters: queryParameters,
      body: body,
      requireAuth: requireAuth,
      cancelToken: cancelToken,
      originGeneration: sessionGen,
    );

    if (response.statusCode == 401 &&
        requireAuth &&
        allowRefreshRetry &&
        refreshAccessToken != null) {
      _throwIfSessionChanged(sessionGen);
      final refreshed = await _refreshOnce();
      _throwIfSessionChanged(sessionGen);
      if (refreshed) {
        return _sendList(
          method: method,
          path: path,
          queryParameters: queryParameters,
          body: body,
          requireAuth: requireAuth,
          allowRefreshRetry: false,
          cancelToken: cancelToken,
          originGeneration: sessionGen,
        );
      }
    }

    return _decodeListResponse(response);
  }

  Future<http.Response> _dispatch({
    required String method,
    required String path,
    Map<String, String>? queryParameters,
    JsonMap? body,
    required bool requireAuth,
    HttpCancelToken? cancelToken,
    int? originGeneration,
  }) async {
    final merged = await _resolveApiUrl(path);
    final uri = queryParameters == null || queryParameters.isEmpty
        ? merged
        : merged.replace(queryParameters: _snakeCaseQuery(queryParameters));

    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json; charset=UTF-8',
    };

    final bearer = await _ensureAuthenticated(
      requireAuth,
      originGeneration: originGeneration,
      cancelToken: cancelToken,
      uri: uri,
    );
    if (bearer != null) {
      headers['Authorization'] = 'Bearer $bearer';
    }

    final bodyBytes = body == null ? null : await _encodeJsonBodyGated(body);

    final loggedUri = _formatUriForLog(uri);
    final sw = Stopwatch()..start();
    _apiHttpTrace('HTTP → $method $loggedUri');

    try {
      final http.Response response;
      switch (method) {
        case 'GET':
          response = await sendGetWithRetry(
            client: _client,
            uri: uri,
            headers: headers,
            timeout: requestTimeout,
            maxRetries: maxRetries,
            cancelToken: cancelToken,
            parentToken: defaultCancelToken,
            retryDelay: retryDelay,
            random: random,
          );
        case 'POST':
        case 'PATCH':
        case 'PUT':
        case 'DELETE':
          response = await _sendSingleRequest(
            method: method,
            uri: uri,
            headers: headers,
            bodyBytes: bodyBytes,
            timeout: requestTimeout,
            cancelToken: cancelToken,
          );
        default:
          throw ApiException(message: 'Unsupported method $method');
      }
      sw.stop();
      _apiHttpTrace(
        'HTTP ← $method $loggedUri ${response.statusCode} '
        '${sw.elapsedMilliseconds}ms len=${response.bodyBytes.length}',
      );
      return response;
    } catch (e, st) {
      sw.stop();
      _log.warning(
        'HTTP ✗ $method $loggedUri after ${sw.elapsedMilliseconds}ms: '
        '${_safeHttpErrorLabel(e)}',
        _safeHttpErrorObject(e),
        st,
      );
      rethrow;
    }
  }

  Future<http.Response> _sendSingleRequest({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    List<int>? bodyBytes,
    required Duration timeout,
    HttpCancelToken? cancelToken,
  }) async {
    final abort = createAttemptAbort(
      cancelToken: cancelToken,
      parentToken: defaultCancelToken,
    );
    final request = http.AbortableRequest(
      method,
      uri,
      abortTrigger: abort.trigger,
    )..headers.addAll(headers);
    if (bodyBytes != null) {
      request.bodyBytes = bodyBytes;
    }
    try {
      final streamed = await sendWithTimeout(
        _client,
        request,
        timeout: timeout,
        onTimeoutAbort: abort.abort,
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      final bytes = await streamed.stream.toBytes().timeout(
        timeout,
        onTimeout: () {
          abort.abort();
          throw TimeoutException(
            'HTTP response body timed out after ${timeout.inMilliseconds}ms',
            timeout,
          );
        },
      );
      return http.Response.bytes(
        bytes,
        streamed.statusCode,
        headers: streamed.headers,
        request: request,
      );
    } finally {
      abort.dispose();
    }
  }

  Future<List<int>> _encodeJsonBodyGated(Object? body) {
    if (_shouldEncodeJsonInIsolate(body)) {
      return Isolate.run(() => _encodeSnakeJsonBody(body));
    }
    return Future<List<int>>.value(_encodeSnakeJsonBody(body));
  }

  Map<String, String> _snakeCaseQuery(Map<String, String> query) {
    final out = <String, String>{};
    query.forEach((k, v) {
      out[camelToSnakeToken(k)] = v;
    });
    return out;
  }
}
