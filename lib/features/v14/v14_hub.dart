import 'dart:convert';

import '../../core/strings/asset_failure_strings.dart';

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/common.dart';
import '../../data/assets/assets.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';
import '../assets/assets.dart';
import '../reader/reader.dart';
import '../reliability/diagnostics_screen.dart';
import '../reliability/version_history_screen.dart';
import '../../data/reliability/reliability.dart';
import '../../data/platform/file_picker_adapter.dart';

/// Integration layer for BRD v1.4. Existing identity/navigation untouched.
class V14 {
  V14(
    this.store, {
    this.filePicker = const SystemFilePickerAdapter(),
    AssetService? assetService,
  }) : service = assetService ?? AssetService(filePicker: filePicker);
  final MidadStore store;
  final FilePickerAdapter filePicker;
  final AssetService service;

  // V14 is recreated by several screens. Cache the managed root once so
  // synchronous thumbnail resolvers can return real files after the first
  // asynchronous path_provider lookup, without changing navigation/identity.
  static Directory? _cachedRoot;
  static Future<Directory>? _rootFuture;

  Future<Directory> _root() {
    final cached = _cachedRoot;
    if (cached != null) return Future.value(cached);
    return _rootFuture ??= service.root().then((root) {
      _cachedRoot = root;
      return root;
    });
  }

  static bool _isSafeAssetPath(String relativePath) {
    if (relativePath.startsWith('/') || relativePath.contains('\\')) {
      return false;
    }
    final parts = relativePath.split('/');
    return parts.length >= 2 &&
        parts.first == 'files' &&
        parts.every((part) => part.isNotEmpty && part != '.' && part != '..');
  }

  File? _fileSync(Directory? root, ManagedAsset asset) {
    if (root == null || !_isSafeAssetPath(asset.relativePath)) return null;
    final file = File('${root.path}/${asset.relativePath}');
    return file.existsSync() ? file : null;
  }

  List<ManagedAsset> get assets =>
      store.assets.map(ManagedAsset.fromJson).toList();
  List<ManagedAsset> forParent(String type, String id) => assets
      .where(
        (a) =>
            !a.isDeleted &&
            a.links.any((l) => l.parentType == type && l.parentId == id),
      )
      .toList();
  ManagedAsset? byId(String id) {
    for (final a in assets) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<bool> sync(List<ManagedAsset> list) {
    return store.replaceAssetsAndSave(list.map((a) => a.toJson()).toList(), [
      for (final a in list)
        for (final l in a.links) {'assetId': a.id, ...l.toJson()},
    ]);
  }

  Future<File?> fileOf(ManagedAsset a) async {
    final f = await service.fileFor(a);
    return await f.exists() ? f : null;
  }

  Future<AssetImportResult> importFor(
    BuildContext context, {
    required String parentType,
    required String parentId,
    required String parentTitle,
    AssetRole role = AssetRole.attachment,
    bool imagesOnly = false,
    bool allowMultiple = true,
  }) async {
    final result = await service.importFiles(
      parentType: parentType,
      parentId: parentId,
      parentTitle: parentTitle,
      role: role,
      imagesOnly: imagesOnly,
      allowMultiple: allowMultiple,
      existingAssets: assets,
      onDuplicate: (existing, name) async {
        if (!context.mounted) return DuplicateDecision.skip;
        final choice = await showDialog<DuplicateDecision>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('ملف مكرر تمامًا'),
            content: Text(
              '«$name» مطابق لملف موجود مستخدم في: '
              '${existing.links.map((l) => l.parentTitle).where((e) => e.isNotEmpty).join('، ')}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, DuplicateDecision.skip),
                child: const Text('تخطي'),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pop(c, DuplicateDecision.keepSeparate),
                child: const Text('نسخة منفصلة'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(c, DuplicateDecision.reuseExisting),
                child: const Text('إعادة استخدام'),
              ),
            ],
          ),
        );
        return choice ?? DuplicateDecision.skip;
      },
    );
    final list = assets;
    for (final a in [...result.imported, ...result.reused]) {
      final i = list.indexWhere((e) => e.id == a.id);
      if (i >= 0) {
        list[i] = a;
      } else {
        list.add(a);
      }
    }
    final committed = await sync(list);
    if (!committed) {
      // Metadata is the commit point. If it cannot be saved, remove only
      // the newly managed copies; the user's original source is untouched.
      for (final asset in result.imported) {
        try {
          await service.permanentlyDelete(asset, force: true);
        } catch (_) {}
      }
      store.logDiagnostic('import_partial', 'batch_import');
      if (context.mounted) {
        midadSnack(
          context,
          'تعذر حفظ بيانات الملفات، فلم يكتمل الاستيراد ولم يتأثر الملف الأصلي.',
        );
      }
      return AssetImportResult(
        skippedDuplicates: result.skippedDuplicates,
        failures: [
          ...result.failures,
          for (final asset in [...result.imported, ...result.reused])
            AssetImportFailure(
              asset.originalName,
              AssetFailureCode.metadataSaveFailed,
            ),
        ],
        cancelled: result.cancelled,
      );
    }
    store.logDiagnostic(
      result.hasFailures ? 'import_partial' : 'import_done',
      'batch_import',
    );
    if (context.mounted && !result.cancelled) {
      midadSnack(
        context,
        'تم استيراد ${result.imported.length + result.reused.length}، '
        'تخطي ${result.skippedDuplicates.length}، '
        'فشل ${result.failures.length}'
        '${result.failures.isEmpty ? '' : ': ${result.failures.map((f) => '${f.filename} (${assetFailureMessage(f.code, actualBytes: f.actualBytes, maxBytes: f.maxBytes, validationCode: f.validation?.rejection, validationExtension: f.validation?.extension)})').join('؛ ')}'}',
      );
    }
    return result;
  }

  Future<void> openAsset(BuildContext context, ManagedAsset a) async {
    final f = await fileOf(a);
    if (!context.mounted) return;
    if (f == null) {
      midadSnack(
        context,
        'الملف مفقود أو غير قابل للقراءة، ويمكن إعادة ربطه أو تصدير بياناته.',
      );
      return;
    }
    if (a.isImage) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ImagePreviewScreen(asset: a, file: f),
        ),
      );
    } else if (a.kind == AssetKind.pdf || a.kind == AssetKind.epub) {
      // A digital-book file opened from the attachment list is still the
      // book's own file: open it through the book record so the saved
      // position and bookmarks restore and stay synchronized (FIX-01).
      // Only a file with no linked book opens as a standalone reader.
      final book = _bookForDigitalAsset(a);
      if (book != null) {
        await readBook(context, book, asset: a);
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => a.kind == AssetKind.pdf
              ? PdfReaderScreen(filePath: f.path, title: a.displayName)
              : EpubReaderScreen(filePath: f.path, title: a.displayName),
        ),
      );
    } else {
      // FIX-04: verify the managed copy streaming, then let Android's
      // CreateDocument picker copy it through a fixed-size buffer.
      // The whole attachment is never loaded into memory, however
      // large it is; cancellation and failure stay distinct.
      final availability = await service.verifyAsset(a);
      if (!context.mounted) return;
      if (availability == AssetAvailability.corrupt ||
          availability == AssetAvailability.missing) {
        midadSnack(
          context,
          'الملف المخزّن لا يطابق بصمته المسجلة، فلم يُصدَّر حتى لا تخرج نسخة تالفة. '
          'استعده من نسخة احتياطية ثم حاول مرة أخرى.',
        );
        return;
      }
      try {
        final result = await const SafExporter().saveFileStreaming(
          source: f,
          fileName: a.originalName,
          mimeType: a.mimeType.isEmpty
              ? 'application/octet-stream'
              : a.mimeType,
        );
        if (!context.mounted) return;
        midadSnack(
          context,
          result.isCancelled
              ? 'أُلغي التصدير'
              : 'تم حفظ الملف${result.displayName.isEmpty ? '' : ': ${result.displayName}'}',
        );
      } on SafExportException catch (e) {
        if (!context.mounted) return;
        midadSnack(
          context,
          e.partialMayRemain
              ? 'تعذر إكمال حفظ الملف، وقد تبقى نسخة غير مكتملة في المكان الذي اخترته؛ '
                    'احذفها ثم حاول مرة أخرى. لم يتغير الملف الأصلي داخل مداد.'
              : 'تعذر حفظ الملف، ولم يتغير الملف الأصلي داخل مداد.',
        );
      }
    }
  }

  Widget attachmentSection(
    BuildContext context,
    String type,
    String id,
    String title,
  ) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => FutureBuilder<Directory>(
      future: _root(),
      builder: (context, snapshot) => AttachmentSection(
        title: 'المرفقات',
        assets: forParent(type, id),
        fileResolver: (a) => _fileSync(snapshot.data, a),
        onPickImage: () => importFor(
          context,
          parentType: type,
          parentId: id,
          parentTitle: title,
          imagesOnly: true,
        ),
        onPickFile: () => importFor(
          context,
          parentType: type,
          parentId: id,
          parentTitle: title,
        ),
        onOpen: (a) => openAsset(context, a),
        onEditCaption: (a) => _rename(context, a),
        onRemove: (a) async {
          final ok = await confirmDialog(
            context,
            title: 'إزالة المرفق؟',
            body: 'ستزال علاقته بهذا السجل فقط، ولن يحذف الملف من المعرض أو من سجلات أخرى.',
            confirmLabel: 'إزالة الرابط',
          );
          if (!ok) return;
          final list = assets;
          list.firstWhere((e) => e.id == a.id).removeLink(type, id);
          await sync(list);
        },
      ),
    ),
  );

  Future<void> _rename(BuildContext context, ManagedAsset a) async {
    final name = TextEditingController(text: a.displayName);
    final caption = TextEditingController(text: a.caption);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('اسم الملف ووصفه'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'الاسم المعروض'),
            ),
            TextField(
              controller: caption,
              decoration: const InputDecoration(labelText: 'الوصف'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final list = assets;
    final item = list.firstWhere((e) => e.id == a.id);
    item.displayName = name.text.trim().isEmpty
        ? item.originalName
        : name.text.trim();
    item.caption = caption.text.trim();
    item.description = caption.text.trim();
    await sync(list);
  }

  Future<void> importDigitalBooks(BuildContext context) async {
    final result = await importFor(
      context,
      parentType: 'library',
      parentId: 'unlinked',
      parentTitle: 'استيراد كتاب رقمي',
      role: AssetRole.digitalBook,
    );
    final list = assets;
    for (final a in result.imported) {
      if (a.kind != AssetKind.pdf && a.kind != AssetKind.epub) continue;
      final title = a.originalName.replaceAll(
        RegExp(r'\.(pdf|epub)$', caseSensitive: false),
        '',
      );
      final book = Book(title: title, format: 'digital', digitalAssetId: a.id);
      final item = list.firstWhere((e) => e.id == a.id);
      item.removeLink('library', 'unlinked', role: AssetRole.digitalBook);
      item.addLink(
        AssetLink(
          parentType: 'book',
          parentId: book.id,
          parentTitle: book.title,
          role: AssetRole.digitalBook,
        ),
      );
      store.upsertBook(book);
    }
    await sync(list);
  }

  /// The book whose digital file [a] is, if any: matched by the book's own
  /// digital-asset id or by a digital-book link from the asset to the book.
  Book? _bookForDigitalAsset(ManagedAsset a) {
    for (final book in store.books) {
      if (book.digitalAssetId == a.id) return book;
    }
    for (final link in a.links) {
      if (link.parentType == 'book' && link.role == AssetRole.digitalBook) {
        final book = store.bookById(link.parentId);
        if (book != null) return book;
      }
    }
    return null;
  }

  Future<void> readBook(
    BuildContext context,
    Book book, {
    ManagedAsset? asset,
  }) async {
    // [asset] is the file the user actually opened; it also covers a book
    // linked to its file without digitalAssetId being set on the record.
    final a = asset ?? byId(book.digitalAssetId);
    if (a == null) {
      midadSnack(context, 'لا يوجد ملف رقمي مرتبط بهذا الكتاب.');
      return;
    }
    final f = await fileOf(a);
    if (f == null || !context.mounted) {
      if (context.mounted) {
        midadSnack(
          context,
          'ملف الكتاب مفقود، ولم يتغير موضع القراءة المحفوظ.',
        );
      }
      return;
    }
    final started = DateTime.now();
    if (a.kind == AssetKind.pdf) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(
            filePath: f.path,
            title: book.title,
            initialPage: book.pdfPage > 0 ? book.pdfPage : book.currentPage + 1,
            // Restore the bookmarks saved on the book record (FIX-01).
            initialBookmarks: PdfReaderBookmark.listFromBookBookmarks(
              book.bookmarks,
            ),
            onPageChanged: (page) {
              book.pdfPage = page;
              if (page > 0) book.currentPage = page - 1;
              book.lastOpenedAt = DateTime.now();
              store.upsertBook(book);
            },
            onBookmark: (b) {
              PdfReaderBookmark.upsertInBookBookmarks(book.bookmarks, b);
              store.upsertBook(book);
            },
            onBookmarkDeleted: (b) {
              PdfReaderBookmark.removeFromBookBookmarks(book.bookmarks, b);
              store.upsertBook(book);
            },
            onNote: (n) => _readerNote(
              book,
              selectedText: n.selectedText,
              comment: n.note,
              page: n.page,
              quote: n.isQuote,
            ),
          ),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EpubReaderScreen(
            filePath: f.path,
            title: book.title,
            initialLocation: book.epubLocation.isEmpty
                ? null
                : book.epubLocation,
            // Restore the bookmarks saved on the book record (FIX-01).
            initialBookmarks: EpubReaderBookmark.listFromBookBookmarks(
              book.bookmarks,
            ),
            onLocationChanged: (loc) {
              book.epubLocation = loc;
              book.lastOpenedAt = DateTime.now();
              store.upsertBook(book);
            },
            onBookmark: (b) {
              EpubReaderBookmark.upsertInBookBookmarks(book.bookmarks, b);
              store.upsertBook(book);
            },
            onBookmarkDeleted: (b) {
              EpubReaderBookmark.removeFromBookBookmarks(book.bookmarks, b);
              store.upsertBook(book);
            },
            onNote: (n) => _readerNote(
              book,
              selectedText: n.selectedText,
              comment: n.note,
              page: 0,
              quote: n.isQuote,
              location: n.location.toString(),
              chapterTitle: n.chapterTitle,
            ),
          ),
        ),
      );
    }
    final minutes = DateTime.now().difference(started).inMinutes;
    if (minutes > 0) {
      store.addSession(
        ReadingSession(
          bookId: book.id,
          bookTitle: book.title,
          startAt: started,
          endAt: DateTime.now(),
          minutes: minutes,
        ),
      );
    }
  }

  void _readerNote(
    Book book, {
    String? selectedText,
    required String comment,
    required int page,
    required bool quote,
    String location = '',
    String chapterTitle = '',
  }) {
    final selected = (selectedText ?? '').trim();
    final note = comment.trim();
    if (selected.isEmpty && note.isEmpty) return;
    final place = page > 0
        ? 'صفحة $page'
        : [
            if (chapterTitle.isNotEmpty) chapterTitle,
            if (location.isNotEmpty) 'الموضع $location',
          ].join(' — ');
    if (quote) {
      store.upsertQuote(
        Quote(
          text: selected.isEmpty ? note : selected,
          source: book.title,
          bookId: book.id,
          page: page,
          note: [
            if (selected.isNotEmpty && note.isNotEmpty) note,
            if (place.isNotEmpty) place,
          ].join('\n'),
        ),
      );
    } else {
      store.upsertNote(
        BookNote(
          bookId: book.id,
          page: page,
          text: [
            if (place.isNotEmpty) place,
            if (selected.isNotEmpty) selected,
            if (note.isNotEmpty && note != selected) note,
          ].join('\n'),
        ),
      );
    }
  }

  Future<void> chooseCover(BuildContext context, Book book) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('اختيار صورة غلاف'),
              onTap: () => Navigator.pop(c, 'image'),
            ),
            ListTile(
              leading: const Icon(Icons.collections_bookmark_outlined),
              title: const Text('أغلفة مداد الجاهزة'),
              onTap: () => Navigator.pop(c, 'bundled'),
            ),
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: const Text('الغلاف الافتراضي'),
              onTap: () => Navigator.pop(c, 'default'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == 'default') {
      book.coverAssetId = '';
      book.bundledCoverId = '';
      book.coverTransform = {};
      store.upsertBook(book);
      return;
    }
    if (choice == 'bundled') {
      final index = await showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('مكتبة أغلفة مداد'),
          content: Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < 6; i++)
                ChoiceChip(
                  label: Text('غلاف ${i + 1}'),
                  selected: book.coverColor == i,
                  onSelected: (_) => Navigator.pop(c, i),
                ),
            ],
          ),
        ),
      );
      if (index != null) {
        book.coverColor = index;
        book.bundledCoverId = 'midad-cover-v1-$index';
        book.coverAssetId = '';
        store.upsertBook(book);
      }
      return;
    }
    final result = await importFor(
      context,
      parentType: 'book',
      parentId: book.id,
      parentTitle: book.title,
      role: AssetRole.cover,
      imagesOnly: true,
      allowMultiple: false,
    );
    final a = [...result.imported, ...result.reused].firstOrNull;
    if (a == null || !context.mounted) return;
    final f = await fileOf(a);
    if (f == null || !context.mounted) return;
    final transform = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => CoverEditorScreen(
          imageFile: f,
          initialTransform: book.coverTransform,
        ),
      ),
    );
    if (transform == null) return;
    book.coverAssetId = a.id;
    book.bundledCoverId = '';
    book.coverTransform = transform;
    final list = assets;
    list.firstWhere((e) => e.id == a.id).transform = transform;
    await sync(list);
    store.upsertBook(book);
  }

  Widget coverWidget(Book book, {double width = 140}) {
    final asset = byId(book.coverAssetId);
    if (asset == null) {
      return BookCover(
        title: book.title,
        author: book.author,
        colorIndex: book.coverColor,
        width: width,
      );
    }
    return FutureBuilder<File?>(
      future: fileOf(asset),
      builder: (context, snap) {
        final file = snap.data;
        if (file == null) {
          return BookCover(
            title: book.title,
            author: book.author,
            colorIndex: book.coverColor,
            width: width,
          );
        }
        final scale = (book.coverTransform['scale'] as num?)?.toDouble() ?? 1;
        final turns =
            (book.coverTransform['quarterTurns'] as num?)?.toInt() ?? 0;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: width,
            height: width * 1.45,
            child: RotatedBox(
              quarterTurns: turns,
              child: Transform.scale(
                scale: scale,
                child: Image.file(
                  file,
                  fit: BoxFit.cover,
                  cacheWidth: 600,
                  errorBuilder: (_, _, _) => BookCover(
                    title: book.title,
                    colorIndex: book.coverColor,
                    width: width,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> openGallery(BuildContext context) async {
    Directory? root;
    try {
      root = await _root();
    } catch (_) {
      root = null;
    }
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => AssetGalleryScreen(
            assets: assets,
            fileResolver: (a) => _fileSync(root, a),
            onOpen: (a) => openAsset(context, a),
            onRename: (a) => _rename(context, a),
            onExport: (a) => openAsset(context, a),
            onImport: () => importFor(
              context,
              parentType: 'library',
              parentId: 'unlinked',
              parentTitle: 'مكتبة الملفات',
            ),
            onRemoveLink: (a, link) async {
              final list = assets;
              list
                  .firstWhere((e) => e.id == a.id)
                  .removeLink(link.parentType, link.parentId, role: link.role);
              await sync(list);
            },
            onDelete: (a) async {
              final list = assets;
              final item = list.firstWhere((e) => e.id == a.id);
              final moved = await service.deleteFile(item);
              list[list.indexOf(item)] = moved;
              await sync(list);
            },
            onRestore: (a) async {
              final list = assets;
              final item = list.firstWhere((e) => e.id == a.id);
              list[list.indexOf(item)] = await service.restoreFile(item);
              await sync(list);
            },
          ),
        ),
      ),
    );
  }

  Future<void> openStorage(BuildContext context) async {
    final stats = await service.storageStats(assets);
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('إدارة التخزين')),
          body: StorageDashboard(
            stats: stats,
            onOpenAsset: (a) => openAsset(context, a),
            onOpenGallery: () => openGallery(context),
            onClearCache: () async {
              final freed = await service.clearDerivedCache();
              if (context.mounted) {
                midadSnack(
                  context,
                  'تم مسح ملفات مؤقتة قابلة لإعادة الإنشاء: $freed بايت',
                );
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> exportPackage(
    BuildContext context, {
    required String name,
    required Map<String, dynamic> data,
    required List<ManagedAsset> included,
  }) async {
    try {
      // FIX-04: the package is built streaming by exportZipPackage,
      // then Android's CreateDocument picker copies the finished ZIP
      // through a fixed-size buffer. The whole package is never
      // loaded into memory; cancellation and failure stay distinct.
      final file = await service.exportZipPackage(
        assets: included,
        packageName: name,
        extraManifest: {'packageData': data, 'formatVersion': 1},
      );
      final result = await const SafExporter().saveFileStreaming(
        source: file,
        fileName: file.path.split('/').last,
        mimeType: 'application/zip',
      );
      if (!context.mounted) return;
      midadSnack(
        context,
        result.isCancelled
            ? 'أُلغي حفظ الحزمة'
            : 'تم حفظ الحزمة${result.displayName.isEmpty ? '' : ': ${result.displayName}'}',
      );
    } on SafExportException catch (e) {
      if (!context.mounted) return;
      midadSnack(
        context,
        e.partialMayRemain
            ? 'تعذر إكمال حفظ الحزمة، وقد تبقى نسخة غير مكتملة في المكان الذي اخترته؛ '
                  'احذفها ثم حاول مرة أخرى. لم تتغير بيانات مداد.'
            : 'تعذر حفظ الحزمة، ولم تتغير بيانات مداد.',
      );
    } on AssetExportCancelled {
      if (!context.mounted) return;
      midadSnack(context, 'أُلغي حفظ الحزمة');
    } catch (_) {
      if (!context.mounted) return;
      midadSnack(context, 'تعذر إعداد الحزمة أو حفظها، ولم تتغير بيانات مداد.');
    }
  }

  Future<void> fullBackup(BuildContext context) => exportPackage(
    context,
    name: 'midad-full-backup',
    data: {'backup': jsonDecode(store.exportJson())},
    included: assets.where((a) => !a.isDeleted).toList(),
  );

  Future<void> restorePackage(BuildContext context) async {
    // Item 3-9: pick by path and stream the package from disk; the
    // whole ZIP is never loaded into memory.
    final picked = await filePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      withData: false,
    );
    final packagePath = picked?.files.firstOrNull?.path;
    if (packagePath == null) return;
    PackageRestoreReader? reader;

    Directory? staging;
    final installed = <({File target, File? backup})>[];
    String? safetyJson;
    var importAttempted = false;
    var rollbackOk = true;
    var missingCount = 0;

    try {
      reader = PackageRestoreReader.open(packagePath);
      final manifest = reader.manifest();
      if (manifest == null) throw const FormatException('manifest');
      final backup = (manifest['packageData'] as Map?)?['backup'];
      if (backup is! Map) throw const FormatException('backup');
      final backupJson = jsonEncode(backup);
      if (store.previewBackup(backupJson) == null) {
        throw const FormatException('backup validation');
      }

      final manifestAssets = (manifest['assets'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final missingIds = (manifest['missingAssetIds'] as List? ?? const [])
          .map((e) => '$e')
          .toSet();
      missingCount = missingIds.length;

      final backupAssets = (backup['assets'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final backupIds = backupAssets.map((a) => '${a['id'] ?? ''}').toSet();
      final expectedIds = backupAssets
          .where(
            (a) =>
                a['deletedAt'] == null &&
                '${a['relativePath'] ?? ''}'.isNotEmpty &&
                '${a['assetClass'] ?? 'user'}' != 'bundled',
          )
          .map((a) => '${a['id'] ?? ''}')
          .toSet();
      final manifestIds = manifestAssets.map((a) => '${a['id'] ?? ''}').toSet();
      if (manifestIds.length != manifestAssets.length ||
          manifestIds.any((id) => id.isEmpty || !backupIds.contains(id)) ||
          expectedIds.any(
            (id) => !manifestIds.contains(id) && !missingIds.contains(id),
          )) {
        throw const FormatException('asset manifest mismatch');
      }

      final root = await _root();
      staging = Directory(
        '${root.path}/tmp/restore-${DateTime.now().microsecondsSinceEpoch}',
      );
      await staging.create(recursive: true);
      final backupDir = Directory('${staging.path}/replaced');
      await backupDir.create(recursive: true);

      // Validate and stage every binary before touching live files/data.
      final staged = <({File stagedFile, File target})>[];
      final seenPaths = <String>{};
      for (final asset in manifestAssets) {
        final relativePath = '${asset['relativePath'] ?? ''}';
        final packagePath = '${asset['packagePath'] ?? ''}';
        if (!_isSafeAssetPath(relativePath) ||
            !packagePath.startsWith('files/') ||
            packagePath.contains('..') ||
            !seenPaths.add(relativePath)) {
          throw const FormatException('unsafe asset path');
        }
        final entry = reader.entry(packagePath);
        if (entry == null || !entry.isFile) {
          throw const FormatException('missing package file');
        }
        final expectedSize = asset['sizeBytes'];
        if (expectedSize is num && expectedSize.toInt() != entry.size) {
          throw const FormatException('asset size mismatch');
        }
        // Decompress straight to the staged file and hash it streaming;
        // the attachment bytes never enter memory as one list.
        final stagedFile = File('${staging.path}/$relativePath');
        final extracted = await reader.extractTo(entry, stagedFile);
        final expectedHash = '${asset['sha256'] ?? ''}'.toLowerCase();
        if (expectedHash.isNotEmpty && extracted.sha256 != expectedHash) {
          throw const FormatException('asset checksum mismatch');
        }
        staged.add((
          stagedFile: stagedFile,
          target: File('${root.path}/$relativePath'),
        ));
      }

      safetyJson = store.exportJson();

      // Install binaries, preserving every overwritten live file for rollback.
      for (var i = 0; i < staged.length; i++) {
        final item = staged[i];
        await item.target.parent.create(recursive: true);
        File? replaced;
        if (await item.target.exists()) {
          replaced = File('${backupDir.path}/$i');
          await item.target.rename(replaced.path);
        }
        installed.add((target: item.target, backup: replaced));
        await item.stagedFile.rename(item.target.path);
      }

      importAttempted = true;
      final ok = await store.importJsonSafe(backupJson);
      if (!ok) throw StateError('backup import failed');

      try {
        await staging.delete(recursive: true);
      } catch (_) {
        // The restore itself is complete; derived staging cleanup is safe
        // to retry from storage management and must not undo the restore.
      }
      store.logDiagnostic('restore_package_done', 'restore');
      if (context.mounted) {
        midadSnack(
          context,
          missingCount == 0
              ? 'تمت استعادة النسخة الكاملة والملفات'
              : 'تمت الاستعادة، لكن $missingCount ملفًا كان مفقودًا أصلًا من الحزمة',
        );
      }
    } catch (_) {
      if (importAttempted && safetyJson != null) {
        try {
          rollbackOk = await store.importJsonSafe(safetyJson);
        } catch (_) {
          rollbackOk = false;
        }
      }
      for (final item in installed.reversed) {
        try {
          if (await item.target.exists()) await item.target.delete();
          final backup = item.backup;
          if (backup != null && await backup.exists()) {
            await backup.rename(item.target.path);
          }
        } catch (_) {
          rollbackOk = false;
        }
      }
      if (rollbackOk && staging != null) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
      store.logDiagnostic('restore_package_failed', 'restore');
      if (context.mounted) {
        midadSnack(
          context,
          rollbackOk
              ? 'تعذر التحقق من حزمة الاستعادة، ولم تتغير البيانات الحالية.'
              : 'تعذرت الاستعادة والتراجع الكامل؛ احتفظ مداد بملفات الاسترداد المؤقتة للمراجعة.',
        );
      }
    } finally {
      try {
        await reader?.close();
      } catch (_) {}
    }
  }

  Future<void> openDiagnostics(BuildContext context) async {
    final log = DiagnosticLog();
    for (final e in store.diagnostics.reversed) {
      log.record(
        '${e['code'] ?? 'event'}',
        operationId: '${e['operation'] ?? ''}',
        at: DateTime.tryParse('${e['at']}'),
      );
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DiagnosticsScreen(log: log)),
    );
  }

  Future<void> openHistory(
    BuildContext context,
    String type,
    String id,
    void Function(Map<String, dynamic>) restore,
  ) async {
    final versions = store.contentVersions
        .where((v) => v['recordType'] == type && v['recordId'] == id)
        .map(
          (v) => ContentVersion(
            id: '${v['id']}',
            recordKind: type,
            recordId: id,
            title: '${(v['payload'] as Map?)?['title'] ?? ''}',
            body:
                '${(v['payload'] as Map?)?['body'] ?? (v['payload'] as Map?)?['text'] ?? ''}',
            createdAt: DateTime.tryParse('${v['at']}') ?? DateTime.now(),
            reason: ContentVersionReason.manualRestorePoint,
          ),
        )
        .toList();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VersionHistoryScreen(
          versions: versions,
          onRestore: (v) async {
            final raw = store.contentVersions.firstWhere(
              (e) => e['id'] == v.id,
            );
            restore(Map<String, dynamic>.from(raw['payload'] as Map));
          },
          onClearHistory: () async {
            store.contentVersions.removeWhere(
              (e) => e['recordType'] == type && e['recordId'] == id,
            );
            store.touch();
          },
        ),
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
