import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'base_card.dart';

class QuickActionCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const QuickActionCard({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BaseCard(
      onTap: onTap,
      color: p.softSurface.withValues(alpha: 0.6),
      child: Row(
        children: [
          Icon(icon, color: p.primary),
          const SizedBox(width: AppSpacing.cardGap),
          Expanded(child: Text(label, style: AppTypography.quickAction(p))),
          Icon(
            Icons.arrow_back_ios_new,
            size: AppSpacing.cardIconSmall,
            color: p.muted,
          ),
        ],
      ),
    );
  }
}
