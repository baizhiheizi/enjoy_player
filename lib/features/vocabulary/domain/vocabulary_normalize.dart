/// Word normalization for vocabulary identity (parity with web
/// `lib/vocabulary-utils.ts` `normalizeWord`).
library;

/// Lowercase, trim, strip non letter/number/space (Unicode-aware).
String normalizeWord(String word) => word.toLowerCase().trim().replaceAll(
  RegExp(r'[^\p{L}\p{N}\s]', unicode: true),
  '',
);

final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Whether [word] carries a letter or a digit, so [normalizeWord] keeps
/// something worth saving. Punctuation between spaces normalizes to a blank
/// rather than to the empty string, which this rejects.
bool hasWordContent(String word) => _letterOrDigit.hasMatch(word);
