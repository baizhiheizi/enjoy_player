/// Shared assessment result body widget — owns selection, take / clip
/// playback, karaoke highlight, and the audio mutex with the
/// pronounce-playback controller.
///
/// Both the wide [AssessmentResultDialog] and the narrow [AssessmentResultSheet]
/// mount this widget as their content so playback state and lifecycle are
/// owned in exactly one place.
///
/// Renamed from the legacy `_AssessmentResultBody` because the widget is now
/// imported across library boundaries.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'dart:async';
import 'dart:io';

import 'package:azure_speech/azure_speech.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/shadow_reading/domain/assessment_word_timing.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

import 'assessment_score_indicators.dart';
import 'assessment_word_chips.dart';
import 'selected_word_panel.dart';

final _log = logNamed('assessmentResult');

enum _TakePlayMode { idle, fullTake, wordClip }

class AssessmentResultBody extends ConsumerStatefulWidget {
  const AssessmentResultBody({
    required this.nBest,
    required this.localeTag,
    required this.recordingPath,
    required this.layoutCompact,
    this.initialSelectedWord,
    this.initialSelectedWordIndex,
    super.key,
  });

  final AzureNBestResult nBest;
  final String localeTag;
  final String? recordingPath;

  /// When `true`, the overall score ring stacks above the score bars
  /// (used by the narrow modal sheet); when `false`, ring and bars are
  /// laid out side-by-side (used by the wide Material dialog).
  final bool layoutCompact;

  /// Optional word text to pre-select in the per-word breakdown on open.
  final String? initialSelectedWord;

  /// Optional 0-based index into `nBest.words` to pre-select on open.
  final int? initialSelectedWordIndex;

  @override
  ConsumerState<AssessmentResultBody> createState() =>
      _AssessmentResultBodyState();
}

final RegExp _initialWordStripPattern = RegExp(r'[^\p{L}\p{N}]', unicode: true);

class _AssessmentResultBodyState extends ConsumerState<AssessmentResultBody> {
  AzureWordAssessment? _selected;
  PronouncePlaybackController? _pronounce;
  RecordingPreviewPlayback? _preview;
  _TakePlayMode _mode = _TakePlayMode.idle;
  final ValueNotifier<int?> _karaokeWordIndex = ValueNotifier<int?>(null);
  bool _recordingPlayable = false;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;

  @override
  void initState() {
    super.initState();
    final path = widget.recordingPath?.trim();
    if (path != null && path.isNotEmpty) {
      unawaited(_probeRecordingPlayable(path));
    }
    final idx = widget.initialSelectedWordIndex;
    if (idx != null && idx >= 0 && idx < widget.nBest.words.length) {
      _selected = widget.nBest.words[idx];
      return;
    }
    final target = widget.initialSelectedWord
        ?.toLowerCase()
        .replaceAll(_initialWordStripPattern, '')
        .trim();
    if (target != null && target.isNotEmpty) {
      for (final word in widget.nBest.words) {
        final normalized = word.word.toLowerCase().replaceAll(
          _initialWordStripPattern,
          '',
        );
        if (normalized == target) {
          _selected = word;
          break;
        }
      }
    }
  }

  @override
  void didUpdateWidget(AssessmentResultBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recordingPath != widget.recordingPath) {
      final path = widget.recordingPath?.trim();
      if (path == null || path.isEmpty) {
        _recordingPlayable = false;
      } else {
        _recordingPlayable = false;
        unawaited(_probeRecordingPlayable(path));
      }
    }
  }

  Future<void> _probeRecordingPlayable(String path) async {
    final exists = await File(path).exists();
    if (!mounted || widget.recordingPath?.trim() != path) return;
    if (exists != _recordingPlayable) {
      setState(() => _recordingPlayable = exists);
    }
  }

  @override
  void dispose() {
    _karaokeWordIndex.dispose();
    unawaited(_positionSub?.cancel() ?? Future<void>.value());
    unawaited(_playingSub?.cancel() ?? Future<void>.value());
    _positionSub = null;
    _playingSub = null;
    final preview = _preview;
    if (preview != null) {
      unawaited(
        preview.stop().catchError((Object e, StackTrace st) {
          _log.fine('preview stop on dispose failed', e, st);
        }),
      );
    }
    final pronounce = _pronounce;
    if (pronounce != null) {
      unawaited(
        pronounce.stop().catchError((Object e, StackTrace st) {
          _log.fine('pronounce stop on dispose failed', e, st);
        }),
      );
    }
    super.dispose();
  }

  Future<void> _cancelPreviewSubs() async {
    await _positionSub?.cancel();
    _positionSub = null;
    await _playingSub?.cancel();
    _playingSub = null;
  }

  void _stopPronounce() {
    try {
      final ctrl = ref.read(pronouncePlaybackControllerProvider.notifier);
      _pronounce = ctrl;
      unawaited(
        ctrl.stop().catchError((Object e, StackTrace st) {
          _log.fine('pronounce stop failed', e, st);
        }),
      );
    } on Object catch (e, st) {
      _log.fine('pronounce stop skipped', e, st);
    }
  }

  Future<void> _stopPreviewPlayback({bool clearKaraoke = true}) async {
    await _cancelPreviewSubs();
    final preview = _preview;
    if (preview != null) {
      try {
        await preview.stop();
      } on Object catch (e, st) {
        _log.warning('preview stop failed', e, st);
      }
    }
    if (!mounted) return;
    if (clearKaraoke) _karaokeWordIndex.value = null;
    setState(() {
      _mode = _TakePlayMode.idle;
    });
  }

  void _listenPlayingEnded(RecordingPreviewPlayback preview) {
    unawaited(_playingSub?.cancel());
    _playingSub = preview.playing.listen((playing) {
      if (!mounted) return;
      if (!playing && _mode != _TakePlayMode.idle) {
        _karaokeWordIndex.value = null;
        setState(() {
          _mode = _TakePlayMode.idle;
        });
        unawaited(_cancelPreviewSubs());
      }
    });
  }

  Future<void> _toggleFullTake() async {
    final path = widget.recordingPath?.trim();
    final preview = _preview;
    if (path == null ||
        path.isEmpty ||
        !_recordingPlayable ||
        preview == null) {
      return;
    }

    if (_mode == _TakePlayMode.fullTake) {
      await _stopPreviewPlayback();
      return;
    }

    _stopPronounce();
    await _cancelPreviewSubs();
    try {
      await preview.play(path);
    } on Object catch (e, st) {
      _log.warning('full take play failed', e, st);
      final playable = await File(path).exists();
      if (!mounted) return;
      _karaokeWordIndex.value = null;
      setState(() {
        _mode = _TakePlayMode.idle;
        _recordingPlayable = playable;
      });
      return;
    }
    if (!mounted) return;
    _karaokeWordIndex.value = activeWordIndex(widget.nBest.words, 0);
    setState(() {
      _mode = _TakePlayMode.fullTake;
    });
    _positionSub = preview.position.listen((pos) {
      if (!mounted || _mode != _TakePlayMode.fullTake) return;
      final next = activeWordIndex(widget.nBest.words, pos.inMilliseconds);
      if (next != _karaokeWordIndex.value) {
        _karaokeWordIndex.value = next;
      }
    });
    _listenPlayingEnded(preview);
  }

  Future<void> _toggleWordClip(AzureWordAssessment word) async {
    final path = widget.recordingPath?.trim();
    final bounds = wordClipBounds(word);
    final preview = _preview;
    if (path == null ||
        path.isEmpty ||
        !_recordingPlayable ||
        bounds == null ||
        preview == null) {
      return;
    }

    if (_mode == _TakePlayMode.wordClip) {
      await _stopPreviewPlayback();
      return;
    }

    _stopPronounce();
    await _cancelPreviewSubs();
    try {
      await preview.playClip(path, bounds.start, bounds.end);
    } on Object catch (e, st) {
      _log.warning('word clip play failed', e, st);
      if (!mounted) return;
      _karaokeWordIndex.value = null;
      setState(() {
        _mode = _TakePlayMode.idle;
      });
      return;
    }
    if (!mounted) return;
    _karaokeWordIndex.value = null;
    setState(() {
      _mode = _TakePlayMode.wordClip;
    });
    _listenPlayingEnded(preview);
  }

  void _onToggleWord(AzureWordAssessment w) {
    _stopPronounce();
    final preview = _preview;
    if (preview != null) {
      unawaited(
        preview.stop().catchError((Object e, StackTrace st) {
          _log.fine('preview stop on chip select failed', e, st);
        }),
      );
    }
    unawaited(_cancelPreviewSubs());
    _karaokeWordIndex.value = null;
    setState(() {
      _mode = _TakePlayMode.idle;
      _selected = identical(_selected, w) ? null : w;
    });
  }

  @override
  Widget build(BuildContext context) {
    _pronounce ??= ref.read(pronouncePlaybackControllerProvider.notifier);
    _preview ??= ref.read(recordingPreviewPlayerProvider);
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final scores = widget.nBest.pronunciationAssessment;
    final words = widget.nBest.words;

    final overall = scores.pronScore.round();
    final accuracy = scores.accuracyScore.round();
    final completeness = scores.completenessScore.round();
    final fluency = scores.fluencyScore.round();
    final prosody = scores.prosodyScore?.round();

    final takePlaying = _mode == _TakePlayMode.fullTake;
    final takeTooltip = !_recordingPlayable
        ? l10n.assessmentRecordingUnavailable
        : takePlaying
        ? l10n.assessmentStopMyRecording
        : l10n.assessmentPlayMyRecording;

    final scoreBars = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScoreBar(
          label: l10n.assessmentAccuracy,
          value: accuracy,
          scheme: scheme,
        ),
        const SizedBox(height: 12),
        ScoreBar(
          label: l10n.assessmentCompleteness,
          value: completeness,
          scheme: scheme,
        ),
        const SizedBox(height: 12),
        ScoreBar(label: l10n.assessmentFluency, value: fluency, scheme: scheme),
        if (prosody != null) ...[
          const SizedBox(height: 12),
          ScoreBar(
            label: l10n.assessmentProsody,
            value: prosody,
            scheme: scheme,
          ),
        ],
      ],
    );

    final takeControl = Tooltip(
      message: takeTooltip,
      child: EnjoyButton.secondary(
        size: EnjoyButtonSize.small,
        icon: takePlaying ? EnjoyIcons.stop : EnjoyIcons.play,
        onPressed: _recordingPlayable
            ? () => unawaited(_toggleFullTake())
            : null,
        child: Text(
          takePlaying
              ? l10n.assessmentStopMyRecording
              : l10n.assessmentPlayMyRecording,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.layoutCompact) ...[
          Center(
            child: OverallScoreRing(
              score: overall,
              label: l10n.assessmentOverallScore,
              scheme: scheme,
              tt: tt,
              trailing: takeControl,
            ),
          ),
          const SizedBox(height: 24),
          scoreBars,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OverallScoreRing(
                score: overall,
                label: l10n.assessmentOverallScore,
                scheme: scheme,
                tt: tt,
                trailing: takeControl,
              ),
              const SizedBox(width: 24),
              Expanded(child: scoreBars),
            ],
          ),
        const SizedBox(height: 28),
        Text(
          l10n.assessmentPronunciationAnalysis,
          style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        const AssessmentWordLegend(),
        const SizedBox(height: 12),
        ValueListenableBuilder<int?>(
          valueListenable: _karaokeWordIndex,
          builder: (context, karaokeWordIndex, _) => Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < words.length; i++)
                WordChip(
                  word: words[i],
                  selected: identical(_selected, words[i]),
                  karaokeCurrent: karaokeWordIndex == i,
                  scheme: scheme,
                  onTap: () => _onToggleWord(words[i]),
                ),
            ],
          ),
        ),
        if (_selected != null) ...[
          const SizedBox(height: 16),
          SelectedWordPanel(
            word: _selected!,
            localeTag: widget.localeTag,
            l10n: l10n,
            scheme: scheme,
            tt: tt,
            recordingPlayable: _recordingPlayable,
            clipPlaying: _mode == _TakePlayMode.wordClip,
            onToggleClip: () => unawaited(_toggleWordClip(_selected!)),
            beforeModelPronounce: () => _stopPreviewPlayback(),
          ),
        ],
      ],
    );
  }
}
