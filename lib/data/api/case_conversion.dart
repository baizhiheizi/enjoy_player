/// Recursive camelCase ↔ snake_case for JSON-like structures.
library;

import 'package:enjoy_player/core/json/json_cast.dart';

/// CamelCase → snake_case for a single token. Exported so query-parameter
/// translation shares the exact body-key semantics (non-ASCII tokens are
/// returned unchanged).
String camelToSnakeToken(String input) {
  var hasUpperAscii = false;
  for (var i = 0; i < input.length; i++) {
    final code = input.codeUnitAt(i);
    if (code >= 0x80) return input;
    if (code >= 0x41 && code <= 0x5A) {
      hasUpperAscii = true;
    }
  }
  if (!hasUpperAscii) return input;
  final b = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final code = input.codeUnitAt(i);
    final isUpperAscii = code >= 0x41 && code <= 0x5A;
    if (isUpperAscii && i > 0) {
      b.write('_');
    }
    b.writeCharCode(isUpperAscii ? code + 0x20 : code);
  }
  return b.toString();
}

String _snakeToCamelToken(String input) {
  final firstUnderscore = input.indexOf('_');
  if (firstUnderscore < 0) return input;
  final b = StringBuffer();
  if (firstUnderscore > 0) {
    b.write(input.substring(0, firstUnderscore));
  }
  var capitalizeNext = true;
  for (var i = firstUnderscore + 1; i < input.length; i++) {
    final code = input.codeUnitAt(i);
    if (code == 0x5F) {
      capitalizeNext = true;
      continue;
    }
    if (capitalizeNext) {
      b.writeCharCode(code >= 0x61 && code <= 0x7A ? code - 0x20 : code);
      capitalizeNext = false;
      continue;
    }
    var end = i + 1;
    while (end < input.length && input.codeUnitAt(end) != 0x5F) {
      end++;
    }
    b.write(input.substring(i, end));
    i = end - 1;
  }
  return b.toString();
}

dynamic _convertKeysRecursive(
  Object? value,
  String Function(String) transform,
  Map<String, String> keyCache,
) {
  if (value is JsonMap) {
    final out = <String, dynamic>{};
    for (final entry in value.entries) {
      final k = entry.key;
      final converted = keyCache[k] ??= transform(k);
      out[converted] = _convertKeysRecursive(entry.value, transform, keyCache);
    }
    return out;
  }
  if (value is Map) {
    var allStrings = true;
    for (final k in value.keys) {
      if (k is! String) {
        allStrings = false;
        break;
      }
    }
    if (allStrings) {
      final out = <String, dynamic>{};
      for (final entry in value.entries) {
        final k = entry.key as String;
        final converted = keyCache[k] ??= transform(k);
        out[converted] = _convertKeysRecursive(
          entry.value,
          transform,
          keyCache,
        );
      }
      return out;
    }
    final out = <dynamic, dynamic>{};
    for (final entry in value.entries) {
      final k = entry.key;
      final converted = k is String ? (keyCache[k] ??= transform(k)) : k;
      out[converted] = _convertKeysRecursive(entry.value, transform, keyCache);
    }
    return out;
  }
  if (value is List) {
    return [
      for (final e in value) _convertKeysRecursive(e, transform, keyCache),
    ];
  }
  return value;
}

dynamic convertKeysToSnake(Object? value) =>
    _convertKeysRecursive(value, camelToSnakeToken, <String, String>{});

dynamic convertKeysToCamel(Object? value) =>
    _convertKeysRecursive(value, _snakeToCamelToken, <String, String>{});
