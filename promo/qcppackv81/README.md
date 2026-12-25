# QCPACK V81 — pack loop furniture renders

Software renders only (Pillow box renderer), **not Roblox Studio screenshots**. No asset is uploaded.
Design + tooling pass on the 0.104.0 place; `Place1.rbxl` is not changed.

Frames (520 × 420, FOV 70, eye 5.0 studs, 390 pt phone, software R15 proxy 5.4572 studs):

- `podium_p1_3_before.png` / `_after.png` — zone 1 podium, phone camera at 3 studs
- `podium_p1_8_before.png` / `_after.png` — zone 1 podium at 8 studs
- `podium_p1_15_before.png` / `_after.png` — zone 1 podium at 15 studs
- `podium_p6_11_before.png` / `_after.png` — zone 6 (Finale) podium at 11 studs
- `hatch_plot1_before.png` / `_after.png` — plot 1 hatch pad at 11 studs
- `hatch_plot5_before.png` / `_after.png` — plot 5 hatch pad at 11 studs
- `contact_sheet.png` — all pairs (before left, after right)
- `reference_sheet.png` / `reference_sheet.md` — legibility table and geometry key

Before = repo 0.104.0 place. After = the place with `devtools/qcppackv81/apply_qcppackv81.luau --apply`
run on a copy. Same camera for both frames. The PackSign billboard and the old pack-box label are
2D overlays drawn at their real 3D position and stud size using the V81 phone legibility text sizes.

Phone legibility: BEFORE 12 of 12 pack-box lines below threshold (title 5.9–7.5 pt, cards
10.3–11.8 pt); AFTER 0 of 18 PackSign lines below (title 18.4–23.4 pt, cards 12.6 pt, Take Pack
16.8 pt). 0 uploads, 0 asset ids added.

Rebuild from the repo root:

```
lune run devtools/qcppackv81/export_pack_scene.luau Place1.rbxl devtools/qcppackv81/scene_before.json
lune run devtools/qcppackv81/export_pack_scene.luau /tmp/copy_with_apply.rbxl devtools/qcppackv81/scene_after.json
python3 devtools/qcppackv81/render_qcppackv81.py
```
