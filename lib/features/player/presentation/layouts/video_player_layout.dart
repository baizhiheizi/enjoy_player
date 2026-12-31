/// Video surface + transcript side panel (desktop-friendly split).
library;

import 'dart:math' as math;

import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/transcript/transcript_lens_metrics.dart';
import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/presentation/widgets/video_resize_splitter.dart';
import 'package:enjoy_player/features/player/presentation/widgets/video_stage_chrome.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class VideoPlayerLayout extends StatefulWidget {
  const VideoPlayerLayout({
    required this.engine,
    required this.transcript,
    super.key,
    this.initialTranscriptSplitWidthPx,
    this.onTranscriptSplitWidthCommitted,
  });

  final PlayerEngine engine;
  final Widget transcript;

  /// Restored persisted split width; `null` uses default fraction.
  final double? initialTranscriptSplitWidthPx;

  /// Called once when the user finishes dragging the resize handle.
  final ValueChanged<double>? onTranscriptSplitWidthCommitted;

  @override
  State<VideoPlayerLayout> createState() => _VideoPlayerLayoutState();
}

class _VideoPlayerLayoutState extends State<VideoPlayerLayout> {
  static const double _kMaxTranscriptFraction = 0.5;
  static const double _kSplitterHitWidth = 12;
  static const double _kMobileVideoAspectWidth = 16;
  static const double _kMobileVideoAspectHeight = 9;

  late final ValueNotifier<double?> _transcriptWidthNotifier = ValueNotifier(
    widget.initialTranscriptSplitWidthPx,
  );
  final ValueNotifier<bool> _splitterHovered = ValueNotifier(false);

  @override
  void didUpdateWidget(covariant VideoPlayerLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTranscriptSplitWidthPx !=
            oldWidget.initialTranscriptSplitWidthPx &&
        widget.initialTranscriptSplitWidthPx != null &&
        _transcriptWidthNotifier.value == null) {
      _transcriptWidthNotifier.value = widget.initialTranscriptSplitWidthPx;
    }
  }

  @override
  void dispose() {
    _transcriptWidthNotifier.dispose();
    _splitterHovered.dispose();
    super.dispose();
  }

  double _transcriptWidthForTotal(double totalWidth, double? widthPx) {
    final t = EnjoyThemeTokens.of(context);
    final maxW = totalWidth * _kMaxTranscriptFraction;
    final minW = math.min(t.videoColumnMin, maxW);
    final defaultW = (totalWidth * t.videoColumnShare).clamp(
      t.videoColumnMin,
      t.videoColumnMax,
    );
    final raw = widthPx ?? defaultW;
    return raw.clamp(minW, maxW);
  }

  void _applyDragDelta(double totalWidth, double deltaDx) {
    final maxW = totalWidth * _kMaxTranscriptFraction;
    final minW = math.min(EnjoyThemeTokens.of(context).videoColumnMin, maxW);
    final current = _transcriptWidthForTotal(
      totalWidth,
      _transcriptWidthNotifier.value,
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _transcriptWidthNotifier.value = (current + (rtl ? deltaDx : -deltaDx))
        .clamp(minW, maxW);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final transportInset = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) {
        final useSideBySide =
            constraints.maxWidth >= t.breakpointMedium &&
            constraints.maxWidth > constraints.maxHeight;

        if (useSideBySide) {
          final total = constraints.maxWidth;
          return ValueListenableBuilder<double?>(
            valueListenable: _transcriptWidthNotifier,
            builder: (context, widthPx, child) {
              final tw = _transcriptWidthForTotal(total, widthPx);

              return Stack(
                fit: StackFit.expand,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: SafeArea(
                          top: true,
                          bottom: false,
                          left: false,
                          right: false,
                          child: VideoColumn(
                            engine: widget.engine,
                            bottomInset: transportInset,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: tw,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.ground,
                            border: BorderDirectional(
                              start: BorderSide(color: t.line, width: 1),
                            ),
                          ),
                          child: child,
                        ),
                      ),
                    ],
                  ),
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    end: tw - _kSplitterHitWidth / 2,
                    width: _kSplitterHitWidth,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _splitterHovered,
                      builder: (context, splitterHovered, _) {
                        return VideoResizeSplitter(
                          hitWidth: _kSplitterHitWidth,
                          hovered: splitterHovered,
                          onHover: (v) => setValueNotifierOutsideMouseTracker(
                            _splitterHovered,
                            v,
                          ),
                          semanticLabel: AppLocalizations.of(context)!
                              .playerTranscriptResizeHint,
                          onDragDelta: (dx) => _applyDragDelta(total, dx),
                          onDragEnd: () =>
                              widget.onTranscriptSplitWidthCommitted?.call(
                                _transcriptWidthForTotal(
                                  total,
                                  _transcriptWidthNotifier.value,
                                ),
                              ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
            child: TranscriptVideoColumnScope(child: widget.transcript),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SafeArea(
              top: true,
              bottom: false,
              left: false,
              right: false,
              child: AspectRatio(
                aspectRatio:
                    _kMobileVideoAspectWidth / _kMobileVideoAspectHeight,
                child: VideoColumn(engine: widget.engine),
              ),
            ),
            Expanded(
              child: ColoredBox(color: t.ground, child: widget.transcript),
            ),
          ],
        );
      },
    );
  }
}
