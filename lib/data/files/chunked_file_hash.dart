/// Partial-file SHA-256 matching [apps/web/src/db/id-generator.ts] `hashBlob`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Same as web `HASH_CHUNK_SIZE` (4 MiB).
const int kEnjoyHashChunkSize = 4 * 1024 * 1024;

final class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

/// Reads only the byte ranges used by the web app, then returns SHA-256 hex.
///
/// Strategy (identical to web):
/// - size &lt; 4MB: hash entire file
/// - 4MB ≤ size ≤ 8MB: hash first 4MB + last 4MB
/// - size &gt; 8MB: hash first 4MB + middle 4MB + last 4MB
String chunkedContentSha256HexFromFileSync(String filePath) {
  final file = File(filePath);
  final raf = file.openSync(mode: FileMode.read);
  try {
    final size = raf.lengthSync();
    const chunk = kEnjoyHashChunkSize;
    final digestSink = _DigestSink();
    final inputSink = sha256.startChunkedConversion(digestSink);
    _feedPartialHashChunks(raf, size, chunk, inputSink);
    inputSink.close();
    return digestSink.value!.toString();
  } finally {
    raf.closeSync();
  }
}

void _feedChunk(
  RandomAccessFile raf,
  int offset,
  int length,
  Uint8List buffer,
  ByteConversionSink sink,
) {
  raf.setPositionSync(offset);
  var remaining = length;
  while (remaining > 0) {
    final read = raf.readIntoSync(buffer, 0, remaining);
    if (read <= 0) break;
    sink.add(
      read == buffer.length ? buffer : Uint8List.sublistView(buffer, 0, read),
    );
    remaining -= read;
  }
}

void _feedPartialHashChunks(
  RandomAccessFile raf,
  int size,
  int chunk,
  ByteConversionSink sink,
) {
  if (size < chunk) {
    if (size > 0) {
      _feedChunk(raf, 0, size, Uint8List(size), sink);
    }
    return;
  }
  final buffer = Uint8List(chunk);
  _feedChunk(raf, 0, chunk, buffer, sink);
  if (size > chunk * 2) {
    final middleOffset = (size ~/ 2) - (chunk ~/ 2);
    _feedChunk(raf, middleOffset, chunk, buffer, sink);
  }
  _feedChunk(raf, size - chunk, chunk, buffer, sink);
}
