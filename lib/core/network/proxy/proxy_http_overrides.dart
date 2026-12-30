import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:flutter/foundation.dart';

import 'proxy_config.dart';
import 'resolved_proxy.dart';
import 'system_proxy_resolver.dart';

typedef SystemProxyReader = Future<ResolvedProxy> Function();

final class SystemProxyCoordinator {
  SystemProxyCoordinator({
    SystemProxyReader? reader,
    this.refreshInterval = const Duration(seconds: 60),
  }) : _reader = reader ?? defaultSystemProxyReader;

  final SystemProxyReader _reader;
  final Duration refreshInterval;
  final ValueNotifier<ResolvedProxy> _resolved = ValueNotifier(
    ResolvedProxy.none,
  );
  Timer? _timer;
  ProxyConfig _config = const ProxyConfig();
  ResolvedProxy _lastResolved = ResolvedProxy.none;
  bool _resolvedOnce = false;
  bool _disposed = false;

  ValueListenable<ResolvedProxy> get resolved => _resolved;

  ResolvedProxy get current => _disposed ? _lastResolved : _resolved.value;

  ProxyConfig get config => _config;

  bool get isDisposed => _disposed;

  Future<void> start() async {
    if (_disposed) return;
    await refresh();
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer.periodic(refreshInterval, (_) => unawaited(refresh()));
  }

  Future<void> applyConfig(ProxyConfig config) async {
    if (_disposed) return;
    if (config == _config && _resolvedOnce) return;
    _config = config;
    await refresh();
  }

  Future<void> refresh() async {
    if (_disposed) return;
    final config = _config;
    final next = config.mode == ProxyMode.system
        ? await _reader()
        : resolveConfiguredProxy(config);
    if (_disposed || config != _config) return;
    final changed = !_resolvedOnce || next != _lastResolved;
    _lastResolved = next;
    _resolved.value = next;
    _resolvedOnce = true;
    if (changed) {
      logNamed(
        'network.proxy',
      ).info('network proxy: mode=${config.mode.name} ${next.describe()}');
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _resolved.dispose();
  }

  void configureClient(HttpClient client) {
    client.findProxy = findProxy;
    client.authenticateProxy = createProxyAuthenticator(client);
  }

  /// Builds the `authenticateProxy` handler bound to [client].
  Future<bool> Function(String host, int port, String scheme, String? realm)
  createProxyAuthenticator(HttpClient client) {
    final attempted = <String>{};
    return (String host, int port, String scheme, String? realm) async {
      if (_disposed || scheme.toLowerCase() != 'basic') return false;
      final endpoint = current.credentialEndpointFor(host, port);
      if (endpoint == null) return false;
      final key = '$host:$port:${realm ?? ''}:${endpoint.userInfo}';
      if (!attempted.add(key)) return false;
      client.addProxyCredentials(
        host,
        port,
        realm ?? '',
        HttpClientBasicCredentials(
          endpoint.username ?? '',
          endpoint.password ?? '',
        ),
      );
      return true;
    };
  }

  String findProxy(Uri uri) {
    final resolved = current;
    switch (_config.mode) {
      case ProxyMode.direct:
        return 'DIRECT';
      case ProxyMode.manual:
        return resolved.findProxy(uri);
      case ProxyMode.system:
        if (resolved.isEmpty) return HttpClient.findProxyFromEnvironment(uri);
        return resolved.findProxy(uri);
    }
  }

  String? transportFailureHint() {
    final resolved = current;
    switch (_config.mode) {
      case ProxyMode.direct:
        return null;
      case ProxyMode.manual:
        if (resolved.blocked) {
          return 'your manual proxy address is invalid or unsupported '
              '(only http:// proxies are supported) - update Settings > '
              'Network or switch to Direct';
        }
        return 'requests are failing through your manual proxy '
            '(${resolved.http ?? 'invalid address'}) - check '
            'Settings > Network';
      case ProxyMode.system:
        final endpoint = resolved.http ?? resolved.https;
        if (endpoint == null) {
          return 'no system proxy was detected - if your VPN runs in '
              'system-proxy mode, enable TUN mode or set a manual proxy in '
              'Settings > Network';
        }
        return 'requests are bypassing or failing through your system proxy '
            '($endpoint) - check your VPN mode or switch Settings > Network '
            'to Manual';
    }
  }
}

final class ProxyHttpOverrides extends HttpOverrides {
  ProxyHttpOverrides(this.coordinator);

  final SystemProxyCoordinator coordinator;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    coordinator.configureClient(client);
    return client;
  }
}

const String _flutterTestEnvironmentKey = 'FLUTTER_TEST';

Future<ResolvedProxy> defaultSystemProxyReader() {
  if (Platform.environment[_flutterTestEnvironmentKey] == 'true') {
    return Future<ResolvedProxy>.value(ResolvedProxy.none);
  }
  return resolveSystemProxy(operatingSystem: Platform.operatingSystem);
}

SystemProxyCoordinator installSystemProxyOverrides() {
  final coordinator = SystemProxyCoordinator();
  HttpOverrides.global = ProxyHttpOverrides(coordinator);
  unawaited(coordinator.start());
  return coordinator;
}
