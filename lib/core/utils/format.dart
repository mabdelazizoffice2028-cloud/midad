/// Small formatting / search helpers (no UI, no texts, no colors).
String fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Normalize Arabic for forgiving search: strip diacritics/tatweel and
/// unify letter variants people type interchangeably (إ/أ/آ→ا, ة→ه,
/// ى→ي, ؤ→و, ئ→ي), plus Arabic-Indic digits to Western digits.
String normalizeArabic(String input) {
  var s = input.toLowerCase();
  s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  const map = {
    'إ': 'ا',
    'أ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ة': 'ه',
    'ى': 'ي',
    'ؤ': 'و',
    'ئ': 'ي',
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
  };
  map.forEach((k, v) => s = s.replaceAll(k, v));
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool matchesQuery(String query, Iterable<String> fields) {
  final q = normalizeArabic(query);
  if (q.isEmpty) return true;
  // Every word in the query must appear somewhere across the fields.
  final haystack = fields.map(normalizeArabic).join(' ');
  return q.split(' ').every((word) => haystack.contains(word));
}

/// Parse an integer typed with Western or Arabic-Indic digits.
int? parseArabicInt(String input) {
  final cleaned = normalizeArabic(input).replaceAll(RegExp(r'[^0-9-]'), '');
  if (cleaned.isEmpty || cleaned == '-') return null;
  return int.tryParse(cleaned);
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Word count for the writing editor and the EPUB chapter footer.
/// Markdown markers and punctuation-only tokens are not words; Arabic
/// and Western digits count as words when they stand alone.
int countWords(String text) {
  if (text.trim().isEmpty) return 0;
  final cleaned = text.replaceAll(RegExp(r'[#>*_`~\-]+'), ' ');
  return cleaned
      .split(RegExp(r'\s+'))
      .where((token) => RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(token))
      .length;
}
