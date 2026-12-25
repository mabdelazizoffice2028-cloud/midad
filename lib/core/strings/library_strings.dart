/// library presentation strings. Exact Arabic copy preserved.
class AppStringsLibrary {
  AppStringsLibrary._();

  static const pagesField = 'عدد الصفحات';

  static const currentPageField = 'وصلت لصفحة';

  static const notesField = 'ملاحظات';

  static const notesHint = 'أين اشتريته؟ لمن أعرته؟…';

  static const pageLess = 'صفحة أقل';

  static const pageMore = 'صفحة أكثر';

  static const addToWishlist = 'أضف لقائمة أمنياتي';

  static String famousWork(String work) => 'أشهر أعماله: «$work»';

  static String addedToWishlist(String work) => 'أُضيف «$work» إلى أمنياتك';

  // ---- Ahl al-Sunnah books ----

  static const sortRecent = 'الأحدث';

  static const sortTitle = 'العنوان';

  static const sortProgress = 'التقدّم';

  static const sortRating = 'التقييم';

  static const favoritesOnly = 'المفضلة';

  static const gridView = 'عرض شبكي';

  static const listView = 'عرض قائمة';

  static const categoryField = 'التصنيف';

  static const categoryHint = 'رواية، فقه، تاريخ…';

  static const formatField = 'الصيغة';

  static const formatPaper = 'ورقي';

  static const formatDigital = 'رقمي';

  static const ratingField = 'تقييمي';

  static const isbnField = 'ISBN';

  static const publisherField = 'الناشر';

  static const yearField = 'سنة النشر';

  static const favoriteAction = 'إضافة للمفضلة';

  static const unfavoriteAction = 'إزالة من المفضلة';

  // ---- Reading timer / stats ----

  static const viewAll = 'الكل';

  static const viewFinished = 'مكتملة';

  static const viewNotStarted = 'لم أبدأ';

  static const viewWishlist = 'قائمة الأمنيات';

  static const sortDateAdded = 'تاريخ الإضافة';

  static const sortLastActivity = 'آخر نشاط';

  static const filterCategory = 'التصنيف';

  static const filterTag = 'الوسم';

  static const clearFilters = 'مسح المرشحات';

  static const tagsField = 'الوسوم (افصل بفاصلة)';

  static const acquisitionDate = 'تاريخ الاقتناء';

  static const coverField = 'لون الغلاف';

  static const formatOther = 'أخرى';

  static const duplicateWarning =
      'يوجد كتاب بنفس العنوان والمؤلف؛ يمكنك الحفظ إن كانت طبعة أو نسخة مختلفة.';

  static const saveAnyway = 'احفظ على أي حال';

  static const currentPageExceeds = 'الصفحة الحالية أكبر من عدد الصفحات.';

  static const personalNotes = 'ملاحظاتي الشخصية';

  static const addNote = 'ملاحظة جديدة';

  static const editNote = 'تعديل الملاحظة';

  static const noteTextField = 'نص الملاحظة *';

  static const noNotesYet = 'لا ملاحظات شخصية على هذا الكتاب بعد.';

  static const finalImpression = 'انطباعي الأخير';

  static const moreInfo = 'معلومات إضافية';

  static const updateProgress = 'تحديث التقدّم';

  static const favorite = 'المفضلة';

  static const unfavorite = 'إزالة من المفضلة';

  static const openOriginal = 'فتح الأصل';

  static String libraryOf(String owner) => 'مكتبة $owner';

  // ---- Sections / navigation ----

  static const library = 'مكتبتي';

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

  static const colBook = 'الكتاب';

  static const libraryInNumbers = 'مكتبتي بالأرقام';

  static const booksLabel = 'الكتب';

  static const latestBooks = 'أحدث كتب المكتبة';

  static const bookSessions = 'جلسات هذا الكتاب';

  static const addSessionForBook = 'جلسة قراءة';

  static const deleteBookTitle = 'حذف الكتاب؟';

  static String deleteBookSummary(int q, int n, int s) =>
      'مرتبط بهذا الكتاب: $q اقتباس، $n ملاحظة، $s جلسة قراءة.';

  static const deleteBookOnly = 'احذف الكتاب فقط واحتفظ بالمرتبط';

  static const deleteBookAndRelated = 'احذف الكتاب والمرتبط (للمحذوفات مؤقتًا)';

  static const addBook = 'إضافة كتاب';
}
