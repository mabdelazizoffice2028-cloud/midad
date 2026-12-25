import '../data/assets/asset_service.dart';
import '../data/platform/file_picker_adapter.dart';
import '../data/platform/privacy_screen_adapter.dart';
import '../data/repositories/midad_store.dart';

/// Manual constructor injection (no new dependencies). Composition root.
class MidadDependencies {
  final MidadStore store;
  final PrivacyScreenAdapter privacy;
  final FilePickerAdapter filePicker;
  final AssetService assetService;

  MidadDependencies({
    required this.store,
    this.privacy = const PrivacyScreenAdapter(),
    this.filePicker = const SystemFilePickerAdapter(),
    AssetService? assetService,
  }) : assetService = assetService ?? AssetService(filePicker: filePicker);

  factory MidadDependencies.create({MidadStore? store}) =>
      MidadDependencies(store: store ?? MidadStore());
}
