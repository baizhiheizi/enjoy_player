/// Adaptive picker to choose one of several BCP-47 tags or locale options.
library;

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';
import 'package:material_ui/material_ui.dart';

/// One row in [showLanguageChoiceSheet].
class LanguageChoiceOption {
  const LanguageChoiceOption({required this.value, required this.label});

  final String value;
  final String label;
}

/// Returns the selected [value], or `null` if dismissed without a choice.
Future<String?> showLanguageChoiceSheet({
  required BuildContext context,
  required String title,
  required List<LanguageChoiceOption> options,
  required String selectedValue,
}) {
  return showEnjoyAdaptiveSheet<String>(
    context: context,
    builder: (ctx) {
      final t = EnjoyThemeTokens.of(ctx);
      final mq = MediaQuery.of(ctx);
      final compact = mq.size.width < t.breakpointCompact;
      final maxHeight = mq.size.height * (compact ? 0.72 : 0.76);
      final bottomInset = compact ? mq.padding.bottom : 0.0;

      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: compact ? double.infinity : t.modalMaxWidth,
          maxHeight: maxHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              SheetHeader(title: title)
            else
              Padding(
                padding: EdgeInsets.fromLTRB(
                  t.space24,
                  t.space20,
                  t.space16,
                  t.space12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: enjoyDisplayStyle(ctx, size: 22, color: t.ink),
                      ),
                    ),
                    EnjoyIconButton(
                      icon: EnjoyIcons.close,
                      variant: EnjoyButtonVariant.ghost,
                      size: 36,
                      tooltip: MaterialLocalizations.of(ctx).closeButtonLabel,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(
                  t.space12,
                  0,
                  t.space12,
                  t.space12 + bottomInset,
                ),
                itemCount: options.length,
                itemBuilder: (itemCtx, index) {
                  final opt = options[index];
                  final selected = opt.value == selectedValue;
                  return EnjoyOptionRow(
                    title: opt.label,
                    selected: selected,
                    onTap: Haptics.wrapTap(itemCtx, () {
                      Navigator.of(itemCtx).pop(opt.value);
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}
