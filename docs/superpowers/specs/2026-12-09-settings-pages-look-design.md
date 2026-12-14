# Settings pages in the Themes look — design (short)

Approved by the owner on 2026-12-09 ("yes do it all").

## Intent

After Settings › Themes was grouped and given icons, the owner wants every other settings page "perfect like this". Those pages are already macOS grouped forms (boxes, controls lined up on the right), but their rows are plain text, their headings are large bold words, and options that depend on another look like main options.

## Goals

- Every main option on the 17 pages other than Themes and Overview (General, Appearance, Home & Tabs, HUDs, Music, Calendar, Khmer Calendar, Shelf, Clipboard, Downloads, Photo Booth, Fans, AI Usage, Battery, Shortcuts, Advanced, About) gets a coloured icon square in the Themes style.
- Options that only matter when another is on sit indented under it with a small grey symbol, as on Themes.
- Section headings use the Themes style: a symbol and small capitals, with any "Beta" / "Coming soon" badge kept.
- Buttons get a small symbol inside them.
- Icon colours come from one fixed set, picked by what a row is about, so pages don't turn into a rainbow.

## Non-goals and anti-goals

- No setting is removed, renamed, reordered across sections or changes behaviour; enable/disable conditions stay.
- Translations must keep working: labels keep their localization keys (the app ships 15 languages).
- The pages stay macOS forms (Approach 1); Overview and Themes are not rebuilt.

## Approaches

1. **Keep the forms, add the Themes look** (picked): shared label, sub-label and heading views used in each form's rows. About 95% of the look, little risk.
2. Rebuild every page with the Themes page's own boxes: exact match, but rewrites about 2,400 lines of settings and risks breaking controls (shortcut recorders, steppers, lists).

## Builder's calls

- Icon squares are 22 pt in form rows (the sidebar's size); Themes keeps its 24 pt.
- Home & Tabs' tab rows and Calendar's calendar rows take their colour from the feature's sidebar colour and from each calendar's own colour.
- Data rows (routine list, custom visualizer list, AI provider logos, music slot editor) keep their own look.
- Exact symbols and which rows count as sub-options are the builder's choice.
