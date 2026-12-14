# Settings Pages in the Themes Look Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the 17 other settings pages the Themes look: icon squares on options, indented sub-options, Themes-style headings, symbols in buttons.

**Architecture:** Three shared views in `TisaSettings.swift` (`SettingsLabel`, `SettingsSubLabel`, `SettingsHeading`) plus a `SettingsTint` colour set; each page's form rows and section headers switch to them. Labels hold `Text` built from `LocalizedStringKey` so translations keep working.

**Tech Stack:** SwiftUI forms (macOS 15), Defaults, KeyboardShortcuts (`Recorder(for:label:)`), LaunchAtLogin (`Toggle(label:)`).

**Spec:** `docs/superpowers/specs/2026-12-09-settings-pages-look-design.md`

## Global Constraints

- No setting removed, renamed or changed in behaviour; every `.disabled`, `.onChange` and `if` stays.
- Titles stay `LocalizedStringKey` literals (string catalog, 15 languages); dynamic names (tabs, calendars) are verbatim.
- Icon squares 22 pt in forms; tints only from `SettingsTint`.
- No commits unless the owner asks; never add Claude attribution.

## Review Focus

1. A translated language (e.g. German): titles still translate after moving into `SettingsLabel`.
2. Disabled rows (e.g. Include images with history off) still look disabled, icon included.
3. Rows with a two-line label (title + detail) keep the detail grey and wrapping.
4. HUDs page without Accessibility access: the Request Accessibility block still shows.
5. Narrow window (820 pt): long titles with an icon don't squeeze the controls.

All are layout or runtime conditions with no test seam outside the app; Task 5 checks them on screen (1 by reading the catalog keys).

---

### Task 1: Shared building blocks

**Files:** Modify `TisaDynamicIsland/features/Settings/TisaSettings.swift`, `TisaDynamicIsland/features/Themes/ThemesSettings.swift`

**Interfaces — Produces:**
- `enum SettingsTint { static let blue, sky, teal, green, gold, orange, rose, violet, grey: [Color] }`
- `SettingsLabel(_ title: LocalizedStringKey, _ symbol: String, _ tint: [Color], detail: LocalizedStringKey? = nil, badge: LocalizedStringKey? = nil)` and a `@_disfavoredOverload` `StringProtocol` init for verbatim names.
- `SettingsSubLabel(_ title: LocalizedStringKey, _ symbol: String, detail: LocalizedStringKey? = nil)` — indented 30 pt, grey 12 pt symbol.
- `SettingsHeading(_ title: LocalizedStringKey, _ symbol: String, badge: LocalizedStringKey? = nil)` — 10 pt semibold, `.textCase(.uppercase)`, tracking 0.8, secondary.
- Themes' `heading` uses `SettingsHeading`; its row tints use `SettingsTint` where they match.

- [ ] Build Debug → `** BUILD SUCCEEDED **`

### Task 2: Notch pages — General, Appearance (with TisaGlassSection, RealAudioVisualizerSection), Home & Tabs, HUDs
### Task 3: Feature pages — Music, Calendar, Khmer Calendar, Shelf
### Task 4: Feature pages — Clipboard, Downloads, Photo Booth, Fans, AI Usage, Battery
### Task 5: More pages — Shortcuts, Advanced, About (with the updater views)

Each of Tasks 2–5: swap row labels to `SettingsLabel` / `SettingsSubLabel`, headers to `SettingsHeading`, buttons to `Label(…, systemImage:)`; build Debug → `** BUILD SUCCEEDED **`.

### Task 6: Check on screen and install

- [ ] `Scripts/test-readability.sh`, `Scripts/test-decorations.sh` pass.
- [ ] Install Release; screenshot every page at 900 pt and the densest at 820 pt; check each Review Focus line.
