# UI wiring round 2 renders (0.82.0)

Mock-ups drawn with Pillow from the real `assets/ui_v81` PNGs at the wired layout sizes, 390 × 844.
They are not Roblox engine frames; no Studio run and no phone run. Design and images only:
no 3D parts, `Place1.rbxl` is not edited here, nothing is published.

Locked rules: navy glass palette (#051428 to #0a1932, cyan #00d4ff, blue #1e90ff), Montserrat,
sentence case, real manhwa titles are plain text only, free packs only, no PvP, version labels
0.0.0, standard R15 rigs. Round 2 adds no new wording.

## Files

| File | What it shows |
| --- | --- |
| `01_units_390x844.png` .. `06_leaderboard_390x844.png` | the six panels, re-rendered from the V82 wired HUD |
| `07_toast_390x844.png` | toast: `panel_frame` behind the text over the top bar (panel_frame + chip), goal card (list_item + bar art) |
| `08_result_popup_390x844.png` | hatch result pop-up: `panel_frame`, `panel_header`, `accent_bar` rule and rarity bars, `chip` + pack icon, `list_item` cards, primary OK button |
| `09_world_billboard_390x844.png` | world signs: gate banner (panel_frame + lock tile + accent bars), gate speed prompt (chip + speed icon), altar sign (rebirth tile), plot board (units tile + accent rule), speed ring label (speed tile + bar_track / bar_fill) |
| `contact_sheet_after_390x844.png` | all nine pieces after wiring, 3 × 3 |
| `contact_sheet_before_after_390x844.png` | toast, result pop-up and world signs: vector look (before) on top, art (after) below |
| `wire_report.txt` | per-piece text, image, button and unknown-art counts, 360 wide check, gates |

The before row is the round 1 vector look (rounded navy frame, flat stroke, glyph text, no art).
The six panels are the same painter output as `promo/ui_wire_v81/` (round 2 did not change them).

## Gates in `wire_report.txt`

- `panels=6 extras=3 at 390x844`, `failures=0`, `min_text_px=13`, `version=0.82.0`
- `360_wide: ... clipped=0` (uniform scale 360/390 keeps every text box inside the content column)
- every drawn image name is one the V82 scripts ask for (`unknown_art=0`)

## Re-render

From the repo root: `python3 devtools/uiv82/wire_uiv82_render.py` (needs Pillow).

## Apply

The publisher applies the scripts with `devtools/uiv82/apply_uiwire_v82.luau` (dry run first, then
`--apply`). Until the 45 image ids (Roblox group 5809182) are filled in
`GuiTheme.Art.AssetIds` the build draws the old vector look.
