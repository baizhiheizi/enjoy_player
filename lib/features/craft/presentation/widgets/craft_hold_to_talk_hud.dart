/// Full-screen hold-to-talk HUD shown while a Craft voice capture is held.
library;

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftHoldToTalkHud extends StatefulWidget {
  const CraftHoldToTalkHud({
    required this.amplitude,
    required this.cancelHover,
    required this.limitReached,
    super.key,
  });

  final ValueListenable<double> amplitude;
  final ValueNotifier<bool> cancelHover;
  final ValueNotifier<bool> limitReached;

  @override
  State<CraftHoldToTalkHud> createState() => _CraftHoldToTalkHudState();
}

class _CraftHoldToTalkHudState extends State<CraftHoldToTalkHud>
    with TickerProviderStateMixin, RecordingElapsedTicker {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: t.scrim,
      child: ValueListenableBuilder<bool>(
        valueListenable: widget.cancelHover,
        builder: (context, cancelling, _) {
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: AnimatedContainer(
                    duration: t.motionFast,
                    width: 224,
                    padding: EdgeInsets.all(t.space20),
                    decoration: ShapeDecoration(
                      color: cancelling ? t.danger : t.you,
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
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(t.radiusFull),
                              child: LinearProgressIndicator(
                                value: craftCaptureLevelFromDb(db),
                                minHeight: 8,
                                color: t.onYou,
                                backgroundColor: t.onYou.withValues(
                                  alpha: 0.25,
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
                              valueListenable: elapsedTenths,
                              builder: (context, tenths, _) {
                                return Text(
                                  formatCraftCaptureElapsed(
                                    tenths,
                                    isLimitReached: limitReached,
                                  ),
                                  style: enjoyMonoStyle(
                                    context,
                                    size: 13.5,
                                    weight: FontWeight.w600,
                                    color: t.onYou,
                                  ),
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
                padding: EdgeInsets.only(bottom: t.space16),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space16,
                    vertical: t.space8,
                  ),
                  decoration: ShapeDecoration(
                    color: cancelling
                        ? t.danger
                        : t.paper.withValues(alpha: 0.2),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    cancelling
                        ? l10n.craftReleaseToCancel
                        : l10n.craftSlideUpToCancel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: t.onYou,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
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
                      : l10n.craftReleaseToSend,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: cancelling ? t.danger : t.ink,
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
