# Midad Design Tokens Reference (BRD §2.8, §25.1)

Token files: `lib/core/theme/{app_colors,app_theme,app_typography,app_spacing,app_radius,app_elevation,app_motion,app_component_themes}.dart`.
Immutable values only; the active palette is a `ThemeExtension<AppPalette>`
(`context.palette`). No global mutable color state. Sepia removed; a stored
`sepia` preference migrates to light.

## Light palette (exact BRD §2.3)
Warm Ivory `#F7F5EF` background · Calm Blue `#7896B5` primary/active ·
Deep Slate Blue `#344B65` headings · Soft Beige `#E9E3D8` secondary surface ·
Pale Blue `#DCE5ED` soft surface · Warm Charcoal `#4A4A48` body text.
Documented contrast adjustment (§2.5): primary-button label is deep slate
`#1E2E40` on Calm Blue (white would be ~3.1:1, below AA for normal text).

## Dark palette (exact BRD §2.4)
Dark Blue Gray `#202B36` background · Deep Blue Gray `#2B3948` elevated ·
Light Ivory `#F1EEE7` text · Muted Blue Gray `#B5C0CB` secondary ·
Light Calm Blue `#9BB6D2` accent.

## Typography
Amiri only (Regular+Bold bundled, `assets/fonts/OFL.txt`, SIL OFL 1.1).
Scale 32/26/22/18/16/14/12. Reading/writing default 18, range 16–28,
independent general/reading/writing sizes. Line height 1.5–1.7 interface,
1.85 reading/writing. Android text scaling respected (never overridden).

## Components
Buttons 52/44/36 dp, icon targets 48 dp, semantics labels. Seven card
families in `lib/core/widgets/cards/`; inputs, chips (category/status/tag/
filter distinct), overlays (dialogs/sheets), states (loading skeleton/
empty/error/success), headers (26/22/18). Developer Component Showcase:
Settings > About Midad (tap or long-press), both themes.
Motion: one language in `app_motion.dart` — RTL-aware fade+slide page
transitions (installed via ThemeData for every route), staggered
`FadeSlideIn` section entrances, animated progress bars, cross-fading
shell destinations and quote browsing. The in-app Reduced Motion
preference is folded into `MediaQuery.disableAnimations` at the app
root, so it and the system setting both make every animation instant.
Launch screen colours match the palette (Warm Ivory / Dark Blue Gray),
in the Android launch drawables and the Flutter splash alike.
Sound: subtle tick on navigation/buttons only (SystemSound), toggle in
Settings; never during reading/writing/scrolling. Haptics toggle.
