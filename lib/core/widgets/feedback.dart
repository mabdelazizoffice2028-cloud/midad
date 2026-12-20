import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Interface tick + haptics (BRD §3.11): navigation/buttons only, never
/// reading/writing/scrolling. Controlled from Settings via [FeedbackScope].
class FeedbackScope extends InheritedWidget {
  final bool sounds;
  final bool haptics;
  const FeedbackScope({
    super.key,
    required this.sounds,
    required this.haptics,
    required super.child,
  });
  static FeedbackScope? of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<FeedbackScope>();
  @override
  bool updateShouldNotify(FeedbackScope old) =>
      sounds != old.sounds || haptics != old.haptics;
}

void interfaceTick(BuildContext context) {
  final scope = FeedbackScope.of(context);
  if (scope?.sounds ?? false) SystemSound.play(SystemSoundType.click);
  if (scope?.haptics ?? false) HapticFeedback.selectionClick();
}
