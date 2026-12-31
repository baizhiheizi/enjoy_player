part of '../enjoy_tokens.dart';

List<BoxShadow> _shadowLift(bool light) => light
    ? const [
        BoxShadow(
          color: Color.fromRGBO(18, 20, 26, 0.04),
          blurRadius: 1,
          offset: Offset(0, 1),
        ),
        BoxShadow(
          color: Color.fromRGBO(18, 20, 26, 0.055),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ]
    : const [
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.36),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.22),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ];

List<BoxShadow> _shadowFloat(bool light) => light
    ? const [
        BoxShadow(
          color: Color.fromRGBO(18, 20, 26, 0.04),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
        BoxShadow(
          color: Color.fromRGBO(18, 20, 26, 0.07),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: Color.fromRGBO(18, 20, 26, 0.11),
          blurRadius: 36,
          offset: Offset(0, 16),
        ),
      ]
    : const [
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.35),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.45),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
        BoxShadow(
          color: Color.fromRGBO(0, 0, 0, 0.55),
          blurRadius: 44,
          offset: Offset(0, 20),
        ),
      ];

List<BoxShadow> _shadowBrandButton(bool light) => light
    ? const [
        BoxShadow(
          color: Color.fromRGBO(79, 70, 229, 0.18),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: Color.fromRGBO(79, 70, 229, 0.24),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ]
    : const [
        BoxShadow(
          color: Color.fromRGBO(109, 93, 252, 0.24),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
      ];

List<BoxShadow> _shadowRecordButton(bool light) => light
    ? const [
        BoxShadow(
          color: Color.fromRGBO(124, 58, 237, 0.22),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: Color.fromRGBO(124, 58, 237, 0.28),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ]
    : const [
        BoxShadow(
          color: Color.fromRGBO(143, 85, 240, 0.28),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
      ];

final class _ElevationTokens {
  const _ElevationTokens({
    required this.focusRingWidth,
    required this.shadowLift,
    required this.shadowFloat,
    required this.strokeLoopBracket,
    required this.strokeRulerTrack,
    required this.shadowBrandButton,
    required this.shadowRecordButton,
  });

  factory _ElevationTokens.build({required bool light}) => _ElevationTokens(
    focusRingWidth: 2,
    shadowLift: _shadowLift(light),
    shadowFloat: _shadowFloat(light),
    strokeLoopBracket: 2,
    strokeRulerTrack: 3,
    shadowBrandButton: _shadowBrandButton(light),
    shadowRecordButton: _shadowRecordButton(light),
  );

  /// Keyboard focus ring stroke width for custom controls.
  final double focusRingWidth;

  /// Resting card shadow.
  final List<BoxShadow> shadowLift;

  /// Floating chrome shadow (tab bar, dock, popovers).
  final List<BoxShadow> shadowFloat;
  final double strokeLoopBracket;
  final double strokeRulerTrack;

  /// Brand-gradient button shadow.
  final List<BoxShadow> shadowBrandButton;

  /// Record button shadow.
  final List<BoxShadow> shadowRecordButton;

  _ElevationTokens copyWith({
    double? focusRingWidth,
    List<BoxShadow>? shadowLift,
    List<BoxShadow>? shadowFloat,
    double? strokeLoopBracket,
    double? strokeRulerTrack,
    List<BoxShadow>? shadowBrandButton,
    List<BoxShadow>? shadowRecordButton,
  }) {
    return _ElevationTokens(
      focusRingWidth: focusRingWidth ?? this.focusRingWidth,
      shadowLift: shadowLift ?? this.shadowLift,
      shadowFloat: shadowFloat ?? this.shadowFloat,
      strokeLoopBracket: strokeLoopBracket ?? this.strokeLoopBracket,
      strokeRulerTrack: strokeRulerTrack ?? this.strokeRulerTrack,
      shadowBrandButton: shadowBrandButton ?? this.shadowBrandButton,
      shadowRecordButton: shadowRecordButton ?? this.shadowRecordButton,
    );
  }

  _ElevationTokens lerp(_ElevationTokens other, double t) {
    return _ElevationTokens(
      focusRingWidth: lerpDouble(focusRingWidth, other.focusRingWidth, t)!,
      shadowLift: BoxShadow.lerpList(shadowLift, other.shadowLift, t)!,
      shadowFloat: BoxShadow.lerpList(shadowFloat, other.shadowFloat, t)!,
      strokeLoopBracket: lerpDouble(
        strokeLoopBracket,
        other.strokeLoopBracket,
        t,
      )!,
      strokeRulerTrack: lerpDouble(
        strokeRulerTrack,
        other.strokeRulerTrack,
        t,
      )!,
      shadowBrandButton: BoxShadow.lerpList(
        shadowBrandButton,
        other.shadowBrandButton,
        t,
      )!,
      shadowRecordButton: BoxShadow.lerpList(
        shadowRecordButton,
        other.shadowRecordButton,
        t,
      )!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _ElevationTokens &&
            focusRingWidth == other.focusRingWidth &&
            listEquals(shadowLift, other.shadowLift) &&
            listEquals(shadowFloat, other.shadowFloat) &&
            strokeLoopBracket == other.strokeLoopBracket &&
            strokeRulerTrack == other.strokeRulerTrack &&
            listEquals(shadowBrandButton, other.shadowBrandButton) &&
            listEquals(shadowRecordButton, other.shadowRecordButton);
  }

  @override
  int get hashCode => Object.hash(
    focusRingWidth,
    Object.hashAll(shadowLift),
    Object.hashAll(shadowFloat),
    strokeLoopBracket,
    strokeRulerTrack,
    Object.hashAll(shadowBrandButton),
    Object.hashAll(shadowRecordButton),
  );
}

extension ElevationTokenAccessors on EnjoyThemeTokens {
  double get focusRingWidth => _elevation.focusRingWidth;
  List<BoxShadow> get shadowLift => _elevation.shadowLift;
  List<BoxShadow> get shadowFloat => _elevation.shadowFloat;
  double get strokeLoopBracket => _elevation.strokeLoopBracket;
  double get strokeRulerTrack => _elevation.strokeRulerTrack;
  List<BoxShadow> get shadowBrandButton => _elevation.shadowBrandButton;
  List<BoxShadow> get shadowRecordButton => _elevation.shadowRecordButton;
}
