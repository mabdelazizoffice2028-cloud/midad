# Midad BRD v1.4 — Classification and Traceability

Source: `Markdown.md` (3170 lines, Version 1.4). Rule applied literally:
only stated changes were made; Amiri, approved palettes, four destinations,
owner identity, existing catalogues/features and offline privacy are preserved.

## Classification
- Preserve (MUST): CORE-001, DESIGN-001, OFFLINE-001, DATA-001,
  existing library/writing/salon/quotes/notes/catalogues/search/settings.
- Improve (MUST): WRITE-001, SEARCH-001, ACCESS-001, PRIV-001,
  BACKUP-001, PORT-001, DIAG-001, META-001.
- New (MUST): READER-001, READER-002, ASSET-001..004, IMAGE-001,
  STORAGE-001, EXPORT-001, EXPORT-002, ASSETLIB-001.
- Should: WRITE-002 bounded history, DIAG-002 diagnostics export,
  SEARCH-002 ranking/filters, META-002 rich optional metadata.
- Future/out: cloud/accounts/social/AI/OCR/TTS/gamification/online metadata/
  telemetry/multi-device concurrent editing. Not implemented.

## Verification
Requirement IDs are cited in new tests where practical. Runtime-only items
(real-device TalkBack, low-memory profiling, Photo Picker/SAF on Mustafa's
phone, large PDF/EPUB corpus, recent-apps snapshot) remain unverified until
device trial; they are not claimed complete from compilation alone.

## Persistence reconciliation
Source uses SharedPreferences key `midad_data_v1`; schema is now 4.
The BRD's observed `midad_data_v16` is not present in this repository and
is therefore an unresolved external-build observation, not guessed.
App 1.2.1+4, schema 4, backup format `midad-backup` v2, asset library v1
are tracked independently. Since 1.2.1 new backups declare
`checksumAlgorithm: SHA-256` with a full 64-hex SHA-256 payload
checksum; pre-1.2.1 backups carry an 8-hex FNV-1a checksum with no
algorithm field and remain importable, while a declared SHA-256 with a
legacy-shaped checksum (or an unknown algorithm) is refused.


## Gemini risk review (2026-12-23)
1. Scope: theme files and app shell/navigation are byte-identical to the
   pre-v1.4 baseline; Amiri remains the only font family; RTL and four
   destinations are unchanged. New surfaces are contextual only.
2. FUTURE scope: no cloud/account/social/AI/OCR/TTS/gamification/telemetry
   schema or feature was added.
3. Draft checkpoints are stored separately from canonical writings and
   from content-version snapshots. A checkpoint carries record ID, editor
   session ID, base SHA-256+length and draft SHA-256+length. It is cleared
   after confirmed save, after explicit recovery rejection, before history
   restore scheduling, and discarded if the canonical base changed.
4. Version snapshots are de-duplicated by full SHA-256+length. Pruning to
   20 preserves the head, pinned snapshots and the last valid snapshot;
   corrupt snapshots are not protected merely for being old.
5. Diagnostics are allow-listed on write and on load. Free text, paths,
   titles, bodies and secrets cannot enter the stored diagnostic record.
6. Arabic search normalizes a derived query/field view only; display text
   is never mutated. There is no persistent FTS index to go stale: search
   is rebuilt from canonical records on each query, with MidadStore as the
   single writer. The reliability ArabicSearchIndex remains a tested
   derived-index component, not a second source of truth.
7. Managed import streams to staging, validates signature, computes full
   SHA-256 and exact length, then commits the managed copy. Metadata save
   is the commit point in the integration layer; if it fails, newly managed
   copies are rolled back and the user's original source is never deleted.
   Exact duplicates use SHA-256 only; near duplicates are not merged.
8. Full-package restore validates manifest, backup schema/checksum,
   asset relationships, safe paths, exact lengths and SHA-256 before live
   files or data change. Binaries are staged, overwritten files preserved,
   data import is safety-backed, and failure rolls back data and files.
   Future schema backups are refused.
9. Lock privacy: FLAG_SECURE is enabled when PIN lock is configured; the
   editor persists a bound checkpoint on inactive/hidden/paused. Editor
   text is not placed in Flutter restoration state. Existing auto-lock
   timing was not changed.
10. Device-only verification remains open: forced process kill during IME
    composition, TalkBack, Photo Picker/SAF, large PDF/EPUB memory use,
    recent-apps snapshot and Mustafa's phone. These are not claimed from
    unit/widget tests.

## Requirement status
| ID | Status | Evidence / remaining verification |
|---|---|---|
| CORE-001 | Implemented; unit/widget verified | Shell unchanged from baseline; device walkthrough pending |
| DESIGN-001 | Implemented; baseline verified | Theme files unchanged; Amiri only; device visual review pending |
| OFFLINE-001 | Implemented; manifest verified after APK build | No INTERNET permission; device offline trial pending |
| DATA-001 | Implemented; unit verified | Schema 3→4 and legacy backup tests |
| WRITE-001 | Implemented; unit verified | Bound checkpoint tests; forced-kill/IME device test pending |
| WRITE-002 | Implemented; unit/widget verified | Bounded/protected pruning and restore tests |
| ASSET-001 | Implemented; widget/unit verified | Cover editor/import/bundled/default; device picker pending |
| ASSET-002 | Implemented; widget verified | Gallery filters/search/details |
| ASSET-003 | Implemented; unit verified | Exact SHA-256 skip/reuse/keep-separate |
| ASSET-004 | Implemented; unit verified | Mixed batch partial-failure test |
| IMAGE-001 | Implemented; widget verified | Preview/zoom/pan/reset; large-image device memory pending |
| STORAGE-001 | Implemented; unit/widget verified | Category stats and safe cleanup |
| EXPORT-001 | Implemented; unit verified | Writing ZIP manifest/checksums |
| EXPORT-002 | Implemented; unit verified | Digital-book ZIP manifest/checksums; device round-trip pending |
| BACKUP-001 | Implemented; unit verified | Staged validation/rollback; SHA-256 new backups + legacy FNV-1a import unit-tested; clean-install device restore pending |
| PORT-001 | Implemented; unit verified | Versioned format, relative paths, future-schema refusal |
| PRIV-001 | Implemented; unit verified | PIN hashing, diagnostic allow-list, FLAG_SECURE; snapshot device test pending |
| DIAG-001 | Implemented; unit verified | Interrupted-operation reconciliation; force-stop device test pending |
| META-001 | Implemented; unit verified | Stable IDs, metadata search, relinking |
| SEARCH-001 | Implemented; unit verified | Arabic normalization without display mutation |
| ACCESS-001 | Implemented; widget verified | RTL/labels/scaling preserved; TalkBack device test pending |
| READER-001 | Implemented; widget/unit verified | In-app PDF reader; large-file device test pending |
| READER-002 | Implemented; widget/unit verified | In-app EPUB parser/reader; corpus device test pending |
| PERF-001 | Implemented; not device-verified | Streaming/bounded design; constrained-device profiling pending |
| ASSETLIB-001 | Implemented; unit verified | Bundled covers separate from user assets |
| DIAG-002 | Implemented; widget verified | Privacy preview/export screen |
| SEARCH-002 | Implemented; unit verified | Filters and Arabic ranking component |
| META-002 | Implemented; unit verified | Optional bibliographic fields |
