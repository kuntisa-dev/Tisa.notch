# Khmer New Year decorations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Khmer New Year as a third decoration season (Cozy / Festive / Full) with the children playing Chol Chhoung, reusing the shared season code.

**Architecture:** Generalise the two-season switch into a `SeasonModes` value holding all three modes, give `VisitPlan` a configurable stay, then add Khmer New Year files that mirror Halloween piece for piece: rules in `KhmerNewYearLogic.swift` (tested), sprites, lights/petals/village, the card layer, kite and goodbye, wired into the same five places.

**Tech Stack:** Swift 6, SwiftUI (macOS 15), Defaults package.

**Spec:** `docs/superpowers/specs/2026-12-08-khmer-new-year-decorations-design.md`; prototype `docs/superpowers/specs/2026-12-08-khmer-new-year-notch-lab.html` (sprite strings and numbers in its `<script>`).

## Global Constraints

- Don't commit; never add Claude attribution. New files in `TisaDynamicIsland/features/Themes/`.
- Christmas and Halloween behave exactly as before; their tests keep passing.
- Automatic: 12–17 April (Gregorian). Defaults: `khmerNewYearMode` `.automatic`, `khmerNewYearLevel` `.full`, `khmerNewYearLightColors` `.festival`.
- Only one season shows. On for any season sets every other On to Automatic. Tie (several On): Christmas, then Halloween, then Khmer New Year.
- Copy: "Khmer New Year decorations", "How festive", "Light colours", "Festival" / "Gold" / "Lotus", notes "Festival lights and falling rumdul flowers." / "Adds flags on the cards, a pagoda with sand stupas, a krama bow on the tab and flags under the closed notch." / "Adds the children playing Chol Chhoung, a Khmer kite, a sugar palm, the village along the bottom and a goodbye as the notch closes." Theme menu: "Khmer New Year Decorations". Bubbles: "សួស្តីឆ្នាំថ្មី!", "ជយោ!".
- Sprites 1.25 pt per pixel (kite 1 pt), snapped. Same battery rules as the other seasons.

## Review Focus

1. **Three-way switching:** any season set On leaves exactly one showing; Settings says which On hides a section. Pinned by `threeSeasons` (Task 1).
2. **Khmer Automatic dates** on a Persian-calendar Mac: 12 and 17 April show, 11 and 18 April don't. Pinned by `khmerSeason` (Task 2).
3. **Christmas and Halloween unchanged** by the `VisitPlan` stay change: their suites pass (Task 1).
4. **Two children fit:** the pair's stop leaves both children clear of the palm and the span's end. Pinned by `childrenVisit` (Task 2).
5. **Khmer text in bubbles** isn't clipped: bubble height follows the text's height (manual check, Task 6).

---

### Task 1: Three seasons and a longer stay

**Files:** Modify `SeasonalLogic.swift`, `Scripts/tests/DecorationTestsMain.swift`, and every caller of `ActiveSeason` (`ContentView.swift`, `TisaGlass.swift`, `TabButton.swift`, `SeasonalCardsOverlay.swift`, `ThemesSettings.swift`).

**Produces:** `Season.khmerNewYear`; `struct SeasonModes { christmas, halloween, khmerNewYear; subscript(Season); current(on:) -> Season?; hider(of:) -> Season?; setting(_:to:) -> SeasonModes }` (replaces `ActiveSeason`); in SwiftUI `SeasonModes.stored` / `store()`. `VisitPlan(... stay: TimeInterval = 3.0)` with `duration = 2 * walk + stay`, greeting until `walk + stay`; `VisitPlan.lift(atCentre:)` public.

- [ ] Step 1: Port `seasonsNeverOverlap` to `SeasonModes` and add `threeSeasons`: Khmer On in December → `.khmerNewYear`; all On → `.christmas`; Halloween and Khmer On → `.halloween`; auto/auto/auto on 14 Apr → `.khmerNewYear`; `setting(.khmerNewYear, to: .on)` from all On → christmas and halloween `.automatic`; `hider(of: .christmas)` with Khmer On → `.khmerNewYear`. Add `stayIsConfigurable`: `stay: 5.4` makes `duration == 2 * walk + 5.4` and greeting at `walk + 5.0`.
- [ ] Step 2: Run `Scripts/test-decorations.sh`. Expected: compile failure.
- [ ] Step 3: Implement; update callers. Step 4: tests pass both runs; Debug build passes.

### Task 2: Khmer New Year rules

**Files:** Create `KhmerNewYearLogic.swift`, `Scripts/tests/KhmerNewYearLogicTests.swift`; add both to the test script.

**Produces:** `KhmerNewYearLevel`, `KhmerNewYearPiece` (lights, closedLights, petals; flags, pagoda, tabBow, hangingFlags; childrenVisit, kite, palm, village, goodbye), `.shows(_:in:)`; `VisitPlan.children(tiles:gridWidth:placement:anchorWidth:kidWidth:)` (speed 30, hops, step 0.16, stay 5.4, sprite width `2 * kidWidth + 24`); `ChholChhoung.toss(at since:) -> (fromGirl: Bool, progress: Double)?` for 0.8 ≤ since < 3.6, `ChholChhoung.height(progress:)` = 16 sin(πu), `ChholChhoung.armsUp(girl:at:)`; `ChildrenVisit.greetingStart` 3.6; `SkyFlight.kite` = (17, 50, 30, 6); `FallingPetals.layout` (26); `VillageSkyline.layout`; `Bunting.flags(along:)`; `KhmerNewYearLightColors.rgba`.

- [ ] Step 1: Tests `khmerSeason`, `khmerLevels`, `childrenVisit` (pair stop right of the pagoda, both children inside the span and clear of the palm; stay 5.4), `chholChhoung` (girl throws first, four throws, arms up at the right ends, nil after 3.6), `kitePath` (x = −67 at 0), `petalsVillageFlags`, `khmerLightColours`.
- [ ] Step 2: fail. Step 3: implement. Step 4: pass.

### Task 3: Settings and keys

`KhmerNewYearDecorations.swift` (keys, Serializable); `ThemesSettings.swift` section and Theme menu item, all through `SeasonModes.setting`. Debug build.

### Task 4: Notch pieces

`KhmerNewYearSprites.swift` (children, pagoda, stupa, palm, kite, bow, palette, `KhmerTabBow`); in `KhmerNewYearDecorations.swift`: `KhmerNewYearLights(drape → hanging flags)`, `KhmerPetals`, `KhmerVillage`. Wire into `ContentView`, `TisaGlass`, `TabButton`. Debug build.

### Task 5: The card layer

`KhmerNewYearHomeLayer.swift`: flags growing in, pagoda with shimmering gold and glow, stupas (slots −8, +23, −15, +30, −22 pt with maroon, purple, green, sky, gold flags), palm swaying every 1.4 s, children's visit with chhoung, clicks. `PixelArt.drawSpeechBubble(_:above:opacity:within:)`; bubble height follows the text. Hooked through `SeasonalCardsOverlay`. Debug build.

### Task 6: Kite and goodbye, ship

`KhmerNewYearKite.swift`, `KhmerNewYearGoodbye.swift`; wire into `TisaGlass` and `ContentView`'s farewell. Tests, release build, relaunch; update `CUSTOM_FEATURES.md`.
