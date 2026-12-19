import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

class QuotesScreen extends StatefulWidget {
  final MidadStore store;
  const QuotesScreen({super.key, required this.store});
  @override
  State<QuotesScreen> createState() => _QuotesState();
}

class _QuotesState extends State<QuotesScreen> {
  String query = '';
  bool favoritesOnly = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final quotes = store.quotes
        .where(
          (q) =>
              (!favoritesOnly || q.favorite) &&
              matchesQuery(query, [q.text, q.author, q.source, q.note]),
        )
        .toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => QuoteFormPage(store: store)),
        ),
        icon: Icon(Icons.add),
        label: Text(AppStrings.newQuote),
      ),
      body: Column(
        children: [
          searchField(
            AppStrings.searchQuotes,
            (v) => setState(() => query = v),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                label: Text(AppStrings.favoriteQuotes),
                selected: favoritesOnly,
                onSelected: (v) => setState(() => favoritesOnly = v),
              ),
            ),
          ),
          Expanded(
            child: quotes.isEmpty
                ? emptyState(
                    store.quotes.isEmpty
                        ? AppStrings.quotesEmpty
                        : AppStrings.noResults,
                    Icons.format_quote_outlined,
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: quotes.length,
                    itemBuilder: (_, i) {
                      final q = quotes[i];
                      final attribution = [
                        if (q.author.isNotEmpty) q.author,
                        if (q.source.isNotEmpty) '«${q.source}»',
                        if (q.page > 0)
                          '${AppStrings.quotePageField} ${q.page}',
                      ].join(' · ');
                      return Card(
                        color: AppColors.sand,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(18, 14, 8, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.format_quote, color: AppColors.gold),
                              SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      q.text,
                                      style: TextStyle(
                                        fontSize: 16,
                                        height: 1.9,
                                      ),
                                    ),
                                    if (attribution.isNotEmpty) ...[
                                      SizedBox(height: 6),
                                      Text(
                                        '— $attribution',
                                        style: TextStyle(color: AppColors.blue),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  q.favorite
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: AppColors.gold,
                                  size: 20,
                                ),
                                onPressed: () => store.toggleQuoteFavorite(q),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (v) async {
                                  if (v == 'copy') {
                                    await Clipboard.setData(
                                      ClipboardData(text: q.text),
                                    );
                                    if (context.mounted) {
                                      snack(context, AppStrings.quoteCopied);
                                    }
                                  } else if (v == 'edit') {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => QuoteFormPage(
                                          store: store,
                                          quote: q,
                                        ),
                                      ),
                                    );
                                  } else if (v == 'delete' &&
                                      await confirmDelete(
                                        context,
                                        AppStrings.thisQuote,
                                      )) {
                                    store.deleteQuote(q.id);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(AppStrings.deleted),
                                          action: SnackBarAction(
                                            label: AppStrings.undo,
                                            onPressed: store.undoDeleteQuote,
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'copy',
                                    child: Text(AppStrings.copy),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text(AppStrings.edit),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(AppStrings.delete),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class QuoteFormPage extends StatefulWidget {
  final MidadStore store;
  final Quote? quote;
  final Book? initialBook;
  const QuoteFormPage({
    super.key,
    required this.store,
    this.quote,
    this.initialBook,
  });
  @override
  State<QuoteFormPage> createState() => _QuoteFormState();
}

class _QuoteFormState extends State<QuoteFormPage> {
  late final text = TextEditingController(text: widget.quote?.text ?? '');
  late final author = TextEditingController(text: widget.quote?.author ?? '');
  late final source = TextEditingController(
    text: widget.quote?.source ?? widget.initialBook?.title ?? '',
  );
  late final page = TextEditingController(
    text: widget.quote == null || widget.quote!.page == 0
        ? ''
        : '${widget.quote!.page}',
  );
  late final note = TextEditingController(text: widget.quote?.note ?? '');

  @override
  void dispose() {
    for (final c in [text, author, source, page, note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.quote == null ? AppStrings.newQuote : AppStrings.editQuote,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          TextField(
            controller: text,
            maxLines: 5,
            decoration: fieldDec(AppStrings.quoteTextField),
          ),
          SizedBox(height: 12),
          TextField(
            controller: author,
            decoration: fieldDec(AppStrings.quoteAuthorField),
          ),
          SizedBox(height: 12),
          TextField(
            controller: source,
            decoration: fieldDec(AppStrings.quoteSourceField),
          ),
          SizedBox(height: 12),
          TextField(
            controller: page,
            keyboardType: TextInputType.number,
            decoration: fieldDec(AppStrings.quotePageField),
          ),
          SizedBox(height: 12),
          TextField(
            controller: note,
            maxLines: 2,
            decoration: fieldDec(AppStrings.quoteNoteField),
          ),
          SizedBox(height: 24),
          FilledButton.icon(
            icon: Icon(Icons.save_outlined),
            label: Text(AppStrings.save),
            onPressed: () {
              if (text.text.trim().isEmpty) {
                snack(context, AppStrings.enterQuoteText);
                return;
              }
              final q = widget.quote ?? Quote(text: '');
              q
                ..text = text.text.trim()
                ..author = author.text.trim()
                ..source = source.text.trim()
                ..bookId = widget.quote?.bookId ?? widget.initialBook?.id
                ..page = parseArabicInt(page.text) ?? 0
                ..note = note.text.trim();
              widget.store.upsertQuote(q);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
