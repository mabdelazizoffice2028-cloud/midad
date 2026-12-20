import 'package:flutter/material.dart';

import '../strings/app_strings.dart';
import 'headers/headers.dart';
import 'inputs/inputs.dart';
import 'overlays/overlays.dart';
import 'states/states.dart';

export 'buttons.dart';
export 'cards/cards.dart';
export 'chips/chips.dart';
export 'feedback.dart';
export 'headers/headers.dart';
export 'inputs/inputs.dart';
export 'overlays/overlays.dart';
export 'states/states.dart';

/// Compatibility helpers built on the shared component system.
Widget sectionTitle(String text, {IconData? icon}) =>
    SectionHeader(title: text, icon: icon);
Widget emptyState(String text, IconData icon) =>
    EmptyState(message: text, icon: icon);
Future<bool> confirmDelete(BuildContext context, String what) => confirmDialog(
  context,
  title: AppStrings.deleteQuestion,
  body: AppStrings.deleteBody(what),
);
void snack(BuildContext context, String msg) => midadSnack(context, msg);
InputDecoration fieldDec(String label, {String? hint}) =>
    InputDecoration(labelText: label, hintText: hint);
Widget searchField(String hint, ValueChanged<String> onChanged) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
  child: MidadSearchField(hint: hint, onChanged: onChanged),
);
