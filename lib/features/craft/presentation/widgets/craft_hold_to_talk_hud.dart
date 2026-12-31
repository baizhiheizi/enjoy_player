/// Full-screen hold-to-talk HUD shown while a Craft voice capture is held.
library;

import 'dart:async';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:material_ui/material_ui.dart';

enum CraftHoldGestureMode { send, cancel, lock }

class CraftHoldToTalkHud extends StatefulWidget {
  const CraftHoldToTalkHud({
    required this.amplitude,
    required this.gestureMode,
    required this.limitReached,
    this.maxSeconds = craftCaptureLimitSeconds,
    this.asrCreditsPerMinute = 640,
    this.reviewBeforeCraft = false,
    this.getElapsedMs,
    super.key,
  });

  final ValueListenable<double> amplitude;
  final ValueNotifier<CraftHoldGestureMode> gestureMode;
  final ValueNotifier<bool> limitReached;
  final int maxSeconds;
  final int asrCreditsPerMinute;
  final bool reviewBeforeCraft;
  final int Function()? getElapsedMs;

  @override
  State<CraftHoldToTalkHud> createState() => _CraftHoldToTalkHudState();
}

class _CraftHoldToTalkHudState extends State<CraftHoldToTalkHud> {
  final ValueNotifier<int> _elapsedSeconds = ValueNotifier<int>(0);
  final DateTime _startedAt = DateTime.now();
  Timer? _timer;

  int get _maxSeconds => widget.maxSeconds < 1 ? 1 : widget.maxSeconds;

  @override
  void initState() {
    super.initState();
    _readNow();
    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _readNow(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _elapsedSeconds.dispose();
    super.dispose();
  }

  void _readNow() {
    if (!mounted) return;
    final getter = widget.getElapsedMs;
    final ms = getter != null
        ? getter()
        : DateTime.now().difference(_startedAt).inMilliseconds;
    final secs = (ms ~/ 1000).clamp(0, _maxSeconds);
    if (_elapsedSeconds.value != secs) _elapsedSeconds.value = secs;
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final inactivePillFill = t.video.withValues(alpha: 0.92);
    final inactivePillBorder = t.onYou.withValues(alpha: 0.28);

    return Material(
      color: t.video.withValues(alpha: 0.80),
      child: ValueListenableBuilder<CraftHoldGestureMode>(
        valueListenable: widget.gestureMode,
        builder: (context, mode, _) {
          final cancelling = mode == CraftHoldGestureMode.cancel;
          final locking = mode == CraftHoldGestureMode.lock;
          final cardColor = cancelling
              ? t.danger
              : (locking ? t.brandInk : t.you);
          final cardFg = cancelling
              ? cs.onError
              : (locking ? cs.onPrimary : t.onYou);
          final lockFg = locking ? cs.onPrimary : t.onYou;
          final cancelFg = cancelling ? cs.onError : t.onYou;
          final sendCopy = widget.reviewBeforeCraft
              ? l10n.craftReleaseToReview
              : l10n.craftReleaseToSend;

          return Column(
            children: [
              Expanded(
                child: Center(
                  child: AnimatedContainer(
                    duration: enjoyMotionDuration(context, t.motionFast),
                    width: 240,
                    padding: EdgeInsets.all(t.space20),
                    decoration: ShapeDecoration(
                      color: cardColor,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusCardLarge),
                      ),
                      shadows: t.shadowRecordButton,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ValueListenableBuilder<double>(
                          valueListenable: widget.amplitude,
                          builder: (context, db, _) {
                            final level = craftCaptureLevelFromDb(db);
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(t.radiusFull),
                              child: Container(
                                height: 8,
                                color: cardFg.withValues(alpha: 0.25),
                                alignment: AlignmentDirectional.centerStart,
                                child: FractionallySizedBox(
                                  widthFactor: level,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: cardFg,
                                      borderRadius: BorderRadius.circular(
                                        t.radiusFull,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        SizedBox(height: t.space12),
                        ValueListenableBuilder<bool>(
                          valueListenable: widget.limitReached,
                          builder: (context, limitReached, _) {
                            return ValueListenableBuilder<int>(
                              valueListenable: _elapsedSeconds,
                              builder: (context, rawSecs, _) {
                                final secs = limitReached
                                    ? _maxSeconds
                                    : rawSecs;
                                final nearLimit = isCraftNearLimit(
                                  secs,
                                  _maxSeconds,
                                );
                                final estimatedCredits =
                                    estimateCraftLiveAsrCredits(
                                      secs,
                                      widget.asrCreditsPerMinute,
                                    );
                                final highlightNearLimit =
                                    nearLimit && !cancelling;
                                return Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: t.space8,
                                  runSpacing: t.space4,
                                  children: [
                                    Container(
                                      padding: highlightNearLimit
                                          ? const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 2,
                                            )
                                          : EdgeInsets.zero,
                                      decoration: highlightNearLimit
                                          ? ShapeDecoration(
                                              color: t.paper,
                                              shape: const StadiumBorder(),
                                            )
                                          : null,
                                      child: Text(
                                        '${formatCraftClock(secs)} / ${formatCraftClock(_maxSeconds)}',
                                        style: enjoyMonoStyle(
                                          context,
                                          size: 13.5,
                                          weight: FontWeight.w600,
                                          color: highlightNearLimit
                                              ? t.brandInk
                                              : cardFg,
                                        ),
                                      ),
                                    ),
                                    if (estimatedCredits > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: ShapeDecoration(
                                          color: cardFg.withValues(alpha: 0.16),
                                          shape: const StadiumBorder(),
                                        ),
                                        child: Text(
                                          l10n.craftLiveAsrCreditsEstimate(
                                            estimatedCredits.toString(),
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                                color: cardFg,
                                              ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space16,
                  0,
                  t.space16,
                  t.space16,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: t.space12,
                  runSpacing: t.space8,
                  children: [
                    Container(
                      key: const ValueKey('craft-hold-lock-pill'),
                      padding: EdgeInsets.symmetric(
                        horizontal: t.space16,
                        vertical: t.space8,
                      ),
                      decoration: ShapeDecoration(
                        color: locking ? t.brandInk : inactivePillFill,
                        shape: StadiumBorder(
                          side: locking
                              ? BorderSide.none
                              : BorderSide(color: inactivePillBorder),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(EnjoyIcons.lock, size: 14, color: lockFg),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              locking
                                  ? l10n.craftReleaseToLock
                                  : l10n.craftSlideLeftToLock,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: lockFg,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      key: const ValueKey('craft-hold-cancel-pill'),
                      padding: EdgeInsets.symmetric(
                        horizontal: t.space16,
                        vertical: t.space8,
                      ),
                      decoration: ShapeDecoration(
                        color: cancelling ? t.danger : inactivePillFill,
                        shape: StadiumBorder(
                          side: cancelling
                              ? BorderSide.none
                              : BorderSide(color: inactivePillBorder),
                        ),
                      ),
                      child: Text(
                        cancelling
                            ? l10n.craftReleaseToCancel
                            : l10n.craftSlideUpToCancel,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: cancelFg,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  t.space24,
                  t.space20,
                  t.space24,
                  MediaQuery.paddingOf(context).bottom + t.space24,
                ),
                decoration: ShapeDecoration(
                  color: t.paper,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(t.radius2xl),
                    ),
                  ),
                ),
                child: Text(
                  cancelling
                      ? l10n.craftReleaseToCancel
                      : (locking ? l10n.craftReleaseToLock : sendCopy),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: cancelling
                        ? t.danger
                        : (locking ? t.brandInk : t.ink),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
