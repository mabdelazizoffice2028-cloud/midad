import 'package:flutter/material.dart';

/// Quiet, purposeful motion + Reduced Motion (BRD §3.10).
class AppMotion {
  AppMotion._();
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const curve = Curves.easeOutCubic;

  static Duration duration(
    BuildContext context,
    bool reducedMotion, [
    Duration base = normal,
  ]) => (reducedMotion || MediaQuery.disableAnimationsOf(context))
      ? Duration.zero
      : base;
}
