import 'dart:convert';

import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ApiClient _client(MockClient mock) => ApiClient(
  httpClient: mock,
  getBaseUrl: () async => 'https://api.example.com',
  getAccessToken: () async => 'tok',
);

Map<String, dynamic> _decode(String body) =>
    Map<String, dynamic>.from(jsonDecode(body) as Map);

void main() {
  group('MediaHighlightsApi', () {
    test(
      'POSTs snake_case wire payload without consent and parses groups',
      () async {
        http.Request? captured;
        final mock = MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'id': 'hl_1',
              'cache_hit': true,
              'total_count': 2,
              'batch_size': 3,
              'groups': [
                [
                  {
                    'id': 'h1',
                    'cue_index': 1,
                    'start_ms': 1000,
                    'end_ms': 3500,
                    'text': 'Let me sleep on it.',
                    'translation': '让我考虑一晚。',
                    'reusable_chunk': 'sleep on it',
                    'difficulty': 'intermediate',
                    'note': 'Natural idiom for delaying a decision.',
                  },
                  {
                    'id': 'h2',
                    'cue_index': 3,
                    'start_ms': 5000,
                    'end_ms': 7200,
                    'text': 'Fair enough.',
                    'translation': null,
                    'reusable_chunk': 'Fair enough',
                    'difficulty': 'beginner',
                    'note': null,
                  },
                ],
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final api = MediaHighlightsApi(_client(mock));
        final result = await api.fetchHighlights(
          language: 'en-US',
          nativeLanguage: 'zh-CN',
          lines: const [
            MediaHighlightLineInput(
              index: 0,
              startMs: 0,
              endMs: 900,
              text: 'Hello there.',
            ),
            MediaHighlightLineInput(
              index: 1,
              startMs: 1000,
              endMs: 3500,
              text: 'Let me sleep on it.',
              translation: '让我考虑一晚。',
            ),
          ],
        );

        expect(captured!.method, 'POST');
        expect(captured!.url.path, '/api/v1/ai/media_highlights');
        final body = _decode(captured!.body);
        expect(body.containsKey('consent'), isFalse);
        expect(body['language'], 'en-US');
        expect(body['native_language'], 'zh-CN');
        final lines = (body['lines'] as List).cast<Map<String, dynamic>>();
        expect(lines, hasLength(2));
        expect(lines.first.containsKey('translation'), isFalse);
        expect(lines[1]['start_ms'], 1000);
        expect(lines[1]['end_ms'], 3500);
        expect(lines[1]['translation'], '让我考虑一晚。');

        expect(result.id, 'hl_1');
        expect(result.cacheHit, isTrue);
        expect(result.totalCount, 2);
        expect(result.batchSize, 3);
        expect(result.groups, hasLength(1));
        expect(result.groups.first.first.reusableChunk, 'sleep on it');
        expect(result.groups.first.first.cueIndex, 1);
        expect(result.groups.first[1].translation, isNull);
      },
    );

    test('DELETEs /api/v1/ai/media_highlights/:id', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({'deleted': true, 'id': 'hl/1'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = MediaHighlightsApi(_client(mock));
      final deleted = await api.deleteHighlights('hl/1');

      expect(captured!.method, 'DELETE');
      expect(captured!.url.path, '/api/v1/ai/media_highlights/hl%2F1');
      expect(deleted.deleted, isTrue);
      expect(deleted.id, 'hl/1');
    });

    test('capMediaHighlightsLines enforces 1500 line cap', () {
      final lines = [
        for (var i = 0; i < 1600; i++)
          MediaHighlightLineInput(
            index: i,
            startMs: i * 1000,
            endMs: (i + 1) * 1000,
            text: 'Line $i',
          ),
      ];
      final capped = capMediaHighlightsLines(lines, language: 'en');
      expect(capped, hasLength(kMediaHighlightsMaxLines));
      expect(capped.last.index, kMediaHighlightsMaxLines - 1);
    });

    test('capMediaHighlightsLines enforces 512 KiB UTF-8 payload cap', () {
      final bigLine = '你' * 1000;
      final lines = [
        for (var i = 0; i < 400; i++)
          MediaHighlightLineInput(
            index: i,
            startMs: i * 1000,
            endMs: (i + 1) * 1000,
            text: bigLine,
          ),
      ];
      final capped = capMediaHighlightsLines(
        lines,
        language: 'zh-CN',
        nativeLanguage: 'en-US',
      );
      final encodedBytes = utf8
          .encode(
            jsonEncode({
              'language': 'zh-CN',
              'native_language': 'en-US',
              'lines': [
                for (final line in capped)
                  {
                    'index': line.index,
                    'start_ms': line.startMs,
                    'end_ms': line.endMs,
                    'text': line.text,
                  },
              ],
            }),
          )
          .length;
      expect(capped.length, lessThan(lines.length));
      expect(encodedBytes, lessThanOrEqualTo(kMediaHighlightsMaxBytes));
    });
  });
}
