# Christmas decorations, "How festive" levels: design

Date: 2026-12-08. Status: approved in conversation; waiting for the owner to review this file.
Prototype: https://claude.ai/artifact/PmSjrRXXFpxK9kbfCgxrDL (Christmas Notch Lab). The look,
sprites, timings and motion there are the reference; match them.

## Why
The Christmas lights and falling snow (uncommitted, `ChristmasDecorations.swift`) are good but
plain. The owner wants more character: snow resting on the tiles, a small pixel-art Santa, a
sleigh, a tree. Settings must stay simple: one choice for how festive, not a switch per piece.

## What the owner decided
- Settings › Themes › Christmas has three controls:
  - **Christmas decorations:** Automatic (1 Dec – 6 Jan) / On / Off, as today.
  - **How festive:** Cozy / Festive / Full. Each level adds to the one before.
  - **Light colours:** RGB / Classic / Warm white, as today.
- **Cozy:** lights on the open notch, lights under the closed notch, falling snow (today's app).
- **Festive** adds: snow resting on the top of each Home tile, a pixel tree with gifts, a Santa
  hat on the selected tab, icicles under the closed notch.
- **Full** adds: Santa's visit, the sleigh, a snowman, a snow drift along the open notch's bottom
  edge, and Santa waving goodbye when the notch closes.
- The Snow toggle, the "Lights on the closed notch" toggle, Santa size and the "big flakes in
  front" idea are dropped. Santa is one size (1.25 pt per sprite pixel).
- **Goodbye wave (approach A):** when the notch closes, Santa slides out from behind the closed
  notch's right edge, waves with a "Ho ho!" bubble, and slides back (3.2 s). Chosen over a hover
  peek because hovering opens the notch after 0.3 s, so a hover peek would barely show.
- The right-click Theme menu keeps its single Christmas on/off toggle.

## Approaches considered
1. **One "How festive" picker (chosen).** Three controls in total; levels are easy to read. Cost:
   no picking single pieces.
2. Three themed switches (Lights / Snow / Santa & friends). More control, but "Santa & friends"
   is a big bundle and it is still more to read.
3. No extra settings, everything always on. Simplest, but no way to calm it down.

## The pieces
Timings, sizes and colours come from the prototype.

- **Snow on tiles** (Festive): a bumpy white cap along the top edge of every Home tile, curving
  down over the rounded corners, with a few drips and occasional blue glints. Grows in over about
  1 s after the notch opens. Follows the real tile frames from `HomeGrid`, so it works for any
  layout, size and the Large notch.
- **Tree and gifts** (Festive): pixel tree with a glowing star and twinkling ornaments, standing
  on the cap of the first top-row tile that is fully to the right of the camera. One gift to
  start; Santa adds one per visit, up to five. The count lives in memory (resets on relaunch).
- **Santa hat** (Festive): tiny pixel hat on the selected tab's icon in the tab bar.
- **Icicles** (Festive): still icicles under the closed notch's bottom edge, with the bulbs.
- **Snowman** (Full): on the cap of the rightmost top-row tile; blinks every few seconds.
- **Santa's visit** (Full): a few moments after the notch opens on Home, Santa walks in from the
  notch's right edge along the tops of the top-row tiles (hopping the gaps), crouches to leave a
  gift by the tree, waves with a "Merry Christmas!" bubble, then walks back out. Clicking Santa
  makes him jump and say "Ho ho ho!"; clicking the tree starts a visit if none is running.
- **Sleigh** (Full): Santa's sleigh and two reindeer (the lead one with a glowing red nose) fly
  across the band above the tiles, behind the tab bar, leaving a short sparkle trail. Drawn
  behind the content, like the falling snow. The camera hides it in the middle on its own.
- **Snow drift** (Full): a low drift along the open notch's bottom edge, higher in the corners.
- **Goodbye wave** (Full): see above.

## Where things show
- Snow on tiles, tree, gifts, snowman and Santa's visit: **every tab** (changed by the owner on
  2026-12-08, after trying it on Home only). On Home they follow the grid's tiles; on other tabs
  they rest on the tab's cards (anything styled with `.homeCard()`, skipping cards inside other
  cards). Hidden while Edit Home or Edit Tabs is open.
- Lights, falling snow, drift, sleigh, tab hat: every tab.
- Same full-screen rules as the lights today (hidden when `hideNotchOption == .always` or media
  is playing in full screen).

## Battery rules
- New pieces animate only while the notch is open, except the goodbye wave (3.2 s per close).
- The closed notch adds only still icicles; the bulbs keep their 1.5 s colour step.
- Reduce Motion or Low Power Mode: everything is drawn still; no visit, sleigh or wave.

## Calls made by Claude (owner can change)
- New installs default to **Full** with **RGB** lights.
- Santa visits each time the notch opens on Home, but not again within 2 minutes of the last
  visit, so frequent hover-opens don't repeat him constantly.
- The sleigh flies a few seconds after the notch opens, at most once every 5 minutes.
- The old `christmasSnow` and `christmasClosedLights` keys are removed without migration; that
  work was never released.
- "Right of the camera" uses the closed notch's width, so it also works on Macs without a notch.
  If no top-row tile is right of it, the tree goes on the rightmost top-row tile. If the tree
  and snowman land on the same tile, the tree stands on its left half and the snowman on its
  right; if the tile is too narrow for both, the snowman is left out.

## Left to the builder
- How to get tile frames and the tab icon's position to the decoration layers (preferences or
  passing frames down).
- Sprite storage (string grids like the prototype are fine) and drawing (Canvas, snapped to
  device pixels so the pixel art stays crisp).
- Splitting `ChristmasDecorations.swift` into smaller files if it grows too large.
