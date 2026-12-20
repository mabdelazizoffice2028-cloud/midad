import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Subtle elevation only where hierarchy needs it (BRD §3.1).
class AppElevation {
  AppElevation._();
  static const none = 0.0;
  static const card = 1.0;
  static const raised = 3.0;
  static List<BoxShadow> cardShadow(AppPalette p) => [
    BoxShadow(
      color: p.heading.withValues(alpha: 0.06),
      blurRadius: 10,
      offset: const Offset(0, 3),
    ),
  ];
}
