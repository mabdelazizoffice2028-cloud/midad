import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

class ReadingScreen extends StatelessWidget {
  final MidadStore store;
  const ReadingScreen({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.readingLogSection)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final stats = store.deskStats;
          final week = store.lastDaysMinutes(7);
          final maxWeek = week.fold(0, (a, b) => a > b ? a : b);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageHeader(
                title: AppStrings.journeyTitle,
                description: AppStrings.journeyNote,
              ),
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
              const SizedBox(height: 12),
              DashboardCard(
                title: AppStrings.last7Days,
                icon: Icons.bar_chart_outlined,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final m in week)
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              height: maxWeek == 0 ? 4 : 8 + 64 * (m / maxWeek),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: context.palette.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            Text(
                              '$m',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.palette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusChip(
                    label:
                        '${AppStrings.streakLabel}: ${AppStrings.streakValue(store.readingStreak)}',
                  ),
                  StatusChip(
                    label:
                        '${AppStrings.monthMinutes}: ${store.minutesInMonth(DateTime.now())}',
                  ),
                  StatusChip(
                    label:
                        '${AppStrings.finishedThisYearLabel}: ${store.finishedThisYear}',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: MidadPrimaryButton(
                  label: AppStrings.newSessionTitle,
                  icon: Icons.add,
                  height: 52,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SessionFormPage(store: store),
                    ),
                  ),
                ),
              ),
              const SectionHeader(
                title: AppStrings.mySessions,
                icon: Icons.history_edu_outlined,
              ),
              if (store.sessions.isEmpty)
                EmptyState(message: AppStrings.sessionsEmpty)
              else
                for (final s in store.sessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BaseCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.bookTitle),
                        subtitle: Text(
                          '${AppStrings.sessionLine(fmtDate(s.date), s.minutes, s.pagesRead)}${s.note.isEmpty ? '' : '\n${s.note}'}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'edit') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SessionFormPage(
                                    store: store,
                                    existing: s,
                                  ),
                                ),
                              );
                            } else {
                              store.deleteSession(s.id);
                              midadSnack(
                                context,
                                AppStrings.deleted,
                                onUndo: store.undoDeleteSession,
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text(AppStrings.edit),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(AppStrings.delete),
                            ),
                          ],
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

class SessionFormPage extends StatefulWidget {
  final MidadStore store;
  final Book? book;
  final ReadingSession? existing;
  const SessionFormPage({
    super.key,
    required this.store,
    this.book,
    this.existing,
  });
  @override
  State<SessionFormPage> createState() => _SessionFormState();
}

class _SessionFormState extends State<SessionFormPage> {
  late String? bookId = widget.existing?.bookId ?? widget.book?.id;
  late final title = TextEditingController(
    text: widget.existing?.bookTitle ?? widget.book?.title ?? '',
  );
  late final minutes = TextEditingController(
    text: (widget.existing?.minutes ?? 0) == 0
        ? ''
        : '${widget.existing!.minutes}',
  );
  late final pages = TextEditingController(
    text: (widget.existing?.pagesRead ?? 0) == 0
        ? ''
        : '${widget.existing!.pagesRead}',
  );
  late final note = TextEditingController(text: widget.existing?.note ?? '');
  late DateTime date = widget.existing?.date ?? DateTime.now();

  void _save() {
    final book = widget.store.bookById(bookId);
    final t = book?.title ?? title.text.trim();
    if (t.isEmpty) {
      midadSnack(context, AppStrings.chooseOrTypeBook);
      return;
    }
    final session = ReadingSession(
      id: widget.existing?.id,
      bookId: bookId,
      bookTitle: t,
      date: date,
      minutes: parseArabicInt(minutes.text) ?? 0,
      pagesRead: parseArabicInt(pages.text) ?? 0,
      startPage: book?.currentPage,
      note: note.text.trim(),
    );
    if (widget.existing == null) {
      widget.store.addSession(session);
    } else {
      widget.store.updateSession(session);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null
              ? AppStrings.newSessionTitle
              : AppStrings.editSession,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String?>(
            initialValue: bookId,
            decoration: InputDecoration(
              labelText: AppStrings.bookFromLibraryField,
            ),
            items: [
              DropdownMenuItem(value: null, child: Text(AppStrings.otherBook)),
              for (final b in widget.store.books)
                DropdownMenuItem(value: b.id, child: Text(b.title)),
            ],
            onChanged: (v) => setState(() => bookId = v),
          ),
          const SizedBox(height: 12),
          if (bookId == null)
            MidadTextField(label: AppStrings.readTitleField, controller: title),
          Row(
            children: [
              Expanded(
                child: MidadTextField(
                  label: AppStrings.minutesField,
                  controller: minutes,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MidadTextField(
                  label: AppStrings.pagesReadField,
                  controller: pages,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          ListTile(
            title: Text(AppStrings.dateLabel(fmtDate(date))),
            trailing: const Icon(Icons.calendar_month_outlined),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => date = d);
            },
          ),
          MidadTextField(
            label: AppStrings.noteField,
            controller: note,
            hint: AppStrings.sessionNoteHint,
            maxLines: 3,
          ),
          Text(
            AppStrings.sessionAdvancesBook,
            style: TextStyle(color: context.palette.muted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: MidadPrimaryButton(
              label: AppStrings.saveSession,
              height: 52,
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}

/// Live session with pause/resume (BRD §5.9). Progress is preserved if the
/// app backgrounds because the session is only written on finish with the
/// actual elapsed active time — never fabricated.
class SessionRunnerPage extends StatefulWidget {
  final MidadStore store;
  final Book book;
  const SessionRunnerPage({super.key, required this.store, required this.book});
  @override
  State<SessionRunnerPage> createState() => _RunnerState();
}

class _RunnerState extends State<SessionRunnerPage>
    with WidgetsBindingObserver {
  Timer? timer;
  int seconds = 0;
  bool running = true;
  late final startAt = DateTime.now();
  late final startPage = widget.book.currentPage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (running && mounted) setState(() => seconds++);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && running) {
      setState(() => running = false); // auto-pause, keep elapsed time
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String get clock {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _finish() async {
    timer?.cancel();
    final pagesCtl = TextEditingController();
    final noteCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppStrings.finishSession),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pagesCtl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: AppStrings.pagesReadField),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtl,
              maxLines: 2,
              decoration: InputDecoration(labelText: AppStrings.noteField),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppStrings.saveSession),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      final pagesRead = parseArabicInt(pagesCtl.text) ?? 0;
      widget.store.addSession(
        ReadingSession(
          bookId: widget.book.id,
          bookTitle: widget.book.title,
          date: DateTime.now(),
          startAt: startAt,
          endAt: DateTime.now(),
          minutes: (seconds / 60).ceil(),
          pagesRead: pagesRead,
          startPage: startPage,
          endPage: startPage + pagesRead,
          note: noteCtl.text.trim(),
        ),
      );
      Navigator.pop(context);
    } else {
      _startTimer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: Text(widget.book.title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_stories_outlined, size: 56, color: p.primary),
              const SizedBox(height: 16),
              Text(
                running ? AppStrings.sessionRunning : AppStrings.sessionPaused,
                style: TextStyle(color: p.muted, fontSize: 18),
              ),
              Semantics(
                label: clock,
                child: Text(
                  clock,
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.bold,
                    color: p.heading,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MidadSecondaryButton(
                    label: running
                        ? AppStrings.pauseTimer
                        : AppStrings.resumeTimer,
                    icon: running
                        ? Icons.pause_outlined
                        : Icons.play_arrow_outlined,
                    height: 52,
                    onPressed: () => setState(() => running = !running),
                  ),
                  const SizedBox(width: 12),
                  MidadPrimaryButton(
                    label: AppStrings.finishSession,
                    icon: Icons.check_outlined,
                    height: 52,
                    onPressed: _finish,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
