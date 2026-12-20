import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';
import '../library/library_screen.dart';
import '../quotes/quotes_screen.dart';
import '../writing/writing_screen.dart';

/// My Desk in the exact BRD §8.2 order.
class HomeScreen extends StatefulWidget {
  final MidadStore store;
  final void Function(int) goTo;
  const HomeScreen({super.key, required this.store, required this.goTo});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  final ideaCtl = TextEditingController();
  int quoteBrowse = 0;

  String get greeting {
    final h = DateTime.now().hour;
    if (h < 5) return AppStrings.goodNight;
    if (h < 12) return AppStrings.goodMorning;
    if (h < 17) return AppStrings.goodAfternoon;
    if (h < 22) return AppStrings.goodEvening;
    return AppStrings.goodNight;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = context.palette;
        final reading = store.readingBooks;
        final daily = store.quoteOfDay();
        Quote? shownQuote = daily;
        if (daily != null && quoteBrowse != 0 && store.quotes.isNotEmpty) {
          final sorted = [...store.quotes]
            ..sort((a, b) => a.id.compareTo(b.id));
          final idx =
              (sorted.indexWhere((q) => q.id == daily.id) + quoteBrowse) %
              sorted.length;
          shownQuote = sorted[idx < 0 ? idx + sorted.length : idx];
        }
        final stats = store.deskStats;
        final recent = store.writings.isEmpty
            ? null
            : ([
                ...store.writings,
              ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt))).first;
        final planBook = store.bookById(store.prefs.planBookId);
        return ListView(
          key: const PageStorageKey('desk'),
          padding: const EdgeInsets.all(16),
          children: [
            // 1. Editorial welcome
            Text(
              '$greeting، ${AppConfig.ownerFirstName}',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: p.heading,
                height: 1.4,
              ),
            ),
            Text(
              fmtDate(DateTime.now()),
              style: TextStyle(color: p.muted, fontSize: 16),
            ),
            Text(
              AppStrings.literaryLine,
              style: TextStyle(color: p.text, fontSize: 18, height: 1.7),
            ),
            Text(
              AppStrings.libraryOf(AppConfig.ownerName),
              style: TextStyle(color: p.muted),
            ),
            const SizedBox(height: 20),
            // 2. Currently reading
            const SectionHeader(
              title: AppStrings.currentlyReading,
              icon: Icons.auto_stories_outlined,
            ),
            if (reading.isEmpty)
              EmptyState(
                message: AppStrings.deskEmptyBody,
                icon: Icons.menu_book_outlined,
                actionLabel: AppStrings.library,
                onAction: () => widget.goTo(1),
              )
            else
              for (final book in reading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BaseCard(
                    onTap: () => openBook(context, store, book),
                    child: Row(
                      children: [
                        BookCover(
                          title: book.title,
                          author: book.author,
                          colorIndex: book.coverColor,
                          width: 64,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                book.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: p.heading,
                                ),
                              ),
                              Text(
                                book.author,
                                style: TextStyle(color: p.muted),
                              ),
                              if (book.pages > 0) ...[
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: book.progress,
                                  minHeight: 7,
                                  borderRadius: BorderRadius.circular(99),
                                  backgroundColor: p.softSurface,
                                  color: p.primary,
                                ),
                                Text(
                                  AppStrings.bookProgress(
                                    book.currentPage,
                                    book.pages,
                                    book.progressPercent,
                                  ),
                                ),
                              ],
                              Text(
                                '${AppStrings.sortLastActivity}: ${fmtDate(book.lastActivity)}',
                                style: TextStyle(color: p.muted, fontSize: 12),
                              ),
                              const SizedBox(height: 8),
                              MidadPrimaryButton(
                                label: AppStrings.continueReading,
                                height: 36,
                                onPressed: () => openBook(context, store, book),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            // 3. Quote of the day
            const SectionHeader(
              title: AppStrings.quoteOfDay,
              icon: Icons.format_quote_outlined,
            ),
            if (shownQuote == null)
              EmptyState(
                message: AppStrings.noQuotesForDay,
                icon: Icons.format_quote_outlined,
                actionLabel: AppStrings.newQuote,
                onAction: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuoteFormPage(store: store),
                  ),
                ),
              )
            else ...[
              QuoteCard(
                text: shownQuote.text,
                author: shownQuote.author,
                source: shownQuote.source,
                page: shownQuote.page,
                fontSize: store.prefs.readingTextSize,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        QuoteFormPage(store: store, existing: shownQuote),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MidadIconButton(
                    icon: Icons.chevron_right,
                    label: AppStrings.browseQuotes,
                    onPressed: () => setState(() => quoteBrowse--),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuotesScreen(store: store),
                      ),
                    ),
                    child: Text(AppStrings.browseQuotes),
                  ),
                  MidadIconButton(
                    icon: Icons.chevron_left,
                    label: AppStrings.browseQuotes,
                    onPressed: () => setState(() => quoteBrowse++),
                  ),
                ],
              ),
            ],
            // 4. Three statistics
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: StatisticCard(
                    value: '${stats.finished}',
                    label: AppStrings.statFinished,
                    icon: Icons.check_circle_outline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatisticCard(
                    value: '${stats.pages}',
                    label: AppStrings.statPages,
                    icon: Icons.menu_book_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatisticCard(
                    value: AppStrings.minutesShort(stats.minutes),
                    label: AppStrings.statTime,
                    icon: Icons.schedule_outlined,
                  ),
                ),
              ],
            ),
            // 5. Quick idea capture inline
            const SectionHeader(
              title: AppStrings.quickIdea,
              icon: Icons.lightbulb_outline,
            ),
            BaseCard(
              child: Column(
                children: [
                  TextField(
                    controller: ideaCtl,
                    maxLines: 3,
                    style: TextStyle(
                      fontSize: store.prefs.writingTextSize,
                      height: 1.8,
                    ),
                    decoration: InputDecoration(
                      hintText: AppStrings.quickIdeaHint,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: MidadPrimaryButton(
                      label: AppStrings.save,
                      height: 44,
                      onPressed: () {
                        if (ideaCtl.text.trim().isEmpty) return;
                        store.upsertIdea(QuickIdea(text: ideaCtl.text.trim()));
                        ideaCtl.clear();
                        midadSnack(context, AppStrings.ideaSaved);
                      },
                    ),
                  ),
                ],
              ),
            ),
            // 6. Recent writing
            const SectionHeader(
              title: AppStrings.recentWriting,
              icon: Icons.edit_note_outlined,
            ),
            if (recent == null)
              EmptyState(
                message: AppStrings.writingsEmpty,
                icon: Icons.edit_note_outlined,
              )
            else
              WritingCard(
                title: recent.title.isEmpty
                    ? AppStrings.untitledEntry
                    : recent.title,
                excerpt: recent.body.replaceAll(RegExp(r'[*#]'), ''),
                category: recent.category,
                dateLabel: fmtDate(recent.updatedAt),
                draft: recent.status != 'complete',
                onTap: () => openEditor(context, store, entry: recent),
              ),
            if (recent != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => openEditor(context, store, entry: recent),
                  child: Text(AppStrings.continueWriting),
                ),
              ),
            // 7. Next reading plan (optional)
            const SectionHeader(
              title: AppStrings.nextReadingPlan,
              icon: Icons.event_note_outlined,
            ),
            BaseCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (planBook == null && store.prefs.nextPlan.isEmpty)
                    Text(AppStrings.noPlan, style: TextStyle(color: p.muted))
                  else ...[
                    if (planBook != null)
                      Text(
                        planBook.title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: p.heading,
                        ),
                      ),
                    if (store.prefs.nextPlan.isNotEmpty)
                      Text(store.prefs.nextPlan),
                    if (store.prefs.planPageTarget > 0)
                      Text(
                        '${AppStrings.planPageTarget}: ${store.prefs.planPageTarget}',
                      ),
                    if (store.prefs.nextPlanDate != null)
                      Text(fmtDate(store.prefs.nextPlanDate!)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      MidadSecondaryButton(
                        label: planBook == null && store.prefs.nextPlan.isEmpty
                            ? AppStrings.addPlan
                            : AppStrings.editPlan,
                        height: 36,
                        onPressed: () => _planDialog(context),
                      ),
                      if (planBook != null || store.prefs.nextPlan.isNotEmpty)
                        TextButton(
                          onPressed: () => store.updatePrefs((pr) {
                            pr.planBookId = null;
                            pr.nextPlan = '';
                            pr.planPageTarget = 0;
                            pr.nextPlanDate = null;
                          }),
                          child: Text(AppStrings.delete),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Future<void> _planDialog(BuildContext context) async {
    final store = widget.store;
    String? bookId = store.prefs.planBookId;
    final noteCtl = TextEditingController(text: store.prefs.nextPlan);
    final pageCtl = TextEditingController(
      text: store.prefs.planPageTarget == 0
          ? ''
          : '${store.prefs.planPageTarget}',
    );
    DateTime? when = store.prefs.nextPlanDate;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(AppStrings.nextReadingPlan),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: bookId,
                  decoration: InputDecoration(labelText: AppStrings.planBook),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('—')),
                    for (final b in store.books)
                      DropdownMenuItem(value: b.id, child: Text(b.title)),
                  ],
                  onChanged: (v) => setD(() => bookId = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtl,
                  decoration: InputDecoration(
                    labelText: AppStrings.nextSessionHint,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pageCtl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: AppStrings.planPageTarget,
                  ),
                ),
                ListTile(
                  title: Text(AppStrings.planWhen),
                  subtitle: Text(when == null ? '—' : fmtDate(when!)),
                  trailing: const Icon(Icons.calendar_month_outlined),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: c,
                      initialDate: when ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setD(() => when = d);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(AppStrings.save),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      store.updatePrefs((pr) {
        pr.planBookId = bookId;
        pr.nextPlan = noteCtl.text.trim();
        pr.planPageTarget = parseArabicInt(pageCtl.text) ?? 0;
        pr.nextPlanDate = when;
      });
      midadSnack(context, AppStrings.planSaved);
    }
  }
}
