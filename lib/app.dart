import 'package:flutter/material.dart';

import 'core/notifications.dart';
import 'core/strings/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/feedback.dart';
import 'data/repositories/midad_store.dart';
import 'features/lock/lock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/app_shell.dart';

/// Midad — private, offline-first literary companion (BRD).
/// Amiri only, Arabic RTL, four destinations, local data only.
class MidadApp extends StatefulWidget {
  final MidadStore? store;
  const MidadApp({super.key, this.store});
  @override
  State<MidadApp> createState() => _MidadAppState();
}

class _MidadAppState extends State<MidadApp> with WidgetsBindingObserver {
  late final MidadStore store = widget.store ?? MidadStore();
  bool locked = false;
  DateTime? backgroundedAt;
  bool onboardingDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.load().then((_) {
      if (store.prefs.lockEnabled && store.prefs.pinHash.isNotEmpty) {
        setState(() => locked = true);
      }
      ReminderService.sync(store);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final p = store.prefs;
      if (p.lockEnabled && p.pinHash.isNotEmpty && !locked) {
        final away = backgroundedAt == null
            ? Duration.zero
            : DateTime.now().difference(backgroundedAt!);
        if (away.inMinutes >= p.autoLockMinutes) {
          // Drafts remain in memory behind the lock; nothing is discarded.
          setState(() => locked = true);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.prefs;
        final mode = switch (p.theme) {
          'dark' => ThemeMode.dark,
          'system' => ThemeMode.system,
          _ => ThemeMode.light,
        };
        return MaterialApp(
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: AppTheme.light(
            accent: p.accent,
            generalSize: p.generalTextSize,
          ),
          darkTheme: AppTheme.dark(
            accent: p.accent,
            generalSize: p.generalTextSize,
          ),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            // Respect Android text scaling; general size is in typography.
            child: FeedbackScope(
              sounds: p.sounds,
              haptics: p.haptics,
              child: child!,
            ),
          ),
          home: !store.loaded
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : locked
              ? LockScreen(
                  store: store,
                  onUnlocked: () => setState(() => locked = false),
                )
              : (!p.onboardingDone && !onboardingDismissed)
              ? OnboardingScreen(
                  store: store,
                  onDone: () => setState(() => onboardingDismissed = true),
                )
              : AppShell(store: store),
        );
      },
    );
  }
}
