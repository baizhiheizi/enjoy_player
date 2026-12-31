/// Live capturing row shown in the Craft input dock while recording.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:material_ui/material_ui.dart';

class CraftCapturingRow extends StatefulWidget {
  const CraftCapturingRow({
    required this.amplitude,
    this.maxSeconds = craftCaptureLimitSeconds,
    this.asrCreditsPerMinute = 640,
    this.hasExtendedVoiceLimit = false,
    this.isCapturing = true,
    this.isPaused = false,
    this.isLimitReached = false,
    this.getElapsedMs,
    this.onPause,
    this.onResume,
    this.onUpgradeVoiceLimit,
    required this.onCancel,
    required this.onStop,
    super.key,
  });

  final ValueListenable<double> amplitude;
  final int maxSeconds;
  final int asrCreditsPerMinute;
  final bool hasExtendedVoiceLimit;
  final bool isCapturing;
  final bool isPaused;
  final bool isLimitReached;
  final int Function()? getElapsedMs;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback? onUpgradeVoiceLimit;
  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  State<CraftCapturingRow> createState() => _CraftCapturingRowState();
}

class _CraftCapturingRowState extends State<CraftCapturingRow> {
  final ValueNotifier<int> _elapsedSeconds = ValueNotifier<int>(0);
  Timer? _timer;
  int _accumulatedMs = 0;
  DateTime? _segmentStart;

  int get _maxSeconds => widget.maxSeconds < 1 ? 1 : widget.maxSeconds;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(CraftCapturingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPaused != widget.isPaused ||
        oldWidget.isLimitReached != widget.isLimitReached ||
        oldWidget.maxSeconds != widget.maxSeconds ||
        oldWidget.getElapsedMs != widget.getElapsedMs) {
      if (!oldWidget.isPaused && widget.isPaused && _segmentStart != null) {
        _accumulatedMs += DateTime.now()
            .difference(_segmentStart!)
            .inMilliseconds;
        _segmentStart = null;
      }
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _elapsedSeconds.dispose();
    super.dispose();
  }

  void _syncTicker() {
    _timer?.cancel();
    _timer = null;
    if (widget.isLimitReached) {
      _elapsedSeconds.value = _maxSeconds;
      return;
    }
    _readNow();
    if (widget.isPaused) return;
    if (widget.getElapsedMs == null && _segmentStart == null) {
      _segmentStart = DateTime.now();
    }
    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _readNow(),
    );
  }

  void _readNow() {
    if (!mounted) return;
    if (widget.isLimitReached) {
      _elapsedSeconds.value = _maxSeconds;
      return;
    }
    final int ms;
    final getter = widget.getElapsedMs;
    if (getter != null) {
      ms = getter();
    } else {
      final active = _segmentStart == null
          ? 0
          : DateTime.now().difference(_segmentStart!).inMilliseconds;
      ms = _accumulatedMs + (active < 0 ? 0 : active);
    }
    final secs = (ms ~/ 1000).clamp(0, _maxSeconds);
    if (_elapsedSeconds.value != secs) {
      _elapsedSeconds.value = secs;
    }
  }

  Widget _buildMeterBar(EnjoyThemeTokens t) {
    return ValueListenableBuilder<double>(
      valueListenable: widget.amplitude,
      builder: (context, amplitudeDb, _) {
        final level = widget.isPaused
            ? 0.15
            : craftCaptureLevelFromDb(amplitudeDb);
        return ClipRRect(
          borderRadius: BorderRadius.circular(t.radiusFull),
          child: Container(
            height: 6,
            color: t.sunk,
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              key: const ValueKey('craft-capture-meter-fill'),
              widthFactor: level,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.isPaused ? t.line : t.you,
                  borderRadius: BorderRadius.circular(t.radiusFull),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isCompact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final showPauseControl = widget.onPause != null || widget.onResume != null;
    final pauseEnabled = widget.isCapturing && !widget.isLimitReached;

    return ValueListenableBuilder<int>(
      valueListenable: _elapsedSeconds,
      builder: (context, rawSecs, _) {
        final secs = widget.isLimitReached ? _maxSeconds : rawSecs;
        final nearLimit = isCraftNearLimit(secs, _maxSeconds);
        final estimatedCredits = estimateCraftLiveAsrCredits(
          secs,
          widget.asrCreditsPerMinute,
        );
        final showExtendHint = shouldShowCraftExtendHint(
          hasExtendedVoiceLimit: widget.hasExtendedVoiceLimit,
          maxSeconds: _maxSeconds,
          elapsedSeconds: secs,
        );

        final meterAndClock = Row(
          children: [
            Icon(
              EnjoyIcons.waveformFill,
              size: 18,
              color: widget.isPaused ? t.ink3 : t.youInk,
            ),
            SizedBox(width: t.space8),
            Expanded(child: _buildMeterBar(t)),
            if (estimatedCredits > 0) ...[
              SizedBox(width: t.space8),
              Container(
                key: const ValueKey('craft-live-asr-cost'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: ShapeDecoration(
                  color: t.sunk,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  l10n.craftLiveAsrCreditsEstimate(estimatedCredits.toString()),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: t.ink2,
                  ),
                ),
              ),
            ],
            SizedBox(width: t.space8),
            Text(
              '${formatCraftClock(secs)} / ${formatCraftClock(_maxSeconds)}',
              style: enjoyMonoStyle(
                context,
                size: 12,
                weight: FontWeight.w600,
                color: nearLimit
                    ? t.brandInk
                    : (widget.isPaused ? t.ink3 : t.youInk),
              ),
            ),
          ],
        );

        final cancelBtn = EnjoyIconButton(
          icon: EnjoyIcons.close,
          tooltip: l10n.craftCaptureCancel,
          variant: EnjoyButtonVariant.ghost,
          size: isCompact ? 44 : 36,
          onPressed: widget.onCancel,
        );

        final pauseBtn = EnjoyIconButton(
          key: const ValueKey('craft-capture-pause-toggle'),
          icon: widget.isPaused ? EnjoyIcons.play : EnjoyIcons.pause,
          tooltip: widget.isPaused
              ? l10n.craftCaptureResume
              : l10n.craftCapturePause,
          variant: EnjoyButtonVariant.secondary,
          size: isCompact ? 40 : 32,
          onPressed: pauseEnabled
              ? (widget.isPaused ? widget.onResume : widget.onPause)
              : null,
        );

        final stopBtn = EnjoyButton.brand(
          size: EnjoyButtonSize.small,
          icon: widget.isLimitReached ? EnjoyIcons.check : EnjoyIcons.stop,
          onPressed: widget.onStop,
          child: Text(
            widget.isLimitReached ? l10n.vocabularyDone : l10n.craftCaptureStop,
          ),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isCompact) ...[
              meterAndClock,
              SizedBox(height: t.space8),
              Row(
                children: [
                  cancelBtn,
                  const Spacer(),
                  if (showPauseControl) ...[
                    pauseBtn,
                    SizedBox(width: t.space8),
                  ],
                  stopBtn,
                ],
              ),
            ] else
              Row(
                children: [
                  cancelBtn,
                  SizedBox(width: t.space8),
                  Expanded(child: meterAndClock),
                  if (showPauseControl) ...[
                    SizedBox(width: t.space8),
                    pauseBtn,
                  ],
                  SizedBox(width: t.space8),
                  stopBtn,
                ],
              ),
            if (showExtendHint)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  top: t.space4,
                  end: t.space4,
                ),
                child: Row(
                  key: const ValueKey('craft-extend-voice-hint'),
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.craftVoiceExtendLimitHint,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: t.ink3),
                      ),
                    ),
                    if (widget.onUpgradeVoiceLimit != null) ...[
                      SizedBox(width: t.space8),
                      EnjoyPressable(
                        onTap: widget.onUpgradeVoiceLimit,
                        borderRadius: BorderRadius.circular(t.radiusXs),
                        child: Text(
                          l10n.subscriptionUpgradeShort,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: t.brandInk,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
