import 'dart:async';

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_stream_session.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/data/subtitle/transcript_word_ipa.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_record_controls.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/score_level.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final RegExp _annotatedTokenPattern = RegExp(
  r"([\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*|\s+|[^\p{L}\p{N}\s]+)",
  unicode: true,
);

class CraftEntryCard extends StatefulWidget {
  const CraftEntryCard({
    super.key,
    required this.entry,
    required this.isPlaying,
    required this.playingSpeed,
    required this.isLoadingAudio,
    required this.isRecordingEcho,
    required this.isAssessingEcho,
    this.isEchoBusy = false,
    required this.isDailyEchoFocused,
    required this.isFocused,
    required this.isPlayingTake,
    this.isWide = false,
    this.showIpa = true,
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
    this.onCancelMiniEcho,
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
  final bool isEchoBusy;
  final bool isDailyEchoFocused;
  final bool isFocused;
  final bool isPlayingTake;
  final bool isWide;
  final bool showIpa;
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
  final VoidCallback? onCancelMiniEcho;
  final VoidCallback onToggleTakePlayback;
  final ValueChanged<int?> onViewAssessment;
  final VoidCallback onFocus;
  final Future<bool> Function(CraftHighlight highlight) onSaveChunk;
  final Future<bool> Function(String newSourceText) onEditSource;
  final VoidCallback onDelete;

  @override
  State<CraftEntryCard> createState() => _CraftEntryCardState();
}

class _CraftEntryCardState extends State<CraftEntryCard> {
  bool _notesExpanded = true;
  double _preferredSpeed = 1.0;
  final Set<String> _savedPhrases = {};

  @override
  void didUpdateWidget(CraftEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _preferredSpeed = (widget.playingSpeed - 0.85).abs() < 0.01 ? 0.85 : 1.0;
    }
  }

  void _triggerPrimaryPlay() {
    if (widget.isPlaying) {
      if ((widget.playingSpeed - 0.85).abs() < 0.01) {
        widget.onPlaySlow();
      } else {
        widget.onPlay();
      }
      return;
    }
    if (_preferredSpeed < 1.0) {
      widget.onPlaySlow();
    } else {
      widget.onPlay();
    }
  }

  void _toggleSpeed() {
    final next = _preferredSpeed < 1.0 ? 1.0 : 0.85;
    setState(() => _preferredSpeed = next);
    if (widget.isPlaying) {
      if (next < 1.0) {
        widget.onPlaySlow();
      } else {
        widget.onPlay();
      }
    }
  }

  Future<void> _saveChunk(CraftHighlight h) async {
    final l10n = AppLocalizations.of(context)!;
    final saved = await widget.onSaveChunk(h);
    if (!mounted) return;
    if (saved) {
      setState(() => _savedPhrases.add(h.phrase));
      AppNotice.success(context, l10n.craftChunkSaved(h.phrase));
    }
  }

  Future<void> _saveAllChunks() async {
    final l10n = AppLocalizations.of(context)!;
    var savedCount = 0;
    for (final h in widget.entry.highlights) {
      final ok = await widget.onSaveChunk(h);
      if (ok && mounted) {
        savedCount++;
        setState(() => _savedPhrases.add(h.phrase));
      }
    }
    if (!mounted || savedCount == 0) return;
    AppNotice.success(
      context,
      l10n.craftChunkSaved(widget.entry.highlights.first.phrase),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final expanded =
        widget.isFocused ||
        widget.isDailyEchoFocused ||
        entry.isStreaming ||
        widget.isRecordingEcho;

    if (!expanded) {
      return _CompactPeekCard(
        entry: entry,
        onTap: widget.onFocus,
        onPlay: () {
          widget.onFocus();
          widget.onPlay();
        },
      );
    }

    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final activeText = entry.activeText;
    final hasTake =
        (entry.lastTakePath != null && entry.lastTakePath!.isNotEmpty) ||
        (widget.miniEchoFeedback?.takePath != null &&
            widget.miniEchoFeedback!.takePath!.isNotEmpty);
    final assessmentDetail = widget.miniEchoFeedback?.detail?.primaryNBest;
    final hasNotes =
        entry.highlights.isNotEmpty ||
        (entry.tip != null && entry.tip!.trim().isNotEmpty);
    final availableVariants = <CraftVariant>[
      CraftVariant.natural,
      if (entry.conciseText.isNotEmpty) CraftVariant.concise,
      if (entry.formalText.isNotEmpty) CraftVariant.formal,
    ];
    final speedIsSlow = widget.isPlaying
        ? (widget.playingSpeed - 0.85).abs() < 0.01
        : _preferredSpeed < 1.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onFocus,
      child: Container(
        padding: EdgeInsets.all(t.space16),
        decoration: ShapeDecoration(
          color: t.paper,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusCard),
            side: BorderSide(
              color: widget.isRecordingEcho ? t.you : t.youLine,
              width: widget.isRecordingEcho ? 1.5 : 1.0,
            ),
          ),
          shadows: t.shadowLift,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (entry.inputMode == CraftInputMode.l2Polish) ...[
                  Container(
                    margin: const EdgeInsetsDirectional.only(top: 1, end: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: ShapeDecoration(
                      color: t.brandSoft,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusXs),
                      ),
                    ),
                    child: Text(
                      l10n.craftUpgradeDiffLabel,
                      style: tt.labelSmall?.copyWith(
                        color: t.brandInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ] else ...[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 2, end: 6),
                    child: Icon(
                      entry.inputKind == CraftInputKind.voice
                          ? EnjoyIcons.mic
                          : EnjoyIcons.edit,
                      size: 13,
                      color: t.ink3,
                    ),
                  ),
                ],
                Expanded(
                  child: Text(
                    entry.sourceText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(
                      color: t.ink3,
                      decoration: entry.inputMode == CraftInputMode.l2Polish
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                if (!entry.isStreaming)
                  EnjoyIconButton(
                    icon: EnjoyIcons.more,
                    tooltip: l10n.craftMoreActionsTooltip,
                    size: 28,
                    variant: EnjoyButtonVariant.ghost,
                    onPressed: () => unawaited(_showMoreMenu(context)),
                  ),
              ],
            ),
            SizedBox(height: t.space12),
            if (activeText.isEmpty && entry.isStreaming)
              _StreamingPlaceholder(status: widget.streamingStatus)
            else
              _HeroExpressionText(
                entry: entry,
                text: activeText,
                isWide: widget.isWide,
                showIpa: widget.showIpa,
                feedback: widget.miniEchoFeedback,
                onTapFlaggedWord: widget.onViewAssessment,
              ),
            if (!entry.isStreaming &&
                activeText.isNotEmpty &&
                availableVariants.length > 1) ...[
              SizedBox(height: t.space12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: EnjoySegmentedControl<CraftVariant>(
                  compact: true,
                  value: availableVariants.contains(entry.activeVariant)
                      ? entry.activeVariant
                      : CraftVariant.natural,
                  onChanged: widget.onSelectVariant,
                  segments: [
                    for (final variant in availableVariants)
                      EnjoySegment(
                        value: variant,
                        label: switch (variant) {
                          CraftVariant.natural => l10n.craftVariantNatural,
                          CraftVariant.concise => l10n.craftVariantConcise,
                          CraftVariant.formal => l10n.craftVariantFormal,
                        },
                      ),
                  ],
                ),
              ),
            ],
            if (!entry.isStreaming && activeText.isNotEmpty) ...[
              SizedBox(height: t.space12),
              if (widget.isRecordingEcho)
                _RecordingPracticeBar(
                  onCancel: widget.onCancelMiniEcho ?? widget.onToggleMiniEcho,
                  onStop: widget.onToggleMiniEcho,
                )
              else
                Row(
                  children: [
                    Tooltip(
                      message: widget.playTooltip ?? '',
                      child: EnjoyPressable(
                        onTap: widget.isLoadingAudio
                            ? null
                            : _triggerPrimaryPlay,
                        borderRadius: BorderRadius.circular(21),
                        pressedScale: 0.94,
                        semanticsLabel: widget.playTooltip ?? l10n.play,
                        child: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.originalSoft,
                            shape: BoxShape.circle,
                          ),
                          child: widget.isLoadingAudio
                              ? Icon(
                                  EnjoyIcons.hourglass,
                                  size: 18,
                                  color: t.originalInk,
                                )
                              : Icon(
                                  widget.isPlaying
                                      ? EnjoyIcons.pause
                                      : EnjoyIcons.play,
                                  size: 18,
                                  color: t.originalInk,
                                ),
                        ),
                      ),
                    ),
                    SizedBox(width: t.space8),
                    Tooltip(
                      message:
                          widget.recordTooltip ?? l10n.craftMiniEchoTooltip,
                      child: EnjoyPressable(
                        onTap: (widget.isAssessingEcho || widget.isEchoBusy)
                            ? null
                            : widget.onToggleMiniEcho,
                        borderRadius: BorderRadius.circular(22),
                        pressedScale: 0.94,
                        semanticsLabel:
                            widget.recordTooltip ?? l10n.craftMiniEchoTooltip,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: widget.isAssessingEcho
                                ? Icon(
                                    EnjoyIcons.hourglass,
                                    size: 20,
                                    color: t.youInk,
                                  )
                                : const DockRecordRing(
                                    diskSize: 44,
                                    dotShape: DockRecordDotShape.circle,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: l10n.speed,
                      child: EnjoyPressable(
                        onTap: widget.isLoadingAudio ? null : _toggleSpeed,
                        borderRadius: BorderRadius.circular(t.radiusControl),
                        washColor: t.sunk,
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: speedIsSlow
                                ? t.originalSoft
                                : Colors.transparent,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(
                                t.radiusControl,
                              ),
                            ),
                          ),
                          child: Text(
                            l10n.playbackRateTimes(
                              speedIsSlow ? '0.85' : '1.0',
                            ),
                            style: enjoyMonoStyle(
                              context,
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: speedIsSlow ? t.originalInk : t.ink2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (hasTake) ...[
                      Tooltip(
                        message:
                            widget.replayTooltip ??
                            l10n.assessmentPlayMyRecording,
                        child: Semantics(
                          button: true,
                          label: l10n.assessmentPlayMyRecording,
                          child: EnjoyPressable(
                            onTap: widget.onToggleTakePlayback,
                            borderRadius: BorderRadius.circular(17),
                            pressedScale: 0.94,
                            child: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: t.you,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                widget.isPlayingTake
                                    ? EnjoyIcons.stop
                                    : EnjoyIcons.play,
                                size: 13,
                                color: t.onYou,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (entry.bestPronunciationScore != null)
                        const SizedBox(width: 6),
                    ],
                    if (entry.bestPronunciationScore != null)
                      Tooltip(
                        message:
                            widget.assessmentTooltip ?? l10n.assessmentView,
                        child: EnjoyPressable(
                          onTap: () => widget.onViewAssessment(null),
                          borderRadius: BorderRadius.circular(t.radiusFull),
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: ShapeDecoration(
                              color: t.ground,
                              shape: StadiumBorder(
                                side: BorderSide(color: t.line),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${entry.bestPronunciationScore!.round()}',
                                  style: enjoyMonoStyle(
                                    context,
                                    size: 13,
                                    weight: FontWeight.w600,
                                    color: t.ink,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                _ScoreFourBarMeter(
                                  score: entry.bestPronunciationScore!,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '×${entry.practiceCount}',
                                  style: enjoyMonoStyle(
                                    context,
                                    size: 11,
                                    weight: FontWeight.w500,
                                    color: t.ink3,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  EnjoyIcons.chevronRightDirectional,
                                  size: 12,
                                  color: t.ink3,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (!hasTake)
                      Flexible(
                        child: Text(
                          l10n.craftTapRecordHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: tt.labelSmall?.copyWith(color: t.ink3),
                        ),
                      ),
                  ],
                ),
              if (hasTake &&
                  assessmentDetail == null &&
                  entry.bestPronunciationScore == null &&
                  !widget.isRecordingEcho) ...[
                const SizedBox(height: 10),
                _RetryAssessmentStrip(
                  isAssessing: widget.isAssessingEcho,
                  isDisabled: widget.isAssessingEcho || widget.isEchoBusy,
                  label: l10n.assessmentRun,
                  tooltip: widget.assessmentTooltip ?? l10n.assessmentRun,
                  onTap: () => widget.onViewAssessment(null),
                ),
              ],
              if (assessmentDetail != null && !widget.isRecordingEcho) ...[
                const SizedBox(height: 10),
                _InlineAzureMetricsStrip(
                  accuracy: assessmentDetail
                      .pronunciationAssessment
                      .accuracyScore
                      .round(),
                  completeness: assessmentDetail
                      .pronunciationAssessment
                      .completenessScore
                      .round(),
                  fluency: assessmentDetail.pronunciationAssessment.fluencyScore
                      .round(),
                  prosody: assessmentDetail.pronunciationAssessment.prosodyScore
                      ?.round(),
                  onOpenReport: () => widget.onViewAssessment(null),
                ),
              ],
            ],
            if (hasNotes) ...[
              SizedBox(height: t.space12),
              Divider(height: 1, color: t.line),
              const SizedBox(height: 10),
              EnjoyPressable(
                onTap: () => setState(() => _notesExpanded = !_notesExpanded),
                borderRadius: BorderRadius.circular(t.radiusXs),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Icon(EnjoyIcons.lightbulb, size: 14, color: t.ink3),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.highlights.isNotEmpty
                              ? l10n.craftNotesToggleLabel(
                                  entry.highlights.length,
                                )
                              : l10n.craftUpgradeDiffLabel,
                          style: tt.labelMedium?.copyWith(
                            color: t.ink3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        _notesExpanded
                            ? EnjoyIcons.chevronUp
                            : EnjoyIcons.chevronDown,
                        size: 14,
                        color: t.ink3,
                      ),
                    ],
                  ),
                ),
              ),
              if (_notesExpanded) ...[
                SizedBox(height: t.space8),
                for (final h in entry.highlights) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: h.phrase,
                                  style: tt.bodySmall?.copyWith(
                                    color: t.ink,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (h.note.isNotEmpty)
                                  TextSpan(
                                    text: ' · ${h.note}',
                                    style: tt.bodySmall?.copyWith(
                                      color: t.ink2,
                                      height: 1.4,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: t.space8),
                        _ChunkSavePill(
                          saved: _savedPhrases.contains(h.phrase),
                          onTap: () => unawaited(_saveChunk(h)),
                        ),
                      ],
                    ),
                  ),
                ],
                if (entry.tip != null && entry.tip!.trim().isNotEmpty)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(EnjoyIcons.lightbulb, size: 14, color: t.ink3),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.tip!,
                          style: tt.bodySmall?.copyWith(
                            color: t.ink3,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showMoreMenu(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final action = await showEnjoySheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            t.space16,
            0,
            t.space16,
            MediaQuery.paddingOf(sheetCtx).bottom + t.space16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PaddedSheetDragHandle(),
              ListTile(
                leading: const Icon(EnjoyIcons.pencil),
                title: Text(l10n.craftEditSourceTitle),
                onTap: () => Navigator.of(sheetCtx).pop('edit'),
              ),
              ListTile(
                leading: const Icon(EnjoyIcons.copy),
                title: Text(l10n.craftCopyExpressionAction),
                onTap: () => Navigator.of(sheetCtx).pop('copy'),
              ),
              if (widget.entry.highlights.isNotEmpty)
                ListTile(
                  leading: const Icon(EnjoyIcons.bookmarkAdd),
                  title: Text(l10n.craftSaveAllChunksAction),
                  onTap: () => Navigator.of(sheetCtx).pop('save_all'),
                ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(EnjoyIcons.delete, color: t.danger),
                title: Text(
                  l10n.craftDeleteAction,
                  style: TextStyle(color: t.danger),
                ),
                onTap: () => Navigator.of(sheetCtx).pop('delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'edit':
        await _showEditSourceDialog(context);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: widget.entry.activeText));
        if (context.mounted) {
          AppNotice.success(context, l10n.craftCopiedToClipboard);
        }
      case 'save_all':
        await _saveAllChunks();
      case 'delete':
        widget.onDelete();
    }
  }

  Future<void> _showEditSourceDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: widget.entry.sourceText);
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
      if (result != null && result != widget.entry.sourceText) {
        await widget.onEditSource(result);
      }
    } finally {
      controller.dispose();
    }
  }
}

class _CompactPeekCard extends StatelessWidget {
  const _CompactPeekCard({
    required this.entry,
    required this.onTap,
    required this.onPlay,
  });

  final CraftEntryModel entry;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusCard),
      child: EnjoyCard(
        elevated: false,
        radius: t.radiusCard,
        padding: EdgeInsets.symmetric(
          horizontal: t.space16,
          vertical: t.space12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (entry.inputMode == CraftInputMode.l2Polish) ...[
                        Container(
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: ShapeDecoration(
                            color: t.brandSoft,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(t.radiusXs),
                            ),
                          ),
                          child: Text(
                            l10n.craftUpgradeDiffLabel,
                            style: tt.labelSmall?.copyWith(
                              fontSize: 10,
                              color: t.brandInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          entry.sourceText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.bodySmall?.copyWith(color: t.ink3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.activeText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: enjoyDisplayStyle(
                      context,
                      size: 17,
                      color: t.ink,
                      height: 1.32,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: t.space12),
            if (entry.bestPronunciationScore != null) ...[
              Text(
                '${entry.bestPronunciationScore!.round()}',
                style: enjoyMonoStyle(
                  context,
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: t.ink3,
                ),
              ),
              SizedBox(width: t.space8),
            ],
            EnjoyPressable(
              onTap: onPlay,
              borderRadius: BorderRadius.circular(18),
              pressedScale: 0.94,
              semanticsLabel: l10n.play,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.originalSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(EnjoyIcons.play, size: 14, color: t.originalInk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroExpressionText extends StatefulWidget {
  const _HeroExpressionText({
    required this.entry,
    required this.text,
    required this.isWide,
    required this.showIpa,
    required this.onTapFlaggedWord,
    this.feedback,
  });

  final CraftEntryModel entry;
  final String text;
  final bool isWide;
  final bool showIpa;
  final CraftMiniEchoFeedback? feedback;
  final ValueChanged<int?> onTapFlaggedWord;

  @override
  State<_HeroExpressionText> createState() => _HeroExpressionTextState();
}

class _HeroExpressionTextState extends State<_HeroExpressionText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  ({double accuracy, String errorType})? _lookupWord(String token) {
    final wordsMap = widget.feedback?.wordScores;
    if (wordsMap == null || wordsMap.isEmpty) return null;
    final raw = token.toLowerCase();
    final direct = wordsMap[raw];
    if (direct != null) return direct;
    final norm = normalizeCraftWord(token);
    if (norm.isEmpty) return null;
    return wordsMap[norm];
  }

  bool _isFlaggedMetrics(double accuracy, String errorType) =>
      accuracy < 75 ||
      errorType == 'Mispronunciation' ||
      errorType == 'Omission';

  bool _isFlagged(({double accuracy, String errorType})? match) {
    return match != null && _isFlaggedMetrics(match.accuracy, match.errorType);
  }

  bool _isAzureWordFlagged(AzureWordAssessment word) => _isFlaggedMetrics(
    word.pronunciationAssessment.accuracyScore,
    word.pronunciationAssessment.errorType,
  );

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final t = EnjoyThemeTokens.of(context);
    final wordSize = widget.isWide ? 24.0 : 21.0;
    final azureWords = widget.feedback?.detail?.primaryNBest?.words ?? const [];
    final alignedWords = widget.showIpa
        ? craftAlignedWordsForEntry(widget.entry, widget.feedback)
        : null;

    if (alignedWords != null) {
      final wordStyle = enjoyDisplayStyle(
        context,
        size: wordSize,
        color: t.ink,
        height: 1.25,
      );
      final ipaSize = widget.isWide ? 12.5 : 11.5;
      final azureIndices = matchAzureAssessmentWordIndices([
        for (final w in alignedWords) w.text,
      ], azureWords);
      return Wrap(
        spacing: wordSize * 0.26,
        runSpacing: 10,
        children: [
          for (var i = 0; i < alignedWords.length; i++)
            _buildAlignedWord(
              context: context,
              t: t,
              wordText: alignedWords[i].text,
              ipa: wordIpaSpelling(alignedWords[i]),
              wordStyle: wordStyle,
              ipaSize: ipaSize,
              flagged: azureIndices[i] != null
                  ? _isAzureWordFlagged(azureWords[azureIndices[i]!])
                  : (azureWords.isEmpty &&
                        _isFlagged(_lookupWord(alignedWords[i].text))),
              azureWordIndex: azureIndices[i],
            ),
        ],
      );
    }

    final baseStyle = enjoyDisplayStyle(
      context,
      size: wordSize,
      color: t.ink,
      height: 1.38,
    );
    final wordsMap = widget.feedback?.wordScores;
    if (azureWords.isEmpty && (wordsMap == null || wordsMap.isEmpty)) {
      return SelectableText(widget.text, style: baseStyle);
    }

    final spans = <InlineSpan>[];
    if (azureWords.isNotEmpty) {
      final segmented = segmentCraftSurfaceForAzure(
        widget.text,
        azureWords,
        forIpaWrap: false,
      );
      for (final seg in segmented) {
        final azureIdx = seg.azureWordIndex;
        final flagged =
            azureIdx != null && _isAzureWordFlagged(azureWords[azureIdx]);
        if (flagged) {
          final recognizer = TapGestureRecognizer()
            ..onTap = () => widget.onTapFlaggedWord(azureIdx);
          _recognizers.add(recognizer);
          spans.add(
            TextSpan(
              text: seg.text,
              recognizer: recognizer,
              style: baseStyle.copyWith(
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.wavy,
                decorationColor: t.you,
                decorationThickness: 2,
              ),
            ),
          );
        } else {
          spans.add(TextSpan(text: seg.text, style: baseStyle));
        }
      }
      return SelectableText.rich(TextSpan(children: spans));
    }

    final tokens = _annotatedTokenPattern
        .allMatches(widget.text)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    for (final token in tokens) {
      final flagged = _isFlagged(_lookupWord(token));
      if (flagged) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => widget.onTapFlaggedWord(null);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: token,
            recognizer: recognizer,
            style: baseStyle.copyWith(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.wavy,
              decorationColor: t.you,
              decorationThickness: 2,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: token, style: baseStyle));
      }
    }
    return SelectableText.rich(TextSpan(children: spans));
  }

  Widget _buildAlignedWord({
    required BuildContext context,
    required EnjoyThemeTokens t,
    required String wordText,
    required String? ipa,
    required TextStyle wordStyle,
    required double ipaSize,
    required bool flagged,
    required int? azureWordIndex,
  }) {
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          wordText,
          style: flagged
              ? wordStyle.copyWith(
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.wavy,
                  decorationColor: t.you,
                  decorationThickness: 1.8,
                )
              : wordStyle,
        ),
        if (ipa != null && ipa.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 2, start: 1),
            child: Text(
              ipa,
              maxLines: 1,
              style: transcriptIpaTextStyle(
                wordStyle,
                flagged ? t.youInk : t.ink3,
                fontSize: ipaSize,
              ),
            ),
          ),
      ],
    );
    if (!flagged) return column;
    return EnjoyPressable(
      onTap: () => widget.onTapFlaggedWord(azureWordIndex),
      borderRadius: BorderRadius.circular(t.radiusXs),
      child: column,
    );
  }
}

class _RecordingPracticeBar extends StatefulWidget {
  const _RecordingPracticeBar({required this.onCancel, required this.onStop});

  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  State<_RecordingPracticeBar> createState() => _RecordingPracticeBarState();
}

class _RecordingPracticeBarState extends State<_RecordingPracticeBar>
    with TickerProviderStateMixin, RecordingElapsedTicker {
  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Container(
      height: 52,
      padding: EdgeInsets.symmetric(horizontal: t.space8),
      decoration: ShapeDecoration(
        color: t.youSoft,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.youLine),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: l10n.craftCaptureCancel,
            child: EnjoyPressable(
              onTap: widget.onCancel,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.paper,
                  shape: BoxShape.circle,
                ),
                child: Icon(EnjoyIcons.close, size: 16, color: t.ink2),
              ),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(EnjoyIcons.waveformFill, size: 17, color: t.youInk),
                const SizedBox(width: 6),
                Text(
                  l10n.craftRecordingLabel,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: t.youInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<int>(
                  valueListenable: elapsedTenths,
                  builder: (context, tenths, _) => Text(
                    '${(tenths / 10).toStringAsFixed(1)}s',
                    style: enjoyMonoStyle(
                      context,
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: t.youInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Tooltip(
            message: l10n.craftCaptureStop,
            child: EnjoyPressable(
              onTap: widget.onStop,
              borderRadius: BorderRadius.circular(20),
              pressedScale: 0.94,
              child: const DockRecordRing(
                diskSize: 40,
                dotShape: DockRecordDotShape.stopSquare,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreFourBarMeter extends StatelessWidget {
  const _ScoreFourBarMeter({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final filledBars = 4 - assessmentScoreLevel(score).index;
    const heights = [4.0, 6.0, 8.0, 10.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 4; i++)
          Container(
            width: 2.5,
            height: heights[i],
            margin: EdgeInsetsDirectional.only(end: i == 3 ? 0 : 1.5),
            decoration: BoxDecoration(
              color: i < filledBars ? t.ink : t.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

class _RetryAssessmentStrip extends StatelessWidget {
  const _RetryAssessmentStrip({
    required this.isAssessing,
    required this.isDisabled,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final bool isAssessing;
  final bool isDisabled;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: EnjoyPressable(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(t.radiusControl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: ShapeDecoration(
            color: t.ground,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusControl),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isAssessing ? EnjoyIcons.hourglass : EnjoyIcons.sparkleFill,
                size: 14,
                color: t.brandInk,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: t.brandInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                EnjoyIcons.chevronRightDirectional,
                size: 12,
                color: t.brandInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineAzureMetricsStrip extends StatelessWidget {
  const _InlineAzureMetricsStrip({
    required this.accuracy,
    required this.completeness,
    required this.fluency,
    required this.onOpenReport,
    this.prosody,
  });

  final int accuracy;
  final int completeness;
  final int fluency;
  final int? prosody;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;

    Widget metric(String label, int value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: t.ink3),
        ),
        const SizedBox(width: 3),
        Text(
          '$value',
          style: enjoyMonoStyle(
            context,
            size: 11.5,
            weight: FontWeight.w600,
            color: t.ink,
          ),
        ),
      ],
    );

    return EnjoyPressable(
      onTap: onOpenReport,
      borderRadius: BorderRadius.circular(t.radiusControl),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: ShapeDecoration(
          color: t.ground,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusControl),
            side: BorderSide(color: t.line),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  metric(l10n.craftShortAccuracy, accuracy),
                  metric(l10n.craftShortCompleteness, completeness),
                  metric(l10n.craftShortFluency, fluency),
                  if (prosody != null) metric(l10n.craftShortProsody, prosody!),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.craftFullReportAction,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: t.brandInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  EnjoyIcons.chevronRightDirectional,
                  size: 12,
                  color: t.brandInk,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChunkSavePill extends StatelessWidget {
  const _ChunkSavePill({required this.saved, required this.onTap});

  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Tooltip(
      message: l10n.craftChunkSaveHint,
      child: EnjoyPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusXs),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: ShapeDecoration(
            color: saved ? t.sunk : t.brandSoft,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusXs),
            ),
          ),
          child: Text(
            saved
                ? '✓ ${l10n.craftChunkSavedAction}'
                : '+ ${l10n.craftSaveChunkAction}',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: saved ? t.ink3 : t.brandInk,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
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
        LoadingIcon(size: 16, color: t.brandInk),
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
