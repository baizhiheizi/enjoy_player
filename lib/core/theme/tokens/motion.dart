part of '../enjoy_tokens.dart';

double _lerpMs(Duration a, Duration b, double t) => lerpDouble(
  a.inMilliseconds.toDouble(),
  b.inMilliseconds.toDouble(),
  t,
)!.roundToDouble();

final class _MotionTokens {
  const _MotionTokens({
    required this.motionFast,
    required this.motionStandard,
    required this.motionMedium,
    required this.motionMargin,
  });

  factory _MotionTokens.build() => const _MotionTokens(
    motionFast: Duration(milliseconds: 160),
    motionStandard: Duration(milliseconds: 280),
    motionMedium: Duration(milliseconds: 220),
    motionMargin: Duration(milliseconds: 220),
  );

  /// Micro-interactions: 160ms.
  final Duration motionFast;

  /// Standard transitions: 280ms.
  final Duration motionStandard;

  /// Transport / layout morphs: 220ms (between [motionFast] and [motionStandard]).
  final Duration motionMedium;

  /// Side margin open/close slide: 220ms.
  final Duration motionMargin;

  _MotionTokens copyWith({
    Duration? motionFast,
    Duration? motionStandard,
    Duration? motionMedium,
    Duration? motionMargin,
  }) {
    return _MotionTokens(
      motionFast: motionFast ?? this.motionFast,
      motionStandard: motionStandard ?? this.motionStandard,
      motionMedium: motionMedium ?? this.motionMedium,
      motionMargin: motionMargin ?? this.motionMargin,
    );
  }

  _MotionTokens lerp(_MotionTokens other, double t) {
    return _MotionTokens(
      motionFast: Duration(
        milliseconds: _lerpMs(motionFast, other.motionFast, t).round(),
      ),
      motionStandard: Duration(
        milliseconds: _lerpMs(motionStandard, other.motionStandard, t).round(),
      ),
      motionMedium: Duration(
        milliseconds: _lerpMs(motionMedium, other.motionMedium, t).round(),
      ),
      motionMargin: Duration(
        milliseconds: _lerpMs(motionMargin, other.motionMargin, t).round(),
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _MotionTokens &&
            motionFast == other.motionFast &&
            motionStandard == other.motionStandard &&
            motionMedium == other.motionMedium &&
            motionMargin == other.motionMargin;
  }

  @override
  int get hashCode =>
      Object.hash(motionFast, motionStandard, motionMedium, motionMargin);
}

extension MotionTokenAccessors on EnjoyThemeTokens {
  Duration get motionFast => _motion.motionFast;
  Duration get motionStandard => _motion.motionStandard;
  Duration get motionMedium => _motion.motionMedium;
  Duration get motionMargin => _motion.motionMargin;
}
