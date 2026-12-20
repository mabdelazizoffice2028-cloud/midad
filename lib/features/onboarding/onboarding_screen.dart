import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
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
          padding: const EdgeInsets.all(24),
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
              if (page == 0) ...[
                Icon(Icons.auto_stories_outlined, size: 72, color: p.primary),
                const SizedBox(height: 16),
                Text(
                  AppStrings.appName,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: p.heading,
                  ),
                ),
                Text(
                  AppStrings.onboardingWelcome,
                  style: TextStyle(fontSize: 22, color: p.heading),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.onboardingPhrase,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, color: p.text, height: 1.8),
                ),
                Text(
                  AppStrings.onboardingOffline,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.muted, height: 1.7),
                ),
              ] else if (page <= 4) ...[
                Icon(pages[page - 1].$1, size: 64, color: p.primary),
                const SizedBox(height: 16),
                Text(
                  pages[page - 1].$2,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: p.heading,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  pages[page - 1].$3,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, color: p.text, height: 1.8),
                ),
              ] else ...[
                Text(
                  AppStrings.initialPrefs,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: p.heading,
                  ),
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
                    () => store.updatePrefs((pr) => pr.generalTextSize = v),
                  ),
                ),
                Text(
                  AppStrings.onboardingOffline,
                  style: TextStyle(color: p.muted, height: 1.7),
                ),
              ],
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 6; i++)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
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
}
