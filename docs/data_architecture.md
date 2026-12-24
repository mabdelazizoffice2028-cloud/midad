# Midad Data Architecture (BRD §11, §12, §20, §25.1)

Storage: one JSON document in Android SharedPreferences via platform
channel `midad/prefs`, key `midad_data_v1`, **schema 4**
(`MidadStore.schemaVersion`). App version 1.3.0+5, backup format
`midad-backup` v2 and asset-library v1 are tracked independently of the
schema. No INTERNET permission. App-private storage only.

## Records & relationships (stable IDs, no duplicated content)
- `Book`: ownership (`owned|wishlist|borrowed|other`) and reading status
  (`notStarted|reading|finished`) are independent fields; progress,
  category, tags, format, rating, ISBN/publisher/year, acquisition date,
  cover color/path, final impression, dates.
- `ReadingSession.bookId -> Book` (nullable for free-text sessions);
  start/end timestamps and pages; editing rolls page effect back first,
  so statistics never double-count.
- `Quote.bookId -> Book`; `BookNote.bookId -> Book` (separate record type
  from quotes and from writing).
- `WritingEntry` (markdown-style body, category, tags, draft/complete,
  optional `sourceIdeaId`); `QuickIdea` (optional `linkedWritingId`;
  conversion/linking preserves the original idea).
- `SalonSession` type `book|topic|review`, `bookId` + linked
  book/quote/writing ID lists; deleting a source never deletes salon
  content silently.
- `DeletedItem` (Recently Deleted): type + payload + deletedAt, 30-day
  retention, restore individual/all, permanent delete explicit.
- Schema-4 collections: `assets` + `assetLinks` (managed attachments and
  their book/writing/salon relationships, SHA-256 + exact length per
  file), `contentVersions` (bounded writing history), `draftCheckpoints`
  (bound editor checkpoints), `diagnostics` (allow-listed local events)
  and `operations` (interrupted-operation reconciliation).
- `MidadPreferences`: theme light/dark/system, accent, independent text
  sizes, grid/list, sounds/haptics/reduced motion, onboarding flag, PIN
  hash+salt (PBKDF2, never the PIN), auto-lock, notification categories/
  schedule/privacy, goals, next reading plan.

## Migrations (tested)
Schema 2 -> 3: legacy single book `status` splits:
owned->owned/notStarted, wishlist->wishlist/notStarted,
reading->owned/reading, finished->owned/finished. `sepia` theme ->
light. Legacy fontScale -> general text size. Writing sparks -> Quick
Ideas (originals preserved).
Schema 3 -> 4: the schema-4 collections above default to empty; every
existing record is preserved unchanged. Backups from a future schema
(> 4) are refused, never partially applied.
Existing data => onboarding marked done (never forced, §14.4).
Corrupt payloads are preserved under a side key, never silently reset.

## Backup / restore / export
Full backup: all records + settings + relationships + Recently Deleted,
with `format: midad-backup`, `formatVersion: 2`, `schemaVersion: 4`,
`assetLibraryVersion: 1` and an integrity checksum over the payload.
Since 1.3.0 new backups declare `checksumAlgorithm: SHA-256` and carry
the full 64-hex SHA-256 of the UTF-8 JSON payload. Backups written
before 1.3.0 carry an 8-hex FNV-1a checksum with no algorithm field and
remain importable (including schema-3- and schema-2-shaped payloads);
a backup that declares SHA-256 but carries a legacy-shaped checksum,
or declares an unknown algorithm, is refused. Optional password
encryption: AES-256-GCM, PBKDF2-HMAC-SHA256 120k iterations, random
salt/nonce (pointycastle). Runtime dependencies are local-only:
pointycastle, pdfrx, archive, xml, html, crypto, path_provider and
file_picker — none of them uses the network.
Restore: validate + preview counts + safety backup (memory + prefs key)
+ all-or-nothing apply + rollback if the save fails; never silent merge.
Full-package (ZIP) backups additionally validate the manifest, safe
relative paths, exact lengths and per-file SHA-256 before staged
restore. Exports: CSV books; Markdown/TXT quotes and writing
(individual/selected); writing/digital-book ZIP packages with manifest
checksums. Exports happen only on explicit user action (file save or
clipboard copy) — nothing leaves the device automatically.

## Privacy
Writing/ideas/salon private by default; no auto-publish, no analytics,
no private content in notifications unless explicitly enabled, no private
content in logs. Optional PIN lock (salted PBKDF2 hash, configurable
auto-lock, drafts preserved behind lock, FLAG_SECURE with lock).
Reminders are local AlarmManager notifications, opt-in and off by
default, generic text.
