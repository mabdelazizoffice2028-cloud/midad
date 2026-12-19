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
    final weekAgo = DateTime.now().subtract(Duration(days: 7));
    final weekMinutes = store.sessions
        .where((s) => s.date.isAfter(weekAgo))
        .fold(0, (sum, s) => sum + s.minutes);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SessionFormPage(store: store)),
        ),
        icon: Icon(Icons.add),
        label: Text(AppStrings.newSession),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          Row(
            children: [
              Expanded(
                child: Card(
                  child: ListTile(
                    leading: Icon(Icons.timer_outlined, color: AppColors.gold),
                    title: Text(AppStrings.minutesCount(store.totalMinutes)),
                    subtitle: Text(AppStrings.totalReading),
                  ),
                ),
              ),
              Expanded(
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.calendar_view_week,
                      color: AppColors.gold,
                    ),
                    title: Text(AppStrings.minutesCount(weekMinutes)),
                    subtitle: Text(AppStrings.last7Days),
                  ),
                ),
              ),
              Expanded(
                child: Card(
                  child: ListTile(
                    leading: Icon(Icons.menu_book, color: AppColors.gold),
                    title: Text(AppStrings.pagesCount(store.totalPagesRead)),
                    subtitle: Text(AppStrings.pagesReadLabel),
                  ),
                ),
              ),
            ],
          ),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppStrings.last7Days,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Chip(
                        avatar: Icon(
                          Icons.local_fire_department_outlined,
                          size: 16,
                        ),
                        label: Text(
                          '${AppStrings.streakLabel}: ${AppStrings.streakValue(store.readingStreak)}',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final days = store.lastDaysMinutes(7);
                      final max = days.fold(1, (a, b) => a > b ? a : b);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final m in days)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 3),
                                child: Column(
                                  children: [
                                    Container(
                                      height: 8 + 56 * (m / max),
                                      decoration: BoxDecoration(
                                        color: m == 0
                                            ? AppColors.beige
                                            : AppColors.gold,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      '$m',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  SizedBox(height: 10),
                  Text(
                    '${AppStrings.monthMinutes}: ${store.minutesInMonth(DateTime.now())} · ${AppStrings.todayGoal}: ${store.minutesOn(DateTime.now())}/${store.prefs.dailyGoalMinutes}',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          sectionTitle(AppStrings.mySessions, icon: Icons.history_edu),
          if (store.sessions.isEmpty)
            emptyState(AppStrings.sessionsEmpty, Icons.auto_stories_outlined)
          else
            ...store.sessions.map(
              (s) => Card(
                child: ListTile(
                  leading: Icon(Icons.auto_stories, color: AppColors.blue),
                  title: Text(s.bookTitle),
                  subtitle: Text(
                    AppStrings.sessionLine(
                          fmtDate(s.date),
                          s.minutes,
                          s.pagesRead,
                        ) +
                        (s.note.isEmpty ? '' : '\n${s.note}'),
                  ),
                  isThreeLine: s.note.isNotEmpty,
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                SessionFormPage(store: store, session: s),
                          ),
                        );
                      } else if (v == 'delete' &&
                          await confirmDelete(
                            context,
                            AppStrings.thisSession,
                          )) {
                        store.deleteSession(s.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.deleted),
                              action: SnackBarAction(
                                label: AppStrings.undo,
                                onPressed: store.undoDeleteSession,
                              ),
                            ),
                          );
                        }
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
      ),
    );
  }
}

class SessionFormPage extends StatefulWidget {
  final MidadStore store;
  final Book? initialBook;
  final ReadingSession? session;
  const SessionFormPage({
    super.key,
    required this.store,
    this.initialBook,
    this.session,
  });
  @override
  State<SessionFormPage> createState() => _SessionFormState();
}

class _SessionFormState extends State<SessionFormPage> {
  late String? bookId = widget.session?.bookId ?? widget.initialBook?.id;
  late final freeTitle = TextEditingController(
    text: widget.session?.bookId == null ? widget.session?.bookTitle ?? '' : '',
  );
  late final minutes = TextEditingController(
    text: '${widget.session?.minutes ?? 30}',
  );
  late final pagesRead = TextEditingController(
    text: '${widget.session?.pagesRead ?? 10}',
  );
  late final note = TextEditingController(text: widget.session?.note ?? '');
  late DateTime date = widget.session?.date ?? DateTime.now();
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _running = false;

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      _timer = Timer.periodic(Duration(seconds: 1), (_) {
        setState(() => _elapsedSeconds++);
      });
      setState(() => _running = true);
    }
  }

  String get _elapsedLabel {
    final m = _elapsedSeconds ~/ 60;
    final sec = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [freeTitle, minutes, pagesRead, note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final books = widget.store.books;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.session == null
              ? AppStrings.newSessionTitle
              : AppStrings.editSession,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.sand,
            child: ListTile(
              leading: Icon(Icons.timer_outlined, color: AppColors.brown),
              title: Text(
                '${AppStrings.readingTimer} · $_elapsedLabel',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              subtitle: Text(
                _running ? AppStrings.pauseTimer : AppStrings.startTimer,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      _running ? Icons.pause_circle : Icons.play_circle,
                    ),
                    color: AppColors.blue,
                    onPressed: _toggleTimer,
                  ),
                  TextButton(
                    onPressed: _elapsedSeconds == 0
                        ? null
                        : () => setState(
                            () => minutes.text =
                                '${(_elapsedSeconds / 60).ceil()}',
                          ),
                    child: Text(AppStrings.useTimerMinutes),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 12),
          if (books.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              initialValue: bookId,
              decoration: fieldDec(AppStrings.bookFromLibraryField),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(AppStrings.otherBook),
                ),
                ...books.map(
                  (b) => DropdownMenuItem(value: b.id, child: Text(b.title)),
                ),
              ],
              onChanged: (v) => setState(() => bookId = v),
            ),
            SizedBox(height: 12),
          ],
          if (bookId == null) ...[
            TextField(
              controller: freeTitle,
              decoration: fieldDec(AppStrings.readTitleField),
            ),
            SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: minutes,
                  keyboardType: TextInputType.number,
                  decoration: fieldDec(AppStrings.minutesField),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: pagesRead,
                  keyboardType: TextInputType.number,
                  decoration: fieldDec(AppStrings.pagesReadField),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            tileColor: AppColors.card,
            leading: Icon(Icons.calendar_today, color: AppColors.gold),
            title: Text(AppStrings.dateLabel(fmtDate(date))),
            trailing: Icon(Icons.edit_calendar_outlined),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) setState(() => date = picked);
            },
          ),
          SizedBox(height: 12),
          TextField(
            controller: note,
            maxLines: 2,
            decoration: fieldDec(
              AppStrings.noteField,
              hint: AppStrings.sessionNoteHint,
            ),
          ),
          if (bookId != null)
            Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                AppStrings.sessionAdvancesBook,
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          SizedBox(height: 24),
          FilledButton.icon(
            icon: Icon(Icons.save_outlined),
            label: Text(AppStrings.saveSession),
            onPressed: () {
              final book = widget.store.bookById(bookId);
              final title = book?.title ?? freeTitle.text.trim();
              if (title.isEmpty) {
                snack(context, AppStrings.chooseOrTypeBook);
                return;
              }
              final session = ReadingSession(
                id: widget.session?.id,
                bookId: bookId,
                bookTitle: title,
                date: date,
                minutes: parseArabicInt(minutes.text) ?? 0,
                pagesRead: parseArabicInt(pagesRead.text) ?? 0,
                note: note.text.trim(),
              );
              if (widget.session == null) {
                widget.store.addSession(session);
              } else {
                widget.store.updateSession(session);
              }
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
