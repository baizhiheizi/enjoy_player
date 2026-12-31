/// Active or just-completed pronunciation checkup round card.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_selection_controls.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_text_highlight.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_retest_section.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_score_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class SpeechDnaRoundCard extends StatefulWidget {
  const SpeechDnaRoundCard({
    required this.round,
    required this.updatingDrillIndex,
    required this.submittingRetest,
    required this.savingToCraftSentence,
    required this.savedCraftSentences,
    required this.onToggleDrill,
    required this.onCompleteRetest,
    required this.onSaveToCraft,
    super.key,
  });

  final SpeechDnaRound round;
  final int? updatingDrillIndex;
  final bool submittingRetest;
  final String? savingToCraftSentence;
  final Set<String> savedCraftSentences;
  final void Function(SpeechDnaDrill drill) onToggleDrill;
  final void Function(num? retestScore) onCompleteRetest;
  final void Function(String sentence) onSaveToCraft;

  @override
  State<SpeechDnaRoundCard> createState() => _SpeechDnaRoundCardState();
}

class _SpeechDnaRoundCardState extends State<SpeechDnaRoundCard> {
  final TextEditingController _scoreController = TextEditingController();
  String? _scoreError;

  @override
  void didUpdateWidget(SpeechDnaRoundCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.round.id != widget.round.id) {
      _scoreController.clear();
      _scoreError = null;
    }
  }

  @override
  void dispose() {
    _scoreController.dispose();
    super.dispose();
  }

  void _submitRetest(AppLocalizations l10n) {
    final raw = _scoreController.text.trim();
    if (raw.isEmpty) {
      if (_scoreError != null) setState(() => _scoreError = null);
      widget.onCompleteRetest(null);
      return;
    }
    final parsed = num.tryParse(raw);
    if (parsed == null || parsed < 0 || parsed > 100) {
      setState(() => _scoreError = l10n.speechDnaRetestScoreInvalid);
      return;
    }
    if (_scoreError != null) setState(() => _scoreError = null);
    widget.onCompleteRetest(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final compact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final round = widget.round;

    return EnjoyCard(
      key: const ValueKey<String>('speech-dna-round-card'),
      child: Padding(
        padding: EdgeInsets.all(compact ? t.space16 : 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: SectionLabel(
                    icon: EnjoyIcons.target,
                    text: l10n.speechDnaDrillsHeading,
                  ),
                ),
                if (round.isCompleted) ...[
                  SizedBox(width: t.space8),
                  EnjoyPillBadge(
                    label: l10n.speechDnaRoundCompletedLabel,
                    emphasized: true,
                  ),
                ] else if (round.drills.isNotEmpty) ...[
                  SizedBox(width: t.space8),
                  Text(
                    l10n.speechDnaDrillProgress(
                      round.completedDrillCount,
                      round.drills.length,
                    ),
                    style: enjoyMonoStyle(
                      context,
                      size: 12,
                      weight: FontWeight.w600,
                      color: t.ink3,
                    ),
                  ),
                ],
              ],
            ),
            if (round.drills.isNotEmpty) ...[
              const SizedBox(height: 14),
              for (var i = 0; i < round.drills.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _DrillTile(
                  displayNumber: i + 1,
                  drill: round.drills[i],
                  readOnly: round.isCompleted,
                  busy: widget.updatingDrillIndex == round.drills[i].index,
                  onToggle: () => widget.onToggleDrill(round.drills[i]),
                ),
              ],
            ],
            if (round.retestSentence case final sentence?) ...[
              const SizedBox(height: 22),
              Divider(height: 1, thickness: 1, color: t.line),
              const SizedBox(height: 20),
              SpeechDnaRetestSection(
                round: round,
                sentence: sentence,
                scoreController: _scoreController,
                scoreError: _scoreError,
                onScoreChanged: () {
                  if (_scoreError != null) setState(() => _scoreError = null);
                },
                submittingRetest: widget.submittingRetest,
                savingToCraft: widget.savingToCraftSentence == sentence,
                savedToCraft: widget.savedCraftSentences.contains(sentence),
                onCompleteRetest: () => _submitRetest(l10n),
                onSaveToCraft: () => widget.onSaveToCraft(sentence),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DrillTile extends StatelessWidget {
  const _DrillTile({
    required this.displayNumber,
    required this.drill,
    required this.readOnly,
    required this.busy,
    required this.onToggle,
  });

  final int displayNumber;
  final SpeechDnaDrill drill;
  final bool readOnly;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final segments = splitHighlightedText(drill.sentence, drill.targetWords);

    return Container(
      key: ValueKey<String>('speech-dna-drill-${drill.index}'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: drill.completed ? t.youSoft : t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusMd),
          side: BorderSide(color: drill.completed ? t.youLine : t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.speechDnaDrillNumber(displayNumber),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: drill.completed ? t.youInk : t.ink3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (drill.score != null) ...[
                Text(
                  formatSpeechDnaScore(drill.score),
                  style: enjoyMonoStyle(
                    context,
                    size: 12,
                    weight: FontWeight.w600,
                    color: t.ink2,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!readOnly)
                _DrillCompletionToggle(
                  key: ValueKey<String>(
                    'speech-dna-drill-toggle-${drill.index}',
                  ),
                  completed: drill.completed,
                  busy: busy,
                  label: drill.completed
                      ? l10n.speechDnaDrillDone
                      : l10n.speechDnaDrillMarkDone,
                  onToggle: onToggle,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: tt.bodyLarge?.copyWith(color: t.ink, height: 1.5),
              children: [
                for (final segment in segments)
                  if (segment.highlighted)
                    TextSpan(
                      text: segment.text,
                      style: tt.bodyLarge?.copyWith(
                        height: 1.5,
                        color: t.youInk,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                        decorationColor: t.youLine,
                        decorationThickness: 2,
                      ),
                    )
                  else
                    TextSpan(text: segment.text),
              ],
            ),
          ),
          if (drill.tip case final tip?) ...[
            const SizedBox(height: 8),
            Text(tip, style: tt.bodySmall?.copyWith(color: t.ink2)),
          ],
        ],
      ),
    );
  }
}

class _DrillCompletionToggle extends StatelessWidget {
  const _DrillCompletionToggle({
    required this.completed,
    required this.busy,
    required this.label,
    required this.onToggle,
    super.key,
  });

  final bool completed;
  final bool busy;
  final String label;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    if (busy) {
      return const SizedBox(
        height: 44,
        width: 44,
        child: Center(child: LoadingIcon(size: 16, strokeWidth: 2)),
      );
    }
    return Semantics(
      checked: completed,
      child: EnjoyPressable(
        onTap: () {
          Haptics.selection(context);
          onToggle();
        },
        borderRadius: BorderRadius.circular(t.radiusControl),
        semanticsLabel: label,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeFocus(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: EnjoyCheckbox(value: completed, onChanged: (_) {}),
                  ),
                ),
              ),
              ExcludeSemantics(
                child: Text(
                  label,
                  style: tt.labelMedium?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: completed ? t.youInk : t.ink2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
