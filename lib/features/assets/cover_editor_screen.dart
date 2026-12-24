/// Book-cover editor (BRD §26.3.2): a dedicated preview screen with a
/// book-cover crop frame, free positioning, pinch zoom plus visible zoom
/// controls, pan, rotation in 90° increments, and reset. Confirming
/// returns a transform map; cancelling returns null and leaves the saved
/// cover unchanged. The imported original is never overwritten — only
/// transform metadata (or a derived rendition) is stored.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Transform map keys returned by [CoverEditorScreen]:
/// `scale` (double ≥ 1), `offsetX`/`offsetY` (fractions of the frame
/// size, -1..1), `rotationQuarterTurns` (0..3), `aspectRatio` (2/3).
class CoverEditorScreen extends StatefulWidget {
  final File imageFile;
  final String title;

  /// Previously saved transform to resume from, if any.
  final Map<String, dynamic>? initialTransform;

  /// Cover frame aspect ratio (width/height); book covers default 2:3.
  final double aspectRatio;

  const CoverEditorScreen({
    super.key,
    required this.imageFile,
    this.title = 'تحرير غلاف الكتاب',
    this.initialTransform,
    this.aspectRatio = 2 / 3,
  });

  @override
  State<CoverEditorScreen> createState() => _CoverEditorScreenState();
}

class _CoverEditorScreenState extends State<CoverEditorScreen> {
  double _scale = 1;
  Offset _offset = Offset.zero; // fraction of frame size
  int _quarterTurns = 0;
  double _gestureStartScale = 1;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  Size _frameSize = Size.zero;

  @override
  void initState() {
    super.initState();
    final t = widget.initialTransform;
    if (t != null) {
      _scale = (t['scale'] as num?)?.toDouble().clamp(1, 6) ?? 1;
      _offset = Offset(
        (t['offsetX'] as num?)?.toDouble().clamp(-1, 1) ?? 0,
        (t['offsetY'] as num?)?.toDouble().clamp(-1, 1) ?? 0,
      );
      _quarterTurns = ((t['rotationQuarterTurns'] as num?)?.toInt() ?? 0) % 4;
    }
  }

  Map<String, dynamic> get _transform => {
    'scale': _scale,
    'offsetX': _offset.dx,
    'offsetY': _offset.dy,
    'rotationQuarterTurns': _quarterTurns,
    'aspectRatio': widget.aspectRatio,
  };

  void _reset() => setState(() {
    _scale = 1;
    _offset = Offset.zero;
    _quarterTurns = 0;
  });

  void _zoomBy(double factor) =>
      setState(() => _scale = (_scale * factor).clamp(1, 6).toDouble());

  Offset _clampOffset(Offset o) =>
      Offset(o.dx.clamp(-1, 1).toDouble(), o.dy.clamp(-1, 1).toDouble());

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          leading: IconButton(
            tooltip: 'إلغاء دون تغيير الغلاف الحالي',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: AspectRatio(
                      aspectRatio: widget.aspectRatio,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          _frameSize = constraints.biggest;
                          return Semantics(
                            image: true,
                            label:
                                'معاينة الغلاف داخل إطار القص. اسحب '
                                'للتحريك وقرّب بإصبعين للتكبير.',
                            child: GestureDetector(
                              onScaleStart: (details) {
                                _gestureStartScale = _scale;
                                _gestureStartOffset = _offset;
                                _gestureStartFocal = details.focalPoint;
                              },
                              onScaleUpdate: (details) {
                                setState(() {
                                  _scale = (_gestureStartScale * details.scale)
                                      .clamp(1, 6)
                                      .toDouble();
                                  final delta =
                                      details.focalPoint - _gestureStartFocal;
                                  _offset = _clampOffset(
                                    _gestureStartOffset +
                                        Offset(
                                          _frameSize.width == 0
                                              ? 0
                                              : delta.dx / _frameSize.width,
                                          _frameSize.height == 0
                                              ? 0
                                              : delta.dy / _frameSize.height,
                                        ),
                                  );
                                });
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: palette.softSurface,
                                    border: Border.all(
                                      color: palette.border,
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Transform.translate(
                                    offset: Offset(
                                      _offset.dx * _frameSize.width,
                                      _offset.dy * _frameSize.height,
                                    ),
                                    child: Transform.rotate(
                                      angle: _quarterTurns * math.pi / 2,
                                      child: Transform.scale(
                                        scale: _scale,
                                        child: Image.file(
                                          widget.imageFile,
                                          fit: BoxFit.cover,
                                          width: _frameSize.width,
                                          height: _frameSize.height,
                                          cacheWidth: 900,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(16),
                                              child: Text(
                                                'تعذّر تحميل الصورة. اختر '
                                                'صورة أخرى أو عد إلى الغلاف '
                                                'الافتراضي.',
                                                textAlign: TextAlign.center,
                                                style:
                                                    theme.textTheme.bodyMedium,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'اسحب الصورة داخل الإطار، وقرّب بإصبعين أو بأزرار '
                  'التكبير. لن تتغير الصورة الأصلية؛ يُحفظ موضع القص فقط.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'تصغير',
                    icon: const Icon(Icons.zoom_out_outlined),
                    onPressed: _scale <= 1 ? null : () => _zoomBy(0.8),
                  ),
                  Text('${(_scale * 100).round()}٪'),
                  IconButton(
                    tooltip: 'تكبير',
                    icon: const Icon(Icons.zoom_in_outlined),
                    onPressed: _scale >= 6 ? null : () => _zoomBy(1.25),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    tooltip: 'تدوير ٩٠ درجة',
                    icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
                    onPressed: () =>
                        setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                  ),
                  IconButton(
                    tooltip: 'إعادة ضبط القص والتكبير والتدوير',
                    icon: const Icon(Icons.restart_alt_outlined),
                    onPressed: _reset,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).pop(_transform),
                        icon: const Icon(Icons.check),
                        label: const Text('اعتماد الغلاف'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
