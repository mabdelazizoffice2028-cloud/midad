import 'package:flutter/material.dart';

import '../../strings/app_strings.dart';
import '../../theme/app_spacing.dart';
import '../chips/chips.dart';
import 'base_card.dart';

class WritingCard extends StatelessWidget {
  final String title, excerpt, category, dateLabel;
  final bool draft;
  final VoidCallback? onTap;
  const WritingCard({
    super.key,
    required this.title,
    required this.excerpt,
    this.category = '',
    this.dateLabel = '',
    this.draft = true,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return BaseCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (excerpt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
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
            runSpacing: AppSpacing.cardGapSmall,
            children: [
              if (category.isNotEmpty) CategoryChip(label: category),
              StatusChip(
                label: draft
                    ? AppStrings.statusDraft
                    : AppStrings.statusComplete,
              ),
              if (dateLabel.isNotEmpty)
                Text(dateLabel, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}
