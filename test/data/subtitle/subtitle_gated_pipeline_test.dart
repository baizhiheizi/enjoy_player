import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

import 'package:enjoy_player/data/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/data/subtitle/gb18030_table.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/data/subtitle/subtitle_preparation.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:flutter_test/flutter_test.dart';

/// The gated import wrappers must return byte-identical results to their
/// synchronous counterparts on both sides of the compute threshold, so the
/// isolate move is invisible to callers.
void main() {
  const smallAss =
      '[Script Info]\n\n[Events]\n'
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, '
      'Effect, Text\n'
      'Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,{\\an8}Hello\\N你好\n'
      'Dialogue: 0,0:00:04.00,0:00:06.00,Default,,0,0,0,,Second line\\N第二行\n';

  /// Comfortably above every gate: the bilingual split threshold keys on
  /// combined cue text, the parse/decode gates on content / byte length.
  String assAtScale(int cues) {
    final buf = StringBuffer(smallAss);
    for (var i = 0; i < cues; i++) {
      final startSec = i + 2;
      final startTs = '0:${_two(startSec ~/ 60)}:${_two(startSec % 60)}.00';
      final endSec = startSec + 1;
      final endTs = '0:${_two(endSec ~/ 60)}:${_two(endSec % 60)}.00';
      buf.writeln(
        'Dialogue: 0,$startTs,$endTs,Default,,0,0,0,,{\\an8}'
        'Cue $i practice line for the gate test\\N'
        '第 $i 行练习文本，用来超过隔离阈值。',
      );
    }
    return buf.toString();
  }

  for (final ext in ['ass', 'SSA', 'srt', 'VTT']) {
    for (final size in [2, 500]) {
      test('prepare $ext with $size cues preserves original and split', () async {
        final ass = ext == 'ass' || ext == 'SSA';
        final vtt = ext == 'VTT';
        final separator = vtt ? '.' : ',';
        final text = ass
            ? assAtScale(size - 2)
            : [
                if (vtt) 'WEBVTT\n',
                for (var i = 0; i < size; i++)
                  '${i + 1}\n00:${_two(i ~/ 60)}:${_two(i % 60)}${separator}000 --> 00:${_two((i + 1) ~/ 60)}:${_two((i + 1) % 60)}${separator}000\nEnglish practice sentence number $i\n第 $i 行练习文本\n',
              ].join('\n');
        final name = 'lesson.$ext';
        final prepared = await prepareSubtitle(
          utf8.encode(text),
          fileName: name,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        );
        final lines = const SubtitleParserFacade().parseWithHint(
          text,
          fileName: name,
        );
        expect(prepared.encoding, SubtitleEncoding.utf8);
        expect(prepared.originalLines, hasLength(size));
        expect(prepared.originalLines, lines);
        expect(prepared.split.isBilingual, isTrue);
        _expectSameSplit(
          prepared.split,
          ass
              ? splitBilingualAssEvents(
                  const AssParser().parseEvents(text),
                  learningLanguage: 'en',
                  nativeLanguage: 'zh',
                )
              : splitBilingualLines(
                  lines,
                  learningLanguage: 'en',
                  nativeLanguage: 'zh',
                ),
        );
      });
    }
  }

  test('UTF-16 ASS retains simultaneous dialogue layers and timings', () async {
    const text = '''[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 1,0:00:01.00,0:00:03.00,Translation,,0,0,0,,你好
Dialogue: 0,0:00:01.00,0:00:03.00,Original,,0,0,0,,Hello
Dialogue: 1,0:00:04.00,0:00:06.00,Translation,,0,0,0,,再见
Dialogue: 0,0:00:04.00,0:00:06.00,Original,,0,0,0,,Goodbye
''';
    final result = await prepareSubtitle(
      Uint8List.fromList([255, 254, ..._utf16LeBytes(text)]),
      fileName: 'pair.ass',
      learningLanguage: 'en',
      nativeLanguage: 'zh',
    );
    expect(result.encoding, SubtitleEncoding.utf16Le);
    expect(result.originalLines, const AssParser().parse(text));
    expect(result.split.primaryLines.map((l) => l.text), ['Hello', 'Goodbye']);
    expect(result.split.secondaryLines.map((l) => l.text), ['你好', '再见']);
  });

  test('monolingual ASS reuses the original cues', () async {
    final result = await prepareSubtitle(
      utf8.encode(smallAss.replaceAll(r'\N你好', '').replaceAll(r'\N第二行', '')),
      fileName: 'mono.ass',
    );
    expect(result.split.isBilingual, isFalse);
    expect(result.originalLines, same(result.split.primaryLines));
  });

  group('parseAssEventsGated', () {
    test('matches the synchronous parse below the threshold', () async {
      final sync = const AssParser().parseEvents(smallAss);
      final gated = await SubtitleParserFacade.parseAssEventsGated(smallAss);
      expect(gated, hasLength(sync.length));
      _expectSameEvents(gated, sync);
    });

    test('matches the synchronous parse above the threshold', () async {
      final text = assAtScale(200);
      expect(text.length, greaterThan(kParseSubtitleComputeBytes));
      final sync = const AssParser().parseEvents(text);
      expect(sync, hasLength(202));
      final gated = await SubtitleParserFacade.parseAssEventsGated(text);
      _expectSameEvents(gated, sync);
    });
  });

  group('splitBilingualAssEventsGated', () {
    test('matches the synchronous split below the threshold', () async {
      final events = const AssParser().parseEvents(smallAss);
      final sync = splitBilingualAssEvents(events);
      final gated = await splitBilingualAssEventsGated(events);
      _expectSameSplit(gated, sync);
    });

    test('matches the synchronous split above the threshold', () async {
      final events = const AssParser().parseEvents(assAtScale(400));
      expect(_combinedChars(events), greaterThan(kSplitBilingualComputeChars));
      final sync = splitBilingualAssEvents(events);
      expect(sync.isBilingual, isTrue);
      final gated = await splitBilingualAssEventsGated(events);
      _expectSameSplit(gated, sync);
    });
  });

  group('splitBilingualLinesGated', () {
    test('matches the synchronous split below the threshold', () async {
      final lines = const SubtitleParserFacade().parseWithHint(
        smallAss,
        fileName: 'gate.ass',
      );
      final sync = splitBilingualLines(lines);
      final gated = await splitBilingualLinesGated(lines);
      _expectSameSplit(gated, sync);
    });

    test('matches the synchronous split above the threshold', () async {
      final lines = await const SubtitleParserFacade().parseWithHintGated(
        assAtScale(400),
        fileName: 'gate.ass',
      );
      expect(_charsOfLines(lines), greaterThan(kSplitBilingualComputeChars));
      final sync = splitBilingualLines(lines);
      expect(sync.isBilingual, isTrue);
      final gated = await splitBilingualLinesGated(lines);
      expect(gated.isBilingual, sync.isBilingual);
      expect(gated.primaryLines, sync.primaryLines);
      expect(gated.secondaryLines, sync.secondaryLines);
      expect(gated.bilingualCueCount, sync.bilingualCueCount);
      expect(gated.candidateCueCount, sync.candidateCueCount);
      expect(gated.detectedPrimaryLanguage, sync.detectedPrimaryLanguage);
      expect(gated.detectedSecondaryLanguage, sync.detectedSecondaryLanguage);
    });

    test('carries language hints across the isolate', () async {
      final text = assAtScale(400);
      final lines = await const SubtitleParserFacade().parseWithHintGated(
        text,
        fileName: 'gate.ass',
      );
      final events = const AssParser().parseEvents(text);
      expect(_charsOfLines(lines), greaterThan(kSplitBilingualComputeChars));
      expect(_combinedChars(events), greaterThan(kSplitBilingualComputeChars));

      for (final hints in const <({String? learning, String? native})>[
        (learning: 'zh', native: 'en'),
        (learning: 'zh', native: null),
        (learning: null, native: 'en'),
      ]) {
        final sync = splitBilingualLines(
          lines,
          learningLanguage: hints.learning,
          nativeLanguage: hints.native,
        );
        final gated = await splitBilingualLinesGated(
          lines,
          learningLanguage: hints.learning,
          nativeLanguage: hints.native,
        );
        expect(sync.detectedPrimaryLanguage, 'zh');
        expect(gated.detectedPrimaryLanguage, 'zh');
        expect(gated.detectedSecondaryLanguage, 'en');
        _expectSameSplit(gated, sync);

        final syncEvents = splitBilingualAssEvents(
          events,
          learningLanguage: hints.learning,
          nativeLanguage: hints.native,
        );
        final gatedEvents = await splitBilingualAssEventsGated(
          events,
          learningLanguage: hints.learning,
          nativeLanguage: hints.native,
        );
        expect(syncEvents.detectedPrimaryLanguage, 'zh');
        expect(gatedEvents.detectedPrimaryLanguage, 'zh');
        expect(gatedEvents.detectedSecondaryLanguage, 'en');
        _expectSameSplit(gatedEvents, syncEvents);
      }
    });
  });

  group('decodeSubtitleBytesGated', () {
    test('matches the synchronous decode below the threshold', () async {
      final bytes = Uint8List.fromList(utf8.encode(smallAss));
      final sync = decodeSubtitleBytes(bytes);
      final gated = await decodeSubtitleBytesGated(bytes);
      expect(gated.text, sync.text);
      expect(gated.encoding, sync.encoding);
    });

    test('matches the synchronous decode for large utf16le', () async {
      final text = assAtScale(200);
      final bytes = _utf16LeBytes(text);
      expect(bytes.length, greaterThan(kDecodeSubtitleComputeBytes));
      final sync = decodeSubtitleBytes(bytes);
      expect(sync.encoding, SubtitleEncoding.utf16Le);
      final gated = await decodeSubtitleBytesGated(bytes);
      expect(gated.text, sync.text);
      expect(gated.encoding, sync.encoding);
    });

    test('matches the synchronous decode for large gb18030', () async {
      final bytes = _gb18030Bytes(assAtScale(300));
      expect(bytes.length, greaterThan(kDecodeSubtitleComputeBytes));
      final sync = decodeSubtitleBytes(bytes);
      expect(sync.encoding, SubtitleEncoding.gb18030);
      expect(sync.text, contains('练习文本'));
      final gated = await decodeSubtitleBytesGated(bytes);
      expect(gated.text, sync.text);
      expect(gated.encoding, sync.encoding);
    });
  });
}

int _combinedChars(List<AssDialogueEvent> events) {
  var total = 0;
  for (final event in events) {
    total += event.text.length;
  }
  return total;
}

int _charsOfLines(List<TranscriptLine> lines) {
  var total = 0;
  for (final line in lines) {
    total += line.text.length;
  }
  return total;
}

void _expectSameEvents(
  List<AssDialogueEvent> actual,
  List<AssDialogueEvent> expected,
) {
  expect(actual.length, expected.length);
  for (var i = 0; i < expected.length; i++) {
    expect(actual[i].layer, expected[i].layer);
    expect(actual[i].startMs, expected[i].startMs);
    expect(actual[i].endMs, expected[i].endMs);
    expect(actual[i].style, expected[i].style);
    expect(actual[i].name, expected[i].name);
    expect(actual[i].text, expected[i].text);
  }
}

void _expectSameSplit(
  BilingualSplitResult actual,
  BilingualSplitResult expected,
) {
  expect(actual.isBilingual, expected.isBilingual);
  expect(actual.primaryLines, expected.primaryLines);
  expect(actual.secondaryLines, expected.secondaryLines);
  expect(actual.bilingualCueCount, expected.bilingualCueCount);
  expect(actual.candidateCueCount, expected.candidateCueCount);
  expect(actual.detectedPrimaryLanguage, expected.detectedPrimaryLanguage);
  expect(actual.detectedSecondaryLanguage, expected.detectedSecondaryLanguage);
}

String _two(int value) => value.toString().padLeft(2, '0');

Uint8List _utf16LeBytes(String text) {
  final units = Uint16List.fromList(text.codeUnits);
  final out = Uint8List(units.length * 2);
  final bd = ByteData.view(out.buffer);
  for (var i = 0; i < units.length; i++) {
    bd.setUint16(i * 2, units[i], Endian.little);
  }
  return out;
}

final Map<int, List<int>> _kGbInverseCache = {};

/// Inverts the shipped GB18030 two-byte plane table (test-only encoding):
/// the codepoint at plane index `i` encodes as lead `0x81 + i ~/ 190` and
/// trail `0x40 + (i % 190)` skipping `0x7F`.
Uint8List _gb18030Bytes(String text) {
  if (_kGbInverseCache.isEmpty) {
    const count = kGb18030TwoByteCount;
    final raw = zlib.decode(base64Decode(kGb18030PlaneTableBase64));
    for (var i = 0; i < count; i++) {
      final codePoint = (raw[i] << 8) | raw[i + count];
      if (codePoint == 0xFFFD || codePoint < 0x80) continue;
      final lead = 0x81 + i ~/ 190;
      final trailOffset = i % 190;
      final trail = trailOffset <= 62 ? 0x40 + trailOffset : 0x41 + trailOffset;
      _kGbInverseCache[codePoint] = [lead, trail];
    }
  }
  final out = BytesBuilder();
  for (final rune in text.runes) {
    final pair = _kGbInverseCache[rune];
    if (pair != null) {
      out.add(pair);
    } else if (rune < 0x80) {
      out.addByte(rune);
    } else {
      out.addByte(0x2C);
    }
  }
  return out.toBytes();
}
