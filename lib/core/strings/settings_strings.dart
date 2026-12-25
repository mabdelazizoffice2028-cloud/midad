/// settings presentation strings. Exact Arabic copy preserved.
class AppStringsSettings {
  AppStringsSettings._();

  static const versionLabel = 'الإصدار';

  static const privacyLabel = 'الخصوصية';

  static const privacyBody =
      'كل بياناتك على هذا الجهاز فقط. لا إنترنت، لا حسابات، لا تتبّع، '
      'والنسخ الاحتياطي التلقائي لأندرويد مغلق؛ لا تخرج نسخة من الجهاز '
      'إلا في ملف تختار مكانه بنفسك.';

  static const restoreAction = 'استعد';

  static const restoreDone = 'استُعيدت النسخة الاحتياطية';

  static const restoreInvalid = 'الملف المختار ليس نسخة مداد صالحة';

  static const restoreFileUnreadable = 'تعذّرت قراءة ملف النسخة المختار';

  static const dangerZone = 'منطقة الحذر';

  static const wipeAll = 'مسح كل البيانات';

  static const wipeAllHint = 'يعود التطبيق كما كان أول مرة';

  static const wipeAllQuestion = 'مسح كل البيانات؟';

  static const wipeAllBody =
      'ستُحذف الكتب والجلسات والاقتباسات والنصوص كلها. '
      'خذ نسخة احتياطية أولًا إن أردت الاحتفاظ بها.';

  static const wipeAllConfirm = 'امسح الكل';

  static const wipeDone = 'مُسحت البيانات';

  // ---- Journey / goals / desk (added) ----

  static const loadWarning =
      'البيانات المحفوظة تالفة أو لا تطابق بصمة التحقق. حُفظت نسخة منها '
      'جانبًا ولم تُكتب فوقها بيانات جديدة. صدّر النسخة التالفة من '
      'الإعدادات، ثم استعد نسخة صالحة أو اختر البدء من جديد صراحة؛ '
      'لن تُحفظ تعديلات جديدة قبل ذلك.';

  static const loadFailedTitle = 'تعذّرت قراءة بيانات مداد';

  static const loadFailedBody =
      'حدث خطأ أثناء قراءة البيانات المحفوظة، لذلك لم يبدأ مداد من '
      'جديد ولم يكتب فوق بياناتك. أعد المحاولة؛ وإن تكرر الخطأ أعد '
      'تشغيل الجهاز ثم حاول مرة أخرى.';

  static const retryLoad = 'إعادة المحاولة';

  static const corruptExported = 'حُفظت النسخة التالفة في ملف';

  static const corruptExportFailed = 'تعذّر تصدير النسخة التالفة';

  static const startFreshAfterCorrupt = 'البدء من جديد بعد حفظ النسخة التالفة';

  static const startFreshAfterCorruptBody =
      'سيبدأ مداد ببيانات جديدة ويكتب فوق موضع البيانات التالفة الحالي، '
      'لكن النسخ التالفة المحفوظة جانبًا ستبقى قابلة للتصدير. '
      'الأفضل تصديرها أولًا.';

  static const startFreshDone =
      'بدأ مداد من جديد، وبقيت النسخة التالفة محفوظة جانبًا';

  static const saveFailedWarning =
      'تنبيه: تعذّر الحفظ على الجهاز. خذ نسخة احتياطية من الإعدادات.';

  static const appearance = 'المظهر';

  static const fontSizeLabel = 'حجم الخط';

  static const exportSection = 'تصدير للقراءة والمشاركة';

  static const exportCsv = 'نسخ قائمة الكتب (CSV)';

  static const exportMarkdown = 'نسخ الاقتباسات والكتابات (Markdown)';

  static const exportCopied = 'نُسخ التصدير';

  static String restorePreview(
    int books,
    int sessions,
    int quotes,
    int writings,
  ) =>
      'هذه النسخة فيها: $books كتاب، $sessions جلسة، $quotes اقتباس، $writings نص. ستستبدل البيانات الحالية.';

  // ---- BRD additions ----

  static const exportSelected = 'تصدير المحدد';

  static const selectForExport = 'تحديد للتصدير';

  static const generalTextSize = 'حجم خط الواجهة';

  static const soundsLabel = 'أصوات الواجهة الخفيفة';

  static const soundsHint =
      'نقرات هادئة عند التنقل والأزرار فقط، أبدًا أثناء القراءة أو الكتابة.';

  static const hapticsLabel = 'الاهتزاز الخفيف';

  static const reducedMotionLabel = 'تقليل الحركة';

  static const cardPresentation = 'عرض الكتب الافتراضي';

  static const autosaveIndicator = 'إظهار حالة الحفظ التلقائي';

  static const restoreEncrypted = 'استعادة نسخة مشفرة';

  static const wrongPassword = 'كلمة المرور غير صحيحة أو النسخة تالفة.';

  static const initialPrefs = 'تفضيلات أولية (يمكن تغييرها لاحقًا)';

  static const aboutCredits =
      'الخط: أميري (Amiri) برخصة SIL Open Font License 1.1';

  static const aboutPrivacy =
      'كل بياناتك على هذا الجهاز فقط. لا إنترنت، لا حسابات، لا تتبع، ولا نشر تلقائي أبدًا.';

  static const componentShowcase = 'معرض المكونات (للمطور)';

  static const libraryOwner = 'صاحب المكتبة';

  static const readingTextSize = 'حجم خط القراءة';

  static const settingsReadingWriting = 'تفضيلات القراءة والكتابة';

  static const writingTextSize = 'حجم خط الكتابة';

  static const settings = 'الإعدادات';

  // ---- Common actions ----

  static const backupSection = 'النسخة الاحتياطية';

  static const copyBackup = 'حفظ نسخة احتياطية في ملف (JSON)';

  static const copyBackupHint =
      'اختر مكان الملف بنفسك؛ لا تُنسخ النسخة إلى الحافظة';

  static const viewBackup = 'عرض النسخة الاحتياطية';

  static const backupCopied = 'حُفظت النسخة الاحتياطية في ملف';

  static const backupSaveCancelled = 'أُلغي حفظ النسخة الاحتياطية';

  static const backupSaveFailed = 'تعذّر حفظ النسخة الاحتياطية في ملف';

  static const restoreBackup = 'استعادة من نسخة احتياطية';

  static const restoreBackupHint =
      'اختر ملف نسخة مداد؛ سيحلّ محلّ البيانات الحالية بعد التحقق';

  static const restoreBackupTitle = 'استعادة نسخة احتياطية';

  static const corruptBackupsTitle = 'نسخ البيانات التالفة المحفوظة';

  static const corruptBackupsHint =
      'يحتفظ مداد بآخر 3 نسخ تالفة بتاريخها لتصديرها وفحصها، '
      'ولا يكتب فوقها بصمت.';

  static const exportCorruptBackup = 'تصدير النسخة التالفة';

  static String corruptBackupLabel(String date, int bytes) =>
      'نسخة تالفة · $date · $bytes بايت';

  static const themeLight = 'فاتح';

  static const themeSepia = 'ورقي دافئ';

  static const themeDark = 'ليلي';

  static const settingsAction = 'الإعدادات';

  static const settingsAppearance = 'المظهر والتخصيص';

  static const settingsData = 'إدارة البيانات';

  static const settingsPrivacy = 'الخصوصية والأمان';

  static const settingsNotifications = 'الإشعارات والتذكيرات';

  static const settingsAbout = 'حول مداد';

  static const themeSystem = 'حسب النظام';

  static const accentLabel = 'لون التمييز';

  static const accentCalmBlue = 'أزرق هادئ';

  static const accentSage = 'أخضر مريمي';

  static const accentLavender = 'لافندر';

  static const accentSand = 'رملي';

  static const accentSlate = 'أزرق أردوازي';

  static const encryptedBackup = 'نسخة احتياطية مشفرة بكلمة مرور';

  static const backupPassword = 'كلمة مرور النسخة';

  static const backupPasswordWarn =
      'إن نسيت كلمة المرور فلن يمكن استعادة النسخة المشفرة.';

  static const copyEncryptedBackup = 'حفظ النسخة المشفرة في ملف';

  static const safetyBackupNote =
      'قبل الاستعادة تُحفظ نسخة أمان من بياناتك الحالية، ويمكن التراجع إن فشلت الاستعادة.';

  static const appLock = 'قفل التطبيق برقم سري';

  static const setPin = 'تعيين الرقم السري';

  static const changePin = 'تغيير الرقم السري';

  static const removePin = 'إزالة القفل';

  static const pinField = 'الرقم السري (6 أرقام على الأقل)';

  static const pinTooShort = 'اختر رقمًا سريًا من 6 أرقام على الأقل.';

  static const pinRecoveryNote =
      'احفظ الرقم السري جيدًا: لا توجد طريقة لاسترداده داخل مداد إن نسيته، '
      'ولن يفتح التطبيق من شاشة القفل بدونه. خذ نسخة احتياطية في ملف خارج '
      'الجهاز قبل تفعيل القفل؛ فهي طريق الرجوع الوحيد بعد مسح بيانات '
      'التطبيق أو إعادة تثبيته. القفل يحمي واجهة التطبيق، لكن بيانات '
      'مداد على الجهاز ليست مشفرة بهذا الرقم.';

  static const pinForgotNote =
      'إن نسيت الرقم السري فلا يمكن استرداده من داخل مداد. '
      'استخدم نسخة احتياطية محفوظة خارج الجهاز بعد مسح بيانات التطبيق '
      'أو إعادة تثبيته.';

  static String pinLockedWait(int seconds) =>
      'محاولات خاطئة كثيرة. انتظر $seconds ثانية ثم حاول مرة أخرى.';

  static const pinConfirm = 'تأكيد الرقم السري';

  static const pinMismatch = 'الرقمان غير متطابقين.';

  static const pinWrong = 'الرقم السري غير صحيح.';

  static const enterPin = 'أدخل الرقم السري لفتح مداد';

  static const autoLockLabel = 'القفل التلقائي بعد مغادرة التطبيق';

  static const autoLockImmediate = 'فورًا';

  static String autoLockMinutes(int m) => 'بعد $m دقيقة';

  static const notificationsGlobal = 'تفعيل التذكيرات';

  static const notifData = 'تنبيهات البيانات والنسخ الاحتياطي';

  static const notifTime = 'الوقت';

  static const notifPause = 'إيقاف مؤقت لكل التذكيرات';

  static const notifPrivateContent = 'إظهار محتوى خاص في الإشعار';

  static const notifHint =
      'التذكيرات اختيارية ومغلقة افتراضيًا، ولا تحمل محتوى خاصًا على شاشة القفل إلا إن فعّلت ذلك.';

  static const notifDataBody = 'تذكير لطيف بأخذ نسخة احتياطية من مداد.';
}
