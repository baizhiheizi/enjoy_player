/// Byte-level subtitle decoding with BOM and charset detection for
/// UTF-8, UTF-16LE, UTF-16BE, and GBK / GB18030.
library;

import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:enjoy_player/data/subtitle/gb18030_table.dart';

enum SubtitleEncoding {
  utf8('UTF-8'),
  utf16Le('UTF-16LE'),
  utf16Be('UTF-16BE'),
  gb18030('GB18030');

  const SubtitleEncoding(this.label);

  final String label;
}

class DecodedSubtitle {
  const DecodedSubtitle({required this.text, required this.encoding});

  final String text;
  final SubtitleEncoding encoding;
}

Uint16List? _gb18030TwoByteTable;
Uint16List? _gb18030FourByteBmpTable;

Uint16List _loadGb18030TwoByteTable() {
  final cached = _gb18030TwoByteTable;
  if (cached != null) return cached;
  final bytes = zlib.decode(base64Decode(kGb18030PlaneTableBase64));
  final table = Uint16List(kGb18030TwoByteCount);
  for (var i = 0; i < kGb18030TwoByteCount; i++) {
    table[i] = (bytes[i] << 8) | bytes[i + kGb18030TwoByteCount];
  }
  _gb18030TwoByteTable = table;
  return table;
}

Uint16List _loadGb18030FourByteBmpTable() {
  final cached = _gb18030FourByteBmpTable;
  if (cached != null) return cached;
  final twoByte = _loadGb18030TwoByteTable();
  final covered = Uint8List(0x10000);
  for (var cp = 0; cp < 0x80; cp++) {
    covered[cp] = 1;
  }
  for (var i = 0; i < kGb18030TwoByteCount; i++) {
    final cp = twoByte[i];
    if (cp != 0xFFFD) covered[cp] = 1;
  }
  final uncovered = <int>[];
  for (var cp = 0x80; cp < 0x10000; cp++) {
    if (cp >= 0xD800 && cp <= 0xDFFF) continue;
    if (covered[cp] == 0) uncovered.add(cp);
  }
  final table = Uint16List.fromList(uncovered);
  _gb18030FourByteBmpTable = table;
  return table;
}

/// Decodes raw subtitle file [bytes] into text and reports the detected
/// [SubtitleEncoding].
DecodedSubtitle decodeSubtitleBytes(Uint8List bytes) {
  if (bytes.isEmpty) {
    return const DecodedSubtitle(text: '', encoding: SubtitleEncoding.utf8);
  }

  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return DecodedSubtitle(
      text: utf8.decode(bytes.sublist(3), allowMalformed: true),
      encoding: SubtitleEncoding.utf8,
    );
  }

  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return DecodedSubtitle(
      text: _decodeUtf16(bytes, start: 2, littleEndian: true),
      encoding: SubtitleEncoding.utf16Le,
    );
  }

  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return DecodedSubtitle(
      text: _decodeUtf16(bytes, start: 2, littleEndian: false),
      encoding: SubtitleEncoding.utf16Be,
    );
  }

  final bomlessUtf16 = _detectBomlessUtf16(bytes);
  if (bomlessUtf16 != null) {
    final isLe = bomlessUtf16 == SubtitleEncoding.utf16Le;
    return DecodedSubtitle(
      text: _stripLeadingBom(_decodeUtf16(bytes, start: 0, littleEndian: isLe)),
      encoding: bomlessUtf16,
    );
  }

  try {
    final text = utf8.decode(bytes, allowMalformed: false);
    return DecodedSubtitle(
      text: _stripLeadingBom(text),
      encoding: SubtitleEncoding.utf8,
    );
  } on FormatException {
    final gb = decodeGb18030(bytes);
    return DecodedSubtitle(
      text: _stripLeadingBom(gb),
      encoding: SubtitleEncoding.gb18030,
    );
  }
}

/// Byte length above which [decodeSubtitleBytesGated] decodes off the UI
/// isolate, matching [kParseSubtitleComputeBytes] so every stage of one
/// large sidecar import crosses the same threshold together.
const int kDecodeSubtitleComputeBytes = 16 * 1024;

/// [decodeSubtitleBytes] moved off the UI isolate once [bytes] exceed
/// [kDecodeSubtitleComputeBytes].
Future<DecodedSubtitle> decodeSubtitleBytesGated(Uint8List bytes) {
  if (bytes.length <= kDecodeSubtitleComputeBytes) {
    return Future.value(decodeSubtitleBytes(bytes));
  }
  return Isolate.run(
    () => decodeSubtitleBytes(bytes),
    debugName: 'subtitle-decode',
  );
}

/// Decodes GBK / GB18030 [bytes] (1-byte ASCII, 2-byte GBK, and 4-byte
/// GB18030 BMP/supplementary sequences).
String decodeGb18030(Uint8List bytes) {
  final twoByte = _loadGb18030TwoByteTable();
  Uint16List? fourByteBmp;
  final out = StringBuffer();
  var i = 0;

  while (i < bytes.length) {
    final b0 = bytes[i];
    if (b0 < 0x80) {
      out.writeCharCode(b0);
      i++;
      continue;
    }

    if (b0 == 0x80) {
      out.writeCharCode(0x20AC);
      i++;
      continue;
    }

    if (b0 < 0x81 || b0 > 0xFE || i + 1 >= bytes.length) {
      out.writeCharCode(0xFFFD);
      i++;
      continue;
    }

    final b1 = bytes[i + 1];
    if (b1 >= 0x40 && b1 <= 0xFE && b1 != 0x7F) {
      final trailOffset = b1 < 0x7F ? b1 - 0x40 : b1 - 0x41;
      final index = (b0 - 0x81) * 190 + trailOffset;
      out.writeCharCode(twoByte[index]);
      i += 2;
      continue;
    }

    if (b1 >= 0x30 && b1 <= 0x39 && i + 3 < bytes.length) {
      final b2 = bytes[i + 2];
      final b3 = bytes[i + 3];
      if (b2 >= 0x81 && b2 <= 0xFE && b3 >= 0x30 && b3 <= 0x39) {
        if (b0 <= 0x84) {
          final index =
              (((b0 - 0x81) * 10 + (b1 - 0x30)) * 126 + (b2 - 0x81)) * 10 +
              (b3 - 0x30);
          fourByteBmp ??= _loadGb18030FourByteBmpTable();
          out.writeCharCode(
            index < fourByteBmp.length ? fourByteBmp[index] : 0xFFFD,
          );
          i += 4;
          continue;
        }
        if (b0 >= 0x90 && b0 <= 0xE3) {
          final offset =
              (((b0 - 0x90) * 10 + (b1 - 0x30)) * 126 + (b2 - 0x81)) * 10 +
              (b3 - 0x30);
          final codePoint = 0x10000 + offset;
          if (codePoint <= 0x10FFFF) {
            out.writeCharCode(codePoint);
          } else {
            out.writeCharCode(0xFFFD);
          }
          i += 4;
          continue;
        }
      }
    }

    out.writeCharCode(0xFFFD);
    i++;
  }

  return out.toString();
}

String _stripLeadingBom(String value) =>
    value.startsWith('\uFEFF') ? value.substring(1) : value;

SubtitleEncoding? _detectBomlessUtf16(Uint8List bytes) {
  if (bytes.length < 4 || bytes.length.isOdd) return null;
  final sampleLen = bytes.length < 512 ? bytes.length : 512;
  final evenLimit = sampleLen - (sampleLen % 2);
  var pairs = 0;
  var zeroEven = 0;
  var zeroOdd = 0;
  for (var i = 0; i < evenLimit; i += 2) {
    pairs++;
    if (bytes[i] == 0) zeroEven++;
    if (bytes[i + 1] == 0) zeroOdd++;
  }
  if (pairs < 2) return null;
  final oddRatio = zeroOdd / pairs;
  final evenRatio = zeroEven / pairs;
  if (oddRatio >= 0.3 && evenRatio < 0.1) return SubtitleEncoding.utf16Le;
  if (evenRatio >= 0.3 && oddRatio < 0.1) return SubtitleEncoding.utf16Be;
  return null;
}

String _decodeUtf16(
  Uint8List bytes, {
  required int start,
  required bool littleEndian,
}) {
  final usable = bytes.length - start;
  final codeUnitCount = usable ~/ 2;
  if (codeUnitCount == 0) return '';
  final units = Uint16List(codeUnitCount);
  for (var i = 0; i < codeUnitCount; i++) {
    final offset = start + i * 2;
    units[i] = littleEndian
        ? bytes[offset] | (bytes[offset + 1] << 8)
        : (bytes[offset] << 8) | bytes[offset + 1];
  }
  return String.fromCharCodes(units);
}
