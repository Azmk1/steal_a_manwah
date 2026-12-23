# Character reference sheets - Steal a Manhwa Pack

One house-style reference sheet for every character: **55 unit cards** (`p1-01` .. `p6-10`) and
**6 guardians** (`g1` .. `g6`). Each sheet is rendered from the character's own built model, not
drawn by hand, and comes as a PNG plus a Markdown twin with the same text block.

## The house style (one sheet = these seven blocks)

1. **Header** - name, what it is, one-line purpose, version.
2. **One canvas, all views** - front, 3/4, side and back at the same scale on the same ground line.
3. **Silhouette strip** - the same four views as solid black shapes at thumbnail size.
4. **Palette** - 4 to 6 swatches with hex codes, each with a note on where it goes.
5. **Hard numbers** - height in studs, shoulder width, head size, part count, joint count, clip list with lengths.
6. **Do and don't** - three concrete lines each.
7. **Build checklist** - what to verify after the model is built.

If the spec and the built model disagree, the sheet says so in an amber **Spec vs model** box and the
same item is listed in [MISMATCHES.md](MISMATCHES.md). Nothing is silently resolved.

## One command makes a sheet

```bash
python3 refsheets/make_refsheet.py p1-01          # one unit card  -> refsheets/out/p1-01_refsheet.png + p1-01.md
python3 refsheets/make_refsheet.py g3             # one guardian   -> refsheets/out/g3_refsheet.png + g3.md
python3 refsheets/make_refsheet.py p1-01 g3 p6-09 # several ids
python3 refsheets/make_refsheet.py --all --jobs 3 # all 61 + MISMATCHES.md + out/contact_sheet.png
python3 refsheets/make_refsheet.py --spec blender/specs/p7-01.json --kind unit   # a brand-new character
python3 refsheets/make_refsheet.py --mismatches   # rewrite MISMATCHES.md from the cache index
python3 refsheets/make_refsheet.py --contact      # rewrite out/contact_sheet.png from the cache index
```

For an existing id the command finds the spec (`blender/specs/<id>.json` or
`blender/guardians/specs/<gid>.json`), builds the model into a cache with the repo's own builder
(`blender/build_unit.py` / `blender/guardians/build_guardian.py`, `--no-render`), renders the four
views headless with Blender, and lays out the PNG and MD with Pillow. Nothing under `blender/` is
edited or written; all build output stays in `refsheets/.cache/` (gitignored).

## Requirements

- **Python 3** with **Pillow** (`pip install pillow`). Fonts: Poppins (OFL) in `refsheets/fonts/`.
- **Blender 4.5.18 LTS** (headless). Lookup order: `--blender <path>`, `$REFSHEET_BLENDER`,
  `<repo>/blender/blender` (installed by `bash blender/install_blender.sh`), then
  `<workspace>/.cache/blender/blender`.
- Cache location: `--cache <dir>`, `$REFSHEET_CACHE`, or `refsheets/.cache` (default).

## Files

| Path | What it is |
| --- | --- |
| `refsheet_template.py` | The house-style template: `SheetData` + Pillow layout (`render_png`) + Markdown twin (`render_markdown`). Reuse it unchanged for any character. |
| `refsheet_views.py` | Runs inside headless Blender: opens the built `.blend` in rest pose, renders front / 3/4 / side / back on a transparent background at one fixed orthographic scale, writes `metrics.json` (measured bbox, parts, bones, triangles, used material keys). |
| `refsheet_specs.py` | Turns spec + `metrics.json` + clips + asset ids into `SheetData`: palette, hard numbers, do/don't, checklist, mismatch checks. Pure Python. |
| `make_refsheet.py` | The one-command CLI. Also writes `MISMATCHES.md` and `out/contact_sheet.png` with `--all`. |
| `fonts/` | Poppins Regular / SemiBold / Bold / ExtraBold + `OFL.txt`. |
| `out/<id>_refsheet.png` | The 1680 px wide reference sheet (61 files). |
| `out/<id>.md` | The same text block in Markdown (61 files). |
| `out/contact_sheet.png` | All 61 sheets on one page, with a mismatch count on flagged cards. |
| `MISMATCHES.md` | Every spec-vs-model disagreement found while rendering, grouped, with a cross-file note. |
| `.cache/` | Gitignored build cache: `models/`, `views/`, `logs/`, `index.json`. |

## How the views and numbers are made

- Views are **Cycles CPU** renders of the built `.blend` in rest pose (action cleared, pose bones at
  identity) showing the 16 R15 body meshes and their `Acc_*` accessory meshes, 336 x 420 px, 10 samples,
  transparent film, key/fill/rim lights that orbit with the camera.
  Unit sheets use a 5.8-stud orthographic vertical span (72.4 px per stud); guardian sheets use 8.1 studs
  (51.9 px per stud). The 3/4 view is at 35 degrees and the side view at 90 degrees, both from the
  character's right, so the character turns toward the right edge in those two tiles.
- The **ground line** is the exact feet row computed from the camera math (`ground_y_px` in
  `metrics.json`) and drawn across all four tiles at once.
- The **silhouette strip** is the alpha channel of the same renders, thresholded and scaled to about
  98 px tall, filled solid black. No second render.
- **Hard numbers** are measured from the built mesh bounding boxes and the rig (`metrics.json`), and the
  clip list comes from the build's `.clips.json`: R15 body height (15 body parts, feet at y = 0; 5.46 studs
  for units, 7.64 for guardians at 1.4x) plus the overall bounding box with `Acc_*` accessories, shoulder
  width (outer edge of LeftUpperArm to outer edge of RightUpperArm), head size W x H x D (Head part with hair
  and extras), parts (16 R15 body parts), joints (15 bones), clips (`idle` 1 s, `walk` 0.9 s, `run` 0.6 s),
  triangles. All `Acc_*` accessory meshes are included in the triangle count.

## How mismatches are checked

`refsheet_specs.py` compares the spec with what the model really carries (`metrics.json` lists the
material keys with faces on the mesh):

- Unit: a `hair.highlight` colour that the hair builder never draws (`hair_hi` has no faces); `face.lip` set
  on a `calm` / `tough` face without lip faces; `face.blush` on a non-bright face; `glow.buckle` requested
  when a skirt replaces the belt; `glow.chest` requested on a style that cannot draw a chest gem; a title
  that says "round glasses" while `extras.glasses.shape` is not `round`; R15 body height that differs from
  5.4572 studs or feet that are not at y = 0.
- Guardian: spec `glow` / `glow2` colours with no faces on the mesh; R15 body height that differs from
  7.6401 studs (1.4x) or feet that are not at y = 0; triangle count differing from
  `blender/guardians/asset_ids.json`.
- `tools/unitpipe/check_spec_match.mjs` (run by `devtools/verify.sh`) also checks every card's built model
  (from `blender/model_build_facts.json`) against its spec colours (hair, skin, outfit, glow) and its
  accessory list.
- Cross-file notes that are not one character's model mismatch are listed at the end of `MISMATCHES.md`
  (for example the pack p2 / p3 naming difference between `UNITS.md` and `GUARDIANS.md`).

## Adding a new character

1. Add the spec JSON (unit: `blender/specs/<id>.json`, guardian: `blender/guardians/specs/<gid>.json`).
2. Run `python3 refsheets/make_refsheet.py <id>`.
3. If the sheet shows a **Spec vs model** box, fix the spec or the builder and run the command again.

Manhwa titles appear on the sheets as plain text only. No covers, logos or official art were used.
