import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../chips/chips.dart';
import 'base_card.dart';

class BookCard extends StatelessWidget {
  final String title, author, statusLabel;
  final double progress;
  final int coverColor;
  final bool favorite;
  final Widget? cover;
  final VoidCallback? onTap;
  const BookCard({
    super.key,
    required this.title,
    required this.author,
    required this.statusLabel,
    this.progress = 0,
    this.coverColor = 0,
    this.favorite = false,
    this.cover,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BaseCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child:
                cover ??
                BookCover(title: title, author: author, colorIndex: coverColor),
          ),
          const SizedBox(height: AppSpacing.cardGap),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (favorite)
                Icon(
                  Icons.favorite,
                  size: AppSpacing.cardIcon,
                  color: p.primary,
                ),
            ],
          ),
          if (author.isNotEmpty)
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: AppSpacing.cardGapSmall),
          StatusChip(label: statusLabel),
          if (progress > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            MidadProgressBar(value: progress, minHeight: 6),
          ],
        ],
      ),
    );
  }
}
