---
name: reference-sheet-first
description: Write a reference sheet and get owner approval before any model, animation, prop or screen work. Use when a task starts a new character unit, guardian, prop, animation clip, HUD panel, screen or visual change in Steal a Manhwa Pack.
---

# Reference sheet first

The reference sheet is the cheap checkpoint before the expensive work. No model, animation,
prop or screen starts before the owner approves the sheet. A sheet is a source of truth, not
decoration: the build, the tests and the report point back to it.

## When to use

- A new unit, guardian, helper or prop model.
- A new animation clip or a big change to an existing one.
- A new HUD panel, screen, prompt, billboard or touch control.
- A restyle or palette change to an existing asset or screen.
- Any task where the owner says "make it look like ...".

## Inputs to read first

- `docs/ROBLOX_PLAYBOOK.md` sections 4 and 5 (UI rules, ART rules).
- `AGENTS.md` rules 1 and 6, and the facts about plain-text titles.
- Existing values: `devtools/gui/GuiTheme.luau` (palette, fonts, sizes),
  `devtools/layout/ReplicatedStorage.GuiLayout.luau` (safe bounds, touch targets),
  `blender/r15_spec.py` (R15 sizes), `hatch/README.md`, `refsheets/README.md`.
- For a character: `refsheets/out/<id>.md` and `refsheets/out/<id>_refsheet.png`.
- For a screen: `docs/PHONE_LAYOUT.md` and the current screen source.

## Steps

1. Pick the sheet type: character (`refsheets/make_refsheet.py`) or screen/prop (same seven
   blocks in a Markdown file under `refsheets/out/` or the task's docs folder).
2. Fill all seven blocks of the house style:
   1. **Header** - name, what it is, one-line purpose, version.
   2. **Views** - front, 3/4, side and back on one canvas at the same scale and ground line.
      For a screen, show the states (default, pressed/disabled, open/closed, phone and wide).
   3. **Silhouette** - the shape as solid black at thumbnail size; write one sentence saying
      what it reads as.
   4. **Palette** - 4 to 6 swatches with hex codes and the role of each color. UI baseline:
      navy `#051428`, mid navy `#0a1932`, cyan `#00d4ff`, blue `#1e90ff`, purple `#a855f7`,
      red `#ff465a`. Body font is Rajdhani (family `12187375422`), headings are Michroma.
   5. **Hard numbers** - exact sizes in studs for 3D work (1 Blender unit = 1 stud ≈ 28 cm;
      R15 body height 5.4572 studs for units, 7.6401 studs for guardians, feet at y = 0; 16 R15
      parts, 15 joints), or design pixels for UI (390 x 844 first, 320 x 568 second, safe
      bounds, touch target >= 44 px, text >= 12 px).
   6. **Do and don't** - three concrete lines each, with examples of what to avoid.
   7. **Build checklist** - what to verify after the build.
3. For characters run `python3 refsheets/make_refsheet.py <id>` (or `--all --jobs 3`). Read the
   rendered PNG and the Markdown twin; fix the spec or the builder and rerun if the sheet shows
   a **Spec vs model** box. List the mismatch in `refsheets/MISMATCHES.md`; never resolve it
   silently.
4. For screens and props, put the numbers into the pure source (`GuiTheme`, `GuiLayout` or the
   Blender spec JSON) before any layout or mesh code.
5. Give the owner the sheet and the one-line approval question. Stop and wait. Record the
   approval (date, owner, sheet path) in the task notes or commit message.
6. After approval, build. If the build must differ from the sheet, stop and ask for an updated
   sheet; do not drift.

## Checks

- All seven blocks are present and no field is left undecided or says "similar to".
- Front, 3/4, side and back views exist (or UI states exist) and share one scale.
- The silhouette has a written test sentence.
- Every color has a hex code and a role; UI values match `GuiTheme`.
- Sizes are exact numbers in studs or design pixels; R15 heights and feet at y = 0 are stated.
- Do/don't lists exist and name real examples to avoid.
- Titles are plain text only. No cover art, logos, character likeness or scanned panels.
- `refsheets/MISMATCHES.md` lists any spec vs model disagreement.
- Owner approval is recorded before any build or screen code began.

## Common mistakes

- Starting the model, mesh, clip or HUD code first and writing the sheet afterwards.
- Treating `promo/gui/*.png` mockups as measurements; they are layout intent only.
- Copying a palette or size from memory instead of `GuiTheme` and `GuiLayout`.
- Using meters or arbitrary units instead of studs.
- Drawing a real manhwa cover, logo or character likeness, or rendering a title as an image.
- Silent drift: changing a height, color or layout number in code without updating the sheet.
- Calling the sheet "approved" because nobody objected.
