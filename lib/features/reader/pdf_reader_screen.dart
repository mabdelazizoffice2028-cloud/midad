import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/theme/app_colors.dart';
import '../../data/reader/reader_models.dart';
import 'reader_common.dart';

/// Integrated in-app PDF reader (BRD v1.4 §5.7.2), built on pdfrx/PDFium.
///
/// Vertical page scrolling is the default, with pinch-to-zoom plus
/// accessible zoom buttons, current/total page display, direct page jump,
/// a thumbnail navigator, in-book text search with highlighted matches,
/// text selection/copy where a text layer exists, a clear scanned-PDF
/// notice where it does not, and a secure password prompt for protected
/// files. Pages render on demand with a bounded image cache, so a large
/// book is never loaded whole into memory.
///
/// The host app owns persistence: [onPageChanged] reports the 1-based page
/// to save/restore, [initialBookmarks] carries the book's saved bookmarks
/// back into the reader, [onBookmark]/[onBookmarkDeleted] report bookmark
/// creation and deletion for the host to persist, and [onNote] receives
/// created notes. Nothing is written to storage here and no book record
/// is created.
class PdfReaderScreen extends StatefulWidget {
  const PdfReaderScreen({
    super.key,
    required this.filePath,
    required this.title,
    this.initialPage = 1,
    this.initialBookmarks = const [],
    this.onPageChanged,
    this.onBookmark,
    this.onBookmarkDeleted,
    this.onNote,
  });

  final String filePath;
  final String title;

  /// 1-based page to restore. Values below 1 are clamped; a page beyond
  /// the end is clamped by the viewer once the document loads, and the
  /// saved position is never silently reset on a load failure.
  final int initialPage;

  /// Bookmarks saved for this book in earlier sessions, restored into the
  /// bookmark list (deduplicated by page, in page order) so they can be
  /// opened or deleted exactly like newly created ones.
  final List<PdfReaderBookmark> initialBookmarks;
  final ValueChanged<int>? onPageChanged;
  final ValueChanged<PdfReaderBookmark>? onBookmark;
  final ValueChanged<PdfReaderBookmark>? onBookmarkDeleted;
  final ValueChanged<PdfReaderNote>? onNote;

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  final _controller = PdfViewerController();
  late final _searcher = PdfTextSearcher(_controller);
  final _searchField = TextEditingController();

  int _page = 1;
  int? _pageCount;
  PdfDocument? _document;
  bool _loadFailed = false;
  bool _passwordCancelled = false;
  bool _searchOpen = false;

  /// Focus mode hides both bars so only the page remains.
  bool _focusMode = false;
  bool? _hasTextLayer;
  String _selectedText = '';
  int _viewerGeneration = 0;
  late final List<PdfReaderBookmark> _bookmarks;
  Timer? _selectionTimer;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage < 1 ? 1 : widget.initialPage;
    // Restore the saved bookmarks (FIX-01): one per page, in page order,
    // with the latest record winning if the host passed duplicates.
    final byPage = <int, PdfReaderBookmark>{
      for (final bookmark in widget.initialBookmarks)
        if (bookmark.page >= 1) bookmark.page: bookmark,
    };
    _bookmarks = byPage.values.toList()
      ..sort((a, b) => a.page.compareTo(b.page));
    _searcher.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _selectionTimer?.cancel();
    _searcher.removeListener(_onSearchChanged);
    _searcher.dispose();
    _searchField.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  Duration get _motion => readerReducedMotion(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);

  Future<String?> _askPassword() async {
    if (!mounted) return null;
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _PdfPasswordDialog(),
    );
    if (result == null && mounted) {
      setState(() => _passwordCancelled = true);
    }
    return result;
  }

  Future<void> _detectTextLayer(PdfDocument document) async {
    // Sample up to ten spread-out pages; a cover-only first page must not
    // brand the whole book as scanned.
    final count = document.pages.length;
    if (count == 0) return;
    final samples = <int>{
      for (var i = 0; i < 10; i++) (i * count / 10).floor(),
      count - 1,
    };
    var found = false;
    for (final index in samples) {
      try {
        final text = await document.pages[index].loadText();
        if (text != null && text.fullText.trim().isNotEmpty) {
          found = true;
          break;
        }
      } catch (_) {
        // A page that cannot yield text does not fail the whole book.
      }
    }
    if (mounted) setState(() => _hasTextLayer = found);
  }

  void _onSelectionChanged(PdfTextSelection selection) {
    _selectionTimer?.cancel();
    if (!selection.hasSelectedText) {
      if (_selectedText.isNotEmpty && mounted) {
        setState(() => _selectedText = '');
      }
      return;
    }
    _selectionTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final text = await selection.getSelectedText();
        if (mounted) setState(() => _selectedText = text.trim());
      } catch (_) {
        // Selection text is best-effort; manual notes remain available.
      }
    });
  }

  Future<void> _goToPage(int page) async {
    final count = _pageCount;
    final target = count == null ? page : page.clamp(1, count);
    if (target < 1 || !_controller.isReady) return;
    await _controller.goToPage(pageNumber: target, duration: _motion);
  }

  Future<void> _jumpDialog() async {
    final page = await showDialog<int>(
      context: context,
      builder: (_) => _PdfJumpDialog(currentPage: _page, pageCount: _pageCount),
    );
    if (page != null) await _goToPage(page);
  }

  void _addBookmark() {
    final bookmark = PdfReaderBookmark(
      page: _page,
      label: 'صفحة $_page',
      createdAt: DateTime.now(),
    );
    setState(() {
      _bookmarks.removeWhere((b) => b.page == _page);
      _bookmarks.add(bookmark);
      _bookmarks.sort((a, b) => a.page.compareTo(b.page));
    });
    widget.onBookmark?.call(bookmark);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('حُفظت علامة مرجعية عند الصفحة $_page')),
    );
  }

  void _deleteBookmark(PdfReaderBookmark bookmark) {
    setState(() => _bookmarks.removeWhere((b) => b.page == bookmark.page));
    // The host removes the same page from the book record, so the
    // deletion survives closing and reopening the book.
    widget.onBookmarkDeleted?.call(bookmark);
  }

  Future<void> _showBookmarks() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: _bookmarks.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'لا توجد علامات مرجعية بعد. اضغط أيقونة العلامة لحفظ موضعك الحالي.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    const ListTile(title: Text('العلامات المرجعية')),
                    for (final bookmark in _bookmarks)
                      ListTile(
                        leading: const Icon(Icons.bookmark),
                        title: Text(bookmark.label),
                        subtitle: Text('الصفحة ${bookmark.page}'),
                        trailing: IconButton(
                          tooltip: 'حذف العلامة المرجعية',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () =>
                              setSheetState(() => _deleteBookmark(bookmark)),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _goToPage(bookmark.page);
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _showThumbnails() async {
    final document = _document;
    final count = _pageCount;
    if (document == null || count == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          child: Column(
            children: [
              const ListTile(
                title: Text('التنقل بالصور المصغّرة'),
                subtitle: Text('اضغط أي صفحة للانتقال إليها'),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.68,
                  ),
                  itemCount: count,
                  itemBuilder: (context, index) {
                    final pageNumber = index + 1;
                    final current = pageNumber == _page;
                    return Semantics(
                      button: true,
                      label:
                          'الانتقال إلى الصفحة $pageNumber${current ? '، الصفحة الحالية' : ''}',
                      child: InkWell(
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _goToPage(pageNumber);
                        },
                        child: Column(
                          children: [
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: current
                                        ? context.palette.primary
                                        : context.palette.border,
                                    width: current ? 3 : 1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: PdfPageView(
                                  document: document,
                                  pageNumber: pageNumber,
                                  maximumDpi: 72,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              current ? '$pageNumber • الحالية' : '$pageNumber',
                              style: Theme.of(context).textTheme.bodySmall,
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
        ),
      ),
    );
  }

  Future<void> _addNote({required bool fromSelection}) async {
    final selected = fromSelection && _selectedText.isNotEmpty
        ? _selectedText
        : null;
    final draft = await showReaderNoteDialog(
      context,
      locationLabel: 'الصفحة $_page من «${widget.title}»',
      selectedText: selected,
    );
    if (draft == null || !mounted) return;
    widget.onNote?.call(
      PdfReaderNote(
        page: _page,
        note: draft.text,
        isQuote: draft.isQuote,
        selectedText: selected,
        createdAt: DateTime.now(),
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          draft.isQuote
              ? 'حُفظ الاقتباس مع موضعه في الصفحة $_page'
              : 'حُفظت الملاحظة عند الصفحة $_page',
        ),
      ),
    );
  }

  void _runSearch(String query) {
    final text = query.trim();
    if (text.isEmpty) {
      _searcher.resetTextSearch();
      return;
    }
    _searcher.startTextSearch(
      text,
      caseInsensitive: true,
      searchImmediately: true,
      startPageNumber: _page,
    );
  }

  void _retry() {
    setState(() {
      _loadFailed = false;
      _passwordCancelled = false;
      _pageCount = null;
      _document = null;
      _hasTextLayer = null;
      _viewerGeneration++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ready = _pageCount != null && !_loadFailed;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        floatingActionButton: _focusMode
            ? FloatingActionButton.small(
                tooltip: 'إظهار أدوات القراءة',
                onPressed: () => setState(() => _focusMode = false),
                child: const Icon(Icons.fullscreen_exit_outlined),
              )
            : null,
        appBar: _focusMode
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: 'العودة إلى تفاصيل الكتاب',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: Text(widget.title, overflow: TextOverflow.ellipsis),
                actions: [
                  IconButton(
                    tooltip: 'بحث داخل الكتاب',
                    icon: const Icon(Icons.search),
                    onPressed: ready
                        ? () => setState(() {
                            _searchOpen = !_searchOpen;
                            if (!_searchOpen) _searcher.resetTextSearch();
                          })
                        : null,
                  ),
                  IconButton(
                    tooltip: 'الصور المصغّرة للصفحات',
                    icon: const Icon(Icons.grid_view_outlined),
                    onPressed: ready ? _showThumbnails : null,
                  ),
                  IconButton(
                    tooltip: 'حفظ علامة مرجعية عند الصفحة الحالية',
                    icon: Icon(
                      _bookmarks.any((b) => b.page == _page)
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                    onPressed: ready ? _addBookmark : null,
                  ),
                  IconButton(
                    tooltip: 'وضع التركيز',
                    icon: const Icon(Icons.center_focus_strong_outlined),
                    onPressed: ready
                        ? () => setState(() {
                            _focusMode = true;
                            _searchOpen = false;
                          })
                        : null,
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'خيارات القراءة',
                    onSelected: (value) {
                      switch (value) {
                        case 'bookmarks':
                          _showBookmarks();
                        case 'note':
                          _addNote(fromSelection: false);
                        case 'jump':
                          _jumpDialog();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'bookmarks',
                        child: ListTile(
                          leading: Icon(Icons.bookmarks_outlined),
                          title: Text('العلامات المرجعية'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'note',
                        child: ListTile(
                          leading: Icon(Icons.note_alt_outlined),
                          title: Text('ملاحظة عند الصفحة الحالية'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'jump',
                        child: ListTile(
                          leading: Icon(Icons.pin_outlined),
                          title: Text('الانتقال إلى صفحة'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        body: SafeArea(
          top: _focusMode,
          bottom: false,
          child: Column(
            children: [
              if (_searchOpen && !_focusMode) _searchBar(context),
              if (_hasTextLayer == false && ready)
                const ReaderNoticeBar(
                  icon: Icons.document_scanner_outlined,
                  message: 'يبدو أن هذا الملف ممسوح ضوئيًا ولا يحتوي طبقة نصية، لذلك لا يتوفر البحث أو تحديد النص. يمكنك إضافة ملاحظة يدوية عند الصفحة الحالية.',
                ),
              if (_selectedText.isNotEmpty)
                ReaderNoticeBar(
                  icon: Icons.text_fields_outlined,
                  message: 'تم تحديد نص من الصفحة $_page.',
                  actionLabel: 'اقتباس / ملاحظة',
                  onAction: () => _addNote(fromSelection: true),
                ),
              Expanded(
                child: _loadFailed
                    ? ReaderError(
                        message: _passwordCancelled
                            ? 'لم يُفتح الكتاب لأن إدخال كلمة المرور أُلغي. يمكنك المحاولة مرة أخرى وإدخال كلمة المرور الصحيحة.'
                            : 'تعذّر فتح ملف PDF؛ قد يكون تالفًا أو غير مكتمل أو محميًا بكلمة مرور غير صحيحة.',
                        onRetry: _retry,
                      )
                    : PdfViewer.file(
                        widget.filePath,
                        key: ValueKey(_viewerGeneration),
                        controller: _controller,
                        initialPageNumber: _page,
                        passwordProvider: _askPassword,
                        params: PdfViewerParams(
                          backgroundColor: palette.surfaceAlt,
                          margin: 10,
                          enableKeyboardNavigation: true,
                          maxImageBytesCachedOnMemory: 64 * 1024 * 1024,
                          matchTextColor: palette.primary.withValues(
                            alpha: 0.45,
                          ),
                          activeMatchTextColor: palette.heading.withValues(
                            alpha: 0.55,
                          ),
                          linkHandlerParams: PdfLinkHandlerParams(
                            enableAutoLinkDetection: false,
                            linkColor: palette.primary.withValues(alpha: 0.25),
                            onLinkTap: (link) {
                              if (link.dest != null) {
                                _controller.goToDest(
                                  link.dest,
                                  duration: _motion,
                                );
                              } else if (link.url != null && mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'رابط خارجي داخل الكتاب لا يُفتح تلقائيًا: ${link.url}',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          textSelectionParams: PdfTextSelectionParams(
                            onTextSelectionChange: _onSelectionChanged,
                          ),
                          pagePaintCallbacks: [
                            _searcher.pageTextMatchPaintCallback,
                          ],
                          loadingBannerBuilder: (context, downloaded, total) =>
                              const ReaderLoading(message: 'جارٍ فتح الكتاب…'),
                          errorBannerBuilder: (context, error, stack, ref) =>
                              ReaderError(
                                message: _passwordCancelled
                                    ? 'لم يُفتح الكتاب لأن إدخال كلمة المرور أُلغي.'
                                    : 'تعذّر فتح ملف PDF؛ قد يكون تالفًا أو محميًا بكلمة مرور.',
                                onRetry: _retry,
                              ),
                          onViewerReady: (document, controller) {
                            if (!mounted) return;
                            setState(() {
                              _document = document;
                              _pageCount = document.pages.length;
                              _loadFailed = false;
                              if (_page > _pageCount!) _page = _pageCount!;
                            });
                            _detectTextLayer(document);
                          },
                          onDocumentLoadFinished: (ref, succeeded) {
                            if (!succeeded && mounted) {
                              setState(() => _loadFailed = true);
                            }
                          },
                          onPageChanged: (pageNumber) {
                            if (pageNumber == null || pageNumber == _page) {
                              return;
                            }
                            setState(() => _page = pageNumber);
                            widget.onPageChanged?.call(pageNumber);
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ready && !_focusMode ? _bottomBar(context) : null,
      ),
    );
  }

  Widget _searchBar(BuildContext context) {
    final matches = _searcher.matches.length;
    final current = _searcher.currentIndex;
    final scanned = _hasTextLayer == false;
    return Material(
      color: context.palette.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchField,
                    autofocus: true,
                    enabled: !scanned,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      labelText: 'بحث داخل الكتاب',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onSubmitted: _runSearch,
                    onChanged: (value) {
                      if (value.trim().isEmpty) {
                        _searcher.resetTextSearch();
                      }
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'النتيجة السابقة',
                  icon: const Icon(Icons.keyboard_arrow_up),
                  onPressed: matches == 0
                      ? null
                      : () => _searcher.goToPrevMatch(),
                ),
                IconButton(
                  tooltip: 'النتيجة التالية',
                  icon: const Icon(Icons.keyboard_arrow_down),
                  onPressed: matches == 0
                      ? null
                      : () => _searcher.goToNextMatch(),
                ),
                IconButton(
                  tooltip: 'إغلاق البحث',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _searchOpen = false;
                    _searcher.resetTextSearch();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Text(
                scanned
                    ? 'البحث غير متاح لأن الملف ممسوح ضوئيًا بلا طبقة نصية.'
                    : _searcher.isSearching
                    ? 'جارٍ البحث… وُجدت $matches نتيجة حتى الآن.'
                    : _searchField.text.trim().isEmpty
                    ? 'اكتب كلمة ثم اضغط بحث.'
                    : matches == 0
                    ? 'لا توجد نتائج مطابقة داخل الكتاب.'
                    : 'النتيجة ${(current ?? 0) + 1} من $matches، ومميّزة داخل الصفحة.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    final count = _pageCount ?? 0;
    return SafeArea(
      child: Material(
        color: context.palette.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'الصفحة السابقة',
                icon: const Icon(Icons.chevron_right),
                onPressed: _page > 1 ? () => _goToPage(_page - 1) : null,
              ),
              Semantics(
                button: true,
                label: 'الصفحة $_page من $count. اضغط للانتقال إلى صفحة.',
                child: TextButton(
                  onPressed: _jumpDialog,
                  child: Text('صفحة $_page من $count'),
                ),
              ),
              IconButton(
                tooltip: 'الصفحة التالية',
                icon: const Icon(Icons.chevron_left),
                onPressed: _page < count ? () => _goToPage(_page + 1) : null,
              ),
              const VerticalDivider(width: 16),
              IconButton(
                tooltip: 'تصغير الصفحة',
                icon: const Icon(Icons.zoom_out_outlined),
                onPressed: () => _controller.zoomDown(duration: _motion),
              ),
              IconButton(
                tooltip: 'تكبير الصفحة',
                icon: const Icon(Icons.zoom_in_outlined),
                onPressed: () => _controller.zoomUp(duration: _motion),
              ),
              IconButton(
                tooltip: 'ملاحظة عند الصفحة الحالية',
                icon: const Icon(Icons.note_alt_outlined),
                onPressed: () => _addNote(fromSelection: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secure password prompt for a protected PDF. The password is returned
/// to the viewer only and is never stored by the reader.
class _PdfPasswordDialog extends StatefulWidget {
  const _PdfPasswordDialog();

  @override
  State<_PdfPasswordDialog> createState() => _PdfPasswordDialogState();
}

class _PdfPasswordDialogState extends State<_PdfPasswordDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('ملف PDF محمي بكلمة مرور'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'هذا الكتاب محمي. أدخل كلمة المرور لفتحه داخل مداد؛ لن تُحفظ كلمة المرور.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            autofocus: true,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'كلمة المرور',
              suffixIcon: IconButton(
                tooltip: _obscure ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('فتح الكتاب'),
        ),
      ],
    );
  }
}

/// Direct page-jump entry, validated against the known page count.
class _PdfJumpDialog extends StatefulWidget {
  const _PdfJumpDialog({required this.currentPage, required this.pageCount});
  final int currentPage;
  final int? pageCount;

  @override
  State<_PdfJumpDialog> createState() => _PdfJumpDialogState();
}

class _PdfJumpDialogState extends State<_PdfJumpDialog> {
  late final _controller = TextEditingController(text: '${widget.currentPage}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() =>
      Navigator.of(context).pop(int.tryParse(_controller.text.trim()));

  @override
  Widget build(BuildContext context) {
    final count = widget.pageCount;
    return AlertDialog(
      title: const Text('الانتقال إلى صفحة'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'رقم الصفحة',
          helperText: count == null ? null : 'من 1 إلى $count',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('انتقال')),
      ],
    );
  }
}
