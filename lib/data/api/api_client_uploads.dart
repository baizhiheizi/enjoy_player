part of 'api_client.dart';

mixin _ApiClientUploads on _ApiClientDispatch {
  /// PUT raw bytes to a relative API path with optional bearer auth and 401 refresh.
  Future<JsonMap> putBytesJson(
    String path, {
    required List<int> bytes,
    required String contentType,
    bool requireAuth = true,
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

    Future<http.Response> sendOnce(String? token) {
      final abort = createAttemptAbort(
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      final request = http.AbortableRequest(
        'PUT',
        merged,
        abortTrigger: abort.trigger,
      )..bodyBytes = bytes;
      request.headers['Accept'] = 'application/json';
      request.headers['Content-Type'] = contentType;
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      return _sendUnbuffered(
        request,
        merged,
        timeout: uploadTimeout,
        onTimeoutAbort: abort.abort,
        onDone: abort.dispose,
        cancelToken: cancelToken,
        logLabel: ' (bytes len=${bytes.length})',
      );
    }

    final response = await _withUpload401Retry(
      requireAuth: requireAuth,
      initialToken: bearer,
      originGeneration: originGeneration,
      cancelToken: cancelToken,
      uri: merged,
      sendOnce: sendOnce,
    );
    return _decodeMapResponse(response);
  }

  /// Streams a file from disk via PUT without materializing its bytes in RAM.
  Future<JsonMap> putFileJson(
    String path, {
    required String filePath,
    required String contentType,
    bool requireAuth = true,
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
    final file = File(filePath);
    final len = await file.length();

    Future<http.Response> sendOnce(String? token) async {
      final abort = createAttemptAbort(
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      final request = http.AbortableStreamedRequest(
        'PUT',
        merged,
        abortTrigger: abort.trigger,
      );
      request.contentLength = len;
      request.headers['Accept'] = 'application/json';
      request.headers['Content-Type'] = contentType;
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      final pump = _pumpFileToSink(file, request.sink);
      try {
        return await _sendUnbuffered(
          request,
          merged,
          timeout: uploadTimeout,
          onTimeoutAbort: () {
            unawaited(pump.cancel());
            abort.abort();
          },
          onDone: () {
            unawaited(pump.cancel());
            abort.dispose();
          },
          cancelToken: cancelToken,
          logLabel: ' (file len=$len)',
        );
      } finally {
        await pump.cancel();
      }
    }

    final response = await _withUpload401Retry(
      requireAuth: requireAuth,
      initialToken: bearer,
      originGeneration: originGeneration,
      cancelToken: cancelToken,
      uri: merged,
      sendOnce: sendOnce,
    );
    return _decodeMapResponse(response);
  }

  /// PUT raw bytes to an absolute URL (e.g. Active Storage direct-upload target).
  ///
  /// Does not attach the Enjoy bearer token — storage backends use [headers]
  /// from the direct-upload create response.
  Future<void> putBytesAbsolute(
    Uri url, {
    required List<int> bytes,
    Map<String, String> headers = const {},
    HttpCancelToken? cancelToken,
  }) async {
    _throwIfCancelled(cancelToken, url);
    final abort = createAttemptAbort(
      cancelToken: cancelToken,
      parentToken: defaultCancelToken,
    );
    final request = http.AbortableRequest(
      'PUT',
      url,
      abortTrigger: abort.trigger,
    )..bodyBytes = bytes;
    request.headers.addAll(headers);

    final response = await _sendUnbuffered(
      request,
      url,
      timeout: uploadTimeout,
      onTimeoutAbort: abort.abort,
      onDone: abort.dispose,
      cancelToken: cancelToken,
      logLabel: ' (bytes len=${bytes.length})',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        message: 'Direct upload failed (${response.statusCode})',
        statusCode: response.statusCode,
        body: utf8.decode(response.bodyBytes, allowMalformed: true),
      );
    }
  }

  /// Multipart POST (e.g. Whisper) returning a JSON object with camelCase keys.
  Future<JsonMap> postMultipartJson(
    String path, {
    required String fileFieldName,
    List<int>? fileBytes,
    String? filePath,
    String? fileFilename,
    Map<String, String> fields = const {},
    bool requireAuth = true,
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

    Future<http.Response> sendOnce(String? token) async {
      // Build the file part before registering cancel listeners so a missing
      // path never leaks listeners onto a keep-alive parent token.
      final part = (filePath != null && filePath.isNotEmpty)
          ? await http.MultipartFile.fromPath(
              fileFieldName,
              filePath,
              filename: fileFilename,
            )
          : http.MultipartFile.fromBytes(
              fileFieldName,
              fileBytes ?? const [],
              filename: fileFilename,
            );
      final abort = createAttemptAbort(
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      final http.AbortableMultipartRequest request;
      try {
        request = http.AbortableMultipartRequest(
          'POST',
          merged,
          abortTrigger: abort.trigger,
        );
        request.headers['Accept'] = 'application/json';
        if (token != null) {
          request.headers['Authorization'] = 'Bearer $token';
        }
        request.files.add(part);
        request.fields.addAll(fields);
      } catch (_) {
        abort.dispose();
        rethrow;
      }

      return _sendUnbuffered(
        request,
        merged,
        method: 'POST',
        timeout: uploadTimeout,
        onTimeoutAbort: abort.abort,
        onDone: abort.dispose,
        cancelToken: cancelToken,
        logLabel: ' (multipart)',
      );
    }

    final response = await _withUpload401Retry(
      requireAuth: requireAuth,
      initialToken: bearer,
      originGeneration: originGeneration,
      cancelToken: cancelToken,
      uri: merged,
      sendOnce: sendOnce,
    );
    return _decodeMapResponse(response);
  }

  Future<http.Response> _withUpload401Retry({
    required bool requireAuth,
    required String? initialToken,
    required int? originGeneration,
    required HttpCancelToken? cancelToken,
    required Uri uri,
    required Future<http.Response> Function(String? token) sendOnce,
  }) async {
    final response = await sendOnce(initialToken);
    if (response.statusCode == 401 &&
        requireAuth &&
        refreshAccessToken != null) {
      _throwIfCancelled(cancelToken, uri);
      _throwIfSessionChanged(originGeneration);
      final refreshed = await _refreshOnce();
      _throwIfCancelled(cancelToken, uri);
      _throwIfSessionChanged(originGeneration);
      if (refreshed) {
        final nextToken = await getAccessToken();
        _throwIfCancelled(cancelToken, uri);
        _throwIfSessionChanged(originGeneration);
        if (nextToken != null && nextToken.isNotEmpty) {
          return sendOnce(nextToken);
        }
      }
    }
    return response;
  }

  /// Sends an unbuffered [request] (bytes / file / multipart) with shared
  /// tracing, timeout, abort propagation, and sanitized error logging.
  Future<http.Response> _sendUnbuffered(
    http.BaseRequest request,
    Uri url, {
    String method = 'PUT',
    required Duration timeout,
    void Function()? onTimeoutAbort,
    void Function()? onDone,
    HttpCancelToken? cancelToken,
    String logLabel = '',
  }) async {
    final loggedUrl = _formatUriForLog(url);
    final sw = Stopwatch()..start();
    _apiHttpTrace('HTTP → $method $loggedUrl$logLabel');
    try {
      final streamed = await sendWithTimeout(
        _client,
        request,
        timeout: timeout,
        onTimeoutAbort: onTimeoutAbort,
        cancelToken: cancelToken,
        parentToken: defaultCancelToken,
      );
      final bodyBytes = await streamed.stream.toBytes().timeout(
        timeout,
        onTimeout: () {
          onTimeoutAbort?.call();
          throw TimeoutException(
            'HTTP response body timed out after ${timeout.inMilliseconds}ms',
            timeout,
          );
        },
      );
      sw.stop();
      final response = http.Response.bytes(
        bodyBytes,
        streamed.statusCode,
        headers: streamed.headers,
        request: request,
      );
      _apiHttpTrace(
        'HTTP ← $method $loggedUrl ${response.statusCode} '
        '${sw.elapsedMilliseconds}ms len=${bodyBytes.length}',
      );
      return response;
    } catch (e, st) {
      sw.stop();
      _log.warning(
        'HTTP ✗ $method $loggedUrl$logLabel after ${sw.elapsedMilliseconds}ms: '
        '${_safeHttpErrorLabel(e)}',
        _safeHttpErrorObject(e),
        st,
      );
      rethrow;
    } finally {
      onDone?.call();
    }
  }
}

/// Pumps [file] into a [http.StreamedRequest] sink with a single-close guard
/// so early server responses, timeouts, or file read errors never double-close
/// or leave `_client.send` hanging.
final class _FileSinkPump {
  _FileSinkPump(File file, this._sink) {
    _sub = file.openRead().listen(
      (chunk) {
        if (!_closed) _sink.add(chunk);
      },
      onError: (Object error, StackTrace st) {
        if (!_closed) {
          try {
            _sink.addError(error, st);
          } catch (_) {}
        }
        _closeSink();
      },
      onDone: _closeSink,
      cancelOnError: true,
    );
  }

  final EventSink<List<int>> _sink;
  StreamSubscription<List<int>>? _sub;
  var _closed = false;

  void _closeSink() {
    if (_closed) return;
    _closed = true;
    try {
      _sink.close();
    } catch (_) {}
  }

  Future<void> cancel() async {
    try {
      await _sub?.cancel();
    } catch (_) {}
    _sub = null;
    _closeSink();
  }
}

_FileSinkPump _pumpFileToSink(File file, EventSink<List<int>> sink) =>
    _FileSinkPump(file, sink);
