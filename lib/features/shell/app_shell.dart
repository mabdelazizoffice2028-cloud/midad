import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common.dart';
import '../../data/platform/file_picker_adapter.dart';
import '../../data/repositories/midad_store.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../salon/salon_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../writing/writing_screen.dart';

/// Exactly four primary destinations (BRD §4). Search and Settings are
/// header actions only. All sections stay mounted, preserving state;
/// reselecting the active destination does not reset it.
class AppShell extends StatefulWidget {
  final MidadStore store;
  final FilePickerAdapter filePicker;

  /// Injectable for deterministic golden tests; defaults to now.
  final DateTime Function()? clock;
  const AppShell({
    super.key,
    required this.store,
    this.filePicker = const SystemFilePickerAdapter(),
    this.clock,
  });
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;

  void goTo(int i) {
    if (i == index) return; // reselect: preserve state, no reset
    interfaceTick(context);
    setState(() => index = i);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final titles = [
      AppStrings.desk,
      AppStrings.library,
      AppStrings.writingNotebook,
      AppStrings.salon,
    ];
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(titles[index]),
          actions: [
            MidadIconButton(
              icon: Icons.search_outlined,
              label: AppStrings.searchAction,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GlobalSearchScreen(
                    store: store,
                    filePicker: widget.filePicker,
                  ),
                ),
              ),
            ),
            MidadIconButton(
              icon: Icons.settings_outlined,
              label: AppStrings.settingsAction,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(
                    store: store,
                    filePicker: widget.filePicker,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: !store.loaded
            ? const LoadingState()
            : Column(
                children: [
                  if (store.loadWarning != null)
                    MaterialBanner(
                      content: Text(store.loadWarning!),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SettingsScreen(
                                store: store,
                                filePicker: widget.filePicker,
                              ),
                            ),
                          ),
                          child: Text(AppStrings.settings),
                        ),
                      ],
                    ),
                  if (store.saveFailed)
                    MaterialBanner(
                      content: Text(AppStrings.saveFailedWarning),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SettingsScreen(
                                store: store,
                                filePicker: widget.filePicker,
                              ),
                            ),
                          ),
                          child: Text(AppStrings.backupSection),
                        ),
                      ],
                    ),
                  Expanded(
                    // All four destinations stay mounted (state and scroll
                    // position preserved, exactly like IndexedStack) but
                    // switching cross-fades instead of hard-cutting.
                    // Inactive pages ignore touches and semantics.
                    child: Stack(
                      children: [
                        for (final (i, page) in [
                          HomeScreen(
                            store: store,
                            goTo: goTo,
                            filePicker: widget.filePicker,
                            clock: widget.clock,
                          ),
                          LibraryScreen(
                            store: store,
                            filePicker: widget.filePicker,
                          ),
                          WritingScreen(
                            store: store,
                            filePicker: widget.filePicker,
                          ),
                          SalonScreen(
                            store: store,
                            filePicker: widget.filePicker,
                          ),
                        ].indexed)
                          Positioned.fill(
                            // Offstage + TickerMode keep hidden pages out
                            // of finders/semantics and pause their
                            // animations; the incoming page fades in.
                            child: Offstage(
                              offstage: i != index,
                              child: TickerMode(
                                enabled: i == index,
                                child: IgnorePointer(
                                  ignoring: i != index,
                                  child: ExcludeSemantics(
                                    excluding: i != index,
                                    child: AnimatedOpacity(
                                      opacity: i == index ? 1 : 0,
                                      duration: AppMotion.duration(
                                        context,
                                        store.prefs.reducedMotion,
                                        AppMotion.fast,
                                      ),
                                      curve: AppMotion.curve,
                                      child: page,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: goTo,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: context.palette.primary),
              label: AppStrings.desk,
            ),
            NavigationDestination(
              icon: const Icon(Icons.library_books_outlined),
              selectedIcon: Icon(
                Icons.library_books,
                color: context.palette.primary,
              ),
              label: AppStrings.library,
            ),
            NavigationDestination(
              icon: const Icon(Icons.edit_note_outlined),
              selectedIcon: Icon(
                Icons.edit_note,
                color: context.palette.primary,
              ),
              label: AppStrings.writingNotebook,
            ),
            NavigationDestination(
              icon: const Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum, color: context.palette.primary),
              label: AppStrings.salon,
            ),
          ],
        ),
      ),
    );
  }
}
