# Midad review implementation report — 1.3.0+5

Source: `Markdown-804f8a35.md`, implemented in section 7 order.
Identity, Amiri, base colors, four-section order, package
`com.mustafa.midad`, signing key and existing data were preserved.
Database schema remains 4; backup format remains `midad-backup` v2.

## Implemented

1. 2-1: CI/local release target `android-arm,android-arm64`; Gradle ABI
   filters only `armeabi-v7a`/`arm64-v8a`; CI verifies Flutter/app native
   libraries for both and rejects x86 libraries.
2. 2-2: PIN lock is an overlay above the whole Navigator, excludes covered
   content from touch/semantics, consumes system back, preserves drafts.
3. 2-3: read failure is distinct from first launch; no seed/save, retry UI.
4. 2-4: checksum verified on load; corrupt documents rotate (newest 3
   distinct), can be exported from Settings, and are not overwritten until
   valid restore or explicit fresh start.
5. 2-5: backup/restore clipboard path removed; streamed file + SAF export,
   path-based streamed decode/import, preview/safety/rollback retained.
6. 3-1: editor keystrokes debounce into a separate draft file and coalesced
   canonical save instead of rewriting the whole library per character.
7. 3-2/3-3: reading-session clock counts screen-off/background time, excludes
   manual pauses, persists across process kill, and back asks to save.
8. 3-4: Android automatic backup/device transfer disabled and disclosed.
9. 3-5: persistent escalating PIN delay, 6-digit minimum for new/changed
   PINs (old shorter PIN still works), explicit no-recovery explanation.
   Fingerprint was not implemented: no dependency/device test available.
10. 3-6/3-7/3-8: notification permission returns the real result; quote
    reminders prepare 14 days; only the fired reminder is rescheduled;
    `MY_PACKAGE_REPLACED` reschedules after update.
11. 3-9: full-package restore streams ZIP entries from path to staged files
    and hashes while extracting; manifest alone remains in memory.
12. Smaller: release build fails without signing properties (no debug
    fallback); adaptive/themed launcher icon; Midad notification icon;
    version-history autosaves merge within 5 minutes.
13. Visual section 6: AppMotion/reduced-motion actually wired, calm page and
    section transitions, splash identity colors, clearer home hierarchy,
    library ownership/status filters/chips, reader/writing focus modes,
    live word count, onboarding/empty-state polish, Amiri textTheme scaling.
    Before/after home screenshots are in
    `~/workspace/your_files/midad-before-after/`.

## Verification

- `flutter analyze`: no issues.
- `flutter test`: 167/167 passed.
- New targeted tests: `review_fixes_test.dart`,
  `report_items_3_test.dart`, `visual_motion_test.dart`,
  `home_golden_test.dart`.
- APK build was attempted locally for arm+arm64 but Gradle daemon dispatch
  failed repeatedly in this environment (`Could not dispatch a message to
  the daemon`, broken pipe) before packaging; therefore no new APK is
  claimed from this run. CI contains the ABI verification step.

## Device-only limits

Not proven on a real phone: 32-bit launch/PDF native library, SAF picker,
adaptive/notification icon appearance, Android lifecycle lock behavior,
notification permission/alarm delivery, TalkBack, large-library response,
and process-kill during IME composition. Encrypted backup text and JSON
restore document still occupy memory as one document after streamed decode;
clipboard exposure and full ZIP loading were removed.
