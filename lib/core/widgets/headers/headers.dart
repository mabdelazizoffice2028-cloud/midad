import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Page (26) / Section (22) / Compact (18) headers (BRD §3.7).
class PageHeader extends StatelessWidget {
  final String title;
  final String? description;
  const PageHeader({super.key, required this.title, this.description});
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: AppTypography.pageHeading,
              fontWeight: FontWeight.bold,
              color: p.heading,
              height: 1.45,
            ),
          ),
          if (description != null)
            Text(description!, style: TextStyle(color: p.muted, height: 1.6)),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? action;
  const SectionHeader({super.key, required this.title, this.icon, this.action});
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22, color: p.primary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: AppTypography.sectionHeading,
                fontWeight: FontWeight.bold,
                color: p.heading,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class CompactHeader extends StatelessWidget {
  final String title;
  const CompactHeader({super.key, required this.title});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
    child: Text(
      title,
      style: TextStyle(
        fontSize: AppTypography.cardTitle,
        fontWeight: FontWeight.bold,
        color: context.palette.heading,
      ),
    ),
  );
}
