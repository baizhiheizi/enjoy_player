/// Pure cue-masking and word-shape helpers for Today's 5 minutes blind recall.
library;

final class BlindRecallMaskToken {
  const BlindRecallMaskToken({required this.widthPx, required this.trailing});

  final double widthPx;
  final String trailing;
}

/// Builds a partial cue that reveals the opening token while masking the rest.
String buildBlindRecallMaskedCue(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return '';
  final tokens = trimmed.split(_whitespaceRegExp);
  if (tokens.length == 1) {
    final runes = trimmed.runes.toList();
    if (runes.length <= 1) return '…';
    final maskedLength = runes.length - 1 > 5 ? 5 : runes.length - 1;
    return '${String.fromCharCode(runes.first)}${'_' * maskedLength}';
  }
  final out = <String>[tokens.first];
  for (var i = 1; i < tokens.length; i++) {
    final match = _trailingPunctRegExp.firstMatch(tokens[i]);
    final word = match?.group(1) ?? tokens[i];
    final trailing = match?.group(2) ?? '';
    final wordLen = word.runes.length.clamp(2, 5);
    out.add('${'_' * wordLen}$trailing');
  }
  return out.join(' ');
}

/// Produces calm word-shape bar widths that mirror [text] without revealing it.
List<BlindRecallMaskToken> buildBlindRecallMaskTokens(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const [];
  final rawTokens = trimmed.split(_whitespaceRegExp);
  if (rawTokens.length == 1 && rawTokens.first.runes.length > 8) {
    final total = rawTokens.first.runes.length;
    final barCount = (total / 3).ceil().clamp(2, 6);
    return [
      for (var i = 0; i < barCount; i++)
        const BlindRecallMaskToken(widthPx: 44, trailing: ''),
    ];
  }
  return [for (final token in rawTokens) _maskTokenFor(token)];
}

BlindRecallMaskToken _maskTokenFor(String token) {
  final match = _trailingPunctRegExp.firstMatch(token);
  final word = match?.group(1) ?? token;
  final trailing = match?.group(2) ?? '';
  final len = word.runes.length;
  final width = (18.0 + len * 8.0).clamp(24.0, 108.0);
  return BlindRecallMaskToken(widthPx: width, trailing: trailing);
}

final RegExp _whitespaceRegExp = RegExp(r'\s+');
final RegExp _trailingPunctRegExp = RegExp(r'''^(.+?)([.,!?;:…—–"'”’)\]]*)$''');
