import 'dart:convert';
import 'dart:typed_data';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/data/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_result.dart';
import 'package:enjoy_player/features/craft/domain/word_boundary_segmenter.dart';
import 'package:enjoy_player/features/discover/data/json_feed_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Isolate.run offloaded codecs and parsers', () {
    test(
      'decodeJsonGated and decodeJsonBytesGated handle large payloads',
      () async {
        final items = [
          for (var i = 0; i < 600; i++) {'i': i, 'text': 'payload-$i'},
        ];
        final body = jsonEncode(items);
        expect(body.length, greaterThan(kGatedJsonDecodeChars));

        final fromString = await decodeJsonGated(body) as List<dynamic>;
        expect(fromString.length, items.length);

        final bytes = Uint8List.fromList(utf8.encode(body));
        final fromBytes = await decodeJsonBytesGated(bytes) as List<dynamic>;
        expect(fromBytes.length, items.length);
      },
    );

    test(
      'subtitle decode, parse, bilingual split, and timeline codec cross isolate gates',
      () async {
        final srtBuffer = StringBuffer();
        for (var i = 0; i < 320; i++) {
          final startSec = (i * 2) % 60;
          final startMin = (i * 2) ~/ 60;
          final endSec = (i * 2 + 1) % 60;
          final endMin = (i * 2 + 1) ~/ 60;
          final sm = startMin.toString().padLeft(2, '0');
          final ss = startSec.toString().padLeft(2, '0');
          final em = endMin.toString().padLeft(2, '0');
          final es = endSec.toString().padLeft(2, '0');
          srtBuffer.writeln(i + 1);
          srtBuffer.writeln('00:$sm:$ss,000 --> 00:$em:$es,000');
          srtBuffer.writeln('Hello line number $i for isolate parsing.');
          srtBuffer.writeln('这是第 $i 行用于测试隔离区解析的字幕。');
          srtBuffer.writeln();
        }
        final srt = srtBuffer.toString();
        expect(srt.length, greaterThan(kParseSubtitleComputeBytes));

        final bytes = Uint8List.fromList(utf8.encode(srt));
        final decoded = await decodeSubtitleBytesGated(bytes);
        expect(decoded.encoding, SubtitleEncoding.utf8);
        expect(decoded.text, srt);

        final lines = await const SubtitleParserFacade().parseWithHintGated(
          decoded.text,
          fileName: 'sample.srt',
        );
        expect(lines.length, 320);

        final split = await splitBilingualLinesGated(
          lines,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        );
        expect(split.isBilingual, isTrue);
        expect(split.primaryLines.length, 320);
        expect(split.secondaryLines.length, 320);

        final encodedTimeline = await encodeTimelineJsonGated(lines);
        expect(encodedTimeline.length, greaterThan(kPreloadTimelineJsonBytes));
        final decodedTimeline = await decodeTimelineJsonGated(encodedTimeline);
        expect(decodedTimeline.length, 320);
      },
    );

    test('parseAssEventsGated parses large ASS payload in isolate', () async {
      final ass = StringBuffer()
        ..writeln('[Script Info]')
        ..writeln('Title: Isolate Test')
        ..writeln('[Events]')
        ..writeln(
          'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
        );
      for (var i = 0; i < 320; i++) {
        ass.writeln(
          'Dialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Line number $i padding text for isolate execution',
        );
      }
      final raw = ass.toString();
      expect(raw.length, greaterThan(kParseSubtitleComputeBytes));

      final events = await SubtitleParserFacade.parseAssEventsGated(raw);
      expect(events.length, 320);
    });

    test(
      'JsonFeedParser.parseGated and parseBytesGated handle large feeds',
      () async {
        final feed = {
          'version': 'https://jsonfeed.org/version/1.1',
          'title': 'Sample - YouTube',
          'home_page_url': 'https://www.youtube.com/channel/UC1234567890',
          'items': [
            for (var i = 0; i < 200; i++)
              {
                'id':
                    'https://www.youtube.com/watch?v=abcde${i.toString().padLeft(6, '0')}',
                'title': 'Episode $i with some extra characters for size gate',
              },
          ],
        };
        final body = jsonEncode(feed);
        expect(body.length, greaterThan(kGatedJsonDecodeChars));

        final parser = JsonFeedParser();
        final fromString = await parser.parseGated(body);
        expect(fromString.displayName, 'Sample');
        expect(fromString.entries.length, 200);

        final fromBytes = await parser.parseBytesGated(
          Uint8List.fromList(utf8.encode(body)),
        );
        expect(fromBytes.entries.length, 200);
      },
    );

    test(
      'buildCraftPrimaryTimelineJsonGated handles >200 word boundaries',
      () async {
        final words = [
          for (var i = 0; i < 250; i++)
            TtsWordBoundary(
              text: i % 10 == 9 ? 'end.' : 'word$i',
              audioOffsetMs: i * 250,
              durationMs: 200,
            ),
        ];
        final json = await buildCraftPrimaryTimelineJsonGated(
          words,
          language: 'en-US',
        );
        expect(json, isNotNull);
        final lines = decodeTimelineJson(json!);
        expect(lines, isNotEmpty);
        expect(lines.first, isA<TranscriptLine>());
      },
    );
  });
}
