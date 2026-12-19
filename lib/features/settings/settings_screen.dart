import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';

class SettingsScreen extends StatelessWidget {
  final MidadStore store;
  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Card(
          color: AppColors.sand,
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(Icons.auto_stories, size: 44, color: AppColors.brown),
                SizedBox(height: 8),
                Text(
                  AppStrings.appName,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppColors.brown,
                  ),
                ),
                Text(
                  AppStrings.tagline,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, height: 1.7),
                ),
                SizedBox(height: 12),
                Divider(),
                ListTile(
                  leading: Icon(Icons.person_outline, color: AppColors.blue),
                  title: Text(AppStrings.libraryOwner),
                  subtitle: Text(AppConfig.ownerName),
                ),
                ListTile(
                  leading: Icon(Icons.info_outline, color: AppColors.blue),
                  title: Text(AppStrings.versionLabel),
                  subtitle: Text(AppConfig.version),
                ),
                ListTile(
                  leading: Icon(Icons.wifi_off, color: AppColors.blue),
                  title: Text(AppStrings.privacyLabel),
                  subtitle: Text(AppStrings.privacyBody),
                ),
              ],
            ),
          ),
        ),
        sectionTitle(AppStrings.libraryInNumbers, icon: Icons.bar_chart),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.library_books, color: AppColors.gold),
                title: Text(AppStrings.booksLabel),
                trailing: Text('${store.books.length}'),
              ),
              ListTile(
                leading: Icon(Icons.history_edu, color: AppColors.gold),
                title: Text(AppStrings.sessionsLabel),
                trailing: Text('${store.sessions.length}'),
              ),
              ListTile(
                leading: Icon(Icons.format_quote, color: AppColors.gold),
                title: Text(AppStrings.quotes),
                trailing: Text('${store.quotes.length}'),
              ),
              ListTile(
                leading: Icon(Icons.edit_note, color: AppColors.gold),
                title: Text(AppStrings.writingsLabel),
                trailing: Text('${store.writings.length}'),
              ),
            ],
          ),
        ),
        sectionTitle(AppStrings.appearance, icon: Icons.palette_outlined),
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      ('light', AppStrings.themeLight),
                      ('sepia', AppStrings.themeSepia),
                      ('dark', AppStrings.themeDark),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: store.prefs.theme == value,
                        onSelected: (_) =>
                            store.updatePrefs((p) => p.theme = value),
                      ),
                  ],
                ),
                SizedBox(height: 12),
                Text(AppStrings.fontSizeLabel),
                Slider(
                  value: store.prefs.fontScale,
                  min: 0.85,
                  max: 1.4,
                  divisions: 11,
                  label: store.prefs.fontScale.toStringAsFixed(2),
                  onChanged: (v) => store.updatePrefs((p) => p.fontScale = v),
                ),
              ],
            ),
          ),
        ),
        sectionTitle(AppStrings.goalsSection, icon: Icons.flag_outlined),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.timer_outlined, color: AppColors.gold),
                title: Text(AppStrings.dailyGoalLabel),
                trailing: DropdownButton<int>(
                  value: store.prefs.dailyGoalMinutes,
                  underline: SizedBox.shrink(),
                  items: [
                    for (final m in [10, 15, 20, 30, 45, 60, 90])
                      DropdownMenuItem(value: m, child: Text('$m')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      store.updatePrefs((p) => p.dailyGoalMinutes = v);
                    }
                  },
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.emoji_events_outlined,
                  color: AppColors.gold,
                ),
                title: Text(AppStrings.yearlyGoalLabel),
                trailing: DropdownButton<int>(
                  value: store.prefs.yearlyGoalBooks,
                  underline: SizedBox.shrink(),
                  items: [
                    for (final m in [6, 12, 18, 24, 36, 50])
                      DropdownMenuItem(value: m, child: Text('$m')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      store.updatePrefs((p) => p.yearlyGoalBooks = v);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        sectionTitle(AppStrings.exportSection, icon: Icons.ios_share_outlined),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  Icons.table_chart_outlined,
                  color: AppColors.blue,
                ),
                title: Text(AppStrings.exportCsv),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: store.exportBooksCsv()),
                  );
                  if (context.mounted) {
                    snack(context, AppStrings.exportCopied);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.article_outlined, color: AppColors.blue),
                title: Text(AppStrings.exportMarkdown),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: store.exportMarkdown()),
                  );
                  if (context.mounted) {
                    snack(context, AppStrings.exportCopied);
                  }
                },
              ),
            ],
          ),
        ),
        sectionTitle(AppStrings.backupSection, icon: Icons.backup_outlined),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.copy_all_outlined, color: AppColors.blue),
                title: Text(AppStrings.copyBackup),
                subtitle: Text(AppStrings.copyBackupHint),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: store.exportJson()),
                  );
                  if (context.mounted) snack(context, AppStrings.backupCopied);
                },
              ),
              ListTile(
                leading: Icon(Icons.visibility_outlined, color: AppColors.blue),
                title: Text(AppStrings.viewBackup),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(AppStrings.backupSection),
                    content: SingleChildScrollView(
                      child: SelectableText(
                        store.exportJson(),
                        style: TextStyle(fontSize: 11),
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: Text(AppStrings.close),
                      ),
                    ],
                  ),
                ),
              ),
              ListTile(
                leading: Icon(Icons.restore_outlined, color: AppColors.blue),
                title: Text(AppStrings.restoreBackup),
                subtitle: Text(AppStrings.restoreBackupHint),
                onTap: () => _importDialog(context),
              ),
            ],
          ),
        ),
        sectionTitle(AppStrings.dangerZone, icon: Icons.warning_amber_outlined),
        Card(
          child: ListTile(
            leading: Icon(
              Icons.delete_forever_outlined,
              color: AppColors.danger,
            ),
            title: Text(AppStrings.wipeAll),
            subtitle: Text(AppStrings.wipeAllHint),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(AppStrings.wipeAllQuestion),
                  content: Text(AppStrings.wipeAllBody),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(AppStrings.cancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(AppStrings.wipeAllConfirm),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await store.resetAll();
                if (context.mounted) snack(context, AppStrings.wipeDone);
              }
            },
          ),
        ),
      ],
    );
  }

  Future<void> _importDialog(BuildContext context) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppStrings.restoreBackupTitle),
        content: TextField(
          controller: controller,
          maxLines: 8,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(hintText: '{ ... }'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppStrings.restoreAction),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final preview = store.previewBackup(controller.text);
      if (preview == null) {
        snack(context, AppStrings.restoreInvalid);
      } else {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(AppStrings.restoreBackupTitle),
            content: Text(
              AppStrings.restorePreview(
                preview['books']!,
                preview['sessions']!,
                preview['quotes']!,
                preview['writings']!,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(AppStrings.restoreAction),
              ),
            ],
          ),
        );
        if (confirm == true && context.mounted) {
          final done = store.importJson(controller.text);
          snack(
            context,
            done ? AppStrings.restoreDone : AppStrings.restoreInvalid,
          );
        }
      }
    }
    controller.dispose();
  }
}
