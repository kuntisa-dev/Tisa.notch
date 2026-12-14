# Notch letters and icons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move every letter and icon in the notch onto one Rounded style kit, with a "Text on glass" setting (Frosted, Strong letters, Dark pills), readable on all 12 themes.

**Architecture:** Pure contrast maths (`Readability.swift`, no SwiftUI) is unit-tested by a swiftc script. A SwiftUI kit (`NotchType.swift`) defines text roles, greys, icon sizes and the readable theme colour; the existing `Ink` and `HomeCardModifier` switch their glass treatment on the new `textOnGlass` setting. Screens then move onto the kit one group at a time. A render harness measures contrast for every mode × theme before the app is shipped.

**Tech Stack:** Swift 5 mode, SwiftUI, macOS 15+, Defaults, swiftc test scripts (like `Scripts/test-decorations.sh`).

**Spec:** `docs/superpowers/specs/2026-12-09-notch-type-and-icons-design.md`

## Global Constraints

- Roles: display 30 bold · title 15 bold · headline 12.5 semibold · body 12.5 medium · label 11 bold · caption 11 medium; ±1 pt only where a screen needs it to fit; all SF Pro Rounded; changing digits monospaced.
- Nothing to be read below 11 pt, except the month grid's lunar day (may shrink to 10 pt).
- Three text greys (start: white 100 % / 80 % / 64 %), opaque; nothing fainter.
- WCAG AA: 4.5:1 normal text, 3:1 large (≥ 18 pt, or ≥ 14 pt bold), per mode × theme, over a worst-case bright picture.
- Must fit the Standard (640 × 190) and Large (720 × 220) notch; nothing under the camera.
- No new per-frame main-thread work (Frosted uses a system blur, not a SwiftUI re-render).
- Out of scope: Settings window, Fan Studio, onboarding, menus, decoration looks.
- No commits unless the owner asks (the repo's work is uncommitted on main by choice).

## Review Focus

- A theme whose accent is dark (Galaxy violet) or white (Bianconeri): labels must lift to pass, selected tab keeps readable icon. → Task 1 tests `liftsDarkAccent`, `keepsWhiteAccent`.
- "My Picture" with Automatic glass is not see-through: the Text-on-glass row hides and no pills appear. → Task 2 test `seeThroughOnlyWithGlass`.
- Standard notch with a long feature name ("Photo Booth", "Downloads") beside a wide camera: the name hides instead of overlapping. → Task 5 fit rule `featureNameFits`.
- Khmer text (lunar line, holidays) under the rounded design keeps size and colour rules. → Task 8 check in the harness sample strings.
- Changing Text on glass while the notch is open updates everything at once. → Task 2: `textOnGlass` joins ContentView's redraw id.

---

### Task 1: Contrast maths

**Files:** Create `TisaDynamicIsland/features/Themes/Readability.swift`, `Scripts/tests/ReadabilityTests.swift`, `Scripts/test-readability.sh`.

**Produces:** `struct RGB { r, g, b: Double }`; `Readability.luminance(_ c: RGB) -> Double` (WCAG relative luminance); `Readability.contrast(_ a: RGB, _ b: RGB) -> Double`; `Readability.lifted(_ c: RGB, over surface: RGB, target: Double) -> RGB` (mixes toward white in 1 % steps until `contrast >= target`, returns white if never); `Readability.composite(_ top: RGB, alpha: Double, over: RGB) -> RGB`.

- [ ] Tests: `contrast(white, black) == 21`; `contrast(x, x) == 1`; `liftsDarkAccent` (Galaxy 0.56/0.44/1.0 over RGB(0.12) lifts to ≥ 4.5); `keepsWhiteAccent` (Bianconeri white unchanged); `lifted` never darkens.
- [ ] Run `Scripts/test-readability.sh` → FAIL (missing), implement, → `All readability tests passed`.

### Task 2: Kit, setting and Ink rework

**Files:** Create `TisaDynamicIsland/features/Themes/NotchType.swift`. Modify `features/Home/HomeInk.swift`, `features/Themes/NotchTheme.swift` (key + `fontDesign`), `ContentView.swift:142` (id + rounded always), `features/Home/TisaHomeView.swift` (`HomeStyle` greys, `HomeLabel`, `HomePillButtonStyle`).

**Produces:**
- `enum NotchTextRole { display, title, headline, body, label, caption }`; `extension Font { static func notch(_ role: NotchTextRole) -> Font; static func notchNumber(_ size: CGFloat, weight: Font.Weight = .bold) -> Font }` (rounded, monospaced digits for numbers).
- `enum NotchInk { static let primary, secondary, tertiary: Color; static var label: Color }` (label = readable theme colour via `Readability.lifted`).
- `enum NotchIcon { static let tab: CGFloat = 13, header: CGFloat = 12, row: CGFloat = 10.5 }`.
- `enum TextOnGlass: String, CaseIterable, Defaults.Serializable { case frosted, strongLetters, darkPills }`, key `textOnGlass` default `.frosted`, `title`, `detail`.
- `Ink.glassMode: TextOnGlass?` (nil unless `theme.effectiveGlass != nil`, darkest variant when Reduce Transparency); `Ink.active` = `.darkPills`; `Ink.rowFill` dark for strong + pills; `Ink.colorIcons` for any see-through glass.
- `HomeStyle.secondary/tertiary` = `NotchInk.secondary/tertiary`; `HomeLabel` = normal case, `.notch(.label)`, `NotchInk.label`.

- [ ] Test `seeThroughOnlyWithGlass` added to the readability script (pure function `TextOnGlass.applies(glassIsSeeThrough:)`).
- [ ] Build (`xcodebuild … Debug`) → BUILD SUCCEEDED.

### Task 3: Surfaces and the Settings row

**Files:** Modify `features/Home/TisaHomeView.swift` (`HomeCardModifier.clear`), `features/Themes/TisaGlass.swift` (frosted backing view), `components/Tabs/TabSelectionView.swift`, `features/Themes/ThemesSettings.swift` (row under Card glass).

**Produces:** `struct FrostedBacking: NSViewRepresentable` (NSVisualEffectView, `.withinWindow`, `.hudWindow`, `.active`) + `GlassSpec` constants (`frostedTint`, `strongTint`, `strongShadow`, `pillOpacity`) shared with the harness.

- [ ] Cards, tab bar, round buttons follow the mode; Settings row shown only when see-through; build succeeds.

### Task 4: Readability check (acceptance gate)

**Files:** Create `Scripts/readability/ReadabilityCheck.swift`, `Scripts/check-readability.sh` (compiles `Readability.swift` + `GlassSpec` + harness).

- [ ] For each mode × 12 theme accents × {worst-case bright picture, mid picture}, render role samples (title, body, caption, tertiary, label, tab icon) tiled across a card; per sample, background = ring of pixels around the glyph mask in the full render; contrast vs role colour must meet the target.
- [ ] Tune `GlassSpec` and greys until `All 3 modes x 12 themes pass`.

### Task 5: Header

**Files:** `features/Tabs/NotchTabs.swift` (solid icon set), `components/Tabs/TabButton.swift`, `components/Notch/TisaHeader.swift` (feature name), `features/Themes/TisaGlass.swift` (`GlassCircleButton` icon size/weight).

- [ ] Feature name: `title` role, left of the round buttons, right of the camera; `featureNameFits(available:nameWidth:)` hides it when it doesn't fit; Home shows "Home".

### Task 6: Home

**Files:** `features/Home/TisaHomeView.swift`, `HomeWidgets.swift`, `HomeCompactWidgets.swift`, `HomePortraitWidgets.swift`, `TabPages.swift`.

- [ ] Every `.font(.system(size:…))` → a role (or `notchNumber` for hero numbers); `.secondary`/`.gray` → `NotchInk`; icons solid. Build.

### Task 7: Tabs

**Files:** `features/AIUsage/AIUsageNotch.swift`, `features/Fans/Views/FansView.swift` (+ `SensorsView.swift` if shown in the notch), `features/Downloads/*`, `features/Clipboard/ClipboardHistoryView.swift`, `components/Shelf/Views/*`, `features/PhotoBooth/PhotoBoothView.swift` (+ Khmer stamp booth if in the notch), `features/Tabs/TabEditView.swift`.

- [ ] Same migration rules. Build.

### Task 8: Calendar

**Files:** `features/KhmerCalendar/Views/*`, `Routines/RoutineEditor.swift`, `RoutinePopout.swift`, `RoutineRow.swift`.

- [ ] Same rules; month grid lunar day min 10 pt via `minimumScaleFactor`. Build.

### Task 9: Closed notch

**Files:** `components/Live activities/*`, `features/Downloads/DownloadLiveActivity.swift`, music live activity in `ContentView.swift`.

- [ ] Same rules at closed-notch sizes; rounded applies closed too. Build.

### Task 10: Ship check

- [ ] `Scripts/test-readability.sh` and `Scripts/check-readability.sh` pass; Release install via the Install command; owner checks Standard + Large notch, each tab, each Text-on-glass choice; a short profile confirms no new main-thread per-frame cost.
