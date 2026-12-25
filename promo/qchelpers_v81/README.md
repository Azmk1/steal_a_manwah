# QC Helpers V81 - software renders

**SOFTWARE RENDER - not Roblox Studio screenshots.** Headless Blender 4.5 Cycles CPU frames at
800x800, each showing one helper next to a standard Roblox R15 dummy at the same camera distance
(14 studs, orthographic), from the front and from the side. Before and after use the same camera,
lights and ground.

- Before: live rig rows from `Place1.rbxl` (`devtools/qchelpersv81/render_scene.json`).
- After: R15 target rows from `QcHelpersV81.luau` (standard R15 body rows and pivots, head x1.05 / x1.08 / x1.06 on the R15 head bottom line).
- Drawn as box proxies from the real rig rows and propkit spec colours; not the uploaded mesh.
- `ref_helper_*.png` are the existing propkit reference sheets (`previews/helper_*.png`), used first.

## Frames (12)

| Helper | Before front | Before side | After front | After side |
| --- | --- | --- | --- | --- |
| Intern | `helper_intern_before_front.png` | `helper_intern_before_side.png` | `helper_intern_after_front.png` | `helper_intern_after_side.png` |
| Editor | `helper_editor_before_front.png` | `helper_editor_before_side.png` | `helper_editor_after_front.png` | `helper_editor_after_side.png` |
| Producer | `helper_producer_before_front.png` | `helper_producer_before_side.png` | `helper_producer_after_front.png` | `helper_producer_after_side.png` |

`contact_sheet.png` puts all 12 frames together. Facts: `devtools/qchelpersv81/render_report.json`.
