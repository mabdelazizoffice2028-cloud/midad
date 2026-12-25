/// Dedicated in-app image viewer (BRD §26.5): fit-to-screen first,
/// pinch-to-zoom, double-tap zoom, pan while zoomed, reset-to-fit, and a
/// clear close action. Decoding is bounded so large images do not load
/// at full resolution on low-memory devices; the original is unchanged.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/assets/assets.dart';
import 'asset_ui_helpers.dart';
import '../../core/utils/byte_format.dart';

class ImagePreviewScreen extends StatefulWidget {
  final ManagedAsset asset;

  /// The managed file to display; null/missing shows a recoverable
  /// missing-file state instead of crashing.
  final File? file;

  const ImagePreviewScreen({super.key, required this.asset, this.file});

  @override
  State<ImagePreviewScreen> createState() => _ImagePreviewScreenState();
}

class _ImagePreviewScreenState extends State<ImagePreviewScreen> {
  final _controller = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reset() => setState(() => _controller.value = Matrix4.identity());

  void _handleDoubleTap() {
    final scale = _controller.value.getMaxScaleOnAxis();
    if (scale > 1.01) {
      _reset();
      return;
    }
    final position = _doubleTapDetails?.localPosition ?? Offset.zero;
    setState(() {
      _controller.value = Matrix4.identity()
        ..translateByDouble(-position.dx, -position.dy, 0, 1)
        ..scaleByDouble(2.5, 2.5, 2.5, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final asset = widget.asset;
    final file = widget.file;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            asset.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: 'إعادة الضبط لملاءمة الشاشة',
              icon: const Icon(Icons.fit_screen_outlined),
              onPressed: _reset,
            ),
            IconButton(
              tooltip: 'إغلاق',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: file == null || asset.isMissing
                  ? _MissingState(asset: asset)
                  : GestureDetector(
                      onDoubleTapDown: (d) => _doubleTapDetails = d,
                      onDoubleTap: _handleDoubleTap,
                      child: InteractiveViewer(
                        transformationController: _controller,
                        minScale: 1,
                        maxScale: 6,
                        panEnabled: true,
                        scaleEnabled: true,
                        child: Center(
                          child: Semantics(
                            image: true,
                            label: asset.caption.isEmpty
                                ? asset.displayName
                                : asset.caption,
                            child: Image.file(
                              file,
                              fit: BoxFit.contain,
                              // Bounded decoding (§26.5): at most ~2x the
                              // screen width in pixels.
                              cacheWidth: (MediaQuery.sizeOf(context).width * 2)
                                  .round(),
                              errorBuilder: (_, _, _) =>
                                  _MissingState(asset: asset),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (asset.caption.isNotEmpty)
                      Text(asset.caption, style: theme.textTheme.bodyLarge),
                    Text(
                      '${asset.originalName} • '
                      '${formatAssetBytes(asset.sizeBytes)} • '
                      '${formatAssetDate(asset.createdAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    Text(
                      'قرّب بإصبعين أو انقر مرتين للتكبير، واسحب للتحريك، '
                      'واستخدم زر الملاءمة للعودة للحجم الأصلي.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingState extends StatelessWidget {
  final ManagedAsset asset;
  const _MissingState({required this.asset});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, size: 56, color: palette.muted),
            const SizedBox(height: 12),
            Text(
              'تعذّر عرض هذه الصورة',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'الملف «${asset.originalName}» '
              '${availabilityLabel(asset.availability)}. '
              'يمكنك إعادة ربطه أو استبداله من مكتبة الملفات دون أن '
              'يتأثر باقي السجل.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
