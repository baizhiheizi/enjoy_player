part of '../enjoy_tokens.dart';

final class _ComponentTokens {
  const _ComponentTokens({
    required this.controlHeightSm,
    required this.controlHeight,
    required this.controlHeightLg,
    required this.iconButtonSize,
    required this.iconButtonSizePhone,
    required this.segmentHeight,
    required this.playButtonSize,
    required this.playButtonSizePhone,
    required this.recordButtonSize,
    required this.recordButtonSizePhone,
    required this.originalPillWidth,
    required this.originalPillHeight,
    required this.originalButtonPhoneSize,
  });

  factory _ComponentTokens.build() => const _ComponentTokens(
    controlHeightSm: 32,
    controlHeight: 40,
    controlHeightLg: 50,
    iconButtonSize: 40,
    iconButtonSizePhone: 44,
    segmentHeight: 38,
    playButtonSize: 60,
    playButtonSizePhone: 56,
    recordButtonSize: 62,
    recordButtonSizePhone: 56,
    originalPillWidth: 150,
    originalPillHeight: 52,
    originalButtonPhoneSize: 48,
  );

  /// Compact control height (toolbar buttons, chips).
  final double controlHeightSm;

  /// Default control height (buttons, fields, segmented).
  final double controlHeight;

  /// Prominent control height (primary CTAs, dock play button).
  final double controlHeightLg;
  final double iconButtonSize;
  final double iconButtonSizePhone;
  final double segmentHeight;
  final double playButtonSize;
  final double playButtonSizePhone;
  final double recordButtonSize;
  final double recordButtonSizePhone;
  final double originalPillWidth;
  final double originalPillHeight;
  final double originalButtonPhoneSize;

  _ComponentTokens copyWith({
    double? controlHeightSm,
    double? controlHeight,
    double? controlHeightLg,
    double? iconButtonSize,
    double? iconButtonSizePhone,
    double? segmentHeight,
    double? playButtonSize,
    double? playButtonSizePhone,
    double? recordButtonSize,
    double? recordButtonSizePhone,
    double? originalPillWidth,
    double? originalPillHeight,
    double? originalButtonPhoneSize,
  }) {
    return _ComponentTokens(
      controlHeightSm: controlHeightSm ?? this.controlHeightSm,
      controlHeight: controlHeight ?? this.controlHeight,
      controlHeightLg: controlHeightLg ?? this.controlHeightLg,
      iconButtonSize: iconButtonSize ?? this.iconButtonSize,
      iconButtonSizePhone: iconButtonSizePhone ?? this.iconButtonSizePhone,
      segmentHeight: segmentHeight ?? this.segmentHeight,
      playButtonSize: playButtonSize ?? this.playButtonSize,
      playButtonSizePhone: playButtonSizePhone ?? this.playButtonSizePhone,
      recordButtonSize: recordButtonSize ?? this.recordButtonSize,
      recordButtonSizePhone:
          recordButtonSizePhone ?? this.recordButtonSizePhone,
      originalPillWidth: originalPillWidth ?? this.originalPillWidth,
      originalPillHeight: originalPillHeight ?? this.originalPillHeight,
      originalButtonPhoneSize:
          originalButtonPhoneSize ?? this.originalButtonPhoneSize,
    );
  }

  _ComponentTokens lerp(_ComponentTokens other, double t) {
    return _ComponentTokens(
      controlHeightSm: lerpDouble(controlHeightSm, other.controlHeightSm, t)!,
      controlHeight: lerpDouble(controlHeight, other.controlHeight, t)!,
      controlHeightLg: lerpDouble(controlHeightLg, other.controlHeightLg, t)!,
      iconButtonSize: lerpDouble(iconButtonSize, other.iconButtonSize, t)!,
      iconButtonSizePhone: lerpDouble(
        iconButtonSizePhone,
        other.iconButtonSizePhone,
        t,
      )!,
      segmentHeight: lerpDouble(segmentHeight, other.segmentHeight, t)!,
      playButtonSize: lerpDouble(playButtonSize, other.playButtonSize, t)!,
      playButtonSizePhone: lerpDouble(
        playButtonSizePhone,
        other.playButtonSizePhone,
        t,
      )!,
      recordButtonSize: lerpDouble(
        recordButtonSize,
        other.recordButtonSize,
        t,
      )!,
      recordButtonSizePhone: lerpDouble(
        recordButtonSizePhone,
        other.recordButtonSizePhone,
        t,
      )!,
      originalPillWidth: lerpDouble(
        originalPillWidth,
        other.originalPillWidth,
        t,
      )!,
      originalPillHeight: lerpDouble(
        originalPillHeight,
        other.originalPillHeight,
        t,
      )!,
      originalButtonPhoneSize: lerpDouble(
        originalButtonPhoneSize,
        other.originalButtonPhoneSize,
        t,
      )!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _ComponentTokens &&
            controlHeightSm == other.controlHeightSm &&
            controlHeight == other.controlHeight &&
            controlHeightLg == other.controlHeightLg &&
            iconButtonSize == other.iconButtonSize &&
            iconButtonSizePhone == other.iconButtonSizePhone &&
            segmentHeight == other.segmentHeight &&
            playButtonSize == other.playButtonSize &&
            playButtonSizePhone == other.playButtonSizePhone &&
            recordButtonSize == other.recordButtonSize &&
            recordButtonSizePhone == other.recordButtonSizePhone &&
            originalPillWidth == other.originalPillWidth &&
            originalPillHeight == other.originalPillHeight &&
            originalButtonPhoneSize == other.originalButtonPhoneSize;
  }

  @override
  int get hashCode => Object.hash(
    controlHeightSm,
    controlHeight,
    controlHeightLg,
    iconButtonSize,
    iconButtonSizePhone,
    segmentHeight,
    playButtonSize,
    playButtonSizePhone,
    recordButtonSize,
    recordButtonSizePhone,
    originalPillWidth,
    originalPillHeight,
    originalButtonPhoneSize,
  );
}

extension ComponentTokenAccessors on EnjoyThemeTokens {
  double get controlHeightSm => _components.controlHeightSm;
  double get controlHeight => _components.controlHeight;
  double get controlHeightLg => _components.controlHeightLg;
  double get iconButtonSize => _components.iconButtonSize;
  double get iconButtonSizePhone => _components.iconButtonSizePhone;
  double get segmentHeight => _components.segmentHeight;
  double get playButtonSize => _components.playButtonSize;
  double get playButtonSizePhone => _components.playButtonSizePhone;
  double get recordButtonSize => _components.recordButtonSize;
  double get recordButtonSizePhone => _components.recordButtonSizePhone;
  double get originalPillWidth => _components.originalPillWidth;
  double get originalPillHeight => _components.originalPillHeight;
  double get originalButtonPhoneSize => _components.originalButtonPhoneSize;
}
