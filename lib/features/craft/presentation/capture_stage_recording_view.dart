import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Fixed-capacity ring buffer of normalized amplitude levels that notifies
/// painters without triggering widget-tree rebuilds.
final class CaptureAmplitudeBuffer extends ChangeNotifier {
  CaptureAmplitudeBuffer({int capacity = 40}) : _buffer = Float32List(capacity);

  final Float32List _buffer;
  int _writeIndex = 0;
  int _count = 0;

  int get capacity => _buffer.length;
  int get count => _count;
  int get writeIndex => _writeIndex;
  double operator [](int index) => _buffer[index];

  void push(double level) {
    _buffer[_writeIndex] = level;
    _writeIndex = (_writeIndex + 1) % _buffer.length;
    if (_count < _buffer.length) _count++;
    notifyListeners();
  }

  void reset() {
    _writeIndex = 0;
    _count = 0;
    notifyListeners();
  }
}

class CaptureRecordingView extends StatefulWidget {
  const CaptureRecordingView({
    super.key,
    required this.elapsed,
    required this.amplitude,
    required this.l10n,
    required this.theme,
    required this.onStop,
    required this.onCancel,
  });

  final ValueListenable<Duration> elapsed;
  final CaptureAmplitudeBuffer amplitude;
  final AppLocalizations l10n;
  final ThemeData theme;
  final VoidCallback onStop;
  final VoidCallback onCancel;

  @override
  State<CaptureRecordingView> createState() => _CaptureRecordingViewState();
}

class _CaptureRecordingViewState extends State<CaptureRecordingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    unawaited(_pulse.repeat(reverse: true));
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final theme = widget.theme;
    final scheme = theme.colorScheme;
    final elapsedStyle = enjoyMonoStyle(
      context,
      size: 34,
      weight: FontWeight.w600,
      color: t.youInk,
      letterSpacing: -0.5,
    );

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ValueListenableBuilder<Duration>(
            valueListenable: widget.elapsed,
            builder: (context, elapsed, _) =>
                Text(formatDurationHms(elapsed), style: elapsedStyle),
          ),
          SizedBox(height: t.space24),
          Center(
            child: SizedBox(
              width: _AmplitudeBarsPainter.trackWidthFor(
                widget.amplitude.capacity,
              ),
              height: 56,
              child: CustomPaint(
                painter: _AmplitudeBarsPainter(
                  amplitude: widget.amplitude,
                  color: t.brandInk,
                ),
              ),
            ),
          ),
          SizedBox(height: t.space40),
          SizedBox(
            width: 104,
            height: 104,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) {
                    final v = _pulse.value;
                    return Transform.scale(
                      scale: (96 + v * 8) / 104,
                      child: SizedBox(
                        width: 104,
                        height: 104,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: const CircleBorder(),
                            color: t.you.withValues(alpha: 0.12 + v * 0.08),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                EnjoyPressable(
                  onTap: widget.onStop,
                  borderRadius: BorderRadius.circular(40),
                  pressedScale: 0.95,
                  semanticsLabel: widget.l10n.craftCaptureStop,
                  child: AnimatedContainer(
                    duration: t.motionFast,
                    width: 80,
                    height: 80,
                    decoration: ShapeDecoration(
                      color: t.you,
                      shape: const CircleBorder(),
                      shadows: t.shadowRecordButton,
                    ),
                    child: Icon(EnjoyIcons.stop, size: 40, color: t.onYou),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: t.space12),
          Text(
            widget.l10n.craftCaptureStop,
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: t.space8),
          EnjoyButton.ghost(
            onPressed: widget.onCancel,
            child: Text(widget.l10n.craftCaptureCancel),
          ),
        ],
      ),
    );
  }
}

class _AmplitudeBarsPainter extends CustomPainter {
  _AmplitudeBarsPainter({required this.amplitude, required this.color})
    : super(repaint: amplitude);

  static const double _barWidth = 3.5;
  static const double _spacing = 3.0;

  /// Width of a fixed [barCount]-slot amplitude track.
  static double trackWidthFor(int barCount) =>
      barCount * _barWidth + (barCount - 1) * _spacing;

  final CaptureAmplitudeBuffer amplitude;
  final Color color;
  final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    const minHeight = 6.0;
    final maxHeight = size.height;
    const radius = Radius.circular(2);
    final capacity = amplitude.capacity;
    final count = amplitude.count;
    final writeIndex = amplitude.writeIndex;
    final trackWidth = trackWidthFor(capacity);
    final startX = (size.width - trackWidth) / 2;

    if (count == 0) {
      const placeholderCount = 12;
      final placeholderWidth = trackWidthFor(placeholderCount);
      final placeholderStart = startX + (trackWidth - placeholderWidth) / 2;
      _paint.color = color.withValues(alpha: 0.25);
      for (var i = 0; i < placeholderCount; i++) {
        final h = 10 + (i % 3) * 6.0;
        final x = placeholderStart + i * (_barWidth + _spacing);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, (maxHeight - h) / 2, _barWidth, h),
            radius,
          ),
          _paint,
        );
      }
      return;
    }

    for (var i = 0; i < count; i++) {
      final readIndex = (writeIndex - count + i + capacity) % capacity;
      final level = amplitude[readIndex];
      final h = (level * maxHeight).clamp(minHeight, maxHeight);
      final x = startX + i * (_barWidth + _spacing);
      _paint.color = Color.lerp(color.withValues(alpha: 0.45), color, level)!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (maxHeight - h) / 2, _barWidth, h),
          radius,
        ),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AmplitudeBarsPainter old) {
    return !identical(old.amplitude, amplitude) || old.color != color;
  }
}
