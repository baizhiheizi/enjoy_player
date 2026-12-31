/// Progress chrome for the review session: exit, gradient bar, counter, remaining, undo.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Balanced 3-zone header: exit on start, centered counter + gradient bar,
/// remaining count + fixed-width undo slot on end.
class VocabularyReviewSessionHeader extends StatelessWidget {
  const VocabularyReviewSessionHeader({
    super.key,
    required this.current,
    required this.total,
    required this.remaining,
    required this.canUndo,
    required this.ratingInFlight,
    required this.onClose,
    required this.onUndo,
  });

  final int current;
  final int total;
  final int remaining;
  final bool canUndo;
  final bool ratingInFlight;
  final VoidCallback onClose;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= t.breakpointCompact;
    final progress = total <= 0 ? 0.0 : (current / total).clamp(0.0, 1.0);
    final sideWidth = wide ? 216.0 : 48.0;

    final leftZone = SizedBox(
      width: sideWidth,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: wide
            ? Tooltip(
                message: l10n.vocabularyExitReview,
                child: EnjoyPressable(
                  onTap: onClose,
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  semanticsLabel: l10n.vocabularyExitReview,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(EnjoyIcons.close, size: 18, color: t.ink2),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            l10n.vocabularyExitReview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.labelMedium?.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: t.ink2,
                            ),
                          ),
                        ),
                        if (isDesktop) ...[
                          const SizedBox(width: 8),
                          const EnjoyKeycap(label: 'Esc'),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            : EnjoyIconButton(
                icon: EnjoyIcons.close,
                variant: EnjoyButtonVariant.ghost,
                size: t.iconButtonSizePhone,
                tooltip: l10n.vocabularyExitReview,
                onPressed: onClose,
              ),
      ),
    );

    final undoButton = wide
        ? Tooltip(
            message: l10n.vocabularyUndo,
            child: EnjoyPressable(
              onTap: canUndo && !ratingInFlight ? onUndo : null,
              borderRadius: BorderRadius.circular(t.radiusControl),
              semanticsLabel: l10n.vocabularyUndo,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(EnjoyIcons.undo, size: 16, color: t.ink2),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        l10n.vocabularyUndo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: t.ink2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : EnjoyIconButton(
            icon: EnjoyIcons.undo,
            variant: EnjoyButtonVariant.ghost,
            size: t.iconButtonSizePhone,
            tooltip: l10n.vocabularyUndo,
            onPressed: canUndo && !ratingInFlight ? onUndo : null,
          );

    final rightZone = SizedBox(
      width: sideWidth,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (wide && remaining > 0) ...[
            Flexible(
              child: Text(
                l10n.vocabularyRemainingCount(remaining),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tt.labelSmall?.copyWith(
                  fontSize: 12.5,
                  color: t.ink3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: wide ? 112 : t.iconButtonSizePhone,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Visibility(
                visible: canUndo,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: undoButton,
              ),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        wide ? t.space20 : t.space12,
        t.space8,
        wide ? t.space20 : t.space12,
        t.space8,
      ),
      child: Row(
        children: [
          leftZone,
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.vocabularyProgress(current, total),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: enjoyMonoStyle(
                        context,
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: t.ink2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Container(
                        height: 4,
                        width: double.infinity,
                        color: t.sunk,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: progress),
                          duration: enjoyMotionDuration(
                            context,
                            t.motionStandard,
                          ),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) {
                            return Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FractionallySizedBox(
                                widthFactor: value,
                                heightFactor: 1,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(gradient: t.logo),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          rightZone,
        ],
      ),
    );
  }
}
