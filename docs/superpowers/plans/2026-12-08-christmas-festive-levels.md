# Christmas "How festive" levels Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Christmas Snow / closed-lights switches with a Cozy / Festive / Full level, and add snow on Home tiles, a pixel tree with gifts, a snowman, a tab hat, icicles, a snow drift, Santa's visit, the sleigh and Santa's goodbye wave.

**Architecture:** Pure timing and placement rules live in one Foundation-only file (`ChristmasLogic.swift`) tested by a small `swiftc` script. Drawing is SwiftUI `Canvas` in four places that already exist: the Home grid (tiles, tree, Santa), the notch backdrop (sleigh, behind content), the notch overlay (lights, icicles, drift) and a new background behind the clipped notch (goodbye wave). One shared `@MainActor` object holds gifts, cooldowns and the running animations.

**Tech Stack:** Swift 6, SwiftUI (macOS 15), Defaults package. No new dependencies.

**Spec:** `docs/superpowers/specs/2026-12-08-christmas-festive-levels-design.md`. Visual reference with every sprite grid, colour and timing: `docs/superpowers/specs/2026-12-08-christmas-notch-lab.html` (open it in a browser; the `<script>` holds the sprite strings and numbers this plan quotes).

## Global Constraints

- Don't commit. The owner hasn't asked; all Christmas work stays uncommitted on `main` until they do. Never add Claude attribution if they later ask for commits.
- New files go in `TisaDynamicIsland/features/Themes/`; the app target uses a synchronized folder, so no `project.pbxproj` edits.
- Match the existing code: short `///` doc comments in plain English, the same style as `ChristmasDecorations.swift`.
- Levels: Cozy = lights, closed-notch lights, falling snow. Festive adds tile snow, tree with gifts, tab hat, icicles. Full adds Santa's visit, sleigh, snowman, drift, goodbye wave.
- Defaults: `christmasMode` `.automatic`, `christmasLevel` `.full`, `christmasLightColors` `.rgb`. Remove `christmasSnow` and `christmasClosedLights` (no migration).
- Settings copy, exactly: "Christmas decorations", "How festive", "Light colours"; level notes "Lights and falling snow." / "Adds snow on the tiles, a tree with gifts, a hat on the tab and icicles." / "Adds Santa’s visits, the sleigh, a snowman, a snow drift and a goodbye wave."
- Battery: new pieces animate only while the notch is open, except the 3.2 s goodbye wave. Reduce Motion or Low Power Mode: draw still, start no visit, sleigh or wave. The closed-notch bulbs keep their 1.5 s colour step; icicles never animate.
- Sprite pixel size: 1.25 pt for Santa, tree, snowman, gifts, hat; 1.0 pt for the sleigh and reindeer. Each sprite pixel snaps to whole device pixels (on a 2× display 1.25 pt draws as 3 px).
- Home-only pieces (tile snow, tree, gifts, snowman, Santa's visit) show only on `TisaHomeView` and hide while Edit Home is open.
- Same full-screen rules as the lights today (`showsChristmasLights` in `ContentView.swift`).

## Review Focus

1. **A Home layout with no tile right of the camera** (one Extra Large tile across the top, or everything on the left): the tree still appears on the rightmost top-row tile; the snowman shares it or is left out. Pinned by `placementFallsBackToRightmostTile` and `placementDropsSnowmanOnNarrowSharedTile` (Task 1).
2. **The Large notch (720 × 220) and other notch widths:** placement and the walk come from real tile frames, not fixed numbers. Pinned by `placementOnLargeGrid` (Task 1).
3. **Season boundaries for Automatic:** shows 1 Dec through 6 Jan, hidden 30 Nov and 7 Jan, including the hat and the goodbye wave. Pinned by `automaticSeasonBoundaries` (Task 1).
4. **The notch closes, or Edit Home opens, in the middle of a visit:** Santa disappears with no bubble left behind, any gift already given stays, and the next open respects the 2-minute cooldown. Pinned by `visitCooldown` (Task 1) and the manual check in Task 5.
5. **Reduce Motion or Low Power Mode switched on while something moves:** everything freezes in place and nothing new starts. Manual check in Task 8.

---

### Task 1: Christmas rules, tested

**Files:**
- Create: `TisaDynamicIsland/features/Themes/ChristmasLogic.swift`
- Create: `Scripts/tests/ChristmasLogicTests.swift`
- Create: `Scripts/test-christmas.sh`
- Modify: `TisaDynamicIsland/features/Themes/ChristmasDecorations.swift:18-41` (move `ChristmasMode` out; keep its Defaults conformance here)

**Interfaces:**
- Produces (all in `ChristmasLogic.swift`, `import Foundation` and `CoreGraphics` only):
  - `enum ChristmasMode: String, CaseIterable, Identifiable, Codable` (moved as is) with `func isShowing(on date: Date = Date()) -> Bool`.
  - `enum ChristmasLevel: String, CaseIterable, Identifiable, Codable { case cozy, festive, full }` with `var title: String` ("Cozy", "Festive", "Full"), `var note: String` (copy from Global Constraints), `func includes(_ piece: ChristmasPiece) -> Bool`.
  - `enum ChristmasPiece: CaseIterable { case lights, closedLights, fallingSnow, tileSnow, tree, tabHat, icicles, santaVisit, sleigh, snowman, drift, goodbyeWave }` with `var level: ChristmasLevel` (the lowest level that includes it).
  - `struct ChristmasScenePlacement: Equatable { var treeX: CGFloat; var snowmanX: CGFloat? }` (left edges, grid coordinates; both stand on y = 0).
  - `enum ChristmasPlacement { static func scene(tiles: [CGRect], gridWidth: CGFloat, cameraWidth: CGFloat, treeWidth: CGFloat, snowmanWidth: CGFloat) -> ChristmasScenePlacement? }`.
  - `enum SantaAction: Equatable { case walking(step: Int), crouching, waving(frame: Int) }`, `struct SantaPose: Equatable { var x: CGFloat; var lift: CGFloat; var action: SantaAction }`.
  - `struct SantaVisitPlan { init(enterX: CGFloat, stopX: CGFloat, gaps: [ClosedRange<CGFloat>], spriteWidth: CGFloat); var walkDuration: TimeInterval; var giftTime: TimeInterval; var waveTime: TimeInterval; var duration: TimeInterval; func pose(at t: TimeInterval) -> SantaPose? }`.
  - `struct GoodbyeWave { static let duration: TimeInterval = 3.2; static func pose(at t: TimeInterval) -> (reveal: CGFloat, frame: Int)? }` (reveal 0…1).
  - `struct SleighFlight { static let duration: TimeInterval = 7; static let width: CGFloat = 60; static func origin(at t: TimeInterval, across width: CGFloat) -> CGPoint? }`.
  - `enum ChristmasTiming { static let visitCooldown: TimeInterval = 120; static let sleighCooldown: TimeInterval = 300; static func isDue(last: Date?, now: Date, cooldown: TimeInterval) -> Bool }`.

Rules the code must follow (from the prototype):
- Placement: top-row tiles are those with `minY < 1`, sorted by `minX`. `cameraRight = gridWidth / 2 + cameraWidth / 2`. Tree tile = first top-row tile with `minX >= cameraRight`, else the rightmost. Snowman tile = rightmost. Different tiles: tree centre at `minX + width * 0.35`, snowman left at `minX + 6`. Same tile: if `width >= treeWidth + snowmanWidth + 60`, tree centre at `minX + width * 0.3` and snowman left at `maxX - snowmanWidth - 8`; otherwise tree centre at `minX + width * 0.35` and `snowmanX = nil`. Clamp the tree inside its tile with a 4 pt margin. No top-row tiles: `nil`.
- Visit: speed 34 pt/s. Walk in from `enterX` to `stopX` (`walkDuration = (enterX - stopX) / 34`), crouch 0.8 s (gift at `walkDuration + 0.45`), wave until `walkDuration + 3.0` (wave frame changes every 0.22 s), walk back out at the same speed; `duration = 2 * walkDuration + 3.0`. Walking step flips every 0.16 s. Hop: when Santa's centre is within 9 pt of a gap, `lift = sin(π · u) · 7` across the widened gap. `pose(at:)` is `nil` for `t < 0` and `t > duration`.
- Goodbye wave: reveal eases out (cubic) to 1 over 0.35 s, holds, then eases back to 0 over the last 0.45 s; frame flips every 0.22 s.
- Sleigh: `u = t / 7`; `x = -width - 10 + u * (across + width + 30)`, `y = 7 + sin(u · 3π) · 2.5 + (1 − u) · 3`.

- [ ] **Step 1: Write the failing tests** in `Scripts/tests/ChristmasLogicTests.swift` as an `@main struct ChristmasLogicTests` with a small `check(_ condition: Bool, _ name: String)` that prints failures and exits 1 at the end if any failed. Tests:

```swift
// automaticSeasonBoundaries
check(ChristmasMode.automatic.isShowing(on: day(2026, 12, 1)), "1 Dec shows")
check(ChristmasMode.automatic.isShowing(on: day(2027, 1, 6)), "6 Jan shows")
check(!ChristmasMode.automatic.isShowing(on: day(2026, 11, 30)), "30 Nov hidden")
check(!ChristmasMode.automatic.isShowing(on: day(2027, 1, 7)), "7 Jan hidden")
// levelsAddUp
check(ChristmasLevel.cozy.includes(.fallingSnow) && !ChristmasLevel.cozy.includes(.tileSnow), "cozy")
check(ChristmasLevel.festive.includes(.icicles) && !ChristmasLevel.festive.includes(.santaVisit), "festive")
check(ChristmasPiece.allCases.allSatisfy { ChristmasLevel.full.includes($0) }, "full has everything")
// placementStandard: the prototype layout (grid 572 wide, camera 185)
let tiles = [CGRect(x: 0, y: 0, width: 180, height: 138), CGRect(x: 188, y: 0, width: 186, height: 66),
             CGRect(x: 188, y: 74, width: 186, height: 64), CGRect(x: 382, y: 0, width: 90, height: 138),
             CGRect(x: 480, y: 0, width: 92, height: 138)]
let p = ChristmasPlacement.scene(tiles: tiles, gridWidth: 572, cameraWidth: 185, treeWidth: 16.25, snowmanWidth: 13.75)!
check(abs(p.treeX - (382 + 90 * 0.35 - 8.125)) < 0.01, "tree on first tile right of camera")
check(p.snowmanX == 486, "snowman on rightmost tile")
// placementFallsBackToRightmostTile
let wide = [CGRect(x: 0, y: 0, width: 572, height: 138)]
let w = ChristmasPlacement.scene(tiles: wide, gridWidth: 572, cameraWidth: 185, treeWidth: 16.25, snowmanWidth: 13.75)!
check(w.treeX > 0 && w.snowmanX != nil, "one wide tile holds tree and snowman")
// placementDropsSnowmanOnNarrowSharedTile
let narrow = [CGRect(x: 0, y: 0, width: 200, height: 138), CGRect(x: 208, y: 0, width: 70, height: 138)]
let n = ChristmasPlacement.scene(tiles: narrow, gridWidth: 278, cameraWidth: 260, treeWidth: 16.25, snowmanWidth: 13.75)!
check(n.snowmanX == nil, "too narrow for both")
// placementOnLargeGrid
let s: CGFloat = 652.0 / 572.0
let big = tiles.map { CGRect(x: $0.minX * s, y: $0.minY * s, width: $0.width * s, height: $0.height * s) }
let l = ChristmasPlacement.scene(tiles: big, gridWidth: 652, cameraWidth: 185, treeWidth: 16.25, snowmanWidth: 13.75)!
check(l.treeX > big[3].minX && l.treeX < big[3].maxX, "large grid: tree on the fourth tile")
// visitTimeline
let plan = SantaVisitPlan(enterX: 586, stopX: 450, gaps: [374...382, 472...480], spriteWidth: 20)
check(plan.pose(at: -0.1) == nil && plan.pose(at: plan.duration + 0.1) == nil, "only during the visit")
check(plan.pose(at: 0)!.x == 586, "enters at enterX")
check(plan.pose(at: plan.walkDuration + 0.4)!.action == .crouching, "crouches")
check(abs(plan.giftTime - (plan.walkDuration + 0.45)) < 1e-9, "gift time")
if case .waving = plan.pose(at: plan.walkDuration + 1.5)!.action {} else { check(false, "waves") }
check(plan.pose(at: (586 - 466) / 34)!.lift > 6, "hops the gap at 472…480 (centre over 476)")
// goodbyeWave
check(GoodbyeWave.pose(at: 1.5)!.reveal == 1 && GoodbyeWave.pose(at: 3.3) == nil, "wave holds then ends")
// sleigh
check(SleighFlight.origin(at: 0, across: 640)!.x == -70 && SleighFlight.origin(at: 7.1, across: 640) == nil, "sleigh path")
// visitCooldown
let now = Date()
check(ChristmasTiming.isDue(last: nil, now: now, cooldown: 120), "first visit due")
check(!ChristmasTiming.isDue(last: now.addingTimeInterval(-119), now: now, cooldown: 120), "too soon")
check(ChristmasTiming.isDue(last: now.addingTimeInterval(-120), now: now, cooldown: 120), "due at 2 min")
```

`day(_:_:_:)` builds a local-calendar date at noon.

- [ ] **Step 2: Write `Scripts/test-christmas.sh`** (executable): `swiftc -parse-as-library TisaDynamicIsland/features/Themes/ChristmasLogic.swift Scripts/tests/ChristmasLogicTests.swift -o "$tmp/christmas-tests" && "$tmp/christmas-tests"`, with a header comment saying it runs the Christmas decorations' logic tests without Xcode, `set -euo pipefail`, paths from the script's folder, `tmp=$(mktemp -d)`.

- [ ] **Step 3: Run it to verify it fails**

Run: `Scripts/test-christmas.sh`
Expected: compile errors naming `ChristmasLevel`, `ChristmasPlacement`, etc.

- [ ] **Step 4: Implement `ChristmasLogic.swift`** with the interfaces and rules above. Move `ChristmasMode` here unchanged; in `ChristmasDecorations.swift` replace its definition with `extension ChristmasMode: Defaults.Serializable {}` and add `extension ChristmasLevel: Defaults.Serializable {}`.

- [ ] **Step 5: Run the tests**

Run: `Scripts/test-christmas.sh`
Expected: `All Christmas logic tests passed.` and exit 0.

- [ ] **Step 6: Build the app**

Run: `xcodebuild -project TisaDynamicIsland.xcodeproj -scheme TisaDynamicIsland -configuration Debug -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/check ONLY_ACTIVE_ARCH=YES CODE_SIGN_IDENTITY=- -quiet build`
Expected: exit 0, no errors.

---

### Task 2: The "How festive" setting

**Files:**
- Modify: `TisaDynamicIsland/features/Themes/ChristmasDecorations.swift:73-78` (keys)
- Modify: `TisaDynamicIsland/features/Themes/ThemesSettings.swift:69-72, 213-270` (Christmas section)
- Modify: `TisaDynamicIsland/ContentView.swift:48-49, 73-81` (`showsChristmasLights`)
- Modify: `TisaDynamicIsland/features/Themes/TisaGlass.swift:103-104, 135` (snow condition)

**Interfaces:**
- Consumes: `ChristmasLevel`, `ChristmasPiece` (Task 1).
- Produces: `Defaults.Keys.christmasLevel: Key<ChristmasLevel>` (default `.full`); a helper `extension ChristmasMode { func shows(_ piece: ChristmasPiece, level: ChristmasLevel, on date: Date = Date()) -> Bool }` (true when `isShowing(on:)` and `level.includes(piece)`), used by every later task.

- [ ] **Step 1:** Delete the `christmasSnow` and `christmasClosedLights` keys; add `christmasLevel`.
- [ ] **Step 2:** `ContentView.showsChristmasLights`: drop the `christmasClosedLights` guard (closed-notch lights are part of every level); keep the `effectiveClosedNotchHeight` and full-screen rules.
- [ ] **Step 3:** `NotchBackdrop` falling snow: show when `christmasMode.shows(.fallingSnow, level:)` (always true when Christmas shows).
- [ ] **Step 4:** Settings › Themes Christmas section, rows in this order with the existing divider/padding style: "Christmas decorations" segmented Automatic/On/Off with its existing caption; when not Off: "How festive" segmented Cozy/Festive/Full with `level.note` as the 11 pt secondary caption; "Light colours" segmented as today. Remove the Snow and closed-lights toggles.
- [ ] **Step 5:** Run Task 1's build command. Expected: exit 0. Grep: `grep -rn "christmasSnow\|christmasClosedLights" TisaDynamicIsland` prints nothing.

---

### Task 3: Pixel sprites and the tab hat (Festive)

**Files:**
- Create: `TisaDynamicIsland/features/Themes/ChristmasSprites.swift`
- Modify: `TisaDynamicIsland/components/Tabs/TabButton.swift:24-33` (hat overlay)

**Interfaces:**
- Produces:
  - `struct PixelSprite { let rows: [String]; var width: Int; var height: Int; init(_ rows: [String]) }` (pads rows to the widest with `.`).
  - `enum ChristmasSprites { static let walkA, walkB, waveA, waveB, crouch, sleigh, deerA, deerB, tree, snowman, gift, hat: PixelSprite; static let palette: [Character: Color] }`: grids and colours copied verbatim from the prototype's `HEAD`/`BODY`/`WALK_*`/`WAVE_*`/`CROUCH`/`SLEIGH`/`DEER_*`/`TREE`/`SNOWMAN`/`GIFT`/`HAT` and `PAL` (build the wave sprites with the same `patch` edits).
  - `extension GraphicsContext { func draw(_ sprite: PixelSprite, at origin: CGPoint, pixel: CGFloat, displayScale: CGFloat, colors: [Character: Color] = [:], dynamic: ((Character, Int) -> Color?)? = nil) }`: snaps `origin` and the pixel size to whole device pixels, fills runs of the same character as one rect, skips `.`; `dynamic` (given the character and a running count of matches) overrides colours for twinkling ornaments.
  - `struct ChristmasTabHat: View` (12 × 9 pt, `allowsHitTesting(false)`).
- Consumes: `christmasMode.shows(.tabHat, level:)` (Task 2).

- [ ] **Step 1:** Write `ChristmasSprites.swift` as above.
- [ ] **Step 2:** In `TabButton`, overlay `ChristmasTabHat()` at the icon's top trailing corner (offset so the brim sits on the icon's top edge) when `selected` and `.tabHat` shows.
- [ ] **Step 3:** Build (Task 1 command). Expected: exit 0.
- [ ] **Step 4:** `Scripts/build-release.sh`, relaunch the app from `build/Build/Products/Release`, set Christmas On + Festive. Expected: a crisp pixel hat on the selected tab, moving with the selection; none on Cozy.

---

### Task 4: Snow on tiles, tree, gifts, snowman (Home)

**Files:**
- Create: `TisaDynamicIsland/features/Themes/ChristmasScene.swift`
- Create: `TisaDynamicIsland/features/Themes/ChristmasHomeLayer.swift`
- Modify: `TisaDynamicIsland/features/Home/TisaHomeView.swift:141-160` (`gridView` overlay)

**Interfaces:**
- Consumes: `ChristmasPlacement.scene`, `PixelSprite`/`GraphicsContext.draw`, `ChristmasMode.shows`.
- Produces:
  - `@MainActor final class ChristmasScene: ObservableObject { static let shared; @Published var gifts = 1; var giftAddedAt: Date?; var lastVisit: Date?; @Published var visit: (start: Date, gaveGift: Bool)?; var lastSleigh: Date?; @Published var sleighStart: Date?; @Published var waveStart: Date?; @Published var bubble: (text: String, start: Date, duration: TimeInterval)?; var jumpAt: Date?; static var motionAllowed: Bool; func addGift(at: Date) }`. `motionAllowed` is false with Reduce Motion (`NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`) or Low Power Mode. `addGift` caps at 5.
  - `struct ChristmasHomeLayer: View { let tiles: [CGRect]; let gridSize: CGSize; let cameraWidth: CGFloat }` (`allowsHitTesting(false)` except the Santa and tree tap areas added in Task 5).

- [ ] **Step 1:** `TisaHomeView.gridView`: add `@EnvironmentObject private var vm: TisaViewModel`; over the tiles `ZStack`, when `!editor.isEditing` and `.tileSnow` shows, add `ChristmasHomeLayer(tiles:, gridSize: geometry.size, cameraWidth: vm.closedNotchSize.width)` with every box's `grid.frame(of:in:gap:)`.
- [ ] **Step 2:** Snow caps: for each tile, a cap path built like the prototype's `CAPS` (bumpy top 1.4–4.4 pt above the edge, 0.5–1.8 pt down plus 1–2 drips of 1.8–5 pt, tapering over the outer 14 %, dipping at most 55 % of the 16 pt corner radius), seeded per tile from `Int(rect.minX) &* 31 &+ Int(rect.width)` so it is stable across redraws. Fill white → `#D6E6F4` with a 2 pt black 35 % shadow; 2–4 blue glints per cap (`pow(max(0, sin(t·sp·2 + ph)), 10)`). Caps grow in with ease-out over 1.1 s after a 0.15 s delay from `onAppear`.
- [ ] **Step 3:** Tree (glowing star, ornaments twinkling `0.55 + 0.45·sin(3t + 1.9k)` in red/gold/blue/pink), gifts at offsets −14, +17, −23, +26 from the tree's left edge and the fifth stacked on the first (7.5 pt up), each dropping in with a 0.5 s bounce when added; snowman with a 0.14 s blink every 4.2 s. All stand on y = −0.5 (just into the cap). Use `ChristmasPlacement.scene` with tree width `13 × 1.25` and snowman width `11 × 1.25`.
- [ ] **Step 4:** Animate with `TimelineView(.animation(minimumInterval: 1/30))`; draw at `t = 0` when `!ChristmasScene.motionAllowed` (same check the existing snow uses, refreshed on `NSProcessInfoPowerStateDidChange`).
- [ ] **Step 5:** Build, release build, relaunch. Expected on Festive: snow caps on every tile in the owner's real layout, tree right of the camera with one gift; snowman added on Full; nothing while Edit Home is open; nothing on other tabs.

---

### Task 5: Santa's visit (Full)

**Files:**
- Modify: `TisaDynamicIsland/features/Themes/ChristmasHomeLayer.swift`

**Interfaces:**
- Consumes: `SantaVisitPlan`, `ChristmasTiming`, `ChristmasScene`, sprites.

- [ ] **Step 1:** On the layer's `onAppear`, if `.santaVisit` shows, `ChristmasScene.motionAllowed`, and `ChristmasTiming.isDue(last: lastVisit, now:, cooldown: visitCooldown)`: set `visit = (now + 0.9 s, false)` and `lastVisit = now`. On `onDisappear`: `visit = nil`, clear a Santa bubble.
- [ ] **Step 2:** Build the plan from the frames: `enterX = gridSize.width + 14`, `stopX = treeX + treeWidth + 22`, gaps = the spaces between consecutive top-row tiles, sprite width `16 × 1.25`. Each frame: pose → sprite (`walkA`/`walkB` by step, `crouch`, `waveA`/`waveB`), feet at y = −1.5 − lift (+ a 9 pt, 0.42 s jump after a tap), a soft ellipse shadow under him; at `giftTime` call `addGift` once; at `waveTime` show the bubble "Merry Christmas!" for 2.1 s; when `pose` is `nil` set `visit = nil`.
- [ ] **Step 3:** Bubble: white rounded-pixel box with a 1 pt `#1E1B24` border and a small tail toward Santa, `.system(size: 8.5, weight: .bold, design: .monospaced)` text, placed left of his head; fades in 0.15 s, out 0.25 s.
- [ ] **Step 4:** Tap areas: a clear `Rectangle` over Santa's current rect (jump + "Ho ho ho!" for 1.3 s) and over the tree (starts a visit when none is running, ignoring the cooldown). Everything else stays non-hit-testable so tiles keep working.
- [ ] **Step 5:** Build, release build, relaunch on Full. Expected: Santa walks in from the right edge along the tile tops, hops the gaps, leaves a gift, waves, walks out; closing the notch mid-walk removes him and his bubble; reopening within 2 minutes brings no new visit; clicking the tree brings him back.

---

### Task 6: The sleigh (Full)

**Files:**
- Create: `TisaDynamicIsland/features/Themes/ChristmasSleigh.swift`
- Modify: `TisaDynamicIsland/features/Themes/TisaGlass.swift:133-137` (after the falling snow)

**Interfaces:**
- Consumes: `SleighFlight`, `ChristmasTiming.sleighCooldown`, `ChristmasScene.sleighStart/lastSleigh`, sprites.
- Produces: `struct ChristmasSleigh: View` (fills the backdrop, `allowsHitTesting(false)`).

- [ ] **Step 1:** In `NotchBackdrop`, when `isOpen` and `.sleigh` shows, add `ChristmasSleigh()` after `ChristmasSnow()`. On its `onAppear`, if motion is allowed and the cooldown is due: `sleighStart = now + 3`, `lastSleigh = now`.
- [ ] **Step 2:** Draw the sleigh at `SleighFlight.origin`, the two reindeer 26 and 43 pt ahead and 2 pt lower with legs alternating every 0.12 s, gold reins (0.6 pt) from the hand to each neck, the lead reindeer's red nose with a 5 pt glow, and a 0.9 s sparkle trail (gold and white 1.2 pt dots drifting back and down). Clear `sleighStart` when the flight ends; the view only runs its `TimelineView` while a flight is in progress.
- [ ] **Step 3:** Build, release build, relaunch on Full. Expected: about 3 s after opening, the sleigh crosses above the tiles behind the tab bar and disappears behind the camera in the middle; it does not fly again for 5 minutes.

---

### Task 7: Icicles, snow drift and the goodbye wave

**Files:**
- Modify: `TisaDynamicIsland/features/Themes/ChristmasDecorations.swift` (icicles in `ChristmasLights`, new `ChristmasDrift`)
- Create: `TisaDynamicIsland/features/Themes/ChristmasGoodbye.swift`
- Modify: `TisaDynamicIsland/ContentView.swift:139-161` (overlay and background)

**Interfaces:**
- Consumes: `GoodbyeWave`, `ChristmasScene.waveStart`, sprites, `ChristmasMode.shows`.
- Produces: `ChristmasLights(isOpen:topCornerRadius:bottomCornerRadius:icicles:)`; `struct ChristmasDrift: View`; `struct ChristmasGoodbye: View { let start: Date }`.

- [ ] **Step 1: Icicles (Festive).** In the closed branch of `ChristmasLights.canvas`, before the wire, draw the prototype's 15 icicles (seeded, length 2.5–8.5 pt with every third ×1.3, width 1.4–2.6 pt, white 95 % → `#A0D2FF` 35 %) under the bottom edge between `top + bottom·0.7` from each side. Still: no time input.
- [ ] **Step 2: Drift (Full).** `ChristmasDrift` draws the prototype's `driftH` profile (3–5.2 pt plus 5 pt piles centred 6 % in from each side) along the open notch's bottom, white → `#CFE0EF`, growing in over 1.1 s. In `ContentView`'s Christmas overlay, when open and `.drift` shows, add it under the lights, clipped to `currentNotchShape`.
- [ ] **Step 3: Goodbye wave (Full).** `.onChange(of: vm.notchState)` to `.closed`: if `.goodbyeWave` shows, the closed lights would show (`showsChristmasLights` rules), and motion is allowed, set `waveStart = now + 0.35`. After `.clipShape(currentNotchShape)` add `.background(alignment: .bottomTrailing) { ChristmasGoodbye(start:) }` while `waveStart` is set: the wave sprite (16 × 1.25 pt), feet 1 pt above the closed notch's bottom, its trailing edge at the notch's trailing edge offset right by `reveal × 70 %` of its width, so it slides out from behind the notch; "Ho ho!" bubble to its right for 2.3 s from 0.35 s; clear `waveStart` when `GoodbyeWave.pose` returns `nil`. Opening the notch clears it at once.
- [ ] **Step 4:** Build, release build, relaunch. Expected: icicles under the closed notch on Festive and Full, still; drift along the open bottom edge on Full; on Full, closing the notch makes Santa slide out from its right side, wave "Ho ho!" and slide back.

---

### Task 8: Whole-feature check and notes

**Files:**
- Modify: `CUSTOM_FEATURES.md` (Christmas section)

- [ ] **Step 1:** Run `Scripts/test-christmas.sh`. Expected: all passed.
- [ ] **Step 2:** `Scripts/build-release.sh`, relaunch, and walk each level: Cozy (lights, closed lights, falling snow only), Festive (+ caps, tree, gift, hat, icicles), Full (+ visit, sleigh, snowman, drift, wave); Off and Automatic hide everything outside the season (check with the Mac's date set to 7 January, then set it back).
- [ ] **Step 3:** Turn on Reduce Motion while the notch is open on Full, then Low Power Mode. Expected: everything freezes where it is; closing and opening starts no visit, sleigh or wave.
- [ ] **Step 4:** Large notch on (Settings › Home): caps, tree and Santa's path follow the bigger tiles.
- [ ] **Step 5:** Update `CUSTOM_FEATURES.md`'s Christmas section: the three settings, what each level adds, the battery rules, and `Scripts/test-christmas.sh`.
