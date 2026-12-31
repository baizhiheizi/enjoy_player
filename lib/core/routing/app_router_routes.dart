part of 'app_router.dart';

CustomTransitionPage<void> _shellPage({
  required LocalKey key,
  required String name,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    name: name,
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
    name: 'player',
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
    path: AppRoutes.signIn,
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

List<RouteBase> _primaryShellRoutes({
  required ShellBranchController branchController,
  required Analytics analytics,
}) => [
  StatefulShellRoute.indexedStack(
    builder: (context, state, navigationShell) {
      branchController.attach(navigationShell);
      return navigationShell;
    },
    branches: [
      StatefulShellBranch(
        observers: [AnalyticsScreenObserver(analytics)],
        routes: [
          GoRoute(
            name: 'home',
            path: AppRoutes.home,
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-home'),
              name: 'home',
              child: const HomeScreen(),
            ),
          ),
        ],
      ),
      StatefulShellBranch(
        observers: [AnalyticsScreenObserver(analytics)],
        routes: [
          GoRoute(
            name: 'discover',
            path: AppRoutes.discover,
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-discover'),
              name: 'discover',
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
        ],
      ),
      StatefulShellBranch(
        observers: [AnalyticsScreenObserver(analytics)],
        routes: [
          GoRoute(
            name: 'library',
            path: AppRoutes.library,
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-library'),
              name: 'library',
              child: const LibraryScreen(),
            ),
          ),
        ],
      ),
      StatefulShellBranch(
        observers: [AnalyticsScreenObserver(analytics)],
        routes: [
          GoRoute(
            name: 'profile',
            path: AppRoutes.profile,
            pageBuilder: (context, state) => _shellPage(
              key: const ValueKey<String>('shell-profile'),
              name: 'profile',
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
                redirect: (_, _) => AppRoutes.settings,
              ),
            ],
          ),
        ],
      ),
    ],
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
    path: AppRoutes.youtubeLogin,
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
    path: AppRoutes.settings,
    builder: (context, state) => const SettingsScreen(),
  ),
  GoRoute(
    name: 'settings-sync',
    path: AppRoutes.settingsSync,
    builder: (context, state) => const SyncStatusScreen(),
  ),
  GoRoute(
    name: 'settings-keyboard',
    path: AppRoutes.settingsKeyboard,
    builder: (context, state) => const HotkeysSettingsScreen(),
  ),
  GoRoute(
    name: 'settings-ai-providers',
    path: AppRoutes.settingsAiProviders,
    builder: (context, state) => const AiProvidersScreen(),
  ),
  GoRoute(
    name: 'settings-learning-language',
    path: AppRoutes.settingsLearningLanguage,
    builder: (context, state) => const SettingsSectionPageScreen(
      sectionId: SettingsSectionIds.learningLanguage,
    ),
  ),
  GoRoute(
    name: 'settings-appearance-device',
    path: AppRoutes.settingsAppearanceDevice,
    builder: (context, state) => const SettingsSectionPageScreen(
      sectionId: SettingsSectionIds.appearanceDevice,
    ),
  ),
  GoRoute(
    name: 'settings-sync-services',
    path: AppRoutes.settingsSyncServices,
    builder: (context, state) => const SettingsSectionPageScreen(
      sectionId: SettingsSectionIds.syncServices,
    ),
  ),
  GoRoute(
    name: 'settings-account-security',
    path: AppRoutes.settingsAccountSecurity,
    builder: (context, state) => const SettingsSectionPageScreen(
      sectionId: SettingsSectionIds.accountSecurity,
    ),
  ),
  GoRoute(
    name: 'settings-privacy-about',
    path: AppRoutes.settingsPrivacyAbout,
    builder: (context, state) => const SettingsSectionPageScreen(
      sectionId: SettingsSectionIds.privacyAbout,
    ),
  ),
  GoRoute(
    name: 'settings-network',
    path: AppRoutes.settingsNetwork,
    redirect: (_, _) => AppRoutes.settingsSyncServices,
  ),
  GoRoute(
    name: 'settings-appearance-language',
    path: AppRoutes.settingsAppearanceLanguage,
    redirect: (_, _) => AppRoutes.settingsLearningLanguage,
  ),
  GoRoute(
    name: 'settings-recording',
    path: AppRoutes.settingsRecording,
    redirect: (_, _) => AppRoutes.settingsAppearanceDevice,
  ),
  GoRoute(
    name: 'settings-developer',
    path: AppRoutes.settingsDeveloper,
    builder: (context, state) => const SettingsSectionPageScreen(
      sectionId: SettingsSectionIds.developer,
    ),
  ),
  GoRoute(
    name: 'settings-about',
    path: AppRoutes.settingsAbout,
    redirect: (_, _) => AppRoutes.settingsPrivacyAbout,
  ),
  GoRoute(
    name: 'settings-ai-playground',
    path: AppRoutes.settingsAiPlayground,
    builder: (context, state) => const AiPlaygroundScreen(),
  ),
];

List<RouteBase> _profileRoutes() => [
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
    path: AppRoutes.vocabulary,
    builder: (context, state) => const VocabularyScreen(),
  ),
  GoRoute(
    name: 'vocabulary-review',
    path: AppRoutes.vocabularyReview,
    onExit: (context, state) {
      final session = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(vocabularyReviewSessionProvider.notifier);
      if (session.hasActiveSession()) {
        session.clear();
      }
      return true;
    },
    builder: (context, state) => const VocabularyReviewSessionScreen(),
  ),
];
