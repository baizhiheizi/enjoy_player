/// Public URLs for the Enjoy Player app.
library;

/// Custom URL scheme the app registers for inbound deep links —
/// `enjoyplayer://auth/callback` and `enjoyplayer://checkout/return`.
const String kEnjoyPlayerUrlScheme = 'enjoyplayer';

/// Canonical open-source repository.
const String kEnjoyPlayerGitHubUrl = 'https://github.com/an-lee/enjoy_player';

/// Legal documents linked from store subscription surfaces.
const String kEnjoyPrivacyPolicyUrl = 'https://enjoy.bot/privacy-policy';
const String kEnjoyTermsOfServiceUrl = 'https://enjoy.bot/terms-of-service';

/// Store subscription management deep links.
const String kAppleManageSubscriptionsUrl =
    'https://apps.apple.com/account/subscriptions';
const String kGooglePlayManageSubscriptionsUrl =
    'https://play.google.com/store/account/subscriptions';

/// Base URL for Enjoy Player release artifacts and update feeds (no trailing slash).
const String kEnjoyPlayerDownloadBaseUrl = 'https://dl.enjoy.bot/player';

/// Sparkle / WinSparkle appcast consumed by [auto_updater] on desktop direct builds.
const String kEnjoyPlayerAppcastUrl =
    '$kEnjoyPlayerDownloadBaseUrl/appcast.xml';

/// JSON manifest for semver checks and Android sideload APK URLs.
const String kEnjoyPlayerLatestJsonUrl =
    '$kEnjoyPlayerDownloadBaseUrl/latest.json';

/// Developer contact details shown in Settings → About for feedback/support.
const String kDeveloperContactEmail = 'an.lee.work@gmail.com';
const String kDeveloperContactWeChatId = 'an-lee';
const String kDeveloperContactMixinId = '1051445';
