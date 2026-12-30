import 'dart:convert';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/case_conversion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';

ApiClient _buildClient(MockClient mock) => ApiClient(
  httpClient: mock,
  getBaseUrl: () async => 'https://api.example.com',
  getAccessToken: () async => 'token',
);

void main() {
  group('ApiClient HTTP method dispatcher', () {
    test('PATCH uses _client.patch with snake-case body keys', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({'updated': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      await _buildClient(mock).patchJson(
        '/audios/1',
        body: {'displayTitle': 'hi', 'authorName': 'ann'},
      );

      expect(captured, isNotNull);
      expect(captured!.method, 'PATCH');
      expect(captured!.body, contains('"display_title":"hi"'));
      expect(captured!.body, contains('"author_name":"ann"'));
    });

    test('DELETE forwards to _client.delete with empty body', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response('', 204);
      });

      final result = await _buildClient(mock).deleteJson('/audios/1');
      expect(captured, isNotNull);
      expect(captured!.method, 'DELETE');
      expect(result, isEmpty);
    });
  });

  group('ApiClient query parameter translation', () {
    test('camelCase query keys are snake-cased in the outgoing URI', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      await _buildClient(
        mock,
      ).getJson('/x', queryParameters: {'updatedAfter': '2024-01-01'});

      expect(captured, isNotNull);
      expect(
        captured!.url.queryParameters,
        containsPair('updated_after', '2024-01-01'),
      );
    });

    test(
      'multi-uppercase keys (e.g. fooBarBaz) snake_case with underscores',
      () async {
        http.Request? captured;
        final mock = MockClient((request) async {
          captured = request;
          return http.Response('{}', 200);
        });

        await _buildClient(
          mock,
        ).getJson('/x', queryParameters: {'fooBarBaz': 'v'});

        expect(captured!.url.queryParameters['foo_bar_baz'], 'v');
      },
    );
  });

  group('ApiClient base URL normalization', () {
    test('a multi-slash base resolves to the same absolute API URL', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response('{}', 200);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com//',
        getAccessToken: () async => 'token',
      );

      await client.getJson('/api/v1/mine/videos');

      expect(
        captured!.url.toString(),
        'https://api.example.com/api/v1/mine/videos',
      );
    });
  });

  group('ApiClient 401 refresh-retry', () {
    test(
      'retries once after refresh succeeds, then returns the body',
      () async {
        var attempts = 0;
        final mock = MockClient((request) async {
          attempts++;
          if (attempts == 1) {
            return http.Response(jsonEncode({'error': 'expired'}), 401);
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        });

        var refreshCalls = 0;
        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => 'token-after-refresh',
          refreshAccessToken: () async {
            refreshCalls++;
            return true;
          },
        );

        final body = await client.getJson('/me');
        expect(attempts, 2);
        expect(refreshCalls, 1);
        expect(body['ok'], isTrue);
      },
    );

    test(
      'does not loop forever: surfaces 401 ApiException when refresh fails',
      () async {
        var refreshCalls = 0;
        var httpCalls = 0;
        final mock = MockClient((_) async {
          httpCalls++;
          return http.Response('{}', 401);
        });

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => 'token',
          refreshAccessToken: () async {
            refreshCalls++;
            return false;
          },
        );

        Object? caught;
        try {
          await client.getJson('/me');
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiException>());
        expect((caught as ApiException).statusCode, 401);
        expect(refreshCalls, 1);
        expect(
          httpCalls,
          1,
          reason: 'one HTTP attempt, refresh fails → no second call',
        );
      },
    );
  });

  group('ApiClient getJsonList', () {
    test('decodes a JSON array of objects', () async {
      final mock = MockClient((_) async {
        return http.Response(
          jsonEncode([
            {'id': 1, 'title': 'a'},
            {'id': 2, 'title': 'b'},
          ]),
          200,
        );
      });

      final out = await _buildClient(mock).getJsonList('/audios');
      expect(out, hasLength(2));
      expect(out.first['title'], 'a');
    });

    test('throws ApiException when the body is not a JSON array', () async {
      final mock = MockClient((_) async {
        return http.Response(jsonEncode({'not': 'array'}), 200);
      });

      expect(
        () => _buildClient(mock).getJsonList('/audios'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Expected JSON array',
          ),
        ),
      );
    });

    test(
      'throws ApiException when the body is an array of non-objects',
      () async {
        final mock = MockClient((_) async {
          return http.Response(jsonEncode(['a', 'b']), 200);
        });

        expect(
          () => _buildClient(mock).getJsonList('/audios'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              'Array element is not an object',
            ),
          ),
        );
      },
    );

    test(
      'retries once after 401 refresh succeeds and returns the decoded array',
      () async {
        var attempts = 0;
        final mock = MockClient((request) async {
          attempts++;
          if (attempts == 1) {
            return http.Response(jsonEncode({'error': 'expired'}), 401);
          }
          return http.Response(
            jsonEncode([
              {'id': 1, 'title': 'refreshed'},
            ]),
            200,
          );
        });

        var refreshCalls = 0;
        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => 'token-after-refresh',
          refreshAccessToken: () async {
            refreshCalls++;
            return true;
          },
        );

        final body = await client.getJsonList('/audios');
        expect(attempts, 2);
        expect(refreshCalls, 1);
        expect(body, hasLength(1));
        expect(body.single['title'], 'refreshed');
      },
    );

    test(
      'does not loop forever: surfaces 401 ApiException when refresh fails',
      () async {
        var refreshCalls = 0;
        var httpCalls = 0;
        final mock = MockClient((_) async {
          httpCalls++;
          return http.Response('{}', 401);
        });

        final client = ApiClient(
          httpClient: mock,
          getBaseUrl: () async => 'https://api.example.com',
          getAccessToken: () async => 'token',
          refreshAccessToken: () async {
            refreshCalls++;
            return false;
          },
        );

        Object? caught;
        try {
          await client.getJsonList('/audios');
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<ApiException>());
        expect((caught as ApiException).statusCode, 401);
        expect(refreshCalls, 1);
        expect(httpCalls, 1);
      },
    );
  });

  group('ApiClient putBytesAbsolute', () {
    test('sends a PUT to the absolute URL with custom headers', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response.bytes(const <int>[], 200);
      });

      await _buildClient(mock).putBytesAbsolute(
        Uri.parse('https://storage.example.com/upload/abc'),
        bytes: const [1, 2, 3],
        headers: const {'X-Test': 'yes'},
      );

      expect(captured, isNotNull);
      expect(captured!.method, 'PUT');
      expect(captured!.url.host, 'storage.example.com');
      expect(captured!.headers['X-Test'], 'yes');
      expect(captured!.bodyBytes, [1, 2, 3]);
    });

    test(
      'throws ApiException when the storage backend returns non-2xx',
      () async {
        final mock = MockClient((_) async {
          return http.Response.bytes(utf8.encode('forbidden'), 403);
        });

        expect(
          () => _buildClient(mock).putBytesAbsolute(
            Uri.parse('https://storage.example.com/upload/abc'),
            bytes: const [1, 2, 3],
          ),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
          ),
        );
      },
    );

    test(
      'does not attach a bearer token (storage uses direct-upload headers)',
      () async {
        http.Request? captured;
        final mock = MockClient((request) async {
          captured = request;
          return http.Response.bytes(const <int>[], 200);
        });

        await _buildClient(mock).putBytesAbsolute(
          Uri.parse('https://storage.example.com/upload/abc'),
          bytes: const [1, 2, 3],
        );

        expect(captured, isNotNull);
        expect(captured!.headers.containsKey('Authorization'), isFalse);
      },
    );
  });

  group('ApiClient error responses', () {
    test('non-JSON body → ApiException.body holds the raw text', () async {
      final mock = MockClient((_) async {
        return http.Response('Bad Gateway from upstream', 502);
      });

      try {
        await _buildClient(mock).getJson('/x');
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.statusCode, 502);
        expect(e.body, 'Bad Gateway from upstream');
      }
    });

    test('JSON body → ApiException.body is decoded into a map/list', () async {
      final mock = MockClient((_) async {
        return http.Response(jsonEncode({'error': 'oops'}), 422);
      });

      try {
        await _buildClient(mock).getJson('/x');
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.statusCode, 422);
        expect(e.body, {'error': 'oops'});
      }
    });

    test('empty body → ApiException.body is null', () async {
      final mock = MockClient((_) async => http.Response('', 500));

      try {
        await _buildClient(mock).getJson('/x');
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.statusCode, 500);
        expect(e.body, isNull);
      }
    });
  });

  group('ApiClient response body decoding', () {
    test(
      'success-path decode falls back to raw text when response is not JSON',
      () async {
        final mock = MockClient((_) async {
          return http.Response(
            '"plain string response"',
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        expect(
          () => _buildClient(mock).getJson('/x'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              'Expected JSON object',
            ),
          ),
        );
      },
    );
  });

  group('ApiClient URL handling', () {
    test('a single trailing slash is stripped from the base URL', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response('{}', 200);
      });

      final client = ApiClient(
        httpClient: mock,
        getBaseUrl: () async => 'https://api.example.com/',
        getAccessToken: () async => 'token',
      );

      await client.getJson('/me');
      expect(captured!.url.path, '/me');
    });

    test(
      'HTTP INFO logs strip query strings while sending them on the wire',
      () async {
        http.Request? captured;
        final mock = MockClient((request) async {
          captured = request;
          return http.Response('{}', 200);
        });
        final logger = Logger('api');
        final records = <LogRecord>[];
        final sub = logger.onRecord.listen(records.add);
        addTearDown(sub.cancel);

        await _buildClient(mock).getJson(
          '/api/v1/items',
          queryParameters: {'token': 'super-secret-query-value', 'page': '2'},
        );

        expect(
          captured!.url.queryParameters['token'],
          'super-secret-query-value',
        );
        expect(records, isNotEmpty);
        for (final record in records) {
          expect(
            record.message,
            contains('https://api.example.com/api/v1/items'),
          );
          expect(record.message, isNot(contains('super-secret-query-value')));
          expect(record.message, isNot(contains('?')));
        }
      },
    );
  });

  group('ApiClient gated isolate JSON encoding', () {
    test('detects nested large lists/maps below shallow top-level keys', () {
      expect(shouldEncodeJsonInIsolateForTest({'ok': true}), isFalse);

      final nestedLarge = <String, dynamic>{
        'items': List.generate(
          400,
          (i) => 'payload-item-$i-with-enough-bytes-to-exceed-16kb-threshold',
        ),
      };
      expect(shouldEncodeJsonInIsolateForTest(nestedLarge), isTrue);
    });

    test(
      'postSseStream sends snake-cased UTF-8 JSON for small and large bodies',
      () async {
        final bodies = <List<int>>[];
        final mock = MockClient.streaming((request, bodyStream) async {
          bodies.add(await bodyStream.toBytes());
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('data: ok\n\n')),
            200,
          );
        });

        final client = _buildClient(mock);
        final smallBody = {'userName': 'alice', 'maxTokens': 10};
        final smallRes = await client.postSseStream('/chat', body: smallBody);
        await smallRes.stream.drain<void>();

        final largeBody = <String, dynamic>{
          'chatId': 'c1',
          'messageItems': List.generate(
            400,
            (i) => {
              'lineText': 'segment-$i-with-padding-to-trigger-isolate-encode',
            },
          ),
        };
        final largeRes = await client.postSseStream('/chat', body: largeBody);
        await largeRes.stream.drain<void>();

        expect(bodies, hasLength(2));
        expect(
          bodies[0],
          equals(utf8.encode(jsonEncode(convertKeysToSnake(smallBody)))),
        );
        expect(
          bodies[1],
          equals(utf8.encode(jsonEncode(convertKeysToSnake(largeBody)))),
        );
      },
    );
  });
}
