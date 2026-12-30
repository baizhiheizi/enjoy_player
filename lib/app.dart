/// Root Material app with persistent router, memoized themes, and bootstrap hosts.
library;

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/analytics/analytics_bootstrap.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart'
    show resolveSupportedDisplayLocale;
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/interaction/enjoy_scroll_behavior.dart';
import 'package:enjoy_player/core/layout/constrained_app_viewport.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/platform/device_form_factor.dart';
import 'package:enjoy_player/core/recovery/recovery_actions.dart';
import 'package:enjoy_player/core/recovery/recovery_surface.dart';
import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/omarchy_theme_watcher.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/presentation/auth_deep_link_listener.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/hotkeys/presentation/app_hotkeys_keyboard_listener.dart';
import 'package:enjoy_player/features/player/application/linux_desktop_player_integration.dart';
import 'package:enjoy_player/features/player/application/player_state_providers.dart';
import 'package:enjoy_player/features/sync/application/sync_controller.dart';
import 'package:enjoy_player/features/update/presentation/update_prompt_host.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final Logger _recoveryLog = logNamed('app-recovery');

/// Eagerly binds account-session sign-out / switch cleanup to disk audio
/// caches so stale files are purged even if lazy cache providers were never
/// read during the current process lifetime.
final accountAudioCachePurgeProvider = Provider<void>((ref) {
  setActiveDefaultAudioCacheScope(ref.read(accountSessionCtrlProvider).userId);
  ref.listen(accountSessionCtrlProvider, (prev, next) {
    final prevUserId = prev?.userId;
    final nextUserId = next.userId;
    setActiveDefaultAudioCacheScope(nextUserId);
    if (prevUserId != null && nextUserId != prevUserId) {
      unawaited(clearDefaultAccountAudioCaches(keepScope: nextUserId));
    }
  });
});

/// Watches app-level background daemons outside route shells.
final appBootstrapProvider = Provider<void>((ref) {
  ref.watch(syncCtrlProvider);
  ref.watch(linuxDesktopIntegrationProvider);
  ref.watch(discoverFeedRefreshSchedulerProvider);
});

/// Memoized light [ThemeData] keyed on locale, theme mode, and Omarchy palette.
final appLightThemeProvider = Provider<ThemeData>((ref) {
  final locale = ref.watch(
    appPreferencesCtrlProvider.select((async) => async.value?.locale),
  );
  final themeMode = ref.watch(
    appPreferencesCtrlProvider.select(
      (async) => async.value?.themeMode ?? ThemeMode.system,
    ),
  );
  final omarchyPalette = themeMode == ThemeMode.system
      ? ref.watch(omarchyPaletteProvider.select((async) => async.value))
      : null;
  if (omarchyPalette != null) {
    return buildOmarchyAppTheme(omarchyPalette, locale: locale);
  }
  return buildAppTheme(Brightness.light, locale);
});

/// Memoized dark [ThemeData] keyed on locale, theme mode, and Omarchy palette.
final appDarkThemeProvider = Provider<ThemeData>((ref) {
  final themeMode = ref.watch(
    appPreferencesCtrlProvider.select(
      (async) => async.value?.themeMode ?? ThemeMode.system,
    ),
  );
  if (themeMode == ThemeMode.light) {
    return ref.watch(appLightThemeProvider);
  }
  final locale = ref.watch(
    appPreferencesCtrlProvider.select((async) => async.value?.locale),
  );
  final omarchyPalette = themeMode == ThemeMode.system
      ? ref.watch(omarchyPaletteProvider.select((async) => async.value))
      : null;
  if (omarchyPalette != null) {
    return buildOmarchyAppTheme(omarchyPalette, locale: locale);
  }
  return buildAppTheme(Brightness.dark, locale);
});

/// Backs up and wipes the local database, then invalidates DB-derived providers.
Future<RecoveryResetOutcome> performRecoveryReset(Ref ref) async {
  try {
    await closeAndClearAllAppDatabases();
  } on Object catch (e, st) {
    _recoveryLog.fine(
      'closeAndClearAllAppDatabases failed during reset',
      e,
      st,
    );
  }

  final outcome = await resetLocalLibraryWithBackup();
  if (outcome == RecoveryResetOutcome.success) {
    ref.invalidate(deviceGlobalAppDatabaseProvider);
    ref.invalidate(appDatabaseProvider);
    ref.invalidate(appPreferencesCtrlProvider);
  }
  return outcome;
}

/// Wraps [performRecoveryReset] so widgets and tests share one reset entry point.
@visibleForTesting
final recoveryResetResultProvider = FutureProvider<RecoveryResetOutcome>(
  performRecoveryReset,
  retry: noProviderRetry,
);

class EnjoyApp extends ConsumerStatefulWidget {
  const EnjoyApp({
    super.key,
    @visibleForTesting this.themeBuilder,
    @visibleForTesting this.initialLinkLoader,
    @visibleForTesting this.linkStream,
  });

  /// When set (widget tests only), skips [buildAppTheme] / Google Fonts fetches.
  @visibleForTesting
  final ThemeData Function()? themeBuilder;

  @visibleForTesting
  final Future<Uri?> Function()? initialLinkLoader;

  @visibleForTesting
  final Stream<Uri>? linkStream;

  @override
  ConsumerState<EnjoyApp> createState() => _EnjoyAppState();
}

class _EnjoyAppState extends ConsumerState<EnjoyApp>
    with WidgetsBindingObserver {
  static final Logger _log = logNamed('app-shutdown');
  static final Logger _orientationLog = logNamed('orientation');

  static const _fallbackLocalizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ];

  ThemeData? _overrideTheme;
  bool _orientationPolicyApplied = false;
  bool _orientationPolicyInFlight = false;

  @override
  void initState() {
    super.initState();
    _overrideTheme = widget.themeBuilder?.call();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_applyDeviceOrientationPolicy());
    unawaited(ref.read(analyticsInitProvider.future));
    unawaited(ref.read(networkProxySettingsProvider.future));
    ref.read(accountAudioCachePurgeProvider);
  }

  @override
  void didUpdateWidget(covariant EnjoyApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeBuilder != widget.themeBuilder) {
      _overrideTheme = widget.themeBuilder?.call();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!_orientationPolicyApplied) {
      unawaited(_applyDeviceOrientationPolicy());
    }
  }

  Future<void> _applyDeviceOrientationPolicy() async {
    if (_orientationPolicyApplied || _orientationPolicyInFlight) return;
    _orientationPolicyInFlight = true;
    try {
      final views = WidgetsBinding.instance.platformDispatcher.views;
      if (views.isEmpty) return;

      final shortest = logicalShortestSideFromView(views.first);
      final formFactor = resolveDeviceFormFactor(
        platform: defaultTargetPlatform,
        shortestSideLogical: shortest,
      );
      if (formFactor == null) return;

      await applyPreferredOrientationsForFormFactor(formFactor);
      _orientationPolicyApplied = true;
    } on Object catch (e, st) {
      _orientationPolicyApplied = true;
      _orientationLog.warning('orientation policy failed', e, st);
    } finally {
      _orientationPolicyInFlight = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      ref.read(systemProxyCoordinatorProvider).setAppLifecyclePaused(false);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      ref.read(systemProxyCoordinatorProvider).setAppLifecyclePaused(true);
    }
    if (state == AppLifecycleState.detached) {
      unawaited(
        closeAndClearAllAppDatabases().catchError((
          Object error,
          StackTrace st,
        ) {
          _log.warning(
            'shutdown: closeAndClearAllAppDatabases failed',
            error,
            st,
          );
        }),
      );
    }
  }

  Widget _errorContent(Object error, StackTrace? stack) {
    if (isUnrecoverableDatabaseError(error)) {
      return Navigator(
        onDidRemovePage: (_) {},
        pages: [
          MaterialPage<void>(
            key: const ValueKey<String>('recovery-surface'),
            child: RecoverySurface(
              error: error,
              stack: stack,
              onReset: () {
                ref.invalidate(recoveryResetResultProvider);
                return ref.read(recoveryResetResultProvider.future);
              },
            ),
          ),
        ],
      );
    }
    return ConstrainedAppViewport(
      child: Scaffold(
        body: Center(
          child: Builder(
            builder: (ctx) =>
                Text(AppLocalizations.of(ctx)!.errorGenericLoadFailed),
          ),
        ),
      ),
    );
  }

  Widget _shellBuilder(
    BuildContext context,
    Widget? child, {
    required bool showError,
    required bool showLoading,
  }) {
    final Widget content;
    if (showError) {
      final prefsAsync = ref.read(appPreferencesCtrlProvider);
      content = _errorContent(prefsAsync.error!, prefsAsync.stackTrace);
    } else if (showLoading) {
      content = const ConstrainedAppViewport(
        child: Scaffold(body: Center(child: SkeletonAppBootstrap())),
      );
    } else {
      final overlayStyle = enjoySystemUiOverlayStyle(
        Theme.of(context).brightness,
      );
      final viewport = _AppBootstrapHost(
        child: ConstrainedAppViewport(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      );
      content = UpdatePromptHost(
        isPlaybackActive: () =>
            ref.read(playerIsPlayingProvider).value ?? false,
        child: viewport,
      );
    }

    final showReadyChrome = !showError && !showLoading;
    final body = showReadyChrome && isDesktop
        ? AppHotkeysKeyboardListener(child: content)
        : content;

    return AuthDeepLinkListener(
      key: const ValueKey<String>('auth-deep-link-listener'),
      // ignore: invalid_use_of_visible_for_testing_member
      initialLinkLoader: widget.initialLinkLoader,
      // ignore: invalid_use_of_visible_for_testing_member
      linkStream: widget.linkStream,
      child: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authBootstrapping = ref.watch(
      authCtrlProvider.select((auth) => auth.isLoading && !auth.hasValue),
    );
    final router = ref.watch(appRouterProvider);
    final prefsProj = ref.watch(
      appPreferencesCtrlProvider.select((async) {
        final v = async.value;
        return (
          hasError: async.hasError,
          isLoading: async.isLoading,
          hasValue: v != null,
          locale: v?.locale,
          themeMode: v?.themeMode,
        );
      }),
    );

    final themeMode = prefsProj.themeMode ?? ThemeMode.system;
    final overrideTheme = _overrideTheme;
    final lightTheme = overrideTheme ?? ref.watch(appLightThemeProvider);
    final darkTheme = overrideTheme ?? ref.watch(appDarkThemeProvider);
    final showError = prefsProj.hasError && !prefsProj.hasValue;
    final showLoading =
        !showError &&
        ((prefsProj.isLoading && !prefsProj.hasValue) || authBootstrapping);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: appScaffoldMessengerKey,
      scrollBehavior: const EnjoyScrollBehavior(),
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      locale: prefsProj.locale,
      localeResolutionCallback: resolveSupportedDisplayLocale,
      localizationsDelegates: _fallbackLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) => _shellBuilder(
        context,
        child,
        showError: showError,
        showLoading: showLoading,
      ),
    );
  }
}

class _AppBootstrapHost extends ConsumerWidget {
  const _AppBootstrapHost({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appBootstrapProvider);
    return child;
  }
}
