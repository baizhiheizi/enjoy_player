/// Elapsed shadow-recording readout for the echo loop: the fill bar and the
/// tenths-precision caption row beside (or below on narrow widths) it.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/shadow_recording_caption.dart';
import 'package:material_ui/material_ui.dart';

class EchoLoopRecordingProgress extends StatefulWidget {
  const EchoLoopRecordingProgress({required this.targetSec, super.key});

  final double targetSec;

  @override
  State<EchoLoopRecordingProgress> createState() =>
      _EchoLoopRecordingProgressState();
}

class _EchoLoopRecordingProgressState extends State<EchoLoopRecordingProgress>
    with
        TickerProviderStateMixin,
        RecordingElapsedTicker<EchoLoopRecordingProgress> {
  static const double _kSideBySideMinWidth = 460;

  @override
  Widget build(BuildContext context) {
    final tok = EnjoyThemeTokens.of(context);
    final bar = SizedBox(
      height: 4,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _LoopBarPainter(
            elapsed: elapsedController,
            targetSec: widget.targetSec,
            track: tok.youSoft,
            fill: tok.you,
          ),
        ),
      ),
    );
    final caption = ShadowRecordingElapsedCaption(
      elapsedTenths: elapsedTenths,
      targetSec: widget.targetSec,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _kSideBySideMinWidth) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [bar, const SizedBox(height: 8), caption],
          );
        }
        return Row(
          children: [
            Flexible(
              fit: FlexFit.tight,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: bar,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(child: caption),
          ],
        );
      },
    );
  }
}

class _LoopBarPainter extends CustomPainter {
  _LoopBarPainter({
    required this.elapsed,
    required this.targetSec,
    required this.track,
    required this.fill,
  }) : _trackPaint = Paint()..color = track,
       _fillPaint = Paint()..color = fill,
       super(repaint: elapsed);

  final Animation<double> elapsed;
  final double targetSec;
  final Color track;
  final Color fill;
  final Paint _trackPaint;
  final Paint _fillPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), _trackPaint);

    final fraction = targetSec > 0
        ? (elapsed.value / targetSec).clamp(0.0, 1.0)
        : 1.0;
    if (fraction <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width * fraction, size.height),
        radius,
      ),
      _fillPaint,
    );
  }

  @override
  bool shouldRepaint(_LoopBarPainter oldDelegate) =>
      oldDelegate.targetSec != targetSec ||
      oldDelegate.track != track ||
      oldDelegate.fill != fill;
}
