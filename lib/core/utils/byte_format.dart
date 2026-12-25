// Presentation byte formatting (PRD Phase 1/5). Exact labels preserved.
/// Arabic byte-size label for attachment rows and storage screens.
String formatAssetBytes(int bytes) {
  if (bytes < 1024) return '$bytes بايت';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} كيلوبايت';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} ميجابايت';
  return '${(mb / 1024).toStringAsFixed(2)} جيجابايت';
}
