# Halloween decorations: design

Date: 2026-12-08. Status: approved in conversation; waiting for the owner to review this file.
Prototype: https://claude.ai/artifact/6TtzKitMpmYY4cz8RKJ7NT (Halloween Notch Lab), saved beside
this file as `2026-12-08-halloween-notch-lab.html`. Its look, sprites, timings and motion are the
reference; match them.
Builds on: `2026-12-08-christmas-festive-levels-design.md` (same structure, battery rules and
Home-layout rules).

## Why
The owner loved the Christmas decorations and wants the same for Halloween: cute, playful pixel
art on the notch, with settings as simple as Christmas.

## What the owner decided
- **Cute, not creepy:** chubby ghost, smiling jack-o'-lantern, round-eyed bats, friendly witch,
  in the same pixel style as Santa.
- Settings › Themes gets a **Halloween** section beside Christmas, with three controls:
  - **Halloween decorations:** Automatic (24 Oct – 1 Nov) / On / Off.
  - **How spooky:** Cozy / Spooky / Full. Each level adds to the one before.
  - **Light colours:** Pumpkin (orange, twinkling) / Party (orange, purple and green, cycling) /
    Candle (warm, flickering).
- **Cozy:** pumpkin lights on the open notch and under the closed notch (tiny pumpkin bulbs with
  a green stem, on a dark purple wire), and autumn leaves drifting down behind the tiles.
- **Spooky** adds: cobwebs in a top corner of every Home tile (alternating left and right), a
  jack-o'-lantern with a flickering candle on the first tile right of the camera with candy
  beside it (one to start, one more per ghost visit, up to five), a witch hat on the selected
  tab, and a web drape under the closed notch (still).
- **Full** adds: the ghost's visit, the witch with three bats flying behind the tab bar, a black
  cat on the rightmost tile (blinks, flicks its tail), fog drifting along the open notch's
  bottom edge, and a spider that drops down on its thread from the closed notch as it closes,
  says "Boo!", and climbs back up.
- **Christmas and Halloween never show together (approach A):** choosing On for one sets the
  other back to Automatic if it was On, and an On season hides the other season's Automatic.
  Their Automatic dates don't overlap.
- The right-click Theme menu gets a "Halloween Decorations" on/off item next to Christmas.

## Approaches considered
- **A (chosen):** a separate Halloween section; On for one season turns the other's On back to
  Automatic. Smallest change; the Christmas settings stay as approved.
- B: one "Seasonal decorations: Automatic / Christmas / Halloween / Off" setting. Tidier for
  more seasons later, but reworks the Christmas settings again.

## The pieces
Timings, sizes and colours come from the prototype. Same rules as Christmas wherever a piece has
a Christmas counterpart:
- **Ghost visit** (like Santa's): floats in from the notch's right edge along the tile tops at
  30 pt/s, bobbing gently (no hops; it floats over the gaps), dips to leave a candy by the
  pumpkin, says "Boo!" with an open mouth and a little bounce, floats back out. Slightly
  see-through (95 %). Click it to make it shiver and say "Boo!"; click the pumpkin to call it.
  At most every 2 minutes, a moment after Home appears in the open notch.
- **Witch** (like the sleigh): crosses the band above the tiles behind the tab bar in 7 s on the
  same path, three bats flapping behind her, a purple and green sparkle trail. At most every 5
  minutes, about 3 s after the notch opens.
- **Spider drop** (like the goodbye wave): 3.2 s from 0.35 s after the notch closes; drops 15 pt
  with a little overshoot over 0.6 s, wiggles its legs, "Boo!" bubble to its right, climbs back
  over the last 0.6 s. Hangs from about 70 % along the closed notch's width.
- **Cobwebs** (like snow on tiles): spokes and three sagging rings, white at 50 %, up to 28 pt,
  growing in over about 1 s as the notch opens.
- **Fog** (like the drift): soft lilac wisps drifting slowly along the bottom edge.
- **Leaves** (like falling snow): about 28 small leaves in orange, red, gold and brown, swaying
  and turning as they fall.

## Where things show and battery rules
Exactly as Christmas: cobwebs, pumpkin, candy, cat and ghost on **every tab** (changed by the
owner on 2026-12-08 for Christmas, applied here too): on Home they follow the grid's tiles, on
other tabs they rest on the tab's outer cards; hidden while Edit Home or Edit Tabs is open; new pieces move only while the notch is open, except the 3.2 s spider
drop; the closed-notch bulbs change every 1.5 s and the web drape never moves; Reduce Motion or
Low Power Mode draws everything still and starts no visit, flight or drop.

## Calls made by Claude (owner can change)
- New installs default to **Full** with **Pumpkin** lights.
- The code Christmas and Halloween share (pixel sprites, speech bubbles, placement on tiles,
  visit and flight timing, cooldowns, the scene that remembers gifts and candy) is pulled out of
  the Christmas files into season-neutral names, so Halloween reuses it instead of copying it.
  Christmas behaves exactly as before.
- Gifts and candy are counted separately; both reset on relaunch.

## Left to the builder
- How far to generalise the Home layer, lights and backdrop views versus a Halloween file per
  piece; prefer sharing the logic and keeping drawing code per season.
