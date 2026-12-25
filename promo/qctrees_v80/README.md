# promo/qctrees_v80 — QC Trees & Nature V80 renders

Blender 4.5 prototypes for the QC Trees V80 pass (0.82.0). **Not Roblox Studio screenshots.**

| File | What |
| --- | --- |
| `p1.png` .. `p6.png` | 390 × 844 boards, one per zone tree: AFTER 0.82.0 full frame, BEFORE 0.81.0 inset, R15 dummy beside the tree, zone skin chips. p1 QCTree_01 A, p2 QCTree_02 B, p3 QCTree_03 C, p4 QCTree_04 D, p5 QCTree_05 A, p6 QCTree_06 B |
| `p1_before.png` .. `p6_before.png` | 390 × 844 labelled BEFORE frames (old Tree_18/19/20, Palm_1, Tree_21, Tree_22) |
| `p1_after.png` .. `p6_after.png` | 390 × 844 labelled AFTER frames (tree + zone bush + zone rock) |
| `contact_sheet.png` | Six boards on one page |
| `render_metrics.json` | Camera, dummy pose, sizes, sha256, counts, budget |
| `_raw/` | Raw Cycles frames (`before_pN.png`, `after_pN.png`) |

Rebuild from the repo root:

```bash
lune run devtools/qctreesv80/export_render_dump.luau
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16
python3 devtools/qctreesv80/compose_qctrees.py
```

Reference sheet: `refsheets/qctrees_v80_reference.png` (7 blocks, written by `compose_qctrees.py`).
Plan and audit: `docs/QC_TREES_V80.md`.
