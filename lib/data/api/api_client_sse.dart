part of 'api_client.dart';

const int _kSseErrorBodyMaxBytes = 64 * 1024;
const Duration _kSseErrorBodyReadTimeout = Duration(seconds: 2);

mixin _ApiClientSse on _ApiClientDispatch {
  /// Sends a JSON or multipart POST expecting a `text/event-stream` response.
  Future<http.StreamedResponse> postSseStream(
    String path, {
    JsonMap? body,
    String? fileFieldName,
    String? filePath,
    List<int>? fileBytes,
    String? fileFilename,
    Map<String, String> fields = const {},
    bool requireAuth = true,
    bool allowRefreshRetry = true,
    HttpCancelToken? cancelToken,
  }) async {
    _throwIfCancelled(cancelToken);
    final originGeneration = _captureSessionGeneration();
    final merged = await _resolveApiUrl(path);
    final bearer = await _ensureAuthenticated(
      requireAuth,
      originGeneration: originGeneration,
      cancelToken: cancelToken,
      uri: merged,
    );

    Future<
      ({
        http.BaseRequest request,
        void Function() abort,
        void Function() dispose,
      })
    >
    buildRequest(String? token) async {
      final abort = createAttemptAbort(
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      try {
        if (fileFieldName != null && (filePath != null || fileBytes != null)) {
          final req = http.AbortableMultipartRequest(
            'POST',
            merged,
            abortTrigger: abort.trigger,
          );
          req.headers['Accept'] = 'text/event-stream';
          if (token != null) req.headers['Authorization'] = 'Bearer $token';
          if (filePath != null && filePath.isNotEmpty) {
            req.files.add(
              await http.MultipartFile.fromPath(
                fileFieldName,
                filePath,
                filename: fileFilename,
              ),
            );
          } else {
            req.files.add(
              http.MultipartFile.fromBytes(
                fileFieldName,
                fileBytes ?? const [],
                filename: fileFilename,
              ),
            );
          }
          req.fields.addAll(fields);
          return (request: req, abort: abort.abort, dispose: abort.dispose);
        }

        final req = http.AbortableRequest(
          'POST',
          merged,
          abortTrigger: abort.trigger,
        );
        req.headers['Accept'] = 'text/event-stream';
        req.headers['Content-Type'] = 'application/json; charset=UTF-8';
        if (token != null) req.headers['Authorization'] = 'Bearer $token';
        if (body != null) {
          req.bodyBytes = await _encodeJsonBodyGated(body);
        }
        return (request: req, abort: abort.abort, dispose: abort.dispose);
      } catch (_) {
        abort.dispose();
        rethrow;
      }
    }

    ({
      http.BaseRequest request,
      void Function() abort,
      void Function() dispose,
    })?
    activeBuilt;
    try {
      activeBuilt = await buildRequest(bearer);
      _apiHttpTrace('HTTP → POST ${_formatUriForLog(merged)} (sse)');
      var streamed = await sendWithTimeout(
        _client,
        activeBuilt.request,
        timeout: requestTimeout,
        onTimeoutAbort: activeBuilt.abort,
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );

      if (streamed.statusCode == 401 &&
          requireAuth &&
          allowRefreshRetry &&
          refreshAccessToken != null) {
        // Buffer a bounded copy before releasing the single-subscription stream
        // so failed/empty refreshes still raise a typed 401 ApiException.
        final initialBytes = await _readBoundedErrorBytes(streamed.stream);
        final initialHeaders = streamed.headers;
        final initialRequest = streamed.request;
        activeBuilt.dispose();
        activeBuilt = null;

        _throwIfCancelled(cancelToken, merged);
        _throwIfSessionChanged(originGeneration);
        final refreshed = await _refreshOnce();
        _throwIfCancelled(cancelToken, merged);
        _throwIfSessionChanged(originGeneration);
        if (refreshed) {
          final nextToken = await getAccessToken();
          _throwIfCancelled(cancelToken, merged);
          _throwIfSessionChanged(originGeneration);
          if (nextToken != null && nextToken.isNotEmpty) {
            activeBuilt = await buildRequest(nextToken);
            streamed = await sendWithTimeout(
              _client,
              activeBuilt.request,
              timeout: requestTimeout,
              onTimeoutAbort: activeBuilt.abort,
              cancelToken: cancelToken,
              parentToken: defaultCancelToken,
            );
          } else {
            await _failResponse(
              http.Response.bytes(
                initialBytes,
                401,
                headers: initialHeaders,
                request: initialRequest,
              ),
            );
          }
        } else {
          await _failResponse(
            http.Response.bytes(
              initialBytes,
              401,
              headers: initialHeaders,
              request: initialRequest,
            ),
          );
        }
      }

      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final bytes = await streamed.stream.toBytes().timeout(requestTimeout);
        final response = http.Response.bytes(
          bytes,
          streamed.statusCode,
          headers: streamed.headers,
          request: streamed.request,
        );
        await _failResponse(response);
      }

      final guardedStream = guardSseByteStream(
        streamed.stream,
        idleTimeout: sseIdleTimeout,
        uri: merged,
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      return http.StreamedResponse(
        guardedStream,
        streamed.statusCode,
        contentLength: streamed.contentLength,
        request: streamed.request,
        headers: streamed.headers,
        isRedirect: streamed.isRedirect,
        persistentConnection: streamed.persistentConnection,
        reasonPhrase: streamed.reasonPhrase,
      );
    } finally {
      activeBuilt?.dispose();
    }
  }
}

Future<List<int>> _readBoundedErrorBytes(Stream<List<int>> stream) async {
  final buffer = <int>[];
  final sub = stream.listen(null);
  final done = Completer<void>();

  void finish() {
    if (!done.isCompleted) done.complete();
  }

  sub
    ..onData((chunk) {
      final remaining = _kSseErrorBodyMaxBytes - buffer.length;
      if (remaining > 0) {
        buffer.addAll(
          chunk.length <= remaining ? chunk : chunk.sublist(0, remaining),
        );
      }
      if (buffer.length >= _kSseErrorBodyMaxBytes) {
        finish();
      }
    })
    ..onError((Object _) => finish())
    ..onDone(finish);

  try {
    await done.future.timeout(_kSseErrorBodyReadTimeout, onTimeout: finish);
  } finally {
    try {
      await sub.cancel();
    } catch (_) {}
  }
  return buffer;
}
