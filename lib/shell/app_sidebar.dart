/// Primary navigation sidebar — Duet ground with a right line, brand row,
/// search, nav rows, and the account footer (ADR-0093).
library;

import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/routing/shell_branch_controller.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/core/theme/widgets/nav_item_pill.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/hotkeys/application/hotkeys_ctrl.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_format.dart';
import 'package:enjoy_player/features/hotkeys/presentation/hotkey_tooltip_label.dart';
import 'package:enjoy_player/features/library/application/library_search_focus_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_route_guard.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/shell/app_sidebar_widgets.dart';
import 'package:enjoy_player/shell/sidebar_account_chip.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AppSidebar extends ConsumerStatefulWidget {
  const AppSidebar({this.branchController, super.key});

  final ShellBranchController? branchController;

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

  void _goBranch(BuildContext context, ShellBranch branch) {
    final switcher = widget.branchController;
    if (switcher != null) {
      switcher.goToBranch(context, branch);
      return;
    }
    context.go(branch.path);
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
                              letterSpacing: enjoyLetterSpacing(context, -0.2),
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
                  selectedIcon: EnjoyIcons.homeFill,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.home),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.home,
                    filled: true,
                  ),
                  label: l10n.homeTitle,
                  selected: path == AppRoutes.home,
                  onTap: () => _goBranch(context, ShellBranch.home),
                ),
                NavItemPill(
                  icon: EnjoyIcons.compass,
                  selectedIcon: EnjoyIcons.compassFill,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.compass),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.compass,
                    filled: true,
                  ),
                  label: l10n.discoverTitle,
                  selected: path.startsWith(AppRoutes.discover),
                  onTap: () => _goBranch(context, ShellBranch.discover),
                ),
                NavItemPill(
                  icon: EnjoyIcons.library,
                  selectedIcon: EnjoyIcons.libraryNavFill,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.library),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.library,
                    filled: true,
                  ),
                  label: l10n.libraryTitle,
                  selected:
                      path.startsWith(AppRoutes.library) ||
                      path.startsWith(AppRoutes.cloud),
                  onTap: () => _goBranch(context, ShellBranch.library),
                ),
                NavItemPill(
                  icon: EnjoyIcons.book,
                  selectedIcon: EnjoyIcons.bookFill,
                  iconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.vocabulary,
                  ),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.vocabulary,
                    filled: true,
                  ),
                  label: l10n.vocabularyTitle,
                  selected: path.startsWith(AppRoutes.vocabulary),
                  onTap: () => context.go(AppRoutes.vocabulary),
                  trailing: const SidebarVocabularyDueBadge(),
                ),
                NavItemPill(
                  icon: EnjoyIcons.sparkle,
                  selectedIcon: EnjoyIcons.sparkleFill,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.craft),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.craft,
                    filled: true,
                  ),
                  label: l10n.craftScreenTitle,
                  selected: path.startsWith(AppRoutes.craft),
                  onTap: () => context.go(AppRoutes.craft),
                  trailing: isDesktop ? EnjoyKeycap(label: craftKey) : null,
                ),

                const Spacer(),

                const SidebarSyncStatusLine(),
                NavItemPill(
                  icon: EnjoyIcons.gear,
                  selectedIcon: EnjoyIcons.gearFill,
                  iconWidget: const EnjoyChromeIcon(EnjoyChromeGlyph.gear),
                  selectedIconWidget: const EnjoyChromeIcon(
                    EnjoyChromeGlyph.gear,
                    filled: true,
                  ),
                  label: l10n.settingsTitle,
                  selected: path.startsWith(AppRoutes.settings),
                  onTap: () => context.go(AppRoutes.settings),
                ),
                SidebarAccountChip(
                  selected: path.startsWith(AppRoutes.profile),
                  branchController: widget.branchController,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
