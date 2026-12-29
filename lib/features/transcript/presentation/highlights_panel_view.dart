/// Inline curated highlights panel rendered inside [TranscriptPanel].
library;

import 'dart:async';

import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/data/api/services/ai/media_highlights_api.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_ffmpeg_runner.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_card.dart';
import 'package:enjoy_player/features/transcript/presentation/highlight_craft_remix_sheet.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HighlightsPanelView extends ConsumerWidget {
  const HighlightsPanelView({
    required this.mediaId,
    required this.lines,
    super.key,
  });

  final String mediaId;
  final List<TranscriptLine> lines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(mediaHighlightsCtrlProvider(mediaId));
    final ctrl = ref.read(mediaHighlightsCtrlProvider(mediaId).notifier);
    final secondaryLines =
        ref
            .watch(secondaryTranscriptLinesForMediaProvider(mediaId))
            .valueOrNull ??
        const <TranscriptLine>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            t.space16,
            t.space4,
            t.space16,
            t.space8,
          ),
          child: Row(
            children: [
              Text(
                l10n.highlightsTitle,
                style: tt.labelLarge?.copyWith(
                  color: t.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (state.batchCount > 0) ...[
                SizedBox(width: t.space8),
                Text(
                  l10n.highlightsBatchCounter(
                    state.displayBatchNumber,
                    state.batchCount,
                  ),
                  style: tt.labelSmall?.copyWith(color: t.ink3),
                ),
              ],
              const Spacer(),
              if (state.batchCount > 1)
                EnjoyButton.ghost(
                  size: EnjoyButtonSize.small,
                  onPressed: ctrl.nextBatch,
                  child: Text(l10n.highlightsNextBatch),
                ),
            ],
          ),
        ),
        Expanded(
          child: _buildBody(
            context: context,
            ref: ref,
            state: state,
            ctrl: ctrl,
            secondaryLines: secondaryLines,
          ),
        ),
        if (state.selectedIds.isNotEmpty)
          _ClipSelectionBar(
            count: state.selectedIds.length,
            isSaving: state.isSavingClip,
            onClear: ctrl.clearSelection,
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
  }) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;

    if (state.requiresSignIn) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(t.space24),
          child: Text(
            l10n.highlightsSignInHint,
            textAlign: TextAlign.center,
            style: tt.bodyMedium?.copyWith(color: t.ink2),
          ),
        ),
      );
    }

    if (state.isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LoadingIcon(size: 24, strokeWidth: 2.2),
            SizedBox(height: t.space12),
            Text(
              l10n.highlightsLoading,
              style: tt.bodySmall?.copyWith(color: t.ink2),
            ),
          ],
        ),
      );
    }

    if (state.hasError) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(t.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EnjoyIcons.error, size: 32, color: t.ink3),
              SizedBox(height: t.space8),
              Text(
                l10n.highlightsErrorTitle,
                style: tt.titleSmall?.copyWith(color: t.ink),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: t.space4),
              Text(
                l10n.highlightsErrorHint,
                style: tt.bodySmall?.copyWith(color: t.ink2),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: t.space16),
              EnjoyButton.secondary(
                size: EnjoyButtonSize.small,
                onPressed: () => unawaited(
                  ctrl.load(
                    primaryLines: lines,
                    secondaryLines: secondaryLines,
                  ),
                ),
                child: Text(l10n.retry),
              ),
            ],
          ),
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

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        t.space16,
        t.space4,
        t.space16,
        t.space16 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: batch.length,
      separatorBuilder: (_, _) => SizedBox(height: t.space8),
      itemBuilder: (context, index) {
        final item = batch[index];
        return HighlightCard(
          key: ValueKey<String>('highlight-${item.id}'),
          item: item,
          selected: state.selectedIds.contains(item.id),
          onToggleSelected: () => ctrl.toggleSelection(item.id),
          onJump: () => unawaited(_jumpToHighlight(ref, item)),
          onRemix: () => unawaited(
            showHighlightCraftRemixSheet(
              context: context,
              mediaId: mediaId,
              item: item,
            ),
          ),
        );
      },
    );
  }

  Future<void> _jumpToHighlight(WidgetRef ref, MediaHighlightItem item) async {
    if (item.cueIndex >= 0 && item.cueIndex < lines.length) {
      await ref
          .read(playerInteractionsProvider)
          .seekToLine(lines[item.cueIndex], item.cueIndex);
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
    return Container(
      padding: EdgeInsets.fromLTRB(
        t.space16,
        t.space8,
        t.space16,
        t.space12 + MediaQuery.paddingOf(context).bottom,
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
                      const LoadingIcon(size: 14, strokeWidth: 2),
                      SizedBox(width: t.space8),
                      Text(l10n.clipSaving),
                    ],
                  )
                : Text(l10n.clipSaveAction),
          ),
        ],
      ),
    );
  }
}
