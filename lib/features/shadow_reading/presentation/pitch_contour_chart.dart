/// Pitch + amplitude chart for an echo region: the reference as a translucent
/// original-blue band, the take as a you-violet line, both on a semitone axis
/// fitted to the voiced range, over a quiet amplitude envelope.
library;

import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_painters.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/features/shadow_reading/domain/pitch_contour_runs.dart';

export 'pitch_contour_painters.dart' show PitchContourVisibility;

class PitchContourChart extends StatelessWidget {
  const PitchContourChart({
    required this.points,
    required this.referenceColor,
    required this.userColor,
    this.visibility = const PitchContourVisibility(),
    this.progress,
    this.progressListenable,
    this.progressColor,
    this.guideLineColor,
    this.height,
    super.key,
  });

  final List<EchoRegionSeriesPoint> points;
  final Color referenceColor;
  final Color userColor;
  final PitchContourVisibility visibility;

  /// Optional playback progress within segment `0..1`.
  final double? progress;

  /// Reactive playback progress `0..1` that repaints only the cursor overlay.
  final ValueListenable<double?>? progressListenable;

  /// When null, resolved from [EnjoyThemeTokens.ink2] in [build].
  final Color? progressColor;

  /// Color of the three subtle horizontal guide lines (defaults to `t.line`).
  final Color? guideLineColor;

  /// Explicit chart canvas height; falls back to bounded constraints or a
  /// compact surface default (72px phone, 88px desktop).
  final double? height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }
    final t = EnjoyThemeTokens.of(context);
    final resolvedProgressColor =
        progressColor ?? t.ink2.withValues(alpha: 0.55);
    final resolvedGuideColor = guideLineColor ?? t.line;
    final defaultHeight = isMobilePlatform ? 72.0 : 88.0;

    return LayoutBuilder(
      builder: (context, c) {
        final h =
            height ?? (c.maxHeight.isFinite ? c.maxHeight : defaultHeight);
        final hasCursor = progress != null || progressListenable != null;
        final staticChart = RepaintBoundary(
          child: CustomPaint(
            painter: StaticPitchContourPainter(
              points: points,
              referenceColor: referenceColor,
              userColor: userColor,
              visibility: visibility,
              guideLineColor: resolvedGuideColor,
            ),
          ),
        );
        return SizedBox(
          height: h,
          width: double.infinity,
          child: hasCursor
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    staticChart,
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: PitchProgressPainter(
                          progress: progress,
                          progressListenable: progressListenable,
                          progressColor: resolvedProgressColor,
                        ),
                      ),
                    ),
                  ],
                )
              : staticChart,
        );
      },
    );
  }
}

/// Framed Duet card hosting [PitchContourChart] with muted mono time endpoints,
/// or a calm empty card when no voiced pitch frames exist.
class PitchContourChartCard extends StatelessWidget {
  const PitchContourChartCard({
    required this.points,
    required this.referenceColor,
    required this.userColor,
    required this.visibility,
    required this.chartHeight,
    required this.durationSec,
    required this.emptyLabel,
    this.progress,
    this.progressListenable,
    this.hasReference = true,
    super.key,
  });

  final List<EchoRegionSeriesPoint> points;
  final Color referenceColor;
  final Color userColor;
  final PitchContourVisibility visibility;
  final double chartHeight;
  final double durationSec;
  final String emptyLabel;
  final double? progress;
  final ValueListenable<double?>? progressListenable;
  final bool hasReference;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final hasVoicedPitch = points.any(
      (p) => p.pitchRefHz != null || p.pitchUserHz != null,
    );

    if (hasReference && !hasVoicedPitch) {
      return DecoratedBox(
        key: const ValueKey('pitch-contour-empty'),
        decoration: ShapeDecoration(
          color: t.paper,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusTile),
            side: BorderSide(color: t.line),
          ),
        ),
        child: SizedBox(
          height: chartHeight + 20,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EnjoyIcons.waveform, size: 16, color: t.ink3),
                const SizedBox(width: 8),
                Text(
                  emptyLabel,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: t.ink3),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (points.isEmpty) return const SizedBox.shrink();

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PitchContourChart(
              points: points,
              referenceColor: referenceColor,
              userColor: userColor,
              visibility: visibility,
              progress: progress,
              progressListenable: progressListenable,
              height: chartHeight,
            ),
            if (durationSec > 0)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '0.0s',
                        style: enjoyMonoStyle(
                          context,
                          size: 10.5,
                          color: t.ink3,
                        ),
                      ),
                      Text(
                        '${durationSec.toStringAsFixed(1)}s',
                        style: enjoyMonoStyle(
                          context,
                          size: 10.5,
                          color: t.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
