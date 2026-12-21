import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/features/craft/presentation/widgets/craft_hold_to_talk_hud.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_narrow_input_row.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_text_composer_sheet.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_wide_input_row.dart';

class CraftInputDock extends StatefulWidget {
  const CraftInputDock({
    super.key,
    required this.controller,
    required this.isCapturing,
    this.isStartingCapture = false,
    this.isVoiceLimitReached = false,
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
  final bool isVoiceLimitReached;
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
      builder: (ctx) => CraftHoldToTalkHud(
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
    if (widget.voiceBlocked || widget.isCapturing || widget.isStartingCapture) {
      return;
    }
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
      initialText: widget.controller.text,
      inspirationPrompts: widget.inspirationPrompts,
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
