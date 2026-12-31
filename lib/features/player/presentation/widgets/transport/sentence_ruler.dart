/// Sentence ruler (ADR-0093) — the dock's seek bar: 3px rounded track with
/// original played fill, sparse semantic overlays (highlight spans, Echo loop
/// range in you, 3px practiced dots below), mono times, and a solid playhead.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/interaction/mouse_tracker_safe.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/application/position_buckets.dart';
import 'package:enjoy_player/features/player/application/ruler_geometry.dart';
import 'package:enjoy_player/features/player/application/transport_slider_position_provider.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:flutter/foundation.dart' show Listenable, ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'sentence_ruler_painters.dart';

const double _kThumbInset = 8.0;
const String _kUnknownDurationLabel = '--:--';
const double _kSemanticStepSeconds = 5.0;

/// The dock's ruler row: mono elapsed · track · mono total, visual height 22.
class SentenceRuler extends ConsumerStatefulWidget {
  const SentenceRuler({
    required this.chrome,
    this.verticalHitPadding = EdgeInsets.zero,
    super.key,
  });

  final PlaybackChrome chrome;
  final EdgeInsets verticalHitPadding;

  @override
  ConsumerState<SentenceRuler> createState() => _SentenceRulerState();
}

class _SentenceRulerState extends ConsumerState<SentenceRuler> {
  static const Duration _pendingSeekHold = Duration(milliseconds: 1500);

  final _fraction = ValueNotifier<double>(0);
  final _hovered = ValueNotifier<bool>(false);
  final _elapsedText = ValueNotifier<String>('0:00');

  double? _dragFraction;
  double? _pendingSeekFraction;
  Timer? _pendingSeekTimer;
  int? _scrubSecond;

  Duration _lastPosition = Duration.zero;
  double _durationSec = 0;
  double _trackWidth = 300;

  RulerGeometry? _geometry;
  List<TranscriptLine>? _geometryLines;
  EchoState? _geometryEcho;
  Map<int, int>? _geometryPracticed;
  List<MediaHighlightSegment>? _geometryHighlightSegments;

  bool get _hapticScrub => isMobilePlatform;

  double _resolveDurationSec(
    double chromeDuration,
    List<TranscriptLine> lines,
  ) {
    if (chromeDuration > 0) return chromeDuration;
    if (lines.isNotEmpty) {
      final lastEnd = lines.last.endSeconds;
      if (lastEnd > 0) return lastEnd;
    }
    return 0.0;
  }

  @override
  void initState() {
    super.initState();
    _durationSec = widget.chrome.durationSeconds > 0
        ? widget.chrome.durationSeconds
        : 0.0;
    ref.listenManual(transportSliderPositionProvider, (previous, next) {
      final pos = next.value;
      if (pos != null) _onPosition(pos);
    }, fireImmediately: true);
  }

  @override
  void didUpdateWidget(covariant SentenceRuler oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mediaChanged = oldWidget.chrome.mediaId != widget.chrome.mediaId;
    final durationChanged =
        oldWidget.chrome.durationSeconds != widget.chrome.durationSeconds;
    if (mediaChanged) {
      _pendingSeekTimer?.cancel();
      _pendingSeekTimer = null;
      _pendingSeekFraction = null;
      _dragFraction = null;
      _scrubSecond = null;
      _lastPosition = Duration.zero;
      _durationSec = widget.chrome.durationSeconds > 0
          ? widget.chrome.durationSeconds
          : 0.0;
      _applyFraction();
      _updateElapsedText();
    } else if (durationChanged) {
      _durationSec = widget.chrome.durationSeconds > 0
          ? widget.chrome.durationSeconds
          : 0.0;
      _applyFraction();
      _updateElapsedText();
    }
  }

  @override
  void dispose() {
    _pendingSeekTimer?.cancel();
    _fraction.dispose();
    _hovered.dispose();
    _elapsedText.dispose();
    super.dispose();
  }

  bool _streamCaughtUp(Duration pos) {
    final pending = _pendingSeekFraction;
    if (pending == null || _durationSec <= 0) return false;
    final targetMs = (pending * _durationSec * 1000).round();
    return (pos.inMilliseconds - targetMs).abs() <= kPositionBucketScrubberMs;
  }

  void _onPosition(Duration pos) {
    _lastPosition = pos;
    if (_pendingSeekFraction != null && _streamCaughtUp(pos)) {
      _pendingSeekTimer?.cancel();
      _pendingSeekTimer = null;
      _pendingSeekFraction = null;
    }
    _applyFraction();
    _updateElapsedText();
  }

  void _applyFraction() {
    final hold = _dragFraction ?? _pendingSeekFraction;
    if (hold != null) {
      if (_fraction.value != hold) _fraction.value = hold;
      return;
    }
    if (_durationSec <= 0) {
      if (_fraction.value != 0) _fraction.value = 0;
      return;
    }
    final raw = (_lastPosition.inMilliseconds / 1000 / _durationSec).clamp(
      0.0,
      1.0,
    );
    final usableSpan = math.max(1.0, _trackWidth - _kThumbInset * 2);
    final step = 1 / (usableSpan <= 1 ? 300.0 : usableSpan);
    final quantized = ((raw / step).round() * step).clamp(0.0, 1.0);
    if (_fraction.value != quantized) _fraction.value = quantized;
  }

  void _updateElapsedText() {
    final hold = _dragFraction ?? _pendingSeekFraction;
    final shown = hold != null && _durationSec > 0
        ? Duration(milliseconds: (hold * _durationSec * 1000).round())
        : _lastPosition;
    final text = formatDurationHms(shown);
    if (text != _elapsedText.value) _elapsedText.value = text;
  }

  void _holdPendingSeek(double fraction) {
    _pendingSeekFraction = fraction;
    _pendingSeekTimer?.cancel();
    _pendingSeekTimer = Timer(_pendingSeekHold, _releasePendingSeek);
  }

  void _releasePendingSeek() {
    _pendingSeekTimer?.cancel();
    _pendingSeekTimer = null;
    if (!mounted || _pendingSeekFraction == null) return;
    _pendingSeekFraction = null;
    _applyFraction();
    _updateElapsedText();
  }

  RulerGeometry _geometryFor({
    required List<TranscriptLine> lines,
    required EchoState echo,
    required Map<int, int> practicedCounts,
    required double durationSec,
    required List<MediaHighlightSegment> highlightSegments,
  }) {
    final cached = _geometry;
    if (cached != null &&
        cached.durationSec == durationSec &&
        identical(lines, _geometryLines) &&
        echo == _geometryEcho &&
        identical(practicedCounts, _geometryPracticed) &&
        identical(highlightSegments, _geometryHighlightSegments)) {
      return cached;
    }
    final highlightSpans = durationSec <= 0 || highlightSegments.isEmpty
        ? const <RulerHighlightSpan>[]
        : [
            for (final seg in highlightSegments)
              (
                start: (seg.startSeconds / durationSec).clamp(0.0, 1.0),
                end: (seg.endSeconds / durationSec).clamp(0.0, 1.0),
              ),
          ];
    final geometry = RulerGeometry.from(
      lines: lines,
      echo: echo,
      practicedCounts: practicedCounts,
      durationSec: durationSec,
      highlightSpans: highlightSpans,
    );
    _geometry = geometry;
    _geometryLines = lines;
    _geometryEcho = echo;
    _geometryPracticed = practicedCounts;
    _geometryHighlightSegments = highlightSegments;
    return geometry;
  }

  double _fractionForLocalDx(double dx, double width) {
    final usable = math.max(1.0, width - _kThumbInset * 2);
    return ((dx - _kThumbInset) / usable).clamp(0.0, 1.0);
  }

  void _stepSemanticSeek(double deltaSec) {
    if (_durationSec <= 0) return;
    final currentSec = _fraction.value * _durationSec;
    final nextFraction = ((currentSec + deltaSec) / _durationSec).clamp(
      0.0,
      1.0,
    );
    _holdPendingSeek(nextFraction);
    _applyFraction();
    _updateElapsedText();
    _seekTo(nextFraction);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);

    final lines =
        ref
            .watch(transcriptLinesForMediaProvider(widget.chrome.mediaId))
            .value ??
        const <TranscriptLine>[];
    final resolvedDuration = _resolveDurationSec(
      widget.chrome.durationSeconds,
      lines,
    );
    if (resolvedDuration != _durationSec) {
      _durationSec = resolvedDuration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyFraction();
        _updateElapsedText();
      });
    }

    final echo = ref.watch(echoModeProvider);
    final practicedCounts =
        ref.watch(
          transcriptLineRecordingCountsProvider(widget.chrome.mediaId),
        ) ??
        const <int, int>{};
    final highlightSegments = ref.watch(
      mediaHighlightsCtrlProvider(widget.chrome.mediaId)
          .select((s) => s.segments),
    );
    final geometry = _geometryFor(
      lines: lines,
      echo: echo,
      practicedCounts: practicedCounts,
      durationSec: _durationSec,
      highlightSegments: highlightSegments,
    );

    final timeStyle = enjoyMonoStyle(context, size: 12.5, color: t.ink3);
    final totalLabel = _durationSec > 0
        ? formatDurationHmsSeconds(_durationSec)
        : _kUnknownDurationLabel;

    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: SizedBox(
        height: t.rulerHitHeight + widget.verticalHitPadding.vertical,
        child: Row(
          children: [
            ValueListenableBuilder<String>(
              valueListenable: _elapsedText,
              builder: (context, text, _) => Text(text, style: timeStyle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth.clamp(
                    1.0,
                    double.infinity,
                  );
                  _trackWidth = width;
                  final canSeek = _durationSec > 0;
                  return ValueListenableBuilder<String>(
                    valueListenable: _elapsedText,
                    builder: (context, elapsed, child) {
                      final currentSec = _fraction.value * _durationSec;
                      final increased = canSeek
                          ? formatDurationHmsSeconds(
                              math.min(
                                _durationSec,
                                currentSec + _kSemanticStepSeconds,
                              ),
                            )
                          : null;
                      final decreased = canSeek
                          ? formatDurationHmsSeconds(
                              math.max(0.0, currentSec - _kSemanticStepSeconds),
                            )
                          : null;
                      return Semantics(
                        slider: true,
                        enabled: canSeek,
                        value: '$elapsed / $totalLabel',
                        increasedValue: increased,
                        decreasedValue: decreased,
                        onIncrease: canSeek
                            ? () => _stepSemanticSeek(_kSemanticStepSeconds)
                            : null,
                        onDecrease: canSeek
                            ? () => _stepSemanticSeek(-_kSemanticStepSeconds)
                            : null,
                        child: child,
                      );
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: canSeek
                          ? (details) => _seekTo(
                              _fractionForLocalDx(
                                details.localPosition.dx,
                                width,
                              ),
                            )
                          : null,
                      onHorizontalDragStart: canSeek
                          ? (details) => _startDrag(
                              _fractionForLocalDx(
                                details.localPosition.dx,
                                width,
                              ),
                            )
                          : null,
                      onHorizontalDragUpdate: canSeek
                          ? (details) => _updateDrag(
                              _fractionForLocalDx(
                                details.localPosition.dx,
                                width,
                              ),
                            )
                          : null,
                      onHorizontalDragEnd: canSeek ? (_) => _endDrag() : null,
                      child: Padding(
                        padding: widget.verticalHitPadding,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _RulerProgressPainter(
                                  tokens: t,
                                  fraction: _fraction,
                                ),
                              ),
                            ),
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _RulerTickPainter(
                                  tokens: t,
                                  geometry: geometry,
                                ),
                              ),
                            ),
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _RulerThumbPainter(
                                  tokens: t,
                                  fraction: _fraction,
                                  hovered: _hovered,
                                  inEcho: echo.active,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Text(totalLabel, style: timeStyle),
          ],
        ),
      ),
    );
  }

  void _seekTo(double fraction) {
    if (_durationSec <= 0) return;
    unawaited(
      ref.read(playerInteractionsProvider).seekToProgressFraction(fraction),
    );
  }

  void _startDrag(double fraction) {
    _scrubSecond = null;
    _pendingSeekTimer?.cancel();
    _pendingSeekTimer = null;
    _pendingSeekFraction = null;
    _dragFraction = fraction;
    _fraction.value = fraction;
    _updateElapsedText();
  }

  void _updateDrag(double fraction) {
    if (_hapticScrub && _durationSec > 0) {
      final sec = (fraction * _durationSec).floor();
      if (_scrubSecond != sec) {
        _scrubSecond = sec;
        Haptics.selection(context);
      }
    }
    _dragFraction = fraction;
    _fraction.value = fraction;
    _updateElapsedText();
  }

  void _endDrag() {
    final fraction = _dragFraction;
    if (fraction == null) return;
    _dragFraction = null;
    _holdPendingSeek(fraction);
    _updateElapsedText();
    _seekTo(fraction);
  }

  void _setHovered(bool v) {
    if (_hovered.value == v) return;
    runOutsideMouseTrackerIfMounted(() => mounted, () {
      if (!mounted) return;
      _hovered.value = v;
    });
  }
}
