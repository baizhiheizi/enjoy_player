/// Upgraded edit-source dialog with context note, raw transcript, and 5m waiver badge.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_draft_review_sections.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

typedef CraftEditSourceCallback =
    Future<bool> Function(
      String newSourceText, {
      String? contextNote,
      bool includeContextNote,
    });

Future<void> showCraftEntryEditSourceDialog(
  BuildContext context, {
  required CraftEntryModel entry,
  required CraftEditSourceCallback onEditSource,
}) {
  return showEnjoyDialog<void>(
    context: context,
    builder: (_) =>
        _CraftEntryEditDialog(entry: entry, onEditSource: onEditSource),
  );
}

class _CraftEntryEditDialog extends StatefulWidget {
  const _CraftEntryEditDialog({
    required this.entry,
    required this.onEditSource,
  });

  final CraftEntryModel entry;
  final CraftEditSourceCallback onEditSource;

  @override
  State<_CraftEntryEditDialog> createState() => _CraftEntryEditDialogState();
}

class _CraftEntryEditDialogState extends State<_CraftEntryEditDialog> {
  late final TextEditingController _sourceController = TextEditingController(
    text: widget.entry.sourceText,
  );
  late final TextEditingController _contextController = TextEditingController(
    text: widget.entry.contextNote ?? '',
  );
  bool _showRaw = false;
  bool _isRewriting = false;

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
    setState(() => _isRewriting = true);
    try {
      final ok = await widget.onEditSource(
        trimmed,
        contextNote: trimmedNote,
        includeContextNote: true,
      );
      if (ok && mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isRewriting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final rawText = widget.entry.rawSourceText?.trim() ?? '';
    final showWaiver = widget.entry.isReRewriteWaiverActive;
    final adjustmentChips = [
      l10n.craftAdjustChipPolite,
      l10n.craftAdjustChipCasual,
      l10n.craftAdjustChipConcise,
      l10n.craftContextChipWorkplace,
    ];

    return PopScope(
      canPop: !_isRewriting,
      child: AlertDialog(
        title: Text(l10n.craftEditSourceTitle),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _sourceController,
              builder: (context, sourceValue, _) {
                final hasDistinctRaw =
                    rawText.isNotEmpty && rawText != sourceValue.text.trim();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(t.radiusControl),
                          borderSide: BorderSide(color: t.line),
                        ),
                      ),
                    ),
                    if (hasDistinctRaw) ...[
                      SizedBox(height: t.space12),
                      CraftRawTranscriptBox(
                        rawText: rawText,
                        expanded: _showRaw,
                        enabled: !_isRewriting,
                        rawTextKey: const ValueKey('craft-edit-raw-preview'),
                        onToggle: () => setState(() => _showRaw = !_showRaw),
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
        actions: [
          EnjoyButton.ghost(
            size: EnjoyButtonSize.small,
            onPressed: _isRewriting ? null : () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _sourceController,
            builder: (context, sourceValue, _) {
              final canSubmit =
                  !_isRewriting && meetsCraftMinTextLength(sourceValue.text);
              return EnjoyButton.brand(
                size: EnjoyButtonSize.small,
                onPressed: canSubmit ? () => unawaited(_submit()) : null,
                child: Text(
                  _isRewriting ? l10n.craftRewriting : l10n.craftSaveAndRewrite,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
