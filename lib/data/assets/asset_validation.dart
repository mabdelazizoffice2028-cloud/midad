/// File-type detection and validation for imported assets
/// (BRD §12.3.1, §26.6.2, §26.10).
///
/// Imported documents are untrusted input: the MIME type is decided from
/// the file signature, never from the filename extension alone, and a
/// signature/extension mismatch is rejected with a clear Arabic reason.
/// Supported supplementary types (§12.3.1): JPEG/PNG/WebP images, PDF,
/// plain TXT, DOCX; EPUB is accepted as a primary digital-book file.
library;

import 'managed_asset.dart';

/// A detected, supported file type.
class AssetTypeInfo {
  final String mimeType;
  final AssetKind kind;

  /// Canonical lowercase extension used for the generated internal name.
  final String extension;
  const AssetTypeInfo(this.mimeType, this.kind, this.extension);

  bool get isImage => kind == AssetKind.image;
}

/// Outcome of validating one candidate file.
class AssetValidation {
  final AssetTypeInfo? type;

  /// Arabic, user-facing rejection reason; null when [isValid].
  final String? error;
  const AssetValidation.ok(this.type) : error = null;
  const AssetValidation.rejected(this.error) : type = null;
  bool get isValid => type != null;
}

/// Extensions the pickers may offer (§12.3.1 + EPUB digital books).
const supportedAssetExtensions = <String>[
  'jpg',
  'jpeg',
  'png',
  'webp',
  'pdf',
  'txt',
  'docx',
  'epub',
];

const supportedImageExtensions = <String>['jpg', 'jpeg', 'png', 'webp'];

const _jpeg = AssetTypeInfo('image/jpeg', AssetKind.image, 'jpg');
const _png = AssetTypeInfo('image/png', AssetKind.image, 'png');
const _webp = AssetTypeInfo('image/webp', AssetKind.image, 'webp');
const _pdf = AssetTypeInfo('application/pdf', AssetKind.pdf, 'pdf');
const _txt = AssetTypeInfo('text/plain', AssetKind.text, 'txt');
const _docx = AssetTypeInfo(
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  AssetKind.document,
  'docx',
);
const _epub = AssetTypeInfo('application/epub+zip', AssetKind.epub, 'epub');

const _byExtension = <String, AssetTypeInfo>{
  'jpg': _jpeg,
  'jpeg': _jpeg,
  'png': _png,
  'webp': _webp,
  'pdf': _pdf,
  'txt': _txt,
  'docx': _docx,
  'epub': _epub,
};

String extensionOf(String filename) {
  final dot = filename.lastIndexOf('.');
  return dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
}

bool _startsWith(List<int> bytes, List<int> signature, [int offset = 0]) {
  if (bytes.length < offset + signature.length) return false;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[offset + i] != signature[i]) return false;
  }
  return true;
}

/// Detects the real type from the leading bytes, or null when the
/// signature matches no supported type. ZIP-based formats (DOCX/EPUB)
/// share the `PK\x03\x04` signature and are told apart by extension in
/// [validateAsset]; plain text has no signature and is recognised by the
/// absence of NUL/control bytes in the sampled head.
AssetTypeInfo? detectSignature(List<int> head) {
  if (_startsWith(head, const [0xFF, 0xD8, 0xFF])) return _jpeg;
  if (_startsWith(head, const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ])) {
    return _png;
  }
  if (_startsWith(head, const [0x52, 0x49, 0x46, 0x46]) && // RIFF
      _startsWith(head, const [0x57, 0x45, 0x42, 0x50], 8)) {
    // WEBP
    return _webp;
  }
  if (_startsWith(head, const [0x25, 0x50, 0x44, 0x46, 0x2D])) return _pdf;
  if (_startsWith(head, const [0x50, 0x4B, 0x03, 0x04])) {
    return _docx; // ZIP container; refined by extension in validateAsset.
  }
  if (head.isNotEmpty && _looksLikeText(head)) return _txt;
  return null;
}

bool _looksLikeText(List<int> head) {
  for (final b in head) {
    if (b == 0) return false;
    // Allow tab/newline/carriage-return; reject other C0 controls.
    if (b < 0x09 || (b > 0x0D && b < 0x20)) return false;
  }
  return true;
}

/// Validates [filename] against its leading [head] bytes.
///
/// Rejects unsupported extensions, unknown signatures, and any mismatch
/// between the claimed extension and the detected signature, so a renamed
/// executable or a PDF disguised as an image never enters managed storage.
AssetValidation validateAsset({
  required String filename,
  required List<int> head,
  bool imagesOnly = false,
}) {
  final ext = extensionOf(filename);
  final claimed = _byExtension[ext];
  if (claimed == null) {
    return AssetValidation.rejected(
      'نوع الملف «.$ext» غير مدعوم. الأنواع المدعومة: صور JPG وPNG وWebP، '
      'وملفات PDF وTXT وDOCX وEPUB.',
    );
  }
  if (head.isEmpty) {
    return const AssetValidation.rejected('الملف فارغ ولا يمكن إرفاقه.');
  }
  final detected = detectSignature(head);
  if (detected == null) {
    return const AssetValidation.rejected(
      'تعذّر التحقق من محتوى الملف؛ يبدو تالفًا أو من نوع غير مدعوم.',
    );
  }
  // DOCX and EPUB are both ZIP containers; the extension decides which.
  final isZip = detected.mimeType == _docx.mimeType;
  final resolved = isZip && (ext == 'docx' || ext == 'epub')
      ? claimed
      : detected;
  if (resolved.mimeType != claimed.mimeType) {
    return AssetValidation.rejected(
      'محتوى الملف لا يطابق امتداده «.$ext»؛ تم رفضه حفاظًا على سلامة '
      'المكتبة. تأكد من الملف ثم حاول مرة أخرى.',
    );
  }
  if (imagesOnly && !resolved.isImage) {
    return const AssetValidation.rejected(
      'اختر صورة من نوع JPG أو PNG أو WebP.',
    );
  }
  return AssetValidation.ok(resolved);
}
