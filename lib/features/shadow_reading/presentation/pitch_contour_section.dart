/// Collapsible pitch contour with analysis — mirrors web `PitchContourSection`.
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/transcript/transcript_lens_metrics.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_pitch_analysis_service.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/domain/echo_region_analysis.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_chart.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_legend.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/pitch_contour_skeleton.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PitchContourSection extends ConsumerStatefulWidget {
  const PitchContourSection({
    required this.mediaPath,
    required this.startSec,
    required this.endSec,
    this.currentTimeRelativeSec,
    this.currentTimeRelativeSecListenable,
    this.selectedRecordingPath,
    this.selectedRecordingDurationMs,

    /// When non-null, expansion is controlled by the parent ([expanded] drives UI).
    this.expanded,

    /// Called when the section should toggle (header tap or hotkey). Parent updates [expanded].
    this.onToggleExpanded,

    /// When false, only the expandable body (chart + chips) is rendered — no chevron row.
    this.showHeader = true,

    /// Optional explicit canvas height; defaults to [TranscriptLensMetrics.pitchHeight].
    this.height,
    super.key,
  });

  final String mediaPath;
  final double startSec;
  final double endSec;
  final double? currentTimeRelativeSec;
  final ValueListenable<double?>? currentTimeRelativeSecListenable;
  final String? selectedRecordingPath;
  final int? selectedRecordingDurationMs;

  /// Null: use internal [_expanded]. Non-null: parent-controlled.
  final bool? expanded;

  final VoidCallback? onToggleExpanded;

  final bool showHeader;

  final double? height;

  @override
  ConsumerState<PitchContourSection> createState() =>
      _PitchContourSectionState();
}

class _PitchContourSectionState extends ConsumerState<PitchContourSection> {
  EchoRegionAnalysisResult? _reference;
  EchoRegionAnalysisResult? _user;
  Object? _error;
  bool _loading = false;
  bool _loadingUser = false;
  int _referenceRequestGen = 0;
  int _userRequestGen = 0;
  PitchContourVisibility _vis = const PitchContourVisibility();
  final _mergedMemo = EchoMergedSeriesMemo();
  final ValueNotifier<double?> _progressNotifier = ValueNotifier<double?>(null);

  bool _readExpanded() =>
      widget.expanded ??
      ref.read(echoPracticeSessionProvider).pitchContourVisible;

  void _syncProgressFromListenable() {
    final rel = widget.currentTimeRelativeSecListenable?.value;
    final refDur = widget.endSec - widget.startSec;
    if (rel == null || refDur <= 0) {
      _progressNotifier.value = null;
    } else {
      _progressNotifier.value = (rel / refDur).clamp(0.0, 1.0);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.currentTimeRelativeSecListenable?.addListener(
      _syncProgressFromListenable,
    );
    _syncProgressFromListenable();
    if (_readExpanded()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_syncExpandLoads());
      });
    }
  }

  @override
  void didUpdateWidget(covariant PitchContourSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentTimeRelativeSecListenable !=
        widget.currentTimeRelativeSecListenable) {
      oldWidget.currentTimeRelativeSecListenable?.removeListener(
        _syncProgressFromListenable,
      );
      widget.currentTimeRelativeSecListenable?.addListener(
        _syncProgressFromListenable,
      );
      _syncProgressFromListenable();
    } else if (oldWidget.startSec != widget.startSec ||
        oldWidget.endSec != widget.endSec) {
      _syncProgressFromListenable();
    }
    final referenceChanged =
        oldWidget.mediaPath != widget.mediaPath ||
        oldWidget.startSec != widget.startSec ||
        oldWidget.endSec != widget.endSec;
    final recordingChanged =
        oldWidget.selectedRecordingPath != widget.selectedRecordingPath ||
        oldWidget.selectedRecordingDurationMs !=
            widget.selectedRecordingDurationMs;
    final expandedToTrue =
        oldWidget.expanded != widget.expanded && widget.expanded == true;

    if (referenceChanged) {
      _referenceRequestGen++;
      _userRequestGen++;
      _reference = null;
      _user = null;
      _error = null;
      _loading = false;
      _loadingUser = false;
      _mergedMemo.invalidate();
    } else if (recordingChanged) {
      _userRequestGen++;
      _user = null;
      _loadingUser = false;
      _mergedMemo.invalidate();
    }

    if ((referenceChanged || expandedToTrue) && _readExpanded()) {
      unawaited(_syncExpandLoads());
    } else if (recordingChanged && _readExpanded() && _reference != null) {
      unawaited(_loadUser());
    }
  }

  @override
  void dispose() {
    widget.currentTimeRelativeSecListenable?.removeListener(
      _syncProgressFromListenable,
    );
    _progressNotifier.dispose();
    super.dispose();
  }

  Future<void> _syncExpandLoads() async {
    if (!_readExpanded()) return;
    if (_reference == null) {
      if (_loading) return;
      await _loadReference();
    }
    if (!mounted) return;
    if (_readExpanded() &&
        widget.selectedRecordingPath != null &&
        _user == null &&
        !_loadingUser &&
        _reference != null) {
      await _loadUser();
    }
  }

  Future<void> _loadReference() async {
    final gen = ++_referenceRequestGen;
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(echoPitchAnalysisServiceProvider)
          .analyzeReference(
            mediaPath: widget.mediaPath,
            startSec: widget.startSec,
            endSec: widget.endSec,
          );
      if (!mounted || gen != _referenceRequestGen) return;
      if (r == null) {
        setState(() => _loading = false);
        return;
      }
      setState(() {
        _reference = r;
        _loading = false;
        _mergedMemo.invalidate();
      });
    } catch (e) {
      if (!mounted || gen != _referenceRequestGen) return;
      setState(() {
        _reference = null;
        _error = e;
        _loading = false;
        _mergedMemo.invalidate();
      });
    }
  }

  Future<void> _loadUser() async {
    final path = widget.selectedRecordingPath;
    if (path == null || path.isEmpty) {
      if (!mounted) return;
      setState(() {
        _user = null;
        _loadingUser = false;
        _mergedMemo.invalidate();
      });
      return;
    }
    final gen = ++_userRequestGen;
    if (!mounted) return;
    setState(() => _loadingUser = true);
    try {
      final u = await ref
          .read(echoPitchAnalysisServiceProvider)
          .analyzeUser(mediaPath: path);
      if (!mounted || gen != _userRequestGen) return;
      if (u == null) {
        setState(() => _loadingUser = false);
        return;
      }
      setState(() {
        _user = u;
        _loadingUser = false;
        _mergedMemo.invalidate();
      });
    } on Object catch (e, st) {
      logNamed('PitchContourSection')
          .warning('Failed to analyze user pitch', e, st);
      if (!mounted || gen != _userRequestGen) return;
      setState(() {
        _user = null;
        _loadingUser = false;
        _mergedMemo.invalidate();
      });
    }
  }

  List<EchoRegionSeriesPoint> _merged() {
    final durMs = widget.selectedRecordingDurationMs;
    return _mergedMemo.resolve(
      reference: _reference,
      user: _user,
      referenceDurationSec: widget.endSec - widget.startSec,
      userDurationSec: durMs == null ? 0 : durMs / 1000.0,
    );
  }

  void _toggleExpanded() {
    if (widget.onToggleExpanded != null) {
      widget.onToggleExpanded!();
      return;
    }
    ref.read(echoPracticeSessionProvider.notifier).togglePitchContour();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      echoPracticeSessionProvider.select((s) => s.pitchContourVisible),
      (prev, next) {
        if (widget.expanded == null && prev != true && next) {
          unawaited(_syncExpandLoads());
        }
      },
    );

    final bool effectiveExpanded =
        widget.expanded ??
        ref.watch(
          echoPracticeSessionProvider.select((s) => s.pitchContourVisible),
        );

    final l10n = AppLocalizations.of(context)!;
    final pitchTooltip = hotkeyTooltipLabel(
      ref,
      'player.togglePitchContour',
      l10n.pitchContourTitle,
    );
    final scheme = Theme.of(context).colorScheme;
    final tok = EnjoyThemeTokens.of(context);
    final refColor = tok.original.withValues(alpha: 0.35);
    final userColor = tok.you;

    final merged = _merged();
    final refDur = widget.endSec - widget.startSec;
    final chartHeight =
        widget.height ?? TranscriptLensMetrics.of(context).pitchHeight;
    double? progress;
    final rel = widget.currentTimeRelativeSec;
    if (rel != null && refDur > 0) {
      progress = (rel / refDur).clamp(0.0, 1.0);
    }

    final body = effectiveExpanded
        ? [
            if (_loading) ...[
              PitchContourChartSkeleton(height: chartHeight),
              const SizedBox(height: 8),
              Text(
                l10n.pitchContourAnalyzing,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: tok.ink2),
              ),
            ] else if (_error != null)
              Text(
                l10n.pitchContourError,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: tok.danger),
              )
            else ...[
              PitchContourChartCard(
                points: merged,
                referenceColor: refColor,
                userColor: userColor,
                visibility: _vis,
                chartHeight: chartHeight,
                durationSec: refDur,
                emptyLabel: l10n.pitchContourEmpty,
                progress: progress,
                progressListenable:
                    widget.currentTimeRelativeSecListenable != null
                    ? _progressNotifier
                    : null,
                hasReference: _reference != null,
              ),
              if (_loadingUser) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LoadingIcon(size: 13, strokeWidth: 1.8, color: tok.you),
                    const SizedBox(width: 6),
                    Text(
                      l10n.pitchContourAnalyzing,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(fontSize: 11.5, color: tok.youInk),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  PitchContourLegendToggle(
                    label: l10n.pitchContourReference,
                    swatch: PitchContourLegendSwatch.band(tok.original),
                    selected: _vis.showReference,
                    onTap: () => setState(() {
                      _vis = _vis.copyWith(showReference: !_vis.showReference);
                    }),
                  ),
                  PitchContourLegendToggle(
                    label: l10n.pitchContourUser,
                    swatch: PitchContourLegendSwatch.line(tok.you),
                    selected: _vis.showUser,
                    onTap: () => setState(() {
                      _vis = _vis.copyWith(showUser: !_vis.showUser);
                    }),
                  ),
                  PitchContourLegendToggle(
                    label: l10n.pitchContourWaveform,
                    swatch: PitchContourLegendSwatch.envelope(tok.original),
                    selected: _vis.showWaveform,
                    onTap: () => setState(() {
                      _vis = _vis.copyWith(showWaveform: !_vis.showWaveform);
                    }),
                  ),
                ],
              ),
            ],
          ]
        : <Widget>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader)
          Tooltip(
            message: pitchTooltip,
            child: EnjoyPressable(
              onTap: _toggleExpanded,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      effectiveExpanded
                          ? EnjoyIcons.chevronUp
                          : EnjoyIcons.chevronDown,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.pitchContourTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ...body,
      ],
    );
  }
}
