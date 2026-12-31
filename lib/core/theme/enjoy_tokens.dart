/// Design tokens: spacing, radii, motion, elevation, surfaces, shadows,
/// breakpoints (ThemeExtension). Duet design language (ADR-0093) values;
/// Aurora-named fields (ADR-0089) alias the Duet values until the rename pass.
library;

import 'dart:ui' show lerpDouble;

import 'package:enjoy_player/core/theme/colors.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

part 'tokens/accents_accessors.dart';
part 'tokens/accents_values.dart';
part 'tokens/components.dart';
part 'tokens/effects.dart';
part 'tokens/elevation.dart';
part 'tokens/layout.dart';
part 'tokens/motion.dart';
part 'tokens/palette.dart';
part 'tokens/radius.dart';
part 'tokens/spaces.dart';

/// Returns [Duration.zero] when the platform requests reduced motion.
Duration enjoyMotionDuration(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// Design tokens; use [EnjoyThemeTokens.of] from widgets.
@immutable
class EnjoyThemeTokens extends ThemeExtension<EnjoyThemeTokens> {
  /// Tokens for [scheme]'s brightness.
  factory EnjoyThemeTokens.build(ColorScheme scheme) {
    final light = scheme.brightness == Brightness.light;
    return EnjoyThemeTokens._(
      _SpaceTokens.build(),
      _RadiusTokens.build(),
      _MotionTokens.build(),
      _ElevationTokens.build(light: light),
      _LayoutTokens.build(),
      _ComponentTokens.build(),
      _SurfaceColors.build(light: light),
      _AccentColors.build(light: light, scheme: scheme),
      _EffectTokens.build(),
    );
  }

  const EnjoyThemeTokens._(
    this._spaces,
    this._radii,
    this._motion,
    this._elevation,
    this._layout,
    this._components,
    this._palette,
    this._accents,
    this._effects,
  );

  final _SpaceTokens _spaces;
  final _RadiusTokens _radii;
  final _MotionTokens _motion;
  final _ElevationTokens _elevation;
  final _LayoutTokens _layout;
  final _ComponentTokens _components;
  final _SurfaceColors _palette;
  final _AccentColors _accents;
  final _EffectTokens _effects;

  /// Soft-landing curve, cubic-bezier(.2, .8, .2, 1).
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  /// Emphasized ease for selection indicators and sheet travel.
  static const Curve emphasized = Cubic(0.3, 0.0, 0.0, 1.0);

  /// Brand gradient (blue → violet) for Play, primary buttons, Pro, Upgrade.
  LinearGradient get brand => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.brandStart, AppColors.brandEnd],
  );

  /// Logo gradient (blue → violet) for the mark, rings, meters, covers.
  LinearGradient get logo => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [logoStart, logoEnd],
  );

  static EnjoyThemeTokens of(BuildContext context) {
    return Theme.of(context).extension<EnjoyThemeTokens>() ??
        EnjoyThemeTokens.build(Theme.of(context).colorScheme);
  }

  @override
  EnjoyThemeTokens copyWith({
    double? space4,
    double? space8,
    double? space12,
    double? space16,
    double? space20,
    double? space24,
    double? space32,
    double? space40,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? radiusXl,
    double? radiusFull,
    double? breakpointCompact,
    double? breakpointMedium,
    double? breakpointRail,
    double? breakpointMarginDrawer,
    Duration? motionFast,
    Duration? motionStandard,
    Duration? motionMedium,
    Duration? motionMargin,
    Color? echoActive,
    Color? scoreGood,
    Color? scoreWarn,
    Color? scoreBad,
    Color? scoreGoodContainer,
    Color? scoreWarnContainer,
    Color? scoreBadContainer,
    Color? ccBadge,
    double? hubMaxWidth,
    double? pageGutterCompact,
    double? pageGutter,
    double? sidebarWidth,
    double? bottomNavHeight,
    double? modalMaxWidth,
    double? modalMaxWidthLarge,
    double? focusRingWidth,
    double? radiusXs,
    double? radius2xl,
    Color? fill,
    Color? logoStart,
    Color? logoEnd,
    double? controlHeightSm,
    double? controlHeight,
    double? controlHeightLg,
    List<BoxShadow>? shadowLift,
    List<BoxShadow>? shadowFloat,
    Color? ground,
    Color? paper,
    Color? raised,
    Color? sunk,
    Color? line,
    Color? ink,
    Color? ink2,
    Color? ink3,
    Color? original,
    Color? originalInk,
    Color? originalSoft,
    Color? you,
    Color? youInk,
    Color? youSoft,
    Color? youLine,
    Color? originalLine,
    Color? onYou,
    Color? brandInk,
    Color? brandSoft,
    Color? primary,
    Color? onPrimary,
    Color? danger,
    Color? shape,
    Color? tick,
    Color? scrim,
    Color? video,
    Color? vocabNew,
    Color? vocabLearning,
    Color? vocabReviewing,
    Color? vocabMastered,
    double? radiusKeycap,
    double? radiusSegmentThumb,
    double? radiusControl,
    double? radiusTile,
    double? radiusCard,
    double? radiusCardLarge,
    double? radiusDialog,
    double? radiusSheet,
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
    double? playerTopBarHeight,
    double? rulerHitHeight,
    double? marginWidth,
    double? transcriptMaxListen,
    double? transcriptMaxEcho,
    double? videoColumnMin,
    double? videoColumnMax,
    double? videoColumnShare,
    double? pageMaxBrowse,
    double? pageMaxCraft,
    double? pageMaxHub,
    double? pageMaxForm,
    double? gutter,
    List<double>? echoLensOpacity,
    double? strokeLoopBracket,
    double? strokeRulerTrack,
    List<BoxShadow>? shadowBrandButton,
    List<BoxShadow>? shadowRecordButton,
  }) {
    return EnjoyThemeTokens._(
      _spaces.copyWith(
        space4: space4,
        space8: space8,
        space12: space12,
        space16: space16,
        space20: space20,
        space24: space24,
        space32: space32,
        space40: space40,
        pageGutterCompact: pageGutterCompact,
        pageGutter: pageGutter,
        marginWidth: marginWidth,
        gutter: gutter,
      ),
      _radii.copyWith(
        radiusSm: radiusSm,
        radiusMd: radiusMd,
        radiusLg: radiusLg,
        radiusXl: radiusXl,
        radiusFull: radiusFull,
        radiusXs: radiusXs,
        radius2xl: radius2xl,
        radiusKeycap: radiusKeycap,
        radiusSegmentThumb: radiusSegmentThumb,
        radiusControl: radiusControl,
        radiusTile: radiusTile,
        radiusCard: radiusCard,
        radiusCardLarge: radiusCardLarge,
        radiusDialog: radiusDialog,
        radiusSheet: radiusSheet,
      ),
      _motion.copyWith(
        motionFast: motionFast,
        motionStandard: motionStandard,
        motionMedium: motionMedium,
        motionMargin: motionMargin,
      ),
      _elevation.copyWith(
        focusRingWidth: focusRingWidth,
        shadowLift: shadowLift,
        shadowFloat: shadowFloat,
        strokeLoopBracket: strokeLoopBracket,
        strokeRulerTrack: strokeRulerTrack,
        shadowBrandButton: shadowBrandButton,
        shadowRecordButton: shadowRecordButton,
      ),
      _layout.copyWith(
        breakpointCompact: breakpointCompact,
        breakpointMedium: breakpointMedium,
        breakpointRail: breakpointRail,
        breakpointMarginDrawer: breakpointMarginDrawer,
        hubMaxWidth: hubMaxWidth,
        sidebarWidth: sidebarWidth,
        bottomNavHeight: bottomNavHeight,
        modalMaxWidth: modalMaxWidth,
        modalMaxWidthLarge: modalMaxWidthLarge,
        playerTopBarHeight: playerTopBarHeight,
        rulerHitHeight: rulerHitHeight,
        transcriptMaxListen: transcriptMaxListen,
        transcriptMaxEcho: transcriptMaxEcho,
        videoColumnMin: videoColumnMin,
        videoColumnMax: videoColumnMax,
        videoColumnShare: videoColumnShare,
        pageMaxBrowse: pageMaxBrowse,
        pageMaxCraft: pageMaxCraft,
        pageMaxHub: pageMaxHub,
        pageMaxForm: pageMaxForm,
      ),
      _components.copyWith(
        controlHeightSm: controlHeightSm,
        controlHeight: controlHeight,
        controlHeightLg: controlHeightLg,
        iconButtonSize: iconButtonSize,
        iconButtonSizePhone: iconButtonSizePhone,
        segmentHeight: segmentHeight,
        playButtonSize: playButtonSize,
        playButtonSizePhone: playButtonSizePhone,
        recordButtonSize: recordButtonSize,
        recordButtonSizePhone: recordButtonSizePhone,
        originalPillWidth: originalPillWidth,
        originalPillHeight: originalPillHeight,
        originalButtonPhoneSize: originalButtonPhoneSize,
      ),
      _palette.copyWith(
        fill: fill,
        logoStart: logoStart,
        logoEnd: logoEnd,
        ground: ground,
        paper: paper,
        raised: raised,
        sunk: sunk,
        line: line,
        ink: ink,
        ink2: ink2,
        ink3: ink3,
        shape: shape,
        tick: tick,
        scrim: scrim,
        video: video,
      ),
      _accents.copyWith(
        echoActive: echoActive,
        scoreGood: scoreGood,
        scoreWarn: scoreWarn,
        scoreBad: scoreBad,
        scoreGoodContainer: scoreGoodContainer,
        scoreWarnContainer: scoreWarnContainer,
        scoreBadContainer: scoreBadContainer,
        ccBadge: ccBadge,
        original: original,
        originalInk: originalInk,
        originalSoft: originalSoft,
        you: you,
        youInk: youInk,
        youSoft: youSoft,
        youLine: youLine,
        originalLine: originalLine,
        onYou: onYou,
        brandInk: brandInk,
        brandSoft: brandSoft,
        primary: primary,
        onPrimary: onPrimary,
        danger: danger,
        vocabNew: vocabNew,
        vocabLearning: vocabLearning,
        vocabReviewing: vocabReviewing,
        vocabMastered: vocabMastered,
      ),
      _effects.copyWith(echoLensOpacity: echoLensOpacity),
    );
  }

  @override
  ThemeExtension<EnjoyThemeTokens> lerp(
    covariant ThemeExtension<EnjoyThemeTokens>? other,
    double t,
  ) {
    if (other is! EnjoyThemeTokens) return this;
    if (t == 0) return this;
    if (t == 1) return other;

    return EnjoyThemeTokens._(
      _spaces.lerp(other._spaces, t),
      _radii.lerp(other._radii, t),
      _motion.lerp(other._motion, t),
      _elevation.lerp(other._elevation, t),
      _layout.lerp(other._layout, t),
      _components.lerp(other._components, t),
      _palette.lerp(other._palette, t),
      _accents.lerp(other._accents, t),
      _effects.lerp(other._effects, t),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is EnjoyThemeTokens &&
            runtimeType == other.runtimeType &&
            _spaces == other._spaces &&
            _radii == other._radii &&
            _motion == other._motion &&
            _elevation == other._elevation &&
            _layout == other._layout &&
            _components == other._components &&
            _palette == other._palette &&
            _accents == other._accents &&
            _effects == other._effects;
  }

  @override
  int get hashCode => Object.hash(
    _spaces,
    _radii,
    _motion,
    _elevation,
    _layout,
    _components,
    _palette,
    _accents,
    _effects,
  );
}
