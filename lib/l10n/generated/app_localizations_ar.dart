// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get goToAlbum => 'الانتقال إلى الألبوم';

  @override
  String get goToArtist => 'الانتقال إلى الفنان';

  @override
  String get goToQueue => 'الانتقال إلى قائمة الانتظار';

  @override
  String get removeFromPlaylist => 'إزالة من قائمة التشغيل هذه';

  @override
  String get songRadio => 'تشغيل راديو الأغنية';

  @override
  String get songDetails => 'عرض تفاصيل ومواصفات الأغنية';

  @override
  String get addToFavorites => 'إضافة إلى المفضلة';

  @override
  String songAddedToQueue(String title) {
    return 'تمت إضافة \"$title\" إلى قائمة الانتظار';
  }

  @override
  String songPlayingNext(String title) {
    return 'التشغيل تاليًا: \"$title\"';
  }

  @override
  String get sleepTimerDurationMinutes => 'المدة (بالدقائق)';

  @override
  String get sleepTimerMinutesHint => 'مثال: 25';

  @override
  String get minuteAbbreviation => 'د';

  @override
  String get sleepTimerInvalidRange => 'أدخل قيمة من 1 إلى 720 دقيقة';

  @override
  String get moreOptions => 'خيارات';

  @override
  String get googleCast => 'Google Cast';

  @override
  String get autoplay => 'التشغيل التلقائي';

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مسار',
      many: '$count مسارًا',
      few: '$count مسارات',
      two: 'مساران',
      one: 'مسار واحد',
    );
    return '$_temp0';
  }

  @override
  String get decades => 'العقود';

  @override
  String get libraryManageTabs => 'التبويبات';

  @override
  String get libraryAtLeastOneTab => 'مطلوب تبويب واحد على الأقل';

  @override
  String libraryTabsReorder(int active, int total) {
    return '$active من $total تبويبات • اسحب لإعادة الترتيب';
  }

  @override
  String libraryTabsLongPress(int active, int total) {
    return '$active من $total تبويبات • اضغط مطولاً للتنظيم';
  }

  @override
  String libraryInactiveTabs(int count) {
    return 'غير مفعّلة ($count)';
  }

  @override
  String get whatsNew => 'الجديد';

  @override
  String get developer => 'المطوّر';

  @override
  String get showMore => 'عرض المزيد';

  @override
  String get showLess => 'عرض أقل';

  @override
  String get resetWaveformZoom => 'إعادة ضبط تكبير الموجة';

  @override
  String get dspLabel => 'DSP';

  @override
  String get queueTab => 'قائمة الانتظار';

  @override
  String get addTab => 'إضافة تبويب';

  @override
  String get twoPaneSelectItem => 'اختر عنصرًا لعرض التفاصيل';

  @override
  String get leAudioRequiresBle =>
      'تتطلب برامج ترميز LE Audio (LC3 / Opus) اتصال Bluetooth LE Audio.';

  @override
  String get castEntireQueue => 'بث قائمة الانتظار بأكملها';

  @override
  String get roomAveragingTitle => 'متوسط الغرفة بثلاث نقاط';

  @override
  String get roomAveragingSubtitle =>
      'يقيس الوسط و1 م يسارًا و1 م يمينًا لتصحيح دقيق';

  @override
  String get roomPositionCenter => 'الوسط';

  @override
  String get roomPositionLeft => 'يسار';

  @override
  String get roomPositionRight => 'يمين';

  @override
  String get correctionCurveRange => 'منحنى التصحيح (20 Hz – 20 kHz)';

  @override
  String get offsetMinus50Ms => '-50 ms';

  @override
  String get offsetPlus50Ms => '+50 ms';

  @override
  String get freq20Hz => '20 Hz';

  @override
  String get freq100Hz => '100 Hz';

  @override
  String get freq1kHz => '1 kHz';

  @override
  String get freq10kHz => '10 kHz';

  @override
  String get freq20kHz => '20 kHz';

  @override
  String songRemovedFromPlaylist(String title, String playlist) {
    return 'تمت إزالة $title من $playlist';
  }

  @override
  String playlistDeleted(String name) {
    return 'تم حذف $name';
  }

  @override
  String get voiceSearch => 'البحث الصوتي';

  @override
  String get voiceSearchUnavailable => 'البحث الصوتي غير متاح';

  @override
  String get searchLocalOnlineHint =>
      'ابحث في الموسيقى المحلية وعبر الإنترنت...';

  @override
  String noLocalSongsMatch(String query) {
    return 'لا توجد أغانٍ محلية تطابق \"$query\"';
  }

  @override
  String noOnlineSongsMatch(String query) {
    return 'لا توجد أغانٍ عبر الإنترنت تطابق \"$query\"';
  }

  @override
  String get professionalMode => 'الوضع الاحترافي';

  @override
  String get professionalModeUnlocked =>
      'تم فتح DSP المتقدم والبث بت مثالي وعناصر التحكم الصوتية الاحترافية.';

  @override
  String get quickDspControls => 'عناصر تحكم DSP السريعة';

  @override
  String get eqEngineTitle => 'محرك المعادل';

  @override
  String get eqEngineSubtitle => 'تصفية بارامترية biquad مباشرة';

  @override
  String get eqAutoPreamp => 'مضخم تلقائي';

  @override
  String get truePeakLimiterTitle => 'محدد الذروة الحقيقية';

  @override
  String get truePeakLimiterSubtitle => 'بدون قص بين العينات';

  @override
  String get viperDdcTitle => 'تصحيح سماعات ViPER-DDC';

  @override
  String get settingsSectionSoundPlayback => 'الصوت والتشغيل';

  @override
  String get settingsSectionAppearanceGestures => 'المظهر والإيماءات';

  @override
  String get settingsSectionSystemPrivacy => 'النظام والخصوصية';

  @override
  String get whatChanges => 'ما الذي يتغير؟';

  @override
  String get expEqTitle => 'المعادل و DSP';

  @override
  String get expEqPro => 'معادل بارامتري بـ10 نطاقات وعامل Q وتصحيح الغرفة';

  @override
  String get expEqNormal => 'إعدادات صوت ذكية مختارة';

  @override
  String get expUsbTitle => 'DAC USB والإخراج';

  @override
  String get expUsbPro => 'قفل عتاد بت مثالي وبث DSD DoP';

  @override
  String get expUsbNormal => 'AudioTrack النظام (32-bit float)';

  @override
  String get expCrossfadeTitle => 'التشغيل والتلاشي المتقاطع';

  @override
  String get expCrossfadePro => 'منحنى 0-12 ثانية دقيق ومعايرة زمن الاستجابة';

  @override
  String get expCrossfadeNormal => 'تلاشٍ متقاطع سلس قياسي 3 ثوانٍ';

  @override
  String get expGainTitle => 'الربح والجهارة';

  @override
  String get expGainPro => 'معايرة ReplayGain بالديسيبل ومضخم أولي يدوي';

  @override
  String get expGainNormal => 'موازنة تلقائية للجهارة المدركة';

  @override
  String get expVisualizersTitle => 'المؤثرات المرئية';

  @override
  String get expVisualizersPro => 'مشغّل إعدادات Milkdrop و JSON مخصص';

  @override
  String get expVisualizersNormal => 'أنماط Classic Wave و Radial Frequency';

  @override
  String queueReorderSemantics(String title, int index, int count) {
    return 'إعادة ترتيب $title. الموضع $index من $count';
  }

  @override
  String songByArtist(String title, String artist) {
    return '$title بواسطة $artist';
  }

  @override
  String get customDurationMinutes => 'مدة مخصصة (بالدقائق).';

  @override
  String get partialBatchDetected => 'تم اكتشاف دفعة جزئية';

  @override
  String get somethingWentWrong => 'حدث خطأ ما';

  @override
  String get errorBoundarySubtitle =>
      'حدث خطأ غير متوقع أثناء عرض هذا المحتوى.';

  @override
  String get saveSearch => 'حفظ البحث';

  @override
  String get savedSearches => 'عمليات البحث المحفوظة';

  @override
  String get appTitle => 'بولسر للموسيقى';

  @override
  String get appTagline => 'صوت نقي بدون اتصال';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navLibrary => 'المكتبة';

  @override
  String get navSearch => 'بحث';

  @override
  String get navPlaylists => 'قوائم التشغيل';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get navYtmSearch => 'بحث عبر الإنترنت';

  @override
  String get goodMorning => 'صباح الخير';

  @override
  String get goodAfternoon => 'مساء الخير';

  @override
  String get goodEvening => 'مساء الخير';

  @override
  String get recentlyPlayed => 'تم تشغيله مؤخرًا';

  @override
  String get recentlyAdded => 'المضاف حديثًا';

  @override
  String get favorites => 'المفضلة';

  @override
  String get dailyDrive => 'موسيقى يومية';

  @override
  String get focusFlow => 'تدفق التركيز';

  @override
  String get mostPlayed => 'الأكثر تشغيلًا';

  @override
  String get quickMix => 'مزيج سريع';

  @override
  String get history => 'السجل';

  @override
  String get stats => 'الإحصائيات';

  @override
  String get songs => 'الأغاني';

  @override
  String get albums => 'الألبومات';

  @override
  String get artists => 'الفنانون';

  @override
  String get playlists => 'قوائم التشغيل';

  @override
  String get genres => 'الأنواع الموسيقية';

  @override
  String get folders => 'المجلدات';

  @override
  String get years => 'السنوات';

  @override
  String get search => 'بحث';

  @override
  String get searchPlaceholder => 'ابحث عن الأغاني، الفنانين، الألبومات...';

  @override
  String get searchOnline => 'ابحث في يوتيوب ميوزك...';

  @override
  String get recentSearches => 'عمليات البحث الأخيرة';

  @override
  String get clearSearchHistory => 'مسح السجل';

  @override
  String get clearSearchQuery => 'مسح البحث';

  @override
  String get noResultsFound => 'لم يتم العثور على موسيقى';

  @override
  String get noResultsSubtitle => 'جرب كلمة بحث أخرى أو تحقق من الإملاء';

  @override
  String get nowPlaying => 'قيد التشغيل الآن';

  @override
  String get queue => 'التالي في القائمة';

  @override
  String get clearQueue => 'مسح قائمة الانتظار';

  @override
  String get saveQueueAsPlaylist => 'حفظ القائمة كقائمة تشغيل';

  @override
  String get playingFrom => 'تشغيل من';

  @override
  String get lyrics => 'كلمات الأغاني';

  @override
  String get syncedLyrics => 'كلمات متزامنة';

  @override
  String get plainLyrics => 'كلمات نصية';

  @override
  String get fetchingLyrics => 'جاري البحث عن الكلمات...';

  @override
  String get noLyricsFound => 'لا توجد كلمات متاحة لهذا المسار';

  @override
  String get equalizer => 'معادل الصوت';

  @override
  String get equalizerSubtitle =>
      'معادل ١٠ نطاقات، تعزيز الجهير، إعدادات مسبقة';

  @override
  String get sleepTimer => 'مؤقت النوم';

  @override
  String get sleepTimerSubtitle => 'إيقاف تلقائي مع تلاشٍ صوتي سلس';

  @override
  String get audioQuality => 'جودة الصوت';

  @override
  String get speedAndPitch => 'السرعة والنغمة';

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get next => 'التالي';

  @override
  String get previous => 'السابق';

  @override
  String get shuffle => 'خلط عشوائي';

  @override
  String get repeat => 'تكرار';

  @override
  String get repeatOff => 'إيقاف التكرار';

  @override
  String get repeatAll => 'تكرار الكل';

  @override
  String get repeatOne => 'تكرار أغنية واحدة';

  @override
  String get share => 'مشاركة';

  @override
  String get tagEditor => 'تعديل بيانات الصوت';

  @override
  String get setRingtone => 'تعيين كنغمة رنين';

  @override
  String get ringtoneSetSuccess => 'تم تعيين نغمة الرنين بنجاح';

  @override
  String get delete => 'حذف';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get close => 'إغلاق';

  @override
  String get done => 'تم';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get edit => 'تعديل';

  @override
  String get confirm => 'تأكيد';

  @override
  String get reset => 'إعادة تعيين';

  @override
  String get apply => 'تطبيق';

  @override
  String get increase => 'زيادة';

  @override
  String get decrease => 'تقليل';

  @override
  String get quranSurahIndex => 'فهرس السور';

  @override
  String get quranReadingOnly => 'قراءة فقط';

  @override
  String get quranBookmarkFailed =>
      'تعذّر تحديث العلامة المرجعية للقرآن. حاول مرة أخرى.';

  @override
  String get quranTextUnavailable =>
      'نص هذه السورة غير مضمّن بعد. يظل تشغيل الصوت متاحًا.';

  @override
  String get quranShowText => 'إظهار النص';

  @override
  String get quranBlindRecall => 'وضع اختبار الحفظ';

  @override
  String get quranTapToReveal => 'اضغط لإظهار الآية';

  @override
  String get quranRepeatMode => 'تكرار الآيات';

  @override
  String get karaokePitchGuideHighway => 'مسار النغمة الإرشادي';

  @override
  String get playlistImportSpotify => 'استيراد قائمة Spotify';

  @override
  String get marqueePause => 'إيقاف تحريك العنوان';

  @override
  String get marqueeResume => 'استئناف تحريك العنوان';

  @override
  String settingsMinDurationFilter(int seconds) {
    return 'الحد الأدنى $seconds ثانية';
  }

  @override
  String get settingsProxyOnStatus => 'الوكيل مفعّل';

  @override
  String get settingsProxyOffStatus => 'الوكيل معطّل';

  @override
  String get downloadAction => 'تنزيل';

  @override
  String get sheetDragHandle => 'مقبض سحب الورقة';

  @override
  String get sheetDragDownToDismiss => 'اسحب لأسفل للإغلاق';

  @override
  String get vinylDisc => 'قرص فينيل';

  @override
  String get swipeAgainOrTapToConfirm => 'اسحب مرة أخرى أو اضغط للتأكيد';

  @override
  String get settingsUiSoundEffects => 'مؤثرات صوتية للواجهة';

  @override
  String get settingsUiSoundEffectsSubtitle =>
      'تشغيل ردود صوتية خفيفة عند التفاعل';

  @override
  String get lyricsTranslate => 'ترجمة الكلمات';

  @override
  String get lyricsRomanize => 'كتابة الكلمات بالحروف اللاتينية';

  @override
  String get lyricsOriginal => 'الكلمات الأصلية';

  @override
  String get lyricsShareCard => 'مشاركة بطاقة الكلمات';

  @override
  String get noSongsFound => 'لم يتم العثور على أغانٍ';

  @override
  String get noSongsSubtitle =>
      'افحص وحدة التخزين للعثور على الملفات الصوتية دون اتصال.';

  @override
  String get rescanLibrary => 'إعادة فحص مكتبة الوسائط';

  @override
  String get rescanSubtitle => 'فحص وحدة التخزين بحثاً عن ملفات الموسيقى';

  @override
  String get scanning => 'جاري فحص الملفات الصوتية...';

  @override
  String get scanCompleted => 'اكتمل الفحص';

  @override
  String get permissionRequired => 'الإذن مطلوب';

  @override
  String get audioAccessRequired =>
      'يتطلب الوصول إلى الملفات الصوتية لعرض مكتبة الموسيقى الخاصة بك.';

  @override
  String get grantAccess => 'منح الإذن';

  @override
  String get openSettings => 'فتح الإعدادات';

  @override
  String get privacyGuarantee => '١٠٠٪ بدون اتصال • بدون تتبع • تخزين محلي';

  @override
  String get onboardingTitle => 'خصوصية وبدون اتصال';

  @override
  String get onboardingSubtitle =>
      'موسيقاك لا تغادر جهازك أبدًا. بدون إعلانات، بدون تتبع، وبدون حسابات.';

  @override
  String get createPlaylist => 'قائمة تشغيل جديدة';

  @override
  String get createSmartPlaylist => 'قائمة تشغيل ذكية جديدة';

  @override
  String get smartPlaylists => 'قوائم التشغيل الذكية';

  @override
  String get editPlaylist => 'تعديل قائمة التشغيل';

  @override
  String get deletePlaylist => 'حذف قائمة التشغيل';

  @override
  String get deletePlaylistPrompt =>
      'هل أنت متأكد من رغبتك في حذف قائمة التشغيل هذه؟';

  @override
  String get emptyPlaylists => 'لم يتم إنشاء قوائم تشغيل بعد';

  @override
  String get emptyPlaylistsSubtitle =>
      'أنشئ قوائم تشغيل مخصصة أو ذكية لتنظيم مساراتك';

  @override
  String get playlistName => 'اسم قائمة التشغيل';

  @override
  String get enterPlaylistName => 'أدخل اسم قائمة التشغيل';

  @override
  String get addToPlaylist => 'إضافة إلى قائمة تشغيل';

  @override
  String get addedToPlaylist => 'تمت الإضافة إلى قائمة التشغيل';

  @override
  String get removedFromPlaylist => 'تمت الإزالة من قائمة التشغيل';

  @override
  String get smartRules => 'القواعد';

  @override
  String get matchAllRules => 'مطابقة جميع القواعد';

  @override
  String get matchAnyRule => 'مطابقة أي قاعدة';

  @override
  String get addRule => 'إضافة قاعدة';

  @override
  String get ruleGenre => 'النوع';

  @override
  String get ruleYear => 'السنة';

  @override
  String get rulePlayCount => 'عدد مرات التشغيل';

  @override
  String get ruleDuration => 'المدة';

  @override
  String get ruleRating => 'التقييم';

  @override
  String get trackNumber => 'المسار';

  @override
  String get discNumber => 'القرص';

  @override
  String get year => 'السنة';

  @override
  String get genre => 'النوع';

  @override
  String get artist => 'الفنان';

  @override
  String get albumArtist => 'فنان الألبوم';

  @override
  String get album => 'الألبوم';

  @override
  String get songTitle => 'العنوان';

  @override
  String get chooseArtwork => 'اختيار الغلاف';

  @override
  String get removeArtwork => 'إزالة الغلاف';

  @override
  String get tagsSavedSuccess => 'تم تحديث البيانات بنجاح';

  @override
  String get tagsSaveError => 'فشل تحديث البيانات';

  @override
  String get fileInfo => 'معلومات الملف';

  @override
  String get filePath => 'مسار الملف';

  @override
  String get format => 'الصيغة';

  @override
  String get bitrate => 'معدل البت';

  @override
  String get sampleRate => 'معدل العينة';

  @override
  String get fileSize => 'الحجم';

  @override
  String get settings => 'الإعدادات';

  @override
  String get appearance => 'المظهر والسمة';

  @override
  String get language => 'اللغة';

  @override
  String get appLanguage => 'لغة التطبيق';

  @override
  String get systemDefault => 'الافتراضي للنظام';

  @override
  String get english => 'English';

  @override
  String get arabic => 'العربية';

  @override
  String get spanish => 'Español';

  @override
  String get theme => 'السمة';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeAmoled => 'أسود نقي (AMOLED)';

  @override
  String get themeSystem => 'الافتراضي للنظام';

  @override
  String get colorPalette => 'مصدر اللون المميز';

  @override
  String get paletteMonet => 'خلفية النظام (Material You)';

  @override
  String get paletteArtwork => 'لون غلاف الألبوم';

  @override
  String get paletteCustom => 'لون مخصص';

  @override
  String get customAccentColor => 'اللون المخصص';

  @override
  String get playerTheme => 'نمط المشغل';

  @override
  String get visualizerStyle => 'المؤثرات البصرية للصوت';

  @override
  String get visualizerBar => 'أعمدة التردد';

  @override
  String get visualizerWave => 'موجة ناعمة';

  @override
  String get visualizerCircle => 'نبض دائري';

  @override
  String get visualizerParticles => 'جزيئات متحركة';

  @override
  String get audioSettings => 'الصوت والتشغيل';

  @override
  String get gaplessPlayback => 'تشغيل بلا فواصل';

  @override
  String get gaplessSubtitle => 'صوت مستمر بدون صمت بين الأغاني';

  @override
  String get crossfade => 'مدة التلاشي التدريجي';

  @override
  String get resumeAfterInterruption => 'استئناف بعد الانقطاع';

  @override
  String get resumeAfterInterruptionSubtitle =>
      'الاستئناف بعد المكالمات والإشعارات';

  @override
  String get waveformSeekBar => 'شريط الموجة الصوتية';

  @override
  String get waveformSeekBarSubtitle => 'عرض الموجة الصوتية داخل مشغل الموسيقى';

  @override
  String get replayGain => 'موازنة مستوى الصوت (ReplayGain)';

  @override
  String get replayGainTrack => 'موازنة المسار';

  @override
  String get replayGainAlbum => 'موازنة الألبوم';

  @override
  String get replayGainOff => 'معطل';

  @override
  String get preampWithRg => 'التضخيم مع ReplayGain';

  @override
  String get preampWithoutRg => 'التضخيم بدون ReplayGain';

  @override
  String get librarySettings => 'المكتبة والتخزين';

  @override
  String get minDuration => 'الحد الأدنى لمدة المسار';

  @override
  String get minDurationSubtitle => 'إخفاء المقاطع الأقصر من';

  @override
  String get autoHideSystemMedia => 'إخفاء نغمات وإشعارات النظام تلقائيًا';

  @override
  String get autoHideSystemMediaSubtitle =>
      'تصفية الملفات الصوتية غير الموسيقية';

  @override
  String get hiddenFolders => 'المجلدات المستبعدة';

  @override
  String get hiddenFoldersSubtitle =>
      'إدارة المجلدات الموسيقية المستبعدة والمخفية';

  @override
  String get networkAndProxy => 'الشبكة والبروكسي';

  @override
  String get proxySettings => 'إعدادات البروكسي';

  @override
  String get enableProxy => 'تفعيل البروكسي';

  @override
  String get proxyType => 'نوع البروكسي';

  @override
  String get proxyHost => 'المضيف';

  @override
  String get proxyPort => 'المنفذ';

  @override
  String get proxyUsername => 'اسم المستخدم (اختياري)';

  @override
  String get proxyPassword => 'كلمة المرور (اختياري)';

  @override
  String get proxyBypass => 'تخطي المضيفين';

  @override
  String get testProxy => 'اختبار اتصال البروكسي';

  @override
  String get proxySuccess => 'نجح اتصال البروكسي';

  @override
  String get proxyFailed => 'فشل اتصال البروكسي';

  @override
  String get extractorBackend => 'محرك الاستخراج والخادم';

  @override
  String get backendUrl => 'رابط خادم الاستخراج';

  @override
  String get backendToken => 'رمز API للخادم';

  @override
  String get testBackend => 'اختبار اتصال الخادم';

  @override
  String get backendSuccess => 'تم الاتصال بالخادم بنجاح';

  @override
  String get backendFailed => 'فشل الاتصال بالخادم';

  @override
  String get engineAuto => 'تحديد تلقائي';

  @override
  String get engineRemote => 'خادم Yt-dlp بعيد';

  @override
  String get engineOnDevice => 'استخراج محلي على الجهاز';

  @override
  String get cloudSync => 'المزامنة السحابية والنسخ الاحتياطي';

  @override
  String get cloudSyncSubtitle =>
      'مزامنة المفضلة وقوائم التشغيل والإعدادات بين أجهزتك';

  @override
  String get signInWithGoogle => 'تسجيل الدخول عبر Google';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get signedInAs => 'مسجل الدخول باسم';

  @override
  String get syncNow => 'مزامنة الآن';

  @override
  String get lastSynced => 'آخر مزامنة';

  @override
  String get neverSynced => 'لم تتم المزامنة من قبل';

  @override
  String get backupToCloud => 'نسخ احتياطي للسحابة';

  @override
  String get restoreFromCloud => 'استعادة من السحابة';

  @override
  String get exportBackupJson => 'تصدير ملف النسخ الاحتياطي (JSON)';

  @override
  String get importBackupJson => 'استيراد ملف النسخ الاحتياطي (JSON)';

  @override
  String get backupCreated => 'تم إنشاء النسخة الاحتياطية بنجاح';

  @override
  String get backupRestored => 'تمت استعادة النسخة الاحتياطية بنجاح';

  @override
  String get batteryOptimization => 'تحسين استخدام البطارية';

  @override
  String get batteryOptimizationSubtitle =>
      'السماح بالتشغيل في الخلفية دون قيود النظام';

  @override
  String get batteryOptimizationPrompt =>
      'عطّل قيود البطارية للتشغيل بدون انقطاع';

  @override
  String get requestWhitelist => 'إلغاء القيود';

  @override
  String get about => 'حول بولسر';

  @override
  String get aboutSubtitle => 'مشغل موسيقى متميز دون اتصال';

  @override
  String get version => 'الإصدار';

  @override
  String get sourceCode => 'تراخيص المصدر المفتوح';

  @override
  String get sortBy => 'ترتيب حسب';

  @override
  String get sortTitle => 'العنوان';

  @override
  String get sortArtist => 'الفنان';

  @override
  String get sortAlbum => 'الألبوم';

  @override
  String get sortDuration => 'المدة';

  @override
  String get sortDateAdded => 'تاريخ الإضافة';

  @override
  String get sortYear => 'السنة';

  @override
  String get sortTrackCount => 'عدد المسارات';

  @override
  String get sortAscending => 'تصاعدي';

  @override
  String get sortDescending => 'تنازلي';

  @override
  String get playAll => 'تشغيل الكل';

  @override
  String get shuffleAll => 'خلط الكل';

  @override
  String tracksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مسار',
      many: '$count مسارًا',
      few: '$count مسارات',
      two: 'مساران',
      one: 'مسار واحد',
      zero: '٠ مسار',
    );
    return '$_temp0';
  }

  @override
  String albumsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ألبوم',
      many: '$count ألبومًا',
      few: '$count ألبومات',
      two: 'ألبومان',
      one: 'ألبوم واحد',
      zero: '٠ ألبوم',
    );
    return '$_temp0';
  }

  @override
  String durationFormat(int minutes, int seconds) {
    return '$minutes د $seconds ث';
  }

  @override
  String scanResult(int count) {
    return 'تم العثور على $count أغنية';
  }

  @override
  String get deleteSongConfirmation =>
      'هل أنت متأكد من رغبتك في حذف هذه الأغنية نهائيًا من جهازك؟';

  @override
  String deleteMultipleConfirmation(int count) {
    return 'هل أنت متأكد من رغبتك في حذف $count أغنية نهائيًا من جهازك؟';
  }

  @override
  String get songDeleted => 'تم حذف الأغنية';

  @override
  String get songsDeleted => 'تم حذف الأغاني';

  @override
  String get unknownSong => 'مسار غير معروف';

  @override
  String get unknownArtist => 'فنان غير معروف';

  @override
  String get unknownAlbum => 'ألبوم غير معروف';

  @override
  String get unknownGenre => 'نوع غير معروف';

  @override
  String get localMusic => 'الموسيقى المحلية';

  @override
  String get onlineStream => 'البث المباشر';

  @override
  String get likedTracks => 'المقاطع المفضلة';

  @override
  String get autoMix => 'مزيج تلقائي';

  @override
  String get topPlayedTracks => 'الأكثر استماعًا';

  @override
  String get audioAndPlayback => 'الصوت والتشغيل';

  @override
  String get playback => 'التشغيل';

  @override
  String get audioAndSound => 'الصوت والصوتيات';

  @override
  String get equalizerAndSoundEffects => 'معادل الصوت والتأثيرات';

  @override
  String get themeAndAppearance => 'المظهر والسمة';

  @override
  String get accentColor => 'اللون المميز';

  @override
  String get nowPlayingTheme => 'نمط شاشة التشغيل';

  @override
  String get buttonStyleTitle => 'نمط الأزرار والشرائح';

  @override
  String get buttonStyleSubtitle =>
      'اختر النمط البصري للأزرار وشرائح التصفية في التطبيق';

  @override
  String get buttonStyleRectangular => 'مستطيل زجاجي (Apple Music)';

  @override
  String get buttonStyleRectangularSubtitle =>
      'زجاج مصنفر أنيق بحواف مستطيلة ناعمة مطابقة للشارة تحت شريط التقدم';

  @override
  String get buttonStyleCapsule => 'كبسولة زجاجية';

  @override
  String get buttonStyleCapsuleSubtitle =>
      'كبسولات زجاجية شفافة مستوحاة من نمط الشارة تحت شريط التقدم';

  @override
  String get buttonStyleClassic => 'تقليدي';

  @override
  String get buttonStyleClassicSubtitle =>
      'تصميم Pulsr التقليدي بألوان التمييز والحدود';

  @override
  String get colorSource => 'مصدر الألوان';

  @override
  String get gestures => 'الإيماءات';

  @override
  String get miniPlayerSwipeLeft => 'سحب المشغل الصغير لليسار';

  @override
  String get miniPlayerSwipeRight => 'سحب المشغل الصغير لليمين';

  @override
  String get seekLabel => 'بحث';

  @override
  String get homeOfflineNotice =>
      'وضع عدم الاتصال — البث عبر الإنترنت معطّل في الإعدادات.';

  @override
  String get homePermissionNeeded => 'الإذن مطلوب';

  @override
  String get homePermissionSubtitle =>
      'امنح إذن الصوت أو التخزين حتى يتمكن Pulsr من فهرسة مجموعتك الموسيقية المحلية وتشغيلها بجودة مثالية.';

  @override
  String get homeGrantPermission => 'منح الإذن';

  @override
  String get homeScanningLabel => 'جارٍ الفحص...';

  @override
  String homeScanProgress(int percent) {
    return 'تمت فهرسة $percent% • جارٍ إنشاء كتالوج الموسيقى المحلي';
  }

  @override
  String get homeScanningStorageSubtitle =>
      'جارٍ البحث عن ملفات الصوت في مجلدات الجهاز...';

  @override
  String get jumpToCategory => 'الانتقال إلى الفئة';

  @override
  String get sidebarBrowse => 'تصفح';

  @override
  String get sidebarCollection => 'المجموعة';

  @override
  String get sidebarPanel => 'اللوحة';

  @override
  String get sidebarSidePanel => 'اللوحة الجانبية';

  @override
  String get sidebarExpand => 'توسيع الشريط الجانبي';

  @override
  String get sidebarCollapse => 'طي الشريط الجانبي';

  @override
  String get exportFormatWinampLabel => 'Winamp / Poweramp';

  @override
  String get exportFormatWmpLabel => 'Windows Media Player';

  @override
  String get libraryGridView => 'عرض شبكي';

  @override
  String get libraryListView => 'عرض القائمة';

  @override
  String get pressBackAgainToExit => 'اضغط رجوع مرة أخرى للخروج';

  @override
  String get refresh => 'تحديث';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get learnMore => 'معرفة المزيد';

  @override
  String get zoomIn => 'تكبير';

  @override
  String get zoomOut => 'تصغير';

  @override
  String get authUseCodeSignIn => 'هل تواجه مشكلة؟ استخدم تسجيل الدخول بالرمز';

  @override
  String get castAndroidOnly =>
      'البث (Cast) متاح على Android فقط في هذا الإصدار.';

  @override
  String get castDirectDeviceMode =>
      'وضع الجهاز المباشر: يبث المقطع الحالي. تتطلب القائمة ومستوى الصوت عن بُعد Cast SDK.';

  @override
  String get playbackPresetsTitle => 'إعدادات التشغيل';

  @override
  String get playbackPresetsSubtitle =>
      'ضبط بلمسة واحدة للجودة أو التوازن أو توفير البيانات';

  @override
  String get playbackPresetMaxQuality => 'أعلى جودة';

  @override
  String get playbackPresetSmooth => 'سلس';

  @override
  String get playbackPresetDataSaver => 'موفّر البيانات';

  @override
  String get nowPlayingDoubleTap => 'النقر المزدوج في المشغل';

  @override
  String get artworkSwipe => 'سحب صورة الألبوم';

  @override
  String get libraryAndScanning => 'المكتبة والفحص';

  @override
  String get hiddenAndExcludedFolders => 'المجلدات المخفية والمستبعدة';

  @override
  String get shortAudioFilter => 'تصفية المقاطع الصوتية القصيرة';

  @override
  String get filterShortAudio => 'تصفية الصوت القصير';

  @override
  String excludeTracksUnder(int seconds) {
    return 'استبعاد المقاطع الأقل من $seconds ثانية (لتصفية الملاحظات الصوتية):';
  }

  @override
  String ignoreFilesUnder(int seconds) {
    return 'تجاهل الملفات الأقل من $seconds ثانية';
  }

  @override
  String get youtubeMusicAndOnline => 'يوتيوب ميوزك وعبر الإنترنت';

  @override
  String get connectYtmAccount => 'ربط حساب يوتيوب ميوزك';

  @override
  String get connectYtmSubtitle =>
      'سجّل الدخول للمزامنة التلقائية لمكتبة أغانيك المفضلة';

  @override
  String get ytmConnected => 'تم ربط يوتيوب ميوزك';

  @override
  String get openYtmWeb => 'فتح موقع يوتيوب ميوزك';

  @override
  String get openYtmWebSubtitle => 'تصفح المشغل وقوائم الأغاني والتريندات';

  @override
  String get offlineOnlyMode => 'وضع عدم الاتصال فقط';

  @override
  String get offlineOnlySubtitle => 'تعطيل ميزات الإنترنت والبث والبحث';

  @override
  String get wifiOnlyMode => 'وضع الواي فاي فقط';

  @override
  String get wifiOnlySubtitle => 'البث والتحميل عبر شبكة Wi-Fi فقط';

  @override
  String get searchYtm => 'بحث في يوتيوب ميوزك';

  @override
  String get searchYtmSubtitle => 'بحث واستماع وتحميل الأغاني';

  @override
  String get streamingQuality => 'جودة البث';

  @override
  String get downloadQuality => 'جودة التحميل';

  @override
  String get extractionEngine => 'محرك الاستخراج';

  @override
  String get ytdlpConfig => 'إعدادات خادم yt-dlp';

  @override
  String get storageAndCache => 'التخزين والذاكرة المؤقتة';

  @override
  String get privacyAndData => 'الخصوصية والبيانات';

  @override
  String get privacyGuaranteeSubtitle =>
      '١٠٠٪ بدون اتصال. بدون تتبع، وبدون تليميتري.';

  @override
  String get aboutAppSubtitle => 'الإصدار 1.0.0 • صوت نقي بدون اتصال';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get lastSyncedJustNow => 'آخر مزامنة: الآن';

  @override
  String lastSyncedMinutesAgo(int minutes) {
    return 'آخر مزامنة: منذ $minutes دقيقة';
  }

  @override
  String lastSyncedHoursAgo(int hours) {
    return 'آخر مزامنة: منذ $hours ساعة';
  }

  @override
  String get connectedReadyToSync => 'متصل • جاهز للمزامنة';

  @override
  String get downloaded => 'تم تنزيلها';

  @override
  String get exploreOnlineMusic => 'استكشف الموسيقى عبر الإنترنت';

  @override
  String get noDownloadsYet => 'لا توجد تنزيلات بعد';

  @override
  String get noDownloadsYetSubtitle =>
      'قم بتنزيل أغانيك المفضلة من يوتيوب ميوزك للاستماع دون اتصال في أي مكان.';

  @override
  String get offlineDownloads => 'التنزيلات دون اتصال';

  @override
  String get local => 'محلي';

  @override
  String get online => 'عبر الإنترنت';

  @override
  String get syncYouTubeMusic => 'مزامنة يوتيوب ميوزك';

  @override
  String get importByPlaylistLink => 'استيراد برابط قائمة تشغيل';

  @override
  String get noLocalFavorites => 'لا توجد مفضلات محلية';

  @override
  String get noLocalFavoritesSubtitle =>
      'اضغط على أيقونة القلب على أي مقطع محلي لإضافته هنا.';

  @override
  String get noOnlineFavorites => 'لا توجد مفضلات عبر الإنترنت';

  @override
  String get scanStorage => 'فحص وحدة التخزين';

  @override
  String get noFoldersFound => 'لم يتم العثور على مجلدات';

  @override
  String get noFoldersSubtitle =>
      'افحص وحدة التخزين لاكتشاف مجلدات الموسيقى وتنظيمها حسب المسار.';

  @override
  String get playNext => 'تشغيل التالي';

  @override
  String get favorite => 'تفضيل';

  @override
  String get all => 'الكل';

  @override
  String get importM3u => 'استيراد M3U';

  @override
  String get syncOnlineLibrary => 'مزامنة المكتبة عبر الإنترنت';

  @override
  String get addPlaylistUrl => 'إضافة رابط قائمة تشغيل';

  @override
  String get addYouTubePlaylist => 'إضافة قائمة تشغيل من يوتيوب';

  @override
  String get playlistImported => 'تم استيراد قائمة التشغيل';

  @override
  String tracksMatched(int matched, int total) {
    return 'تمت مطابقة $matched من أصل $total مسار.';
  }

  @override
  String get fetch => 'جلب';

  @override
  String get ok => 'حسناً';

  @override
  String tracksCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مسار',
      many: '$count مساراً',
      few: '$count مسارات',
      two: 'مساران',
      one: 'مسار واحد',
      zero: '0 مسار',
    );
    return '$_temp0';
  }

  @override
  String get noTrackSelected => 'لم يتم تحديد أي مقطع';

  @override
  String get playbackSpeed => 'سرعة التشغيل';

  @override
  String get vinylCircle => 'قرص الفينيل';

  @override
  String get sortAndFilter => 'الترتيب والتصفية';

  @override
  String get title => 'العنوان';

  @override
  String get duration => 'المدة';

  @override
  String get qualityAndCodec => 'الجودة والترميز';

  @override
  String get audioFormat => 'تنسيق الصوت';

  @override
  String get channels => 'القنوات';

  @override
  String get playCount => 'عدد مرات التشغيل';

  @override
  String get ringtone => 'نغمة رنين';

  @override
  String get editTags => 'تعديل الوسوم';

  @override
  String get setAudioAs => 'تعيين الصوت كـ';

  @override
  String get phoneRingtone => 'نغمة رنين للهاتف';

  @override
  String get notificationSound => 'صوت الإشعار';

  @override
  String get alarmSound => 'صوت المنبه';

  @override
  String get turnOff => 'إيقاف';

  @override
  String get presets => 'خيارات جاهزة';

  @override
  String get customTime => 'وقت مخصص';

  @override
  String get stopAtSpecificTime => 'إيقاف في وقت محدد';

  @override
  String currentSpeed(String speed) {
    return 'السرعة الحالية: $speed';
  }

  @override
  String addedTo(String name) {
    return 'تمت الإضافة إلى $name';
  }

  @override
  String playCountTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مرة',
      many: '$count مرة',
      few: '$count مرات',
      two: 'مرتان',
      one: 'مرة واحدة',
      zero: '0 مرة',
    );
    return '$_temp0';
  }

  @override
  String get pastePlaylistUrl => 'الصق رابط أو معرف قائمة تشغيل يوتيوب';

  @override
  String get hideCustomFolder => 'إخفاء مجلد مخصص';

  @override
  String get hideFolderDesc =>
      'أدخل المسار الكامل للدليل الذي تريد إخفاءه من مكتبة الموسيقى الخاصة بك:';

  @override
  String get hideFolder => 'إخفاء المجلد';

  @override
  String get confirmRestore => 'تأكيد الاستعادة';

  @override
  String get confirmRestoreDesc =>
      'هل أنت متأكد من رغبتك في استعادة بيانات النسخة الاحتياطية من هذا الملف؟';

  @override
  String get existingLibraryUpdateNotice =>
      'سيتم تحديث المسارات المطابقة في المكتبة الحالية.';

  @override
  String get audioVisualizerPermission => 'إذن المؤثرات البصرية للصوت';

  @override
  String get audioVisualizerPermissionDesc =>
      'يقرأ المؤثر البصري إخراج الصوت وليس الميكروفون. يتطلب نظام أندرويد إذن تسجيل الصوت لمعالجة بيانات التردد.';

  @override
  String get useSimulation => 'استخدام المحاكاة';

  @override
  String get visualizerSimulationNotice =>
      'تم رفض إذن المؤثر البصري — يتم عرض رسم متحرك محاكى بدلاً من ذلك.';

  @override
  String get visualizerCpuFallbackBadge => 'وضع المعالج: مؤثر GPU غير متاح';

  @override
  String get ytmAccount => 'حساب YouTube Music';

  @override
  String get disconnect => 'قطع الاتصال';

  @override
  String get openWebPlayer => 'فتح مشغل الويب';

  @override
  String get ytdlpServerConfig => 'إعدادات خادم yt-dlp';

  @override
  String get ytdlpServerDesc =>
      'يربط التطبيق بخادم yt-dlp خارجي بوكلاء متناوبين لتجاوز حظر يوتيوب.';

  @override
  String get downloadsTitle => 'التنزيلات';

  @override
  String get noDownloadsTitle => 'لا توجد تنزيلات بعد';

  @override
  String get noDownloadsSubtitle =>
      'ستظهر هنا الأغاني التي تم تنزيلها للتشغيل بلا إنترنت.';

  @override
  String get statusQueued => 'في قائمة الانتظار';

  @override
  String get statusDownloading => 'جارٍ التنزيل';

  @override
  String get statusPaused => 'متوقف مؤقتاً';

  @override
  String get statusCompleted => 'مكتمل';

  @override
  String get statusFailed => 'فشل';

  @override
  String get storageUsed => 'المساحة المستخدمة';

  @override
  String get storageFree => 'المساحة المتوفرة';

  @override
  String get resume => 'استئناف';

  @override
  String get downloadErrorNoSpace => 'التخزين ممتلئ — حرّر مساحة وأعد المحاولة';

  @override
  String get downloadErrorStorage => 'التخزين ممتلئ — حرّر مساحة وأعد المحاولة';

  @override
  String get downloadErrorPermission =>
      'تم رفض إذن التخزين. يرجى منح الإذن من الإعدادات.';

  @override
  String get downloadErrorInterrupted => 'انقطع التنزيل. انقر للاستئناف.';

  @override
  String get downloadErrorDisabled =>
      'التنزيلات غير متوفرة أو معطلة في هذا الإصدار.';

  @override
  String get downloadErrorTransition => 'انتقال حالة عملية تنزيل غير صالح.';

  @override
  String get downloadErrorRateLimited => 'يوتيوب مشغول. فترة تبريد…';

  @override
  String get downloadErrorNetwork => 'لا يوجد اتصال. تحقق من الشبكة.';

  @override
  String get downloadErrorBotChallenge =>
      'تم تشغيل التحقق من يوتيوب. جارٍ إعادة المحاولة…';

  @override
  String get downloadErrorUnavailable => 'هذا المسار غير متوفر.';

  @override
  String get downloadWifiOnly => 'وضع Wi-Fi فقط نشط. اتصل بالشبكة للتنزيل.';

  @override
  String get downloadOfflineOnly =>
      'وضع عدم الاتصال فقط نشط. أوقفه من الإعدادات للتنزيل.';

  @override
  String get settingsDownloadConcurrent => 'التنزيلات المتزامنة';

  @override
  String get settingsDownloadConcurrentSubtitle =>
      'الحد الأقصى للمقاطع التي يتم تنزيلها في وقت واحد (1-5).';

  @override
  String get settingsDownloadLocation => 'موقع التنزيل';

  @override
  String get settingsDownloadLocationUnsupported =>
      'مواقع التنزيل المخصصة غير مدعومة بعد. يتم حفظ الملفات في مجلد الموسيقى.';

  @override
  String get downloadErrorAlreadyQueued =>
      'هذه الأغنية موجودة بالفعل في قائمة التنزيل.';

  @override
  String get downloadErrorCorrupt =>
      'الملف الذي تم تنزيله تالف أو غير مكتمل. يرجى إعادة المحاولة.';

  @override
  String get downloadErrorInvalidTransition =>
      'انتقال حالة عملية تنزيل غير صالح.';

  @override
  String get downloadErrorTimeout => 'انتهت مهلة التنزيل. يرجى إعادة المحاولة.';

  @override
  String get dspEnginePreference => 'تفضيل محرك معالجة الصوت (DSP)';

  @override
  String get dspEnginePreferenceSubtitle =>
      'اختر محرك الاستوديو المدمج أو مؤثرات النظام الأصلية';

  @override
  String get dspEngineNative => 'محرك DSP استوديو مدمج (بدون تأخير)';

  @override
  String get dspEngineOem => 'مؤثرات نظام الجهاز / OEM';

  @override
  String get dspEngineAuto => 'تلقائي (تفضيل المدمج)';

  @override
  String audioStageDegraded(String stage) {
    return 'تم تجاوز مرحلة الصوت \"$stage\" لمنع التقطيع بسبب الحمل العالي.';
  }

  @override
  String get stageEq => 'معادل الصوت البارامتري';

  @override
  String get stageReverb => 'صدى الالتفاف';

  @override
  String get stageCrossfeed => 'التغذية المتقاطعة';

  @override
  String get stageLimiter => 'محدد الذروة الاستباقي';

  @override
  String get stageResampler => 'إعادة تشكيل العينات';

  @override
  String get stagePanner => 'التوجيه المكاني';

  @override
  String get dspSaturationTitle => 'التشبع التوافقي';

  @override
  String get dspSaturationSubtitle => 'مُثير توافقي بأسلوب الأنبوب والشريط';

  @override
  String get dspSaturationDrive => 'مقدار الدفع';

  @override
  String get dspSaturationMix => 'نسبة المزج';

  @override
  String get dspSaturationTilt => 'إبراز الحدة';

  @override
  String get dspStereoWidthTitle => 'عرض الاستريو';

  @override
  String get dspStereoWidthSubtitle => 'تحكم مستقل بحقل متوسط/جانبي (Mid/Side)';

  @override
  String get dspStereoWidthAmount => 'العرض';

  @override
  String get dspLoudnessTitle => 'منحنى الجهارة';

  @override
  String get dspLoudnessSubtitle =>
      'تعويض نبرة مرتبط بمستوى الصوت (فليتشر-مونسون)';

  @override
  String get dspLoudnessIntensity => 'الشدة';

  @override
  String get dspLoudnessReplayGainNote =>
      'مكمّل لـ ReplayGain: يعاير ReplayGain الجهارة بين المقاطع، وهذا المنحنى يكيّف النبرة مع مستوى استماعك.';

  @override
  String get dspSubCrossoverTitle => 'كروس أوفر السابووفر';

  @override
  String get dspSubCrossoverSubtitle =>
      'إعادة توجيه الباس إلى نقطة ساب أحادية مجمّعة';

  @override
  String get dspSubCrossoverCorner => 'تردد التقاطع';

  @override
  String get dspSubCrossoverSubLevel => 'مستوى الساب';

  @override
  String get dspSubCrossoverNote =>
      'إعادة توجيه باس: يُضاف مجموع أحادي مُرشَّح تمرير منخفض إلى القناتين؛ وليس توجيهاً حقيقياً متعدد القنوات (LFE).';

  @override
  String get dspDynamicEqTitle => 'المعادل الديناميكي';

  @override
  String get dspDynamicEqSubtitle =>
      'يخفض الرنينات فقط عند تجاوز طاقة النطاق للعتبة';

  @override
  String get dspDynamicEqFrequency => 'تردد النطاق';

  @override
  String get dspDynamicEqThreshold => 'العتبة';

  @override
  String get dspDynamicEqRatio => 'نسبة الضغط';

  @override
  String get dspDynamicEqAttack => 'زمن الهجوم';

  @override
  String get dspDynamicEqRelease => 'زمن التحرر';

  @override
  String get dspDynamicEqMaxCut => 'أقصى خفض';

  @override
  String get blockedByBitPerfectShort => 'محظور بواسطة وضع البت المثالي';

  @override
  String get rcTitle => 'تصحيح الغرفة';

  @override
  String get rcSubtitle =>
      'قِس استجابة غرفتك بنغمة قصيرة وطبّق معادِلاً يخفّض الانحرافات';

  @override
  String get rcStart => 'ابدأ القياس';

  @override
  String get rcMeasuring => 'جارٍ القياس - ابقَ هادئاً...';

  @override
  String get rcResult => 'الاستجابة المقاسة (أعلى) والتصحيح المُقترَح (أسفل)';

  @override
  String get rcApply => 'تطبيق';

  @override
  String get rcDiscard => 'تجاهل';

  @override
  String get rcMicNeeded => 'إذن الميكروفون مطلوب للقياس';

  @override
  String get rcQuietHint =>
      'أبقِ الغرفة هادئة ودع النغمة تعمل بمستوى الاستماع المعتاد عبر مكبرات الصوت';

  @override
  String get rcKeepPlayerPaused =>
      'يبقى تشغيل الموسيقى متوقفاً أثناء تصحيح الغرفة';

  @override
  String get rcApplied => 'تم تطبيق إعداد تصحيح الغرفة';

  @override
  String get deviceProfilesTitle => 'ملفات إعدادات الأجهزة';

  @override
  String get themeScheduleTitle => 'ساعات الوضع الداكن';

  @override
  String get themeScheduleStartLabel => 'داكن من';

  @override
  String get themeScheduleEndLabel => 'فاتح من';

  @override
  String themeScheduleHour(int hour) {
    return '$hour:00';
  }

  @override
  String get deviceProfilesSubtitle => 'تذكّر إعدادات الصوت لكل جهاز إخراج';

  @override
  String get autoDeviceSwitch => 'تبديل تلقائي عند تغيير الجهاز';

  @override
  String get noDevicesSeen => 'لم يتم اكتشاف أي أجهزة إخراج بعد';

  @override
  String get applyProfileNow => 'تطبيق';

  @override
  String get forgetDevice => 'حذف';

  @override
  String get currentDeviceBadge => 'الحالي';

  @override
  String get profileDropdownLabel => 'الملف';

  @override
  String get customProfilesTitle => 'الملفات';

  @override
  String get profileCreateFromCurrent => 'احفظ الصوت الحالي كملف';

  @override
  String get profileNameHint => 'اسم الملف';

  @override
  String profileCreated(String name) {
    return 'تم حفظ الملف \"$name\"';
  }

  @override
  String profileDeleteConfirm(String name) {
    return 'حذف الملف \"$name\"؟';
  }

  @override
  String get profileBuiltIn => 'مدمج';

  @override
  String get smartAudioTitle => 'الصوت الذكي';

  @override
  String get smartAudioSubtitle => 'اضبط الصوت تلقائيًا حسب سماعاتك والمقطع';

  @override
  String get smartAudioModeLabel => 'الوضع';

  @override
  String get smartAudioAuto => 'تلقائي';

  @override
  String get smartAudioManual => 'يدوي';

  @override
  String get smartAudioAutoDesc =>
      'يكتشف السماعات المتصلة، ويطبّق تصحيح AutoEQ المطابق، ويستخدم أعلى جودة يدعمها الجهاز';

  @override
  String get smartAudioManualDesc =>
      'يحافظ على إعدادات المعادل والتأثيرات وجودة الإخراج كما ضبطتها';

  @override
  String smartAudioDetectedDevice(String device) {
    return 'الإخراج الحالي: $device';
  }

  @override
  String smartAudioMatchedProfile(String profile) {
    return 'التصحيح المطابق: $profile';
  }

  @override
  String get smartAudioNoMatch => 'لا يوجد تصحيح سماعات مطابق لهذا الجهاز';

  @override
  String get smartAudioAutoCatchAllHint =>
      'لا يعدّل الوضع التلقائي الصوت إلا عند التعرّف على سماعاتك أو على ملف جهاز محفوظ؛ ولا يتم استبدال اختياراتك في الوضع اليدوي';

  @override
  String get smartAudioAutoDacTitle => 'اختيار USB DAC تلقائيًا مع Bit-Perfect';

  @override
  String get smartAudioAutoDacSubtitle =>
      'يوجّه الصوت تلقائيًا إلى أجهزة USB DAC المتصلة ويُفعّل وضع Bit-Perfect للحصول على أقصى جودة مطابقة للبت.';

  @override
  String get experienceModeTitle => 'وضع الاستخدام';

  @override
  String get experienceModeSubtitle => 'اختر مقدار التحكم الذي تريده';

  @override
  String get experienceModeNormal => 'عادي';

  @override
  String get experienceModeProfessional => 'احترافي';

  @override
  String get experienceModeNormalDesc =>
      'ذكي وبسيط — يضبط Pulsr الصوت لسماعاتك ويختار أفضل جودة تلقائيًا';

  @override
  String get experienceModeProfessionalDesc =>
      'تحكم كامل في كل مرحلة معالجة وصيغة إخراج وخيار تشخيصي';

  @override
  String get undo => 'تراجع';

  @override
  String downloadDeletedSnackbar(String title) {
    return 'تم حذف \"$title\"';
  }

  @override
  String get statusEmbedding => 'جارٍ تضمين الوسوم…';

  @override
  String etaLabel(int seconds) {
    return 'الوقت المتبقي: $seconds ث';
  }

  @override
  String downloadTileSemantics(
      String title, String artist, String status, String progress) {
    return '$title $artist $status $progress';
  }

  @override
  String downloadActionsSemantics(String title) {
    return 'إجراءات التنزيل لـ $title';
  }

  @override
  String get systemEffectsTitle => 'مؤثرات الصوت للنظام (Dolby Atmos / DAP)';

  @override
  String get systemEffectsSubtitleBypassed =>
      '✓ تم التجاوز: تم تعطيل مؤثرات النظام';

  @override
  String get systemEffectsSubtitleActive =>
      'نشط: مؤثرات صوت النظام قيد المعالجة';

  @override
  String get systemEffectsSubtitleUnsupported =>
      'لم يتم العثور على مؤثرات Dolby/DAP على هذا الجهاز';

  @override
  String get systemEffectsAuto => 'تلقائي';

  @override
  String get systemEffectsTryDisable => 'محاولة التعطيل';

  @override
  String get systemEffectsLeaveOn => 'إبقاء التشغيل';

  @override
  String get bluetoothLatencyTitle =>
      'مزامنة زمن استجابة البلوتوث (AVRCP / الكلمات)';

  @override
  String bluetoothLatencySubtitle(int offset) {
    return 'تعويض تأخير ذاكرة التخزين المؤقت للبلوتوث ($offset مللي ثانية).';
  }

  @override
  String get pageNotFoundTitle => 'الصفحة غير موجودة';

  @override
  String pageNotFoundMessage(String path) {
    return 'لم يتم العثور على صفحة في $path';
  }

  @override
  String get goHome => 'العودة إلى الرئيسية';

  @override
  String get resetToDefault30s => 'إعادة التعيين إلى الافتراضي (٣٠ ث)';

  @override
  String get autoFilteringVoiceMemos =>
      'تصفية تلقائية للملاحظات الصوتية • مسارات مخصصة';

  @override
  String get manageExcludedDirectories => 'إدارة الأدلة المستبعدة';

  @override
  String get scanningStorage => 'جارٍ فحص وحدة التخزين…';

  @override
  String lastScanTracks(int count) {
    return 'آخر فحص: $count مسار';
  }

  @override
  String get scanDeviceStorageForAudio =>
      'فحص وحدة تخزين الجهاز بحثًا عن الملفات الصوتية';

  @override
  String get removeMissingFiles => 'إزالة الملفات المفقودة';

  @override
  String get removeMissingFilesSubtitle =>
      'حذف المقاطع المفهرسة التي لم تعد ملفاتها موجودة';

  @override
  String get removeMissingFilesConfirmTitle => 'إزالة الملفات المفقودة؟';

  @override
  String get removeMissingFilesConfirmBody =>
      'سيؤدي هذا إلى حذف المقاطع المفهرسة نهائيًا التي لم تعد ملفاتها موجودة على القرص.';

  @override
  String get remove => 'إزالة';

  @override
  String removedMissingTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت إزالة $count مسار مفقود',
      many: 'تمت إزالة $count مسارًا مفقودًا',
      few: 'تمت إزالة $count مسارات مفقودة',
      two: 'تمت إزالة مسارين مفقودين',
      one: 'تمت إزالة مسار واحد مفقود',
      zero: 'لم يتم العثور على ملفات مفقودة',
    );
    return '$_temp0';
  }

  @override
  String get artworkCache => 'ذاكرة الأغلفة المؤقتة';

  @override
  String get calculating => 'جارٍ الحساب…';

  @override
  String cacheUsedOfMax(String used, int max) {
    return '$used مستخدمة من أصل $max ميجابايت كحد أقصى';
  }

  @override
  String get clear => 'مسح';

  @override
  String get artworkCacheCleared => 'تم مسح ذاكرة الأغلفة المؤقتة بنجاح';

  @override
  String get youtubeStreamDiskCache => 'ذاكرة التخزين المؤقت لبث يوتيوب';

  @override
  String streamCacheCachedForReplay(String size) {
    return '$size مخزّنة مؤقتًا للتشغيل بدون تأخير';
  }

  @override
  String get streamCacheCleared => 'تم مسح ذاكرة البث المؤقتة بنجاح';

  @override
  String get maximumArtworkCacheLimit => 'الحد الأقصى لذاكرة الأغلفة المؤقتة';

  @override
  String maxMbAutoEvicts(int max) {
    return '$max ميجابايت • يزيل الأغلفة الأقدم تلقائيًا عند الامتلاء';
  }

  @override
  String get maximumCacheSize => 'الحد الأقصى لحجم الذاكرة المؤقتة';

  @override
  String mbValue(int mb) {
    return '$mb ميجابايت';
  }

  @override
  String get scrobblerSettings => 'إعدادات السكروب';

  @override
  String get listenBrainzRestScrobbler => 'سكروبلر ListenBrainz REST';

  @override
  String get enableListenBrainz => 'تفعيل ListenBrainz';

  @override
  String get userToken => 'رمز المستخدم';

  @override
  String get enterListenBrainzUserToken => 'أدخل رمز مستخدم ListenBrainz';

  @override
  String get lastFmRestScrobbler => 'سكروبلر Last.fm REST';

  @override
  String get enableLastFmDirectScrobbling =>
      'تفعيل السكروبلر المباشر لـ Last.fm';

  @override
  String get lastFmApiKey => 'مفتاح API لـ Last.fm';

  @override
  String get lastFmSharedSecret => 'السر المشترك لـ Last.fm';

  @override
  String get lastFmSessionKey => 'مفتاح جلسة Last.fm (sk)';

  @override
  String get scrobblerConfigSaved => 'تم حفظ إعدادات السكروب!';

  @override
  String get saveSettings => 'حفظ الإعدادات';

  @override
  String get youtubeMusicWeb => 'يوتيوب ميوزك ويب';

  @override
  String get selectPageToOpen => 'اختر صفحة لفتحها في المتصفح المدمج';

  @override
  String get homePage => 'الصفحة الرئيسية';

  @override
  String get homePageSubtitle => 'توصيات مخصصة ومزيجات واختيارات سريعة';

  @override
  String get youtubeWeb => 'يوتيوب ويب';

  @override
  String get youtubeWebSubtitle =>
      'تصفح جميع مقاطع الفيديو الموسيقية وقوائم التشغيل (بدون قيود جغرافية)';

  @override
  String get exploreAndCharts => 'استكشاف وتريندات';

  @override
  String get exploreAndChartsSubtitle =>
      'الأغاني الرائجة وأفضل القوائم العالمية ومقاطع الفيديو';

  @override
  String get yourLibrary => 'مكتبتك';

  @override
  String get yourLibrarySubtitle =>
      'قوائم التشغيل والألبومات والأغاني والفنانون المشتركون';

  @override
  String get likedMusic => 'الموسيقى التي أعجبتك';

  @override
  String get likedMusicSubtitle =>
      'الأغاني التي أعجبتك والمتزامنة مع حساب Google';

  @override
  String get newReleases => 'الإصدارات الجديدة';

  @override
  String get newReleasesSubtitle =>
      'أحدث الألبومات والأسطوانات القصيرة والأغاني الفردية الرائجة';

  @override
  String get listeningHistory => 'سجل الاستماع';

  @override
  String get listeningHistorySubtitle =>
      'المقاطع والمحطات التي تم تشغيلها مؤخرًا في حسابك';

  @override
  String get bySongs => 'حسب عدد الأغاني';

  @override
  String get endOfTrack => 'نهاية المقطع';

  @override
  String get endOfQueue => 'نهاية قائمة الانتظار';

  @override
  String songsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أغنية',
      many: '$count أغنية',
      few: '$count أغانٍ',
      two: 'أغنيتان',
      one: 'أغنية واحدة',
      zero: '٠ أغانٍ',
    );
    return '$_temp0';
  }

  @override
  String get musicWillStopEndOfTrack => 'ستتوقف الموسيقى عند نهاية هذا المقطع';

  @override
  String musicWillStopAfterSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ستتوقف الموسيقى بعد $count أغنية',
      many: 'ستتوقف الموسيقى بعد $count أغنية',
      few: 'ستتوقف الموسيقى بعد $count أغانٍ',
      two: 'ستتوقف الموسيقى بعد أغنيتين',
      one: 'ستتوقف الموسيقى بعد أغنية واحدة',
    );
    return '$_temp0';
  }

  @override
  String get musicWillStopEndOfQueue =>
      'ستتوقف الموسيقى عند نهاية قائمة الانتظار';

  @override
  String musicWillStopIn(int minutes, int seconds) {
    return 'ستتوقف الموسيقى خلال $minutes د $seconds ث';
  }

  @override
  String get rcStackWithHeadphoneEq => 'دمج مع AutoEQ للسماعات';

  @override
  String get rcStackWithHeadphoneEqSubtitle =>
      'ادمج تصحيح الغرفة هذا مع ملف تعريف السماعات المحدد.';

  @override
  String get rcMeasuredResponse => 'الاستجابة المقاسة';

  @override
  String get rcFittedEqGain => 'كسب المعادل المطابق';

  @override
  String get rcVerify => 'التحقق من التصحيح';

  @override
  String get rcVerifyHint =>
      'أعد القياس مع تفعيل التصحيح للتأكد من تسطيح الغرفة.';

  @override
  String get rcVerifying => 'جارٍ التحقق من التصحيح - ابقَ هادئاً...';

  @override
  String get rcVerification => 'التحقق';

  @override
  String get rcConverged => 'تم تسطيح الغرفة';

  @override
  String get rcNotConverged => 'التحسين محدود';

  @override
  String get rcApplyAndVerify => 'تطبيق والتحقق';

  @override
  String get rcResidual => 'التباين المتبقي';

  @override
  String get rcImprovement => 'التحسين';

  @override
  String get rcTargetGatePassed => 'داخل الهدف ±0.5 ديسيبل';

  @override
  String get rcTargetGateFailed => 'خارج الهدف ±0.5 ديسيبل';

  @override
  String get fetchMissingArtworkTitle => 'جلب الأغلفة المفقودة؟';

  @override
  String get fetchMissingArtworkBody =>
      'سيبحث Pulsr عبر الإنترنت عن الألبومات التي تفتقد الأغلفة ويحفظ النتائج في مكتبتك. يتطلب ذلك اتصالًا بالإنترنت.';

  @override
  String get fetchArtwork => 'جلب الأغلفة';

  @override
  String get artworkServiceUnavailable => 'خدمة الأغلفة غير متوفرة';

  @override
  String get noMissingArtworkFound =>
      'لم يتم العثور على أغلفة مفقودة عبر الإنترنت';

  @override
  String updatedArtworkForAlbums(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم تحديث أغلفة $count ألبوم',
      many: 'تم تحديث أغلفة $count ألبومًا',
      few: 'تم تحديث أغلفة $count ألبومات',
      two: 'تم تحديث غلافي ألبومين',
      one: 'تم تحديث غلاف ألبوم واحد',
      zero: 'لم يتم تحديث أي غلاف',
    );
    return '$_temp0';
  }

  @override
  String get keepThisOne => 'الاحتفاظ بهذا';

  @override
  String markAsCopyToKeep(String title) {
    return 'وضع علامة على \"$title\" كالنسخة المحفوظة';
  }

  @override
  String get deleteFile => 'حذف الملف';

  @override
  String removeFromDevice(String title) {
    return 'إزالة \"$title\" من جهازك';
  }

  @override
  String keepingTitle(String title) {
    return 'الاحتفاظ بـ \"$title\"';
  }

  @override
  String get deleteThisFile => 'حذف هذا الملف؟';

  @override
  String deleteFileConfirmBody(String title) {
    return 'سيتم حذف \"$title\" نهائيًا من جهازك. لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String get deleteIsUnavailable => 'الحذف غير متاح الآن';

  @override
  String failedToDelete(String message) {
    return 'فشل الحذف: $message';
  }

  @override
  String deletedTitle(String title) {
    return 'تم حذف \"$title\"';
  }

  @override
  String get duplicateCleaner => 'منظف المكررات';

  @override
  String get fetchMissingArtworkTooltip => 'جلب الأغلفة المفقودة';

  @override
  String get noDuplicatesFound => 'لم يتم العثور على مكررات!';

  @override
  String get libraryCleanlyOrganized => 'مكتبتك منظمة بشكل جيد.';

  @override
  String get kept => 'محفوظ';

  @override
  String get resolveDuplicate => 'حل التكرار';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes د';
  }

  @override
  String get radioTitle => 'الراديو';

  @override
  String get radioSubtitle => 'راديو الإنترنت والبث المباشر';

  @override
  String get radioAddStation => 'إضافة محطة';

  @override
  String get radioImportPlaylist => 'استيراد .m3u';

  @override
  String get radioEmptyTitle => 'لا توجد محطات بعد';

  @override
  String get radioEmptySubtitle =>
      'أضف رابط بث أو استورد قائمة .m3u لبدء الاستماع.';

  @override
  String get radioStationName => 'اسم المحطة';

  @override
  String get radioStationUrl => 'رابط البث';

  @override
  String get radioAdd => 'إضافة';

  @override
  String get radioCancel => 'إلغاء';

  @override
  String get radioDelete => 'حذف';

  @override
  String get radioDeleteTitle => 'حذف المحطة؟';

  @override
  String radioDeleteMessage(String name) {
    return 'إزالة \"$name\" من محطاتك؟';
  }

  @override
  String get radioInvalidUrl => 'أدخل رابط بث http(s) صالحًا';

  @override
  String get radioImportTitle => 'استيراد .m3u';

  @override
  String get radioImportHint => 'الصق محتوى قائمة .m3u';

  @override
  String get radioImport => 'استيراد';

  @override
  String radioImportedCount(int count) {
    return 'تم استيراد $count محطة';
  }

  @override
  String get radioNoStreamsFound => 'لم يتم العثور على روابط بث http(s)';

  @override
  String get radioPlay => 'تشغيل';

  @override
  String get radioCuratedBrowse => 'تصفح المحطات المختارة';

  @override
  String get radioDirectoryBrowse => 'تصفح دليل الراديو';

  @override
  String get radioDirectoryHint => 'ابحث عن المحطات بالاسم';

  @override
  String get radioDirectoryEmpty => 'لم يتم العثور على محطات';

  @override
  String get radioDirectoryError => 'تعذر تحميل دليل الراديو';

  @override
  String get radioDirectoryAdded => 'تمت الإضافة';

  @override
  String get radioDirectoryUnreachable =>
      'تعذّر الوصول إلى هذا البث. جرّب محطة أخرى.';

  @override
  String radioCuratedAdded(int count) {
    return 'تمت إضافة $count محطة مختارة';
  }

  @override
  String get radioCuratedUpToDate =>
      'جميع المحطات المختارة موجودة بالفعل في قائمتك';

  @override
  String get radioCuratedTitle => 'محطات مختارة';

  @override
  String get radioEditStation => 'تعديل المحطة';

  @override
  String get radioEdit => 'تعديل';

  @override
  String get radioSave => 'حفظ';

  @override
  String get radioUrlRequired => 'أدخل رابط البث';

  @override
  String get radioUrlMalformed => 'تعذّر تحليل الرابط';

  @override
  String get radioUrlScheme => 'يُدعم فقط بث http:// و https://';

  @override
  String get radioUrlNoHost => 'الرابط يفتقد اسم المضيف';

  @override
  String get settingsRebuildSearchIndexTitle => 'إعادة بناء فهرس البحث';

  @override
  String get settingsRebuildSearchIndexSubtitle =>
      'أصل نتائج البحث المفقودة عبر إعادة بناء فهرس النص الكامل';

  @override
  String get settingsSearchIndexRebuilt => 'تمت إعادة بناء فهرس البحث';

  @override
  String get settingsSearchIndexRebuildFailed => 'تعذّر إعادة بناء فهرس البحث';

  @override
  String get followTrackSampleRateTitle => 'متابعة معدل عينات المسار';

  @override
  String get followTrackSampleRateSubtitle =>
      'إعادة ضبط الإخراج إلى المعدل الأصلي لكل مسار؛ يتم تخطيه في البلوتوث وبدون تكرار';

  @override
  String get followTrackSampleRateBluetooth =>
      'يتم تخطيه في البلوتوث — رابط الترميز/AVRCP يتحكم في معدل العينات';

  @override
  String get followTrackRequiresBitPerfect =>
      'يتطلب إخراج Bit-Perfect — لا يُطبَّق معدل المسار إلا على مسار USB الحصري';

  @override
  String get strictBitPerfectTitle => 'بت-بيرفكت صارم (بدون إعادة عينات)';

  @override
  String get strictBitPerfectSubtitle =>
      'يفرض بت-بيرفكت + تجاوز DSP ويتابع معدل كل مسار ليصل إلى DAC العينات الأصلية';

  @override
  String get strictBitPerfectBluetooth =>
      'غير متاح: البلوتوث يعيد الترميز — يحتاج بت-بيرفكت الصارم إلى DAC USB';

  @override
  String get strictBitPerfectActive =>
      'بت-بيرفكت الصارم مفعّل: تم كتم EQ و ReplayGain والتأثيرات و crossfade لتصل العينات الأصلية إلى DAC';

  @override
  String get dsdOutputModeTitle => 'إخراج DSD';

  @override
  String get dsdOutputModeSubtitle =>
      'كيفية وصول ملفات DSF/DFF إلى DAC: فك ترميز إلى PCM أو بث DSD الأصلي كـ DSD فوق PCM';

  @override
  String get dsdDopRequiresUsbDac =>
      'يتطلب توصيل DAC USB يدعم DSD فوق PCM (DoP)';

  @override
  String get dsdOutputPcm => 'PCM';

  @override
  String get dsdOutputDop => 'DoP';

  @override
  String get dsdOutputNative => 'أصلي';

  @override
  String get dsdNativeUnavailable => 'يتطلب DAC يدعم إعداد DSD أصلي';

  @override
  String get conversionQuality => 'جودة التحويل';

  @override
  String get conversionQualityDesc =>
      'تعمل فقط عند اختلاف معدل الإخراج؛ لا تؤثر على التشغيل بتطابق البتات.';

  @override
  String get conversionOff => 'إيقاف';

  @override
  String get settingsUac2VolumeTitle => 'مستوى UAC2';

  @override
  String get settingsUac2VolumeDesc =>
      'يحرّك مخفّض صوت DAC نفسه؛ 100% يعني دون تخفيض.';

  @override
  String get settingsUac2VolumeUnsupported =>
      'لا يوفّر هذا الـ DAC تحكّماً في مستوى الصوت.';

  @override
  String get conversionTaps64 => '64 مرشّحاً (سريع)';

  @override
  String get conversionTaps128 => '128 مرشّحاً';

  @override
  String get conversionTaps256 => '256 مرشّحاً (متوازن)';

  @override
  String get conversionTaps512 => '512 مرشّحاً (الأفضل)';

  @override
  String get settingsBatterySaverTitle => 'موفّر الطاقة';

  @override
  String get settingsBatterySaverDesc =>
      'يعطّل مراحل DSP الثقيلة ويُبقي المعادل.';

  @override
  String get settingsChannelTrimsTitle => 'ضبط وتأخير القنوات';

  @override
  String get settingsChannelTrimsDesc =>
      'مستوى ومسافة لكل قناة لإخراج من 2 إلى 8 قنوات.';

  @override
  String channelTrim(int channel) {
    return 'الضبط $channel';
  }

  @override
  String channelDelay(int channel) {
    return 'التأخير $channel';
  }

  @override
  String get autoeqParametricImport => 'استيراد ملف معايرة بارامتري';

  @override
  String get autoeqParametricImportHint => 'AutoEq ParametricEQ.txt';

  @override
  String autoeqParametricImported(String name) {
    return 'تم استيراد “$name”';
  }

  @override
  String get autoeqParametricImportFailed => 'تعذّر استيراد هذا الملف';

  @override
  String get autoeqParametricNoFilters => 'لا توجد مرشّحات صالحة في هذا الملف';

  @override
  String get autoeqTargetCurve => 'منحنى الاستهداف';

  @override
  String get autoeqTargetCurveNone => 'بدون';

  @override
  String get abxScreenTitle => 'اختبار ABX أعمى';

  @override
  String get abxScreenSubtitle => 'بدّل بين حالتين دون معرفة أيّهما.';

  @override
  String get abxStart => 'ابدأ';

  @override
  String get abxRestart => 'إعادة';

  @override
  String get abxBypassCondition => 'بدون معالجة';

  @override
  String get abxDspCondition => 'DSP';

  @override
  String abxTrialLabel(int current, int total) {
    return 'المحاولة $current من $total';
  }

  @override
  String get abxQuestion => 'أيّ حالة هي X؟';

  @override
  String get abxAnswerA => 'X هي A';

  @override
  String get abxAnswerB => 'X هي B';

  @override
  String get abxCorrectShort => 'صحيح';

  @override
  String get abxIncorrectShort => 'خطأ';

  @override
  String get abxResultTitle => 'النتيجة';

  @override
  String abxPValue(String value) {
    return 'p = $value';
  }

  @override
  String get abxVerdictInsufficient => 'محاولات غير كافية';

  @override
  String get abxVerdictChance => 'لا يزيد عن الصدفة';

  @override
  String get abxVerdictSuggestive => 'مُلمح';

  @override
  String get abxVerdictSignificant => 'دالّ';

  @override
  String get abxVerdictStrong => 'دليل قوي';

  @override
  String get abxNeedsPlayback =>
      'ابدأ تشغيل مقطع وفعّل DSP لإجراء هذا الاختبار.';

  @override
  String get remoteKindSubsonic => 'Subsonic / Navidrome';

  @override
  String get remoteSubsonicUrl => 'عنوان الخادم';

  @override
  String get remoteSubsonicUser => 'اسم المستخدم';

  @override
  String get remoteSubsonicPassword => 'كلمة المرور';

  @override
  String get remoteUpnpServers => 'خوادم UPnP الوسائطية';

  @override
  String get remoteUpnpSearching => 'جارٍ البحث عن خوادم الوسائط…';

  @override
  String get remoteUpnpNone => 'لم يُعثر على خادم وسائط';

  @override
  String get remoteUpnpUse => 'استخدم هذا الخادم';

  @override
  String get enableShuffle => 'تفعيل العشوائي';

  @override
  String get disableShuffle => 'تعطيل العشوائي';

  @override
  String get like => 'إعجاب';

  @override
  String get unlike => 'إلغاء الإعجاب';

  @override
  String get mute => 'كتم الصوت';

  @override
  String get unmute => 'إلغاء الكتم';

  @override
  String get volume => 'مستوى الصوت';

  @override
  String get audioOutputAndDac => 'مخرج الصوت وDAC';

  @override
  String get toggleSideQueue => 'إظهار أو إخفاء قائمة الانتظار الجانبية';

  @override
  String get fullscreenPlayer => 'المشغل بملء الشاشة';

  @override
  String nowPlayingSemantics(String title, String artist) {
    return 'يتم الآن تشغيل: $title لـ $artist';
  }

  @override
  String resumeFromPrompt(String time) {
    return 'المتابعة من $time؟';
  }

  @override
  String setLoopPointA(String time) {
    return 'تعيين نقطة التكرار A ($time)';
  }

  @override
  String setLoopPointB(String time) {
    return 'تعيين نقطة التكرار B ($time)';
  }

  @override
  String get enableAbLoop => 'تفعيل تكرار A-B';

  @override
  String get disableAbLoop => 'تعطيل تكرار A-B';

  @override
  String get clearAbLoop => 'مسح تكرار A-B';

  @override
  String audioDelayTooltip(int ms) {
    return 'تأخير الصوت ($ms مللي ثانية)';
  }

  @override
  String audioDelayMsLabel(int ms) {
    return 'تأخير الصوت: $ms مللي ثانية';
  }

  @override
  String get audioDelayHelp =>
      'القيم الموجبة تؤخر الصوت (مثل البلوتوث أو الفيديو البطيء).';

  @override
  String get themeExported => 'تم تصدير المظهر إلى ورقة المشاركة';

  @override
  String get themeExportFailed => 'تعذّر تصدير المظهر';

  @override
  String get themeImportFailed => 'تعذّر تحليل JSON المظهر';

  @override
  String get themeApplied => 'تم تطبيق المظهر المخصص!';

  @override
  String get invalidThemeJson => 'تنسيق JSON للمظهر غير صالح';

  @override
  String get notificationPermissionTitle => 'إظهار عناصر التحكم بالتشغيل';

  @override
  String get notificationPermissionRationale =>
      'اسمح بالإشعارات ليتمكن Pulsr من إظهار عناصر التحكم بالتشغيل على شاشة القفل وفي درج الإشعارات.';

  @override
  String get notificationPermissionAllow => 'السماح';

  @override
  String get notificationPermissionNotNow => 'ليس الآن';

  @override
  String get onboardingNotificationDenied =>
      'الإشعارات متوقفة. يمكنك تفعيلها لاحقًا من الإعدادات.';

  @override
  String get onboardingScanFailed =>
      'تعذّر فحص مكتبتك. يمكنك إعادة المحاولة من الإعدادات.';

  @override
  String get onboardingPermissionRationale =>
      'بدون الوصول إلى الصوت ستكون مكتبتك فارغة. يمكنك المتابعة بوصول محدود ومنح الإذن لاحقا من الإعدادات.';

  @override
  String get continueLimitedAccess => 'المتابعة بوصول محدود';

  @override
  String get notFoundGeneric => 'غير موجود';

  @override
  String get albumNotFoundHint => 'تعذر العثور على الالبوم — افتحه من المكتبة.';

  @override
  String get artistNotFoundHint => 'تعذر العثور على الفنان — افتحه من المكتبة.';

  @override
  String get genreNotFoundHint => 'تعذر العثور على النوع — افتحه من المكتبة.';

  @override
  String get yearNotFoundHint => 'تعذر العثور على السنة — افتحها من المكتبة.';

  @override
  String get playlistNotFoundHint =>
      'تعذر العثور على قائمة التشغيل — افتحها من المكتبة.';

  @override
  String get folderNotFound => 'تعذر العثور على المجلد';

  @override
  String get songNotFound => 'تعذر العثور على الاغنية';

  @override
  String get couldNotLoadAlbumSongs => 'تعذر تحميل اغاني الالبوم';

  @override
  String get couldNotLoadFolderSongs => 'تعذر تحميل اغاني المجلد';

  @override
  String get libraryReadError => 'حدث خطا اثناء قراءة مكتبتك.';

  @override
  String get folderExcluded => 'المجلد مستبعد من الفحص';

  @override
  String get folderIncluded => 'المجلد مشمول في الفحص';

  @override
  String get clearQueueConfirm =>
      'مسح قائمة الانتظار؟ (سيتم الاحتفاظ بالمسار الحالي)';

  @override
  String get queueCleared => 'تم مسح قائمة الانتظار';

  @override
  String get queueSaved => 'تم حفظ القائمة';

  @override
  String get saveAsPlaylist => 'حفظ كقائمة تشغيل';

  @override
  String get saveFailed => 'فشل الحفظ';

  @override
  String get addToQueue => 'اضافة الى قائمة الانتظار';

  @override
  String get rename => 'اعادة تسمية';

  @override
  String get export => 'تصدير';

  @override
  String get sortAZ => 'الاسم (ابجدي)';

  @override
  String get emptyPlaylist => 'لا توجد مسارات في هذه القائمة.';

  @override
  String get playlistLoadFailed => 'تعذر تحميل قائمة التشغيل.';

  @override
  String get importFailed => 'فشل الاستيراد.';

  @override
  String get exportFailed => 'فشل التصدير.';

  @override
  String get editSmartRules => 'تحرير القواعد الذكية';

  @override
  String get sortTrackNumber => 'رقم المسار';

  @override
  String get setAsRingtone => 'تعيين كنغمة';

  @override
  String get ringtoneSet => 'تم تعيين النغمة بنجاح';

  @override
  String get ringtoneFailed => 'تعذر تعيين النغمة.';

  @override
  String get changeCover => 'تغيير الغلاف';

  @override
  String get removeCover => 'ازالة الغلاف';

  @override
  String get trackBpm => 'ايقاع المسار';

  @override
  String get bpmCleared => 'تم مسح تجاوز الايقاع.';

  @override
  String get bookmarkCleared => 'تم مسح العلامة.';

  @override
  String get backupExportFailed => 'فشل تصدير النسخة.';

  @override
  String get backupImportFailed => 'فشل استيراد النسخة.';

  @override
  String get proxySaved => 'تم حفظ اعدادات البروكسي.';

  @override
  String get castDevice => 'جهاز البث';

  @override
  String get castCurrentTrack => 'بث المسار الحالي';

  @override
  String get stopCast => 'ايقاف';

  @override
  String get scanningCastDevices => 'جار البحث عن اجهزة البث...';

  @override
  String get gotIt => 'فهمت';

  @override
  String get eqResetNotice => 'تمت استعادة جميع اعدادات المعادل وDSP';

  @override
  String get saveCustomEqPreset => 'حفظ اعداد مخصص للمعادل';

  @override
  String get importEqPreset => 'استيراد اعداد المعادل';

  @override
  String get importAction => 'استيراد';

  @override
  String get customFreqsApplied => 'تم تطبيق الترددات المخصصة';

  @override
  String get roomCorrection => 'تصحيح الغرفة';

  @override
  String get measureRoom => 'قياس استجابة الغرفة';

  @override
  String get roomWizardDesc => 'تشغيل معالج القياس';

  @override
  String get exportEqFir => 'تصدير المعادل الحالي كـ FIR';

  @override
  String get firDesc => 'تحميل المنحنى في مرحلة الالتفاف';

  @override
  String get exportPresetJson => 'تصدير الاعداد (JSON)';

  @override
  String get importPresetJson => 'استيراد الاعداد (JSON)';

  @override
  String get dspInspector => 'فاحص اشارة DSP';

  @override
  String get custodyVerifyTitle => 'تحقق من سلسلة الإشارة';

  @override
  String get custodyVerifying => 'جارٍ قياس نافذة الالتقاط...';

  @override
  String get custodyBitExact => 'مطابقة تامة للبتات (مقيسة)';

  @override
  String get custodyChainModified => 'السلسلة عدّلت العينات';

  @override
  String get custodyUnverified => 'غير متحقق - لم يكتمل الالتقاط';

  @override
  String get custodyNotSupported => 'غير متاح على هذا النظام';

  @override
  String get custodyRequiresPlayback => 'شغّل المقطع لقياس سلسلته';

  @override
  String get custodyCertificateSaved => 'تم حفظ الشهادة';

  @override
  String get autoEqSearch => 'بحث AutoEQ 2.0';

  @override
  String get dynamicsCompressor => 'ضاغط الديناميكية';

  @override
  String get dspChain => 'سلسلة DSP';

  @override
  String get frequencies => 'الترددات';

  @override
  String get nativeDspUnavailable => 'DSP الاصلي غير متوفر على هذا الجهاز';

  @override
  String get width => 'العرض';

  @override
  String get bassMono => 'باس احادي';

  @override
  String get antiPop => 'مانع الطقطقة';

  @override
  String get addBand => 'اضافة نطاق';

  @override
  String get modeLabel => 'الوضع';

  @override
  String get cutAction => 'خفض';

  @override
  String get boostAction => 'تعزيز';

  @override
  String get filterLabel => 'المرشح';

  @override
  String get peakingFilter => 'ذروة';

  @override
  String get lowShelfFilter => 'رف منخفض';

  @override
  String get highShelfFilter => 'رف مرتفع';

  @override
  String get loudnessContour => 'منحنى الصوت';

  @override
  String get loudnessContourDesc => 'تعزيز الجهير والحدة عند مستوى منخفض';

  @override
  String get tpdfDither => 'ديذر TPDF';

  @override
  String get targetBitDepth => 'عمق البت المستهدف';

  @override
  String get sincResampler => 'معيد التشكيل Sinc';

  @override
  String get sincDesc => 'يتولى Android تحويل معدل العينات أثناء التشغيل';

  @override
  String get wetDryMix => 'مزيج Wet/Dry';

  @override
  String get releaseTime => 'زمن التحرير';

  @override
  String get monoLabel => 'احادي';

  @override
  String get neutralCustom => 'محايد / مخصص';

  @override
  String eqPresetSaved(Object name) {
    return 'تم حفظ الاعداد \"$name\"!';
  }

  @override
  String customBandFreqs(Object count) {
    return 'ترددات مخصصة ($count)';
  }

  @override
  String eqBandLabel(Object number) {
    return 'النطاق $number';
  }

  @override
  String get equalizerTitle => 'المعادل (EQ)';

  @override
  String get dspSpatialTitle => 'مؤثرات DSP والمكانية';

  @override
  String get abFlat => 'A/B مسطح';

  @override
  String get arbitraryEq => 'معادل حر';

  @override
  String get liveProgDsp => 'LiveProg DSP';

  @override
  String get dynamicBass => 'باس ديناميكي';

  @override
  String get bandsLabel => 'النطاقات';

  @override
  String get preampLabel => 'المضخم الاولي';

  @override
  String get bassEnhancer => 'محسن الجهير';

  @override
  String get volumeBoost => 'تعزيز الصوت';

  @override
  String get highBoostWarn => 'التعزيز العالي قد يسبب تشويها او ارهاقا سمعيا';

  @override
  String get appliedTuningProfile => 'ملف الضبط المطبق';

  @override
  String get resetToFlat => 'اعادة الى المسطح';

  @override
  String get noHpProfiles => 'لم يتم العثور على ملفات سماعات';

  @override
  String get activeLabel => 'نشط';

  @override
  String get allDspBypassed =>
      'تم تجاوز DSP بسبب Bit-Perfect. عطله من الاعدادات';

  @override
  String get spatialAudio => 'صوت مكاني';

  @override
  String get spatialApi => 'واجهة مكانية';

  @override
  String get spatialApiDesc => 'واجهة مع تتبع الراس';

  @override
  String get soundstageWidening => 'توسيع المسرح الصوتي';

  @override
  String get virtualizerDesc => 'توسيع المجال الاستريو';

  @override
  String get studioDynamics => 'الديناميكية والمحدد';

  @override
  String get multibandDesc => 'محرك ضغط متعدد النطاقات';

  @override
  String get crossfeedHp => 'كروس فيد (سماعات)';

  @override
  String get crossfeedNatural => 'محاكاة غرفة طبيعية';

  @override
  String get crossfeedAlgorithm => 'خوارزمية كروس فيد';

  @override
  String get bs2bActive => 'شبكة BS2B نشطة';

  @override
  String get customDelayLine => 'خط تاخير مخصص';

  @override
  String get delayTime => 'زمن التاخير';

  @override
  String get oppositeEarBleed => 'تسرب للاذن المعاكسة';

  @override
  String get lookaheadLimiter => 'محدد brickwall';

  @override
  String get lookaheadDesc => 'حماية ضد التشويه';

  @override
  String get ceilingThreshold => 'عتبة السقف';

  @override
  String get stereoBalanceMono => 'التوازن والمزج الاحادي';

  @override
  String get panDesc => 'توازن يمين/يسار';

  @override
  String get roomConv => 'التفاف الغرفة';

  @override
  String get irDesc => 'محاكاة بالاستجابة النبضية';

  @override
  String get multibandWarmth => 'دفء متعدد النطاقات';

  @override
  String get bassMonoDesc => 'جهير احادي يلغي الالغاء الطوري';

  @override
  String get antiPopDesc => 'يحد من الذروات لحماية السماعات';

  @override
  String get ditherDesc => 'ديذر (يتخطى البلوتوث)';

  @override
  String get editGraphicEq => 'تحرير النص والاعدادات...';

  @override
  String get openEelEditor => 'فتح محرر EEL...';

  @override
  String get acousticCalibModel => 'نموذج المعايرة';

  @override
  String get notAppliedWarn => 'غير مطبق بواسطة المحرك على هذا الجهاز';

  @override
  String get hwFxUnavailable => 'مؤثرات العتاد غير متوفرة';

  @override
  String get hwFxDesc => 'مؤثرات الصوت مدعومة على اندرويد';

  @override
  String get systemFxActive =>
      'تحسين النظام نشط. تشغيل DSP فوقه قد يضاعف المعالجة. عطل Dolby او استخدم Bit-Perfect';

  @override
  String get pasteJsonPreset => 'الصق اعداد JSON:';

  @override
  String get centerFreqHelp =>
      'التردد المركزي لكل نطاق تصاعديا بين 10 هرتز و30 كيلوهرتز';

  @override
  String get roomMeasureHelp => 'قس غرفتك ثم صدر التصحيح';

  @override
  String get dspDisabledBp =>
      'تم تجاوز DSP بسبب Bit-Perfect. عطله من الاعدادات';

  @override
  String get saturationBandDesc => 'يحد التشبع بالنطاق المتوسط';

  @override
  String get matchLogic => 'منطق المطابقة';

  @override
  String get rulesLabel => 'القواعد';

  @override
  String get sortingLimit => 'الفرز والحد';

  @override
  String get sortField => 'حقل الفرز';

  @override
  String get titleLabel => 'العنوان';

  @override
  String get playCountLabel => 'عدد التشغيل';

  @override
  String get lastPlayedLabel => 'اخر تشغيل';

  @override
  String get yearLabel => 'السنة';

  @override
  String get trackLimit => 'حد المسارات';

  @override
  String get matchingPreview => 'معاينة المسارات';

  @override
  String get yesBool => 'نعم';

  @override
  String get noBool => 'لا';

  @override
  String get noRuleMatch => 'لا توجد مسارات مطابقة';

  @override
  String get cannotDownloadEmpty => 'لا يمكن تنزيل قائمة فارغة';

  @override
  String get cannotExportEmpty => 'لا يمكن تصدير قائمة فارغة';

  @override
  String get cannotShareEmpty => 'لا يمكن مشاركة قائمة فارغة';

  @override
  String get downloadAllTracks => 'تنزيل كل المسارات';

  @override
  String get exportM3u => 'تصدير كـ M3U';

  @override
  String get manageSongs => 'ادارة الاغاني';

  @override
  String get sharePlaylist => 'مشاركة القائمة';

  @override
  String get downloadAll => 'تنزيل الكل';

  @override
  String get saveToPulsr => 'حفظ في Pulsr';

  @override
  String get fetchingYtmTracks => 'جار جلب المسارات...';

  @override
  String get ytmHeader => 'يوتيوب ميوزك';

  @override
  String get importTracks => 'استيراد المسارات';

  @override
  String get importYtmFav => 'استيراد المفضلة';

  @override
  String get pastePlaylistLink => 'الصق رابط قائمة تشغيل';

  @override
  String get noFavToDownload => 'لا توجد مفضلة للتنزيل';

  @override
  String get syncingYtm => 'جار المزامنة...';

  @override
  String get sessionExpired => 'انتهت الجلسة. سجل الدخول مجددا';

  @override
  String get libLoadFailed => 'تعذر تحميل المكتبة';

  @override
  String get scanPrompt => 'افحص جهازك لتحميل المسارات';

  @override
  String get noMusicYet => 'لا توجد موسيقى بعد';

  @override
  String get ytmPromo => 'ملايين الاغاني عبر الانترنت';

  @override
  String get loadMoreHistory => 'تحميل المزيد';

  @override
  String get noRecentSongs => 'لا توجد مسارات حديثة';

  @override
  String get recentEmptyHint => 'شغل موسيقاك وستظهر هنا';

  @override
  String get songInfo => 'معلومات الاغنية';

  @override
  String get reciterStyle => 'اسلوب القارئ';

  @override
  String get learningSpeed => 'سرعة التعلم';

  @override
  String get reciterSpeedDesc => 'ابطئ الحفظ';

  @override
  String get outputHardware => 'عتاد الاخراج';

  @override
  String get resetProfile => 'اعادة الملف';

  @override
  String get reciterDesc => 'ملفات محسنة للصوت';

  @override
  String get sibilanceDesc => 'يتم ترويض الصفير. التقليل غير متوفر';

  @override
  String get compressorTitle => 'ضاغط متعدد النطاقات';

  @override
  String get compressorDesc => 'ضاغط اصلي رباعي النطاقات يروض كل نطاق';

  @override
  String get compressorLimitDesc => 'تحتاج نسبة وهجوم محرك النظام';

  @override
  String get resetStudioDefaults => 'اعادة لضبط الاستوديو';

  @override
  String get studioCompressor => 'ضاغط ديناميكية الاستوديو';

  @override
  String get studioCompressorDesc => 'معالجة ديناميكية بمستوى الاستوديو';

  @override
  String get bytecodeJit => 'بايت كود JIT';

  @override
  String get compileRun => 'ترجمة وتشغيل';

  @override
  String get eelCompiled => 'تمت ترجمة السكربت وتحميله';

  @override
  String get exampleScripts => 'سكربتات مثال';

  @override
  String get eelEditor => 'محرر EEL';

  @override
  String get liveSliders => 'ازرار تحكم حية';

  @override
  String get liveProgDspTitle => 'DSP قابل للبرمجة';

  @override
  String get lyricsEditorTitle => 'محرر الكلمات';

  @override
  String get nowAtLabel => 'الان عند';

  @override
  String get pitchShift => 'طبقة الصوت';

  @override
  String get activeProfile => 'الملف النشط';

  @override
  String get openVdc => 'فتح .vdc';

  @override
  String get refHpProfiles => 'ملفات مرجعية';

  @override
  String get dspViperDdcDemoTitle => 'ملفات تجريبية / مبدئية';

  @override
  String get dspViperDdcDemoNote =>
      'الملفات المضمّنة توضيحية فقط. حمّل ملف .vdc حقيقي للحصول على تصحيح مقاس.';

  @override
  String get bookmarkLabel => 'علامة';

  @override
  String get bookmarkHint => 'العلامات متاحة للمسار الحالي';

  @override
  String get defaultGlobalEq => 'الافتراضي (معادل عام)';

  @override
  String get dspSavedAlbum => 'تم حفظ الاعدادات لهذا الالبوم';

  @override
  String get saveDspAlbum => 'حفظ اعدادات الالبوم';

  @override
  String get playbackTools => 'ادوات التشغيل';

  @override
  String get trackEqOverride => 'تجاوز معادل المسار';

  @override
  String get trackRating => 'تقييم المسار';

  @override
  String get trackVolumeOffset => 'ازاحة صوت المسار';

  @override
  String get bpmXfadeDesc => 'لمزامنة التلاشي. النطاق 40-240';

  @override
  String get rgOff => 'مغلق';

  @override
  String get rgTrack => 'مسار';

  @override
  String get rgAlbum => 'البوم';

  @override
  String get rgAuto => 'تلقائي';

  @override
  String get autoCalibrate => 'معايرة تلقائية';

  @override
  String get noSessionLogs => 'لا توجد سجلات بعد';

  @override
  String get dspInspectorDebug => 'الفاحص والتنقيح';

  @override
  String get bpResolved => 'تم الحل: تم تعطيل التجاوز';

  @override
  String get replayGainTitle => 'تطبيع الصوت ReplayGain';

  @override
  String get appColorSource => 'مصدر اللون';

  @override
  String get importMilk => 'استيراد .milk';

  @override
  String get importJsonViz => 'استيراد مرئي JSON';

  @override
  String get loadJsonVizDesc => 'حمّل اعداد مرئي مخصص';

  @override
  String get loadMilkDesc => 'حمّل ملف Milkdrop';

  @override
  String get npArtworkSwipe => 'تمرير الغلاف';

  @override
  String get npDoubleTap => 'النقر المزدوج';

  @override
  String get selectPlayerTheme => 'اختيار سمة المشغل';

  @override
  String get aboutBlurb => 'مشغل محلي عالي الجودة';

  @override
  String get accentPalette => 'لوحة التمييز';

  @override
  String get ambientGlow => 'توهج محيطي';

  @override
  String get applyTheme => 'تطبيق السمة';

  @override
  String get themeStudio => 'استوديو السمات';

  @override
  String get glowDesc => 'يتوهج مع الغلاف';

  @override
  String get importThemeJson => 'استيراد سمة JSON';

  @override
  String get livePreview => 'معاينة حية';

  @override
  String get pasteThemeJson => 'الصق JSON صالح:';

  @override
  String playAllCount(Object count) {
    return 'تشغيل الكل ($count)';
  }

  @override
  String noResultsFor(Object query) {
    return 'لا نتائج لـ \"$query\"';
  }

  @override
  String selectedCount(Object count) {
    return '$count محدد';
  }

  @override
  String addedToQueue(Object count) {
    return 'تمت اضافة $count الى القائمة';
  }

  @override
  String autoDjAdded(int count) {
    return 'أضاف Auto-DJ عدد $count من المقاطع المشابهة';
  }

  @override
  String get autoDjEmpty => 'لم يتم العثور على مقاطع مشابهة في مكتبتك';

  @override
  String savedToLocal(Object title, Object count) {
    return 'تم حفظ \"$title\" ($count)';
  }

  @override
  String playlistExported(Object count) {
    return 'تم تصدير القائمة ($count).';
  }

  @override
  String queuedForDownload(Object count) {
    return '$count في قائمة التنزيل...';
  }

  @override
  String previewTrackCount(Object count) {
    return '$count مسار';
  }

  @override
  String get unlimited => 'غير محدود';

  @override
  String get invalidNumber => 'أدخل عددًا صحيحًا أكبر من 0';

  @override
  String previewTruncated(Object count) {
    return 'عرض أول $count مطابقة';
  }

  @override
  String get expandPlayer => 'توسيع المشغل';

  @override
  String get dismissPlayer => 'إغلاق المشغل';

  @override
  String get loadMore => 'تحميل المزيد';

  @override
  String get loadingMoreSongs => 'جارٍ تحميل المزيد من الأغاني…';

  @override
  String btCalibrated(Object ms) {
    return 'زمن البلوتوث ${ms}ms';
  }

  @override
  String importedOnline(Object count) {
    return 'تم استيراد $count!';
  }

  @override
  String syncedOnline(Object count) {
    return 'تمت مزامنة $count.';
  }

  @override
  String syncFailed(Object error) {
    return 'فشل: $error';
  }

  @override
  String scanComplete(Object count) {
    return 'اكتمل الفحص: $count.';
  }

  @override
  String loadSongsFailed(Object title) {
    return 'تعذر تحميل اغاني $title';
  }

  @override
  String removedFavorite(Object title) {
    return 'تمت ازالة \"$title\"';
  }

  @override
  String get removeFromFavorites => 'إزالة من المفضلة';

  @override
  String cornerRadiusLabel(Object px) {
    return 'استدارة الزوايا ($px)';
  }

  @override
  String vdcLoaded(Object name) {
    return 'تم تحميل الملف: $name';
  }

  @override
  String vdcFailed(Object error) {
    return 'فشل تحميل .vdc: $error';
  }

  @override
  String conflictsWith(Object name) {
    return 'تعارض مع: $name';
  }

  @override
  String get visualizerStyleLabel => 'نمط المرئي';

  @override
  String get doneAction => 'تم';

  @override
  String get scrobblerSaved => 'تم حفظ البيانات بامان';

  @override
  String get usbPermDenied => 'تم رفض اذن USB';

  @override
  String get hwVolume => 'صوت العتاد';

  @override
  String get ytmDisconnected => 'تم قطع الاتصال';

  @override
  String get allowBackground => 'السماح بالتشغيل في الخلفية';

  @override
  String get totalScrobbles => 'الاجمالي:';

  @override
  String get lastScrobbled => 'الاخير:';

  @override
  String get quickPresets => 'اعدادات سريعة';

  @override
  String get savedProxyPool => 'قائمة محفوظة';

  @override
  String get noProxiesPool => 'لا توجد بروكسيات';

  @override
  String get importProxies => 'استيراد بروكسيات';

  @override
  String get importProxiesDesc => 'استورد قائمتك او الصق سطورا';

  @override
  String get pasteOrPick => 'الصق سطورا او اختر ملفا';

  @override
  String get bypassHostsDesc => 'هذه المضيفات تتصل مباشرة';

  @override
  String get pasteClipboard => 'لصق الحافظة';

  @override
  String get pickFile => 'اختيار ملف';

  @override
  String get importParse => 'استيراد وتحليل';

  @override
  String get importPaste => 'استيراد / لصق';

  @override
  String get sortBySpeed => 'فرز حسب السرعة';

  @override
  String get testingLabel => 'جار الاختبار';

  @override
  String get failedLabel => 'فشل';

  @override
  String get unverifiedLabel => 'غير مؤكد';

  @override
  String get clearAll => 'مسح الكل';

  @override
  String get suggestCreateFailed => 'تعذر انشاء القائمة المقترحة';

  @override
  String get mostCompatible => 'الاكثر توافقا';

  @override
  String get loadTracksFailed => 'تعذر تحميل المسارات';

  @override
  String get noLikedToDownload => 'لا توجد اغاني محببة. زامن اولا';

  @override
  String get fetchingAccount => 'جار جلب القوائم...';

  @override
  String get noAccountPlaylists => 'لا توجد قوائم في مكتبتك';

  @override
  String get selectPlaylistHint => 'اختر قائمة لعرض المسارات';

  @override
  String get signInToSync => 'سجل الدخول للمزامنة';

  @override
  String get suggestedForYou => 'مقترح لك';

  @override
  String get accountPlaylists => 'قوائم الحساب';

  @override
  String get addedPlaylists => 'قوائم مضافة';

  @override
  String get addYtmUrl => 'اضافة رابط قائمة';

  @override
  String get connectYtm => 'ربط يوتيوب ميوزك';

  @override
  String get exportBackup => 'تصدير نسخة';

  @override
  String get importBackup => 'استيراد نسخة';

  @override
  String get backupExportDesc => 'حفظ الكل في JSON';

  @override
  String get backupImportDesc => 'استعادة من ملف JSON';

  @override
  String get backupTooLarge => 'الملف كبير (اقصى 10 م.ب)';

  @override
  String get backupMissing => 'الملف غير موجود';

  @override
  String get backupInvalid => 'صيغة JSON غير صالحة';

  @override
  String get clearCacheReset => 'مسح التخزين المؤقت';

  @override
  String get cookiesCleared => 'تم المسح. جار اعادة التحميل...';

  @override
  String get forceEgypt => 'فرض وضع مصر';

  @override
  String get googleBlockHelp => 'اذا حظر جوجل الدخول الصق الكوكيز:';

  @override
  String get importCookiesToken => 'استيراد الكوكيز يدويا';

  @override
  String get importCookiesManual => 'استيراد الكوكيز';

  @override
  String get loginDetected => 'تم رصد الدخول! اضغط \"تم\".';

  @override
  String get confirmAccount => 'تاكد من الحساب الصحيح ثم اضغط \"تم\".';

  @override
  String get openYtmWebDirect => 'فتح الويب مباشرة';

  @override
  String get openYtWeb => 'فتح يوتيوب ويب';

  @override
  String get completeSignInFirst => 'اكمل الدخول اولا';

  @override
  String get googleTvSignIn => 'الدخول عبر Google TV';

  @override
  String get googleBlockTip => 'تلميح: الصق الكوكيز من متصفحك';

  @override
  String get ipOutsideYtm =>
      'عنوان IP خارج دعم يوتيوب ميوزك ويب. افرض وضع مصر او انتقل الى يوتيوب ويب';

  @override
  String get ytmRestricted => 'يوتيوب ميوزك مقيد في منطقتك';

  @override
  String importedPresetTpl(Object preset, Object name) {
    return 'تم استيراد $preset: $name';
  }

  @override
  String appliedProfileTpl(Object profile, Object name) {
    return 'تم تطبيق $profile: $name';
  }

  @override
  String proxyImported(Object count) {
    return 'تم استيراد $count';
  }

  @override
  String proxyActivated(Object addr) {
    return 'تم تفعيل: $addr';
  }

  @override
  String proxyPresetApplied(Object name, Object host, Object port) {
    return 'تم تطبيق الإعداد المسبق: $name ($host:$port)';
  }

  @override
  String pickFileFailed(Object error) {
    return 'فشل الاختيار: $error';
  }

  @override
  String importPlaylistFailed(Object error) {
    return 'فشل الاستيراد: $error';
  }

  @override
  String fetchingForDownload(Object title) {
    return 'جار جلب \"$title\"...';
  }

  @override
  String suggestedCreated(Object title, Object count) {
    return 'تم انشاء \"$title\" ($count).';
  }

  @override
  String entryAdded(Object count) {
    return '$count - مضافة';
  }

  @override
  String tapToCreate(Object count) {
    return '$count - اضغط للانشاء';
  }

  @override
  String importMatched(Object matched, Object total) {
    return '$matched من $total.';
  }

  @override
  String accountPlaylistCount(Object count) {
    return '$count قائمة';
  }

  @override
  String historyLine(Object count) {
    return 'السجل: $count';
  }

  @override
  String backupExportedTo(Object uri) {
    return 'تم التصدير الى $uri';
  }

  @override
  String tryIdentity(Object name) {
    return 'جرب $name';
  }

  @override
  String clearPoolConfirm(Object count) {
    return 'حذف الـ $count؟';
  }

  @override
  String get playingOnCast => 'يتم البث';

  @override
  String get castConnected => 'متصل';

  @override
  String get resumeAction => 'استئناف';

  @override
  String get notSetLabel => 'غير محدد';

  @override
  String get bookmarkSaved => 'تم حفظ العلامة';

  @override
  String get bookmarkEarly => 'شغل بعد 0:05 للحفظ';

  @override
  String resumeAtTpl(Object time) {
    return 'استئناف عند $time';
  }

  @override
  String get selectAllAction => 'تحديد الكل';

  @override
  String get clearPoolTitle => 'مسح القائمة؟';

  @override
  String get milkRendererDesc => 'عارض Milkdrop';

  @override
  String get includedLabel => 'مشمول';

  @override
  String get noneLabel => 'لا شيء';

  @override
  String queuedFromTitle(Object count, Object title) {
    return '$count من \"$title\" في القائمة...';
  }

  @override
  String allDownloaded(Object title) {
    return 'كل مسارات \"$title\" محملة.';
  }

  @override
  String get hwOutputRouting => 'توجيه العتاد';

  @override
  String get usbDacAttached => 'DAC موصول';

  @override
  String get outputPathDiag => 'تشخيص مسار الاخراج';

  @override
  String get dsdPcmNote => 'ملفات DSD تفك الى PCM';

  @override
  String get targetSampleRate => 'معدل العينات المستهدف';

  @override
  String get targetBitPerfect => 'عمق البت وBit-Perfect';

  @override
  String get trackSourceSpecs => 'مواصفات المصدر';

  @override
  String get liveSignalChain => 'سلسلة الاشارة';

  @override
  String get applyDone => 'تطبيق وتم';

  @override
  String get switchOutputPanel => 'بدل الاخراج من لوحة النظام';

  @override
  String get directBpMode => 'وضع Bit-Perfect المباشر';

  @override
  String get armedLabel => 'مجهز';

  @override
  String get bpGuardrails =>
      'الحماية نشطة: تم تجاوز DSP وReplayGain. استخدم مستوى صوت DAC عند تفعيله.';

  @override
  String get bpChainVerified => 'سلسلة بت-بيرفكت مُتحقّقة';

  @override
  String get bpChainResampled => 'تم كشف إعادة أخذ عينات من النظام';

  @override
  String get bpChainDepthReduced => 'تم تقليل عمق البِت';

  @override
  String get bpChainInactive => 'وضع بت-بيرفكت مُفعّل لكنه غير نشط';

  @override
  String get bpChainNotRequested => 'Bit-Perfect متوقف • لم يتم القياس';

  @override
  String get bpReasonSamplesModified => 'تم تعديل العينات بواسطة DSP';

  @override
  String get bpReasonHalEffect => 'تأثير HAL نشط';

  @override
  String get bpReasonSystemEffect => 'تأثير النظام نشط';

  @override
  String get bpReasonFloatConversion => 'تحويل إلى الفاصلة العائمة';

  @override
  String get bpReasonRateUnknown => 'معدل الإخراج غير معروف';

  @override
  String get bpReasonRateNotVerified => 'معدل الإخراج غير موثق';

  @override
  String get bpReasonDepthUnknown => 'عمق الإخراج غير معروف';

  @override
  String get bpReasonSourceDepthUnknown => 'عمق المصدر غير معروف';

  @override
  String get bpReasonSourceLossy =>
      'مصدر مضغوط بفقدان • لا يمكن الجزم بالبت المثالي';

  @override
  String get bpReasonPrecisionNotPreserved => 'دقة المصدر غير محفوظة';

  @override
  String get bpReasonChannelsRemapped => 'أعاد المستقبل تعيين القنوات';

  @override
  String get bpReasonDopCarrier => 'حامل DoP • بتات العلامة غير مقيسة';

  @override
  String get bpReasonGainUnknown => 'تعذر قراءة كسب البرنامج';

  @override
  String get bpReasonNotExclusive => 'المسار غير حصري';

  @override
  String get bpReasonUnknown => 'غير موثق • السبب غير متاح';

  @override
  String bpMoreEffects(int count) {
    return '+$count تأثيرات إضافية';
  }

  @override
  String get bpDspBypassed => 'تم التجاوز (حاجز البت المثالي)';

  @override
  String get bpDspCleanPath => 'لا يوجد (مسار نظيف)';

  @override
  String get btAudioCodec => 'كودك البلوتوث';

  @override
  String get earbudsConnected => 'السماعات متصلة';

  @override
  String get supportedCodecs => 'الكودكات المدعومة';

  @override
  String get sampleRateLabel => 'معدل العينات';

  @override
  String get btSelectSampleRate => 'اختر معدل العينات';

  @override
  String get btSelectBitDepth => 'اختر عمق البت';

  @override
  String get bitDepthLabel => 'عمق البت';

  @override
  String get ldacQuality => 'جودة LDAC';

  @override
  String get changeBtCodec => 'تغيير الكودك';

  @override
  String get nearbyPermDesc => 'يلزم اذن الاجهزة القريبة';

  @override
  String get grantBtPerm => 'منح الاذن';

  @override
  String get leAudio => 'LE AUDIO';

  @override
  String get lc3Negotiation =>
      'اندرويد يتفاوض على LC3. الكودك والمعدل غير قابلين للضبط';

  @override
  String get connectingBt => 'جار الاتصال...';

  @override
  String get bitPerfectMode => 'وضع Bit-Perfect';

  @override
  String get ytmSessionExpired => 'انتهت جلسة يوتيوب ميوزك. سجل الدخول مجددا.';

  @override
  String get noOnlineMetadata => 'لم يتم العثور على بيانات مطابقة.';

  @override
  String get onlineMetadataApplied => 'تم تطبيق البيانات بنجاح!';

  @override
  String get ytmExplore => 'استكشاف يوتيوب ميوزك';

  @override
  String get couldNotLoadYear => 'تعذر تحميل اغاني هذه السنة';

  @override
  String get studioAudio => 'صوت الاستوديو';

  @override
  String get lyricsLabel => 'الكلمات';

  @override
  String get cloudBackupSync => 'النسخ الاحتياطي والمزامنة';

  @override
  String get cloudStorageStatus => 'حالة التخزين السحابي';

  @override
  String get cloudBackupDesc => 'نسخ مشفر ثنائي الاتجاه بين اجهزتك.';

  @override
  String get whatGetsSynced => 'ما الذي تتم مزامنته';

  @override
  String get cloudSyncFavoritesLabel => 'مزامنة المفضلة';

  @override
  String get cloudSyncFavoritesDesc => 'ارفع واستعد الأغاني المفضلة عبر أجهزتك';

  @override
  String get cloudSyncPlaylistsLabel => 'مزامنة قوائم التشغيل';

  @override
  String get cloudSyncPlaylistsDesc => 'ارفع واستعد قوائم التشغيل عبر أجهزتك';

  @override
  String get syncItemsPrefix => 'المفضلة والقوائم والسجل والبيانات ';

  @override
  String get autoFilterVoiceNotes => 'تصفية تلقائية للرسائل الصوتية';

  @override
  String get autoFilterVoiceNotesDesc =>
      'يتجاهل ملفات واتساب وتيليجرام والتسجيلات.';

  @override
  String get shortAudioFilterDesc => 'تجاهل المقاطع القصيرة والمؤثرات';

  @override
  String get minFileSize => 'الحد الادنى للحجم';

  @override
  String get minFileSizeDesc => 'استبعد المقاطع الصغيرة والملفات التالفة';

  @override
  String get deviceAudioDirectories => 'مجلدات الصوت في الجهاز';

  @override
  String get httpHttps => 'HTTP / HTTPS';

  @override
  String get socks5 => 'SOCKS5';

  @override
  String get scrobblingAnalytics => 'تحليلات السكرابلنغ';

  @override
  String get universalScrobblingEngine => 'محرك سكرابلنغ شامل';

  @override
  String get scrobblingServicesDesc =>
      'متصل بـ Last.fm وListenBrainz وLibre.fm وWebhooks.';

  @override
  String get last7DaysActivity => 'نشاط 7 ايام';

  @override
  String get topScrobbledArtists => 'الفنانون الأكثر استماعاً';

  @override
  String get themeModeLabel => 'وضع السمة';

  @override
  String get amoledLabel => 'AMOLED';

  @override
  String get settingsSearchHint =>
      'جرب البحث عن equalizer او dark mode او proxy او cache.';

  @override
  String get bitPerfectLabel => 'BIT-PERFECT';

  @override
  String get automationRules => 'قواعد الاتمتة';

  @override
  String get automationRulesDesc => 'طبق ملفا تلقائيا عند وقوع حدث.';

  @override
  String get noAutomationRules => 'لا توجد قواعد معدّة.';

  @override
  String get playbackStopsScreenOff => 'هل يتوقف التشغيل عند اطفاء الشاشة؟';

  @override
  String get batteryExemptionDesc =>
      'بعض المصنعين يوقفون التشغيل في الخلفية. امنح استثناء البطارية.';

  @override
  String get deviceGuide => 'دليل الاجهزة';

  @override
  String get sponsorBlockCategoriesLabel => 'فئات SponsorBlock';

  @override
  String get syncedLabel => 'متزامن';

  @override
  String get quickDiscovery => 'اكتشاف سريع';

  @override
  String get ytmSearchDesc => 'ملايين الاغاني بدون اعلانات.';

  @override
  String get popularSearches => 'عمليات بحث شائعة';

  @override
  String get quranMode => 'وضع القرآن';

  @override
  String get managePlaylist => 'ادارة القائمة';

  @override
  String get exportFailedRetry => 'فشل التصدير. حاول مجددا.';

  @override
  String get appliedGraphicEq => 'تم تطبيق منحنى GraphicEq';

  @override
  String get arbitraryResponseEq => 'معادل استجابة حر';

  @override
  String get graphicEqSpec => 'مواصفات GraphicEq';

  @override
  String get fir512 => 'مرشح FIR بـ512';

  @override
  String get linearPhaseFir => 'FIR خطي الطور';

  @override
  String get linearPhaseOnDesc => 'تأخير ثابت وطور دقيق (احتمال رنين مسبق)';

  @override
  String get linearPhaseOffDesc => 'طور أدنى، بدون تأخير إضافي (افتراضي)';

  @override
  String get dopContainer => 'حاوية DoP';

  @override
  String get mbcPerBandTitle => 'ديناميكية لكل نطاق';

  @override
  String get mbcPerBandSubtitle =>
      'العتبة والنسبة وكسب التعويض لكل نطاق من نطاقات LR4 الأربعة.';

  @override
  String get mbcBandLow => 'النطاق 1 · منخفض';

  @override
  String get mbcBandLowMid => 'النطاق 2 · متوسط-منخفض';

  @override
  String get mbcBandHighMid => 'النطاق 3 · متوسط-مرتفع';

  @override
  String get mbcBandHigh => 'النطاق 4 · مرتفع';

  @override
  String get applyCurve => 'تطبيق المنحنى';

  @override
  String get presetAcousticTargets => 'اهداف صوتية';

  @override
  String get devOptionsBtCodec => 'يفتح خيارات المطور -> كودك البلوتوث';

  @override
  String get autoEqDatabase => 'قاعدة بيانات AutoEQ 2.0';

  @override
  String autoEqProfilesSubtitle(int count) {
    return '$count ملف تعريف · حدودي (تردد/Q/مكسب)';
  }

  @override
  String get noHpMatch => 'لا توجد ملفات مطابقة';

  @override
  String get dspReportCopied => 'تم نسخ تقرير DSP!';

  @override
  String get dspInspectorDesc => 'تنقيح محرك الصوت وDSP';

  @override
  String get activeAudioStages => 'المراحل النشطة';

  @override
  String get noDspStages => 'لا توجد مراحل من المحرك.';

  @override
  String get dolbyHijackDesc =>
      'Dolby Atmos يسيطر على جلسة HAL. بدل الى OEM او عطل Dolby.';

  @override
  String get switchedToOem => 'تم التبديل الى OEM. اعد تشغيل المسار.';

  @override
  String get switchPrefFailed => 'فشل التبديل - غيّره من الاعدادات -> الصوت';

  @override
  String get fixSwitchOem => 'الحل: التبديل الى OEM';

  @override
  String get retryingHal => 'جار اعادة محاولة HAL... شغل مسارا';

  @override
  String get retryAttach => 'اعادة المحاولة';

  @override
  String get placeLrcHint => 'ضع ملف .lrc بجانب المسار او ادمج الكلمات.';

  @override
  String get searchLyrics => 'البحث عن الكلمات';

  @override
  String get queueEmpty => 'قائمة الانتظار فارغة';

  @override
  String get skipAction => 'تخطي';

  @override
  String get onboardingHeading => 'موسيقاك وخصوصيتك';

  @override
  String get onboardingPrivacyDesc => 'تشغيل محلي 100%. بلا حسابات او سحابة.';

  @override
  String get onboardingPowerful => 'تشغيل قوي';

  @override
  String get onboardingPowerfulDesc =>
      'معادل 10 نطاقات وتلاشي وتشغيل متصل ومؤقت.';

  @override
  String get onboardingThemes => '4 سمات للمشغل';

  @override
  String get onboardingBeautiful => 'جميل وشخصي';

  @override
  String get onboardingBeautifulDesc => 'الوان ديناميكية من الغلاف و4 سمات.';

  @override
  String get artworkWall => 'جدار الاغلفة';

  @override
  String get noAlbumsFound => 'لا توجد البومات';

  @override
  String get listeningStats => 'احصائيات الاستماع';

  @override
  String get audioQualityTiers => 'مستويات الجودة';

  @override
  String get noPlayHistory => 'لا يوجد سجل بعد. استمع للموسيقى!';

  @override
  String get downloadsLabel => 'التنزيلات';

  @override
  String get noMusicIndexed => 'لا توجد ملفات مفهرسة';

  @override
  String get parentDirectory => 'المجلد الاعلى';

  @override
  String get folderEmpty => 'المجلد فارغ';

  @override
  String get otherGenres => 'انواع اخرى';

  @override
  String get couldNotLoadGenre => 'تعذر تحميل اغاني النوع';

  @override
  String get syncAcrossDevices => 'زامن مفضلاتك وقوائمك';

  @override
  String get continueWithGoogle => 'المتابعة عبر Google';

  @override
  String get orWithEmail => 'او بالبريد';

  @override
  String get enterEmailFirst => 'ادخل بريدك اولا';

  @override
  String get forgotPassword => 'هل نسيت كلمة المرور؟';

  @override
  String get signInGoogleTv => 'تسجيل الدخول عبر Google TV';

  @override
  String get noCaptchaDesc => 'بدون كابتشا - وافق من جهاز اخر';

  @override
  String get tryAgain => 'حاول مجددا';

  @override
  String get oauthStep1 => '1. افتح هذا العنوان:';

  @override
  String get oauthStep2 => '2. ادخل هذا الرمز:';

  @override
  String get copyCode => 'نسخ الرمز';

  @override
  String get waitingApproval => 'في انتظار الموافقة...';

  @override
  String get aboutArtist => 'عن الفنان';

  @override
  String get openingYtmTrack => 'جار فتح مسار يوتيوب ميوزك...';

  @override
  String get formatNotSupported => 'الصيغة غير مدعومة';

  @override
  String get waveformLabel => 'الموجة';

  @override
  String get usbBpFailed => 'تعذر بدء البث USB bit-perfect (DAC غير مدعوم).';

  @override
  String get cloudSyncItemsDesc =>
      'تتم مزامنة المفضلة والقوائم والسجل في الاتجاهين. تبقى الاعدادات على هذا الجهاز.';

  @override
  String get dspCopyJsonReport => 'نسخ تقرير JSON';

  @override
  String get dspRefreshStatus => 'تحديث الحالة';

  @override
  String dspActiveEffectsCount(int count) {
    return '$count نشط';
  }

  @override
  String get dspBitPerfectDirectPassThrough => 'تمرير مباشر بت-بيرفكت';

  @override
  String dspAudioEffectSessionActive(int sessionId) {
    return 'جلسة AudioEffect نشطة (#$sessionId)';
  }

  @override
  String get dspSessionPendingPlayTrack =>
      'الجلسة معلّقة — شغّل مقطعًا للاتصال';

  @override
  String get dspHalDetachedDolbyNativeDsp =>
      'HAL منفصل (Dolby) — DSP المدمج نشط';

  @override
  String get dspAudioEffectSessionDetached => 'جلسة AudioEffect منفصلة';

  @override
  String get dspStatusBypassed => 'متجاوز';

  @override
  String get dspStatusAttached => 'متصل';

  @override
  String get dspStatusPending => 'معلّق';

  @override
  String get dspStatusHalOff => 'HAL غير نشط';

  @override
  String get dspStatusDetached => 'منفصل';

  @override
  String get dspStatusDegraded => 'متدهور';

  @override
  String get dspStageStatusActive => 'نشط';

  @override
  String get dspStageStatusOff => 'متوقف';

  @override
  String get dspStatDspEngine => 'محرك DSP';

  @override
  String get dspStatDspEngineNative => 'C++ و HAL';

  @override
  String get dspStatDspEngineAndroid => 'HAL أندرويد';

  @override
  String get dspStatDspPreference => 'تفضيل DSP';

  @override
  String get dspStatNative => 'مدمج';

  @override
  String get dspStatMasterEq => 'المعادل الرئيسي';

  @override
  String get dspStatMasterDsp => 'DSP الرئيسي';

  @override
  String get dspStatOn => 'مفعّل';

  @override
  String get dspStatOff => 'معطّل';

  @override
  String get dspStatOemAudioAlert => 'تنبيه صوت OEM';

  @override
  String get dspStatDetected => 'تم الاكتشاف';

  @override
  String get dspStatOutputTarget => 'مخرج الهدف';

  @override
  String dspStatOutputFormat(int rate, int bits) {
    return '$rate هرتز / $bits بت';
  }

  @override
  String dspStatChipLabel(String label) {
    return '$label: ';
  }

  @override
  String get exportBackupDialogTitle => 'تصدير نسخة JSON';

  @override
  String exportFailedWithError(String error) {
    return 'فشل التصدير: $error';
  }

  @override
  String importFailedWithError(String error) {
    return 'فشل الاستيراد: $error';
  }

  @override
  String confirmFavoritesCount(int count) {
    return '• المفضلة: $count';
  }

  @override
  String confirmPlaylistsCount(int count) {
    return '• قوائم التشغيل: $count';
  }

  @override
  String confirmHistoryCount(int count) {
    return '• السجل: $count';
  }

  @override
  String confirmSettingsValue(String value) {
    return '• الإعدادات: $value';
  }

  @override
  String restoredFavoritesCount(int count) {
    return '• المفضلة المستعادة: $count';
  }

  @override
  String restoredPlaylistsCount(int count) {
    return '• قوائم التشغيل المستعادة: $count';
  }

  @override
  String restoredHistoryCount(int count) {
    return '• سجلات الاستماع المستعادة: $count';
  }

  @override
  String restoredSettingsKeys(int count) {
    return '• الإعدادات المستعادة: $count مفتاح';
  }

  @override
  String restoredExcludedFoldersCount(int count) {
    return '• المجلدات المستبعدة المستعادة: $count';
  }

  @override
  String unmatchedPathsWarning(int count) {
    return '⚠️ تعذر مطابقة $count من مسارات الأغاني في مكتبتك الحالية.';
  }

  @override
  String settingsHeaderTagline(String version) {
    return 'Pulsr v$version • تجربة موسيقية لعشاق الصوت';
  }

  @override
  String settingsHeaderTaglineShort(String version) {
    return 'Pulsr v$version • محرّك صوتي احترافي';
  }

  @override
  String get settingsSearchPlaceholder => 'ابحث في الإعدادات والصوت والمظهر...';

  @override
  String get settingsCategoryAudioSubtitle =>
      'المُعادل، DSP، الدقة العالية، ReplayGain';

  @override
  String get settingsCategoryPlaybackSubtitle =>
      'الانتقال، التشغيل المتصل، مؤقت النوم، التخطي';

  @override
  String get settingsCategoryAppearanceSubtitle =>
      'وضع السمة، ألوان التمييز، المُصوّر';

  @override
  String get settingsCategoryGesturesSubtitle =>
      'سحب المشغّل المصغّر، النقر المزدوج على الغلاف';

  @override
  String get settingsCategoryProfiles => 'الملفات والقواعد';

  @override
  String get settingsCategoryProfilesSubtitle => 'ربط أجهزة DAC وقواعد التشغيل';

  @override
  String get settingsCategoryLibrarySubtitle =>
      'المجلدات، الوسائط المخفية، مرشّح المدة';

  @override
  String get settingsCategoryOnline => 'الشبكة ويوتيوب';

  @override
  String get settingsCategoryOnlineSubtitle =>
      'جودة الصوت، ذاكرة البث، البروكسي';

  @override
  String get settingsCategoryStorageSubtitle =>
      'استخدام القرص، الأغلفة المخزّنة، التنظيف';

  @override
  String get settingsCategoryPrivacy => 'الخصوصية والنسخ الاحتياطي';

  @override
  String get settingsCategoryPrivacySubtitle =>
      'ضمان العمل دون اتصال، التسجيل، النسخ الاحتياطي';

  @override
  String get settingsCategoryAbout => 'حول';

  @override
  String settingsCategoryAboutSubtitle(String version) {
    return 'الإصدار $version، التراخيص، المواصفات';
  }

  @override
  String get settingsCategoryAppearance => 'المظهر';

  @override
  String get settingsAutomationTitle => 'الأتمتة';

  @override
  String get settingsSmartAudioSectionSubtitle =>
      'تصحيح تلقائي لسماعات الرأس وأفضل جودة إخراج';

  @override
  String get settingsQuranModeSubtitle =>
      'معادل صوتي للترتيل، أجواء المسجد، سرعة الحفظ';

  @override
  String get settingsDeviceProfilesSectionSubtitle =>
      'ربط ملفات DAC وبلوتوث لكل مخرج';

  @override
  String get settingsAutomationSectionSubtitle =>
      'تفعيل الملفات تلقائياً عند أحداث الأجهزة';

  @override
  String get settingsAutomationTileSubtitle =>
      'تطبيق الملفات عند توصيل السماعات أو البلوتوث أو الشحن';

  @override
  String get settingsStorageSectionSubtitle =>
      'إدارة استخدام القرص وذاكرة الصوت المؤقتة';

  @override
  String get settingsAboutSectionSubtitle =>
      'معلومات الإصدار والتراخيص والبنية';

  @override
  String settingsAboutVersionSubtitle(String version) {
    return 'الإصدار $version • محرّك صوتي احترافي مفتوح المصدر';
  }

  @override
  String get settingsAppearanceSectionSubtitle =>
      'السمة، ألوان التمييز، المُصوّر ومظهر المشغّل';

  @override
  String get settingsAutoDarkModeTitle => 'الوضع الداكن التلقائي حسب الوقت';

  @override
  String get settingsAutoDarkModeSubtitle =>
      'اتّبع جدولاً من 7 مساءً حتى 6 صباحاً';

  @override
  String get settingsHighContrastTitle => 'تباين عالٍ';

  @override
  String get settingsHighContrastSubtitle =>
      'زيد التباين بلوحة ألوان مناسبة لـ AMOLED';

  @override
  String get settingsDimWhitePointTitle => 'تعتيم النقطة البيضاء';

  @override
  String get settingsDimWhitePointSubtitle =>
      'تخفيف النص الساطع لتسهيل الاستماع ليلًا';

  @override
  String get settingsReduceMotionTitle => 'تقليل الحركة';

  @override
  String get settingsReduceMotionSubtitle =>
      'تشغيل الحركات فورًا بدلًا من انتقالها التدريجي';

  @override
  String get settingsHapticsTitle => 'الاستجابة اللمسية';

  @override
  String get settingsHapticsSubtitle =>
      'الاهتزاز عند اللمس والإيماءات في جميع أنحاء التطبيق';

  @override
  String get settingsLiquidGlassTitle => 'صبغة الزجاج السائل';

  @override
  String get settingsLiquidGlassSubtitle =>
      'اضبط الانكسار بين الوضوح الفائق (0٪) والتلوين (100٪)';

  @override
  String get settingsBadgeStyle => 'النمط';

  @override
  String get settingsBadgeDsp => 'DSP';

  @override
  String get settingsBadgePalette => 'اللوحة';

  @override
  String get settingsGesturesSectionSubtitle =>
      'اضبط إيماءات السحب والنقر المزدوج في المشغّل المصغّر والغلاف';

  @override
  String get settingsLibrarySectionSubtitle =>
      'فهرسة الوسائط وقواعد الاستبعاد والتنظيف';

  @override
  String get settingsOnlineSectionSubtitle =>
      'البث والتنزيلات وتوجيه البروكسي وإعدادات الجودة';

  @override
  String get settingsTapToManage => 'انقر للإدارة';

  @override
  String get settingsBadgeConnected => 'متصل';

  @override
  String get settingsDownloadsSubtitle =>
      'عرض وإدارة المسارات والتنزيلات دون اتصال';

  @override
  String get settingsProxyEnabled => 'ممكّن';

  @override
  String get settingsProxyDisabledHint => 'معطّل • انقر لإعداد HTTP / SOCKS5';

  @override
  String get settingsPrivacySectionSubtitle =>
      'سيادة البيانات والنسخ الاحتياطي وتكامل خدمات التسجيل';

  @override
  String get settingsScrobblingTitle => 'التسجيل (Last.fm وListenBrainz)';

  @override
  String get settingsScrobblingSubtitle =>
      'التسجيل المباشر عبر API وبث بيانات التشغيل';

  @override
  String get settingsScrobbleStatsTitle => 'إحصاءات التسجيل';

  @override
  String get settingsScrobbleStatsSubtitle =>
      'سجل الاستماع ونظرة تحليلية على التسجيل';

  @override
  String get settingsCloudBackupDashboard => 'لوحة النسخ الاحتياطي السحابي';

  @override
  String get settingsCloudBackupDashboardSubtitle =>
      'إدارة الأجهزة المتزامنة ولقطات النسخ الاحتياطي السحابي';

  @override
  String settingsNoSettingsFound(String query) {
    return 'لا توجد إعدادات مطابقة لـ \"$query\"';
  }

  @override
  String get settingsCloudSyncCompleted =>
      'اكتمل النسخ الاحتياطي والمزامنة السحابية!';

  @override
  String get settingsCloudSyncFailed =>
      'فشلت المزامنة. تحقّق من اتصال الإنترنت.';

  @override
  String get settingsNeverLabel => 'أبداً';

  @override
  String get settingsSyncing => 'جارٍ المزامنة...';

  @override
  String get settingsAddCustomFolder => 'إضافة مجلد مخصّص';

  @override
  String get settingsRescanningLibrary => 'جارٍ إعادة فحص المكتبة…';

  @override
  String get settingsApplyRescanLibrary => 'تطبيق وإعادة فحص المكتبة';

  @override
  String settingsLibraryUpdated(int count) {
    return 'تم تحديث المكتبة! تم تحميل $count مساراً.';
  }

  @override
  String settingsHiddenCount(int count) {
    return '$count مخفي';
  }

  @override
  String get settingsSearchDirectoriesHint =>
      'ابحث في المجلدات بالاسم أو المسار...';

  @override
  String settingsNoDirectoriesMatch(String query) {
    return 'لا توجد مجلدات مطابقة لـ $query';
  }

  @override
  String get settingsNoAudioFolders =>
      'لم يتم العثور على مجلدات صوتية بعد. افحص مساحة التخزين.';

  @override
  String get settingsUnhide => 'إظهار';

  @override
  String get settingsHide => 'إخفاء';

  @override
  String settingsPlaysCount(int count) {
    return '$count تشغيلات';
  }

  @override
  String settingsManufacturerBackgroundGuide(String manufacturer) {
    return 'دليل الخلفية لـ $manufacturer';
  }

  @override
  String settingsAggressiveBatteryGuide(String url) {
    return 'يشتهر مصنّع جهازك بإيقاف العمليات في الخلفية بقوة.\n\nزر $url لضبط شاشة القفل وإعدادات البطارية.';
  }

  @override
  String settingsApplyProfileName(String name) {
    return 'تطبيق: $name';
  }

  @override
  String get settingsArabicNative => 'العربية (من اليمين لليسار)';

  @override
  String get settingsArtworkSwipeDisabled => 'معطّل';

  @override
  String get settingsArtworkSwipeIgnoreDesc =>
      'تجاهل السحب الأفقي على غلاف الألبوم';

  @override
  String get settingsArtworkSwipeNextPrev => 'المسار التالي / السابق';

  @override
  String get settingsArtworkSwipeNextPrevDesc =>
      'اسحب لليسار للمسار التالي، ولليمين للسابق';

  @override
  String get settingsAudioNormalization => 'تطبيع الصوت';

  @override
  String get settingsAudioNormalizationSubtitle =>
      'وحّد مستوى الصوت للمسارات بدون وسوم ReplayGain';

  @override
  String get settingsAudioOutputDevice => 'جهاز إخراج الصوت';

  @override
  String get settingsAuthenticationOptional => 'المصادقة (اختياري)';

  @override
  String get settingsBitPerfectBtUnavailable =>
      'غير متاح: البلوتوث يعيد الترميز — استخدم USB / DAC سلكي';

  @override
  String get settingsBitPerfectUsb => 'تمرير USB بت مثالي';

  @override
  String get settingsBitPerfectUsbDesc =>
      'بث مباشر إلى USB / DAC سلكي (يتجاوز مُعيد أخذ العينات في أندرويد)';

  @override
  String get settingsBluetoothCodecTitle => 'ترميز البلوتوث';

  @override
  String get settingsBluetoothCodecFallback => 'صوت بلوتوث قياسي';

  @override
  String get settingsBluetoothCodecUnknown => 'تفاصيل الترميز غير متاحة';

  @override
  String settingsBluetoothCodecHigh(String codec) {
    return 'ترميز عالي الجودة: $codec';
  }

  @override
  String settingsBluetoothCodecLow(String codec) {
    return '$codec — لأفضل جودة استخدم LDAC أو aptX HD/Adaptive أو LE Audio';
  }

  @override
  String get settingsBluetoothLeAudio => 'صوت LE';

  @override
  String get settingsBluetoothHiRes => 'بلوتوث عالي الدقة (أفضل جهد)';

  @override
  String get settingsBluetoothHiResDesc =>
      'يبقي مسار float مُفعّلاً، ويطبّق الـ dither بعمق الترميز، ويطابق معدل الترميز. يحسّن الجودة، لكن البلوتوث ضاغط ولا يمكن أن يكون مطابقًا بتًا ببت';

  @override
  String get settingsBpmSyncCrossfade => 'انتقال متزامن مع BPM';

  @override
  String get settingsBpmSyncCrossfadeDesc =>
      'يضبط مدة الانتقال على أقرب 2/4/8/16/32 نبضة من المسار القادم عند معرفة BPM (يُضبط لكل مسار في معلومات الأغنية)؛ وإلا تُستخدم المدة المُعدّة';

  @override
  String get settingsBypassDspBitPerfect => 'تجاوز DSP في الوضع بت المثالي';

  @override
  String get settingsBypassDspBitPerfectDesc =>
      'يتجاوز المعادل والمُجسّم لإرسال تدفّق صوتي نقي دون تلوين إلى DAC';

  @override
  String get settingsBypassList => 'قائمة التجاوز (مفصولة بفواصل)';

  @override
  String get settingsCalibrateBtLatency => 'معايرة زمن استجابة البلوتوث';

  @override
  String settingsCalibrateBtLatencySubtitle(int ms) {
    return 'إزاحة الكشف التلقائي (حالياً $ms مللي ثانية)';
  }

  @override
  String get settingsCastFailed => 'فشل البث';

  @override
  String settingsCastingTitle(String title) {
    return 'جارٍ بث $title';
  }

  @override
  String settingsCastingTo(String device) {
    return 'جارٍ البث إلى $device';
  }

  @override
  String get settingsCastNoSdkDesc =>
      'تتطلب جلسات Cast حزمة SDK الخاصة بـ Play Services (في إصدارات dev/ytm فقط). يظهر هنا اكتشاف الأجهزة.';

  @override
  String get settingsCastSdkDesc =>
      'يستخدم مستقبل الوسائط الافتراضي من Google. تُقدَّم الملفات المحلية عبر شبكتك المحلية؛ وتُبثّ الأغلفة/الروابط البعيدة مباشرة.';

  @override
  String get settingsColorSourceArtwork => 'غلاف الألبوم';

  @override
  String get settingsColorSourceArtworkDesc =>
      'يكيّف الألوان من غلاف المسار الحالي (يتغيّر لكل أغنية)';

  @override
  String get settingsColorSourceCustom => 'تمييز مخصّص';

  @override
  String get settingsColorSourceCustomDesc =>
      'استخدم لون التمييز الثابت الذي تختاره في الإعدادات';

  @override
  String get settingsColorSourceSystemDesc =>
      'اتّبع لوحة خلفية النظام في Android 12+ • يعود إلى غلاف الألبوم في الأجهزة الأقدم';

  @override
  String get settingsColorSourceWallpaper => 'Material You (خلفية الشاشة)';

  @override
  String settingsConnectedAs(String name) {
    return 'متصل باسم: $name\n\nأدِر حساب YouTube Music أو افصل الاتصال بهذا الجهاز.';
  }

  @override
  String get settingsConnectedDeviceQuality => 'الجهاز المتصل وجودة الصوت';

  @override
  String get settingsConnectionFailed => 'فشل الاتصال';

  @override
  String get settingsConnectionSuccessful => 'نجح الاتصال';

  @override
  String get settingsDacVoicing => 'طابع محوّل DAC';

  @override
  String get settingsDacVoicingDesc =>
      'يحاكي مرشِّح الاسترجاع الاختياري والتوافقيات الزوجية في محوّل DAC الراقي. يضيف تأخيرًا عند التشغيل؛ والإيقاف لا يغيّر الإشارة.';

  @override
  String get settingsDacVoicingSharp => 'حادة';

  @override
  String get settingsDacVoicingSlow => 'بطيئة';

  @override
  String get settingsDacVoicingMinPhase => 'أقل طور';

  @override
  String get settingsDacVoicingAmount => 'الدفء';

  @override
  String get settingsDacVoicingAmountDesc => 'مستوى التوافقيات الزوجية';

  @override
  String get settingsDacNoUacVolume => 'لا يوفّر DAC تحكّماً بمستوى صوت UAC';

  @override
  String get settingsDisableBitPerfectBypass => 'تعطيل تجاوز الوضع بت المثالي';

  @override
  String get settingsDisabledBadge => 'معطّل';

  @override
  String get settingsDoubleTapDisabled => 'معطّل';

  @override
  String get settingsDoubleTapFavoriteDesc =>
      'أضف الأغنية النشطة إلى المفضّلة أو أزلها';

  @override
  String get settingsDoubleTapIgnoreDesc => 'تجاهل إيماءة النقر المزدوج';

  @override
  String get settingsDoubleTapLyricsDesc =>
      'أظهر أو أخفِ تراكب الكلمات المتزامنة';

  @override
  String get settingsDoubleTapToggleFavorite => 'تبديل المفضّلة';

  @override
  String get settingsDoubleTapToggleLyrics => 'تبديل تراكب الكلمات';

  @override
  String get settingsDspAutoDesc =>
      'تجاوز مؤثرات المصنّع تلقائياً عند تفعيل DSP';

  @override
  String get settingsDspInspectorDesc =>
      'افحص مراحل DSP النشطة ومؤثرات HAL وحالة المحرّك';

  @override
  String get settingsDspNativeDesc =>
      'DSP أصلي آني بدقة 64 بت وبزمن استجابة صفري';

  @override
  String get settingsDspOemDesc =>
      'مؤثرات صوتية على مستوى النظام/المصنّع (Dolby وDirac وغيرها)';

  @override
  String get settingsDuckLevel => 'مستوى الخفض';

  @override
  String get settingsDuckOnNavigation => 'خفض الصوت عند التنقّل';

  @override
  String get settingsDuckOnNavigationSubtitle =>
      'اخفض الموسيقى بدل إيقافها مؤقتاً عند التنبيهات';

  @override
  String get settingsDvcDesc =>
      'يثبّت تدفّق وسائط أندرويد على الحد الأقصى ويطبّق الصوت في مسار DSP العائم، لمدى ديناميكي أعلى وتشويش أقل عند الصوت المنخفض. غير متاح أثناء التشغيل بت المثالي وعلى مسار إخراج AAudio المباشر';

  @override
  String get settingsDvcTitle => 'تحكّم مباشر بمستوى الصوت (DVC)';

  @override
  String get settingsEnableBitPerfectFirst => 'فعّل تمرير USB بت مثالي أولاً';

  @override
  String get settingsEnglishNative => 'الإنجليزية (أمريكي/بريطاني)';

  @override
  String get settingsEnterProxyHost => 'يرجى إدخال مضيف البروكسي';

  @override
  String get settingsExclusiveUsb => 'واجهة USB حصرية';

  @override
  String get settingsExclusiveUsbDesc =>
      'يحجز واجهة AudioStreaming عندما يحرّرها مشغّل النواة. غير قسري: لا يفصل مشغّل صوت أندرويد أبداً';

  @override
  String get settingsExportSessionLogs => 'تصدير سجلات جلسة الصوت';

  @override
  String get settingsExportSessionLogsDesc =>
      'شارك سجل JSONL على الجهاز لجلسات التشغيل الأخيرة';

  @override
  String get settingsExtendedSpeedRange => 'نطاق سرعة موسّع';

  @override
  String get settingsExtendedSpeedRangeSubtitle =>
      'اسمح بسرعة تشغيل من 0.1x إلى 8.0x (الافتراضي 0.25x–4.0x)';

  @override
  String get settingsFloatDspDesc =>
      'الدقة العالية أولاً: يغذّي سلسلة DSP الأصلية بعينات float32 للحفاظ على عمق المصادر 24/32 بت (المحتوى 16 بت غير متأثر). الأجهزة غير المدعومة تتراجع بأمان إلى 16 بت. عند الإيقاف: تُخفَّض مصادر 24/32 بت إلى 16 بت على هذا المسار.';

  @override
  String get settingsFloatDspPath => 'مسار DSP عائم 24/32 بت';

  @override
  String get settingsGoogleCast => 'Google Cast';

  @override
  String get settingsHardwareAudioOutput => 'إخراج الصوت العتادي';

  @override
  String get settingsHedgedStreaming => 'بث احتياطي';

  @override
  String get settingsHedgedStreamingSubtitle =>
      'سابِق بين محلّلين واختر أسرع رابط';

  @override
  String get settingsHttpLabel => 'HTTP';

  @override
  String get settingsImportPasteProxies => 'استيراد / لصق البروكسيات';

  @override
  String get settingsInteractionLabel => 'تنبيهات التفاعل';

  @override
  String get settingsInternalUsbDac => 'داخلي / DAC USB';

  @override
  String get settingsIntroLabel => 'المقدمات / الفواصل';

  @override
  String get settingsInvalidPort => 'منفذ غير صالح (1-65535)';

  @override
  String settingsLatencyMs(int ms) {
    return 'زمن الاستجابة: $ms مللي ثانية';
  }

  @override
  String get settingsLeaveBlankAuth => 'اتركه فارغاً إذا لم تكن هناك مصادقة';

  @override
  String get settingsLowerVolume => 'خفض مستوى صوت التشغيل';

  @override
  String get settingsManageYtm => 'إدارة YouTube Music';

  @override
  String get settingsMasterAudioEngine => 'محرّك الصوت الرئيسي';

  @override
  String get settingsNoneSelectedAutoSkip =>
      'لم يتم تحديد أي منها — التخطّي التلقائي معطّل';

  @override
  String get settingsNonMusicLabel => 'مقاطع غير موسيقية';

  @override
  String get settingsNotAvailablePlatform => 'غير متاح على هذه المنصّة';

  @override
  String get settingsNotDetectable => 'غير قابل للكشف على هذه المنصّة';

  @override
  String get settingsNothingToCast => 'لا يوجد شيء قيد التشغيل للبث';

  @override
  String get settingsOutputAudioQuality => 'الإخراج وجودة الصوت';

  @override
  String settingsOutputDeviceConfigHint(int rate, int bits) {
    return 'انقر لإعداد جهاز الإخراج • معدّل العينات ($rate kHz) • عمق البت ($bits بت)';
  }

  @override
  String get settingsOutroLabel => 'الختام / بطاقات النهاية';

  @override
  String get settingsPasswordLabel => 'كلمة المرور';

  @override
  String get settingsPerAlbumEqMemory => 'ذاكرة المعادل لكل ألبوم';

  @override
  String get settingsPerAlbumEqMemorySubtitle =>
      'استعادة لقطة المعادل لكل ألبوم/فنان';

  @override
  String get settingsPerTrackFormatDesc =>
      'الدقة العالية أولاً: يطلب معدّل العينات/عمق البت الأصلي لكل مسار من جهاز الإخراج (محدود بالجهاز). يحتفظ الوضع بت المثالي بصيغته الحصرية. عند اختلاف المعدّل عن معدّل المِزج تُعاد العيّنة داخل التطبيق قبل معالجة DSP وليس بواسطة أندرويد بعدها. أوقفه لاستخدام صيغة يدوية واحدة';

  @override
  String get settingsPerTrackFormatNegotiation =>
      'التفاوض على صيغة الإخراج لكل مسار';

  @override
  String get settingsPortHint => 'مثلاً 8080';

  @override
  String get settingsPortLabel => 'المنفذ';

  @override
  String get settingsPreampWithoutRg => 'مضخّم أولي (بدون وسم RG)';

  @override
  String get settingsPreampWithRg => 'مضخّم أولي (مع وسم RG)';

  @override
  String get settingsPrivacyControlBody =>
      'يمكن تعطيل المزامنة السحابية والبيانات الوصفية البعيدة. تُخزَّن قواعد الأتمتة وملفات الأجهزة محلياً.';

  @override
  String get settingsPrivacyControlTitle => 'أنت من يتحكّم';

  @override
  String get settingsPrivacyNoTrackersBody =>
      'إصدارات Pure (متجر Play) تأتي دون صلاحية INTERNET أو حزم تحليلات أو معرّفات إعلانية.';

  @override
  String get settingsPrivacyNoTrackersTitle => 'لا متعقّبات في Pure';

  @override
  String get settingsPrivacyOfflineBody =>
      'مكتبتك والتشغيل والإعدادات على هذا الجهاز. لا يُرفع شيء إلا إذا سجّلت الدخول للمزامنة السحابية.';

  @override
  String get settingsPrivacyOfflineTitle => 'العمل دون اتصال أولاً';

  @override
  String get settingsPrivacyPermissionsBody =>
      'يُستخدم الوصول إلى التخزين/الوسائط فقط لفحص وتشغيل صوتك المحلي. ويُطلب الوصول إلى البلوتوث والإشعارات فقط لميزات الصوت المتصل وعناصر التحكم بالتشغيل.';

  @override
  String get settingsPrivacyPermissionsTitle => 'الأذونات محدّدة الغرض';

  @override
  String get settingsProxyActiveDesc => 'توجَّه الحركة عبر البروكسي المُعدّ';

  @override
  String get settingsProxyHttpDesc =>
      'يوجّه حركة الويب القياسية HTTP وHTTPS واستخراج البث.';

  @override
  String get settingsProxyInactiveDesc => 'اتصال مباشر (البروكسي معطّل)';

  @override
  String get settingsProxySocksDesc =>
      'يوجّه حزم الشبكة عبر SOCKS5 (موصى به لـ Tor وClash وShadowsocks). ملاحظة: يُطبَّق SOCKS5 على طبقة البث الأصلية؛ وتعود استدعاءات Dart داخل التطبيق (البحث، الأغلفة، الكلمات) إلى DIRECT عند تفعيل SOCKS5.';

  @override
  String get settingsQualityHigh => 'عالية (~160+ kbps • الأفضل)';

  @override
  String get settingsQualityHighDownloadDesc =>
      'ملفات صوتية بأعلى جودة (~160+ kbps M4A)';

  @override
  String get settingsQualityHighStreamDesc =>
      'أعلى معدّل بت متاح (~160+ kbps) لصوت نقي';

  @override
  String get settingsQualityLow => 'منخفضة (~64 kbps • موفّر البيانات)';

  @override
  String get settingsQualityLowDownloadDesc => 'أصغر حجم ملف (~64 kbps)';

  @override
  String get settingsQualityLowStreamDesc =>
      'استهلاك بيانات أقل (~64 kbps) للاتصالات البطيئة';

  @override
  String get settingsQualityMedium => 'متوسطة (~128 kbps)';

  @override
  String get settingsQualityMediumDownloadDesc =>
      'حجم وجودة قياسيان (~128 kbps M4A)';

  @override
  String get settingsQualityMediumStreamDesc =>
      'معدّل بت قياسي (~128 kbps) مع استهلاك متوازن للبيانات';

  @override
  String get settingsRaiseVolume => 'رفع مستوى صوت التشغيل';

  @override
  String get settingsRemoveProxy => 'إزالة البروكسي';

  @override
  String get settingsReplayGainDesc =>
      'ربح المسار/الألبوم من الوسوم، يُطبَّق أثناء التشغيل';

  @override
  String get settingsRequiresUacDac =>
      'يتطلب DAC من نوع UAC مع تحكّم بمستوى الصوت';

  @override
  String get settingsResamplerFast => 'سريع (خطي)';

  @override
  String get settingsResamplerHigh => 'عالٍ (32 منقّحاً)';

  @override
  String get settingsResamplerQuality => 'جودة مُعيد أخذ العينات';

  @override
  String get settingsResamplerQualityDesc =>
      'يتولى Android تحويل معدل العينات أثناء التشغيل. إعدادات جودة sinc الأصلية غير متاحة لمسار الإخراج هذا.';

  @override
  String get settingsResamplerStandard => 'قياسي (16 منقّحاً)';

  @override
  String get settingsResamplerUltra => 'فائق (64 منقّحاً)';

  @override
  String settingsResetToDefaultValue(String value) {
    return 'إعادة الضبط إلى الافتراضي ($value)';
  }

  @override
  String settingsResolvedCrossfade(String seconds) {
    return 'تم الحل: إيقاف التشغيل المتصل — ضبط الانتقال على $seconds ثانية';
  }

  @override
  String get settingsResolvedGapless => 'تم الحل: تم تعطيل التشغيل المتصل';

  @override
  String settingsSearchAboutSubtitle(String version) {
    return 'الإصدار $version وتفاصيل البناء والتراخيص';
  }

  @override
  String get settingsSearchAccentColorSubtitle =>
      'لوحة ألوان تمييز مخصّصة للأزرار والعناصر النشطة';

  @override
  String get settingsSearchAccentColorTitle => 'لون التمييز';

  @override
  String get settingsSearchBitPerfectSubtitle =>
      'مطابقة معدّل العينات مع DAC USB مباشر';

  @override
  String get settingsSearchBitPerfectTitle => 'إخراج بت مثالي وعالي الدقة';

  @override
  String get settingsSearchCacheSubtitle =>
      'مسح الأغلفة ومقاطع البث المخزّنة مؤقتاً';

  @override
  String get settingsSearchCacheTitle => 'ذاكرة الأغلفة والصوت المؤقتة';

  @override
  String get settingsSearchCategoryAbout => 'حول';

  @override
  String get settingsSearchCategoryAudio => 'الصوت';

  @override
  String get settingsSearchCategoryNetwork => 'الشبكة';

  @override
  String get settingsSearchCategoryPrivacy => 'الخصوصية';

  @override
  String get settingsSearchCategoryStorage => 'التخزين';

  @override
  String get settingsSearchCrossfadeSubtitle =>
      'انتقالات سلسة وشريط ثواني الانتقال';

  @override
  String get settingsSearchCrossfadeTitle => 'الانتقال والتشغيل المتصل';

  @override
  String get settingsSearchEqualizerSubtitle =>
      'معادل 10 نطاقات، تعزيز الجهير، مُجسّم، صدى';

  @override
  String get settingsSearchHiddenFoldersSubtitle =>
      'استثنِ المذكرات الصوتية والنغمات ومجلدات محدّدة';

  @override
  String get settingsSearchHighContrastTitle => 'وضع التباين العالي';

  @override
  String get settingsSearchNowPlayingThemeTitle => 'نمط شاشة التشغيل';

  @override
  String get settingsSearchPrivacySubtitle =>
      'مبادئ العمل دون اتصال وتفسير الأذونات';

  @override
  String get settingsSearchPrivacyTitle => 'ضمان الخصوصية';

  @override
  String get settingsSearchProxySubtitle =>
      'توجيه بروكسي HTTP وSOCKS5 مع فحص زمن الاستجابة';

  @override
  String get settingsSearchQualitySubtitle =>
      'تفضيلات معدّل البت للبث والملفات المحفوظة';

  @override
  String get settingsSearchQualityTitle => 'جودة صوت البث والتنزيل';

  @override
  String get settingsSearchRescanSubtitle =>
      'اكتشاف الأغاني المحمّلة حديثاً وتحديث البيانات الوصفية';

  @override
  String get settingsSearchRescanTitle => 'إعادة فحص مساحة التخزين';

  @override
  String get settingsSearchScrobblingSubtitle =>
      'تتبّع سجل الاستماع وبثّ حالة التشغيل';

  @override
  String get settingsSearchSleepTimerSubtitle =>
      'أوقف التشغيل تلقائياً بعد مدة أو عند انتهاء المسار';

  @override
  String get settingsSearchSwipeSubtitle =>
      'إجراءات السحب يميناً ويساراً (تخطٍّ، سابق، حجم)';

  @override
  String get settingsSearchSwipeTitle => 'إيماءات سحب المشغّل المصغّر';

  @override
  String get settingsSearchThemeModeSubtitle =>
      'النظام أو الفاتح أو الداكن أو AMOLED عالي التباين';

  @override
  String get settingsSearchThemeModeTitle => 'وضع السمة';

  @override
  String get settingsSearchVisualizerStyleTitle => 'نمط المُصوّر';

  @override
  String get settingsSelfPromoLabel => 'الترويج الذاتي';

  @override
  String get settingsServerHost => 'مضيف الخادم / عنوان IP';

  @override
  String get settingsServerHostHint => 'مثلاً 127.0.0.1 أو proxy.example.com';

  @override
  String get settingsSessionDiagnostics => 'تشخيص صوت الجلسة';

  @override
  String get settingsSessionDiagnosticsDesc =>
      'يسجّل سجلاً واحداً لكل مسار: نوع المسار، ترميز البلوتوث، معدّل العينات/عمق البت المتفاوض عليه، المقاطعات وعدد الانقطاعات';

  @override
  String get settingsSessionLogsShareText => 'سجلات جلسة صوت Pulsr';

  @override
  String get settingsSilenceSkipSensitivity => 'حساسية تخطّي الصمت';

  @override
  String get settingsSkipCategories => 'فئات التخطّي';

  @override
  String get settingsSpanishNative => 'الإسبانية';

  @override
  String get settingsSpeakerBluetooth => 'مكبّر الصوت + بلوتوث';

  @override
  String get settingsSpeakerBluetoothSubtitle =>
      'إخراج متزامن بأفضل جهد ممكن (يتراجع بسلاسة)';

  @override
  String get settingsSponsorBlock => 'SponsorBlock';

  @override
  String get settingsSponsorBlockSubtitle =>
      'تخطَّ تلقائياً مقاطع الرعاية وغير الموسيقى في مسارات يوتيوب';

  @override
  String get settingsSponsorLabel => 'الرعاة';

  @override
  String get settingsStarting => 'جارٍ البدء…';

  @override
  String settingsStatusLabel(String status) {
    return 'الحالة: $status';
  }

  @override
  String get settingsStreamingClaimed => 'تم حجز واجهة البث حصرياً';

  @override
  String get settingsSwipeAdjustVolume => 'ضبط مستوى الصوت';

  @override
  String get settingsSwipeDisabled => 'معطّل';

  @override
  String get settingsSwipeIgnoreDesc => 'تجاهل إيماءة السحب';

  @override
  String get settingsSwipeLeftAction => 'إجراء السحب لليسار في المشغّل المصغّر';

  @override
  String get settingsSwipeNextDesc => 'تخطَّ إلى الأغنية التالية في القائمة';

  @override
  String get settingsSwipeNextTrack => 'المسار التالي';

  @override
  String get settingsSwipePrevDesc =>
      'تخطَّ إلى الأغنية السابقة أو أعد تشغيل المسار';

  @override
  String get settingsSwipePreviousTrack => 'المسار السابق';

  @override
  String get settingsSwipeRightAction =>
      'إجراء السحب لليمين في المشغّل المصغّر';

  @override
  String get settingsSyncingLibrary => 'جارٍ مزامنة مكتبتك...';

  @override
  String get settingsSyncOffset => 'إزاحة المزامنة';

  @override
  String get settingsTestAllSpeeds => 'اختبار كل السرعات';

  @override
  String get settingsTestingAll => 'جارٍ اختبار الجميع...';

  @override
  String get settingsTestingProxyConnectivity =>
      'جارٍ اختبار اتصال البروكسي...';

  @override
  String get settingsTestLatency => 'اختبار زمن الاستجابة';

  @override
  String get settingsThemeCardGlass => 'بطاقة زجاجية متراكبة';

  @override
  String get settingsThemeCardGlassDesc =>
      'غلاف خلفي بكامل الشاشة مع أدوات زجاجية مصنفرة';

  @override
  String get settingsThemeFullBleed => 'شكل موجي بكامل الشاشة';

  @override
  String get settingsThemeFullBleedDesc =>
      'خلفية مُصوّر موجي متوهّج يتفاعل مع الصوت بكامل الشاشة';

  @override
  String get settingsThemeKaraoke => 'انغماس كلمات الكاريوكي';

  @override
  String get settingsThemeKaraokeDesc =>
      'واجهة مشغّل كاريوكي بالكلمات المتزامنة المكبّرة';

  @override
  String get settingsThemeRetroCassette => 'مشغّل كاسيت كلاسيكي';

  @override
  String get settingsThemeRetroCassetteDesc =>
      'شريط كاسيت قديم ببكرات دوّارة وعدّاد شريط مغناطيسي';

  @override
  String get settingsThemeCdTurntable => 'مشغل أسطوانات CD';

  @override
  String get settingsThemeCdTurntableDesc =>
      'قرص CD عاكس يدور مع غلاف الأغنية وإبرة تشغيل متحركة';

  @override
  String get settingsThemeClean => 'التدفق العصري الأنيق';

  @override
  String get settingsThemeCleanDesc =>
      'واجهة مستوحاة من آبل بغلاف نقي وشريط تمرير كبسولي وخيارات سفلية سريعة';

  @override
  String get settingsThemeMilkdrop => 'مُصوّر Milkdrop';

  @override
  String get settingsThemeMilkdropDesc =>
      'مُصوّر موسيقي أبيض شفاف يمتد عبر الشاشة بأكملها خلف صورة الألبوم';

  @override
  String get settingsThemeVinylTurntable => 'استوديو أسطوانة دوّارة';

  @override
  String get settingsThemeVinylTurntableDesc =>
      'أسطوانة فينيل حقيقية بأخاديد واقعية وملصق مركزي وذراع';

  @override
  String get settingsTurnOffGapless => 'إيقاف التشغيل المتصل';

  @override
  String get settingsTurnOffGaplessEnableCrossfade =>
      'أوقف التشغيل المتصل وفعّل الانتقال';

  @override
  String get settingsUnavailableAaudio =>
      'غير متاح أثناء تمكين إخراج AAudio المباشر';

  @override
  String get settingsUnknownConnectionFailure => 'فشل اتصال غير معروف';

  @override
  String get settingsUsbBitPerfectStreaming => 'بث بت مثالي عبر USB (تجريبي)';

  @override
  String get settingsUsbDacHardwareVolume => 'مستوى صوت الجهاز لـ DAC USB';

  @override
  String settingsUsbHwVolumeDesc(String uac, String device) {
    return 'يتحكّم مباشرة بمرحلة الصوت في DAC $uac (تشويش أقل عند الصوت المنخفض). $device';
  }

  @override
  String get settingsUsbHwVolumeGrant =>
      'امنح صلاحية USB للتحكم بمستوى صوت DAC مباشرة';

  @override
  String get settingsUsbStreamingActive => 'البث المتزامن UAC2 الخام نشط';

  @override
  String get settingsUsbStreamingDesc =>
      'يحجز DAC حصرياً ويبثّ PCM المعالج مباشرة عبر URBs متزامنة USB. غير مُتحقّق منه على العتاد؛ يتراجع بأمان إذا فشل الحجز أو إعداد النقطة الطرفية';

  @override
  String get settingsUsernameLabel => 'اسم المستخدم';

  @override
  String get settingsVisualizerAlbumReactive => 'توهّج يتفاعل مع غلاف الألبوم';

  @override
  String get settingsVisualizerBarClassic => 'أشرطة (طيف تردد كلاسيكي)';

  @override
  String get settingsVisualizerCircular => 'دائري (طيف شعاعي)';

  @override
  String get settingsVisualizerCustomJson => 'مُصوّر JSON مخصّص';

  @override
  String get settingsVisualizerMilkdrop => 'مُصوّر إعدادات Milkdrop';

  @override
  String get settingsVisualizerOff => 'معطّل';

  @override
  String get settingsVisualizerParticles => 'جزيئات (حقل صوتي)';

  @override
  String get settingsVisualizerTerrain3d => 'تضاريس ثلاثية الأبعاد (جبل شبكي)';

  @override
  String get settingsVisualizerWaveSmooth => 'موجة (طيف خطي سلس)';

  @override
  String get settingsVizBarDesc =>
      'أشرطة تردد عمودية كلاسيكية مع حركة ارتفاع سلسة';

  @override
  String get settingsVizCircularDesc =>
      'أشرطة تردد شعاعية مستقبلية حول غلاف الألبوم';

  @override
  String get settingsVizCustomDesc =>
      'إعداد JSON من المستخدم: أشرطة / موجة / شعاعي / جزيئات / ليساجو';

  @override
  String get settingsVizLabelBar => 'أشرطة';

  @override
  String get settingsVizLabelCircular => 'دائري';

  @override
  String get settingsVizLabelCustom => 'مخصّص (JSON)';

  @override
  String get settingsVizLabelMilkdrop => 'MILKDROP';

  @override
  String get settingsVizLabelOff => 'إيقاف';

  @override
  String get settingsVizLabelWave => 'موجة';

  @override
  String get settingsVizLabelParticles => 'جسيمات';

  @override
  String get settingsVizParticlesDesc => 'حقل جسيمات GPU ينبض مع طاقة الجهير';

  @override
  String get settingsVizLabelTerrain => 'تضاريس ثلاثية الأبعاد';

  @override
  String get settingsVizTerrainDesc =>
      'تضاريس صوتية ثلاثية الأبعاد ينحتها الطيف';

  @override
  String get settingsVizLabelAlbumReactive => 'تفاعلي مع الألبوم';

  @override
  String get settingsVizAlbumReactiveDesc => 'غلاف الألبوم يتنفس مع الموسيقى';

  @override
  String get settingsVizOffDesc => 'تعطيل حركة طيف مُصوّر الصوت';

  @override
  String get settingsVizWaveDesc => 'خط موجي بيزيه مستمر وسلس مع تعبئة متدرّجة';

  @override
  String settingsAboutTitle(String title) {
    return 'حول $title';
  }

  @override
  String get settingsActiveBadge => 'نشط';

  @override
  String get settingsActiveProxyProtocol => 'بروتوكول البروكسي النشط';

  @override
  String get settingsActiveServerConfig => 'إعدادات الخادم النشط';

  @override
  String get settingsAdaptiveQuality => 'جودة تكيفية';

  @override
  String get settingsAdaptiveQualitySubtitle =>
      'خفّض/ارفع معدّل البت أثناء التوقّف';

  @override
  String get settingsAaudioBufferSize => 'حجم مخزن AAudio المؤقت';

  @override
  String get settingsAaudioBufferSizeDesc =>
      'تلميح سعة مخزن البث بالمللي ثانية. أقل = زمن استجابة أقل (سلكي)، أعلى = مقاومة أكبر للتوقّف';

  @override
  String get settingsAaudioDirect => 'إخراج AAudio مباشر (زمن وصول منخفض)';

  @override
  String get settingsAaudioDirectDesc =>
      'يتجاوز مازج النظام بتدفّق AAudio أصلي يُفتح عند معدّل كل مسار (محاولة EXCLUSIVE، وتراجع SHARED). تتعطّل سلسلة DSP وأدوات السرعة/النغمة في هذا الوضع؛ يُطبَّق على المشغّلات المُنشأة حديثاً. لا يُبلَّغ عن هذا المسار كـ Bit-Perfect مُتحقَّق منه، لأنه لا يستطيع إثبات وصول بايتات المصدر إلى DAC دون تغيير';

  @override
  String get dspAboutBassBoost => 'حول تعزيز الجهير';

  @override
  String get dspMasterNoSnapshotNotice =>
      'المؤثرات متوقفة الآن. شغّل المراحل التي تريدها بشكل فردي؛ لا شيء يُستعاد تلقائيًا.';

  @override
  String get dspAboutBitPerfect => 'حول Bit-Perfect';

  @override
  String get dspAboutCrossfeed => 'حول التغذية المتبادلة';

  @override
  String get dspAboutDspEngine => 'حول محرك DSP';

  @override
  String get dspAboutDynamics => 'حول الديناميكيات';

  @override
  String get dspAboutEqualizer => 'حول المُعادل';

  @override
  String get dspAboutLimiter => 'حول المحدد';

  @override
  String get dspAboutReverb => 'حول الصدى';

  @override
  String get dspAboutSpatializer => 'حول المجسّم الصوتي';

  @override
  String get dspAboutStereoBalance => 'حول توازن الاستيريو';

  @override
  String get dspAboutVirtualizer => 'حول المُحاكي الافتراضي';

  @override
  String get dspAboutVolumeBoost => 'حول تعزيز مستوى الصوت';

  @override
  String get dspActiveEffects => 'تأثيرات نشطة (الصدى، المحدد...)';

  @override
  String get dspAddLine => 'إضافة سطر';

  @override
  String get dspAllEffectsBypassed => 'تم تجاوز جميع تأثيرات DSP';

  @override
  String get dspAppliedProfile => 'الملف المطبق:';

  @override
  String get dspAttackTime => 'زمن الهجوم';

  @override
  String get dspAudioFormatCodec => 'تنسيق الصوت وبرنامج الترميز';

  @override
  String get dspAutoEqVerified => 'AutoEQ تم التحقق منه';

  @override
  String get dspBassStrength => 'قوة الجهير';

  @override
  String get dspBitPerfectLosslessStream => 'بث بلا فقدان bit-perfect';

  @override
  String get dspBlocked => 'محظور';

  @override
  String get dspBlockedBitPerfect => 'محظور: تجاوز Bit-Perfect نشط';

  @override
  String get dspBluetoothCompensationDesc =>
      'يحصل البلوتوث منخفض الجودة على تعويض طفيف للحضور وذيل صدى أقصر.';

  @override
  String get dspCodec => 'برنامج الترميز';

  @override
  String get dspCompressedStream => 'بث صوتي مضغوط';

  @override
  String get dspCrossfeedChuMoy => 'Chu Moy (700Hz / 6dB)';

  @override
  String get dspCrossfeedDefault => 'افتراضي (700Hz / 4.5dB)';

  @override
  String get dspCrossfeedJanMeier => 'Jan Meier (650Hz / 9.5dB)';

  @override
  String get dspCrossoverHigh => 'التقاطع 3 (عالٍ)';

  @override
  String get dspCrossoverLow => 'التقاطع 1 (منخفض)';

  @override
  String get dspCrossoverMid => 'التقاطع 2 (متوسط)';

  @override
  String get dspDeleteCustomPreset => 'حذف الإعداد المسبق المخصص';

  @override
  String get dspDeleteLine => 'حذف السطر';

  @override
  String get dspDevice => 'الجهاز';

  @override
  String get dspDr12Audiophile => 'DR 12+ للصوتيات';

  @override
  String get dspDrHighDynamic => 'DR ديناميكي عالٍ';

  @override
  String get dspDrStandard => 'DR قياسي';

  @override
  String get dspDspProcessing => 'معالجة DSP';

  @override
  String get dspDynamicRangeLra => 'المدى الديناميكي (LRA)';

  @override
  String get dspEbuR128 => 'تحليل مدى الجهارة EBU R128';

  @override
  String get dspEditLyrics => 'تعديل الكلمات';

  @override
  String get dspEmbedded => 'مضمّنة';

  @override
  String get dspEmbeddedUnsynced => 'مضمّنة (غير متزامنة)';

  @override
  String get dspEqCurvesBypassed => 'تم تجاوز منحنيات المُعادل';

  @override
  String get dspEveryBandValidNumber => 'تحتاج كل نطاق إلى رقم صالح.';

  @override
  String get dspExportThemeJson => 'تصدير JSON للسمة';

  @override
  String get dspFileSizeDuration => 'حجم الملف ومدته';

  @override
  String get dspFirLoaded => 'تم تحميل FIR لتصحيح الغرفة في مرحلة الالتفاف.';

  @override
  String get dspFirRejected => 'رفض محرك الصوت تصدير FIR.';

  @override
  String get dspFreqRange10To30k => 'يجب أن تبقى الترددات ضمن 10-30000 هرتز.';

  @override
  String get dspFreqRange20To20k => 'يجب أن تبقى الترددات ضمن 20-20000 هرتز.';

  @override
  String get dspFreqStrictlyAscending =>
      'يجب أن تكون الترددات تصاعدية بشكل صارم.';

  @override
  String get dspHardwareEndpoint => 'نقطة نهاية العتاد';

  @override
  String get dspHeadset => 'سماعة رأس';

  @override
  String get dspKaraokeMode => 'وضع الكاريوكي';

  @override
  String get dspLatency => 'زمن الاستجابة';

  @override
  String get dspLoadingLyrics => 'جارٍ تحميل الكلمات…';

  @override
  String get dspLrcLibSynced => 'LRCLIB متزامن';

  @override
  String get dspLyricsSaved => 'تم حفظ الكلمات';

  @override
  String get dspLyricsSessionOnly => 'تم تحديث الكلمات لهذه الجلسة فقط';

  @override
  String get dspMakeupGain => 'كسب التعويض';

  @override
  String get dspKnee => 'الركبة';

  @override
  String get dspMaxBoost => 'أقصى تعزيز';

  @override
  String get dspMosqueAmbience => 'أجواء المسجد';

  @override
  String get dspMosqueAmbienceDesc => 'صدى التفاف لمكان يشبه القاعة';

  @override
  String get dspMuteBand => 'كتم النطاق';

  @override
  String get dspMyCustomEq => 'المُعادل المخصص الخاص بي';

  @override
  String get dspNoProfileLoaded => 'لم يتم تحميل أي ملف';

  @override
  String get dspNormal => 'عادي';

  @override
  String get dspOff => 'إيقاف';

  @override
  String get dspOriginalPitch => 'النغمة الأصلية (1.00x)';

  @override
  String get dspOutputDriver => 'برنامج تشغيل الإخراج';

  @override
  String get dspPresetImportInvalid =>
      'فشل استيراد الإعداد المسبق: تنسيق JSON غير صالح';

  @override
  String get dspPresetImported => 'تم استيراد الإعداد المسبق للمُعادل بنجاح!';

  @override
  String get dspPresetLabel => 'الإعداد المسبق:';

  @override
  String get dspPresetName => 'اسم الإعداد المسبق';

  @override
  String get dspPresetNameHint => 'مثال: جهير دافئ، ضربة صوتية';

  @override
  String get dspPresetOptions => 'خيارات الإعداد المسبق';

  @override
  String get dspPulsrAudiophileEdition => 'Pulsr إصدار الصوتيات';

  @override
  String get dspQBandwidth => 'Q / عرض النطاق';

  @override
  String get dspQuranModeOff => 'وضع القرآن: إيقاف';

  @override
  String get dspQuranModeOn => 'وضع القرآن: تشغيل';

  @override
  String get dspRatio => 'النسبة';

  @override
  String get dspResamplingEngine => 'محرك إعادة أخذ العينات';

  @override
  String get dspResetAllEqTooltip =>
      'إعادة ضبط كل إعدادات DSP وEQ إلى الافتراضي';

  @override
  String get dspResetBalanceCenter => 'إعادة التوازن إلى الوسط';

  @override
  String get dspResetBassEnhancer => 'إعادة تعزيز الجهير (إيقاف)';

  @override
  String get dspResetPreamp => 'إعادة ضبط المضخم المسبق';

  @override
  String get dspResetToDefault => 'إعادة الضبط إلى الافتراضي';

  @override
  String get dspResetToDefault0 => 'إعادة الضبط إلى الافتراضي (0%)';

  @override
  String get dspResetToDefault02dbfs => 'إعادة الضبط إلى الافتراضي (-0.2 dBFS)';

  @override
  String get dspResetToDefault20wet => 'إعادة الضبط إلى الافتراضي (20% رطب)';

  @override
  String get dspResetToDefault350us =>
      'إعادة الضبط إلى الافتراضي (350 ميكروثانية)';

  @override
  String get dspResetToDefault50ms =>
      'إعادة الضبط إلى الافتراضي (50 مللي ثانية)';

  @override
  String get dspResetToDefault9db => 'إعادة الضبط إلى الافتراضي (-9.0 dB)';

  @override
  String get dspResetVolumeBoost => 'إعادة تعزيز مستوى الصوت (إيقاف)';

  @override
  String get dspSearchHeadphones =>
      'ابحث عن سماعات (Sony، Sennheiser، Apple...)';

  @override
  String get dspSearchHeadphonesHint =>
      'ابحث عن سماعات (مثل AirPods وSony وMoondrop)...';

  @override
  String get dspSlider1Label => 'slider1 (المعدل / الدفع)';

  @override
  String get dspSlider2Label => 'slider2 (العمق / المزيج)';

  @override
  String get dspSoloBand => 'عزل النطاق';

  @override
  String get dspSortByTime => 'الترتيب حسب الوقت';

  @override
  String get dspSourceBitrate => 'معدل بت المصدر';

  @override
  String get dspSourceFile => 'الملف المصدر';

  @override
  String get dspSourceSampleRateDepth => 'معدل أخذ العينات وعمق البت للمصدر';

  @override
  String get dspSpatialTab => 'المكاني و DSP';

  @override
  String get dspSpeaker => 'مكبر الصوت';

  @override
  String get dspStandardDynamicRange => 'المدى الديناميكي القياسي';

  @override
  String get dspStandby => 'وضع الاستعداد';

  @override
  String get dspTapeLoaded => 'تم تحميل الشريط';

  @override
  String get dspTarget => 'الهدف:';

  @override
  String get dspThreshold => 'العتبة';

  @override
  String get dspTunedFor => 'مضبوط لـ';

  @override
  String get dspUnknown => 'غير معروف';

  @override
  String get dspUnmuteBand => 'إلغاء كتم النطاق';

  @override
  String get dspUnsoloBand => 'إلغاء عزل النطاق';

  @override
  String get dspVariableBitrate => 'معدل بت متغير';

  @override
  String get dspVocalWarmth => 'دفء الصوت';

  @override
  String get dspVocalWarmthDesc => 'ثراء توافقي في صوت القارئ';

  @override
  String get dspWiredCompensationDesc =>
      'يُترك إخراج السلك / USB دون تعويض من العتاد.';

  @override
  String get browseAccountConnectedDone =>
      'تم ربط الحساب! اضغط \"تم\" للإنهاء.';

  @override
  String get browseAcoustic => 'أكوستيك';

  @override
  String get browseActiveDownloadsSuffix => '(3 تنزيلات نشطة)...';

  @override
  String get browseAdded => 'تمت الإضافة';

  @override
  String get browseAddress => 'العنوان';

  @override
  String get browseAlarmSound => 'صوت المنبّه';

  @override
  String get browseAllLikedSongsDownloadedOffline =>
      'كل الأغاني المفضلة تم تنزيلها بالفعل دون اتصال.';

  @override
  String get browseAllOnlineLikedDownloaded =>
      'كل الأغاني المفضلة عبر الإنترنت تم تنزيلها بالفعل أو قيد التنزيل.';

  @override
  String get browseAllOnlineTracksDownloaded =>
      'كل المقاطع عبر الإنترنت تم تنزيلها بالفعل أو قيد التنزيل.';

  @override
  String get browseAllSongsOffline =>
      'كل الأغاني في هذه القائمة هي مقاطع محلية دون اتصال بالفعل.';

  @override
  String get browseAllTracksAlreadyDownloaded =>
      'كل المقاطع تم تنزيلها بالفعل أو محلية';

  @override
  String get browseAllTracksFrom => 'كل المقاطع من';

  @override
  String get browseAllTracksOfflineLocal =>
      'كل المقاطع في قائمة التشغيل هذه هي ملفات محلية دون اتصال بالفعل.';

  @override
  String get browseAlreadyDownloadedOffline => 'تم تنزيلها بالفعل دون اتصال.';

  @override
  String get browseAlreadyHaveAccount => 'لديك حساب بالفعل؟ تسجيل الدخول';

  @override
  String get browseApplyChanges => 'تطبيق التغييرات';

  @override
  String get browseArabicPop => 'بوب عربي';

  @override
  String get browseAudioTracks => 'مقاطع صوتية';

  @override
  String get browseAutoFetchTags => 'جلب الوسوم وصورة الغلاف تلقائيًا';

  @override
  String get browseBack => 'رجوع';

  @override
  String get browseBatchEdit => 'تحرير جماعي';

  @override
  String browseBatchEditingBody(int count) {
    return 'جارٍ تحرير $count مقطعًا. سيتم تحديث الوسوم المشتركة وصورة الغلاف في جميع الملفات المحددة.';
  }

  @override
  String get browseBatchEditTags => 'تحرير الوسوم جماعيًا';

  @override
  String get browseBy => 'لـ';

  @override
  String get browseCannotBeUndone => 'لا يمكن التراجع عن هذا.';

  @override
  String get browseCategories => 'فئات';

  @override
  String get browseChecking => 'جارٍ التحقق…';

  @override
  String get browseCheckOut => 'استمع إلى';

  @override
  String get browseChillLofi => 'هادئ ولو-فاي';

  @override
  String get browseChillout => 'استرخاء';

  @override
  String get browseClearHistory => 'مسح السجل';

  @override
  String get browseClearHistoryFailed => 'فشل مسح السجل';

  @override
  String get browseClearListeningHistoryMessage =>
      'سيؤدي هذا إلى إزالة كل المقاطع من سجل الاستماع الأخير. لن تتأثر ملفات الصوت وقوائم التشغيل.';

  @override
  String get browseClearListeningHistoryTitle => 'مسح سجل الاستماع؟';

  @override
  String get browseClearPlayHistory => 'مسح سجل التشغيل';

  @override
  String get browseClearPlayHistoryMessage =>
      'سيؤدي هذا إلى إعادة تعيين قائمة التشغيل الأخيرة وسجل الاستماع. لن تتأثر ملفات الأغاني وقوائم التشغيل.';

  @override
  String get browseClearPlayHistoryTitle => 'مسح سجل التشغيل؟';

  @override
  String get browseClose => 'إغلاق';

  @override
  String get browseCode => 'الرمز';

  @override
  String get browseComment => 'تعليق';

  @override
  String get browseConnect => 'ربط';

  @override
  String get browseConnectToSync =>
      'اربط الحساب لمزامنة الموسيقى المفضلة تلقائيًا';

  @override
  String get browseCookiesRejected =>
      'رفض YouTube ملفات تعريف الارتباط هذه — انتهت صلاحيتها أو تنتمي إلى جلسة مسجّلة الخروج';

  @override
  String get browseCookieVerifyOffline =>
      'تعذّر الوصول إلى YouTube للتحقق — تم حفظ ملفات تعريف الارتباط، حاول مجددًا عند عودة الاتصال';

  @override
  String get browseCopied => 'تم النسخ';

  @override
  String get browseCopy => 'نسخ';

  @override
  String get browseCouldNotLoadAlbums => 'تعذّر تحميل الألبومات.';

  @override
  String get browseCouldNotLoadTopTracks => 'تعذّر تحميل المقاطع الأكثر شهرة.';

  @override
  String get browseCouldNotLoadTracks =>
      'تعذّر تحميل مقاطع قائمة التشغيل هذه. تحقق من اتصالك بالإنترنت أو الرابط.';

  @override
  String get browseCreateCloudAccount => 'إنشاء حساب سحابي';

  @override
  String get browseCrossfade => 'تلاشٍ متقاطع';

  @override
  String get browseCurrentIdentity => 'الهوية الحالية';

  @override
  String get browseDeselect => 'إلغاء التحديد';

  @override
  String get browseDisc => 'قرص';

  @override
  String get browseDiscUnnumbered => 'غير مرقم';

  @override
  String get browseDiscNumber => 'رقم القرص';

  @override
  String get browseDiskStorage => 'مساحة التخزين';

  @override
  String get browseDontHaveAccount => 'ليس لديك حساب؟ إنشاء حساب';

  @override
  String get browseDownloadActionsFor => 'إجراءات التنزيل لـ';

  @override
  String get browseDownloadAllLikedSongs => 'تنزيل كل الأغاني المفضلة';

  @override
  String get browseDownloadAllOfflineActive =>
      'تنزيل الكل دون اتصال (3 تنزيلات نشطة)';

  @override
  String get browseDownloadAllOnlineFavorites =>
      'تنزيل كل المفضلة عبر الإنترنت';

  @override
  String get browseDownloadOffline => 'تنزيل دون اتصال';

  @override
  String get browseEgyptMode => 'وضع مصر';

  @override
  String get browseElectronic => 'إلكترونية';

  @override
  String get browseEmailAddress => 'البريد الإلكتروني';

  @override
  String get browseEnter => 'أدخل';

  @override
  String get browseEnterBpmRange => 'أدخل قيمة BPM بين 40 و240.';

  @override
  String get browseEnterLyrics => 'أدخل كلمات الأغنية...';

  @override
  String get browseEnterPlaylistUrl => 'أدخل رابط قائمة تشغيل أو معرّفها';

  @override
  String get browseEta => 'الوقت المتبقي:';

  @override
  String get browseExcludeFromScan => 'استبعاد من الفحص';

  @override
  String get browseExplore => 'استكشاف';

  @override
  String get browseFailedLoadFeed =>
      'فشل تحميل المحتوى. تحقق من الاتصال وأعد المحاولة.';

  @override
  String get browseFailedToFetch => 'فشل الجلب';

  @override
  String get browseFailedToLoadAccountPlaylists =>
      'فشل تحميل قوائم تشغيل الحساب';

  @override
  String get browseFetching => 'جارٍ الجلب';

  @override
  String get browseFlac => 'FLAC';

  @override
  String get browseFlat => 'مسطّح';

  @override
  String get browseForDownload => 'للتنزيل';

  @override
  String get browseForward => 'تقدّم';

  @override
  String get browseForYou => 'من أجلك';

  @override
  String get browseGenreArabicRegional => 'عربي وإقليمي';

  @override
  String get browseGenreClassicalInstrumental => 'كلاسيكي وآلي';

  @override
  String get browseGenreElectronicDance => 'إلكتروني ورقص';

  @override
  String get browseGenreHipHopRnb => 'هيب هوب وريذم أند بلوز';

  @override
  String get browseGenreJazzBlues => 'جاز وبلوز';

  @override
  String get browseGenrePopAcoustic => 'بوب وأكوستيك';

  @override
  String get browseGenreRockMetal => 'روك وميتال';

  @override
  String get browseGlobalTopHits => 'أشهر الأغاني عالميًا';

  @override
  String get browseGoogleBlocking => 'Google يمنع تسجيل الدخول هذا';

  @override
  String get browseGoogleBlockingBody =>
      'يحظر Google تسجيل الدخول داخل المتصفحات المدمجة لبعض الحسابات، ولم تتجاوز المحاولات التلقائية (مسح ملفات تعريف الارتباط وتبديل هوية المتصفح) ذلك.\n\nاستخدم الخيار الموثوق بالأسفل لتسجيل الدخول عبر Google TV: وافِق من متصفحك الخاص ولن يرى Google أي WebView مدمج، لذا لا يوجد اختبار كابتشا. سيزامن Pulsr مكتبتك وقوائم التشغيل؛ ويظل التشغيل يعمل كالمعتاد.';

  @override
  String get browseHipHop => 'هيب هوب';

  @override
  String get browseHistoryCleared => 'تم مسح سجل الاستماع';

  @override
  String get browseHome => 'الرئيسية';

  @override
  String get browseHoursShort => 'س';

  @override
  String get browseIncludeInScan => 'تضمين في الفحص';

  @override
  String get browseInvalidEmail => 'بريد إلكتروني غير صالح';

  @override
  String get browseJazz => 'جاز';

  @override
  String get browseLatestTracksSubtitle =>
      'أحدث المقاطع المشغّلة على هذا الجهاز';

  @override
  String get browseLibraryStats => 'إحصاءات المكتبة';

  @override
  String get browseLikedSongsForDownload => 'أغانٍ مفضلة للتنزيل';

  @override
  String get browseList => 'قائمة';

  @override
  String get browseListeningTime => 'مدة الاستماع';

  @override
  String get browseLofiBeats => 'إيقاعات لو-فاي';

  @override
  String get browseLoggedInSuccessfully => 'تم تسجيل الدخول بنجاح';

  @override
  String get browseLossless => 'بدون فقدان';

  @override
  String get browseLosslessHiRes => 'بدون فقدان / عالي الدقة:';

  @override
  String get browseMahraganat => 'مهرجانات';

  @override
  String get browseMissingSessionCookies =>
      'ملفات تعريف ارتباط الجلسة مفقودة — يحتاج النص الملصوق إلى SAPISID و__Secure-3PSID (أو 1PSID)';

  @override
  String get browseMoreOptions => 'خيارات أكثر';

  @override
  String get browseMoreTools => 'أدوات إضافية';

  @override
  String get browseMostPlayedTracks => 'المقاطع الأكثر تشغيلًا';

  @override
  String get browseMostPlayedTracksSubtitle => 'قائمة المفضلة على الإطلاق';

  @override
  String get browseNoArtistsFound => 'لا يوجد فنانون';

  @override
  String get browseNoChangesToSave => 'لا توجد تغييرات للحفظ';

  @override
  String get browseNoGenresFound => 'لا توجد أنواع';

  @override
  String get browseNoRecommendations => 'لا توجد توصيات الآن.';

  @override
  String get ytmCachedResults => 'تُعرض نتائج محفوظة من بحث سابق.';

  @override
  String get browseNoResultsFound => 'لا توجد نتائج';

  @override
  String get browseNoSongsInLibrary => 'لا توجد أغانٍ في المكتبة';

  @override
  String get browseNoSongsMatch => 'لا توجد أغانٍ تطابق';

  @override
  String get browseNotificationSound => 'صوت الإشعار';

  @override
  String get browseNoTracks => 'لا توجد مقاطع';

  @override
  String get browseNoTracksFound => 'لم يتم العثور على مقاطع';

  @override
  String get browseNoTracksInFolder =>
      'لم يتم العثور على مقاطع صوتية قابلة للتشغيل في هذا المجلد.';

  @override
  String get browseNoTracksInGenre => 'لم يتم العثور على مقاطع في هذا النوع.';

  @override
  String get browseNoTracksInYear => 'لم يتم العثور على مقاطع لهذا العام.';

  @override
  String get browseNoTracksMatchSmartRules =>
      'لا توجد مقاطع تطابق قواعد قائمة التشغيل الذكية هذه.';

  @override
  String get browseNoTracksPrivateLiked =>
      'لم يتم العثور على مقاطع. إذا كانت هذه موسيقاك المفضلة الخاصة، فتأكد من تسجيل الدخول أو اضغط \"مزامنة\".';

  @override
  String get browseNotSet => 'غير محدد';

  @override
  String get browseNoYearsFound => 'لا توجد سنوات';

  @override
  String get browseNoYtmMatchesFor =>
      'لا توجد نتائج مطابقة في YouTube Music لـ';

  @override
  String get browseOauthAccessDenied => 'تم رفض الوصول في صفحة Google.';

  @override
  String get browseOauthExpired =>
      'انتهت صلاحية الرمز قبل الموافقة عليه. حاول مجددًا.';

  @override
  String get browseOauthGoogleError => 'أعاد Google خطأ';

  @override
  String get browseOauthStartFailed =>
      'تعذّر بدء تسجيل الدخول عبر Google. تحقق من اتصالك.';

  @override
  String get browseOfflinePlaylist => 'قائمة تشغيل دون اتصال';

  @override
  String get browseOnPulsr => 'على Pulsr Music!';

  @override
  String get browseOpenFolderDetails => 'فتح تفاصيل المجلد';

  @override
  String get browsePassword => 'كلمة المرور';

  @override
  String get browsePasswordMinChars =>
      'يجب أن تتكوّن كلمة المرور من 6 أحرف على الأقل';

  @override
  String get browsePasswordResetSent =>
      'تم إرسال رابط إعادة تعيين كلمة المرور إلى';

  @override
  String get browsePasteFromClipboard => 'لصق من الحافظة';

  @override
  String get browsePastePlaylistLinkHint =>
      'الصق رابط قائمة تشغيل من YouTube أو YouTube Music.';

  @override
  String get browsePersonalized => 'مخصّص';

  @override
  String get browsePlaylistExportedSuccess => 'تم تصدير قائمة التشغيل بنجاح';

  @override
  String get browsePlaylistHasNoSongs =>
      'لا تحتوي قائمة التشغيل هذه على أغانٍ.';

  @override
  String get browsePlaylistSharePrefix => 'قائمة التشغيل:';

  @override
  String get browsePlaylistUpdated => 'تم تحديث قائمة التشغيل';

  @override
  String get browsePlays => 'مرات التشغيل';

  @override
  String get browsePleaseEnterCookieText =>
      'الرجاء إدخال نص ملفات تعريف الارتباط';

  @override
  String get browsePleaseEnterEmail => 'الرجاء إدخال البريد الإلكتروني';

  @override
  String get browsePop => 'بوب';

  @override
  String get browsePopMix => 'مزيج بوب';

  @override
  String get browsePopular => 'شائع';

  @override
  String get browseQueued => 'في قائمة الانتظار';

  @override
  String get browseRadioNameHint => 'مثال: Chillhop Radio';

  @override
  String get browseRecentSongs => 'أغانٍ حديثة';

  @override
  String get browseRecommendedForYou => 'مقترح لك';

  @override
  String get browseRecommendedYtmTitle => '✨ مقترح لك (YouTube Music)';

  @override
  String get browseRefresh => 'تحديث';

  @override
  String get browseRefreshPage => 'تحديث الصفحة';

  @override
  String get browseRefreshPlaylist => 'تحديث قائمة التشغيل';

  @override
  String get browseRelaxing => 'مريح';

  @override
  String get browseReleaseYear => 'سنة الإصدار';

  @override
  String get browseRenamePlaylist => 'إعادة تسمية قائمة التشغيل';

  @override
  String get browseRequiresModifySettings =>
      'مباشرةً، يتطلب Android إذن \"تعديل إعدادات النظام\".';

  @override
  String get browseRock => 'روك';

  @override
  String get browseRockClassics => 'كلاسيكيات الروك';

  @override
  String get browseRockMetal => 'روك وميتال';

  @override
  String get browseScanForAlbums => 'افحص مكتبة الوسائط لعرض ألبوماتك.';

  @override
  String get browseScanForArtists => 'افحص مكتبة الوسائط لعرض كل الفنانين.';

  @override
  String get browseScanForGenres => 'افحص مكتبة الوسائط لعرض كل أنواع الأغاني.';

  @override
  String get browseScanForYears => 'افحص مكتبة الوسائط لعرض سنوات الإصدار.';

  @override
  String get browseSearchFailed => 'فشل البحث';

  @override
  String get browseSearchingOnlineMetadata =>
      'جارٍ البحث عن البيانات الوصفية عبر الإنترنت...';

  @override
  String get browseSearchSongsHint =>
      'ابحث عن الأغاني حسب العنوان أو الفنان...';

  @override
  String get browseSearchWithinPlaylist => 'ابحث داخل قائمة التشغيل…';

  @override
  String get browseSeeAll => 'عرض الكل';

  @override
  String get browseSelectBestMatch => 'اختر أفضل تطابق';

  @override
  String get browseSignedInLoading => 'تم تسجيل الدخول. جارٍ تحميل مكتبتك…';

  @override
  String get browseSignInToCloud => 'تسجيل الدخول إلى السحابة';

  @override
  String get browseSignInToYtm => 'تسجيل الدخول إلى YouTube Music';

  @override
  String get browseSignUp => 'إنشاء حساب';

  @override
  String get browseSmart => 'ذكية';

  @override
  String get browseSmoothCrossfade => 'تلاشٍ متقاطع سلس';

  @override
  String get browseSongsOnYtm => 'أغانٍ على YouTube Music…';

  @override
  String get browseStandardLossy => 'قياسي مع فقدان:';

  @override
  String get browseSubGenres => 'أنواع فرعية';

  @override
  String get browseSynced => 'تمت مزامنتها';

  @override
  String get browseSyncingLikedSongs => 'جارٍ مزامنة الأغاني المفضلة…';

  @override
  String get browseSyncPullSubtitle =>
      'اضغط مزامنة بالأسفل لجلب أحدث مكتبة أغانٍ مفضلة من YouTube Music.';

  @override
  String get browseTapToPlayOrDownload => 'اضغط للتشغيل أو التنزيل';

  @override
  String get browseTapToSyncYtm => 'اضغط للمزامنة من YouTube Music';

  @override
  String get browseTenBandGraphicEq => 'مُعادل صوتي رسومي بـ10 نطاقات';

  @override
  String get browseTopArtists => 'أبرز الفنانين';

  @override
  String get browseTopArtistsSubtitle => 'مرتّبون حسب إجمالي مرات الاستماع';

  @override
  String get browseTopChartsSongs => 'أبرز القوائم والأغاني';

  @override
  String get browseTopHits => 'الأكثر رواجًا';

  @override
  String get browseTopRated => 'الأعلى تقييمًا';

  @override
  String get browseTopTracks => 'أبرز المقاطع';

  @override
  String get browseToSet => 'لتعيين';

  @override
  String get browseTotalPlays => 'إجمالي مرات التشغيل';

  @override
  String get browseTotalTracks => 'إجمالي المقاطع';

  @override
  String get browseTracks => 'مقاطع';

  @override
  String get browseTracksForDownload => 'مقاطع للتنزيل';

  @override
  String get browseTracksFrom => 'مقاطع من';

  @override
  String get browseTracksInLibrary => 'مقاطع في المكتبة';

  @override
  String get browseTracksSuccessfully => 'مقطعًا بنجاح!';

  @override
  String get browseTracksTo => 'مقاطع إلى';

  @override
  String get browseTree => 'شجرة';

  @override
  String get browseTrending => 'رائج';

  @override
  String get browseTrendingEgypt => 'رائج في مصر';

  @override
  String get browseTrendingInEgypt => 'رائج في مصر 🇪🇬';

  @override
  String get browseUpdatedPrefix => 'تم تحديث';

  @override
  String get browseUser => 'مستخدم';

  @override
  String get browseWillAdd => 'سيتم إضافة';

  @override
  String get browseWillRemove => 'سيتم إزالة';

  @override
  String get browseWorkoutEnergy => 'طاقة التمرين';

  @override
  String get browseYouTubeMusic => 'YouTube Music';

  @override
  String get browseYoutubeWeb => 'ويب YouTube';

  @override
  String get browseYtmSearchScreenDesc =>
      'شغّل ونزّل الأغاني من YouTube Music دون إعلانات.';

  @override
  String dspPreampClipWarning(String preamp, String boost) {
    return 'المضخم المسبق $preamp ديسيبل مع ذروة المعادل +$boost ديسيبل قد يسبب تشويهًا. اخفض المضخم المسبق.';
  }

  @override
  String dspVolumeClipWarning(String preamp) {
    return 'مع المضخم المسبق للمعادل (+$preamp ديسيبل)، قد يتشوه الكسب الكلي. فكر في تقليل التعزيز.';
  }

  @override
  String get errSaveQueue => 'تعذّر حفظ قائمة الانتظار';

  @override
  String get errClearQueue => 'تعذّر مسح قائمة الانتظار';

  @override
  String get errReorderQueue => 'تعذّر إعادة ترتيب قائمة الانتظار';

  @override
  String get errRemoveTrack => 'تعذّر إزالة المسار';

  @override
  String get errQueueSlotEmpty => 'خانة قائمة الانتظار فارغة';

  @override
  String get errSwitchQueueSlot => 'تعذّر التبديل بين خانات قائمة الانتظار';

  @override
  String get errInvalidStreamUrl => 'رابط البث غير صالح';

  @override
  String get errPitchFailed => 'تعذّر تغيير النغمة';

  @override
  String get errPlaybackActionFailed => 'فشل إجراء التشغيل';

  @override
  String get errSpeedFailed => 'تعذّر تغيير السرعة';

  @override
  String get errVolumeFailed => 'تعذّر تغيير مستوى الصوت';

  @override
  String get errShuffleFailed => 'فشل التشغيل العشوائي';

  @override
  String get errRepeatFailed => 'فشلت الإعادة';

  @override
  String get errSkipFailed => 'تعذّر التخطي';

  @override
  String get errSeekFailed => 'فشل الانتقال، تمت استعادة الموضع';

  @override
  String get errIrRejected => 'رفض محرك الصوت استجابة النبضة';

  @override
  String get errLocalMatchStreaming =>
      'لا توجد نسخة محلية، جارٍ البث عبر الإنترنت';

  @override
  String errPlayFailed(String title) {
    return 'تعذّر تشغيل \"$title\"';
  }

  @override
  String errAddFailed(String title) {
    return 'تعذّر إضافة \"$title\"';
  }

  @override
  String errQueueFull(String max) {
    return 'قائمة الانتظار ممتلئة ($max) — لا يمكن إضافة المزيد';
  }

  @override
  String errAudioSettingFailed(String detail) {
    return 'تعذّر تطبيق إعداد الصوت: $detail';
  }

  @override
  String get errYtmNoConnection => 'لا يوجد اتصال. تحقق من الشبكة.';

  @override
  String get errYtmPlaybackFailed => 'فشل التشغيل. حاول مجددًا.';

  @override
  String get errYtmGeneric => 'حدث خطأ في YouTube Music.';

  @override
  String get errYtmRegionRestricted => 'هذا المسار مقيد في منطقتك.';

  @override
  String get errYtmAgeRestricted =>
      'هذا المقطع مقيّد بالعمر (+18) على يوتيوب. سجّل الدخول بحساب موثّق العمر أو جرّب نسخة أخرى.';

  @override
  String get errYtmStreamFailed => 'تعذّر تحميل البث. جارٍ تحديث الرابط…';

  @override
  String get errYtmStreamExpired => 'انتهت صلاحية رابط البث. جارٍ التحديث…';

  @override
  String get errYtmUnavailable => 'هذا المسار غير متاح.';

  @override
  String get errYtmSessionExpired => 'انتهت جلسة YouTube. انقر لإعادة الاتصال.';

  @override
  String get errYtmNotInBuild => 'YouTube Music غير متاح في هذا الإصدار.';

  @override
  String get errYtmProxyAuth => 'فشلت مصادقة البروكسي.';

  @override
  String get errYtmSigFail => 'فك تشفير التوقيع غير متاح لهذا التنسيق.';

  @override
  String get errYtmBusy => 'YouTube مشغول. جارٍ التهدئة.';

  @override
  String get errYtmTrouble => 'يواجه YouTube مشكلة. جارٍ إعادة المحاولة.';

  @override
  String get errYtmExtractFail => 'فشل استخراج البث. جارٍ تبديل المسار.';

  @override
  String get errYtmSabr =>
      'لا يوفّر YouTube هذا المقطع إلا بصيغة لا يستطيع Pulsr بثّها حتى الآن.';

  @override
  String get errYtmVerify => 'يحتاج YouTube إلى التحقق. جارٍ تجربة مسار بديل.';

  @override
  String get errSignInFailed => 'فشل تسجيل الدخول. حاول مجددًا.';

  @override
  String get errSignUpFailed => 'فشل إنشاء الحساب. حاول مجددًا.';

  @override
  String get errLoadDownloads => 'تعذّر تحميل التنزيلات';

  @override
  String get errRetryDownloads => 'تعذّرت إعادة محاولة التنزيلات الفاشلة';

  @override
  String get errYtmNotSignedIn => 'لم تسجل الدخول إلى YouTube Music';

  @override
  String get errYtmSyncLikes => 'تعذّرت مزامنة الأغاني المفضلة';

  @override
  String get errSearchFailed => 'فشل البحث. يرجى المحاولة مجددًا.';

  @override
  String get errPlaylistNameRequired => 'يرجى إدخال اسم لقائمة التشغيل.';

  @override
  String get dspMultibandLabel => 'متعدد النطاقات';

  @override
  String get dspBandLow => 'منخفض (<160 هرتز)';

  @override
  String get dspBandMid => 'متوسط';

  @override
  String get dspBandHigh => 'عالٍ';

  @override
  String get eqModeEssential => 'أساسي';

  @override
  String get eqModeStudioPro => 'استوديو (احترافي)';

  @override
  String get eqSoundProfiles => 'ملفات الصوت';

  @override
  String get eqCalibrate => 'معايرة';

  @override
  String get eqFreqResponseCurve => 'منحنى الاستجابة الترددية';

  @override
  String get eqQuickToneDials => 'أدوات النغمة السريعة';

  @override
  String get eqUnlockStudioConsole => 'فتح وحدة تحكم DSP للاستوديو';

  @override
  String get eqUnlockStudioDesc =>
      'الوصول إلى نطاقات بارامترية 10/32/64 وتصحيح الغرفة والمحدد والموسع الصوتي';

  @override
  String get queueConfirmDelete => 'تأكيد الحذف';

  @override
  String get headsetRestartNotice => 'يسري بعد إعادة تشغيل التطبيق.';

  @override
  String get nowPlayingSwipeHint => 'اسحب للأسفل للإغلاق - اسحب الغلاف للتخطي';

  @override
  String get vinylDirectDrive => 'استوديو • محرك مباشر';

  @override
  String get cassetteSideA => 'الوجه أ • النوع الثاني (CrO2)';

  @override
  String get vinylSpeedRpm => '33⅓ دورة/د';

  @override
  String get exclusiveUsbActive => 'USB حصري نشط';

  @override
  String underrunsCount(int count) {
    return '$count نقص في التخزين';
  }

  @override
  String get dspEngineTelemetry => 'قياس محرك DSP عن بُعد';

  @override
  String rtfPercent(String pct) {
    return 'RTF: $pct%';
  }

  @override
  String get limiterReduction => 'تقليل المحدد';

  @override
  String get multibandCompReduction => 'تقليل الضاغط متعدد النطاقات';

  @override
  String get dynamicEqAdjustments => 'تعديلات الموازن الديناميكي';

  @override
  String get resetWeeklyDoseTitle => 'إعادة ضبط جرعة الصوت الأسبوعية؟';

  @override
  String get resetWeeklyDoseDesc =>
      'سيؤدي هذا إلى إعادة ضبط عداد التعرض الصوتي المتراكم إلى 0% وإلغاء تخفيف الأمان. أعد الضبط فقط عند بدء أسبوع مراقبة جديد أو تغيير بيئة الاستماع.';

  @override
  String get resetDoseAction => 'إعادة ضبط الجرعة';

  @override
  String get weeklyDoseResetSnackbar =>
      'تمت إعادة ضبط جرعة الصوت الأسبوعية إلى 0.0%';

  @override
  String get headphoneSafetyTitle => 'أمان وجرعة سماعات الرأس';

  @override
  String get headphoneSafetyStandard =>
      'المعيار الصوتي WHO-ITU H.870 / EN 62368-1';

  @override
  String get headphoneSafetyToggleTitle => 'تخفيف الأمان التلقائي';

  @override
  String get headphoneSafetyToggleDesc =>
      'عند وصول الجرعة الأسبوعية إلى 100%، يتم تفعيل محدد أمان استباقي بسلاسة لتقييد ذروة الإخراج عند -6 dBFS.';

  @override
  String get weeklySoundAllowance => 'الحصة الصوتية الأسبوعية';

  @override
  String get safetyLimiterActiveDesc =>
      'محدد الأمان نشط (سقف -6 dBFS مفعل لمنع تلف السمع)';

  @override
  String get highSoundDoseWarning =>
      'جرعة صوتية عالية: يُرجى تقليل مستوى الصوت لحماية السمع';

  @override
  String get doseBudgetLabel => 'ميزانية الجرعة الأسبوعية';

  @override
  String get doseBudgetDesc =>
      'يتم تحديد الصوت بعد استهلاك هذه النسبة من جرعة المرجع 40 ساعة عند 80 dBA.';

  @override
  String doseQuietUntilClear(String time) {
    return 'يرتفع الحد بعد نحو $time دون تشغيل';
  }

  @override
  String get optimalExposureDesc =>
      'تعرض مثالي: مستويات استماع آمنة ضمن بدل الـ 40 ساعة';

  @override
  String get latencySyncDiagnostics => 'تشخيصات التأخير والمزامنة';

  @override
  String get latencySyncDiagnosticsDesc =>
      'مقاييس تأخير المعالجة والإخراج المباشرة من أجهزة الصوت الأصلية.';

  @override
  String get dspPipelineDelay => 'تأخير معالجة مسار DSP';

  @override
  String get dspPipelineDelayDesc =>
      'محدد الاستباق + تأخير مجموعة إعادة التشكيل + تأخير الصدى المقسم';

  @override
  String get usbBufferedDelay => 'تأخير التخزين المؤقت لجهاز USB';

  @override
  String get usbBufferedDelayDesc => 'شغل المخزن الدائري + ركود طابور نواة URB';

  @override
  String get totalMonitoredLatency => 'إجمالي التأخير المراقب';

  @override
  String get totalMonitoredLatencyDesc =>
      'مجموع المعالجة الرقمية النشطة والتخزين المؤقت للأجهزة';

  @override
  String get directUsbExclusivePath => 'مسار USB حصري مباشر';

  @override
  String get lowLatencyDirectOutput => 'إخراج مباشر منخفض التأخير';

  @override
  String get dacRateSwitchTitle => 'تبديل معدل عينات DAC';

  @override
  String dacRateSwitchBody(String supported, String track) {
    return 'يدعم محول DAC الخاص بك $supported كيلوهرتز، ولكن المسار الحالي $track كيلوهرتز.';
  }

  @override
  String dacRateSwitchResample(String target) {
    return 'إعادة تشكيل إلى $target كيلوهرتز للحصول على إخراج دقيق؟';
  }

  @override
  String get dacRateSwitchRemember => 'التبديل التلقائي دائماً في المستقبل';

  @override
  String dacRateSwitchConfirm(String target) {
    return 'تبديل ($target ك)';
  }

  @override
  String get miniPlayerSwipeHint => 'اسحب للتخطي · أعلى/أسفل لتغيير نمط الشريط';

  @override
  String get phoneSpeaker => 'مكبر صوت الهاتف';

  @override
  String get usbDacNoneAttached => 'محول USB DAC: لا يوجد جهاز متصل';

  @override
  String get directPlaybackNotReported => 'التشغيل المباشر: غير مُبلّغ عنه';

  @override
  String directPlaybackUpTo(String rate, String bits) {
    return 'التشغيل المباشر: حتى $rate هرتز / $bits';
  }

  @override
  String activeSystemOutputDesc(String rate, String bits) {
    return 'جهاز إخراج النظام النشط • حتى $rate كيلوهرتز / $bits بت';
  }

  @override
  String deviceOutputSpecsDesc(String typeName, String rate, String bits) {
    return '$typeName • حتى $rate كيلوهرتز / $bits بت';
  }

  @override
  String get bpDirectActiveUsb =>
      'التمرير المباشر للأجهزة نشط على محول USB DAC';

  @override
  String get bpDirectActiveWired => 'التمرير المباشر للأجهزة نشط (سلكي مباشر)';

  @override
  String get bpPassThroughArmed =>
      'التمرير جاهز • يعمل تلقائياً عند توصيل محول DAC متوافق';

  @override
  String get bpBypassesAndroidMixer =>
      'يتجاوز مازج أندرويد ومعالجة DSP لإخراج صوتي مطابق (يتطلب USB أندرويد 14+، والسلكي يتطلب مساراً مباشراً)';

  @override
  String settingsResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم العثور على $count إعداد',
      many: 'تم العثور على $count إعداداً',
      few: 'تم العثور على $count إعدادات',
      two: 'تم العثور على إعدادين',
      one: 'تم العثور على إعداد واحد',
    );
    return '$_temp0';
  }

  @override
  String get cassettePulsrTape => 'PULSR C-90';

  @override
  String get dspPitchUpSemitone => 'حِدّة +1 نصف نغمة';

  @override
  String get dspPitchDownSemitone => 'حِدّة -1 نصف نغمة';

  @override
  String get dspPitchMeterUnavailable =>
      'كشف حِدّة الصوت غير متاح في هذا الإصدار.';

  @override
  String get castNoLocalItems =>
      'لا يوجد ما يمكن بثّه — الملفات المحلية فقط قابلة للبث.';

  @override
  String settingsCastingQueueTo(String device) {
    return 'بث قائمة التشغيل إلى $device';
  }

  @override
  String castCastingTo(String device) {
    return 'البث إلى $device';
  }

  @override
  String get castToSpeakerDisplay => 'البث إلى مكبر صوت / شاشة';

  @override
  String get castManageHint => 'اضغط لإدارة مستوى البث أو قطع الاتصال';

  @override
  String get castStreamHint => 'بث صوتي عبر Wi-Fi بدون فقدان/مع فقدان';

  @override
  String get downloadsMatchStream => 'التنزيلات مطابقة للبث';

  @override
  String get sleepTimerEndOfQueue => 'مؤقت النوم: نهاية القائمة';

  @override
  String sleepTimerTracksRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'مؤقت النوم: $count مقطع متبقٍ',
      many: 'مؤقت النوم: $count مقطعًا متبقيًا',
      few: 'مؤقت النوم: $count مقاطع متبقية',
      two: 'مؤقت النوم: مقطعان متبقيان',
      one: 'مؤقت النوم: مقطع واحد متبقٍ',
      zero: 'مؤقت النوم: لا توجد مقاطع متبقية',
    );
    return '$_temp0';
  }

  @override
  String sleepTimerMinutesRemaining(int minutes) {
    return 'مؤقّت النوم: $minutes دقيقة متبقية';
  }

  @override
  String get statusCancelled => 'تم الإلغاء';

  @override
  String get dockStyleTitle => 'نمط الإرساء';

  @override
  String get dockStyleSubtitle =>
      'اختر طريقة تراص المشغّل المصغّر وشريط التنقّل';

  @override
  String get dockStyleDefault => 'جنبًا إلى جنب';

  @override
  String get dockStyleDefaultDesc => 'المشغّل المصغّر فوق شريط التنقّل';

  @override
  String get dockStyleSystem => 'كبسولة عائمة';

  @override
  String get dockStyleSystemDesc => 'كبسولة وسائط عائمة فوق شريط التنقّل';

  @override
  String get dockStyleMiniTop => 'المشغّل المصغّر في المقدّمة';

  @override
  String get dockStyleMiniTopDesc => 'يظهر شريط التنقّل خلف المشغّل المصغّر';

  @override
  String get dockStyleNavTop => 'شريط التنقّل في المقدّمة';

  @override
  String get dockStyleNavTopDesc => 'يظهر المشغّل المصغّر خلف شريط التنقّل';

  @override
  String get dockStyleHint =>
      'اضغط مطوّلًا على المشغّل المصغّر لتغيير نمط الإرساء';

  @override
  String whatsNewSubtitle(String version) {
    return 'شاهد الجديد في الإصدار $version';
  }

  @override
  String get studioMoreInStudio => 'المزيد في وضع الاستوديو';

  @override
  String studioControlsAvailable(int count) {
    return '$count من أدوات الاستوديو متاحة';
  }

  @override
  String get studioSwitchCta => 'التبديل إلى الاستوديو';

  @override
  String get studioExplainerTitle => 'ما الذي يضيفه وضع الاستوديو';

  @override
  String get studioExplainerBody =>
      'إخراج مثالي للبت، وحزمة DSP الكاملة، وملفات الأجهزة، والأتمتة، وخادم الوسيط. يمكنك الرجوع في أي وقت.';

  @override
  String get alphabetIndexLabel => 'فهرس الحروف الأبجدي';

  @override
  String get badgeOn => 'مُشغّل';

  @override
  String get keepBestQualityForAll => 'الإبقاء على أفضل جودة للجميع';

  @override
  String selectedHighestQuality(int count) {
    return 'تم اختيار أعلى جودة لـ $count مجموعة';
  }

  @override
  String get enterSearchValue => 'أدخل قيمة البحث…';

  @override
  String get radioSearchHint => 'ابحث عن محطة أو نوع أو رابط…';

  @override
  String get webSessionInterruptedTitle => 'انقطعت جلسة الويب';

  @override
  String get webSessionInterruptedDesc =>
      'تم فصل مقبض عرض الويب أو استعادته بواسطة النظام. اضغط أدناه لإعادة تحميل الجلسة.';

  @override
  String get onboardingGesturesTitle => 'الإيماءات والاختصارات';

  @override
  String get onboardingGesturesDesc =>
      'بعض السحب واللمسات تجعل Pulsr سهل الاستخدام.';

  @override
  String get onboardingGestureSwipeUpTitle => 'اسحب لأعلى';

  @override
  String get onboardingGestureSwipeUpDesc => 'يفتح مشغّل الشاشة الكاملة';

  @override
  String get onboardingGestureSwipeDownTitle => 'اسحب لأسفل';

  @override
  String get onboardingGestureSwipeDownDesc =>
      'يعيد ترتيب المشغّل المصغّر وشريط التنقّل';

  @override
  String get onboardingGestureDoubleTapTitle => 'انقر مرتين على الغلاف';

  @override
  String get onboardingGestureDoubleTapDesc => 'يبدّل المفضّلة';

  @override
  String get onboardingGestureLongPressTitle =>
      'اضغط مطوّلًا على المشغّل المصغّر';

  @override
  String get onboardingGestureLongPressDesc => 'يفتح خيارات نمط الإرساء';

  @override
  String get headsetSectionTitle => 'السماعة والخلفية';

  @override
  String get headsetAutoResume => 'الاستئناف التلقائي عند إعادة الاتصال';

  @override
  String headsetResumeWithinNotice(int seconds) {
    return 'الاستئناف خلال $seconds ثانية عند إعادة اتصال السماعة.';
  }

  @override
  String get headsetStayPausedDesc => 'البقاء في وضع الإيقاف عند فصل السماعات.';

  @override
  String get headsetResumeWindow => 'نافذة الاستئناف';

  @override
  String get headsetKeepNotification =>
      'الإبقاء على الإشعار عند الإيقاف المؤقت';

  @override
  String get headsetKeepNotificationOnDesc =>
      'تبقى عناصر التحكم في لوحة الإشعارات بعد الإيقاف (يتطلب إعادة التشغيل).';

  @override
  String get headsetKeepNotificationOffDesc =>
      'يُزال الإشعار عند الإيقاف المؤقت لتوفير البطارية.';

  @override
  String get headsetSinglePress => 'ضغطة واحدة';

  @override
  String get headsetDoublePress => 'ضغطتان';

  @override
  String get headsetTriplePress => 'ثلاث ضغطات';

  @override
  String get headsetMultiPressWindow => 'نافذة الضغط المتعدد';

  @override
  String get headsetMultiPressWindowDesc =>
      'مدة تجميع الضغطات في ضغطة مزدوجة أو ثلاثية.';

  @override
  String get headsetSeekStep => 'خطوة التنقل';

  @override
  String get headsetSeekStepDesc =>
      'يُستخدم عند تعيين ضغطة للتقديم أو الإرجاع.';

  @override
  String get headsetActionPlayPause => 'تشغيل / إيقاف مؤقت';

  @override
  String get headsetActionNextTrack => 'المقطع التالي';

  @override
  String get headsetActionPreviousTrack => 'المقطع السابق';

  @override
  String get headsetActionStop => 'إيقاف';

  @override
  String get headsetActionSeekForward => 'تقديم';

  @override
  String get headsetActionSeekBack => 'إرجاع';

  @override
  String get headsetActionNone => 'عدم القيام بأي شيء';

  @override
  String get karaokePracticeMode => 'وضع التدريب (تكرار السطر الحالي)';

  @override
  String get karaokePitchMeter => 'مقياس حدة الصوت (خوارزمية YIN)';

  @override
  String get karaokeLyricsFontSize => 'حجم خط الكلمات';

  @override
  String karaokeScore(int score) {
    return 'النتيجة: $score';
  }

  @override
  String get karaokeTapRhythm => 'اضغط على الإيقاع';

  @override
  String radioNoStationsMatch(String query) {
    return 'لا توجد محطات تطابق \"$query\"';
  }

  @override
  String get radioNoStationsMatchDesc => 'جرّب البحث بنوع أو رابط محطة مختلف';

  @override
  String get radioErrorEnterUrl => 'الرجاء إدخال رابط';

  @override
  String get radioErrorUrlScheme => 'يجب أن يبدأ الرابط بـ http:// أو https://';

  @override
  String get radioErrorInvalidUrl => 'تنسيق رابط غير صالح';

  @override
  String get radioGenreLabel => 'النوع / الفئة (اختياري)';

  @override
  String get radioGenreHint => 'مثال: هادئ، كلاسيكي، جاز، قرآن...';

  @override
  String get storageBreakdown => 'تفصيل التخزين';

  @override
  String storageLegendArtwork(String size) {
    return 'الأغلفة: $size';
  }

  @override
  String storageLegendStreams(String size) {
    return 'البث: $size';
  }

  @override
  String storageLegendLyrics(String size) {
    return 'الكلمات: $size';
  }

  @override
  String storageLegendCacheDb(String size) {
    return 'الذاكرة المؤقتة / قاعدة البيانات: $size';
  }

  @override
  String developerLabel(String name) {
    return 'المطوّر: $name';
  }

  @override
  String get whatsNewInPulsr => 'الجديد في Pulsr';

  @override
  String get whatsNewBitPerfectTitle => 'إخراج بت مثالي وعالي الدقة';

  @override
  String get whatsNewBitPerfectDesc =>
      'بث مباشر عبر منفذ USB DAC، وتحكم في مستوى الصوت بالعتاد، وتشغيل DSD/DoP أصلي.';

  @override
  String get whatsNewProDspTitle => 'مجموعة معالجة DSP الاستوديو الاحترافية';

  @override
  String get whatsNewProDspDesc =>
      'معادل بارامتري باستجابة حرة، وضاغط متعدد النطاقات، ومحدّد مسبق، وتغذية بسماعية.';

  @override
  String get whatsNewThemesTitle => 'سمات مشغّل تكيفية';

  @override
  String get whatsNewThemesDesc =>
      'ثماني سمات مشغّل مصممة يدويًا مع الوضع الأفقي للهاتف ولوحة مزدوجة للأجهزة اللوحية وتحسين AMOLED.';

  @override
  String get whatsNewAccessibilityTitle => 'إمكانية الوصول والإيماءات السلسة';

  @override
  String get whatsNewAccessibilityDesc =>
      'التوافق مع تباين WCAG 2.1 AA، ودعم نوع الخط الديناميكي 2.0x، ودلالات كاملة لقارئ الشاشة.';

  @override
  String get proxyInvalidHostFormat => 'تنسيق مضيف الوكيل غير صالح';

  @override
  String get eqMacroBassTitle => 'الجهير والقوة';

  @override
  String get eqMacroBassDesc => 'قوة ودفء الجهير المنخفض (31 هرتز – 125 هرتز)';

  @override
  String get eqMacroMidTitle => 'الغناء والحضور';

  @override
  String get eqMacroMidDesc =>
      'الغناء الرئيسي والحضور الصوتي (500 هرتز – 2 كيلوهرتز)';

  @override
  String get eqMacroTrebleTitle => 'الوضوح والنقاء';

  @override
  String get eqMacroTrebleDesc =>
      'لمعان الأصوات العالية والتفاصيل المكانية (4 كيلوهرتز – 16 كيلوهرتز)';

  @override
  String get eqIrCustomLoaded => 'مخصص (محمّل)';

  @override
  String get eqIrLoadWav => 'تحميل WAV IR (≤25 ميغابايت)...';

  @override
  String get eqAuditionFiveSeconds => 'تجربة (5 ثوانٍ)';

  @override
  String get eqAuditioningCrossfeed =>
      'جارٍ تجربة إعداد التغذية البسماعية (5 ثوانٍ)...';

  @override
  String get onboardingPersonalizeTitle => 'اجعله يناسبك';

  @override
  String get onboardingPersonalizeDesc =>
      'اختر لونًا الآن — يمكنك تغييره في أي وقت من الإعدادات.';

  @override
  String get featureInfoBitPerfectTitle => 'تمرير USB بتقنية Bit-Perfect';

  @override
  String get featureInfoBitPerfectSubtitle =>
      'بث مباشر عبر العتاد إلى DAC USB / سلكي';

  @override
  String get featureInfoBitPerfectDescription =>
      'يتجاوز AudioFlinger في أندرويد ويرسل عينات الملف الدقيقة (مثل 96 kHz / 24 بت) مباشرة إلى DAC USB عبر AudioMixerAttributes (API 34)، أو عبر مستقبل UAC2 المتزامن الخاص بـ Pulsr عندما لا توفر المنصة مازجًا حصريًا. لا يُبلَّغ عن Bit-Perfect كمُتحقَّق منه إلا حين لا يوجد في المسار أي مستوى صوت برمجي أو مرحلة DSP أو مؤثر HAL؛ وأي تخفيت برمجي يهبط بالخرج إلى حصري غير مُتحقَّق منه. لا يوفر أندرويد إخراج Bit-Perfect حصريًا لمقبس 3.5 مم / وحدة الترميز الداخلية — إذ يستخدم هذا المسار AAudio Direct ومسار DSP العائم 24/32 بت بدلًا من ذلك، ولا يُعدّ مُتحقَّقًا منه. البلوتوث ليس Bit-Perfect أبدًا (تحويل SBC/AAC/LDAC).';

  @override
  String get featureInfoBypassDspTitle => 'تجاوز DSP في وضع Bit-Perfect';

  @override
  String get featureInfoBypassDspSubtitle => 'تيار بتات نقي بلا تلوين إلى DAC';

  @override
  String get featureInfoBypassDspDescription =>
      'عند التفعيل، يؤدي الدخول إلى Bit-Perfect إلى تعطيل EQ وVirtualizer وDynamics وCrossfeed وLimiter وReverb وموازن الستيريو ومُعيد أخذ العينات Sinc فورًا (القناع الأصلي = 0). يبقى التحكم بالصوت البرمجي في المشغّل ما لم يملك التحكم الصوتي العتادي في DAC مسؤولية التوهين؛ وأي توهين رقمي يجعل الخرج حصريًا لكن غير مُتحقَّق منه. أوقفه إذا أردت EQ + Bit-Perfect (ليس Bit-Perfect حقيقيًا، لكن بعض أجهزة DAC تتحمله).';

  @override
  String get featureInfoFollowTrackSampleRateTitle =>
      'متابعة معدل عينات المقطع';

  @override
  String get featureInfoFollowTrackSampleRateSubtitle =>
      'إعادة تهيئة الإخراج إلى المعدل الأصلي لكل مقطع';

  @override
  String get featureInfoFollowTrackSampleRateDescription =>
      'عند كل تغيير للمقطع، يطلب معدل العينات الخاص بالمقطع من جهاز الإخراج فلا حاجة إلى إعادة أخذ عينات برمجية. تتم إزالة التكرار حتى لا تؤدي المقاطع ذات المعدل المشترك إلى إعادة تهيئة أصلية متكررة. يُتخطى في البلوتوث، حيث يملك رابط AVRCP/الترميز المعدل. قد يظل الجهاز يحد من المعدل؛ ويُعرض التنسيق المتفاوض عليه في تشخيص مسار الإخراج.';

  @override
  String get featureInfoStrictBitPerfectTitle =>
      'Bit-Perfect صارم (بلا إعادة أخذ عينات)';

  @override
  String get featureInfoStrictBitPerfectSubtitle =>
      'بتات المصدر الدقيقة، بلا مُعيد أخذ عينات — مراحل DSP متوقفة';

  @override
  String get featureInfoStrictBitPerfectDescription =>
      'يفرض إخراج Bit-Perfect وتجاوز DSP، ثم يتابع معدل العينات الأصلي لكل مقطع كي يتلقى DAC عينات المصدر الدقيقة دون إعادة أخذ عينات. ولأنه صارم، لا يمكن تشغيل EQ وReplayGain وVirtualizer/Dynamics وCrossfade: إذ ستُغيّر تيار البتات. يتطلب مسارًا يعلن دعم Bit-Perfect الحصري (DAC USB على أندرويد 14+)؛ وإلا يُعطَّل المفتاح مع سبب النظام الأساسي.';

  @override
  String get featureInfoEqualizerTitle => 'موازن بارامتري 10 / 32 نطاقًا';

  @override
  String get featureInfoEqualizerSubtitle =>
      '±15 dB لكل نطاق، Q=1.414، مسطح افتراضيًا';

  @override
  String get featureInfoEqualizerDescription =>
      'سلسلة biquad أصلية بلغة C++ (بحد أقصى 32 نطاقًا، 8 قنوات). تستخدم قفزة JNI دفعية واحدة (≈1 ms) مع تجاوز بلا تكلفة عند التعطيل. تدمج ملفات AutoEQ على ترددات لوغاريتمية. لا يمكن أن تكون نشطة مع تجاوز Bit-Perfect (ستعيد أخذ العينات وتغيّر البتات).';

  @override
  String get featureInfoBassBoostTitle => 'مُعزِّز الجهير';

  @override
  String get featureInfoBassBoostSubtitle =>
      'كسب منخفض الترددات بنمط shelf (جزء من محرك EQ)';

  @override
  String get featureInfoBassBoostDescription =>
      'يضيف رفعًا منخفضًا low-shelf دون ~150 Hz عبر سلسلة biquad الأصلية للـ EQ. يتشارك نفس مرحلة المعالجة مع الموازن الرسومي، لذا يُعطَّل أثناء تفعيل تجاوز Bit-Perfect. أبقِه معتدلًا لتجنب حجب التفاصيل.';

  @override
  String get featureInfoCrossfeedTitle => 'Crossfeed للسماعات';

  @override
  String get featureInfoCrossfeedSubtitle =>
      'تأخير 200–700 µs، تسرب من –15 إلى –6 dB';

  @override
  String get featureInfoCrossfeedDescription =>
      'مزيج Chu Moy / Linkwitz يجعل السماعات تبدو كمكبرات صوت (يقلل الفصل الحاد بين اليسار/اليمين). يضيف ~0.05 ms زمن استجابة. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoLimiterTitle => 'محدد Brickwall بنظرة مسبقة';

  @override
  String get featureInfoLimiterSubtitle => 'True-peak، نظرة مسبقة 0.5–20 ms';

  @override
  String get featureInfoLimiterDescription =>
      'محدد true-peak تكيفي بفرط أخذ عينات 4×. يحمي من القص عند تعزيز EQ. يضيف ~5 ms زمن استجابة. المرحلة الأخيرة قبل DAC. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoReverbTitle => 'ريفرب بالالتفاف';

  @override
  String get featureInfoReverbSubtitle =>
      '8 غرف (RT60 0.35–5 s)، تداخل بين القنوات، أو IR مخصص';

  @override
  String get featureInfoReverbDescription =>
      'الالتفاف المُقسَّم (كتل من 512 إطارًا) مقابل استجابة نبضية لغرفة مُصنَّعة أو استجابة نبضية مخصصة تحمّلها. يتميز بتداخل قابل للضبط بين القنوات لتوطين ستيريو binaural IRS أصيل. صفر تخصيصات في كومة الذاكرة داخل حلقة الصوت. يحتاج مسار DSP الأصلي؛ معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoPannerTitle => 'موازنة ستيريو ومزج أحادي';

  @override
  String get featureInfoPannerSubtitle =>
      '–1.0 يسار … +1.0 يمين، دمج إلى أحادي';

  @override
  String get featureInfoPannerDescription =>
      'مُوزِّع ثابت القدرة + خلط أحادي (L+R / 2). مفيد لسماع عدم التماثل. يطوي مسرح الصوت عند تفعيل الأحادي. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoResamplerTitle => 'مُعيد أخذ عينات Sinc متعدد الأطوار';

  @override
  String get featureInfoResamplerSubtitle =>
      '32 طورًا × 32 صنبورًا (محرك متعدد الأطوار)';

  @override
  String get featureInfoResamplerDescription =>
      'محرك استيفاء Sinc متعدد الأطوار. يُبقي مسار التشغيل المتدفق عدد إطارات المصدر، لذا يقوم الإخراج الأساسي (AudioTrack) بتحويل معدل المقطع→الجهاز؛ ويُطبَّق المحرك متعدد الأطوار داخليًا في المسار الرطب لريفرب الالتفاف فوق 48 kHz. معطَّل أثناء Bit-Perfect (تدفق مباشر 1:1).';

  @override
  String get featureInfoVirtualizerTitle => 'توسيع مسرح الصوت (Virtualizer)';

  @override
  String get featureInfoVirtualizerSubtitle =>
      'توسعة ستيريو عبر Virtualizer في أندرويد';

  @override
  String get featureInfoVirtualizerDescription =>
      'يوسّع الحقل الستيريو عبر AudioEffect Virtualizer (0–1000 mB). في الأجهزة المزودة بـ Spatializer عتادي، تكون الأولوية لـ Spatializer ويُتجاوَز Virtualizer. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoSpatializerTitle => 'Spatializer عتادي';

  @override
  String get featureInfoSpatializerSubtitle =>
      'واجهة Spatializer في أندرويد + تتبع الرأس';

  @override
  String get featureInfoSpatializerDescription =>
      'يستخدم AudioManager.spatializer عند توفره (أندرويد 12L+). يوفّر صوتًا مكانيًا حقيقيًا إذا دعمه الجهاز؛ وإلا يحاكي عبر Virtualizer. يُدار بالتبادل مع Virtualizer.';

  @override
  String get featureInfoDynamicsTitle => 'ديناميكيات الاستوديو وMBC';

  @override
  String get featureInfoDynamicsSubtitle =>
      'MBC ثلاثي النطاقات + إعدادات المحدد';

  @override
  String get featureInfoDynamicsDescription =>
      'ضاغط متعدد النطاقات DynamicsProcessing (Studio Punch / Warm Analog / Vocal Focus / Night Leveller / Bass Tightener). يتحكم في العابر والجهارة. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoRoomCorrectionTitle => 'معالج تصحيح الغرفة';

  @override
  String get featureInfoRoomCorrectionSubtitle =>
      'قياس بمسح نغمي متدرج + مواءمة EQ';

  @override
  String get featureInfoRoomCorrectionDescription =>
      'يشغّل مسحًا نغميًا قصيرًا عبر مكبرات الصوت، ويسجله بالميكروفون، ويوفّق إعداد EQ لتصحيح الغرفة يسطّح الاستجابة المقيسة (مقيّد بنطاق EQ من +/-15 dB مع تنعيم النطاقات المتجاورة). يُطبَّق عبر مسار EQ العادي، لذا يشارك في تجاوز Bit-Perfect كأي إعداد EQ. ليس بديلًا عن المعالجة الصوتية.';

  @override
  String get featureInfoDsdNativeTitle => 'DSD (فك ترميز PCM / إخراج DoP)';

  @override
  String get featureInfoDsdNativeSubtitle =>
      'PCM افتراضيًا — DoP فقط مع DAC USB متوافق';

  @override
  String get featureInfoDsdNativeDescription =>
      'تُفكَّك ملفات DSD (DSF/DFF) إلى PCM عبر مفكك ترميز DSD الأصلي افتراضيًا وتتبع مسار DSP العادي. عندما يختار المستخدم إخراج DoP ويكون DAC USB قادر على حمله متصلًا، يُطوَّق تيار بتات DSD الخام كـ DSD over PCM (علامات متبادلة 0x05/0xFA) بمعدل DSD / 16 (DSD64 → 176.4 kHz، DSD128 → 352.8 kHz، DSD256 → 705.6 kHz) كي يبثّ DAC DSD أصليًا، في حاويات 24 بت أو 32 بت معبأة بالأصفار (قابلة للاختيار لأجهزة DAC التي تتطلب إطارات USB بسعة 32 بت). لا يُفعَّل DoP تلقائيًا أبدًا ويظل غير متاح عند عدم اكتشاف DAC USB متوافق. البث المباشر لـ DSD الأصلي الذي يتجاوز DoP غير مُنفَّذ في هذا الإصدار، لذا لا تُدَّعى قدرة DSD الأصلية بأكثر من DAC USB المكتشف.';

  @override
  String get featureInfoMqaTitle => 'MQA (Master Quality Authenticated)';

  @override
  String get featureInfoMqaSubtitle =>
      'مكتشف — فتح أساسي فقط، بلا عرض مصادق عليه';

  @override
  String get featureInfoMqaDescription =>
      'تُكتشف الملفات المشفرة بـ MQA من توقيعها وتُوسَم باسم \"MQA\" في ورقة الجودة. يتولى مفكك الترميز داخل التطبيق الفتح الأساسي؛ وعرض MQA الكامل المصادق عليه/الأصلي غير متاح في هذا الإصدار، لذا لا يُبلَّغ عن حالة MQA بصمت كـ lossless عادي ولا يُدَّعى إخراج MQA مصادق عليه أبدًا.';

  @override
  String get featureInfoGaplessTitle => 'تشغيل دون فواصل';

  @override
  String get featureInfoGaplessSubtitle => 'ConcatenatingAudioSource، بلا فجوة';

  @override
  String get featureInfoGaplessDescription =>
      'يربط المقاطع المتتالية بدقة العينة دون صمت. مثالي للألبومات الحية. متبادل الاستبعاد مع Crossfade — تفعيل أحدهما يفرض إيقاف الآخر.';

  @override
  String get featureInfoCrossfadeTitle => 'التداخل الصوتي (Crossfade)';

  @override
  String get featureInfoCrossfadeSubtitle => 'تلاشٍ متداخل بمشغلين من 0–12 s';

  @override
  String get featureInfoCrossfadeDescription =>
      'يخفت المقطع الحالي بينما يظهر التالي عبر ExoPlayer مزدوج. يتطلب تعطيل Gapless (لا يمكن أن يكون دون فواصل ومتخافتًا في آن واحد).';

  @override
  String get featureInfoReplayGainTitle => 'تطبيع ReplayGain';

  @override
  String get featureInfoReplayGainSubtitle =>
      'وسوم كسب المقطع / الألبوم في كسب مسبق أصلي';

  @override
  String get featureInfoReplayGainDescription =>
      'كسب مسبق أصلي شفاف بتاتيًا مدفوع بوسوم Track/Album Gain (تنعيم 20 ms، هامش 0.5 dB بين العينات، آمن من القص). ثم يحمل خلاط Dart مستوى صوت المستخدم فقط فلا يُطبَّق الكسب مرتين؛ ويلجأ DoP وأنظمة غير أندرويد إلى حسابات Dart. يتعارض مع تجاوز Bit-Perfect (أي كسب سيغيّر البتات). اضبطه على Off للحصول على حصري حقيقي.';

  @override
  String get featureInfoOemTitle => 'تحذير صوت OEM';

  @override
  String get featureInfoOemSubtitle =>
      'معالجة مزدوجة من Dolby / Dirac / SoundAlive';

  @override
  String get featureInfoOemDescription =>
      'تعمل التأثيرات على مستوى النظام (Dolby Atmos وXiaomi Sound وDirac) خارج التطبيق. وتشغيل DSP الخاص بـ Pulsr فوقها يسبب EQ مزدوجًا وقصًا. استخدم تفضيل DSP = أصلي أو عطّل تأثيرات النظام لأصفى صوت.';

  @override
  String get featureInfoVolumeBoostTitle => 'تعزيز مستوى الصوت';

  @override
  String get featureInfoVolumeBoostSubtitle => 'LoudnessEnhancer +10 dB';

  @override
  String get featureInfoVolumeBoostDescription =>
      'كسب LoudnessEnhancer العتادي (0–1000 mB). محدود بـ +6 dB مع مضخم السماعات لتجنب القص. معطَّل أثناء تجاوز Bit-Perfect (مستوى DAC العتادي فقط).';

  @override
  String get featureInfoSaturationTitle => 'تشبع توافقي / مُنشِّط';

  @override
  String get featureInfoSaturationSubtitle =>
      'شريط، صمام مفرغ (التوافقي الثاني)، أو Clase A تناظري بفرط أخذ عينات sinc 4×';

  @override
  String get featureInfoSaturationDescription =>
      'يولّد دفئًا تناظريًا غنيًا وكثافة توافقية. يقدّم 3 ملفات لون قابلة للاختيار: شريط (تشبع ناعم فردي الرتبة)، وصمام مفرغ (ثلاثي 6J1 غير متماثل بتوافقيات ثانية دافئة زوجية)، وClase A تناظري (استجابة محول عتيقة كاملة). يتميز بمانع تشويه aliasing متعدد الأطوار 4× وحجب DC. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoStereoWidthTitle =>
      'صورة ستيريو ثلاثية النطاقات وجهير أحادي';

  @override
  String get featureInfoStereoWidthSubtitle =>
      'عرض متعدد النطاقات + حماية طورية أحادية للجهير العميق';

  @override
  String get featureInfoStereoWidthDescription =>
      'صورة ستيريو متعددة النطاقات Mid/Side تستخدم تقاطعات Linkwitz-Riley خطية الطور. تتضمن عناصر تحكم بعرض مخصصة للمنخفض (<160 Hz) والمتوسط (160 Hz–2.5 kHz) والمرتفع (>2.5 kHz). يلغي عزل الجهير العميق الأحادي إلغاء الطور الستيريو للترددات المنخفضة والترشيح المشطي. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoLoudnessContourTitle =>
      'محيط الجهارة (Fletcher–Munson)';

  @override
  String get featureInfoLoudnessContourSubtitle =>
      'تعويض الجهير والأجيس المرتبط بمستوى الصوت';

  @override
  String get featureInfoLoudnessContourDescription =>
      'تقريب الجهارة المتساوية: مع انخفاض مستوى التشغيل، يُطبَّق رفع ناعم low-shelf (~100 Hz) ورفع أصغر high-shelf (~8 kHz) يتلاشيان عند المستوى الأقصى. يعمل في نطاق الكسب لكنه مكمّل لـ ReplayGain — فـ ReplayGain يسوّي المقاطع إلى هدف مشترك، بينما يواءم هذا المحيط النغمة مع مستوى الاستماع؛ ويمكن تشغيلهما معًا. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoSubCrossoverTitle =>
      'تقاطع مكبر الصوت الفرعي (إعادة توجيه الجهير)';

  @override
  String get featureInfoSubCrossoverSubtitle =>
      'Linkwitz-Riley من 60–150 Hz، جهير أحادي + تحديد مانع للفرقعات';

  @override
  String get featureInfoSubCrossoverDescription =>
      'إعادة توجيه الجهير لأنظمة الستيريو: يُمزج مجموع أحادي تمرير منخفض Linkwitz-Riley من الرتبة الرابعة في كلتا القناتين. يتميز بطرح القناة الجانبية للجهير الأحادي لإبقاء الجهير العميق قويًا ومتمركزًا أحاديًا، مع تحديد ناعم tanh مضاد للفرقعات لإزالة النقرات. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoDynamicEqTitle => 'EQ ديناميكي (خفض ورفع)';

  @override
  String get featureInfoDynamicEqSubtitle =>
      'مرشحات ديناميكية متعددة الأوضاع (Peaking، Low-Shelf، High-Shelf)';

  @override
  String get featureInfoDynamicEqDescription =>
      'معادلة ديناميكية لكل نطاق تدعم وضعي الخفض (ترويض الرنين) والرفع (توسيع العابر). قابلة للاختيار بين استجابات ديناميكية Peaking biquad وLow-Shelf وHigh-Shelf مع كشف ناعم للركبة. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoMultibandCompressorTitle =>
      'ضاغط متعدد النطاقات أصلي رباعي النطاقات';

  @override
  String get featureInfoMultibandCompressorSubtitle =>
      'تقاطعات Linkwitz-Riley من الرتبة الرابعة متوافقة الطور، C++ بلا زمن استجابة';

  @override
  String get featureInfoMultibandCompressorDescription =>
      'ضاغط ماسترينج استوديو احترافي رباعي النطاقات مدمج مباشرة في محرك DSP الأصلي بلغة C++. يستخدم تقاطعات Linkwitz-Riley من الرتبة الرابعة (LR4) لجمع مقدار مسطح بدقة مع صفر تشويه طور. يتميز بعتبة ونسبة وهجوم وإطلاق وركبة ناعمة وكسب تعويضي مستقلة لكل نطاق. يستبدل مسارات ضاغط HAL الهشة. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoDynamicBassTitle =>
      'الجهير الديناميكي (Dynamic System)';

  @override
  String get featureInfoDynamicBassSubtitle =>
      'دفعة جهير عميق متكيفة مع الغلاف وتوطين للسماعات';

  @override
  String get featureInfoDynamicBassDescription =>
      'مستوحى من Dynamic System الشهير في ViPER4Android. يستعيد الثقل المادي والدفعة الملموسة للسماعات عبر توسيع مقاطع الجهير الهادئة ديناميكيًا وتشبع ناعم للقمم العالية. يتميز باستخلاص Mid-Side للجهير العميق، وتركيب توافقي نفسي-صوتي، و9 إعدادات معايرة كلاسيكية لأجهزة السماعات. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoViperDdcTitle =>
      'ViPER-DDC (التصحيح الديناميكي الرقمي)';

  @override
  String get featureInfoViperDdcSubtitle => 'طابع سماعة العتاد وخطية التردد';

  @override
  String get featureInfoViperDdcDescription =>
      'يحمّل ملفات تصحيح ViPER-DDC (.vdc) الأصلية. ينفّذ ترشيح ستيريو Direct Form II لأقسام من الرتبة الثانية (SOS) عالية الرتبة مع تكييف معدل العينات في الوقت الحقيقي (44.1 kHz / 48 kHz). يحيّد بدقة رنين كل سماعة على حدة. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoArbitraryEqTitle => 'EQ استجابة تعسفية (GraphicEq)';

  @override
  String get featureInfoArbitraryEqSubtitle =>
      'محلل منحنى GraphicEq من EqualizerAPO ومرشح FIR بـ512 صنبورًا';

  @override
  String get featureInfoArbitraryEqDescription =>
      'يحلل مواصفات المنحنى القياسية من EqualizerAPO \"GraphicEq: <freq> <gain>; ...\". يحسب استجابة التردد المستوفاة لوغاريتميًا ويصنع استجابة نبضية FIR مُنوَّفة بـ512 صنبورًا للمطابقة الصوتية الدقيقة. طور أدنى افتراضيًا (بلا تأخير إضافي)؛ فعّل FIR خطي الطور لتأخير مجموعة ثابت وطور دقيق بتكلفة رنين مسبق. معطَّل أثناء Bit-Perfect.';

  @override
  String get featureInfoLiveProgTitle => 'DSP قابل للبرمجة مباشرة (برمجة EEL)';

  @override
  String get featureInfoLiveProgSubtitle =>
      'آلة بايت كود DSP صوتية مخصصة في الوقت الحقيقي';

  @override
  String get featureInfoLiveProgDescription =>
      'اكتب خوارزميات DSP صوتية مخصصة بصياغة برمجة Jesusonic / EEL مباشرة على هاتفك. يُترجم الكود مباشرة إلى بايت كود آمن بلا زمن استجابة يُنفَّذ لكل عينة داخل خيط الصوت الأصلي عالي الأولوية. يدعم @init و@sample والمنزلقات 1..8 ودوال رياضية متسامية شاملة. معطَّل أثناء Bit-Perfect.';

  @override
  String get conflictWithAllDspBypassDsp => 'كل DSP عند تفعيل \"تجاوز DSP\"';

  @override
  String get conflictWithBitPerfect => 'تجاوز Bit-Perfect';

  @override
  String get conflictWithEqReplayGainEffectsCrossfade =>
      'EQ / ReplayGain / التأثيرات / Crossfade';

  @override
  String get conflictWithCrossfade => 'التداخل الصوتي (>0 ث)';

  @override
  String get conflictWithGapless => 'دون فواصل';

  @override
  String get conflictWithResampler => 'تجاوز Bit-Perfect / مباشر';

  @override
  String get conflictWithVirtualizer => 'تجاوز Bit-Perfect، Spatializer عتادي';

  @override
  String get conflictAaudioDirect =>
      'معطَّل: AAudio Direct مفعّل — يتجاوز سلسلة DSP في ExoPlayer (EQ، السرعة/النغمة، تخطي الصمت، Crossfade). أوقفه لإعادة تفعيل DSP.';

  @override
  String get conflictDsdDop =>
      'معطَّل: يجري تشغيل DSD over PCM (DoP) — أي DSP أو كسب سيفسد حامل DoP. بدّل إخراج DSD إلى PCM لإعادة تفعيل DSP.';

  @override
  String get conflictDspBitPerfectBypass =>
      'معطَّل: تجاوز Bit-Perfect مفعّل — سيغيّر هذا DSP التيار البتاتي الحصري. أوقف Bit-Perfect أو \"تجاوز DSP\" لتمكينه.';

  @override
  String get conflictBtBitPerfectUnsupported =>
      'لا يمكن التفعيل: البلوتوث يحوّل الترميز (SBC/AAC/LDAC/LC3) — Bit-Perfect فقط على DAC USB.';

  @override
  String get conflictRequiresAndroid14 =>
      'يتطلب أندرويد 14+ لإخراج Bit-Perfect عبر USB.';

  @override
  String get conflictExclusiveRequiresUsbDac =>
      'لا يمكن التفعيل: لا يكشف أندرويد الإخراج الحصري إلا لأجهزة DAC USB. تظل الدقة العالية السلكية تُشغَّل مباشرة عندما يدعمها الجهاز.';

  @override
  String get conflictNoMixerAttributes =>
      'لا يعلن DAC USB هذا عن تهيئة خلاط حصرية.';

  @override
  String get conflictUsbNotSupported =>
      'لا يدعم Android الإخراج الحصري بالبت المثالي لمحول USB DAC هذا.';

  @override
  String get conflictTargetFormatUnavailable =>
      'لا يوفر محول USB DAC هذا معدل العينات / عمق البت المحدد في الوضع الحصري.';

  @override
  String get conflictSetMixerAttributesFailed =>
      'رفض Android الوضع الحصري لمحول USB DAC هذا (قد يستخدمه تطبيق آخر).';

  @override
  String get conflictExclusiveApiUnavailable =>
      'واجهة برمجة تطبيقات الإخراج الحصري غير متوفرة على هذا الجهاز.';

  @override
  String get strictBitPerfectUnsupportedDevice =>
      'البت المثالي الصارم غير مدعوم من جهاز الإخراج الحالي.';

  @override
  String get directUsbStreamStopFailed => 'تعذر إيقاف تدفق USB السابق.';

  @override
  String get directUsbStreamStopFailedRetry =>
      'تعذر إيقاف تدفق USB السابق. أعد محاولة تعطيل البت المثالي.';

  @override
  String get dspBypassUpdateFailed =>
      'فشل تحديث تجاوز معالجة الإشارة الرقمية الأصلية.';

  @override
  String get directUsbSinkSwitchOwnershipFailed =>
      'تعذر إيقاف تدفق USB المباشر؛ لم يتم تبديل الإخراج ولا يزال البت المثالي يمتلك إخراج DAC السابق.';

  @override
  String get outputCannotApplySampleRate =>
      'لا يمكن لهذا الإخراج تطبيق معدل العينات المطلوب.';

  @override
  String get outputCannotApplyBitDepth =>
      'لا يمكن لهذا الإخراج تطبيق عمق البت المطلوب.';

  @override
  String get cannotOpenBluetoothCodecSettings =>
      'تعذر فتح إعدادات برنامج ترميز البلوتوث.';

  @override
  String directUsbSuspendedArmed(String message) {
    return '$message يظل البت المثالي جاهزاً ويستأنف عند تشغيل مسار مدعوم.';
  }

  @override
  String directUsbStopFailedStillOwns(String message) {
    return '$message تعذر إيقاف تدفق USB المباشر؛ لا يزال يمتلك الإخراج. أعد المحاولة أو عطل البت المثالي.';
  }

  @override
  String get dspBypassOrCrossfadeDisableFailed =>
      'فشل تفعيل تجاوز معالجة الإشارة الرقمية أو تعطيل Crossfade.';

  @override
  String conflictGaplessNeedsZeroCrossfade(String crossfadeSeconds) {
    return 'معطَّل: Crossfade عند $crossfadeSeconds s — التشغيل دون فواصل يتطلب 0 s. اضبط Crossfade على 0 لتمكين التشغيل دون فواصل.';
  }

  @override
  String get conflictCrossfadeNeedsGaplessOff =>
      'معطَّل: التشغيل دون فواصل مفعّل — يحتاج Crossfade إلى إيقافه. عطّل التشغيل دون فواصل لتمكين Crossfade.';

  @override
  String get conflictStrictBitPerfectActive =>
      'Bit-Perfect الصارم مفعّل: EQ وReplayGain وVirtualizer/Dynamics وCrossfade مكتومة كي تصل عينات المصدر الدقيقة إلى DAC. أوقف Bit-Perfect الصارم لإعادة تفعيلها.';

  @override
  String get conflictCrossfadeBitPerfectBypass =>
      'معطَّل: تجاوز Bit-Perfect مفعّل — يتداخل Crossfade بين مقطعين وسيغيّر تيار البتات. أوقف Bit-Perfect (أو تجاوز DSP الخاص به) لاستخدام Crossfade.';

  @override
  String get conflictSpeedBitPerfectBypass =>
      'معطَّل: تجاوز Bit-Perfect مفعّل — تغيير السرعة أو النغمة يعيد أخذ العينات ويُغيّر تدفق البتات الحصري. أعد السرعة إلى 1.0× أو أوقف Bit-Perfect.';

  @override
  String get conflictSilenceSkipBitPerfectBypass =>
      'معطَّل: تجاوز Bit-Perfect مفعّل — تخطي الصمت يعدّل تدفق العينات. أوقف Bit-Perfect (أو تجاوز DSP) لاستخدامه.';

  @override
  String get conflictNoDeviceDetected =>
      'لا يمكن التفعيل: لم يُكتشف أي جهاز إخراج بعد. وصّل DAC USB وأعد المحاولة.';

  @override
  String get conflictNoExclusiveMixer =>
      'لا يمكن التفعيل: مسار الإخراج هذا لا يكشف سمات خلاط Bit-Perfect حصرية.';

  @override
  String get conflictAaudioDirectCrossfade =>
      'معطَّل: AAudio Direct مفعّل — يُطبَّق Crossfade في سلسلة DSP في ExoPlayer التي يتجاوزها. أوقف AAudio Direct لاستخدام Crossfade.';

  @override
  String get conflictOemDoubleProcessing =>
      'تحذير: Dolby/Dirac في النظام نشط — تشغيل DSP الخاص بـ Pulsr فوقه يسبب معالجة مزدوجة. يُفضَّل تفضيل DSP = أصلي وتعطيل تأثيرات النظام.';

  @override
  String conflictVolumeBoostClipping(
      String preampDb, String boostDb, String totalDb) {
    return 'خطر القص: مضخم EQ المسبق ($preampDb dB) + التعزيز (+$boostDb dB) = +$totalDb dB، فوق مقياس 0 dBFS الكامل.';
  }

  @override
  String get conflictHighBoostDistortion =>
      'قد يسبب التعزيز العالي تشوهًا أو إجهادًا سمعيًا.';

  @override
  String get swipeToPlayNextFavoriteHint =>
      'اسحب للتشغيل التالي أو الإضافة إلى المفضلة';

  @override
  String removeSelectedDownloadsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إزالة $count تنزيلات محددة؟',
      one: 'إزالة التنزيل المحدد؟',
    );
    return '$_temp0';
  }

  @override
  String get equalizerResponseCurve => 'منحنى استجابة المُعادِل';

  @override
  String get maxVolume => 'الحد الأقصى للصوت';

  @override
  String get pageLoadingProgress => 'تقدّم تحميل الصفحة';

  @override
  String get albumArtworkLabel => 'صورة الألبوم';

  @override
  String failedToApplyLabel(String label) {
    return 'تعذّر تطبيق $label';
  }

  @override
  String get bitPerfectConflictTitle =>
      'تعطيل هذه الميزات لاستخدام Bit-Perfect؟';

  @override
  String get bitPerfectConflictBody =>
      'يرسل Bit-Perfect الصوت الأصلي دون تعديل إلى DAC عبر USB. هذه الميزات تغيّر الصوت وهي غير متوافقة:';

  @override
  String get bitPerfectDisableAndEnable => 'تعطيل وتفعيل';

  @override
  String get lyricsShiftEarlier => 'تقديم';

  @override
  String get lyricsShiftLater => 'تأخير';

  @override
  String get settingsSetUpSound => 'إعداد الصوت';

  @override
  String get settingsSetUpSoundDesc => 'معالج إعداد الصوت في 3 خطوات سريعة';

  @override
  String get settingsAdvancedAudioTitle => 'متقدم';

  @override
  String get settingsAdvancedAudioDesc =>
      'حجم الذاكرة الوسيطة ومسار التعويم والتفاوض';

  @override
  String get settingsAccessibilityAndComfort => 'إمكانية الوصول والراحة';

  @override
  String get settingsAccessibilityAndComfortSubtitle =>
      'التباين، الحركة، الراحة البصرية وتأثيرات الصوت';

  @override
  String get settingsWizardTitle => 'معالج إعداد الصوت';

  @override
  String get settingsWizardStep1Title => 'نوع الإخراج';

  @override
  String get settingsWizardStep1Subtitle => 'حدد جهاز الاستماع الأساسي';

  @override
  String get settingsWizardStep2Title => 'أولوية الصوت';

  @override
  String get settingsWizardStep2Subtitle => 'اختر كيفية تحسين معالجة الصوت';

  @override
  String get settingsWizardStep3Title => 'الانتقال بين المقاطع';

  @override
  String get settingsWizardStep3Subtitle => 'اختر تشغيل متصل أو تلاشي متقاطع';

  @override
  String get settingsWizardFidelity => 'أقصى دقة';

  @override
  String get settingsWizardFidelityDesc =>
      'بث مباشر Bit-Perfect مع تجاوز كافة معالجات DSP';

  @override
  String get settingsWizardBalanced => 'متوازن';

  @override
  String get settingsWizardBalancedDesc =>
      'تشغيل سلس وتسوية مستوى الصوت ومُعادل غني';

  @override
  String get settingsWizardDataSaver => 'توفير البيانات';

  @override
  String get settingsWizardDataSaverDesc => 'معدل بث أقل وذاكرة مؤقتة فعالة';

  @override
  String get settingsWizardApply => 'تطبيق الإعداد';

  @override
  String get dockStyleDefaultBestFor =>
      'الأفضل للتصفح المتوازن بيد واحدة مع التحكم الكامل';

  @override
  String get dockStyleSystemBestFor =>
      'الأفضل للشاشات المدمجة وأقصى مساحة للمحتوى';

  @override
  String get dockStyleMiniTopBestFor =>
      'الأفضل للاستماع النشط والوصول السريع إلى المشغل';

  @override
  String get dockStyleNavTopBestFor =>
      'الأفضل للاستكشاف العميق للمكتبة وقوائم التشغيل';

  @override
  String get dockStylePreviewBadge => 'معاينة مباشرة';

  @override
  String get dockStyleNowPlaying => 'قيد التشغيل الآن';

  @override
  String get shortcutHelpTitle => 'اختصارات لوحة المفاتيح';

  @override
  String get shortcutHelpSubtitle =>
      'مفاتيح التنقل السريع لسطح المكتب والأجهزة اللوحية';

  @override
  String get shortcutPlayPause => 'تشغيل / إيقاف مؤقت';

  @override
  String get shortcutPlayPauseDesc => 'تبديل حالة التشغيل';

  @override
  String get shortcutSeekForward => 'تقديم سريع';

  @override
  String get shortcutSeekForwardDesc => 'القفز للأمام 10 ثوانٍ';

  @override
  String get shortcutSeekBackward => 'إرجاع';

  @override
  String get shortcutSeekBackwardDesc => 'القفز للخلف 10 ثوانٍ';

  @override
  String get shortcutVolumeUp => 'رفع الصوت';

  @override
  String get shortcutVolumeUpDesc => 'زيادة مستوى الصوت بنسبة 5%';

  @override
  String get shortcutVolumeDown => 'خفض الصوت';

  @override
  String get shortcutVolumeDownDesc => 'تقليل مستوى الصوت بنسبة 5%';

  @override
  String get shortcutNext => 'المقطع التالي';

  @override
  String get shortcutNextDesc =>
      'الانتقال إلى الأغنية التالية في قائمة الانتظار';

  @override
  String get shortcutPrevious => 'المقطع السابق';

  @override
  String get shortcutPreviousDesc =>
      'إعادة تشغيل المقطع أو الرجوع للأغنية السابقة';

  @override
  String get shortcutMute => 'كتم الصوت';

  @override
  String get shortcutMuteDesc => 'كتم أو استعادة مستوى الصوت';

  @override
  String get shortcutLyrics => 'تبديل الكلمات';

  @override
  String get shortcutLyricsDesc => 'إظهار أو إخفاء كلمات الأغاني المتزامنة';

  @override
  String get shortcutQueue => 'تبديل قائمة الانتظار';

  @override
  String get shortcutQueueDesc => 'فتح أو إغلاق لوحة قائمة الانتظار';

  @override
  String get shortcutFavorite => 'تبديل المفضلة';

  @override
  String get shortcutFavoriteDesc => 'إضافة أو إزالة المقطع الحالي من المفضلة';

  @override
  String get shortcutHelp => 'دليل الاختصارات';

  @override
  String get shortcutHelpDesc => 'عرض قائمة اختصارات لوحة المفاتيح';

  @override
  String get browseOverflowLabel => 'تصفح';

  @override
  String get batchActionsSheetTitle => 'إجراءات مجمعة';

  @override
  String batchActionsSelected(int count) {
    return '$count محددة · الإجراءات';
  }

  @override
  String get browseAllGenresFallback => 'جميع الأنواع';

  @override
  String get statsTimeRange7Days => '٧ أيام';

  @override
  String get statsTimeRange30Days => '٣٠ يوماً';

  @override
  String get statsTimeRangeAllTime => 'كل الوقت';

  @override
  String get unifiedFavoritesHeader => 'مجموعة المفضلة';

  @override
  String get unifiedFavoritesHeaderSubtitle =>
      'جميع مقاطعك المفضلة والمميزة في مكان واحد';

  @override
  String get unifiedFavoritesViewAll => 'فتح المفضلة بالكامل';

  @override
  String get folderPersistentExcludedBadge => 'مستبعد من الفحص';

  @override
  String get audioQualityCapabilityProbe =>
      'فحص القدرات فقط؛ لا يُقاس تنسيق مخرج العتاد.';

  @override
  String get audioQualityOutputSwitchUnavailable =>
      'تبديل المخرج غير متاح لمحرك التشغيل هذا.';

  @override
  String get audioQualityFormatFollowsEngine =>
      'يتبع التنسيق محرك التشغيل. التحويل اليدوي غير متاح.';

  @override
  String get upNext => 'التالي';

  @override
  String get proBadge => 'PRO';

  @override
  String get nowPlayingPreview => '▶ قيد التشغيل الآن';

  @override
  String get compactView => 'العرض المصغر';

  @override
  String get bootConfigurationError => 'لا يمكن تشغيل Pulsr بهذا الإعداد';

  @override
  String get bootStartupFailed => 'تعذّر إكمال تشغيل Pulsr';

  @override
  String get bootStartupFailedMessage =>
      'لم تصبح مكوّنات التشغيل جاهزة في الوقت المحدد. إعادة المحاولة تحلّ عادةً مشكلة بدء التشغيل البطيء.';

  @override
  String get dspResyncAction => 'إعادة مزامنة DSP';

  @override
  String get dspResyncing => 'جارٍ إعادة مزامنة DSP...';

  @override
  String get dspResyncSuccess => 'تمت إعادة مزامنة محرك وتأثيرات DSP بنجاح';

  @override
  String dspResyncFailure(String error) {
    return 'فشلت إعادة مزامنة DSP: $error';
  }

  @override
  String get dspReliabilityTitle => 'تشخيصات الموثوقية';

  @override
  String get dspNativeSetterRejections => 'رفض الإعدادات الأصلية';

  @override
  String get dspBridgeTimeouts => 'مهلات الجسر';

  @override
  String get dspRouteResyncFailures => 'فشل مزامنة المسار';

  @override
  String get dspSessionReattachFailures => 'فشل إعادة ربط الجلسة';

  @override
  String get dspAutoDegradeEvents => 'التخفيض التلقائي (تفعيل/استعادة)';

  @override
  String get dspResetCounters => 'تصفير العدادات';

  @override
  String get dspLatestError => 'آخر خطأ منقح في الجسر';

  @override
  String get quranNoMetadataTitle => 'لا تتوفر بيانات وصفية للقرآن';

  @override
  String get quranNoMetadataDesc =>
      'هذا المسار لا يحتوي على بيانات قرآنية معتمدة (سورة/آية). تتبع الآيات والعلامات معزول تماماً عن الموسيقى العادية.';

  @override
  String quranBookmarkSaved(String surah, int ayah) {
    return 'تم حفظ علامة القرآن: $surah آية $ayah';
  }

  @override
  String quranResumePrompt(String surah, int ayah, String time) {
    return 'متابعة $surah • آية $ayah ($time)';
  }

  @override
  String get quranSaveBookmark => 'حفظ علامة القرآن';

  @override
  String get quranClearBookmark => 'مسح علامة القرآن';

  @override
  String get quranRepeatAyah => 'تكرار الآية';

  @override
  String get quranRepeatRange => 'تكرار النطاق';

  @override
  String get quranRepeatOff => 'التكرار: متوقف';

  @override
  String get ambientSounds => 'الأصوات المحيطة';

  @override
  String get ambientSoundsDesc => 'صوت خلفي مريح أثناء الاستماع';

  @override
  String get ambientSoundVolume => 'مستوى الصوت';

  @override
  String get ambientSoundError => 'تعذر تحميل الصوت المحيط. تحقق من اتصالك.';

  @override
  String batchCappedTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم تخطي $count مسارات (حد الدفعة)',
      one: 'تم تخطي مسار واحد (حد الدفعة)',
    );
    return '$_temp0';
  }

  @override
  String batchFailedTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'فشل $count مسارات',
      one: 'فشل مسار واحد',
    );
    return '$_temp0';
  }

  @override
  String batchFailedTracksWithError(int count, String error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'فشل $count مسارات ($error)',
      one: 'فشل مسار واحد ($error)',
    );
    return '$_temp0';
  }

  @override
  String batchSkippedLocalTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم تخطي $count مسارات محلية',
      one: 'تم تخطي مسار محلي واحد',
    );
    return '$_temp0';
  }

  @override
  String queueRecentlyPlayed(Object count) {
    return 'تم تشغيلها مؤخرًا ($count)';
  }

  @override
  String get queueAutoplayOn => 'التشغيل التلقائي: مفعّل';

  @override
  String get queueAutoplayOff => 'التشغيل التلقائي: متوقف';

  @override
  String get queueReordered => 'تمت إعادة ترتيب قائمة الانتظار';

  @override
  String downloadsProgressSummary(
      Object active, Object completed, Object total) {
    return 'جارٍ التنزيل $active • اكتمل $completed/$total';
  }

  @override
  String downloadsRequeued(Object count) {
    return 'أُعيدت $count إلى قائمة الانتظار';
  }

  @override
  String get partyListenTogether => 'الاستماع معًا';

  @override
  String get partyServerSettings => 'إعدادات الخادم';

  @override
  String get partyServerConfiguration => 'إعداد الخادم';

  @override
  String get partyServerUrl => 'عنوان الخادم';

  @override
  String get partyResetDefault => 'استعادة الافتراضي';

  @override
  String get partySyncDescription =>
      'زامن الموسيقى عبر عدة أجهزة في الوقت الفعلي.';

  @override
  String get partyDisplayNameHint => 'اسم العرض (اختياري)';

  @override
  String get partyCreateNew => 'إنشاء جلسة جديدة';

  @override
  String get partyOrJoinByCode => 'أو انضم بالرمز';

  @override
  String get partyJoin => 'انضمام';

  @override
  String get partyRoomCode => 'رمز الغرفة';

  @override
  String get partyCopyInvite => 'نسخ رابط الدعوة';

  @override
  String get partyShareInvite => 'مشاركة الدعوة';

  @override
  String partySyncedRtt(Object rtt) {
    return 'متزامن (زمن الاستجابة: $rtt مللي ثانية)';
  }

  @override
  String get partySynchronizingClock => 'جارٍ مزامنة الساعة...';

  @override
  String get partyHost => 'المضيف';

  @override
  String partyMembers(Object count, Object max) {
    return 'الأعضاء ($count/$max)';
  }

  @override
  String get partyHostMember => 'المضيف';

  @override
  String get partyLeave => 'مغادرة الجلسة';

  @override
  String get partyUnableReconnect =>
      'تعذر إعادة الاتصال بالجلسة. تحقق من اتصالك.';

  @override
  String partyShareText(Object link) {
    return 'انضم إلى جلسة الاستماع على Pulsr: $link';
  }

  @override
  String partyShareSubject(Object code) {
    return 'جلسة استماع Pulsr $code';
  }

  @override
  String get radioDuplicateUrl => 'يوجد بالفعل محطة بهذا الرابط.';

  @override
  String get lyricsTrackChanged =>
      'تغيّر المقطع المشغّل. أعد فتح محرر الكلمات لهذا المقطع.';

  @override
  String get lyricsTranslationUnavailable => 'الترجمة غير متاحة الآن.';

  @override
  String get discardChangesTitle => 'تجاهل التغييرات؟';

  @override
  String get discardChangesBody => 'ستفقد التعديلات غير المحفوظة.';

  @override
  String onboardingPageIndicator(Object count, Object index) {
    return 'الصفحة $index من $count';
  }

  @override
  String get smartFieldLabel => 'الحقل';

  @override
  String get smartOperatorLabel => 'العامل';

  @override
  String abLoopPointA(Object time) {
    return 'نقطة التكرار A $time';
  }

  @override
  String get abLoopSetA => 'تعيين نقطة التكرار A';

  @override
  String abLoopPointB(Object time) {
    return 'نقطة التكرار B $time';
  }

  @override
  String get abLoopSetB => 'تعيين نقطة التكرار B';

  @override
  String get playerNoPlayableTracks =>
      'لا توجد مقاطع قابلة للتشغيل في قائمة الانتظار';

  @override
  String get discard => 'تجاهل';

  @override
  String get reorderSongs => 'إعادة ترتيب الأغاني';

  @override
  String get reorderFailed => 'تعذر حفظ الترتيب الجديد';

  @override
  String get reorderInstructions =>
      'اسحب لإعادة الترتيب. حدد المقاطع لنقلها دفعة واحدة.';

  @override
  String get moveToTop => 'نقل إلى الأعلى';

  @override
  String get moveToBottom => 'نقل إلى الأسفل';

  @override
  String get moveToPosition => 'نقل إلى موضع';

  @override
  String enterPosition(int total) {
    return 'أدخل رقم الموضع (1 - $total)';
  }

  @override
  String get position => 'الموضع';

  @override
  String get reorderDone => 'تم';

  @override
  String get customOrder => 'ترتيب مخصص';

  @override
  String get cachedCopy => 'محفوظة محليًا';

  @override
  String onlineCacheProgress(int done, int total) {
    return 'جارٍ حفظ المكتبة… $done/$total';
  }

  @override
  String get canvasEffects => 'تأثيرات كانفس';

  @override
  String get canvasEffectsSubtitle => 'حركة فنية متحركة في المشغل';

  @override
  String get saveImage => 'حفظ الصورة';

  @override
  String get discordAccountDisconnected => 'تم فصل حساب ديسكورد';

  @override
  String get lyricsShareTitle => 'مشاركة بطاقة الكلمات';

  @override
  String get lyricsShareLimitHint =>
      'يمكنك اختيار ما يصل إلى 6 أسطر لبطاقة القصة.';

  @override
  String lyricsShareSelectionCount(Object count) {
    return '$count/6 أسطر';
  }

  @override
  String get lyricsSharePickHint => 'اختر من 1 إلى 6 أسطر لإنشاء بطاقة 9:16.';

  @override
  String get cassetteTapeType => 'النوع II • CrO₂';

  @override
  String get cassetteEqSpec => 'معايرة 70µs • HI-FI';

  @override
  String cdTrackNumber(String number) {
    return 'المقطع $number';
  }

  @override
  String get deselectAllAction => 'إلغاء تحديد الكل';

  @override
  String clearCompletedDownloadsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إزالة $count تنزيلات مكتملة؟',
      one: 'إزالة تنزيل مكتمل واحد؟',
    );
    return '$_temp0';
  }

  @override
  String get ambientEffectsHeader => 'المؤثرات';

  @override
  String get ambientVolumesHeader => 'مستويات الصوت';

  @override
  String get ambientPausedWithPlayer => 'متوقف مع المشغل';

  @override
  String get ambientStatusPlaying => 'يعمل';

  @override
  String get ambientStatusPaused => 'متوقف مؤقتًا';

  @override
  String ambientActiveCount(int count) {
    return '$count مفعّل';
  }

  @override
  String get ambientMasterVolume => 'المستوى العام';

  @override
  String get ambientSleepTimer => 'مؤقت النوم';

  @override
  String get ambientSleepTimerOff => 'إيقاف';

  @override
  String ambientSleepTimerMinutes(int minutes) {
    return '$minutes د';
  }

  @override
  String get ambientSaveMix => 'حفظ المزيج';

  @override
  String get ambientMixName => 'اسم المزيج';

  @override
  String get ambientSavedMixes => 'المزيجات المحفوظة';

  @override
  String get ambientSave => 'حفظ';

  @override
  String get ambientCancel => 'إلغاء';

  @override
  String get ambientAllowDuringQuran => 'استمرار التشغيل في وضع القرآن';

  @override
  String get discordRichPresenceTitle => 'الحضور الغني على Discord';

  @override
  String get discordRichPresenceSubtitle =>
      'اعرض الأغنية قيد التشغيل حاليًا على ملفك الشخصي';

  @override
  String get discordRichPresenceStatus => 'حالة الحضور الغني';

  @override
  String get discordStatusStreaming => 'نشطة (تُبث إلى Discord)';

  @override
  String get discordStatusInactive => 'معطّلة';

  @override
  String get discordTokenRequiredFirst => 'يرجى إدخال رمز مستخدم Discord أولًا';

  @override
  String get discordUserTokenLabel => 'رمز مستخدم Discord';

  @override
  String get discordEnterTokenLabel => 'أدخل رمز Discord';

  @override
  String get discordTokenHelp =>
      'رمز مستخدم حساب Discord الخاص بك (ترويسة Authorization). يُحفظ محليًا في إعدادات التطبيق.';

  @override
  String get discordTokenHint => 'الصق الرمز هنا...';

  @override
  String get discordUpdateToken => 'تحديث الرمز';

  @override
  String get discordConnectAccount => 'ربط الحساب';

  @override
  String discordConnectedAs(String name, String username) {
    return 'تم الاتصال باسم $name (@$username)';
  }

  @override
  String get discordTokenVerifyFailed =>
      'تعذّر التحقق من الرمز. يرجى مراجعته والمحاولة مرة أخرى.';

  @override
  String get updateAvailableTitle => 'يتوفر تحديث';

  @override
  String updateCurrentVersionSuffix(String version) {
    return '(الحالي: $version)';
  }

  @override
  String get updateDownloading => 'جارٍ تنزيل التحديث...';

  @override
  String get updateLater => 'لاحقًا';

  @override
  String get updateInstallNow => 'تثبيت الآن';

  @override
  String get updateDownloadAndInstall => 'تنزيل وتثبيت';

  @override
  String get updateChecking => 'جارٍ التحقق من التحديثات...';

  @override
  String updateUpToDate(String version) {
    return 'أنت تستخدم أحدث إصدار ($version)';
  }

  @override
  String get pureIntegrityCheckFailed =>
      'فشل فحص سلامة إصدار Pulsr Pure: هذا البناء يستطيع الوصول إلى الشبكة.';

  @override
  String get backgroundMediaControlsUnavailable =>
      'أدوات التحكم في الوسائط في الخلفية غير متاحة في هذا التشغيل. تعمل الوسائط، لكن تعذّر بدء أزرار شاشة القفل.';

  @override
  String get discordTokenEmpty => 'لا يمكن أن يكون الرمز فارغًا';

  @override
  String get radioCardsTitle => 'بطاقات الراديو';

  @override
  String get radioCardsRestoreHint =>
      'يمكنك إظهارها مجددًا في أي وقت من صفحة الراديو';

  @override
  String get hideRadioCardsFromHome => 'إخفاء بطاقات الراديو من الرئيسية';

  @override
  String get hideRadioCardsSubtitle =>
      'إخفاء شريط راديو القرآن من الصفحة الرئيسية';

  @override
  String get radioCardsHiddenToast =>
      'تم إخفاء بطاقات الراديو. يمكنك إظهارها من صفحة الراديو.';

  @override
  String get radioCardsVisibleOnHome => 'بطاقات الراديو ظاهرة في الرئيسية';

  @override
  String get holyQuranRadio => 'إذاعة القرآن الكريم';

  @override
  String get radioNowPlayingSemantics => 'قيد التشغيل، اضغط للإيقاف';

  @override
  String get radioTapToPlaySemantics => 'اضغط للتشغيل';

  @override
  String get radioLiveOnAirBadge => 'بث مباشر';

  @override
  String get radioLiveShortBadge => 'بث حي';

  @override
  String get radioListenNow => 'استمع الآن';

  @override
  String get viewAllRadioStations => 'عرض كل محطات الراديو';

  @override
  String get radioCardsHiddenFromHome => 'بطاقات الراديو مخفية من الرئيسية';

  @override
  String get tapToRestoreRadioCards =>
      'انقر هنا لإعادة إظهارها في الشاشة الرئيسية';

  @override
  String get radioCardsRestoredToast =>
      'تمت استعادة بطاقات الراديو في الشاشة الرئيسية';

  @override
  String get pinRadioCardToFirst => 'تثبيت في المقدمة';

  @override
  String get pinRadioCardToFirstSubtitle => 'إبقاء هذه الإذاعة في أول بطاقة';

  @override
  String get unpinRadioCard => 'إلغاء التثبيت';

  @override
  String get unpinRadioCardSubtitle => 'إرجاع هذه الإذاعة لترتيبها الطبيعي';

  @override
  String get radioCardPinnedToast => 'تم تثبيت الإذاعة في المقدمة';

  @override
  String get radioCardUnpinnedToast => 'تم إلغاء تثبيت الإذاعة';

  @override
  String get sortRadioCardsTitle => 'ترتيب البطاقات';

  @override
  String get sortRadioCardsDefault => 'الافتراضي';

  @override
  String get sortRadioCardsAlphabetical => 'أبجدي';

  @override
  String get sortRadioCardsRecent => 'الأحدث تشغيلًا';

  @override
  String get resetRadioCardOrder => 'إعادة ضبط';

  @override
  String get radioCardOrderResetToast => 'تمت إعادة ترتيب البطاقات للافتراضي';

  @override
  String get radioShowAction => 'إظهار';

  @override
  String get radioShowCardsTooltip => 'إظهار بطاقات الراديو في الرئيسية';

  @override
  String get radioCancelImageAction => 'إلغاء الصورة';

  @override
  String get ambientEffectRain => 'مطر';

  @override
  String get ambientEffectFire => 'نار';

  @override
  String get ambientEffectForest => 'غابة';

  @override
  String get ambientEffectOcean => 'محيط';

  @override
  String get ambientEffectWind => 'رياح';

  @override
  String get ambientEffectThunder => 'رعد';

  @override
  String get ambientEffectBirds => 'طيور';

  @override
  String get ambientEffectCafe => 'مقهى';

  @override
  String get ambientEffectWhiteNoise => 'ضوضاء بيضاء';

  @override
  String get mediaControlUnfavorite => 'إزالة من المفضلة';

  @override
  String get ytmFallbackTrackTitle => 'مقطع من YouTube';

  @override
  String get fileIntentAudioFile => 'ملف صوتي';

  @override
  String get fileIntentExternalAudio => 'صوت خارجي';

  @override
  String get fileIntentFilesAlbum => 'الملفات';

  @override
  String dupReasonTitleArtist(int count) {
    return 'عنوان وفنان متطابق ($count نسخ)';
  }

  @override
  String get dupReasonChecksum =>
      'محتوى صوتي متطابق (تم التحقق بالبصمة الرقمية)';

  @override
  String get ytmBrowseChartsTitle => 'الأفضل ورائجًا';

  @override
  String get ytmBrowseChartsSubtitle => 'الأكثر تشغيلًا في الوقت الحالي';

  @override
  String get ytmBrowseNewReleasesTitle => 'إصدارات جديدة';

  @override
  String get ytmBrowseNewReleasesSubtitle => 'ألبومات وأغانٍ منفردة جديدة';

  @override
  String get ytmBrowseMoodsTitle => 'الحالات والأنواع';

  @override
  String get ytmBrowseMoodsSubtitle =>
      'أغانٍ رائجة من حالات وأنواع YouTube Music';

  @override
  String get ytmUnknownTitle => 'عنوان غير معروف';

  @override
  String get ytmAutoPlaylistAuthor => 'قائمة تشغيل تلقائية';

  @override
  String get ytmFallbackPlaylistTitle => 'قائمة تشغيل';

  @override
  String get suggestionHeavyRotationTitle => 'مزيج الأكثر تشغيلًا';

  @override
  String get suggestionHeavyRotationDesc => 'أكثر أغانٍ تشغيلًا لديك';

  @override
  String get suggestionForgottenFavoritesTitle => 'المفضلة المنسية';

  @override
  String get suggestionForgottenFavoritesDesc =>
      'أغانٍ مميزة لم تسمعها منذ فترة';

  @override
  String get suggestionHiResTitle => 'عرض عالي الدقة لعشاق الصوت';

  @override
  String get suggestionHiResDesc => 'جودة أستوديو 24-bit بلا فقد بيانات';

  @override
  String get suggestionEnergyBoostTitle => 'دفعة طاقة سريعة';

  @override
  String get suggestionEnergyBoostDesc => 'أغانٍ سريعة عالية الطاقة لبدء يومك';

  @override
  String get downloadErrorGeneric => 'فشل التنزيل';

  @override
  String fileIntentLoadTrackFailed(String detail) {
    return 'تعذّر تحميل مقطع YouTube: $detail';
  }

  @override
  String get karaokeScoreLabel => 'النتيجة';

  @override
  String eqWetMixPercent(String pct) {
    return '$pct% مبلل';
  }

  @override
  String wizardStepLabel(int step, int total) {
    return 'الخطوة $step من $total';
  }

  @override
  String get wizardUsbDacTitle => 'محول USB DAC / دونجل';

  @override
  String get wizardUsbDacSubtitle => 'محول DAC خارجي مع دعم البت الكامل وDSD';

  @override
  String get wizardBluetoothTitle => 'صوت Bluetooth';

  @override
  String get wizardBluetoothSubtitle =>
      'سماعات لاسلكية أو سماعات أذن أو صوت السيارة';

  @override
  String get wizardSpeakerTitle => 'مكبر الصوت / المدمج';

  @override
  String get wizardSpeakerSubtitle =>
      'مكبرات الهاتف مع تعديل الصوت والعلو من النظام';

  @override
  String get wizardWiredTitle => 'سماعات سلكية';

  @override
  String get wizardWiredSubtitle => 'موصل 3.5 مم أو سماعة تناظرية سلبية';

  @override
  String get wizardCrossfadeSubtitle => 'دمج سلس بين الأغانٍ لمدة 3.0 ثانية';

  @override
  String get wizardNoOverlapSubtitle => 'فصل قياسي للأغاني بدون أي تداخل';

  @override
  String get rcSnrExcellent => 'ممتاز';

  @override
  String get rcSnrGood => 'جيد';

  @override
  String get rcSnrModerate => 'ضوضاء متوسطة';

  @override
  String get rcPointListeningCenter => 'موضع الاستماع (المنتصف)';

  @override
  String get rcPointOneMeterLeft => 'متر واحد يسارًا';

  @override
  String get rcPointOneMeterRight => 'متر واحد يمينًا';

  @override
  String rcMeasuringPoint(String point) {
    return 'جارٍ قياس $point';
  }

  @override
  String rcPointOfTotal(int point, int total) {
    return 'النقطة $point من $total';
  }

  @override
  String rcPositionOfTotal(int point, int total) {
    return 'الموضع $point من $total';
  }

  @override
  String rcMoveDeviceTo(String point) {
    return 'انقل جهازك إلى: $point';
  }

  @override
  String rcMeasurePosition(int point) {
    return 'قس الموضع $point';
  }

  @override
  String rcFinishWithMeasurements(int count) {
    return 'أنهِ بالقياسات الحالية ($count/3)';
  }

  @override
  String rcSnrReading(String db, String label) {
    return 'نسبة الإشارة إلى الضوضاء: $db ديسيبل ($label)';
  }

  @override
  String rcMaxDeviation(String db) {
    return 'أقصى $db ديسيبل';
  }

  @override
  String get dspPrefNativeSubtitle =>
      'معالجة صوتية مخصّصة لحظية بدقة 64-bit مع EQ بارامتري وواحد ومحاكاة صدى تلافيفية وصوت Bit-Perfect.';

  @override
  String get dspPrefSystemSubtitle =>
      'مؤثرات صوتية من الشركة المصنّعة (Dolby Atmos وDirac وXiaomi Sound وغيرها) عبر مؤثرات نظام Android.';

  @override
  String get dspPrefAutoSubtitle =>
      'يستخدم معالجة Native Studio افتراضيًا ويعود إلى AudioFX من النظام عند عدم توفّر المحرك الأصلي.';

  @override
  String get badgeRecommended => 'موصى به';

  @override
  String get badgeSystem => 'النظام';

  @override
  String get badgeAuto => 'تلقائي';

  @override
  String get proxyPresetLocalHttp => 'HTTP محلي (8080)';

  @override
  String get proxyPresetLocalSocks => 'SOCKS5 محلي (1080)';

  @override
  String get semanticsStateOn => 'تشغيل';

  @override
  String get semanticsStateOff => 'إيقاف';

  @override
  String get autoEqLabel => 'AutoEq';

  @override
  String get outputBluetooth => 'بلوتوث';

  @override
  String get outputUsbDac => 'محول USB DAC';

  @override
  String get quranAutoDetectRecitations => 'كشف التلاوات تلقائيًا';

  @override
  String get autoPreampActiveClipping =>
      'المقدمة التلقائية: نشطة (محمي من القطع)';

  @override
  String get spotifyImportHelp =>
      'الصق رابط قائمة تشغيل Spotify العامة أو المعرّف URI لمطابقة أغانٍ منها واستيرادها إلى مكتبة Pulsr.';

  @override
  String get spotifyImporting => 'جارٍ استيراد قائمة التشغيل...';

  @override
  String spotifyUnmatchedTracks(int count) {
    return 'أغانٍ غير مطابقة ($count)';
  }

  @override
  String get spotifyImportFailed => 'حدث خطأ أثناء الاستيراد.';

  @override
  String get partyYouLabel => '(أنت)';

  @override
  String get partyCodeHint => 'رمز من 6 أحرف';

  @override
  String get speedPickerAutomixTitle => 'المزج التلقائي / انتقالات ذكية';

  @override
  String get speedPickerAutomixDesc =>
      'موازنة الإيقاع ومحاذاة شبكة النقاط وتبديل الجهير';

  @override
  String get listenTogetherPartyMode => 'الاستماع معًا (وضع الحفلة)';

  @override
  String get onboardingAudioEngine => 'محرك صوت Pulsr';

  @override
  String tagEditorBatchInterrupted(int count) {
    return 'لم يتم تحديث $count ملفًا بسبب انقطاع الدفعة.';
  }

  @override
  String tagEditorRetryRemaining(int count) {
    return 'إعادة المحاولة لـ $count ملفًا متبقيًا';
  }

  @override
  String get smartPlaylistValueLabel => 'القيمة';

  @override
  String get smartPlaylistNameHint =>
      'مثال: روك الثمانينيات، الأكثر تشغيلًا...';

  @override
  String get smartPlaylistTitleHint => 'مثال: بوهيميان، حب...';

  @override
  String get outputRouteUnverified => 'لم يتم التحقق من مسار الصوت';

  @override
  String get defaultAudioOutput => 'مخرج الصوت الافتراضي';

  @override
  String get containerAverageEstimated => 'متوسط الحاوية (تقديري)';

  @override
  String get losslessOutputFidelityNote =>
      'مصدر بلا فقد (جودة الإخراج أمر منفصل)';

  @override
  String get ytmQualityHighBitrate => 'مرتفع • 160k';

  @override
  String get ytmQualityMediumBitrate => 'متوسط • 128k';

  @override
  String get ytmQualityLowBitrate => 'منخفض • 64k';

  @override
  String get outputRateUnknown => 'معدل غير معروف';

  @override
  String exclusiveMixerPrefix(String detail) {
    return 'مازج حصري • $detail';
  }

  @override
  String get smartPlaylistAlbumHint => 'مثال: Discovery, Rumours...';

  @override
  String get smartPlaylistGenreHint => 'مثال: روك، بوب، جاز...';

  @override
  String get smartPlaylistHintDays => 'مثال: 30 (يومًا)';

  @override
  String get smartPlaylistHintBetween => 'مثال: 5، 20 أو 5..20';

  @override
  String get smartPlaylistHintPlayCount => 'مثال: 5';

  @override
  String get smartPlaylistHintArtist => 'مثال: Queen، Daft Punk...';

  @override
  String get smartPlaylistHintYear => 'مثال: 2024';

  @override
  String get smartPlaylistHintDecade => 'مثال: 1980، 1990، 2000، 2020...';

  @override
  String get smartPlaylistHintLossless => 'FLAC، WAV، ALAC';

  @override
  String get smartPlaylistHintDateAdded => 'مثال: 30';

  @override
  String get smartPlaylistHintDuration => 'مثال: 300000 (ملي ثانية = 5 دقائق)';

  @override
  String get smartPlaylistHintLastPlayed => 'مثال: 7';

  @override
  String get smartPlaylistHintRating => 'مثال: 4 (نجوم من 0 إلى 5)';

  @override
  String get smartPlaylistHintValueDefault => 'القيمة...';

  @override
  String bitDepthValue(String bit) {
    return '$bit-بت';
  }

  @override
  String get depthUnknown => 'عمق غير معروف';

  @override
  String usbDacConnectedSummary(String device, String uac) {
    return 'محول USB DAC: $device ($uac)';
  }

  @override
  String get exclusiveMixerLabel => 'مازج حصري';

  @override
  String get errQuranSaveStyleAdjustments => 'تعذّر حفظ تعديلات أسلوب التلاوة';

  @override
  String get errQuranSaveModeSetting => 'تعذّر حفظ إعداد وضع القرآن';

  @override
  String get errQuranApplyAudioProfile => 'تعذّر تطبيق الملف الصوتي للقرآن';

  @override
  String get errQuranRestoreSettings =>
      'تعذّر استعادة إعدادات الصوت من وضع القرآن';

  @override
  String get errQuranSaveReciterStyle => 'تعذّر حفظ أسلوب القارئ';

  @override
  String get errQuranResetStyleAdjustments =>
      'تعذّر إعادة تعيين تعديلات أسلوب التلاوة';

  @override
  String get errQuranSetLearningSpeed => 'تعذّر ضبط سرعة التعلم';

  @override
  String get errQuranSetVocalWarmth => 'تعذّر ضبط دفء الصوت';

  @override
  String get errQuranSetAmbience => 'تعذّر ضبط الأجواء الصوتية';

  @override
  String get autoplayBadgeLabel => 'تشغيل تلقائي';

  @override
  String get lyricsEditorFirstLine => 'سطر الكلمات الأول...';

  @override
  String get lyricsEditorNewLine => 'سطر جديد...';

  @override
  String lyricsShareCardSaved(String path) {
    return 'تم حفظ البطاقة في: $path';
  }

  @override
  String get canvasEnabled => 'تم تفعيل Canvas وحركة الغلاف';

  @override
  String get canvasDisabled => 'تم تعطيل Canvas';

  @override
  String aboutStatusLine(String version) {
    return 'Pulsr $version • محرك audiophile';
  }

  @override
  String get widgetNothingPlaying => 'لا يوجد ما يُشغَّل الآن';

  @override
  String get conflictLiveOrLossyNotBitPerfect =>
      'لا يمكن تشغيل بث الراديو المباشر والمسارات المضغوطة بدقة Bit-Perfect.';

  @override
  String get uac1RateReadbackUnsupported =>
      'قراءة معدل العينات UAC1 غير مدعومة بواسطة هذا الـ DAC؛ يتطلب وضع Strict Bit-Perfect معدلات مؤكدة.';

  @override
  String get uac3Unsupported =>
      'فئة صوت USB 3 (UAC3) غير مدعومة للتشغيل بدقة Bit-Perfect.';

  @override
  String get conflictSource32BitIntegerNotBitPerfect =>
      'يحتاج الصوت الصحيح 32 بت إلى مرحلة float32 قبل DAC ولا يمكن تشغيله بدقة بتية كاملة.';

  @override
  String get conflictSource32BitFloatNotBitPerfect =>
      'يتطلب الصوت ذو الفاصلة العائمة 32 بت تحويلاً غير متطابق ولا يمكن تشغيله بدقة Bit-Perfect.';

  @override
  String get bpDigitalVolumeAttenuation =>
      'مستوى الصوت الرقمي أقل من 100% — تتطلب الدقة البتية الكاملة وحدة الكسب';

  @override
  String get bpSourceCodecUnconfirmed => 'ترميز المصدر غير مؤكد';

  @override
  String get dspLimitedForHeadroom => 'تم الحد للحفاظ على المدى الديناميكي';

  @override
  String strictBitPerfectRefusedNotice(int sampleRate, int bitDepth) {
    return 'تم تعطيل Bit-Perfect الصارم: المخرج لا يدعم $sampleRate هرتز / $bitDepth بت.';
  }

  @override
  String get directUsbFollowFormatSuspendedNotice =>
      'تم تعليق USB المباشر: صيغة المسار تتطلب تتبع معدل العينات.';

  @override
  String directUsbUnsupportedRateNotice(int sampleRate) {
    return 'تم تعليق USB المباشر: $sampleRate هرتز غير مدعوم بواسطة محول USB DAC.';
  }

  @override
  String get testToneBypassesDspNotice => 'معاينة مباشرة (تتجاوز معالجة DSP)';

  @override
  String get simulatedPitchBadge => 'محاكاة';

  @override
  String get audioQualityAuto => 'تلقائي';

  @override
  String get audioQualitySystemManaged => 'بإدارة النظام';

  @override
  String get audioQualityBestEffort => 'أفضل جهد';

  @override
  String get audioQualityAutoKbps => 'بت تلقائي';

  @override
  String get audioQualityMobile => 'متنقل';

  @override
  String get audioQualityStandard => 'قياسي';

  @override
  String get audioQualityMaximum => 'أقصى';

  @override
  String get outputDeviceUsbHiResDac => 'محول USB Hi-Res DAC';

  @override
  String get outputDeviceInternalDac => 'محول DAC داخلي';

  @override
  String sleepTimerTimeRemaining(String remaining) {
    return 'مؤقت النوم: متبقٍ $remaining';
  }

  @override
  String get downloadLabel => 'تنزيل';

  @override
  String get badgeLossless => 'بدون فقدان';

  @override
  String get badgeHiRes => 'عالي الدقة';

  @override
  String get badgeHiResLossless => 'Hi-Res بدون فقدان';

  @override
  String get viperStopSweep => 'إيقاف المسح';

  @override
  String get viperTestTone => 'نغمة اختبار (1k+مسح)';

  @override
  String viperAbBypassed(String gainDb) {
    return 'A/B: تم التجاوز (مطابقة المستوى $gainDb ديسيبل)';
  }

  @override
  String get viperAbActive => 'A/B: ViPER-DDC نشط';

  @override
  String get viperAbBypassedShort => 'تم التجاوز (مطابق)';

  @override
  String get viperAbCompare => 'مقارنة A/B';

  @override
  String loopPointALabel(String time) {
    return 'النقطة A: $time';
  }

  @override
  String loopPointBLabel(String time) {
    return 'النقطة B: $time';
  }

  @override
  String dspEffectsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مؤثر',
      many: '$count مؤثرًا',
      few: '$count مؤثرات',
      two: 'مؤثران',
      one: 'مؤثر واحد',
      zero: '0 مؤثرات',
    );
    return '$_temp0';
  }

  @override
  String get dspEffectsPausedSuffix => '(متوقف مؤقتًا)';

  @override
  String get autoPreampOffHint =>
      'المضخم التلقائي: متوقف (انقر للحماية من التشويه)';

  @override
  String autoPreampManualOverride(String gainDb) {
    return 'تجاوز يدوي (يقترح AutoEQ قيمة $gainDb ديسيبل)';
  }

  @override
  String get preampOutputGainHint => 'كسب الخرج المطبق قبل المعادل';

  @override
  String get tabletSplitViewHint =>
      'انقر على زر الفاحص في شريط المشغل لفتح العرض المقسم لقائمة الانتظار والكلمات';

  @override
  String get setLoopPointAHint => 'تعيين نقطة التكرار A';

  @override
  String get setLoopPointBHint => 'تعيين نقطة التكرار B';

  @override
  String get settingsClusterAudioDsp => 'الصوت ومعالجة الإشارة';

  @override
  String get settingsClusterOnlineDownloads => 'الإنترنت والتنزيلات';

  @override
  String get settingsClusterIntegrations => 'التكاملات';

  @override
  String get settingsClusterDataBackup => 'البيانات والنسخ الاحتياطي';

  @override
  String get audioQualityTabOutput => 'الإخراج';

  @override
  String get audioQualityTabDiagnostics => 'التشخيص';

  @override
  String get audioQualityShowDiagnostics => 'إظهار التشخيص';

  @override
  String get audioQualityDiagnosticsProHint =>
      'مسار الإشارة وشهادة الحفظ وفحص USB';

  @override
  String queueSlotTooltip(int slot) {
    return 'التبديل إلى قائمة الانتظار $slot';
  }

  @override
  String get gesturesGuideTitle => 'دليل الإيماءات';

  @override
  String get gesturesGuideSubtitle =>
      'كل سحبة ونقرة وتقريب واختصار تناظري في Pulsr';

  @override
  String get gestureSurfaceMiniPlayer => 'المشغل المصغر';

  @override
  String get gestureSurfaceDock => 'الشريط السفلي';

  @override
  String get gestureSurfaceNowPlaying => 'قيد التشغيل الآن';

  @override
  String get gestureSurfacePlatter => 'قرص الفينيل والـ CD';

  @override
  String get gestureSurfaceWaveform => 'شريط الموجة الصوتية';

  @override
  String get gestureSurfaceLyrics => 'كلمات الأغاني';

  @override
  String get gestureMiniSwipeHorizTitle =>
      'اسحب المشغل المصغر يسارًا أو يمينًا';

  @override
  String get gestureMiniSwipeHorizDesc =>
      'تخطَّ المسارات في قائمة الانتظار أو فعّل إجراءات السحب المخصصة';

  @override
  String get gestureMiniSwipeUpTitle => 'اسحب لأعلى على المشغل المصغر';

  @override
  String get gestureMiniSwipeUpDesc => 'توسيع شاشة التشغيل الكاملة';

  @override
  String get gestureDockSwipeDownTitle =>
      'اسحب لأسفل أو اضغط مطولًا على الشريط السفلي';

  @override
  String get gestureDockSwipeDownDesc =>
      'اختر نمط تكديس الشريط السفلي بين المشغل المصغر والتنقل';

  @override
  String get gestureArtworkTapTitle => 'انقر على الغلاف';

  @override
  String get gestureArtworkTapDesc =>
      'إظهار أو إخفاء الكلمات المتزامنة (أو تشغيل/إيقاف مؤقت على قرص الفينيل)';

  @override
  String get gestureArtworkDoubleTapTitle => 'انقر مرتين على الغلاف';

  @override
  String get gestureArtworkDoubleTapDesc =>
      'تبديل المفضلة للمسار الحالي (قابل للتخصيص من الإعدادات)';

  @override
  String get gestureArtworkSwipeTitle => 'اسحب الغلاف يسارًا أو يمينًا';

  @override
  String get gestureArtworkSwipeDesc =>
      'الانتقال إلى المسار التالي أو السابق في القائمة';

  @override
  String get gestureNowPlayingDismissTitle => 'اسحب لأسفل في شاشة التشغيل';

  @override
  String get gestureNowPlayingDismissDesc =>
      'إغلاق شاشة التشغيل والعودة إلى مكتبتك';

  @override
  String get gesturePlatterScrubTitle =>
      'اسحب قرص الفينيل أو الـ CD بشكل دائري';

  @override
  String get gesturePlatterScrubDesc =>
      'تحريك تناظري للأمام أو للخلف مع اهتزازات استجابة لمسية';

  @override
  String get gestureRpmBadgeTitle => 'انقر على شارة 33⅓ RPM / الاستعداد';

  @override
  String get gestureRpmBadgeDesc =>
      'فتح منتقي سرعة التشغيل مباشرة من قاعدة القرص';

  @override
  String get gestureWaveformPinchTitle =>
      'قرّب/باعد بإصبعين على شريط الموجة (أو انقر مرتين)';

  @override
  String get gestureWaveformPinchDesc =>
      'تكبير الموجة للتنقل الدقيق؛ انقر مرتين لإعادة الضبط';

  @override
  String get gestureLyricsOffsetTitle =>
      'أزرار − / + لمزامنة الكلمات وشريحة الإزاحة';

  @override
  String get gestureLyricsOffsetDesc =>
      'تقديم الكلمات (−100 مللي ثانية) أو تأخيرها (+100 مللي ثانية) مع التراجع أو فتح لوحة المزامنة';

  @override
  String get viewAllGestures => 'عرض كل الإيماءات';

  @override
  String get gesturesGuideSubtitleShort =>
      'السحب، الفينيل، السرعة ومزامنة الكلمات';

  @override
  String get lyricsOffsetEarlier => 'تقديم الكلمات (-100 مللي ثانية)';

  @override
  String get lyricsOffsetLater => 'تأخير الكلمات (+100 مللي ثانية)';

  @override
  String lyricsOffsetAdjusted(String offset) {
    return 'تم ضبط إزاحة الكلمات على $offset';
  }

  @override
  String get lyricsOffsetChipTooltip => 'انقر لضبط مزامنة الكلمات بدقة';

  @override
  String get visualDensityTitle => 'الكثافة البصرية';

  @override
  String get visualDensitySubtitle =>
      'تقليل التوهج وطبقات التدرج والخطوط اللامعة في الواجهة';

  @override
  String get visualDensityComfortable => 'مريح';

  @override
  String get visualDensityCalm => 'هادئ';

  @override
  String get signalPathTitle => 'مسار الإشارة الصوتية';

  @override
  String get signalPathSubtitle => 'تتبع معدل العينة وعمق البت والمسار لحظياً';

  @override
  String get dspDecoderOutput => 'مخرج وحدة فك الترميز';

  @override
  String get signalPathActiveRoute => 'مسار الإخراج النشط';

  @override
  String get signalPathCopyTooltip => 'نسخ مسار الإشارة';

  @override
  String get signalPathCopied => 'تم نسخ مسار الإشارة';

  @override
  String get signalPathEncodingsLabel => 'التنسيقات المدعومة';

  @override
  String get signalPathChannelsLabel => 'القنوات';

  @override
  String get seekBarSliderStyleTitle => 'نمط شريط التمرير';

  @override
  String get audioRouteRequestedWaiting =>
      'المسار المطلوب • في انتظار تأكيد التشغيل';

  @override
  String audioRouteActive(String spec) {
    return 'المسار النشط • $spec';
  }

  @override
  String audioRouteAvailable(String deviceType) {
    return '$deviceType • مخرج متاح';
  }

  @override
  String get appStreamFormatUnverified => 'تنسيق بث التطبيق غير موثق';

  @override
  String appStreamFormatSpec(String rate, int bitDepth, String encoding) {
    return 'بث التطبيق: $rate / $bitDepth-بت $encoding';
  }

  @override
  String appStreamPrimaryBufferHint(String ms) {
    return 'تلميح المخزن المؤقت الأساسي ~$ms مللي ثانية';
  }

  @override
  String get bitPerfectSourcePreservedUnmeasured =>
      'تم الحفاظ على تنسيق المصدر؛ هوية عينة DAC غير مقاسة';

  @override
  String get bitPerfectRequestsExclusiveUsb => 'يطلب مزج USB حصري عند الدعم';

  @override
  String get bitPerfectUnsupportedDevice =>
      'إخراج Bit-Perfect غير مدعوم من قبل جهاز الإخراج الحالي.';

  @override
  String hardwareFormatReportedByPlatform(
      String dacLabel, String rate, int bitDepth) {
    return '$dacLabel • $rate / $bitDepth-بت تم الإبلاغ عنه بواسطة النظام';
  }

  @override
  String hardwareFormatNotVerified(String dacLabel) {
    return '$dacLabel • تنسيق العتاد غير موثق';
  }

  @override
  String get receiverVolumeUnknown => 'مستوى صوت المستقبل غير معروف';

  @override
  String directStreamDiagnostics(String detail) {
    return 'تشخيصات البث المباشر ($detail)';
  }

  @override
  String directStreamCode(String code) {
    return 'الرمز: $code';
  }

  @override
  String get directStreamRefused => 'مرفوض';

  @override
  String get spatialEmulated => 'محاكى';

  @override
  String get spatialVirtualizerDesc =>
      'توسيع مجال الاستيريو عبر المحاكي الصوتي للعتاد';

  @override
  String get spatialHardwareDetected => 'تم اكتشاف معالج مكاني في العتاد';

  @override
  String get spatialEmulatedMode => 'وضع التوسيع ثلاثي الأبعاد المحاكى';

  @override
  String get spatialMultiChannelDesc =>
      'واجهة Android Spatializer مع مسرح صوتي متعدد القنوات';

  @override
  String get spatialVirtualizerActiveDesc =>
      'توسيع مجال الاستيريو نشط عبر المحاكي الصوتي';

  @override
  String get dspBlockedBadge => 'محجوب';

  @override
  String balanceLeftPercent(int percent) {
    return 'يسار $percent%';
  }

  @override
  String balanceRightPercent(int percent) {
    return 'يمين $percent%';
  }

  @override
  String dspWetPercent(int percent) {
    return '$percent% تأثير';
  }

  @override
  String dspPunchPercent(int percent) {
    return '$percent% قوة جهير';
  }

  @override
  String get bassBoostBypassed => 'تم تجاوز تعزيز الجهير';

  @override
  String hardwareGainPlusDb(String db) {
    return '+$db ديسيبل كسب عتادي';
  }

  @override
  String get hardwareGainBypassed => 'تم تجاوز الكسب العتادي';

  @override
  String autoHeadroomValue(String db) {
    return 'هامش الأمان التلقائي: $db ديسيبل';
  }

  @override
  String get eqAutoHeadroomTitle => 'هامش الأمان التلقائي للمعادل';

  @override
  String get eqPresetFlat => 'مسطح';

  @override
  String get eqPresetBassBoost => 'تعزيز الجهير';

  @override
  String get eqPresetVocal => 'الأصوات البشرية';

  @override
  String get eqPresetTreble => 'الحدة العالية';

  @override
  String get eqPresetCustom => 'مخصص';

  @override
  String get dspRequiresPcmPath => 'يتطلب مسار معالجة PCM - غير مسموع حالياً';

  @override
  String viperChangeProfile(String name) {
    return 'تغيير الملف: $name';
  }

  @override
  String get viperSelectLoadProfile => 'اختيار / تحميل ملف .vdc...';

  @override
  String get bioUnavailable => 'السيرة الذاتية غير متوفرة';

  @override
  String smartRuleMatchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تطابق',
      many: '$count تطابقاً',
      few: '$count تطابقات',
      two: 'تطابقان',
      one: 'تطابق واحد',
      zero: '0 تطابقات',
    );
    return '$_temp0';
  }

  @override
  String get smartRuleOpContains => 'يحتوي على';

  @override
  String get smartRuleOpNotContains => 'لا يحتوي على';

  @override
  String get smartRuleOpEquals => 'يساوي تماماً';

  @override
  String get smartRuleOpStartsWith => 'يبدأ بـ';

  @override
  String get smartRuleOpGreaterThan => 'أكبر من';

  @override
  String get smartRuleOpLessThan => 'أصغر من';

  @override
  String get smartRuleMatchAllAnd => 'تطابق كل القواعد (و)';

  @override
  String get smartRuleMatchAnyOr => 'تطابق أي قاعدة (أو)';

  @override
  String get smartCriteriaFieldPlayCount => 'عدد مرات التشغيل';

  @override
  String get smartCriteriaFieldDecade => 'العقد';

  @override
  String get smartCriteriaFieldLossless => 'بدون فقدان فقط';

  @override
  String get smartCriteriaFieldDateAdded => 'تاريخ الإضافة';

  @override
  String get smartCriteriaFieldRating => 'التقييم (نجوم)';

  @override
  String get smartCriteriaFieldLastPlayed => 'آخر تشغيل';

  @override
  String get smartCriteriaFieldBpm => 'نبضة/دقيقة / الإيقاع';

  @override
  String get smartCriteriaFieldLra => 'النطاق الديناميكي LRA';

  @override
  String get smartCriteriaFieldBitrate => 'معدل البت (ك.بت/ث)';

  @override
  String get smartCriteriaOpWithinDays => 'خلال أيام';

  @override
  String get smartCriteriaOpBetween => 'بين';

  @override
  String get smartPlaylistDescRecentlyAdded =>
      'المقاطع المضافة إلى مكتبتك خلال آخر 30 يوماً';

  @override
  String get smartPlaylistDescMostPlayed => 'أكثر مقاطعك تشغيلاً وتكراراً';

  @override
  String get smartPlaylistDescRecentlyPlayed => 'سجل الاستماع والتشغيل الأخير';

  @override
  String get smartPlaylistDescLongTracks =>
      'المقاطع الطويلة والمزج الممتد لأكثر من 5 دقائق';

  @override
  String get smartPlaylistDescForgotten =>
      'مقاطع أحببتها ولم تستمع إليها مؤخراً';

  @override
  String get smartPlaylistDescTopRated => 'أعلى مقاطعك تقييماً وتمييزاً بنجمة';

  @override
  String get smartPlaylistDescChill => 'مقاطع هادئة ومريحة للاسترخاء';

  @override
  String get smartPlaylistDescWorkout => 'مقاطع عالية الطاقة لمواصلة التمرين';

  @override
  String get smartPlaylistDescLossless =>
      'مقاطع عالية الدقة بدون فقدان في مكتبتك';

  @override
  String get smartPlaylistDesc90s => 'مقاطع كلاسيكية وحنين من حقبة التسعينيات';

  @override
  String get smartPlaylistDescDefault =>
      'قائمة ذكية متجددة تلقائياً وفق قواعد مخصصة';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours ساعة $minutes دقيقة';
  }

  @override
  String durationMinutesOnly(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get singleReleaseLabel => 'أغنية منفردة';

  @override
  String downloadSpeedKbps(String speed) {
    return '$speed ك.بايت/ث';
  }

  @override
  String queueSlotShort(int slot) {
    return 'ق$slot';
  }

  @override
  String losslessCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count بدون فقدان',
      one: 'مقطع واحد بدون فقدان',
    );
    return '$_temp0';
  }

  @override
  String flacHiResCountLabel(int count) {
    return '$count FLAC/عالي الدقة';
  }

  @override
  String presetAppliedMessage(String label) {
    return 'تم تطبيق $label';
  }

  @override
  String spotifyImportResolvedSummary(String title, int matched, int total) {
    return 'تم إنشاء قائمة التشغيل \"$title\" مع مطابقة $matched من أصل $total مقاطع.';
  }

  @override
  String get sliderStyleCapsuleTitle => 'كبسولة (Apple Music)';

  @override
  String get sliderStyleCapsuleDesc =>
      'شريط تقدم كبسولي أنيق ومتصل بدون مقبض بارز';

  @override
  String get sliderStyleNormalShort => 'كلاسيكي (مقبض)';

  @override
  String get sliderStyleNormalTitle => 'كلاسيكي (مقبض سحب)';

  @override
  String get sliderStyleNormalDesc => 'شريط مشغل تقليدي مع مقبض دائري واضح';

  @override
  String get sliderStyleWavyTitle => 'متموج (موجة عضوية)';

  @override
  String get sliderStyleWavyDesc => 'شريط موجة جيبية متحرك يتفاعل مع التشغيل';

  @override
  String get sliderStyleMinimalTitle => 'بسيط (خط رفيع)';

  @override
  String get sliderStyleMinimalDesc =>
      'خط تقدم عصري فائق النحافة مع مؤشر سحب لطيف';

  @override
  String get custodyCertificateHeader => 'شهادة سلسلة حفظ الصوت في Pulsr';

  @override
  String get badgePro => 'احترافي';

  @override
  String get playbackPlayingAnnouncement => 'قيد التشغيل';

  @override
  String get playbackPausedAnnouncement => 'متوقف مؤقتاً';

  @override
  String queueSongRemoved(String title) {
    return 'تمت إزالة \"$title\" من قائمة الانتظار';
  }

  @override
  String get commandPaletteTitle => 'لوحة الأوامر';

  @override
  String get commandPaletteHint => 'اكتب أمراً أو ابحث...';

  @override
  String get commandPaletteNoResults => 'لم يتم العثور على أوامر مطابقة';

  @override
  String get commandPaletteSectionRoutes => 'التنقل';

  @override
  String get commandPaletteSectionActions => 'التشغيل والإجراءات';

  @override
  String get commandPaletteSectionSettings => 'الإعدادات';

  @override
  String get commandPaletteSectionRecents => 'المقاطع الصوتية الأخيرة';

  @override
  String get commandPaletteActionPlay => 'تشغيل / إيقاف مؤقت';

  @override
  String get commandPaletteActionShuffle => 'خلط جميع الأغاني';

  @override
  String get commandPaletteActionSleepTimer => 'مؤقت النوم';

  @override
  String get commandPaletteActionThemeSwitch => 'تبديل المظهر';

  @override
  String get commandPaletteActionEqualizer => 'فتح المعادل';

  @override
  String get commandPaletteActionAudioQuality => 'جودة الصوت والإخراج';

  @override
  String get commandPaletteNavRadioSubtitle => 'بث محطات الراديو عبر الإنترنت';

  @override
  String get commandPaletteNavDiagnostics => 'التشخيصات';

  @override
  String get commandPaletteNavDiagnosticsSubtitle =>
      'سجلات النظام وفحوصات صوت USB والوضع الآمن';

  @override
  String get commandPaletteNavAudioProfiles => 'ملفات تعريف الصوت';

  @override
  String get commandPaletteNavAudioProfilesSubtitle =>
      'إعدادات الصوت المسبقة ومعالجة الإشارات المحفوظة';

  @override
  String get commandPaletteNavDlna => 'بث DLNA / UPnP';

  @override
  String get commandPaletteNavDlnaSubtitle =>
      'بث الصوت إلى أجهزة ومكبرات صوت الشبكة';

  @override
  String get commandPaletteNavPodcasts => 'البودكاست والكتب الصوتية';

  @override
  String get commandPaletteNavPodcastsSubtitle =>
      'المحتوى الصوتي الطويل مع إشارات مرجعية للموضع';

  @override
  String get coachMarkDspTitle => 'معالجة الصوت الأساسية والاستوديو';

  @override
  String get coachMarkDspBody =>
      'بدّل بين عناصر التحكم البسيطة وأدوات الماسترينغ الاحترافية.';

  @override
  String get coachMarkUsbDacTitle => 'إخراج صوتي فائق الدقة Bit-Perfect';

  @override
  String get coachMarkUsbDacBody =>
      'البث المباشر للعتاد نشط. تم تجاوز معالج النظام لتشغيل صوتي مطابق للأصل تماماً.';

  @override
  String get coachMarkDockSwipeTitle => 'أنماط شريط التشغيل المخصصة';

  @override
  String get coachMarkDockSwipeBody =>
      'اسحب لأعلى على المشغل المصغر أو اضغط مطولاً لتخصيص أوضاع التثبيت.';

  @override
  String get databaseHealth => 'صحة قاعدة البيانات';

  @override
  String get databaseHealthChecking => 'جارٍ الفحص…';

  @override
  String get databaseHealthHealthy => 'سليمة';

  @override
  String get databaseHealthIssues => 'تم اكتشاف مشكلات';

  @override
  String databaseHealthEncryption(String state) {
    return 'التشفير: $state';
  }

  @override
  String get databaseEncryptionEncrypted => 'مشفّرة';

  @override
  String get databaseEncryptionPlaintext => 'نص صريح';

  @override
  String get databaseEncryptionUnavailable => 'غير متاح';

  @override
  String get databaseEncryptionDisabled => 'معطّل';

  @override
  String get databaseHealthRepairSearch => 'إصلاح فهرس البحث';

  @override
  String get databaseHealthSearchRepaired => 'تم إصلاح فهرس البحث';

  @override
  String get databaseHealthSearchRepairFailed => 'فشل إصلاح فهرس البحث';

  @override
  String get radioRecommendations => 'توصيات الراديو';

  @override
  String get alwaysOnRadio => 'تشغيل دائم مع الراديو';

  @override
  String get alwaysOnRadioDesc =>
      'تشغيل تلقائي مع الراديو؛ وإيقاف عند تشغيل المقاطع المحلية أو عبر الإنترنت';

  @override
  String get styleDefaultNotice => 'الافتراضي: تجويد • حفظ اختيارك كافتراضي';

  @override
  String ambientVolumePercent(int percent) {
    return 'مستوى الصوت: $percent٪';
  }

  @override
  String get badgeExclusive => 'حصري';

  @override
  String get multichannelSpeakerAlignment => 'محاذاة السماعات متعددة القنوات';

  @override
  String get multichannelSubtitle =>
      'ضبط كسب كل قناة وتأخير المحاذاة وتقسيم ترددات LFE';

  @override
  String get multichannelInfoTooltip => 'معلومات الصوت متعدد القنوات';

  @override
  String get multichannelBypassedByBitPerfect =>
      'تم التجاوز بواسطة وضع Bit-Perfect';

  @override
  String get multichannelAaudioNote =>
      'يقتصر AAudio على قناتين في أندرويد؛ لذا تُوجَّه التدفقات متعددة القنوات (أكثر من قناتين) عبر مسار AudioTrack العائم 32-بت في Pulsr للحصول على صوت محيطي حقيقي.';

  @override
  String get multichannelSpeakerLayout => 'تخطيط السماعات';

  @override
  String multichannelChannelsShort(int count) {
    return '$count قناة';
  }

  @override
  String multichannelLayoutSummary(String layoutName, int count) {
    return '$layoutName ($count قنوات)';
  }

  @override
  String multichannelLayoutChipLabel(String layoutName, int count) {
    return '$layoutName ($count قناة)';
  }

  @override
  String get multichannelSelectChannel => 'اختر قناة السماعة';

  @override
  String multichannelChannelShort(int index) {
    return 'قناة $index';
  }

  @override
  String multichannelChannelFull(int index) {
    return 'القناة $index';
  }

  @override
  String get multichannelGainTrim => 'ضبط الكسب';

  @override
  String get multichannelAlignmentDelay => 'تأخير المحاذاة';

  @override
  String get multichannelLfeTitle => 'تقسيم ترددات LFE وإدارة الجهير';

  @override
  String get multichannelLfeSubtitle =>
      'مرشح تمرير عالٍ للسماعات وتقسيم مضخم الصوت المخصص';

  @override
  String get multichannelLfeInfoTooltip => 'معلومات تقسيم ترددات LFE';

  @override
  String get multichannelLfeDescription =>
      'يطبّق مرشح Linkwitz-Riley تمريرًا عاليًا على القنوات الفرعية ويوجه الترددات المنخفضة المعاد توجيهها إلى قناة LFE المخصصة.';

  @override
  String get multichannelSatelliteCrossover => 'تردد تقسيم السماعات (HPF)';

  @override
  String get multichannelSubwooferLowPass =>
      'مرشح التمرير المنخفض لمضخم الصوت (LPF)';

  @override
  String get multichannelFilterSlope => 'ميل مرشح التقسيم';

  @override
  String get multichannelSlopeLr2 => '12 ديسيبل/أوكتاف (LR2)';

  @override
  String get multichannelSlopeLr4 => '24 ديسيبل/أوكتاف (LR4)';

  @override
  String get multichannelLfeGainTrim => 'ضبط كسب قناة LFE';

  @override
  String get multichannelRedirectSatelliteBass => 'إعادة توجيه جهير السماعات';

  @override
  String get multichannelRedirectSatelliteBassDesc =>
      'يجمع ترددات السماعات دون تردد التقسيم في قناة LFE مع تطبيع القدرة 1/√(N-1).';

  @override
  String get hrtfTitle => 'مكاني الصوت ثنائي الأذن ثلاثي الأبعاد HRTF';

  @override
  String get hrtfSubtitle => 'التفاف SOFA/HRIR مقسّم لواقعية ثلاثية الأبعاد';

  @override
  String hrtfBlockedByBitPerfect(String reason) {
    return 'محظور بواسطة Bit-Perfect ($reason)';
  }

  @override
  String get hrtfCrossfeedConflict =>
      'متعارضان: تفعيل HRTF يعطّل Crossfeed للسماعات.';

  @override
  String get hrtfVirtualSpeakerAzimuth => 'سمت السماعة الافتراضية';

  @override
  String get hrtfDirectionLeft => 'يسار';

  @override
  String get hrtfDirectionRight => 'يمين';

  @override
  String get hrtfDirectionCenter => 'وسط';

  @override
  String hrtfAngleDirection(String degrees, String direction) {
    return '$degrees° ($direction)';
  }

  @override
  String get hrtfVirtualSpeakerElevation => 'ارتفاع السماعة الافتراضية';

  @override
  String get hrtfElevationBelow => 'أسفل';

  @override
  String get hrtfElevationAbove => 'أعلى';

  @override
  String get hrtfElevationEarLevel => 'مستوى الأذن';

  @override
  String hrtfSofaLoadedLabel(String fileName) {
    return 'SOFA: $fileName';
  }

  @override
  String get hrtfLoadCustomSofa => 'تحميل ملف SOFA / WAV مخصص...';

  @override
  String get hrtfResetTooltip =>
      'إعادة تعيين السمت / الارتفاع / مجموعة البيانات';

  @override
  String hrtfDatasetLoadedToast(String name) {
    return 'تم تحميل مجموعة بيانات HRTF: $name';
  }

  @override
  String get hrtfDatasetLoadFailedToast => 'فشل تحميل مجموعة بيانات SOFA/HRIR';

  @override
  String get remasterSuiteTitle => 'حزمة إعادة الماستر';

  @override
  String get remasterSuiteSubtitle =>
      'مضاعفة عينات الإخراج ومرشحات إعادة البناء وPCM→DSD';

  @override
  String get remasterPcmOversampling => 'مضاعفة عينات إخراج PCM';

  @override
  String get remasterOff1x => 'إيقاف (1x)';

  @override
  String remasterMultiplierValue(int factor) {
    return '${factor}x';
  }

  @override
  String get remasterFilterKernel => 'نواة مرشح إعادة البناء';

  @override
  String get remasterKernelSharp => 'حاد';

  @override
  String get remasterKernelSlowRolloff => 'انحدار بطيء';

  @override
  String get remasterKernelMinPhase => 'أدنى طور';

  @override
  String get remasterKernelApodizing => 'تخميد الحواف';

  @override
  String get remasterPcmToDsdModulator => 'معدّل PCM → DSD';

  @override
  String get remasterOfflineSdmNote =>
      'محرك SDM غير متصل (لا يوجد مسار تشغيل بعد)';

  @override
  String get remasterDsdRate => 'معدل DSD';

  @override
  String get remasterDsdRate64 => 'DSD64';

  @override
  String remasterDsdRateValue(int rate) {
    return '$rate';
  }

  @override
  String get remasterSdmOrder => 'رتبة SDM (1-5)';

  @override
  String remasterSdmOrderValue(int order) {
    return '$order';
  }

  @override
  String get remasterStatusPcmToDsd =>
      'تم طلب PCM → DSD · محرك غير متصل فقط، ليس على مسار التشغيل';

  @override
  String remasterStatusOversampling(int multiplier) {
    return 'تم طلب مضاعفة العينات ${multiplier}x · ليس Bit-Perfect (مرشح DSP في المسار)';
  }

  @override
  String get remasterStatusPassthrough => 'متوافق مع Bit-Perfect (تمرير مباشر)';

  @override
  String get telemetryDspPowerConsumption => 'استهلاك طاقة DSP';

  @override
  String get telemetryLowPowerBypassBadge =>
      '⚡ 0.0 مللي أمبير/ساعة (طاقة منخفضة صحيحة)';

  @override
  String telemetryPowerDrainEstimate(String mah) {
    return '~$mah مللي أمبير/ساعة';
  }

  @override
  String get telemetryLowPowerBypassDesc =>
      'مسار الأعداد الصحيحة منخفض الطاقة نشط: تم تجاوز معالج DSP العائم بالكامل لصوت PCM صحيح مطابق للأصل.';

  @override
  String get telemetryStageDrainBreakdown => 'تفصيل استهلاك مراحل DSP النشطة:';

  @override
  String telemetryStageDrainItem(String stageName, String mah) {
    return '$stageName: +$mah مللي أمبير/ساعة';
  }

  @override
  String get telemetryAllStagesIdle =>
      'جميع مراحل DSP خاملة (~0.0 مللي أمبير/ساعة).';

  @override
  String get telemetryBandLow => 'منخفض';

  @override
  String get telemetryBandLoMid => 'متوسط سفلي';

  @override
  String get telemetryBandHiMid => 'متوسط علوي';

  @override
  String get telemetryBandHigh => 'عالٍ';

  @override
  String telemetryDynEqBandShort(int index) {
    return 'ن$index';
  }

  @override
  String telemetryDbValue(String value) {
    return '$value ديسيبل';
  }

  @override
  String get extrasTitle => 'الأدوات والإضافات';

  @override
  String get extrasLoading => 'جارٍ تحميل الأدوات…';

  @override
  String get extrasLoadFailed =>
      'تعذر بدء بعض الأدوات. اسحب للتحديث أو أعد المحاولة أدناه.';

  @override
  String get extrasUnknownDevice => 'جهاز إخراج غير معروف';

  @override
  String get extrasToolUnavailable => 'تعذر بدء هذه الأداة.';

  @override
  String get extrasSettingsCategoryTitle => 'الأدوات والإضافات';

  @override
  String get extrasSettingsCategorySubtitle =>
      'الإعلانات، سلوك النظام، راحة استخدام USB DAC، إخراج الشبكة، الملفات الصوتية والتشخيصات.';

  @override
  String get extrasPlaybackTitle => 'إضافات التشغيل';

  @override
  String get extrasPlaybackSubtitle =>
      'الإعلانات، سلوك النظام وراحة استخدام USB DAC.';

  @override
  String get extrasAnnouncementsTitle => 'إعلانات المقاطع';

  @override
  String get extrasAnnouncementsSubtitle =>
      'نطق العنوان والفنان والألبوم عند بدء تشغيل المقطع.';

  @override
  String get extrasSystemBehaviorTitle => 'سلوك النظام';

  @override
  String get extrasSystemBehaviorSubtitle =>
      'تحرير تركيز الصوت، الإيقاف المؤقت للإشعارات، التلاشي التدريجي وخطوات مستوى الصوت.';

  @override
  String get extrasUsbTitle => 'راحة استخدام USB DAC';

  @override
  String get extrasUsbSubtitle =>
      'صمت بداية المقطع، إعادة ضبط الإعداد البديل، فرض 16 بت، مفاتيح HID وفحص سرعة الناقل لكل جهاز.';

  @override
  String get extrasOutputTitle => 'الشبكة والإخراج';

  @override
  String get extrasOutputSubtitle =>
      'التشغيل على وحدات DLNA/UPnP أو تصفح مكتبات SMB/WebDAV/FTP.';

  @override
  String get extrasDlnaTitle => 'إخراج DLNA / UPnP';

  @override
  String get extrasDlnaSubtitle =>
      'اكتشاف أجهزة استقبال AVR وSonos وKodi والتلفزيونات على الشبكة المحلية.';

  @override
  String get extrasRemoteTitle => 'مكتبات الشبكة';

  @override
  String get extrasRemoteSubtitle =>
      'مشاركات SMB2/3 وWebDAV وFTP كمصادر قابلة للتشغيل، مع ذاكرة تخزين مؤقت محلية.';

  @override
  String get extrasSupportTitle => 'الإعدادات والدعم';

  @override
  String get extrasSupportSubtitle =>
      'نقل الإعداد المضبوط بين الأجهزة، أو تصدير حزمة التشخيص.';

  @override
  String get extrasAssistantTitle => 'المساعد والبحث';

  @override
  String get extrasAssistantSubtitle =>
      'الاشتراك في اقتراحات التشغيل المحلي في بحث النظام؛ لا شيء يغادر الجهاز.';

  @override
  String get extrasProfilesTitle => 'الملفات الصوتية';

  @override
  String get extrasProfilesSubtitle =>
      'حفظ سلسلة DSP والمعادل وتغذية التداخل ووضع الإخراج في ملف واحد.';

  @override
  String get extrasDiagnosticsTitle => 'التشخيصات والوضع الآمن';

  @override
  String get extrasDiagnosticsSubtitle =>
      'عدادات مسار الإخراج، السجلات الأخيرة، والرجوع التلقائي بعد فشل متكرر.';

  @override
  String get extrasRemoteUnavailableTitle => 'مكتبات الشبكة غير متوفرة';

  @override
  String get extrasRemoteUnavailableBody =>
      'تعذر على Pulsr فتح منفذ البث المحلي. أغلق تطبيقات VPN أو البروكسي الأخرى وحاول ثانية.';

  @override
  String get extrasRemotePlaybackFailed =>
      'تعذر تشغيل هذا الملف من المشاركة. تحقق من الاتصال وحاول ثانية.';

  @override
  String get extrasRemoteAlbumLabel => 'مكتبة الشبكة';

  @override
  String get selectTracks => 'تحديد المقاطع';

  @override
  String get moreRecoveryOptions => 'المزيد من خيارات الاسترداد';

  @override
  String get retryingCleanSession => 'إعادة محاولة تسجيل الدخول بجلسة نظيفة…';

  @override
  String reloadingIdentity(String identity) {
    return 'إعادة التحميل بهوية المتصفح $identity…';
  }

  @override
  String get browserIdentityChromeDesktop => 'كروم للكمبيوتر';

  @override
  String get browserIdentityChromeMobile => 'كروم للجوال';

  @override
  String get browserIdentitySafariMobile => 'سفاري للجوال';

  @override
  String get browserIdentityFirefoxDesktop => 'فايرفوكس للكمبيوتر';

  @override
  String get copyCodeAndOpenBrowser => 'نسخ الرمز وفتح المتصفح';

  @override
  String get partyServerUrlEmpty => 'لا يمكن أن يكون عنوان URL للخادم فارغاً';

  @override
  String get partyServerUrlInvalid =>
      'أدخل عنوان URL صالحاً (http أو https أو ws أو wss)';

  @override
  String get castDefaultDevice => 'الجهاز';

  @override
  String get paste => 'لصق';

  @override
  String get spotifyInvalidUrl =>
      'رابط قائمة تشغيل سبوتيفاي غير صالح. يرجى التحقق من الرابط والمحاولة مجدداً.';

  @override
  String get spotifyFetchingMetadata =>
      'جارٍ جلب البيانات الوصفية لقائمة تشغيل سبوتيفاي...';

  @override
  String spotifyMatchingTracks(int completed, int total) {
    return 'جارٍ مطابقة المقاطع على يوتيوب ميوزك ($completed/$total)...';
  }

  @override
  String get spotifyImportComplete => 'اكتمل الاستيراد';

  @override
  String get assistantFavoritesTitle => 'المفضلة';

  @override
  String get assistantLastAlbumTitle => 'آخر ألبوم';

  @override
  String get assistantArtistRadioGeneric => 'راديو الفنان';

  @override
  String assistantArtistRadioNamed(String artist) {
    return 'راديو $artist';
  }

  @override
  String get assistantNothingMatchedGeneric =>
      'لا يوجد شيء في مكتبتك يطابق هذا الطلب.';

  @override
  String assistantNothingMatchedTerm(String term) {
    return 'لا يوجد شيء في مكتبتك يطابق \"$term\".';
  }

  @override
  String get assistantNoFavorites => 'لا توجد مقاطع مفضلة بعد.';

  @override
  String get assistantNoLastAlbum => 'لا يوجد ألبوم أخير لاستئنافه.';

  @override
  String get assistantLibraryUnavailable => 'تعذر قراءة مكتبتك. حاول مجدداً.';

  @override
  String get assistantSettingsTitle => 'المساعد والبحث';

  @override
  String get assistantSuggestionsTitle => 'اقتراحات البحث';

  @override
  String get assistantSuggestionsSubtitle =>
      'عرض مقاطع المكتبة الأخيرة في مربع بحث النظام. معطّل افتراضياً: الذاكرة المؤقتة قابلة للقراءة من واجهة البحث ذات الصلاحيات.';

  @override
  String get assistantSuggestionsSection => 'بحث النظام';

  @override
  String get assistantSuggestionsOffNotice =>
      'تم إيقاف الاقتراحات. تم مسح جميع الصفوف المخزنة مؤقتاً.';

  @override
  String get annScreenTitle => 'الإعلانات الصوتية';

  @override
  String get annSectionAnnouncements => 'الإعلانات الصوتية';

  @override
  String get annMasterTitle => 'نطق تفاصيل المقطع';

  @override
  String get annMasterSubtitle =>
      'قراءة التفاصيل المحددة بصوت عالٍ عند بدء المقطع.';

  @override
  String get annSectionElements => 'ما يتم الإعلان عنه';

  @override
  String get annElementsSubtitle => 'تُنطق العناصر بالترتيب الذي تظهر به.';

  @override
  String get annSectionTiming => 'التوقيت ومستوى الصوت';

  @override
  String get annSectionTimingSubtitle =>
      'يُطبّق على كل إعلان صوتي على هذا الجهاز.';

  @override
  String get annDelayLabel => 'التأخير قبل النطق';

  @override
  String get annDelaySubtitle =>
      'ينتظر قليلاً حتى يبدأ تشغيل المقطع قبل بدء الصوت.';

  @override
  String get annVolumeLabel => 'مستوى صوت الإعلان';

  @override
  String get annVolumeSubtitle => 'منفصل عن مستوى صوت الموسيقى.';

  @override
  String get annMaxLengthLabel => 'الحد الأقصى للطول';

  @override
  String get annMaxLengthSubtitle =>
      'يتم اختصار التفاصيل الأطول إلى هذا العدد من الأحرف.';

  @override
  String get annDuckAudioTitle => 'خفض الموسيقى أثناء النطق';

  @override
  String get annDuckAudioSubtitle =>
      'يخفض صوت الموسيقى ليبقى الصوت المسموع واضحاً.';

  @override
  String get annSectionSkip => 'تخطي الإعلانات الصوتية';

  @override
  String get annSectionSkipSubtitle =>
      'بعض المخارج لا ينبغي مقاطعتها بصوت أبداً.';

  @override
  String get annSkipCastingTitle => 'أثناء البث';

  @override
  String get annSkipCastingSubtitle =>
      'تعرض أجهزة استقبال البث تفاصيل المقطع على الشاشة بالفعل.';

  @override
  String get annSkipBitPerfectTitle =>
      'أثناء التشغيل المثالي للبت (Bit-Perfect)';

  @override
  String get annSkipBitPerfectSubtitle =>
      'يحافظ على المخرج الحصري خالياً من أصوات النظام.';

  @override
  String get annSectionVoice => 'الصوت';

  @override
  String get annSectionVoiceSubtitle =>
      'تُوفَّر الأصوات من قِبل محرك النطق في النظام.';

  @override
  String get annVoiceLabel => 'صوت النظام';

  @override
  String get annVoiceSystemDefault => 'افتراضي النظام';

  @override
  String get annVoiceLoading => 'جاري تحميل الأصوات المثبتة…';

  @override
  String get annVoiceNoneInstalled => 'لا توجد أصوات إضافية مثبتة.';

  @override
  String get annTestTitle => 'اختبار الإعلان الصوتي';

  @override
  String get annTestSubtitle => 'ينطق التحديد الحالي بمستوى الصوت المحفوظ.';

  @override
  String get annTestButton => 'تشغيل الاختبار';

  @override
  String get annPreviewTrackTitle => 'بولسر للموسيقى';

  @override
  String get annPreviewTrackArtist => 'اختبار الإعلان الصوتي';

  @override
  String get annEmptySelection => 'اختر عنصراً واحداً على الأقل للإعلان عنه.';

  @override
  String get annUnavailableTitle => 'غير متاح على هذه المنصة';

  @override
  String get annUnavailableBody =>
      'تحتاج الإعلانات الصوتية إلى محرك تحويل النص إلى كلام في أندرويد. تظل بقية الإعدادات تعمل بشكل طبيعي.';

  @override
  String get annElementTitle => 'العنوان';

  @override
  String get annElementArtist => 'الفنان';

  @override
  String get annElementAlbum => 'الألبوم';

  @override
  String get annElementYear => 'السنة';

  @override
  String get annElementTrackNumber => 'رقم المقطع';

  @override
  String get annElementSubtitleTitle => '«Blue in Green»';

  @override
  String get annElementSubtitleArtist => '«Miles Davis»';

  @override
  String get annElementSubtitleAlbum => '«Kind of Blue»';

  @override
  String get annElementSubtitleYear => 'يُنطق كـ «من عام 1959».';

  @override
  String get annElementSubtitleTrackNumber => 'يُنطق كـ «المقطع 4».';

  @override
  String get annDelayOff => 'إيقاف';

  @override
  String annDelaySeconds(String seconds) {
    return '$seconds ث';
  }

  @override
  String annMaxLengthValue(int characters) {
    return '$characters حرفاً';
  }

  @override
  String get annVoiceRefresh => 'تحديث الأصوات';

  @override
  String get sysBehavScreenTitle => 'سلوك النظام';

  @override
  String get sysBehavSectionFocus => 'تركيز الصوت';

  @override
  String get sysBehavSectionUsb => 'مخرج USB';

  @override
  String get sysBehavSectionVolume => 'مستوى الصوت';

  @override
  String get sysBehavSectionLifecycle => 'التلاشي ودورة الحياة';

  @override
  String get sysBehavPauseOnNotifTitle => 'إيقاف مؤقت عند أصوات الإشعارات';

  @override
  String get sysBehavPauseOnNotifSubtitle =>
      'يوقف التشغيل مؤقتاً بدلاً من خفض الصوت عند صدور تنبيه نظام أو توجيه ملاحة. أوقف هذا الخيار لإبقاء الموسيقى بمستوى منخفض.';

  @override
  String get sysBehavResumeAfterCallTitle => 'استئناف بعد المكالمات';

  @override
  String get sysBehavResumeAfterCallSubtitle =>
      'يواصل التشغيل عند انتهاء مكالمة هاتفية أو مقاطعة أخرى، طالما لم يستحوذ تطبيق آخر على تركيز الصوت في الأثناء.';

  @override
  String get sysBehavUsbReleaseTitle => 'تحرير USB عند فقدان التركيز';

  @override
  String get sysBehavUsbReleaseSubtitle =>
      'يتخلى عن الاستحواذ الحصري على USB عندما يأخذ تطبيق آخر أو مكالمة تركيز الصوت، ليتمكن من استعادة المحول (DAC) لاحقاً.';

  @override
  String get sysBehavUsbReleaseNever => 'أبداً';

  @override
  String get sysBehavUsbReleasePermanent => 'دائم';

  @override
  String get sysBehavUsbReleaseTransient => 'مؤقت';

  @override
  String get sysBehavUsbReleaseNeverIconLabel =>
      'الاحتفاظ بـ USB عند كل فقدان للتركيز';

  @override
  String get sysBehavUsbReleasePermanentIconLabel =>
      'تحرير USB عند فقدان التركيز الدائم';

  @override
  String get sysBehavUsbReleaseTransientIconLabel =>
      'تحرير USB عند أي فقدان للتركيز';

  @override
  String get sysBehavCloseUsbBgTitle => 'إغلاق USB في الخلفية';

  @override
  String get sysBehavCloseUsbBgSubtitle =>
      'يحرر الاستحواذ الحصري عندما يغادر التطبيق الواجهة، ليتمكن تطبيق آخر على الجهاز من استخدام المحول (DAC).';

  @override
  String get sysBehavVolumeRockerTitle => 'الضغط المزدوج على الصوت للتخطي';

  @override
  String get sysBehavVolumeRockerSubtitle =>
      'الضغط المزدوج على زر الصوت الفعلي يتخطى إلى المقطع التالي بدلاً من تغيير مستوى الصوت مرتين.';

  @override
  String get sysBehavVolumeCurveTitle => 'منحنى مستوى الصوت';

  @override
  String get sysBehavVolumeCurveSubtitle =>
      'المنحنى الخطي يغير الكسب بنفس المقدار في كل خطوة. اللوغاريتمي يغير الجهارة المحسوسة بنفس المقدار، ما يجعل الخطوات الأولى هادئة والأخيرة عملية.';

  @override
  String get sysBehavCurveLinear => 'خطي';

  @override
  String get sysBehavCurveLogarithmic => 'لوغاريتمي';

  @override
  String get sysBehavCurveLinearIconLabel => 'استخدام منحنى صوت خطي';

  @override
  String get sysBehavCurveLogarithmicIconLabel => 'استخدام منحنى صوت لوغاريتمي';

  @override
  String get sysBehavVolumeStepTitle => 'خطوة مستوى الصوت';

  @override
  String get sysBehavVolumeStepSubtitle =>
      'مقدار التغير في خطوة صوت واحدة كنسبة مئوية من المقياس الكامل.';

  @override
  String get sysBehavFadeOutPauseTitle => 'تلاشي الصوت قبل الإيقاف المؤقت';

  @override
  String get sysBehavFadeOutPauseSubtitle =>
      'يخفض الصوت تدريجياً إلى الصفر قبل الإيقاف المؤقت حتى لا تنقطع الموسيقى فجأة. اضبطه على 0 للإيقاف الفوري.';

  @override
  String get sysBehavFadeOffValue => 'إيقاف';

  @override
  String get sysBehavStopTaskRemovedTitle =>
      'الإيقاف عند إغلاق التطبيق من الخلفية';

  @override
  String get sysBehavStopTaskRemovedSubtitle =>
      'يوقف التشغيل عند إزالة التطبيق من قائمة التطبيقات الأخيرة بدلاً من الإيقاف المؤقت والاحتفاظ بقائمة الانتظار.';

  @override
  String get sysBehavAndroidOnlyLimit =>
      'لأندرويد فقط: هذه المنصة لا توفر إشعاراً عند إزالة التطبيق من القائمة، لذا لا يمكن تطبيق الإعداد هنا.';

  @override
  String get sysBehavUsbOnlyLimit =>
      'لأندرويد فقط: مخرج USB الحصري غير متوفر على هذه المنصة، لذا لا يمكن تطبيق الإعداد هنا.';

  @override
  String get sysBehavVolumeRockerLimit =>
      'لأندرويد فقط: لا تصل أزرار الصوت الفعلية إلى التطبيق على هذه المنصة، لذا لا يمكن تطبيق الإعداد هنا.';

  @override
  String sysBehavFadeValueMs(int milliseconds) {
    return '$milliseconds مللي ثانية';
  }

  @override
  String sysBehavVolumeStepValue(int percent) {
    return '$percent %';
  }

  @override
  String get dlnaTitle => 'مشغّلات DLNA';

  @override
  String get dlnaSubtitle =>
      'شغّل الصوت على تلفاز أو مكبر صوت على شبكة Wi-Fi الخاصة بك.';

  @override
  String get dlnaScan => 'البحث عن الأجهزة';

  @override
  String get dlnaCastFile => 'بث ملف';

  @override
  String get dlnaCastCurrentTrack => 'بث المقطع الحالي';

  @override
  String get dlnaCastFileSemantics =>
      'اختر ملفاً صوتياً محلياً لبثه إلى المشغّل';

  @override
  String get dlnaCastCurrentSemantics =>
      'بث المقطع قيد التشغيل حالياً على هذا الجهاز إلى المشغّل';

  @override
  String get dlnaScanning => 'جاري البحث عن المشغّلات';

  @override
  String get dlnaNoDevices =>
      'لم يتم العثور على مشغّلات DLNA. تأكد من أن التلفاز أو مكبر الصوت على نفس الشبكة وأن مشاركة الوسائط مفعّلة.';

  @override
  String get dlnaConnect => 'اتصال';

  @override
  String get dlnaConnected => 'متصل';

  @override
  String get dlnaNothingPlaying => 'لا يوجد شيء قيد التشغيل';

  @override
  String get dlnaPause => 'إيقاف مؤقت';

  @override
  String get dlnaPrevious => 'السابق';

  @override
  String get dlnaNext => 'التالي';

  @override
  String get dlnaResume => 'استئناف';

  @override
  String get dlnaStop => 'إيقاف';

  @override
  String get dlnaSeek => 'التنقل الزمني';

  @override
  String get dlnaNowPlaying => 'قيد التشغيل الآن';

  @override
  String get dlnaRetry => 'إعادة المحاولة';

  @override
  String get dlnaErrorTitle => 'تعذر الوصول إلى الجهاز';

  @override
  String get dlnaPollLost =>
      'فُقد الاتصال بالمشغّل. قد تكون الحالة المعروضة قديمة؛ أعد المحاولة لإعادة الاتصال.';

  @override
  String get dlnaScanSemantics => 'فحص الشبكة بحثاً عن مشغّلات DLNA';

  @override
  String dlnaConnectTo(String deviceName) {
    return 'الاتصال بـ $deviceName';
  }

  @override
  String get dlnaStateStale => 'فُقد الاتصال';

  @override
  String get dlnaStateReady => 'جاهز';

  @override
  String get dlnaStateScanning => 'جاري البحث';

  @override
  String get dlnaStateConnecting => 'جاري الاتصال';

  @override
  String get dlnaStatePlaying => 'قيد التشغيل';

  @override
  String get dlnaStatePaused => 'متوقف مؤقتاً';

  @override
  String get dlnaStateStopped => 'متوقف';

  @override
  String get dlnaStateError => 'خطأ';

  @override
  String get remoteSrcTitle => 'المصادر البعيدة';

  @override
  String get remoteSrcIntro =>
      'شغّل الموسيقى المخزنة على جهاز NAS أو خادم WebDAV أو مضيف FTP.';

  @override
  String get remoteSrcAddSource => 'إضافة مصدر';

  @override
  String get remoteSrcAddSourceTooltip => 'إضافة مصدر بعيد';

  @override
  String get remoteSrcEmptyTitle => 'لا توجد مصادر بعيدة بعد';

  @override
  String get remoteSrcEmptyBody =>
      'أضف مكتبة WebDAV أو FTP أو SMB لتصفحها من هنا.';

  @override
  String get remoteSrcLoadFailed =>
      'تعذر قراءة المصادر المحفوظة. تم الاحتفاظ بها على القرص.';

  @override
  String get remoteSrcRetry => 'إعادة المحاولة';

  @override
  String get remoteSrcLoadMore => 'تحميل المزيد';

  @override
  String get remoteSrcActionsTooltip => 'إجراءات المصدر';

  @override
  String get remoteSrcEditSource => 'تعديل';

  @override
  String get remoteSrcDeleteSource => 'حذف';

  @override
  String get remoteSrcTestConnection => 'اختبار الاتصال';

  @override
  String get remoteSrcTestConnectionTooltip => 'اختبار هذا الاتصال';

  @override
  String get remoteSrcTesting => 'جاري الاختبار…';

  @override
  String get remoteSrcBrowse => 'تصفح';

  @override
  String get remoteSrcEditorAddTitle => 'إضافة مصدر بعيد';

  @override
  String get remoteSrcEditorEditTitle => 'تعديل المصدر البعيد';

  @override
  String get remoteSrcKindLabel => 'النوع';

  @override
  String get remoteSrcNameLabel => 'الاسم';

  @override
  String get remoteSrcNameHint => 'NAS غرفة المعيشة';

  @override
  String get remoteSrcHostLabel => 'المضيف';

  @override
  String get remoteSrcHostHint => '192.168.1.10 أو nas.local';

  @override
  String get remoteSrcPortLabel => 'المنفذ';

  @override
  String get remoteSrcTlsLabel => 'استخدام HTTPS';

  @override
  String get remoteSrcCleartextWarning =>
      'HTTPS متوقف: ستُرسل كلمة المرور وبيانات المكتبة دون تشفير. فعّله ما لم يكن الخادم لا يدعم TLS.';

  @override
  String get remoteSrcRootLabel => 'المجلد الجذري';

  @override
  String get remoteSrcRootHint => '/Music';

  @override
  String get remoteSrcRootHintShare => '/Share/Folder';

  @override
  String get remoteSrcUsernameLabel => 'اسم المستخدم';

  @override
  String get remoteSrcPasswordLabel => 'كلمة المرور';

  @override
  String get remoteSrcPasswordKeepHint => 'اتركه فارغاً للاحتفاظ بالمحفوظة';

  @override
  String get remoteSrcSubsonicUrlLabel => 'عنوان الخادم';

  @override
  String get remoteSrcSubsonicUrlHint => 'https://music.example.com';

  @override
  String get remoteSrcSubsonicUrlInvalid =>
      'أدخل عنوان الخادم الكامل، مثلاً https://music.example.com.';

  @override
  String get remoteSrcCancel => 'إلغاء';

  @override
  String get remoteSrcSave => 'حفظ';

  @override
  String get remoteSrcSaveFailed => 'تعذر حفظ المصدر.';

  @override
  String get remoteSrcCredentialsFailed =>
      'تم حفظ المصدر، لكن تعذر تخزين كلمة المرور بشكل آمن.';

  @override
  String get remoteSrcHostRequired => 'المضيف مطلوب.';

  @override
  String get remoteSrcPortRange => 'يجب أن يكون المنفذ بين 1 و 65535.';

  @override
  String get remoteSrcNameRequired => 'الاسم مطلوب.';

  @override
  String get remoteSrcRootRequired => 'حدّد مجلداً جذرياً، مثلاً /Music.';

  @override
  String get remoteSrcShareRequired =>
      'يحتاج SMB إلى مشاركة في الجذر، مثلاً /Music.';

  @override
  String get remoteSrcConnectedIn => 'تم الاتصال خلال';

  @override
  String get remoteSrcNotTested => 'لم يُختبر بعد';

  @override
  String get remoteSrcAnonymous => 'مجهول';

  @override
  String get remoteSrcBrowserTitle => 'تصفح';

  @override
  String get remoteSrcRootCrumb => 'الجذر';

  @override
  String get remoteSrcEmptyFolder => 'هذا المجلد فارغ.';

  @override
  String get remoteSrcFolderLoadFailed => 'تعذر قراءة هذا المجلد.';

  @override
  String get remoteSrcClose => 'إغلاق';

  @override
  String get remoteSrcFileNameUnknown => 'ملف';

  @override
  String get remoteSrcFolderLabel => 'مجلد';

  @override
  String get remoteSrcSearchLibrary => 'البحث في المكتبة';

  @override
  String get remoteSrcSearchHint => 'ابحث عن فنانين، ألبومات، أغاني…';

  @override
  String get remoteSrcSearchClear => 'مسح البحث';

  @override
  String get remoteSrcNoSearchResults => 'لم يتم العثور على نتائج.';

  @override
  String get remoteSrcArtistsHeader => 'الفنانون';

  @override
  String get remoteSrcAlbumsHeader => 'الألبومات';

  @override
  String get remoteSrcSongsHeader => 'الأغاني';

  @override
  String get remoteSrcCacheTitle => 'الصوت المخزّن مؤقتاً';

  @override
  String get remoteSrcCacheBody => 'تُحفظ الملفات التي شغّلتها للتنقل السريع.';

  @override
  String get remoteSrcClearCache => 'مسح الذاكرة المؤقتة';

  @override
  String get remoteSrcClearCacheTooltip => 'حذف الصوت المخزّن مؤقتاً';

  @override
  String get remoteSrcCacheCleared => 'تم حذف الصوت المخزّن مؤقتاً.';

  @override
  String get remoteSrcCalculating => 'جاري الحساب…';

  @override
  String get remoteSrcUpnpTitle => 'خوادم وسائط UPnP';

  @override
  String get remoteSrcUpnpIntro =>
      'ابحث عن خادم وسائط DLNA على هذه الشبكة وتصفحه هنا.';

  @override
  String get remoteSrcUpnpSearch => 'البحث عن خوادم';

  @override
  String get remoteSrcUpnpSearching => 'جاري البحث عن خوادم الوسائط…';

  @override
  String get remoteSrcUpnpNone => 'لم يتم العثور على خادم وسائط';

  @override
  String get remoteSrcUpnpUse => 'استخدام هذا الخادم';

  @override
  String get remoteSrcUpnpFailed =>
      'تعذر اكتشاف خوادم الوسائط. تأكد من أن هذا الجهاز على نفس الشبكة.';

  @override
  String get remoteSrcDeleteTitle => 'حذف هذا المصدر؟';

  @override
  String get remoteSrcDeleteBody =>
      'ستُحذف كلمة المرور المحفوظة والصوت المخزّن مؤقتاً أيضاً.';

  @override
  String get remoteSrcKindWebdavDesc => 'Nextcloud و ownCloud و Apache mod_dav';

  @override
  String get remoteSrcKindFtpDesc => 'خوادم FTP العادية وأجهزة التوجيه';

  @override
  String get remoteSrcKindSmbDesc => 'مشاركات ويندوز و Samba (أندرويد فقط)';

  @override
  String get remoteSrcKindSubsonicDesc =>
      'Navidrome و Airsonic و Gonic وخوادم Subsonic الأخرى';

  @override
  String get remoteSrcKindUpnpDesc => 'خوادم وسائط DLNA المكتشفة على شبكتك';

  @override
  String remoteSrcConnectedInMs(int milliseconds) {
    return 'تم الاتصال خلال $milliseconds مللي ثانية';
  }

  @override
  String remoteSrcDeleteConfirmTitle(String name) {
    return 'حذف «$name»؟';
  }

  @override
  String get audioProfScreenTitle => 'ملفات الصوت التعريفية';

  @override
  String get audioProfCaptureAction => 'حفظ الإعداد الحالي';

  @override
  String get audioProfImportAction => 'استيراد';

  @override
  String get audioProfRefreshTooltip => 'إعادة تحميل الملفات';

  @override
  String get audioProfDeviceLabelPrefix => 'الجهاز الحالي';

  @override
  String get audioProfDeviceUnknown => 'لم يتم اكتشاف جهاز إخراج';

  @override
  String get audioProfCaptureDialogTitle => 'تسمية هذا الملف';

  @override
  String get audioProfCaptureDialogMessage =>
      'يحفظ إعدادات المعادل و DSP والمخرج والبت المثالي الحالية في ملف واحد يمكنك مشاركته.';

  @override
  String get audioProfCaptureDialogHint => 'مثال: USB DAC - متوازن';

  @override
  String get audioProfCaptureConfirm => 'حفظ';

  @override
  String get audioProfNameRequired => 'أدخل اسماً للملف التعريفي.';

  @override
  String get audioProfCaptureSaved => 'تم حفظ الملف التعريفي.';

  @override
  String get audioProfCaptureFailed => 'فشل حفظ الملف التعريفي.';

  @override
  String get audioProfImportSaved => 'تم استيراد الملف التعريفي.';

  @override
  String get audioProfImportFailed => 'تعذر استيراد ملف التعريف هذا.';

  @override
  String get audioProfImportMissing => 'لم يعد هذا الملف موجوداً.';

  @override
  String get audioProfApplyConfirm => 'تطبيق';

  @override
  String get audioProfApplyDialogTitle => 'تطبيق الملف التعريفي؟';

  @override
  String get audioProfApplyFailed => 'فشل تطبيق الملف التعريفي.';

  @override
  String get audioProfApplyTooltip => 'تطبيق الملف التعريفي';

  @override
  String get audioProfShareTooltip => 'مشاركة الملف التعريفي';

  @override
  String get audioProfDeleteTooltip => 'حذف الملف التعريفي';

  @override
  String get audioProfDefaultTooltip => 'الملف الافتراضي';

  @override
  String get audioProfDefaultDialogTitle => 'الملف الافتراضي';

  @override
  String get audioProfDefaultDialogMessage =>
      'اختر الملف المحدد كافتراضي لهذا الجهاز. مسحه يُبقي إعداداتك الحالية دون تغيير.';

  @override
  String get audioProfDefaultNone => 'بدون افتراضي';

  @override
  String get audioProfDefaultSaved => 'تم حفظ الملف الافتراضي.';

  @override
  String get audioProfDefaultCleared => 'تم مسح الملف الافتراضي.';

  @override
  String get audioProfDefaultMissing =>
      'لم يعد هذا الملف التعريفي متوفراً على هذا الجهاز.';

  @override
  String get audioProfDefaultBadge => 'الملف الافتراضي';

  @override
  String get audioProfCancelAction => 'إلغاء';

  @override
  String get audioProfDeleteConfirm => 'حذف';

  @override
  String get audioProfDeleteDialogTitle => 'حذف الملف التعريفي؟';

  @override
  String get audioProfDeleted => 'تم حذف الملف التعريفي.';

  @override
  String get audioProfDeleteFailed => 'فشل حذف الملف التعريفي.';

  @override
  String get audioProfShareFailed => 'فشلت مشاركة الملف التعريفي.';

  @override
  String get audioProfEmptyTitle => 'لا توجد ملفات صوت تعريفية بعد';

  @override
  String get audioProfEmptySubtitle =>
      'احفظ إعدادك الحالي لإعادة استخدامه على جهاز آخر أو سماعة أخرى.';

  @override
  String get audioProfErrorTitle => 'تعذر تحميل الملفات التعريفية';

  @override
  String get audioProfErrorSubtitle =>
      'قد يكون تخزين التطبيق غير متاح. حاول مجدداً بعد قليل.';

  @override
  String get audioProfRetry => 'إعادة المحاولة';

  @override
  String get audioProfFormatCorrupt =>
      'هذا الملف ليس ملف صوت تعريفي صالحاً لـ Pulsr.';

  @override
  String get audioProfFormatMissingVersion =>
      'يفتقد الملف التعريفي إلى إصدار التنسيق.';

  @override
  String get audioProfFormatTooLarge =>
      'حجم ملف التعريف أكبر من الحد المسموح به وهو 512 كيلوبايت.';

  @override
  String get audioProfFormatTooManyValues =>
      'يحتوي الملف التعريفي على أكثر من 200 إعداد.';

  @override
  String get audioProfFormatEmptyKey =>
      'يحتوي الملف التعريفي على اسم إعداد فارغ.';

  @override
  String get audioProfFormatInvalidId => 'معرّف الملف التعريفي غير صالح.';

  @override
  String get audioProfStoreFailed => 'تعذر حفظ الملف التعريفي.';

  @override
  String audioProfApplyDialogBody(String name) {
    return 'سيستبدل هذا إعدادات الصوت الحالية بـ «$name». تُحفظ نسخة احتياطية من الإعداد الحالي تلقائياً أولاً ليمكن التراجع عند حدوث فشل جزئي.';
  }

  @override
  String get audioProfApplyDoneOne => 'تم تطبيق إعداد واحد.';

  @override
  String audioProfApplyDoneMany(int count) {
    return 'تم تطبيق $count إعدادات.';
  }

  @override
  String audioProfApplyDoneWithSkippedOne(String appliedMessage) {
    return '$appliedMessage تم تخطي إعداد واحد غير مدعوم.';
  }

  @override
  String audioProfApplyDoneWithSkippedMany(String appliedMessage, int skipped) {
    return '$appliedMessage تم تخطي $skipped إعدادات غير مدعومة.';
  }

  @override
  String get audioProfApplyFailedRolledBackOne =>
      'تعذر كتابة إعداد واحد؛ تمت استعادة إعداداتك السابقة.';

  @override
  String audioProfApplyFailedRolledBackMany(int failed) {
    return 'تعذر كتابة $failed إعدادات؛ تمت استعادة إعداداتك السابقة.';
  }

  @override
  String get audioProfApplyFailedRollbackIncompleteOne =>
      'تعذر كتابة إعداد واحد ولم تكتمل استعادة الإعدادات السابقة بالكامل.';

  @override
  String audioProfApplyFailedRollbackIncompleteMany(int failed) {
    return 'تعذر كتابة $failed إعدادات ولم تكتمل استعادة الإعدادات السابقة بالكامل.';
  }

  @override
  String get audioProfImportSavedSkippedOne =>
      'تم استيراد الملف التعريفي. تم تخطي إعداد واحد غير مدعوم.';

  @override
  String audioProfImportSavedSkippedMany(int skipped) {
    return 'تم استيراد الملف التعريفي. تم تخطي $skipped إعدادات غير مدعومة.';
  }

  @override
  String audioProfDeleteDialogBody(String name) {
    return 'سيُزال «$name» من هذا الجهاز. لا يمكن التراجع عن ذلك.';
  }

  @override
  String audioProfShareText(String name) {
    return 'ملف صوت Pulsr التعريفي: $name';
  }

  @override
  String get audioProfSummaryOne => 'إعداد واحد';

  @override
  String audioProfSummaryMany(int settings) {
    return '$settings إعدادات';
  }

  @override
  String audioProfBackupOf(String name) {
    return 'قبل $name';
  }

  @override
  String audioProfFormatNewerVersion(int version) {
    return 'يستخدم هذا الملف التنسيق $version، وهو أحدث مما يدعمه هذا الإصدار. حدّث Pulsr لاستيراده.';
  }

  @override
  String audioProfFormatInvalidVersionNumber(int version) {
    return 'التنسيق $version ليس إصدار ملف تعريفي مدعوماً.';
  }

  @override
  String audioProfFormatInvalidValue(String key) {
    return 'الإعداد «$key» له قيمة لا يمكن لهذا الإصدار قراءتها.';
  }

  @override
  String get usbErgoScreenTitle => 'تحسينات USB';

  @override
  String get usbErgoSectionDevice => 'محول DAC المتصل';

  @override
  String get usbErgoSectionQuirks => 'تخصيصات الجهاز';

  @override
  String get usbErgoSectionDiagnostics => 'التشخيص';

  @override
  String get usbErgoSectionJson => 'ملف JSON التعريفي';

  @override
  String get usbErgoJsonHint =>
      'انسخ هذا أو شاركه لإعادة تطبيق الإعداد على جهاز آخر.';

  @override
  String get usbErgoNoDeviceTitle => 'لا يوجد محول USB DAC متصل';

  @override
  String get usbErgoNoDeviceSubtitle => 'وصّل جهاز صوت USB لتعديل تخصيصاته.';

  @override
  String get usbErgoRefreshAction => 'فحص مجدداً';

  @override
  String get usbErgoUnknownDevice => 'USB DAC';

  @override
  String get usbErgoHidTitle => 'أزرار وسائط HID';

  @override
  String get usbErgoHidHint =>
      'يقرأ أزرار التشغيل/الإيقاف والتخطي ومستوى الصوت من المحول.';

  @override
  String get usbErgoAudioSectionTitle => 'تخصيصات نقل الصوت';

  @override
  String get usbErgoAudioSectionHint =>
      'تُطبّق على مسار USB المباشر فقط. القيم التي تغيّر دلالات البت المثالي تُعرض في حالة البث.';

  @override
  String get usbErgoForce16Title => 'فرض إخراج 16-بت';

  @override
  String get usbErgoForce16Hint =>
      'يقتطع المصادر الأوسع؛ ولا يمكن للبث حينها ادعاء البت المثالي.';

  @override
  String get usbErgoAltResetTitle => 'إعادة ضبط الإعداد البديل عند الإيقاف';

  @override
  String get usbErgoAltResetHint =>
      'يُعيد المحول إلى الإعداد البديل 0 قبل تحرير الواجهة.';

  @override
  String get usbErgoDisableFeedbackTitle => 'تجاهل نقطة نهاية التغذية الراجعة';

  @override
  String get usbErgoDisableFeedbackHint =>
      'لمحولات DAC التي تعاني من خلل في بث التغذية الراجعة؛ يتم توجيه الانحراف تلقائياً.';

  @override
  String get usbErgoUac1ReassertTitle => 'إعادة تأكيد معدل UAC1';

  @override
  String get usbErgoUac1ReassertHint =>
      'يعيد كتابة معدل العينة بعد اختيار الإعداد البديل.';

  @override
  String get usbErgoDisableClockSwitchTitle => 'عدم برمجة ساعة UAC2';

  @override
  String get usbErgoDisableClockSwitchHint =>
      'يحتفظ المحول بساعته الخاصة؛ لا يمكن التحقق من البت المثالي.';

  @override
  String get usbErgoSilenceLabel => 'الصمت قبل البدء (مللي ثانية)';

  @override
  String get usbErgoTransferSizeLabel => 'حجم النقل (بايت، 0 = تلقائي)';

  @override
  String get usbErgoBufferLabel => 'هدف المخزن المؤقت (مللي ثانية، 0 = تلقائي)';

  @override
  String get usbErgoSelectorPinLabel => 'دبوس محدد الساعة (فارغ = تلقائي)';

  @override
  String get usbErgoVolumeCalibrationLabel =>
      'معايرة مستوى الصوت (ديسيبل، من -24.0 إلى +24.0)';

  @override
  String get usbErgoNumberInvalid => 'أدخل رقماً ضمن النطاق المسموح.';

  @override
  String get usbErgoProbeAction => 'قياس سرعة الناقل';

  @override
  String get usbErgoProbeTooltip => 'قياس سرعة ناقل USB';

  @override
  String get usbErgoBusSpeedUnknown => 'غير مقاسة';

  @override
  String get usbErgoHidStatusLabel => 'حالة HID';

  @override
  String get usbErgoHidNotClaimed => 'غير مستحوذ عليه';

  @override
  String get usbErgoHidClaimed => 'مستحوذ عليه، أزرار التحكم جاهزة';

  @override
  String get usbErgoHidClaimedNoConsumer => 'مستحوذ عليه، لا يوجد تقرير تحكم';

  @override
  String get usbErgoResetAltAction => 'إعادة ضبط الإعداد البديل';

  @override
  String get usbErgoResetAltTooltip => 'إعادة المحول إلى الإعداد البديل 0';

  @override
  String get usbErgoSaveAction => 'حفظ الملف التعريفي';

  @override
  String get usbErgoSaveTooltip => 'حفظ ملف تعريف هذا الجهاز';

  @override
  String get usbErgoDeleteAction => 'حذف الملف التعريفي';

  @override
  String get usbErgoDeleteTooltip => 'حذف ملف تعريف هذا الجهاز';

  @override
  String get usbErgoExportTooltip => 'تصدير JSON';

  @override
  String get usbErgoCopyTooltip => 'نسخ JSON';

  @override
  String get usbErgoCopied => 'تم نسخ ملف JSON التعريفي';

  @override
  String get usbErgoSaved => 'تم حفظ الملف التعريفي وتطبيقه';

  @override
  String get usbErgoDeleted =>
      'تم حذف الملف التعريفي، جاري استخدام الإعدادات الافتراضية';

  @override
  String get usbErgoActiveProfileLabel => 'الملف النشط';

  @override
  String get usbErgoNoProfileStored => 'افتراضي (لا شيء محفوظ)';

  @override
  String get usbErgoSaveFailed => 'تعذر حفظ الملف التعريفي.';

  @override
  String get usbErgoDeleteFailed => 'تعذر حذف الملف التعريفي.';

  @override
  String get usbErgoNoDeviceId =>
      'لا يبلغ المحول عن معرّفات USB، لذا لا يمكن حفظ ملف تعريفي.';

  @override
  String get usbErgoApplyFailed => 'فشل استدعاء تحسينات USB الأصلي.';

  @override
  String get usbErgoBusSpeedUnavailable => 'لا يبلغ هذا الجهاز عن سرعة الناقل.';

  @override
  String get usbErgoResetAltFailed => 'فشلت إعادة ضبط الإعداد البديل.';

  @override
  String get usbErgoExportUnavailable => 'التصدير غير متاح في هذه الشاشة.';

  @override
  String get diagScreenTitle => 'التشخيص';

  @override
  String get diagRefreshTooltip => 'تحديث التشخيص';

  @override
  String get diagRetry => 'إعادة المحاولة';

  @override
  String get diagBuildModeDebug => 'تصحيح';

  @override
  String get diagBuildModeProfile => 'تحليل أداء';

  @override
  String get diagBuildModeRelease => 'إصدار';

  @override
  String get diagDeviceTitle => 'جهاز الإخراج';

  @override
  String get diagDeviceUnknown => 'جهاز إخراج غير معروف';

  @override
  String get diagUsbUnavailable => 'تشخيص USB غير متاح';

  @override
  String get diagPathsTitle => 'مسارات الإخراج';

  @override
  String get diagPathsNativeNotReported => 'غير مُبلّغ من المحرك الأصلي';

  @override
  String get diagPathsUnavailable =>
      'لا يبلغ المحرك الأصلي في هذا الإصدار عن عدادات xrun. الأصفار أدناه تعني «غير مقاس» وليس «بلا تقطّع».';

  @override
  String get diagDspTitle => 'مراحل DSP';

  @override
  String get diagDspNone => 'لا توجد مراحل DSP مفعّلة';

  @override
  String get diagSafeModeTitle => 'الوضع الآمن';

  @override
  String get diagSafeModeOn => 'الوضع الآمن نشط';

  @override
  String get diagSafeModeOff => 'الوضع الآمن متوقف';

  @override
  String get diagSafeModeReset => 'إعادة ضبط الوضع الآمن';

  @override
  String get diagSafeModeEnter => 'الدخول إلى الوضع الآمن';

  @override
  String get diagSafeModeExit => 'الخروج من الوضع الآمن';

  @override
  String get diagSafeModeEntered =>
      'تم تفعيل الوضع الآمن. تم إيقاف AAudio وصوت USB والبت المثالي الصارم.';

  @override
  String get diagSafeModeExited =>
      'تم إيقاف الوضع الآمن. تمت استعادة إعدادات الإخراج السابقة.';

  @override
  String get diagSafeModeResetDone => 'تمت إعادة ضبط الوضع الآمن.';

  @override
  String get diagSafeModeResetFailed => 'فشلت إعادة ضبط الوضع الآمن.';

  @override
  String get diagSafeModePersistFailed => 'تعذر حفظ حالة الوضع الآمن.';

  @override
  String get diagLogsTitle => 'السجل الأخير';

  @override
  String get diagLogsEmpty => 'لا توجد إدخالات سجل مخزّنة بعد.';

  @override
  String get diagExportAction => 'تصدير الحزمة';

  @override
  String get diagExportFailed => 'فشل تصدير حزمة التشخيص.';

  @override
  String get diagShareText => 'حزمة تشخيص Pulsr';

  @override
  String get diagSelfTestAction => 'إعادة تشغيل الاختبار الذاتي';

  @override
  String get diagSelfTestRunning => 'جاري تشغيل الاختبار الذاتي...';

  @override
  String get diagErrorTitle => 'التشخيص غير متاح';

  @override
  String get diagErrorSubtitle => 'تعذر إنشاء الحزمة. أعد المحاولة بعد قليل.';

  @override
  String diagAppSummary(String version, String platform, String mode) {
    return 'Pulsr $version - $platform - إصدار $mode';
  }

  @override
  String diagCounterSummary(int xruns, int underruns) {
    return 'xruns $xruns - نقص تدفق $underruns';
  }

  @override
  String get diagCountersReported => 'مُبلّغ من المحرك الأصلي';

  @override
  String get diagCountersNotReported => 'غير مُبلّغ من المحرك الأصلي';

  @override
  String diagDspSummary(int enabled, int total) {
    return '$enabled من $total مراحل مفعّلة';
  }

  @override
  String get diagSafeModeFailuresOne => 'فشل إخراج متتالٍ واحد';

  @override
  String diagSafeModeFailuresMany(int count) {
    return '$count حالات فشل إخراج متتالية';
  }

  @override
  String diagSafeModeThreshold(int threshold) {
    return 'يعود للوضع الآمن بعد $threshold حالات فشل متتالية.';
  }

  @override
  String diagSafeModeFallbackDescription(String device, int failures) {
    return 'تم إيقاف مخرج AAudio المباشر وصوت USB العتادي والبت المثالي الصارم، وتم تحويل DSD إلى PCM للجهاز $device بعد $failures حالات فشل إخراج متتالية.';
  }

  @override
  String diagSelfTestPassed(int sections, int elapsedMs) {
    return 'نجح الاختبار الذاتي: تم جمع $sections أقسام خلال $elapsedMs مللي ثانية.';
  }

  @override
  String diagSelfTestFailed(String message) {
    return 'فشل الاختبار الذاتي: $message';
  }

  @override
  String get onboardingStartListening => 'ابدأ الاستماع';

  @override
  String quranAyahsCount(int count) {
    return '$count آيات';
  }

  @override
  String quranAyahProgress(int current, int total) {
    return 'آية $current / $total';
  }

  @override
  String quranVersesCount(int count) {
    return '$count آية';
  }

  @override
  String get dspTools => 'أدوات DSP';

  @override
  String syncPipelineFramesDetail(int frames, String khz) {
    return '$frames إطار @ $khz كيلوهرتز';
  }

  @override
  String syncUsbUnderrunsOverrunsDetail(int underruns, int overruns) {
    return 'نقص التدفق: $underruns | زيادة التدفق: $overruns';
  }

  @override
  String get vdcInvalidFile => 'ملف غير صالح أو يتعذر الوصول إليه';

  @override
  String get vdcInvalidFileSize =>
      'حجم ملف غير صالح (يجب أن يكون أكبر من 0 وأقل من 2 ميجابايت)';

  @override
  String get lyricsSourceExternalLrc => 'ملف LRC';

  @override
  String annFromYear(int year) {
    return 'من عام $year';
  }

  @override
  String annTrackNumber(int number) {
    return 'المقطع $number';
  }

  @override
  String quranAyahRange(int start, int end) {
    return 'الآية $start-$end';
  }

  @override
  String get ringtoneAndroidOnly => 'إعداد النغمة مدعوم على أندرويد فقط';

  @override
  String get onboardingHiResSampleSpec => '24 بت / 192 كيلوهرتز • FLAC';

  @override
  String get rcStartMultiPoint => 'بدء المعايرة من 3 نقاط';

  @override
  String get discordStatusActiveTrack => 'نشط • يعرض المقطع المشغل حالياً';

  @override
  String get discordStatusConfiguredTap => 'مُعدّ • اضغط للتفعيل';

  @override
  String get discordActiveBadge => 'نشط';

  @override
  String get settingsCanvasTitle => 'غلاف سبوتيفاي / الأعمال المتحركة';

  @override
  String get settingsCanvasSubtitle =>
      'تشغيل خلفيات فيديو متكررة للمقاطع المدعومة (Spotify وApple Music وTidal)';

  @override
  String get settingsCanvasBackdropTitle => 'خلفية محيطية بملء الشاشة';

  @override
  String get settingsCanvasBackdropSubtitle =>
      'عرض الفيديو المتكرر بتمويه خلف عناصر التحكم بدلاً من داخل بطاقة الغلاف';

  @override
  String crossfadeBlendDesc(String seconds) {
    return 'سيتم دمج الأغاني خلال $seconds ثوانٍ';
  }

  @override
  String get crossfadeDisabledDesc =>
      'الانتقال المتداخل معطل (تنتهي الأغاني بشكل طبيعي)';

  @override
  String get automixDetailedSubtitle =>
      'مزامنة إيقاع DJ ذكية، وتمديد السرعة، ومحاذاة النبضات';

  @override
  String get usbClockVerified => 'تم التحقق من الساعة';

  @override
  String get usbMuteDac => 'كتم صوت DAC';

  @override
  String get usbUnmuteDac => 'إلغاء كتم صوت DAC';

  @override
  String get checkForUpdatesTitle => 'التحقق من التحديثات';

  @override
  String get checkForUpdatesSubtitle =>
      'التحقق من إصدارات GitHub بحثاً عن نسخة جديدة';

  @override
  String get settingsQuickControls => 'عناصر التحكم السريعة';

  @override
  String get settingsDisableBlurTitle => 'تعطيل الضبابية';

  @override
  String get settingsDisableBlurSubtitle =>
      'إيقاف تأثير الضبابية في جميع الشاشات والقوائم لأداء أكثر سلاسة';
}
