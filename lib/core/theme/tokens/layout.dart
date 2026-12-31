part of '../enjoy_tokens.dart';

final class _LayoutTokens {
  const _LayoutTokens({
    required this.breakpointCompact,
    required this.breakpointMedium,
    required this.breakpointRail,
    required this.breakpointMarginDrawer,
    required this.hubMaxWidth,
    required this.sidebarWidth,
    required this.bottomNavHeight,
    required this.modalMaxWidth,
    required this.modalMaxWidthLarge,
    required this.playerTopBarHeight,
    required this.rulerHitHeight,
    required this.transcriptMaxListen,
    required this.transcriptMaxEcho,
    required this.videoColumnMin,
    required this.videoColumnMax,
    required this.videoColumnShare,
    required this.pageMaxBrowse,
    required this.pageMaxCraft,
    required this.pageMaxHub,
    required this.pageMaxForm,
  });

  factory _LayoutTokens.build() => const _LayoutTokens(
    breakpointCompact: 600,
    breakpointMedium: 720,
    breakpointRail: 900,
    breakpointMarginDrawer: 1100,
    hubMaxWidth: 840,
    sidebarWidth: 244,
    bottomNavHeight: 64,
    modalMaxWidth: 400,
    modalMaxWidthLarge: 560,
    playerTopBarHeight: 52,
    rulerHitHeight: 22,
    transcriptMaxListen: 700,
    transcriptMaxEcho: 760,
    videoColumnMin: 300,
    videoColumnMax: 380,
    videoColumnShare: 0.28,
    pageMaxBrowse: 1180,
    pageMaxCraft: 1080,
    pageMaxHub: 840,
    pageMaxForm: 680,
  );

  /// Pane width below which [pageGutterCompact] applies.
  final double breakpointCompact;

  /// Width at which compact cards promote to multi-column tables.
  final double breakpointMedium;

  /// Width at which shell switches from bottom nav to extended sidebar.
  final double breakpointRail;

  /// Player width below which the side margin opens as a drawer.
  final double breakpointMarginDrawer;

  /// Centered max width for hub pages (Profile, Settings, Subscription, …).
  final double hubMaxWidth;
  final double sidebarWidth;

  /// Mobile bottom nav content height (excluding system home-indicator inset).
  final double bottomNavHeight;

  /// Typical alert / form dialog max width.
  final double modalMaxWidth;

  /// Wide modals (e.g. assessment summary).
  final double modalMaxWidthLarge;
  final double playerTopBarHeight;
  final double rulerHitHeight;
  final double transcriptMaxListen;
  final double transcriptMaxEcho;
  final double videoColumnMin;
  final double videoColumnMax;
  final double videoColumnShare;
  final double pageMaxBrowse;
  final double pageMaxCraft;
  final double pageMaxHub;
  final double pageMaxForm;

  _LayoutTokens copyWith({
    double? breakpointCompact,
    double? breakpointMedium,
    double? breakpointRail,
    double? breakpointMarginDrawer,
    double? hubMaxWidth,
    double? sidebarWidth,
    double? bottomNavHeight,
    double? modalMaxWidth,
    double? modalMaxWidthLarge,
    double? playerTopBarHeight,
    double? rulerHitHeight,
    double? transcriptMaxListen,
    double? transcriptMaxEcho,
    double? videoColumnMin,
    double? videoColumnMax,
    double? videoColumnShare,
    double? pageMaxBrowse,
    double? pageMaxCraft,
    double? pageMaxHub,
    double? pageMaxForm,
  }) {
    return _LayoutTokens(
      breakpointCompact: breakpointCompact ?? this.breakpointCompact,
      breakpointMedium: breakpointMedium ?? this.breakpointMedium,
      breakpointRail: breakpointRail ?? this.breakpointRail,
      breakpointMarginDrawer:
          breakpointMarginDrawer ?? this.breakpointMarginDrawer,
      hubMaxWidth: hubMaxWidth ?? this.hubMaxWidth,
      sidebarWidth: sidebarWidth ?? this.sidebarWidth,
      bottomNavHeight: bottomNavHeight ?? this.bottomNavHeight,
      modalMaxWidth: modalMaxWidth ?? this.modalMaxWidth,
      modalMaxWidthLarge: modalMaxWidthLarge ?? this.modalMaxWidthLarge,
      playerTopBarHeight: playerTopBarHeight ?? this.playerTopBarHeight,
      rulerHitHeight: rulerHitHeight ?? this.rulerHitHeight,
      transcriptMaxListen: transcriptMaxListen ?? this.transcriptMaxListen,
      transcriptMaxEcho: transcriptMaxEcho ?? this.transcriptMaxEcho,
      videoColumnMin: videoColumnMin ?? this.videoColumnMin,
      videoColumnMax: videoColumnMax ?? this.videoColumnMax,
      videoColumnShare: videoColumnShare ?? this.videoColumnShare,
      pageMaxBrowse: pageMaxBrowse ?? this.pageMaxBrowse,
      pageMaxCraft: pageMaxCraft ?? this.pageMaxCraft,
      pageMaxHub: pageMaxHub ?? this.pageMaxHub,
      pageMaxForm: pageMaxForm ?? this.pageMaxForm,
    );
  }

  _LayoutTokens lerp(_LayoutTokens other, double t) {
    return _LayoutTokens(
      breakpointCompact: lerpDouble(
        breakpointCompact,
        other.breakpointCompact,
        t,
      )!,
      breakpointMedium: lerpDouble(
        breakpointMedium,
        other.breakpointMedium,
        t,
      )!,
      breakpointRail: lerpDouble(breakpointRail, other.breakpointRail, t)!,
      breakpointMarginDrawer: lerpDouble(
        breakpointMarginDrawer,
        other.breakpointMarginDrawer,
        t,
      )!,
      hubMaxWidth: lerpDouble(hubMaxWidth, other.hubMaxWidth, t)!,
      sidebarWidth: lerpDouble(sidebarWidth, other.sidebarWidth, t)!,
      bottomNavHeight: lerpDouble(bottomNavHeight, other.bottomNavHeight, t)!,
      modalMaxWidth: lerpDouble(modalMaxWidth, other.modalMaxWidth, t)!,
      modalMaxWidthLarge: lerpDouble(
        modalMaxWidthLarge,
        other.modalMaxWidthLarge,
        t,
      )!,
      playerTopBarHeight: lerpDouble(
        playerTopBarHeight,
        other.playerTopBarHeight,
        t,
      )!,
      rulerHitHeight: lerpDouble(rulerHitHeight, other.rulerHitHeight, t)!,
      transcriptMaxListen: lerpDouble(
        transcriptMaxListen,
        other.transcriptMaxListen,
        t,
      )!,
      transcriptMaxEcho: lerpDouble(
        transcriptMaxEcho,
        other.transcriptMaxEcho,
        t,
      )!,
      videoColumnMin: lerpDouble(videoColumnMin, other.videoColumnMin, t)!,
      videoColumnMax: lerpDouble(videoColumnMax, other.videoColumnMax, t)!,
      videoColumnShare: lerpDouble(
        videoColumnShare,
        other.videoColumnShare,
        t,
      )!,
      pageMaxBrowse: lerpDouble(pageMaxBrowse, other.pageMaxBrowse, t)!,
      pageMaxCraft: lerpDouble(pageMaxCraft, other.pageMaxCraft, t)!,
      pageMaxHub: lerpDouble(pageMaxHub, other.pageMaxHub, t)!,
      pageMaxForm: lerpDouble(pageMaxForm, other.pageMaxForm, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _LayoutTokens &&
            breakpointCompact == other.breakpointCompact &&
            breakpointMedium == other.breakpointMedium &&
            breakpointRail == other.breakpointRail &&
            breakpointMarginDrawer == other.breakpointMarginDrawer &&
            hubMaxWidth == other.hubMaxWidth &&
            sidebarWidth == other.sidebarWidth &&
            bottomNavHeight == other.bottomNavHeight &&
            modalMaxWidth == other.modalMaxWidth &&
            modalMaxWidthLarge == other.modalMaxWidthLarge &&
            playerTopBarHeight == other.playerTopBarHeight &&
            rulerHitHeight == other.rulerHitHeight &&
            transcriptMaxListen == other.transcriptMaxListen &&
            transcriptMaxEcho == other.transcriptMaxEcho &&
            videoColumnMin == other.videoColumnMin &&
            videoColumnMax == other.videoColumnMax &&
            videoColumnShare == other.videoColumnShare &&
            pageMaxBrowse == other.pageMaxBrowse &&
            pageMaxCraft == other.pageMaxCraft &&
            pageMaxHub == other.pageMaxHub &&
            pageMaxForm == other.pageMaxForm;
  }

  @override
  int get hashCode => Object.hash(
    breakpointCompact,
    breakpointMedium,
    breakpointRail,
    breakpointMarginDrawer,
    hubMaxWidth,
    sidebarWidth,
    bottomNavHeight,
    modalMaxWidth,
    modalMaxWidthLarge,
    playerTopBarHeight,
    rulerHitHeight,
    transcriptMaxListen,
    transcriptMaxEcho,
    videoColumnMin,
    videoColumnMax,
    videoColumnShare,
    pageMaxBrowse,
    pageMaxCraft,
    pageMaxHub,
    pageMaxForm,
  );
}

extension LayoutTokenAccessors on EnjoyThemeTokens {
  double get breakpointCompact => _layout.breakpointCompact;
  double get breakpointMedium => _layout.breakpointMedium;
  double get breakpointRail => _layout.breakpointRail;
  double get breakpointMarginDrawer => _layout.breakpointMarginDrawer;
  double get hubMaxWidth => _layout.hubMaxWidth;
  double get sidebarWidth => _layout.sidebarWidth;
  double get bottomNavHeight => _layout.bottomNavHeight;
  double get modalMaxWidth => _layout.modalMaxWidth;
  double get modalMaxWidthLarge => _layout.modalMaxWidthLarge;
  double get playerTopBarHeight => _layout.playerTopBarHeight;
  double get rulerHitHeight => _layout.rulerHitHeight;
  double get transcriptMaxListen => _layout.transcriptMaxListen;
  double get transcriptMaxEcho => _layout.transcriptMaxEcho;
  double get videoColumnMin => _layout.videoColumnMin;
  double get videoColumnMax => _layout.videoColumnMax;
  double get videoColumnShare => _layout.videoColumnShare;
  double get pageMaxBrowse => _layout.pageMaxBrowse;
  double get pageMaxCraft => _layout.pageMaxCraft;
  double get pageMaxHub => _layout.pageMaxHub;
  double get pageMaxForm => _layout.pageMaxForm;
}
