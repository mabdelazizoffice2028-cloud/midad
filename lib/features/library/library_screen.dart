import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/strings/model_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/platform/file_picker_adapter.dart';
import '../../data/repositories/midad_store.dart';
import '../quotes/quotes_screen.dart';
import '../reading/reading_screen.dart';
import '../v14/v14_hub.dart';
import '../salon/salon_screen.dart';
import '../sunnah/sunnah_screen.dart';
import '../world/world_screen.dart';

class LibraryScreen extends StatefulWidget {
  final MidadStore store;
  final FilePickerAdapter filePicker;
  const LibraryScreen({
    super.key,
    required this.store,
    this.filePicker = const SystemFilePickerAdapter(),
  });
  @override
  State<LibraryScreen> createState() => _LibraryState();
}

class _LibraryState extends State<LibraryScreen> {
  String view = 'all';
  String query = '';
  String sort = 'added';
  String? category;
  String? tag;
  OwnershipStatus? ownershipFilter;
  ReadingStatus? readingFilter;
  bool favoritesOnly = false;
  final searchCtl = TextEditingController();

  List<Book> get filtered {
    var list = widget.store.books.where((b) {
      final inView = switch (view) {
        'reading' => b.readingStatus == ReadingStatus.reading,
        'finished' => b.readingStatus == ReadingStatus.finished,
        'notStarted' => b.readingStatus == ReadingStatus.notStarted,
        'wishlist' => b.ownership == OwnershipStatus.wishlist,
        _ => true,
      };
      return inView &&
          matchesQuery(query, [b.title, b.author, b.category, ...b.tags]) &&
          (category == null || b.category == category) &&
          (tag == null || b.tags.contains(tag)) &&
          (ownershipFilter == null || b.ownership == ownershipFilter) &&
          (readingFilter == null || b.readingStatus == readingFilter) &&
          (!favoritesOnly || b.favorite);
    }).toList();
    switch (sort) {
      case 'title':
        list.sort((a, b) => a.title.compareTo(b.title));
      case 'author':
        list.sort((a, b) => a.author.compareTo(b.author));
      case 'activity':
        list.sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
      default:
        list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    }
    return list;
  }

  bool get _hasActiveFilters =>
      category != null ||
      tag != null ||
      favoritesOnly ||
      ownershipFilter != null ||
      readingFilter != null;

  void _clearFilters() => setState(() {
    category = null;
    tag = null;
    favoritesOnly = false;
    ownershipFilter = null;
    readingFilter = null;
    view = 'all';
    query = '';
    searchCtl.clear();
  });

  /// Honest result count in natural Arabic: كتاب واحد / كتابان / N كتابًا,
  /// with the library total when a filter is narrowing the list.
  String _resultsLabel(int shown, int total) {
    final noun = switch (shown) {
      0 => 'لا كتب مطابقة',
      1 => 'كتاب واحد',
      2 => 'كتابان',
      _ => '$shown كتابًا',
    };
    return shown == total ? noun : '$noun من $total';
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final grid = store.prefs.libraryGrid;
    final books = filtered;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        body: CustomScrollView(
          key: const PageStorageKey('library'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.list(
                children: [
                  PageHeader(
                    title: AppStrings.library,
                    description:
                        '${store.books.length} ${AppStrings.statBook} · ${store.finishedBooks} ${AppStrings.viewFinished}',
                  ),
                  MidadSearchField(
                    hint: AppStrings.searchBooks,
                    controller: searchCtl,
                    onChanged: (v) => setState(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: MidadPrimaryButton(
                      label: AppStrings.newBook,
                      icon: Icons.add,
                      height: 52,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BookFormPage(store: store),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: MidadSecondaryButton(
                          label: 'استيراد كتاب رقمي',
                          icon: Icons.upload_file_outlined,
                          onPressed: () => V14(
                            store,
                            filePicker: widget.filePicker,
                          ).importDigitalBooks(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: MidadSecondaryButton(
                          label: 'كل المرفقات',
                          icon: Icons.attach_file_outlined,
                          onPressed: () => V14(
                            store,
                            filePicker: widget.filePicker,
                          ).openGallery(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (key, label) in [
                          ('all', AppStrings.viewAll),
                          ('reading', AppStrings.viewReading),
                          ('finished', AppStrings.viewFinished),
                          ('notStarted', AppStrings.viewNotStarted),
                          ('wishlist', AppStrings.viewWishlist),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: FilterChipX(
                              label: label,
                              selected: view == key,
                              onTap: () => setState(() => view = key),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      MidadSecondaryButton(
                        label: AppStrings.filterCategory,
                        icon: Icons.tune_outlined,
                        height: 36,
                        onPressed: _filtersSheet,
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        tooltip: AppStrings.sortRecent,
                        initialValue: sort,
                        onSelected: (v) => setState(() => sort = v),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'added',
                            child: Text(AppStrings.sortDateAdded),
                          ),
                          PopupMenuItem(
                            value: 'activity',
                            child: Text(AppStrings.sortLastActivity),
                          ),
                          PopupMenuItem(
                            value: 'title',
                            child: Text(AppStrings.sortTitle),
                          ),
                          PopupMenuItem(
                            value: 'author',
                            child: Text(AppStrings.sortAuthor),
                          ),
                        ],
                        child: Chip(
                          avatar: const Icon(Icons.sort, size: 18),
                          label: Text(AppStrings.sortRecent),
                        ),
                      ),
                      const Spacer(),
                      MidadIconButton(
                        icon: grid
                            ? Icons.view_list_outlined
                            : Icons.grid_view_outlined,
                        label: grid ? AppStrings.listView : AppStrings.gridView,
                        onPressed: () =>
                            store.updatePrefs((p) => p.libraryGrid = !grid),
                      ),
                    ],
                  ),
                  // Every active filter is visible and removable here —
                  // including ownership/reading, which used to hide inside
                  // the sheet with no trace on the page.
                  if (_hasActiveFilters) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (category != null)
                          TagChip(
                            label: category!,
                            onDeleted: () => setState(() => category = null),
                          ),
                        if (tag != null)
                          TagChip(
                            label: tag!,
                            onDeleted: () => setState(() => tag = null),
                          ),
                        if (ownershipFilter != null)
                          TagChip(
                            label: ownershipFilter!.label,
                            onDeleted: () =>
                                setState(() => ownershipFilter = null),
                          ),
                        if (readingFilter != null)
                          TagChip(
                            label: readingFilter!.label,
                            onDeleted: () =>
                                setState(() => readingFilter = null),
                          ),
                        if (favoritesOnly)
                          TagChip(
                            label: AppStrings.favoritesOnly,
                            onDeleted: () =>
                                setState(() => favoritesOnly = false),
                          ),
                        TextButton(
                          onPressed: _clearFilters,
                          child: Text(AppStrings.clearFilters),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _resultsLabel(books.length, store.books.length),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            if (books.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  message: store.books.isEmpty
                      ? AppStrings.libraryEmpty
                      : AppStrings.noResults,
                  icon: Icons.library_books_outlined,
                  actionLabel: store.books.isEmpty
                      ? AppStrings.newBook
                      : AppStrings.clearFilters,
                  onAction: store.books.isEmpty
                      ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookFormPage(store: store),
                          ),
                        )
                      : _clearFilters,
                ),
              )
            else if (grid)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.sizeOf(context).width >= 600
                        ? 4
                        : 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.62,
                  ),
                  itemCount: books.length,
                  itemBuilder: (_, i) => BookCard(
                    title: books[i].title,
                    author: books[i].author,
                    statusLabel: books[i].readingStatus.label,
                    progress: books[i].progress,
                    coverColor: books[i].coverColor,
                    favorite: books[i].favorite,
                    cover: V14(
                      store,
                      filePicker: widget.filePicker,
                    ).coverWidget(books[i], width: 84),
                    onTap: () => openBook(
                      context,
                      store,
                      books[i],
                      filePicker: widget.filePicker,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: books.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BaseCard(
                      onTap: () => openBook(
                        context,
                        store,
                        books[i],
                        filePicker: widget.filePicker,
                      ),
                      child: Row(
                        children: [
                          V14(
                            store,
                            filePicker: widget.filePicker,
                          ).coverWidget(books[i], width: 56),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  books[i].title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  books[i].author,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    StatusChip(label: books[i].ownership.label),
                                    StatusChip(
                                      label: books[i].readingStatus.label,
                                    ),
                                  ],
                                ),
                                if (books[i].pages > 0) ...[
                                  const SizedBox(height: 6),
                                  MidadProgressBar(
                                    value: books[i].progress,
                                    minHeight: 6,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppStrings.bookProgress(
                                      books[i].currentPage,
                                      books[i].pages,
                                      books[i].progressPercent,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              sliver: SliverList.list(
                children: [
                  const SectionHeader(
                    title: AppStrings.catalogsTitle,
                    icon: Icons.explore_outlined,
                  ),
                  QuickActionCard(
                    label: AppStrings.sunnahBooks,
                    icon: Icons.menu_book_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SunnahScreen(store: store),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  QuickActionCard(
                    label: AppStrings.worldLiterature,
                    icon: Icons.public_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WorldScreen(store: store),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  QuickActionCard(
                    label: AppStrings.quotesSection,
                    icon: Icons.format_quote_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuotesScreen(store: store),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  QuickActionCard(
                    label: AppStrings.readingLogSection,
                    icon: Icons.history_edu_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReadingScreen(store: store),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _filtersSheet() {
    final store = widget.store;
    midadSheet(
      context,
      StatefulBuilder(
        builder: (c, setSheet) {
          Widget group(String title, List<Widget> chips) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CompactHeader(title: title),
              Wrap(spacing: 6, runSpacing: 6, children: chips),
            ],
          );
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                group(AppStrings.filterCategory, [
                  for (final cat in store.allCategories)
                    FilterChipX(
                      label: cat,
                      selected: category == cat,
                      onTap: () => setState(() {
                        category = category == cat ? null : cat;
                        setSheet(() {});
                      }),
                    ),
                ]),
                group(AppStrings.filterTag, [
                  for (final t in store.allTags)
                    TagChip(
                      label: t,
                      selected: tag == t,
                      onTap: () => setState(() {
                        tag = tag == t ? null : t;
                        setSheet(() {});
                      }),
                    ),
                ]),
                group(AppStrings.ownershipField, [
                  for (final o in OwnershipStatus.values)
                    FilterChipX(
                      label: o.label,
                      selected: ownershipFilter == o,
                      onTap: () => setState(() {
                        ownershipFilter = ownershipFilter == o ? null : o;
                        setSheet(() {});
                      }),
                    ),
                ]),
                group(AppStrings.readingStatusField, [
                  for (final r in ReadingStatus.values)
                    FilterChipX(
                      label: r.label,
                      selected: readingFilter == r,
                      onTap: () => setState(() {
                        readingFilter = readingFilter == r ? null : r;
                        setSheet(() {});
                      }),
                    ),
                ]),
                SwitchListTile(
                  title: Text(AppStrings.favoritesOnly),
                  value: favoritesOnly,
                  onChanged: (v) => setState(() {
                    favoritesOnly = v;
                    setSheet(() {});
                  }),
                ),
                const SizedBox(height: 12),
                sheetPrimary(c, AppStrings.close, () => Navigator.pop(c)),
              ],
            ),
          );
        },
      ),
    );
  }
}

void openBook(
  BuildContext context,
  MidadStore store,
  Book book, {
  FilePickerAdapter filePicker = const SystemFilePickerAdapter(),
}) {
  book.lastOpenedAt = DateTime.now();
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          BookDetailPage(store: store, bookId: book.id, filePicker: filePicker),
    ),
  );
}

class BookFormPage extends StatefulWidget {
  final MidadStore store;
  final Book? existing;
  const BookFormPage({super.key, required this.store, this.existing});
  @override
  State<BookFormPage> createState() => _BookFormState();
}

class _BookFormState extends State<BookFormPage> {
  late final title = TextEditingController(text: widget.existing?.title ?? '');
  late final author = TextEditingController(
    text: widget.existing?.author ?? '',
  );
  late final pages = TextEditingController(
    text: (widget.existing?.pages ?? 0) == 0 ? '' : '${widget.existing!.pages}',
  );
  late final current = TextEditingController(
    text: (widget.existing?.currentPage ?? 0) == 0
        ? ''
        : '${widget.existing!.currentPage}',
  );
  late final category = TextEditingController(
    text: widget.existing?.category ?? '',
  );
  late final tags = TextEditingController(
    text: widget.existing?.tags.join('، ') ?? '',
  );
  late final isbn = TextEditingController(text: widget.existing?.isbn ?? '');
  late final publisher = TextEditingController(
    text: widget.existing?.publisher ?? '',
  );
  late final year = TextEditingController(
    text: (widget.existing?.year ?? 0) == 0 ? '' : '${widget.existing!.year}',
  );
  late final notes = TextEditingController(text: widget.existing?.notes ?? '');
  late final translator = TextEditingController(
    text: widget.existing?.translator ?? '',
  );
  late final edition = TextEditingController(
    text: widget.existing?.edition ?? '',
  );
  late final language = TextEditingController(
    text: widget.existing?.language ?? '',
  );
  late final sourceNote = TextEditingController(
    text: widget.existing?.sourceNote ?? '',
  );
  late final description = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final impression = TextEditingController(
    text: widget.existing?.finalImpression ?? '',
  );
  late OwnershipStatus ownership =
      widget.existing?.ownership ?? OwnershipStatus.owned;
  late ReadingStatus reading =
      widget.existing?.readingStatus ?? ReadingStatus.notStarted;
  late String format = widget.existing?.format ?? 'paper';
  late double rating = widget.existing?.rating ?? 0;
  late int coverColor = widget.existing?.coverColor ?? 0;
  DateTime? acquisition;
  String? error;

  @override
  void initState() {
    super.initState();
    acquisition = widget.existing?.acquisitionDate;
  }

  Future<void> _save() async {
    if (title.text.trim().isEmpty) {
      setState(() => error = AppStrings.enterBookTitle);
      return;
    }
    final p = parseArabicInt(pages.text) ?? 0;
    final cur = parseArabicInt(current.text) ?? 0;
    if (p > 0 && cur > p) {
      setState(() => error = AppStrings.currentPageExceeds);
      return;
    }
    final book = widget.existing ?? Book(title: title.text.trim());
    book
      ..title = title.text.trim()
      ..author = author.text.trim()
      ..pages = p
      ..currentPage = cur
      ..ownership = ownership
      ..readingStatus = reading
      ..category = category.text.trim()
      ..tags = tags.text
          .split(RegExp(r'[,،]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList()
      ..format = format
      ..rating = rating
      ..isbn = isbn.text.trim()
      ..publisher = publisher.text.trim()
      ..year = parseArabicInt(year.text) ?? 0
      ..notes = notes.text.trim()
      ..finalImpression = impression.text.trim()
      ..coverColor = coverColor
      ..acquisitionDate = acquisition
      ..translator = translator.text.trim()
      ..edition = edition.text.trim()
      ..language = language.text.trim()
      ..sourceNote = sourceNote.text.trim()
      ..description = description.text.trim()
      ..updatedAt = DateTime.now();
    if (widget.store.isDuplicate(book)) {
      final ok = await confirmDialog(
        context,
        title: AppStrings.duplicateWarning,
        body: AppStrings.duplicateWarning,
        confirmLabel: AppStrings.saveAnyway,
        destructive: false,
      );
      if (!ok || !mounted) return;
    }
    widget.store.upsertBook(book);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? AppStrings.newBook : AppStrings.editBook,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                error!,
                style: TextStyle(color: context.palette.danger),
              ),
            ),
          MidadTextField(label: AppStrings.bookTitleField, controller: title),
          MidadTextField(label: AppStrings.authorField, controller: author),
          const CompactHeader(title: AppStrings.ownershipField),
          Wrap(
            spacing: 6,
            children: [
              for (final o in OwnershipStatus.values)
                FilterChipX(
                  label: o.label,
                  selected: ownership == o,
                  onTap: () => setState(() => ownership = o),
                ),
            ],
          ),
          const CompactHeader(title: AppStrings.readingStatusField),
          Wrap(
            spacing: 6,
            children: [
              for (final r in ReadingStatus.values)
                FilterChipX(
                  label: r.label,
                  selected: reading == r,
                  onTap: () => setState(() => reading = r),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: MidadTextField(
                  label: AppStrings.pagesField,
                  controller: pages,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MidadTextField(
                  label: AppStrings.currentPageField,
                  controller: current,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          MidadTextField(
            label: AppStrings.categoryField,
            controller: category,
            hint: AppStrings.categoryHint,
          ),
          MidadTextField(label: AppStrings.tagsField, controller: tags),
          const CompactHeader(title: AppStrings.formatField),
          Wrap(
            spacing: 6,
            children: [
              for (final (v, l) in [
                ('paper', AppStrings.formatPaper),
                ('digital', AppStrings.formatDigital),
                ('other', AppStrings.formatOther),
              ])
                FilterChipX(
                  label: l,
                  selected: format == v,
                  onTap: () => setState(() => format = v),
                ),
            ],
          ),
          const CompactHeader(title: AppStrings.ratingField),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i',
                  icon: Icon(
                    rating >= i ? Icons.star : Icons.star_border,
                    color: context.palette.primary,
                  ),
                  onPressed: () => setState(() => rating = i.toDouble()),
                ),
            ],
          ),
          MidadTextField(
            label: AppStrings.publisherField,
            controller: publisher,
          ),
          Row(
            children: [
              Expanded(
                child: MidadTextField(
                  label: AppStrings.yearField,
                  controller: year,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MidadTextField(
                  label: AppStrings.isbnField,
                  controller: isbn,
                ),
              ),
            ],
          ),
          MidadTextField(label: 'المترجم', controller: translator),
          Row(
            children: [
              Expanded(
                child: MidadTextField(label: 'الطبعة', controller: edition),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MidadTextField(label: 'اللغة', controller: language),
              ),
            ],
          ),
          MidadTextField(
            label: 'المصدر أو ملاحظة الاقتناء',
            controller: sourceNote,
          ),
          MidadTextField(
            label: 'وصف أو ملاحظة فهرسة',
            controller: description,
            maxLines: 3,
          ),
          ListTile(
            title: Text(AppStrings.acquisitionDate),
            subtitle: Text(acquisition == null ? '—' : fmtDate(acquisition!)),
            trailing: const Icon(Icons.calendar_month_outlined),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: acquisition ?? DateTime.now(),
                firstDate: DateTime(1950),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => acquisition = d);
            },
          ),
          const CompactHeader(title: AppStrings.coverField),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < 6; i++)
                Semantics(
                  button: true,
                  selected: coverColor == i,
                  label: '${AppStrings.coverField} ${i + 1}',
                  child: InkWell(
                    onTap: () => setState(() => coverColor = i),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: context.palette.softSurface,
                        border: Border.all(
                          color: coverColor == i
                              ? context.palette.primary
                              : context.palette.border,
                          width: coverColor == i ? 3 : 1,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.menu_book_outlined,
                        color: context.palette.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          MidadTextField(
            label: AppStrings.notesField,
            controller: notes,
            hint: AppStrings.notesHint,
            maxLines: 3,
          ),
          if (reading == ReadingStatus.finished)
            MidadTextField(
              label: AppStrings.finalImpression,
              controller: impression,
              maxLines: 3,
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

class BookDetailPage extends StatelessWidget {
  final MidadStore store;
  final String bookId;
  final FilePickerAdapter filePicker;
  const BookDetailPage({
    super.key,
    required this.store,
    required this.bookId,
    this.filePicker = const SystemFilePickerAdapter(),
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final book = store.bookById(bookId);
        if (book == null) {
          return Scaffold(
            appBar: AppBar(title: Text(AppStrings.library)),
            body: EmptyState(message: AppStrings.resultUnavailable),
          );
        }
        final p = context.palette;
        final sessions = store.sessionsForBook(book.id);
        final quotes = store.quotesForBook(book);
        final notes = store.notesForBook(book.id);
        final salon = store.salonForBook(book.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(book.title),
            actions: [
              MidadIconButton(
                icon: book.favorite ? Icons.favorite : Icons.favorite_border,
                label: book.favorite
                    ? AppStrings.unfavorite
                    : AppStrings.favorite,
                selected: book.favorite,
                onPressed: () => store.toggleFavorite(book),
              ),
              MidadIconButton(
                icon: Icons.edit_outlined,
                label: AppStrings.edit,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BookFormPage(store: store, existing: book),
                  ),
                ),
              ),
              MidadIconButton(
                icon: Icons.delete_outline,
                label: AppStrings.delete,
                onPressed: () => _deleteChoices(context, book),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: V14(
                  store,
                  filePicker: filePicker,
                ).coverWidget(book, width: 140),
              ),
              const SizedBox(height: 16),
              Text(
                book.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: p.heading,
                ),
              ),
              if (book.author.isNotEmpty)
                Text(
                  book.author,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted, fontSize: 18),
                ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  StatusChip(label: book.ownership.label),
                  StatusChip(label: book.readingStatus.label),
                  if (book.category.isNotEmpty)
                    CategoryChip(label: book.category),
                  for (final t in book.tags) TagChip(label: t),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (book.digitalAssetId.isNotEmpty)
                    MidadPrimaryButton(
                      label: 'اقرأ الآن',
                      icon: Icons.menu_book_outlined,
                      onPressed: () => V14(
                        store,
                        filePicker: filePicker,
                      ).readBook(context, book),
                    ),
                  MidadSecondaryButton(
                    label: 'إدارة الغلاف',
                    icon: Icons.image_outlined,
                    onPressed: () => V14(
                      store,
                      filePicker: filePicker,
                    ).chooseCover(context, book),
                  ),
                  MidadSecondaryButton(
                    label: 'حزمة تصدير الكتاب',
                    icon: Icons.archive_outlined,
                    onPressed: () =>
                        V14(store, filePicker: filePicker).exportPackage(
                          context,
                          name: 'midad-book-${book.id}',
                          data: {
                            'book': book.toJson(),
                            'quotes': store
                                .quotesForBook(book)
                                .map((q) => q.toJson())
                                .toList(),
                            'notes': store
                                .notesForBook(book.id)
                                .map((n) => n.toJson())
                                .toList(),
                            'sessions': store
                                .sessionsForBook(book.id)
                                .map((e) => e.toJson())
                                .toList(),
                          },
                          included: V14(
                            store,
                            filePicker: filePicker,
                          ).forParent('book', book.id),
                        ),
                  ),
                ],
              ),
              if (book.bookmarks.isNotEmpty) ...[
                const SectionHeader(title: 'العلامات المرجعية'),
                for (final mark in book.bookmarks)
                  ListTile(
                    leading: const Icon(Icons.bookmark_outline),
                    title: Text('${mark['label'] ?? 'علامة'}'),
                    subtitle: Text('${mark['page'] ?? mark['location'] ?? ''}'),
                  ),
              ],
              V14(
                store,
                filePicker: filePicker,
              ).attachmentSection(context, 'book', book.id, book.title),
              const SizedBox(height: 16),
              DashboardCard(
                title: AppStrings.updateProgress,
                icon: Icons.trending_up_outlined,
                child: Column(
                  children: [
                    if (book.pages > 0) ...[
                      LinearProgressIndicator(
                        value: book.progress,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: p.softSurface,
                        color: p.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppStrings.bookProgress(
                          book.currentPage,
                          book.pages,
                          book.progressPercent,
                        ),
                      ),
                      Text(
                        AppStrings.pagesLeftLabel(book.pagesLeft),
                        style: TextStyle(color: p.muted),
                      ),
                      if (store.estimatedDaysLeft(book) != null)
                        Text(
                          AppStrings.estimatedDays(
                            store.estimatedDaysLeft(book)!,
                          ),
                        ),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        MidadIconButton(
                          icon: Icons.remove,
                          label: AppStrings.pageLess,
                          onPressed: () => store.bumpPage(book, -1),
                        ),
                        MidadSecondaryButton(
                          label: AppStrings.updateProgress,
                          height: 36,
                          onPressed: () => _progressDialog(context, book),
                        ),
                        MidadIconButton(
                          icon: Icons.add,
                          label: AppStrings.pageMore,
                          onPressed: () => store.bumpPage(book, 1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: MidadPrimaryButton(
                        label: AppStrings.startSession,
                        icon: Icons.play_arrow_outlined,
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                SessionRunnerPage(store: store, book: book),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (book.finalImpression.isNotEmpty) ...[
                const SectionHeader(title: AppStrings.finalImpression),
                BaseCard(
                  child: Text(
                    book.finalImpression,
                    style: TextStyle(
                      fontSize: store.prefs.readingTextSize,
                      height: 1.85,
                    ),
                  ),
                ),
              ],
              ExpansionTile(
                title: Text(AppStrings.moreInfo),
                children: [
                  ListTile(
                    title: Text(AppStrings.publisherField),
                    subtitle: Text(
                      book.publisher.isEmpty ? '—' : book.publisher,
                    ),
                  ),
                  ListTile(
                    title: Text(AppStrings.yearField),
                    subtitle: Text(book.year == 0 ? '—' : '${book.year}'),
                  ),
                  ListTile(
                    title: Text(AppStrings.isbnField),
                    subtitle: Text(book.isbn.isEmpty ? '—' : book.isbn),
                  ),
                  ListTile(
                    title: Text(AppStrings.formatField),
                    subtitle: Text(book.format),
                  ),
                  ListTile(
                    title: Text(AppStrings.acquisitionDate),
                    subtitle: Text(
                      book.acquisitionDate == null
                          ? '—'
                          : fmtDate(book.acquisitionDate!),
                    ),
                  ),
                  if (book.notes.isNotEmpty)
                    ListTile(
                      title: Text(AppStrings.notesField),
                      subtitle: Text(book.notes),
                    ),
                ],
              ),
              SectionHeader(
                title: AppStrings.bookSessions,
                icon: Icons.history_edu_outlined,
                action: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SessionFormPage(store: store, book: book),
                    ),
                  ),
                  child: Text(AppStrings.addSessionForBook),
                ),
              ),
              if (sessions.isEmpty)
                Text(AppStrings.noSessionsYet, style: TextStyle(color: p.muted))
              else
                for (final s in sessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BaseCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          AppStrings.sessionLine(
                            fmtDate(s.date),
                            s.minutes,
                            s.pagesRead,
                          ),
                        ),
                        subtitle: s.note.isEmpty ? null : Text(s.note),
                        trailing: MidadIconButton(
                          icon: Icons.edit_outlined,
                          label: AppStrings.editSession,
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  SessionFormPage(store: store, existing: s),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              SectionHeader(
                title: AppStrings.savedQuotes,
                icon: Icons.format_quote_outlined,
                action: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => QuoteFormPage(store: store, book: book),
                    ),
                  ),
                  child: Text(AppStrings.addQuoteFromBook),
                ),
              ),
              if (quotes.isEmpty)
                Text(AppStrings.noQuotesYet, style: TextStyle(color: p.muted))
              else
                for (final q in quotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: QuoteCard(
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
                  ),
              SectionHeader(
                title: AppStrings.personalNotes,
                icon: Icons.sticky_note_2_outlined,
                action: TextButton(
                  onPressed: () => _noteDialog(context, book),
                  child: Text(AppStrings.addNote),
                ),
              ),
              if (notes.isEmpty)
                Text(AppStrings.noNotesYet, style: TextStyle(color: p.muted))
              else
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BaseCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          n.text,
                          style: TextStyle(
                            fontSize: store.prefs.readingTextSize,
                            height: 1.8,
                          ),
                        ),
                        subtitle: Text(
                          '${fmtDate(n.updatedAt)}${n.page > 0 ? ' · ص ${n.page}' : ''}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'copy') {
                              Clipboard.setData(ClipboardData(text: n.text));
                            } else if (v == 'edit') {
                              _noteDialog(context, book, existing: n);
                            } else if (v == 'delete') {
                              store.deleteNote(n.id);
                              midadSnack(context, AppStrings.movedToTrash);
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
                      ),
                    ),
                  ),
              if (salon.isNotEmpty) ...[
                const SectionHeader(
                  title: AppStrings.salon,
                  icon: Icons.forum_outlined,
                ),
                for (final d in salon)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SalonCard(
                      title: d.title,
                      typeLabel: salonTypeLabel(d.type),
                      excerpt: d.summary.isEmpty ? d.body : d.summary,
                    ),
                  ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Future<void> _progressDialog(BuildContext context, Book book) async {
    final ctl = TextEditingController(text: '${book.currentPage}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppStrings.updateProgress),
        content: TextField(
          controller: ctl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: AppStrings.currentPageField),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppStrings.save),
          ),
        ],
      ),
    );
    if (ok == true) {
      store.setProgress(book, parseArabicInt(ctl.text) ?? book.currentPage);
    }
  }

  Future<void> _noteDialog(
    BuildContext context,
    Book book, {
    BookNote? existing,
  }) async {
    final text = TextEditingController(text: existing?.text ?? '');
    final page = TextEditingController(
      text: (existing?.page ?? 0) == 0 ? '' : '${existing!.page}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          existing == null ? AppStrings.addNote : AppStrings.editNote,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: text,
              maxLines: 5,
              decoration: InputDecoration(labelText: AppStrings.noteTextField),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: page,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: AppStrings.quotePageField),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppStrings.save),
          ),
        ],
      ),
    );
    if (ok == true && text.text.trim().isNotEmpty) {
      store.upsertNote(
        BookNote(
          id: existing?.id,
          bookId: book.id,
          text: text.text.trim(),
          page: parseArabicInt(page.text) ?? 0,
          createdAt: existing?.createdAt,
        ),
      );
    }
  }

  Future<void> _deleteChoices(BuildContext context, Book book) async {
    final q = store.quotes.where((e) => e.bookId == book.id).length;
    final n = store.notesForBook(book.id).length;
    final s = store.sessionsForBook(book.id).length;
    final choice = await midadSheet<String>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CompactHeader(title: AppStrings.deleteBookTitle),
          Text(AppStrings.deleteBookSummary(q, n, s)),
          const SizedBox(height: 8),
          Text(AppStrings.trashNote),
          const SizedBox(height: 16),
          SheetAction(
            icon: Icons.menu_book_outlined,
            label: AppStrings.deleteBookOnly,
            onTap: () => Navigator.pop(context, 'only'),
          ),
          SheetAction(
            icon: Icons.delete_outline,
            label: AppStrings.deleteBookAndRelated,
            onTap: () => Navigator.pop(context, 'related'),
          ),
          SheetAction(
            icon: Icons.close,
            label: AppStrings.cancel,
            onTap: () => Navigator.pop(context, 'cancel'),
          ),
        ],
      ),
    );
    if (choice == 'only' || choice == 'related') {
      store.deleteBook(book.id, includeRelated: choice == 'related');
      if (context.mounted) {
        midadSnack(
          context,
          AppStrings.movedToTrash,
          onUndo: store.undoDeleteBook,
        );
        Navigator.pop(context);
      }
    }
  }
}
