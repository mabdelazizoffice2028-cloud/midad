import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';

/// Welcome + 4 skippable screens + initial preferences (BRD §14).
/// Existing users never see this (flag set on migration/load).
class OnboardingScreen extends StatefulWidget {
  final MidadStore store;
  final VoidCallback onDone;
  const OnboardingScreen({
    super.key,
    required this.store,
    required this.onDone,
  });
  @override
  State<OnboardingScreen> createState() => _State();
}

class _State extends State<OnboardingScreen> {
  int page = 0;
  final pages = const [
    (Icons.home_outlined, AppStrings.desk, AppStrings.onboardingDesk),
    (
      Icons.library_books_outlined,
      AppStrings.library,
      AppStrings.onboardingLibrary,
    ),
    (
      Icons.edit_note_outlined,
      AppStrings.writingNotebook,
      AppStrings.onboardingWriting,
    ),
    (Icons.forum_outlined, AppStrings.salon, AppStrings.onboardingSalon),
  ];

  void finish() {
    widget.store.updatePrefs((p) => p.onboardingDone = true);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final store = widget.store;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: finish,
                  child: Text(AppStrings.skip),
                ),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: AppMotion.duration(
                  context,
                  store.prefs.reducedMotion,
                  AppMotion.normal,
                ),
                switchInCurve: AppMotion.curve,
                switchOutCurve: AppMotion.exitCurve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(-0.03, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(page),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (page == 0) ...[
                        _medallion(context, Icons.auto_stories_outlined),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          AppStrings.appName,
                          style: Theme.of(context).textTheme.displayLarge,
                        ),
                        Text(
                          AppStrings.onboardingWelcome,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          AppStrings.onboardingPhrase,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Text(
                          AppStrings.onboardingOffline,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ] else if (page <= 4) ...[
                        _medallion(context, pages[page - 1].$1),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          pages[page - 1].$2,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          pages[page - 1].$3,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ] else ...[
                        Text(
                          AppStrings.initialPrefs,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final (v, l) in [
                              ('light', AppStrings.themeLight),
                              ('dark', AppStrings.themeDark),
                              ('system', AppStrings.themeSystem),
                            ])
                              FilterChipX(
                                label: l,
                                selected: store.prefs.theme == v,
                                onTap: () => setState(
                                  () => store.updatePrefs((pr) => pr.theme = v),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(AppStrings.generalTextSize),
                        Slider(
                          value: store.prefs.generalTextSize,
                          min: 13,
                          max: 22,
                          divisions: 9,
                          label: '${store.prefs.generalTextSize.round()}',
                          onChanged: (v) => setState(
                            () => store.updatePrefs(
                              (pr) => pr.generalTextSize = v,
                            ),
                          ),
                        ),
                        Text(
                          AppStrings.onboardingOffline,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 6; i++)
                    AnimatedContainer(
                      duration: AppMotion.duration(
                        context,
                        store.prefs.reducedMotion,
                        AppMotion.fast,
                      ),
                      curve: AppMotion.curve,
                      width: i == page ? 22 : 8,
                      height: 8,
                      margin: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: i == page ? p.primary : p.border,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: MidadPrimaryButton(
                  label: page >= 5 ? AppStrings.startUsing : AppStrings.next,
                  height: 52,
                  onPressed: () =>
                      page >= 5 ? finish() : setState(() => page++),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _medallion(BuildContext context, IconData icon) {
    final palette = context.palette;
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        color: palette.softSurface.withValues(alpha: 0.65),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 52, color: palette.primary),
    );
  }
}
