import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_component_themes.dart';
import 'feedback.dart';

/// Three button families, 52/44/36 heights, semantics labels (BRD §3.2).
class MidadPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final double height;
  final IconData? icon;
  final bool loading;
  const MidadPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.height = AppComponentThemes.buttonMedium,
    this.icon,
    this.loading = false,
  });
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: FilledButton(
        style: AppComponentThemes.primary(context.palette, height: height),
        onPressed: (onPressed == null || loading)
            ? null
            : () {
                interfaceTick(context);
                onPressed!();
              },
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
  }
}

class MidadSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final double height;
  final IconData? icon;
  const MidadSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.height = AppComponentThemes.buttonMedium,
    this.icon,
  });
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: OutlinedButton(
        style: AppComponentThemes.secondary(context.palette, height: height),
        onPressed: onPressed == null
            ? null
            : () {
                interfaceTick(context);
                onPressed!();
              },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

class MidadIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  const MidadIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.selected = false,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: label,
      selected: selected,
      child: IconButton(
        tooltip: label,
        icon: Icon(icon, color: selected ? p.primary : p.heading),
        constraints: const BoxConstraints(
          minWidth: AppComponentThemes.iconTarget,
          minHeight: AppComponentThemes.iconTarget,
        ),
        onPressed: onPressed == null
            ? null
            : () {
                interfaceTick(context);
                onPressed!();
              },
      ),
    );
  }
}
