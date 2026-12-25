/// Unified User Asset Library / All Attachments gallery (BRD §26.4):
/// every user asset once, even when linked to several records, with
/// image-grid and list views, type/parent filters, Arabic-aware search,
/// sorting, asset details with all parent links, and actions whose
/// callbacks the host wires to the data layer. Removing one relationship
/// is never presented as deleting the file everywhere (§26.4.3).
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/utils/format.dart';
import '../../data/assets/assets.dart';
import 'asset_ui_helpers.dart';
import '../../core/utils/byte_format.dart';

enum AssetSort { newest, oldest, name, sizeDescending, sizeAscending }

/// Pure gallery filtering/sorting (BRD §26.4.1), kept separate from the
/// widget so it is directly unit-testable. [kindFilter] null = all types;
/// [parentFilter] null = all areas, `''` = unlinked only.
List<ManagedAsset> filterAssets(
  List<ManagedAsset> assets, {
  String query = '',
  AssetKind? kindFilter,
  String? parentFilter,
  AssetSort sort = AssetSort.newest,
  bool includeDeleted = false,
}) {
  final result = assets.where((a) {
    if (a.isBundled) return false;
    if (!includeDeleted && a.isDeleted) return false;
    if (kindFilter != null) {
      // Text and documents share one filter chip (§26.4.1).
      final matches =
          a.kind == kindFilter ||
          (kindFilter == AssetKind.document && a.kind == AssetKind.text);
      if (!matches) return false;
    }
    if (parentFilter != null) {
      if (parentFilter.isEmpty) {
        if (a.links.isNotEmpty) return false;
      } else if (!a.links.any((l) => l.parentType == parentFilter)) {
        return false;
      }
    }
    return matchesQuery(query, [
      a.displayName,
      a.originalName,
      a.caption,
      a.description,
      for (final l in a.links) l.parentTitle,
    ]);
  }).toList();
  switch (sort) {
    case AssetSort.newest:
      result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    case AssetSort.oldest:
      result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    case AssetSort.name:
      result.sort((a, b) => a.displayName.compareTo(b.displayName));
    case AssetSort.sizeDescending:
      result.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    case AssetSort.sizeAscending:
      result.sort((a, b) => a.sizeBytes.compareTo(b.sizeBytes));
  }
  return result;
}

class AssetGalleryScreen extends StatefulWidget {
  final List<ManagedAsset> assets;
  final File? Function(ManagedAsset asset)? fileResolver;
  final void Function(ManagedAsset asset)? onOpen;
  final void Function(ManagedAsset asset)? onRename;
  final void Function(ManagedAsset asset)? onExport;
  final void Function(ManagedAsset asset, AssetLink link)? onOpenParent;
  final void Function(ManagedAsset asset, AssetLink link)? onRemoveLink;

  /// Move underlying asset to Recently Deleted (host confirms and
  /// explains relationship impact first, §26.4.3/§26.7.3).
  final void Function(ManagedAsset asset)? onDelete;
  final void Function(ManagedAsset asset)? onRestore;
  final VoidCallback? onImport;

  const AssetGalleryScreen({
    super.key,
    required this.assets,
    this.fileResolver,
    this.onOpen,
    this.onRename,
    this.onExport,
    this.onOpenParent,
    this.onRemoveLink,
    this.onDelete,
    this.onRestore,
    this.onImport,
  });

  @override
  State<AssetGalleryScreen> createState() => _AssetGalleryScreenState();
}

class _AssetGalleryScreenState extends State<AssetGalleryScreen> {
  String _query = '';
  AssetKind? _kind;
  String? _parent;
  AssetSort _sort = AssetSort.newest;
  bool _grid = true;
  bool _showDeleted = false;

  List<ManagedAsset> get _visible => filterAssets(
    widget.assets,
    query: _query,
    kindFilter: _kind,
    parentFilter: _parent,
    sort: _sort,
    includeDeleted: _showDeleted,
  );

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مكتبة الملفات والمرفقات'),
          actions: [
            IconButton(
              tooltip: _grid ? 'عرض كقائمة' : 'عرض كشبكة صور',
              icon: Icon(_grid ? Icons.view_list_outlined : Icons.grid_view),
              onPressed: () => setState(() => _grid = !_grid),
            ),
            PopupMenuButton<AssetSort>(
              tooltip: 'ترتيب',
              icon: const Icon(Icons.sort),
              initialValue: _sort,
              onSelected: (s) => setState(() => _sort = s),
              itemBuilder: (_) => const [
                PopupMenuItem(value: AssetSort.newest, child: Text('الأحدث')),
                PopupMenuItem(value: AssetSort.oldest, child: Text('الأقدم')),
                PopupMenuItem(value: AssetSort.name, child: Text('الاسم')),
                PopupMenuItem(
                  value: AssetSort.sizeDescending,
                  child: Text('الأكبر حجمًا'),
                ),
                PopupMenuItem(
                  value: AssetSort.sizeAscending,
                  child: Text('الأصغر حجمًا'),
                ),
              ],
            ),
          ],
        ),
        floatingActionButton: widget.onImport == null
            ? null
            : FloatingActionButton.extended(
                onPressed: widget.onImport,
                icon: const Icon(Icons.attach_file),
                label: const Text('استيراد ملفات'),
              ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SearchBar(
                hintText: 'ابحث بالاسم أو الوصف أو عنوان السجل المرتبط',
                leading: const Icon(Icons.search),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            _FilterRow(
              children: [
                _chip('الكل', _kind == null, () => _kind = null),
                _chip(
                  'صور',
                  _kind == AssetKind.image,
                  () => _kind = AssetKind.image,
                ),
                _chip(
                  'PDF',
                  _kind == AssetKind.pdf,
                  () => _kind = AssetKind.pdf,
                ),
                _chip(
                  'نصوص ومستندات',
                  _kind == AssetKind.document,
                  () => _kind = AssetKind.document,
                ),
                _chip(
                  'كتب إلكترونية',
                  _kind == AssetKind.epub,
                  () => _kind = AssetKind.epub,
                ),
              ],
            ),
            _FilterRow(
              children: [
                _chip('كل الأقسام', _parent == null, () => _parent = null),
                _chip('كتب', _parent == 'book', () => _parent = 'book'),
                _chip('كتابة', _parent == 'writing', () => _parent = 'writing'),
                _chip('صالون', _parent == 'salon', () => _parent = 'salon'),
                _chip('غير مرتبطة', _parent == '', () => _parent = ''),
                _chip(
                  'المحذوفات مؤخرًا',
                  _showDeleted,
                  () => _showDeleted = !_showDeleted,
                ),
              ],
            ),
            Expanded(
              child: visible.isEmpty
                  ? _EmptyGallery(hasAny: widget.assets.isNotEmpty)
                  : _grid
                  ? _buildGrid(visible)
                  : _buildList(visible),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback apply) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(apply),
    ),
  );

  Widget _buildGrid(List<ManagedAsset> visible) => GridView.builder(
    padding: const EdgeInsets.all(16),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 160,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.78,
    ),
    itemCount: visible.length,
    itemBuilder: (context, i) {
      final asset = visible[i];
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showDetails(asset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: AssetThumbnail(
                  asset: asset,
                  file: widget.fileResolver?.call(asset),
                  size: 160,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asset.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${assetKindLabel(asset.kind)} • '
                      '${formatAssetBytes(asset.sizeBytes)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _buildList(List<ManagedAsset> visible) => ListView.builder(
    padding: const EdgeInsets.all(16),
    itemCount: visible.length,
    itemBuilder: (context, i) {
      final asset = visible[i];
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: AssetThumbnail(
            asset: asset,
            file: widget.fileResolver?.call(asset),
          ),
          title: Text(
            asset.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${assetKindLabel(asset.kind)} • '
            '${formatAssetBytes(asset.sizeBytes)} • '
            '${formatAssetDate(asset.createdAt)}'
            '${asset.links.isEmpty ? ' • غير مرتبط' : ' • مرتبط بـ${asset.links.length}'}'
            '${asset.availability == AssetAvailability.available ? '' : ' • ${availabilityLabel(asset.availability)}'}',
          ),
          onTap: () => _showDetails(asset),
        ),
      );
    },
  );

  void _showDetails(ManagedAsset asset) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    AssetThumbnail(
                      asset: asset,
                      file: widget.fileResolver?.call(asset),
                      size: 64,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            asset.displayName,
                            style: Theme.of(sheetContext).textTheme.titleMedium,
                          ),
                          Text(
                            'الاسم الأصلي: ${asset.originalName}',
                            style: Theme.of(sheetContext).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${assetKindLabel(asset.kind)} • '
                  '${formatAssetBytes(asset.sizeBytes)} • '
                  'أُضيف في ${formatAssetDate(asset.createdAt)} • '
                  '${availabilityLabel(asset.availability)}',
                ),
                if (asset.caption.isNotEmpty) Text(asset.caption),
                const SizedBox(height: 12),
                Text(
                  'الارتباطات',
                  style: Theme.of(sheetContext).textTheme.titleSmall,
                ),
                if (asset.links.isEmpty)
                  const Text('غير مرتبط بأي سجل حاليًا.')
                else
                  for (final link in asset.links)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.link_outlined),
                      title: Text(
                        link.parentTitle.isEmpty
                            ? parentTypeLabel(link.parentType)
                            : link.parentTitle,
                      ),
                      subtitle: Text(
                        '${parentTypeLabel(link.parentType)} • '
                        '${assetRoleLabel(link.role)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.onOpenParent != null)
                            IconButton(
                              tooltip: 'فتح السجل المرتبط',
                              icon: const Icon(Icons.open_in_new_outlined),
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                widget.onOpenParent!(asset, link);
                              },
                            ),
                          if (widget.onRemoveLink != null)
                            IconButton(
                              tooltip: 'إزالة هذا الارتباط فقط',
                              icon: const Icon(Icons.link_off_outlined),
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                widget.onRemoveLink!(asset, link);
                              },
                            ),
                        ],
                      ),
                    ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (widget.onOpen != null && !asset.isDeleted)
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          widget.onOpen!(asset);
                        },
                        icon: const Icon(Icons.open_in_new_outlined),
                        label: const Text('فتح / معاينة'),
                      ),
                    if (widget.onRename != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          widget.onRename!(asset);
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('تعديل الاسم أو الوصف'),
                      ),
                    if (widget.onExport != null && !asset.isDeleted)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          widget.onExport!(asset);
                        },
                        icon: const Icon(Icons.ios_share_outlined),
                        label: const Text('تصدير'),
                      ),
                    if (asset.isDeleted && widget.onRestore != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          widget.onRestore!(asset);
                        },
                        icon: const Icon(Icons.restore_outlined),
                        label: const Text('استعادة'),
                      ),
                    if (!asset.isDeleted && widget.onDelete != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          widget.onDelete!(asset);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('نقل إلى المحذوفات مؤخرًا'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  final List<Widget> children;
  const _FilterRow({required this.children});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Row(children: children),
  );
}

class _EmptyGallery extends StatelessWidget {
  final bool hasAny;
  const _EmptyGallery({required this.hasAny});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.folder_open_outlined, size: 56),
          const SizedBox(height: 12),
          Text(
            hasAny
                ? 'لا توجد ملفات مطابقة لهذا البحث أو التصفية.'
                : 'مكتبة الملفات فارغة بعد. المرفقات والأغلفة التي '
                      'تضيفها من الكتب والكتابة والصالون ستظهر هنا.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
