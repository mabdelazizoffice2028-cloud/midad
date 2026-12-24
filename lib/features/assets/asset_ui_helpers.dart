/// Shared presentation helpers for the asset screens (BRD §3.8, §26.4).
/// Arabic labels, type icons, and bounded thumbnails; colours and type
/// come from the existing theme palette and Amiri text theme.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/assets/assets.dart';

String assetKindLabel(AssetKind kind) => switch (kind) {
  AssetKind.image => 'صورة',
  AssetKind.pdf => 'PDF',
  AssetKind.epub => 'كتاب إلكتروني',
  AssetKind.text => 'نص',
  AssetKind.document => 'مستند',
  AssetKind.other => 'ملف',
};

String assetRoleLabel(AssetRole role) => switch (role) {
  AssetRole.cover => 'غلاف',
  AssetRole.attachment => 'مرفق',
  AssetRole.digitalBook => 'كتاب رقمي',
  AssetRole.illustration => 'رسمة',
  AssetRole.other => 'أخرى',
};

String parentTypeLabel(String parentType) => switch (parentType) {
  'book' => 'كتاب',
  'writing' => 'كتابة',
  'salon' => 'صالون الكتاب',
  'library' => 'مكتبة الملفات',
  _ => 'سجل مرتبط',
};

IconData assetKindIcon(AssetKind kind) => switch (kind) {
  AssetKind.image => Icons.image_outlined,
  AssetKind.pdf => Icons.picture_as_pdf_outlined,
  AssetKind.epub => Icons.menu_book_outlined,
  AssetKind.text => Icons.notes_outlined,
  AssetKind.document => Icons.description_outlined,
  AssetKind.other => Icons.insert_drive_file_outlined,
};

String availabilityLabel(AssetAvailability state) => switch (state) {
  AssetAvailability.available => 'متاح',
  AssetAvailability.missing => 'الملف مفقود',
  AssetAvailability.corrupt => 'الملف تالف',
  AssetAvailability.unsupported => 'نوع غير مدعوم',
  AssetAvailability.pendingValidation => 'قيد التحقق',
  AssetAvailability.deleted => 'في المحذوفات مؤخرًا',
};

String formatAssetDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

/// Bounded thumbnail: images decode at [cacheWidth] only, never at full
/// resolution in lists/grids (BRD §26.4.4, §26.5). Missing/corrupt files
/// show a calm fallback instead of crashing the screen (§26.3.4).
class AssetThumbnail extends StatelessWidget {
  final ManagedAsset asset;

  /// Resolved managed file, when the caller has it; null shows the icon.
  final File? file;
  final double size;

  const AssetThumbnail({
    super.key,
    required this.asset,
    this.file,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final showImage =
        asset.isImage && file != null && !asset.isMissing && !asset.isDeleted;
    return Semantics(
      image: showImage,
      label: asset.displayName,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: size,
          height: size,
          color: palette.softSurface,
          alignment: Alignment.center,
          child: showImage
              ? Image.file(
                  file!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  cacheWidth: (size * 3).round(),
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.broken_image_outlined, color: palette.muted),
                )
              : Icon(
                  asset.isMissing
                      ? Icons.cloud_off_outlined
                      : assetKindIcon(asset.kind),
                  color: palette.heading,
                ),
        ),
      ),
    );
  }
}
