part of 'api_client.dart';

mixin _ApiClientUploads on _ApiClientDispatch {
  /// PUT raw bytes to a relative API path with optional bearer auth.
  ///
  /// Used for Worker media upload (`PUT /audio/media/:ref`). Returns decoded
  /// JSON object with camelCase keys when the body is a JSON object.
  Future<JsonMap> putBytesJson(
    String path, {
    required List<int> bytes,
    required String contentType,
    bool requireAuth = true,
  }) async {
    final merged = await _resolveApiUrl(path);

    final bearer = await _ensureAuthenticated(requireAuth);

    final request = http.Request('PUT', merged)..bodyBytes = bytes;
    request.headers['Accept'] = 'application/json';
    request.headers['Content-Type'] = contentType;
    if (bearer != null) {
      request.headers['Authorization'] = 'Bearer $bearer';
    }

    final response = await _sendUnbuffered(
      request,
      merged,
      logLabel: ' (bytes len=${bytes.length})',
    );
    return _decodeMapResponse(response);
  }

  /// Streams a file from disk via PUT without materializing its bytes in RAM.
  Future<JsonMap> putFileJson(
    String path, {
    required String filePath,
    required String contentType,
    bool requireAuth = true,
  }) async {
    final merged = await _resolveApiUrl(path);
    final bearer = await _ensureAuthenticated(requireAuth);
    final file = File(filePath);
    final len = await file.length();

    final request = http.StreamedRequest('PUT', merged);
    request.contentLength = len;
    request.headers['Accept'] = 'application/json';
    request.headers['Content-Type'] = contentType;
    if (bearer != null) {
      request.headers['Authorization'] = 'Bearer $bearer';
    }
    unawaited(
      file.openRead().pipe(request.sink).catchError((Object e, StackTrace st) {
        request.sink.addError(e, st);
        return request.sink.close();
      }),
    );

    final response = await _sendUnbuffered(
      request,
      merged,
      logLabel: ' (file len=$len)',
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
  }) async {
    final request = http.Request('PUT', url)..bodyBytes = bytes;
    request.headers.addAll(headers);

    final response = await _sendUnbuffered(
      request,
      url,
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
  }) async {
    final merged = await _resolveApiUrl(path);

    final bearer = await _ensureAuthenticated(requireAuth);

    final request = http.MultipartRequest('POST', merged);
    request.headers['Accept'] = 'application/json';
    if (bearer != null) {
      request.headers['Authorization'] = 'Bearer $bearer';
    }
    if (filePath != null && filePath.isNotEmpty) {
      request.files.add(
        await http.MultipartFile.fromPath(
          fileFieldName,
          filePath,
          filename: fileFilename,
        ),
      );
    } else {
      request.files.add(
        http.MultipartFile.fromBytes(
          fileFieldName,
          fileBytes ?? const [],
          filename: fileFilename,
        ),
      );
    }
    for (final e in fields.entries) {
      request.fields[e.key] = e.value;
    }

    final response = await _sendUnbuffered(
      request,
      merged,
      method: 'POST',
      logLabel: ' (multipart)',
    );
    return _decodeMapResponse(response);
  }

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
  }) async {
    final merged = await _resolveApiUrl(path);
    final bearer = await _ensureAuthenticated(requireAuth);

    Future<http.BaseRequest> buildRequest(String? token) async {
      if (fileFieldName != null && (filePath != null || fileBytes != null)) {
        final req = http.MultipartRequest('POST', merged);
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
        return req;
      }

      final req = http.Request('POST', merged);
      req.headers['Accept'] = 'text/event-stream';
      req.headers['Content-Type'] = 'application/json; charset=UTF-8';
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        req.bodyBytes = await _encodeJsonBodyGated(body);
      }
      return req;
    }

    final req = await buildRequest(bearer);
    _apiHttpTrace('HTTP → POST ${_formatUriForLog(merged)} (sse)');
    var streamed = await _client.send(req);

    if (streamed.statusCode == 401 &&
        requireAuth &&
        allowRefreshRetry &&
        refreshAccessToken != null) {
      await streamed.stream.drain<void>();
      final refreshed = await refreshAccessToken!();
      if (refreshed) {
        final nextToken = await getAccessToken();
        final retryReq = await buildRequest(nextToken);
        streamed = await _client.send(retryReq);
      }
    }

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final bytes = await streamed.stream.toBytes();
      final response = http.Response.bytes(
        bytes,
        streamed.statusCode,
        headers: streamed.headers,
        request: streamed.request,
      );
      await _failResponse(response);
    }

    return streamed;
  }

  /// Sends an unbuffered [request] (bytes / multipart) with the shared
  /// trace + stopwatch + error logging scaffolding, buffering the streamed
  /// reply into an [http.Response].
  Future<http.Response> _sendUnbuffered(
    http.BaseRequest request,
    Uri url, {
    String method = 'PUT',
    String logLabel = '',
  }) async {
    final loggedUrl = _formatUriForLog(url);
    final sw = Stopwatch()..start();
    _apiHttpTrace('HTTP → $method $loggedUrl$logLabel');
    try {
      final streamed = await _client.send(request);
      final bodyBytes = await streamed.stream.toBytes();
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
        'HTTP ✗ $method $loggedUrl$logLabel after ${sw.elapsedMilliseconds}ms: $e',
        e,
        st,
      );
      rethrow;
    }
  }
}
