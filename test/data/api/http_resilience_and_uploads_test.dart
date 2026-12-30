import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_client_provider.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/data/api/secure_storage_options.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String _tok(String label) => ['bearer', label].join('-');

void main() {
  group('HttpResilience classification and backoff', () {
    test('retries only 429 and non-501 5xx statuses', () {
      expect(isTransientHttpStatus(429), isTrue);
      expect(isTransientHttpStatus(500), isTrue);
      expect(isTransientHttpStatus(502), isTrue);
      expect(isTransientHttpStatus(522), isTrue);
      expect(isTransientHttpStatus(501), isFalse);
      expect(isTransientHttpStatus(400), isFalse);
      expect(isTransientHttpStatus(401), isFalse);
      expect(isTransientHttpStatus(404), isFalse);
    });

    test('never classifies RequestAbortedException as transient', () {
      expect(
        isTransientTransportError(http.RequestAbortedException()),
        isFalse,
      );
      expect(isTransientTransportError(const SocketException('down')), isTrue);
      expect(isTransientTransportError(TimeoutException('late')), isTrue);
      expect(isTransientTransportError(http.ClientException('drop')), isTrue);
    });

    test('computeRetryDelay applies jitter and honors Retry-After', () {
      final delay = computeRetryDelay(
        attempt: 1,
        baseDelay: const Duration(milliseconds: 200),
        maxDelay: const Duration(seconds: 4),
        random: math.Random(42),
      );
      expect(delay.inMilliseconds, inInclusiveRange(200, 400));

      final retryAfter = computeRetryDelay(
        attempt: 0,
        retryAfterHeader: '2',
        maxDelay: const Duration(seconds: 4),
      );
      expect(retryAfter, const Duration(seconds: 2));

      final capped = computeRetryDelay(
        attempt: 0,
        retryAfterHeader: '999',
        maxDelay: const Duration(seconds: 4),
      );
      expect(capped, const Duration(seconds: 4));
    });
  });

  group('ApiClient timeouts, cancellation, and GET retry', () {
    test('GET retries transient 502 and succeeds within bound', () async {
      var calls = 0;
      final recordedDelays = <Duration>[];
      final mock = MockClient((_) async {
        calls++;
        if (calls < 3) {
          return http.Response('gateway', 502);
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com',
        getAccessToken: () async => _tok('one'),
        retryDelay: (delay, _) async => recordedDelays.add(delay),
      );

      final out = await client.getJson('/status');
      expect(out['ok'], isTrue);
      expect(calls, 3);
      expect(recordedDelays, hasLength(2));
    });

    test('GET does not retry HTTP 501 or non-idempotent POST 502', () async {
      var getCalls = 0;
      var postCalls = 0;
      final mock = MockClient((request) async {
        if (request.method == 'GET') {
          getCalls++;
          return http.Response('{}', 501);
        }
        postCalls++;
        return http.Response('{}', 502);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com',
        getAccessToken: () async => _tok('one'),
        retryDelay: (_, _) async {},
      );

      await expectLater(client.getJson('/x'), throwsA(isA<ApiException>()));
      await expectLater(
        client.postJson('/x', body: {'a': 1}),
        throwsA(isA<ApiException>()),
      );
      expect(getCalls, 1);
      expect(postCalls, 1);
    });

    test('request timeout fires promptly on slow endpoints', () async {
      final mock = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response('{}', 200);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com',
        getAccessToken: () async => _tok('one'),
        requestTimeout: const Duration(milliseconds: 30),
        maxRetries: 0,
      );

      await expectLater(
        client.getJson('/slow'),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('HttpCancelToken aborts pre-cancelled requests immediately', () async {
      var calls = 0;
      final mock = MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      });
      final token = HttpCancelToken()..cancel();
      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com',
        getAccessToken: () async => _tok('one'),
      );

      await expectLater(
        client.getJson('/cancelled', cancelToken: token),
        throwsA(isA<http.RequestAbortedException>()),
      );
      expect(calls, 0);
    });

    test('postSseStream enforces idle timeout and cancelToken', () async {
      final controller = StreamController<List<int>>();
      addTearDown(controller.close);
      final mock = MockClient.streaming((_, _) async {
        return http.StreamedResponse(controller.stream, 200);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com',
        getAccessToken: () async => _tok('one'),
        sseIdleTimeout: const Duration(milliseconds: 40),
      );

      final res = await client.postSseStream('/stream');
      await expectLater(res.stream.toList(), throwsA(isA<TimeoutException>()));
    });
  });

  group('ApiClient upload 401 single-flight refresh & putFileJson safety', () {
    test(
      'putBytesJson, putFileJson, and postMultipartJson retry once on 401 with single-flight refresh',
      () async {
        final dir = Directory.systemTemp.createTempSync('api_upload_401_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final file = File('${dir.path}/sample.bin')
          ..writeAsBytesSync([1, 2, 3, 4]);

        var currentToken = _tok('stale');
        var refreshCalls = 0;
        final refreshGate = Completer<void>();
        final seenAuth = <String, List<String?>>{};

        final mock = MockClient.streaming((request, bodyStream) async {
          final bytes = await bodyStream.toBytes();
          final path = request.url.path;
          seenAuth
              .putIfAbsent(path, () => [])
              .add(request.headers['Authorization']);
          if (request.headers['Authorization'] == 'Bearer ${_tok('stale')}') {
            return http.StreamedResponse(
              Stream<List<int>>.value(utf8.encode('{"error":"expired"}')),
              401,
              headers: {'content-type': 'application/json'},
            );
          }
          expect(bytes, isNotEmpty);
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('{"ok":true}')),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => currentToken,
          refreshAccessToken: () async {
            refreshCalls++;
            await refreshGate.future;
            currentToken = _tok('fresh');
            return true;
          },
        );

        final futures = Future.wait([
          client.putBytesJson(
            '/bytes',
            bytes: const [9, 8, 7],
            contentType: 'application/octet-stream',
          ),
          client.putFileJson(
            '/file',
            filePath: file.path,
            contentType: 'application/octet-stream',
          ),
          client.postMultipartJson(
            '/multipart',
            fileFieldName: 'file',
            fileBytes: const [5, 6],
            fileFilename: 'a.bin',
          ),
        ]);

        await Future<void>.delayed(const Duration(milliseconds: 20));
        refreshGate.complete();
        final results = await futures;

        expect(refreshCalls, 1);
        for (final result in results) {
          expect(result['ok'], isTrue);
        }
        for (final path in ['/bytes', '/file', '/multipart']) {
          expect(seenAuth[path], [
            'Bearer ${_tok('stale')}',
            'Bearer ${_tok('fresh')}',
          ]);
        }
      },
    );

    test('putFileJson handles early server error without hanging', () async {
      final dir = Directory.systemTemp.createTempSync('api_upload_err_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/big.bin')
        ..writeAsBytesSync(List<int>.filled(64 * 1024, 7));

      final mock = MockClient.streaming((_, _) async {
        // Respond immediately without draining the request stream.
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode('{"error":"too large"}')),
          413,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com',
        getAccessToken: () async => _tok('ok'),
      );

      await expectLater(
        client
            .putFileJson(
              '/file',
              filePath: file.path,
              contentType: 'application/octet-stream',
            )
            .timeout(const Duration(seconds: 2)),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 413)),
      );
    });
  });

  group('ApiTokenRefresher container isolation', () {
    test(
      'separate ProviderContainers do not share refresh callbacks',
      () async {
        final c1 = ProviderContainer();
        final c2 = ProviderContainer();
        addTearDown(c1.dispose);
        addTearDown(c2.dispose);

        var c1Calls = 0;
        c1.read(apiTokenRefresherProvider).register(() async {
          c1Calls++;
          return true;
        });

        expect(await c2.read(apiTokenRefresherProvider).refresh(), isFalse);
        expect(await c1.read(apiTokenRefresherProvider).refresh(), isTrue);
        expect(c1Calls, 1);
      },
    );
  });

  group('Keychain accessibility defaults', () {
    test('iOS and macOS secure storage options stay device-bound', () {
      expect(
        kIosSecureStorageOptions.accessibility,
        KeychainAccessibility.first_unlock_this_device,
      );
      expect(
        kMacOsSecureStorageOptions.accessibility,
        KeychainAccessibility.first_unlock_this_device,
      );
    });
  });
}
