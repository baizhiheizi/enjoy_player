/// Library search field (the `Library` board): paper, 40px, `/` keycap when
/// empty, clear button while searching. Without the desktop sidebar it also
/// answers the `/` focus request.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/library/application/library_search_focus_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double _kSearchHeight = 40;

class LibrarySearchField extends ConsumerStatefulWidget {
  const LibrarySearchField({super.key});

  @override
  ConsumerState<LibrarySearchField> createState() => _LibrarySearchFieldState();
}

class _LibrarySearchFieldState extends ConsumerState<LibrarySearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(librarySearchProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final query = ref.watch(librarySearchProvider);
    final focusNode = ref.watch(libraryCompactSearchFocusNodeProvider);
    final width = MediaQuery.sizeOf(context).width;
    final hasSidebar = width >= t.breakpointRail;
    final phone = width < t.breakpointCompact;
    final fieldHeight = phone ? t.iconButtonSizePhone : _kSearchHeight;

    ref.listen(librarySearchProvider, (previous, next) {
      if (_controller.text != next) {
        _controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });
    ref.listen(librarySearchFocusRequestProvider, (previous, next) {
      if (!hasSidebar) focusNode.requestFocus();
    });

    return SizedBox(
      height: fieldHeight,
      child: TextField(
        maxLines: 1,
        focusNode: focusNode,
        controller: _controller,
        onChanged: (v) => ref.read(librarySearchProvider.notifier).setQuery(v),
        onSubmitted: (_) => ref.read(librarySearchProvider.notifier).commit(),
        style: tt.bodyMedium?.copyWith(fontSize: 14, color: t.ink),
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          hintText: l10n.librarySearchHint,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          prefixIcon: Icon(EnjoyIcons.search, color: t.ink3, size: 16),
          prefixIconConstraints: const BoxConstraints(minWidth: 38),
          suffixIconConstraints: query.isEmpty
              ? const BoxConstraints(minWidth: 36)
              : BoxConstraints.tightFor(
                  width: fieldHeight,
                  height: fieldHeight,
                ),
          suffixIcon: query.isEmpty
              ? (isDesktop && !hasSidebar
                    ? const Padding(
                        padding: EdgeInsetsDirectional.only(end: 10),
                        child: Center(
                          widthFactor: 1,
                          child: EnjoyKeycap(label: '/'),
                        ),
                      )
                    : null)
              : EnjoyIconButton(
                  icon: EnjoyIcons.close,
                  variant: EnjoyButtonVariant.ghost,
                  size: fieldHeight,
                  tooltip: l10n.librarySearchClear,
                  onPressed: () =>
                      ref.read(librarySearchProvider.notifier).clear(),
                ),
        ),
      ),
    );
  }
}
