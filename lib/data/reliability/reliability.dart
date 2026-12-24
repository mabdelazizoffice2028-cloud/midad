/// Reliability module (BRD §29.1–29.10, §30–31).
///
/// Pure data-layer building blocks with no platform or network
/// dependency: bounded content version history, safe-write draft
/// checkpoints over injected key-value callbacks, a privacy-safe
/// bounded diagnostic log, an Arabic-aware offline search index,
/// and backup manifest/version-compatibility helpers. Wiring into
/// the store, editors, and settings is a separate integration step.
library;

export 'arabic_search_index.dart';
export 'backup_manifest.dart';
export 'content_version.dart';
export 'diagnostic_event.dart';
export 'diagnostic_log.dart';
export 'draft_checkpoint.dart';
export 'version_history_service.dart';
