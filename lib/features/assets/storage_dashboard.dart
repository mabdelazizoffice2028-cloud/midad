/// Storage-management dashboard (BRD §26.7): total managed storage,
/// breakdown by category with counts, largest files, Recently Deleted
/// impact, and cache cleanup that only ever removes regenerable data.
/// Bundled assets are shown separately as information, never as user
/// storage, and no figure implies device-wide precision.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/assets/assets.dart';
import 'asset_ui_helpers.dart';
import '../../core/utils/byte_format.dart';

class StorageDashboard extends StatelessWidget {
  final AssetStorageStats stats;
  final void Function(ManagedAsset asset)? onOpenAsset;

  /// Clears derived thumbnails/cache only (§26.7.3); host confirms first
  /// and refreshes [stats] afterwards.
  final VoidCallback? onClearCache;
  final VoidCallback? onOpenRecentlyDeleted;
  final VoidCallback? onReviewDuplicates;
  final VoidCallback? onOpenGallery;

  const StorageDashboard({
    super.key,
    required this.stats,
    this.onOpenAsset,
    this.onClearCache,
    this.onOpenRecentlyDeleted,
    this.onReviewDuplicates,
    this.onOpenGallery,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = <(String, IconData, int, int?)>[
      (
        'كتب رقمية PDF وEPUB',
        Icons.menu_book_outlined,
        (stats.bytesByKind[AssetKind.pdf] ?? 0) +
            (stats.bytesByKind[AssetKind.epub] ?? 0),
        (stats.countByKind[AssetKind.pdf] ?? 0) +
            (stats.countByKind[AssetKind.epub] ?? 0),
      ),
      (
        'صور وأغلفة',
        Icons.image_outlined,
        stats.bytesByKind[AssetKind.image] ?? 0,
        stats.countByKind[AssetKind.image] ?? 0,
      ),
      (
        'مرفقات أخرى',
        Icons.attach_file_outlined,
        (stats.bytesByKind[AssetKind.text] ?? 0) +
            (stats.bytesByKind[AssetKind.document] ?? 0) +
            (stats.bytesByKind[AssetKind.other] ?? 0),
        (stats.countByKind[AssetKind.text] ?? 0) +
            (stats.countByKind[AssetKind.document] ?? 0) +
            (stats.countByKind[AssetKind.other] ?? 0),
      ),
      (
        'حزم التصدير المحفوظة',
        Icons.archive_outlined,
        stats.exportsBytes,
        null,
      ),
      (
        'المحذوفات مؤخرًا',
        Icons.delete_outline,
        stats.recentlyDeletedBytes,
        stats.recentlyDeletedCount,
      ),
      (
        'ذاكرة مؤقتة قابلة لإعادة الإنشاء',
        Icons.cached_outlined,
        stats.cacheBytes,
        null,
      ),
    ];
    final maxBytes = categories.fold<int>(1, (m, c) => c.$3 > m ? c.$3 : m);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إجمالي مساحة ملفات مداد',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatAssetBytes(stats.totalUserBytes),
                    style: theme.textTheme.headlineMedium,
                  ),
                  Text(
                    '${stats.totalUserCount} ملفًا يديره مداد داخل التطبيق. '
                    'هذا الرقم يخص ملفات مداد فقط، وليس مساحة الجهاز كله.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (stats.coverBytes > 0)
                    Text(
                      'منها أغلفة كتب: ${formatAssetBytes(stats.coverBytes)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  if (stats.bundledBytes > 0)
                    Text(
                      'أصول مدمجة مع التطبيق (للعلم فقط، لا تُحسب من '
                      'ملفاتك): ${formatAssetBytes(stats.bundledBytes)}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('التوزيع حسب النوع', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (label, icon, bytes, count) in categories)
            _CategoryRow(
              label: label,
              icon: icon,
              bytes: bytes,
              count: count,
              fraction: bytes / maxBytes,
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onOpenGallery != null)
                OutlinedButton.icon(
                  onPressed: onOpenGallery,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('مكتبة الملفات'),
                ),
              if (onReviewDuplicates != null)
                OutlinedButton.icon(
                  onPressed: onReviewDuplicates,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('مراجعة الملفات المكررة'),
                ),
              if (onOpenRecentlyDeleted != null)
                OutlinedButton.icon(
                  onPressed: onOpenRecentlyDeleted,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(
                    'المحذوفات مؤخرًا (${stats.recentlyDeletedCount})',
                  ),
                ),
              if (onClearCache != null)
                OutlinedButton.icon(
                  onPressed: stats.cacheBytes == 0 ? null : onClearCache,
                  icon: const Icon(Icons.cleaning_services_outlined),
                  label: const Text('مسح الذاكرة المؤقتة فقط'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'مسح الذاكرة المؤقتة لا يحذف أي كتاب أو مرفق أو غلاف أو '
            'نسخة احتياطية؛ يحذف فقط ملفات مؤقتة يمكن إعادة إنشائها. '
            'لن يحذف مداد أي ملف من ملفاتك من تلقاء نفسه أبدًا.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          Text('أكبر الملفات', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (stats.largest.isEmpty)
            Text('لا توجد ملفات بعد.', style: theme.textTheme.bodySmall)
          else
            for (final asset in stats.largest)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: AssetThumbnail(asset: asset),
                  title: Text(
                    asset.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${assetKindLabel(asset.kind)} • '
                    '${asset.links.isEmpty ? 'غير مرتبط' : asset.links.map((l) => l.parentTitle.isEmpty ? parentTypeLabel(l.parentType) : l.parentTitle).join('، ')}',
                  ),
                  trailing: Text(formatAssetBytes(asset.sizeBytes)),
                  onTap: onOpenAsset == null ? null : () => onOpenAsset!(asset),
                ),
              ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final int bytes;
  final int? count;
  final double fraction;

  const _CategoryRow({
    required this.label,
    required this.icon,
    required this.bytes,
    required this.count,
    required this.fraction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: palette.heading, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(label)),
              Text(
                count == null
                    ? formatAssetBytes(bytes)
                    : '${formatAssetBytes(bytes)} • $count',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: palette.softSurface,
              color: palette.primary,
            ),
          ),
        ],
      ),
    );
  }
}
