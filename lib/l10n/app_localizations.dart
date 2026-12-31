import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('zh'),
    Locale('en'),
    Locale('ja'),
    Locale('ko'),
    Locale('ar'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoy Player'**
  String get appTitle;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// No description provided for @librarySourceLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get librarySourceLocal;

  /// No description provided for @librarySourceCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get librarySourceCloud;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTitle;

  /// No description provided for @homeRecentMedia.
  ///
  /// In en, this message translates to:
  /// **'Recent media'**
  String get homeRecentMedia;

  /// No description provided for @homeGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeGreetingMorning;

  /// No description provided for @homeGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeGreetingAfternoon;

  /// No description provided for @homeGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeGreetingEvening;

  /// Home header greeting with the signed-in user's name.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String homeGreetingNamed(String greeting, String name);

  /// No description provided for @homeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No recent media'**
  String get homeEmptyTitle;

  /// No description provided for @homeContinuePracticing.
  ///
  /// In en, this message translates to:
  /// **'Continue practicing'**
  String get homeContinuePracticing;

  /// No description provided for @homeContinueOpenSemantics.
  ///
  /// In en, this message translates to:
  /// **'Continue practicing, {title}'**
  String homeContinueOpenSemantics(String title);

  /// No description provided for @homeEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Import media or drop a file here to start.'**
  String get homeEmptyHint;

  /// No description provided for @libraryTabAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get libraryTabAudio;

  /// No description provided for @libraryTabVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get libraryTabVideo;

  /// No description provided for @libraryEmptyAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'No audio yet'**
  String get libraryEmptyAudioTitle;

  /// No description provided for @libraryEmptyAudioHint.
  ///
  /// In en, this message translates to:
  /// **'Import an audio file or podcast to start practicing.'**
  String get libraryEmptyAudioHint;

  /// No description provided for @libraryEmptyVideoTitle.
  ///
  /// In en, this message translates to:
  /// **'No videos yet'**
  String get libraryEmptyVideoTitle;

  /// No description provided for @libraryEmptyVideoHint.
  ///
  /// In en, this message translates to:
  /// **'Import a video file or YouTube link to start practicing.'**
  String get libraryEmptyVideoHint;

  /// No description provided for @librarySearchNoMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get librarySearchNoMatchesTitle;

  /// No description provided for @librarySearchNoMatchesHint.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your library matches this search.'**
  String get librarySearchNoMatchesHint;

  /// No description provided for @librarySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search library'**
  String get librarySearchHint;

  /// No description provided for @librarySearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get librarySearchClear;

  /// No description provided for @libraryDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove this item. Try again.'**
  String get libraryDeleteFailed;

  /// No description provided for @transcriptAccessibilityTranscriptList.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get transcriptAccessibilityTranscriptList;

  /// No description provided for @transcriptAccessibilityCue.
  ///
  /// In en, this message translates to:
  /// **'{time}. {snippet}'**
  String transcriptAccessibilityCue(String time, String snippet);

  /// No description provided for @transcriptAccessibilityCurrentLine.
  ///
  /// In en, this message translates to:
  /// **'Current playback line.'**
  String get transcriptAccessibilityCurrentLine;

  /// No description provided for @transcriptAccessibilityEchoRegion.
  ///
  /// In en, this message translates to:
  /// **'Echo practice region.'**
  String get transcriptAccessibilityEchoRegion;

  /// No description provided for @transcriptAccessibilityEchoCurrentLine.
  ///
  /// In en, this message translates to:
  /// **'Current echo line.'**
  String get transcriptAccessibilityEchoCurrentLine;

  /// No description provided for @transcriptLineRecordingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recording} other{{count} recordings}}'**
  String transcriptLineRecordingCount(int count);

  /// No description provided for @transcriptErrorFriendlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Transcript unavailable'**
  String get transcriptErrorFriendlyTitle;

  /// No description provided for @transcriptErrorFriendlyHint.
  ///
  /// In en, this message translates to:
  /// **'Try choosing another subtitle track or importing a file.'**
  String get transcriptErrorFriendlyHint;

  /// No description provided for @transcriptErrorYoutubeHint.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load captions for this video. Check your connection and try again—some videos may not have captions.'**
  String get transcriptErrorYoutubeHint;

  /// No description provided for @transcriptFetchingSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Fetching subtitles…'**
  String get transcriptFetchingSubtitles;

  /// No description provided for @asrStatusExtracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting audio…'**
  String get asrStatusExtracting;

  /// No description provided for @asrStatusUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading audio…'**
  String get asrStatusUploading;

  /// No description provided for @asrLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Spoken language'**
  String get asrLanguageTitle;

  /// No description provided for @asrLanguageAutoDetect.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect language'**
  String get asrLanguageAutoDetect;

  /// No description provided for @asrStatusRecognizing.
  ///
  /// In en, this message translates to:
  /// **'Recognizing…'**
  String get asrStatusRecognizing;

  /// No description provided for @asrStatusPolling.
  ///
  /// In en, this message translates to:
  /// **'Transcribing…'**
  String get asrStatusPolling;

  /// No description provided for @asrStatusSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get asrStatusSaving;

  /// No description provided for @asrStatusSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transcript ready'**
  String get asrStatusSuccess;

  /// No description provided for @asrStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get asrStatusCancelled;

  /// No description provided for @asrErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t generate transcript'**
  String get asrErrorGeneric;

  /// No description provided for @asrErrorFfmpegUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio extraction isn\'t available on this device'**
  String get asrErrorFfmpegUnavailable;

  /// No description provided for @asrErrorNoAudioTrack.
  ///
  /// In en, this message translates to:
  /// **'This file has no audio to transcribe'**
  String get asrErrorNoAudioTrack;

  /// No description provided for @asrErrorExtractionFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t extract audio. Please try again.'**
  String get asrErrorExtractionFailed;

  /// No description provided for @asrErrorFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large to transcribe'**
  String get asrErrorFileTooLarge;

  /// No description provided for @asrErrorUnsupportedSource.
  ///
  /// In en, this message translates to:
  /// **'This source isn\'t supported'**
  String get asrErrorUnsupportedSource;

  /// No description provided for @asrErrorUnsupportedMedia.
  ///
  /// In en, this message translates to:
  /// **'This audio format isn\'t supported for long transcription'**
  String get asrErrorUnsupportedMedia;

  /// No description provided for @asrErrorProviderTimeout.
  ///
  /// In en, this message translates to:
  /// **'Transcription timed out. Please try again.'**
  String get asrErrorProviderTimeout;

  /// No description provided for @asrErrorProviderRetryable.
  ///
  /// In en, this message translates to:
  /// **'Transcription failed. Please try again.'**
  String get asrErrorProviderRetryable;

  /// No description provided for @asrErrorByokMissing.
  ///
  /// In en, this message translates to:
  /// **'Set up your AI provider to generate a transcript'**
  String get asrErrorByokMissing;

  /// No description provided for @asrErrorCreditsExhausted.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used all your Enjoy credits'**
  String get asrErrorCreditsExhausted;

  /// No description provided for @asrErrorProviderAuth.
  ///
  /// In en, this message translates to:
  /// **'Your AI provider rejected these credentials. Open Settings → AI Providers to check your key.'**
  String get asrErrorProviderAuth;

  /// No description provided for @asrErrorSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get asrErrorSessionExpired;

  /// No description provided for @asrErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Please wait a moment and try again.'**
  String get asrErrorRateLimited;

  /// No description provided for @asrErrorServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The transcription service is temporarily unavailable. Please try again later.'**
  String get asrErrorServiceUnavailable;

  /// No description provided for @asrErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network error. Please check your connection and retry.'**
  String get asrErrorNetwork;

  /// No description provided for @asrErrorNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'No speech detected in this audio'**
  String get asrErrorNoSpeech;

  /// No description provided for @asrLongMediaConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'This may take a while'**
  String get asrLongMediaConfirmTitle;

  /// No description provided for @asrLongMediaConfirmCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get asrLongMediaConfirmCancel;

  /// No description provided for @actionImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get actionImport;

  /// No description provided for @importFromFile.
  ///
  /// In en, this message translates to:
  /// **'From file…'**
  String get importFromFile;

  /// No description provided for @importFromYoutube.
  ///
  /// In en, this message translates to:
  /// **'From YouTube URL…'**
  String get importFromYoutube;

  /// No description provided for @discoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discoverTitle;

  /// No description provided for @discoverRecommendedHeading.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get discoverRecommendedHeading;

  /// No description provided for @discoverSubscribeTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to channel'**
  String get discoverSubscribeTitle;

  /// No description provided for @discoverSubscribeHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a YouTube channel URL or @handle.'**
  String get discoverSubscribeHint;

  /// No description provided for @discoverSubscribePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'https://www.youtube.com/@channel'**
  String get discoverSubscribePlaceholder;

  /// No description provided for @discoverSubscribeAction.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get discoverSubscribeAction;

  /// No description provided for @discoverSubscribed.
  ///
  /// In en, this message translates to:
  /// **'Subscribed to channel'**
  String get discoverSubscribed;

  /// No description provided for @discoverSubscribeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not subscribe to that channel.'**
  String get discoverSubscribeFailed;

  /// No description provided for @discoverUnsubscribeAction.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe'**
  String get discoverUnsubscribeAction;

  /// No description provided for @discoverUnsubscribed.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribed from channel'**
  String get discoverUnsubscribed;

  /// No description provided for @discoverAddedToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Added to your library'**
  String get discoverAddedToLibrary;

  /// No description provided for @discoverAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add this video.'**
  String get discoverAddFailed;

  /// No description provided for @discoverInLibrary.
  ///
  /// In en, this message translates to:
  /// **'In library'**
  String get discoverInLibrary;

  /// No description provided for @discoverFeedEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No videos in feed yet'**
  String get discoverFeedEmptyTitle;

  /// No description provided for @discoverFeedEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to a channel and refresh to load recent uploads.'**
  String get discoverFeedEmptyHint;

  /// No description provided for @discoverFeedErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load feed'**
  String get discoverFeedErrorTitle;

  /// No description provided for @discoverFeedErrorHint.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get discoverFeedErrorHint;

  /// No description provided for @discoverRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get discoverRetry;

  /// No description provided for @discoverRefreshPartialFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh {count, plural, one{1 channel} other{{count} channels}}: {names}'**
  String discoverRefreshPartialFailedDetail(int count, String names);

  /// No description provided for @discoverRefreshSingleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh {name}.'**
  String discoverRefreshSingleFailed(Object name);

  /// No description provided for @discoverRecommendedLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load recommended channels.'**
  String get discoverRecommendedLoadFailed;

  /// No description provided for @discoverSubscriptionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load subscriptions.'**
  String get discoverSubscriptionsLoadFailed;

  /// No description provided for @discoverNoSubscriptionsHint.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to a recommended channel or paste a channel URL.'**
  String get discoverNoSubscriptionsHint;

  /// No description provided for @discoverManageChannels.
  ///
  /// In en, this message translates to:
  /// **'Manage channels'**
  String get discoverManageChannels;

  /// No description provided for @discoverFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get discoverFilterAll;

  /// No description provided for @discoverYourChannelsHeading.
  ///
  /// In en, this message translates to:
  /// **'Your channels'**
  String get discoverYourChannelsHeading;

  /// No description provided for @discoverRecommendedAllSubscribed.
  ///
  /// In en, this message translates to:
  /// **'You are subscribed to all recommended channels.'**
  String get discoverRecommendedAllSubscribed;

  /// No description provided for @youtubeImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import YouTube video'**
  String get youtubeImportTitle;

  /// No description provided for @youtubeImportHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a YouTube link or video ID'**
  String get youtubeImportHint;

  /// No description provided for @youtubeImportInvalid.
  ///
  /// In en, this message translates to:
  /// **'Could not read a valid YouTube video ID.'**
  String get youtubeImportInvalid;

  /// No description provided for @youtubeImporting.
  ///
  /// In en, this message translates to:
  /// **'Adding video…'**
  String get youtubeImporting;

  /// No description provided for @youtubeBadge.
  ///
  /// In en, this message translates to:
  /// **'YouTube'**
  String get youtubeBadge;

  /// No description provided for @youtubeLoginTooltip.
  ///
  /// In en, this message translates to:
  /// **'YouTube account'**
  String get youtubeLoginTooltip;

  /// No description provided for @youtubeOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get youtubeOpenInBrowser;

  /// No description provided for @youtubeLoginClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get youtubeLoginClose;

  /// No description provided for @youtubeLoginScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'YouTube sign-in'**
  String get youtubeLoginScreenTitle;

  /// No description provided for @youtubeLogout.
  ///
  /// In en, this message translates to:
  /// **'Sign out (clear cookies)'**
  String get youtubeLogout;

  /// No description provided for @youtubeUnavailableOnDevice.
  ///
  /// In en, this message translates to:
  /// **'YouTube is not available on this device.'**
  String get youtubeUnavailableOnDevice;

  /// No description provided for @youtubeUnavailableRuntimeMissing.
  ///
  /// In en, this message translates to:
  /// **'The YouTube playback runtime is not installed on this device.'**
  String get youtubeUnavailableRuntimeMissing;

  /// No description provided for @youtubeUnavailableRuntimeInitFailed.
  ///
  /// In en, this message translates to:
  /// **'YouTube playback failed to start on this device.'**
  String get youtubeUnavailableRuntimeInitFailed;

  /// No description provided for @youtubeUnavailableCodecsMissing.
  ///
  /// In en, this message translates to:
  /// **'YouTube video codecs are missing on this device. Install the GStreamer plugins (gst-plugins-good, gst-plugins-bad, gst-libav) and restart the app.'**
  String get youtubeUnavailableCodecsMissing;

  /// No description provided for @youtubeUnavailableDisabledByBuild.
  ///
  /// In en, this message translates to:
  /// **'YouTube playback is disabled in this build.'**
  String get youtubeUnavailableDisabledByBuild;

  /// Overlay when YouTube autoplay needs a user gesture or playback stopped immediately after play
  ///
  /// In en, this message translates to:
  /// **'Tap the video to play'**
  String get youtubeTapToPlayHint;

  /// Notice shown when the frame watchdog arms software rendering for the next launch
  ///
  /// In en, this message translates to:
  /// **'This GPU cannot render YouTube video. Relaunch the app to restore video with software rendering.'**
  String get youtubeVideoStallRelaunch;

  /// No description provided for @transportFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get transportFullscreen;

  /// No description provided for @transportExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get transportExitFullscreen;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @importingMedia.
  ///
  /// In en, this message translates to:
  /// **'Importing media…'**
  String get importingMedia;

  /// No description provided for @importMediaFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import this file.'**
  String get importMediaFailed;

  /// No description provided for @importUnsupportedFileType.
  ///
  /// In en, this message translates to:
  /// **'This file type isn’t supported. Choose an audio or video file.'**
  String get importUnsupportedFileType;

  /// No description provided for @navMainLabel.
  ///
  /// In en, this message translates to:
  /// **'Primary navigation'**
  String get navMainLabel;

  /// No description provided for @miniPlayerMediaVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get miniPlayerMediaVideo;

  /// No description provided for @miniPlayerMediaAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get miniPlayerMediaAudio;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @settingsAboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoy Player — local transcripts and shadow reading.'**
  String get settingsAboutSubtitle;

  /// No description provided for @settingsThemeDarkLocked.
  ///
  /// In en, this message translates to:
  /// **'Follows your system appearance.'**
  String get settingsThemeDarkLocked;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @previousLine.
  ///
  /// In en, this message translates to:
  /// **'Previous line'**
  String get previousLine;

  /// No description provided for @nextLine.
  ///
  /// In en, this message translates to:
  /// **'Next line'**
  String get nextLine;

  /// No description provided for @replayLine.
  ///
  /// In en, this message translates to:
  /// **'Replay line'**
  String get replayLine;

  /// Player top-bar segmented option for reading along (the non-echo mode).
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get playerListenModeTitle;

  /// Dock readout of the active transcript line.
  ///
  /// In en, this message translates to:
  /// **'Line {line} of {total}'**
  String playerDockLinePosition(int line, int total);

  /// Suffix shown in the dock while the Echo loop is active.
  ///
  /// In en, this message translates to:
  /// **'· looping'**
  String get playerDockLooping;

  /// No description provided for @playerTranscriptResizeHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to resize the transcript panel'**
  String get playerTranscriptResizeHint;

  /// No description provided for @noTranscript.
  ///
  /// In en, this message translates to:
  /// **'No transcript yet'**
  String get noTranscript;

  /// Overline above the empty-transcript title.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get transcriptEmptyOverline;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @playerOpenGenericError.
  ///
  /// In en, this message translates to:
  /// **'Could not open this item.'**
  String get playerOpenGenericError;

  /// No description provided for @playbackRateTimes.
  ///
  /// In en, this message translates to:
  /// **'{rate}×'**
  String playbackRateTimes(String rate);

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speed;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @subtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get subtitles;

  /// No description provided for @subtitlesPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get subtitlesPrimary;

  /// No description provided for @subtitlesTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation (optional)'**
  String get subtitlesTranslation;

  /// No description provided for @subtitlesNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get subtitlesNone;

  /// No description provided for @subtitlesNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Not selected'**
  String get subtitlesNotSelected;

  /// No description provided for @subtitlesDeleteTrack.
  ///
  /// In en, this message translates to:
  /// **'Delete track'**
  String get subtitlesDeleteTrack;

  /// No description provided for @importSubtitleSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subtitle imported'**
  String get importSubtitleSuccess;

  /// No description provided for @noTranscriptHint.
  ///
  /// In en, this message translates to:
  /// **'Add a subtitle file, extract embedded captions, or create an AI transcript.'**
  String get noTranscriptHint;

  /// No description provided for @noTranscriptHintRemote.
  ///
  /// In en, this message translates to:
  /// **'Cloud captions load automatically when available. Open the CC menu to refresh.'**
  String get noTranscriptHintRemote;

  /// No description provided for @transcriptEmptyExtract.
  ///
  /// In en, this message translates to:
  /// **'Extract'**
  String get transcriptEmptyExtract;

  /// No description provided for @transcriptEmptyAddSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add subtitle'**
  String get transcriptEmptyAddSubtitle;

  /// No description provided for @transcriptEmptyGenerate.
  ///
  /// In en, this message translates to:
  /// **'AI transcript'**
  String get transcriptEmptyGenerate;

  /// No description provided for @subtitlesImportLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Subtitle language'**
  String get subtitlesImportLanguageTitle;

  /// No description provided for @subtitlesImportLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'BCP-47 code (e.g. en, zh-TW). Use und if unknown.'**
  String get subtitlesImportLanguageHint;

  /// No description provided for @subtitlesImportLanguageFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Language code'**
  String get subtitlesImportLanguageFieldLabel;

  /// No description provided for @subtitlesProviderOfficial.
  ///
  /// In en, this message translates to:
  /// **'Official'**
  String get subtitlesProviderOfficial;

  /// No description provided for @subtitlesProviderAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get subtitlesProviderAuto;

  /// No description provided for @subtitlesProviderAi.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get subtitlesProviderAi;

  /// No description provided for @subtitlesProviderUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get subtitlesProviderUser;

  /// No description provided for @subtitlesAutoTranslate.
  ///
  /// In en, this message translates to:
  /// **'Auto translate'**
  String get subtitlesAutoTranslate;

  /// No description provided for @subtitlesAutoTranslateLanguageChip.
  ///
  /// In en, this message translates to:
  /// **'To {language}'**
  String subtitlesAutoTranslateLanguageChip(String language);

  /// No description provided for @subtitlesAutoTranslateRetranslateLine.
  ///
  /// In en, this message translates to:
  /// **'Re-translate this line'**
  String get subtitlesAutoTranslateRetranslateLine;

  /// No description provided for @subtitlesAutoTranslateBlockedStalePrimary.
  ///
  /// In en, this message translates to:
  /// **'The primary subtitle changed. Auto translate will rebuild from the new primary.'**
  String get subtitlesAutoTranslateBlockedStalePrimary;

  /// No description provided for @subtitlesAutoTranslateLineFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t translate this line'**
  String get subtitlesAutoTranslateLineFailed;

  /// No description provided for @subtitlesAutoTranslatePendingLine.
  ///
  /// In en, this message translates to:
  /// **'Translating…'**
  String get subtitlesAutoTranslatePendingLine;

  /// No description provided for @subtitlesAutoTranslateBlockedSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use auto translate.'**
  String get subtitlesAutoTranslateBlockedSignedOut;

  /// No description provided for @subtitlesAutoTranslateBlockedSameLanguage.
  ///
  /// In en, this message translates to:
  /// **'Auto translate is not needed when your native language matches the primary subtitle.'**
  String get subtitlesAutoTranslateBlockedSameLanguage;

  /// No description provided for @subtitlesAutoTranslateBlockedNoPrimary.
  ///
  /// In en, this message translates to:
  /// **'Choose a primary subtitle first.'**
  String get subtitlesAutoTranslateBlockedNoPrimary;

  /// No description provided for @subtitlesAutoTranslateBlockedCredits.
  ///
  /// In en, this message translates to:
  /// **'Not enough credits to translate. Check your subscription.'**
  String get subtitlesAutoTranslateBlockedCredits;

  /// No description provided for @subtitlesExtractNoTracks.
  ///
  /// In en, this message translates to:
  /// **'No embedded subtitle tracks in this file (only video and audio). If you have a separate .srt or .vtt, use Import file.'**
  String get subtitlesExtractNoTracks;

  /// No description provided for @subtitlesExtractedCount.
  ///
  /// In en, this message translates to:
  /// **'Extracted {count} subtitle track(s).'**
  String subtitlesExtractedCount(int count);

  /// No description provided for @subtitlesRefreshDone.
  ///
  /// In en, this message translates to:
  /// **'Transcripts updated from cloud.'**
  String get subtitlesRefreshDone;

  /// Title of the dialog that picks the subtitle format for a transcript download.
  ///
  /// In en, this message translates to:
  /// **'Download transcript'**
  String get transcriptDownloadDialogTitle;

  /// SubRip format choice in the transcript download dialog.
  ///
  /// In en, this message translates to:
  /// **'SRT'**
  String get transcriptDownloadFormatSrtLabel;

  /// Hint under the SRT choice in the transcript download dialog.
  ///
  /// In en, this message translates to:
  /// **'SubRip subtitle file (.srt)'**
  String get transcriptDownloadFormatSrtHint;

  /// WebVTT format choice in the transcript download dialog.
  ///
  /// In en, this message translates to:
  /// **'VTT'**
  String get transcriptDownloadFormatVttLabel;

  /// Hint under the VTT choice in the transcript download dialog.
  ///
  /// In en, this message translates to:
  /// **'WebVTT subtitle file (.vtt)'**
  String get transcriptDownloadFormatVttHint;

  /// Notice when the download is triggered with no active transcript.
  ///
  /// In en, this message translates to:
  /// **'No transcript to download yet.'**
  String get transcriptDownloadEmpty;

  /// Notice after the transcript file was saved or shared.
  ///
  /// In en, this message translates to:
  /// **'Transcript downloaded.'**
  String get transcriptDownloadSuccess;

  /// Notice when saving or sharing the transcript file failed.
  ///
  /// In en, this message translates to:
  /// **'Could not download the transcript.'**
  String get transcriptDownloadError;

  /// No description provided for @subtitlesNoPlayableUri.
  ///
  /// In en, this message translates to:
  /// **'Could not resolve a playable file for this item.'**
  String get subtitlesNoPlayableUri;

  /// Echo loop caption for a single line.
  ///
  /// In en, this message translates to:
  /// **'LOOP · LINE {range} · {seconds} S'**
  String echoLoopCaptionLine(String range, String seconds);

  /// Echo loop caption for a line span.
  ///
  /// In en, this message translates to:
  /// **'LOOP · LINES {range} · {seconds} S'**
  String echoLoopCaptionLines(String range, String seconds);

  /// Echo loop caption while recording a take.
  ///
  /// In en, this message translates to:
  /// **'RECORDING TAKE {count}'**
  String echoLoopCaptionRecording(int count);

  /// No description provided for @shadowReadingHint.
  ///
  /// In en, this message translates to:
  /// **'Practice speaking along this segment. Record your voice and compare pitch with the reference.'**
  String get shadowReadingHint;

  /// No description provided for @pitchContourTitle.
  ///
  /// In en, this message translates to:
  /// **'Pitch contour'**
  String get pitchContourTitle;

  /// No description provided for @pitchContourError.
  ///
  /// In en, this message translates to:
  /// **'Could not analyze pitch for this segment.'**
  String get pitchContourError;

  /// No description provided for @pitchContourWaveform.
  ///
  /// In en, this message translates to:
  /// **'Waveform'**
  String get pitchContourWaveform;

  /// No description provided for @pitchContourReference.
  ///
  /// In en, this message translates to:
  /// **'Original pitch'**
  String get pitchContourReference;

  /// No description provided for @pitchContourUser.
  ///
  /// In en, this message translates to:
  /// **'Your pitch'**
  String get pitchContourUser;

  /// No description provided for @pitchContourAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing pitch…'**
  String get pitchContourAnalyzing;

  /// No description provided for @shadowRecordingEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recordings for this segment yet.'**
  String get shadowRecordingEmpty;

  /// No description provided for @shadowRecordingTake.
  ///
  /// In en, this message translates to:
  /// **'Take'**
  String get shadowRecordingTake;

  /// No description provided for @shadowTakesEmptyPrefix.
  ///
  /// In en, this message translates to:
  /// **'No recordings for this segment yet. Press'**
  String get shadowTakesEmptyPrefix;

  /// No description provided for @shadowTakesEmptySuffix.
  ///
  /// In en, this message translates to:
  /// **'and say it back.'**
  String get shadowTakesEmptySuffix;

  /// No description provided for @shadowRecordingPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get shadowRecordingPlay;

  /// No description provided for @shadowRecordingChooseTake.
  ///
  /// In en, this message translates to:
  /// **'Switch take'**
  String get shadowRecordingChooseTake;

  /// No description provided for @shadowRecordingDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get shadowRecordingDelete;

  /// No description provided for @shadowRecordingDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this take?'**
  String get shadowRecordingDeleteConfirmTitle;

  /// No description provided for @shadowRecordingDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'{takeLabel} will be permanently deleted. This cannot be undone.'**
  String shadowRecordingDeleteConfirmMessage(String takeLabel);

  /// No description provided for @shadowRecordingRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get shadowRecordingRecord;

  /// No description provided for @shadowRecordingStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get shadowRecordingStop;

  /// No description provided for @shadowRecordingMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is required to record.'**
  String get shadowRecordingMicDenied;

  /// Save failed after recording stopped; reason is a short technical detail.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save recording: {reason}'**
  String shadowRecordingSaveFailed(String reason);

  /// Header for the AI provider settings section.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get settingsSectionAi;

  /// Settings tile title for AI provider configuration.
  ///
  /// In en, this message translates to:
  /// **'AI providers'**
  String get settingsAiProvidersTileTitle;

  /// Settings tile subtitle for AI provider configuration.
  ///
  /// In en, this message translates to:
  /// **'Enjoy AI by default, or use your own keys per feature'**
  String get settingsAiProvidersTileSubtitle;

  /// Screen title for AI provider settings.
  ///
  /// In en, this message translates to:
  /// **'AI providers'**
  String get settingsAiProvidersTitle;

  /// Screen subtitle for AI provider settings.
  ///
  /// In en, this message translates to:
  /// **'Configure how Enjoy Player calls AI for each feature.'**
  String get settingsAiProvidersSubtitle;

  /// Privacy notice on the AI providers settings screen.
  ///
  /// In en, this message translates to:
  /// **'API keys are stored securely on this device only and are never synced to Enjoy cloud.'**
  String get settingsAiProvidersPrivacyNotice;

  /// Label when a modality uses Enjoy cloud AI.
  ///
  /// In en, this message translates to:
  /// **'Enjoy AI'**
  String get settingsAiProvidersEnjoyAi;

  /// Label when a modality uses BYOK credentials.
  ///
  /// In en, this message translates to:
  /// **'Your API key'**
  String get settingsAiProvidersByok;

  /// Card title for LLM-backed features (chat, translation, dictionary).
  ///
  /// In en, this message translates to:
  /// **'Language models'**
  String get settingsAiProvidersModalityLlm;

  /// Card subtitle for LLM modality.
  ///
  /// In en, this message translates to:
  /// **'Chat, translation, dictionary, and contextual translation'**
  String get settingsAiProvidersModalityLlmHint;

  /// Card title for ASR modality.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition'**
  String get settingsAiProvidersModalityAsr;

  /// Card subtitle for ASR modality.
  ///
  /// In en, this message translates to:
  /// **'Transcribe audio to text'**
  String get settingsAiProvidersModalityAsrHint;

  /// Card title for TTS modality.
  ///
  /// In en, this message translates to:
  /// **'Text-to-speech'**
  String get settingsAiProvidersModalityTts;

  /// Card subtitle for TTS modality.
  ///
  /// In en, this message translates to:
  /// **'Synthesize spoken audio from text'**
  String get settingsAiProvidersModalityTtsHint;

  /// Card title for pronunciation assessment modality.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation assessment'**
  String get settingsAiProvidersModalityAssessment;

  /// Card subtitle for assessment modality.
  ///
  /// In en, this message translates to:
  /// **'Score shadow-reading takes with Azure Speech'**
  String get settingsAiProvidersModalityAssessmentHint;

  /// Label for LLM protocol spec selector.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get settingsAiProvidersLlmSpecLabel;

  /// OpenAI-compatible LLM protocol spec option.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible'**
  String get settingsAiProvidersLlmSpecOpenAi;

  /// Anthropic-compatible LLM protocol spec option.
  ///
  /// In en, this message translates to:
  /// **'Anthropic-compatible'**
  String get settingsAiProvidersLlmSpecAnthropic;

  /// Google-compatible LLM protocol spec option.
  ///
  /// In en, this message translates to:
  /// **'Google-compatible'**
  String get settingsAiProvidersLlmSpecGoogle;

  /// Label for BYOK provider preset chips.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get settingsAiProvidersPresetsLabel;

  /// BYOK base URL field label.
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get settingsAiProvidersBaseUrlLabel;

  /// BYOK base URL field hint.
  ///
  /// In en, this message translates to:
  /// **'https://api.example.com/v1'**
  String get settingsAiProvidersBaseUrlHint;

  /// BYOK API key field label.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get settingsAiProvidersApiKeyLabel;

  /// Hint when a BYOK key is already stored.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to keep saved key'**
  String get settingsAiProvidersApiKeyExistingHint;

  /// Tooltip to reveal BYOK API key field.
  ///
  /// In en, this message translates to:
  /// **'Show API key'**
  String get settingsAiProvidersShowApiKey;

  /// Tooltip to mask BYOK API key field.
  ///
  /// In en, this message translates to:
  /// **'Hide API key'**
  String get settingsAiProvidersHideApiKey;

  /// BYOK model field label.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get settingsAiProvidersModelLabel;

  /// Button to list models from OpenAI-compatible endpoint.
  ///
  /// In en, this message translates to:
  /// **'Fetch models'**
  String get settingsAiProvidersFetchModels;

  /// Dropdown label for fetched OpenAI-compatible models.
  ///
  /// In en, this message translates to:
  /// **'Fetched models'**
  String get settingsAiProvidersFetchedModelsLabel;

  /// Error when OpenAI-compatible model list fails.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch models. Check base URL and API key.'**
  String get settingsAiProvidersFetchModelsFailed;

  /// Message when model list is empty.
  ///
  /// In en, this message translates to:
  /// **'No models returned from this endpoint.'**
  String get settingsAiProvidersFetchModelsEmpty;

  /// Save BYOK settings button.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsAiProvidersSave;

  /// Success notice after saving BYOK settings.
  ///
  /// In en, this message translates to:
  /// **'AI provider settings saved.'**
  String get settingsAiProvidersSaveSuccess;

  /// Remove BYOK credentials action.
  ///
  /// In en, this message translates to:
  /// **'Remove BYOK'**
  String get settingsAiProvidersRemoveByok;

  /// Confirm dialog title for removing BYOK.
  ///
  /// In en, this message translates to:
  /// **'Remove BYOK credentials?'**
  String get settingsAiProvidersRemoveByokTitle;

  /// Confirm dialog body for removing BYOK.
  ///
  /// In en, this message translates to:
  /// **'This deletes the saved API key on this device and reverts the feature to Enjoy AI.'**
  String get settingsAiProvidersRemoveByokBody;

  /// Success notice after removing BYOK.
  ///
  /// In en, this message translates to:
  /// **'BYOK credentials removed.'**
  String get settingsAiProvidersRemoveByokSuccess;

  /// Cancel action in BYOK dialogs.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get settingsAiProvidersCancel;

  /// Placeholder for modalities not yet configurable in UI.
  ///
  /// In en, this message translates to:
  /// **'BYOK configuration for this feature is coming soon.'**
  String get settingsAiProvidersComingSoon;

  /// Label for Azure Speech subscription key field in assessment BYOK form
  ///
  /// In en, this message translates to:
  /// **'Azure subscription key'**
  String get settingsAiProvidersSpeechSubscriptionKeyLabel;

  /// Label for Azure Speech region field in assessment BYOK form
  ///
  /// In en, this message translates to:
  /// **'Azure region'**
  String get settingsAiProvidersSpeechRegionLabel;

  /// Hint for Azure Speech region field
  ///
  /// In en, this message translates to:
  /// **'eastus'**
  String get settingsAiProvidersSpeechRegionHint;

  /// Label for ASR/TTS BYOK vendor selector
  ///
  /// In en, this message translates to:
  /// **'Vendor'**
  String get settingsAiProvidersSpeechKindLabel;

  /// OpenAI-compatible Whisper option for speech BYOK
  ///
  /// In en, this message translates to:
  /// **'OpenAI Whisper'**
  String get settingsAiProvidersSpeechKindOpenAi;

  /// Azure Speech option for speech BYOK
  ///
  /// In en, this message translates to:
  /// **'Azure Speech'**
  String get settingsAiProvidersSpeechKindAzure;

  /// Label for Whisper model field in ASR BYOK form
  ///
  /// In en, this message translates to:
  /// **'Whisper model'**
  String get settingsAiProvidersSpeechWhisperModelLabel;

  /// Hint for Whisper model field
  ///
  /// In en, this message translates to:
  /// **'whisper-1'**
  String get settingsAiProvidersSpeechWhisperModelHint;

  /// Label for OpenAI-compatible TTS model field
  ///
  /// In en, this message translates to:
  /// **'TTS model'**
  String get settingsAiProvidersSpeechTtsModelLabel;

  /// Hint for OpenAI-compatible TTS model field
  ///
  /// In en, this message translates to:
  /// **'tts-1'**
  String get settingsAiProvidersSpeechTtsModelHint;

  /// Placeholder shown when a BYOK API key is saved but hidden
  ///
  /// In en, this message translates to:
  /// **'••••••••••••'**
  String get settingsAiProvidersApiKeySavedMask;

  /// Button to replace a saved BYOK API key
  ///
  /// In en, this message translates to:
  /// **'Edit key'**
  String get settingsAiProvidersApiKeyEdit;

  /// Runtime error when BYOK modality has no secure key
  ///
  /// In en, this message translates to:
  /// **'BYOK is selected for {modality}, but no API key is saved on this device.'**
  String byokNotConfiguredMessage(String modality);

  /// Hint to open AI provider settings after BYOK misconfiguration
  ///
  /// In en, this message translates to:
  /// **'Open Settings → AI providers to add your key.'**
  String get byokNotConfiguredOpenSettings;

  /// BYOK validation: missing API key.
  ///
  /// In en, this message translates to:
  /// **'API key is required.'**
  String get byokValidationApiKeyRequired;

  /// BYOK validation: missing base URL.
  ///
  /// In en, this message translates to:
  /// **'Base URL is required.'**
  String get byokValidationBaseUrlRequired;

  /// BYOK validation: URL guard failure.
  ///
  /// In en, this message translates to:
  /// **'Base URL must be a public HTTPS endpoint.'**
  String get byokValidationBaseUrlInvalid;

  /// BYOK validation: missing model.
  ///
  /// In en, this message translates to:
  /// **'Model is required.'**
  String get byokValidationModelRequired;

  /// BYOK validation: missing Azure region.
  ///
  /// In en, this message translates to:
  /// **'Azure region is required.'**
  String get byokValidationRegionRequired;

  /// BYOK validation: missing LLM spec or speech kind.
  ///
  /// In en, this message translates to:
  /// **'Protocol configuration is incomplete.'**
  String get byokValidationApiSpecRequired;

  /// BYOK validation: assessment must use Azure Speech.
  ///
  /// In en, this message translates to:
  /// **'Assessment BYOK requires Azure Speech.'**
  String get byokValidationAzureKindRequired;

  /// Hint when karaoke stays off for YouTube or other non-extractable media.
  ///
  /// In en, this message translates to:
  /// **'Karaoke needs word timings from a local file.'**
  String get transcriptKaraokeUnavailableRemoteHint;

  /// CC-sheet tile subtitle for owned-media transcript enrichment.
  ///
  /// In en, this message translates to:
  /// **'Uses this item\'s audio. Playback stays available.'**
  String get transcriptEnrichOwnedSubtitle;

  /// CC-sheet tile subtitle for YouTube IPA-only enrichment.
  ///
  /// In en, this message translates to:
  /// **'Karaoke stays unavailable. The video is not downloaded.'**
  String get transcriptEnrichYoutubeSubtitle;

  /// Busy enrich tile title that cancels an in-flight run.
  ///
  /// In en, this message translates to:
  /// **'Cancel generation'**
  String get transcriptEnrichCancel;

  /// Enrich tile title after a failed run.
  ///
  /// In en, this message translates to:
  /// **'Try generating again'**
  String get transcriptEnrichRetry;

  /// Inline error on the enrich tile after failure or cancel.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t generate. Tap to try again.'**
  String get transcriptEnrichFailed;

  /// Busy enrich tile subtitle while aligning cues on a long transcript.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {total}'**
  String transcriptEnrichProgress(int completed, int total);

  /// Title of the microphone picker tile in settings.
  ///
  /// In en, this message translates to:
  /// **'Microphone'**
  String get settingsRecordingMicTitle;

  /// Subtitle of the mic tile when auto-picking. The label is the resolved device.
  ///
  /// In en, this message translates to:
  /// **'Auto · {label}'**
  String settingsRecordingMicAuto(String label);

  /// Subtitle of the mic tile when auto-picking and no devices were enumerated yet.
  ///
  /// In en, this message translates to:
  /// **'Auto · system default'**
  String get settingsRecordingMicAutoNoDevice;

  /// Short trailing value for the settings hub recording row when the microphone is auto-picked.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get settingsRecordingMicAutoShort;

  /// Subtitle / empty state when the OS reports no input devices.
  ///
  /// In en, this message translates to:
  /// **'No microphones detected'**
  String get settingsRecordingMicEmpty;

  /// Menu/dialog option that lets the heuristic pick the first non-virtual device.
  ///
  /// In en, this message translates to:
  /// **'Auto (skip virtual mics)'**
  String get settingsRecordingMicAutoOption;

  /// Title of the modal dialog used to pick a recording input device.
  ///
  /// In en, this message translates to:
  /// **'Choose microphone'**
  String get settingsRecordingMicDialogTitle;

  /// Warning shown right after a take when the captured WAV has no signal energy (e.g. Windows captured a virtual loopback device).
  ///
  /// In en, this message translates to:
  /// **'No microphone signal detected. Open Settings → Recording to pick a different microphone.'**
  String get shadowRecordingSilentWarning;

  /// No description provided for @shadowRecordingPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play this take.'**
  String get shadowRecordingPlaybackFailed;

  /// Shown while recording after elapsed time exceeds the reference segment duration.
  ///
  /// In en, this message translates to:
  /// **'+{seconds}s over target'**
  String shadowRecordingOverTarget(String seconds);

  /// Accessibility label for the live recording progress while shadow-reading against a target duration.
  ///
  /// In en, this message translates to:
  /// **'{elapsed} seconds elapsed of {target} seconds target'**
  String shadowRecordingElapsedSemantics(String elapsed, String target);

  /// Visible live recording progress against a target duration (elapsed / target).
  ///
  /// In en, this message translates to:
  /// **'{elapsed} s / {target} s'**
  String shadowRecordingElapsedCountdown(String elapsed, String target);

  /// Visible live recording progress with no target duration.
  ///
  /// In en, this message translates to:
  /// **'{elapsed} s'**
  String shadowRecordingElapsedSeconds(String elapsed);

  /// Reason shown when a just-recorded file is missing from disk after stopping.
  ///
  /// In en, this message translates to:
  /// **'Recording file was not found.'**
  String get shadowRecordingFileNotFound;

  /// No description provided for @hotkeysTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get hotkeysTitle;

  /// Footer hint inside HotkeysHelpDialog with dynamic help shortcut
  ///
  /// In en, this message translates to:
  /// **'Press {key} to open this list.'**
  String hotkeysHintFooter(String key);

  /// No description provided for @hotkeysCustomizedBadge.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get hotkeysCustomizedBadge;

  /// No description provided for @hotkeysSectionKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get hotkeysSectionKeyboard;

  /// No description provided for @hotkeysResetAll.
  ///
  /// In en, this message translates to:
  /// **'Reset all shortcuts'**
  String get hotkeysResetAll;

  /// No description provided for @hotkeysResetAllConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset all shortcuts?'**
  String get hotkeysResetAllConfirmTitle;

  /// No description provided for @hotkeysResetAllConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This restores every shortcut to its default binding. Custom bindings cannot be undone.'**
  String get hotkeysResetAllConfirmMessage;

  /// No description provided for @hotkeysCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'Press new shortcut'**
  String get hotkeysCaptureTitle;

  /// No description provided for @hotkeysCaptureHint.
  ///
  /// In en, this message translates to:
  /// **'Press a key combination. Escape cancels.'**
  String get hotkeysCaptureHint;

  /// No description provided for @hotkeysConflictError.
  ///
  /// In en, this message translates to:
  /// **'That shortcut is already used.'**
  String get hotkeysConflictError;

  /// No description provided for @hotkeysScopeGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global'**
  String get hotkeysScopeGlobal;

  /// No description provided for @hotkeysScopePlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get hotkeysScopePlayer;

  /// No description provided for @hotkeysScopeLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get hotkeysScopeLibrary;

  /// No description provided for @hotkeysScopeCraft.
  ///
  /// In en, this message translates to:
  /// **'Craft'**
  String get hotkeysScopeCraft;

  /// No description provided for @hotkeysScopeModal.
  ///
  /// In en, this message translates to:
  /// **'Modal'**
  String get hotkeysScopeModal;

  /// No description provided for @hotkeysDescHelp.
  ///
  /// In en, this message translates to:
  /// **'Show keyboard shortcuts'**
  String get hotkeysDescHelp;

  /// No description provided for @hotkeysDescSearch.
  ///
  /// In en, this message translates to:
  /// **'Open search'**
  String get hotkeysDescSearch;

  /// No description provided for @hotkeysDescSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get hotkeysDescSettings;

  /// No description provided for @hotkeysDescCraft.
  ///
  /// In en, this message translates to:
  /// **'Open Craft'**
  String get hotkeysDescCraft;

  /// No description provided for @hotkeysDescTogglePlay.
  ///
  /// In en, this message translates to:
  /// **'Play / Pause'**
  String get hotkeysDescTogglePlay;

  /// No description provided for @hotkeysDescToggleExpand.
  ///
  /// In en, this message translates to:
  /// **'Toggle player expand/collapse'**
  String get hotkeysDescToggleExpand;

  /// No description provided for @hotkeysDescToggleFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Toggle fullscreen'**
  String get hotkeysDescToggleFullscreen;

  /// No description provided for @hotkeysDescPrevLine.
  ///
  /// In en, this message translates to:
  /// **'Play previous line'**
  String get hotkeysDescPrevLine;

  /// No description provided for @hotkeysDescNextLine.
  ///
  /// In en, this message translates to:
  /// **'Play next line'**
  String get hotkeysDescNextLine;

  /// No description provided for @hotkeysDescReplayLine.
  ///
  /// In en, this message translates to:
  /// **'Replay current line'**
  String get hotkeysDescReplayLine;

  /// No description provided for @hotkeysDescToggleEchoMode.
  ///
  /// In en, this message translates to:
  /// **'Toggle Echo mode'**
  String get hotkeysDescToggleEchoMode;

  /// No description provided for @hotkeysDescToggleBlurPractice.
  ///
  /// In en, this message translates to:
  /// **'Dictate (hide text)'**
  String get hotkeysDescToggleBlurPractice;

  /// No description provided for @hotkeysDescToggleRecording.
  ///
  /// In en, this message translates to:
  /// **'Start/Stop recording'**
  String get hotkeysDescToggleRecording;

  /// No description provided for @hotkeysDescToggleAssessment.
  ///
  /// In en, this message translates to:
  /// **'Show/Hide pronunciation assessment'**
  String get hotkeysDescToggleAssessment;

  /// No description provided for @hotkeysDescTogglePitchContour.
  ///
  /// In en, this message translates to:
  /// **'Show/Hide pitch contour'**
  String get hotkeysDescTogglePitchContour;

  /// No description provided for @hotkeysDescPlayRecording.
  ///
  /// In en, this message translates to:
  /// **'Play/Pause recording'**
  String get hotkeysDescPlayRecording;

  /// No description provided for @hotkeysDescSlowDown.
  ///
  /// In en, this message translates to:
  /// **'Slow down playback speed'**
  String get hotkeysDescSlowDown;

  /// No description provided for @hotkeysDescSpeedUp.
  ///
  /// In en, this message translates to:
  /// **'Speed up playback speed'**
  String get hotkeysDescSpeedUp;

  /// No description provided for @hotkeysDescExpandEchoBackward.
  ///
  /// In en, this message translates to:
  /// **'Add the line above to the loop'**
  String get hotkeysDescExpandEchoBackward;

  /// No description provided for @hotkeysDescExpandEchoForward.
  ///
  /// In en, this message translates to:
  /// **'Add the line below to the loop'**
  String get hotkeysDescExpandEchoForward;

  /// No description provided for @hotkeysDescShrinkEchoBackward.
  ///
  /// In en, this message translates to:
  /// **'Drop the first line of the loop'**
  String get hotkeysDescShrinkEchoBackward;

  /// No description provided for @hotkeysDescShrinkEchoForward.
  ///
  /// In en, this message translates to:
  /// **'Drop the last line of the loop'**
  String get hotkeysDescShrinkEchoForward;

  /// No description provided for @hotkeysDescLibrarySearch.
  ///
  /// In en, this message translates to:
  /// **'Focus search'**
  String get hotkeysDescLibrarySearch;

  /// No description provided for @hotkeysDescCloseModal.
  ///
  /// In en, this message translates to:
  /// **'Close overlay, exit fullscreen, or cancel recording'**
  String get hotkeysDescCloseModal;

  /// No description provided for @assessmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation assessment'**
  String get assessmentTitle;

  /// No description provided for @assessmentRun.
  ///
  /// In en, this message translates to:
  /// **'Run pronunciation assessment'**
  String get assessmentRun;

  /// No description provided for @assessmentView.
  ///
  /// In en, this message translates to:
  /// **'View pronunciation assessment'**
  String get assessmentView;

  /// No description provided for @assessmentReassess.
  ///
  /// In en, this message translates to:
  /// **'Re-assess'**
  String get assessmentReassess;

  /// No description provided for @assessmentScoring.
  ///
  /// In en, this message translates to:
  /// **'Scoring…'**
  String get assessmentScoring;

  /// No description provided for @assessmentScoreAction.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get assessmentScoreAction;

  /// No description provided for @assessmentOverallScore.
  ///
  /// In en, this message translates to:
  /// **'Overall score'**
  String get assessmentOverallScore;

  /// No description provided for @assessmentAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get assessmentAccuracy;

  /// No description provided for @assessmentCompleteness.
  ///
  /// In en, this message translates to:
  /// **'Completeness'**
  String get assessmentCompleteness;

  /// No description provided for @assessmentFluency.
  ///
  /// In en, this message translates to:
  /// **'Fluency'**
  String get assessmentFluency;

  /// No description provided for @assessmentProsody.
  ///
  /// In en, this message translates to:
  /// **'Prosody'**
  String get assessmentProsody;

  /// No description provided for @assessmentPronunciationAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation analysis'**
  String get assessmentPronunciationAnalysis;

  /// No description provided for @assessmentSyllables.
  ///
  /// In en, this message translates to:
  /// **'Syllables'**
  String get assessmentSyllables;

  /// No description provided for @assessmentPhonemes.
  ///
  /// In en, this message translates to:
  /// **'Phonemes'**
  String get assessmentPhonemes;

  /// No description provided for @assessmentNoRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording file is missing or empty.'**
  String get assessmentNoRecording;

  /// No description provided for @assessmentNoResultSummary.
  ///
  /// In en, this message translates to:
  /// **'No detailed scores are available for this take.'**
  String get assessmentNoResultSummary;

  /// No description provided for @assessmentRunFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t run assessment: {reason}'**
  String assessmentRunFailed(String reason);

  /// No description provided for @assessmentErrorTypeOmission.
  ///
  /// In en, this message translates to:
  /// **'Omission'**
  String get assessmentErrorTypeOmission;

  /// No description provided for @assessmentErrorTypeInsertion.
  ///
  /// In en, this message translates to:
  /// **'Insertion'**
  String get assessmentErrorTypeInsertion;

  /// No description provided for @assessmentErrorTypeMispronunciation.
  ///
  /// In en, this message translates to:
  /// **'Mispronunciation'**
  String get assessmentErrorTypeMispronunciation;

  /// No description provided for @assessmentErrorTypeUnexpectedBreak.
  ///
  /// In en, this message translates to:
  /// **'Unexpected break'**
  String get assessmentErrorTypeUnexpectedBreak;

  /// No description provided for @assessmentErrorTypeMissingBreak.
  ///
  /// In en, this message translates to:
  /// **'Missing break'**
  String get assessmentErrorTypeMissingBreak;

  /// No description provided for @assessmentErrorTypeMonotone.
  ///
  /// In en, this message translates to:
  /// **'Monotone'**
  String get assessmentErrorTypeMonotone;

  /// No description provided for @assessmentErrorTypeCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get assessmentErrorTypeCorrect;

  /// No description provided for @assessmentErrorExplOmission.
  ///
  /// In en, this message translates to:
  /// **'This word was expected but not detected.'**
  String get assessmentErrorExplOmission;

  /// No description provided for @assessmentErrorExplInsertion.
  ///
  /// In en, this message translates to:
  /// **'Extra word detected that wasn\'t in the reference.'**
  String get assessmentErrorExplInsertion;

  /// No description provided for @assessmentErrorExplMispronunciation.
  ///
  /// In en, this message translates to:
  /// **'This word may have been pronounced incorrectly.'**
  String get assessmentErrorExplMispronunciation;

  /// No description provided for @assessmentErrorExplUnexpectedBreak.
  ///
  /// In en, this message translates to:
  /// **'Unexpected pause detected before this word.'**
  String get assessmentErrorExplUnexpectedBreak;

  /// No description provided for @assessmentErrorExplMissingBreak.
  ///
  /// In en, this message translates to:
  /// **'Expected pause was not detected before this word.'**
  String get assessmentErrorExplMissingBreak;

  /// No description provided for @assessmentErrorExplMonotone.
  ///
  /// In en, this message translates to:
  /// **'Pitch variation was lower than expected.'**
  String get assessmentErrorExplMonotone;

  /// No description provided for @assessmentErrorExplCorrect.
  ///
  /// In en, this message translates to:
  /// **'No issues detected for this word.'**
  String get assessmentErrorExplCorrect;

  /// No description provided for @assessmentEmptyReference.
  ///
  /// In en, this message translates to:
  /// **'Reference text is empty.'**
  String get assessmentEmptyReference;

  /// No description provided for @assessmentInvalidStored.
  ///
  /// In en, this message translates to:
  /// **'Stored assessment data could not be read.'**
  String get assessmentInvalidStored;

  /// No description provided for @authSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Enjoy'**
  String get authSignInTitle;

  /// No description provided for @authSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to sync your library, track learning progress, and pick up where you left off.'**
  String get authSignInSubtitle;

  /// Sign-in brand panel headline (wide windows).
  ///
  /// In en, this message translates to:
  /// **'First the original voice. Then yours.'**
  String get authBrandHeadline;

  /// Sign-in brand panel body (wide windows).
  ///
  /// In en, this message translates to:
  /// **'Listen line by line, echo every sentence, and hear how close you are.'**
  String get authBrandBody;

  /// No description provided for @authContinueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get authContinueWithGoogle;

  /// No description provided for @authContinueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get authContinueWithApple;

  /// No description provided for @authContinueWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Continue with Email'**
  String get authContinueWithEmail;

  /// No description provided for @authOtherSignInOptions.
  ///
  /// In en, this message translates to:
  /// **'Other sign-in options'**
  String get authOtherSignInOptions;

  /// No description provided for @authOrDivider.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get authOrDivider;

  /// No description provided for @authEmailPrompt.
  ///
  /// In en, this message translates to:
  /// **'We will send a one-time code to your email.'**
  String get authEmailPrompt;

  /// No description provided for @authEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmailLabel;

  /// No description provided for @authEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get authEmailInvalid;

  /// No description provided for @authSendOtp.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get authSendOtp;

  /// No description provided for @authOtpTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter verification code'**
  String get authOtpTitle;

  /// Accessibility label for the 6-digit OTP input field.
  ///
  /// In en, this message translates to:
  /// **'One-time passcode'**
  String get authOtpInputSemantics;

  /// No description provided for @authVerifyOtp.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get authVerifyOtp;

  /// No description provided for @authOtpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get authOtpResend;

  /// No description provided for @authOtpResendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String authOtpResendIn(int seconds);

  /// No description provided for @authChangeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get authChangeEmail;

  /// No description provided for @authOtpResumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in'**
  String get authOtpResumeTitle;

  /// No description provided for @authOtpResumeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the verification code sent to {email}'**
  String authOtpResumeSubtitle(String email);

  /// No description provided for @authOtpResumeAction.
  ///
  /// In en, this message translates to:
  /// **'Continue verification'**
  String get authOtpResumeAction;

  /// No description provided for @authWebSignInWaiting.
  ///
  /// In en, this message translates to:
  /// **'Complete sign-in in your browser…'**
  String get authWebSignInWaiting;

  /// No description provided for @authCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get authCancel;

  /// No description provided for @authSignedInSuccess.
  ///
  /// In en, this message translates to:
  /// **'Signed in successfully'**
  String get authSignedInSuccess;

  /// No description provided for @authSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get authSignOut;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileFieldName.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get profileFieldName;

  /// No description provided for @profileFieldEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get profileFieldEmail;

  /// No description provided for @profileFieldEnjoyId.
  ///
  /// In en, this message translates to:
  /// **'Enjoy ID'**
  String get profileFieldEnjoyId;

  /// No description provided for @profileFieldMixinId.
  ///
  /// In en, this message translates to:
  /// **'Mixin ID'**
  String get profileFieldMixinId;

  /// No description provided for @profileMixinNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Not linked'**
  String get profileMixinNotLinked;

  /// No description provided for @profileEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditTitle;

  /// No description provided for @profileEditEntry.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditEntry;

  /// No description provided for @profileChangeAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get profileChangeAvatar;

  /// No description provided for @profileAvatarTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Avatar must be 2 MB or smaller'**
  String get profileAvatarTooLarge;

  /// No description provided for @profileAvatarUnsupportedType.
  ///
  /// In en, this message translates to:
  /// **'Avatar must be JPEG, PNG, or WebP'**
  String get profileAvatarUnsupportedType;

  /// No description provided for @profileAvatarEmpty.
  ///
  /// In en, this message translates to:
  /// **'Choose an image to upload'**
  String get profileAvatarEmpty;

  /// No description provided for @profileAvatarUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not upload avatar. Try again.'**
  String get profileAvatarUploadFailed;

  /// No description provided for @profileCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get profileCopied;

  /// No description provided for @profileFieldGoal.
  ///
  /// In en, this message translates to:
  /// **'Daily goal (minutes)'**
  String get profileFieldGoal;

  /// No description provided for @profileFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get profileFieldRequired;

  /// No description provided for @profileSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileSave;

  /// No description provided for @profileSaveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaveSuccess;

  /// No description provided for @profileSubscriptionFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get profileSubscriptionFree;

  /// No description provided for @profileSubscriptionPro.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get profileSubscriptionPro;

  /// No description provided for @profileStatTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get profileStatTodayTitle;

  /// No description provided for @profileStatWeekTitle.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get profileStatWeekTitle;

  /// No description provided for @profileStatMonthTitle.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get profileStatMonthTitle;

  /// No description provided for @profileSectionPractice.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get profileSectionPractice;

  /// No description provided for @profileCreditsUsageTile.
  ///
  /// In en, this message translates to:
  /// **'Credits usage'**
  String get profileCreditsUsageTile;

  /// No description provided for @profileCreditsUsageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View AI credits consumption from your account'**
  String get profileCreditsUsageSubtitle;

  /// No description provided for @profileSectionPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get profileSectionPreferences;

  /// No description provided for @profileSignOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get profileSignOutConfirmTitle;

  /// No description provided for @profileSignOutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again to sync and use AI features.'**
  String get profileSignOutConfirmMessage;

  /// No description provided for @profileSubscriptionTile.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get profileSubscriptionTile;

  /// No description provided for @profileSubscriptionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View your plan and upgrade to Pro'**
  String get profileSubscriptionSubtitle;

  /// No description provided for @subscriptionTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subscriptionTitle;

  /// No description provided for @subscriptionErrorLoading.
  ///
  /// In en, this message translates to:
  /// **'Failed to load subscription status'**
  String get subscriptionErrorLoading;

  /// No description provided for @subscriptionCurrentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get subscriptionCurrentPlan;

  /// No description provided for @subscriptionActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get subscriptionActive;

  /// No description provided for @subscriptionInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get subscriptionInactive;

  /// No description provided for @subscriptionNeverExpires.
  ///
  /// In en, this message translates to:
  /// **'Never expires'**
  String get subscriptionNeverExpires;

  /// No description provided for @subscriptionDailyCredits.
  ///
  /// In en, this message translates to:
  /// **'{count} credits'**
  String subscriptionDailyCredits(String count);

  /// No description provided for @subscriptionTierFreeName.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get subscriptionTierFreeName;

  /// No description provided for @subscriptionTierFreeDescription.
  ///
  /// In en, this message translates to:
  /// **'Perfect for light usage'**
  String get subscriptionTierFreeDescription;

  /// No description provided for @subscriptionTierFreePrice.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get subscriptionTierFreePrice;

  /// No description provided for @subscriptionTierLiteName.
  ///
  /// In en, this message translates to:
  /// **'Lite'**
  String get subscriptionTierLiteName;

  /// No description provided for @subscriptionTierLiteDescription.
  ///
  /// In en, this message translates to:
  /// **'For daily learners'**
  String get subscriptionTierLiteDescription;

  /// No description provided for @subscriptionTierProName.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get subscriptionTierProName;

  /// No description provided for @subscriptionTierProDescription.
  ///
  /// In en, this message translates to:
  /// **'For serious learners'**
  String get subscriptionTierProDescription;

  /// No description provided for @subscriptionFeatureTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get subscriptionFeatureTranslation;

  /// No description provided for @subscriptionFeatureSmartTranslation.
  ///
  /// In en, this message translates to:
  /// **'Smart translation'**
  String get subscriptionFeatureSmartTranslation;

  /// No description provided for @subscriptionFeatureDictionary.
  ///
  /// In en, this message translates to:
  /// **'Dictionary'**
  String get subscriptionFeatureDictionary;

  /// No description provided for @subscriptionFeatureAsr.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition'**
  String get subscriptionFeatureAsr;

  /// No description provided for @subscriptionFeatureTts.
  ///
  /// In en, this message translates to:
  /// **'Speech synthesis'**
  String get subscriptionFeatureTts;

  /// No description provided for @subscriptionFeatureAssessment.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation assessment'**
  String get subscriptionFeatureAssessment;

  /// No description provided for @subscriptionFeaturePaidFlashcards.
  ///
  /// In en, this message translates to:
  /// **'Download vocabulary flashcards'**
  String get subscriptionFeaturePaidFlashcards;

  /// No description provided for @subscriptionFeaturePaidMoreComing.
  ///
  /// In en, this message translates to:
  /// **'More features coming'**
  String get subscriptionFeaturePaidMoreComing;

  /// No description provided for @subscriptionUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro'**
  String get subscriptionUpgrade;

  /// No description provided for @subscriptionUpgradeShort.
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get subscriptionUpgradeShort;

  /// No description provided for @subscriptionExtend.
  ///
  /// In en, this message translates to:
  /// **'Extend subscription'**
  String get subscriptionExtend;

  /// No description provided for @subscriptionPurchaseDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get subscriptionPurchaseDuration;

  /// No description provided for @subscriptionPurchaseOneMonth.
  ///
  /// In en, this message translates to:
  /// **'1 month'**
  String get subscriptionPurchaseOneMonth;

  /// No description provided for @subscriptionPurchaseOneSeason.
  ///
  /// In en, this message translates to:
  /// **'1 season'**
  String get subscriptionPurchaseOneSeason;

  /// No description provided for @subscriptionPurchaseOneYear.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get subscriptionPurchaseOneYear;

  /// No description provided for @subscriptionPurchaseCustomDuration.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get subscriptionPurchaseCustomDuration;

  /// No description provided for @subscriptionPurchaseCustomMonthsLabel.
  ///
  /// In en, this message translates to:
  /// **'Number of months'**
  String get subscriptionPurchaseCustomMonthsLabel;

  /// No description provided for @subscriptionPurchaseCustomMonthsHint.
  ///
  /// In en, this message translates to:
  /// **'1–12'**
  String get subscriptionPurchaseCustomMonthsHint;

  /// No description provided for @subscriptionPurchaseCustomMonthsHelper.
  ///
  /// In en, this message translates to:
  /// **'Enter between 1 and 12 months'**
  String get subscriptionPurchaseCustomMonthsHelper;

  /// No description provided for @subscriptionPurchasePaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get subscriptionPurchasePaymentMethod;

  /// No description provided for @subscriptionProcessorStripe.
  ///
  /// In en, this message translates to:
  /// **'Stripe'**
  String get subscriptionProcessorStripe;

  /// No description provided for @subscriptionProcessorMixin.
  ///
  /// In en, this message translates to:
  /// **'Cryptocurrency'**
  String get subscriptionProcessorMixin;

  /// No description provided for @subscriptionPaymentMethodCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get subscriptionPaymentMethodCard;

  /// No description provided for @subscriptionPaymentMethodWechat.
  ///
  /// In en, this message translates to:
  /// **'WeChat'**
  String get subscriptionPaymentMethodWechat;

  /// No description provided for @subscriptionPaymentMethodAlipay.
  ///
  /// In en, this message translates to:
  /// **'Alipay'**
  String get subscriptionPaymentMethodAlipay;

  /// No description provided for @subscriptionPaymentMethodGooglePay.
  ///
  /// In en, this message translates to:
  /// **'Google Pay'**
  String get subscriptionPaymentMethodGooglePay;

  /// No description provided for @subscriptionPaymentMethodUsdt.
  ///
  /// In en, this message translates to:
  /// **'USDT'**
  String get subscriptionPaymentMethodUsdt;

  /// No description provided for @subscriptionPaymentMethodUsdc.
  ///
  /// In en, this message translates to:
  /// **'USDC'**
  String get subscriptionPaymentMethodUsdc;

  /// No description provided for @subscriptionPaymentMethodBtc.
  ///
  /// In en, this message translates to:
  /// **'BTC'**
  String get subscriptionPaymentMethodBtc;

  /// No description provided for @subscriptionPaymentMethodEth.
  ///
  /// In en, this message translates to:
  /// **'ETH'**
  String get subscriptionPaymentMethodEth;

  /// No description provided for @subscriptionPaymentMethodDoge.
  ///
  /// In en, this message translates to:
  /// **'Doge'**
  String get subscriptionPaymentMethodDoge;

  /// No description provided for @subscriptionPaymentMethodAndMore.
  ///
  /// In en, this message translates to:
  /// **'and more'**
  String get subscriptionPaymentMethodAndMore;

  /// No description provided for @subscriptionTotalPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get subscriptionTotalPriceLabel;

  /// No description provided for @subscriptionTotalPrice.
  ///
  /// In en, this message translates to:
  /// **'{amount}'**
  String subscriptionTotalPrice(String amount);

  /// No description provided for @subscriptionContinueToPayment.
  ///
  /// In en, this message translates to:
  /// **'Continue to payment'**
  String get subscriptionContinueToPayment;

  /// No description provided for @subscriptionRedirectingToPayment.
  ///
  /// In en, this message translates to:
  /// **'Redirecting to payment…'**
  String get subscriptionRedirectingToPayment;

  /// No description provided for @subscriptionPaymentUrlMissing.
  ///
  /// In en, this message translates to:
  /// **'Payment URL not available'**
  String get subscriptionPaymentUrlMissing;

  /// No description provided for @subscriptionPaymentLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open payment page'**
  String get subscriptionPaymentLaunchFailed;

  /// No description provided for @subscriptionPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase failed'**
  String get subscriptionPurchaseFailed;

  /// No description provided for @subscriptionMobilePurchaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Mobile purchase coming soon'**
  String get subscriptionMobilePurchaseTitle;

  /// No description provided for @subscriptionMobilePurchaseMessage.
  ///
  /// In en, this message translates to:
  /// **'In-app purchase on iOS and Android is not available yet. If you already have Pro from the web or desktop app, your status appears above.'**
  String get subscriptionMobilePurchaseMessage;

  /// Celebration snackbar shown when the tier flips from Free to Pro.
  ///
  /// In en, this message translates to:
  /// **'You\'re now Pro — enjoy!'**
  String get subscriptionUpgradedToPro;

  /// Snackbars shown while polling for payment confirmation after returning from external checkout.
  ///
  /// In en, this message translates to:
  /// **'Verifying your upgrade…'**
  String get subscriptionVerifyingUpgrade;

  /// Shown when eager purchase polling times out without confirming Pro.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t confirm your upgrade yet — we\'ll keep checking in the background.'**
  String get subscriptionVerifyTimeout;

  /// No description provided for @creditsUsageTitle.
  ///
  /// In en, this message translates to:
  /// **'Credits usage'**
  String get creditsUsageTitle;

  /// No description provided for @creditsUsageStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get creditsUsageStartDate;

  /// No description provided for @creditsUsageEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get creditsUsageEndDate;

  /// No description provided for @creditsUsageServiceType.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get creditsUsageServiceType;

  /// No description provided for @creditsUsageClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get creditsUsageClearFilters;

  /// No description provided for @creditsUsageError.
  ///
  /// In en, this message translates to:
  /// **'Could not load usage'**
  String get creditsUsageError;

  /// No description provided for @creditsUsageErrorDescription.
  ///
  /// In en, this message translates to:
  /// **'Check your network connection and try again.'**
  String get creditsUsageErrorDescription;

  /// No description provided for @creditsUsageNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No records'**
  String get creditsUsageNoRecords;

  /// No description provided for @creditsUsageNoRecordsWithFilters.
  ///
  /// In en, this message translates to:
  /// **'Try changing or clearing filters.'**
  String get creditsUsageNoRecordsWithFilters;

  /// No description provided for @creditsUsageNoRecordsDescription.
  ///
  /// In en, this message translates to:
  /// **'Usage will appear here after you use AI features while signed in.'**
  String get creditsUsageNoRecordsDescription;

  /// No description provided for @creditsUsageTableDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get creditsUsageTableDate;

  /// No description provided for @creditsUsageTableTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get creditsUsageTableTime;

  /// No description provided for @creditsUsageTableService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get creditsUsageTableService;

  /// No description provided for @creditsUsageTableTier.
  ///
  /// In en, this message translates to:
  /// **'Tier'**
  String get creditsUsageTableTier;

  /// No description provided for @creditsUsageTableRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get creditsUsageTableRequired;

  /// No description provided for @creditsUsageTableUsedBefore.
  ///
  /// In en, this message translates to:
  /// **'Used before'**
  String get creditsUsageTableUsedBefore;

  /// No description provided for @creditsUsageTableUsedAfter.
  ///
  /// In en, this message translates to:
  /// **'Used after'**
  String get creditsUsageTableUsedAfter;

  /// No description provided for @creditsUsageTableStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get creditsUsageTableStatus;

  /// No description provided for @creditsUsageAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get creditsUsageAllowed;

  /// No description provided for @creditsUsageDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get creditsUsageDenied;

  /// No description provided for @creditsUsagePageInfo.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String creditsUsagePageInfo(int page);

  /// No description provided for @creditsUsageTotalRecords.
  ///
  /// In en, this message translates to:
  /// **'{count} shown'**
  String creditsUsageTotalRecords(int count);

  /// No description provided for @creditsUsagePrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get creditsUsagePrevious;

  /// No description provided for @creditsUsageNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get creditsUsageNext;

  /// No description provided for @creditsServiceTypeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get creditsServiceTypeAll;

  /// No description provided for @creditsServiceTypeTts.
  ///
  /// In en, this message translates to:
  /// **'TTS'**
  String get creditsServiceTypeTts;

  /// No description provided for @creditsServiceTypeAsr.
  ///
  /// In en, this message translates to:
  /// **'ASR'**
  String get creditsServiceTypeAsr;

  /// No description provided for @creditsServiceTypeTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get creditsServiceTypeTranslation;

  /// No description provided for @creditsServiceTypeLlm.
  ///
  /// In en, this message translates to:
  /// **'LLM'**
  String get creditsServiceTypeLlm;

  /// No description provided for @creditsServiceTypeAssessment.
  ///
  /// In en, this message translates to:
  /// **'Assessment'**
  String get creditsServiceTypeAssessment;

  /// No description provided for @settingsSectionSyncHint.
  ///
  /// In en, this message translates to:
  /// **'Upload queue, offline state, and manual sync'**
  String get settingsSectionSyncHint;

  /// No description provided for @hotkeysSectionKeyboardHint.
  ///
  /// In en, this message translates to:
  /// **'Reference and customize shortcuts'**
  String get hotkeysSectionKeyboardHint;

  /// No description provided for @settingsSectionDeveloperHint.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics and internal tooling'**
  String get settingsSectionDeveloperHint;

  /// No description provided for @settingsSectionSync.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync'**
  String get settingsSectionSync;

  /// No description provided for @syncSettingsTileTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync status'**
  String get syncSettingsTileTitle;

  /// No description provided for @syncSettingsTileSubtitleSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Sign in to sync library and recordings'**
  String get syncSettingsTileSubtitleSignedOut;

  /// No description provided for @syncSettingsTileSubtitleUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncSettingsTileSubtitleUpToDate;

  /// Subtitle on Settings → Sync status when there are queue items.
  ///
  /// In en, this message translates to:
  /// **'{retryable} waiting · {failed} failed'**
  String syncSettingsTileSubtitleCounts(int retryable, int failed);

  /// No description provided for @syncScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync status'**
  String get syncScreenTitle;

  /// No description provided for @syncScreenLastSyncLabel.
  ///
  /// In en, this message translates to:
  /// **'Last successful sync'**
  String get syncScreenLastSyncLabel;

  /// No description provided for @syncScreenLastSyncNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get syncScreenLastSyncNever;

  /// No description provided for @syncScreenStatRetryable.
  ///
  /// In en, this message translates to:
  /// **'Waiting to upload'**
  String get syncScreenStatRetryable;

  /// No description provided for @syncScreenStatFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed permanently'**
  String get syncScreenStatFailed;

  /// No description provided for @syncScreenSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncScreenSyncNow;

  /// No description provided for @syncScreenRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed items'**
  String get syncScreenRetryFailed;

  /// No description provided for @syncScreenRepullVocabulary.
  ///
  /// In en, this message translates to:
  /// **'Re-pull vocabulary'**
  String get syncScreenRepullVocabulary;

  /// No description provided for @syncScreenSignedOutBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Enjoy account to sync metadata across devices.'**
  String get syncScreenSignedOutBody;

  /// No description provided for @syncScreenGoSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get syncScreenGoSignIn;

  /// No description provided for @cloudScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get cloudScreenTitle;

  /// No description provided for @cloudSignedOutBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to browse media saved to your Enjoy account.'**
  String get cloudSignedOutBody;

  /// No description provided for @cloudAddedToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Added to your local library.'**
  String get cloudAddedToLibrary;

  /// No description provided for @cloudRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh this tab'**
  String get cloudRefreshTooltip;

  /// No description provided for @cloudAddToLibraryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add to library'**
  String get cloudAddToLibraryTooltip;

  /// No description provided for @cloudEmptyAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'No cloud audio yet'**
  String get cloudEmptyAudioTitle;

  /// No description provided for @cloudEmptyAudioSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items you save while signed in will appear here.'**
  String get cloudEmptyAudioSubtitle;

  /// No description provided for @cloudEmptyVideoTitle.
  ///
  /// In en, this message translates to:
  /// **'No cloud video yet'**
  String get cloudEmptyVideoTitle;

  /// No description provided for @cloudEmptyVideoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items you save while signed in will appear here.'**
  String get cloudEmptyVideoSubtitle;

  /// Filter pill label for sorting remote cloud library items.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get cloudSortLabel;

  /// Cloud sort pill text combining the sort label and active option.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String cloudSortValue(String label, String value);

  /// Sort remote cloud media by updated time descending.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get cloudSortNewestFirst;

  /// Sort remote cloud media by updated time ascending.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get cloudSortOldestFirst;

  /// Sort remote cloud media alphabetically by title ascending.
  ///
  /// In en, this message translates to:
  /// **'Title (A–Z)'**
  String get cloudSortTitleAsc;

  /// Sort remote cloud media alphabetically by title descending.
  ///
  /// In en, this message translates to:
  /// **'Title (Z–A)'**
  String get cloudSortTitleDesc;

  /// No description provided for @syncSnackSuccess.
  ///
  /// In en, this message translates to:
  /// **'Sync finished successfully.'**
  String get syncSnackSuccess;

  /// No description provided for @syncSnackIssues.
  ///
  /// In en, this message translates to:
  /// **'Sync finished: {synced} succeeded, {failed} failed.'**
  String syncSnackIssues(int synced, int failed);

  /// No description provided for @syncQueueDetails.
  ///
  /// In en, this message translates to:
  /// **'Queue details'**
  String get syncQueueDetails;

  /// No description provided for @syncQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the queue.'**
  String get syncQueueEmpty;

  /// No description provided for @settingsApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'API base URL'**
  String get settingsApiBaseUrl;

  /// No description provided for @settingsApiBaseUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Example: https://enjoy.bot'**
  String get settingsApiBaseUrlHint;

  /// No description provided for @settingsApiBaseUrlSave.
  ///
  /// In en, this message translates to:
  /// **'Save API URL'**
  String get settingsApiBaseUrlSave;

  /// Past-tense toast shown after saving an API base URL in Developer settings.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get settingsApiBaseUrlSaved;

  /// No description provided for @settingsAiApiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'AI API base URL'**
  String get settingsAiApiBaseUrl;

  /// No description provided for @settingsAiApiBaseUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Example: https://enjoy.bot'**
  String get settingsAiApiBaseUrlHint;

  /// No description provided for @settingsAiApiBaseUrlSave.
  ///
  /// In en, this message translates to:
  /// **'Save AI API URL'**
  String get settingsAiApiBaseUrlSave;

  /// No description provided for @settingsAiApiBaseUrlUseDefault.
  ///
  /// In en, this message translates to:
  /// **'Use API URL'**
  String get settingsAiApiBaseUrlUseDefault;

  /// No description provided for @settingsAiApiBaseUrlCleared.
  ///
  /// In en, this message translates to:
  /// **'AI API now follows the main API URL.'**
  String get settingsAiApiBaseUrlCleared;

  /// Sidebar account chip subtitle naming the subscription tier.
  ///
  /// In en, this message translates to:
  /// **'{tier} plan'**
  String sidebarPlanSubtitle(String tier);

  /// No description provided for @settingsAccountSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get settingsAccountSignIn;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network error'**
  String get errorNetwork;

  /// No description provided for @communityActivity.
  ///
  /// In en, this message translates to:
  /// **'Community Activity'**
  String get communityActivity;

  /// No description provided for @communityToday.
  ///
  /// In en, this message translates to:
  /// **'Community today'**
  String get communityToday;

  /// No description provided for @homeRecordingsToday.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get homeRecordingsToday;

  /// No description provided for @homePracticeTime.
  ///
  /// In en, this message translates to:
  /// **'Practice time'**
  String get homePracticeTime;

  /// Headline for how many people are learning in the community.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} person learning} other{{count} people learning}}'**
  String homePeopleLearning(int count);

  /// No description provided for @homeNoActiveUsers.
  ///
  /// In en, this message translates to:
  /// **'No active users'**
  String get homeNoActiveUsers;

  /// No description provided for @homeTodaysGoal.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Goal'**
  String get homeTodaysGoal;

  /// No description provided for @homeMinutes.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get homeMinutes;

  /// No description provided for @homeGoalCompleted.
  ///
  /// In en, this message translates to:
  /// **'Goal completed! Great job!'**
  String get homeGoalCompleted;

  /// No description provided for @homeGoalAlmostThere.
  ///
  /// In en, this message translates to:
  /// **'Almost there! Keep going!'**
  String get homeGoalAlmostThere;

  /// No description provided for @homeGoalHalfway.
  ///
  /// In en, this message translates to:
  /// **'Halfway there! You can do it!'**
  String get homeGoalHalfway;

  /// No description provided for @homeGoalGoodStart.
  ///
  /// In en, this message translates to:
  /// **'Good start! Keep practicing!'**
  String get homeGoalGoodStart;

  /// No description provided for @homeGoalJustStarted.
  ///
  /// In en, this message translates to:
  /// **'Just started! Every minute counts!'**
  String get homeGoalJustStarted;

  /// No description provided for @homeGoalStartNow.
  ///
  /// In en, this message translates to:
  /// **'Start your practice now!'**
  String get homeGoalStartNow;

  /// No description provided for @mediaLocateTitle.
  ///
  /// In en, this message translates to:
  /// **'Locate media file'**
  String get mediaLocateTitle;

  /// No description provided for @mediaLocateBody.
  ///
  /// In en, this message translates to:
  /// **'This item was added on another device. Choose the same file on this computer. We verify it matches your library using a secure fingerprint.'**
  String get mediaLocateBody;

  /// No description provided for @mediaLocateChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get mediaLocateChooseFile;

  /// No description provided for @mediaLocateHashMismatch.
  ///
  /// In en, this message translates to:
  /// **'That file does not match this item. Make sure you selected the correct file.'**
  String get mediaLocateHashMismatch;

  /// No description provided for @mediaLocateExpectedSize.
  ///
  /// In en, this message translates to:
  /// **'Expected size: {sizeLabel}'**
  String mediaLocateExpectedSize(String sizeLabel);

  /// No description provided for @mediaLocateSizeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Expected size: unknown'**
  String get mediaLocateSizeUnknown;

  /// No description provided for @libraryDeleteMediaTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete from library?'**
  String get libraryDeleteMediaTitle;

  /// No description provided for @libraryDeleteMediaMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{title}\" from this device. This cannot be undone.'**
  String libraryDeleteMediaMessage(String title);

  /// No description provided for @libraryDeleteMediaTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete from library'**
  String get libraryDeleteMediaTooltip;

  /// No description provided for @libraryMediaDeleted.
  ///
  /// In en, this message translates to:
  /// **'Removed from library.'**
  String get libraryMediaDeleted;

  /// Tooltip/label shown on library items whose crafted audio is synced to cloud storage and playable from any signed-in device.
  ///
  /// In en, this message translates to:
  /// **'Synced to cloud'**
  String get cloudSyncBadgeSynced;

  /// Tooltip/label shown on crafted audios that have been queued for cloud upload but not yet completed (e.g. offline at save time).
  ///
  /// In en, this message translates to:
  /// **'Pending sync'**
  String get cloudSyncBadgePending;

  /// Tooltip/label shown on library items that have not been uploaded to cloud storage (e.g. imported user files, pre-feature crafted audios that have not yet been synced).
  ///
  /// In en, this message translates to:
  /// **'Local only'**
  String get cloudSyncBadgeLocalOnly;

  /// No description provided for @settingsSectionDeveloper.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get settingsSectionDeveloper;

  /// No description provided for @settingsAiPlaygroundTileTitle.
  ///
  /// In en, this message translates to:
  /// **'AI playground'**
  String get settingsAiPlaygroundTileTitle;

  /// No description provided for @settingsAiPlaygroundTileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Exercise ASR, chat, translation, and dictionary APIs'**
  String get settingsAiPlaygroundTileSubtitle;

  /// No description provided for @aiPlaygroundTitle.
  ///
  /// In en, this message translates to:
  /// **'AI playground'**
  String get aiPlaygroundTitle;

  /// No description provided for @aiPlaygroundIntro.
  ///
  /// In en, this message translates to:
  /// **'Exercise AI modalities using Enjoy cloud or your BYOK credentials from Settings → AI providers. Translation and dictionary follow the LLM provider.'**
  String get aiPlaygroundIntro;

  /// No description provided for @aiPlaygroundActiveProviders.
  ///
  /// In en, this message translates to:
  /// **'Active providers'**
  String get aiPlaygroundActiveProviders;

  /// BYOK provider label with preset or vendor detail
  ///
  /// In en, this message translates to:
  /// **'BYOK · {detail}'**
  String aiPlaygroundProviderByokDetail(String detail);

  /// No description provided for @aiPlaygroundPickAudio.
  ///
  /// In en, this message translates to:
  /// **'Pick audio file'**
  String get aiPlaygroundPickAudio;

  /// No description provided for @aiPlaygroundTranscribe.
  ///
  /// In en, this message translates to:
  /// **'Transcribe'**
  String get aiPlaygroundTranscribe;

  /// No description provided for @aiPlaygroundChatSystem.
  ///
  /// In en, this message translates to:
  /// **'System (optional)'**
  String get aiPlaygroundChatSystem;

  /// No description provided for @aiPlaygroundChatUser.
  ///
  /// In en, this message translates to:
  /// **'User message'**
  String get aiPlaygroundChatUser;

  /// No description provided for @aiPlaygroundSendChat.
  ///
  /// In en, this message translates to:
  /// **'Send chat'**
  String get aiPlaygroundSendChat;

  /// No description provided for @aiPlaygroundTranslateSource.
  ///
  /// In en, this message translates to:
  /// **'Source language'**
  String get aiPlaygroundTranslateSource;

  /// No description provided for @aiPlaygroundTranslateTarget.
  ///
  /// In en, this message translates to:
  /// **'Target language'**
  String get aiPlaygroundTranslateTarget;

  /// No description provided for @aiPlaygroundTranslateText.
  ///
  /// In en, this message translates to:
  /// **'Text to translate'**
  String get aiPlaygroundTranslateText;

  /// No description provided for @aiPlaygroundTranslate.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get aiPlaygroundTranslate;

  /// No description provided for @aiPlaygroundDictWord.
  ///
  /// In en, this message translates to:
  /// **'Word'**
  String get aiPlaygroundDictWord;

  /// No description provided for @aiPlaygroundDictSource.
  ///
  /// In en, this message translates to:
  /// **'Source language'**
  String get aiPlaygroundDictSource;

  /// No description provided for @aiPlaygroundDictTarget.
  ///
  /// In en, this message translates to:
  /// **'Target language'**
  String get aiPlaygroundDictTarget;

  /// No description provided for @aiPlaygroundDictLookup.
  ///
  /// In en, this message translates to:
  /// **'Dictionary lookup'**
  String get aiPlaygroundDictLookup;

  /// No description provided for @aiPlaygroundAssessmentReference.
  ///
  /// In en, this message translates to:
  /// **'Reference text (what you spoke)'**
  String get aiPlaygroundAssessmentReference;

  /// No description provided for @aiPlaygroundAssessmentLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language (e.g. en, en-US)'**
  String get aiPlaygroundAssessmentLanguage;

  /// No description provided for @aiPlaygroundAssess.
  ///
  /// In en, this message translates to:
  /// **'Run pronunciation assessment'**
  String get aiPlaygroundAssess;

  /// No description provided for @aiPlaygroundAssessmentTtsNote.
  ///
  /// In en, this message translates to:
  /// **'Enjoy TTS is not wired yet; configure TTS BYOK under AI providers for synthesis. Assessment uses the provider shown above.'**
  String get aiPlaygroundAssessmentTtsNote;

  /// No description provided for @aiPlaygroundOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get aiPlaygroundOutput;

  /// No description provided for @aiPlaygroundClearOutput.
  ///
  /// In en, this message translates to:
  /// **'Clear output'**
  String get aiPlaygroundClearOutput;

  /// No description provided for @aiPlaygroundSectionAsr.
  ///
  /// In en, this message translates to:
  /// **'ASR'**
  String get aiPlaygroundSectionAsr;

  /// No description provided for @aiPlaygroundSectionChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get aiPlaygroundSectionChat;

  /// No description provided for @aiPlaygroundSectionTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get aiPlaygroundSectionTranslation;

  /// No description provided for @aiPlaygroundSectionDictionary.
  ///
  /// In en, this message translates to:
  /// **'Dictionary'**
  String get aiPlaygroundSectionDictionary;

  /// No description provided for @aiPlaygroundSectionTtsAssessment.
  ///
  /// In en, this message translates to:
  /// **'TTS / Assessment'**
  String get aiPlaygroundSectionTtsAssessment;

  /// No description provided for @youtubePasteFromClipboard.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get youtubePasteFromClipboard;

  /// No description provided for @settingsAuthLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t refresh your account. Check your connection and try again.'**
  String get settingsAuthLoadFailed;

  /// No description provided for @settingsAppearanceTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsAppearanceTheme;

  /// No description provided for @settingsAppearanceThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsAppearanceThemeSystem;

  /// No description provided for @settingsAppearanceThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsAppearanceThemeLight;

  /// No description provided for @settingsAppearanceThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsAppearanceThemeDark;

  /// No description provided for @settingsAppearanceDisplayLanguage.
  ///
  /// In en, this message translates to:
  /// **'Display language'**
  String get settingsAppearanceDisplayLanguage;

  /// No description provided for @settingsAppearanceLearningLanguage.
  ///
  /// In en, this message translates to:
  /// **'Learning language'**
  String get settingsAppearanceLearningLanguage;

  /// No description provided for @settingsAppearanceNativeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Native language'**
  String get settingsAppearanceNativeLanguage;

  /// No description provided for @settingsLanguageSubtitleSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Also updates your Enjoy profile when online.'**
  String get settingsLanguageSubtitleSignedIn;

  /// No description provided for @settingsLanguageSubtitleDeviceOnly.
  ///
  /// In en, this message translates to:
  /// **'Stored on this device until you sign in.'**
  String get settingsLanguageSubtitleDeviceOnly;

  /// No description provided for @settingsNativeLanguageGateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only one native language is available for your learning language.'**
  String get settingsNativeLanguageGateSubtitle;

  /// No description provided for @settingsLanguageOptionEnUs.
  ///
  /// In en, this message translates to:
  /// **'English (US)'**
  String get settingsLanguageOptionEnUs;

  /// No description provided for @settingsLanguageOptionEnGb.
  ///
  /// In en, this message translates to:
  /// **'English (UK)'**
  String get settingsLanguageOptionEnGb;

  /// No description provided for @settingsLanguageOptionJaJp.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get settingsLanguageOptionJaJp;

  /// No description provided for @settingsLanguageOptionKoKr.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get settingsLanguageOptionKoKr;

  /// No description provided for @settingsLanguageOptionEsEs.
  ///
  /// In en, this message translates to:
  /// **'Spanish (Spain)'**
  String get settingsLanguageOptionEsEs;

  /// No description provided for @settingsLanguageOptionEsMx.
  ///
  /// In en, this message translates to:
  /// **'Spanish (Mexico)'**
  String get settingsLanguageOptionEsMx;

  /// No description provided for @settingsLanguageOptionFrFr.
  ///
  /// In en, this message translates to:
  /// **'French (France)'**
  String get settingsLanguageOptionFrFr;

  /// No description provided for @settingsLanguageOptionFrCa.
  ///
  /// In en, this message translates to:
  /// **'French (Canada)'**
  String get settingsLanguageOptionFrCa;

  /// No description provided for @settingsLanguageOptionZhCn.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Simplified)'**
  String get settingsLanguageOptionZhCn;

  /// No description provided for @settingsLanguageOptionArEg.
  ///
  /// In en, this message translates to:
  /// **'Arabic (Egypt)'**
  String get settingsLanguageOptionArEg;

  /// No description provided for @settingsLanguageOptionArSa.
  ///
  /// In en, this message translates to:
  /// **'Arabic (Saudi Arabia)'**
  String get settingsLanguageOptionArSa;

  /// No description provided for @settingsLanguageOptionNbNo.
  ///
  /// In en, this message translates to:
  /// **'Norwegian (Bokmål)'**
  String get settingsLanguageOptionNbNo;

  /// No description provided for @settingsLearningLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Default for Discover and import suggestions.'**
  String get settingsLearningLanguageSubtitle;

  /// No description provided for @settingsLanguagePickerTitleLearning.
  ///
  /// In en, this message translates to:
  /// **'Learning language'**
  String get settingsLanguagePickerTitleLearning;

  /// No description provided for @mediaLanguageUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get mediaLanguageUnknown;

  /// No description provided for @mediaLanguagePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Content language'**
  String get mediaLanguagePickerTitle;

  /// No description provided for @mediaEditLanguage.
  ///
  /// In en, this message translates to:
  /// **'Edit language'**
  String get mediaEditLanguage;

  /// No description provided for @mediaSetLanguageAction.
  ///
  /// In en, this message translates to:
  /// **'Set language'**
  String get mediaSetLanguageAction;

  /// No description provided for @mediaLanguageUpdated.
  ///
  /// In en, this message translates to:
  /// **'Language updated.'**
  String get mediaLanguageUpdated;

  /// No description provided for @mediaLanguageUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update language.'**
  String get mediaLanguageUpdateFailed;

  /// More menu Media entry and Edit details dialog title.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get mediaEditDetails;

  /// Edit details dialog: label of the title field.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get mediaDetailsTitleLabel;

  /// Edit details dialog: save button.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get mediaDetailsSave;

  /// Notice after saving media details.
  ///
  /// In en, this message translates to:
  /// **'Details updated.'**
  String get mediaDetailsUpdated;

  /// Notice when saving media details fails.
  ///
  /// In en, this message translates to:
  /// **'Could not update details.'**
  String get mediaDetailsUpdateFailed;

  /// Notice when the media was deleted before Edit details opened.
  ///
  /// In en, this message translates to:
  /// **'This item is no longer in your library.'**
  String get mediaDetailsMissing;

  /// No description provided for @assessmentUnavailableLanguage.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation assessment is not available for this language.'**
  String get assessmentUnavailableLanguage;

  /// No description provided for @discoverLanguageFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All languages'**
  String get discoverLanguageFilterAll;

  /// No description provided for @discoverLanguageFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Your language'**
  String get discoverLanguageFilterLabel;

  /// Compact artwork corner pill label to add a Discover video to the library.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get discoverAddShort;

  /// Inline validation error when a pasted YouTube subscription URL or handle cannot be parsed.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid YouTube channel URL, playlist URL, or @handle.'**
  String get discoverSubscribeInvalidUrl;

  /// Confirmation message before unsubscribing from a YouTube channel.
  ///
  /// In en, this message translates to:
  /// **'Stop following {name}? Videos you already added to your library will stay.'**
  String discoverUnsubscribeConfirmMessage(String name);

  /// No description provided for @settingsLanguagePickerTitleDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display language'**
  String get settingsLanguagePickerTitleDisplay;

  /// No description provided for @settingsLanguagePickerTitleNative.
  ///
  /// In en, this message translates to:
  /// **'Native language'**
  String get settingsLanguagePickerTitleNative;

  /// No description provided for @settingsKeyboardOpenCheatsheet.
  ///
  /// In en, this message translates to:
  /// **'Open shortcuts cheatsheet'**
  String get settingsKeyboardOpenCheatsheet;

  /// No description provided for @settingsKeyboardOpenCheatsheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse and customize every shortcut'**
  String get settingsKeyboardOpenCheatsheetSubtitle;

  /// No description provided for @settingsKeyboardCustomizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize shortcuts'**
  String get settingsKeyboardCustomizeTitle;

  /// No description provided for @hotkeysHelpSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search shortcuts'**
  String get hotkeysHelpSearchHint;

  /// No description provided for @hotkeysHelpEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching shortcuts'**
  String get hotkeysHelpEmpty;

  /// No description provided for @hotkeysHelpCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize shortcuts'**
  String get hotkeysHelpCustomize;

  /// No description provided for @hotkeysSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap a row to change. Press {key} anytime.'**
  String hotkeysSettingsSubtitle(String key);

  /// No description provided for @hotkeysFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter shortcuts'**
  String get hotkeysFilterHint;

  /// No description provided for @hotkeysResetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reset this shortcut'**
  String get hotkeysResetTooltip;

  /// No description provided for @hotkeysEditTooltip.
  ///
  /// In en, this message translates to:
  /// **'Change shortcut'**
  String get hotkeysEditTooltip;

  /// No description provided for @settingsAboutMadeWithCare.
  ///
  /// In en, this message translates to:
  /// **'Made with care for language learners.'**
  String get settingsAboutMadeWithCare;

  /// No description provided for @settingsAboutVersion.
  ///
  /// In en, this message translates to:
  /// **'v{version}'**
  String settingsAboutVersion(String version);

  /// No description provided for @settingsAboutOpenSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Open source'**
  String get settingsAboutOpenSourceTitle;

  /// No description provided for @settingsAboutOpenSourceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View source code on GitHub'**
  String get settingsAboutOpenSourceSubtitle;

  /// No description provided for @settingsAboutContactTitle.
  ///
  /// In en, this message translates to:
  /// **'Contact the developer'**
  String get settingsAboutContactTitle;

  /// No description provided for @settingsAboutContactSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send feedback or report a bug directly'**
  String get settingsAboutContactSubtitle;

  /// No description provided for @settingsAboutContactEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsAboutContactEmailLabel;

  /// No description provided for @settingsAboutContactWeChatLabel.
  ///
  /// In en, this message translates to:
  /// **'WeChat'**
  String get settingsAboutContactWeChatLabel;

  /// No description provided for @settingsAboutContactMixinLabel.
  ///
  /// In en, this message translates to:
  /// **'Mixin'**
  String get settingsAboutContactMixinLabel;

  /// No description provided for @settingsAboutContactCopiedEmail.
  ///
  /// In en, this message translates to:
  /// **'Email copied to clipboard'**
  String get settingsAboutContactCopiedEmail;

  /// No description provided for @settingsAboutContactCopiedWeChat.
  ///
  /// In en, this message translates to:
  /// **'WeChat ID copied to clipboard'**
  String get settingsAboutContactCopiedWeChat;

  /// No description provided for @settingsAboutContactCopiedMixin.
  ///
  /// In en, this message translates to:
  /// **'Mixin ID copied to clipboard'**
  String get settingsAboutContactCopiedMixin;

  /// No description provided for @settingsDiagnosticsLoggingTitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic logging'**
  String get settingsDiagnosticsLoggingTitle;

  /// No description provided for @settingsDiagnosticsLoggingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record extra detail for YouTube, sync, and sign-in issues'**
  String get settingsDiagnosticsLoggingSubtitle;

  /// No description provided for @settingsDiagnosticsPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Logs stay on this device until you export them. Tokens and cookies are redacted.'**
  String get settingsDiagnosticsPrivacyNote;

  /// No description provided for @settingsDiagnosticsExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export diagnostic report'**
  String get settingsDiagnosticsExportTitle;

  /// No description provided for @settingsDiagnosticsExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save a zip of recent logs for support'**
  String get settingsDiagnosticsExportSubtitle;

  /// No description provided for @settingsDiagnosticsExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic report saved.'**
  String get settingsDiagnosticsExportSuccess;

  /// No description provided for @settingsDiagnosticsExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not export diagnostic report.'**
  String get settingsDiagnosticsExportError;

  /// No description provided for @settingsCheckForUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get settingsCheckForUpdatesTitle;

  /// No description provided for @settingsCheckForUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See if a newer direct-download build is available'**
  String get settingsCheckForUpdatesSubtitle;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableTitle;

  /// No description provided for @updateAvailableBadgeSemantics.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableBadgeSemantics;

  /// No description provided for @updateMandatoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get updateMandatoryTitle;

  /// No description provided for @updateVersionLine.
  ///
  /// In en, this message translates to:
  /// **'Installed {current} → {latest}'**
  String updateVersionLine(String current, String latest);

  /// No description provided for @updateNow.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get updateNow;

  /// No description provided for @updateLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updateLater;

  /// No description provided for @updateDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get updateDismiss;

  /// No description provided for @updateCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get updateCancel;

  /// No description provided for @updateRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get updateRetry;

  /// No description provided for @updatePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing download…'**
  String get updatePreparing;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading update… {percent}%'**
  String updateDownloading(int percent);

  /// Status label paired with a right-aligned mono percentage during update download.
  ///
  /// In en, this message translates to:
  /// **'Downloading update…'**
  String get updateDownloadingStatus;

  /// No description provided for @updateVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying download…'**
  String get updateVerifying;

  /// No description provided for @updateOpeningInstaller.
  ///
  /// In en, this message translates to:
  /// **'Opening installer…'**
  String get updateOpeningInstaller;

  /// No description provided for @updateErrorDownload.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check your connection and try again.'**
  String get updateErrorDownload;

  /// No description provided for @updateErrorChecksum.
  ///
  /// In en, this message translates to:
  /// **'The download was corrupted. Please try again.'**
  String get updateErrorChecksum;

  /// No description provided for @updateErrorPermission.
  ///
  /// In en, this message translates to:
  /// **'Install permission was denied. Allow installs from this app in system settings, then retry.'**
  String get updateErrorPermission;

  /// No description provided for @updateErrorAlreadyRunning.
  ///
  /// In en, this message translates to:
  /// **'An update download is already in progress.'**
  String get updateErrorAlreadyRunning;

  /// No description provided for @updateErrorInstallation.
  ///
  /// In en, this message translates to:
  /// **'Could not open the installer. Please try again.'**
  String get updateErrorInstallation;

  /// No description provided for @updateErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Update failed. Please try again.'**
  String get updateErrorGeneric;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version.'**
  String get updateUpToDate;

  /// No description provided for @updateCheckOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates. Check your connection.'**
  String get updateCheckOffline;

  /// No description provided for @updateStoreChannelHint.
  ///
  /// In en, this message translates to:
  /// **'This build is from TestFlight or the Play Store — updates are handled by the store.'**
  String get updateStoreChannelHint;

  /// No description provided for @lookupSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Look up'**
  String get lookupSheetTitle;

  /// No description provided for @lookupSectionTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get lookupSectionTranslation;

  /// No description provided for @lookupSectionContextualTranslation.
  ///
  /// In en, this message translates to:
  /// **'Contextual translation'**
  String get lookupSectionContextualTranslation;

  /// No description provided for @lookupSectionDictionary.
  ///
  /// In en, this message translates to:
  /// **'Definition'**
  String get lookupSectionDictionary;

  /// No description provided for @lookupErrorRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get lookupErrorRetry;

  /// No description provided for @lookupEmpty.
  ///
  /// In en, this message translates to:
  /// **'No result.'**
  String get lookupEmpty;

  /// No description provided for @lookupLemma.
  ///
  /// In en, this message translates to:
  /// **'Lemma'**
  String get lookupLemma;

  /// No description provided for @lookupClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get lookupClose;

  /// No description provided for @lookupCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get lookupCopy;

  /// No description provided for @lookupCopySuccess.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get lookupCopySuccess;

  /// No description provided for @lookupTapToExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand to load'**
  String get lookupTapToExpand;

  /// No description provided for @lookupSourceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Source language'**
  String get lookupSourceLanguage;

  /// No description provided for @lookupTargetLanguage.
  ///
  /// In en, this message translates to:
  /// **'Target language'**
  String get lookupTargetLanguage;

  /// No description provided for @lookupSwapLanguages.
  ///
  /// In en, this message translates to:
  /// **'Swap languages'**
  String get lookupSwapLanguages;

  /// No description provided for @lookupPickSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose source language'**
  String get lookupPickSourceTitle;

  /// No description provided for @lookupPickTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose target language'**
  String get lookupPickTargetTitle;

  /// No description provided for @lookupRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get lookupRefresh;

  /// No description provided for @lookupCloudRequiresSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in under Settings to use cloud dictionary, translation, and contextual translation.'**
  String get lookupCloudRequiresSignIn;

  /// No description provided for @lookupSourceResetToLearning.
  ///
  /// In en, this message translates to:
  /// **'Source language reset to learning default'**
  String get lookupSourceResetToLearning;

  /// Lookup sheet credits chip: today's remaining AI credits.
  ///
  /// In en, this message translates to:
  /// **'{n} left today'**
  String lookupCreditsRemainingLabel(String n);

  /// Lookup sheet credits chip once remaining credits pass the low threshold.
  ///
  /// In en, this message translates to:
  /// **'Almost out — {n} left today'**
  String lookupCreditsRunningLowLabel(String n);

  /// No description provided for @vocabularyAddToVocabulary.
  ///
  /// In en, this message translates to:
  /// **'Add to Vocabulary'**
  String get vocabularyAddToVocabulary;

  /// No description provided for @vocabularyAddContext.
  ///
  /// In en, this message translates to:
  /// **'Add Context'**
  String get vocabularyAddContext;

  /// No description provided for @vocabularyAlreadyInVocabulary.
  ///
  /// In en, this message translates to:
  /// **'Already in Vocabulary'**
  String get vocabularyAlreadyInVocabulary;

  /// No description provided for @vocabularyAdding.
  ///
  /// In en, this message translates to:
  /// **'Adding…'**
  String get vocabularyAdding;

  /// Manual entry: the action that opens the Add word sheet (beside the page title, in the phone's segmented-control row, or on the empty word book), the sheet title and its submit button.
  ///
  /// In en, this message translates to:
  /// **'Add word'**
  String get vocabularyAddWord;

  /// No description provided for @vocabularyAddWordDescription.
  ///
  /// In en, this message translates to:
  /// **'Add a word to review it later — no context needed.'**
  String get vocabularyAddWordDescription;

  /// No description provided for @vocabularyAddWordPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Type a word…'**
  String get vocabularyAddWordPlaceholder;

  /// No description provided for @vocabularyWordAdded.
  ///
  /// In en, this message translates to:
  /// **'Word added'**
  String get vocabularyWordAdded;

  /// No description provided for @vocabularyAddWordFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add the word.'**
  String get vocabularyAddWordFailed;

  /// No description provided for @vocabularyRemoving.
  ///
  /// In en, this message translates to:
  /// **'Removing…'**
  String get vocabularyRemoving;

  /// No description provided for @vocabularyConfirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from vocabulary?'**
  String get vocabularyConfirmDeleteTitle;

  /// No description provided for @vocabularyConfirmDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This deletes the word and all of its contexts.'**
  String get vocabularyConfirmDeleteBody;

  /// No description provided for @vocabularyCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get vocabularyCancel;

  /// No description provided for @vocabularyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get vocabularyDelete;

  /// No description provided for @vocabularyTitle.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary'**
  String get vocabularyTitle;

  /// No description provided for @vocabularyProfileEntry.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary'**
  String get vocabularyProfileEntry;

  /// No description provided for @vocabularyProfileEntryHint.
  ///
  /// In en, this message translates to:
  /// **'Review saved words and flashcards'**
  String get vocabularyProfileEntryHint;

  /// No description provided for @vocabularyReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get vocabularyReview;

  /// No description provided for @vocabularyAllWords.
  ///
  /// In en, this message translates to:
  /// **'All Words'**
  String get vocabularyAllWords;

  /// No description provided for @vocabularyStatusNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get vocabularyStatusNew;

  /// No description provided for @vocabularyStatusLearning.
  ///
  /// In en, this message translates to:
  /// **'Learning'**
  String get vocabularyStatusLearning;

  /// No description provided for @vocabularyStatusReviewing.
  ///
  /// In en, this message translates to:
  /// **'Reviewing'**
  String get vocabularyStatusReviewing;

  /// No description provided for @vocabularyStatusMastered.
  ///
  /// In en, this message translates to:
  /// **'Mastered'**
  String get vocabularyStatusMastered;

  /// No description provided for @vocabularyNoWords.
  ///
  /// In en, this message translates to:
  /// **'No words yet'**
  String get vocabularyNoWords;

  /// No description provided for @vocabularyNoWordsDescription.
  ///
  /// In en, this message translates to:
  /// **'Type a word to add it yourself, or select text in a transcript to save it with its context.'**
  String get vocabularyNoWordsDescription;

  /// No description provided for @vocabularyNoDueItems.
  ///
  /// In en, this message translates to:
  /// **'Nothing due right now'**
  String get vocabularyNoDueItems;

  /// No description provided for @vocabularyNoDueItemsDescription.
  ///
  /// In en, this message translates to:
  /// **'You can still start a custom review of all words, by status, language, or a random set.'**
  String get vocabularyNoDueItemsDescription;

  /// No description provided for @vocabularyNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching words'**
  String get vocabularyNoMatches;

  /// No description provided for @vocabularyNoMatchesDescription.
  ///
  /// In en, this message translates to:
  /// **'Try a different search or clear the status and language filters.'**
  String get vocabularyNoMatchesDescription;

  /// No description provided for @vocabularyCustomReview.
  ///
  /// In en, this message translates to:
  /// **'Custom review'**
  String get vocabularyCustomReview;

  /// No description provided for @vocabularySelectReviewItems.
  ///
  /// In en, this message translates to:
  /// **'Choose what to review'**
  String get vocabularySelectReviewItems;

  /// No description provided for @vocabularyReviewDueItems.
  ///
  /// In en, this message translates to:
  /// **'Due items'**
  String get vocabularyReviewDueItems;

  /// No description provided for @vocabularyReviewDueHint.
  ///
  /// In en, this message translates to:
  /// **'Words scheduled for today or earlier'**
  String get vocabularyReviewDueHint;

  /// No description provided for @vocabularyReviewAll.
  ///
  /// In en, this message translates to:
  /// **'All words'**
  String get vocabularyReviewAll;

  /// No description provided for @vocabularyReviewAllHint.
  ///
  /// In en, this message translates to:
  /// **'Review every word in your book'**
  String get vocabularyReviewAllHint;

  /// No description provided for @vocabularyReviewByStatus.
  ///
  /// In en, this message translates to:
  /// **'By status'**
  String get vocabularyReviewByStatus;

  /// No description provided for @vocabularyReviewByStatusHint.
  ///
  /// In en, this message translates to:
  /// **'Focus on new, learning, reviewing, or mastered'**
  String get vocabularyReviewByStatusHint;

  /// No description provided for @vocabularyReviewByLanguage.
  ///
  /// In en, this message translates to:
  /// **'By language'**
  String get vocabularyReviewByLanguage;

  /// No description provided for @vocabularyReviewByLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'Limit the session to one source language'**
  String get vocabularyReviewByLanguageHint;

  /// No description provided for @vocabularyReviewRandom.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get vocabularyReviewRandom;

  /// No description provided for @vocabularyReviewRandomHint.
  ///
  /// In en, this message translates to:
  /// **'Shuffle and take a short practice set'**
  String get vocabularyReviewRandomHint;

  /// No description provided for @vocabularyNumberOfWords.
  ///
  /// In en, this message translates to:
  /// **'Number of words'**
  String get vocabularyNumberOfWords;

  /// No description provided for @vocabularyQueueCount.
  ///
  /// In en, this message translates to:
  /// **'{count} words'**
  String vocabularyQueueCount(int count);

  /// No description provided for @vocabularyStartReview.
  ///
  /// In en, this message translates to:
  /// **'Start review'**
  String get vocabularyStartReview;

  /// No description provided for @vocabularyEmptyQueue.
  ///
  /// In en, this message translates to:
  /// **'No words match this selection.'**
  String get vocabularyEmptyQueue;

  /// No description provided for @vocabularyExitReview.
  ///
  /// In en, this message translates to:
  /// **'Exit review'**
  String get vocabularyExitReview;

  /// No description provided for @vocabularyDontKnow.
  ///
  /// In en, this message translates to:
  /// **'Don\'t Know'**
  String get vocabularyDontKnow;

  /// No description provided for @vocabularyKnow.
  ///
  /// In en, this message translates to:
  /// **'Know'**
  String get vocabularyKnow;

  /// No description provided for @vocabularyKnowWell.
  ///
  /// In en, this message translates to:
  /// **'Know Well'**
  String get vocabularyKnowWell;

  /// No description provided for @vocabularySkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get vocabularySkip;

  /// No description provided for @vocabularyUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get vocabularyUndo;

  /// No description provided for @vocabularyProgress.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String vocabularyProgress(int current, int total);

  /// No description provided for @vocabularyReviewComplete.
  ///
  /// In en, this message translates to:
  /// **'Review complete'**
  String get vocabularyReviewComplete;

  /// No description provided for @vocabularyReviewCompleteDescription.
  ///
  /// In en, this message translates to:
  /// **'Nice work. Your ratings are saved.'**
  String get vocabularyReviewCompleteDescription;

  /// No description provided for @vocabularyDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get vocabularyDone;

  /// No description provided for @vocabularySearchPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search words'**
  String get vocabularySearchPlaceholder;

  /// No description provided for @vocabularyFilterStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get vocabularyFilterStatus;

  /// No description provided for @vocabularyFilterLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get vocabularyFilterLanguage;

  /// No description provided for @vocabularyFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get vocabularyFilterAll;

  /// No description provided for @vocabularyContext.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get vocabularyContext;

  /// No description provided for @vocabularyDictionary.
  ///
  /// In en, this message translates to:
  /// **'Dictionary'**
  String get vocabularyDictionary;

  /// No description provided for @vocabularyNoContextAvailable.
  ///
  /// In en, this message translates to:
  /// **'No context available'**
  String get vocabularyNoContextAvailable;

  /// No description provided for @vocabularyAddSentence.
  ///
  /// In en, this message translates to:
  /// **'Add sentence (optional)'**
  String get vocabularyAddSentence;

  /// No description provided for @vocabularySentenceAdded.
  ///
  /// In en, this message translates to:
  /// **'Sentence added'**
  String get vocabularySentenceAdded;

  /// No description provided for @vocabularyManualSource.
  ///
  /// In en, this message translates to:
  /// **'Added manually'**
  String get vocabularyManualSource;

  /// No description provided for @vocabularyDictionaryLoading.
  ///
  /// In en, this message translates to:
  /// **'Looking up definition…'**
  String get vocabularyDictionaryLoading;

  /// No description provided for @vocabularyDictionaryNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'No definition found for this word.'**
  String get vocabularyDictionaryNotAvailable;

  /// No description provided for @vocabularyOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get vocabularyOverdue;

  /// No description provided for @vocabularyToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get vocabularyToday;

  /// No description provided for @vocabularyTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get vocabularyTomorrow;

  /// No description provided for @vocabularyInDays.
  ///
  /// In en, this message translates to:
  /// **'In {days} days'**
  String vocabularyInDays(int days);

  /// No description provided for @vocabularyFlipHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to flip'**
  String get vocabularyFlipHint;

  /// No description provided for @vocabularyPronounce.
  ///
  /// In en, this message translates to:
  /// **'Pronounce'**
  String get vocabularyPronounce;

  /// No description provided for @vocabularyFlipHintShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Space to flip · 1 / 2 / 3 to rate'**
  String get vocabularyFlipHintShortcuts;

  /// No description provided for @vocabularyPlaySegment.
  ///
  /// In en, this message translates to:
  /// **'Play segment'**
  String get vocabularyPlaySegment;

  /// No description provided for @vocabularyOpenInPlayer.
  ///
  /// In en, this message translates to:
  /// **'Open in player'**
  String get vocabularyOpenInPlayer;

  /// No description provided for @vocabularyOpenInPlayerDescription.
  ///
  /// In en, this message translates to:
  /// **'Opening the player will end this review session. Your ratings so far are saved.'**
  String get vocabularyOpenInPlayerDescription;

  /// No description provided for @vocabularyEchoReading.
  ///
  /// In en, this message translates to:
  /// **'Echo reading'**
  String get vocabularyEchoReading;

  /// No description provided for @vocabularyPracticeDismiss.
  ///
  /// In en, this message translates to:
  /// **'Close practice'**
  String get vocabularyPracticeDismiss;

  /// No description provided for @vocabularyPracticePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get vocabularyPracticePause;

  /// No description provided for @vocabularyPreviousContext.
  ///
  /// In en, this message translates to:
  /// **'Previous context'**
  String get vocabularyPreviousContext;

  /// No description provided for @vocabularyNextContext.
  ///
  /// In en, this message translates to:
  /// **'Next context'**
  String get vocabularyNextContext;

  /// No description provided for @vocabularyContextOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{current} of {total}'**
  String vocabularyContextOfTotal(int current, int total);

  /// No description provided for @vocabularyContextualTranslation.
  ///
  /// In en, this message translates to:
  /// **'Contextual translation'**
  String get vocabularyContextualTranslation;

  /// No description provided for @vocabularyFetchDictionary.
  ///
  /// In en, this message translates to:
  /// **'Look up dictionary'**
  String get vocabularyFetchDictionary;

  /// No description provided for @vocabularyFetchContextual.
  ///
  /// In en, this message translates to:
  /// **'Translate context'**
  String get vocabularyFetchContextual;

  /// No description provided for @vocabularyFetching.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get vocabularyFetching;

  /// No description provided for @vocabularyAiFetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Try again when online.'**
  String get vocabularyAiFetchFailed;

  /// No description provided for @vocabularyMediaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Media actions unavailable for this context'**
  String get vocabularyMediaUnavailable;

  /// No description provided for @vocabularyMediaPlayFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play this segment'**
  String get vocabularyMediaPlayFailed;

  /// No description provided for @vocabularyMediaOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this media'**
  String get vocabularyMediaOpenFailed;

  /// No description provided for @vocabularyConfirmContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get vocabularyConfirmContinue;

  /// No description provided for @vocabularyUnknownSource.
  ///
  /// In en, this message translates to:
  /// **'Unknown source'**
  String get vocabularyUnknownSource;

  /// No description provided for @vocabularyLocatorLabel.
  ///
  /// In en, this message translates to:
  /// **'{start} · {duration}s'**
  String vocabularyLocatorLabel(String start, String duration);

  /// No description provided for @vocabularyExportToAnki.
  ///
  /// In en, this message translates to:
  /// **'Export to Anki'**
  String get vocabularyExportToAnki;

  /// No description provided for @vocabularyExportDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Export to Anki'**
  String get vocabularyExportDialogTitle;

  /// No description provided for @vocabularyExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get vocabularyExport;

  /// No description provided for @vocabularyNoItemsToExport.
  ///
  /// In en, this message translates to:
  /// **'No items to export'**
  String get vocabularyNoItemsToExport;

  /// No description provided for @vocabularyProRequired.
  ///
  /// In en, this message translates to:
  /// **'Pro required'**
  String get vocabularyProRequired;

  /// No description provided for @vocabularyProRequiredDescription.
  ///
  /// In en, this message translates to:
  /// **'Anki export is available on Enjoy Pro. Upgrade to export your vocabulary as Anki CSV cards.'**
  String get vocabularyProRequiredDescription;

  /// No description provided for @vocabularyUpgradeToPro.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro'**
  String get vocabularyUpgradeToPro;

  /// No description provided for @vocabularyExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary exported.'**
  String get vocabularyExportSuccess;

  /// No description provided for @vocabularyExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not export vocabulary.'**
  String get vocabularyExportError;

  /// No description provided for @vocabularyExportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled.'**
  String get vocabularyExportCancelled;

  /// No description provided for @vocabularyExportSparseCacheHint.
  ///
  /// In en, this message translates to:
  /// **'Card backs are richer when dictionary and contextual translations were saved during review.'**
  String get vocabularyExportSparseCacheHint;

  /// No description provided for @vocabularyExportProgress.
  ///
  /// In en, this message translates to:
  /// **'Exporting…'**
  String get vocabularyExportProgress;

  /// No description provided for @authRequiredCloudFeaturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Account required'**
  String get authRequiredCloudFeaturesTitle;

  /// No description provided for @practicePosterShareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share practice poster'**
  String get practicePosterShareTooltip;

  /// No description provided for @practicePosterPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Share your practice'**
  String get practicePosterPreviewTitle;

  /// No description provided for @practicePosterTagline.
  ///
  /// In en, this message translates to:
  /// **'Shadow reading'**
  String get practicePosterTagline;

  /// No description provided for @practicePosterStatTakes.
  ///
  /// In en, this message translates to:
  /// **'Takes'**
  String get practicePosterStatTakes;

  /// No description provided for @practicePosterStatSentences.
  ///
  /// In en, this message translates to:
  /// **'Sentences'**
  String get practicePosterStatSentences;

  /// No description provided for @practicePosterStatSpoken.
  ///
  /// In en, this message translates to:
  /// **'Spoken'**
  String get practicePosterStatSpoken;

  /// No description provided for @practicePosterQrHint.
  ///
  /// In en, this message translates to:
  /// **'Scan to download Enjoy Player\nplayer.enjoy.bot'**
  String get practicePosterQrHint;

  /// No description provided for @practicePosterShareAction.
  ///
  /// In en, this message translates to:
  /// **'Share poster'**
  String get practicePosterShareAction;

  /// No description provided for @practicePosterShareLabel.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get practicePosterShareLabel;

  /// No description provided for @practicePosterShareSuccess.
  ///
  /// In en, this message translates to:
  /// **'Poster shared.'**
  String get practicePosterShareSuccess;

  /// No description provided for @practicePosterSaveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Poster saved.'**
  String get practicePosterSaveSuccess;

  /// No description provided for @practicePosterExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not share practice poster.'**
  String get practicePosterExportError;

  /// No description provided for @practicePosterLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load practice data for this video.'**
  String get practicePosterLoadError;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get notFoundTitle;

  /// No description provided for @notFoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find {uri}.'**
  String notFoundSubtitle(String uri);

  /// No description provided for @notFoundBackHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get notFoundBackHome;

  /// No description provided for @recoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Local data needs attention'**
  String get recoveryTitle;

  /// No description provided for @recoverySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoy Player could not open its local database. The most common cause is a partial update. Your data is still on disk; you can copy the error before continuing.'**
  String get recoverySubtitle;

  /// No description provided for @recoveryOpenLogs.
  ///
  /// In en, this message translates to:
  /// **'Open logs folder'**
  String get recoveryOpenLogs;

  /// No description provided for @recoveryOpenLogsError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the logs folder.'**
  String get recoveryOpenLogsError;

  /// No description provided for @recoveryCopyError.
  ///
  /// In en, this message translates to:
  /// **'Copy error'**
  String get recoveryCopyError;

  /// No description provided for @recoveryCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Error details copied to clipboard.'**
  String get recoveryCopiedToClipboard;

  /// No description provided for @recoveryCopyErrorFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy error details to clipboard.'**
  String get recoveryCopyErrorFailed;

  /// No description provided for @recoveryResetLibrary.
  ///
  /// In en, this message translates to:
  /// **'Reset local library'**
  String get recoveryResetLibrary;

  /// No description provided for @recoveryResetLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Wipe the local database and start fresh. Your cloud library is not affected. A backup of the current state is written to the application support directory before the wipe.'**
  String get recoveryResetLibrarySubtitle;

  /// No description provided for @recoveryResetLibraryConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset local library?'**
  String get recoveryResetLibraryConfirmTitle;

  /// No description provided for @recoveryResetLibraryConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your local library, recordings, transcripts, and sync queue. The cloud library (if signed in) is preserved. A backup is written to the application support directory first.'**
  String get recoveryResetLibraryConfirmBody;

  /// No description provided for @recoveryResetLibraryConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Reset everything'**
  String get recoveryResetLibraryConfirmAction;

  /// No description provided for @recoveryResetLibraryBackupError.
  ///
  /// In en, this message translates to:
  /// **'Backup failed — the local database was not wiped. The error has been logged.'**
  String get recoveryResetLibraryBackupError;

  /// No description provided for @recoveryResetLibrarySuccess.
  ///
  /// In en, this message translates to:
  /// **'Local library reset. Reloading your data…'**
  String get recoveryResetLibrarySuccess;

  /// No description provided for @recoveryResetLibraryError.
  ///
  /// In en, this message translates to:
  /// **'Could not reset the local library.'**
  String get recoveryResetLibraryError;

  /// No description provided for @widgetErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get widgetErrorTitle;

  /// No description provided for @widgetErrorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This screen hit an unexpected error. You can copy the details below and try navigating elsewhere.'**
  String get widgetErrorSubtitle;

  /// No description provided for @settingsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get settingsSearchHint;

  /// No description provided for @settingsSearchNoResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching settings'**
  String get settingsSearchNoResultsTitle;

  /// No description provided for @settingsSearchNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try a different word, or clear your search to browse everything.'**
  String get settingsSearchNoResultsHint;

  /// No description provided for @settingsSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get settingsSearchClear;

  /// No description provided for @importCraftFromText.
  ///
  /// In en, this message translates to:
  /// **'Craft…'**
  String get importCraftFromText;

  /// No description provided for @homeCraftAction.
  ///
  /// In en, this message translates to:
  /// **'Craft'**
  String get homeCraftAction;

  /// No description provided for @craftTargetLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Learning language'**
  String get craftTargetLanguageLabel;

  /// No description provided for @craftPasteFromClipboard.
  ///
  /// In en, this message translates to:
  /// **'Paste from clipboard'**
  String get craftPasteFromClipboard;

  /// No description provided for @craftOfflineBanner.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Craft needs an internet connection.'**
  String get craftOfflineBanner;

  /// No description provided for @craftSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use Craft'**
  String get craftSignInRequired;

  /// No description provided for @craftSignInCta.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get craftSignInCta;

  /// No description provided for @craftFailureTts.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t turn the text into audio. Check your TTS provider settings or try again.'**
  String get craftFailureTts;

  /// No description provided for @craftFailureTranslate.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t translate the text. Try again or switch to Speak directly.'**
  String get craftFailureTranslate;

  /// No description provided for @libraryProviderCraftBadge.
  ///
  /// In en, this message translates to:
  /// **'Craft'**
  String get libraryProviderCraftBadge;

  /// No description provided for @craftScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Craft'**
  String get craftScreenTitle;

  /// No description provided for @craftCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get craftCopiedToClipboard;

  /// No description provided for @craftVoiceLabel.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get craftVoiceLabel;

  /// No description provided for @craftCaptureStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get craftCaptureStop;

  /// No description provided for @craftCaptureCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get craftCaptureCancel;

  /// No description provided for @craftFailureAsr.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t hear you clearly. Try recording again.'**
  String get craftFailureAsr;

  /// No description provided for @craftFailureEmptyTranscript.
  ///
  /// In en, this message translates to:
  /// **'That was too short. Try speaking a bit longer.'**
  String get craftFailureEmptyTranscript;

  /// Generic fallback message when loading data fails in an unexpected way.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGenericLoadFailed;

  /// No description provided for @subscriptionAutoRenewMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get subscriptionAutoRenewMonthly;

  /// No description provided for @subscriptionAutoRenewYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get subscriptionAutoRenewYearly;

  /// No description provided for @subscriptionAutoRenewPriceMonth.
  ///
  /// In en, this message translates to:
  /// **'{amount}/month'**
  String subscriptionAutoRenewPriceMonth(String amount);

  /// No description provided for @subscriptionAutoRenewPriceYear.
  ///
  /// In en, this message translates to:
  /// **'{amount}/year'**
  String subscriptionAutoRenewPriceYear(String amount);

  /// No description provided for @subscriptionAutoRenewOn.
  ///
  /// In en, this message translates to:
  /// **'Auto-renew on'**
  String get subscriptionAutoRenewOn;

  /// No description provided for @subscriptionAutoRenewProvider.
  ///
  /// In en, this message translates to:
  /// **'Billed via {provider}'**
  String subscriptionAutoRenewProvider(String provider);

  /// No description provided for @subscriptionAutoRenewCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel auto-renew'**
  String get subscriptionAutoRenewCancel;

  /// No description provided for @subscriptionAutoRenewCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel auto-renew?'**
  String get subscriptionAutoRenewCancelConfirmTitle;

  /// No description provided for @subscriptionAutoRenewCancelConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'You keep {tier} until {date}. You will not be charged again for this subscription.'**
  String subscriptionAutoRenewCancelConfirmMessage(String tier, String date);

  /// No description provided for @subscriptionAutoRenewCancelConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel auto-renew'**
  String get subscriptionAutoRenewCancelConfirmAction;

  /// No description provided for @subscriptionAutoRenewCancelKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep auto-renew'**
  String get subscriptionAutoRenewCancelKeep;

  /// No description provided for @subscriptionAutoRenewCancelSuccess.
  ///
  /// In en, this message translates to:
  /// **'Auto-renew canceled. {tier} remains until {date}.'**
  String subscriptionAutoRenewCancelSuccess(String tier, String date);

  /// No description provided for @subscriptionAutoRenewCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel auto-renew. Try again.'**
  String get subscriptionAutoRenewCancelFailed;

  /// No description provided for @subscriptionAutoRenewConflict.
  ///
  /// In en, this message translates to:
  /// **'You already have an active auto-renew subscription.'**
  String get subscriptionAutoRenewConflict;

  /// No description provided for @subscriptionAutoRenewPlansUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Auto-renew plans are not available right now.'**
  String get subscriptionAutoRenewPlansUnavailable;

  /// No description provided for @subscriptionProMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re on Pro'**
  String get subscriptionProMemberTitle;

  /// No description provided for @subscriptionAutoRenewEndingSoon.
  ///
  /// In en, this message translates to:
  /// **'Auto-renew is off — {tier} continues until the date above'**
  String subscriptionAutoRenewEndingSoon(String tier);

  /// No description provided for @creditsPackagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Credits packages'**
  String get creditsPackagesTitle;

  /// No description provided for @creditsPackagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One-time permanent credits — not a subscription'**
  String get creditsPackagesSubtitle;

  /// No description provided for @creditsPackageBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy credits'**
  String get creditsPackageBuy;

  /// No description provided for @creditsPackageConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Buy credits package?'**
  String get creditsPackageConfirmTitle;

  /// No description provided for @creditsPackageConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Pay {price} for {credits} permanent credits. This does not change your subscription.'**
  String creditsPackageConfirmMessage(String price, String credits);

  /// No description provided for @creditsPackageConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Continue to payment'**
  String get creditsPackageConfirmAction;

  /// No description provided for @creditsPackageVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying your credits purchase…'**
  String get creditsPackageVerifying;

  /// No description provided for @creditsPackageVerifyTimeout.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t confirm credits yet — pull to refresh or check again shortly.'**
  String get creditsPackageVerifyTimeout;

  /// No description provided for @creditsPackagePurchaseSuccess.
  ///
  /// In en, this message translates to:
  /// **'Permanent credits updated.'**
  String get creditsPackagePurchaseSuccess;

  /// No description provided for @creditsPackagePurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Credits package purchase failed'**
  String get creditsPackagePurchaseFailed;

  /// No description provided for @creditsPermanentAvailable.
  ///
  /// In en, this message translates to:
  /// **'{count} permanent credits available'**
  String creditsPermanentAvailable(String count);

  /// No description provided for @subscriptionCreditsLimitMessageWithPackages.
  ///
  /// In en, this message translates to:
  /// **'AI credits limit reached. Upgrade to Pro or buy a credits package to continue.'**
  String get subscriptionCreditsLimitMessageWithPackages;

  /// No description provided for @subscriptionViewPlansAndPackages.
  ///
  /// In en, this message translates to:
  /// **'View plans & packages'**
  String get subscriptionViewPlansAndPackages;

  /// No description provided for @creditsExhaustedDetailed.
  ///
  /// In en, this message translates to:
  /// **'This action needs {required} credits, but only {remaining} are left today.'**
  String creditsExhaustedDetailed(int required, int remaining);

  /// No description provided for @creditsExhaustedResets.
  ///
  /// In en, this message translates to:
  /// **'Credits reset at {time}.'**
  String creditsExhaustedResets(String time);

  /// No description provided for @byokProviderBillingMessage.
  ///
  /// In en, this message translates to:
  /// **'Your AI provider declined this request. Please check your provider\'s billing or plan.'**
  String get byokProviderBillingMessage;

  /// No description provided for @pronouncePlay.
  ///
  /// In en, this message translates to:
  /// **'Play pronunciation'**
  String get pronouncePlay;

  /// No description provided for @pronounceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop pronunciation'**
  String get pronounceStop;

  /// No description provided for @pronounceLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading pronunciation…'**
  String get pronounceLoading;

  /// No description provided for @pronounceUnavailableLanguage.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation unavailable for this language'**
  String get pronounceUnavailableLanguage;

  /// No description provided for @pronounceTextTooLong.
  ///
  /// In en, this message translates to:
  /// **'Text is too long to pronounce'**
  String get pronounceTextTooLong;

  /// No description provided for @pronounceFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play pronunciation'**
  String get pronounceFailed;

  /// No description provided for @pronounceSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to hear pronunciation'**
  String get pronounceSignInRequired;

  /// Tooltip for playing the full assessment take from the result dialog.
  ///
  /// In en, this message translates to:
  /// **'Play my recording'**
  String get assessmentPlayMyRecording;

  /// Tooltip while the assessment take is playing.
  ///
  /// In en, this message translates to:
  /// **'Stop my recording'**
  String get assessmentStopMyRecording;

  /// Tooltip when the take path is missing or the file cannot be read.
  ///
  /// In en, this message translates to:
  /// **'Recording file is unavailable'**
  String get assessmentRecordingUnavailable;

  /// Tooltip for playing the timed word clip from the learner take.
  ///
  /// In en, this message translates to:
  /// **'Play my recording of this word'**
  String get assessmentPlayMyClip;

  /// Tooltip while the word clip is playing.
  ///
  /// In en, this message translates to:
  /// **'Stop my recording of this word'**
  String get assessmentStopMyClip;

  /// Tooltip when word timing is missing, omitted, or zero duration.
  ///
  /// In en, this message translates to:
  /// **'No recording clip for this word'**
  String get assessmentClipUnavailable;

  /// No description provided for @subscriptionTierCatalogDescription.
  ///
  /// In en, this message translates to:
  /// **'Every tier includes core AI learning tools; paid plans expand daily credits and study exports.'**
  String get subscriptionTierCatalogDescription;

  /// No description provided for @subscriptionTierCatalogRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get subscriptionTierCatalogRecommended;

  /// No description provided for @subscriptionTierCatalogChoosePro.
  ///
  /// In en, this message translates to:
  /// **'Choose Pro'**
  String get subscriptionTierCatalogChoosePro;

  /// No description provided for @subscriptionTierCatalogExtendPro.
  ///
  /// In en, this message translates to:
  /// **'Extend Pro'**
  String get subscriptionTierCatalogExtendPro;

  /// No description provided for @subscriptionTierCatalogChooseLite.
  ///
  /// In en, this message translates to:
  /// **'Choose Lite'**
  String get subscriptionTierCatalogChooseLite;

  /// No description provided for @subscriptionTierCatalogExtendLite.
  ///
  /// In en, this message translates to:
  /// **'Extend Lite'**
  String get subscriptionTierCatalogExtendLite;

  /// No description provided for @subscriptionTierCatalogNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Downgrade is not available'**
  String get subscriptionTierCatalogNotSelected;

  /// No description provided for @subscriptionUpgradedToLite.
  ///
  /// In en, this message translates to:
  /// **'You\'re now Lite — enjoy!'**
  String get subscriptionUpgradedToLite;

  /// No description provided for @subscriptionTierCatalogIntervalYearSavings.
  ///
  /// In en, this message translates to:
  /// **'Save {percent}%'**
  String subscriptionTierCatalogIntervalYearSavings(String percent);

  /// No description provided for @subscriptionTierCatalogPerMonth.
  ///
  /// In en, this message translates to:
  /// **'month'**
  String get subscriptionTierCatalogPerMonth;

  /// No description provided for @subscriptionTierCatalogPerYear.
  ///
  /// In en, this message translates to:
  /// **'year'**
  String get subscriptionTierCatalogPerYear;

  /// No description provided for @subscriptionPurchaseModalUnifiedTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose how to pay for {tier} · {interval}'**
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval);

  /// No description provided for @subscriptionPurchaseModalUnifiedDescription.
  ///
  /// In en, this message translates to:
  /// **'Auto-renew keeps your subscription active and renews automatically. Pay once buys a fixed prepaid period with no auto-renew.'**
  String get subscriptionPurchaseModalUnifiedDescription;

  /// No description provided for @subscriptionPurchaseModalAutoRenewActiveWarning.
  ///
  /// In en, this message translates to:
  /// **'You already have an active auto-renew subscription. Cancel it to switch billing options.'**
  String get subscriptionPurchaseModalAutoRenewActiveWarning;

  /// No description provided for @subscriptionPurchaseModalOptionAutoRenew.
  ///
  /// In en, this message translates to:
  /// **'Auto-renew'**
  String get subscriptionPurchaseModalOptionAutoRenew;

  /// No description provided for @subscriptionPurchaseModalOptionAutoRenewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recommended — renews automatically. Cancel anytime.'**
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle;

  /// No description provided for @subscriptionPurchaseModalOptionAutoRenewFootnote.
  ///
  /// In en, this message translates to:
  /// **'Billed via Stripe'**
  String get subscriptionPurchaseModalOptionAutoRenewFootnote;

  /// No description provided for @subscriptionPurchaseModalOptionPrepaid.
  ///
  /// In en, this message translates to:
  /// **'Pay once'**
  String get subscriptionPurchaseModalOptionPrepaid;

  /// No description provided for @subscriptionPurchaseModalOptionPrepaidSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No auto-renew. Pay for a fixed period up front.'**
  String get subscriptionPurchaseModalOptionPrepaidSubtitle;

  /// No description provided for @subscriptionPurchaseModalOptionPrepaidFootnote.
  ///
  /// In en, this message translates to:
  /// **'One-time payment'**
  String get subscriptionPurchaseModalOptionPrepaidFootnote;

  /// No description provided for @subscriptionPurchaseModalSubscribeAutoRenewCta.
  ///
  /// In en, this message translates to:
  /// **'Subscribe with auto-renew'**
  String get subscriptionPurchaseModalSubscribeAutoRenewCta;

  /// No description provided for @subscriptionBalanceToCreditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Convert balance to permanent credits'**
  String get subscriptionBalanceToCreditsTitle;

  /// No description provided for @subscriptionBalanceToCreditsDescriptionWithPreview.
  ///
  /// In en, this message translates to:
  /// **'Move your {usd} legacy balance to ~{credits} permanent credits on the credits page.'**
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  );

  /// No description provided for @subscriptionBalanceToCreditsDescriptionEmpty.
  ///
  /// In en, this message translates to:
  /// **'Once you have a balance from prior deposits, convert it to permanent credits here.'**
  String get subscriptionBalanceToCreditsDescriptionEmpty;

  /// No description provided for @subscriptionBalanceToCreditsCta.
  ///
  /// In en, this message translates to:
  /// **'Convert to credits'**
  String get subscriptionBalanceToCreditsCta;

  /// No description provided for @subscriptionBalanceToCreditsComingSoonTitle.
  ///
  /// In en, this message translates to:
  /// **'Balance transfer coming soon'**
  String get subscriptionBalanceToCreditsComingSoonTitle;

  /// No description provided for @subscriptionBalanceToCreditsComingSoonMessage.
  ///
  /// In en, this message translates to:
  /// **'You have {usd} in legacy balance. The transfer-to-credits flow is rolling out to the desktop app in a future update. Until then, manage your balance on the web app.'**
  String subscriptionBalanceToCreditsComingSoonMessage(String usd);

  /// No description provided for @onboardingTipSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingTipSkip;

  /// No description provided for @onboardingTipHomeImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import media'**
  String get onboardingTipHomeImportTitle;

  /// No description provided for @onboardingTipHomeImportBody.
  ///
  /// In en, this message translates to:
  /// **'Bring in a local file or YouTube video to practice with.'**
  String get onboardingTipHomeImportBody;

  /// No description provided for @onboardingTipHomeCraftTitle.
  ///
  /// In en, this message translates to:
  /// **'Craft'**
  String get onboardingTipHomeCraftTitle;

  /// No description provided for @onboardingTipHomeCraftBody.
  ///
  /// In en, this message translates to:
  /// **'Create practice audio from text when you do not have a video yet.'**
  String get onboardingTipHomeCraftBody;

  /// No description provided for @onboardingTipEmptyTranscriptLocalTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a transcript'**
  String get onboardingTipEmptyTranscriptLocalTitle;

  /// No description provided for @onboardingTipEmptyTranscriptLocalBody.
  ///
  /// In en, this message translates to:
  /// **'Extract subtitles from the file or import a subtitle file so you can practice line by line.'**
  String get onboardingTipEmptyTranscriptLocalBody;

  /// No description provided for @onboardingTipEmptyTranscriptYoutubeTitle.
  ///
  /// In en, this message translates to:
  /// **'Fetch transcript'**
  String get onboardingTipEmptyTranscriptYoutubeTitle;

  /// No description provided for @onboardingTipEmptyTranscriptYoutubeBody.
  ///
  /// In en, this message translates to:
  /// **'Pull captions for this YouTube video from the cloud to unlock practice.'**
  String get onboardingTipEmptyTranscriptYoutubeBody;

  /// No description provided for @onboardingTipEchoTitle.
  ///
  /// In en, this message translates to:
  /// **'Echo mode'**
  String get onboardingTipEchoTitle;

  /// No description provided for @onboardingTipEchoBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on Echo to shadow each line and practice speaking along with the audio.'**
  String get onboardingTipEchoBody;

  /// No description provided for @onboardingTipRecordTitle.
  ///
  /// In en, this message translates to:
  /// **'Record yourself'**
  String get onboardingTipRecordTitle;

  /// No description provided for @onboardingTipRecordBody.
  ///
  /// In en, this message translates to:
  /// **'Record your voice on a line, then compare it with the original.'**
  String get onboardingTipRecordBody;

  /// No description provided for @onboardingTipAssessTitle.
  ///
  /// In en, this message translates to:
  /// **'Assess pronunciation'**
  String get onboardingTipAssessTitle;

  /// No description provided for @onboardingTipAssessBody.
  ///
  /// In en, this message translates to:
  /// **'After you record, check pronunciation feedback for that take.'**
  String get onboardingTipAssessBody;

  /// No description provided for @settingsResetProductTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset product tips'**
  String get settingsResetProductTipsTitle;

  /// No description provided for @settingsResetProductTipsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show Home and Player tips again as if you were new.'**
  String get settingsResetProductTipsSubtitle;

  /// No description provided for @settingsResetProductTipsConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset product tips?'**
  String get settingsResetProductTipsConfirmTitle;

  /// No description provided for @settingsResetProductTipsConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Tips for Craft, Import, transcripts, and practice will show again. Your library and account stay unchanged.'**
  String get settingsResetProductTipsConfirmBody;

  /// No description provided for @settingsResetProductTipsConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Reset tips'**
  String get settingsResetProductTipsConfirmAction;

  /// No description provided for @settingsResetProductTipsDone.
  ///
  /// In en, this message translates to:
  /// **'Product tips reset'**
  String get settingsResetProductTipsDone;

  /// No description provided for @settingsAnalyticsCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'Usage analytics'**
  String get settingsAnalyticsCaptureTitle;

  /// No description provided for @settingsAnalyticsCaptureSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Share anonymous usage data to help improve Enjoy. Never includes your media, transcripts, or notes.'**
  String get settingsAnalyticsCaptureSubtitle;

  /// No description provided for @transcriptEmptyFetchYoutube.
  ///
  /// In en, this message translates to:
  /// **'Fetch transcript'**
  String get transcriptEmptyFetchYoutube;

  /// Caption under the minutes practiced inside the Home goal ring.
  ///
  /// In en, this message translates to:
  /// **'of {minutes} min'**
  String homeGoalOfMinutes(int minutes);

  /// Home goal card summary while the goal is not met.
  ///
  /// In en, this message translates to:
  /// **'{done} / {goal} min · {left} min to go'**
  String homeGoalProgressRemaining(int done, int goal, int left);

  /// Home goal card summary once the goal is met.
  ///
  /// In en, this message translates to:
  /// **'{done} / {goal} min'**
  String homeGoalProgressDone(int done, int goal);

  /// Button on the Home Continue practicing card.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get homeContinueAction;

  /// Link beside the Home Recent media heading.
  ///
  /// In en, this message translates to:
  /// **'Open library'**
  String get homeOpenLibrary;

  /// Continue practicing meta: the transcript line to resume at.
  ///
  /// In en, this message translates to:
  /// **'line {line} of {total}'**
  String homeContinueLine(int line, int total);

  /// Continue practicing meta when the session was in Echo.
  ///
  /// In en, this message translates to:
  /// **'Echo on'**
  String get homeContinueEchoOn;

  /// Media tile meta: added or opened today.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get mediaRelativeToday;

  /// Media tile meta: added or opened yesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get mediaRelativeYesterday;

  /// Library tile meta: when the item was added (date is today / yesterday / a short date).
  ///
  /// In en, this message translates to:
  /// **'Added {date}'**
  String libraryTileAdded(String date);

  /// Overline above the Vocabulary page title.
  ///
  /// In en, this message translates to:
  /// **'Your word book'**
  String get vocabularyOverline;

  /// Vocabulary header action that starts a due-items review.
  ///
  /// In en, this message translates to:
  /// **'Review {count} due'**
  String vocabularyReviewDueAction(int count);

  /// Unit after the due count on the Vocabulary due card.
  ///
  /// In en, this message translates to:
  /// **'due today'**
  String get vocabularyDueToday;

  /// Vocabulary due card caption with the estimated review time.
  ///
  /// In en, this message translates to:
  /// **'Words scheduled for today or earlier · about {minutes} min'**
  String vocabularyDueEstimate(int minutes);

  /// Caption on the Vocabulary status breakdown card.
  ///
  /// In en, this message translates to:
  /// **'by status'**
  String get vocabularyByStatus;

  /// Headline of the Vocabulary Review tab due card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} word is waiting} other{{count} words are waiting}}'**
  String vocabularyDueWaiting(int count);

  /// Body of the Vocabulary Review tab due card.
  ///
  /// In en, this message translates to:
  /// **'Words scheduled for today or earlier. Space flips a card; 1, 2 and 3 rate it.'**
  String get vocabularyDueReviewBody;

  /// Vocabulary filter button: the filter name and its current value.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String vocabularyFilterValue(String label, String value);

  /// Stepper button: fewer words.
  ///
  /// In en, this message translates to:
  /// **'Fewer'**
  String get vocabularyFewer;

  /// Stepper button: more words.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get vocabularyMore;

  /// Pro badge on the Export to Anki button.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get vocabularyProBadge;

  /// Overline above the Library title for local media.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get libraryOverlineLocal;

  /// Overline above the Library title for cloud media.
  ///
  /// In en, this message translates to:
  /// **'Saved to your Enjoy account'**
  String get libraryOverlineCloud;

  /// Line above library results while a search is active.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 match for “{query}”} other{{count} matches for “{query}”}}'**
  String librarySearchResults(int count, String query);

  /// Caption on the Profile practice card.
  ///
  /// In en, this message translates to:
  /// **'Synced from your account'**
  String get profileSyncedFromAccount;

  /// Overline of the Profile credits card.
  ///
  /// In en, this message translates to:
  /// **'Credits today'**
  String get profileCreditsToday;

  /// Link from the Profile credits card to the credits log.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get profileCreditsUsageLink;

  /// Profile credits card caption.
  ///
  /// In en, this message translates to:
  /// **'Resets daily'**
  String get profileCreditsResetsDaily;

  /// Profile credits card caption when permanent credits exist (count is formatted).
  ///
  /// In en, this message translates to:
  /// **'Resets daily · plus {count} permanent credits'**
  String profileCreditsResetsWithPermanent(String count);

  /// Profile credits card caption once usage passes the low threshold.
  ///
  /// In en, this message translates to:
  /// **'Today\'s credits are almost used up'**
  String get profileCreditsRunningLow;

  /// Profile practice card hint while every stat is zero.
  ///
  /// In en, this message translates to:
  /// **'Start your first echo session to fill these in'**
  String get profilePracticeEmptyHint;

  /// Unit after a minute figure on the Profile practice card.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get profileMinutesUnit;

  /// Profile list: due words value beside Vocabulary.
  ///
  /// In en, this message translates to:
  /// **'{count} due'**
  String vocabularyReviewDueValue(int count);

  /// Overline above the Discover title.
  ///
  /// In en, this message translates to:
  /// **'YouTube channels you follow'**
  String get discoverOverline;

  /// Heading above the Discover feed.
  ///
  /// In en, this message translates to:
  /// **'Recent uploads'**
  String get discoverRecentUploads;

  /// Caption beside Recent uploads: how fresh the feed is.
  ///
  /// In en, this message translates to:
  /// **'Updated {age}'**
  String discoverUpdatedAgo(String age);

  /// Compact age of a feed entry or refresh.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String discoverHoursAgo(int count);

  /// Compact age of a feed entry or refresh.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String discoverDaysAgo(int count);

  /// Compact age of a feed entry or refresh.
  ///
  /// In en, this message translates to:
  /// **'{count}m ago'**
  String discoverMinutesAgo(int count);

  /// Age of a feed entry or refresh under a minute old.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get discoverJustNow;

  /// Discover feed tile action button.
  ///
  /// In en, this message translates to:
  /// **'Add to library'**
  String get discoverAddToLibraryAction;

  /// Trailing tile in the Discover channel strip; opens manage / subscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get discoverStripSubscribe;

  /// Subscription summary strip cell.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get subscriptionSummaryCurrentPlan;

  /// Subscription summary strip cell.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get subscriptionSummaryStatus;

  /// Subscription summary strip cell.
  ///
  /// In en, this message translates to:
  /// **'Expiration'**
  String get subscriptionSummaryExpiration;

  /// Subscription summary strip cell.
  ///
  /// In en, this message translates to:
  /// **'Daily credits limit'**
  String get subscriptionSummaryDailyCredits;

  /// Heading above the plan catalog.
  ///
  /// In en, this message translates to:
  /// **'Choose your plan'**
  String get subscriptionChoosePlan;

  /// Caption at the trailing edge of the credits filter row.
  ///
  /// In en, this message translates to:
  /// **'UTC dates'**
  String get creditsUsageUtcDates;

  /// Subscription link card to the Credits screen.
  ///
  /// In en, this message translates to:
  /// **'Credits packages'**
  String get subscriptionPackagesLink;

  /// Short label for the Echo mode segment in the player top bar.
  ///
  /// In en, this message translates to:
  /// **'Echo'**
  String get playerEchoShort;

  /// No description provided for @playerLineOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Line {line} of {total}'**
  String playerLineOfTotal(Object line, Object total);

  /// No description provided for @syncLastSyncToday.
  ///
  /// In en, this message translates to:
  /// **'Today, {time}'**
  String syncLastSyncToday(String time);

  /// No description provided for @syncRowWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get syncRowWaiting;

  /// No description provided for @syncRowFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get syncRowFailed;

  /// No description provided for @syncRowRetries.
  ///
  /// In en, this message translates to:
  /// **'{count} attempts'**
  String syncRowRetries(int count);

  /// No description provided for @syncEntityRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get syncEntityRecording;

  /// No description provided for @syncEntityVocabulary.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary item'**
  String get syncEntityVocabulary;

  /// Sync queue entity type label for vocabulary_context.
  ///
  /// In en, this message translates to:
  /// **'Vocabulary context'**
  String get syncEntityVocabularyContext;

  /// Sync queue entity type label for craft_entry.
  ///
  /// In en, this message translates to:
  /// **'Craft entry'**
  String get syncEntityCraftEntry;

  /// Sync queue entity type label for youtube_transcript.
  ///
  /// In en, this message translates to:
  /// **'YouTube transcript'**
  String get syncEntityYoutubeTranscript;

  /// Sync queue entity type label for youtube_subscription.
  ///
  /// In en, this message translates to:
  /// **'Channel subscription'**
  String get syncEntityYoutubeSubscription;

  /// Sync queue action label for create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get syncActionCreate;

  /// Sync queue action label for update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get syncActionUpdate;

  /// Sync queue action label for delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get syncActionDelete;

  /// Footer shown on Sync Status queue card when the list is capped.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total}'**
  String syncQueueShowingCount(String shown, String total);

  /// Calm banner surfaced on Sync Status when sync is paused offline.
  ///
  /// In en, this message translates to:
  /// **'Offline — pending changes stay queued and will sync automatically when you\'re back online.'**
  String get syncOfflineNotice;

  /// Confirmation message before running a full vocabulary re-pull.
  ///
  /// In en, this message translates to:
  /// **'Re-download your full vocabulary list from the cloud? Local changes already in the queue are kept.'**
  String get syncRepullVocabularyConfirmMessage;

  /// Title of the sheet showing full error details for a sync queue item.
  ///
  /// In en, this message translates to:
  /// **'Sync error details'**
  String get syncQueueErrorDetailTitle;

  /// No description provided for @assessmentMarginOverline.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation'**
  String get assessmentMarginOverline;

  /// Assessment score level (91–100).
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get assessmentLevelExcellent;

  /// Assessment score level (81–90).
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get assessmentLevelGood;

  /// Assessment score level (61–80).
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get assessmentLevelFair;

  /// Assessment score level (below 61).
  ///
  /// In en, this message translates to:
  /// **'Needs work'**
  String get assessmentLevelPoor;

  /// Top-bar button that opens the player's More menu.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get playerMore;

  /// Section heading in the player's More menu and the phone Subtitles sheet.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get playerMoreTranscriptSection;

  /// More menu: import a subtitle file for this media.
  ///
  /// In en, this message translates to:
  /// **'Add a subtitle file…'**
  String get playerMoreAddSubtitleFile;

  /// More menu: extract subtitle tracks embedded in the video file.
  ///
  /// In en, this message translates to:
  /// **'Use embedded subtitles…'**
  String get playerMoreUseEmbeddedSubtitles;

  /// More menu: start AI transcription when no AI track exists.
  ///
  /// In en, this message translates to:
  /// **'Create an AI transcript…'**
  String get playerMoreCreateAiTranscript;

  /// More menu: run AI transcription again.
  ///
  /// In en, this message translates to:
  /// **'Transcribe again…'**
  String get playerMoreTranscribeAgain;

  /// More menu: generate word timings and pronunciation for a local file.
  ///
  /// In en, this message translates to:
  /// **'Add word timings & IPA'**
  String get playerMoreAddWordTimings;

  /// More menu: generate pronunciation for a streamed item (no word timings).
  ///
  /// In en, this message translates to:
  /// **'Add pronunciation (IPA)'**
  String get playerMoreAddIpa;

  /// More menu: fetch transcripts from the cloud again.
  ///
  /// In en, this message translates to:
  /// **'Refresh from cloud'**
  String get playerMoreRefreshFromCloud;

  /// More menu: open the transcript editor for the active transcript.
  ///
  /// In en, this message translates to:
  /// **'Edit transcript'**
  String get playerMoreEditTranscript;

  /// Title of the transcript editor page.
  ///
  /// In en, this message translates to:
  /// **'Edit transcript'**
  String get transcriptEditorTitle;

  /// Transcript editor: save the edited lines.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get transcriptEditorSave;

  /// Notice after the transcript editor saved.
  ///
  /// In en, this message translates to:
  /// **'Transcript updated'**
  String get transcriptEditorSaved;

  /// Notice when the transcript editor could not save.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the transcript. Please try again.'**
  String get transcriptEditorSaveFailed;

  /// Transcript editor: a timing field is not a valid seconds value.
  ///
  /// In en, this message translates to:
  /// **'Start and duration must be times in seconds, like 1.25.'**
  String get transcriptEditorInvalidTiming;

  /// Transcript editor: shown when the media has no transcript row.
  ///
  /// In en, this message translates to:
  /// **'This media has no transcript to edit.'**
  String get transcriptEditorEmpty;

  /// Transcript editor: shown when the transcript row exists but has no cue lines.
  ///
  /// In en, this message translates to:
  /// **'This transcript has no lines to edit.'**
  String get transcriptEditorNoCues;

  /// Transcript editor: title of the confirm dialog when leaving with unsaved edits.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved edits?'**
  String get transcriptEditorDiscardTitle;

  /// Transcript editor: body of the confirm dialog when leaving with unsaved edits.
  ///
  /// In en, this message translates to:
  /// **'Your edits to this transcript have not been saved.'**
  String get transcriptEditorDiscardMessage;

  /// Transcript editor: confirm button of the discard dialog.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get transcriptEditorDiscardConfirm;

  /// Transcript editor: per-line heading with the cue number.
  ///
  /// In en, this message translates to:
  /// **'Line {index}'**
  String transcriptEditorLineLabel(int index);

  /// Transcript editor: line start time field.
  ///
  /// In en, this message translates to:
  /// **'Start (seconds)'**
  String get transcriptEditorFieldStart;

  /// Transcript editor: line duration field.
  ///
  /// In en, this message translates to:
  /// **'Duration (seconds)'**
  String get transcriptEditorFieldDuration;

  /// More menu: save the active transcript as an SRT or VTT subtitle file.
  ///
  /// In en, this message translates to:
  /// **'Download transcript…'**
  String get playerMoreDownloadTranscript;

  /// Media section heading in the player's More menu.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get playerMoreMediaSection;

  /// More menu Media: open the Edit details dialog.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get playerMoreEditDetails;

  /// More menu: save the active Echo loop's audio/video range as a media file.
  ///
  /// In en, this message translates to:
  /// **'Export the loop as a clip…'**
  String get playerMoreExportLoopClip;

  /// Notice after the Echo loop clip was saved or shared.
  ///
  /// In en, this message translates to:
  /// **'Loop clip exported'**
  String get playerMoreExportLoopClipSuccess;

  /// Notice when the Echo loop clip export failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t export the loop clip'**
  String get playerMoreExportLoopClipFailed;

  /// Notice when clip export cannot run because no FFmpeg runtime was found.
  ///
  /// In en, this message translates to:
  /// **'FFmpeg isn\'t available on this device'**
  String get playerMoreExportLoopClipFfmpegMissing;

  /// More menu: open the keyboard shortcuts cheatsheet.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get playerMoreKeyboardShortcuts;

  /// Title of the Subtitles & display panel.
  ///
  /// In en, this message translates to:
  /// **'Subtitles & display'**
  String get subtitlesPanelTitle;

  /// Section heading for the track rows in the Subtitles & display panel.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get subtitlesSectionSubtitles;

  /// Section heading for the display options in the Subtitles & display panel.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get subtitlesSectionDisplay;

  /// Accessible label for the Book / Clean typeface choice.
  ///
  /// In en, this message translates to:
  /// **'Transcript type'**
  String get transcriptTypefaceLabel;

  /// Serif transcript typeface option.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get transcriptTypefaceBook;

  /// Sans-serif transcript typeface option.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get transcriptTypefaceClean;

  /// Display switch: underline the word being spoken.
  ///
  /// In en, this message translates to:
  /// **'Highlight the spoken word'**
  String get subtitlesHighlightSpokenWord;

  /// Hint under the highlight switch when available.
  ///
  /// In en, this message translates to:
  /// **'Underline each word as it is said.'**
  String get subtitlesHighlightSpokenWordHint;

  /// Display switch: show IPA under each word.
  ///
  /// In en, this message translates to:
  /// **'IPA under words'**
  String get subtitlesIpaUnderWords;

  /// Hint under the IPA switch when available.
  ///
  /// In en, this message translates to:
  /// **'Tap a word to hear it.'**
  String get subtitlesIpaUnderWordsHint;

  /// Hint under a disabled display switch on desktop.
  ///
  /// In en, this message translates to:
  /// **'Add word timings & IPA first (··· More).'**
  String get subtitlesNeedsWordTimingsMore;

  /// Hint under a disabled display switch in the phone sheet.
  ///
  /// In en, this message translates to:
  /// **'Add word timings & IPA first (below).'**
  String get subtitlesNeedsWordTimingsBelow;

  /// Footer of the desktop Subtitles & display panel.
  ///
  /// In en, this message translates to:
  /// **'Add or replace the transcript from ··· More.'**
  String get subtitlesManageFromMore;

  /// Progress card title while word timings generate.
  ///
  /// In en, this message translates to:
  /// **'Generating word timings and pronunciation'**
  String get transcriptEnrichRunningOwned;

  /// Progress card title while pronunciation generates for a streamed item.
  ///
  /// In en, this message translates to:
  /// **'Generating pronunciation'**
  String get transcriptEnrichRunningYoutube;

  /// Top-bar lens segment: listen with the transcript hidden (H).
  ///
  /// In en, this message translates to:
  /// **'Dictate'**
  String get playerDictateShort;

  /// Hint pill over the transcript in the Dictate lens (pointer devices).
  ///
  /// In en, this message translates to:
  /// **'Dictate · listen, then hover a line to peek'**
  String get playerDictateHintHover;

  /// Hint pill over the transcript in the Dictate lens (touch).
  ///
  /// In en, this message translates to:
  /// **'Press and hold to show'**
  String get playerDictateHintHold;

  /// Tooltip and accessibility label for dismissing the floating Dictate hint pill.
  ///
  /// In en, this message translates to:
  /// **'Dismiss hint'**
  String get playerDictateHintDismiss;

  /// Dock readout under the line position in Listen.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No lines practised yet} =1{1 line practised} other{{count} lines practised}}'**
  String playerDockPractisedLines(int count);

  /// Dock readout in Echo with a one-line loop.
  ///
  /// In en, this message translates to:
  /// **'Looping line {line}'**
  String playerDockLoopingLine(int line);

  /// Dock readout in Echo with a multi-line loop.
  ///
  /// In en, this message translates to:
  /// **'Looping lines {start}–{end}'**
  String playerDockLoopingLines(int start, int end);

  /// Dock hint under the Echo readout; seconds is the loop length.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s · + adds a line, − drops one'**
  String playerDockLoopHint(String seconds);

  /// Dock hint while a take records.
  ///
  /// In en, this message translates to:
  /// **'Recording · {elapsed}s of {total}s'**
  String playerDockRecordingProgress(String elapsed, String total);

  /// Dock readout in the Dictate lens.
  ///
  /// In en, this message translates to:
  /// **'Dictating line {line}'**
  String playerDockDictatingLine(int line);

  /// Dock hint in the Dictate lens (pointer devices).
  ///
  /// In en, this message translates to:
  /// **'Hover a line to peek'**
  String get playerDockDictateHover;

  /// Dock hint in the Dictate lens (touch).
  ///
  /// In en, this message translates to:
  /// **'Hold to show'**
  String get playerDockDictateHold;

  /// Repeat button tooltip when repeat is off.
  ///
  /// In en, this message translates to:
  /// **'Repeat: off'**
  String get playerRepeatOff;

  /// Repeat button tooltip when the whole item repeats.
  ///
  /// In en, this message translates to:
  /// **'Repeat this item'**
  String get playerRepeatItem;

  /// Repeat button tooltip when the echo segment repeats.
  ///
  /// In en, this message translates to:
  /// **'Repeat the echo loop'**
  String get playerRepeatLoop;

  /// Tooltip on the player margin's close button.
  ///
  /// In en, this message translates to:
  /// **'{close} · Esc'**
  String playerMarginCloseTooltip(String close);

  /// A take's name in the takes row and list.
  ///
  /// In en, this message translates to:
  /// **'Take {number}'**
  String takeNumbered(int number);

  /// Opens the list of takes for the loop.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 take} other{{count} takes}}'**
  String takesCount(int count);

  /// Under an unscored take (pointer devices).
  ///
  /// In en, this message translates to:
  /// **'Not scored yet · click to score'**
  String get takeNotScoredClick;

  /// Under an unscored take (touch).
  ///
  /// In en, this message translates to:
  /// **'Not scored yet · tap to score'**
  String get takeNotScoredTap;

  /// Heading of the takes list (pointer devices).
  ///
  /// In en, this message translates to:
  /// **'Your takes · click to play'**
  String get takesMarginTitleClick;

  /// Heading of the takes list (touch).
  ///
  /// In en, this message translates to:
  /// **'Your takes · tap to play'**
  String get takesMarginTitleTap;

  /// Takes list toggle for the pitch contour (P).
  ///
  /// In en, this message translates to:
  /// **'Pitch contour on the loop'**
  String get takesPitchOnLoop;

  /// Context block in the lookup sheet: the line the word came from (audio).
  ///
  /// In en, this message translates to:
  /// **'In this audio · {time}'**
  String lookupInThisAudio(String time);

  /// Context block in the lookup sheet: the line the word came from (video).
  ///
  /// In en, this message translates to:
  /// **'In this video · {time}'**
  String lookupInThisVideo(String time);

  /// Assessment margin heading for a numbered take.
  ///
  /// In en, this message translates to:
  /// **'Take {number} · Assessment'**
  String takeAssessmentTitle(int number);

  /// No description provided for @settingsSectionNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get settingsSectionNetwork;

  /// No description provided for @settingsNetworkProxyModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Proxy mode'**
  String get settingsNetworkProxyModeTitle;

  /// No description provided for @settingsNetworkProxyModeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsNetworkProxyModeSystem;

  /// No description provided for @settingsNetworkProxyModeManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get settingsNetworkProxyModeManual;

  /// No description provided for @settingsNetworkProxyModeDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get settingsNetworkProxyModeDirect;

  /// No description provided for @settingsNetworkProxyModeHint.
  ///
  /// In en, this message translates to:
  /// **'System follows your OS proxy (Clash, sing-box and similar). Manual uses the address below. Direct bypasses every proxy.'**
  String get settingsNetworkProxyModeHint;

  /// No description provided for @settingsNetworkProxyUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Proxy address'**
  String get settingsNetworkProxyUrlLabel;

  /// No description provided for @settingsNetworkProxyUrlHint.
  ///
  /// In en, this message translates to:
  /// **'127.0.0.1:7890 or http://host:port'**
  String get settingsNetworkProxyUrlHint;

  /// No description provided for @settingsNetworkProxyUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an HTTP proxy as host:port. SOCKS proxies are not supported.'**
  String get settingsNetworkProxyUrlInvalid;

  /// No description provided for @settingsNetworkProxySave.
  ///
  /// In en, this message translates to:
  /// **'Save proxy'**
  String get settingsNetworkProxySave;

  /// No description provided for @settingsNetworkProxySaved.
  ///
  /// In en, this message translates to:
  /// **'Proxy settings saved.'**
  String get settingsNetworkProxySaved;

  /// No description provided for @settingsNetworkEffectiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Effective proxy'**
  String get settingsNetworkEffectiveTitle;

  /// No description provided for @settingsNetworkEffectiveDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct (no proxy)'**
  String get settingsNetworkEffectiveDirect;

  /// No description provided for @settingsNetworkEffectiveProxy.
  ///
  /// In en, this message translates to:
  /// **'{endpoint} ({source})'**
  String settingsNetworkEffectiveProxy(String endpoint, String source);

  /// No description provided for @settingsNetworkTestButton.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get settingsNetworkTestButton;

  /// No description provided for @settingsNetworkTestRunning.
  ///
  /// In en, this message translates to:
  /// **'Testing...'**
  String get settingsNetworkTestRunning;

  /// No description provided for @settingsNetworkTestApi.
  ///
  /// In en, this message translates to:
  /// **'Enjoy API'**
  String get settingsNetworkTestApi;

  /// No description provided for @settingsNetworkTestYoutube.
  ///
  /// In en, this message translates to:
  /// **'YouTube'**
  String get settingsNetworkTestYoutube;

  /// No description provided for @settingsNetworkTestOk.
  ///
  /// In en, this message translates to:
  /// **'{label}: reachable in {ms} ms via {route}'**
  String settingsNetworkTestOk(String label, int ms, String route);

  /// No description provided for @settingsNetworkTestFail.
  ///
  /// In en, this message translates to:
  /// **'{label}: failed via {route} ({error})'**
  String settingsNetworkTestFail(String label, String route, String error);

  /// No description provided for @playerDictationVoiceMode.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get playerDictationVoiceMode;

  /// No description provided for @playerDictationTextMode.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get playerDictationTextMode;

  /// Voice-mode hint in the Dictation panel (touch platforms have no keyboard shortcuts).
  ///
  /// In en, this message translates to:
  /// **'Listen and retell by voice. Tap Record when ready.'**
  String get playerDictationVoiceHint;

  /// Voice-mode hint in the Dictation panel on desktop, where the R hotkey works.
  ///
  /// In en, this message translates to:
  /// **'Listen and retell by voice. Tap Record or press R when ready.'**
  String get playerDictationVoiceHintHotkey;

  /// No description provided for @playerDictationTextPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Type what you hear...'**
  String get playerDictationTextPlaceholder;

  /// No description provided for @playerDictationWordCountProgress.
  ///
  /// In en, this message translates to:
  /// **'{typed} of about {total} words'**
  String playerDictationWordCountProgress(int typed, int total);

  /// No description provided for @playerDictationCheckAnswer.
  ///
  /// In en, this message translates to:
  /// **'Check answer'**
  String get playerDictationCheckAnswer;

  /// No description provided for @playerDictationCheckingVoice.
  ///
  /// In en, this message translates to:
  /// **'Transcribing speech...'**
  String get playerDictationCheckingVoice;

  /// No description provided for @playerDictationTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get playerDictationTryAgain;

  /// No description provided for @playerDictationNextLine.
  ///
  /// In en, this message translates to:
  /// **'Next line'**
  String get playerDictationNextLine;

  /// No description provided for @playerDictationRetryTranscription.
  ///
  /// In en, this message translates to:
  /// **'Retry transcription'**
  String get playerDictationRetryTranscription;

  /// No description provided for @playerDictationLegendCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get playerDictationLegendCorrect;

  /// No description provided for @playerDictationLegendMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get playerDictationLegendMissed;

  /// No description provided for @playerDictationLegendExtra.
  ///
  /// In en, this message translates to:
  /// **'Extra'**
  String get playerDictationLegendExtra;

  /// No description provided for @playerDictationStatsCorrect.
  ///
  /// In en, this message translates to:
  /// **'{count} correct'**
  String playerDictationStatsCorrect(int count);

  /// No description provided for @playerDictationStatsMissed.
  ///
  /// In en, this message translates to:
  /// **'{count} missed'**
  String playerDictationStatsMissed(int count);

  /// No description provided for @playerDictationStatsExtra.
  ///
  /// In en, this message translates to:
  /// **'{count} extra'**
  String playerDictationStatsExtra(int count);

  /// No description provided for @playerDictationPreviousAttempts.
  ///
  /// In en, this message translates to:
  /// **'Previous dictations ({count})'**
  String playerDictationPreviousAttempts(int count);

  /// No description provided for @playerDictationAttemptAccuracy.
  ///
  /// In en, this message translates to:
  /// **'{accuracy}% accuracy'**
  String playerDictationAttemptAccuracy(int accuracy);

  /// No description provided for @playerDictationRecordAgain.
  ///
  /// In en, this message translates to:
  /// **'Record again'**
  String get playerDictationRecordAgain;

  /// No description provided for @playerDictationHeaderListen.
  ///
  /// In en, this message translates to:
  /// **'DICTATION — LISTEN & RETELL'**
  String get playerDictationHeaderListen;

  /// No description provided for @playerDictationHeaderChecked.
  ///
  /// In en, this message translates to:
  /// **'DICTATION — CHECKED'**
  String get playerDictationHeaderChecked;

  /// No description provided for @playerDictationNoSpeechDetected.
  ///
  /// In en, this message translates to:
  /// **'No speech detected'**
  String get playerDictationNoSpeechDetected;

  /// No description provided for @settingsAiProvidersCraftCloudNotice.
  ///
  /// In en, this message translates to:
  /// **'Craft runs natively on Enjoy Cloud (no custom API keys required).'**
  String get settingsAiProvidersCraftCloudNotice;

  /// No description provided for @craftEchoToday.
  ///
  /// In en, this message translates to:
  /// **'Echo today ({count})'**
  String craftEchoToday(int count);

  /// No description provided for @craftDailyEchoProgress.
  ///
  /// In en, this message translates to:
  /// **'Daily Echo {current} / {total}'**
  String craftDailyEchoProgress(int current, int total);

  /// No description provided for @craftDailyEchoNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get craftDailyEchoNext;

  /// No description provided for @craftVariantNatural.
  ///
  /// In en, this message translates to:
  /// **'Natural'**
  String get craftVariantNatural;

  /// No description provided for @craftVariantConcise.
  ///
  /// In en, this message translates to:
  /// **'Concise'**
  String get craftVariantConcise;

  /// No description provided for @craftVariantFormal.
  ///
  /// In en, this message translates to:
  /// **'Formal'**
  String get craftVariantFormal;

  /// No description provided for @craftUpgradeDiffLabel.
  ///
  /// In en, this message translates to:
  /// **'Upgraded from your phrasing'**
  String get craftUpgradeDiffLabel;

  /// No description provided for @craftChunkSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{phrase}\" to Vocabulary'**
  String craftChunkSaved(String phrase);

  /// No description provided for @craftChunkSaveHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to save to Vocabulary'**
  String get craftChunkSaveHint;

  /// No description provided for @craftInputPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Type or hold mic to speak...'**
  String get craftInputPlaceholder;

  /// No description provided for @craftLongTextHint.
  ///
  /// In en, this message translates to:
  /// **'Long text opens Draft Review so you can save to Library or extract key cards.'**
  String get craftLongTextHint;

  /// No description provided for @craftEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn everyday thoughts into native speech'**
  String get craftEmptyTitle;

  /// No description provided for @craftEmptyChip1.
  ///
  /// In en, this message translates to:
  /// **'This schedule feels too tight, let\'s push it back two days.'**
  String get craftEmptyChip1;

  /// No description provided for @craftEmptyChip2.
  ///
  /// In en, this message translates to:
  /// **'Thanks for looking into this so quickly — I really appreciate it.'**
  String get craftEmptyChip2;

  /// No description provided for @craftEmptyChip3.
  ///
  /// In en, this message translates to:
  /// **'Could we grab a coffee and sync up for five minutes?'**
  String get craftEmptyChip3;

  /// No description provided for @craftStreamingTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing speech...'**
  String get craftStreamingTranscribing;

  /// No description provided for @craftStreamingRewriting.
  ///
  /// In en, this message translates to:
  /// **'Crafting native expressions...'**
  String get craftStreamingRewriting;

  /// No description provided for @craftStreamingSynthesizing.
  ///
  /// In en, this message translates to:
  /// **'Synthesizing audio...'**
  String get craftStreamingSynthesizing;

  /// No description provided for @craftEntryDeletedUndo.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get craftEntryDeletedUndo;

  /// No description provided for @craftUndoAction.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get craftUndoAction;

  /// No description provided for @craftEditSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit & re-craft'**
  String get craftEditSourceTitle;

  /// No description provided for @craftVoicePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Select voice'**
  String get craftVoicePickerTitle;

  /// No description provided for @craftVoiceProLocked.
  ///
  /// In en, this message translates to:
  /// **'Available with Enjoy Pro'**
  String get craftVoiceProLocked;

  /// No description provided for @craftMiniEchoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Mini-Echo practice'**
  String get craftMiniEchoTooltip;

  /// No description provided for @craftTodayLabel.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get craftTodayLabel;

  /// No description provided for @craftYesterdayLabel.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get craftYesterdayLabel;

  /// No description provided for @craftSendAction.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get craftSendAction;

  /// No description provided for @craftDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get craftDeleteAction;

  /// No description provided for @craftIpaToggleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show IPA phonetics'**
  String get craftIpaToggleTooltip;

  /// No description provided for @craftLanguageAndVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Language & voice'**
  String get craftLanguageAndVoiceTitle;

  /// No description provided for @craftHoldToTalk.
  ///
  /// In en, this message translates to:
  /// **'Hold to talk'**
  String get craftHoldToTalk;

  /// No description provided for @craftReleaseToSend.
  ///
  /// In en, this message translates to:
  /// **'Release to send'**
  String get craftReleaseToSend;

  /// No description provided for @craftSlideUpToCancel.
  ///
  /// In en, this message translates to:
  /// **'Slide up to cancel'**
  String get craftSlideUpToCancel;

  /// No description provided for @craftReleaseToCancel.
  ///
  /// In en, this message translates to:
  /// **'Release to cancel'**
  String get craftReleaseToCancel;

  /// No description provided for @craftVoiceHoldHint.
  ///
  /// In en, this message translates to:
  /// **'Hold to speak, release to send'**
  String get craftVoiceHoldHint;

  /// No description provided for @craftClickToSpeak.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get craftClickToSpeak;

  /// No description provided for @craftOpenTextComposer.
  ///
  /// In en, this message translates to:
  /// **'Type or paste text'**
  String get craftOpenTextComposer;

  /// No description provided for @craftComposerTitle.
  ///
  /// In en, this message translates to:
  /// **'Write a thought'**
  String get craftComposerTitle;

  /// No description provided for @craftComposerShortHint.
  ///
  /// In en, this message translates to:
  /// **'Short phrase · saves to Craft (Natural, Concise & Formal). Longer text goes to Library.'**
  String get craftComposerShortHint;

  /// No description provided for @craftComposerExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get craftComposerExpand;

  /// No description provided for @craftNotesToggleLabel.
  ///
  /// In en, this message translates to:
  /// **'Key notes · {count}'**
  String craftNotesToggleLabel(int count);

  /// No description provided for @craftSaveChunkAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get craftSaveChunkAction;

  /// No description provided for @craftChunkSavedAction.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get craftChunkSavedAction;

  /// No description provided for @craftSaveAllChunksAction.
  ///
  /// In en, this message translates to:
  /// **'Save all phrases'**
  String get craftSaveAllChunksAction;

  /// No description provided for @craftCopyExpressionAction.
  ///
  /// In en, this message translates to:
  /// **'Copy expression'**
  String get craftCopyExpressionAction;

  /// No description provided for @craftMoreActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get craftMoreActionsTooltip;

  /// No description provided for @craftFullReportAction.
  ///
  /// In en, this message translates to:
  /// **'Full report'**
  String get craftFullReportAction;

  /// No description provided for @craftTapRecordHint.
  ///
  /// In en, this message translates to:
  /// **'Shadow'**
  String get craftTapRecordHint;

  /// No description provided for @craftRecordingLabel.
  ///
  /// In en, this message translates to:
  /// **'Recording…'**
  String get craftRecordingLabel;

  /// No description provided for @craftDayCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{day} · {count}'**
  String craftDayCountLabel(String day, int count);

  /// No description provided for @craftShortAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Acc'**
  String get craftShortAccuracy;

  /// No description provided for @craftShortCompleteness.
  ///
  /// In en, this message translates to:
  /// **'Comp'**
  String get craftShortCompleteness;

  /// No description provided for @craftShortFluency.
  ///
  /// In en, this message translates to:
  /// **'Flu'**
  String get craftShortFluency;

  /// No description provided for @craftShortProsody.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get craftShortProsody;

  /// No description provided for @craftSaveToLibraryAction.
  ///
  /// In en, this message translates to:
  /// **'Save to Library'**
  String get craftSaveToLibraryAction;

  /// No description provided for @craftSaveToLibrarySuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved to Library.'**
  String get craftSaveToLibrarySuccess;

  /// No description provided for @craftSaveToLibraryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save audio to Library.'**
  String get craftSaveToLibraryFailed;

  /// No description provided for @craftDownloadAudioAction.
  ///
  /// In en, this message translates to:
  /// **'Download audio'**
  String get craftDownloadAudioAction;

  /// No description provided for @craftDownloadAudioSuccess.
  ///
  /// In en, this message translates to:
  /// **'Audio downloaded.'**
  String get craftDownloadAudioSuccess;

  /// No description provided for @craftDownloadAudioFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download audio.'**
  String get craftDownloadAudioFailed;

  /// No description provided for @settingsLanguageSyncDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Update related language?'**
  String get settingsLanguageSyncDialogTitle;

  /// No description provided for @settingsLanguageSyncDisplayToNativeMessage.
  ///
  /// In en, this message translates to:
  /// **'Display language must match your native or learning language. Switching display language to {displayLanguage} will also change your native language to {nativeLanguage}.'**
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  );

  /// No description provided for @settingsLanguageSyncNativeToDisplayMessage.
  ///
  /// In en, this message translates to:
  /// **'Display language must match your native or learning language. Changing your native language to {nativeLanguage} will also switch the display language to {displayLanguage}.'**
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  );

  /// No description provided for @settingsLanguageSyncLearningToDisplayMessage.
  ///
  /// In en, this message translates to:
  /// **'Display language must match your native or learning language. Changing your learning language to {learningLanguage} will also switch the display language to {displayLanguage}.'**
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  );

  /// No description provided for @settingsLanguageSyncConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get settingsLanguageSyncConfirmAction;

  /// No description provided for @subscriptionTierDailyCredits.
  ///
  /// In en, this message translates to:
  /// **'{count} credits/day'**
  String subscriptionTierDailyCredits(String count);

  /// No description provided for @subscriptionTierDailyCreditsWithMultiplier.
  ///
  /// In en, this message translates to:
  /// **'{count} credits/day ({multiplier}× Free)'**
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  );

  /// No description provided for @subscriptionManageBilling.
  ///
  /// In en, this message translates to:
  /// **'Manage billing'**
  String get subscriptionManageBilling;

  /// No description provided for @subscriptionManageInStore.
  ///
  /// In en, this message translates to:
  /// **'Manage in {store}'**
  String subscriptionManageInStore(String store);

  /// No description provided for @subscriptionStoreApple.
  ///
  /// In en, this message translates to:
  /// **'App Store'**
  String get subscriptionStoreApple;

  /// No description provided for @subscriptionStoreGooglePlay.
  ///
  /// In en, this message translates to:
  /// **'Google Play'**
  String get subscriptionStoreGooglePlay;

  /// No description provided for @subscriptionStoreManagedMessage.
  ///
  /// In en, this message translates to:
  /// **'Billed through {store}. Manage, change plans, or cancel your subscription in {store}.'**
  String subscriptionStoreManagedMessage(String store);

  /// No description provided for @subscriptionPurchaseCustomMonthsRangeHelper.
  ///
  /// In en, this message translates to:
  /// **'Enter between {min} and {max} months'**
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max);

  /// No description provided for @creditsPackageBonusBadge.
  ///
  /// In en, this message translates to:
  /// **'+{percent}% bonus'**
  String creditsPackageBonusBadge(String percent);

  /// No description provided for @subscriptionRestorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get subscriptionRestorePurchases;

  /// No description provided for @subscriptionRestorePurchasesSuccess.
  ///
  /// In en, this message translates to:
  /// **'Purchases restored.'**
  String get subscriptionRestorePurchasesSuccess;

  /// No description provided for @subscriptionRestorePurchasesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No previous purchases found to restore.'**
  String get subscriptionRestorePurchasesEmpty;

  /// No description provided for @subscriptionManageSubscription.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get subscriptionManageSubscription;

  /// No description provided for @subscriptionPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get subscriptionPrivacyPolicy;

  /// No description provided for @subscriptionTermsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get subscriptionTermsOfUse;

  /// No description provided for @subscriptionStoreAutoRenewDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in your store account settings.'**
  String get subscriptionStoreAutoRenewDisclosure;

  /// No description provided for @subscriptionStoreConflictStripeActive.
  ///
  /// In en, this message translates to:
  /// **'You have an active externally billed subscription. Manage or cancel it before subscribing through the store.'**
  String get subscriptionStoreConflictStripeActive;

  /// No description provided for @subscriptionStorePurchaseSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscription updated.'**
  String get subscriptionStorePurchaseSuccess;

  /// No description provided for @creditsPackageStoreGranted.
  ///
  /// In en, this message translates to:
  /// **'{credits} permanent credits added.'**
  String creditsPackageStoreGranted(String credits);

  /// No description provided for @creditsPackageTierStarter.
  ///
  /// In en, this message translates to:
  /// **'Starter'**
  String get creditsPackageTierStarter;

  /// No description provided for @creditsPackageTierStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get creditsPackageTierStandard;

  /// No description provided for @creditsPackageTierPro.
  ///
  /// In en, this message translates to:
  /// **'Pro Pack'**
  String get creditsPackageTierPro;

  /// No description provided for @authDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get authDeleteAccount;

  /// No description provided for @authDeleteAccountHint.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete your account and cloud data'**
  String get authDeleteAccountHint;

  /// No description provided for @authDeleteAccountConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get authDeleteAccountConfirmTitle;

  /// No description provided for @authDeleteAccountConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Your account and cloud data will be permanently deleted. This cannot be undone.'**
  String get authDeleteAccountConfirmMessage;

  /// No description provided for @authDeleteAccountAppleSubscriptionNote.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account does not cancel an App Store subscription. Cancel it in your Apple Account settings to avoid future charges.'**
  String get authDeleteAccountAppleSubscriptionNote;

  /// No description provided for @authDeleteAccountGooglePlaySubscriptionNote.
  ///
  /// In en, this message translates to:
  /// **'Deleting your account does not cancel a Google Play subscription. Cancel it in Google Play subscription settings to avoid future charges.'**
  String get authDeleteAccountGooglePlaySubscriptionNote;

  /// No description provided for @authDeleteAccountManageAppleSubscription.
  ///
  /// In en, this message translates to:
  /// **'Manage App Store subscriptions'**
  String get authDeleteAccountManageAppleSubscription;

  /// No description provided for @authDeleteAccountManageGooglePlaySubscription.
  ///
  /// In en, this message translates to:
  /// **'Manage Google Play subscriptions'**
  String get authDeleteAccountManageGooglePlaySubscription;

  /// No description provided for @authDeleteAccountConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get authDeleteAccountConfirmAction;

  /// No description provided for @authDeleteAccountSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get authDeleteAccountSuccess;

  /// No description provided for @authDeleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete your account. Please try again.'**
  String get authDeleteAccountFailed;

  /// No description provided for @authDeleteAccountRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get authDeleteAccountRateLimited;

  /// No description provided for @authDeleteAccountSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Please sign in again.'**
  String get authDeleteAccountSessionExpired;

  /// No description provided for @authDeleteAccountSubscriptionLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open subscription settings.'**
  String get authDeleteAccountSubscriptionLinkFailed;

  /// No description provided for @subtitlesImportPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Preview bilingual subtitles'**
  String get subtitlesImportPreviewTitle;

  /// No description provided for @subtitlesImportPreviewMeta.
  ///
  /// In en, this message translates to:
  /// **'{encoding} · {count, plural, one{1 cue} other{{count} cues}}'**
  String subtitlesImportPreviewMeta(String encoding, int count);

  /// No description provided for @subtitlesImportSplitModeSplit.
  ///
  /// In en, this message translates to:
  /// **'Split into practice + translation'**
  String get subtitlesImportSplitModeSplit;

  /// No description provided for @subtitlesImportSplitModeSingle.
  ///
  /// In en, this message translates to:
  /// **'Keep as single track'**
  String get subtitlesImportSplitModeSingle;

  /// No description provided for @subtitlesImportPrimaryLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Practice track language'**
  String get subtitlesImportPrimaryLanguageLabel;

  /// No description provided for @subtitlesImportSecondaryLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Translation track language'**
  String get subtitlesImportSecondaryLanguageLabel;

  /// No description provided for @subtitlesImportSwapTracks.
  ///
  /// In en, this message translates to:
  /// **'Swap tracks'**
  String get subtitlesImportSwapTracks;

  /// No description provided for @subtitlesImportPreviewPrimaryLabel.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get subtitlesImportPreviewPrimaryLabel;

  /// No description provided for @subtitlesImportPreviewTranslationLabel.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get subtitlesImportPreviewTranslationLabel;

  /// No description provided for @subtitlesImportSameLanguageError.
  ///
  /// In en, this message translates to:
  /// **'Choose different languages for practice and translation tracks.'**
  String get subtitlesImportSameLanguageError;

  /// No description provided for @subtitlesImportPreviewHint.
  ///
  /// In en, this message translates to:
  /// **'Translation lines are kept on a separate overlay track so shadow reading and dictation only check the practice track.'**
  String get subtitlesImportPreviewHint;

  /// No description provided for @asrPreflightTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate AI transcript?'**
  String get asrPreflightTitle;

  /// No description provided for @asrPreflightLocalSubtitlesFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Found 1 local subtitle track — imported instead of running AI transcription.} other{Found {count} local subtitle tracks — imported instead of running AI transcription.}}'**
  String asrPreflightLocalSubtitlesFound(int count);

  /// No description provided for @asrEtaSeconds.
  ///
  /// In en, this message translates to:
  /// **'~{seconds}s'**
  String asrEtaSeconds(int seconds);

  /// No description provided for @asrEtaMinutes.
  ///
  /// In en, this message translates to:
  /// **'~{minutes} min'**
  String asrEtaMinutes(int minutes);

  /// No description provided for @importFailureTitle.
  ///
  /// In en, this message translates to:
  /// **'Import couldn\'t finish'**
  String get importFailureTitle;

  /// No description provided for @importFailureChooseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose subtitle file'**
  String get importFailureChooseSubtitle;

  /// No description provided for @importFailureTrySample.
  ///
  /// In en, this message translates to:
  /// **'Try sample clip'**
  String get importFailureTrySample;

  /// No description provided for @importBatchProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing {current} of {total}…'**
  String importBatchProgress(int current, int total);

  /// No description provided for @importBatchSuccess.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Imported 1 item} other{Imported {count} items}}'**
  String importBatchSuccess(int count);

  /// No description provided for @importBatchPartialFailure.
  ///
  /// In en, this message translates to:
  /// **'Imported {succeeded} of {total}. {failed} failed.'**
  String importBatchPartialFailure(int succeeded, int total, int failed);

  /// No description provided for @homeSampleLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the starter sample.'**
  String get homeSampleLaunchFailed;

  /// No description provided for @homeEntrySampleTitle.
  ///
  /// In en, this message translates to:
  /// **'Shadow the starter sample'**
  String get homeEntrySampleTitle;

  /// No description provided for @homeEntrySampleHint.
  ///
  /// In en, this message translates to:
  /// **'Say your first line in under 60 seconds with 3 curated everyday phrases.'**
  String get homeEntrySampleHint;

  /// No description provided for @homeEntryCraftTitle.
  ///
  /// In en, this message translates to:
  /// **'Say something in Craft'**
  String get homeEntryCraftTitle;

  /// No description provided for @homeEntryCraftHint.
  ///
  /// In en, this message translates to:
  /// **'Turn any thought into natural English and practice immediately — no media needed.'**
  String get homeEntryCraftHint;

  /// No description provided for @homeEntryOwnMediaTitle.
  ///
  /// In en, this message translates to:
  /// **'Import your video or audio'**
  String get homeEntryOwnMediaTitle;

  /// No description provided for @homeEntryOwnMediaHint.
  ///
  /// In en, this message translates to:
  /// **'Pick a local file or YouTube link with subtitles to shadow.'**
  String get homeEntryOwnMediaHint;

  /// No description provided for @craftFromPlayerLabel.
  ///
  /// In en, this message translates to:
  /// **'From player'**
  String get craftFromPlayerLabel;

  /// No description provided for @craftFromPlayerLine.
  ///
  /// In en, this message translates to:
  /// **'From player · Line {lineNumber}'**
  String craftFromPlayerLine(int lineNumber);

  /// No description provided for @craftBackToPlayer.
  ///
  /// In en, this message translates to:
  /// **'Back to player'**
  String get craftBackToPlayer;

  /// No description provided for @craftUseBorrowedLine.
  ///
  /// In en, this message translates to:
  /// **'Use this line'**
  String get craftUseBorrowedLine;

  /// No description provided for @playerMoreCraftCurrentLine.
  ///
  /// In en, this message translates to:
  /// **'Practice this line in Craft'**
  String get playerMoreCraftCurrentLine;

  /// No description provided for @todayFiveOverline.
  ///
  /// In en, this message translates to:
  /// **'Today\'s 5 minutes'**
  String get todayFiveOverline;

  /// No description provided for @todayFiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Short daily speaking set'**
  String get todayFiveTitle;

  /// No description provided for @todayFiveStartAction.
  ///
  /// In en, this message translates to:
  /// **'Start 5-minute practice'**
  String get todayFiveStartAction;

  /// No description provided for @todayFiveLineCount.
  ///
  /// In en, this message translates to:
  /// **'{count} lines'**
  String todayFiveLineCount(int count);

  /// No description provided for @todayFiveMixYesterday.
  ///
  /// In en, this message translates to:
  /// **'{count} yesterday'**
  String todayFiveMixYesterday(int count);

  /// No description provided for @todayFiveMixStruggle.
  ///
  /// In en, this message translates to:
  /// **'{count} to retry'**
  String todayFiveMixStruggle(int count);

  /// No description provided for @todayFiveMixFresh.
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String todayFiveMixFresh(int count);

  /// No description provided for @todayFiveMixSample.
  ///
  /// In en, this message translates to:
  /// **'{count} sample'**
  String todayFiveMixSample(int count);

  /// No description provided for @todayFiveSampleFallbackHint.
  ///
  /// In en, this message translates to:
  /// **'Start with 3 curated everyday lines while your history grows.'**
  String get todayFiveSampleFallbackHint;

  /// No description provided for @todayFiveStepProgress.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String todayFiveStepProgress(int current, int total);

  /// No description provided for @todayFiveSlotYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get todayFiveSlotYesterday;

  /// No description provided for @todayFiveSlotStruggle.
  ///
  /// In en, this message translates to:
  /// **'Needs work'**
  String get todayFiveSlotStruggle;

  /// No description provided for @todayFiveSlotFresh.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get todayFiveSlotFresh;

  /// No description provided for @todayFiveSlotSample.
  ///
  /// In en, this message translates to:
  /// **'Starter sample'**
  String get todayFiveSlotSample;

  /// No description provided for @todayFiveListenOnlyToggle.
  ///
  /// In en, this message translates to:
  /// **'Listen-only mode'**
  String get todayFiveListenOnlyToggle;

  /// No description provided for @todayFiveListenOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Can\'t speak out loud right now? Listen through and mark each line complete.'**
  String get todayFiveListenOnlyHint;

  /// No description provided for @todayFiveSpeakingHint.
  ///
  /// In en, this message translates to:
  /// **'Say the line aloud once or twice, then continue.'**
  String get todayFiveSpeakingHint;

  /// No description provided for @todayFivePreviousScore.
  ///
  /// In en, this message translates to:
  /// **'Previous score: {score}'**
  String todayFivePreviousScore(int score);

  /// No description provided for @todayFiveOpenSample.
  ///
  /// In en, this message translates to:
  /// **'Open sample clip'**
  String get todayFiveOpenSample;

  /// No description provided for @todayFiveOpenInCraft.
  ///
  /// In en, this message translates to:
  /// **'Open in Craft'**
  String get todayFiveOpenInCraft;

  /// No description provided for @todayFiveOpenInPlayer.
  ///
  /// In en, this message translates to:
  /// **'Open in player'**
  String get todayFiveOpenInPlayer;

  /// No description provided for @todayFiveSkipAction.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get todayFiveSkipAction;

  /// No description provided for @todayFiveMarkDoneAction.
  ///
  /// In en, this message translates to:
  /// **'Done · Next'**
  String get todayFiveMarkDoneAction;

  /// No description provided for @todayFiveMarkListenedAction.
  ///
  /// In en, this message translates to:
  /// **'Listened · Next'**
  String get todayFiveMarkListenedAction;

  /// No description provided for @todayFiveSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s set complete'**
  String get todayFiveSummaryTitle;

  /// No description provided for @todayFiveSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Finished in {elapsed}. Keep the streak going tomorrow.'**
  String todayFiveSummarySubtitle(String elapsed);

  /// No description provided for @todayFiveSummaryPracticed.
  ///
  /// In en, this message translates to:
  /// **'Spoken'**
  String get todayFiveSummaryPracticed;

  /// No description provided for @todayFiveSummaryListened.
  ///
  /// In en, this message translates to:
  /// **'Listened'**
  String get todayFiveSummaryListened;

  /// No description provided for @todayFiveSummarySkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get todayFiveSummarySkipped;

  /// No description provided for @todayFiveSummaryDoneAction.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get todayFiveSummaryDoneAction;

  /// No description provided for @highlightsToggleLabel.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get highlightsToggleLabel;

  /// No description provided for @highlightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get highlightsTitle;

  /// No description provided for @highlightsBatchCounter.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total}'**
  String highlightsBatchCounter(int current, int total);

  /// No description provided for @highlightsNextBatch.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get highlightsNextBatch;

  /// No description provided for @highlightsBackToTranscript.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get highlightsBackToTranscript;

  /// No description provided for @highlightsLoading.
  ///
  /// In en, this message translates to:
  /// **'Finding highlights…'**
  String get highlightsLoading;

  /// No description provided for @highlightsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No highlights yet for this transcript.'**
  String get highlightsEmpty;

  /// No description provided for @highlightsErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load highlights'**
  String get highlightsErrorTitle;

  /// No description provided for @highlightsErrorHint.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment.'**
  String get highlightsErrorHint;

  /// No description provided for @highlightsSignInHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see highlights from this transcript.'**
  String get highlightsSignInHint;

  /// No description provided for @highlightsSelectTooltip.
  ///
  /// In en, this message translates to:
  /// **'Select for clip'**
  String get highlightsSelectTooltip;

  /// No description provided for @clipSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String clipSelectedCount(int count);

  /// No description provided for @clipClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clipClearSelection;

  /// No description provided for @clipSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save clip'**
  String get clipSaveAction;

  /// No description provided for @clipSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get clipSaving;

  /// No description provided for @clipSavedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved clip to your library.'**
  String get clipSavedSuccess;

  /// No description provided for @clipSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save clip. Try again.'**
  String get clipSaveFailed;

  /// No description provided for @clipSaveFfmpegMissing.
  ///
  /// In en, this message translates to:
  /// **'Audio tool unavailable on this device.'**
  String get clipSaveFfmpegMissing;

  /// No description provided for @clipSaveSourceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Clips can be saved from local or cloud-library media.'**
  String get clipSaveSourceUnavailable;

  /// No description provided for @clipSaveSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to save clips to your library.'**
  String get clipSaveSignInRequired;

  /// No description provided for @remixAction.
  ///
  /// In en, this message translates to:
  /// **'Say it my way'**
  String get remixAction;

  /// No description provided for @remixSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Say it my way'**
  String get remixSheetTitle;

  /// No description provided for @remixInputHint.
  ///
  /// In en, this message translates to:
  /// **'Say or rephrase this idea in your own words…'**
  String get remixInputHint;

  /// No description provided for @remixSubmitAction.
  ///
  /// In en, this message translates to:
  /// **'Remix'**
  String get remixSubmitAction;

  /// No description provided for @remixStreaming.
  ///
  /// In en, this message translates to:
  /// **'Refining…'**
  String get remixStreaming;

  /// No description provided for @remixVariantNatural.
  ///
  /// In en, this message translates to:
  /// **'Natural'**
  String get remixVariantNatural;

  /// No description provided for @remixVariantConcise.
  ///
  /// In en, this message translates to:
  /// **'Concise'**
  String get remixVariantConcise;

  /// No description provided for @remixVariantFormal.
  ///
  /// In en, this message translates to:
  /// **'Formal'**
  String get remixVariantFormal;

  /// No description provided for @remixPlayAudio.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get remixPlayAudio;

  /// No description provided for @remixStopAudio.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get remixStopAudio;

  /// No description provided for @remixSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use Say it my way.'**
  String get remixSignInRequired;

  /// No description provided for @remixFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t generate a remix. Try again.'**
  String get remixFailed;

  /// No description provided for @remixAudioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio isn\'t ready yet.'**
  String get remixAudioUnavailable;

  /// No description provided for @todayFiveBlindRecallPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Say the expression from memory, then reveal to check.'**
  String get todayFiveBlindRecallPromptHint;

  /// No description provided for @todayFiveBlindRecallHiddenLabel.
  ///
  /// In en, this message translates to:
  /// **'Target expression hidden'**
  String get todayFiveBlindRecallHiddenLabel;

  /// No description provided for @todayFiveBlindRecallHintAction.
  ///
  /// In en, this message translates to:
  /// **'Hint'**
  String get todayFiveBlindRecallHintAction;

  /// No description provided for @todayFiveBlindRecallChunkHint.
  ///
  /// In en, this message translates to:
  /// **'Chunk: {chunk}'**
  String todayFiveBlindRecallChunkHint(String chunk);

  /// No description provided for @todayFiveBlindRecallPeekAction.
  ///
  /// In en, this message translates to:
  /// **'Peek'**
  String get todayFiveBlindRecallPeekAction;

  /// No description provided for @todayFiveBlindRecallRecordAction.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get todayFiveBlindRecallRecordAction;

  /// No description provided for @todayFiveBlindRecallStopRevealAction.
  ///
  /// In en, this message translates to:
  /// **'Stop & reveal'**
  String get todayFiveBlindRecallStopRevealAction;

  /// No description provided for @todayFiveBlindRecallPlayTakeAction.
  ///
  /// In en, this message translates to:
  /// **'Play take'**
  String get todayFiveBlindRecallPlayTakeAction;

  /// No description provided for @todayFiveBlindRecallStopTakeAction.
  ///
  /// In en, this message translates to:
  /// **'Stop take'**
  String get todayFiveBlindRecallStopTakeAction;

  /// No description provided for @todayFiveBlindRecallRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get todayFiveBlindRecallRetryAction;

  /// No description provided for @todayFiveBlindRecallRememberedAction.
  ///
  /// In en, this message translates to:
  /// **'Remembered'**
  String get todayFiveBlindRecallRememberedAction;

  /// No description provided for @todayFiveBlindRecallMicUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Microphone unavailable. Peek or switch to listen-only mode.'**
  String get todayFiveBlindRecallMicUnavailable;

  /// No description provided for @speechDnaTitle.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation checkup'**
  String get speechDnaTitle;

  /// No description provided for @speechDnaOverline.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation'**
  String get speechDnaOverline;

  /// No description provided for @speechDnaEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation checkup'**
  String get speechDnaEntryTitle;

  /// No description provided for @speechDnaEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Practice one focus sound at a time'**
  String get speechDnaEntrySubtitle;

  /// No description provided for @speechDnaHomeReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Focus sound ready'**
  String get speechDnaHomeReadyTitle;

  /// No description provided for @speechDnaHomeContinueTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue checkup'**
  String get speechDnaHomeContinueTitle;

  /// No description provided for @speechDnaHomeTargetHint.
  ///
  /// In en, this message translates to:
  /// **'Target sound {phoneme}'**
  String speechDnaHomeTargetHint(String phoneme);

  /// No description provided for @speechDnaHomeOpenAction.
  ///
  /// In en, this message translates to:
  /// **'Open checkup'**
  String get speechDnaHomeOpenAction;

  /// No description provided for @speechDnaInsufficientTitle.
  ///
  /// In en, this message translates to:
  /// **'Building your sound profile'**
  String get speechDnaInsufficientTitle;

  /// No description provided for @speechDnaInsufficientBody.
  ///
  /// In en, this message translates to:
  /// **'Keep practicing a few more lines. Your next checkup will unlock once there are enough samples.'**
  String get speechDnaInsufficientBody;

  /// No description provided for @speechDnaInsufficientProgress.
  ///
  /// In en, this message translates to:
  /// **'{current} of {required} samples'**
  String speechDnaInsufficientProgress(int current, int required);

  /// No description provided for @speechDnaInsufficientBack.
  ///
  /// In en, this message translates to:
  /// **'Keep practicing'**
  String get speechDnaInsufficientBack;

  /// No description provided for @speechDnaFocusOverline.
  ///
  /// In en, this message translates to:
  /// **'Current focus'**
  String get speechDnaFocusOverline;

  /// No description provided for @speechDnaFocusSamples.
  ///
  /// In en, this message translates to:
  /// **'{count} samples'**
  String speechDnaFocusSamples(int count);

  /// No description provided for @speechDnaEwmaScore.
  ///
  /// In en, this message translates to:
  /// **'Average {score}'**
  String speechDnaEwmaScore(String score);

  /// No description provided for @speechDnaWeakWordsHeading.
  ///
  /// In en, this message translates to:
  /// **'Words to practice'**
  String get speechDnaWeakWordsHeading;

  /// No description provided for @speechDnaStartRoundAction.
  ///
  /// In en, this message translates to:
  /// **'Start checkup'**
  String get speechDnaStartRoundAction;

  /// No description provided for @speechDnaNewRoundAction.
  ///
  /// In en, this message translates to:
  /// **'Start new checkup'**
  String get speechDnaNewRoundAction;

  /// No description provided for @speechDnaDrillsHeading.
  ///
  /// In en, this message translates to:
  /// **'Drills'**
  String get speechDnaDrillsHeading;

  /// No description provided for @speechDnaDrillProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total}'**
  String speechDnaDrillProgress(int done, int total);

  /// No description provided for @speechDnaDrillNumber.
  ///
  /// In en, this message translates to:
  /// **'Drill {number}'**
  String speechDnaDrillNumber(int number);

  /// No description provided for @speechDnaDrillMarkDone.
  ///
  /// In en, this message translates to:
  /// **'Mark done'**
  String get speechDnaDrillMarkDone;

  /// No description provided for @speechDnaDrillDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get speechDnaDrillDone;

  /// No description provided for @speechDnaRetestHeading.
  ///
  /// In en, this message translates to:
  /// **'Unseen check'**
  String get speechDnaRetestHeading;

  /// No description provided for @speechDnaRetestHint.
  ///
  /// In en, this message translates to:
  /// **'Say this new sentence once to see how the sound feels now.'**
  String get speechDnaRetestHint;

  /// No description provided for @speechDnaRetestScoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Score (optional)'**
  String get speechDnaRetestScoreLabel;

  /// No description provided for @speechDnaRetestScoreHint.
  ///
  /// In en, this message translates to:
  /// **'0–100'**
  String get speechDnaRetestScoreHint;

  /// No description provided for @speechDnaRetestFinishAction.
  ///
  /// In en, this message translates to:
  /// **'Complete checkup'**
  String get speechDnaRetestFinishAction;

  /// No description provided for @speechDnaRoundCompletedLabel.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get speechDnaRoundCompletedLabel;

  /// No description provided for @speechDnaSaveToCraftAction.
  ///
  /// In en, this message translates to:
  /// **'Save to Craft'**
  String get speechDnaSaveToCraftAction;

  /// No description provided for @speechDnaSavedToCraft.
  ///
  /// In en, this message translates to:
  /// **'Saved to Craft'**
  String get speechDnaSavedToCraft;

  /// No description provided for @speechDnaOpenCraftAction.
  ///
  /// In en, this message translates to:
  /// **'Open Craft'**
  String get speechDnaOpenCraftAction;

  /// No description provided for @speechDnaSaveToCraftFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save to Craft. Try again.'**
  String get speechDnaSaveToCraftFailed;

  /// No description provided for @speechDnaHistoryHeading.
  ///
  /// In en, this message translates to:
  /// **'Before & after'**
  String get speechDnaHistoryHeading;

  /// No description provided for @speechDnaHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your completed checkups will appear here.'**
  String get speechDnaHistoryEmpty;

  /// No description provided for @speechDnaBeforeLabel.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get speechDnaBeforeLabel;

  /// No description provided for @speechDnaAfterLabel.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get speechDnaAfterLabel;

  /// No description provided for @speechDnaPlayAudioTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play recording'**
  String get speechDnaPlayAudioTooltip;

  /// No description provided for @speechDnaPauseAudioTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pause playback'**
  String get speechDnaPauseAudioTooltip;

  /// No description provided for @speechDnaAudioError.
  ///
  /// In en, this message translates to:
  /// **'Audio unavailable'**
  String get speechDnaAudioError;

  /// No description provided for @speechDnaActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update checkup. Try again.'**
  String get speechDnaActionFailed;

  /// No description provided for @speechDnaLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load pronunciation checkup.'**
  String get speechDnaLoadFailed;

  /// No description provided for @craftCapturePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get craftCapturePause;

  /// No description provided for @craftCaptureResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get craftCaptureResume;

  /// No description provided for @craftSlideLeftToLock.
  ///
  /// In en, this message translates to:
  /// **'Slide left to lock'**
  String get craftSlideLeftToLock;

  /// No description provided for @craftReleaseToLock.
  ///
  /// In en, this message translates to:
  /// **'Release to keep recording'**
  String get craftReleaseToLock;

  /// No description provided for @craftLiveAsrCreditsEstimate.
  ///
  /// In en, this message translates to:
  /// **'~{credits} cr'**
  String craftLiveAsrCreditsEstimate(String credits);

  /// No description provided for @craftVoiceExtendLimitHint.
  ///
  /// In en, this message translates to:
  /// **'Upgrade for up to 10-min dictation.'**
  String get craftVoiceExtendLimitHint;

  /// No description provided for @craftReviewBeforeTranslatingToggle.
  ///
  /// In en, this message translates to:
  /// **'Review before translating'**
  String get craftReviewBeforeTranslatingToggle;

  /// No description provided for @craftDraftReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review before crafting'**
  String get craftDraftReviewTitle;

  /// No description provided for @craftDraftReviewShortDescription.
  ///
  /// In en, this message translates to:
  /// **'Check the wording and add optional context before translating and synthesizing.'**
  String get craftDraftReviewShortDescription;

  /// No description provided for @craftDraftReviewLongDescription.
  ///
  /// In en, this message translates to:
  /// **'This draft is longer than a quick card. Translate it for Library Echo practice or extract 3–5 key cards.'**
  String get craftDraftReviewLongDescription;

  /// No description provided for @craftDraftCleanedLabel.
  ///
  /// In en, this message translates to:
  /// **'Draft text'**
  String get craftDraftCleanedLabel;

  /// No description provided for @craftDraftRawToggle.
  ///
  /// In en, this message translates to:
  /// **'View raw transcript'**
  String get craftDraftRawToggle;

  /// No description provided for @craftDraftUseRaw.
  ///
  /// In en, this message translates to:
  /// **'Use raw transcript'**
  String get craftDraftUseRaw;

  /// No description provided for @craftContextNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Context / tone (optional)'**
  String get craftContextNoteLabel;

  /// No description provided for @craftContextNotePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'e.g. To my manager on Slack, keep it warm and brief'**
  String get craftContextNotePlaceholder;

  /// No description provided for @craftContextChipCasual.
  ///
  /// In en, this message translates to:
  /// **'Casual'**
  String get craftContextChipCasual;

  /// No description provided for @craftContextChipWorkplace.
  ///
  /// In en, this message translates to:
  /// **'Workplace'**
  String get craftContextChipWorkplace;

  /// No description provided for @craftContextChipPolite.
  ///
  /// In en, this message translates to:
  /// **'Polite'**
  String get craftContextChipPolite;

  /// No description provided for @craftContextChipInterview.
  ///
  /// In en, this message translates to:
  /// **'Interview'**
  String get craftContextChipInterview;

  /// No description provided for @craftContextChipPresentation.
  ///
  /// In en, this message translates to:
  /// **'Presentation'**
  String get craftContextChipPresentation;

  /// No description provided for @craftAdjustChipPolite.
  ///
  /// In en, this message translates to:
  /// **'More polite'**
  String get craftAdjustChipPolite;

  /// No description provided for @craftAdjustChipCasual.
  ///
  /// In en, this message translates to:
  /// **'More casual'**
  String get craftAdjustChipCasual;

  /// No description provided for @craftAdjustChipConcise.
  ///
  /// In en, this message translates to:
  /// **'More concise'**
  String get craftAdjustChipConcise;

  /// No description provided for @craftEstimateCardCredits.
  ///
  /// In en, this message translates to:
  /// **'Est. {credits} credits'**
  String craftEstimateCardCredits(int credits);

  /// No description provided for @craftEstimateLibraryCredits.
  ///
  /// In en, this message translates to:
  /// **'Library audio: ~{credits} credits'**
  String craftEstimateLibraryCredits(int credits);

  /// No description provided for @craftEstimateExtractCredits.
  ///
  /// In en, this message translates to:
  /// **'Extract cards: ~{credits} credits'**
  String craftEstimateExtractCredits(int credits);

  /// No description provided for @craftDraftConfirmCraftCta.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Craft'**
  String get craftDraftConfirmCraftCta;

  /// No description provided for @craftDraftTranslateToLibraryCta.
  ///
  /// In en, this message translates to:
  /// **'Translate & Save to Audio Library'**
  String get craftDraftTranslateToLibraryCta;

  /// No description provided for @craftDraftExtractCardsCta.
  ///
  /// In en, this message translates to:
  /// **'Extract Key Cards (3–5)'**
  String get craftDraftExtractCardsCta;

  /// No description provided for @craftReRewriteWaiverBadge.
  ///
  /// In en, this message translates to:
  /// **'First adjustment within 5 min is free'**
  String get craftReRewriteWaiverBadge;

  /// No description provided for @craftRewriting.
  ///
  /// In en, this message translates to:
  /// **'Rewriting…'**
  String get craftRewriting;

  /// No description provided for @craftSaveAndRewrite.
  ///
  /// In en, this message translates to:
  /// **'Re-craft'**
  String get craftSaveAndRewrite;

  /// No description provided for @craftPreparingDraftStatus.
  ///
  /// In en, this message translates to:
  /// **'Preparing draft…'**
  String get craftPreparingDraftStatus;

  /// No description provided for @craftTranslatingLongText.
  ///
  /// In en, this message translates to:
  /// **'Translating long text…'**
  String get craftTranslatingLongText;

  /// No description provided for @craftSynthesizingLongAudio.
  ///
  /// In en, this message translates to:
  /// **'Synthesizing audio for Library…'**
  String get craftSynthesizingLongAudio;

  /// No description provided for @craftExtractedCardsSuccess.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Extracted 1 card from your draft.} other{Extracted {count} cards from your draft.}}'**
  String craftExtractedCardsSuccess(int count);

  /// No description provided for @craftLongPassageTooLongHint.
  ///
  /// In en, this message translates to:
  /// **'Long passage exceeds {max} characters. Please trim it before continuing.'**
  String craftLongPassageTooLongHint(int max);

  /// No description provided for @craftComposerDictationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not transcribe dictation. Please try again.'**
  String get craftComposerDictationFailed;

  /// No description provided for @craftUploadingLongAudio.
  ///
  /// In en, this message translates to:
  /// **'Uploading recording…'**
  String get craftUploadingLongAudio;

  /// No description provided for @craftTranscribingLongAudio.
  ///
  /// In en, this message translates to:
  /// **'Transcribing long recording…'**
  String get craftTranscribingLongAudio;

  /// No description provided for @craftLongAudioUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not upload or transcribe recording. You can retry without re-recording.'**
  String get craftLongAudioUploadFailed;

  /// No description provided for @craftRetryUpload.
  ///
  /// In en, this message translates to:
  /// **'Retry upload'**
  String get craftRetryUpload;

  /// No description provided for @craftDiscardUpload.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get craftDiscardUpload;

  /// Two-voice pill label for playing the original model pronunciation of a word.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get assessmentVoiceOriginal;

  /// Two-voice pill label for playing the learner's own recorded clip of a word.
  ///
  /// In en, this message translates to:
  /// **'My take'**
  String get assessmentVoiceMyTake;

  /// Calm empty state inside the pitch contour card when no voiced pitch frames were detected.
  ///
  /// In en, this message translates to:
  /// **'No voiced pitch detected'**
  String get pitchContourEmpty;

  /// No description provided for @craftNotesTipHeader.
  ///
  /// In en, this message translates to:
  /// **'Expression tip'**
  String get craftNotesTipHeader;

  /// No description provided for @craftAllChunksSaved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Saved 1 phrase to Vocabulary} other{Saved {count} phrases to Vocabulary}}'**
  String craftAllChunksSaved(int count);

  /// No description provided for @craftReleaseToReview.
  ///
  /// In en, this message translates to:
  /// **'Release to review draft'**
  String get craftReleaseToReview;

  /// No description provided for @craftDraftLimitReachedNotice.
  ///
  /// In en, this message translates to:
  /// **'Recording reached the time limit and stopped automatically.'**
  String get craftDraftLimitReachedNotice;

  /// No description provided for @highlightsClipModeAction.
  ///
  /// In en, this message translates to:
  /// **'Clip'**
  String get highlightsClipModeAction;

  /// No description provided for @transcriptJumpToCurrentLine.
  ///
  /// In en, this message translates to:
  /// **'Jump to current line'**
  String get transcriptJumpToCurrentLine;

  /// No description provided for @remixAudioGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating audio…'**
  String get remixAudioGenerating;

  /// Subtitle inside the desktop share practice poster preview modal.
  ///
  /// In en, this message translates to:
  /// **'Save or share a poster card of your shadow-reading quote and practice stats.'**
  String get practicePosterPreviewSubtitle;

  /// Inline button inside a Today's 5 minutes prompt card to play the original reference audio.
  ///
  /// In en, this message translates to:
  /// **'Play original'**
  String get todayFivePlayOriginalAction;

  /// Localized elapsed duration with minutes and zero-padded seconds for the Today's 5 minutes completion summary.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m {seconds}s'**
  String todayFiveDurationMinutesSeconds(int minutes, String seconds);

  /// Localized elapsed duration in seconds for the Today's 5 minutes completion summary.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String todayFiveDurationSeconds(int seconds);

  /// Mobile-specific subtitle on the Home empty-library card (omits desktop drag-and-drop copy).
  ///
  /// In en, this message translates to:
  /// **'Choose a starter lesson, Craft a phrase, or import your own media.'**
  String get homeEmptyHintMobile;

  /// Screen-reader summary for the Today's goal card on Home.
  ///
  /// In en, this message translates to:
  /// **'Today\'s goal, {percent}%, {done} of {goal} {unit}'**
  String homeGoalSemantics(int percent, int done, int goal, String unit);

  /// No description provided for @vocabularyClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get vocabularyClearFilters;

  /// No description provided for @vocabularyFlipBack.
  ///
  /// In en, this message translates to:
  /// **'Flip back'**
  String get vocabularyFlipBack;

  /// No description provided for @vocabularyShowAnswer.
  ///
  /// In en, this message translates to:
  /// **'Show answer'**
  String get vocabularyShowAnswer;

  /// Remaining cards count in the flashcard review header.
  ///
  /// In en, this message translates to:
  /// **'{count} remaining'**
  String vocabularyRemainingCount(int count);

  /// No description provided for @vocabularyWordColumn.
  ///
  /// In en, this message translates to:
  /// **'Word'**
  String get vocabularyWordColumn;

  /// No description provided for @vocabularyNextReviewColumn.
  ///
  /// In en, this message translates to:
  /// **'Next review'**
  String get vocabularyNextReviewColumn;

  /// No description provided for @vocabularyAllCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get vocabularyAllCaughtUp;

  /// Count of vocabulary items matching the current Anki export filters.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} word ready to export} other{{count} words ready to export}}'**
  String vocabularyExportWordCount(int count);

  /// Short next-review interval shown on flashcard rating buttons.
  ///
  /// In en, this message translates to:
  /// **'{days}d'**
  String vocabularyIntervalDays(int days);

  /// No description provided for @vocabularyDueReviewBodyTouch.
  ///
  /// In en, this message translates to:
  /// **'Words scheduled for today or earlier. Tap a card to flip and rate how well you know it.'**
  String get vocabularyDueReviewBodyTouch;

  /// No description provided for @vocabularySyncRequiresSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to sync your vocabulary.'**
  String get vocabularySyncRequiresSignIn;

  /// No description provided for @asrGenerateCta.
  ///
  /// In en, this message translates to:
  /// **'Generate transcript'**
  String get asrGenerateCta;

  /// No description provided for @asrPreflightEtaLabel.
  ///
  /// In en, this message translates to:
  /// **'Est. time'**
  String get asrPreflightEtaLabel;

  /// No description provided for @asrPreflightCreditsLabel.
  ///
  /// In en, this message translates to:
  /// **'Est. credits'**
  String get asrPreflightCreditsLabel;

  /// No description provided for @asrPreflightBalanceNote.
  ///
  /// In en, this message translates to:
  /// **'Current balance: {credits} credits'**
  String asrPreflightBalanceNote(String credits);

  /// No description provided for @asrPreflightLongNote.
  ///
  /// In en, this message translates to:
  /// **'This {minutes}-minute recording may take several minutes.'**
  String asrPreflightLongNote(int minutes);

  /// No description provided for @cloudLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load cloud library. Check your connection and try again.'**
  String get cloudLoadFailed;

  /// No description provided for @cloudLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load more items.'**
  String get cloudLoadMoreFailed;

  /// No description provided for @importBatchCancelled.
  ///
  /// In en, this message translates to:
  /// **'Imported {imported} of {total} items before cancelling.'**
  String importBatchCancelled(int imported, int total);

  /// No description provided for @importBatchCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling after current file…'**
  String get importBatchCancelling;

  /// No description provided for @mediaMoreActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get mediaMoreActionsTooltip;

  /// No description provided for @profileGoalRangeError.
  ///
  /// In en, this message translates to:
  /// **'Enter a goal between 1 and 480 minutes.'**
  String get profileGoalRangeError;

  /// No description provided for @profileGoalPresetMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String profileGoalPresetMinutes(int minutes);

  /// No description provided for @profileSectionGoal.
  ///
  /// In en, this message translates to:
  /// **'Practice goal'**
  String get profileSectionGoal;

  /// No description provided for @profileCopyId.
  ///
  /// In en, this message translates to:
  /// **'Copy Enjoy ID'**
  String get profileCopyId;

  /// No description provided for @profileCopyField.
  ///
  /// In en, this message translates to:
  /// **'Copy {field}'**
  String profileCopyField(String field);

  /// No description provided for @profileHoursUnit.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get profileHoursUnit;

  /// No description provided for @profileShortMinutesUnit.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get profileShortMinutesUnit;

  /// No description provided for @profileAvatarFormatHint.
  ///
  /// In en, this message translates to:
  /// **'JPEG, PNG, or WebP · 2 MB or smaller'**
  String get profileAvatarFormatHint;

  /// No description provided for @profileCreditsLowWithPermanent.
  ///
  /// In en, this message translates to:
  /// **'Today\'s credits are almost used up · {count} permanent credits left'**
  String profileCreditsLowWithPermanent(String count);

  /// No description provided for @speechDnaRetestScoreInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a score between 0 and 100.'**
  String get speechDnaRetestScoreInvalid;

  /// No description provided for @speechDnaPlayBeforeAction.
  ///
  /// In en, this message translates to:
  /// **'Play before'**
  String get speechDnaPlayBeforeAction;

  /// No description provided for @speechDnaPlayAfterAction.
  ///
  /// In en, this message translates to:
  /// **'Play after'**
  String get speechDnaPlayAfterAction;

  /// No description provided for @authRequiredCreditsBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Enjoy account to view your AI credits and usage history.'**
  String get authRequiredCreditsBody;

  /// No description provided for @authRequiredSubscriptionBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Enjoy account to view plans and manage your subscription.'**
  String get authRequiredSubscriptionBody;

  /// No description provided for @authRequiredProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Enjoy account to view and manage your profile and learning preferences.'**
  String get authRequiredProfileBody;

  /// No description provided for @authRequiredPronunciationBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your Enjoy account to view your pronunciation checkups and progress.'**
  String get authRequiredPronunciationBody;

  /// No description provided for @creditsUsageClearDateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get creditsUsageClearDateTooltip;

  /// No description provided for @creditsPackageCreditsUnit.
  ///
  /// In en, this message translates to:
  /// **'credits'**
  String get creditsPackageCreditsUnit;

  /// No description provided for @creditsPackageUnitValue.
  ///
  /// In en, this message translates to:
  /// **'{price} per 100k'**
  String creditsPackageUnitValue(String price);

  /// No description provided for @subscriptionTierCatalogMonthlyEquivalent.
  ///
  /// In en, this message translates to:
  /// **'{amount} / month, billed yearly'**
  String subscriptionTierCatalogMonthlyEquivalent(String amount);

  /// No description provided for @subscriptionPurchaseDecreaseMonths.
  ///
  /// In en, this message translates to:
  /// **'Decrease months'**
  String get subscriptionPurchaseDecreaseMonths;

  /// No description provided for @subscriptionPurchaseIncreaseMonths.
  ///
  /// In en, this message translates to:
  /// **'Increase months'**
  String get subscriptionPurchaseIncreaseMonths;

  /// Conflict message inside HotkeyCaptureDialog naming the conflicting action
  ///
  /// In en, this message translates to:
  /// **'Already used by {action}'**
  String hotkeysCaptureConflictNamed(String action);

  /// Label above the current shortcut chord inside HotkeyCaptureDialog
  ///
  /// In en, this message translates to:
  /// **'Current shortcut'**
  String get hotkeysCaptureCurrentLabel;

  /// Vendor segment label for OpenAI-compatible TTS BYOK
  ///
  /// In en, this message translates to:
  /// **'OpenAI TTS'**
  String get settingsAiProvidersSpeechKindOpenAiTts;

  /// Placeholder hint in the fetched LLM models dropdown
  ///
  /// In en, this message translates to:
  /// **'Select a model'**
  String get settingsAiProvidersSelectModelHint;

  /// Action button to verify BYOK credentials against the configured endpoint
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get settingsAiProvidersTestConnection;

  /// Notice shown when BYOK connection test succeeds
  ///
  /// In en, this message translates to:
  /// **'Connection succeeded.'**
  String get settingsAiProvidersTestConnectionSuccess;

  /// Notice shown when BYOK connection test fails
  ///
  /// In en, this message translates to:
  /// **'Connection failed. Check your URL, API key, and settings.'**
  String get settingsAiProvidersTestConnectionFailed;

  /// Error logged when picked audio bytes cannot be read in AI playground
  ///
  /// In en, this message translates to:
  /// **'Could not read file bytes.'**
  String get aiPlaygroundErrorReadFile;

  /// Error logged when running ASR without a picked audio file
  ///
  /// In en, this message translates to:
  /// **'Pick an audio file first.'**
  String get aiPlaygroundErrorPickAudioFirst;

  /// Error logged when running assessment without a picked audio file
  ///
  /// In en, this message translates to:
  /// **'Pick an audio file first; assessment uses the same audio file as ASR.'**
  String get aiPlaygroundErrorPickAudioForAssessment;

  /// Error logged when running assessment with empty reference text
  ///
  /// In en, this message translates to:
  /// **'Enter reference text.'**
  String get aiPlaygroundErrorEnterReferenceText;

  /// Empty-state caption in the AI playground console
  ///
  /// In en, this message translates to:
  /// **'Run any modality to see output here.'**
  String get aiPlaygroundOutputEmpty;

  /// No description provided for @profileGroupLearningAssets.
  ///
  /// In en, this message translates to:
  /// **'Learning assets'**
  String get profileGroupLearningAssets;

  /// No description provided for @profileGroupMembershipBilling.
  ///
  /// In en, this message translates to:
  /// **'Membership & billing'**
  String get profileGroupMembershipBilling;

  /// Compact daily practice goal trigger badge on Profile practice card.
  ///
  /// In en, this message translates to:
  /// **'Goal {minutes} min'**
  String profileDailyGoalBadge(int minutes);

  /// No description provided for @profileSetDailyGoal.
  ///
  /// In en, this message translates to:
  /// **'Set goal'**
  String get profileSetDailyGoal;

  /// No description provided for @dailyGoalInstantSaveHint.
  ///
  /// In en, this message translates to:
  /// **'Changes save automatically and stay in sync with your profile.'**
  String get dailyGoalInstantSaveHint;

  /// Confirmation toast after updating the daily learning goal.
  ///
  /// In en, this message translates to:
  /// **'Daily goal updated to {minutes} min'**
  String dailyGoalUpdatedNotice(int minutes);

  /// No description provided for @settingsDailyGoalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Synced with the practice ring on your profile'**
  String get settingsDailyGoalSubtitle;

  /// No description provided for @settingsSectionLearningLanguage.
  ///
  /// In en, this message translates to:
  /// **'Learning & Language'**
  String get settingsSectionLearningLanguage;

  /// No description provided for @settingsSectionLearningLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'Daily goal and languages, applied immediately'**
  String get settingsSectionLearningLanguageHint;

  /// No description provided for @settingsSectionAppearanceDevice.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Device'**
  String get settingsSectionAppearanceDevice;

  /// No description provided for @settingsSectionAppearanceDeviceHintDesktop.
  ///
  /// In en, this message translates to:
  /// **'Theme, microphone, and keyboard shortcuts'**
  String get settingsSectionAppearanceDeviceHintDesktop;

  /// No description provided for @settingsSectionAppearanceDeviceHintMobile.
  ///
  /// In en, this message translates to:
  /// **'Theme and recording microphone'**
  String get settingsSectionAppearanceDeviceHintMobile;

  /// No description provided for @settingsSectionSyncServices.
  ///
  /// In en, this message translates to:
  /// **'Sync & Services'**
  String get settingsSectionSyncServices;

  /// No description provided for @settingsSectionSyncServicesHint.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync, AI providers, and network proxy'**
  String get settingsSectionSyncServicesHint;

  /// No description provided for @settingsSectionAccountSecurity.
  ///
  /// In en, this message translates to:
  /// **'Account & Security'**
  String get settingsSectionAccountSecurity;

  /// No description provided for @settingsSectionAccountSecurityHint.
  ///
  /// In en, this message translates to:
  /// **'Edit profile, sign out, or delete your account'**
  String get settingsSectionAccountSecurityHint;

  /// No description provided for @settingsSectionPrivacyAbout.
  ///
  /// In en, this message translates to:
  /// **'Privacy & About'**
  String get settingsSectionPrivacyAbout;

  /// No description provided for @settingsSectionPrivacyAboutHint.
  ///
  /// In en, this message translates to:
  /// **'Analytics, diagnostics, updates, and app info'**
  String get settingsSectionPrivacyAboutHint;

  /// No description provided for @settingsDiagnosticsTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics & tips'**
  String get settingsDiagnosticsTipsTitle;

  /// No description provided for @settingsDiagnosticsTipsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Verbose logging, diagnostic export, and reset product tips'**
  String get settingsDiagnosticsTipsSubtitle;

  /// No description provided for @settingsDiagnosticsLoggingOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingsDiagnosticsLoggingOn;

  /// No description provided for @settingsDiagnosticsLoggingOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsDiagnosticsLoggingOff;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'ja', 'ko', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
