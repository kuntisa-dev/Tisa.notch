# Settings › Themes: Groups and Icons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sort Settings › Themes into labelled theme rows and four headed option boxes, with a coloured icon or pixel-art logo on every main row.

**Architecture:** The sidebar's gradient icon square becomes a shared modifier so rows can use it. `NotchTheme` gains a `Family` (Classic, Drawn art, Your picture). `ThemesSettings` is laid out as gallery sections plus four boxes built from small row helpers. The holiday logos draw existing sprites with the existing `GraphicsContext.draw(_:at:pixel:…)`.

**Tech Stack:** SwiftUI (macOS 15), Defaults.

**Spec:** `docs/superpowers/specs/2026-12-09-themes-settings-groups-design.md`

## Global Constraints

- No setting is removed, renamed or changes behaviour; each row's show/hide condition stays as it is today.
- Holidays stay on the Themes page; theme cards are unchanged.
- Main rows: coloured icon square in the sidebar's style. Sub-options: indented, small grey symbol.
- Holiday logos: Christmas tree, pumpkin, kite (existing sprites).
- No commits unless the owner asks; never add Claude attribution.

## Review Focus

1. Classic theme: Card glass and Text on glass are hidden, so Glass & text holds only Glowing tiles — no stray divider above or below it.
2. Picture theme with no picture chosen yet: the Picture box still shows its buttons; Blur only on My Picture.
3. A season set to Off hides its sub-rows with no double divider left behind.
4. Narrow window (820 pt minimum): segmented pickers and the picture buttons still fit beside their titles once the icon takes 36 pt.
5. Pixel logos stay crisp on a 2× display (pixel sizes that snap to whole device pixels: 1 or 1.5 pt).

These are layout conditions with no unit-test seam here (the settings views need the app's modules). Task 2 checks each one on screen.

---

### Task 1: Groups, icons and logos

**Files:**
- Modify: `TisaDynamicIsland/features/Settings/TisaSettings.swift` (SettingsIcon)
- Modify: `TisaDynamicIsland/features/Themes/NotchTheme.swift` (Family)
- Modify: `TisaDynamicIsland/features/Themes/ThemesSettings.swift` (layout, ThemeMenu)

**Interfaces:**
- Produces: `extension View { func settingsTile(_ colors: [Color], size: CGFloat) -> some View }`; `SettingsIcon(symbol: String, colors: [Color], size: CGFloat = 22)` beside the existing `SettingsIcon(page:size:)`.
- Produces: `NotchTheme.Family: CaseIterable` (`classic`, `drawn`, `picture`) with `title`, `symbol`, `themes: [NotchTheme]`; `NotchTheme.family` as an exhaustive switch (`.picture` exactly when `usesPicture`).

- [ ] **Step 1:** Move SettingsIcon's gradient square into `settingsTile`; add the symbol initialiser. Existing callers keep `SettingsIcon(page:size:)`.
- [ ] **Step 2:** Add `Family` to NotchTheme: titles "Classic", "Drawn art", "Your picture".
- [ ] **Step 3:** In ThemesSettings: gallery as one headed grid per family; options as boxes Colour, Glass & text, Picture (when `current.usesPicture`), Holidays, each with a heading in the Overview's style plus a symbol; main rows with a 24 pt icon square; sub-rows indented with a grey symbol; dividers inset past the icon; holiday rows with a `PixelLogo` (tree at 1 pt, pumpkin at 1.5 pt, kite at 1 pt) on a dark season-tinted square.
- [ ] **Step 4:** ThemeMenu: one `Section` per family.
- [ ] **Step 5:** Build Debug.

Run: `xcodebuild -project TisaDynamicIsland.xcodeproj -scheme TisaDynamicIsland -configuration Debug build 2>&1 | tail -3`
Expected: `** BUILD SUCCEEDED **`

### Task 2: Check it on screen and install

- [ ] **Step 1:** Run the existing suites: `Scripts/test-readability.sh` and `Scripts/test-decorations.sh`. Expected: both pass.
- [ ] **Step 2:** Build and install Release as before; open Settings › Themes and screenshot it with Classic, a drawn theme and a picture theme. Check each Review Focus line.
