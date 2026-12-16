part of 'api_client.dart';

bool _isUtf8OrDefaultResponse(http.Response response) {
  final contentType = response.headers['content-type'];
  if (contentType == null) return true;
  final lower = contentType.toLowerCase();
  final idx = lower.indexOf('charset=');
  if (idx < 0) return true;
  final rest = lower.substring(idx + 8).trimLeft();
  return rest.startsWith('utf-8') || rest.startsWith('utf8');
}

mixin _ApiClientDecoding {
  Future<Object?> _decodeResponseBody(http.Response response) async {
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) return null;
    if (_isUtf8OrDefaultResponse(response)) {
      return decodeJsonBytesGated(bytes, decode: decodeJsonBytesToCamel);
    }
    return decodeJsonGated(response.body, decode: decodeJsonToCamel);
  }

  /// The JSON-object envelope contract: a 2xx body must decode to a JSON
  /// object, anything else raises the API error for that status.
  Future<Map<String, dynamic>> _decodeMapResponse(
    http.Response response, {
    bool allowEmptyBody = false,
  }) async {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return await _failResponse(response);
    }
    if (response.bodyBytes.isEmpty && allowEmptyBody) {
      return const <String, dynamic>{};
    }
    final decoded = await _decodeResponseBody(response);
    final map = castJsonObjectOrNull(decoded);
    if (map == null) {
      throw ApiException(
        message: 'Expected JSON object',
        statusCode: response.statusCode,
        body: decoded,
      );
    }
    return map;
  }

  /// The JSON-array envelope contract: a 2xx body must decode to a JSON array
  /// whose every element is an object.
  Future<List<Map<String, dynamic>>> _decodeListResponse(
    http.Response response,
  ) async {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return await _failResponse(response);
    }
    final decoded = await _decodeResponseBody(response);
    if (decoded is! List) {
      throw ApiException(
        message: 'Expected JSON array',
        statusCode: response.statusCode,
        body: decoded,
      );
    }
    return decoded.map<Map<String, dynamic>>((e) {
      final map = castJsonObjectOrNull(e);
      if (map == null) {
        throw ApiException(
          message: 'Array element is not an object',
          statusCode: response.statusCode,
          body: e,
        );
      }
      return map;
    }).toList();
  }

  /// Raises the API error for a non-2xx [response]. Never returns.
  Future<Never> _failResponse(http.Response response) async {
    await _throwApiError(response);
    throw AssertionError('unreachable');
  }

  Future<void> _throwApiError(http.Response response) async {
    Object? errBody;
    try {
      errBody = await _decodeResponseBody(response);
    } catch (_) {
      errBody = response.body;
    }

    throw ApiException(
      message: 'HTTP ${response.statusCode}',
      statusCode: response.statusCode,
      body: errBody,
    );
  }
}
