/// HTTP client + API base URL (same unit to avoid circular imports).
library;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/in_flight_op.dart';
import 'package:enjoy_player/core/validation/trim_trailing_slashes.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/db/device_global_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';

part 'api_client_provider.g.dart';

/// Container-scoped 401 refresh hook shared by [apiClientProvider] and
/// [aiApiClientProvider] without a process-global mutable callback.
///
/// [authRepositoryProvider] depends on [apiClientProvider], so it registers
/// its refresh handler here when built and unregisters on dispose. Each
/// `ProviderContainer` gets an isolated instance.
final class ApiTokenRefresher {
  RefreshAccessToken? _callback;
  GetSessionGeneration? _getSessionGeneration;
  int _epoch = 0;
  final InFlightOp<bool> _flight = InFlightOp<bool>();

  void register(
    RefreshAccessToken callback, {
    GetSessionGeneration? getSessionGeneration,
  }) {
    _epoch++;
    _callback = callback;
    _getSessionGeneration = getSessionGeneration;
  }

  void clear(RefreshAccessToken callback) {
    if (identical(_callback, callback)) {
      _epoch++;
      _callback = null;
      _getSessionGeneration = null;
    }
  }

  /// Monotonic generation combining registration epoch and repository session generation.
  int get sessionGeneration =>
      _epoch * 1000000000 + (_getSessionGeneration?.call() ?? 0);

  Future<bool> refresh() {
    final cb = _callback;
    if (cb == null) return Future<bool>.value(false);
    return _flight.run((_) => cb());
  }
}

@Riverpod(keepAlive: true)
ApiTokenRefresher apiTokenRefresher(Ref ref) => ApiTokenRefresher();

/// Normalizes a user-entered origin; [defaultWhenEmpty] is used when [raw] is blank.
///
/// Rejects plaintext `http://` URLs when [enforceHttps] is true (defaults to
/// [kReleaseMode]).
String normalizeApiBaseUrl(
  String raw,
  String defaultWhenEmpty, {
  bool enforceHttps = kReleaseMode,
}) {
  var s = raw.trim();
  if (s.isEmpty) {
    s = defaultWhenEmpty;
  }
  s = trimTrailingSlashes(s);
  final lower = s.toLowerCase();
  if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
    s = 'https://$s';
  }
  if (enforceHttps && s.toLowerCase().startsWith('http://')) {
    throw ArgumentError(
      'Plaintext http:// API base URLs are not allowed in release builds',
    );
  }
  return s;
}

/// Normalizes a user-entered AI origin, mapping legacy `worker.enjoy.bot`
/// overrides to [kDefaultAiApiBaseUrl].
String normalizeAiApiBaseUrl(String raw) {
  final normalized = normalizeApiBaseUrl(raw, kDefaultAiApiBaseUrl);
  final uri = Uri.tryParse(normalized);
  if (uri != null && uri.host.toLowerCase() == 'worker.enjoy.bot') {
    return kDefaultAiApiBaseUrl;
  }
  return normalized;
}

@Riverpod(keepAlive: true)
http.Client httpClient(Ref ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return c;
}

String _normalizeBase(String raw) =>
    normalizeApiBaseUrl(raw, kDefaultApiBaseUrl);

Future<String> _readBaseUrl(
  Ref ref,
  SettingKey<String> key,
  String Function(String raw) normalize,
) async {
  final db = ref.watch(deviceGlobalAppDatabaseProvider);
  final raw = await db.settingsDao.readSetting(key);
  return normalize(raw);
}

Future<String> _persistBaseUrl(
  Ref ref,
  SettingKey<String> key,
  String input,
  String Function(String raw) normalize,
) async {
  final normalized = normalize(input);
  await ref
      .read(deviceGlobalAppDatabaseProvider)
      .settingsDao
      .writeSetting(key, normalized);
  return normalized;
}

@Riverpod(keepAlive: true)
class ApiBaseUrl extends _$ApiBaseUrl {
  @override
  Future<String> build() {
    return _readBaseUrl(ref, SettingsKeys.apiBaseUrl, _normalizeBase);
  }

  /// Persists and refreshes [apiClientProvider].
  Future<void> setBaseUrl(String input) async {
    final normalized = await _persistBaseUrl(
      ref,
      SettingsKeys.apiBaseUrl,
      input,
      _normalizeBase,
    );
    if (!ref.mounted) return;
    state = AsyncData(normalized);
    ref.invalidate(apiClientProvider);
  }
}

@Riverpod(keepAlive: true)
class AiApiBaseUrl extends _$AiApiBaseUrl {
  @override
  Future<String> build() {
    return _readBaseUrl(ref, SettingsKeys.apiAiBaseUrl, normalizeAiApiBaseUrl);
  }

  /// Persists and refreshes [aiApiClientProvider].
  Future<void> setBaseUrl(String input) async {
    final normalized = await _persistBaseUrl(
      ref,
      SettingsKeys.apiAiBaseUrl,
      input,
      normalizeAiApiBaseUrl,
    );
    if (!ref.mounted) return;
    state = AsyncData(normalized);
    ref.invalidate(aiApiClientProvider);
  }

  /// Clears the override and falls back to following [apiBaseUrlProvider].
  Future<void> clearOverride() async {
    final db = ref.read(deviceGlobalAppDatabaseProvider);
    await db.settingsDao.deleteSetting(SettingsKeys.apiAiBaseUrl);
    if (!ref.mounted) return;
    final fallback = await ref.read(apiBaseUrlProvider.future);
    if (!ref.mounted) return;
    state = AsyncData(fallback);
    ref.invalidate(aiApiClientProvider);
  }
}

ApiClient _makeApiClient(
  Ref ref, {
  required Future<String> Function() getBaseUrl,
  bool refreshOn401 = false,
  HttpCancelToken? cancelToken,
}) {
  final httpClient = ref.watch(httpClientProvider);
  final tokens = ref.watch(secureTokenStoreProvider);
  final refresher = refreshOn401 ? ref.watch(apiTokenRefresherProvider) : null;
  final effectiveCancel = cancelToken ?? HttpCancelToken();
  if (cancelToken == null) {
    ref.onDispose(effectiveCancel.cancel);
  }
  return ApiClient(
    httpClient: httpClient,
    getBaseUrl: getBaseUrl,
    getAccessToken: tokens.readAccessToken,
    refreshAccessToken: refresher?.refresh,
    getSessionGeneration: refresher == null
        ? null
        : () => refresher.sessionGeneration,
    defaultCancelToken: effectiveCancel,
  );
}

/// Builds a session-scoped [ApiClient] sharing the pooled [httpClientProvider]
/// and bound to a caller-managed [cancelToken].
ApiClient createScopedApiClient(
  Ref ref, {
  required HttpCancelToken cancelToken,
  Future<String> Function()? getBaseUrl,
  bool refreshOn401 = true,
}) => _makeApiClient(
  ref,
  getBaseUrl: getBaseUrl ?? () => ref.read(apiBaseUrlProvider.future),
  refreshOn401: refreshOn401,
  cancelToken: cancelToken,
);

@Riverpod(keepAlive: true)
ApiClient authApiClient(Ref ref) {
  return _makeApiClient(
    ref,
    getBaseUrl: () => ref.read(apiBaseUrlProvider.future),
  );
}

@Riverpod(keepAlive: true)
ApiClient apiClient(Ref ref) {
  return _makeApiClient(
    ref,
    getBaseUrl: () => ref.read(apiBaseUrlProvider.future),
    refreshOn401: true,
  );
}

@Riverpod(keepAlive: true)
ApiClient aiApiClient(Ref ref) {
  return _makeApiClient(
    ref,
    getBaseUrl: () => ref.read(aiApiBaseUrlProvider.future),
    refreshOn401: true,
  );
}
