import 'package:flutter/material.dart';

import 'app/app_session_coordinator.dart';
import 'app/screens/load_error_screen.dart';
import 'app/screens/splash_screen.dart';
import 'app/dependency_injection.dart';
import 'data/platform/reminder_service.dart';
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
  final MidadDependencies? dependencies;
  const MidadApp({super.key, this.store, this.dependencies});
  @override
  State<MidadApp> createState() => _MidadAppState();
}

class _MidadAppState extends State<MidadApp> with WidgetsBindingObserver {
  late final MidadDependencies dependencies =
      widget.dependencies ?? MidadDependencies.create(store: widget.store);
  MidadStore get store => dependencies.store;
  bool locked = false;
  DateTime? backgroundedAt;
  bool onboardingDismissed = false;
  bool? _lastSecure;
  void _syncSecure() {
    final secure = store.prefs.lockEnabled && store.prefs.pinHash.isNotEmpty;
    if (secure == _lastSecure) return;
    _lastSecure = secure;
    dependencies.privacy.setSecure(secure);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_syncSecure);
    _load();
  }

  Future<void> _load() async {
    await store.load();
    if (!mounted) return;
    if (!store.loadFailed &&
        store.prefs.lockEnabled &&
        store.prefs.pinHash.isNotEmpty) {
      setState(() => locked = true);
    }
    _syncSecure();
    if (!store.loadFailed) ReminderService.sync(store);
  }

  /// While the lock (or the load-error screen) covers the app, the
  /// system back button must not pop the covered route underneath it
  /// (review item 2-2). Returning true consumes the pop.
  @override
  Future<bool> didPopRoute() async {
    if (locked || store.loadFailed) return true;
    return super.didPopRoute();
  }

  @override
  void dispose() {
    store.removeListener(_syncSecure);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      backgroundedAt ??= DateTime.now();
      // FLAG_SECURE (synced on store state change when PIN lock is enabled) obscures
      // the recent-apps snapshot. The editor observer persists its draft
      // checkpoint on this same transition; editor text is never placed
      // in Flutter restoration state. Existing auto-lock timing is kept.
    } else if (state == AppLifecycleState.resumed) {
      final p = store.prefs;
      if (const AppSessionCoordinator().shouldLock(
        lockEnabled: p.lockEnabled,
        hasPin: p.pinHash.isNotEmpty,
        alreadyLocked: locked,
        backgroundedAt: backgroundedAt,
        now: DateTime.now(),
        autoLockMinutes: p.autoLockMinutes,
      )) {
        // Drafts remain in memory behind the lock; nothing is discarded.
        setState(() => locked = true);
      }
      backgroundedAt = null;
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
          // Item 2-2: the lock and the load-error screen live in
          // MaterialApp.builder, above the whole Navigator, so a pushed
          // writing/reader/settings route can never stay visible over
          // them. The covered route (and its draft) stays alive in
          // memory underneath, excluded from semantics and touches.
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            // Respect Android text scaling; general size is in typography.
            // The in-app Reduced Motion preference is folded into the
            // platform flag so every animation honours it via one check.
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations:
                    MediaQuery.of(context).disableAnimations || p.reducedMotion,
              ),
              child: FeedbackScope(
                sounds: p.sounds,
                haptics: p.haptics,
                child: Stack(
                  children: [
                    ExcludeSemantics(
                      excluding: locked || store.loadFailed,
                      child: IgnorePointer(
                        ignoring: locked || store.loadFailed,
                        child: child!,
                      ),
                    ),
                    if (store.loadFailed)
                      Positioned.fill(child: LoadErrorScreen(onRetry: _load))
                    else if (locked)
                      Positioned.fill(
                        // The lock sits outside the Navigator, so it
                        // needs its own Overlay for the PIN field's
                        // selection handles; without one EditableText
                        // throws when the field gains focus.
                        child: Overlay(
                          initialEntries: [
                            OverlayEntry(
                              builder: (_) => LockScreen(
                                store: store,
                                onUnlocked: () =>
                                    setState(() => locked = false),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          home: !store.loaded && !store.loadFailed
              ? const SplashScreen()
              : (!p.onboardingDone && !onboardingDismissed)
              ? OnboardingScreen(
                  store: store,
                  onDone: () => setState(() => onboardingDismissed = true),
                )
              : AppShell(store: store, filePicker: dependencies.filePicker),
        );
      },
    );
  }
}
