import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';

/// Developer Component Showcase (BRD §3.8): all shared components and
/// states in both themes. Reached from Settings > About (tap or
/// long-press). Documented in docs/design_tokens.md.
class ComponentShowcaseScreen extends StatelessWidget {
  final MidadStore store;
  const ComponentShowcaseScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.componentShowcase)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(context, 'Light', AppTheme.light()),
          const SizedBox(height: 24),
          _section(context, 'Dark', AppTheme.dark()),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String name, ThemeData theme) {
    return Theme(
      data: theme,
      child: Builder(
        builder: (c) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: name,
                  description: 'Amiri · RTL · 32/26/22/18/16/14/12',
                ),
                const SectionHeader(
                  title: 'Section 22',
                  icon: Icons.palette_outlined,
                ),
                const CompactHeader(title: 'Compact 18'),
                BookCard(
                  title: 'كليلة ودمنة',
                  author: 'عبد الله بن المقفع',
                  statusLabel: AppStrings.readingNow,
                  progress: 0.65,
                ),
                const SizedBox(height: 10),
                QuoteCard(
                  text: 'القراءة حياة ثانية نعيشها بين سطور الكتب',
                  author: 'مثال',
                  fontSize: 18,
                ),
                const SizedBox(height: 10),
                WritingCard(
                  title: 'نافذة من الكلمات',
                  excerpt: 'أحيانًا لا أجد في الكتابة سوى نافذة…',
                  category: 'خواطر',
                  dateLabel: '20/12/2026',
                ),
                const SizedBox(height: 10),
                SalonCard(
                  title: 'جلسة حول الحكمة',
                  typeLabel: AppStrings.sessionTypeBook,
                  excerpt: 'تأملات حول ما نقرأ',
                  dateLabel: '17/12/2026',
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatisticCard(
                        value: '12',
                        label: AppStrings.statFinished,
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatisticCard(
                        value: '340',
                        label: AppStrings.statPages,
                        icon: Icons.menu_book_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                QuickActionCard(
                  label: AppStrings.quickIdea,
                  icon: Icons.lightbulb_outline,
                  onTap: () {},
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    MidadPrimaryButton(
                      label: 'Primary 52',
                      height: 52,
                      onPressed: () {},
                    ),
                    MidadPrimaryButton(label: 'Primary 44', onPressed: () {}),
                    MidadSecondaryButton(label: 'Secondary', onPressed: () {}),
                    MidadSecondaryButton(
                      label: 'Small 36',
                      height: 36,
                      onPressed: () {},
                    ),
                    MidadPrimaryButton(
                      label: 'Loading',
                      loading: true,
                      onPressed: () {},
                    ),
                    const MidadPrimaryButton(label: 'Disabled'),
                    MidadIconButton(
                      icon: Icons.search,
                      label: AppStrings.searchAction,
                      onPressed: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                MidadSearchField(
                  hint: AppStrings.searchHint,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    const CategoryChip(label: 'رواية'),
                    const StatusChip(label: 'أقرأ الآن'),
                    TagChip(label: 'حكمة', onDeleted: () {}),
                    FilterChipX(
                      label: AppStrings.viewAll,
                      selected: true,
                      onTap: () {},
                    ),
                    FilterChipX(
                      label: AppStrings.viewFinished,
                      selected: false,
                      onTap: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const SkeletonCard(),
                const LoadingState(),
                EmptyState(
                  message: AppStrings.libraryEmpty,
                  actionLabel: AppStrings.newBook,
                  onAction: () {},
                ),
                ErrorState(onRetry: () {}),
                const SuccessState(),
              ],
            ),
          );
        },
      ),
    );
  }
}
