import '../../core/utils/format.dart';

/// One searchable record (BRD §29.7): a book, a writing entry, a
/// book note, a quotation, a salon record, an attachment, etc.
/// [title]/[body]/[author] keep the user's original spelling; the
/// index normalizes copies for matching and never rewrites the
/// stored text.
class SearchDocument {
  final String id;

  /// Record family, e.g. `books`, `writing`, `notes`, `quotes`,
  /// `salon`, `attachments`.
  final String kind;
  final String title;
  final String body;
  final String author;
  final DateTime? updatedAt;

  /// Permanently deleted records are never indexed or returned;
  /// Recently Deleted visibility is the caller's filter (§29.7).
  final bool isDeleted;

  /// Private records are excluded unless the caller explicitly
  /// searches with private access unlocked (§29.7).
  final bool isPrivate;

  const SearchDocument({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.author = '',
    this.updatedAt,
    this.isDeleted = false,
    this.isPrivate = false,
  });
}

/// One ranked search result. [document] is the original record,
/// untouched; [matchedFields] says where the query matched
/// (`title`, `author`, `body`).
class ArabicSearchHit {
  final SearchDocument document;
  final int score;
  final Set<String> matchedFields;

  const ArabicSearchHit({
    required this.document,
    required this.score,
    required this.matchedFields,
  });
}

/// Offline Arabic-aware search index (BRD §29.7, SEARCH-001/002).
///
/// Normalization reuses the app's existing [normalizeArabic]:
/// diacritics and tatweel are stripped, alef forms (أ إ آ ٱ) unify
/// to ا, ة→ه, ى→ي, ؤ→و, ئ→ي, and Arabic-Indic digits become
/// Western digits — for matching only, never for stored text.
///
/// The index is incremental: [upsert] and [remove] touch one record
/// at a time (create/edit/delete/restore/import), and [rebuild]
/// reconstructs everything from canonical records if the index is
/// ever stale or corrupt. A failed index update cannot corrupt the
/// underlying records because the index holds only derived copies.
class ArabicSearchIndex {
  final Map<String, SearchDocument> _docs = {};
  final Map<String, _Normalized> _normalized = {};

  /// Inverted index: normalized term -> document IDs containing it.
  final Map<String, Set<String>> _terms = {};

  int get size => _docs.length;
  bool get isEmpty => _docs.isEmpty;

  /// Normalizes text for matching (see class docs). Exposed so
  /// callers and tests share exactly one normalization rule.
  static String normalize(String input) => normalizeArabic(input);

  static List<String> _tokens(String normalized) =>
      normalized.split(' ').where((t) => t.isNotEmpty).toList();

  /// Adds or replaces one document. Deleted documents are removed
  /// from the index instead of being stored.
  void upsert(SearchDocument doc) {
    remove(doc.id);
    if (doc.isDeleted) return;
    final n = _Normalized(
      title: normalize(doc.title),
      author: normalize(doc.author),
      body: normalize(doc.body),
    );
    _docs[doc.id] = doc;
    _normalized[doc.id] = n;
    for (final term in n.allTerms) {
      _terms.putIfAbsent(term, () => {}).add(doc.id);
    }
  }

  void remove(String id) {
    final n = _normalized.remove(id);
    _docs.remove(id);
    if (n == null) return;
    for (final term in n.allTerms) {
      final ids = _terms[term];
      if (ids == null) continue;
      ids.remove(id);
      if (ids.isEmpty) _terms.remove(term);
    }
  }

  /// Rebuilds from canonical records; duplicate IDs collapse to the
  /// last copy, so rebuilding never duplicates results (§29.7).
  void rebuild(Iterable<SearchDocument> documents) {
    _docs.clear();
    _normalized.clear();
    _terms.clear();
    for (final doc in documents) {
      upsert(doc);
    }
  }

  void clear() => rebuild(const []);

  /// Ranked search. Every query term must match somewhere in the
  /// document (AND semantics). Ranking, strongest first: exact
  /// title phrase, title terms, author terms, body phrase, body
  /// terms; partial-word (substring) matches score below whole-word
  /// matches. Ties break by most recently updated, then title.
  List<ArabicSearchHit> search(
    String query, {
    int limit = 50,
    Set<String>? kinds,
    bool includePrivate = false,
  }) {
    final q = normalize(query);
    if (q.isEmpty || limit <= 0) return const [];
    final queryTerms = _tokens(q);

    // Candidate narrowing through the inverted index for whole-word
    // matches, plus a substring scan so partial words still match.
    final candidates = <String>{};
    for (final term in queryTerms) {
      candidates.addAll(_terms[term] ?? const {});
    }
    for (final entry in _normalized.entries) {
      if (candidates.contains(entry.key)) continue;
      final n = entry.value;
      if (queryTerms.any(
        (t) =>
            n.title.contains(t) || n.author.contains(t) || n.body.contains(t),
      )) {
        candidates.add(entry.key);
      }
    }

    final hits = <ArabicSearchHit>[];
    for (final id in candidates) {
      final doc = _docs[id];
      final n = _normalized[id];
      if (doc == null || n == null) continue;
      if (kinds != null && !kinds.contains(doc.kind)) continue;
      if (doc.isPrivate && !includePrivate) continue;

      var score = 0;
      final matched = <String>{};
      var allTermsMatched = true;
      for (final term in queryTerms) {
        var termScore = 0;
        if (n.titleTerms.contains(term)) {
          termScore += 40;
          matched.add('title');
        } else if (n.title.contains(term)) {
          termScore += 18;
          matched.add('title');
        }
        if (n.authorTerms.contains(term)) {
          termScore += 25;
          matched.add('author');
        } else if (n.author.contains(term)) {
          termScore += 10;
          matched.add('author');
        }
        if (n.bodyTerms.contains(term)) {
          termScore += 12;
          matched.add('body');
        } else if (n.body.contains(term)) {
          termScore += 5;
          matched.add('body');
        }
        if (termScore == 0) {
          allTermsMatched = false;
          break;
        }
        score += termScore;
      }
      if (!allTermsMatched) continue;
      if (queryTerms.length > 1) {
        if (n.title.contains(q)) score += 60;
        if (n.author.contains(q)) score += 30;
        if (n.body.contains(q)) score += 20;
      } else if (n.title == q) {
        score += 60;
      }
      hits.add(
        ArabicSearchHit(document: doc, score: score, matchedFields: matched),
      );
    }

    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final aAt = a.document.updatedAt;
      final bAt = b.document.updatedAt;
      if (aAt != null && bAt != null) {
        final byDate = bAt.compareTo(aAt);
        if (byDate != 0) return byDate;
      } else if (aAt != null) {
        return -1;
      } else if (bAt != null) {
        return 1;
      }
      return a.document.title.compareTo(b.document.title);
    });
    return hits.length <= limit ? hits : hits.sublist(0, limit);
  }
}

class _Normalized {
  final String title;
  final String author;
  final String body;
  late final Set<String> titleTerms = ArabicSearchIndex._tokens(title).toSet();
  late final Set<String> authorTerms = ArabicSearchIndex._tokens(author)
      .toSet();
  late final Set<String> bodyTerms = ArabicSearchIndex._tokens(body).toSet();
  late final Set<String> allTerms = {
    ...titleTerms,
    ...authorTerms,
    ...bodyTerms,
  };

  _Normalized({required this.title, required this.author, required this.body});
}
