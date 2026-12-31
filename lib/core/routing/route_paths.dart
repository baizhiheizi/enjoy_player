/// Typed route paths and builders shared across router and UI call sites.
library;

import 'package:enjoy_player/domain/craft_route.dart';

const kCreditsRoutePath = '/credits';
const kSubscriptionRoutePath = '/subscription';
const kPronunciationRoutePath = '/pronunciation';

/// Zero-codegen canonical paths and builders for Enjoy Player routes.
abstract final class AppRoutes {
  static const home = '/';
  static const homeSample = '/?sample=1';
  static const signIn = '/sign-in';
  static const signInEmail = '/sign-in/email';
  static const discover = '/discover';
  static const library = '/library';
  static const libraryCloud = '/library?source=cloud';
  static const cloud = '/cloud';
  static const youtubeLogin = '/youtube/login';
  static const craft = kCraftBottomNavRoutePath;
  static const settings = '/settings';
  static const settingsSync = '/settings/sync';
  static const settingsKeyboard = '/settings/keyboard';
  static const settingsAiProviders = '/settings/ai-providers';
  static const settingsLearningLanguage = '/settings/learning-language';
  static const settingsAppearanceDevice = '/settings/appearance-device';
  static const settingsSyncServices = '/settings/sync-services';
  static const settingsAccountSecurity = '/settings/account-security';
  static const settingsPrivacyAbout = '/settings/privacy-about';
  static const settingsNetwork = '/settings/network';
  static const settingsAppearanceLanguage = '/settings/appearance-language';
  static const settingsRecording = '/settings/recording';
  static const settingsDeveloper = '/settings/developer';
  static const settingsAbout = '/settings/about';
  static const settingsAiPlayground = '/settings/ai-playground';
  static const profile = '/profile';
  static const profileEdit = '/profile/edit';
  static const profilePreferences = '/profile/preferences';
  static const credits = kCreditsRoutePath;
  static const subscription = kSubscriptionRoutePath;
  static const pronunciation = kPronunciationRoutePath;
  static const vocabulary = '/vocabulary';
  static const vocabularyReview = '/vocabulary/review';

  /// Builds `/sign-in` preserving a decoded `from` query value when present.
  static String signInWithRawFrom(String? from) {
    final trimmed = from?.trim();
    if (trimmed == null || trimmed.isEmpty) return signIn;
    return Uri(path: signIn, queryParameters: {'from': trimmed}).toString();
  }

  /// Builds `/sign-in/email` preserving a decoded `from` query value when present.
  static String signInEmailWithFrom(String? from) {
    final trimmed = from?.trim();
    if (trimmed == null || trimmed.isEmpty) return signInEmail;
    return Uri(
      path: signInEmail,
      queryParameters: {'from': trimmed},
    ).toString();
  }

  /// Builds `/discover/channel/:channelId`.
  static String discoverChannel(String channelId) =>
      Uri(pathSegments: ['', 'discover', 'channel', channelId]).toString();

  /// Builds `/player/:mediaId`.
  static String player(String mediaId) =>
      Uri(pathSegments: ['', 'player', mediaId]).toString();

  /// Builds `/player/:mediaId/edit-transcript`.
  static String playerEditTranscript(String mediaId) =>
      Uri(pathSegments: ['', 'player', mediaId, 'edit-transcript']).toString();

  /// Builds `/player/:mediaId/craft`.
  static String playerCraft(String mediaId) =>
      Uri(pathSegments: ['', 'player', mediaId, 'craft']).toString();
}

/// Push route for the transcript editor nested under the player route, so
/// playback keeps running while the learner edits (leave-player teardown
/// only fires when no `/player/` route remains).
String playerEditTranscriptRoutePath(String mediaId) =>
    AppRoutes.playerEditTranscript(mediaId);
