/// Primary navigation sidebar — Duet ground with a right line, brand row,
/// search, nav rows, and the account footer (ADR-0093).
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/nav_item_pill.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/sidebar_account_chip.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_format.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/player/presentation/widgets/app_sidebar_widgets.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

import 'package:enjoy_player/features/library/application/library_search_focus.dart';
import 'package:enjoy_player/features/library/application/library_search_focus_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';

class AppSidebar extends ConsumerStatefulWidget {
  const AppSidebar({super.key});

  @override
  ConsumerState<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends ConsumerState<AppSidebar> {
  late final TextEditingController _searchController;
  FocusNode? _attachedSearchFocusNode;
  VoidCallback? _searchFocusListener;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(librarySearchProvider),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attachSearchFocusListener(ref.read(librarySearchFocusNodeProvider));
  }

  @override
  void dispose() {
    _detachSearchFocusListener();
    _searchController.dispose();
    super.dispose();
  }

  void _detachSearchFocusListener() {
    if (_searchFocusListener != null && _attachedSearchFocusNode != null) {
      _attachedSearchFocusNode!.removeListener(_searchFocusListener!);
    }
    _searchFocusListener = null;
    _attachedSearchFocusNode = null;
  }

  void _attachSearchFocusListener(FocusNode node) {
    if (identical(node, _attachedSearchFocusNode)) return;
    _detachSearchFocusListener();
    _attachedSearchFocusNode = node;
    _searchFocusListener = () {
      if (!node.hasFocus || !mounted) return;
      ensureLibraryRouteForSearch(GoRouter.of(context));
    };
    node.addListener(_searchFocusListener!);
  }

  String _effectiveKey(String hotkeyId, String fallback) {
    if (!isDesktop) return fallback;
    final keys = formatHotkeyForDisplay(
      ref.read(hotkeysCtrlProvider.notifier).effectiveKeys(hotkeyId),
    );
    return keys.isEmpty ? fallback : keys;
  }

  @override
  Widget build(BuildContext context) {
    final searchFocusNode = ref.watch(librarySearchFocusNodeProvider);
    ref.listen(librarySearchFocusNodeProvider, (_, node) {
      _attachSearchFocusListener(node);
    });

    ref.listen(librarySearchFocusRequestProvider, (previous, next) {
      searchFocusNode.requestFocus();
    });

    ref.listen(librarySearchProvider, (previous, next) {
      if (_searchController.text != next) {
        _searchController.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });

    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final path = GoRouterState.of(context).uri.path;
    final searchTooltip = hotkeyTooltipLabel(
      ref,
      'library.search',
      l10n.hotkeysDescLibrarySearch,
    );
    final searchKeys = _effectiveKey('library.search', '/');
    final craftKey = _effectiveKey('global.craft', 'C');

    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: t.sidebarWidth,
        decoration: BoxDecoration(
          border: BorderDirectional(end: BorderSide(color: t.line)),
        ),
        child: FocusTraversalGroup(
          policy: WidgetOrderTraversalPolicy(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isDesktop && defaultTargetPlatform == TargetPlatform.macOS)
                  const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        const EnjoyLogo(size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.appTitle,
                            style: tt.titleSmall?.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SidebarSearchBox(
                  focusNode: searchFocusNode,
                  controller: _searchController,
                  tooltip: searchTooltip,
                  searchKeys: searchKeys,
                ),

                NavItemPill(
                  icon: EnjoyIcons.home,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.home),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.home,
                  ),
                  label: l10n.homeTitle,
                  selected: path == '/',
                  onTap: () => context.go('/'),
                ),
                NavItemPill(
                  icon: EnjoyIcons.compass,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.compass),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.compass,
                  ),
                  label: l10n.discoverTitle,
                  selected: path.startsWith('/discover'),
                  onTap: () => context.go('/discover'),
                ),
                NavItemPill(
                  icon: EnjoyIcons.library,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.library),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.library,
                  ),
                  label: l10n.libraryTitle,
                  selected:
                      path.startsWith('/library') || path.startsWith('/cloud'),
                  onTap: () => context.go('/library'),
                ),
                NavItemPill(
                  icon: EnjoyIcons.book,
                  label: l10n.vocabularyTitle,
                  selected: path.startsWith('/vocabulary'),
                  onTap: () => context.go('/vocabulary'),
                  trailing: const SidebarVocabularyDueBadge(),
                ),
                NavItemPill(
                  icon: EnjoyIcons.edit,
                  label: l10n.craftScreenTitle,
                  selected: path.startsWith('/craft'),
                  onTap: () => context.go('/craft'),
                  trailing: isDesktop ? EnjoyKeycap(label: craftKey) : null,
                ),

                const Spacer(),

                const SidebarSyncStatusLine(),
                NavItemPill(
                  icon: EnjoyIcons.gear,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.gear),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.gear,
                  ),
                  label: l10n.settingsTitle,
                  selected: path.startsWith('/settings'),
                  onTap: () => context.go('/settings'),
                ),
                SidebarAccountChip(selected: path.startsWith('/profile')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
