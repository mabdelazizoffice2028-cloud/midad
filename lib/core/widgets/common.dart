import 'package:flutter/material.dart';

import '../strings/app_strings.dart';
import '../theme/app_colors.dart';

/// Shared building blocks used by several features.
/// Colors come from [AppColors], texts from [AppStrings].

Widget sectionTitle(String text, {IconData? icon}) => Padding(
  padding: EdgeInsets.fromLTRB(4, 18, 4, 8),
  child: Row(
    children: [
      if (icon != null) ...[
        Icon(icon, size: 20, color: AppColors.gold),
        SizedBox(width: 6),
      ],
      Text(
        text,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.brown,
        ),
      ),
    ],
  ),
);

Widget emptyState(String text, IconData icon) => Padding(
  padding: EdgeInsets.symmetric(vertical: 36, horizontal: 24),
  child: Column(
    children: [
      Icon(icon, size: 44, color: AppColors.beige),
      SizedBox(height: 10),
      Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted, height: 1.6),
      ),
    ],
  ),
);

Future<bool> confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(AppStrings.deleteQuestion),
      content: Text(AppStrings.deleteBody(what)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(AppStrings.deleteConfirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

void snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

InputDecoration fieldDec(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  filled: true,
  fillColor: AppColors.card,
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
);

Widget searchField(String hint, ValueChanged<String> onChanged) => Padding(
  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
  child: TextField(
    onChanged: onChanged,
    decoration: fieldDec(hint)
        .copyWith(prefixIcon: Icon(Icons.search, color: AppColors.gold)),
  ),
);
