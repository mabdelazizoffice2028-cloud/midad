/// settings presentation strings (PRD Phase 1). Exact copy preserved.
class AppStringsSettings {
  AppStringsSettings._();

  static const settings = 'الإعدادات';

  // ---- Common actions ----

  static const pinnedLabel = 'مثبّت في الأعلى';

  static const pinAction = 'تثبيت في الأعلى';

  static const unpinAction = 'إلغاء التثبيت';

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
