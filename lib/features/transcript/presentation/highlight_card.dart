/// Editorial Duet card for a single curated transcript highlight.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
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
    this.selectionMode = false,
    this.isActive = false,
    super.key,
  });

  final MediaHighlightItem item;
  final bool selected;
  final VoidCallback onToggleSelected;
  final VoidCallback onJump;
  final VoidCallback onRemix;
  final bool selectionMode;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final typography = TranscriptTypographyTokens.of(context);
    final radius = BorderRadius.circular(t.radiusLg);
    final showCheckbox = selectionMode;
    final highlightedBorder = selected
        ? t.originalLine
        : isActive
        ? t.originalLine.withValues(alpha: 0.72)
        : t.line;
    final translation = item.translation?.trim();
    final note = item.note?.trim();

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _TimestampPill(
              timestamp: formatTranscriptTimestampMs(item.startMs),
              isActive: isActive,
              onTap: () {
                Haptics.selection(context);
                onJump();
              },
            ),
            const Spacer(),
            _RemixPill(
              label: l10n.remixAction,
              onTap: () {
                Haptics.selection(context);
                onRemix();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        _HighlightedSentenceText(
          text: item.text,
          chunk: item.reusableChunk,
          baseStyle: typography.bodyStyle.copyWith(
            fontSize: 16.5,
            height: 1.48,
            color: t.ink,
          ),
          highlightColor: t.originalInk,
          underlineColor: t.original.withValues(alpha: 0.45),
        ),
        if (translation != null && translation.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            translation,
            style: typography.secondaryStyle.copyWith(
              fontSize: 13.5,
              color: t.ink2,
              height: 1.45,
            ),
          ),
        ],
        if (note != null && note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            note,
            style: tt.bodySmall?.copyWith(
              fontSize: 12.5,
              color: t.ink3,
              height: 1.4,
            ),
          ),
        ],
      ],
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: selected ? t.originalSoft.withValues(alpha: 0.45) : t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: highlightedBorder),
        ),
        shadows: isActive ? t.shadowLift : const [],
      ),
      child: EnjoyPressable(
        onTap: () {
          Haptics.selection(context);
          if (showCheckbox) {
            onToggleSelected();
          } else {
            onJump();
          }
        },
        borderRadius: radius,
        pressedScale: 0.995,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            showCheckbox ? 4 : 16,
            14,
            16,
            12,
          ),
          child: showCheckbox
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tooltip(
                      message: l10n.highlightsSelectTooltip,
                      child: EnjoyCheckbox(
                        value: selected,
                        onChanged: (_) {
                          Haptics.selection(context);
                          onToggleSelected();
                        },
                      ),
                    ),
                    Expanded(child: body),
                  ],
                )
              : body,
        ),
      ),
    );
  }
}

class _TimestampPill extends StatelessWidget {
  const _TimestampPill({
    required this.timestamp,
    required this.isActive,
    required this.onTap,
  });

  final String timestamp;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final typography = TranscriptTypographyTokens.of(context);
    final fg = isActive ? t.originalInk : t.ink2;
    return EnjoyPressable(
      onTap: onTap,
      shape: const StadiumBorder(),
      pressedScale: 0.96,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: ShapeDecoration(
          color: isActive ? t.originalSoft : t.sunk,
          shape: StadiumBorder(
            side: BorderSide(
              color: isActive ? t.originalLine : Colors.transparent,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(EnjoyIcons.play, size: 11, color: fg),
            const SizedBox(width: 5),
            Text(
              timestamp,
              style: typography.timestampStyle.copyWith(
                fontSize: 12,
                color: fg,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemixPill extends StatelessWidget {
  const _RemixPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyPressable(
      onTap: onTap,
      shape: const StadiumBorder(),
      pressedScale: 0.96,
      washColor: t.youSoft,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: ShapeDecoration(
          color: t.sunk,
          shape: StadiumBorder(side: BorderSide(color: t.line)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(EnjoyIcons.sparkle, size: 13, color: t.youInk),
            const SizedBox(width: 5),
            Text(
              label,
              style: tt.labelMedium?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: t.ink2,
                height: 1.15,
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
    required this.highlightColor,
    required this.underlineColor,
  });

  final String text;
  final String? chunk;
  final TextStyle baseStyle;
  final Color highlightColor;
  final Color underlineColor;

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
            style: baseStyle.copyWith(
              color: highlightColor,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: underlineColor,
              decorationThickness: 2,
            ),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }
}
