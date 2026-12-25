import 'dart:convert';

/// Shared magic-byte detection (PRD Phase 5). Options preserve the two
/// historical behaviours exactly: asset import requires the full 8-byte
/// PNG signature; EPUB images check the first 4 PNG bytes (with at
/// least 8 bytes present) and also accept GIF/SVG.
bool signatureStartsWith(
  List<int> bytes,
  List<int> signature, [
  int offset = 0,
]) {
  if (bytes.length < offset + signature.length) return false;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[offset + i] != signature[i]) return false;
  }
  return true;
}

String? sniffImageMime(
  List<int> b, {
  required bool strictPngSignature,
  required bool includeGif,
  required bool includeSvg,
}) {
  if (signatureStartsWith(b, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (strictPngSignature) {
    if (signatureStartsWith(b, const [
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
    ])) {
      return 'image/png';
    }
  } else if (b.length >= 8 &&
      signatureStartsWith(b, const [0x89, 0x50, 0x4E, 0x47])) {
    return 'image/png';
  }
  if (includeGif &&
      b.length >= 6 &&
      signatureStartsWith(b, const [0x47, 0x49, 0x46, 0x38])) {
    return 'image/gif';
  }
  if (signatureStartsWith(b, const [0x52, 0x49, 0x46, 0x46]) &&
      signatureStartsWith(b, const [0x57, 0x45, 0x42, 0x50], 8)) {
    return 'image/webp';
  }
  if (includeSvg) {
    final head = utf8
        .decode(b.take(512).toList(), allowMalformed: true)
        .trimLeft();
    if ((head.startsWith('<svg') || head.startsWith('<?xml')) &&
        head.contains('<svg')) {
      return 'image/svg+xml';
    }
  }
  return null;
}

const supportedEpubImageMimes = <String>{
  'image/jpeg',
  'image/png',
  'image/gif',
  'image/webp',
  'image/svg+xml',
};
