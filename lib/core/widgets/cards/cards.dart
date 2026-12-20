import 'package:flutter/material.dart';

import '../../strings/app_strings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../chips/chips.dart';
import 'base_card.dart';

export 'base_card.dart';

/// Seven card families (BRD §3.1): book, quote, writing, salon,
/// dashboard, statistic, quick action.
class BookCard extends StatelessWidget {
  final String title, author, statusLabel;
  final double progress;
  final int coverColor;
  final bool favorite;
  final VoidCallback? onTap;
  const BookCard({
    super.key,
    required this.title,
    required this.author,
    required this.statusLabel,
    this.progress = 0,
    this.coverColor = 0,
    this.favorite = false,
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
            child: BookCover(
              title: title,
              author: author,
              colorIndex: coverColor,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.cardTitle,
                    fontWeight: FontWeight.bold,
                    color: p.heading,
                    height: 1.4,
                  ),
                ),
              ),
              if (favorite) Icon(Icons.favorite, size: 18, color: p.primary),
            ],
          ),
          if (author.isNotEmpty)
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.muted),
            ),
          const SizedBox(height: 6),
          StatusChip(label: statusLabel),
          if (progress > 0) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: p.softSurface,
              color: p.primary,
            ),
          ],
        ],
      ),
    );
  }
}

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
          const SizedBox(height: 6),
          Text('«$text»', style: AppTypography.reading(p, fontSize)),
          if (author.isNotEmpty || source.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '— $author${source.isEmpty ? '' : '، $source'}${page > 0 ? '، ص $page' : ''}',
                style: TextStyle(
                  color: p.muted,
                  fontSize: AppTypography.secondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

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
    final p = context.palette;
    return BaseCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.cardTitle,
              fontWeight: FontWeight.bold,
              color: p.heading,
            ),
          ),
          if (excerpt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                excerpt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.text, height: 1.6),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (category.isNotEmpty) CategoryChip(label: category),
              StatusChip(
                label: draft
                    ? AppStrings.statusDraft
                    : AppStrings.statusComplete,
              ),
              if (dateLabel.isNotEmpty)
                Text(
                  dateLabel,
                  style: TextStyle(
                    color: p.muted,
                    fontSize: AppTypography.metadata,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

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
              Icon(Icons.forum_outlined, color: p.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.cardTitle,
                    fontWeight: FontWeight.bold,
                    color: p.heading,
                  ),
                ),
              ),
            ],
          ),
          if (excerpt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                excerpt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.text, height: 1.6),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              CategoryChip(label: typeLabel),
              if (statusLabel.isNotEmpty) StatusChip(label: statusLabel),
              if (dateLabel.isNotEmpty)
                Text(
                  dateLabel,
                  style: TextStyle(
                    color: p.muted,
                    fontSize: AppTypography.metadata,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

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
                Icon(icon, color: p.primary, size: 20),
                const SizedBox(width: 8),
              ],
              Text(
                title,
                style: TextStyle(
                  fontSize: AppTypography.cardTitle,
                  fontWeight: FontWeight.bold,
                  color: p.heading,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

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
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: p.primary, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: AppTypography.sectionHeading,
                fontWeight: FontWeight.bold,
                color: p.heading,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.muted,
                fontSize: AppTypography.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.bold, color: p.heading),
            ),
          ),
          Icon(Icons.arrow_back_ios_new, size: 16, color: p.muted),
        ],
      ),
    );
  }
}
