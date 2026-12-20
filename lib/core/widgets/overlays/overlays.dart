import 'package:flutter/material.dart';

import '../../strings/app_strings.dart';
import '../../theme/app_colors.dart';
import '../buttons.dart';

/// Dialogs for consequential confirmations, sheets for contextual
/// actions/filters (BRD §3.5).
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = AppStrings.deleteConfirm,
  bool destructive = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(AppStrings.cancel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: c.palette.danger,
                  foregroundColor: c.palette.background,
                )
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

Future<T?> midadSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(c).bottom + 16,
        ),
        child: child,
      ),
    );

void midadSnack(BuildContext context, String msg, {VoidCallback? onUndo}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      action: onUndo == null
          ? null
          : SnackBarAction(label: AppStrings.undo, onPressed: onUndo),
    ),
  );
}

class SheetAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const SheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: context.palette.primary),
    title: Text(label),
    minTileHeight: 48,
    onTap: onTap,
  );
}

Widget sheetPrimary(BuildContext c, String label, VoidCallback onTap) =>
    SizedBox(
      width: double.infinity,
      child: MidadPrimaryButton(label: label, height: 52, onPressed: onTap),
    );
