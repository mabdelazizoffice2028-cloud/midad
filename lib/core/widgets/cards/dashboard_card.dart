import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'base_card.dart';

class DashboardCard extends StatelessWidget {
  final String title;
  final Widget child;
  final IconData? icon;
  const DashboardCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BaseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: p.primary, size: AppSpacing.cardIconLarge),
                const SizedBox(width: AppSpacing.sm),
              ],
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.cardGap),
          child,
        ],
      ),
    );
  }
}
