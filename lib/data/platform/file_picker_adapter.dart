import 'package:file_picker/file_picker.dart';

/// File-picker contract (PRD Phase 3/5): callers depend on this narrow
/// interface, not on the plugin directly.
abstract interface class FilePickerAdapter {
  Future<FilePickerResult?> pickFiles({
    required FileType type,
    List<String>? allowedExtensions,
    bool allowMultiple = false,
    bool withReadStream = false,
    bool withData = true,
  });
}

class SystemFilePickerAdapter implements FilePickerAdapter {
  const SystemFilePickerAdapter();
  @override
  Future<FilePickerResult?> pickFiles({
    required FileType type,
    List<String>? allowedExtensions,
    bool allowMultiple = false,
    bool withReadStream = false,
    bool withData = true,
  }) => FilePicker.pickFiles(
    type: type,
    allowedExtensions: allowedExtensions,
    allowMultiple: allowMultiple,
    withReadStream: withReadStream,
    withData: withData,
  );
}
