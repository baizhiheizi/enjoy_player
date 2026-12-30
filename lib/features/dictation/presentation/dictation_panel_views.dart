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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isDesktop
                ? l10n?.playerDictationVoiceHintHotkey ??
                      'Listen and retell by voice. Tap Record or press R when ready.'
                : l10n?.playerDictationVoiceHint ??
                      'Listen and retell by voice. Tap Record when ready.',
            style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink2),
          ),
          const SizedBox(height: 12),
          if (isTranscribing)
            Row(
              children: [
                const LoadingIcon(size: 16, strokeWidth: 2),
                const SizedBox(width: 8),
                Text(
                  l10n?.playerDictationCheckingVoice ??
                      'Transcribing speech...',
                  style: tt.bodySmall?.copyWith(fontSize: 13, color: t.ink2),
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
                const SizedBox(height: 8),
                Row(
                  children: [
                    EnjoyButton.secondary(
                      size: EnjoyButtonSize.small,
                      onPressed: onRetryTranscription,
                      child: Text(
                        l10n?.playerDictationRetryTranscription ??
                            'Retry transcription',
                      ),
                    ),
                    const SizedBox(width: 8),
                    EnjoyButton.brand(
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
            EnjoyButton.brand(
              onPressed: onRecordToggle,
              icon: EnjoyIcons.mic,
              child: Text(
                isDesktop
                    ? l10n?.playerDictationRecordRetellingHotkey ??
                          'Record retelling (R)'
                    : l10n?.playerDictationRecordRetelling ??
                          'Record retelling',
              ),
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
    required this.onChanged,
    required this.onCheckAnswer,
  });

  final String textDraft;
  final int totalWordCount;
  final TextEditingController textEditingController;
  final FocusNode textFocusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onCheckAnswer;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final typedCount = countDictationWords(textDraft);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: textEditingController,
            focusNode: textFocusNode,
            onChanged: onChanged,
            maxLines: 3,
            minLines: 2,
            decoration: InputDecoration(
              hintText:
                  l10n?.playerDictationTextPlaceholder ??
                  'Type what you hear...',
              border: InputBorder.none,
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n?.playerDictationWordCountProgress(
                      typedCount,
                      totalWordCount,
                    ) ??
                    '$typedCount of about $totalWordCount words',
                style: tt.labelSmall?.copyWith(fontSize: 12, color: t.ink3),
              ),
              EnjoyButton.brand(
                size: EnjoyButtonSize.small,
                onPressed: textDraft.trim().isNotEmpty ? onCheckAnswer : null,
                child: Text(l10n?.playerDictationCheckAnswer ?? 'Check answer'),
              ),
            ],
          ),
        ],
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.sunk,
        borderRadius: BorderRadius.circular(10),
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
                decoration: BoxDecoration(
                  color: accuracy >= 80 ? t.originalSoft : t.sunk,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: accuracy >= 80 ? t.original : t.line,
                  ),
                ),
                child: Text(
                  '$accuracy%',
                  style: tt.titleLarge?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: accuracy >= 80 ? t.originalInk : t.ink,
                  ),
                ),
              ),
              const SizedBox(width: 16),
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
                        color: t.originalInk,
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
                        color: t.youInk,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              EnjoyButton.secondary(
                onPressed: onTryAgain,
                child: Text(l10n?.playerDictationTryAgain ?? 'Try again'),
              ),
              const SizedBox(width: 8),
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
