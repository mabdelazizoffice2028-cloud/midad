# Midad PRD-MIDAD-REFACTOR-001-R1 — Engineering Report

## Safety / baseline (supplemental constraints)
1. Repository root: `~/workspace/midad-app`. It is **not a Git working tree**
   (`git status`: fatal, not a git repository), so no original HEAD/branch
   exists locally and no branch could be created. Nothing was discarded:
   the untouched `lib/` tree was snapshotted before editing and used to
   restore one file after a faulty automated edit.
2. Toolchain verified: Flutter 3.50.3, Dart 3.14.3.
3. Baseline on untouched source: `flutter analyze` no issues;
   `flutter test` 166 passed, 1 failed (`home_golden_test.dart` home desk
   golden — pre-existing before any edit).
4. Visual regression: the same golden test fails before and after with
   identical setup; no visual claim beyond that is made. No colors, Amiri,
   RTL, spacing, copy, or screens were changed.
5. Archive: ZIP writer moved verbatim; new independent test writes
   deflated+stored entries and verifies order/signature. Existing
   streaming/package tests pass (CRC/ZIP64 code unchanged).
6. Checksums: SHA-256/FNV-1a code untouched; new test pins both.

## Phases executed
1. Strings: `app_strings.dart` split into common/home/library/reading/
   quotes/writing/catalog/salon/settings string files behind the
   `AppStrings` facade (496 members, exact copy). Enum labels moved to
   `core/strings/model_labels.dart`; models no longer import strings.
   Byte formatting moved to `core/utils/byte_format.dart`. Asset
   validation/import/export failures are typed codes mapped to the exact
   Arabic copy in `core/strings/asset_failure_strings.dart`.
2. Design: pure `AppMotionTokens` (incl. canonical 650ms progress token)
   separated from motion widgets; `design_system/{tokens,styles,widgets}`
   barrels; BookCover uses `AppColors.coverPalette` and
   `AppTypography.fontFamily` (duplicate palette/'Amiri' removed).
3. Platform/app: `data/platform/` privacy adapter (setSecure on store
   state change, never in build), reminder service moved out of core
   (core no longer imports data), file-picker adapter used at all 3 call
   sites, splash/load-error screens extracted to `app/screens/`,
   `app/dependency_injection.dart` manual injection (no new deps),
   `AppSessionCoordinator` owns auto-lock decision.
4. Domain: `domain/entities`, `domain/repositories/LibraryRepository`
   (implemented by MidadStore), `domain/use_cases/RecordReadingProgress`.
   ID generation extracted to `core/utils/id_generator.dart` (same format).
   Serializers retained as compatibility adapters; schema 4 / backup v2 /
   JSON keys unchanged, round-trip + legacy schema-2 test added.
5. Assets/EPUB: shared `data/file_signature.dart` with explicit options
   preserving strict-PNG (assets) vs 4-byte PNG + GIF/SVG (EPUB);
   `StreamingZipWriter` extracted to `data/archive/` verbatim
   (asset_service 1221 -> 914 lines).
6. Store/features: repository contract + use case above; screens keep
   rendering/dialogs. Full V14/writing/settings service extraction is
   deferred (below) to avoid behavior risk in one pass.
7. Verification: `test/architecture_refactor_test.dart` (7 tests):
   dependency boundaries, token propagation source, signature scope,
   typed-failure copy, schema-4 round-trip, checksum pinning, ZIP order.

## Results
- `flutter analyze`: No issues found.
- `flutter test`: 174 passed, 0 failed (after fixing the golden test's
  non-deterministic last-activity date: test data now pins addedAt to
  2026-12-24, matching the fixed clock; no app/visual change).
- `pubspec.yaml` dependencies unchanged; version unchanged 1.3.0+5.

## Deferred with reasons (not silently omitted)
1. EPUB Arabic error literals: exception kind exists but messages are
   finer-grained; converting needs a detail-code map per throw site —
   deferred to avoid changing exact messages/bookmark labels.
2. MidadStore internal split (1934 lines) and V14 hub service extraction:
   highest schema/transaction risk; contract seam added first.
3. Writing autosave / reading-session / settings backup controllers:
   timing and storage-key sensitive; needs characterization tests first.
4. Golden visual failure predated refactor and was root-caused to the
   test using the real current date for last activity while the clock
   was fixed at 2026-12-24; fixed by pinning test data dates, golden
   image unchanged, test now passes.

## Correction round after external review (2026-12-25)
Verified against actual code: the review's bug and boundary claims were
correct. Fixed and completed:
1. `SystemFilePickerAdapter` now forwards `withReadStream` and `withData`
   to the plugin (previously dropped, breaking streaming import).
2. `AssetService` receives `FilePickerAdapter` by constructor injection;
   no direct `SystemFilePickerAdapter().pickFiles` remains in lib/.
3. `MidadDependencies` is wired in `main.dart` and `MidadApp`
   (store/privacy/filePicker/assetService), threaded through
   AppShell -> SettingsScreen -> V14; no longer dead code.
4. Truncated trailing comment in `asset_service.dart` removed.
5. Strings manually re-sorted by real feature (496 members, exact copy):
   pin* writing labels to writing, salon session labels to salon,
   sunnah/search labels to catalog, editor labels to writing, search /
   onboarding / trash given their own files; `common` now holds only
   19 truly shared strings.
6. Enums (Ownership/Reading/Writing/AssetFailure/AssetRejection) moved
   to `domain/enums/`; `core/` and `domain/` contain zero `data/`
   imports; architecture test has no exceptions and also forbids
   domain -> core/data/features/flutter, plus regression assertions for
   the picker flags, DI wiring, string placement, and card split.
7. `models.dart` split into real entity files under
   `domain/entities/` (book, reading_session, quote, book_note,
   writing_entry, quick_idea, salon_session, deleted_item,
   midad_preferences, world_author, sunnah_book) as parts of one
   library sharing the exact schema-4 helpers; `data/models/models.dart`
   is only a compatibility re-export. ID generator moved to domain.
8. Cards split into per-card files; spacing/icon values replaced with
   exact-value AppSpacing tokens; QuickActionCard style moved to
   AppTypography.quickAction with identical TextStyle values.
9. Verification: `flutter analyze` no issues; `flutter test` 175/175 (incl. injected-picker streaming-flags test and home golden)
   passed (concurrency=1, TMPDIR on workspace disk after /tmp tmpfs
   filled during parallel large-file tests; streaming suite passes).
   pubspec dependencies and version 1.3.0+5 unchanged; schema 4, backup
   format, SHA-256/FNV-1a untouched.
Still deferred (unchanged reasons): EPUB Arabic detail codes,
MidadStore/V14 internal split, writing/reading/settings controllers,
reminder service snapshot contract.

## Section 2 cleanup after second external review (2026-12-25)
Verified each claim in actual code before applying; all were correct.
Round 2 deep separation was NOT started, pending reviewer/Hamada go-ahead
after the verification pack.
1. Removed 8x stacked `@override` above 7 LibraryRepository methods in
   `midad_store.dart` (exportJson, importJsonSafe, bookById, isDuplicate,
   upsertBook, deleteBook, setProgress); repo-wide scan found no other
   stacked-annotation artifacts.
2. `filePicker` threaded consistently AppShell -> Home/Library/Writing/
   Salon/GlobalSearch -> BookDetailPage/SalonDetailPage/WritingEditorPage
   -> every V14 call site; no `V14(store)` without picker remains in lib/.
   Safe const default kept for existing widget tests.
3. String placements corrected with exact copy preserved: linkedItems to
   Salon; exportSelected/selectForExport to Writing; colBook/famousWork
   to Catalog; initialPrefs to Onboarding; linkQuotes/linkWritings grouped
   with linkBooks in Salon. Facade updated accordingly.
4. BookFormPage cover selector throwaway `BookCover(...).colorIndex == i`
   simplified to `context.palette.softSurface`; identical rendered visual.
5. Verification: `flutter analyze` No issues found; `flutter test`
   175/175 passed including home_golden_test.dart. No pubspec/android/
   workflow changes; zero visual/feature/copy/schema/backup change.
