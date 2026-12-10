import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

final RegExp _annotatedTokenPattern = RegExp(r"([A-Za-z']+|\S+|\s+)");

final RegExp _wordCharacterStripPattern = RegExp(r'[^\w]');

class CraftEntryCard extends StatelessWidget {
  const CraftEntryCard({
    super.key,
    required this.entry,
    required this.isPlaying,
    required this.playingSpeed,
    required this.isLoadingAudio,
    required this.isRecordingEcho,
    required this.isAssessingEcho,
    required this.isDailyEchoFocused,
    required this.isFocused,
    required this.isPlayingTake,
    this.streamingStatus,
    this.miniEchoFeedback,
    this.playTooltip,
    this.recordTooltip,
    this.replayTooltip,
    this.assessmentTooltip,
    required this.onPlay,
    required this.onPlaySlow,
    required this.onSelectVariant,
    required this.onToggleMiniEcho,
    required this.onToggleTakePlayback,
    required this.onViewAssessment,
    required this.onFocus,
    required this.onSaveChunk,
    required this.onEditSource,
    required this.onDelete,
  });

  final CraftEntryModel entry;
  final bool isPlaying;
  final double playingSpeed;
  final bool isLoadingAudio;
  final bool isRecordingEcho;
  final bool isAssessingEcho;
  final bool isDailyEchoFocused;
  final bool isFocused;
  final bool isPlayingTake;
  final String? streamingStatus;
  final CraftMiniEchoFeedback? miniEchoFeedback;
  final String? playTooltip;
  final String? recordTooltip;
  final String? replayTooltip;
  final String? assessmentTooltip;
  final VoidCallback onPlay;
  final VoidCallback onPlaySlow;
  final ValueChanged<CraftVariant> onSelectVariant;
  final VoidCallback onToggleMiniEcho;
  final VoidCallback onToggleTakePlayback;
  final VoidCallback onViewAssessment;
  final VoidCallback onFocus;
  final Future<bool> Function(CraftHighlight highlight) onSaveChunk;
  final Future<bool> Function(String newSourceText) onEditSource;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final activeText = entry.activeText;
    final showSlow = isPlaying && (playingSpeed - 0.85).abs() < 0.01;
    final showNormal = isPlaying && !showSlow;
    final highlighted = isFocused || isDailyEchoFocused;
    final hasTake =
        (entry.lastTakePath != null && entry.lastTakePath!.isNotEmpty) ||
        (miniEchoFeedback?.takePath != null &&
            miniEchoFeedback!.takePath!.isNotEmpty);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onFocus,
      child: EnjoyCard(
        elevated: highlighted,
        radius: t.radiusCard,
        color: highlighted ? t.brandSoft.withValues(alpha: 0.25) : null,
        padding: EdgeInsets.all(t.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  entry.inputKind == CraftInputKind.voice
                      ? EnjoyIcons.mic
                      : EnjoyIcons.edit,
                  size: 14,
                  color: t.ink3,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    entry.sourceText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(color: t.ink3),
                  ),
                ),
                if (!entry.isStreaming) ...[
                  EnjoyIconButton(
                    icon: EnjoyIcons.pencil,
                    tooltip: l10n.craftEditSourceTitle,
                    size: 28,
                    onPressed: () => unawaited(_showEditSourceDialog(context)),
                  ),
                  EnjoyIconButton(
                    icon: EnjoyIcons.delete,
                    tooltip: l10n.craftDeleteAction,
                    size: 28,
                    variant: EnjoyButtonVariant.ghost,
                    onPressed: onDelete,
                  ),
                ],
              ],
            ),
            if (entry.inputMode == CraftInputMode.l2Polish &&
                activeText.isNotEmpty) ...[
              SizedBox(height: t.space8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: t.brandSoft.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(t.radiusSm),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.craftUpgradeDiffLabel,
                      style: tt.labelSmall?.copyWith(
                        color: t.brandInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.sourceText,
                      style: tt.bodySmall?.copyWith(
                        color: t.ink3,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (activeText.isEmpty && entry.isStreaming)
              _StreamingPlaceholder(status: streamingStatus)
            else
              _AnnotatedExpressionText(
                text: activeText,
                feedback: miniEchoFeedback,
              ),
            if (!entry.isStreaming && activeText.isNotEmpty) ...[
              SizedBox(height: t.space12),
              Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                children: [
                  _VariantPill(
                    label: l10n.craftVariantNatural,
                    selected: entry.activeVariant == CraftVariant.natural,
                    onTap: () => onSelectVariant(CraftVariant.natural),
                  ),
                  if (entry.conciseText.isNotEmpty)
                    _VariantPill(
                      label: l10n.craftVariantConcise,
                      selected: entry.activeVariant == CraftVariant.concise,
                      onTap: () => onSelectVariant(CraftVariant.concise),
                    ),
                  if (entry.formalText.isNotEmpty)
                    _VariantPill(
                      label: l10n.craftVariantFormal,
                      selected: entry.activeVariant == CraftVariant.formal,
                      onTap: () => onSelectVariant(CraftVariant.formal),
                    ),
                ],
              ),
            ],
            if (entry.highlights.isNotEmpty) ...[
              SizedBox(height: t.space12),
              Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                children: [
                  for (final h in entry.highlights)
                    _HighlightChip(
                      highlight: h,
                      onTap: () async {
                        final saved = await onSaveChunk(h);
                        if (saved && context.mounted) {
                          AppNotice.success(
                            context,
                            l10n.craftChunkSaved(h.phrase),
                          );
                        }
                      },
                    ),
                ],
              ),
            ],
            if (entry.tip != null && entry.tip!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(EnjoyIcons.lightbulb, size: 15, color: t.ink3),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      entry.tip!,
                      style: tt.bodySmall?.copyWith(color: t.ink2, height: 1.4),
                    ),
                  ),
                ],
              ),
            ],
            if (!entry.isStreaming && activeText.isNotEmpty) ...[
              SizedBox(height: t.space12),
              Wrap(
                spacing: t.space8,
                runSpacing: t.space8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Tooltip(
                    message: playTooltip ?? '',
                    child: EnjoyButton.secondary(
                      size: EnjoyButtonSize.small,
                      icon: isLoadingAudio
                          ? EnjoyIcons.hourglass
                          : (showNormal ? EnjoyIcons.stop : EnjoyIcons.play),
                      onPressed: isLoadingAudio ? null : onPlay,
                      child: const Text('1.0×'),
                    ),
                  ),
                  EnjoyButton.secondary(
                    size: EnjoyButtonSize.small,
                    icon: showSlow ? EnjoyIcons.stop : EnjoyIcons.speed,
                    onPressed: isLoadingAudio ? null : onPlaySlow,
                    child: const Text('0.85×'),
                  ),
                  Tooltip(
                    message: recordTooltip ?? '',
                    child: EnjoyButton.tonal(
                      size: EnjoyButtonSize.small,
                      icon: isRecordingEcho
                          ? EnjoyIcons.stop
                          : (isAssessingEcho
                                ? EnjoyIcons.hourglass
                                : EnjoyIcons.mic),
                      onPressed: isAssessingEcho ? null : onToggleMiniEcho,
                      child: Text(
                        isRecordingEcho
                            ? l10n.craftCaptureStop
                            : l10n.craftMiniEchoTooltip,
                      ),
                    ),
                  ),
                  if (hasTake && miniEchoFeedback?.detail == null)
                    Tooltip(
                      message: assessmentTooltip ?? l10n.assessmentRun,
                      child: EnjoyButton.secondary(
                        size: EnjoyButtonSize.small,
                        icon: EnjoyIcons.sparkleFill,
                        onPressed: isAssessingEcho ? null : onViewAssessment,
                        child: Text(l10n.assessmentRun),
                      ),
                    ),
                  if (hasTake)
                    Tooltip(
                      message: replayTooltip ?? '',
                      child: EnjoyButton.secondary(
                        size: EnjoyButtonSize.small,
                        icon: isPlayingTake ? EnjoyIcons.stop : EnjoyIcons.play,
                        onPressed: onToggleTakePlayback,
                        child: Text(l10n.assessmentPlayMyRecording),
                      ),
                    ),
                  if (entry.bestPronunciationScore != null)
                    Tooltip(
                      message: assessmentTooltip ?? l10n.assessmentView,
                      child: EnjoyPressable(
                        onTap: onViewAssessment,
                        borderRadius: BorderRadius.circular(t.radiusFull),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: t.space8,
                            vertical: t.space4,
                          ),
                          decoration: BoxDecoration(
                            color: t.brandSoft,
                            borderRadius: BorderRadius.circular(t.radiusFull),
                          ),
                          child: Text(
                            '${entry.bestPronunciationScore!.round()}% · ×${entry.practiceCount}',
                            style: tt.labelSmall?.copyWith(
                              color: t.brandInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showEditSourceDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: entry.sourceText);
    try {
      final result = await showEnjoyDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.craftEditSourceTitle),
          content: TextField(
            controller: controller,
            maxLines: 3,
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                MaterialLocalizations.of(dialogContext).cancelButtonLabel,
              ),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (!meetsCraftMinTextLength(text)) return;
                Navigator.of(dialogContext).pop(text);
              },
              child: Text(
                MaterialLocalizations.of(dialogContext).okButtonLabel,
              ),
            ),
          ],
        ),
      );
      if (result != null && result != entry.sourceText) {
        await onEditSource(result);
      }
    } finally {
      controller.dispose();
    }
  }
}

class _StreamingPlaceholder extends StatelessWidget {
  const _StreamingPlaceholder({this.status});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final label = switch (status) {
      kCraftStreamStatusTranscribing => l10n.craftStreamingTranscribing,
      kCraftStreamStatusSynthesizing => l10n.craftStreamingSynthesizing,
      _ => l10n.craftStreamingRewriting,
    };
    return Row(
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: t.brandInk),
        ),
        SizedBox(width: t.space8),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: t.ink2),
        ),
      ],
    );
  }
}

class _AnnotatedExpressionText extends StatelessWidget {
  const _AnnotatedExpressionText({required this.text, this.feedback});

  final String text;
  final CraftMiniEchoFeedback? feedback;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final baseStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: t.ink,
      height: 1.45,
      fontWeight: FontWeight.w500,
    );
    final wordsMap = feedback?.wordScores;
    if (wordsMap == null || wordsMap.isEmpty) {
      return SelectableText(text, style: baseStyle);
    }

    final tokens = _annotatedTokenPattern.allMatches(text);
    final spans = <InlineSpan>[];
    for (final m in tokens) {
      final token = m.group(0)!;
      final raw = token.toLowerCase();
      final match =
          wordsMap[raw] ??
          wordsMap[raw.replaceAll(_wordCharacterStripPattern, '')];
      final flagged =
          match != null &&
          (match.accuracy < 75 ||
              match.errorType == 'Mispronunciation' ||
              match.errorType == 'Omission');
      spans.add(
        TextSpan(
          text: token,
          style: flagged
              ? baseStyle?.copyWith(
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.wavy,
                  decorationColor: t.brandInk,
                  decorationThickness: 2,
                )
              : baseStyle,
        ),
      );
    }
    return SelectableText.rich(TextSpan(children: spans));
  }
}

class _VariantPill extends StatelessWidget {
  const _VariantPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusFull),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? t.brandSoft : t.sunk,
          borderRadius: BorderRadius.circular(t.radiusFull),
          border: Border.all(color: selected ? t.brandInk : t.line),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? t.brandInk : t.ink2,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _HighlightChip extends StatelessWidget {
  const _HighlightChip({required this.highlight, required this.onTap});

  final CraftHighlight highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Tooltip(
      message: l10n.craftChunkSaveHint,
      child: EnjoyPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusSm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(t.radiusSm),
            border: Border.all(color: t.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EnjoyIcons.bookmarkAdd, size: 13, color: t.brandInk),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  highlight.note.isNotEmpty
                      ? '${highlight.phrase} · ${highlight.note}'
                      : highlight.phrase,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: t.ink,
                    fontWeight: FontWeight.w500,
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
