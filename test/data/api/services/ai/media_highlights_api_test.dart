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
  group('MediaHighlightsApi v2', () {
    test(
      'POSTs version v2 snake_case payload and parses sorted segments',
      () async {
        http.Request? captured;
        final mock = MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'id': 'hl_v2',
              'cache_hit': true,
              'version': 'media_highlights:v2',
              'total_count': 2,
              'segments': [
                {
                  'id': 'hl-4-5',
                  'start_cue_index': 4,
                  'end_cue_index': 5,
                  'start_ms': 13000,
                  'end_ms': 20500,
                  'reusable_chunk': ' attention capture ',
                  'note': ' Common phrase for media competition. ',
                },
                {
                  'id': 'hl-1-1',
                  'start_cue_index': 1,
                  'end_cue_index': 1,
                  'start_ms': 2000,
                  'end_ms': 5000,
                  'reusable_chunk': '   ',
                  'note': '',
                },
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
              startMs: 2000,
              endMs: 5000,
              text: 'Fair enough.',
              translation: '有道理。',
            ),
          ],
        );

        expect(captured!.method, 'POST');
        expect(captured!.url.path, '/api/v1/ai/media_highlights');
        final body = _decode(captured!.body);
        expect(body['version'], 'v2');
        expect(body['language'], 'en-US');
        expect(body['native_language'], 'zh-CN');
        expect(body.containsKey('consent'), isFalse);

        expect(result.id, 'hl_v2');
        expect(result.cacheHit, isTrue);
        expect(result.version, 'media_highlights:v2');
        expect(result.totalCount, 2);
        expect(result.segments, hasLength(2));
        expect(result.segments[0].id, 'hl-1-1');
        expect(result.segments[0].reusableChunk, isNull);
        expect(result.segments[0].note, isNull);
        expect(result.segments[0].hasInfo, isFalse);
        expect(result.segments[1].id, 'hl-4-5');
        expect(result.segments[1].startCueIndex, 4);
        expect(result.segments[1].endCueIndex, 5);
        expect(result.segments[1].lineCount, 2);
        expect(result.segments[1].isMultiLine, isTrue);
        expect(result.segments[1].reusableChunk, 'attention capture');
        expect(result.segments[1].note, 'Common phrase for media competition.');
        expect(result.segments[1].hasInfo, isTrue);
      },
    );

    test('drops invalid, reversed, and overlapping segments safely', () {
      final response = MediaHighlightsResponse.fromJson({
        'id': 'hl_bad',
        'cache_hit': false,
        'version': 'media_highlights:v2',
        'segments': [
          {
            'id': '',
            'start_cue_index': 0,
            'end_cue_index': 0,
            'start_ms': 0,
            'end_ms': 1000,
          },
          {
            'id': 'hl-neg',
            'start_cue_index': -1,
            'end_cue_index': 0,
            'start_ms': 0,
            'end_ms': 1000,
          },
          {
            'id': 'hl-rev-cue',
            'start_cue_index': 3,
            'end_cue_index': 2,
            'start_ms': 1000,
            'end_ms': 2000,
          },
          {
            'id': 'hl-rev-time',
            'start_cue_index': 0,
            'end_cue_index': 0,
            'start_ms': 2000,
            'end_ms': 1999,
          },
          {
            'id': 'hl-1-2',
            'start_cue_index': 1,
            'end_cue_index': 2,
            'start_ms': 1000,
            'end_ms': 4000,
          },
          {
            'id': 'hl-2-3-overlap-cue',
            'start_cue_index': 2,
            'end_cue_index': 3,
            'start_ms': 4000,
            'end_ms': 6000,
          },
          {
            'id': 'hl-3-4-overlap-time',
            'start_cue_index': 3,
            'end_cue_index': 4,
            'start_ms': 3500,
            'end_ms': 7000,
          },
          {
            'id': 'hl-5-6',
            'start_cue_index': 5,
            'end_cue_index': 6,
            'start_ms': 7000,
            'end_ms': 10000,
          },
          {
            'id': 'hl-7-7-zero-dur',
            'start_cue_index': 7,
            'end_cue_index': 7,
            'start_ms': 11000,
            'end_ms': 11000,
          },
        ],
      });

      expect(response.segments.map((s) => s.id).toList(), [
        'hl-1-2',
        'hl-5-6',
        'hl-7-7-zero-dur',
      ]);
      expect(response.segments.last.containsMs(11000), isTrue);
      expect(response.segments.last.containsMs(11001), isFalse);
      final grounded = groundMediaHighlightSegments(response.segments, 6);
      expect(grounded.map((s) => s.id).toList(), ['hl-1-2']);
    });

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
              'version': 'v2',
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
