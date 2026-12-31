/// Route guards and focus orchestration for library search (`/` hotkey).
library;

import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/features/library/application/library_search_focus_provider.dart';
import 'package:enjoy_player/features/library/application/library_search_route_guard.dart';
import 'package:flutter/scheduler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

export 'library_search_route_guard.dart';

/// Hotkey handler: go to Library (if needed), then pulse focus request.
///
/// [read] is a `ref.read` tear-off — a [WidgetRef] from the widget tree or a
/// [ProviderContainer] in tests / the hotkey command interface.
void requestLibrarySearchFocus(
  T Function<T>(ProviderListenable<T> provider) read,
) {
  final router = read(appRouterProvider);
  final path = router.state.uri.path;
  if (!librarySearchHotkeyEnabledForPath(path)) return;

  ensureLibraryRouteForSearch(router);

  SchedulerBinding.instance.scheduleFrameCallback((_) {
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      read(librarySearchFocusRequestProvider.notifier).pulse();
    });
  });
}
