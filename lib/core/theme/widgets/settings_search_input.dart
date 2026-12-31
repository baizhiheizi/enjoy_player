/// Shared search-field chrome used by Settings and Hotkeys screens.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Raw settings-style search input with muted leading glyph, soft fill,
/// `radiusLg` corners, and clear suffix. Callers own the query state.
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
    final cs = Theme.of(context).colorScheme;

    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: Theme.of(context).textTheme.bodyMedium,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(
          EnjoyIcons.search,
          color: cs.onSurfaceVariant,
          size: 20,
        ),
        suffixIcon: hasQuery
            ? IconButton(
                tooltip: clearTooltip,
                icon: const Icon(EnjoyIcons.close, size: 18),
                onPressed: onClear,
              )
            : null,
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.6),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(t.radiusLg),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: t.space16,
          vertical: t.space12,
        ),
      ),
    );
  }
}
