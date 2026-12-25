# promo/qctrees_v80 — QC Trees & Nature V80 renders

Blender 4.5 prototypes for the QC Trees V80 pass (0.82.0). **Not Roblox Studio screenshots.**

## Stage 3 — yard + six zone verges (`zone_pN*.png`, `yard*.png`)

| File | What |
| --- | --- |
| `yard.png` | 390 × 844 yard board: AFTER full frame, stage 1+2 yard in the BEFORE inset, palm-anchor numbers |
| `yard_before.png`, `yard_after.png` | 390 × 844 labelled frames (0 palm anchors restored; stage 3 adds no yard parts) |
| `zone_p1.png` .. `zone_p6.png` | 390 × 844 zone verge boards: AFTER (lawn strip + shrub + rock slab) with BEFORE inset (bare apron) |
| `zone_pN_before.png`, `zone_pN_after.png` | 390 × 844 labelled frames: saved zone parts only / saved parts + the 3 stage-3 props |
| `contact_sheet.png` | Refreshed: stage 3 boards (yard + 6 zones) and the stage 1+2 zone-tree boards |

Stage 3 content: 18 parts (6 zones × 3) — `QCGrass_pN` lawn strip (`hub_lawn`, untinted), `QCBush_pN` shrub
(`asphalt_road` tinted `leafLight`), `QCRock_pN` rock slab (`slab_apron`, p5 `curb_stone` untinted). 216 triangles,
24 Texture children, 4 terrain_v78 keys, 0 removals, 0 palm anchors restored (Frond Palm D = 15 parts; 9 = 135 parts).

## Stage 1+2 — six zone trees (`p1.png` .. `p6.png`)

| File | What |
| --- | --- |
| `p1.png` .. `p6.png` | 390 × 844 boards, one per zone tree: AFTER 0.82.0 full frame, BEFORE 0.81.0 inset, R15 dummy, zone skin chips. p1 QCTree_01 A, p2 QCTree_02 B, p3 QCTree_03 C, p4 QCTree_04 D, p5 QCTree_05 A, p6 QCTree_06 B |
| `p1_before.png` .. `p6_before.png` | 390 × 844 labelled BEFORE frames (old Tree_18/19/20, Palm_1, Tree_21, Tree_22) |
| `p1_after.png` .. `p6_after.png` | 390 × 844 labelled AFTER frames (tree + zone bush + zone rock) |
| `render_metrics.json` | Camera, dummy pose, sizes, sha256, counts, budget (stage 1+2 and `stage3` block) |
| `_raw/` | Raw Cycles frames (not synced) |

Rebuild from the repo root:

```bash
lune run devtools/qctreesv80/export_render_dump.luau
lune run devtools/qctreesv80/export_zone_scene.luau
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees_s3.py -- --samples 16
python3 devtools/qctreesv80/compose_qctrees.py
python3 devtools/qctreesv80/compose_qctrees_s3.py
```

Reference sheet: `refsheets/qctrees_v80_reference.png` (written by `compose_qctrees.py`).
Plan and audit: `docs/QC_TREES_V80.md`.
