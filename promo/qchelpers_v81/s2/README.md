# Helper QC V81 stage 2 renders (SOFTWARE RENDER, not Studio)

Blender 4.5 Cycles CPU, 800x800, orthographic camera, same camera for before and after.
Every frame shows one helper next to a standard R15 dummy (neutral grey boxes).

- `before`: the live chibi helper rig rows (`devtools/qchelpersv81/render_scene.json`), box proxies with the propkit spec colours.
- `after`: the built stage 2 model (`devtools/qchelpersv81/s2/models/<helper>/<helper>.blend`), standard R15 body (192 tris) plus welded accessories only, in rest pose.
- Views: front, side, 3/4 (`<helper>_<before|after>_<view>.png`, 18 frames).
- Reference sheets: `<helper>_refsheet_s2.png` (before/after x 3 views).
- Contact sheet: `contact_sheet_s2.png`.

These are not Roblox Studio screenshots and not the uploaded mesh in motion.
