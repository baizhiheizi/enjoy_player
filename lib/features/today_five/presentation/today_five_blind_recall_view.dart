/// Minimalist blind-recall widgets for Home "Today's 5 minutes" sessions.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/today_five/domain/blind_recall_cue.dart';
import 'package:enjoy_player/features/today_five/domain/today_five_plan.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

String _formatRecordingElapsed(Duration elapsed) {
  final totalSeconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
  final mins = totalSeconds ~/ 60;
  final secs = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$mins:$secs';
}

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
                    decoration: ShapeDecoration(
                      color: t.shape,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  if (token.trailing.isNotEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 2),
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
    this.recordingElapsed = Duration.zero,
    super.key,
  });

  final bool isRecording;
  final VoidCallback? onToggleRecord;
  final VoidCallback? onPeek;
  final Duration recordingElapsed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    return Wrap(
      spacing: t.space8,
      runSpacing: t.space8,
      children: [
        if (isRecording)
          _ActiveRecordButton(
            key: const ValueKey<String>('today-five-blind-record'),
            label: l10n.todayFiveBlindRecallStopRevealAction,
            elapsed: recordingElapsed,
            onPressed: onToggleRecord,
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
          onPressed: isRecording ? null : onPeek,
          child: Text(l10n.todayFiveBlindRecallPeekAction),
        ),
      ],
    );
  }
}

class _ActiveRecordButton extends StatelessWidget {
  const _ActiveRecordButton({
    required this.label,
    required this.elapsed,
    required this.onPressed,
    super.key,
  });

  final String label;
  final Duration elapsed;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(t.radiusControl);
    final shape = RoundedSuperellipseBorder(borderRadius: radius);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.you,
        shape: shape,
        shadows: t.shadowRecordButton,
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: EnjoyPressable(
          borderRadius: radius,
          pressedScale: 0.97,
          semanticsLabel: label,
          onTap: onPressed == null
              ? null
              : () {
                  Haptics.selection(context);
                  onPressed!();
                },
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: 48,
              minHeight: t.controlHeight,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space16, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RecordingLiveDot(color: t.onYou),
                  SizedBox(width: t.space8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelLarge?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        letterSpacing: enjoyLetterSpacing(context, -0.1),
                        color: t.onYou,
                      ),
                    ),
                  ),
                  SizedBox(width: t.space8),
                  Text(
                    _formatRecordingElapsed(elapsed),
                    key: const ValueKey<String>('today-five-recording-timer'),
                    style: enjoyMonoStyle(
                      context,
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: t.onYou,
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

class _RecordingLiveDot extends StatefulWidget {
  const _RecordingLiveDot({required this.color});

  final Color color;

  @override
  State<_RecordingLiveDot> createState() => _RecordingLiveDotState();
}

class _RecordingLiveDotState extends State<_RecordingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      if (_controller.isAnimating) {
        _controller.stop();
        _controller.value = 0;
      }
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      return Container(
        key: const ValueKey<String>('today-five-recording-dot'),
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final opacity =
              (0.65 + 0.35 * math.cos(_controller.value * 2 * math.pi)).clamp(
                0.3,
                1.0,
              );
          return Opacity(opacity: opacity, child: child);
        },
        child: Container(
          key: const ValueKey<String>('today-five-recording-dot'),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
        ),
      ),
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
    final t = EnjoyThemeTokens.of(context);

    return Row(
      children: [
        Expanded(
          child: EnjoyButton.secondary(
            key: const ValueKey<String>('today-five-blind-retry'),
            icon: EnjoyIcons.replay,
            expand: true,
            onPressed: onRetry,
            child: Text(
              l10n.todayFiveBlindRecallRetryAction,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        SizedBox(width: t.space12),
        Expanded(
          child: EnjoyButton.brand(
            key: const ValueKey<String>('today-five-blind-remembered'),
            icon: EnjoyIcons.check,
            expand: true,
            onPressed: onRemembered,
            child: Text(
              l10n.todayFiveBlindRecallRememberedAction,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}
