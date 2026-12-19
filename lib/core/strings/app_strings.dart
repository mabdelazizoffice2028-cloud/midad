/// Every user-facing text in Midad lives here — and only here.
///
/// Design (colors, layout) lives in `core/theme/`, logic in `data/` and
/// feature widgets in `features/`. To reword the app, edit this file only.
/// The owner's name is configuration, not copy: see `core/config/app_config.dart`.
class AppStrings {
  AppStrings._();

  // ---- App identity ----
  static const appName = 'مداد';
  static const tagline = 'مكتبة وقراءة وكتابة… في مكان واحد هادئ';
  static String greeting(String firstName) => 'أهلًا $firstName 🌿';
  static String libraryOf(String owner) => 'مكتبة $owner';

  // ---- Sections / navigation ----
  static const home = 'الرئيسية';
  static const library = 'مكتبتي';
  static const readingLog = 'سجل القراءة';
  static const quotes = 'الاقتباسات';
  static const writingNotebook = 'دفتر الكتابة';
  static const worldLiterature = 'الأدب العالمي';
  static const sunnahBooks = 'كتب أهل السنة';
  static const salon = 'الصالون';
  static const settings = 'الإعدادات';

  // ---- Common actions ----
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const deleteQuestion = 'حذف؟';
  static const deleteConfirm = 'احذف';
  static const edit = 'تعديل';
  static const copy = 'نسخ';
  static const close = 'إغلاق';
  static const all = 'الكل';
  static const noResults = 'لا نتائج مطابقة لبحثك.';
  static String deleteBody(String what) =>
      'سيُحذف $what نهائيًا من هذا الجهاز.';

  // ---- Book status ----
  static const statusOwned = 'عندي';
  static const statusWishlist = 'أتمنى اقتناءه';
  static const statusReading = 'أقرأه الآن';
  static const statusFinished = 'أنهيته';

  // ---- Home ----
  static const onMyDesk = 'على طاولتي';
  static const quickAccess = 'وصول سريع';
  static const fromYourNotebook = 'من دفترك';
  static const deskEmptyTitle = 'طاولتك خالية الآن';
  static const deskEmptyBody =
      'أضف كتابًا إلى مكتبتك واجعله «أقرأه الآن» ليظهر هنا.';
  static const statBook = 'كتاب';
  static const statMinutesToday = 'دقيقة قراءة اليوم';
  static const statQuote = 'اقتباس';
  static const statWriting = 'نص وومضة';

  // ---- Library ----
  static const newBook = 'كتاب جديد';
  static const editBook = 'تعديل كتاب';
  static const searchBooks = 'ابحث بعنوان أو مؤلف…';
  static const libraryEmpty =
      'مكتبتك فارغة بعد.\nاضغط «كتاب جديد» وأضف أول كتاب.';
  static const bookTitleField = 'عنوان الكتاب *';
  static const authorField = 'المؤلف';
  static const pagesField = 'عدد الصفحات';
  static const currentPageField = 'وصلت لصفحة';
  static const statusField = 'الحالة';
  static const notesField = 'ملاحظات';
  static const notesHint = 'أين اشتريته؟ لمن أعرته؟…';
  static const enterBookTitle = 'اكتب عنوان الكتاب أولًا';
  static const pageLess = 'صفحة أقل';
  static const pageMore = 'صفحة أكثر';
  static String bookProgress(int current, int pages, int percent) =>
      '$current/$pages · $percent٪';

  // ---- Reading log ----
  static const newSession = 'جلسة قراءة';
  static const newSessionTitle = 'جلسة قراءة جديدة';
  static const mySessions = 'جلساتي';
  static const sessionsEmpty =
      'لا جلسات بعد.\nسجّل أول جلسة قراءة ولو عشر دقائق.';
  static const totalReading = 'مجموع قراءتك';
  static const last7Days = 'آخر ٧ أيام';
  static const pagesReadLabel = 'صفحات مقروءة';
  static const thisSession = 'هذه الجلسة';
  static const bookFromLibraryField = 'الكتاب (من مكتبتي)';
  static const otherBook = 'كتاب آخر…';
  static const readTitleField = 'عنوان ما قرأته *';
  static const minutesField = 'الدقائق';
  static const pagesReadField = 'الصفحات';
  static const noteField = 'ملاحظة';
  static const sessionNoteHint = 'أين توقفت؟ ما الذي أعجبك؟';
  static const sessionAdvancesBook =
      'ستُضاف الصفحات تلقائيًا إلى تقدّم الكتاب في مكتبتك.';
  static const saveSession = 'حفظ الجلسة';
  static const chooseOrTypeBook = 'اختر كتابًا أو اكتب عنوانه';
  static String minutesCount(int n) => '$n دقيقة';
  static String pagesCount(int n) => '$n صفحة';
  static String dateLabel(String date) => 'التاريخ: $date';
  static String sessionLine(String date, int minutes, int pages) =>
      '$date · $minutes دقيقة · $pages صفحة';

  // ---- Quotes ----
  static const newQuote = 'اقتباس جديد';
  static const editQuote = 'تعديل اقتباس';
  static const searchQuotes = 'ابحث في الاقتباسات…';
  static const quotesEmpty =
      'لا اقتباسات بعد.\nكل جملة تهزّك تستحق أن تُحفظ هنا.';
  static const quoteTextField = 'نص الاقتباس *';
  static const quoteAuthorField = 'القائل / المؤلف';
  static const quoteSourceField = 'المصدر (الكتاب)';
  static const enterQuoteText = 'اكتب نص الاقتباس أولًا';
  static const quoteCopied = 'نُسخ الاقتباس';
  static const thisQuote = 'هذا الاقتباس';

  // ---- Writing ----
  static const writingsTab = 'الكتابات';
  static const sparksTab = 'ومضات';
  static const newEntry = 'نص جديد';
  static const newSpark = 'ومضة جديدة';
  static const editEntry = 'تعديل نص';
  static const editSpark = 'تعديل ومضة';
  static const searchWritings = 'ابحث في كتاباتك…';
  static const searchSparks = 'ابحث في الومضات…';
  static const writingsEmpty = 'دفترك ينتظر أول نص.';
  static const sparksEmpty = 'الومضة فكرة خاطفة…\nاكتبها قبل أن تطير.';
  static const entryTitleField = 'عنوان النص';
  static const sparkTitleField = 'عنوان الومضة';
  static const entryBodyField = 'النص *';
  static const sparkBodyField = 'الومضة *';
  static const writingHint = 'اكتب كما يأتيك… التحرير لاحقًا';
  static const pinnedLabel = 'مثبّت في الأعلى';
  static const pinAction = 'تثبيت في الأعلى';
  static const unpinAction = 'إلغاء التثبيت';
  static const untitledEntry = 'نص بلا عنوان';
  static const untitledSpark = 'ومضة بلا عنوان';
  static const writeSomethingFirst = 'اكتب شيئًا أولًا ولو سطرًا';
  static const writingCopied = 'نُسخ النص';
  static const kindEntry = 'نص';
  static const kindSpark = 'ومضة';

  /// First pinned writing entry, seeded on first launch.
  static const pinnedWritingTitle = 'نافذة من الكلمات';
  static const pinnedWritingBody =
      'أحيانًا لا أجد في الكتابة سوى نافذة أطلّ منها على قلبي، '
      'فأهدأ حين أكتب، وأفهم ما لا أستطيع قوله. '
      'هكذا تصبح الكلمات ملاذًا، لا ترفًا.';

  // ---- World literature ----
  static const searchAuthors = 'ابحث عن كاتب أو بلد أو عمل…';
  static const addToWishlist = 'أضف لقائمة أمنياتي';
  static const inYourLibrary = 'في مكتبتك';
  static String famousWork(String work) => 'أشهر أعماله: «$work»';
  static String addedToWishlist(String work) => 'أُضيف «$work» إلى أمنياتك';

  // ---- Ahl al-Sunnah books ----
  static const sunnahIntro =
      'جدول منتقى من كتب أهل السنة والجماعة: من السلف إلى المعاصرين، في العقيدة والحديث والتفسير والفقه والتزكية.';
  static const searchSunnahBooks = 'ابحث بعنوان أو مؤلف أو فن…';
  static const sunnahSalaf = 'السلف والمتقدمون';
  static const sunnahClassical = 'المتأخرون والمحققون';
  static const sunnahContemporary = 'المعاصرون';
  static const colBook = 'الكتاب';
  static const colAuthor = 'المؤلف';
  static const colField = 'الفن';
  static const colLevel = 'المستوى';
  static const colNote = 'نبذة';
  static const colAction = 'إجراء';
  static String sunnahCount(int n) => '$n كتابًا في الجدول';

  // ---- Salon ----
  static const salonTitle = 'الصالون الأدبي';
  static const salonIntro =
      'هذا ركن التحضير الهادئ للصالون: تُكتب المسودات هنا، '
      'تُراجع على مهل، ولا يُنشر شيء تلقائيًا أبدًا. '
      'التطبيق يعمل دون إنترنت، فكل ما تكتبه يبقى على جهازك '
      'حتى تقرر بنفسك مشاركته خارج التطبيق.';
  static const salonNoAutoPublish = 'لا نشر تلقائي';
  static const salonOffline = 'يعمل دون إنترنت';
  static const salonReviewFirst = 'مراجعة قبل أي مشاركة';
  static const salonDrafts = 'مسوداتي للصالون';
  static const salonEmpty = 'لا مسودات بعد.\nحضّر موضوع النقاش القادم على مهل.';
  static const newSalonDraft = 'مسودة موضوع';
  static const newSalonDraftTitle = 'مسودة موضوع جديدة';
  static const editSalonDraft = 'تعديل المسودة';
  static const salonTopicField = 'عنوان الموضوع *';
  static const salonPointsField = 'نقاط النقاش';
  static const salonPointsHint = 'أسئلة للضيوف، نص للقراءة، اقتباس للافتتاح…';
  static const salonDraftLocalOnly =
      'تُحفظ المسودة على جهازك فقط، ولا تُنشر تلقائيًا.';
  static const saveDraft = 'حفظ المسودة';
  static const enterTopicTitle = 'اكتب عنوان الموضوع أولًا';
  static const draftCopied = 'نُسخت المسودة';

  // ---- Settings / About ----
  static const libraryOwner = 'صاحب المكتبة';
  static const versionLabel = 'الإصدار';
  static const privacyLabel = 'الخصوصية';
  static const privacyBody =
      'كل بياناتك على هذا الجهاز فقط. لا إنترنت، لا حسابات، لا تتبّع.';
  static const libraryInNumbers = 'مكتبتي بالأرقام';
  static const booksLabel = 'الكتب';
  static const sessionsLabel = 'جلسات القراءة';
  static const quotesLabel = 'الاقتباسات';
  static const writingsLabel = 'النصوص والومضات';
  static const backupSection = 'النسخة الاحتياطية';
  static const copyBackup = 'نسخ نسخة احتياطية (JSON)';
  static const copyBackupHint =
      'انسخها والصقها في ملف أو رسالة لحفظها خارج الجهاز';
  static const viewBackup = 'عرض النسخة الاحتياطية';
  static const backupCopied = 'نُسخت النسخة الاحتياطية';
  static const restoreBackup = 'استعادة من نسخة احتياطية';
  static const restoreBackupHint = 'الصق نص JSON؛ سيحلّ محلّ البيانات الحالية';
  static const restoreBackupTitle = 'استعادة نسخة احتياطية';
  static const restoreAction = 'استعد';
  static const restoreDone = 'استُعيدت النسخة الاحتياطية';
  static const restoreInvalid = 'النص الملصق ليس نسخة صالحة';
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
  static const readingJourney = 'رحلتي مع القراءة';
  static const streakDays = 'أيام متتالية';
  static const todayGoal = 'هدف اليوم';
  static const thisMonth = 'هذا الشهر';
  static const finishedThisYearLabel = 'أنهيتها هذا العام';
  static const lastWriting = 'آخر ما كتبت';
  static const quoteToKeep = 'اقتباس أحتفظ به';
  static const quickSpark = 'فكرة لا أريد نسيانها';
  static const quickSparkHint = 'اكتب الفكرة… واحفظها ومضة';
  static const sparkSaved = 'حُفظت الومضة';
  static const nextSession = 'جلستي القادمة';
  static const nextSessionHint = 'ماذا ستقرأ أو تكتب؟ ومتى؟';
  static const planSaved = 'حُفظت الخطة';
  static const literatureWindow = 'نافذة على الأدب';
  static const latestBooks = 'أحدث كتب المكتبة';
  static const continueReading = 'أكمل القراءة';
  static const loadWarning =
      'تعذّرت قراءة البيانات المحفوظة، فبدأ التطبيق من جديد. '
      'النسخة القديمة محفوظة جانبًا ولم تُمسح.';
  static const saveFailedWarning =
      'تنبيه: تعذّر الحفظ على الجهاز. خذ نسخة احتياطية من الإعدادات.';
  static const undo = 'تراجع';
  static const deleted = 'حُذف';
  static const globalSearch = 'بحث في كل مداد…';
  static const searchAll = 'بحث شامل';
  static String estimatedDays(int d) => 'بمعدّلك الحالي: نحو $d يوم للإنهاء';
  static String pagesLeftLabel(int n) => 'تبقّى $n صفحة';

  // ---- Library detail / sorting ----
  static const sortRecent = 'الأحدث';
  static const sortTitle = 'العنوان';
  static const sortAuthor = 'المؤلف';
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
  static const bookSessions = 'جلسات هذا الكتاب';
  static const bookQuotes = 'اقتباسات منه';
  static const addSessionForBook = 'جلسة قراءة';
  static const addQuoteFromBook = 'اقتباس منه';
  static const noSessionsYet = 'لا جلسات لهذا الكتاب بعد.';
  static const noQuotesYet = 'لا اقتباسات من هذا الكتاب بعد.';
  static const favoriteAction = 'إضافة للمفضلة';
  static const unfavoriteAction = 'إزالة من المفضلة';

  // ---- Reading timer / stats ----
  static const readingTimer = 'مؤقّت القراءة';
  static const startTimer = 'ابدأ';
  static const pauseTimer = 'إيقاف مؤقت';
  static const resumeTimer = 'تابع';
  static const useTimerMinutes = 'استخدم هذه الدقائق';
  static const editSession = 'تعديل الجلسة';
  static const streakLabel = 'سلسلة القراءة';
  static String streakValue(int d) => '$d يوم متتالٍ';
  static const monthMinutes = 'دقائق هذا الشهر';
  static const dailyGoalLabel = 'الهدف اليومي (دقيقة)';
  static const yearlyGoalLabel = 'هدف العام (كتاب)';

  // ---- Quotes extra ----
  static const quotePageField = 'رقم الصفحة';
  static const quoteNoteField = 'ملاحظتي عليه';
  static const quoteBookField = 'الكتاب (من مكتبتي)';
  static const favoriteQuotes = 'المفضلة فقط';

  // ---- Writing extra ----
  static const writingCategoryField = 'التصنيف';
  static const writingCategoryHint = 'خواطر، مقال، قصة، مشروع…';
  static const writingStatusField = 'الحالة';
  static const statusDraft = 'مسودة';
  static const statusComplete = 'مكتمل';
  static const convertToEntry = 'حوّلها إلى نص';
  static const convertedToEntry = 'أصبحت نصًا في دفتر الكتابة';
  static String wordCountLabel(int n) => '$n كلمة';
  static const autosaved = 'يُحفظ تلقائيًا أثناء الكتابة';

  // ---- World / sunnah filters ----
  static const discoveryOfDay = 'كاتب يستحق الاكتشاف اليوم';
  static const filterEra = 'العصر';
  static const filterField = 'الفن';
  static const filterLevel = 'المستوى';

  // ---- Salon extra ----
  static const salonStatusField = 'الحالة';
  static const salonPreparing = 'قيد التحضير';
  static const salonReady = 'جاهز';
  static const salonHeld = 'عُقد';
  static const salonArchived = 'مؤرشف';
  static const salonSummaryField = 'خلاصة اللقاء';
  static const salonTemplate =
      'النص المختار:\n\nمحاور النقاش:\n- الفكرة:\n- اللغة:\n- الصور:\n- الأسلوب:\n\nأسئلة للضيوف:\n- \n\nسؤال مفتوح للقاء التالي:\n';

  // ---- Settings extra ----
  static const appearance = 'المظهر';
  static const themeLight = 'فاتح';
  static const themeSepia = 'ورقي دافئ';
  static const themeDark = 'ليلي';
  static const fontSizeLabel = 'حجم الخط';
  static const goalsSection = 'أهداف القراءة';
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
}
