import 'dart:convert';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/network/proxy/proxy_config.dart';
import 'package:enjoy_player/core/network/proxy/proxy_http_overrides.dart';
import 'package:enjoy_player/core/network/proxy/proxy_parsers.dart';
import 'package:enjoy_player/data/api/secure_storage_guard.dart';
import 'package:enjoy_player/data/api/secure_storage_op_lock.dart';
import 'package:enjoy_player/data/api/secure_storage_options.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'proxy_providers.g.dart';

final _log = logNamed('network.proxy.store');

const _kProxyUserInfoKey = 'enjoy_player.network.proxy_user_info';

final class StoredProxyCredentials {
  const StoredProxyCredentials({
    required this.endpoint,
    required this.userInfo,
  });

  final String endpoint;
  final String userInfo;

  String encode() =>
      jsonEncode(<String, String>{'endpoint': endpoint, 'userInfo': userInfo});

  static StoredProxyCredentials? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final endpoint = decoded['endpoint'];
      final userInfo = decoded['userInfo'];
      if (endpoint is! String || endpoint.isEmpty) return null;
      if (userInfo is! String || userInfo.isEmpty) return null;
      return StoredProxyCredentials(endpoint: endpoint, userInfo: userInfo);
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is StoredProxyCredentials &&
      other.endpoint == endpoint &&
      other.userInfo == userInfo;

  @override
  int get hashCode => Object.hash(endpoint, userInfo);
}

abstract interface class ProxyCredentialStoreBase {
  Future<StoredProxyCredentials?> readCredentials();
  Future<void> writeCredentials(StoredProxyCredentials credentials);
  Future<void> deleteCredentials();
}

class ProxyCredentialStore implements ProxyCredentialStoreBase {
  ProxyCredentialStore(this._storage, {SecureStorageOpLock? opLock})
    : _opLock = opLock ?? sharedSecureStorageOpLock;

  final FlutterSecureStorage _storage;
  final SecureStorageOpLock _opLock;

  @visibleForTesting
  FlutterSecureStorage get storage => _storage;

  @override
  Future<StoredProxyCredentials?> readCredentials() => _opLock.run(() async {
    final raw = await _storage.read(key: _kProxyUserInfoKey);
    return StoredProxyCredentials.tryDecode(raw);
  });

  @override
  Future<void> writeCredentials(StoredProxyCredentials credentials) =>
      _opLock.run(
        () => writeSecureStorageKey(
          _storage,
          key: _kProxyUserInfoKey,
          value: credentials.encode(),
          log: _log,
        ),
      );

  @override
  Future<void> deleteCredentials() => _opLock.run(
    () => deleteSecureStorageKey(_storage, key: _kProxyUserInfoKey),
  );
}

@Riverpod(keepAlive: true)
ProxyCredentialStoreBase proxyCredentialStore(Ref ref) {
  return ProxyCredentialStore(secureStorageBackend);
}

@Riverpod(keepAlive: true)
SystemProxyCoordinator systemProxyCoordinator(Ref ref) {
  final coordinator = SystemProxyCoordinator();
  ref.onDispose(coordinator.dispose);
  return coordinator;
}

@Riverpod(keepAlive: true)
class NetworkProxySettings extends _$NetworkProxySettings {
  @override
  Future<ProxyConfig> build() async {
    final db = ref.watch(deviceGlobalAppDatabaseProvider);
    final creds = ref.watch(proxyCredentialStoreProvider);
    final values = await db.settingsDao.readSettings(<SettingKey<String>>[
      SettingsKeys.networkProxyMode,
      SettingsKeys.networkProxyUrl,
    ]);
    final mode = ProxyMode.parse(values[SettingsKeys.networkProxyMode.name]!);
    final storedUrl = values[SettingsKeys.networkProxyUrl.name]!;
    final legacyUserInfo = extractProxyUrlUserInfo(storedUrl);
    final endpointKey = normalizeProxyEndpointKey(storedUrl);
    var effectiveUrl = storedUrl;

    if (legacyUserInfo != null && legacyUserInfo.isNotEmpty) {
      final strippedUrl = stripProxyUrlUserInfo(storedUrl);
      try {
        if (endpointKey != null) {
          await creds.writeCredentials(
            StoredProxyCredentials(
              endpoint: endpointKey,
              userInfo: legacyUserInfo,
            ),
          );
        } else {
          await creds.deleteCredentials();
          effectiveUrl = strippedUrl;
        }
        await db.settingsDao.writeSetting(
          SettingsKeys.networkProxyUrl,
          strippedUrl,
        );
      } on Object catch (e, st) {
        _log.warning(
          'proxy credential migration to secure storage failed',
          e,
          st,
        );
      }
    } else if (endpointKey != null) {
      final storedCreds = await creds.readCredentials();
      if (storedCreds != null) {
        if (storedCreds.endpoint == endpointKey) {
          effectiveUrl = injectProxyUrlUserInfo(
            storedUrl,
            storedCreds.userInfo,
          );
        } else {
          _log.warning(
            'ignoring stored proxy credentials for mismatched endpoint',
          );
        }
      }
    }

    if (mode == ProxyMode.manual && endpointKey == null) {
      _log.warning(
        'manual proxy setting is invalid or unsupported (only http:// is '
        'supported); blocking non-loopback traffic until updated',
      );
    }

    final config = ProxyConfig(mode: mode, url: effectiveUrl);
    if (!ref.mounted) return config;
    await ref.read(systemProxyCoordinatorProvider).applyConfig(config);
    return config;
  }

  Future<void> save(ProxyConfig config) async {
    final dao = ref.read(deviceGlobalAppDatabaseProvider).settingsDao;
    final creds = ref.read(proxyCredentialStoreProvider);
    final userInfo = extractProxyUrlUserInfo(config.url);
    final strippedUrl = stripProxyUrlUserInfo(config.url);
    final endpointKey = normalizeProxyEndpointKey(config.url);
    if (userInfo != null && userInfo.isNotEmpty && endpointKey != null) {
      await creds.writeCredentials(
        StoredProxyCredentials(endpoint: endpointKey, userInfo: userInfo),
      );
    } else {
      await creds.deleteCredentials();
    }
    await dao.writeSetting(SettingsKeys.networkProxyMode, config.mode.name);
    await dao.writeSetting(SettingsKeys.networkProxyUrl, strippedUrl);
    if (!ref.mounted) return;
    await ref.read(systemProxyCoordinatorProvider).applyConfig(config);
    if (!ref.mounted) return;
    state = AsyncData(config);
  }
}
