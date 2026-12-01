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
import 'package:enjoy_player/core/routing/not_found_screen.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/ai/presentation/ai_playground_screen.dart';
import 'package:enjoy_player/features/ai/presentation/settings/ai_providers_screen.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/craft/presentation/craft_history_screen.dart';
import 'package:enjoy_player/features/craft/presentation/craft_screen.dart';
import 'package:enjoy_player/features/auth/presentation/profile_edit_screen.dart';
import 'package:enjoy_player/features/auth/presentation/profile_preferences_screen.dart';
import 'package:enjoy_player/features/auth/presentation/profile_screen.dart';
import 'package:enjoy_player/features/credits/presentation/credits_usage_screen.dart';
import 'package:enjoy_player/features/auth/presentation/sign_in_screen.dart';
import 'package:enjoy_player/core/routing/library_source.dart';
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
import 'package:enjoy_player/features/subscription/presentation/subscription_screen.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_editor_screen.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_review_session_screen.dart';
import 'package:enjoy_player/features/vocabulary/presentation/vocabulary_screen.dart';

part 'app_router.g.dart';

/// Nested navigator owned by the app [ShellRoute] (profile pushes, sheets).
final GlobalKey<NavigatorState> enjoyShellNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'shell');

CustomTransitionPage<void> _shellPage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 140),
  );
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
    redirect: (context, state) {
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
    },
    routes: [
      GoRoute(
        name: 'sign-in',
        path: '/sign-in',
        builder: (context, state) => const SignInScreen(),
        routes: [
          GoRoute(
            name: 'sign-in-email',
            path: 'email',
            builder: (context, state) => const EmailEntryScreen(),
          ),
        ],
      ),
      ShellRoute(
        navigatorKey: enjoyShellNavigatorKey,
        observers: [
          shellOverlayObserver,
          leavePlayerObserver,
          shellScreenObserver,
        ],
        builder: (context, state, child) => RootShell(child: child),
        routes: [
          GoRoute(
            name: 'home',
            path: '/',
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-home'),
              child: const HomeScreen(),
            ),
          ),
          GoRoute(
            name: 'discover',
            path: '/discover',
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-discover'),
              child: const DiscoverScreen(),
            ),
            routes: [
              GoRoute(
                name: 'discover-channel',
                path: 'channel/:channelId',
                builder: (context, state) {
                  final channelId = state.pathParameters['channelId']!;
                  return ChannelFeedScreen(channelId: channelId);
                },
              ),
            ],
          ),
          GoRoute(
            name: 'library',
            path: '/library',
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-library'),
              child: const LibraryScreen(),
            ),
          ),
          GoRoute(
            path: '/player/:mediaId',
            pageBuilder: (context, state) {
              final id = state.pathParameters['mediaId']!;
              final launch = PlayerLaunchRequest.fromUri(
                state.uri,
                mediaId: id,
              );
              return CustomTransitionPage<void>(
                key: const ValueKey('player-page'),
                name: state.matchedLocation,
                child: ExpandedPlayerScreen(launch: launch),
                transitionsBuilder:
                    (context, animation, secondaryAnimation, child) {
                      return FadeTransition(
                        opacity: CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        ),
                        child: child,
                      );
                    },
                transitionDuration: const Duration(milliseconds: 220),
                reverseTransitionDuration: const Duration(milliseconds: 180),
              );
            },
            routes: [
              GoRoute(
                name: 'player-edit-transcript',
                path: 'edit-transcript',
                builder: (context, state) => TranscriptEditorScreen(
                  mediaId: state.pathParameters['mediaId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            name: 'youtube-login',
            path: '/youtube/login',
            builder: (context, state) => const YoutubeLoginScreen(),
          ),
          GoRoute(
            name: 'craft',
            path: '/craft',
            builder: (context, state) => const CraftScreen(),
          ),
          GoRoute(
            name: 'craft-history',
            path: '/craft/history',
            builder: (context, state) => const CraftHistoryScreen(),
          ),
          GoRoute(
            name: 'settings',
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            name: 'settings-sync',
            path: '/settings/sync',
            builder: (context, state) => const SyncStatusScreen(),
          ),
          GoRoute(
            name: 'settings-keyboard',
            path: '/settings/keyboard',
            builder: (context, state) => const HotkeysSettingsScreen(),
          ),
          GoRoute(
            name: 'settings-ai-providers',
            path: '/settings/ai-providers',
            builder: (context, state) => const AiProvidersScreen(),
          ),
          GoRoute(
            name: 'settings-network',
            path: '/settings/network',
            builder: (context, state) => const SettingsSectionPageScreen(
              sectionId: SettingsSectionIds.network,
            ),
          ),
          GoRoute(
            name: 'settings-appearance-language',
            path: '/settings/appearance-language',
            builder: (context, state) => const SettingsSectionPageScreen(
              sectionId: SettingsSectionIds.appearanceLanguage,
            ),
          ),
          GoRoute(
            name: 'settings-recording',
            path: '/settings/recording',
            builder: (context, state) => const SettingsSectionPageScreen(
              sectionId: SettingsSectionIds.recording,
            ),
          ),
          GoRoute(
            name: 'settings-developer',
            path: '/settings/developer',
            builder: (context, state) => const SettingsSectionPageScreen(
              sectionId: SettingsSectionIds.developer,
            ),
          ),
          GoRoute(
            name: 'settings-about',
            path: '/settings/about',
            builder: (context, state) => const SettingsSectionPageScreen(
              sectionId: SettingsSectionIds.about,
            ),
          ),
          GoRoute(
            name: 'settings-ai-playground',
            path: '/settings/ai-playground',
            builder: (context, state) => const AiPlaygroundScreen(),
          ),
          GoRoute(
            name: 'profile',
            path: '/profile',
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-profile'),
              child: const ProfileScreen(),
            ),
            routes: [
              GoRoute(
                name: 'profile-edit',
                path: 'edit',
                builder: (context, state) => const ProfileEditScreen(),
              ),
              GoRoute(
                name: 'profile-preferences',
                path: 'preferences',
                builder: (context, state) => const ProfilePreferencesScreen(),
              ),
            ],
          ),
          GoRoute(
            name: 'credits',
            path: kCreditsRoutePath,
            builder: (context, state) => const CreditsUsageScreen(),
          ),
          GoRoute(
            name: 'subscription',
            path: kSubscriptionRoutePath,
            builder: (context, state) => const SubscriptionScreen(),
          ),
          GoRoute(
            name: 'vocabulary',
            path: '/vocabulary',
            builder: (context, state) => const VocabularyScreen(),
          ),
          GoRoute(
            name: 'vocabulary-review',
            path: '/vocabulary/review',
            onExit: (context, state) {
              final session = ProviderScope.containerOf(
                context,
              ).read(vocabularyReviewSessionProvider.notifier);
              if (session.hasActiveSession) {
                session.clear();
              }
              return true;
            },
            builder: (context, state) => const VocabularyReviewSessionScreen(),
          ),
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
  return router;
}
