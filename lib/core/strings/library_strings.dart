/// library presentation strings (PRD Phase 1). Exact copy preserved.
class AppStringsLibrary {
  AppStringsLibrary._();

  static String libraryOf(String owner) => 'مكتبة $owner';

  // ---- Sections / navigation ----

  static const library = 'مكتبتي';

  static const sunnahBooks = 'كتب أهل السنة';

  static const statusOwned = 'عندي';

  static const ownershipBorrowed = 'مستعار';

  static const ownershipOther = 'أخرى';

  static const ownershipField = 'الملكية';

  static const readingStatusField = 'حالة القراءة';

  static const statusWishlist = 'أتمنى اقتناءه';

  static const statusReading = 'أقرأه الآن';

  static const statusFinished = 'أنهيته';

  // ---- Home ----

  static const statBook = 'كتاب';

  static const newBook = 'كتاب جديد';

  static const editBook = 'تعديل كتاب';

  static const searchBooks = 'ابحث بعنوان أو مؤلف…';

  static const libraryEmpty =
      'مكتبتك فارغة بعد.\nاضغط «كتاب جديد» وأضف أول كتاب.';

  static const bookTitleField = 'عنوان الكتاب *';

  static const statusField = 'الحالة';

  static const enterBookTitle = 'اكتب عنوان الكتاب أولًا';

  static String bookProgress(int current, int pages, int percent) =>
      '$current/$pages · $percent٪';

  // ---- Reading log ----

  static const bookFromLibraryField = 'الكتاب (من مكتبتي)';

  static const otherBook = 'كتاب آخر…';

  static const sessionAdvancesBook =
      'ستُضاف الصفحات تلقائيًا إلى تقدّم الكتاب في مكتبتك.';

  static const chooseOrTypeBook = 'اختر كتابًا أو اكتب عنوانه';

  static const inYourLibrary = 'في مكتبتك';

  static const searchSunnahBooks = 'ابحث بعنوان أو مؤلف أو فن…';

  static const colBook = 'الكتاب';

  static const libraryOwner = 'صاحب المكتبة';

  static const libraryInNumbers = 'مكتبتي بالأرقام';

  static const booksLabel = 'الكتب';

  static const latestBooks = 'أحدث كتب المكتبة';

  static const bookSessions = 'جلسات هذا الكتاب';

  static const addSessionForBook = 'جلسة قراءة';

  static const statusDraft = 'مسودة';

  static const statusComplete = 'مكتمل';

  static const salonStatusField = 'الحالة';

  static const planBook = 'الكتاب';

  static const deleteBookTitle = 'حذف الكتاب؟';

  static String deleteBookSummary(int q, int n, int s) =>
      'مرتبط بهذا الكتاب: $q اقتباس، $n ملاحظة، $s جلسة قراءة.';

  static const deleteBookOnly = 'احذف الكتاب فقط واحتفظ بالمرتبط';

  static const deleteBookAndRelated = 'احذف الكتاب والمرتبط (للمحذوفات مؤقتًا)';

  static const salonBookSessions = 'جلسات الكتب';

  static const sessionTypeBook = 'جلسة حول كتاب';

  static const salonExternalBook = 'كتاب غير مسجل (عنوان حر)';

  static const linkBooks = 'ربط كتب';

  static const filterBooks = 'كتب';

  static const onboardingLibrary =
      'مكتبتي: كتبك التي عندك والتي تتمناها، وتقدّم قراءتك وجلساتها واقتباساتها وملاحظاتك.';

  static const addBook = 'إضافة كتاب';
}
