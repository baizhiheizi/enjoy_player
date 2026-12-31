import 'dart:async';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_hold_to_talk_hud.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_narrow_input_row.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_text_composer_sheet.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_wide_input_row.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

class CraftInputDock extends StatefulWidget {
  const CraftInputDock({
    super.key,
    required this.controller,
    required this.isCapturing,
    this.isStartingCapture = false,
    this.isPaused = false,
    this.isVoiceLimitReached = false,
    this.maxDurationSeconds = craftCaptureLimitSeconds,
    this.asrCreditsPerMinute = 640,
    this.hasExtendedVoiceLimit = false,
    this.reviewBeforeCraft = false,
    this.getElapsedMs,
    this.onToggleReviewBeforeCraft,
    this.onPauseCapture,
    this.onResumeCapture,
    this.onUpgradeVoiceLimit,
    required this.isBusy,
    required this.voiceBlocked,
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
  final bool isCapturing;
  final bool isStartingCapture;
  final bool isPaused;
  final bool isVoiceLimitReached;
  final int maxDurationSeconds;
  final int asrCreditsPerMinute;
  final bool hasExtendedVoiceLimit;
  final bool reviewBeforeCraft;
  final int Function()? getElapsedMs;
  final VoidCallback? onToggleReviewBeforeCraft;
  final VoidCallback? onPauseCapture;
  final VoidCallback? onResumeCapture;
  final VoidCallback? onUpgradeVoiceLimit;
  final bool isBusy;
  final bool voiceBlocked;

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
  static const double _lockDragThresholdPx = 56;

  final ValueNotifier<CraftHoldGestureMode> _holdModeNotifier =
      ValueNotifier<CraftHoldGestureMode>(CraftHoldGestureMode.send);
  final ValueNotifier<bool> _limitReachedNotifier = ValueNotifier<bool>(false);
  OverlayEntry? _holdOverlay;
  double _holdStartGlobalX = 0;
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
    _holdModeNotifier.dispose();
    _limitReachedNotifier.dispose();
    super.dispose();
  }

  void _showHoldOverlay() {
    _removeHoldOverlay();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder: (ctx) => CraftHoldToTalkHud(
        amplitude: widget.amplitude,
        gestureMode: _holdModeNotifier,
        limitReached: _limitReachedNotifier,
        maxSeconds: widget.maxDurationSeconds,
        asrCreditsPerMinute: widget.asrCreditsPerMinute,
        reviewBeforeCraft: widget.reviewBeforeCraft,
        getElapsedMs: widget.getElapsedMs,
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
    if (widget.voiceBlocked || widget.isCapturing || widget.isStartingCapture) {
      return;
    }
    _holdStartGlobalX = details.globalPosition.dx;
    _holdStartGlobalY = details.globalPosition.dy;
    _holdModeNotifier.value = CraftHoldGestureMode.send;
    _limitReachedNotifier.value = false;
    Haptics.impactMedium(context);
    widget.onStartCapture();
    _showHoldOverlay();
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (_holdOverlay == null) return;
    final dragUpPx = _holdStartGlobalY - details.globalPosition.dy;
    final dragLeftPx = _holdStartGlobalX - details.globalPosition.dx;
    final nextMode = dragUpPx > _cancelDragThresholdPx
        ? CraftHoldGestureMode.cancel
        : (dragLeftPx > _lockDragThresholdPx
              ? CraftHoldGestureMode.lock
              : CraftHoldGestureMode.send);
    if (nextMode != _holdModeNotifier.value) {
      _holdModeNotifier.value = nextMode;
      Haptics.selection(context);
    }
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    if (_holdOverlay == null) return;
    final mode = _holdModeNotifier.value;
    _holdModeNotifier.value = CraftHoldGestureMode.send;
    _removeHoldOverlay();
    switch (mode) {
      case CraftHoldGestureMode.cancel:
        widget.onCancelCapture();
      case CraftHoldGestureMode.lock:
        setState(() {});
      case CraftHoldGestureMode.send:
        widget.onStopCapture();
    }
  }

  void _onLongPressCancel() {
    if (_holdOverlay == null) return;
    _holdModeNotifier.value = CraftHoldGestureMode.send;
    _removeHoldOverlay();
    widget.onCancelCapture();
  }

  Future<void> _openTextComposer() async {
    if (widget.isBusy) return;
    final submitted = await showCraftTextComposerSheet(
      context: context,
      initialText: widget.controller.text,
      inspirationPrompts: widget.inspirationPrompts,
      maxVoiceDurationSeconds: widget.maxDurationSeconds,
    );
    if (!mounted || submitted == null) return;
    widget.controller.clear();
    widget.onSubmittedPromptText(submitted);
  }

  @override
  Widget build(BuildContext context) {
    final isCaptureActive = widget.isCapturing || widget.isStartingCapture;

    if (!widget.isWide) {
      return CraftNarrowInputRow(
        isBusy: widget.isBusy,
        voiceBlocked: widget.voiceBlocked,
        showCapturingRow: isCaptureActive && _holdOverlay == null,
        isCapturing: widget.isCapturing,
        isPaused: widget.isPaused,
        maxSeconds: widget.maxDurationSeconds,
        asrCreditsPerMinute: widget.asrCreditsPerMinute,
        hasExtendedVoiceLimit: widget.hasExtendedVoiceLimit,
        reviewBeforeCraft: widget.reviewBeforeCraft,
        getElapsedMs: widget.getElapsedMs,
        onToggleReviewBeforeCraft: widget.onToggleReviewBeforeCraft,
        onPauseCapture: widget.onPauseCapture,
        onResumeCapture: widget.onResumeCapture,
        onUpgradeVoiceLimit: widget.onUpgradeVoiceLimit,
        amplitude: widget.amplitude,
        isVoiceLimitReached: widget.isVoiceLimitReached,
        onCancelCapture: widget.onCancelCapture,
        onStopCapture: widget.onStopCapture,
        onLongPressStart: _onLongPressStart,
        onLongPressMoveUpdate: _onLongPressMoveUpdate,
        onLongPressEnd: _onLongPressEnd,
        onLongPressCancel: _onLongPressCancel,
        onOpenTextComposer: () => unawaited(_openTextComposer()),
      );
    }

    return CraftWideInputRow(
      controller: widget.controller,
      isBusy: widget.isBusy,
      voiceBlocked: widget.voiceBlocked,
      isCaptureActive: isCaptureActive,
      isCapturing: widget.isCapturing,
      isPaused: widget.isPaused,
      maxSeconds: widget.maxDurationSeconds,
      asrCreditsPerMinute: widget.asrCreditsPerMinute,
      hasExtendedVoiceLimit: widget.hasExtendedVoiceLimit,
      reviewBeforeCraft: widget.reviewBeforeCraft,
      getElapsedMs: widget.getElapsedMs,
      onToggleReviewBeforeCraft: widget.onToggleReviewBeforeCraft,
      onPauseCapture: widget.onPauseCapture,
      onResumeCapture: widget.onResumeCapture,
      onUpgradeVoiceLimit: widget.onUpgradeVoiceLimit,
      amplitude: widget.amplitude,
      isVoiceLimitReached: widget.isVoiceLimitReached,
      onStartCapture: widget.onStartCapture,
      onStopCapture: widget.onStopCapture,
      onCancelCapture: widget.onCancelCapture,
      onSubmittedText: widget.onSubmittedText,
      onOpenTextComposer: () => unawaited(_openTextComposer()),
    );
  }
}
