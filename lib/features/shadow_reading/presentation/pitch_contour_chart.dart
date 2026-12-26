/// Pitch + amplitude chart for an echo region: the reference as a translucent
/// original-blue band, the take as a you-violet line, both on a semitone axis
/// fitted to the voiced range, over a quiet amplitude envelope.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'pitch_contour_painters.dart';

export 'package:enjoy_player/features/shadow_reading/domain/pitch_contour_runs.dart';

class PitchContourVisibility {
  const PitchContourVisibility({
    this.showWaveform = true,
    this.showReference = true,
    this.showUser = true,
  });

  final bool showWaveform;
  final bool showReference;
  final bool showUser;

  PitchContourVisibility copyWith({
    bool? showWaveform,
    bool? showReference,
    bool? showUser,
  }) {
    return PitchContourVisibility(
      showWaveform: showWaveform ?? this.showWaveform,
      showReference: showReference ?? this.showReference,
      showUser: showUser ?? this.showUser,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PitchContourVisibility &&
          runtimeType == other.runtimeType &&
          showWaveform == other.showWaveform &&
          showReference == other.showReference &&
          showUser == other.showUser;

  @override
  int get hashCode => Object.hash(showWaveform, showReference, showUser);
}

class PitchContourChart extends StatelessWidget {
  const PitchContourChart({
    required this.points,
    required this.referenceColor,
    required this.userColor,
    this.visibility = const PitchContourVisibility(),
    this.progress,
    this.progressListenable,
    this.progressColor,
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

  /// When null, resolved from [ThemeData.colorScheme] in [build].
  final Color? progressColor;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }
    final resolvedProgressColor =
        progressColor ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    return LayoutBuilder(
      builder: (context, c) {
        final h = math.max(120.0, c.maxHeight.isFinite ? c.maxHeight : 180.0);
        final hasCursor = progress != null || progressListenable != null;
        final staticChart = RepaintBoundary(
          child: CustomPaint(
            painter: StaticPitchContourPainter(
              points: points,
              referenceColor: referenceColor,
              userColor: userColor,
              visibility: visibility,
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
