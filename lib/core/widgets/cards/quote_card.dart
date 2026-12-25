import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'base_card.dart';

class QuoteCard extends StatelessWidget {
  final String text, author, source;
  final int page;
  final double fontSize;
  final VoidCallback? onTap;
  const QuoteCard({
    super.key,
    required this.text,
    this.author = '',
    this.source = '',
    this.page = 0,
    this.fontSize = 18,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BaseCard(
      onTap: onTap,
      color: p.softSurface.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.format_quote_outlined, color: p.primary),
          const SizedBox(height: AppSpacing.cardGapSmall),
          Text('«$text»', style: AppTypography.reading(p, fontSize)),
          if (author.isNotEmpty || source.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                '— $author${source.isEmpty ? '' : '، $source'}${page > 0 ? '، ص $page' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
