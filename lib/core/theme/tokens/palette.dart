part of '../enjoy_tokens.dart';

final class _SurfaceColors {
  const _SurfaceColors({
    required this.fill,
    required this.logoStart,
    required this.logoEnd,
    required this.ground,
    required this.paper,
    required this.raised,
    required this.sunk,
    required this.line,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.shape,
    required this.tick,
    required this.scrim,
    required this.video,
  });

  factory _SurfaceColors.build({required bool light}) => _SurfaceColors(
    fill: light ? AppColors.sunkLight : AppColors.sunkDark,
    logoStart: AppColors.logoStart,
    logoEnd: AppColors.logoEnd,
    ground: light ? AppColors.groundLight : AppColors.groundDark,
    paper: light ? AppColors.paperLight : AppColors.paperDark,
    raised: light ? AppColors.raisedLight : AppColors.raisedDark,
    sunk: light ? AppColors.sunkLight : AppColors.sunkDark,
    line: light ? AppColors.lineLight : AppColors.lineDark,
    ink: light ? AppColors.inkLight : AppColors.inkDark,
    ink2: light ? AppColors.ink2Light : AppColors.ink2Dark,
    ink3: light ? AppColors.ink3Light : AppColors.ink3Dark,
    shape: light ? AppColors.shapeLight : AppColors.shapeDark,
    tick: light ? AppColors.tickLight : AppColors.tickDark,
    scrim: light ? AppColors.scrimLight : AppColors.scrimDark,
    video: light ? AppColors.videoLight : AppColors.videoDark,
  );

  /// Subtle control fill (search fields, segmented tracks, chips).
  final Color fill;

  /// Logo gradient start (original blue).
  final Color logoStart;

  /// Logo gradient end (you violet).
  final Color logoEnd;

  /// Page and sidebar ground.
  final Color ground;

  /// Cards and content tiles.
  final Color paper;

  /// Menus, popovers, dialogs, and sheets.
  final Color raised;

  /// Sunk control fill (search fields, segmented tracks, chips).
  final Color sunk;

  /// 1px separators, card outlines, and the you-soft boundary.
  final Color line;

  /// Primary text.
  final Color ink;

  /// Secondary text.
  final Color ink2;

  /// Tertiary text (timestamps, hints) — readable in both themes.
  final Color ink3;

  /// Hidden-word shape bars.
  final Color shape;

  /// Sentence-ruler track ticks.
  final Color tick;

  /// Modal and drawer scrims.
  final Color scrim;

  /// Video stage letterbox.
  final Color video;

  _SurfaceColors copyWith({
    Color? fill,
    Color? logoStart,
    Color? logoEnd,
    Color? ground,
    Color? paper,
    Color? raised,
    Color? sunk,
    Color? line,
    Color? ink,
    Color? ink2,
    Color? ink3,
    Color? shape,
    Color? tick,
    Color? scrim,
    Color? video,
  }) {
    return _SurfaceColors(
      fill: fill ?? this.fill,
      logoStart: logoStart ?? this.logoStart,
      logoEnd: logoEnd ?? this.logoEnd,
      ground: ground ?? this.ground,
      paper: paper ?? this.paper,
      raised: raised ?? this.raised,
      sunk: sunk ?? this.sunk,
      line: line ?? this.line,
      ink: ink ?? this.ink,
      ink2: ink2 ?? this.ink2,
      ink3: ink3 ?? this.ink3,
      shape: shape ?? this.shape,
      tick: tick ?? this.tick,
      scrim: scrim ?? this.scrim,
      video: video ?? this.video,
    );
  }

  _SurfaceColors lerp(_SurfaceColors other, double t) {
    return _SurfaceColors(
      fill: Color.lerp(fill, other.fill, t)!,
      logoStart: Color.lerp(logoStart, other.logoStart, t)!,
      logoEnd: Color.lerp(logoEnd, other.logoEnd, t)!,
      ground: Color.lerp(ground, other.ground, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      sunk: Color.lerp(sunk, other.sunk, t)!,
      line: Color.lerp(line, other.line, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      ink2: Color.lerp(ink2, other.ink2, t)!,
      ink3: Color.lerp(ink3, other.ink3, t)!,
      shape: Color.lerp(shape, other.shape, t)!,
      tick: Color.lerp(tick, other.tick, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      video: Color.lerp(video, other.video, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _SurfaceColors &&
            fill == other.fill &&
            logoStart == other.logoStart &&
            logoEnd == other.logoEnd &&
            ground == other.ground &&
            paper == other.paper &&
            raised == other.raised &&
            sunk == other.sunk &&
            line == other.line &&
            ink == other.ink &&
            ink2 == other.ink2 &&
            ink3 == other.ink3 &&
            shape == other.shape &&
            tick == other.tick &&
            scrim == other.scrim &&
            video == other.video;
  }

  @override
  int get hashCode => Object.hash(
    fill,
    logoStart,
    logoEnd,
    ground,
    paper,
    raised,
    sunk,
    line,
    ink,
    ink2,
    ink3,
    shape,
    tick,
    scrim,
    video,
  );
}

extension PaletteTokenAccessors on EnjoyThemeTokens {
  Color get fill => _palette.fill;
  Color get logoStart => _palette.logoStart;
  Color get logoEnd => _palette.logoEnd;
  Color get ground => _palette.ground;
  Color get paper => _palette.paper;
  Color get raised => _palette.raised;
  Color get sunk => _palette.sunk;
  Color get line => _palette.line;
  Color get ink => _palette.ink;
  Color get ink2 => _palette.ink2;
  Color get ink3 => _palette.ink3;
  Color get shape => _palette.shape;
  Color get tick => _palette.tick;
  Color get scrim => _palette.scrim;
  Color get video => _palette.video;
}
