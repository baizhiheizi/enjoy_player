// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => 'ライブラリ';

  @override
  String get librarySourceLocal => '地元';

  @override
  String get librarySourceCloud => '雲';

  @override
  String get librarySourceCloudEyebrow => '雲';

  @override
  String get librarySourceSwitchSemantics => 'ライブラリソース';

  @override
  String get librarySourceToggleToCloud => 'クラウドに切り替える';

  @override
  String get librarySourceToggleToLocal => 'ローカルに切り替える';

  @override
  String get homeTitle => 'ホーム';

  @override
  String get homeRecentMedia => '最近のメディア';

  @override
  String get homeGreetingMorning => 'おはよう';

  @override
  String get homeGreetingAfternoon => 'こんにちは';

  @override
  String get homeGreetingEvening => 'こんばんは';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting、$name';
  }

  @override
  String get homeEmptyTitle => '最近のメディアはありません';

  @override
  String get homeContinuePracticing => '練習を続ける';

  @override
  String homeContinueProgressSemantics(int percent) {
    return '$percent パーセント完了';
  }

  @override
  String homeContinueOpenSemantics(String title) {
    return '練習を続けてください、$title';
  }

  @override
  String get homeEmptyHint => 'メディアをインポートするか、ここにファイルをドロップして開始します。';

  @override
  String get libraryTabAudio => 'オーディオ';

  @override
  String get libraryTabVideo => 'ビデオ';

  @override
  String get libraryEmptyAudioTitle => '音声が見つかりませんでした';

  @override
  String get libraryEmptyAudioHint => 'ライブラリにはオーディオ コンテンツが含まれていません。';

  @override
  String get libraryEmptyVideoTitle => '動画が見つかりませんでした';

  @override
  String get libraryEmptyVideoHint => 'ライブラリにはビデオ コンテンツが含まれていません。';

  @override
  String get librarySearchNoMatchesTitle => '一致しません';

  @override
  String get librarySearchNoMatchesHint => 'ライブラリにはこの検索に一致するものはありません。';

  @override
  String get librarySearchHint => 'ライブラリを検索する';

  @override
  String get librarySearchClear => '検索をクリア';

  @override
  String get libraryDeleteFailed => 'このアイテムを削除できませんでした。もう一度やり直してください。';

  @override
  String get transcriptAccessibilityTranscriptList => '成績証明書';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time。 $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => '現在の再生行。';

  @override
  String get transcriptAccessibilityEchoRegion => 'エコー練習領域。';

  @override
  String get transcriptAccessibilityEchoCurrentLine => '現在のエコー ライン。';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の録音',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => 'トランスクリプトは利用できません';

  @override
  String get transcriptErrorFriendlyHint =>
      '別の字幕トラックを選択するか、ファイルをインポートしてみてください。';

  @override
  String get transcriptErrorYoutubeHint =>
      'この動画の字幕を読み込めませんでした。接続を確認して再試行してください（字幕がない動画もあります）。';

  @override
  String get transcriptFetchingSubtitles => '字幕を取得中…';

  @override
  String get asrStatusExtracting => '音声を抽出中…';

  @override
  String get asrStatusUploading => '音声をアップロードしています…';

  @override
  String get asrLanguageTitle => '話し言葉';

  @override
  String get asrLanguageAutoDetect => '言語を自動検出';

  @override
  String get asrStatusRecognizing => '認識中…';

  @override
  String get asrStatusPolling => '文字起こし中…';

  @override
  String get asrStatusSaving => '保存中…';

  @override
  String get asrStatusSuccess => '転写準備完了';

  @override
  String get asrStatusCancelled => 'キャンセル';

  @override
  String get asrErrorGeneric => 'トランスクリプトを生成できませんでした';

  @override
  String get asrErrorFfmpegUnavailable => 'このデバイスでは音声抽出は利用できません';

  @override
  String get asrErrorFfmpegUnavailableHint =>
      'ffmpeg をインストールするか、別のビデオ ファイルを使用してください。';

  @override
  String get asrErrorNoAudioTrack => 'このファイルには文字起こしする音声がありません';

  @override
  String get asrErrorExtractionFailed => '音声を抽出できませんでした。もう一度試してください。';

  @override
  String get asrErrorFileTooLarge => 'このファイルは大きすぎて転写できません';

  @override
  String get asrErrorUnsupportedSource => 'このソースはサポートされていません';

  @override
  String get asrErrorUnsupportedMedia => 'この音声形式は長い文字起こしにはサポートされていません';

  @override
  String get asrErrorProviderTimeout => '文字起こしがタイムアウトしました。もう一度試してください。';

  @override
  String get asrErrorProviderRetryable => '転写に失敗しました。もう一度試してください。';

  @override
  String get asrErrorByokMissing => 'AI プロバイダーをセットアップしてトランスクリプトを生成する';

  @override
  String get asrErrorByokMissingHint => '[設定] → [AI プロバイダー] を開いて資格情報を追加します。';

  @override
  String get asrErrorCreditsExhausted => 'Enjoy クレジットをすべて使い切りました';

  @override
  String get asrErrorCreditsExhaustedHint =>
      'トランスクリプトを継続的に生成するには、プランをアップグレードしてください。';

  @override
  String get asrErrorProviderAuth =>
      'AI プロバイダーがこれらの認証情報を拒否しました。 「設定」→「AI プロバイダー」を開いてキーを確認します。';

  @override
  String get asrErrorSessionExpired => 'セッションの有効期限が切れました。再度サインインしてください。';

  @override
  String get asrErrorRateLimited => 'リクエストが多すぎます。しばらく待ってから、もう一度試してください。';

  @override
  String get asrErrorServiceUnavailable =>
      '文字起こしサービスは一時的にご利用いただけません。後でもう一度試してください。';

  @override
  String get asrErrorNetwork => 'ネットワークエラー。接続を確認して再試行してください。';

  @override
  String get asrErrorNoSpeech => 'この音声では音声が検出されませんでした';

  @override
  String get asrLongMediaConfirmTitle => 'しばらく時間がかかる場合があります';

  @override
  String asrLongMediaConfirmBody(int minutes) {
    return '$minutes 分の音声のトランスクリプトを生成するには数分かかり、大量のクレジットを消費する場合があります。続く？';
  }

  @override
  String get asrLongMediaConfirmContinue => '続く';

  @override
  String get asrLongMediaConfirmCancel => 'キャンセル';

  @override
  String get actionOpenFiles => 'ファイルを開く';

  @override
  String get actionImport => '輸入';

  @override
  String get importFromFile => 'ファイルから…';

  @override
  String get importFromYoutube => 'YouTube URLより…';

  @override
  String get discoverTitle => 'ディスカバー';

  @override
  String get discoverBrowseAction => '閲覧する 発見する';

  @override
  String get discoverRecommendedHeading => '推奨';

  @override
  String get discoverSubscriptionsHeading => '定期購入';

  @override
  String get discoverTimelineHeading => '最近のアップロード';

  @override
  String get discoverSubscribeTitle => 'チャンネル登録する';

  @override
  String get discoverSubscribeHint => 'YouTube チャンネル URL または @handle を貼り付けます。';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => '購読する';

  @override
  String get discoverSubscribed => 'チャンネル登録しました';

  @override
  String get discoverSubscribedLabel => '購読しました';

  @override
  String get discoverSubscribeFailed => 'そのチャンネルを購読できませんでした。';

  @override
  String get discoverUnsubscribeAction => '購読を解除する';

  @override
  String get discoverUnsubscribed => 'チャンネル登録を解除しました';

  @override
  String get discoverViewFeed => 'フィードを見る';

  @override
  String get discoverAddToLibrary => 'ライブラリに追加';

  @override
  String get discoverAddedToLibrary => 'ライブラリに追加されました';

  @override
  String get discoverAddFailed => 'このビデオを追加できませんでした。';

  @override
  String get discoverInLibrary => '図書館内';

  @override
  String get discoverPlay => '遊ぶ';

  @override
  String get discoverFeedEmptyTitle => 'フィードにまだ動画がありません';

  @override
  String get discoverFeedEmptyHint => 'チャンネルに登録し、更新して最近のアップロードを読み込みます。';

  @override
  String get discoverFeedErrorTitle => 'フィードを読み込めませんでした';

  @override
  String get discoverFeedErrorHint => '接続を確認して、もう一度試してください。';

  @override
  String get discoverRetry => 'リトライ';

  @override
  String get discoverRefreshPartialFailed => '一部のチャンネル フィードを更新できませんでした。';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件のチャンネル',
    );
    return '$_temp0を更新できませんでした: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return '$nameをリフレッシュできませんでした。';
  }

  @override
  String get discoverRecommendedLoadFailed => '推奨チャンネルを読み込めませんでした。';

  @override
  String get discoverSubscriptionsLoadFailed => 'サブスクリプションを読み込めませんでした。';

  @override
  String get discoverNoSubscriptionsHint => '推奨チャンネルに登録するか、チャンネル URL を貼り付けます。';

  @override
  String get discoverManageChannels => 'チャンネルの管理';

  @override
  String get discoverFilterAll => '全て';

  @override
  String get discoverYourChannelsHeading => 'あなたのチャンネル';

  @override
  String get discoverRecommendedAllSubscribed => 'すべてのおすすめチャンネルに登録されています。';

  @override
  String get discoverSourceNotFound => 'この YouTube ソースが見つかりませんでした。';

  @override
  String get discoverSourceUnavailable => 'このソースはもう利用できません (削除または非公開)。';

  @override
  String get discoverNetworkError => 'インターネット接続がありません。ネットワークを確認して、もう一度試してください。';

  @override
  String get discoverWorkerError => 'フィード サーバーに到達できませんでした。後でもう一度試してください。';

  @override
  String get discoverInvalidUrl =>
      '有効な YouTube URL を読み取れませんでした。チャンネル、@ハンドル、またはプレイリストのリンクを試してください。';

  @override
  String get discoverAlreadySubscribed => 'すでにこのソースを購読しています。';

  @override
  String get discoverSourceTypeChannel => 'チャネル';

  @override
  String get discoverSourceTypePlaylist => 'プレイリスト';

  @override
  String get youtubeImportTitle => 'YouTube ビデオをインポートする';

  @override
  String get youtubeImportHint => 'YouTube リンクまたはビデオ ID を貼り付けます';

  @override
  String get youtubeImportInvalid => '有効な YouTube ビデオ ID を読み取れませんでした。';

  @override
  String get youtubeImporting => 'ビデオを追加中…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTubeアカウント';

  @override
  String get youtubeOpenInBrowser => 'ブラウザで開く';

  @override
  String get youtubeLoginClose => '近い';

  @override
  String get youtubeLoginScreenTitle => 'YouTube サインイン';

  @override
  String get youtubeLogout => 'サインアウト (Cookie をクリア)';

  @override
  String get youtubeUnavailableOnDevice => 'YouTube はこのデバイスでは利用できません。';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'YouTube 再生ランタイムはこのデバイスにインストールされていません。';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      'このデバイスで YouTube の再生を開始できませんでした。';

  @override
  String get youtubeUnavailableCodecsMissing =>
      'このデバイスには YouTube ビデオ コーデックがありません。 GStreamer プラグイン (gst-plugins-good、gst-plugins-bad、gst-libav) をインストールし、アプリを再起動します。';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      'このビルドでは YouTube の再生が無効になっています。';

  @override
  String get youtubeTapToPlayHint => '動画をタップして再生します';

  @override
  String get youtubeVideoStallRelaunch =>
      'この GPU は YouTube ビデオをレンダリングできません。アプリを再起動して、ソフトウェア レンダリングでビデオを復元します。';

  @override
  String get searchHint => '検索';

  @override
  String get transportRepeat => '繰り返す';

  @override
  String get transportFullscreen => '全画面表示';

  @override
  String get transportExitFullscreen => '全画面表示を終了する';

  @override
  String get transportMore => 'もっと';

  @override
  String get transportCollapse => 'プレーヤーを折りたたむ';

  @override
  String get settingsTitle => '設定';

  @override
  String get importMedia => 'メディアをインポートする';

  @override
  String get importingMedia => 'メディアをインポート中…';

  @override
  String get importMediaFailed => 'このファイルをインポートできませんでした。';

  @override
  String get importUnsupportedFileType =>
      'このファイル形式はサポートされていません。オーディオまたはビデオ ファイルを選択します。';

  @override
  String get noMediaYet => 'まだメディアがありません';

  @override
  String get tapImportToAdd => 'ツールバーからオーディオまたはビデオをインポートします。';

  @override
  String get navMainLabel => 'プライマリナビゲーション';

  @override
  String get miniPlayerMediaVideo => 'ビデオ';

  @override
  String get miniPlayerMediaAudio => 'オーディオ';

  @override
  String get retry => 'リトライ';

  @override
  String get settingsSectionAppearance => '外観';

  @override
  String get settingsAppearanceSubtitle => 'テーマはシステム設定に従います。';

  @override
  String get settingsSectionAbout => 'について';

  @override
  String get settingsAboutSubtitle => 'Enjoy Player — ローカルトランスクリプトとシャドウリーディング。';

  @override
  String get settingsThemeRowTitle => 'テーマ';

  @override
  String get settingsThemeDarkLocked => 'システムの外観に従います。';

  @override
  String get settingsThemeSystem => 'システム';

  @override
  String get settingsThemeLight => 'ライト';

  @override
  String get settingsThemeDark => '暗い';

  @override
  String get play => '遊ぶ';

  @override
  String get pause => '一時停止';

  @override
  String get previousLine => '前の行';

  @override
  String get nextLine => '次の行';

  @override
  String get replayLine => 'リプレイライン';

  @override
  String get echoMode => 'エコーモード';

  @override
  String get playerListenModeTitle => '聞く';

  @override
  String get playerDockHideText => 'テキストを隠す';

  @override
  String playerDockLinePosition(int line, int total) {
    return '$total の行 $line';
  }

  @override
  String get playerDockLooping => '· ループ';

  @override
  String playerDockLinesSpanPosition(int start, int end, int total) {
    return '$total の $start ～ $end 行';
  }

  @override
  String get exitEchoMode => 'エコーモードを終了する';

  @override
  String get transcript => '成績証明書';

  @override
  String get transcriptNowReading => '今読んでいます';

  @override
  String get playerTranscriptResizeHint => 'ドラッグしてトランスクリプトパネルのサイズを変更します';

  @override
  String get importSubtitle => '字幕をインポートする';

  @override
  String get noTranscript => 'トランスクリプトはまだありません';

  @override
  String get transcriptEmptyOverline => '成績証明書';

  @override
  String get transcriptEmptyGenerateDesc => 'この項目のスピーチを書き起こします。クレジットを使用します。';

  @override
  String get transcriptEmptyExtractDesc => 'ファイル内に字幕トラックがある場合は、それを使用します。';

  @override
  String get transcriptEmptyImportDesc =>
      '.srt または .vtt ファイルをインポートし、その言語を選択します。';

  @override
  String get importSrtOrVtt => '.srt または .vtt ファイルをインポートします。';

  @override
  String get loading => '読み込み中…';

  @override
  String get error => 'エラー';

  @override
  String get playerOpenGenericError => 'このアイテムを開けませんでした。';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => 'スピード';

  @override
  String get volume => '音量';

  @override
  String get transportMute => 'ミュート';

  @override
  String get transportUnmute => 'ミュートを解除する';

  @override
  String get repeatNone => 'リピートオフ';

  @override
  String get repeatSegment => 'セグメントのリピート';

  @override
  String get settingsPlaceholder => 'プレイヤーの設定がここに表示されます。';

  @override
  String get subtitles => '字幕';

  @override
  String get subtitlesPrimary => '主要な';

  @override
  String get subtitlesTranslation => '翻訳（オプション）';

  @override
  String get subtitlesNone => 'なし';

  @override
  String get subtitlesNotSelected => '未選択';

  @override
  String get subtitlesImportFile => '字幕ファイルをインポートします…';

  @override
  String get subtitlesDeleteTrack => 'トラックの削除';

  @override
  String get importSubtitleSuccess => '字幕をインポートしました';

  @override
  String get noTranscriptHint =>
      '字幕ファイルを追加したり、埋め込まれたキャプションを抽出したり、AI トランスクリプトを作成したりできます。';

  @override
  String get noTranscriptHintRemote =>
      'クラウド キャプションは、利用可能な場合には自動的に読み込まれます。 CC メニューを開いて更新します。';

  @override
  String get transcriptEmptyExtract => '抽出する';

  @override
  String get transcriptEmptyAddSubtitle => 'サブタイトルを追加する';

  @override
  String get transcriptEmptyGenerate => 'AI トランスクリプト';

  @override
  String get subtitlesGenerate => 'AI トランスクリプト';

  @override
  String get subtitlesRegenerate => 'トランスクリプトを再生成する';

  @override
  String get subtitlesExtractEmbedded => '埋め込まれた字幕を抽出する';

  @override
  String get subtitlesRefreshCloud => 'クラウドからトランスクリプトを更新する';

  @override
  String get subtitlesImportLanguageTitle => '字幕言語';

  @override
  String get subtitlesImportLanguageHint =>
      'BCP-47 コード (例: en、zh-TW)。不明な場合は und を使用します。';

  @override
  String get subtitlesImportLanguageFieldLabel => '言語コード';

  @override
  String get subtitlesProviderOfficial => '正式';

  @override
  String get subtitlesProviderAuto => '自動';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => 'ユーザー';

  @override
  String get subtitlesAutoTranslate => '自動翻訳';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return '$languageへ';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => 'この行を再翻訳します';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      '主なサブタイトルが変更されました。自動変換は新しいプライマリから再構築されます。';

  @override
  String get subtitlesAutoTranslateLineFailed => 'この行を翻訳できませんでした';

  @override
  String get subtitlesAutoTranslatePendingLine => '翻訳中…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut =>
      '自動翻訳を使用するにはサインインしてください。';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      '母国語が主な字幕と一致する場合、自動翻訳は必要ありません。';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary => '最初に主なサブタイトルを選択します。';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      '翻訳するにはクレジットが足りません。サブスクリプションを確認してください。';

  @override
  String get subtitlesExtractNoTracks =>
      'このファイルには埋め込み字幕トラックはありません (ビデオとオーディオのみ)。別の .srt または .vtt がある場合は、ファイルのインポートを使用します。';

  @override
  String subtitlesExtractedCount(int count) {
    return '$count 字幕トラックが抽出されました。';
  }

  @override
  String get subtitlesRefreshDone => 'クラウドから更新されたトランスクリプト。';

  @override
  String get transcriptDownloadDialogTitle => 'トランスクリプトをダウンロードする';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip 字幕ファイル (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT 字幕ファイル (.vtt)';

  @override
  String get transcriptDownloadEmpty => 'ダウンロードするトランスクリプトはまだありません。';

  @override
  String get transcriptDownloadSuccess => 'トランスクリプトがダウンロードされました。';

  @override
  String get transcriptDownloadError => 'トランスクリプトをダウンロードできませんでした。';

  @override
  String get subtitlesNoPlayableUri => 'このアイテムの再生可能なファイルを解決できませんでした。';

  @override
  String get expandEchoBackward => 'エコーを後方に展開する';

  @override
  String get expandEchoForward => 'エコーを前方に展開する';

  @override
  String get shrinkEchoBackward => 'エコーを後方に縮小';

  @override
  String get shrinkEchoForward => 'エコーを前方に縮小';

  @override
  String echoLoopCaptionLine(String range, String seconds) {
    return 'ループ・ライン $range・$seconds S';
  }

  @override
  String echoLoopCaptionLines(String range, String seconds) {
    return 'ループ・ライン $range・$seconds S';
  }

  @override
  String echoLoopCaptionRecording(int count) {
    return '録音テイク $count';
  }

  @override
  String get shadowReadingTitle => '影読み';

  @override
  String get shadowReadingHint =>
      'このセグメントに沿って話す練習をしてください。自分の声を録音し、ピッチを基準と比較します。';

  @override
  String get shadowReadingReferenceSnippet => '参照';

  @override
  String get pitchContourTitle => 'ピッチコンター';

  @override
  String get pitchContourError => 'このセグメントのピッチを分析できませんでした。';

  @override
  String get pitchContourWaveform => '波形';

  @override
  String get pitchContourReference => 'オリジナルピッチ';

  @override
  String get pitchContourUser => 'あなたの提案';

  @override
  String get pitchContourAnalyzing => 'ピッチを分析中…';

  @override
  String get shadowRecordingExisting => '保存されたテイク';

  @override
  String get shadowRecordingEmpty => 'このセグメントの録画はまだありません。';

  @override
  String get shadowRecordingTake => '取る';

  @override
  String get shadowTakesLabel => 'かかる';

  @override
  String get shadowTakesEmptyPrefix => 'このセグメントの録画はまだありません。プレス';

  @override
  String get shadowTakesEmptySuffix => 'そして言い返します。';

  @override
  String get shadowRecordingPlay => '遊ぶ';

  @override
  String get shadowRecordingPause => '一時停止';

  @override
  String get shadowRecordingChooseTake => 'スイッチテイク';

  @override
  String get shadowRecordingDelete => '消去';

  @override
  String get shadowRecordingDeleteConfirmTitle => 'このテイクを削除しますか?';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '$takeLabel は完全に削除されます。これを元に戻すことはできません。';
  }

  @override
  String get shadowRecordingRecord => '記録';

  @override
  String get shadowRecordingStop => '停止';

  @override
  String get shadowRecordingMicDenied => '録音するにはマイクの許可が必要です。';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return '録音を保存できませんでした: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint => 'Enjoy AI を選択するか、独自の API キーを持参してください。';

  @override
  String get settingsAiProvidersTileTitle => 'AIプロバイダー';

  @override
  String get settingsAiProvidersTileSubtitle =>
      'デフォルトで Enjoy AI、または機能ごとに独自のキーを使用';

  @override
  String get settingsAiProvidersTitle => 'AIプロバイダー';

  @override
  String get settingsAiProvidersSubtitle =>
      'Enjoy Player が機能ごとに AI を呼び出す方法を設定します。';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API キーはこのデバイスにのみ安全に保存され、Enjoy クラウドに同期されることはありません。';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => 'API キー';

  @override
  String get settingsAiProvidersModalityLlm => '言語モデル';

  @override
  String get settingsAiProvidersModalityLlmHint => 'チャット、翻訳、辞書、文脈翻訳';

  @override
  String get settingsAiProvidersModalityAsr => '音声認識';

  @override
  String get settingsAiProvidersModalityAsrHint => '音声をテキストに書き写す';

  @override
  String get settingsAiProvidersModalityTts => 'テキスト読み上げ';

  @override
  String get settingsAiProvidersModalityTtsHint => 'テキストから音声を合成する';

  @override
  String get settingsAiProvidersModalityAssessment => '発音評価';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'Azure Speech を使用してシャドウリーディング テイクをスコアリングする';

  @override
  String get settingsAiProvidersLlmSpecLabel => 'プロトコル';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI対応';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => '人間互換性';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google対応';

  @override
  String get settingsAiProvidersPresetsLabel => 'プリセット';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'ベースURL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'APIキー';

  @override
  String get settingsAiProvidersApiKeyExistingHint => '保存されたキーを保持するには空白のままにします';

  @override
  String get settingsAiProvidersShowApiKey => 'APIキーを表示';

  @override
  String get settingsAiProvidersHideApiKey => 'APIキーを非表示にする';

  @override
  String get settingsAiProvidersModelLabel => 'モデル';

  @override
  String get settingsAiProvidersFetchModels => 'モデルのフェッチ';

  @override
  String get settingsAiProvidersFetchedModelsLabel => 'フェッチされたモデル';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      'モデルを取得できませんでした。ベースURLとAPIキーを確認してください。';

  @override
  String get settingsAiProvidersFetchModelsEmpty => 'このエンドポイントからモデルが返されませんでした。';

  @override
  String get settingsAiProvidersSave => '保存';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI プロバイダーの設定が保存されました。';

  @override
  String get settingsAiProvidersRemoveByok => 'BYOKを削除する';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'BYOK 資格情報を削除しますか?';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      'これにより、このデバイスに保存されている API キーが削除され、機能が Enjoy AI に戻ります。';

  @override
  String get settingsAiProvidersRemoveByokSuccess => 'BYOK 資格情報が削除されました。';

  @override
  String get settingsAiProvidersCancel => 'キャンセル';

  @override
  String get settingsAiProvidersComingSoon => 'この機能の BYOK 構成は近日公開予定です。';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel =>
      'Azure サブスクリプション キー';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure リージョン';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'イーストス';

  @override
  String get settingsAiProvidersSpeechKindLabel => 'ベンダー';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI ウィスパー';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'アズールスピーチ';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'ウィスパーモデル';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'ささやき-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTSモデル';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => '編集キー';

  @override
  String byokNotConfiguredMessage(String modality) {
    return '$modality には BYOK が選択されていますが、このデバイスには API キーが保存されていません。';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      '[設定] → [AI プロバイダー] を開いてキーを追加します。';

  @override
  String get byokValidationApiKeyRequired => 'APIキーが必要です。';

  @override
  String get byokValidationBaseUrlRequired => 'ベース URL は必須です。';

  @override
  String get byokValidationBaseUrlInvalid =>
      'ベース URL はパブリック HTTPS エンドポイントである必要があります。';

  @override
  String get byokValidationModelRequired => 'モデルは必須です。';

  @override
  String get byokValidationRegionRequired => 'Azure リージョンは必須です。';

  @override
  String get byokValidationApiSpecRequired => 'プロトコルの設定が不完全です。';

  @override
  String get byokValidationAzureKindRequired =>
      '評価 BYOK には Azure Speech が必要です。';

  @override
  String get settingsSectionRecording => '録音';

  @override
  String get settingsSectionRecordingHint => 'シャドウリーディングテイクに使用されるマイク。';

  @override
  String get settingsTranscriptEnrichmentTitle => 'クラフトワードのタイミングを豊かにする';

  @override
  String get settingsTranscriptEnrichmentSubtitle =>
      'オンにすると、Craft Save はデバイス上の位置合わせから単語と電話の時間を保存します。オフ (デフォルト) では、今日の合成ラインのタイミングが維持されます。';

  @override
  String get settingsTranscriptKaraokeTitle => '現在の単語を強調表示する';

  @override
  String get settingsTranscriptKaraokeSubtitle =>
      '単語のタイミングが存在する場合、話された単語を強調表示します。';

  @override
  String get settingsTranscriptIpaOverlayTitle => '発音を表示 (IPA)';

  @override
  String get settingsTranscriptIpaOverlaySubtitle =>
      '単語の下に IPA を表示します。タップして再生します。';

  @override
  String get transcriptDisplaySettingsTitle => 'トランスクリプト表示';

  @override
  String get transcriptIpaUnavailableHint => '最初に発音を生成します。';

  @override
  String get transcriptKaraokeUnavailableHint => '最初に単語のタイミングを生成します。';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      'カラオケにはローカル ファイルからの単語のタイミングが必要です。';

  @override
  String get transcriptEnrichOwnedTitle => '単語のタイミングと発音を生成する';

  @override
  String get transcriptEnrichOwnedSubtitle => 'このアイテムの音声を使用します。再生は引き続き可能です。';

  @override
  String get transcriptEnrichYoutubeTitle => '発音を生成する';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      'カラオケは引き続きご利用いただけません。ビデオはダウンロードされません。';

  @override
  String get transcriptEnrichCancel => '生成をキャンセルする';

  @override
  String get transcriptEnrichRetry => 'もう一度生成してみてください';

  @override
  String get transcriptEnrichFailed => '生成できませんでした。タップしてもう一度試してください。';

  @override
  String get transcriptEnrichWorking => '生成中…';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed/$total';
  }

  @override
  String get settingsRecordingMicTitle => 'マイクロフォン';

  @override
  String settingsRecordingMicAuto(String label) {
    return 'オート・$label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => '自動・システムデフォルト';

  @override
  String get settingsRecordingMicAutoShort => '自動';

  @override
  String get settingsRecordingMicEmpty => 'マイクが検出されませんでした';

  @override
  String get settingsRecordingMicAutoOption => '自動 (仮想マイクをスキップ)';

  @override
  String get settingsRecordingMicDialogTitle => 'マイクを選択してください';

  @override
  String get shadowRecordingSilentWarning =>
      'マイク信号が検出されませんでした。 [設定] → [録音] を開き、別のマイクを選択します。';

  @override
  String get shadowRecordingPlaybackFailed => 'このテイクは再生できませんでした。';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+$seconds 目標を上回りました';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '$target 秒目標を $elapsed 秒経過しました';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed / $target';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed';
  }

  @override
  String get shadowRecordingFileNotFound => '録画ファイルが見つかりませんでした。';

  @override
  String get hotkeysTitle => 'キーボードショートカット';

  @override
  String get hotkeysHintFooter => 'Shift+/ (?) を押してこのリストを開きます。';

  @override
  String get hotkeysCustomizedBadge => 'カスタム';

  @override
  String get hotkeysSectionKeyboard => 'キーボードショートカット';

  @override
  String get hotkeysResetBinding => 'リセット';

  @override
  String get hotkeysResetAll => 'すべてのショートカットをリセット';

  @override
  String get hotkeysResetAllConfirmTitle => 'すべてのショートカットをリセットしますか?';

  @override
  String get hotkeysResetAllConfirmMessage =>
      'これにより、すべてのショートカットがデフォルトのバインディングに復元されます。カスタム バインドを元に戻すことはできません。';

  @override
  String get hotkeysCaptureTitle => '新しいショートカットを押します';

  @override
  String get hotkeysCaptureHint => 'キーの組み合わせを押します。エスケープはキャンセルされます。';

  @override
  String get hotkeysConflictError => 'そのショートカットはすでに使用されています。';

  @override
  String get hotkeysScopeGlobal => 'グローバル';

  @override
  String get hotkeysScopePlayer => 'プレーヤー';

  @override
  String get hotkeysScopeLibrary => '図書館';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => 'モーダル';

  @override
  String get hotkeysDescHelp => 'キーボード ショートカットを表示する';

  @override
  String get hotkeysDescSearch => '検索を開く';

  @override
  String get hotkeysDescSettings => '設定を開く';

  @override
  String get hotkeysDescCraft => 'オープンクラフト';

  @override
  String get hotkeysDescTogglePlay => '再生/一時停止';

  @override
  String get hotkeysDescToggleExpand => 'プレーヤーの展開/折りたたみを切り替えます';

  @override
  String get hotkeysDescToggleFullscreen => '全画面表示の切り替え';

  @override
  String get hotkeysDescPrevLine => '前の行を再生';

  @override
  String get hotkeysDescNextLine => '次の行を再生';

  @override
  String get hotkeysDescReplayLine => '現在の行を再生する';

  @override
  String get hotkeysDescToggleEchoMode => 'エコーモードの切り替え';

  @override
  String get hotkeysDescToggleBlurPractice => 'ディクテーション (テキストを非表示)';

  @override
  String get hotkeysDescToggleRecording => '録音の開始/停止';

  @override
  String get hotkeysDescToggleAssessment => '発音評価の表示/非表示';

  @override
  String get hotkeysDescTogglePitchContour => 'ピッチコンターの表示/非表示';

  @override
  String get hotkeysDescPlayRecording => '録音の再生/一時停止';

  @override
  String get hotkeysDescSlowDown => '再生速度を遅くする';

  @override
  String get hotkeysDescSpeedUp => '再生速度を速くする';

  @override
  String get hotkeysDescExpandEchoBackward => '上の行をループに追加します';

  @override
  String get hotkeysDescExpandEchoForward => '以下の行をループに追加します';

  @override
  String get hotkeysDescShrinkEchoBackward => 'ループの最初の行を削除します';

  @override
  String get hotkeysDescShrinkEchoForward => 'ループの最後の行を削除します';

  @override
  String get hotkeysDescLibrarySearch => 'フォーカス検索';

  @override
  String get hotkeysDescCloseModal => 'オーバーレイを閉じる、全画面表示を終了する、または録画をキャンセルする';

  @override
  String get assessmentTitle => '発音評価';

  @override
  String get assessmentDescription => '読書に対する詳細なスコアリング。';

  @override
  String get assessmentRun => '発音評価を実行する';

  @override
  String get assessmentView => '発音評価を見る';

  @override
  String get assessmentReassess => '再評価';

  @override
  String get assessmentScoring => '採点中…';

  @override
  String get assessmentScoreAction => 'スコア';

  @override
  String get assessmentOverallScore => '総合スコア';

  @override
  String get assessmentAccuracy => '正確さ';

  @override
  String get assessmentCompleteness => '完全';

  @override
  String get assessmentFluency => '流暢さ';

  @override
  String get assessmentProsody => '韻律';

  @override
  String get assessmentPronunciationAnalysis => '発音分析';

  @override
  String get assessmentAccuracyScore => '精度スコア';

  @override
  String get assessmentSyllables => '音節';

  @override
  String get assessmentPhonemes => '音素';

  @override
  String get assessmentNoRecording => '録音ファイルが見つからないか空です。';

  @override
  String get assessmentNoResultSummary => 'このテイクの詳細なスコアはありません。';

  @override
  String assessmentRunFailed(String reason) {
    return '評価を実行できませんでした: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => '省略';

  @override
  String get assessmentErrorTypeInsertion => '挿入';

  @override
  String get assessmentErrorTypeMispronunciation => '発音の間違い';

  @override
  String get assessmentErrorTypeUnexpectedBreak => '予期せぬ休憩';

  @override
  String get assessmentErrorTypeMissingBreak => '休憩がありません';

  @override
  String get assessmentErrorTypeMonotone => '単調';

  @override
  String get assessmentErrorTypeCorrect => '正しい';

  @override
  String get assessmentErrorExplOmission => 'この単語は予期されましたが、検出されませんでした。';

  @override
  String get assessmentErrorExplInsertion => '参照にない余分な単語が検出されました。';

  @override
  String get assessmentErrorExplMispronunciation => 'この単語は間違って発音された可能性があります。';

  @override
  String get assessmentErrorExplUnexpectedBreak => 'この単語の前に予期しない一時停止が検出されました。';

  @override
  String get assessmentErrorExplMissingBreak => 'この単語の前に、予期された一時停止が検出されませんでした。';

  @override
  String get assessmentErrorExplMonotone => 'ピッチの変動は予想よりも低かったです。';

  @override
  String get assessmentErrorExplCorrect => 'この単語に関しては問題は検出されませんでした。';

  @override
  String get assessmentEmptyReference => '参照テキストが空です。';

  @override
  String get assessmentInvalidStored => '保存された評価データを読み取れませんでした。';

  @override
  String get authSignInTitle => 'Enjoyへようこそ';

  @override
  String get authSignInSubtitle =>
      'サインインしてライブラリを同期し、学習の進行状況を追跡し、中断したところから再開します。';

  @override
  String get authBrandHeadline => 'まずはオリジナルボイス。それでは、あなたのものです。';

  @override
  String get authBrandBody => '一行ずつ聞いて、すべての文をエコーし​​て、どれだけ近づいているかを聞いてください。';

  @override
  String get authSignInCta => '続く';

  @override
  String get authContinueWithGoogle => 'Google を続ける';

  @override
  String get authContinueWithApple => 'Apple で続行';

  @override
  String get authContinueWithEmail => 'メールで続行';

  @override
  String get authOtherSignInOptions => 'その他のサインイン オプション';

  @override
  String get authOrDivider => 'または';

  @override
  String get authEmailPrompt => 'ワンタイムコードをあなたのメールアドレスに送信します。';

  @override
  String get authEmailLabel => '電子メール';

  @override
  String get authEmailInvalid => '有効な電子メール アドレスを入力してください。';

  @override
  String get authSendOtp => 'コードを送信する';

  @override
  String get authOtpTitle => '確認コードを入力してください';

  @override
  String authOtpSentTo(String email) {
    return '$email にコードが送信されました';
  }

  @override
  String get authOtpLabel => '6桁のコード';

  @override
  String get authOtpInputSemantics => 'ワンタイムパスコード';

  @override
  String get authVerifyOtp => '確認する';

  @override
  String get authOtpResend => 'コードを再送信する';

  @override
  String authOtpResendIn(int seconds) {
    return '$seconds で再送信します';
  }

  @override
  String get authChangeEmail => 'メールアドレスを変更する';

  @override
  String get authOtpResumeTitle => 'サインインを完了する';

  @override
  String authOtpResumeSubtitle(String email) {
    return '$email に送信された確認コードを入力してください';
  }

  @override
  String get authOtpResumeAction => '検証を続ける';

  @override
  String get authWebSignInWaiting => 'ブラウザでサインインを完了してください…';

  @override
  String get authWaitingForApproval => 'サインインを終了しています…';

  @override
  String get authCancel => 'キャンセル';

  @override
  String get authSignedInSuccess => '正常にサインインしました';

  @override
  String get authReloadSignInPage => 'サインインページをリロードする';

  @override
  String get authOpenInSystemBrowser => 'システムブラウザで開く';

  @override
  String get authSignOut => 'サインアウト';

  @override
  String get profileTitle => 'プロフィール';

  @override
  String get profileRefreshTooltip => 'プロファイルを更新する';

  @override
  String get profileFieldName => 'ユーザー名';

  @override
  String get profileFieldEmail => '電子メール';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'ミックスインID';

  @override
  String get profileMixinNotLinked => 'リンクされていません';

  @override
  String get profileEditTitle => 'プロフィールの編集';

  @override
  String get profileEditEntry => 'プロフィールの編集';

  @override
  String get profileEditEntryHint => 'ユーザー名、アバター、アカウント ID';

  @override
  String get profileChangeAvatar => 'アバターの変更';

  @override
  String get profileAvatarTooLarge => 'アバターは 2 MB 以下である必要があります';

  @override
  String get profileAvatarUnsupportedType =>
      'アバターは JPEG、PNG、または WebP である必要があります';

  @override
  String get profileAvatarEmpty => 'アップロードする画像を選択してください';

  @override
  String get profileAvatarUploadFailed => 'アバターをアップロードできませんでした。もう一度やり直してください。';

  @override
  String get profileCopied => 'コピーされました';

  @override
  String get profileFieldGoal => '毎日の目標 (分)';

  @override
  String get profileFieldLearningLanguage => '言語の学習';

  @override
  String get profileFieldNativeLanguage => '母国語';

  @override
  String get profileFieldRequired => '必須';

  @override
  String get profileSave => '保存';

  @override
  String get profileSaveSuccess => 'プロファイルが保存されました';

  @override
  String get profileSubscriptionFree => '無料';

  @override
  String get profileSubscriptionPro => 'プロ';

  @override
  String profileCreditsAvailable(String available, String limit) {
    return '今日のクレジット: $available / $limit';
  }

  @override
  String get profileStatTodayTitle => '今日';

  @override
  String get profileStatWeekTitle => '今週';

  @override
  String get profileStatMonthTitle => '今月';

  @override
  String get profileSectionPractice => '練習する';

  @override
  String get profileSectionPracticeHint => 'アカウントから練習時間を同期';

  @override
  String get profileCreditsUsageTile => 'クレジットの使用量';

  @override
  String get profileCreditsUsageSubtitle => 'アカウントの AI クレジット消費を表示する';

  @override
  String get profileSectionAccount => 'アカウント';

  @override
  String get profileSectionAccountHint => '毎日のクレジットと使用履歴';

  @override
  String get profileSectionPreferences => '設定';

  @override
  String get profileSectionPreferencesHint => '毎日の目標と言語の設定';

  @override
  String get profileSignOutConfirmTitle => 'サインアウト？';

  @override
  String get profileSignOutConfirmMessage =>
      'AI 機能を同期して使用するには、再度サインインする必要があります。';

  @override
  String get profileSubscriptionTile => 'サブスクリプション';

  @override
  String get profileSubscriptionSubtitle => 'プランを確認して Pro にアップグレードしてください';

  @override
  String get subscriptionTitle => 'サブスクリプション';

  @override
  String get subscriptionDescription => 'サブスクリプション プランと Pro の特典を管理します。';

  @override
  String get subscriptionErrorLoading => 'サブスクリプションステータスの読み込みに失敗しました';

  @override
  String get subscriptionStatusCardTitle => '購読ステータス';

  @override
  String get subscriptionCurrentPlan => '現在の計画';

  @override
  String get subscriptionStatusTier => '階層';

  @override
  String get subscriptionStatusActive => '状態';

  @override
  String get subscriptionActive => 'アクティブ';

  @override
  String get subscriptionInactive => '非アクティブ';

  @override
  String get subscriptionStatusExpiration => '有効期限';

  @override
  String get subscriptionNeverExpires => '有効期限はありません';

  @override
  String subscriptionExpiresOn(String date) {
    return '$date に期限切れになります';
  }

  @override
  String get subscriptionStatusCreditsLimit => '1 日あたりのクレジット制限';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count クレジット';
  }

  @override
  String get subscriptionTierComparisonTitle => 'プランを選択してください';

  @override
  String get subscriptionTierFreeName => '無料';

  @override
  String get subscriptionTierFreeDescription => 'ライトな使用に最適';

  @override
  String get subscriptionTierFreePrice => '無料';

  @override
  String get subscriptionTierLiteName => 'ライト';

  @override
  String get subscriptionTierLiteDescription => '日々の学習者向け';

  @override
  String get subscriptionTierProName => 'プロ';

  @override
  String get subscriptionTierProDescription => '本格的な学習者向け';

  @override
  String get subscriptionFeatureTranslation => '翻訳';

  @override
  String get subscriptionFeatureSmartTranslation => 'スマートな翻訳';

  @override
  String get subscriptionFeatureDictionary => '辞書';

  @override
  String get subscriptionFeatureAsr => '音声認識';

  @override
  String get subscriptionFeatureTts => '音声合成';

  @override
  String get subscriptionFeatureAssessment => '発音評価';

  @override
  String get subscriptionFeaturePaidFlashcards => '語彙フラッシュカードをダウンロードする';

  @override
  String get subscriptionFeaturePaidMoreComing => 'さらに多くの機能が登場';

  @override
  String get subscriptionUpgrade => 'プロにアップグレード';

  @override
  String get subscriptionUpgradeShort => 'アップグレード';

  @override
  String get subscriptionRecommendedPlan => '推奨';

  @override
  String get subscriptionExtend => 'サブスクリプションを延長する';

  @override
  String get subscriptionPurchaseTitle => 'Pro サブスクリプションを購入する';

  @override
  String get subscriptionPurchaseSelectDuration => '期間を選択してください';

  @override
  String get subscriptionPurchaseDuration => '間隔';

  @override
  String get subscriptionPurchaseOneMonth => '1ヶ月';

  @override
  String get subscriptionPurchaseOneSeason => '1シーズン';

  @override
  String get subscriptionPurchaseOneYear => '1年';

  @override
  String get subscriptionPurchaseCustomDuration => 'カスタム';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => '月数';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1～12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => '1～12か月の間で入力してください';

  @override
  String subscriptionPurchaseMonths(int count) {
    return '$count月';
  }

  @override
  String get subscriptionPurchasePaymentMethod => '支払方法';

  @override
  String get subscriptionProcessorStripe => 'ストライプ';

  @override
  String get subscriptionProcessorMixin => '暗号通貨';

  @override
  String get subscriptionPaymentMethodCard => 'カード';

  @override
  String get subscriptionPaymentMethodWechat => '微信';

  @override
  String get subscriptionPaymentMethodAlipay => 'アリペイ';

  @override
  String get subscriptionPaymentMethodGooglePay => 'Google Pay';

  @override
  String get subscriptionPaymentMethodUsdt => 'USDT';

  @override
  String get subscriptionPaymentMethodUsdc => 'USDC';

  @override
  String get subscriptionPaymentMethodBtc => 'BTC';

  @override
  String get subscriptionPaymentMethodEth => 'イーサリアム';

  @override
  String get subscriptionPaymentMethodDoge => 'ドージェ';

  @override
  String get subscriptionPaymentMethodAndMore => 'などなど';

  @override
  String get subscriptionTotalPriceLabel => '合計';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => '支払いを続ける';

  @override
  String get subscriptionRedirectingToPayment => '支払いにリダイレクトしています…';

  @override
  String get subscriptionPaymentUrlMissing => '支払い URL が利用できません';

  @override
  String get subscriptionPaymentLaunchFailed => '支払いページを開けませんでした';

  @override
  String get subscriptionPurchaseFailed => '購入に失敗しました';

  @override
  String get subscriptionMobilePurchaseTitle => 'モバイルの購入も近日開始予定';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'iOS と Android でのアプリ内購入はまだ利用できません。すでに Web アプリまたはデスクトップ アプリから Pro を所有している場合は、ステータスが上に表示されます。';

  @override
  String get subscriptionCreditsLimitMessage =>
      'AI クレジットの制限に達しました。アップグレードして上限を高めます。';

  @override
  String get subscriptionViewPlans => 'プランを見る';

  @override
  String get subscriptionUpgradedToPro => 'これであなたもプロです - 楽しんでください!';

  @override
  String get subscriptionVerifyingUpgrade => 'アップグレードを確認しています…';

  @override
  String get subscriptionVerifyTimeout =>
      'アップグレードをまだ確認できませんでした。バックグラウンドでチェックを続けます。';

  @override
  String get creditsUsageTitle => 'クレジットの使用量';

  @override
  String get creditsUsageDescription => 'Enjoy AI ワーカーの信用調査の記録 (UTC 日付)。';

  @override
  String get creditsUsageStartDate => '開始日';

  @override
  String get creditsUsageEndDate => '終了日';

  @override
  String get creditsUsageServiceType => 'サービス';

  @override
  String get creditsUsageClearFilters => 'フィルターをクリアする';

  @override
  String get creditsUsageError => '使用状況を読み込めませんでした';

  @override
  String get creditsUsageErrorDescription =>
      '[設定] でネットワークと AI API ベース URL を確認してください。';

  @override
  String get creditsUsageRetry => 'リトライ';

  @override
  String get creditsUsageNoRecords => '記録がありません';

  @override
  String get creditsUsageNoRecordsWithFilters => 'フィルターを変更またはクリアしてみてください。';

  @override
  String get creditsUsageNoRecordsDescription =>
      'サインイン中に AI 機能を使用すると、使用状況がここに表示されます。';

  @override
  String get creditsUsageTableDate => '日付';

  @override
  String get creditsUsageTableTime => '時間';

  @override
  String get creditsUsageTableService => 'サービス';

  @override
  String get creditsUsageTableTier => '階層';

  @override
  String get creditsUsageTableRequired => '必須';

  @override
  String get creditsUsageTableUsedBefore => '以前に使用した';

  @override
  String get creditsUsageTableUsedAfter => '後に使用';

  @override
  String get creditsUsageTableStatus => '状態';

  @override
  String get creditsUsageAllowed => '許可された';

  @override
  String get creditsUsageDenied => '拒否されました';

  @override
  String creditsUsagePageInfo(int page) {
    return 'ページ$page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '$countを表示';
  }

  @override
  String get creditsUsagePrevious => '前の';

  @override
  String get creditsUsageNext => '次';

  @override
  String get creditsServiceTypeAll => '全て';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => '翻訳';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => '評価';

  @override
  String get settingsSectionSyncHint => 'アップロードキュー、オフライン状態、手動同期';

  @override
  String get settingsSectionAppearanceLanguageHint => 'テーマと、読み、学び、話す言語';

  @override
  String get hotkeysSectionKeyboardHint => 'ショートカットの参照とカスタマイズ';

  @override
  String get settingsSectionAdvancedHint => 'API エンドポイントと実験的な切り替え';

  @override
  String get settingsSectionDeveloperHint => '診断と内部ツール';

  @override
  String get settingsSectionAboutHint => 'バージョン、ライセンス、リンク';

  @override
  String get settingsSectionSync => 'クラウド同期';

  @override
  String get syncSettingsTileTitle => '同期ステータス';

  @override
  String get syncSettingsTileSubtitleSignedOut => 'サインインしてライブラリと録音を同期します';

  @override
  String get syncSettingsTileSubtitleUpToDate => '最新の';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable 待機中 · $failed が失敗しました';
  }

  @override
  String get syncScreenTitle => '同期ステータス';

  @override
  String get syncScreenLastSyncLabel => '最後に成功した同期';

  @override
  String get syncScreenLastSyncNever => '一度もない';

  @override
  String get syncScreenStatRetryable => 'アップロードを待っています';

  @override
  String get syncScreenStatFailed => '永久に失敗しました';

  @override
  String get syncScreenSyncNow => '今すぐ同期する';

  @override
  String get syncScreenRetryFailed => '失敗した項目を再試行する';

  @override
  String get syncScreenRepullVocabulary => '語彙を再抽出する';

  @override
  String get syncScreenSignedOutBody =>
      'Enjoy アカウントでサインインして、デバイス間でメタデータを同期します。';

  @override
  String get syncScreenGoSignIn => 'サインイン';

  @override
  String get cloudScreenTitle => '雲';

  @override
  String get cloudTabAudio => 'オーディオ';

  @override
  String get cloudTabVideo => 'ビデオ';

  @override
  String get cloudSignedOutBody => 'サインインして、Enjoy アカウントに保存されたメディアを参照します。';

  @override
  String get cloudAddToLibrary => 'ライブラリに追加';

  @override
  String get cloudAlreadyInLibrary => 'すでに図書館にあります';

  @override
  String get cloudAddedToLibrary => 'ローカルのライブラリに追加されました。';

  @override
  String get cloudEmpty => 'このリストには項目がありません。';

  @override
  String get cloudHasMediaUrlHint => '開いたときに保存した URL からストリーミングします。';

  @override
  String get cloudNoMediaUrlHint =>
      'リモート ファイル URL なし — このアイテムを開くときは、プレーヤーでファイルの検索を使用します。';

  @override
  String get cloudRefreshTooltip => 'このタブを更新する';

  @override
  String get cloudAddToLibraryTooltip => 'ライブラリに追加';

  @override
  String get cloudEmptyAudioTitle => 'クラウドオーディオはまだありません';

  @override
  String get cloudEmptyAudioSubtitle => 'サインイン中に保存したアイテムがここに表示されます。';

  @override
  String get cloudEmptyVideoTitle => 'クラウドビデオはまだありません';

  @override
  String get cloudEmptyVideoSubtitle => 'サインイン中に保存したアイテムがここに表示されます。';

  @override
  String get syncSnackSuccess => '同期は正常に終了しました。';

  @override
  String syncSnackIssues(int synced, int failed) {
    return '同期が完了しました: $synced は成功しました、$failed は失敗しました。';
  }

  @override
  String get syncQueueDetails => 'キューの詳細';

  @override
  String get syncQueueEmpty => 'キューには何もありません。';

  @override
  String get settingsSectionAdvanced => '高度な';

  @override
  String get settingsApiBaseUrl => 'APIベースURL';

  @override
  String get settingsApiBaseUrlHint => '例: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'API URLを保存';

  @override
  String get settingsAiApiBaseUrl => 'AI API ベース URL';

  @override
  String get settingsAiApiBaseUrlHint => '例: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'AI API URL を保存';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'API URLを使用する';

  @override
  String get settingsAiApiBaseUrlCleared => 'AI API はメイン API URL に従うようになりました。';

  @override
  String get settingsAccountSignedOut => 'サインインしていません';

  @override
  String get settingsAccountOpenProfile => 'プロフィールを開く';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tierプラン';
  }

  @override
  String get settingsAccountSignIn => 'サインイン';

  @override
  String get errorNetwork => 'ネットワークエラー';

  @override
  String get errorUnauthorized => 'セッションが期限切れになりました - もう一度サインインしてください';

  @override
  String get communityActivity => 'コミュニティ活動';

  @override
  String get communityToday => '今日のコミュニティ';

  @override
  String get homeRecordingsToday => '録音';

  @override
  String get homePracticeTime => '練習時間';

  @override
  String get homeActiveLearners => 'アクティブラーナー';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人が学習中',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => 'アクティブなユーザーはいません';

  @override
  String get homeTodaysGoal => '今日の目標';

  @override
  String get homeMinutes => '分';

  @override
  String get homeCompleted => '完了しました';

  @override
  String get homeGoalCompleted => 'ゴール完了！素晴らしい仕事だ！';

  @override
  String get homeGoalAlmostThere => 'もうすぐそこです！続けて！';

  @override
  String get homeGoalHalfway => '中途半端だ！できるよ！';

  @override
  String get homeGoalGoodStart => '良いスタートです！練習を続けてください！';

  @override
  String get homeGoalJustStarted => '始まったばかりです！一分一秒が大切です！';

  @override
  String get homeGoalStartNow => '今すぐ練習を始めましょう！';

  @override
  String get mediaLocateTitle => 'メディアファイルを見つける';

  @override
  String get mediaLocateBody =>
      'このアイテムは別のデバイスに追加されました。このコンピュータ上の同じファイルを選択してください。安全な指紋を使用してライブラリと一致することを確認します。';

  @override
  String get mediaLocateChooseFile => 'ファイルを選択してください';

  @override
  String get mediaLocateHashMismatch =>
      'そのファイルはこのアイテムと一致しません。正しいファイルを選択していることを確認してください。';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return '予想されるサイズ: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => '予想されるサイズ: 不明';

  @override
  String get libraryDeleteMediaTitle => 'ライブラリから削除しますか?';

  @override
  String libraryDeleteMediaMessage(String title) {
    return 'このデバイスから「$title」を削除します。これを元に戻すことはできません。';
  }

  @override
  String get libraryDeleteMediaTooltip => 'ライブラリから削除';

  @override
  String get libraryMediaDeleted => 'ライブラリから削除されました。';

  @override
  String get libraryDeleteMediaFailed => 'このアイテムを削除できませんでした。';

  @override
  String get cloudSyncBadgeSynced => 'クラウドに同期';

  @override
  String get cloudSyncBadgePending => '同期保留中';

  @override
  String get cloudSyncBadgeLocalOnly => 'ローカルのみ';

  @override
  String get settingsSectionDeveloper => '開発者';

  @override
  String get settingsAiPlaygroundTileTitle => 'AIの遊び場';

  @override
  String get settingsAiPlaygroundTileSubtitle => 'ASR、チャット、翻訳、辞書 API を実行する';

  @override
  String get aiPlaygroundTitle => 'AIの遊び場';

  @override
  String get aiPlaygroundIntro =>
      '[設定] → [AI プロバイダー] から、Enjoy クラウドまたは BYOK 認証情報を使用して AI モダリティを実行します。翻訳と辞書は LLM プロバイダーに従います。';

  @override
  String get aiPlaygroundActiveProviders => 'アクティブなプロバイダー';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => '音声ファイルを選択する';

  @override
  String get aiPlaygroundTranscribe => '転写する';

  @override
  String get aiPlaygroundChatSystem => 'システム（オプション）';

  @override
  String get aiPlaygroundChatUser => 'ユーザーメッセージ';

  @override
  String get aiPlaygroundSendChat => 'チャットを送信する';

  @override
  String get aiPlaygroundTranslateSource => 'ソース言語';

  @override
  String get aiPlaygroundTranslateTarget => '対象言語';

  @override
  String get aiPlaygroundTranslateText => '翻訳するテキスト';

  @override
  String get aiPlaygroundTranslate => '翻訳する';

  @override
  String get aiPlaygroundDictWord => '言葉';

  @override
  String get aiPlaygroundDictSource => 'ソース言語';

  @override
  String get aiPlaygroundDictTarget => '対象言語';

  @override
  String get aiPlaygroundDictLookup => '辞書検索';

  @override
  String get aiPlaygroundAssessmentReference => '参考テキスト（話した内容）';

  @override
  String get aiPlaygroundAssessmentLanguage => '言語 (例: en、en-US)';

  @override
  String get aiPlaygroundAssess => '発音評価を実行する';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS はまだ接続されていません。合成用に AI プロバイダーの下で TTS BYOK を構成します。評価には上記のプロバイダーが使用されます。';

  @override
  String get aiPlaygroundOutput => '出力';

  @override
  String get aiPlaygroundClearOutput => 'クリアな出力';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => 'チャット';

  @override
  String get aiPlaygroundSectionTranslation => '翻訳';

  @override
  String get aiPlaygroundSectionDictionary => '辞書';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / 評価';

  @override
  String get youtubePasteFromClipboard => 'ペースト';

  @override
  String get settingsSubtitle => 'Enjoy を学習方法に合わせて調整してください。';

  @override
  String get settingsAuthLoadFailed => 'アカウントを更新できませんでした。接続を確認して、もう一度試してください。';

  @override
  String get settingsSectionAppearanceLanguage => '外見と言語';

  @override
  String get settingsAppearanceTheme => 'テーマ';

  @override
  String get settingsAppearanceThemeValue => 'ダーク・シネマティック';

  @override
  String get settingsAppearanceThemeSystem => 'システム';

  @override
  String get settingsAppearanceThemeLight => 'ライト';

  @override
  String get settingsAppearanceThemeDark => '暗い';

  @override
  String get settingsAppearanceDisplayLanguage => '表示言語';

  @override
  String get settingsAppearanceLearningLanguage => '言語の学習';

  @override
  String get settingsAppearanceNativeLanguage => '母国語';

  @override
  String get settingsAppearanceSyncedFromProfile => 'アカウントプロフィールから同期されました';

  @override
  String get settingsLanguageSubtitleSignedIn => 'オンライン時に Enjoy プロフィールも更新します。';

  @override
  String get settingsLanguageSubtitleDeviceOnly => 'サインインするまでこのデバイスに保存されます。';

  @override
  String get settingsNativeLanguageGateSubtitle => '学習言語として利用できる母国語は 1 つだけです。';

  @override
  String get settingsLanguageOptionEnUs => '英語 (米国)';

  @override
  String get settingsLanguageOptionEnGb => '英語(イギリス)';

  @override
  String get settingsLanguageOptionJaJp => '日本語';

  @override
  String get settingsLanguageOptionKoKr => '韓国人';

  @override
  String get settingsLanguageOptionEsEs => 'スペイン語 (スペイン)';

  @override
  String get settingsLanguageOptionEsMx => 'スペイン語 (メキシコ)';

  @override
  String get settingsLanguageOptionFrFr => 'フランス語 (フランス)';

  @override
  String get settingsLanguageOptionFrCa => 'フランス語 (カナダ)';

  @override
  String get settingsLanguageOptionZhCn => '中国語（簡体字）';

  @override
  String get settingsLanguageOptionArEg => 'アラビア語 (エジプト)';

  @override
  String get settingsLanguageOptionArSa => 'アラビア語 (サウジアラビア)';

  @override
  String get settingsLanguageOptionNbNo => 'ノルウェー語 (ブークモール)';

  @override
  String get settingsLearningLanguageSubtitle => '検出およびインポートの提案のデフォルト。';

  @override
  String get settingsLanguagePickerTitleLearning => '言語の学習';

  @override
  String get mediaLanguageUnknown => '未知';

  @override
  String get mediaLanguagePickerTitle => 'コンテンツ言語';

  @override
  String get mediaEditLanguage => '言語を編集する';

  @override
  String get mediaSetLanguageAction => '言語を設定';

  @override
  String get mediaLanguageUpdated => '言語が更新されました。';

  @override
  String get mediaLanguageUpdateFailed => '言語を更新できませんでした。';

  @override
  String get mediaEditDetails => '詳細の編集';

  @override
  String get mediaDetailsTitleLabel => 'タイトル';

  @override
  String get mediaDetailsSave => '保存';

  @override
  String get mediaDetailsUpdated => '詳細が更新されました。';

  @override
  String get mediaDetailsUpdateFailed => '詳細を更新できませんでした。';

  @override
  String get mediaDetailsMissing => 'このアイテムはもうライブラリにありません。';

  @override
  String get assessmentUnavailableLanguage => 'この言語では発音評価は利用できません。';

  @override
  String get discoverLanguageFilterAll => 'すべての言語';

  @override
  String get discoverLanguageFilterLabel => '言語';

  @override
  String get settingsNativeMustDifferHint => '学習言語とは異なる必要があります。';

  @override
  String get settingsLanguagePickerTitleDisplay => '表示言語';

  @override
  String get settingsLanguagePickerTitleNative => '母国語';

  @override
  String get profileFieldDisplayLanguage => '表示言語';

  @override
  String get profileLearningLanguageReadOnly => '学習している言語を選択してください。';

  @override
  String get settingsKeyboardOpenCheatsheet => 'ショートカットのチートシートを開く';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle =>
      'すべてのショートカットを参照してカスタマイズする';

  @override
  String get settingsKeyboardCustomizeTitle => 'ショートカットをカスタマイズする';

  @override
  String hotkeysHelpSubtitle(String key) {
    return '$key を押すと、いつでもこのリストを開くことができます。';
  }

  @override
  String get hotkeysHelpSearchHint => '検索ショートカット';

  @override
  String get hotkeysHelpEmpty => '一致するショートカットがありません';

  @override
  String get hotkeysHelpCustomize => 'ショートカットをカスタマイズする';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return '変更する行をタップします。いつでも $key を押してください。';
  }

  @override
  String get hotkeysFilterHint => 'フィルターショートカット';

  @override
  String get hotkeysResetTooltip => 'このショートカットをリセットする';

  @override
  String get hotkeysEditTooltip => 'ショートカットを変更する';

  @override
  String get settingsAboutMadeWithCare => '言語学習者のために丁寧に作られています。';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => 'オープンソース';

  @override
  String get settingsAboutOpenSourceSubtitle => 'GitHub でソース コードを表示する';

  @override
  String get settingsAboutContactTitle => '開発者に連絡する';

  @override
  String get settingsAboutContactSubtitle => 'フィードバックを送信するか、バグを直接報告してください';

  @override
  String get settingsAboutContactEmailLabel => '電子メール';

  @override
  String get settingsAboutContactWeChatLabel => '微信';

  @override
  String get settingsAboutContactMixinLabel => 'ミックスイン';

  @override
  String get settingsAboutContactCopiedEmail => 'メールがクリップボードにコピーされました';

  @override
  String get settingsAboutContactCopiedWeChat => 'WeChat ID がクリップボードにコピーされました';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID がクリップボードにコピーされました';

  @override
  String get settingsDiagnosticsLoggingTitle => '診断ログ';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'YouTube、同期、サインインの問題に関する詳細を記録します。';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      'ログはエクスポートするまでこのデバイスに残ります。トークンと Cookie は編集されます。';

  @override
  String get settingsDiagnosticsExportTitle => '診断レポートのエクスポート';

  @override
  String get settingsDiagnosticsExportSubtitle => 'サポートのために最近のログの zip を保存します';

  @override
  String get settingsDiagnosticsExportSuccess => '診断レポートが保存されました。';

  @override
  String get settingsDiagnosticsExportError => '診断レポートをエクスポートできませんでした。';

  @override
  String get settingsCheckForUpdatesTitle => 'アップデートをチェックする';

  @override
  String get settingsCheckForUpdatesSubtitle => '新しい直接ダウンロード ビルドが利用可能かどうかを確認する';

  @override
  String get updateAvailableTitle => '利用可能なアップデート';

  @override
  String get updateAvailableBadgeSemantics => '利用可能なアップデート';

  @override
  String get updateMandatoryTitle => 'アップデートが必要です';

  @override
  String updateVersionLine(String current, String latest) {
    return '$current→$latestを導入';
  }

  @override
  String get updateNow => '今すぐアップデートしてください';

  @override
  String get updateLater => '後で';

  @override
  String get updateDismiss => '却下する';

  @override
  String get updateCancel => 'キャンセル';

  @override
  String get updateRetry => 'リトライ';

  @override
  String get updatePreparing => 'ダウンロードを準備しています…';

  @override
  String updateDownloading(int percent) {
    return 'アップデートをダウンロード中… $percent%';
  }

  @override
  String get updateVerifying => 'ダウンロードを確認しています…';

  @override
  String get updateOpeningInstaller => 'インストーラーを開いています…';

  @override
  String get updateErrorDownload => 'ダウンロードに失敗しました。接続を確認して、もう一度試してください。';

  @override
  String get updateErrorChecksum => 'ダウンロードが破損していました。もう一度試してください。';

  @override
  String get updateErrorPermission =>
      'インストール許可が拒否されました。システム設定でこのアプリからのインストールを許可してから、再試行してください。';

  @override
  String get updateErrorAlreadyRunning => 'アップデートのダウンロードはすでに進行中です。';

  @override
  String get updateErrorInstallation => 'インストーラーを開けませんでした。もう一度試してください。';

  @override
  String get updateErrorGeneric => 'アップデートに失敗しました。もう一度試してください。';

  @override
  String get updateUpToDate => '最新バージョンを使用しています。';

  @override
  String get updateCheckOffline => 'アップデートを確認できませんでした。接続を確認してください。';

  @override
  String get updateStoreChannelHint =>
      'このビルドは TestFlight または Play ストアからのものです。更新はストアによって処理されます。';

  @override
  String get lookupSheetTitle => '見上げる';

  @override
  String get lookupSectionTranslation => '翻訳';

  @override
  String get lookupSectionContextualTranslation => '文脈に応じた翻訳';

  @override
  String get lookupSectionDictionary => '意味';

  @override
  String get lookupLoading => '読み込み中…';

  @override
  String get lookupErrorRetry => 'リトライ';

  @override
  String get lookupEmpty => '結果は出ませんでした。';

  @override
  String get lookupLemma => '補題';

  @override
  String get lookupIpa => 'IPA';

  @override
  String get lookupExamples => '例';

  @override
  String get lookupClose => '近い';

  @override
  String get lookupCopy => 'コピー';

  @override
  String get lookupCopySuccess => 'クリップボードにコピーされました';

  @override
  String get lookupTapToExpand => '展開してロードする';

  @override
  String get lookupSourceLanguage => 'ソース言語';

  @override
  String get lookupTargetLanguage => '対象言語';

  @override
  String get lookupSwapLanguages => '言語を交換する';

  @override
  String get lookupPickSourceTitle => 'ソース言語を選択してください';

  @override
  String get lookupPickTargetTitle => 'ターゲット言語を選択してください';

  @override
  String get lookupRefresh => 'リフレッシュ';

  @override
  String get lookupCloudRequiresSignIn =>
      'クラウド辞書、翻訳、およびコンテキスト翻訳を使用するには、[設定] でサインインします。';

  @override
  String get lookupLanguageEnUs => '英語';

  @override
  String get lookupLanguageEnGb => '英語(イギリス)';

  @override
  String get lookupLanguageZhCn => '中国語';

  @override
  String get lookupLanguageJaJp => '日本語';

  @override
  String get lookupLanguageKoKr => '한국어';

  @override
  String get lookupLanguageEsEs => 'スペイン語 (エスパーニャ)';

  @override
  String get lookupLanguageEsMx => 'スペイン語 (メキシコ)';

  @override
  String get lookupLanguageFrFr => 'フランセ (フランス)';

  @override
  String get lookupLanguageFrCa => 'フランセ (カナダ)';

  @override
  String get lookupLanguageDeDe => 'ドイツ語';

  @override
  String get lookupLanguageItIt => 'イタリアーノ';

  @override
  String get lookupLanguagePtBr => 'ポルトガル語 (ブラジル)';

  @override
  String get lookupLanguagePtPt => 'ポルトガル語 (ポルトガル)';

  @override
  String get lookupLanguageRuRu => 'Русский';

  @override
  String get lookupSourceResetToLearning => 'ソース言語を学習デフォルトにリセット';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '$n は今日出発しました';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return 'もうすぐ出発 — $n は今日出発します';
  }

  @override
  String get vocabularyAddToVocabulary => '語彙に追加';

  @override
  String get vocabularyAddContext => 'コンテキストの追加';

  @override
  String get vocabularyAlreadyInVocabulary => 'すでに語彙に入っている';

  @override
  String get vocabularyAdding => '追加中…';

  @override
  String get vocabularyAddWord => '単語を追加';

  @override
  String get vocabularyAddWordDescription =>
      '後で確認するために単語を追加します。コンテキストは必要ありません。';

  @override
  String get vocabularyAddWordPlaceholder => '単語を入力してください…';

  @override
  String get vocabularyWordAdded => '単語を追加しました';

  @override
  String get vocabularyAddWordFailed => '単語を追加できませんでした。';

  @override
  String get vocabularyRemoving => '削除中…';

  @override
  String get vocabularyConfirmDeleteTitle => '語彙から削除しますか?';

  @override
  String get vocabularyConfirmDeleteBody => 'これにより、単語とそのすべてのコンテキストが削除されます。';

  @override
  String get vocabularyCancel => 'キャンセル';

  @override
  String get vocabularyDelete => '消去';

  @override
  String get vocabularyTitle => '語彙';

  @override
  String get vocabularyProfileEntry => '語彙';

  @override
  String get vocabularyProfileEntryHint => '保存した単語とフラッシュカードを確認する';

  @override
  String get vocabularyReview => 'レビュー';

  @override
  String get vocabularyAllWords => 'すべての言葉';

  @override
  String get vocabularyTotal => '合計';

  @override
  String get vocabularyDue => '期限';

  @override
  String get vocabularyStatusNew => '新しい';

  @override
  String get vocabularyStatusLearning => '学ぶ';

  @override
  String get vocabularyStatusReviewing => 'レビュー中';

  @override
  String get vocabularyStatusMastered => 'マスター済み';

  @override
  String get vocabularyNoWords => 'まだ言葉はありません';

  @override
  String get vocabularyNoWordsDescription =>
      '単語を入力して自分で追加するか、トランスクリプト内のテキストを選択してコンテキストとともに保存します。';

  @override
  String get vocabularyNoDueItems => '今のところ期限はありません';

  @override
  String get vocabularyNoDueItemsDescription =>
      'ステータス、言語、またはランダムなセットごとに、すべての単語のカスタム レビューを開始できます。';

  @override
  String get vocabularyNoMatches => '一致する単語がありません';

  @override
  String get vocabularyNoMatchesDescription =>
      '別の検索を試すか、ステータス フィルターと言語フィルターをクリアしてください。';

  @override
  String get vocabularyListLoadFailed => '語彙をロードできませんでした。';

  @override
  String get vocabularyCustomReview => 'カスタムレビュー';

  @override
  String get vocabularySelectReviewItems => 'レビューするものを選択してください';

  @override
  String get vocabularyReviewDueItems => '期限のアイテム';

  @override
  String get vocabularyReviewDueHint => '今日またはそれ以前に予定されている単語';

  @override
  String get vocabularyReviewAll => 'すべての単語';

  @override
  String get vocabularyReviewAllHint => '本のすべての単語を確認してください';

  @override
  String get vocabularyReviewByStatus => 'ステータス別';

  @override
  String get vocabularyReviewByStatusHint => '新しいこと、学習、復習、または習得したことに焦点を当てる';

  @override
  String get vocabularyReviewByLanguage => '言語別';

  @override
  String get vocabularyReviewByLanguageHint => 'セッションを 1 つのソース言語に制限する';

  @override
  String get vocabularyReviewRandom => 'ランダム';

  @override
  String get vocabularyReviewRandomHint => 'シャッフルして短い練習セットを受講する';

  @override
  String get vocabularyNumberOfWords => '単語数';

  @override
  String vocabularyQueueCount(int count) {
    return '$countの単語';
  }

  @override
  String get vocabularyStartReview => 'レビューを開始';

  @override
  String get vocabularyEmptyQueue => 'この選択に一致する単語はありません。';

  @override
  String get vocabularyExitReview => 'レビューを終了する';

  @override
  String get vocabularyHowWellDoYouKnow => 'あなたはこれをどのくらい知っていますか?';

  @override
  String get vocabularyDontKnow => '分からない';

  @override
  String get vocabularyKnow => '知る';

  @override
  String get vocabularyKnowWell => 'よく知っている';

  @override
  String get vocabularySkip => 'スキップ';

  @override
  String get vocabularyUndo => '元に戻す';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String vocabularyRemaining(int count) {
    return '$count残り';
  }

  @override
  String get vocabularyFlipBack => 'フリップバック';

  @override
  String get vocabularyReviewComplete => 'レビュー完了';

  @override
  String get vocabularyReviewCompleteDescription => '素晴らしい仕事だ。あなたの評価は保存されます。';

  @override
  String get vocabularyDone => '終わり';

  @override
  String get vocabularySearchPlaceholder => '検索ワード';

  @override
  String get vocabularyFilterStatus => '状態';

  @override
  String get vocabularyFilterLanguage => '言語';

  @override
  String get vocabularyFilterAll => '全て';

  @override
  String get vocabularyFilters => 'フィルター';

  @override
  String get vocabularyContext => 'コンテクスト';

  @override
  String get vocabularyDictionary => '辞書';

  @override
  String get vocabularyNotes => '注意事項';

  @override
  String get vocabularyNotesPlaceholder => 'ノートは近日公開予定';

  @override
  String get vocabularyNoContextAvailable => '利用可能なコンテキストがありません';

  @override
  String get vocabularyAddSentence => '例文を追加（任意）';

  @override
  String get vocabularySentenceAdded => '例文を追加しました';

  @override
  String get vocabularyManualSource => '手動で追加';

  @override
  String get vocabularyDictionaryLoading => '辞書で検索中…';

  @override
  String get vocabularyDictionaryNotAvailable => 'この単語の意味が見つかりませんでした。';

  @override
  String get vocabularyOverdue => '期限を過ぎました';

  @override
  String get vocabularyToday => '今日';

  @override
  String get vocabularyTomorrow => '明日';

  @override
  String vocabularyInDays(int days) {
    return '$days 日以内';
  }

  @override
  String get vocabularyKeyboardShortcuts =>
      'ショートカット: スペース反転/戻る · 1/2/3 レート · ← 前へ · → スキップ · Esc 終了';

  @override
  String vocabularyContextsCount(int count) {
    return '$count コンテキスト';
  }

  @override
  String vocabularyReviewsCount(int count) {
    return '$countのレビュー';
  }

  @override
  String get vocabularyFlipHint => 'タップして反転します';

  @override
  String get vocabularyPronounce => '発音する';

  @override
  String get vocabularyFlipHintShortcuts => '反転するスペース・1 / 2 / 3 で評価する';

  @override
  String get vocabularyPlaySegment => '再生セグメント';

  @override
  String get vocabularyOpenInPlayer => 'プレーヤーで開く';

  @override
  String get vocabularyOpenInPlayerDescription =>
      'プレーヤーを開くと、このレビュー セッションが終了します。これまでの評価は保存されます。';

  @override
  String get vocabularyShadowReading => '影読み';

  @override
  String get vocabularyShadowReadingDescription =>
      'プレーヤーでシャドウリーディングを続けますか?これで検討会は終了となります。これまでの評価は保存されます。';

  @override
  String get vocabularyEchoReading => 'エコー読み取り';

  @override
  String get vocabularyPracticeDismiss => '緊密な練習';

  @override
  String get vocabularyPracticePause => '一時停止';

  @override
  String get vocabularyStatsExpand => 'ステータスの内訳を表示';

  @override
  String get vocabularyStatsCollapse => 'ステータスの内訳を非表示にする';

  @override
  String get vocabularyPreviousContext => '以前のコンテキスト';

  @override
  String get vocabularyNextContext => '次のコンテキスト';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$current/$total';
  }

  @override
  String get vocabularyContextualTranslation => '文脈に応じた翻訳';

  @override
  String get vocabularyFetchDictionary => '辞書を引く';

  @override
  String get vocabularyFetchContextual => 'コンテキストを翻訳する';

  @override
  String get vocabularyFetching => '読み込み中…';

  @override
  String get vocabularyAiUnavailable => 'AI ルックアップを使用するにはサインインしてください';

  @override
  String get vocabularyAiFetchFailed => 'ロードできませんでした。オンライン時にもう一度お試しください。';

  @override
  String get vocabularyMediaUnavailable => 'このコンテキストではメディア アクションを使用できません';

  @override
  String get vocabularyMediaPlayFailed => 'このセグメントを再生できませんでした';

  @override
  String get vocabularyMediaOpenFailed => 'このメディアを開けませんでした';

  @override
  String get vocabularyConfirmContinue => '続く';

  @override
  String get vocabularySourceLabel => 'ソース';

  @override
  String get vocabularyUnknownSource => '出典不明';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$start · $duration';
  }

  @override
  String get vocabularyExportToAnki => 'Ankiへのエクスポート';

  @override
  String get vocabularyExportDialogTitle => 'Ankiへのエクスポート';

  @override
  String get vocabularyExport => '輸出';

  @override
  String get vocabularyNoItemsToExport => 'エクスポートするアイテムがありません';

  @override
  String get vocabularyProRequired => 'プロが必要';

  @override
  String get vocabularyProRequiredDescription =>
      'AnkiのエクスポートはEnjoy Proで行えます。アップグレードして語彙を Anki CSV カードとしてエクスポートします。';

  @override
  String get vocabularyUpgradeToPro => 'プロにアップグレード';

  @override
  String get vocabularyExportSuccess => '語彙がエクスポートされました。';

  @override
  String get vocabularyExportError => '語彙をエクスポートできませんでした。';

  @override
  String get vocabularyExportCancelled => 'エクスポートがキャンセルされました。';

  @override
  String get vocabularyExportSparseCacheHint =>
      'レビュー中に辞書と文脈の翻訳が保存されると、カード裏面がより充実します。';

  @override
  String get vocabularyExportProgress => 'エクスポート中…';

  @override
  String get authRequiredCloudFeaturesTitle => 'アカウントが必要です';

  @override
  String get practicePosterShareTooltip => '練習ポスターを共有する';

  @override
  String get practicePosterPreviewTitle => 'あなたの実践を共有する';

  @override
  String get practicePosterTagline => '影読み';

  @override
  String get practicePosterStatTakes => 'かかる';

  @override
  String get practicePosterStatSentences => '文';

  @override
  String get practicePosterStatSpoken => '話し言葉';

  @override
  String get practicePosterQrHint =>
      'Enjoy Player をダウンロードするにはスキャンしてください\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => 'ポスターを共有する';

  @override
  String get practicePosterShareLabel => '共有';

  @override
  String get practicePosterShareSuccess => 'ポスターがシェアされました。';

  @override
  String get practicePosterSaveSuccess => 'ポスターが保存されました。';

  @override
  String get practicePosterExportError => '練習ポスターを共有できませんでした。';

  @override
  String get practicePosterLoadError => 'このビデオの練習データを読み込むことができませんでした。';

  @override
  String get notFoundTitle => 'ページが見つかりません';

  @override
  String notFoundSubtitle(String uri) {
    return '$uri が見つかりませんでした。';
  }

  @override
  String get notFoundBackHome => '家に戻る';

  @override
  String get recoveryTitle => 'ローカルデータには注意が必要です';

  @override
  String get recoverySubtitle =>
      'Enjoy Player はローカル データベースを開けませんでした。最も一般的な原因は部分的な更新です。データはまだディスク上にあります。続行する前にエラーをコピーできます。';

  @override
  String get recoveryOpenLogs => 'ログフォルダーを開く';

  @override
  String get recoveryOpenLogsError => 'ログフォルダーを開けませんでした。';

  @override
  String get recoveryCopyError => 'コピーエラー';

  @override
  String get recoveryCopiedToClipboard => 'エラーの詳細がクリップボードにコピーされました。';

  @override
  String get recoveryResetLibrary => 'ローカルライブラリをリセットする';

  @override
  String get recoveryResetLibrarySubtitle =>
      'ローカル データベースを消去し、新たに開始します。クラウド ライブラリは影響を受けません。現在の状態のバックアップは、ワイプの前にアプリケーション サポート ディレクトリに書き込まれます。';

  @override
  String get recoveryResetLibraryConfirmTitle => 'ローカルライブラリをリセットしますか?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      'これにより、ローカル ライブラリ、録音、トランスクリプト、同期キューが完全に削除されます。クラウド ライブラリ (サインインしている場合) は保存されます。バックアップは、最初にアプリケーション サポート ディレクトリに書き込まれます。';

  @override
  String get recoveryResetLibraryConfirmAction => 'すべてをリセットする';

  @override
  String get recoveryResetLibraryBackupError =>
      'バックアップが失敗しました - ローカル データベースは消去されませんでした。エラーが記録されました。';

  @override
  String get recoveryResetLibrarySuccess =>
      'ローカルライブラリがリセットされました。データをリロードしています…';

  @override
  String get recoveryResetLibraryError => 'ローカルライブラリをリセットできませんでした。';

  @override
  String get widgetErrorTitle => '何か問題が発生しました';

  @override
  String get widgetErrorSubtitle =>
      'この画面で予期しないエラーが発生しました。以下の詳細をコピーして、他の場所に移動してみてください。';

  @override
  String get settingsSearchHint => '検索設定';

  @override
  String get settingsSearchNoResultsTitle => '一致する設定がありません';

  @override
  String get settingsSearchNoResultsHint => '別の単語を試すか、検索をクリアしてすべてを参照してください。';

  @override
  String get settingsSearchClear => '検索をクリア';

  @override
  String get settingsSectionExpandSemantics => 'セクションを展開する';

  @override
  String get settingsSectionCollapseSemantics => 'セクションを折りたたむ';

  @override
  String get settingsSectionNeedsAttention => '注意が必要です';

  @override
  String get transcriptBlurDisplayTitle => 'トランスクリプトのテキストを非表示にする';

  @override
  String get transcriptBlurToggleTooltip => 'ぼかし練習（聞くことに集中）';

  @override
  String get transcriptBlurToggleOn => 'リスニングフォーカスモードオン';

  @override
  String get transcriptBlurToggleOff => 'リスニングフォーカスモードオフ';

  @override
  String get transcriptBlurEmptyTooltip => '練習するトランスクリプト行はありません';

  @override
  String get transcriptBlurSemanticsOn => 'ぼかし練習オン。タップまたはホバーすると線が表示されます。';

  @override
  String get transcriptBlurSemanticsOff => 'ぼかし練習オフ。';

  @override
  String get importCraftFromText => 'クラフト…';

  @override
  String get homeCraftAction => 'クラフト';

  @override
  String get craftTargetLanguageLabel => '言語の学習';

  @override
  String get craftPasteFromClipboard => 'クリップボードから貼り付け';

  @override
  String get craftCraftingProgress => 'オーディオを作成中…';

  @override
  String get craftSameLanguageHint => 'これはすでにあなたの学習言語に組み込まれているようです。';

  @override
  String get craftOfflineBanner => 'オフラインです。 Craft にはインターネット接続が必要です。';

  @override
  String get craftSignInRequired => 'Craft を使用するにはサインインしてください';

  @override
  String get craftSignInCta => 'サインイン';

  @override
  String get craftFailureTts =>
      'テキストを音声に変換することはできませんでした。 TTS プロバイダーの設定を確認するか、もう一度試してください。';

  @override
  String get craftFailureTranslate => 'テキストを翻訳できませんでした。もう一度試すか、直接話すに切り替えてください。';

  @override
  String get craftFailureSave => '音声は生成されましたが、保存できませんでした。スペースを解放して、再試行してください。';

  @override
  String get craftOpenAiSettings => 'AI設定を開く';

  @override
  String get libraryProviderCraftBadge => 'クラフト';

  @override
  String get craftScreenTitle => 'クラフト';

  @override
  String get craftStyleLiteral => 'リテラル';

  @override
  String get craftStyleNatural => '自然';

  @override
  String get craftStyleCasual => 'カジュアル';

  @override
  String get craftStyleFormal => 'フォーマル';

  @override
  String get craftStyleSimplified => '簡略化';

  @override
  String get craftStyleDetailed => '詳細';

  @override
  String get craftStyleCustom => 'カスタム';

  @override
  String get craftCopiedToClipboard => 'クリップボードにコピーされました';

  @override
  String get craftVoiceLabel => '声';

  @override
  String get craftCaptureStop => '停止';

  @override
  String get craftCaptureCancel => 'キャンセル';

  @override
  String get craftStyleAuto => '✨オート';

  @override
  String get craftFailureAsr => 'はっきりと聞こえませんでした。もう一度録音してみてください。';

  @override
  String get craftFailureEmptyTranscript => 'それは短すぎました。もう少し長く話してみてください。';

  @override
  String get errorGenericLoadFailed => '何か問題が発生しました。もう一度試してください。';

  @override
  String get subscriptionAutoRenewTitle => '自動更新プロ';

  @override
  String get subscriptionAutoRenewMonthly => '毎月';

  @override
  String get subscriptionAutoRenewYearly => '毎年';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/月';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/年';
  }

  @override
  String get subscriptionAutoRenewSubscribe => '自動更新で購読する';

  @override
  String get subscriptionAutoRenewOn => '自動更新オン';

  @override
  String get subscriptionAutoRenewOff => '自動更新オフ';

  @override
  String get subscriptionAutoRenewIntervalMonth => '月額プラン';

  @override
  String get subscriptionAutoRenewIntervalYear => '年間計画';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return '$provider 経由で請求';
  }

  @override
  String get subscriptionAutoRenewCancel => '自動更新をキャンセルする';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => '自動更新をキャンセルしますか?';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return '$date まで Pro を維持します。このサブスクリプションに対して再度料金が請求されることはありません。';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => '自動更新をキャンセルする';

  @override
  String get subscriptionAutoRenewCancelKeep => '自動更新を続ける';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return '自動更新がキャンセルされました。 Proは$dateまで残ります。';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      '自動更新をキャンセルできませんでした。もう一度やり直してください。';

  @override
  String get subscriptionAutoRenewConflict => 'すでにアクティブな自動更新サブスクリプションをお持ちです。';

  @override
  String get subscriptionAutoRenewPlansUnavailable => '現在、自動更新プランはご利用いただけません。';

  @override
  String get subscriptionProMemberTitle => 'あなたはプロです';

  @override
  String subscriptionRenewsOn(String date) {
    return '$date で更新';
  }

  @override
  String subscriptionAccessUntil(String date) {
    return '$dateまでアクセス可能';
  }

  @override
  String get subscriptionAutoRenewEndingSoon => '自動更新はオフです — Pro は上記の日付まで継続します';

  @override
  String get subscriptionIncludedWithPro => 'プロに付属';

  @override
  String get subscriptionPayOnceTitle => '数か月分を一度に支払う';

  @override
  String get subscriptionPayOnceSubtitle => '1 回限りの前払い月 (自動更新なし)';

  @override
  String get creditsPackagesTitle => 'クレジットパッケージ';

  @override
  String get creditsPackagesSubtitle => '1 回限りの永久クレジット — サブスクリプションではありません';

  @override
  String creditsPackagePriceCredits(String price, String credits) {
    return '$price · $credits 永久クレジット';
  }

  @override
  String get creditsPackageBuy => 'クレジットを購入する';

  @override
  String get creditsPackageConfirmTitle => 'クレジット パッケージを購入しますか?';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return '$credits 永久クレジットについて $price を支払います。これによってサブスクリプションは変更されません。';
  }

  @override
  String get creditsPackageConfirmAction => '支払いを続ける';

  @override
  String get creditsPackageVerifying => 'クレジットの購入を確認しています…';

  @override
  String get creditsPackageVerifyTimeout =>
      'クレジットをまだ確認できませんでした。プルして更新するか、すぐにもう一度確認してください。';

  @override
  String get creditsPackagePurchaseSuccess => '永久クレジットが更新されました。';

  @override
  String get creditsPackagePurchaseFailed => 'クレジット パッケージの購入に失敗しました';

  @override
  String creditsPermanentAvailable(String count) {
    return '$count 永久クレジットが利用可能';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI クレジットの制限に達しました。続行するには、Pro にアップグレードするか、クレジット パッケージを購入してください。';

  @override
  String get subscriptionViewPlansAndPackages => 'プランとパッケージを見る';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return 'このアクションには $required クレジットが必要ですが、今日残っているのは $remaining だけです。';
  }

  @override
  String creditsExhaustedResets(String time) {
    return 'クレジットは $time でリセットされます。';
  }

  @override
  String get byokProviderBillingMessage =>
      'AI プロバイダーがこのリクエストを拒否しました。プロバイダーの請求書またはプランを確認してください。';

  @override
  String get pronouncePlay => '発音を再生する';

  @override
  String get pronounceStop => '発音をやめる';

  @override
  String get pronounceLoading => '発音を読み込んでいます…';

  @override
  String get pronounceUnavailableLanguage => 'この言語では発音が利用できません';

  @override
  String get pronounceTextTooLong => '文章が長すぎて発音できない';

  @override
  String get pronounceFailed => '発音を再生できませんでした';

  @override
  String get pronounceCreditsExhausted => '発音を生成するのに十分なクレジットがありません';

  @override
  String get pronounceSignInRequired => 'サインインして発音を聞く';

  @override
  String get assessmentPlayMyRecording => '私の録音を再生する';

  @override
  String get assessmentStopMyRecording => '録音を停止してください';

  @override
  String get assessmentRecordingUnavailable => '録音ファイルが利用できません';

  @override
  String get assessmentPlayMyClip => 'この単語の録音を再生してください';

  @override
  String get assessmentStopMyClip => 'この言葉の録音をやめる';

  @override
  String get assessmentClipUnavailable => 'この単語の録音クリップはありません';

  @override
  String get subscriptionTierCatalogTitle => 'プランを選択してください';

  @override
  String get subscriptionTierCatalogDescription =>
      'すべての層に同じ AI 機能が含まれています。クレジット枠と請求サイクルを選択し、支払い方法を選択します。';

  @override
  String get subscriptionTierCatalogRecommended => '推奨';

  @override
  String get subscriptionTierCatalogChoosePro => 'プロを選択';

  @override
  String get subscriptionTierCatalogExtendPro => 'エクステンドプロ';

  @override
  String get subscriptionTierCatalogChooseLite => 'ライトを選択してください';

  @override
  String get subscriptionTierCatalogExtendLite => 'エクステンドライト';

  @override
  String get subscriptionTierCatalogNotSelected => 'ダウングレードは利用できません';

  @override
  String get subscriptionUpgradedToLite => 'これであなたは Lite になりました - 楽しんでください!';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$amount / $unit — Stripe 経由で請求されます';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return '$percent% 割引';
  }

  @override
  String get subscriptionTierCatalogPerMonth => '月';

  @override
  String get subscriptionTierCatalogPerYear => '年';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return '$tier · $interval の支払い方法を選択してください';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      '自動更新によりサブスクリプションが継続的に維持され、自動的に更新されます。1 回限りの支払いでは、自動更新のない固定前払い期間が購入されます。';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      'すでにアクティブな自動更新サブスクリプションをお持ちです。キャンセルして支払いオプションを切り替えます。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => '自動更新';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      '推奨 — 自動的に更新されます。いつでもキャンセルできます。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote =>
      'Stripe 経由で請求される';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => '1回払い';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      '自動更新はありません。一定期間分を前払いしてお支払いいただきます。';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => '1回払い';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta => '自動更新で購読する';

  @override
  String get subscriptionBalanceToCreditsTitle => '残高を永久クレジットに変換する';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return '$usd のレガシー残高を、クレジット ページで ~$credits 永久クレジットに移動します。';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      '以前の入金の残高があれば、ここで永久クレジットに変換します。';

  @override
  String get subscriptionBalanceToCreditsCta => 'クレジットに変換';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle => '残高移行は近日開始予定';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return 'レガシー残高に $usd があります。クレジットへの転送フローは、将来のアップデートでデスクトップ アプリに展開される予定です。それまでは、Web アプリで残高を管理してください。';
  }

  @override
  String get onboardingTipSkip => 'スキップ';

  @override
  String get onboardingTipHomeImportTitle => 'メディアをインポートする';

  @override
  String get onboardingTipHomeImportBody =>
      'ローカル ファイルまたは YouTube ビデオを持ち込んで練習してください。';

  @override
  String get onboardingTipHomeCraftTitle => 'クラフト';

  @override
  String get onboardingTipHomeCraftBody => 'ビデオがまだない場合は、テキストから練習用の音声を作成します。';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => 'トランスクリプトを追加する';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      'ファイルから字幕を抽出するか、字幕ファイルをインポートして、一行ずつ練習できるようにします。';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => 'トランスクリプトを取得する';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      'この YouTube ビデオのキャプションをクラウドから取得して、練習をロック解除します。';

  @override
  String get onboardingTipEchoTitle => 'エコーモード';

  @override
  String get onboardingTipEchoBody => 'エコーをオンにして各セリフをシャドウイングし、音声に合わせて話す練習をします。';

  @override
  String get onboardingTipRecordTitle => '自分自身を記録する';

  @override
  String get onboardingTipRecordBody => '自分の声をラインに録音して、元の音声と比較します。';

  @override
  String get onboardingTipAssessTitle => '発音を評価する';

  @override
  String get onboardingTipAssessBody => '録音後、そのテイクの発音フィードバックを確認してください。';

  @override
  String get settingsResetProductTipsTitle => '製品のヒントをリセットする';

  @override
  String get settingsResetProductTipsSubtitle =>
      '新規の場合と同様に、ホームとプレーヤーのヒントを再度表示します。';

  @override
  String get settingsResetProductTipsConfirmTitle => '製品のヒントをリセットしますか?';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'クラフト、インポート、トランスクリプト、および練習に関するヒントが再び表示されます。ライブラリとアカウントは変更されません。';

  @override
  String get settingsResetProductTipsConfirmAction => 'ヒントをリセットする';

  @override
  String get settingsResetProductTipsDone => '製品ヒントのリセット';

  @override
  String get settingsAnalyticsCaptureTitle => '使用状況分析';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'Enjoy の改善に役立てるため、匿名の使用状況データを共有します。メディア、トランスクリプト、メモなどは決して含めないでください。';

  @override
  String get transcriptEmptyFetchYoutube => 'トランスクリプトを取得する';

  @override
  String homeGoalOfMinutes(int minutes) {
    return '$minutes 分';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal 分 · $left 分';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal 分';
  }

  @override
  String get homeContinueAction => '続く';

  @override
  String get homeOpenLibrary => '図書館を開く';

  @override
  String homeContinueLine(int line, int total) {
    return '$total の行 $line';
  }

  @override
  String get homeContinueEchoOn => 'エコーオン';

  @override
  String get mediaRelativeToday => '今日';

  @override
  String get mediaRelativeYesterday => '昨日';

  @override
  String libraryTileAdded(String date) {
    return '$dateを追加しました';
  }

  @override
  String get vocabularyOverline => 'あなたの単語帳';

  @override
  String vocabularyReviewDueAction(int count) {
    return '$count のレビュー期限';
  }

  @override
  String get vocabularyDueToday => '今日が期限';

  @override
  String vocabularyDueEstimate(int minutes) {
    return '今日またはそれ以前に予定されている単語 · 約 $minutes 分';
  }

  @override
  String get vocabularyByStatus => 'ステータス別';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の単語が待機中です',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      '今日またはそれ以前に予定されている言葉。スペースはカードを裏返します。 1、2、3 が評価しています。';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => '少ない';

  @override
  String get vocabularyMore => 'もっと';

  @override
  String get vocabularyProBadge => 'プロ';

  @override
  String get libraryOverlineLocal => 'このデバイス上で';

  @override
  String get libraryOverlineCloud => 'Enjoy アカウントに保存されました';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$query」の検索結果は $count 件です',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => 'アカウントから同期されました';

  @override
  String get profileCreditsToday => '今日のクレジット';

  @override
  String get profileCreditsUsageLink => '使用法';

  @override
  String get profileCreditsResetsDaily => '毎日リセットされる';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return '毎日リセット、さらに $count 永久クレジット';
  }

  @override
  String get profileCreditsRunningLow => '今日のクレジットはもうすぐ使い果たされます';

  @override
  String get profilePracticeEmptyHint => '最初のエコー セッションを開始してこれらを入力します';

  @override
  String get profileMinutesUnit => '分';

  @override
  String get profileSettingsHint => '外観、AIプロバイダー、録音、ショートカット';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count期限';
  }

  @override
  String get settingsSectionAccount => 'アカウント';

  @override
  String get settingsSectionAccountHint => 'Enjoy ID とサインアウト';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '今日の $used / $limit';
  }

  @override
  String get discoverOverline => 'あなたがフォローしている YouTube チャンネル';

  @override
  String get discoverRecentUploads => '最近のアップロード';

  @override
  String discoverUpdatedAgo(String age) {
    return '$ageを更新しました';
  }

  @override
  String discoverHoursAgo(int count) {
    return '$count時間前';
  }

  @override
  String discoverDaysAgo(int count) {
    return '$count日前';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '$count分前';
  }

  @override
  String get discoverJustNow => 'ちょうど今';

  @override
  String get discoverAddToLibraryAction => 'ライブラリに追加';

  @override
  String get discoverStripSubscribe => '購読する';

  @override
  String get subscriptionSummaryCurrentPlan => '現在の計画';

  @override
  String get subscriptionSummaryStatus => '状態';

  @override
  String get subscriptionSummaryExpiration => '有効期限';

  @override
  String get subscriptionSummaryDailyCredits => '1 日あたりのクレジット制限';

  @override
  String get subscriptionChoosePlan => 'プランを選択してください';

  @override
  String get creditsUsageUtcDates => 'UTC の日付';

  @override
  String get subscriptionPackagesLink => 'クレジットパッケージ';

  @override
  String get playerEchoShort => 'エコー';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return '$total の行 $line';
  }

  @override
  String syncLastSyncToday(String time) {
    return '今日、$time';
  }

  @override
  String get syncRowWaiting => '待っている';

  @override
  String get syncRowFailed => '失敗した';

  @override
  String syncRowRetries(int count) {
    return '$count の試行';
  }

  @override
  String get syncEntityRecording => '録音';

  @override
  String get syncEntityVocabulary => '語彙項目';

  @override
  String get assessmentWordsSection => '言葉';

  @override
  String get assessmentMarginOverline => '発音';

  @override
  String get assessmentLevelExcellent => '素晴らしい';

  @override
  String get assessmentLevelGood => '良い';

  @override
  String get assessmentLevelFair => '公平';

  @override
  String get assessmentLevelPoor => '仕事が必要です';

  @override
  String get playerMore => 'もっと';

  @override
  String get playerMoreTranscriptSection => '成績証明書';

  @override
  String get playerMoreAddSubtitleFile => '字幕ファイルを追加…';

  @override
  String get playerMoreUseEmbeddedSubtitles => '埋め込み字幕を使用する…';

  @override
  String get playerMoreCreateAiTranscript => 'AI トランスクリプトを作成…';

  @override
  String get playerMoreTranscribeAgain => 'もう一度転写して…';

  @override
  String get playerMoreAddWordTimings => '単語のタイミングと IPA を追加';

  @override
  String get playerMoreAddIpa => '発音を追加 (IPA)';

  @override
  String get playerMoreRefreshFromCloud => 'クラウドからリフレッシュ';

  @override
  String get playerMoreEditTranscript => 'トランスクリプトを編集する';

  @override
  String get transcriptEditorTitle => 'トランスクリプトを編集する';

  @override
  String get transcriptEditorSave => '保存';

  @override
  String get transcriptEditorSaved => 'トランスクリプトが更新されました';

  @override
  String get transcriptEditorSaveFailed => 'トランスクリプトを保存できませんでした。もう一度試してください。';

  @override
  String get transcriptEditorInvalidTiming =>
      '開始と継続時間は、1.25 のように秒単位で指定する必要があります。';

  @override
  String get transcriptEditorEmpty => 'このメディアには編集するトランスクリプトがありません。';

  @override
  String get transcriptEditorNoCues => 'このトランスクリプトには編集する行がありません。';

  @override
  String get transcriptEditorDiscardTitle => '保存されていない編集内容を破棄しますか?';

  @override
  String get transcriptEditorDiscardMessage => 'このトランスクリプトに対する編集内容は保存されていません。';

  @override
  String get transcriptEditorDiscardConfirm => '破棄';

  @override
  String transcriptEditorLineLabel(int index) {
    return '$index行';
  }

  @override
  String get transcriptEditorFieldStart => '開始(秒)';

  @override
  String get transcriptEditorFieldDuration => '継続時間 (秒)';

  @override
  String get playerMoreDownloadTranscript => 'トランスクリプトをダウンロード…';

  @override
  String get playerMoreMediaSection => 'メディア';

  @override
  String get playerMoreEditDetails => '詳細の編集';

  @override
  String get playerMoreExportLoopClip => 'ループをクリップとしてエクスポート…';

  @override
  String get playerMoreExportLoopClipSuccess => 'ループクリップがエクスポートされました';

  @override
  String get playerMoreExportLoopClipFailed => 'ループクリップをエクスポートできませんでした';

  @override
  String get playerMoreExportLoopClipFfmpegMissing => 'FFmpeg はこのデバイスでは利用できません';

  @override
  String get playerMoreKeyboardShortcuts => 'キーボードショートカット';

  @override
  String get subtitlesPanelTitle => '字幕と表示';

  @override
  String get subtitlesSectionSubtitles => '字幕';

  @override
  String get subtitlesSectionDisplay => '画面';

  @override
  String get transcriptTypefaceLabel => '転写タイプ';

  @override
  String get transcriptTypefaceBook => '本';

  @override
  String get transcriptTypefaceClean => 'クリーン';

  @override
  String get subtitlesHighlightSpokenWord => '話された単語を強調表示する';

  @override
  String get subtitlesHighlightSpokenWordHint => '言われている各単語に下線を引きます。';

  @override
  String get subtitlesIpaUnderWords => '言葉の下のIPA';

  @override
  String get subtitlesIpaUnderWordsHint => '単語をタップして聞きます。';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      '最初に単語のタイミングと IPA を追加します (... 続きを読む)。';

  @override
  String get subtitlesNeedsWordTimingsBelow => '最初に単語のタイミングと IPA を追加します (下記)。';

  @override
  String get subtitlesManageFromMore => '· · 続きからトランスクリプトを追加または置き換えます。';

  @override
  String get transcriptEnrichRunningOwned => '単語のタイミングと発音を生成する';

  @override
  String get transcriptEnrichRunningYoutube => '発音の生成';

  @override
  String get playerDictateShort => '口述する';

  @override
  String get playerDictateHintHover => 'ディクテーション · 聞いてから、線にカーソルを合わせると覗き見できます';

  @override
  String get playerDictateHintHold => '長押しして表示します';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 行を練習済み',
      zero: 'まだ練習した行はありません',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return '環状線 $line';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return '循環線 $start～$end';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '${seconds}s · + で行を追加、- で 1 行削除';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return '$total の記録 · $elapsed';
  }

  @override
  String playerDockDictatingLine(int line) {
    return 'ディクテーションライン $line';
  }

  @override
  String get playerDockDictateHover => '線にカーソルを合わせると覗き見できます';

  @override
  String get playerDockDictateHold => '長押しして表示';

  @override
  String get playerRepeatOff => 'リピート：オフ';

  @override
  String get playerRepeatItem => 'この項目を繰り返します';

  @override
  String get playerRepeatLoop => 'エコーループを繰り返す';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return '$number に乗ります';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count テイク',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => 'まだ得点されていません。クリックして得点してください';

  @override
  String get takeNotScoredTap => 'まだ得点されていません · タップして得点します';

  @override
  String get takesMarginTitleClick => 'あなたのテイク · クリックして再生';

  @override
  String get takesMarginTitleTap => 'あなたのテイク · タップして再生';

  @override
  String get takesPitchOnLoop => 'ループ上のピッチコンター';

  @override
  String lookupInThisAudio(String time) {
    return 'この音声では · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return 'このビデオでは · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return '$number を受験する · 評価';
  }

  @override
  String get settingsSectionNetwork => 'ネットワーク';

  @override
  String get settingsSectionNetworkHint => 'プロキシとVPNルーティング';

  @override
  String get settingsNetworkProxyModeTitle => 'プロキシモード';

  @override
  String get settingsNetworkProxyModeSystem => 'システム';

  @override
  String get settingsNetworkProxyModeManual => 'マニュアル';

  @override
  String get settingsNetworkProxyModeDirect => '直接';

  @override
  String get settingsNetworkProxyModeHint =>
      'システムは OS プロキシ (Clash、sing-box など) に従います。マニュアルは以下のアドレスを使用します。直接はすべてのプロキシをバイパスします。';

  @override
  String get settingsNetworkProxyUrlLabel => 'プロキシアドレス';

  @override
  String get settingsNetworkProxyUrlHint => '127.0.0.1:7890 または http://ホスト:ポート';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'HTTP プロキシをホスト:ポートとして入力します。 SOCKS プロキシはサポートされていません。';

  @override
  String get settingsNetworkProxySave => 'プロキシの保存';

  @override
  String get settingsNetworkProxySaved => 'プロキシ設定が保存されました。';

  @override
  String get settingsNetworkEffectiveTitle => '効果的なプロキシ';

  @override
  String get settingsNetworkEffectiveDirect => '直接 (プロキシなし)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => 'テスト接続';

  @override
  String get settingsNetworkTestRunning => 'テスト中...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: $route 経由で $ms ミリ秒で到達可能';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: $route ($error) 経由で失敗しました';
  }

  @override
  String get playerDictationVoiceMode => '声';

  @override
  String get playerDictationTextMode => '文章';

  @override
  String get playerDictationVoiceHint => '聞いて声で言い返します。準備ができたら「録音」をタップします。';

  @override
  String get playerDictationVoiceHintHotkey =>
      '聞いて声で言い返します。 「録音」をタップするか、準備ができたら「R」を押します。';

  @override
  String get playerDictationTextPlaceholder => '聞こえた内容を入力してください...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '約 $total ワードの $typed';
  }

  @override
  String get playerDictationCheckAnswer => '答えを確認する';

  @override
  String get playerDictationCheckingVoice => '音声を文字に起こしています...';

  @override
  String get playerDictationTryAgain => 'もう一度やり直してください';

  @override
  String get playerDictationNextLine => '次の行';

  @override
  String get playerDictationRetryTranscription => '転写を再試行する';

  @override
  String get playerDictationLegendCorrect => '正しい';

  @override
  String get playerDictationLegendMissed => '逃した';

  @override
  String get playerDictationLegendExtra => '余分な';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count 正解';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count を逃しました';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count エクストラ';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return '以前のディクテーション ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '$accuracy% の精度';
  }

  @override
  String get playerDictationRecordAgain => '再度録音する';

  @override
  String get playerDictationRecordRetelling => '記録の語り直し';

  @override
  String get playerDictationRecordRetellingHotkey => 'レコードリテリング(R)';

  @override
  String get playerDictationHeaderListen => 'ディクテーション — 聞いて言い直す';

  @override
  String get playerDictationHeaderChecked => 'ディクテーション — チェック済み';

  @override
  String get playerDictationNoSpeechDetected => '音声が検出されませんでした';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft は Enjoy Cloud 上でネイティブに実行されます (カスタム API キーは必要ありません)。';

  @override
  String craftEchoToday(int count) {
    return '今日のエコー ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return 'デイリーエコー $current / $total';
  }

  @override
  String get craftDailyEchoNext => '次';

  @override
  String get craftVariantNatural => '自然';

  @override
  String get craftVariantConcise => '簡潔';

  @override
  String get craftVariantFormal => 'フォーマル';

  @override
  String get craftUpgradeDiffLabel => 'あなたのフレーズからアップグレード';

  @override
  String craftChunkSaved(String phrase) {
    return '「$phrase」を語彙に保存しました';
  }

  @override
  String get craftChunkSaveHint => 'タップして語彙に保存';

  @override
  String get craftInputPlaceholder => 'マイクを入力するか押し続けて話します...';

  @override
  String get craftLongTextHint => '長いテキストが Echo Player で直接開きます';

  @override
  String get craftEmptyTitle => '日常の考えをネイティブのスピーチに変える';

  @override
  String get craftEmptyChip1 => 'このスケジュールは厳しすぎるので、2 日遅らせましょう。';

  @override
  String get craftEmptyChip2 => 'すぐにご検討いただきありがとうございます。本当に感謝しています。';

  @override
  String get craftEmptyChip3 => 'コーヒーを飲みながら 5 分間同期していただけますか?';

  @override
  String get craftStreamingTranscribing => '音声を文字に起こしています...';

  @override
  String get craftStreamingRewriting => 'ネイティブ表現を作成しています...';

  @override
  String get craftStreamingSynthesizing => '音声を合成中...';

  @override
  String get craftEntryDeletedUndo => 'エントリが削除されました';

  @override
  String get craftUndoAction => '元に戻す';

  @override
  String get craftEditSourceTitle => '編集と再作成';

  @override
  String get craftVoicePickerTitle => '音声を選択';

  @override
  String get craftVoiceProLocked => 'Enjoy Proで利用可能';

  @override
  String get craftMiniEchoTooltip => 'ミニエコーの練習';

  @override
  String get craftTodayLabel => '今日';

  @override
  String get craftYesterdayLabel => '昨日';

  @override
  String get craftSendAction => '送信';

  @override
  String get craftDeleteAction => '消去';

  @override
  String get craftIpaToggleTooltip => '発音記号を表示';

  @override
  String get craftLanguageAndVoiceTitle => '学習言語と音声';

  @override
  String get craftHoldToTalk => '長押しで話す';

  @override
  String get craftReleaseToSend => '離して送信';

  @override
  String get craftSlideUpToCancel => '上にスライドしてキャンセル';

  @override
  String get craftReleaseToCancel => '指を離してキャンセル';

  @override
  String get craftVoiceHoldHint => '長押しして話し、離すと送信します';

  @override
  String get craftClickToSpeak => '話す';

  @override
  String get craftOpenTextComposer => '入力または貼り付け';

  @override
  String get craftComposerTitle => 'ひとこと入力';

  @override
  String get craftComposerShortHint => '短文モード · クラフトに保存（自然・簡潔・フォーマル）。長文はライブラリへ';

  @override
  String get craftComposerExpand => '拡大';

  @override
  String craftNotesToggleLabel(int count) {
    return '表現ポイント · $count';
  }

  @override
  String get craftSaveChunkAction => '保存';

  @override
  String get craftChunkSavedAction => '保存済み';

  @override
  String get craftSaveAllChunksAction => 'すべての表現を単語帳に保存';

  @override
  String get craftCopyExpressionAction => '表現をコピー';

  @override
  String get craftMoreActionsTooltip => 'その他の操作';

  @override
  String get craftFullReportAction => '詳細レポート';

  @override
  String get craftTapRecordHint => 'タップして音読';

  @override
  String get craftRecordingLabel => '録音中…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => '正確';

  @override
  String get craftShortCompleteness => '網羅';

  @override
  String get craftShortFluency => '流暢';

  @override
  String get craftShortProsody => '韻律';

  @override
  String get craftSaveToLibraryAction => 'ライブラリに保存';

  @override
  String get craftSaveToLibrarySuccess => 'ライブラリに保存しました。';

  @override
  String get craftSaveToLibraryFailed => '音声をライブラリに保存できませんでした。';

  @override
  String get craftDownloadAudioAction => '音声をダウンロード';

  @override
  String get craftDownloadAudioSuccess => '音声をダウンロードしました。';

  @override
  String get craftDownloadAudioFailed => '音声をダウンロードできませんでした。';

  @override
  String get settingsLanguageSyncDialogTitle => '関連する言語設定も更新しますか？';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return '表示言語は母国語または学習言語と一致させる必要があります。表示言語を$displayLanguageに変更すると、母国語も$nativeLanguageに更新されます。';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return '表示言語は母国語または学習言語と一致させる必要があります。母国語を$nativeLanguageに変更すると、表示言語も$displayLanguageに更新されます。';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return '表示言語は母国語または学習言語と一致させる必要があります。学習言語を$learningLanguageに変更すると、表示言語も$displayLanguageに更新されます。';
  }

  @override
  String get settingsLanguageSyncConfirmAction => '更新する';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count クレジット/日';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count クレジット/日（無料版の $multiplier 倍）';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => '請求を管理';

  @override
  String subscriptionManageInStore(String store) {
    return '$store で管理';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return '$store 経由で請求されます。プランの変更や解約は $store で行ってください。';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return '$min～$maxか月の間で入力してください';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% ボーナス';
  }

  @override
  String get subscriptionRestorePurchases => '購入を復元';

  @override
  String get subscriptionRestorePurchasesSuccess => '購入内容を復元しました。';

  @override
  String get subscriptionRestorePurchasesEmpty => '復元できる購入履歴が見つかりませんでした。';

  @override
  String get subscriptionManageSubscription => 'サブスクリプションを管理';

  @override
  String get subscriptionPrivacyPolicy => 'プライバシーポリシー';

  @override
  String get subscriptionTermsOfUse => '利用規約';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      '現在の期間終了の 24 時間前までに解約しない限り、サブスクリプションは自動更新されます。ストアのアカウント設定からいつでも管理・解約できます。';

  @override
  String get subscriptionStoreConflictStripeActive =>
      '外部で請求される有効なサブスクリプションがあります。ストアから登録する前に管理または解約してください。';

  @override
  String get subscriptionStorePurchaseSuccess => 'サブスクリプションを更新しました。';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '$credits 永久クレジットを追加しました。';
  }

  @override
  String get creditsPackageTierStarter => 'スターター';

  @override
  String get creditsPackageTierStandard => 'スタンダード';

  @override
  String get creditsPackageTierPro => 'プロパック';

  @override
  String get authDeleteAccount => 'アカウントを削除';

  @override
  String get authDeleteAccountHint => 'アカウントとクラウドデータを完全に削除します';

  @override
  String get authDeleteAccountConfirmTitle => 'アカウントを削除しますか？';

  @override
  String get authDeleteAccountConfirmMessage =>
      'アカウントとクラウドデータは完全に削除されます。この操作は取り消せません。';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      'アカウントを削除しても App Store のサブスクリプションは自動的には解約されません。今後の課金を防ぐため、Apple アカウントの設定から解約してください。';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      'アカウントを削除しても Google Play の定期購入は自動的には解約されません。今後の課金を防ぐため、Google Play の定期購入設定から解約してください。';

  @override
  String get authDeleteAccountManageAppleSubscription =>
      'App Store のサブスクリプションを管理';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'Google Play の定期購入を管理';

  @override
  String get authDeleteAccountConfirmAction => '完全に削除';

  @override
  String get authDeleteAccountSuccess => 'アカウントを削除しました';

  @override
  String get authDeleteAccountFailed => 'アカウントを削除できませんでした。もう一度お試しください。';

  @override
  String get authDeleteAccountRateLimited => '操作が多すぎます。しばらくしてからお試しください。';

  @override
  String get authDeleteAccountSessionExpired =>
      'セッションの有効期限が切れました。再度サインインしてください。';

  @override
  String get authDeleteAccountSubscriptionLinkFailed => 'サブスクリプション設定を開けませんでした。';

  @override
  String get subtitlesImportPreviewTitle => 'バイリンガル字幕のプレビュー';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
      one: '1 件',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => '学習トラックと訳文に分割';

  @override
  String get subtitlesImportSplitModeSingle => '単一トラックのままにする';

  @override
  String get subtitlesImportPrimaryLanguageLabel => '学習トラックの言語';

  @override
  String get subtitlesImportSecondaryLanguageLabel => '訳文トラックの言語';

  @override
  String get subtitlesImportSwapTracks => 'トラックを入れ替え';

  @override
  String get subtitlesImportPreviewPrimaryLabel => '学習';

  @override
  String get subtitlesImportPreviewTranslationLabel => '訳文';

  @override
  String get subtitlesImportSameLanguageError =>
      '学習トラックと訳文トラックには異なる言語を指定してください。';

  @override
  String get subtitlesImportPreviewHint =>
      '訳文行は別トラックに分離されるため、シャドーイングとディクテーションは学習トラックのみを比較します。';

  @override
  String get asrPreflightTitle => 'AI 字幕を生成しますか？';

  @override
  String asrPreflightBody(String eta, int credits) {
    return '推定時間: $eta · 推定クレジット: $credits。クラウド文字起こしのクレジットを消費します。';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return '$minutes 分の音声の字幕生成には数分（推定 $eta）かかり、約 $credits クレジットを消費する場合があります。続行しますか？';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ローカル字幕トラックを $count 件検出し、AI 文字起こしの代わりにインポートしました。',
      one: 'ローカル字幕トラックを 1 件検出し、AI 文字起こしの代わりにインポートしました。',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '約$seconds秒';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '約$minutes分';
  }

  @override
  String get importFailureTitle => 'インポートを完了できませんでした';

  @override
  String get importFailureChooseSubtitle => '字幕ファイルを選択';

  @override
  String get importFailureTrySample => 'サンプルを試す';

  @override
  String importBatchProgress(int current, int total) {
    return '$total 件中 $current 件目をインポート中…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件インポートしました',
      one: '1 件インポートしました',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return '$total 件中 $succeeded 件インポート、$failed 件失敗しました。';
  }

  @override
  String get homeSampleLaunchFailed => 'スターターサンプルを開けませんでした。';

  @override
  String get homeEntrySampleTitle => 'スターターサンプルで1文練習';

  @override
  String get homeEntrySampleHint => '厳選された3つの日常フレーズで、60秒以内に最初の発話を始められます。';

  @override
  String get homeEntryCraftTitle => 'Craft で直接話してみる';

  @override
  String get homeEntryCraftHint => 'メディアは不要です。言いたいことを自然な英語にしてすぐ練習できます。';

  @override
  String get homeEntryOwnMediaTitle => '動画・音声を読み込む';

  @override
  String get homeEntryOwnMediaHint => 'ローカルファイルや YouTube リンクを選んでシャドーイングできます。';

  @override
  String get craftFromPlayerLabel => 'プレーヤーから';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return 'プレーヤーから · $lineNumber 行目';
  }

  @override
  String get craftBackToPlayer => 'プレーヤーに戻る';

  @override
  String get craftUseBorrowedLine => 'この文を使う';

  @override
  String get playerMoreCraftCurrentLine => 'この行を Craft で練習';

  @override
  String get todayFiveOverline => '今日の5分間';

  @override
  String get todayFiveTitle => '毎日の短いスピーキングセット';

  @override
  String get todayFiveStartAction => '今日の5分を始める';

  @override
  String todayFiveLineCount(int count) {
    return '$count 文';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '昨日 $count';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '復習 $count';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '新規 $count';
  }

  @override
  String todayFiveMixSample(int count) {
    return 'サンプル $count';
  }

  @override
  String get todayFiveSampleFallbackHint => '履歴が増えるまで、厳選された3つの日常フレーズから始めましょう。';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => '昨日';

  @override
  String get todayFiveSlotStruggle => '要復習';

  @override
  String get todayFiveSlotFresh => '新規';

  @override
  String get todayFiveSlotSample => 'サンプル';

  @override
  String get todayFiveListenOnlyToggle => '聴くだけモード';

  @override
  String get todayFiveListenOnlyHint => '声を出せない時は聴いて確認し、完了にできます。';

  @override
  String get todayFiveSpeakingHint => '1〜2回声に出して読んでから次へ進みましょう。';

  @override
  String todayFivePreviousScore(int score) {
    return '前回のスコア: $score';
  }

  @override
  String get todayFiveOpenSample => 'サンプルを開く';

  @override
  String get todayFiveOpenInCraft => 'Craft で開く';

  @override
  String get todayFiveOpenInPlayer => 'プレーヤーで開く';

  @override
  String get todayFiveSkipAction => 'スキップ';

  @override
  String get todayFiveMarkDoneAction => '完了 · 次へ';

  @override
  String get todayFiveMarkListenedAction => '聴いた · 次へ';

  @override
  String get todayFiveSummaryTitle => '今日のセット完了';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return '所要時間 $elapsed。明日も続けましょう。';
  }

  @override
  String get todayFiveSummaryPracticed => '発話';

  @override
  String get todayFiveSummaryListened => '聴くだけ';

  @override
  String get todayFiveSummarySkipped => 'スキップ';

  @override
  String get todayFiveSummaryDoneAction => 'ホームに戻る';
}

/// The translations for Japanese, as used in Japan (`ja_JP`).
class AppLocalizationsJaJp extends AppLocalizationsJa {
  AppLocalizationsJaJp() : super('ja_JP');

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => 'ライブラリ';

  @override
  String get librarySourceLocal => '地元';

  @override
  String get librarySourceCloud => '雲';

  @override
  String get librarySourceCloudEyebrow => '雲';

  @override
  String get librarySourceSwitchSemantics => 'ライブラリソース';

  @override
  String get librarySourceToggleToCloud => 'クラウドに切り替える';

  @override
  String get librarySourceToggleToLocal => 'ローカルに切り替える';

  @override
  String get homeTitle => 'ホーム';

  @override
  String get homeRecentMedia => '最近のメディア';

  @override
  String get homeGreetingMorning => 'おはよう';

  @override
  String get homeGreetingAfternoon => 'こんにちは';

  @override
  String get homeGreetingEvening => 'こんばんは';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting、$name';
  }

  @override
  String get homeEmptyTitle => '最近のメディアはありません';

  @override
  String get homeContinuePracticing => '練習を続ける';

  @override
  String homeContinueProgressSemantics(int percent) {
    return '$percent パーセント完了';
  }

  @override
  String homeContinueOpenSemantics(String title) {
    return '練習を続けてください、$title';
  }

  @override
  String get homeEmptyHint => 'メディアをインポートするか、ここにファイルをドロップして開始します。';

  @override
  String get libraryTabAudio => 'オーディオ';

  @override
  String get libraryTabVideo => 'ビデオ';

  @override
  String get libraryEmptyAudioTitle => '音声が見つかりませんでした';

  @override
  String get libraryEmptyAudioHint => 'ライブラリにはオーディオ コンテンツが含まれていません。';

  @override
  String get libraryEmptyVideoTitle => '動画が見つかりませんでした';

  @override
  String get libraryEmptyVideoHint => 'ライブラリにはビデオ コンテンツが含まれていません。';

  @override
  String get librarySearchNoMatchesTitle => '一致しません';

  @override
  String get librarySearchNoMatchesHint => 'ライブラリにはこの検索に一致するものはありません。';

  @override
  String get librarySearchHint => 'ライブラリを検索する';

  @override
  String get librarySearchClear => '検索をクリア';

  @override
  String get libraryDeleteFailed => 'このアイテムを削除できませんでした。もう一度やり直してください。';

  @override
  String get transcriptAccessibilityTranscriptList => '成績証明書';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time。 $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => '現在の再生行。';

  @override
  String get transcriptAccessibilityEchoRegion => 'エコー練習領域。';

  @override
  String get transcriptAccessibilityEchoCurrentLine => '現在のエコー ライン。';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の録音',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => 'トランスクリプトは利用できません';

  @override
  String get transcriptErrorFriendlyHint =>
      '別の字幕トラックを選択するか、ファイルをインポートしてみてください。';

  @override
  String get transcriptErrorYoutubeHint =>
      'この動画の字幕を読み込めませんでした。接続を確認して再試行してください（字幕がない動画もあります）。';

  @override
  String get transcriptFetchingSubtitles => '字幕を取得中…';

  @override
  String get asrStatusExtracting => '音声を抽出中…';

  @override
  String get asrStatusUploading => '音声をアップロードしています…';

  @override
  String get asrLanguageTitle => '話し言葉';

  @override
  String get asrLanguageAutoDetect => '言語を自動検出';

  @override
  String get asrStatusRecognizing => '認識中…';

  @override
  String get asrStatusPolling => '文字起こし中…';

  @override
  String get asrStatusSaving => '保存中…';

  @override
  String get asrStatusSuccess => '転写準備完了';

  @override
  String get asrStatusCancelled => 'キャンセル';

  @override
  String get asrErrorGeneric => 'トランスクリプトを生成できませんでした';

  @override
  String get asrErrorFfmpegUnavailable => 'このデバイスでは音声抽出は利用できません';

  @override
  String get asrErrorFfmpegUnavailableHint =>
      'ffmpeg をインストールするか、別のビデオ ファイルを使用してください。';

  @override
  String get asrErrorNoAudioTrack => 'このファイルには文字起こしする音声がありません';

  @override
  String get asrErrorExtractionFailed => '音声を抽出できませんでした。もう一度試してください。';

  @override
  String get asrErrorFileTooLarge => 'このファイルは大きすぎて転写できません';

  @override
  String get asrErrorUnsupportedSource => 'このソースはサポートされていません';

  @override
  String get asrErrorUnsupportedMedia => 'この音声形式は長い文字起こしにはサポートされていません';

  @override
  String get asrErrorProviderTimeout => '文字起こしがタイムアウトしました。もう一度試してください。';

  @override
  String get asrErrorProviderRetryable => '転写に失敗しました。もう一度試してください。';

  @override
  String get asrErrorByokMissing => 'AI プロバイダーをセットアップしてトランスクリプトを生成する';

  @override
  String get asrErrorByokMissingHint => '[設定] → [AI プロバイダー] を開いて資格情報を追加します。';

  @override
  String get asrErrorCreditsExhausted => 'Enjoy クレジットをすべて使い切りました';

  @override
  String get asrErrorCreditsExhaustedHint =>
      'トランスクリプトを継続的に生成するには、プランをアップグレードしてください。';

  @override
  String get asrErrorProviderAuth =>
      'AI プロバイダーがこれらの認証情報を拒否しました。 「設定」→「AI プロバイダー」を開いてキーを確認します。';

  @override
  String get asrErrorSessionExpired => 'セッションの有効期限が切れました。再度サインインしてください。';

  @override
  String get asrErrorRateLimited => 'リクエストが多すぎます。しばらく待ってから、もう一度試してください。';

  @override
  String get asrErrorServiceUnavailable =>
      '文字起こしサービスは一時的にご利用いただけません。後でもう一度試してください。';

  @override
  String get asrErrorNetwork => 'ネットワークエラー。接続を確認して再試行してください。';

  @override
  String get asrErrorNoSpeech => 'この音声では音声が検出されませんでした';

  @override
  String get asrLongMediaConfirmTitle => 'しばらく時間がかかる場合があります';

  @override
  String asrLongMediaConfirmBody(int minutes) {
    return '$minutes 分の音声のトランスクリプトを生成するには数分かかり、大量のクレジットを消費する場合があります。続く？';
  }

  @override
  String get asrLongMediaConfirmContinue => '続く';

  @override
  String get asrLongMediaConfirmCancel => 'キャンセル';

  @override
  String get actionOpenFiles => 'ファイルを開く';

  @override
  String get actionImport => '輸入';

  @override
  String get importFromFile => 'ファイルから…';

  @override
  String get importFromYoutube => 'YouTube URLより…';

  @override
  String get discoverTitle => 'ディスカバー';

  @override
  String get discoverBrowseAction => '閲覧する 発見する';

  @override
  String get discoverRecommendedHeading => '推奨';

  @override
  String get discoverSubscriptionsHeading => '定期購入';

  @override
  String get discoverTimelineHeading => '最近のアップロード';

  @override
  String get discoverSubscribeTitle => 'チャンネル登録する';

  @override
  String get discoverSubscribeHint => 'YouTube チャンネル URL または @handle を貼り付けます。';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => '購読する';

  @override
  String get discoverSubscribed => 'チャンネル登録しました';

  @override
  String get discoverSubscribedLabel => '購読しました';

  @override
  String get discoverSubscribeFailed => 'そのチャンネルを購読できませんでした。';

  @override
  String get discoverUnsubscribeAction => '購読を解除する';

  @override
  String get discoverUnsubscribed => 'チャンネル登録を解除しました';

  @override
  String get discoverViewFeed => 'フィードを見る';

  @override
  String get discoverAddToLibrary => 'ライブラリに追加';

  @override
  String get discoverAddedToLibrary => 'ライブラリに追加されました';

  @override
  String get discoverAddFailed => 'このビデオを追加できませんでした。';

  @override
  String get discoverInLibrary => '図書館内';

  @override
  String get discoverPlay => '遊ぶ';

  @override
  String get discoverFeedEmptyTitle => 'フィードにまだ動画がありません';

  @override
  String get discoverFeedEmptyHint => 'チャンネルに登録し、更新して最近のアップロードを読み込みます。';

  @override
  String get discoverFeedErrorTitle => 'フィードを読み込めませんでした';

  @override
  String get discoverFeedErrorHint => '接続を確認して、もう一度試してください。';

  @override
  String get discoverRetry => 'リトライ';

  @override
  String get discoverRefreshPartialFailed => '一部のチャンネル フィードを更新できませんでした。';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件のチャンネル',
    );
    return '$_temp0を更新できませんでした: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return '$nameをリフレッシュできませんでした。';
  }

  @override
  String get discoverRecommendedLoadFailed => '推奨チャンネルを読み込めませんでした。';

  @override
  String get discoverSubscriptionsLoadFailed => 'サブスクリプションを読み込めませんでした。';

  @override
  String get discoverNoSubscriptionsHint => '推奨チャンネルに登録するか、チャンネル URL を貼り付けます。';

  @override
  String get discoverManageChannels => 'チャンネルの管理';

  @override
  String get discoverFilterAll => '全て';

  @override
  String get discoverYourChannelsHeading => 'あなたのチャンネル';

  @override
  String get discoverRecommendedAllSubscribed => 'すべてのおすすめチャンネルに登録されています。';

  @override
  String get discoverSourceNotFound => 'この YouTube ソースが見つかりませんでした。';

  @override
  String get discoverSourceUnavailable => 'このソースはもう利用できません (削除または非公開)。';

  @override
  String get discoverNetworkError => 'インターネット接続がありません。ネットワークを確認して、もう一度試してください。';

  @override
  String get discoverWorkerError => 'フィード サーバーに到達できませんでした。後でもう一度試してください。';

  @override
  String get discoverInvalidUrl =>
      '有効な YouTube URL を読み取れませんでした。チャンネル、@ハンドル、またはプレイリストのリンクを試してください。';

  @override
  String get discoverAlreadySubscribed => 'すでにこのソースを購読しています。';

  @override
  String get discoverSourceTypeChannel => 'チャネル';

  @override
  String get discoverSourceTypePlaylist => 'プレイリスト';

  @override
  String get youtubeImportTitle => 'YouTube ビデオをインポートする';

  @override
  String get youtubeImportHint => 'YouTube リンクまたはビデオ ID を貼り付けます';

  @override
  String get youtubeImportInvalid => '有効な YouTube ビデオ ID を読み取れませんでした。';

  @override
  String get youtubeImporting => 'ビデオを追加中…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'YouTubeアカウント';

  @override
  String get youtubeOpenInBrowser => 'ブラウザで開く';

  @override
  String get youtubeLoginClose => '近い';

  @override
  String get youtubeLoginScreenTitle => 'YouTube サインイン';

  @override
  String get youtubeLogout => 'サインアウト (Cookie をクリア)';

  @override
  String get youtubeUnavailableOnDevice => 'YouTube はこのデバイスでは利用できません。';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'YouTube 再生ランタイムはこのデバイスにインストールされていません。';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      'このデバイスで YouTube の再生を開始できませんでした。';

  @override
  String get youtubeUnavailableCodecsMissing =>
      'このデバイスには YouTube ビデオ コーデックがありません。 GStreamer プラグイン (gst-plugins-good、gst-plugins-bad、gst-libav) をインストールし、アプリを再起動します。';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      'このビルドでは YouTube の再生が無効になっています。';

  @override
  String get youtubeTapToPlayHint => '動画をタップして再生します';

  @override
  String get youtubeVideoStallRelaunch =>
      'この GPU は YouTube ビデオをレンダリングできません。アプリを再起動して、ソフトウェア レンダリングでビデオを復元します。';

  @override
  String get searchHint => '検索';

  @override
  String get transportRepeat => '繰り返す';

  @override
  String get transportFullscreen => '全画面表示';

  @override
  String get transportExitFullscreen => '全画面表示を終了する';

  @override
  String get transportMore => 'もっと';

  @override
  String get transportCollapse => 'プレーヤーを折りたたむ';

  @override
  String get settingsTitle => '設定';

  @override
  String get importMedia => 'メディアをインポートする';

  @override
  String get importingMedia => 'メディアをインポート中…';

  @override
  String get importMediaFailed => 'このファイルをインポートできませんでした。';

  @override
  String get importUnsupportedFileType =>
      'このファイル形式はサポートされていません。オーディオまたはビデオ ファイルを選択します。';

  @override
  String get noMediaYet => 'まだメディアがありません';

  @override
  String get tapImportToAdd => 'ツールバーからオーディオまたはビデオをインポートします。';

  @override
  String get navMainLabel => 'プライマリナビゲーション';

  @override
  String get miniPlayerMediaVideo => 'ビデオ';

  @override
  String get miniPlayerMediaAudio => 'オーディオ';

  @override
  String get retry => 'リトライ';

  @override
  String get settingsSectionAppearance => '外観';

  @override
  String get settingsAppearanceSubtitle => 'テーマはシステム設定に従います。';

  @override
  String get settingsSectionAbout => 'について';

  @override
  String get settingsAboutSubtitle => 'Enjoy Player — ローカルトランスクリプトとシャドウリーディング。';

  @override
  String get settingsThemeRowTitle => 'テーマ';

  @override
  String get settingsThemeDarkLocked => 'システムの外観に従います。';

  @override
  String get settingsThemeSystem => 'システム';

  @override
  String get settingsThemeLight => 'ライト';

  @override
  String get settingsThemeDark => '暗い';

  @override
  String get play => '遊ぶ';

  @override
  String get pause => '一時停止';

  @override
  String get previousLine => '前の行';

  @override
  String get nextLine => '次の行';

  @override
  String get replayLine => 'リプレイライン';

  @override
  String get echoMode => 'エコーモード';

  @override
  String get playerListenModeTitle => '聞く';

  @override
  String get playerDockHideText => 'テキストを隠す';

  @override
  String playerDockLinePosition(int line, int total) {
    return '$total の行 $line';
  }

  @override
  String get playerDockLooping => '· ループ';

  @override
  String playerDockLinesSpanPosition(int start, int end, int total) {
    return '$total の $start ～ $end 行';
  }

  @override
  String get exitEchoMode => 'エコーモードを終了する';

  @override
  String get transcript => '成績証明書';

  @override
  String get transcriptNowReading => '今読んでいます';

  @override
  String get playerTranscriptResizeHint => 'ドラッグしてトランスクリプトパネルのサイズを変更します';

  @override
  String get importSubtitle => '字幕をインポートする';

  @override
  String get noTranscript => 'トランスクリプトはまだありません';

  @override
  String get transcriptEmptyOverline => '成績証明書';

  @override
  String get transcriptEmptyGenerateDesc => 'この項目のスピーチを書き起こします。クレジットを使用します。';

  @override
  String get transcriptEmptyExtractDesc => 'ファイル内に字幕トラックがある場合は、それを使用します。';

  @override
  String get transcriptEmptyImportDesc =>
      '.srt または .vtt ファイルをインポートし、その言語を選択します。';

  @override
  String get importSrtOrVtt => '.srt または .vtt ファイルをインポートします。';

  @override
  String get loading => '読み込み中…';

  @override
  String get error => 'エラー';

  @override
  String get playerOpenGenericError => 'このアイテムを開けませんでした。';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => 'スピード';

  @override
  String get volume => '音量';

  @override
  String get transportMute => 'ミュート';

  @override
  String get transportUnmute => 'ミュートを解除する';

  @override
  String get repeatNone => 'リピートオフ';

  @override
  String get repeatSegment => 'セグメントのリピート';

  @override
  String get settingsPlaceholder => 'プレイヤーの設定がここに表示されます。';

  @override
  String get subtitles => '字幕';

  @override
  String get subtitlesPrimary => '主要な';

  @override
  String get subtitlesTranslation => '翻訳（オプション）';

  @override
  String get subtitlesNone => 'なし';

  @override
  String get subtitlesNotSelected => '未選択';

  @override
  String get subtitlesImportFile => '字幕ファイルをインポートします…';

  @override
  String get subtitlesDeleteTrack => 'トラックの削除';

  @override
  String get importSubtitleSuccess => '字幕をインポートしました';

  @override
  String get noTranscriptHint =>
      '字幕ファイルを追加したり、埋め込まれたキャプションを抽出したり、AI トランスクリプトを作成したりできます。';

  @override
  String get noTranscriptHintRemote =>
      'クラウド キャプションは、利用可能な場合には自動的に読み込まれます。 CC メニューを開いて更新します。';

  @override
  String get transcriptEmptyExtract => '抽出する';

  @override
  String get transcriptEmptyAddSubtitle => 'サブタイトルを追加する';

  @override
  String get transcriptEmptyGenerate => 'AI トランスクリプト';

  @override
  String get subtitlesGenerate => 'AI トランスクリプト';

  @override
  String get subtitlesRegenerate => 'トランスクリプトを再生成する';

  @override
  String get subtitlesExtractEmbedded => '埋め込まれた字幕を抽出する';

  @override
  String get subtitlesRefreshCloud => 'クラウドからトランスクリプトを更新する';

  @override
  String get subtitlesImportLanguageTitle => '字幕言語';

  @override
  String get subtitlesImportLanguageHint =>
      'BCP-47 コード (例: en、zh-TW)。不明な場合は und を使用します。';

  @override
  String get subtitlesImportLanguageFieldLabel => '言語コード';

  @override
  String get subtitlesProviderOfficial => '正式';

  @override
  String get subtitlesProviderAuto => '自動';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => 'ユーザー';

  @override
  String get subtitlesAutoTranslate => '自動翻訳';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return '$languageへ';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => 'この行を再翻訳します';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      '主なサブタイトルが変更されました。自動変換は新しいプライマリから再構築されます。';

  @override
  String get subtitlesAutoTranslateLineFailed => 'この行を翻訳できませんでした';

  @override
  String get subtitlesAutoTranslatePendingLine => '翻訳中…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut =>
      '自動翻訳を使用するにはサインインしてください。';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      '母国語が主な字幕と一致する場合、自動翻訳は必要ありません。';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary => '最初に主なサブタイトルを選択します。';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      '翻訳するにはクレジットが足りません。サブスクリプションを確認してください。';

  @override
  String get subtitlesExtractNoTracks =>
      'このファイルには埋め込み字幕トラックはありません (ビデオとオーディオのみ)。別の .srt または .vtt がある場合は、ファイルのインポートを使用します。';

  @override
  String subtitlesExtractedCount(int count) {
    return '$count 字幕トラックが抽出されました。';
  }

  @override
  String get subtitlesRefreshDone => 'クラウドから更新されたトランスクリプト。';

  @override
  String get transcriptDownloadDialogTitle => 'トランスクリプトをダウンロードする';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'SubRip 字幕ファイル (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'WebVTT 字幕ファイル (.vtt)';

  @override
  String get transcriptDownloadEmpty => 'ダウンロードするトランスクリプトはまだありません。';

  @override
  String get transcriptDownloadSuccess => 'トランスクリプトがダウンロードされました。';

  @override
  String get transcriptDownloadError => 'トランスクリプトをダウンロードできませんでした。';

  @override
  String get subtitlesNoPlayableUri => 'このアイテムの再生可能なファイルを解決できませんでした。';

  @override
  String get expandEchoBackward => 'エコーを後方に展開する';

  @override
  String get expandEchoForward => 'エコーを前方に展開する';

  @override
  String get shrinkEchoBackward => 'エコーを後方に縮小';

  @override
  String get shrinkEchoForward => 'エコーを前方に縮小';

  @override
  String echoLoopCaptionLine(String range, String seconds) {
    return 'ループ・ライン $range・$seconds S';
  }

  @override
  String echoLoopCaptionLines(String range, String seconds) {
    return 'ループ・ライン $range・$seconds S';
  }

  @override
  String echoLoopCaptionRecording(int count) {
    return '録音テイク $count';
  }

  @override
  String get shadowReadingTitle => '影読み';

  @override
  String get shadowReadingHint =>
      'このセグメントに沿って話す練習をしてください。自分の声を録音し、ピッチを基準と比較します。';

  @override
  String get shadowReadingReferenceSnippet => '参照';

  @override
  String get pitchContourTitle => 'ピッチコンター';

  @override
  String get pitchContourError => 'このセグメントのピッチを分析できませんでした。';

  @override
  String get pitchContourWaveform => '波形';

  @override
  String get pitchContourReference => 'オリジナルピッチ';

  @override
  String get pitchContourUser => 'あなたの提案';

  @override
  String get pitchContourAnalyzing => 'ピッチを分析中…';

  @override
  String get shadowRecordingExisting => '保存されたテイク';

  @override
  String get shadowRecordingEmpty => 'このセグメントの録画はまだありません。';

  @override
  String get shadowRecordingTake => '取る';

  @override
  String get shadowTakesLabel => 'かかる';

  @override
  String get shadowTakesEmptyPrefix => 'このセグメントの録画はまだありません。プレス';

  @override
  String get shadowTakesEmptySuffix => 'そして言い返します。';

  @override
  String get shadowRecordingPlay => '遊ぶ';

  @override
  String get shadowRecordingPause => '一時停止';

  @override
  String get shadowRecordingChooseTake => 'スイッチテイク';

  @override
  String get shadowRecordingDelete => '消去';

  @override
  String get shadowRecordingDeleteConfirmTitle => 'このテイクを削除しますか?';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return '$takeLabel は完全に削除されます。これを元に戻すことはできません。';
  }

  @override
  String get shadowRecordingRecord => '記録';

  @override
  String get shadowRecordingStop => '停止';

  @override
  String get shadowRecordingMicDenied => '録音するにはマイクの許可が必要です。';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return '録音を保存できませんでした: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint => 'Enjoy AI を選択するか、独自の API キーを持参してください。';

  @override
  String get settingsAiProvidersTileTitle => 'AIプロバイダー';

  @override
  String get settingsAiProvidersTileSubtitle =>
      'デフォルトで Enjoy AI、または機能ごとに独自のキーを使用';

  @override
  String get settingsAiProvidersTitle => 'AIプロバイダー';

  @override
  String get settingsAiProvidersSubtitle =>
      'Enjoy Player が機能ごとに AI を呼び出す方法を設定します。';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'API キーはこのデバイスにのみ安全に保存され、Enjoy クラウドに同期されることはありません。';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => 'API キー';

  @override
  String get settingsAiProvidersModalityLlm => '言語モデル';

  @override
  String get settingsAiProvidersModalityLlmHint => 'チャット、翻訳、辞書、文脈翻訳';

  @override
  String get settingsAiProvidersModalityAsr => '音声認識';

  @override
  String get settingsAiProvidersModalityAsrHint => '音声をテキストに書き写す';

  @override
  String get settingsAiProvidersModalityTts => 'テキスト読み上げ';

  @override
  String get settingsAiProvidersModalityTtsHint => 'テキストから音声を合成する';

  @override
  String get settingsAiProvidersModalityAssessment => '発音評価';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'Azure Speech を使用してシャドウリーディング テイクをスコアリングする';

  @override
  String get settingsAiProvidersLlmSpecLabel => 'プロトコル';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'OpenAI対応';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => '人間互換性';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'Google対応';

  @override
  String get settingsAiProvidersPresetsLabel => 'プリセット';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'ベースURL';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'APIキー';

  @override
  String get settingsAiProvidersApiKeyExistingHint => '保存されたキーを保持するには空白のままにします';

  @override
  String get settingsAiProvidersShowApiKey => 'APIキーを表示';

  @override
  String get settingsAiProvidersHideApiKey => 'APIキーを非表示にする';

  @override
  String get settingsAiProvidersModelLabel => 'モデル';

  @override
  String get settingsAiProvidersFetchModels => 'モデルのフェッチ';

  @override
  String get settingsAiProvidersFetchedModelsLabel => 'フェッチされたモデル';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      'モデルを取得できませんでした。ベースURLとAPIキーを確認してください。';

  @override
  String get settingsAiProvidersFetchModelsEmpty => 'このエンドポイントからモデルが返されませんでした。';

  @override
  String get settingsAiProvidersSave => '保存';

  @override
  String get settingsAiProvidersSaveSuccess => 'AI プロバイダーの設定が保存されました。';

  @override
  String get settingsAiProvidersRemoveByok => 'BYOKを削除する';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'BYOK 資格情報を削除しますか?';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      'これにより、このデバイスに保存されている API キーが削除され、機能が Enjoy AI に戻ります。';

  @override
  String get settingsAiProvidersRemoveByokSuccess => 'BYOK 資格情報が削除されました。';

  @override
  String get settingsAiProvidersCancel => 'キャンセル';

  @override
  String get settingsAiProvidersComingSoon => 'この機能の BYOK 構成は近日公開予定です。';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel =>
      'Azure サブスクリプション キー';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'Azure リージョン';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'イーストス';

  @override
  String get settingsAiProvidersSpeechKindLabel => 'ベンダー';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI ウィスパー';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'アズールスピーチ';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'ウィスパーモデル';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'ささやき-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'TTSモデル';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => '編集キー';

  @override
  String byokNotConfiguredMessage(String modality) {
    return '$modality には BYOK が選択されていますが、このデバイスには API キーが保存されていません。';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      '[設定] → [AI プロバイダー] を開いてキーを追加します。';

  @override
  String get byokValidationApiKeyRequired => 'APIキーが必要です。';

  @override
  String get byokValidationBaseUrlRequired => 'ベース URL は必須です。';

  @override
  String get byokValidationBaseUrlInvalid =>
      'ベース URL はパブリック HTTPS エンドポイントである必要があります。';

  @override
  String get byokValidationModelRequired => 'モデルは必須です。';

  @override
  String get byokValidationRegionRequired => 'Azure リージョンは必須です。';

  @override
  String get byokValidationApiSpecRequired => 'プロトコルの設定が不完全です。';

  @override
  String get byokValidationAzureKindRequired =>
      '評価 BYOK には Azure Speech が必要です。';

  @override
  String get settingsSectionRecording => '録音';

  @override
  String get settingsSectionRecordingHint => 'シャドウリーディングテイクに使用されるマイク。';

  @override
  String get settingsTranscriptEnrichmentTitle => 'クラフトワードのタイミングを豊かにする';

  @override
  String get settingsTranscriptEnrichmentSubtitle =>
      'オンにすると、Craft Save はデバイス上の位置合わせから単語と電話の時間を保存します。オフ (デフォルト) では、今日の合成ラインのタイミングが維持されます。';

  @override
  String get settingsTranscriptKaraokeTitle => '現在の単語を強調表示する';

  @override
  String get settingsTranscriptKaraokeSubtitle =>
      '単語のタイミングが存在する場合、話された単語を強調表示します。';

  @override
  String get settingsTranscriptIpaOverlayTitle => '発音を表示 (IPA)';

  @override
  String get settingsTranscriptIpaOverlaySubtitle =>
      '単語の下に IPA を表示します。タップして再生します。';

  @override
  String get transcriptDisplaySettingsTitle => 'トランスクリプト表示';

  @override
  String get transcriptIpaUnavailableHint => '最初に発音を生成します。';

  @override
  String get transcriptKaraokeUnavailableHint => '最初に単語のタイミングを生成します。';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      'カラオケにはローカル ファイルからの単語のタイミングが必要です。';

  @override
  String get transcriptEnrichOwnedTitle => '単語のタイミングと発音を生成する';

  @override
  String get transcriptEnrichOwnedSubtitle => 'このアイテムの音声を使用します。再生は引き続き可能です。';

  @override
  String get transcriptEnrichYoutubeTitle => '発音を生成する';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      'カラオケは引き続きご利用いただけません。ビデオはダウンロードされません。';

  @override
  String get transcriptEnrichCancel => '生成をキャンセルする';

  @override
  String get transcriptEnrichRetry => 'もう一度生成してみてください';

  @override
  String get transcriptEnrichFailed => '生成できませんでした。タップしてもう一度試してください。';

  @override
  String get transcriptEnrichWorking => '生成中…';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed/$total';
  }

  @override
  String get settingsRecordingMicTitle => 'マイクロフォン';

  @override
  String settingsRecordingMicAuto(String label) {
    return 'オート・$label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => '自動・システムデフォルト';

  @override
  String get settingsRecordingMicAutoShort => '自動';

  @override
  String get settingsRecordingMicEmpty => 'マイクが検出されませんでした';

  @override
  String get settingsRecordingMicAutoOption => '自動 (仮想マイクをスキップ)';

  @override
  String get settingsRecordingMicDialogTitle => 'マイクを選択してください';

  @override
  String get shadowRecordingSilentWarning =>
      'マイク信号が検出されませんでした。 [設定] → [録音] を開き、別のマイクを選択します。';

  @override
  String get shadowRecordingPlaybackFailed => 'このテイクは再生できませんでした。';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+$seconds 目標を上回りました';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return '$target 秒目標を $elapsed 秒経過しました';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed / $target';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed';
  }

  @override
  String get shadowRecordingFileNotFound => '録画ファイルが見つかりませんでした。';

  @override
  String get hotkeysTitle => 'キーボードショートカット';

  @override
  String get hotkeysHintFooter => 'Shift+/ (?) を押してこのリストを開きます。';

  @override
  String get hotkeysCustomizedBadge => 'カスタム';

  @override
  String get hotkeysSectionKeyboard => 'キーボードショートカット';

  @override
  String get hotkeysResetBinding => 'リセット';

  @override
  String get hotkeysResetAll => 'すべてのショートカットをリセット';

  @override
  String get hotkeysResetAllConfirmTitle => 'すべてのショートカットをリセットしますか?';

  @override
  String get hotkeysResetAllConfirmMessage =>
      'これにより、すべてのショートカットがデフォルトのバインディングに復元されます。カスタム バインドを元に戻すことはできません。';

  @override
  String get hotkeysCaptureTitle => '新しいショートカットを押します';

  @override
  String get hotkeysCaptureHint => 'キーの組み合わせを押します。エスケープはキャンセルされます。';

  @override
  String get hotkeysConflictError => 'そのショートカットはすでに使用されています。';

  @override
  String get hotkeysScopeGlobal => 'グローバル';

  @override
  String get hotkeysScopePlayer => 'プレーヤー';

  @override
  String get hotkeysScopeLibrary => '図書館';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => 'モーダル';

  @override
  String get hotkeysDescHelp => 'キーボード ショートカットを表示する';

  @override
  String get hotkeysDescSearch => '検索を開く';

  @override
  String get hotkeysDescSettings => '設定を開く';

  @override
  String get hotkeysDescCraft => 'オープンクラフト';

  @override
  String get hotkeysDescTogglePlay => '再生/一時停止';

  @override
  String get hotkeysDescToggleExpand => 'プレーヤーの展開/折りたたみを切り替えます';

  @override
  String get hotkeysDescToggleFullscreen => '全画面表示の切り替え';

  @override
  String get hotkeysDescPrevLine => '前の行を再生';

  @override
  String get hotkeysDescNextLine => '次の行を再生';

  @override
  String get hotkeysDescReplayLine => '現在の行を再生する';

  @override
  String get hotkeysDescToggleEchoMode => 'エコーモードの切り替え';

  @override
  String get hotkeysDescToggleBlurPractice => 'ディクテーション (テキストを非表示)';

  @override
  String get hotkeysDescToggleRecording => '録音の開始/停止';

  @override
  String get hotkeysDescToggleAssessment => '発音評価の表示/非表示';

  @override
  String get hotkeysDescTogglePitchContour => 'ピッチコンターの表示/非表示';

  @override
  String get hotkeysDescPlayRecording => '録音の再生/一時停止';

  @override
  String get hotkeysDescSlowDown => '再生速度を遅くする';

  @override
  String get hotkeysDescSpeedUp => '再生速度を速くする';

  @override
  String get hotkeysDescExpandEchoBackward => '上の行をループに追加します';

  @override
  String get hotkeysDescExpandEchoForward => '以下の行をループに追加します';

  @override
  String get hotkeysDescShrinkEchoBackward => 'ループの最初の行を削除します';

  @override
  String get hotkeysDescShrinkEchoForward => 'ループの最後の行を削除します';

  @override
  String get hotkeysDescLibrarySearch => 'フォーカス検索';

  @override
  String get hotkeysDescCloseModal => 'オーバーレイを閉じる、全画面表示を終了する、または録画をキャンセルする';

  @override
  String get assessmentTitle => '発音評価';

  @override
  String get assessmentDescription => '読書に対する詳細なスコアリング。';

  @override
  String get assessmentRun => '発音評価を実行する';

  @override
  String get assessmentView => '発音評価を見る';

  @override
  String get assessmentReassess => '再評価';

  @override
  String get assessmentScoring => '採点中…';

  @override
  String get assessmentScoreAction => 'スコア';

  @override
  String get assessmentOverallScore => '総合スコア';

  @override
  String get assessmentAccuracy => '正確さ';

  @override
  String get assessmentCompleteness => '完全';

  @override
  String get assessmentFluency => '流暢さ';

  @override
  String get assessmentProsody => '韻律';

  @override
  String get assessmentPronunciationAnalysis => '発音分析';

  @override
  String get assessmentAccuracyScore => '精度スコア';

  @override
  String get assessmentSyllables => '音節';

  @override
  String get assessmentPhonemes => '音素';

  @override
  String get assessmentNoRecording => '録音ファイルが見つからないか空です。';

  @override
  String get assessmentNoResultSummary => 'このテイクの詳細なスコアはありません。';

  @override
  String assessmentRunFailed(String reason) {
    return '評価を実行できませんでした: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => '省略';

  @override
  String get assessmentErrorTypeInsertion => '挿入';

  @override
  String get assessmentErrorTypeMispronunciation => '発音の間違い';

  @override
  String get assessmentErrorTypeUnexpectedBreak => '予期せぬ休憩';

  @override
  String get assessmentErrorTypeMissingBreak => '休憩がありません';

  @override
  String get assessmentErrorTypeMonotone => '単調';

  @override
  String get assessmentErrorTypeCorrect => '正しい';

  @override
  String get assessmentErrorExplOmission => 'この単語は予期されましたが、検出されませんでした。';

  @override
  String get assessmentErrorExplInsertion => '参照にない余分な単語が検出されました。';

  @override
  String get assessmentErrorExplMispronunciation => 'この単語は間違って発音された可能性があります。';

  @override
  String get assessmentErrorExplUnexpectedBreak => 'この単語の前に予期しない一時停止が検出されました。';

  @override
  String get assessmentErrorExplMissingBreak => 'この単語の前に、予期された一時停止が検出されませんでした。';

  @override
  String get assessmentErrorExplMonotone => 'ピッチの変動は予想よりも低かったです。';

  @override
  String get assessmentErrorExplCorrect => 'この単語に関しては問題は検出されませんでした。';

  @override
  String get assessmentEmptyReference => '参照テキストが空です。';

  @override
  String get assessmentInvalidStored => '保存された評価データを読み取れませんでした。';

  @override
  String get authSignInTitle => 'Enjoyへようこそ';

  @override
  String get authSignInSubtitle =>
      'サインインしてライブラリを同期し、学習の進行状況を追跡し、中断したところから再開します。';

  @override
  String get authBrandHeadline => 'まずはオリジナルボイス。それでは、あなたのものです。';

  @override
  String get authBrandBody => '一行ずつ聞いて、すべての文をエコーし​​て、どれだけ近づいているかを聞いてください。';

  @override
  String get authSignInCta => '続く';

  @override
  String get authContinueWithGoogle => 'Google を続ける';

  @override
  String get authContinueWithApple => 'Apple で続行';

  @override
  String get authContinueWithEmail => 'メールで続行';

  @override
  String get authOtherSignInOptions => 'その他のサインイン オプション';

  @override
  String get authOrDivider => 'または';

  @override
  String get authEmailPrompt => 'ワンタイムコードをあなたのメールアドレスに送信します。';

  @override
  String get authEmailLabel => '電子メール';

  @override
  String get authEmailInvalid => '有効な電子メール アドレスを入力してください。';

  @override
  String get authSendOtp => 'コードを送信する';

  @override
  String get authOtpTitle => '確認コードを入力してください';

  @override
  String authOtpSentTo(String email) {
    return '$email にコードが送信されました';
  }

  @override
  String get authOtpLabel => '6桁のコード';

  @override
  String get authOtpInputSemantics => 'ワンタイムパスコード';

  @override
  String get authVerifyOtp => '確認する';

  @override
  String get authOtpResend => 'コードを再送信する';

  @override
  String authOtpResendIn(int seconds) {
    return '$seconds で再送信します';
  }

  @override
  String get authChangeEmail => 'メールアドレスを変更する';

  @override
  String get authOtpResumeTitle => 'サインインを完了する';

  @override
  String authOtpResumeSubtitle(String email) {
    return '$email に送信された確認コードを入力してください';
  }

  @override
  String get authOtpResumeAction => '検証を続ける';

  @override
  String get authWebSignInWaiting => 'ブラウザでサインインを完了してください…';

  @override
  String get authWaitingForApproval => 'サインインを終了しています…';

  @override
  String get authCancel => 'キャンセル';

  @override
  String get authSignedInSuccess => '正常にサインインしました';

  @override
  String get authReloadSignInPage => 'サインインページをリロードする';

  @override
  String get authOpenInSystemBrowser => 'システムブラウザで開く';

  @override
  String get authSignOut => 'サインアウト';

  @override
  String get profileTitle => 'プロフィール';

  @override
  String get profileRefreshTooltip => 'プロファイルを更新する';

  @override
  String get profileFieldName => 'ユーザー名';

  @override
  String get profileFieldEmail => '電子メール';

  @override
  String get profileFieldEnjoyId => 'Enjoy ID';

  @override
  String get profileFieldMixinId => 'ミックスインID';

  @override
  String get profileMixinNotLinked => 'リンクされていません';

  @override
  String get profileEditTitle => 'プロフィールの編集';

  @override
  String get profileEditEntry => 'プロフィールの編集';

  @override
  String get profileEditEntryHint => 'ユーザー名、アバター、アカウント ID';

  @override
  String get profileChangeAvatar => 'アバターの変更';

  @override
  String get profileAvatarTooLarge => 'アバターは 2 MB 以下である必要があります';

  @override
  String get profileAvatarUnsupportedType =>
      'アバターは JPEG、PNG、または WebP である必要があります';

  @override
  String get profileAvatarEmpty => 'アップロードする画像を選択してください';

  @override
  String get profileAvatarUploadFailed => 'アバターをアップロードできませんでした。もう一度やり直してください。';

  @override
  String get profileCopied => 'コピーされました';

  @override
  String get profileFieldGoal => '毎日の目標 (分)';

  @override
  String get profileFieldLearningLanguage => '言語の学習';

  @override
  String get profileFieldNativeLanguage => '母国語';

  @override
  String get profileFieldRequired => '必須';

  @override
  String get profileSave => '保存';

  @override
  String get profileSaveSuccess => 'プロファイルが保存されました';

  @override
  String get profileSubscriptionFree => '無料';

  @override
  String get profileSubscriptionPro => 'プロ';

  @override
  String profileCreditsAvailable(String available, String limit) {
    return '今日のクレジット: $available / $limit';
  }

  @override
  String get profileStatTodayTitle => '今日';

  @override
  String get profileStatWeekTitle => '今週';

  @override
  String get profileStatMonthTitle => '今月';

  @override
  String get profileSectionPractice => '練習する';

  @override
  String get profileSectionPracticeHint => 'アカウントから練習時間を同期';

  @override
  String get profileCreditsUsageTile => 'クレジットの使用量';

  @override
  String get profileCreditsUsageSubtitle => 'アカウントの AI クレジット消費を表示する';

  @override
  String get profileSectionAccount => 'アカウント';

  @override
  String get profileSectionAccountHint => '毎日のクレジットと使用履歴';

  @override
  String get profileSectionPreferences => '設定';

  @override
  String get profileSectionPreferencesHint => '毎日の目標と言語の設定';

  @override
  String get profileSignOutConfirmTitle => 'サインアウト？';

  @override
  String get profileSignOutConfirmMessage =>
      'AI 機能を同期して使用するには、再度サインインする必要があります。';

  @override
  String get profileSubscriptionTile => 'サブスクリプション';

  @override
  String get profileSubscriptionSubtitle => 'プランを確認して Pro にアップグレードしてください';

  @override
  String get subscriptionTitle => 'サブスクリプション';

  @override
  String get subscriptionDescription => 'サブスクリプション プランと Pro の特典を管理します。';

  @override
  String get subscriptionErrorLoading => 'サブスクリプションステータスの読み込みに失敗しました';

  @override
  String get subscriptionStatusCardTitle => '購読ステータス';

  @override
  String get subscriptionCurrentPlan => '現在の計画';

  @override
  String get subscriptionStatusTier => '階層';

  @override
  String get subscriptionStatusActive => '状態';

  @override
  String get subscriptionActive => 'アクティブ';

  @override
  String get subscriptionInactive => '非アクティブ';

  @override
  String get subscriptionStatusExpiration => '有効期限';

  @override
  String get subscriptionNeverExpires => '有効期限はありません';

  @override
  String subscriptionExpiresOn(String date) {
    return '$date に期限切れになります';
  }

  @override
  String get subscriptionStatusCreditsLimit => '1 日あたりのクレジット制限';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count クレジット';
  }

  @override
  String get subscriptionTierComparisonTitle => 'プランを選択してください';

  @override
  String get subscriptionTierFreeName => '無料';

  @override
  String get subscriptionTierFreeDescription => 'ライトな使用に最適';

  @override
  String get subscriptionTierFreePrice => '無料';

  @override
  String get subscriptionTierLiteName => 'ライト';

  @override
  String get subscriptionTierLiteDescription => '日々の学習者向け';

  @override
  String get subscriptionTierProName => 'プロ';

  @override
  String get subscriptionTierProDescription => '本格的な学習者向け';

  @override
  String get subscriptionFeatureTranslation => '翻訳';

  @override
  String get subscriptionFeatureSmartTranslation => 'スマートな翻訳';

  @override
  String get subscriptionFeatureDictionary => '辞書';

  @override
  String get subscriptionFeatureAsr => '音声認識';

  @override
  String get subscriptionFeatureTts => '音声合成';

  @override
  String get subscriptionFeatureAssessment => '発音評価';

  @override
  String get subscriptionFeaturePaidFlashcards => '語彙フラッシュカードをダウンロードする';

  @override
  String get subscriptionFeaturePaidMoreComing => 'さらに多くの機能が登場';

  @override
  String get subscriptionUpgrade => 'プロにアップグレード';

  @override
  String get subscriptionUpgradeShort => 'アップグレード';

  @override
  String get subscriptionRecommendedPlan => '推奨';

  @override
  String get subscriptionExtend => 'サブスクリプションを延長する';

  @override
  String get subscriptionPurchaseTitle => 'Pro サブスクリプションを購入する';

  @override
  String get subscriptionPurchaseSelectDuration => '期間を選択してください';

  @override
  String get subscriptionPurchaseDuration => '間隔';

  @override
  String get subscriptionPurchaseOneMonth => '1ヶ月';

  @override
  String get subscriptionPurchaseOneSeason => '1シーズン';

  @override
  String get subscriptionPurchaseOneYear => '1年';

  @override
  String get subscriptionPurchaseCustomDuration => 'カスタム';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => '月数';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1～12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => '1～12か月の間で入力してください';

  @override
  String subscriptionPurchaseMonths(int count) {
    return '$count月';
  }

  @override
  String get subscriptionPurchasePaymentMethod => '支払方法';

  @override
  String get subscriptionProcessorStripe => 'ストライプ';

  @override
  String get subscriptionProcessorMixin => '暗号通貨';

  @override
  String get subscriptionPaymentMethodCard => 'カード';

  @override
  String get subscriptionPaymentMethodWechat => '微信';

  @override
  String get subscriptionPaymentMethodAlipay => 'アリペイ';

  @override
  String get subscriptionPaymentMethodGooglePay => 'Google Pay';

  @override
  String get subscriptionPaymentMethodUsdt => 'USDT';

  @override
  String get subscriptionPaymentMethodUsdc => 'USDC';

  @override
  String get subscriptionPaymentMethodBtc => 'BTC';

  @override
  String get subscriptionPaymentMethodEth => 'イーサリアム';

  @override
  String get subscriptionPaymentMethodDoge => 'ドージェ';

  @override
  String get subscriptionPaymentMethodAndMore => 'などなど';

  @override
  String get subscriptionTotalPriceLabel => '合計';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => '支払いを続ける';

  @override
  String get subscriptionRedirectingToPayment => '支払いにリダイレクトしています…';

  @override
  String get subscriptionPaymentUrlMissing => '支払い URL が利用できません';

  @override
  String get subscriptionPaymentLaunchFailed => '支払いページを開けませんでした';

  @override
  String get subscriptionPurchaseFailed => '購入に失敗しました';

  @override
  String get subscriptionMobilePurchaseTitle => 'モバイルの購入も近日開始予定';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'iOS と Android でのアプリ内購入はまだ利用できません。すでに Web アプリまたはデスクトップ アプリから Pro を所有している場合は、ステータスが上に表示されます。';

  @override
  String get subscriptionCreditsLimitMessage =>
      'AI クレジットの制限に達しました。アップグレードして上限を高めます。';

  @override
  String get subscriptionViewPlans => 'プランを見る';

  @override
  String get subscriptionUpgradedToPro => 'これであなたもプロです - 楽しんでください!';

  @override
  String get subscriptionVerifyingUpgrade => 'アップグレードを確認しています…';

  @override
  String get subscriptionVerifyTimeout =>
      'アップグレードをまだ確認できませんでした。バックグラウンドでチェックを続けます。';

  @override
  String get creditsUsageTitle => 'クレジットの使用量';

  @override
  String get creditsUsageDescription => 'Enjoy AI ワーカーの信用調査の記録 (UTC 日付)。';

  @override
  String get creditsUsageStartDate => '開始日';

  @override
  String get creditsUsageEndDate => '終了日';

  @override
  String get creditsUsageServiceType => 'サービス';

  @override
  String get creditsUsageClearFilters => 'フィルターをクリアする';

  @override
  String get creditsUsageError => '使用状況を読み込めませんでした';

  @override
  String get creditsUsageErrorDescription =>
      '[設定] でネットワークと AI API ベース URL を確認してください。';

  @override
  String get creditsUsageRetry => 'リトライ';

  @override
  String get creditsUsageNoRecords => '記録がありません';

  @override
  String get creditsUsageNoRecordsWithFilters => 'フィルターを変更またはクリアしてみてください。';

  @override
  String get creditsUsageNoRecordsDescription =>
      'サインイン中に AI 機能を使用すると、使用状況がここに表示されます。';

  @override
  String get creditsUsageTableDate => '日付';

  @override
  String get creditsUsageTableTime => '時間';

  @override
  String get creditsUsageTableService => 'サービス';

  @override
  String get creditsUsageTableTier => '階層';

  @override
  String get creditsUsageTableRequired => '必須';

  @override
  String get creditsUsageTableUsedBefore => '以前に使用した';

  @override
  String get creditsUsageTableUsedAfter => '後に使用';

  @override
  String get creditsUsageTableStatus => '状態';

  @override
  String get creditsUsageAllowed => '許可された';

  @override
  String get creditsUsageDenied => '拒否されました';

  @override
  String creditsUsagePageInfo(int page) {
    return 'ページ$page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return '$countを表示';
  }

  @override
  String get creditsUsagePrevious => '前の';

  @override
  String get creditsUsageNext => '次';

  @override
  String get creditsServiceTypeAll => '全て';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => '翻訳';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => '評価';

  @override
  String get settingsSectionSyncHint => 'アップロードキュー、オフライン状態、手動同期';

  @override
  String get settingsSectionAppearanceLanguageHint => 'テーマと、読み、学び、話す言語';

  @override
  String get hotkeysSectionKeyboardHint => 'ショートカットの参照とカスタマイズ';

  @override
  String get settingsSectionAdvancedHint => 'API エンドポイントと実験的な切り替え';

  @override
  String get settingsSectionDeveloperHint => '診断と内部ツール';

  @override
  String get settingsSectionAboutHint => 'バージョン、ライセンス、リンク';

  @override
  String get settingsSectionSync => 'クラウド同期';

  @override
  String get syncSettingsTileTitle => '同期ステータス';

  @override
  String get syncSettingsTileSubtitleSignedOut => 'サインインしてライブラリと録音を同期します';

  @override
  String get syncSettingsTileSubtitleUpToDate => '最新の';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable 待機中 · $failed が失敗しました';
  }

  @override
  String get syncScreenTitle => '同期ステータス';

  @override
  String get syncScreenLastSyncLabel => '最後に成功した同期';

  @override
  String get syncScreenLastSyncNever => '一度もない';

  @override
  String get syncScreenStatRetryable => 'アップロードを待っています';

  @override
  String get syncScreenStatFailed => '永久に失敗しました';

  @override
  String get syncScreenSyncNow => '今すぐ同期する';

  @override
  String get syncScreenRetryFailed => '失敗した項目を再試行する';

  @override
  String get syncScreenRepullVocabulary => '語彙を再抽出する';

  @override
  String get syncScreenSignedOutBody =>
      'Enjoy アカウントでサインインして、デバイス間でメタデータを同期します。';

  @override
  String get syncScreenGoSignIn => 'サインイン';

  @override
  String get cloudScreenTitle => '雲';

  @override
  String get cloudTabAudio => 'オーディオ';

  @override
  String get cloudTabVideo => 'ビデオ';

  @override
  String get cloudSignedOutBody => 'サインインして、Enjoy アカウントに保存されたメディアを参照します。';

  @override
  String get cloudAddToLibrary => 'ライブラリに追加';

  @override
  String get cloudAlreadyInLibrary => 'すでに図書館にあります';

  @override
  String get cloudAddedToLibrary => 'ローカルのライブラリに追加されました。';

  @override
  String get cloudEmpty => 'このリストには項目がありません。';

  @override
  String get cloudHasMediaUrlHint => '開いたときに保存した URL からストリーミングします。';

  @override
  String get cloudNoMediaUrlHint =>
      'リモート ファイル URL なし — このアイテムを開くときは、プレーヤーでファイルの検索を使用します。';

  @override
  String get cloudRefreshTooltip => 'このタブを更新する';

  @override
  String get cloudAddToLibraryTooltip => 'ライブラリに追加';

  @override
  String get cloudEmptyAudioTitle => 'クラウドオーディオはまだありません';

  @override
  String get cloudEmptyAudioSubtitle => 'サインイン中に保存したアイテムがここに表示されます。';

  @override
  String get cloudEmptyVideoTitle => 'クラウドビデオはまだありません';

  @override
  String get cloudEmptyVideoSubtitle => 'サインイン中に保存したアイテムがここに表示されます。';

  @override
  String get syncSnackSuccess => '同期は正常に終了しました。';

  @override
  String syncSnackIssues(int synced, int failed) {
    return '同期が完了しました: $synced は成功しました、$failed は失敗しました。';
  }

  @override
  String get syncQueueDetails => 'キューの詳細';

  @override
  String get syncQueueEmpty => 'キューには何もありません。';

  @override
  String get settingsSectionAdvanced => '高度な';

  @override
  String get settingsApiBaseUrl => 'APIベースURL';

  @override
  String get settingsApiBaseUrlHint => '例: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'API URLを保存';

  @override
  String get settingsAiApiBaseUrl => 'AI API ベース URL';

  @override
  String get settingsAiApiBaseUrlHint => '例: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'AI API URL を保存';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'API URLを使用する';

  @override
  String get settingsAiApiBaseUrlCleared => 'AI API はメイン API URL に従うようになりました。';

  @override
  String get settingsAccountSignedOut => 'サインインしていません';

  @override
  String get settingsAccountOpenProfile => 'プロフィールを開く';

  @override
  String sidebarPlanSubtitle(String tier) {
    return '$tierプラン';
  }

  @override
  String get settingsAccountSignIn => 'サインイン';

  @override
  String get errorNetwork => 'ネットワークエラー';

  @override
  String get errorUnauthorized => 'セッションが期限切れになりました - もう一度サインインしてください';

  @override
  String get communityActivity => 'コミュニティ活動';

  @override
  String get communityToday => '今日のコミュニティ';

  @override
  String get homeRecordingsToday => '録音';

  @override
  String get homePracticeTime => '練習時間';

  @override
  String get homeActiveLearners => 'アクティブラーナー';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人が学習中',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => 'アクティブなユーザーはいません';

  @override
  String get homeTodaysGoal => '今日の目標';

  @override
  String get homeMinutes => '分';

  @override
  String get homeCompleted => '完了しました';

  @override
  String get homeGoalCompleted => 'ゴール完了！素晴らしい仕事だ！';

  @override
  String get homeGoalAlmostThere => 'もうすぐそこです！続けて！';

  @override
  String get homeGoalHalfway => '中途半端だ！できるよ！';

  @override
  String get homeGoalGoodStart => '良いスタートです！練習を続けてください！';

  @override
  String get homeGoalJustStarted => '始まったばかりです！一分一秒が大切です！';

  @override
  String get homeGoalStartNow => '今すぐ練習を始めましょう！';

  @override
  String get mediaLocateTitle => 'メディアファイルを見つける';

  @override
  String get mediaLocateBody =>
      'このアイテムは別のデバイスに追加されました。このコンピュータ上の同じファイルを選択してください。安全な指紋を使用してライブラリと一致することを確認します。';

  @override
  String get mediaLocateChooseFile => 'ファイルを選択してください';

  @override
  String get mediaLocateHashMismatch =>
      'そのファイルはこのアイテムと一致しません。正しいファイルを選択していることを確認してください。';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return '予想されるサイズ: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => '予想されるサイズ: 不明';

  @override
  String get libraryDeleteMediaTitle => 'ライブラリから削除しますか?';

  @override
  String libraryDeleteMediaMessage(String title) {
    return 'このデバイスから「$title」を削除します。これを元に戻すことはできません。';
  }

  @override
  String get libraryDeleteMediaTooltip => 'ライブラリから削除';

  @override
  String get libraryMediaDeleted => 'ライブラリから削除されました。';

  @override
  String get libraryDeleteMediaFailed => 'このアイテムを削除できませんでした。';

  @override
  String get cloudSyncBadgeSynced => 'クラウドに同期';

  @override
  String get cloudSyncBadgePending => '同期保留中';

  @override
  String get cloudSyncBadgeLocalOnly => 'ローカルのみ';

  @override
  String get settingsSectionDeveloper => '開発者';

  @override
  String get settingsAiPlaygroundTileTitle => 'AIの遊び場';

  @override
  String get settingsAiPlaygroundTileSubtitle => 'ASR、チャット、翻訳、辞書 API を実行する';

  @override
  String get aiPlaygroundTitle => 'AIの遊び場';

  @override
  String get aiPlaygroundIntro =>
      '[設定] → [AI プロバイダー] から、Enjoy クラウドまたは BYOK 認証情報を使用して AI モダリティを実行します。翻訳と辞書は LLM プロバイダーに従います。';

  @override
  String get aiPlaygroundActiveProviders => 'アクティブなプロバイダー';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => '音声ファイルを選択する';

  @override
  String get aiPlaygroundTranscribe => '転写する';

  @override
  String get aiPlaygroundChatSystem => 'システム（オプション）';

  @override
  String get aiPlaygroundChatUser => 'ユーザーメッセージ';

  @override
  String get aiPlaygroundSendChat => 'チャットを送信する';

  @override
  String get aiPlaygroundTranslateSource => 'ソース言語';

  @override
  String get aiPlaygroundTranslateTarget => '対象言語';

  @override
  String get aiPlaygroundTranslateText => '翻訳するテキスト';

  @override
  String get aiPlaygroundTranslate => '翻訳する';

  @override
  String get aiPlaygroundDictWord => '言葉';

  @override
  String get aiPlaygroundDictSource => 'ソース言語';

  @override
  String get aiPlaygroundDictTarget => '対象言語';

  @override
  String get aiPlaygroundDictLookup => '辞書検索';

  @override
  String get aiPlaygroundAssessmentReference => '参考テキスト（話した内容）';

  @override
  String get aiPlaygroundAssessmentLanguage => '言語 (例: en、en-US)';

  @override
  String get aiPlaygroundAssess => '発音評価を実行する';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS はまだ接続されていません。合成用に AI プロバイダーの下で TTS BYOK を構成します。評価には上記のプロバイダーが使用されます。';

  @override
  String get aiPlaygroundOutput => '出力';

  @override
  String get aiPlaygroundClearOutput => 'クリアな出力';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => 'チャット';

  @override
  String get aiPlaygroundSectionTranslation => '翻訳';

  @override
  String get aiPlaygroundSectionDictionary => '辞書';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / 評価';

  @override
  String get youtubePasteFromClipboard => 'ペースト';

  @override
  String get settingsSubtitle => 'Enjoy を学習方法に合わせて調整してください。';

  @override
  String get settingsAuthLoadFailed => 'アカウントを更新できませんでした。接続を確認して、もう一度試してください。';

  @override
  String get settingsSectionAppearanceLanguage => '外見と言語';

  @override
  String get settingsAppearanceTheme => 'テーマ';

  @override
  String get settingsAppearanceThemeValue => 'ダーク・シネマティック';

  @override
  String get settingsAppearanceThemeSystem => 'システム';

  @override
  String get settingsAppearanceThemeLight => 'ライト';

  @override
  String get settingsAppearanceThemeDark => '暗い';

  @override
  String get settingsAppearanceDisplayLanguage => '表示言語';

  @override
  String get settingsAppearanceLearningLanguage => '言語の学習';

  @override
  String get settingsAppearanceNativeLanguage => '母国語';

  @override
  String get settingsAppearanceSyncedFromProfile => 'アカウントプロフィールから同期されました';

  @override
  String get settingsLanguageSubtitleSignedIn => 'オンライン時に Enjoy プロフィールも更新します。';

  @override
  String get settingsLanguageSubtitleDeviceOnly => 'サインインするまでこのデバイスに保存されます。';

  @override
  String get settingsNativeLanguageGateSubtitle => '学習言語として利用できる母国語は 1 つだけです。';

  @override
  String get settingsLanguageOptionEnUs => '英語 (米国)';

  @override
  String get settingsLanguageOptionEnGb => '英語(イギリス)';

  @override
  String get settingsLanguageOptionJaJp => '日本語';

  @override
  String get settingsLanguageOptionKoKr => '韓国人';

  @override
  String get settingsLanguageOptionEsEs => 'スペイン語 (スペイン)';

  @override
  String get settingsLanguageOptionEsMx => 'スペイン語 (メキシコ)';

  @override
  String get settingsLanguageOptionFrFr => 'フランス語 (フランス)';

  @override
  String get settingsLanguageOptionFrCa => 'フランス語 (カナダ)';

  @override
  String get settingsLanguageOptionZhCn => '中国語（簡体字）';

  @override
  String get settingsLanguageOptionArEg => 'アラビア語 (エジプト)';

  @override
  String get settingsLanguageOptionArSa => 'アラビア語 (サウジアラビア)';

  @override
  String get settingsLanguageOptionNbNo => 'ノルウェー語 (ブークモール)';

  @override
  String get settingsLearningLanguageSubtitle => '検出およびインポートの提案のデフォルト。';

  @override
  String get settingsLanguagePickerTitleLearning => '言語の学習';

  @override
  String get mediaLanguageUnknown => '未知';

  @override
  String get mediaLanguagePickerTitle => 'コンテンツ言語';

  @override
  String get mediaEditLanguage => '言語を編集する';

  @override
  String get mediaSetLanguageAction => '言語を設定';

  @override
  String get mediaLanguageUpdated => '言語が更新されました。';

  @override
  String get mediaLanguageUpdateFailed => '言語を更新できませんでした。';

  @override
  String get mediaEditDetails => '詳細の編集';

  @override
  String get mediaDetailsTitleLabel => 'タイトル';

  @override
  String get mediaDetailsSave => '保存';

  @override
  String get mediaDetailsUpdated => '詳細が更新されました。';

  @override
  String get mediaDetailsUpdateFailed => '詳細を更新できませんでした。';

  @override
  String get mediaDetailsMissing => 'このアイテムはもうライブラリにありません。';

  @override
  String get assessmentUnavailableLanguage => 'この言語では発音評価は利用できません。';

  @override
  String get discoverLanguageFilterAll => 'すべての言語';

  @override
  String get discoverLanguageFilterLabel => '言語';

  @override
  String get settingsNativeMustDifferHint => '学習言語とは異なる必要があります。';

  @override
  String get settingsLanguagePickerTitleDisplay => '表示言語';

  @override
  String get settingsLanguagePickerTitleNative => '母国語';

  @override
  String get profileFieldDisplayLanguage => '表示言語';

  @override
  String get profileLearningLanguageReadOnly => '学習している言語を選択してください。';

  @override
  String get settingsKeyboardOpenCheatsheet => 'ショートカットのチートシートを開く';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle =>
      'すべてのショートカットを参照してカスタマイズする';

  @override
  String get settingsKeyboardCustomizeTitle => 'ショートカットをカスタマイズする';

  @override
  String hotkeysHelpSubtitle(String key) {
    return '$key を押すと、いつでもこのリストを開くことができます。';
  }

  @override
  String get hotkeysHelpSearchHint => '検索ショートカット';

  @override
  String get hotkeysHelpEmpty => '一致するショートカットがありません';

  @override
  String get hotkeysHelpCustomize => 'ショートカットをカスタマイズする';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return '変更する行をタップします。いつでも $key を押してください。';
  }

  @override
  String get hotkeysFilterHint => 'フィルターショートカット';

  @override
  String get hotkeysResetTooltip => 'このショートカットをリセットする';

  @override
  String get hotkeysEditTooltip => 'ショートカットを変更する';

  @override
  String get settingsAboutMadeWithCare => '言語学習者のために丁寧に作られています。';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => 'オープンソース';

  @override
  String get settingsAboutOpenSourceSubtitle => 'GitHub でソース コードを表示する';

  @override
  String get settingsAboutContactTitle => '開発者に連絡する';

  @override
  String get settingsAboutContactSubtitle => 'フィードバックを送信するか、バグを直接報告してください';

  @override
  String get settingsAboutContactEmailLabel => '電子メール';

  @override
  String get settingsAboutContactWeChatLabel => '微信';

  @override
  String get settingsAboutContactMixinLabel => 'ミックスイン';

  @override
  String get settingsAboutContactCopiedEmail => 'メールがクリップボードにコピーされました';

  @override
  String get settingsAboutContactCopiedWeChat => 'WeChat ID がクリップボードにコピーされました';

  @override
  String get settingsAboutContactCopiedMixin => 'Mixin ID がクリップボードにコピーされました';

  @override
  String get settingsDiagnosticsLoggingTitle => '診断ログ';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'YouTube、同期、サインインの問題に関する詳細を記録します。';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      'ログはエクスポートするまでこのデバイスに残ります。トークンと Cookie は編集されます。';

  @override
  String get settingsDiagnosticsExportTitle => '診断レポートのエクスポート';

  @override
  String get settingsDiagnosticsExportSubtitle => 'サポートのために最近のログの zip を保存します';

  @override
  String get settingsDiagnosticsExportSuccess => '診断レポートが保存されました。';

  @override
  String get settingsDiagnosticsExportError => '診断レポートをエクスポートできませんでした。';

  @override
  String get settingsCheckForUpdatesTitle => 'アップデートをチェックする';

  @override
  String get settingsCheckForUpdatesSubtitle => '新しい直接ダウンロード ビルドが利用可能かどうかを確認する';

  @override
  String get updateAvailableTitle => '利用可能なアップデート';

  @override
  String get updateAvailableBadgeSemantics => '利用可能なアップデート';

  @override
  String get updateMandatoryTitle => 'アップデートが必要です';

  @override
  String updateVersionLine(String current, String latest) {
    return '$current→$latestを導入';
  }

  @override
  String get updateNow => '今すぐアップデートしてください';

  @override
  String get updateLater => '後で';

  @override
  String get updateDismiss => '却下する';

  @override
  String get updateCancel => 'キャンセル';

  @override
  String get updateRetry => 'リトライ';

  @override
  String get updatePreparing => 'ダウンロードを準備しています…';

  @override
  String updateDownloading(int percent) {
    return 'アップデートをダウンロード中… $percent%';
  }

  @override
  String get updateVerifying => 'ダウンロードを確認しています…';

  @override
  String get updateOpeningInstaller => 'インストーラーを開いています…';

  @override
  String get updateErrorDownload => 'ダウンロードに失敗しました。接続を確認して、もう一度試してください。';

  @override
  String get updateErrorChecksum => 'ダウンロードが破損していました。もう一度試してください。';

  @override
  String get updateErrorPermission =>
      'インストール許可が拒否されました。システム設定でこのアプリからのインストールを許可してから、再試行してください。';

  @override
  String get updateErrorAlreadyRunning => 'アップデートのダウンロードはすでに進行中です。';

  @override
  String get updateErrorInstallation => 'インストーラーを開けませんでした。もう一度試してください。';

  @override
  String get updateErrorGeneric => 'アップデートに失敗しました。もう一度試してください。';

  @override
  String get updateUpToDate => '最新バージョンを使用しています。';

  @override
  String get updateCheckOffline => 'アップデートを確認できませんでした。接続を確認してください。';

  @override
  String get updateStoreChannelHint =>
      'このビルドは TestFlight または Play ストアからのものです。更新はストアによって処理されます。';

  @override
  String get lookupSheetTitle => '見上げる';

  @override
  String get lookupSectionTranslation => '翻訳';

  @override
  String get lookupSectionContextualTranslation => '文脈に応じた翻訳';

  @override
  String get lookupSectionDictionary => '意味';

  @override
  String get lookupLoading => '読み込み中…';

  @override
  String get lookupErrorRetry => 'リトライ';

  @override
  String get lookupEmpty => '結果は出ませんでした。';

  @override
  String get lookupLemma => '補題';

  @override
  String get lookupIpa => 'IPA';

  @override
  String get lookupExamples => '例';

  @override
  String get lookupClose => '近い';

  @override
  String get lookupCopy => 'コピー';

  @override
  String get lookupCopySuccess => 'クリップボードにコピーされました';

  @override
  String get lookupTapToExpand => '展開してロードする';

  @override
  String get lookupSourceLanguage => 'ソース言語';

  @override
  String get lookupTargetLanguage => '対象言語';

  @override
  String get lookupSwapLanguages => '言語を交換する';

  @override
  String get lookupPickSourceTitle => 'ソース言語を選択してください';

  @override
  String get lookupPickTargetTitle => 'ターゲット言語を選択してください';

  @override
  String get lookupRefresh => 'リフレッシュ';

  @override
  String get lookupCloudRequiresSignIn =>
      'クラウド辞書、翻訳、およびコンテキスト翻訳を使用するには、[設定] でサインインします。';

  @override
  String get lookupLanguageEnUs => '英語';

  @override
  String get lookupLanguageEnGb => '英語(イギリス)';

  @override
  String get lookupLanguageZhCn => '中国語';

  @override
  String get lookupLanguageJaJp => '日本語';

  @override
  String get lookupLanguageKoKr => '한국어';

  @override
  String get lookupLanguageEsEs => 'スペイン語 (エスパーニャ)';

  @override
  String get lookupLanguageEsMx => 'スペイン語 (メキシコ)';

  @override
  String get lookupLanguageFrFr => 'フランセ (フランス)';

  @override
  String get lookupLanguageFrCa => 'フランセ (カナダ)';

  @override
  String get lookupLanguageDeDe => 'ドイツ語';

  @override
  String get lookupLanguageItIt => 'イタリアーノ';

  @override
  String get lookupLanguagePtBr => 'ポルトガル語 (ブラジル)';

  @override
  String get lookupLanguagePtPt => 'ポルトガル語 (ポルトガル)';

  @override
  String get lookupLanguageRuRu => 'Русский';

  @override
  String get lookupSourceResetToLearning => 'ソース言語を学習デフォルトにリセット';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return '$n は今日出発しました';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return 'もうすぐ出発 — $n は今日出発します';
  }

  @override
  String get vocabularyAddToVocabulary => '語彙に追加';

  @override
  String get vocabularyAddContext => 'コンテキストの追加';

  @override
  String get vocabularyAlreadyInVocabulary => 'すでに語彙に入っている';

  @override
  String get vocabularyAdding => '追加中…';

  @override
  String get vocabularyAddWord => '単語を追加';

  @override
  String get vocabularyAddWordDescription =>
      '後で確認するために単語を追加します。コンテキストは必要ありません。';

  @override
  String get vocabularyAddWordPlaceholder => '単語を入力してください…';

  @override
  String get vocabularyWordAdded => '単語を追加しました';

  @override
  String get vocabularyAddWordFailed => '単語を追加できませんでした。';

  @override
  String get vocabularyRemoving => '削除中…';

  @override
  String get vocabularyConfirmDeleteTitle => '語彙から削除しますか?';

  @override
  String get vocabularyConfirmDeleteBody => 'これにより、単語とそのすべてのコンテキストが削除されます。';

  @override
  String get vocabularyCancel => 'キャンセル';

  @override
  String get vocabularyDelete => '消去';

  @override
  String get vocabularyTitle => '語彙';

  @override
  String get vocabularyProfileEntry => '語彙';

  @override
  String get vocabularyProfileEntryHint => '保存した単語とフラッシュカードを確認する';

  @override
  String get vocabularyReview => 'レビュー';

  @override
  String get vocabularyAllWords => 'すべての言葉';

  @override
  String get vocabularyTotal => '合計';

  @override
  String get vocabularyDue => '期限';

  @override
  String get vocabularyStatusNew => '新しい';

  @override
  String get vocabularyStatusLearning => '学ぶ';

  @override
  String get vocabularyStatusReviewing => 'レビュー中';

  @override
  String get vocabularyStatusMastered => 'マスター済み';

  @override
  String get vocabularyNoWords => 'まだ言葉はありません';

  @override
  String get vocabularyNoWordsDescription =>
      '単語を入力して自分で追加するか、トランスクリプト内のテキストを選択してコンテキストとともに保存します。';

  @override
  String get vocabularyNoDueItems => '今のところ期限はありません';

  @override
  String get vocabularyNoDueItemsDescription =>
      'ステータス、言語、またはランダムなセットごとに、すべての単語のカスタム レビューを開始できます。';

  @override
  String get vocabularyNoMatches => '一致する単語がありません';

  @override
  String get vocabularyNoMatchesDescription =>
      '別の検索を試すか、ステータス フィルターと言語フィルターをクリアしてください。';

  @override
  String get vocabularyListLoadFailed => '語彙をロードできませんでした。';

  @override
  String get vocabularyCustomReview => 'カスタムレビュー';

  @override
  String get vocabularySelectReviewItems => 'レビューするものを選択してください';

  @override
  String get vocabularyReviewDueItems => '期限のアイテム';

  @override
  String get vocabularyReviewDueHint => '今日またはそれ以前に予定されている単語';

  @override
  String get vocabularyReviewAll => 'すべての単語';

  @override
  String get vocabularyReviewAllHint => '本のすべての単語を確認してください';

  @override
  String get vocabularyReviewByStatus => 'ステータス別';

  @override
  String get vocabularyReviewByStatusHint => '新しいこと、学習、復習、または習得したことに焦点を当てる';

  @override
  String get vocabularyReviewByLanguage => '言語別';

  @override
  String get vocabularyReviewByLanguageHint => 'セッションを 1 つのソース言語に制限する';

  @override
  String get vocabularyReviewRandom => 'ランダム';

  @override
  String get vocabularyReviewRandomHint => 'シャッフルして短い練習セットを受講する';

  @override
  String get vocabularyNumberOfWords => '単語数';

  @override
  String vocabularyQueueCount(int count) {
    return '$countの単語';
  }

  @override
  String get vocabularyStartReview => 'レビューを開始';

  @override
  String get vocabularyEmptyQueue => 'この選択に一致する単語はありません。';

  @override
  String get vocabularyExitReview => 'レビューを終了する';

  @override
  String get vocabularyHowWellDoYouKnow => 'あなたはこれをどのくらい知っていますか?';

  @override
  String get vocabularyDontKnow => '分からない';

  @override
  String get vocabularyKnow => '知る';

  @override
  String get vocabularyKnowWell => 'よく知っている';

  @override
  String get vocabularySkip => 'スキップ';

  @override
  String get vocabularyUndo => '元に戻す';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String vocabularyRemaining(int count) {
    return '$count残り';
  }

  @override
  String get vocabularyFlipBack => 'フリップバック';

  @override
  String get vocabularyReviewComplete => 'レビュー完了';

  @override
  String get vocabularyReviewCompleteDescription => '素晴らしい仕事だ。あなたの評価は保存されます。';

  @override
  String get vocabularyDone => '終わり';

  @override
  String get vocabularySearchPlaceholder => '検索ワード';

  @override
  String get vocabularyFilterStatus => '状態';

  @override
  String get vocabularyFilterLanguage => '言語';

  @override
  String get vocabularyFilterAll => '全て';

  @override
  String get vocabularyFilters => 'フィルター';

  @override
  String get vocabularyContext => 'コンテクスト';

  @override
  String get vocabularyDictionary => '辞書';

  @override
  String get vocabularyNotes => '注意事項';

  @override
  String get vocabularyNotesPlaceholder => 'ノートは近日公開予定';

  @override
  String get vocabularyNoContextAvailable => '利用可能なコンテキストがありません';

  @override
  String get vocabularyAddSentence => '例文を追加（任意）';

  @override
  String get vocabularySentenceAdded => '例文を追加しました';

  @override
  String get vocabularyManualSource => '手動で追加';

  @override
  String get vocabularyDictionaryLoading => '辞書で検索中…';

  @override
  String get vocabularyDictionaryNotAvailable => 'この単語の意味が見つかりませんでした。';

  @override
  String get vocabularyOverdue => '期限を過ぎました';

  @override
  String get vocabularyToday => '今日';

  @override
  String get vocabularyTomorrow => '明日';

  @override
  String vocabularyInDays(int days) {
    return '$days 日以内';
  }

  @override
  String get vocabularyKeyboardShortcuts =>
      'ショートカット: スペース反転/戻る · 1/2/3 レート · ← 前へ · → スキップ · Esc 終了';

  @override
  String vocabularyContextsCount(int count) {
    return '$count コンテキスト';
  }

  @override
  String vocabularyReviewsCount(int count) {
    return '$countのレビュー';
  }

  @override
  String get vocabularyFlipHint => 'タップして反転します';

  @override
  String get vocabularyPronounce => '発音する';

  @override
  String get vocabularyFlipHintShortcuts => '反転するスペース・1 / 2 / 3 で評価する';

  @override
  String get vocabularyPlaySegment => '再生セグメント';

  @override
  String get vocabularyOpenInPlayer => 'プレーヤーで開く';

  @override
  String get vocabularyOpenInPlayerDescription =>
      'プレーヤーを開くと、このレビュー セッションが終了します。これまでの評価は保存されます。';

  @override
  String get vocabularyShadowReading => '影読み';

  @override
  String get vocabularyShadowReadingDescription =>
      'プレーヤーでシャドウリーディングを続けますか?これで検討会は終了となります。これまでの評価は保存されます。';

  @override
  String get vocabularyEchoReading => 'エコー読み取り';

  @override
  String get vocabularyPracticeDismiss => '緊密な練習';

  @override
  String get vocabularyPracticePause => '一時停止';

  @override
  String get vocabularyStatsExpand => 'ステータスの内訳を表示';

  @override
  String get vocabularyStatsCollapse => 'ステータスの内訳を非表示にする';

  @override
  String get vocabularyPreviousContext => '以前のコンテキスト';

  @override
  String get vocabularyNextContext => '次のコンテキスト';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$current/$total';
  }

  @override
  String get vocabularyContextualTranslation => '文脈に応じた翻訳';

  @override
  String get vocabularyFetchDictionary => '辞書を引く';

  @override
  String get vocabularyFetchContextual => 'コンテキストを翻訳する';

  @override
  String get vocabularyFetching => '読み込み中…';

  @override
  String get vocabularyAiUnavailable => 'AI ルックアップを使用するにはサインインしてください';

  @override
  String get vocabularyAiFetchFailed => 'ロードできませんでした。オンライン時にもう一度お試しください。';

  @override
  String get vocabularyMediaUnavailable => 'このコンテキストではメディア アクションを使用できません';

  @override
  String get vocabularyMediaPlayFailed => 'このセグメントを再生できませんでした';

  @override
  String get vocabularyMediaOpenFailed => 'このメディアを開けませんでした';

  @override
  String get vocabularyConfirmContinue => '続く';

  @override
  String get vocabularySourceLabel => 'ソース';

  @override
  String get vocabularyUnknownSource => '出典不明';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$start · $duration';
  }

  @override
  String get vocabularyExportToAnki => 'Ankiへのエクスポート';

  @override
  String get vocabularyExportDialogTitle => 'Ankiへのエクスポート';

  @override
  String get vocabularyExport => '輸出';

  @override
  String get vocabularyNoItemsToExport => 'エクスポートするアイテムがありません';

  @override
  String get vocabularyProRequired => 'プロが必要';

  @override
  String get vocabularyProRequiredDescription =>
      'AnkiのエクスポートはEnjoy Proで行えます。アップグレードして語彙を Anki CSV カードとしてエクスポートします。';

  @override
  String get vocabularyUpgradeToPro => 'プロにアップグレード';

  @override
  String get vocabularyExportSuccess => '語彙がエクスポートされました。';

  @override
  String get vocabularyExportError => '語彙をエクスポートできませんでした。';

  @override
  String get vocabularyExportCancelled => 'エクスポートがキャンセルされました。';

  @override
  String get vocabularyExportSparseCacheHint =>
      'レビュー中に辞書と文脈の翻訳が保存されると、カード裏面がより充実します。';

  @override
  String get vocabularyExportProgress => 'エクスポート中…';

  @override
  String get authRequiredCloudFeaturesTitle => 'アカウントが必要です';

  @override
  String get practicePosterShareTooltip => '練習ポスターを共有する';

  @override
  String get practicePosterPreviewTitle => 'あなたの実践を共有する';

  @override
  String get practicePosterTagline => '影読み';

  @override
  String get practicePosterStatTakes => 'かかる';

  @override
  String get practicePosterStatSentences => '文';

  @override
  String get practicePosterStatSpoken => '話し言葉';

  @override
  String get practicePosterQrHint =>
      'Enjoy Player をダウンロードするにはスキャンしてください\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => 'ポスターを共有する';

  @override
  String get practicePosterShareLabel => '共有';

  @override
  String get practicePosterShareSuccess => 'ポスターがシェアされました。';

  @override
  String get practicePosterSaveSuccess => 'ポスターが保存されました。';

  @override
  String get practicePosterExportError => '練習ポスターを共有できませんでした。';

  @override
  String get practicePosterLoadError => 'このビデオの練習データを読み込むことができませんでした。';

  @override
  String get notFoundTitle => 'ページが見つかりません';

  @override
  String notFoundSubtitle(String uri) {
    return '$uri が見つかりませんでした。';
  }

  @override
  String get notFoundBackHome => '家に戻る';

  @override
  String get recoveryTitle => 'ローカルデータには注意が必要です';

  @override
  String get recoverySubtitle =>
      'Enjoy Player はローカル データベースを開けませんでした。最も一般的な原因は部分的な更新です。データはまだディスク上にあります。続行する前にエラーをコピーできます。';

  @override
  String get recoveryOpenLogs => 'ログフォルダーを開く';

  @override
  String get recoveryOpenLogsError => 'ログフォルダーを開けませんでした。';

  @override
  String get recoveryCopyError => 'コピーエラー';

  @override
  String get recoveryCopiedToClipboard => 'エラーの詳細がクリップボードにコピーされました。';

  @override
  String get recoveryResetLibrary => 'ローカルライブラリをリセットする';

  @override
  String get recoveryResetLibrarySubtitle =>
      'ローカル データベースを消去し、新たに開始します。クラウド ライブラリは影響を受けません。現在の状態のバックアップは、ワイプの前にアプリケーション サポート ディレクトリに書き込まれます。';

  @override
  String get recoveryResetLibraryConfirmTitle => 'ローカルライブラリをリセットしますか?';

  @override
  String get recoveryResetLibraryConfirmBody =>
      'これにより、ローカル ライブラリ、録音、トランスクリプト、同期キューが完全に削除されます。クラウド ライブラリ (サインインしている場合) は保存されます。バックアップは、最初にアプリケーション サポート ディレクトリに書き込まれます。';

  @override
  String get recoveryResetLibraryConfirmAction => 'すべてをリセットする';

  @override
  String get recoveryResetLibraryBackupError =>
      'バックアップが失敗しました - ローカル データベースは消去されませんでした。エラーが記録されました。';

  @override
  String get recoveryResetLibrarySuccess =>
      'ローカルライブラリがリセットされました。データをリロードしています…';

  @override
  String get recoveryResetLibraryError => 'ローカルライブラリをリセットできませんでした。';

  @override
  String get widgetErrorTitle => '何か問題が発生しました';

  @override
  String get widgetErrorSubtitle =>
      'この画面で予期しないエラーが発生しました。以下の詳細をコピーして、他の場所に移動してみてください。';

  @override
  String get settingsSearchHint => '検索設定';

  @override
  String get settingsSearchNoResultsTitle => '一致する設定がありません';

  @override
  String get settingsSearchNoResultsHint => '別の単語を試すか、検索をクリアしてすべてを参照してください。';

  @override
  String get settingsSearchClear => '検索をクリア';

  @override
  String get settingsSectionExpandSemantics => 'セクションを展開する';

  @override
  String get settingsSectionCollapseSemantics => 'セクションを折りたたむ';

  @override
  String get settingsSectionNeedsAttention => '注意が必要です';

  @override
  String get transcriptBlurDisplayTitle => 'トランスクリプトのテキストを非表示にする';

  @override
  String get transcriptBlurToggleTooltip => 'ぼかし練習（聞くことに集中）';

  @override
  String get transcriptBlurToggleOn => 'リスニングフォーカスモードオン';

  @override
  String get transcriptBlurToggleOff => 'リスニングフォーカスモードオフ';

  @override
  String get transcriptBlurEmptyTooltip => '練習するトランスクリプト行はありません';

  @override
  String get transcriptBlurSemanticsOn => 'ぼかし練習オン。タップまたはホバーすると線が表示されます。';

  @override
  String get transcriptBlurSemanticsOff => 'ぼかし練習オフ。';

  @override
  String get importCraftFromText => 'クラフト…';

  @override
  String get homeCraftAction => 'クラフト';

  @override
  String get craftTargetLanguageLabel => '言語の学習';

  @override
  String get craftPasteFromClipboard => 'クリップボードから貼り付け';

  @override
  String get craftCraftingProgress => 'オーディオを作成中…';

  @override
  String get craftSameLanguageHint => 'これはすでにあなたの学習言語に組み込まれているようです。';

  @override
  String get craftOfflineBanner => 'オフラインです。 Craft にはインターネット接続が必要です。';

  @override
  String get craftSignInRequired => 'Craft を使用するにはサインインしてください';

  @override
  String get craftSignInCta => 'サインイン';

  @override
  String get craftFailureTts =>
      'テキストを音声に変換することはできませんでした。 TTS プロバイダーの設定を確認するか、もう一度試してください。';

  @override
  String get craftFailureTranslate => 'テキストを翻訳できませんでした。もう一度試すか、直接話すに切り替えてください。';

  @override
  String get craftFailureSave => '音声は生成されましたが、保存できませんでした。スペースを解放して、再試行してください。';

  @override
  String get craftOpenAiSettings => 'AI設定を開く';

  @override
  String get libraryProviderCraftBadge => 'クラフト';

  @override
  String get craftScreenTitle => 'クラフト';

  @override
  String get craftStyleLiteral => 'リテラル';

  @override
  String get craftStyleNatural => '自然';

  @override
  String get craftStyleCasual => 'カジュアル';

  @override
  String get craftStyleFormal => 'フォーマル';

  @override
  String get craftStyleSimplified => '簡略化';

  @override
  String get craftStyleDetailed => '詳細';

  @override
  String get craftStyleCustom => 'カスタム';

  @override
  String get craftCopiedToClipboard => 'クリップボードにコピーされました';

  @override
  String get craftVoiceLabel => '声';

  @override
  String get craftCaptureStop => '停止';

  @override
  String get craftCaptureCancel => 'キャンセル';

  @override
  String get craftStyleAuto => '✨オート';

  @override
  String get craftFailureAsr => 'はっきりと聞こえませんでした。もう一度録音してみてください。';

  @override
  String get craftFailureEmptyTranscript => 'それは短すぎました。もう少し長く話してみてください。';

  @override
  String get errorGenericLoadFailed => '何か問題が発生しました。もう一度試してください。';

  @override
  String get subscriptionAutoRenewTitle => '自動更新プロ';

  @override
  String get subscriptionAutoRenewMonthly => '毎月';

  @override
  String get subscriptionAutoRenewYearly => '毎年';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/月';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/年';
  }

  @override
  String get subscriptionAutoRenewSubscribe => '自動更新で購読する';

  @override
  String get subscriptionAutoRenewOn => '自動更新オン';

  @override
  String get subscriptionAutoRenewOff => '自動更新オフ';

  @override
  String get subscriptionAutoRenewIntervalMonth => '月額プラン';

  @override
  String get subscriptionAutoRenewIntervalYear => '年間計画';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return '$provider 経由で請求';
  }

  @override
  String get subscriptionAutoRenewCancel => '自動更新をキャンセルする';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle => '自動更新をキャンセルしますか?';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return '$date まで Pro を維持します。このサブスクリプションに対して再度料金が請求されることはありません。';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction => '自動更新をキャンセルする';

  @override
  String get subscriptionAutoRenewCancelKeep => '自動更新を続ける';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return '自動更新がキャンセルされました。 Proは$dateまで残ります。';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      '自動更新をキャンセルできませんでした。もう一度やり直してください。';

  @override
  String get subscriptionAutoRenewConflict => 'すでにアクティブな自動更新サブスクリプションをお持ちです。';

  @override
  String get subscriptionAutoRenewPlansUnavailable => '現在、自動更新プランはご利用いただけません。';

  @override
  String get subscriptionProMemberTitle => 'あなたはプロです';

  @override
  String subscriptionRenewsOn(String date) {
    return '$date で更新';
  }

  @override
  String subscriptionAccessUntil(String date) {
    return '$dateまでアクセス可能';
  }

  @override
  String get subscriptionAutoRenewEndingSoon => '自動更新はオフです — Pro は上記の日付まで継続します';

  @override
  String get subscriptionIncludedWithPro => 'プロに付属';

  @override
  String get subscriptionPayOnceTitle => '数か月分を一度に支払う';

  @override
  String get subscriptionPayOnceSubtitle => '1 回限りの前払い月 (自動更新なし)';

  @override
  String get creditsPackagesTitle => 'クレジットパッケージ';

  @override
  String get creditsPackagesSubtitle => '1 回限りの永久クレジット — サブスクリプションではありません';

  @override
  String creditsPackagePriceCredits(String price, String credits) {
    return '$price · $credits 永久クレジット';
  }

  @override
  String get creditsPackageBuy => 'クレジットを購入する';

  @override
  String get creditsPackageConfirmTitle => 'クレジット パッケージを購入しますか?';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return '$credits 永久クレジットについて $price を支払います。これによってサブスクリプションは変更されません。';
  }

  @override
  String get creditsPackageConfirmAction => '支払いを続ける';

  @override
  String get creditsPackageVerifying => 'クレジットの購入を確認しています…';

  @override
  String get creditsPackageVerifyTimeout =>
      'クレジットをまだ確認できませんでした。プルして更新するか、すぐにもう一度確認してください。';

  @override
  String get creditsPackagePurchaseSuccess => '永久クレジットが更新されました。';

  @override
  String get creditsPackagePurchaseFailed => 'クレジット パッケージの購入に失敗しました';

  @override
  String creditsPermanentAvailable(String count) {
    return '$count 永久クレジットが利用可能';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'AI クレジットの制限に達しました。続行するには、Pro にアップグレードするか、クレジット パッケージを購入してください。';

  @override
  String get subscriptionViewPlansAndPackages => 'プランとパッケージを見る';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return 'このアクションには $required クレジットが必要ですが、今日残っているのは $remaining だけです。';
  }

  @override
  String creditsExhaustedResets(String time) {
    return 'クレジットは $time でリセットされます。';
  }

  @override
  String get byokProviderBillingMessage =>
      'AI プロバイダーがこのリクエストを拒否しました。プロバイダーの請求書またはプランを確認してください。';

  @override
  String get pronouncePlay => '発音を再生する';

  @override
  String get pronounceStop => '発音をやめる';

  @override
  String get pronounceLoading => '発音を読み込んでいます…';

  @override
  String get pronounceUnavailableLanguage => 'この言語では発音が利用できません';

  @override
  String get pronounceTextTooLong => '文章が長すぎて発音できない';

  @override
  String get pronounceFailed => '発音を再生できませんでした';

  @override
  String get pronounceCreditsExhausted => '発音を生成するのに十分なクレジットがありません';

  @override
  String get pronounceSignInRequired => 'サインインして発音を聞く';

  @override
  String get assessmentPlayMyRecording => '私の録音を再生する';

  @override
  String get assessmentStopMyRecording => '録音を停止してください';

  @override
  String get assessmentRecordingUnavailable => '録音ファイルが利用できません';

  @override
  String get assessmentPlayMyClip => 'この単語の録音を再生してください';

  @override
  String get assessmentStopMyClip => 'この言葉の録音をやめる';

  @override
  String get assessmentClipUnavailable => 'この単語の録音クリップはありません';

  @override
  String get subscriptionTierCatalogTitle => 'プランを選択してください';

  @override
  String get subscriptionTierCatalogDescription =>
      'すべての層に同じ AI 機能が含まれています。クレジット枠と請求サイクルを選択し、支払い方法を選択します。';

  @override
  String get subscriptionTierCatalogRecommended => '推奨';

  @override
  String get subscriptionTierCatalogChoosePro => 'プロを選択';

  @override
  String get subscriptionTierCatalogExtendPro => 'エクステンドプロ';

  @override
  String get subscriptionTierCatalogChooseLite => 'ライトを選択してください';

  @override
  String get subscriptionTierCatalogExtendLite => 'エクステンドライト';

  @override
  String get subscriptionTierCatalogNotSelected => 'ダウングレードは利用できません';

  @override
  String get subscriptionUpgradedToLite => 'これであなたは Lite になりました - 楽しんでください!';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$amount / $unit — Stripe 経由で請求されます';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return '$percent% 割引';
  }

  @override
  String get subscriptionTierCatalogPerMonth => '月';

  @override
  String get subscriptionTierCatalogPerYear => '年';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return '$tier · $interval の支払い方法を選択してください';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      '自動更新によりサブスクリプションが継続的に維持され、自動的に更新されます。1 回限りの支払いでは、自動更新のない固定前払い期間が購入されます。';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      'すでにアクティブな自動更新サブスクリプションをお持ちです。キャンセルして支払いオプションを切り替えます。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => '自動更新';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      '推奨 — 自動的に更新されます。いつでもキャンセルできます。';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote =>
      'Stripe 経由で請求される';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => '1回払い';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      '自動更新はありません。一定期間分を前払いしてお支払いいただきます。';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => '1回払い';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta => '自動更新で購読する';

  @override
  String get subscriptionBalanceToCreditsTitle => '残高を永久クレジットに変換する';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return '$usd のレガシー残高を、クレジット ページで ~$credits 永久クレジットに移動します。';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      '以前の入金の残高があれば、ここで永久クレジットに変換します。';

  @override
  String get subscriptionBalanceToCreditsCta => 'クレジットに変換';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle => '残高移行は近日開始予定';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return 'レガシー残高に $usd があります。クレジットへの転送フローは、将来のアップデートでデスクトップ アプリに展開される予定です。それまでは、Web アプリで残高を管理してください。';
  }

  @override
  String get onboardingTipSkip => 'スキップ';

  @override
  String get onboardingTipHomeImportTitle => 'メディアをインポートする';

  @override
  String get onboardingTipHomeImportBody =>
      'ローカル ファイルまたは YouTube ビデオを持ち込んで練習してください。';

  @override
  String get onboardingTipHomeCraftTitle => 'クラフト';

  @override
  String get onboardingTipHomeCraftBody => 'ビデオがまだない場合は、テキストから練習用の音声を作成します。';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => 'トランスクリプトを追加する';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      'ファイルから字幕を抽出するか、字幕ファイルをインポートして、一行ずつ練習できるようにします。';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => 'トランスクリプトを取得する';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      'この YouTube ビデオのキャプションをクラウドから取得して、練習をロック解除します。';

  @override
  String get onboardingTipEchoTitle => 'エコーモード';

  @override
  String get onboardingTipEchoBody => 'エコーをオンにして各セリフをシャドウイングし、音声に合わせて話す練習をします。';

  @override
  String get onboardingTipRecordTitle => '自分自身を記録する';

  @override
  String get onboardingTipRecordBody => '自分の声をラインに録音して、元の音声と比較します。';

  @override
  String get onboardingTipAssessTitle => '発音を評価する';

  @override
  String get onboardingTipAssessBody => '録音後、そのテイクの発音フィードバックを確認してください。';

  @override
  String get settingsResetProductTipsTitle => '製品のヒントをリセットする';

  @override
  String get settingsResetProductTipsSubtitle =>
      '新規の場合と同様に、ホームとプレーヤーのヒントを再度表示します。';

  @override
  String get settingsResetProductTipsConfirmTitle => '製品のヒントをリセットしますか?';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'クラフト、インポート、トランスクリプト、および練習に関するヒントが再び表示されます。ライブラリとアカウントは変更されません。';

  @override
  String get settingsResetProductTipsConfirmAction => 'ヒントをリセットする';

  @override
  String get settingsResetProductTipsDone => '製品ヒントのリセット';

  @override
  String get settingsAnalyticsCaptureTitle => '使用状況分析';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'Enjoy の改善に役立てるため、匿名の使用状況データを共有します。メディア、トランスクリプト、メモなどは決して含めないでください。';

  @override
  String get transcriptEmptyFetchYoutube => 'トランスクリプトを取得する';

  @override
  String homeGoalOfMinutes(int minutes) {
    return '$minutes 分';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal 分 · $left 分';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal 分';
  }

  @override
  String get homeContinueAction => '続く';

  @override
  String get homeOpenLibrary => '図書館を開く';

  @override
  String homeContinueLine(int line, int total) {
    return '$total の行 $line';
  }

  @override
  String get homeContinueEchoOn => 'エコーオン';

  @override
  String get mediaRelativeToday => '今日';

  @override
  String get mediaRelativeYesterday => '昨日';

  @override
  String libraryTileAdded(String date) {
    return '$dateを追加しました';
  }

  @override
  String get vocabularyOverline => 'あなたの単語帳';

  @override
  String vocabularyReviewDueAction(int count) {
    return '$count のレビュー期限';
  }

  @override
  String get vocabularyDueToday => '今日が期限';

  @override
  String vocabularyDueEstimate(int minutes) {
    return '今日またはそれ以前に予定されている単語 · 約 $minutes 分';
  }

  @override
  String get vocabularyByStatus => 'ステータス別';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の単語が待機中です',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      '今日またはそれ以前に予定されている言葉。スペースはカードを裏返します。 1、2、3 が評価しています。';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => '少ない';

  @override
  String get vocabularyMore => 'もっと';

  @override
  String get vocabularyProBadge => 'プロ';

  @override
  String get libraryOverlineLocal => 'このデバイス上で';

  @override
  String get libraryOverlineCloud => 'Enjoy アカウントに保存されました';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$query」の検索結果は $count 件です',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => 'アカウントから同期されました';

  @override
  String get profileCreditsToday => '今日のクレジット';

  @override
  String get profileCreditsUsageLink => '使用法';

  @override
  String get profileCreditsResetsDaily => '毎日リセットされる';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return '毎日リセット、さらに $count 永久クレジット';
  }

  @override
  String get profileCreditsRunningLow => '今日のクレジットはもうすぐ使い果たされます';

  @override
  String get profilePracticeEmptyHint => '最初のエコー セッションを開始してこれらを入力します';

  @override
  String get profileMinutesUnit => '分';

  @override
  String get profileSettingsHint => '外観、AIプロバイダー、録音、ショートカット';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count期限';
  }

  @override
  String get settingsSectionAccount => 'アカウント';

  @override
  String get settingsSectionAccountHint => 'Enjoy ID とサインアウト';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '今日の $used / $limit';
  }

  @override
  String get discoverOverline => 'あなたがフォローしている YouTube チャンネル';

  @override
  String get discoverRecentUploads => '最近のアップロード';

  @override
  String discoverUpdatedAgo(String age) {
    return '$ageを更新しました';
  }

  @override
  String discoverHoursAgo(int count) {
    return '$count時間前';
  }

  @override
  String discoverDaysAgo(int count) {
    return '$count日前';
  }

  @override
  String discoverMinutesAgo(int count) {
    return '$count分前';
  }

  @override
  String get discoverJustNow => 'ちょうど今';

  @override
  String get discoverAddToLibraryAction => 'ライブラリに追加';

  @override
  String get discoverStripSubscribe => '購読する';

  @override
  String get subscriptionSummaryCurrentPlan => '現在の計画';

  @override
  String get subscriptionSummaryStatus => '状態';

  @override
  String get subscriptionSummaryExpiration => '有効期限';

  @override
  String get subscriptionSummaryDailyCredits => '1 日あたりのクレジット制限';

  @override
  String get subscriptionChoosePlan => 'プランを選択してください';

  @override
  String get creditsUsageUtcDates => 'UTC の日付';

  @override
  String get subscriptionPackagesLink => 'クレジットパッケージ';

  @override
  String get playerEchoShort => 'エコー';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return '$total の行 $line';
  }

  @override
  String syncLastSyncToday(String time) {
    return '今日、$time';
  }

  @override
  String get syncRowWaiting => '待っている';

  @override
  String get syncRowFailed => '失敗した';

  @override
  String syncRowRetries(int count) {
    return '$count の試行';
  }

  @override
  String get syncEntityRecording => '録音';

  @override
  String get syncEntityVocabulary => '語彙項目';

  @override
  String get assessmentWordsSection => '言葉';

  @override
  String get assessmentMarginOverline => '発音';

  @override
  String get assessmentLevelExcellent => '素晴らしい';

  @override
  String get assessmentLevelGood => '良い';

  @override
  String get assessmentLevelFair => '公平';

  @override
  String get assessmentLevelPoor => '仕事が必要です';

  @override
  String get playerMore => 'もっと';

  @override
  String get playerMoreTranscriptSection => '成績証明書';

  @override
  String get playerMoreAddSubtitleFile => '字幕ファイルを追加…';

  @override
  String get playerMoreUseEmbeddedSubtitles => '埋め込み字幕を使用する…';

  @override
  String get playerMoreCreateAiTranscript => 'AI トランスクリプトを作成…';

  @override
  String get playerMoreTranscribeAgain => 'もう一度転写して…';

  @override
  String get playerMoreAddWordTimings => '単語のタイミングと IPA を追加';

  @override
  String get playerMoreAddIpa => '発音を追加 (IPA)';

  @override
  String get playerMoreRefreshFromCloud => 'クラウドからリフレッシュ';

  @override
  String get playerMoreEditTranscript => 'トランスクリプトを編集する';

  @override
  String get transcriptEditorTitle => 'トランスクリプトを編集する';

  @override
  String get transcriptEditorSave => '保存';

  @override
  String get transcriptEditorSaved => 'トランスクリプトが更新されました';

  @override
  String get transcriptEditorSaveFailed => 'トランスクリプトを保存できませんでした。もう一度試してください。';

  @override
  String get transcriptEditorInvalidTiming =>
      '開始と継続時間は、1.25 のように秒単位で指定する必要があります。';

  @override
  String get transcriptEditorEmpty => 'このメディアには編集するトランスクリプトがありません。';

  @override
  String get transcriptEditorNoCues => 'このトランスクリプトには編集する行がありません。';

  @override
  String get transcriptEditorDiscardTitle => '保存されていない編集内容を破棄しますか?';

  @override
  String get transcriptEditorDiscardMessage => 'このトランスクリプトに対する編集内容は保存されていません。';

  @override
  String get transcriptEditorDiscardConfirm => '破棄';

  @override
  String transcriptEditorLineLabel(int index) {
    return '$index行';
  }

  @override
  String get transcriptEditorFieldStart => '開始(秒)';

  @override
  String get transcriptEditorFieldDuration => '継続時間 (秒)';

  @override
  String get playerMoreDownloadTranscript => 'トランスクリプトをダウンロード…';

  @override
  String get playerMoreMediaSection => 'メディア';

  @override
  String get playerMoreEditDetails => '詳細の編集';

  @override
  String get playerMoreExportLoopClip => 'ループをクリップとしてエクスポート…';

  @override
  String get playerMoreExportLoopClipSuccess => 'ループクリップがエクスポートされました';

  @override
  String get playerMoreExportLoopClipFailed => 'ループクリップをエクスポートできませんでした';

  @override
  String get playerMoreExportLoopClipFfmpegMissing => 'FFmpeg はこのデバイスでは利用できません';

  @override
  String get playerMoreKeyboardShortcuts => 'キーボードショートカット';

  @override
  String get subtitlesPanelTitle => '字幕と表示';

  @override
  String get subtitlesSectionSubtitles => '字幕';

  @override
  String get subtitlesSectionDisplay => '画面';

  @override
  String get transcriptTypefaceLabel => '転写タイプ';

  @override
  String get transcriptTypefaceBook => '本';

  @override
  String get transcriptTypefaceClean => 'クリーン';

  @override
  String get subtitlesHighlightSpokenWord => '話された単語を強調表示する';

  @override
  String get subtitlesHighlightSpokenWordHint => '言われている各単語に下線を引きます。';

  @override
  String get subtitlesIpaUnderWords => '言葉の下のIPA';

  @override
  String get subtitlesIpaUnderWordsHint => '単語をタップして聞きます。';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      '最初に単語のタイミングと IPA を追加します (... 続きを読む)。';

  @override
  String get subtitlesNeedsWordTimingsBelow => '最初に単語のタイミングと IPA を追加します (下記)。';

  @override
  String get subtitlesManageFromMore => '· · 続きからトランスクリプトを追加または置き換えます。';

  @override
  String get transcriptEnrichRunningOwned => '単語のタイミングと発音を生成する';

  @override
  String get transcriptEnrichRunningYoutube => '発音の生成';

  @override
  String get playerDictateShort => '口述する';

  @override
  String get playerDictateHintHover => 'ディクテーション · 聞いてから、線にカーソルを合わせると覗き見できます';

  @override
  String get playerDictateHintHold => '長押しして表示します';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 行を練習済み',
      zero: 'まだ練習した行はありません',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return '環状線 $line';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return '循環線 $start～$end';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '${seconds}s · + で行を追加、- で 1 行削除';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return '$total の記録 · $elapsed';
  }

  @override
  String playerDockDictatingLine(int line) {
    return 'ディクテーションライン $line';
  }

  @override
  String get playerDockDictateHover => '線にカーソルを合わせると覗き見できます';

  @override
  String get playerDockDictateHold => '長押しして表示';

  @override
  String get playerRepeatOff => 'リピート：オフ';

  @override
  String get playerRepeatItem => 'この項目を繰り返します';

  @override
  String get playerRepeatLoop => 'エコーループを繰り返す';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return '$number に乗ります';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count テイク',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => 'まだ得点されていません。クリックして得点してください';

  @override
  String get takeNotScoredTap => 'まだ得点されていません · タップして得点します';

  @override
  String get takesMarginTitleClick => 'あなたのテイク · クリックして再生';

  @override
  String get takesMarginTitleTap => 'あなたのテイク · タップして再生';

  @override
  String get takesPitchOnLoop => 'ループ上のピッチコンター';

  @override
  String lookupInThisAudio(String time) {
    return 'この音声では · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return 'このビデオでは · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return '$number を受験する · 評価';
  }

  @override
  String get settingsSectionNetwork => 'ネットワーク';

  @override
  String get settingsSectionNetworkHint => 'プロキシとVPNルーティング';

  @override
  String get settingsNetworkProxyModeTitle => 'プロキシモード';

  @override
  String get settingsNetworkProxyModeSystem => 'システム';

  @override
  String get settingsNetworkProxyModeManual => 'マニュアル';

  @override
  String get settingsNetworkProxyModeDirect => '直接';

  @override
  String get settingsNetworkProxyModeHint =>
      'システムは OS プロキシ (Clash、sing-box など) に従います。マニュアルは以下のアドレスを使用します。直接はすべてのプロキシをバイパスします。';

  @override
  String get settingsNetworkProxyUrlLabel => 'プロキシアドレス';

  @override
  String get settingsNetworkProxyUrlHint => '127.0.0.1:7890 または http://ホスト:ポート';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'HTTP プロキシをホスト:ポートとして入力します。 SOCKS プロキシはサポートされていません。';

  @override
  String get settingsNetworkProxySave => 'プロキシの保存';

  @override
  String get settingsNetworkProxySaved => 'プロキシ設定が保存されました。';

  @override
  String get settingsNetworkEffectiveTitle => '効果的なプロキシ';

  @override
  String get settingsNetworkEffectiveDirect => '直接 (プロキシなし)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => 'テスト接続';

  @override
  String get settingsNetworkTestRunning => 'テスト中...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: $route 経由で $ms ミリ秒で到達可能';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: $route ($error) 経由で失敗しました';
  }

  @override
  String get playerDictationVoiceMode => '声';

  @override
  String get playerDictationTextMode => '文章';

  @override
  String get playerDictationVoiceHint => '聞いて声で言い返します。準備ができたら「録音」をタップします。';

  @override
  String get playerDictationVoiceHintHotkey =>
      '聞いて声で言い返します。 「録音」をタップするか、準備ができたら「R」を押します。';

  @override
  String get playerDictationTextPlaceholder => '聞こえた内容を入力してください...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '約 $total ワードの $typed';
  }

  @override
  String get playerDictationCheckAnswer => '答えを確認する';

  @override
  String get playerDictationCheckingVoice => '音声を文字に起こしています...';

  @override
  String get playerDictationTryAgain => 'もう一度やり直してください';

  @override
  String get playerDictationNextLine => '次の行';

  @override
  String get playerDictationRetryTranscription => '転写を再試行する';

  @override
  String get playerDictationLegendCorrect => '正しい';

  @override
  String get playerDictationLegendMissed => '逃した';

  @override
  String get playerDictationLegendExtra => '余分な';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count 正解';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count を逃しました';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count エクストラ';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return '以前のディクテーション ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return '$accuracy% の精度';
  }

  @override
  String get playerDictationRecordAgain => '再度録音する';

  @override
  String get playerDictationRecordRetelling => '記録の語り直し';

  @override
  String get playerDictationRecordRetellingHotkey => 'レコードリテリング(R)';

  @override
  String get playerDictationHeaderListen => 'ディクテーション — 聞いて言い直す';

  @override
  String get playerDictationHeaderChecked => 'ディクテーション — チェック済み';

  @override
  String get playerDictationNoSpeechDetected => '音声が検出されませんでした';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft は Enjoy Cloud 上でネイティブに実行されます (カスタム API キーは必要ありません)。';

  @override
  String craftEchoToday(int count) {
    return '今日のエコー ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return 'デイリーエコー $current / $total';
  }

  @override
  String get craftDailyEchoNext => '次';

  @override
  String get craftVariantNatural => '自然';

  @override
  String get craftVariantConcise => '簡潔';

  @override
  String get craftVariantFormal => 'フォーマル';

  @override
  String get craftUpgradeDiffLabel => 'あなたのフレーズからアップグレード';

  @override
  String craftChunkSaved(String phrase) {
    return '「$phrase」を語彙に保存しました';
  }

  @override
  String get craftChunkSaveHint => 'タップして語彙に保存';

  @override
  String get craftInputPlaceholder => 'マイクを入力するか押し続けて話します...';

  @override
  String get craftLongTextHint => '長いテキストが Echo Player で直接開きます';

  @override
  String get craftEmptyTitle => '日常の考えをネイティブのスピーチに変える';

  @override
  String get craftEmptyChip1 => 'このスケジュールは厳しすぎるので、2 日遅らせましょう。';

  @override
  String get craftEmptyChip2 => 'すぐにご検討いただきありがとうございます。本当に感謝しています。';

  @override
  String get craftEmptyChip3 => 'コーヒーを飲みながら 5 分間同期していただけますか?';

  @override
  String get craftStreamingTranscribing => '音声を文字に起こしています...';

  @override
  String get craftStreamingRewriting => 'ネイティブ表現を作成しています...';

  @override
  String get craftStreamingSynthesizing => '音声を合成中...';

  @override
  String get craftEntryDeletedUndo => 'エントリが削除されました';

  @override
  String get craftUndoAction => '元に戻す';

  @override
  String get craftEditSourceTitle => '編集と再作成';

  @override
  String get craftVoicePickerTitle => '音声を選択';

  @override
  String get craftVoiceProLocked => 'Enjoy Proで利用可能';

  @override
  String get craftMiniEchoTooltip => 'ミニエコーの練習';

  @override
  String get craftTodayLabel => '今日';

  @override
  String get craftYesterdayLabel => '昨日';

  @override
  String get craftSendAction => '送信';

  @override
  String get craftDeleteAction => '消去';

  @override
  String get craftIpaToggleTooltip => '発音記号を表示';

  @override
  String get craftLanguageAndVoiceTitle => '学習言語と音声';

  @override
  String get craftHoldToTalk => '長押しで話す';

  @override
  String get craftReleaseToSend => '離して送信';

  @override
  String get craftSlideUpToCancel => '上にスライドしてキャンセル';

  @override
  String get craftReleaseToCancel => '指を離してキャンセル';

  @override
  String get craftVoiceHoldHint => '長押しして話し、離すと送信します';

  @override
  String get craftClickToSpeak => '話す';

  @override
  String get craftOpenTextComposer => '入力または貼り付け';

  @override
  String get craftComposerTitle => 'ひとこと入力';

  @override
  String get craftComposerShortHint => '短文モード · クラフトに保存（自然・簡潔・フォーマル）。長文はライブラリへ';

  @override
  String get craftComposerExpand => '拡大';

  @override
  String craftNotesToggleLabel(int count) {
    return '表現ポイント · $count';
  }

  @override
  String get craftSaveChunkAction => '保存';

  @override
  String get craftChunkSavedAction => '保存済み';

  @override
  String get craftSaveAllChunksAction => 'すべての表現を単語帳に保存';

  @override
  String get craftCopyExpressionAction => '表現をコピー';

  @override
  String get craftMoreActionsTooltip => 'その他の操作';

  @override
  String get craftFullReportAction => '詳細レポート';

  @override
  String get craftTapRecordHint => 'タップして音読';

  @override
  String get craftRecordingLabel => '録音中…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => '正確';

  @override
  String get craftShortCompleteness => '網羅';

  @override
  String get craftShortFluency => '流暢';

  @override
  String get craftShortProsody => '韻律';

  @override
  String get craftSaveToLibraryAction => 'ライブラリに保存';

  @override
  String get craftSaveToLibrarySuccess => 'ライブラリに保存しました。';

  @override
  String get craftSaveToLibraryFailed => '音声をライブラリに保存できませんでした。';

  @override
  String get craftDownloadAudioAction => '音声をダウンロード';

  @override
  String get craftDownloadAudioSuccess => '音声をダウンロードしました。';

  @override
  String get craftDownloadAudioFailed => '音声をダウンロードできませんでした。';

  @override
  String get settingsLanguageSyncDialogTitle => '関連する言語設定も更新しますか？';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return '表示言語は母国語または学習言語と一致させる必要があります。表示言語を$displayLanguageに変更すると、母国語も$nativeLanguageに更新されます。';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return '表示言語は母国語または学習言語と一致させる必要があります。母国語を$nativeLanguageに変更すると、表示言語も$displayLanguageに更新されます。';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return '表示言語は母国語または学習言語と一致させる必要があります。学習言語を$learningLanguageに変更すると、表示言語も$displayLanguageに更新されます。';
  }

  @override
  String get settingsLanguageSyncConfirmAction => '更新する';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count クレジット/日';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count クレジット/日（無料版の $multiplier 倍）';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => '請求を管理';

  @override
  String subscriptionManageInStore(String store) {
    return '$store で管理';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return '$store 経由で請求されます。プランの変更や解約は $store で行ってください。';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return '$min～$maxか月の間で入力してください';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% ボーナス';
  }

  @override
  String get subscriptionRestorePurchases => '購入を復元';

  @override
  String get subscriptionRestorePurchasesSuccess => '購入内容を復元しました。';

  @override
  String get subscriptionRestorePurchasesEmpty => '復元できる購入履歴が見つかりませんでした。';

  @override
  String get subscriptionManageSubscription => 'サブスクリプションを管理';

  @override
  String get subscriptionPrivacyPolicy => 'プライバシーポリシー';

  @override
  String get subscriptionTermsOfUse => '利用規約';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      '現在の期間終了の 24 時間前までに解約しない限り、サブスクリプションは自動更新されます。ストアのアカウント設定からいつでも管理・解約できます。';

  @override
  String get subscriptionStoreConflictStripeActive =>
      '外部で請求される有効なサブスクリプションがあります。ストアから登録する前に管理または解約してください。';

  @override
  String get subscriptionStorePurchaseSuccess => 'サブスクリプションを更新しました。';

  @override
  String creditsPackageStoreGranted(String credits) {
    return '$credits 永久クレジットを追加しました。';
  }

  @override
  String get creditsPackageTierStarter => 'スターター';

  @override
  String get creditsPackageTierStandard => 'スタンダード';

  @override
  String get creditsPackageTierPro => 'プロパック';

  @override
  String get authDeleteAccount => 'アカウントを削除';

  @override
  String get authDeleteAccountHint => 'アカウントとクラウドデータを完全に削除します';

  @override
  String get authDeleteAccountConfirmTitle => 'アカウントを削除しますか？';

  @override
  String get authDeleteAccountConfirmMessage =>
      'アカウントとクラウドデータは完全に削除されます。この操作は取り消せません。';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      'アカウントを削除しても App Store のサブスクリプションは自動的には解約されません。今後の課金を防ぐため、Apple アカウントの設定から解約してください。';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      'アカウントを削除しても Google Play の定期購入は自動的には解約されません。今後の課金を防ぐため、Google Play の定期購入設定から解約してください。';

  @override
  String get authDeleteAccountManageAppleSubscription =>
      'App Store のサブスクリプションを管理';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'Google Play の定期購入を管理';

  @override
  String get authDeleteAccountConfirmAction => '完全に削除';

  @override
  String get authDeleteAccountSuccess => 'アカウントを削除しました';

  @override
  String get authDeleteAccountFailed => 'アカウントを削除できませんでした。もう一度お試しください。';

  @override
  String get authDeleteAccountRateLimited => '操作が多すぎます。しばらくしてからお試しください。';

  @override
  String get authDeleteAccountSessionExpired =>
      'セッションの有効期限が切れました。再度サインインしてください。';

  @override
  String get authDeleteAccountSubscriptionLinkFailed => 'サブスクリプション設定を開けませんでした。';

  @override
  String get subtitlesImportPreviewTitle => 'バイリンガル字幕のプレビュー';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
      one: '1 件',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => '学習トラックと訳文に分割';

  @override
  String get subtitlesImportSplitModeSingle => '単一トラックのままにする';

  @override
  String get subtitlesImportPrimaryLanguageLabel => '学習トラックの言語';

  @override
  String get subtitlesImportSecondaryLanguageLabel => '訳文トラックの言語';

  @override
  String get subtitlesImportSwapTracks => 'トラックを入れ替え';

  @override
  String get subtitlesImportPreviewPrimaryLabel => '学習';

  @override
  String get subtitlesImportPreviewTranslationLabel => '訳文';

  @override
  String get subtitlesImportSameLanguageError =>
      '学習トラックと訳文トラックには異なる言語を指定してください。';

  @override
  String get subtitlesImportPreviewHint =>
      '訳文行は別トラックに分離されるため、シャドーイングとディクテーションは学習トラックのみを比較します。';

  @override
  String get asrPreflightTitle => 'AI 字幕を生成しますか？';

  @override
  String asrPreflightBody(String eta, int credits) {
    return '推定時間: $eta · 推定クレジット: $credits。クラウド文字起こしのクレジットを消費します。';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return '$minutes 分の音声の字幕生成には数分（推定 $eta）かかり、約 $credits クレジットを消費する場合があります。続行しますか？';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ローカル字幕トラックを $count 件検出し、AI 文字起こしの代わりにインポートしました。',
      one: 'ローカル字幕トラックを 1 件検出し、AI 文字起こしの代わりにインポートしました。',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '約$seconds秒';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '約$minutes分';
  }

  @override
  String get importFailureTitle => 'インポートを完了できませんでした';

  @override
  String get importFailureChooseSubtitle => '字幕ファイルを選択';

  @override
  String get importFailureTrySample => 'サンプルを試す';

  @override
  String importBatchProgress(int current, int total) {
    return '$total 件中 $current 件目をインポート中…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件インポートしました',
      one: '1 件インポートしました',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return '$total 件中 $succeeded 件インポート、$failed 件失敗しました。';
  }

  @override
  String get homeSampleLaunchFailed => 'スターターサンプルを開けませんでした。';

  @override
  String get homeEntrySampleTitle => 'スターターサンプルで1文練習';

  @override
  String get homeEntrySampleHint => '厳選された3つの日常フレーズで、60秒以内に最初の発話を始められます。';

  @override
  String get homeEntryCraftTitle => 'Craft で直接話してみる';

  @override
  String get homeEntryCraftHint => 'メディアは不要です。言いたいことを自然な英語にしてすぐ練習できます。';

  @override
  String get homeEntryOwnMediaTitle => '動画・音声を読み込む';

  @override
  String get homeEntryOwnMediaHint => 'ローカルファイルや YouTube リンクを選んでシャドーイングできます。';

  @override
  String get craftFromPlayerLabel => 'プレーヤーから';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return 'プレーヤーから · $lineNumber 行目';
  }

  @override
  String get craftBackToPlayer => 'プレーヤーに戻る';

  @override
  String get craftUseBorrowedLine => 'この文を使う';

  @override
  String get playerMoreCraftCurrentLine => 'この行を Craft で練習';

  @override
  String get todayFiveOverline => '今日の5分間';

  @override
  String get todayFiveTitle => '毎日の短いスピーキングセット';

  @override
  String get todayFiveStartAction => '今日の5分を始める';

  @override
  String todayFiveLineCount(int count) {
    return '$count 文';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '昨日 $count';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '復習 $count';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '新規 $count';
  }

  @override
  String todayFiveMixSample(int count) {
    return 'サンプル $count';
  }

  @override
  String get todayFiveSampleFallbackHint => '履歴が増えるまで、厳選された3つの日常フレーズから始めましょう。';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => '昨日';

  @override
  String get todayFiveSlotStruggle => '要復習';

  @override
  String get todayFiveSlotFresh => '新規';

  @override
  String get todayFiveSlotSample => 'サンプル';

  @override
  String get todayFiveListenOnlyToggle => '聴くだけモード';

  @override
  String get todayFiveListenOnlyHint => '声を出せない時は聴いて確認し、完了にできます。';

  @override
  String get todayFiveSpeakingHint => '1〜2回声に出して読んでから次へ進みましょう。';

  @override
  String todayFivePreviousScore(int score) {
    return '前回のスコア: $score';
  }

  @override
  String get todayFiveOpenSample => 'サンプルを開く';

  @override
  String get todayFiveOpenInCraft => 'Craft で開く';

  @override
  String get todayFiveOpenInPlayer => 'プレーヤーで開く';

  @override
  String get todayFiveSkipAction => 'スキップ';

  @override
  String get todayFiveMarkDoneAction => '完了 · 次へ';

  @override
  String get todayFiveMarkListenedAction => '聴いた · 次へ';

  @override
  String get todayFiveSummaryTitle => '今日のセット完了';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return '所要時間 $elapsed。明日も続けましょう。';
  }

  @override
  String get todayFiveSummaryPracticed => '発話';

  @override
  String get todayFiveSummaryListened => '聴くだけ';

  @override
  String get todayFiveSummarySkipped => 'スキップ';

  @override
  String get todayFiveSummaryDoneAction => 'ホームに戻る';
}
