import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/secure_storage_guard.dart';
import 'package:enjoy_player/data/api/secure_storage_op_lock.dart';
import 'package:enjoy_player/data/api/secure_storage_options.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'proxy_config.dart';
import 'proxy_http_overrides.dart';
import 'proxy_parsers.dart';

part 'proxy_providers.g.dart';

final _log = logNamed('network.proxy.store');

const _kProxyUserInfoKey = 'enjoy_player.network.proxy_user_info';

abstract interface class ProxyCredentialStoreBase {
  Future<String?> readUserInfo();
  Future<void> writeUserInfo(String userInfo);
  Future<void> deleteUserInfo();
}

class ProxyCredentialStore implements ProxyCredentialStoreBase {
  ProxyCredentialStore(this._storage, {SecureStorageOpLock? opLock})
    : _opLock = opLock ?? sharedSecureStorageOpLock;

  final FlutterSecureStorage _storage;
  final SecureStorageOpLock _opLock;

  @visibleForTesting
  FlutterSecureStorage get storage => _storage;

  @override
  Future<String?> readUserInfo() =>
      _opLock.run(() => _storage.read(key: _kProxyUserInfoKey));

  @override
  Future<void> writeUserInfo(String userInfo) => _opLock.run(
    () => writeSecureStorageKey(
      _storage,
      key: _kProxyUserInfoKey,
      value: userInfo,
      log: _log,
    ),
  );

  @override
  Future<void> deleteUserInfo() => _opLock.run(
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
    var effectiveUrl = storedUrl;

    if (legacyUserInfo != null && legacyUserInfo.isNotEmpty) {
      final strippedUrl = stripProxyUrlUserInfo(storedUrl);
      try {
        await creds.writeUserInfo(legacyUserInfo);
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
    } else if (storedUrl.isNotEmpty) {
      final userInfo = await creds.readUserInfo();
      if (userInfo != null && userInfo.isNotEmpty) {
        effectiveUrl = injectProxyUrlUserInfo(storedUrl, userInfo);
      }
    }

    final config = ProxyConfig(mode: mode, url: effectiveUrl);
    await ref.read(systemProxyCoordinatorProvider).applyConfig(config);
    return config;
  }

  Future<void> save(ProxyConfig config) async {
    final dao = ref.read(deviceGlobalAppDatabaseProvider).settingsDao;
    final creds = ref.read(proxyCredentialStoreProvider);
    final userInfo = extractProxyUrlUserInfo(config.url);
    final strippedUrl = stripProxyUrlUserInfo(config.url);
    if (userInfo != null && userInfo.isNotEmpty) {
      await creds.writeUserInfo(userInfo);
    } else {
      await creds.deleteUserInfo();
    }
    await dao.writeSetting(SettingsKeys.networkProxyMode, config.mode.name);
    await dao.writeSetting(SettingsKeys.networkProxyUrl, strippedUrl);
    await ref.read(systemProxyCoordinatorProvider).applyConfig(config);
    state = AsyncData(config);
  }
}
