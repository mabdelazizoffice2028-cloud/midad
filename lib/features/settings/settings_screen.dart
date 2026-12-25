import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/config/app_config.dart';
import '../../data/platform/reminder_service.dart';
import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/assets/saf_export.dart';
import '../../data/repositories/midad_store.dart';
import '../../data/security/backup_crypto.dart';
import '../../data/security/pin_attempts.dart';
import '../showcase/showcase_screen.dart';
import '../v14/v14_hub.dart';
import '../../data/platform/file_picker_adapter.dart';

/// Exactly six settings groups (BRD §9.1).
class SettingsScreen extends StatelessWidget {
  final MidadStore store;
  final FilePickerAdapter filePicker;
  const SettingsScreen({
    super.key,
    required this.store,
    this.filePicker = const SystemFilePickerAdapter(),
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.settings)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final p = store.prefs;
          return ListView(
            key: const PageStorageKey('settings'),
            padding: const EdgeInsets.all(16),
            children: [
              // 1. Appearance
              _group(
                context,
                AppStrings.settingsAppearance,
                Icons.palette_outlined,
                [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (v, l) in [
                        ('light', AppStrings.themeLight),
                        ('dark', AppStrings.themeDark),
                        ('system', AppStrings.themeSystem),
                      ])
                        FilterChipX(
                          label: l,
                          selected: p.theme == v,
                          onTap: () => store.updatePrefs((pr) => pr.theme = v),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(AppStrings.accentLabel),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (v, l) in [
                        ('calmBlue', AppStrings.accentCalmBlue),
                        ('sage', AppStrings.accentSage),
                        ('lavender', AppStrings.accentLavender),
                        ('sand', AppStrings.accentSand),
                        ('slate', AppStrings.accentSlate),
                      ])
                        FilterChipX(
                          label: l,
                          selected: p.accent == v,
                          onTap: () => store.updatePrefs((pr) => pr.accent = v),
                        ),
                    ],
                  ),
                  _slider(
                    context,
                    AppStrings.generalTextSize,
                    p.generalTextSize,
                    13,
                    22,
                    (v) => store.updatePrefs((pr) => pr.generalTextSize = v),
                  ),
                  SwitchListTile(
                    title: Text(AppStrings.soundsLabel),
                    subtitle: Text(AppStrings.soundsHint),
                    value: p.sounds,
                    onChanged: (v) => store.updatePrefs((pr) => pr.sounds = v),
                  ),
                  SwitchListTile(
                    title: Text(AppStrings.hapticsLabel),
                    value: p.haptics,
                    onChanged: (v) => store.updatePrefs((pr) => pr.haptics = v),
                  ),
                  SwitchListTile(
                    title: Text(AppStrings.reducedMotionLabel),
                    value: p.reducedMotion,
                    onChanged: (v) =>
                        store.updatePrefs((pr) => pr.reducedMotion = v),
                  ),
                  ListTile(
                    title: Text(AppStrings.cardPresentation),
                    subtitle: Text(
                      p.libraryGrid ? AppStrings.gridView : AppStrings.listView,
                    ),
                    trailing: Switch(
                      value: p.libraryGrid,
                      onChanged: (v) =>
                          store.updatePrefs((pr) => pr.libraryGrid = v),
                    ),
                  ),
                ],
              ),
              // 2. Data management
              _group(context, AppStrings.settingsData, Icons.storage_outlined, [
                _action(
                  context,
                  Icons.save_alt_outlined,
                  AppStrings.copyBackup,
                  AppStrings.copyBackupHint,
                  () => _exportBackupFile(context),
                ),
                _action(
                  context,
                  Icons.lock_outline,
                  AppStrings.encryptedBackup,
                  AppStrings.backupPasswordWarn,
                  () => _encryptedBackup(context),
                ),
                _action(
                  context,
                  Icons.restore_outlined,
                  AppStrings.restoreBackup,
                  AppStrings.safetyBackupNote,
                  () => _restore(context),
                ),
                if (store.corruptBackups.isNotEmpty) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.warning_amber_outlined,
                      color: context.palette.primary,
                    ),
                    title: Text(AppStrings.corruptBackupsTitle),
                    subtitle: Text(AppStrings.corruptBackupsHint),
                  ),
                  for (final info in store.corruptBackups)
                    _action(
                      context,
                      Icons.file_download_outlined,
                      AppStrings.exportCorruptBackup,
                      AppStrings.corruptBackupLabel(
                        info.savedAt == null ? '—' : fmtDate(info.savedAt!),
                        info.bytes,
                      ),
                      () => _exportCorrupt(context, info),
                    ),
                  if (store.persistenceBlocked && store.corruptDataPreserved)
                    _action(
                      context,
                      Icons.restart_alt_outlined,
                      AppStrings.startFreshAfterCorrupt,
                      AppStrings.loadWarning,
                      () => _startFresh(context),
                    ),
                ],
                _action(
                  context,
                  Icons.table_chart_outlined,
                  AppStrings.exportCsv,
                  '',
                  () {
                    Clipboard.setData(
                      ClipboardData(text: store.exportBooksCsv()),
                    );
                    midadSnack(context, AppStrings.exportCopied);
                  },
                ),
                _action(
                  context,
                  Icons.format_quote_outlined,
                  AppStrings.exportQuotesMd,
                  '',
                  () {
                    Clipboard.setData(
                      ClipboardData(text: store.exportQuotes(markdown: true)),
                    );
                    midadSnack(context, AppStrings.exportCopied);
                  },
                ),
                _action(
                  context,
                  Icons.format_quote_outlined,
                  AppStrings.exportQuotesTxt,
                  '',
                  () {
                    Clipboard.setData(
                      ClipboardData(text: store.exportQuotes(markdown: false)),
                    );
                    midadSnack(context, AppStrings.exportCopied);
                  },
                ),
                _action(
                  context,
                  Icons.edit_note_outlined,
                  AppStrings.exportWritingMd,
                  '',
                  () {
                    Clipboard.setData(
                      ClipboardData(
                        text: store.exportWritings(
                          store.writings,
                          markdown: true,
                        ),
                      ),
                    );
                    midadSnack(context, AppStrings.exportCopied);
                  },
                ),
                _action(
                  context,
                  Icons.edit_note_outlined,
                  AppStrings.exportWritingTxt,
                  '',
                  () {
                    Clipboard.setData(
                      ClipboardData(
                        text: store.exportWritings(
                          store.writings,
                          markdown: false,
                        ),
                      ),
                    );
                    midadSnack(context, AppStrings.exportCopied);
                  },
                ),
                _action(
                  context,
                  Icons.attach_file_outlined,
                  'كل المرفقات',
                  'معرض موحد للصور والملفات وروابطها',
                  () => V14(store, filePicker: filePicker).openGallery(context),
                ),
                _action(
                  context,
                  Icons.pie_chart_outline,
                  'إدارة التخزين',
                  'تفصيل مساحة مداد والملفات الكبيرة والمكررة',
                  () => V14(store, filePicker: filePicker).openStorage(context),
                ),
                _action(
                  context,
                  Icons.archive_outlined,
                  'نسخة كاملة بالملفات',
                  'حزمة مضغوطة فيها البيانات والمرفقات وبصماتها',
                  () => V14(store, filePicker: filePicker).fullBackup(context),
                ),
                _action(
                  context,
                  Icons.unarchive_outlined,
                  'استعادة حزمة كاملة',
                  'تحقق واستعادة آمنة مع نسخة أمان',
                  () => V14(
                    store,
                    filePicker: filePicker,
                  ).restorePackage(context),
                ),
                _action(
                  context,
                  Icons.monitor_heart_outlined,
                  'تشخيص الاسترداد',
                  'سجل تقني محلي بلا نصوص خاصة',
                  () => V14(
                    store,
                    filePicker: filePicker,
                  ).openDiagnostics(context),
                ),
                _action(
                  context,
                  Icons.delete_outline,
                  '${AppStrings.recentlyDeleted} (${store.deletedItems.length})',
                  AppStrings.trashNote,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RecentlyDeletedScreen(store: store),
                    ),
                  ),
                ),
                _action(
                  context,
                  Icons.warning_amber_outlined,
                  AppStrings.wipeAll,
                  AppStrings.wipeAllHint,
                  () async {
                    final ok = await confirmDialog(
                      context,
                      title: AppStrings.wipeAllQuestion,
                      body: AppStrings.wipeAllBody,
                      confirmLabel: AppStrings.wipeAllConfirm,
                    );
                    if (ok) {
                      await store.resetAll();
                      if (context.mounted) {
                        midadSnack(context, AppStrings.wipeDone);
                      }
                    }
                  },
                ),
              ]),
              // 3. Reading & writing preferences
              _group(
                context,
                AppStrings.settingsReadingWriting,
                Icons.auto_stories_outlined,
                [
                  _slider(
                    context,
                    AppStrings.readingTextSize,
                    p.readingTextSize,
                    16,
                    28,
                    (v) => store.updatePrefs((pr) => pr.readingTextSize = v),
                  ),
                  _slider(
                    context,
                    AppStrings.writingTextSize,
                    p.writingTextSize,
                    16,
                    28,
                    (v) => store.updatePrefs((pr) => pr.writingTextSize = v),
                  ),
                  SwitchListTile(
                    title: Text(AppStrings.autosaveIndicator),
                    value: p.autosaveIndicator,
                    onChanged: (v) =>
                        store.updatePrefs((pr) => pr.autosaveIndicator = v),
                  ),
                  ListTile(
                    title: Text(AppStrings.dailyGoalLabel),
                    subtitle: Text('${p.dailyGoalMinutes}'),
                    trailing: SizedBox(
                      width: 140,
                      child: Slider(
                        value: p.dailyGoalMinutes.toDouble(),
                        min: 5,
                        max: 120,
                        divisions: 23,
                        label: '${p.dailyGoalMinutes}',
                        onChanged: (v) => store.updatePrefs(
                          (pr) => pr.dailyGoalMinutes = v.round(),
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    title: Text(AppStrings.yearlyGoalLabel),
                    subtitle: Text('${p.yearlyGoalBooks}'),
                    trailing: SizedBox(
                      width: 140,
                      child: Slider(
                        value: p.yearlyGoalBooks.toDouble(),
                        min: 1,
                        max: 100,
                        divisions: 99,
                        label: '${p.yearlyGoalBooks}',
                        onChanged: (v) => store.updatePrefs(
                          (pr) => pr.yearlyGoalBooks = v.round(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // 4. Privacy & security
              _group(
                context,
                AppStrings.settingsPrivacy,
                Icons.shield_outlined,
                [
                  Text(
                    AppStrings.privacyBody,
                    style: TextStyle(color: context.palette.muted),
                  ),
                  SwitchListTile(
                    title: Text(AppStrings.appLock),
                    value: p.lockEnabled,
                    onChanged: (v) async {
                      if (v) {
                        await _setPin(context);
                      } else {
                        store.updatePrefs((pr) {
                          pr.lockEnabled = false;
                          pr.pinHash = '';
                          pr.pinSalt = '';
                        });
                        await store.resetPinAttempts();
                      }
                    },
                  ),
                  if (p.lockEnabled) ...[
                    _action(
                      context,
                      Icons.pin_outlined,
                      AppStrings.changePin,
                      '',
                      () => _setPin(context),
                    ),
                    ListTile(
                      title: Text(AppStrings.autoLockLabel),
                      subtitle: Text(
                        p.autoLockMinutes == 0
                            ? AppStrings.autoLockImmediate
                            : AppStrings.autoLockMinutes(p.autoLockMinutes),
                      ),
                      trailing: DropdownButton<int>(
                        value: p.autoLockMinutes,
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(AppStrings.autoLockImmediate),
                          ),
                          for (final m in [1, 5, 15, 30])
                            DropdownMenuItem(
                              value: m,
                              child: Text(AppStrings.autoLockMinutes(m)),
                            ),
                        ],
                        onChanged: (v) => store.updatePrefs(
                          (pr) => pr.autoLockMinutes = v ?? 0,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              // 5. Notifications
              _group(
                context,
                AppStrings.settingsNotifications,
                Icons.notifications_outlined,
                [
                  Text(
                    AppStrings.notifHint,
                    style: TextStyle(color: context.palette.muted),
                  ),
                  SwitchListTile(
                    title: Text(AppStrings.notificationsGlobal),
                    value: p.notificationsEnabled,
                    onChanged: (v) async {
                      if (v && !await ReminderService.requestPermission()) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text(
                                'لم يُمنح إذن الإشعارات، فلم تُفعَّل التذكيرات.',
                              ),
                              action: SnackBarAction(
                                label: 'فتح إعدادات الإشعارات',
                                onPressed:
                                    ReminderService.openNotificationSettings,
                              ),
                            ),
                          );
                        }
                        return;
                      }
                      store.updatePrefs((pr) => pr.notificationsEnabled = v);
                      await ReminderService.sync(store);
                    },
                  ),
                  if (p.notificationsEnabled) ...[
                    SwitchListTile(
                      title: Text(AppStrings.notifPause),
                      value: p.notifPaused,
                      onChanged: (v) async {
                        store.updatePrefs((pr) => pr.notifPaused = v);
                        await ReminderService.sync(store);
                      },
                    ),
                    for (final (label, value, set)
                        in <(String, bool, void Function(bool))>[
                          (
                            AppStrings.notifReading,
                            p.notifReading,
                            (v) =>
                                store.updatePrefs((pr) => pr.notifReading = v),
                          ),
                          (
                            AppStrings.notifWriting,
                            p.notifWriting,
                            (v) =>
                                store.updatePrefs((pr) => pr.notifWriting = v),
                          ),
                          (
                            AppStrings.notifQuote,
                            p.notifQuote,
                            (v) => store.updatePrefs((pr) => pr.notifQuote = v),
                          ),
                          (
                            AppStrings.notifData,
                            p.notifData,
                            (v) => store.updatePrefs((pr) => pr.notifData = v),
                          ),
                        ])
                      SwitchListTile(
                        title: Text(label),
                        value: value,
                        onChanged: (v) async {
                          set(v);
                          await ReminderService.sync(store);
                        },
                      ),
                    ListTile(
                      title: Text(AppStrings.notifTime),
                      subtitle: Text(
                        '${p.notifHour.toString().padLeft(2, '0')}:${p.notifMinute.toString().padLeft(2, '0')}',
                      ),
                      trailing: const Icon(Icons.schedule_outlined),
                      onTap: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(
                            hour: p.notifHour,
                            minute: p.notifMinute,
                          ),
                        );
                        if (t != null) {
                          store.updatePrefs((pr) {
                            pr.notifHour = t.hour;
                            pr.notifMinute = t.minute;
                          });
                          await ReminderService.sync(store);
                        }
                      },
                    ),
                    SwitchListTile(
                      title: Text(AppStrings.notifPrivateContent),
                      value: p.notifPrivateContent,
                      onChanged: (v) async {
                        store.updatePrefs((pr) => pr.notifPrivateContent = v);
                        await ReminderService.sync(store);
                      },
                    ),
                  ],
                ],
              ),
              // 6. About
              _group(context, AppStrings.settingsAbout, Icons.info_outline, [
                ListTile(
                  title: Text(AppStrings.appName),
                  subtitle: Text(
                    '${AppStrings.versionLabel} ${AppConfig.version}',
                  ),
                ),
                ListTile(
                  title: Text(AppStrings.libraryOwner),
                  subtitle: Text(AppConfig.ownerName),
                ),
                ListTile(
                  title: Text(AppStrings.libraryInNumbers),
                  subtitle: Text(
                    '${AppStrings.booksLabel}: ${store.books.length} · '
                    '${AppStrings.sessionsLabel}: ${store.sessions.length} · '
                    '${AppStrings.quotesLabel}: ${store.quotes.length} · '
                    '${AppStrings.writingsLabel}: ${store.writings.length + store.ideas.length}',
                  ),
                ),
                Text(
                  AppStrings.aboutCredits,
                  style: TextStyle(color: context.palette.muted),
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.aboutPrivacy,
                  style: TextStyle(color: context.palette.muted),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onLongPress: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ComponentShowcaseScreen(store: store),
                    ),
                  ),
                  child: MidadSecondaryButton(
                    label: AppStrings.componentShowcase,
                    height: 36,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ComponentShowcaseScreen(store: store),
                      ),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _group(
    BuildContext context,
    String title,
    IconData icon,
    List<Widget> children,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: DashboardCard(
        title: title,
        icon: icon,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }

  Widget _slider(
    BuildContext context,
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ${value.round()}'),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: (max - min).round(),
          label: '${value.round()}',
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: context.palette.primary),
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      minTileHeight: 48,
      onTap: onTap,
    );
  }

  Future<void> _setPin(BuildContext context) async {
    final pin = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppStrings.setPin),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppStrings.pinRecoveryNote),
              const SizedBox(height: 12),
              TextField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: AppStrings.pinField),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirm,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: AppStrings.pinConfirm),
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
    );
    if (ok != true || !context.mounted) return;
    if (!PinAttemptPolicy.isAcceptableNewPin(pin.text)) {
      midadSnack(context, AppStrings.pinTooShort);
      return;
    }
    if (pin.text != confirm.text) {
      midadSnack(context, AppStrings.pinMismatch);
      return;
    }
    final hashed = BackupCrypto.hashPin(pin.text);
    store.updatePrefs((pr) {
      pr.lockEnabled = true;
      pr.pinHash = hashed.hash;
      pr.pinSalt = hashed.salt;
    });
    await store.resetPinAttempts();
    if (context.mounted) midadSnack(context, AppStrings.successDone);
  }

  /// Item 2-5: backups leave the device only as a file the owner
  /// places through the system save dialog (SAF), streamed from a
  /// temporary file. The clipboard is never used for a backup, so its
  /// size limit and other apps/keyboards reading it are out of the path.
  Future<void> _saveViaSaf(
    BuildContext context, {
    required String fileName,
    required String mimeType,
    required Future<void> Function(File temp) write,
    required String savedMessage,
    required String failedMessage,
  }) async {
    File? temp;
    try {
      final dir = await getTemporaryDirectory();
      temp = File(
        '${dir.path}/midad-export-${DateTime.now().microsecondsSinceEpoch}-$fileName',
      );
      await write(temp);
      final result = await const SafExporter().saveFileStreaming(
        source: temp,
        fileName: fileName,
        mimeType: mimeType,
      );
      if (!context.mounted) return;
      midadSnack(
        context,
        result.isCancelled ? AppStrings.backupSaveCancelled : savedMessage,
      );
    } on SafExportException catch (e) {
      if (!context.mounted) return;
      midadSnack(
        context,
        e.partialMayRemain
            ? '$failedMessage. وقد تبقى نسخة غير مكتملة في المكان الذي اخترته؛ احذفها ثم حاول مرة أخرى.'
            : failedMessage,
      );
    } catch (_) {
      if (context.mounted) midadSnack(context, failedMessage);
    } finally {
      try {
        if (temp != null && await temp.exists()) await temp.delete();
      } catch (_) {}
    }
  }

  String _datedName(String base, String ext) {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '$base-${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}.$ext';
  }

  Future<void> _exportBackupFile(BuildContext context) => _saveViaSaf(
    context,
    fileName: _datedName('midad-backup', 'json'),
    mimeType: 'application/json',
    write: (temp) => store.writeBackupToFile(temp),
    savedMessage: AppStrings.backupCopied,
    failedMessage: AppStrings.backupSaveFailed,
  );

  Future<void> _exportCorrupt(
    BuildContext context,
    CorruptBackupInfo info,
  ) async {
    final raw = await store.corruptBackupRaw(info);
    if (raw == null) {
      if (context.mounted) {
        midadSnack(context, AppStrings.corruptExportFailed);
      }
      return;
    }
    if (!context.mounted) return;
    await _saveViaSaf(
      context,
      fileName: _datedName('midad-corrupt-data', 'json'),
      mimeType: 'application/json',
      write: (temp) => temp.writeAsString(raw, flush: true),
      savedMessage: AppStrings.corruptExported,
      failedMessage: AppStrings.corruptExportFailed,
    );
  }

  Future<void> _startFresh(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: AppStrings.startFreshAfterCorrupt,
      body: AppStrings.startFreshAfterCorruptBody,
      confirmLabel: AppStrings.startFreshAfterCorrupt,
    );
    if (!ok || !context.mounted) return;
    final done = await store.discardCorruptAndStartFresh();
    if (context.mounted) {
      midadSnack(
        context,
        done ? AppStrings.startFreshDone : AppStrings.backupSaveFailed,
      );
    }
  }

  Future<void> _encryptedBackup(BuildContext context) async {
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppStrings.encryptedBackup),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppStrings.backupPasswordWarn),
            const SizedBox(height: 10),
            TextField(
              controller: pw,
              obscureText: true,
              decoration: InputDecoration(labelText: AppStrings.backupPassword),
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
            child: Text(AppStrings.copyEncryptedBackup),
          ),
        ],
      ),
    );
    if (ok == true && pw.text.isNotEmpty && context.mounted) {
      final encrypted = store.exportEncrypted(pw.text);
      await _saveViaSaf(
        context,
        fileName: _datedName('midad-backup-encrypted', 'json'),
        mimeType: 'application/json',
        write: (temp) => temp.writeAsString(encrypted, flush: true),
        savedMessage: AppStrings.backupCopied,
        failedMessage: AppStrings.backupSaveFailed,
      );
    }
  }

  /// Item 2-5: restore reads a file the owner picks (by path, never
  /// pasted clipboard text). The file is decoded in chunks; validation,
  /// preview, safety backup and rollback are unchanged.
  Future<void> _restore(BuildContext context) async {
    final picked = await filePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'txt'],
      withData: false,
    );
    final path = picked?.files.firstOrNull?.path;
    if (path == null) return;
    String raw;
    try {
      final buffer = StringBuffer();
      await for (final chunk in File(path).openRead().transform(utf8.decoder)) {
        buffer.write(chunk);
      }
      raw = buffer.toString().trim();
    } catch (_) {
      if (context.mounted) {
        midadSnack(context, AppStrings.restoreFileUnreadable);
      }
      return;
    }
    if (!context.mounted) return;
    if (BackupCrypto.isEncrypted(raw)) {
      final pwCtl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(AppStrings.restoreEncrypted),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppStrings.safetyBackupNote),
              const SizedBox(height: 10),
              TextField(
                controller: pwCtl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: AppStrings.backupPassword,
                ),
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
              child: Text(AppStrings.restoreAction),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      final plain = BackupCrypto.decrypt(raw, pwCtl.text);
      if (plain == null) {
        midadSnack(context, AppStrings.wrongPassword);
        return;
      }
      raw = plain;
    }
    final preview = store.previewBackup(raw);
    if (preview == null) {
      midadSnack(context, AppStrings.restoreInvalid);
      return;
    }
    final confirm = await confirmDialog(
      context,
      title: AppStrings.restoreBackupTitle,
      body: AppStrings.restorePreview(
        preview['books'] ?? 0,
        preview['sessions'] ?? 0,
        preview['quotes'] ?? 0,
        preview['writings'] ?? 0,
      ),
      confirmLabel: AppStrings.restoreAction,
      destructive: false,
    );
    if (!confirm || !context.mounted) return;
    final done = await store.importJsonSafe(raw);
    if (context.mounted) {
      midadSnack(
        context,
        done ? AppStrings.restoreDone : AppStrings.restoreInvalid,
      );
    }
  }
}

class RecentlyDeletedScreen extends StatelessWidget {
  final MidadStore store;
  const RecentlyDeletedScreen({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.recentlyDeleted)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          store.purgeExpiredDeleted(notify: false);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                AppStrings.trashNote,
                style: TextStyle(color: context.palette.muted),
              ),
              if (store.deletedItems.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: store.restoreAllDeleted,
                    child: Text(AppStrings.restoreAll),
                  ),
                ),
              const SizedBox(height: 10),
              if (store.deletedItems.isEmpty)
                EmptyState(
                  message: AppStrings.trashEmpty,
                  icon: Icons.delete_outline,
                )
              else
                for (final item in store.deletedItems)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BaseCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          item.title.isEmpty ? item.type : item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${fmtDate(item.deletedAt)} · ${AppStrings.daysLeftInTrash(item.daysLeft(DateTime.now()))}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () => store.restoreDeleted(item.id),
                              child: Text(AppStrings.restoreItem),
                            ),
                            IconButton(
                              tooltip: AppStrings.deleteForever,
                              icon: Icon(
                                Icons.delete_forever_outlined,
                                color: context.palette.danger,
                              ),
                              onPressed: () async {
                                final ok = await confirmDialog(
                                  context,
                                  title: AppStrings.deleteForever,
                                  body: AppStrings.deleteForeverConfirm,
                                );
                                if (ok) store.deleteForever(item.id);
                              },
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
