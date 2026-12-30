part of 'app_router.dart';

CustomTransitionPage<void> _shellPage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        enjoyFadeSlideTransition(
          animation,
          child,
          begin: const Offset(0, 0.02),
        ),
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 140),
  );
}

CustomTransitionPage<void> _playerPage(GoRouterState state) {
  final id = state.pathParameters['mediaId']!;
  final launch = PlayerLaunchRequest.fromUri(state.uri, mediaId: id);
  return CustomTransitionPage<void>(
    key: const ValueKey('player-page'),
    name: state.matchedLocation,
    child: ExpandedPlayerScreen(launch: launch),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: child,
      );
    },
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
  );
}

List<RouteBase> _signInRoutes() => [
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
];

List<RouteBase> _primaryShellRoutes() => [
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
];

List<RouteBase> _playerRoutes() => [
  GoRoute(
    path: '/player/:mediaId',
    pageBuilder: (context, state) => _playerPage(state),
    routes: [
      GoRoute(
        name: 'player-edit-transcript',
        path: 'edit-transcript',
        builder: (context, state) =>
            TranscriptEditorScreen(mediaId: state.pathParameters['mediaId']!),
      ),
      GoRoute(
        name: 'player-craft',
        path: 'craft',
        builder: (context, state) =>
            CraftScreen(returnContext: parseCraftReturnContext(state.uri)),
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
    path: kCraftBottomNavRoutePath,
    redirect: (_, state) => redirectLegacyCraft(state.uri),
    builder: (_, _) => const CraftScreen(),
  ),
];

List<RouteBase> _settingsRoutes() => [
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
    builder: (context, state) =>
        const SettingsSectionPageScreen(sectionId: SettingsSectionIds.network),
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
    builder: (context, state) =>
        const SettingsSectionPageScreen(sectionId: SettingsSectionIds.about),
  ),
  GoRoute(
    name: 'settings-ai-playground',
    path: '/settings/ai-playground',
    builder: (context, state) => const AiPlaygroundScreen(),
  ),
];

List<RouteBase> _profileRoutes() => [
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
    name: 'pronunciation',
    path: kPronunciationRoutePath,
    builder: (context, state) => const PronunciationCheckupScreen(),
  ),
];

List<RouteBase> _vocabularyRoutes() => [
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
        listen: false,
      ).read(vocabularyReviewSessionProvider.notifier);
      if (session.hasActiveSession) {
        session.clear();
      }
      return true;
    },
    builder: (context, state) => const VocabularyReviewSessionScreen(),
  ),
];
