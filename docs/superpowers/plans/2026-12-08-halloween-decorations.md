# Halloween decorations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add cute pixel Halloween decorations (Cozy / Spooky / Full) beside Christmas, sharing Christmas's placement, visit, flight, scene and pixel-art code under season-neutral names.

**Architecture:** First pull the season-neutral parts of the Christmas code out (pure rules into `SeasonalLogic.swift`, SwiftUI helpers into `PixelArt.swift`, the shared scene into `DecorationScene.swift`, the card overlays into `SeasonalCardsOverlay.swift`), keeping Christmas's behaviour and tests unchanged. Then add Halloween as its own files that mirror Christmas piece for piece, wired into the same five places: notch backdrop (leaves, witch), notch overlay (lights, drape, fog), behind the closed notch (spider), the tab hat, and the card overlay on every tab (webs, pumpkin, candy, cat, ghost).

**Tech Stack:** Swift 6, SwiftUI (macOS 15), Defaults package. No new dependencies.

**Spec:** `docs/superpowers/specs/2026-12-08-halloween-decorations-design.md`. Visual reference with every sprite grid, colour and timing: `docs/superpowers/specs/2026-12-08-halloween-notch-lab.html` (the `<script>` holds the sprite strings and numbers). Christmas spec for shared rules: `docs/superpowers/specs/2026-12-08-christmas-festive-levels-design.md`.

## Global Constraints

- Don't commit. All work stays uncommitted on `main` until the owner asks; never add Claude attribution.
- New files in `TisaDynamicIsland/features/Themes/` (synchronized folder, no `project.pbxproj` edits).
- Christmas behaves exactly as before: every existing Christmas test keeps passing (renamed types only).
- Halloween Automatic: 24 October through 1 November (Gregorian, whatever calendar the Mac uses).
- Levels: Cozy = lights, closed-notch lights, leaves. Spooky adds cobwebs, pumpkin with candy, tab hat, web drape. Full adds ghost visit, witch, cat, fog, spider drop.
- Defaults: `halloweenMode` `.automatic`, `halloweenLevel` `.full`, `halloweenLightColors` `.pumpkin`. Christmas keys keep their names and stored values.
- Never both seasons: setting one season On sets the other back to Automatic if it was On; an On season hides the other's Automatic. If both are On anyway, Christmas wins.
- Settings copy: "Halloween decorations", "How spooky", "Light colours"; light names "Pumpkin" / "Party" / "Candle"; level titles "Cozy" / "Spooky" / "Full"; notes "Pumpkin lights and falling leaves." / "Adds cobwebs on the tiles, a jack-o’-lantern with candy, a witch hat on the tab and a web under the closed notch." / "Adds the ghost’s visits, the witch and her bats, a black cat, fog and a spider that says Boo as the notch closes." Theme menu item: "Halloween Decorations".
- Sprite pixel 1.25 pt (ghost, pumpkin, candy, cat, hat, spider); 1 pt for the witch and bats. Snapped to whole device pixels.
- Battery: same as Christmas. Pieces move only while the notch is open, except the 3.2 s spider drop; closed bulbs step every 1.5 s; the drape never moves; Reduce Motion or Low Power Mode draws still and starts no visit, flight or drop.
- Where: webs, pumpkin, candy, cat and ghost on every tab's outer cards (as Christmas now does), hidden during Edit Home and Edit Tabs.

## Review Focus

1. **Season switching:** Christmas On while Halloween is On (or the reverse) leaves exactly one season showing, in Settings and in the Theme menu. Pinned by `seasonsNeverOverlap` (Task 1).
2. **Halloween Automatic boundaries** on a Persian-calendar Mac: 24 Oct and 1 Nov show, 23 Oct and 2 Nov don't. Pinned by `halloweenSeason` (Task 2), run twice by the script.
3. **Ghost route** on layouts with nothing right of the camera or nothing at the right edge: reuses the Christmas route rules, floats (no hops). Pinned by `ghostVisit` (Task 2).
4. **Spider drop timing:** overshoots, holds, climbs back, gone after 3.2 s. Pinned by `spiderDrop` (Task 2).
5. **Christmas unchanged after the refactor:** the whole Christmas suite passes against the renamed types (Task 1).

---

### Task 1: Season-neutral rules

**Files:**
- Create: `TisaDynamicIsland/features/Themes/SeasonalLogic.swift`
- Modify: `TisaDynamicIsland/features/Themes/ChristmasLogic.swift` (keeps `ChristmasLevel`, `ChristmasPiece`, `GoodbyeWave`, `SnowCap*`, `Icicles`, `SnowDrift`)
- Rename: `Scripts/test-christmas.sh` → `Scripts/test-decorations.sh` (compiles all three logic files and both test files)
- Modify: `Scripts/tests/ChristmasLogicTests.swift` (renamed types; becomes a plain enum with `static func run()`), Create: `Scripts/tests/DecorationTestsMain.swift` (`@main`, `check`, `day`, runs both suites)

**Interfaces — Produces:**
- `enum Season { case christmas, halloween; func contains(_ date: Date) -> Bool }`
- `enum DecorationMode: String { automatic, on, off; title }` (was `ChristmasMode`; same raw values)
- `enum ActiveSeason { static func current(christmas: DecorationMode, halloween: DecorationMode, on date: Date = Date()) -> Season?; static func settle(_ mode: DecorationMode, other: DecorationMode) -> DecorationMode }`
- `ChristmasLevel.shows(_ piece: ChristmasPiece, in season: Season?) -> Bool`
- `SeededRandom` (was `ChristmasRandom`), `DecorationScenePlacement {anchorX, companionX, anchorTile, span}`, `DecorationPlacement.scene(tiles:gridWidth:cameraWidth:trailingReserve:anchorWidth:companionWidth:)`, `outerCards`, `alignedToTop`
- `VisitPlan(enterX:stopX:gaps:spriteWidth:fades:speed:stepPeriod:)`, `VisitPlan.home(tiles:gridWidth:placement:anchorWidth:spriteWidth:speed:hops:stepPeriod:)`; `VisitAction { moving(step), pausing, greeting(frame) }`; `VisitPose`
- `SkyFlight(spriteWidth:lead:tail:top:)` with `duration` 7 and `origin(at:across:)`; `SkyFlight.sleigh` = (60, 10, 20, 7)
- `DecorationTiming` (was `ChristmasTiming`); `TreatPile { count = 1, addedAt; mutating add(at:) }`, max 5

- [ ] **Step 1:** Write `seasonsNeverOverlap` and `treatPile` tests and update the Christmas tests to the new names. `seasonsNeverOverlap`: `current(.on, .on) == .christmas`; `current(.automatic, .on, 10 Dec) == .halloween`; `current(.on, .automatic, 28 Oct) == .christmas`; `current(.automatic, .automatic, 10 Dec) == .christmas`, `28 Oct == .halloween`, `15 Nov == nil`; `settle(.on, other: .on) == .automatic`, `settle(.off, other: .on) == .on`. `treatPile`: starts at 1, five adds stop at 5.
- [ ] **Step 2:** Run `Scripts/test-decorations.sh`. Expected: compile failure (new names missing).
- [ ] **Step 3:** Implement `SeasonalLogic.swift` and trim `ChristmasLogic.swift`; Santa = `VisitPlan.home(..., speed: 34, hops: true, stepPeriod: 0.16)`.
- [ ] **Step 4:** Run `Scripts/test-decorations.sh`. Expected: "All decoration logic tests passed." on both runs.

### Task 2: Halloween rules

**Files:** Create `TisaDynamicIsland/features/Themes/HalloweenLogic.swift`, `Scripts/tests/HalloweenLogicTests.swift`.

**Interfaces — Produces:** `HalloweenLevel {cozy, spooky, full; title, note, includes}`, `HalloweenPiece {lights, closedLights, leaves, cobwebs, pumpkin, tabHat, drape, ghostVisit, witch, cat, fog, spiderDrop}`, `HalloweenLevel.shows(_:in:)`, `SpiderDrop.duration` 3.2 and `SpiderDrop.pose(at:) -> (drop: CGFloat, frame: Int)?` (drop in points: 15 × easeOutBack(c = 1.6) over 0.6 s, then 15, then 15 × (1 − easeOut) over the last 0.6 s; legs frame every 0.18 s), `Cobweb.size(for tile:) = min(28, h × 0.75, w × 0.32)` and `Cobweb.onLeft(index:)` (even → left), `SkyFlight.witch` = (22, 50, 30, 6), `HalloweenLightColors` RGBA maths as `static func rgba(_ colors:, index:, count:, t:) -> (r, g, b, a)`.

- [ ] **Step 1:** Tests: `halloweenSeason` (24 Oct, 1 Nov show; 23 Oct, 2 Nov hidden), `halloweenLevels` (cozy has leaves not cobwebs; spooky has drape not ghostVisit; full has all), `spiderDrop` (nil before 0 and after 3.2; drop at 0.45 > 15 (overshoot); 15 at 1.5; < 15 at 3.0; frame alternates at 0.18 s), `ghostVisit` (speed 30, no lift anywhere, giftTime = walk + 0.45, greeting from walk + 0.8), `witchPath` (origin at 0 is x = −72, nil after 7), `cobwebs` (size caps at 28 and shrinks on short tiles; alternates sides).
- [ ] **Step 2:** Run script. Expected: compile failure.
- [ ] **Step 3:** Implement `HalloweenLogic.swift`.
- [ ] **Step 4:** Run script. Expected: all pass, both runs.

### Task 3: Shared SwiftUI pieces

**Files:** Create `PixelArt.swift` (`PixelArt.snapped`, `PixelArt.rgb`, `GraphicsContext.draw(_:at:pixel:displayScale:palette:colors:dynamic:)`, `drawSpeechBubble`, `Path.addSmoothCurve`, `NotchString.wirePath/points` moved from `ChristmasLights`), `DecorationScene.swift` (was `ChristmasScene`; `treats: [Season: TreatPile]`, `addTreat(for:)`, `claimVisit`, `claimFlight`, `motionAllowed`), `SeasonalCardsOverlay.swift` (`DecorationCardsKey`, `decorationCard()`, `SeasonalCardsOverlay`, `SeasonalPageOverlay` choosing Christmas or Halloween by `ActiveSeason.current`). Modify the Christmas views and call sites (`ContentView`, `TisaGlass`, `TabButton`, `TisaHomeView`, `ThemesSettings`) to the new names.

- [ ] **Step 1:** Debug build. Expected: BUILD SUCCEEDED, test script green, no Christmas behaviour change.

### Task 4: Halloween settings

**Files:** Create `HalloweenDecorations.swift` (Defaults keys, `HalloweenLightColors`). Modify `ThemesSettings.swift` (Halloween section after Christmas, mutual exclusion through `ActiveSeason.settle`, Theme menu toggle).

- [ ] **Step 1:** Debug build passes; tests green.

### Task 5: Halloween notch pieces

**Files:** Create `HalloweenSprites.swift` (all sprite grids and palette from the prototype; hat outlined so it shows on any highlight; `HalloweenTabHat`), add to `HalloweenDecorations.swift`: `HalloweenLights(isOpen:topCornerRadius:bottomCornerRadius:drape:)`, `HalloweenLeaves`, `HalloweenFog`. Wire into `TisaGlass.swift`, `ContentView.swift`, `TabButton.swift`.

- [ ] **Step 1:** Debug build passes.

### Task 6: Halloween on the cards

**Files:** Create `HalloweenHomeLayer.swift` (cobwebs growing in over ~1 s, pumpkin with flickering candle, candy slots −15/+17/−24/+26/−14↑3.75 pt from the pumpkin, cat blinking every 4.2 s and flicking its tail every 0.7 s, ghost visit at 95 % opacity with bob, dip, Boo bounce, click to shiver, click the pumpkin to call it). Hooked up through `SeasonalCardsOverlay`.

- [ ] **Step 1:** Debug build passes; tests green.

### Task 7: Witch and spider

**Files:** Create `HalloweenWitch.swift` (like `ChristmasSleigh`, purple/green trail every 0.035 s for 0.84 s, bats at (−14, 3), (−26, −3), (−36, 6) flapping every 0.15 s), `HalloweenSpider.swift` (thread from 70 % of the closed notch's width, "Boo!" to its right from 0.6 s for 2.0 s). Wire in `TisaGlass.swift` and `ContentView.swift` (one farewell start for both seasons).

- [ ] **Step 1:** Debug build passes.

### Task 8: Ship it locally

- [ ] **Step 1:** `Scripts/test-decorations.sh` green; `Scripts/build-release.sh` succeeds; relaunch the app.
- [ ] **Step 2:** Update the Halloween spec's "Where things show" to every tab, and `CUSTOM_FEATURES.md`.
