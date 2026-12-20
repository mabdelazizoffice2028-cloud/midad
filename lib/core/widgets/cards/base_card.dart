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
      child: InkWell(onTap: onTap, borderRadius: AppRadius.card, child: card),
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
    return Semantics(
      label: title,
      child: Container(
        width: width,
        height: width * 1.45,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: c),
        ),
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
                fontSize: width * 0.15,
                fontWeight: FontWeight.bold,
                color: context.palette.heading,
                height: 1.35,
              ),
            ),
            if (author.isNotEmpty)
              Text(
                author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: width * 0.12,
                  color: context.palette.muted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
