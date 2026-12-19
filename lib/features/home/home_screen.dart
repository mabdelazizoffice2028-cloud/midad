import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';
import '../../data/catalog/world_authors.dart';
import '../../data/models/models.dart';
import '../library/library_screen.dart';

class HomeScreen extends StatefulWidget {
  final MidadStore store;
  final void Function(int index) goTo;
  const HomeScreen({super.key, required this.store, required this.goTo});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  final spark = TextEditingController();
  late final plan = TextEditingController(text: widget.store.prefs.nextPlan);
  @override
  void dispose() {
    spark.dispose();
    plan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final goTo = widget.goTo;
    final reading = store.readingBooks;
    final pinned = store.writings.where((w) => w.pinned).toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Container(
          padding: EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.blue, AppColors.blueLight],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.greeting(AppConfig.ownerFirstName),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 6),
              Text(
                AppStrings.tagline,
                style: TextStyle(color: AppColors.onBlue, height: 1.6),
              ),
              SizedBox(height: 4),
              Text(
                AppStrings.libraryOf(AppConfig.ownerName),
                style: TextStyle(color: AppColors.beige, fontSize: 13),
              ),
            ],
          ),
        ),
        SizedBox(height: 14),
        Row(
          children: [
            _stat(
              context,
              Icons.menu_book,
              '${store.books.length}',
              AppStrings.statBook,
            ),
            _stat(
              context,
              Icons.timer_outlined,
              '${store.minutesOn(DateTime.now())}',
              AppStrings.statMinutesToday,
            ),
            _stat(
              context,
              Icons.format_quote,
              '${store.quotes.length}',
              AppStrings.statQuote,
            ),
            _stat(
              context,
              Icons.edit_note,
              '${store.writings.length}',
              AppStrings.statWriting,
            ),
          ],
        ),
        sectionTitle(AppStrings.readingJourney, icon: Icons.route_outlined),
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
                      AppStrings.todayGoal,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${store.minutesOn(DateTime.now())}/${store.prefs.dailyGoalMinutes} ${AppStrings.minutesField}',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: store.todayGoalProgress,
                    minHeight: 10,
                    backgroundColor: AppColors.beige,
                    color: AppColors.gold,
                  ),
                ),
                SizedBox(height: 14),
                Row(
                  children: [
                    _journey(
                      Icons.local_fire_department_outlined,
                      '${store.readingStreak}',
                      AppStrings.streakDays,
                    ),
                    _journey(
                      Icons.calendar_month_outlined,
                      '${store.minutesInMonth(DateTime.now())}',
                      AppStrings.thisMonth,
                    ),
                    _journey(
                      Icons.emoji_events_outlined,
                      '${store.finishedThisYear}/${store.prefs.yearlyGoalBooks}',
                      AppStrings.finishedThisYearLabel,
                    ),
                  ],
                ),
                SizedBox(height: 14),
                _weekBars(store),
              ],
            ),
          ),
        ),
        sectionTitle(
          AppStrings.onMyDesk,
          icon: Icons.table_restaurant_outlined,
        ),
        if (reading.isEmpty)
          Card(
            child: ListTile(
              leading: Icon(Icons.auto_stories, color: AppColors.gold),
              title: Text(AppStrings.deskEmptyTitle),
              subtitle: Text(AppStrings.deskEmptyBody),
              trailing: Icon(Icons.arrow_back_ios, size: 16),
              onTap: () => goTo(1),
            ),
          )
        else
          ...reading.map((b) => BookCard(store: store, book: b)),
        if (store.writings.isNotEmpty) ...[
          sectionTitle(AppStrings.lastWriting, icon: Icons.edit_note_outlined),
          Card(
            child: ListTile(
              title: Text(
                ([...store.writings]
                      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)))
                    .first
                    .title,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                ([...store.writings]
                      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)))
                    .first
                    .body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Icon(Icons.arrow_back_ios, size: 16),
              onTap: () => goTo(4),
            ),
          ),
        ],
        if (store.quotes.isNotEmpty) ...[
          sectionTitle(AppStrings.quoteToKeep, icon: Icons.format_quote),
          Card(
            color: AppColors.sand,
            child: ListTile(
              title: Text(
                '«${store.quotes.first.text}»',
                style: TextStyle(height: 1.8),
              ),
              subtitle: Text(store.quotes.first.author),
              onTap: () => goTo(3),
            ),
          ),
        ],
        sectionTitle(AppStrings.quickSpark, icon: Icons.auto_awesome),
        Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: spark,
                    decoration: fieldDec(AppStrings.quickSparkHint),
                    onSubmitted: (_) => _saveSpark(context),
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.save,
                  icon: Icon(Icons.send, color: AppColors.blue),
                  onPressed: () => _saveSpark(context),
                ),
              ],
            ),
          ),
        ),
        sectionTitle(AppStrings.nextSession, icon: Icons.event_note_outlined),
        Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: plan,
                    decoration: fieldDec(AppStrings.nextSessionHint),
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.save,
                  icon: Icon(Icons.check_circle, color: AppColors.blue),
                  onPressed: () {
                    store.updatePrefs((p) => p.nextPlan = plan.text.trim());
                    snack(context, AppStrings.planSaved);
                  },
                ),
              ],
            ),
          ),
        ),
        sectionTitle(AppStrings.literatureWindow, icon: Icons.public_outlined),
        Builder(
          builder: (context) {
            final day = DateTime.now().difference(DateTime(2026)).inDays;
            final a = worldAuthors[day.abs() % worldAuthors.length];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.beige,
                  child: Icon(Icons.person_outline, color: AppColors.brown),
                ),
                title: Text(
                  a.name,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${a.country} · ${a.era}\n${AppStrings.famousWork(a.knownWork)}',
                ),
                isThreeLine: true,
                trailing: Icon(Icons.arrow_back_ios, size: 16),
                onTap: () => goTo(5),
              ),
            );
          },
        ),
        if (store.books.isNotEmpty) ...[
          sectionTitle(
            AppStrings.latestBooks,
            icon: Icons.new_releases_outlined,
          ),
          ...([...store.books]..sort((a, b) => b.addedAt.compareTo(a.addedAt)))
              .take(3)
              .map((b) => BookCard(store: store, book: b)),
        ],
        sectionTitle(AppStrings.quickAccess, icon: Icons.bolt_outlined),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _quick(
              context,
              Icons.library_books,
              AppStrings.library,
              () => goTo(1),
            ),
            _quick(
              context,
              Icons.history_edu,
              AppStrings.readingLog,
              () => goTo(2),
            ),
            _quick(
              context,
              Icons.format_quote,
              AppStrings.quotes,
              () => goTo(3),
            ),
            _quick(
              context,
              Icons.edit_note,
              AppStrings.writingNotebook,
              () => goTo(4),
            ),
            _quick(
              context,
              Icons.public,
              AppStrings.worldLiterature,
              () => goTo(5),
            ),
            _quick(
              context,
              Icons.menu_book,
              AppStrings.sunnahBooks,
              () => goTo(6),
            ),
            _quick(
              context,
              Icons.forum_outlined,
              AppStrings.salon,
              () => goTo(7),
            ),
          ],
        ),
        if (pinned.isNotEmpty) ...[
          sectionTitle(
            AppStrings.fromYourNotebook,
            icon: Icons.push_pin_outlined,
          ),
          Card(
            color: AppColors.sand,
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pinned.first.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.blue,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '«${pinned.first.body}»',
                    style: TextStyle(height: 1.9, fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _saveSpark(BuildContext context) {
    final text = spark.text.trim();
    if (text.isEmpty) return;
    widget.store.upsertWriting(
      WritingEntry(
        title: text.length > 40 ? '${text.substring(0, 40)}…' : text,
        body: text,
        kind: WritingKind.spark,
      ),
    );
    spark.clear();
    snack(context, AppStrings.sparkSaved);
  }

  Widget _journey(IconData icon, String value, String label) => Expanded(
    child: Column(
      children: [
        Icon(icon, color: AppColors.gold),
        SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppColors.muted),
        ),
      ],
    ),
  );

  Widget _weekBars(MidadStore store) {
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
                    height: 8 + 44 * (m / max),
                    decoration: BoxDecoration(
                      color: m == 0 ? AppColors.beige : AppColors.gold,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '$m',
                    style: TextStyle(fontSize: 10, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _stat(BuildContext c, IconData icon, String value, String label) =>
      Expanded(
        child: Card(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Icon(icon, color: AppColors.gold, size: 22),
                SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _quick(
    BuildContext c,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) => ActionChip(
    avatar: Icon(icon, size: 18, color: AppColors.blue),
    label: Text(label),
    backgroundColor: AppColors.blueSoft,
    onPressed: onTap,
  );
}
