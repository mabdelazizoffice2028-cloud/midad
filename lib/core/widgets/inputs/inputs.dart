import 'package:flutter/material.dart';

import '../../strings/app_strings.dart';
import '../../theme/app_colors.dart';

/// Search / short / long / selection / date-number inputs (BRD §3.3).
class MidadSearchField extends StatelessWidget {
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String> onChanged;
  const MidadSearchField({
    super.key,
    required this.hint,
    this.controller,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: AppStrings.searchAction,
        hintText: hint,
        prefixIcon: Icon(Icons.search, color: p.primary),
        suffixIcon: controller != null && controller!.text.isNotEmpty
            ? IconButton(
                tooltip: AppStrings.clearFilters,
                icon: const Icon(Icons.clear),
                onPressed: () {
                  controller!.clear();
                  onChanged('');
                },
              )
            : null,
      ),
    );
  }
}

class MidadTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? errorText;
  final bool readOnly;
  final VoidCallback? onTap;
  const MidadTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.errorText,
    this.readOnly = false,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      readOnly: readOnly,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: errorText,
      ),
    ),
  );
}
