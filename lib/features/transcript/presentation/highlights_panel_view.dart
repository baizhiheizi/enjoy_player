/// Inline curated highlights panel rendered inside [TranscriptPanel].
library;

import 'dart:async';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_ffmpeg_runner.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_card.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_craft_remix_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HighlightsPanelView extends ConsumerStatefulWidget {
  const HighlightsPanelView({
    required this.mediaId,
    required this.lines,
    this.canSaveClip = true,
    this.clipSelectMode,
    this.onExitClipSelectMode,
    this.showHeader = true,
    super.key,
  });

  final String mediaId;
  final List<TranscriptLine> lines;
  final bool canSaveClip;
  final bool? clipSelectMode;
  final VoidCallback? onExitClipSelectMode;
  final bool showHeader;

  @override
  ConsumerState<HighlightsPanelView> createState() =>
      _HighlightsPanelViewState();
}

class _HighlightsPanelViewState extends ConsumerState<HighlightsPanelView> {
  bool _localClipSelectMode = false;

  bool get _effectiveClipSelectMode =>
      widget.canSaveClip && (widget.clipSelectMode ?? _localClipSelectMode);

  void _toggleLocalClipMode(MediaHighlightsCtrl ctrl) {
    final next = !_localClipSelectMode;
    setState(() => _localClipSelectMode = next);
    if (!next) ctrl.clearSelection();
  }

  void _clearAndExitClipMode(MediaHighlightsCtrl ctrl) {
    ctrl.clearSelection();
    if (widget.clipSelectMode != null) {
      widget.onExitClipSelectMode?.call();
    } else if (_localClipSelectMode) {
      setState(() => _localClipSelectMode = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(mediaHighlightsCtrlProvider(widget.mediaId));
    final ctrl = ref.read(mediaHighlightsCtrlProvider(widget.mediaId).notifier);
    final secondaryLines =
        ref
            .watch(secondaryTranscriptLinesForMediaProvider(widget.mediaId))
            .value ??
        const <TranscriptLine>[];
    final showClipBar = widget.canSaveClip && state.selectedIds.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader)
          SizedBox(
            height: 44,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space16),
              child: Row(
                children: [
                  Text(
                    l10n.highlightsTitle,
                    style: tt.labelLarge?.copyWith(
                      color: t.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (state.batchCount > 0)
                    Text(
                      l10n.highlightsBatchCounter(
                        state.displayBatchNumber,
                        state.batchCount,
                      ),
                      style: enjoyMonoStyle(context, size: 12, color: t.ink3),
                    ),
                  if (state.batchCount > 1) ...[
                    SizedBox(width: t.space8),
                    _CompactHeaderAction(
                      label: l10n.highlightsNextBatch,
                      onTap: ctrl.nextBatch,
                    ),
                  ],
                  if (widget.canSaveClip && state.currentBatch.isNotEmpty) ...[
                    SizedBox(width: t.space4),
                    _CompactHeaderAction(
                      label: l10n.highlightsClipModeAction,
                      active: _effectiveClipSelectMode,
                      onTap: () => _toggleLocalClipMode(ctrl),
                    ),
                  ],
                ],
              ),
            ),
          ),
        Expanded(
          child: _buildBody(
            context: context,
            ref: ref,
            state: state,
            ctrl: ctrl,
            secondaryLines: secondaryLines,
            showClipBar: showClipBar,
          ),
        ),
        if (showClipBar)
          _ClipSelectionBar(
            count: state.selectedIds.length,
            isSaving: state.isSavingClip,
            onClear: () => _clearAndExitClipMode(ctrl),
            onSave: () => unawaited(_saveClip(context, ctrl)),
          ),
      ],
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required WidgetRef ref,
    required MediaHighlightsState state,
    required MediaHighlightsCtrl ctrl,
    required List<TranscriptLine> secondaryLines,
    required bool showClipBar,
  }) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;

    if (state.requiresSignIn) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          t.space16,
          t.space16,
          t.space16,
          t.space24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.highlightsSignInHint,
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
            SizedBox(height: t.space12),
            const AuthRequiredCallout(
              surface: AuthRequiredSurface.cloud,
              compact: true,
            ),
          ],
        ),
      );
    }

    if (state.isLoading) {
      return Semantics(
        label: l10n.highlightsLoading,
        child: const _HighlightsSkeletonList(),
      );
    }

    if (state.hasError) {
      return ErrorState(
        message: '${l10n.highlightsErrorTitle}\n${l10n.highlightsErrorHint}',
        onRetry: () => unawaited(
          ctrl.load(primaryLines: widget.lines, secondaryLines: secondaryLines),
        ),
      );
    }

    final batch = state.currentBatch;
    if (batch.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(t.space24),
          child: Text(
            l10n.highlightsEmpty,
            textAlign: TextAlign.center,
            style: tt.bodyMedium?.copyWith(color: t.ink2),
          ),
        ),
      );
    }

    final activeCueIndex = ref.watch(
      transcriptPlaybackHighlightProvider(widget.mediaId)
          .select((h) => h.cueIndex),
    );
    final bottomPadding = showClipBar
        ? t.space16
        : t.space24 + MediaQuery.paddingOf(context).bottom;

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        t.space16,
        t.space4,
        t.space16,
        bottomPadding,
      ),
      itemCount: batch.length,
      separatorBuilder: (_, _) => SizedBox(height: t.space12),
      itemBuilder: (context, index) {
        final item = batch[index];
        return HighlightCard(
          key: ValueKey<String>('highlight-${item.id}'),
          item: item,
          selectionMode: _effectiveClipSelectMode,
          isActive: activeCueIndex >= 0 && activeCueIndex == item.cueIndex,
          selected: state.selectedIds.contains(item.id),
          onToggleSelected: () => ctrl.toggleSelection(item.id),
          onJump: () => unawaited(_jumpToHighlight(ref, item)),
          onRemix: () => unawaited(
            showHighlightCraftRemixSheet(
              context: context,
              mediaId: widget.mediaId,
              item: item,
            ),
          ),
        );
      },
    );
  }

  Future<void> _jumpToHighlight(WidgetRef ref, MediaHighlightItem item) async {
    if (item.cueIndex >= 0 && item.cueIndex < widget.lines.length) {
      await ref
          .read(playerInteractionsProvider)
          .seekToLine(widget.lines[item.cueIndex], item.cueIndex);
      return;
    }
    final notifier = ref.read(playerControllerProvider.notifier);
    await notifier.seekToSeconds(item.startMs / 1000.0);
    await notifier.play();
  }

  Future<void> _saveClip(BuildContext context, MediaHighlightsCtrl ctrl) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await ctrl.saveSelectedClip();
      if (!context.mounted) return;
      _clearAndExitClipMode(ctrl);
      AppNotice.success(context, l10n.clipSavedSuccess);
    } on HighlightClipExportException catch (e) {
      if (!context.mounted) return;
      final message = switch (e.reason) {
        HighlightClipExportFailureReason.ffmpegMissing =>
          l10n.clipSaveFfmpegMissing,
        HighlightClipExportFailureReason.sourceMissing =>
          l10n.clipSaveSourceUnavailable,
        HighlightClipExportFailureReason.signInRequired =>
          l10n.clipSaveSignInRequired,
        _ => l10n.clipSaveFailed,
      };
      AppNotice.error(context, message);
    } on Object {
      if (!context.mounted) return;
      AppNotice.error(context, l10n.clipSaveFailed);
    }
  }
}

class _CompactHeaderAction extends StatelessWidget {
  const _CompactHeaderAction({
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(t.radiusSm),
      pressedScale: 0.96,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: active ? t.originalSoft : Colors.transparent,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(t.radiusSm),
            side: BorderSide(
              color: active ? t.originalLine : Colors.transparent,
            ),
          ),
        ),
        child: Text(
          label,
          style: tt.labelMedium?.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? t.originalInk : t.ink2,
          ),
        ),
      ),
    );
  }
}

class _HighlightsSkeletonList extends StatelessWidget {
  const _HighlightsSkeletonList();

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return SkeletonTickerHost(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          t.space16,
          t.space4,
          t.space16,
          t.space24 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: 3,
        separatorBuilder: (_, _) => SizedBox(height: t.space12),
        itemBuilder: (_, _) => Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusLg),
              side: BorderSide(color: t.line),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Skeleton.line(
                    width: 60,
                    height: 22,
                    borderRadius: BorderRadius.circular(t.radiusFull),
                  ),
                  const Spacer(),
                  Skeleton.line(
                    width: 84,
                    height: 24,
                    borderRadius: BorderRadius.circular(t.radiusFull),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Skeleton.line(width: double.infinity, height: 16),
              const SizedBox(height: 8),
              Skeleton.line(width: 220, height: 16),
              const SizedBox(height: 10),
              Skeleton.line(width: 170, height: 13),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClipSelectionBar extends StatelessWidget {
  const _ClipSelectionBar({
    required this.count,
    required this.isSaving,
    required this.onClear,
    required this.onSave,
  });

  final int count;
  final bool isSaving;
  final VoidCallback onClear;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space16,
          vertical: t.space8,
        ),
        decoration: BoxDecoration(
          color: t.raised,
          border: Border(top: BorderSide(color: t.line)),
        ),
        child: Row(
          children: [
            Text(
              l10n.clipSelectedCount(count),
              style: tt.labelMedium?.copyWith(color: t.ink2),
            ),
            const Spacer(),
            EnjoyButton.ghost(
              size: EnjoyButtonSize.small,
              onPressed: isSaving ? null : onClear,
              child: Text(l10n.clipClearSelection),
            ),
            SizedBox(width: t.space8),
            EnjoyButton.brand(
              size: EnjoyButtonSize.small,
              onPressed: isSaving ? null : onSave,
              child: isSaving
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Builder(
                          builder: (ctx) => LoadingIcon(
                            size: 14,
                            strokeWidth: 2,
                            color: IconTheme.of(ctx).color ?? Colors.white,
                          ),
                        ),
                        SizedBox(width: t.space8),
                        Text(l10n.clipSaving),
                      ],
                    )
                  : Text(l10n.clipSaveAction),
            ),
          ],
        ),
      ),
    );
  }
}
