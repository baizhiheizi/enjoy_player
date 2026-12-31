import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// High-contrast error or recoverable-notice banner inside a flashcard tab.
class FlashcardSoftError extends StatelessWidget {
  const FlashcardSoftError({
    super.key,
    required this.message,
    this.isNotice = false,
  });

  final String message;

  /// True for recoverable business states (such as credits exhaustion), which
  /// render on calm neutral chrome rather than red fault chrome.
  final bool isNotice;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final bg = isNotice ? t.sunk : t.paper;
    final fg = isNotice ? t.ink2 : t.danger;
    final border = isNotice ? t.line : t.danger.withValues(alpha: 0.35);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: bg,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
          side: BorderSide(color: border),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space8,
        ),
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: fg, height: 1.4),
        ),
      ),
    );
  }
}
