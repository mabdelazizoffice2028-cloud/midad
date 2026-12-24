import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class BaseCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;
  const BaseCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.surface,
        borderRadius: AppRadius.card,
        border: Border.all(color: p.border.withValues(alpha: 0.6)),
        boxShadow: AppElevation.cardShadow(p),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.card,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.card,
          splashColor: p.primary.withValues(alpha: 0.10),
          highlightColor: p.primary.withValues(alpha: 0.05),
          child: card,
        ),
      ),
    );
  }
}

/// Generated cover (no fabricated images): calm colour block + title.
class BookCover extends StatelessWidget {
  final String title;
  final String author;
  final int colorIndex;
  final double width;
  const BookCover({
    super.key,
    required this.title,
    this.author = '',
    this.colorIndex = 0,
    this.width = 84,
  });
  static const _colors = [
    Color(0xFF7896B5),
    Color(0xFF8FA58B),
    Color(0xFFA79BC0),
    Color(0xFFC2A878),
    Color(0xFF5B7A99),
    Color(0xFF9B8B7A),
  ];
  @override
  Widget build(BuildContext context) {
    final c = _colors[colorIndex.abs() % _colors.length];
    final heading = context.palette.heading;
    return Semantics(
      label: title,
      child: Container(
        width: width,
        height: width * 1.45,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [c.withValues(alpha: 0.38), c.withValues(alpha: 0.18)],
          ),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: c.withValues(alpha: 0.85)),
          boxShadow: [
            BoxShadow(
              color: heading.withValues(alpha: 0.10),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Book spine along the reading-start edge.
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 5,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.75),
                  borderRadius: const BorderRadiusDirectional.horizontal(
                    start: Radius.circular(AppRadius.sm),
                  ),
                ),
              ),
            ),
            // Fine inner frame, like a printed cover border.
            Positioned.fill(
              child: Container(
                margin: const EdgeInsetsDirectional.fromSTEB(11, 6, 6, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm - 3),
                  border: Border.all(color: c.withValues(alpha: 0.45)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 8, 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.menu_book_outlined, color: c, size: width * 0.3),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    maxLines: 3,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: (width * 0.15).clamp(10, 16),
                      fontWeight: FontWeight.bold,
                      color: heading,
                      height: 1.35,
                    ),
                  ),
                  if (author.isNotEmpty)
                    Text(
                      author,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: (width * 0.12).clamp(9, 13),
                        color: context.palette.muted,
                      ),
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

/// Reading-progress bar that eases to its value on first show and when
/// the value changes; instant under reduced motion.
class MidadProgressBar extends StatelessWidget {
  final double value;
  final double minHeight;
  const MidadProgressBar({super.key, required this.value, this.minHeight = 7});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? value : 0, end: value),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => LinearProgressIndicator(
        value: animated.clamp(0, 1),
        minHeight: minHeight,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        backgroundColor: p.softSurface,
        color: p.primary,
      ),
    );
  }
}
