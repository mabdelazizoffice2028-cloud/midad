import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'base_card.dart';

class StatisticCard extends StatelessWidget {
  final String value, label;
  final IconData icon;
  const StatisticCard({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: '$label: $value',
      child: BaseCard(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.statisticVerticalPadding,
          horizontal: AppSpacing.sm,
        ),
        child: Column(
          children: [
            Icon(icon, color: p.primary, size: AppSpacing.cardIconXLarge),
            const SizedBox(height: AppSpacing.cardGapSmall),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
