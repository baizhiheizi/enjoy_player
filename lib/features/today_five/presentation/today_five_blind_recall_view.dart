/// Minimalist blind-recall widgets for Home "Today's 5 minutes" sessions.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/today_five/domain/blind_recall_cue.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class TodayFiveBlindRecallMask extends StatelessWidget {
  const TodayFiveBlindRecallMask({required this.targetText, super.key});

  final String targetText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tokens = buildBlindRecallMaskTokens(targetText);

    return Semantics(
      label: l10n.todayFiveBlindRecallHiddenLabel,
      child: ExcludeSemantics(
        child: Wrap(
          key: const ValueKey<String>('today-five-blind-mask'),
          spacing: 8,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            for (final token in tokens)
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    width: token.widthPx,
                    height: 18,
                    decoration: BoxDecoration(
                      color: t.sunk,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  if (token.trailing.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(
                        token.trailing,
                        style: enjoyDisplayStyle(
                          context,
                          size: 18,
                          color: t.ink3,
                          height: 1.0,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class TodayFiveBlindRecallHint extends StatelessWidget {
  const TodayFiveBlindRecallHint({
    required this.item,
    required this.hintUsed,
    required this.onHint,
    super.key,
  });

  final TodayFiveItem item;
  final bool hintUsed;
  final VoidCallback? onHint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final chunk = item.reusableChunk?.trim();
    final hasChunk = chunk != null && chunk.isNotEmpty;

    if (!hintUsed) {
      return EnjoyButton.ghost(
        key: const ValueKey<String>('today-five-blind-hint'),
        size: EnjoyButtonSize.small,
        icon: EnjoyIcons.lightbulb,
        onPressed: onHint,
        child: Text(l10n.todayFiveBlindRecallHintAction),
      );
    }

    final label = hasChunk
        ? l10n.todayFiveBlindRecallChunkHint(chunk)
        : buildBlindRecallMaskedCue(item.text);

    return Container(
      key: const ValueKey<String>('today-five-blind-hint-text'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: t.originalSoft,
        shape: const StadiumBorder(),
      ),
      child: Text(
        label,
        style: tt.labelSmall?.copyWith(
          color: t.originalInk,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class TodayFiveBlindRecallRevealActions extends StatelessWidget {
  const TodayFiveBlindRecallRevealActions({
    required this.isRecording,
    required this.onToggleRecord,
    required this.onPeek,
    super.key,
  });

  final bool isRecording;
  final VoidCallback? onToggleRecord;
  final VoidCallback? onPeek;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    return Wrap(
      spacing: t.space8,
      runSpacing: t.space8,
      children: [
        if (isRecording)
          EnjoyButton.secondary(
            key: const ValueKey<String>('today-five-blind-record'),
            icon: EnjoyIcons.stop,
            onPressed: onToggleRecord,
            child: Text(l10n.todayFiveBlindRecallStopRevealAction),
          )
        else
          EnjoyButton.brand(
            key: const ValueKey<String>('today-five-blind-record'),
            icon: EnjoyIcons.mic,
            onPressed: onToggleRecord,
            child: Text(l10n.todayFiveBlindRecallRecordAction),
          ),
        EnjoyButton.secondary(
          key: const ValueKey<String>('today-five-blind-peek'),
          icon: EnjoyIcons.eye,
          onPressed: onPeek,
          child: Text(l10n.todayFiveBlindRecallPeekAction),
        ),
      ],
    );
  }
}

class TodayFiveBlindRecallChunkPill extends StatelessWidget {
  const TodayFiveBlindRecallChunkPill({required this.chunk, super.key});

  final String chunk;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(
        color: t.originalSoft,
        shape: const StadiumBorder(),
      ),
      child: Text(
        l10n.todayFiveBlindRecallChunkHint(chunk),
        style: tt.labelSmall?.copyWith(
          color: t.originalInk,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class TodayFiveBlindRecallOutcomeBar extends StatelessWidget {
  const TodayFiveBlindRecallOutcomeBar({
    required this.onRetry,
    required this.onRemembered,
    super.key,
  });

  final VoidCallback? onRetry;
  final VoidCallback? onRemembered;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Row(
      children: [
        EnjoyButton.secondary(
          key: const ValueKey<String>('today-five-blind-retry'),
          icon: EnjoyIcons.replay,
          onPressed: onRetry,
          child: Text(l10n.todayFiveBlindRecallRetryAction),
        ),
        const Spacer(),
        EnjoyButton.brand(
          key: const ValueKey<String>('today-five-blind-remembered'),
          icon: EnjoyIcons.check,
          onPressed: onRemembered,
          child: Text(l10n.todayFiveBlindRecallRememberedAction),
        ),
      ],
    );
  }
}
