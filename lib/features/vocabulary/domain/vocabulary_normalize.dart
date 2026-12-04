/// Word normalization for vocabulary identity (parity with web
/// `lib/vocabulary-utils.ts` `normalizeWord`).
library;

final _nonWordSymbols = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Lowercase, trim, strip non letter/number/space (Unicode-aware).
String normalizeWord(String word) =>
    word.toLowerCase().trim().replaceAll(_nonWordSymbols, '');

/// Whether [word] carries a letter or a digit, so [normalizeWord] keeps
/// something worth saving. Punctuation between spaces normalizes to a blank
/// rather than to the empty string, which this rejects.
bool hasWordContent(String word) => _letterOrDigit.hasMatch(word);
