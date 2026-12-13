import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_text_composer_sheet.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftInputDock extends StatefulWidget {
  const CraftInputDock({
    super.key,
    required this.controller,
    required this.textValue,
    required this.isCapturing,
    this.isStartingCapture = false,
    this.isVoiceLimitReached = false,
    required this.isBusy,
    required this.amplitude,
    required this.isWide,
    required this.inspirationPrompts,
    required this.onSubmittedText,
    required this.onSubmittedPromptText,
    required this.onStartCapture,
    required this.onStopCapture,
    required this.onCancelCapture,
  });

  final TextEditingController controller;
  final String textValue;
  final bool isCapturing;
  final bool isStartingCapture;
  final bool isVoiceLimitReached;
  final bool isBusy;

  /// Live capture amplitude (dBFS) at ~10 Hz; only the meter widgets
  /// listen, so ticks never rebuild this dock or the surrounding screen.
  final ValueListenable<double> amplitude;
  final bool isWide;
  final List<String> inspirationPrompts;
  final VoidCallback onSubmittedText;
  final ValueChanged<String> onSubmittedPromptText;
  final VoidCallback onStartCapture;
  final VoidCallback onStopCapture;
  final VoidCallback onCancelCapture;

  @override
  State<CraftInputDock> createState() => _CraftInputDockState();
}

class _CraftInputDockState extends State<CraftInputDock> {
  static const double _cancelDragThresholdPx = 56;

  final ValueNotifier<bool> _cancelHoverNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _limitReachedNotifier = ValueNotifier<bool>(false);
  OverlayEntry? _holdOverlay;
  double _holdStartGlobalY = 0;

  @override
  void didUpdateWidget(CraftInputDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final limitChanged =
        oldWidget.isVoiceLimitReached != widget.isVoiceLimitReached;
    if (limitChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _limitReachedNotifier.value = widget.isVoiceLimitReached;
      });
    }
    final wasActive = oldWidget.isCapturing || oldWidget.isStartingCapture;
    final isActive = widget.isCapturing || widget.isStartingCapture;
    if (!isActive && wasActive && _holdOverlay != null) {
      _removeHoldOverlay();
    }
  }

  @override
  void dispose() {
    _removeHoldOverlay();
    _cancelHoverNotifier.dispose();
    _limitReachedNotifier.dispose();
    super.dispose();
  }

  void _showHoldOverlay() {
    _removeHoldOverlay();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder: (ctx) => _HoldToTalkHud(
        amplitude: widget.amplitude,
        cancelHover: _cancelHoverNotifier,
        limitReached: _limitReachedNotifier,
      ),
    );
    overlay.insert(entry);
    _holdOverlay = entry;
  }

  void _removeHoldOverlay() {
    _holdOverlay?.remove();
    _holdOverlay?.dispose();
    _holdOverlay = null;
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (widget.isBusy || widget.isCapturing || widget.isStartingCapture) return;
    _holdStartGlobalY = details.globalPosition.dy;
    _cancelHoverNotifier.value = false;
    _limitReachedNotifier.value = false;
    widget.onStartCapture();
    _showHoldOverlay();
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (_holdOverlay == null) return;
    final dragUpPx = _holdStartGlobalY - details.globalPosition.dy;
    final nextCancelled = dragUpPx > _cancelDragThresholdPx;
    if (nextCancelled != _cancelHoverNotifier.value) {
      _cancelHoverNotifier.value = nextCancelled;
    }
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    if (_holdOverlay == null) return;
    final cancelled = _cancelHoverNotifier.value;
    _removeHoldOverlay();
    if (cancelled) {
      widget.onCancelCapture();
    } else {
      widget.onStopCapture();
    }
  }

  void _onLongPressCancel() {
    if (_holdOverlay == null) return;
    _removeHoldOverlay();
    widget.onCancelCapture();
  }

  Future<void> _openTextComposer() async {
    if (widget.isBusy) return;
    final submitted = await showCraftTextComposerSheet(
      context: context,
      initialText: widget.textValue,
      inspirationPrompts: widget.inspirationPrompts,
    );
    if (!mounted || submitted == null) return;
    widget.controller.clear();
    widget.onSubmittedPromptText(submitted);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;

    final isCaptureActive = widget.isCapturing || widget.isStartingCapture;

    if (!widget.isWide) {
      return Container(
        padding: EdgeInsets.fromLTRB(
          t.space12,
          t.space8,
          t.space12,
          MediaQuery.paddingOf(context).bottom + t.space12,
        ),
        decoration: BoxDecoration(
          color: t.paper,
          border: Border(top: BorderSide(color: t.line)),
        ),
        child: isCaptureActive && _holdOverlay == null
            ? _CapturingRow(
                amplitude: widget.amplitude,
                isLimitReached: widget.isVoiceLimitReached,
                onCancel: widget.onCancelCapture,
                onStop: widget.onStopCapture,
              )
            : Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: l10n.craftHoldToTalk,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.isBusy
                            ? null
                            : () => AppNotice.info(
                                context,
                                l10n.craftVoiceHoldHint,
                              ),
                        onLongPressStart: _onLongPressStart,
                        onLongPressMoveUpdate: _onLongPressMoveUpdate,
                        onLongPressEnd: _onLongPressEnd,
                        onLongPressCancel: _onLongPressCancel,
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: t.sunk,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(t.radiusTile),
                              side: BorderSide(color: t.line),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EnjoyIcons.micFill, size: 17, color: t.you),
                              const SizedBox(width: 8),
                              Text(
                                l10n.craftHoldToTalk,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: widget.isBusy ? t.ink3 : t.ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: t.space8),
                  Tooltip(
                    message: l10n.craftOpenTextComposer,
                    child: EnjoyPressable(
                      key: const ValueKey('craft-open-text-composer'),
                      onTap: widget.isBusy
                          ? null
                          : () => unawaited(_openTextComposer()),
                      borderRadius: BorderRadius.circular(t.radiusTile),
                      semanticsLabel: l10n.craftOpenTextComposer,
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          color: t.paper,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(t.radiusTile),
                            side: BorderSide(color: t.line),
                          ),
                        ),
                        child: Icon(
                          EnjoyIcons.keyboard,
                          size: 20,
                          color: t.ink2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      );
    }

    final canSubmitText =
        !widget.isBusy && meetsCraftMinTextLength(widget.textValue);
    final isLong = isCraftLongText(widget.textValue);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isLong && !isCaptureActive)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Icon(EnjoyIcons.info, size: 14, color: t.brandInk),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.craftLongTextHint,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: t.brandInk),
                  ),
                ),
              ],
            ),
          ),
        EnjoyCard(
          elevated: true,
          radius: t.radiusCard,
          padding: EdgeInsets.symmetric(
            horizontal: t.space12,
            vertical: t.space8,
          ),
          child: isCaptureActive
              ? _CapturingRow(
                  amplitude: widget.amplitude,
                  isLimitReached: widget.isVoiceLimitReached,
                  onCancel: widget.onCancelCapture,
                  onStop: widget.onStopCapture,
                )
              : Row(
                  children: [
                    EnjoyPressable(
                      onTap: widget.isBusy ? null : widget.onStartCapture,
                      borderRadius: BorderRadius.circular(t.radiusControl),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                          color: t.you,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(
                              t.radiusControl,
                            ),
                          ),
                          shadows: t.shadowRecordButton,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(EnjoyIcons.micFill, size: 16, color: t.onYou),
                            const SizedBox(width: 6),
                            Text(
                              l10n.craftClickToSpeak,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: t.onYou,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: t.space8),
                    Expanded(
                      child: TextField(
                        controller: widget.controller,
                        enabled: !widget.isBusy,
                        minLines: 1,
                        maxLines: 2,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) {
                          if (canSubmitText) widget.onSubmittedText();
                        },
                        decoration: InputDecoration(
                          hintText: l10n.craftInputPlaceholder,
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(width: t.space8),
                    EnjoyIconButton(
                      icon: EnjoyIcons.expand,
                      tooltip: l10n.craftComposerExpand,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      onPressed: widget.isBusy
                          ? null
                          : () => unawaited(_openTextComposer()),
                    ),
                    if (widget.textValue.trim().isNotEmpty) ...[
                      const SizedBox(width: 4),
                      EnjoyIconButton(
                        icon: EnjoyIcons.arrowRightDirectional,
                        tooltip: l10n.craftSendAction,
                        variant: canSubmitText
                            ? EnjoyButtonVariant.brand
                            : EnjoyButtonVariant.secondary,
                        size: 36,
                        onPressed: canSubmitText
                            ? widget.onSubmittedText
                            : null,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _HoldToTalkHud extends StatefulWidget {
  const _HoldToTalkHud({
    required this.amplitude,
    required this.cancelHover,
    required this.limitReached,
  });

  final ValueListenable<double> amplitude;
  final ValueNotifier<bool> cancelHover;
  final ValueNotifier<bool> limitReached;

  @override
  State<_HoldToTalkHud> createState() => _HoldToTalkHudState();
}

class _HoldToTalkHudState extends State<_HoldToTalkHud>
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
                            final level = ((db + 60) / 60).clamp(0.15, 1.0);
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(t.radiusFull),
                              child: LinearProgressIndicator(
                                value: level,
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
                                final secs = limitReached
                                    ? 60
                                    : (tenths ~/ 10).clamp(0, 60);
                                final mins = secs ~/ 60;
                                final rem = (secs % 60).toString().padLeft(
                                  2,
                                  '0',
                                );
                                return Text(
                                  '$mins:$rem / 1:00',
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

class _CapturingRow extends StatefulWidget {
  const _CapturingRow({
    required this.amplitude,
    this.isLimitReached = false,
    required this.onCancel,
    required this.onStop,
  });

  final ValueListenable<double> amplitude;
  final bool isLimitReached;
  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  State<_CapturingRow> createState() => _CapturingRowState();
}

class _CapturingRowState extends State<_CapturingRow>
    with TickerProviderStateMixin, RecordingElapsedTicker {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        EnjoyIconButton(
          icon: EnjoyIcons.close,
          tooltip: l10n.craftCaptureCancel,
          variant: EnjoyButtonVariant.ghost,
          onPressed: widget.onCancel,
        ),
        SizedBox(width: t.space8),
        Expanded(
          child: Row(
            children: [
              Icon(EnjoyIcons.waveformFill, size: 18, color: t.youInk),
              SizedBox(width: t.space8),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: widget.amplitude,
                  builder: (context, amplitudeDb, _) {
                    final normalizedLevel = ((amplitudeDb + 60) / 60).clamp(
                      0.15,
                      1.0,
                    );
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(t.radiusFull),
                      child: LinearProgressIndicator(
                        value: normalizedLevel,
                        minHeight: 6,
                        color: t.you,
                        backgroundColor: t.sunk,
                      ),
                    );
                  },
                ),
              ),
              SizedBox(width: t.space8),
              ValueListenableBuilder<int>(
                valueListenable: elapsedTenths,
                builder: (context, tenths, _) {
                  final secs = widget.isLimitReached
                      ? 60
                      : (tenths ~/ 10).clamp(0, 60);
                  final mins = secs ~/ 60;
                  final rem = (secs % 60).toString().padLeft(2, '0');
                  return Text(
                    '$mins:$rem / 1:00',
                    style: enjoyMonoStyle(
                      context,
                      size: 12,
                      weight: FontWeight.w600,
                      color: t.youInk,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        SizedBox(width: t.space8),
        EnjoyButton.brand(
          size: EnjoyButtonSize.small,
          icon: EnjoyIcons.stop,
          onPressed: widget.onStop,
          child: Text(l10n.craftCaptureStop),
        ),
      ],
    );
  }
}
