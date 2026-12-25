/// common presentation strings (PRD Phase 1). Exact copy preserved.
class AppStringsCommon {
  AppStringsCommon._();

  static const appName = 'مداد';

  static const tagline = 'مكتبة وقراءة وكتابة… في مكان واحد هادئ';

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

  static const quickAccess = 'وصول سريع';

  static const pagesField = 'عدد الصفحات';

  static const currentPageField = 'وصلت لصفحة';

  static const notesField = 'ملاحظات';

  static const notesHint = 'أين اشتريته؟ لمن أعرته؟…';

  static const pageLess = 'صفحة أقل';

  static const pageMore = 'صفحة أكثر';

  static const last7Days = 'آخر ٧ أيام';

  static const pagesReadLabel = 'صفحات مقروءة';

  static const readTitleField = 'عنوان ما قرأته *';

  static const minutesField = 'الدقائق';

  static const pagesReadField = 'الصفحات';

  static const noteField = 'ملاحظة';

  static String minutesCount(int n) => '$n دقيقة';

  static String pagesCount(int n) => '$n صفحة';

  static String dateLabel(String date) => 'التاريخ: $date';

  static const newEntry = 'نص جديد';

  static const editEntry = 'تعديل نص';

  static const entryTitleField = 'عنوان النص';

  static const entryBodyField = 'النص *';

  static const untitledEntry = 'نص بلا عنوان';

  static const writeSomethingFirst = 'اكتب شيئًا أولًا ولو سطرًا';

  static const kindEntry = 'نص';

  static const addToWishlist = 'أضف لقائمة أمنياتي';

  static String famousWork(String work) => 'أشهر أعماله: «$work»';

  static String addedToWishlist(String work) => 'أُضيف «$work» إلى أمنياتك';

  // ---- Ahl al-Sunnah books ----

  static const colField = 'الفن';

  static const colLevel = 'المستوى';

  static const colNote = 'نبذة';

  static const colAction = 'إجراء';

  static const saveDraft = 'حفظ المسودة';

  static const enterTopicTitle = 'اكتب عنوان الموضوع أولًا';

  static const draftCopied = 'نُسخت المسودة';

  // ---- Settings / About ----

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

  static const streakDays = 'أيام متتالية';

  static const thisMonth = 'هذا الشهر';

  static const finishedThisYearLabel = 'أنهيتها هذا العام';

  static const planSaved = 'حُفظت الخطة';

  static const literatureWindow = 'نافذة على الأدب';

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

  static const undo = 'تراجع';

  static const deleted = 'حُذف';

  static const globalSearch = 'بحث في كل مداد…';

  static const searchAll = 'بحث شامل';

  static String estimatedDays(int d) => 'بمعدّلك الحالي: نحو $d يوم للإنهاء';

  static String pagesLeftLabel(int n) => 'تبقّى $n صفحة';

  // ---- Library detail / sorting ----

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

  static const streakLabel = 'سلسلة القراءة';

  static String streakValue(int d) => '$d يوم متتالٍ';

  static const monthMinutes = 'دقائق هذا الشهر';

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

  static const searchAction = 'بحث';

  static const goodMorning = 'صباح الخير';

  static const goodAfternoon = 'طاب يومك';

  static const goodEvening = 'مساء الخير';

  static const goodNight = 'ليلة هادئة';

  static const literaryLine = 'رحلة جديدة مع الكتب والكلمات';

  static const quickIdea = 'فكرة عابرة';

  static const quickIdeaHint = 'اكتب الفكرة قبل أن تطير…';

  static const ideaSaved = 'حُفظت الفكرة';

  static const addPlan = 'أضف خطة قراءة';

  static const editPlan = 'تعديل الخطة';

  static const planPageTarget = 'هدف الصفحات (اختياري)';

  static const planWhen = 'الموعد (اختياري)';

  static const noPlan = 'لا خطة بعد، ولا ضغط؛ أضف واحدة متى شئت.';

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

  static const movedToTrash = 'نُقل إلى المحذوفات مؤقتًا';

  static const recentlyDeleted = 'المحذوفات مؤقتًا';

  static const trashEmpty = 'لا عناصر محذوفة مؤقتًا.';

  static const trashNote = 'تُحفظ العناصر ٣٠ يومًا ثم تُحذف تلقائيًا.';

  static const restoreItem = 'استعادة';

  static const restoreAll = 'استعادة الكل';

  static const deleteForever = 'حذف نهائي';

  static const deleteForeverConfirm = 'سيُحذف نهائيًا ولا يمكن التراجع.';

  static String daysLeftInTrash(int d) => 'يتبقى $d يوم';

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

  static const linkedItems = 'المرتبط بهذه الجلسة';

  static const searchTitle = 'البحث الشامل';

  static const searchHint = 'ابحث في كتبك واقتباساتك وكتاباتك…';

  static const filterAll = 'الكل';

  static const filterIdeas = 'أفكار';

  static const filterNotes = 'ملاحظات';

  static const searchEmptyHint = 'اكتب كلمة للبحث في كل مداد، على جهازك فقط.';

  static const resultUnavailable = 'هذا العنصر لم يعد متاحًا.';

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

  static const onboardingWelcome = 'أهلًا بك في مِداد';

  static const onboardingPhrase = 'كتب.. كتابات.. أفكار.. رحلة لا تنتهي';

  static const onboardingOffline =
      'يعمل مداد على جهازك دون إنترنت، وبياناتك لك وحدك.';

  static const skip = 'تخطي';

  static const next = 'التالي';

  static const startUsing = 'ابدأ';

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

  static const favorite = 'المفضلة';

  static const unfavorite = 'إزالة من المفضلة';

  static const openOriginal = 'فتح الأصل';

  static String minutesShort(int m) =>
      m < 60 ? '$m دقيقة' : '${m ~/ 60} ساعة و${m % 60} دقيقة';
}
