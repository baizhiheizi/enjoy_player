/// go_router configuration with persistent shell (mini player).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/analytics/analytics.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/player/player_surface_overlay_coordinator.dart';
import 'package:enjoy_player/core/player/player_surface_overlay_navigator_observer.dart';
import 'package:enjoy_player/core/routing/auth_redirect.dart';
import 'package:enjoy_player/core/routing/auth_router_tick.dart';
import 'package:enjoy_player/core/routing/library_source.dart';
import 'package:enjoy_player/core/routing/not_found_screen.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_fade_slide_transition.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/ai/presentation/ai_playground_screen.dart';
import 'package:enjoy_player/features/ai/presentation/settings/ai_providers_screen.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/presentation/profile_edit_screen.dart';
import 'package:enjoy_player/features/auth/presentation/profile_preferences_screen.dart';
import 'package:enjoy_player/features/auth/presentation/profile_screen.dart';
import 'package:enjoy_player/features/auth/presentation/sign_in_screen.dart';
import 'package:enjoy_player/features/craft/domain/craft_route.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_screen.dart';
import 'package:enjoy_player/features/discover/presentation/channel_feed_screen.dart';
import 'package:enjoy_player/features/discover/presentation/discover_screen.dart';
import 'package:enjoy_player/features/library/presentation/home_screen.dart';
import 'package:enjoy_player/features/library/presentation/library_screen.dart';
import 'package:enjoy_player/features/player/application/leave_player_route_observer.dart';
import 'package:enjoy_player/features/player/application/leave_player_session.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/player_launch_request.dart';
import 'package:enjoy_player/features/player/presentation/expanded_player_screen.dart';
import 'package:enjoy_player/features/player/presentation/root_shell.dart';
import 'package:enjoy_player/features/player/presentation/youtube_login_screen.dart';
import 'package:enjoy_player/features/settings/domain/settings_search_entry.dart';
import 'package:enjoy_player/features/settings/presentation/hotkeys_settings_screen.dart';
import 'package:enjoy_player/features/settings/presentation/settings_screen.dart';
import 'package:enjoy_player/features/settings/presentation/settings_section_page.dart';
import 'package:enjoy_player/features/settings/presentation/sync_status_screen.dart';
import 'package:enjoy_player/features/speech_dna/presentation/pronunciation_checkup_screen.dart';
import 'package:enjoy_player/features/subscription/presentation/subscription_screen.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_editor_screen.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_review_session_screen.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_screen.dart';

part 'app_router.g.dart';
part 'app_router_routes.dart';

/// Nested navigator owned by the app [ShellRoute] (profile pushes, sheets).
final GlobalKey<NavigatorState> enjoyShellNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'shell');

String? _resolveAppRedirect(Ref ref, GoRouterState state) {
  final checkoutRedirect = resolveCheckoutReturnRedirect(
    matchedLocation: state.matchedLocation,
    uri: state.uri,
    auth: ref.read(authCtrlProvider),
  );
  if (checkoutRedirect != null) return checkoutRedirect;

  final loc = isNativeAuthCallbackArtifact(state.matchedLocation)
      ? '/'
      : state.matchedLocation;

  if (kReleaseMode && loc.startsWith('/settings/ai-playground')) {
    return '/settings';
  }
  if (kReleaseMode && loc.startsWith('/settings/developer')) {
    return '/settings';
  }
  if (loc.startsWith('/settings/keyboard') && !isDesktop) {
    return '/settings';
  }
  if (loc == '/cloud' || loc.startsWith('/cloud/')) {
    return libraryRouteForSource(LibrarySource.cloud);
  }
  if (loc == '/settings' &&
      state.uri.queryParameters['section'] == 'keyboard') {
    return isDesktop ? '/settings/keyboard' : null;
  }

  final auth = ref.read(authCtrlProvider);
  return resolveAuthRedirect(matchedLocation: loc, auth: auth);
}

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final authTick = ref.watch(authRouterTickProvider);
  PlayerSurfaceOverlayCoordinator coordinator() =>
      ref.read(playerSurfaceOverlayCoordinatorProvider.notifier);
  final rootOverlayObserver = PlayerSurfaceOverlayNavigatorObserver(
    coordinator: coordinator,
  );
  final shellOverlayObserver = PlayerSurfaceOverlayNavigatorObserver(
    coordinator: coordinator,
  );
  final leavePlayerObserver = LeavePlayerRouteObserver(
    onLeftPlayerRoute: () =>
        scheduleMicrotask(() => unawaited(clearLivePlaybackSession(ref))),
  );
  final rootScreenObserver = AnalyticsScreenObserver(
    ref.read(analyticsProvider),
  );
  final shellScreenObserver = AnalyticsScreenObserver(
    ref.read(analyticsProvider),
  );
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: authTick,
    observers: [rootOverlayObserver, rootScreenObserver],
    errorBuilder: (context, state) => NotFoundScreen(uri: state.uri),
    redirect: (context, state) => _resolveAppRedirect(ref, state),
    routes: [
      ..._signInRoutes(),
      ShellRoute(
        navigatorKey: enjoyShellNavigatorKey,
        observers: [
          shellOverlayObserver,
          leavePlayerObserver,
          shellScreenObserver,
        ],
        builder: (context, state, child) => RootShell(child: child),
        routes: [
          ..._primaryShellRoutes(),
          ..._playerRoutes(),
          ..._settingsRoutes(),
          ..._profileRoutes(),
          ..._vocabularyRoutes(),
        ],
      ),
    ],
  );

  ref.listen<bool>(
    playerControllerProvider.select((session) => session != null),
    (previous, sessionActive) {
      if (!sessionActive) return;
      if (router.state.uri.path.startsWith('/player/')) return;
      scheduleMicrotask(() => unawaited(clearLivePlaybackSession(ref)));
    },
  );
  ref.onDispose(router.dispose);
  return router;
}
