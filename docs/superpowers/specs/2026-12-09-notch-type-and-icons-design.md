# Notch letters and icons: premium and easy to read

Date: 2026-12-09
Status: draft, waiting for approval

## Why

The notch's cards are see-through glass over the theme's picture. In places the letters are hard
to read: grey text is too faint, labels are too small (many are 9–10 pt), and over a bright part
of the picture the tab bar, coloured labels and small grey lines disappear. The owner wants every
letter and icon in the notch to look premium and be easy to read at a glance, on every theme,
while still matching each theme.

## What we decided together

- **Look: Rounded.** SF Pro Rounded for all text and numbers in the notch, like iPhone widgets:
  bold titles, big bold numbers, solid icons, labels in normal case ("Notes", not "NOTES") in
  the theme's colour. Picked from mockups against "Clean" (SF Pro, outline icons) and "Badges"
  (coloured icon tiles).
- **Feature name beside the camera.** The open tab's name ("Calendar") sits in the empty space
  right of the camera, before the round buttons. The tab bar itself stays icons only: with 7 tabs
  there is no room for a name inside it.
- **Text on glass is a setting, with three choices**, all of which must be easy to read:
  1. **Frosted** (default): the picture is softly blurred and darkened behind the cards, the tab
     bar, the round buttons and the feature name.
  2. **Strong letters**: the glass stays clear; letters get brighter colours and a stronger
     shadow, with whatever extra dark tint behind text it takes to pass the readability check.
  3. **Dark pills**: clear glass with a small dark pill behind labels and grey lines (today's
     picture-theme look, now available to every see-through glass).
- **Every theme** (all 12) must be readable and must still look like itself.
- **Scope: the whole notch**, open and closed. Not the Settings window.

## Goals

- One small set of text styles used everywhere in the notch, replacing ~30 hand-set sizes.
- Nothing you need to read below 11 pt (one exception below).
- Three text greys instead of ~10.
- One icon style: solid SF Symbols at a weight that matches the text beside them.
- Every text style, on every theme, with every Text-on-glass choice, passes WCAG AA contrast over
  a worst-case bright picture: 4.5:1 for normal text, 3:1 for large text (18 pt and up, or 14 pt
  bold and up).

## Non-goals

- Changing screen layouts or what any feature does.
- The Settings window, Fan Studio window, onboarding and menus.
- The seasonal decorations' look and their frame rate (a separate performance fix).

## Anti-goals (a failure even if it "works")

- Any text that ends up smaller or fainter than today.
- Anything cut off, overlapping or overflowing on the **Standard** notch (640 × 190) or the Large
  one (720 × 220), or under the camera on any MacBook.
- New work on the main thread every frame. The open notch is already close to the 120 Hz budget
  (see the 2026-12-09 profiling: the decorations and hover hit-testing); this change must not add
  to it.
- Every theme ending up the same grey: the theme's colour must still lead.

## Constraints

- macOS 15 deployment target; Swift 5 mode.
- Open notch content area is small: 190–220 pt tall including the header. Bigger letters mean
  some lists show one row less and scroll sooner; some Home tiles may drop a minor line. Accepted.
- Khmer text (lunar dates, holidays) has no rounded Khmer font; it falls back to the system
  Khmer font. That is fine; it must just keep the same size and colour rules.
- On macOS 26+ the tab bar and round buttons use the system Liquid Glass (`tisaGlass`, native);
  older macOS uses the hand-drawn `DrawnGlass`.
- The theme picture can be a still image, a Live Photo or a looping video (`NotchBackdrop`,
  `ThemeMotionPlayer`). Frosted must work over all three.

## How it works today (for the builder)

- `ContentView` already applies `.fontDesign(notchTheme.fontDesign)` to the open notch; only the
  cartoon themes (Animal City, Candy Pop, Football Legend) return `.rounded`.
- `HomeStyle` (TisaHomeView.swift) holds a few greys and colours; `HomeLabel` is the uppercase
  section label; `HomePillButtonStyle` the shared pill button.
- `Ink` (HomeInk.swift) makes text readable on the picture themes only (`usesPicture`): per-text
  dark pills (`ink`), dark plates behind lists (`inkPlate`), darker rows (`Ink.rowFill`), and per-
  feature icon colours when Settings › Themes › Colour icons is on.
- `HomeCardModifier` (`.homeCard()`) draws every card: dark glowing glass, plain dark, or
  see-through glass (crystal / liquid / smoky) when `theme.effectiveGlass` is non-nil.
- Settings › Themes › Card glass (`cardGlassChoice`): Automatic, Crystal, Smoky, Liquid,
  Dark glow (Dark glow = not see-through).
- Font calls today: Home ~134, Fans views ~87 (most are the Fan Studio window, out of scope),
  Calendar ~49, Photo Booth ~31, AI Usage ~17, Live activities ~19, others a handful each.

## Approaches considered

- **A. One shared style kit, then every screen moved onto it — chosen.** One place defines the
  text styles, greys, icon rules, the readable-theme-colour helper and the three Text-on-glass
  surfaces; every notch screen is then moved onto it. Most work (~40 files) but the result is
  consistent, and new screens get it for free. Turning `.rounded` on for every theme through the
  existing `fontDesign` hook catches anything missed.
- B. Global switches only (rounded everywhere, bump the smallest sizes, swap greys in place).
  Fast, but leaves ~30 sizes and ~10 greys and one-off readability fixes: not clean.
- C. Redesign each screen's layout too. Too big, risks breaking features; not what was asked.

## The design

### Text styles

One type for the roles below, all SF Pro Rounded, digits monospaced where they change
(times, counts, percentages, temperatures):

| Role | Use | Size / weight (starting point) |
|---|---|---|
| display | hero numbers (temperature, big percentage, clock) | 30 bold |
| title | card titles, the picked date, the feature name | 14.5–15 bold |
| headline | names in rows (note title, app name, provider) | 12.5 semibold |
| body | ordinary text in rows | 12.5 medium |
| label | section labels ("Notes", "Fans") in the theme colour | 11 bold |
| caption | secondary lines, times, "Resets in…" | 11 medium |

Sizes may move by up to ±1 pt where a screen needs it to fit, but the role names stay. Minimum
11 pt for anything to be read. The one exception: the month grid's lunar day may shrink to 10 pt
when a cell is too narrow (it already uses a minimum scale factor).

### Greys

Three levels for text on any surface: primary (white), secondary, tertiary. Starting points
white 100 % / 80 % / 64 %; tune so each passes the contrast check. No text below the tertiary
level.

### Theme colour that stays readable

A helper takes the theme's accent (or the custom/system accent on Classic) and lightens it
toward white just enough to reach the contrast target against the darkest-case surface it sits
on. Labels, label icons and tinted row icons use it. Bright accents (white Bianconeri, yellow
Football Legend) pass as they are; darker ones (Galaxy violet) get lightened. The selected tab
pill keeps the solid accent with `HomeStyle.onAccent` for its icon.

### Icons

Solid SF Symbols (the `.fill` variant where one exists) everywhere in the notch, at the weight of
the text next to them: tab bar 13 pt, round header buttons 12 pt, label and row icons ~10.5 pt.
Colour follows the text role they sit beside; with Colour icons on, each feature keeps its own
colour (`Ink.tab`), passed through the readable-colour helper.

### Feature name beside the camera

The open tab's name, title style, on the same surface as the round buttons, left-aligned in the
space right of the camera. It hides when that space is too narrow for it (small notch, long
name), never overlapping the camera or the buttons.

### Text on glass

- New setting `textOnGlass`: Frosted (default), Strong letters, Dark pills.
- Settings › Themes, directly under Card glass, segmented, with a one-line description of the
  choice (like Card glass's). Shown only when the cards are see-through (`effectiveGlass` non-nil);
  with Dark glow or Classic the cards are already dark and the row is hidden.
- It applies to everything that sits on the picture: cards, list rows, the tab bar, the round
  buttons and the feature name.
- Frosted must blur live video and Live Photos as well as still art, without new main-thread work
  per frame (a system material or GPU blur; a still picture can be blurred once and reused).
- Dark pills replaces today's `usesPicture`-only Ink pills: Ink's pills, plates and darker rows
  turn on for any see-through glass when Dark pills is chosen.
- Colour icons (today shown only for picture themes) shows whenever the cards are see-through.

### Readability check (acceptance)

Before the app is changed, extend the mockup renderer used in brainstorming
(`scratchpad/mock/Mock.swift`, to be moved into `Scripts/`) into a check that, for each Text-on-
glass choice × each of the 12 themes (with its own art, plus a worst-case bright test picture),
renders the text styles over the real surface and measures the contrast between each text colour
and the composited pixels under it. Every pair must pass WCAG AA as stated in Goals. The same
check is rerun after the app is changed, against screenshots of the real notch where possible.

## Scope: screens to move onto the kit

Header (tab bar, round buttons, feature name) · Home (all widget sizes: compact, portrait, stacks,
gallery) · Apps · AI Usage · Fans tab · Downloads · Calendar (month, day card, note editor,
routine editor, routine popout) · Clipboard · Shelf · Photo Booth · Edit Tabs · closed notch
(music live activity, volume/brightness/battery indicators, download progress, sneak peeks).

## Calls made by Claude (check these)

- Normal-case labels in the theme colour, 11 pt bold, replacing `HomeLabel`'s uppercase style.
- Rounded also applies to the closed notch, not only the open one.
- Frosted is the default for Text on glass.
- The Text-on-glass row is hidden (not just disabled) with Dark glow and Classic.
- Colour icons becomes available for every see-through glass, not only picture themes.
- If macOS "Reduce transparency" is on, surfaces use their darkest variant whatever the choice.
- The month grid's lunar day may go down to 10 pt as the only exception to the 11 pt minimum.
- The feature name shows on every page, Home included ("Home"), so the header reads the same
  everywhere.
- In the readability check, a theme whose art can't be rendered offline is checked against a
  screenshot of its open notch instead; the worst-case bright picture is always checked.

## Left to the builder

Exact sizes within each role after fit checks on both notch sizes; which SF Symbol fits each
spot; how Frosted is implemented; the kit's file layout and names; the order of the passes
(suggested: kit + check, header and tab bar, Home, each tab, editors, closed notch); keeping or
retiring `HomeStyle`, `HomeLabel` and `Ink` names once nothing uses the old ones.
