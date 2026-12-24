import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/format.dart';
import '../../data/reliability/content_version.dart';
import 'reliability_strings.dart';

/// Version history for one record (BRD §29.2, WRITE-002): versions
/// identified by date/time and reason, preview before restore,
/// restore only after explicit confirmation (the caller preserves
/// the displaced current version — see `VersionHistoryService`),
/// and history clearing behind its own confirmation that never
/// deletes the current record.
///
/// Arabic RTL with the app's existing theme; timestamps are stored
/// in UTC and shown in local time (§29.9).
class VersionHistoryScreen extends StatelessWidget {
  /// Retained versions, any order; shown newest first.
  final List<ContentVersion> versions;

  /// Current content, for the changed-lines comparison. Optional.
  final String? currentTitle;
  final String? currentBody;

  /// Retention bound disclosed to the user (§29.2).
  final int maxVersions;

  /// Called after the user previews and confirms a restore.
  final ValueChanged<ContentVersion>? onRestore;

  /// Called after the user explicitly confirms clearing history.
  final VoidCallback? onClearHistory;

  const VersionHistoryScreen({
    super.key,
    required this.versions,
    this.currentTitle,
    this.currentBody,
    this.maxVersions = 20,
    this.onRestore,
    this.onClearHistory,
  });

  String _when(DateTime utc) {
    final local = utc.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${fmtDate(local)} · $hh:$mm';
  }

  Future<void> _preview(BuildContext context, ContentVersion v) async {
    final comparison = currentBody == null
        ? null
        : VersionComparison.compare(v.body, currentBody!);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ReliabilityStrings.versionPreview,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${_when(v.createdAt)} · '
                  '${ReliabilityStrings.reasonLabel(v.reason)}',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
                if (comparison != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    comparison.identical
                        ? ReliabilityStrings.identicalToCurrent
                        : ReliabilityStrings.changedLines(
                            comparison.addedLines,
                            comparison.removedLines,
                          ),
                    style: Theme.of(sheetContext).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      v.title.isEmpty ? v.body : '${v.title}\n\n${v.body}',
                      style: Theme.of(sheetContext).textTheme.bodyMedium,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (onRestore != null)
                  FilledButton.icon(
                    icon: const Icon(Icons.restore_outlined),
                    label: const Text(ReliabilityStrings.restoreThisVersion),
                    onPressed: () async {
                      Navigator.of(sheetContext).pop();
                      await _confirmRestore(context, v);
                    },
                  ),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text(ReliabilityStrings.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmRestore(BuildContext context, ContentVersion v) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text(ReliabilityStrings.restoreConfirmTitle),
          content: const Text(ReliabilityStrings.restoreConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(ReliabilityStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(ReliabilityStrings.restoreAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) onRestore?.call(v);
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text(ReliabilityStrings.clearHistoryTitle),
          content: const Text(ReliabilityStrings.clearHistoryBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(ReliabilityStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(ReliabilityStrings.clearAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) onClearHistory?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sorted = List<ContentVersion>.of(versions)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(ReliabilityStrings.versionHistoryTitle),
          actions: [
            if (onClearHistory != null && sorted.isNotEmpty)
              IconButton(
                tooltip: ReliabilityStrings.clearHistory,
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: () => _confirmClear(context),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            Text(
              ReliabilityStrings.retentionNote(maxVersions),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (sorted.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxl),
                child: Column(
                  children: [
                    Icon(
                      Icons.history_outlined,
                      size: 48,
                      color: palette.muted,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      ReliabilityStrings.versionHistoryEmpty,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              )
            else
              for (final v in sorted)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
                  child: ListTile(
                    leading: Icon(
                      Icons.history_outlined,
                      color: palette.heading,
                    ),
                    title: Text(
                      v.title.isEmpty ? ReliabilityStrings.untitled : v.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${_when(v.createdAt)}\n'
                      '${ReliabilityStrings.reasonLabel(v.reason)}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => _preview(context, v),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
