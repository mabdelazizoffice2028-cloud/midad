import 'package:flutter/material.dart';

/// Quiet, purposeful motion + Reduced Motion (BRD §3.10).
///
/// One motion language for the whole app: short fades with a small
/// directional slide, never bouncing or decorative loops. Every helper
/// here honours both the in-app Reduced Motion preference (the app root
/// folds it into disableAnimations) and the platform
/// setting, so a single check covers both.
class AppMotionTokens {
  AppMotionTokens._();

  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);

  /// Page pushes: a touch longer than in-page changes so the direction
  /// of travel reads clearly, still well under half a second.
  static const page = Duration(milliseconds: 320);

  static const curve = Curves.easeOutCubic;
  static const exitCurve = Curves.easeInCubic;

  /// Stagger step between sibling sections entering together.
  static const stagger = Duration(milliseconds: 45);
  static const progress = Duration(milliseconds: 650);

  /// Whether motion should be reduced for [context]. [preference] is the
  /// stored in-app setting when the caller has it at hand; the platform
  /// flag (which the app root also ORs with the preference) always wins.
  static bool isReduced(BuildContext context, {bool preference = false}) =>
      preference || MediaQuery.disableAnimationsOf(context);

  static Duration duration(
    BuildContext context,
    bool reducedMotion, [
    Duration base = normal,
  ]) => isReduced(context, preference: reducedMotion) ? Duration.zero : base;
}
