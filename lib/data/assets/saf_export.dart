/// Bounded-memory export to a user-chosen destination (FIX-04).
///
/// The Android side (`midad/saf_export` in MainActivity) opens the
/// Storage Access Framework `ACTION_CREATE_DOCUMENT` picker and then
/// copies the source file to the chosen document through a fixed-size
/// buffer on a background thread. Only the source path, the suggested
/// filename, and the MIME type cross the platform channel — the file
/// bytes never enter Dart memory, however large the attachment or the
/// ZIP package is. This replaces the previous
/// `FilePicker.saveFile(bytes: await file.readAsBytes())` wiring, which
/// loaded the whole file into RAM before showing the save dialog.
///
/// Outcomes are reported honestly and distinctly:
/// - [SafExportStatus.saved]: the copy finished and the byte count
///   matched the source length.
/// - [SafExportStatus.cancelled]: the user dismissed the system
///   picker; nothing was created or written.
/// - [SafExportException]: the export failed (missing source, busy,
///   unwritable destination, interrupted copy). The native side makes
///   a best effort to delete a partially written document, and the
///   exception says whether that cleanup succeeded, so the UI never
///   claims a clean cancellation or a successful save that did not
///   happen.
library;

import 'dart:io';

import 'package:flutter/services.dart';

enum SafExportStatus { saved, cancelled }

class SafExportResult {
  final SafExportStatus status;

  /// Display name of the created document as reported by the provider
  /// (the user may have renamed it in the picker); empty on cancel.
  final String displayName;

  /// Bytes copied and verified against the source length; 0 on cancel.
  final int bytesCopied;

  const SafExportResult({
    required this.status,
    this.displayName = '',
    this.bytesCopied = 0,
  });

  bool get isSaved => status == SafExportStatus.saved;
  bool get isCancelled => status == SafExportStatus.cancelled;
}

class SafExportException implements Exception {
  /// Stable machine code from the platform side (`source_missing`,
  /// `busy`, `picker_unavailable`, `copy_failed`, `unavailable`, …).
  final String code;

  /// True when a partially written destination document may still
  /// exist because deleting it failed. The UI must not claim that
  /// nothing was written in that case.
  final bool partialMayRemain;

  const SafExportException(this.code, {this.partialMayRemain = false});

  @override
  String toString() =>
      'SafExportException($code, partialMayRemain: $partialMayRemain)';
}

/// Streams [source] to a document the user picks in the system save
/// dialog, suggesting [fileName] and [mimeType]. The source file is
/// only read, never modified or deleted.
class SafExporter {
  static const MethodChannel channel = MethodChannel('midad/saf_export');

  final MethodChannel _channel;

  const SafExporter([this._channel = channel]);

  Future<SafExportResult> saveFileStreaming({
    required File source,
    required String fileName,
    String mimeType = 'application/octet-stream',
  }) async {
    final Map<dynamic, dynamic>? reply;
    try {
      reply = await _channel.invokeMapMethod<dynamic, dynamic>(
        'saveFileStreaming',
        <String, Object?>{
          'sourcePath': source.path,
          'fileName': fileName,
          'mimeType': mimeType,
        },
      );
    } on PlatformException catch (e) {
      throw SafExportException(
        e.code,
        partialMayRemain:
            e.details is Map && (e.details as Map)['partialMayRemain'] == true,
      );
    } on MissingPluginException {
      // No native handler (non-Android build or an old binary). Fail
      // honestly instead of falling back to loading the whole file
      // into memory, which is exactly what FIX-04 removes.
      throw const SafExportException('unavailable');
    }
    if (reply == null) {
      throw const SafExportException('no_reply');
    }
    switch (reply['status']) {
      case 'saved':
        return SafExportResult(
          status: SafExportStatus.saved,
          displayName: '${reply['displayName'] ?? ''}',
          bytesCopied: (reply['bytesCopied'] as num?)?.toInt() ?? 0,
        );
      case 'cancelled':
        return const SafExportResult(status: SafExportStatus.cancelled);
      default:
        throw const SafExportException('bad_reply');
    }
  }
}
