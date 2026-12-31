/// Shared search-field chrome used by Settings and Hotkeys screens.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:material_ui/material_ui.dart';

/// Duet search input with paper fill, 1px hairline border, `radiusControl`
/// corners, and a clear suffix button. Callers own the query state.
class SettingsSearchInput extends StatelessWidget {
  const SettingsSearchInput({
    super.key,
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.hasQuery,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final String clearTooltip;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final isCompact = MediaQuery.sizeOf(context).width < t.breakpointCompact;
    final radius = BorderRadius.circular(t.radiusControl);
    final restingBorder = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: t.line),
    );

    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: tt.bodyMedium?.copyWith(color: t.ink),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: tt.bodyMedium?.copyWith(color: t.ink3),
        prefixIcon: Icon(EnjoyIcons.search, color: t.ink3, size: 18),
        suffixIcon: hasQuery
            ? EnjoyIconButton(
                icon: EnjoyIcons.close,
                variant: EnjoyButtonVariant.ghost,
                size: isCompact ? t.iconButtonSizePhone : 36,
                tooltip: clearTooltip,
                onPressed: onClear,
              )
            : null,
        filled: true,
        fillColor: t.paper,
        border: restingBorder,
        enabledBorder: restingBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: t.brandInk, width: 1.5),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: t.space12,
          vertical: t.space12 - 2,
        ),
      ),
    );
  }
}
