import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../chips/chips.dart';
import 'base_card.dart';

class SalonCard extends StatelessWidget {
  final String title, typeLabel, excerpt, dateLabel, statusLabel;
  final VoidCallback? onTap;
  const SalonCard({
    super.key,
    required this.title,
    required this.typeLabel,
    this.excerpt = '',
    this.dateLabel = '',
    this.statusLabel = '',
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
          Row(
            children: [
              Icon(
                Icons.forum_outlined,
                color: p.primary,
                size: AppSpacing.cardIconLarge,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (excerpt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.cardGapSmall),
              child: Text(
                excerpt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.cardGapSmall,
            children: [
              CategoryChip(label: typeLabel),
              if (statusLabel.isNotEmpty) StatusChip(label: statusLabel),
              if (dateLabel.isNotEmpty)
                Text(dateLabel, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}
