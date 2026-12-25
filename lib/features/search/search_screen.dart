import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/widgets/common.dart';
import '../../data/platform/file_picker_adapter.dart';
import '../../data/repositories/midad_store.dart';
import '../library/library_screen.dart';
import '../quotes/quotes_screen.dart';
import '../salon/salon_screen.dart';
import '../writing/writing_screen.dart';
import '../v14/v14_hub.dart';

/// Dedicated global search (BRD §10): local, Arabic-normalized, filters,
/// opens the original record, back preserves query/filter/scroll.
class GlobalSearchScreen extends StatefulWidget {
  final MidadStore store;
  final FilePickerAdapter filePicker;
  const GlobalSearchScreen({
    super.key,
    required this.store,
    this.filePicker = const SystemFilePickerAdapter(),
  });
  @override
  State<GlobalSearchScreen> createState() => _State();
}

class _State extends State<GlobalSearchScreen> {
  String query = '';
  String filter = 'all';
  final ctl = TextEditingController();

  IconData iconFor(String type) => switch (type) {
    'books' => Icons.menu_book_outlined,
    'quotes' => Icons.format_quote_outlined,
    'writing' => Icons.edit_note_outlined,
    'ideas' => Icons.lightbulb_outline,
    'salon' => Icons.forum_outlined,
    'assets' => Icons.attach_file_outlined,
    _ => Icons.sticky_note_2_outlined,
  };

  String labelFor(String type) => switch (type) {
    'books' => AppStrings.filterBooks,
    'quotes' => AppStrings.filterQuotes,
    'writing' => AppStrings.filterWriting,
    'ideas' => AppStrings.filterIdeas,
    'salon' => AppStrings.filterSalon,
    'assets' => 'المرفقات',
    _ => AppStrings.filterNotes,
  };

  void open(SearchHit hit) {
    final store = widget.store;
    switch (hit.type) {
      case 'books':
        final book = store.bookById(hit.id);
        if (book == null) {
          midadSnack(context, AppStrings.resultUnavailable);
          return;
        }
        openBook(context, store, book, filePicker: widget.filePicker);
      case 'quotes':
        final q = store.quotes.where((e) => e.id == hit.id).firstOrNull;
        if (q == null) {
          midadSnack(context, AppStrings.resultUnavailable);
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuoteFormPage(store: store, existing: q),
          ),
        );
      case 'writing':
        final w = store.writings.where((e) => e.id == hit.id).firstOrNull;
        if (w == null) {
          midadSnack(context, AppStrings.resultUnavailable);
          return;
        }
        openEditor(context, store, entry: w, filePicker: widget.filePicker);
      case 'salon':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SalonDetailPage(
              store: store,
              sessionId: hit.id,
              filePicker: widget.filePicker,
            ),
          ),
        );
      case 'assets':
        final asset = V14(store, filePicker: widget.filePicker).byId(hit.id);
        if (asset != null) {
          V14(store, filePicker: widget.filePicker).openAsset(context, asset);
        }
      case 'notes':
        final n = store.notes.where((e) => e.id == hit.id).firstOrNull;
        final book = n == null ? null : store.bookById(n.bookId);
        if (book == null) {
          midadSnack(context, AppStrings.resultUnavailable);
          return;
        }
        openBook(context, store, book, filePicker: widget.filePicker);
      default:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                WritingScreen(store: store, filePicker: widget.filePicker),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.searchTitle)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final hits = query.trim().isEmpty
              ? <SearchHit>[]
              : store.globalSearch(query, filter);
          return ListView(
            key: const PageStorageKey('global-search'),
            padding: const EdgeInsets.all(16),
            children: [
              MidadSearchField(
                hint: AppStrings.searchHint,
                controller: ctl,
                onChanged: (v) => setState(() => query = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (key, label) in [
                      ('all', AppStrings.filterAll),
                      ('books', AppStrings.filterBooks),
                      ('quotes', AppStrings.filterQuotes),
                      ('writing', AppStrings.filterWriting),
                      ('ideas', AppStrings.filterIdeas),
                      ('salon', AppStrings.filterSalon),
                      ('notes', AppStrings.filterNotes),
                      ('assets', 'المرفقات'),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: FilterChipX(
                          label: label,
                          selected: filter == key,
                          onTap: () => setState(() => filter = key),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (query.trim().isEmpty)
                EmptyState(
                  message: AppStrings.searchEmptyHint,
                  icon: Icons.search_outlined,
                )
              else if (hits.isEmpty)
                EmptyState(
                  message: AppStrings.noResults,
                  icon: Icons.search_off_outlined,
                )
              else
                for (final hit in hits)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BaseCard(
                      onTap: () => open(hit),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(iconFor(hit.type)),
                        title: Text(
                          hit.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${labelFor(hit.type)}${hit.subtitle.isEmpty ? '' : ' · ${hit.subtitle}'}',
                        ),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
