/// JSON decode that leaves the UI isolate for large payloads.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

/// Payloads longer than this many UTF-16 code units ([String.length], not
/// UTF-8 bytes) are decoded in a background isolate.
///
/// The unit is code units because a UTF-8 byte count would need
/// [utf8.encode] to copy the whole payload just for the check; CJK content
/// runs up to 3 UTF-8 bytes per code unit, so the inline path can see up to
/// 3x this size in bytes.
const int kGatedJsonDecodeChars = 8 * 1024;

final Converter<List<int>, Object?> _utf8JsonDecoder = utf8.decoder.fuse(
  json.decoder,
);

Object? _decodeUtf8JsonBytes(Uint8List bytes) =>
    _utf8JsonDecoder.convert(bytes);

/// Decodes [body] with [decode] (plain [jsonDecode] by default), hopping to a
/// background isolate via [Isolate.run] when the payload exceeds
/// [kGatedJsonDecodeChars]. Decoder exceptions propagate unchanged on both
/// paths.
Future<Object?> decodeJsonGated(
  String body, {
  Object? Function(String body)? decode,
}) {
  final decoder = decode ?? jsonDecode;
  if (body.length <= kGatedJsonDecodeChars) {
    return Future<Object?>.value(decoder(body));
  }
  return Isolate.run(() => decoder(body), debugName: 'gated-json-decode');
}

/// Decodes UTF-8 JSON [bytes] with [decode], hopping to a background isolate via
/// [Isolate.run] when `bytes.length` exceeds [kGatedJsonDecodeChars].
Future<Object?> decodeJsonBytesGated(
  Uint8List bytes, {
  Object? Function(Uint8List bytes)? decode,
}) {
  final decoder = decode ?? _decodeUtf8JsonBytes;
  if (bytes.length <= kGatedJsonDecodeChars) {
    return Future<Object?>.value(decoder(bytes));
  }
  return Isolate.run(
    () => decoder(bytes),
    debugName: 'gated-json-bytes-decode',
  );
}
