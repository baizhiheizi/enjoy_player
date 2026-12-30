@Tags(['perf'])
library;

import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

import 'package:enjoy_player/data/subtitle/bilingual_subtitle_splitter.dart';
import 'package:enjoy_player/data/subtitle/gb18030_table.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_test/flutter_test.dart';

/// Stage costs of the subtitle import pipeline (charset decode / ASS parse /
/// bilingual split) on representative bilingual files, measured synchronously
/// — the numbers the gated wrappers move off the UI isolate during sidecar
/// import ([SubtitleParserFacade.parseWithHintGated],
/// [SubtitleParserFacade.parseAssEventsGated], [splitBilingualLinesGated],
/// [splitBilingualAssEventsGated], [decodeSubtitleBytesGated]).
///
/// The compute round-trip rows show what the gated callers pay instead: the
/// same stage cost plus a small isolate hop, with ~0 UI-isolate blocking.
///
/// Local-only microbenchmark; run with `--run-skipped`.
void main() {
  group('subtitle import pipeline stage costs', () {
    for (final cueCount in const [500, 2000, 6000]) {
      test('bilingual cues=$cueCount', () async {
        final assText = _buildAss(cueCount);
        final srtText = _buildSrt(cueCount);
        final utf8Bytes = Uint8List.fromList(utf8.encode(srtText));
        final utf16LeBytes = _utf16LeBytes(srtText);
        final gb18030Bytes = _gb18030Bytes(_buildZhSrt(cueCount));

        final events = const AssParser().parseEvents(assText);
        final srtLines = await const SubtitleParserFacade().parseWithHintGated(
          srtText,
          fileName: 'bench.srt',
        );

        _expectBilingual(events, cueCount);
        _expectBilingualLines(srtLines, cueCount);

        final utf16Median = await _medianSyncMs(
          () => decodeSubtitleBytes(utf16LeBytes),
        );
        final gbMedian = await _medianSyncMs(
          () => decodeSubtitleBytes(gb18030Bytes),
        );
        final utf8Median = await _medianSyncMs(
          () => decodeSubtitleBytes(utf8Bytes),
        );
        final parseMedian = await _medianSyncMs(
          () => const AssParser().parseEvents(assText),
        );
        final splitAssMedian = await _medianSyncMs(
          () => splitBilingualAssEvents(events),
        );
        final splitLinesMedian = await _medianSyncMs(
          () => splitBilingualLines(srtLines),
        );

        final gbComputeMedian = await _medianAsyncMs(
          () => compute(decodeSubtitleBytes, gb18030Bytes),
        );
        final parseComputeMedian = await _medianAsyncMs(
          () => compute(_parseAssEvents, assText),
        );
        final splitComputeMedian = await _medianAsyncMs(
          () => compute(_splitLines, srtLines),
        );

        _printRow(cueCount, 'decode utf8', utf8Bytes.length, utf8Median);
        _printRow(cueCount, 'decode utf16le', utf16LeBytes.length, utf16Median);
        _printRow(cueCount, 'decode gb18030', gb18030Bytes.length, gbMedian);
        _printRow(cueCount, 'ass parseEvents', assText.length, parseMedian);
        _printRow(
          cueCount,
          'split bilingual ass',
          assText.length,
          splitAssMedian,
        );
        _printRow(
          cueCount,
          'split bilingual lines',
          srtText.length,
          splitLinesMedian,
        );
        _printRow(
          cueCount,
          'compute decode gb18030',
          gb18030Bytes.length,
          gbComputeMedian,
        );
        _printRow(
          cueCount,
          'compute ass parseEvents',
          assText.length,
          parseComputeMedian,
        );
        _printRow(
          cueCount,
          'compute split lines',
          srtText.length,
          splitComputeMedian,
        );

        expect(gbMedian, greaterThan(0));
        expect(parseMedian, greaterThan(0));
        expect(splitLinesMedian, greaterThan(0));
      }, skip: 'Local-only microbenchmark; run with --run-skipped.');
    }
  });
}

void _printRow(int cues, String stage, int payloadBytes, double medianMs) {
  // ignore: avoid_print
  print(
    '[cues=$cues] $stage payload=${(payloadBytes / 1024).round()}KiB '
    'median=${medianMs.toStringAsFixed(2)}ms',
  );
}

void _expectBilingual(List<AssDialogueEvent> events, int cueCount) {
  expect(events, hasLength(cueCount));
  expect(splitBilingualAssEvents(events).isBilingual, isTrue);
}

void _expectBilingualLines(List<TranscriptLine> lines, int cueCount) {
  expect(lines, hasLength(cueCount));
  expect(splitBilingualLines(lines).isBilingual, isTrue);
}

final Map<int, List<int>> _kGbInverseCache = {};

/// Inverts the shipped GB18030 two-byte plane table so the bench can encode
/// Han text without a full encoder: the codepoint at plane index `i` encodes
/// as lead `0x81 + i ~/ 190` and trail `0x40 + (i % 190)` skipping `0x7F`.
Map<int, List<int>> _gbInverseTable() {
  final cached = _kGbInverseCache;
  if (cached.isNotEmpty) return cached;
  const count = kGb18030TwoByteCount;
  final raw = zlib.decode(base64Decode(kGb18030PlaneTableBase64));
  for (var i = 0; i < count; i++) {
    final codePoint = (raw[i] << 8) | raw[i + count];
    if (codePoint == 0xFFFD || codePoint < 0x80) continue;
    final lead = 0x81 + i ~/ 190;
    final trailOffset = i % 190;
    final trail = trailOffset <= 62 ? 0x40 + trailOffset : 0x41 + trailOffset;
    cached[codePoint] = [lead, trail];
  }
  return cached;
}

List<AssDialogueEvent> _parseAssEvents(String content) =>
    const AssParser().parseEvents(content);

BilingualSplitResult _splitLines(List<TranscriptLine> lines) =>
    splitBilingualLines(lines);

Future<double> _medianSyncMs(Object? Function() body) async {
  final samples = <double>[];
  for (var i = 0; i < 5; i++) {
    final sw = Stopwatch()..start();
    final sink = body();
    sw.stop();
    expect(sink, isNotNull);
    if (i >= 2) samples.add(sw.elapsedMicroseconds / 1000);
    await Future<void>.delayed(Duration.zero);
  }
  samples.sort();
  return samples[samples.length ~/ 2];
}

Future<double> _medianAsyncMs(Future<Object?> Function() body) async {
  final samples = <double>[];
  for (var i = 0; i < 5; i++) {
    final sw = Stopwatch()..start();
    final sink = await body();
    sw.stop();
    expect(sink, isNotNull);
    if (i >= 2) samples.add(sw.elapsedMicroseconds / 1000);
  }
  samples.sort();
  return samples[samples.length ~/ 2];
}

String _pad(int value, int width) => value.toString().padLeft(width, '0');

String _assTs(int ms) {
  final h = ms ~/ 3600000;
  final m = (ms ~/ 60000) % 60;
  final s = (ms ~/ 1000) % 60;
  return '$h:${_pad(m, 2)}:${_pad(s, 2)}.${_pad(ms % 1000, 3)}';
}

String _srtTs(int ms) {
  final h = _pad(ms ~/ 3600000, 2);
  final m = _pad((ms ~/ 60000) % 60, 2);
  final s = _pad((ms ~/ 1000) % 60, 2);
  return '$h:$m:$s,${_pad(ms % 1000, 3)}';
}

final List<String> _kEnglishLines = List.generate(40, (i) {
  const stems = [
    'I thought you said this was going to be easy,',
    'Well, nobody ever promised it would be,',
    'We should probably get going before it gets dark,',
    'Do you really believe everything he told us,',
    'There is something strange about this whole place,',
  ];
  return '${stems[i % stems.length]} and I am not sure what comes next $i.';
});

final List<String> _kChineseLines = List.generate(40, (i) {
  const stems = [
    '我以为你说过这会很容易，',
    '可是从来没有人答应过这一点，',
    '我们最好在天黑之前动身出发，',
    '你真的相信他告诉我们的一切吗，',
    '这个地方整体上有些奇怪的地方，',
  ];
  return '${stems[i % stems.length]}这是第 $i 行的测试文本。';
});

/// Bilingual `.ass` body: one two-line dialogue row per cue
/// (English `{\an8}` top, Chinese bottom), [cueCount] rows.
String _buildAss(int cueCount) {
  final buf = StringBuffer()
    ..writeln('[Script Info]')
    ..writeln('ScriptType: v4.00+')
    ..writeln('[V4+ Styles]')
    ..writeln(
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
      'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
      'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
      'Alignment, MarginL, MarginR, MarginV, Encoding',
    )
    ..writeln(
      'Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,'
      '0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1',
    )
    ..writeln('[Events]')
    ..writeln(
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, '
      'Effect, Text',
    );
  for (var i = 0; i < cueCount; i++) {
    final start = i * 3000;
    buf.writeln(
      'Dialogue: 0,${_assTs(start)},${_assTs(start + 2600)},Default,,0,0,0,,'
      '{\\an8}${_kEnglishLines[i % _kEnglishLines.length]}\\N'
      '${_kChineseLines[i % _kChineseLines.length]}',
    );
  }
  return buf.toString();
}

/// Bilingual `.srt` body with the same cue content as [_buildAss].
String _buildSrt(int cueCount) {
  final buf = StringBuffer();
  for (var i = 0; i < cueCount; i++) {
    final start = i * 3000;
    buf
      ..writeln(i + 1)
      ..writeln('${_srtTs(start)} --> ${_srtTs(start + 2600)}')
      ..writeln(_kEnglishLines[i % _kEnglishLines.length])
      ..writeln(_kChineseLines[i % _kChineseLines.length])
      ..writeln();
  }
  return buf.toString();
}

/// Chinese-only `.srt` body used to build the GB18030 byte payload.
String _buildZhSrt(int cueCount) {
  final buf = StringBuffer();
  for (var i = 0; i < cueCount; i++) {
    final start = i * 3000;
    buf
      ..writeln(i + 1)
      ..writeln('${_srtTs(start)} --> ${_srtTs(start + 2600)}')
      ..writeln(_kChineseLines[i % _kChineseLines.length])
      ..writeln();
  }
  return buf.toString();
}

Uint8List _utf16LeBytes(String text) {
  final units = Uint16List.fromList(text.codeUnits);
  final out = Uint8List(units.length * 2);
  final bd = ByteData.view(out.buffer);
  for (var i = 0; i < units.length; i++) {
    bd.setUint16(i * 2, units[i], Endian.little);
  }
  return out;
}

/// GB18030 bytes for Han text via the inverted two-byte table; ASCII falls
/// through unchanged and any uncovered rune degrades to `,`.
Uint8List _gb18030Bytes(String text) {
  final table = _gbInverseTable();
  final out = BytesBuilder();
  for (final rune in text.runes) {
    final pair = table[rune];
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
