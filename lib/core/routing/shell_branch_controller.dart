/// Branch definitions and switching bridge for the primary stateful shell.
library;

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/routing/route_paths.dart';

/// Primary tab branches managed by `StatefulShellRoute.indexedStack`.
enum ShellBranch {
  home(AppRoutes.home),
  discover(AppRoutes.discover),
  library(AppRoutes.library),
  profile(AppRoutes.profile);

  const ShellBranch(this.path);

  final String path;
}

/// Returns the [ShellBranch] owning [path], or `null` for sibling routes.
ShellBranch? shellBranchForPath(String path) {
  if (path == AppRoutes.home) return ShellBranch.home;
  if (path == AppRoutes.discover || path.startsWith('${AppRoutes.discover}/')) {
    return ShellBranch.discover;
  }
  if (path == AppRoutes.library || path.startsWith('${AppRoutes.library}/')) {
    return ShellBranch.library;
  }
  if (path == AppRoutes.profile || path.startsWith('${AppRoutes.profile}/')) {
    return ShellBranch.profile;
  }
  return null;
}

/// Connects outer shell chrome (`RootShell`, `AppSidebar`) to the nested
/// [StatefulNavigationShell] created by `StatefulShellRoute.indexedStack`.
final class ShellBranchController {
  StatefulNavigationShell? _navigationShell;

  /// Binds the active [StatefulNavigationShell] instance built by go_router.
  void attach(StatefulNavigationShell navigationShell) {
    _navigationShell = navigationShell;
  }

  /// Clears any retained reference when the owning router is disposed.
  void detach() {
    _navigationShell = null;
  }

  /// Navigates to [branch], using [StatefulNavigationShell.goBranch] when a
  /// primary tab is currently active so sibling branches keep their state.
  void goToBranch(BuildContext context, ShellBranch branch) {
    final currentBranch = shellBranchForPath(
      GoRouterState.of(context).uri.path,
    );
    final shell = _navigationShell;
    if (currentBranch != null && shell != null) {
      shell.goBranch(branch.index, initialLocation: currentBranch == branch);
      return;
    }
    context.go(branch.path);
  }
}
