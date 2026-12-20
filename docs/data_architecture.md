# Midad Data Architecture (BRD §11, §12, §20, §25.1)

Storage: one JSON document in Android SharedPreferences via platform
channel `midad/prefs`, key `midad_data_v1`, **schema 3**. No INTERNET
permission. App-private storage only.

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
- `MidadPreferences`: theme light/dark/system, accent, independent text
  sizes, grid/list, sounds/haptics/reduced motion, onboarding flag, PIN
  hash+salt (PBKDF2, never the PIN), auto-lock, notification categories/
  schedule/privacy, goals, next reading plan.

## Migration schema 2 -> 3 (tested)
Legacy single book `status` splits: owned->owned/notStarted,
wishlist->wishlist/notStarted, reading->owned/reading,
finished->owned/finished. `sepia` theme -> light. Legacy fontScale ->
general text size. Writing sparks -> Quick Ideas (originals preserved).
Existing data => onboarding marked done (never forced, §14.4).
Corrupt payloads are preserved under a side key, never silently reset.

## Backup / restore / export
Full backup: all records + settings + relationships + Recently Deleted,
schema version + FNV-1a integrity checksum. Optional password encryption:
AES-256-GCM, PBKDF2-HMAC-SHA256 120k iterations, random salt/nonce
(pointycastle — the single added runtime dependency, documented).
Restore: validate + preview counts + safety backup (memory + prefs key)
+ all-or-nothing apply + rollback if the save fails; never silent merge.
Exports: CSV books; Markdown/TXT quotes and writing (individual/selected).
Exports are copied to clipboard for the user to save/share explicitly —
nothing leaves the device automatically.

## Privacy
Writing/ideas/salon private by default; no auto-publish, no analytics,
no private content in notifications unless explicitly enabled, no private
content in logs. Optional PIN lock (salted PBKDF2 hash, configurable
auto-lock, drafts preserved behind lock). Reminders are local
AlarmManager notifications, opt-in and off by default, generic text.
