/// Reusable attachment section (BRD §3.8): one shared component with a
/// labelled paperclip action and two distinct import paths — Choose
/// Image (Photo Picker) and Choose File (document picker) — instead of
/// unrelated file buttons per feature. Contextual only; it never adds a
/// bottom-navigation destination.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/assets/assets.dart';
import 'asset_ui_helpers.dart';
import '../../core/utils/byte_format.dart';

class AttachmentSection extends StatelessWidget {
  final String title;
  final List<ManagedAsset> assets;

  /// Resolves the managed file for thumbnails; may return null.
  final File? Function(ManagedAsset asset)? fileResolver;

  /// Import callbacks; the host runs [AssetService.importFiles] with
  /// `imagesOnly: true` for [onPickImage] and `false` for [onPickFile],
  /// then rebuilds with the new [assets].
  final VoidCallback? onPickImage;
  final VoidCallback? onPickFile;
  final void Function(ManagedAsset asset)? onOpen;
  final void Function(ManagedAsset asset)? onEditCaption;

  /// Remove = unlink from this record / move to Recently Deleted; the
  /// host confirms and explains retention (§3.8, §26.4.3).
  final void Function(ManagedAsset asset)? onRemove;

  final bool busy;

  /// Import progress 0..1 while [busy], when known.
  final double? progress;
  final String? errorMessage;
  final int maxFileBytes;

  const AttachmentSection({
    super.key,
    this.title = 'المرفقات',
    required this.assets,
    this.fileResolver,
    this.onPickImage,
    this.onPickFile,
    this.onOpen,
    this.onEditCaption,
    this.onRemove,
    this.busy = false,
    this.progress,
    this.errorMessage,
    this.maxFileBytes = AssetService.defaultMaxFileBytes,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.attach_file, color: palette.heading),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              Text('${assets.length}', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'الحد الأقصى ${formatAssetBytes(maxFileBytes)} لكل ملف. '
            'الأنواع المدعومة: صور JPG وPNG وWebP، وملفات PDF وTXT '
            'وDOCX وEPUB. تُحفظ نسخة داخل مداد ولا يتأثر الملف الأصلي.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onPickImage,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('اختيار صورة'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onPickFile,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('اختيار ملف'),
                ),
              ),
            ],
          ),
          if (busy) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 6),
            Text('جارٍ الاستيراد…', style: theme.textTheme.bodySmall),
          ],
          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: palette.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      errorMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: palette.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (assets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'لا توجد مرفقات بعد. أضف صورة أو ملفًا ليبقى مرتبطًا '
                'بهذا السجل ومتاحًا دون إنترنت.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            for (final asset in assets)
              _AttachmentRow(
                asset: asset,
                file: fileResolver?.call(asset),
                onOpen: onOpen,
                onEditCaption: onEditCaption,
                onRemove: onRemove,
              ),
        ],
      ),
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  final ManagedAsset asset;
  final File? file;
  final void Function(ManagedAsset asset)? onOpen;
  final void Function(ManagedAsset asset)? onEditCaption;
  final void Function(ManagedAsset asset)? onRemove;

  const _AttachmentRow({
    required this.asset,
    required this.file,
    required this.onOpen,
    required this.onEditCaption,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final subtitle = [
      assetKindLabel(asset.kind),
      formatAssetBytes(asset.sizeBytes),
      formatAssetDate(asset.createdAt),
      if (asset.availability != AssetAvailability.available)
        availabilityLabel(asset.availability),
    ].join(' • ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: AssetThumbnail(asset: asset, file: file),
        title: Text(
          asset.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          asset.caption.isEmpty ? subtitle : '${asset.caption}\n$subtitle',
          style: theme.textTheme.bodySmall,
        ),
        isThreeLine: asset.caption.isNotEmpty,
        onTap: onOpen == null ? null : () => onOpen!(asset),
        trailing: PopupMenuButton<String>(
          tooltip: 'إجراءات المرفق',
          onSelected: (action) {
            switch (action) {
              case 'open':
                onOpen?.call(asset);
              case 'caption':
                onEditCaption?.call(asset);
              case 'remove':
                onRemove?.call(asset);
            }
          },
          itemBuilder: (_) => [
            if (onOpen != null)
              const PopupMenuItem(value: 'open', child: Text('فتح')),
            if (onEditCaption != null)
              const PopupMenuItem(
                value: 'caption',
                child: Text('تعديل الاسم أو الوصف'),
              ),
            if (onRemove != null)
              PopupMenuItem(
                value: 'remove',
                child: Text(
                  'إزالة المرفق',
                  style: TextStyle(color: palette.danger),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
