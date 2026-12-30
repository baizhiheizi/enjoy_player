/// Typed HTTP client: bearer auth, JSON, camelCase ↔ snake_case.
library;

import 'dart:async'
    show Completer, EventSink, StreamSubscription, TimeoutException, unawaited;
import 'dart:convert';
import 'dart:io' show File;
import 'dart:isolate';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';

import 'package:enjoy_player/core/application/in_flight_op.dart';
import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/validation/trim_trailing_slashes.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/case_conversion.dart';
import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/data/api/json_isolate.dart';

export 'package:enjoy_player/core/json/json_cast.dart' show JsonMap;
export 'package:enjoy_player/data/api/http_resilience.dart'
    show
        HttpCancelToken,
        kDefaultGetMaxRetries,
        kRestRequestTimeout,
        kSseIdleTimeout,
        kUploadRequestTimeout;

part 'api_client_decoding.dart';
part 'api_client_dispatch.dart';
part 'api_client_sse.dart';
part 'api_client_uploads.dart';

final Logger _log = logNamed('api');

/// Request/response lines at [Level.INFO] so they appear when
/// [Logger.root.level] is [Level.INFO] (profile/release), not only [Level.ALL].
void _apiHttpTrace(String message) {
  _log.info(message);
}

String _formatUriForLog(Uri uri) {
  if (!uri.hasScheme || !uri.hasAuthority) return uri.path;
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final port = uri.hasPort ? ':${uri.port}' : '';
  return '${uri.scheme}://$host$port${uri.path}';
}

/// Redacts [http.ClientException] messages because they embed the full URI
/// (including signed upload query parameters).
String _safeHttpErrorLabel(Object error) =>
    error is http.ClientException ? '${error.runtimeType}' : '$error';

Object? _safeHttpErrorObject(Object error) =>
    error is http.ClientException ? null : error;

typedef GetBaseUrl = Future<String> Function();
typedef GetAccessToken = Future<String?> Function();
typedef RefreshAccessToken = Future<bool> Function();
typedef GetSessionGeneration = int Function();

class ApiClient
    with
        _ApiClientDecoding,
        _ApiClientDispatch,
        _ApiClientUploads,
        _ApiClientSse {
  ApiClient({
    required http.Client httpClient,
    required this.getBaseUrl,
    required this.getAccessToken,
    this.refreshAccessToken,
    this.getSessionGeneration,
    this.requestTimeout = kRestRequestTimeout,
    this.uploadTimeout = kUploadRequestTimeout,
    this.sseIdleTimeout = kSseIdleTimeout,
    this.maxRetries = kDefaultGetMaxRetries,
    this.retryDelay,
    this.random,
    this.defaultCancelToken,
  }) : _client = httpClient;

  @override
  final http.Client _client;
  @override
  final GetBaseUrl getBaseUrl;
  @override
  final GetAccessToken getAccessToken;
  @override
  final RefreshAccessToken? refreshAccessToken;
  @override
  final GetSessionGeneration? getSessionGeneration;
  @override
  final Duration requestTimeout;
  @override
  final Duration uploadTimeout;
  @override
  final Duration sseIdleTimeout;
  @override
  final int maxRetries;
  @override
  final RetryDelayFn? retryDelay;
  @override
  final math.Random? random;
  @override
  final HttpCancelToken? defaultCancelToken;
  @override
  final InFlightOp<bool> _refreshFlight = InFlightOp<bool>();

  Future<JsonMap> getJson(
    String path, {
    Map<String, String>? queryParameters,
    bool requireAuth = true,
    HttpCancelToken? cancelToken,
  }) => _sendMapWithOptionalRefresh(
    method: 'GET',
    path: path,
    queryParameters: queryParameters,
    requireAuth: requireAuth,
    cancelToken: cancelToken,
  );

  /// For endpoints that return a JSON array (e.g. Rails `render json: @items`).
  Future<List<JsonMap>> getJsonList(
    String path, {
    Map<String, String>? queryParameters,
    bool requireAuth = true,
    HttpCancelToken? cancelToken,
  }) => _sendList(
    method: 'GET',
    path: path,
    queryParameters: queryParameters,
    requireAuth: requireAuth,
    cancelToken: cancelToken,
  );

  Future<JsonMap> postJson(
    String path, {
    JsonMap? body,
    bool requireAuth = true,
    bool allowEmptyBody = false,
    HttpCancelToken? cancelToken,
  }) => _sendMapWithOptionalRefresh(
    method: 'POST',
    path: path,
    body: body,
    requireAuth: requireAuth,
    allowEmptyBody: allowEmptyBody,
    cancelToken: cancelToken,
  );

  Future<JsonMap> patchJson(
    String path, {
    JsonMap? body,
    bool requireAuth = true,
    HttpCancelToken? cancelToken,
  }) => _sendMapWithOptionalRefresh(
    method: 'PATCH',
    path: path,
    body: body,
    requireAuth: requireAuth,
    cancelToken: cancelToken,
  );

  Future<JsonMap> putJson(
    String path, {
    JsonMap? body,
    bool requireAuth = true,
    HttpCancelToken? cancelToken,
  }) => _sendMapWithOptionalRefresh(
    method: 'PUT',
    path: path,
    body: body,
    requireAuth: requireAuth,
    cancelToken: cancelToken,
  );

  Future<JsonMap> deleteJson(
    String path, {
    bool requireAuth = true,
    HttpCancelToken? cancelToken,
  }) => _sendMapWithOptionalRefresh(
    method: 'DELETE',
    path: path,
    requireAuth: requireAuth,
    allowEmptyBody: true,
    cancelToken: cancelToken,
  );
}
