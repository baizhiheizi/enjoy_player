part of 'practice_poster_widget.dart';

class _PracticePosterQuoteBlock extends StatelessWidget {
  const _PracticePosterQuoteBlock({required this.quote, required this.accent});

  final PracticePosterQuote quote;
  final Color accent;

  static final _anyWhitespaceRegExp = RegExp(r'\s');
  static final _nonWhitespaceRegExp = RegExp(r'\S+');

  static TextStyle? _quoteMarkStyle(
    BuildContext context,
    Color accent, {
    required double fontSize,
  }) {
    return Theme.of(context).textTheme.displaySmall?.copyWith(
      fontFamily: kLiterataFamily,
      fontSize: fontSize,
      height: 1.0,
      fontWeight: FontWeight.w600,
      color: accent.withValues(alpha: 0.52),
    );
  }

  static TextStyle? _quoteTextStyle(
    BuildContext context, {
    required double opacity,
    required double fontSize,
    FontWeight fontWeight = FontWeight.w600,
  }) {
    return Theme.of(context).textTheme.displaySmall?.copyWith(
      fontFamily: kLiterataFamily,
      fontSize: fontSize,
      height: 1.35,
      fontWeight: fontWeight,
      fontStyle: FontStyle.italic,
      color: Colors.white.withValues(alpha: opacity),
      letterSpacing: 0.18,
    );
  }

  static TextSpan _shadowingQuoteSpan({
    required String text,
    required TextStyle? baseStyle,
    required int highlightWords,
  }) {
    final (lead, tail) = _splitShadowingHighlight(
      text,
      wordCount: highlightWords,
    );
    if (lead.isEmpty) {
      return TextSpan(text: text, style: baseStyle);
    }
    return TextSpan(
      children: [
        TextSpan(
          text: lead,
          style: baseStyle?.copyWith(
            color: AppColors.echoActive,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (tail.isNotEmpty) TextSpan(text: tail, style: baseStyle),
      ],
    );
  }

  /// First [wordCount] words (or ~4 CJK chars) — karaoke / shadowing lead-in.
  static (String lead, String tail) _splitShadowingHighlight(
    String text, {
    int wordCount = 3,
    int cjkCharCount = 4,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return ('', '');

    if (!_anyWhitespaceRegExp.hasMatch(trimmed)) {
      if (trimmed.length <= cjkCharCount) return (trimmed, '');
      return (
        trimmed.substring(0, cjkCharCount),
        trimmed.substring(cjkCharCount),
      );
    }

    final matches = _nonWhitespaceRegExp.allMatches(trimmed).toList();
    if (matches.isEmpty) return (trimmed, '');
    if (matches.length <= wordCount) return (trimmed, '');

    final leadEnd = matches[wordCount - 1].end;
    return (trimmed.substring(0, leadEnd), trimmed.substring(leadEnd));
  }

  @override
  Widget build(BuildContext context) {
    const maxQuoteLines = 2;
    const fontSize = 18.0;
    const markSize = 32.0;
    final quoteText = quote.line.displayText;
    final primaryStyle = _quoteTextStyle(
      context,
      opacity: 0.97,
      fontSize: fontSize,
    );
    final markStyle = _quoteMarkStyle(context, accent, fontSize: markSize);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('“', style: markStyle),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text.rich(
            _shadowingQuoteSpan(
              text: quoteText,
              baseStyle: primaryStyle,
              highlightWords: 4,
            ),
            maxLines: maxQuoteLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _PracticePosterFooter extends StatelessWidget {
  const _PracticePosterFooter({required this.labels, required this.accent});

  final PracticePosterLabels labels;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: QrImageView(
              data: practicePosterDownloadUrl,
              size: 68,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            labels.qrHint,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.accent,
  });

  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontFamily: kLiterataFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                height: 1.1,
                color: Colors.white,
                letterSpacing: 0.15,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10,
                height: 1.2,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.62),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
