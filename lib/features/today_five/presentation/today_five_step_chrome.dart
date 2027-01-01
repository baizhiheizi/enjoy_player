/// Step progress bar and inline "Play original" pill for Today's 5 minutes.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class TodayFiveStepProgressBar extends StatelessWidget {
  const TodayFiveStepProgressBar({
    required this.stepIndex,
    required this.totalSteps,
    super.key,
  });

  final int stepIndex;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final count = totalSteps < 1 ? 1 : totalSteps;
    return ExcludeSemantics(
      child: Row(
        key: const ValueKey<String>('today-five-progress-bar'),
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 4,
                decoration: ShapeDecoration(
                  color: i < stepIndex
                      ? t.brandInk
                      : i == stepIndex
                      ? t.ink
                      : t.line,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class TodayFivePlayOriginalPill extends StatelessWidget {
  const TodayFivePlayOriginalPill({
    required this.isLoading,
    required this.isPlaying,
    required this.onTap,
    super.key,
  });

  final bool isLoading;
  final bool isPlaying;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final label = isPlaying ? l10n.pause : l10n.todayFivePlayOriginalAction;
    final radius = BorderRadius.circular(t.radiusControl);
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final minHeight = compact ? t.iconButtonSizePhone : t.controlHeight;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.originalSoft,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: t.originalLine),
        ),
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: EnjoyPressable(
          key: const ValueKey<String>('today-five-play-original'),
          borderRadius: radius,
          semanticsLabel: label,
          excludeSemantics: true,
          onTap: () {
            Haptics.selection(context);
            onTap();
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading)
                    LoadingIcon(size: 15, strokeWidth: 2, color: t.originalInk)
                  else
                    Icon(
                      isPlaying ? EnjoyIcons.pause : EnjoyIcons.play,
                      size: 15,
                      color: t.originalInk,
                    ),
                  SizedBox(width: t.space8 - 1),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: enjoyLetterSpacing(context, -0.1),
                        color: t.originalInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
