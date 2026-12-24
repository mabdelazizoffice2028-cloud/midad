import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/format.dart';
import '../../data/reliability/diagnostic_event.dart';
import '../../data/reliability/diagnostic_log.dart';
import 'reliability_strings.dart';

/// Local diagnostics and interrupted-operation recovery surface
/// (BRD §29.4, DIAG-001/DIAG-002).
///
/// Shows the privacy disclosure first, flags operations that never
/// reached a terminal state, and exports only through a preview the
/// user confirms — nothing is uploaded automatically (§29.4/§29.5).
/// Arabic RTL with the app's existing theme.
class DiagnosticsScreen extends StatefulWidget {
  final DiagnosticLog log;

  /// Called with the exact previewed report text when the user
  /// confirms export. When null, export copies the report instead.
  final ValueChanged<String>? onExport;

  /// Called after the user confirms clearing the local log.
  final VoidCallback? onClear;

  const DiagnosticsScreen({
    super.key,
    required this.log,
    this.onExport,
    this.onClear,
  });

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  String _when(DateTime utc) {
    final local = utc.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${fmtDate(local)} · $hh:$mm';
  }

  IconData _icon(DiagnosticSeverity severity) => switch (severity) {
    DiagnosticSeverity.info => Icons.info_outline,
    DiagnosticSeverity.warning => Icons.warning_amber_outlined,
    DiagnosticSeverity.error => Icons.error_outline,
  };

  Future<void> _previewExport() async {
    final report = widget.log.exportText();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text(ReliabilityStrings.exportPreviewTitle),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ReliabilityStrings.exportPreviewNote,
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: SingleChildScrollView(
                    child: Directionality(
                      // The report itself is technical LTR text.
                      textDirection: TextDirection.ltr,
                      child: SelectableText(
                        report,
                        style: Theme.of(dialogContext).textTheme.bodySmall,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(ReliabilityStrings.cancel),
            ),
            TextButton.icon(
              icon: const Icon(Icons.copy_outlined),
              label: const Text(ReliabilityStrings.copyReport),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: report));
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop(false);
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(ReliabilityStrings.copied)),
                  );
                }
              },
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(ReliabilityStrings.exportAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    if (widget.onExport != null) {
      widget.onExport!(report);
    } else {
      await Clipboard.setData(ClipboardData(text: report));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(ReliabilityStrings.copied)),
        );
      }
    }
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text(ReliabilityStrings.clearLogTitle),
          content: const Text(ReliabilityStrings.clearLogBody),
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
    if (confirmed != true) return;
    widget.log.clear();
    widget.onClear?.call();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final log = widget.log;
    final incomplete = log.incompleteOperationIds();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(ReliabilityStrings.diagnosticsTitle),
          actions: [
            if (!log.isEmpty)
              IconButton(
                tooltip: ReliabilityStrings.clearLog,
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: _confirmClear,
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            Card(
              shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
              color: palette.softSurface,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.privacy_tip_outlined, color: palette.heading),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        ReliabilityStrings.diagnosticsDisclosure,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (incomplete.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Card(
                shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_outlined, color: palette.danger),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ReliabilityStrings.incompleteOperationsTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              ReliabilityStrings.incompleteOperationsBody(
                                incomplete.length,
                              ),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: const Icon(Icons.ios_share_outlined),
              label: const Text(ReliabilityStrings.exportReport),
              onPressed: _previewExport,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (log.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xl),
                child: Text(
                  ReliabilityStrings.diagnosticsEmpty,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              for (final e in log.newestFirst)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
                  child: ListTile(
                    leading: Icon(
                      _icon(e.severity),
                      color: e.severity == DiagnosticSeverity.error
                          ? palette.danger
                          : palette.heading,
                    ),
                    title: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        e.code,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    subtitle: Text(
                      '${_when(e.timestamp)} · '
                      '${ReliabilityStrings.severityLabel(e.severity)}'
                      '${e.operationState == null ? '' : ' · ${ReliabilityStrings.operationStateLabel(e.operationState!)}'}',
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
