import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/catalog/sunnah_books.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

/// Preserved catalogue: 100 Ahl al-Sunnah books (BRD: do not remove).
class SunnahScreen extends StatefulWidget {
  final MidadStore store;
  const SunnahScreen({super.key, required this.store});
  @override
  State<SunnahScreen> createState() => _State();
}

class _State extends State<SunnahScreen> {
  String query = '';
  String? era;
  String? field;
  String? level;
  final searchCtl = TextEditingController();

  String eraLabel(String e) => switch (e) {
    'salaf' => AppStrings.sunnahSalaf,
    'classical' => AppStrings.sunnahClassical,
    _ => AppStrings.sunnahContemporary,
  };

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final fields = {for (final b in sunnahBooks) b.field}.toList()..sort();
    final levels = {for (final b in sunnahBooks) b.level}.toList()..sort();
    final list = sunnahBooks
        .where(
          (b) =>
              (era == null || b.era == era) &&
              (field == null || b.field == field) &&
              (level == null || b.level == level) &&
              matchesQuery(query, [b.title, b.author, b.field, b.note]),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.sunnahBooks)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              AppStrings.sunnahIntro,
              style: TextStyle(color: context.palette.muted, height: 1.7),
            ),
            Text(AppStrings.sunnahCount(list.length)),
            const SizedBox(height: 12),
            MidadSearchField(
              hint: AppStrings.searchSunnahBooks,
              controller: searchCtl,
              onChanged: (v) => setState(() => query = v),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in ['salaf', 'classical', 'contemporary'])
                  FilterChipX(
                    label: eraLabel(e),
                    selected: era == e,
                    onTap: () => setState(() => era = era == e ? null : e),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in fields)
                  FilterChipX(
                    label: f,
                    selected: field == f,
                    onTap: () => setState(() => field = field == f ? null : f),
                  ),
                for (final l in levels)
                  FilterChipX(
                    label: l,
                    selected: level == l,
                    onTap: () => setState(() => level = level == l ? null : l),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              EmptyState(message: AppStrings.noResults)
            else
              for (final b in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BaseCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.palette.heading,
                          ),
                        ),
                        Text(
                          b.author,
                          style: TextStyle(color: context.palette.muted),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            CategoryChip(label: eraLabel(b.era)),
                            CategoryChip(label: b.field),
                            StatusChip(label: b.level),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(b.note, style: const TextStyle(height: 1.7)),
                        const SizedBox(height: 8),
                        if (store.hasBook(b.title, b.author))
                          StatusChip(label: AppStrings.inYourLibrary)
                        else
                          MidadSecondaryButton(
                            label: AppStrings.addToWishlist,
                            height: 36,
                            icon: Icons.bookmark_add_outlined,
                            onPressed: () {
                              final added = store.addCatalogBook(
                                Book(
                                  title: b.title,
                                  author: b.author,
                                  category: b.field,
                                  ownership: OwnershipStatus.wishlist,
                                  readingStatus: ReadingStatus.notStarted,
                                  notes: b.note,
                                ),
                              );
                              midadSnack(
                                context,
                                added
                                    ? AppStrings.addedToWishlist(b.title)
                                    : AppStrings.inYourLibrary,
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
