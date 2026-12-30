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
import 'package:logging/logging.dart';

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
        var staleHits = 0;
        final allThreeStale = Completer<void>();
        final refreshGate = Completer<void>();
        final seenAuth = <String, List<String?>>{};

        final mock = MockClient.streaming((request, bodyStream) async {
          final bytes = await bodyStream.toBytes();
          final path = request.url.path;
          seenAuth
              .putIfAbsent(path, () => [])
              .add(request.headers['Authorization']);
          if (request.headers['Authorization'] == 'Bearer ${_tok('stale')}') {
            staleHits++;
            if (staleHits == 3 && !allThreeStale.isCompleted) {
              allThreeStale.complete();
            }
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

        await allThreeStale.future;
        await Future<void>.delayed(Duration.zero);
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

  group('Stale 401 session isolation across JSON, upload, and SSE', () {
    test(
      'delayed 401 from account A after account B signs in skips refresh and replay',
      () async {
        final dir = Directory.systemTemp.createTempSync('api_stale_401_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final file = File('${dir.path}/payload.bin')
          ..writeAsBytesSync([1, 2, 3, 4]);

        var sessionGen = 1;
        var currentToken = _tok('acct-a');
        var refreshCalls = 0;
        var totalRequests = 0;

        final mock = MockClient.streaming((_, bodyStream) async {
          totalRequests++;
          await bodyStream.drain<void>();
          // Simulate account switch completing while A's request was in flight.
          sessionGen = 2;
          currentToken = _tok('acct-b');
          final body = StreamController<List<int>>()
            ..add(utf8.encode('{"error":"expired"}'));
          unawaited(body.close());
          return http.StreamedResponse(
            body.stream,
            401,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => currentToken,
          getSessionGeneration: () => sessionGen,
          refreshAccessToken: () async {
            refreshCalls++;
            return true;
          },
        );

        Future<void> expectStale401(Future<Object?> Function() call) async {
          sessionGen = 1;
          currentToken = _tok('acct-a');
          await expectLater(
            call(),
            throwsA(
              isA<ApiException>()
                  .having((e) => e.statusCode, 'code', 401)
                  .having((e) => e.message, 'msg', 'Session changed'),
            ),
          );
        }

        await expectStale401(() => client.getJson('/me'));
        await expectStale401(
          () => client.putBytesJson(
            '/bytes',
            bytes: const [1, 2],
            contentType: 'application/octet-stream',
          ),
        );
        await expectStale401(
          () => client.putFileJson(
            '/file',
            filePath: file.path,
            contentType: 'application/octet-stream',
          ),
        );
        await expectStale401(
          () => client.postMultipartJson(
            '/multi',
            fileFieldName: 'file',
            fileBytes: const [1, 2],
          ),
        );
        await expectStale401(
          () => client.postSseStream('/sse', body: {'a': 1}),
        );

        expect(refreshCalls, 0);
        expect(totalRequests, 5);
      },
    );
  });

  group('postSseStream single-subscription 401 error preservation', () {
    for (final caseSpec in [
      (label: 'refresh fails', refreshOk: false, nextToken: _tok('fresh')),
      (
        label: 'refresh succeeds but token is null',
        refreshOk: true,
        nextToken: '',
      ),
    ]) {
      test(
        'throws typed 401 ApiException (not StateError) when ${caseSpec.label}',
        () async {
          var token = _tok('stale');
          final mock = MockClient.streaming((_, bodyStream) async {
            await bodyStream.drain<void>();
            final controller = StreamController<List<int>>()
              ..add(utf8.encode('{"error":"token expired"}'));
            unawaited(controller.close());
            return http.StreamedResponse(
              controller.stream,
              401,
              headers: {'content-type': 'application/json'},
            );
          });

          final client = ApiClient(
            httpClient: mock,
            getBaseUrl: () async => 'https://api.example.com',
            getAccessToken: () async => token,
            refreshAccessToken: () async {
              token = caseSpec.nextToken;
              return caseSpec.refreshOk;
            },
          );

          await expectLater(
            client.postSseStream('/sse', body: {'prompt': 'hi'}),
            throwsA(
              isA<ApiException>()
                  .having((e) => e.statusCode, 'code', 401)
                  .having((e) => e.body, 'body', {'error': 'token expired'}),
            ),
          );
        },
      );
    }
  });

  group('HttpCancelToken removable listeners', () {
    test(
      'listener count returns to baseline after repeated GET, retry wait, and SSE',
      () async {
        final parentToken = HttpCancelToken();
        var sseCalls = 0;
        final mock = MockClient.streaming((request, bodyStream) async {
          await bodyStream.drain<void>();
          if (request.url.path == '/sse') {
            sseCalls++;
            final controller = StreamController<List<int>>();
            if (sseCalls == 1) {
              controller.add(utf8.encode('data: ok\n\n'));
              unawaited(controller.close());
            }
            return http.StreamedResponse(controller.stream, 200);
          }
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('{"ok":true}')),
            200,
          );
        });

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => _tok('ok'),
          defaultCancelToken: parentToken,
        );

        for (var i = 0; i < 5; i++) {
          await client.getJson('/ping');
          expect(parentToken.listenerCount, 0);
        }

        await defaultRetryDelay(const Duration(milliseconds: 5), parentToken);
        expect(parentToken.listenerCount, 0);

        final completed = await client.postSseStream('/sse');
        await completed.stream.drain<void>();
        expect(parentToken.listenerCount, 0);

        final cancelled = HttpCancelToken();
        final open = await client.postSseStream('/sse', cancelToken: cancelled);
        final sub = open.stream.listen((_) {}, onError: (_) {});
        expect(parentToken.listenerCount, 1);
        expect(cancelled.listenerCount, 1);
        await sub.cancel();
        expect(parentToken.listenerCount, 0);
        expect(cancelled.listenerCount, 0);
      },
    );

    test(
      'listener count returns to baseline after pre-header timeout on initial and replay SSE',
      () async {
        final parentToken = HttpCancelToken();
        var calls = 0;
        final mock = MockClient.streaming((_, bodyStream) async {
          calls++;
          await bodyStream.drain<void>();
          if (calls == 1) {
            await Future<void>.delayed(const Duration(milliseconds: 120));
            return http.StreamedResponse(const Stream.empty(), 200);
          }
          if (calls == 2) {
            final body = StreamController<List<int>>()
              ..add(utf8.encode('{"error":"expired"}'));
            unawaited(body.close());
            return http.StreamedResponse(body.stream, 401);
          }
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return http.StreamedResponse(const Stream.empty(), 200);
        });

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => _tok('ok'),
          refreshAccessToken: () async => true,
          requestTimeout: const Duration(milliseconds: 30),
          defaultCancelToken: parentToken,
        );

        await expectLater(
          client.postSseStream('/sse-initial'),
          throwsA(isA<TimeoutException>()),
        );
        expect(parentToken.listenerCount, 0);

        await expectLater(
          client.postSseStream('/sse-replay'),
          throwsA(isA<TimeoutException>()),
        );
        expect(parentToken.listenerCount, 0);
      },
    );

    test(
      'listener count returns to baseline when postMultipartJson file path is missing',
      () async {
        final parentToken = HttpCancelToken();
        final mock = MockClient((_) async => http.Response('{}', 200));
        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => _tok('ok'),
          defaultCancelToken: parentToken,
        );

        await expectLater(
          client.postMultipartJson(
            '/upload',
            fileFieldName: 'file',
            filePath: '/nonexistent/path/for-test-only.bin',
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(parentToken.listenerCount, 0);
      },
    );
  });

  group('Direct-upload log redaction', () {
    test(
      'putBytesAbsolute redacts signed query params from ClientException logs',
      () async {
        final queryValue = ['signed', 'query', 'redact', 'value'].join('-');
        final signedUrl = Uri.parse(
          'https://storage.example.com/upload/blob?X-Amz-Signature=$queryValue',
        );
        final mock = MockClient((_) async {
          throw http.ClientException('connection reset', signedUrl);
        });
        final logger = Logger('api');
        final records = <LogRecord>[];
        final sub = logger.onRecord.listen(records.add);
        addTearDown(sub.cancel);

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => _tok('ok'),
        );

        await expectLater(
          client.putBytesAbsolute(signedUrl, bytes: const [1, 2, 3]),
          throwsA(isA<http.ClientException>()),
        );

        expect(records, isNotEmpty);
        for (final record in records) {
          expect(record.message, isNot(contains(queryValue)));
          expect(record.error?.toString() ?? '', isNot(contains(queryValue)));
        }
      },
    );
  });
}
