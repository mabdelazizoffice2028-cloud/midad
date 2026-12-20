import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../feedback.dart';

/// Category / Status / Tag / Filter chips stay visually distinct (§3.4).
Widget _chip(
  BuildContext c,
  String label,
  Color bg,
  Color fg, {
  bool selected = false,
  VoidCallback? onTap,
  VoidCallback? onDeleted,
  IconData? icon,
}) {
  final p = c.palette;
  return Semantics(
    button: onTap != null,
    selected: selected,
    label: label,
    child: InputChip(
      avatar: icon == null ? null : Icon(icon, size: 16, color: fg),
      label: Text(label, style: TextStyle(color: fg)),
      selected: selected,
      onPressed: onTap == null
          ? null
          : () {
              interfaceTick(c);
              onTap();
            },
      onDeleted: onDeleted,
      deleteIconColor: fg,
      backgroundColor: bg,
      selectedColor: p.primary,
      side: BorderSide(color: selected ? p.primary : p.border),
      showCheckmark: false,
    ),
  );
}

class CategoryChip extends StatelessWidget {
  final String label;
  const CategoryChip({super.key, required this.label});
  @override
  Widget build(BuildContext context) => _chip(
    context,
    label,
    context.palette.softSurface,
    context.palette.heading,
    icon: Icons.bookmark_border,
  );
}

class StatusChip extends StatelessWidget {
  final String label;
  const StatusChip({super.key, required this.label});
  @override
  Widget build(BuildContext context) => _chip(
    context,
    label,
    context.palette.surfaceAlt,
    context.palette.text,
    icon: Icons.circle_outlined,
  );
}

class TagChip extends StatelessWidget {
  final String label;
  final VoidCallback? onDeleted;
  final VoidCallback? onTap;
  final bool selected;
  const TagChip({
    super.key,
    required this.label,
    this.onDeleted,
    this.onTap,
    this.selected = false,
  });
  @override
  Widget build(BuildContext context) => _chip(
    context,
    label,
    selected ? context.palette.primary : context.palette.surface,
    selected ? context.palette.onPrimary : context.palette.text,
    selected: selected,
    onTap: onTap,
    onDeleted: onDeleted,
    icon: Icons.label_outline,
  );
}

class FilterChipX extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const FilterChipX({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => _chip(
    context,
    label,
    selected ? context.palette.primary : context.palette.surface,
    selected ? context.palette.onPrimary : context.palette.text,
    selected: selected,
    onTap: onTap,
  );
}
