import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/catalog/sunnah_books.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

class SunnahScreen extends StatefulWidget {
  final MidadStore store;
  const SunnahScreen({super.key, required this.store});
  @override
  State<SunnahScreen> createState() => _State();
}

class _State extends State<SunnahScreen> {
  String query = '';
  String era = 'all';
  String? field;
  String? level;
  String eraLabel(String e) => switch (e) {
    'salaf' => AppStrings.sunnahSalaf,
    'classical' => AppStrings.sunnahClassical,
    _ => AppStrings.sunnahContemporary,
  };
  @override
  Widget build(BuildContext context) {
    final fields = sunnahBooks.map((b) => b.field).toSet().toList()..sort();
    final levels = sunnahBooks.map((b) => b.level).toSet().toList()..sort();
    final books = sunnahBooks
        .where(
          (b) =>
              (era == 'all' || b.era == era) &&
              (field == null || b.field == field) &&
              (level == null || b.level == level) &&
              matchesQuery(query, [
                b.title,
                b.author,
                b.field,
                b.level,
                b.note,
                eraLabel(b.era),
              ]),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              AppStrings.sunnahIntro,
              style: TextStyle(height: 1.7, color: AppColors.muted),
            ),
          ),
        ),
        searchField(
          AppStrings.searchSunnahBooks,
          (v) => setState(() => query = v),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final e in [
                ('all', AppStrings.all),
                ('salaf', AppStrings.sunnahSalaf),
                ('classical', AppStrings.sunnahClassical),
                ('contemporary', AppStrings.sunnahContemporary),
              ])
                Padding(
                  padding: EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(e.$2),
                    selected: era == e.$1,
                    onSelected: (_) => setState(() => era = e.$1),
                  ),
                ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final f in fields) ...[
                ChoiceChip(
                  label: Text(f),
                  selected: field == f,
                  onSelected: (_) =>
                      setState(() => field = field == f ? null : f),
                ),
                SizedBox(width: 8),
              ],
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              for (final l in levels) ...[
                ChoiceChip(
                  label: Text(l),
                  selected: level == l,
                  onSelected: (_) =>
                      setState(() => level = level == l ? null : l),
                ),
                SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              AppStrings.sunnahCount(books.length),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.brown,
              ),
            ),
          ),
        ),
        Expanded(
          child: books.isEmpty
              ? emptyState(AppStrings.noResults, Icons.menu_book_outlined)
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: books.length,
                  itemBuilder: (_, i) => _card(context, books[i]),
                ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, SunnahBook b) {
    final inLibrary = widget.store.hasBook(b.title, b.author);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              b.title,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            SizedBox(height: 4),
            Text(b.author, style: TextStyle(color: AppColors.muted)),
            SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(label: Text(eraLabel(b.era))),
                Chip(label: Text(b.field)),
                Chip(label: Text(b.level)),
              ],
            ),
            SizedBox(height: 8),
            Text(b.note, style: TextStyle(height: 1.7)),
            SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: inLibrary
                  ? Chip(
                      avatar: Icon(Icons.check, size: 16),
                      label: Text(AppStrings.inYourLibrary),
                      backgroundColor: AppColors.blueSoft,
                    )
                  : OutlinedButton.icon(
                      icon: Icon(Icons.bookmark_add_outlined, size: 18),
                      label: Text(AppStrings.addToWishlist),
                      onPressed: () {
                        widget.store.addCatalogBook(
                          Book(
                            title: b.title,
                            author: b.author,
                            status: BookStatus.wishlist,
                            notes: b.note,
                            category: b.field,
                          ),
                        );
                        snack(context, AppStrings.addedToWishlist(b.title));
                        setState(() {});
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
