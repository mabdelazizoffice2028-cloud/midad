import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/catalog/world_authors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

/// Preserved world-literature catalogue (BRD: do not remove).
class WorldScreen extends StatefulWidget {
  final MidadStore store;
  const WorldScreen({super.key, required this.store});
  @override
  State<WorldScreen> createState() => _State();
}

class _State extends State<WorldScreen> {
  String query = '';
  String? era;
  String? country;
  final searchCtl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final eras = {for (final a in worldAuthors) a.era}.toList()..sort();
    final countries = {for (final a in worldAuthors) a.country}.toList()
      ..sort();
    final dayAuthor =
        worldAuthors[DateTime.now().difference(DateTime(2026)).inDays.abs() %
            worldAuthors.length];
    final list = worldAuthors
        .where(
          (a) =>
              (era == null || a.era == era) &&
              (country == null || a.country == country) &&
              matchesQuery(query, [
                a.name,
                a.country,
                a.era,
                a.knownWork,
                a.whyRead,
              ]),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.worldLiterature)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DashboardCard(
              title: AppStrings.discoveryOfDay,
              icon: Icons.public_outlined,
              child: Text(
                '${dayAuthor.name} — ${dayAuthor.knownWork}',
                style: const TextStyle(fontSize: 18, height: 1.7),
              ),
            ),
            const SizedBox(height: 12),
            MidadSearchField(
              hint: AppStrings.searchAuthors,
              controller: searchCtl,
              onChanged: (v) => setState(() => query = v),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in eras)
                  FilterChipX(
                    label: e,
                    selected: era == e,
                    onTap: () => setState(() => era = era == e ? null : e),
                  ),
                for (final c in countries)
                  FilterChipX(
                    label: c,
                    selected: country == c,
                    onTap: () =>
                        setState(() => country = country == c ? null : c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              EmptyState(message: AppStrings.noResults)
            else
              for (final a in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BaseCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.name,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.palette.heading,
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            CategoryChip(label: a.country),
                            StatusChip(label: a.era),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppStrings.famousWork(a.knownWork),
                          style: const TextStyle(height: 1.7),
                        ),
                        Text(
                          a.whyRead,
                          style: TextStyle(
                            color: context.palette.muted,
                            height: 1.7,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (store.hasBook(a.knownWork, a.name))
                          StatusChip(label: AppStrings.inYourLibrary)
                        else
                          MidadSecondaryButton(
                            label: AppStrings.addToWishlist,
                            height: 36,
                            icon: Icons.bookmark_add_outlined,
                            onPressed: () {
                              final added = store.addCatalogBook(
                                Book(
                                  title: a.knownWork,
                                  author: a.name,
                                  category: AppStrings.worldLiterature,
                                  ownership: OwnershipStatus.wishlist,
                                  readingStatus: ReadingStatus.notStarted,
                                ),
                              );
                              midadSnack(
                                context,
                                added
                                    ? AppStrings.addedToWishlist(a.knownWork)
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
