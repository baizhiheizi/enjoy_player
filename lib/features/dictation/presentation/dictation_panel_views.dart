part of 'dictation_panel.dart';

String _dictationErrorText(AppLocalizations? l10n, DictationError error) =>
    switch (error) {
      DictationError.noSpeechDetected =>
        l10n?.playerDictationNoSpeechDetected ?? 'No speech detected',
      DictationError.transcriptionFailed =>
        l10n?.asrErrorProviderRetryable ??
            'Transcription failed. Please try again.',
      DictationError.saveFailed =>
        l10n?.errorGenericLoadFailed ??
            'Something went wrong. Please try again.',
    };

(Color fg, Color bg) _dictationAccuracyColors(
  EnjoyThemeTokens t,
  int accuracy,
) {
  if (accuracy >= 80) return (t.scoreGood, t.scoreGoodContainer);
  if (accuracy >= 60) return (t.scoreWarn, t.scoreWarnContainer);
  return (t.danger, t.scoreBadContainer);
}

class _DictationVoiceView extends StatelessWidget {
  const _DictationVoiceView({
    required this.state,
    required this.onRetryTranscription,
    required this.onRecordToggle,
  });

  final DictationSessionState state;
  final VoidCallback onRetryTranscription;
  final VoidCallback onRecordToggle;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final isTranscribing =
        state.status == DictationAttemptStatus.transcribingVoice;
    final error = state.error;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isTranscribing)
            Row(
              children: [
                LoadingIcon(size: 16, strokeWidth: 2, color: t.youInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n?.playerDictationCheckingVoice ??
                        'Transcribing speech...',
                    style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink2),
                  ),
                ),
              ],
            )
          else if (error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _dictationErrorText(l10n, error),
                  style: tt.bodySmall?.copyWith(fontSize: 13, color: t.danger),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    EnjoyButton.secondary(
                      size: EnjoyButtonSize.small,
                      onPressed: onRetryTranscription,
                      child: Text(
                        l10n?.playerDictationRetryTranscription ??
                            'Retry transcription',
                      ),
                    ),
                    EnjoyButton.secondary(
                      size: EnjoyButtonSize.small,
                      onPressed: onRecordToggle,
                      icon: EnjoyIcons.mic,
                      child: Text(
                        l10n?.playerDictationRecordAgain ?? 'Record again',
                      ),
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(EnjoyIcons.mic, size: 15, color: t.youInk),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isDesktop
                        ? l10n?.playerDictationVoiceHintHotkey ?? 'Listen and retell by voice. Tap Record or press R when ready.'
                        : l10n?.playerDictationVoiceHint ?? 'Listen and retell by voice. Tap Record when ready.',
                    style: tt.bodySmall?.copyWith(
                      fontSize: 13,
                      height: 1.4,
                      color: t.ink2,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DictationTextView extends StatelessWidget {
  const _DictationTextView({
    required this.textDraft,
    required this.totalWordCount,
    required this.textEditingController,
    required this.textFocusNode,
    required this.keyboardOpen,
    required this.onChanged,
    required this.onCheckAnswer,
  });

  final String textDraft;
  final int totalWordCount;
  final TextEditingController textEditingController;
  final FocusNode textFocusNode;
  final bool keyboardOpen;
  final ValueChanged<String> onChanged;
  final VoidCallback onCheckAnswer;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final typedCount = countDictationWords(textDraft);

    return ListenableBuilder(
      listenable: textFocusNode,
      builder: (context, child) {
        final focused = textFocusNode.hasFocus;
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: BorderSide(
                color: focused ? t.you : t.line,
                width: focused ? 1.5 : 1,
              ),
            ),
          ),
          child: child,
        );
      },
      child: Padding(
        padding: EdgeInsets.all(keyboardOpen ? 8 : 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: textEditingController,
              focusNode: textFocusNode,
              onChanged: onChanged,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (textDraft.trim().isNotEmpty) onCheckAnswer();
              },
              maxLines: keyboardOpen ? 2 : 3,
              minLines: keyboardOpen ? 1 : 2,
              decoration: InputDecoration(
                hintText:
                    l10n?.playerDictationTextPlaceholder ??
                    'Type what you hear...',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                filled: false,
                isDense: true,
              ),
            ),
            SizedBox(height: keyboardOpen ? 6 : 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n?.playerDictationWordCountProgress(
                          typedCount,
                          totalWordCount,
                        ) ??
                        '$typedCount of about $totalWordCount words',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(fontSize: 12, color: t.ink3),
                  ),
                ),
                const SizedBox(width: 8),
                EnjoyButton.brand(
                  size: EnjoyButtonSize.small,
                  onPressed: textDraft.trim().isNotEmpty ? onCheckAnswer : null,
                  child: Text(
                    l10n?.playerDictationCheckAnswer ?? 'Check answer',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DictationCheckedSummary extends StatelessWidget {
  const _DictationCheckedSummary({
    required this.diff,
    required this.onTryAgain,
    required this.onNextLine,
  });

  final DictationDiffResult? diff;
  final VoidCallback onTryAgain;
  final VoidCallback onNextLine;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final accuracy = diff?.accuracy ?? 0;
    final correct = diff?.correctWords ?? 0;
    final missed = diff?.missedWords ?? 0;
    final extra = diff?.extraWords ?? 0;
    final (accFg, accBg) = _dictationAccuracyColors(t, accuracy);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: ShapeDecoration(
                  color: accBg,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    side: BorderSide(color: accFg.withValues(alpha: 0.3)),
                  ),
                ),
                child: Text(
                  '$accuracy%',
                  style: enjoyMonoStyle(
                    context,
                    size: 17,
                    weight: FontWeight.w600,
                    color: accFg,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      l10n?.playerDictationStatsCorrect(correct) ??
                          '$correct correct',
                      style: tt.bodySmall?.copyWith(
                        fontSize: 13,
                        color: t.scoreGood,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      l10n?.playerDictationStatsMissed(missed) ??
                          '$missed missed',
                      style: tt.bodySmall?.copyWith(
                        fontSize: 13,
                        color: t.danger,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      l10n?.playerDictationStatsExtra(extra) ?? '$extra extra',
                      style: tt.bodySmall?.copyWith(
                        fontSize: 13,
                        color: t.scoreWarn,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              EnjoyButton.secondary(
                onPressed: onTryAgain,
                child: Text(l10n?.playerDictationTryAgain ?? 'Try again'),
              ),
              EnjoyButton.brand(
                onPressed: onNextLine,
                child: Text(l10n?.playerDictationNextLine ?? 'Next line'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
