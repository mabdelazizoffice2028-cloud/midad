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
- §11 Data: full backup + checksum + schema; AES-256-GCM/PBKDF2 optional
  encryption; restore preview/safety/rollback; CSV + MD/TXT exports
  (clipboard, explicit user handling — documented limitation vs file
  save dialog, which needs a plugin/permissions).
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
- §16 Performance/offline: local-first, lazy lists, one small dependency
  (pointycastle, crypto only), arm64 APK ~18.5 MB.
- §17 Testing: analyze clean, 26 tests incl. migration/encryption/
  restore/search/stats/PIN; journeys A–D covered by unit/widget tests
  at store level; device-tier testing pending owner's phone.
- §18–19 Roadmap/reporting: README phase report; docs handover set.
- §20 Constraints: same applicationId com.mustafa.midad, signing config
  preserved (key.properties if present else debug, unchanged), no
  keystore committed, CI analyze+test+build.
- §22 Out of scope respected: no cloud/accounts/publishing/gamification.
