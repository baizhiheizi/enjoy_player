import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/features/update/application/update_providers.dart';
import 'package:enjoy_player/features/update/data/version_manifest_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  test('parses latest.json assets and minSupportedVersion', () async {
    final client = MockClient((request) async {
      return http.Response('''
{
  "version": "0.2.0",
  "build": 42,
  "minSupportedVersion": "0.1.5",
  "notes": "Hello",
  "assets": {
    "android_arm64_v8a": {
      "url": "https://dl.enjoy.bot/player/0.2.0/EnjoyPlayer-v0.2.0-arm64-v8a.apk",
      "sha256": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
}
''', 200);
    });

    final repo = VersionManifestRepository(
      client: client,
      manifestUrl: 'https://example.test/latest.json',
    );
    final manifest = await repo.fetchLatest();
    expect(manifest, isNotNull);
    expect(manifest!.version, '0.2.0');
    expect(manifest.build, 42);
    expect(manifest.minSupportedVersion, '0.1.5');
    expect(manifest.notes, 'Hello');
    expect(manifest.assets['android_arm64_v8a']?.url, contains('arm64'));
  });

  test('returns null on HTTP error', () async {
    final client = MockClient((_) async => http.Response('', 500));
    final repo = VersionManifestRepository(client: client);
    expect(await repo.fetchLatest(), isNull);
  });

  test(
    'drops non-HTTPS assets and normalizes invalid SHA-256 to null',
    () async {
      final client = MockClient((request) async {
        return http.Response('''
{
  "version": "0.2.0",
  "build": 42,
  "minSupportedVersion": "0.1.5",
  "notes": "",
  "assets": {
    "android_insecure": {
      "url": "http://dl.enjoy.bot/insecure.apk",
      "sha256": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    },
    "android_bad_sha": {
      "url": "https://dl.enjoy.bot/bad-sha.apk",
      "sha256": "not-valid-hex"
    }
  }
}
''', 200);
      });

      final repo = VersionManifestRepository(
        client: client,
        manifestUrl: 'https://example.test/latest.json',
      );
      final manifest = await repo.fetchLatest();
      expect(manifest, isNotNull);
      expect(manifest!.assets.containsKey('android_insecure'), isFalse);
      expect(manifest.assets['android_bad_sha']?.sha256, isNull);
    },
  );

  test(
    'retries transient 503 and uses injected pooled httpClientProvider',
    () async {
      var calls = 0;
      final mock = MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('busy', 503);
        return http.Response('''
{
  "version": "0.3.0",
  "build": 9,
  "minSupportedVersion": "0.1.0",
  "notes": "",
  "assets": {}
}
''', 200);
      });

      final repo = VersionManifestRepository(
        client: mock,
        manifestUrl: 'https://example.test/latest.json',
        retryDelay: (_, _) async {},
      );
      final manifest = await repo.fetchLatest();
      expect(manifest?.version, '0.3.0');
      expect(calls, 2);

      var pooledCalls = 0;
      final pooledMock = MockClient((_) async {
        pooledCalls++;
        return http.Response('', 404);
      });
      final container = ProviderContainer(
        overrides: [httpClientProvider.overrideWithValue(pooledMock)],
      );
      addTearDown(container.dispose);

      final wiredRepo = container.read(versionManifestRepositoryProvider);
      expect(await wiredRepo.fetchLatest(), isNull);
      expect(pooledCalls, 1);
    },
  );
}
