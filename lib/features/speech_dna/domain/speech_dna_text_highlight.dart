/// Pure text segmentation for highlighting target words inside drill sentences.
library;

final class HighlightedTextSegment {
  const HighlightedTextSegment({required this.text, required this.highlighted});

  final String text;
  final bool highlighted;
}

/// Splits [sentence] into contiguous spans marking case-insensitive whole-word
/// matches from [targetWords].
List<HighlightedTextSegment> splitHighlightedText(
  String sentence,
  List<String> targetWords,
) {
  if (sentence.isEmpty) return const [];
  final cleaned =
      targetWords
          .map((word) => word.trim())
          .where((word) => word.isNotEmpty)
          .toSet()
          .toList()
        ..sort((a, b) => b.length.compareTo(a.length));
  if (cleaned.isEmpty) {
    return [HighlightedTextSegment(text: sentence, highlighted: false)];
  }

  final escaped = cleaned.map(RegExp.escape).join('|');
  final pattern = RegExp(
    '(?<![\\p{L}\\p{N}])(?:$escaped)(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  final segments = <HighlightedTextSegment>[];
  var cursor = 0;
  for (final match in pattern.allMatches(sentence)) {
    if (match.start > cursor) {
      segments.add(
        HighlightedTextSegment(
          text: sentence.substring(cursor, match.start),
          highlighted: false,
        ),
      );
    }
    segments.add(
      HighlightedTextSegment(
        text: sentence.substring(match.start, match.end),
        highlighted: true,
      ),
    );
    cursor = match.end;
  }
  if (cursor < sentence.length) {
    segments.add(
      HighlightedTextSegment(
        text: sentence.substring(cursor),
        highlighted: false,
      ),
    );
  }
  return segments.isEmpty
      ? [HighlightedTextSegment(text: sentence, highlighted: false)]
      : segments;
}
