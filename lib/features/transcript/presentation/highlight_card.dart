/// Minimalist Duet card for a single curated transcript highlight.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class HighlightCard extends StatelessWidget {
  const HighlightCard({
    required this.item,
    required this.selected,
    required this.onToggleSelected,
    required this.onJump,
    required this.onRemix,
    super.key,
  });

  final MediaHighlightItem item;
  final bool selected;
  final VoidCallback onToggleSelected;
  final VoidCallback onJump;
  final VoidCallback onRemix;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final typography = TranscriptTypographyTokens.of(context);
    final radius = BorderRadius.circular(t.radiusCard);

    return Container(
      decoration: ShapeDecoration(
        color: selected ? t.originalSoft.withValues(alpha: 0.45) : t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? t.originalLine : t.line),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(t.space12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tooltip(
              message: l10n.highlightsSelectTooltip,
              child: Checkbox(
                value: selected,
                onChanged: (_) {
                  Haptics.selection(context);
                  onToggleSelected();
                },
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EnjoyPressable(
                    onTap: () {
                      Haptics.selection(context);
                      onJump();
                    },
                    borderRadius: BorderRadius.circular(t.radiusControl),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: t.space4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatTranscriptTimestampMs(item.startMs),
                            style: typography.timestampStyle.copyWith(
                              color: t.originalInk,
                              height: 1.2,
                            ),
                          ),
                          SizedBox(height: t.space4),
                          _HighlightedSentenceText(
                            text: item.text,
                            chunk: item.reusableChunk,
                            baseStyle: tt.bodyMedium?.copyWith(
                              color: t.ink,
                              height: 1.45,
                            ),
                            highlightBackground: t.originalSoft,
                            highlightColor: t.originalInk,
                          ),
                          if (item.translation != null) ...[
                            SizedBox(height: t.space4),
                            Container(
                              padding: EdgeInsetsDirectional.only(
                                start: t.space8,
                              ),
                              decoration: BoxDecoration(
                                border: BorderDirectional(
                                  start: BorderSide(color: t.line, width: 2),
                                ),
                              ),
                              child: Text(
                                item.translation!,
                                style: tt.bodySmall?.copyWith(
                                  color: t.ink2,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                          if (item.note != null) ...[
                            SizedBox(height: t.space4),
                            Text(
                              item.note!,
                              style: tt.labelSmall?.copyWith(
                                color: t.ink3,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: t.space4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: EnjoyButton.ghost(
                      size: EnjoyButtonSize.small,
                      icon: EnjoyIcons.sparkle,
                      onPressed: onRemix,
                      child: Text(l10n.remixAction),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HighlightedSentenceText extends StatelessWidget {
  const _HighlightedSentenceText({
    required this.text,
    required this.chunk,
    required this.baseStyle,
    required this.highlightBackground,
    required this.highlightColor,
  });

  final String text;
  final String? chunk;
  final TextStyle? baseStyle;
  final Color highlightBackground;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    final target = chunk?.trim() ?? '';
    if (target.isEmpty) {
      return Text(text, style: baseStyle);
    }
    final match = RegExp(
      RegExp.escape(target),
      caseSensitive: false,
      unicode: true,
    ).firstMatch(text);
    if (match == null) {
      return Text(text, style: baseStyle);
    }
    final before = text.substring(0, match.start);
    final matched = text.substring(match.start, match.end);
    final after = text.substring(match.end);
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          TextSpan(
            text: matched,
            style: baseStyle?.copyWith(
              color: highlightColor,
              fontWeight: FontWeight.w600,
              backgroundColor: highlightBackground,
            ),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }
}
