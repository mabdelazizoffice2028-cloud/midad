import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/platform/file_picker_adapter.dart';
import '../../data/repositories/midad_store.dart';
import '../library/library_screen.dart';
import '../quotes/quotes_screen.dart';
import '../v14/v14_hub.dart';
import '../writing/writing_screen.dart';

/// My Desk in the exact BRD §8.2 order.
class HomeScreen extends StatefulWidget {
  final MidadStore store;
  final void Function(int) goTo;
  final FilePickerAdapter filePicker;

  /// Injectable for deterministic golden tests; defaults to now.
  final DateTime Function()? clock;
  const HomeScreen({
    super.key,
    required this.store,
    required this.goTo,
    this.filePicker = const SystemFilePickerAdapter(),
    this.clock,
  });
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  final ideaCtl = TextEditingController();
  int quoteBrowse = 0;

  String get greeting {
    final h = (widget.clock?.call() ?? DateTime.now()).hour;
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
        final textTheme = Theme.of(context).textTheme;
        return ListView(
          key: const PageStorageKey('desk'),
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            // 1. Editorial welcome — a calm hero panel: date first as a
            // quiet pill, then the greeting at display size, the literary
            // line, and whose library this is. Order is unchanged.
            FadeSlideIn(
              index: 0,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      p.softSurface.withValues(alpha: 0.75),
                      p.surfaceAlt.withValues(alpha: 0.45),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: p.border.withValues(alpha: 0.6)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.calendar_month_outlined,
                                  size: 16,
                                  color: p.primary,
                                ),
                                const SizedBox(width: AppSpacing.xs + 2),
                                Text(
                                  fmtDate(
                                    widget.clock?.call() ?? DateTime.now(),
                                  ),
                                  style: textTheme.labelMedium,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Semantics(
                            header: true,
                            child: Text(
                              '$greeting، ${AppConfig.ownerFirstName}',
                              style: textTheme.displayLarge,
                            ),
                          ),
                          Text(
                            AppStrings.literaryLine,
                            style: textTheme.bodyLarge,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            AppStrings.libraryOf(AppConfig.ownerName),
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: p.surface.withValues(alpha: 0.75),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.auto_stories_outlined,
                        size: 28,
                        color: p.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 2. Currently reading
            const SectionHeader(
              title: AppStrings.currentlyReading,
              icon: Icons.auto_stories_outlined,
            ),
            if (reading.isEmpty)
              EmptyState(
                title: AppStrings.deskEmptyTitle,
                message: AppStrings.deskEmptyBody,
                icon: Icons.menu_book_outlined,
                actionLabel: AppStrings.library,
                onAction: () => widget.goTo(1),
              )
            else
              for (final book in reading)
                FadeSlideIn(
                  index: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: BaseCard(
                      onTap: () => openBook(
                        context,
                        store,
                        book,
                        filePicker: widget.filePicker,
                      ),
                      child: Row(
                        children: [
                          V14(
                            store,
                            filePicker: widget.filePicker,
                          ).coverWidget(book, width: 72),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(book.title, style: textTheme.titleMedium),
                                Text(book.author, style: textTheme.bodySmall),
                                if (book.pages > 0) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Semantics(
                                    label: AppStrings.bookProgress(
                                      book.currentPage,
                                      book.pages,
                                      book.progressPercent,
                                    ),
                                    child: MidadProgressBar(
                                      value: book.progress,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    AppStrings.bookProgress(
                                      book.currentPage,
                                      book.pages,
                                      book.progressPercent,
                                    ),
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                                Text(
                                  '${AppStrings.sortLastActivity}: ${fmtDate(book.lastActivity)}',
                                  style: textTheme.labelSmall,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                MidadPrimaryButton(
                                  label: AppStrings.continueReading,
                                  height: 40,
                                  onPressed: () => openBook(
                                    context,
                                    store,
                                    book,
                                    filePicker: widget.filePicker,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
              AnimatedSwitcher(
                duration: AppMotion.duration(
                  context,
                  store.prefs.reducedMotion,
                  AppMotion.normal,
                ),
                switchInCurve: AppMotion.curve,
                switchOutCurve: AppMotion.exitCurve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.04),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: QuoteCard(
                  key: ValueKey(shownQuote.id),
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
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: StatisticCard(
                    value: '${stats.finished}',
                    label: AppStrings.statFinished,
                    icon: Icons.check_circle_outline,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: StatisticCard(
                    value: '${stats.pages}',
                    label: AppStrings.statPages,
                    icon: Icons.menu_book_outlined,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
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
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontSize: store.prefs.writingTextSize,
                      height: 1.8,
                    ),
                    decoration: InputDecoration(
                      hintText: AppStrings.quickIdeaHint,
                    ),
                  ),
                  if (ideaCtl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        AppStrings.wordCountLabel(countWords(ideaCtl.text)),
                        style: textTheme.labelSmall,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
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
                onTap: () => openEditor(
                  context,
                  store,
                  entry: recent,
                  filePicker: widget.filePicker,
                ),
              ),
            if (recent != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => openEditor(
                    context,
                    store,
                    entry: recent,
                    filePicker: widget.filePicker,
                  ),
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
                    Text(
                      AppStrings.noPlan,
                      style: textTheme.bodyMedium?.copyWith(color: p.muted),
                    )
                  else ...[
                    if (planBook != null)
                      Text(planBook.title, style: textTheme.titleMedium),
                    if (store.prefs.nextPlan.isNotEmpty)
                      Text(store.prefs.nextPlan),
                    if (store.prefs.planPageTarget > 0)
                      Text(
                        '${AppStrings.planPageTarget}: ${store.prefs.planPageTarget}',
                      ),
                    if (store.prefs.nextPlanDate != null)
                      Text(fmtDate(store.prefs.nextPlanDate!)),
                  ],
                  const SizedBox(height: AppSpacing.md),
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
            const SizedBox(height: AppSpacing.xl),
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
