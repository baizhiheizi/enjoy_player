/// Application shell: adaptive navigation + page stack + player-route transport.
library;

import 'package:enjoy_player/core/notices/root_shell_bottom_inset.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/routing/shell_branch_controller.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/app_background.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_bottom_nav.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_chrome_icon.dart';
import 'package:enjoy_player/domain/craft_route.dart';
import 'package:enjoy_player/features/onboarding/presentation/onboarding_showcase_host.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_surface_host.dart';
import 'package:enjoy_player/features/subscription/presentation/store_iap_host.dart';
import 'package:enjoy_player/features/subscription/presentation/tier_reconcile_host.dart';
import 'package:enjoy_player/features/update/application/update_controller.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/shell/app_sidebar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the shell route at [uri] hosts its own [PlayerSurfaceTarget].
///
/// Every other shell route parks [PlayerSurfaceHost] so a still-mounted
/// player page underneath cannot paint above the foreground route.
bool routeHostsPlayerSurface(Uri uri) {
  final segments = uri.pathSegments;
  if (segments.length != 2) return false;
  final first = segments[0];
  final second = segments[1];
  return (first == 'player' && second.isNotEmpty) ||
      (first == 'vocabulary' && second == 'review');
}

class RootShell extends ConsumerStatefulWidget {
  const RootShell({required this.child, this.branchController, super.key});

  final Widget child;
  final ShellBranchController? branchController;

  @override
  ConsumerState<RootShell> createState() => _RootShellState();
}

class _RootShellState extends ConsumerState<RootShell> {
  static const _navHome = 0;
  static const _navLibrary = 1;
  static const _navCraft = 2;
  static const _navAccount = 3;

  static const _accountPrefixes = {
    AppRoutes.profile,
    AppRoutes.settings,
    kSubscriptionRoutePath,
    kCreditsRoutePath,
    kPronunciationRoutePath,
    AppRoutes.vocabulary,
  };

  int _navIndexForPath(String path) {
    if (_accountPrefixes.any(path.startsWith)) return _navAccount;
    if (path.startsWith(AppRoutes.craft)) return _navCraft;
    if (path.startsWith(AppRoutes.library) ||
        path.startsWith(AppRoutes.cloud) ||
        path.startsWith(AppRoutes.discover)) {
      return _navLibrary;
    }
    return _navHome;
  }

  void _goBranch(BuildContext context, ShellBranch branch) {
    final switcher = widget.branchController;
    if (switcher != null) {
      switcher.goToBranch(context, branch);
      return;
    }
    context.go(branch.path);
  }

  void _goNavIndex(BuildContext context, int index) {
    switch (index) {
      case _navHome:
        _goBranch(context, ShellBranch.home);
        return;
      case _navLibrary:
        _goBranch(context, ShellBranch.library);
        return;
      case _navCraft:
        context.go(AppRoutes.craft);
        return;
      case _navAccount:
        _goBranch(context, ShellBranch.profile);
        return;
      default:
        _goBranch(context, ShellBranch.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chrome = ref.watch(playerControllerProvider.select(playbackChromeOf));
    final sessionActive = chrome != null;
    final updateBadge = ref.watch(updateAvailableBadgeProvider);
    final l10n = AppLocalizations.of(context)!;
    final uri = GoRouterState.of(context).uri;
    final path = uri.path;
    final onPlayer = path.startsWith('/player/');
    final onReview = path.startsWith(AppRoutes.vocabularyReview);
    final onContextualCraft = parseCraftReturnContext(uri) != null;

    return OnboardingShowcaseHost(
      child: TierReconcileHost(
        child: StoreIapHost(
          child: Builder(
            builder: (context) => LayoutBuilder(
              builder: (context, constraints) {
                final tokens = EnjoyThemeTokens.of(context);
                final useSidebar =
                    constraints.maxWidth >= tokens.breakpointRail &&
                    !onPlayer &&
                    !onReview;
                final hideMobileBottomNav =
                    useSidebar || onPlayer || onReview || onContextualCraft;

                final bottomNav = !hideMobileBottomNav
                    ? EnjoyBottomNav(
                        selectedIndex: _navIndexForPath(path),
                        onDestinationSelected: (i) => _goNavIndex(context, i),
                        destinations: [
                          EnjoyBottomNavDestination(
                            icon: EnjoyIcons.home,
                            selectedIcon: EnjoyIcons.homeFill,
                            iconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.home,
                            ),
                            selectedIconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.home,
                              filled: true,
                            ),
                            label: l10n.homeTitle,
                          ),
                          EnjoyBottomNavDestination(
                            icon: EnjoyIcons.library,
                            selectedIcon: EnjoyIcons.libraryNavFill,
                            iconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.library,
                            ),
                            selectedIconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.library,
                              filled: true,
                            ),
                            label: l10n.libraryTitle,
                          ),
                          EnjoyBottomNavDestination(
                            icon: EnjoyIcons.sparkle,
                            selectedIcon: EnjoyIcons.sparkleFill,
                            iconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.craft,
                            ),
                            selectedIconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.craft,
                              filled: true,
                            ),
                            label: l10n.craftScreenTitle,
                          ),
                          EnjoyBottomNavDestination(
                            icon: EnjoyIcons.person,
                            selectedIcon: EnjoyIcons.personFill,
                            iconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.user,
                            ),
                            selectedIconWidget: const EnjoyChromeIcon(
                              EnjoyChromeGlyph.user,
                              filled: true,
                            ),
                            label: l10n.profileTitle,
                            showBadge: updateBadge,
                            semanticsLabel: updateBadge
                                ? '${l10n.profileTitle}, ${l10n.updateAvailableBadgeSemantics}'
                                : null,
                          ),
                        ],
                      )
                    : null;

                final playerWithTransport =
                    sessionActive && onPlayer && !onContextualCraft;

                final bottomClearance = !hideMobileBottomNav
                    ? rootShellBottomNavClearance(context)
                    : 0.0;

                Widget mobileShellScaffold() {
                  if (playerWithTransport) {
                    return Scaffold(
                      backgroundColor: Colors.transparent,
                      extendBody: false,
                      body: SafeArea(
                        bottom: false,
                        child: SizedBox.expand(child: widget.child),
                      ),
                      bottomNavigationBar: Material(
                        type: MaterialType.transparency,
                        child: PlayerDock(chrome: chrome),
                      ),
                    );
                  }
                  return Scaffold(
                    backgroundColor: Colors.transparent,
                    extendBody: bottomNav != null,
                    body: SafeArea(
                      bottom: false,
                      child: Padding(
                        key: const ValueKey<String>('root-shell-content'),
                        padding: EdgeInsets.only(bottom: bottomClearance),
                        child: Builder(
                          builder: (bodyContext) => MediaQuery.removePadding(
                            context: bodyContext,
                            removeBottom: bottomClearance > 0,
                            child: widget.child,
                          ),
                        ),
                      ),
                    ),
                    bottomNavigationBar: bottomNav == null
                        ? null
                        : Material(
                            type: MaterialType.transparency,
                            child: bottomNav,
                          ),
                  );
                }

                final shell = useSidebar
                    ? RootShellBottomInset(
                        bottomClearance: bottomClearance,
                        child: ColoredBox(
                          color: tokens.ground,
                          child: Scaffold(
                            backgroundColor: Colors.transparent,
                            body: SafeArea(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Semantics(
                                    container: true,
                                    label: l10n.navMainLabel,
                                    child: AppSidebar(
                                      branchController: widget.branchController,
                                    ),
                                  ),
                                  Expanded(child: widget.child),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    : RootShellBottomInset(
                        bottomClearance: bottomClearance,
                        child: AppBackground(child: mobileShellScaffold()),
                      );

                final parkSurface = !routeHostsPlayerSurface(uri);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    shell,
                    PlayerSurfaceHost(forcePark: parkSurface),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
