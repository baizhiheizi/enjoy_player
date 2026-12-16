/// JSON decode + camelCase conversion for use in a background isolate.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:enjoy_player/data/api/case_conversion.dart';

final Converter<List<int>, Object?> _utf8JsonDecoder = utf8.decoder.fuse(
  json.decoder,
);

Object? decodeJsonToCamel(String body) {
  final decoded = jsonDecode(body);
  return convertKeysToCamel(decoded);
}

Object? decodeJsonBytesToCamel(Uint8List bytes) {
  final decoded = _utf8JsonDecoder.convert(bytes);
  return convertKeysToCamel(decoded);
}
