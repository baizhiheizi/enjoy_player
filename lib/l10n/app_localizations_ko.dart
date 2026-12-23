// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => '라이브러리';

  @override
  String get librarySourceLocal => '로컬';

  @override
  String get librarySourceCloud => '클라우드';

  @override
  String get librarySourceCloudEyebrow => '클라우드';

  @override
  String get librarySourceSwitchSemantics => '라이브러리 소스';

  @override
  String get librarySourceToggleToCloud => '클라우드로 전환';

  @override
  String get librarySourceToggleToLocal => '로컬로 전환';

  @override
  String get homeTitle => '홈';

  @override
  String get homeRecentMedia => '최근 미디어';

  @override
  String get homeGreetingMorning => '좋은 아침이에요';

  @override
  String get homeGreetingAfternoon => '좋은 오후에요';

  @override
  String get homeGreetingEvening => '좋은 저녁이에요';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get homeEmptyTitle => '최근 미디어 없음';

  @override
  String get homeContinuePracticing => '계속 연습하세요';

  @override
  String homeContinueProgressSemantics(int percent) {
    return '$percent% 완료';
  }

  @override
  String homeContinueOpenSemantics(String title) {
    return '계속 연습하세요, $title';
  }

  @override
  String get homeEmptyHint => '시작하려면 미디어를 가져오거나 여기에 파일을 놓아보세요.';

  @override
  String get libraryTabAudio => '오디오';

  @override
  String get libraryTabVideo => '비디오';

  @override
  String get libraryEmptyAudioTitle => '오디오를 찾을 수 없습니다.';

  @override
  String get libraryEmptyAudioHint => '라이브러리에 오디오 콘텐츠가 없습니다.';

  @override
  String get libraryEmptyVideoTitle => '동영상을 찾을 수 없습니다.';

  @override
  String get libraryEmptyVideoHint => '라이브러리에 비디오 콘텐츠가 없습니다.';

  @override
  String get librarySearchNoMatchesTitle => '일치하는 항목 없음';

  @override
  String get librarySearchNoMatchesHint => '라이브러리에 이 검색어와 일치하는 항목이 없습니다.';

  @override
  String get librarySearchHint => '라이브러리 검색';

  @override
  String get librarySearchClear => '검색 지우기';

  @override
  String get libraryDeleteFailed => '이 항목을 삭제할 수 없습니다. 다시 시도해 보세요.';

  @override
  String get transcriptAccessibilityTranscriptList => '스크립트';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time. $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => '현재 재생 라인.';

  @override
  String get transcriptAccessibilityEchoRegion => '에코 연습 구간입니다.';

  @override
  String get transcriptAccessibilityEchoCurrentLine => '현재 에코 라인.';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '녹음 $count개',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => '스크립트를 사용할 수 없습니다';

  @override
  String get transcriptErrorFriendlyHint => '다른 자막 트랙을 선택하거나 파일을 가져와 보세요.';

  @override
  String get transcriptErrorYoutubeHint =>
      '이 동영상의 자막을 불러올 수 없습니다. 연결을 확인한 뒤 다시 시도해 주세요(자막이 없는 동영상일 수도 있습니다).';

  @override
  String get transcriptFetchingSubtitles => '자막을 가져오는 중…';

  @override
  String get asrStatusExtracting => '오디오 추출 중…';

  @override
  String get asrStatusUploading => '오디오 업로드 중…';

  @override
  String get asrLanguageTitle => '음성 언어';

  @override
  String get asrLanguageAutoDetect => '언어 자동 감지';

  @override
  String get asrStatusRecognizing => '인식 중…';

  @override
  String get asrStatusPolling => '전사 중…';

  @override
  String get asrStatusSaving => '저장 중…';

  @override
  String get asrStatusSuccess => '스크립트 준비됨';

  @override
  String get asrStatusCancelled => '취소';

  @override
  String get asrErrorGeneric => '스크립트를 생성할 수 없습니다.';

  @override
  String get asrErrorFfmpegUnavailable => '이 기기에서는 오디오 추출을 사용할 수 없습니다.';

  @override
  String get asrErrorFfmpegUnavailableHint =>
      'ffmpeg를 설치하거나 다른 비디오 파일을 사용하십시오.';

  @override
  String get asrErrorNoAudioTrack => '이 파일에는 스크립트로 작성할 오디오가 없습니다.';

  @override
  String get asrErrorExtractionFailed => '오디오를 추출할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get asrErrorFileTooLarge => '파일이 너무 커서 텍스트로 변환할 수 없습니다.';

  @override
  String get asrErrorUnsupportedSource => '이 소스는 지원되지 않습니다';

  @override
  String get asrErrorUnsupportedMedia => '이 오디오 형식은 긴 텍스트 변환이 지원되지 않습니다.';

  @override
  String get asrErrorProviderTimeout => '스크립트 작성 시간이 초과되었습니다. 다시 시도해 주세요.';

  @override
  String get asrErrorProviderRetryable => '전사에 실패했습니다. 다시 시도해 주세요.';

  @override
  String get asrErrorByokMissing => '녹취록을 생성하도록 AI 공급자를 설정하세요.';

  @override
  String get asrErrorByokMissingHint => '설정 → AI 공급자를 열어 자격 증명을 추가하세요.';

  @override
  String get asrErrorCreditsExhausted => 'Enjoy 크레딧을 모두 사용했습니다.';

  @override
  String get asrErrorCreditsExhaustedHint => '계속해서 스크립트를 생성하려면 요금제를 업그레이드하세요.';

  @override
  String get asrErrorProviderAuth =>
      'AI 제공업체가 이러한 자격 증명을 거부했습니다. 설정 → AI 공급자를 열어 키를 확인하세요.';

  @override
  String get asrErrorSessionExpired => '세션이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String get asrErrorRateLimited => '요청이 너무 많습니다. 잠시 후에 다시 시도해 주세요.';

  @override
  String get asrErrorServiceUnavailable =>
      '일시적으로 전사 서비스를 사용할 수 없습니다. 나중에 다시 시도해 주세요.';

  @override
  String get asrErrorNetwork => '네트워크 오류입니다. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get asrErrorNoSpeech => '이 오디오에서는 음성이 감지되지 않습니다.';

  @override
  String get asrLongMediaConfirmTitle => '시간이 좀 걸릴 수 있습니다.';

  @override
  String asrLongMediaConfirmBody(int minutes) {
    return '$minutes분 분량의 오디오 스크립트를 생성하는 데 몇 분이 걸릴 수 있으며 상당한 크레딧이 소모될 수 있습니다. 계속할까요?';
  }

  @override
  String get asrLongMediaConfirmContinue => '계속';

  @override
  String get asrLongMediaConfirmCancel => '취소';

  @override
  String get actionOpenFiles => '파일 열기';

  @override
  String get actionImport => '가져오기';

  @override
  String get importFromFile => '파일에서…';

  @override
  String get importFromYoutube => 'YouTube URL에서 가져오기…';

  @override
  String get discoverTitle => '탐색';

  @override
  String get discoverBrowseAction => '탐색 둘러보기';

  @override
  String get discoverRecommendedHeading => '추천';

  @override
  String get discoverSubscriptionsHeading => '구독';

  @override
  String get discoverTimelineHeading => '최근 업로드';

  @override
  String get discoverSubscribeTitle => '채널 구독';

  @override
  String get discoverSubscribeHint => 'YouTube 채널 URL 또는 @handle을 붙여넣으세요.';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => '구독';

  @override
  String get discoverSubscribed => '채널을 구독했습니다.';

  @override
  String get discoverSubscribedLabel => '구독함';

  @override
  String get discoverSubscribeFailed => '해당 채널을 구독할 수 없습니다.';

  @override
  String get discoverUnsubscribeAction => '구독 취소';

  @override
  String get discoverUnsubscribed => '채널 구독 취소됨';

  @override
  String get discoverViewFeed => '피드 보기';

  @override
  String get discoverAddToLibrary => '라이브러리에 추가';

  @override
  String get discoverAddedToLibrary => '라이브러리에 추가됨';

  @override
  String get discoverAddFailed => '이 동영상을 추가할 수 없습니다.';

  @override
  String get discoverInLibrary => '라이브러리에 있음';

  @override
  String get discoverPlay => '재생';

  @override
  String get discoverFeedEmptyTitle => '아직 피드에 동영상이 없습니다.';

  @override
  String get discoverFeedEmptyHint => '채널을 구독하고 새로고침하여 최근 업로드를 로드하세요.';

  @override
  String get discoverFeedErrorTitle => '피드를 로드할 수 없습니다.';

  @override
  String get discoverFeedErrorHint => '연결을 확인하고 다시 시도하세요.';

  @override
  String get discoverRetry => '다시 시도';

  @override
  String get discoverRefreshPartialFailed => '일부 채널 피드를 새로고침할 수 없습니다.';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개',
    );
    return '채널 $_temp0을 새로고침하지 못했습니다: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return '$name를 새로 고칠 수 없습니다.';
  }

  @override
  String get discoverRecommendedLoadFailed => '추천 채널을 로드할 수 없습니다.';

  @override
  String get discoverSubscriptionsLoadFailed => '구독을 로드할 수 없습니다.';

  @override
  String get discoverNoSubscriptionsHint => '추천 채널을 구독하거나 채널 URL을 붙여넣으세요.';

  @override
  String get discoverManageChannels => '채널 관리';

  @override
  String get discoverFilterAll => '전체';

  @override
  String get discoverYourChannelsHeading => '귀하의 채널';

  @override
  String get discoverRecommendedAllSubscribed => '모든 추천 채널을 구독하고 있습니다.';

  @override
  String get discoverSourceNotFound => '이 YouTube 소스를 찾을 수 없습니다.';

  @override
  String get discoverSourceUnavailable => '이 소스는 더 이상 사용할 수 없습니다(삭제 또는 비공개).';

  @override
  String get discoverNetworkError => '인터넷에 연결되어 있지 않습니다. 네트워크를 확인하고 다시 시도하세요.';

  @override
  String get discoverWorkerError => '피드 서버에 연결할 수 없습니다. 나중에 다시 시도하세요.';

  @override
  String get discoverInvalidUrl =>
      '유효한 YouTube URL을 읽을 수 없습니다. 채널, @handle 또는 재생목록 링크를 사용해 보세요.';

  @override
  String get discoverAlreadySubscribed => '이미 이 소스를 구독하고 있습니다.';

  @override
  String get discoverSourceTypeChannel => '채널';

  @override
  String get discoverSourceTypePlaylist => '재생목록';

  @override
  String get youtubeImportTitle => 'YouTube 비디오 가져오기';

  @override
  String get youtubeImportHint => 'YouTube 링크 또는 동영상 ID 붙여넣기';

  @override
  String get youtubeImportInvalid => '유효한 YouTube 동영상 ID를 읽을 수 없습니다.';

  @override
  String get youtubeImporting => '동영상 추가 중…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTube 계정';

  @override
  String get youtubeOpenInBrowser => '브라우저에서 열기';

  @override
  String get youtubeLoginClose => '닫기';

  @override
  String get youtubeLoginScreenTitle => 'YouTube 로그인';

  @override
  String get youtubeLogout => '로그아웃(쿠키 지우기)';

  @override
  String get youtubeUnavailableOnDevice => '이 기기에서는 YouTube를 사용할 수 없습니다.';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'YouTube 재생 런타임이 이 장치에 설치되어 있지 않습니다.';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      '이 장치에서 YouTube 재생을 시작하지 못했습니다.';

  @override
  String get youtubeUnavailableCodecsMissing =>
      '이 장치에는 YouTube 비디오 코덱이 없습니다. GStreamer 플러그인(gst-plugins-good, gst-plugins-bad, gst-libav)을 설치하고 앱을 다시 시작하세요.';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      '이 빌드에서는 YouTube 재생이 비활성화됩니다.';

  @override
  String get youtubeTapToPlayHint => '재생하려면 동영상을 탭하세요.';

  @override
  String get youtubeVideoStallRelaunch =>
      '이 GPU는 YouTube 비디오를 렌더링할 수 없습니다. 소프트웨어 렌더링으로 비디오를 복원하려면 앱을 다시 실행하세요.';

  @override
  String get searchHint => '검색';

  @override
  String get transportRepeat => '반복';

  @override
  String get transportFullscreen => '전체 화면';

  @override
  String get transportExitFullscreen => '전체 화면 종료';

  @override
  String get transportMore => '더보기';

  @override
  String get transportCollapse => '플레이어 접기';

  @override
  String get settingsTitle => '설정';

  @override
  String get importMedia => '미디어 가져오기';

  @override
  String get importingMedia => '미디어 가져오는 중...';

  @override
  String get importMediaFailed => '이 파일을 가져올 수 없습니다.';

  @override
  String get importUnsupportedFileType =>
      '이 파일 형식은 지원되지 않습니다. 오디오 또는 비디오 파일을 선택합니다.';

  @override
  String get noMediaYet => '아직 미디어가 없습니다.';

  @override
  String get tapImportToAdd => '도구 모음에서 오디오 또는 비디오를 가져옵니다.';

  @override
  String get navMainLabel => '기본 탐색';

  @override
  String get miniPlayerMediaVideo => '비디오';

  @override
  String get miniPlayerMediaAudio => '오디오';

  @override
  String get retry => '다시 시도';

  @override
  String get settingsSectionAppearance => '모양';

  @override
  String get settingsAppearanceSubtitle => '테마는 시스템 설정을 따릅니다.';

  @override
  String get settingsSectionAbout => '정보';

  @override
  String get settingsAboutSubtitle => 'Enjoy Player — 로컬 대본 및 그림자 읽기.';

  @override
  String get settingsThemeRowTitle => '테마';

  @override
  String get settingsThemeDarkLocked => '시스템 모양을 따릅니다.';

  @override
  String get settingsThemeSystem => '시스템';

  @override
  String get settingsThemeLight => '라이트';

  @override
  String get settingsThemeDark => '다크';

  @override
  String get play => '재생';

  @override
  String get pause => '일시 정지';

  @override
  String get previousLine => '이전 줄';

  @override
  String get nextLine => '다음 줄';

  @override
  String get replayLine => '줄 다시 재생';

  @override
  String get echoMode => '에코 모드';

  @override
  String get playerListenModeTitle => '듣기';

  @override
  String get playerDockHideText => '텍스트 숨기기';

  @override
  String playerDockLinePosition(int line, int total) {
    return '$total줄 중 $line줄';
  }

  @override
  String get playerDockLooping => '· 루핑';

  @override
  String playerDockLinesSpanPosition(int start, int end, int total) {
    return '$total줄 중 $start–$end줄';
  }

  @override
  String get exitEchoMode => '에코 모드 종료';

  @override
  String get transcript => '스크립트';

  @override
  String get transcriptNowReading => '지금 읽는 중';

  @override
  String get playerTranscriptResizeHint => '드래그하여 스크립트 패널 크기 조정';

  @override
  String get importSubtitle => '자막 가져오기';

  @override
  String get noTranscript => '아직 스크립트가 없습니다.';

  @override
  String get transcriptEmptyOverline => '스크립트';

  @override
  String get transcriptEmptyGenerateDesc => '이 항목의 연설을 옮겨 적으십시오. 크레딧을 사용합니다.';

  @override
  String get transcriptEmptyExtractDesc => '파일 내에 자막 트랙이 있는 경우 이를 사용하세요.';

  @override
  String get transcriptEmptyImportDesc => '.srt 또는 .vtt 파일을 가져오고 해당 언어를 선택합니다.';

  @override
  String get importSrtOrVtt => '.srt 또는 .vtt 파일을 가져오세요.';

  @override
  String get loading => '로딩 중…';

  @override
  String get error => '오류';

  @override
  String get playerOpenGenericError => '이 항목을 열 수 없습니다.';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => '속도';

  @override
  String get volume => '볼륨';

  @override
  String get transportMute => '무음';

  @override
  String get transportUnmute => '음소거 해제';

  @override
  String get repeatNone => '반복 끄기';

  @override
  String get repeatSegment => '세그먼트 반복';

  @override
  String get settingsPlaceholder => '플레이어 기본 설정이 여기에 표시됩니다.';

  @override
  String get subtitles => '자막';

  @override
  String get subtitlesPrimary => '기본';

  @override
  String get subtitlesTranslation => '번역 (선택 사항)';

  @override
  String get subtitlesNone => '없음';

  @override
  String get subtitlesNotSelected => '선택 안 됨';

  @override
  String get subtitlesImportFile => '자막 파일 가져오기…';

  @override
  String get subtitlesDeleteTrack => '트랙 삭제';

  @override
  String get importSubtitleSuccess => '자막을 가져왔습니다';

  @override
  String get noTranscriptHint =>
      '자막 파일을 추가하거나, 내장 캡션을 추출하거나, AI 스크립트를 만들 수 있습니다.';

  @override
  String get noTranscriptHintRemote =>
      '클라우드 캡션은 사용할 수 있을 때 자동으로 로드됩니다. CC 메뉴를 열어 새로고침하세요.';

  @override
  String get transcriptEmptyExtract => '추출';

  @override
  String get transcriptEmptyAddSubtitle => '자막 추가';

  @override
  String get transcriptEmptyGenerate => 'AI 스크립트';

  @override
  String get subtitlesGenerate => 'AI 스크립트';

  @override
  String get subtitlesRegenerate => '스크립트 다시 생성';

  @override
  String get subtitlesExtractEmbedded => '내장 자막 추출';

  @override
  String get subtitlesRefreshCloud => '클라우드에서 스크립트 새로고침';

  @override
  String get subtitlesImportLanguageTitle => '자막 언어';

  @override
  String get subtitlesImportLanguageHint =>
      'BCP-47 코드 (예: en, zh-TW). 모르면 und를 사용하세요.';

  @override
  String get subtitlesImportLanguageFieldLabel => '언어 코드';

  @override
  String get subtitlesProviderOfficial => '공식';

  @override
  String get subtitlesProviderAuto => '자동';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => '사용자';

  @override
  String get subtitlesAutoTranslate => '자동 번역';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return '$language(으)로';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => '이 줄 다시 번역';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      '기본 자막이 변경되었습니다. 자동 번역은 새 기본 자막을 기준으로 다시 만듭니다.';

  @override
  String get subtitlesAutoTranslateLineFailed => '이 줄을 번역할 수 없습니다';

  @override
  String get subtitlesAutoTranslatePendingLine => '번역 중…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut => '자동 번역을 사용하려면 로그인하세요.';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      '기본 자막 언어가 모국어와 같을 때는 자동 번역이 필요하지 않습니다.';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary => '먼저 기본 자막을 선택하세요.';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      '번역할 크레딧이 부족합니다. 구독 상태를 확인하세요.';

  @override
  String get subtitlesExtractNoTracks =>
      '이 파일에는 내장 자막 트랙이 없습니다 (비디오와 오디오만 있음). 별도의 .srt 또는 .vtt 파일이 있으면 파일 가져오기를 사용하세요.';

  @override
  String subtitlesExtractedCount(int count) {
    return '자막 트랙 $count개를 추출했습니다.';
  }

  @override
  String get subtitlesRefreshDone => '클라우드에서 스크립트를 업데이트했습니다.';

  @override
  String get transcriptDownloadDialogTitle => '스크립트 다운로드';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip 자막 파일 (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT 자막 파일 (.vtt)';

  @override
  String get transcriptDownloadEmpty => '아직 다운로드할 스크립트가 없습니다.';

  @override
  String get transcriptDownloadSuccess => '스크립트를 다운로드했습니다.';

  @override
  String get transcriptDownloadError => '스크립트를 다운로드할 수 없습니다.';

  @override
  String get subtitlesNoPlayableUri => '이 항목을 재생할 파일을 찾을 수 없습니다.';

  @override
  String get expandEchoBackward => '에코 뒤로 확장';

  @override
  String get expandEchoForward => '에코 앞으로 확장';

  @override
  String get shrinkEchoBackward => '에코 뒤로 축소';

  @override
  String get shrinkEchoForward => '에코 앞으로 축소';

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
  String get shadowReadingTitle => '쉐도잉';

  @override
  String get shadowReadingHint =>
      '이 구간을 따라 말하기 연습을 하세요. 목소리를 녹음하고 원음 피치와 비교해 보세요.';

  @override
  String get shadowReadingReferenceSnippet => '원음';

  @override
  String get pitchContourTitle => '피치 곡선';

  @override
  String get pitchContourError => '이 구간 피치를 분석할 수 없습니다.';

  @override
  String get pitchContourWaveform => '파형';

  @override
  String get pitchContourReference => '원음 피치';

  @override
  String get pitchContourUser => '내 피치';

  @override
  String get pitchContourAnalyzing => '피치 분석 중…';

  @override
  String get shadowRecordingExisting => '저장된 테이크';

  @override
  String get shadowRecordingEmpty => '이 구간에 녹음이 아직 없습니다.';

  @override
  String get shadowRecordingTake => '테이크';

  @override
  String get shadowTakesLabel => '테이크';

  @override
  String get shadowTakesEmptyPrefix => '이 구간에 녹음이 아직 없습니다. ';

  @override
  String get shadowTakesEmptySuffix => '를 눌러 따라 말해 보세요.';

  @override
  String get shadowRecordingPlay => '재생';

  @override
  String get shadowRecordingPause => '일시 정지';

  @override
  String get shadowRecordingChooseTake => '테이크 전환';

  @override
  String get shadowRecordingDelete => '삭제';

  @override
  String get shadowRecordingDeleteConfirmTitle => '이 테이크를 삭제할까요?';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '$takeLabel이(가) 영구적으로 삭제됩니다. 되돌릴 수 없습니다.';
  }

  @override
  String get shadowRecordingRecord => '녹음';

  @override
  String get shadowRecordingStop => '중지';

  @override
  String get shadowRecordingMicDenied => '녹음하려면 마이크 권한이 필요합니다.';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return '녹음을 저장할 수 없습니다: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint => 'Enjoy AI를 선택하거나 나만의 API 키를 사용하세요.';

  @override
  String get settingsAiProvidersTileTitle => 'AI 제공자';

  @override
  String get settingsAiProvidersTileSubtitle =>
      '기본값은 Enjoy AI이며, 기능마다 나만의 키를 사용할 수 있습니다';

  @override
  String get settingsAiProvidersTitle => 'AI 제공자';

  @override
  String get settingsAiProvidersSubtitle =>
      'Enjoy Player가 각 기능마다 AI를 호출하는 방식을 설정합니다.';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API 키는 이 기기에만 안전하게 저장되며 Enjoy 클라우드에 동기화되지 않습니다.';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => '내 API 키';

  @override
  String get settingsAiProvidersModalityLlm => '언어 모델';

  @override
  String get settingsAiProvidersModalityLlmHint => '채팅, 번역, 사전, 문맥 번역';

  @override
  String get settingsAiProvidersModalityAsr => '음성 인식';

  @override
  String get settingsAiProvidersModalityAsrHint => '오디오를 텍스트로 전사';

  @override
  String get settingsAiProvidersModalityTts => '텍스트 음성 변환';

  @override
  String get settingsAiProvidersModalityTtsHint => '텍스트에서 음성 합성';

  @override
  String get settingsAiProvidersModalityAssessment => '발음 평가';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'Azure Speech로 쉐도잉 테이크 채점';

  @override
  String get settingsAiProvidersLlmSpecLabel => '프로토콜';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI 호환';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'Anthropic 호환';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google 호환';

  @override
  String get settingsAiProvidersPresetsLabel => '프리셋';

  @override
  String get settingsAiProvidersBaseUrlLabel => '베이스 URL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'API 키';

  @override
  String get settingsAiProvidersApiKeyExistingHint => '저장된 키를 유지하려면 비워 두세요';

  @override
  String get settingsAiProvidersShowApiKey => 'API 키 표시';

  @override
  String get settingsAiProvidersHideApiKey => 'API 키 숨기기';

  @override
  String get settingsAiProvidersModelLabel => '모델';

  @override
  String get settingsAiProvidersFetchModels => '모델 가져오기';

  @override
  String get settingsAiProvidersFetchedModelsLabel => '가져온 모델';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      '모델을 가져올 수 없습니다. 베이스 URL과 API 키를 확인하세요.';

  @override
  String get settingsAiProvidersFetchModelsEmpty => '이 엔드포인트에서 반환된 모델이 없습니다.';

  @override
  String get settingsAiProvidersSave => '저장';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI 제공자 설정이 저장되었습니다.';

  @override
  String get settingsAiProvidersRemoveByok => 'BYOK 제거';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'BYOK 자격 증명을 제거할까요?';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      '이 기기에 저장된 API 키가 삭제되고 기능이 Enjoy AI로 돌아갑니다.';

  @override
  String get settingsAiProvidersRemoveByokSuccess => 'BYOK 자격 증명이 제거되었습니다.';

  @override
  String get settingsAiProvidersCancel => '취소';

  @override
  String get settingsAiProvidersComingSoon => '이 기능의 BYOK 설정은 곧 제공됩니다.';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel => 'Azure 구독 키';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure 리전';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => '업체';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'Whisper 모델';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTS 모델';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => '키 편집';

  @override
  String byokNotConfiguredMessage(String modality) {
    return '$modality에 BYOK가 선택되었지만 이 기기에 저장된 API 키가 없습니다.';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      'Settings → AI providers에서 키를 추가하세요.';

  @override
  String get byokValidationApiKeyRequired => 'API 키가 필요합니다.';

  @override
  String get byokValidationBaseUrlRequired => '베이스 URL이 필요합니다.';

  @override
  String get byokValidationBaseUrlInvalid => '베이스 URL은 공개 HTTPS 엔드포인트여야 합니다.';

  @override
  String get byokValidationModelRequired => '모델이 필요합니다.';

  @override
  String get byokValidationRegionRequired => 'Azure 리전이 필요합니다.';

  @override
  String get byokValidationApiSpecRequired => '프로토콜 설정이 불완전합니다.';

  @override
  String get byokValidationAzureKindRequired =>
      '평가 BYOK에는 Azure Speech가 필요합니다.';

  @override
  String get settingsSectionRecording => '녹음';

  @override
  String get settingsSectionRecordingHint => '쉐도잉 테이크에 사용하는 마이크입니다.';

  @override
  String get settingsTranscriptEnrichmentTitle => 'Craft 단어 타이밍 보강';

  @override
  String get settingsTranscriptEnrichmentSubtitle =>
      '켜면 Craft 저장 시 기기 내 정렬로 얻은 단어·음소 시간이 저장됩니다. 끄면 (기본값) 오늘의 합성 줄 타이밍을 유지합니다.';

  @override
  String get settingsTranscriptKaraokeTitle => '현재 단어 강조';

  @override
  String get settingsTranscriptKaraokeSubtitle => '단어 타이밍이 있을 때 말하는 단어를 강조합니다.';

  @override
  String get settingsTranscriptIpaOverlayTitle => '발음 (IPA) 표시';

  @override
  String get settingsTranscriptIpaOverlaySubtitle =>
      '단어 아래에 IPA를 표시합니다. 탭하면 재생됩니다.';

  @override
  String get transcriptDisplaySettingsTitle => '스크립트 표시';

  @override
  String get transcriptIpaUnavailableHint => '먼저 발음을 생성하세요.';

  @override
  String get transcriptKaraokeUnavailableHint => '먼저 단어 타이밍을 생성하세요.';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      '카라오케에는 로컬 파일의 단어 타이밍이 필요합니다.';

  @override
  String get transcriptEnrichOwnedTitle => '단어 타이밍과 발음 생성';

  @override
  String get transcriptEnrichOwnedSubtitle => '이 항목의 오디오를 사용합니다. 재생은 계속 가능합니다.';

  @override
  String get transcriptEnrichYoutubeTitle => '발음 생성';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      '비디오가 다운로드되지 않아 카라오케를 사용할 수 없습니다.';

  @override
  String get transcriptEnrichCancel => '생성 취소';

  @override
  String get transcriptEnrichRetry => '다시 생성해 보기';

  @override
  String get transcriptEnrichFailed => '생성할 수 없습니다. 탭하여 다시 시도하세요.';

  @override
  String get transcriptEnrichWorking => '생성 중…';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$total 중 $completed';
  }

  @override
  String get settingsRecordingMicTitle => '마이크';

  @override
  String settingsRecordingMicAuto(String label) {
    return '자동 · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => '자동 · 시스템 기본값';

  @override
  String get settingsRecordingMicAutoShort => '자동';

  @override
  String get settingsRecordingMicEmpty => '감지된 마이크 없음';

  @override
  String get settingsRecordingMicAutoOption => '자동 (가상 마이크 건너뛰기)';

  @override
  String get settingsRecordingMicDialogTitle => '마이크 선택';

  @override
  String get shadowRecordingSilentWarning =>
      '마이크 신호가 감지되지 않았습니다. Settings → Recording에서 다른 마이크를 선택하세요.';

  @override
  String get shadowRecordingPlaybackFailed => '이 테이크를 재생할 수 없습니다.';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+$seconds초 초과';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '$target초 목표 중 $elapsed초 경과';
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
  String get shadowRecordingFileNotFound => '녹음 파일을 찾을 수 없습니다.';

  @override
  String get hotkeysTitle => '키보드 단축키';

  @override
  String get hotkeysHintFooter => 'Shift+/ (?)를 눌러 이 목록을 여세요.';

  @override
  String get hotkeysCustomizedBadge => '사용자 지정';

  @override
  String get hotkeysSectionKeyboard => '키보드 단축키';

  @override
  String get hotkeysResetBinding => '초기화';

  @override
  String get hotkeysResetAll => '모든 단축키 초기화';

  @override
  String get hotkeysResetAllConfirmTitle => '모든 단축키를 초기화할까요?';

  @override
  String get hotkeysResetAllConfirmMessage =>
      '모든 단축키가 기본값으로 복원됩니다. 사용자 지정 설정은 되돌릴 수 없습니다.';

  @override
  String get hotkeysCaptureTitle => '새 단축키 누르기';

  @override
  String get hotkeysCaptureHint => '키 조합을 누르세요. Escape를 누르면 취소됩니다.';

  @override
  String get hotkeysConflictError => '이미 사용 중인 단축키입니다.';

  @override
  String get hotkeysScopeGlobal => '전역';

  @override
  String get hotkeysScopePlayer => '플레이어';

  @override
  String get hotkeysScopeLibrary => '라이브러리';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => '모달';

  @override
  String get hotkeysDescHelp => '키보드 단축키 표시';

  @override
  String get hotkeysDescSearch => '검색 열기';

  @override
  String get hotkeysDescSettings => '설정 열기';

  @override
  String get hotkeysDescCraft => 'Craft 열기';

  @override
  String get hotkeysDescTogglePlay => '재생 / 일시 정지';

  @override
  String get hotkeysDescToggleExpand => '플레이어 확장/축소 전환';

  @override
  String get hotkeysDescToggleFullscreen => '전체 화면 전환';

  @override
  String get hotkeysDescPrevLine => '이전 줄 재생';

  @override
  String get hotkeysDescNextLine => '다음 줄 재생';

  @override
  String get hotkeysDescReplayLine => '현재 줄 다시 재생';

  @override
  String get hotkeysDescToggleEchoMode => '에코 모드 전환';

  @override
  String get hotkeysDescToggleBlurPractice => '받아쓰기 (텍스트 숨기기)';

  @override
  String get hotkeysDescToggleRecording => '녹음 시작/중지';

  @override
  String get hotkeysDescToggleAssessment => '발음 평가 표시/숨기기';

  @override
  String get hotkeysDescTogglePitchContour => '피치 곡선 표시/숨기기';

  @override
  String get hotkeysDescPlayRecording => '녹음 재생/일시 정지';

  @override
  String get hotkeysDescSlowDown => '재생 속도 늦추기';

  @override
  String get hotkeysDescSpeedUp => '재생 속도 높이기';

  @override
  String get hotkeysDescExpandEchoBackward => '위로 한 줄을 루프에 추가';

  @override
  String get hotkeysDescExpandEchoForward => '아래로 한 줄을 루프에 추가';

  @override
  String get hotkeysDescShrinkEchoBackward => '루프의 첫 줄 제거';

  @override
  String get hotkeysDescShrinkEchoForward => '루프의 마지막 줄 제거';

  @override
  String get hotkeysDescLibrarySearch => '검색에 포커스';

  @override
  String get hotkeysDescCloseModal => '오버레이 닫기, 전체 화면 종료 또는 녹음 취소';

  @override
  String get assessmentTitle => '발음 평가';

  @override
  String get assessmentDescription => '읽기에 대한 상세 채점입니다.';

  @override
  String get assessmentRun => '발음 평가 실행';

  @override
  String get assessmentView => '발음 평가 보기';

  @override
  String get assessmentReassess => '다시 평가';

  @override
  String get assessmentScoring => '채점 중…';

  @override
  String get assessmentScoreAction => '점수';

  @override
  String get assessmentOverallScore => '종합 점수';

  @override
  String get assessmentAccuracy => '정확도';

  @override
  String get assessmentCompleteness => '완성도';

  @override
  String get assessmentFluency => '유창함';

  @override
  String get assessmentProsody => '운율';

  @override
  String get assessmentPronunciationAnalysis => '발음 분석';

  @override
  String get assessmentAccuracyScore => '정확도 점수';

  @override
  String get assessmentSyllables => '음절';

  @override
  String get assessmentPhonemes => '음소';

  @override
  String get assessmentNoRecording => '녹음 파일이 없거나 비어 있습니다.';

  @override
  String get assessmentNoResultSummary => '이 테이크에 대한 상세 점수가 없습니다.';

  @override
  String assessmentRunFailed(String reason) {
    return '평가를 실행할 수 없습니다: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => '누락';

  @override
  String get assessmentErrorTypeInsertion => '추가';

  @override
  String get assessmentErrorTypeMispronunciation => '오발음';

  @override
  String get assessmentErrorTypeUnexpectedBreak => '예상치 못한 끊김';

  @override
  String get assessmentErrorTypeMissingBreak => '누락된 끊김';

  @override
  String get assessmentErrorTypeMonotone => '단조로움';

  @override
  String get assessmentErrorTypeCorrect => '정답';

  @override
  String get assessmentErrorExplOmission => '이 단어가 있어야 하지만 감지되지 않았습니다.';

  @override
  String get assessmentErrorExplInsertion => '원문에 없는 단어가 추가로 감지되었습니다.';

  @override
  String get assessmentErrorExplMispronunciation => '이 단어를 잘못 발음했을 수 있습니다.';

  @override
  String get assessmentErrorExplUnexpectedBreak =>
      '이 단어 앞에서 예상치 못한 일시 정지가 감지되었습니다.';

  @override
  String get assessmentErrorExplMissingBreak => '이 단어 앞의 예상 일시 정지가 감지되지 않았습니다.';

  @override
  String get assessmentErrorExplMonotone => '피치 변화가 예상보다 작았습니다.';

  @override
  String get assessmentErrorExplCorrect => '이 단어에서는 문제가 감지되지 않았습니다.';

  @override
  String get assessmentEmptyReference => '원본 텍스트가 비어 있습니다.';

  @override
  String get assessmentInvalidStored => '저장된 평가 데이터를 읽을 수 없습니다.';

  @override
  String get authSignInTitle => 'Enjoy에 오신 것을 환영합니다';

  @override
  String get authSignInSubtitle =>
      '로그인하여 라이브러리를 동기화하고, 학습 진행 상황을 추적하고, 중단한 곳부터 이어가세요.';

  @override
  String get authBrandHeadline => '먼저 원음, 그다음 내 목소리.';

  @override
  String get authBrandBody => '줄별로 듣고 문장마다 따라 말하며 얼마나 가까운지 들어 보세요.';

  @override
  String get authSignInCta => '계속';

  @override
  String get authContinueWithGoogle => 'Google로 계속하기';

  @override
  String get authContinueWithApple => 'Apple로 계속하기';

  @override
  String get authContinueWithEmail => '이메일로 계속하기';

  @override
  String get authOtherSignInOptions => '다른 로그인 옵션';

  @override
  String get authOrDivider => '또는';

  @override
  String get authEmailPrompt => '이메일로 1회용 코드를 보내드립니다.';

  @override
  String get authEmailLabel => '이메일';

  @override
  String get authEmailInvalid => '유효한 이메일 주소를 입력하세요.';

  @override
  String get authSendOtp => '코드 보내기';

  @override
  String get authOtpTitle => '인증 코드 입력';

  @override
  String authOtpSentTo(String email) {
    return '$email(으)로 코드를 보냈습니다';
  }

  @override
  String get authOtpLabel => '6자리 코드';

  @override
  String get authOtpInputSemantics => '일회용 패스코드';

  @override
  String get authVerifyOtp => '인증';

  @override
  String get authOtpResend => '코드 다시 보내기';

  @override
  String authOtpResendIn(int seconds) {
    return '$seconds초 후 다시 보내기';
  }

  @override
  String get authChangeEmail => '이메일 변경';

  @override
  String get authOtpResumeTitle => '로그인 완료';

  @override
  String authOtpResumeSubtitle(String email) {
    return '$email(으)로 보낸 인증 코드를 입력하세요';
  }

  @override
  String get authOtpResumeAction => '인증 계속하기';

  @override
  String get authWebSignInWaiting => '브라우저에서 로그인을 완료하세요…';

  @override
  String get authWaitingForApproval => '로그인 마무리 중…';

  @override
  String get authCancel => '취소';

  @override
  String get authSignedInSuccess => '로그인되었습니다';

  @override
  String get authReloadSignInPage => '로그인 페이지 새로고침';

  @override
  String get authOpenInSystemBrowser => '시스템 브라우저에서 열기';

  @override
  String get authSignOut => '로그아웃';

  @override
  String get profileTitle => '프로필';

  @override
  String get profileRefreshTooltip => '프로필 새로고침';

  @override
  String get profileFieldName => '사용자 이름';

  @override
  String get profileFieldEmail => '이메일';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'Mixin ID';

  @override
  String get profileMixinNotLinked => '연결 안 됨';

  @override
  String get profileEditTitle => '프로필 편집';

  @override
  String get profileEditEntry => '프로필 편집';

  @override
  String get profileEditEntryHint => '사용자 이름, 아바타, 계정 ID';

  @override
  String get profileChangeAvatar => '아바타 변경';

  @override
  String get profileAvatarTooLarge => '아바타는 2MB 이하여야 합니다';

  @override
  String get profileAvatarUnsupportedType => '아바타는 JPEG, PNG 또는 WebP여야 합니다';

  @override
  String get profileAvatarEmpty => '업로드할 이미지 선택';

  @override
  String get profileAvatarUploadFailed => '아바타를 업로드할 수 없습니다. 다시 시도하세요.';

  @override
  String get profileCopied => '복사됨';

  @override
  String get profileFieldGoal => '일일 목표 (분)';

  @override
  String get profileFieldLearningLanguage => '학습 언어';

  @override
  String get profileFieldNativeLanguage => '모국어';

  @override
  String get profileFieldRequired => '필수';

  @override
  String get profileSave => '저장';

  @override
  String get profileSaveSuccess => '프로필이 저장되었습니다';

  @override
  String get profileSubscriptionFree => '무료';

  @override
  String get profileSubscriptionPro => 'Pro';

  @override
  String profileCreditsAvailable(String available, String limit) {
    return '오늘 크레딧: $available / $limit';
  }

  @override
  String get profileStatTodayTitle => '오늘';

  @override
  String get profileStatWeekTitle => '이번 주';

  @override
  String get profileStatMonthTitle => '이번 달';

  @override
  String get profileSectionPractice => '연습';

  @override
  String get profileSectionPracticeHint => '계정에서 동기화된 연습 시간';

  @override
  String get profileCreditsUsageTile => '크레딧 사용량';

  @override
  String get profileCreditsUsageSubtitle => '계정의 AI 크레딧 사용 내역 보기';

  @override
  String get profileSectionAccount => '계정';

  @override
  String get profileSectionAccountHint => '일일 크레딧과 사용 기록';

  @override
  String get profileSectionPreferences => '환경 설정';

  @override
  String get profileSectionPreferencesHint => '일일 목표와 언어 설정';

  @override
  String get profileSignOutConfirmTitle => '로그아웃할까요?';

  @override
  String get profileSignOutConfirmMessage => '동기화와 AI 기능을 사용하려면 다시 로그인해야 합니다.';

  @override
  String get profileSubscriptionTile => '구독';

  @override
  String get profileSubscriptionSubtitle => '내 요금제를 보고 Pro로 업그레이드';

  @override
  String get subscriptionTitle => '구독';

  @override
  String get subscriptionDescription => '구독 요금제와 Pro 혜택 관리';

  @override
  String get subscriptionErrorLoading => '구독 상태를 불러오지 못했습니다';

  @override
  String get subscriptionStatusCardTitle => '구독 상태';

  @override
  String get subscriptionCurrentPlan => '현재 요금제';

  @override
  String get subscriptionStatusTier => '등급';

  @override
  String get subscriptionStatusActive => '상태';

  @override
  String get subscriptionActive => '활성';

  @override
  String get subscriptionInactive => '비활성';

  @override
  String get subscriptionStatusExpiration => '만료';

  @override
  String get subscriptionNeverExpires => '만료 없음';

  @override
  String subscriptionExpiresOn(String date) {
    return '$date에 만료';
  }

  @override
  String get subscriptionStatusCreditsLimit => '일일 크레딧 한도';

  @override
  String subscriptionDailyCredits(String count) {
    return '크레딧 $count개';
  }

  @override
  String get subscriptionTierComparisonTitle => '요금제 선택';

  @override
  String get subscriptionTierFreeName => '무료';

  @override
  String get subscriptionTierFreeDescription => '가벼운 사용에 딱 맞음';

  @override
  String get subscriptionTierFreePrice => '무료';

  @override
  String get subscriptionTierLiteName => 'Lite';

  @override
  String get subscriptionTierLiteDescription => '매일 학습하는 분께';

  @override
  String get subscriptionTierProName => 'Pro';

  @override
  String get subscriptionTierProDescription => '열심히 학습하는 분께';

  @override
  String get subscriptionFeatureTranslation => '번역';

  @override
  String get subscriptionFeatureSmartTranslation => '스마트 번역';

  @override
  String get subscriptionFeatureDictionary => '사전';

  @override
  String get subscriptionFeatureAsr => '음성 인식';

  @override
  String get subscriptionFeatureTts => '음성 합성';

  @override
  String get subscriptionFeatureAssessment => '발음 평가';

  @override
  String get subscriptionFeaturePaidFlashcards => '단어 카드 다운로드';

  @override
  String get subscriptionFeaturePaidMoreComing => '더 많은 기능 제공 예정';

  @override
  String get subscriptionUpgrade => 'Pro로 업그레이드';

  @override
  String get subscriptionUpgradeShort => '업그레이드';

  @override
  String get subscriptionRecommendedPlan => '추천';

  @override
  String get subscriptionExtend => '구독 연장';

  @override
  String get subscriptionPurchaseTitle => 'Pro 구독 구매';

  @override
  String get subscriptionPurchaseSelectDuration => '기간 선택';

  @override
  String get subscriptionPurchaseDuration => '기간';

  @override
  String get subscriptionPurchaseOneMonth => '1개월';

  @override
  String get subscriptionPurchaseOneSeason => '1시즌';

  @override
  String get subscriptionPurchaseOneYear => '1년';

  @override
  String get subscriptionPurchaseCustomDuration => '사용자 지정';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => '개월 수';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => '1~12개월 사이로 입력하세요';

  @override
  String subscriptionPurchaseMonths(int count) {
    return '$count개월';
  }

  @override
  String get subscriptionPurchasePaymentMethod => '결제 수단';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => '암호화폐';

  @override
  String get subscriptionPaymentMethodCard => '카드';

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
  String get subscriptionPaymentMethodAndMore => '등';

  @override
  String get subscriptionTotalPriceLabel => '합계';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => '결제로 이동';

  @override
  String get subscriptionRedirectingToPayment => '결제 페이지로 이동 중…';

  @override
  String get subscriptionPaymentUrlMissing => '결제 URL을 사용할 수 없습니다';

  @override
  String get subscriptionPaymentLaunchFailed => '결제 페이지를 열 수 없습니다';

  @override
  String get subscriptionPurchaseFailed => '구매에 실패했습니다';

  @override
  String get subscriptionMobilePurchaseTitle => '모바일 구매 곧 제공 예정';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'iOS와 Android 인앱 구매는 아직 사용할 수 없습니다. 웹이나 데스크톱 앱에서 이미 Pro를 보유하고 있다면 상태가 위에 표시됩니다.';

  @override
  String get subscriptionCreditsLimitMessage =>
      'AI 크레딧 한도에 도달했습니다. 더 높은 한도를 위해 업그레이드하세요.';

  @override
  String get subscriptionViewPlans => '요금제 보기';

  @override
  String get subscriptionUpgradedToPro => '이제 Pro입니다. 즐기세요!';

  @override
  String get subscriptionVerifyingUpgrade => '업그레이드 확인 중…';

  @override
  String get subscriptionVerifyTimeout =>
      '아직 업그레이드를 확인하지 못했습니다. 백그라운드에서 계속 확인합니다.';

  @override
  String get creditsUsageTitle => '크레딧 사용량';

  @override
  String get creditsUsageDescription => 'Enjoy AI 워커의 크레딧 확인 기록 (UTC 날짜)입니다.';

  @override
  String get creditsUsageStartDate => '시작 날짜';

  @override
  String get creditsUsageEndDate => '종료 날짜';

  @override
  String get creditsUsageServiceType => '서비스';

  @override
  String get creditsUsageClearFilters => '필터 지우기';

  @override
  String get creditsUsageError => '사용량을 불러올 수 없습니다';

  @override
  String get creditsUsageErrorDescription =>
      'Settings에서 네트워크와 AI API 베이스 URL을 확인하세요.';

  @override
  String get creditsUsageRetry => '다시 시도';

  @override
  String get creditsUsageNoRecords => '기록 없음';

  @override
  String get creditsUsageNoRecordsWithFilters => '필터를 변경하거나 지워 보세요.';

  @override
  String get creditsUsageNoRecordsDescription =>
      '로그인 상태에서 AI 기능을 사용하면 여기에 사용량이 표시됩니다.';

  @override
  String get creditsUsageTableDate => '날짜';

  @override
  String get creditsUsageTableTime => '시간';

  @override
  String get creditsUsageTableService => '서비스';

  @override
  String get creditsUsageTableTier => '등급';

  @override
  String get creditsUsageTableRequired => '필수';

  @override
  String get creditsUsageTableUsedBefore => '사용 전';

  @override
  String get creditsUsageTableUsedAfter => '사용 후';

  @override
  String get creditsUsageTableStatus => '상태';

  @override
  String get creditsUsageAllowed => '허용됨';

  @override
  String get creditsUsageDenied => '거부됨';

  @override
  String creditsUsagePageInfo(int page) {
    return '페이지 $page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '$count개 표시 중';
  }

  @override
  String get creditsUsagePrevious => '이전';

  @override
  String get creditsUsageNext => '다음';

  @override
  String get creditsServiceTypeAll => '전체';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => '번역';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => '평가';

  @override
  String get settingsSectionSyncHint => '업로드 대기열, 오프라인 상태, 수동 동기화';

  @override
  String get settingsSectionAppearanceLanguageHint => '테마와 읽고 배우고 말하는 언어';

  @override
  String get hotkeysSectionKeyboardHint => '단축키 참조 및 사용자 지정';

  @override
  String get settingsSectionAdvancedHint => 'API 엔드포인트와 실험 기능 토글';

  @override
  String get settingsSectionDeveloperHint => '진단과 내부 도구';

  @override
  String get settingsSectionAboutHint => '버전, 라이선스, 링크';

  @override
  String get settingsSectionSync => '클라우드 동기화';

  @override
  String get syncSettingsTileTitle => '동기화 상태';

  @override
  String get syncSettingsTileSubtitleSignedOut => '라이브러리와 녹음을 동기화하려면 로그인하세요';

  @override
  String get syncSettingsTileSubtitleUpToDate => '최신 상태';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable개 대기 중 · $failed개 실패';
  }

  @override
  String get syncScreenTitle => '동기화 상태';

  @override
  String get syncScreenLastSyncLabel => '마지막 동기화 성공';

  @override
  String get syncScreenLastSyncNever => '없음';

  @override
  String get syncScreenStatRetryable => '업로드 대기 중';

  @override
  String get syncScreenStatFailed => '영구 실패';

  @override
  String get syncScreenSyncNow => '지금 동기화';

  @override
  String get syncScreenRetryFailed => '실패한 항목 다시 시도';

  @override
  String get syncScreenRepullVocabulary => '단어장 다시 가져오기';

  @override
  String get syncScreenSignedOutBody => 'Enjoy 계정으로 로그인하여 기기 간 메타데이터를 동기화하세요.';

  @override
  String get syncScreenGoSignIn => '로그인';

  @override
  String get cloudScreenTitle => '클라우드';

  @override
  String get cloudTabAudio => '오디오';

  @override
  String get cloudTabVideo => '비디오';

  @override
  String get cloudSignedOutBody => 'Enjoy 계정에 저장된 미디어를 보려면 로그인하세요.';

  @override
  String get cloudAddToLibrary => '라이브러리에 추가';

  @override
  String get cloudAlreadyInLibrary => '이미 라이브러리에 있음';

  @override
  String get cloudAddedToLibrary => '로컬 라이브러리에 추가되었습니다.';

  @override
  String get cloudEmpty => '이 목록에 항목이 없습니다.';

  @override
  String get cloudHasMediaUrlHint => '열면 저장한 URL에서 스트리밍합니다.';

  @override
  String get cloudNoMediaUrlHint =>
      '원격 파일 URL이 없습니다. 이 항목을 열면 플레이어에서 파일을 찾아보세요.';

  @override
  String get cloudRefreshTooltip => '이 탭 새로고침';

  @override
  String get cloudAddToLibraryTooltip => '라이브러리에 추가';

  @override
  String get cloudEmptyAudioTitle => '아직 클라우드 오디오가 없습니다';

  @override
  String get cloudEmptyAudioSubtitle => '로그인 중에 저장한 항목이 여기에 표시됩니다.';

  @override
  String get cloudEmptyVideoTitle => '아직 클라우드 비디오가 없습니다';

  @override
  String get cloudEmptyVideoSubtitle => '로그인 중에 저장한 항목이 여기에 표시됩니다.';

  @override
  String get syncSnackSuccess => '동기화가 성공적으로 완료되었습니다.';

  @override
  String syncSnackIssues(int synced, int failed) {
    return '동기화 완료: $synced개 성공, $failed개 실패.';
  }

  @override
  String get syncQueueDetails => '대기열 상세';

  @override
  String get syncQueueEmpty => '대기열에 아무것도 없습니다.';

  @override
  String get settingsSectionAdvanced => '고급';

  @override
  String get settingsApiBaseUrl => 'API 베이스 URL';

  @override
  String get settingsApiBaseUrlHint => '예: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'API URL 저장';

  @override
  String get settingsAiApiBaseUrl => 'AI API 베이스 URL';

  @override
  String get settingsAiApiBaseUrlHint => '예: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'AI API URL 저장';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'API URL 사용';

  @override
  String get settingsAiApiBaseUrlCleared => 'AI API가 이제 메인 API URL을 따릅니다.';

  @override
  String get settingsAccountSignedOut => '로그인 안 됨';

  @override
  String get settingsAccountOpenProfile => '프로필 열기';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tier 요금제';
  }

  @override
  String get settingsAccountSignIn => '로그인';

  @override
  String get errorNetwork => '네트워크 오류';

  @override
  String get errorUnauthorized => '세션이 만료되었습니다. 다시 로그인하세요';

  @override
  String get communityActivity => '커뮤니티 활동';

  @override
  String get communityToday => '오늘의 커뮤니티';

  @override
  String get homeRecordingsToday => '녹음';

  @override
  String get homePracticeTime => '연습 시간';

  @override
  String get homeActiveLearners => '활성 학습자';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count명이 학습 중',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => '활성 사용자 없음';

  @override
  String get homeTodaysGoal => '오늘의 목표';

  @override
  String get homeMinutes => '분';

  @override
  String get homeCompleted => '완료';

  @override
  String get homeGoalCompleted => '목표 달성! 잘했어요!';

  @override
  String get homeGoalAlmostThere => '거의 다 왔어요! 계속하세요!';

  @override
  String get homeGoalHalfway => '절반 왔어요! 할 수 있어요!';

  @override
  String get homeGoalGoodStart => '좋은 시작! 계속 연습하세요!';

  @override
  String get homeGoalJustStarted => '방금 시작! 1분이 소중합니다!';

  @override
  String get homeGoalStartNow => '지금 바로 연습을 시작하세요!';

  @override
  String get mediaLocateTitle => '미디어 파일 찾기';

  @override
  String get mediaLocateBody =>
      '이 항목은 다른 기기에서 추가되었습니다. 이 컴퓨터에서 같은 파일을 선택하세요. 안전한 지문으로 라이브러리 항목과 일치하는지 확인합니다.';

  @override
  String get mediaLocateChooseFile => '파일 선택';

  @override
  String get mediaLocateHashMismatch =>
      '그 파일은 이 항목과 일치하지 않습니다. 올바른 파일을 선택했는지 확인하세요.';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return '예상 크기: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => '예상 크기: 알 수 없음';

  @override
  String get libraryDeleteMediaTitle => '라이브러리에서 삭제할까요?';

  @override
  String libraryDeleteMediaMessage(String title) {
    return '\"$title\"을(를) 이 기기에서 제거합니다. 되돌릴 수 없습니다.';
  }

  @override
  String get libraryDeleteMediaTooltip => '라이브러리에서 삭제';

  @override
  String get libraryMediaDeleted => '라이브러리에서 제거되었습니다.';

  @override
  String get libraryDeleteMediaFailed => '이 항목을 제거할 수 없습니다.';

  @override
  String get cloudSyncBadgeSynced => '클라우드에 동기화됨';

  @override
  String get cloudSyncBadgePending => '동기화 대기 중';

  @override
  String get cloudSyncBadgeLocalOnly => '로컬 전용';

  @override
  String get settingsSectionDeveloper => '개발자';

  @override
  String get settingsAiPlaygroundTileTitle => 'AI 플레이그라운드';

  @override
  String get settingsAiPlaygroundTileSubtitle => 'ASR, 채팅, 번역, 사전 API 연습';

  @override
  String get aiPlaygroundTitle => 'AI 플레이그라운드';

  @override
  String get aiPlaygroundIntro =>
      'Enjoy 클라우드나 Settings → AI providers의 BYOK 자격 증명으로 AI 기능을 연습하세요. 번역과 사전은 LLM 제공자를 따릅니다.';

  @override
  String get aiPlaygroundActiveProviders => '활성 제공자';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => '오디오 파일 선택';

  @override
  String get aiPlaygroundTranscribe => '전사';

  @override
  String get aiPlaygroundChatSystem => '시스템 (선택 사항)';

  @override
  String get aiPlaygroundChatUser => '사용자 메시지';

  @override
  String get aiPlaygroundSendChat => '채팅 보내기';

  @override
  String get aiPlaygroundTranslateSource => '원본 언어';

  @override
  String get aiPlaygroundTranslateTarget => '대상 언어';

  @override
  String get aiPlaygroundTranslateText => '번역할 텍스트';

  @override
  String get aiPlaygroundTranslate => '번역';

  @override
  String get aiPlaygroundDictWord => '단어';

  @override
  String get aiPlaygroundDictSource => '원본 언어';

  @override
  String get aiPlaygroundDictTarget => '대상 언어';

  @override
  String get aiPlaygroundDictLookup => '사전 조회';

  @override
  String get aiPlaygroundAssessmentReference => '참조 텍스트 (말한 내용)';

  @override
  String get aiPlaygroundAssessmentLanguage => '언어 (예: en, en-US)';

  @override
  String get aiPlaygroundAssess => '발음 평가 실행';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS는 아직 연결되지 않았습니다. 합성용 TTS BYOK는 AI providers에서 설정하세요. 평가는 위에 표시된 제공자를 사용합니다.';

  @override
  String get aiPlaygroundOutput => '출력';

  @override
  String get aiPlaygroundClearOutput => '출력 지우기';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => '채팅';

  @override
  String get aiPlaygroundSectionTranslation => '번역';

  @override
  String get aiPlaygroundSectionDictionary => '사전';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / 평가';

  @override
  String get youtubePasteFromClipboard => '붙여넣기';

  @override
  String get settingsSubtitle => '공부 방식에 맞게 Enjoy를 조정하세요.';

  @override
  String get settingsAuthLoadFailed =>
      '계정을 새로고침할 수 없습니다. 연결 상태를 확인하고 다시 시도하세요.';

  @override
  String get settingsSectionAppearanceLanguage => '모양 및 언어';

  @override
  String get settingsAppearanceTheme => '테마';

  @override
  String get settingsAppearanceThemeValue => '다크 · 시네마틱';

  @override
  String get settingsAppearanceThemeSystem => '시스템';

  @override
  String get settingsAppearanceThemeLight => '라이트';

  @override
  String get settingsAppearanceThemeDark => '다크';

  @override
  String get settingsAppearanceDisplayLanguage => '표시 언어';

  @override
  String get settingsAppearanceLearningLanguage => '학습 언어';

  @override
  String get settingsAppearanceNativeLanguage => '모국어';

  @override
  String get settingsAppearanceSyncedFromProfile => '계정 프로필에서 동기화됨';

  @override
  String get settingsLanguageSubtitleSignedIn =>
      '온라인 상태일 때 Enjoy 프로필도 업데이트합니다.';

  @override
  String get settingsLanguageSubtitleDeviceOnly => '로그인할 때까지 이 기기에 저장됩니다.';

  @override
  String get settingsNativeLanguageGateSubtitle =>
      '학습 언어에 사용할 수 있는 모국어가 하나뿐입니다.';

  @override
  String get settingsLanguageOptionEnUs => '영어 (미국)';

  @override
  String get settingsLanguageOptionEnGb => '영어 (영국)';

  @override
  String get settingsLanguageOptionJaJp => '일본어';

  @override
  String get settingsLanguageOptionKoKr => '한국어';

  @override
  String get settingsLanguageOptionEsEs => '스페인어 (스페인)';

  @override
  String get settingsLanguageOptionEsMx => '스페인어 (멕시코)';

  @override
  String get settingsLanguageOptionFrFr => '프랑스어 (프랑스)';

  @override
  String get settingsLanguageOptionFrCa => '프랑스어 (캐나다)';

  @override
  String get settingsLanguageOptionZhCn => '중국어 (간체)';

  @override
  String get settingsLanguageOptionArEg => '아랍어 (이집트)';

  @override
  String get settingsLanguageOptionArSa => '아랍어 (사우디아라비아)';

  @override
  String get settingsLanguageOptionNbNo => '노르웨이어 (보크몰)';

  @override
  String get settingsLearningLanguageSubtitle => 'Discover와 가져오기 제안의 기본 언어입니다.';

  @override
  String get settingsLanguagePickerTitleLearning => '학습 언어';

  @override
  String get mediaLanguageUnknown => '알 수 없음';

  @override
  String get mediaLanguagePickerTitle => '콘텐츠 언어';

  @override
  String get mediaEditLanguage => '언어 편집';

  @override
  String get mediaSetLanguageAction => '언어 설정';

  @override
  String get mediaLanguageUpdated => '언어가 업데이트되었습니다.';

  @override
  String get mediaLanguageUpdateFailed => '언어를 업데이트할 수 없습니다.';

  @override
  String get mediaEditDetails => '상세 정보 편집';

  @override
  String get mediaDetailsTitleLabel => '제목';

  @override
  String get mediaDetailsSave => '저장';

  @override
  String get mediaDetailsUpdated => '상세 정보가 업데이트되었습니다.';

  @override
  String get mediaDetailsUpdateFailed => '상세 정보를 업데이트할 수 없습니다.';

  @override
  String get mediaDetailsMissing => '이 항목은 더 이상 라이브러리에 없습니다.';

  @override
  String get assessmentUnavailableLanguage => '이 언어에서는 발음 평가를 사용할 수 없습니다.';

  @override
  String get discoverLanguageFilterAll => '모든 언어';

  @override
  String get discoverLanguageFilterLabel => '언어';

  @override
  String get settingsNativeMustDifferHint => '학습 언어와 달라야 합니다.';

  @override
  String get settingsLanguagePickerTitleDisplay => '표시 언어';

  @override
  String get settingsLanguagePickerTitleNative => '모국어';

  @override
  String get profileFieldDisplayLanguage => '표시 언어';

  @override
  String get profileLearningLanguageReadOnly => '학습 중인 언어를 선택하세요.';

  @override
  String get settingsKeyboardOpenCheatsheet => '단축키 치트시트 열기';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle => '모든 단축키를 둘러보고 사용자 지정하세요';

  @override
  String get settingsKeyboardCustomizeTitle => '단축키 사용자 지정';

  @override
  String hotkeysHelpSubtitle(String key) {
    return '이 목록을 열려면 언제든지 $key를 누르세요.';
  }

  @override
  String get hotkeysHelpSearchHint => '단축키 검색';

  @override
  String get hotkeysHelpEmpty => '일치하는 단축키 없음';

  @override
  String get hotkeysHelpCustomize => '단축키 사용자 지정';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return '행을 탭하여 변경하세요. 언제든지 $key를 누르세요.';
  }

  @override
  String get hotkeysFilterHint => '단축키 필터';

  @override
  String get hotkeysResetTooltip => '이 단축키 초기화';

  @override
  String get hotkeysEditTooltip => '단축키 변경';

  @override
  String get settingsAboutMadeWithCare => '언어 학습자를 위해 정성껏 만들었습니다.';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => '오픈 소스';

  @override
  String get settingsAboutOpenSourceSubtitle => 'GitHub에서 소스 코드 보기';

  @override
  String get settingsAboutContactTitle => '개발자에게 문의';

  @override
  String get settingsAboutContactSubtitle => '피드백을 보내거나 버그를 직접 신고하세요';

  @override
  String get settingsAboutContactEmailLabel => '이메일';

  @override
  String get settingsAboutContactWeChatLabel => 'WeChat';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail => '이메일을 클립보드에 복사했습니다';

  @override
  String get settingsAboutContactCopiedWeChat => 'WeChat ID를 클립보드에 복사했습니다';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID를 클립보드에 복사했습니다';

  @override
  String get settingsDiagnosticsLoggingTitle => '진단 로깅';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'YouTube, 동기화, 로그인 문제에 대한 추가 상세 기록';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      '로그는 내보내기 전까지 이 기기에 남아 있습니다. 토큰과 쿠키는 삭제 처리됩니다.';

  @override
  String get settingsDiagnosticsExportTitle => '진단 보고서 내보내기';

  @override
  String get settingsDiagnosticsExportSubtitle => '지원을 위해 최근 로그 zip 저장';

  @override
  String get settingsDiagnosticsExportSuccess => '진단 보고서가 저장되었습니다.';

  @override
  String get settingsDiagnosticsExportError => '진단 보고서를 내보낼 수 없습니다.';

  @override
  String get settingsCheckForUpdatesTitle => '업데이트 확인';

  @override
  String get settingsCheckForUpdatesSubtitle => '더 새로운 직접 다운로드 빌드가 있는지 확인';

  @override
  String get updateAvailableTitle => '업데이트 사용 가능';

  @override
  String get updateAvailableBadgeSemantics => '업데이트 사용 가능';

  @override
  String get updateMandatoryTitle => '업데이트 필요';

  @override
  String updateVersionLine(String current, String latest) {
    return '설치됨 $current → $latest';
  }

  @override
  String get updateNow => '지금 업데이트';

  @override
  String get updateLater => '나중에';

  @override
  String get updateDismiss => '닫기';

  @override
  String get updateCancel => '취소';

  @override
  String get updateRetry => '다시 시도';

  @override
  String get updatePreparing => '다운로드 준비 중…';

  @override
  String updateDownloading(int percent) {
    return '업데이트 다운로드 중… $percent%';
  }

  @override
  String get updateVerifying => '다운로드 확인 중…';

  @override
  String get updateOpeningInstaller => '설치 프로그램 여는 중…';

  @override
  String get updateErrorDownload => '다운로드에 실패했습니다. 연결 상태를 확인하고 다시 시도하세요.';

  @override
  String get updateErrorChecksum => '다운로드가 손상되었습니다. 다시 시도하세요.';

  @override
  String get updateErrorPermission =>
      '설치 권한이 거부되었습니다. 시스템 설정에서 이 앱의 설치를 허용한 뒤 다시 시도하세요.';

  @override
  String get updateErrorAlreadyRunning => '업데이트 다운로드가 이미 진행 중입니다.';

  @override
  String get updateErrorInstallation => '설치 프로그램을 열 수 없습니다. 다시 시도하세요.';

  @override
  String get updateErrorGeneric => '업데이트에 실패했습니다. 다시 시도하세요.';

  @override
  String get updateUpToDate => '최신 버전입니다.';

  @override
  String get updateCheckOffline => '업데이트를 확인할 수 없습니다. 연결 상태를 확인하세요.';

  @override
  String get updateStoreChannelHint =>
      '이 빌드는 TestFlight 또는 Play 스토어에서 가져왔습니다. 업데이트는 스토어가 처리합니다.';

  @override
  String get lookupSheetTitle => '조회';

  @override
  String get lookupSectionTranslation => '번역';

  @override
  String get lookupSectionContextualTranslation => '문맥 번역';

  @override
  String get lookupSectionDictionary => '정의';

  @override
  String get lookupLoading => '로딩 중…';

  @override
  String get lookupErrorRetry => '다시 시도';

  @override
  String get lookupEmpty => '결과 없음.';

  @override
  String get lookupLemma => '표제어';

  @override
  String get lookupIpa => 'IPA';

  @override
  String get lookupExamples => '예문';

  @override
  String get lookupClose => '닫기';

  @override
  String get lookupCopy => '복사';

  @override
  String get lookupCopySuccess => '클립보드에 복사했습니다';

  @override
  String get lookupTapToExpand => '펼치면 로드됩니다';

  @override
  String get lookupSourceLanguage => '원본 언어';

  @override
  String get lookupTargetLanguage => '대상 언어';

  @override
  String get lookupSwapLanguages => '언어 교환';

  @override
  String get lookupPickSourceTitle => '원본 언어 선택';

  @override
  String get lookupPickTargetTitle => '대상 언어 선택';

  @override
  String get lookupRefresh => '새로고침';

  @override
  String get lookupCloudRequiresSignIn =>
      '클라우드 사전, 번역, 문맥 번역을 사용하려면 Settings에서 로그인하세요.';

  @override
  String get lookupLanguageEnUs => 'English';

  @override
  String get lookupLanguageEnGb => '영어 (영국)';

  @override
  String get lookupLanguageZhCn => '中文';

  @override
  String get lookupLanguageJaJp => '日本語';

  @override
  String get lookupLanguageKoKr => '한국어';

  @override
  String get lookupLanguageEsEs => 'Español (España)';

  @override
  String get lookupLanguageEsMx => 'Español (México)';

  @override
  String get lookupLanguageFrFr => 'Français (France)';

  @override
  String get lookupLanguageFrCa => 'Français (Canada)';

  @override
  String get lookupLanguageDeDe => 'Deutsch';

  @override
  String get lookupLanguageItIt => 'Italiano';

  @override
  String get lookupLanguagePtBr => 'Português (Brasil)';

  @override
  String get lookupLanguagePtPt => 'Português (Portugal)';

  @override
  String get lookupLanguageRuRu => 'Русский';

  @override
  String get lookupSourceResetToLearning => '원본 언어가 학습 기본값으로 초기화되었습니다';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '오늘 $n개 남음';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return '거의 소진 — 오늘 $n개 남음';
  }

  @override
  String get vocabularyAddToVocabulary => '단어장에 추가';

  @override
  String get vocabularyAddContext => '문맥 추가';

  @override
  String get vocabularyAlreadyInVocabulary => '이미 단어장에 있음';

  @override
  String get vocabularyAdding => '추가 중…';

  @override
  String get vocabularyAddWord => '단어 추가';

  @override
  String get vocabularyAddWordDescription => '나중에 복습할 단어를 추가하세요. 문맥이 필요 없습니다.';

  @override
  String get vocabularyAddWordPlaceholder => '단어를 입력하세요…';

  @override
  String get vocabularyWordAdded => '단어가 추가되었습니다';

  @override
  String get vocabularyAddWordFailed => '단어를 추가할 수 없습니다.';

  @override
  String get vocabularyRemoving => '제거 중…';

  @override
  String get vocabularyConfirmDeleteTitle => '단어장에서 제거할까요?';

  @override
  String get vocabularyConfirmDeleteBody => '단어와 모든 문맥이 삭제됩니다.';

  @override
  String get vocabularyCancel => '취소';

  @override
  String get vocabularyDelete => '삭제';

  @override
  String get vocabularyTitle => '단어장';

  @override
  String get vocabularyProfileEntry => '단어장';

  @override
  String get vocabularyProfileEntryHint => '저장한 단어와 플래시카드 복습';

  @override
  String get vocabularyReview => '복습';

  @override
  String get vocabularyAllWords => '모든 단어';

  @override
  String get vocabularyTotal => '합계';

  @override
  String get vocabularyDue => '복습 예정';

  @override
  String get vocabularyStatusNew => '새 단어';

  @override
  String get vocabularyStatusLearning => '학습 중';

  @override
  String get vocabularyStatusReviewing => '복습 중';

  @override
  String get vocabularyStatusMastered => '마스터함';

  @override
  String get vocabularyNoWords => '아직 단어가 없습니다';

  @override
  String get vocabularyNoWordsDescription =>
      '단어를 직접 입력해 추가하거나, 스크립트에서 텍스트를 선택해 문맥과 함께 저장하세요.';

  @override
  String get vocabularyNoDueItems => '지금 복습할 것이 없습니다';

  @override
  String get vocabularyNoDueItemsDescription =>
      '전체 단어, 상태별, 언어별, 무작위 세트로 사용자 지정 복습을 시작할 수 있습니다.';

  @override
  String get vocabularyNoMatches => '일치하는 단어 없음';

  @override
  String get vocabularyNoMatchesDescription =>
      '다른 검색어를 사용하거나 상태·언어 필터를 지워 보세요.';

  @override
  String get vocabularyListLoadFailed => '단어장을 불러올 수 없습니다.';

  @override
  String get vocabularyCustomReview => '사용자 지정 복습';

  @override
  String get vocabularySelectReviewItems => '복습할 내용 선택';

  @override
  String get vocabularyReviewDueItems => '복습 예정 항목';

  @override
  String get vocabularyReviewDueHint => '오늘 또는 이전에 예정된 단어';

  @override
  String get vocabularyReviewAll => '모든 단어';

  @override
  String get vocabularyReviewAllHint => '단어장의 모든 단어 복습';

  @override
  String get vocabularyReviewByStatus => '상태별';

  @override
  String get vocabularyReviewByStatusHint => '새 단어, 학습 중, 복습 중, 마스터함에 집중';

  @override
  String get vocabularyReviewByLanguage => '언어별';

  @override
  String get vocabularyReviewByLanguageHint => '세션을 원본 언어 하나로 제한';

  @override
  String get vocabularyReviewRandom => '무작위';

  @override
  String get vocabularyReviewRandomHint => '섞어서 짧은 연습 세트 가져오기';

  @override
  String get vocabularyNumberOfWords => '단어 수';

  @override
  String vocabularyQueueCount(int count) {
    return '단어 $count개';
  }

  @override
  String get vocabularyStartReview => '복습 시작';

  @override
  String get vocabularyEmptyQueue => '이 선택과 일치하는 단어가 없습니다.';

  @override
  String get vocabularyExitReview => '복습 종료';

  @override
  String get vocabularyHowWellDoYouKnow => '이 단어를 얼마나 잘 아나요?';

  @override
  String get vocabularyDontKnow => '모름';

  @override
  String get vocabularyKnow => '앎';

  @override
  String get vocabularyKnowWell => '잘 앎';

  @override
  String get vocabularySkip => '건너뛰기';

  @override
  String get vocabularyUndo => '실행 취소';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String vocabularyRemaining(int count) {
    return '$count개 남음';
  }

  @override
  String get vocabularyFlipBack => '뒤집어 돌아가기';

  @override
  String get vocabularyReviewComplete => '복습 완료';

  @override
  String get vocabularyReviewCompleteDescription => '잘했어요. 평가가 저장되었습니다.';

  @override
  String get vocabularyDone => '완료';

  @override
  String get vocabularySearchPlaceholder => '단어 검색';

  @override
  String get vocabularyFilterStatus => '상태';

  @override
  String get vocabularyFilterLanguage => '언어';

  @override
  String get vocabularyFilterAll => '전체';

  @override
  String get vocabularyFilters => '필터';

  @override
  String get vocabularyContext => '문맥';

  @override
  String get vocabularyDictionary => '사전';

  @override
  String get vocabularyNotes => '메모';

  @override
  String get vocabularyNotesPlaceholder => '메모 곧 제공 예정';

  @override
  String get vocabularyNoContextAvailable => '사용 가능한 문맥 없음';

  @override
  String get vocabularyAddSentence => '예문 추가(선택 사항)';

  @override
  String get vocabularySentenceAdded => '예문을 추가했습니다';

  @override
  String get vocabularyManualSource => '직접 추가';

  @override
  String get vocabularyDictionaryLoading => '사전에서 찾는 중…';

  @override
  String get vocabularyDictionaryNotAvailable => '이 단어의 뜻을 찾을 수 없습니다.';

  @override
  String get vocabularyOverdue => '기한 초과';

  @override
  String get vocabularyToday => '오늘';

  @override
  String get vocabularyTomorrow => '내일';

  @override
  String vocabularyInDays(int days) {
    return '$days일 후';
  }

  @override
  String get vocabularyKeyboardShortcuts =>
      '단축키: Space 뒤집기/돌아가기 · 1/2/3 평가 · ← 이전 · → 건너뛰기 · Esc 종료';

  @override
  String vocabularyContextsCount(int count) {
    return '문맥 $count개';
  }

  @override
  String vocabularyReviewsCount(int count) {
    return '복습 $count회';
  }

  @override
  String get vocabularyFlipHint => '탭하여 뒤집기';

  @override
  String get vocabularyPronounce => '발음 재생';

  @override
  String get vocabularyFlipHintShortcuts => 'Space 뒤집기 · 1 / 2 / 3 평가';

  @override
  String get vocabularyPlaySegment => '구간 재생';

  @override
  String get vocabularyOpenInPlayer => '플레이어에서 열기';

  @override
  String get vocabularyOpenInPlayerDescription =>
      '플레이어를 열면 이 복습 세션이 종료됩니다. 지금까지의 평가는 저장됩니다.';

  @override
  String get vocabularyShadowReading => '쉐도잉';

  @override
  String get vocabularyShadowReadingDescription =>
      '쉐도잉을 위해 플레이어로 이동할까요? 복습 세션이 종료됩니다. 지금까지의 평가는 저장됩니다.';

  @override
  String get vocabularyEchoReading => '에코 리딩';

  @override
  String get vocabularyPracticeDismiss => '연습 닫기';

  @override
  String get vocabularyPracticePause => '일시 정지';

  @override
  String get vocabularyStatsExpand => '상태별 내역 표시';

  @override
  String get vocabularyStatsCollapse => '상태별 내역 숨기기';

  @override
  String get vocabularyPreviousContext => '이전 문맥';

  @override
  String get vocabularyNextContext => '다음 문맥';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$total 중 $current';
  }

  @override
  String get vocabularyContextualTranslation => '문맥 번역';

  @override
  String get vocabularyFetchDictionary => '사전 조회';

  @override
  String get vocabularyFetchContextual => '문맥 번역';

  @override
  String get vocabularyFetching => '로딩 중…';

  @override
  String get vocabularyAiUnavailable => 'AI 조회를 사용하려면 로그인하세요';

  @override
  String get vocabularyAiFetchFailed => '불러올 수 없습니다. 온라인 상태일 때 다시 시도하세요.';

  @override
  String get vocabularyMediaUnavailable => '이 문맥에서는 미디어 작업을 사용할 수 없습니다';

  @override
  String get vocabularyMediaPlayFailed => '이 구간을 재생할 수 없습니다';

  @override
  String get vocabularyMediaOpenFailed => '이 미디어를 열 수 없습니다';

  @override
  String get vocabularyConfirmContinue => '계속';

  @override
  String get vocabularySourceLabel => '출처';

  @override
  String get vocabularyUnknownSource => '알 수 없는 출처';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '${start}s · ${duration}s';
  }

  @override
  String get vocabularyExportToAnki => 'Anki로 내보내기';

  @override
  String get vocabularyExportDialogTitle => 'Anki로 내보내기';

  @override
  String get vocabularyExport => '내보내기';

  @override
  String get vocabularyNoItemsToExport => '내보낼 항목 없음';

  @override
  String get vocabularyProRequired => 'Pro 필요';

  @override
  String get vocabularyProRequiredDescription =>
      'Anki 내보내기는 Enjoy Pro에서 사용할 수 있습니다. 업그레이드하여 단어장을 Anki CSV 카드로 내보내세요.';

  @override
  String get vocabularyUpgradeToPro => 'Pro로 업그레이드';

  @override
  String get vocabularyExportSuccess => '단어장을 내보냈습니다.';

  @override
  String get vocabularyExportError => '단어장을 내보낼 수 없습니다.';

  @override
  String get vocabularyExportCancelled => '내보내기가 취소되었습니다.';

  @override
  String get vocabularyExportSparseCacheHint =>
      '복습 중 사전과 문맥 번역이 저장되었으면 카드 뒷면이 더 풍부해집니다.';

  @override
  String get vocabularyExportProgress => '내보내는 중…';

  @override
  String get authRequiredCloudFeaturesTitle => '계정 필요';

  @override
  String get practicePosterShareTooltip => '연습 포스터 공유';

  @override
  String get practicePosterPreviewTitle => '내 연습 공유';

  @override
  String get practicePosterTagline => '쉐도잉';

  @override
  String get practicePosterStatTakes => '테이크';

  @override
  String get practicePosterStatSentences => '문장';

  @override
  String get practicePosterStatSpoken => '말한 내용';

  @override
  String get practicePosterQrHint =>
      'Enjoy Player를 다운로드하려면 스캔하세요\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => '포스터 공유';

  @override
  String get practicePosterShareLabel => '공유';

  @override
  String get practicePosterShareSuccess => '포스터가 공유되었습니다.';

  @override
  String get practicePosterSaveSuccess => '포스터가 저장되었습니다.';

  @override
  String get practicePosterExportError => '연습 포스터를 공유할 수 없습니다.';

  @override
  String get practicePosterLoadError => '이 비디오의 연습 데이터를 불러올 수 없습니다.';

  @override
  String get notFoundTitle => '페이지를 찾을 수 없습니다';

  @override
  String notFoundSubtitle(String uri) {
    return '$uri을(를) 찾을 수 없습니다.';
  }

  @override
  String get notFoundBackHome => '홈으로 돌아가기';

  @override
  String get recoveryTitle => '로컬 데이터 확인이 필요합니다';

  @override
  String get recoverySubtitle =>
      'Enjoy Player가 로컬 데이터베이스를 열 수 없습니다. 가장 흔한 원인은 부분 업데이트입니다. 데이터는 디스크에 남아 있습니다. 계속하기 전에 오류를 복사할 수 있습니다.';

  @override
  String get recoveryOpenLogs => '로그 폴더 열기';

  @override
  String get recoveryOpenLogsError => '로그 폴더를 열 수 없습니다.';

  @override
  String get recoveryCopyError => '오류 복사';

  @override
  String get recoveryCopiedToClipboard => '오류 상세를 클립보드에 복사했습니다.';

  @override
  String get recoveryResetLibrary => '로컬 라이브러리 초기화';

  @override
  String get recoveryResetLibrarySubtitle =>
      '로컬 데이터베이스를 지우고 새로 시작합니다. 클라우드 라이브러리에는 영향이 없습니다. 지우기 전에 현재 상태 백업이 애플리케이션 지원 디렉터리에 기록됩니다.';

  @override
  String get recoveryResetLibraryConfirmTitle => '로컬 라이브러리를 초기화할까요?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      '로컬 라이브러리, 녹음, 스크립트, 동기화 대기열이 영구적으로 삭제됩니다. 클라우드 라이브러리 (로그인한 경우) 는 보존됩니다. 먼저 백업이 애플리케이션 지원 디렉터리에 기록됩니다.';

  @override
  String get recoveryResetLibraryConfirmAction => '전부 초기화';

  @override
  String get recoveryResetLibraryBackupError =>
      '백업에 실패하여 로컬 데이터베이스를 지우지 않았습니다. 오류가 기록되었습니다.';

  @override
  String get recoveryResetLibrarySuccess =>
      '로컬 라이브러리가 초기화되었습니다. 데이터를 다시 불러오는 중…';

  @override
  String get recoveryResetLibraryError => '로컬 라이브러리를 초기화할 수 없습니다.';

  @override
  String get widgetErrorTitle => '문제가 발생했습니다';

  @override
  String get widgetErrorSubtitle =>
      '이 화면에서 예상치 못한 오류가 발생했습니다. 아래 상세를 복사하거나 다른 곳으로 이동해 보세요.';

  @override
  String get settingsSearchHint => '설정 검색';

  @override
  String get settingsSearchNoResultsTitle => '일치하는 설정 없음';

  @override
  String get settingsSearchNoResultsHint => '다른 단어를 사용하거나 검색을 지워 전체를 둘러보세요.';

  @override
  String get settingsSearchClear => '검색 지우기';

  @override
  String get settingsSectionExpandSemantics => '섹션 펼치기';

  @override
  String get settingsSectionCollapseSemantics => '섹션 접기';

  @override
  String get settingsSectionNeedsAttention => '주의 필요';

  @override
  String get transcriptBlurDisplayTitle => '스크립트 텍스트 숨기기';

  @override
  String get transcriptBlurToggleTooltip => '흐림 연습 (듣기에 집중)';

  @override
  String get transcriptBlurToggleOn => '듣기 집중 모드 켜짐';

  @override
  String get transcriptBlurToggleOff => '듣기 집중 모드 꺼짐';

  @override
  String get transcriptBlurEmptyTooltip => '연습할 스크립트 줄이 없습니다';

  @override
  String get transcriptBlurSemanticsOn => '흐림 연습이 켜졌습니다. 줄을 보려면 탭하거나 호버하세요.';

  @override
  String get transcriptBlurSemanticsOff => '흐림 연습이 꺼졌습니다.';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => 'Craft';

  @override
  String get craftTargetLanguageLabel => '학습 언어';

  @override
  String get craftPasteFromClipboard => '클립보드에서 붙여넣기';

  @override
  String get craftCraftingProgress => '오디오를 만드는 중…';

  @override
  String get craftSameLanguageHint => '이미 학습 언어로 보입니다.';

  @override
  String get craftOfflineBanner => '오프라인 상태입니다. Craft에는 인터넷 연결이 필요합니다.';

  @override
  String get craftSignInRequired => 'Craft를 사용하려면 로그인하세요';

  @override
  String get craftSignInCta => '로그인';

  @override
  String get craftFailureTts =>
      '텍스트를 오디오로 변환할 수 없습니다. TTS 제공자 설정을 확인하거나 다시 시도하세요.';

  @override
  String get craftFailureTranslate =>
      '텍스트를 번역할 수 없습니다. 다시 시도하거나 바로 말하기로 전환하세요.';

  @override
  String get craftFailureSave => '오디오가 생성되었지만 저장할 수 없습니다. 공간을 확보하고 다시 시도하세요.';

  @override
  String get craftOpenAiSettings => 'AI 설정 열기';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => 'Craft';

  @override
  String get craftStyleLiteral => '직역';

  @override
  String get craftStyleNatural => '자연스럽게';

  @override
  String get craftStyleCasual => '캐주얼';

  @override
  String get craftStyleFormal => '정중한';

  @override
  String get craftStyleSimplified => '간소화';

  @override
  String get craftStyleDetailed => '상세하게';

  @override
  String get craftStyleCustom => '사용자 지정';

  @override
  String get craftCopiedToClipboard => '클립보드에 복사했습니다';

  @override
  String get craftVoiceLabel => '목소리';

  @override
  String get craftCaptureStop => '중지';

  @override
  String get craftCaptureCancel => '취소';

  @override
  String get craftStyleAuto => '✨ 자동';

  @override
  String get craftFailureAsr => '목소리가 명확히 들리지 않았습니다. 다시 녹음해 보세요.';

  @override
  String get craftFailureEmptyTranscript => '너무 짧았습니다. 조금 더 길게 말해 보세요.';

  @override
  String get errorGenericLoadFailed => '문제가 발생했습니다. 다시 시도하세요.';

  @override
  String get subscriptionAutoRenewTitle => 'Pro 자동 갱신';

  @override
  String get subscriptionAutoRenewMonthly => '월간';

  @override
  String get subscriptionAutoRenewYearly => '연간';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '월 $amount';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '연 $amount';
  }

  @override
  String get subscriptionAutoRenewSubscribe => '자동 갱신으로 구독';

  @override
  String get subscriptionAutoRenewOn => '자동 갱신 켜짐';

  @override
  String get subscriptionAutoRenewOff => '자동 갱신 꺼짐';

  @override
  String get subscriptionAutoRenewIntervalMonth => '월간 요금제';

  @override
  String get subscriptionAutoRenewIntervalYear => '연간 요금제';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return '$provider을(를) 통해 청구됨';
  }

  @override
  String get subscriptionAutoRenewCancel => '자동 갱신 취소';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => '자동 갱신을 취소할까요?';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return '$date까지 Pro를 유지합니다. 이 구독은 다시 청구되지 않습니다.';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => '자동 갱신 취소';

  @override
  String get subscriptionAutoRenewCancelKeep => '자동 갱신 유지';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return '자동 갱신이 취소되었습니다. Pro는 $date까지 유지됩니다.';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      '자동 갱신을 취소할 수 없습니다. 다시 시도하세요.';

  @override
  String get subscriptionAutoRenewConflict => '이미 활성 자동 갱신 구독이 있습니다.';

  @override
  String get subscriptionAutoRenewPlansUnavailable =>
      '자동 갱신 요금제는 현재 사용할 수 없습니다.';

  @override
  String get subscriptionProMemberTitle => 'Pro 이용 중';

  @override
  String subscriptionRenewsOn(String date) {
    return '$date에 갱신됨';
  }

  @override
  String subscriptionAccessUntil(String date) {
    return '$date까지 이용 가능';
  }

  @override
  String get subscriptionAutoRenewEndingSoon =>
      '자동 갱신이 꺼져 있습니다. Pro는 위 날짜까지 계속됩니다';

  @override
  String get subscriptionIncludedWithPro => 'Pro에 포함됨';

  @override
  String get subscriptionPayOnceTitle => '개월 단위로 한 번 결제';

  @override
  String get subscriptionPayOnceSubtitle => '1회 선불 개월 (자동 갱신 없음)';

  @override
  String get creditsPackagesTitle => '크레딧 패키지';

  @override
  String get creditsPackagesSubtitle => '1회 영구 크레딧. 구독이 아닙니다';

  @override
  String creditsPackagePriceCredits(String price, String credits) {
    return '$price · 영구 크레딧 $credits개';
  }

  @override
  String get creditsPackageBuy => '크레딧 구매';

  @override
  String get creditsPackageConfirmTitle => '크레딧 패키지를 구매할까요?';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return '영구 크레딧 $credits개에 $price를 결제합니다. 구독은 변경되지 않습니다.';
  }

  @override
  String get creditsPackageConfirmAction => '결제로 이동';

  @override
  String get creditsPackageVerifying => '크레딧 구매 확인 중…';

  @override
  String get creditsPackageVerifyTimeout =>
      '아직 크레딧을 확인하지 못했습니다. 당겨서 새로고침하거나 잠시 후 다시 확인하세요.';

  @override
  String get creditsPackagePurchaseSuccess => '영구 크레딧이 업데이트되었습니다.';

  @override
  String get creditsPackagePurchaseFailed => '크레딧 패키지 구매 실패';

  @override
  String creditsPermanentAvailable(String count) {
    return '영구 크레딧 $count개 사용 가능';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI 크레딧 한도에 도달했습니다. 계속하려면 Pro로 업그레이드하거나 크레딧 패키지를 구매하세요.';

  @override
  String get subscriptionViewPlansAndPackages => '요금제와 패키지 보기';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return '이 작업에는 크레딧 $required개가 필요하지만 오늘 남은 크레딧은 $remaining개입니다.';
  }

  @override
  String creditsExhaustedResets(String time) {
    return '크레딧은 $time에 초기화됩니다.';
  }

  @override
  String get byokProviderBillingMessage =>
      'AI 제공자가 이 요청을 거부했습니다. 제공자의 청구나 요금제를 확인하세요.';

  @override
  String get pronouncePlay => '발음 재생';

  @override
  String get pronounceStop => '발음 중지';

  @override
  String get pronounceLoading => '발음 로딩 중…';

  @override
  String get pronounceUnavailableLanguage => '이 언어에서는 발음을 사용할 수 없습니다';

  @override
  String get pronounceTextTooLong => '텍스트가 너무 길어 발음을 재생할 수 없습니다';

  @override
  String get pronounceFailed => '발음을 재생할 수 없습니다';

  @override
  String get pronounceCreditsExhausted => '발음을 생성할 크레딧이 부족합니다';

  @override
  String get pronounceSignInRequired => '발음을 들으려면 로그인하세요';

  @override
  String get assessmentPlayMyRecording => '내 녹음 재생';

  @override
  String get assessmentStopMyRecording => '내 녹음 중지';

  @override
  String get assessmentRecordingUnavailable => '녹음 파일을 사용할 수 없습니다';

  @override
  String get assessmentPlayMyClip => '이 단어의 내 녹음 재생';

  @override
  String get assessmentStopMyClip => '이 단어의 내 녹음 중지';

  @override
  String get assessmentClipUnavailable => '이 단어의 녹음 클립이 없습니다';

  @override
  String get subscriptionTierCatalogTitle => '요금제 선택';

  @override
  String get subscriptionTierCatalogDescription =>
      '모든 등급에 같은 AI 기능이 포함됩니다. 크레딧 한도와 청구 주기를 선택한 뒤 결제 방식을 고르세요.';

  @override
  String get subscriptionTierCatalogRecommended => '추천';

  @override
  String get subscriptionTierCatalogChoosePro => 'Pro 선택';

  @override
  String get subscriptionTierCatalogExtendPro => 'Pro 연장';

  @override
  String get subscriptionTierCatalogChooseLite => 'Lite 선택';

  @override
  String get subscriptionTierCatalogExtendLite => 'Lite 연장';

  @override
  String get subscriptionTierCatalogNotSelected => '다운그레이드는 사용할 수 없습니다';

  @override
  String get subscriptionUpgradedToLite => '이제 Lite입니다. 즐기세요!';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$unit당 $amount — Stripe로 청구됨';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return '$percent% 절약';
  }

  @override
  String get subscriptionTierCatalogPerMonth => '개월';

  @override
  String get subscriptionTierCatalogPerYear => '년';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return '$tier · $interval 결제 방식 선택';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      '자동 갱신은 구독을 끊김 없이 유지하며 자동으로 갱신됩니다. 한 번 결제는 자동 갱신 없는 고정 선불 기간을 구매합니다.';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      '이미 활성 자동 갱신 구독이 있습니다. 결제 방식을 변경하려면 취소하세요.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => '자동 갱신';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      '추천 — 자동으로 갱신됩니다. 언제든지 취소할 수 있습니다.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote => 'Stripe로 청구됨';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => '한 번 결제';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      '자동 갱신 없음. 고정 기간을 선불로 결제합니다.';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => '1회 결제';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta => '자동 갱신으로 구독';

  @override
  String get subscriptionBalanceToCreditsTitle => '잔액을 영구 크레딧으로 전환';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return '기존 잔액 $usd를 크레딧 페이지에서 영구 크레딧 약 $credits개로 전환하세요.';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      '이전 충전 잔액이 있으면 여기서 영구 크레딧으로 전환할 수 있습니다.';

  @override
  String get subscriptionBalanceToCreditsCta => '크레딧으로 전환';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle => '잔액 이전 곧 제공 예정';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return '기존 잔액 $usd가 있습니다. 크레딧 전환 흐름은 이후 업데이트에서 데스크톱 앱에 롤아웃됩니다. 그때까지는 웹 앱에서 잔액을 관리하세요.';
  }

  @override
  String get onboardingTipSkip => '건너뛰기';

  @override
  String get onboardingTipHomeImportTitle => '미디어 가져오기';

  @override
  String get onboardingTipHomeImportBody => '연습할 로컬 파일이나 YouTube 비디오를 가져오세요.';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody => '아직 비디오가 없을 때 텍스트로 연습 오디오를 만드세요.';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => '스크립트 추가';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      '파일에서 자막을 추출하거나 자막 파일을 가져와 줄별로 연습하세요.';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => '스크립트 가져오기';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      '연습을 잠금 해제하려면 클라우드에서 이 YouTube 비디오 캡션을 가져오세요.';

  @override
  String get onboardingTipEchoTitle => '에코 모드';

  @override
  String get onboardingTipEchoBody => '에코를 켜서 각 줄을 쉐도잉하고 오디오에 맞춰 말하기 연습을 하세요.';

  @override
  String get onboardingTipRecordTitle => '내 목소리 녹음';

  @override
  String get onboardingTipRecordBody => '줄에 맞춰 목소리를 녹음한 뒤 원음과 비교하세요.';

  @override
  String get onboardingTipAssessTitle => '발음 평가';

  @override
  String get onboardingTipAssessBody => '녹음한 뒤 해당 테이크의 발음 피드백을 확인하세요.';

  @override
  String get settingsResetProductTipsTitle => '제품 팁 초기화';

  @override
  String get settingsResetProductTipsSubtitle =>
      '신규 사용자처럼 Home과 Player 팁을 다시 표시합니다.';

  @override
  String get settingsResetProductTipsConfirmTitle => '제품 팁을 초기화할까요?';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'Craft, 가져오기, 스크립트, 연습 팁이 다시 표시됩니다. 라이브러리와 계정은 변경되지 않습니다.';

  @override
  String get settingsResetProductTipsConfirmAction => '팁 초기화';

  @override
  String get settingsResetProductTipsDone => '제품 팁이 초기화되었습니다';

  @override
  String get settingsAnalyticsCaptureTitle => '사용 분석';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'Enjoy 개선에 도움이 되도록 익명 사용 데이터를 공유하세요. 미디어, 스크립트, 메모는 절대 포함되지 않습니다.';

  @override
  String get transcriptEmptyFetchYoutube => '스크립트 가져오기';

  @override
  String homeGoalOfMinutes(int minutes) {
    return '$minutes분 중';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal분 · $left분 남음';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal분';
  }

  @override
  String get homeContinueAction => '계속';

  @override
  String get homeOpenLibrary => '라이브러리 열기';

  @override
  String homeContinueLine(int line, int total) {
    return '$total줄 중 $line줄';
  }

  @override
  String get homeContinueEchoOn => '에코 켜짐';

  @override
  String get mediaRelativeToday => '오늘';

  @override
  String get mediaRelativeYesterday => '어제';

  @override
  String libraryTileAdded(String date) {
    return '$date에 추가됨';
  }

  @override
  String get vocabularyOverline => '내 단어장';

  @override
  String vocabularyReviewDueAction(int count) {
    return '복습 예정 $count개';
  }

  @override
  String get vocabularyDueToday => '오늘 복습 예정';

  @override
  String vocabularyDueEstimate(int minutes) {
    return '오늘 또는 이전에 예정된 단어 · 약 $minutes분';
  }

  @override
  String get vocabularyByStatus => '상태별';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개의 단어가 대기 중입니다',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      '오늘 또는 이전에 예정된 단어입니다. Space로 카드를 뒤집고 1, 2, 3으로 평가하세요.';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => '적게';

  @override
  String get vocabularyMore => '많이';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => '이 기기에서';

  @override
  String get libraryOverlineCloud => 'Enjoy 계정에 저장됨';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$query”에 대한 검색 결과 $count개',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => '계정에서 동기화됨';

  @override
  String get profileCreditsToday => '오늘 크레딧';

  @override
  String get profileCreditsUsageLink => '사용량';

  @override
  String get profileCreditsResetsDaily => '매일 초기화됨';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return '매일 초기화됨 · 영구 크레딧 $count개 추가';
  }

  @override
  String get profileCreditsRunningLow => '오늘 크레딧이 거의 소진되었습니다';

  @override
  String get profilePracticeEmptyHint => '첫 에코 세션을 시작하면 여기에 채워집니다';

  @override
  String get profileMinutesUnit => '분';

  @override
  String get profileSettingsHint => '모양, AI 제공자, 녹음, 단축키';

  @override
  String vocabularyReviewDueValue(int count) {
    return '복습 예정 $count개';
  }

  @override
  String get settingsSectionAccount => '계정';

  @override
  String get settingsSectionAccountHint => '내 Enjoy 신원과 로그아웃';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '오늘 $used / $limit';
  }

  @override
  String get discoverOverline => '팔로우하는 YouTube 채널';

  @override
  String get discoverRecentUploads => '최근 업로드';

  @override
  String discoverUpdatedAgo(String age) {
    return '$age에 업데이트됨';
  }

  @override
  String discoverHoursAgo(int count) {
    return '$count시간 전';
  }

  @override
  String discoverDaysAgo(int count) {
    return '$count일 전';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '$count분 전';
  }

  @override
  String get discoverJustNow => '방금 전';

  @override
  String get discoverAddToLibraryAction => '라이브러리에 추가';

  @override
  String get discoverStripSubscribe => '구독';

  @override
  String get subscriptionSummaryCurrentPlan => '현재 요금제';

  @override
  String get subscriptionSummaryStatus => '상태';

  @override
  String get subscriptionSummaryExpiration => '만료';

  @override
  String get subscriptionSummaryDailyCredits => '일일 크레딧 한도';

  @override
  String get subscriptionChoosePlan => '요금제 선택';

  @override
  String get creditsUsageUtcDates => 'UTC 날짜';

  @override
  String get subscriptionPackagesLink => '크레딧 패키지';

  @override
  String get playerEchoShort => '에코';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return '$total 중 $line줄';
  }

  @override
  String syncLastSyncToday(String time) {
    return '오늘, $time';
  }

  @override
  String get syncRowWaiting => '대기 중';

  @override
  String get syncRowFailed => '실패';

  @override
  String syncRowRetries(int count) {
    return '$count회 시도';
  }

  @override
  String get syncEntityRecording => '녹음';

  @override
  String get syncEntityVocabulary => '단어장 항목';

  @override
  String get assessmentWordsSection => '단어';

  @override
  String get assessmentMarginOverline => '발음';

  @override
  String get assessmentLevelExcellent => '매우 좋음';

  @override
  String get assessmentLevelGood => '좋음';

  @override
  String get assessmentLevelFair => '보통';

  @override
  String get assessmentLevelPoor => '개선 필요';

  @override
  String get playerMore => '많이';

  @override
  String get playerMoreTranscriptSection => '스크립트';

  @override
  String get playerMoreAddSubtitleFile => '자막 파일 추가…';

  @override
  String get playerMoreUseEmbeddedSubtitles => '내장 자막 사용…';

  @override
  String get playerMoreCreateAiTranscript => 'AI 스크립트 만들기…';

  @override
  String get playerMoreTranscribeAgain => '다시 전사…';

  @override
  String get playerMoreAddWordTimings => '단어 타이밍 및 IPA 추가';

  @override
  String get playerMoreAddIpa => '발음 (IPA) 추가';

  @override
  String get playerMoreRefreshFromCloud => '클라우드에서 새로고침';

  @override
  String get playerMoreEditTranscript => '스크립트 편집';

  @override
  String get transcriptEditorTitle => '스크립트 편집';

  @override
  String get transcriptEditorSave => '저장';

  @override
  String get transcriptEditorSaved => '스크립트가 업데이트되었습니다';

  @override
  String get transcriptEditorSaveFailed => '스크립트를 저장할 수 없습니다. 다시 시도하세요.';

  @override
  String get transcriptEditorInvalidTiming => '시작과 길이는 1.25처럼 초 단위 시간이어야 합니다.';

  @override
  String get transcriptEditorEmpty => '이 미디어에는 편집할 스크립트가 없습니다.';

  @override
  String get transcriptEditorNoCues => '이 스크립트에는 편집할 줄이 없습니다.';

  @override
  String get transcriptEditorDiscardTitle => '저장되지 않은 편집을 버릴까요?';

  @override
  String get transcriptEditorDiscardMessage => '이 스크립트에 대한 편집이 저장되지 않았습니다.';

  @override
  String get transcriptEditorDiscardConfirm => '버리기';

  @override
  String transcriptEditorLineLabel(int index) {
    return '$index줄';
  }

  @override
  String get transcriptEditorFieldStart => '시작 (초)';

  @override
  String get transcriptEditorFieldDuration => '길이 (초)';

  @override
  String get playerMoreDownloadTranscript => '스크립트 다운로드…';

  @override
  String get playerMoreMediaSection => '미디어';

  @override
  String get playerMoreEditDetails => '상세 정보 편집';

  @override
  String get playerMoreExportLoopClip => '루프를 클립으로 내보내기…';

  @override
  String get playerMoreExportLoopClipSuccess => '루프 클립이 내보내졌습니다';

  @override
  String get playerMoreExportLoopClipFailed => '루프 클립을 내보낼 수 없습니다';

  @override
  String get playerMoreExportLoopClipFfmpegMissing =>
      '이 기기에서 FFmpeg를 사용할 수 없습니다';

  @override
  String get playerMoreKeyboardShortcuts => '키보드 단축키';

  @override
  String get subtitlesPanelTitle => '자막 및 표시';

  @override
  String get subtitlesSectionSubtitles => '자막';

  @override
  String get subtitlesSectionDisplay => '표시';

  @override
  String get transcriptTypefaceLabel => '스크립트 종류';

  @override
  String get transcriptTypefaceBook => '책';

  @override
  String get transcriptTypefaceClean => '깨끗하게';

  @override
  String get subtitlesHighlightSpokenWord => '말하는 단어 강조';

  @override
  String get subtitlesHighlightSpokenWordHint => '말하는 대로 단어를 밑줄 칩니다.';

  @override
  String get subtitlesIpaUnderWords => '단어 아래 IPA';

  @override
  String get subtitlesIpaUnderWordsHint => '단어를 탭하면 소리를 들을 수 있습니다.';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      '먼저 단어 타이밍과 IPA를 추가하세요 (··· 더보기).';

  @override
  String get subtitlesNeedsWordTimingsBelow => '먼저 단어 타이밍과 IPA를 추가하세요 (아래).';

  @override
  String get subtitlesManageFromMore => '··· 더보기에서 스크립트를 추가하거나 교체하세요.';

  @override
  String get transcriptEnrichRunningOwned => '단어 타이밍과 발음 생성 중';

  @override
  String get transcriptEnrichRunningYoutube => '발음 생성 중';

  @override
  String get playerDictateShort => '받아쓰기';

  @override
  String get playerDictateHintHover => '받아쓰기 · 듣고 줄을 호버하면 살짝 보입니다';

  @override
  String get playerDictateHintHold => '길게 눌러 표시';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count줄을 연습했습니다',
      zero: '아직 연습한 줄이 없습니다',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return '$line줄 루핑 중';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return '$start–$end줄 루핑 중';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '${seconds}s · + 줄 추가, − 줄 제거';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return '녹음 중 · ${total}s 중 ${elapsed}s';
  }

  @override
  String playerDockDictatingLine(int line) {
    return '$line줄 받아쓰기 중';
  }

  @override
  String get playerDockDictateHover => '줄을 호버하면 살짝 보입니다';

  @override
  String get playerDockDictateHold => '길게 눌러 표시';

  @override
  String get playerRepeatOff => '반복: 꺼짐';

  @override
  String get playerRepeatItem => '이 항목 반복';

  @override
  String get playerRepeatLoop => '에코 루프 반복';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return '테이크 $number';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 테이크',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => '아직 채점 안 됨 · 클릭하여 채점';

  @override
  String get takeNotScoredTap => '아직 채점 안 됨 · 탭하여 채점';

  @override
  String get takesMarginTitleClick => '내 테이크 · 클릭하여 재생';

  @override
  String get takesMarginTitleTap => '내 테이크 · 탭하여 재생';

  @override
  String get takesPitchOnLoop => '루프 위 피치 곡선';

  @override
  String lookupInThisAudio(String time) {
    return '이 오디오에서 · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return '이 비디오에서 · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return '테이크 $number · 평가';
  }

  @override
  String get settingsSectionNetwork => '네트워크';

  @override
  String get settingsSectionNetworkHint => '프록시와 VPN 라우팅';

  @override
  String get settingsNetworkProxyModeTitle => '프록시 모드';

  @override
  String get settingsNetworkProxyModeSystem => '시스템';

  @override
  String get settingsNetworkProxyModeManual => '수동';

  @override
  String get settingsNetworkProxyModeDirect => '직접 연결';

  @override
  String get settingsNetworkProxyModeHint =>
      '시스템은 OS 프록시(Clash, sing-box 등)를 따릅니다. 수동은 아래 주소를 사용합니다. 직접 연결은 모든 프록시를 우회합니다.';

  @override
  String get settingsNetworkProxyUrlLabel => '프록시 주소';

  @override
  String get settingsNetworkProxyUrlHint =>
      '127.0.0.1:7890 또는 http://host:port';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'HTTP 프록시를 host:port로 입력하세요. SOCKS 프록시는 지원되지 않습니다.';

  @override
  String get settingsNetworkProxySave => '프록시 저장';

  @override
  String get settingsNetworkProxySaved => '프록시 설정이 저장되었습니다.';

  @override
  String get settingsNetworkEffectiveTitle => '현재 적용 중인 프록시';

  @override
  String get settingsNetworkEffectiveDirect => '직접 연결 (프록시 없음)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => '연결 테스트';

  @override
  String get settingsNetworkTestRunning => '테스트 중...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: $route 경유 $ms ms에 연결됨';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: $route 경유 실패 ($error)';
  }

  @override
  String get playerDictationVoiceMode => '목소리';

  @override
  String get playerDictationTextMode => '텍스트';

  @override
  String get playerDictationVoiceHint => '듣고 목소리로 다시 말하세요. 준비되면 녹음을 탭하세요.';

  @override
  String get playerDictationVoiceHintHotkey =>
      '듣고 목소리로 다시 말하세요. 준비되면 녹음을 탭하거나 R을 누르세요.';

  @override
  String get playerDictationTextPlaceholder => '들은 것을 입력하세요...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '약 $total단어 중 $typed단어';
  }

  @override
  String get playerDictationCheckAnswer => '답 확인';

  @override
  String get playerDictationCheckingVoice => '음성 전사 중...';

  @override
  String get playerDictationTryAgain => '다시 시도';

  @override
  String get playerDictationNextLine => '다음 줄';

  @override
  String get playerDictationRetryTranscription => '전사 다시 시도';

  @override
  String get playerDictationLegendCorrect => '정답';

  @override
  String get playerDictationLegendMissed => '누락';

  @override
  String get playerDictationLegendExtra => '추가';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count개 정답';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count개 누락';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count개 추가';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return '이전 받아쓰기 ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '정확도 $accuracy%';
  }

  @override
  String get playerDictationRecordAgain => '다시 녹음';

  @override
  String get playerDictationRecordRetelling => '다시 말하기 녹음';

  @override
  String get playerDictationRecordRetellingHotkey => '다시 말하기 녹음 (R)';

  @override
  String get playerDictationHeaderListen => '받아쓰기 — 듣고 다시 말하기';

  @override
  String get playerDictationHeaderChecked => '받아쓰기 — 확인 완료';

  @override
  String get playerDictationNoSpeechDetected => '음성이 감지되지 않았습니다';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft는 Enjoy Cloud에서 네이티브로 실행됩니다 (사용자 지정 API 키 불필요).';

  @override
  String craftEchoToday(int count) {
    return '오늘 에코 ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return '일일 에코 $current / $total';
  }

  @override
  String get craftDailyEchoNext => '다음';

  @override
  String get craftVariantNatural => '자연스럽게';

  @override
  String get craftVariantConcise => '간결하게';

  @override
  String get craftVariantFormal => '정중한';

  @override
  String get craftUpgradeDiffLabel => '내 표현에서 업그레이드됨';

  @override
  String craftChunkSaved(String phrase) {
    return '\"$phrase\"을(를) 단어장에 저장했습니다';
  }

  @override
  String get craftChunkSaveHint => '탭하여 단어장에 저장';

  @override
  String get craftInputPlaceholder => '입력하거나 마이크를 길게 눌러 말하세요...';

  @override
  String get craftLongTextHint => '긴 텍스트는 Echo Player에서 바로 열립니다';

  @override
  String get craftEmptyTitle => '일상 생각을 원어민 표현으로 바꾸세요';

  @override
  String get craftEmptyChip1 => '이 일정은 너무 빠듯하니 이틀 미루자.';

  @override
  String get craftEmptyChip2 => '이렇게 빨리 확인해 주셔서 감사합니다. 정말 감사해요.';

  @override
  String get craftEmptyChip3 => '커피 한 잔 하며 5분만 맞춰 볼까요?';

  @override
  String get craftStreamingTranscribing => '음성 전사 중...';

  @override
  String get craftStreamingRewriting => '원어민 표현을 만드는 중...';

  @override
  String get craftStreamingSynthesizing => '오디오 합성 중...';

  @override
  String get craftEntryDeletedUndo => '항목이 삭제되었습니다';

  @override
  String get craftUndoAction => '실행 취소';

  @override
  String get craftEditSourceTitle => '편집하고 다시 만들기';

  @override
  String get craftVoicePickerTitle => '목소리 선택';

  @override
  String get craftVoiceProLocked => 'Enjoy Pro에서 사용 가능';

  @override
  String get craftMiniEchoTooltip => '미니 에코 연습';

  @override
  String get craftTodayLabel => '오늘';

  @override
  String get craftYesterdayLabel => '어제';

  @override
  String get craftSendAction => '보내기';

  @override
  String get craftDeleteAction => '삭제';

  @override
  String get craftIpaToggleTooltip => '발음 기호 표시';

  @override
  String get craftLanguageAndVoiceTitle => '학습 언어 및 음성';

  @override
  String get craftHoldToTalk => '누르고 말하기';

  @override
  String get craftReleaseToSend => '놓아서 전송';

  @override
  String get craftSlideUpToCancel => '위로 밀어서 취소';

  @override
  String get craftReleaseToCancel => '손을 놓으면 취소됩니다';

  @override
  String get craftVoiceHoldHint => '누르고 말한 뒤 놓아서 전송하세요';

  @override
  String get craftClickToSpeak => '말하기';

  @override
  String get craftOpenTextComposer => '입력 또는 붙여넣기';

  @override
  String get craftComposerTitle => '생각 적기';

  @override
  String get craftComposerShortHint =>
      '단문 모드 · Craft에 저장(자연/간결/정중). 긴 텍스트는 라이브러리로 이동';

  @override
  String get craftComposerExpand => '펼치기';

  @override
  String craftNotesToggleLabel(int count) {
    return '표현 포인트 · $count';
  }

  @override
  String get craftSaveChunkAction => '저장';

  @override
  String get craftChunkSavedAction => '저장됨';

  @override
  String get craftSaveAllChunksAction => '모든 표현 단어장에 저장';

  @override
  String get craftCopyExpressionAction => '표현 복사';

  @override
  String get craftMoreActionsTooltip => '더 보기';

  @override
  String get craftFullReportAction => '전체 리포트';

  @override
  String get craftTapRecordHint => '눌러서 따라 말하기';

  @override
  String get craftRecordingLabel => '녹음 중…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => '정확';

  @override
  String get craftShortCompleteness => '완전';

  @override
  String get craftShortFluency => '유창';

  @override
  String get craftShortProsody => '운율';

  @override
  String get craftSaveToLibraryAction => '라이브러리에 저장';

  @override
  String get craftSaveToLibrarySuccess => '라이브러리에 저장했습니다.';

  @override
  String get craftSaveToLibraryFailed => '오디오를 라이브러리에 저장할 수 없습니다.';

  @override
  String get craftDownloadAudioAction => '오디오 다운로드';

  @override
  String get craftDownloadAudioSuccess => '오디오를 다운로드했습니다.';

  @override
  String get craftDownloadAudioFailed => '오디오를 다운로드할 수 없습니다.';

  @override
  String get settingsLanguageSyncDialogTitle => '관련 언어 설정도 함께 변경할까요?';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return '표시 언어는 모국어 또는 학습 언어 중 하나와 일치해야 합니다. 표시 언어를 $displayLanguage(으)로 변경하면 모국어도 $nativeLanguage(으)로 함께 변경됩니다.';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return '표시 언어는 모국어 또는 학습 언어 중 하나와 일치해야 합니다. 모국어를 $nativeLanguage(으)로 변경하면 표시 언어도 $displayLanguage(으)로 함께 변경됩니다.';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return '표시 언어는 모국어 또는 학습 언어 중 하나와 일치해야 합니다. 학습 언어를 $learningLanguage(으)로 변경하면 표시 언어도 $displayLanguage(으)로 함께 변경됩니다.';
  }

  @override
  String get settingsLanguageSyncConfirmAction => '변경하기';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count 크레딧/일';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count 크레딧/일 (무료의 $multiplier배)';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => '결제 관리';

  @override
  String subscriptionManageInStore(String store) {
    return '$store에서 관리';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return '$store을(를) 통해 청구됩니다. $store에서 구독을 관리, 변경 또는 취소하세요.';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return '$min~$max개월 사이로 입력하세요';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% 보너스';
  }

  @override
  String get subscriptionRestorePurchases => '구매 복원';

  @override
  String get subscriptionRestorePurchasesSuccess => '구매 내역이 복원되었습니다.';

  @override
  String get subscriptionRestorePurchasesEmpty => '복원할 이전 구매 내역이 없습니다.';

  @override
  String get subscriptionManageSubscription => '구독 관리';

  @override
  String get subscriptionPrivacyPolicy => '개인정보 처리방침';

  @override
  String get subscriptionTermsOfUse => '이용약관';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      '현재 구독 기간이 끝나기 최소 24시간 전에 취소하지 않으면 자동으로 갱신됩니다. 스토어 계정 설정에서 언제든지 관리하거나 취소할 수 있습니다.';

  @override
  String get subscriptionStoreConflictStripeActive =>
      '외부 결제로 활성화된 구독이 있습니다. 스토어에서 구독하기 전에 먼저 관리하거나 취소해 주세요.';

  @override
  String get subscriptionStorePurchaseSuccess => '구독이 업데이트되었습니다.';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '영구 크레딧 $credits개가 추가되었습니다.';
  }

  @override
  String get creditsPackageTierStarter => '스타터';

  @override
  String get creditsPackageTierStandard => '스탠다드';

  @override
  String get creditsPackageTierPro => '프로 팩';

  @override
  String get authDeleteAccount => '계정 삭제';

  @override
  String get authDeleteAccountHint => '계정과 클라우드 데이터를 영구적으로 삭제합니다';

  @override
  String get authDeleteAccountConfirmTitle => '계정을 삭제할까요?';

  @override
  String get authDeleteAccountConfirmMessage =>
      '계정과 클라우드 데이터가 영구적으로 삭제되며 되돌릴 수 없습니다.';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      '계정을 삭제해도 App Store 구독이 자동으로 해지되지 않습니다. 추가 요금을 방지하려면 Apple 계정 설정에서 직접 구독을 해지하세요.';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      '계정을 삭제해도 Google Play 구독이 자동으로 해지되지 않습니다. 추가 요금을 방지하려면 Google Play 구독 설정에서 직접 구독을 해지하세요.';

  @override
  String get authDeleteAccountManageAppleSubscription => 'App Store 구독 관리';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'Google Play 구독 관리';

  @override
  String get authDeleteAccountConfirmAction => '영구 삭제';

  @override
  String get authDeleteAccountSuccess => '계정이 삭제되었습니다';

  @override
  String get authDeleteAccountFailed => '계정을 삭제할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get authDeleteAccountRateLimited => '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get authDeleteAccountSessionExpired => '세션이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String get authDeleteAccountSubscriptionLinkFailed => '구독 설정을 열 수 없습니다.';

  @override
  String get subtitlesImportPreviewTitle => '이중 자막 미리보기';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 구간',
      one: '1개 구간',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => '학습 + 번역 트랙으로 분리';

  @override
  String get subtitlesImportSplitModeSingle => '단일 트랙으로 유지';

  @override
  String get subtitlesImportPrimaryLanguageLabel => '학습 트랙 언어';

  @override
  String get subtitlesImportSecondaryLanguageLabel => '번역 트랙 언어';

  @override
  String get subtitlesImportSwapTracks => '트랙 바꾸기';

  @override
  String get subtitlesImportPreviewPrimaryLabel => '학습';

  @override
  String get subtitlesImportPreviewTranslationLabel => '번역';

  @override
  String get subtitlesImportSameLanguageError =>
      '학습 트랙과 번역 트랙에 서로 다른 언어를 선택해 주세요.';

  @override
  String get subtitlesImportPreviewHint =>
      '번역 행은 별도 오버레이 트랙으로 분리되어 섀도잉과 받아쓰기는 학습 트랙만 비교합니다.';

  @override
  String get asrPreflightTitle => 'AI 자막을 생성할까요?';

  @override
  String asrPreflightBody(String eta, int credits) {
    return '예상 시간: $eta · 예상 크레딧: $credits. 클라우드 전사 크레딧을 사용합니다.';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return '$minutes분 오디오의 자막 생성에는 몇 분(예상 $eta)이 걸리며 약 $credits 크레딧을 사용할 수 있습니다. 계속할까요?';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '로컬 자막 트랙 $count개를 찾아 AI 전사 대신 가져왔습니다.',
      one: '로컬 자막 트랙 1개를 찾아 AI 전사 대신 가져왔습니다.',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '약 $seconds초';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '약 $minutes분';
  }

  @override
  String get importFailureTitle => '가져오기를 완료하지 못했습니다';

  @override
  String get importFailureChooseSubtitle => '자막 파일 선택';

  @override
  String get importFailureTrySample => '샘플 클립 체험';

  @override
  String importBatchProgress(int current, int total) {
    return '$total개 중 $current번째 가져오는 중…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 항목 가져옴',
      one: '1개 항목 가져옴',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return '$total개 중 $succeeded개 가져옴, $failed개 실패.';
  }

  @override
  String get homeSampleLaunchFailed => '스타터 샘플을 열 수 없습니다.';

  @override
  String get homeEntrySampleTitle => '스타터 샘플로 한 문장 따라 말하기';

  @override
  String get homeEntrySampleHint => '엄선된 일상 표현 3문장으로 60초 안에 첫 발화를 시작해 보세요.';

  @override
  String get homeEntryCraftTitle => 'Craft에서 바로 말해 보기';

  @override
  String get homeEntryCraftHint =>
      '미디어 파일 없이도 하고 싶은 말을 자연스러운 영어로 바꿔 바로 연습할 수 있습니다.';

  @override
  String get homeEntryOwnMediaTitle => '내 동영상 또는 오디오 가져오기';

  @override
  String get homeEntryOwnMediaHint => '로컬 파일이나 YouTube 링크를 선택해 자막과 함께 섀도잉하세요.';

  @override
  String get craftFromPlayerLabel => '플레이어에서 열림';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return '플레이어에서 열림 · $lineNumber번째 줄';
  }

  @override
  String get craftBackToPlayer => '플레이어로 돌아가기';

  @override
  String get craftUseBorrowedLine => '이 문장 사용하기';

  @override
  String get playerMoreCraftCurrentLine => 'Craft에서 이 문장 연습하기';

  @override
  String get todayFiveOverline => '오늘의 5분';

  @override
  String get todayFiveTitle => '가벼운 일일 말하기 세트';

  @override
  String get todayFiveStartAction => '오늘의 5분 시작하기';

  @override
  String todayFiveLineCount(int count) {
    return '$count문장';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '어제 $count';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '복습 $count';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '새 표현 $count';
  }

  @override
  String todayFiveMixSample(int count) {
    return '샘플 $count';
  }

  @override
  String get todayFiveSampleFallbackHint =>
      '기록이 쌓이기 전까지 엄선된 일상 표현 3문장으로 시작해 보세요.';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => '어제';

  @override
  String get todayFiveSlotStruggle => '다시 연습';

  @override
  String get todayFiveSlotFresh => '새 표현';

  @override
  String get todayFiveSlotSample => '스타터 샘플';

  @override
  String get todayFiveListenOnlyToggle => '듣기 전용 모드';

  @override
  String get todayFiveListenOnlyHint => '말하기 어려운 상황이라면 먼저 듣고 완료로 표시하세요.';

  @override
  String get todayFiveSpeakingHint => '한두 번 소리 내어 말한 뒤 다음 문장으로 넘어가세요.';

  @override
  String todayFivePreviousScore(int score) {
    return '이전 점수: $score';
  }

  @override
  String get todayFiveOpenSample => '샘플 열기';

  @override
  String get todayFiveOpenInCraft => 'Craft에서 열기';

  @override
  String get todayFiveOpenInPlayer => '플레이어에서 열기';

  @override
  String get todayFiveSkipAction => '건너뛰기';

  @override
  String get todayFiveMarkDoneAction => '완료 · 다음';

  @override
  String get todayFiveMarkListenedAction => '들음 · 다음';

  @override
  String get todayFiveSummaryTitle => '오늘의 5분 완료';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return '$elapsed 만에 마쳤습니다. 내일도 이어가 보세요.';
  }

  @override
  String get todayFiveSummaryPracticed => '말함';

  @override
  String get todayFiveSummaryListened => '들음';

  @override
  String get todayFiveSummarySkipped => '건너뜀';

  @override
  String get todayFiveSummaryDoneAction => '홈으로 돌아가기';
}

/// The translations for Korean, as used in Republic of Korea (`ko_KR`).
class AppLocalizationsKoKr extends AppLocalizationsKo {
  AppLocalizationsKoKr() : super('ko_KR');

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => '라이브러리';

  @override
  String get librarySourceLocal => '로컬';

  @override
  String get librarySourceCloud => '클라우드';

  @override
  String get librarySourceCloudEyebrow => '클라우드';

  @override
  String get librarySourceSwitchSemantics => '라이브러리 소스';

  @override
  String get librarySourceToggleToCloud => '클라우드로 전환';

  @override
  String get librarySourceToggleToLocal => '로컬로 전환';

  @override
  String get homeTitle => '홈';

  @override
  String get homeRecentMedia => '최근 미디어';

  @override
  String get homeGreetingMorning => '좋은 아침이에요';

  @override
  String get homeGreetingAfternoon => '좋은 오후에요';

  @override
  String get homeGreetingEvening => '좋은 저녁이에요';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get homeEmptyTitle => '최근 미디어 없음';

  @override
  String get homeContinuePracticing => '계속 연습하세요';

  @override
  String homeContinueProgressSemantics(int percent) {
    return '$percent% 완료';
  }

  @override
  String homeContinueOpenSemantics(String title) {
    return '계속 연습하세요, $title';
  }

  @override
  String get homeEmptyHint => '시작하려면 미디어를 가져오거나 여기에 파일을 놓아보세요.';

  @override
  String get libraryTabAudio => '오디오';

  @override
  String get libraryTabVideo => '비디오';

  @override
  String get libraryEmptyAudioTitle => '오디오를 찾을 수 없습니다.';

  @override
  String get libraryEmptyAudioHint => '라이브러리에 오디오 콘텐츠가 없습니다.';

  @override
  String get libraryEmptyVideoTitle => '동영상을 찾을 수 없습니다.';

  @override
  String get libraryEmptyVideoHint => '라이브러리에 비디오 콘텐츠가 없습니다.';

  @override
  String get librarySearchNoMatchesTitle => '일치하는 항목 없음';

  @override
  String get librarySearchNoMatchesHint => '라이브러리에 이 검색어와 일치하는 항목이 없습니다.';

  @override
  String get librarySearchHint => '라이브러리 검색';

  @override
  String get librarySearchClear => '검색 지우기';

  @override
  String get libraryDeleteFailed => '이 항목을 삭제할 수 없습니다. 다시 시도해 보세요.';

  @override
  String get transcriptAccessibilityTranscriptList => '스크립트';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time. $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => '현재 재생 라인.';

  @override
  String get transcriptAccessibilityEchoRegion => '에코 연습 구간입니다.';

  @override
  String get transcriptAccessibilityEchoCurrentLine => '현재 에코 라인.';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '녹음 $count개',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => '스크립트를 사용할 수 없습니다';

  @override
  String get transcriptErrorFriendlyHint => '다른 자막 트랙을 선택하거나 파일을 가져와 보세요.';

  @override
  String get transcriptErrorYoutubeHint =>
      '이 동영상의 자막을 불러올 수 없습니다. 연결을 확인한 뒤 다시 시도해 주세요(자막이 없는 동영상일 수도 있습니다).';

  @override
  String get transcriptFetchingSubtitles => '자막을 가져오는 중…';

  @override
  String get asrStatusExtracting => '오디오 추출 중…';

  @override
  String get asrStatusUploading => '오디오 업로드 중…';

  @override
  String get asrLanguageTitle => '음성 언어';

  @override
  String get asrLanguageAutoDetect => '언어 자동 감지';

  @override
  String get asrStatusRecognizing => '인식 중…';

  @override
  String get asrStatusPolling => '전사 중…';

  @override
  String get asrStatusSaving => '저장 중…';

  @override
  String get asrStatusSuccess => '스크립트 준비됨';

  @override
  String get asrStatusCancelled => '취소';

  @override
  String get asrErrorGeneric => '스크립트를 생성할 수 없습니다.';

  @override
  String get asrErrorFfmpegUnavailable => '이 기기에서는 오디오 추출을 사용할 수 없습니다.';

  @override
  String get asrErrorFfmpegUnavailableHint =>
      'ffmpeg를 설치하거나 다른 비디오 파일을 사용하십시오.';

  @override
  String get asrErrorNoAudioTrack => '이 파일에는 스크립트로 작성할 오디오가 없습니다.';

  @override
  String get asrErrorExtractionFailed => '오디오를 추출할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get asrErrorFileTooLarge => '파일이 너무 커서 텍스트로 변환할 수 없습니다.';

  @override
  String get asrErrorUnsupportedSource => '이 소스는 지원되지 않습니다';

  @override
  String get asrErrorUnsupportedMedia => '이 오디오 형식은 긴 텍스트 변환이 지원되지 않습니다.';

  @override
  String get asrErrorProviderTimeout => '스크립트 작성 시간이 초과되었습니다. 다시 시도해 주세요.';

  @override
  String get asrErrorProviderRetryable => '전사에 실패했습니다. 다시 시도해 주세요.';

  @override
  String get asrErrorByokMissing => '녹취록을 생성하도록 AI 공급자를 설정하세요.';

  @override
  String get asrErrorByokMissingHint => '설정 → AI 공급자를 열어 자격 증명을 추가하세요.';

  @override
  String get asrErrorCreditsExhausted => 'Enjoy 크레딧을 모두 사용했습니다.';

  @override
  String get asrErrorCreditsExhaustedHint => '계속해서 스크립트를 생성하려면 요금제를 업그레이드하세요.';

  @override
  String get asrErrorProviderAuth =>
      'AI 제공업체가 이러한 자격 증명을 거부했습니다. 설정 → AI 공급자를 열어 키를 확인하세요.';

  @override
  String get asrErrorSessionExpired => '세션이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String get asrErrorRateLimited => '요청이 너무 많습니다. 잠시 후에 다시 시도해 주세요.';

  @override
  String get asrErrorServiceUnavailable =>
      '일시적으로 전사 서비스를 사용할 수 없습니다. 나중에 다시 시도해 주세요.';

  @override
  String get asrErrorNetwork => '네트워크 오류입니다. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get asrErrorNoSpeech => '이 오디오에서는 음성이 감지되지 않습니다.';

  @override
  String get asrLongMediaConfirmTitle => '시간이 좀 걸릴 수 있습니다.';

  @override
  String asrLongMediaConfirmBody(int minutes) {
    return '$minutes분 분량의 오디오 스크립트를 생성하는 데 몇 분이 걸릴 수 있으며 상당한 크레딧이 소모될 수 있습니다. 계속할까요?';
  }

  @override
  String get asrLongMediaConfirmContinue => '계속';

  @override
  String get asrLongMediaConfirmCancel => '취소';

  @override
  String get actionOpenFiles => '파일 열기';

  @override
  String get actionImport => '가져오기';

  @override
  String get importFromFile => '파일에서…';

  @override
  String get importFromYoutube => 'YouTube URL에서 가져오기…';

  @override
  String get discoverTitle => '탐색';

  @override
  String get discoverBrowseAction => '탐색 둘러보기';

  @override
  String get discoverRecommendedHeading => '추천';

  @override
  String get discoverSubscriptionsHeading => '구독';

  @override
  String get discoverTimelineHeading => '최근 업로드';

  @override
  String get discoverSubscribeTitle => '채널 구독';

  @override
  String get discoverSubscribeHint => 'YouTube 채널 URL 또는 @handle을 붙여넣으세요.';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => '구독';

  @override
  String get discoverSubscribed => '채널을 구독했습니다.';

  @override
  String get discoverSubscribedLabel => '구독함';

  @override
  String get discoverSubscribeFailed => '해당 채널을 구독할 수 없습니다.';

  @override
  String get discoverUnsubscribeAction => '구독 취소';

  @override
  String get discoverUnsubscribed => '채널 구독 취소됨';

  @override
  String get discoverViewFeed => '피드 보기';

  @override
  String get discoverAddToLibrary => '라이브러리에 추가';

  @override
  String get discoverAddedToLibrary => '라이브러리에 추가됨';

  @override
  String get discoverAddFailed => '이 동영상을 추가할 수 없습니다.';

  @override
  String get discoverInLibrary => '라이브러리에 있음';

  @override
  String get discoverPlay => '재생';

  @override
  String get discoverFeedEmptyTitle => '아직 피드에 동영상이 없습니다.';

  @override
  String get discoverFeedEmptyHint => '채널을 구독하고 새로고침하여 최근 업로드를 로드하세요.';

  @override
  String get discoverFeedErrorTitle => '피드를 로드할 수 없습니다.';

  @override
  String get discoverFeedErrorHint => '연결을 확인하고 다시 시도하세요.';

  @override
  String get discoverRetry => '다시 시도';

  @override
  String get discoverRefreshPartialFailed => '일부 채널 피드를 새로고침할 수 없습니다.';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개',
    );
    return '채널 $_temp0을 새로고침하지 못했습니다: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return '$name를 새로 고칠 수 없습니다.';
  }

  @override
  String get discoverRecommendedLoadFailed => '추천 채널을 로드할 수 없습니다.';

  @override
  String get discoverSubscriptionsLoadFailed => '구독을 로드할 수 없습니다.';

  @override
  String get discoverNoSubscriptionsHint => '추천 채널을 구독하거나 채널 URL을 붙여넣으세요.';

  @override
  String get discoverManageChannels => '채널 관리';

  @override
  String get discoverFilterAll => '전체';

  @override
  String get discoverYourChannelsHeading => '귀하의 채널';

  @override
  String get discoverRecommendedAllSubscribed => '모든 추천 채널을 구독하고 있습니다.';

  @override
  String get discoverSourceNotFound => '이 YouTube 소스를 찾을 수 없습니다.';

  @override
  String get discoverSourceUnavailable => '이 소스는 더 이상 사용할 수 없습니다(삭제 또는 비공개).';

  @override
  String get discoverNetworkError => '인터넷에 연결되어 있지 않습니다. 네트워크를 확인하고 다시 시도하세요.';

  @override
  String get discoverWorkerError => '피드 서버에 연결할 수 없습니다. 나중에 다시 시도하세요.';

  @override
  String get discoverInvalidUrl =>
      '유효한 YouTube URL을 읽을 수 없습니다. 채널, @handle 또는 재생목록 링크를 사용해 보세요.';

  @override
  String get discoverAlreadySubscribed => '이미 이 소스를 구독하고 있습니다.';

  @override
  String get discoverSourceTypeChannel => '채널';

  @override
  String get discoverSourceTypePlaylist => '재생목록';

  @override
  String get youtubeImportTitle => 'YouTube 비디오 가져오기';

  @override
  String get youtubeImportHint => 'YouTube 링크 또는 동영상 ID 붙여넣기';

  @override
  String get youtubeImportInvalid => '유효한 YouTube 동영상 ID를 읽을 수 없습니다.';

  @override
  String get youtubeImporting => '동영상 추가 중…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTube 계정';

  @override
  String get youtubeOpenInBrowser => '브라우저에서 열기';

  @override
  String get youtubeLoginClose => '닫기';

  @override
  String get youtubeLoginScreenTitle => 'YouTube 로그인';

  @override
  String get youtubeLogout => '로그아웃(쿠키 지우기)';

  @override
  String get youtubeUnavailableOnDevice => '이 기기에서는 YouTube를 사용할 수 없습니다.';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'YouTube 재생 런타임이 이 장치에 설치되어 있지 않습니다.';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      '이 장치에서 YouTube 재생을 시작하지 못했습니다.';

  @override
  String get youtubeUnavailableCodecsMissing =>
      '이 장치에는 YouTube 비디오 코덱이 없습니다. GStreamer 플러그인(gst-plugins-good, gst-plugins-bad, gst-libav)을 설치하고 앱을 다시 시작하세요.';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      '이 빌드에서는 YouTube 재생이 비활성화됩니다.';

  @override
  String get youtubeTapToPlayHint => '재생하려면 동영상을 탭하세요.';

  @override
  String get youtubeVideoStallRelaunch =>
      '이 GPU는 YouTube 비디오를 렌더링할 수 없습니다. 소프트웨어 렌더링으로 비디오를 복원하려면 앱을 다시 실행하세요.';

  @override
  String get searchHint => '검색';

  @override
  String get transportRepeat => '반복';

  @override
  String get transportFullscreen => '전체 화면';

  @override
  String get transportExitFullscreen => '전체 화면 종료';

  @override
  String get transportMore => '더보기';

  @override
  String get transportCollapse => '플레이어 접기';

  @override
  String get settingsTitle => '설정';

  @override
  String get importMedia => '미디어 가져오기';

  @override
  String get importingMedia => '미디어 가져오는 중...';

  @override
  String get importMediaFailed => '이 파일을 가져올 수 없습니다.';

  @override
  String get importUnsupportedFileType =>
      '이 파일 형식은 지원되지 않습니다. 오디오 또는 비디오 파일을 선택합니다.';

  @override
  String get noMediaYet => '아직 미디어가 없습니다.';

  @override
  String get tapImportToAdd => '도구 모음에서 오디오 또는 비디오를 가져옵니다.';

  @override
  String get navMainLabel => '기본 탐색';

  @override
  String get miniPlayerMediaVideo => '비디오';

  @override
  String get miniPlayerMediaAudio => '오디오';

  @override
  String get retry => '다시 시도';

  @override
  String get settingsSectionAppearance => '모양';

  @override
  String get settingsAppearanceSubtitle => '테마는 시스템 설정을 따릅니다.';

  @override
  String get settingsSectionAbout => '정보';

  @override
  String get settingsAboutSubtitle => 'Enjoy Player — 로컬 대본 및 그림자 읽기.';

  @override
  String get settingsThemeRowTitle => '테마';

  @override
  String get settingsThemeDarkLocked => '시스템 모양을 따릅니다.';

  @override
  String get settingsThemeSystem => '시스템';

  @override
  String get settingsThemeLight => '라이트';

  @override
  String get settingsThemeDark => '다크';

  @override
  String get play => '재생';

  @override
  String get pause => '일시 정지';

  @override
  String get previousLine => '이전 줄';

  @override
  String get nextLine => '다음 줄';

  @override
  String get replayLine => '줄 다시 재생';

  @override
  String get echoMode => '에코 모드';

  @override
  String get playerListenModeTitle => '듣기';

  @override
  String get playerDockHideText => '텍스트 숨기기';

  @override
  String playerDockLinePosition(int line, int total) {
    return '$total줄 중 $line줄';
  }

  @override
  String get playerDockLooping => '· 루핑';

  @override
  String playerDockLinesSpanPosition(int start, int end, int total) {
    return '$total줄 중 $start–$end줄';
  }

  @override
  String get exitEchoMode => '에코 모드 종료';

  @override
  String get transcript => '스크립트';

  @override
  String get transcriptNowReading => '지금 읽는 중';

  @override
  String get playerTranscriptResizeHint => '드래그하여 스크립트 패널 크기 조정';

  @override
  String get importSubtitle => '자막 가져오기';

  @override
  String get noTranscript => '아직 스크립트가 없습니다.';

  @override
  String get transcriptEmptyOverline => '스크립트';

  @override
  String get transcriptEmptyGenerateDesc => '이 항목의 연설을 옮겨 적으십시오. 크레딧을 사용합니다.';

  @override
  String get transcriptEmptyExtractDesc => '파일 내에 자막 트랙이 있는 경우 이를 사용하세요.';

  @override
  String get transcriptEmptyImportDesc => '.srt 또는 .vtt 파일을 가져오고 해당 언어를 선택합니다.';

  @override
  String get importSrtOrVtt => '.srt 또는 .vtt 파일을 가져오세요.';

  @override
  String get loading => '로딩 중…';

  @override
  String get error => '오류';

  @override
  String get playerOpenGenericError => '이 항목을 열 수 없습니다.';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => '속도';

  @override
  String get volume => '볼륨';

  @override
  String get transportMute => '무음';

  @override
  String get transportUnmute => '음소거 해제';

  @override
  String get repeatNone => '반복 끄기';

  @override
  String get repeatSegment => '세그먼트 반복';

  @override
  String get settingsPlaceholder => '플레이어 기본 설정이 여기에 표시됩니다.';

  @override
  String get subtitles => '자막';

  @override
  String get subtitlesPrimary => '기본';

  @override
  String get subtitlesTranslation => '번역 (선택 사항)';

  @override
  String get subtitlesNone => '없음';

  @override
  String get subtitlesNotSelected => '선택 안 됨';

  @override
  String get subtitlesImportFile => '자막 파일 가져오기…';

  @override
  String get subtitlesDeleteTrack => '트랙 삭제';

  @override
  String get importSubtitleSuccess => '자막을 가져왔습니다';

  @override
  String get noTranscriptHint =>
      '자막 파일을 추가하거나, 내장 캡션을 추출하거나, AI 스크립트를 만들 수 있습니다.';

  @override
  String get noTranscriptHintRemote =>
      '클라우드 캡션은 사용할 수 있을 때 자동으로 로드됩니다. CC 메뉴를 열어 새로고침하세요.';

  @override
  String get transcriptEmptyExtract => '추출';

  @override
  String get transcriptEmptyAddSubtitle => '자막 추가';

  @override
  String get transcriptEmptyGenerate => 'AI 스크립트';

  @override
  String get subtitlesGenerate => 'AI 스크립트';

  @override
  String get subtitlesRegenerate => '스크립트 다시 생성';

  @override
  String get subtitlesExtractEmbedded => '내장 자막 추출';

  @override
  String get subtitlesRefreshCloud => '클라우드에서 스크립트 새로고침';

  @override
  String get subtitlesImportLanguageTitle => '자막 언어';

  @override
  String get subtitlesImportLanguageHint =>
      'BCP-47 코드 (예: en, zh-TW). 모르면 und를 사용하세요.';

  @override
  String get subtitlesImportLanguageFieldLabel => '언어 코드';

  @override
  String get subtitlesProviderOfficial => '공식';

  @override
  String get subtitlesProviderAuto => '자동';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => '사용자';

  @override
  String get subtitlesAutoTranslate => '자동 번역';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return '$language(으)로';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => '이 줄 다시 번역';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      '기본 자막이 변경되었습니다. 자동 번역은 새 기본 자막을 기준으로 다시 만듭니다.';

  @override
  String get subtitlesAutoTranslateLineFailed => '이 줄을 번역할 수 없습니다';

  @override
  String get subtitlesAutoTranslatePendingLine => '번역 중…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut => '자동 번역을 사용하려면 로그인하세요.';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      '기본 자막 언어가 모국어와 같을 때는 자동 번역이 필요하지 않습니다.';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary => '먼저 기본 자막을 선택하세요.';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      '번역할 크레딧이 부족합니다. 구독 상태를 확인하세요.';

  @override
  String get subtitlesExtractNoTracks =>
      '이 파일에는 내장 자막 트랙이 없습니다 (비디오와 오디오만 있음). 별도의 .srt 또는 .vtt 파일이 있으면 파일 가져오기를 사용하세요.';

  @override
  String subtitlesExtractedCount(int count) {
    return '자막 트랙 $count개를 추출했습니다.';
  }

  @override
  String get subtitlesRefreshDone => '클라우드에서 스크립트를 업데이트했습니다.';

  @override
  String get transcriptDownloadDialogTitle => '스크립트 다운로드';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip 자막 파일 (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT 자막 파일 (.vtt)';

  @override
  String get transcriptDownloadEmpty => '아직 다운로드할 스크립트가 없습니다.';

  @override
  String get transcriptDownloadSuccess => '스크립트를 다운로드했습니다.';

  @override
  String get transcriptDownloadError => '스크립트를 다운로드할 수 없습니다.';

  @override
  String get subtitlesNoPlayableUri => '이 항목을 재생할 파일을 찾을 수 없습니다.';

  @override
  String get expandEchoBackward => '에코 뒤로 확장';

  @override
  String get expandEchoForward => '에코 앞으로 확장';

  @override
  String get shrinkEchoBackward => '에코 뒤로 축소';

  @override
  String get shrinkEchoForward => '에코 앞으로 축소';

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
  String get shadowReadingTitle => '쉐도잉';

  @override
  String get shadowReadingHint =>
      '이 구간을 따라 말하기 연습을 하세요. 목소리를 녹음하고 원음 피치와 비교해 보세요.';

  @override
  String get shadowReadingReferenceSnippet => '원음';

  @override
  String get pitchContourTitle => '피치 곡선';

  @override
  String get pitchContourError => '이 구간 피치를 분석할 수 없습니다.';

  @override
  String get pitchContourWaveform => '파형';

  @override
  String get pitchContourReference => '원음 피치';

  @override
  String get pitchContourUser => '내 피치';

  @override
  String get pitchContourAnalyzing => '피치 분석 중…';

  @override
  String get shadowRecordingExisting => '저장된 테이크';

  @override
  String get shadowRecordingEmpty => '이 구간에 녹음이 아직 없습니다.';

  @override
  String get shadowRecordingTake => '테이크';

  @override
  String get shadowTakesLabel => '테이크';

  @override
  String get shadowTakesEmptyPrefix => '이 구간에 녹음이 아직 없습니다. ';

  @override
  String get shadowTakesEmptySuffix => '를 눌러 따라 말해 보세요.';

  @override
  String get shadowRecordingPlay => '재생';

  @override
  String get shadowRecordingPause => '일시 정지';

  @override
  String get shadowRecordingChooseTake => '테이크 전환';

  @override
  String get shadowRecordingDelete => '삭제';

  @override
  String get shadowRecordingDeleteConfirmTitle => '이 테이크를 삭제할까요?';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '$takeLabel이(가) 영구적으로 삭제됩니다. 되돌릴 수 없습니다.';
  }

  @override
  String get shadowRecordingRecord => '녹음';

  @override
  String get shadowRecordingStop => '중지';

  @override
  String get shadowRecordingMicDenied => '녹음하려면 마이크 권한이 필요합니다.';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return '녹음을 저장할 수 없습니다: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint => 'Enjoy AI를 선택하거나 나만의 API 키를 사용하세요.';

  @override
  String get settingsAiProvidersTileTitle => 'AI 제공자';

  @override
  String get settingsAiProvidersTileSubtitle =>
      '기본값은 Enjoy AI이며, 기능마다 나만의 키를 사용할 수 있습니다';

  @override
  String get settingsAiProvidersTitle => 'AI 제공자';

  @override
  String get settingsAiProvidersSubtitle =>
      'Enjoy Player가 각 기능마다 AI를 호출하는 방식을 설정합니다.';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API 키는 이 기기에만 안전하게 저장되며 Enjoy 클라우드에 동기화되지 않습니다.';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => '내 API 키';

  @override
  String get settingsAiProvidersModalityLlm => '언어 모델';

  @override
  String get settingsAiProvidersModalityLlmHint => '채팅, 번역, 사전, 문맥 번역';

  @override
  String get settingsAiProvidersModalityAsr => '음성 인식';

  @override
  String get settingsAiProvidersModalityAsrHint => '오디오를 텍스트로 전사';

  @override
  String get settingsAiProvidersModalityTts => '텍스트 음성 변환';

  @override
  String get settingsAiProvidersModalityTtsHint => '텍스트에서 음성 합성';

  @override
  String get settingsAiProvidersModalityAssessment => '발음 평가';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'Azure Speech로 쉐도잉 테이크 채점';

  @override
  String get settingsAiProvidersLlmSpecLabel => '프로토콜';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI 호환';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'Anthropic 호환';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google 호환';

  @override
  String get settingsAiProvidersPresetsLabel => '프리셋';

  @override
  String get settingsAiProvidersBaseUrlLabel => '베이스 URL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'API 키';

  @override
  String get settingsAiProvidersApiKeyExistingHint => '저장된 키를 유지하려면 비워 두세요';

  @override
  String get settingsAiProvidersShowApiKey => 'API 키 표시';

  @override
  String get settingsAiProvidersHideApiKey => 'API 키 숨기기';

  @override
  String get settingsAiProvidersModelLabel => '모델';

  @override
  String get settingsAiProvidersFetchModels => '모델 가져오기';

  @override
  String get settingsAiProvidersFetchedModelsLabel => '가져온 모델';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      '모델을 가져올 수 없습니다. 베이스 URL과 API 키를 확인하세요.';

  @override
  String get settingsAiProvidersFetchModelsEmpty => '이 엔드포인트에서 반환된 모델이 없습니다.';

  @override
  String get settingsAiProvidersSave => '저장';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI 제공자 설정이 저장되었습니다.';

  @override
  String get settingsAiProvidersRemoveByok => 'BYOK 제거';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'BYOK 자격 증명을 제거할까요?';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      '이 기기에 저장된 API 키가 삭제되고 기능이 Enjoy AI로 돌아갑니다.';

  @override
  String get settingsAiProvidersRemoveByokSuccess => 'BYOK 자격 증명이 제거되었습니다.';

  @override
  String get settingsAiProvidersCancel => '취소';

  @override
  String get settingsAiProvidersComingSoon => '이 기능의 BYOK 설정은 곧 제공됩니다.';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel => 'Azure 구독 키';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure 리전';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => '업체';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'Whisper 모델';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTS 모델';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => '키 편집';

  @override
  String byokNotConfiguredMessage(String modality) {
    return '$modality에 BYOK가 선택되었지만 이 기기에 저장된 API 키가 없습니다.';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      'Settings → AI providers에서 키를 추가하세요.';

  @override
  String get byokValidationApiKeyRequired => 'API 키가 필요합니다.';

  @override
  String get byokValidationBaseUrlRequired => '베이스 URL이 필요합니다.';

  @override
  String get byokValidationBaseUrlInvalid => '베이스 URL은 공개 HTTPS 엔드포인트여야 합니다.';

  @override
  String get byokValidationModelRequired => '모델이 필요합니다.';

  @override
  String get byokValidationRegionRequired => 'Azure 리전이 필요합니다.';

  @override
  String get byokValidationApiSpecRequired => '프로토콜 설정이 불완전합니다.';

  @override
  String get byokValidationAzureKindRequired =>
      '평가 BYOK에는 Azure Speech가 필요합니다.';

  @override
  String get settingsSectionRecording => '녹음';

  @override
  String get settingsSectionRecordingHint => '쉐도잉 테이크에 사용하는 마이크입니다.';

  @override
  String get settingsTranscriptEnrichmentTitle => 'Craft 단어 타이밍 보강';

  @override
  String get settingsTranscriptEnrichmentSubtitle =>
      '켜면 Craft 저장 시 기기 내 정렬로 얻은 단어·음소 시간이 저장됩니다. 끄면 (기본값) 오늘의 합성 줄 타이밍을 유지합니다.';

  @override
  String get settingsTranscriptKaraokeTitle => '현재 단어 강조';

  @override
  String get settingsTranscriptKaraokeSubtitle => '단어 타이밍이 있을 때 말하는 단어를 강조합니다.';

  @override
  String get settingsTranscriptIpaOverlayTitle => '발음 (IPA) 표시';

  @override
  String get settingsTranscriptIpaOverlaySubtitle =>
      '단어 아래에 IPA를 표시합니다. 탭하면 재생됩니다.';

  @override
  String get transcriptDisplaySettingsTitle => '스크립트 표시';

  @override
  String get transcriptIpaUnavailableHint => '먼저 발음을 생성하세요.';

  @override
  String get transcriptKaraokeUnavailableHint => '먼저 단어 타이밍을 생성하세요.';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      '카라오케에는 로컬 파일의 단어 타이밍이 필요합니다.';

  @override
  String get transcriptEnrichOwnedTitle => '단어 타이밍과 발음 생성';

  @override
  String get transcriptEnrichOwnedSubtitle => '이 항목의 오디오를 사용합니다. 재생은 계속 가능합니다.';

  @override
  String get transcriptEnrichYoutubeTitle => '발음 생성';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      '비디오가 다운로드되지 않아 카라오케를 사용할 수 없습니다.';

  @override
  String get transcriptEnrichCancel => '생성 취소';

  @override
  String get transcriptEnrichRetry => '다시 생성해 보기';

  @override
  String get transcriptEnrichFailed => '생성할 수 없습니다. 탭하여 다시 시도하세요.';

  @override
  String get transcriptEnrichWorking => '생성 중…';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$total 중 $completed';
  }

  @override
  String get settingsRecordingMicTitle => '마이크';

  @override
  String settingsRecordingMicAuto(String label) {
    return '자동 · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => '자동 · 시스템 기본값';

  @override
  String get settingsRecordingMicAutoShort => '자동';

  @override
  String get settingsRecordingMicEmpty => '감지된 마이크 없음';

  @override
  String get settingsRecordingMicAutoOption => '자동 (가상 마이크 건너뛰기)';

  @override
  String get settingsRecordingMicDialogTitle => '마이크 선택';

  @override
  String get shadowRecordingSilentWarning =>
      '마이크 신호가 감지되지 않았습니다. Settings → Recording에서 다른 마이크를 선택하세요.';

  @override
  String get shadowRecordingPlaybackFailed => '이 테이크를 재생할 수 없습니다.';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+$seconds초 초과';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '$target초 목표 중 $elapsed초 경과';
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
  String get shadowRecordingFileNotFound => '녹음 파일을 찾을 수 없습니다.';

  @override
  String get hotkeysTitle => '키보드 단축키';

  @override
  String get hotkeysHintFooter => 'Shift+/ (?)를 눌러 이 목록을 여세요.';

  @override
  String get hotkeysCustomizedBadge => '사용자 지정';

  @override
  String get hotkeysSectionKeyboard => '키보드 단축키';

  @override
  String get hotkeysResetBinding => '초기화';

  @override
  String get hotkeysResetAll => '모든 단축키 초기화';

  @override
  String get hotkeysResetAllConfirmTitle => '모든 단축키를 초기화할까요?';

  @override
  String get hotkeysResetAllConfirmMessage =>
      '모든 단축키가 기본값으로 복원됩니다. 사용자 지정 설정은 되돌릴 수 없습니다.';

  @override
  String get hotkeysCaptureTitle => '새 단축키 누르기';

  @override
  String get hotkeysCaptureHint => '키 조합을 누르세요. Escape를 누르면 취소됩니다.';

  @override
  String get hotkeysConflictError => '이미 사용 중인 단축키입니다.';

  @override
  String get hotkeysScopeGlobal => '전역';

  @override
  String get hotkeysScopePlayer => '플레이어';

  @override
  String get hotkeysScopeLibrary => '라이브러리';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => '모달';

  @override
  String get hotkeysDescHelp => '키보드 단축키 표시';

  @override
  String get hotkeysDescSearch => '검색 열기';

  @override
  String get hotkeysDescSettings => '설정 열기';

  @override
  String get hotkeysDescCraft => 'Craft 열기';

  @override
  String get hotkeysDescTogglePlay => '재생 / 일시 정지';

  @override
  String get hotkeysDescToggleExpand => '플레이어 확장/축소 전환';

  @override
  String get hotkeysDescToggleFullscreen => '전체 화면 전환';

  @override
  String get hotkeysDescPrevLine => '이전 줄 재생';

  @override
  String get hotkeysDescNextLine => '다음 줄 재생';

  @override
  String get hotkeysDescReplayLine => '현재 줄 다시 재생';

  @override
  String get hotkeysDescToggleEchoMode => '에코 모드 전환';

  @override
  String get hotkeysDescToggleBlurPractice => '받아쓰기 (텍스트 숨기기)';

  @override
  String get hotkeysDescToggleRecording => '녹음 시작/중지';

  @override
  String get hotkeysDescToggleAssessment => '발음 평가 표시/숨기기';

  @override
  String get hotkeysDescTogglePitchContour => '피치 곡선 표시/숨기기';

  @override
  String get hotkeysDescPlayRecording => '녹음 재생/일시 정지';

  @override
  String get hotkeysDescSlowDown => '재생 속도 늦추기';

  @override
  String get hotkeysDescSpeedUp => '재생 속도 높이기';

  @override
  String get hotkeysDescExpandEchoBackward => '위로 한 줄을 루프에 추가';

  @override
  String get hotkeysDescExpandEchoForward => '아래로 한 줄을 루프에 추가';

  @override
  String get hotkeysDescShrinkEchoBackward => '루프의 첫 줄 제거';

  @override
  String get hotkeysDescShrinkEchoForward => '루프의 마지막 줄 제거';

  @override
  String get hotkeysDescLibrarySearch => '검색에 포커스';

  @override
  String get hotkeysDescCloseModal => '오버레이 닫기, 전체 화면 종료 또는 녹음 취소';

  @override
  String get assessmentTitle => '발음 평가';

  @override
  String get assessmentDescription => '읽기에 대한 상세 채점입니다.';

  @override
  String get assessmentRun => '발음 평가 실행';

  @override
  String get assessmentView => '발음 평가 보기';

  @override
  String get assessmentReassess => '다시 평가';

  @override
  String get assessmentScoring => '채점 중…';

  @override
  String get assessmentScoreAction => '점수';

  @override
  String get assessmentOverallScore => '종합 점수';

  @override
  String get assessmentAccuracy => '정확도';

  @override
  String get assessmentCompleteness => '완성도';

  @override
  String get assessmentFluency => '유창함';

  @override
  String get assessmentProsody => '운율';

  @override
  String get assessmentPronunciationAnalysis => '발음 분석';

  @override
  String get assessmentAccuracyScore => '정확도 점수';

  @override
  String get assessmentSyllables => '음절';

  @override
  String get assessmentPhonemes => '음소';

  @override
  String get assessmentNoRecording => '녹음 파일이 없거나 비어 있습니다.';

  @override
  String get assessmentNoResultSummary => '이 테이크에 대한 상세 점수가 없습니다.';

  @override
  String assessmentRunFailed(String reason) {
    return '평가를 실행할 수 없습니다: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => '누락';

  @override
  String get assessmentErrorTypeInsertion => '추가';

  @override
  String get assessmentErrorTypeMispronunciation => '오발음';

  @override
  String get assessmentErrorTypeUnexpectedBreak => '예상치 못한 끊김';

  @override
  String get assessmentErrorTypeMissingBreak => '누락된 끊김';

  @override
  String get assessmentErrorTypeMonotone => '단조로움';

  @override
  String get assessmentErrorTypeCorrect => '정답';

  @override
  String get assessmentErrorExplOmission => '이 단어가 있어야 하지만 감지되지 않았습니다.';

  @override
  String get assessmentErrorExplInsertion => '원문에 없는 단어가 추가로 감지되었습니다.';

  @override
  String get assessmentErrorExplMispronunciation => '이 단어를 잘못 발음했을 수 있습니다.';

  @override
  String get assessmentErrorExplUnexpectedBreak =>
      '이 단어 앞에서 예상치 못한 일시 정지가 감지되었습니다.';

  @override
  String get assessmentErrorExplMissingBreak => '이 단어 앞의 예상 일시 정지가 감지되지 않았습니다.';

  @override
  String get assessmentErrorExplMonotone => '피치 변화가 예상보다 작았습니다.';

  @override
  String get assessmentErrorExplCorrect => '이 단어에서는 문제가 감지되지 않았습니다.';

  @override
  String get assessmentEmptyReference => '원본 텍스트가 비어 있습니다.';

  @override
  String get assessmentInvalidStored => '저장된 평가 데이터를 읽을 수 없습니다.';

  @override
  String get authSignInTitle => 'Enjoy에 오신 것을 환영합니다';

  @override
  String get authSignInSubtitle =>
      '로그인하여 라이브러리를 동기화하고, 학습 진행 상황을 추적하고, 중단한 곳부터 이어가세요.';

  @override
  String get authBrandHeadline => '먼저 원음, 그다음 내 목소리.';

  @override
  String get authBrandBody => '줄별로 듣고 문장마다 따라 말하며 얼마나 가까운지 들어 보세요.';

  @override
  String get authSignInCta => '계속';

  @override
  String get authContinueWithGoogle => 'Google로 계속하기';

  @override
  String get authContinueWithApple => 'Apple로 계속하기';

  @override
  String get authContinueWithEmail => '이메일로 계속하기';

  @override
  String get authOtherSignInOptions => '다른 로그인 옵션';

  @override
  String get authOrDivider => '또는';

  @override
  String get authEmailPrompt => '이메일로 1회용 코드를 보내드립니다.';

  @override
  String get authEmailLabel => '이메일';

  @override
  String get authEmailInvalid => '유효한 이메일 주소를 입력하세요.';

  @override
  String get authSendOtp => '코드 보내기';

  @override
  String get authOtpTitle => '인증 코드 입력';

  @override
  String authOtpSentTo(String email) {
    return '$email(으)로 코드를 보냈습니다';
  }

  @override
  String get authOtpLabel => '6자리 코드';

  @override
  String get authOtpInputSemantics => '일회용 패스코드';

  @override
  String get authVerifyOtp => '인증';

  @override
  String get authOtpResend => '코드 다시 보내기';

  @override
  String authOtpResendIn(int seconds) {
    return '$seconds초 후 다시 보내기';
  }

  @override
  String get authChangeEmail => '이메일 변경';

  @override
  String get authOtpResumeTitle => '로그인 완료';

  @override
  String authOtpResumeSubtitle(String email) {
    return '$email(으)로 보낸 인증 코드를 입력하세요';
  }

  @override
  String get authOtpResumeAction => '인증 계속하기';

  @override
  String get authWebSignInWaiting => '브라우저에서 로그인을 완료하세요…';

  @override
  String get authWaitingForApproval => '로그인 마무리 중…';

  @override
  String get authCancel => '취소';

  @override
  String get authSignedInSuccess => '로그인되었습니다';

  @override
  String get authReloadSignInPage => '로그인 페이지 새로고침';

  @override
  String get authOpenInSystemBrowser => '시스템 브라우저에서 열기';

  @override
  String get authSignOut => '로그아웃';

  @override
  String get profileTitle => '프로필';

  @override
  String get profileRefreshTooltip => '프로필 새로고침';

  @override
  String get profileFieldName => '사용자 이름';

  @override
  String get profileFieldEmail => '이메일';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'Mixin ID';

  @override
  String get profileMixinNotLinked => '연결 안 됨';

  @override
  String get profileEditTitle => '프로필 편집';

  @override
  String get profileEditEntry => '프로필 편집';

  @override
  String get profileEditEntryHint => '사용자 이름, 아바타, 계정 ID';

  @override
  String get profileChangeAvatar => '아바타 변경';

  @override
  String get profileAvatarTooLarge => '아바타는 2MB 이하여야 합니다';

  @override
  String get profileAvatarUnsupportedType => '아바타는 JPEG, PNG 또는 WebP여야 합니다';

  @override
  String get profileAvatarEmpty => '업로드할 이미지 선택';

  @override
  String get profileAvatarUploadFailed => '아바타를 업로드할 수 없습니다. 다시 시도하세요.';

  @override
  String get profileCopied => '복사됨';

  @override
  String get profileFieldGoal => '일일 목표 (분)';

  @override
  String get profileFieldLearningLanguage => '학습 언어';

  @override
  String get profileFieldNativeLanguage => '모국어';

  @override
  String get profileFieldRequired => '필수';

  @override
  String get profileSave => '저장';

  @override
  String get profileSaveSuccess => '프로필이 저장되었습니다';

  @override
  String get profileSubscriptionFree => '무료';

  @override
  String get profileSubscriptionPro => 'Pro';

  @override
  String profileCreditsAvailable(String available, String limit) {
    return '오늘 크레딧: $available / $limit';
  }

  @override
  String get profileStatTodayTitle => '오늘';

  @override
  String get profileStatWeekTitle => '이번 주';

  @override
  String get profileStatMonthTitle => '이번 달';

  @override
  String get profileSectionPractice => '연습';

  @override
  String get profileSectionPracticeHint => '계정에서 동기화된 연습 시간';

  @override
  String get profileCreditsUsageTile => '크레딧 사용량';

  @override
  String get profileCreditsUsageSubtitle => '계정의 AI 크레딧 사용 내역 보기';

  @override
  String get profileSectionAccount => '계정';

  @override
  String get profileSectionAccountHint => '일일 크레딧과 사용 기록';

  @override
  String get profileSectionPreferences => '환경 설정';

  @override
  String get profileSectionPreferencesHint => '일일 목표와 언어 설정';

  @override
  String get profileSignOutConfirmTitle => '로그아웃할까요?';

  @override
  String get profileSignOutConfirmMessage => '동기화와 AI 기능을 사용하려면 다시 로그인해야 합니다.';

  @override
  String get profileSubscriptionTile => '구독';

  @override
  String get profileSubscriptionSubtitle => '내 요금제를 보고 Pro로 업그레이드';

  @override
  String get subscriptionTitle => '구독';

  @override
  String get subscriptionDescription => '구독 요금제와 Pro 혜택 관리';

  @override
  String get subscriptionErrorLoading => '구독 상태를 불러오지 못했습니다';

  @override
  String get subscriptionStatusCardTitle => '구독 상태';

  @override
  String get subscriptionCurrentPlan => '현재 요금제';

  @override
  String get subscriptionStatusTier => '등급';

  @override
  String get subscriptionStatusActive => '상태';

  @override
  String get subscriptionActive => '활성';

  @override
  String get subscriptionInactive => '비활성';

  @override
  String get subscriptionStatusExpiration => '만료';

  @override
  String get subscriptionNeverExpires => '만료 없음';

  @override
  String subscriptionExpiresOn(String date) {
    return '$date에 만료';
  }

  @override
  String get subscriptionStatusCreditsLimit => '일일 크레딧 한도';

  @override
  String subscriptionDailyCredits(String count) {
    return '크레딧 $count개';
  }

  @override
  String get subscriptionTierComparisonTitle => '요금제 선택';

  @override
  String get subscriptionTierFreeName => '무료';

  @override
  String get subscriptionTierFreeDescription => '가벼운 사용에 딱 맞음';

  @override
  String get subscriptionTierFreePrice => '무료';

  @override
  String get subscriptionTierLiteName => 'Lite';

  @override
  String get subscriptionTierLiteDescription => '매일 학습하는 분께';

  @override
  String get subscriptionTierProName => 'Pro';

  @override
  String get subscriptionTierProDescription => '열심히 학습하는 분께';

  @override
  String get subscriptionFeatureTranslation => '번역';

  @override
  String get subscriptionFeatureSmartTranslation => '스마트 번역';

  @override
  String get subscriptionFeatureDictionary => '사전';

  @override
  String get subscriptionFeatureAsr => '음성 인식';

  @override
  String get subscriptionFeatureTts => '음성 합성';

  @override
  String get subscriptionFeatureAssessment => '발음 평가';

  @override
  String get subscriptionFeaturePaidFlashcards => '단어 카드 다운로드';

  @override
  String get subscriptionFeaturePaidMoreComing => '더 많은 기능 제공 예정';

  @override
  String get subscriptionUpgrade => 'Pro로 업그레이드';

  @override
  String get subscriptionUpgradeShort => '업그레이드';

  @override
  String get subscriptionRecommendedPlan => '추천';

  @override
  String get subscriptionExtend => '구독 연장';

  @override
  String get subscriptionPurchaseTitle => 'Pro 구독 구매';

  @override
  String get subscriptionPurchaseSelectDuration => '기간 선택';

  @override
  String get subscriptionPurchaseDuration => '기간';

  @override
  String get subscriptionPurchaseOneMonth => '1개월';

  @override
  String get subscriptionPurchaseOneSeason => '1시즌';

  @override
  String get subscriptionPurchaseOneYear => '1년';

  @override
  String get subscriptionPurchaseCustomDuration => '사용자 지정';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => '개월 수';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => '1~12개월 사이로 입력하세요';

  @override
  String subscriptionPurchaseMonths(int count) {
    return '$count개월';
  }

  @override
  String get subscriptionPurchasePaymentMethod => '결제 수단';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => '암호화폐';

  @override
  String get subscriptionPaymentMethodCard => '카드';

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
  String get subscriptionPaymentMethodAndMore => '등';

  @override
  String get subscriptionTotalPriceLabel => '합계';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => '결제로 이동';

  @override
  String get subscriptionRedirectingToPayment => '결제 페이지로 이동 중…';

  @override
  String get subscriptionPaymentUrlMissing => '결제 URL을 사용할 수 없습니다';

  @override
  String get subscriptionPaymentLaunchFailed => '결제 페이지를 열 수 없습니다';

  @override
  String get subscriptionPurchaseFailed => '구매에 실패했습니다';

  @override
  String get subscriptionMobilePurchaseTitle => '모바일 구매 곧 제공 예정';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'iOS와 Android 인앱 구매는 아직 사용할 수 없습니다. 웹이나 데스크톱 앱에서 이미 Pro를 보유하고 있다면 상태가 위에 표시됩니다.';

  @override
  String get subscriptionCreditsLimitMessage =>
      'AI 크레딧 한도에 도달했습니다. 더 높은 한도를 위해 업그레이드하세요.';

  @override
  String get subscriptionViewPlans => '요금제 보기';

  @override
  String get subscriptionUpgradedToPro => '이제 Pro입니다. 즐기세요!';

  @override
  String get subscriptionVerifyingUpgrade => '업그레이드 확인 중…';

  @override
  String get subscriptionVerifyTimeout =>
      '아직 업그레이드를 확인하지 못했습니다. 백그라운드에서 계속 확인합니다.';

  @override
  String get creditsUsageTitle => '크레딧 사용량';

  @override
  String get creditsUsageDescription => 'Enjoy AI 워커의 크레딧 확인 기록 (UTC 날짜)입니다.';

  @override
  String get creditsUsageStartDate => '시작 날짜';

  @override
  String get creditsUsageEndDate => '종료 날짜';

  @override
  String get creditsUsageServiceType => '서비스';

  @override
  String get creditsUsageClearFilters => '필터 지우기';

  @override
  String get creditsUsageError => '사용량을 불러올 수 없습니다';

  @override
  String get creditsUsageErrorDescription =>
      'Settings에서 네트워크와 AI API 베이스 URL을 확인하세요.';

  @override
  String get creditsUsageRetry => '다시 시도';

  @override
  String get creditsUsageNoRecords => '기록 없음';

  @override
  String get creditsUsageNoRecordsWithFilters => '필터를 변경하거나 지워 보세요.';

  @override
  String get creditsUsageNoRecordsDescription =>
      '로그인 상태에서 AI 기능을 사용하면 여기에 사용량이 표시됩니다.';

  @override
  String get creditsUsageTableDate => '날짜';

  @override
  String get creditsUsageTableTime => '시간';

  @override
  String get creditsUsageTableService => '서비스';

  @override
  String get creditsUsageTableTier => '등급';

  @override
  String get creditsUsageTableRequired => '필수';

  @override
  String get creditsUsageTableUsedBefore => '사용 전';

  @override
  String get creditsUsageTableUsedAfter => '사용 후';

  @override
  String get creditsUsageTableStatus => '상태';

  @override
  String get creditsUsageAllowed => '허용됨';

  @override
  String get creditsUsageDenied => '거부됨';

  @override
  String creditsUsagePageInfo(int page) {
    return '페이지 $page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '$count개 표시 중';
  }

  @override
  String get creditsUsagePrevious => '이전';

  @override
  String get creditsUsageNext => '다음';

  @override
  String get creditsServiceTypeAll => '전체';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => '번역';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => '평가';

  @override
  String get settingsSectionSyncHint => '업로드 대기열, 오프라인 상태, 수동 동기화';

  @override
  String get settingsSectionAppearanceLanguageHint => '테마와 읽고 배우고 말하는 언어';

  @override
  String get hotkeysSectionKeyboardHint => '단축키 참조 및 사용자 지정';

  @override
  String get settingsSectionAdvancedHint => 'API 엔드포인트와 실험 기능 토글';

  @override
  String get settingsSectionDeveloperHint => '진단과 내부 도구';

  @override
  String get settingsSectionAboutHint => '버전, 라이선스, 링크';

  @override
  String get settingsSectionSync => '클라우드 동기화';

  @override
  String get syncSettingsTileTitle => '동기화 상태';

  @override
  String get syncSettingsTileSubtitleSignedOut => '라이브러리와 녹음을 동기화하려면 로그인하세요';

  @override
  String get syncSettingsTileSubtitleUpToDate => '최신 상태';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable개 대기 중 · $failed개 실패';
  }

  @override
  String get syncScreenTitle => '동기화 상태';

  @override
  String get syncScreenLastSyncLabel => '마지막 동기화 성공';

  @override
  String get syncScreenLastSyncNever => '없음';

  @override
  String get syncScreenStatRetryable => '업로드 대기 중';

  @override
  String get syncScreenStatFailed => '영구 실패';

  @override
  String get syncScreenSyncNow => '지금 동기화';

  @override
  String get syncScreenRetryFailed => '실패한 항목 다시 시도';

  @override
  String get syncScreenRepullVocabulary => '단어장 다시 가져오기';

  @override
  String get syncScreenSignedOutBody => 'Enjoy 계정으로 로그인하여 기기 간 메타데이터를 동기화하세요.';

  @override
  String get syncScreenGoSignIn => '로그인';

  @override
  String get cloudScreenTitle => '클라우드';

  @override
  String get cloudTabAudio => '오디오';

  @override
  String get cloudTabVideo => '비디오';

  @override
  String get cloudSignedOutBody => 'Enjoy 계정에 저장된 미디어를 보려면 로그인하세요.';

  @override
  String get cloudAddToLibrary => '라이브러리에 추가';

  @override
  String get cloudAlreadyInLibrary => '이미 라이브러리에 있음';

  @override
  String get cloudAddedToLibrary => '로컬 라이브러리에 추가되었습니다.';

  @override
  String get cloudEmpty => '이 목록에 항목이 없습니다.';

  @override
  String get cloudHasMediaUrlHint => '열면 저장한 URL에서 스트리밍합니다.';

  @override
  String get cloudNoMediaUrlHint =>
      '원격 파일 URL이 없습니다. 이 항목을 열면 플레이어에서 파일을 찾아보세요.';

  @override
  String get cloudRefreshTooltip => '이 탭 새로고침';

  @override
  String get cloudAddToLibraryTooltip => '라이브러리에 추가';

  @override
  String get cloudEmptyAudioTitle => '아직 클라우드 오디오가 없습니다';

  @override
  String get cloudEmptyAudioSubtitle => '로그인 중에 저장한 항목이 여기에 표시됩니다.';

  @override
  String get cloudEmptyVideoTitle => '아직 클라우드 비디오가 없습니다';

  @override
  String get cloudEmptyVideoSubtitle => '로그인 중에 저장한 항목이 여기에 표시됩니다.';

  @override
  String get syncSnackSuccess => '동기화가 성공적으로 완료되었습니다.';

  @override
  String syncSnackIssues(int synced, int failed) {
    return '동기화 완료: $synced개 성공, $failed개 실패.';
  }

  @override
  String get syncQueueDetails => '대기열 상세';

  @override
  String get syncQueueEmpty => '대기열에 아무것도 없습니다.';

  @override
  String get settingsSectionAdvanced => '고급';

  @override
  String get settingsApiBaseUrl => 'API 베이스 URL';

  @override
  String get settingsApiBaseUrlHint => '예: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'API URL 저장';

  @override
  String get settingsAiApiBaseUrl => 'AI API 베이스 URL';

  @override
  String get settingsAiApiBaseUrlHint => '예: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'AI API URL 저장';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'API URL 사용';

  @override
  String get settingsAiApiBaseUrlCleared => 'AI API가 이제 메인 API URL을 따릅니다.';

  @override
  String get settingsAccountSignedOut => '로그인 안 됨';

  @override
  String get settingsAccountOpenProfile => '프로필 열기';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tier 요금제';
  }

  @override
  String get settingsAccountSignIn => '로그인';

  @override
  String get errorNetwork => '네트워크 오류';

  @override
  String get errorUnauthorized => '세션이 만료되었습니다. 다시 로그인하세요';

  @override
  String get communityActivity => '커뮤니티 활동';

  @override
  String get communityToday => '오늘의 커뮤니티';

  @override
  String get homeRecordingsToday => '녹음';

  @override
  String get homePracticeTime => '연습 시간';

  @override
  String get homeActiveLearners => '활성 학습자';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count명이 학습 중',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => '활성 사용자 없음';

  @override
  String get homeTodaysGoal => '오늘의 목표';

  @override
  String get homeMinutes => '분';

  @override
  String get homeCompleted => '완료';

  @override
  String get homeGoalCompleted => '목표 달성! 잘했어요!';

  @override
  String get homeGoalAlmostThere => '거의 다 왔어요! 계속하세요!';

  @override
  String get homeGoalHalfway => '절반 왔어요! 할 수 있어요!';

  @override
  String get homeGoalGoodStart => '좋은 시작! 계속 연습하세요!';

  @override
  String get homeGoalJustStarted => '방금 시작! 1분이 소중합니다!';

  @override
  String get homeGoalStartNow => '지금 바로 연습을 시작하세요!';

  @override
  String get mediaLocateTitle => '미디어 파일 찾기';

  @override
  String get mediaLocateBody =>
      '이 항목은 다른 기기에서 추가되었습니다. 이 컴퓨터에서 같은 파일을 선택하세요. 안전한 지문으로 라이브러리 항목과 일치하는지 확인합니다.';

  @override
  String get mediaLocateChooseFile => '파일 선택';

  @override
  String get mediaLocateHashMismatch =>
      '그 파일은 이 항목과 일치하지 않습니다. 올바른 파일을 선택했는지 확인하세요.';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return '예상 크기: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => '예상 크기: 알 수 없음';

  @override
  String get libraryDeleteMediaTitle => '라이브러리에서 삭제할까요?';

  @override
  String libraryDeleteMediaMessage(String title) {
    return '\"$title\"을(를) 이 기기에서 제거합니다. 되돌릴 수 없습니다.';
  }

  @override
  String get libraryDeleteMediaTooltip => '라이브러리에서 삭제';

  @override
  String get libraryMediaDeleted => '라이브러리에서 제거되었습니다.';

  @override
  String get libraryDeleteMediaFailed => '이 항목을 제거할 수 없습니다.';

  @override
  String get cloudSyncBadgeSynced => '클라우드에 동기화됨';

  @override
  String get cloudSyncBadgePending => '동기화 대기 중';

  @override
  String get cloudSyncBadgeLocalOnly => '로컬 전용';

  @override
  String get settingsSectionDeveloper => '개발자';

  @override
  String get settingsAiPlaygroundTileTitle => 'AI 플레이그라운드';

  @override
  String get settingsAiPlaygroundTileSubtitle => 'ASR, 채팅, 번역, 사전 API 연습';

  @override
  String get aiPlaygroundTitle => 'AI 플레이그라운드';

  @override
  String get aiPlaygroundIntro =>
      'Enjoy 클라우드나 Settings → AI providers의 BYOK 자격 증명으로 AI 기능을 연습하세요. 번역과 사전은 LLM 제공자를 따릅니다.';

  @override
  String get aiPlaygroundActiveProviders => '활성 제공자';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => '오디오 파일 선택';

  @override
  String get aiPlaygroundTranscribe => '전사';

  @override
  String get aiPlaygroundChatSystem => '시스템 (선택 사항)';

  @override
  String get aiPlaygroundChatUser => '사용자 메시지';

  @override
  String get aiPlaygroundSendChat => '채팅 보내기';

  @override
  String get aiPlaygroundTranslateSource => '원본 언어';

  @override
  String get aiPlaygroundTranslateTarget => '대상 언어';

  @override
  String get aiPlaygroundTranslateText => '번역할 텍스트';

  @override
  String get aiPlaygroundTranslate => '번역';

  @override
  String get aiPlaygroundDictWord => '단어';

  @override
  String get aiPlaygroundDictSource => '원본 언어';

  @override
  String get aiPlaygroundDictTarget => '대상 언어';

  @override
  String get aiPlaygroundDictLookup => '사전 조회';

  @override
  String get aiPlaygroundAssessmentReference => '참조 텍스트 (말한 내용)';

  @override
  String get aiPlaygroundAssessmentLanguage => '언어 (예: en, en-US)';

  @override
  String get aiPlaygroundAssess => '발음 평가 실행';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS는 아직 연결되지 않았습니다. 합성용 TTS BYOK는 AI providers에서 설정하세요. 평가는 위에 표시된 제공자를 사용합니다.';

  @override
  String get aiPlaygroundOutput => '출력';

  @override
  String get aiPlaygroundClearOutput => '출력 지우기';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => '채팅';

  @override
  String get aiPlaygroundSectionTranslation => '번역';

  @override
  String get aiPlaygroundSectionDictionary => '사전';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / 평가';

  @override
  String get youtubePasteFromClipboard => '붙여넣기';

  @override
  String get settingsSubtitle => '공부 방식에 맞게 Enjoy를 조정하세요.';

  @override
  String get settingsAuthLoadFailed =>
      '계정을 새로고침할 수 없습니다. 연결 상태를 확인하고 다시 시도하세요.';

  @override
  String get settingsSectionAppearanceLanguage => '모양 및 언어';

  @override
  String get settingsAppearanceTheme => '테마';

  @override
  String get settingsAppearanceThemeValue => '다크 · 시네마틱';

  @override
  String get settingsAppearanceThemeSystem => '시스템';

  @override
  String get settingsAppearanceThemeLight => '라이트';

  @override
  String get settingsAppearanceThemeDark => '다크';

  @override
  String get settingsAppearanceDisplayLanguage => '표시 언어';

  @override
  String get settingsAppearanceLearningLanguage => '학습 언어';

  @override
  String get settingsAppearanceNativeLanguage => '모국어';

  @override
  String get settingsAppearanceSyncedFromProfile => '계정 프로필에서 동기화됨';

  @override
  String get settingsLanguageSubtitleSignedIn =>
      '온라인 상태일 때 Enjoy 프로필도 업데이트합니다.';

  @override
  String get settingsLanguageSubtitleDeviceOnly => '로그인할 때까지 이 기기에 저장됩니다.';

  @override
  String get settingsNativeLanguageGateSubtitle =>
      '학습 언어에 사용할 수 있는 모국어가 하나뿐입니다.';

  @override
  String get settingsLanguageOptionEnUs => '영어 (미국)';

  @override
  String get settingsLanguageOptionEnGb => '영어 (영국)';

  @override
  String get settingsLanguageOptionJaJp => '일본어';

  @override
  String get settingsLanguageOptionKoKr => '한국어';

  @override
  String get settingsLanguageOptionEsEs => '스페인어 (스페인)';

  @override
  String get settingsLanguageOptionEsMx => '스페인어 (멕시코)';

  @override
  String get settingsLanguageOptionFrFr => '프랑스어 (프랑스)';

  @override
  String get settingsLanguageOptionFrCa => '프랑스어 (캐나다)';

  @override
  String get settingsLanguageOptionZhCn => '중국어 (간체)';

  @override
  String get settingsLanguageOptionArEg => '아랍어 (이집트)';

  @override
  String get settingsLanguageOptionArSa => '아랍어 (사우디아라비아)';

  @override
  String get settingsLanguageOptionNbNo => '노르웨이어 (보크몰)';

  @override
  String get settingsLearningLanguageSubtitle => 'Discover와 가져오기 제안의 기본 언어입니다.';

  @override
  String get settingsLanguagePickerTitleLearning => '학습 언어';

  @override
  String get mediaLanguageUnknown => '알 수 없음';

  @override
  String get mediaLanguagePickerTitle => '콘텐츠 언어';

  @override
  String get mediaEditLanguage => '언어 편집';

  @override
  String get mediaSetLanguageAction => '언어 설정';

  @override
  String get mediaLanguageUpdated => '언어가 업데이트되었습니다.';

  @override
  String get mediaLanguageUpdateFailed => '언어를 업데이트할 수 없습니다.';

  @override
  String get mediaEditDetails => '상세 정보 편집';

  @override
  String get mediaDetailsTitleLabel => '제목';

  @override
  String get mediaDetailsSave => '저장';

  @override
  String get mediaDetailsUpdated => '상세 정보가 업데이트되었습니다.';

  @override
  String get mediaDetailsUpdateFailed => '상세 정보를 업데이트할 수 없습니다.';

  @override
  String get mediaDetailsMissing => '이 항목은 더 이상 라이브러리에 없습니다.';

  @override
  String get assessmentUnavailableLanguage => '이 언어에서는 발음 평가를 사용할 수 없습니다.';

  @override
  String get discoverLanguageFilterAll => '모든 언어';

  @override
  String get discoverLanguageFilterLabel => '언어';

  @override
  String get settingsNativeMustDifferHint => '학습 언어와 달라야 합니다.';

  @override
  String get settingsLanguagePickerTitleDisplay => '표시 언어';

  @override
  String get settingsLanguagePickerTitleNative => '모국어';

  @override
  String get profileFieldDisplayLanguage => '표시 언어';

  @override
  String get profileLearningLanguageReadOnly => '학습 중인 언어를 선택하세요.';

  @override
  String get settingsKeyboardOpenCheatsheet => '단축키 치트시트 열기';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle => '모든 단축키를 둘러보고 사용자 지정하세요';

  @override
  String get settingsKeyboardCustomizeTitle => '단축키 사용자 지정';

  @override
  String hotkeysHelpSubtitle(String key) {
    return '이 목록을 열려면 언제든지 $key를 누르세요.';
  }

  @override
  String get hotkeysHelpSearchHint => '단축키 검색';

  @override
  String get hotkeysHelpEmpty => '일치하는 단축키 없음';

  @override
  String get hotkeysHelpCustomize => '단축키 사용자 지정';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return '행을 탭하여 변경하세요. 언제든지 $key를 누르세요.';
  }

  @override
  String get hotkeysFilterHint => '단축키 필터';

  @override
  String get hotkeysResetTooltip => '이 단축키 초기화';

  @override
  String get hotkeysEditTooltip => '단축키 변경';

  @override
  String get settingsAboutMadeWithCare => '언어 학습자를 위해 정성껏 만들었습니다.';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => '오픈 소스';

  @override
  String get settingsAboutOpenSourceSubtitle => 'GitHub에서 소스 코드 보기';

  @override
  String get settingsAboutContactTitle => '개발자에게 문의';

  @override
  String get settingsAboutContactSubtitle => '피드백을 보내거나 버그를 직접 신고하세요';

  @override
  String get settingsAboutContactEmailLabel => '이메일';

  @override
  String get settingsAboutContactWeChatLabel => 'WeChat';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail => '이메일을 클립보드에 복사했습니다';

  @override
  String get settingsAboutContactCopiedWeChat => 'WeChat ID를 클립보드에 복사했습니다';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID를 클립보드에 복사했습니다';

  @override
  String get settingsDiagnosticsLoggingTitle => '진단 로깅';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'YouTube, 동기화, 로그인 문제에 대한 추가 상세 기록';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      '로그는 내보내기 전까지 이 기기에 남아 있습니다. 토큰과 쿠키는 삭제 처리됩니다.';

  @override
  String get settingsDiagnosticsExportTitle => '진단 보고서 내보내기';

  @override
  String get settingsDiagnosticsExportSubtitle => '지원을 위해 최근 로그 zip 저장';

  @override
  String get settingsDiagnosticsExportSuccess => '진단 보고서가 저장되었습니다.';

  @override
  String get settingsDiagnosticsExportError => '진단 보고서를 내보낼 수 없습니다.';

  @override
  String get settingsCheckForUpdatesTitle => '업데이트 확인';

  @override
  String get settingsCheckForUpdatesSubtitle => '더 새로운 직접 다운로드 빌드가 있는지 확인';

  @override
  String get updateAvailableTitle => '업데이트 사용 가능';

  @override
  String get updateAvailableBadgeSemantics => '업데이트 사용 가능';

  @override
  String get updateMandatoryTitle => '업데이트 필요';

  @override
  String updateVersionLine(String current, String latest) {
    return '설치됨 $current → $latest';
  }

  @override
  String get updateNow => '지금 업데이트';

  @override
  String get updateLater => '나중에';

  @override
  String get updateDismiss => '닫기';

  @override
  String get updateCancel => '취소';

  @override
  String get updateRetry => '다시 시도';

  @override
  String get updatePreparing => '다운로드 준비 중…';

  @override
  String updateDownloading(int percent) {
    return '업데이트 다운로드 중… $percent%';
  }

  @override
  String get updateVerifying => '다운로드 확인 중…';

  @override
  String get updateOpeningInstaller => '설치 프로그램 여는 중…';

  @override
  String get updateErrorDownload => '다운로드에 실패했습니다. 연결 상태를 확인하고 다시 시도하세요.';

  @override
  String get updateErrorChecksum => '다운로드가 손상되었습니다. 다시 시도하세요.';

  @override
  String get updateErrorPermission =>
      '설치 권한이 거부되었습니다. 시스템 설정에서 이 앱의 설치를 허용한 뒤 다시 시도하세요.';

  @override
  String get updateErrorAlreadyRunning => '업데이트 다운로드가 이미 진행 중입니다.';

  @override
  String get updateErrorInstallation => '설치 프로그램을 열 수 없습니다. 다시 시도하세요.';

  @override
  String get updateErrorGeneric => '업데이트에 실패했습니다. 다시 시도하세요.';

  @override
  String get updateUpToDate => '최신 버전입니다.';

  @override
  String get updateCheckOffline => '업데이트를 확인할 수 없습니다. 연결 상태를 확인하세요.';

  @override
  String get updateStoreChannelHint =>
      '이 빌드는 TestFlight 또는 Play 스토어에서 가져왔습니다. 업데이트는 스토어가 처리합니다.';

  @override
  String get lookupSheetTitle => '조회';

  @override
  String get lookupSectionTranslation => '번역';

  @override
  String get lookupSectionContextualTranslation => '문맥 번역';

  @override
  String get lookupSectionDictionary => '정의';

  @override
  String get lookupLoading => '로딩 중…';

  @override
  String get lookupErrorRetry => '다시 시도';

  @override
  String get lookupEmpty => '결과 없음.';

  @override
  String get lookupLemma => '표제어';

  @override
  String get lookupIpa => 'IPA';

  @override
  String get lookupExamples => '예문';

  @override
  String get lookupClose => '닫기';

  @override
  String get lookupCopy => '복사';

  @override
  String get lookupCopySuccess => '클립보드에 복사했습니다';

  @override
  String get lookupTapToExpand => '펼치면 로드됩니다';

  @override
  String get lookupSourceLanguage => '원본 언어';

  @override
  String get lookupTargetLanguage => '대상 언어';

  @override
  String get lookupSwapLanguages => '언어 교환';

  @override
  String get lookupPickSourceTitle => '원본 언어 선택';

  @override
  String get lookupPickTargetTitle => '대상 언어 선택';

  @override
  String get lookupRefresh => '새로고침';

  @override
  String get lookupCloudRequiresSignIn =>
      '클라우드 사전, 번역, 문맥 번역을 사용하려면 Settings에서 로그인하세요.';

  @override
  String get lookupLanguageEnUs => 'English';

  @override
  String get lookupLanguageEnGb => '영어 (영국)';

  @override
  String get lookupLanguageZhCn => '中文';

  @override
  String get lookupLanguageJaJp => '日本語';

  @override
  String get lookupLanguageKoKr => '한국어';

  @override
  String get lookupLanguageEsEs => 'Español (España)';

  @override
  String get lookupLanguageEsMx => 'Español (México)';

  @override
  String get lookupLanguageFrFr => 'Français (France)';

  @override
  String get lookupLanguageFrCa => 'Français (Canada)';

  @override
  String get lookupLanguageDeDe => 'Deutsch';

  @override
  String get lookupLanguageItIt => 'Italiano';

  @override
  String get lookupLanguagePtBr => 'Português (Brasil)';

  @override
  String get lookupLanguagePtPt => 'Português (Portugal)';

  @override
  String get lookupLanguageRuRu => 'Русский';

  @override
  String get lookupSourceResetToLearning => '원본 언어가 학습 기본값으로 초기화되었습니다';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '오늘 $n개 남음';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return '거의 소진 — 오늘 $n개 남음';
  }

  @override
  String get vocabularyAddToVocabulary => '단어장에 추가';

  @override
  String get vocabularyAddContext => '문맥 추가';

  @override
  String get vocabularyAlreadyInVocabulary => '이미 단어장에 있음';

  @override
  String get vocabularyAdding => '추가 중…';

  @override
  String get vocabularyAddWord => '단어 추가';

  @override
  String get vocabularyAddWordDescription => '나중에 복습할 단어를 추가하세요. 문맥이 필요 없습니다.';

  @override
  String get vocabularyAddWordPlaceholder => '단어를 입력하세요…';

  @override
  String get vocabularyWordAdded => '단어가 추가되었습니다';

  @override
  String get vocabularyAddWordFailed => '단어를 추가할 수 없습니다.';

  @override
  String get vocabularyRemoving => '제거 중…';

  @override
  String get vocabularyConfirmDeleteTitle => '단어장에서 제거할까요?';

  @override
  String get vocabularyConfirmDeleteBody => '단어와 모든 문맥이 삭제됩니다.';

  @override
  String get vocabularyCancel => '취소';

  @override
  String get vocabularyDelete => '삭제';

  @override
  String get vocabularyTitle => '단어장';

  @override
  String get vocabularyProfileEntry => '단어장';

  @override
  String get vocabularyProfileEntryHint => '저장한 단어와 플래시카드 복습';

  @override
  String get vocabularyReview => '복습';

  @override
  String get vocabularyAllWords => '모든 단어';

  @override
  String get vocabularyTotal => '합계';

  @override
  String get vocabularyDue => '복습 예정';

  @override
  String get vocabularyStatusNew => '새 단어';

  @override
  String get vocabularyStatusLearning => '학습 중';

  @override
  String get vocabularyStatusReviewing => '복습 중';

  @override
  String get vocabularyStatusMastered => '마스터함';

  @override
  String get vocabularyNoWords => '아직 단어가 없습니다';

  @override
  String get vocabularyNoWordsDescription =>
      '단어를 직접 입력해 추가하거나, 스크립트에서 텍스트를 선택해 문맥과 함께 저장하세요.';

  @override
  String get vocabularyNoDueItems => '지금 복습할 것이 없습니다';

  @override
  String get vocabularyNoDueItemsDescription =>
      '전체 단어, 상태별, 언어별, 무작위 세트로 사용자 지정 복습을 시작할 수 있습니다.';

  @override
  String get vocabularyNoMatches => '일치하는 단어 없음';

  @override
  String get vocabularyNoMatchesDescription =>
      '다른 검색어를 사용하거나 상태·언어 필터를 지워 보세요.';

  @override
  String get vocabularyListLoadFailed => '단어장을 불러올 수 없습니다.';

  @override
  String get vocabularyCustomReview => '사용자 지정 복습';

  @override
  String get vocabularySelectReviewItems => '복습할 내용 선택';

  @override
  String get vocabularyReviewDueItems => '복습 예정 항목';

  @override
  String get vocabularyReviewDueHint => '오늘 또는 이전에 예정된 단어';

  @override
  String get vocabularyReviewAll => '모든 단어';

  @override
  String get vocabularyReviewAllHint => '단어장의 모든 단어 복습';

  @override
  String get vocabularyReviewByStatus => '상태별';

  @override
  String get vocabularyReviewByStatusHint => '새 단어, 학습 중, 복습 중, 마스터함에 집중';

  @override
  String get vocabularyReviewByLanguage => '언어별';

  @override
  String get vocabularyReviewByLanguageHint => '세션을 원본 언어 하나로 제한';

  @override
  String get vocabularyReviewRandom => '무작위';

  @override
  String get vocabularyReviewRandomHint => '섞어서 짧은 연습 세트 가져오기';

  @override
  String get vocabularyNumberOfWords => '단어 수';

  @override
  String vocabularyQueueCount(int count) {
    return '단어 $count개';
  }

  @override
  String get vocabularyStartReview => '복습 시작';

  @override
  String get vocabularyEmptyQueue => '이 선택과 일치하는 단어가 없습니다.';

  @override
  String get vocabularyExitReview => '복습 종료';

  @override
  String get vocabularyHowWellDoYouKnow => '이 단어를 얼마나 잘 아나요?';

  @override
  String get vocabularyDontKnow => '모름';

  @override
  String get vocabularyKnow => '앎';

  @override
  String get vocabularyKnowWell => '잘 앎';

  @override
  String get vocabularySkip => '건너뛰기';

  @override
  String get vocabularyUndo => '실행 취소';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String vocabularyRemaining(int count) {
    return '$count개 남음';
  }

  @override
  String get vocabularyFlipBack => '뒤집어 돌아가기';

  @override
  String get vocabularyReviewComplete => '복습 완료';

  @override
  String get vocabularyReviewCompleteDescription => '잘했어요. 평가가 저장되었습니다.';

  @override
  String get vocabularyDone => '완료';

  @override
  String get vocabularySearchPlaceholder => '단어 검색';

  @override
  String get vocabularyFilterStatus => '상태';

  @override
  String get vocabularyFilterLanguage => '언어';

  @override
  String get vocabularyFilterAll => '전체';

  @override
  String get vocabularyFilters => '필터';

  @override
  String get vocabularyContext => '문맥';

  @override
  String get vocabularyDictionary => '사전';

  @override
  String get vocabularyNotes => '메모';

  @override
  String get vocabularyNotesPlaceholder => '메모 곧 제공 예정';

  @override
  String get vocabularyNoContextAvailable => '사용 가능한 문맥 없음';

  @override
  String get vocabularyAddSentence => '예문 추가(선택 사항)';

  @override
  String get vocabularySentenceAdded => '예문을 추가했습니다';

  @override
  String get vocabularyManualSource => '직접 추가';

  @override
  String get vocabularyDictionaryLoading => '사전에서 찾는 중…';

  @override
  String get vocabularyDictionaryNotAvailable => '이 단어의 뜻을 찾을 수 없습니다.';

  @override
  String get vocabularyOverdue => '기한 초과';

  @override
  String get vocabularyToday => '오늘';

  @override
  String get vocabularyTomorrow => '내일';

  @override
  String vocabularyInDays(int days) {
    return '$days일 후';
  }

  @override
  String get vocabularyKeyboardShortcuts =>
      '단축키: Space 뒤집기/돌아가기 · 1/2/3 평가 · ← 이전 · → 건너뛰기 · Esc 종료';

  @override
  String vocabularyContextsCount(int count) {
    return '문맥 $count개';
  }

  @override
  String vocabularyReviewsCount(int count) {
    return '복습 $count회';
  }

  @override
  String get vocabularyFlipHint => '탭하여 뒤집기';

  @override
  String get vocabularyPronounce => '발음 재생';

  @override
  String get vocabularyFlipHintShortcuts => 'Space 뒤집기 · 1 / 2 / 3 평가';

  @override
  String get vocabularyPlaySegment => '구간 재생';

  @override
  String get vocabularyOpenInPlayer => '플레이어에서 열기';

  @override
  String get vocabularyOpenInPlayerDescription =>
      '플레이어를 열면 이 복습 세션이 종료됩니다. 지금까지의 평가는 저장됩니다.';

  @override
  String get vocabularyShadowReading => '쉐도잉';

  @override
  String get vocabularyShadowReadingDescription =>
      '쉐도잉을 위해 플레이어로 이동할까요? 복습 세션이 종료됩니다. 지금까지의 평가는 저장됩니다.';

  @override
  String get vocabularyEchoReading => '에코 리딩';

  @override
  String get vocabularyPracticeDismiss => '연습 닫기';

  @override
  String get vocabularyPracticePause => '일시 정지';

  @override
  String get vocabularyStatsExpand => '상태별 내역 표시';

  @override
  String get vocabularyStatsCollapse => '상태별 내역 숨기기';

  @override
  String get vocabularyPreviousContext => '이전 문맥';

  @override
  String get vocabularyNextContext => '다음 문맥';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$total 중 $current';
  }

  @override
  String get vocabularyContextualTranslation => '문맥 번역';

  @override
  String get vocabularyFetchDictionary => '사전 조회';

  @override
  String get vocabularyFetchContextual => '문맥 번역';

  @override
  String get vocabularyFetching => '로딩 중…';

  @override
  String get vocabularyAiUnavailable => 'AI 조회를 사용하려면 로그인하세요';

  @override
  String get vocabularyAiFetchFailed => '불러올 수 없습니다. 온라인 상태일 때 다시 시도하세요.';

  @override
  String get vocabularyMediaUnavailable => '이 문맥에서는 미디어 작업을 사용할 수 없습니다';

  @override
  String get vocabularyMediaPlayFailed => '이 구간을 재생할 수 없습니다';

  @override
  String get vocabularyMediaOpenFailed => '이 미디어를 열 수 없습니다';

  @override
  String get vocabularyConfirmContinue => '계속';

  @override
  String get vocabularySourceLabel => '출처';

  @override
  String get vocabularyUnknownSource => '알 수 없는 출처';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '${start}s · ${duration}s';
  }

  @override
  String get vocabularyExportToAnki => 'Anki로 내보내기';

  @override
  String get vocabularyExportDialogTitle => 'Anki로 내보내기';

  @override
  String get vocabularyExport => '내보내기';

  @override
  String get vocabularyNoItemsToExport => '내보낼 항목 없음';

  @override
  String get vocabularyProRequired => 'Pro 필요';

  @override
  String get vocabularyProRequiredDescription =>
      'Anki 내보내기는 Enjoy Pro에서 사용할 수 있습니다. 업그레이드하여 단어장을 Anki CSV 카드로 내보내세요.';

  @override
  String get vocabularyUpgradeToPro => 'Pro로 업그레이드';

  @override
  String get vocabularyExportSuccess => '단어장을 내보냈습니다.';

  @override
  String get vocabularyExportError => '단어장을 내보낼 수 없습니다.';

  @override
  String get vocabularyExportCancelled => '내보내기가 취소되었습니다.';

  @override
  String get vocabularyExportSparseCacheHint =>
      '복습 중 사전과 문맥 번역이 저장되었으면 카드 뒷면이 더 풍부해집니다.';

  @override
  String get vocabularyExportProgress => '내보내는 중…';

  @override
  String get authRequiredCloudFeaturesTitle => '계정 필요';

  @override
  String get practicePosterShareTooltip => '연습 포스터 공유';

  @override
  String get practicePosterPreviewTitle => '내 연습 공유';

  @override
  String get practicePosterTagline => '쉐도잉';

  @override
  String get practicePosterStatTakes => '테이크';

  @override
  String get practicePosterStatSentences => '문장';

  @override
  String get practicePosterStatSpoken => '말한 내용';

  @override
  String get practicePosterQrHint =>
      'Enjoy Player를 다운로드하려면 스캔하세요\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => '포스터 공유';

  @override
  String get practicePosterShareLabel => '공유';

  @override
  String get practicePosterShareSuccess => '포스터가 공유되었습니다.';

  @override
  String get practicePosterSaveSuccess => '포스터가 저장되었습니다.';

  @override
  String get practicePosterExportError => '연습 포스터를 공유할 수 없습니다.';

  @override
  String get practicePosterLoadError => '이 비디오의 연습 데이터를 불러올 수 없습니다.';

  @override
  String get notFoundTitle => '페이지를 찾을 수 없습니다';

  @override
  String notFoundSubtitle(String uri) {
    return '$uri을(를) 찾을 수 없습니다.';
  }

  @override
  String get notFoundBackHome => '홈으로 돌아가기';

  @override
  String get recoveryTitle => '로컬 데이터 확인이 필요합니다';

  @override
  String get recoverySubtitle =>
      'Enjoy Player가 로컬 데이터베이스를 열 수 없습니다. 가장 흔한 원인은 부분 업데이트입니다. 데이터는 디스크에 남아 있습니다. 계속하기 전에 오류를 복사할 수 있습니다.';

  @override
  String get recoveryOpenLogs => '로그 폴더 열기';

  @override
  String get recoveryOpenLogsError => '로그 폴더를 열 수 없습니다.';

  @override
  String get recoveryCopyError => '오류 복사';

  @override
  String get recoveryCopiedToClipboard => '오류 상세를 클립보드에 복사했습니다.';

  @override
  String get recoveryResetLibrary => '로컬 라이브러리 초기화';

  @override
  String get recoveryResetLibrarySubtitle =>
      '로컬 데이터베이스를 지우고 새로 시작합니다. 클라우드 라이브러리에는 영향이 없습니다. 지우기 전에 현재 상태 백업이 애플리케이션 지원 디렉터리에 기록됩니다.';

  @override
  String get recoveryResetLibraryConfirmTitle => '로컬 라이브러리를 초기화할까요?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      '로컬 라이브러리, 녹음, 스크립트, 동기화 대기열이 영구적으로 삭제됩니다. 클라우드 라이브러리 (로그인한 경우) 는 보존됩니다. 먼저 백업이 애플리케이션 지원 디렉터리에 기록됩니다.';

  @override
  String get recoveryResetLibraryConfirmAction => '전부 초기화';

  @override
  String get recoveryResetLibraryBackupError =>
      '백업에 실패하여 로컬 데이터베이스를 지우지 않았습니다. 오류가 기록되었습니다.';

  @override
  String get recoveryResetLibrarySuccess =>
      '로컬 라이브러리가 초기화되었습니다. 데이터를 다시 불러오는 중…';

  @override
  String get recoveryResetLibraryError => '로컬 라이브러리를 초기화할 수 없습니다.';

  @override
  String get widgetErrorTitle => '문제가 발생했습니다';

  @override
  String get widgetErrorSubtitle =>
      '이 화면에서 예상치 못한 오류가 발생했습니다. 아래 상세를 복사하거나 다른 곳으로 이동해 보세요.';

  @override
  String get settingsSearchHint => '설정 검색';

  @override
  String get settingsSearchNoResultsTitle => '일치하는 설정 없음';

  @override
  String get settingsSearchNoResultsHint => '다른 단어를 사용하거나 검색을 지워 전체를 둘러보세요.';

  @override
  String get settingsSearchClear => '검색 지우기';

  @override
  String get settingsSectionExpandSemantics => '섹션 펼치기';

  @override
  String get settingsSectionCollapseSemantics => '섹션 접기';

  @override
  String get settingsSectionNeedsAttention => '주의 필요';

  @override
  String get transcriptBlurDisplayTitle => '스크립트 텍스트 숨기기';

  @override
  String get transcriptBlurToggleTooltip => '흐림 연습 (듣기에 집중)';

  @override
  String get transcriptBlurToggleOn => '듣기 집중 모드 켜짐';

  @override
  String get transcriptBlurToggleOff => '듣기 집중 모드 꺼짐';

  @override
  String get transcriptBlurEmptyTooltip => '연습할 스크립트 줄이 없습니다';

  @override
  String get transcriptBlurSemanticsOn => '흐림 연습이 켜졌습니다. 줄을 보려면 탭하거나 호버하세요.';

  @override
  String get transcriptBlurSemanticsOff => '흐림 연습이 꺼졌습니다.';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => 'Craft';

  @override
  String get craftTargetLanguageLabel => '학습 언어';

  @override
  String get craftPasteFromClipboard => '클립보드에서 붙여넣기';

  @override
  String get craftCraftingProgress => '오디오를 만드는 중…';

  @override
  String get craftSameLanguageHint => '이미 학습 언어로 보입니다.';

  @override
  String get craftOfflineBanner => '오프라인 상태입니다. Craft에는 인터넷 연결이 필요합니다.';

  @override
  String get craftSignInRequired => 'Craft를 사용하려면 로그인하세요';

  @override
  String get craftSignInCta => '로그인';

  @override
  String get craftFailureTts =>
      '텍스트를 오디오로 변환할 수 없습니다. TTS 제공자 설정을 확인하거나 다시 시도하세요.';

  @override
  String get craftFailureTranslate =>
      '텍스트를 번역할 수 없습니다. 다시 시도하거나 바로 말하기로 전환하세요.';

  @override
  String get craftFailureSave => '오디오가 생성되었지만 저장할 수 없습니다. 공간을 확보하고 다시 시도하세요.';

  @override
  String get craftOpenAiSettings => 'AI 설정 열기';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => 'Craft';

  @override
  String get craftStyleLiteral => '직역';

  @override
  String get craftStyleNatural => '자연스럽게';

  @override
  String get craftStyleCasual => '캐주얼';

  @override
  String get craftStyleFormal => '정중한';

  @override
  String get craftStyleSimplified => '간소화';

  @override
  String get craftStyleDetailed => '상세하게';

  @override
  String get craftStyleCustom => '사용자 지정';

  @override
  String get craftCopiedToClipboard => '클립보드에 복사했습니다';

  @override
  String get craftVoiceLabel => '목소리';

  @override
  String get craftCaptureStop => '중지';

  @override
  String get craftCaptureCancel => '취소';

  @override
  String get craftStyleAuto => '✨ 자동';

  @override
  String get craftFailureAsr => '목소리가 명확히 들리지 않았습니다. 다시 녹음해 보세요.';

  @override
  String get craftFailureEmptyTranscript => '너무 짧았습니다. 조금 더 길게 말해 보세요.';

  @override
  String get errorGenericLoadFailed => '문제가 발생했습니다. 다시 시도하세요.';

  @override
  String get subscriptionAutoRenewTitle => 'Pro 자동 갱신';

  @override
  String get subscriptionAutoRenewMonthly => '월간';

  @override
  String get subscriptionAutoRenewYearly => '연간';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '월 $amount';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '연 $amount';
  }

  @override
  String get subscriptionAutoRenewSubscribe => '자동 갱신으로 구독';

  @override
  String get subscriptionAutoRenewOn => '자동 갱신 켜짐';

  @override
  String get subscriptionAutoRenewOff => '자동 갱신 꺼짐';

  @override
  String get subscriptionAutoRenewIntervalMonth => '월간 요금제';

  @override
  String get subscriptionAutoRenewIntervalYear => '연간 요금제';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return '$provider을(를) 통해 청구됨';
  }

  @override
  String get subscriptionAutoRenewCancel => '자동 갱신 취소';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => '자동 갱신을 취소할까요?';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return '$date까지 Pro를 유지합니다. 이 구독은 다시 청구되지 않습니다.';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => '자동 갱신 취소';

  @override
  String get subscriptionAutoRenewCancelKeep => '자동 갱신 유지';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return '자동 갱신이 취소되었습니다. Pro는 $date까지 유지됩니다.';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      '자동 갱신을 취소할 수 없습니다. 다시 시도하세요.';

  @override
  String get subscriptionAutoRenewConflict => '이미 활성 자동 갱신 구독이 있습니다.';

  @override
  String get subscriptionAutoRenewPlansUnavailable =>
      '자동 갱신 요금제는 현재 사용할 수 없습니다.';

  @override
  String get subscriptionProMemberTitle => 'Pro 이용 중';

  @override
  String subscriptionRenewsOn(String date) {
    return '$date에 갱신됨';
  }

  @override
  String subscriptionAccessUntil(String date) {
    return '$date까지 이용 가능';
  }

  @override
  String get subscriptionAutoRenewEndingSoon =>
      '자동 갱신이 꺼져 있습니다. Pro는 위 날짜까지 계속됩니다';

  @override
  String get subscriptionIncludedWithPro => 'Pro에 포함됨';

  @override
  String get subscriptionPayOnceTitle => '개월 단위로 한 번 결제';

  @override
  String get subscriptionPayOnceSubtitle => '1회 선불 개월 (자동 갱신 없음)';

  @override
  String get creditsPackagesTitle => '크레딧 패키지';

  @override
  String get creditsPackagesSubtitle => '1회 영구 크레딧. 구독이 아닙니다';

  @override
  String creditsPackagePriceCredits(String price, String credits) {
    return '$price · 영구 크레딧 $credits개';
  }

  @override
  String get creditsPackageBuy => '크레딧 구매';

  @override
  String get creditsPackageConfirmTitle => '크레딧 패키지를 구매할까요?';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return '영구 크레딧 $credits개에 $price를 결제합니다. 구독은 변경되지 않습니다.';
  }

  @override
  String get creditsPackageConfirmAction => '결제로 이동';

  @override
  String get creditsPackageVerifying => '크레딧 구매 확인 중…';

  @override
  String get creditsPackageVerifyTimeout =>
      '아직 크레딧을 확인하지 못했습니다. 당겨서 새로고침하거나 잠시 후 다시 확인하세요.';

  @override
  String get creditsPackagePurchaseSuccess => '영구 크레딧이 업데이트되었습니다.';

  @override
  String get creditsPackagePurchaseFailed => '크레딧 패키지 구매 실패';

  @override
  String creditsPermanentAvailable(String count) {
    return '영구 크레딧 $count개 사용 가능';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI 크레딧 한도에 도달했습니다. 계속하려면 Pro로 업그레이드하거나 크레딧 패키지를 구매하세요.';

  @override
  String get subscriptionViewPlansAndPackages => '요금제와 패키지 보기';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return '이 작업에는 크레딧 $required개가 필요하지만 오늘 남은 크레딧은 $remaining개입니다.';
  }

  @override
  String creditsExhaustedResets(String time) {
    return '크레딧은 $time에 초기화됩니다.';
  }

  @override
  String get byokProviderBillingMessage =>
      'AI 제공자가 이 요청을 거부했습니다. 제공자의 청구나 요금제를 확인하세요.';

  @override
  String get pronouncePlay => '발음 재생';

  @override
  String get pronounceStop => '발음 중지';

  @override
  String get pronounceLoading => '발음 로딩 중…';

  @override
  String get pronounceUnavailableLanguage => '이 언어에서는 발음을 사용할 수 없습니다';

  @override
  String get pronounceTextTooLong => '텍스트가 너무 길어 발음을 재생할 수 없습니다';

  @override
  String get pronounceFailed => '발음을 재생할 수 없습니다';

  @override
  String get pronounceCreditsExhausted => '발음을 생성할 크레딧이 부족합니다';

  @override
  String get pronounceSignInRequired => '발음을 들으려면 로그인하세요';

  @override
  String get assessmentPlayMyRecording => '내 녹음 재생';

  @override
  String get assessmentStopMyRecording => '내 녹음 중지';

  @override
  String get assessmentRecordingUnavailable => '녹음 파일을 사용할 수 없습니다';

  @override
  String get assessmentPlayMyClip => '이 단어의 내 녹음 재생';

  @override
  String get assessmentStopMyClip => '이 단어의 내 녹음 중지';

  @override
  String get assessmentClipUnavailable => '이 단어의 녹음 클립이 없습니다';

  @override
  String get subscriptionTierCatalogTitle => '요금제 선택';

  @override
  String get subscriptionTierCatalogDescription =>
      '모든 등급에 같은 AI 기능이 포함됩니다. 크레딧 한도와 청구 주기를 선택한 뒤 결제 방식을 고르세요.';

  @override
  String get subscriptionTierCatalogRecommended => '추천';

  @override
  String get subscriptionTierCatalogChoosePro => 'Pro 선택';

  @override
  String get subscriptionTierCatalogExtendPro => 'Pro 연장';

  @override
  String get subscriptionTierCatalogChooseLite => 'Lite 선택';

  @override
  String get subscriptionTierCatalogExtendLite => 'Lite 연장';

  @override
  String get subscriptionTierCatalogNotSelected => '다운그레이드는 사용할 수 없습니다';

  @override
  String get subscriptionUpgradedToLite => '이제 Lite입니다. 즐기세요!';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$unit당 $amount — Stripe로 청구됨';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return '$percent% 절약';
  }

  @override
  String get subscriptionTierCatalogPerMonth => '개월';

  @override
  String get subscriptionTierCatalogPerYear => '년';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return '$tier · $interval 결제 방식 선택';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      '자동 갱신은 구독을 끊김 없이 유지하며 자동으로 갱신됩니다. 한 번 결제는 자동 갱신 없는 고정 선불 기간을 구매합니다.';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      '이미 활성 자동 갱신 구독이 있습니다. 결제 방식을 변경하려면 취소하세요.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => '자동 갱신';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      '추천 — 자동으로 갱신됩니다. 언제든지 취소할 수 있습니다.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote => 'Stripe로 청구됨';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => '한 번 결제';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      '자동 갱신 없음. 고정 기간을 선불로 결제합니다.';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => '1회 결제';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta => '자동 갱신으로 구독';

  @override
  String get subscriptionBalanceToCreditsTitle => '잔액을 영구 크레딧으로 전환';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return '기존 잔액 $usd를 크레딧 페이지에서 영구 크레딧 약 $credits개로 전환하세요.';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      '이전 충전 잔액이 있으면 여기서 영구 크레딧으로 전환할 수 있습니다.';

  @override
  String get subscriptionBalanceToCreditsCta => '크레딧으로 전환';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle => '잔액 이전 곧 제공 예정';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return '기존 잔액 $usd가 있습니다. 크레딧 전환 흐름은 이후 업데이트에서 데스크톱 앱에 롤아웃됩니다. 그때까지는 웹 앱에서 잔액을 관리하세요.';
  }

  @override
  String get onboardingTipSkip => '건너뛰기';

  @override
  String get onboardingTipHomeImportTitle => '미디어 가져오기';

  @override
  String get onboardingTipHomeImportBody => '연습할 로컬 파일이나 YouTube 비디오를 가져오세요.';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody => '아직 비디오가 없을 때 텍스트로 연습 오디오를 만드세요.';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => '스크립트 추가';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      '파일에서 자막을 추출하거나 자막 파일을 가져와 줄별로 연습하세요.';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => '스크립트 가져오기';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      '연습을 잠금 해제하려면 클라우드에서 이 YouTube 비디오 캡션을 가져오세요.';

  @override
  String get onboardingTipEchoTitle => '에코 모드';

  @override
  String get onboardingTipEchoBody => '에코를 켜서 각 줄을 쉐도잉하고 오디오에 맞춰 말하기 연습을 하세요.';

  @override
  String get onboardingTipRecordTitle => '내 목소리 녹음';

  @override
  String get onboardingTipRecordBody => '줄에 맞춰 목소리를 녹음한 뒤 원음과 비교하세요.';

  @override
  String get onboardingTipAssessTitle => '발음 평가';

  @override
  String get onboardingTipAssessBody => '녹음한 뒤 해당 테이크의 발음 피드백을 확인하세요.';

  @override
  String get settingsResetProductTipsTitle => '제품 팁 초기화';

  @override
  String get settingsResetProductTipsSubtitle =>
      '신규 사용자처럼 Home과 Player 팁을 다시 표시합니다.';

  @override
  String get settingsResetProductTipsConfirmTitle => '제품 팁을 초기화할까요?';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'Craft, 가져오기, 스크립트, 연습 팁이 다시 표시됩니다. 라이브러리와 계정은 변경되지 않습니다.';

  @override
  String get settingsResetProductTipsConfirmAction => '팁 초기화';

  @override
  String get settingsResetProductTipsDone => '제품 팁이 초기화되었습니다';

  @override
  String get settingsAnalyticsCaptureTitle => '사용 분석';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'Enjoy 개선에 도움이 되도록 익명 사용 데이터를 공유하세요. 미디어, 스크립트, 메모는 절대 포함되지 않습니다.';

  @override
  String get transcriptEmptyFetchYoutube => '스크립트 가져오기';

  @override
  String homeGoalOfMinutes(int minutes) {
    return '$minutes분 중';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal분 · $left분 남음';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal분';
  }

  @override
  String get homeContinueAction => '계속';

  @override
  String get homeOpenLibrary => '라이브러리 열기';

  @override
  String homeContinueLine(int line, int total) {
    return '$total줄 중 $line줄';
  }

  @override
  String get homeContinueEchoOn => '에코 켜짐';

  @override
  String get mediaRelativeToday => '오늘';

  @override
  String get mediaRelativeYesterday => '어제';

  @override
  String libraryTileAdded(String date) {
    return '$date에 추가됨';
  }

  @override
  String get vocabularyOverline => '내 단어장';

  @override
  String vocabularyReviewDueAction(int count) {
    return '복습 예정 $count개';
  }

  @override
  String get vocabularyDueToday => '오늘 복습 예정';

  @override
  String vocabularyDueEstimate(int minutes) {
    return '오늘 또는 이전에 예정된 단어 · 약 $minutes분';
  }

  @override
  String get vocabularyByStatus => '상태별';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개의 단어가 대기 중입니다',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      '오늘 또는 이전에 예정된 단어입니다. Space로 카드를 뒤집고 1, 2, 3으로 평가하세요.';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => '적게';

  @override
  String get vocabularyMore => '많이';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => '이 기기에서';

  @override
  String get libraryOverlineCloud => 'Enjoy 계정에 저장됨';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$query”에 대한 검색 결과 $count개',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => '계정에서 동기화됨';

  @override
  String get profileCreditsToday => '오늘 크레딧';

  @override
  String get profileCreditsUsageLink => '사용량';

  @override
  String get profileCreditsResetsDaily => '매일 초기화됨';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return '매일 초기화됨 · 영구 크레딧 $count개 추가';
  }

  @override
  String get profileCreditsRunningLow => '오늘 크레딧이 거의 소진되었습니다';

  @override
  String get profilePracticeEmptyHint => '첫 에코 세션을 시작하면 여기에 채워집니다';

  @override
  String get profileMinutesUnit => '분';

  @override
  String get profileSettingsHint => '모양, AI 제공자, 녹음, 단축키';

  @override
  String vocabularyReviewDueValue(int count) {
    return '복습 예정 $count개';
  }

  @override
  String get settingsSectionAccount => '계정';

  @override
  String get settingsSectionAccountHint => '내 Enjoy 신원과 로그아웃';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '오늘 $used / $limit';
  }

  @override
  String get discoverOverline => '팔로우하는 YouTube 채널';

  @override
  String get discoverRecentUploads => '최근 업로드';

  @override
  String discoverUpdatedAgo(String age) {
    return '$age에 업데이트됨';
  }

  @override
  String discoverHoursAgo(int count) {
    return '$count시간 전';
  }

  @override
  String discoverDaysAgo(int count) {
    return '$count일 전';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '$count분 전';
  }

  @override
  String get discoverJustNow => '방금 전';

  @override
  String get discoverAddToLibraryAction => '라이브러리에 추가';

  @override
  String get discoverStripSubscribe => '구독';

  @override
  String get subscriptionSummaryCurrentPlan => '현재 요금제';

  @override
  String get subscriptionSummaryStatus => '상태';

  @override
  String get subscriptionSummaryExpiration => '만료';

  @override
  String get subscriptionSummaryDailyCredits => '일일 크레딧 한도';

  @override
  String get subscriptionChoosePlan => '요금제 선택';

  @override
  String get creditsUsageUtcDates => 'UTC 날짜';

  @override
  String get subscriptionPackagesLink => '크레딧 패키지';

  @override
  String get playerEchoShort => '에코';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return '$total 중 $line줄';
  }

  @override
  String syncLastSyncToday(String time) {
    return '오늘, $time';
  }

  @override
  String get syncRowWaiting => '대기 중';

  @override
  String get syncRowFailed => '실패';

  @override
  String syncRowRetries(int count) {
    return '$count회 시도';
  }

  @override
  String get syncEntityRecording => '녹음';

  @override
  String get syncEntityVocabulary => '단어장 항목';

  @override
  String get assessmentWordsSection => '단어';

  @override
  String get assessmentMarginOverline => '발음';

  @override
  String get assessmentLevelExcellent => '매우 좋음';

  @override
  String get assessmentLevelGood => '좋음';

  @override
  String get assessmentLevelFair => '보통';

  @override
  String get assessmentLevelPoor => '개선 필요';

  @override
  String get playerMore => '많이';

  @override
  String get playerMoreTranscriptSection => '스크립트';

  @override
  String get playerMoreAddSubtitleFile => '자막 파일 추가…';

  @override
  String get playerMoreUseEmbeddedSubtitles => '내장 자막 사용…';

  @override
  String get playerMoreCreateAiTranscript => 'AI 스크립트 만들기…';

  @override
  String get playerMoreTranscribeAgain => '다시 전사…';

  @override
  String get playerMoreAddWordTimings => '단어 타이밍 및 IPA 추가';

  @override
  String get playerMoreAddIpa => '발음 (IPA) 추가';

  @override
  String get playerMoreRefreshFromCloud => '클라우드에서 새로고침';

  @override
  String get playerMoreEditTranscript => '스크립트 편집';

  @override
  String get transcriptEditorTitle => '스크립트 편집';

  @override
  String get transcriptEditorSave => '저장';

  @override
  String get transcriptEditorSaved => '스크립트가 업데이트되었습니다';

  @override
  String get transcriptEditorSaveFailed => '스크립트를 저장할 수 없습니다. 다시 시도하세요.';

  @override
  String get transcriptEditorInvalidTiming => '시작과 길이는 1.25처럼 초 단위 시간이어야 합니다.';

  @override
  String get transcriptEditorEmpty => '이 미디어에는 편집할 스크립트가 없습니다.';

  @override
  String get transcriptEditorNoCues => '이 스크립트에는 편집할 줄이 없습니다.';

  @override
  String get transcriptEditorDiscardTitle => '저장되지 않은 편집을 버릴까요?';

  @override
  String get transcriptEditorDiscardMessage => '이 스크립트에 대한 편집이 저장되지 않았습니다.';

  @override
  String get transcriptEditorDiscardConfirm => '버리기';

  @override
  String transcriptEditorLineLabel(int index) {
    return '$index줄';
  }

  @override
  String get transcriptEditorFieldStart => '시작 (초)';

  @override
  String get transcriptEditorFieldDuration => '길이 (초)';

  @override
  String get playerMoreDownloadTranscript => '스크립트 다운로드…';

  @override
  String get playerMoreMediaSection => '미디어';

  @override
  String get playerMoreEditDetails => '상세 정보 편집';

  @override
  String get playerMoreExportLoopClip => '루프를 클립으로 내보내기…';

  @override
  String get playerMoreExportLoopClipSuccess => '루프 클립이 내보내졌습니다';

  @override
  String get playerMoreExportLoopClipFailed => '루프 클립을 내보낼 수 없습니다';

  @override
  String get playerMoreExportLoopClipFfmpegMissing =>
      '이 기기에서 FFmpeg를 사용할 수 없습니다';

  @override
  String get playerMoreKeyboardShortcuts => '키보드 단축키';

  @override
  String get subtitlesPanelTitle => '자막 및 표시';

  @override
  String get subtitlesSectionSubtitles => '자막';

  @override
  String get subtitlesSectionDisplay => '표시';

  @override
  String get transcriptTypefaceLabel => '스크립트 종류';

  @override
  String get transcriptTypefaceBook => '책';

  @override
  String get transcriptTypefaceClean => '깨끗하게';

  @override
  String get subtitlesHighlightSpokenWord => '말하는 단어 강조';

  @override
  String get subtitlesHighlightSpokenWordHint => '말하는 대로 단어를 밑줄 칩니다.';

  @override
  String get subtitlesIpaUnderWords => '단어 아래 IPA';

  @override
  String get subtitlesIpaUnderWordsHint => '단어를 탭하면 소리를 들을 수 있습니다.';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      '먼저 단어 타이밍과 IPA를 추가하세요 (··· 더보기).';

  @override
  String get subtitlesNeedsWordTimingsBelow => '먼저 단어 타이밍과 IPA를 추가하세요 (아래).';

  @override
  String get subtitlesManageFromMore => '··· 더보기에서 스크립트를 추가하거나 교체하세요.';

  @override
  String get transcriptEnrichRunningOwned => '단어 타이밍과 발음 생성 중';

  @override
  String get transcriptEnrichRunningYoutube => '발음 생성 중';

  @override
  String get playerDictateShort => '받아쓰기';

  @override
  String get playerDictateHintHover => '받아쓰기 · 듣고 줄을 호버하면 살짝 보입니다';

  @override
  String get playerDictateHintHold => '길게 눌러 표시';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count줄을 연습했습니다',
      zero: '아직 연습한 줄이 없습니다',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return '$line줄 루핑 중';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return '$start–$end줄 루핑 중';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '${seconds}s · + 줄 추가, − 줄 제거';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return '녹음 중 · ${total}s 중 ${elapsed}s';
  }

  @override
  String playerDockDictatingLine(int line) {
    return '$line줄 받아쓰기 중';
  }

  @override
  String get playerDockDictateHover => '줄을 호버하면 살짝 보입니다';

  @override
  String get playerDockDictateHold => '길게 눌러 표시';

  @override
  String get playerRepeatOff => '반복: 꺼짐';

  @override
  String get playerRepeatItem => '이 항목 반복';

  @override
  String get playerRepeatLoop => '에코 루프 반복';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return '테이크 $number';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 테이크',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => '아직 채점 안 됨 · 클릭하여 채점';

  @override
  String get takeNotScoredTap => '아직 채점 안 됨 · 탭하여 채점';

  @override
  String get takesMarginTitleClick => '내 테이크 · 클릭하여 재생';

  @override
  String get takesMarginTitleTap => '내 테이크 · 탭하여 재생';

  @override
  String get takesPitchOnLoop => '루프 위 피치 곡선';

  @override
  String lookupInThisAudio(String time) {
    return '이 오디오에서 · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return '이 비디오에서 · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return '테이크 $number · 평가';
  }

  @override
  String get settingsSectionNetwork => '네트워크';

  @override
  String get settingsSectionNetworkHint => '프록시와 VPN 라우팅';

  @override
  String get settingsNetworkProxyModeTitle => '프록시 모드';

  @override
  String get settingsNetworkProxyModeSystem => '시스템';

  @override
  String get settingsNetworkProxyModeManual => '수동';

  @override
  String get settingsNetworkProxyModeDirect => '직접 연결';

  @override
  String get settingsNetworkProxyModeHint =>
      '시스템은 OS 프록시(Clash, sing-box 등)를 따릅니다. 수동은 아래 주소를 사용합니다. 직접 연결은 모든 프록시를 우회합니다.';

  @override
  String get settingsNetworkProxyUrlLabel => '프록시 주소';

  @override
  String get settingsNetworkProxyUrlHint =>
      '127.0.0.1:7890 또는 http://host:port';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'HTTP 프록시를 host:port로 입력하세요. SOCKS 프록시는 지원되지 않습니다.';

  @override
  String get settingsNetworkProxySave => '프록시 저장';

  @override
  String get settingsNetworkProxySaved => '프록시 설정이 저장되었습니다.';

  @override
  String get settingsNetworkEffectiveTitle => '현재 적용 중인 프록시';

  @override
  String get settingsNetworkEffectiveDirect => '직접 연결 (프록시 없음)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => '연결 테스트';

  @override
  String get settingsNetworkTestRunning => '테스트 중...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: $route 경유 $ms ms에 연결됨';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: $route 경유 실패 ($error)';
  }

  @override
  String get playerDictationVoiceMode => '목소리';

  @override
  String get playerDictationTextMode => '텍스트';

  @override
  String get playerDictationVoiceHint => '듣고 목소리로 다시 말하세요. 준비되면 녹음을 탭하세요.';

  @override
  String get playerDictationVoiceHintHotkey =>
      '듣고 목소리로 다시 말하세요. 준비되면 녹음을 탭하거나 R을 누르세요.';

  @override
  String get playerDictationTextPlaceholder => '들은 것을 입력하세요...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '약 $total단어 중 $typed단어';
  }

  @override
  String get playerDictationCheckAnswer => '답 확인';

  @override
  String get playerDictationCheckingVoice => '음성 전사 중...';

  @override
  String get playerDictationTryAgain => '다시 시도';

  @override
  String get playerDictationNextLine => '다음 줄';

  @override
  String get playerDictationRetryTranscription => '전사 다시 시도';

  @override
  String get playerDictationLegendCorrect => '정답';

  @override
  String get playerDictationLegendMissed => '누락';

  @override
  String get playerDictationLegendExtra => '추가';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count개 정답';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count개 누락';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count개 추가';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return '이전 받아쓰기 ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '정확도 $accuracy%';
  }

  @override
  String get playerDictationRecordAgain => '다시 녹음';

  @override
  String get playerDictationRecordRetelling => '다시 말하기 녹음';

  @override
  String get playerDictationRecordRetellingHotkey => '다시 말하기 녹음 (R)';

  @override
  String get playerDictationHeaderListen => '받아쓰기 — 듣고 다시 말하기';

  @override
  String get playerDictationHeaderChecked => '받아쓰기 — 확인 완료';

  @override
  String get playerDictationNoSpeechDetected => '음성이 감지되지 않았습니다';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft는 Enjoy Cloud에서 네이티브로 실행됩니다 (사용자 지정 API 키 불필요).';

  @override
  String craftEchoToday(int count) {
    return '오늘 에코 ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return '일일 에코 $current / $total';
  }

  @override
  String get craftDailyEchoNext => '다음';

  @override
  String get craftVariantNatural => '자연스럽게';

  @override
  String get craftVariantConcise => '간결하게';

  @override
  String get craftVariantFormal => '정중한';

  @override
  String get craftUpgradeDiffLabel => '내 표현에서 업그레이드됨';

  @override
  String craftChunkSaved(String phrase) {
    return '\"$phrase\"을(를) 단어장에 저장했습니다';
  }

  @override
  String get craftChunkSaveHint => '탭하여 단어장에 저장';

  @override
  String get craftInputPlaceholder => '입력하거나 마이크를 길게 눌러 말하세요...';

  @override
  String get craftLongTextHint => '긴 텍스트는 Echo Player에서 바로 열립니다';

  @override
  String get craftEmptyTitle => '일상 생각을 원어민 표현으로 바꾸세요';

  @override
  String get craftEmptyChip1 => '이 일정은 너무 빠듯하니 이틀 미루자.';

  @override
  String get craftEmptyChip2 => '이렇게 빨리 확인해 주셔서 감사합니다. 정말 감사해요.';

  @override
  String get craftEmptyChip3 => '커피 한 잔 하며 5분만 맞춰 볼까요?';

  @override
  String get craftStreamingTranscribing => '음성 전사 중...';

  @override
  String get craftStreamingRewriting => '원어민 표현을 만드는 중...';

  @override
  String get craftStreamingSynthesizing => '오디오 합성 중...';

  @override
  String get craftEntryDeletedUndo => '항목이 삭제되었습니다';

  @override
  String get craftUndoAction => '실행 취소';

  @override
  String get craftEditSourceTitle => '편집하고 다시 만들기';

  @override
  String get craftVoicePickerTitle => '목소리 선택';

  @override
  String get craftVoiceProLocked => 'Enjoy Pro에서 사용 가능';

  @override
  String get craftMiniEchoTooltip => '미니 에코 연습';

  @override
  String get craftTodayLabel => '오늘';

  @override
  String get craftYesterdayLabel => '어제';

  @override
  String get craftSendAction => '보내기';

  @override
  String get craftDeleteAction => '삭제';

  @override
  String get craftIpaToggleTooltip => '발음 기호 표시';

  @override
  String get craftLanguageAndVoiceTitle => '학습 언어 및 음성';

  @override
  String get craftHoldToTalk => '누르고 말하기';

  @override
  String get craftReleaseToSend => '놓아서 전송';

  @override
  String get craftSlideUpToCancel => '위로 밀어서 취소';

  @override
  String get craftReleaseToCancel => '손을 놓으면 취소됩니다';

  @override
  String get craftVoiceHoldHint => '누르고 말한 뒤 놓아서 전송하세요';

  @override
  String get craftClickToSpeak => '말하기';

  @override
  String get craftOpenTextComposer => '입력 또는 붙여넣기';

  @override
  String get craftComposerTitle => '생각 적기';

  @override
  String get craftComposerShortHint =>
      '단문 모드 · Craft에 저장(자연/간결/정중). 긴 텍스트는 라이브러리로 이동';

  @override
  String get craftComposerExpand => '펼치기';

  @override
  String craftNotesToggleLabel(int count) {
    return '표현 포인트 · $count';
  }

  @override
  String get craftSaveChunkAction => '저장';

  @override
  String get craftChunkSavedAction => '저장됨';

  @override
  String get craftSaveAllChunksAction => '모든 표현 단어장에 저장';

  @override
  String get craftCopyExpressionAction => '표현 복사';

  @override
  String get craftMoreActionsTooltip => '더 보기';

  @override
  String get craftFullReportAction => '전체 리포트';

  @override
  String get craftTapRecordHint => '눌러서 따라 말하기';

  @override
  String get craftRecordingLabel => '녹음 중…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => '정확';

  @override
  String get craftShortCompleteness => '완전';

  @override
  String get craftShortFluency => '유창';

  @override
  String get craftShortProsody => '운율';

  @override
  String get craftSaveToLibraryAction => '라이브러리에 저장';

  @override
  String get craftSaveToLibrarySuccess => '라이브러리에 저장했습니다.';

  @override
  String get craftSaveToLibraryFailed => '오디오를 라이브러리에 저장할 수 없습니다.';

  @override
  String get craftDownloadAudioAction => '오디오 다운로드';

  @override
  String get craftDownloadAudioSuccess => '오디오를 다운로드했습니다.';

  @override
  String get craftDownloadAudioFailed => '오디오를 다운로드할 수 없습니다.';

  @override
  String get settingsLanguageSyncDialogTitle => '관련 언어 설정도 함께 변경할까요?';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return '표시 언어는 모국어 또는 학습 언어 중 하나와 일치해야 합니다. 표시 언어를 $displayLanguage(으)로 변경하면 모국어도 $nativeLanguage(으)로 함께 변경됩니다.';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return '표시 언어는 모국어 또는 학습 언어 중 하나와 일치해야 합니다. 모국어를 $nativeLanguage(으)로 변경하면 표시 언어도 $displayLanguage(으)로 함께 변경됩니다.';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return '표시 언어는 모국어 또는 학습 언어 중 하나와 일치해야 합니다. 학습 언어를 $learningLanguage(으)로 변경하면 표시 언어도 $displayLanguage(으)로 함께 변경됩니다.';
  }

  @override
  String get settingsLanguageSyncConfirmAction => '변경하기';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count 크레딧/일';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count 크레딧/일 (무료의 $multiplier배)';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => '결제 관리';

  @override
  String subscriptionManageInStore(String store) {
    return '$store에서 관리';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return '$store을(를) 통해 청구됩니다. $store에서 구독을 관리, 변경 또는 취소하세요.';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return '$min~$max개월 사이로 입력하세요';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% 보너스';
  }

  @override
  String get subscriptionRestorePurchases => '구매 복원';

  @override
  String get subscriptionRestorePurchasesSuccess => '구매 내역이 복원되었습니다.';

  @override
  String get subscriptionRestorePurchasesEmpty => '복원할 이전 구매 내역이 없습니다.';

  @override
  String get subscriptionManageSubscription => '구독 관리';

  @override
  String get subscriptionPrivacyPolicy => '개인정보 처리방침';

  @override
  String get subscriptionTermsOfUse => '이용약관';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      '현재 구독 기간이 끝나기 최소 24시간 전에 취소하지 않으면 자동으로 갱신됩니다. 스토어 계정 설정에서 언제든지 관리하거나 취소할 수 있습니다.';

  @override
  String get subscriptionStoreConflictStripeActive =>
      '외부 결제로 활성화된 구독이 있습니다. 스토어에서 구독하기 전에 먼저 관리하거나 취소해 주세요.';

  @override
  String get subscriptionStorePurchaseSuccess => '구독이 업데이트되었습니다.';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '영구 크레딧 $credits개가 추가되었습니다.';
  }

  @override
  String get creditsPackageTierStarter => '스타터';

  @override
  String get creditsPackageTierStandard => '스탠다드';

  @override
  String get creditsPackageTierPro => '프로 팩';

  @override
  String get authDeleteAccount => '계정 삭제';

  @override
  String get authDeleteAccountHint => '계정과 클라우드 데이터를 영구적으로 삭제합니다';

  @override
  String get authDeleteAccountConfirmTitle => '계정을 삭제할까요?';

  @override
  String get authDeleteAccountConfirmMessage =>
      '계정과 클라우드 데이터가 영구적으로 삭제되며 되돌릴 수 없습니다.';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      '계정을 삭제해도 App Store 구독이 자동으로 해지되지 않습니다. 추가 요금을 방지하려면 Apple 계정 설정에서 직접 구독을 해지하세요.';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      '계정을 삭제해도 Google Play 구독이 자동으로 해지되지 않습니다. 추가 요금을 방지하려면 Google Play 구독 설정에서 직접 구독을 해지하세요.';

  @override
  String get authDeleteAccountManageAppleSubscription => 'App Store 구독 관리';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'Google Play 구독 관리';

  @override
  String get authDeleteAccountConfirmAction => '영구 삭제';

  @override
  String get authDeleteAccountSuccess => '계정이 삭제되었습니다';

  @override
  String get authDeleteAccountFailed => '계정을 삭제할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get authDeleteAccountRateLimited => '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get authDeleteAccountSessionExpired => '세션이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String get authDeleteAccountSubscriptionLinkFailed => '구독 설정을 열 수 없습니다.';

  @override
  String get subtitlesImportPreviewTitle => '이중 자막 미리보기';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 구간',
      one: '1개 구간',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => '학습 + 번역 트랙으로 분리';

  @override
  String get subtitlesImportSplitModeSingle => '단일 트랙으로 유지';

  @override
  String get subtitlesImportPrimaryLanguageLabel => '학습 트랙 언어';

  @override
  String get subtitlesImportSecondaryLanguageLabel => '번역 트랙 언어';

  @override
  String get subtitlesImportSwapTracks => '트랙 바꾸기';

  @override
  String get subtitlesImportPreviewPrimaryLabel => '학습';

  @override
  String get subtitlesImportPreviewTranslationLabel => '번역';

  @override
  String get subtitlesImportSameLanguageError =>
      '학습 트랙과 번역 트랙에 서로 다른 언어를 선택해 주세요.';

  @override
  String get subtitlesImportPreviewHint =>
      '번역 행은 별도 오버레이 트랙으로 분리되어 섀도잉과 받아쓰기는 학습 트랙만 비교합니다.';

  @override
  String get asrPreflightTitle => 'AI 자막을 생성할까요?';

  @override
  String asrPreflightBody(String eta, int credits) {
    return '예상 시간: $eta · 예상 크레딧: $credits. 클라우드 전사 크레딧을 사용합니다.';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return '$minutes분 오디오의 자막 생성에는 몇 분(예상 $eta)이 걸리며 약 $credits 크레딧을 사용할 수 있습니다. 계속할까요?';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '로컬 자막 트랙 $count개를 찾아 AI 전사 대신 가져왔습니다.',
      one: '로컬 자막 트랙 1개를 찾아 AI 전사 대신 가져왔습니다.',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '약 $seconds초';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '약 $minutes분';
  }

  @override
  String get importFailureTitle => '가져오기를 완료하지 못했습니다';

  @override
  String get importFailureChooseSubtitle => '자막 파일 선택';

  @override
  String get importFailureTrySample => '샘플 클립 체험';

  @override
  String importBatchProgress(int current, int total) {
    return '$total개 중 $current번째 가져오는 중…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 항목 가져옴',
      one: '1개 항목 가져옴',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return '$total개 중 $succeeded개 가져옴, $failed개 실패.';
  }

  @override
  String get homeSampleLaunchFailed => '스타터 샘플을 열 수 없습니다.';

  @override
  String get homeEntrySampleTitle => '스타터 샘플로 한 문장 따라 말하기';

  @override
  String get homeEntrySampleHint => '엄선된 일상 표현 3문장으로 60초 안에 첫 발화를 시작해 보세요.';

  @override
  String get homeEntryCraftTitle => 'Craft에서 바로 말해 보기';

  @override
  String get homeEntryCraftHint =>
      '미디어 파일 없이도 하고 싶은 말을 자연스러운 영어로 바꿔 바로 연습할 수 있습니다.';

  @override
  String get homeEntryOwnMediaTitle => '내 동영상 또는 오디오 가져오기';

  @override
  String get homeEntryOwnMediaHint => '로컬 파일이나 YouTube 링크를 선택해 자막과 함께 섀도잉하세요.';

  @override
  String get craftFromPlayerLabel => '플레이어에서 열림';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return '플레이어에서 열림 · $lineNumber번째 줄';
  }

  @override
  String get craftBackToPlayer => '플레이어로 돌아가기';

  @override
  String get craftUseBorrowedLine => '이 문장 사용하기';

  @override
  String get playerMoreCraftCurrentLine => 'Craft에서 이 문장 연습하기';

  @override
  String get todayFiveOverline => '오늘의 5분';

  @override
  String get todayFiveTitle => '가벼운 일일 말하기 세트';

  @override
  String get todayFiveStartAction => '오늘의 5분 시작하기';

  @override
  String todayFiveLineCount(int count) {
    return '$count문장';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '어제 $count';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '복습 $count';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '새 표현 $count';
  }

  @override
  String todayFiveMixSample(int count) {
    return '샘플 $count';
  }

  @override
  String get todayFiveSampleFallbackHint =>
      '기록이 쌓이기 전까지 엄선된 일상 표현 3문장으로 시작해 보세요.';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => '어제';

  @override
  String get todayFiveSlotStruggle => '다시 연습';

  @override
  String get todayFiveSlotFresh => '새 표현';

  @override
  String get todayFiveSlotSample => '스타터 샘플';

  @override
  String get todayFiveListenOnlyToggle => '듣기 전용 모드';

  @override
  String get todayFiveListenOnlyHint => '말하기 어려운 상황이라면 먼저 듣고 완료로 표시하세요.';

  @override
  String get todayFiveSpeakingHint => '한두 번 소리 내어 말한 뒤 다음 문장으로 넘어가세요.';

  @override
  String todayFivePreviousScore(int score) {
    return '이전 점수: $score';
  }

  @override
  String get todayFiveOpenSample => '샘플 열기';

  @override
  String get todayFiveOpenInCraft => 'Craft에서 열기';

  @override
  String get todayFiveOpenInPlayer => '플레이어에서 열기';

  @override
  String get todayFiveSkipAction => '건너뛰기';

  @override
  String get todayFiveMarkDoneAction => '완료 · 다음';

  @override
  String get todayFiveMarkListenedAction => '들음 · 다음';

  @override
  String get todayFiveSummaryTitle => '오늘의 5분 완료';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return '$elapsed 만에 마쳤습니다. 내일도 이어가 보세요.';
  }

  @override
  String get todayFiveSummaryPracticed => '말함';

  @override
  String get todayFiveSummaryListened => '들음';

  @override
  String get todayFiveSummarySkipped => '건너뜀';

  @override
  String get todayFiveSummaryDoneAction => '홈으로 돌아가기';
}
