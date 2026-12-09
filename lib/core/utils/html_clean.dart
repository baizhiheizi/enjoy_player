/// Lightweight HTML entity decoding and tag stripping for YouTube caption text.
library;

import 'package:enjoy_player/core/utils/html_entities.dart';

final _tagRegex = RegExp(r'<[^>]*>');
final _entityRegex = RegExp(r'&([#a-zA-Z0-9]+);');

/// Decodes common HTML entities used in YouTube captions (named, decimal, hex).
String htmlDecode(String input) {
  return input.replaceAllMapped(
    _entityRegex,
    (m) => decodeHtmlEntity(m.group(0)!),
  );
}

String stripTags(String input) => input.replaceAll(_tagRegex, '');

String cleanHtmlText(String input) {
  var result = htmlDecode(input);
  result = stripTags(result);
  result = result.trim();
  return result;
}
