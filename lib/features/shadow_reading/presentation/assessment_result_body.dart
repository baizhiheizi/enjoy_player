/// Shared assessment result body widget — owns selection, take / clip
/// playback, karaoke highlight, and the audio mutex with the
/// pronounce-playback controller.
///
/// Both the wide [AssessmentResultDialog] and the narrow [AssessmentResultSheet]
/// mount this widget as their content so playback state and lifecycle are
/// owned in exactly one place.
library;

import 'dart:async';

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_playback_controller.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_score_summary.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/assessment_word_chips.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/selected_word_panel.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

  late final AssessmentPlaybackController _playback =
      AssessmentPlaybackController(
        isMounted: () => mounted,
        onStateChanged: () => setState(() {}),
        currentRecordingPath: () => widget.recordingPath,
      );

  @override
  void initState() {
    super.initState();
    _playback.handleRecordingPathChanged(widget.recordingPath);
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
      _playback.handleRecordingPathChanged(widget.recordingPath);
    }
  }

  @override
  void dispose() {
    _playback.dispose();
    super.dispose();
  }

  PronouncePlaybackController _readPronounce() =>
      ref.read(pronouncePlaybackControllerProvider.notifier);

  void _onToggleWord(AzureWordAssessment w) {
    _playback.stopForWordSelect(_readPronounce);
    setState(() {
      _selected = identical(_selected, w) ? null : w;
    });
  }

  @override
  Widget build(BuildContext context) {
    _playback.attachServices(
      pronounce: ref.read(pronouncePlaybackControllerProvider.notifier),
      preview: ref.read(recordingPreviewPlayerProvider),
    );
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final scores = widget.nBest.pronunciationAssessment;
    final words = widget.nBest.words;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AssessmentScoreSummary(
          overall: scores.pronScore.round(),
          accuracy: scores.accuracyScore.round(),
          completeness: scores.completenessScore.round(),
          fluency: scores.fluencyScore.round(),
          prosody: scores.prosodyScore?.round(),
          layoutCompact: widget.layoutCompact,
          recordingPlayable: _playback.recordingPlayable,
          takePlaying: _playback.mode == AssessmentTakePlayMode.fullTake,
          onToggleFullTake: () => unawaited(
            _playback.toggleFullTake(
              words: words,
              readPronounce: _readPronounce,
            ),
          ),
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
          valueListenable: _playback.karaokeWordIndex,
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
            recordingPlayable: _playback.recordingPlayable,
            clipPlaying: _playback.mode == AssessmentTakePlayMode.wordClip,
            onToggleClip: () => unawaited(
              _playback.toggleWordClip(
                word: _selected!,
                readPronounce: _readPronounce,
              ),
            ),
            beforeModelPronounce: () => _playback.stopPreviewPlayback(),
          ),
        ],
      ],
    );
  }
}
