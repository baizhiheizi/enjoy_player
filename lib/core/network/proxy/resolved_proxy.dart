import 'dart:io';

import 'package:enjoy_player/core/utils/list_equality.dart';

final class ProxyEndpoint {
  const ProxyEndpoint(this.host, this.port, [this.userInfo]);

  final String host;
  final int port;
  final String? userInfo;

  bool get hasCredentials => userInfo != null && userInfo!.isNotEmpty;

  String? get username {
    final info = userInfo;
    if (info == null || info.isEmpty) return null;
    final colon = info.indexOf(':');
    final raw = colon >= 0 ? info.substring(0, colon) : info;
    return raw.isEmpty ? null : raw;
  }

  String? get password {
    final info = userInfo;
    if (info == null || info.isEmpty) return null;
    final colon = info.indexOf(':');
    if (colon < 0) return '';
    return info.substring(colon + 1);
  }

  String toDirective() => '$host:$port';

  @override
  String toString() => '$host:$port';

  @override
  bool operator ==(Object other) =>
      other is ProxyEndpoint &&
      other.host == host &&
      other.port == port &&
      other.userInfo == userInfo;

  @override
  int get hashCode => Object.hash(host, port, userInfo);
}

const String kBlockedProxyDirective = 'PROXY 127.0.0.1:0';

final class ResolvedProxy {
  const ResolvedProxy({
    this.http,
    this.https,
    this.bypass = const [],
    this.source = 'none',
    this.blocked = false,
  });

  static const ResolvedProxy none = ResolvedProxy();

  final ProxyEndpoint? http;
  final ProxyEndpoint? https;
  final List<String> bypass;
  final String source;
  final bool blocked;

  bool get isEmpty => http == null && https == null && !blocked;

  ProxyEndpoint? credentialEndpointFor(String host, int port) {
    final target = host.toLowerCase();
    for (final endpoint in <ProxyEndpoint?>[https, http]) {
      if (endpoint == null || !endpoint.hasCredentials) continue;
      if (endpoint.port == port && endpoint.host.toLowerCase() == target) {
        return endpoint;
      }
    }
    return null;
  }

  String findProxy(Uri uri) {
    final host = uri.host;
    if (host.isEmpty || isLoopbackHost(host) || bypassesHost(host)) {
      return 'DIRECT';
    }
    if (blocked) return kBlockedProxyDirective;
    final endpoint = uri.scheme == 'https' ? (https ?? http) : (http ?? https);
    return endpoint == null ? 'DIRECT' : 'PROXY ${endpoint.toDirective()}';
  }

  bool bypassesHost(String host) {
    final h = host.toLowerCase();
    for (final raw in bypass) {
      final rule = raw.trim().toLowerCase();
      if (rule.isEmpty) continue;
      if (rule == '<local>') {
        if (!h.contains('.') && !h.contains(':')) return true;
        continue;
      }
      if (rule.startsWith('*.')) {
        final suffix = rule.substring(1);
        if (h.endsWith(suffix) || h == rule.substring(2)) return true;
      } else if (rule.startsWith('.')) {
        if (h.endsWith(rule) || h == rule.substring(1)) return true;
      } else if (rule.endsWith('*')) {
        if (h.startsWith(rule.substring(0, rule.length - 1))) return true;
      } else if (h == rule) {
        return true;
      }
    }
    return false;
  }

  String describe() {
    if (blocked) return 'blocked source=$source';
    if (isEmpty) return 'direct source=$source';
    final parts = <String>[
      if (http != null) 'http=$http',
      if (https != null) 'https=$https',
    ];
    return 'proxy source=$source ${parts.join(' ')}';
  }

  @override
  bool operator ==(Object other) =>
      other is ResolvedProxy &&
      other.http == http &&
      other.https == https &&
      other.source == source &&
      other.blocked == blocked &&
      listEquals(other.bypass, bypass);

  @override
  int get hashCode =>
      Object.hash(http, https, source, blocked, Object.hashAll(bypass));
}

bool isLoopbackHost(String host) {
  if (host.toLowerCase() == 'localhost') return true;
  final address = InternetAddress.tryParse(host);
  return address != null && address.isLoopback;
}
