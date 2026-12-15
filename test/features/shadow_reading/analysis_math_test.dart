import 'dart:math';
import 'dart:typed_data';

import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:enjoy_player/features/shadow_reading/domain/waveform_envelope.dart';
import 'package:flutter_test/flutter_test.dart';

List<EchoRegionSeriesPoint> _legacyMergeUserPitchOntoReference({
  required List<EchoRegionSeriesPoint> referencePoints,
  required List<EchoRegionSeriesPoint> userPoints,
  required double referenceDurationSec,
  required double userDurationSec,
}) {
  if (referencePoints.isEmpty) return [];
  if (userPoints.isEmpty || userDurationSec <= 0) {
    return referencePoints
        .map(
          (p) => EchoRegionSeriesPoint(
            t: p.t,
            ampRef: p.ampRef,
            pitchRefHz: p.pitchRefHz,
            ampUser: 0,
            pitchUserHz: null,
          ),
        )
        .toList();
  }
  final scale = referenceDurationSec / userDurationSec;
  final merged = referencePoints
      .map(
        (p) => EchoRegionSeriesPoint(
          t: p.t,
          ampRef: p.ampRef,
          pitchRefHz: p.pitchRefHz,
          ampUser: 0,
          pitchUserHz: null,
        ),
      )
      .toList();
  const nearestTol = 0.1;
  for (final userPoint in userPoints) {
    final mappedTime = userPoint.t * scale;
    var nearestIdx = -1;
    var nearestDiff = double.infinity;
    for (var i = 0; i < merged.length; i++) {
      final diff = (merged[i].t - mappedTime).abs();
      if (diff < nearestDiff) {
        nearestDiff = diff;
        nearestIdx = i;
      }
    }
    if (nearestIdx >= 0 && nearestDiff < nearestTol) {
      final p = merged[nearestIdx];
      merged[nearestIdx] = EchoRegionSeriesPoint(
        t: p.t,
        ampRef: p.ampRef,
        pitchRefHz: p.pitchRefHz,
        ampUser: userPoint.ampRef,
        pitchUserHz: userPoint.pitchRefHz,
      );
    }
  }
  return merged;
}

void main() {
  group('computePeakEnvelope', () {
    test('normalizes peak envelope', () {
      final samples = Float32List.fromList([0, 1, 0, -1, 0, 0.5]);
      final env = computePeakEnvelope(samples, 6.0, points: 8);
      expect(env.isNotEmpty, true);
      expect(env.every((p) => p.amp >= 0 && p.amp <= 1), true);
    });
  });

  group('mergeUserPitchOntoReference', () {
    test('scales user times onto reference duration', () {
      const ref = [
        EchoRegionSeriesPoint(t: 0, ampRef: 0.5, pitchRefHz: 100),
        EchoRegionSeriesPoint(t: 1, ampRef: 0.5, pitchRefHz: 110),
      ];
      const user = [
        EchoRegionSeriesPoint(t: 0, ampRef: 0.3, pitchRefHz: 90),
        EchoRegionSeriesPoint(t: 1, ampRef: 0.4, pitchRefHz: 95),
      ];
      final merged = mergeUserPitchOntoReference(
        referencePoints: ref,
        userPoints: user,
        referenceDurationSec: 2,
        userDurationSec: 2,
      );
      expect(merged.length, 2);
      expect(merged[0].pitchUserHz, 90);
    });

    test('EchoRegionSeriesPoint has value equality', () {
      const a = EchoRegionSeriesPoint(
        t: 1,
        ampRef: 0.5,
        pitchRefHz: 100,
        ampUser: 0.3,
        pitchUserHz: 90,
      );
      const b = EchoRegionSeriesPoint(
        t: 1,
        ampRef: 0.5,
        pitchRefHz: 100,
        ampUser: 0.3,
        pitchUserHz: 90,
      );
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('matches legacy linear scan across midpoint ties and duplicates', () {
      const ref = [
        EchoRegionSeriesPoint(t: 0.0, ampRef: 0.1, pitchRefHz: 100),
        EchoRegionSeriesPoint(t: 0.1, ampRef: 0.2, pitchRefHz: 110),
        EchoRegionSeriesPoint(t: 0.1, ampRef: 0.3, pitchRefHz: 120),
        EchoRegionSeriesPoint(t: 0.2, ampRef: 0.4, pitchRefHz: 130),
        EchoRegionSeriesPoint(t: 0.35, ampRef: 0.5, pitchRefHz: 140),
      ];
      const user = [
        EchoRegionSeriesPoint(t: 0.05, ampRef: 0.6, pitchUserHz: 91),
        EchoRegionSeriesPoint(t: 0.1, ampRef: 0.7, pitchUserHz: 92),
        EchoRegionSeriesPoint(t: 0.15, ampRef: 0.8, pitchUserHz: 93),
        EchoRegionSeriesPoint(t: 0.155, ampRef: 0.9, pitchUserHz: 94),
      ];
      expect(
        mergeUserPitchOntoReference(
          referencePoints: ref,
          userPoints: user,
          referenceDurationSec: 1,
          userDurationSec: 1,
        ),
        _legacyMergeUserPitchOntoReference(
          referencePoints: ref,
          userPoints: user,
          referenceDurationSec: 1,
          userDurationSec: 1,
        ),
      );
    });

    test(
      'matches legacy scan on random monotonic and non-monotonic inputs',
      () {
        final rng = Random(42);
        for (var round = 0; round < 30; round++) {
          final ref = <EchoRegionSeriesPoint>[];
          var t = 0.0;
          for (var i = 0; i < 60; i++) {
            t += rng.nextInt(4) * 0.02;
            ref.add(
              EchoRegionSeriesPoint(
                t: t,
                ampRef: rng.nextDouble(),
                pitchRefHz: 100 + rng.nextDouble() * 100,
              ),
            );
          }
          final user = <EchoRegionSeriesPoint>[];
          var ut = 0.0;
          for (var i = 0; i < 55; i++) {
            ut += rng.nextInt(4) * 0.02;
            user.add(
              EchoRegionSeriesPoint(
                t: ut,
                ampRef: rng.nextDouble(),
                pitchUserHz: 90 + rng.nextDouble() * 100,
              ),
            );
          }
          final refDur = t + 0.1;
          final userDur = ut + 0.1;
          expect(
            mergeUserPitchOntoReference(
              referencePoints: ref,
              userPoints: user,
              referenceDurationSec: refDur,
              userDurationSec: userDur,
            ),
            _legacyMergeUserPitchOntoReference(
              referencePoints: ref,
              userPoints: user,
              referenceDurationSec: refDur,
              userDurationSec: userDur,
            ),
            reason: 'monotonic round $round',
          );

          final nonMonoUser = user.reversed.toList();
          expect(
            mergeUserPitchOntoReference(
              referencePoints: ref,
              userPoints: nonMonoUser,
              referenceDurationSec: refDur,
              userDurationSec: userDur,
            ),
            _legacyMergeUserPitchOntoReference(
              referencePoints: ref,
              userPoints: nonMonoUser,
              referenceDurationSec: refDur,
              userDurationSec: userDur,
            ),
            reason: 'non-monotonic round $round',
          );
        }
      },
    );

    test(
      'mergeUserPitchOntoReference stays under loose ceiling (local only)',
      () {
        final ref = [
          for (var i = 0; i < 520; i++)
            EchoRegionSeriesPoint(t: i * 0.01, ampRef: 0.5, pitchRefHz: 120),
        ];
        final user = [
          for (var i = 0; i < 520; i++)
            EchoRegionSeriesPoint(t: i * 0.01, ampRef: 0.4, pitchUserHz: 110),
        ];
        mergeUserPitchOntoReference(
          referencePoints: ref,
          userPoints: user,
          referenceDurationSec: 5.2,
          userDurationSec: 5.2,
        );

        final sw = Stopwatch()..start();
        var sink = 0;
        const runs = 50;
        for (var i = 0; i < runs; i++) {
          sink += mergeUserPitchOntoReference(
            referencePoints: ref,
            userPoints: user,
            referenceDurationSec: 5.2,
            userDurationSec: 5.2,
          ).length;
        }
        sw.stop();
        final msPerPass = sw.elapsedMicroseconds / runs / 1000;
        // ignore: avoid_print
        print(
          'mergeUserPitchOntoReference: ${msPerPass.toStringAsFixed(3)} ms/pass (sink=$sink)',
        );
        expect(msPerPass, lessThan(20));
      },
      skip: 'Local-only microbenchmark; run with --run-skipped.',
    );
  });

  group('EchoMergedSeriesMemo', () {
    final ref = const EchoRegionAnalysisResult(
      points: [
        EchoRegionSeriesPoint(t: 0, ampRef: 0.5, pitchRefHz: 100),
        EchoRegionSeriesPoint(t: 1, ampRef: 0.5, pitchRefHz: 110),
      ],
      durationSeconds: 2,
      sampleRate: 44100,
    );
    final user = const EchoRegionAnalysisResult(
      points: [EchoRegionSeriesPoint(t: 0, ampRef: 0.3, pitchRefHz: 90)],
      durationSeconds: 1.5,
      sampleRate: 44100,
    );

    test('returns the same list instance across ticks (built once)', () {
      final memo = EchoMergedSeriesMemo();
      final first = memo.resolve(
        reference: ref,
        user: user,
        referenceDurationSec: 2,
        userDurationSec: 1.5,
      );
      final second = memo.resolve(
        reference: ref,
        user: user,
        referenceDurationSec: 2,
        userDurationSec: 1.5,
      );
      expect(identical(first, second), isTrue);
    });

    test('recomputes when the reference or user result changes', () {
      final memo = EchoMergedSeriesMemo();
      final a = memo.resolve(
        reference: ref,
        user: null,
        referenceDurationSec: 2,
        userDurationSec: 0,
      );
      final b = memo.resolve(
        reference: ref,
        user: user,
        referenceDurationSec: 2,
        userDurationSec: 1.5,
      );
      expect(identical(a, b), isFalse);
    });

    test('invalidate forces a rebuild on the next resolve', () {
      final memo = EchoMergedSeriesMemo();
      final first = memo.resolve(
        reference: ref,
        user: user,
        referenceDurationSec: 2,
        userDurationSec: 1.5,
      );
      memo.invalidate();
      final second = memo.resolve(
        reference: ref,
        user: user,
        referenceDurationSec: 2,
        userDurationSec: 1.5,
      );
      expect(identical(first, second), isFalse);
    });
  });
}
