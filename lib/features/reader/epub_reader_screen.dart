import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../data/reader/epub_parser.dart';
import '../../data/reader/reader_models.dart';
import 'reader_common.dart';

/// Reader-only surface choice. Light/dark follow the approved app palette
/// through [Theme]; sepia is the warm reading surface BRD §5.7.2 allows as
/// a reader preference without changing the app-wide brand palette.
enum EpubReaderTheme { followApp, sepia, dark }

/// Integrated in-app EPUB reader (BRD v1.4 §5.7.2).
///
/// Content renders natively as reflowable text (never page images) in
/// Amiri with RTL/mixed-direction support and embedded images. Font size,
/// line spacing, paragraph spacing, margins and reading theme are reader
/// preferences, separate from general app text size. Chapter navigation
/// uses the EPUB table of contents; bookmarks and notes/quotations anchor
/// to a stable chapter+block [EpubLocation] string so the position
/// survives typography and screen-size changes.
///
/// The host app owns persistence through [onLocationChanged],
/// [initialBookmarks] (the book's saved bookmarks, restored on open),
/// [onBookmark]/[onBookmarkDeleted] (creation and deletion for the host
/// to persist) and [onNote]; malformed/DRM files show a clear Arabic
/// explanation and the saved position is never silently reset.
class EpubReaderScreen extends StatefulWidget {
  const EpubReaderScreen({
    super.key,
    required this.filePath,
    required this.title,
    this.initialLocation,
    this.initialBookmarks = const [],
    this.onLocationChanged,
    this.onBookmark,
    this.onBookmarkDeleted,
    this.onNote,
    this.parser = const EpubParser(),
  });

  final String filePath;
  final String title;

  /// Encoded [EpubLocation] to restore, as previously reported through
  /// [onLocationChanged]. Unrecognised values open at the start without
  /// overwriting the stored value until the reader actually moves.
  final String? initialLocation;

  /// Bookmarks saved for this book in earlier sessions, restored into the
  /// bookmark list (deduplicated by location, in reading order) so they
  /// can be opened or deleted exactly like newly created ones.
  final List<EpubReaderBookmark> initialBookmarks;
  final ValueChanged<String>? onLocationChanged;
  final ValueChanged<EpubReaderBookmark>? onBookmark;
  final ValueChanged<EpubReaderBookmark>? onBookmarkDeleted;
  final ValueChanged<EpubReaderNote>? onNote;

  /// Injectable for tests; production uses the safe default parser.
  final EpubParser parser;

  @override
  State<EpubReaderScreen> createState() => _EpubReaderScreenState();
}

class _EpubReaderScreenState extends State<EpubReaderScreen> {
  final _scroll = ScrollController();
  EpubBook? _book;
  String? _error;
  int _chapter = 0;
  int _block = 0;
  String _selectedText = '';
  late final List<EpubReaderBookmark> _bookmarks;
  Timer? _locationTimer;
  bool _restoring = false;

  // Reader preferences (separate from app/writing text size).
  double _fontSize = 19;
  double _lineSpacing = 1.9;
  double _paragraphSpacing = 12;
  double _margin = 22;
  EpubReaderTheme _readerTheme = EpubReaderTheme.followApp;

  /// Focus mode hides both bars so only the page remains; a floating
  /// button (and Escape/F on a keyboard) brings them back.
  bool _focusMode = false;

  /// Justified paragraphs, like a printed book. Off by default.
  bool _justify = false;

  // Chapter word count is computed once per chapter, not per frame.
  int? _wordCountChapter;
  int _wordCount = 0;

  int get _chapterWordCount {
    final chapter = _currentChapter;
    if (chapter == null) return 0;
    if (_wordCountChapter != _chapter) {
      _wordCountChapter = _chapter;
      _wordCount = chapter.blocks.fold(
        0,
        (sum, block) => sum + countWords(block.text),
      );
    }
    return _wordCount;
  }

  @override
  void initState() {
    super.initState();
    // Restore the saved bookmarks (FIX-01): one per location, in reading
    // order, with the latest record winning if the host passed duplicates
    // and undecodable locations dropped rather than shown as dead entries.
    final byLocation = <String, EpubReaderBookmark>{
      for (final bookmark in widget.initialBookmarks)
        if (EpubLocation.tryDecode(bookmark.location) != null)
          bookmark.location: bookmark,
    };
    _bookmarks = byLocation.values.toList()..sort(_compareBookmarks);
    _scroll.addListener(_onScroll);
    _load();
  }

  static int _compareBookmarks(EpubReaderBookmark a, EpubReaderBookmark b) {
    final byChapter = a.chapterIndex.compareTo(b.chapterIndex);
    if (byChapter != 0) return byChapter;
    final blockA = EpubLocation.tryDecode(a.location)?.blockIndex ?? 0;
    final blockB = EpubLocation.tryDecode(b.location)?.blockIndex ?? 0;
    return blockA.compareTo(blockB);
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _book = null;
      _error = null;
    });
    try {
      final book = await widget.parser.parseFile(widget.filePath);
      if (!mounted) return;
      final location = EpubLocation.tryDecode(widget.initialLocation);
      var chapter = location?.chapterIndex ?? 0;
      if (chapter < 0 || chapter >= book.chapters.length) chapter = 0;
      var block = location?.blockIndex ?? 0;
      final fragmentBlock = book.chapters[chapter].blockIndexForFragment(
        location?.fragment,
      );
      if (fragmentBlock != null) block = fragmentBlock;
      setState(() {
        _book = book;
        _chapter = chapter;
        _block = block;
      });
      _restoreScroll();
    } on EpubParseException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'تعذّر فتح كتاب EPUB؛ قد يكون الملف تالفًا أو غير مكتمل.',
        );
      }
    }
  }

  EpubChapter? get _currentChapter {
    final book = _book;
    if (book == null || book.chapters.isEmpty) return null;
    return book.chapters[_chapter.clamp(0, book.chapters.length - 1)];
  }

  String get _locationString =>
      EpubLocation(chapterIndex: _chapter, blockIndex: _block).encode();

  double get _progression {
    final book = _book;
    final chapter = _currentChapter;
    if (book == null || chapter == null || book.chapters.isEmpty) return 0;
    final within = chapter.blocks.length <= 1
        ? 0.0
        : (_block / (chapter.blocks.length - 1)).clamp(0.0, 1.0);
    return ((_chapter + within) / book.chapters.length).clamp(0.0, 1.0);
  }

  void _restoreScroll() {
    _restoring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) {
        _restoring = false;
        return;
      }
      final chapter = _currentChapter;
      final max = _scroll.position.maxScrollExtent;
      if (chapter != null && chapter.blocks.length > 1 && max > 0) {
        final fraction = (_block / (chapter.blocks.length - 1)).clamp(0.0, 1.0);
        _scroll.jumpTo(max * fraction);
      }
      _restoring = false;
    });
  }

  void _onScroll() {
    if (_restoring || !_scroll.hasClients) return;
    final chapter = _currentChapter;
    if (chapter == null || chapter.blocks.length <= 1) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    final fraction = (_scroll.offset / max).clamp(0.0, 1.0);
    final block = (fraction * (chapter.blocks.length - 1)).round();
    if (block == _block) return;
    _block = block;
    // Debounce persistence so fast scrolling does not spam the host store,
    // while the final resting location is always reported.
    _locationTimer?.cancel();
    _locationTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() {});
        widget.onLocationChanged?.call(_locationString);
      }
    });
  }

  void _goToChapter(int chapter, {int block = 0, String? fragment}) {
    final book = _book;
    if (book == null) return;
    final target = chapter.clamp(0, book.chapters.length - 1);
    var targetBlock = block;
    final fragmentBlock = book.chapters[target].blockIndexForFragment(fragment);
    if (fragmentBlock != null) targetBlock = fragmentBlock;
    setState(() {
      _chapter = target;
      _block = targetBlock;
      _selectedText = '';
    });
    widget.onLocationChanged?.call(_locationString);
    _restoreScroll();
  }

  void _addBookmark() {
    final chapter = _currentChapter;
    if (chapter == null) return;
    final bookmark = EpubReaderBookmark(
      location: _locationString,
      chapterIndex: _chapter,
      chapterTitle: chapter.title,
      label: chapter.title,
      createdAt: DateTime.now(),
    );
    setState(() {
      _bookmarks.removeWhere((b) => b.location == bookmark.location);
      _bookmarks.add(bookmark);
      _bookmarks.sort(_compareBookmarks);
    });
    widget.onBookmark?.call(bookmark);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('حُفظت علامة مرجعية في «${chapter.title}»')),
    );
  }

  void _deleteBookmark(EpubReaderBookmark bookmark) {
    setState(
      () => _bookmarks.removeWhere((b) => b.location == bookmark.location),
    );
    // The host removes the same location from the book record, so the
    // deletion survives closing and reopening the book.
    widget.onBookmarkDeleted?.call(bookmark);
  }

  Future<void> _addNote({required bool fromSelection}) async {
    final chapter = _currentChapter;
    if (chapter == null) return;
    final selected = fromSelection && _selectedText.trim().isNotEmpty
        ? _selectedText.trim()
        : null;
    final draft = await showReaderNoteDialog(
      context,
      locationLabel: '«${chapter.title}» من «${widget.title}»',
      selectedText: selected,
    );
    if (draft == null || !mounted) return;
    widget.onNote?.call(
      EpubReaderNote(
        location: _locationString,
        chapterIndex: _chapter,
        chapterTitle: chapter.title,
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
              ? 'حُفظ الاقتباس مع موضعه في الفصل'
              : 'حُفظت الملاحظة عند موضعك الحالي',
        ),
      ),
    );
  }

  Future<void> _showToc() async {
    final book = _book;
    if (book == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.75,
          child: book.toc.isEmpty
              ? ListView(
                  children: [
                    const ListTile(
                      title: Text('فصول الكتاب'),
                      subtitle: Text(
                        'لا يحتوي هذا الكتاب فهرسًا داخليًا، فهذه قائمة فصوله بترتيب القراءة.',
                      ),
                    ),
                    for (final chapter in book.chapters)
                      ListTile(
                        leading: const Icon(Icons.article_outlined),
                        title: Text(chapter.title),
                        selected: chapter.index == _chapter,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _goToChapter(chapter.index);
                        },
                      ),
                  ],
                )
              : ListView(
                  children: [
                    const ListTile(title: Text('فهرس الكتاب')),
                    for (final entry in book.toc)
                      ListTile(
                        contentPadding: EdgeInsets.only(
                          right: 16.0 + entry.depth * 22,
                          left: 16,
                        ),
                        leading: const Icon(Icons.article_outlined),
                        title: Text(entry.title),
                        selected: entry.chapterIndex == _chapter,
                        enabled: entry.chapterIndex != null,
                        onTap: entry.chapterIndex == null
                            ? null
                            : () {
                                Navigator.of(sheetContext).pop();
                                _goToChapter(
                                  entry.chapterIndex!,
                                  fragment: entry.fragment,
                                );
                              },
                      ),
                  ],
                ),
        ),
      ),
    );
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
                        subtitle: Text(bookmark.chapterTitle),
                        trailing: IconButton(
                          tooltip: 'حذف العلامة المرجعية',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () =>
                              setSheetState(() => _deleteBookmark(bookmark)),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          final location = EpubLocation.tryDecode(
                            bookmark.location,
                          );
                          if (location != null) {
                            _goToChapter(
                              location.chapterIndex,
                              block: location.blockIndex,
                              fragment: location.fragment,
                            );
                          }
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _showSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback change) {
            setState(change);
            setSheetState(() {});
            // Typography changed: re-anchor to the same block so the
            // reading location does not drift.
            _restoreScroll();
          }

          Widget slider(
            String label,
            double value,
            double min,
            double max,
            String display,
            ValueChanged<double> onChanged,
          ) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(label), Text(display)],
              ),
              Slider(
                value: value,
                min: min,
                max: max,
                semanticFormatterCallback: (_) => '$label $display',
                onChanged: (v) => update(() => onChanged(v)),
              ),
            ],
          );

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'إعدادات قراءة EPUB',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'هذه الإعدادات خاصة بقارئ EPUB ولا تغيّر حجم خط التطبيق العام.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<EpubReaderTheme>(
                    segments: const [
                      ButtonSegment(
                        value: EpubReaderTheme.followApp,
                        icon: Icon(Icons.brightness_auto_outlined),
                        label: Text('حسب التطبيق'),
                      ),
                      ButtonSegment(
                        value: EpubReaderTheme.sepia,
                        icon: Icon(Icons.wb_sunny_outlined),
                        label: Text('دافئ'),
                      ),
                      ButtonSegment(
                        value: EpubReaderTheme.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('داكن'),
                      ),
                    ],
                    selected: {_readerTheme},
                    onSelectionChanged: (values) =>
                        update(() => _readerTheme = values.first),
                  ),
                  const SizedBox(height: 12),
                  slider(
                    'حجم الخط',
                    _fontSize,
                    16,
                    28,
                    '${_fontSize.round()}',
                    (v) => _fontSize = v,
                  ),
                  slider(
                    'تباعد الأسطر',
                    _lineSpacing,
                    1.4,
                    2.4,
                    _lineSpacing.toStringAsFixed(1),
                    (v) => _lineSpacing = v,
                  ),
                  slider(
                    'تباعد الفقرات',
                    _paragraphSpacing,
                    0,
                    28,
                    '${_paragraphSpacing.round()}',
                    (v) => _paragraphSpacing = v,
                  ),
                  slider(
                    'الهوامش الجانبية',
                    _margin,
                    12,
                    44,
                    '${_margin.round()}',
                    (v) => _margin = v,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('محاذاة مضبوطة كالكتاب المطبوع'),
                    value: _justify,
                    onChanged: (v) => update(() => _justify = v),
                  ),
                  Text(
                    'عدد كلمات هذا الفصل: $_chapterWordCount كلمة',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  ({Color background, Color text, Color heading, Color muted}) _surface(
    BuildContext context,
  ) {
    final palette = context.palette;
    return switch (_readerTheme) {
      EpubReaderTheme.followApp => (
        background: palette.background,
        text: palette.text,
        heading: palette.heading,
        muted: palette.muted,
      ),
      // Reader-only warm surface (BRD §5.7.2); app palette is untouched.
      EpubReaderTheme.sepia => (
        background: const Color(0xFFF3E9D2),
        text: const Color(0xFF4A3B28),
        heading: const Color(0xFF5C4630),
        muted: const Color(0xFF7A6750),
      ),
      EpubReaderTheme.dark => (
        background: AppPalette.dark.background,
        text: AppPalette.dark.text,
        heading: AppPalette.dark.heading,
        muted: AppPalette.dark.muted,
      ),
    };
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final page = MediaQuery.sizeOf(context).height * 0.85;
    final duration = readerReducedMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    void scrollBy(double delta) {
      if (!_scroll.hasClients) return;
      final target = (_scroll.offset + delta).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if (duration == Duration.zero) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(target, duration: duration, curve: Curves.easeOut);
      }
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        if (_focusMode) setState(() => _focusMode = false);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyF:
        setState(() => _focusMode = !_focusMode);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.pageDown:
      case LogicalKeyboardKey.arrowDown:
        scrollBy(page);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.pageUp:
      case LogicalKeyboardKey.arrowUp:
        scrollBy(-page);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    final chapter = _currentChapter;
    final surface = _surface(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: surface.background,
        floatingActionButton: _focusMode
            ? FloatingActionButton.small(
                tooltip: 'إظهار أدوات القراءة',
                backgroundColor: surface.background,
                foregroundColor: surface.heading,
                onPressed: () => setState(() => _focusMode = false),
                child: const Icon(Icons.fullscreen_exit_outlined),
              )
            : null,
        appBar: _focusMode
            ? null
            : AppBar(
                backgroundColor: surface.background,
                foregroundColor: surface.heading,
                surfaceTintColor: Colors.transparent,
                leading: IconButton(
                  tooltip: 'العودة إلى تفاصيل الكتاب',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title, overflow: TextOverflow.ellipsis),
                    if (chapter != null)
                      Text(
                        chapter.title,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: 'فهرس الكتاب',
                    icon: const Icon(Icons.list_alt_outlined),
                    onPressed: book == null ? null : _showToc,
                  ),
                  IconButton(
                    tooltip: 'حفظ علامة مرجعية عند الموضع الحالي',
                    icon: Icon(
                      _bookmarks.any((b) => b.location == _locationString)
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                    onPressed: book == null ? null : _addBookmark,
                  ),
                  IconButton(
                    tooltip: 'وضع التركيز',
                    icon: const Icon(Icons.center_focus_strong_outlined),
                    onPressed: book == null
                        ? null
                        : () => setState(() => _focusMode = true),
                  ),
                  IconButton(
                    tooltip: 'إعدادات القراءة',
                    icon: const Icon(Icons.text_fields_outlined),
                    onPressed: book == null ? null : _showSettings,
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'خيارات القراءة',
                    onSelected: (value) {
                      switch (value) {
                        case 'bookmarks':
                          _showBookmarks();
                        case 'note':
                          _addNote(fromSelection: false);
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
                          title: Text('ملاحظة عند الموضع الحالي'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        body: SafeArea(
          top: _focusMode,
          bottom: false,
          child: _error != null
              ? ReaderError(message: _error!, onRetry: _load)
              : book == null || chapter == null
              ? const ReaderLoading(message: 'جارٍ فتح الكتاب…')
              : Column(
                  children: [
                    if (_selectedText.trim().isNotEmpty)
                      ReaderNoticeBar(
                        icon: Icons.text_fields_outlined,
                        message: 'تم تحديد نص من هذا الفصل.',
                        actionLabel: 'اقتباس / ملاحظة',
                        onAction: () => _addNote(fromSelection: true),
                      ),
                    Expanded(
                      child: Focus(
                        autofocus: true,
                        onKeyEvent: _onKey,
                        child: SelectionArea(
                          onSelectionChanged: (content) {
                            final text = content?.plainText ?? '';
                            if (text != _selectedText && mounted) {
                              setState(() => _selectedText = text);
                            }
                          },
                          child: Directionality(
                            textDirection: chapter.isRtl
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            child: ListView.builder(
                              controller: _scroll,
                              padding: EdgeInsets.symmetric(
                                horizontal: _margin,
                                vertical: 20,
                              ),
                              itemCount: chapter.blocks.length + 1,
                              itemBuilder: (context, index) {
                                if (index == chapter.blocks.length) {
                                  return _chapterFooter(context, surface);
                                }
                                return _blockWidget(
                                  context,
                                  chapter.blocks[index],
                                  surface,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        bottomNavigationBar: book == null || chapter == null || _focusMode
            ? null
            : _bottomBar(context, book, chapter, surface),
      ),
    );
  }

  Widget _blockWidget(
    BuildContext context,
    EpubBlock block,
    ({Color background, Color text, Color heading, Color muted}) surface,
  ) {
    final palette = context.palette;
    final base = TextStyle(
      fontFamily: 'Amiri',
      fontSize: _fontSize,
      height: _lineSpacing,
      color: surface.text,
    );
    final child = switch (block.type) {
      EpubBlockType.heading => Semantics(
        header: true,
        child: Text(
          block.text,
          style: base.copyWith(
            fontSize: _fontSize + (7 - block.level.clamp(1, 6)) * 2.2,
            fontWeight: FontWeight.bold,
            color: surface.heading,
            height: 1.5,
          ),
        ),
      ),
      EpubBlockType.paragraph => Text(
        block.text,
        style: base,
        textAlign: _justify ? TextAlign.justify : TextAlign.start,
      ),
      EpubBlockType.quote => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: palette.primary, width: 4)),
        ),
        child: Text(block.text, style: base),
      ),
      EpubBlockType.listItem => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('•  ', style: base.copyWith(color: palette.primary)),
          Expanded(child: Text(block.text, style: base)),
        ],
      ),
      EpubBlockType.separator => Divider(color: surface.muted),
      EpubBlockType.image => _imageWidget(context, block, surface),
    };
    return Padding(
      padding: EdgeInsets.only(bottom: _paragraphSpacing),
      child: child,
    );
  }

  Widget _imageWidget(
    BuildContext context,
    EpubBlock block,
    ({Color background, Color text, Color heading, Color muted}) surface,
  ) {
    final image = block.imagePath == null
        ? null
        : _book?.images[block.imagePath];
    final alt = (block.altText ?? '').trim();
    if (image == null || !image.isRaster) {
      return Semantics(
        image: true,
        label: alt.isEmpty ? 'صورة داخل الكتاب' : alt,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            border: Border.all(color: surface.muted),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(Icons.image_outlined, color: surface.muted, size: 36),
              const SizedBox(height: 8),
              Text(
                alt.isEmpty
                    ? 'صورة داخل الكتاب بصيغة لا يعرضها مداد حاليًا.'
                    : alt,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  color: surface.muted,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Semantics(
      image: true,
      label: alt.isEmpty ? 'صورة داخل الكتاب' : alt,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          image.bytes,
          fit: BoxFit.contain,
          // Bounded decode keeps low-memory devices safe on huge images.
          cacheWidth: 1600,
          errorBuilder: (context, error, stack) => Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              alt.isEmpty ? 'تعذّر عرض هذه الصورة.' : alt,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Amiri', color: surface.muted),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chapterFooter(
    BuildContext context,
    ({Color background, Color text, Color heading, Color muted}) surface,
  ) {
    final book = _book!;
    final isLast = _chapter >= book.chapters.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Divider(color: surface.muted),
          const SizedBox(height: 12),
          Text(
            'عدد كلمات هذا الفصل: $_chapterWordCount كلمة',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 14,
              color: surface.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isLast ? 'نهاية الكتاب' : 'نهاية الفصل',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 16,
              color: surface.muted,
            ),
          ),
          if (!isLast) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _goToChapter(_chapter + 1),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('الفصل التالي'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bottomBar(
    BuildContext context,
    EpubBook book,
    EpubChapter chapter,
    ({Color background, Color text, Color heading, Color muted}) surface,
  ) {
    final percent = (_progression * 100).round();
    return SafeArea(
      child: Material(
        color: surface.background,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'تقدم القراءة $percent بالمئة',
              child: LinearProgressIndicator(value: _progression, minHeight: 4),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'الفصل السابق',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _chapter > 0
                        ? () => _goToChapter(_chapter - 1)
                        : null,
                  ),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${chapter.title} • $percent٪',
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: surface.text),
                          ),
                          Text(
                            '$_chapterWordCount كلمة في هذا الفصل',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: surface.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'الفصل التالي',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: _chapter < book.chapters.length - 1
                        ? () => _goToChapter(_chapter + 1)
                        : null,
                  ),
                  IconButton(
                    tooltip: 'ملاحظة عند الموضع الحالي',
                    icon: const Icon(Icons.note_alt_outlined),
                    onPressed: () => _addNote(fromSelection: false),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
