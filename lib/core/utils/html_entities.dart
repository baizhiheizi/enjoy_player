/// Shared HTML entity decoding for caption text and subtitle markup.
library;

const _namedEntities = <String, String>{
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
};

/// Decodes one `&…;` entity, or returns [rawEntity] unchanged when it is not
/// an entity, names an unknown entity, or carries an unparsable numeric
/// reference.
String decodeHtmlEntity(String rawEntity) {
  if (rawEntity.length < 3 ||
      !rawEntity.startsWith('&') ||
      !rawEntity.endsWith(';')) {
    return rawEntity;
  }
  final body = rawEntity.substring(1, rawEntity.length - 1);
  final named = _namedEntities[body];
  if (named != null) return named;
  final code = _numericCodePoint(body);
  return code == null ? rawEntity : String.fromCharCode(code);
}

int? _numericCodePoint(String body) {
  if (body.startsWith('#x') || body.startsWith('#X')) {
    return int.tryParse(body.substring(2), radix: 16);
  }
  if (body.startsWith('#')) return int.tryParse(body.substring(1));
  return null;
}
