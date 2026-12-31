/// Auto-follow scroll engine for the scrollable transcript list.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/mobile_platform.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/transcript/application/echo_region_bounds.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _scrollLog = logNamed('TranscriptAutoScroll');

/// Viewport alignment used by [Scrollable.ensureVisible] and the bootstrap
/// jump estimate so the active cue sits roughly 42 % from the top of the list.
const double kTranscriptScrollAlignment = 0.42;

/// Fraction of the viewport height subtracted from the jump estimate to avoid
/// overshoot when bootstrapping via raw line index.
const double kTranscriptScrollEstimateFactor = 0.85;

typedef _BuiltLineRange = ({
  int firstLine,
  int lastLine,
  double firstOffset,
  double lastOffset,
  double span,
  int itemCount,
});

/// Owns the [ScrollController] and follow logic for one
/// [TranscriptScrollableList] element lifetime.
final class TranscriptAutoScrollController {
  TranscriptAutoScrollController({
    required this.isMounted,
    required this.ref,
    required this.context,
    required this.mediaId,
    required this.lineCount,
  });

  /// Upper bound on post-bootstrap convergence jumps for variable-height lists.
  static const int maxConvergenceSteps = 8;

  final bool Function() isMounted;
  final WidgetRef Function() ref;
  final BuildContext Function() context;
  final String Function() mediaId;
  final int Function() lineCount;

  final ScrollController _scrollController = ScrollController();
  int _lastScrolledIndex = -1;
  int _lastEchoScrollStart = -999;
  int _lastEchoScrollEnd = -999;
  int _lastConvergenceSteps = 0;

  int _scrollGeneration = 0;

  GlobalKey? _echoRegionScrollKey;
  (int start, int end)? _echoRegionScrollKeyBounds;
  GlobalKey? _activeLineScrollKey;
  int _activeLineScrollKeyIndex = -1;

  bool _suppressAutoScroll = false;
  final ValueNotifier<bool> _jumpChipVisible = ValueNotifier<bool>(false);
  double? _expectedConvergenceOffset;

  ScrollController get scrollController => _scrollController;
  ValueListenable<bool> get autoScrollSuppressed => _jumpChipVisible;

  @visibleForTesting
  int get debugLastConvergenceSteps => _lastConvergenceSteps;

  void dispose() {
    _scrollGeneration++;
    _expectedConvergenceOffset = null;
    _jumpChipVisible.dispose();
    _scrollController.dispose();
  }

  /// Drops follow dedup state and scroll-target keys on media change.
  void resetForMediaChange() {
    _lastScrolledIndex = -1;
    _lastEchoScrollStart = -999;
    _lastEchoScrollEnd = -999;
    _lastConvergenceSteps = 0;
    _expectedConvergenceOffset = null;
    _scrollGeneration++;
    _resetScrollTargetKeys();
  }

  /// Re-enables auto-follow after the user manually scrolled away.
  void resumeAutoFollow() {
    _suppressAutoScroll = false;
    _jumpChipVisible.value = false;
  }

  GlobalKey scrollKeyForEcho(EchoState echo) {
    final bounds = (echo.startLineIndex, echo.endLineIndex);
    if (_echoRegionScrollKeyBounds != bounds) {
      _echoRegionScrollKeyBounds = bounds;
      _echoRegionScrollKey = GlobalKey();
    }
    return _echoRegionScrollKey!;
  }

  GlobalKey scrollKeyForActiveLine(int lineIndex) {
    if (_activeLineScrollKeyIndex != lineIndex) {
      _activeLineScrollKeyIndex = lineIndex;
      _activeLineScrollKey = GlobalKey();
    }
    return _activeLineScrollKey!;
  }

  /// Estimated cue index at the current scroll offset (manual scroll focus).
  int scrollFocusLineIndex() {
    final lineCount = this.lineCount();
    if (lineCount <= 0) return 0;
    if (!_scrollController.hasClients) return 0;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) return 0;
    final ratio = (pos.pixels / pos.maxScrollExtent).clamp(0.0, 1.0);
    return (ratio * (lineCount - 1)).round();
  }

  bool handleScrollNotification(ScrollNotification notification) {
    if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.idle) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!isMounted()) return;
          final activeIdx = ref().read(activeCueIndexProvider(mediaId()));
          final visible = _isActiveCueVisible(activeIdx);
          if (!visible) {
            _suppressAutoScroll = false;
          }
          _jumpChipVisible.value = !visible;
        });
      } else {
        _suppressAutoScroll = true;
        _jumpChipVisible.value = true;
        _scrollGeneration++;
        _expectedConvergenceOffset = null;
      }
    }
    return false;
  }

  void scheduleScrollIntoView({bool force = false}) {
    final playingAsync = ref().read(playerIsPlayingProvider);
    final playing = switch (playingAsync) {
      AsyncData(:final value) => value,
      _ => false,
    };
    if (!playing) return;

    final echo =
        activeEchoForTranscript(ref().read(echoModeProvider), lineCount()) ??
        EchoState.inactive;
    final activeForUi = ref().read(activeCueIndexProvider(mediaId()));

    if (echo.active) {
      if (!force &&
          echo.startLineIndex == _lastEchoScrollStart &&
          echo.endLineIndex == _lastEchoScrollEnd) {
        return;
      }
      _lastEchoScrollStart = echo.startLineIndex;
      _lastEchoScrollEnd = echo.endLineIndex;
    } else {
      if (activeForUi < 0) return;
      if (!force && activeForUi == _lastScrolledIndex) return;
      _lastScrolledIndex = activeForUi;
    }

    if (force && _suppressAutoScroll) return;

    _scrollGeneration++;
    final generation = _scrollGeneration;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isMounted() || generation != _scrollGeneration) return;
      _performTranscriptScroll(generation: generation);
    });
  }

  bool _isActiveCueVisible(int activeLineIndex) {
    if (!_scrollController.hasClients) return true;
    final pos = _scrollController.position;
    if (_activeLineScrollKeyIndex == activeLineIndex) {
      final ro = _activeLineScrollKey?.currentContext?.findRenderObject();
      if (ro != null && ro.attached) {
        final viewport = RenderAbstractViewport.maybeOf(ro);
        if (viewport != null) {
          final topOffset = viewport.getOffsetToReveal(ro, 0.0).offset;
          final bottomOffset = viewport.getOffsetToReveal(ro, 1.0).offset;
          return topOffset < pos.pixels + pos.viewportDimension &&
              bottomOffset + pos.viewportDimension > pos.pixels;
        }
      }
    }
    final focus = scrollFocusLineIndex();
    return (activeLineIndex - focus).abs() <= 2;
  }

  void _jumpToLineIndexEstimate(int lineIndex, {required double alignment}) {
    if (!_scrollController.hasClients || lineIndex < 0) return;
    final lineCount = this.lineCount();
    if (lineCount <= 0) return;
    final pos = _scrollController.position;
    final ratio = lineIndex / lineCount;
    final estimated = ratio * pos.maxScrollExtent;
    final alignmentAdjust =
        alignment * pos.viewportDimension * kTranscriptScrollEstimateFactor;
    _scrollController.jumpTo(
      (estimated - alignmentAdjust).clamp(0.0, pos.maxScrollExtent),
    );
    _expectedConvergenceOffset = _scrollController.position.pixels;
  }

  (int first, int last)? _lineBoundsForElement(Element element, int? slot) {
    final key = element.widget.key;
    if (key is ValueKey<String>) {
      final raw = key.value;
      if (raw.startsWith('line-')) {
        final idx = int.tryParse(raw.substring(5));
        if (idx != null) return (idx, idx);
      } else if (raw.startsWith('echo-')) {
        final sep = raw.indexOf('-', 5);
        if (sep > 5) {
          final start = int.tryParse(raw.substring(5, sep));
          final end = int.tryParse(raw.substring(sep + 1));
          if (start != null && end != null) return (start, end);
        }
      }
    }
    if (slot != null) return (slot, slot);
    return null;
  }

  SliverMultiBoxAdaptorElement? _findSliverElement() {
    if (!_scrollController.hasClients) return null;
    final root = _scrollController.position.context.storageContext;
    if (root is! Element) return null;
    SliverMultiBoxAdaptorElement? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is SliverMultiBoxAdaptorElement) {
        found = element;
        return;
      }
      element.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  _BuiltLineRange? _builtLineRange() {
    final sliverElement = _findSliverElement();
    if (sliverElement == null) return null;
    int? firstLine;
    int? lastLine;
    var firstOffset = double.infinity;
    var lastOffset = 0.0;
    var lastEnd = 0.0;
    var count = 0;

    sliverElement.visitChildren((child) {
      final ro = child.renderObject;
      if (ro is! RenderBox) return;
      final pd = ro.parentData;
      if (pd is! SliverMultiBoxAdaptorParentData) return;
      final offset = pd.layoutOffset;
      if (offset == null) return;
      final bounds = _lineBoundsForElement(child, pd.index);
      if (bounds == null) return;
      final end = offset + ro.size.height;
      if (firstLine == null || bounds.$1 < firstLine!) {
        firstLine = bounds.$1;
      }
      if (lastLine == null || bounds.$2 > lastLine!) {
        lastLine = bounds.$2;
      }
      if (offset < firstOffset) firstOffset = offset;
      if (offset > lastOffset) lastOffset = offset;
      if (end > lastEnd) lastEnd = end;
      count++;
    });

    if (firstLine == null || lastLine == null || count == 0) return null;
    return (
      firstLine: firstLine!,
      lastLine: lastLine!,
      firstOffset: firstOffset,
      lastOffset: lastOffset,
      span: math.max(1.0, lastEnd - firstOffset),
      itemCount: count,
    );
  }

  void _ensureVisible(
    BuildContext ctx, {
    required double alignment,
    required Duration duration,
    required Curve curve,
    required int generation,
  }) {
    if (!isMounted() || generation != _scrollGeneration) return;
    try {
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignment: alignment,
          duration: duration,
          curve: curve,
        ),
      );
    } on Object catch (e, st) {
      _scrollLog.warning('ensureVisible failed', e, st);
    }
  }

  void _convergeToTarget(
    GlobalKey key, {
    required int targetLineIndex,
    required double alignment,
    required Duration duration,
    required int generation,
    required int step,
    required double? lowBound,
    required double? highBound,
  }) {
    if (!isMounted() || generation != _scrollGeneration) return;
    final ctx = key.currentContext;
    if (ctx != null) {
      _lastConvergenceSteps = step;
      _ensureVisible(
        ctx,
        alignment: alignment,
        duration: duration,
        curve: Curves.easeOutCubic,
        generation: generation,
      );
      return;
    }
    if (step >= maxConvergenceSteps || !_scrollController.hasClients) {
      _lastConvergenceSteps = step;
      return;
    }

    final range = _builtLineRange();
    if (range == null ||
        (targetLineIndex >= range.firstLine &&
            targetLineIndex <= range.lastLine)) {
      _lastConvergenceSteps = step;
      return;
    }

    final pos = _scrollController.position;
    final current = pos.pixels;
    final expected = _expectedConvergenceOffset;
    if (expected != null && (current - expected).abs() > 2.0) {
      _expectedConvergenceOffset = null;
      _lastConvergenceSteps = step;
      return;
    }
    final maxExtent = pos.maxScrollExtent;
    final avgHeight = (range.span / range.itemCount).clamp(20.0, 400.0);
    final alignAdjust =
        alignment * pos.viewportDimension * kTranscriptScrollEstimateFactor;
    final below = targetLineIndex < range.firstLine;
    final nextLow = below
        ? lowBound
        : (lowBound == null ? current : math.max(lowBound, current));
    final nextHigh = below
        ? (highBound == null ? current : math.min(highBound, current))
        : highBound;
    final rawTarget = below
        ? range.firstOffset -
              (range.firstLine - targetLineIndex) * avgHeight -
              alignAdjust
        : range.lastOffset +
              (targetLineIndex - range.lastLine) * avgHeight -
              alignAdjust;
    final lo = (nextLow ?? 0.0).clamp(0.0, maxExtent);
    final hi = (nextHigh ?? maxExtent).clamp(0.0, maxExtent);
    var target = lo <= hi ? rawTarget.clamp(lo, hi) : current;
    if (lo <= hi && (target - current).abs() < 1.0 && (hi - lo) >= 2.0) {
      target = (lo + hi) / 2.0;
    }
    if (lo > hi || (target - current).abs() < 1.0) {
      _lastConvergenceSteps = step;
      return;
    }
    _scrollController.jumpTo(target);
    _expectedConvergenceOffset = _scrollController.position.pixels;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _convergeToTarget(
        key,
        targetLineIndex: targetLineIndex,
        alignment: alignment,
        duration: duration,
        generation: generation,
        step: step + 1,
        lowBound: nextLow,
        highBound: nextHigh,
      ),
    );
  }

  void _ensureTargetVisible(
    GlobalKey key, {
    required int estimateLineIndex,
    required double alignment,
    required Duration duration,
    required int generation,
  }) {
    final ctx = key.currentContext;
    if (ctx != null) {
      _lastConvergenceSteps = 0;
      _ensureVisible(
        ctx,
        alignment: alignment,
        duration: duration,
        curve: Curves.easeOutCubic,
        generation: generation,
      );
      return;
    }
    _jumpToLineIndexEstimate(estimateLineIndex, alignment: alignment);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _convergeToTarget(
        key,
        targetLineIndex: estimateLineIndex,
        alignment: alignment,
        duration: duration,
        generation: generation,
        step: 1,
        lowBound: null,
        highBound: null,
      ),
    );
  }

  void _performTranscriptScroll({required int generation}) {
    if (!isMounted() || generation != _scrollGeneration) return;

    final echo =
        activeEchoForTranscript(ref().read(echoModeProvider), lineCount()) ??
        EchoState.inactive;
    final duration = EnjoyThemeTokens.of(context()).motionStandard;

    if (echo.active) {
      _ensureTargetVisible(
        scrollKeyForEcho(echo),
        estimateLineIndex: echo.startLineIndex,
        alignment: isMobilePlatform ? 0.18 : 0.0,
        duration: duration,
        generation: generation,
      );
      return;
    }

    final active = ref().read(activeCueIndexProvider(mediaId()));
    if (active < 0) return;
    _jumpChipVisible.value = false;
    _ensureTargetVisible(
      scrollKeyForActiveLine(active),
      estimateLineIndex: active,
      alignment: kTranscriptScrollAlignment,
      duration: duration,
      generation: generation,
    );
  }

  void _resetScrollTargetKeys() {
    _echoRegionScrollKey = null;
    _echoRegionScrollKeyBounds = null;
    _activeLineScrollKey = null;
    _activeLineScrollKeyIndex = -1;
  }
}
