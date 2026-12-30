/// Fetches and parses the remote `latest.json` update manifest.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/features/update/data/checksum_verifier.dart';
import 'package:enjoy_player/features/update/domain/update_types.dart';

final _log = logNamed('update.manifest');

class VersionManifestRepository {
  VersionManifestRepository({
    http.Client? client,
    String? manifestUrl,
    this._timeout = kManifestRequestTimeout,
    this._maxRetries = kDefaultGetMaxRetries,
    this._retryDelay,
    this._random,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _manifestUrl = manifestUrl ?? kEnjoyPlayerLatestJsonUrl;

  final http.Client _client;
  final bool _ownsClient;
  final String _manifestUrl;
  final Duration _timeout;
  final int _maxRetries;
  final RetryDelayFn? _retryDelay;
  final math.Random? _random;

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Future<ReleaseManifest?> fetchLatest({HttpCancelToken? cancelToken}) async {
    try {
      final response = await sendGetWithRetry(
        client: _client,
        uri: Uri.parse(_manifestUrl),
        timeout: _timeout,
        maxRetries: _maxRetries,
        cancelToken: cancelToken,
        retryDelay: _retryDelay,
        random: _random,
      );
      if (response.statusCode != 200) {
        _log.warning('manifest HTTP ${response.statusCode}');
        return null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      return _parseManifest(decoded);
    } catch (e, st) {
      _log.warning('manifest fetch failed', e, st);
      return null;
    }
  }

  ReleaseManifest? _parseManifest(Map<String, dynamic> json) {
    final version = json['version'] as String?;
    if (version == null || version.isEmpty) return null;
    final build = json['build'];
    final minSupported = (json['minSupportedVersion'] as String?) ?? version;
    final notes = (json['notes'] as String?) ?? '';
    final assetsRaw = json['assets'];
    if (assetsRaw is! Map<String, dynamic>) return null;

    final assets = <String, PlatformAsset>{};
    for (final entry in assetsRaw.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;
      final url = value['url'] as String?;
      if (url == null || url.isEmpty) continue;
      final uri = Uri.tryParse(url.trim());
      if (uri == null ||
          uri.scheme.toLowerCase() != 'https' ||
          uri.host.isEmpty) {
        _log.warning('ignoring non-HTTPS update asset ${entry.key}');
        continue;
      }
      final rawSha = value['sha256'];
      assets[entry.key] = PlatformAsset(
        url: uri.toString(),
        sha256: rawSha is String ? normalizeSha256Hex(rawSha) : null,
        file: value['file'] as String?,
      );
    }
    return ReleaseManifest(
      version: version,
      build: build is int ? build : int.tryParse('$build') ?? 0,
      minSupportedVersion: minSupported,
      notes: notes,
      assets: assets,
    );
  }
}
