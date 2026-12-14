# Health Monitor as a full feature — design

Date: 2026-12-10. Size: small project (short design).

## Why

Health Monitor (CPU load, RAM used/total and pressure, GPU use) was added as a notch tab and a
sparkle-menu item. The user looked for it in Settings and it wasn't there. They want it to be "one
feature like the others": the same places Fans and AI Usage have — a Settings page, an Overview
card, and a Home tile you add, drag and resize.

## What exists today

- `NotchTab.healthMonitor` / `NotchViews.healthMonitor`: the tab, already in Edit Tabs (drag to
  reorder) and in Settings › Home & Tabs (a switch).
- `HealthMonitorView`: three cards with a one-minute line chart each. It owns a private
  `SystemUsageSampler` loop (every 2 s, 30 samples) that only runs while the tab is on screen.
- No `SettingsPage`, no Overview card, no `HomeWidget`.

## Goals

1. **Settings page** `SettingsPage.healthMonitor`, in Features after AI Usage, before Battery.
   - Title "Health Monitor", symbol `waveform.path.ecg`, subtitle "CPU, memory and GPU use, live".
   - Its own green-teal tile colour, distinct from Battery's green. Settings › Home & Tabs uses
     the same colour for the tab row (replacing `SettingsTint.green`).
   - Search keywords: cpu ram memory gpu pressure load usage activity performance system.
   - **Right now** section: CPU %, Memory "11.2 of 16 GiB" plus pressure, GPU % (or
     "Not available"). Numbers update every 2 s while the page is open.
   - **Tab** section: "Show Health Monitor tab" switch (same rules as the Home & Tabs switch,
     disabled when the bar is full) and an "Open Health Monitor" button that opens the notch on
     the tab. A footer points to Edit Tabs for reordering and to Edit Home for the tile.
2. **Overview card** in the Features grid; its status pill shows the live CPU %.
3. **Home tile** `HomeWidget.healthMonitor`: title "Health Monitor", symbol
   `waveform.path.ecg`, summary "CPU, memory and GPU use". It appears in Edit Home's + list
   and can be dragged and resized like Fans and AI Usage.
   - Sizes: Small, Wide, Portrait, Medium, Large. Default size: Wide.
   - Small: CPU % big, labelled CPU.
   - Wide: CPU, RAM and GPU % side by side.
   - Portrait: the three readings stacked, each with a thin bar.
   - Medium / Large: the three readings with their one-minute lines, RAM as used of total.
   - Tapping the tile opens the Health Monitor tab, as Fans' tile opens Fans.
4. **One shared monitor.** A `SystemUsageMonitor` (`@MainActor`, `ObservableObject`, shared)
   replaces the per-view loop. It samples every 2 s only while something showing it is on screen
   (the tab, a Home tile, the Settings page or the Overview), keeps the last 30 samples, and
   stops when the last viewer goes away. The tab, tiles and Settings all read the same numbers
   and the same history, so a tile and the tab never disagree.

## Non-goals

- Not added to the default Home layout; existing layouts are untouched.
- No master on/off switch (Fans and AI Usage have none); the tab switch and the tile are enough.
- No alerts, menu-bar readout, per-app CPU, or history longer than a minute.

## Anti-goals

- Sampling while nothing shows Health Monitor (the closed notch must stay at ~0.5% CPU).
- Changing how the existing tab looks beyond switching it to the shared monitor.

## Approaches

- **Settings page only.** Smallest, but no tile to drag — not what the user asked for.
- **Settings page + Home tile (picked by the user).** Matches Fans and AI Usage.

For the numbers:

- Each view runs its own sampler (as today): two copies of the work when a tile and Settings
  are both open, and their charts disagree.
- **Shared monitor that runs only while watched (chosen):** one sampler, one history, no cost when
  hidden.
- Always-on background sampler: simplest, but costs power with the notch closed.

## Left to the builder

- Exact layout, fonts and spacing of each tile size, following the Fans and AI Usage tiles.
- How viewers register with the monitor (e.g. `.task` that holds a watch token).
- Whether the tile glows `HomeStyle.alert` when memory pressure is Critical (suggested: yes).
- Verify with a Release build; visual checks are done by the user, not by scripting the UI.
