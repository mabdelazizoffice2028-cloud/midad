import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:xml/xml.dart';

import 'reader_models.dart';

/// Safe, offline EPUB parser (BRD v1.4 §5.7.1–§5.7.2).
///
/// Reads the container, package document (OPF), spine, EPUB 3 navigation
/// document or EPUB 2 NCX, chapter XHTML and embedded images. Nothing from
/// the file is executed: scripts/styles are dropped, only text blocks and
/// magic-byte-validated images survive. Archive paths are normalised and
/// anything escaping the archive root, absolute paths and symlinks are
/// rejected. Size/entry limits bound memory on low-end devices, and
/// DRM-protected books are reported in Arabic, never bypassed.
class EpubParser {
  const EpubParser();

  /// Compressed file ceiling accepted for parsing.
  static const maxFileBytes = 200 * 1024 * 1024;

  /// Total uncompressed ceiling across all archive entries.
  static const maxTotalUncompressedBytes = 512 * 1024 * 1024;
  static const maxEntries = 10000;

  /// Single-entry ceilings, checked from the zip directory before any
  /// decompression of that entry happens.
  static const maxTextEntryBytes = 32 * 1024 * 1024;
  static const maxImageEntryBytes = 32 * 1024 * 1024;
  static const maxImagesBytes = 128 * 1024 * 1024;

  static const _fontObfuscationAlgorithms = {
    'http://www.idpf.org/2008/embedding',
    'http://ns.adobe.com/pdf/enc#RC',
  };

  /// Parses [path] off the UI isolate so a large book cannot freeze the
  /// reading screen. Throws [EpubParseException] with an Arabic message.
  Future<EpubBook> parseFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const EpubParseException(
        EpubErrorKind.fileNotFound,
        'ملف الكتاب غير موجود على الجهاز. ربما حُذف أو نُقل من مكانه، ولم يتغيّر موضع قراءتك المحفوظ.',
      );
    }
    final length = await file.length();
    if (length > maxFileBytes) {
      throw const EpubParseException(
        EpubErrorKind.tooLarge,
        'حجم ملف EPUB أكبر من الحد الآمن للفتح داخل مداد. جرّب نسخة أصغر من الكتاب.',
      );
    }
    final bytes = await file.readAsBytes();
    return Isolate.run(() => const EpubParser().parseBytes(bytes));
  }

  /// Parses EPUB [bytes] synchronously. Kept public for tests and for
  /// callers that already hold the bytes.
  EpubBook parseBytes(Uint8List bytes) {
    if (bytes.length > maxFileBytes) {
      throw const EpubParseException(
        EpubErrorKind.tooLarge,
        'حجم ملف EPUB أكبر من الحد الآمن للفتح داخل مداد. جرّب نسخة أصغر من الكتاب.',
      );
    }
    final archive = _decodeArchive(bytes);
    final entries = _indexEntries(archive);
    _checkDrm(entries);

    final mimetype = entries['mimetype'];
    if (mimetype != null) {
      final value = _readText(mimetype, limit: 1024).trim();
      if (value != 'application/epub+zip') {
        throw const EpubParseException(
          EpubErrorKind.malformed,
          'هذا الملف ليس كتاب EPUB سليمًا؛ نوعه الداخلي غير مطابق لصيغة EPUB.',
        );
      }
    }

    final container = entries['META-INF/container.xml'];
    if (container == null) {
      throw const EpubParseException(
        EpubErrorKind.malformed,
        'كتاب EPUB ناقص؛ لا يوجد ملف الحاوية الذي يدل على محتوى الكتاب.',
      );
    }
    final opfPath = _rootFilePath(_readText(container));
    final opfEntry = entries[opfPath];
    if (opfEntry == null) {
      throw const EpubParseException(
        EpubErrorKind.malformed,
        'كتاب EPUB ناقص؛ ملف وصف الكتاب المشار إليه غير موجود داخل الملف.',
      );
    }
    final opfDir = _dirOf(opfPath);
    final opf = _parseXml(_readText(opfEntry), 'ملف وصف الكتاب');

    final metadata = _metadata(opf);
    final manifest = _manifest(opf, opfDir);
    final spine = _spine(opf);
    if (spine.itemIds.isEmpty) {
      throw const EpubParseException(
        EpubErrorKind.malformed,
        'كتاب EPUB لا يحتوي فصولًا قابلة للقراءة في ترتيب القراءة.',
      );
    }

    final bookRtl = spine.rtl ?? _languageIsRtl(metadata.language);
    final images = <String, EpubImage>{};
    var imagesBytes = 0;

    EpubImage? loadImage(String path, String? declaredType) {
      final cached = images[path];
      if (cached != null) return cached;
      final entry = entries[path];
      if (entry == null) return null;
      if (entry.size > maxImageEntryBytes ||
          imagesBytes + entry.size > maxImagesBytes) {
        return null; // Oversized image is skipped, the text still reads.
      }
      final data = _readBytes(entry);
      final type = _sniffImageType(data) ?? declaredType;
      if (type == null || !_isSupportedImageType(type)) return null;
      if (type != 'image/svg+xml' && _sniffImageType(data) != type) {
        return null; // Declared type does not match the actual bytes.
      }
      imagesBytes += data.length;
      final image = EpubImage(path: path, bytes: data, mediaType: type);
      images[path] = image;
      return image;
    }

    final chapters = <EpubChapter>[];
    final chapterIndexByHref = <String, int>{};
    for (final id in spine.itemIds) {
      final item = manifest[id];
      if (item == null) continue;
      // The EPUB 3 navigation document is a table of contents, not a
      // chapter, even when a publisher also lists it in the spine.
      if (item.properties.contains('nav')) continue;
      if (!_isChapterMediaType(item.mediaType)) continue;
      final entry = entries[item.href];
      if (entry == null) continue;
      final chapter = _parseChapter(
        index: chapters.length,
        id: id,
        href: item.href,
        source: _readText(entry),
        bookRtl: bookRtl,
        loadImage: (src) {
          final resolved = _resolveHref(item.href, src);
          if (resolved == null) return null;
          final declared = manifest.values
              .where((m) => m.href == resolved)
              .map((m) => m.mediaType)
              .firstOrNull;
          return loadImage(resolved, declared)?.path;
        },
      );
      chapterIndexByHref[item.href] = chapter.index;
      chapters.add(chapter);
    }
    if (chapters.isEmpty) {
      throw const EpubParseException(
        EpubErrorKind.unsupported,
        'لم يتمكن مداد من العثور على فصول نصية قابلة للقراءة داخل هذا الكتاب.',
      );
    }

    final toc = _tableOfContents(
      opf: opf,
      manifest: manifest,
      spineTocId: spine.tocId,
      entries: entries,
      chapterIndexByHref: chapterIndexByHref,
    );

    // Fill chapter titles from the TOC when the chapter itself had none.
    final titled = [
      for (final chapter in chapters)
        if (chapter.title.isNotEmpty)
          chapter
        else
          EpubChapter(
            index: chapter.index,
            id: chapter.id,
            href: chapter.href,
            title:
                toc
                    .where((t) => t.chapterIndex == chapter.index)
                    .map((t) => t.title)
                    .firstOrNull ??
                'الفصل ${chapter.index + 1}',
            blocks: chapter.blocks,
            isRtl: chapter.isRtl,
          ),
    ];

    String? coverPath;
    final coverId = metadata.coverId;
    if (coverId != null && manifest[coverId] != null) {
      coverPath = loadImage(
        manifest[coverId]!.href,
        manifest[coverId]!.mediaType,
      )?.path;
    }
    coverPath ??= manifest.values
        .where((m) => m.properties.contains('cover-image'))
        .map((m) => loadImage(m.href, m.mediaType)?.path)
        .whereType<String>()
        .firstOrNull;

    return EpubBook(
      title: metadata.title ?? 'كتاب رقمي',
      author: metadata.author,
      language: metadata.language,
      chapters: titled,
      toc: toc,
      images: images,
      isRtl: bookRtl,
      coverImagePath: coverPath,
    );
  }

  // ---------------------------------------------------------------- archive

  Archive _decodeArchive(Uint8List bytes) {
    try {
      return ZipDecoder().decodeBytes(bytes);
    } on ArchivePasswordException {
      throw const EpubParseException(
        EpubErrorKind.drmProtected,
        'هذا الكتاب محمي بكلمة مرور أو بنظام حماية DRM، ولا يستطيع مداد فتحه ولا يتجاوز الحماية.',
      );
    } catch (_) {
      throw const EpubParseException(
        EpubErrorKind.malformed,
        'تعذّر فتح الملف؛ يبدو أنه تالف أو ليس كتاب EPUB سليمًا.',
      );
    }
  }

  /// Validates and indexes entries by normalised path. Rejects traversal,
  /// absolute paths, symlinks and zip-bomb sized archives before any entry
  /// content is decompressed.
  Map<String, ArchiveFile> _indexEntries(Archive archive) {
    if (archive.length > maxEntries) {
      throw const EpubParseException(
        EpubErrorKind.tooLarge,
        'يحتوي ملف EPUB على عدد ملفات داخلية أكبر من الحد الآمن للفتح.',
      );
    }
    final entries = <String, ArchiveFile>{};
    var total = 0;
    for (final entry in archive) {
      if (entry.isDirectory) continue;
      if (entry.isSymbolicLink) {
        throw const EpubParseException(
          EpubErrorKind.unsafeArchive,
          'يحتوي ملف EPUB على روابط داخلية غير آمنة، لذلك لم يفتحه مداد.',
        );
      }
      final path = _normaliseArchivePath(entry.name);
      if (path == null) {
        throw const EpubParseException(
          EpubErrorKind.unsafeArchive,
          'يحتوي ملف EPUB على مسارات داخلية غير آمنة، لذلك لم يفتحه مداد.',
        );
      }
      total += entry.size;
      if (total > maxTotalUncompressedBytes) {
        throw const EpubParseException(
          EpubErrorKind.tooLarge,
          'حجم محتوى EPUB بعد فك الضغط أكبر من الحد الآمن للفتح داخل مداد.',
        );
      }
      entries.putIfAbsent(path, () => entry);
    }
    return entries;
  }

  void _checkDrm(Map<String, ArchiveFile> entries) {
    const rightsFiles = {
      'META-INF/rights.xml',
      'META-INF/license.lcpl',
      'META-INF/licence.lcpl',
    };
    if (entries.keys.any(rightsFiles.contains)) {
      throw const EpubParseException(
        EpubErrorKind.drmProtected,
        'هذا الكتاب محمي بنظام DRM، ولا يستطيع مداد فتحه ولا يتجاوز الحماية. افتحه بالتطبيق المصرّح له من الناشر.',
      );
    }
    final encryption = entries['META-INF/encryption.xml'];
    if (encryption == null) return;
    XmlDocument doc;
    try {
      doc = XmlDocument.parse(_readText(encryption));
    } catch (_) {
      throw const EpubParseException(
        EpubErrorKind.drmProtected,
        'هذا الكتاب يحتوي بيانات تشفير لا يستطيع مداد التحقق منها، لذلك لم يفتحه.',
      );
    }
    for (final method in doc.findAllElements(
      'EncryptionMethod',
      namespaceUri: '*',
    )) {
      final algorithm = method.getAttribute('Algorithm') ?? '';
      if (!_fontObfuscationAlgorithms.contains(algorithm)) {
        throw const EpubParseException(
          EpubErrorKind.drmProtected,
          'هذا الكتاب محمي بنظام DRM، ولا يستطيع مداد فتحه ولا يتجاوز الحماية. افتحه بالتطبيق المصرّح له من الناشر.',
        );
      }
    }
  }

  Uint8List _readBytes(ArchiveFile entry) {
    try {
      return entry.content;
    } on ArchivePasswordException {
      throw const EpubParseException(
        EpubErrorKind.drmProtected,
        'هذا الكتاب محمي بكلمة مرور أو بنظام حماية DRM، ولا يستطيع مداد فتحه ولا يتجاوز الحماية.',
      );
    } catch (_) {
      throw const EpubParseException(
        EpubErrorKind.malformed,
        'تعذّر قراءة جزء من كتاب EPUB؛ يبدو أن الملف تالف.',
      );
    }
  }

  String _readText(ArchiveFile entry, {int limit = maxTextEntryBytes}) {
    if (entry.size > limit) {
      throw const EpubParseException(
        EpubErrorKind.tooLarge,
        'يحتوي كتاب EPUB على جزء نصي أكبر من الحد الآمن للفتح داخل مداد.',
      );
    }
    final bytes = _readBytes(entry);
    // utf8.decode with allowMalformed keeps a slightly damaged chapter
    // readable instead of failing the whole book.
    return utf8.decode(bytes, allowMalformed: true).replaceFirst('﻿', '');
  }

  XmlDocument _parseXml(String source, String what) {
    try {
      return XmlDocument.parse(source);
    } catch (_) {
      throw EpubParseException(
        EpubErrorKind.malformed,
        'كتاب EPUB تالف؛ تعذّرت قراءة $what داخل الملف.',
      );
    }
  }

  // ------------------------------------------------------------------- OPF

  String _rootFilePath(String containerXml) {
    final doc = _parseXml(containerXml, 'ملف الحاوية');
    for (final root in doc.findAllElements('rootfile', namespaceUri: '*')) {
      final fullPath = root.getAttribute('full-path');
      if (fullPath == null || fullPath.isEmpty) continue;
      final path = _normaliseArchivePath(Uri.decodeFull(fullPath));
      if (path != null) return path;
    }
    throw const EpubParseException(
      EpubErrorKind.malformed,
      'كتاب EPUB ناقص؛ ملف الحاوية لا يدل على ملف وصف الكتاب.',
    );
  }

  _Metadata _metadata(XmlDocument opf) {
    String? firstText(String localName) {
      for (final e in opf.findAllElements(localName, namespaceUri: '*')) {
        final text = e.innerText.trim();
        if (text.isNotEmpty) return text;
      }
      return null;
    }

    String? coverId;
    for (final meta in opf.findAllElements('meta', namespaceUri: '*')) {
      if (meta.getAttribute('name') == 'cover') {
        coverId = meta.getAttribute('content');
      }
    }
    return _Metadata(
      title: firstText('title'),
      author: firstText('creator'),
      language: firstText('language'),
      coverId: coverId,
    );
  }

  Map<String, _ManifestItem> _manifest(XmlDocument opf, String opfDir) {
    final items = <String, _ManifestItem>{};
    for (final item in opf.findAllElements('item', namespaceUri: '*')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id == null || href == null) continue;
      final resolved = _resolveHref(opfDir.isEmpty ? '' : '$opfDir/', href);
      if (resolved == null) continue;
      items[id] = _ManifestItem(
        id: id,
        href: resolved,
        mediaType: (item.getAttribute('media-type') ?? '').toLowerCase(),
        properties: (item.getAttribute('properties') ?? '')
            .split(RegExp(r'\s+'))
            .where((p) => p.isNotEmpty)
            .toSet(),
      );
    }
    return items;
  }

  _Spine _spine(XmlDocument opf) {
    final spine = opf.findAllElements('spine', namespaceUri: '*').firstOrNull;
    if (spine == null) return const _Spine(itemIds: []);
    final direction = spine.getAttribute('page-progression-direction');
    final ids = <String>[];
    for (final ref in spine.findElements('itemref', namespaceUri: '*')) {
      if (ref.getAttribute('linear') == 'no') continue;
      final idref = ref.getAttribute('idref');
      if (idref != null) ids.add(idref);
    }
    return _Spine(
      itemIds: ids,
      tocId: spine.getAttribute('toc'),
      rtl: direction == 'rtl' ? true : (direction == 'ltr' ? false : null),
    );
  }

  // ------------------------------------------------------------------- TOC

  List<EpubTocEntry> _tableOfContents({
    required XmlDocument opf,
    required Map<String, _ManifestItem> manifest,
    required String? spineTocId,
    required Map<String, ArchiveFile> entries,
    required Map<String, int> chapterIndexByHref,
  }) {
    EpubTocEntry entry(String title, String baseHref, String href, int depth) {
      final hash = href.indexOf('#');
      final fragment = hash >= 0 ? href.substring(hash + 1) : null;
      final resolved = _resolveHref(baseHref, href) ?? '';
      return EpubTocEntry(
        title: title,
        href: resolved,
        depth: depth,
        chapterIndex: chapterIndexByHref[resolved],
        fragment: (fragment == null || fragment.isEmpty)
            ? null
            : Uri.decodeComponent(fragment),
      );
    }

    // EPUB 3 navigation document.
    final navItem = manifest.values
        .where((m) => m.properties.contains('nav'))
        .firstOrNull;
    if (navItem != null && entries[navItem.href] != null) {
      final doc = html_parser.parse(_readText(entries[navItem.href]!));
      final navs = doc.querySelectorAll('nav');
      dom.Element? tocNav;
      for (final nav in navs) {
        final type =
            nav.attributes['epub:type'] ?? nav.attributes['type'] ?? '';
        if (type.contains('toc')) {
          tocNav = nav;
          break;
        }
      }
      tocNav ??= navs.firstOrNull;
      if (tocNav != null) {
        final result = <EpubTocEntry>[];
        void walk(dom.Element list, int depth) {
          for (final li in list.children.where((c) => c.localName == 'li')) {
            final anchor = li.children
                .where((c) => c.localName == 'a')
                .firstOrNull;
            final href = anchor?.attributes['href'];
            final title = _cleanText(anchor?.text ?? '');
            if (anchor != null && href != null && title.isNotEmpty) {
              result.add(entry(title, navItem.href, href, depth));
            }
            for (final sub in li.children.where(
              (c) => c.localName == 'ol' || c.localName == 'ul',
            )) {
              walk(sub, depth + 1);
            }
          }
        }

        for (final list in tocNav.querySelectorAll('ol, ul')) {
          // Only start from top-level lists; walk() recurses into nested.
          if (list.parent?.localName != 'li') walk(list, 0);
        }
        if (result.isNotEmpty) return result;
      }
    }

    // EPUB 2 NCX.
    final ncxItem =
        (spineTocId == null ? null : manifest[spineTocId]) ??
        manifest.values
            .where((m) => m.mediaType == 'application/x-dtbncx+xml')
            .firstOrNull;
    if (ncxItem != null && entries[ncxItem.href] != null) {
      final doc = _parseXml(_readText(entries[ncxItem.href]!), 'فهرس الكتاب');
      final result = <EpubTocEntry>[];
      void walk(XmlElement parent, int depth) {
        for (final point in parent.findElements(
          'navPoint',
          namespaceUri: '*',
        )) {
          final label = point
              .findElements('navLabel', namespaceUri: '*')
              .firstOrNull
              ?.findElements('text', namespaceUri: '*')
              .firstOrNull
              ?.innerText;
          final src = point
              .findElements('content', namespaceUri: '*')
              .firstOrNull
              ?.getAttribute('src');
          final title = _cleanText(label ?? '');
          if (src != null && title.isNotEmpty) {
            result.add(entry(title, ncxItem.href, src, depth));
          }
          walk(point, depth + 1);
        }
      }

      final navMap = doc
          .findAllElements('navMap', namespaceUri: '*')
          .firstOrNull;
      if (navMap != null) walk(navMap, 0);
      if (result.isNotEmpty) return result;
    }
    return const [];
  }

  // --------------------------------------------------------------- chapters

  EpubChapter _parseChapter({
    required int index,
    required String id,
    required String href,
    required String source,
    required bool bookRtl,
    required String? Function(String src) loadImage,
  }) {
    final doc = html_parser.parse(source);
    final title = _cleanText(doc.querySelector('title')?.text ?? '')
        .ifEmpty(_cleanText(doc.querySelector('h1, h2')?.text ?? ''));
    final dirAttr =
        doc.documentElement?.attributes['dir'] ?? doc.body?.attributes['dir'];
    final blocks = <EpubBlock>[];
    final body = doc.body;
    if (body != null) {
      _walkBlocks(body, blocks, loadImage);
    }
    return EpubChapter(
      index: index,
      id: id,
      href: href,
      title: title,
      blocks: blocks,
      isRtl: dirAttr == 'rtl' ? true : (dirAttr == 'ltr' ? false : bookRtl),
    );
  }

  static const _skippedTags = {
    'script',
    'style',
    'head',
    'noscript',
    'iframe',
    'object',
    'embed',
    'form',
    'button',
    'input',
    'select',
    'textarea',
    'audio',
    'video',
    'canvas',
  };
  static const _headingLevels = {
    'h1': 1,
    'h2': 2,
    'h3': 3,
    'h4': 4,
    'h5': 5,
    'h6': 6,
  };

  void _walkBlocks(
    dom.Element element,
    List<EpubBlock> blocks,
    String? Function(String src) loadImage,
  ) {
    for (final node in element.nodes) {
      if (node is dom.Text) {
        final text = _cleanText(node.text);
        // Bare text directly inside a container (not wrapped in <p>).
        if (text.isNotEmpty &&
            const {
              'body',
              'div',
              'section',
              'article',
              'main',
              'span',
              'a',
              'em',
              'strong',
              'b',
              'i',
              'small',
              'figcaption',
              'caption',
              'dt',
              'dd',
            }.contains(element.localName)) {
          blocks.add(EpubBlock(type: EpubBlockType.paragraph, text: text));
        }
        continue;
      }
      if (node is! dom.Element) continue;
      final tag = node.localName ?? '';
      if (_skippedTags.contains(tag)) continue;
      final anchorId = node.id.isEmpty ? null : node.id;

      if (tag == 'img' || tag == 'image') {
        final src =
            node.attributes['src'] ??
            node.attributes['xlink:href'] ??
            node.attributes['href'];
        if (src != null && !src.startsWith('data:')) {
          final path = loadImage(src);
          if (path != null) {
            blocks.add(
              EpubBlock(
                type: EpubBlockType.image,
                imagePath: path,
                altText: _cleanText(node.attributes['alt'] ?? ''),
                anchorId: anchorId,
              ),
            );
          }
        }
        continue;
      }
      if (tag == 'hr') {
        blocks.add(
          EpubBlock(type: EpubBlockType.separator, anchorId: anchorId),
        );
        continue;
      }
      final heading = _headingLevels[tag];
      if (heading != null) {
        final text = _cleanText(node.text);
        if (text.isNotEmpty) {
          blocks.add(
            EpubBlock(
              type: EpubBlockType.heading,
              text: text,
              level: heading,
              anchorId: anchorId ?? _descendantAnchor(node),
            ),
          );
        }
        continue;
      }
      if (tag == 'p' || tag == 'li' || tag == 'blockquote' || tag == 'pre') {
        final text = _cleanText(node.text);
        if (text.isNotEmpty) {
          blocks.add(
            EpubBlock(
              type: switch (tag) {
                'li' => EpubBlockType.listItem,
                'blockquote' => EpubBlockType.quote,
                _ => EpubBlockType.paragraph,
              },
              text: text,
              anchorId: anchorId ?? _descendantAnchor(node),
            ),
          );
        }
        // Images nested in a paragraph keep their place after its text.
        for (final img in node.querySelectorAll('img, image')) {
          _walkBlocks(_singleChildWrapper(img), blocks, loadImage);
        }
        continue;
      }
      if (tag == 'tr') {
        final text = _cleanText(
          node.children.map((c) => _cleanText(c.text)).join('  '),
        );
        if (text.isNotEmpty) {
          blocks.add(
            EpubBlock(
              type: EpubBlockType.paragraph,
              text: text,
              anchorId: anchorId,
            ),
          );
        }
        continue;
      }
      _walkBlocks(node, blocks, loadImage);
    }
  }

  /// Wraps [img] so [_walkBlocks] can visit it as a child node.
  dom.Element _singleChildWrapper(dom.Element img) {
    final wrapper = dom.Element.tag('div');
    wrapper.append(img.clone(true));
    return wrapper;
  }

  String? _descendantAnchor(dom.Element element) {
    for (final a in element.querySelectorAll('[id]')) {
      if (a.id.isNotEmpty) return a.id;
    }
    return null;
  }

  // ---------------------------------------------------------------- helpers

  bool _isChapterMediaType(String mediaType) =>
      mediaType == 'application/xhtml+xml' ||
      mediaType == 'text/html' ||
      mediaType.isEmpty;

  bool _isSupportedImageType(String mediaType) => const {
    'image/jpeg',
    'image/png',
    'image/gif',
    'image/webp',
    'image/svg+xml',
  }.contains(mediaType);

  /// Magic-byte sniffing so a mislabelled or hostile entry is never handed
  /// to the image decoder as something it is not.
  String? _sniffImageType(Uint8List b) {
    if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (b.length >= 8 &&
        b[0] == 0x89 &&
        b[1] == 0x50 &&
        b[2] == 0x4E &&
        b[3] == 0x47) {
      return 'image/png';
    }
    if (b.length >= 6 &&
        b[0] == 0x47 &&
        b[1] == 0x49 &&
        b[2] == 0x46 &&
        b[3] == 0x38) {
      return 'image/gif';
    }
    if (b.length >= 12 &&
        b[0] == 0x52 &&
        b[1] == 0x49 &&
        b[2] == 0x46 &&
        b[3] == 0x46 &&
        b[8] == 0x57 &&
        b[9] == 0x45 &&
        b[10] == 0x42 &&
        b[11] == 0x50) {
      return 'image/webp';
    }
    final head = utf8
        .decode(b.take(512).toList(), allowMalformed: true)
        .trimLeft();
    if ((head.startsWith('<svg') || head.startsWith('<?xml')) &&
        head.contains('<svg')) {
      // SVG is never rendered as markup; reported only, shown as a
      // placeholder with its alt text.
      return 'image/svg+xml';
    }
    return null;
  }

  bool _languageIsRtl(String? language) {
    if (language == null) return false;
    final code = language.toLowerCase().split(RegExp('[-_]')).first;
    return const {'ar', 'he', 'fa', 'ur', 'ps', 'yi', 'dv'}.contains(code);
  }

  String _dirOf(String path) {
    final slash = path.lastIndexOf('/');
    return slash < 0 ? '' : path.substring(0, slash);
  }

  /// Normalises an archive entry name, or returns null when it is absolute,
  /// carries a drive/UNC prefix, or escapes the archive root.
  String? _normaliseArchivePath(String raw) {
    var path = raw.replaceAll('\\', '/');
    if (path.startsWith('/') || RegExp(r'^[a-zA-Z]:').hasMatch(path)) {
      return null;
    }
    final segments = <String>[];
    for (final segment in path.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (segments.isEmpty) return null;
        segments.removeLast();
      } else {
        segments.add(segment);
      }
    }
    if (segments.isEmpty) return null;
    path = segments.join('/');
    return path;
  }

  /// Resolves [href] relative to the document at [baseHref] inside the
  /// archive. External URLs and root-escaping paths resolve to null.
  String? _resolveHref(String baseHref, String href) {
    var target = href.trim();
    if (target.isEmpty) return null;
    if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(target) ||
        target.startsWith('//')) {
      return null; // External or scheme URL: never fetched, never followed.
    }
    final hash = target.indexOf('#');
    if (hash >= 0) target = target.substring(0, hash);
    final query = target.indexOf('?');
    if (query >= 0) target = target.substring(0, query);
    if (target.isEmpty) {
      return _normaliseArchivePath(baseHref);
    }
    try {
      target = Uri.decodeFull(target);
    } catch (_) {
      return null;
    }
    if (target.startsWith('/')) {
      return _normaliseArchivePath(target.substring(1));
    }
    final baseDir = baseHref.endsWith('/') ? baseHref : _dirOf(baseHref);
    return _normaliseArchivePath(baseDir.isEmpty ? target : '$baseDir/$target');
  }

  String _cleanText(String text) =>
      text.replaceAll(RegExp(r'[ \t\r\n\f\u00A0]+'), ' ').trim();
}

class _Metadata {
  const _Metadata({this.title, this.author, this.language, this.coverId});
  final String? title;
  final String? author;
  final String? language;
  final String? coverId;
}

class _ManifestItem {
  const _ManifestItem({
    required this.id,
    required this.href,
    required this.mediaType,
    required this.properties,
  });
  final String id;
  final String href;
  final String mediaType;
  final Set<String> properties;
}

class _Spine {
  const _Spine({required this.itemIds, this.tocId, this.rtl});
  final List<String> itemIds;
  final String? tocId;
  final bool? rtl;
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
