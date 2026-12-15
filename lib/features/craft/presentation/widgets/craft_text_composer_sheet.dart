/// Full-height text composer bottom sheet for typing or pasting long text in Craft.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_drag_handle.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

Future<String?> showCraftTextComposerSheet({
  required BuildContext context,
  required String initialText,
  required List<String> inspirationPrompts,
}) {
  return showEnjoySheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetCtx) => _CraftTextComposerSheetBody(
      initialText: initialText,
      inspirationPrompts: inspirationPrompts,
    ),
  );
}

class _CraftTextComposerSheetBody extends StatefulWidget {
  const _CraftTextComposerSheetBody({
    required this.initialText,
    required this.inspirationPrompts,
  });

  final String initialText;
  final List<String> inspirationPrompts;

  @override
  State<_CraftTextComposerSheetBody> createState() =>
      _CraftTextComposerSheetBodyState();
}

class _CraftTextComposerSheetBodyState
    extends State<_CraftTextComposerSheetBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text;
    if (pasted == null || pasted.isEmpty || !mounted) return;
    _controller.text = pasted;
    _controller.selection = TextSelection.collapsed(offset: pasted.length);
  }

  void _fillPrompt(String prompt) {
    _controller.text = prompt;
    _controller.selection = TextSelection.collapsed(offset: prompt.length);
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (!meetsCraftMinTextLength(trimmed)) return;
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final mq = MediaQuery.of(context);

    final textField = Expanded(
      child: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        style: tt.bodyLarge?.copyWith(color: t.ink, height: 1.55),
        decoration: InputDecoration(
          hintText: l10n.craftInputPlaceholder,
          border: InputBorder.none,
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(
        height: (mq.size.height - mq.viewInsets.bottom) * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PaddedSheetDragHandle(),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: t.space12,
                vertical: t.space4,
              ),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: t.line)),
              ),
              child: Row(
                children: [
                  EnjoyButton.ghost(
                    size: EnjoyButtonSize.small,
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l10n.craftComposerTitle,
                      textAlign: TextAlign.center,
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 56),
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                child: textField,
                builder: (context, value, fieldChild) {
                  final text = value.text;
                  final canSubmit = meetsCraftMinTextLength(text);
                  final isLong = isCraftLongText(text);
                  final charCount = normalizeCraftText(text).length;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(t.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              fieldChild!,
                              if (text.trim().isEmpty &&
                                  widget.inspirationPrompts.isNotEmpty) ...[
                                SizedBox(height: t.space12),
                                Wrap(
                                  spacing: t.space8,
                                  runSpacing: t.space8,
                                  children: [
                                    for (final prompt
                                        in widget.inspirationPrompts)
                                      EnjoyPressable(
                                        onTap: () => _fillPrompt(prompt),
                                        borderRadius: BorderRadius.circular(
                                          t.radiusFull,
                                        ),
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: t.space12,
                                            vertical: t.space8,
                                          ),
                                          decoration: ShapeDecoration(
                                            color: t.ground,
                                            shape: StadiumBorder(
                                              side: BorderSide(color: t.line),
                                            ),
                                          ),
                                          child: Text(
                                            prompt,
                                            style: tt.bodySmall?.copyWith(
                                              color: t.ink2,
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
                      ),
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          t.space16,
                          t.space12,
                          t.space16,
                          mq.padding.bottom + t.space16,
                        ),
                        decoration: BoxDecoration(
                          color: t.ground,
                          border: Border(top: BorderSide(color: t.line)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: t.space12,
                                vertical: t.space8,
                              ),
                              decoration: ShapeDecoration(
                                color: isLong ? t.originalSoft : t.paper,
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(
                                    t.radiusControl,
                                  ),
                                  side: BorderSide(
                                    color: isLong ? t.originalLine : t.line,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isLong
                                          ? l10n.craftLongTextHint
                                          : l10n.craftComposerShortHint,
                                      style: tt.bodySmall?.copyWith(
                                        color: isLong ? t.originalInk : t.ink2,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: t.space8),
                                  Text(
                                    '$charCount',
                                    style: enjoyMonoStyle(
                                      context,
                                      size: 11.5,
                                      weight: FontWeight.w500,
                                      color: isLong ? t.originalInk : t.ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: t.space12),
                            Row(
                              children: [
                                EnjoyButton.secondary(
                                  size: EnjoyButtonSize.small,
                                  icon: EnjoyIcons.paste,
                                  onPressed: () =>
                                      unawaited(_pasteFromClipboard()),
                                  child: Text(l10n.craftPasteFromClipboard),
                                ),
                                SizedBox(width: t.space8),
                                EnjoyIconButton(
                                  icon: EnjoyIcons.micFill,
                                  tooltip: l10n.craftVoiceLabel,
                                  variant: EnjoyButtonVariant.secondary,
                                  size: 34,
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                const Spacer(),
                                EnjoyButton.brand(
                                  size: EnjoyButtonSize.medium,
                                  onPressed: canSubmit ? _submit : null,
                                  child: Text(l10n.craftSendAction),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
