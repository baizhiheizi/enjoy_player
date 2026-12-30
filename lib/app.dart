/// Root Material app with router + theming.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:enjoy_player/core/network/proxy/proxy_providers.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/analytics/analytics_bootstrap.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart'
    show resolveSupportedDisplayLocale;
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/interaction/enjoy_scroll_behavior.dart';
import 'package:enjoy_player/core/layout/constrained_app_viewport.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/recovery/recovery_actions.dart';
import 'package:enjoy_player/core/recovery/recovery_surface.dart';
import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/routing/app_router.dart';
import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/omarchy_theme_watcher.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/presentation/auth_deep_link_listener.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/hotkeys/presentation/app_hotkeys_keyboard_listener.dart';
import 'package:enjoy_player/features/update/presentation/update_prompt_host.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Backs up + wipes the local database, then invalidates every DB-derived
/// provider so the app recovers in place instead of leaving the user stuck
/// on [RecoverySurface] until they manually relaunch.
///
/// A top-level function (taking [Ref] rather than being a method on
/// [EnjoyApp]'s state) so it can be exercised directly against a plain
/// [ProviderContainer] in tests — real `dart:io` file operations never
/// resolve inside `testWidgets`' fake-async zone when driven through a
/// tapped button's callback, so the meaningful test for this logic runs
/// with a real event loop instead of pumped widget frames.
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

/// Wraps [performRecoveryReset] behind a provider so it can be invoked from
/// a [WidgetRef] (`_errorMaterialApp`'s `onReset` callback) or a plain
/// [ProviderContainer] (tests) alike — neither type implements [Ref]
/// directly, but both support `read`/`invalidate` on a [ProviderListenable],
/// which is all that's needed to reach the real [Ref] supplied internally.
@visibleForTesting
final recoveryResetResultProvider = FutureProvider<RecoveryResetOutcome>(
  performRecoveryReset,
  retry: noProviderRetry,
);

class EnjoyApp extends ConsumerStatefulWidget {
  const EnjoyApp({super.key, @visibleForTesting this.themeBuilder});

  /// When set (widget tests only), skips [buildAppTheme] / Google Fonts fetches.
  @visibleForTesting
  final ThemeData Function()? themeBuilder;

  @override
  ConsumerState<EnjoyApp> createState() => _EnjoyAppState();
}

class _EnjoyAppState extends ConsumerState<EnjoyApp>
    with WidgetsBindingObserver {
  /// Logger for app-lifecycle shutdown.
  static final Logger _log = logNamed('app-shutdown');

  /// Shared by every [MaterialApp] instance built here — including the
  /// loading/error fallbacks, which run before [appPreferencesCtrlProvider]
  /// resolves a locale. Without these, `AppLocalizations.of(context)` (used
  /// by e.g. [RecoverySurface]) returns null and crashes on the very screen
  /// meant to explain a local-database problem to the user.
  static const _fallbackLocalizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ];

  /// Centralized MaterialApp/MaterialApp.router construction for every
  /// branch of [build].
  ///
  /// The loading, error, and router branches all configure the same
  /// fallback localization delegates, supported locales, scaffold
  /// messenger key, and theme; only `home` (loading/error) vs
  /// `routerConfig + locale` (router) differs. Routing all three through
  /// this single factory makes the missing-delegates bug fixed in 8f7d301
  /// [RecoverySurface] crashing on `AppLocalizations.of(context)` in the
  /// loading/error fallbacks structurally impossible to reintroduce.
  ///
  /// Pass `router: null` to build a plain `MaterialApp` with [home];
  /// pass a [GoRouter] to build a `MaterialApp.router` with the supplied
  /// [prefs] as the locale source.
  Widget _baseMaterialApp({
    required ThemeData theme,
    ThemeData? darkTheme,
    ThemeMode themeMode = ThemeMode.system,
    required Widget home,
    GoRouter? router,
    AppPreferencesState? prefs,
  }) {
    if (router != null) {
      return MaterialApp.router(
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: appScaffoldMessengerKey,
        scrollBehavior: const EnjoyScrollBehavior(),
        onGenerateTitle: (ctx) => AppLocalizations.of(ctx)!.appTitle,
        theme: theme,
        darkTheme: darkTheme ?? theme,
        themeMode: themeMode,
        locale: prefs?.locale,
        localeResolutionCallback: resolveSupportedDisplayLocale,
        localizationsDelegates: _fallbackLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: _shellBuilder,
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: appScaffoldMessengerKey,
      scrollBehavior: const EnjoyScrollBehavior(),
      theme: theme,
      darkTheme: darkTheme ?? theme,
      themeMode: themeMode,
      localeResolutionCallback: resolveSupportedDisplayLocale,
      localizationsDelegates: _fallbackLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
  }

  /// Wraps the router-configured app in its system-chrome overlay,
  /// deep-link listener, update prompt, and (on desktop) hotkey listener.
  /// Only the router variant needs a `builder`; the loading + error
  /// fallbacks render their `home` directly.
  Widget _shellBuilder(BuildContext context, Widget? child) {
    final brightness = Theme.of(context).brightness;
    final overlayStyle = enjoySystemUiOverlayStyle(brightness);
    final viewport = ConstrainedAppViewport(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    final hosted = AuthDeepLinkListener(
      child: UpdatePromptHost(child: viewport),
    );
    return isDesktop ? AppHotkeysKeyboardListener(child: hosted) : hosted;
  }

  Widget _loadingBranch(
    ThemeData theme,
    ThemeData darkTheme,
    ThemeMode themeMode,
  ) {
    return _baseMaterialApp(
      theme: theme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      home: const ConstrainedAppViewport(
        child: Scaffold(body: Center(child: SkeletonAppBootstrap())),
      ),
    );
  }

  Widget _errorBranch(
    ThemeData theme,
    ThemeData darkTheme,
    ThemeMode themeMode,
    Object error,
    StackTrace? stack,
  ) {
    final isDb = isUnrecoverableDatabaseError(error);
    return _baseMaterialApp(
      theme: theme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      home: isDb
          ? RecoverySurface(
              error: error,
              stack: stack,
              onReset: () {
                ref.invalidate(recoveryResetResultProvider);
                return ref.read(recoveryResetResultProvider.future);
              },
            )
          : ConstrainedAppViewport(
              child: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (ctx) =>
                        Text(AppLocalizations.of(ctx)!.errorGenericLoadFailed),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _routerBranch({
    required GoRouter router,
    required ThemeData theme,
    required ThemeData darkTheme,
    required ThemeMode themeMode,
    required AppPreferencesState prefs,
  }) {
    return _baseMaterialApp(
      theme: theme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      home: const SizedBox.shrink(),
      router: router,
      prefs: prefs,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(ref.read(analyticsInitProvider.future));
    unawaited(ref.read(networkProxySettingsProvider.future));
    ref.read(accountAudioCachePurgeProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final authProj = ref.watch(
      authCtrlProvider.select(
        (auth) => (
          bootstrapping: auth.isLoading && !auth.hasValue,
          signedIn: auth.value is AuthSignedIn,
        ),
      ),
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
    final effectiveLocale = prefsProj.locale;
    final themeMode = prefsProj.themeMode ?? ThemeMode.system;
    final hasResolved = prefsProj.hasValue;

    final overrideTheme = widget.themeBuilder?.call();
    final omarchyPalette =
        overrideTheme == null && themeMode == ThemeMode.system
        ? ref.watch(omarchyPaletteProvider).value
        : null;
    final omarchyTheme = omarchyPalette != null
        ? buildOmarchyAppTheme(omarchyPalette, locale: effectiveLocale)
        : null;
    final lightTheme =
        overrideTheme ??
        omarchyTheme ??
        buildAppTheme(Brightness.light, effectiveLocale);
    final darkTheme = themeMode == ThemeMode.light
        ? lightTheme
        : (overrideTheme ??
              omarchyTheme ??
              buildAppTheme(Brightness.dark, effectiveLocale));

    if (prefsProj.hasError && !hasResolved) {
      final prefsAsync = ref.read(appPreferencesCtrlProvider);
      return _errorBranch(
        lightTheme,
        darkTheme,
        themeMode,
        prefsAsync.error!,
        prefsAsync.stackTrace,
      );
    }

    if (prefsProj.isLoading && !hasResolved) {
      return _loadingBranch(lightTheme, darkTheme, themeMode);
    }

    if (authProj.bootstrapping) {
      return _loadingBranch(lightTheme, darkTheme, themeMode);
    }

    return _routerBranch(
      router: router,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      prefs: AppPreferencesState(locale: effectiveLocale, themeMode: themeMode),
    );
  }
}
