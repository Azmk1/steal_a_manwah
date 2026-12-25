# QC Stations & Signs V81 — promo renders

Software box-proxy renders (Pillow, not Roblox Studio screenshots) for the stations and signs
QC pass. Every BEFORE / AFTER pair uses the same camera and the real place geometry from
`devtools/qcstationsv81/export_station_scene.luau`; BEFORE is `Place1.rbxl`, AFTER is a copy
with `apply_qcstationsv81.luau --apply` run on it. An R15 proxy (5.4572 studs) stands in
every frame for scale.

| File | What it is |
| --- | --- |
| `reference_sheet.png` / `.md` | House-style reference sheet: station elevations, sign plate proportions, trim widths, colour chips, hard numbers, do/don't, checklist |
| `contact_sheet.png` | All 8 views, BEFORE left / AFTER right |
| `helper_stand_*`, `rebirth_altar_*`, `upgrade_board_*`, `plot_front_*`, `plot_hatch_*`, `zone_gate_*`, `zone_sign_*`, `spawn_sign_*` | One 520x420 frame per view and state |

Regenerate (from the repo root, after `devtools/qcstationsv81/scene_before.json` and
`scene_after.json` exist):

```bash
python3 devtools/qcstationsv81/render_qcstations_v81.py
python3 devtools/qcstationsv81/compose_qcstations_v81.py
```
