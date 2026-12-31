/// Upgraded edit-source adaptive sheet with context note, raw transcript,
/// inline rewrite errors, and 5m waiver badge.
library;

import 'dart:async';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_draft_review_sections.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

typedef CraftEditSourceCallback = Future<bool> Function(
  String newSourceText, {
  String? contextNote,
  bool includeContextNote,
});

Future<void> showCraftEntryEditSourceDialog(
  BuildContext context, {
  required CraftEntryModel entry,
  required CraftEditSourceCallback onEditSource,
  CraftFailure? Function()? readFailure,
}) {
  final asSheet =
      MediaQuery.sizeOf(context).width <
      EnjoyThemeTokens.of(context).breakpointCompact;
  return showEnjoyAdaptiveSheet<void>(
    context: context,
    builder: (_) => _CraftEntryEditSheet(
      entry: entry,
      onEditSource: onEditSource,
      readFailure: readFailure,
      asSheet: asSheet,
    ),
  );
}

class _CraftEntryEditSheet extends StatefulWidget {
  const _CraftEntryEditSheet({
    required this.entry,
    required this.onEditSource,
    required this.asSheet,
    this.readFailure,
  });

  final CraftEntryModel entry;
  final CraftEditSourceCallback onEditSource;
  final bool asSheet;
  final CraftFailure? Function()? readFailure;

  @override
  State<_CraftEntryEditSheet> createState() => _CraftEntryEditSheetState();
}

class _CraftEntryEditSheetState extends State<_CraftEntryEditSheet> {
  late final TextEditingController _sourceController = TextEditingController(
    text: widget.entry.sourceText,
  );
  late final TextEditingController _contextController = TextEditingController(
    text: widget.entry.contextNote ?? '',
  );
  bool _showRaw = false;
  bool _isRewriting = false;
  CraftFailure? _inlineFailure;

  @override
  void dispose() {
    _sourceController.dispose();
    _contextController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final trimmed = _sourceController.text.trim();
    final trimmedNote = _contextController.text.trim();
    final existingNote = (widget.entry.contextNote ?? '').trim();
    if (!meetsCraftMinTextLength(trimmed)) return;
    if (trimmed == widget.entry.sourceText && trimmedNote == existingNote) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _isRewriting = true;
      _inlineFailure = null;
    });
    try {
      final ok = await widget.onEditSource(
        trimmed,
        contextNote: trimmedNote,
        includeContextNote: true,
      );
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _inlineFailure =
            widget.readFailure?.call() ?? const CraftTranslateFailure();
      });
    } finally {
      if (mounted) setState(() => _isRewriting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final mq = MediaQuery.of(context);
    final rawText = widget.entry.rawSourceText?.trim() ?? '';
    final showWaiver = widget.entry.isReRewriteWaiverActive;
    final adjustmentChips = [
      l10n.craftAdjustChipPolite,
      l10n.craftAdjustChipCasual,
      l10n.craftAdjustChipConcise,
      l10n.craftContextChipWorkplace,
    ];
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(t.radiusControl),
      borderSide: BorderSide(color: t.line),
    );
    final focusedFieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(t.radiusControl),
      borderSide: BorderSide(color: t.brandInk, width: 1.5),
    );
    final bottomFooterInset =
        (widget.asSheet && mq.viewInsets.bottom == 0 ? mq.padding.bottom : 0) +
        t.space12;

    return PopScope(
      canPop: !_isRewriting,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: widget.asSheet ? mq.viewInsets.bottom : 0,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: widget.asSheet
                ? (mq.size.height - mq.viewInsets.bottom) * 0.88
                : mq.size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.craftEditSourceTitle,
                        style: tt.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      onPressed: _isRewriting
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(t.space16),
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _sourceController,
                    builder: (context, sourceValue, _) {
                      final hasDistinctRaw =
                          rawText.isNotEmpty &&
                          rawText != sourceValue.text.trim();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_inlineFailure != null) ...[
                            Container(
                              key: const ValueKey('craft-edit-inline-error'),
                              padding: EdgeInsets.symmetric(
                                horizontal: t.space12,
                                vertical: t.space12,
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
                                failure: _inlineFailure!,
                                l10n: l10n,
                              ),
                            ),
                            SizedBox(height: t.space12),
                          ],
                          if (showWaiver) ...[
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Container(
                                key: const ValueKey('craft-edit-waiver-badge'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: ShapeDecoration(
                                  color: t.brandSoft,
                                  shape: const StadiumBorder(),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      EnjoyIcons.sparkle,
                                      size: 13,
                                      color: t.brandInk,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        l10n.craftReRewriteWaiverBadge,
                                        style: tt.labelSmall?.copyWith(
                                          color: t.brandInk,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: t.space12),
                          ],
                          TextField(
                            key: const ValueKey('craft-edit-source-input'),
                            controller: _sourceController,
                            enabled: !_isRewriting,
                            minLines: 2,
                            maxLines: 5,
                            autofocus: true,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: t.ground,
                              border: fieldBorder,
                              enabledBorder: fieldBorder,
                              focusedBorder: focusedFieldBorder,
                            ),
                          ),
                          if (hasDistinctRaw) ...[
                            SizedBox(height: t.space12),
                            CraftRawTranscriptBox(
                              rawText: rawText,
                              expanded: _showRaw,
                              enabled: !_isRewriting,
                              rawTextKey: const ValueKey(
                                'craft-edit-raw-preview',
                              ),
                              onToggle: () =>
                                  setState(() => _showRaw = !_showRaw),
                            ),
                          ],
                          SizedBox(height: t.space12),
                          CraftContextNoteEditor(
                            controller: _contextController,
                            chips: adjustmentChips,
                            enabled: !_isRewriting,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  t.space16,
                  t.space12,
                  t.space16,
                  bottomFooterInset,
                ),
                decoration: BoxDecoration(
                  color: t.ground,
                  border: Border(top: BorderSide(color: t.line)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    EnjoyButton.ghost(
                      size: EnjoyButtonSize.small,
                      onPressed: _isRewriting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel,
                      ),
                    ),
                    SizedBox(width: t.space8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _sourceController,
                      builder: (context, sourceValue, _) {
                        final canSubmit =
                            !_isRewriting &&
                            meetsCraftMinTextLength(sourceValue.text);
                        return EnjoyButton.brand(
                          size: EnjoyButtonSize.small,
                          onPressed: canSubmit
                              ? () => unawaited(_submit())
                              : null,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isRewriting) ...[
                                const LoadingIcon(
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                _isRewriting
                                    ? l10n.craftRewriting
                                    : l10n.craftSaveAndRewrite,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
