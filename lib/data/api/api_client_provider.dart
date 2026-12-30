/// HTTP client + API base URL (same unit to avoid circular imports).
library;

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/validation/trim_trailing_slashes.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/secure_token_store.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';

part 'api_client_provider.g.dart';

/// Module-level mutable reference for the 401 refresh callback.
///
/// [apiClientProvider] and [aiApiClientProvider] cannot read
/// [authRepositoryProvider] directly because [authRepositoryProvider] depends
/// on [apiClientProvider] (circular). Instead, [AuthRepository] registers
/// the callback when it is first built, and the API clients call through this
/// indirection at runtime when a 401 is encountered.
RefreshAccessToken? _on401RefreshCallback;

/// Register the callback that [apiClientProvider] / [aiApiClientProvider]
/// invoke on 401. Only [AuthRepository] should call this.
void registerOn401RefreshCallback(RefreshAccessToken callback) {
  _on401RefreshCallback = callback;
}

/// Clear the callback (called when [AuthRepository] is disposed).
void clearOn401RefreshCallback() {
  _on401RefreshCallback = null;
}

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
    state = AsyncData(normalized);
    ref.invalidate(aiApiClientProvider);
  }

  /// Clears the override and falls back to following [apiBaseUrlProvider].
  Future<void> clearOverride() async {
    final db = ref.read(deviceGlobalAppDatabaseProvider);
    await db.settingsDao.deleteSetting(SettingsKeys.apiAiBaseUrl);
    state = AsyncData(await ref.read(apiBaseUrlProvider.future));
    ref.invalidate(aiApiClientProvider);
  }
}

ApiClient _makeApiClient(
  Ref ref, {
  required Future<String> Function() getBaseUrl,
  bool refreshOn401 = false,
}) {
  final httpClient = ref.watch(httpClientProvider);
  final tokens = ref.watch(secureTokenStoreProvider);
  return ApiClient(
    httpClient: httpClient,
    getBaseUrl: getBaseUrl,
    getAccessToken: tokens.readAccessToken,
    refreshAccessToken: refreshOn401
        ? () async {
            final callback = _on401RefreshCallback;
            if (callback == null) return false;
            return callback();
          }
        : null,
  );
}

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
