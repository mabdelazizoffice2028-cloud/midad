# Midad 1.2.1+4 — FIX-01…FIX-07 completion report

Date: 2026-12-24 (Asia/Riyadh). Source: `~/workspace/midad-app`.
App version: **1.2.1+4**. Data schema: **4** (`MidadStore.schemaVersion`).
Identity, Amiri font, colours, section order, and existing features were
not changed by the FIX-04 UI-wiring work described here.

## 1. Status summary

1. **FIX-01 — DONE (code and automated tests); NEEDS DEVICE TEST.**
   PDF and EPUB readers receive the book's saved bookmarks on open
   (`initialBookmarks`), creation/deletion/navigation stay synchronized
   with the book record, and opening a digital-book attachment goes
   through its book record so position and bookmarks restore together.
   Automated round-trip tests cover PDF and EPUB bookmark restore,
   navigation, deletion, and deletion surviving reopening
   (`test/reader_test.dart`, group "FIX-01 bookmark restore round-trip").
   The close-the-app-and-reopen-on-a-real-phone check remains a device
   test under FIX-07.
2. **FIX-02 — DONE.** `docs/data_architecture.md`,
   `docs/brd_v14_traceability.md`, `docs/brd_compliance.md`, and
   `docs/preservation_checklist.md` describe schema 4 as current, the
   schema 3 → 4 migration, and legacy checksum compatibility labelled
   as legacy. A regression test asserts the documents stay aligned.
3. **FIX-03 — PARTIAL.** `pubspec.yaml` is 1.2.1+4, `AppConfig.version`
   is 1.2.1, README and docs say 1.2.1+4/schema 4, and the CI workflow
   derives its release tag and notes from `pubspec.yaml` instead of a
   hardcoded stale version. The locally built APK metadata was verified
   as versionName 1.2.1 / versionCode 4 (see §3). What remains
   unverified in this pass is a completed GitHub Actions run with the
   fixed-signing secrets configured in the repository; that was not
   executed here, so this item is not claimed fully done.
4. **FIX-04 — DONE (code and automated tests); NEEDS DEVICE TEST.**
   Details in §2. The remaining device evidence is the real Android
   CreateDocument picker flow and memory behaviour on a lower-spec
   phone (FIX-07).
5. **FIX-05 — DONE (code, automated tests, host profile); NEEDS DEVICE
   TEST for on-device responsiveness.** Persistence writes are queued
   and coalesced with ordering preserved, save failures are surfaced
   (`saveFailed`/`lastSaveError`) instead of reported as success, and
   rapid-change tests prove no lost or reordered updates. Host profile
   measurements are in §4. No SQLite migration was undertaken: the
   measurements did not show the current architecture failing, and a
   disruptive migration without that evidence would risk user data.
6. **FIX-06 — DONE.** New backups declare
   `checksumAlgorithm: SHA-256` and carry a full SHA-256 checksum;
   pre-1.2.1 backups with the legacy 8-hex FNV-1a checksum (including
   schema-3- and schema-2-shaped payloads) still restore through the
   explicit legacy path, and an unknown checksum algorithm is refused.
   Attachment/package integrity uses per-file SHA-256 in the manifest,
   verified before a restore is committed. Automated tests cover the
   new format, both legacy shapes, and tamper/unknown-algorithm refusal.
7. **FIX-07 — NEEDS DEVICE TEST (not done).** No physical Android
   device was available in this environment, so none of the required
   device checks (PDF/EPUB reopening, SAF import/export pickers, cover
   and gallery flows, backup/restore interruption, writing autosave
   after process restart, app-lock/recent-apps privacy, TalkBack,
   large-file memory pressure, populated-library startup/search) is
   claimed as passed. The release APK below is the build to install for
   that verification.

## 2. FIX-04 UI wiring completed in this pass

The streaming export service already existed (`AssetService`
`exportAssetCopy` and the streaming ZIP writer in
`lib/data/assets/asset_service.dart`), but the two user-facing save
paths in `lib/features/v14/v14_hub.dart` still loaded the whole file
into memory with `FilePicker.saveFile(bytes: await file.readAsBytes())`:
generic (non-image/PDF/EPUB) attachment export, and ZIP package save.
Both now stream end to end:

1. **New Dart exporter** (`lib/data/assets/saf_export.dart`, exported
   from `lib/data/assets/assets.dart`): `SafExporter.saveFileStreaming`
   sends only the source path, suggested filename, and MIME type over
   the `midad/saf_export` method channel. File bytes never enter Dart
   memory. Results are distinct: `saved` (with the provider-reported
   display name and verified byte count), `cancelled`, or a
   `SafExportException` carrying the native error code and whether a
   partially written document may remain. There is deliberately no
   fallback to loading the file into memory if the native handler is
   missing; that fails honestly as `unavailable`.
2. **New Android implementation** (`MainActivity.kt`): validates the
   source exists and is readable before creating anything, refuses a
   second concurrent export (`busy`), opens
   `Intent.ACTION_CREATE_DOCUMENT` with `CATEGORY_OPENABLE`, the MIME
   type, and `EXTRA_TITLE`, then copies on a background thread through
   a fixed **64 KiB** buffer to `contentResolver.openOutputStream(uri,
   "wt")` (falling back to `"w"`). The copied byte count and the source
   length are verified after the copy. On any failure the partially
   written document is deleted best-effort via
   `DocumentsContract.deleteDocument`, and the error reports
   `partialMayRemain` honestly when that deletion fails. The source
   file is only read, never modified or deleted. No new permission is
   declared; SAF needs none.
3. **Generic attachment export** (`openAsset`): the managed copy's
   SHA-256 is first verified streaming (`verifyAsset`); a corrupt or
   missing copy is refused with an Arabic explanation instead of
   exporting damaged bytes. The file is then saved through SAF with
   its original name and detected MIME type. The existing messages are
   preserved: «أُلغي التصدير» on cancellation, «تم حفظ الملف: <name>»
   on success, and a distinct failure message (including the
   partial-copy warning when applicable) on failure.
4. **ZIP package save** (`exportPackage`, used by full backup and the
   library/writing package exports): the package is built by the
   existing streaming ZIP writer, then the finished ZIP is copied
   through SAF as `application/zip`. Cancellation («أُلغي حفظ
   الحزمة»), success («تم حفظ الحزمة: <name>»), partial-copy failure,
   and package-preparation failure are four distinct messages; the
   previously unhandled asynchronous failure path is now caught.
5. **Tests added** (`test/streaming_persistence_test.dart`, group
   "FIX-04 SAF streaming export UI wiring"): only path/name/MIME cross
   the channel (no bytes), picker cancellation is reported as
   cancelled rather than failure, copy failure stays a failure with
   `partialMayRemain` propagated, and a source guard asserts
   `v14_hub.dart` contains no `readAsBytes`/`FilePicker.saveFile` and
   that `MainActivity.kt` implements `ACTION_CREATE_DOCUMENT` on the
   `midad/saf_export` channel.
6. **Known remaining whole-file read, out of FIX-04 export scope:**
   package *restore* (`restorePackage`) still picks the ZIP with
   `withData: true` and decodes it in memory, and the EPUB parser
   reads an EPUB file into memory to parse it. Neither is an export
   path; both are recorded here so they are not mistaken for done.

## 3. Build and APK verification (measured)

1. `flutter analyze` — **No issues found.**
2. `flutter test` (full suite) — **123 tests passed, 0 failed.**
3. Release build — Gradle `assembleRelease` (the task
   `flutter build apk --release --target-platform android-arm64`
   invokes; run directly with a local Maven-mirror init script and
   IPv4-stack JVM options because this sandbox's Gradle daemon socket
   and direct HTTPS egress are broken — build inputs and signing are
   the project's own): **BUILD SUCCESSFUL in 3m 44s**, 231 actionable
   tasks. `compileReleaseKotlin` compiled the new SAF code; R8
   minification and resource shrinking ran as configured.
4. APK: `build/app/outputs/flutter-apk/app-release.apk`, copied to
   `~/workspace/your_files/apps/Midad.apk`.
   - Size: **29,495,005 bytes**.
   - SHA-256: `ffac0e778cd483265b45428881e9462c0b2db7313a239f4f7c776dca7a24985f`.
   - Package metadata (`aapt dump badging`): `com.mustafa.midad`,
     **versionName 1.2.1, versionCode 4**, minSdk 24, targetSdk 36,
     label «مداد». Permissions: `POST_NOTIFICATIONS` and
     `RECEIVE_BOOT_COMPLETED` only (plus the app's own
     `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`); no INTERNET.
   - Signing (`apksigner verify --print-certs`): signer certificate
     SHA-256 `ae27b94d82f68b25675b2e09ec914da9c12acf0ae9e70f101d2b02eb27175d5e`,
     identical to the previously delivered fixed-key APK, so this build
     installs over it. The keystore and `key.properties` were used in
     place and are not included in the CodePack.
   - Contents: 73 entries; `lib/arm64-v8a/` carries `libapp.so`,
     `libflutter.so`, `libdartjni.so`, `libpdfium.so`, and
     `libpdfrx_pdfium_gate.so` (the same layout as the previous APK).
   - Amiri present in the APK: `assets/flutter_assets/assets/fonts/
     Amiri-Regular.ttf` (431,116 bytes) and `Amiri-Bold.ttf`
     (413,480 bytes), with `FontManifest.json` and `AssetManifest.bin`
     packaged. Font file SHA-256 values are recorded in the CodePack.

## 4. Profile measurements (host, from the automated profile tests)

Dataset: 3,000 books, 10,000 reading sessions, 5,000 quotes, 2,000
writing entries (mocked preferences channel, 2 ms write delay).

1. Pretty backup export (`exportJson`): **1,133 ms**, 10,089,662 chars.
2. Compact persistence save (`saveNow`): **983 ms**, 1 write,
   7,398,310 chars.
3. 200 rapid changes: **971 ms**, coalesced into **1 write** of the
   latest state (no lost updates).
4. 32 MiB attachment ZIP export (streaming): **875 ms**, ZIP
   33,555,082 bytes.
5. 32 MiB attachment copy export (streaming, SHA-256 verified):
   **680 ms**, byte-identical to the source.

These are host measurements, not device measurements; FIX-07 device
profiling remains open.

## 5. Files changed in this pass

1. `lib/data/assets/saf_export.dart` — new SAF streaming exporter.
2. `lib/data/assets/assets.dart` — export the new file.
3. `lib/features/v14/v14_hub.dart` — generic attachment export and ZIP
   package save wired to SAF streaming with honest
   cancelled/failed/saved messages; no other behaviour changed.
4. `android/app/src/main/kotlin/com/mustafa/midad/MainActivity.kt` —
   `midad/saf_export` channel, CreateDocument picker, 64 KiB
   background copy, byte-count verification, partial-document cleanup.
5. `test/streaming_persistence_test.dart` — FIX-04 SAF wiring tests.
6. `docs/fix_report_v121.md` — this report (documentation only; it is
   not part of the APK, and no code changed after the APK was built).

## 6. Limitations that still require a physical device

1. The SAF CreateDocument picker, provider display-name reporting, and
   partial-document deletion behaviour vary by Android version and
   document provider; verify save, cancel, rename-in-picker, and a
   forced failure (for example a full destination) on the target phone.
2. Large attachment/package export memory use on a lower-spec device.
3. All FIX-07 checks listed in §1 item 7, including install/launch of
   this exact APK over the previous fixed-key build with existing data.
4. CI release publication with the fixed-signing secrets (FIX-03
   remainder) still needs one verified workflow run.
