import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/catalog/world_authors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

class WorldScreen extends StatefulWidget {
  final MidadStore store;
  const WorldScreen({super.key, required this.store});
  @override
  State<WorldScreen> createState() => _WorldState();
}

class _WorldState extends State<WorldScreen> {
  String query = '';
  String? era;
  String? country;

  @override
  Widget build(BuildContext context) {
    final eras = worldAuthors.map((a) => a.era).toSet().toList()..sort();
    final countries = worldAuthors.map((a) => a.country).toSet().toList()
      ..sort();
    final authors = worldAuthors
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
    final day = DateTime.now().difference(DateTime(2026)).inDays;
    final discovery = worldAuthors[day.abs() % worldAuthors.length];
    return Column(
      children: [
        searchField(AppStrings.searchAuthors, (v) => setState(() => query = v)),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Card(
            color: AppColors.sand,
            child: ListTile(
              leading: Icon(Icons.lightbulb_outline, color: AppColors.gold),
              title: Text(
                '${AppStrings.discoveryOfDay}: ${discovery.name}',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${discovery.country} · ${discovery.era} · ${AppStrings.famousWork(discovery.knownWork)}',
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ChoiceChip(
                label: Text(AppStrings.all),
                selected: era == null && country == null,
                onSelected: (_) => setState(() {
                  era = null;
                  country = null;
                }),
              ),
              for (final e in eras) ...[
                SizedBox(width: 8),
                ChoiceChip(
                  label: Text(e),
                  selected: era == e,
                  onSelected: (_) => setState(() => era = era == e ? null : e),
                ),
              ],
              for (final c in countries) ...[
                SizedBox(width: 8),
                ChoiceChip(
                  label: Text(c),
                  selected: country == c,
                  onSelected: (_) =>
                      setState(() => country = country == c ? null : c),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: authors.isEmpty
              ? emptyState(AppStrings.noResults, Icons.public_outlined)
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: authors.length,
                  itemBuilder: (_, i) {
                    final a = authors[i];
                    final inLibrary = widget.store.hasBook(a.knownWork, a.name);
                    return Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.beige,
                                  child: Icon(
                                    Icons.person_outline,
                                    color: AppColors.brown,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        a.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      Text(
                                        '${a.country} · ${a.era}',
                                        style: TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 10),
                            Text(
                              AppStrings.famousWork(a.knownWork),
                              style: TextStyle(
                                color: AppColors.blue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(a.whyRead, style: TextStyle(height: 1.7)),
                            SizedBox(height: 8),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: inLibrary
                                  ? Chip(
                                      avatar: Icon(Icons.check, size: 16),
                                      label: Text(AppStrings.inYourLibrary),
                                      backgroundColor: AppColors.blueSoft,
                                    )
                                  : OutlinedButton.icon(
                                      icon: Icon(
                                        Icons.bookmark_add_outlined,
                                        size: 18,
                                      ),
                                      label: Text(AppStrings.addToWishlist),
                                      onPressed: () {
                                        widget.store.addCatalogBook(
                                          Book(
                                            title: a.knownWork,
                                            author: a.name,
                                            status: BookStatus.wishlist,
                                            category: a.era,
                                          ),
                                        );
                                        snack(
                                          context,
                                          AppStrings.addedToWishlist(
                                            a.knownWork,
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
