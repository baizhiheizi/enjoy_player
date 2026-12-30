part of '../enjoy_tokens.dart';

List<double> _lerpDoubles(List<double> a, List<double> b, double t) =>
    List.generate(a.length, (i) => lerpDouble(a[i], b[i], t)!);

final class _EffectTokens {
  const _EffectTokens({required this.echoLensOpacity});

  factory _EffectTokens.build() =>
      const _EffectTokens(echoLensOpacity: [1, 0.65, 0.35, 0.2]);

  /// Listen ↔ Echo neighbour fade steps, by distance from the loop.
  final List<double> echoLensOpacity;

  _EffectTokens copyWith({List<double>? echoLensOpacity}) {
    return _EffectTokens(
      echoLensOpacity: echoLensOpacity ?? this.echoLensOpacity,
    );
  }

  _EffectTokens lerp(_EffectTokens other, double t) {
    return _EffectTokens(
      echoLensOpacity: _lerpDoubles(echoLensOpacity, other.echoLensOpacity, t),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _EffectTokens &&
            listEquals(echoLensOpacity, other.echoLensOpacity);
  }

  @override
  int get hashCode => Object.hashAll(echoLensOpacity);
}

extension EffectTokenAccessors on EnjoyThemeTokens {
  List<double> get echoLensOpacity => _effects.echoLensOpacity;
}
