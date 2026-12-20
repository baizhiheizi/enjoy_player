/// Shared pure sentence slicing helper for Craft entries.
library;

final RegExp _craftSentencePattern = RegExp(r'[^.!?。！？]+[.!?。！？]+|[^.!?。！？]+');

/// Character slice for one trimmed, non-empty sentence in source text.
final class CraftSentenceSlice {
  const CraftSentenceSlice({
    required this.start,
    required this.end,
    required this.text,
  });

  final int start;
  final int end;
  final String text;
}

/// Splits [text] into trimmed, non-empty sentence slices with source offsets.
List<CraftSentenceSlice> splitCraftSentenceSlices(String text) {
  final slices = <CraftSentenceSlice>[];
  for (final match in _craftSentencePattern.allMatches(text)) {
    var start = match.start;
    var end = match.end;
    while (start < end && text.substring(start, start + 1).trim().isEmpty) {
      start++;
    }
    while (end > start && text.substring(end - 1, end).trim().isEmpty) {
      end--;
    }
    if (start >= end) continue;
    slices.add(
      CraftSentenceSlice(
        start: start,
        end: end,
        text: text.substring(start, end),
      ),
    );
  }
  return slices;
}

/// Splits [text] into trimmed, non-empty sentence strings.
List<String> splitCraftSentences(String text) => [
  for (final slice in splitCraftSentenceSlices(text)) slice.text,
];
