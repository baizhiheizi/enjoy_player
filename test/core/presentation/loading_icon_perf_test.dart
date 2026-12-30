import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const int _kWarmupPasses = 200;
const int _kSamples = 30;
const int _kRounds = 3;
const int _kPaintsPerPass = 502;

int _benchSink = 0;

const Color _kColor = Color(0xFF2196F3);
const double _kStrokeWidth = 2.0;

ui.Canvas _canvasFor(ui.PictureRecorder recorder) {
  return ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 24, 24));
}

class _LegacyArcPainter {
  _LegacyArcPainter(this.progress, this.value);

  final double progress;
  final double? value;

  void paint(ui.Canvas canvas, ui.Size size) {
    final radius = (math.min(size.width, size.height) - _kStrokeWidth) / 2;
    if (radius <= 0) return;
    final center = ui.Offset(size.width / 2, size.height / 2);
    final rect = ui.Rect.fromCircle(center: center, radius: radius);

    final trackPaint = ui.Paint()
      ..color = _kColor.withValues(alpha: 0.14)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = _kStrokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = ui.Paint()
      ..color = _kColor
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = _kStrokeWidth
      ..strokeCap = ui.StrokeCap.round;

    if (value != null) {
      final sweep = 2 * math.pi * value!.clamp(0.0, 1.0);
      canvas.drawArc(rect, -math.pi / 2, sweep, false, arcPaint);
      return;
    }

    final start = -math.pi / 2 + 2 * math.pi * progress;
    canvas.drawArc(rect, start, 2 * math.pi * 0.72, false, arcPaint);
  }
}

class _CachedArcPainter {
  _CachedArcPainter(this.progress, this.value, this.trackPaint, this.arcPaint);

  final double progress;
  final double? value;
  final ui.Paint trackPaint;
  final ui.Paint arcPaint;

  void paint(ui.Canvas canvas, ui.Size size) {
    final radius = (math.min(size.width, size.height) - _kStrokeWidth) / 2;
    if (radius <= 0) return;
    final center = ui.Offset(size.width / 2, size.height / 2);
    final rect = ui.Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(center, radius, trackPaint);

    if (value != null) {
      final sweep = 2 * math.pi * value!.clamp(0.0, 1.0);
      canvas.drawArc(rect, -math.pi / 2, sweep, false, arcPaint);
      return;
    }

    final start = -math.pi / 2 + 2 * math.pi * progress;
    canvas.drawArc(rect, start, 2 * math.pi * 0.72, false, arcPaint);
  }
}

Future<ByteData?> _rasterize(ui.Picture picture, ui.Size size) async {
  final image = await picture.toImage(size.width.round(), size.height.round());
  return image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cached painter rasterizes identically to the legacy painter', () async {
    final trackPaint = ui.Paint()
      ..color = _kColor.withValues(alpha: 0.14)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = _kStrokeWidth;
    final arcPaint = ui.Paint()
      ..color = _kColor
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = _kStrokeWidth
      ..strokeCap = ui.StrokeCap.round;

    const size = ui.Size(18, 18);
    for (final value in <double?>[null, 0.0, 0.25, 0.5, 1.0]) {
      for (final progress in <double>[0, 0.2, 0.5, 0.83, 1]) {
        final legacyRecorder = ui.PictureRecorder();
        _LegacyArcPainter(
          progress,
          value,
        ).paint(_canvasFor(legacyRecorder), size);
        final cachedRecorder = ui.PictureRecorder();
        _CachedArcPainter(
          progress,
          value,
          trackPaint,
          arcPaint,
        ).paint(_canvasFor(cachedRecorder), size);
        final legacyBytes = await _rasterize(
          legacyRecorder.endRecording(),
          size,
        );
        final cachedBytes = await _rasterize(
          cachedRecorder.endRecording(),
          size,
        );
        expect(
          cachedBytes!.buffer.asUint8List(),
          legacyBytes!.buffer.asUint8List(),
          reason: 'value=$value progress=$progress',
        );
      }
    }
  });

  test(
    'arc spinner paint A/B (local only)',
    () {
      final mode = Platform.environment['LOADING_ICON_BENCH_MODE'] ?? 'cached';
      final trackPaint = ui.Paint()
        ..color = _kColor.withValues(alpha: 0.14)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = _kStrokeWidth;
      final arcPaint = ui.Paint()
        ..color = _kColor
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = _kStrokeWidth
        ..strokeCap = ui.StrokeCap.round;

      const size = ui.Size(18, 18);

      final pass = mode == 'legacy'
          ? () {
              final recorder = ui.PictureRecorder();
              final canvas = _canvasFor(recorder);
              var sink = 0;
              for (var i = 0; i < _kPaintsPerPass; i++) {
                final progress = (i % 60) / 60;
                final value = i % 5 == 0 ? (i % 40) / 40 : null;
                _LegacyArcPainter(progress, value).paint(canvas, size);
                sink += ((progress * 1000) + (value ?? 0) * 100).round();
              }
              recorder.endRecording();
              _benchSink = sink;
            }
          : () {
              final recorder = ui.PictureRecorder();
              final canvas = _canvasFor(recorder);
              var sink = 0;
              for (var i = 0; i < _kPaintsPerPass; i++) {
                final progress = (i % 60) / 60;
                final value = i % 5 == 0 ? (i % 40) / 40 : null;
                _CachedArcPainter(
                  progress,
                  value,
                  trackPaint,
                  arcPaint,
                ).paint(canvas, size);
                sink += ((progress * 1000) + (value ?? 0) * 100).round();
              }
              recorder.endRecording();
              _benchSink = sink;
            };

      final medians = <double>[];
      for (var round = 0; round < _kRounds; round++) {
        for (var i = 0; i < _kWarmupPasses; i++) {
          pass();
        }
        final samples = <double>[];
        for (var i = 0; i < _kSamples; i++) {
          final sw = Stopwatch()..start();
          pass();
          sw.stop();
          samples.add(sw.elapsedMicroseconds / 1000);
        }
        samples.sort();
        medians.add(samples[samples.length ~/ 2]);
      }

      // ignore: avoid_print
      print(
        'loading icon paint bench ($mode): '
        '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/pass '
        'sink=$_benchSink',
      );
      expect(medians, isNotEmpty);
    },
    tags: 'perf',
    skip: 'Local-only microbenchmark; run with --run-skipped.',
  );
}
