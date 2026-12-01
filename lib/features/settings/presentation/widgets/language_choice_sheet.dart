/// Modal sheet to pick one of several BCP-47 tags or locale-backed options.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/haptics.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_option_row.dart';
import 'package:enjoy_player/core/theme/widgets/sheet_header.dart';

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
  return showEnjoySheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final t = EnjoyThemeTokens.of(ctx);
      final maxHeight = MediaQuery.sizeOf(ctx).height * 0.72;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: t.space8),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(title: title),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.symmetric(horizontal: t.space12),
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
          ),
        ),
      );
    },
  );
}
