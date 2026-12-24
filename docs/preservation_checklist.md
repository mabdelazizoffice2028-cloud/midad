# Existing Feature Preservation Checklist (BRD §25.1)

Rule: do not remove an existing feature merely because the BRD does not
describe it. Status after BRD v1.4 implementation (v1.3.0):

- [x] 100 Ahl al-Sunnah books catalogue (era/field/level filters, search,
      add-to-wishlist duplicate-safe) — inside Library > catalogues.
- [x] World literature authors catalogue (era/country filters, author of
      the day, add-to-wishlist) — inside Library > catalogues.
- [x] Reading log + journey (sessions, timer, streak, goals, last-7-days,
      monthly/yearly stats) — Library > reading log; desk stats use the
      same authoritative records.
- [x] Quotes (search, favorites, copy, book link, page, note) — Library >
      quotes + desk quote of the day + book detail.
- [x] Pinned writing seed «نافذة من الكلمات», pin/unpin, word count.
- [x] Sparks — migrated to Quick Ideas with originals preserved;
      convert/link keeps the idea.
- [x] Salon drafts local-only, no auto-publish — now book/topic/review
      sessions with ID links.
- [x] Backup integrity checksum (SHA-256 since 1.3.0; legacy FNV-1a
      backups still restore), restore preview, corrupt-data side copy,
      save-failure banner, CSV/Markdown export.
- [x] Arabic-smart search normalization (hamza/diacritics/digits).
- [x] Owner name central in `lib/core/config/app_config.dart`.
- [x] Strict separation: colors/texts/design/logic in separate layers.
- [x] No INTERNET permission; offline-first; privacy by default.
- [x] Signing: release uses `android/key.properties` if present, else
      debug signing (unchanged); no keystore committed.
- Changed by BRD instruction: Noto font -> Amiri only; sepia removed
  (migrates to light); navigation -> exactly four destinations
  (reading/quotes/catalogues/settings/search are header/section entries,
  not bottom destinations); book status split into ownership + reading.
- BRD v1.4 explicitly adds in-app PDF/EPUB readers, managed attachments,
  covers/gallery/storage/export packages; identity, Amiri, palettes, RTL
  and four destinations remain preserved.
- Still out of scope: interactive multi-user salon, cloud sync, accounts,
  public publishing, AI, OCR, TTS, gamification and telemetry.
