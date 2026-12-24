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
  static const salon = 'صالون الكتاب';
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
  static const ownershipBorrowed = 'مستعار';
  static const ownershipOther = 'أخرى';
  static const readingNotStarted = 'لم أبدأ';
  static const readingNow = 'أقرأ الآن';
  static const readingFinished = 'مكتملة';
  static const ownershipField = 'الملكية';
  static const readingStatusField = 'حالة القراءة';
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
      'كل بياناتك على هذا الجهاز فقط. لا إنترنت، لا حسابات، لا تتبّع، '
      'والنسخ الاحتياطي التلقائي لأندرويد مغلق؛ لا تخرج نسخة من الجهاز '
      'إلا في ملف تختار مكانه بنفسك.';
  static const libraryInNumbers = 'مكتبتي بالأرقام';
  static const booksLabel = 'الكتب';
  static const sessionsLabel = 'جلسات القراءة';
  static const quotesLabel = 'الاقتباسات';
  static const writingsLabel = 'النصوص والومضات';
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
  static const corruptBackupsTitle = 'نسخ البيانات التالفة المحفوظة';
  static const corruptBackupsHint =
      'يحتفظ مداد بآخر 3 نسخ تالفة بتاريخها لتصديرها وفحصها، '
      'ولا يكتب فوقها بصمت.';
  static const exportCorruptBackup = 'تصدير النسخة التالفة';
  static String corruptBackupLabel(String date, int bytes) =>
      'نسخة تالفة · $date · $bytes بايت';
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

  // ---- BRD additions ----
  static const desk = 'على طاولتي';
  static const writingDesk = 'دفتر الكتابة';
  static const searchAction = 'بحث';
  static const settingsAction = 'الإعدادات';
  static const goodMorning = 'صباح الخير';
  static const goodAfternoon = 'طاب يومك';
  static const goodEvening = 'مساء الخير';
  static const goodNight = 'ليلة هادئة';
  static const literaryLine = 'رحلة جديدة مع الكتب والكلمات';
  static const currentlyReading = 'أنت تقرأ الآن';
  static const quoteOfDay = 'اقتباس اليوم';
  static const browseQuotes = 'تصفّح اقتباساتي';
  static const noQuotesForDay =
      'لا اقتباسات محفوظة بعد؛ أول اقتباس تحفظه سيظهر هنا.';
  static const statFinished = 'كتب مكتملة';
  static const statPages = 'صفحة مقروءة';
  static const statTime = 'وقت القراءة';
  static const quickIdea = 'فكرة عابرة';
  static const quickIdeaHint = 'اكتب الفكرة قبل أن تطير…';
  static const ideaSaved = 'حُفظت الفكرة';
  static const recentWriting = 'أحدث كتاباتي';
  static const continueWriting = 'متابعة الكتابة';
  static const nextReadingPlan = 'خطة القراءة القادمة';
  static const addPlan = 'أضف خطة قراءة';
  static const editPlan = 'تعديل الخطة';
  static const planBook = 'الكتاب';
  static const planPageTarget = 'هدف الصفحات (اختياري)';
  static const planWhen = 'الموعد (اختياري)';
  static const noPlan = 'لا خطة بعد، ولا ضغط؛ أضف واحدة متى شئت.';
  static const viewAll = 'الكل';
  static const viewReading = 'أقرأ الآن';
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
  static const savedQuotes = 'الاقتباسات المحفوظة';
  static const addNote = 'ملاحظة جديدة';
  static const editNote = 'تعديل الملاحظة';
  static const noteTextField = 'نص الملاحظة *';
  static const noNotesYet = 'لا ملاحظات شخصية على هذا الكتاب بعد.';
  static const finalImpression = 'انطباعي الأخير';
  static const moreInfo = 'معلومات إضافية';
  static const startSession = 'بدء جلسة قراءة';
  static const finishSession = 'إنهاء الجلسة';
  static const sessionRunning = 'الجلسة جارية';
  static const sessionPaused = 'الجلسة متوقفة مؤقتًا';
  static const updateProgress = 'تحديث التقدّم';
  static const journeyTitle = 'رحلتي مع القراءة';
  static const journeyNote = 'أرقام من سجلاتك الفعلية، دون نقاط أو منافسة.';
  static const deleteBookTitle = 'حذف الكتاب؟';
  static String deleteBookSummary(int q, int n, int s) =>
      'مرتبط بهذا الكتاب: $q اقتباس، $n ملاحظة، $s جلسة قراءة.';
  static const deleteBookOnly = 'احذف الكتاب فقط واحتفظ بالمرتبط';
  static const deleteBookAndRelated = 'احذف الكتاب والمرتبط (للمحذوفات مؤقتًا)';
  static const movedToTrash = 'نُقل إلى المحذوفات مؤقتًا';
  static const recentlyDeleted = 'المحذوفات مؤقتًا';
  static const trashEmpty = 'لا عناصر محذوفة مؤقتًا.';
  static const trashNote = 'تُحفظ العناصر ٣٠ يومًا ثم تُحذف تلقائيًا.';
  static const restoreItem = 'استعادة';
  static const restoreAll = 'استعادة الكل';
  static const deleteForever = 'حذف نهائي';
  static const deleteForeverConfirm = 'سيُحذف نهائيًا ولا يمكن التراجع.';
  static String daysLeftInTrash(int d) => 'يتبقى $d يوم';
  static const newWriting = 'كتابة جديدة';
  static const quickIdeas = 'أفكار عابرة';
  static const editorSaving = 'جارٍ الحفظ…';
  static const editorSaved = 'تم الحفظ';
  static const editorSaveFailed = 'فشل الحفظ — نصك ما زال هنا، حاول مجددًا';
  static const retrySave = 'إعادة الحفظ';
  static const preview = 'معاينة';
  static const editMode = 'تحرير';
  static const fmtHeading = 'عنوان';
  static const fmtBold = 'عريض';
  static const fmtItalic = 'مائل';
  static const fmtBullets = 'قائمة نقطية';
  static const fmtNumbered = 'قائمة مرقمة';
  static const convertIdea = 'حوّلها إلى كتابة';
  static const linkIdea = 'اربطها بكتابة موجودة';
  static const ideaKept = 'بقيت الفكرة الأصلية محفوظة كما هي.';
  static const exportSelected = 'تصدير المحدد';
  static const selectForExport = 'تحديد للتصدير';
  static const sortModified = 'آخر تعديل';
  static const sortCreated = 'تاريخ الإنشاء';
  static const salonBookSessions = 'جلسات الكتب';
  static const salonTopicSessions = 'جلسات الموضوعات';
  static const salonReviews = 'مراجعات وتأملات';
  static const newSessionSalon = 'جلسة جديدة';
  static const sessionTypeBook = 'جلسة حول كتاب';
  static const sessionTypeTopic = 'جلسة حول موضوع';
  static const sessionTypeReview = 'مراجعة / تأمل';
  static const salonQuestion = 'سؤال النقاش / المحور';
  static const salonKeyIdeas = 'الأفكار الأساسية';
  static const salonExternalBook = 'كتاب غير مسجل (عنوان حر)';
  static const linkBooks = 'ربط كتب';
  static const linkQuotes = 'ربط اقتباسات';
  static const linkWritings = 'ربط كتابات';
  static const linkedItems = 'المرتبط بهذه الجلسة';
  static const salonPrivate = 'خاص — لا يُنشر شيء تلقائيًا';
  static const searchTitle = 'البحث الشامل';
  static const searchHint = 'ابحث في كتبك واقتباساتك وكتاباتك…';
  static const filterAll = 'الكل';
  static const filterBooks = 'كتب';
  static const filterQuotes = 'اقتباسات';
  static const filterWriting = 'كتابة';
  static const filterIdeas = 'أفكار';
  static const filterSalon = 'صالون';
  static const filterNotes = 'ملاحظات';
  static const searchEmptyHint = 'اكتب كلمة للبحث في كل مداد، على جهازك فقط.';
  static const resultUnavailable = 'هذا العنصر لم يعد متاحًا.';
  static const settingsAppearance = 'المظهر والتخصيص';
  static const settingsData = 'إدارة البيانات';
  static const settingsReadingWriting = 'تفضيلات القراءة والكتابة';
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
  static const generalTextSize = 'حجم خط الواجهة';
  static const readingTextSize = 'حجم خط القراءة';
  static const writingTextSize = 'حجم خط الكتابة';
  static const soundsLabel = 'أصوات الواجهة الخفيفة';
  static const soundsHint =
      'نقرات هادئة عند التنقل والأزرار فقط، أبدًا أثناء القراءة أو الكتابة.';
  static const hapticsLabel = 'الاهتزاز الخفيف';
  static const reducedMotionLabel = 'تقليل الحركة';
  static const cardPresentation = 'عرض الكتب الافتراضي';
  static const autosaveIndicator = 'إظهار حالة الحفظ التلقائي';
  static const encryptedBackup = 'نسخة احتياطية مشفرة بكلمة مرور';
  static const backupPassword = 'كلمة مرور النسخة';
  static const backupPasswordWarn =
      'إن نسيت كلمة المرور فلن يمكن استعادة النسخة المشفرة.';
  static const copyEncryptedBackup = 'حفظ النسخة المشفرة في ملف';
  static const restoreEncrypted = 'استعادة نسخة مشفرة';
  static const wrongPassword = 'كلمة المرور غير صحيحة أو النسخة تالفة.';
  static const exportQuotesMd = 'تصدير الاقتباسات Markdown';
  static const exportQuotesTxt = 'تصدير الاقتباسات TXT';
  static const exportWritingMd = 'تصدير الكتابات Markdown';
  static const exportWritingTxt = 'تصدير الكتابات TXT';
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
  static const notifReading = 'تذكير القراءة';
  static const notifWriting = 'تذكير الكتابة';
  static const notifQuote = 'اقتباس اليوم';
  static const notifData = 'تنبيهات البيانات والنسخ الاحتياطي';
  static const notifTime = 'الوقت';
  static const notifPause = 'إيقاف مؤقت لكل التذكيرات';
  static const notifPrivateContent = 'إظهار محتوى خاص في الإشعار';
  static const notifHint =
      'التذكيرات اختيارية ومغلقة افتراضيًا، ولا تحمل محتوى خاصًا على شاشة القفل إلا إن فعّلت ذلك.';
  static const notifReadingBody = 'وقت هادئ مع كتابك بانتظارك متى شئت.';
  static const notifWritingBody = 'دفترك بانتظارك متى شئت.';
  static const notifQuoteBody = 'اقتباس اليوم جاهز في مداد.';
  static const notifDataBody = 'تذكير لطيف بأخذ نسخة احتياطية من مداد.';
  static const onboardingWelcome = 'أهلًا بك في مِداد';
  static const onboardingPhrase = 'كتب.. كتابات.. أفكار.. رحلة لا تنتهي';
  static const onboardingOffline =
      'يعمل مداد على جهازك دون إنترنت، وبياناتك لك وحدك.';
  static const skip = 'تخطي';
  static const next = 'التالي';
  static const startUsing = 'ابدأ';
  static const onboardingDesk =
      'على طاولتي: كتابك الحالي واقتباس اليوم وأحدث كتاباتك في مكان واحد هادئ.';
  static const onboardingLibrary =
      'مكتبتي: كتبك التي عندك والتي تتمناها، وتقدّم قراءتك وجلساتها واقتباساتها وملاحظاتك.';
  static const onboardingWriting =
      'دفتر الكتابة: مساحة خاصة لكتابتك الطويلة وأفكارك العابرة، تُحفظ تلقائيًا.';
  static const onboardingSalon =
      'صالون الكتاب: جلسات حول الكتب والموضوعات ومراجعاتك وتأملاتك، خاصة بك دائمًا.';
  static const initialPrefs = 'تفضيلات أولية (يمكن تغييرها لاحقًا)';
  static const aboutCredits =
      'الخط: أميري (Amiri) برخصة SIL Open Font License 1.1';
  static const aboutPrivacy =
      'كل بياناتك على هذا الجهاز فقط. لا إنترنت، لا حسابات، لا تتبع، ولا نشر تلقائي أبدًا.';
  static const componentShowcase = 'معرض المكونات (للمطور)';
  static const loading = 'جارٍ التحميل…';
  static const errorRetry = 'حدث خطأ. حاول مجددًا.';
  static const retry = 'إعادة المحاولة';
  static const successDone = 'تم بنجاح';
  static const catalogsTitle = 'فهارس للاكتشاف';
  static const quotesSection = 'اقتباساتي';
  static const readingLogSection = 'سجل القراءة ورحلتي';
  static const addQuote = 'اقتباس جديد';
  static const addBook = 'إضافة كتاب';
  static const favorite = 'المفضلة';
  static const unfavorite = 'إزالة من المفضلة';
  static const openOriginal = 'فتح الأصل';
  static String minutesShort(int m) =>
      m < 60 ? '$m دقيقة' : '${m ~/ 60} ساعة و${m % 60} دقيقة';
}
