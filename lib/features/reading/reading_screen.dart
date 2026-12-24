import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';
import 'session_clock.dart';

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
              _UnfinishedSessionBanner(store: store),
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

/// Live session with pause/resume (BRD §5.9).
///
/// Report item 3-2: elapsed time comes from timestamps
/// ([ReadingSessionClock]), so turning the screen off or
/// backgrounding the app while reading a paper book keeps counting;
/// only the manual pause button stops the clock. The session state
/// is persisted on every transition, so if the system kills the app
/// the session is offered for resume instead of being lost.
///
/// Report item 3-3: back navigation asks «تحفظ الجلسة؟» instead of
/// silently discarding the session.
class SessionRunnerPage extends StatefulWidget {
  final MidadStore store;
  final Book book;

  /// Injectable for tests; production persists through the
  /// `midad/prefs` channel under its own key.
  final ActiveSessionStore? sessionStore;
  const SessionRunnerPage({
    super.key,
    required this.store,
    required this.book,
    this.sessionStore,
  });
  @override
  State<SessionRunnerPage> createState() => _RunnerState();
}

enum _LeaveChoice { save, discard, stay }

class _RunnerState extends State<SessionRunnerPage>
    with WidgetsBindingObserver {
  late final ActiveSessionStore sessionStore =
      widget.sessionStore ?? ActiveSessionStore();
  ReadingSessionClock clock = ReadingSessionClock();
  Timer? ticker;
  late DateTime startAt = DateTime.now();
  late int startPage = widget.book.currentPage;

  /// False until the stored-session check finishes, so a previous
  /// unfinished session is never overwritten before it is read.
  bool ready = false;
  bool finished = false;

  bool get running => clock.running;
  int get seconds => clock.elapsedSeconds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      // Display refresh only; elapsed time is derived from
      // timestamps, so suspended ticks lose nothing.
      if (mounted && clock.running) setState(() {});
    });
    _restoreOrStart();
  }

  Future<void> _restoreOrStart() async {
    final stored = await sessionStore.load();
    if (!mounted) return;
    if (stored == null) {
      clock.start(at: startAt);
      ready = true;
      _persist();
      if (mounted) setState(() {});
      return;
    }
    if (stored.bookId == widget.book.id) {
      _adopt(stored);
      return;
    }
    // An unfinished session for another book exists. Never silently
    // overwrite it: let the user resume it, discard it, or go back.
    final other = widget.store.bookById(stored.bookId);
    final choice = await showDialog<_LeaveChoice>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('جلسة غير منتهية'),
        content: Text(
          'توجد جلسة قراءة غير منتهية لكتاب «${stored.bookTitle}». '
          'استئنافها أم تجاهلها وبدء جلسة جديدة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, _LeaveChoice.stay),
            child: Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, _LeaveChoice.discard),
            child: const Text('تجاهلها'),
          ),
          if (other != null)
            FilledButton(
              onPressed: () => Navigator.pop(c, _LeaveChoice.save),
              child: const Text('استئنافها'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case _LeaveChoice.save:
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SessionRunnerPage(
              store: widget.store,
              book: other!,
              sessionStore: widget.sessionStore,
            ),
          ),
        );
      case _LeaveChoice.discard:
        await sessionStore.clear();
        if (!mounted) return;
        startAt = DateTime.now();
        clock.start(at: startAt);
        ready = true;
        _persist();
        setState(() {});
      case _LeaveChoice.stay:
      case null:
        Navigator.pop(context);
    }
  }

  void _adopt(ActiveReadingSession stored) {
    startAt = stored.startAt;
    startPage = stored.startPage;
    // Adopt the stored clock as-is: if it was running, screen-off
    // and process-dead time counts; if manually paused, it does not.
    clock = stored.clock;
    ready = true;
    _persist();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!ready || finished) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Persist, but do NOT pause: reading continues with the
      // screen off (report item 3-2).
      _persist();
    } else if (state == AppLifecycleState.resumed) {
      if (mounted) setState(() {}); // elapsed jumped by wall clock
    }
  }

  void _persist() {
    if (!ready || finished) return;
    sessionStore.save(
      ActiveReadingSession(
        bookId: widget.book.id,
        bookTitle: widget.book.title,
        startAt: startAt,
        startPage: startPage,
        clock: clock,
      ),
    );
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String get clockLabel {
    final total = clock.elapsedSeconds;
    final h = total ~/ 3600;
    final m = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
    final sec = (total % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$sec' : '$m:$sec';
  }

  void _togglePause() {
    setState(() {
      if (clock.running) {
        clock.pause();
      } else {
        clock.resume();
      }
    });
    _persist();
  }

  Future<void> _finish() async {
    final wasRunning = clock.running;
    clock.pause();
    _persist();
    if (mounted) setState(() {});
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
    if (!mounted) return;
    if (ok == true) {
      final pagesRead = parseArabicInt(pagesCtl.text) ?? 0;
      finished = true;
      widget.store.addSession(
        ReadingSession(
          bookId: widget.book.id,
          bookTitle: widget.book.title,
          date: DateTime.now(),
          startAt: startAt,
          endAt: DateTime.now(),
          minutes: (clock.elapsedSeconds / 60).ceil(),
          pagesRead: pagesRead,
          startPage: startPage,
          endPage: startPage + pagesRead,
          note: noteCtl.text.trim(),
        ),
      );
      await sessionStore.clear();
      if (mounted) Navigator.pop(context);
    } else if (wasRunning) {
      clock.resume();
      _persist();
      setState(() {});
    }
  }

  /// Back navigation (report item 3-3): ask instead of losing the
  /// session. Returns true when the page may actually pop.
  Future<bool> _confirmLeave() async {
    if (!ready || finished) return true;
    if (clock.elapsedSeconds == 0 && !clock.running) {
      await sessionStore.clear();
      return true;
    }
    final wasRunning = clock.running;
    clock.pause();
    _persist();
    if (mounted) setState(() {});
    final choice = await showDialog<_LeaveChoice>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تحفظ الجلسة؟'),
        content: Text(
          'مرّ على جلسة القراءة $clockLabel. '
          'حفظها الآن أم تجاهلها؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, _LeaveChoice.stay),
            child: Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, _LeaveChoice.discard),
            child: const Text('تجاهل الجلسة'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, _LeaveChoice.save),
            child: Text(AppStrings.saveSession),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    switch (choice) {
      case _LeaveChoice.save:
        await _finish();
        return false; // _finish pops itself on save
      case _LeaveChoice.discard:
        finished = true;
        await sessionStore.clear();
        return true;
      case _LeaveChoice.stay:
      case null:
        if (wasRunning) {
          clock.resume();
          _persist();
          setState(() {});
        }
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave() && mounted) navigator.pop();
      },
      child: Scaffold(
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
                  clock.running
                      ? AppStrings.sessionRunning
                      : AppStrings.sessionPaused,
                  style: TextStyle(color: p.muted, fontSize: 18),
                ),
                Semantics(
                  label: clockLabel,
                  child: Text(
                    clockLabel,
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
                      label: clock.running
                          ? AppStrings.pauseTimer
                          : AppStrings.resumeTimer,
                      icon: clock.running
                          ? Icons.pause_outlined
                          : Icons.play_arrow_outlined,
                      height: 52,
                      onPressed: ready ? _togglePause : null,
                    ),
                    const SizedBox(width: 12),
                    MidadPrimaryButton(
                      label: AppStrings.finishSession,
                      icon: Icons.check_outlined,
                      height: 52,
                      onPressed: ready ? _finish : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Discovers a session left unfinished by a process kill and offers
/// to resume or discard it (report item 3-2), so recovery does not
/// depend on opening the same book again.
class _UnfinishedSessionBanner extends StatefulWidget {
  final MidadStore store;
  const _UnfinishedSessionBanner({required this.store});
  @override
  State<_UnfinishedSessionBanner> createState() =>
      _UnfinishedSessionBannerState();
}

class _UnfinishedSessionBannerState extends State<_UnfinishedSessionBanner> {
  final ActiveSessionStore sessionStore = ActiveSessionStore();
  ActiveReadingSession? stored;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await sessionStore.load();
    if (mounted) setState(() => stored = loaded);
  }

  @override
  Widget build(BuildContext context) {
    final session = stored;
    if (session == null) return const SizedBox.shrink();
    final book = widget.store.bookById(session.bookId);
    final minutes = (session.clock.elapsedSeconds / 60).ceil();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: BaseCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'جلسة قراءة غير منتهية',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.palette.heading,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '«${session.bookTitle}» — ${AppStrings.minutesShort(minutes)} '
              'منذ ${fmtDate(session.startAt)}',
              style: TextStyle(color: context.palette.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (book != null)
                  MidadPrimaryButton(
                    label: 'استئناف الجلسة',
                    icon: Icons.play_arrow_outlined,
                    height: 44,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SessionRunnerPage(
                            store: widget.store,
                            book: book,
                          ),
                        ),
                      );
                      _load();
                    },
                  ),
                const SizedBox(width: 10),
                MidadSecondaryButton(
                  label: 'تجاهل الجلسة',
                  height: 44,
                  onPressed: () async {
                    await sessionStore.clear();
                    _load();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
