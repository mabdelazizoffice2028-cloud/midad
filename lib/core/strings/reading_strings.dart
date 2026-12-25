/// reading presentation strings (PRD Phase 1). Exact copy preserved.
class AppStringsReading {
  AppStringsReading._();

  static const readingLog = 'سجل القراءة';

  static const readingNotStarted = 'لم أبدأ';

  static const readingNow = 'أقرأ الآن';

  static const readingFinished = 'مكتملة';

  static const newSession = 'جلسة قراءة';

  static const newSessionTitle = 'جلسة قراءة جديدة';

  static const mySessions = 'جلساتي';

  static const sessionsEmpty =
      'لا جلسات بعد.\nسجّل أول جلسة قراءة ولو عشر دقائق.';

  static const totalReading = 'مجموع قراءتك';

  static const thisSession = 'هذه الجلسة';

  static const sessionNoteHint = 'أين توقفت؟ ما الذي أعجبك؟';

  static const saveSession = 'حفظ الجلسة';

  static String sessionLine(String date, int minutes, int pages) =>
      '$date · $minutes دقيقة · $pages صفحة';

  // ---- Quotes ----

  static const sessionsLabel = 'جلسات القراءة';

  static const readingJourney = 'رحلتي مع القراءة';

  static const nextSession = 'جلستي القادمة';

  static const nextSessionHint = 'ماذا ستقرأ أو تكتب؟ ومتى؟';

  static const continueReading = 'أكمل القراءة';

  static const noSessionsYet = 'لا جلسات لهذا الكتاب بعد.';

  static const readingTimer = 'مؤقّت القراءة';

  static const startTimer = 'ابدأ';

  static const pauseTimer = 'إيقاف مؤقت';

  static const resumeTimer = 'تابع';

  static const useTimerMinutes = 'استخدم هذه الدقائق';

  static const editSession = 'تعديل الجلسة';

  static const currentlyReading = 'أنت تقرأ الآن';

  static const nextReadingPlan = 'خطة القراءة القادمة';

  static const viewReading = 'أقرأ الآن';

  static const startSession = 'بدء جلسة قراءة';

  static const finishSession = 'إنهاء الجلسة';

  static const sessionRunning = 'الجلسة جارية';

  static const sessionPaused = 'الجلسة متوقفة مؤقتًا';

  static const salonTopicSessions = 'جلسات الموضوعات';

  static const newSessionSalon = 'جلسة جديدة';

  static const sessionTypeTopic = 'جلسة حول موضوع';

  static const sessionTypeReview = 'مراجعة / تأمل';

  static const readingTextSize = 'حجم خط القراءة';

  static const notifReading = 'تذكير القراءة';

  static const notifReadingBody = 'وقت هادئ مع كتابك بانتظارك متى شئت.';

  static const readingLogSection = 'سجل القراءة ورحلتي';
}
