# Khmer New Year decorations: design

Date: 2026-12-08. Status: prototype approved by the owner ("yes i like").
Prototype: https://claude.ai/artifact/SdFfVb8q6He5jBFdaQ6gfN (Khmer New Year Notch Lab), saved beside
this file as `2026-12-08-khmer-new-year-notch-lab.html`. Its look, sprites, timings and motion are
the reference; match them.
Builds on: the Christmas and Halloween designs (same structure, battery rules and card rules).

## Why
The owner's concept: celebrate Khmer New Year (Choul Chnam Thmey) in nostalgic 16-bit pixel art,
with a boy and a girl in traditional Khmer clothing playing ចោលឈូង (Chol Chhoung), a Khmer pagoda,
sugar palms, festival decorations and the village. Palette: gold, maroon, purple, green, sky blue.
Mood: joyful, nostalgic, playful. Message: keeping Khmer traditions alive through modern digital art.

## What the owner decided
- A third season beside Christmas and Halloween, with the same three controls in Settings › Themes:
  - **Khmer New Year decorations:** Automatic (12–17 April) / On / Off.
  - **How festive:** Cozy / Festive / Full. Each level adds to the one before.
  - **Light colours:** Festival (the five palette colours, cycling) / Gold (twinkling) / Lotus
    (pink and white).
- **Cozy:** festival lights on the open notch and under the closed one, rumdul flowers drifting
  down behind the cards.
- **Festive** adds: colourful triangle flags strung along the top of every card, a small Khmer
  pagoda with a gold roof on the first card right of the camera with sand stupas (ភ្នំខ្សាច់) beside
  it (one to start, one more per visit, up to five), a krama-check bow on the selected tab, and
  flags hanging under the closed notch (still).
- **Full** adds: the children's visit, a Khmer kite (ខ្លែងឯក) flying behind the tab bar, a sugar
  palm, a low silhouette of the village and palms along the bottom edge, and the girl waving
  goodbye from behind the notch as it closes.
- Speech bubbles are in Khmer: "សួស្តីឆ្នាំថ្មី!" (Happy New Year) and "ជយោ!" (cheers). Settings stay
  in English like the rest of the app.
- Only one season ever shows: On for any season sets every other season's On back to Automatic,
  and an On season hides the others' Automatic. The Theme menu gets "Khmer New Year Decorations".

## Approaches considered
- **A (chosen):** a third season on the shared season code, its own section in Settings. Matches
  Christmas and Halloween; the owner already knows how it works.
- B: one "Seasonal decorations" picker for all three seasons. Tidier, but reworks two approved
  settings sections again.

## The pieces
Timings, sizes and colours come from the prototype.
- **Children's visit** (like Santa's): the girl leads and the boy follows, walking in from the
  notch's right edge along the card tops at 30 pt/s, hopping the gaps. They stop right of the
  pagoda; the girl crouches to add a sand stupa (0.45 s in), they toss the chhoung (a red knotted
  ball with gold and green tails) back and forth four times, 0.7 s each, arcing 16 pt high, the
  thrower's arms up at the start of each throw and the catcher's at the end; then both wave in turn
  with a "សួស្តីឆ្នាំថ្មី!" bubble beside them, level with their heads, for 1.8 s, and walk back out. 5.4 s at the stop.
  Click a child: they jump and say "ជយោ!". Click the pagoda: call them. At most every 2 minutes.
- **Kite** (like the sleigh): a khleng ek with its bow and two waving tails crossing above the
  cards in 7 s, at most every 5 minutes, about 3 s after the notch opens.
- **Goodbye** (like Santa's wave): the girl slides out from behind the closed notch's right side,
  waves, says "សួស្តីឆ្នាំថ្មី!" and slides back, 3.2 s.
- **Flags on cards** (like the snow caps): a slightly sagging string along each card's top edge
  with little triangle flags in the five palette colours; they drop in over about 1 s.
- **Village** (like the drift): palms, stilt houses and a pagoda spire as a lilac-purple silhouette
  with a soft gold glow along the open notch's bottom edge; it rises in once and stays still.
- **Petals** (like the snow): about 26 small six-petal rumdul flowers in cream, gold, white and
  pink, turning slowly as they fall.

## Where things show and battery rules
Exactly as Christmas and Halloween: the flags, pagoda, stupas, palm and children rest on every
tab's outer cards and hide while Edit Home or Edit Tabs is open; new pieces move only while the
notch is open, except the 3.2 s goodbye; the closed bulbs step every 1.5 s and the hanging flags
never move; Reduce Motion or Low Power Mode draws everything still and starts no visit, flight or
goodbye.

## Calls made by Claude (owner can change)
- New installs default to **Full** with **Festival** lights.
- Automatic runs 12–17 April every year, covering the New Year starting on the 13th or the 14th.
- In the app the two children walk 24 pt apart and stop where the shared visit rules put any
  visitor; then each steps the least it can so both stand on a card, never over a gap, squeezing
  up (down to 6 pt apart) when the room between the pagoda and the palm is tight.
- Their bubbles sit beside them, level with their heads like Santa's, rather than above them as in
  the prototype: above them would run past the top of the screen in the app's real layout.
- Bubbles grow taller to fit Khmer script; Latin bubbles stay as they are.

## Left to the builder
- How to generalise the two-season code to three: prefer one value holding all three modes.
