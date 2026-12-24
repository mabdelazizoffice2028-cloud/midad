# BRD Compliance Checklist (passes performed before release)

Pass 1 — tokens/identity: exact light/dark hex values verified by grep;
Amiri only (no Noto in code, pubspec, or APK contents); sepia only as a
migration branch; no INTERNET in any manifest; 8 token files; 7 card
families; buttons 52/44/36 + 48dp icons; semantics labels.
Pass 2 — features per section (below). Pass 3 — data/tests/APK contents.

- §2 Identity/palettes/typography/tokens: done (contrast note in
  design_tokens.md).
- §3 Shared UI: cards/inputs/chips/overlays/states/headers + Component
  Showcase (Settings>About, tap/long-press), motion/sound/haptics.
- §4 Navigation: exactly 4 labelled destinations, outline icons, calm
  blue active + bold label (not color alone), IndexedStack state,
  reselect no-op, search/settings header only.
- §5 Library: ownership vs reading independent + migration; 5 views;
  grid 2-col (4 tablet)/list persisted; search/filter/sort; full
  add/edit fields + duplicate warning-allow; detail cover/progress/
  sessions/quotes vs notes/favorite/delete choices; independent
  progress; session pause/resume; journey without gamification.
  Catalogues preserved inside Library (100 Sunnah + world authors +
  reading log + quotes).
- §6 Writing: page-like Amiri editor, heading/bold/italic/bullets/
  numbered markdown toolbar + preview, debounced autosave honest
  states, ideas CRUD/convert/link preserving original, categories/tags,
  search/sort/filter, MD/TXT individual+selected export.
- §7 Salon: book/topic/review, ID links no duplication, drafts, private.
- §8 Desk: exact 7-item order; stable quote of day + manual browse;
  3 stats from authoritative records; inline quick idea; recent
  writing; optional plan edit/delete (book untouched).
- §9 Settings: exactly 6 groups; light/dark/system; limited accents;
  independent sizes; sounds/haptics/reduced motion.
- §10 Search: dedicated screen, 6 filters + notes, Arabic normalization,
  opens original, context preserved by navigation stack.
- §11 Data: full backup + SHA-256 checksum (legacy FNV-1a backups still
  importable) + schema 4; AES-256-GCM/PBKDF2 optional
  encryption; restore preview/safety/rollback; CSV + MD/TXT exports.
  BRD v1.4 adds ZIP full backup/export packages with binaries, manifest,
  exact lengths and SHA-256 validation before staged restore.
- §12 Privacy: private defaults, PIN lock hashed + auto-lock + draft
  preservation, Recently Deleted 30 days all types, book deletion
  3 choices with summary.
- §13 Notifications: opt-in off by default, per-category, schedule
  time/days, pause, private-content toggle, local AlarmManager,
  generic text; limitation: inexact timing, tap opens app (not the
  exact record), no snooze action.
- §14 Onboarding: welcome + 4 skippable + initial prefs; existing
  users skip via migration flag.
- §15 Accessibility: semantics, 48dp targets, contrast-documented
  palette, text scaling respected, RTL; limitation: no real-device
  TalkBack test in this environment.
- §16 Performance/offline: local-first, lazy lists, offline dependencies
  only (reader/archive/parser/crypto/picker), no INTERNET permission.
- §17 Testing: analyze clean; full unit/widget suite covers migration,
  encryption, restore, search, stats, PIN, reader, assets and reliability.
  Device-tier testing remains pending on the owner's phone.
- §18–19 Roadmap/reporting: README phase report; docs handover set.
- §20 Constraints: same applicationId com.mustafa.midad, signing config
  preserved (key.properties if present else debug, unchanged), no
  keystore committed, CI analyze+test+build.
- §22 Out of scope respected: no cloud/accounts/publishing/gamification.

## BRD v1.4 pass
- Preserve: Amiri, palettes, four destinations, catalogues, offline/no INTERNET.
- New: PDF/EPUB integrated readers, digital import, attachments in
  book/writing/salon, cover sources/editor, unified gallery, image preview,
  batch import, storage dashboard, writing/digital export packages,
  full backup package with binaries + restore.
- Improve: schema 4 migration, metadata, Arabic asset search, writing
  checkpoint/version history, diagnostics, FLAG_SECURE with lock.
- Dependencies: pdfrx, archive, xml, html, crypto, path_provider,
  file_picker (scoped pickers; no broad storage/network permission).
- Unverified on real device: TalkBack, low-memory large files, picker flows,
  recent-apps snapshot, Mustafa phone trial.

- Gemini risk pass: checkpoint/session/base binding, protected version
  pruning, diagnostic allow-listing, derived-only Arabic normalization,
  metadata-commit rollback for imports, staged full-package restore and
  future-schema refusal are implemented and unit-tested where feasible.
