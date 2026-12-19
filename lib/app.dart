import 'package:flutter/material.dart';

import 'core/strings/app_strings.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/midad_store.dart';
import 'features/shell/app_shell.dart';

/// مداد — a personal, offline literary companion:
/// library, reading log, quotes, writing notebook, world literature,
/// salon drafts and settings. Arabic RTL, warm cream / gold / brown
/// with calm blue accents.
///
/// Architecture (strict separation):
/// - `core/theme/`   colors and theme only
/// - `core/strings/` every user-facing text only
/// - `core/config/`  owner name and app constants
/// - `data/`         models, catalogue, local repository (logic)
/// - `features/`     one folder per screen (design/layout only)
class MidadApp extends StatefulWidget {
  /// Injectable for tests; a real store is created when omitted.
  final MidadStore? store;
  const MidadApp({super.key, this.store});

  @override
  State<MidadApp> createState() => _MidadAppState();
}

class _MidadAppState extends State<MidadApp> {
  late final MidadStore store = widget.store ?? MidadStore();

  @override
  void initState() {
    super.initState();
    store.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        AppColors.apply(store.prefs.theme);
        return MaterialApp(
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(store.prefs.fontScale)),
              child: child!,
            ),
          ),
          theme: AppTheme.build(store.prefs.theme),
          home: AppShell(store: store),
        );
      },
    );
  }
}
