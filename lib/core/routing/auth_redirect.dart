/// Pure auth-gate redirect rules for [GoRouter] (login-only app access).
library;

import 'package:enjoy_player/core/application/app_links.dart';
import 'package:enjoy_player/core/routing/route_paths.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Routes reachable without a signed-in Enjoy account session.
const signInAllowlistedLocations = <String>{
  AppRoutes.signIn,
  AppRoutes.signInEmail,
};

/// Returns `true` when [matchedLocation] is the sign-in hub or email OTP sub-route.
bool isSignInAllowlisted(String matchedLocation) {
  return signInAllowlistedLocations.contains(matchedLocation);
}

/// Matches the location go_router derives if the OS ever auto-forwards the
/// custom-scheme PKCE redirect (`enjoyplayer://auth/callback`) as an initial
/// route before `AuthDeepLinkListener` can process it via app_links.
///
/// go_router's top-level redirect only sees the URI's `path` component, so
/// `enjoyplayer://auth/callback?code=...&state=...` becomes matchedLocation
/// `/callback`. No app route is registered at that path; treat it like `/`
/// so users land on home (or sign-in, if the token exchange hasn't finished
/// yet) instead of a "Page not found" screen.
bool isNativeAuthCallbackArtifact(String matchedLocation) =>
    matchedLocation == '/callback';

/// Matches the location go_router derives for `enjoyplayer://checkout/return`.
bool isCheckoutReturnArtifact(String matchedLocation) =>
    matchedLocation == '/return' || matchedLocation == '/return/';

/// Whether [uri] is the native checkout-return deep link.
bool isCheckoutReturnUri(Uri uri) =>
    uri.scheme == kEnjoyPlayerUrlScheme &&
    uri.host == 'checkout' &&
    (uri.path == '/return' || uri.path == '/return/');

/// Maps a checkout return deep-link URI to the in-app billing destination.
String checkoutReturnTarget(Uri uri) =>
    uri.queryParameters['kind'] == 'credits_package'
    ? kCreditsRoutePath
    : kSubscriptionRoutePath;

/// Resolves a redirect target when [matchedLocation] is the checkout return
/// artifact, or returns `null` for all other locations.
String? resolveCheckoutReturnRedirect({
  required String matchedLocation,
  required Uri uri,
  required AsyncValue<AuthState> auth,
}) {
  if (!isCheckoutReturnArtifact(matchedLocation)) return null;
  final target = checkoutReturnTarget(uri);
  return resolveAuthRedirect(matchedLocation: target, auth: auth) ?? target;
}

/// Returns `true` when the user has an active Enjoy account session.
bool isAuthenticated(AuthState? state) => state is AuthSignedIn;

/// Encodes a protected path into the sign-in `from` query value.
String encodeSignInFrom(String matchedLocation) {
  switch (matchedLocation) {
    case AppRoutes.profile:
      return 'profile';
    case kCreditsRoutePath:
      return 'credits';
    case kSubscriptionRoutePath:
      return 'subscription';
    case AppRoutes.profileEdit:
      return 'profile_edit';
    case AppRoutes.profilePreferences:
      return 'profile_preferences';
    default:
      return Uri.encodeComponent(matchedLocation);
  }
}

/// Builds `/sign-in` with an optional `from` query for post-auth navigation.
String buildSignInRedirect(String matchedLocation) {
  if (matchedLocation == AppRoutes.signIn) return AppRoutes.signIn;
  final from = encodeSignInFrom(matchedLocation);
  return '${AppRoutes.signIn}?from=$from';
}

/// Resolves the post-sign-in navigation target from a `from` query parameter.
String resolvePostSignInPath(String? from) {
  final trimmed = from?.trim();
  if (trimmed == null || trimmed.isEmpty) return AppRoutes.home;
  switch (trimmed) {
    case 'profile':
      return AppRoutes.profile;
    case 'credits':
      return kCreditsRoutePath;
    case 'subscription':
      return kSubscriptionRoutePath;
    case 'profile_edit':
      return AppRoutes.profileEdit;
    case 'profile_preferences':
      return AppRoutes.profilePreferences;
    default:
      final decoded = Uri.decodeComponent(trimmed);
      if (decoded.startsWith('/') &&
          !decoded.startsWith('//') &&
          !decoded.startsWith(AppRoutes.signIn)) {
        return decoded;
      }
      return AppRoutes.home;
  }
}

/// Auth redirect target, or `null` when [matchedLocation] should render as-is.
///
/// Platform-specific redirects (cloud library alias, keyboard settings, etc.)
/// are handled in [app_router.dart] before this helper runs.
///
/// While [auth] is loading the answer is `null` for every location: the
/// initial load is local-only (secure-storage reads), and an in-flight
/// rebuild keeps its previous value, so waiting avoids bouncing a returning
/// signed-in user through `/sign-in` and preserves cold-start deep links
/// (a deep-linked `/player/:id` would otherwise be rewritten to
/// `/sign-in?from=…` and dropped once the load resolves). The boot skeleton
/// in `app.dart` covers the first-load window; [AuthState] errors still
/// redirect like a signed-out user so a broken load cannot strand the user.
///
/// When signed in on an allowlisted sign-in route, [uri]'s `from` query
/// parameter is resolved here as the single source of truth for post-auth
/// navigation.
String? resolveAuthRedirect({
  required String matchedLocation,
  Uri? uri,
  required AsyncValue<AuthState> auth,
}) {
  if (isSignInAllowlisted(matchedLocation)) {
    if (auth.isLoading || auth.hasError) return null;
    if (isAuthenticated(auth.value)) {
      return resolvePostSignInPath(uri?.queryParameters['from']);
    }
    return null;
  }

  if (auth.isLoading) return null;

  if (auth.hasError) {
    return buildSignInRedirect(matchedLocation);
  }

  if (isAuthenticated(auth.value)) return null;

  return buildSignInRedirect(matchedLocation);
}
