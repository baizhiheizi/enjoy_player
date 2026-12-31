/// Search field for the Settings hub — filters rows/sections as you type.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/settings_search_input.dart';
import 'package:enjoy_player/features/settings/application/settings_search_query_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/core/theme/widgets/settings_search_input.dart';

class SettingsSearchField extends ConsumerStatefulWidget {
  const SettingsSearchField({super.key, this.padding});

  final EdgeInsetsGeometry? padding;

  @override
  ConsumerState<SettingsSearchField> createState() =>
      _SettingsSearchFieldState();
}

class _SettingsSearchFieldState extends ConsumerState<SettingsSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(settingsSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsSearchQueryProvider, (previous, next) {
      if (_controller.text != next) {
        _controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });

    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final hasQuery = ref.watch(
      settingsSearchQueryProvider.select((q) => q.isNotEmpty),
    );

    return Padding(
      padding: widget.padding ?? EdgeInsets.only(bottom: t.space16),
      child: SettingsSearchInput(
        controller: _controller,
        hint: l10n.settingsSearchHint,
        clearTooltip: l10n.settingsSearchClear,
        hasQuery: hasQuery,
        onChanged: (v) =>
            ref.read(settingsSearchQueryProvider.notifier).setQuery(v),
        onClear: () {
          _controller.clear();
          ref.read(settingsSearchQueryProvider.notifier).clear();
        },
      ),
    );
  }
}
