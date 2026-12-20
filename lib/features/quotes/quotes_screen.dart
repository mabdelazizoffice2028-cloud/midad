import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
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
  final searchCtl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.quotesSection)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = store.quotes
              .where(
                (q) =>
                    (!favoritesOnly || q.favorite) &&
                    matchesQuery(query, [
                      q.text,
                      q.author,
                      q.source,
                      q.note,
                      ...q.tags,
                    ]),
              )
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              MidadSearchField(
                hint: AppStrings.searchQuotes,
                controller: searchCtl,
                onChanged: (v) => setState(() => query = v),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  FilterChipX(
                    label: AppStrings.favoriteQuotes,
                    selected: favoritesOnly,
                    onTap: () => setState(() => favoritesOnly = !favoritesOnly),
                  ),
                  const Spacer(),
                  MidadPrimaryButton(
                    label: AppStrings.newQuote,
                    icon: Icons.add,
                    height: 44,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuoteFormPage(store: store),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (list.isEmpty)
                EmptyState(
                  message: store.quotes.isEmpty
                      ? AppStrings.quotesEmpty
                      : AppStrings.noResults,
                  icon: Icons.format_quote_outlined,
                )
              else
                for (final q in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Stack(
                      children: [
                        QuoteCard(
                          text: q.text,
                          author: q.author,
                          source: q.source,
                          page: q.page,
                          fontSize: store.prefs.readingTextSize,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  QuoteFormPage(store: store, existing: q),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          top: 4,
                          end: 4,
                          child: PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'copy') {
                                Clipboard.setData(
                                  ClipboardData(
                                    text: '«${q.text}» — ${q.author}',
                                  ),
                                );
                                midadSnack(context, AppStrings.quoteCopied);
                              } else if (v == 'favorite') {
                                store.toggleQuoteFavorite(q);
                              } else if (v == 'delete') {
                                store.deleteQuote(q.id);
                                midadSnack(
                                  context,
                                  AppStrings.movedToTrash,
                                  onUndo: store.undoDeleteQuote,
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'copy',
                                child: Text(AppStrings.copy),
                              ),
                              PopupMenuItem(
                                value: 'favorite',
                                child: Text(
                                  q.favorite
                                      ? AppStrings.unfavorite
                                      : AppStrings.favorite,
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(AppStrings.delete),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class QuoteFormPage extends StatefulWidget {
  final MidadStore store;
  final Quote? existing;
  final Book? book;
  const QuoteFormPage({
    super.key,
    required this.store,
    this.existing,
    this.book,
  });
  @override
  State<QuoteFormPage> createState() => _QuoteFormState();
}

class _QuoteFormState extends State<QuoteFormPage> {
  late final text = TextEditingController(text: widget.existing?.text ?? '');
  late final author = TextEditingController(
    text: widget.existing?.author ?? widget.book?.author ?? '',
  );
  late final source = TextEditingController(
    text: widget.existing?.source ?? widget.book?.title ?? '',
  );
  late final page = TextEditingController(
    text: (widget.existing?.page ?? 0) == 0 ? '' : '${widget.existing!.page}',
  );
  late final note = TextEditingController(text: widget.existing?.note ?? '');
  late final tags = TextEditingController(
    text: widget.existing?.tags.join('، ') ?? '',
  );
  late String? bookId = widget.existing?.bookId ?? widget.book?.id;
  late bool favorite = widget.existing?.favorite ?? false;

  void _save() {
    if (text.text.trim().isEmpty) {
      midadSnack(context, AppStrings.enterQuoteText);
      return;
    }
    widget.store.upsertQuote(
      Quote(
        id: widget.existing?.id,
        text: text.text.trim(),
        author: author.text.trim(),
        source: source.text.trim(),
        bookId: bookId,
        page: parseArabicInt(page.text) ?? 0,
        favorite: favorite,
        note: note.text.trim(),
        tags: tags.text
            .split(RegExp(r'[,،]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        createdAt: widget.existing?.createdAt,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? AppStrings.newQuote : AppStrings.editQuote,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MidadTextField(
            label: AppStrings.quoteTextField,
            controller: text,
            maxLines: 5,
          ),
          MidadTextField(
            label: AppStrings.quoteAuthorField,
            controller: author,
          ),
          MidadTextField(
            label: AppStrings.quoteSourceField,
            controller: source,
          ),
          DropdownButtonFormField<String?>(
            initialValue: bookId,
            decoration: InputDecoration(labelText: AppStrings.quoteBookField),
            items: [
              const DropdownMenuItem(value: null, child: Text('—')),
              for (final b in widget.store.books)
                DropdownMenuItem(value: b.id, child: Text(b.title)),
            ],
            onChanged: (v) => setState(() => bookId = v),
          ),
          const SizedBox(height: 12),
          MidadTextField(
            label: AppStrings.quotePageField,
            controller: page,
            keyboardType: TextInputType.number,
          ),
          MidadTextField(
            label: AppStrings.quoteNoteField,
            controller: note,
            maxLines: 2,
          ),
          MidadTextField(label: AppStrings.tagsField, controller: tags),
          SwitchListTile(
            title: Text(AppStrings.favorite),
            value: favorite,
            onChanged: (v) => setState(() => favorite = v),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: MidadPrimaryButton(
              label: AppStrings.save,
              height: 52,
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}
