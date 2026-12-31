import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_compact_peek_card.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_more_menu.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_notes_section.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_playback_controls.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_hero_expression_text.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_streaming_placeholder.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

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
    this.defaultNotesExpanded = true,
    this.streamingStatus,
    this.miniEchoFeedback,
    this.playTooltip,
    this.recordTooltip,
    this.replayTooltip,
    this.assessmentTooltip,
    required this.onPlay,
    required this.onPlaySlow,
    required this.onSelectVariant,
    this.onSelectVariantWithSpeed,
    required this.onToggleMiniEcho,
    this.onCancelMiniEcho,
    required this.onToggleTakePlayback,
    required this.onViewAssessment,
    this.onTapSentence,
    this.onTapSentenceSlow,
    required this.onFocus,
    required this.onSaveChunk,
    this.onSaveToLibrary,
    this.onDownloadAudio,
    required this.onEditSource,
    this.readEditFailure,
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
  final bool defaultNotesExpanded;
  final String? streamingStatus;
  final CraftMiniEchoFeedback? miniEchoFeedback;
  final String? playTooltip;
  final String? recordTooltip;
  final String? replayTooltip;
  final String? assessmentTooltip;
  final VoidCallback onPlay;
  final VoidCallback onPlaySlow;
  final ValueChanged<CraftVariant> onSelectVariant;
  final void Function(CraftVariant variant, double speed)?
  onSelectVariantWithSpeed;
  final VoidCallback onToggleMiniEcho;
  final VoidCallback? onCancelMiniEcho;
  final VoidCallback onToggleTakePlayback;
  final ValueChanged<int?> onViewAssessment;
  final ValueChanged<Duration>? onTapSentence;
  final ValueChanged<Duration>? onTapSentenceSlow;
  final VoidCallback onFocus;
  final Future<bool> Function(CraftHighlight highlight) onSaveChunk;
  final Future<void> Function()? onSaveToLibrary;
  final Future<void> Function()? onDownloadAudio;
  final CraftEditSourceCallback onEditSource;
  final CraftFailure? Function()? readEditFailure;
  final VoidCallback onDelete;

  @override
  State<CraftEntryCard> createState() => _CraftEntryCardState();
}

class _CraftEntryCardState extends State<CraftEntryCard> {
  late bool _notesExpanded = widget.defaultNotesExpanded;
  double _preferredSpeed = kCraftNormalSpeed;
  final Set<String> _savedPhrases = {};

  @override
  void didUpdateWidget(CraftEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _preferredSpeed = normalizeCraftPlaybackSpeed(widget.playingSpeed);
    }
  }

  void _triggerPrimaryPlay() {
    if (widget.isPlaying) {
      if (isCraftSlowSpeed(widget.playingSpeed)) {
        widget.onPlaySlow();
      } else {
        widget.onPlay();
      }
      return;
    }
    if (isCraftSlowSpeed(_preferredSpeed)) {
      widget.onPlaySlow();
    } else {
      widget.onPlay();
    }
  }

  void _toggleSpeed() {
    final next = isCraftSlowSpeed(_preferredSpeed)
        ? kCraftNormalSpeed
        : kCraftSlowSpeed;
    setState(() => _preferredSpeed = next);
    if (widget.isPlaying) {
      if (isCraftSlowSpeed(next)) {
        widget.onPlaySlow();
      } else {
        widget.onPlay();
      }
    }
  }

  void _handleSelectVariant(CraftVariant variant) {
    final withSpeed = widget.onSelectVariantWithSpeed;
    if (withSpeed != null) {
      withSpeed(variant, _preferredSpeed);
      return;
    }
    widget.onSelectVariant(variant);
  }

  ValueChanged<Duration>? _resolveSentenceTapHandler() {
    final onTap = widget.onTapSentence;
    final onTapSlow = widget.onTapSentenceSlow;
    if (onTap == null && onTapSlow == null) return null;
    if (!widget.isPlaying &&
        isCraftSlowSpeed(_preferredSpeed) &&
        onTapSlow != null) {
      return onTapSlow;
    }
    return onTap ?? onTapSlow;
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
    String? lastPhrase;
    for (final h in widget.entry.highlights) {
      final ok = await widget.onSaveChunk(h);
      if (ok && mounted) {
        savedCount++;
        lastPhrase = h.phrase;
        setState(() => _savedPhrases.add(h.phrase));
      }
    }
    if (!mounted || savedCount == 0) return;
    final message = savedCount == 1
        ? l10n.craftChunkSaved(lastPhrase!)
        : l10n.craftAllChunksSaved(savedCount);
    AppNotice.success(context, message);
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
      return CraftCompactPeekCard(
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
    final contextNote = entry.contextNote?.trim() ?? '';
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
        ? isCraftSlowSpeed(widget.playingSpeed)
        : isCraftSlowSpeed(_preferredSpeed);
    final borderColor = widget.isRecordingEcho
        ? t.you
        : (widget.isDailyEchoFocused ? t.youLine : t.line);
    final borderWidth = (widget.isRecordingEcho || widget.isDailyEchoFocused)
        ? 1.5
        : 1.0;

    final sourceContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.inputMode == CraftInputMode.l2Polish) ...[
              Container(
                margin: const EdgeInsetsDirectional.only(top: 1, end: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
            ] else if (entry.inputKind == CraftInputKind.voice) ...[
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 2, end: 6),
                child: Icon(EnjoyIcons.mic, size: 13, color: t.ink3),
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
          ],
        ),
        if (contextNote.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            key: ValueKey('craft-context-note-${entry.id}'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: ShapeDecoration(
              color: t.sunk,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EnjoyIcons.tag, size: 11, color: t.ink3),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    contextNote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(color: t.ink2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onFocus,
      child: Container(
        padding: EdgeInsets.all(t.space16),
        decoration: ShapeDecoration(
          color: t.paper,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusCard),
            side: BorderSide(color: borderColor, width: borderWidth),
          ),
          shadows: t.shadowLift,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: entry.isStreaming
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: sourceContent,
                        )
                      : Tooltip(
                          message: l10n.craftEditSourceTitle,
                          child: EnjoyPressable(
                            key: ValueKey('craft-edit-source-${entry.id}'),
                            borderRadius: BorderRadius.circular(t.radiusXs),
                            semanticsLabel: l10n.craftEditSourceTitle,
                            onTap: () {
                              widget.onFocus();
                              unawaited(
                                showCraftEntryEditSourceDialog(
                                  context,
                                  entry: entry,
                                  onEditSource: widget.onEditSource,
                                  readFailure: widget.readEditFailure,
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 4,
                              ),
                              child: sourceContent,
                            ),
                          ),
                        ),
                ),
                if (!entry.isStreaming) ...[
                  SizedBox(width: t.space4),
                  EnjoyIconButton(
                    icon: EnjoyIcons.more,
                    tooltip: l10n.craftMoreActionsTooltip,
                    size: widget.isWide ? 36 : 44,
                    variant: EnjoyButtonVariant.ghost,
                    onPressed: () => unawaited(
                      showCraftEntryMoreMenu(
                        context,
                        entry: entry,
                        onEditSource: widget.onEditSource,
                        readEditFailure: widget.readEditFailure,
                        onDelete: widget.onDelete,
                        onSaveAllChunks: _saveAllChunks,
                        onSaveToLibrary: widget.onSaveToLibrary,
                        onDownloadAudio: widget.onDownloadAudio,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: t.space12),
            if (activeText.isEmpty && entry.isStreaming)
              CraftStreamingPlaceholder(status: widget.streamingStatus)
            else
              CraftHeroExpressionText(
                entry: entry,
                text: activeText,
                isWide: widget.isWide,
                showIpa: widget.showIpa,
                feedback: widget.miniEchoFeedback,
                onTapFlaggedWord: widget.onViewAssessment,
                onTapSentence: _resolveSentenceTapHandler(),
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
                  onChanged: _handleSelectVariant,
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
              CraftEntryPlaybackControls(
                isPlaying: widget.isPlaying,
                isLoadingAudio: widget.isLoadingAudio,
                isRecordingEcho: widget.isRecordingEcho,
                isAssessingEcho: widget.isAssessingEcho,
                isEchoBusy: widget.isEchoBusy,
                isPlayingTake: widget.isPlayingTake,
                speedIsSlow: speedIsSlow,
                hasTake: hasTake,
                bestPronunciationScore: entry.bestPronunciationScore,
                practiceCount: entry.practiceCount,
                hasAssessmentDetail: assessmentDetail != null,
                assessmentAccuracy:
                    assessmentDetail?.pronunciationAssessment.accuracyScore
                        .round() ??
                    0,
                assessmentCompleteness:
                    assessmentDetail?.pronunciationAssessment.completenessScore
                        .round() ??
                    0,
                assessmentFluency:
                    assessmentDetail?.pronunciationAssessment.fluencyScore
                        .round() ??
                    0,
                assessmentProsody: assessmentDetail
                    ?.pronunciationAssessment
                    .prosodyScore
                    ?.round(),
                isWide: widget.isWide,
                playTooltip: widget.playTooltip,
                recordTooltip: widget.recordTooltip,
                replayTooltip: widget.replayTooltip,
                assessmentTooltip: widget.assessmentTooltip,
                onTriggerPlay: _triggerPrimaryPlay,
                onToggleSpeed: _toggleSpeed,
                onToggleMiniEcho: widget.onToggleMiniEcho,
                onCancelMiniEcho: widget.onCancelMiniEcho,
                onToggleTakePlayback: widget.onToggleTakePlayback,
                onViewAssessment: widget.onViewAssessment,
              ),
            ],
            if (hasNotes)
              CraftEntryNotesSection(
                entry: entry,
                expanded: _notesExpanded,
                savedPhrases: _savedPhrases,
                onToggleExpanded: () =>
                    setState(() => _notesExpanded = !_notesExpanded),
                onSaveChunk: _saveChunk,
              ),
          ],
        ),
      ),
    );
  }
}
