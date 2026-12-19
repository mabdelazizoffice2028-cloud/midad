import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';
import '../quotes/quotes_screen.dart';
import '../reading/reading_screen.dart';

class BookCard extends StatelessWidget {
  final MidadStore store;
  final Book book;
  const BookCard({super.key, required this.store, required this.book});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookDetailPage(store: store, book: book),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book, color: AppColors.blue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        if (book.author.isNotEmpty)
                          Text(
                            book.author,
                            style: TextStyle(color: AppColors.muted),
                          ),
                        if (book.category.isNotEmpty || book.rating > 0)
                          Text(
                            [
                              if (book.category.isNotEmpty) book.category,
                              if (book.rating > 0)
                                '★ ${book.rating.toStringAsFixed(book.rating % 1 == 0 ? 0 : 1)}',
                              book.format == 'digital'
                                  ? AppStrings.formatDigital
                                  : AppStrings.formatPaper,
                            ].join(' · '),
                            style: TextStyle(
                              color: AppColors.gold,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Chip(
                    label: Text(
                      book.status.label,
                      style: TextStyle(fontSize: 12),
                    ),
                    backgroundColor: AppColors.beige,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: book.favorite
                        ? AppStrings.unfavoriteAction
                        : AppStrings.favoriteAction,
                    icon: Icon(
                      book.favorite ? Icons.favorite : Icons.favorite_border,
                      color: AppColors.gold,
                      size: 20,
                    ),
                    onPressed: () => store.toggleFavorite(book),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                BookFormPage(store: store, book: book),
                          ),
                        );
                      } else if (v == 'delete' &&
                          await confirmDelete(context, '«${book.title}»')) {
                        store.deleteBook(book.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.deleted),
                              action: SnackBarAction(
                                label: AppStrings.undo,
                                onPressed: store.undoDeleteBook,
                              ),
                            ),
                          );
                        }
                      }
                    },
                    itemBuilder: (_) => [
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
              if (book.pages > 0) ...[
                SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: book.progress,
                          minHeight: 8,
                          backgroundColor: AppColors.beige,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      AppStrings.bookProgress(
                        book.currentPage,
                        book.pages,
                        book.progressPercent,
                      ),
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    IconButton(
                      tooltip: AppStrings.pageLess,
                      icon: Icon(Icons.remove_circle_outline, size: 20),
                      onPressed: () => store.bumpPage(book, -1),
                    ),
                    IconButton(
                      tooltip: AppStrings.pageMore,
                      icon: Icon(
                        Icons.add_circle_outline,
                        size: 20,
                        color: AppColors.blue,
                      ),
                      onPressed: () => store.bumpPage(book, 1),
                    ),
                  ],
                ),
              ],
              if (book.status == BookStatus.reading &&
                  store.estimatedDaysLeft(book) != null)
                Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    '${AppStrings.pagesLeftLabel(book.pagesLeft)} · ${AppStrings.estimatedDays(store.estimatedDaysLeft(book)!)}',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ),
              if (book.notes.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    book.notes,
                    style: TextStyle(color: AppColors.muted, height: 1.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class LibraryScreen extends StatefulWidget {
  final MidadStore store;
  const LibraryScreen({super.key, required this.store});
  @override
  State<LibraryScreen> createState() => _LibraryState();
}

class _LibraryState extends State<LibraryScreen> {
  String query = '';
  BookStatus? filter;
  String sort = 'recent';
  bool grid = false;
  bool favoritesOnly = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final books =
        store.books
            .where(
              (b) =>
                  (filter == null || b.status == filter) &&
                  (!favoritesOnly || b.favorite) &&
                  matchesQuery(query, [
                    b.title,
                    b.author,
                    b.notes,
                    b.category,
                    b.isbn,
                    b.publisher,
                  ]),
            )
            .toList()
          ..sort(
            (a, b) => switch (sort) {
              'title' => a.title.compareTo(b.title),
              'author' => a.author.compareTo(b.author),
              'progress' => b.progress.compareTo(a.progress),
              'rating' => b.rating.compareTo(a.rating),
              _ => b.addedAt.compareTo(a.addedAt),
            },
          );
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => BookFormPage(store: store)),
        ),
        icon: Icon(Icons.add),
        label: Text(AppStrings.newBook),
      ),
      body: Column(
        children: [
          searchField(AppStrings.searchBooks, (v) => setState(() => query = v)),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(AppStrings.all),
                  selected: filter == null,
                  onSelected: (_) => setState(() => filter = null),
                ),
                for (final s in BookStatus.values) ...[
                  SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(s.label),
                    selected: filter == s,
                    onSelected: (_) => setState(() => filter = s),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  label: Text(AppStrings.favoritesOnly),
                  selected: favoritesOnly,
                  onSelected: (v) => setState(() => favoritesOnly = v),
                ),
                SizedBox(width: 8),
                DropdownButton<String>(
                  value: sort,
                  underline: SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(
                      value: 'recent',
                      child: Text(AppStrings.sortRecent),
                    ),
                    DropdownMenuItem(
                      value: 'title',
                      child: Text(AppStrings.sortTitle),
                    ),
                    DropdownMenuItem(
                      value: 'author',
                      child: Text(AppStrings.sortAuthor),
                    ),
                    DropdownMenuItem(
                      value: 'progress',
                      child: Text(AppStrings.sortProgress),
                    ),
                    DropdownMenuItem(
                      value: 'rating',
                      child: Text(AppStrings.sortRating),
                    ),
                  ],
                  onChanged: (v) => setState(() => sort = v ?? 'recent'),
                ),
                Spacer(),
                IconButton(
                  tooltip: grid ? AppStrings.listView : AppStrings.gridView,
                  icon: Icon(grid ? Icons.view_list : Icons.grid_view),
                  onPressed: () => setState(() => grid = !grid),
                ),
              ],
            ),
          ),
          Expanded(
            child: books.isEmpty
                ? emptyState(
                    store.books.isEmpty
                        ? AppStrings.libraryEmpty
                        : AppStrings.noResults,
                    Icons.library_books_outlined,
                  )
                : grid
                ? GridView.builder(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 90),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.72,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: books.length,
                    itemBuilder: (_, i) => Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                BookDetailPage(store: store, book: books[i]),
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                books[i].format == 'digital'
                                    ? Icons.tablet_android
                                    : Icons.menu_book,
                                color: AppColors.gold,
                                size: 34,
                              ),
                              SizedBox(height: 10),
                              Text(
                                books[i].title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  height: 1.5,
                                ),
                              ),
                              Text(
                                books[i].author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: AppColors.muted),
                              ),
                              Spacer(),
                              LinearProgressIndicator(
                                value: books[i].progress,
                                backgroundColor: AppColors.beige,
                                color: AppColors.gold,
                              ),
                              SizedBox(height: 6),
                              Text(
                                '${books[i].progressPercent}٪ · ${books[i].status.label}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 90),
                    itemCount: books.length,
                    itemBuilder: (_, i) =>
                        BookCard(store: store, book: books[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class BookFormPage extends StatefulWidget {
  final MidadStore store;
  final Book? book;
  const BookFormPage({super.key, required this.store, this.book});
  @override
  State<BookFormPage> createState() => _BookFormState();
}

class _BookFormState extends State<BookFormPage> {
  late final title = TextEditingController(text: widget.book?.title ?? '');
  late final author = TextEditingController(text: widget.book?.author ?? '');
  late final pages = TextEditingController(text: '${widget.book?.pages ?? ''}');
  late final current = TextEditingController(
    text: '${widget.book?.currentPage ?? ''}',
  );
  late final notes = TextEditingController(text: widget.book?.notes ?? '');
  late final category = TextEditingController(
    text: widget.book?.category ?? '',
  );
  late final isbn = TextEditingController(text: widget.book?.isbn ?? '');
  late final publisher = TextEditingController(
    text: widget.book?.publisher ?? '',
  );
  late final year = TextEditingController(
    text: widget.book == null || widget.book!.year == 0
        ? ''
        : '${widget.book!.year}',
  );
  late BookStatus status = widget.book?.status ?? BookStatus.owned;
  late String format = widget.book?.format ?? 'paper';
  late double rating = widget.book?.rating ?? 0;

  @override
  void dispose() {
    for (final c in [
      title,
      author,
      pages,
      current,
      notes,
      category,
      isbn,
      publisher,
      year,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.book == null ? AppStrings.newBook : AppStrings.editBook,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          TextField(
            controller: title,
            decoration: fieldDec(AppStrings.bookTitleField),
          ),
          SizedBox(height: 12),
          TextField(
            controller: author,
            decoration: fieldDec(AppStrings.authorField),
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: pages,
                  keyboardType: TextInputType.number,
                  decoration: fieldDec(AppStrings.pagesField),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: current,
                  keyboardType: TextInputType.number,
                  decoration: fieldDec(AppStrings.currentPageField),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          TextField(
            controller: category,
            decoration: fieldDec(
              AppStrings.categoryField,
              hint: AppStrings.categoryHint,
            ),
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: publisher,
                  decoration: fieldDec(AppStrings.publisherField),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: year,
                  keyboardType: TextInputType.number,
                  decoration: fieldDec(AppStrings.yearField),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          TextField(
            controller: isbn,
            keyboardType: TextInputType.number,
            decoration: fieldDec(AppStrings.isbnField),
          ),
          SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(AppStrings.formatPaper),
                selected: format == 'paper',
                onSelected: (_) => setState(() => format = 'paper'),
              ),
              ChoiceChip(
                label: Text(AppStrings.formatDigital),
                selected: format == 'digital',
                onSelected: (_) => setState(() => format = 'digital'),
              ),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Text(
                AppStrings.ratingField,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.blue,
                ),
              ),
              SizedBox(width: 8),
              for (var i = 1; i <= 5; i++)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    rating >= i
                        ? Icons.star
                        : rating >= i - 0.5
                        ? Icons.star_half
                        : Icons.star_border,
                    color: AppColors.gold,
                  ),
                  onPressed: () => setState(
                    () => rating = rating == i ? i - 0.5 : i.toDouble(),
                  ),
                ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            AppStrings.statusField,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.blue,
            ),
          ),
          SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final s in BookStatus.values)
                ChoiceChip(
                  label: Text(s.label),
                  selected: status == s,
                  onSelected: (_) => setState(() => status = s),
                ),
            ],
          ),
          SizedBox(height: 16),
          TextField(
            controller: notes,
            maxLines: 3,
            decoration: fieldDec(
              AppStrings.notesField,
              hint: AppStrings.notesHint,
            ),
          ),
          SizedBox(height: 24),
          FilledButton.icon(
            icon: Icon(Icons.save_outlined),
            label: Text(AppStrings.save),
            onPressed: () {
              if (title.text.trim().isEmpty) {
                snack(context, AppStrings.enterBookTitle);
                return;
              }
              final book = widget.book ?? Book(title: '');
              book
                ..title = title.text.trim()
                ..author = author.text.trim()
                ..pages = parseArabicInt(pages.text) ?? 0
                ..currentPage = parseArabicInt(current.text) ?? 0
                ..status = status
                ..notes = notes.text.trim()
                ..category = category.text.trim()
                ..format = format
                ..rating = rating
                ..isbn = isbn.text.trim()
                ..publisher = publisher.text.trim()
                ..year = parseArabicInt(year.text) ?? 0;
              widget.store.upsertBook(book);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

class BookDetailPage extends StatelessWidget {
  final MidadStore store;
  final Book book;
  const BookDetailPage({super.key, required this.store, required this.book});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final sessions = store.sessionsForBook(book.id);
        final quotes = store.quotesForBook(book);
        return Scaffold(
          appBar: AppBar(
            title: Text(book.title),
            actions: [
              IconButton(
                tooltip: AppStrings.edit,
                icon: Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BookFormPage(store: store, book: book),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              BookCard(store: store, book: book),
              if (book.publisher.isNotEmpty ||
                  book.year > 0 ||
                  book.isbn.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline, color: AppColors.blue),
                    title: Text(
                      [
                        if (book.publisher.isNotEmpty) book.publisher,
                        if (book.year > 0) '${book.year}',
                        if (book.isbn.isNotEmpty) 'ISBN ${book.isbn}',
                      ].join(' · '),
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: Icon(Icons.timer_outlined),
                      label: Text(AppStrings.addSessionForBook),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              SessionFormPage(store: store, initialBook: book),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: Icon(Icons.format_quote),
                      label: Text(AppStrings.addQuoteFromBook),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              QuoteFormPage(store: store, initialBook: book),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              sectionTitle(AppStrings.bookSessions, icon: Icons.history_edu),
              if (sessions.isEmpty)
                emptyState(AppStrings.noSessionsYet, Icons.history_edu_outlined)
              else
                ...sessions.map(
                  (s) => Card(
                    child: ListTile(
                      leading: Icon(Icons.auto_stories, color: AppColors.blue),
                      title: Text(
                        AppStrings.sessionLine(
                          fmtDate(s.date),
                          s.minutes,
                          s.pagesRead,
                        ),
                      ),
                      subtitle: s.note.isEmpty ? null : Text(s.note),
                    ),
                  ),
                ),
              sectionTitle(AppStrings.bookQuotes, icon: Icons.format_quote),
              if (quotes.isEmpty)
                emptyState(AppStrings.noQuotesYet, Icons.format_quote_outlined)
              else
                ...quotes.map(
                  (q) => Card(
                    color: AppColors.sand,
                    child: ListTile(
                      title: Text('«${q.text}»', style: TextStyle(height: 1.8)),
                      subtitle: Text(
                        [
                          if (q.page > 0)
                            '${AppStrings.quotePageField} ${q.page}',
                          if (q.note.isNotEmpty) q.note,
                        ].join(' · '),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
