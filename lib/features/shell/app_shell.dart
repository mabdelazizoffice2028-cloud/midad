import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../quotes/quotes_screen.dart';
import '../reading/reading_screen.dart';
import '../salon/salon_screen.dart';
import '../settings/settings_screen.dart';
import '../sunnah/sunnah_screen.dart';
import '../world/world_screen.dart';
import '../writing/writing_screen.dart';

class _Section {
  final String title;
  final IconData icon;
  const _Section(this.title, this.icon);
}

const _sections = [
  _Section(AppStrings.appName, Icons.home_outlined),
  _Section(AppStrings.library, Icons.library_books_outlined),
  _Section(AppStrings.readingLog, Icons.history_edu_outlined),
  _Section(AppStrings.quotes, Icons.format_quote_outlined),
  _Section(AppStrings.writingNotebook, Icons.edit_note_outlined),
  _Section(AppStrings.worldLiterature, Icons.public_outlined),
  _Section(AppStrings.sunnahBooks, Icons.menu_book_outlined),
  _Section(AppStrings.salon, Icons.forum_outlined),
  _Section(AppStrings.settings, Icons.settings_outlined),
];

/// Bottom navigation covers the five daily sections; the drawer reaches all.
const _primary = [0, 1, 2, 3, 4];

/// App shell: navigation only. Each section is its own feature folder.
class AppShell extends StatefulWidget {
  final MidadStore store;
  const AppShell({super.key, required this.store});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;

  void goTo(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final screens = <Widget>[
          HomeScreen(store: store, goTo: goTo),
          LibraryScreen(store: store),
          ReadingScreen(store: store),
          QuotesScreen(store: store),
          WritingScreen(store: store),
          WorldScreen(store: store),
          SunnahScreen(store: store),
          SalonScreen(store: store),
          SettingsScreen(store: store),
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(_sections[index].title),
            actions: [
              IconButton(
                tooltip: AppStrings.searchAll,
                icon: Icon(Icons.search),
                onPressed: () => _globalSearch(context, store),
              ),
              if (index != 8)
                IconButton(
                  tooltip: AppStrings.settings,
                  icon: Icon(Icons.settings_outlined),
                  onPressed: () => goTo(8),
                ),
            ],
          ),
          drawer: Drawer(
            backgroundColor: AppColors.cream,
            child: ListView(
              children: [
                DrawerHeader(
                  decoration: BoxDecoration(color: AppColors.beige),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Icon(
                        Icons.auto_stories,
                        size: 36,
                        color: AppColors.brown,
                      ),
                      SizedBox(height: 8),
                      Text(
                        AppStrings.appName,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.brown,
                        ),
                      ),
                      Text(
                        AppStrings.libraryOf(AppConfig.ownerName),
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < _sections.length; i++)
                  ListTile(
                    leading: Icon(
                      _sections[i].icon,
                      color: i == index ? AppColors.gold : AppColors.blue,
                    ),
                    title: Text(_sections[i].title),
                    selected: i == index,
                    selectedTileColor: AppColors.beige,
                    onTap: () {
                      goTo(i);
                      Navigator.pop(context);
                    },
                  ),
              ],
            ),
          ),
          body: !store.loaded
              ? Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    if (store.loadWarning != null)
                      MaterialBanner(
                        content: Text(store.loadWarning!),
                        actions: [
                          TextButton(
                            onPressed: () => goTo(8),
                            child: Text(AppStrings.settings),
                          ),
                        ],
                      ),
                    if (store.saveFailed)
                      MaterialBanner(
                        content: Text(AppStrings.saveFailedWarning),
                        actions: [
                          TextButton(
                            onPressed: () => goTo(8),
                            child: Text(AppStrings.backupSection),
                          ),
                        ],
                      ),
                    Expanded(
                      child: IndexedStack(index: index, children: screens),
                    ),
                  ],
                ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _primary.contains(index)
                ? _primary.indexOf(index)
                : 0,
            onDestinationSelected: (i) => goTo(_primary[i]),
            destinations: [
              for (final i in _primary)
                NavigationDestination(
                  icon: Icon(_sections[i].icon),
                  label: i == 0 ? AppStrings.home : _sections[i].title,
                ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _globalSearch(BuildContext context, MidadStore store) async {
  final controller = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final q = controller.text;
        final results = <(String, String, IconData)>[
          for (final b in store.books)
            if (matchesQuery(q, [b.title, b.author, b.category]))
              (AppStrings.library, '${b.title} — ${b.author}', Icons.menu_book),
          for (final quote in store.quotes)
            if (matchesQuery(q, [quote.text, quote.author, quote.source]))
              (AppStrings.quotes, quote.text, Icons.format_quote),
          for (final w in store.writings)
            if (matchesQuery(q, [w.title, w.body, w.category]))
              (AppStrings.writingNotebook, w.title, Icons.edit_note),
          for (final d in store.salonDrafts)
            if (matchesQuery(q, [d.title, d.body]))
              (AppStrings.salon, d.title, Icons.forum_outlined),
        ];
        return AlertDialog(
          title: Text(AppStrings.searchAll),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: fieldDec(AppStrings.globalSearch),
                  onChanged: (_) => setState(() {}),
                ),
                SizedBox(height: 12),
                Flexible(
                  child: q.trim().isEmpty
                      ? SizedBox.shrink()
                      : results.isEmpty
                      ? Text(AppStrings.noResults)
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: results.length > 30 ? 30 : results.length,
                          itemBuilder: (_, i) => ListTile(
                            leading: Icon(results[i].$3, color: AppColors.gold),
                            title: Text(
                              results[i].$2,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(results[i].$1),
                          ),
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(AppStrings.close),
            ),
          ],
        );
      },
    ),
  );
  controller.dispose();
}
