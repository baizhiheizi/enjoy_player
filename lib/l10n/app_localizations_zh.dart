// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Enjoy 播放器';

  @override
  String get libraryTitle => '资料库';

  @override
  String get librarySourceLocal => '本地';

  @override
  String get librarySourceCloud => '云端';

  @override
  String get homeTitle => '首页';

  @override
  String get homeRecentMedia => '最近媒体';

  @override
  String get homeGreetingMorning => '早上好';

  @override
  String get homeGreetingAfternoon => '下午好';

  @override
  String get homeGreetingEvening => '晚上好';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting，$name';
  }

  @override
  String get homeEmptyTitle => '暂无最近媒体';

  @override
  String get homeContinuePracticing => '继续练习';

  @override
  String homeContinueOpenSemantics(String title) {
    return '继续练习，$title';
  }

  @override
  String get homeEmptyHint => '导入媒体或将文件拖放到此处开始。';

  @override
  String get libraryTabAudio => '音频';

  @override
  String get libraryTabVideo => '视频';

  @override
  String get libraryEmptyAudioTitle => '未找到任何音频';

  @override
  String get libraryEmptyAudioHint => '资料库中暂无音频。';

  @override
  String get libraryEmptyVideoTitle => '未找到任何视频';

  @override
  String get libraryEmptyVideoHint => '资料库中暂无视频。';

  @override
  String get librarySearchNoMatchesTitle => '没有匹配结果';

  @override
  String get librarySearchNoMatchesHint => '没有符合条件的内容。';

  @override
  String get librarySearchHint => '搜索媒体库';

  @override
  String get librarySearchClear => '清除搜索';

  @override
  String get libraryDeleteFailed => '无法删除该项目，请重试。';

  @override
  String get transcriptAccessibilityTranscriptList => '字幕';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time。$snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => '当前播放行。';

  @override
  String get transcriptAccessibilityEchoRegion => '跟读练习区域。';

  @override
  String get transcriptAccessibilityEchoCurrentLine => '当前跟读行。';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条录音',
      one: '1 条录音',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => '字幕暂不可用';

  @override
  String get transcriptErrorFriendlyHint => '请选择其他字幕轨道或导入字幕文件。';

  @override
  String get transcriptErrorYoutubeHint =>
      '暂时无法加载该视频的字幕，请检查网络连接后重试（部分视频可能未提供字幕）。';

  @override
  String get transcriptFetchingSubtitles => '正在获取字幕…';

  @override
  String get asrStatusExtracting => '正在提取音频…';

  @override
  String get asrStatusUploading => '正在上传音频…';

  @override
  String get asrLanguageTitle => '语音语言';

  @override
  String get asrLanguageAutoDetect => '自动检测语言';

  @override
  String get asrStatusRecognizing => '正在识别…';

  @override
  String get asrStatusPolling => '正在转写…';

  @override
  String get asrStatusSaving => '正在保存…';

  @override
  String get asrStatusSuccess => '字幕已就绪';

  @override
  String get asrStatusCancelled => '已取消';

  @override
  String get asrErrorGeneric => '生成字幕失败';

  @override
  String get asrErrorFfmpegUnavailable => '当前设备无法提取音频';

  @override
  String get asrErrorNoAudioTrack => '此文件没有可识别的音频';

  @override
  String get asrErrorExtractionFailed => '音频提取失败，请重试。';

  @override
  String get asrErrorFileTooLarge => '文件过大，无法生成字幕';

  @override
  String get asrErrorUnsupportedSource => '不支持此类来源';

  @override
  String get asrErrorUnsupportedMedia => '此音频格式不支持长音频转写';

  @override
  String get asrErrorProviderTimeout => '转写超时，请重试。';

  @override
  String get asrErrorProviderRetryable => '转写失败，请重试。';

  @override
  String get asrErrorByokMissing => '请先配置 AI 服务以生成字幕';

  @override
  String get asrErrorCreditsExhausted => 'Enjoy 积分已用完';

  @override
  String get asrErrorProviderAuth => '你的 AI 服务商拒绝了本次凭据。请前往 设置 → AI 服务 检查密钥。';

  @override
  String get asrErrorSessionExpired => '登录已过期，请重新登录。';

  @override
  String get asrErrorRateLimited => '请求过于频繁，请稍后再试。';

  @override
  String get asrErrorServiceUnavailable => '转写服务暂时不可用，请稍后再试。';

  @override
  String get asrErrorNetwork => '网络错误，请检查连接后重试。';

  @override
  String get asrErrorNoSpeech => '未检测到语音';

  @override
  String get asrLongMediaConfirmTitle => '这可能需要一些时间';

  @override
  String get asrLongMediaConfirmContinue => '继续';

  @override
  String get asrLongMediaConfirmCancel => '取消';

  @override
  String get actionImport => '导入';

  @override
  String get importFromFile => '从文件…';

  @override
  String get importFromYoutube => '从 YouTube 链接…';

  @override
  String get discoverTitle => '发现';

  @override
  String get discoverRecommendedHeading => '推荐频道';

  @override
  String get discoverSubscribeTitle => '订阅频道';

  @override
  String get discoverSubscribeHint => '粘贴 YouTube 频道链接或 @用户名';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => '订阅';

  @override
  String get discoverSubscribed => '已订阅频道';

  @override
  String get discoverSubscribeFailed => '无法订阅该频道。';

  @override
  String get discoverUnsubscribeAction => '取消订阅';

  @override
  String get discoverUnsubscribed => '已取消订阅';

  @override
  String get discoverAddedToLibrary => '已加入你的库';

  @override
  String get discoverAddFailed => '无法添加此视频。';

  @override
  String get discoverInLibrary => '已在库中';

  @override
  String get discoverFeedEmptyTitle => '暂无视频';

  @override
  String get discoverFeedEmptyHint => '订阅频道并刷新以加载最新上传。';

  @override
  String get discoverFeedErrorTitle => '无法加载动态';

  @override
  String get discoverFeedErrorHint => '请检查网络连接后重试。';

  @override
  String get discoverRetry => '重试';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    return '无法刷新 $count 个频道：$names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return '无法刷新 $name。';
  }

  @override
  String get discoverRecommendedLoadFailed => '无法加载推荐频道。';

  @override
  String get discoverSubscriptionsLoadFailed => '无法加载订阅。';

  @override
  String get discoverNoSubscriptionsHint => '订阅推荐频道，或粘贴频道链接。';

  @override
  String get discoverManageChannels => '管理频道';

  @override
  String get discoverFilterAll => '全部';

  @override
  String get discoverYourChannelsHeading => '你的频道';

  @override
  String get discoverRecommendedAllSubscribed => '你已订阅全部推荐频道。';

  @override
  String get youtubeImportTitle => '导入 YouTube 视频';

  @override
  String get youtubeImportHint => '粘贴 YouTube 链接或视频 ID';

  @override
  String get youtubeImportInvalid => '无法识别有效的 YouTube 视频 ID。';

  @override
  String get youtubeImporting => '正在添加视频…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTube 账号';

  @override
  String get youtubeOpenInBrowser => '在浏览器中打开';

  @override
  String get youtubeLoginClose => '关闭';

  @override
  String get youtubeLoginScreenTitle => 'YouTube 登录';

  @override
  String get youtubeLogout => '退出登录（清除 Cookie）';

  @override
  String get youtubeUnavailableOnDevice => '此设备无法播放 YouTube 视频。';

  @override
  String get youtubeUnavailableRuntimeMissing => '此设备缺少 YouTube 播放运行时。';

  @override
  String get youtubeUnavailableRuntimeInitFailed => 'YouTube 播放环境启动失败。';

  @override
  String get youtubeUnavailableCodecsMissing =>
      '此设备缺少 YouTube 视频解码器。请安装 GStreamer 插件（gst-plugins-good、gst-plugins-bad、gst-libav）后重启应用。';

  @override
  String get youtubeUnavailableDisabledByBuild => '此构建已停用 YouTube 播放。';

  @override
  String get youtubeTapToPlayHint => '点一下视频即可播放';

  @override
  String get youtubeVideoStallRelaunch =>
      '此 GPU 无法渲染 YouTube 视频。重启应用即可使用软件渲染恢复画面。';

  @override
  String get transportFullscreen => '全屏';

  @override
  String get transportExitFullscreen => '退出全屏';

  @override
  String get settingsTitle => '设置';

  @override
  String get importingMedia => '正在导入媒体…';

  @override
  String get importMediaFailed => '无法导入此文件。';

  @override
  String get importUnsupportedFileType => '不支持的文件类型，请选择音频或视频文件。';

  @override
  String get navMainLabel => '主导航';

  @override
  String get miniPlayerMediaVideo => '视频';

  @override
  String get miniPlayerMediaAudio => '音频';

  @override
  String get retry => '重试';

  @override
  String get settingsSectionAbout => '关于';

  @override
  String get settingsAboutSubtitle => 'Enjoy 播放器 — 本地字幕与跟读练习';

  @override
  String get settingsThemeDarkLocked => '跟随系统外观';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get previousLine => '上一句';

  @override
  String get nextLine => '下一句';

  @override
  String get replayLine => '重播本句';

  @override
  String get playerListenModeTitle => '聆听';

  @override
  String playerDockLinePosition(int line, int total) {
    return '第 $line / $total 句';
  }

  @override
  String get playerDockLooping => '· 循环中';

  @override
  String get playerTranscriptResizeHint => '拖动以调整字幕稿面板大小';

  @override
  String get noTranscript => '暂无字幕稿';

  @override
  String get transcriptEmptyOverline => '字幕';

  @override
  String get loading => '加载中…';

  @override
  String get error => '错误';

  @override
  String get playerOpenGenericError => '无法打开此项目。';

  @override
  String playbackRateTimes(String rate) {
    return '$rate 倍';
  }

  @override
  String get speed => '速度';

  @override
  String get volume => '音量';

  @override
  String get subtitles => '字幕';

  @override
  String get subtitlesPrimary => '主字幕';

  @override
  String get subtitlesTranslation => '翻译（可选）';

  @override
  String get subtitlesNone => '无';

  @override
  String get subtitlesNotSelected => '未选择';

  @override
  String get subtitlesDeleteTrack => '删除轨道';

  @override
  String get importSubtitleSuccess => '字幕已导入';

  @override
  String get noTranscriptHint => '可添加字幕文件、提取内嵌字幕，或用 AI 生成。';

  @override
  String get noTranscriptHintRemote => '云端字幕可用时会自动加载。可在 CC 菜单中刷新。';

  @override
  String get transcriptEmptyExtract => '提取';

  @override
  String get transcriptEmptyAddSubtitle => '添加字幕';

  @override
  String get transcriptEmptyGenerate => 'AI 字幕稿';

  @override
  String get subtitlesImportLanguageTitle => '字幕语言';

  @override
  String get subtitlesImportLanguageHint => 'BCP-47 代码（如 en、zh-TW）。未知请填 und。';

  @override
  String get subtitlesImportLanguageFieldLabel => '语言代码';

  @override
  String get subtitlesProviderOfficial => '官方';

  @override
  String get subtitlesProviderAuto => '自动';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => '用户';

  @override
  String get subtitlesAutoTranslate => '自动翻译';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return '译为 $language';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => '重新翻译此行';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      '主字幕已更改，自动翻译将根据新的主字幕重建。';

  @override
  String get subtitlesAutoTranslateLineFailed => '此行未能翻译';

  @override
  String get subtitlesAutoTranslatePendingLine => '翻译中…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut => '请登录后使用自动翻译。';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage => '母语与主字幕相同，无需自动翻译。';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary => '请先选择主字幕。';

  @override
  String get subtitlesAutoTranslateBlockedCredits => '积分不足，无法翻译。请查看订阅。';

  @override
  String get subtitlesExtractNoTracks =>
      '此文件无内嵌字幕轨道（仅含视频和音频）。若有单独的 .srt 或 .vtt 文件，请使用导入。';

  @override
  String subtitlesExtractedCount(int count) {
    return '已提取 $count 条字幕轨道。';
  }

  @override
  String get subtitlesRefreshDone => '已从云端更新字幕稿。';

  @override
  String get transcriptDownloadDialogTitle => '下载字幕稿';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip 字幕文件（.srt）';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT 字幕文件（.vtt）';

  @override
  String get transcriptDownloadEmpty => '还没有可下载的字幕稿。';

  @override
  String get transcriptDownloadSuccess => '字幕稿已下载。';

  @override
  String get transcriptDownloadError => '无法下载字幕稿。';

  @override
  String get subtitlesNoPlayableUri => '无法解析此项目的可播放文件。';

  @override
  String echoLoopCaptionLine(String range, String seconds) {
    return '循环 · 第 $range 句 · $seconds 秒';
  }

  @override
  String echoLoopCaptionLines(String range, String seconds) {
    return '循环 · 第 $range 句 · $seconds 秒';
  }

  @override
  String echoLoopCaptionRecording(int count) {
    return '录音 · 第 $count 遍';
  }

  @override
  String get shadowReadingHint => '跟读本段练习口语，录制你的声音并与参考音高对比。';

  @override
  String get pitchContourTitle => '音高曲线';

  @override
  String get pitchContourError => '无法分析本段的音高。';

  @override
  String get pitchContourWaveform => '波形';

  @override
  String get pitchContourReference => '原声音高';

  @override
  String get pitchContourUser => '你的音高';

  @override
  String get pitchContourAnalyzing => '正在分析音高…';

  @override
  String get shadowRecordingEmpty => '本段尚无录音。';

  @override
  String get shadowRecordingTake => '录音';

  @override
  String get shadowTakesEmptyPrefix => '这段还没有录音，按';

  @override
  String get shadowTakesEmptySuffix => '读一遍。';

  @override
  String get shadowRecordingPlay => '播放';

  @override
  String get shadowRecordingChooseTake => '切换录音';

  @override
  String get shadowRecordingDelete => '删除';

  @override
  String get shadowRecordingDeleteConfirmTitle => '删除此条录音？';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '将永久删除 $takeLabel，无法撤销。';
  }

  @override
  String get shadowRecordingRecord => '录音';

  @override
  String get shadowRecordingStop => '停止';

  @override
  String get shadowRecordingMicDenied => '需要麦克风权限才能录音。';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return '无法保存录音：$reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint => '选择 Enjoy AI 或自备 API 密钥。';

  @override
  String get settingsAiProvidersTileTitle => 'AI 提供商';

  @override
  String get settingsAiProvidersTileSubtitle => '默认使用 Enjoy AI，也可为各功能配置自己的密钥';

  @override
  String get settingsAiProvidersTitle => 'AI 提供商';

  @override
  String get settingsAiProvidersSubtitle => '配置 Enjoy Player 各 AI 功能的调用方式。';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API 密钥仅安全存储在本设备，不会同步到 Enjoy 云端。';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => '自备密钥';

  @override
  String get settingsAiProvidersModalityLlm => '语言模型';

  @override
  String get settingsAiProvidersModalityLlmHint => '对话、翻译、词典与语境翻译';

  @override
  String get settingsAiProvidersModalityAsr => '语音识别';

  @override
  String get settingsAiProvidersModalityAsrHint => '将音频转写为文字';

  @override
  String get settingsAiProvidersModalityTts => '文字转语音';

  @override
  String get settingsAiProvidersModalityTtsHint => '将文字合成为语音';

  @override
  String get settingsAiProvidersModalityAssessment => '发音评估';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      '使用 Azure Speech 为跟读录音打分';

  @override
  String get settingsAiProvidersLlmSpecLabel => '协议';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI 兼容';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'Anthropic 兼容';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google 兼容';

  @override
  String get settingsAiProvidersPresetsLabel => '预设';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'Base URL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'API 密钥';

  @override
  String get settingsAiProvidersApiKeyExistingHint => '留空则保留已保存的密钥';

  @override
  String get settingsAiProvidersShowApiKey => '显示 API 密钥';

  @override
  String get settingsAiProvidersHideApiKey => '隐藏 API 密钥';

  @override
  String get settingsAiProvidersModelLabel => '模型';

  @override
  String get settingsAiProvidersFetchModels => '获取模型列表';

  @override
  String get settingsAiProvidersFetchedModelsLabel => '已获取的模型';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      '无法获取模型列表，请检查 Base URL 和 API 密钥。';

  @override
  String get settingsAiProvidersFetchModelsEmpty => '此端点未返回任何模型。';

  @override
  String get settingsAiProvidersSave => '保存';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI 提供商设置已保存。';

  @override
  String get settingsAiProvidersRemoveByok => '移除 BYOK';

  @override
  String get settingsAiProvidersRemoveByokTitle => '移除 BYOK 凭据？';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      '将删除本设备上保存的 API 密钥，并将该功能恢复为 Enjoy AI。';

  @override
  String get settingsAiProvidersRemoveByokSuccess => 'BYOK 凭据已移除。';

  @override
  String get settingsAiProvidersCancel => '取消';

  @override
  String get settingsAiProvidersComingSoon => '此功能的 BYOK 配置即将推出。';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel => 'Azure 订阅密钥';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure 区域';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => '供应商';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'Whisper 模型';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTS 模型';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => '编辑密钥';

  @override
  String byokNotConfiguredMessage(String modality) {
    return '已为 $modality 选择 BYOK，但本设备未保存 API 密钥。';
  }

  @override
  String get byokNotConfiguredOpenSettings => '请打开 设置 → AI 提供商 添加密钥。';

  @override
  String get byokValidationApiKeyRequired => '需要 API 密钥。';

  @override
  String get byokValidationBaseUrlRequired => '需要 Base URL。';

  @override
  String get byokValidationBaseUrlInvalid => 'Base URL 必须是公网 HTTPS 地址。';

  @override
  String get byokValidationModelRequired => '需要填写模型。';

  @override
  String get byokValidationRegionRequired => '需要 Azure 区域。';

  @override
  String get byokValidationApiSpecRequired => '协议配置不完整。';

  @override
  String get byokValidationAzureKindRequired => '发音评估 BYOK 需要使用 Azure Speech。';

  @override
  String get settingsSectionRecording => '录音';

  @override
  String get settingsSectionRecordingHint => '跟读录音所使用的麦克风';

  @override
  String get transcriptKaraokeUnavailableRemoteHint => '卡拉 OK 高亮需要本地文件的逐词时间。';

  @override
  String get transcriptEnrichOwnedSubtitle => '使用本条目的音频，播放不受影响。';

  @override
  String get transcriptEnrichYoutubeSubtitle => '卡拉 OK 高亮仍不可用，不会下载视频。';

  @override
  String get transcriptEnrichCancel => '取消生成';

  @override
  String get transcriptEnrichRetry => '重新生成';

  @override
  String get transcriptEnrichFailed => '无法生成。点按重试。';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed / $total';
  }

  @override
  String get settingsRecordingMicTitle => '麦克风';

  @override
  String settingsRecordingMicAuto(String label) {
    return '自动 · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => '自动 · 系统默认';

  @override
  String get settingsRecordingMicAutoShort => '自动';

  @override
  String get settingsRecordingMicEmpty => '未检测到麦克风';

  @override
  String get settingsRecordingMicAutoOption => '自动（跳过虚拟麦克风）';

  @override
  String get settingsRecordingMicDialogTitle => '选择麦克风';

  @override
  String get shadowRecordingSilentWarning => '未检测到麦克风信号。请打开「设置 → 录音」选择其他麦克风。';

  @override
  String get shadowRecordingPlaybackFailed => '无法播放此条录音。';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '超出目标 +$seconds 秒';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '已录制 $elapsed 秒，目标 $target 秒';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed 秒 / $target 秒';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed 秒';
  }

  @override
  String get shadowRecordingFileNotFound => '未找到录音文件。';

  @override
  String get hotkeysTitle => '键盘快捷键';

  @override
  String get hotkeysHintFooter => '按 Shift+/（?）打开此列表。';

  @override
  String get hotkeysCustomizedBadge => '已自定义';

  @override
  String get hotkeysSectionKeyboard => '键盘快捷键';

  @override
  String get hotkeysResetAll => '重置全部快捷键';

  @override
  String get hotkeysResetAllConfirmTitle => '重置全部快捷键？';

  @override
  String get hotkeysResetAllConfirmMessage => '所有快捷键将恢复为默认绑定，自定义设置无法撤销。';

  @override
  String get hotkeysCaptureTitle => '按下新快捷键';

  @override
  String get hotkeysCaptureHint => '按下组合键。Esc 取消。';

  @override
  String get hotkeysConflictError => '该快捷键已被使用。';

  @override
  String get hotkeysScopeGlobal => '全局';

  @override
  String get hotkeysScopePlayer => '播放器';

  @override
  String get hotkeysScopeLibrary => '资料库';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => '弹窗';

  @override
  String get hotkeysDescHelp => '显示键盘快捷键';

  @override
  String get hotkeysDescSearch => '打开搜索';

  @override
  String get hotkeysDescSettings => '打开设置';

  @override
  String get hotkeysDescCraft => '打开 Craft';

  @override
  String get hotkeysDescTogglePlay => '播放 / 暂停';

  @override
  String get hotkeysDescToggleExpand => '切换播放器展开/收起';

  @override
  String get hotkeysDescToggleFullscreen => '切换全屏';

  @override
  String get hotkeysDescPrevLine => '播放上一句';

  @override
  String get hotkeysDescNextLine => '播放下一句';

  @override
  String get hotkeysDescReplayLine => '重播当前句';

  @override
  String get hotkeysDescToggleEchoMode => '切换回声模式';

  @override
  String get hotkeysDescToggleBlurPractice => '听写（隐藏文本）';

  @override
  String get hotkeysDescToggleRecording => '开始/停止录音';

  @override
  String get hotkeysDescToggleAssessment => '显示/隐藏发音评测';

  @override
  String get hotkeysDescTogglePitchContour => '显示/隐藏音高曲线';

  @override
  String get hotkeysDescPlayRecording => '播放/暂停录音';

  @override
  String get hotkeysDescSlowDown => '减慢播放速度';

  @override
  String get hotkeysDescSpeedUp => '加快播放速度';

  @override
  String get hotkeysDescExpandEchoBackward => '把上一行加入循环';

  @override
  String get hotkeysDescExpandEchoForward => '把下一行加入循环';

  @override
  String get hotkeysDescShrinkEchoBackward => '去掉循环的第一行';

  @override
  String get hotkeysDescShrinkEchoForward => '去掉循环的最后一行';

  @override
  String get hotkeysDescLibrarySearch => '聚焦搜索框';

  @override
  String get hotkeysDescCloseModal => '关闭浮层、退出全屏或取消录音';

  @override
  String get assessmentTitle => '发音评测';

  @override
  String get assessmentDescription => '为你的朗读提供详细评分。';

  @override
  String get assessmentRun => '运行发音评测';

  @override
  String get assessmentView => '查看发音评测';

  @override
  String get assessmentReassess => '重新评测';

  @override
  String get assessmentScoring => '打分中…';

  @override
  String get assessmentScoreAction => '评分';

  @override
  String get assessmentOverallScore => '总分';

  @override
  String get assessmentAccuracy => '准确度';

  @override
  String get assessmentCompleteness => '完整度';

  @override
  String get assessmentFluency => '流利度';

  @override
  String get assessmentProsody => '韵律';

  @override
  String get assessmentPronunciationAnalysis => '发音分析';

  @override
  String get assessmentSyllables => '音节';

  @override
  String get assessmentPhonemes => '音素';

  @override
  String get assessmentNoRecording => '录音文件缺失或为空。';

  @override
  String get assessmentNoResultSummary => '此条录音没有可用的详细评分。';

  @override
  String assessmentRunFailed(String reason) {
    return '无法运行评测：$reason';
  }

  @override
  String get assessmentErrorTypeOmission => '遗漏';

  @override
  String get assessmentErrorTypeInsertion => '插入';

  @override
  String get assessmentErrorTypeMispronunciation => '发音错误';

  @override
  String get assessmentErrorTypeUnexpectedBreak => '意外停顿';

  @override
  String get assessmentErrorTypeMissingBreak => '缺少停顿';

  @override
  String get assessmentErrorTypeMonotone => '单调';

  @override
  String get assessmentErrorTypeCorrect => '正确';

  @override
  String get assessmentErrorExplOmission => '预期应有此词但未检测到。';

  @override
  String get assessmentErrorExplInsertion => '检测到参考中不存在的额外词语。';

  @override
  String get assessmentErrorExplMispronunciation => '此词发音可能不正确。';

  @override
  String get assessmentErrorExplUnexpectedBreak => '在此词前检测到意外停顿。';

  @override
  String get assessmentErrorExplMissingBreak => '在此词前未检测到应有的停顿。';

  @override
  String get assessmentErrorExplMonotone => '音高变化低于预期。';

  @override
  String get assessmentErrorExplCorrect => '此词未发现问题。';

  @override
  String get assessmentEmptyReference => '参考文本为空。';

  @override
  String get assessmentInvalidStored => '无法读取已保存的评测数据。';

  @override
  String get authSignInTitle => '欢迎使用 Enjoy';

  @override
  String get authSignInSubtitle => '登录后同步资料库与学习进度，在任意设备继续学习。';

  @override
  String get authBrandHeadline => '先听原声，再听你自己。';

  @override
  String get authBrandBody => '逐句聆听，跟读每一句，听听你离原声有多近。';

  @override
  String get authContinueWithGoogle => '使用 Google 继续';

  @override
  String get authContinueWithApple => '使用 Apple 继续';

  @override
  String get authContinueWithEmail => '使用邮箱继续';

  @override
  String get authOtherSignInOptions => '其他登录方式';

  @override
  String get authOrDivider => '或';

  @override
  String get authEmailPrompt => '我们将向你的邮箱发送一次性验证码。';

  @override
  String get authEmailLabel => '邮箱';

  @override
  String get authEmailInvalid => '请输入有效的邮箱地址。';

  @override
  String get authSendOtp => '发送验证码';

  @override
  String get authOtpTitle => '输入验证码';

  @override
  String get authOtpInputSemantics => '一次性验证码';

  @override
  String get authVerifyOtp => '验证';

  @override
  String get authOtpResend => '重新发送';

  @override
  String authOtpResendIn(int seconds) {
    return '$seconds 秒后可重新发送';
  }

  @override
  String get authChangeEmail => '更换邮箱';

  @override
  String get authOtpResumeTitle => '继续登录';

  @override
  String authOtpResumeSubtitle(String email) {
    return '请输入发送至 $email 的验证码';
  }

  @override
  String get authOtpResumeAction => '继续验证';

  @override
  String get authWebSignInWaiting => '请在浏览器中完成登录…';

  @override
  String get authCancel => '取消';

  @override
  String get authSignedInSuccess => '登录成功';

  @override
  String get authSignOut => '退出登录';

  @override
  String get profileTitle => '个人资料';

  @override
  String get profileFieldName => '用户名';

  @override
  String get profileFieldEmail => '邮箱';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'Mixin ID';

  @override
  String get profileMixinNotLinked => '未绑定';

  @override
  String get profileEditTitle => '编辑资料';

  @override
  String get profileEditEntry => '编辑资料';

  @override
  String get profileEditEntryHint => '用户名、头像与账号标识';

  @override
  String get profileChangeAvatar => '更换头像';

  @override
  String get profileAvatarTooLarge => '头像不能超过 2 MB';

  @override
  String get profileAvatarUnsupportedType => '头像仅支持 JPEG、PNG 或 WebP';

  @override
  String get profileAvatarEmpty => '请选择要上传的图片';

  @override
  String get profileAvatarUploadFailed => '头像上传失败，请重试。';

  @override
  String get profileCopied => '已复制';

  @override
  String get profileFieldGoal => '每日目标（分钟）';

  @override
  String get profileFieldLearningLanguage => '学习语言';

  @override
  String get profileFieldNativeLanguage => '母语';

  @override
  String get profileFieldRequired => '必填';

  @override
  String get profileSave => '保存';

  @override
  String get profileSaveSuccess => '资料已保存';

  @override
  String get profileSubscriptionFree => '免费';

  @override
  String get profileSubscriptionPro => '专业版';

  @override
  String get profileStatTodayTitle => '今日';

  @override
  String get profileStatWeekTitle => '本周';

  @override
  String get profileStatMonthTitle => '本月';

  @override
  String get profileSectionPractice => '练习';

  @override
  String get profileCreditsUsageTile => '积分使用记录';

  @override
  String get profileCreditsUsageSubtitle => '查看 Enjoy AI Worker 上的积分消耗';

  @override
  String get profileSectionPreferences => '偏好设置';

  @override
  String get profileSectionPreferencesHint => '每日目标与语言设置';

  @override
  String get profileSignOutConfirmTitle => '退出登录？';

  @override
  String get profileSignOutConfirmMessage => '退出后需重新登录才能同步和使用 AI 功能。';

  @override
  String get profileSubscriptionTile => '订阅';

  @override
  String get profileSubscriptionSubtitle => '查看方案并升级至专业版';

  @override
  String get subscriptionTitle => '订阅';

  @override
  String get subscriptionErrorLoading => '无法加载订阅状态';

  @override
  String get subscriptionCurrentPlan => '当前方案';

  @override
  String get subscriptionActive => '有效';

  @override
  String get subscriptionInactive => '无效';

  @override
  String get subscriptionNeverExpires => '永不过期';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count 积分';
  }

  @override
  String get subscriptionTierFreeName => '免费';

  @override
  String get subscriptionTierFreeDescription => '适合轻度使用';

  @override
  String get subscriptionTierFreePrice => '免费';

  @override
  String get subscriptionTierLiteName => '轻量版';

  @override
  String get subscriptionTierLiteDescription => '适合每日学习者';

  @override
  String get subscriptionTierProName => '专业版';

  @override
  String get subscriptionTierProDescription => '适合认真学习者';

  @override
  String get subscriptionFeatureTranslation => '翻译';

  @override
  String get subscriptionFeatureSmartTranslation => '智能翻译';

  @override
  String get subscriptionFeatureDictionary => '词典查询';

  @override
  String get subscriptionFeatureAsr => '语音识别';

  @override
  String get subscriptionFeatureTts => '语音合成';

  @override
  String get subscriptionFeatureAssessment => '发音评估';

  @override
  String get subscriptionFeaturePaidFlashcards => '下载词汇闪卡';

  @override
  String get subscriptionFeaturePaidMoreComing => '更多功能即将推出';

  @override
  String get subscriptionUpgrade => '升级至专业版';

  @override
  String get subscriptionUpgradeShort => '升级';

  @override
  String get subscriptionExtend => '续订';

  @override
  String get subscriptionPurchaseDuration => '时长';

  @override
  String get subscriptionPurchaseOneMonth => '1 个月';

  @override
  String get subscriptionPurchaseOneSeason => '1 季';

  @override
  String get subscriptionPurchaseOneYear => '1 年';

  @override
  String get subscriptionPurchaseCustomDuration => '自定义';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => '月数';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => '请输入 1 到 12 个月';

  @override
  String get subscriptionPurchasePaymentMethod => '支付方式';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => '虚拟货币';

  @override
  String get subscriptionPaymentMethodCard => '银行卡';

  @override
  String get subscriptionPaymentMethodWechat => '微信';

  @override
  String get subscriptionPaymentMethodAlipay => '支付宝';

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
  String get subscriptionPaymentMethodAndMore => '更多';

  @override
  String get subscriptionTotalPriceLabel => '合计';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => '继续支付';

  @override
  String get subscriptionRedirectingToPayment => '正在跳转到支付页面…';

  @override
  String get subscriptionPaymentUrlMissing => '支付链接不可用';

  @override
  String get subscriptionPaymentLaunchFailed => '无法打开支付页面';

  @override
  String get subscriptionPurchaseFailed => '购买失败';

  @override
  String get subscriptionMobilePurchaseTitle => '移动端购买即将推出';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'iOS 和 Android 的应用内购买尚未开放。若您已在网页或桌面端购买 Pro，上方会显示您的状态。';

  @override
  String get subscriptionUpgradedToPro => '已升级为专业版，尽情享受吧！';

  @override
  String get subscriptionVerifyingUpgrade => '正在确认你的升级…';

  @override
  String get subscriptionVerifyTimeout => '暂时未能确认你的升级，我们会在后台继续检查。';

  @override
  String get creditsUsageTitle => '积分使用';

  @override
  String get creditsUsageStartDate => '开始日期';

  @override
  String get creditsUsageEndDate => '结束日期';

  @override
  String get creditsUsageServiceType => '服务';

  @override
  String get creditsUsageClearFilters => '清除筛选';

  @override
  String get creditsUsageError => '无法加载记录';

  @override
  String get creditsUsageErrorDescription => '请检查网络连接及设置中的 AI API 地址。';

  @override
  String get creditsUsageRetry => '重试';

  @override
  String get creditsUsageNoRecords => '暂无记录';

  @override
  String get creditsUsageNoRecordsWithFilters => '请尝试调整或清除筛选条件。';

  @override
  String get creditsUsageNoRecordsDescription => '登录后使用 AI 功能，记录会显示在此处。';

  @override
  String get creditsUsageTableDate => '日期';

  @override
  String get creditsUsageTableTime => '时间';

  @override
  String get creditsUsageTableService => '服务';

  @override
  String get creditsUsageTableTier => '档位';

  @override
  String get creditsUsageTableRequired => '需要';

  @override
  String get creditsUsageTableUsedBefore => '用前';

  @override
  String get creditsUsageTableUsedAfter => '用后';

  @override
  String get creditsUsageTableStatus => '状态';

  @override
  String get creditsUsageAllowed => '允许';

  @override
  String get creditsUsageDenied => '拒绝';

  @override
  String creditsUsagePageInfo(int page) {
    return '第 $page 页';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '共 $count 条';
  }

  @override
  String get creditsUsagePrevious => '上一页';

  @override
  String get creditsUsageNext => '下一页';

  @override
  String get creditsServiceTypeAll => '全部';

  @override
  String get creditsServiceTypeTts => '语音合成';

  @override
  String get creditsServiceTypeAsr => '语音识别';

  @override
  String get creditsServiceTypeTranslation => '翻译';

  @override
  String get creditsServiceTypeLlm => '大模型';

  @override
  String get creditsServiceTypeAssessment => '发音评估';

  @override
  String get settingsSectionSyncHint => '上传队列、离线状态与手动同步';

  @override
  String get settingsSectionAppearanceLanguageHint => '主题，以及界面、学习与母语语言';

  @override
  String get hotkeysSectionKeyboardHint => '查看并自定义快捷键';

  @override
  String get settingsSectionDeveloperHint => '诊断与内部工具';

  @override
  String get settingsSectionAboutHint => '版本、许可与链接';

  @override
  String get settingsSectionSync => '云端同步';

  @override
  String get syncSettingsTileTitle => '同步状态';

  @override
  String get syncSettingsTileSubtitleSignedOut => '登录后可同步资料库与录音';

  @override
  String get syncSettingsTileSubtitleUpToDate => '已是最新';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable 项等待中 · $failed 项失败';
  }

  @override
  String get syncScreenTitle => '同步状态';

  @override
  String get syncScreenLastSyncLabel => '上次成功同步';

  @override
  String get syncScreenLastSyncNever => '从未';

  @override
  String get syncScreenStatRetryable => '等待上传';

  @override
  String get syncScreenStatFailed => '永久失败';

  @override
  String get syncScreenSyncNow => '立即同步';

  @override
  String get syncScreenRetryFailed => '重试失败项';

  @override
  String get syncScreenRepullVocabulary => '全量重拉生词本';

  @override
  String get syncScreenSignedOutBody => '使用 Enjoy 账号登录，在设备间同步元数据。';

  @override
  String get syncScreenGoSignIn => '登录';

  @override
  String get cloudScreenTitle => '云端';

  @override
  String get cloudSignedOutBody => '登录后可浏览保存到 Enjoy 账号的媒体。';

  @override
  String get cloudAddedToLibrary => '已添加到本地资料库。';

  @override
  String get cloudRefreshTooltip => '刷新此标签页';

  @override
  String get cloudAddToLibraryTooltip => '添加到资料库';

  @override
  String get cloudEmptyAudioTitle => '暂无云端音频';

  @override
  String get cloudEmptyAudioSubtitle => '登录后保存的项目会显示在此处。';

  @override
  String get cloudEmptyVideoTitle => '暂无云端视频';

  @override
  String get cloudEmptyVideoSubtitle => '登录后保存的项目会显示在此处。';

  @override
  String get cloudSortLabel => '排序';

  @override
  String cloudSortValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get cloudSortNewestFirst => '从新到旧';

  @override
  String get cloudSortOldestFirst => '从旧到新';

  @override
  String get cloudSortTitleAsc => '标题 (A–Z)';

  @override
  String get cloudSortTitleDesc => '标题 (Z–A)';

  @override
  String get syncSnackSuccess => '同步已成功完成。';

  @override
  String syncSnackIssues(int synced, int failed) {
    return '同步结束：$synced 项成功，$failed 项失败。';
  }

  @override
  String get syncQueueDetails => '队列详情';

  @override
  String get syncQueueEmpty => '队列为空。';

  @override
  String get settingsApiBaseUrl => 'API 基础地址';

  @override
  String get settingsApiBaseUrlHint => '示例：https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => '保存 API 地址';

  @override
  String get settingsAiApiBaseUrl => 'AI API 基础地址';

  @override
  String get settingsAiApiBaseUrlHint => '示例：https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => '保存 AI API 地址';

  @override
  String get settingsAiApiBaseUrlUseDefault => '使用主 API 地址';

  @override
  String get settingsAiApiBaseUrlCleared => 'AI API 现已跟随主 API 地址。';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tier方案';
  }

  @override
  String get settingsAccountSignIn => '登录';

  @override
  String get errorNetwork => '网络错误';

  @override
  String get communityActivity => '社区动态';

  @override
  String get communityToday => '今日社区';

  @override
  String get homeRecordingsToday => '录音';

  @override
  String get homePracticeTime => '练习时长';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人正在学习',
      one: '$count 人正在学习',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => '暂无活跃用户';

  @override
  String get homeTodaysGoal => '今日目标';

  @override
  String get homeMinutes => '分钟';

  @override
  String get homeGoalCompleted => '目标完成！太棒了！';

  @override
  String get homeGoalAlmostThere => '快完成了！继续加油！';

  @override
  String get homeGoalHalfway => '已经完成一半！你可以的！';

  @override
  String get homeGoalGoodStart => '不错的开始！坚持练习！';

  @override
  String get homeGoalJustStarted => '刚刚开始！每一分钟都很重要！';

  @override
  String get homeGoalStartNow => '现在开始练习吧！';

  @override
  String get mediaLocateTitle => '定位媒体文件';

  @override
  String get mediaLocateBody => '此项目在其他设备上添加。请在本机选择同一文件，我们会通过安全指纹校验是否与资料库匹配。';

  @override
  String get mediaLocateChooseFile => '选择文件';

  @override
  String get mediaLocateHashMismatch => '该文件与此项目不匹配。请确认选择了正确文件。';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return '预期大小：$sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => '预期大小：未知';

  @override
  String get libraryDeleteMediaTitle => '从资料库删除？';

  @override
  String libraryDeleteMediaMessage(String title) {
    return '将从本机移除「$title」，此操作不可撤销。';
  }

  @override
  String get libraryDeleteMediaTooltip => '从资料库删除';

  @override
  String get libraryMediaDeleted => '已从资料库移除。';

  @override
  String get cloudSyncBadgeSynced => '已同步至云端';

  @override
  String get cloudSyncBadgePending => '等待同步';

  @override
  String get cloudSyncBadgeLocalOnly => '仅本机';

  @override
  String get settingsSectionDeveloper => '开发者';

  @override
  String get settingsAiPlaygroundTileTitle => 'AI 试验台';

  @override
  String get settingsAiPlaygroundTileSubtitle => '调用 ASR、聊天、翻译与词典 API';

  @override
  String get aiPlaygroundTitle => 'AI 试验台';

  @override
  String get aiPlaygroundIntro =>
      '使用已保存的基础地址与访问令牌调用 Enjoy API。Flutter 上尚未接入 TTS；登录后发音评测通过原生插件使用 Azure Speech。';

  @override
  String get aiPlaygroundActiveProviders => '当前提供商';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => '选择音频文件';

  @override
  String get aiPlaygroundTranscribe => '转写';

  @override
  String get aiPlaygroundChatSystem => '系统（可选）';

  @override
  String get aiPlaygroundChatUser => '用户消息';

  @override
  String get aiPlaygroundSendChat => '发送聊天';

  @override
  String get aiPlaygroundTranslateSource => '源语言';

  @override
  String get aiPlaygroundTranslateTarget => '目标语言';

  @override
  String get aiPlaygroundTranslateText => '待翻译文本';

  @override
  String get aiPlaygroundTranslate => '翻译';

  @override
  String get aiPlaygroundDictWord => '单词';

  @override
  String get aiPlaygroundDictSource => '源语言';

  @override
  String get aiPlaygroundDictTarget => '目标语言';

  @override
  String get aiPlaygroundDictLookup => '词典查询';

  @override
  String get aiPlaygroundAssessmentReference => '参考文本（你所说的内容）';

  @override
  String get aiPlaygroundAssessmentLanguage => '语言（如 en、en-US）';

  @override
  String get aiPlaygroundAssess => '运行发音评测';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      '本版本暂不提供 TTS（Azure Speech 集成进行中）。';

  @override
  String get aiPlaygroundOutput => '输出';

  @override
  String get aiPlaygroundClearOutput => '清空输出';

  @override
  String get aiPlaygroundSectionAsr => '语音识别';

  @override
  String get aiPlaygroundSectionChat => '聊天';

  @override
  String get aiPlaygroundSectionTranslation => '翻译';

  @override
  String get aiPlaygroundSectionDictionary => '词典';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / 评测';

  @override
  String get youtubePasteFromClipboard => '粘贴';

  @override
  String get settingsAuthLoadFailed => '无法刷新账户信息，请检查网络后重试。';

  @override
  String get settingsSectionAppearanceLanguage => '外观与语言';

  @override
  String get settingsAppearanceTheme => '主题';

  @override
  String get settingsAppearanceThemeSystem => '跟随系统';

  @override
  String get settingsAppearanceThemeLight => '浅色';

  @override
  String get settingsAppearanceThemeDark => '深色';

  @override
  String get settingsAppearanceDisplayLanguage => '显示语言';

  @override
  String get settingsAppearanceLearningLanguage => '学习语言';

  @override
  String get settingsAppearanceNativeLanguage => '母语';

  @override
  String get settingsLanguageSubtitleSignedIn => '联网时会同步到你的 Enjoy 账号。';

  @override
  String get settingsLanguageSubtitleDeviceOnly => '保存在本机，登录账号后可同步。';

  @override
  String get settingsNativeLanguageGateSubtitle => '当前学习语言下只有一种母语可选。';

  @override
  String get settingsLanguageOptionEnUs => '英语（美国）';

  @override
  String get settingsLanguageOptionEnGb => '英语（英国）';

  @override
  String get settingsLanguageOptionJaJp => '日语';

  @override
  String get settingsLanguageOptionKoKr => '韩语';

  @override
  String get settingsLanguageOptionEsEs => '西班牙语（西班牙）';

  @override
  String get settingsLanguageOptionEsMx => '西班牙语（墨西哥）';

  @override
  String get settingsLanguageOptionFrFr => '法语（法国）';

  @override
  String get settingsLanguageOptionFrCa => '法语（加拿大）';

  @override
  String get settingsLanguageOptionZhCn => '中文（简体）';

  @override
  String get settingsLanguageOptionArEg => '阿拉伯语（埃及）';

  @override
  String get settingsLanguageOptionArSa => '阿拉伯语（沙特阿拉伯）';

  @override
  String get settingsLanguageOptionNbNo => '挪威语（书面语）';

  @override
  String get settingsLearningLanguageSubtitle => '用于发现页推荐及导入时的默认语言。';

  @override
  String get settingsLanguagePickerTitleLearning => '学习语言';

  @override
  String get mediaLanguageUnknown => '未知';

  @override
  String get mediaLanguagePickerTitle => '内容语言';

  @override
  String get mediaEditLanguage => '编辑语言';

  @override
  String get mediaSetLanguageAction => '设置视频语言';

  @override
  String get mediaLanguageUpdated => '语言已更新。';

  @override
  String get mediaLanguageUpdateFailed => '无法更新语言。';

  @override
  String get mediaEditDetails => '编辑详情';

  @override
  String get mediaDetailsTitleLabel => '标题';

  @override
  String get mediaDetailsSave => '保存';

  @override
  String get mediaDetailsUpdated => '详情已更新。';

  @override
  String get mediaDetailsUpdateFailed => '无法更新详情。';

  @override
  String get mediaDetailsMissing => '该项目已不在资料库中。';

  @override
  String get assessmentUnavailableLanguage => '该语言暂不支持发音评估。';

  @override
  String get discoverLanguageFilterAll => '全部语言';

  @override
  String get discoverLanguageFilterLabel => '语言';

  @override
  String get settingsNativeMustDifferHint => '不能与学习语言相同。';

  @override
  String get settingsLanguagePickerTitleDisplay => '显示语言';

  @override
  String get settingsLanguagePickerTitleNative => '母语';

  @override
  String get profileFieldDisplayLanguage => '显示语言';

  @override
  String get profileLearningLanguageReadOnly => '选择你正在学习的语言。';

  @override
  String get settingsKeyboardOpenCheatsheet => '打开快捷键速查';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle => '浏览并自定义所有快捷键';

  @override
  String get settingsKeyboardCustomizeTitle => '自定义快捷键';

  @override
  String get hotkeysHelpSearchHint => '搜索快捷键';

  @override
  String get hotkeysHelpEmpty => '无匹配的快捷键';

  @override
  String get hotkeysHelpCustomize => '自定义快捷键';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return '点按一行即可修改。随时按 $key。';
  }

  @override
  String get hotkeysFilterHint => '筛选快捷键';

  @override
  String get hotkeysResetTooltip => '重置此快捷键';

  @override
  String get hotkeysEditTooltip => '更改快捷键';

  @override
  String get settingsAboutMadeWithCare => '为语言学习者用心打造。';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => '开源项目';

  @override
  String get settingsAboutOpenSourceSubtitle => '在 GitHub 查看源代码';

  @override
  String get settingsAboutContactTitle => '联系开发者';

  @override
  String get settingsAboutContactSubtitle => '向开发者反馈问题或建议';

  @override
  String get settingsAboutContactEmailLabel => '邮箱';

  @override
  String get settingsAboutContactWeChatLabel => '微信';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail => '邮箱已复制到剪贴板';

  @override
  String get settingsAboutContactCopiedWeChat => '微信号已复制到剪贴板';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID 已复制到剪贴板';

  @override
  String get settingsDiagnosticsLoggingTitle => '诊断日志';

  @override
  String get settingsDiagnosticsLoggingSubtitle => '为 YouTube、同步和登录问题记录更多细节';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      '日志保存在本设备，导出前不会上传。令牌和 Cookie 会被脱敏。';

  @override
  String get settingsDiagnosticsExportTitle => '导出诊断报告';

  @override
  String get settingsDiagnosticsExportSubtitle => '保存近期日志压缩包以便反馈问题';

  @override
  String get settingsDiagnosticsExportSuccess => '诊断报告已保存。';

  @override
  String get settingsDiagnosticsExportError => '无法导出诊断报告。';

  @override
  String get settingsCheckForUpdatesTitle => '检查更新';

  @override
  String get settingsCheckForUpdatesSubtitle => '查看是否有新的直接下载版本';

  @override
  String get updateAvailableTitle => '有可用更新';

  @override
  String get updateAvailableBadgeSemantics => '有可用更新';

  @override
  String get updateMandatoryTitle => '需要更新';

  @override
  String updateVersionLine(String current, String latest) {
    return '已安装 $current → $latest';
  }

  @override
  String get updateNow => '立即更新';

  @override
  String get updateLater => '稍后';

  @override
  String get updateDismiss => '忽略';

  @override
  String get updateCancel => '取消';

  @override
  String get updateRetry => '重试';

  @override
  String get updatePreparing => '正在准备下载…';

  @override
  String updateDownloading(int percent) {
    return '正在下载更新… $percent%';
  }

  @override
  String get updateVerifying => '正在校验下载…';

  @override
  String get updateOpeningInstaller => '正在打开安装程序…';

  @override
  String get updateErrorDownload => '下载失败。请检查网络后重试。';

  @override
  String get updateErrorChecksum => '下载文件已损坏，请重试。';

  @override
  String get updateErrorPermission => '未授予安装权限。请在系统设置中允许从此应用安装，然后重试。';

  @override
  String get updateErrorAlreadyRunning => '已有更新正在下载。';

  @override
  String get updateErrorInstallation => '无法打开安装程序，请重试。';

  @override
  String get updateErrorGeneric => '更新失败，请重试。';

  @override
  String get updateUpToDate => '已是最新版本。';

  @override
  String get updateCheckOffline => '无法检查更新，请检查网络连接。';

  @override
  String get updateStoreChannelHint => '此版本来自 TestFlight 或 Play 商店，更新由商店处理。';

  @override
  String get lookupSheetTitle => '查词';

  @override
  String get lookupSectionTranslation => '翻译';

  @override
  String get lookupSectionContextualTranslation => '语境翻译';

  @override
  String get lookupSectionDictionary => '释义';

  @override
  String get lookupErrorRetry => '重试';

  @override
  String get lookupEmpty => '暂无结果。';

  @override
  String get lookupLemma => '词干';

  @override
  String get lookupClose => '关闭';

  @override
  String get lookupCopy => '复制';

  @override
  String get lookupCopySuccess => '已复制到剪贴板';

  @override
  String get lookupTapToExpand => '展开以加载';

  @override
  String get lookupSourceLanguage => '原文语言';

  @override
  String get lookupTargetLanguage => '目标语言';

  @override
  String get lookupSwapLanguages => '交换语言';

  @override
  String get lookupPickSourceTitle => '选择原文语言';

  @override
  String get lookupPickTargetTitle => '选择目标语言';

  @override
  String get lookupRefresh => '刷新';

  @override
  String get lookupCloudRequiresSignIn => '请在「设置」中登录后使用云端词典、翻译与语境翻译。';

  @override
  String get lookupSourceResetToLearning => '源语言已重置为学习语言默认值';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '今日剩 $n 积分';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return '即将用完 · 今日剩 $n 积分';
  }

  @override
  String get vocabularyAddToVocabulary => '加入生词本';

  @override
  String get vocabularyAddContext => '添加语境';

  @override
  String get vocabularyAlreadyInVocabulary => '已在生词本';

  @override
  String get vocabularyAdding => '添加中…';

  @override
  String get vocabularyAddWord => '添加生词';

  @override
  String get vocabularyAddWordDescription => '手动添加一个单词稍后一起复习，无需语境。';

  @override
  String get vocabularyAddWordPlaceholder => '输入一个单词…';

  @override
  String get vocabularyWordAdded => '已添加生词';

  @override
  String get vocabularyAddWordFailed => '添加生词失败。';

  @override
  String get vocabularyRemoving => '删除中…';

  @override
  String get vocabularyConfirmDeleteTitle => '从生词本移除？';

  @override
  String get vocabularyConfirmDeleteBody => '将删除该词及其全部语境。';

  @override
  String get vocabularyCancel => '取消';

  @override
  String get vocabularyDelete => '删除';

  @override
  String get vocabularyTitle => '生词本';

  @override
  String get vocabularyProfileEntry => '生词本';

  @override
  String get vocabularyProfileEntryHint => '复习已保存的单词与闪卡';

  @override
  String get vocabularyReview => '复习';

  @override
  String get vocabularyAllWords => '全部单词';

  @override
  String get vocabularyStatusNew => '新词';

  @override
  String get vocabularyStatusLearning => '学习中';

  @override
  String get vocabularyStatusReviewing => '复习中';

  @override
  String get vocabularyStatusMastered => '已掌握';

  @override
  String get vocabularyNoWords => '还没有单词';

  @override
  String get vocabularyNoWordsDescription =>
      '可以直接输入单词手动添加，也可以在字幕中选中文本，连同语境一起加入。';

  @override
  String get vocabularyNoDueItems => '当前没有待复习';

  @override
  String get vocabularyNoDueItemsDescription => '你仍可自定义复习：全部、按状态、按语言或随机抽取。';

  @override
  String get vocabularyNoMatches => '没有匹配的单词';

  @override
  String get vocabularyNoMatchesDescription => '试试其他关键词，或清除状态与语言筛选。';

  @override
  String get vocabularyCustomReview => '自定义复习';

  @override
  String get vocabularySelectReviewItems => '选择复习范围';

  @override
  String get vocabularyReviewDueItems => '待复习';

  @override
  String get vocabularyReviewDueHint => '今天或更早到期的单词';

  @override
  String get vocabularyReviewAll => '全部单词';

  @override
  String get vocabularyReviewAllHint => '复习生词本中的全部单词';

  @override
  String get vocabularyReviewByStatus => '按状态';

  @override
  String get vocabularyReviewByStatusHint => '聚焦新词、学习中、复习中或已掌握';

  @override
  String get vocabularyReviewByLanguage => '按语言';

  @override
  String get vocabularyReviewByLanguageHint => '按来源语言筛选本次复习';

  @override
  String get vocabularyReviewRandom => '随机';

  @override
  String get vocabularyReviewRandomHint => '随机抽取一组进行练习';

  @override
  String get vocabularyNumberOfWords => '单词数量';

  @override
  String vocabularyQueueCount(int count) {
    return '$count 个单词';
  }

  @override
  String get vocabularyStartReview => '开始复习';

  @override
  String get vocabularyEmptyQueue => '没有符合条件的单词。';

  @override
  String get vocabularyExitReview => '退出复习';

  @override
  String get vocabularyDontKnow => '不会';

  @override
  String get vocabularyKnow => '会';

  @override
  String get vocabularyKnowWell => '很熟';

  @override
  String get vocabularySkip => '跳过';

  @override
  String get vocabularyUndo => '撤销';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get vocabularyReviewComplete => '复习完成';

  @override
  String get vocabularyReviewCompleteDescription => '做得好，评分已保存。';

  @override
  String get vocabularyDone => '完成';

  @override
  String get vocabularySearchPlaceholder => '搜索单词';

  @override
  String get vocabularyFilterStatus => '状态';

  @override
  String get vocabularyFilterLanguage => '语言';

  @override
  String get vocabularyFilterAll => '全部';

  @override
  String get vocabularyContext => '语境';

  @override
  String get vocabularyDictionary => '词典';

  @override
  String get vocabularyNoContextAvailable => '暂无语境';

  @override
  String get vocabularyAddSentence => '添加原句（可选）';

  @override
  String get vocabularySentenceAdded => '已添加原句';

  @override
  String get vocabularyManualSource => '手动添加';

  @override
  String get vocabularyDictionaryLoading => '正在查询词典释义…';

  @override
  String get vocabularyDictionaryNotAvailable => '暂未找到该词的释义。';

  @override
  String get vocabularyOverdue => '已过期';

  @override
  String get vocabularyToday => '今天';

  @override
  String get vocabularyTomorrow => '明天';

  @override
  String vocabularyInDays(int days) {
    return '$days 天后';
  }

  @override
  String get vocabularyFlipHint => '点击翻转';

  @override
  String get vocabularyPronounce => '发音';

  @override
  String get vocabularyFlipHintShortcuts => '空格翻转 · 1 / 2 / 3 评分';

  @override
  String get vocabularyPlaySegment => '播放片段';

  @override
  String get vocabularyOpenInPlayer => '在播放器中打开';

  @override
  String get vocabularyOpenInPlayerDescription => '打开播放器将结束本次复习，已保存的评分不会丢失。';

  @override
  String get vocabularyEchoReading => '回声跟读';

  @override
  String get vocabularyPracticeDismiss => '关闭练习';

  @override
  String get vocabularyPracticePause => '暂停';

  @override
  String get vocabularyPreviousContext => '上一个语境';

  @override
  String get vocabularyNextContext => '下一个语境';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '第 $current / $total 个';
  }

  @override
  String get vocabularyContextualTranslation => '语境翻译';

  @override
  String get vocabularyFetchDictionary => '查询词典';

  @override
  String get vocabularyFetchContextual => '翻译语境';

  @override
  String get vocabularyFetching => '加载中…';

  @override
  String get vocabularyAiFetchFailed => '加载失败，请联网后重试。';

  @override
  String get vocabularyMediaUnavailable => '此语境不支持媒体操作';

  @override
  String get vocabularyMediaPlayFailed => '无法播放该片段';

  @override
  String get vocabularyMediaOpenFailed => '无法打开该媒体';

  @override
  String get vocabularyConfirmContinue => '继续';

  @override
  String get vocabularyUnknownSource => '未知来源';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$start秒 · $duration秒';
  }

  @override
  String get vocabularyExportToAnki => '导出到 Anki';

  @override
  String get vocabularyExportDialogTitle => '导出到 Anki';

  @override
  String get vocabularyExport => '导出';

  @override
  String get vocabularyNoItemsToExport => '没有可导出的词条';

  @override
  String get vocabularyProRequired => '需要 Pro';

  @override
  String get vocabularyProRequiredDescription =>
      'Anki 导出仅限 Enjoy Pro。升级后可将生词本导出为 Anki CSV 卡片。';

  @override
  String get vocabularyUpgradeToPro => '升级到 Pro';

  @override
  String get vocabularyExportSuccess => '生词本已导出。';

  @override
  String get vocabularyExportError => '导出失败。';

  @override
  String get vocabularyExportCancelled => '已取消导出。';

  @override
  String get vocabularyExportSparseCacheHint => '在复习中保存词典与语境翻译后，卡片背面内容会更丰富。';

  @override
  String get vocabularyExportProgress => '正在导出…';

  @override
  String get authRequiredCloudFeaturesTitle => '需要登录账户';

  @override
  String get practicePosterShareTooltip => '分享练习海报';

  @override
  String get practicePosterPreviewTitle => '分享你的练习';

  @override
  String get practicePosterTagline => '跟读练习';

  @override
  String get practicePosterStatTakes => '录音';

  @override
  String get practicePosterStatSentences => '句子';

  @override
  String get practicePosterStatSpoken => '开口';

  @override
  String get practicePosterQrHint => '扫码下载 Enjoy Player\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => '分享海报';

  @override
  String get practicePosterShareLabel => '分享';

  @override
  String get practicePosterShareSuccess => '海报已分享。';

  @override
  String get practicePosterSaveSuccess => '海报已保存。';

  @override
  String get practicePosterExportError => '无法分享练习海报。';

  @override
  String get practicePosterLoadError => '无法加载此视频的练习数据。';

  @override
  String get notFoundTitle => '页面未找到';

  @override
  String notFoundSubtitle(String uri) {
    return '找不到 $uri。';
  }

  @override
  String get notFoundBackHome => '返回首页';

  @override
  String get recoveryTitle => '本地数据需要处理';

  @override
  String get recoverySubtitle =>
      'Enjoy Player 无法打开本地数据库，最常见的原因是更新不完整。数据仍在磁盘上；继续操作前可先复制错误信息。';

  @override
  String get recoveryOpenLogs => '打开日志文件夹';

  @override
  String get recoveryOpenLogsError => '无法打开日志文件夹。';

  @override
  String get recoveryCopyError => '复制错误';

  @override
  String get recoveryCopiedToClipboard => '错误详情已复制到剪贴板。';

  @override
  String get recoveryCopyErrorFailed => '无法将错误详情复制到剪贴板。';

  @override
  String get recoveryResetLibrary => '重置本地资料库';

  @override
  String get recoveryResetLibrarySubtitle =>
      '清除本地数据库并重新开始。云端资料库不受影响。清除前会将当前状态备份到应用支持目录。';

  @override
  String get recoveryResetLibraryConfirmTitle => '重置本地资料库?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      '这将永久删除你的本地资料库、录音、转写和同步队列。若已登录，云端资料库会保留。清除前会先在应用支持目录写入一份备份。';

  @override
  String get recoveryResetLibraryConfirmAction => '全部清除';

  @override
  String get recoveryResetLibraryBackupError => '备份失败，本地数据库未被清除。错误已记录。';

  @override
  String get recoveryResetLibrarySuccess => '本地资料库已重置，正在重新加载数据……';

  @override
  String get recoveryResetLibraryError => '无法重置本地资料库。';

  @override
  String get widgetErrorTitle => '出了点问题';

  @override
  String get widgetErrorSubtitle => '此界面遇到意外错误。你可以复制下面的详情，然后尝试前往其他页面。';

  @override
  String get settingsSearchHint => '搜索设置';

  @override
  String get settingsSearchNoResultsTitle => '没有匹配的设置';

  @override
  String get settingsSearchNoResultsHint => '换个关键词试试，或清除搜索以浏览全部设置。';

  @override
  String get settingsSearchClear => '清除搜索';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => '随口练';

  @override
  String get craftTargetLanguageLabel => '学习语言';

  @override
  String get craftPasteFromClipboard => '从剪贴板粘贴';

  @override
  String get craftOfflineBanner => '当前离线，合成需要联网';

  @override
  String get craftSignInRequired => '请登录后使用合成';

  @override
  String get craftSignInCta => '登录';

  @override
  String get craftFailureTts => '无法将文本转为语音。请检查 TTS 提供商设置或重试。';

  @override
  String get craftFailureTranslate => '无法翻译文本。请重试或切换到直接朗读。';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => '随口练';

  @override
  String get craftCopiedToClipboard => '已复制到剪贴板';

  @override
  String get craftVoiceLabel => '语音';

  @override
  String get craftCaptureStop => '停止';

  @override
  String get craftCaptureCancel => '取消';

  @override
  String get craftFailureAsr => '没有听清楚，请重新录制。';

  @override
  String get craftFailureEmptyTranscript => '录音太短了，请再多说一些。';

  @override
  String get errorGenericLoadFailed => '加载失败，请重试。';

  @override
  String get subscriptionAutoRenewMonthly => '月付';

  @override
  String get subscriptionAutoRenewYearly => '年付';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/月';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/年';
  }

  @override
  String get subscriptionAutoRenewOn => '自动续订已开启';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return '通过 $provider 扣款';
  }

  @override
  String get subscriptionAutoRenewCancel => '取消自动续订';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => '取消自动续订？';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return 'Pro 权益将保留至 $date，之后不会再次扣款。';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => '取消自动续订';

  @override
  String get subscriptionAutoRenewCancelKeep => '保持自动续订';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return '已取消自动续订。Pro 权益保留至 $date。';
  }

  @override
  String get subscriptionAutoRenewCancelFailed => '无法取消自动续订，请重试。';

  @override
  String get subscriptionAutoRenewConflict => '你已有进行中的自动续订。';

  @override
  String get subscriptionAutoRenewPlansUnavailable => '自动续订方案暂不可用。';

  @override
  String get subscriptionProMemberTitle => '你已是 Pro';

  @override
  String get subscriptionAutoRenewEndingSoon => '已关闭自动续订 — Pro 权益保留至上方日期';

  @override
  String get creditsPackagesTitle => '积分包';

  @override
  String get creditsPackagesSubtitle => '一次性永久积分 — 不是订阅';

  @override
  String get creditsPackageBuy => '购买积分';

  @override
  String get creditsPackageConfirmTitle => '购买积分包？';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return '支付 $price 获得 $credits 永久积分。不会改变你的订阅。';
  }

  @override
  String get creditsPackageConfirmAction => '继续支付';

  @override
  String get creditsPackageVerifying => '正在确认积分购买…';

  @override
  String get creditsPackageVerifyTimeout => '尚未确认积分到账，请下拉刷新或稍后再看。';

  @override
  String get creditsPackagePurchaseSuccess => '永久积分已更新。';

  @override
  String get creditsPackagePurchaseFailed => '积分包购买失败';

  @override
  String creditsPermanentAvailable(String count) {
    return '可用永久积分 $count';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI 积分已用完。可升级 Pro 或购买积分包以继续使用。';

  @override
  String get subscriptionViewPlansAndPackages => '查看方案与积分包';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return '本次操作需要 $required 积分，但今日仅剩 $remaining 积分。';
  }

  @override
  String creditsExhaustedResets(String time) {
    return '积分将于 $time 重置。';
  }

  @override
  String get byokProviderBillingMessage => '你的 AI 服务商拒绝了本次请求。请检查该服务商的账单或套餐。';

  @override
  String get pronouncePlay => '播放发音';

  @override
  String get pronounceStop => '停止发音';

  @override
  String get pronounceLoading => '正在加载发音…';

  @override
  String get pronounceUnavailableLanguage => '暂不支持此语言的发音';

  @override
  String get pronounceTextTooLong => '文本过长，无法发音';

  @override
  String get pronounceFailed => '无法播放发音';

  @override
  String get pronounceSignInRequired => '登录后即可收听发音';

  @override
  String get assessmentPlayMyRecording => '播放我的录音';

  @override
  String get assessmentStopMyRecording => '停止我的录音';

  @override
  String get assessmentRecordingUnavailable => '录音文件不可用';

  @override
  String get assessmentPlayMyClip => '播放该词的录音片段';

  @override
  String get assessmentStopMyClip => '停止该词的录音片段';

  @override
  String get assessmentClipUnavailable => '该词没有可用的录音片段';

  @override
  String get subscriptionTierCatalogDescription =>
      '所有方案均包含相同的 AI 功能。选择积分额度与计费周期，下一步选择支付方式。';

  @override
  String get subscriptionTierCatalogRecommended => '推荐';

  @override
  String get subscriptionTierCatalogChoosePro => '选择 Pro';

  @override
  String get subscriptionTierCatalogExtendPro => '续费 Pro';

  @override
  String get subscriptionTierCatalogChooseLite => '选择 Lite';

  @override
  String get subscriptionTierCatalogExtendLite => '续费 Lite';

  @override
  String get subscriptionTierCatalogNotSelected => '暂不支持降级';

  @override
  String get subscriptionUpgradedToLite => '您已成为 Lite 会员！';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$amount / $unit — 通过 Stripe 计费';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return '节省 $percent%';
  }

  @override
  String get subscriptionTierCatalogPerMonth => '月';

  @override
  String get subscriptionTierCatalogPerYear => '年';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return '选择 $tier · $interval 的支付方式';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      '自动续订可持续保持订阅有效并自动续费；一次性购买则按固定时长预付，到期后不再续订。';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      '你已有进行中的自动续订。请先取消后再切换计费方式。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => '自动续订';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      '推荐 — 自动续费，可随时取消。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote => '通过 Stripe 扣款';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => '一次性购买';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle => '不自动续订，按固定时长预付。';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => '一次性支付';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta => '开通自动续订';

  @override
  String get subscriptionBalanceToCreditsTitle => '将余额转换为永久积分';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return '前往积分页面，将你的 $usd 历史余额转换为约 $credits 永久积分。';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      '当你拥有来自历史充值的余额时，可在此转换为永久积分。';

  @override
  String get subscriptionBalanceToCreditsCta => '转换为积分';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle => '余额转换即将推出';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return '你有 $usd 的历史余额。余额转积分功能将在后续桌面端更新中上线。在此之前，请先在网页端管理你的余额。';
  }

  @override
  String get onboardingTipSkip => '跳过';

  @override
  String get onboardingTipHomeImportTitle => '导入媒体';

  @override
  String get onboardingTipHomeImportBody => '导入本地文件或 YouTube 视频，开始跟读练习。';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody => '还没有视频时，可以用文字生成练习音频。';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => '添加字幕';

  @override
  String get onboardingTipEmptyTranscriptLocalBody => '从文件提取字幕，或导入字幕文件，即可按句练习。';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => '获取字幕';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      '从云端拉取此 YouTube 视频的字幕，解锁练习功能。';

  @override
  String get onboardingTipEchoTitle => 'Echo 跟读';

  @override
  String get onboardingTipEchoBody => '打开 Echo，即可逐句跟读并对照原音练习。';

  @override
  String get onboardingTipRecordTitle => '录下你的声音';

  @override
  String get onboardingTipRecordBody => '在句子上录音，再与原音对比。';

  @override
  String get onboardingTipAssessTitle => '发音评估';

  @override
  String get onboardingTipAssessBody => '录音后可查看该条发音反馈。';

  @override
  String get settingsResetProductTipsTitle => '重置产品提示';

  @override
  String get settingsResetProductTipsSubtitle => '重新显示首页与播放器的新手提示。';

  @override
  String get settingsResetProductTipsConfirmTitle => '重置产品提示？';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'Craft、导入、字幕与练习相关提示会再次出现。媒体库与账号不受影响。';

  @override
  String get settingsResetProductTipsConfirmAction => '重置提示';

  @override
  String get settingsResetProductTipsDone => '已重置产品提示';

  @override
  String get settingsAnalyticsCaptureTitle => '使用数据分析';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      '分享匿名使用数据，帮助改进 Enjoy。绝不包含你的媒体、字幕或笔记。';

  @override
  String get transcriptEmptyFetchYoutube => '获取字幕';

  @override
  String homeGoalOfMinutes(int minutes) {
    return '共 $minutes 分钟';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal 分钟 · 还差 $left 分钟';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal 分钟';
  }

  @override
  String get homeContinueAction => '继续';

  @override
  String get homeOpenLibrary => '打开媒体库';

  @override
  String homeContinueLine(int line, int total) {
    return '第 $line/$total 行';
  }

  @override
  String get homeContinueEchoOn => '跟读中';

  @override
  String get mediaRelativeToday => '今天';

  @override
  String get mediaRelativeYesterday => '昨天';

  @override
  String libraryTileAdded(String date) {
    return '添加于 $date';
  }

  @override
  String get vocabularyOverline => '我的单词本';

  @override
  String vocabularyReviewDueAction(int count) {
    return '复习 $count 个到期单词';
  }

  @override
  String get vocabularyDueToday => '今天到期';

  @override
  String vocabularyDueEstimate(int minutes) {
    return '今天及之前到期的单词 · 约 $minutes 分钟';
  }

  @override
  String get vocabularyByStatus => '按状态';

  @override
  String vocabularyDueWaiting(int count) {
    return '$count 个单词等你复习';
  }

  @override
  String get vocabularyDueReviewBody => '今天及之前到期的单词。空格翻卡，1、2、3 评分。';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get vocabularyFewer => '减少';

  @override
  String get vocabularyMore => '增加';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => '本设备';

  @override
  String get libraryOverlineCloud => '保存在你的 Enjoy 账户';

  @override
  String librarySearchResults(int count, String query) {
    return '“$query” 有 $count 个结果';
  }

  @override
  String get profileSyncedFromAccount => '已从账户同步';

  @override
  String get profileCreditsToday => '今日积分';

  @override
  String get profileCreditsUsageLink => '用量';

  @override
  String get profileCreditsResetsDaily => '每日重置';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return '每日重置 · 另有 $count 永久积分';
  }

  @override
  String get profileCreditsRunningLow => '今日积分即将用完';

  @override
  String get profilePracticeEmptyHint => '开始你的第一次跟读，数据就会出现在这里';

  @override
  String get profileMinutesUnit => '分钟';

  @override
  String get profileSettingsHint => '外观、AI 服务、录音、快捷键';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count 个到期';
  }

  @override
  String get settingsSectionAccount => '账户';

  @override
  String get settingsSectionAccountHint => '你的 Enjoy 身份与退出登录';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '今日 $used / $limit';
  }

  @override
  String get discoverOverline => '你订阅的 YouTube 频道';

  @override
  String get discoverRecentUploads => '最新上传';

  @override
  String discoverUpdatedAgo(String age) {
    return '更新于 $age';
  }

  @override
  String discoverHoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String discoverDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String get discoverJustNow => '刚刚';

  @override
  String get discoverAddToLibraryAction => '加入媒体库';

  @override
  String get discoverStripSubscribe => '订阅';

  @override
  String get subscriptionSummaryCurrentPlan => '当前方案';

  @override
  String get subscriptionSummaryStatus => '状态';

  @override
  String get subscriptionSummaryExpiration => '有效期至';

  @override
  String get subscriptionSummaryDailyCredits => '每日积分上限';

  @override
  String get subscriptionChoosePlan => '选择你的方案';

  @override
  String get creditsUsageUtcDates => 'UTC 日期';

  @override
  String get subscriptionPackagesLink => '积分包';

  @override
  String get playerEchoShort => '回声';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return '第 $line/$total 行';
  }

  @override
  String syncLastSyncToday(String time) {
    return '今天，$time';
  }

  @override
  String get syncRowWaiting => '等待中';

  @override
  String get syncRowFailed => '失败';

  @override
  String syncRowRetries(int count) {
    return '$count 次尝试';
  }

  @override
  String get syncEntityRecording => '录音';

  @override
  String get syncEntityVocabulary => '单词条目';

  @override
  String get assessmentMarginOverline => '发音评估';

  @override
  String get assessmentLevelExcellent => '优秀';

  @override
  String get assessmentLevelGood => '良好';

  @override
  String get assessmentLevelFair => '一般';

  @override
  String get assessmentLevelPoor => '待提高';

  @override
  String get playerMore => '更多';

  @override
  String get playerMoreTranscriptSection => '字幕文本';

  @override
  String get playerMoreAddSubtitleFile => '添加字幕文件…';

  @override
  String get playerMoreUseEmbeddedSubtitles => '使用内嵌字幕…';

  @override
  String get playerMoreCreateAiTranscript => '生成 AI 字幕…';

  @override
  String get playerMoreTranscribeAgain => '重新转写…';

  @override
  String get playerMoreAddWordTimings => '添加逐词时间与音标';

  @override
  String get playerMoreAddIpa => '添加音标（IPA）';

  @override
  String get playerMoreRefreshFromCloud => '从云端刷新';

  @override
  String get playerMoreEditTranscript => '编辑字幕';

  @override
  String get transcriptEditorTitle => '编辑字幕';

  @override
  String get transcriptEditorSave => '保存';

  @override
  String get transcriptEditorSaved => '字幕已更新';

  @override
  String get transcriptEditorSaveFailed => '字幕保存失败，请重试。';

  @override
  String get transcriptEditorInvalidTiming => '开始时间和时长必须是秒数，例如 1.25。';

  @override
  String get transcriptEditorEmpty => '这条媒体没有可编辑的字幕。';

  @override
  String get transcriptEditorNoCues => '这条字幕没有可编辑的台词。';

  @override
  String get transcriptEditorDiscardTitle => '放弃未保存的修改？';

  @override
  String get transcriptEditorDiscardMessage => '你对这条字幕的修改尚未保存。';

  @override
  String get transcriptEditorDiscardConfirm => '放弃';

  @override
  String transcriptEditorLineLabel(int index) {
    return '第 $index 行';
  }

  @override
  String get transcriptEditorFieldStart => '开始（秒）';

  @override
  String get transcriptEditorFieldDuration => '时长（秒）';

  @override
  String get playerMoreDownloadTranscript => '下载字幕稿…';

  @override
  String get playerMoreMediaSection => '媒体';

  @override
  String get playerMoreEditDetails => '编辑详情';

  @override
  String get playerMoreExportLoopClip => '将循环导出为片段…';

  @override
  String get playerMoreExportLoopClipSuccess => '循环片段已导出';

  @override
  String get playerMoreExportLoopClipFailed => '无法导出循环片段';

  @override
  String get playerMoreExportLoopClipFfmpegMissing => '此设备上没有可用的 FFmpeg';

  @override
  String get playerMoreKeyboardShortcuts => '键盘快捷键';

  @override
  String get subtitlesPanelTitle => '字幕与显示';

  @override
  String get subtitlesSectionSubtitles => '字幕';

  @override
  String get subtitlesSectionDisplay => '显示';

  @override
  String get transcriptTypefaceLabel => '字幕字体';

  @override
  String get transcriptTypefaceBook => '书本';

  @override
  String get transcriptTypefaceClean => '简洁';

  @override
  String get subtitlesHighlightSpokenWord => '高亮正在朗读的词';

  @override
  String get subtitlesHighlightSpokenWordHint => '朗读到哪个词，就在哪个词下画线。';

  @override
  String get subtitlesIpaUnderWords => '在词下显示音标';

  @override
  String get subtitlesIpaUnderWordsHint => '点按单词即可试听。';

  @override
  String get subtitlesNeedsWordTimingsMore => '请先添加逐词时间与音标（··· 更多）。';

  @override
  String get subtitlesNeedsWordTimingsBelow => '请先添加逐词时间与音标（见下方）。';

  @override
  String get subtitlesManageFromMore => '在 ··· 更多 中添加或替换字幕。';

  @override
  String get transcriptEnrichRunningOwned => '正在生成逐词时间与发音';

  @override
  String get transcriptEnrichRunningYoutube => '正在生成发音';

  @override
  String get playerDictateShort => '听写';

  @override
  String get playerDictateHintHover => '听写 · 先听，再把鼠标移到一行上偷看';

  @override
  String get playerDictateHintHold => '长按可显示';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已练习 $count 句',
      zero: '还没有练习过的句子',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return '正在循环第 $line 句';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return '正在循环第 $start–$end 句';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '$seconds 秒 · + 加一句，− 去一句';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return '录音中 · $elapsed 秒 / $total 秒';
  }

  @override
  String playerDockDictatingLine(int line) {
    return '正在听写第 $line 句';
  }

  @override
  String get playerDockDictateHover => '把鼠标移到一行上偷看';

  @override
  String get playerDockDictateHold => '长按可显示';

  @override
  String get playerRepeatOff => '重复：关';

  @override
  String get playerRepeatItem => '重复播放整个内容';

  @override
  String get playerRepeatLoop => '重复播放回声片段';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return '第 $number 遍';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 遍',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => '还没有评分 · 点击评分';

  @override
  String get takeNotScoredTap => '还没有评分 · 轻点评分';

  @override
  String get takesMarginTitleClick => '你的录音 · 点击播放';

  @override
  String get takesMarginTitleTap => '你的录音 · 轻点播放';

  @override
  String get takesPitchOnLoop => '在循环上显示音高曲线';

  @override
  String lookupInThisAudio(String time) {
    return '本音频 · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return '本视频 · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return '第 $number 遍 · 评估';
  }

  @override
  String get settingsSectionNetwork => '网络';

  @override
  String get settingsSectionNetworkHint => '代理与 VPN 路由';

  @override
  String get settingsNetworkProxyModeTitle => '代理模式';

  @override
  String get settingsNetworkProxyModeSystem => '系统';

  @override
  String get settingsNetworkProxyModeManual => '手动';

  @override
  String get settingsNetworkProxyModeDirect => '直连';

  @override
  String get settingsNetworkProxyModeHint =>
      '“系统”跟随操作系统代理（Clash、sing-box 等）；“手动”使用下方地址；“直连”不使用任何代理。';

  @override
  String get settingsNetworkProxyUrlLabel => '代理地址';

  @override
  String get settingsNetworkProxyUrlHint => '127.0.0.1:7890 或 http://主机:端口';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      '请输入 host:port 形式的 HTTP 代理，暂不支持 SOCKS 代理。';

  @override
  String get settingsNetworkProxySave => '保存代理';

  @override
  String get settingsNetworkProxySaved => '代理设置已保存。';

  @override
  String get settingsNetworkEffectiveTitle => '当前生效的代理';

  @override
  String get settingsNetworkEffectiveDirect => '直连（无代理）';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint（$source）';
  }

  @override
  String get settingsNetworkTestButton => '测试连接';

  @override
  String get settingsNetworkTestRunning => '正在测试…';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label：可访问，耗时 $ms 毫秒，路由 $route';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label：失败，路由 $route（$error）';
  }

  @override
  String get playerDictationVoiceMode => '语音复述';

  @override
  String get playerDictationTextMode => '文字输入';

  @override
  String get playerDictationVoiceHint => '仔细聆听并用语音复述。准备好后点录音。';

  @override
  String get playerDictationVoiceHintHotkey => '仔细聆听并用语音复述。准备好后点录音或按 R。';

  @override
  String get playerDictationTextPlaceholder => '输入你听到的内容…';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '已输入 $typed / 约 $total 词';
  }

  @override
  String get playerDictationCheckAnswer => '核对答案';

  @override
  String get playerDictationCheckingVoice => '正在识别语音…';

  @override
  String get playerDictationTryAgain => '再试一次';

  @override
  String get playerDictationNextLine => '下一句';

  @override
  String get playerDictationRetryTranscription => '重试识别';

  @override
  String get playerDictationLegendCorrect => '正确';

  @override
  String get playerDictationLegendMissed => '遗漏';

  @override
  String get playerDictationLegendExtra => '多余';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count 个正确';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count 个遗漏';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count 个多余';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return '历史听写记录（$count）';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '$accuracy% 正确率';
  }

  @override
  String get playerDictationRecordAgain => '重新录音';

  @override
  String get playerDictationRecordRetelling => '录音复述';

  @override
  String get playerDictationRecordRetellingHotkey => '录音复述 (R)';

  @override
  String get playerDictationHeaderListen => '听写 — 聆听并复述';

  @override
  String get playerDictationHeaderChecked => '听写 — 已核对';

  @override
  String get playerDictationNoSpeechDetected => '未检测到语音';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft（随口练）由 Enjoy Cloud 原生驱动，无需配置自定义密钥。';

  @override
  String craftEchoToday(int count) {
    return '连刷今日 $count 句';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return '今日连刷 $current / $total';
  }

  @override
  String get craftDailyEchoNext => '下一句';

  @override
  String get craftVariantNatural => '自然';

  @override
  String get craftVariantConcise => '简洁';

  @override
  String get craftVariantFormal => '正式';

  @override
  String get craftUpgradeDiffLabel => '润色对比';

  @override
  String craftChunkSaved(String phrase) {
    return '已收藏「$phrase」到生词本';
  }

  @override
  String get craftChunkSaveHint => '轻点词块即可收藏';

  @override
  String get craftInputPlaceholder => '输入想说的话，或点击紫麦直接说…';

  @override
  String get craftLongTextHint => '长文本将先进入草稿确认，可保存到音频库跟读或提炼重点卡片。';

  @override
  String get craftEmptyTitle => '把此时想说的话，变成脱口而出的地道表达';

  @override
  String get craftEmptyChip1 => '这个排期太紧了，我们往后推两天吧';

  @override
  String get craftEmptyChip2 => '谢谢你这么快帮忙排查，真的帮大忙了';

  @override
  String get craftEmptyChip3 => '方便喝杯咖啡顺便对五分钟进度吗？';

  @override
  String get craftStreamingTranscribing => '正在识别语音…';

  @override
  String get craftStreamingRewriting => '正在生成地道表达…';

  @override
  String get craftStreamingSynthesizing => '正在合成音频…';

  @override
  String get craftEntryDeletedUndo => '已删除记录';

  @override
  String get craftUndoAction => '撤销';

  @override
  String get craftEditSourceTitle => '编辑原句并重新润色';

  @override
  String get craftVoicePickerTitle => '选择发音人';

  @override
  String get craftVoiceProLocked => 'Enjoy Pro 专属高清音色';

  @override
  String get craftMiniEchoTooltip => '原地跟读评测';

  @override
  String get craftTodayLabel => '今天';

  @override
  String get craftYesterdayLabel => '昨天';

  @override
  String get craftSendAction => '发送';

  @override
  String get craftDeleteAction => '删除';

  @override
  String get craftIpaToggleTooltip => '显示音标';

  @override
  String get craftLanguageAndVoiceTitle => '目标语言与发音人';

  @override
  String get craftHoldToTalk => '按住 说话';

  @override
  String get craftReleaseToSend => '松开 立即生成地道表达';

  @override
  String get craftSlideUpToCancel => '上滑取消';

  @override
  String get craftReleaseToCancel => '松开手指，取消发送';

  @override
  String get craftVoiceHoldHint => '按住说话，松开发送';

  @override
  String get craftClickToSpeak => '点击说话';

  @override
  String get craftOpenTextComposer => '打字或粘贴长文';

  @override
  String get craftComposerTitle => '随口记一句';

  @override
  String get craftComposerShortHint => '短句模式 · 存入随口练（自然 / 简洁 / 正式）；长文本将存入资料库';

  @override
  String get craftComposerExpand => '长文展开';

  @override
  String craftNotesToggleLabel(int count) {
    return '表达要点 · $count 个词块';
  }

  @override
  String get craftSaveChunkAction => '收藏';

  @override
  String get craftChunkSavedAction => '已收';

  @override
  String get craftSaveAllChunksAction => '收藏全部词块到生词本';

  @override
  String get craftCopyExpressionAction => '复制当前表达';

  @override
  String get craftMoreActionsTooltip => '更多操作';

  @override
  String get craftFullReportAction => '完整报告';

  @override
  String get craftTapRecordHint => '点紫圆跟读';

  @override
  String get craftRecordingLabel => '正在录音…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count 句';
  }

  @override
  String get craftShortAccuracy => '准确';

  @override
  String get craftShortCompleteness => '完整';

  @override
  String get craftShortFluency => '流利';

  @override
  String get craftShortProsody => '韵律';

  @override
  String get craftSaveToLibraryAction => '存入资料库';

  @override
  String get craftSaveToLibrarySuccess => '已保存到资料库。';

  @override
  String get craftSaveToLibraryFailed => '无法将音频存入资料库。';

  @override
  String get craftDownloadAudioAction => '下载音频';

  @override
  String get craftDownloadAudioSuccess => '音频已下载。';

  @override
  String get craftDownloadAudioFailed => '无法下载音频。';

  @override
  String get settingsLanguageSyncDialogTitle => '同步更新语言设置？';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return '显示语言应与母语或学习语言保持一致。将显示语言切换为$displayLanguage时，会同步将母语修改为$nativeLanguage。';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return '显示语言应与母语或学习语言保持一致。将母语修改为$nativeLanguage时，会同步将显示语言切换为$displayLanguage。';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return '显示语言应与母语或学习语言保持一致。将学习语言修改为$learningLanguage时，会同步将显示语言切换为$displayLanguage。';
  }

  @override
  String get settingsLanguageSyncConfirmAction => '确认更新';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count 积分/天';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count 积分/天（免费版的 $multiplier 倍）';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => '管理账单';

  @override
  String subscriptionManageInStore(String store) {
    return '前往 $store 管理';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return '通过 $store 计费。请在 $store 中管理、变更或取消订阅。';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return '请输入 $min 到 $max 个月';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '额外赠送 $percent%';
  }

  @override
  String get subscriptionRestorePurchases => '恢复购买';

  @override
  String get subscriptionRestorePurchasesSuccess => '已恢复购买记录。';

  @override
  String get subscriptionRestorePurchasesEmpty => '未找到可恢复的购买记录。';

  @override
  String get subscriptionManageSubscription => '管理订阅';

  @override
  String get subscriptionPrivacyPolicy => '隐私政策';

  @override
  String get subscriptionTermsOfUse => '使用条款';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      '订阅将自动续费，除非在当前周期结束前至少 24 小时取消。你可以随时在商店账户设置中管理或取消订阅。';

  @override
  String get subscriptionStoreConflictStripeActive =>
      '你当前已有外部计费的订阅。请先管理或取消该订阅，再通过应用商店订阅。';

  @override
  String get subscriptionStorePurchaseSuccess => '订阅已更新。';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '已添加 $credits 永久积分。';
  }

  @override
  String get creditsPackageTierStarter => '入门包';

  @override
  String get creditsPackageTierStandard => '标准包';

  @override
  String get creditsPackageTierPro => '专业包';

  @override
  String get authDeleteAccount => '删除账号';

  @override
  String get authDeleteAccountHint => '永久删除您的账号及云端数据';

  @override
  String get authDeleteAccountConfirmTitle => '删除账号？';

  @override
  String get authDeleteAccountConfirmMessage => '您的账号及云端数据将被永久删除，此操作无法撤销。';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      '删除账号不会自动取消 App Store 订阅。请在 Apple 账户设置中取消订阅，以免继续扣费。';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      '删除账号不会自动取消 Google Play 订阅。请在 Google Play 订阅设置中取消订阅，以免继续扣费。';

  @override
  String get authDeleteAccountManageAppleSubscription => '管理 App Store 订阅';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      '管理 Google Play 订阅';

  @override
  String get authDeleteAccountConfirmAction => '永久删除';

  @override
  String get authDeleteAccountSuccess => '账号已删除';

  @override
  String get authDeleteAccountFailed => '无法删除账号，请重试。';

  @override
  String get authDeleteAccountRateLimited => '操作过于频繁，请稍后再试。';

  @override
  String get authDeleteAccountSessionExpired => '登录状态已过期，请重新登录。';

  @override
  String get authDeleteAccountSubscriptionLinkFailed => '无法打开订阅管理设置。';

  @override
  String get subtitlesImportPreviewTitle => '预览双语字幕';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条',
      one: '1 条',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => '拆分为学习主轨 + 译文副轨';

  @override
  String get subtitlesImportSplitModeSingle => '保留为单轨';

  @override
  String get subtitlesImportPrimaryLanguageLabel => '学习主轨语言';

  @override
  String get subtitlesImportSecondaryLanguageLabel => '译文副轨语言';

  @override
  String get subtitlesImportSwapTracks => '交换主副轨';

  @override
  String get subtitlesImportPreviewPrimaryLabel => '学习';

  @override
  String get subtitlesImportPreviewTranslationLabel => '译文';

  @override
  String get subtitlesImportSameLanguageError => '请为学习主轨和译文副轨选择不同的语言。';

  @override
  String get subtitlesImportPreviewHint => '译文行会放到独立的副轨中，跟读评分与听写仅比对学习主轨。';

  @override
  String get asrPreflightTitle => '生成 AI 字幕？';

  @override
  String asrPreflightBody(String eta, int credits) {
    return '预计耗时：$eta · 预计消耗：$credits Credits。将使用云端转写额度。';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return '为 $minutes 分钟音频生成字幕可能需要数分钟（预计 $eta），预计消耗约 $credits Credits。是否继续？';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已检测到 $count 条本地字幕并自动导入，无需启动 AI 转写。',
      one: '已检测到 1 条本地字幕并自动导入，无需启动 AI 转写。',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '约 $seconds 秒';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '约 $minutes 分钟';
  }

  @override
  String get importFailureTitle => '导入未能完成';

  @override
  String get importFailureChooseSubtitle => '手动选择字幕';

  @override
  String get importFailureTrySample => '先练样片';

  @override
  String importBatchProgress(int current, int total) {
    return '正在导入第 $current/$total 个…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已导入 $count 个文件',
      one: '已导入 1 个文件',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return '已导入 $succeeded/$total 个，$failed 个失败。';
  }

  @override
  String get homeSampleLaunchFailed => '无法打开入门样片。';

  @override
  String get homeEntrySampleTitle => '跟入门样片学一句';

  @override
  String get homeEntrySampleHint => '3 句精选高频日常表达，60 秒内完成第一次开口。';

  @override
  String get homeEntryCraftTitle => '有句话想用英语说';

  @override
  String get homeEntryCraftHint => '直接进入 Craft 随口练，无需准备任何视频或音频素材。';

  @override
  String get homeEntryOwnMediaTitle => '导入自己的视频/音频';

  @override
  String get homeEntryOwnMediaHint => '选择本地文件或 YouTube 链接，配好字幕即可开始跟读。';

  @override
  String get craftFromPlayerLabel => '来自播放器';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return '来自播放器 · 第 $lineNumber 句';
  }

  @override
  String get craftBackToPlayer => '返回播放器';

  @override
  String get craftUseBorrowedLine => '使用这一句';

  @override
  String get playerMoreCraftCurrentLine => '在 Craft 中练习此句';

  @override
  String get todayFiveOverline => '今日 5 分钟';

  @override
  String get todayFiveTitle => '每日轻量化开口练习';

  @override
  String get todayFiveStartAction => '开始今日 5 分钟';

  @override
  String todayFiveLineCount(int count) {
    return '$count 句';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '昨天 $count 句';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '待巩固 $count 句';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '新表达 $count 句';
  }

  @override
  String todayFiveMixSample(int count) {
    return '样片 $count 句';
  }

  @override
  String get todayFiveSampleFallbackHint => '暂无练习记录，先用 3 句精选日常样片开始开口。';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => '昨天表达';

  @override
  String get todayFiveSlotStruggle => '上次卡壳';

  @override
  String get todayFiveSlotFresh => '新表达';

  @override
  String get todayFiveSlotSample => '入门样片';

  @override
  String get todayFiveListenOnlyToggle => '仅听模式';

  @override
  String get todayFiveListenOnlyHint => '不便开口时可先听一遍，然后标记完成。';

  @override
  String get todayFiveSpeakingHint => '大声跟读 1 到 2 遍后进入下一句。';

  @override
  String todayFivePreviousScore(int score) {
    return '上次得分：$score';
  }

  @override
  String get todayFiveOpenSample => '打开样片';

  @override
  String get todayFiveOpenInCraft => '在 Craft 中打开';

  @override
  String get todayFiveOpenInPlayer => '在播放器中打开';

  @override
  String get todayFiveSkipAction => '跳过';

  @override
  String get todayFiveMarkDoneAction => '完成 · 下一句';

  @override
  String get todayFiveMarkListenedAction => '已听 · 下一句';

  @override
  String get todayFiveSummaryTitle => '今日 5 分钟已完成';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return '用时 $elapsed，明天继续保持。';
  }

  @override
  String get todayFiveSummaryPracticed => '已开口';

  @override
  String get todayFiveSummaryListened => '仅听';

  @override
  String get todayFiveSummarySkipped => '跳过';

  @override
  String get todayFiveSummaryDoneAction => '返回首页';

  @override
  String get highlightsToggleLabel => '精选';

  @override
  String get highlightsTitle => '精选';

  @override
  String highlightsBatchCounter(int current, int total) {
    return '$current / $total';
  }

  @override
  String get highlightsNextBatch => '换一批';

  @override
  String get highlightsBackToTranscript => '字幕';

  @override
  String get highlightsLoading => '正在挑选精选表达…';

  @override
  String get highlightsEmpty => '这段字幕暂无精选表达。';

  @override
  String get highlightsErrorTitle => '暂时无法加载精选';

  @override
  String get highlightsErrorHint => '请稍后再试。';

  @override
  String get highlightsSignInHint => '登录后即可查看字幕精选。';

  @override
  String get highlightsSelectTooltip => '选中以保存片段';

  @override
  String clipSelectedCount(int count) {
    return '已选 $count 句';
  }

  @override
  String get clipClearSelection => '清除';

  @override
  String get clipSaveAction => '保存片段';

  @override
  String get clipSaving => '保存中…';

  @override
  String get clipSavedSuccess => '已保存片段到媒体库。';

  @override
  String get clipSaveFailed => '保存片段失败，请重试。';

  @override
  String get clipSaveFfmpegMissing => '当前设备音频工具不可用。';

  @override
  String get clipSaveSourceUnavailable => '仅支持从本地或云端媒体库文件保存片段。';

  @override
  String get clipSaveSignInRequired => '登录后即可保存片段到媒体库。';

  @override
  String get remixAction => '换我来说';

  @override
  String get remixSheetTitle => '换我来说';

  @override
  String get remixInputHint => '用你自己的话表达或改写这个意思…';

  @override
  String get remixSubmitAction => '改写';

  @override
  String get remixStreaming => '润色中…';

  @override
  String get remixVariantNatural => '自然';

  @override
  String get remixVariantConcise => '简洁';

  @override
  String get remixVariantFormal => '正式';

  @override
  String get remixPlayAudio => '播放';

  @override
  String get remixStopAudio => '停止';

  @override
  String get remixSignInRequired => '登录后即可使用「换我来说」。';

  @override
  String get remixFailed => '生成改写失败，请重试。';

  @override
  String get remixAudioUnavailable => '音频暂不可用。';

  @override
  String get todayFiveBlindRecallPromptHint => '先凭记忆说出来，再翻开核对。';

  @override
  String get todayFiveBlindRecallHiddenLabel => '目标表达已隐藏';

  @override
  String get todayFiveBlindRecallHintAction => '提示';

  @override
  String todayFiveBlindRecallChunkHint(String chunk) {
    return '常用语块：$chunk';
  }

  @override
  String get todayFiveBlindRecallPeekAction => '看答案';

  @override
  String get todayFiveBlindRecallRecordAction => '录音';

  @override
  String get todayFiveBlindRecallStopRevealAction => '停止并显示';

  @override
  String get todayFiveBlindRecallPlayTakeAction => '回听录音';

  @override
  String get todayFiveBlindRecallStopTakeAction => '停止回听';

  @override
  String get todayFiveBlindRecallRetryAction => '再试一次';

  @override
  String get todayFiveBlindRecallRememberedAction => '记住了';

  @override
  String get todayFiveBlindRecallMicUnavailable => '麦克风不可用，可直接查看答案或切换为仅听模式。';

  @override
  String get speechDnaTitle => '发音体检';

  @override
  String get speechDnaOverline => '发音练习';

  @override
  String get speechDnaEntryTitle => '发音体检';

  @override
  String get speechDnaEntrySubtitle => '一次专注打磨一个音素';

  @override
  String get speechDnaHomeReadyTitle => '本周重点音已就绪';

  @override
  String get speechDnaHomeContinueTitle => '继续发音体检';

  @override
  String speechDnaHomeTargetHint(String phoneme) {
    return '重点音素 $phoneme';
  }

  @override
  String get speechDnaHomeOpenAction => '打开体检';

  @override
  String get speechDnaInsufficientTitle => '正在积累发音样本';

  @override
  String get speechDnaInsufficientBody => '继续练习几句跟读，样本充足后将自动解锁发音体检。';

  @override
  String speechDnaInsufficientProgress(int current, int required) {
    return '已完成 $current / $required 个样本';
  }

  @override
  String get speechDnaInsufficientBack => '继续练习';

  @override
  String get speechDnaFocusOverline => '当前重点';

  @override
  String speechDnaFocusSamples(int count) {
    return '$count 个样本';
  }

  @override
  String speechDnaEwmaScore(String score) {
    return '均分 $score';
  }

  @override
  String get speechDnaWeakWordsHeading => '需加强的单词';

  @override
  String get speechDnaStartRoundAction => '开始体检';

  @override
  String get speechDnaNewRoundAction => '开始新一轮体检';

  @override
  String get speechDnaDrillsHeading => '针对性练习';

  @override
  String speechDnaDrillProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String speechDnaDrillNumber(int number) {
    return '练习 $number';
  }

  @override
  String get speechDnaDrillMarkDone => '标记完成';

  @override
  String get speechDnaDrillDone => '已完成';

  @override
  String get speechDnaRetestHeading => '新句复测';

  @override
  String get speechDnaRetestHint => '朗读这句全新例句，感受当前发音变化。';

  @override
  String get speechDnaRetestScoreLabel => '分数（可选）';

  @override
  String get speechDnaRetestScoreHint => '0–100';

  @override
  String get speechDnaRetestFinishAction => '完成体检';

  @override
  String get speechDnaRoundCompletedLabel => '已完成';

  @override
  String get speechDnaSaveToCraftAction => '保存到 Craft';

  @override
  String get speechDnaSavedToCraft => '已保存到 Craft';

  @override
  String get speechDnaOpenCraftAction => '打开 Craft';

  @override
  String get speechDnaSaveToCraftFailed => '无法保存到 Craft，请重试。';

  @override
  String get speechDnaHistoryHeading => '前后对比';

  @override
  String get speechDnaHistoryEmpty => '完成后的发音体检记录会显示在这里。';

  @override
  String get speechDnaBeforeLabel => '练习前';

  @override
  String get speechDnaAfterLabel => '练习后';

  @override
  String get speechDnaPlayAudioTooltip => '播放录音';

  @override
  String get speechDnaPauseAudioTooltip => '暂停录音';

  @override
  String get speechDnaAudioError => '音频不可用';

  @override
  String get speechDnaActionFailed => '更新体检失败，请重试。';

  @override
  String get speechDnaLoadFailed => '无法加载发音体检。';

  @override
  String get craftCapturePause => '暂停';

  @override
  String get craftCaptureResume => '继续';

  @override
  String get craftSlideLeftToLock => '左滑锁定';

  @override
  String get craftReleaseToLock => '松开继续录音';

  @override
  String craftLiveAsrCreditsEstimate(String credits) {
    return '约 $credits 额度';
  }

  @override
  String get craftVoiceExtendLimitHint => '升级套餐可支持最长 10 分钟口述。';

  @override
  String get craftReviewBeforeTranslatingToggle => '翻译前先确认';

  @override
  String get craftDraftReviewTitle => '生成前确认';

  @override
  String get craftDraftReviewShortDescription => '在翻译和合成前确认文字，并可补充语境或语气。';

  @override
  String get craftDraftReviewLongDescription =>
      '这段内容超过单张短卡片长度。可翻译保存到音频库跟读，或提炼 3–5 张重点卡片。';

  @override
  String get craftDraftCleanedLabel => '整理后文稿';

  @override
  String get craftDraftRawToggle => '查看原始转写';

  @override
  String get craftDraftUseRaw => '使用原始转写';

  @override
  String get craftContextNoteLabel => '语境 / 语气（可选）';

  @override
  String get craftContextNotePlaceholder => '例如：Slack 上发给主管，语气礼貌简短';

  @override
  String get craftContextChipCasual => '轻松口语';

  @override
  String get craftContextChipWorkplace => '职场沟通';

  @override
  String get craftContextChipPolite => '礼貌委婉';

  @override
  String get craftContextChipInterview => '面试表达';

  @override
  String get craftContextChipPresentation => '演讲汇报';

  @override
  String get craftAdjustChipPolite => '更礼貌';

  @override
  String get craftAdjustChipCasual => '更随意';

  @override
  String get craftAdjustChipConcise => '更简洁';

  @override
  String craftEstimateCardCredits(int credits) {
    return '预计 $credits 额度';
  }

  @override
  String craftEstimateLibraryCredits(int credits) {
    return '音频库跟读：约 $credits 额度';
  }

  @override
  String craftEstimateExtractCredits(int credits) {
    return '提炼卡片：约 $credits 额度';
  }

  @override
  String get craftDraftConfirmCraftCta => '确认并生成';

  @override
  String get craftDraftTranslateToLibraryCta => '翻译并保存到音频库';

  @override
  String get craftDraftExtractCardsCta => '提炼重点卡片 (3–5)';

  @override
  String get craftReRewriteWaiverBadge => '5 分钟内首次调整免费';

  @override
  String get craftRewriting => '重新生成中…';

  @override
  String get craftSaveAndRewrite => '重新生成';

  @override
  String get craftPreparingDraftStatus => '正在整理草稿…';

  @override
  String get craftTranslatingLongText => '正在翻译长文本…';

  @override
  String get craftSynthesizingLongAudio => '正在为音频库合成语音…';

  @override
  String craftExtractedCardsSuccess(int count) {
    return '已从草稿提炼 $count 张卡片。';
  }

  @override
  String craftLongPassageTooLongHint(int max) {
    return '长文本超过 $max 字上限，请精简后再继续。';
  }

  @override
  String get craftComposerDictationFailed => '语音听写失败，请重试。';

  @override
  String get craftUploadingLongAudio => '正在上传录音…';

  @override
  String get craftTranscribingLongAudio => '正在转录长录音…';

  @override
  String get craftLongAudioUploadFailed => '上传或转录失败，无需重录，可直接重试。';

  @override
  String get craftRetryUpload => '重试上传';

  @override
  String get craftDiscardUpload => '丢弃';
}

/// The translations for Chinese, as used in China (`zh_CN`).
class AppLocalizationsZhCn extends AppLocalizationsZh {
  AppLocalizationsZhCn() : super('zh_CN');

  @override
  String get appTitle => 'Enjoy 播放器';

  @override
  String get libraryTitle => '资料库';

  @override
  String get librarySourceLocal => '本地';

  @override
  String get librarySourceCloud => '云端';

  @override
  String get homeTitle => '首页';

  @override
  String get homeRecentMedia => '最近媒体';

  @override
  String get homeGreetingMorning => '早上好';

  @override
  String get homeGreetingAfternoon => '下午好';

  @override
  String get homeGreetingEvening => '晚上好';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting，$name';
  }

  @override
  String get homeEmptyTitle => '暂无最近媒体';

  @override
  String get homeContinuePracticing => '继续练习';

  @override
  String homeContinueOpenSemantics(String title) {
    return '继续练习，$title';
  }

  @override
  String get homeEmptyHint => '导入媒体或将文件拖放到此处开始。';

  @override
  String get libraryTabAudio => '音频';

  @override
  String get libraryTabVideo => '视频';

  @override
  String get libraryEmptyAudioTitle => '未找到任何音频';

  @override
  String get libraryEmptyAudioHint => '资料库中暂无音频。';

  @override
  String get libraryEmptyVideoTitle => '未找到任何视频';

  @override
  String get libraryEmptyVideoHint => '资料库中暂无视频。';

  @override
  String get librarySearchNoMatchesTitle => '没有匹配结果';

  @override
  String get librarySearchNoMatchesHint => '没有符合条件的内容。';

  @override
  String get librarySearchHint => '搜索媒体库';

  @override
  String get librarySearchClear => '清除搜索';

  @override
  String get libraryDeleteFailed => '无法删除该项目，请重试。';

  @override
  String get transcriptAccessibilityTranscriptList => '字幕';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time。$snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => '当前播放行。';

  @override
  String get transcriptAccessibilityEchoRegion => '跟读练习区域。';

  @override
  String get transcriptAccessibilityEchoCurrentLine => '当前跟读行。';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条录音',
      one: '1 条录音',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => '字幕暂不可用';

  @override
  String get transcriptErrorFriendlyHint => '请选择其他字幕轨道或导入字幕文件。';

  @override
  String get transcriptErrorYoutubeHint =>
      '暂时无法加载该视频的字幕，请检查网络连接后重试（部分视频可能未提供字幕）。';

  @override
  String get transcriptFetchingSubtitles => '正在获取字幕…';

  @override
  String get asrStatusExtracting => '正在提取音频…';

  @override
  String get asrStatusUploading => '正在上传音频…';

  @override
  String get asrLanguageTitle => '语音语言';

  @override
  String get asrLanguageAutoDetect => '自动检测语言';

  @override
  String get asrStatusRecognizing => '正在识别…';

  @override
  String get asrStatusPolling => '正在转写…';

  @override
  String get asrStatusSaving => '正在保存…';

  @override
  String get asrStatusSuccess => '字幕已就绪';

  @override
  String get asrStatusCancelled => '已取消';

  @override
  String get asrErrorGeneric => '生成字幕失败';

  @override
  String get asrErrorFfmpegUnavailable => '当前设备无法提取音频';

  @override
  String get asrErrorNoAudioTrack => '此文件没有可识别的音频';

  @override
  String get asrErrorExtractionFailed => '音频提取失败，请重试。';

  @override
  String get asrErrorFileTooLarge => '文件过大，无法生成字幕';

  @override
  String get asrErrorUnsupportedSource => '不支持此类来源';

  @override
  String get asrErrorUnsupportedMedia => '此音频格式不支持长音频转写';

  @override
  String get asrErrorProviderTimeout => '转写超时，请重试。';

  @override
  String get asrErrorProviderRetryable => '转写失败，请重试。';

  @override
  String get asrErrorByokMissing => '请先配置 AI 服务以生成字幕';

  @override
  String get asrErrorCreditsExhausted => 'Enjoy 积分已用完';

  @override
  String get asrErrorProviderAuth => '你的 AI 服务商拒绝了本次凭据。请前往 设置 → AI 服务 检查密钥。';

  @override
  String get asrErrorSessionExpired => '登录已过期，请重新登录。';

  @override
  String get asrErrorRateLimited => '请求过于频繁，请稍后再试。';

  @override
  String get asrErrorServiceUnavailable => '转写服务暂时不可用，请稍后再试。';

  @override
  String get asrErrorNetwork => '网络错误，请检查连接后重试。';

  @override
  String get asrErrorNoSpeech => '未检测到语音';

  @override
  String get asrLongMediaConfirmTitle => '这可能需要一些时间';

  @override
  String get asrLongMediaConfirmContinue => '继续';

  @override
  String get asrLongMediaConfirmCancel => '取消';

  @override
  String get actionImport => '导入';

  @override
  String get importFromFile => '从文件…';

  @override
  String get importFromYoutube => '从 YouTube 链接…';

  @override
  String get discoverTitle => '发现';

  @override
  String get discoverRecommendedHeading => '推荐频道';

  @override
  String get discoverSubscribeTitle => '订阅频道';

  @override
  String get discoverSubscribeHint => '粘贴 YouTube 频道链接或 @用户名';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => '订阅';

  @override
  String get discoverSubscribed => '已订阅频道';

  @override
  String get discoverSubscribeFailed => '无法订阅该频道。';

  @override
  String get discoverUnsubscribeAction => '取消订阅';

  @override
  String get discoverUnsubscribed => '已取消订阅';

  @override
  String get discoverAddedToLibrary => '已加入你的库';

  @override
  String get discoverAddFailed => '无法添加此视频。';

  @override
  String get discoverInLibrary => '已在库中';

  @override
  String get discoverFeedEmptyTitle => '暂无视频';

  @override
  String get discoverFeedEmptyHint => '订阅频道并刷新以加载最新上传。';

  @override
  String get discoverFeedErrorTitle => '无法加载动态';

  @override
  String get discoverFeedErrorHint => '请检查网络连接后重试。';

  @override
  String get discoverRetry => '重试';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    return '无法刷新 $count 个频道：$names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return '无法刷新 $name。';
  }

  @override
  String get discoverRecommendedLoadFailed => '无法加载推荐频道。';

  @override
  String get discoverSubscriptionsLoadFailed => '无法加载订阅。';

  @override
  String get discoverNoSubscriptionsHint => '订阅推荐频道，或粘贴频道链接。';

  @override
  String get discoverManageChannels => '管理频道';

  @override
  String get discoverFilterAll => '全部';

  @override
  String get discoverYourChannelsHeading => '你的频道';

  @override
  String get discoverRecommendedAllSubscribed => '你已订阅全部推荐频道。';

  @override
  String get youtubeImportTitle => '导入 YouTube 视频';

  @override
  String get youtubeImportHint => '粘贴 YouTube 链接或视频 ID';

  @override
  String get youtubeImportInvalid => '无法识别有效的 YouTube 视频 ID。';

  @override
  String get youtubeImporting => '正在添加视频…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTube 账号';

  @override
  String get youtubeOpenInBrowser => '在浏览器中打开';

  @override
  String get youtubeLoginClose => '关闭';

  @override
  String get youtubeLoginScreenTitle => 'YouTube 登录';

  @override
  String get youtubeLogout => '退出登录（清除 Cookie）';

  @override
  String get youtubeUnavailableOnDevice => '此设备无法播放 YouTube 视频。';

  @override
  String get youtubeUnavailableRuntimeMissing => '此设备缺少 YouTube 播放运行时。';

  @override
  String get youtubeUnavailableRuntimeInitFailed => 'YouTube 播放环境启动失败。';

  @override
  String get youtubeUnavailableCodecsMissing =>
      '此设备缺少 YouTube 视频解码器。请安装 GStreamer 插件（gst-plugins-good、gst-plugins-bad、gst-libav）后重启应用。';

  @override
  String get youtubeUnavailableDisabledByBuild => '此构建已停用 YouTube 播放。';

  @override
  String get youtubeTapToPlayHint => '点一下视频即可播放';

  @override
  String get youtubeVideoStallRelaunch =>
      '此 GPU 无法渲染 YouTube 视频。重启应用即可使用软件渲染恢复画面。';

  @override
  String get transportFullscreen => '全屏';

  @override
  String get transportExitFullscreen => '退出全屏';

  @override
  String get settingsTitle => '设置';

  @override
  String get importingMedia => '正在导入媒体…';

  @override
  String get importMediaFailed => '无法导入此文件。';

  @override
  String get importUnsupportedFileType => '不支持的文件类型，请选择音频或视频文件。';

  @override
  String get navMainLabel => '主导航';

  @override
  String get miniPlayerMediaVideo => '视频';

  @override
  String get miniPlayerMediaAudio => '音频';

  @override
  String get retry => '重试';

  @override
  String get settingsSectionAbout => '关于';

  @override
  String get settingsAboutSubtitle => 'Enjoy 播放器 — 本地字幕与跟读练习';

  @override
  String get settingsThemeDarkLocked => '跟随系统外观';

  @override
  String get play => '播放';

  @override
  String get pause => '暂停';

  @override
  String get previousLine => '上一句';

  @override
  String get nextLine => '下一句';

  @override
  String get replayLine => '重播本句';

  @override
  String get playerListenModeTitle => '聆听';

  @override
  String playerDockLinePosition(int line, int total) {
    return '第 $line / $total 句';
  }

  @override
  String get playerDockLooping => '· 循环中';

  @override
  String get playerTranscriptResizeHint => '拖动以调整字幕稿面板大小';

  @override
  String get noTranscript => '暂无字幕稿';

  @override
  String get transcriptEmptyOverline => '字幕';

  @override
  String get loading => '加载中…';

  @override
  String get error => '错误';

  @override
  String get playerOpenGenericError => '无法打开此项目。';

  @override
  String playbackRateTimes(String rate) {
    return '$rate 倍';
  }

  @override
  String get speed => '速度';

  @override
  String get volume => '音量';

  @override
  String get subtitles => '字幕';

  @override
  String get subtitlesPrimary => '主字幕';

  @override
  String get subtitlesTranslation => '翻译（可选）';

  @override
  String get subtitlesNone => '无';

  @override
  String get subtitlesNotSelected => '未选择';

  @override
  String get subtitlesDeleteTrack => '删除轨道';

  @override
  String get importSubtitleSuccess => '字幕已导入';

  @override
  String get noTranscriptHint => '可添加字幕文件、提取内嵌字幕，或用 AI 生成。';

  @override
  String get noTranscriptHintRemote => '云端字幕可用时会自动加载。可在 CC 菜单中刷新。';

  @override
  String get transcriptEmptyExtract => '提取';

  @override
  String get transcriptEmptyAddSubtitle => '添加字幕';

  @override
  String get transcriptEmptyGenerate => 'AI 字幕稿';

  @override
  String get subtitlesImportLanguageTitle => '字幕语言';

  @override
  String get subtitlesImportLanguageHint => 'BCP-47 代码（如 en、zh-TW）。未知请填 und。';

  @override
  String get subtitlesImportLanguageFieldLabel => '语言代码';

  @override
  String get subtitlesProviderOfficial => '官方';

  @override
  String get subtitlesProviderAuto => '自动';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => '用户';

  @override
  String get subtitlesAutoTranslate => '自动翻译';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return '译为 $language';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => '重新翻译此行';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      '主字幕已更改，自动翻译将根据新的主字幕重建。';

  @override
  String get subtitlesAutoTranslateLineFailed => '此行未能翻译';

  @override
  String get subtitlesAutoTranslatePendingLine => '翻译中…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut => '请登录后使用自动翻译。';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage => '母语与主字幕相同，无需自动翻译。';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary => '请先选择主字幕。';

  @override
  String get subtitlesAutoTranslateBlockedCredits => '积分不足，无法翻译。请查看订阅。';

  @override
  String get subtitlesExtractNoTracks =>
      '此文件无内嵌字幕轨道（仅含视频和音频）。若有单独的 .srt 或 .vtt 文件，请使用导入。';

  @override
  String subtitlesExtractedCount(int count) {
    return '已提取 $count 条字幕轨道。';
  }

  @override
  String get subtitlesRefreshDone => '已从云端更新字幕稿。';

  @override
  String get transcriptDownloadDialogTitle => '下载字幕稿';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip 字幕文件（.srt）';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT 字幕文件（.vtt）';

  @override
  String get transcriptDownloadEmpty => '还没有可下载的字幕稿。';

  @override
  String get transcriptDownloadSuccess => '字幕稿已下载。';

  @override
  String get transcriptDownloadError => '无法下载字幕稿。';

  @override
  String get subtitlesNoPlayableUri => '无法解析此项目的可播放文件。';

  @override
  String echoLoopCaptionLine(String range, String seconds) {
    return '循环 · 第 $range 句 · $seconds 秒';
  }

  @override
  String echoLoopCaptionLines(String range, String seconds) {
    return '循环 · 第 $range 句 · $seconds 秒';
  }

  @override
  String echoLoopCaptionRecording(int count) {
    return '录音 · 第 $count 遍';
  }

  @override
  String get shadowReadingHint => '跟读本段练习口语，录制你的声音并与参考音高对比。';

  @override
  String get pitchContourTitle => '音高曲线';

  @override
  String get pitchContourError => '无法分析本段的音高。';

  @override
  String get pitchContourWaveform => '波形';

  @override
  String get pitchContourReference => '原声音高';

  @override
  String get pitchContourUser => '你的音高';

  @override
  String get pitchContourAnalyzing => '正在分析音高…';

  @override
  String get shadowRecordingEmpty => '本段尚无录音。';

  @override
  String get shadowRecordingTake => '录音';

  @override
  String get shadowTakesEmptyPrefix => '这段还没有录音，按';

  @override
  String get shadowTakesEmptySuffix => '读一遍。';

  @override
  String get shadowRecordingPlay => '播放';

  @override
  String get shadowRecordingChooseTake => '切换录音';

  @override
  String get shadowRecordingDelete => '删除';

  @override
  String get shadowRecordingDeleteConfirmTitle => '删除此条录音？';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '将永久删除 $takeLabel，无法撤销。';
  }

  @override
  String get shadowRecordingRecord => '录音';

  @override
  String get shadowRecordingStop => '停止';

  @override
  String get shadowRecordingMicDenied => '需要麦克风权限才能录音。';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return '无法保存录音：$reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint => '选择 Enjoy AI 或自备 API 密钥。';

  @override
  String get settingsAiProvidersTileTitle => 'AI 提供商';

  @override
  String get settingsAiProvidersTileSubtitle => '默认使用 Enjoy AI，也可为各功能配置自己的密钥';

  @override
  String get settingsAiProvidersTitle => 'AI 提供商';

  @override
  String get settingsAiProvidersSubtitle => '配置 Enjoy Player 各 AI 功能的调用方式。';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API 密钥仅安全存储在本设备，不会同步到 Enjoy 云端。';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => '自备密钥';

  @override
  String get settingsAiProvidersModalityLlm => '语言模型';

  @override
  String get settingsAiProvidersModalityLlmHint => '对话、翻译、词典与语境翻译';

  @override
  String get settingsAiProvidersModalityAsr => '语音识别';

  @override
  String get settingsAiProvidersModalityAsrHint => '将音频转写为文字';

  @override
  String get settingsAiProvidersModalityTts => '文字转语音';

  @override
  String get settingsAiProvidersModalityTtsHint => '将文字合成为语音';

  @override
  String get settingsAiProvidersModalityAssessment => '发音评估';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      '使用 Azure Speech 为跟读录音打分';

  @override
  String get settingsAiProvidersLlmSpecLabel => '协议';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI 兼容';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'Anthropic 兼容';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google 兼容';

  @override
  String get settingsAiProvidersPresetsLabel => '预设';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'Base URL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'API 密钥';

  @override
  String get settingsAiProvidersApiKeyExistingHint => '留空则保留已保存的密钥';

  @override
  String get settingsAiProvidersShowApiKey => '显示 API 密钥';

  @override
  String get settingsAiProvidersHideApiKey => '隐藏 API 密钥';

  @override
  String get settingsAiProvidersModelLabel => '模型';

  @override
  String get settingsAiProvidersFetchModels => '获取模型列表';

  @override
  String get settingsAiProvidersFetchedModelsLabel => '已获取的模型';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      '无法获取模型列表，请检查 Base URL 和 API 密钥。';

  @override
  String get settingsAiProvidersFetchModelsEmpty => '此端点未返回任何模型。';

  @override
  String get settingsAiProvidersSave => '保存';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI 提供商设置已保存。';

  @override
  String get settingsAiProvidersRemoveByok => '移除 BYOK';

  @override
  String get settingsAiProvidersRemoveByokTitle => '移除 BYOK 凭据？';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      '将删除本设备上保存的 API 密钥，并将该功能恢复为 Enjoy AI。';

  @override
  String get settingsAiProvidersRemoveByokSuccess => 'BYOK 凭据已移除。';

  @override
  String get settingsAiProvidersCancel => '取消';

  @override
  String get settingsAiProvidersComingSoon => '此功能的 BYOK 配置即将推出。';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel => 'Azure 订阅密钥';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure 区域';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => '供应商';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'Whisper 模型';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTS 模型';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => '编辑密钥';

  @override
  String byokNotConfiguredMessage(String modality) {
    return '已为 $modality 选择 BYOK，但本设备未保存 API 密钥。';
  }

  @override
  String get byokNotConfiguredOpenSettings => '请打开 设置 → AI 提供商 添加密钥。';

  @override
  String get byokValidationApiKeyRequired => '需要 API 密钥。';

  @override
  String get byokValidationBaseUrlRequired => '需要 Base URL。';

  @override
  String get byokValidationBaseUrlInvalid => 'Base URL 必须是公网 HTTPS 地址。';

  @override
  String get byokValidationModelRequired => '需要填写模型。';

  @override
  String get byokValidationRegionRequired => '需要 Azure 区域。';

  @override
  String get byokValidationApiSpecRequired => '协议配置不完整。';

  @override
  String get byokValidationAzureKindRequired => '发音评估 BYOK 需要使用 Azure Speech。';

  @override
  String get settingsSectionRecording => '录音';

  @override
  String get settingsSectionRecordingHint => '跟读录音所使用的麦克风';

  @override
  String get transcriptKaraokeUnavailableRemoteHint => '卡拉 OK 高亮需要本地文件的逐词时间。';

  @override
  String get transcriptEnrichOwnedSubtitle => '使用本条目的音频，播放不受影响。';

  @override
  String get transcriptEnrichYoutubeSubtitle => '卡拉 OK 高亮仍不可用，不会下载视频。';

  @override
  String get transcriptEnrichCancel => '取消生成';

  @override
  String get transcriptEnrichRetry => '重新生成';

  @override
  String get transcriptEnrichFailed => '无法生成。点按重试。';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed / $total';
  }

  @override
  String get settingsRecordingMicTitle => '麦克风';

  @override
  String settingsRecordingMicAuto(String label) {
    return '自动 · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => '自动 · 系统默认';

  @override
  String get settingsRecordingMicAutoShort => '自动';

  @override
  String get settingsRecordingMicEmpty => '未检测到麦克风';

  @override
  String get settingsRecordingMicAutoOption => '自动（跳过虚拟麦克风）';

  @override
  String get settingsRecordingMicDialogTitle => '选择麦克风';

  @override
  String get shadowRecordingSilentWarning => '未检测到麦克风信号。请打开「设置 → 录音」选择其他麦克风。';

  @override
  String get shadowRecordingPlaybackFailed => '无法播放此条录音。';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '超出目标 +$seconds 秒';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '已录制 $elapsed 秒，目标 $target 秒';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed 秒 / $target 秒';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed 秒';
  }

  @override
  String get shadowRecordingFileNotFound => '未找到录音文件。';

  @override
  String get hotkeysTitle => '键盘快捷键';

  @override
  String get hotkeysHintFooter => '按 Shift+/（?）打开此列表。';

  @override
  String get hotkeysCustomizedBadge => '已自定义';

  @override
  String get hotkeysSectionKeyboard => '键盘快捷键';

  @override
  String get hotkeysResetAll => '重置全部快捷键';

  @override
  String get hotkeysResetAllConfirmTitle => '重置全部快捷键？';

  @override
  String get hotkeysResetAllConfirmMessage => '所有快捷键将恢复为默认绑定，自定义设置无法撤销。';

  @override
  String get hotkeysCaptureTitle => '按下新快捷键';

  @override
  String get hotkeysCaptureHint => '按下组合键。Esc 取消。';

  @override
  String get hotkeysConflictError => '该快捷键已被使用。';

  @override
  String get hotkeysScopeGlobal => '全局';

  @override
  String get hotkeysScopePlayer => '播放器';

  @override
  String get hotkeysScopeLibrary => '资料库';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => '弹窗';

  @override
  String get hotkeysDescHelp => '显示键盘快捷键';

  @override
  String get hotkeysDescSearch => '打开搜索';

  @override
  String get hotkeysDescSettings => '打开设置';

  @override
  String get hotkeysDescCraft => '打开 Craft';

  @override
  String get hotkeysDescTogglePlay => '播放 / 暂停';

  @override
  String get hotkeysDescToggleExpand => '切换播放器展开/收起';

  @override
  String get hotkeysDescToggleFullscreen => '切换全屏';

  @override
  String get hotkeysDescPrevLine => '播放上一句';

  @override
  String get hotkeysDescNextLine => '播放下一句';

  @override
  String get hotkeysDescReplayLine => '重播当前句';

  @override
  String get hotkeysDescToggleEchoMode => '切换回声模式';

  @override
  String get hotkeysDescToggleBlurPractice => '听写（隐藏文本）';

  @override
  String get hotkeysDescToggleRecording => '开始/停止录音';

  @override
  String get hotkeysDescToggleAssessment => '显示/隐藏发音评测';

  @override
  String get hotkeysDescTogglePitchContour => '显示/隐藏音高曲线';

  @override
  String get hotkeysDescPlayRecording => '播放/暂停录音';

  @override
  String get hotkeysDescSlowDown => '减慢播放速度';

  @override
  String get hotkeysDescSpeedUp => '加快播放速度';

  @override
  String get hotkeysDescExpandEchoBackward => '把上一行加入循环';

  @override
  String get hotkeysDescExpandEchoForward => '把下一行加入循环';

  @override
  String get hotkeysDescShrinkEchoBackward => '去掉循环的第一行';

  @override
  String get hotkeysDescShrinkEchoForward => '去掉循环的最后一行';

  @override
  String get hotkeysDescLibrarySearch => '聚焦搜索框';

  @override
  String get hotkeysDescCloseModal => '关闭浮层、退出全屏或取消录音';

  @override
  String get assessmentTitle => '发音评测';

  @override
  String get assessmentDescription => '为你的朗读提供详细评分。';

  @override
  String get assessmentRun => '运行发音评测';

  @override
  String get assessmentView => '查看发音评测';

  @override
  String get assessmentReassess => '重新评测';

  @override
  String get assessmentScoring => '打分中…';

  @override
  String get assessmentScoreAction => '评分';

  @override
  String get assessmentOverallScore => '总分';

  @override
  String get assessmentAccuracy => '准确度';

  @override
  String get assessmentCompleteness => '完整度';

  @override
  String get assessmentFluency => '流利度';

  @override
  String get assessmentProsody => '韵律';

  @override
  String get assessmentPronunciationAnalysis => '发音分析';

  @override
  String get assessmentSyllables => '音节';

  @override
  String get assessmentPhonemes => '音素';

  @override
  String get assessmentNoRecording => '录音文件缺失或为空。';

  @override
  String get assessmentNoResultSummary => '此条录音没有可用的详细评分。';

  @override
  String assessmentRunFailed(String reason) {
    return '无法运行评测：$reason';
  }

  @override
  String get assessmentErrorTypeOmission => '遗漏';

  @override
  String get assessmentErrorTypeInsertion => '插入';

  @override
  String get assessmentErrorTypeMispronunciation => '发音错误';

  @override
  String get assessmentErrorTypeUnexpectedBreak => '意外停顿';

  @override
  String get assessmentErrorTypeMissingBreak => '缺少停顿';

  @override
  String get assessmentErrorTypeMonotone => '单调';

  @override
  String get assessmentErrorTypeCorrect => '正确';

  @override
  String get assessmentErrorExplOmission => '预期应有此词但未检测到。';

  @override
  String get assessmentErrorExplInsertion => '检测到参考中不存在的额外词语。';

  @override
  String get assessmentErrorExplMispronunciation => '此词发音可能不正确。';

  @override
  String get assessmentErrorExplUnexpectedBreak => '在此词前检测到意外停顿。';

  @override
  String get assessmentErrorExplMissingBreak => '在此词前未检测到应有的停顿。';

  @override
  String get assessmentErrorExplMonotone => '音高变化低于预期。';

  @override
  String get assessmentErrorExplCorrect => '此词未发现问题。';

  @override
  String get assessmentEmptyReference => '参考文本为空。';

  @override
  String get assessmentInvalidStored => '无法读取已保存的评测数据。';

  @override
  String get authSignInTitle => '欢迎使用 Enjoy';

  @override
  String get authSignInSubtitle => '登录后同步资料库与学习进度，在任意设备继续学习。';

  @override
  String get authBrandHeadline => '先听原声，再听你自己。';

  @override
  String get authBrandBody => '逐句聆听，跟读每一句，听听你离原声有多近。';

  @override
  String get authContinueWithGoogle => '使用 Google 继续';

  @override
  String get authContinueWithApple => '使用 Apple 继续';

  @override
  String get authContinueWithEmail => '使用邮箱继续';

  @override
  String get authOtherSignInOptions => '其他登录方式';

  @override
  String get authOrDivider => '或';

  @override
  String get authEmailPrompt => '我们将向你的邮箱发送一次性验证码。';

  @override
  String get authEmailLabel => '邮箱';

  @override
  String get authEmailInvalid => '请输入有效的邮箱地址。';

  @override
  String get authSendOtp => '发送验证码';

  @override
  String get authOtpTitle => '输入验证码';

  @override
  String get authOtpInputSemantics => '一次性验证码';

  @override
  String get authVerifyOtp => '验证';

  @override
  String get authOtpResend => '重新发送';

  @override
  String authOtpResendIn(int seconds) {
    return '$seconds 秒后可重新发送';
  }

  @override
  String get authChangeEmail => '更换邮箱';

  @override
  String get authOtpResumeTitle => '继续登录';

  @override
  String authOtpResumeSubtitle(String email) {
    return '请输入发送至 $email 的验证码';
  }

  @override
  String get authOtpResumeAction => '继续验证';

  @override
  String get authWebSignInWaiting => '请在浏览器中完成登录…';

  @override
  String get authCancel => '取消';

  @override
  String get authSignedInSuccess => '登录成功';

  @override
  String get authSignOut => '退出登录';

  @override
  String get profileTitle => '个人资料';

  @override
  String get profileFieldName => '用户名';

  @override
  String get profileFieldEmail => '邮箱';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'Mixin ID';

  @override
  String get profileMixinNotLinked => '未绑定';

  @override
  String get profileEditTitle => '编辑资料';

  @override
  String get profileEditEntry => '编辑资料';

  @override
  String get profileEditEntryHint => '用户名、头像与账号标识';

  @override
  String get profileChangeAvatar => '更换头像';

  @override
  String get profileAvatarTooLarge => '头像不能超过 2 MB';

  @override
  String get profileAvatarUnsupportedType => '头像仅支持 JPEG、PNG 或 WebP';

  @override
  String get profileAvatarEmpty => '请选择要上传的图片';

  @override
  String get profileAvatarUploadFailed => '头像上传失败，请重试。';

  @override
  String get profileCopied => '已复制';

  @override
  String get profileFieldGoal => '每日目标（分钟）';

  @override
  String get profileFieldLearningLanguage => '学习语言';

  @override
  String get profileFieldNativeLanguage => '母语';

  @override
  String get profileFieldRequired => '必填';

  @override
  String get profileSave => '保存';

  @override
  String get profileSaveSuccess => '资料已保存';

  @override
  String get profileSubscriptionFree => '免费';

  @override
  String get profileSubscriptionPro => '专业版';

  @override
  String get profileStatTodayTitle => '今日';

  @override
  String get profileStatWeekTitle => '本周';

  @override
  String get profileStatMonthTitle => '本月';

  @override
  String get profileSectionPractice => '练习';

  @override
  String get profileCreditsUsageTile => '积分使用记录';

  @override
  String get profileCreditsUsageSubtitle => '查看 Enjoy AI Worker 上的积分消耗';

  @override
  String get profileSectionPreferences => '偏好设置';

  @override
  String get profileSectionPreferencesHint => '每日目标与语言设置';

  @override
  String get profileSignOutConfirmTitle => '退出登录？';

  @override
  String get profileSignOutConfirmMessage => '退出后需重新登录才能同步和使用 AI 功能。';

  @override
  String get profileSubscriptionTile => '订阅';

  @override
  String get profileSubscriptionSubtitle => '查看方案并升级至专业版';

  @override
  String get subscriptionTitle => '订阅';

  @override
  String get subscriptionErrorLoading => '无法加载订阅状态';

  @override
  String get subscriptionCurrentPlan => '当前方案';

  @override
  String get subscriptionActive => '有效';

  @override
  String get subscriptionInactive => '无效';

  @override
  String get subscriptionNeverExpires => '永不过期';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count 积分';
  }

  @override
  String get subscriptionTierFreeName => '免费';

  @override
  String get subscriptionTierFreeDescription => '适合轻度使用';

  @override
  String get subscriptionTierFreePrice => '免费';

  @override
  String get subscriptionTierLiteName => '轻量版';

  @override
  String get subscriptionTierLiteDescription => '适合每日学习者';

  @override
  String get subscriptionTierProName => '专业版';

  @override
  String get subscriptionTierProDescription => '适合认真学习者';

  @override
  String get subscriptionFeatureTranslation => '翻译';

  @override
  String get subscriptionFeatureSmartTranslation => '智能翻译';

  @override
  String get subscriptionFeatureDictionary => '词典查询';

  @override
  String get subscriptionFeatureAsr => '语音识别';

  @override
  String get subscriptionFeatureTts => '语音合成';

  @override
  String get subscriptionFeatureAssessment => '发音评估';

  @override
  String get subscriptionFeaturePaidFlashcards => '下载词汇闪卡';

  @override
  String get subscriptionFeaturePaidMoreComing => '更多功能即将推出';

  @override
  String get subscriptionUpgrade => '升级至专业版';

  @override
  String get subscriptionUpgradeShort => '升级';

  @override
  String get subscriptionExtend => '续订';

  @override
  String get subscriptionPurchaseDuration => '时长';

  @override
  String get subscriptionPurchaseOneMonth => '1 个月';

  @override
  String get subscriptionPurchaseOneSeason => '1 季';

  @override
  String get subscriptionPurchaseOneYear => '1 年';

  @override
  String get subscriptionPurchaseCustomDuration => '自定义';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => '月数';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => '请输入 1 到 12 个月';

  @override
  String get subscriptionPurchasePaymentMethod => '支付方式';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => '虚拟货币';

  @override
  String get subscriptionPaymentMethodCard => '银行卡';

  @override
  String get subscriptionPaymentMethodWechat => '微信';

  @override
  String get subscriptionPaymentMethodAlipay => '支付宝';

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
  String get subscriptionPaymentMethodAndMore => '更多';

  @override
  String get subscriptionTotalPriceLabel => '合计';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => '继续支付';

  @override
  String get subscriptionRedirectingToPayment => '正在跳转到支付页面…';

  @override
  String get subscriptionPaymentUrlMissing => '支付链接不可用';

  @override
  String get subscriptionPaymentLaunchFailed => '无法打开支付页面';

  @override
  String get subscriptionPurchaseFailed => '购买失败';

  @override
  String get subscriptionMobilePurchaseTitle => '移动端购买即将推出';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'iOS 和 Android 的应用内购买尚未开放。若您已在网页或桌面端购买 Pro，上方会显示您的状态。';

  @override
  String get subscriptionUpgradedToPro => '已升级为专业版，尽情享受吧！';

  @override
  String get subscriptionVerifyingUpgrade => '正在确认你的升级…';

  @override
  String get subscriptionVerifyTimeout => '暂时未能确认你的升级，我们会在后台继续检查。';

  @override
  String get creditsUsageTitle => '积分使用';

  @override
  String get creditsUsageStartDate => '开始日期';

  @override
  String get creditsUsageEndDate => '结束日期';

  @override
  String get creditsUsageServiceType => '服务';

  @override
  String get creditsUsageClearFilters => '清除筛选';

  @override
  String get creditsUsageError => '无法加载记录';

  @override
  String get creditsUsageErrorDescription => '请检查网络连接及设置中的 AI API 地址。';

  @override
  String get creditsUsageRetry => '重试';

  @override
  String get creditsUsageNoRecords => '暂无记录';

  @override
  String get creditsUsageNoRecordsWithFilters => '请尝试调整或清除筛选条件。';

  @override
  String get creditsUsageNoRecordsDescription => '登录后使用 AI 功能，记录会显示在此处。';

  @override
  String get creditsUsageTableDate => '日期';

  @override
  String get creditsUsageTableTime => '时间';

  @override
  String get creditsUsageTableService => '服务';

  @override
  String get creditsUsageTableTier => '档位';

  @override
  String get creditsUsageTableRequired => '需要';

  @override
  String get creditsUsageTableUsedBefore => '用前';

  @override
  String get creditsUsageTableUsedAfter => '用后';

  @override
  String get creditsUsageTableStatus => '状态';

  @override
  String get creditsUsageAllowed => '允许';

  @override
  String get creditsUsageDenied => '拒绝';

  @override
  String creditsUsagePageInfo(int page) {
    return '第 $page 页';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '共 $count 条';
  }

  @override
  String get creditsUsagePrevious => '上一页';

  @override
  String get creditsUsageNext => '下一页';

  @override
  String get creditsServiceTypeAll => '全部';

  @override
  String get creditsServiceTypeTts => '语音合成';

  @override
  String get creditsServiceTypeAsr => '语音识别';

  @override
  String get creditsServiceTypeTranslation => '翻译';

  @override
  String get creditsServiceTypeLlm => '大模型';

  @override
  String get creditsServiceTypeAssessment => '发音评估';

  @override
  String get settingsSectionSyncHint => '上传队列、离线状态与手动同步';

  @override
  String get settingsSectionAppearanceLanguageHint => '主题，以及界面、学习与母语语言';

  @override
  String get hotkeysSectionKeyboardHint => '查看并自定义快捷键';

  @override
  String get settingsSectionDeveloperHint => '诊断与内部工具';

  @override
  String get settingsSectionAboutHint => '版本、许可与链接';

  @override
  String get settingsSectionSync => '云端同步';

  @override
  String get syncSettingsTileTitle => '同步状态';

  @override
  String get syncSettingsTileSubtitleSignedOut => '登录后可同步资料库与录音';

  @override
  String get syncSettingsTileSubtitleUpToDate => '已是最新';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable 项等待中 · $failed 项失败';
  }

  @override
  String get syncScreenTitle => '同步状态';

  @override
  String get syncScreenLastSyncLabel => '上次成功同步';

  @override
  String get syncScreenLastSyncNever => '从未';

  @override
  String get syncScreenStatRetryable => '等待上传';

  @override
  String get syncScreenStatFailed => '永久失败';

  @override
  String get syncScreenSyncNow => '立即同步';

  @override
  String get syncScreenRetryFailed => '重试失败项';

  @override
  String get syncScreenRepullVocabulary => '全量重拉生词本';

  @override
  String get syncScreenSignedOutBody => '使用 Enjoy 账号登录，在设备间同步元数据。';

  @override
  String get syncScreenGoSignIn => '登录';

  @override
  String get cloudScreenTitle => '云端';

  @override
  String get cloudSignedOutBody => '登录后可浏览保存到 Enjoy 账号的媒体。';

  @override
  String get cloudAddedToLibrary => '已添加到本地资料库。';

  @override
  String get cloudRefreshTooltip => '刷新此标签页';

  @override
  String get cloudAddToLibraryTooltip => '添加到资料库';

  @override
  String get cloudEmptyAudioTitle => '暂无云端音频';

  @override
  String get cloudEmptyAudioSubtitle => '登录后保存的项目会显示在此处。';

  @override
  String get cloudEmptyVideoTitle => '暂无云端视频';

  @override
  String get cloudEmptyVideoSubtitle => '登录后保存的项目会显示在此处。';

  @override
  String get cloudSortLabel => '排序';

  @override
  String cloudSortValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get cloudSortNewestFirst => '从新到旧';

  @override
  String get cloudSortOldestFirst => '从旧到新';

  @override
  String get cloudSortTitleAsc => '标题 (A–Z)';

  @override
  String get cloudSortTitleDesc => '标题 (Z–A)';

  @override
  String get syncSnackSuccess => '同步已成功完成。';

  @override
  String syncSnackIssues(int synced, int failed) {
    return '同步结束：$synced 项成功，$failed 项失败。';
  }

  @override
  String get syncQueueDetails => '队列详情';

  @override
  String get syncQueueEmpty => '队列为空。';

  @override
  String get settingsApiBaseUrl => 'API 基础地址';

  @override
  String get settingsApiBaseUrlHint => '示例：https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => '保存 API 地址';

  @override
  String get settingsAiApiBaseUrl => 'AI API 基础地址';

  @override
  String get settingsAiApiBaseUrlHint => '示例：https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => '保存 AI API 地址';

  @override
  String get settingsAiApiBaseUrlUseDefault => '使用主 API 地址';

  @override
  String get settingsAiApiBaseUrlCleared => 'AI API 现已跟随主 API 地址。';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tier方案';
  }

  @override
  String get settingsAccountSignIn => '登录';

  @override
  String get errorNetwork => '网络错误';

  @override
  String get communityActivity => '社区动态';

  @override
  String get communityToday => '今日社区';

  @override
  String get homeRecordingsToday => '录音';

  @override
  String get homePracticeTime => '练习时长';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人正在学习',
      one: '$count 人正在学习',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => '暂无活跃用户';

  @override
  String get homeTodaysGoal => '今日目标';

  @override
  String get homeMinutes => '分钟';

  @override
  String get homeGoalCompleted => '目标完成！太棒了！';

  @override
  String get homeGoalAlmostThere => '快完成了！继续加油！';

  @override
  String get homeGoalHalfway => '已经完成一半！你可以的！';

  @override
  String get homeGoalGoodStart => '不错的开始！坚持练习！';

  @override
  String get homeGoalJustStarted => '刚刚开始！每一分钟都很重要！';

  @override
  String get homeGoalStartNow => '现在开始练习吧！';

  @override
  String get mediaLocateTitle => '定位媒体文件';

  @override
  String get mediaLocateBody => '此项目在其他设备上添加。请在本机选择同一文件，我们会通过安全指纹校验是否与资料库匹配。';

  @override
  String get mediaLocateChooseFile => '选择文件';

  @override
  String get mediaLocateHashMismatch => '该文件与此项目不匹配。请确认选择了正确文件。';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return '预期大小：$sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => '预期大小：未知';

  @override
  String get libraryDeleteMediaTitle => '从资料库删除？';

  @override
  String libraryDeleteMediaMessage(String title) {
    return '将从本机移除「$title」，此操作不可撤销。';
  }

  @override
  String get libraryDeleteMediaTooltip => '从资料库删除';

  @override
  String get libraryMediaDeleted => '已从资料库移除。';

  @override
  String get cloudSyncBadgeSynced => '已同步至云端';

  @override
  String get cloudSyncBadgePending => '等待同步';

  @override
  String get cloudSyncBadgeLocalOnly => '仅本机';

  @override
  String get settingsSectionDeveloper => '开发者';

  @override
  String get settingsAiPlaygroundTileTitle => 'AI 试验台';

  @override
  String get settingsAiPlaygroundTileSubtitle => '调用 ASR、聊天、翻译与词典 API';

  @override
  String get aiPlaygroundTitle => 'AI 试验台';

  @override
  String get aiPlaygroundIntro =>
      '使用已保存的基础地址与访问令牌调用 Enjoy API。Flutter 上尚未接入 TTS；登录后发音评测通过原生插件使用 Azure Speech。';

  @override
  String get aiPlaygroundActiveProviders => '当前提供商';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => '选择音频文件';

  @override
  String get aiPlaygroundTranscribe => '转写';

  @override
  String get aiPlaygroundChatSystem => '系统（可选）';

  @override
  String get aiPlaygroundChatUser => '用户消息';

  @override
  String get aiPlaygroundSendChat => '发送聊天';

  @override
  String get aiPlaygroundTranslateSource => '源语言';

  @override
  String get aiPlaygroundTranslateTarget => '目标语言';

  @override
  String get aiPlaygroundTranslateText => '待翻译文本';

  @override
  String get aiPlaygroundTranslate => '翻译';

  @override
  String get aiPlaygroundDictWord => '单词';

  @override
  String get aiPlaygroundDictSource => '源语言';

  @override
  String get aiPlaygroundDictTarget => '目标语言';

  @override
  String get aiPlaygroundDictLookup => '词典查询';

  @override
  String get aiPlaygroundAssessmentReference => '参考文本（你所说的内容）';

  @override
  String get aiPlaygroundAssessmentLanguage => '语言（如 en、en-US）';

  @override
  String get aiPlaygroundAssess => '运行发音评测';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      '本版本暂不提供 TTS（Azure Speech 集成进行中）。';

  @override
  String get aiPlaygroundOutput => '输出';

  @override
  String get aiPlaygroundClearOutput => '清空输出';

  @override
  String get aiPlaygroundSectionAsr => '语音识别';

  @override
  String get aiPlaygroundSectionChat => '聊天';

  @override
  String get aiPlaygroundSectionTranslation => '翻译';

  @override
  String get aiPlaygroundSectionDictionary => '词典';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / 评测';

  @override
  String get youtubePasteFromClipboard => '粘贴';

  @override
  String get settingsAuthLoadFailed => '无法刷新账户信息，请检查网络后重试。';

  @override
  String get settingsSectionAppearanceLanguage => '外观与语言';

  @override
  String get settingsAppearanceTheme => '主题';

  @override
  String get settingsAppearanceThemeSystem => '跟随系统';

  @override
  String get settingsAppearanceThemeLight => '浅色';

  @override
  String get settingsAppearanceThemeDark => '深色';

  @override
  String get settingsAppearanceDisplayLanguage => '显示语言';

  @override
  String get settingsAppearanceLearningLanguage => '学习语言';

  @override
  String get settingsAppearanceNativeLanguage => '母语';

  @override
  String get settingsLanguageSubtitleSignedIn => '联网时会同步到你的 Enjoy 账号。';

  @override
  String get settingsLanguageSubtitleDeviceOnly => '保存在本机，登录账号后可同步。';

  @override
  String get settingsNativeLanguageGateSubtitle => '当前学习语言下只有一种母语可选。';

  @override
  String get settingsLanguageOptionEnUs => '英语（美国）';

  @override
  String get settingsLanguageOptionEnGb => '英语（英国）';

  @override
  String get settingsLanguageOptionJaJp => '日语';

  @override
  String get settingsLanguageOptionKoKr => '韩语';

  @override
  String get settingsLanguageOptionEsEs => '西班牙语（西班牙）';

  @override
  String get settingsLanguageOptionEsMx => '西班牙语（墨西哥）';

  @override
  String get settingsLanguageOptionFrFr => '法语（法国）';

  @override
  String get settingsLanguageOptionFrCa => '法语（加拿大）';

  @override
  String get settingsLanguageOptionZhCn => '中文（简体）';

  @override
  String get settingsLanguageOptionArEg => '阿拉伯语（埃及）';

  @override
  String get settingsLanguageOptionArSa => '阿拉伯语（沙特阿拉伯）';

  @override
  String get settingsLanguageOptionNbNo => '挪威语（书面语）';

  @override
  String get settingsLearningLanguageSubtitle => '用于发现页推荐及导入时的默认语言。';

  @override
  String get settingsLanguagePickerTitleLearning => '学习语言';

  @override
  String get mediaLanguageUnknown => '未知';

  @override
  String get mediaLanguagePickerTitle => '内容语言';

  @override
  String get mediaEditLanguage => '编辑语言';

  @override
  String get mediaSetLanguageAction => '设置视频语言';

  @override
  String get mediaLanguageUpdated => '语言已更新。';

  @override
  String get mediaLanguageUpdateFailed => '无法更新语言。';

  @override
  String get mediaEditDetails => '编辑详情';

  @override
  String get mediaDetailsTitleLabel => '标题';

  @override
  String get mediaDetailsSave => '保存';

  @override
  String get mediaDetailsUpdated => '详情已更新。';

  @override
  String get mediaDetailsUpdateFailed => '无法更新详情。';

  @override
  String get mediaDetailsMissing => '该项目已不在资料库中。';

  @override
  String get assessmentUnavailableLanguage => '该语言暂不支持发音评估。';

  @override
  String get discoverLanguageFilterAll => '全部语言';

  @override
  String get discoverLanguageFilterLabel => '语言';

  @override
  String get settingsNativeMustDifferHint => '不能与学习语言相同。';

  @override
  String get settingsLanguagePickerTitleDisplay => '显示语言';

  @override
  String get settingsLanguagePickerTitleNative => '母语';

  @override
  String get profileFieldDisplayLanguage => '显示语言';

  @override
  String get profileLearningLanguageReadOnly => '选择你正在学习的语言。';

  @override
  String get settingsKeyboardOpenCheatsheet => '打开快捷键速查';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle => '浏览并自定义所有快捷键';

  @override
  String get settingsKeyboardCustomizeTitle => '自定义快捷键';

  @override
  String get hotkeysHelpSearchHint => '搜索快捷键';

  @override
  String get hotkeysHelpEmpty => '无匹配的快捷键';

  @override
  String get hotkeysHelpCustomize => '自定义快捷键';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return '点按一行即可修改。随时按 $key。';
  }

  @override
  String get hotkeysFilterHint => '筛选快捷键';

  @override
  String get hotkeysResetTooltip => '重置此快捷键';

  @override
  String get hotkeysEditTooltip => '更改快捷键';

  @override
  String get settingsAboutMadeWithCare => '为语言学习者用心打造。';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => '开源项目';

  @override
  String get settingsAboutOpenSourceSubtitle => '在 GitHub 查看源代码';

  @override
  String get settingsAboutContactTitle => '联系开发者';

  @override
  String get settingsAboutContactSubtitle => '向开发者反馈问题或建议';

  @override
  String get settingsAboutContactEmailLabel => '邮箱';

  @override
  String get settingsAboutContactWeChatLabel => '微信';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail => '邮箱已复制到剪贴板';

  @override
  String get settingsAboutContactCopiedWeChat => '微信号已复制到剪贴板';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID 已复制到剪贴板';

  @override
  String get settingsDiagnosticsLoggingTitle => '诊断日志';

  @override
  String get settingsDiagnosticsLoggingSubtitle => '为 YouTube、同步和登录问题记录更多细节';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      '日志保存在本设备，导出前不会上传。令牌和 Cookie 会被脱敏。';

  @override
  String get settingsDiagnosticsExportTitle => '导出诊断报告';

  @override
  String get settingsDiagnosticsExportSubtitle => '保存近期日志压缩包以便反馈问题';

  @override
  String get settingsDiagnosticsExportSuccess => '诊断报告已保存。';

  @override
  String get settingsDiagnosticsExportError => '无法导出诊断报告。';

  @override
  String get settingsCheckForUpdatesTitle => '检查更新';

  @override
  String get settingsCheckForUpdatesSubtitle => '查看是否有新的直接下载版本';

  @override
  String get updateAvailableTitle => '有可用更新';

  @override
  String get updateAvailableBadgeSemantics => '有可用更新';

  @override
  String get updateMandatoryTitle => '需要更新';

  @override
  String updateVersionLine(String current, String latest) {
    return '已安装 $current → $latest';
  }

  @override
  String get updateNow => '立即更新';

  @override
  String get updateLater => '稍后';

  @override
  String get updateDismiss => '忽略';

  @override
  String get updateCancel => '取消';

  @override
  String get updateRetry => '重试';

  @override
  String get updatePreparing => '正在准备下载…';

  @override
  String updateDownloading(int percent) {
    return '正在下载更新… $percent%';
  }

  @override
  String get updateVerifying => '正在校验下载…';

  @override
  String get updateOpeningInstaller => '正在打开安装程序…';

  @override
  String get updateErrorDownload => '下载失败。请检查网络后重试。';

  @override
  String get updateErrorChecksum => '下载文件已损坏，请重试。';

  @override
  String get updateErrorPermission => '未授予安装权限。请在系统设置中允许从此应用安装，然后重试。';

  @override
  String get updateErrorAlreadyRunning => '已有更新正在下载。';

  @override
  String get updateErrorInstallation => '无法打开安装程序，请重试。';

  @override
  String get updateErrorGeneric => '更新失败，请重试。';

  @override
  String get updateUpToDate => '已是最新版本。';

  @override
  String get updateCheckOffline => '无法检查更新，请检查网络连接。';

  @override
  String get updateStoreChannelHint => '此版本来自 TestFlight 或 Play 商店，更新由商店处理。';

  @override
  String get lookupSheetTitle => '查词';

  @override
  String get lookupSectionTranslation => '翻译';

  @override
  String get lookupSectionContextualTranslation => '语境翻译';

  @override
  String get lookupSectionDictionary => '释义';

  @override
  String get lookupErrorRetry => '重试';

  @override
  String get lookupEmpty => '暂无结果。';

  @override
  String get lookupLemma => '词干';

  @override
  String get lookupClose => '关闭';

  @override
  String get lookupCopy => '复制';

  @override
  String get lookupCopySuccess => '已复制到剪贴板';

  @override
  String get lookupTapToExpand => '展开以加载';

  @override
  String get lookupSourceLanguage => '原文语言';

  @override
  String get lookupTargetLanguage => '目标语言';

  @override
  String get lookupSwapLanguages => '交换语言';

  @override
  String get lookupPickSourceTitle => '选择原文语言';

  @override
  String get lookupPickTargetTitle => '选择目标语言';

  @override
  String get lookupRefresh => '刷新';

  @override
  String get lookupCloudRequiresSignIn => '请在「设置」中登录后使用云端词典、翻译与语境翻译。';

  @override
  String get lookupSourceResetToLearning => '源语言已重置为学习语言默认值';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '今日剩 $n 积分';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return '即将用完 · 今日剩 $n 积分';
  }

  @override
  String get vocabularyAddToVocabulary => '加入生词本';

  @override
  String get vocabularyAddContext => '添加语境';

  @override
  String get vocabularyAlreadyInVocabulary => '已在生词本';

  @override
  String get vocabularyAdding => '添加中…';

  @override
  String get vocabularyAddWord => '添加生词';

  @override
  String get vocabularyAddWordDescription => '手动添加一个单词稍后一起复习，无需语境。';

  @override
  String get vocabularyAddWordPlaceholder => '输入一个单词…';

  @override
  String get vocabularyWordAdded => '已添加生词';

  @override
  String get vocabularyAddWordFailed => '添加生词失败。';

  @override
  String get vocabularyRemoving => '删除中…';

  @override
  String get vocabularyConfirmDeleteTitle => '从生词本移除？';

  @override
  String get vocabularyConfirmDeleteBody => '将删除该词及其全部语境。';

  @override
  String get vocabularyCancel => '取消';

  @override
  String get vocabularyDelete => '删除';

  @override
  String get vocabularyTitle => '生词本';

  @override
  String get vocabularyProfileEntry => '生词本';

  @override
  String get vocabularyProfileEntryHint => '复习已保存的单词与闪卡';

  @override
  String get vocabularyReview => '复习';

  @override
  String get vocabularyAllWords => '全部单词';

  @override
  String get vocabularyStatusNew => '新词';

  @override
  String get vocabularyStatusLearning => '学习中';

  @override
  String get vocabularyStatusReviewing => '复习中';

  @override
  String get vocabularyStatusMastered => '已掌握';

  @override
  String get vocabularyNoWords => '还没有单词';

  @override
  String get vocabularyNoWordsDescription =>
      '可以直接输入单词手动添加，也可以在字幕中选中文本，连同语境一起加入。';

  @override
  String get vocabularyNoDueItems => '当前没有待复习';

  @override
  String get vocabularyNoDueItemsDescription => '你仍可自定义复习：全部、按状态、按语言或随机抽取。';

  @override
  String get vocabularyNoMatches => '没有匹配的单词';

  @override
  String get vocabularyNoMatchesDescription => '试试其他关键词，或清除状态与语言筛选。';

  @override
  String get vocabularyCustomReview => '自定义复习';

  @override
  String get vocabularySelectReviewItems => '选择复习范围';

  @override
  String get vocabularyReviewDueItems => '待复习';

  @override
  String get vocabularyReviewDueHint => '今天或更早到期的单词';

  @override
  String get vocabularyReviewAll => '全部单词';

  @override
  String get vocabularyReviewAllHint => '复习生词本中的全部单词';

  @override
  String get vocabularyReviewByStatus => '按状态';

  @override
  String get vocabularyReviewByStatusHint => '聚焦新词、学习中、复习中或已掌握';

  @override
  String get vocabularyReviewByLanguage => '按语言';

  @override
  String get vocabularyReviewByLanguageHint => '按来源语言筛选本次复习';

  @override
  String get vocabularyReviewRandom => '随机';

  @override
  String get vocabularyReviewRandomHint => '随机抽取一组进行练习';

  @override
  String get vocabularyNumberOfWords => '单词数量';

  @override
  String vocabularyQueueCount(int count) {
    return '$count 个单词';
  }

  @override
  String get vocabularyStartReview => '开始复习';

  @override
  String get vocabularyEmptyQueue => '没有符合条件的单词。';

  @override
  String get vocabularyExitReview => '退出复习';

  @override
  String get vocabularyDontKnow => '不会';

  @override
  String get vocabularyKnow => '会';

  @override
  String get vocabularyKnowWell => '很熟';

  @override
  String get vocabularySkip => '跳过';

  @override
  String get vocabularyUndo => '撤销';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get vocabularyReviewComplete => '复习完成';

  @override
  String get vocabularyReviewCompleteDescription => '做得好，评分已保存。';

  @override
  String get vocabularyDone => '完成';

  @override
  String get vocabularySearchPlaceholder => '搜索单词';

  @override
  String get vocabularyFilterStatus => '状态';

  @override
  String get vocabularyFilterLanguage => '语言';

  @override
  String get vocabularyFilterAll => '全部';

  @override
  String get vocabularyContext => '语境';

  @override
  String get vocabularyDictionary => '词典';

  @override
  String get vocabularyNoContextAvailable => '暂无语境';

  @override
  String get vocabularyAddSentence => '添加原句（可选）';

  @override
  String get vocabularySentenceAdded => '已添加原句';

  @override
  String get vocabularyManualSource => '手动添加';

  @override
  String get vocabularyDictionaryLoading => '正在查询词典释义…';

  @override
  String get vocabularyDictionaryNotAvailable => '暂未找到该词的释义。';

  @override
  String get vocabularyOverdue => '已过期';

  @override
  String get vocabularyToday => '今天';

  @override
  String get vocabularyTomorrow => '明天';

  @override
  String vocabularyInDays(int days) {
    return '$days 天后';
  }

  @override
  String get vocabularyFlipHint => '点击翻转';

  @override
  String get vocabularyPronounce => '发音';

  @override
  String get vocabularyFlipHintShortcuts => '空格翻转 · 1 / 2 / 3 评分';

  @override
  String get vocabularyPlaySegment => '播放片段';

  @override
  String get vocabularyOpenInPlayer => '在播放器中打开';

  @override
  String get vocabularyOpenInPlayerDescription => '打开播放器将结束本次复习，已保存的评分不会丢失。';

  @override
  String get vocabularyEchoReading => '回声跟读';

  @override
  String get vocabularyPracticeDismiss => '关闭练习';

  @override
  String get vocabularyPracticePause => '暂停';

  @override
  String get vocabularyPreviousContext => '上一个语境';

  @override
  String get vocabularyNextContext => '下一个语境';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '第 $current / $total 个';
  }

  @override
  String get vocabularyContextualTranslation => '语境翻译';

  @override
  String get vocabularyFetchDictionary => '查询词典';

  @override
  String get vocabularyFetchContextual => '翻译语境';

  @override
  String get vocabularyFetching => '加载中…';

  @override
  String get vocabularyAiFetchFailed => '加载失败，请联网后重试。';

  @override
  String get vocabularyMediaUnavailable => '此语境不支持媒体操作';

  @override
  String get vocabularyMediaPlayFailed => '无法播放该片段';

  @override
  String get vocabularyMediaOpenFailed => '无法打开该媒体';

  @override
  String get vocabularyConfirmContinue => '继续';

  @override
  String get vocabularyUnknownSource => '未知来源';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$start秒 · $duration秒';
  }

  @override
  String get vocabularyExportToAnki => '导出到 Anki';

  @override
  String get vocabularyExportDialogTitle => '导出到 Anki';

  @override
  String get vocabularyExport => '导出';

  @override
  String get vocabularyNoItemsToExport => '没有可导出的词条';

  @override
  String get vocabularyProRequired => '需要 Pro';

  @override
  String get vocabularyProRequiredDescription =>
      'Anki 导出仅限 Enjoy Pro。升级后可将生词本导出为 Anki CSV 卡片。';

  @override
  String get vocabularyUpgradeToPro => '升级到 Pro';

  @override
  String get vocabularyExportSuccess => '生词本已导出。';

  @override
  String get vocabularyExportError => '导出失败。';

  @override
  String get vocabularyExportCancelled => '已取消导出。';

  @override
  String get vocabularyExportSparseCacheHint => '在复习中保存词典与语境翻译后，卡片背面内容会更丰富。';

  @override
  String get vocabularyExportProgress => '正在导出…';

  @override
  String get authRequiredCloudFeaturesTitle => '需要登录账户';

  @override
  String get practicePosterShareTooltip => '分享练习海报';

  @override
  String get practicePosterPreviewTitle => '分享你的练习';

  @override
  String get practicePosterTagline => '跟读练习';

  @override
  String get practicePosterStatTakes => '录音';

  @override
  String get practicePosterStatSentences => '句子';

  @override
  String get practicePosterStatSpoken => '开口';

  @override
  String get practicePosterQrHint => '扫码下载 Enjoy Player\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => '分享海报';

  @override
  String get practicePosterShareLabel => '分享';

  @override
  String get practicePosterShareSuccess => '海报已分享。';

  @override
  String get practicePosterSaveSuccess => '海报已保存。';

  @override
  String get practicePosterExportError => '无法分享练习海报。';

  @override
  String get practicePosterLoadError => '无法加载此视频的练习数据。';

  @override
  String get notFoundTitle => '页面未找到';

  @override
  String notFoundSubtitle(String uri) {
    return '找不到 $uri。';
  }

  @override
  String get notFoundBackHome => '返回首页';

  @override
  String get recoveryTitle => '本地数据需要处理';

  @override
  String get recoverySubtitle =>
      'Enjoy Player 无法打开本地数据库，最常见的原因是更新不完整。数据仍在磁盘上；继续操作前可先复制错误信息。';

  @override
  String get recoveryOpenLogs => '打开日志文件夹';

  @override
  String get recoveryOpenLogsError => '无法打开日志文件夹。';

  @override
  String get recoveryCopyError => '复制错误';

  @override
  String get recoveryCopiedToClipboard => '错误详情已复制到剪贴板。';

  @override
  String get recoveryCopyErrorFailed => '无法将错误详情复制到剪贴板。';

  @override
  String get recoveryResetLibrary => '重置本地资料库';

  @override
  String get recoveryResetLibrarySubtitle =>
      '清除本地数据库并重新开始。云端资料库不受影响。清除前会将当前状态备份到应用支持目录。';

  @override
  String get recoveryResetLibraryConfirmTitle => '重置本地资料库?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      '这将永久删除你的本地资料库、录音、转写和同步队列。若已登录，云端资料库会保留。清除前会先在应用支持目录写入一份备份。';

  @override
  String get recoveryResetLibraryConfirmAction => '全部清除';

  @override
  String get recoveryResetLibraryBackupError => '备份失败，本地数据库未被清除。错误已记录。';

  @override
  String get recoveryResetLibrarySuccess => '本地资料库已重置，正在重新加载数据……';

  @override
  String get recoveryResetLibraryError => '无法重置本地资料库。';

  @override
  String get widgetErrorTitle => '出了点问题';

  @override
  String get widgetErrorSubtitle => '此界面遇到意外错误。你可以复制下面的详情，然后尝试前往其他页面。';

  @override
  String get settingsSearchHint => '搜索设置';

  @override
  String get settingsSearchNoResultsTitle => '没有匹配的设置';

  @override
  String get settingsSearchNoResultsHint => '换个关键词试试，或清除搜索以浏览全部设置。';

  @override
  String get settingsSearchClear => '清除搜索';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => '随口练';

  @override
  String get craftTargetLanguageLabel => '学习语言';

  @override
  String get craftPasteFromClipboard => '从剪贴板粘贴';

  @override
  String get craftOfflineBanner => '当前离线，合成需要联网';

  @override
  String get craftSignInRequired => '请登录后使用合成';

  @override
  String get craftSignInCta => '登录';

  @override
  String get craftFailureTts => '无法将文本转为语音。请检查 TTS 提供商设置或重试。';

  @override
  String get craftFailureTranslate => '无法翻译文本。请重试或切换到直接朗读。';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => '随口练';

  @override
  String get craftCopiedToClipboard => '已复制到剪贴板';

  @override
  String get craftVoiceLabel => '语音';

  @override
  String get craftCaptureStop => '停止';

  @override
  String get craftCaptureCancel => '取消';

  @override
  String get craftFailureAsr => '没有听清楚，请重新录制。';

  @override
  String get craftFailureEmptyTranscript => '录音太短了，请再多说一些。';

  @override
  String get errorGenericLoadFailed => '加载失败，请重试。';

  @override
  String get subscriptionAutoRenewMonthly => '月付';

  @override
  String get subscriptionAutoRenewYearly => '年付';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/月';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/年';
  }

  @override
  String get subscriptionAutoRenewOn => '自动续订已开启';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return '通过 $provider 扣款';
  }

  @override
  String get subscriptionAutoRenewCancel => '取消自动续订';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => '取消自动续订？';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return 'Pro 权益将保留至 $date，之后不会再次扣款。';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => '取消自动续订';

  @override
  String get subscriptionAutoRenewCancelKeep => '保持自动续订';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return '已取消自动续订。Pro 权益保留至 $date。';
  }

  @override
  String get subscriptionAutoRenewCancelFailed => '无法取消自动续订，请重试。';

  @override
  String get subscriptionAutoRenewConflict => '你已有进行中的自动续订。';

  @override
  String get subscriptionAutoRenewPlansUnavailable => '自动续订方案暂不可用。';

  @override
  String get subscriptionProMemberTitle => '你已是 Pro';

  @override
  String get subscriptionAutoRenewEndingSoon => '已关闭自动续订 — Pro 权益保留至上方日期';

  @override
  String get creditsPackagesTitle => '积分包';

  @override
  String get creditsPackagesSubtitle => '一次性永久积分 — 不是订阅';

  @override
  String get creditsPackageBuy => '购买积分';

  @override
  String get creditsPackageConfirmTitle => '购买积分包？';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return '支付 $price 获得 $credits 永久积分。不会改变你的订阅。';
  }

  @override
  String get creditsPackageConfirmAction => '继续支付';

  @override
  String get creditsPackageVerifying => '正在确认积分购买…';

  @override
  String get creditsPackageVerifyTimeout => '尚未确认积分到账，请下拉刷新或稍后再看。';

  @override
  String get creditsPackagePurchaseSuccess => '永久积分已更新。';

  @override
  String get creditsPackagePurchaseFailed => '积分包购买失败';

  @override
  String creditsPermanentAvailable(String count) {
    return '可用永久积分 $count';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI 积分已用完。可升级 Pro 或购买积分包以继续使用。';

  @override
  String get subscriptionViewPlansAndPackages => '查看方案与积分包';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return '本次操作需要 $required 积分，但今日仅剩 $remaining 积分。';
  }

  @override
  String creditsExhaustedResets(String time) {
    return '积分将于 $time 重置。';
  }

  @override
  String get byokProviderBillingMessage => '你的 AI 服务商拒绝了本次请求。请检查该服务商的账单或套餐。';

  @override
  String get pronouncePlay => '播放发音';

  @override
  String get pronounceStop => '停止发音';

  @override
  String get pronounceLoading => '正在加载发音…';

  @override
  String get pronounceUnavailableLanguage => '暂不支持此语言的发音';

  @override
  String get pronounceTextTooLong => '文本过长，无法发音';

  @override
  String get pronounceFailed => '无法播放发音';

  @override
  String get pronounceSignInRequired => '登录后即可收听发音';

  @override
  String get assessmentPlayMyRecording => '播放我的录音';

  @override
  String get assessmentStopMyRecording => '停止我的录音';

  @override
  String get assessmentRecordingUnavailable => '录音文件不可用';

  @override
  String get assessmentPlayMyClip => '播放该词的录音片段';

  @override
  String get assessmentStopMyClip => '停止该词的录音片段';

  @override
  String get assessmentClipUnavailable => '该词没有可用的录音片段';

  @override
  String get subscriptionTierCatalogDescription =>
      '所有方案均包含相同的 AI 功能。选择积分额度与计费周期，下一步选择支付方式。';

  @override
  String get subscriptionTierCatalogRecommended => '推荐';

  @override
  String get subscriptionTierCatalogChoosePro => '选择 Pro';

  @override
  String get subscriptionTierCatalogExtendPro => '续费 Pro';

  @override
  String get subscriptionTierCatalogChooseLite => '选择 Lite';

  @override
  String get subscriptionTierCatalogExtendLite => '续费 Lite';

  @override
  String get subscriptionTierCatalogNotSelected => '暂不支持降级';

  @override
  String get subscriptionUpgradedToLite => '您已成为 Lite 会员！';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$amount / $unit — 通过 Stripe 计费';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return '节省 $percent%';
  }

  @override
  String get subscriptionTierCatalogPerMonth => '月';

  @override
  String get subscriptionTierCatalogPerYear => '年';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return '选择 $tier · $interval 的支付方式';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      '自动续订可持续保持订阅有效并自动续费；一次性购买则按固定时长预付，到期后不再续订。';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      '你已有进行中的自动续订。请先取消后再切换计费方式。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => '自动续订';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      '推荐 — 自动续费，可随时取消。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote => '通过 Stripe 扣款';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => '一次性购买';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle => '不自动续订，按固定时长预付。';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => '一次性支付';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta => '开通自动续订';

  @override
  String get subscriptionBalanceToCreditsTitle => '将余额转换为永久积分';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return '前往积分页面，将你的 $usd 历史余额转换为约 $credits 永久积分。';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      '当你拥有来自历史充值的余额时，可在此转换为永久积分。';

  @override
  String get subscriptionBalanceToCreditsCta => '转换为积分';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle => '余额转换即将推出';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return '你有 $usd 的历史余额。余额转积分功能将在后续桌面端更新中上线。在此之前，请先在网页端管理你的余额。';
  }

  @override
  String get onboardingTipSkip => '跳过';

  @override
  String get onboardingTipHomeImportTitle => '导入媒体';

  @override
  String get onboardingTipHomeImportBody => '导入本地文件或 YouTube 视频，开始跟读练习。';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody => '还没有视频时，可以用文字生成练习音频。';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => '添加字幕';

  @override
  String get onboardingTipEmptyTranscriptLocalBody => '从文件提取字幕，或导入字幕文件，即可按句练习。';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => '获取字幕';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      '从云端拉取此 YouTube 视频的字幕，解锁练习功能。';

  @override
  String get onboardingTipEchoTitle => 'Echo 跟读';

  @override
  String get onboardingTipEchoBody => '打开 Echo，即可逐句跟读并对照原音练习。';

  @override
  String get onboardingTipRecordTitle => '录下你的声音';

  @override
  String get onboardingTipRecordBody => '在句子上录音，再与原音对比。';

  @override
  String get onboardingTipAssessTitle => '发音评估';

  @override
  String get onboardingTipAssessBody => '录音后可查看该条发音反馈。';

  @override
  String get settingsResetProductTipsTitle => '重置产品提示';

  @override
  String get settingsResetProductTipsSubtitle => '重新显示首页与播放器的新手提示。';

  @override
  String get settingsResetProductTipsConfirmTitle => '重置产品提示？';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'Craft、导入、字幕与练习相关提示会再次出现。媒体库与账号不受影响。';

  @override
  String get settingsResetProductTipsConfirmAction => '重置提示';

  @override
  String get settingsResetProductTipsDone => '已重置产品提示';

  @override
  String get settingsAnalyticsCaptureTitle => '使用数据分析';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      '分享匿名使用数据，帮助改进 Enjoy。绝不包含你的媒体、字幕或笔记。';

  @override
  String get transcriptEmptyFetchYoutube => '获取字幕';

  @override
  String homeGoalOfMinutes(int minutes) {
    return '共 $minutes 分钟';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal 分钟 · 还差 $left 分钟';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal 分钟';
  }

  @override
  String get homeContinueAction => '继续';

  @override
  String get homeOpenLibrary => '打开媒体库';

  @override
  String homeContinueLine(int line, int total) {
    return '第 $line/$total 行';
  }

  @override
  String get homeContinueEchoOn => '跟读中';

  @override
  String get mediaRelativeToday => '今天';

  @override
  String get mediaRelativeYesterday => '昨天';

  @override
  String libraryTileAdded(String date) {
    return '添加于 $date';
  }

  @override
  String get vocabularyOverline => '我的单词本';

  @override
  String vocabularyReviewDueAction(int count) {
    return '复习 $count 个到期单词';
  }

  @override
  String get vocabularyDueToday => '今天到期';

  @override
  String vocabularyDueEstimate(int minutes) {
    return '今天及之前到期的单词 · 约 $minutes 分钟';
  }

  @override
  String get vocabularyByStatus => '按状态';

  @override
  String vocabularyDueWaiting(int count) {
    return '$count 个单词等你复习';
  }

  @override
  String get vocabularyDueReviewBody => '今天及之前到期的单词。空格翻卡，1、2、3 评分。';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get vocabularyFewer => '减少';

  @override
  String get vocabularyMore => '增加';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => '本设备';

  @override
  String get libraryOverlineCloud => '保存在你的 Enjoy 账户';

  @override
  String librarySearchResults(int count, String query) {
    return '“$query” 有 $count 个结果';
  }

  @override
  String get profileSyncedFromAccount => '已从账户同步';

  @override
  String get profileCreditsToday => '今日积分';

  @override
  String get profileCreditsUsageLink => '用量';

  @override
  String get profileCreditsResetsDaily => '每日重置';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return '每日重置 · 另有 $count 永久积分';
  }

  @override
  String get profileCreditsRunningLow => '今日积分即将用完';

  @override
  String get profilePracticeEmptyHint => '开始你的第一次跟读，数据就会出现在这里';

  @override
  String get profileMinutesUnit => '分钟';

  @override
  String get profileSettingsHint => '外观、AI 服务、录音、快捷键';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count 个到期';
  }

  @override
  String get settingsSectionAccount => '账户';

  @override
  String get settingsSectionAccountHint => '你的 Enjoy 身份与退出登录';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '今日 $used / $limit';
  }

  @override
  String get discoverOverline => '你订阅的 YouTube 频道';

  @override
  String get discoverRecentUploads => '最新上传';

  @override
  String discoverUpdatedAgo(String age) {
    return '更新于 $age';
  }

  @override
  String discoverHoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String discoverDaysAgo(int count) {
    return '$count 天前';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String get discoverJustNow => '刚刚';

  @override
  String get discoverAddToLibraryAction => '加入媒体库';

  @override
  String get discoverStripSubscribe => '订阅';

  @override
  String get subscriptionSummaryCurrentPlan => '当前方案';

  @override
  String get subscriptionSummaryStatus => '状态';

  @override
  String get subscriptionSummaryExpiration => '有效期至';

  @override
  String get subscriptionSummaryDailyCredits => '每日积分上限';

  @override
  String get subscriptionChoosePlan => '选择你的方案';

  @override
  String get creditsUsageUtcDates => 'UTC 日期';

  @override
  String get subscriptionPackagesLink => '积分包';

  @override
  String get playerEchoShort => '回声';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return '第 $line/$total 行';
  }

  @override
  String syncLastSyncToday(String time) {
    return '今天，$time';
  }

  @override
  String get syncRowWaiting => '等待中';

  @override
  String get syncRowFailed => '失败';

  @override
  String syncRowRetries(int count) {
    return '$count 次尝试';
  }

  @override
  String get syncEntityRecording => '录音';

  @override
  String get syncEntityVocabulary => '单词条目';

  @override
  String get assessmentMarginOverline => '发音评估';

  @override
  String get assessmentLevelExcellent => '优秀';

  @override
  String get assessmentLevelGood => '良好';

  @override
  String get assessmentLevelFair => '一般';

  @override
  String get assessmentLevelPoor => '待提高';

  @override
  String get playerMore => '更多';

  @override
  String get playerMoreTranscriptSection => '字幕文本';

  @override
  String get playerMoreAddSubtitleFile => '添加字幕文件…';

  @override
  String get playerMoreUseEmbeddedSubtitles => '使用内嵌字幕…';

  @override
  String get playerMoreCreateAiTranscript => '生成 AI 字幕…';

  @override
  String get playerMoreTranscribeAgain => '重新转写…';

  @override
  String get playerMoreAddWordTimings => '添加逐词时间与音标';

  @override
  String get playerMoreAddIpa => '添加音标（IPA）';

  @override
  String get playerMoreRefreshFromCloud => '从云端刷新';

  @override
  String get playerMoreEditTranscript => '编辑字幕';

  @override
  String get transcriptEditorTitle => '编辑字幕';

  @override
  String get transcriptEditorSave => '保存';

  @override
  String get transcriptEditorSaved => '字幕已更新';

  @override
  String get transcriptEditorSaveFailed => '字幕保存失败，请重试。';

  @override
  String get transcriptEditorInvalidTiming => '开始时间和时长必须是秒数，例如 1.25。';

  @override
  String get transcriptEditorEmpty => '这条媒体没有可编辑的字幕。';

  @override
  String get transcriptEditorNoCues => '这条字幕没有可编辑的台词。';

  @override
  String get transcriptEditorDiscardTitle => '放弃未保存的修改？';

  @override
  String get transcriptEditorDiscardMessage => '你对这条字幕的修改尚未保存。';

  @override
  String get transcriptEditorDiscardConfirm => '放弃';

  @override
  String transcriptEditorLineLabel(int index) {
    return '第 $index 行';
  }

  @override
  String get transcriptEditorFieldStart => '开始（秒）';

  @override
  String get transcriptEditorFieldDuration => '时长（秒）';

  @override
  String get playerMoreDownloadTranscript => '下载字幕稿…';

  @override
  String get playerMoreMediaSection => '媒体';

  @override
  String get playerMoreEditDetails => '编辑详情';

  @override
  String get playerMoreExportLoopClip => '将循环导出为片段…';

  @override
  String get playerMoreExportLoopClipSuccess => '循环片段已导出';

  @override
  String get playerMoreExportLoopClipFailed => '无法导出循环片段';

  @override
  String get playerMoreExportLoopClipFfmpegMissing => '此设备上没有可用的 FFmpeg';

  @override
  String get playerMoreKeyboardShortcuts => '键盘快捷键';

  @override
  String get subtitlesPanelTitle => '字幕与显示';

  @override
  String get subtitlesSectionSubtitles => '字幕';

  @override
  String get subtitlesSectionDisplay => '显示';

  @override
  String get transcriptTypefaceLabel => '字幕字体';

  @override
  String get transcriptTypefaceBook => '书本';

  @override
  String get transcriptTypefaceClean => '简洁';

  @override
  String get subtitlesHighlightSpokenWord => '高亮正在朗读的词';

  @override
  String get subtitlesHighlightSpokenWordHint => '朗读到哪个词，就在哪个词下画线。';

  @override
  String get subtitlesIpaUnderWords => '在词下显示音标';

  @override
  String get subtitlesIpaUnderWordsHint => '点按单词即可试听。';

  @override
  String get subtitlesNeedsWordTimingsMore => '请先添加逐词时间与音标（··· 更多）。';

  @override
  String get subtitlesNeedsWordTimingsBelow => '请先添加逐词时间与音标（见下方）。';

  @override
  String get subtitlesManageFromMore => '在 ··· 更多 中添加或替换字幕。';

  @override
  String get transcriptEnrichRunningOwned => '正在生成逐词时间与发音';

  @override
  String get transcriptEnrichRunningYoutube => '正在生成发音';

  @override
  String get playerDictateShort => '听写';

  @override
  String get playerDictateHintHover => '听写 · 先听，再把鼠标移到一行上偷看';

  @override
  String get playerDictateHintHold => '长按可显示';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已练习 $count 句',
      zero: '还没有练习过的句子',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return '正在循环第 $line 句';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return '正在循环第 $start–$end 句';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '$seconds 秒 · + 加一句，− 去一句';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return '录音中 · $elapsed 秒 / $total 秒';
  }

  @override
  String playerDockDictatingLine(int line) {
    return '正在听写第 $line 句';
  }

  @override
  String get playerDockDictateHover => '把鼠标移到一行上偷看';

  @override
  String get playerDockDictateHold => '长按可显示';

  @override
  String get playerRepeatOff => '重复：关';

  @override
  String get playerRepeatItem => '重复播放整个内容';

  @override
  String get playerRepeatLoop => '重复播放回声片段';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return '第 $number 遍';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 遍',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => '还没有评分 · 点击评分';

  @override
  String get takeNotScoredTap => '还没有评分 · 轻点评分';

  @override
  String get takesMarginTitleClick => '你的录音 · 点击播放';

  @override
  String get takesMarginTitleTap => '你的录音 · 轻点播放';

  @override
  String get takesPitchOnLoop => '在循环上显示音高曲线';

  @override
  String lookupInThisAudio(String time) {
    return '本音频 · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return '本视频 · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return '第 $number 遍 · 评估';
  }

  @override
  String get settingsSectionNetwork => '网络';

  @override
  String get settingsSectionNetworkHint => '代理与 VPN 路由';

  @override
  String get settingsNetworkProxyModeTitle => '代理模式';

  @override
  String get settingsNetworkProxyModeSystem => '系统';

  @override
  String get settingsNetworkProxyModeManual => '手动';

  @override
  String get settingsNetworkProxyModeDirect => '直连';

  @override
  String get settingsNetworkProxyModeHint =>
      '“系统”跟随操作系统代理（Clash、sing-box 等）；“手动”使用下方地址；“直连”不使用任何代理。';

  @override
  String get settingsNetworkProxyUrlLabel => '代理地址';

  @override
  String get settingsNetworkProxyUrlHint => '127.0.0.1:7890 或 http://主机:端口';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      '请输入 host:port 形式的 HTTP 代理，暂不支持 SOCKS 代理。';

  @override
  String get settingsNetworkProxySave => '保存代理';

  @override
  String get settingsNetworkProxySaved => '代理设置已保存。';

  @override
  String get settingsNetworkEffectiveTitle => '当前生效的代理';

  @override
  String get settingsNetworkEffectiveDirect => '直连（无代理）';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint（$source）';
  }

  @override
  String get settingsNetworkTestButton => '测试连接';

  @override
  String get settingsNetworkTestRunning => '正在测试…';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label：可访问，耗时 $ms 毫秒，路由 $route';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label：失败，路由 $route（$error）';
  }

  @override
  String get playerDictationVoiceMode => '语音复述';

  @override
  String get playerDictationTextMode => '文字输入';

  @override
  String get playerDictationVoiceHint => '仔细聆听并用语音复述。准备好后点录音。';

  @override
  String get playerDictationVoiceHintHotkey => '仔细聆听并用语音复述。准备好后点录音或按 R。';

  @override
  String get playerDictationTextPlaceholder => '输入你听到的内容…';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '已输入 $typed / 约 $total 词';
  }

  @override
  String get playerDictationCheckAnswer => '核对答案';

  @override
  String get playerDictationCheckingVoice => '正在识别语音…';

  @override
  String get playerDictationTryAgain => '再试一次';

  @override
  String get playerDictationNextLine => '下一句';

  @override
  String get playerDictationRetryTranscription => '重试识别';

  @override
  String get playerDictationLegendCorrect => '正确';

  @override
  String get playerDictationLegendMissed => '遗漏';

  @override
  String get playerDictationLegendExtra => '多余';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count 个正确';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count 个遗漏';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count 个多余';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return '历史听写记录（$count）';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '$accuracy% 正确率';
  }

  @override
  String get playerDictationRecordAgain => '重新录音';

  @override
  String get playerDictationRecordRetelling => '录音复述';

  @override
  String get playerDictationRecordRetellingHotkey => '录音复述 (R)';

  @override
  String get playerDictationHeaderListen => '听写 — 聆听并复述';

  @override
  String get playerDictationHeaderChecked => '听写 — 已核对';

  @override
  String get playerDictationNoSpeechDetected => '未检测到语音';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft（随口练）由 Enjoy Cloud 原生驱动，无需配置自定义密钥。';

  @override
  String craftEchoToday(int count) {
    return '连刷今日 $count 句';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return '今日连刷 $current / $total';
  }

  @override
  String get craftDailyEchoNext => '下一句';

  @override
  String get craftVariantNatural => '自然';

  @override
  String get craftVariantConcise => '简洁';

  @override
  String get craftVariantFormal => '正式';

  @override
  String get craftUpgradeDiffLabel => '润色对比';

  @override
  String craftChunkSaved(String phrase) {
    return '已收藏「$phrase」到生词本';
  }

  @override
  String get craftChunkSaveHint => '轻点词块即可收藏';

  @override
  String get craftInputPlaceholder => '输入想说的话，或点击紫麦直接说…';

  @override
  String get craftLongTextHint => '长文本将先进入草稿确认，可保存到音频库跟读或提炼重点卡片。';

  @override
  String get craftEmptyTitle => '把此时想说的话，变成脱口而出的地道表达';

  @override
  String get craftEmptyChip1 => '这个排期太紧了，我们往后推两天吧';

  @override
  String get craftEmptyChip2 => '谢谢你这么快帮忙排查，真的帮大忙了';

  @override
  String get craftEmptyChip3 => '方便喝杯咖啡顺便对五分钟进度吗？';

  @override
  String get craftStreamingTranscribing => '正在识别语音…';

  @override
  String get craftStreamingRewriting => '正在生成地道表达…';

  @override
  String get craftStreamingSynthesizing => '正在合成音频…';

  @override
  String get craftEntryDeletedUndo => '已删除记录';

  @override
  String get craftUndoAction => '撤销';

  @override
  String get craftEditSourceTitle => '编辑原句并重新润色';

  @override
  String get craftVoicePickerTitle => '选择发音人';

  @override
  String get craftVoiceProLocked => 'Enjoy Pro 专属高清音色';

  @override
  String get craftMiniEchoTooltip => '原地跟读评测';

  @override
  String get craftTodayLabel => '今天';

  @override
  String get craftYesterdayLabel => '昨天';

  @override
  String get craftSendAction => '发送';

  @override
  String get craftDeleteAction => '删除';

  @override
  String get craftIpaToggleTooltip => '显示音标';

  @override
  String get craftLanguageAndVoiceTitle => '目标语言与发音人';

  @override
  String get craftHoldToTalk => '按住 说话';

  @override
  String get craftReleaseToSend => '松开 立即生成地道表达';

  @override
  String get craftSlideUpToCancel => '上滑取消';

  @override
  String get craftReleaseToCancel => '松开手指，取消发送';

  @override
  String get craftVoiceHoldHint => '按住说话，松开发送';

  @override
  String get craftClickToSpeak => '点击说话';

  @override
  String get craftOpenTextComposer => '打字或粘贴长文';

  @override
  String get craftComposerTitle => '随口记一句';

  @override
  String get craftComposerShortHint => '短句模式 · 存入随口练（自然 / 简洁 / 正式）；长文本将存入资料库';

  @override
  String get craftComposerExpand => '长文展开';

  @override
  String craftNotesToggleLabel(int count) {
    return '表达要点 · $count 个词块';
  }

  @override
  String get craftSaveChunkAction => '收藏';

  @override
  String get craftChunkSavedAction => '已收';

  @override
  String get craftSaveAllChunksAction => '收藏全部词块到生词本';

  @override
  String get craftCopyExpressionAction => '复制当前表达';

  @override
  String get craftMoreActionsTooltip => '更多操作';

  @override
  String get craftFullReportAction => '完整报告';

  @override
  String get craftTapRecordHint => '点紫圆跟读';

  @override
  String get craftRecordingLabel => '正在录音…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count 句';
  }

  @override
  String get craftShortAccuracy => '准确';

  @override
  String get craftShortCompleteness => '完整';

  @override
  String get craftShortFluency => '流利';

  @override
  String get craftShortProsody => '韵律';

  @override
  String get craftSaveToLibraryAction => '存入资料库';

  @override
  String get craftSaveToLibrarySuccess => '已保存到资料库。';

  @override
  String get craftSaveToLibraryFailed => '无法将音频存入资料库。';

  @override
  String get craftDownloadAudioAction => '下载音频';

  @override
  String get craftDownloadAudioSuccess => '音频已下载。';

  @override
  String get craftDownloadAudioFailed => '无法下载音频。';

  @override
  String get settingsLanguageSyncDialogTitle => '同步更新语言设置？';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return '显示语言应与母语或学习语言保持一致。将显示语言切换为$displayLanguage时，会同步将母语修改为$nativeLanguage。';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return '显示语言应与母语或学习语言保持一致。将母语修改为$nativeLanguage时，会同步将显示语言切换为$displayLanguage。';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return '显示语言应与母语或学习语言保持一致。将学习语言修改为$learningLanguage时，会同步将显示语言切换为$displayLanguage。';
  }

  @override
  String get settingsLanguageSyncConfirmAction => '确认更新';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count 积分/天';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count 积分/天（免费版的 $multiplier 倍）';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => '管理账单';

  @override
  String subscriptionManageInStore(String store) {
    return '前往 $store 管理';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return '通过 $store 计费。请在 $store 中管理、变更或取消订阅。';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return '请输入 $min 到 $max 个月';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '额外赠送 $percent%';
  }

  @override
  String get subscriptionRestorePurchases => '恢复购买';

  @override
  String get subscriptionRestorePurchasesSuccess => '已恢复购买记录。';

  @override
  String get subscriptionRestorePurchasesEmpty => '未找到可恢复的购买记录。';

  @override
  String get subscriptionManageSubscription => '管理订阅';

  @override
  String get subscriptionPrivacyPolicy => '隐私政策';

  @override
  String get subscriptionTermsOfUse => '使用条款';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      '订阅将自动续费，除非在当前周期结束前至少 24 小时取消。你可以随时在商店账户设置中管理或取消订阅。';

  @override
  String get subscriptionStoreConflictStripeActive =>
      '你当前已有外部计费的订阅。请先管理或取消该订阅，再通过应用商店订阅。';

  @override
  String get subscriptionStorePurchaseSuccess => '订阅已更新。';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '已添加 $credits 永久积分。';
  }

  @override
  String get creditsPackageTierStarter => '入门包';

  @override
  String get creditsPackageTierStandard => '标准包';

  @override
  String get creditsPackageTierPro => '专业包';

  @override
  String get authDeleteAccount => '删除账号';

  @override
  String get authDeleteAccountHint => '永久删除您的账号及云端数据';

  @override
  String get authDeleteAccountConfirmTitle => '删除账号？';

  @override
  String get authDeleteAccountConfirmMessage => '您的账号及云端数据将被永久删除，此操作无法撤销。';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      '删除账号不会自动取消 App Store 订阅。请在 Apple 账户设置中取消订阅，以免继续扣费。';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      '删除账号不会自动取消 Google Play 订阅。请在 Google Play 订阅设置中取消订阅，以免继续扣费。';

  @override
  String get authDeleteAccountManageAppleSubscription => '管理 App Store 订阅';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      '管理 Google Play 订阅';

  @override
  String get authDeleteAccountConfirmAction => '永久删除';

  @override
  String get authDeleteAccountSuccess => '账号已删除';

  @override
  String get authDeleteAccountFailed => '无法删除账号，请重试。';

  @override
  String get authDeleteAccountRateLimited => '操作过于频繁，请稍后再试。';

  @override
  String get authDeleteAccountSessionExpired => '登录状态已过期，请重新登录。';

  @override
  String get authDeleteAccountSubscriptionLinkFailed => '无法打开订阅管理设置。';

  @override
  String get subtitlesImportPreviewTitle => '预览双语字幕';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条',
      one: '1 条',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => '拆分为学习主轨 + 译文副轨';

  @override
  String get subtitlesImportSplitModeSingle => '保留为单轨';

  @override
  String get subtitlesImportPrimaryLanguageLabel => '学习主轨语言';

  @override
  String get subtitlesImportSecondaryLanguageLabel => '译文副轨语言';

  @override
  String get subtitlesImportSwapTracks => '交换主副轨';

  @override
  String get subtitlesImportPreviewPrimaryLabel => '学习';

  @override
  String get subtitlesImportPreviewTranslationLabel => '译文';

  @override
  String get subtitlesImportSameLanguageError => '请为学习主轨和译文副轨选择不同的语言。';

  @override
  String get subtitlesImportPreviewHint => '译文行会放到独立的副轨中，跟读评分与听写仅比对学习主轨。';

  @override
  String get asrPreflightTitle => '生成 AI 字幕？';

  @override
  String asrPreflightBody(String eta, int credits) {
    return '预计耗时：$eta · 预计消耗：$credits Credits。将使用云端转写额度。';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return '为 $minutes 分钟音频生成字幕可能需要数分钟（预计 $eta），预计消耗约 $credits Credits。是否继续？';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已检测到 $count 条本地字幕并自动导入，无需启动 AI 转写。',
      one: '已检测到 1 条本地字幕并自动导入，无需启动 AI 转写。',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '约 $seconds 秒';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '约 $minutes 分钟';
  }

  @override
  String get importFailureTitle => '导入未能完成';

  @override
  String get importFailureChooseSubtitle => '手动选择字幕';

  @override
  String get importFailureTrySample => '先练样片';

  @override
  String importBatchProgress(int current, int total) {
    return '正在导入第 $current/$total 个…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已导入 $count 个文件',
      one: '已导入 1 个文件',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return '已导入 $succeeded/$total 个，$failed 个失败。';
  }

  @override
  String get homeSampleLaunchFailed => '无法打开入门样片。';

  @override
  String get homeEntrySampleTitle => '跟入门样片学一句';

  @override
  String get homeEntrySampleHint => '3 句精选高频日常表达，60 秒内完成第一次开口。';

  @override
  String get homeEntryCraftTitle => '有句话想用英语说';

  @override
  String get homeEntryCraftHint => '直接进入 Craft 随口练，无需准备任何视频或音频素材。';

  @override
  String get homeEntryOwnMediaTitle => '导入自己的视频/音频';

  @override
  String get homeEntryOwnMediaHint => '选择本地文件或 YouTube 链接，配好字幕即可开始跟读。';

  @override
  String get craftFromPlayerLabel => '来自播放器';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return '来自播放器 · 第 $lineNumber 句';
  }

  @override
  String get craftBackToPlayer => '返回播放器';

  @override
  String get craftUseBorrowedLine => '使用这一句';

  @override
  String get playerMoreCraftCurrentLine => '在 Craft 中练习此句';

  @override
  String get todayFiveOverline => '今日 5 分钟';

  @override
  String get todayFiveTitle => '每日轻量化开口练习';

  @override
  String get todayFiveStartAction => '开始今日 5 分钟';

  @override
  String todayFiveLineCount(int count) {
    return '$count 句';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '昨天 $count 句';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '待巩固 $count 句';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '新表达 $count 句';
  }

  @override
  String todayFiveMixSample(int count) {
    return '样片 $count 句';
  }

  @override
  String get todayFiveSampleFallbackHint => '暂无练习记录，先用 3 句精选日常样片开始开口。';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => '昨天表达';

  @override
  String get todayFiveSlotStruggle => '上次卡壳';

  @override
  String get todayFiveSlotFresh => '新表达';

  @override
  String get todayFiveSlotSample => '入门样片';

  @override
  String get todayFiveListenOnlyToggle => '仅听模式';

  @override
  String get todayFiveListenOnlyHint => '不便开口时可先听一遍，然后标记完成。';

  @override
  String get todayFiveSpeakingHint => '大声跟读 1 到 2 遍后进入下一句。';

  @override
  String todayFivePreviousScore(int score) {
    return '上次得分：$score';
  }

  @override
  String get todayFiveOpenSample => '打开样片';

  @override
  String get todayFiveOpenInCraft => '在 Craft 中打开';

  @override
  String get todayFiveOpenInPlayer => '在播放器中打开';

  @override
  String get todayFiveSkipAction => '跳过';

  @override
  String get todayFiveMarkDoneAction => '完成 · 下一句';

  @override
  String get todayFiveMarkListenedAction => '已听 · 下一句';

  @override
  String get todayFiveSummaryTitle => '今日 5 分钟已完成';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return '用时 $elapsed，明天继续保持。';
  }

  @override
  String get todayFiveSummaryPracticed => '已开口';

  @override
  String get todayFiveSummaryListened => '仅听';

  @override
  String get todayFiveSummarySkipped => '跳过';

  @override
  String get todayFiveSummaryDoneAction => '返回首页';

  @override
  String get highlightsToggleLabel => '精选';

  @override
  String get highlightsTitle => '精选';

  @override
  String highlightsBatchCounter(int current, int total) {
    return '$current / $total';
  }

  @override
  String get highlightsNextBatch => '换一批';

  @override
  String get highlightsBackToTranscript => '字幕';

  @override
  String get highlightsLoading => '正在挑选精选表达…';

  @override
  String get highlightsEmpty => '这段字幕暂无精选表达。';

  @override
  String get highlightsErrorTitle => '暂时无法加载精选';

  @override
  String get highlightsErrorHint => '请稍后再试。';

  @override
  String get highlightsSignInHint => '登录后即可查看字幕精选。';

  @override
  String get highlightsSelectTooltip => '选中以保存片段';

  @override
  String clipSelectedCount(int count) {
    return '已选 $count 句';
  }

  @override
  String get clipClearSelection => '清除';

  @override
  String get clipSaveAction => '保存片段';

  @override
  String get clipSaving => '保存中…';

  @override
  String get clipSavedSuccess => '已保存片段到媒体库。';

  @override
  String get clipSaveFailed => '保存片段失败，请重试。';

  @override
  String get clipSaveFfmpegMissing => '当前设备音频工具不可用。';

  @override
  String get clipSaveSourceUnavailable => '仅支持从本地或云端媒体库文件保存片段。';

  @override
  String get clipSaveSignInRequired => '登录后即可保存片段到媒体库。';

  @override
  String get remixAction => '换我来说';

  @override
  String get remixSheetTitle => '换我来说';

  @override
  String get remixInputHint => '用你自己的话表达或改写这个意思…';

  @override
  String get remixSubmitAction => '改写';

  @override
  String get remixStreaming => '润色中…';

  @override
  String get remixVariantNatural => '自然';

  @override
  String get remixVariantConcise => '简洁';

  @override
  String get remixVariantFormal => '正式';

  @override
  String get remixPlayAudio => '播放';

  @override
  String get remixStopAudio => '停止';

  @override
  String get remixSignInRequired => '登录后即可使用「换我来说」。';

  @override
  String get remixFailed => '生成改写失败，请重试。';

  @override
  String get remixAudioUnavailable => '音频暂不可用。';

  @override
  String get todayFiveBlindRecallPromptHint => '先凭记忆说出来，再翻开核对。';

  @override
  String get todayFiveBlindRecallHiddenLabel => '目标表达已隐藏';

  @override
  String get todayFiveBlindRecallHintAction => '提示';

  @override
  String todayFiveBlindRecallChunkHint(String chunk) {
    return '常用语块：$chunk';
  }

  @override
  String get todayFiveBlindRecallPeekAction => '看答案';

  @override
  String get todayFiveBlindRecallRecordAction => '录音';

  @override
  String get todayFiveBlindRecallStopRevealAction => '停止并显示';

  @override
  String get todayFiveBlindRecallPlayTakeAction => '回听录音';

  @override
  String get todayFiveBlindRecallStopTakeAction => '停止回听';

  @override
  String get todayFiveBlindRecallRetryAction => '再试一次';

  @override
  String get todayFiveBlindRecallRememberedAction => '记住了';

  @override
  String get todayFiveBlindRecallMicUnavailable => '麦克风不可用，可直接查看答案或切换为仅听模式。';

  @override
  String get speechDnaTitle => '发音体检';

  @override
  String get speechDnaOverline => '发音练习';

  @override
  String get speechDnaEntryTitle => '发音体检';

  @override
  String get speechDnaEntrySubtitle => '一次专注打磨一个音素';

  @override
  String get speechDnaHomeReadyTitle => '本周重点音已就绪';

  @override
  String get speechDnaHomeContinueTitle => '继续发音体检';

  @override
  String speechDnaHomeTargetHint(String phoneme) {
    return '重点音素 $phoneme';
  }

  @override
  String get speechDnaHomeOpenAction => '打开体检';

  @override
  String get speechDnaInsufficientTitle => '正在积累发音样本';

  @override
  String get speechDnaInsufficientBody => '继续练习几句跟读，样本充足后将自动解锁发音体检。';

  @override
  String speechDnaInsufficientProgress(int current, int required) {
    return '已完成 $current / $required 个样本';
  }

  @override
  String get speechDnaInsufficientBack => '继续练习';

  @override
  String get speechDnaFocusOverline => '当前重点';

  @override
  String speechDnaFocusSamples(int count) {
    return '$count 个样本';
  }

  @override
  String speechDnaEwmaScore(String score) {
    return '均分 $score';
  }

  @override
  String get speechDnaWeakWordsHeading => '需加强的单词';

  @override
  String get speechDnaStartRoundAction => '开始体检';

  @override
  String get speechDnaNewRoundAction => '开始新一轮体检';

  @override
  String get speechDnaDrillsHeading => '针对性练习';

  @override
  String speechDnaDrillProgress(int done, int total) {
    return '$done / $total';
  }

  @override
  String speechDnaDrillNumber(int number) {
    return '练习 $number';
  }

  @override
  String get speechDnaDrillMarkDone => '标记完成';

  @override
  String get speechDnaDrillDone => '已完成';

  @override
  String get speechDnaRetestHeading => '新句复测';

  @override
  String get speechDnaRetestHint => '朗读这句全新例句，感受当前发音变化。';

  @override
  String get speechDnaRetestScoreLabel => '分数（可选）';

  @override
  String get speechDnaRetestScoreHint => '0–100';

  @override
  String get speechDnaRetestFinishAction => '完成体检';

  @override
  String get speechDnaRoundCompletedLabel => '已完成';

  @override
  String get speechDnaSaveToCraftAction => '保存到 Craft';

  @override
  String get speechDnaSavedToCraft => '已保存到 Craft';

  @override
  String get speechDnaOpenCraftAction => '打开 Craft';

  @override
  String get speechDnaSaveToCraftFailed => '无法保存到 Craft，请重试。';

  @override
  String get speechDnaHistoryHeading => '前后对比';

  @override
  String get speechDnaHistoryEmpty => '完成后的发音体检记录会显示在这里。';

  @override
  String get speechDnaBeforeLabel => '练习前';

  @override
  String get speechDnaAfterLabel => '练习后';

  @override
  String get speechDnaPlayAudioTooltip => '播放录音';

  @override
  String get speechDnaPauseAudioTooltip => '暂停录音';

  @override
  String get speechDnaAudioError => '音频不可用';

  @override
  String get speechDnaActionFailed => '更新体检失败，请重试。';

  @override
  String get speechDnaLoadFailed => '无法加载发音体检。';

  @override
  String get craftCapturePause => '暂停';

  @override
  String get craftCaptureResume => '继续';

  @override
  String get craftSlideLeftToLock => '左滑锁定';

  @override
  String get craftReleaseToLock => '松开继续录音';

  @override
  String craftLiveAsrCreditsEstimate(String credits) {
    return '约 $credits 额度';
  }

  @override
  String get craftVoiceExtendLimitHint => '升级套餐可支持最长 10 分钟口述。';

  @override
  String get craftReviewBeforeTranslatingToggle => '翻译前先确认';

  @override
  String get craftDraftReviewTitle => '生成前确认';

  @override
  String get craftDraftReviewShortDescription => '在翻译和合成前确认文字，并可补充语境或语气。';

  @override
  String get craftDraftReviewLongDescription =>
      '这段内容超过单张短卡片长度。可翻译保存到音频库跟读，或提炼 3–5 张重点卡片。';

  @override
  String get craftDraftCleanedLabel => '整理后文稿';

  @override
  String get craftDraftRawToggle => '查看原始转写';

  @override
  String get craftDraftUseRaw => '使用原始转写';

  @override
  String get craftContextNoteLabel => '语境 / 语气（可选）';

  @override
  String get craftContextNotePlaceholder => '例如：Slack 上发给主管，语气礼貌简短';

  @override
  String get craftContextChipCasual => '轻松口语';

  @override
  String get craftContextChipWorkplace => '职场沟通';

  @override
  String get craftContextChipPolite => '礼貌委婉';

  @override
  String get craftContextChipInterview => '面试表达';

  @override
  String get craftContextChipPresentation => '演讲汇报';

  @override
  String get craftAdjustChipPolite => '更礼貌';

  @override
  String get craftAdjustChipCasual => '更随意';

  @override
  String get craftAdjustChipConcise => '更简洁';

  @override
  String craftEstimateCardCredits(int credits) {
    return '预计 $credits 额度';
  }

  @override
  String craftEstimateLibraryCredits(int credits) {
    return '音频库跟读：约 $credits 额度';
  }

  @override
  String craftEstimateExtractCredits(int credits) {
    return '提炼卡片：约 $credits 额度';
  }

  @override
  String get craftDraftConfirmCraftCta => '确认并生成';

  @override
  String get craftDraftTranslateToLibraryCta => '翻译并保存到音频库';

  @override
  String get craftDraftExtractCardsCta => '提炼重点卡片 (3–5)';

  @override
  String get craftReRewriteWaiverBadge => '5 分钟内首次调整免费';

  @override
  String get craftRewriting => '重新生成中…';

  @override
  String get craftSaveAndRewrite => '重新生成';

  @override
  String get craftPreparingDraftStatus => '正在整理草稿…';

  @override
  String get craftTranslatingLongText => '正在翻译长文本…';

  @override
  String get craftSynthesizingLongAudio => '正在为音频库合成语音…';

  @override
  String craftExtractedCardsSuccess(int count) {
    return '已从草稿提炼 $count 张卡片。';
  }

  @override
  String craftLongPassageTooLongHint(int max) {
    return '长文本超过 $max 字上限，请精简后再继续。';
  }

  @override
  String get craftComposerDictationFailed => '语音听写失败，请重试。';

  @override
  String get craftUploadingLongAudio => '正在上传录音…';

  @override
  String get craftTranscribingLongAudio => '正在转录长录音…';

  @override
  String get craftLongAudioUploadFailed => '上传或转录失败，无需重录，可直接重试。';

  @override
  String get craftRetryUpload => '重试上传';

  @override
  String get craftDiscardUpload => '丢弃';
}
