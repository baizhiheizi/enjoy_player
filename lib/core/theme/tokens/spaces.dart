part of '../enjoy_tokens.dart';

final class _SpaceTokens {
  const _SpaceTokens({
    required this.space4,
    required this.space8,
    required this.space12,
    required this.space16,
    required this.space20,
    required this.space24,
    required this.space32,
    required this.space40,
    required this.pageGutterCompact,
    required this.pageGutter,
    required this.marginWidth,
    required this.gutter,
  });

  factory _SpaceTokens.build() => const _SpaceTokens(
    space4: 4,
    space8: 8,
    space12: 12,
    space16: 16,
    space20: 20,
    space24: 24,
    space32: 32,
    space40: 40,
    pageGutterCompact: 16,
    pageGutter: 40,
    marginWidth: 360,
    gutter: 40,
  );

  final double space4;
  final double space8;
  final double space12;
  final double space16;
  final double space20;
  final double space24;
  final double space32;
  final double space40;

  /// Horizontal gutter when pane width is below [breakpointCompact].
  final double pageGutterCompact;

  /// Default horizontal gutter for page content (browse + capped columns).
  final double pageGutter;
  final double marginWidth;
  final double gutter;

  _SpaceTokens copyWith({
    double? space4,
    double? space8,
    double? space12,
    double? space16,
    double? space20,
    double? space24,
    double? space32,
    double? space40,
    double? pageGutterCompact,
    double? pageGutter,
    double? marginWidth,
    double? gutter,
  }) {
    return _SpaceTokens(
      space4: space4 ?? this.space4,
      space8: space8 ?? this.space8,
      space12: space12 ?? this.space12,
      space16: space16 ?? this.space16,
      space20: space20 ?? this.space20,
      space24: space24 ?? this.space24,
      space32: space32 ?? this.space32,
      space40: space40 ?? this.space40,
      pageGutterCompact: pageGutterCompact ?? this.pageGutterCompact,
      pageGutter: pageGutter ?? this.pageGutter,
      marginWidth: marginWidth ?? this.marginWidth,
      gutter: gutter ?? this.gutter,
    );
  }

  _SpaceTokens lerp(_SpaceTokens other, double t) {
    return _SpaceTokens(
      space4: lerpDouble(space4, other.space4, t)!,
      space8: lerpDouble(space8, other.space8, t)!,
      space12: lerpDouble(space12, other.space12, t)!,
      space16: lerpDouble(space16, other.space16, t)!,
      space20: lerpDouble(space20, other.space20, t)!,
      space24: lerpDouble(space24, other.space24, t)!,
      space32: lerpDouble(space32, other.space32, t)!,
      space40: lerpDouble(space40, other.space40, t)!,
      pageGutterCompact: lerpDouble(
        pageGutterCompact,
        other.pageGutterCompact,
        t,
      )!,
      pageGutter: lerpDouble(pageGutter, other.pageGutter, t)!,
      marginWidth: lerpDouble(marginWidth, other.marginWidth, t)!,
      gutter: lerpDouble(gutter, other.gutter, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _SpaceTokens &&
            space4 == other.space4 &&
            space8 == other.space8 &&
            space12 == other.space12 &&
            space16 == other.space16 &&
            space20 == other.space20 &&
            space24 == other.space24 &&
            space32 == other.space32 &&
            space40 == other.space40 &&
            pageGutterCompact == other.pageGutterCompact &&
            pageGutter == other.pageGutter &&
            marginWidth == other.marginWidth &&
            gutter == other.gutter;
  }

  @override
  int get hashCode => Object.hash(
    space4,
    space8,
    space12,
    space16,
    space20,
    space24,
    space32,
    space40,
    pageGutterCompact,
    pageGutter,
    marginWidth,
    gutter,
  );
}

extension SpaceTokenAccessors on EnjoyThemeTokens {
  double get space4 => _spaces.space4;
  double get space8 => _spaces.space8;
  double get space12 => _spaces.space12;
  double get space16 => _spaces.space16;
  double get space20 => _spaces.space20;
  double get space24 => _spaces.space24;
  double get space32 => _spaces.space32;
  double get space40 => _spaces.space40;
  double get pageGutterCompact => _spaces.pageGutterCompact;
  double get pageGutter => _spaces.pageGutter;
  double get marginWidth => _spaces.marginWidth;
  double get gutter => _spaces.gutter;
}
