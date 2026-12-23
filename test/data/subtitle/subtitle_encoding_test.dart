import 'dart:convert';
import 'dart:typed_data';

import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _encodeUtf16(
  String text, {
  required bool littleEndian,
  bool bom = true,
}) {
  final units = text.codeUnits;
  final out = BytesBuilder();
  if (bom) {
    out.add(littleEndian ? const [0xFF, 0xFE] : const [0xFE, 0xFF]);
  }
  for (final unit in units) {
    if (littleEndian) {
      out.addByte(unit & 0xFF);
      out.addByte((unit >> 8) & 0xFF);
    } else {
      out.addByte((unit >> 8) & 0xFF);
      out.addByte(unit & 0xFF);
    }
  }
  return out.toBytes();
}

void main() {
  group('decodeSubtitleBytes', () {
    test('decodes UTF-8 with and without BOM', () {
      const sample = 'Hello 世界\n';
      final plain = decodeSubtitleBytes(
        Uint8List.fromList(utf8.encode(sample)),
      );
      expect(plain.encoding, SubtitleEncoding.utf8);
      expect(plain.text, sample);

      final withBom = decodeSubtitleBytes(
        Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(sample)]),
      );
      expect(withBom.encoding, SubtitleEncoding.utf8);
      expect(withBom.text, sample);
    });

    test('decodes UTF-16LE and UTF-16BE with BOM', () {
      const sample = '00:00:01,000 --> 00:00:02,000\n你好 world';
      final le = decodeSubtitleBytes(_encodeUtf16(sample, littleEndian: true));
      expect(le.encoding, SubtitleEncoding.utf16Le);
      expect(le.text, sample);

      final be = decodeSubtitleBytes(_encodeUtf16(sample, littleEndian: false));
      expect(be.encoding, SubtitleEncoding.utf16Be);
      expect(be.text, sample);
    });

    test(
      'detects BOM-less UTF-16LE and UTF-16BE ASCII-heavy subtitle text',
      () {
        const sample = '1\n00:00:01,000 --> 00:00:02,000\nHello\n';
        final le = decodeSubtitleBytes(
          _encodeUtf16(sample, littleEndian: true, bom: false),
        );
        expect(le.encoding, SubtitleEncoding.utf16Le);
        expect(le.text, sample);

        final be = decodeSubtitleBytes(
          _encodeUtf16(sample, littleEndian: false, bom: false),
        );
        expect(be.encoding, SubtitleEncoding.utf16Be);
        expect(be.text, sample);
      },
    );

    test('decodes GBK / GB18030 two-byte Chinese text and euro sign', () {
      final gbBytes = Uint8List.fromList([
        0xC4,
        0xE3,
        0xBA,
        0xC3,
        0xA3,
        0xAC,
        0xCA,
        0xC0,
        0xBD,
        0xE7,
        0x20,
        0x80,
        0x20,
        ...utf8.encode('Hello'),
      ]);
      final decoded = decodeSubtitleBytes(gbBytes);
      expect(decoded.encoding, SubtitleEncoding.gb18030);
      expect(decoded.text, '你好，世界 € Hello');
    });

    test('decodes GB18030 four-byte supplementary code points', () {
      final gbBytes = Uint8List.fromList([
        0x94,
        0x39,
        0xFC,
        0x36,
        0x95,
        0x32,
        0x82,
        0x36,
      ]);
      final decoded = decodeSubtitleBytes(gbBytes);
      expect(decoded.encoding, SubtitleEncoding.gb18030);
      expect(decoded.text, '😀𠀀');
    });

    test('returns empty UTF-8 string for empty bytes', () {
      final decoded = decodeSubtitleBytes(Uint8List(0));
      expect(decoded.encoding, SubtitleEncoding.utf8);
      expect(decoded.text, '');
    });
  });
}
