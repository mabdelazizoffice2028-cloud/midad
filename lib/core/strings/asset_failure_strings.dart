import '../../domain/enums/enums.dart';
import '../utils/byte_format.dart';

/// Exact existing Arabic copy for typed asset failures (PRD Phase 1/5).
String assetRejectionMessage(
  AssetRejectionCode? code, {
  String? extension,
}) => switch (code) {
  AssetRejectionCode.unsupportedExtension =>
    'نوع الملف «.${extension ?? ''}» غير مدعوم. الأنواع المدعومة: صور JPG وPNG وWebP، '
        'وملفات PDF وTXT وDOCX وEPUB.',
  AssetRejectionCode.emptyFile => 'الملف فارغ ولا يمكن إرفاقه.',
  AssetRejectionCode.unknownSignature =>
    'تعذّر التحقق من محتوى الملف؛ يبدو تالفًا أو من نوع غير مدعوم.',
  AssetRejectionCode.signatureMismatch =>
    'محتوى الملف لا يطابق امتداده «.${extension ?? ''}»؛ تم رفضه حفاظًا على سلامة '
        'المكتبة. تأكد من الملف ثم حاول مرة أخرى.',
  AssetRejectionCode.imageRequired => 'اختر صورة من نوع JPG أو PNG أو WebP.',
  null => '',
};

String assetFailureMessage(
  AssetFailureCode code, {
  int? actualBytes,
  int? maxBytes,
  AssetRejectionCode? validationCode,
  String? validationExtension,
}) => switch (code) {
  AssetFailureCode.fileTooLarge =>
    'حجم الملف ${formatAssetBytes(actualBytes ?? 0)} يتجاوز الحد '
        'الأقصى ${formatAssetBytes(maxBytes ?? 0)} لكل ملف. '
        'اختر نسخة أصغر ثم حاول مرة أخرى.',
  AssetFailureCode.fileTooLargeUnknownSize =>
    'حجم الملف يتجاوز الحد الأقصى '
        '${formatAssetBytes(maxBytes ?? 0)} لكل ملف. '
        'اختر نسخة أصغر ثم حاول مرة أخرى.',
  AssetFailureCode.unreadable =>
    'تعذّرت قراءة الملف أو نسخه. تأكد أن الملف ما زال موجودًا '
        'وأن هناك مساحة كافية، ثم حاول مرة أخرى.',
  AssetFailureCode.validation =>
    validationCode == null
        ? ''
        : assetRejectionMessage(validationCode, extension: validationExtension),
  AssetFailureCode.missingManagedFile =>
    'الملف غير موجود في تخزين مداد. استعده من نسخة احتياطية ثم حاول مرة أخرى.',
  AssetFailureCode.checksumMismatch =>
    'الملف المخزّن لا يطابق بصمته المسجلة، فلم يُصدَّر حتى لا تخرج نسخة تالفة. '
        'استعده من نسخة احتياطية ثم حاول مرة أخرى.',
  AssetFailureCode.metadataSaveFailed => 'تعذر حفظ بيانات الملف داخل مداد.',
};
