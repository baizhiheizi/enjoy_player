/// Modal dialog/sheet for reviewing and routing a prepared Craft draft.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_draft_review_sections.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

sealed class CraftDraftModalOutcome {
  const CraftDraftModalOutcome();
}

final class CraftDraftLibraryCreated extends CraftDraftModalOutcome {
  const CraftDraftLibraryCreated(this.mediaId);

  final String mediaId;
}

final class CraftDraftCardsExtracted extends CraftDraftModalOutcome {
  const CraftDraftCardsExtracted(this.count);

  final int count;
}

Future<CraftDraftModalOutcome?> showCraftDraftReviewModal({
  required BuildContext context,
  required bool isWide,
}) {
  if (isWide) {
    return showEnjoyDialog<CraftDraftModalOutcome>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.86,
          ),
          child: const _CraftDraftReviewBody(asSheet: false),
        ),
      ),
    );
  }
  return showEnjoySheet<CraftDraftModalOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _CraftDraftReviewBody(asSheet: true),
  );
}

class _CraftDraftReviewBody extends ConsumerStatefulWidget {
  const _CraftDraftReviewBody({required this.asSheet});

  final bool asSheet;

  @override
  ConsumerState<_CraftDraftReviewBody> createState() =>
      _CraftDraftReviewBodyState();
}

class _CraftDraftReviewBodyState extends ConsumerState<_CraftDraftReviewBody> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _contextController = TextEditingController();
  CraftPreparedDraft? _seededDraft;
  bool _showRaw = false;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    _seedDraftIfNeeded(
      ref.read(craftEntriesControllerProvider).draftReview?.draft,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _contextController.dispose();
    super.dispose();
  }

  void _seedDraftIfNeeded(CraftPreparedDraft? draft) {
    if (draft == null || identical(_seededDraft, draft)) return;
    _seededDraft = draft;
    _textController.text = draft.cleanedText.isNotEmpty
        ? draft.cleanedText
        : draft.rawText;
    _contextController.text = '';
    _showRaw = false;
  }

  void _popWith([CraftDraftModalOutcome? outcome]) {
    if (_popped || !mounted) return;
    _popped = true;
    Navigator.of(context).pop(outcome);
  }

  CraftDraftReviewSubmitPayload _buildPayload(CraftPreparedDraft draft) =>
      CraftDraftReviewSubmitPayload(
        editedText: _textController.text.trim(),
        rawText: draft.rawText,
        contextNote: _contextController.text.trim(),
      );

  void _confirmCard(CraftPreparedDraft draft) {
    final ctrl = ref.read(craftEntriesControllerProvider.notifier);
    final payload = _buildPayload(draft);
    unawaited(ctrl.confirmDraftAsCard(payload));
    _popWith();
  }

  Future<void> _translateToLibrary(CraftPreparedDraft draft) async {
    final mediaId = await ref
        .read(craftEntriesControllerProvider.notifier)
        .confirmDraftToLibrary(_buildPayload(draft));
    if (!mounted || mediaId == null) return;
    _popWith(CraftDraftLibraryCreated(mediaId));
  }

  Future<void> _extractCards(CraftPreparedDraft draft) async {
    final count = await ref
        .read(craftEntriesControllerProvider.notifier)
        .confirmDraftExtractCards(_buildPayload(draft));
    if (!mounted || count == null) return;
    _popWith(CraftDraftCardsExtracted(count));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      craftEntriesControllerProvider.select((s) => s.draftReview != null),
      (prev, next) {
        if (prev == true && !next && !_popped) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _popWith());
        }
      },
    );
    ref.listen<CraftPreparedDraft?>(
      craftEntriesControllerProvider.select((s) => s.draftReview?.draft),
      (_, next) {
        if (next != null && !identical(_seededDraft, next)) {
          setState(() => _seedDraftIfNeeded(next));
        }
      },
    );

    final state = ref.watch(craftEntriesControllerProvider);
    final review = state.draftReview;
    if (review == null) return const SizedBox.shrink();

    final draft = review.draft;

    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final action = state.longPassageAction;
    final isSubmitting = action != null;
    final mq = MediaQuery.of(context);
    final hasDistinctRaw =
        draft.rawText.trim().isNotEmpty &&
        draft.rawText.trim() != draft.cleanedText.trim();
    final chips = [
      l10n.craftContextChipCasual,
      l10n.craftContextChipWorkplace,
      l10n.craftContextChipPolite,
      l10n.craftContextChipInterview,
      l10n.craftContextChipPresentation,
    ];

    return PopScope(
      canPop: !isSubmitting,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: widget.asSheet ? mq.viewInsets.bottom : 0,
        ),
        child: SizedBox(
          height: widget.asSheet
              ? (mq.size.height - mq.viewInsets.bottom) * 0.88
              : null,
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _textController,
            builder: (context, textValue, _) {
              final trimmed = textValue.text.trim();
              final isLong = isCraftLongText(trimmed);
              final exceedsLong =
                  isLong && trimmed.length > craftMaxLongPassageChars;
              final canSubmit =
                  !isSubmitting &&
                  meetsCraftMinTextLength(trimmed) &&
                  !exceedsLong;

              return Column(
                mainAxisSize: widget.asSheet
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.asSheet) const PaddedSheetDragHandle(),
                  Container(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      t.space20,
                      widget.asSheet ? t.space4 : t.space16,
                      t.space12,
                      t.space12,
                    ),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: t.line)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.craftDraftReviewTitle,
                          style: tt.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          ),
                        ),
                        SizedBox(height: t.space4),
                        Text(
                          isLong
                              ? l10n.craftDraftReviewLongDescription
                              : l10n.craftDraftReviewShortDescription,
                          style: tt.bodySmall?.copyWith(color: t.ink3),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(t.space16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (state.failure != null) ...[
                            Container(
                              key: const ValueKey('craft-draft-review-error'),
                              padding: EdgeInsets.symmetric(
                                horizontal: t.space12,
                                vertical: t.space8,
                              ),
                              decoration: ShapeDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .errorContainer,
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(
                                    t.radiusControl,
                                  ),
                                ),
                              ),
                              child: CraftInlineFailure(
                                failure: state.failure!,
                                l10n: l10n,
                              ),
                            ),
                            SizedBox(height: t.space12),
                          ],
                          if (draft.ambiguityHint != null) ...[
                            Container(
                              key: const ValueKey('craft-draft-ambiguity-hint'),
                              padding: EdgeInsets.all(t.space12),
                              decoration: ShapeDecoration(
                                color: t.brandSoft,
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(
                                    t.radiusControl,
                                  ),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    EnjoyIcons.info,
                                    size: 16,
                                    color: t.brandInk,
                                  ),
                                  SizedBox(width: t.space8),
                                  Expanded(
                                    child: Text(
                                      draft.ambiguityHint!,
                                      style: tt.bodySmall?.copyWith(
                                        color: t.brandInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: t.space12),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.craftDraftCleanedLabel,
                                  style: tt.labelMedium?.copyWith(
                                    color: t.ink2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                isLong
                                    ? '${trimmed.length}/$craftMaxLongPassageChars'
                                    : '${trimmed.length}',
                                style: enjoyMonoStyle(
                                  context,
                                  size: 11,
                                  color: exceedsLong ? t.danger : t.ink3,
                                  weight: exceedsLong
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: t.space8),
                          TextField(
                            key: const ValueKey('craft-draft-edited-text'),
                            controller: _textController,
                            enabled: !isSubmitting,
                            minLines: isLong ? 5 : 3,
                            maxLines: isLong ? 9 : 6,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: t.ground,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  t.radiusControl,
                                ),
                                borderSide: BorderSide(
                                  color: exceedsLong ? t.danger : t.line,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  t.radiusControl,
                                ),
                                borderSide: BorderSide(
                                  color: exceedsLong ? t.danger : t.line,
                                ),
                              ),
                            ),
                          ),
                          if (exceedsLong) ...[
                            SizedBox(height: t.space4),
                            Text(
                              l10n.craftLongPassageTooLongHint(
                                craftMaxLongPassageChars,
                              ),
                              key: const ValueKey(
                                'craft-draft-long-limit-warning',
                              ),
                              style: tt.bodySmall?.copyWith(color: t.danger),
                            ),
                          ],
                          if (hasDistinctRaw) ...[
                            SizedBox(height: t.space12),
                            CraftRawTranscriptBox(
                              rawText: draft.rawText,
                              expanded: _showRaw,
                              enabled: !isSubmitting,
                              onToggle: () =>
                                  setState(() => _showRaw = !_showRaw),
                              onUseRaw: () {
                                _textController.text = draft.rawText;
                                _textController.selection =
                                    TextSelection.collapsed(
                                      offset: draft.rawText.length,
                                    );
                              },
                            ),
                          ],
                          SizedBox(height: t.space16),
                          CraftContextNoteEditor(
                            controller: _contextController,
                            chips: chips,
                            enabled: !isSubmitting,
                          ),
                          SizedBox(height: t.space12),
                          CraftDraftCreditEstimateBar(
                            draft: draft,
                            isLong: isLong,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      t.space16,
                      t.space12,
                      t.space16,
                      (widget.asSheet ? mq.padding.bottom : 0) + t.space12,
                    ),
                    decoration: BoxDecoration(
                      color: t.ground,
                      border: Border(top: BorderSide(color: t.line)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: t.space8,
                      runSpacing: t.space8,
                      children: [
                        EnjoyButton.ghost(
                          size: EnjoyButtonSize.small,
                          onPressed: isSubmitting ? null : () => _popWith(),
                          child: Text(
                            MaterialLocalizations.of(context).cancelButtonLabel,
                          ),
                        ),
                        if (isLong) ...[
                          EnjoyButton.secondary(
                            size: EnjoyButtonSize.small,
                            onPressed: canSubmit
                                ? () => unawaited(_extractCards(draft))
                                : null,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (action ==
                                    CraftLongPassageAction.extractCards) ...[
                                  const LoadingIcon(size: 14),
                                  const SizedBox(width: 6),
                                ],
                                Text(l10n.craftDraftExtractCardsCta),
                              ],
                            ),
                          ),
                          EnjoyButton.brand(
                            size: EnjoyButtonSize.small,
                            onPressed: canSubmit
                                ? () => unawaited(_translateToLibrary(draft))
                                : null,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (action ==
                                    CraftLongPassageAction.libraryScript) ...[
                                  LoadingIcon(size: 14, color: t.onYou),
                                  const SizedBox(width: 6),
                                ],
                                Text(l10n.craftDraftTranslateToLibraryCta),
                              ],
                            ),
                          ),
                        ] else
                          EnjoyButton.brand(
                            size: EnjoyButtonSize.small,
                            onPressed: canSubmit
                                ? () => _confirmCard(draft)
                                : null,
                            child: Text(l10n.craftDraftConfirmCraftCta),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
