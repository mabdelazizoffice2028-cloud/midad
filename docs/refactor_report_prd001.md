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
