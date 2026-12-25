import '../data/platform/file_picker_adapter.dart';
import '../data/platform/privacy_screen_adapter.dart';
import '../data/repositories/midad_store.dart';

/// Manual constructor injection (no new dependencies, per supplemental
/// constraint 1). Composition root only.
class MidadDependencies {
  final MidadStore store;
  final PrivacyScreenAdapter privacy;
  final FilePickerAdapter filePicker;
  const MidadDependencies({
    required this.store,
    this.privacy = const PrivacyScreenAdapter(),
    this.filePicker = const SystemFilePickerAdapter(),
  });
  factory MidadDependencies.create({MidadStore? store}) =>
      MidadDependencies(store: store ?? MidadStore());
}
