// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => 'Library';

  @override
  String get librarySourceLocal => 'Local';

  @override
  String get librarySourceCloud => 'Cloud';

  @override
  String get homeTitle => 'Home';

  @override
  String get homeRecentMedia => 'Recent media';

  @override
  String get homeGreetingMorning => 'Good morning';

  @override
  String get homeGreetingAfternoon => 'Good afternoon';

  @override
  String get homeGreetingEvening => 'Good evening';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get homeEmptyTitle => 'No recent media';

  @override
  String get homeContinuePracticing => 'Continue practicing';

  @override
  String homeContinueOpenSemantics(String title) {
    return 'Continue practicing, $title';
  }

  @override
  String get homeEmptyHint => 'Import media or drop a file here to start.';

  @override
  String get libraryTabAudio => 'Audio';

  @override
  String get libraryTabVideo => 'Video';

  @override
  String get libraryEmptyAudioTitle => 'No audio yet';

  @override
  String get libraryEmptyAudioHint =>
      'Import an audio file or podcast to start practicing.';

  @override
  String get libraryEmptyVideoTitle => 'No videos yet';

  @override
  String get libraryEmptyVideoHint =>
      'Import a video file or YouTube link to start practicing.';

  @override
  String get librarySearchNoMatchesTitle => 'No matches';

  @override
  String get librarySearchNoMatchesHint =>
      'Nothing in your library matches this search.';

  @override
  String get librarySearchHint => 'Search library';

  @override
  String get librarySearchClear => 'Clear search';

  @override
  String get libraryDeleteFailed => 'Could not remove this item. Try again.';

  @override
  String get transcriptAccessibilityTranscriptList => 'Transcript';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time. $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => 'Current playback line.';

  @override
  String get transcriptAccessibilityEchoRegion => 'Echo practice region.';

  @override
  String get transcriptAccessibilityEchoCurrentLine => 'Current echo line.';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recordings',
      one: '1 recording',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => 'Transcript unavailable';

  @override
  String get transcriptErrorFriendlyHint =>
      'Try choosing another subtitle track or importing a file.';

  @override
  String get transcriptErrorYoutubeHint =>
      'Couldn\'t load captions for this video. Check your connection and try again—some videos may not have captions.';

  @override
  String get transcriptFetchingSubtitles => 'Fetching subtitles…';

  @override
  String get asrStatusExtracting => 'Extracting audio…';

  @override
  String get asrStatusUploading => 'Uploading audio…';

  @override
  String get asrLanguageTitle => 'Spoken language';

  @override
  String get asrLanguageAutoDetect => 'Auto-detect language';

  @override
  String get asrStatusRecognizing => 'Recognizing…';

  @override
  String get asrStatusPolling => 'Transcribing…';

  @override
  String get asrStatusSaving => 'Saving…';

  @override
  String get asrStatusSuccess => 'Transcript ready';

  @override
  String get asrStatusCancelled => 'Cancelled';

  @override
  String get asrErrorGeneric => 'Couldn\'t generate transcript';

  @override
  String get asrErrorFfmpegUnavailable =>
      'Audio extraction isn\'t available on this device';

  @override
  String get asrErrorNoAudioTrack => 'This file has no audio to transcribe';

  @override
  String get asrErrorExtractionFailed =>
      'Couldn\'t extract audio. Please try again.';

  @override
  String get asrErrorFileTooLarge => 'This file is too large to transcribe';

  @override
  String get asrErrorUnsupportedSource => 'This source isn\'t supported';

  @override
  String get asrErrorUnsupportedMedia =>
      'This audio format isn\'t supported for long transcription';

  @override
  String get asrErrorProviderTimeout =>
      'Transcription timed out. Please try again.';

  @override
  String get asrErrorProviderRetryable =>
      'Transcription failed. Please try again.';

  @override
  String get asrErrorByokMissing =>
      'Set up your AI provider to generate a transcript';

  @override
  String get asrErrorCreditsExhausted => 'You\'ve used all your Enjoy credits';

  @override
  String get asrErrorProviderAuth =>
      'Your AI provider rejected these credentials. Open Settings → AI Providers to check your key.';

  @override
  String get asrErrorSessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get asrErrorRateLimited =>
      'Too many requests. Please wait a moment and try again.';

  @override
  String get asrErrorServiceUnavailable =>
      'The transcription service is temporarily unavailable. Please try again later.';

  @override
  String get asrErrorNetwork =>
      'Network error. Please check your connection and retry.';

  @override
  String get asrErrorNoSpeech => 'No speech detected in this audio';

  @override
  String get asrLongMediaConfirmTitle => 'This may take a while';

  @override
  String get asrLongMediaConfirmCancel => 'Cancel';

  @override
  String get actionImport => 'Import';

  @override
  String get importFromFile => 'From file…';

  @override
  String get importFromYoutube => 'From YouTube URL…';

  @override
  String get discoverTitle => 'Discover';

  @override
  String get discoverRecommendedHeading => 'Recommended';

  @override
  String get discoverSubscribeTitle => 'Subscribe to channel';

  @override
  String get discoverSubscribeHint => 'Paste a YouTube channel URL or @handle.';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => 'Subscribe';

  @override
  String get discoverSubscribed => 'Subscribed to channel';

  @override
  String get discoverSubscribeFailed => 'Could not subscribe to that channel.';

  @override
  String get discoverUnsubscribeAction => 'Unsubscribe';

  @override
  String get discoverUnsubscribed => 'Unsubscribed from channel';

  @override
  String get discoverAddedToLibrary => 'Added to your library';

  @override
  String get discoverAddFailed => 'Could not add this video.';

  @override
  String get discoverInLibrary => 'In library';

  @override
  String get discoverFeedEmptyTitle => 'No videos in feed yet';

  @override
  String get discoverFeedEmptyHint =>
      'Subscribe to a channel and refresh to load recent uploads.';

  @override
  String get discoverFeedErrorTitle => 'Could not load feed';

  @override
  String get discoverFeedErrorHint => 'Check your connection and try again.';

  @override
  String get discoverRetry => 'Retry';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
    );
    return 'Could not refresh $_temp0: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return 'Could not refresh $name.';
  }

  @override
  String get discoverRecommendedLoadFailed =>
      'Could not load recommended channels.';

  @override
  String get discoverSubscriptionsLoadFailed => 'Could not load subscriptions.';

  @override
  String get discoverNoSubscriptionsHint =>
      'Subscribe to a recommended channel or paste a channel URL.';

  @override
  String get discoverManageChannels => 'Manage channels';

  @override
  String get discoverFilterAll => 'All';

  @override
  String get discoverYourChannelsHeading => 'Your channels';

  @override
  String get discoverRecommendedAllSubscribed =>
      'You are subscribed to all recommended channels.';

  @override
  String get youtubeImportTitle => 'Import YouTube video';

  @override
  String get youtubeImportHint => 'Paste a YouTube link or video ID';

  @override
  String get youtubeImportInvalid => 'Could not read a valid YouTube video ID.';

  @override
  String get youtubeImporting => 'Adding video…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTube account';

  @override
  String get youtubeOpenInBrowser => 'Open in browser';

  @override
  String get youtubeLoginClose => 'Close';

  @override
  String get youtubeLoginScreenTitle => 'YouTube sign-in';

  @override
  String get youtubeLogout => 'Sign out (clear cookies)';

  @override
  String get youtubeUnavailableOnDevice =>
      'YouTube is not available on this device.';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'The YouTube playback runtime is not installed on this device.';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      'YouTube playback failed to start on this device.';

  @override
  String get youtubeUnavailableCodecsMissing =>
      'YouTube video codecs are missing on this device. Install the GStreamer plugins (gst-plugins-good, gst-plugins-bad, gst-libav) and restart the app.';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      'YouTube playback is disabled in this build.';

  @override
  String get youtubeTapToPlayHint => 'Tap the video to play';

  @override
  String get youtubeVideoStallRelaunch =>
      'This GPU cannot render YouTube video. Relaunch the app to restore video with software rendering.';

  @override
  String get transportFullscreen => 'Fullscreen';

  @override
  String get transportExitFullscreen => 'Exit fullscreen';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get importingMedia => 'Importing media…';

  @override
  String get importMediaFailed => 'Could not import this file.';

  @override
  String get importUnsupportedFileType =>
      'This file type isn’t supported. Choose an audio or video file.';

  @override
  String get navMainLabel => 'Primary navigation';

  @override
  String get miniPlayerMediaVideo => 'Video';

  @override
  String get miniPlayerMediaAudio => 'Audio';

  @override
  String get retry => 'Retry';

  @override
  String get settingsAboutSubtitle =>
      'Enjoy Player — local transcripts and shadow reading.';

  @override
  String get settingsThemeDarkLocked => 'Follows your system appearance.';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get previousLine => 'Previous line';

  @override
  String get nextLine => 'Next line';

  @override
  String get replayLine => 'Replay line';

  @override
  String get playerListenModeTitle => 'Listen';

  @override
  String playerDockLinePosition(int line, int total) {
    return 'Line $line of $total';
  }

  @override
  String get playerDockLooping => '· looping';

  @override
  String get playerTranscriptResizeHint =>
      'Drag to resize the transcript panel';

  @override
  String get noTranscript => 'No transcript yet';

  @override
  String get transcriptEmptyOverline => 'Transcript';

  @override
  String get loading => 'Loading…';

  @override
  String get error => 'Error';

  @override
  String get playerOpenGenericError => 'Could not open this item.';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => 'Speed';

  @override
  String get volume => 'Volume';

  @override
  String get subtitles => 'Subtitles';

  @override
  String get subtitlesPrimary => 'Primary';

  @override
  String get subtitlesTranslation => 'Translation (optional)';

  @override
  String get subtitlesNone => 'None';

  @override
  String get subtitlesNotSelected => 'Not selected';

  @override
  String get subtitlesDeleteTrack => 'Delete track';

  @override
  String get importSubtitleSuccess => 'Subtitle imported';

  @override
  String get noTranscriptHint =>
      'Add a subtitle file, extract embedded captions, or create an AI transcript.';

  @override
  String get noTranscriptHintRemote =>
      'Cloud captions load automatically when available. Open the CC menu to refresh.';

  @override
  String get transcriptEmptyExtract => 'Extract';

  @override
  String get transcriptEmptyAddSubtitle => 'Add subtitle';

  @override
  String get transcriptEmptyGenerate => 'AI transcript';

  @override
  String get subtitlesImportLanguageTitle => 'Subtitle language';

  @override
  String get subtitlesImportLanguageHint =>
      'BCP-47 code (e.g. en, zh-TW). Use und if unknown.';

  @override
  String get subtitlesImportLanguageFieldLabel => 'Language code';

  @override
  String get subtitlesProviderOfficial => 'Official';

  @override
  String get subtitlesProviderAuto => 'Auto';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => 'User';

  @override
  String get subtitlesAutoTranslate => 'Auto translate';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return 'To $language';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => 'Re-translate this line';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      'The primary subtitle changed. Auto translate will rebuild from the new primary.';

  @override
  String get subtitlesAutoTranslateLineFailed => 'Couldn’t translate this line';

  @override
  String get subtitlesAutoTranslatePendingLine => 'Translating…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut =>
      'Sign in to use auto translate.';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      'Auto translate is not needed when your native language matches the primary subtitle.';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary =>
      'Choose a primary subtitle first.';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      'Not enough credits to translate. Check your subscription.';

  @override
  String get subtitlesExtractNoTracks =>
      'No embedded subtitle tracks in this file (only video and audio). If you have a separate .srt or .vtt, use Import file.';

  @override
  String subtitlesExtractedCount(int count) {
    return 'Extracted $count subtitle track(s).';
  }

  @override
  String get subtitlesRefreshDone => 'Transcripts updated from cloud.';

  @override
  String get transcriptDownloadDialogTitle => 'Download transcript';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip subtitle file (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT subtitle file (.vtt)';

  @override
  String get transcriptDownloadEmpty => 'No transcript to download yet.';

  @override
  String get transcriptDownloadSuccess => 'Transcript downloaded.';

  @override
  String get transcriptDownloadError => 'Could not download the transcript.';

  @override
  String get subtitlesNoPlayableUri =>
      'Could not resolve a playable file for this item.';

  @override
  String echoLoopCaptionLine(String range, String seconds) {
    return 'LOOP · LINE $range · $seconds S';
  }

  @override
  String echoLoopCaptionLines(String range, String seconds) {
    return 'LOOP · LINES $range · $seconds S';
  }

  @override
  String echoLoopCaptionRecording(int count) {
    return 'RECORDING TAKE $count';
  }

  @override
  String get shadowReadingHint =>
      'Practice speaking along this segment. Record your voice and compare pitch with the reference.';

  @override
  String get pitchContourTitle => 'Pitch contour';

  @override
  String get pitchContourError => 'Could not analyze pitch for this segment.';

  @override
  String get pitchContourWaveform => 'Waveform';

  @override
  String get pitchContourReference => 'Original pitch';

  @override
  String get pitchContourUser => 'Your pitch';

  @override
  String get pitchContourAnalyzing => 'Analyzing pitch…';

  @override
  String get shadowRecordingEmpty => 'No recordings for this segment yet.';

  @override
  String get shadowRecordingTake => 'Take';

  @override
  String get shadowTakesEmptyPrefix =>
      'No recordings for this segment yet. Press';

  @override
  String get shadowTakesEmptySuffix => 'and say it back.';

  @override
  String get shadowRecordingPlay => 'Play';

  @override
  String get shadowRecordingChooseTake => 'Switch take';

  @override
  String get shadowRecordingDelete => 'Delete';

  @override
  String get shadowRecordingDeleteConfirmTitle => 'Delete this take?';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '$takeLabel will be permanently deleted. This cannot be undone.';
  }

  @override
  String get shadowRecordingRecord => 'Record';

  @override
  String get shadowRecordingStop => 'Stop';

  @override
  String get shadowRecordingMicDenied =>
      'Microphone permission is required to record.';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return 'Couldn\'t save recording: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsAiProvidersTileTitle => 'AI providers';

  @override
  String get settingsAiProvidersTileSubtitle =>
      'Enjoy AI by default, or use your own keys per feature';

  @override
  String get settingsAiProvidersTitle => 'AI providers';

  @override
  String get settingsAiProvidersSubtitle =>
      'Configure how Enjoy Player calls AI for each feature.';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API keys are stored securely on this device only and are never synced to Enjoy cloud.';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => 'Your API key';

  @override
  String get settingsAiProvidersModalityLlm => 'Language models';

  @override
  String get settingsAiProvidersModalityLlmHint =>
      'Chat, translation, dictionary, and contextual translation';

  @override
  String get settingsAiProvidersModalityAsr => 'Speech recognition';

  @override
  String get settingsAiProvidersModalityAsrHint => 'Transcribe audio to text';

  @override
  String get settingsAiProvidersModalityTts => 'Text-to-speech';

  @override
  String get settingsAiProvidersModalityTtsHint =>
      'Synthesize spoken audio from text';

  @override
  String get settingsAiProvidersModalityAssessment =>
      'Pronunciation assessment';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'Score shadow-reading takes with Azure Speech';

  @override
  String get settingsAiProvidersLlmSpecLabel => 'Protocol';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI-compatible';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'Anthropic-compatible';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google-compatible';

  @override
  String get settingsAiProvidersPresetsLabel => 'Presets';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'Base URL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'API key';

  @override
  String get settingsAiProvidersApiKeyExistingHint =>
      'Leave blank to keep saved key';

  @override
  String get settingsAiProvidersShowApiKey => 'Show API key';

  @override
  String get settingsAiProvidersHideApiKey => 'Hide API key';

  @override
  String get settingsAiProvidersModelLabel => 'Model';

  @override
  String get settingsAiProvidersFetchModels => 'Fetch models';

  @override
  String get settingsAiProvidersFetchedModelsLabel => 'Fetched models';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      'Could not fetch models. Check base URL and API key.';

  @override
  String get settingsAiProvidersFetchModelsEmpty =>
      'No models returned from this endpoint.';

  @override
  String get settingsAiProvidersSave => 'Save';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI provider settings saved.';

  @override
  String get settingsAiProvidersRemoveByok => 'Remove BYOK';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'Remove BYOK credentials?';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      'This deletes the saved API key on this device and reverts the feature to Enjoy AI.';

  @override
  String get settingsAiProvidersRemoveByokSuccess =>
      'BYOK credentials removed.';

  @override
  String get settingsAiProvidersCancel => 'Cancel';

  @override
  String get settingsAiProvidersComingSoon =>
      'BYOK configuration for this feature is coming soon.';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel =>
      'Azure subscription key';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure region';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => 'Vendor';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'Whisper model';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTS model';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => 'Edit key';

  @override
  String byokNotConfiguredMessage(String modality) {
    return 'BYOK is selected for $modality, but no API key is saved on this device.';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      'Open Settings → AI providers to add your key.';

  @override
  String get byokValidationApiKeyRequired => 'API key is required.';

  @override
  String get byokValidationBaseUrlRequired => 'Base URL is required.';

  @override
  String get byokValidationBaseUrlInvalid =>
      'Base URL must be a public HTTPS endpoint.';

  @override
  String get byokValidationModelRequired => 'Model is required.';

  @override
  String get byokValidationRegionRequired => 'Azure region is required.';

  @override
  String get byokValidationApiSpecRequired =>
      'Protocol configuration is incomplete.';

  @override
  String get byokValidationAzureKindRequired =>
      'Assessment BYOK requires Azure Speech.';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      'Karaoke needs word timings from a local file.';

  @override
  String get transcriptEnrichOwnedSubtitle =>
      'Uses this item\'s audio. Playback stays available.';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      'Karaoke stays unavailable. The video is not downloaded.';

  @override
  String get transcriptEnrichCancel => 'Cancel generation';

  @override
  String get transcriptEnrichRetry => 'Try generating again';

  @override
  String get transcriptEnrichFailed => 'Couldn\'t generate. Tap to try again.';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed of $total';
  }

  @override
  String get settingsRecordingMicTitle => 'Microphone';

  @override
  String settingsRecordingMicAuto(String label) {
    return 'Auto · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => 'Auto · system default';

  @override
  String get settingsRecordingMicAutoShort => 'Auto';

  @override
  String get settingsRecordingMicEmpty => 'No microphones detected';

  @override
  String get settingsRecordingMicAutoOption => 'Auto (skip virtual mics)';

  @override
  String get settingsRecordingMicDialogTitle => 'Choose microphone';

  @override
  String get shadowRecordingSilentWarning =>
      'No microphone signal detected. Open Settings → Recording to pick a different microphone.';

  @override
  String get shadowRecordingPlaybackFailed => 'Couldn\'t play this take.';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+${seconds}s over target';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '$elapsed seconds elapsed of $target seconds target';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed s / $target s';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed s';
  }

  @override
  String get shadowRecordingFileNotFound => 'Recording file was not found.';

  @override
  String get hotkeysTitle => 'Keyboard shortcuts';

  @override
  String hotkeysHintFooter(String key) {
    return 'Press $key to open this list.';
  }

  @override
  String get hotkeysCustomizedBadge => 'Custom';

  @override
  String get hotkeysSectionKeyboard => 'Keyboard shortcuts';

  @override
  String get hotkeysResetAll => 'Reset all shortcuts';

  @override
  String get hotkeysResetAllConfirmTitle => 'Reset all shortcuts?';

  @override
  String get hotkeysResetAllConfirmMessage =>
      'This restores every shortcut to its default binding. Custom bindings cannot be undone.';

  @override
  String get hotkeysCaptureTitle => 'Press new shortcut';

  @override
  String get hotkeysCaptureHint => 'Press a key combination. Escape cancels.';

  @override
  String get hotkeysConflictError => 'That shortcut is already used.';

  @override
  String get hotkeysScopeGlobal => 'Global';

  @override
  String get hotkeysScopePlayer => 'Player';

  @override
  String get hotkeysScopeLibrary => 'Library';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => 'Modal';

  @override
  String get hotkeysDescHelp => 'Show keyboard shortcuts';

  @override
  String get hotkeysDescSearch => 'Open search';

  @override
  String get hotkeysDescSettings => 'Open settings';

  @override
  String get hotkeysDescCraft => 'Open Craft';

  @override
  String get hotkeysDescTogglePlay => 'Play / Pause';

  @override
  String get hotkeysDescToggleExpand => 'Toggle player expand/collapse';

  @override
  String get hotkeysDescToggleFullscreen => 'Toggle fullscreen';

  @override
  String get hotkeysDescPrevLine => 'Play previous line';

  @override
  String get hotkeysDescNextLine => 'Play next line';

  @override
  String get hotkeysDescReplayLine => 'Replay current line';

  @override
  String get hotkeysDescToggleEchoMode => 'Toggle Echo mode';

  @override
  String get hotkeysDescToggleBlurPractice => 'Dictate (hide text)';

  @override
  String get hotkeysDescToggleRecording => 'Start/Stop recording';

  @override
  String get hotkeysDescToggleAssessment =>
      'Show/Hide pronunciation assessment';

  @override
  String get hotkeysDescTogglePitchContour => 'Show/Hide pitch contour';

  @override
  String get hotkeysDescPlayRecording => 'Play/Pause recording';

  @override
  String get hotkeysDescSlowDown => 'Slow down playback speed';

  @override
  String get hotkeysDescSpeedUp => 'Speed up playback speed';

  @override
  String get hotkeysDescExpandEchoBackward => 'Add the line above to the loop';

  @override
  String get hotkeysDescExpandEchoForward => 'Add the line below to the loop';

  @override
  String get hotkeysDescShrinkEchoBackward => 'Drop the first line of the loop';

  @override
  String get hotkeysDescShrinkEchoForward => 'Drop the last line of the loop';

  @override
  String get hotkeysDescLibrarySearch => 'Focus search';

  @override
  String get hotkeysDescCloseModal =>
      'Close overlay, exit fullscreen, or cancel recording';

  @override
  String get assessmentTitle => 'Pronunciation assessment';

  @override
  String get assessmentRun => 'Run pronunciation assessment';

  @override
  String get assessmentView => 'View pronunciation assessment';

  @override
  String get assessmentReassess => 'Re-assess';

  @override
  String get assessmentScoring => 'Scoring…';

  @override
  String get assessmentScoreAction => 'Score';

  @override
  String get assessmentOverallScore => 'Overall score';

  @override
  String get assessmentAccuracy => 'Accuracy';

  @override
  String get assessmentCompleteness => 'Completeness';

  @override
  String get assessmentFluency => 'Fluency';

  @override
  String get assessmentProsody => 'Prosody';

  @override
  String get assessmentPronunciationAnalysis => 'Pronunciation analysis';

  @override
  String get assessmentSyllables => 'Syllables';

  @override
  String get assessmentPhonemes => 'Phonemes';

  @override
  String get assessmentNoRecording => 'Recording file is missing or empty.';

  @override
  String get assessmentNoResultSummary =>
      'No detailed scores are available for this take.';

  @override
  String assessmentRunFailed(String reason) {
    return 'Couldn\'t run assessment: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => 'Omission';

  @override
  String get assessmentErrorTypeInsertion => 'Insertion';

  @override
  String get assessmentErrorTypeMispronunciation => 'Mispronunciation';

  @override
  String get assessmentErrorTypeUnexpectedBreak => 'Unexpected break';

  @override
  String get assessmentErrorTypeMissingBreak => 'Missing break';

  @override
  String get assessmentErrorTypeMonotone => 'Monotone';

  @override
  String get assessmentErrorTypeCorrect => 'Correct';

  @override
  String get assessmentErrorExplOmission =>
      'This word was expected but not detected.';

  @override
  String get assessmentErrorExplInsertion =>
      'Extra word detected that wasn\'t in the reference.';

  @override
  String get assessmentErrorExplMispronunciation =>
      'This word may have been pronounced incorrectly.';

  @override
  String get assessmentErrorExplUnexpectedBreak =>
      'Unexpected pause detected before this word.';

  @override
  String get assessmentErrorExplMissingBreak =>
      'Expected pause was not detected before this word.';

  @override
  String get assessmentErrorExplMonotone =>
      'Pitch variation was lower than expected.';

  @override
  String get assessmentErrorExplCorrect => 'No issues detected for this word.';

  @override
  String get assessmentEmptyReference => 'Reference text is empty.';

  @override
  String get assessmentInvalidStored =>
      'Stored assessment data could not be read.';

  @override
  String get authSignInTitle => 'Welcome to Enjoy';

  @override
  String get authSignInSubtitle =>
      'Sign in to sync your library, track learning progress, and pick up where you left off.';

  @override
  String get authBrandHeadline => 'First the original voice. Then yours.';

  @override
  String get authBrandBody =>
      'Listen line by line, echo every sentence, and hear how close you are.';

  @override
  String get authContinueWithGoogle => 'Continue with Google';

  @override
  String get authContinueWithApple => 'Continue with Apple';

  @override
  String get authContinueWithEmail => 'Continue with Email';

  @override
  String get authOtherSignInOptions => 'Other sign-in options';

  @override
  String get authOrDivider => 'or';

  @override
  String get authEmailPrompt => 'We will send a one-time code to your email.';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authEmailInvalid => 'Enter a valid email address.';

  @override
  String get authSendOtp => 'Send code';

  @override
  String get authOtpTitle => 'Enter verification code';

  @override
  String get authOtpInputSemantics => 'One-time passcode';

  @override
  String get authVerifyOtp => 'Verify';

  @override
  String get authOtpResend => 'Resend code';

  @override
  String authOtpResendIn(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get authChangeEmail => 'Change email';

  @override
  String get authOtpResumeTitle => 'Finish signing in';

  @override
  String authOtpResumeSubtitle(String email) {
    return 'Enter the verification code sent to $email';
  }

  @override
  String get authOtpResumeAction => 'Continue verification';

  @override
  String get authWebSignInWaiting => 'Complete sign-in in your browser…';

  @override
  String get authCancel => 'Cancel';

  @override
  String get authSignedInSuccess => 'Signed in successfully';

  @override
  String get authSignOut => 'Sign out';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileFieldName => 'Username';

  @override
  String get profileFieldEmail => 'Email';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'Mixin ID';

  @override
  String get profileMixinNotLinked => 'Not linked';

  @override
  String get profileEditTitle => 'Edit profile';

  @override
  String get profileEditEntry => 'Edit profile';

  @override
  String get profileChangeAvatar => 'Change avatar';

  @override
  String get profileAvatarTooLarge => 'Avatar must be 2 MB or smaller';

  @override
  String get profileAvatarUnsupportedType =>
      'Avatar must be JPEG, PNG, or WebP';

  @override
  String get profileAvatarEmpty => 'Choose an image to upload';

  @override
  String get profileAvatarUploadFailed => 'Could not upload avatar. Try again.';

  @override
  String get profileCopied => 'Copied';

  @override
  String get profileFieldGoal => 'Daily goal (minutes)';

  @override
  String get profileFieldRequired => 'Required';

  @override
  String get profileSave => 'Save';

  @override
  String get profileSaveSuccess => 'Profile saved';

  @override
  String get profileSubscriptionFree => 'Free';

  @override
  String get profileSubscriptionPro => 'Pro';

  @override
  String get profileStatTodayTitle => 'Today';

  @override
  String get profileStatWeekTitle => 'This week';

  @override
  String get profileStatMonthTitle => 'This month';

  @override
  String get profileSectionPractice => 'Practice';

  @override
  String get profileCreditsUsageTile => 'Credits usage';

  @override
  String get profileCreditsUsageSubtitle =>
      'View AI credits consumption from your account';

  @override
  String get profileSectionPreferences => 'Preferences';

  @override
  String get profileSignOutConfirmTitle => 'Sign out?';

  @override
  String get profileSignOutConfirmMessage =>
      'You will need to sign in again to sync and use AI features.';

  @override
  String get profileSubscriptionTile => 'Subscription';

  @override
  String get profileSubscriptionSubtitle => 'View your plan and upgrade to Pro';

  @override
  String get subscriptionTitle => 'Subscription';

  @override
  String get subscriptionErrorLoading => 'Failed to load subscription status';

  @override
  String get subscriptionCurrentPlan => 'Current plan';

  @override
  String get subscriptionActive => 'Active';

  @override
  String get subscriptionInactive => 'Inactive';

  @override
  String get subscriptionNeverExpires => 'Never expires';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count credits';
  }

  @override
  String get subscriptionTierFreeName => 'Free';

  @override
  String get subscriptionTierFreeDescription => 'Perfect for light usage';

  @override
  String get subscriptionTierFreePrice => 'Free';

  @override
  String get subscriptionTierLiteName => 'Lite';

  @override
  String get subscriptionTierLiteDescription => 'For daily learners';

  @override
  String get subscriptionTierProName => 'Pro';

  @override
  String get subscriptionTierProDescription => 'For serious learners';

  @override
  String get subscriptionFeatureTranslation => 'Translation';

  @override
  String get subscriptionFeatureSmartTranslation => 'Smart translation';

  @override
  String get subscriptionFeatureDictionary => 'Dictionary';

  @override
  String get subscriptionFeatureAsr => 'Speech recognition';

  @override
  String get subscriptionFeatureTts => 'Speech synthesis';

  @override
  String get subscriptionFeatureAssessment => 'Pronunciation assessment';

  @override
  String get subscriptionFeaturePaidFlashcards =>
      'Download vocabulary flashcards';

  @override
  String get subscriptionFeaturePaidMoreComing => 'More features coming';

  @override
  String get subscriptionUpgrade => 'Upgrade to Pro';

  @override
  String get subscriptionUpgradeShort => 'Upgrade';

  @override
  String get subscriptionExtend => 'Extend subscription';

  @override
  String get subscriptionPurchaseDuration => 'Duration';

  @override
  String get subscriptionPurchaseOneMonth => '1 month';

  @override
  String get subscriptionPurchaseOneSeason => '1 season';

  @override
  String get subscriptionPurchaseOneYear => '1 year';

  @override
  String get subscriptionPurchaseCustomDuration => 'Custom';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => 'Number of months';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper =>
      'Enter between 1 and 12 months';

  @override
  String get subscriptionPurchasePaymentMethod => 'Payment method';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => 'Cryptocurrency';

  @override
  String get subscriptionPaymentMethodCard => 'Card';

  @override
  String get subscriptionPaymentMethodWechat => 'WeChat';

  @override
  String get subscriptionPaymentMethodAlipay => 'Alipay';

  @override
  String get subscriptionPaymentMethodGooglePay => 'Google Pay';

  @override
  String get subscriptionPaymentMethodUsdt => 'USDT';

  @override
  String get subscriptionPaymentMethodUsdc => 'USDC';

  @override
  String get subscriptionPaymentMethodBtc => 'BTC';

  @override
  String get subscriptionPaymentMethodEth => 'ETH';

  @override
  String get subscriptionPaymentMethodDoge => 'Doge';

  @override
  String get subscriptionPaymentMethodAndMore => 'and more';

  @override
  String get subscriptionTotalPriceLabel => 'Total';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => 'Continue to payment';

  @override
  String get subscriptionRedirectingToPayment => 'Redirecting to payment…';

  @override
  String get subscriptionPaymentUrlMissing => 'Payment URL not available';

  @override
  String get subscriptionPaymentLaunchFailed => 'Could not open payment page';

  @override
  String get subscriptionPurchaseFailed => 'Purchase failed';

  @override
  String get subscriptionMobilePurchaseTitle => 'Mobile purchase coming soon';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'In-app purchase on iOS and Android is not available yet. If you already have Pro from the web or desktop app, your status appears above.';

  @override
  String get subscriptionUpgradedToPro => 'You\'re now Pro — enjoy!';

  @override
  String get subscriptionVerifyingUpgrade => 'Verifying your upgrade…';

  @override
  String get subscriptionVerifyTimeout =>
      'Couldn\'t confirm your upgrade yet — we\'ll keep checking in the background.';

  @override
  String get creditsUsageTitle => 'Credits usage';

  @override
  String get creditsUsageStartDate => 'Start date';

  @override
  String get creditsUsageEndDate => 'End date';

  @override
  String get creditsUsageServiceType => 'Service';

  @override
  String get creditsUsageClearFilters => 'Clear filters';

  @override
  String get creditsUsageError => 'Could not load usage';

  @override
  String get creditsUsageErrorDescription =>
      'Check your network connection and try again.';

  @override
  String get creditsUsageNoRecords => 'No records';

  @override
  String get creditsUsageNoRecordsWithFilters =>
      'Try changing or clearing filters.';

  @override
  String get creditsUsageNoRecordsDescription =>
      'Usage will appear here after you use AI features while signed in.';

  @override
  String get creditsUsageTableDate => 'Date';

  @override
  String get creditsUsageTableTime => 'Time';

  @override
  String get creditsUsageTableService => 'Service';

  @override
  String get creditsUsageTableTier => 'Tier';

  @override
  String get creditsUsageTableRequired => 'Required';

  @override
  String get creditsUsageTableUsedBefore => 'Used before';

  @override
  String get creditsUsageTableUsedAfter => 'Used after';

  @override
  String get creditsUsageTableStatus => 'Status';

  @override
  String get creditsUsageAllowed => 'Allowed';

  @override
  String get creditsUsageDenied => 'Denied';

  @override
  String creditsUsagePageInfo(int page) {
    return 'Page $page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '$count shown';
  }

  @override
  String get creditsUsagePrevious => 'Previous';

  @override
  String get creditsUsageNext => 'Next';

  @override
  String get creditsServiceTypeAll => 'All';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => 'Translation';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => 'Assessment';

  @override
  String get settingsSectionSyncHint =>
      'Upload queue, offline state, and manual sync';

  @override
  String get hotkeysSectionKeyboardHint => 'Reference and customize shortcuts';

  @override
  String get settingsSectionDeveloperHint => 'Diagnostics and internal tooling';

  @override
  String get settingsSectionSync => 'Cloud sync';

  @override
  String get syncSettingsTileTitle => 'Sync status';

  @override
  String get syncSettingsTileSubtitleSignedOut =>
      'Sign in to sync library and recordings';

  @override
  String get syncSettingsTileSubtitleUpToDate => 'Up to date';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable waiting · $failed failed';
  }

  @override
  String get syncScreenTitle => 'Sync status';

  @override
  String get syncScreenLastSyncLabel => 'Last successful sync';

  @override
  String get syncScreenLastSyncNever => 'Never';

  @override
  String get syncScreenStatRetryable => 'Waiting to upload';

  @override
  String get syncScreenStatFailed => 'Failed permanently';

  @override
  String get syncScreenSyncNow => 'Sync now';

  @override
  String get syncScreenRetryFailed => 'Retry failed items';

  @override
  String get syncScreenRepullVocabulary => 'Re-pull vocabulary';

  @override
  String get syncScreenSignedOutBody =>
      'Sign in with your Enjoy account to sync metadata across devices.';

  @override
  String get syncScreenGoSignIn => 'Sign in';

  @override
  String get cloudScreenTitle => 'Cloud';

  @override
  String get cloudSignedOutBody =>
      'Sign in to browse media saved to your Enjoy account.';

  @override
  String get cloudAddedToLibrary => 'Added to your local library.';

  @override
  String get cloudRefreshTooltip => 'Refresh this tab';

  @override
  String get cloudAddToLibraryTooltip => 'Add to library';

  @override
  String get cloudEmptyAudioTitle => 'No cloud audio yet';

  @override
  String get cloudEmptyAudioSubtitle =>
      'Items you save while signed in will appear here.';

  @override
  String get cloudEmptyVideoTitle => 'No cloud video yet';

  @override
  String get cloudEmptyVideoSubtitle =>
      'Items you save while signed in will appear here.';

  @override
  String get cloudSortLabel => 'Sort';

  @override
  String cloudSortValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get cloudSortNewestFirst => 'Newest first';

  @override
  String get cloudSortOldestFirst => 'Oldest first';

  @override
  String get cloudSortTitleAsc => 'Title (A–Z)';

  @override
  String get cloudSortTitleDesc => 'Title (Z–A)';

  @override
  String get syncSnackSuccess => 'Sync finished successfully.';

  @override
  String syncSnackIssues(int synced, int failed) {
    return 'Sync finished: $synced succeeded, $failed failed.';
  }

  @override
  String get syncQueueDetails => 'Queue details';

  @override
  String get syncQueueEmpty => 'Nothing in the queue.';

  @override
  String get settingsApiBaseUrl => 'API base URL';

  @override
  String get settingsApiBaseUrlHint => 'Example: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'Save API URL';

  @override
  String get settingsApiBaseUrlSaved => 'Saved';

  @override
  String get settingsAiApiBaseUrl => 'AI API base URL';

  @override
  String get settingsAiApiBaseUrlHint => 'Example: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'Save AI API URL';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'Use API URL';

  @override
  String get settingsAiApiBaseUrlCleared =>
      'AI API now follows the main API URL.';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tier plan';
  }

  @override
  String get settingsAccountSignIn => 'Sign in';

  @override
  String get errorNetwork => 'Network error';

  @override
  String get communityActivity => 'Community Activity';

  @override
  String get communityToday => 'Community today';

  @override
  String get homeRecordingsToday => 'Recordings';

  @override
  String get homePracticeTime => 'Practice time';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people learning',
      one: '$count person learning',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => 'No active users';

  @override
  String get homeTodaysGoal => 'Today\'s Goal';

  @override
  String get homeMinutes => 'min';

  @override
  String get homeGoalCompleted => 'Goal completed! Great job!';

  @override
  String get homeGoalAlmostThere => 'Almost there! Keep going!';

  @override
  String get homeGoalHalfway => 'Halfway there! You can do it!';

  @override
  String get homeGoalGoodStart => 'Good start! Keep practicing!';

  @override
  String get homeGoalJustStarted => 'Just started! Every minute counts!';

  @override
  String get homeGoalStartNow => 'Start your practice now!';

  @override
  String get mediaLocateTitle => 'Locate media file';

  @override
  String get mediaLocateBody =>
      'This item was added on another device. Choose the same file on this computer. We verify it matches your library using a secure fingerprint.';

  @override
  String get mediaLocateChooseFile => 'Choose file';

  @override
  String get mediaLocateHashMismatch =>
      'That file does not match this item. Make sure you selected the correct file.';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return 'Expected size: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => 'Expected size: unknown';

  @override
  String get libraryDeleteMediaTitle => 'Delete from library?';

  @override
  String libraryDeleteMediaMessage(String title) {
    return 'Remove \"$title\" from this device. This cannot be undone.';
  }

  @override
  String get libraryDeleteMediaTooltip => 'Delete from library';

  @override
  String get libraryMediaDeleted => 'Removed from library.';

  @override
  String get cloudSyncBadgeSynced => 'Synced to cloud';

  @override
  String get cloudSyncBadgePending => 'Pending sync';

  @override
  String get cloudSyncBadgeLocalOnly => 'Local only';

  @override
  String get settingsSectionDeveloper => 'Developer';

  @override
  String get settingsAiPlaygroundTileTitle => 'AI playground';

  @override
  String get settingsAiPlaygroundTileSubtitle =>
      'Exercise ASR, chat, translation, and dictionary APIs';

  @override
  String get aiPlaygroundTitle => 'AI playground';

  @override
  String get aiPlaygroundIntro =>
      'Exercise AI modalities using Enjoy cloud or your BYOK credentials from Settings → AI providers. Translation and dictionary follow the LLM provider.';

  @override
  String get aiPlaygroundActiveProviders => 'Active providers';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => 'Pick audio file';

  @override
  String get aiPlaygroundTranscribe => 'Transcribe';

  @override
  String get aiPlaygroundChatSystem => 'System (optional)';

  @override
  String get aiPlaygroundChatUser => 'User message';

  @override
  String get aiPlaygroundSendChat => 'Send chat';

  @override
  String get aiPlaygroundTranslateSource => 'Source language';

  @override
  String get aiPlaygroundTranslateTarget => 'Target language';

  @override
  String get aiPlaygroundTranslateText => 'Text to translate';

  @override
  String get aiPlaygroundTranslate => 'Translate';

  @override
  String get aiPlaygroundDictWord => 'Word';

  @override
  String get aiPlaygroundDictSource => 'Source language';

  @override
  String get aiPlaygroundDictTarget => 'Target language';

  @override
  String get aiPlaygroundDictLookup => 'Dictionary lookup';

  @override
  String get aiPlaygroundAssessmentReference =>
      'Reference text (what you spoke)';

  @override
  String get aiPlaygroundAssessmentLanguage => 'Language (e.g. en, en-US)';

  @override
  String get aiPlaygroundAssess => 'Run pronunciation assessment';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS is not wired yet; configure TTS BYOK under AI providers for synthesis. Assessment uses the provider shown above.';

  @override
  String get aiPlaygroundOutput => 'Output';

  @override
  String get aiPlaygroundClearOutput => 'Clear output';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => 'Chat';

  @override
  String get aiPlaygroundSectionTranslation => 'Translation';

  @override
  String get aiPlaygroundSectionDictionary => 'Dictionary';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / Assessment';

  @override
  String get youtubePasteFromClipboard => 'Paste';

  @override
  String get settingsAuthLoadFailed =>
      'We couldn\'t refresh your account. Check your connection and try again.';

  @override
  String get settingsAppearanceTheme => 'Theme';

  @override
  String get settingsAppearanceThemeSystem => 'System';

  @override
  String get settingsAppearanceThemeLight => 'Light';

  @override
  String get settingsAppearanceThemeDark => 'Dark';

  @override
  String get settingsAppearanceDisplayLanguage => 'Display language';

  @override
  String get settingsAppearanceLearningLanguage => 'Learning language';

  @override
  String get settingsAppearanceNativeLanguage => 'Native language';

  @override
  String get settingsLanguageSubtitleSignedIn =>
      'Also updates your Enjoy profile when online.';

  @override
  String get settingsLanguageSubtitleDeviceOnly =>
      'Stored on this device until you sign in.';

  @override
  String get settingsNativeLanguageGateSubtitle =>
      'Only one native language is available for your learning language.';

  @override
  String get settingsLanguageOptionEnUs => 'English (US)';

  @override
  String get settingsLanguageOptionEnGb => 'English (UK)';

  @override
  String get settingsLanguageOptionJaJp => 'Japanese';

  @override
  String get settingsLanguageOptionKoKr => 'Korean';

  @override
  String get settingsLanguageOptionEsEs => 'Spanish (Spain)';

  @override
  String get settingsLanguageOptionEsMx => 'Spanish (Mexico)';

  @override
  String get settingsLanguageOptionFrFr => 'French (France)';

  @override
  String get settingsLanguageOptionFrCa => 'French (Canada)';

  @override
  String get settingsLanguageOptionZhCn => 'Chinese (Simplified)';

  @override
  String get settingsLanguageOptionArEg => 'Arabic (Egypt)';

  @override
  String get settingsLanguageOptionArSa => 'Arabic (Saudi Arabia)';

  @override
  String get settingsLanguageOptionNbNo => 'Norwegian (Bokmål)';

  @override
  String get settingsLearningLanguageSubtitle =>
      'Default for Discover and import suggestions.';

  @override
  String get settingsLanguagePickerTitleLearning => 'Learning language';

  @override
  String get mediaLanguageUnknown => 'Unknown';

  @override
  String get mediaLanguagePickerTitle => 'Content language';

  @override
  String get mediaEditLanguage => 'Edit language';

  @override
  String get mediaSetLanguageAction => 'Set language';

  @override
  String get mediaLanguageUpdated => 'Language updated.';

  @override
  String get mediaLanguageUpdateFailed => 'Could not update language.';

  @override
  String get mediaEditDetails => 'Edit details';

  @override
  String get mediaDetailsTitleLabel => 'Title';

  @override
  String get mediaDetailsSave => 'Save';

  @override
  String get mediaDetailsUpdated => 'Details updated.';

  @override
  String get mediaDetailsUpdateFailed => 'Could not update details.';

  @override
  String get mediaDetailsMissing => 'This item is no longer in your library.';

  @override
  String get assessmentUnavailableLanguage =>
      'Pronunciation assessment is not available for this language.';

  @override
  String get discoverLanguageFilterAll => 'All languages';

  @override
  String get discoverLanguageFilterLabel => 'Your language';

  @override
  String get discoverAddShort => 'Add';

  @override
  String get discoverSubscribeInvalidUrl =>
      'Enter a valid YouTube channel URL, playlist URL, or @handle.';

  @override
  String discoverUnsubscribeConfirmMessage(String name) {
    return 'Stop following $name? Videos you already added to your library will stay.';
  }

  @override
  String get settingsLanguagePickerTitleDisplay => 'Display language';

  @override
  String get settingsLanguagePickerTitleNative => 'Native language';

  @override
  String get settingsKeyboardOpenCheatsheet => 'Open shortcuts cheatsheet';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle =>
      'Browse and customize every shortcut';

  @override
  String get settingsKeyboardCustomizeTitle => 'Customize shortcuts';

  @override
  String get hotkeysHelpSearchHint => 'Search shortcuts';

  @override
  String get hotkeysHelpEmpty => 'No matching shortcuts';

  @override
  String get hotkeysHelpCustomize => 'Customize shortcuts';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return 'Tap a row to change. Press $key anytime.';
  }

  @override
  String get hotkeysFilterHint => 'Filter shortcuts';

  @override
  String get hotkeysResetTooltip => 'Reset this shortcut';

  @override
  String get hotkeysEditTooltip => 'Change shortcut';

  @override
  String get settingsAboutMadeWithCare =>
      'Made with care for language learners.';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => 'Open source';

  @override
  String get settingsAboutOpenSourceSubtitle => 'View source code on GitHub';

  @override
  String get settingsAboutContactTitle => 'Contact the developer';

  @override
  String get settingsAboutContactSubtitle =>
      'Send feedback or report a bug directly';

  @override
  String get settingsAboutContactEmailLabel => 'Email';

  @override
  String get settingsAboutContactWeChatLabel => 'WeChat';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail => 'Email copied to clipboard';

  @override
  String get settingsAboutContactCopiedWeChat =>
      'WeChat ID copied to clipboard';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID copied to clipboard';

  @override
  String get settingsDiagnosticsLoggingTitle => 'Diagnostic logging';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'Record extra detail for YouTube, sync, and sign-in issues';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      'Logs stay on this device until you export them. Tokens and cookies are redacted.';

  @override
  String get settingsDiagnosticsExportTitle => 'Export diagnostic report';

  @override
  String get settingsDiagnosticsExportSubtitle =>
      'Save a zip of recent logs for support';

  @override
  String get settingsDiagnosticsExportSuccess => 'Diagnostic report saved.';

  @override
  String get settingsDiagnosticsExportError =>
      'Could not export diagnostic report.';

  @override
  String get settingsCheckForUpdatesTitle => 'Check for updates';

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'See if a newer direct-download build is available';

  @override
  String get updateAvailableTitle => 'Update available';

  @override
  String get updateAvailableBadgeSemantics => 'Update available';

  @override
  String get updateMandatoryTitle => 'Update required';

  @override
  String updateVersionLine(String current, String latest) {
    return 'Installed $current → $latest';
  }

  @override
  String get updateNow => 'Update now';

  @override
  String get updateLater => 'Later';

  @override
  String get updateDismiss => 'Dismiss';

  @override
  String get updateCancel => 'Cancel';

  @override
  String get updateRetry => 'Retry';

  @override
  String get updatePreparing => 'Preparing download…';

  @override
  String updateDownloading(int percent) {
    return 'Downloading update… $percent%';
  }

  @override
  String get updateDownloadingStatus => 'Downloading update…';

  @override
  String get updateVerifying => 'Verifying download…';

  @override
  String get updateOpeningInstaller => 'Opening installer…';

  @override
  String get updateErrorDownload =>
      'Download failed. Check your connection and try again.';

  @override
  String get updateErrorChecksum =>
      'The download was corrupted. Please try again.';

  @override
  String get updateErrorPermission =>
      'Install permission was denied. Allow installs from this app in system settings, then retry.';

  @override
  String get updateErrorAlreadyRunning =>
      'An update download is already in progress.';

  @override
  String get updateErrorInstallation =>
      'Could not open the installer. Please try again.';

  @override
  String get updateErrorGeneric => 'Update failed. Please try again.';

  @override
  String get updateUpToDate => 'You\'re on the latest version.';

  @override
  String get updateCheckOffline =>
      'Could not check for updates. Check your connection.';

  @override
  String get updateStoreChannelHint =>
      'This build is from TestFlight or the Play Store — updates are handled by the store.';

  @override
  String get lookupSheetTitle => 'Look up';

  @override
  String get lookupSectionTranslation => 'Translation';

  @override
  String get lookupSectionContextualTranslation => 'Contextual translation';

  @override
  String get lookupSectionDictionary => 'Definition';

  @override
  String get lookupErrorRetry => 'Retry';

  @override
  String get lookupEmpty => 'No result.';

  @override
  String get lookupLemma => 'Lemma';

  @override
  String get lookupClose => 'Close';

  @override
  String get lookupCopy => 'Copy';

  @override
  String get lookupCopySuccess => 'Copied to clipboard';

  @override
  String get lookupTapToExpand => 'Expand to load';

  @override
  String get lookupSourceLanguage => 'Source language';

  @override
  String get lookupTargetLanguage => 'Target language';

  @override
  String get lookupSwapLanguages => 'Swap languages';

  @override
  String get lookupPickSourceTitle => 'Choose source language';

  @override
  String get lookupPickTargetTitle => 'Choose target language';

  @override
  String get lookupRefresh => 'Refresh';

  @override
  String get lookupCloudRequiresSignIn =>
      'Sign in under Settings to use cloud dictionary, translation, and contextual translation.';

  @override
  String get lookupSourceResetToLearning =>
      'Source language reset to learning default';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '$n left today';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return 'Almost out — $n left today';
  }

  @override
  String get vocabularyAddToVocabulary => 'Add to Vocabulary';

  @override
  String get vocabularyAddContext => 'Add Context';

  @override
  String get vocabularyAlreadyInVocabulary => 'Already in Vocabulary';

  @override
  String get vocabularyAdding => 'Adding…';

  @override
  String get vocabularyAddWord => 'Add word';

  @override
  String get vocabularyAddWordDescription =>
      'Add a word to review it later — no context needed.';

  @override
  String get vocabularyAddWordPlaceholder => 'Type a word…';

  @override
  String get vocabularyWordAdded => 'Word added';

  @override
  String get vocabularyAddWordFailed => 'Could not add the word.';

  @override
  String get vocabularyRemoving => 'Removing…';

  @override
  String get vocabularyConfirmDeleteTitle => 'Remove from vocabulary?';

  @override
  String get vocabularyConfirmDeleteBody =>
      'This deletes the word and all of its contexts.';

  @override
  String get vocabularyCancel => 'Cancel';

  @override
  String get vocabularyDelete => 'Delete';

  @override
  String get vocabularyTitle => 'Vocabulary';

  @override
  String get vocabularyProfileEntry => 'Vocabulary';

  @override
  String get vocabularyProfileEntryHint => 'Review saved words and flashcards';

  @override
  String get vocabularyReview => 'Review';

  @override
  String get vocabularyAllWords => 'All Words';

  @override
  String get vocabularyStatusNew => 'New';

  @override
  String get vocabularyStatusLearning => 'Learning';

  @override
  String get vocabularyStatusReviewing => 'Reviewing';

  @override
  String get vocabularyStatusMastered => 'Mastered';

  @override
  String get vocabularyNoWords => 'No words yet';

  @override
  String get vocabularyNoWordsDescription =>
      'Type a word to add it yourself, or select text in a transcript to save it with its context.';

  @override
  String get vocabularyNoDueItems => 'Nothing due right now';

  @override
  String get vocabularyNoDueItemsDescription =>
      'You can still start a custom review of all words, by status, language, or a random set.';

  @override
  String get vocabularyNoMatches => 'No matching words';

  @override
  String get vocabularyNoMatchesDescription =>
      'Try a different search or clear the status and language filters.';

  @override
  String get vocabularyCustomReview => 'Custom review';

  @override
  String get vocabularySelectReviewItems => 'Choose what to review';

  @override
  String get vocabularyReviewDueItems => 'Due items';

  @override
  String get vocabularyReviewDueHint => 'Words scheduled for today or earlier';

  @override
  String get vocabularyReviewAll => 'All words';

  @override
  String get vocabularyReviewAllHint => 'Review every word in your book';

  @override
  String get vocabularyReviewByStatus => 'By status';

  @override
  String get vocabularyReviewByStatusHint =>
      'Focus on new, learning, reviewing, or mastered';

  @override
  String get vocabularyReviewByLanguage => 'By language';

  @override
  String get vocabularyReviewByLanguageHint =>
      'Limit the session to one source language';

  @override
  String get vocabularyReviewRandom => 'Random';

  @override
  String get vocabularyReviewRandomHint =>
      'Shuffle and take a short practice set';

  @override
  String get vocabularyNumberOfWords => 'Number of words';

  @override
  String vocabularyQueueCount(int count) {
    return '$count words';
  }

  @override
  String get vocabularyStartReview => 'Start review';

  @override
  String get vocabularyEmptyQueue => 'No words match this selection.';

  @override
  String get vocabularyExitReview => 'Exit review';

  @override
  String get vocabularyDontKnow => 'Don\'t Know';

  @override
  String get vocabularyKnow => 'Know';

  @override
  String get vocabularyKnowWell => 'Know Well';

  @override
  String get vocabularySkip => 'Skip';

  @override
  String get vocabularyUndo => 'Undo';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get vocabularyReviewComplete => 'Review complete';

  @override
  String get vocabularyReviewCompleteDescription =>
      'Nice work. Your ratings are saved.';

  @override
  String get vocabularyDone => 'Done';

  @override
  String get vocabularySearchPlaceholder => 'Search words';

  @override
  String get vocabularyFilterStatus => 'Status';

  @override
  String get vocabularyFilterLanguage => 'Language';

  @override
  String get vocabularyFilterAll => 'All';

  @override
  String get vocabularyContext => 'Context';

  @override
  String get vocabularyDictionary => 'Dictionary';

  @override
  String get vocabularyNoContextAvailable => 'No context available';

  @override
  String get vocabularyAddSentence => 'Add sentence (optional)';

  @override
  String get vocabularySentenceAdded => 'Sentence added';

  @override
  String get vocabularyManualSource => 'Added manually';

  @override
  String get vocabularyDictionaryLoading => 'Looking up definition…';

  @override
  String get vocabularyDictionaryNotAvailable =>
      'No definition found for this word.';

  @override
  String get vocabularyOverdue => 'Overdue';

  @override
  String get vocabularyToday => 'Today';

  @override
  String get vocabularyTomorrow => 'Tomorrow';

  @override
  String vocabularyInDays(int days) {
    return 'In $days days';
  }

  @override
  String get vocabularyFlipHint => 'Tap to flip';

  @override
  String get vocabularyPronounce => 'Pronounce';

  @override
  String get vocabularyFlipHintShortcuts => 'Space to flip · 1 / 2 / 3 to rate';

  @override
  String get vocabularyPlaySegment => 'Play segment';

  @override
  String get vocabularyOpenInPlayer => 'Open in player';

  @override
  String get vocabularyOpenInPlayerDescription =>
      'Opening the player will end this review session. Your ratings so far are saved.';

  @override
  String get vocabularyEchoReading => 'Echo reading';

  @override
  String get vocabularyPracticeDismiss => 'Close practice';

  @override
  String get vocabularyPracticePause => 'Pause';

  @override
  String get vocabularyPreviousContext => 'Previous context';

  @override
  String get vocabularyNextContext => 'Next context';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$current of $total';
  }

  @override
  String get vocabularyContextualTranslation => 'Contextual translation';

  @override
  String get vocabularyFetchDictionary => 'Look up dictionary';

  @override
  String get vocabularyFetchContextual => 'Translate context';

  @override
  String get vocabularyFetching => 'Loading…';

  @override
  String get vocabularyAiFetchFailed =>
      'Could not load. Try again when online.';

  @override
  String get vocabularyMediaUnavailable =>
      'Media actions unavailable for this context';

  @override
  String get vocabularyMediaPlayFailed => 'Could not play this segment';

  @override
  String get vocabularyMediaOpenFailed => 'Could not open this media';

  @override
  String get vocabularyConfirmContinue => 'Continue';

  @override
  String get vocabularyUnknownSource => 'Unknown source';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$start · ${duration}s';
  }

  @override
  String get vocabularyExportToAnki => 'Export to Anki';

  @override
  String get vocabularyExportDialogTitle => 'Export to Anki';

  @override
  String get vocabularyExport => 'Export';

  @override
  String get vocabularyNoItemsToExport => 'No items to export';

  @override
  String get vocabularyProRequired => 'Pro required';

  @override
  String get vocabularyProRequiredDescription =>
      'Anki export is available on Enjoy Pro. Upgrade to export your vocabulary as Anki CSV cards.';

  @override
  String get vocabularyUpgradeToPro => 'Upgrade to Pro';

  @override
  String get vocabularyExportSuccess => 'Vocabulary exported.';

  @override
  String get vocabularyExportError => 'Could not export vocabulary.';

  @override
  String get vocabularyExportCancelled => 'Export cancelled.';

  @override
  String get vocabularyExportSparseCacheHint =>
      'Card backs are richer when dictionary and contextual translations were saved during review.';

  @override
  String get vocabularyExportProgress => 'Exporting…';

  @override
  String get authRequiredCloudFeaturesTitle => 'Account required';

  @override
  String get practicePosterShareTooltip => 'Share practice poster';

  @override
  String get practicePosterPreviewTitle => 'Share your practice';

  @override
  String get practicePosterTagline => 'Shadow reading';

  @override
  String get practicePosterStatTakes => 'Takes';

  @override
  String get practicePosterStatSentences => 'Sentences';

  @override
  String get practicePosterStatSpoken => 'Spoken';

  @override
  String get practicePosterQrHint =>
      'Scan to download Enjoy Player\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => 'Share poster';

  @override
  String get practicePosterShareLabel => 'Share';

  @override
  String get practicePosterShareSuccess => 'Poster shared.';

  @override
  String get practicePosterSaveSuccess => 'Poster saved.';

  @override
  String get practicePosterExportError => 'Could not share practice poster.';

  @override
  String get practicePosterLoadError =>
      'Could not load practice data for this video.';

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String notFoundSubtitle(String uri) {
    return 'We couldn\'t find $uri.';
  }

  @override
  String get notFoundBackHome => 'Back to home';

  @override
  String get recoveryTitle => 'Local data needs attention';

  @override
  String get recoverySubtitle =>
      'Enjoy Player could not open its local database. The most common cause is a partial update. Your data is still on disk; you can copy the error before continuing.';

  @override
  String get recoveryOpenLogs => 'Open logs folder';

  @override
  String get recoveryOpenLogsError => 'Could not open the logs folder.';

  @override
  String get recoveryCopyError => 'Copy error';

  @override
  String get recoveryCopiedToClipboard => 'Error details copied to clipboard.';

  @override
  String get recoveryCopyErrorFailed =>
      'Could not copy error details to clipboard.';

  @override
  String get recoveryResetLibrary => 'Reset local library';

  @override
  String get recoveryResetLibrarySubtitle =>
      'Wipe the local database and start fresh. Your cloud library is not affected. A backup of the current state is written to the application support directory before the wipe.';

  @override
  String get recoveryResetLibraryConfirmTitle => 'Reset local library?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      'This permanently deletes your local library, recordings, transcripts, and sync queue. The cloud library (if signed in) is preserved. A backup is written to the application support directory first.';

  @override
  String get recoveryResetLibraryConfirmAction => 'Reset everything';

  @override
  String get recoveryResetLibraryBackupError =>
      'Backup failed — the local database was not wiped. The error has been logged.';

  @override
  String get recoveryResetLibrarySuccess =>
      'Local library reset. Reloading your data…';

  @override
  String get recoveryResetLibraryError => 'Could not reset the local library.';

  @override
  String get widgetErrorTitle => 'Something went wrong';

  @override
  String get widgetErrorSubtitle =>
      'This screen hit an unexpected error. You can copy the details below and try navigating elsewhere.';

  @override
  String get settingsSearchHint => 'Search settings';

  @override
  String get settingsSearchNoResultsTitle => 'No matching settings';

  @override
  String get settingsSearchNoResultsHint =>
      'Try a different word, or clear your search to browse everything.';

  @override
  String get settingsSearchClear => 'Clear search';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => 'Craft';

  @override
  String get craftTargetLanguageLabel => 'Learning language';

  @override
  String get craftPasteFromClipboard => 'Paste from clipboard';

  @override
  String get craftOfflineBanner =>
      'You\'re offline. Craft needs an internet connection.';

  @override
  String get craftSignInRequired => 'Sign in to use Craft';

  @override
  String get craftSignInCta => 'Sign in';

  @override
  String get craftFailureTts =>
      'We couldn\'t turn the text into audio. Check your TTS provider settings or try again.';

  @override
  String get craftFailureTranslate =>
      'We couldn\'t translate the text. Try again or switch to Speak directly.';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => 'Craft';

  @override
  String get craftCopiedToClipboard => 'Copied to clipboard';

  @override
  String get craftVoiceLabel => 'Voice';

  @override
  String get craftCaptureStop => 'Stop';

  @override
  String get craftCaptureCancel => 'Cancel';

  @override
  String get craftFailureAsr =>
      'We couldn\'t hear you clearly. Try recording again.';

  @override
  String get craftFailureEmptyTranscript =>
      'That was too short. Try speaking a bit longer.';

  @override
  String get errorGenericLoadFailed =>
      'Something went wrong. Please try again.';

  @override
  String get subscriptionAutoRenewMonthly => 'Monthly';

  @override
  String get subscriptionAutoRenewYearly => 'Yearly';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/month';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/year';
  }

  @override
  String get subscriptionAutoRenewOn => 'Auto-renew on';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return 'Billed via $provider';
  }

  @override
  String get subscriptionAutoRenewCancel => 'Cancel auto-renew';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => 'Cancel auto-renew?';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String tier, String date) {
    return 'You keep $tier until $date. You will not be charged again for this subscription.';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => 'Cancel auto-renew';

  @override
  String get subscriptionAutoRenewCancelKeep => 'Keep auto-renew';

  @override
  String subscriptionAutoRenewCancelSuccess(String tier, String date) {
    return 'Auto-renew canceled. $tier remains until $date.';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      'Could not cancel auto-renew. Try again.';

  @override
  String get subscriptionAutoRenewConflict =>
      'You already have an active auto-renew subscription.';

  @override
  String get subscriptionAutoRenewPlansUnavailable =>
      'Auto-renew plans are not available right now.';

  @override
  String get subscriptionProMemberTitle => 'You\'re on Pro';

  @override
  String subscriptionAutoRenewEndingSoon(String tier) {
    return 'Auto-renew is off — $tier continues until the date above';
  }

  @override
  String get creditsPackagesTitle => 'Credits packages';

  @override
  String get creditsPackagesSubtitle =>
      'One-time permanent credits — not a subscription';

  @override
  String get creditsPackageBuy => 'Buy credits';

  @override
  String get creditsPackageConfirmTitle => 'Buy credits package?';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return 'Pay $price for $credits permanent credits. This does not change your subscription.';
  }

  @override
  String get creditsPackageConfirmAction => 'Continue to payment';

  @override
  String get creditsPackageVerifying => 'Verifying your credits purchase…';

  @override
  String get creditsPackageVerifyTimeout =>
      'Couldn\'t confirm credits yet — pull to refresh or check again shortly.';

  @override
  String get creditsPackagePurchaseSuccess => 'Permanent credits updated.';

  @override
  String get creditsPackagePurchaseFailed => 'Credits package purchase failed';

  @override
  String creditsPermanentAvailable(String count) {
    return '$count permanent credits available';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI credits limit reached. Upgrade to Pro or buy a credits package to continue.';

  @override
  String get subscriptionViewPlansAndPackages => 'View plans & packages';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return 'This action needs $required credits, but only $remaining are left today.';
  }

  @override
  String creditsExhaustedResets(String time) {
    return 'Credits reset at $time.';
  }

  @override
  String get byokProviderBillingMessage =>
      'Your AI provider declined this request. Please check your provider\'s billing or plan.';

  @override
  String get pronouncePlay => 'Play pronunciation';

  @override
  String get pronounceStop => 'Stop pronunciation';

  @override
  String get pronounceLoading => 'Loading pronunciation…';

  @override
  String get pronounceUnavailableLanguage =>
      'Pronunciation unavailable for this language';

  @override
  String get pronounceTextTooLong => 'Text is too long to pronounce';

  @override
  String get pronounceFailed => 'Couldn\'t play pronunciation';

  @override
  String get pronounceSignInRequired => 'Sign in to hear pronunciation';

  @override
  String get assessmentPlayMyRecording => 'Play my recording';

  @override
  String get assessmentStopMyRecording => 'Stop my recording';

  @override
  String get assessmentRecordingUnavailable => 'Recording file is unavailable';

  @override
  String get assessmentPlayMyClip => 'Play my recording of this word';

  @override
  String get assessmentStopMyClip => 'Stop my recording of this word';

  @override
  String get assessmentClipUnavailable => 'No recording clip for this word';

  @override
  String get subscriptionTierCatalogDescription =>
      'Every tier includes core AI learning tools; paid plans expand daily credits and study exports.';

  @override
  String get subscriptionTierCatalogRecommended => 'Recommended';

  @override
  String get subscriptionTierCatalogChoosePro => 'Choose Pro';

  @override
  String get subscriptionTierCatalogExtendPro => 'Extend Pro';

  @override
  String get subscriptionTierCatalogChooseLite => 'Choose Lite';

  @override
  String get subscriptionTierCatalogExtendLite => 'Extend Lite';

  @override
  String get subscriptionTierCatalogNotSelected => 'Downgrade is not available';

  @override
  String get subscriptionUpgradedToLite => 'You\'re now Lite — enjoy!';

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return 'Save $percent%';
  }

  @override
  String get subscriptionTierCatalogPerMonth => 'month';

  @override
  String get subscriptionTierCatalogPerYear => 'year';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return 'Choose how to pay for $tier · $interval';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      'Auto-renew keeps your subscription active and renews automatically. Pay once buys a fixed prepaid period with no auto-renew.';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      'You already have an active auto-renew subscription. Cancel it to switch billing options.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => 'Auto-renew';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      'Recommended — renews automatically. Cancel anytime.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote =>
      'Billed via Stripe';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => 'Pay once';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      'No auto-renew. Pay for a fixed period up front.';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote =>
      'One-time payment';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta =>
      'Subscribe with auto-renew';

  @override
  String get subscriptionBalanceToCreditsTitle =>
      'Convert balance to permanent credits';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return 'Move your $usd legacy balance to ~$credits permanent credits on the credits page.';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      'Once you have a balance from prior deposits, convert it to permanent credits here.';

  @override
  String get subscriptionBalanceToCreditsCta => 'Convert to credits';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle =>
      'Balance transfer coming soon';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return 'You have $usd in legacy balance. The transfer-to-credits flow is rolling out to the desktop app in a future update. Until then, manage your balance on the web app.';
  }

  @override
  String get onboardingTipSkip => 'Skip';

  @override
  String get onboardingTipHomeImportTitle => 'Import media';

  @override
  String get onboardingTipHomeImportBody =>
      'Bring in a local file or YouTube video to practice with.';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody =>
      'Create practice audio from text when you do not have a video yet.';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => 'Add a transcript';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      'Extract subtitles from the file or import a subtitle file so you can practice line by line.';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => 'Fetch transcript';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      'Pull captions for this YouTube video from the cloud to unlock practice.';

  @override
  String get onboardingTipEchoTitle => 'Echo mode';

  @override
  String get onboardingTipEchoBody =>
      'Turn on Echo to shadow each line and practice speaking along with the audio.';

  @override
  String get onboardingTipRecordTitle => 'Record yourself';

  @override
  String get onboardingTipRecordBody =>
      'Record your voice on a line, then compare it with the original.';

  @override
  String get onboardingTipAssessTitle => 'Assess pronunciation';

  @override
  String get onboardingTipAssessBody =>
      'After you record, check pronunciation feedback for that take.';

  @override
  String get settingsResetProductTipsTitle => 'Reset product tips';

  @override
  String get settingsResetProductTipsSubtitle =>
      'Show Home and Player tips again as if you were new.';

  @override
  String get settingsResetProductTipsConfirmTitle => 'Reset product tips?';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'Tips for Craft, Import, transcripts, and practice will show again. Your library and account stay unchanged.';

  @override
  String get settingsResetProductTipsConfirmAction => 'Reset tips';

  @override
  String get settingsResetProductTipsDone => 'Product tips reset';

  @override
  String get settingsAnalyticsCaptureTitle => 'Usage analytics';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'Share anonymous usage data to help improve Enjoy. Never includes your media, transcripts, or notes.';

  @override
  String get transcriptEmptyFetchYoutube => 'Fetch transcript';

  @override
  String homeGoalOfMinutes(int minutes) {
    return 'of $minutes min';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal min · $left min to go';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal min';
  }

  @override
  String get homeContinueAction => 'Continue';

  @override
  String get homeOpenLibrary => 'Open library';

  @override
  String homeContinueLine(int line, int total) {
    return 'line $line of $total';
  }

  @override
  String get homeContinueEchoOn => 'Echo on';

  @override
  String get mediaRelativeToday => 'today';

  @override
  String get mediaRelativeYesterday => 'yesterday';

  @override
  String libraryTileAdded(String date) {
    return 'Added $date';
  }

  @override
  String get vocabularyOverline => 'Your word book';

  @override
  String vocabularyReviewDueAction(int count) {
    return 'Review $count due';
  }

  @override
  String get vocabularyDueToday => 'due today';

  @override
  String vocabularyDueEstimate(int minutes) {
    return 'Words scheduled for today or earlier · about $minutes min';
  }

  @override
  String get vocabularyByStatus => 'by status';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count words are waiting',
      one: '$count word is waiting',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      'Words scheduled for today or earlier. Space flips a card; 1, 2 and 3 rate it.';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => 'Fewer';

  @override
  String get vocabularyMore => 'More';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => 'On this device';

  @override
  String get libraryOverlineCloud => 'Saved to your Enjoy account';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches for “$query”',
      one: '1 match for “$query”',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => 'Synced from your account';

  @override
  String get profileCreditsToday => 'Credits today';

  @override
  String get profileCreditsUsageLink => 'Usage';

  @override
  String get profileCreditsResetsDaily => 'Resets daily';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return 'Resets daily · plus $count permanent credits';
  }

  @override
  String get profileCreditsRunningLow => 'Today\'s credits are almost used up';

  @override
  String get profilePracticeEmptyHint =>
      'Start your first echo session to fill these in';

  @override
  String get profileMinutesUnit => 'min';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count due';
  }

  @override
  String get discoverOverline => 'YouTube channels you follow';

  @override
  String get discoverRecentUploads => 'Recent uploads';

  @override
  String discoverUpdatedAgo(String age) {
    return 'Updated $age';
  }

  @override
  String discoverHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String discoverDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String get discoverJustNow => 'just now';

  @override
  String get discoverAddToLibraryAction => 'Add to library';

  @override
  String get discoverStripSubscribe => 'Subscribe';

  @override
  String get subscriptionSummaryCurrentPlan => 'Current plan';

  @override
  String get subscriptionSummaryStatus => 'Status';

  @override
  String get subscriptionSummaryExpiration => 'Expiration';

  @override
  String get subscriptionSummaryDailyCredits => 'Daily credits limit';

  @override
  String get subscriptionChoosePlan => 'Choose your plan';

  @override
  String get creditsUsageUtcDates => 'UTC dates';

  @override
  String get subscriptionPackagesLink => 'Credits packages';

  @override
  String get playerEchoShort => 'Echo';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return 'Line $line of $total';
  }

  @override
  String syncLastSyncToday(String time) {
    return 'Today, $time';
  }

  @override
  String get syncRowWaiting => 'Waiting';

  @override
  String get syncRowFailed => 'Failed';

  @override
  String syncRowRetries(int count) {
    return '$count attempts';
  }

  @override
  String get syncEntityRecording => 'Recording';

  @override
  String get syncEntityVocabulary => 'Vocabulary item';

  @override
  String get syncEntityVocabularyContext => 'Vocabulary context';

  @override
  String get syncEntityCraftEntry => 'Craft entry';

  @override
  String get syncEntityYoutubeTranscript => 'YouTube transcript';

  @override
  String get syncEntityYoutubeSubscription => 'Channel subscription';

  @override
  String get syncActionCreate => 'Create';

  @override
  String get syncActionUpdate => 'Update';

  @override
  String get syncActionDelete => 'Delete';

  @override
  String syncQueueShowingCount(String shown, String total) {
    return 'Showing $shown of $total';
  }

  @override
  String get syncOfflineNotice =>
      'Offline — pending changes stay queued and will sync automatically when you\'re back online.';

  @override
  String get syncRepullVocabularyConfirmMessage =>
      'Re-download your full vocabulary list from the cloud? Local changes already in the queue are kept.';

  @override
  String get syncQueueErrorDetailTitle => 'Sync error details';

  @override
  String get assessmentMarginOverline => 'Pronunciation';

  @override
  String get assessmentLevelExcellent => 'Excellent';

  @override
  String get assessmentLevelGood => 'Good';

  @override
  String get assessmentLevelFair => 'Fair';

  @override
  String get assessmentLevelPoor => 'Needs work';

  @override
  String get playerMore => 'More';

  @override
  String get playerMoreTranscriptSection => 'Transcript';

  @override
  String get playerMoreAddSubtitleFile => 'Add a subtitle file…';

  @override
  String get playerMoreUseEmbeddedSubtitles => 'Use embedded subtitles…';

  @override
  String get playerMoreCreateAiTranscript => 'Create an AI transcript…';

  @override
  String get playerMoreTranscribeAgain => 'Transcribe again…';

  @override
  String get playerMoreAddWordTimings => 'Add word timings & IPA';

  @override
  String get playerMoreAddIpa => 'Add pronunciation (IPA)';

  @override
  String get playerMoreRefreshFromCloud => 'Refresh from cloud';

  @override
  String get playerMoreEditTranscript => 'Edit transcript';

  @override
  String get transcriptEditorTitle => 'Edit transcript';

  @override
  String get transcriptEditorSave => 'Save';

  @override
  String get transcriptEditorSaved => 'Transcript updated';

  @override
  String get transcriptEditorSaveFailed =>
      'Couldn\'t save the transcript. Please try again.';

  @override
  String get transcriptEditorInvalidTiming =>
      'Start and duration must be times in seconds, like 1.25.';

  @override
  String get transcriptEditorEmpty => 'This media has no transcript to edit.';

  @override
  String get transcriptEditorNoCues => 'This transcript has no lines to edit.';

  @override
  String get transcriptEditorDiscardTitle => 'Discard unsaved edits?';

  @override
  String get transcriptEditorDiscardMessage =>
      'Your edits to this transcript have not been saved.';

  @override
  String get transcriptEditorDiscardConfirm => 'Discard';

  @override
  String transcriptEditorLineLabel(int index) {
    return 'Line $index';
  }

  @override
  String get transcriptEditorFieldStart => 'Start (seconds)';

  @override
  String get transcriptEditorFieldDuration => 'Duration (seconds)';

  @override
  String get playerMoreDownloadTranscript => 'Download transcript…';

  @override
  String get playerMoreMediaSection => 'Media';

  @override
  String get playerMoreEditDetails => 'Edit details';

  @override
  String get playerMoreExportLoopClip => 'Export the loop as a clip…';

  @override
  String get playerMoreExportLoopClipSuccess => 'Loop clip exported';

  @override
  String get playerMoreExportLoopClipFailed => 'Couldn\'t export the loop clip';

  @override
  String get playerMoreExportLoopClipFfmpegMissing =>
      'FFmpeg isn\'t available on this device';

  @override
  String get playerMoreKeyboardShortcuts => 'Keyboard shortcuts';

  @override
  String get subtitlesPanelTitle => 'Subtitles & display';

  @override
  String get subtitlesSectionSubtitles => 'Subtitles';

  @override
  String get subtitlesSectionDisplay => 'Display';

  @override
  String get transcriptTypefaceLabel => 'Transcript type';

  @override
  String get transcriptTypefaceBook => 'Book';

  @override
  String get transcriptTypefaceClean => 'Clean';

  @override
  String get subtitlesHighlightSpokenWord => 'Highlight the spoken word';

  @override
  String get subtitlesHighlightSpokenWordHint =>
      'Underline each word as it is said.';

  @override
  String get subtitlesIpaUnderWords => 'IPA under words';

  @override
  String get subtitlesIpaUnderWordsHint => 'Tap a word to hear it.';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      'Add word timings & IPA first (··· More).';

  @override
  String get subtitlesNeedsWordTimingsBelow =>
      'Add word timings & IPA first (below).';

  @override
  String get subtitlesManageFromMore =>
      'Add or replace the transcript from ··· More.';

  @override
  String get transcriptEnrichRunningOwned =>
      'Generating word timings and pronunciation';

  @override
  String get transcriptEnrichRunningYoutube => 'Generating pronunciation';

  @override
  String get playerDictateShort => 'Dictate';

  @override
  String get playerDictateHintHover =>
      'Dictate · listen, then hover a line to peek';

  @override
  String get playerDictateHintHold => 'Press and hold to show';

  @override
  String get playerDictateHintDismiss => 'Dismiss hint';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines practised',
      one: '1 line practised',
      zero: 'No lines practised yet',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return 'Looping line $line';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return 'Looping lines $start–$end';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '${seconds}s · + adds a line, − drops one';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return 'Recording · ${elapsed}s of ${total}s';
  }

  @override
  String playerDockDictatingLine(int line) {
    return 'Dictating line $line';
  }

  @override
  String get playerDockDictateHover => 'Hover a line to peek';

  @override
  String get playerDockDictateHold => 'Hold to show';

  @override
  String get playerRepeatOff => 'Repeat: off';

  @override
  String get playerRepeatItem => 'Repeat this item';

  @override
  String get playerRepeatLoop => 'Repeat the echo loop';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return 'Take $number';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count takes',
      one: '1 take',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => 'Not scored yet · click to score';

  @override
  String get takeNotScoredTap => 'Not scored yet · tap to score';

  @override
  String get takesMarginTitleClick => 'Your takes · click to play';

  @override
  String get takesMarginTitleTap => 'Your takes · tap to play';

  @override
  String get takesPitchOnLoop => 'Pitch contour on the loop';

  @override
  String lookupInThisAudio(String time) {
    return 'In this audio · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return 'In this video · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return 'Take $number · Assessment';
  }

  @override
  String get settingsSectionNetwork => 'Network';

  @override
  String get settingsNetworkProxyModeTitle => 'Proxy mode';

  @override
  String get settingsNetworkProxyModeSystem => 'System';

  @override
  String get settingsNetworkProxyModeManual => 'Manual';

  @override
  String get settingsNetworkProxyModeDirect => 'Direct';

  @override
  String get settingsNetworkProxyModeHint =>
      'System follows your OS proxy (Clash, sing-box and similar). Manual uses the address below. Direct bypasses every proxy.';

  @override
  String get settingsNetworkProxyUrlLabel => 'Proxy address';

  @override
  String get settingsNetworkProxyUrlHint =>
      '127.0.0.1:7890 or http://host:port';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'Enter an HTTP proxy as host:port. SOCKS proxies are not supported.';

  @override
  String get settingsNetworkProxySave => 'Save proxy';

  @override
  String get settingsNetworkProxySaved => 'Proxy settings saved.';

  @override
  String get settingsNetworkEffectiveTitle => 'Effective proxy';

  @override
  String get settingsNetworkEffectiveDirect => 'Direct (no proxy)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => 'Test connection';

  @override
  String get settingsNetworkTestRunning => 'Testing...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: reachable in $ms ms via $route';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: failed via $route ($error)';
  }

  @override
  String get playerDictationVoiceMode => 'Voice';

  @override
  String get playerDictationTextMode => 'Text';

  @override
  String get playerDictationVoiceHint =>
      'Listen and retell by voice. Tap Record when ready.';

  @override
  String get playerDictationVoiceHintHotkey =>
      'Listen and retell by voice. Tap Record or press R when ready.';

  @override
  String get playerDictationTextPlaceholder => 'Type what you hear...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '$typed of about $total words';
  }

  @override
  String get playerDictationCheckAnswer => 'Check answer';

  @override
  String get playerDictationCheckingVoice => 'Transcribing speech...';

  @override
  String get playerDictationTryAgain => 'Try again';

  @override
  String get playerDictationNextLine => 'Next line';

  @override
  String get playerDictationRetryTranscription => 'Retry transcription';

  @override
  String get playerDictationLegendCorrect => 'Correct';

  @override
  String get playerDictationLegendMissed => 'Missed';

  @override
  String get playerDictationLegendExtra => 'Extra';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count correct';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count missed';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count extra';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return 'Previous dictations ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '$accuracy% accuracy';
  }

  @override
  String get playerDictationRecordAgain => 'Record again';

  @override
  String get playerDictationHeaderListen => 'DICTATION — LISTEN & RETELL';

  @override
  String get playerDictationHeaderChecked => 'DICTATION — CHECKED';

  @override
  String get playerDictationNoSpeechDetected => 'No speech detected';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft runs natively on Enjoy Cloud (no custom API keys required).';

  @override
  String craftEchoToday(int count) {
    return 'Echo today ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return 'Daily Echo $current / $total';
  }

  @override
  String get craftDailyEchoNext => 'Next';

  @override
  String get craftVariantNatural => 'Natural';

  @override
  String get craftVariantConcise => 'Concise';

  @override
  String get craftVariantFormal => 'Formal';

  @override
  String get craftUpgradeDiffLabel => 'Upgraded from your phrasing';

  @override
  String craftChunkSaved(String phrase) {
    return 'Saved \"$phrase\" to Vocabulary';
  }

  @override
  String get craftChunkSaveHint => 'Tap to save to Vocabulary';

  @override
  String get craftInputPlaceholder => 'Type or hold mic to speak...';

  @override
  String get craftLongTextHint =>
      'Long text opens Draft Review so you can save to Library or extract key cards.';

  @override
  String get craftEmptyTitle => 'Turn everyday thoughts into native speech';

  @override
  String get craftEmptyChip1 =>
      'This schedule feels too tight, let\'s push it back two days.';

  @override
  String get craftEmptyChip2 =>
      'Thanks for looking into this so quickly — I really appreciate it.';

  @override
  String get craftEmptyChip3 =>
      'Could we grab a coffee and sync up for five minutes?';

  @override
  String get craftStreamingTranscribing => 'Transcribing speech...';

  @override
  String get craftStreamingRewriting => 'Crafting native expressions...';

  @override
  String get craftStreamingSynthesizing => 'Synthesizing audio...';

  @override
  String get craftEntryDeletedUndo => 'Entry deleted';

  @override
  String get craftUndoAction => 'Undo';

  @override
  String get craftEditSourceTitle => 'Edit & re-craft';

  @override
  String get craftVoicePickerTitle => 'Select voice';

  @override
  String get craftVoiceProLocked => 'Available with Enjoy Pro';

  @override
  String get craftMiniEchoTooltip => 'Mini-Echo practice';

  @override
  String get craftTodayLabel => 'Today';

  @override
  String get craftYesterdayLabel => 'Yesterday';

  @override
  String get craftSendAction => 'Send';

  @override
  String get craftDeleteAction => 'Delete';

  @override
  String get craftIpaToggleTooltip => 'Show IPA phonetics';

  @override
  String get craftLanguageAndVoiceTitle => 'Language & voice';

  @override
  String get craftHoldToTalk => 'Hold to talk';

  @override
  String get craftReleaseToSend => 'Release to send';

  @override
  String get craftSlideUpToCancel => 'Slide up to cancel';

  @override
  String get craftReleaseToCancel => 'Release to cancel';

  @override
  String get craftVoiceHoldHint => 'Hold to speak, release to send';

  @override
  String get craftClickToSpeak => 'Speak';

  @override
  String get craftOpenTextComposer => 'Type or paste text';

  @override
  String get craftComposerTitle => 'Write a thought';

  @override
  String get craftComposerShortHint =>
      'Short phrase · saves to Craft (Natural, Concise & Formal). Longer text goes to Library.';

  @override
  String get craftComposerExpand => 'Expand';

  @override
  String craftNotesToggleLabel(int count) {
    return 'Key notes · $count';
  }

  @override
  String get craftSaveChunkAction => 'Save';

  @override
  String get craftChunkSavedAction => 'Saved';

  @override
  String get craftSaveAllChunksAction => 'Save all phrases';

  @override
  String get craftCopyExpressionAction => 'Copy expression';

  @override
  String get craftMoreActionsTooltip => 'More actions';

  @override
  String get craftFullReportAction => 'Full report';

  @override
  String get craftTapRecordHint => 'Shadow';

  @override
  String get craftRecordingLabel => 'Recording…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => 'Acc';

  @override
  String get craftShortCompleteness => 'Comp';

  @override
  String get craftShortFluency => 'Flu';

  @override
  String get craftShortProsody => 'Pro';

  @override
  String get craftSaveToLibraryAction => 'Save to Library';

  @override
  String get craftSaveToLibrarySuccess => 'Saved to Library.';

  @override
  String get craftSaveToLibraryFailed => 'Could not save audio to Library.';

  @override
  String get craftDownloadAudioAction => 'Download audio';

  @override
  String get craftDownloadAudioSuccess => 'Audio downloaded.';

  @override
  String get craftDownloadAudioFailed => 'Could not download audio.';

  @override
  String get settingsLanguageSyncDialogTitle => 'Update related language?';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return 'Display language must match your native or learning language. Switching display language to $displayLanguage will also change your native language to $nativeLanguage.';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return 'Display language must match your native or learning language. Changing your native language to $nativeLanguage will also switch the display language to $displayLanguage.';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return 'Display language must match your native or learning language. Changing your learning language to $learningLanguage will also switch the display language to $displayLanguage.';
  }

  @override
  String get settingsLanguageSyncConfirmAction => 'Confirm';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count credits/day';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count credits/day ($multiplier× Free)';
  }

  @override
  String get subscriptionManageBilling => 'Manage billing';

  @override
  String subscriptionManageInStore(String store) {
    return 'Manage in $store';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return 'Billed through $store. Manage, change plans, or cancel your subscription in $store.';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return 'Enter between $min and $max months';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% bonus';
  }

  @override
  String get subscriptionRestorePurchases => 'Restore purchases';

  @override
  String get subscriptionRestorePurchasesSuccess => 'Purchases restored.';

  @override
  String get subscriptionRestorePurchasesEmpty =>
      'No previous purchases found to restore.';

  @override
  String get subscriptionManageSubscription => 'Manage subscription';

  @override
  String get subscriptionPrivacyPolicy => 'Privacy Policy';

  @override
  String get subscriptionTermsOfUse => 'Terms of Use';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      'Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in your store account settings.';

  @override
  String get subscriptionStoreConflictStripeActive =>
      'You have an active externally billed subscription. Manage or cancel it before subscribing through the store.';

  @override
  String get subscriptionStorePurchaseSuccess => 'Subscription updated.';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '$credits permanent credits added.';
  }

  @override
  String get creditsPackageTierStarter => 'Starter';

  @override
  String get creditsPackageTierStandard => 'Standard';

  @override
  String get creditsPackageTierPro => 'Pro Pack';

  @override
  String get authDeleteAccount => 'Delete account';

  @override
  String get authDeleteAccountHint =>
      'Permanently delete your account and cloud data';

  @override
  String get authDeleteAccountConfirmTitle => 'Delete account?';

  @override
  String get authDeleteAccountConfirmMessage =>
      'Your account and cloud data will be permanently deleted. This cannot be undone.';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      'Deleting your account does not cancel an App Store subscription. Cancel it in your Apple Account settings to avoid future charges.';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      'Deleting your account does not cancel a Google Play subscription. Cancel it in Google Play subscription settings to avoid future charges.';

  @override
  String get authDeleteAccountManageAppleSubscription =>
      'Manage App Store subscriptions';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'Manage Google Play subscriptions';

  @override
  String get authDeleteAccountConfirmAction => 'Delete permanently';

  @override
  String get authDeleteAccountSuccess => 'Account deleted';

  @override
  String get authDeleteAccountFailed =>
      'Could not delete your account. Please try again.';

  @override
  String get authDeleteAccountRateLimited =>
      'Too many attempts. Please try again later.';

  @override
  String get authDeleteAccountSessionExpired =>
      'Your session expired. Please sign in again.';

  @override
  String get authDeleteAccountSubscriptionLinkFailed =>
      'Could not open subscription settings.';

  @override
  String get subtitlesImportPreviewTitle => 'Preview bilingual subtitles';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cues',
      one: '1 cue',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit =>
      'Split into practice + translation';

  @override
  String get subtitlesImportSplitModeSingle => 'Keep as single track';

  @override
  String get subtitlesImportPrimaryLanguageLabel => 'Practice track language';

  @override
  String get subtitlesImportSecondaryLanguageLabel =>
      'Translation track language';

  @override
  String get subtitlesImportSwapTracks => 'Swap tracks';

  @override
  String get subtitlesImportPreviewPrimaryLabel => 'Practice';

  @override
  String get subtitlesImportPreviewTranslationLabel => 'Translation';

  @override
  String get subtitlesImportSameLanguageError =>
      'Choose different languages for practice and translation tracks.';

  @override
  String get subtitlesImportPreviewHint =>
      'Translation lines are kept on a separate overlay track so shadow reading and dictation only check the practice track.';

  @override
  String get asrPreflightTitle => 'Generate AI transcript?';

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Found $count local subtitle tracks — imported instead of running AI transcription.',
      one: 'Found 1 local subtitle track — imported instead of running AI transcription.',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '~${seconds}s';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '~$minutes min';
  }

  @override
  String get importFailureTitle => 'Import couldn\'t finish';

  @override
  String get importFailureChooseSubtitle => 'Choose subtitle file';

  @override
  String get importFailureTrySample => 'Try sample clip';

  @override
  String importBatchProgress(int current, int total) {
    return 'Importing $current of $total…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count items',
      one: 'Imported 1 item',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return 'Imported $succeeded of $total. $failed failed.';
  }

  @override
  String get homeSampleLaunchFailed => 'Couldn\'t open the starter sample.';

  @override
  String get homeEntrySampleTitle => 'Shadow the starter sample';

  @override
  String get homeEntrySampleHint =>
      'Say your first line in under 60 seconds with 3 curated everyday phrases.';

  @override
  String get homeEntryCraftTitle => 'Say something in Craft';

  @override
  String get homeEntryCraftHint =>
      'Turn any thought into natural English and practice immediately — no media needed.';

  @override
  String get homeEntryOwnMediaTitle => 'Import your video or audio';

  @override
  String get homeEntryOwnMediaHint =>
      'Pick a local file or YouTube link with subtitles to shadow.';

  @override
  String get craftFromPlayerLabel => 'From player';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return 'From player · Line $lineNumber';
  }

  @override
  String get craftBackToPlayer => 'Back to player';

  @override
  String get craftUseBorrowedLine => 'Use this line';

  @override
  String get playerMoreCraftCurrentLine => 'Practice this line in Craft';

  @override
  String get todayFiveOverline => 'Today\'s 5 minutes';

  @override
  String get todayFiveTitle => 'Short daily speaking set';

  @override
  String get todayFiveStartAction => 'Start 5-minute practice';

  @override
  String todayFiveLineCount(int count) {
    return '$count lines';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '$count yesterday';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '$count to retry';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '$count new';
  }

  @override
  String todayFiveMixSample(int count) {
    return '$count sample';
  }

  @override
  String get todayFiveSampleFallbackHint =>
      'Start with 3 curated everyday lines while your history grows.';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => 'Yesterday';

  @override
  String get todayFiveSlotStruggle => 'Needs work';

  @override
  String get todayFiveSlotFresh => 'New';

  @override
  String get todayFiveSlotSample => 'Starter sample';

  @override
  String get todayFiveListenOnlyToggle => 'Listen-only mode';

  @override
  String get todayFiveListenOnlyHint =>
      'Can\'t speak out loud right now? Listen through and mark each line complete.';

  @override
  String get todayFiveSpeakingHint =>
      'Say the line aloud once or twice, then continue.';

  @override
  String todayFivePreviousScore(int score) {
    return 'Previous score: $score';
  }

  @override
  String get todayFiveOpenSample => 'Open sample clip';

  @override
  String get todayFiveOpenInCraft => 'Open in Craft';

  @override
  String get todayFiveOpenInPlayer => 'Open in player';

  @override
  String get todayFiveSkipAction => 'Skip';

  @override
  String get todayFiveMarkDoneAction => 'Done · Next';

  @override
  String get todayFiveMarkListenedAction => 'Listened · Next';

  @override
  String get todayFiveSummaryTitle => 'Today\'s set complete';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return 'Finished in $elapsed. Keep the streak going tomorrow.';
  }

  @override
  String get todayFiveSummaryPracticed => 'Spoken';

  @override
  String get todayFiveSummaryListened => 'Listened';

  @override
  String get todayFiveSummarySkipped => 'Skipped';

  @override
  String get todayFiveSummaryDoneAction => 'Back to Home';

  @override
  String get highlightsToggleLabel => 'Highlights';

  @override
  String get highlightsTitle => 'Highlights';

  @override
  String highlightsBatchCounter(int current, int total) {
    return '$current / $total';
  }

  @override
  String get highlightsNextBatch => 'Next';

  @override
  String get highlightsBackToTranscript => 'Transcript';

  @override
  String get highlightsLoading => 'Finding highlights…';

  @override
  String get highlightsEmpty => 'No highlights yet for this transcript.';

  @override
  String get highlightsErrorTitle => 'Couldn\'t load highlights';

  @override
  String get highlightsErrorHint => 'Try again in a moment.';

  @override
  String get highlightsSignInHint =>
      'Sign in to see highlights from this transcript.';

  @override
  String get highlightsSelectTooltip => 'Select for clip';

  @override
  String clipSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get clipClearSelection => 'Clear';

  @override
  String get clipSaveAction => 'Save clip';

  @override
  String get clipSaving => 'Saving…';

  @override
  String get clipSavedSuccess => 'Saved clip to your library.';

  @override
  String get clipSaveFailed => 'Couldn\'t save clip. Try again.';

  @override
  String get clipSaveFfmpegMissing => 'Audio tool unavailable on this device.';

  @override
  String get clipSaveSourceUnavailable =>
      'Clips can be saved from local or cloud-library media.';

  @override
  String get clipSaveSignInRequired => 'Sign in to save clips to your library.';

  @override
  String get remixAction => 'Say it my way';

  @override
  String get remixSheetTitle => 'Say it my way';

  @override
  String get remixInputHint => 'Say or rephrase this idea in your own words…';

  @override
  String get remixSubmitAction => 'Remix';

  @override
  String get remixStreaming => 'Refining…';

  @override
  String get remixVariantNatural => 'Natural';

  @override
  String get remixVariantConcise => 'Concise';

  @override
  String get remixVariantFormal => 'Formal';

  @override
  String get remixPlayAudio => 'Play';

  @override
  String get remixStopAudio => 'Stop';

  @override
  String get remixSignInRequired => 'Sign in to use Say it my way.';

  @override
  String get remixFailed => 'Couldn\'t generate a remix. Try again.';

  @override
  String get remixAudioUnavailable => 'Audio isn\'t ready yet.';

  @override
  String get todayFiveBlindRecallPromptHint =>
      'Say the expression from memory, then reveal to check.';

  @override
  String get todayFiveBlindRecallHiddenLabel => 'Target expression hidden';

  @override
  String get todayFiveBlindRecallHintAction => 'Hint';

  @override
  String todayFiveBlindRecallChunkHint(String chunk) {
    return 'Chunk: $chunk';
  }

  @override
  String get todayFiveBlindRecallPeekAction => 'Peek';

  @override
  String get todayFiveBlindRecallRecordAction => 'Record';

  @override
  String get todayFiveBlindRecallStopRevealAction => 'Stop & reveal';

  @override
  String get todayFiveBlindRecallPlayTakeAction => 'Play take';

  @override
  String get todayFiveBlindRecallStopTakeAction => 'Stop take';

  @override
  String get todayFiveBlindRecallRetryAction => 'Try again';

  @override
  String get todayFiveBlindRecallRememberedAction => 'Remembered';

  @override
  String get todayFiveBlindRecallMicUnavailable =>
      'Microphone unavailable. Peek or switch to listen-only mode.';

  @override
  String get speechDnaTitle => 'Pronunciation checkup';

  @override
  String get speechDnaOverline => 'Pronunciation';

  @override
  String get speechDnaEntryTitle => 'Pronunciation checkup';

  @override
  String get speechDnaEntrySubtitle => 'Practice one focus sound at a time';

  @override
  String get speechDnaHomeReadyTitle => 'Focus sound ready';

  @override
  String get speechDnaHomeContinueTitle => 'Continue checkup';

  @override
  String speechDnaHomeTargetHint(String phoneme) {
    return 'Target sound $phoneme';
  }

  @override
  String get speechDnaHomeOpenAction => 'Open checkup';

  @override
  String get speechDnaInsufficientTitle => 'Building your sound profile';

  @override
  String get speechDnaInsufficientBody =>
      'Keep practicing a few more lines. Your next checkup will unlock once there are enough samples.';

  @override
  String speechDnaInsufficientProgress(int current, int required) {
    return '$current of $required samples';
  }

  @override
  String get speechDnaInsufficientBack => 'Keep practicing';

  @override
  String get speechDnaFocusOverline => 'Current focus';

  @override
  String speechDnaFocusSamples(int count) {
    return '$count samples';
  }

  @override
  String speechDnaEwmaScore(String score) {
    return 'Average $score';
  }

  @override
  String get speechDnaWeakWordsHeading => 'Words to practice';

  @override
  String get speechDnaStartRoundAction => 'Start checkup';

  @override
  String get speechDnaNewRoundAction => 'Start new checkup';

  @override
  String get speechDnaDrillsHeading => 'Drills';

  @override
  String speechDnaDrillProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String speechDnaDrillNumber(int number) {
    return 'Drill $number';
  }

  @override
  String get speechDnaDrillMarkDone => 'Mark done';

  @override
  String get speechDnaDrillDone => 'Done';

  @override
  String get speechDnaRetestHeading => 'Unseen check';

  @override
  String get speechDnaRetestHint =>
      'Say this new sentence once to see how the sound feels now.';

  @override
  String get speechDnaRetestScoreLabel => 'Score (optional)';

  @override
  String get speechDnaRetestScoreHint => '0–100';

  @override
  String get speechDnaRetestFinishAction => 'Complete checkup';

  @override
  String get speechDnaRoundCompletedLabel => 'Completed';

  @override
  String get speechDnaSaveToCraftAction => 'Save to Craft';

  @override
  String get speechDnaSavedToCraft => 'Saved to Craft';

  @override
  String get speechDnaOpenCraftAction => 'Open Craft';

  @override
  String get speechDnaSaveToCraftFailed =>
      'Couldn\'t save to Craft. Try again.';

  @override
  String get speechDnaHistoryHeading => 'Before & after';

  @override
  String get speechDnaHistoryEmpty =>
      'Your completed checkups will appear here.';

  @override
  String get speechDnaBeforeLabel => 'Before';

  @override
  String get speechDnaAfterLabel => 'After';

  @override
  String get speechDnaPlayAudioTooltip => 'Play recording';

  @override
  String get speechDnaPauseAudioTooltip => 'Pause playback';

  @override
  String get speechDnaAudioError => 'Audio unavailable';

  @override
  String get speechDnaActionFailed => 'Couldn\'t update checkup. Try again.';

  @override
  String get speechDnaLoadFailed => 'Couldn\'t load pronunciation checkup.';

  @override
  String get craftCapturePause => 'Pause';

  @override
  String get craftCaptureResume => 'Resume';

  @override
  String get craftSlideLeftToLock => 'Slide left to lock';

  @override
  String get craftReleaseToLock => 'Release to keep recording';

  @override
  String craftLiveAsrCreditsEstimate(String credits) {
    return '~$credits cr';
  }

  @override
  String get craftVoiceExtendLimitHint => 'Upgrade for up to 10-min dictation.';

  @override
  String get craftReviewBeforeTranslatingToggle => 'Review before translating';

  @override
  String get craftDraftReviewTitle => 'Review before crafting';

  @override
  String get craftDraftReviewShortDescription =>
      'Check the wording and add optional context before translating and synthesizing.';

  @override
  String get craftDraftReviewLongDescription =>
      'This draft is longer than a quick card. Translate it for Library Echo practice or extract 3–5 key cards.';

  @override
  String get craftDraftCleanedLabel => 'Draft text';

  @override
  String get craftDraftRawToggle => 'View raw transcript';

  @override
  String get craftDraftUseRaw => 'Use raw transcript';

  @override
  String get craftContextNoteLabel => 'Context / tone (optional)';

  @override
  String get craftContextNotePlaceholder =>
      'e.g. To my manager on Slack, keep it warm and brief';

  @override
  String get craftContextChipCasual => 'Casual';

  @override
  String get craftContextChipWorkplace => 'Workplace';

  @override
  String get craftContextChipPolite => 'Polite';

  @override
  String get craftContextChipInterview => 'Interview';

  @override
  String get craftContextChipPresentation => 'Presentation';

  @override
  String get craftAdjustChipPolite => 'More polite';

  @override
  String get craftAdjustChipCasual => 'More casual';

  @override
  String get craftAdjustChipConcise => 'More concise';

  @override
  String craftEstimateCardCredits(int credits) {
    return 'Est. $credits credits';
  }

  @override
  String craftEstimateLibraryCredits(int credits) {
    return 'Library audio: ~$credits credits';
  }

  @override
  String craftEstimateExtractCredits(int credits) {
    return 'Extract cards: ~$credits credits';
  }

  @override
  String get craftDraftConfirmCraftCta => 'Confirm & Craft';

  @override
  String get craftDraftTranslateToLibraryCta =>
      'Translate & Save to Audio Library';

  @override
  String get craftDraftExtractCardsCta => 'Extract Key Cards (3–5)';

  @override
  String get craftReRewriteWaiverBadge =>
      'First adjustment within 5 min is free';

  @override
  String get craftRewriting => 'Rewriting…';

  @override
  String get craftSaveAndRewrite => 'Re-craft';

  @override
  String get craftPreparingDraftStatus => 'Preparing draft…';

  @override
  String get craftTranslatingLongText => 'Translating long text…';

  @override
  String get craftSynthesizingLongAudio => 'Synthesizing audio for Library…';

  @override
  String craftExtractedCardsSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Extracted $count cards from your draft.',
      one: 'Extracted 1 card from your draft.',
    );
    return '$_temp0';
  }

  @override
  String craftLongPassageTooLongHint(int max) {
    return 'Long passage exceeds $max characters. Please trim it before continuing.';
  }

  @override
  String get craftComposerDictationFailed =>
      'Could not transcribe dictation. Please try again.';

  @override
  String get craftUploadingLongAudio => 'Uploading recording…';

  @override
  String get craftTranscribingLongAudio => 'Transcribing long recording…';

  @override
  String get craftLongAudioUploadFailed =>
      'Could not upload or transcribe recording. You can retry without re-recording.';

  @override
  String get craftRetryUpload => 'Retry upload';

  @override
  String get craftDiscardUpload => 'Discard';

  @override
  String get assessmentVoiceOriginal => 'Original';

  @override
  String get assessmentVoiceMyTake => 'My take';

  @override
  String get pitchContourEmpty => 'No voiced pitch detected';

  @override
  String get craftNotesTipHeader => 'Expression tip';

  @override
  String craftAllChunksSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Saved $count phrases to Vocabulary',
      one: 'Saved 1 phrase to Vocabulary',
    );
    return '$_temp0';
  }

  @override
  String get craftReleaseToReview => 'Release to review draft';

  @override
  String get craftDraftLimitReachedNotice =>
      'Recording reached the time limit and stopped automatically.';

  @override
  String get highlightsClipModeAction => 'Clip';

  @override
  String get transcriptJumpToCurrentLine => 'Jump to current line';

  @override
  String get remixAudioGenerating => 'Generating audio…';

  @override
  String get practicePosterPreviewSubtitle =>
      'Save or share a poster card of your shadow-reading quote and practice stats.';

  @override
  String get todayFivePlayOriginalAction => 'Play original';

  @override
  String todayFiveDurationMinutesSeconds(int minutes, String seconds) {
    return '${minutes}m ${seconds}s';
  }

  @override
  String todayFiveDurationSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get homeEmptyHintMobile =>
      'Choose a starter lesson, Craft a phrase, or import your own media.';

  @override
  String homeGoalSemantics(int percent, int done, int goal, String unit) {
    return 'Today\'s goal, $percent%, $done of $goal $unit';
  }

  @override
  String get vocabularyClearFilters => 'Clear filters';

  @override
  String get vocabularyFlipBack => 'Flip back';

  @override
  String get vocabularyShowAnswer => 'Show answer';

  @override
  String vocabularyRemainingCount(int count) {
    return '$count remaining';
  }

  @override
  String get vocabularyWordColumn => 'Word';

  @override
  String get vocabularyNextReviewColumn => 'Next review';

  @override
  String get vocabularyAllCaughtUp => 'All caught up';

  @override
  String vocabularyExportWordCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count words ready to export',
      one: '$count word ready to export',
    );
    return '$_temp0';
  }

  @override
  String vocabularyIntervalDays(int days) {
    return '${days}d';
  }

  @override
  String get vocabularyDueReviewBodyTouch =>
      'Words scheduled for today or earlier. Tap a card to flip and rate how well you know it.';

  @override
  String get vocabularySyncRequiresSignIn => 'Sign in to sync your vocabulary.';

  @override
  String get asrGenerateCta => 'Generate transcript';

  @override
  String get asrPreflightEtaLabel => 'Est. time';

  @override
  String get asrPreflightCreditsLabel => 'Est. credits';

  @override
  String asrPreflightBalanceNote(String credits) {
    return 'Current balance: $credits credits';
  }

  @override
  String asrPreflightLongNote(int minutes) {
    return 'This $minutes-minute recording may take several minutes.';
  }

  @override
  String get cloudLoadFailed =>
      'Couldn\'t load cloud library. Check your connection and try again.';

  @override
  String get cloudLoadMoreFailed => 'Couldn\'t load more items.';

  @override
  String importBatchCancelled(int imported, int total) {
    return 'Imported $imported of $total items before cancelling.';
  }

  @override
  String get importBatchCancelling => 'Cancelling after current file…';

  @override
  String get mediaMoreActionsTooltip => 'More options';

  @override
  String get profileGoalRangeError => 'Enter a goal between 1 and 480 minutes.';

  @override
  String profileGoalPresetMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get profileSectionGoal => 'Practice goal';

  @override
  String get profileCopyId => 'Copy Enjoy ID';

  @override
  String profileCopyField(String field) {
    return 'Copy $field';
  }

  @override
  String get profileHoursUnit => 'h';

  @override
  String get profileShortMinutesUnit => 'm';

  @override
  String get profileAvatarFormatHint => 'JPEG, PNG, or WebP · 2 MB or smaller';

  @override
  String profileCreditsLowWithPermanent(String count) {
    return 'Today\'s credits are almost used up · $count permanent credits left';
  }

  @override
  String get speechDnaRetestScoreInvalid => 'Enter a score between 0 and 100.';

  @override
  String get speechDnaPlayBeforeAction => 'Play before';

  @override
  String get speechDnaPlayAfterAction => 'Play after';

  @override
  String get authRequiredCreditsBody =>
      'Sign in with your Enjoy account to view your AI credits and usage history.';

  @override
  String get authRequiredSubscriptionBody =>
      'Sign in with your Enjoy account to view plans and manage your subscription.';

  @override
  String get authRequiredProfileBody =>
      'Sign in with your Enjoy account to view and manage your profile and learning preferences.';

  @override
  String get authRequiredPronunciationBody =>
      'Sign in with your Enjoy account to view your pronunciation checkups and progress.';

  @override
  String get creditsUsageClearDateTooltip => 'Clear date';

  @override
  String get creditsPackageCreditsUnit => 'credits';

  @override
  String creditsPackageUnitValue(String price) {
    return '$price per 100k';
  }

  @override
  String subscriptionTierCatalogMonthlyEquivalent(String amount) {
    return '$amount / month, billed yearly';
  }

  @override
  String get subscriptionPurchaseDecreaseMonths => 'Decrease months';

  @override
  String get subscriptionPurchaseIncreaseMonths => 'Increase months';

  @override
  String hotkeysCaptureConflictNamed(String action) {
    return 'Already used by $action';
  }

  @override
  String get hotkeysCaptureCurrentLabel => 'Current shortcut';

  @override
  String get settingsAiProvidersSpeechKindOpenAiTts => 'OpenAI TTS';

  @override
  String get settingsAiProvidersSelectModelHint => 'Select a model';

  @override
  String get settingsAiProvidersTestConnection => 'Test connection';

  @override
  String get settingsAiProvidersTestConnectionSuccess =>
      'Connection succeeded.';

  @override
  String get settingsAiProvidersTestConnectionFailed =>
      'Connection failed. Check your URL, API key, and settings.';

  @override
  String get aiPlaygroundErrorReadFile => 'Could not read file bytes.';

  @override
  String get aiPlaygroundErrorPickAudioFirst => 'Pick an audio file first.';

  @override
  String get aiPlaygroundErrorPickAudioForAssessment =>
      'Pick an audio file first; assessment uses the same audio file as ASR.';

  @override
  String get aiPlaygroundErrorEnterReferenceText => 'Enter reference text.';

  @override
  String get aiPlaygroundOutputEmpty => 'Run any modality to see output here.';

  @override
  String get profileGroupLearningAssets => 'Learning assets';

  @override
  String get profileGroupMembershipBilling => 'Membership & billing';

  @override
  String profileDailyGoalBadge(int minutes) {
    return 'Goal $minutes min';
  }

  @override
  String get profileSetDailyGoal => 'Set goal';

  @override
  String get dailyGoalInstantSaveHint =>
      'Changes save automatically and stay in sync with your profile.';

  @override
  String dailyGoalUpdatedNotice(int minutes) {
    return 'Daily goal updated to $minutes min';
  }

  @override
  String get settingsDailyGoalSubtitle =>
      'Synced with the practice ring on your profile';

  @override
  String get settingsSectionLearningLanguage => 'Learning & Language';

  @override
  String get settingsSectionLearningLanguageHint =>
      'Daily goal and languages, applied immediately';

  @override
  String get settingsSectionAppearanceDevice => 'Appearance & Device';

  @override
  String get settingsSectionAppearanceDeviceHintDesktop =>
      'Theme, microphone, and keyboard shortcuts';

  @override
  String get settingsSectionAppearanceDeviceHintMobile =>
      'Theme and recording microphone';

  @override
  String get settingsSectionSyncServices => 'Sync & Services';

  @override
  String get settingsSectionSyncServicesHint =>
      'Cloud sync, AI providers, and network proxy';

  @override
  String get settingsSectionAccountSecurity => 'Account & Security';

  @override
  String get settingsSectionAccountSecurityHint =>
      'Edit profile, sign out, or delete your account';

  @override
  String get settingsSectionPrivacyAbout => 'Privacy & About';

  @override
  String get settingsSectionPrivacyAboutHint =>
      'Analytics, diagnostics, updates, and app info';

  @override
  String get settingsDiagnosticsTipsTitle => 'Diagnostics & tips';

  @override
  String get settingsDiagnosticsTipsSubtitle =>
      'Verbose logging, diagnostic export, and reset product tips';

  @override
  String get settingsDiagnosticsLoggingOn => 'On';

  @override
  String get settingsDiagnosticsLoggingOff => 'Off';
}
