/// Recursive camelCase ↔ snake_case for JSON-like structures.
library;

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
  if (!input.contains('_')) return input;
  final parts = input.split('_');
  if (parts.isEmpty) return input;
  final b = StringBuffer(parts.first);
  for (var i = 1; i < parts.length; i++) {
    final p = parts[i];
    if (p.isEmpty) continue;
    final firstCode = p.codeUnitAt(0);
    b.writeCharCode(
      firstCode >= 0x61 && firstCode <= 0x7A ? firstCode - 0x20 : firstCode,
    );
    if (p.length > 1) {
      b.write(p.substring(1));
    }
  }
  return b.toString();
}

dynamic _convertKeysRecursive(
  Object? value,
  String Function(String) transform,
) {
  if (value is Map<String, dynamic>) {
    final out = <String, dynamic>{};
    value.forEach((k, v) {
      out[transform(k)] = _convertKeysRecursive(v, transform);
    });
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
      value.forEach((k, v) {
        out[transform(k as String)] = _convertKeysRecursive(v, transform);
      });
      return out;
    }
    final out = <dynamic, dynamic>{};
    value.forEach((k, v) {
      out[k is String ? transform(k) : k] = _convertKeysRecursive(v, transform);
    });
    return out;
  }
  if (value is List) {
    return [for (final e in value) _convertKeysRecursive(e, transform)];
  }
  return value;
}

dynamic convertKeysToSnake(Object? value) =>
    _convertKeysRecursive(value, camelToSnakeToken);

dynamic convertKeysToCamel(Object? value) =>
    _convertKeysRecursive(value, _snakeToCamelToken);
