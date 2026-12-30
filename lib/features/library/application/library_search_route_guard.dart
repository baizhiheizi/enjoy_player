/// Route guards for library search (`/` hotkey and sidebar search box).
library;

import 'package:go_router/go_router.dart';

import 'package:enjoy_player/core/routing/library_source.dart';

/// Whether `library.search` (`/`) should be handled on [path].
///
/// Enabled on RootShell browse routes; disabled on player and auth-only flows.
bool librarySearchHotkeyEnabledForPath(String path) {
  if (path.startsWith('/player/')) return false;
  if (path.startsWith('/sign-in')) return false;
  if (path.startsWith('/youtube/login')) return false;
  return true;
}

/// Navigates to Library when search is activated from another shell route.
void ensureLibraryRouteForSearch(GoRouter router) {
  final uri = router.state.uri;
  if (!uri.path.startsWith('/library') ||
      librarySourceFromUri(uri) == LibrarySource.cloud) {
    router.go(libraryRouteForSource(LibrarySource.local));
  }
}
