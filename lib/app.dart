import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/notifications.dart';
import 'core/strings/app_strings.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_spacing.dart';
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
  static const _privacy = MethodChannel('midad/prefs');
  void _syncSecure() {
    _privacy
        .invokeMethod('setSecure', {
          'secure': store.prefs.lockEnabled && store.prefs.pinHash.isNotEmpty,
        })
        .catchError((_) => null);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      backgroundedAt ??= DateTime.now();
      // FLAG_SECURE (synced in build when PIN lock is enabled) obscures
      // the recent-apps snapshot. The editor observer persists its draft
      // checkpoint on this same transition; editor text is never placed
      // in Flutter restoration state. Existing auto-lock timing is kept.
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
      backgroundedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.prefs;
        _syncSecure();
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
                      Positioned.fill(child: _LoadErrorScreen(onRetry: _load))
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
              ? const _SplashScreen()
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

/// Shown when reading the saved document failed (item 2-3): no seeding,
/// no saving, only a retry. Data on disk is left exactly as it was.
class _LoadErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;
  const _LoadErrorScreen({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 56),
              const SizedBox(height: 16),
              Text(
                AppStrings.loadFailedTitle,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(AppStrings.loadFailedBody, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onRetry,
                child: Text(AppStrings.retryLoad),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// First frame while the library loads: the same ivory/blue identity as
/// the native launch screen, so there is no white flash or bare spinner.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: palette.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: palette.softSurface.withValues(alpha: 0.7),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.auto_stories_outlined,
                size: 44,
                color: palette.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(AppStrings.appName, style: textTheme.displayLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(AppStrings.tagline, style: textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
