# Health Monitor Feature Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make Health Monitor a full feature like Fans and AI Usage: a Settings page, an Overview card, and a Home tile you add, drag and resize, all fed by one shared CPU/RAM/GPU reader.

**Architecture:** A `SystemUsageMonitor` (shared, `@MainActor`) owns the existing `SystemUsageSampler` and a 30-sample history. Views register with `.watchesSystemUsage()`; it samples every 2 s only while at least one is on screen. The tab, the new Home tiles, the Settings page and the Overview all read from it.

**Tech Stack:** Swift 5 mode, SwiftUI, Defaults, macOS 15. Logic tests are plain `swiftc` executables run by a shell script (like `Scripts/test-decorations.sh`). The Xcode project uses synchronized folders, so new `.swift` files under `TisaDynamicIsland/` are picked up without editing `project.pbxproj`.

**Spec:** `docs/superpowers/specs/2026-12-10-health-monitor-feature-design.md`

## Global Constraints

- Sampling interval 2 s; history 30 samples (one minute).
- Nothing is sampled while no Health Monitor view is on screen (closed notch stays ~0.5% CPU).
- Names and copy: tab/page/tile title "Health Monitor"; symbol `waveform.path.ecg`; page subtitle "CPU, memory and GPU use, live"; tile summary "CPU, memory and GPU use".
- Tile sizes: Small, Wide, Portrait (`.tall`), Medium, Large. Default size Wide. Not in `HomeBox.defaultLayout`.
- Metric colours as on the tab: CPU `Ink.cool`, Memory `Ink.good`, GPU `Ink.reset`.
- Settings page colour: `[Color(red: 0.24, green: 0.86, blue: 0.62), Color(red: 0.06, green: 0.58, blue: 0.46)]`.
- No commits: the user commits per feature on request, with no Claude attribution.
- Visual checks are done by the user; never script clicks or typing on their screen.

## Review Focus

- GPU reading missing (`gpu == nil`, some Macs): tiles show "—", the Settings row says "Not available"; nothing blank or crashing. (Task 2/3/4 code; Task 1 tests `percent(nil)`.)
- First reading after a restart has `cpu == nil` (no baseline yet): show "—", never "0%". (Task 1 test `percent(nil)`; tiles use `SystemUsageFormat.percent`.)
- Restart after the notch was closed for a while: history restarts empty and the CPU baseline is new, so the chart never joins a minute-old point. (Task 1 test `freshSessionAfterRestart`.)
- Two viewers at once (Home tile + Settings page): one sampling loop, and closing one keeps the other live. (Task 1 test `keepsWatchingUntilLastViewerLeaves`.)
- Tab bar full: the Settings page's "Show Health Monitor tab" switch is disabled exactly like the Home & Tabs switch. (Task 4 shares one helper with Home & Tabs.)

---

### Task 1: Shared monitor and number formatting

**Files:**
- Create: `TisaDynamicIsland/features/HealthMonitor/SystemUsageMonitor.swift` (imports Foundation and Combine only, so the test script can compile it)
- Create: `Scripts/tests/HealthMonitorTests.swift`
- Create: `Scripts/test-health-monitor.sh`

**Interfaces:**
- Consumes: `SystemUsageSample`, `SystemUsageSample.Memory(used:total:pressure:)`, `actor SystemUsageSampler { func sample() -> SystemUsageSample }` from `SystemUsageSampler.swift` (unchanged).
- Produces:
  ```swift
  @MainActor final class SystemUsageMonitor: ObservableObject {
      static let shared: SystemUsageMonitor
      static let historyCount = 30
      @Published private(set) var samples: [SystemUsageSample]
      var latest: SystemUsageSample? { get }
      private(set) var isSampling: Bool
      /// `makeSession` is called each time sampling starts; the closure it returns takes one sample.
      init(interval: Duration = .seconds(2),
           makeSession: @escaping () -> @Sendable () async -> SystemUsageSample = SystemUsageMonitor.liveSession)
      static func liveSession() -> @Sendable () async -> SystemUsageSample   // a new SystemUsageSampler each time
      /// Counts as a viewer until the calling task is cancelled, then returns.
      func watch() async
  }
  enum SystemUsageFormat {
      static func percent(_ fraction: Double?, locale: Locale = .current) -> String   // "23%", nil → "—"
      static func gib(_ bytes: UInt64, locale: Locale = .current) -> String          // 0–1 decimals: "11.2", "16"
      static func memory(_ memory: SystemUsageSample.Memory?, locale: Locale = .current) -> String  // "11.2 of 16 GiB", nil → "—"
  }
  ```
  Behaviour: the first `watch()` clears `samples`, calls `makeSession()` and starts one loop (sample, append, drop the oldest past `historyCount`, sleep `interval`). Later concurrent `watch()` calls only add to a viewer count. When the count reaches 0 the loop is cancelled and `isSampling` becomes false. `samples` keeps its last values after stopping until the next start.

- [ ] **Step 1: Write the failing tests** in `Scripts/tests/HealthMonitorTests.swift`: an `@main` struct with `@MainActor static func main() async`, its own `check(_:_:)` and failure counter (same shape as `DecorationTestsMain.swift`), exiting 1 on any failure. Each monitor test uses `interval: .milliseconds(20)` and a `makeSession` closure counting calls through an actor.

```swift
// samplesOnlyWhileWatched
// after 100 ms with no watcher: calls == 0, !monitor.isSampling
// let t = Task { await monitor.watch() }; after 150 ms: calls >= 3, monitor.isSampling, monitor.samples.count == calls
// t.cancel(); after 60 ms: let stopped = calls; after 150 ms more: calls == stopped, !monitor.isSampling

// keepsWatchingUntilLastViewerLeaves
// two watch() tasks; cancel the first; after 100 ms calls still grew and monitor.isSampling
// cancel the second; after 60 ms + 150 ms calls stopped growing and !monitor.isSampling

// historyKeepsLastThirty   (interval .milliseconds(5); sample n returns cpu = Double(n) / 1000)
// after 400 ms watching: monitor.samples.count == 30
// consecutive cpu values each differ by 0.001 (oldest dropped, order kept)

// freshSessionAfterRestart   (session k's samples all return cpu = Double(k))
// watch, cancel, wait 60 ms, watch again; after 100 ms:
// sessions == 2 and monitor.samples.allSatisfy { $0.cpu == 2 }

// formatting (locale en_US)
// percent(0.234) == "23%"; percent(1) == "100%"; percent(nil) == "—"
// gib(12_025_908_428) == "11.2"; gib(17_179_869_184) == "16"
// memory(.init(used: 12_025_908_428, total: 17_179_869_184, pressure: "Normal")) == "11.2 of 16 GiB"
// memory(nil) == "—"
```

- [ ] **Step 2: Write `Scripts/test-health-monitor.sh`**, executable, modelled on `Scripts/test-decorations.sh`: `swiftc -parse-as-library` on `features/HealthMonitor/SystemUsageSampler.swift`, `features/HealthMonitor/SystemUsageMonitor.swift` and `Scripts/tests/HealthMonitorTests.swift` into a temp dir, then run the binary.

- [ ] **Step 3: Run it to see it fail**

Run: `Scripts/test-health-monitor.sh`
Expected: compile error, `SystemUsageMonitor` / `SystemUsageFormat` not found.

- [ ] **Step 4: Implement `SystemUsageMonitor` and `SystemUsageFormat`** with the interfaces above. `percent` uses `.percent.precision(.fractionLength(0)).locale(locale)`; `gib` uses `.number.precision(.fractionLength(0...1)).locale(locale)` on bytes / 1_073_741_824 (the tab's current `gib`). `watch()` waits for cancellation with a long `Task.sleep` loop and ends the viewer in a `defer`.

- [ ] **Step 5: Run the tests**

Run: `Scripts/test-health-monitor.sh`
Expected: exits 0 with no `FAIL:` lines.

---

### Task 2: Tab uses the shared monitor

**Files:**
- Modify: `TisaDynamicIsland/features/HealthMonitor/HealthMonitorView.swift`

**Interfaces:**
- Consumes: Task 1's `SystemUsageMonitor.shared`, `.watch()`, `.samples`, `.latest`, `SystemUsageFormat`.
- Produces:
  ```swift
  extension View { func watchesSystemUsage() -> some View }   // .task { await SystemUsageMonitor.shared.watch() }
  struct UsageHistoryChart: View { let values: [Double?]; let tint: Color }   // the tab's one-minute line, scaled to SystemUsageMonitor.historyCount
  ```

- [ ] **Step 1: Replace the view's private `.task` loop and `@State samples`** with `@ObservedObject private var monitor = SystemUsageMonitor.shared` plus `.watchesSystemUsage()`. Move the private `history(_:tint:)` Canvas into `UsageHistoryChart`, and replace the private `gib` and percent formatting with `SystemUsageFormat`. The look stays the same.

- [ ] **Step 2: Build**

Run: `xcodebuild -project TisaDynamicIsland.xcodeproj -scheme TisaDynamicIsland -configuration Debug -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/plan-check CODE_SIGN_IDENTITY=- -quiet build`
Expected: `** BUILD SUCCEEDED **` (or no errors with `-quiet`).

- [ ] **Step 3: Re-run** `Scripts/test-health-monitor.sh` and expect exit 0.

---

### Task 3: Health Monitor tile on Home

**Files:**
- Modify: `TisaDynamicIsland/features/Home/HomeLayout.swift` (`HomeWidget`: new case and its title, symbol, sizes, summary)
- Create: `TisaDynamicIsland/features/HealthMonitor/HealthMonitorBox.swift` (Medium/Large tile, like `FansBox` in `features/Fans/FanNotchViews.swift`)
- Modify: `TisaDynamicIsland/features/Home/HomeWidgets.swift:30-44` (full-size switch)
- Modify: `TisaDynamicIsland/features/Home/HomeCompactWidgets.swift` (switch at :21-33, new `private struct CompactHealthMonitor` next to `CompactFans`)
- Modify: `TisaDynamicIsland/features/Home/HomePortraitWidgets.swift` (switch at :20-33, new `private struct PortraitHealthMonitor` next to `PortraitFans`)

**Interfaces:**
- Consumes: Task 1's monitor and `SystemUsageFormat`; Task 2's `.watchesSystemUsage()` and `UsageHistoryChart`.
- Produces: `HomeWidget.healthMonitor` (declared after `.aiUsage`), `struct HealthMonitorBox: View { let size: HomeBoxSize }`.

- [ ] **Step 1: Add `case healthMonitor`** with title "Health Monitor", symbol `waveform.path.ecg`, sizes `[.small, .wide, .tall, .medium, .large]` and summary "CPU, memory and GPU use". `defaultSize` already falls through to `.wide`; leave `defaultLayout` alone.

- [ ] **Step 2: Build the three tile views.** Each one gets `.watchesSystemUsage()`, opens the tab on tap (`coordinator.currentView = .healthMonitor`, as `CompactFans` does), uses `homeCard(highlight: HomeStyle.alert)` when `latest?.memory?.pressure == "Critical"`, and the metric colours from Global Constraints.
  - Small: `CompactReadout(symbol: "cpu", title: "CPU", value: percent(cpu), tint: Ink.cool)`.
  - Wide: CPU, RAM and GPU readouts in one row (RAM shows `memory.fraction` as a percent).
  - Portrait: `PortraitCaption(title: "Health Monitor", symbol: "waveform.path.ecg")`, then three stacked value rows, each with a thin bar (`AIUsageBar`-style track, tinted per metric).
  - Medium/Large: `HomeLabel(title: "Health Monitor", trailing: pressure)`, then three columns of value + `UsageHistoryChart`. Large also shows `SystemUsageFormat.memory` under RAM.

- [ ] **Step 3: Build** with the Task 2 command and expect no errors. Every exhaustive `switch` over `HomeWidget` must compile, and the Edit Home gallery picks the widget up from `HomeWidget.allCases`.

---

### Task 4: Settings page, Overview card, search and docs

**Files:**
- Modify: `TisaDynamicIsland/features/Tabs/NotchTabs.swift` (shared show/hide helper)
- Modify: `TisaDynamicIsland/features/Settings/TisaSettings.swift` (`SettingsPage` case and its tables, `pageBody`, Overview Features list and `status(of:)`)
- Modify: `TisaDynamicIsland/features/Settings/FeatureSettings.swift` (`HealthMonitorSettings`; `HomeSettings` uses the helper and the page colour)
- Modify: `CUSTOM_FEATURES.md` (new Health Monitor row; add it to the Settings row's Features list, the Edit Home widget list and the Edit Tabs tab list)

**Interfaces:**
- Consumes: Task 1/2 monitor, format and modifier; `AppDelegate.openNotchUnderMouse(tab:)` via `NSApp.delegate as? AppDelegate` (as in `RoutineReminders.swift:109`).
- Produces:
  ```swift
  extension NotchTab {
      var isShown: Bool        // in Defaults[.notchTabs] and in NotchTab.visible
      var canToggle: Bool      // isAvailable && (isShown || NotchTab.visible.count < NotchTab.maxVisible)
      func setShown(_ on: Bool) // the exact logic of HomeSettings.tabBinding's setter today
  }
  case SettingsPage.healthMonitor   // between .aiUsage and .battery
  struct HealthMonitorSettings: View
  ```

- [ ] **Step 1: Move `HomeSettings.tabBinding`'s logic into the `NotchTab` helpers.** `HomeSettings` keeps its `@Default(.notchTabs)` and binds its toggles to `isShown`/`setShown`. Its `.disabled` becomes `!tab.canToggle`, and `tint(.healthMonitor)` returns `SettingsPage.healthMonitor.colors`.

- [ ] **Step 2: Add `SettingsPage.healthMonitor`** with title, subtitle, symbol and colour from Global Constraints. Keywords: `"cpu ram memory gpu pressure load usage activity performance system"`. `masterSwitch` stays nil.

- [ ] **Step 3: Write `HealthMonitorSettings`** in the same `Form` style as `FansSettings`, with `@Default(.notchTabs)` so the switch refreshes, and `.watchesSystemUsage()`.
  - **Right now** (heading symbol `waveform.path.ecg`): CPU (`percent`), Memory (`SystemUsageFormat.memory` + " · " + pressure when known), GPU (`percent`, or "Not available" when `gpu == nil` after the first sample). Each value uses `.monospacedDigit()` and the metric colour.
  - Its footer: "Updated every 2 seconds while you're looking at it. Memory is what apps, the system and compressed memory use, like Memory Used in Activity Monitor."
  - **Tab**: `Toggle` "Show Health Monitor tab" bound to `NotchTab.healthMonitor.isShown`/`setShown` and disabled when `!canToggle`. Then a button "Open Health Monitor" (`macwindow` symbol) calling `openNotchUnderMouse(tab: .healthMonitor)`.
  - Its footer: "To move the tab, right-click the tab bar in the notch and drag it. To put Health Monitor on Home, press the pencil on Home, then +."

- [ ] **Step 4: Wire the page in.**
  - `pageBody`: `case .healthMonitor: HealthMonitorSettings()`.
  - Overview: add `.healthMonitor` after `.aiUsage` in the Features `section`, observe `SystemUsageMonitor.shared`, and add `.watchesSystemUsage()` to the Overview's body. `status(of: .healthMonitor)` is `latest?.cpu.map { "CPU \(SystemUsageFormat.percent($0))" }`.

- [ ] **Step 5: Update `CUSTOM_FEATURES.md`** as listed under Files: one row in the table's style, Code `features/HealthMonitor/`, where to find it "Settings › Health Monitor".

- [ ] **Step 6: Build and test**

Run: the Task 2 `xcodebuild` command, then `Scripts/test-health-monitor.sh`
Expected: no build errors; tests exit 0.

---

### Task 5: Install and hand over

- [ ] **Step 1: Install the Release build**

Run: `"Scripts/Install Tisa Dynamic Island.command"`
Expected: it finishes, `/Applications/Tisa Dynamic Island.app` has a new modification time, and the app relaunches.

- [ ] **Step 2: Remove the plan-check build folder** `build/plan-check`.

- [ ] **Step 3: Ask the user to check by eye** (no UI scripting):
  - Settings › Health Monitor shows live numbers, and the tab switch works.
  - The Overview card shows the CPU %.
  - Searching "ram" finds the page.
  - On Home: pencil → + → Health Monitor, then drag and resize the tile through Small, Wide, Portrait, Medium and Large.
  - Clicking the tile opens the tab.
