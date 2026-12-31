/// Calm source-context quote card ("In this audio · 0:20") for the lookup sheet.
library;

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

final L1Store<String, RegExp> _wholeWordPatternCache = L1Store<String, RegExp>(
  capacity: 64,
);

final RegExp _unspacedScriptPattern = RegExp(
  r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}'
  r'\p{Script=Thai}\p{Script=Lao}\p{Script=Khmer}\p{Script=Myanmar}]',
  unicode: true,
);

/// First occurrence of [word] in [line] as a whole word — not inside a
/// longer run of letters (so `time` does not light up inside `timetable`).
/// Falls back to substring matching when [word] contains unspaced scripts
/// (e.g. CJK, Thai) where adjacent characters belong to `\p{L}`.
int wholeWordIndexOf(String line, String word) {
  if (word.isEmpty) return -1;
  var pattern = _wholeWordPatternCache.peek(word);
  if (pattern == null) {
    pattern = RegExp(
      '(?<!\\p{L})${RegExp.escape(word)}(?!\\p{L})',
      caseSensitive: false,
      unicode: true,
    );
    _wholeWordPatternCache.put(word, pattern);
  }
  final match = line.indexOf(pattern);
  if (match >= 0) return match;
  if (_unspacedScriptPattern.hasMatch(word)) {
    return line.toLowerCase().indexOf(word.toLowerCase());
  }
  return -1;
}

/// The board's "In this audio · 0:20" block: calm quote card showing the line
/// the word came from with the matched word highlighted.
class LookupSourceContextBlock extends StatelessWidget {
  const LookupSourceContextBlock({
    required this.source,
    required this.word,
    super.key,
  });

  final LookupSourceContext source;
  final String word;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final heading = source.isVideo
        ? l10n.lookupInThisVideo(formatTranscriptTimestampMs(source.startMs))
        : l10n.lookupInThisAudio(formatTranscriptTimestampMs(source.startMs));
    final line = source.lineText;
    final matchIndex = wholeWordIndexOf(line, word);

    return Padding(
      key: const ValueKey('lookup-source-context'),
      padding: EdgeInsets.only(bottom: t.space12),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: t.sunk,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            side: BorderSide(color: t.line),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(t.space12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading.toUpperCase(),
                style: tt.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: enjoyLetterSpacing(context, 11 * 0.09),
                  color: t.ink3,
                ),
              ),
              SizedBox(height: t.space4 + 2),
              Text.rich(
                TextSpan(
                  children: matchIndex < 0
                      ? [TextSpan(text: line)]
                      : [
                          TextSpan(text: line.substring(0, matchIndex)),
                          TextSpan(
                            text: line.substring(
                              matchIndex,
                              matchIndex + word.length,
                            ),
                            style: tt.bodyMedium?.copyWith(
                              fontSize: 14.5,
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                              color: t.ink,
                              backgroundColor: t.originalSoft,
                            ),
                          ),
                          TextSpan(
                            text: line.substring(matchIndex + word.length),
                          ),
                        ],
                ),
                style: tt.bodyMedium?.copyWith(
                  fontSize: 14.5,
                  height: 1.5,
                  color: t.ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
