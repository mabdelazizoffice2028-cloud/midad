import '../../data/reliability/content_version.dart';
import '../../data/reliability/diagnostic_event.dart';

/// Arabic copy for the reliability screens (BRD §29.2, §29.4).
///
/// Kept local to this module because it must not edit existing
/// files; at integration time these strings should move into
/// `core/strings/app_strings.dart` with the rest of the app copy.
class ReliabilityStrings {
  ReliabilityStrings._();

  // ---- Version history (§29.2) ----
  static const versionHistoryTitle = 'سجل الإصدارات';
  static const versionHistoryEmpty =
      'لا توجد إصدارات محفوظة لهذا النص بعد.\n'
      'ستظهر هنا نقاط الحفظ السابقة لتتمكن من معاينتها واستعادتها.';
  static const versionPreview = 'معاينة الإصدار';
  static const restoreThisVersion = 'استعادة هذا الإصدار';
  static const restoreConfirmTitle = 'استعادة إصدار سابق؟';
  static const restoreConfirmBody =
      'سيصبح هذا الإصدار هو النص الحالي، وسيُحفظ النص الحالي '
      'تلقائيًا في السجل قبل الاستعادة، فلا يضيع شيء.';
  static const restoreAction = 'استعد';
  static const cancel = 'إلغاء';
  static const clearHistory = 'مسح سجل الإصدارات';
  static const clearHistoryTitle = 'مسح السجل كله؟';
  static const clearHistoryBody =
      'ستُحذف كل الإصدارات السابقة المحفوظة لهذا النص نهائيًا. '
      'النص الحالي نفسه لن يتأثر ولن يُحذف.';
  static const clearAction = 'امسح السجل';
  static const currentVersion = 'النص الحالي';
  static const untitled = 'بلا عنوان';
  static String retentionNote(int maxVersions) =>
      'يُحتفظ بآخر $maxVersions إصدارًا كحد أقصى لكل نص، '
      'وتُحذف الأقدم تلقائيًا حتى لا تكبر مساحة التخزين بلا حد.';
  static String changedLines(int added, int removed) =>
      'مقارنة بالنص الحالي: $added سطرًا مضافًا، $removed سطرًا محذوفًا';
  static const identicalToCurrent = 'مطابق للنص الحالي';

  static String reasonLabel(ContentVersionReason reason) => switch (reason) {
    ContentVersionReason.autosaveCheckpoint => 'حفظ تلقائي',
    ContentVersionReason.manualRestorePoint => 'نقطة استعادة يدوية',
    ContentVersionReason.preRestoreSnapshot => 'قبل الاستعادة',
    ContentVersionReason.restored => 'إصدار مستعاد',
    ContentVersionReason.imported => 'مستورد من نسخة احتياطية',
  };

  // ---- Diagnostics (§29.4) ----
  static const diagnosticsTitle = 'التشخيص واسترداد العمليات';
  static const diagnosticsDisclosure =
      'هذا السجل محلي على جهازك فقط، ولا يُرفع أو يُرسل تلقائيًا أبدًا. '
      'يحتوي على رموز تقنية وأوقات وأعداد فقط، ولا يحتوي على نصوصك '
      'أو ملاحظاتك أو كلمات المرور أو رموز القفل.';
  static const diagnosticsEmpty = 'لا توجد أحداث تشخيص مسجلة بعد.';
  static const exportReport = 'معاينة تقرير التشخيص وتصديره';
  static const exportPreviewTitle = 'معاينة التقرير قبل المشاركة';
  static const exportPreviewNote =
      'هذا هو النص الكامل الذي سيُصدَّر. راجعه أولًا، '
      'ولن يُشارك إلا بضغطك زر التصدير.';
  static const exportAction = 'تصدير';
  static const copyReport = 'نسخ التقرير';
  static const copied = 'نُسخ التقرير';
  static const clearLog = 'مسح سجل التشخيص';
  static const clearLogTitle = 'مسح سجل التشخيص؟';
  static const clearLogBody =
      'ستُحذف أحداث التشخيص المحلية فقط. بياناتك ونصوصك لن تتأثر.';
  static const incompleteOperationsTitle = 'عمليات لم تكتمل';
  static String incompleteOperationsBody(int count) =>
      'توجد $count عملية بدأت ولم تصل إلى نهاية مؤكدة '
      '(مثل نسخ احتياطي أو استيراد انقطع). لم تُعتبر ناجحة، '
      'ويمكن استردادها أو التراجع عنها بأمان.';

  static String severityLabel(DiagnosticSeverity severity) =>
      switch (severity) {
        DiagnosticSeverity.info => 'معلومة',
        DiagnosticSeverity.warning => 'تنبيه',
        DiagnosticSeverity.error => 'خطأ',
      };

  static String operationStateLabel(OperationState state) => switch (state) {
    OperationState.pending => 'بانتظار البدء',
    OperationState.running => 'جارية',
    OperationState.completed => 'اكتملت',
    OperationState.failed => 'فشلت',
    OperationState.cancelled => 'أُلغيت',
    OperationState.recoverableInterruption => 'انقطعت وقابلة للاسترداد',
  };
}
