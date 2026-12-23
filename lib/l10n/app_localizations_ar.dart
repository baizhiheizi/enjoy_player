// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => 'المكتبة';

  @override
  String get librarySourceLocal => 'محلي';

  @override
  String get librarySourceCloud => 'السحابة';

  @override
  String get librarySourceCloudEyebrow => 'السحابة';

  @override
  String get librarySourceSwitchSemantics => 'مصدر المكتبة';

  @override
  String get librarySourceToggleToCloud => 'التبديل إلى السحابة';

  @override
  String get librarySourceToggleToLocal => 'التبديل إلى المحلي';

  @override
  String get homeTitle => 'الرئيسية';

  @override
  String get homeRecentMedia => 'الوسائط الأخيرة';

  @override
  String get homeGreetingMorning => 'صباح الخير';

  @override
  String get homeGreetingAfternoon => 'مساء الخير';

  @override
  String get homeGreetingEvening => 'مساء الخير';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting، $name';
  }

  @override
  String get homeEmptyTitle => 'لا توجد وسائط أخيرة';

  @override
  String get homeContinuePracticing => 'متابعة التدريب';

  @override
  String homeContinueProgressSemantics(int percent) {
    return '$percent بالمائة مكتمل';
  }

  @override
  String homeContinueOpenSemantics(String title) {
    return 'متابعة التدريب، $title';
  }

  @override
  String get homeEmptyHint => 'استورد وسائط أو أفلت ملفًا هنا للبدء.';

  @override
  String get libraryTabAudio => 'صوت';

  @override
  String get libraryTabVideo => 'فيديو';

  @override
  String get libraryEmptyAudioTitle => 'تعذّر العثور على أي صوت';

  @override
  String get libraryEmptyAudioHint => 'لا تحتوي مكتبتك على أي محتوى صوتي.';

  @override
  String get libraryEmptyVideoTitle => 'تعذّر العثور على أي فيديو';

  @override
  String get libraryEmptyVideoHint => 'لا تحتوي مكتبتك على أي محتوى فيديو.';

  @override
  String get librarySearchNoMatchesTitle => 'لا نتائج';

  @override
  String get librarySearchNoMatchesHint => 'لا شيء في مكتبتك يطابق هذا البحث.';

  @override
  String get librarySearchHint => 'بحث في المكتبة';

  @override
  String get librarySearchClear => 'مسح البحث';

  @override
  String get libraryDeleteFailed => 'تعذّرت إزالة هذا العنصر. حاول مرة أخرى.';

  @override
  String get transcriptAccessibilityTranscriptList => 'النص المكتوب';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time. $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => 'سطر التشغيل الحالي.';

  @override
  String get transcriptAccessibilityEchoRegion => 'منطقة تدريب الصدى.';

  @override
  String get transcriptAccessibilityEchoCurrentLine => 'سطر الصدى الحالي.';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تسجيل',
      many: '$count تسجيلًا',
      few: '$count تسجيلات',
      two: 'تسجيلان',
      one: 'تسجيل واحد',
      zero: 'لا توجد تسجيلات',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => 'النص غير متاح';

  @override
  String get transcriptErrorFriendlyHint =>
      'جرّب اختيار مسار ترجمة آخر أو استيراد ملف.';

  @override
  String get transcriptErrorYoutubeHint =>
      'تعذّر تحميل ترجمة هذا الفيديو. تحقّق من الاتصال وأعد المحاولة (قد لا تتوفر ترجمة لبعض الفيديوهات).';

  @override
  String get transcriptFetchingSubtitles => 'جارٍ جلب الترجمات…';

  @override
  String get asrStatusExtracting => 'جارٍ استخراج الصوت…';

  @override
  String get asrStatusUploading => 'جارٍ رفع الصوت…';

  @override
  String get asrLanguageTitle => 'اللغة المنطوقة';

  @override
  String get asrLanguageAutoDetect => 'اكتشاف اللغة تلقائيًا';

  @override
  String get asrStatusRecognizing => 'جارٍ التعرّف…';

  @override
  String get asrStatusPolling => 'جارٍ النسخ النصي…';

  @override
  String get asrStatusSaving => 'جارٍ الحفظ…';

  @override
  String get asrStatusSuccess => 'النص جاهز';

  @override
  String get asrStatusCancelled => 'أُلغي';

  @override
  String get asrErrorGeneric => 'تعذّر إنشاء النص';

  @override
  String get asrErrorFfmpegUnavailable =>
      'استخراج الصوت غير متاح على هذا الجهاز';

  @override
  String get asrErrorFfmpegUnavailableHint =>
      'ثبّت ffmpeg أو استخدم ملف فيديو آخر.';

  @override
  String get asrErrorNoAudioTrack => 'لا يحتوي هذا الملف على صوت للنسخ';

  @override
  String get asrErrorExtractionFailed => 'تعذّر استخراج الصوت. حاول مرة أخرى.';

  @override
  String get asrErrorFileTooLarge => 'هذا الملف كبير جدًا للنسخ النصي';

  @override
  String get asrErrorUnsupportedSource => 'هذا المصدر غير مدعوم';

  @override
  String get asrErrorUnsupportedMedia =>
      'صيغة الصوت هذه غير مدعومة للنسخ الطويل';

  @override
  String get asrErrorProviderTimeout => 'انتهت مهلة النسخ. حاول مرة أخرى.';

  @override
  String get asrErrorProviderRetryable => 'فشل النسخ. حاول مرة أخرى.';

  @override
  String get asrErrorByokMissing => 'أعدّ مزوّد الذكاء الاصطناعي لإنشاء نص';

  @override
  String get asrErrorByokMissingHint =>
      'افتح الإعدادات ← مزوّدو الذكاء الاصطناعي لإضافة بيانات الاعتماد.';

  @override
  String get asrErrorCreditsExhausted => 'لقد استنفدت رصيد Enjoy الخاص بك';

  @override
  String get asrErrorCreditsExhaustedHint => 'رقِّ خطتك لمواصلة إنشاء النصوص.';

  @override
  String get asrErrorProviderAuth =>
      'رفض مزوّد الذكاء الاصطناعي بيانات الاعتماد هذه. افتح الإعدادات ← مزوّدو الذكاء الاصطناعي للتحقق من مفتاحك.';

  @override
  String get asrErrorSessionExpired => 'انتهت جلستك. سجّل الدخول مرة أخرى.';

  @override
  String get asrErrorRateLimited =>
      'طلبات كثيرة جدًا. انتظر لحظة وحاول مرة أخرى.';

  @override
  String get asrErrorServiceUnavailable =>
      'خدمة النسخ غير متاحة مؤقتًا. حاول لاحقًا.';

  @override
  String get asrErrorNetwork => 'خطأ في الشبكة. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get asrErrorNoSpeech => 'لم يتم اكتشاف كلام في هذا الصوت';

  @override
  String get asrLongMediaConfirmTitle => 'قد يستغرق هذا بعض الوقت';

  @override
  String asrLongMediaConfirmBody(int minutes) {
    return 'قد يستغرق إنشاء نص لصوت مدته $minutes دقيقة عدة دقائق ويستهلك رصيدًا كبيرًا. هل تتابع؟';
  }

  @override
  String get asrLongMediaConfirmContinue => 'متابعة';

  @override
  String get asrLongMediaConfirmCancel => 'إلغاء';

  @override
  String get actionOpenFiles => 'فتح ملف (ملفات)';

  @override
  String get actionImport => 'استيراد';

  @override
  String get importFromFile => 'من ملف…';

  @override
  String get importFromYoutube => 'من رابط YouTube…';

  @override
  String get discoverTitle => 'اكتشف';

  @override
  String get discoverBrowseAction => 'تصفّح اكتشف';

  @override
  String get discoverRecommendedHeading => 'موصى به';

  @override
  String get discoverSubscriptionsHeading => 'الاشتراكات';

  @override
  String get discoverTimelineHeading => 'أحدث المقاطع';

  @override
  String get discoverSubscribeTitle => 'الاشتراك في القناة';

  @override
  String get discoverSubscribeHint => 'الصق رابط قناة YouTube أو معرّف @.';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => 'اشتراك';

  @override
  String get discoverSubscribed => 'تم الاشتراك في القناة';

  @override
  String get discoverSubscribedLabel => 'مشترك';

  @override
  String get discoverSubscribeFailed => 'تعذّر الاشتراك في تلك القناة.';

  @override
  String get discoverUnsubscribeAction => 'إلغاء الاشتراك';

  @override
  String get discoverUnsubscribed => 'تم إلغاء الاشتراك في القناة';

  @override
  String get discoverViewFeed => 'عرض الخلاصة';

  @override
  String get discoverAddToLibrary => 'إضافة إلى المكتبة';

  @override
  String get discoverAddedToLibrary => 'أُضيف إلى مكتبتك';

  @override
  String get discoverAddFailed => 'تعذّرت إضافة هذا الفيديو.';

  @override
  String get discoverInLibrary => 'في المكتبة';

  @override
  String get discoverPlay => 'تشغيل';

  @override
  String get discoverFeedEmptyTitle => 'لا فيديوهات في الخلاصة بعد';

  @override
  String get discoverFeedEmptyHint =>
      'اشترك في قناة وحدّث لتحميل أحدث المقاطع.';

  @override
  String get discoverFeedErrorTitle => 'تعذّر تحميل الخلاصة';

  @override
  String get discoverFeedErrorHint => 'تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get discoverRetry => 'إعادة المحاولة';

  @override
  String get discoverRefreshPartialFailed => 'تعذّر تحديث بعض خلاصات القنوات.';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'أي قناة',
    );
    return 'تعذّر تحديث $_temp0: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return 'تعذّر تحديث $name.';
  }

  @override
  String get discoverRecommendedLoadFailed => 'تعذّر تحميل القنوات الموصى بها.';

  @override
  String get discoverSubscriptionsLoadFailed => 'تعذّر تحميل الاشتراكات.';

  @override
  String get discoverNoSubscriptionsHint =>
      'اشترك في قناة موصى بها أو الصق رابط قناة.';

  @override
  String get discoverManageChannels => 'إدارة القنوات';

  @override
  String get discoverFilterAll => 'الكل';

  @override
  String get discoverYourChannelsHeading => 'قنواتك';

  @override
  String get discoverRecommendedAllSubscribed =>
      'أنت مشترك في جميع القنوات الموصى بها.';

  @override
  String get discoverSourceNotFound => 'تعذّر العثور على مصدر YouTube هذا.';

  @override
  String get discoverSourceUnavailable =>
      'هذا المصدر لم يعد متاحًا (محذوف أو خاص).';

  @override
  String get discoverNetworkError =>
      'لا اتصال بالإنترنت. تحقق من شبكتك وحاول مرة أخرى.';

  @override
  String get discoverWorkerError =>
      'تعذّر الوصول إلى خادم الخلاصة. حاول لاحقًا.';

  @override
  String get discoverInvalidUrl =>
      'تعذّر قراءة رابط YouTube صالح. جرّب رابط قناة أو @معرّف أو قائمة تشغيل.';

  @override
  String get discoverAlreadySubscribed => 'مشترك مسبقًا في هذا المصدر.';

  @override
  String get discoverSourceTypeChannel => 'قناة';

  @override
  String get discoverSourceTypePlaylist => 'قائمة تشغيل';

  @override
  String get youtubeImportTitle => 'استيراد فيديو YouTube';

  @override
  String get youtubeImportHint => 'الصق رابط YouTube أو معرّف فيديو';

  @override
  String get youtubeImportInvalid => 'تعذّر قراءة معرّف فيديو YouTube صالح.';

  @override
  String get youtubeImporting => 'جارٍ إضافة الفيديو…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'حساب YouTube';

  @override
  String get youtubeOpenInBrowser => 'فتح في المتصفح';

  @override
  String get youtubeLoginClose => 'إغلاق';

  @override
  String get youtubeLoginScreenTitle => 'تسجيل دخول YouTube';

  @override
  String get youtubeLogout => 'تسجيل الخروج (مسح ملفات تعريف الارتباط)';

  @override
  String get youtubeUnavailableOnDevice => 'YouTube غير متاح على هذا الجهاز.';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'بيئة تشغيل YouTube غير مثبّتة على هذا الجهاز.';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      'فشل بدء تشغيل YouTube على هذا الجهاز.';

  @override
  String get youtubeUnavailableCodecsMissing =>
      'ترميزات فيديو YouTube مفقودة على هذا الجهاز. ثبّت إضافات GStreamer (gst-plugins-good، gst-plugins-bad، gst-libav) وأعد تشغيل التطبيق.';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      'تشغيل YouTube معطّل في هذا الإصدار.';

  @override
  String get youtubeTapToPlayHint => 'انقر الفيديو للتشغيل';

  @override
  String get youtubeVideoStallRelaunch =>
      'لا تستطيع وحدة GPU هذه عرض فيديو YouTube. أعد تشغيل التطبيق لاستعادة الفيديو بالعرض البرمجي.';

  @override
  String get searchHint => 'بحث';

  @override
  String get transportRepeat => 'تكرار';

  @override
  String get transportFullscreen => 'ملء الشاشة';

  @override
  String get transportExitFullscreen => 'خروج من ملء الشاشة';

  @override
  String get transportMore => 'المزيد';

  @override
  String get transportCollapse => 'طي المشغّل';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get importMedia => 'استيراد وسائط';

  @override
  String get importingMedia => 'جارٍ استيراد الوسائط…';

  @override
  String get importMediaFailed => 'تعذّر استيراد هذا الملف.';

  @override
  String get importUnsupportedFileType =>
      'نوع الملف هذا غير مدعوم. اختر ملف صوت أو فيديو.';

  @override
  String get noMediaYet => 'لا وسائط بعد';

  @override
  String get tapImportToAdd => 'استورد صوتًا أو فيديو من شريط الأدوات.';

  @override
  String get navMainLabel => 'التنقل الرئيسي';

  @override
  String get miniPlayerMediaVideo => 'فيديو';

  @override
  String get miniPlayerMediaAudio => 'صوت';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get settingsSectionAppearance => 'المظهر';

  @override
  String get settingsAppearanceSubtitle => 'السمة تتبع إعدادات نظامك.';

  @override
  String get settingsSectionAbout => 'حول';

  @override
  String get settingsAboutSubtitle => 'Enjoy Player — نصوص محلية وقراءة ظلية.';

  @override
  String get settingsThemeRowTitle => 'السمة';

  @override
  String get settingsThemeDarkLocked => 'تتبع مظهر نظامك.';

  @override
  String get settingsThemeSystem => 'النظام';

  @override
  String get settingsThemeLight => 'فاتح';

  @override
  String get settingsThemeDark => 'داكن';

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get previousLine => 'السطر السابق';

  @override
  String get nextLine => 'السطر التالي';

  @override
  String get replayLine => 'إعادة تشغيل السطر';

  @override
  String get echoMode => 'وضع الصدى';

  @override
  String get playerListenModeTitle => 'استماع';

  @override
  String get playerDockHideText => 'إخفاء النص';

  @override
  String playerDockLinePosition(int line, int total) {
    return 'السطر $line من $total';
  }

  @override
  String get playerDockLooping => '· قيد التكرار';

  @override
  String playerDockLinesSpanPosition(int start, int end, int total) {
    return 'الأسطر $start–$end من $total';
  }

  @override
  String get exitEchoMode => 'خروج من وضع الصدى';

  @override
  String get transcript => 'النص المكتوب';

  @override
  String get transcriptNowReading => 'يُقرأ الآن';

  @override
  String get playerTranscriptResizeHint => 'اسحب لتغيير حجم لوحة النص';

  @override
  String get importSubtitle => 'استيراد الترجمة';

  @override
  String get noTranscript => 'لا نص بعد';

  @override
  String get transcriptEmptyOverline => 'النص المكتوب';

  @override
  String get transcriptEmptyGenerateDesc =>
      'انسخ الكلام في هذا العنصر نصيًا. يستخدم الرصيد.';

  @override
  String get transcriptEmptyExtractDesc =>
      'استخدم مسارات الترجمة داخل الملف، إن وجدت.';

  @override
  String get transcriptEmptyImportDesc => 'استورد ملف .srt أو .vtt واختر لغته.';

  @override
  String get importSrtOrVtt => 'استورد ملف .srt أو .vtt.';

  @override
  String get loading => 'جارٍ التحميل…';

  @override
  String get error => 'خطأ';

  @override
  String get playerOpenGenericError => 'تعذّر فتح هذا العنصر.';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => 'السرعة';

  @override
  String get volume => 'مستوى الصوت';

  @override
  String get transportMute => 'كتم';

  @override
  String get transportUnmute => 'إلغاء الكتم';

  @override
  String get repeatNone => 'التكرار متوقف';

  @override
  String get repeatSegment => 'تكرار المقطع';

  @override
  String get settingsPlaceholder => 'ستظهر تفضيلات المشغّل هنا.';

  @override
  String get subtitles => 'الترجمات';

  @override
  String get subtitlesPrimary => 'الأساسي';

  @override
  String get subtitlesTranslation => 'الترجمة (اختياري)';

  @override
  String get subtitlesNone => 'لا شيء';

  @override
  String get subtitlesNotSelected => 'غير محدد';

  @override
  String get subtitlesImportFile => 'استيراد ملف ترجمة…';

  @override
  String get subtitlesDeleteTrack => 'حذف المسار';

  @override
  String get importSubtitleSuccess => 'تم استيراد الترجمة';

  @override
  String get noTranscriptHint =>
      'أضف ملف ترجمة، أو استخرج الترجمة المدمجة، أو أنشئ نصًا بالذكاء الاصطناعي.';

  @override
  String get noTranscriptHintRemote =>
      'تُحمَّل ترجمات السحابة تلقائيًا عند توفرها. افتح قائمة CC للتحديث.';

  @override
  String get transcriptEmptyExtract => 'استخراج';

  @override
  String get transcriptEmptyAddSubtitle => 'إضافة ترجمة';

  @override
  String get transcriptEmptyGenerate => 'نص الذكاء الاصطناعي';

  @override
  String get subtitlesGenerate => 'نص الذكاء الاصطناعي';

  @override
  String get subtitlesRegenerate => 'إعادة إنشاء النص';

  @override
  String get subtitlesExtractEmbedded => 'استخراج الترجمات المدمجة';

  @override
  String get subtitlesRefreshCloud => 'تحديث النصوص من السحابة';

  @override
  String get subtitlesImportLanguageTitle => 'لغة الترجمة';

  @override
  String get subtitlesImportLanguageHint =>
      'رمز BCP-47 (مثل en، zh-TW). استخدم und إذا لم تعرف.';

  @override
  String get subtitlesImportLanguageFieldLabel => 'رمز اللغة';

  @override
  String get subtitlesProviderOfficial => 'رسمي';

  @override
  String get subtitlesProviderAuto => 'تلقائي';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => 'مستخدم';

  @override
  String get subtitlesAutoTranslate => 'ترجمة تلقائية';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return 'إلى $language';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => 'إعادة ترجمة هذا السطر';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      'تغيّرت الترجمة الأساسية. ستعيد الترجمة التلقائية البناء من الأساسي الجديد.';

  @override
  String get subtitlesAutoTranslateLineFailed => 'تعذّرت ترجمة هذا السطر';

  @override
  String get subtitlesAutoTranslatePendingLine => 'جارٍ الترجمة…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut =>
      'سجّل الدخول لاستخدام الترجمة التلقائية.';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      'الترجمة التلقائية غير لازمة عندما تطابق لغتك الأم الترجمة الأساسية.';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary =>
      'اختر ترجمة أساسية أولًا.';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      'رصيد غير كافٍ للترجمة. تحقق من اشتراكك.';

  @override
  String get subtitlesExtractNoTracks =>
      'لا مسارات ترجمة مدمجة في هذا الملف (فيديو وصوت فقط). إذا كان لديك ملف .srt أو .vtt منفصل، استخدم استيراد ملف.';

  @override
  String subtitlesExtractedCount(int count) {
    return 'تم استخراج $count مسار ترجمة.';
  }

  @override
  String get subtitlesRefreshDone => 'تم تحديث النصوص من السحابة.';

  @override
  String get transcriptDownloadDialogTitle => 'تنزيل النص';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'ملف ترجمة SubRip (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'ملف ترجمة WebVTT (.vtt)';

  @override
  String get transcriptDownloadEmpty => 'لا نص لتنزيله بعد.';

  @override
  String get transcriptDownloadSuccess => 'تم تنزيل النص.';

  @override
  String get transcriptDownloadError => 'تعذّر تنزيل النص.';

  @override
  String get subtitlesNoPlayableUri =>
      'تعذّر العثور على ملف قابل للتشغيل لهذا العنصر.';

  @override
  String get expandEchoBackward => 'توسيع الصدى للخلف';

  @override
  String get expandEchoForward => 'توسيع الصدى للأمام';

  @override
  String get shrinkEchoBackward => 'تقليص الصدى للخلف';

  @override
  String get shrinkEchoForward => 'تقليص الصدى للأمام';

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
  String get shadowReadingTitle => 'القراءة الظلية';

  @override
  String get shadowReadingHint =>
      'تدرّب على النطق مع هذا المقطع. سجّل صوتك وقارن النبرة بالمرجع.';

  @override
  String get shadowReadingReferenceSnippet => 'المرجع';

  @override
  String get pitchContourTitle => 'منحنى النبرة';

  @override
  String get pitchContourError => 'تعذّر تحليل نبرة هذا المقطع.';

  @override
  String get pitchContourWaveform => 'الموجة الصوتية';

  @override
  String get pitchContourReference => 'النبرة الأصلية';

  @override
  String get pitchContourUser => 'نبرتك';

  @override
  String get pitchContourAnalyzing => 'جارٍ تحليل النبرة…';

  @override
  String get shadowRecordingExisting => 'المحاولات المحفوظة';

  @override
  String get shadowRecordingEmpty => 'لا تسجيلات لهذا المقطع بعد.';

  @override
  String get shadowRecordingTake => 'محاولة';

  @override
  String get shadowTakesLabel => 'محاولات';

  @override
  String get shadowTakesEmptyPrefix => 'لا تسجيلات لهذا المقطع بعد. اضغط';

  @override
  String get shadowTakesEmptySuffix => 'وقلها بعده.';

  @override
  String get shadowRecordingPlay => 'تشغيل';

  @override
  String get shadowRecordingPause => 'إيقاف مؤقت';

  @override
  String get shadowRecordingChooseTake => 'تبديل المحاولة';

  @override
  String get shadowRecordingDelete => 'حذف';

  @override
  String get shadowRecordingDeleteConfirmTitle => 'حذف هذه المحاولة؟';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return 'سيتم حذف $takeLabel نهائيًا. لا يمكن التراجع.';
  }

  @override
  String get shadowRecordingRecord => 'تسجيل';

  @override
  String get shadowRecordingStop => 'إيقاف';

  @override
  String get shadowRecordingMicDenied => 'إذن الميكروفون مطلوب للتسجيل.';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return 'تعذّر حفظ التسجيل: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint =>
      'اختر Enjoy AI أو استخدم مفاتيح API الخاصة بك.';

  @override
  String get settingsAiProvidersTileTitle => 'مزوّدو الذكاء الاصطناعي';

  @override
  String get settingsAiProvidersTileSubtitle =>
      'Enjoy AI افتراضيًا، أو استخدم مفاتيحك لكل ميزة';

  @override
  String get settingsAiProvidersTitle => 'مزوّدو الذكاء الاصطناعي';

  @override
  String get settingsAiProvidersSubtitle =>
      'اضبط كيف يستدعي Enjoy Player الذكاء الاصطناعي لكل ميزة.';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'تُخزَّن مفاتيح API بأمان على هذا الجهاز فقط ولا تُزامَن أبدًا إلى سحابة Enjoy.';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => 'مفتاح API الخاص بك';

  @override
  String get settingsAiProvidersModalityLlm => 'نماذج اللغة';

  @override
  String get settingsAiProvidersModalityLlmHint =>
      'المحادثة والترجمة والقاموس والترجمة السياقية';

  @override
  String get settingsAiProvidersModalityAsr => 'التعرف على الكلام';

  @override
  String get settingsAiProvidersModalityAsrHint => 'نسخ الصوت إلى نص';

  @override
  String get settingsAiProvidersModalityTts => 'تحويل النص إلى كلام';

  @override
  String get settingsAiProvidersModalityTtsHint => 'تركيب صوت منطوق من نص';

  @override
  String get settingsAiProvidersModalityAssessment => 'تقييم النطق';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'تقييم محاولات القراءة الظلية بـ Azure Speech';

  @override
  String get settingsAiProvidersLlmSpecLabel => 'البروتوكول';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'متوافق مع OpenAI';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'متوافق مع Anthropic';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'متوافق مع Google';

  @override
  String get settingsAiProvidersPresetsLabel => 'الإعدادات المسبقة';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'رابط الأساس';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'مفتاح API';

  @override
  String get settingsAiProvidersApiKeyExistingHint =>
      'اتركه فارغًا للاحتفاظ بالمفتاح المحفوظ';

  @override
  String get settingsAiProvidersShowApiKey => 'إظهار مفتاح API';

  @override
  String get settingsAiProvidersHideApiKey => 'إخفاء مفتاح API';

  @override
  String get settingsAiProvidersModelLabel => 'النموذج';

  @override
  String get settingsAiProvidersFetchModels => 'جلب النماذج';

  @override
  String get settingsAiProvidersFetchedModelsLabel => 'النماذج المجلوبة';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      'تعذّر جلب النماذج. تحقق من رابط الأساس ومفتاح API.';

  @override
  String get settingsAiProvidersFetchModelsEmpty =>
      'لم تُعد نماذج من نقطة النهاية هذه.';

  @override
  String get settingsAiProvidersSave => 'حفظ';

  @override
  String get settingsAiProvidersSaveSuccess =>
      'تم حفظ إعدادات مزوّد الذكاء الاصطناعي.';

  @override
  String get settingsAiProvidersRemoveByok => 'إزالة BYOK';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'إزالة بيانات اعتماد BYOK؟';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      'هذا يحذف مفتاح API المحفوظ على هذا الجهاز ويعيد الميزة إلى Enjoy AI.';

  @override
  String get settingsAiProvidersRemoveByokSuccess =>
      'تمت إزالة بيانات اعتماد BYOK.';

  @override
  String get settingsAiProvidersCancel => 'إلغاء';

  @override
  String get settingsAiProvidersComingSoon => 'إعداد BYOK لهذه الميزة قريبًا.';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel =>
      'مفتاح اشتراك Azure';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'منطقة Azure';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => 'المورّد';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'نموذج Whisper';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'نموذج TTS';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => 'تحرير المفتاح';

  @override
  String byokNotConfiguredMessage(String modality) {
    return 'تم اختيار BYOK لـ $modality، لكن لا مفتاح API محفوظ على هذا الجهاز.';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      'افتح الإعدادات ← مزوّدو الذكاء الاصطناعي لإضافة مفتاحك.';

  @override
  String get byokValidationApiKeyRequired => 'مفتاح API مطلوب.';

  @override
  String get byokValidationBaseUrlRequired => 'رابط الأساس مطلوب.';

  @override
  String get byokValidationBaseUrlInvalid =>
      'يجب أن يكون رابط الأساس نقطة نهاية HTTPS عامة.';

  @override
  String get byokValidationModelRequired => 'النموذج مطلوب.';

  @override
  String get byokValidationRegionRequired => 'منطقة Azure مطلوبة.';

  @override
  String get byokValidationApiSpecRequired => 'إعداد البروتوكول غير مكتمل.';

  @override
  String get byokValidationAzureKindRequired =>
      'BYOK التقييم يتطلب Azure Speech.';

  @override
  String get settingsSectionRecording => 'التسجيل';

  @override
  String get settingsSectionRecordingHint =>
      'الميكروفون المستخدم لمحاولات القراءة الظلية.';

  @override
  String get settingsTranscriptEnrichmentTitle => 'إثراء توقيتات كلمات Craft';

  @override
  String get settingsTranscriptEnrichmentSubtitle =>
      'عند التشغيل، يحفظ Craft أوقات الكلمات والأصوات من المحاذاة على الجهاز. الإيقاف (الافتراضي) يبقي توقيتات أسطر التوليف الحالية.';

  @override
  String get settingsTranscriptKaraokeTitle => 'تمييز الكلمة الحالية';

  @override
  String get settingsTranscriptKaraokeSubtitle =>
      'ميّز الكلمة المنطوقة عند وجود توقيتات كلمات.';

  @override
  String get settingsTranscriptIpaOverlayTitle => 'إظهار النطق (IPA)';

  @override
  String get settingsTranscriptIpaOverlaySubtitle =>
      'أظهر IPA تحت الكلمات؛ انقر للتشغيل.';

  @override
  String get transcriptDisplaySettingsTitle => 'عرض النص';

  @override
  String get transcriptIpaUnavailableHint => 'أنشئ النطق أولًا.';

  @override
  String get transcriptKaraokeUnavailableHint => 'أنشئ توقيتات الكلمات أولًا.';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      'الكاريوكي يحتاج توقيتات كلمات من ملف محلي.';

  @override
  String get transcriptEnrichOwnedTitle => 'إنشاء توقيتات الكلمات والنطق';

  @override
  String get transcriptEnrichOwnedSubtitle =>
      'يستخدم صوت هذا العنصر. التشغيل يبقى متاحًا.';

  @override
  String get transcriptEnrichYoutubeTitle => 'إنشاء النطق';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      'يبقى الكاريوكي غير متاح. الفيديو غير منزَّل.';

  @override
  String get transcriptEnrichCancel => 'إلغاء الإنشاء';

  @override
  String get transcriptEnrichRetry => 'محاولة الإنشاء مرة أخرى';

  @override
  String get transcriptEnrichFailed => 'تعذّر الإنشاء. انقر للمحاولة مرة أخرى.';

  @override
  String get transcriptEnrichWorking => 'جارٍ الإنشاء…';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed من $total';
  }

  @override
  String get settingsRecordingMicTitle => 'الميكروفون';

  @override
  String settingsRecordingMicAuto(String label) {
    return 'تلقائي · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => 'تلقائي · افتراضي النظام';

  @override
  String get settingsRecordingMicAutoShort => 'تلقائي';

  @override
  String get settingsRecordingMicEmpty => 'لم يتم اكتشاف ميكروفونات';

  @override
  String get settingsRecordingMicAutoOption =>
      'تلقائي (تجاهل الميكروفونات الافتراضية)';

  @override
  String get settingsRecordingMicDialogTitle => 'اختر الميكروفون';

  @override
  String get shadowRecordingSilentWarning =>
      'لم يتم اكتشاف إشارة ميكروفون. افتح الإعدادات ← التسجيل لاختيار ميكروفون آخر.';

  @override
  String get shadowRecordingPlaybackFailed => 'تعذّر تشغيل هذه المحاولة.';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+$seconds ثانية فوق الهدف';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return 'مرّت $elapsed ثانية من هدف $target ثانية';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed ث / $target ث';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed ث';
  }

  @override
  String get shadowRecordingFileNotFound => 'لم يتم العثور على ملف التسجيل.';

  @override
  String get hotkeysTitle => 'اختصارات لوحة المفاتيح';

  @override
  String get hotkeysHintFooter => 'اضغط Shift+/ (?) لفتح هذه القائمة.';

  @override
  String get hotkeysCustomizedBadge => 'مخصص';

  @override
  String get hotkeysSectionKeyboard => 'اختصارات لوحة المفاتيح';

  @override
  String get hotkeysResetBinding => 'إعادة تعيين';

  @override
  String get hotkeysResetAll => 'إعادة تعيين جميع الاختصارات';

  @override
  String get hotkeysResetAllConfirmTitle => 'إعادة تعيين جميع الاختصارات؟';

  @override
  String get hotkeysResetAllConfirmMessage =>
      'هذا يعيد كل اختصار إلى ربطه الافتراضي. لا يمكن التراجع عن الروابط المخصصة.';

  @override
  String get hotkeysCaptureTitle => 'اضغط الاختصار الجديد';

  @override
  String get hotkeysCaptureHint => 'اضغط تركيبة مفاتيح. Escape للإلغاء.';

  @override
  String get hotkeysConflictError => 'هذا الاختصار مستخدم مسبقًا.';

  @override
  String get hotkeysScopeGlobal => 'عام';

  @override
  String get hotkeysScopePlayer => 'المشغّل';

  @override
  String get hotkeysScopeLibrary => 'المكتبة';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => 'نافذة';

  @override
  String get hotkeysDescHelp => 'إظهار اختصارات لوحة المفاتيح';

  @override
  String get hotkeysDescSearch => 'فتح البحث';

  @override
  String get hotkeysDescSettings => 'فتح الإعدادات';

  @override
  String get hotkeysDescCraft => 'فتح Craft';

  @override
  String get hotkeysDescTogglePlay => 'تشغيل / إيقاف مؤقت';

  @override
  String get hotkeysDescToggleExpand => 'تبديل توسيع/طي المشغّل';

  @override
  String get hotkeysDescToggleFullscreen => 'تبديل ملء الشاشة';

  @override
  String get hotkeysDescPrevLine => 'تشغيل السطر السابق';

  @override
  String get hotkeysDescNextLine => 'تشغيل السطر التالي';

  @override
  String get hotkeysDescReplayLine => 'إعادة تشغيل السطر الحالي';

  @override
  String get hotkeysDescToggleEchoMode => 'تبديل وضع الصدى';

  @override
  String get hotkeysDescToggleBlurPractice => 'إملاء (إخفاء النص)';

  @override
  String get hotkeysDescToggleRecording => 'بدء/إيقاف التسجيل';

  @override
  String get hotkeysDescToggleAssessment => 'إظهار/إخفاء تقييم النطق';

  @override
  String get hotkeysDescTogglePitchContour => 'إظهار/إخفاء منحنى النبرة';

  @override
  String get hotkeysDescPlayRecording => 'تشغيل/إيقاف التسجيل';

  @override
  String get hotkeysDescSlowDown => 'إبطاء سرعة التشغيل';

  @override
  String get hotkeysDescSpeedUp => 'تسريع سرعة التشغيل';

  @override
  String get hotkeysDescExpandEchoBackward => 'إضافة السطر أعلاه إلى التكرار';

  @override
  String get hotkeysDescExpandEchoForward => 'إضافة السطر أدناه إلى التكرار';

  @override
  String get hotkeysDescShrinkEchoBackward => 'إسقاط أول سطر من التكرار';

  @override
  String get hotkeysDescShrinkEchoForward => 'إسقاط آخر سطر من التكرار';

  @override
  String get hotkeysDescLibrarySearch => 'التركيز على البحث';

  @override
  String get hotkeysDescCloseModal =>
      'إغلاق التراكب، أو الخروج من ملء الشاشة، أو إلغاء التسجيل';

  @override
  String get assessmentTitle => 'تقييم النطق';

  @override
  String get assessmentDescription => 'تقييم مفصّل لقراءتك.';

  @override
  String get assessmentRun => 'تشغيل تقييم النطق';

  @override
  String get assessmentView => 'عرض تقييم النطق';

  @override
  String get assessmentReassess => 'إعادة التقييم';

  @override
  String get assessmentScoring => 'جارٍ التقييم…';

  @override
  String get assessmentScoreAction => 'النتيجة';

  @override
  String get assessmentOverallScore => 'النتيجة العامة';

  @override
  String get assessmentAccuracy => 'الدقة';

  @override
  String get assessmentCompleteness => 'الاكتمال';

  @override
  String get assessmentFluency => 'الطلاقة';

  @override
  String get assessmentProsody => 'العروض';

  @override
  String get assessmentPronunciationAnalysis => 'تحليل النطق';

  @override
  String get assessmentAccuracyScore => 'نتيجة الدقة';

  @override
  String get assessmentSyllables => 'المقاطع';

  @override
  String get assessmentPhonemes => 'الأصوات';

  @override
  String get assessmentNoRecording => 'ملف التسجيل مفقود أو فارغ.';

  @override
  String get assessmentNoResultSummary => 'لا نتائج مفصّلة لهذه المحاولة.';

  @override
  String assessmentRunFailed(String reason) {
    return 'تعذّر تشغيل التقييم: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => 'حذف';

  @override
  String get assessmentErrorTypeInsertion => 'إدراج';

  @override
  String get assessmentErrorTypeMispronunciation => 'نطق خاطئ';

  @override
  String get assessmentErrorTypeUnexpectedBreak => 'توقف غير متوقع';

  @override
  String get assessmentErrorTypeMissingBreak => 'توقف مفقود';

  @override
  String get assessmentErrorTypeMonotone => 'رتيب';

  @override
  String get assessmentErrorTypeCorrect => 'صحيح';

  @override
  String get assessmentErrorExplOmission =>
      'كانت هذه الكلمة متوقعة لكن لم تُكتشف.';

  @override
  String get assessmentErrorExplInsertion =>
      'تم اكتشاف كلمة إضافية لم تكن في المرجع.';

  @override
  String get assessmentErrorExplMispronunciation =>
      'ربما نُطقت هذه الكلمة بشكل خاطئ.';

  @override
  String get assessmentErrorExplUnexpectedBreak =>
      'تم اكتشاف توقف غير متوقع قبل هذه الكلمة.';

  @override
  String get assessmentErrorExplMissingBreak =>
      'لم يُكتشف التوقف المتوقع قبل هذه الكلمة.';

  @override
  String get assessmentErrorExplMonotone => 'كان تنوّع النبرة أقل من المتوقع.';

  @override
  String get assessmentErrorExplCorrect => 'لم تُكتشف مشكلات لهذه الكلمة.';

  @override
  String get assessmentEmptyReference => 'نص المرجع فارغ.';

  @override
  String get assessmentInvalidStored => 'تعذّرت قراءة بيانات التقييم المحفوظة.';

  @override
  String get authSignInTitle => 'مرحبًا بك في Enjoy';

  @override
  String get authSignInSubtitle =>
      'سجّل الدخول لمزامنة مكتبتك وتتبّع تقدم تعلمك ومتابعة من حيث توقفت.';

  @override
  String get authBrandHeadline => 'أولًا الصوت الأصلي. ثم صوتك.';

  @override
  String get authBrandBody =>
      'استمع سطرًا بسطر، وردّد كل جملة، واسمع مدى قربك.';

  @override
  String get authSignInCta => 'متابعة';

  @override
  String get authContinueWithGoogle => 'المتابعة مع Google';

  @override
  String get authContinueWithApple => 'المتابعة مع Apple';

  @override
  String get authContinueWithEmail => 'المتابعة بالبريد الإلكتروني';

  @override
  String get authOtherSignInOptions => 'خيارات دخول أخرى';

  @override
  String get authOrDivider => 'أو';

  @override
  String get authEmailPrompt => 'سنرسل رمزًا لمرة واحدة إلى بريدك الإلكتروني.';

  @override
  String get authEmailLabel => 'البريد الإلكتروني';

  @override
  String get authEmailInvalid => 'أدخل عنوان بريد إلكتروني صالحًا.';

  @override
  String get authSendOtp => 'إرسال الرمز';

  @override
  String get authOtpTitle => 'أدخل رمز التحقق';

  @override
  String authOtpSentTo(String email) {
    return 'أُرسل الرمز إلى $email';
  }

  @override
  String get authOtpLabel => 'رمز من 6 أرقام';

  @override
  String get authOtpInputSemantics => 'رمز مرور لمرة واحدة';

  @override
  String get authVerifyOtp => 'تحقق';

  @override
  String get authOtpResend => 'إعادة إرسال الرمز';

  @override
  String authOtpResendIn(int seconds) {
    return 'إعادة الإرسال خلال $seconds ث';
  }

  @override
  String get authChangeEmail => 'تغيير البريد الإلكتروني';

  @override
  String get authOtpResumeTitle => 'إنهاء تسجيل الدخول';

  @override
  String authOtpResumeSubtitle(String email) {
    return 'أدخل رمز التحقق المرسل إلى $email';
  }

  @override
  String get authOtpResumeAction => 'متابعة التحقق';

  @override
  String get authWebSignInWaiting => 'أكمل تسجيل الدخول في متصفحك…';

  @override
  String get authWaitingForApproval => 'جارٍ إنهاء تسجيل الدخول…';

  @override
  String get authCancel => 'إلغاء';

  @override
  String get authSignedInSuccess => 'تم تسجيل الدخول بنجاح';

  @override
  String get authReloadSignInPage => 'إعادة تحميل صفحة الدخول';

  @override
  String get authOpenInSystemBrowser => 'فتح في متصفح النظام';

  @override
  String get authSignOut => 'تسجيل الخروج';

  @override
  String get profileTitle => 'الملف الشخصي';

  @override
  String get profileRefreshTooltip => 'تحديث الملف الشخصي';

  @override
  String get profileFieldName => 'اسم المستخدم';

  @override
  String get profileFieldEmail => 'البريد الإلكتروني';

  @override
  String get profileFieldEnjoyId => 'معرّف Enjoy';

  @override
  String get profileFieldMixinId => 'معرّف Mixin';

  @override
  String get profileMixinNotLinked => 'غير مرتبط';

  @override
  String get profileEditTitle => 'تحرير الملف الشخصي';

  @override
  String get profileEditEntry => 'تحرير الملف الشخصي';

  @override
  String get profileEditEntryHint =>
      'اسم المستخدم والصورة الرمزية ومعرّفات الحساب';

  @override
  String get profileChangeAvatar => 'تغيير الصورة الرمزية';

  @override
  String get profileAvatarTooLarge =>
      'يجب أن تكون الصورة الرمزية 2 ميغابايت أو أصغر';

  @override
  String get profileAvatarUnsupportedType =>
      'يجب أن تكون الصورة الرمزية JPEG أو PNG أو WebP';

  @override
  String get profileAvatarEmpty => 'اختر صورة للرفع';

  @override
  String get profileAvatarUploadFailed =>
      'تعذّر رفع الصورة الرمزية. حاول مرة أخرى.';

  @override
  String get profileCopied => 'تم النسخ';

  @override
  String get profileFieldGoal => 'الهدف اليومي (بالدقائق)';

  @override
  String get profileFieldLearningLanguage => 'لغة التعلم';

  @override
  String get profileFieldNativeLanguage => 'اللغة الأم';

  @override
  String get profileFieldRequired => 'مطلوب';

  @override
  String get profileSave => 'حفظ';

  @override
  String get profileSaveSuccess => 'تم حفظ الملف الشخصي';

  @override
  String get profileSubscriptionFree => 'مجاني';

  @override
  String get profileSubscriptionPro => 'Pro';

  @override
  String profileCreditsAvailable(String available, String limit) {
    return 'رصيد اليوم: $available / $limit';
  }

  @override
  String get profileStatTodayTitle => 'اليوم';

  @override
  String get profileStatWeekTitle => 'هذا الأسبوع';

  @override
  String get profileStatMonthTitle => 'هذا الشهر';

  @override
  String get profileSectionPractice => 'التدريب';

  @override
  String get profileSectionPracticeHint => 'وقت التدريب المزامَن من حسابك';

  @override
  String get profileCreditsUsageTile => 'استخدام الرصيد';

  @override
  String get profileCreditsUsageSubtitle =>
      'عرض استهلاك رصيد الذكاء الاصطناعي من حسابك';

  @override
  String get profileSectionAccount => 'الحساب';

  @override
  String get profileSectionAccountHint => 'رصيد يومي وسجل الاستخدام';

  @override
  String get profileSectionPreferences => 'التفضيلات';

  @override
  String get profileSectionPreferencesHint => 'الهدف اليومي وإعدادات اللغة';

  @override
  String get profileSignOutConfirmTitle => 'تسجيل الخروج؟';

  @override
  String get profileSignOutConfirmMessage =>
      'ستحتاج إلى تسجيل الدخول مرة أخرى للمزامنة واستخدام ميزات الذكاء الاصطناعي.';

  @override
  String get profileSubscriptionTile => 'الاشتراك';

  @override
  String get profileSubscriptionSubtitle => 'عرض خطتك والترقية إلى Pro';

  @override
  String get subscriptionTitle => 'الاشتراك';

  @override
  String get subscriptionDescription => 'إدارة خطة اشتراكك ومزايا Pro.';

  @override
  String get subscriptionErrorLoading => 'فشل تحميل حالة الاشتراك';

  @override
  String get subscriptionStatusCardTitle => 'حالة الاشتراك';

  @override
  String get subscriptionCurrentPlan => 'الخطة الحالية';

  @override
  String get subscriptionStatusTier => 'الفئة';

  @override
  String get subscriptionStatusActive => 'الحالة';

  @override
  String get subscriptionActive => 'نشط';

  @override
  String get subscriptionInactive => 'غير نشط';

  @override
  String get subscriptionStatusExpiration => 'الانتهاء';

  @override
  String get subscriptionNeverExpires => 'لا ينتهي أبدًا';

  @override
  String subscriptionExpiresOn(String date) {
    return 'ينتهي في $date';
  }

  @override
  String get subscriptionStatusCreditsLimit => 'حد الرصيد اليومي';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count رصيد';
  }

  @override
  String get subscriptionTierComparisonTitle => 'اختر خطتك';

  @override
  String get subscriptionTierFreeName => 'مجاني';

  @override
  String get subscriptionTierFreeDescription => 'مثالي للاستخدام الخفيف';

  @override
  String get subscriptionTierFreePrice => 'مجاني';

  @override
  String get subscriptionTierLiteName => 'Lite';

  @override
  String get subscriptionTierLiteDescription => 'للمتعلّمين يوميًا';

  @override
  String get subscriptionTierProName => 'Pro';

  @override
  String get subscriptionTierProDescription => 'للمتعلّمين الجادين';

  @override
  String get subscriptionFeatureTranslation => 'الترجمة';

  @override
  String get subscriptionFeatureSmartTranslation => 'ترجمة ذكية';

  @override
  String get subscriptionFeatureDictionary => 'القاموس';

  @override
  String get subscriptionFeatureAsr => 'التعرف على الكلام';

  @override
  String get subscriptionFeatureTts => 'تركيب الكلام';

  @override
  String get subscriptionFeatureAssessment => 'تقييم النطق';

  @override
  String get subscriptionFeaturePaidFlashcards => 'تنزيل بطاقات المفردات';

  @override
  String get subscriptionFeaturePaidMoreComing => 'ميزات إضافية قادمة';

  @override
  String get subscriptionUpgrade => 'الترقية إلى Pro';

  @override
  String get subscriptionUpgradeShort => 'ترقية';

  @override
  String get subscriptionRecommendedPlan => 'موصى به';

  @override
  String get subscriptionExtend => 'تمديد الاشتراك';

  @override
  String get subscriptionPurchaseTitle => 'شراء اشتراك Pro';

  @override
  String get subscriptionPurchaseSelectDuration => 'اختر المدة';

  @override
  String get subscriptionPurchaseDuration => 'المدة';

  @override
  String get subscriptionPurchaseOneMonth => 'شهر واحد';

  @override
  String get subscriptionPurchaseOneSeason => 'فصل واحد';

  @override
  String get subscriptionPurchaseOneYear => 'سنة واحدة';

  @override
  String get subscriptionPurchaseCustomDuration => 'مخصص';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => 'عدد الأشهر';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => 'أدخل بين 1 و12 شهرًا';

  @override
  String subscriptionPurchaseMonths(int count) {
    return '$count شهر';
  }

  @override
  String get subscriptionPurchasePaymentMethod => 'طريقة الدفع';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => 'عملات رقمية';

  @override
  String get subscriptionPaymentMethodCard => 'بطاقة';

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
  String get subscriptionPaymentMethodAndMore => 'والمزيد';

  @override
  String get subscriptionTotalPriceLabel => 'المجموع';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => 'المتابعة للدفع';

  @override
  String get subscriptionRedirectingToPayment => 'جارٍ التحويل للدفع…';

  @override
  String get subscriptionPaymentUrlMissing => 'رابط الدفع غير متاح';

  @override
  String get subscriptionPaymentLaunchFailed => 'تعذّر فتح صفحة الدفع';

  @override
  String get subscriptionPurchaseFailed => 'فشل الشراء';

  @override
  String get subscriptionMobilePurchaseTitle => 'شراء الجوال قريبًا';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'الشراء داخل التطبيق على iOS وAndroid غير متاح بعد. إذا كان لديك Pro مسبقًا من الويب أو تطبيق سطح المكتب، فستظهر حالتك أعلاه.';

  @override
  String get subscriptionCreditsLimitMessage =>
      'تم الوصول إلى حد رصيد الذكاء الاصطناعي. رقِّ لحدود أعلى.';

  @override
  String get subscriptionViewPlans => 'عرض الخطط';

  @override
  String get subscriptionUpgradedToPro => 'أنت الآن Pro — استمتع!';

  @override
  String get subscriptionVerifyingUpgrade => 'جارٍ التحقق من ترقيتك…';

  @override
  String get subscriptionVerifyTimeout =>
      'تعذّر تأكيد ترقيتك بعد — سنستمر في التحقق في الخلفية.';

  @override
  String get creditsUsageTitle => 'استخدام الرصيد';

  @override
  String get creditsUsageDescription =>
      'سجلات فحوصات الرصيد على عامل Enjoy AI (تواريخ UTC).';

  @override
  String get creditsUsageStartDate => 'تاريخ البدء';

  @override
  String get creditsUsageEndDate => 'تاريخ الانتهاء';

  @override
  String get creditsUsageServiceType => 'الخدمة';

  @override
  String get creditsUsageClearFilters => 'مسح المرشحات';

  @override
  String get creditsUsageError => 'تعذّر تحميل الاستخدام';

  @override
  String get creditsUsageErrorDescription =>
      'تحقق من شبكتك ورابط أساس AI API في الإعدادات.';

  @override
  String get creditsUsageRetry => 'إعادة المحاولة';

  @override
  String get creditsUsageNoRecords => 'لا سجلات';

  @override
  String get creditsUsageNoRecordsWithFilters =>
      'جرّب تغيير المرشحات أو مسحها.';

  @override
  String get creditsUsageNoRecordsDescription =>
      'سيظهر الاستخدام هنا بعد استخدام ميزات الذكاء الاصطناعي وأنت مسجّل الدخول.';

  @override
  String get creditsUsageTableDate => 'التاريخ';

  @override
  String get creditsUsageTableTime => 'الوقت';

  @override
  String get creditsUsageTableService => 'الخدمة';

  @override
  String get creditsUsageTableTier => 'الفئة';

  @override
  String get creditsUsageTableRequired => 'مطلوب';

  @override
  String get creditsUsageTableUsedBefore => 'المستخدم قبل';

  @override
  String get creditsUsageTableUsedAfter => 'المستخدم بعد';

  @override
  String get creditsUsageTableStatus => 'الحالة';

  @override
  String get creditsUsageAllowed => 'مسموح';

  @override
  String get creditsUsageDenied => 'مرفوض';

  @override
  String creditsUsagePageInfo(int page) {
    return 'صفحة $page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return 'يُعرض $count';
  }

  @override
  String get creditsUsagePrevious => 'السابق';

  @override
  String get creditsUsageNext => 'التالي';

  @override
  String get creditsServiceTypeAll => 'الكل';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => 'الترجمة';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => 'التقييم';

  @override
  String get settingsSectionSyncHint =>
      'قائمة الرفع وحالة عدم الاتصال والمزامنة اليدوية';

  @override
  String get settingsSectionAppearanceLanguageHint =>
      'السمة واللغات التي تقرأها وتتعلمها وتتحدثها';

  @override
  String get hotkeysSectionKeyboardHint => 'مرجع الاختصارات وتخصيصها';

  @override
  String get settingsSectionAdvancedHint =>
      'نقاط نهاية API والمفاتيح التجريبية';

  @override
  String get settingsSectionDeveloperHint => 'التشخيصات والأدوات الداخلية';

  @override
  String get settingsSectionAboutHint => 'الإصدار والتراخيص والروابط';

  @override
  String get settingsSectionSync => 'مزامنة السحابة';

  @override
  String get syncSettingsTileTitle => 'حالة المزامنة';

  @override
  String get syncSettingsTileSubtitleSignedOut =>
      'سجّل الدخول لمزامنة المكتبة والتسجيلات';

  @override
  String get syncSettingsTileSubtitleUpToDate => 'محدَّث';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable بانتظار · $failed فشل';
  }

  @override
  String get syncScreenTitle => 'حالة المزامنة';

  @override
  String get syncScreenLastSyncLabel => 'آخر مزامنة ناجحة';

  @override
  String get syncScreenLastSyncNever => 'أبدًا';

  @override
  String get syncScreenStatRetryable => 'بانتظار الرفع';

  @override
  String get syncScreenStatFailed => 'فشل نهائي';

  @override
  String get syncScreenSyncNow => 'مزامنة الآن';

  @override
  String get syncScreenRetryFailed => 'إعادة محاولة العناصر الفاشلة';

  @override
  String get syncScreenRepullVocabulary => 'إعادة جلب المفردات';

  @override
  String get syncScreenSignedOutBody =>
      'سجّل الدخول بحساب Enjoy لمزامنة البيانات الوصفية عبر الأجهزة.';

  @override
  String get syncScreenGoSignIn => 'تسجيل الدخول';

  @override
  String get cloudScreenTitle => 'السحابة';

  @override
  String get cloudTabAudio => 'صوت';

  @override
  String get cloudTabVideo => 'فيديو';

  @override
  String get cloudSignedOutBody =>
      'سجّل الدخول لتصفّح الوسائط المحفوظة في حساب Enjoy الخاص بك.';

  @override
  String get cloudAddToLibrary => 'إضافة إلى المكتبة';

  @override
  String get cloudAlreadyInLibrary => 'موجود مسبقًا في المكتبة';

  @override
  String get cloudAddedToLibrary => 'أُضيف إلى مكتبتك المحلية.';

  @override
  String get cloudEmpty => 'لا عناصر في هذه القائمة.';

  @override
  String get cloudHasMediaUrlHint => 'يُبثّ من رابطك المحفوظ عند الفتح.';

  @override
  String get cloudNoMediaUrlHint =>
      'لا رابط ملف بعيد — استخدم «تحديد الملف» في المشغّل عند فتح هذا العنصر.';

  @override
  String get cloudRefreshTooltip => 'تحديث هذا التبويب';

  @override
  String get cloudAddToLibraryTooltip => 'إضافة إلى المكتبة';

  @override
  String get cloudEmptyAudioTitle => 'لا صوت سحابي بعد';

  @override
  String get cloudEmptyAudioSubtitle =>
      'ستظهر هنا العناصر التي تحفظها أثناء تسجيل الدخول.';

  @override
  String get cloudEmptyVideoTitle => 'لا فيديو سحابي بعد';

  @override
  String get cloudEmptyVideoSubtitle =>
      'ستظهر هنا العناصر التي تحفظها أثناء تسجيل الدخول.';

  @override
  String get syncSnackSuccess => 'اكتملت المزامنة بنجاح.';

  @override
  String syncSnackIssues(int synced, int failed) {
    return 'اكتملت المزامنة: نجاح $synced، فشل $failed.';
  }

  @override
  String get syncQueueDetails => 'تفاصيل القائمة';

  @override
  String get syncQueueEmpty => 'لا شيء في القائمة.';

  @override
  String get settingsSectionAdvanced => 'متقدم';

  @override
  String get settingsApiBaseUrl => 'رابط أساس API';

  @override
  String get settingsApiBaseUrlHint => 'مثال: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'حفظ رابط API';

  @override
  String get settingsAiApiBaseUrl => 'رابط أساس AI API';

  @override
  String get settingsAiApiBaseUrlHint => 'مثال: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'حفظ رابط AI API';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'استخدام رابط API';

  @override
  String get settingsAiApiBaseUrlCleared =>
      'AI API يتبع الآن رابط API الرئيسي.';

  @override
  String get settingsAccountSignedOut => 'غير مسجّل الدخول';

  @override
  String get settingsAccountOpenProfile => 'فتح الملف الشخصي';

  @override
  String sidebarPlanSubtitle(String tier) {
    return 'خطة $tier';
  }

  @override
  String get settingsAccountSignIn => 'تسجيل الدخول';

  @override
  String get errorNetwork => 'خطأ في الشبكة';

  @override
  String get errorUnauthorized => 'انتهت الجلسة — سجّل الدخول مرة أخرى';

  @override
  String get communityActivity => 'نشاط المجتمع';

  @override
  String get communityToday => 'المجتمع اليوم';

  @override
  String get homeRecordingsToday => 'التسجيلات';

  @override
  String get homePracticeTime => 'وقت التدريب';

  @override
  String get homeActiveLearners => 'المتعلّمون النشطون';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص يتعلم',
      many: '$count شخصًا يتعلم',
      few: '$count أشخاص يتعلمون',
      two: 'شخصان يتعلم',
      one: 'شخص واحد يتعلم',
      zero: 'لا أحد يتعلم بعد',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => 'لا مستخدمين نشطين';

  @override
  String get homeTodaysGoal => 'هدف اليوم';

  @override
  String get homeMinutes => 'دقيقة';

  @override
  String get homeCompleted => 'مكتمل';

  @override
  String get homeGoalCompleted => 'اكتمل الهدف! أحسنت!';

  @override
  String get homeGoalAlmostThere => 'كاد يكتمل! واصل!';

  @override
  String get homeGoalHalfway => 'نصف الطريق! يمكنك فعلها!';

  @override
  String get homeGoalGoodStart => 'بداية جيدة! واصل التدريب!';

  @override
  String get homeGoalJustStarted => 'بدأت للتو! كل دقيقة مهمة!';

  @override
  String get homeGoalStartNow => 'ابدأ تدريبك الآن!';

  @override
  String get mediaLocateTitle => 'تحديد ملف الوسائط';

  @override
  String get mediaLocateBody =>
      'أُضيف هذا العنصر على جهاز آخر. اختر الملف نفسه على هذا الحاسوب. نتحقق من مطابقته لمكتبتك ببصمة آمنة.';

  @override
  String get mediaLocateChooseFile => 'اختر ملفًا';

  @override
  String get mediaLocateHashMismatch =>
      'ذلك الملف لا يطابق هذا العنصر. تأكد من اختيار الملف الصحيح.';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return 'الحجم المتوقع: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => 'الحجم المتوقع: غير معروف';

  @override
  String get libraryDeleteMediaTitle => 'الحذف من المكتبة؟';

  @override
  String libraryDeleteMediaMessage(String title) {
    return 'إزالة \"$title\" من هذا الجهاز. لا يمكن التراجع.';
  }

  @override
  String get libraryDeleteMediaTooltip => 'الحذف من المكتبة';

  @override
  String get libraryMediaDeleted => 'أُزيل من المكتبة.';

  @override
  String get libraryDeleteMediaFailed => 'تعذّرت إزالة هذا العنصر.';

  @override
  String get cloudSyncBadgeSynced => 'تمت مزامنته إلى السحابة';

  @override
  String get cloudSyncBadgePending => 'بانتظار المزامنة';

  @override
  String get cloudSyncBadgeLocalOnly => 'محلي فقط';

  @override
  String get settingsSectionDeveloper => 'المطوّر';

  @override
  String get settingsAiPlaygroundTileTitle => 'ملعب الذكاء الاصطناعي';

  @override
  String get settingsAiPlaygroundTileSubtitle =>
      'تمرّن على واجهات ASR والمحادثة والترجمة والقاموس';

  @override
  String get aiPlaygroundTitle => 'ملعب الذكاء الاصطناعي';

  @override
  String get aiPlaygroundIntro =>
      'تمرّن على قدرات الذكاء الاصطناعي باستخدام سحابة Enjoy أو بيانات BYOK من الإعدادات ← مزوّدو الذكاء الاصطناعي. الترجمة والقاموس يتبعان مزوّد LLM.';

  @override
  String get aiPlaygroundActiveProviders => 'المزوّدون النشطون';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => 'اختر ملف صوت';

  @override
  String get aiPlaygroundTranscribe => 'نسخ نصي';

  @override
  String get aiPlaygroundChatSystem => 'النظام (اختياري)';

  @override
  String get aiPlaygroundChatUser => 'رسالة المستخدم';

  @override
  String get aiPlaygroundSendChat => 'إرسال المحادثة';

  @override
  String get aiPlaygroundTranslateSource => 'لغة المصدر';

  @override
  String get aiPlaygroundTranslateTarget => 'لغة الهدف';

  @override
  String get aiPlaygroundTranslateText => 'النص المراد ترجمته';

  @override
  String get aiPlaygroundTranslate => 'ترجمة';

  @override
  String get aiPlaygroundDictWord => 'كلمة';

  @override
  String get aiPlaygroundDictSource => 'لغة المصدر';

  @override
  String get aiPlaygroundDictTarget => 'لغة الهدف';

  @override
  String get aiPlaygroundDictLookup => 'بحث في القاموس';

  @override
  String get aiPlaygroundAssessmentReference => 'النص المرجعي (ما نطقته)';

  @override
  String get aiPlaygroundAssessmentLanguage => 'اللغة (مثل en، en-US)';

  @override
  String get aiPlaygroundAssess => 'تشغيل تقييم النطق';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS غير موصول بعد؛ اضبط BYOK الخاص بـ TTS ضمن مزوّدي الذكاء الاصطناعي للتركيب. التقييم يستخدم المزوّد الموضح أعلاه.';

  @override
  String get aiPlaygroundOutput => 'الإخراج';

  @override
  String get aiPlaygroundClearOutput => 'مسح الإخراج';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => 'محادثة';

  @override
  String get aiPlaygroundSectionTranslation => 'الترجمة';

  @override
  String get aiPlaygroundSectionDictionary => 'القاموس';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / التقييم';

  @override
  String get youtubePasteFromClipboard => 'لصق';

  @override
  String get settingsSubtitle => 'اضبط Enjoy ليناسب طريقة دراستك.';

  @override
  String get settingsAuthLoadFailed =>
      'تعذّر تحديث حسابك. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get settingsSectionAppearanceLanguage => 'المظهر واللغة';

  @override
  String get settingsAppearanceTheme => 'السمة';

  @override
  String get settingsAppearanceThemeValue => 'داكن · سينمائي';

  @override
  String get settingsAppearanceThemeSystem => 'النظام';

  @override
  String get settingsAppearanceThemeLight => 'فاتح';

  @override
  String get settingsAppearanceThemeDark => 'داكن';

  @override
  String get settingsAppearanceDisplayLanguage => 'لغة العرض';

  @override
  String get settingsAppearanceLearningLanguage => 'لغة التعلم';

  @override
  String get settingsAppearanceNativeLanguage => 'اللغة الأم';

  @override
  String get settingsAppearanceSyncedFromProfile => 'تمت مزامنته من ملف حسابك';

  @override
  String get settingsLanguageSubtitleSignedIn =>
      'يحدّث أيضًا ملف Enjoy الشخصي عند الاتصال.';

  @override
  String get settingsLanguageSubtitleDeviceOnly =>
      'يُخزَّن على هذا الجهاز حتى تسجّل الدخول.';

  @override
  String get settingsNativeLanguageGateSubtitle =>
      'لغة أم واحدة فقط متاحة للغة تعلّمك.';

  @override
  String get settingsLanguageOptionEnUs => 'الإنجليزية (أمريكا)';

  @override
  String get settingsLanguageOptionEnGb => 'الإنجليزية (بريطانيا)';

  @override
  String get settingsLanguageOptionJaJp => 'اليابانية';

  @override
  String get settingsLanguageOptionKoKr => 'الكورية';

  @override
  String get settingsLanguageOptionEsEs => 'الإسبانية (إسبانيا)';

  @override
  String get settingsLanguageOptionEsMx => 'الإسبانية (المكسيك)';

  @override
  String get settingsLanguageOptionFrFr => 'الفرنسية (فرنسا)';

  @override
  String get settingsLanguageOptionFrCa => 'الفرنسية (كندا)';

  @override
  String get settingsLanguageOptionZhCn => 'الصينية (المبسّطة)';

  @override
  String get settingsLanguageOptionArEg => 'العربية (مصر)';

  @override
  String get settingsLanguageOptionArSa => 'العربية (السعودية)';

  @override
  String get settingsLanguageOptionNbNo => 'النرويجية (بوكمال)';

  @override
  String get settingsLearningLanguageSubtitle =>
      'الافتراضي لاقتراحات اكتشف والاستيراد.';

  @override
  String get settingsLanguagePickerTitleLearning => 'لغة التعلم';

  @override
  String get mediaLanguageUnknown => 'غير معروف';

  @override
  String get mediaLanguagePickerTitle => 'لغة المحتوى';

  @override
  String get mediaEditLanguage => 'تحرير اللغة';

  @override
  String get mediaSetLanguageAction => 'تعيين اللغة';

  @override
  String get mediaLanguageUpdated => 'تم تحديث اللغة.';

  @override
  String get mediaLanguageUpdateFailed => 'تعذّر تحديث اللغة.';

  @override
  String get mediaEditDetails => 'تحرير التفاصيل';

  @override
  String get mediaDetailsTitleLabel => 'العنوان';

  @override
  String get mediaDetailsSave => 'حفظ';

  @override
  String get mediaDetailsUpdated => 'تم تحديث التفاصيل.';

  @override
  String get mediaDetailsUpdateFailed => 'تعذّر تحديث التفاصيل.';

  @override
  String get mediaDetailsMissing => 'هذا العنصر لم يعد في مكتبتك.';

  @override
  String get assessmentUnavailableLanguage =>
      'تقييم النطق غير متاح لهذه اللغة.';

  @override
  String get discoverLanguageFilterAll => 'كل اللغات';

  @override
  String get discoverLanguageFilterLabel => 'اللغة';

  @override
  String get settingsNativeMustDifferHint => 'يجب أن تختلف عن لغة تعلّمك.';

  @override
  String get settingsLanguagePickerTitleDisplay => 'لغة العرض';

  @override
  String get settingsLanguagePickerTitleNative => 'اللغة الأم';

  @override
  String get profileFieldDisplayLanguage => 'لغة العرض';

  @override
  String get profileLearningLanguageReadOnly => 'اختر اللغة التي تتعلمها.';

  @override
  String get settingsKeyboardOpenCheatsheet =>
      'فتح ورقة اختصارات لوحة المفاتيح';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle => 'تصفّح كل اختصار وخصّصه';

  @override
  String get settingsKeyboardCustomizeTitle => 'تخصيص الاختصارات';

  @override
  String hotkeysHelpSubtitle(String key) {
    return 'اضغط $key في أي وقت لفتح هذه القائمة.';
  }

  @override
  String get hotkeysHelpSearchHint => 'بحث الاختصارات';

  @override
  String get hotkeysHelpEmpty => 'لا اختصارات مطابقة';

  @override
  String get hotkeysHelpCustomize => 'تخصيص الاختصارات';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return 'انقر صفًا للتغيير. اضغط $key في أي وقت.';
  }

  @override
  String get hotkeysFilterHint => 'تصفية الاختصارات';

  @override
  String get hotkeysResetTooltip => 'إعادة تعيين هذا الاختصار';

  @override
  String get hotkeysEditTooltip => 'تغيير الاختصار';

  @override
  String get settingsAboutMadeWithCare => 'صُنع بعناية لمتعلّمي اللغات.';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => 'مفتوح المصدر';

  @override
  String get settingsAboutOpenSourceSubtitle =>
      'عرض الشيفرة المصدرية على GitHub';

  @override
  String get settingsAboutContactTitle => 'اتصل بالمطوّر';

  @override
  String get settingsAboutContactSubtitle =>
      'أرسل ملاحظات أو أبلغ عن خطأ مباشرة';

  @override
  String get settingsAboutContactEmailLabel => 'البريد الإلكتروني';

  @override
  String get settingsAboutContactWeChatLabel => 'WeChat';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail =>
      'تم نسخ البريد الإلكتروني إلى الحافظة';

  @override
  String get settingsAboutContactCopiedWeChat =>
      'تم نسخ معرّف WeChat إلى الحافظة';

  @override
  String get settingsAboutContactCopiedMixin =>
      'تم نسخ معرّف Mixin إلى الحافظة';

  @override
  String get settingsDiagnosticsLoggingTitle => 'تسجيل التشخيص';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'سجّل تفاصيل إضافية لمشكلات YouTube والمزامنة وتسجيل الدخول';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      'تبقى السجلات على هذا الجهاز حتى تصدّرها. يتم إخفاء الرموز وملفات تعريف الارتباط.';

  @override
  String get settingsDiagnosticsExportTitle => 'تصدير تقرير التشخيص';

  @override
  String get settingsDiagnosticsExportSubtitle =>
      'احفظ zip من السجلات الأخيرة للدعم';

  @override
  String get settingsDiagnosticsExportSuccess => 'تم حفظ تقرير التشخيص.';

  @override
  String get settingsDiagnosticsExportError => 'تعذّر تصدير تقرير التشخيص.';

  @override
  String get settingsCheckForUpdatesTitle => 'التحقق من التحديثات';

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'معرفة ما إذا كان إصدار أحدث للتنزيل المباشر متاحًا';

  @override
  String get updateAvailableTitle => 'تحديث متاح';

  @override
  String get updateAvailableBadgeSemantics => 'تحديث متاح';

  @override
  String get updateMandatoryTitle => 'تحديث مطلوب';

  @override
  String updateVersionLine(String current, String latest) {
    return 'المثبّت $current ← $latest';
  }

  @override
  String get updateNow => 'التحديث الآن';

  @override
  String get updateLater => 'لاحقًا';

  @override
  String get updateDismiss => 'تجاهل';

  @override
  String get updateCancel => 'إلغاء';

  @override
  String get updateRetry => 'إعادة المحاولة';

  @override
  String get updatePreparing => 'جارٍ تحضير التنزيل…';

  @override
  String updateDownloading(int percent) {
    return 'جارٍ تنزيل التحديث… $percent%';
  }

  @override
  String get updateVerifying => 'جارٍ التحقق من التنزيل…';

  @override
  String get updateOpeningInstaller => 'جارٍ فتح المثبّت…';

  @override
  String get updateErrorDownload =>
      'فشل التنزيل. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get updateErrorChecksum => 'كان التنزيل تالفًا. حاول مرة أخرى.';

  @override
  String get updateErrorPermission =>
      'تم رفض إذن التثبيت. اسمح بالتثبيت من هذا التطبيق في إعدادات النظام، ثم حاول مرة أخرى.';

  @override
  String get updateErrorAlreadyRunning => 'تنزيل تحديث قيد التقدم مسبقًا.';

  @override
  String get updateErrorInstallation => 'تعذّر فتح المثبّت. حاول مرة أخرى.';

  @override
  String get updateErrorGeneric => 'فشل التحديث. حاول مرة أخرى.';

  @override
  String get updateUpToDate => 'أنت على أحدث إصدار.';

  @override
  String get updateCheckOffline => 'تعذّر التحقق من التحديثات. تحقق من اتصالك.';

  @override
  String get updateStoreChannelHint =>
      'هذا الإصدار من TestFlight أو متجر Play — التحديثات يتولاها المتجر.';

  @override
  String get lookupSheetTitle => 'بحث';

  @override
  String get lookupSectionTranslation => 'الترجمة';

  @override
  String get lookupSectionContextualTranslation => 'ترجمة سياقية';

  @override
  String get lookupSectionDictionary => 'تعريف';

  @override
  String get lookupLoading => 'جارٍ التحميل…';

  @override
  String get lookupErrorRetry => 'إعادة المحاولة';

  @override
  String get lookupEmpty => 'لا نتيجة.';

  @override
  String get lookupLemma => 'الجذر';

  @override
  String get lookupIpa => 'IPA';

  @override
  String get lookupExamples => 'أمثلة';

  @override
  String get lookupClose => 'إغلاق';

  @override
  String get lookupCopy => 'نسخ';

  @override
  String get lookupCopySuccess => 'تم النسخ إلى الحافظة';

  @override
  String get lookupTapToExpand => 'وسّع للتحميل';

  @override
  String get lookupSourceLanguage => 'لغة المصدر';

  @override
  String get lookupTargetLanguage => 'لغة الهدف';

  @override
  String get lookupSwapLanguages => 'تبديل اللغات';

  @override
  String get lookupPickSourceTitle => 'اختر لغة المصدر';

  @override
  String get lookupPickTargetTitle => 'اختر لغة الهدف';

  @override
  String get lookupRefresh => 'تحديث';

  @override
  String get lookupCloudRequiresSignIn =>
      'سجّل الدخول ضمن الإعدادات لاستخدام القاموس السحابي والترجمة والترجمة السياقية.';

  @override
  String get lookupLanguageEnUs => 'English';

  @override
  String get lookupLanguageEnGb => 'الإنجليزية (بريطانيا)';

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
  String get lookupSourceResetToLearning =>
      'تمت إعادة تعيين لغة المصدر إلى افتراضي التعلم';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return 'تبقّى $n اليوم';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return 'على وشك النفاد — تبقّى $n اليوم';
  }

  @override
  String get vocabularyAddToVocabulary => 'إضافة إلى المفردات';

  @override
  String get vocabularyAddContext => 'إضافة سياق';

  @override
  String get vocabularyAlreadyInVocabulary => 'موجود مسبقًا في المفردات';

  @override
  String get vocabularyAdding => 'جارٍ الإضافة…';

  @override
  String get vocabularyAddWord => 'إضافة كلمة';

  @override
  String get vocabularyAddWordDescription =>
      'أضف كلمة لمراجعتها لاحقًا — لا سياق مطلوب.';

  @override
  String get vocabularyAddWordPlaceholder => 'اكتب كلمة…';

  @override
  String get vocabularyWordAdded => 'تمت إضافة الكلمة';

  @override
  String get vocabularyAddWordFailed => 'تعذّرت إضافة الكلمة.';

  @override
  String get vocabularyRemoving => 'جارٍ الإزالة…';

  @override
  String get vocabularyConfirmDeleteTitle => 'الإزالة من المفردات؟';

  @override
  String get vocabularyConfirmDeleteBody => 'هذا يحذف الكلمة وكل سياقاتها.';

  @override
  String get vocabularyCancel => 'إلغاء';

  @override
  String get vocabularyDelete => 'حذف';

  @override
  String get vocabularyTitle => 'المفردات';

  @override
  String get vocabularyProfileEntry => 'المفردات';

  @override
  String get vocabularyProfileEntryHint =>
      'مراجعة الكلمات المحفوظة والبطاقات التعليمية';

  @override
  String get vocabularyReview => 'مراجعة';

  @override
  String get vocabularyAllWords => 'كل الكلمات';

  @override
  String get vocabularyTotal => 'المجموع';

  @override
  String get vocabularyDue => 'مستحق';

  @override
  String get vocabularyStatusNew => 'جديد';

  @override
  String get vocabularyStatusLearning => 'قيد التعلم';

  @override
  String get vocabularyStatusReviewing => 'قيد المراجعة';

  @override
  String get vocabularyStatusMastered => 'متقَن';

  @override
  String get vocabularyNoWords => 'لا كلمات بعد';

  @override
  String get vocabularyNoWordsDescription =>
      'اكتب كلمة لإضافتها بنفسك، أو حدّد نصًا في النص المكتوب لحفظه مع سياقه.';

  @override
  String get vocabularyNoDueItems => 'لا شيء مستحق الآن';

  @override
  String get vocabularyNoDueItemsDescription =>
      'يمكنك بدء مراجعة مخصصة لكل الكلمات، بحسب الحالة أو اللغة أو مجموعة عشوائية.';

  @override
  String get vocabularyNoMatches => 'لا كلمات مطابقة';

  @override
  String get vocabularyNoMatchesDescription =>
      'جرّب بحثًا مختلفًا أو امسح مرشحي الحالة واللغة.';

  @override
  String get vocabularyListLoadFailed => 'تعذّر تحميل مفرداتك.';

  @override
  String get vocabularyCustomReview => 'مراجعة مخصصة';

  @override
  String get vocabularySelectReviewItems => 'اختر ما تراجعه';

  @override
  String get vocabularyReviewDueItems => 'عناصر مستحقة';

  @override
  String get vocabularyReviewDueHint => 'كلمات مجدولة لليوم أو قبل';

  @override
  String get vocabularyReviewAll => 'كل الكلمات';

  @override
  String get vocabularyReviewAllHint => 'راجع كل كلمة في كتابك';

  @override
  String get vocabularyReviewByStatus => 'بحسب الحالة';

  @override
  String get vocabularyReviewByStatusHint =>
      'ركّز على الجديد أو قيد التعلم أو قيد المراجعة أو المتقَن';

  @override
  String get vocabularyReviewByLanguage => 'بحسب اللغة';

  @override
  String get vocabularyReviewByLanguageHint =>
      'اقتصر الجلسة على لغة مصدر واحدة';

  @override
  String get vocabularyReviewRandom => 'عشوائي';

  @override
  String get vocabularyReviewRandomHint => 'اخلط وخذ مجموعة تدريب قصيرة';

  @override
  String get vocabularyNumberOfWords => 'عدد الكلمات';

  @override
  String vocabularyQueueCount(int count) {
    return '$count كلمة';
  }

  @override
  String get vocabularyStartReview => 'بدء المراجعة';

  @override
  String get vocabularyEmptyQueue => 'لا كلمات تطابق هذا التحديد.';

  @override
  String get vocabularyExitReview => 'خروج من المراجعة';

  @override
  String get vocabularyHowWellDoYouKnow => 'ما مدى معرفتك بهذا؟';

  @override
  String get vocabularyDontKnow => 'لا أعرف';

  @override
  String get vocabularyKnow => 'أعرف';

  @override
  String get vocabularyKnowWell => 'أعرف جيدًا';

  @override
  String get vocabularySkip => 'تخطّي';

  @override
  String get vocabularyUndo => 'تراجع';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String vocabularyRemaining(int count) {
    return 'تبقّى $count';
  }

  @override
  String get vocabularyFlipBack => 'قلب للخلف';

  @override
  String get vocabularyReviewComplete => 'اكتملت المراجعة';

  @override
  String get vocabularyReviewCompleteDescription =>
      'عمل رائع. تم حفظ تقييماتك.';

  @override
  String get vocabularyDone => 'تم';

  @override
  String get vocabularySearchPlaceholder => 'بحث الكلمات';

  @override
  String get vocabularyFilterStatus => 'الحالة';

  @override
  String get vocabularyFilterLanguage => 'اللغة';

  @override
  String get vocabularyFilterAll => 'الكل';

  @override
  String get vocabularyFilters => 'المرشحات';

  @override
  String get vocabularyContext => 'السياق';

  @override
  String get vocabularyDictionary => 'القاموس';

  @override
  String get vocabularyNotes => 'ملاحظات';

  @override
  String get vocabularyNotesPlaceholder => 'ملاحظات قريبًا';

  @override
  String get vocabularyNoContextAvailable => 'لا سياق متاح';

  @override
  String get vocabularyAddSentence => 'إضافة جملة (اختياري)';

  @override
  String get vocabularySentenceAdded => 'تمت إضافة الجملة';

  @override
  String get vocabularyManualSource => 'أُضيفت يدويًا';

  @override
  String get vocabularyDictionaryLoading => 'جارٍ البحث في القاموس…';

  @override
  String get vocabularyDictionaryNotAvailable =>
      'لم يُعثر على تعريف لهذه الكلمة.';

  @override
  String get vocabularyOverdue => 'متأخر';

  @override
  String get vocabularyToday => 'اليوم';

  @override
  String get vocabularyTomorrow => 'غدًا';

  @override
  String vocabularyInDays(int days) {
    return 'بعد $days يوم';
  }

  @override
  String get vocabularyKeyboardShortcuts =>
      'اختصارات: Space قلب/عودة · 1/2/3 تقييم · ← السابق · → تخطّي · Esc خروج';

  @override
  String vocabularyContextsCount(int count) {
    return '$count سياق';
  }

  @override
  String vocabularyReviewsCount(int count) {
    return '$count مراجعة';
  }

  @override
  String get vocabularyFlipHint => 'انقر للقلب';

  @override
  String get vocabularyPronounce => 'نطق';

  @override
  String get vocabularyFlipHintShortcuts => 'Space للقلب · 1 / 2 / 3 للتقييم';

  @override
  String get vocabularyPlaySegment => 'تشغيل المقطع';

  @override
  String get vocabularyOpenInPlayer => 'فتح في المشغّل';

  @override
  String get vocabularyOpenInPlayerDescription =>
      'فتح المشغّل سينهي جلسة المراجعة هذه. تقييماتك حتى الآن محفوظة.';

  @override
  String get vocabularyShadowReading => 'القراءة الظلية';

  @override
  String get vocabularyShadowReadingDescription =>
      'المتابعة إلى المشغّل للقراءة الظلية؟ هذا ينهي جلسة المراجعة. تقييماتك حتى الآن محفوظة.';

  @override
  String get vocabularyEchoReading => 'قراءة الصدى';

  @override
  String get vocabularyPracticeDismiss => 'إغلاق التدريب';

  @override
  String get vocabularyPracticePause => 'إيقاف مؤقت';

  @override
  String get vocabularyStatsExpand => 'إظهار تفصيل الحالة';

  @override
  String get vocabularyStatsCollapse => 'إخفاء تفصيل الحالة';

  @override
  String get vocabularyPreviousContext => 'السياق السابق';

  @override
  String get vocabularyNextContext => 'السياق التالي';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$current من $total';
  }

  @override
  String get vocabularyContextualTranslation => 'ترجمة سياقية';

  @override
  String get vocabularyFetchDictionary => 'بحث في القاموس';

  @override
  String get vocabularyFetchContextual => 'ترجمة السياق';

  @override
  String get vocabularyFetching => 'جارٍ التحميل…';

  @override
  String get vocabularyAiUnavailable =>
      'سجّل الدخول لاستخدام بحث الذكاء الاصطناعي';

  @override
  String get vocabularyAiFetchFailed =>
      'تعذّر التحميل. حاول مرة أخرى عند الاتصال.';

  @override
  String get vocabularyMediaUnavailable =>
      'إجراءات الوسائط غير متاحة لهذا السياق';

  @override
  String get vocabularyMediaPlayFailed => 'تعذّر تشغيل هذا المقطع';

  @override
  String get vocabularyMediaOpenFailed => 'تعذّر فتح هذه الوسائط';

  @override
  String get vocabularyConfirmContinue => 'متابعة';

  @override
  String get vocabularySourceLabel => 'المصدر';

  @override
  String get vocabularyUnknownSource => 'مصدر غير معروف';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$startث · $durationث';
  }

  @override
  String get vocabularyExportToAnki => 'تصدير إلى Anki';

  @override
  String get vocabularyExportDialogTitle => 'تصدير إلى Anki';

  @override
  String get vocabularyExport => 'تصدير';

  @override
  String get vocabularyNoItemsToExport => 'لا عناصر للتصدير';

  @override
  String get vocabularyProRequired => 'Pro مطلوب';

  @override
  String get vocabularyProRequiredDescription =>
      'تصدير Anki متاح في Enjoy Pro. رقِّ لتصدير مفرداتك كبطاقات Anki CSV.';

  @override
  String get vocabularyUpgradeToPro => 'الترقية إلى Pro';

  @override
  String get vocabularyExportSuccess => 'تم تصدير المفردات.';

  @override
  String get vocabularyExportError => 'تعذّر تصدير المفردات.';

  @override
  String get vocabularyExportCancelled => 'أُلغي التصدير.';

  @override
  String get vocabularyExportSparseCacheHint =>
      'ظهر بطاقات أغنى عندما تُحفظ ترجمات القاموس والترجمة السياقية أثناء المراجعة.';

  @override
  String get vocabularyExportProgress => 'جارٍ التصدير…';

  @override
  String get authRequiredCloudFeaturesTitle => 'حساب مطلوب';

  @override
  String get practicePosterShareTooltip => 'مشاركة ملصق التدريب';

  @override
  String get practicePosterPreviewTitle => 'شارك تدريبك';

  @override
  String get practicePosterTagline => 'القراءة الظلية';

  @override
  String get practicePosterStatTakes => 'محاولات';

  @override
  String get practicePosterStatSentences => 'الجمل';

  @override
  String get practicePosterStatSpoken => 'المنطوق';

  @override
  String get practicePosterQrHint =>
      'امسح لتنزيل Enjoy Player\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => 'مشاركة الملصق';

  @override
  String get practicePosterShareLabel => 'مشاركة';

  @override
  String get practicePosterShareSuccess => 'تمت مشاركة الملصق.';

  @override
  String get practicePosterSaveSuccess => 'تم حفظ الملصق.';

  @override
  String get practicePosterExportError => 'تعذّرت مشاركة ملصق التدريب.';

  @override
  String get practicePosterLoadError =>
      'تعذّر تحميل بيانات التدريب لهذا الفيديو.';

  @override
  String get notFoundTitle => 'الصفحة غير موجودة';

  @override
  String notFoundSubtitle(String uri) {
    return 'تعذّر العثور على $uri.';
  }

  @override
  String get notFoundBackHome => 'العودة إلى الرئيسية';

  @override
  String get recoveryTitle => 'البيانات المحلية تحتاج انتباهًا';

  @override
  String get recoverySubtitle =>
      'تعذّر على Enjoy Player فتح قاعدة بياناته المحلية. السبب الأكثر شيوعًا هو تحديث جزئي. بياناتك ما تزال على القرص؛ يمكنك نسخ الخطأ قبل المتابعة.';

  @override
  String get recoveryOpenLogs => 'فتح مجلد السجلات';

  @override
  String get recoveryOpenLogsError => 'تعذّر فتح مجلد السجلات.';

  @override
  String get recoveryCopyError => 'نسخ الخطأ';

  @override
  String get recoveryCopiedToClipboard => 'تم نسخ تفاصيل الخطأ إلى الحافظة.';

  @override
  String get recoveryResetLibrary => 'إعادة تعيين المكتبة المحلية';

  @override
  String get recoveryResetLibrarySubtitle =>
      'امسح قاعدة البيانات المحلية وابدأ من جديد. مكتبتك السحابية لن تتأثر. تُكتب نسخة احتياطية من الحالة الحالية في مجلد دعم التطبيق قبل المسح.';

  @override
  String get recoveryResetLibraryConfirmTitle => 'إعادة تعيين المكتبة المحلية؟';

  @override
  String get recoveryResetLibraryConfirmBody =>
      'هذا يحذف نهائيًا مكتبتك المحلية وتسجيلاتك ونصوصك وقائمة مزامنتك. تُحفظ المكتبة السحابية (إذا سجّلت الدخول). تُكتب نسخة احتياطية في مجلد دعم التطبيق أولًا.';

  @override
  String get recoveryResetLibraryConfirmAction => 'إعادة تعيين كل شيء';

  @override
  String get recoveryResetLibraryBackupError =>
      'فشل النسخ الاحتياطي — لم تُمسح قاعدة البيانات المحلية. تم تسجيل الخطأ.';

  @override
  String get recoveryResetLibrarySuccess =>
      'أُعيد تعيين المكتبة المحلية. جارٍ إعادة تحميل بياناتك…';

  @override
  String get recoveryResetLibraryError => 'تعذّرت إعادة تعيين المكتبة المحلية.';

  @override
  String get widgetErrorTitle => 'حدث خطأ ما';

  @override
  String get widgetErrorSubtitle =>
      'واجهت هذه الشاشة خطأ غير متوقع. يمكنك نسخ التفاصيل أدناه ومحاولة التنقل إلى مكان آخر.';

  @override
  String get settingsSearchHint => 'بحث الإعدادات';

  @override
  String get settingsSearchNoResultsTitle => 'لا إعدادات مطابقة';

  @override
  String get settingsSearchNoResultsHint =>
      'جرّب كلمة مختلفة، أو امسح بحثك لتصفّح كل شيء.';

  @override
  String get settingsSearchClear => 'مسح البحث';

  @override
  String get settingsSectionExpandSemantics => 'توسيع القسم';

  @override
  String get settingsSectionCollapseSemantics => 'طي القسم';

  @override
  String get settingsSectionNeedsAttention => 'يحتاج انتباهًا';

  @override
  String get transcriptBlurDisplayTitle => 'إخفاء نص النص المكتوب';

  @override
  String get transcriptBlurToggleTooltip =>
      'تدريب التمويه (التركيز على الاستماع)';

  @override
  String get transcriptBlurToggleOn => 'وضع تركيز الاستماع مفعّل';

  @override
  String get transcriptBlurToggleOff => 'وضع تركيز الاستماع معطّل';

  @override
  String get transcriptBlurEmptyTooltip => 'لا أسطر نص للتدريب بها';

  @override
  String get transcriptBlurSemanticsOn =>
      'تدريب التمويه مفعّل. انقر أو مرّر لإظهار سطر.';

  @override
  String get transcriptBlurSemanticsOff => 'تدريب التمويه معطّل.';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => 'Craft';

  @override
  String get craftTargetLanguageLabel => 'لغة التعلم';

  @override
  String get craftPasteFromClipboard => 'لصق من الحافظة';

  @override
  String get craftCraftingProgress => 'جارٍ صياغة صوتك…';

  @override
  String get craftSameLanguageHint => 'يبدو أن هذا بلغة تعلّمك مسبقًا.';

  @override
  String get craftOfflineBanner =>
      'أنت غير متصل. Craft يحتاج اتصالًا بالإنترنت.';

  @override
  String get craftSignInRequired => 'سجّل الدخول لاستخدام Craft';

  @override
  String get craftSignInCta => 'تسجيل الدخول';

  @override
  String get craftFailureTts =>
      'تعذّر تحويل النص إلى صوت. تحقق من إعدادات مزوّد TTS أو حاول مرة أخرى.';

  @override
  String get craftFailureTranslate =>
      'تعذّرت ترجمة النص. حاول مرة أخرى أو بدّل إلى النطق المباشر.';

  @override
  String get craftFailureSave =>
      'تم إنشاء الصوت لكن تعذّر حفظه. حرّر مساحة وحاول مرة أخرى.';

  @override
  String get craftOpenAiSettings => 'فتح إعدادات الذكاء الاصطناعي';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => 'Craft';

  @override
  String get craftStyleLiteral => 'حرفي';

  @override
  String get craftStyleNatural => 'طبيعي';

  @override
  String get craftStyleCasual => 'غير رسمي';

  @override
  String get craftStyleFormal => 'رسمي';

  @override
  String get craftStyleSimplified => 'مبسّط';

  @override
  String get craftStyleDetailed => 'مفصّل';

  @override
  String get craftStyleCustom => 'مخصص';

  @override
  String get craftCopiedToClipboard => 'تم النسخ إلى الحافظة';

  @override
  String get craftVoiceLabel => 'الصوت';

  @override
  String get craftCaptureStop => 'إيقاف';

  @override
  String get craftCaptureCancel => 'إلغاء';

  @override
  String get craftStyleAuto => '✨ تلقائي';

  @override
  String get craftFailureAsr => 'تعذّر سماعك بوضوح. حاول التسجيل مرة أخرى.';

  @override
  String get craftFailureEmptyTranscript =>
      'كان ذلك قصيرًا جدًا. جرّب التحدث أطول قليلًا.';

  @override
  String get errorGenericLoadFailed => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String get subscriptionAutoRenewTitle => 'تجديد Pro التلقائي';

  @override
  String get subscriptionAutoRenewMonthly => 'شهري';

  @override
  String get subscriptionAutoRenewYearly => 'سنوي';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/شهر';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/سنة';
  }

  @override
  String get subscriptionAutoRenewSubscribe => 'اشترك مع التجديد التلقائي';

  @override
  String get subscriptionAutoRenewOn => 'التجديد التلقائي مفعّل';

  @override
  String get subscriptionAutoRenewOff => 'التجديد التلقائي معطّل';

  @override
  String get subscriptionAutoRenewIntervalMonth => 'الخطة الشهرية';

  @override
  String get subscriptionAutoRenewIntervalYear => 'الخطة السنوية';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return 'يُفوتر عبر $provider';
  }

  @override
  String get subscriptionAutoRenewCancel => 'إلغاء التجديد التلقائي';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle =>
      'إلغاء التجديد التلقائي؟';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return 'تحتفظ بـ Pro حتى $date. لن تُفوتر مرة أخرى لهذا الاشتراك.';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction =>
      'إلغاء التجديد التلقائي';

  @override
  String get subscriptionAutoRenewCancelKeep => 'إبقاء التجديد التلقائي';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return 'أُلغي التجديد التلقائي. يبقى Pro حتى $date.';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      'تعذّر إلغاء التجديد التلقائي. حاول مرة أخرى.';

  @override
  String get subscriptionAutoRenewConflict =>
      'لديك مسبقًا اشتراك تجديد تلقائي نشط.';

  @override
  String get subscriptionAutoRenewPlansUnavailable =>
      'خطط التجديد التلقائي غير متاحة الآن.';

  @override
  String get subscriptionProMemberTitle => 'أنت على Pro';

  @override
  String subscriptionRenewsOn(String date) {
    return 'يتجدد في $date';
  }

  @override
  String subscriptionAccessUntil(String date) {
    return 'الوصول حتى $date';
  }

  @override
  String get subscriptionAutoRenewEndingSoon =>
      'التجديد التلقائي معطّل — يستمر Pro حتى التاريخ أعلاه';

  @override
  String get subscriptionIncludedWithPro => 'مضمّن مع Pro';

  @override
  String get subscriptionPayOnceTitle => 'ادفع لأشهر مرة واحدة';

  @override
  String get subscriptionPayOnceSubtitle =>
      'أشهر مدفوعة مسبقًا لمرة واحدة (بلا تجديد تلقائي)';

  @override
  String get creditsPackagesTitle => 'حزم الرصيد';

  @override
  String get creditsPackagesSubtitle => 'رصيد دائم لمرة واحدة — ليس اشتراكًا';

  @override
  String creditsPackagePriceCredits(String price, String credits) {
    return '$price · $credits رصيد دائم';
  }

  @override
  String get creditsPackageBuy => 'شراء رصيد';

  @override
  String get creditsPackageConfirmTitle => 'شراء حزمة رصيد؟';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return 'ادفع $price مقابل $credits رصيد دائم. هذا لا يغيّر اشتراكك.';
  }

  @override
  String get creditsPackageConfirmAction => 'المتابعة للدفع';

  @override
  String get creditsPackageVerifying => 'جارٍ التحقق من شراء رصيدك…';

  @override
  String get creditsPackageVerifyTimeout =>
      'تعذّر تأكيد الرصيد بعد — اسحب للتحديث أو تحقق قريبًا.';

  @override
  String get creditsPackagePurchaseSuccess => 'تم تحديث الرصيد الدائم.';

  @override
  String get creditsPackagePurchaseFailed => 'فشل شراء حزمة الرصيد';

  @override
  String creditsPermanentAvailable(String count) {
    return '$count رصيد دائم متاح';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'تم الوصول إلى حد رصيد الذكاء الاصطناعي. رقِّ إلى Pro أو اشترِ حزمة رصيد للمتابعة.';

  @override
  String get subscriptionViewPlansAndPackages => 'عرض الخطط والحزم';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return 'هذا الإجراء يحتاج $required رصيد، لكن تبقّى $remaining فقط اليوم.';
  }

  @override
  String creditsExhaustedResets(String time) {
    return 'يُعاد تعيين الرصيد في $time.';
  }

  @override
  String get byokProviderBillingMessage =>
      'رفض مزوّد الذكاء الاصطناعي هذا الطلب. تحقق من فوترة مزوّدك أو خطته.';

  @override
  String get pronouncePlay => 'تشغيل النطق';

  @override
  String get pronounceStop => 'إيقاف النطق';

  @override
  String get pronounceLoading => 'جارٍ تحميل النطق…';

  @override
  String get pronounceUnavailableLanguage => 'النطق غير متاح لهذه اللغة';

  @override
  String get pronounceTextTooLong => 'النص طويل جدًا للنطق';

  @override
  String get pronounceFailed => 'تعذّر تشغيل النطق';

  @override
  String get pronounceCreditsExhausted => 'رصيد غير كافٍ لإنشاء النطق';

  @override
  String get pronounceSignInRequired => 'سجّل الدخول لسماع النطق';

  @override
  String get assessmentPlayMyRecording => 'تشغيل تسجيلي';

  @override
  String get assessmentStopMyRecording => 'إيقاف تسجيلي';

  @override
  String get assessmentRecordingUnavailable => 'ملف التسجيل غير متاح';

  @override
  String get assessmentPlayMyClip => 'تشغيل تسجيلي لهذه الكلمة';

  @override
  String get assessmentStopMyClip => 'إيقاف تسجيلي لهذه الكلمة';

  @override
  String get assessmentClipUnavailable => 'لا مقطع تسجيل لهذه الكلمة';

  @override
  String get subscriptionTierCatalogTitle => 'اختر خطتك';

  @override
  String get subscriptionTierCatalogDescription =>
      'كل الفئات تشمل ميزات الذكاء الاصطناعي نفسها. اختر بدل الرصيد ودورة الفوترة، ثم اختر طريقة الدفع.';

  @override
  String get subscriptionTierCatalogRecommended => 'موصى به';

  @override
  String get subscriptionTierCatalogChoosePro => 'اختيار Pro';

  @override
  String get subscriptionTierCatalogExtendPro => 'تمديد Pro';

  @override
  String get subscriptionTierCatalogChooseLite => 'اختيار Lite';

  @override
  String get subscriptionTierCatalogExtendLite => 'تمديد Lite';

  @override
  String get subscriptionTierCatalogNotSelected => 'التخفيض غير متاح';

  @override
  String get subscriptionUpgradedToLite => 'أنت الآن Lite — استمتع!';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$amount / $unit — يُفوتر عبر Stripe';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return 'وفّر $percent%';
  }

  @override
  String get subscriptionTierCatalogPerMonth => 'شهر';

  @override
  String get subscriptionTierCatalogPerYear => 'سنة';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return 'اختر كيف تدفع لـ $tier · $interval';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      'التجديد التلقائي يبقي اشتراكك نشطًا ويتجدّد تلقائيًا. الدفع مرة واحدة يشتري فترة مدفوعة مسبقًا ثابتة بلا تجديد تلقائي.';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      'لديك مسبقًا اشتراك تجديد تلقائي نشط. ألغه لتغيير خيارات الفوترة.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => 'تجديد تلقائي';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      'موصى به — يتجدد تلقائيًا. ألغِ في أي وقت.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote =>
      'يُفوتر عبر Stripe';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => 'دفع مرة واحدة';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      'بلا تجديد تلقائي. ادفع لفترة ثابتة مقدمًا.';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => 'دفعة واحدة';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta =>
      'اشترك مع التجديد التلقائي';

  @override
  String get subscriptionBalanceToCreditsTitle => 'تحويل الرصيد إلى رصيد دائم';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return 'انقل رصيدك القديم $usd إلى ~$credits رصيد دائم في صفحة الرصيد.';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      'عندما يكون لديك رصيد من إيداعات سابقة، حوّله هنا إلى رصيد دائم.';

  @override
  String get subscriptionBalanceToCreditsCta => 'تحويل إلى رصيد';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle =>
      'تحويل الرصيد قريبًا';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return 'لديك $usd في الرصيد القديم. تدفق التحويل إلى الرصيد يصل إلى تطبيق سطح المكتب في تحديث قادم. حتى ذلك الحين، أدر رصيدك في تطبيق الويب.';
  }

  @override
  String get onboardingTipSkip => 'تخطّي';

  @override
  String get onboardingTipHomeImportTitle => 'استيراد وسائط';

  @override
  String get onboardingTipHomeImportBody =>
      'أحضر ملفًا محليًا أو فيديو YouTube للتدريب.';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody =>
      'أنشئ صوت تدريب من نص عندما لا يكون لديك فيديو بعد.';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => 'إضافة نص';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      'استخرج الترجمة من الملف أو استورد ملف ترجمة للتدريب سطرًا بسطر.';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => 'جلب النص';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      'اجلب ترجمات هذا الفيديو من السحابة لفتح التدريب.';

  @override
  String get onboardingTipEchoTitle => 'وضع الصدى';

  @override
  String get onboardingTipEchoBody =>
      'فعّل الصدى للقراءة الظلية لكل سطر والتدريب على النطق مع الصوت.';

  @override
  String get onboardingTipRecordTitle => 'سجّل نفسك';

  @override
  String get onboardingTipRecordBody => 'سجّل صوتك على سطر، ثم قارنه بالأصل.';

  @override
  String get onboardingTipAssessTitle => 'تقييم النطق';

  @override
  String get onboardingTipAssessBody =>
      'بعد التسجيل، تحقق من ملاحظات نطق تلك المحاولة.';

  @override
  String get settingsResetProductTipsTitle => 'إعادة تعيين نصائح المنتج';

  @override
  String get settingsResetProductTipsSubtitle =>
      'أظهر نصائح الرئيسية والمشغّل مرة أخرى كما لو كنت جديدًا.';

  @override
  String get settingsResetProductTipsConfirmTitle =>
      'إعادة تعيين نصائح المنتج؟';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'ستظهر نصائح Craft والاستيراد والنصوص والتدريب مرة أخرى. مكتبتك وحسابك لن يتغيرا.';

  @override
  String get settingsResetProductTipsConfirmAction => 'إعادة تعيين النصائح';

  @override
  String get settingsResetProductTipsDone => 'تمت إعادة تعيين نصائح المنتج';

  @override
  String get settingsAnalyticsCaptureTitle => 'تحليلات الاستخدام';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'شارك بيانات استخدام مجهولة لتحسين Enjoy. لا تشمل أبدًا وسائطك أو نصوصك أو ملاحظاتك.';

  @override
  String get transcriptEmptyFetchYoutube => 'جلب النص';

  @override
  String homeGoalOfMinutes(int minutes) {
    return 'من $minutes دقيقة';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal دقيقة · تبقّى $left دقيقة';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal دقيقة';
  }

  @override
  String get homeContinueAction => 'متابعة';

  @override
  String get homeOpenLibrary => 'فتح المكتبة';

  @override
  String homeContinueLine(int line, int total) {
    return '$line من $total';
  }

  @override
  String get homeContinueEchoOn => 'الصدى مفعّل';

  @override
  String get mediaRelativeToday => 'اليوم';

  @override
  String get mediaRelativeYesterday => 'أمس';

  @override
  String libraryTileAdded(String date) {
    return 'أُضيف $date';
  }

  @override
  String get vocabularyOverline => 'كتاب كلماتك';

  @override
  String vocabularyReviewDueAction(int count) {
    return 'مراجعة $count مستحق';
  }

  @override
  String get vocabularyDueToday => 'مستحق اليوم';

  @override
  String vocabularyDueEstimate(int minutes) {
    return 'كلمات مجدولة لليوم أو قبل · نحو $minutes دقيقة';
  }

  @override
  String get vocabularyByStatus => 'بحسب الحالة';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كلمة بانتظار المراجعة',
      many: '$count كلمة بانتظار المراجعة',
      few: '$count كلمات بانتظار المراجعة',
      two: 'كلمتان بانتظار المراجعة',
      one: 'كلمة واحدة بانتظار المراجعة',
      zero: 'لا توجد كلمات بانتظار المراجعة',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      'كلمات مجدولة لليوم أو قبل. Space يقلب بطاقة؛ 1 و2 و3 تقيّمها.';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => 'أقل';

  @override
  String get vocabularyMore => 'المزيد';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => 'على هذا الجهاز';

  @override
  String get libraryOverlineCloud => 'محفوظ في حساب Enjoy الخاص بك';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نتيجة عن “$query”',
      many: '$count نتيجة عن “$query”',
      few: '$count نتائج عن “$query”',
      two: 'نتيجتان عن “$query”',
      one: 'نتيجة واحدة عن “$query”',
      zero: 'لا نتائج عن “$query”',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => 'تمت مزامنته من حسابك';

  @override
  String get profileCreditsToday => 'رصيد اليوم';

  @override
  String get profileCreditsUsageLink => 'الاستخدام';

  @override
  String get profileCreditsResetsDaily => 'يُعاد تعيينه يوميًا';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return 'يُعاد تعيينه يوميًا · زائد $count رصيد دائم';
  }

  @override
  String get profileCreditsRunningLow => 'رصيد اليوم على وشك النفاد';

  @override
  String get profilePracticeEmptyHint => 'ابدأ أول جلسة صدى لملء هذه';

  @override
  String get profileMinutesUnit => 'دقيقة';

  @override
  String get profileSettingsHint =>
      'المظهر ومزوّدو الذكاء الاصطناعي والتسجيل والاختصارات';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count مستحق';
  }

  @override
  String get settingsSectionAccount => 'الحساب';

  @override
  String get settingsSectionAccountHint => 'هويتك في Enjoy وتسجيل خروجك';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '$used / $limit اليوم';
  }

  @override
  String get discoverOverline => 'قنوات YouTube التي تتابعها';

  @override
  String get discoverRecentUploads => 'أحدث المقاطع';

  @override
  String discoverUpdatedAgo(String age) {
    return 'حُدِّث $age';
  }

  @override
  String discoverHoursAgo(int count) {
    return 'قبل $count ساعة';
  }

  @override
  String discoverDaysAgo(int count) {
    return 'قبل $count يوم';
  }

  @override
  String discoverMinutesAgo(int count) {
    return 'قبل $count دقيقة';
  }

  @override
  String get discoverJustNow => 'الآن';

  @override
  String get discoverAddToLibraryAction => 'إضافة إلى المكتبة';

  @override
  String get discoverStripSubscribe => 'اشتراك';

  @override
  String get subscriptionSummaryCurrentPlan => 'الخطة الحالية';

  @override
  String get subscriptionSummaryStatus => 'الحالة';

  @override
  String get subscriptionSummaryExpiration => 'الانتهاء';

  @override
  String get subscriptionSummaryDailyCredits => 'حد الرصيد اليومي';

  @override
  String get subscriptionChoosePlan => 'اختر خطتك';

  @override
  String get creditsUsageUtcDates => 'تواريخ UTC';

  @override
  String get subscriptionPackagesLink => 'حزم الرصيد';

  @override
  String get playerEchoShort => 'الصدى';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return 'السطر $line من $total';
  }

  @override
  String syncLastSyncToday(String time) {
    return 'اليوم، $time';
  }

  @override
  String get syncRowWaiting => 'بانتظار';

  @override
  String get syncRowFailed => 'فشل';

  @override
  String syncRowRetries(int count) {
    return '$count محاولات';
  }

  @override
  String get syncEntityRecording => 'التسجيل';

  @override
  String get syncEntityVocabulary => 'عنصر مفردات';

  @override
  String get assessmentWordsSection => 'كلمات';

  @override
  String get assessmentMarginOverline => 'النطق';

  @override
  String get assessmentLevelExcellent => 'ممتاز';

  @override
  String get assessmentLevelGood => 'جيد';

  @override
  String get assessmentLevelFair => 'مقبول';

  @override
  String get assessmentLevelPoor => 'يحتاج عملًا';

  @override
  String get playerMore => 'المزيد';

  @override
  String get playerMoreTranscriptSection => 'النص المكتوب';

  @override
  String get playerMoreAddSubtitleFile => 'إضافة ملف ترجمة…';

  @override
  String get playerMoreUseEmbeddedSubtitles => 'استخدام الترجمة المدمجة…';

  @override
  String get playerMoreCreateAiTranscript => 'إنشاء نص بالذكاء الاصطناعي…';

  @override
  String get playerMoreTranscribeAgain => 'نسخ مرة أخرى…';

  @override
  String get playerMoreAddWordTimings => 'إضافة توقيتات كلمات وIPA';

  @override
  String get playerMoreAddIpa => 'إضافة نطق (IPA)';

  @override
  String get playerMoreRefreshFromCloud => 'تحديث من السحابة';

  @override
  String get playerMoreEditTranscript => 'تحرير النص';

  @override
  String get transcriptEditorTitle => 'تحرير النص';

  @override
  String get transcriptEditorSave => 'حفظ';

  @override
  String get transcriptEditorSaved => 'تم تحديث النص';

  @override
  String get transcriptEditorSaveFailed => 'تعذّر حفظ النص. حاول مرة أخرى.';

  @override
  String get transcriptEditorInvalidTiming =>
      'يجب أن تكون البداية والمدة وقتين بالثواني، مثل 1.25.';

  @override
  String get transcriptEditorEmpty => 'هذه الوسائط لا نص لتحريره.';

  @override
  String get transcriptEditorNoCues => 'هذا النص لا أسطر لتحريرها.';

  @override
  String get transcriptEditorDiscardTitle =>
      'التخلّص من التعديلات غير المحفوظة؟';

  @override
  String get transcriptEditorDiscardMessage =>
      'لم تُحفظ تعديلاتك على هذا النص.';

  @override
  String get transcriptEditorDiscardConfirm => 'تخلّص';

  @override
  String transcriptEditorLineLabel(int index) {
    return 'السطر $index';
  }

  @override
  String get transcriptEditorFieldStart => 'البداية (بالثواني)';

  @override
  String get transcriptEditorFieldDuration => 'المدة (بالثواني)';

  @override
  String get playerMoreDownloadTranscript => 'تنزيل النص…';

  @override
  String get playerMoreMediaSection => 'الوسائط';

  @override
  String get playerMoreEditDetails => 'تحرير التفاصيل';

  @override
  String get playerMoreExportLoopClip => 'تصدير التكرار كمقطع…';

  @override
  String get playerMoreExportLoopClipSuccess => 'تم تصدير مقطع التكرار';

  @override
  String get playerMoreExportLoopClipFailed => 'تعذّر تصدير مقطع التكرار';

  @override
  String get playerMoreExportLoopClipFfmpegMissing =>
      'FFmpeg غير متاح على هذا الجهاز';

  @override
  String get playerMoreKeyboardShortcuts => 'اختصارات لوحة المفاتيح';

  @override
  String get subtitlesPanelTitle => 'الترجمات والعرض';

  @override
  String get subtitlesSectionSubtitles => 'الترجمات';

  @override
  String get subtitlesSectionDisplay => 'العرض';

  @override
  String get transcriptTypefaceLabel => 'نوع النص';

  @override
  String get transcriptTypefaceBook => 'كتاب';

  @override
  String get transcriptTypefaceClean => 'نظيف';

  @override
  String get subtitlesHighlightSpokenWord => 'تمييز الكلمة المنطوقة';

  @override
  String get subtitlesHighlightSpokenWordHint =>
      'ضع خطًا تحت كل كلمة عند نطقها.';

  @override
  String get subtitlesIpaUnderWords => 'IPA تحت الكلمات';

  @override
  String get subtitlesIpaUnderWordsHint => 'انقر كلمة لسماعها.';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      'أضف توقيتات الكلمات وIPA أولًا (··· المزيد).';

  @override
  String get subtitlesNeedsWordTimingsBelow =>
      'أضف توقيتات الكلمات وIPA أولًا (أدناه).';

  @override
  String get subtitlesManageFromMore => 'أضف أو استبدل النص من ··· المزيد.';

  @override
  String get transcriptEnrichRunningOwned =>
      'جارٍ إنشاء توقيتات الكلمات والنطق';

  @override
  String get transcriptEnrichRunningYoutube => 'جارٍ إنشاء النطق';

  @override
  String get playerDictateShort => 'إملاء';

  @override
  String get playerDictateHintHover =>
      'إملاء · استمع، ثم مرّر فوق سطر للاطّلاع';

  @override
  String get playerDictateHintHold => 'اضغط مطولًا للإظهار';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت ممارسة $count سطر',
      many: 'تمت ممارسة $count سطرًا',
      few: 'تمت ممارسة $count أسطر',
      two: 'تمت ممارسة سطران',
      one: 'تمت ممارسة سطر واحد',
      zero: 'لم تُمارَس أي أسطر بعد',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return 'تكرار السطر $line';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return 'تكرار الأسطر $start–$end';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '$secondsث · + يضيف سطرًا، − يسقط سطرًا';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return 'تسجيل · $elapsedث من $totalث';
  }

  @override
  String playerDockDictatingLine(int line) {
    return 'إملاء السطر $line';
  }

  @override
  String get playerDockDictateHover => 'مرّر فوق سطر للاطّلاع';

  @override
  String get playerDockDictateHold => 'اضغط مطولًا للإظهار';

  @override
  String get playerRepeatOff => 'التكرار: متوقف';

  @override
  String get playerRepeatItem => 'تكرار هذا العنصر';

  @override
  String get playerRepeatLoop => 'تكرار حلقة الصدى';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return 'المحاولة $number';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count محاولة',
      many: '$count محاولة',
      few: '$count محاولات',
      two: 'محاولتان',
      one: 'محاولة واحدة',
      zero: 'لا محاولات',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => 'لم يُقيَّم بعد · انقر للتقييم';

  @override
  String get takeNotScoredTap => 'لم يُقيَّم بعد · انقر للتقييم';

  @override
  String get takesMarginTitleClick => 'محاولاتك · انقر للتشغيل';

  @override
  String get takesMarginTitleTap => 'محاولاتك · انقر للتشغيل';

  @override
  String get takesPitchOnLoop => 'منحنى النبرة على التكرار';

  @override
  String lookupInThisAudio(String time) {
    return 'في هذا الصوت · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return 'في هذا الفيديو · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return 'المحاولة $number · التقييم';
  }

  @override
  String get settingsSectionNetwork => 'الشبكة';

  @override
  String get settingsSectionNetworkHint => 'توجيه البروكسي وVPN';

  @override
  String get settingsNetworkProxyModeTitle => 'وضع البروكسي';

  @override
  String get settingsNetworkProxyModeSystem => 'النظام';

  @override
  String get settingsNetworkProxyModeManual => 'يدوي';

  @override
  String get settingsNetworkProxyModeDirect => 'مباشر';

  @override
  String get settingsNetworkProxyModeHint =>
      'النظام يتبع بروكسي نظام تشغيلك (Clash، sing-box وما شابه). اليدوي يستخدم العنوان أدناه. المباشر يتجاوز كل بروكسي.';

  @override
  String get settingsNetworkProxyUrlLabel => 'عنوان البروكسي';

  @override
  String get settingsNetworkProxyUrlHint =>
      '127.0.0.1:7890 أو http://host:port';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'أدخل بروكسي HTTP بصيغة host:port. بروكسيات SOCKS غير مدعومة.';

  @override
  String get settingsNetworkProxySave => 'حفظ البروكسي';

  @override
  String get settingsNetworkProxySaved => 'تم حفظ إعدادات البروكسي.';

  @override
  String get settingsNetworkEffectiveTitle => 'البروكسي الفعّال';

  @override
  String get settingsNetworkEffectiveDirect => 'مباشر (بلا بروكسي)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => 'اختبار الاتصال';

  @override
  String get settingsNetworkTestRunning => 'جارٍ الاختبار...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: وصل في $ms مللي ثانية عبر $route';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: فشل عبر $route ($error)';
  }

  @override
  String get playerDictationVoiceMode => 'الصوت';

  @override
  String get playerDictationTextMode => 'نص';

  @override
  String get playerDictationVoiceHint =>
      'استمع وأعد بالصوت. انقر تسجيل عند الجاهزية.';

  @override
  String get playerDictationVoiceHintHotkey =>
      'استمع وأعد بالصوت. انقر تسجيل أو اضغط R عند الجاهزية.';

  @override
  String get playerDictationTextPlaceholder => 'اكتب ما تسمعه...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '$typed من نحو $total كلمة';
  }

  @override
  String get playerDictationCheckAnswer => 'تحقق من الإجابة';

  @override
  String get playerDictationCheckingVoice => 'جارٍ نسخ الكلام نصيًا...';

  @override
  String get playerDictationTryAgain => 'حاول مرة أخرى';

  @override
  String get playerDictationNextLine => 'السطر التالي';

  @override
  String get playerDictationRetryTranscription => 'إعادة محاولة النسخ';

  @override
  String get playerDictationLegendCorrect => 'صحيح';

  @override
  String get playerDictationLegendMissed => 'مفقود';

  @override
  String get playerDictationLegendExtra => 'إضافي';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count صحيح';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count مفقود';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count إضافي';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return 'إملاءات سابقة ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return 'دقة $accuracy%';
  }

  @override
  String get playerDictationRecordAgain => 'تسجيل مرة أخرى';

  @override
  String get playerDictationRecordRetelling => 'تسجيل الإعادة';

  @override
  String get playerDictationRecordRetellingHotkey => 'تسجيل الإعادة (R)';

  @override
  String get playerDictationHeaderListen => 'إملاء — استمع وأعد';

  @override
  String get playerDictationHeaderChecked => 'إملاء — تم التحقق';

  @override
  String get playerDictationNoSpeechDetected => 'لم يتم اكتشاف كلام';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft يعمل أصليًا على Enjoy Cloud (لا مفاتيح API مخصصة مطلوبة).';

  @override
  String craftEchoToday(int count) {
    return 'صدى اليوم ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return 'صدى يومي $current / $total';
  }

  @override
  String get craftDailyEchoNext => 'التالي';

  @override
  String get craftVariantNatural => 'طبيعي';

  @override
  String get craftVariantConcise => 'مختصر';

  @override
  String get craftVariantFormal => 'رسمي';

  @override
  String get craftUpgradeDiffLabel => 'مطوَّر من صياغتك';

  @override
  String craftChunkSaved(String phrase) {
    return 'حُفظ \"$phrase\" في المفردات';
  }

  @override
  String get craftChunkSaveHint => 'انقر للحفظ في المفردات';

  @override
  String get craftInputPlaceholder =>
      'اكتب أو اضغط مطولًا الميكروفون للتحدث...';

  @override
  String get craftLongTextHint => 'النص الطويل يُفتح مباشرة في Echo Player';

  @override
  String get craftEmptyTitle => 'حوّل الأفكار اليومية إلى كلام أصلي';

  @override
  String get craftEmptyChip1 => 'هذا الجدول يبدو ضيقًا جدًا، لنؤجّله يومين.';

  @override
  String get craftEmptyChip2 =>
      'شكرًا لبحثك في هذا بهذه السرعة — أقدّر ذلك حقًا.';

  @override
  String get craftEmptyChip3 => 'هل يمكننا شرب قهوة والتنسيق لمدة خمس دقائق؟';

  @override
  String get craftStreamingTranscribing => 'جارٍ نسخ الكلام نصيًا...';

  @override
  String get craftStreamingRewriting => 'جارٍ صياغة تعبيرات أصلية...';

  @override
  String get craftStreamingSynthesizing => 'جارٍ تركيب الصوت...';

  @override
  String get craftEntryDeletedUndo => 'تم حذف الإدخال';

  @override
  String get craftUndoAction => 'تراجع';

  @override
  String get craftEditSourceTitle => 'تحرير وإعادة صياغة';

  @override
  String get craftVoicePickerTitle => 'اختر الصوت';

  @override
  String get craftVoiceProLocked => 'متاح مع Enjoy Pro';

  @override
  String get craftMiniEchoTooltip => 'تدريب صدى مصغّر';

  @override
  String get craftTodayLabel => 'اليوم';

  @override
  String get craftYesterdayLabel => 'أمس';

  @override
  String get craftSendAction => 'إرسال';

  @override
  String get craftDeleteAction => 'حذف';

  @override
  String get craftIpaToggleTooltip => 'إظهار الرموز الصوتية';

  @override
  String get craftLanguageAndVoiceTitle => 'اللغة والصوت';

  @override
  String get craftHoldToTalk => 'اضغط مطولاً للتحدث';

  @override
  String get craftReleaseToSend => 'اترك للإرسال';

  @override
  String get craftSlideUpToCancel => 'اسحب للأعلى للإلغاء';

  @override
  String get craftReleaseToCancel => 'اترك للإلغاء';

  @override
  String get craftVoiceHoldHint => 'اضغط مطولاً للتحدث ثم اترك للإرسال';

  @override
  String get craftClickToSpeak => 'تحدث';

  @override
  String get craftOpenTextComposer => 'اكتب أو الصق نصاً';

  @override
  String get craftComposerTitle => 'اكتب فكرة';

  @override
  String get craftComposerShortHint =>
      'عبارة قصيرة · تُحفظ في Craft (طبيعي، مختصر، رسمي). النص الأطول ينتقل إلى المكتبة.';

  @override
  String get craftComposerExpand => 'توسيع';

  @override
  String craftNotesToggleLabel(int count) {
    return 'نقاط التعبير · $count';
  }

  @override
  String get craftSaveChunkAction => 'حفظ';

  @override
  String get craftChunkSavedAction => 'محفوظ';

  @override
  String get craftSaveAllChunksAction => 'حفظ كل العبارات';

  @override
  String get craftCopyExpressionAction => 'نسخ التعبير';

  @override
  String get craftMoreActionsTooltip => 'المزيد من الإجراءات';

  @override
  String get craftFullReportAction => 'التقرير الكامل';

  @override
  String get craftTapRecordHint => 'اضغط للترديد';

  @override
  String get craftRecordingLabel => 'جارٍ التسجيل…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => 'الدقة';

  @override
  String get craftShortCompleteness => 'الاكتمال';

  @override
  String get craftShortFluency => 'الطلاقة';

  @override
  String get craftShortProsody => 'الإيقاع';

  @override
  String get craftSaveToLibraryAction => 'حفظ في المكتبة';

  @override
  String get craftSaveToLibrarySuccess => 'تم الحفظ في المكتبة.';

  @override
  String get craftSaveToLibraryFailed => 'تعذّر حفظ الصوت في المكتبة.';

  @override
  String get craftDownloadAudioAction => 'تنزيل الصوت';

  @override
  String get craftDownloadAudioSuccess => 'تم تنزيل الصوت.';

  @override
  String get craftDownloadAudioFailed => 'تعذّر تنزيل الصوت.';

  @override
  String get settingsLanguageSyncDialogTitle =>
      'هل تريد تحديث إعداد اللغة المرتبط؟';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return 'يجب أن تتطابق لغة العرض مع لغتك الأم أو لغة تعلّمك. سيؤدي تغيير لغة العرض إلى $displayLanguage إلى تغيير لغتك الأم أيضًا إلى $nativeLanguage.';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return 'يجب أن تتطابق لغة العرض مع لغتك الأم أو لغة تعلّمك. سيؤدي تغيير لغتك الأم إلى $nativeLanguage إلى تغيير لغة العرض أيضًا إلى $displayLanguage.';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return 'يجب أن تتطابق لغة العرض مع لغتك الأم أو لغة تعلّمك. سيؤدي تغيير لغة تعلّمك إلى $learningLanguage إلى تغيير لغة العرض أيضًا إلى $displayLanguage.';
  }

  @override
  String get settingsLanguageSyncConfirmAction => 'تأكيد';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count رصيد/يوم';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count رصيد/يوم ($multiplier× مجاني)';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => 'إدارة الفوترة';

  @override
  String subscriptionManageInStore(String store) {
    return 'الإدارة في $store';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return 'يُفوتر عبر $store. يمكنك إدارة اشتراكك أو تغييره أو إلغاؤه من $store.';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return 'أدخل بين $min و$max شهرًا';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% إضافي';
  }

  @override
  String get subscriptionRestorePurchases => 'استعادة المشتريات';

  @override
  String get subscriptionRestorePurchasesSuccess => 'تمت استعادة المشتريات.';

  @override
  String get subscriptionRestorePurchasesEmpty =>
      'لم يتم العثور على مشتريات سابقة لاستعادتها.';

  @override
  String get subscriptionManageSubscription => 'إدارة الاشتراك';

  @override
  String get subscriptionPrivacyPolicy => 'سياسة الخصوصية';

  @override
  String get subscriptionTermsOfUse => 'شروط الاستخدام';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      'يتجدد الاشتراك تلقائيًا ما لم يتم إلغاؤه قبل 24 ساعة على الأقل من نهاية الفترة الحالية. يمكنك الإدارة أو الإلغاء في أي وقت من إعدادات حساب المتجر.';

  @override
  String get subscriptionStoreConflictStripeActive =>
      'لديك اشتراك نشط بفوترة خارجية. يُرجى إدارته أو إلغاؤه قبل الاشتراك عبر المتجر.';

  @override
  String get subscriptionStorePurchaseSuccess => 'تم تحديث الاشتراك.';

  @override
  String creditsPackageStoreGranted(String credits) {
    return 'تمت إضافة $credits رصيد دائم.';
  }

  @override
  String get creditsPackageTierStarter => 'المبتدئ';

  @override
  String get creditsPackageTierStandard => 'القياسي';

  @override
  String get creditsPackageTierPro => 'الاحترافي';

  @override
  String get authDeleteAccount => 'حذف الحساب';

  @override
  String get authDeleteAccountHint => 'حذف حسابك وبياناتك السحابية نهائيًا';

  @override
  String get authDeleteAccountConfirmTitle => 'هل تريد حذف الحساب؟';

  @override
  String get authDeleteAccountConfirmMessage =>
      'سيتم حذف حسابك وبياناتك السحابية نهائيًا. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      'لا يؤدي حذف حسابك إلى إلغاء اشتراك App Store تلقائيًا. يُرجى إلغاؤه من إعدادات حساب Apple لتجنب أي رسوم مستقبلية.';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      'لا يؤدي حذف حسابك إلى إلغاء اشتراك Google Play تلقائيًا. يُرجى إلغاؤه من إعدادات اشتراكات Google Play لتجنب أي رسوم مستقبلية.';

  @override
  String get authDeleteAccountManageAppleSubscription =>
      'إدارة اشتراكات App Store';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'إدارة اشتراكات Google Play';

  @override
  String get authDeleteAccountConfirmAction => 'حذف نهائي';

  @override
  String get authDeleteAccountSuccess => 'تم حذف الحساب';

  @override
  String get authDeleteAccountFailed =>
      'تعذر حذف حسابك. يُرجى المحاولة مرة أخرى.';

  @override
  String get authDeleteAccountRateLimited =>
      'محاولات كثيرة جدًا. يُرجى المحاولة لاحقًا.';

  @override
  String get authDeleteAccountSessionExpired =>
      'انتهت صلاحية الجلسة. يُرجى تسجيل الدخول مرة أخرى.';

  @override
  String get authDeleteAccountSubscriptionLinkFailed =>
      'تعذر فتح إعدادات الاشتراكات.';

  @override
  String get subtitlesImportPreviewTitle => 'معاينة الترجمة ثنائية اللغة';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أسطر',
      one: 'سطر واحد',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => 'فصل إلى مسار التدريب والترجمة';

  @override
  String get subtitlesImportSplitModeSingle => 'الاحتفاظ كمسار واحد';

  @override
  String get subtitlesImportPrimaryLanguageLabel => 'لغة مسار التدريب';

  @override
  String get subtitlesImportSecondaryLanguageLabel => 'لغة مسار الترجمة';

  @override
  String get subtitlesImportSwapTracks => 'تبديل المسارين';

  @override
  String get subtitlesImportPreviewPrimaryLabel => 'التدريب';

  @override
  String get subtitlesImportPreviewTranslationLabel => 'الترجمة';

  @override
  String get subtitlesImportSameLanguageError =>
      'اختر لغتين مختلفتين لمسار التدريب ومسار الترجمة.';

  @override
  String get subtitlesImportPreviewHint =>
      'تُحفظ أسطر الترجمة في مسار منفصل حتى يتحقق التظليل والإملاء من مسار التدريب فقط.';

  @override
  String get asrPreflightTitle => 'إنشاء نص بالذكاء الاصطناعي؟';

  @override
  String asrPreflightBody(String eta, int credits) {
    return 'الوقت المقدر: $eta · الرصيد المقدر: $credits. يستخدم هذا رصيد التفريغ السحابي.';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return 'قد يستغرق إنشاء نص لصوت مدته $minutes دقيقة عدة دقائق (حوالي $eta) ويستهلك قرابة $credits رصيد. هل تريد المتابعة؟';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'تم العثور على $count مسارات ترجمة محلية واستيرادها بدلًا من التفريغ السحابي.',
      one:
          'تم العثور على مسار ترجمة محلي واحد واستيراده بدلًا من التفريغ السحابي.',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '~$seconds ث';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '~$minutes د';
  }

  @override
  String get importFailureTitle => 'تعذّر إكمال الاستيراد';

  @override
  String get importFailureChooseSubtitle => 'اختيار ملف ترجمة';

  @override
  String get importFailureTrySample => 'جرّب مقطع العيّنة';

  @override
  String importBatchProgress(int current, int total) {
    return 'جارٍ استيراد $current من $total…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم استيراد $count عناصر',
      one: 'تم استيراد عنصر واحد',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return 'تم استيراد $succeeded من $total. فشل $failed.';
  }

  @override
  String get homeSampleLaunchFailed => 'تعذر فتح المقطع التجريبي.';

  @override
  String get homeEntrySampleTitle => 'تدرّب على المقطع التجريبي';

  @override
  String get homeEntrySampleHint =>
      'انطق أول جملة خلال أقل من 60 ثانية عبر 3 عبارات يومية مختارة.';

  @override
  String get homeEntryCraftTitle => 'عبّر مباشرة في Craft';

  @override
  String get homeEntryCraftHint =>
      'حوّل أي فكرة إلى إنجليزية طبيعية وتدرّب فوراً دون الحاجة إلى وسائط.';

  @override
  String get homeEntryOwnMediaTitle => 'استيراد فيديو أو صوت';

  @override
  String get homeEntryOwnMediaHint =>
      'اختر ملفاً محلياً أو رابط YouTube مع الترجمة لبدء التظليل الصوتي.';

  @override
  String get craftFromPlayerLabel => 'من المشغّل';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return 'من المشغّل · السطر $lineNumber';
  }

  @override
  String get craftBackToPlayer => 'العودة إلى المشغّل';

  @override
  String get craftUseBorrowedLine => 'استخدام هذه الجملة';

  @override
  String get playerMoreCraftCurrentLine => 'تدرّب على هذا السطر في Craft';

  @override
  String get todayFiveOverline => '5 دقائق اليوم';

  @override
  String get todayFiveTitle => 'جلسة تحدث يومية قصيرة';

  @override
  String get todayFiveStartAction => 'ابدأ تمرين 5 دقائق';

  @override
  String todayFiveLineCount(int count) {
    return '$count جمل';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '$count من الأمس';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '$count للمراجعة';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '$count جديدة';
  }

  @override
  String todayFiveMixSample(int count) {
    return '$count تجريبية';
  }

  @override
  String get todayFiveSampleFallbackHint =>
      'ابدأ بـ 3 عبارات يومية مختارة ريثما تنمو سجلاتك.';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => 'الأمس';

  @override
  String get todayFiveSlotStruggle => 'تحتاج مراجعة';

  @override
  String get todayFiveSlotFresh => 'جديدة';

  @override
  String get todayFiveSlotSample => 'مقطع تجريبي';

  @override
  String get todayFiveListenOnlyToggle => 'وضع الاستماع فقط';

  @override
  String get todayFiveListenOnlyHint =>
      'لا تستطيع التحدث الآن؟ استمع للجملة وحدّدها كمكتملة.';

  @override
  String get todayFiveSpeakingHint =>
      'انطق الجملة بصوت مسموع مرة أو مرتين ثم تابع.';

  @override
  String todayFivePreviousScore(int score) {
    return 'النتيجة السابقة: $score';
  }

  @override
  String get todayFiveOpenSample => 'فتح المقطع التجريبي';

  @override
  String get todayFiveOpenInCraft => 'فتح في Craft';

  @override
  String get todayFiveOpenInPlayer => 'فتح في المشغّل';

  @override
  String get todayFiveSkipAction => 'تخطي';

  @override
  String get todayFiveMarkDoneAction => 'تم · التالي';

  @override
  String get todayFiveMarkListenedAction => 'استمعت · التالي';

  @override
  String get todayFiveSummaryTitle => 'اكتملت جلسة اليوم';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return 'انتهت خلال $elapsed. واصل غداً.';
  }

  @override
  String get todayFiveSummaryPracticed => 'نُطقت';

  @override
  String get todayFiveSummaryListened => 'استماع فقط';

  @override
  String get todayFiveSummarySkipped => 'متخطاة';

  @override
  String get todayFiveSummaryDoneAction => 'العودة للرئيسية';
}

/// The translations for Arabic, as used in Egypt (`ar_EG`).
class AppLocalizationsArEg extends AppLocalizationsAr {
  AppLocalizationsArEg() : super('ar_EG');

  @override
  String get appTitle => 'Enjoy Player';

  @override
  String get libraryTitle => 'المكتبة';

  @override
  String get librarySourceLocal => 'محلي';

  @override
  String get librarySourceCloud => 'السحابة';

  @override
  String get librarySourceCloudEyebrow => 'السحابة';

  @override
  String get librarySourceSwitchSemantics => 'مصدر المكتبة';

  @override
  String get librarySourceToggleToCloud => 'التبديل إلى السحابة';

  @override
  String get librarySourceToggleToLocal => 'التبديل إلى المحلي';

  @override
  String get homeTitle => 'الرئيسية';

  @override
  String get homeRecentMedia => 'الوسائط الأخيرة';

  @override
  String get homeGreetingMorning => 'صباح الخير';

  @override
  String get homeGreetingAfternoon => 'مساء الخير';

  @override
  String get homeGreetingEvening => 'مساء الخير';

  @override
  String homeGreetingNamed(String greeting, String name) {
    return '$greeting، $name';
  }

  @override
  String get homeEmptyTitle => 'لا توجد وسائط أخيرة';

  @override
  String get homeContinuePracticing => 'متابعة التدريب';

  @override
  String homeContinueProgressSemantics(int percent) {
    return '$percent بالمائة مكتمل';
  }

  @override
  String homeContinueOpenSemantics(String title) {
    return 'متابعة التدريب، $title';
  }

  @override
  String get homeEmptyHint => 'استورد وسائط أو أفلت ملفًا هنا للبدء.';

  @override
  String get libraryTabAudio => 'صوت';

  @override
  String get libraryTabVideo => 'فيديو';

  @override
  String get libraryEmptyAudioTitle => 'تعذّر العثور على أي صوت';

  @override
  String get libraryEmptyAudioHint => 'لا تحتوي مكتبتك على أي محتوى صوتي.';

  @override
  String get libraryEmptyVideoTitle => 'تعذّر العثور على أي فيديو';

  @override
  String get libraryEmptyVideoHint => 'لا تحتوي مكتبتك على أي محتوى فيديو.';

  @override
  String get librarySearchNoMatchesTitle => 'لا نتائج';

  @override
  String get librarySearchNoMatchesHint => 'لا شيء في مكتبتك يطابق هذا البحث.';

  @override
  String get librarySearchHint => 'بحث في المكتبة';

  @override
  String get librarySearchClear => 'مسح البحث';

  @override
  String get libraryDeleteFailed => 'تعذّرت إزالة هذا العنصر. حاول مرة أخرى.';

  @override
  String get transcriptAccessibilityTranscriptList => 'النص المكتوب';

  @override
  String transcriptAccessibilityCue(String time, String snippet) {
    return '$time. $snippet';
  }

  @override
  String get transcriptAccessibilityCurrentLine => 'سطر التشغيل الحالي.';

  @override
  String get transcriptAccessibilityEchoRegion => 'منطقة تدريب الصدى.';

  @override
  String get transcriptAccessibilityEchoCurrentLine => 'سطر الصدى الحالي.';

  @override
  String transcriptLineRecordingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تسجيل',
      many: '$count تسجيلًا',
      few: '$count تسجيلات',
      two: 'تسجيلان',
      one: 'تسجيل واحد',
      zero: 'لا توجد تسجيلات',
    );
    return '$_temp0';
  }

  @override
  String get transcriptErrorFriendlyTitle => 'النص غير متاح';

  @override
  String get transcriptErrorFriendlyHint =>
      'جرّب اختيار مسار ترجمة آخر أو استيراد ملف.';

  @override
  String get transcriptErrorYoutubeHint =>
      'تعذّر تحميل ترجمة هذا الفيديو. تحقّق من الاتصال وأعد المحاولة (قد لا تتوفر ترجمة لبعض الفيديوهات).';

  @override
  String get transcriptFetchingSubtitles => 'جارٍ جلب الترجمات…';

  @override
  String get asrStatusExtracting => 'جارٍ استخراج الصوت…';

  @override
  String get asrStatusUploading => 'جارٍ رفع الصوت…';

  @override
  String get asrLanguageTitle => 'اللغة المنطوقة';

  @override
  String get asrLanguageAutoDetect => 'اكتشاف اللغة تلقائيًا';

  @override
  String get asrStatusRecognizing => 'جارٍ التعرّف…';

  @override
  String get asrStatusPolling => 'جارٍ النسخ النصي…';

  @override
  String get asrStatusSaving => 'جارٍ الحفظ…';

  @override
  String get asrStatusSuccess => 'النص جاهز';

  @override
  String get asrStatusCancelled => 'أُلغي';

  @override
  String get asrErrorGeneric => 'تعذّر إنشاء النص';

  @override
  String get asrErrorFfmpegUnavailable =>
      'استخراج الصوت غير متاح على هذا الجهاز';

  @override
  String get asrErrorFfmpegUnavailableHint =>
      'ثبّت ffmpeg أو استخدم ملف فيديو آخر.';

  @override
  String get asrErrorNoAudioTrack => 'لا يحتوي هذا الملف على صوت للنسخ';

  @override
  String get asrErrorExtractionFailed => 'تعذّر استخراج الصوت. حاول مرة أخرى.';

  @override
  String get asrErrorFileTooLarge => 'هذا الملف كبير جدًا للنسخ النصي';

  @override
  String get asrErrorUnsupportedSource => 'هذا المصدر غير مدعوم';

  @override
  String get asrErrorUnsupportedMedia =>
      'صيغة الصوت هذه غير مدعومة للنسخ الطويل';

  @override
  String get asrErrorProviderTimeout => 'انتهت مهلة النسخ. حاول مرة أخرى.';

  @override
  String get asrErrorProviderRetryable => 'فشل النسخ. حاول مرة أخرى.';

  @override
  String get asrErrorByokMissing => 'أعدّ مزوّد الذكاء الاصطناعي لإنشاء نص';

  @override
  String get asrErrorByokMissingHint =>
      'افتح الإعدادات ← مزوّدو الذكاء الاصطناعي لإضافة بيانات الاعتماد.';

  @override
  String get asrErrorCreditsExhausted => 'لقد استنفدت رصيد Enjoy الخاص بك';

  @override
  String get asrErrorCreditsExhaustedHint => 'رقِّ خطتك لمواصلة إنشاء النصوص.';

  @override
  String get asrErrorProviderAuth =>
      'رفض مزوّد الذكاء الاصطناعي بيانات الاعتماد هذه. افتح الإعدادات ← مزوّدو الذكاء الاصطناعي للتحقق من مفتاحك.';

  @override
  String get asrErrorSessionExpired => 'انتهت جلستك. سجّل الدخول مرة أخرى.';

  @override
  String get asrErrorRateLimited =>
      'طلبات كثيرة جدًا. انتظر لحظة وحاول مرة أخرى.';

  @override
  String get asrErrorServiceUnavailable =>
      'خدمة النسخ غير متاحة مؤقتًا. حاول لاحقًا.';

  @override
  String get asrErrorNetwork => 'خطأ في الشبكة. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get asrErrorNoSpeech => 'لم يتم اكتشاف كلام في هذا الصوت';

  @override
  String get asrLongMediaConfirmTitle => 'قد يستغرق هذا بعض الوقت';

  @override
  String asrLongMediaConfirmBody(int minutes) {
    return 'قد يستغرق إنشاء نص لصوت مدته $minutes دقيقة عدة دقائق ويستهلك رصيدًا كبيرًا. هل تتابع؟';
  }

  @override
  String get asrLongMediaConfirmContinue => 'متابعة';

  @override
  String get asrLongMediaConfirmCancel => 'إلغاء';

  @override
  String get actionOpenFiles => 'فتح ملف (ملفات)';

  @override
  String get actionImport => 'استيراد';

  @override
  String get importFromFile => 'من ملف…';

  @override
  String get importFromYoutube => 'من رابط YouTube…';

  @override
  String get discoverTitle => 'اكتشف';

  @override
  String get discoverBrowseAction => 'تصفّح اكتشف';

  @override
  String get discoverRecommendedHeading => 'موصى به';

  @override
  String get discoverSubscriptionsHeading => 'الاشتراكات';

  @override
  String get discoverTimelineHeading => 'أحدث المقاطع';

  @override
  String get discoverSubscribeTitle => 'الاشتراك في القناة';

  @override
  String get discoverSubscribeHint => 'الصق رابط قناة YouTube أو معرّف @.';

  @override
  String get discoverSubscribePlaceholder => 'https://www.youtube.com/@channel';

  @override
  String get discoverSubscribeAction => 'اشتراك';

  @override
  String get discoverSubscribed => 'تم الاشتراك في القناة';

  @override
  String get discoverSubscribedLabel => 'مشترك';

  @override
  String get discoverSubscribeFailed => 'تعذّر الاشتراك في تلك القناة.';

  @override
  String get discoverUnsubscribeAction => 'إلغاء الاشتراك';

  @override
  String get discoverUnsubscribed => 'تم إلغاء الاشتراك في القناة';

  @override
  String get discoverViewFeed => 'عرض الخلاصة';

  @override
  String get discoverAddToLibrary => 'إضافة إلى المكتبة';

  @override
  String get discoverAddedToLibrary => 'أُضيف إلى مكتبتك';

  @override
  String get discoverAddFailed => 'تعذّرت إضافة هذا الفيديو.';

  @override
  String get discoverInLibrary => 'في المكتبة';

  @override
  String get discoverPlay => 'تشغيل';

  @override
  String get discoverFeedEmptyTitle => 'لا فيديوهات في الخلاصة بعد';

  @override
  String get discoverFeedEmptyHint =>
      'اشترك في قناة وحدّث لتحميل أحدث المقاطع.';

  @override
  String get discoverFeedErrorTitle => 'تعذّر تحميل الخلاصة';

  @override
  String get discoverFeedErrorHint => 'تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get discoverRetry => 'إعادة المحاولة';

  @override
  String get discoverRefreshPartialFailed => 'تعذّر تحديث بعض خلاصات القنوات.';

  @override
  String discoverRefreshPartialFailedDetail(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      many: '$count قناة',
      few: '$count قنوات',
      two: 'قناتان',
      one: 'قناة واحدة',
      zero: 'أي قناة',
    );
    return 'تعذّر تحديث $_temp0: $names';
  }

  @override
  String discoverRefreshSingleFailed(Object name) {
    return 'تعذّر تحديث $name.';
  }

  @override
  String get discoverRecommendedLoadFailed => 'تعذّر تحميل القنوات الموصى بها.';

  @override
  String get discoverSubscriptionsLoadFailed => 'تعذّر تحميل الاشتراكات.';

  @override
  String get discoverNoSubscriptionsHint =>
      'اشترك في قناة موصى بها أو الصق رابط قناة.';

  @override
  String get discoverManageChannels => 'إدارة القنوات';

  @override
  String get discoverFilterAll => 'الكل';

  @override
  String get discoverYourChannelsHeading => 'قنواتك';

  @override
  String get discoverRecommendedAllSubscribed =>
      'أنت مشترك في جميع القنوات الموصى بها.';

  @override
  String get discoverSourceNotFound => 'تعذّر العثور على مصدر YouTube هذا.';

  @override
  String get discoverSourceUnavailable =>
      'هذا المصدر لم يعد متاحًا (محذوف أو خاص).';

  @override
  String get discoverNetworkError =>
      'لا اتصال بالإنترنت. تحقق من شبكتك وحاول مرة أخرى.';

  @override
  String get discoverWorkerError =>
      'تعذّر الوصول إلى خادم الخلاصة. حاول لاحقًا.';

  @override
  String get discoverInvalidUrl =>
      'تعذّر قراءة رابط YouTube صالح. جرّب رابط قناة أو @معرّف أو قائمة تشغيل.';

  @override
  String get discoverAlreadySubscribed => 'مشترك مسبقًا في هذا المصدر.';

  @override
  String get discoverSourceTypeChannel => 'قناة';

  @override
  String get discoverSourceTypePlaylist => 'قائمة تشغيل';

  @override
  String get youtubeImportTitle => 'استيراد فيديو YouTube';

  @override
  String get youtubeImportHint => 'الصق رابط YouTube أو معرّف فيديو';

  @override
  String get youtubeImportInvalid => 'تعذّر قراءة معرّف فيديو YouTube صالح.';

  @override
  String get youtubeImporting => 'جارٍ إضافة الفيديو…';

  @override
  String get youtubeBadge => 'YouTube';

  @override
  String get youtubeLoginTooltip => 'حساب YouTube';

  @override
  String get youtubeOpenInBrowser => 'فتح في المتصفح';

  @override
  String get youtubeLoginClose => 'إغلاق';

  @override
  String get youtubeLoginScreenTitle => 'تسجيل دخول YouTube';

  @override
  String get youtubeLogout => 'تسجيل الخروج (مسح ملفات تعريف الارتباط)';

  @override
  String get youtubeUnavailableOnDevice => 'YouTube غير متاح على هذا الجهاز.';

  @override
  String get youtubeUnavailableRuntimeMissing =>
      'بيئة تشغيل YouTube غير مثبّتة على هذا الجهاز.';

  @override
  String get youtubeUnavailableRuntimeInitFailed =>
      'فشل بدء تشغيل YouTube على هذا الجهاز.';

  @override
  String get youtubeUnavailableCodecsMissing =>
      'ترميزات فيديو YouTube مفقودة على هذا الجهاز. ثبّت إضافات GStreamer (gst-plugins-good، gst-plugins-bad، gst-libav) وأعد تشغيل التطبيق.';

  @override
  String get youtubeUnavailableDisabledByBuild =>
      'تشغيل YouTube معطّل في هذا الإصدار.';

  @override
  String get youtubeTapToPlayHint => 'انقر الفيديو للتشغيل';

  @override
  String get youtubeVideoStallRelaunch =>
      'لا تستطيع وحدة GPU هذه عرض فيديو YouTube. أعد تشغيل التطبيق لاستعادة الفيديو بالعرض البرمجي.';

  @override
  String get searchHint => 'بحث';

  @override
  String get transportRepeat => 'تكرار';

  @override
  String get transportFullscreen => 'ملء الشاشة';

  @override
  String get transportExitFullscreen => 'خروج من ملء الشاشة';

  @override
  String get transportMore => 'المزيد';

  @override
  String get transportCollapse => 'طي المشغّل';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get importMedia => 'استيراد وسائط';

  @override
  String get importingMedia => 'جارٍ استيراد الوسائط…';

  @override
  String get importMediaFailed => 'تعذّر استيراد هذا الملف.';

  @override
  String get importUnsupportedFileType =>
      'نوع الملف هذا غير مدعوم. اختر ملف صوت أو فيديو.';

  @override
  String get noMediaYet => 'لا وسائط بعد';

  @override
  String get tapImportToAdd => 'استورد صوتًا أو فيديو من شريط الأدوات.';

  @override
  String get navMainLabel => 'التنقل الرئيسي';

  @override
  String get miniPlayerMediaVideo => 'فيديو';

  @override
  String get miniPlayerMediaAudio => 'صوت';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get settingsSectionAppearance => 'المظهر';

  @override
  String get settingsAppearanceSubtitle => 'السمة تتبع إعدادات نظامك.';

  @override
  String get settingsSectionAbout => 'حول';

  @override
  String get settingsAboutSubtitle => 'Enjoy Player — نصوص محلية وقراءة ظلية.';

  @override
  String get settingsThemeRowTitle => 'السمة';

  @override
  String get settingsThemeDarkLocked => 'تتبع مظهر نظامك.';

  @override
  String get settingsThemeSystem => 'النظام';

  @override
  String get settingsThemeLight => 'فاتح';

  @override
  String get settingsThemeDark => 'داكن';

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get previousLine => 'السطر السابق';

  @override
  String get nextLine => 'السطر التالي';

  @override
  String get replayLine => 'إعادة تشغيل السطر';

  @override
  String get echoMode => 'وضع الصدى';

  @override
  String get playerListenModeTitle => 'استماع';

  @override
  String get playerDockHideText => 'إخفاء النص';

  @override
  String playerDockLinePosition(int line, int total) {
    return 'السطر $line من $total';
  }

  @override
  String get playerDockLooping => '· قيد التكرار';

  @override
  String playerDockLinesSpanPosition(int start, int end, int total) {
    return 'الأسطر $start–$end من $total';
  }

  @override
  String get exitEchoMode => 'خروج من وضع الصدى';

  @override
  String get transcript => 'النص المكتوب';

  @override
  String get transcriptNowReading => 'يُقرأ الآن';

  @override
  String get playerTranscriptResizeHint => 'اسحب لتغيير حجم لوحة النص';

  @override
  String get importSubtitle => 'استيراد الترجمة';

  @override
  String get noTranscript => 'لا نص بعد';

  @override
  String get transcriptEmptyOverline => 'النص المكتوب';

  @override
  String get transcriptEmptyGenerateDesc =>
      'انسخ الكلام في هذا العنصر نصيًا. يستخدم الرصيد.';

  @override
  String get transcriptEmptyExtractDesc =>
      'استخدم مسارات الترجمة داخل الملف، إن وجدت.';

  @override
  String get transcriptEmptyImportDesc => 'استورد ملف .srt أو .vtt واختر لغته.';

  @override
  String get importSrtOrVtt => 'استورد ملف .srt أو .vtt.';

  @override
  String get loading => 'جارٍ التحميل…';

  @override
  String get error => 'خطأ';

  @override
  String get playerOpenGenericError => 'تعذّر فتح هذا العنصر.';

  @override
  String playbackRateTimes(String rate) {
    return '$rate×';
  }

  @override
  String get speed => 'السرعة';

  @override
  String get volume => 'مستوى الصوت';

  @override
  String get transportMute => 'كتم';

  @override
  String get transportUnmute => 'إلغاء الكتم';

  @override
  String get repeatNone => 'التكرار متوقف';

  @override
  String get repeatSegment => 'تكرار المقطع';

  @override
  String get settingsPlaceholder => 'ستظهر تفضيلات المشغّل هنا.';

  @override
  String get subtitles => 'الترجمات';

  @override
  String get subtitlesPrimary => 'الأساسي';

  @override
  String get subtitlesTranslation => 'الترجمة (اختياري)';

  @override
  String get subtitlesNone => 'لا شيء';

  @override
  String get subtitlesNotSelected => 'غير محدد';

  @override
  String get subtitlesImportFile => 'استيراد ملف ترجمة…';

  @override
  String get subtitlesDeleteTrack => 'حذف المسار';

  @override
  String get importSubtitleSuccess => 'تم استيراد الترجمة';

  @override
  String get noTranscriptHint =>
      'أضف ملف ترجمة، أو استخرج الترجمة المدمجة، أو أنشئ نصًا بالذكاء الاصطناعي.';

  @override
  String get noTranscriptHintRemote =>
      'تُحمَّل ترجمات السحابة تلقائيًا عند توفرها. افتح قائمة CC للتحديث.';

  @override
  String get transcriptEmptyExtract => 'استخراج';

  @override
  String get transcriptEmptyAddSubtitle => 'إضافة ترجمة';

  @override
  String get transcriptEmptyGenerate => 'نص الذكاء الاصطناعي';

  @override
  String get subtitlesGenerate => 'نص الذكاء الاصطناعي';

  @override
  String get subtitlesRegenerate => 'إعادة إنشاء النص';

  @override
  String get subtitlesExtractEmbedded => 'استخراج الترجمات المدمجة';

  @override
  String get subtitlesRefreshCloud => 'تحديث النصوص من السحابة';

  @override
  String get subtitlesImportLanguageTitle => 'لغة الترجمة';

  @override
  String get subtitlesImportLanguageHint =>
      'رمز BCP-47 (مثل en، zh-TW). استخدم und إذا لم تعرف.';

  @override
  String get subtitlesImportLanguageFieldLabel => 'رمز اللغة';

  @override
  String get subtitlesProviderOfficial => 'رسمي';

  @override
  String get subtitlesProviderAuto => 'تلقائي';

  @override
  String get subtitlesProviderAi => 'AI';

  @override
  String get subtitlesProviderUser => 'مستخدم';

  @override
  String get subtitlesAutoTranslate => 'ترجمة تلقائية';

  @override
  String subtitlesAutoTranslateLanguageChip(String language) {
    return 'إلى $language';
  }

  @override
  String get subtitlesAutoTranslateRetranslateLine => 'إعادة ترجمة هذا السطر';

  @override
  String get subtitlesAutoTranslateBlockedStalePrimary =>
      'تغيّرت الترجمة الأساسية. ستعيد الترجمة التلقائية البناء من الأساسي الجديد.';

  @override
  String get subtitlesAutoTranslateLineFailed => 'تعذّرت ترجمة هذا السطر';

  @override
  String get subtitlesAutoTranslatePendingLine => 'جارٍ الترجمة…';

  @override
  String get subtitlesAutoTranslateBlockedSignedOut =>
      'سجّل الدخول لاستخدام الترجمة التلقائية.';

  @override
  String get subtitlesAutoTranslateBlockedSameLanguage =>
      'الترجمة التلقائية غير لازمة عندما تطابق لغتك الأم الترجمة الأساسية.';

  @override
  String get subtitlesAutoTranslateBlockedNoPrimary =>
      'اختر ترجمة أساسية أولًا.';

  @override
  String get subtitlesAutoTranslateBlockedCredits =>
      'رصيد غير كافٍ للترجمة. تحقق من اشتراكك.';

  @override
  String get subtitlesExtractNoTracks =>
      'لا مسارات ترجمة مدمجة في هذا الملف (فيديو وصوت فقط). إذا كان لديك ملف .srt أو .vtt منفصل، استخدم استيراد ملف.';

  @override
  String subtitlesExtractedCount(int count) {
    return 'تم استخراج $count مسار ترجمة.';
  }

  @override
  String get subtitlesRefreshDone => 'تم تحديث النصوص من السحابة.';

  @override
  String get transcriptDownloadDialogTitle => 'تنزيل النص';

  @override
  String get transcriptDownloadFormatSrtLabel => 'SRT';

  @override
  String get transcriptDownloadFormatSrtHint => 'ملف ترجمة SubRip (.srt)';

  @override
  String get transcriptDownloadFormatVttLabel => 'VTT';

  @override
  String get transcriptDownloadFormatVttHint => 'ملف ترجمة WebVTT (.vtt)';

  @override
  String get transcriptDownloadEmpty => 'لا نص لتنزيله بعد.';

  @override
  String get transcriptDownloadSuccess => 'تم تنزيل النص.';

  @override
  String get transcriptDownloadError => 'تعذّر تنزيل النص.';

  @override
  String get subtitlesNoPlayableUri =>
      'تعذّر العثور على ملف قابل للتشغيل لهذا العنصر.';

  @override
  String get expandEchoBackward => 'توسيع الصدى للخلف';

  @override
  String get expandEchoForward => 'توسيع الصدى للأمام';

  @override
  String get shrinkEchoBackward => 'تقليص الصدى للخلف';

  @override
  String get shrinkEchoForward => 'تقليص الصدى للأمام';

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
  String get shadowReadingTitle => 'القراءة الظلية';

  @override
  String get shadowReadingHint =>
      'تدرّب على النطق مع هذا المقطع. سجّل صوتك وقارن النبرة بالمرجع.';

  @override
  String get shadowReadingReferenceSnippet => 'المرجع';

  @override
  String get pitchContourTitle => 'منحنى النبرة';

  @override
  String get pitchContourError => 'تعذّر تحليل نبرة هذا المقطع.';

  @override
  String get pitchContourWaveform => 'الموجة الصوتية';

  @override
  String get pitchContourReference => 'النبرة الأصلية';

  @override
  String get pitchContourUser => 'نبرتك';

  @override
  String get pitchContourAnalyzing => 'جارٍ تحليل النبرة…';

  @override
  String get shadowRecordingExisting => 'المحاولات المحفوظة';

  @override
  String get shadowRecordingEmpty => 'لا تسجيلات لهذا المقطع بعد.';

  @override
  String get shadowRecordingTake => 'محاولة';

  @override
  String get shadowTakesLabel => 'محاولات';

  @override
  String get shadowTakesEmptyPrefix => 'لا تسجيلات لهذا المقطع بعد. اضغط';

  @override
  String get shadowTakesEmptySuffix => 'وقلها بعده.';

  @override
  String get shadowRecordingPlay => 'تشغيل';

  @override
  String get shadowRecordingPause => 'إيقاف مؤقت';

  @override
  String get shadowRecordingChooseTake => 'تبديل المحاولة';

  @override
  String get shadowRecordingDelete => 'حذف';

  @override
  String get shadowRecordingDeleteConfirmTitle => 'حذف هذه المحاولة؟';

  @override
  String shadowRecordingDeleteConfirmMessage(String takeLabel) {
    return 'سيتم حذف $takeLabel نهائيًا. لا يمكن التراجع.';
  }

  @override
  String get shadowRecordingRecord => 'تسجيل';

  @override
  String get shadowRecordingStop => 'إيقاف';

  @override
  String get shadowRecordingMicDenied => 'إذن الميكروفون مطلوب للتسجيل.';

  @override
  String shadowRecordingSaveFailed(String reason) {
    return 'تعذّر حفظ التسجيل: $reason';
  }

  @override
  String get settingsSectionAi => 'AI';

  @override
  String get settingsSectionAiHint =>
      'اختر Enjoy AI أو استخدم مفاتيح API الخاصة بك.';

  @override
  String get settingsAiProvidersTileTitle => 'مزوّدو الذكاء الاصطناعي';

  @override
  String get settingsAiProvidersTileSubtitle =>
      'Enjoy AI افتراضيًا، أو استخدم مفاتيحك لكل ميزة';

  @override
  String get settingsAiProvidersTitle => 'مزوّدو الذكاء الاصطناعي';

  @override
  String get settingsAiProvidersSubtitle =>
      'اضبط كيف يستدعي Enjoy Player الذكاء الاصطناعي لكل ميزة.';

  @override
  String get settingsAiProvidersPrivacyNotice =>
      'تُخزَّن مفاتيح API بأمان على هذا الجهاز فقط ولا تُزامَن أبدًا إلى سحابة Enjoy.';

  @override
  String get settingsAiProvidersEnjoyAi => 'Enjoy AI';

  @override
  String get settingsAiProvidersByok => 'مفتاح API الخاص بك';

  @override
  String get settingsAiProvidersModalityLlm => 'نماذج اللغة';

  @override
  String get settingsAiProvidersModalityLlmHint =>
      'المحادثة والترجمة والقاموس والترجمة السياقية';

  @override
  String get settingsAiProvidersModalityAsr => 'التعرف على الكلام';

  @override
  String get settingsAiProvidersModalityAsrHint => 'نسخ الصوت إلى نص';

  @override
  String get settingsAiProvidersModalityTts => 'تحويل النص إلى كلام';

  @override
  String get settingsAiProvidersModalityTtsHint => 'تركيب صوت منطوق من نص';

  @override
  String get settingsAiProvidersModalityAssessment => 'تقييم النطق';

  @override
  String get settingsAiProvidersModalityAssessmentHint =>
      'تقييم محاولات القراءة الظلية بـ Azure Speech';

  @override
  String get settingsAiProvidersLlmSpecLabel => 'البروتوكول';

  @override
  String get settingsAiProvidersLlmSpecOpenAi => 'متوافق مع OpenAI';

  @override
  String get settingsAiProvidersLlmSpecAnthropic => 'متوافق مع Anthropic';

  @override
  String get settingsAiProvidersLlmSpecGoogle => 'متوافق مع Google';

  @override
  String get settingsAiProvidersPresetsLabel => 'الإعدادات المسبقة';

  @override
  String get settingsAiProvidersBaseUrlLabel => 'رابط الأساس';

  @override
  String get settingsAiProvidersBaseUrlHint => 'https://api.example.com/v1';

  @override
  String get settingsAiProvidersApiKeyLabel => 'مفتاح API';

  @override
  String get settingsAiProvidersApiKeyExistingHint =>
      'اتركه فارغًا للاحتفاظ بالمفتاح المحفوظ';

  @override
  String get settingsAiProvidersShowApiKey => 'إظهار مفتاح API';

  @override
  String get settingsAiProvidersHideApiKey => 'إخفاء مفتاح API';

  @override
  String get settingsAiProvidersModelLabel => 'النموذج';

  @override
  String get settingsAiProvidersFetchModels => 'جلب النماذج';

  @override
  String get settingsAiProvidersFetchedModelsLabel => 'النماذج المجلوبة';

  @override
  String get settingsAiProvidersFetchModelsFailed =>
      'تعذّر جلب النماذج. تحقق من رابط الأساس ومفتاح API.';

  @override
  String get settingsAiProvidersFetchModelsEmpty =>
      'لم تُعد نماذج من نقطة النهاية هذه.';

  @override
  String get settingsAiProvidersSave => 'حفظ';

  @override
  String get settingsAiProvidersSaveSuccess =>
      'تم حفظ إعدادات مزوّد الذكاء الاصطناعي.';

  @override
  String get settingsAiProvidersRemoveByok => 'إزالة BYOK';

  @override
  String get settingsAiProvidersRemoveByokTitle => 'إزالة بيانات اعتماد BYOK؟';

  @override
  String get settingsAiProvidersRemoveByokBody =>
      'هذا يحذف مفتاح API المحفوظ على هذا الجهاز ويعيد الميزة إلى Enjoy AI.';

  @override
  String get settingsAiProvidersRemoveByokSuccess =>
      'تمت إزالة بيانات اعتماد BYOK.';

  @override
  String get settingsAiProvidersCancel => 'إلغاء';

  @override
  String get settingsAiProvidersComingSoon => 'إعداد BYOK لهذه الميزة قريبًا.';

  @override
  String get settingsAiProvidersSpeechSubscriptionKeyLabel =>
      'مفتاح اشتراك Azure';

  @override
  String get settingsAiProvidersSpeechRegionLabel => 'منطقة Azure';

  @override
  String get settingsAiProvidersSpeechRegionHint => 'eastus';

  @override
  String get settingsAiProvidersSpeechKindLabel => 'المورّد';

  @override
  String get settingsAiProvidersSpeechKindOpenAi => 'OpenAI Whisper';

  @override
  String get settingsAiProvidersSpeechKindAzure => 'Azure Speech';

  @override
  String get settingsAiProvidersSpeechWhisperModelLabel => 'نموذج Whisper';

  @override
  String get settingsAiProvidersSpeechWhisperModelHint => 'whisper-1';

  @override
  String get settingsAiProvidersSpeechTtsModelLabel => 'نموذج TTS';

  @override
  String get settingsAiProvidersSpeechTtsModelHint => 'tts-1';

  @override
  String get settingsAiProvidersApiKeySavedMask => '••••••••••••';

  @override
  String get settingsAiProvidersApiKeyEdit => 'تحرير المفتاح';

  @override
  String byokNotConfiguredMessage(String modality) {
    return 'تم اختيار BYOK لـ $modality، لكن لا مفتاح API محفوظ على هذا الجهاز.';
  }

  @override
  String get byokNotConfiguredOpenSettings =>
      'افتح الإعدادات ← مزوّدو الذكاء الاصطناعي لإضافة مفتاحك.';

  @override
  String get byokValidationApiKeyRequired => 'مفتاح API مطلوب.';

  @override
  String get byokValidationBaseUrlRequired => 'رابط الأساس مطلوب.';

  @override
  String get byokValidationBaseUrlInvalid =>
      'يجب أن يكون رابط الأساس نقطة نهاية HTTPS عامة.';

  @override
  String get byokValidationModelRequired => 'النموذج مطلوب.';

  @override
  String get byokValidationRegionRequired => 'منطقة Azure مطلوبة.';

  @override
  String get byokValidationApiSpecRequired => 'إعداد البروتوكول غير مكتمل.';

  @override
  String get byokValidationAzureKindRequired =>
      'BYOK التقييم يتطلب Azure Speech.';

  @override
  String get settingsSectionRecording => 'التسجيل';

  @override
  String get settingsSectionRecordingHint =>
      'الميكروفون المستخدم لمحاولات القراءة الظلية.';

  @override
  String get settingsTranscriptEnrichmentTitle => 'إثراء توقيتات كلمات Craft';

  @override
  String get settingsTranscriptEnrichmentSubtitle =>
      'عند التشغيل، يحفظ Craft أوقات الكلمات والأصوات من المحاذاة على الجهاز. الإيقاف (الافتراضي) يبقي توقيتات أسطر التوليف الحالية.';

  @override
  String get settingsTranscriptKaraokeTitle => 'تمييز الكلمة الحالية';

  @override
  String get settingsTranscriptKaraokeSubtitle =>
      'ميّز الكلمة المنطوقة عند وجود توقيتات كلمات.';

  @override
  String get settingsTranscriptIpaOverlayTitle => 'إظهار النطق (IPA)';

  @override
  String get settingsTranscriptIpaOverlaySubtitle =>
      'أظهر IPA تحت الكلمات؛ انقر للتشغيل.';

  @override
  String get transcriptDisplaySettingsTitle => 'عرض النص';

  @override
  String get transcriptIpaUnavailableHint => 'أنشئ النطق أولًا.';

  @override
  String get transcriptKaraokeUnavailableHint => 'أنشئ توقيتات الكلمات أولًا.';

  @override
  String get transcriptKaraokeUnavailableRemoteHint =>
      'الكاريوكي يحتاج توقيتات كلمات من ملف محلي.';

  @override
  String get transcriptEnrichOwnedTitle => 'إنشاء توقيتات الكلمات والنطق';

  @override
  String get transcriptEnrichOwnedSubtitle =>
      'يستخدم صوت هذا العنصر. التشغيل يبقى متاحًا.';

  @override
  String get transcriptEnrichYoutubeTitle => 'إنشاء النطق';

  @override
  String get transcriptEnrichYoutubeSubtitle =>
      'يبقى الكاريوكي غير متاح. الفيديو غير منزَّل.';

  @override
  String get transcriptEnrichCancel => 'إلغاء الإنشاء';

  @override
  String get transcriptEnrichRetry => 'محاولة الإنشاء مرة أخرى';

  @override
  String get transcriptEnrichFailed => 'تعذّر الإنشاء. انقر للمحاولة مرة أخرى.';

  @override
  String get transcriptEnrichWorking => 'جارٍ الإنشاء…';

  @override
  String transcriptEnrichProgress(int completed, int total) {
    return '$completed من $total';
  }

  @override
  String get settingsRecordingMicTitle => 'الميكروفون';

  @override
  String settingsRecordingMicAuto(String label) {
    return 'تلقائي · $label';
  }

  @override
  String get settingsRecordingMicAutoNoDevice => 'تلقائي · افتراضي النظام';

  @override
  String get settingsRecordingMicAutoShort => 'تلقائي';

  @override
  String get settingsRecordingMicEmpty => 'لم يتم اكتشاف ميكروفونات';

  @override
  String get settingsRecordingMicAutoOption =>
      'تلقائي (تجاهل الميكروفونات الافتراضية)';

  @override
  String get settingsRecordingMicDialogTitle => 'اختر الميكروفون';

  @override
  String get shadowRecordingSilentWarning =>
      'لم يتم اكتشاف إشارة ميكروفون. افتح الإعدادات ← التسجيل لاختيار ميكروفون آخر.';

  @override
  String get shadowRecordingPlaybackFailed => 'تعذّر تشغيل هذه المحاولة.';

  @override
  String shadowRecordingOverTarget(String seconds) {
    return '+$seconds ثانية فوق الهدف';
  }

  @override
  String shadowRecordingElapsedSemantics(String elapsed, String target) {
    return 'مرّت $elapsed ثانية من هدف $target ثانية';
  }

  @override
  String shadowRecordingElapsedCountdown(String elapsed, String target) {
    return '$elapsed ث / $target ث';
  }

  @override
  String shadowRecordingElapsedSeconds(String elapsed) {
    return '$elapsed ث';
  }

  @override
  String get shadowRecordingFileNotFound => 'لم يتم العثور على ملف التسجيل.';

  @override
  String get hotkeysTitle => 'اختصارات لوحة المفاتيح';

  @override
  String get hotkeysHintFooter => 'اضغط Shift+/ (?) لفتح هذه القائمة.';

  @override
  String get hotkeysCustomizedBadge => 'مخصص';

  @override
  String get hotkeysSectionKeyboard => 'اختصارات لوحة المفاتيح';

  @override
  String get hotkeysResetBinding => 'إعادة تعيين';

  @override
  String get hotkeysResetAll => 'إعادة تعيين جميع الاختصارات';

  @override
  String get hotkeysResetAllConfirmTitle => 'إعادة تعيين جميع الاختصارات؟';

  @override
  String get hotkeysResetAllConfirmMessage =>
      'هذا يعيد كل اختصار إلى ربطه الافتراضي. لا يمكن التراجع عن الروابط المخصصة.';

  @override
  String get hotkeysCaptureTitle => 'اضغط الاختصار الجديد';

  @override
  String get hotkeysCaptureHint => 'اضغط تركيبة مفاتيح. Escape للإلغاء.';

  @override
  String get hotkeysConflictError => 'هذا الاختصار مستخدم مسبقًا.';

  @override
  String get hotkeysScopeGlobal => 'عام';

  @override
  String get hotkeysScopePlayer => 'المشغّل';

  @override
  String get hotkeysScopeLibrary => 'المكتبة';

  @override
  String get hotkeysScopeCraft => 'Craft';

  @override
  String get hotkeysScopeModal => 'نافذة';

  @override
  String get hotkeysDescHelp => 'إظهار اختصارات لوحة المفاتيح';

  @override
  String get hotkeysDescSearch => 'فتح البحث';

  @override
  String get hotkeysDescSettings => 'فتح الإعدادات';

  @override
  String get hotkeysDescCraft => 'فتح Craft';

  @override
  String get hotkeysDescTogglePlay => 'تشغيل / إيقاف مؤقت';

  @override
  String get hotkeysDescToggleExpand => 'تبديل توسيع/طي المشغّل';

  @override
  String get hotkeysDescToggleFullscreen => 'تبديل ملء الشاشة';

  @override
  String get hotkeysDescPrevLine => 'تشغيل السطر السابق';

  @override
  String get hotkeysDescNextLine => 'تشغيل السطر التالي';

  @override
  String get hotkeysDescReplayLine => 'إعادة تشغيل السطر الحالي';

  @override
  String get hotkeysDescToggleEchoMode => 'تبديل وضع الصدى';

  @override
  String get hotkeysDescToggleBlurPractice => 'إملاء (إخفاء النص)';

  @override
  String get hotkeysDescToggleRecording => 'بدء/إيقاف التسجيل';

  @override
  String get hotkeysDescToggleAssessment => 'إظهار/إخفاء تقييم النطق';

  @override
  String get hotkeysDescTogglePitchContour => 'إظهار/إخفاء منحنى النبرة';

  @override
  String get hotkeysDescPlayRecording => 'تشغيل/إيقاف التسجيل';

  @override
  String get hotkeysDescSlowDown => 'إبطاء سرعة التشغيل';

  @override
  String get hotkeysDescSpeedUp => 'تسريع سرعة التشغيل';

  @override
  String get hotkeysDescExpandEchoBackward => 'إضافة السطر أعلاه إلى التكرار';

  @override
  String get hotkeysDescExpandEchoForward => 'إضافة السطر أدناه إلى التكرار';

  @override
  String get hotkeysDescShrinkEchoBackward => 'إسقاط أول سطر من التكرار';

  @override
  String get hotkeysDescShrinkEchoForward => 'إسقاط آخر سطر من التكرار';

  @override
  String get hotkeysDescLibrarySearch => 'التركيز على البحث';

  @override
  String get hotkeysDescCloseModal =>
      'إغلاق التراكب، أو الخروج من ملء الشاشة، أو إلغاء التسجيل';

  @override
  String get assessmentTitle => 'تقييم النطق';

  @override
  String get assessmentDescription => 'تقييم مفصّل لقراءتك.';

  @override
  String get assessmentRun => 'تشغيل تقييم النطق';

  @override
  String get assessmentView => 'عرض تقييم النطق';

  @override
  String get assessmentReassess => 'إعادة التقييم';

  @override
  String get assessmentScoring => 'جارٍ التقييم…';

  @override
  String get assessmentScoreAction => 'النتيجة';

  @override
  String get assessmentOverallScore => 'النتيجة العامة';

  @override
  String get assessmentAccuracy => 'الدقة';

  @override
  String get assessmentCompleteness => 'الاكتمال';

  @override
  String get assessmentFluency => 'الطلاقة';

  @override
  String get assessmentProsody => 'العروض';

  @override
  String get assessmentPronunciationAnalysis => 'تحليل النطق';

  @override
  String get assessmentAccuracyScore => 'نتيجة الدقة';

  @override
  String get assessmentSyllables => 'المقاطع';

  @override
  String get assessmentPhonemes => 'الأصوات';

  @override
  String get assessmentNoRecording => 'ملف التسجيل مفقود أو فارغ.';

  @override
  String get assessmentNoResultSummary => 'لا نتائج مفصّلة لهذه المحاولة.';

  @override
  String assessmentRunFailed(String reason) {
    return 'تعذّر تشغيل التقييم: $reason';
  }

  @override
  String get assessmentErrorTypeOmission => 'حذف';

  @override
  String get assessmentErrorTypeInsertion => 'إدراج';

  @override
  String get assessmentErrorTypeMispronunciation => 'نطق خاطئ';

  @override
  String get assessmentErrorTypeUnexpectedBreak => 'توقف غير متوقع';

  @override
  String get assessmentErrorTypeMissingBreak => 'توقف مفقود';

  @override
  String get assessmentErrorTypeMonotone => 'رتيب';

  @override
  String get assessmentErrorTypeCorrect => 'صحيح';

  @override
  String get assessmentErrorExplOmission =>
      'كانت هذه الكلمة متوقعة لكن لم تُكتشف.';

  @override
  String get assessmentErrorExplInsertion =>
      'تم اكتشاف كلمة إضافية لم تكن في المرجع.';

  @override
  String get assessmentErrorExplMispronunciation =>
      'ربما نُطقت هذه الكلمة بشكل خاطئ.';

  @override
  String get assessmentErrorExplUnexpectedBreak =>
      'تم اكتشاف توقف غير متوقع قبل هذه الكلمة.';

  @override
  String get assessmentErrorExplMissingBreak =>
      'لم يُكتشف التوقف المتوقع قبل هذه الكلمة.';

  @override
  String get assessmentErrorExplMonotone => 'كان تنوّع النبرة أقل من المتوقع.';

  @override
  String get assessmentErrorExplCorrect => 'لم تُكتشف مشكلات لهذه الكلمة.';

  @override
  String get assessmentEmptyReference => 'نص المرجع فارغ.';

  @override
  String get assessmentInvalidStored => 'تعذّرت قراءة بيانات التقييم المحفوظة.';

  @override
  String get authSignInTitle => 'مرحبًا بك في Enjoy';

  @override
  String get authSignInSubtitle =>
      'سجّل الدخول لمزامنة مكتبتك وتتبّع تقدم تعلمك ومتابعة من حيث توقفت.';

  @override
  String get authBrandHeadline => 'أولًا الصوت الأصلي. ثم صوتك.';

  @override
  String get authBrandBody =>
      'استمع سطرًا بسطر، وردّد كل جملة، واسمع مدى قربك.';

  @override
  String get authSignInCta => 'متابعة';

  @override
  String get authContinueWithGoogle => 'المتابعة مع Google';

  @override
  String get authContinueWithApple => 'المتابعة مع Apple';

  @override
  String get authContinueWithEmail => 'المتابعة بالبريد الإلكتروني';

  @override
  String get authOtherSignInOptions => 'خيارات دخول أخرى';

  @override
  String get authOrDivider => 'أو';

  @override
  String get authEmailPrompt => 'سنرسل رمزًا لمرة واحدة إلى بريدك الإلكتروني.';

  @override
  String get authEmailLabel => 'البريد الإلكتروني';

  @override
  String get authEmailInvalid => 'أدخل عنوان بريد إلكتروني صالحًا.';

  @override
  String get authSendOtp => 'إرسال الرمز';

  @override
  String get authOtpTitle => 'أدخل رمز التحقق';

  @override
  String authOtpSentTo(String email) {
    return 'أُرسل الرمز إلى $email';
  }

  @override
  String get authOtpLabel => 'رمز من 6 أرقام';

  @override
  String get authOtpInputSemantics => 'رمز مرور لمرة واحدة';

  @override
  String get authVerifyOtp => 'تحقق';

  @override
  String get authOtpResend => 'إعادة إرسال الرمز';

  @override
  String authOtpResendIn(int seconds) {
    return 'إعادة الإرسال خلال $seconds ث';
  }

  @override
  String get authChangeEmail => 'تغيير البريد الإلكتروني';

  @override
  String get authOtpResumeTitle => 'إنهاء تسجيل الدخول';

  @override
  String authOtpResumeSubtitle(String email) {
    return 'أدخل رمز التحقق المرسل إلى $email';
  }

  @override
  String get authOtpResumeAction => 'متابعة التحقق';

  @override
  String get authWebSignInWaiting => 'أكمل تسجيل الدخول في متصفحك…';

  @override
  String get authWaitingForApproval => 'جارٍ إنهاء تسجيل الدخول…';

  @override
  String get authCancel => 'إلغاء';

  @override
  String get authSignedInSuccess => 'تم تسجيل الدخول بنجاح';

  @override
  String get authReloadSignInPage => 'إعادة تحميل صفحة الدخول';

  @override
  String get authOpenInSystemBrowser => 'فتح في متصفح النظام';

  @override
  String get authSignOut => 'تسجيل الخروج';

  @override
  String get profileTitle => 'الملف الشخصي';

  @override
  String get profileRefreshTooltip => 'تحديث الملف الشخصي';

  @override
  String get profileFieldName => 'اسم المستخدم';

  @override
  String get profileFieldEmail => 'البريد الإلكتروني';

  @override
  String get profileFieldEnjoyId => 'معرّف Enjoy';

  @override
  String get profileFieldMixinId => 'معرّف Mixin';

  @override
  String get profileMixinNotLinked => 'غير مرتبط';

  @override
  String get profileEditTitle => 'تحرير الملف الشخصي';

  @override
  String get profileEditEntry => 'تحرير الملف الشخصي';

  @override
  String get profileEditEntryHint =>
      'اسم المستخدم والصورة الرمزية ومعرّفات الحساب';

  @override
  String get profileChangeAvatar => 'تغيير الصورة الرمزية';

  @override
  String get profileAvatarTooLarge =>
      'يجب أن تكون الصورة الرمزية 2 ميغابايت أو أصغر';

  @override
  String get profileAvatarUnsupportedType =>
      'يجب أن تكون الصورة الرمزية JPEG أو PNG أو WebP';

  @override
  String get profileAvatarEmpty => 'اختر صورة للرفع';

  @override
  String get profileAvatarUploadFailed =>
      'تعذّر رفع الصورة الرمزية. حاول مرة أخرى.';

  @override
  String get profileCopied => 'تم النسخ';

  @override
  String get profileFieldGoal => 'الهدف اليومي (بالدقائق)';

  @override
  String get profileFieldLearningLanguage => 'لغة التعلم';

  @override
  String get profileFieldNativeLanguage => 'اللغة الأم';

  @override
  String get profileFieldRequired => 'مطلوب';

  @override
  String get profileSave => 'حفظ';

  @override
  String get profileSaveSuccess => 'تم حفظ الملف الشخصي';

  @override
  String get profileSubscriptionFree => 'مجاني';

  @override
  String get profileSubscriptionPro => 'Pro';

  @override
  String profileCreditsAvailable(String available, String limit) {
    return 'رصيد اليوم: $available / $limit';
  }

  @override
  String get profileStatTodayTitle => 'اليوم';

  @override
  String get profileStatWeekTitle => 'هذا الأسبوع';

  @override
  String get profileStatMonthTitle => 'هذا الشهر';

  @override
  String get profileSectionPractice => 'التدريب';

  @override
  String get profileSectionPracticeHint => 'وقت التدريب المزامَن من حسابك';

  @override
  String get profileCreditsUsageTile => 'استخدام الرصيد';

  @override
  String get profileCreditsUsageSubtitle =>
      'عرض استهلاك رصيد الذكاء الاصطناعي من حسابك';

  @override
  String get profileSectionAccount => 'الحساب';

  @override
  String get profileSectionAccountHint => 'رصيد يومي وسجل الاستخدام';

  @override
  String get profileSectionPreferences => 'التفضيلات';

  @override
  String get profileSectionPreferencesHint => 'الهدف اليومي وإعدادات اللغة';

  @override
  String get profileSignOutConfirmTitle => 'تسجيل الخروج؟';

  @override
  String get profileSignOutConfirmMessage =>
      'ستحتاج إلى تسجيل الدخول مرة أخرى للمزامنة واستخدام ميزات الذكاء الاصطناعي.';

  @override
  String get profileSubscriptionTile => 'الاشتراك';

  @override
  String get profileSubscriptionSubtitle => 'عرض خطتك والترقية إلى Pro';

  @override
  String get subscriptionTitle => 'الاشتراك';

  @override
  String get subscriptionDescription => 'إدارة خطة اشتراكك ومزايا Pro.';

  @override
  String get subscriptionErrorLoading => 'فشل تحميل حالة الاشتراك';

  @override
  String get subscriptionStatusCardTitle => 'حالة الاشتراك';

  @override
  String get subscriptionCurrentPlan => 'الخطة الحالية';

  @override
  String get subscriptionStatusTier => 'الفئة';

  @override
  String get subscriptionStatusActive => 'الحالة';

  @override
  String get subscriptionActive => 'نشط';

  @override
  String get subscriptionInactive => 'غير نشط';

  @override
  String get subscriptionStatusExpiration => 'الانتهاء';

  @override
  String get subscriptionNeverExpires => 'لا ينتهي أبدًا';

  @override
  String subscriptionExpiresOn(String date) {
    return 'ينتهي في $date';
  }

  @override
  String get subscriptionStatusCreditsLimit => 'حد الرصيد اليومي';

  @override
  String subscriptionDailyCredits(String count) {
    return '$count رصيد';
  }

  @override
  String get subscriptionTierComparisonTitle => 'اختر خطتك';

  @override
  String get subscriptionTierFreeName => 'مجاني';

  @override
  String get subscriptionTierFreeDescription => 'مثالي للاستخدام الخفيف';

  @override
  String get subscriptionTierFreePrice => 'مجاني';

  @override
  String get subscriptionTierLiteName => 'Lite';

  @override
  String get subscriptionTierLiteDescription => 'للمتعلّمين يوميًا';

  @override
  String get subscriptionTierProName => 'Pro';

  @override
  String get subscriptionTierProDescription => 'للمتعلّمين الجادين';

  @override
  String get subscriptionFeatureTranslation => 'الترجمة';

  @override
  String get subscriptionFeatureSmartTranslation => 'ترجمة ذكية';

  @override
  String get subscriptionFeatureDictionary => 'القاموس';

  @override
  String get subscriptionFeatureAsr => 'التعرف على الكلام';

  @override
  String get subscriptionFeatureTts => 'تركيب الكلام';

  @override
  String get subscriptionFeatureAssessment => 'تقييم النطق';

  @override
  String get subscriptionFeaturePaidFlashcards => 'تنزيل بطاقات المفردات';

  @override
  String get subscriptionFeaturePaidMoreComing => 'ميزات إضافية قادمة';

  @override
  String get subscriptionUpgrade => 'الترقية إلى Pro';

  @override
  String get subscriptionUpgradeShort => 'ترقية';

  @override
  String get subscriptionRecommendedPlan => 'موصى به';

  @override
  String get subscriptionExtend => 'تمديد الاشتراك';

  @override
  String get subscriptionPurchaseTitle => 'شراء اشتراك Pro';

  @override
  String get subscriptionPurchaseSelectDuration => 'اختر المدة';

  @override
  String get subscriptionPurchaseDuration => 'المدة';

  @override
  String get subscriptionPurchaseOneMonth => 'شهر واحد';

  @override
  String get subscriptionPurchaseOneSeason => 'فصل واحد';

  @override
  String get subscriptionPurchaseOneYear => 'سنة واحدة';

  @override
  String get subscriptionPurchaseCustomDuration => 'مخصص';

  @override
  String get subscriptionPurchaseCustomMonthsLabel => 'عدد الأشهر';

  @override
  String get subscriptionPurchaseCustomMonthsHint => '1–12';

  @override
  String get subscriptionPurchaseCustomMonthsHelper => 'أدخل بين 1 و12 شهرًا';

  @override
  String subscriptionPurchaseMonths(int count) {
    return '$count شهر';
  }

  @override
  String get subscriptionPurchasePaymentMethod => 'طريقة الدفع';

  @override
  String get subscriptionProcessorStripe => 'Stripe';

  @override
  String get subscriptionProcessorMixin => 'عملات رقمية';

  @override
  String get subscriptionPaymentMethodCard => 'بطاقة';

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
  String get subscriptionPaymentMethodAndMore => 'والمزيد';

  @override
  String get subscriptionTotalPriceLabel => 'المجموع';

  @override
  String subscriptionTotalPrice(String amount) {
    return '$amount';
  }

  @override
  String get subscriptionContinueToPayment => 'المتابعة للدفع';

  @override
  String get subscriptionRedirectingToPayment => 'جارٍ التحويل للدفع…';

  @override
  String get subscriptionPaymentUrlMissing => 'رابط الدفع غير متاح';

  @override
  String get subscriptionPaymentLaunchFailed => 'تعذّر فتح صفحة الدفع';

  @override
  String get subscriptionPurchaseFailed => 'فشل الشراء';

  @override
  String get subscriptionMobilePurchaseTitle => 'شراء الجوال قريبًا';

  @override
  String get subscriptionMobilePurchaseMessage =>
      'الشراء داخل التطبيق على iOS وAndroid غير متاح بعد. إذا كان لديك Pro مسبقًا من الويب أو تطبيق سطح المكتب، فستظهر حالتك أعلاه.';

  @override
  String get subscriptionCreditsLimitMessage =>
      'تم الوصول إلى حد رصيد الذكاء الاصطناعي. رقِّ لحدود أعلى.';

  @override
  String get subscriptionViewPlans => 'عرض الخطط';

  @override
  String get subscriptionUpgradedToPro => 'أنت الآن Pro — استمتع!';

  @override
  String get subscriptionVerifyingUpgrade => 'جارٍ التحقق من ترقيتك…';

  @override
  String get subscriptionVerifyTimeout =>
      'تعذّر تأكيد ترقيتك بعد — سنستمر في التحقق في الخلفية.';

  @override
  String get creditsUsageTitle => 'استخدام الرصيد';

  @override
  String get creditsUsageDescription =>
      'سجلات فحوصات الرصيد على عامل Enjoy AI (تواريخ UTC).';

  @override
  String get creditsUsageStartDate => 'تاريخ البدء';

  @override
  String get creditsUsageEndDate => 'تاريخ الانتهاء';

  @override
  String get creditsUsageServiceType => 'الخدمة';

  @override
  String get creditsUsageClearFilters => 'مسح المرشحات';

  @override
  String get creditsUsageError => 'تعذّر تحميل الاستخدام';

  @override
  String get creditsUsageErrorDescription =>
      'تحقق من شبكتك ورابط أساس AI API في الإعدادات.';

  @override
  String get creditsUsageRetry => 'إعادة المحاولة';

  @override
  String get creditsUsageNoRecords => 'لا سجلات';

  @override
  String get creditsUsageNoRecordsWithFilters =>
      'جرّب تغيير المرشحات أو مسحها.';

  @override
  String get creditsUsageNoRecordsDescription =>
      'سيظهر الاستخدام هنا بعد استخدام ميزات الذكاء الاصطناعي وأنت مسجّل الدخول.';

  @override
  String get creditsUsageTableDate => 'التاريخ';

  @override
  String get creditsUsageTableTime => 'الوقت';

  @override
  String get creditsUsageTableService => 'الخدمة';

  @override
  String get creditsUsageTableTier => 'الفئة';

  @override
  String get creditsUsageTableRequired => 'مطلوب';

  @override
  String get creditsUsageTableUsedBefore => 'المستخدم قبل';

  @override
  String get creditsUsageTableUsedAfter => 'المستخدم بعد';

  @override
  String get creditsUsageTableStatus => 'الحالة';

  @override
  String get creditsUsageAllowed => 'مسموح';

  @override
  String get creditsUsageDenied => 'مرفوض';

  @override
  String creditsUsagePageInfo(int page) {
    return 'صفحة $page';
  }

  @override
  String creditsUsageTotalRecords(int count) {
    return 'يُعرض $count';
  }

  @override
  String get creditsUsagePrevious => 'السابق';

  @override
  String get creditsUsageNext => 'التالي';

  @override
  String get creditsServiceTypeAll => 'الكل';

  @override
  String get creditsServiceTypeTts => 'TTS';

  @override
  String get creditsServiceTypeAsr => 'ASR';

  @override
  String get creditsServiceTypeTranslation => 'الترجمة';

  @override
  String get creditsServiceTypeLlm => 'LLM';

  @override
  String get creditsServiceTypeAssessment => 'التقييم';

  @override
  String get settingsSectionSyncHint =>
      'قائمة الرفع وحالة عدم الاتصال والمزامنة اليدوية';

  @override
  String get settingsSectionAppearanceLanguageHint =>
      'السمة واللغات التي تقرأها وتتعلمها وتتحدثها';

  @override
  String get hotkeysSectionKeyboardHint => 'مرجع الاختصارات وتخصيصها';

  @override
  String get settingsSectionAdvancedHint =>
      'نقاط نهاية API والمفاتيح التجريبية';

  @override
  String get settingsSectionDeveloperHint => 'التشخيصات والأدوات الداخلية';

  @override
  String get settingsSectionAboutHint => 'الإصدار والتراخيص والروابط';

  @override
  String get settingsSectionSync => 'مزامنة السحابة';

  @override
  String get syncSettingsTileTitle => 'حالة المزامنة';

  @override
  String get syncSettingsTileSubtitleSignedOut =>
      'سجّل الدخول لمزامنة المكتبة والتسجيلات';

  @override
  String get syncSettingsTileSubtitleUpToDate => 'محدَّث';

  @override
  String syncSettingsTileSubtitleCounts(int retryable, int failed) {
    return '$retryable بانتظار · $failed فشل';
  }

  @override
  String get syncScreenTitle => 'حالة المزامنة';

  @override
  String get syncScreenLastSyncLabel => 'آخر مزامنة ناجحة';

  @override
  String get syncScreenLastSyncNever => 'أبدًا';

  @override
  String get syncScreenStatRetryable => 'بانتظار الرفع';

  @override
  String get syncScreenStatFailed => 'فشل نهائي';

  @override
  String get syncScreenSyncNow => 'مزامنة الآن';

  @override
  String get syncScreenRetryFailed => 'إعادة محاولة العناصر الفاشلة';

  @override
  String get syncScreenRepullVocabulary => 'إعادة جلب المفردات';

  @override
  String get syncScreenSignedOutBody =>
      'سجّل الدخول بحساب Enjoy لمزامنة البيانات الوصفية عبر الأجهزة.';

  @override
  String get syncScreenGoSignIn => 'تسجيل الدخول';

  @override
  String get cloudScreenTitle => 'السحابة';

  @override
  String get cloudTabAudio => 'صوت';

  @override
  String get cloudTabVideo => 'فيديو';

  @override
  String get cloudSignedOutBody =>
      'سجّل الدخول لتصفّح الوسائط المحفوظة في حساب Enjoy الخاص بك.';

  @override
  String get cloudAddToLibrary => 'إضافة إلى المكتبة';

  @override
  String get cloudAlreadyInLibrary => 'موجود مسبقًا في المكتبة';

  @override
  String get cloudAddedToLibrary => 'أُضيف إلى مكتبتك المحلية.';

  @override
  String get cloudEmpty => 'لا عناصر في هذه القائمة.';

  @override
  String get cloudHasMediaUrlHint => 'يُبثّ من رابطك المحفوظ عند الفتح.';

  @override
  String get cloudNoMediaUrlHint =>
      'لا رابط ملف بعيد — استخدم «تحديد الملف» في المشغّل عند فتح هذا العنصر.';

  @override
  String get cloudRefreshTooltip => 'تحديث هذا التبويب';

  @override
  String get cloudAddToLibraryTooltip => 'إضافة إلى المكتبة';

  @override
  String get cloudEmptyAudioTitle => 'لا صوت سحابي بعد';

  @override
  String get cloudEmptyAudioSubtitle =>
      'ستظهر هنا العناصر التي تحفظها أثناء تسجيل الدخول.';

  @override
  String get cloudEmptyVideoTitle => 'لا فيديو سحابي بعد';

  @override
  String get cloudEmptyVideoSubtitle =>
      'ستظهر هنا العناصر التي تحفظها أثناء تسجيل الدخول.';

  @override
  String get syncSnackSuccess => 'اكتملت المزامنة بنجاح.';

  @override
  String syncSnackIssues(int synced, int failed) {
    return 'اكتملت المزامنة: نجاح $synced، فشل $failed.';
  }

  @override
  String get syncQueueDetails => 'تفاصيل القائمة';

  @override
  String get syncQueueEmpty => 'لا شيء في القائمة.';

  @override
  String get settingsSectionAdvanced => 'متقدم';

  @override
  String get settingsApiBaseUrl => 'رابط أساس API';

  @override
  String get settingsApiBaseUrlHint => 'مثال: https://enjoy.bot';

  @override
  String get settingsApiBaseUrlSave => 'حفظ رابط API';

  @override
  String get settingsAiApiBaseUrl => 'رابط أساس AI API';

  @override
  String get settingsAiApiBaseUrlHint => 'مثال: https://enjoy.bot';

  @override
  String get settingsAiApiBaseUrlSave => 'حفظ رابط AI API';

  @override
  String get settingsAiApiBaseUrlUseDefault => 'استخدام رابط API';

  @override
  String get settingsAiApiBaseUrlCleared =>
      'AI API يتبع الآن رابط API الرئيسي.';

  @override
  String get settingsAccountSignedOut => 'غير مسجّل الدخول';

  @override
  String get settingsAccountOpenProfile => 'فتح الملف الشخصي';

  @override
  String sidebarPlanSubtitle(String tier) {
    return 'خطة $tier';
  }

  @override
  String get settingsAccountSignIn => 'تسجيل الدخول';

  @override
  String get errorNetwork => 'خطأ في الشبكة';

  @override
  String get errorUnauthorized => 'انتهت الجلسة — سجّل الدخول مرة أخرى';

  @override
  String get communityActivity => 'نشاط المجتمع';

  @override
  String get communityToday => 'المجتمع اليوم';

  @override
  String get homeRecordingsToday => 'التسجيلات';

  @override
  String get homePracticeTime => 'وقت التدريب';

  @override
  String get homeActiveLearners => 'المتعلّمون النشطون';

  @override
  String homePeopleLearning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص يتعلم',
      many: '$count شخصًا يتعلم',
      few: '$count أشخاص يتعلمون',
      two: 'شخصان يتعلم',
      one: 'شخص واحد يتعلم',
      zero: 'لا أحد يتعلم بعد',
    );
    return '$_temp0';
  }

  @override
  String get homeNoActiveUsers => 'لا مستخدمين نشطين';

  @override
  String get homeTodaysGoal => 'هدف اليوم';

  @override
  String get homeMinutes => 'دقيقة';

  @override
  String get homeCompleted => 'مكتمل';

  @override
  String get homeGoalCompleted => 'اكتمل الهدف! أحسنت!';

  @override
  String get homeGoalAlmostThere => 'كاد يكتمل! واصل!';

  @override
  String get homeGoalHalfway => 'نصف الطريق! يمكنك فعلها!';

  @override
  String get homeGoalGoodStart => 'بداية جيدة! واصل التدريب!';

  @override
  String get homeGoalJustStarted => 'بدأت للتو! كل دقيقة مهمة!';

  @override
  String get homeGoalStartNow => 'ابدأ تدريبك الآن!';

  @override
  String get mediaLocateTitle => 'تحديد ملف الوسائط';

  @override
  String get mediaLocateBody =>
      'أُضيف هذا العنصر على جهاز آخر. اختر الملف نفسه على هذا الحاسوب. نتحقق من مطابقته لمكتبتك ببصمة آمنة.';

  @override
  String get mediaLocateChooseFile => 'اختر ملفًا';

  @override
  String get mediaLocateHashMismatch =>
      'ذلك الملف لا يطابق هذا العنصر. تأكد من اختيار الملف الصحيح.';

  @override
  String mediaLocateExpectedSize(String sizeLabel) {
    return 'الحجم المتوقع: $sizeLabel';
  }

  @override
  String get mediaLocateSizeUnknown => 'الحجم المتوقع: غير معروف';

  @override
  String get libraryDeleteMediaTitle => 'الحذف من المكتبة؟';

  @override
  String libraryDeleteMediaMessage(String title) {
    return 'إزالة \"$title\" من هذا الجهاز. لا يمكن التراجع.';
  }

  @override
  String get libraryDeleteMediaTooltip => 'الحذف من المكتبة';

  @override
  String get libraryMediaDeleted => 'أُزيل من المكتبة.';

  @override
  String get libraryDeleteMediaFailed => 'تعذّرت إزالة هذا العنصر.';

  @override
  String get cloudSyncBadgeSynced => 'تمت مزامنته إلى السحابة';

  @override
  String get cloudSyncBadgePending => 'بانتظار المزامنة';

  @override
  String get cloudSyncBadgeLocalOnly => 'محلي فقط';

  @override
  String get settingsSectionDeveloper => 'المطوّر';

  @override
  String get settingsAiPlaygroundTileTitle => 'ملعب الذكاء الاصطناعي';

  @override
  String get settingsAiPlaygroundTileSubtitle =>
      'تمرّن على واجهات ASR والمحادثة والترجمة والقاموس';

  @override
  String get aiPlaygroundTitle => 'ملعب الذكاء الاصطناعي';

  @override
  String get aiPlaygroundIntro =>
      'تمرّن على قدرات الذكاء الاصطناعي باستخدام سحابة Enjoy أو بيانات BYOK من الإعدادات ← مزوّدو الذكاء الاصطناعي. الترجمة والقاموس يتبعان مزوّد LLM.';

  @override
  String get aiPlaygroundActiveProviders => 'المزوّدون النشطون';

  @override
  String aiPlaygroundProviderByokDetail(String detail) {
    return 'BYOK · $detail';
  }

  @override
  String get aiPlaygroundPickAudio => 'اختر ملف صوت';

  @override
  String get aiPlaygroundTranscribe => 'نسخ نصي';

  @override
  String get aiPlaygroundChatSystem => 'النظام (اختياري)';

  @override
  String get aiPlaygroundChatUser => 'رسالة المستخدم';

  @override
  String get aiPlaygroundSendChat => 'إرسال المحادثة';

  @override
  String get aiPlaygroundTranslateSource => 'لغة المصدر';

  @override
  String get aiPlaygroundTranslateTarget => 'لغة الهدف';

  @override
  String get aiPlaygroundTranslateText => 'النص المراد ترجمته';

  @override
  String get aiPlaygroundTranslate => 'ترجمة';

  @override
  String get aiPlaygroundDictWord => 'كلمة';

  @override
  String get aiPlaygroundDictSource => 'لغة المصدر';

  @override
  String get aiPlaygroundDictTarget => 'لغة الهدف';

  @override
  String get aiPlaygroundDictLookup => 'بحث في القاموس';

  @override
  String get aiPlaygroundAssessmentReference => 'النص المرجعي (ما نطقته)';

  @override
  String get aiPlaygroundAssessmentLanguage => 'اللغة (مثل en، en-US)';

  @override
  String get aiPlaygroundAssess => 'تشغيل تقييم النطق';

  @override
  String get aiPlaygroundAssessmentTtsNote =>
      'Enjoy TTS غير موصول بعد؛ اضبط BYOK الخاص بـ TTS ضمن مزوّدي الذكاء الاصطناعي للتركيب. التقييم يستخدم المزوّد الموضح أعلاه.';

  @override
  String get aiPlaygroundOutput => 'الإخراج';

  @override
  String get aiPlaygroundClearOutput => 'مسح الإخراج';

  @override
  String get aiPlaygroundSectionAsr => 'ASR';

  @override
  String get aiPlaygroundSectionChat => 'محادثة';

  @override
  String get aiPlaygroundSectionTranslation => 'الترجمة';

  @override
  String get aiPlaygroundSectionDictionary => 'القاموس';

  @override
  String get aiPlaygroundSectionTtsAssessment => 'TTS / التقييم';

  @override
  String get youtubePasteFromClipboard => 'لصق';

  @override
  String get settingsSubtitle => 'اضبط Enjoy ليناسب طريقة دراستك.';

  @override
  String get settingsAuthLoadFailed =>
      'تعذّر تحديث حسابك. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get settingsSectionAppearanceLanguage => 'المظهر واللغة';

  @override
  String get settingsAppearanceTheme => 'السمة';

  @override
  String get settingsAppearanceThemeValue => 'داكن · سينمائي';

  @override
  String get settingsAppearanceThemeSystem => 'النظام';

  @override
  String get settingsAppearanceThemeLight => 'فاتح';

  @override
  String get settingsAppearanceThemeDark => 'داكن';

  @override
  String get settingsAppearanceDisplayLanguage => 'لغة العرض';

  @override
  String get settingsAppearanceLearningLanguage => 'لغة التعلم';

  @override
  String get settingsAppearanceNativeLanguage => 'اللغة الأم';

  @override
  String get settingsAppearanceSyncedFromProfile => 'تمت مزامنته من ملف حسابك';

  @override
  String get settingsLanguageSubtitleSignedIn =>
      'يحدّث أيضًا ملف Enjoy الشخصي عند الاتصال.';

  @override
  String get settingsLanguageSubtitleDeviceOnly =>
      'يُخزَّن على هذا الجهاز حتى تسجّل الدخول.';

  @override
  String get settingsNativeLanguageGateSubtitle =>
      'لغة أم واحدة فقط متاحة للغة تعلّمك.';

  @override
  String get settingsLanguageOptionEnUs => 'الإنجليزية (أمريكا)';

  @override
  String get settingsLanguageOptionEnGb => 'الإنجليزية (بريطانيا)';

  @override
  String get settingsLanguageOptionJaJp => 'اليابانية';

  @override
  String get settingsLanguageOptionKoKr => 'الكورية';

  @override
  String get settingsLanguageOptionEsEs => 'الإسبانية (إسبانيا)';

  @override
  String get settingsLanguageOptionEsMx => 'الإسبانية (المكسيك)';

  @override
  String get settingsLanguageOptionFrFr => 'الفرنسية (فرنسا)';

  @override
  String get settingsLanguageOptionFrCa => 'الفرنسية (كندا)';

  @override
  String get settingsLanguageOptionZhCn => 'الصينية (المبسّطة)';

  @override
  String get settingsLanguageOptionArEg => 'العربية (مصر)';

  @override
  String get settingsLanguageOptionArSa => 'العربية (السعودية)';

  @override
  String get settingsLanguageOptionNbNo => 'النرويجية (بوكمال)';

  @override
  String get settingsLearningLanguageSubtitle =>
      'الافتراضي لاقتراحات اكتشف والاستيراد.';

  @override
  String get settingsLanguagePickerTitleLearning => 'لغة التعلم';

  @override
  String get mediaLanguageUnknown => 'غير معروف';

  @override
  String get mediaLanguagePickerTitle => 'لغة المحتوى';

  @override
  String get mediaEditLanguage => 'تحرير اللغة';

  @override
  String get mediaSetLanguageAction => 'تعيين اللغة';

  @override
  String get mediaLanguageUpdated => 'تم تحديث اللغة.';

  @override
  String get mediaLanguageUpdateFailed => 'تعذّر تحديث اللغة.';

  @override
  String get mediaEditDetails => 'تحرير التفاصيل';

  @override
  String get mediaDetailsTitleLabel => 'العنوان';

  @override
  String get mediaDetailsSave => 'حفظ';

  @override
  String get mediaDetailsUpdated => 'تم تحديث التفاصيل.';

  @override
  String get mediaDetailsUpdateFailed => 'تعذّر تحديث التفاصيل.';

  @override
  String get mediaDetailsMissing => 'هذا العنصر لم يعد في مكتبتك.';

  @override
  String get assessmentUnavailableLanguage =>
      'تقييم النطق غير متاح لهذه اللغة.';

  @override
  String get discoverLanguageFilterAll => 'كل اللغات';

  @override
  String get discoverLanguageFilterLabel => 'اللغة';

  @override
  String get settingsNativeMustDifferHint => 'يجب أن تختلف عن لغة تعلّمك.';

  @override
  String get settingsLanguagePickerTitleDisplay => 'لغة العرض';

  @override
  String get settingsLanguagePickerTitleNative => 'اللغة الأم';

  @override
  String get profileFieldDisplayLanguage => 'لغة العرض';

  @override
  String get profileLearningLanguageReadOnly => 'اختر اللغة التي تتعلمها.';

  @override
  String get settingsKeyboardOpenCheatsheet =>
      'فتح ورقة اختصارات لوحة المفاتيح';

  @override
  String get settingsKeyboardOpenCheatsheetSubtitle => 'تصفّح كل اختصار وخصّصه';

  @override
  String get settingsKeyboardCustomizeTitle => 'تخصيص الاختصارات';

  @override
  String hotkeysHelpSubtitle(String key) {
    return 'اضغط $key في أي وقت لفتح هذه القائمة.';
  }

  @override
  String get hotkeysHelpSearchHint => 'بحث الاختصارات';

  @override
  String get hotkeysHelpEmpty => 'لا اختصارات مطابقة';

  @override
  String get hotkeysHelpCustomize => 'تخصيص الاختصارات';

  @override
  String hotkeysSettingsSubtitle(String key) {
    return 'انقر صفًا للتغيير. اضغط $key في أي وقت.';
  }

  @override
  String get hotkeysFilterHint => 'تصفية الاختصارات';

  @override
  String get hotkeysResetTooltip => 'إعادة تعيين هذا الاختصار';

  @override
  String get hotkeysEditTooltip => 'تغيير الاختصار';

  @override
  String get settingsAboutMadeWithCare => 'صُنع بعناية لمتعلّمي اللغات.';

  @override
  String settingsAboutVersion(String version) {
    return 'v$version';
  }

  @override
  String get settingsAboutOpenSourceTitle => 'مفتوح المصدر';

  @override
  String get settingsAboutOpenSourceSubtitle =>
      'عرض الشيفرة المصدرية على GitHub';

  @override
  String get settingsAboutContactTitle => 'اتصل بالمطوّر';

  @override
  String get settingsAboutContactSubtitle =>
      'أرسل ملاحظات أو أبلغ عن خطأ مباشرة';

  @override
  String get settingsAboutContactEmailLabel => 'البريد الإلكتروني';

  @override
  String get settingsAboutContactWeChatLabel => 'WeChat';

  @override
  String get settingsAboutContactMixinLabel => 'Mixin';

  @override
  String get settingsAboutContactCopiedEmail =>
      'تم نسخ البريد الإلكتروني إلى الحافظة';

  @override
  String get settingsAboutContactCopiedWeChat =>
      'تم نسخ معرّف WeChat إلى الحافظة';

  @override
  String get settingsAboutContactCopiedMixin =>
      'تم نسخ معرّف Mixin إلى الحافظة';

  @override
  String get settingsDiagnosticsLoggingTitle => 'تسجيل التشخيص';

  @override
  String get settingsDiagnosticsLoggingSubtitle =>
      'سجّل تفاصيل إضافية لمشكلات YouTube والمزامنة وتسجيل الدخول';

  @override
  String get settingsDiagnosticsPrivacyNote =>
      'تبقى السجلات على هذا الجهاز حتى تصدّرها. يتم إخفاء الرموز وملفات تعريف الارتباط.';

  @override
  String get settingsDiagnosticsExportTitle => 'تصدير تقرير التشخيص';

  @override
  String get settingsDiagnosticsExportSubtitle =>
      'احفظ zip من السجلات الأخيرة للدعم';

  @override
  String get settingsDiagnosticsExportSuccess => 'تم حفظ تقرير التشخيص.';

  @override
  String get settingsDiagnosticsExportError => 'تعذّر تصدير تقرير التشخيص.';

  @override
  String get settingsCheckForUpdatesTitle => 'التحقق من التحديثات';

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'معرفة ما إذا كان إصدار أحدث للتنزيل المباشر متاحًا';

  @override
  String get updateAvailableTitle => 'تحديث متاح';

  @override
  String get updateAvailableBadgeSemantics => 'تحديث متاح';

  @override
  String get updateMandatoryTitle => 'تحديث مطلوب';

  @override
  String updateVersionLine(String current, String latest) {
    return 'المثبّت $current ← $latest';
  }

  @override
  String get updateNow => 'التحديث الآن';

  @override
  String get updateLater => 'لاحقًا';

  @override
  String get updateDismiss => 'تجاهل';

  @override
  String get updateCancel => 'إلغاء';

  @override
  String get updateRetry => 'إعادة المحاولة';

  @override
  String get updatePreparing => 'جارٍ تحضير التنزيل…';

  @override
  String updateDownloading(int percent) {
    return 'جارٍ تنزيل التحديث… $percent%';
  }

  @override
  String get updateVerifying => 'جارٍ التحقق من التنزيل…';

  @override
  String get updateOpeningInstaller => 'جارٍ فتح المثبّت…';

  @override
  String get updateErrorDownload =>
      'فشل التنزيل. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get updateErrorChecksum => 'كان التنزيل تالفًا. حاول مرة أخرى.';

  @override
  String get updateErrorPermission =>
      'تم رفض إذن التثبيت. اسمح بالتثبيت من هذا التطبيق في إعدادات النظام، ثم حاول مرة أخرى.';

  @override
  String get updateErrorAlreadyRunning => 'تنزيل تحديث قيد التقدم مسبقًا.';

  @override
  String get updateErrorInstallation => 'تعذّر فتح المثبّت. حاول مرة أخرى.';

  @override
  String get updateErrorGeneric => 'فشل التحديث. حاول مرة أخرى.';

  @override
  String get updateUpToDate => 'أنت على أحدث إصدار.';

  @override
  String get updateCheckOffline => 'تعذّر التحقق من التحديثات. تحقق من اتصالك.';

  @override
  String get updateStoreChannelHint =>
      'هذا الإصدار من TestFlight أو متجر Play — التحديثات يتولاها المتجر.';

  @override
  String get lookupSheetTitle => 'بحث';

  @override
  String get lookupSectionTranslation => 'الترجمة';

  @override
  String get lookupSectionContextualTranslation => 'ترجمة سياقية';

  @override
  String get lookupSectionDictionary => 'تعريف';

  @override
  String get lookupLoading => 'جارٍ التحميل…';

  @override
  String get lookupErrorRetry => 'إعادة المحاولة';

  @override
  String get lookupEmpty => 'لا نتيجة.';

  @override
  String get lookupLemma => 'الجذر';

  @override
  String get lookupIpa => 'IPA';

  @override
  String get lookupExamples => 'أمثلة';

  @override
  String get lookupClose => 'إغلاق';

  @override
  String get lookupCopy => 'نسخ';

  @override
  String get lookupCopySuccess => 'تم النسخ إلى الحافظة';

  @override
  String get lookupTapToExpand => 'وسّع للتحميل';

  @override
  String get lookupSourceLanguage => 'لغة المصدر';

  @override
  String get lookupTargetLanguage => 'لغة الهدف';

  @override
  String get lookupSwapLanguages => 'تبديل اللغات';

  @override
  String get lookupPickSourceTitle => 'اختر لغة المصدر';

  @override
  String get lookupPickTargetTitle => 'اختر لغة الهدف';

  @override
  String get lookupRefresh => 'تحديث';

  @override
  String get lookupCloudRequiresSignIn =>
      'سجّل الدخول ضمن الإعدادات لاستخدام القاموس السحابي والترجمة والترجمة السياقية.';

  @override
  String get lookupLanguageEnUs => 'English';

  @override
  String get lookupLanguageEnGb => 'الإنجليزية (بريطانيا)';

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
  String get lookupSourceResetToLearning =>
      'تمت إعادة تعيين لغة المصدر إلى افتراضي التعلم';

  @override
  String lookupCreditsRemainingLabel(String n) {
    return 'تبقّى $n اليوم';
  }

  @override
  String lookupCreditsRunningLowLabel(String n) {
    return 'على وشك النفاد — تبقّى $n اليوم';
  }

  @override
  String get vocabularyAddToVocabulary => 'إضافة إلى المفردات';

  @override
  String get vocabularyAddContext => 'إضافة سياق';

  @override
  String get vocabularyAlreadyInVocabulary => 'موجود مسبقًا في المفردات';

  @override
  String get vocabularyAdding => 'جارٍ الإضافة…';

  @override
  String get vocabularyAddWord => 'إضافة كلمة';

  @override
  String get vocabularyAddWordDescription =>
      'أضف كلمة لمراجعتها لاحقًا — لا سياق مطلوب.';

  @override
  String get vocabularyAddWordPlaceholder => 'اكتب كلمة…';

  @override
  String get vocabularyWordAdded => 'تمت إضافة الكلمة';

  @override
  String get vocabularyAddWordFailed => 'تعذّرت إضافة الكلمة.';

  @override
  String get vocabularyRemoving => 'جارٍ الإزالة…';

  @override
  String get vocabularyConfirmDeleteTitle => 'الإزالة من المفردات؟';

  @override
  String get vocabularyConfirmDeleteBody => 'هذا يحذف الكلمة وكل سياقاتها.';

  @override
  String get vocabularyCancel => 'إلغاء';

  @override
  String get vocabularyDelete => 'حذف';

  @override
  String get vocabularyTitle => 'المفردات';

  @override
  String get vocabularyProfileEntry => 'المفردات';

  @override
  String get vocabularyProfileEntryHint =>
      'مراجعة الكلمات المحفوظة والبطاقات التعليمية';

  @override
  String get vocabularyReview => 'مراجعة';

  @override
  String get vocabularyAllWords => 'كل الكلمات';

  @override
  String get vocabularyTotal => 'المجموع';

  @override
  String get vocabularyDue => 'مستحق';

  @override
  String get vocabularyStatusNew => 'جديد';

  @override
  String get vocabularyStatusLearning => 'قيد التعلم';

  @override
  String get vocabularyStatusReviewing => 'قيد المراجعة';

  @override
  String get vocabularyStatusMastered => 'متقَن';

  @override
  String get vocabularyNoWords => 'لا كلمات بعد';

  @override
  String get vocabularyNoWordsDescription =>
      'اكتب كلمة لإضافتها بنفسك، أو حدّد نصًا في النص المكتوب لحفظه مع سياقه.';

  @override
  String get vocabularyNoDueItems => 'لا شيء مستحق الآن';

  @override
  String get vocabularyNoDueItemsDescription =>
      'يمكنك بدء مراجعة مخصصة لكل الكلمات، بحسب الحالة أو اللغة أو مجموعة عشوائية.';

  @override
  String get vocabularyNoMatches => 'لا كلمات مطابقة';

  @override
  String get vocabularyNoMatchesDescription =>
      'جرّب بحثًا مختلفًا أو امسح مرشحي الحالة واللغة.';

  @override
  String get vocabularyListLoadFailed => 'تعذّر تحميل مفرداتك.';

  @override
  String get vocabularyCustomReview => 'مراجعة مخصصة';

  @override
  String get vocabularySelectReviewItems => 'اختر ما تراجعه';

  @override
  String get vocabularyReviewDueItems => 'عناصر مستحقة';

  @override
  String get vocabularyReviewDueHint => 'كلمات مجدولة لليوم أو قبل';

  @override
  String get vocabularyReviewAll => 'كل الكلمات';

  @override
  String get vocabularyReviewAllHint => 'راجع كل كلمة في كتابك';

  @override
  String get vocabularyReviewByStatus => 'بحسب الحالة';

  @override
  String get vocabularyReviewByStatusHint =>
      'ركّز على الجديد أو قيد التعلم أو قيد المراجعة أو المتقَن';

  @override
  String get vocabularyReviewByLanguage => 'بحسب اللغة';

  @override
  String get vocabularyReviewByLanguageHint =>
      'اقتصر الجلسة على لغة مصدر واحدة';

  @override
  String get vocabularyReviewRandom => 'عشوائي';

  @override
  String get vocabularyReviewRandomHint => 'اخلط وخذ مجموعة تدريب قصيرة';

  @override
  String get vocabularyNumberOfWords => 'عدد الكلمات';

  @override
  String vocabularyQueueCount(int count) {
    return '$count كلمة';
  }

  @override
  String get vocabularyStartReview => 'بدء المراجعة';

  @override
  String get vocabularyEmptyQueue => 'لا كلمات تطابق هذا التحديد.';

  @override
  String get vocabularyExitReview => 'خروج من المراجعة';

  @override
  String get vocabularyHowWellDoYouKnow => 'ما مدى معرفتك بهذا؟';

  @override
  String get vocabularyDontKnow => 'لا أعرف';

  @override
  String get vocabularyKnow => 'أعرف';

  @override
  String get vocabularyKnowWell => 'أعرف جيدًا';

  @override
  String get vocabularySkip => 'تخطّي';

  @override
  String get vocabularyUndo => 'تراجع';

  @override
  String vocabularyProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String vocabularyRemaining(int count) {
    return 'تبقّى $count';
  }

  @override
  String get vocabularyFlipBack => 'قلب للخلف';

  @override
  String get vocabularyReviewComplete => 'اكتملت المراجعة';

  @override
  String get vocabularyReviewCompleteDescription =>
      'عمل رائع. تم حفظ تقييماتك.';

  @override
  String get vocabularyDone => 'تم';

  @override
  String get vocabularySearchPlaceholder => 'بحث الكلمات';

  @override
  String get vocabularyFilterStatus => 'الحالة';

  @override
  String get vocabularyFilterLanguage => 'اللغة';

  @override
  String get vocabularyFilterAll => 'الكل';

  @override
  String get vocabularyFilters => 'المرشحات';

  @override
  String get vocabularyContext => 'السياق';

  @override
  String get vocabularyDictionary => 'القاموس';

  @override
  String get vocabularyNotes => 'ملاحظات';

  @override
  String get vocabularyNotesPlaceholder => 'ملاحظات قريبًا';

  @override
  String get vocabularyNoContextAvailable => 'لا سياق متاح';

  @override
  String get vocabularyAddSentence => 'إضافة جملة (اختياري)';

  @override
  String get vocabularySentenceAdded => 'تمت إضافة الجملة';

  @override
  String get vocabularyManualSource => 'أُضيفت يدويًا';

  @override
  String get vocabularyDictionaryLoading => 'جارٍ البحث في القاموس…';

  @override
  String get vocabularyDictionaryNotAvailable =>
      'لم يُعثر على تعريف لهذه الكلمة.';

  @override
  String get vocabularyOverdue => 'متأخر';

  @override
  String get vocabularyToday => 'اليوم';

  @override
  String get vocabularyTomorrow => 'غدًا';

  @override
  String vocabularyInDays(int days) {
    return 'بعد $days يوم';
  }

  @override
  String get vocabularyKeyboardShortcuts =>
      'اختصارات: Space قلب/عودة · 1/2/3 تقييم · ← السابق · → تخطّي · Esc خروج';

  @override
  String vocabularyContextsCount(int count) {
    return '$count سياق';
  }

  @override
  String vocabularyReviewsCount(int count) {
    return '$count مراجعة';
  }

  @override
  String get vocabularyFlipHint => 'انقر للقلب';

  @override
  String get vocabularyPronounce => 'نطق';

  @override
  String get vocabularyFlipHintShortcuts => 'Space للقلب · 1 / 2 / 3 للتقييم';

  @override
  String get vocabularyPlaySegment => 'تشغيل المقطع';

  @override
  String get vocabularyOpenInPlayer => 'فتح في المشغّل';

  @override
  String get vocabularyOpenInPlayerDescription =>
      'فتح المشغّل سينهي جلسة المراجعة هذه. تقييماتك حتى الآن محفوظة.';

  @override
  String get vocabularyShadowReading => 'القراءة الظلية';

  @override
  String get vocabularyShadowReadingDescription =>
      'المتابعة إلى المشغّل للقراءة الظلية؟ هذا ينهي جلسة المراجعة. تقييماتك حتى الآن محفوظة.';

  @override
  String get vocabularyEchoReading => 'قراءة الصدى';

  @override
  String get vocabularyPracticeDismiss => 'إغلاق التدريب';

  @override
  String get vocabularyPracticePause => 'إيقاف مؤقت';

  @override
  String get vocabularyStatsExpand => 'إظهار تفصيل الحالة';

  @override
  String get vocabularyStatsCollapse => 'إخفاء تفصيل الحالة';

  @override
  String get vocabularyPreviousContext => 'السياق السابق';

  @override
  String get vocabularyNextContext => 'السياق التالي';

  @override
  String vocabularyContextOfTotal(int current, int total) {
    return '$current من $total';
  }

  @override
  String get vocabularyContextualTranslation => 'ترجمة سياقية';

  @override
  String get vocabularyFetchDictionary => 'بحث في القاموس';

  @override
  String get vocabularyFetchContextual => 'ترجمة السياق';

  @override
  String get vocabularyFetching => 'جارٍ التحميل…';

  @override
  String get vocabularyAiUnavailable =>
      'سجّل الدخول لاستخدام بحث الذكاء الاصطناعي';

  @override
  String get vocabularyAiFetchFailed =>
      'تعذّر التحميل. حاول مرة أخرى عند الاتصال.';

  @override
  String get vocabularyMediaUnavailable =>
      'إجراءات الوسائط غير متاحة لهذا السياق';

  @override
  String get vocabularyMediaPlayFailed => 'تعذّر تشغيل هذا المقطع';

  @override
  String get vocabularyMediaOpenFailed => 'تعذّر فتح هذه الوسائط';

  @override
  String get vocabularyConfirmContinue => 'متابعة';

  @override
  String get vocabularySourceLabel => 'المصدر';

  @override
  String get vocabularyUnknownSource => 'مصدر غير معروف';

  @override
  String vocabularyLocatorLabel(String start, String duration) {
    return '$startث · $durationث';
  }

  @override
  String get vocabularyExportToAnki => 'تصدير إلى Anki';

  @override
  String get vocabularyExportDialogTitle => 'تصدير إلى Anki';

  @override
  String get vocabularyExport => 'تصدير';

  @override
  String get vocabularyNoItemsToExport => 'لا عناصر للتصدير';

  @override
  String get vocabularyProRequired => 'Pro مطلوب';

  @override
  String get vocabularyProRequiredDescription =>
      'تصدير Anki متاح في Enjoy Pro. رقِّ لتصدير مفرداتك كبطاقات Anki CSV.';

  @override
  String get vocabularyUpgradeToPro => 'الترقية إلى Pro';

  @override
  String get vocabularyExportSuccess => 'تم تصدير المفردات.';

  @override
  String get vocabularyExportError => 'تعذّر تصدير المفردات.';

  @override
  String get vocabularyExportCancelled => 'أُلغي التصدير.';

  @override
  String get vocabularyExportSparseCacheHint =>
      'ظهر بطاقات أغنى عندما تُحفظ ترجمات القاموس والترجمة السياقية أثناء المراجعة.';

  @override
  String get vocabularyExportProgress => 'جارٍ التصدير…';

  @override
  String get authRequiredCloudFeaturesTitle => 'حساب مطلوب';

  @override
  String get practicePosterShareTooltip => 'مشاركة ملصق التدريب';

  @override
  String get practicePosterPreviewTitle => 'شارك تدريبك';

  @override
  String get practicePosterTagline => 'القراءة الظلية';

  @override
  String get practicePosterStatTakes => 'محاولات';

  @override
  String get practicePosterStatSentences => 'الجمل';

  @override
  String get practicePosterStatSpoken => 'المنطوق';

  @override
  String get practicePosterQrHint =>
      'امسح لتنزيل Enjoy Player\nplayer.enjoy.bot';

  @override
  String get practicePosterShareAction => 'مشاركة الملصق';

  @override
  String get practicePosterShareLabel => 'مشاركة';

  @override
  String get practicePosterShareSuccess => 'تمت مشاركة الملصق.';

  @override
  String get practicePosterSaveSuccess => 'تم حفظ الملصق.';

  @override
  String get practicePosterExportError => 'تعذّرت مشاركة ملصق التدريب.';

  @override
  String get practicePosterLoadError =>
      'تعذّر تحميل بيانات التدريب لهذا الفيديو.';

  @override
  String get notFoundTitle => 'الصفحة غير موجودة';

  @override
  String notFoundSubtitle(String uri) {
    return 'تعذّر العثور على $uri.';
  }

  @override
  String get notFoundBackHome => 'العودة إلى الرئيسية';

  @override
  String get recoveryTitle => 'البيانات المحلية تحتاج انتباهًا';

  @override
  String get recoverySubtitle =>
      'تعذّر على Enjoy Player فتح قاعدة بياناته المحلية. السبب الأكثر شيوعًا هو تحديث جزئي. بياناتك ما تزال على القرص؛ يمكنك نسخ الخطأ قبل المتابعة.';

  @override
  String get recoveryOpenLogs => 'فتح مجلد السجلات';

  @override
  String get recoveryOpenLogsError => 'تعذّر فتح مجلد السجلات.';

  @override
  String get recoveryCopyError => 'نسخ الخطأ';

  @override
  String get recoveryCopiedToClipboard => 'تم نسخ تفاصيل الخطأ إلى الحافظة.';

  @override
  String get recoveryResetLibrary => 'إعادة تعيين المكتبة المحلية';

  @override
  String get recoveryResetLibrarySubtitle =>
      'امسح قاعدة البيانات المحلية وابدأ من جديد. مكتبتك السحابية لن تتأثر. تُكتب نسخة احتياطية من الحالة الحالية في مجلد دعم التطبيق قبل المسح.';

  @override
  String get recoveryResetLibraryConfirmTitle => 'إعادة تعيين المكتبة المحلية؟';

  @override
  String get recoveryResetLibraryConfirmBody =>
      'هذا يحذف نهائيًا مكتبتك المحلية وتسجيلاتك ونصوصك وقائمة مزامنتك. تُحفظ المكتبة السحابية (إذا سجّلت الدخول). تُكتب نسخة احتياطية في مجلد دعم التطبيق أولًا.';

  @override
  String get recoveryResetLibraryConfirmAction => 'إعادة تعيين كل شيء';

  @override
  String get recoveryResetLibraryBackupError =>
      'فشل النسخ الاحتياطي — لم تُمسح قاعدة البيانات المحلية. تم تسجيل الخطأ.';

  @override
  String get recoveryResetLibrarySuccess =>
      'أُعيد تعيين المكتبة المحلية. جارٍ إعادة تحميل بياناتك…';

  @override
  String get recoveryResetLibraryError => 'تعذّرت إعادة تعيين المكتبة المحلية.';

  @override
  String get widgetErrorTitle => 'حدث خطأ ما';

  @override
  String get widgetErrorSubtitle =>
      'واجهت هذه الشاشة خطأ غير متوقع. يمكنك نسخ التفاصيل أدناه ومحاولة التنقل إلى مكان آخر.';

  @override
  String get settingsSearchHint => 'بحث الإعدادات';

  @override
  String get settingsSearchNoResultsTitle => 'لا إعدادات مطابقة';

  @override
  String get settingsSearchNoResultsHint =>
      'جرّب كلمة مختلفة، أو امسح بحثك لتصفّح كل شيء.';

  @override
  String get settingsSearchClear => 'مسح البحث';

  @override
  String get settingsSectionExpandSemantics => 'توسيع القسم';

  @override
  String get settingsSectionCollapseSemantics => 'طي القسم';

  @override
  String get settingsSectionNeedsAttention => 'يحتاج انتباهًا';

  @override
  String get transcriptBlurDisplayTitle => 'إخفاء نص النص المكتوب';

  @override
  String get transcriptBlurToggleTooltip =>
      'تدريب التمويه (التركيز على الاستماع)';

  @override
  String get transcriptBlurToggleOn => 'وضع تركيز الاستماع مفعّل';

  @override
  String get transcriptBlurToggleOff => 'وضع تركيز الاستماع معطّل';

  @override
  String get transcriptBlurEmptyTooltip => 'لا أسطر نص للتدريب بها';

  @override
  String get transcriptBlurSemanticsOn =>
      'تدريب التمويه مفعّل. انقر أو مرّر لإظهار سطر.';

  @override
  String get transcriptBlurSemanticsOff => 'تدريب التمويه معطّل.';

  @override
  String get importCraftFromText => 'Craft…';

  @override
  String get homeCraftAction => 'Craft';

  @override
  String get craftTargetLanguageLabel => 'لغة التعلم';

  @override
  String get craftPasteFromClipboard => 'لصق من الحافظة';

  @override
  String get craftCraftingProgress => 'جارٍ صياغة صوتك…';

  @override
  String get craftSameLanguageHint => 'يبدو أن هذا بلغة تعلّمك مسبقًا.';

  @override
  String get craftOfflineBanner =>
      'أنت غير متصل. Craft يحتاج اتصالًا بالإنترنت.';

  @override
  String get craftSignInRequired => 'سجّل الدخول لاستخدام Craft';

  @override
  String get craftSignInCta => 'تسجيل الدخول';

  @override
  String get craftFailureTts =>
      'تعذّر تحويل النص إلى صوت. تحقق من إعدادات مزوّد TTS أو حاول مرة أخرى.';

  @override
  String get craftFailureTranslate =>
      'تعذّرت ترجمة النص. حاول مرة أخرى أو بدّل إلى النطق المباشر.';

  @override
  String get craftFailureSave =>
      'تم إنشاء الصوت لكن تعذّر حفظه. حرّر مساحة وحاول مرة أخرى.';

  @override
  String get craftOpenAiSettings => 'فتح إعدادات الذكاء الاصطناعي';

  @override
  String get libraryProviderCraftBadge => 'Craft';

  @override
  String get craftScreenTitle => 'Craft';

  @override
  String get craftStyleLiteral => 'حرفي';

  @override
  String get craftStyleNatural => 'طبيعي';

  @override
  String get craftStyleCasual => 'غير رسمي';

  @override
  String get craftStyleFormal => 'رسمي';

  @override
  String get craftStyleSimplified => 'مبسّط';

  @override
  String get craftStyleDetailed => 'مفصّل';

  @override
  String get craftStyleCustom => 'مخصص';

  @override
  String get craftCopiedToClipboard => 'تم النسخ إلى الحافظة';

  @override
  String get craftVoiceLabel => 'الصوت';

  @override
  String get craftCaptureStop => 'إيقاف';

  @override
  String get craftCaptureCancel => 'إلغاء';

  @override
  String get craftStyleAuto => '✨ تلقائي';

  @override
  String get craftFailureAsr => 'تعذّر سماعك بوضوح. حاول التسجيل مرة أخرى.';

  @override
  String get craftFailureEmptyTranscript =>
      'كان ذلك قصيرًا جدًا. جرّب التحدث أطول قليلًا.';

  @override
  String get errorGenericLoadFailed => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String get subscriptionAutoRenewTitle => 'تجديد Pro التلقائي';

  @override
  String get subscriptionAutoRenewMonthly => 'شهري';

  @override
  String get subscriptionAutoRenewYearly => 'سنوي';

  @override
  String subscriptionAutoRenewPriceMonth(String amount) {
    return '$amount/شهر';
  }

  @override
  String subscriptionAutoRenewPriceYear(String amount) {
    return '$amount/سنة';
  }

  @override
  String get subscriptionAutoRenewSubscribe => 'اشترك مع التجديد التلقائي';

  @override
  String get subscriptionAutoRenewOn => 'التجديد التلقائي مفعّل';

  @override
  String get subscriptionAutoRenewOff => 'التجديد التلقائي معطّل';

  @override
  String get subscriptionAutoRenewIntervalMonth => 'الخطة الشهرية';

  @override
  String get subscriptionAutoRenewIntervalYear => 'الخطة السنوية';

  @override
  String subscriptionAutoRenewProvider(String provider) {
    return 'يُفوتر عبر $provider';
  }

  @override
  String get subscriptionAutoRenewCancel => 'إلغاء التجديد التلقائي';

  @override
  String get subscriptionAutoRenewCancelConfirmTitle =>
      'إلغاء التجديد التلقائي؟';

  @override
  String subscriptionAutoRenewCancelConfirmMessage(String date) {
    return 'تحتفظ بـ Pro حتى $date. لن تُفوتر مرة أخرى لهذا الاشتراك.';
  }

  @override
  String get subscriptionAutoRenewCancelConfirmAction =>
      'إلغاء التجديد التلقائي';

  @override
  String get subscriptionAutoRenewCancelKeep => 'إبقاء التجديد التلقائي';

  @override
  String subscriptionAutoRenewCancelSuccess(String date) {
    return 'أُلغي التجديد التلقائي. يبقى Pro حتى $date.';
  }

  @override
  String get subscriptionAutoRenewCancelFailed =>
      'تعذّر إلغاء التجديد التلقائي. حاول مرة أخرى.';

  @override
  String get subscriptionAutoRenewConflict =>
      'لديك مسبقًا اشتراك تجديد تلقائي نشط.';

  @override
  String get subscriptionAutoRenewPlansUnavailable =>
      'خطط التجديد التلقائي غير متاحة الآن.';

  @override
  String get subscriptionProMemberTitle => 'أنت على Pro';

  @override
  String subscriptionRenewsOn(String date) {
    return 'يتجدد في $date';
  }

  @override
  String subscriptionAccessUntil(String date) {
    return 'الوصول حتى $date';
  }

  @override
  String get subscriptionAutoRenewEndingSoon =>
      'التجديد التلقائي معطّل — يستمر Pro حتى التاريخ أعلاه';

  @override
  String get subscriptionIncludedWithPro => 'مضمّن مع Pro';

  @override
  String get subscriptionPayOnceTitle => 'ادفع لأشهر مرة واحدة';

  @override
  String get subscriptionPayOnceSubtitle =>
      'أشهر مدفوعة مسبقًا لمرة واحدة (بلا تجديد تلقائي)';

  @override
  String get creditsPackagesTitle => 'حزم الرصيد';

  @override
  String get creditsPackagesSubtitle => 'رصيد دائم لمرة واحدة — ليس اشتراكًا';

  @override
  String creditsPackagePriceCredits(String price, String credits) {
    return '$price · $credits رصيد دائم';
  }

  @override
  String get creditsPackageBuy => 'شراء رصيد';

  @override
  String get creditsPackageConfirmTitle => 'شراء حزمة رصيد؟';

  @override
  String creditsPackageConfirmMessage(String price, String credits) {
    return 'ادفع $price مقابل $credits رصيد دائم. هذا لا يغيّر اشتراكك.';
  }

  @override
  String get creditsPackageConfirmAction => 'المتابعة للدفع';

  @override
  String get creditsPackageVerifying => 'جارٍ التحقق من شراء رصيدك…';

  @override
  String get creditsPackageVerifyTimeout =>
      'تعذّر تأكيد الرصيد بعد — اسحب للتحديث أو تحقق قريبًا.';

  @override
  String get creditsPackagePurchaseSuccess => 'تم تحديث الرصيد الدائم.';

  @override
  String get creditsPackagePurchaseFailed => 'فشل شراء حزمة الرصيد';

  @override
  String creditsPermanentAvailable(String count) {
    return '$count رصيد دائم متاح';
  }

  @override
  String get subscriptionCreditsLimitMessageWithPackages =>
      'تم الوصول إلى حد رصيد الذكاء الاصطناعي. رقِّ إلى Pro أو اشترِ حزمة رصيد للمتابعة.';

  @override
  String get subscriptionViewPlansAndPackages => 'عرض الخطط والحزم';

  @override
  String creditsExhaustedDetailed(int required, int remaining) {
    return 'هذا الإجراء يحتاج $required رصيد، لكن تبقّى $remaining فقط اليوم.';
  }

  @override
  String creditsExhaustedResets(String time) {
    return 'يُعاد تعيين الرصيد في $time.';
  }

  @override
  String get byokProviderBillingMessage =>
      'رفض مزوّد الذكاء الاصطناعي هذا الطلب. تحقق من فوترة مزوّدك أو خطته.';

  @override
  String get pronouncePlay => 'تشغيل النطق';

  @override
  String get pronounceStop => 'إيقاف النطق';

  @override
  String get pronounceLoading => 'جارٍ تحميل النطق…';

  @override
  String get pronounceUnavailableLanguage => 'النطق غير متاح لهذه اللغة';

  @override
  String get pronounceTextTooLong => 'النص طويل جدًا للنطق';

  @override
  String get pronounceFailed => 'تعذّر تشغيل النطق';

  @override
  String get pronounceCreditsExhausted => 'رصيد غير كافٍ لإنشاء النطق';

  @override
  String get pronounceSignInRequired => 'سجّل الدخول لسماع النطق';

  @override
  String get assessmentPlayMyRecording => 'تشغيل تسجيلي';

  @override
  String get assessmentStopMyRecording => 'إيقاف تسجيلي';

  @override
  String get assessmentRecordingUnavailable => 'ملف التسجيل غير متاح';

  @override
  String get assessmentPlayMyClip => 'تشغيل تسجيلي لهذه الكلمة';

  @override
  String get assessmentStopMyClip => 'إيقاف تسجيلي لهذه الكلمة';

  @override
  String get assessmentClipUnavailable => 'لا مقطع تسجيل لهذه الكلمة';

  @override
  String get subscriptionTierCatalogTitle => 'اختر خطتك';

  @override
  String get subscriptionTierCatalogDescription =>
      'كل الفئات تشمل ميزات الذكاء الاصطناعي نفسها. اختر بدل الرصيد ودورة الفوترة، ثم اختر طريقة الدفع.';

  @override
  String get subscriptionTierCatalogRecommended => 'موصى به';

  @override
  String get subscriptionTierCatalogChoosePro => 'اختيار Pro';

  @override
  String get subscriptionTierCatalogExtendPro => 'تمديد Pro';

  @override
  String get subscriptionTierCatalogChooseLite => 'اختيار Lite';

  @override
  String get subscriptionTierCatalogExtendLite => 'تمديد Lite';

  @override
  String get subscriptionTierCatalogNotSelected => 'التخفيض غير متاح';

  @override
  String get subscriptionUpgradedToLite => 'أنت الآن Lite — استمتع!';

  @override
  String subscriptionTierCatalogSelectedInterval(String amount, String unit) {
    return '$amount / $unit — يُفوتر عبر Stripe';
  }

  @override
  String subscriptionTierCatalogIntervalYearSavings(String percent) {
    return 'وفّر $percent%';
  }

  @override
  String get subscriptionTierCatalogPerMonth => 'شهر';

  @override
  String get subscriptionTierCatalogPerYear => 'سنة';

  @override
  String subscriptionPurchaseModalUnifiedTitle(String tier, String interval) {
    return 'اختر كيف تدفع لـ $tier · $interval';
  }

  @override
  String get subscriptionPurchaseModalUnifiedDescription =>
      'التجديد التلقائي يبقي اشتراكك نشطًا ويتجدّد تلقائيًا. الدفع مرة واحدة يشتري فترة مدفوعة مسبقًا ثابتة بلا تجديد تلقائي.';

  @override
  String get subscriptionPurchaseModalAutoRenewActiveWarning =>
      'لديك مسبقًا اشتراك تجديد تلقائي نشط. ألغه لتغيير خيارات الفوترة.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenew => 'تجديد تلقائي';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewSubtitle =>
      'موصى به — يتجدد تلقائيًا. ألغِ في أي وقت.';

  @override
  String get subscriptionPurchaseModalOptionAutoRenewFootnote =>
      'يُفوتر عبر Stripe';

  @override
  String get subscriptionPurchaseModalOptionPrepaid => 'دفع مرة واحدة';

  @override
  String get subscriptionPurchaseModalOptionPrepaidSubtitle =>
      'بلا تجديد تلقائي. ادفع لفترة ثابتة مقدمًا.';

  @override
  String get subscriptionPurchaseModalOptionPrepaidFootnote => 'دفعة واحدة';

  @override
  String get subscriptionPurchaseModalSubscribeAutoRenewCta =>
      'اشترك مع التجديد التلقائي';

  @override
  String get subscriptionBalanceToCreditsTitle => 'تحويل الرصيد إلى رصيد دائم';

  @override
  String subscriptionBalanceToCreditsDescriptionWithPreview(
    String usd,
    String credits,
  ) {
    return 'انقل رصيدك القديم $usd إلى ~$credits رصيد دائم في صفحة الرصيد.';
  }

  @override
  String get subscriptionBalanceToCreditsDescriptionEmpty =>
      'عندما يكون لديك رصيد من إيداعات سابقة، حوّله هنا إلى رصيد دائم.';

  @override
  String get subscriptionBalanceToCreditsCta => 'تحويل إلى رصيد';

  @override
  String get subscriptionBalanceToCreditsComingSoonTitle =>
      'تحويل الرصيد قريبًا';

  @override
  String subscriptionBalanceToCreditsComingSoonMessage(String usd) {
    return 'لديك $usd في الرصيد القديم. تدفق التحويل إلى الرصيد يصل إلى تطبيق سطح المكتب في تحديث قادم. حتى ذلك الحين، أدر رصيدك في تطبيق الويب.';
  }

  @override
  String get onboardingTipSkip => 'تخطّي';

  @override
  String get onboardingTipHomeImportTitle => 'استيراد وسائط';

  @override
  String get onboardingTipHomeImportBody =>
      'أحضر ملفًا محليًا أو فيديو YouTube للتدريب.';

  @override
  String get onboardingTipHomeCraftTitle => 'Craft';

  @override
  String get onboardingTipHomeCraftBody =>
      'أنشئ صوت تدريب من نص عندما لا يكون لديك فيديو بعد.';

  @override
  String get onboardingTipEmptyTranscriptLocalTitle => 'إضافة نص';

  @override
  String get onboardingTipEmptyTranscriptLocalBody =>
      'استخرج الترجمة من الملف أو استورد ملف ترجمة للتدريب سطرًا بسطر.';

  @override
  String get onboardingTipEmptyTranscriptYoutubeTitle => 'جلب النص';

  @override
  String get onboardingTipEmptyTranscriptYoutubeBody =>
      'اجلب ترجمات هذا الفيديو من السحابة لفتح التدريب.';

  @override
  String get onboardingTipEchoTitle => 'وضع الصدى';

  @override
  String get onboardingTipEchoBody =>
      'فعّل الصدى للقراءة الظلية لكل سطر والتدريب على النطق مع الصوت.';

  @override
  String get onboardingTipRecordTitle => 'سجّل نفسك';

  @override
  String get onboardingTipRecordBody => 'سجّل صوتك على سطر، ثم قارنه بالأصل.';

  @override
  String get onboardingTipAssessTitle => 'تقييم النطق';

  @override
  String get onboardingTipAssessBody =>
      'بعد التسجيل، تحقق من ملاحظات نطق تلك المحاولة.';

  @override
  String get settingsResetProductTipsTitle => 'إعادة تعيين نصائح المنتج';

  @override
  String get settingsResetProductTipsSubtitle =>
      'أظهر نصائح الرئيسية والمشغّل مرة أخرى كما لو كنت جديدًا.';

  @override
  String get settingsResetProductTipsConfirmTitle =>
      'إعادة تعيين نصائح المنتج؟';

  @override
  String get settingsResetProductTipsConfirmBody =>
      'ستظهر نصائح Craft والاستيراد والنصوص والتدريب مرة أخرى. مكتبتك وحسابك لن يتغيرا.';

  @override
  String get settingsResetProductTipsConfirmAction => 'إعادة تعيين النصائح';

  @override
  String get settingsResetProductTipsDone => 'تمت إعادة تعيين نصائح المنتج';

  @override
  String get settingsAnalyticsCaptureTitle => 'تحليلات الاستخدام';

  @override
  String get settingsAnalyticsCaptureSubtitle =>
      'شارك بيانات استخدام مجهولة لتحسين Enjoy. لا تشمل أبدًا وسائطك أو نصوصك أو ملاحظاتك.';

  @override
  String get transcriptEmptyFetchYoutube => 'جلب النص';

  @override
  String homeGoalOfMinutes(int minutes) {
    return 'من $minutes دقيقة';
  }

  @override
  String homeGoalProgressRemaining(int done, int goal, int left) {
    return '$done / $goal دقيقة · تبقّى $left دقيقة';
  }

  @override
  String homeGoalProgressDone(int done, int goal) {
    return '$done / $goal دقيقة';
  }

  @override
  String get homeContinueAction => 'متابعة';

  @override
  String get homeOpenLibrary => 'فتح المكتبة';

  @override
  String homeContinueLine(int line, int total) {
    return '$line من $total';
  }

  @override
  String get homeContinueEchoOn => 'الصدى مفعّل';

  @override
  String get mediaRelativeToday => 'اليوم';

  @override
  String get mediaRelativeYesterday => 'أمس';

  @override
  String libraryTileAdded(String date) {
    return 'أُضيف $date';
  }

  @override
  String get vocabularyOverline => 'كتاب كلماتك';

  @override
  String vocabularyReviewDueAction(int count) {
    return 'مراجعة $count مستحق';
  }

  @override
  String get vocabularyDueToday => 'مستحق اليوم';

  @override
  String vocabularyDueEstimate(int minutes) {
    return 'كلمات مجدولة لليوم أو قبل · نحو $minutes دقيقة';
  }

  @override
  String get vocabularyByStatus => 'بحسب الحالة';

  @override
  String vocabularyDueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كلمة بانتظار المراجعة',
      many: '$count كلمة بانتظار المراجعة',
      few: '$count كلمات بانتظار المراجعة',
      two: 'كلمتان بانتظار المراجعة',
      one: 'كلمة واحدة بانتظار المراجعة',
      zero: 'لا توجد كلمات بانتظار المراجعة',
    );
    return '$_temp0';
  }

  @override
  String get vocabularyDueReviewBody =>
      'كلمات مجدولة لليوم أو قبل. Space يقلب بطاقة؛ 1 و2 و3 تقيّمها.';

  @override
  String vocabularyFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get vocabularyFewer => 'أقل';

  @override
  String get vocabularyMore => 'المزيد';

  @override
  String get vocabularyProBadge => 'Pro';

  @override
  String get libraryOverlineLocal => 'على هذا الجهاز';

  @override
  String get libraryOverlineCloud => 'محفوظ في حساب Enjoy الخاص بك';

  @override
  String librarySearchResults(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نتيجة عن “$query”',
      many: '$count نتيجة عن “$query”',
      few: '$count نتائج عن “$query”',
      two: 'نتيجتان عن “$query”',
      one: 'نتيجة واحدة عن “$query”',
      zero: 'لا نتائج عن “$query”',
    );
    return '$_temp0';
  }

  @override
  String get profileSyncedFromAccount => 'تمت مزامنته من حسابك';

  @override
  String get profileCreditsToday => 'رصيد اليوم';

  @override
  String get profileCreditsUsageLink => 'الاستخدام';

  @override
  String get profileCreditsResetsDaily => 'يُعاد تعيينه يوميًا';

  @override
  String profileCreditsResetsWithPermanent(String count) {
    return 'يُعاد تعيينه يوميًا · زائد $count رصيد دائم';
  }

  @override
  String get profileCreditsRunningLow => 'رصيد اليوم على وشك النفاد';

  @override
  String get profilePracticeEmptyHint => 'ابدأ أول جلسة صدى لملء هذه';

  @override
  String get profileMinutesUnit => 'دقيقة';

  @override
  String get profileSettingsHint =>
      'المظهر ومزوّدو الذكاء الاصطناعي والتسجيل والاختصارات';

  @override
  String vocabularyReviewDueValue(int count) {
    return '$count مستحق';
  }

  @override
  String get settingsSectionAccount => 'الحساب';

  @override
  String get settingsSectionAccountHint => 'هويتك في Enjoy وتسجيل خروجك';

  @override
  String settingsAccountCreditsTodayValue(String used, String limit) {
    return '$used / $limit اليوم';
  }

  @override
  String get discoverOverline => 'قنوات YouTube التي تتابعها';

  @override
  String get discoverRecentUploads => 'أحدث المقاطع';

  @override
  String discoverUpdatedAgo(String age) {
    return 'حُدِّث $age';
  }

  @override
  String discoverHoursAgo(int count) {
    return 'قبل $count ساعة';
  }

  @override
  String discoverDaysAgo(int count) {
    return 'قبل $count يوم';
  }

  @override
  String discoverMinutesAgo(int count) {
    return 'قبل $count دقيقة';
  }

  @override
  String get discoverJustNow => 'الآن';

  @override
  String get discoverAddToLibraryAction => 'إضافة إلى المكتبة';

  @override
  String get discoverStripSubscribe => 'اشتراك';

  @override
  String get subscriptionSummaryCurrentPlan => 'الخطة الحالية';

  @override
  String get subscriptionSummaryStatus => 'الحالة';

  @override
  String get subscriptionSummaryExpiration => 'الانتهاء';

  @override
  String get subscriptionSummaryDailyCredits => 'حد الرصيد اليومي';

  @override
  String get subscriptionChoosePlan => 'اختر خطتك';

  @override
  String get creditsUsageUtcDates => 'تواريخ UTC';

  @override
  String get subscriptionPackagesLink => 'حزم الرصيد';

  @override
  String get playerEchoShort => 'الصدى';

  @override
  String playerLineOfTotal(Object line, Object total) {
    return 'السطر $line من $total';
  }

  @override
  String syncLastSyncToday(String time) {
    return 'اليوم، $time';
  }

  @override
  String get syncRowWaiting => 'بانتظار';

  @override
  String get syncRowFailed => 'فشل';

  @override
  String syncRowRetries(int count) {
    return '$count محاولات';
  }

  @override
  String get syncEntityRecording => 'التسجيل';

  @override
  String get syncEntityVocabulary => 'عنصر مفردات';

  @override
  String get assessmentWordsSection => 'كلمات';

  @override
  String get assessmentMarginOverline => 'النطق';

  @override
  String get assessmentLevelExcellent => 'ممتاز';

  @override
  String get assessmentLevelGood => 'جيد';

  @override
  String get assessmentLevelFair => 'مقبول';

  @override
  String get assessmentLevelPoor => 'يحتاج عملًا';

  @override
  String get playerMore => 'المزيد';

  @override
  String get playerMoreTranscriptSection => 'النص المكتوب';

  @override
  String get playerMoreAddSubtitleFile => 'إضافة ملف ترجمة…';

  @override
  String get playerMoreUseEmbeddedSubtitles => 'استخدام الترجمة المدمجة…';

  @override
  String get playerMoreCreateAiTranscript => 'إنشاء نص بالذكاء الاصطناعي…';

  @override
  String get playerMoreTranscribeAgain => 'نسخ مرة أخرى…';

  @override
  String get playerMoreAddWordTimings => 'إضافة توقيتات كلمات وIPA';

  @override
  String get playerMoreAddIpa => 'إضافة نطق (IPA)';

  @override
  String get playerMoreRefreshFromCloud => 'تحديث من السحابة';

  @override
  String get playerMoreEditTranscript => 'تحرير النص';

  @override
  String get transcriptEditorTitle => 'تحرير النص';

  @override
  String get transcriptEditorSave => 'حفظ';

  @override
  String get transcriptEditorSaved => 'تم تحديث النص';

  @override
  String get transcriptEditorSaveFailed => 'تعذّر حفظ النص. حاول مرة أخرى.';

  @override
  String get transcriptEditorInvalidTiming =>
      'يجب أن تكون البداية والمدة وقتين بالثواني، مثل 1.25.';

  @override
  String get transcriptEditorEmpty => 'هذه الوسائط لا نص لتحريره.';

  @override
  String get transcriptEditorNoCues => 'هذا النص لا أسطر لتحريرها.';

  @override
  String get transcriptEditorDiscardTitle =>
      'التخلّص من التعديلات غير المحفوظة؟';

  @override
  String get transcriptEditorDiscardMessage =>
      'لم تُحفظ تعديلاتك على هذا النص.';

  @override
  String get transcriptEditorDiscardConfirm => 'تخلّص';

  @override
  String transcriptEditorLineLabel(int index) {
    return 'السطر $index';
  }

  @override
  String get transcriptEditorFieldStart => 'البداية (بالثواني)';

  @override
  String get transcriptEditorFieldDuration => 'المدة (بالثواني)';

  @override
  String get playerMoreDownloadTranscript => 'تنزيل النص…';

  @override
  String get playerMoreMediaSection => 'الوسائط';

  @override
  String get playerMoreEditDetails => 'تحرير التفاصيل';

  @override
  String get playerMoreExportLoopClip => 'تصدير التكرار كمقطع…';

  @override
  String get playerMoreExportLoopClipSuccess => 'تم تصدير مقطع التكرار';

  @override
  String get playerMoreExportLoopClipFailed => 'تعذّر تصدير مقطع التكرار';

  @override
  String get playerMoreExportLoopClipFfmpegMissing =>
      'FFmpeg غير متاح على هذا الجهاز';

  @override
  String get playerMoreKeyboardShortcuts => 'اختصارات لوحة المفاتيح';

  @override
  String get subtitlesPanelTitle => 'الترجمات والعرض';

  @override
  String get subtitlesSectionSubtitles => 'الترجمات';

  @override
  String get subtitlesSectionDisplay => 'العرض';

  @override
  String get transcriptTypefaceLabel => 'نوع النص';

  @override
  String get transcriptTypefaceBook => 'كتاب';

  @override
  String get transcriptTypefaceClean => 'نظيف';

  @override
  String get subtitlesHighlightSpokenWord => 'تمييز الكلمة المنطوقة';

  @override
  String get subtitlesHighlightSpokenWordHint =>
      'ضع خطًا تحت كل كلمة عند نطقها.';

  @override
  String get subtitlesIpaUnderWords => 'IPA تحت الكلمات';

  @override
  String get subtitlesIpaUnderWordsHint => 'انقر كلمة لسماعها.';

  @override
  String get subtitlesNeedsWordTimingsMore =>
      'أضف توقيتات الكلمات وIPA أولًا (··· المزيد).';

  @override
  String get subtitlesNeedsWordTimingsBelow =>
      'أضف توقيتات الكلمات وIPA أولًا (أدناه).';

  @override
  String get subtitlesManageFromMore => 'أضف أو استبدل النص من ··· المزيد.';

  @override
  String get transcriptEnrichRunningOwned =>
      'جارٍ إنشاء توقيتات الكلمات والنطق';

  @override
  String get transcriptEnrichRunningYoutube => 'جارٍ إنشاء النطق';

  @override
  String get playerDictateShort => 'إملاء';

  @override
  String get playerDictateHintHover =>
      'إملاء · استمع، ثم مرّر فوق سطر للاطّلاع';

  @override
  String get playerDictateHintHold => 'اضغط مطولًا للإظهار';

  @override
  String playerDockPractisedLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت ممارسة $count سطر',
      many: 'تمت ممارسة $count سطرًا',
      few: 'تمت ممارسة $count أسطر',
      two: 'تمت ممارسة سطران',
      one: 'تمت ممارسة سطر واحد',
      zero: 'لم تُمارَس أي أسطر بعد',
    );
    return '$_temp0';
  }

  @override
  String playerDockLoopingLine(int line) {
    return 'تكرار السطر $line';
  }

  @override
  String playerDockLoopingLines(int start, int end) {
    return 'تكرار الأسطر $start–$end';
  }

  @override
  String playerDockLoopHint(String seconds) {
    return '$secondsث · + يضيف سطرًا، − يسقط سطرًا';
  }

  @override
  String playerDockRecordingProgress(String elapsed, String total) {
    return 'تسجيل · $elapsedث من $totalث';
  }

  @override
  String playerDockDictatingLine(int line) {
    return 'إملاء السطر $line';
  }

  @override
  String get playerDockDictateHover => 'مرّر فوق سطر للاطّلاع';

  @override
  String get playerDockDictateHold => 'اضغط مطولًا للإظهار';

  @override
  String get playerRepeatOff => 'التكرار: متوقف';

  @override
  String get playerRepeatItem => 'تكرار هذا العنصر';

  @override
  String get playerRepeatLoop => 'تكرار حلقة الصدى';

  @override
  String playerMarginCloseTooltip(String close) {
    return '$close · Esc';
  }

  @override
  String takeNumbered(int number) {
    return 'المحاولة $number';
  }

  @override
  String takesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count محاولة',
      many: '$count محاولة',
      few: '$count محاولات',
      two: 'محاولتان',
      one: 'محاولة واحدة',
      zero: 'لا محاولات',
    );
    return '$_temp0';
  }

  @override
  String get takeNotScoredClick => 'لم يُقيَّم بعد · انقر للتقييم';

  @override
  String get takeNotScoredTap => 'لم يُقيَّم بعد · انقر للتقييم';

  @override
  String get takesMarginTitleClick => 'محاولاتك · انقر للتشغيل';

  @override
  String get takesMarginTitleTap => 'محاولاتك · انقر للتشغيل';

  @override
  String get takesPitchOnLoop => 'منحنى النبرة على التكرار';

  @override
  String lookupInThisAudio(String time) {
    return 'في هذا الصوت · $time';
  }

  @override
  String lookupInThisVideo(String time) {
    return 'في هذا الفيديو · $time';
  }

  @override
  String takeAssessmentTitle(int number) {
    return 'المحاولة $number · التقييم';
  }

  @override
  String get settingsSectionNetwork => 'الشبكة';

  @override
  String get settingsSectionNetworkHint => 'توجيه البروكسي وVPN';

  @override
  String get settingsNetworkProxyModeTitle => 'وضع البروكسي';

  @override
  String get settingsNetworkProxyModeSystem => 'النظام';

  @override
  String get settingsNetworkProxyModeManual => 'يدوي';

  @override
  String get settingsNetworkProxyModeDirect => 'مباشر';

  @override
  String get settingsNetworkProxyModeHint =>
      'النظام يتبع بروكسي نظام تشغيلك (Clash، sing-box وما شابه). اليدوي يستخدم العنوان أدناه. المباشر يتجاوز كل بروكسي.';

  @override
  String get settingsNetworkProxyUrlLabel => 'عنوان البروكسي';

  @override
  String get settingsNetworkProxyUrlHint =>
      '127.0.0.1:7890 أو http://host:port';

  @override
  String get settingsNetworkProxyUrlInvalid =>
      'أدخل بروكسي HTTP بصيغة host:port. بروكسيات SOCKS غير مدعومة.';

  @override
  String get settingsNetworkProxySave => 'حفظ البروكسي';

  @override
  String get settingsNetworkProxySaved => 'تم حفظ إعدادات البروكسي.';

  @override
  String get settingsNetworkEffectiveTitle => 'البروكسي الفعّال';

  @override
  String get settingsNetworkEffectiveDirect => 'مباشر (بلا بروكسي)';

  @override
  String settingsNetworkEffectiveProxy(String endpoint, String source) {
    return '$endpoint ($source)';
  }

  @override
  String get settingsNetworkTestButton => 'اختبار الاتصال';

  @override
  String get settingsNetworkTestRunning => 'جارٍ الاختبار...';

  @override
  String get settingsNetworkTestApi => 'Enjoy API';

  @override
  String get settingsNetworkTestYoutube => 'YouTube';

  @override
  String settingsNetworkTestOk(String label, int ms, String route) {
    return '$label: وصل في $ms مللي ثانية عبر $route';
  }

  @override
  String settingsNetworkTestFail(String label, String route, String error) {
    return '$label: فشل عبر $route ($error)';
  }

  @override
  String get playerDictationVoiceMode => 'الصوت';

  @override
  String get playerDictationTextMode => 'نص';

  @override
  String get playerDictationVoiceHint =>
      'استمع وأعد بالصوت. انقر تسجيل عند الجاهزية.';

  @override
  String get playerDictationVoiceHintHotkey =>
      'استمع وأعد بالصوت. انقر تسجيل أو اضغط R عند الجاهزية.';

  @override
  String get playerDictationTextPlaceholder => 'اكتب ما تسمعه...';

  @override
  String playerDictationWordCountProgress(int typed, int total) {
    return '$typed من نحو $total كلمة';
  }

  @override
  String get playerDictationCheckAnswer => 'تحقق من الإجابة';

  @override
  String get playerDictationCheckingVoice => 'جارٍ نسخ الكلام نصيًا...';

  @override
  String get playerDictationTryAgain => 'حاول مرة أخرى';

  @override
  String get playerDictationNextLine => 'السطر التالي';

  @override
  String get playerDictationRetryTranscription => 'إعادة محاولة النسخ';

  @override
  String get playerDictationLegendCorrect => 'صحيح';

  @override
  String get playerDictationLegendMissed => 'مفقود';

  @override
  String get playerDictationLegendExtra => 'إضافي';

  @override
  String playerDictationStatsCorrect(int count) {
    return '$count صحيح';
  }

  @override
  String playerDictationStatsMissed(int count) {
    return '$count مفقود';
  }

  @override
  String playerDictationStatsExtra(int count) {
    return '$count إضافي';
  }

  @override
  String playerDictationPreviousAttempts(int count) {
    return 'إملاءات سابقة ($count)';
  }

  @override
  String playerDictationAttemptAccuracy(int accuracy) {
    return 'دقة $accuracy%';
  }

  @override
  String get playerDictationRecordAgain => 'تسجيل مرة أخرى';

  @override
  String get playerDictationRecordRetelling => 'تسجيل الإعادة';

  @override
  String get playerDictationRecordRetellingHotkey => 'تسجيل الإعادة (R)';

  @override
  String get playerDictationHeaderListen => 'إملاء — استمع وأعد';

  @override
  String get playerDictationHeaderChecked => 'إملاء — تم التحقق';

  @override
  String get playerDictationNoSpeechDetected => 'لم يتم اكتشاف كلام';

  @override
  String get settingsAiProvidersCraftCloudNotice =>
      'Craft يعمل أصليًا على Enjoy Cloud (لا مفاتيح API مخصصة مطلوبة).';

  @override
  String craftEchoToday(int count) {
    return 'صدى اليوم ($count)';
  }

  @override
  String craftDailyEchoProgress(int current, int total) {
    return 'صدى يومي $current / $total';
  }

  @override
  String get craftDailyEchoNext => 'التالي';

  @override
  String get craftVariantNatural => 'طبيعي';

  @override
  String get craftVariantConcise => 'مختصر';

  @override
  String get craftVariantFormal => 'رسمي';

  @override
  String get craftUpgradeDiffLabel => 'مطوَّر من صياغتك';

  @override
  String craftChunkSaved(String phrase) {
    return 'حُفظ \"$phrase\" في المفردات';
  }

  @override
  String get craftChunkSaveHint => 'انقر للحفظ في المفردات';

  @override
  String get craftInputPlaceholder =>
      'اكتب أو اضغط مطولًا الميكروفون للتحدث...';

  @override
  String get craftLongTextHint => 'النص الطويل يُفتح مباشرة في Echo Player';

  @override
  String get craftEmptyTitle => 'حوّل الأفكار اليومية إلى كلام أصلي';

  @override
  String get craftEmptyChip1 => 'هذا الجدول يبدو ضيقًا جدًا، لنؤجّله يومين.';

  @override
  String get craftEmptyChip2 =>
      'شكرًا لبحثك في هذا بهذه السرعة — أقدّر ذلك حقًا.';

  @override
  String get craftEmptyChip3 => 'هل يمكننا شرب قهوة والتنسيق لمدة خمس دقائق؟';

  @override
  String get craftStreamingTranscribing => 'جارٍ نسخ الكلام نصيًا...';

  @override
  String get craftStreamingRewriting => 'جارٍ صياغة تعبيرات أصلية...';

  @override
  String get craftStreamingSynthesizing => 'جارٍ تركيب الصوت...';

  @override
  String get craftEntryDeletedUndo => 'تم حذف الإدخال';

  @override
  String get craftUndoAction => 'تراجع';

  @override
  String get craftEditSourceTitle => 'تحرير وإعادة صياغة';

  @override
  String get craftVoicePickerTitle => 'اختر الصوت';

  @override
  String get craftVoiceProLocked => 'متاح مع Enjoy Pro';

  @override
  String get craftMiniEchoTooltip => 'تدريب صدى مصغّر';

  @override
  String get craftTodayLabel => 'اليوم';

  @override
  String get craftYesterdayLabel => 'أمس';

  @override
  String get craftSendAction => 'إرسال';

  @override
  String get craftDeleteAction => 'حذف';

  @override
  String get craftIpaToggleTooltip => 'إظهار الرموز الصوتية';

  @override
  String get craftLanguageAndVoiceTitle => 'اللغة والصوت';

  @override
  String get craftHoldToTalk => 'اضغط مطولاً للتحدث';

  @override
  String get craftReleaseToSend => 'اترك للإرسال';

  @override
  String get craftSlideUpToCancel => 'اسحب للأعلى للإلغاء';

  @override
  String get craftReleaseToCancel => 'اترك للإلغاء';

  @override
  String get craftVoiceHoldHint => 'اضغط مطولاً للتحدث ثم اترك للإرسال';

  @override
  String get craftClickToSpeak => 'تحدث';

  @override
  String get craftOpenTextComposer => 'اكتب أو الصق نصاً';

  @override
  String get craftComposerTitle => 'اكتب فكرة';

  @override
  String get craftComposerShortHint =>
      'عبارة قصيرة · تُحفظ في Craft (طبيعي، مختصر، رسمي). النص الأطول ينتقل إلى المكتبة.';

  @override
  String get craftComposerExpand => 'توسيع';

  @override
  String craftNotesToggleLabel(int count) {
    return 'نقاط التعبير · $count';
  }

  @override
  String get craftSaveChunkAction => 'حفظ';

  @override
  String get craftChunkSavedAction => 'محفوظ';

  @override
  String get craftSaveAllChunksAction => 'حفظ كل العبارات';

  @override
  String get craftCopyExpressionAction => 'نسخ التعبير';

  @override
  String get craftMoreActionsTooltip => 'المزيد من الإجراءات';

  @override
  String get craftFullReportAction => 'التقرير الكامل';

  @override
  String get craftTapRecordHint => 'اضغط للترديد';

  @override
  String get craftRecordingLabel => 'جارٍ التسجيل…';

  @override
  String craftDayCountLabel(String day, int count) {
    return '$day · $count';
  }

  @override
  String get craftShortAccuracy => 'الدقة';

  @override
  String get craftShortCompleteness => 'الاكتمال';

  @override
  String get craftShortFluency => 'الطلاقة';

  @override
  String get craftShortProsody => 'الإيقاع';

  @override
  String get craftSaveToLibraryAction => 'حفظ في المكتبة';

  @override
  String get craftSaveToLibrarySuccess => 'تم الحفظ في المكتبة.';

  @override
  String get craftSaveToLibraryFailed => 'تعذّر حفظ الصوت في المكتبة.';

  @override
  String get craftDownloadAudioAction => 'تنزيل الصوت';

  @override
  String get craftDownloadAudioSuccess => 'تم تنزيل الصوت.';

  @override
  String get craftDownloadAudioFailed => 'تعذّر تنزيل الصوت.';

  @override
  String get settingsLanguageSyncDialogTitle =>
      'هل تريد تحديث إعداد اللغة المرتبط؟';

  @override
  String settingsLanguageSyncDisplayToNativeMessage(
    String displayLanguage,
    String nativeLanguage,
  ) {
    return 'يجب أن تتطابق لغة العرض مع لغتك الأم أو لغة تعلّمك. سيؤدي تغيير لغة العرض إلى $displayLanguage إلى تغيير لغتك الأم أيضًا إلى $nativeLanguage.';
  }

  @override
  String settingsLanguageSyncNativeToDisplayMessage(
    String nativeLanguage,
    String displayLanguage,
  ) {
    return 'يجب أن تتطابق لغة العرض مع لغتك الأم أو لغة تعلّمك. سيؤدي تغيير لغتك الأم إلى $nativeLanguage إلى تغيير لغة العرض أيضًا إلى $displayLanguage.';
  }

  @override
  String settingsLanguageSyncLearningToDisplayMessage(
    String learningLanguage,
    String displayLanguage,
  ) {
    return 'يجب أن تتطابق لغة العرض مع لغتك الأم أو لغة تعلّمك. سيؤدي تغيير لغة تعلّمك إلى $learningLanguage إلى تغيير لغة العرض أيضًا إلى $displayLanguage.';
  }

  @override
  String get settingsLanguageSyncConfirmAction => 'تأكيد';

  @override
  String subscriptionTierDailyCredits(String count) {
    return '$count رصيد/يوم';
  }

  @override
  String subscriptionTierDailyCreditsWithMultiplier(
    String count,
    String multiplier,
  ) {
    return '$count رصيد/يوم ($multiplier× مجاني)';
  }

  @override
  String subscriptionTierCatalogSelectedIntervalPlain(
    String amount,
    String unit,
  ) {
    return '$amount / $unit';
  }

  @override
  String get subscriptionManageBilling => 'إدارة الفوترة';

  @override
  String subscriptionManageInStore(String store) {
    return 'الإدارة في $store';
  }

  @override
  String get subscriptionStoreApple => 'App Store';

  @override
  String get subscriptionStoreGooglePlay => 'Google Play';

  @override
  String subscriptionStoreManagedMessage(String store) {
    return 'يُفوتر عبر $store. يمكنك إدارة اشتراكك أو تغييره أو إلغاؤه من $store.';
  }

  @override
  String subscriptionPurchaseCustomMonthsRangeHelper(int min, int max) {
    return 'أدخل بين $min و$max شهرًا';
  }

  @override
  String creditsPackageBonusBadge(String percent) {
    return '+$percent% إضافي';
  }

  @override
  String get subscriptionRestorePurchases => 'استعادة المشتريات';

  @override
  String get subscriptionRestorePurchasesSuccess => 'تمت استعادة المشتريات.';

  @override
  String get subscriptionRestorePurchasesEmpty =>
      'لم يتم العثور على مشتريات سابقة لاستعادتها.';

  @override
  String get subscriptionManageSubscription => 'إدارة الاشتراك';

  @override
  String get subscriptionPrivacyPolicy => 'سياسة الخصوصية';

  @override
  String get subscriptionTermsOfUse => 'شروط الاستخدام';

  @override
  String get subscriptionStoreAutoRenewDisclosure =>
      'يتجدد الاشتراك تلقائيًا ما لم يتم إلغاؤه قبل 24 ساعة على الأقل من نهاية الفترة الحالية. يمكنك الإدارة أو الإلغاء في أي وقت من إعدادات حساب المتجر.';

  @override
  String get subscriptionStoreConflictStripeActive =>
      'لديك اشتراك نشط بفوترة خارجية. يُرجى إدارته أو إلغاؤه قبل الاشتراك عبر المتجر.';

  @override
  String get subscriptionStorePurchaseSuccess => 'تم تحديث الاشتراك.';

  @override
  String creditsPackageStoreGranted(String credits) {
    return 'تمت إضافة $credits رصيد دائم.';
  }

  @override
  String get creditsPackageTierStarter => 'المبتدئ';

  @override
  String get creditsPackageTierStandard => 'القياسي';

  @override
  String get creditsPackageTierPro => 'الاحترافي';

  @override
  String get authDeleteAccount => 'حذف الحساب';

  @override
  String get authDeleteAccountHint => 'حذف حسابك وبياناتك السحابية نهائيًا';

  @override
  String get authDeleteAccountConfirmTitle => 'هل تريد حذف الحساب؟';

  @override
  String get authDeleteAccountConfirmMessage =>
      'سيتم حذف حسابك وبياناتك السحابية نهائيًا. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get authDeleteAccountAppleSubscriptionNote =>
      'لا يؤدي حذف حسابك إلى إلغاء اشتراك App Store تلقائيًا. يُرجى إلغاؤه من إعدادات حساب Apple لتجنب أي رسوم مستقبلية.';

  @override
  String get authDeleteAccountGooglePlaySubscriptionNote =>
      'لا يؤدي حذف حسابك إلى إلغاء اشتراك Google Play تلقائيًا. يُرجى إلغاؤه من إعدادات اشتراكات Google Play لتجنب أي رسوم مستقبلية.';

  @override
  String get authDeleteAccountManageAppleSubscription =>
      'إدارة اشتراكات App Store';

  @override
  String get authDeleteAccountManageGooglePlaySubscription =>
      'إدارة اشتراكات Google Play';

  @override
  String get authDeleteAccountConfirmAction => 'حذف نهائي';

  @override
  String get authDeleteAccountSuccess => 'تم حذف الحساب';

  @override
  String get authDeleteAccountFailed =>
      'تعذر حذف حسابك. يُرجى المحاولة مرة أخرى.';

  @override
  String get authDeleteAccountRateLimited =>
      'محاولات كثيرة جدًا. يُرجى المحاولة لاحقًا.';

  @override
  String get authDeleteAccountSessionExpired =>
      'انتهت صلاحية الجلسة. يُرجى تسجيل الدخول مرة أخرى.';

  @override
  String get authDeleteAccountSubscriptionLinkFailed =>
      'تعذر فتح إعدادات الاشتراكات.';

  @override
  String get subtitlesImportPreviewTitle => 'معاينة الترجمة ثنائية اللغة';

  @override
  String subtitlesImportPreviewMeta(String encoding, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أسطر',
      one: 'سطر واحد',
    );
    return '$encoding · $_temp0';
  }

  @override
  String get subtitlesImportSplitModeSplit => 'فصل إلى مسار التدريب والترجمة';

  @override
  String get subtitlesImportSplitModeSingle => 'الاحتفاظ كمسار واحد';

  @override
  String get subtitlesImportPrimaryLanguageLabel => 'لغة مسار التدريب';

  @override
  String get subtitlesImportSecondaryLanguageLabel => 'لغة مسار الترجمة';

  @override
  String get subtitlesImportSwapTracks => 'تبديل المسارين';

  @override
  String get subtitlesImportPreviewPrimaryLabel => 'التدريب';

  @override
  String get subtitlesImportPreviewTranslationLabel => 'الترجمة';

  @override
  String get subtitlesImportSameLanguageError =>
      'اختر لغتين مختلفتين لمسار التدريب ومسار الترجمة.';

  @override
  String get subtitlesImportPreviewHint =>
      'تُحفظ أسطر الترجمة في مسار منفصل حتى يتحقق التظليل والإملاء من مسار التدريب فقط.';

  @override
  String get asrPreflightTitle => 'إنشاء نص بالذكاء الاصطناعي؟';

  @override
  String asrPreflightBody(String eta, int credits) {
    return 'الوقت المقدر: $eta · الرصيد المقدر: $credits. يستخدم هذا رصيد التفريغ السحابي.';
  }

  @override
  String asrPreflightBodyLong(int minutes, String eta, int credits) {
    return 'قد يستغرق إنشاء نص لصوت مدته $minutes دقيقة عدة دقائق (حوالي $eta) ويستهلك قرابة $credits رصيد. هل تريد المتابعة؟';
  }

  @override
  String asrPreflightLocalSubtitlesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'تم العثور على $count مسارات ترجمة محلية واستيرادها بدلًا من التفريغ السحابي.',
      one:
          'تم العثور على مسار ترجمة محلي واحد واستيراده بدلًا من التفريغ السحابي.',
    );
    return '$_temp0';
  }

  @override
  String asrEtaSeconds(int seconds) {
    return '~$seconds ث';
  }

  @override
  String asrEtaMinutes(int minutes) {
    return '~$minutes د';
  }

  @override
  String get importFailureTitle => 'تعذّر إكمال الاستيراد';

  @override
  String get importFailureChooseSubtitle => 'اختيار ملف ترجمة';

  @override
  String get importFailureTrySample => 'جرّب مقطع العيّنة';

  @override
  String importBatchProgress(int current, int total) {
    return 'جارٍ استيراد $current من $total…';
  }

  @override
  String importBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم استيراد $count عناصر',
      one: 'تم استيراد عنصر واحد',
    );
    return '$_temp0';
  }

  @override
  String importBatchPartialFailure(int succeeded, int total, int failed) {
    return 'تم استيراد $succeeded من $total. فشل $failed.';
  }

  @override
  String get homeSampleLaunchFailed => 'تعذر فتح المقطع التجريبي.';

  @override
  String get homeEntrySampleTitle => 'تدرّب على المقطع التجريبي';

  @override
  String get homeEntrySampleHint =>
      'انطق أول جملة خلال أقل من 60 ثانية عبر 3 عبارات يومية مختارة.';

  @override
  String get homeEntryCraftTitle => 'عبّر مباشرة في Craft';

  @override
  String get homeEntryCraftHint =>
      'حوّل أي فكرة إلى إنجليزية طبيعية وتدرّب فوراً دون الحاجة إلى وسائط.';

  @override
  String get homeEntryOwnMediaTitle => 'استيراد فيديو أو صوت';

  @override
  String get homeEntryOwnMediaHint =>
      'اختر ملفاً محلياً أو رابط YouTube مع الترجمة لبدء التظليل الصوتي.';

  @override
  String get craftFromPlayerLabel => 'من المشغّل';

  @override
  String craftFromPlayerLine(int lineNumber) {
    return 'من المشغّل · السطر $lineNumber';
  }

  @override
  String get craftBackToPlayer => 'العودة إلى المشغّل';

  @override
  String get craftUseBorrowedLine => 'استخدام هذه الجملة';

  @override
  String get playerMoreCraftCurrentLine => 'تدرّب على هذا السطر في Craft';

  @override
  String get todayFiveOverline => '5 دقائق اليوم';

  @override
  String get todayFiveTitle => 'جلسة تحدث يومية قصيرة';

  @override
  String get todayFiveStartAction => 'ابدأ تمرين 5 دقائق';

  @override
  String todayFiveLineCount(int count) {
    return '$count جمل';
  }

  @override
  String todayFiveMixYesterday(int count) {
    return '$count من الأمس';
  }

  @override
  String todayFiveMixStruggle(int count) {
    return '$count للمراجعة';
  }

  @override
  String todayFiveMixFresh(int count) {
    return '$count جديدة';
  }

  @override
  String todayFiveMixSample(int count) {
    return '$count تجريبية';
  }

  @override
  String get todayFiveSampleFallbackHint =>
      'ابدأ بـ 3 عبارات يومية مختارة ريثما تنمو سجلاتك.';

  @override
  String todayFiveStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get todayFiveSlotYesterday => 'الأمس';

  @override
  String get todayFiveSlotStruggle => 'تحتاج مراجعة';

  @override
  String get todayFiveSlotFresh => 'جديدة';

  @override
  String get todayFiveSlotSample => 'مقطع تجريبي';

  @override
  String get todayFiveListenOnlyToggle => 'وضع الاستماع فقط';

  @override
  String get todayFiveListenOnlyHint =>
      'لا تستطيع التحدث الآن؟ استمع للجملة وحدّدها كمكتملة.';

  @override
  String get todayFiveSpeakingHint =>
      'انطق الجملة بصوت مسموع مرة أو مرتين ثم تابع.';

  @override
  String todayFivePreviousScore(int score) {
    return 'النتيجة السابقة: $score';
  }

  @override
  String get todayFiveOpenSample => 'فتح المقطع التجريبي';

  @override
  String get todayFiveOpenInCraft => 'فتح في Craft';

  @override
  String get todayFiveOpenInPlayer => 'فتح في المشغّل';

  @override
  String get todayFiveSkipAction => 'تخطي';

  @override
  String get todayFiveMarkDoneAction => 'تم · التالي';

  @override
  String get todayFiveMarkListenedAction => 'استمعت · التالي';

  @override
  String get todayFiveSummaryTitle => 'اكتملت جلسة اليوم';

  @override
  String todayFiveSummarySubtitle(String elapsed) {
    return 'انتهت خلال $elapsed. واصل غداً.';
  }

  @override
  String get todayFiveSummaryPracticed => 'نُطقت';

  @override
  String get todayFiveSummaryListened => 'استماع فقط';

  @override
  String get todayFiveSummarySkipped => 'متخطاة';

  @override
  String get todayFiveSummaryDoneAction => 'العودة للرئيسية';
}
