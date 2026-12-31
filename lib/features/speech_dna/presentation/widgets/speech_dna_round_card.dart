/// Active or just-completed pronunciation checkup round card.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/presentation/section_label.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_pill_badge.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_text_highlight.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_audio_button.dart';
import 'package:enjoy_player/features/speech_dna/presentation/widgets/speech_dna_score_format.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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

  @override
  void didUpdateWidget(SpeechDnaRoundCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.round.id != widget.round.id) {
      _scoreController.clear();
    }
  }

  @override
  void dispose() {
    _scoreController.dispose();
    super.dispose();
  }

  void _submitRetest() {
    final raw = _scoreController.text.trim();
    final parsed = raw.isEmpty ? null : num.tryParse(raw)?.clamp(0, 100);
    widget.onCompleteRetest(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final round = widget.round;

    return EnjoyCard(
      key: const ValueKey<String>('speech-dna-round-card'),
      child: Padding(
        padding: const EdgeInsets.all(22),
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
                if (round.isCompleted)
                  EnjoyPillBadge(
                    label: l10n.speechDnaRoundCompletedLabel,
                    emphasized: true,
                  )
                else if (round.drills.isNotEmpty)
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
              _RetestSection(
                round: round,
                sentence: sentence,
                scoreController: _scoreController,
                submittingRetest: widget.submittingRetest,
                savingToCraft: widget.savingToCraftSentence == sentence,
                savedToCraft: widget.savedCraftSentences.contains(sentence),
                onCompleteRetest: _submitRetest,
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
              Text(
                l10n.speechDnaDrillNumber(displayNumber),
                style: enjoyMonoStyle(
                  context,
                  size: 11.5,
                  weight: FontWeight.w600,
                  color: drill.completed ? t.youInk : t.ink3,
                ),
              ),
              const Spacer(),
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
                EnjoyButton.ghost(
                  key: ValueKey<String>(
                    'speech-dna-drill-toggle-${drill.index}',
                  ),
                  size: EnjoyButtonSize.small,
                  icon: busy
                      ? null
                      : (drill.completed
                            ? EnjoyIcons.checkCircleFill
                            : EnjoyIcons.checkCircle),
                  onPressed: busy ? null : onToggle,
                  child: busy
                      ? const LoadingIcon(size: 14, strokeWidth: 2)
                      : Text(
                          drill.completed
                              ? l10n.speechDnaDrillDone
                              : l10n.speechDnaDrillMarkDone,
                        ),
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
                        backgroundColor: t.originalSoft,
                        color: t.originalInk,
                        fontWeight: FontWeight.w600,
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

class _RetestSection extends StatelessWidget {
  const _RetestSection({
    required this.round,
    required this.sentence,
    required this.scoreController,
    required this.submittingRetest,
    required this.savingToCraft,
    required this.savedToCraft,
    required this.onCompleteRetest,
    required this.onSaveToCraft,
  });

  final SpeechDnaRound round;
  final String sentence;
  final TextEditingController scoreController;
  final bool submittingRetest;
  final bool savingToCraft;
  final bool savedToCraft;
  final VoidCallback onCompleteRetest;
  final VoidCallback onSaveToCraft;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final delta = round.effectiveDelta;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SectionLabel(icon: EnjoyIcons.speak, text: l10n.speechDnaRetestHeading),
        if (!round.isCompleted) ...[
          const SizedBox(height: 6),
          Text(
            l10n.speechDnaRetestHint,
            style: tt.bodySmall?.copyWith(color: t.ink2),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          sentence,
          style: enjoyDisplayStyle(
            context,
            size: 20,
            color: t.ink,
            height: 1.35,
          ),
        ),
        if (round.isCompleted) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${l10n.speechDnaBeforeLabel} ${formatSpeechDnaScore(round.baselineScore)}',
                style: enjoyMonoStyle(context, size: 13, color: t.ink2),
              ),
              Text(
                '${l10n.speechDnaAfterLabel} ${formatSpeechDnaScore(round.retestScore)}',
                style: enjoyMonoStyle(
                  context,
                  size: 13,
                  weight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
              if (delta != null)
                EnjoyPillBadge(
                  label: formatSpeechDnaDelta(delta),
                  emphasized: delta > 0,
                ),
            ],
          ),
          if (round.baselineRecordingUrl != null ||
              round.retestRecordingUrl != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (round.baselineRecordingUrl case final baselineUrl?)
                  SpeechDnaAudioButton(
                    url: baselineUrl,
                    label: l10n.speechDnaBeforeLabel,
                  ),
                if (round.retestRecordingUrl case final retestUrl?)
                  SpeechDnaAudioButton(
                    url: retestUrl,
                    label: l10n.speechDnaAfterLabel,
                  ),
              ],
            ),
          ],
        ] else ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 132,
                child: TextField(
                  key: const ValueKey<String>('speech-dna-retest-score'),
                  controller: scoreController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    labelText: l10n.speechDnaRetestScoreLabel,
                    hintText: l10n.speechDnaRetestScoreHint,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              EnjoyButton.primary(
                key: const ValueKey<String>('speech-dna-complete-retest'),
                onPressed: submittingRetest ? null : onCompleteRetest,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (submittingRetest) ...[
                      const LoadingIcon(size: 16, strokeWidth: 2),
                      const SizedBox(width: 8),
                    ],
                    Text(l10n.speechDnaRetestFinishAction),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        EnjoyButton.ghost(
          key: const ValueKey<String>('speech-dna-save-to-craft'),
          size: EnjoyButtonSize.small,
          icon: savingToCraft
              ? null
              : (savedToCraft
                    ? EnjoyIcons.checkCircleFill
                    : EnjoyIcons.sparkle),
          onPressed: savingToCraft || savedToCraft ? null : onSaveToCraft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (savingToCraft) ...[
                const LoadingIcon(size: 14, strokeWidth: 2),
                const SizedBox(width: 6),
              ],
              Text(
                savedToCraft
                    ? l10n.speechDnaSavedToCraft
                    : l10n.speechDnaSaveToCraftAction,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
