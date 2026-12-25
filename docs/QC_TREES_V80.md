# QC Trees & Nature V80 — trees, bushes, rocks, grass and planted props

Steal a Manhwa Pack, pass label `0.82.0` (the Roblox live build is 0.84.0 Economy Stations when
this pass is merged; the publisher sets the game version at publish time). **This is a models and
design pass.** It does not edit `Place1.rbxl`, does not run `publish.mjs` and does not touch the
live place. The publisher chat owns `Place1.rbxl`.

**Which place was audited.** The audit was first run on the 0.81.0 place (`Place1.rbxl` of commit
`4458a02`, sha256 `a4848139…f452`). While this pass was being built, main moved to 0.84.0
(`fc474f9`; place sha256 `6b83a4a5…ce5f`, 990,637 bytes). The audit was run again on the 0.84.0
place: `Yard.Trees` is **unchanged** (same 40 props, 251 parts, 49,716 triangles, same names, sizes
and colours), the 14 planters are unchanged, and the place counts are the same as assumed below:
2,086 Workspace parts + 893 runtime = 2,979 total of 3,000. The swap was run on a copy of the
0.84.0 place: 2,086 → 2,071 Workspace, 2,979 → 2,964 total, second run a no-op, tests 11/11.

| What | Where |
| --- | --- |
| Plan + audit (this file) | `docs/QC_TREES_V80.md` |
| Audit tool (read-only) | `devtools/qctreesv80/audit_trees_v80.luau` |
| Audit snapshot | `devtools/qctreesv80/audit_v80.json` |
| Design table + single source of truth | `devtools/qctreesv80/build_qctrees.py` → `devtools/qctreesv80/qctrees_v80.json` |
| Swap builder (idempotent, dry-run default) | `devtools/qctreesv80/apply_qctreesv80.luau` |
| Tests | `devtools/tests/qctreesv80_tests.luau` (11, stages 1+2) and `devtools/tests/qctreesv80_s3_tests.luau` (11, stage 3); both registered in `devtools/verify.mjs` |
| Stage 3 spec + builder | `devtools/qctreesv80/build_qctrees_s3.py` → `qctrees_stage3_v80.json` (reads `zone_scene.json`) |
| Stage 3 apply (idempotent, rollback) | `devtools/qctreesv80/apply_qctrees_s3.luau` |
| Stage 3 scene dump + renders + composer | `devtools/qctreesv80/export_zone_scene.luau` → `zone_scene.json`, `render_qctrees_s3.py`, `compose_qctrees_s3.py` |
| Render dump + renderer + board composer | `devtools/qctreesv80/export_render_dump.luau`, `render_qctrees.py`, `compose_qctrees.py` |
| Renders (before/after, 390 × 844 + contact sheet) | `promo/qctrees_v80/` |
| Reference sheet | `refsheets/qctrees_v80_reference.png` (built by `compose_qctrees.py`) |
| Folder notes | `devtools/qctreesv80/README.md` |

Locked rules kept: **standard R15 rigs only** (5.4572 studs tall, 2.0 studs shoulder width as the
scale unit), **real manhwa titles as plain text only** (no cover art, likeness, logos), **free packs
only**, **no PvP**, **version labels in `0.0.0` form**, and the **navy glass palette stays untouched**
(`#051428` to `#0a1932`, cyan `#00d4ff`, blue `#1e90ff`; no GUI file is edited).

Triangle rule used everywhere in this pass (Roblox Part primitives, devforum "BasePart shapes have
unnecessary additional geometry" / "How many parts is too many" lists): **Block 12, Cylinder 96,
Ball 432, Wedge 10, CornerWedge 10**. A mesh prop uses its recorded model triangles
(`zoneprops/MODELS.md`).

The audit reads the saved `Place1.rbxl` of main (0.81.0 place, sha256
`a4848139927c751ca999f0eef750e439bcf7fa8d9db2483dc30c6d556f36f452`, 2,050 Workspace parts,
2,943 with runtime). The live 0.84.0 build carries the ZoneDressV80 pass (+36 parts, 2,086 Workspace
/ 2,979 total, 2,980 on the `perfv44` pin). No tree, bush or planter changed from 0.81.0 to 0.84.0
(re-checked with the audit on the 0.84.0 place), so the audit numbers hold for the live build too.

---

## Part A — Audit (step 1)

Command: `cd devtools && lune run qctreesv80/audit_trees_v80.luau --json qctreesv80/audit_v80.json`.
Nothing in this script writes the place.

### A.1 What exists in the place

| Family | Where | Instances | Parts | Triangles | Height | H / R15 |
| --- | --- | ---: | ---: | ---: | --- | --- |
| Palm | `Workspace.MapAdditions.Yard.Trees.Palm_1..17` | 17 | 187 | 25,092 | 12.07–17.07 studs | 2.21–3.13 |
| Broadleaf tree | `Workspace.MapAdditions.Yard.Trees.Tree_18..26` | 9 | 36 | 12,528 | 17.67–22.32 studs | 3.24–4.09 |
| Bush | `Workspace.MapAdditions.Yard.Trees.Bush_27..40` | 14 | 28 | 12,096 | 2.20–2.80 studs | 0.40–0.51 |
| **Yard.Trees total** | | **40** | **251** | **49,716** | | |
| Zone planter (planted prop) | runtime `planter_p1..p6` (ZoneArtCatalog + ZoneDetailCatalog repeat props) | 14 placements | 84 (6 mesh parts each) | 7,448 (532 each) | 2.57 studs | 0.47 |
| **Rock** | none | **0** | 0 | 0 | — | — |
| **Grass patch** | none | **0** | 0 | 0 | — | — |

Keyword sweep over every Workspace BasePart: `Rock` 0, `Stone` 0, `Boulder` 0, `Pebble` 0, `Grass` 0,
`Flower` 0, `Shrub` 0, `Hedge` 0, `Fern` 0, `Reed` 0, `Vine` 0, `Moss` 0, `Sapling` 0, `Cactus` 0,
`Stump` 0. The only hits are `Bush` 28, `Leaf` 102, `Palm` 85 and `Tree` 36 — all in `Yard.Trees`.
**The place has no rocks, no boulders and no grass patches at all.** The zones have no trees either;
the only green geometry outside `Yard.Trees` is the flat lawn plane (a `hub_lawn` texture, 0 geometry)
and 8 half-buried Ball parts as hills.

Adjacent nature-like props (for context, not part of the swap):

| Path | Parts | Triangles | Size (studs) | Material | Note |
| --- | ---: | ---: | --- | --- | --- |
| `Workspace.MapAdditions.Yard.Floor.YardFloor` | 1 | 12 | 656 × 0.4 × 392 | SmoothPlastic | lawn plane, `hub_lawn` 32-stud tile — the only grass-looking surface |
| `Workspace.MapAdditions.Yard.Hills` | 8 | 3,456 | 1,050 × 80 × 495 | SmoothPlastic | 8 half-buried Ball parts (432 tris each) as rolling hills |
| `Workspace.MapAdditions.Yard.Props.Deco` (Rubble*) | 31 | 372 | 385.6 × 2.1 × 233.0 | Slate, Neon | 24 rubble boxes + 7 Neon crystals — the closest thing to rocks |
| `Workspace.MapAdditions.Terrain.Zone_p1..p6` (Rubble*) | 36 | 432 | 7.06 × 1.13 × 7.14 per zone | Slate, Neon | 4 rubble chunks + 2 Neon shards per zone |

### A.2 Every tree, bush and planted prop (name, size, triangles, material, read against R15)

All 40 `Yard.Trees` units use only `SmoothPlastic` and plain Parts (no textures, no meshes).
`W × H × D` is the exact axis-aligned bounds in studs.

| Name | Parts | W × H × D (studs) | H / R15 | Triangles | Material | Palette | Reads against an R15 player (5.46 studs) |
| --- | ---: | --- | ---: | ---: | --- | --- | --- |
| `Palm_1` | 11 | 15.25 × 15.07 × 15.75 | 2.76 | 1,476 | SmoothPlastic | `#BE8C5A` `#9C6A42` `#2E9E4A` `#3EBA56` `#60D068` | 2.8 × player; straight 1.8-wide cylinder, one box crown, 6 flat slabs, 3 nut spheres |
| `Palm_2` | 11 | 15.68 × 17.07 × 15.62 | 3.13 | 1,476 | SmoothPlastic | same 5 | same model, taller trunk |
| `Palm_3` | 11 | 15.76 × 14.07 × 15.36 | 2.58 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_4` | 11 | 14.81 × 16.07 × 15.65 | 2.94 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_5` | 11 | 15.73 × 15.07 × 15.13 | 2.76 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_6` | 11 | 15.56 × 14.07 × 15.72 | 2.58 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_7` | 11 | 15.46 × 13.07 × 15.75 | 2.39 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_8` | 11 | 15.69 × 13.07 × 14.96 | 2.39 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_9` | 11 | 15.00 × 12.07 × 15.70 | 2.21 | 1,476 | SmoothPlastic | same 5 | same model, shortest |
| `Palm_10` | 11 | 15.74 × 16.07 × 15.48 | 2.94 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_11` | 11 | 15.72 × 14.07 × 15.54 | 2.58 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_12` | 11 | 15.10 × 15.07 × 15.73 | 2.76 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_13` | 11 | 15.66 × 14.07 × 14.85 | 2.58 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_14` | 11 | 15.38 × 16.07 × 15.75 | 2.94 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_15` | 11 | 15.61 × 15.07 × 15.69 | 2.76 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_16` | 11 | 15.75 × 15.07 × 15.23 | 2.76 | 1,476 | SmoothPlastic | same 5 | same model |
| `Palm_17` | 11 | 14.69 × 16.07 × 15.60 | 2.94 | 1,476 | SmoothPlastic | same 5 | same model |
| `Tree_18` | 4 | 16.60 × 18.60 × 12.40 | 3.41 | 1,392 | SmoothPlastic | `#9C6A42` `#2E9E4A` `#3EBA56` `#60D068` | 3.4 × player; one straight cylinder + 3 solid spheres (12.4 / 8.4 / 8.0 diameter) |
| `Tree_19` | 4 | 18.26 × 20.46 × 13.64 | 3.75 | 1,392 | SmoothPlastic | same 4 | 3.8 × player; same model, 13.64 sphere |
| `Tree_20` | 4 | 19.92 × 22.32 × 14.88 | 4.09 | 1,392 | SmoothPlastic | same 4 | 4.1 × player; same model, 14.88 sphere (the biggest blob) |
| `Tree_21` | 4 | 15.77 × 17.67 × 11.78 | 3.24 | 1,392 | SmoothPlastic | same 4 | 3.2 × player; same model, 11.78 sphere |
| `Tree_22` | 4 | 16.60 × 18.60 × 12.40 | 3.41 | 1,392 | SmoothPlastic | same 4 | same as Tree_18 |
| `Tree_23` | 4 | 18.26 × 20.46 × 13.64 | 3.75 | 1,392 | SmoothPlastic | same 4 | same as Tree_19 |
| `Tree_24` | 4 | 16.60 × 18.60 × 12.40 | 3.41 | 1,392 | SmoothPlastic | same 4 | same as Tree_18 |
| `Tree_25` | 4 | 16.60 × 18.60 × 12.40 | 3.41 | 1,392 | SmoothPlastic | same 4 | same as Tree_18 |
| `Tree_26` | 4 | 18.26 × 20.46 × 13.64 | 3.75 | 1,392 | SmoothPlastic | same 4 | same as Tree_19 |
| `Bush_27` | 2 | 3.58 × 2.80 × 2.91 | 0.51 | 864 | SmoothPlastic | `#3EBA56` `#60D068` | waist-high to knee-high (0.51 × player); two overlapping spheres, widest bush |
| `Bush_28` | 2 | 3.07 × 2.40 × 2.50 | 0.44 | 864 | SmoothPlastic | same 2 | 0.44 × player; two spheres |
| `Bush_29` | 2 | 2.82 × 2.20 × 2.29 | 0.40 | 864 | SmoothPlastic | same 2 | 0.40 × player (below the R15 waist); two spheres |
| `Bush_30` | 2 | 3.33 × 2.60 × 2.70 | 0.48 | 864 | SmoothPlastic | same 2 | 0.48 × player; two spheres |
| `Bush_31` | 2 | 3.33 × 2.60 × 2.70 | 0.48 | 864 | SmoothPlastic | same 2 | same as Bush_30 |
| `Bush_32` | 2 | 3.07 × 2.40 × 2.50 | 0.44 | 864 | SmoothPlastic | same 2 | same as Bush_28 |
| `Bush_33` | 2 | 3.33 × 2.60 × 2.70 | 0.48 | 864 | SmoothPlastic | same 2 | same as Bush_30 |
| `Bush_34` | 2 | 3.58 × 2.80 × 2.91 | 0.51 | 864 | SmoothPlastic | same 2 | same as Bush_27 |
| `Bush_35` | 2 | 2.82 × 2.20 × 2.29 | 0.40 | 864 | SmoothPlastic | same 2 | same as Bush_29 |
| `Bush_36` | 2 | 2.82 × 2.20 × 2.29 | 0.40 | 864 | SmoothPlastic | same 2 | same as Bush_29 |
| `Bush_37` | 2 | 3.33 × 2.60 × 2.70 | 0.48 | 864 | SmoothPlastic | same 2 | same as Bush_30 |
| `Bush_38` | 2 | 3.33 × 2.60 × 2.70 | 0.48 | 864 | SmoothPlastic | same 2 | same as Bush_30 |
| `Bush_39` | 2 | 3.07 × 2.40 × 2.50 | 0.44 | 864 | SmoothPlastic | same 2 | same as Bush_28 |
| `Bush_40` | 2 | 3.07 × 2.40 × 2.50 | 0.44 | 864 | SmoothPlastic | same 2 | same as Bush_28 |

Planted props (runtime zone planters, uploaded mesh models, never touched by this pass):

| Name | Parts | Triangles | W × H × D (studs) | H / R15 | Placements | Placement XZ | Material | Read against R15 |
| --- | ---: | ---: | --- | ---: | ---: | --- | --- | --- |
| `planter_p1` | 6 | 532 | 2.44 × 2.57 × 2.44 | 0.47 | 3 | (-140, 216), (-226, 244), (-140, 194) | mesh, 6 parts | hip-high flower box: 3-sphere 8-sided shrub + 5 six-sided flowers |
| `planter_p2` | 6 | 532 | 2.44 × 2.57 × 2.44 | 0.47 | 3 | (-140, 16), (-226, 140), (-140, 68) | mesh, 6 parts | same shape, zone 2 palette |
| `planter_p3` | 6 | 532 | 2.44 × 2.57 × 2.44 | 0.47 | 1 | (-140, -184) | mesh, 6 parts | same shape, zone 3 palette |
| `planter_p4` | 6 | 532 | 2.44 × 2.57 × 2.44 | 0.47 | 3 | (-140, -384), (-226, -358), (-140, -332) | mesh, 6 parts | same shape, zone 4 palette |
| `planter_p5` | 6 | 532 | 2.44 × 2.57 × 2.44 | 0.47 | 3 | (-140, -584), (-226, -462), (-140, -554) | mesh, 6 parts | same shape, zone 5 palette |
| `planter_p6` | 6 | 532 | 2.44 × 2.57 × 2.44 | 0.47 | 1 | (-140, -784) | mesh, 6 parts | same shape, zone 6 palette |
| **Total** | | **7,448** | | | **14** | | | |

### A.3 Findings

1. **The tree silhouettes are stock primitives.** Every broadleaf tree is one straight cylinder plus
   three perfect spheres. Every palm is a cylinder, one box crown, six identical flat slabs and three
   spheres. Every bush is two spheres. There is no taper, no bend, no branch fork, no layered canopy
   and no root flare anywhere in `Yard.Trees`.
2. **The triangle budget is spent on the worst possible geometry.** 42 Ball parts (3 per broadleaf
   tree, 3 nuts per palm) hold 18,144 triangles; the 17 palm crowns/leaves and 3 sphere crowns add the
   rest. One `Bush` costs 864 triangles (2 spheres) — more than twice an R15 body (192) — and the
   14 bushes cost 12,096 triangles for 28 blobs. The whole 251-part set costs **49,716 triangles**
   for shapes that read as placeholders.
3. **Scale is inconsistent with the "small and unrefined" note.** Trees are 2.2–4.1 × the R15 height,
   which passes the 12–22 stud number, but they read as big balloons on sticks because the crown is
   60–66 % of the height in solid spheres. Bushes are 0.40–0.51 × R15, below the R15 waist, and read
   as low green blobs a player steps over.
4. **No texture, no zone identity.** All 251 parts are flat `SmoothPlastic` in 5 greens and 2 browns
   (identical across the whole yard). Nothing uses the 17 uploaded `terrain_v78` textures, so the new
   navy/cyan zones and the textured ground sit next to 2016-style flat green trees.
5. **The six zones have no trees at all.** `Yard.Trees` is the only tree folder in the place; the
   zones only carry the small `planter_pN` mesh boxes (0.47 × R15). A speed-zone run looks at walls,
   signs and planters — no canopy, no trunks, no rocks.
6. **Rocks and grass are missing.** No rock, boulder, grass tuft, flower, shrub, fern or hedge exists
   anywhere in the Workspace (keyword sweep above). Rubble boxes exist around props and packs, but
   they are Slate boxes with Neon shards, not rocks.

### A.4 The one question, answered in writing

**Do they look like cheap default Roblox models? Yes.**

The 40 `Yard.Trees` props are the textbook default-Roblox build: stock `Part` Ball, Cylinder and Block
shapes, `SmoothPlastic`, flat test colours, no textures, no taper, no branching, no variation beyond
scaling the same 3-sphere tree and the same 6-slab palm. A player standing next to a `Tree_18`
(3.4 × their height, 12.4-stud sphere) sees a giant green ball on a stick. A player next to `Bush_29`
sees a green mound at waist height. The 49,716 triangles spent on 251 parts mostly buy smooth sphere
curvature nobody reads as detail. The one planted prop family that is already better designed —
the six `planter_pN` mesh planters (532 triangles each, box + shrub + flowers, zone palette) — is
small (0.47 × R15) and the only planted thing in the zones.

---

## Part B — Staged plan (step 2)

Three stages, each with a goal, the exact props it touches, the part and triangle budget, and a
pass / fail check. **All three stages are built as design and tooling only** in this pass. Stage 3
is an 18-part zone verge layer (6 zones × 3 parts); the first 1,050-part plan is cancelled because
it does not fit the budget (see Stage 3).

Budget rule for every stage: the live build is at **2,979 parts of 3,000** (2,980 on the `perfv44`
pin, which counts the Terrain object as a saved part; runtime parts 893; same totals on the 0.81.0
and 0.84.0 places). Every stage must keep the
swap at **net ≤ 0 parts** and the total at **≤ 3,000**; `apply_qctreesv80.luau` refuses to write
if a swap would add parts or pass the cap.

### Stage 1 — Canopy and trunk shapes (built)

**Goal.** Replace every stock-primitive silhouette with a low-poly, parts-only shape language:
tapering multi-segment trunks, forked branch cylinders, layered canopy blocks in three tones,
root flares, long frond blades for the palm. No Ball parts. Every tree reads as a tree from 40 studs
away and next to an R15 player.

**Exact props touched.**
- **Removed by exact path (all 251 parts in `Workspace.MapAdditions.Yard.Trees`):**
  17 palms × 11 parts (`PalmTrunk_n`, `PalmCrown_n`, `PalmLeaf_n_1..6`, `PalmNut_n_1..3`, n = 1..17),
  9 broadleaf trees × 4 parts (`TreeTrunk_n`, `TreeCrown_n_1..3`, n = 18..26), 14 bushes × 2 parts
  (`Bush_n_1..2`, n = 27..40). The full 251-path list is `removals[]` in `qctrees_v80.json` and is
  checked part by part by the apply script and the tests.
- **Added (new folders `Workspace.MapAdditions.Yard.Trees.QCTree_01..12`, `QCBush_01..14`,
  `QCRock_01..06`):**
  - `QCTree_01..12`: 12 trees = 9 broadleaf anchors (`Tree_18..26`, all kept) + 3 palm anchors
    (`Palm_1`, `Palm_7`, `Palm_13`). 14 palm anchors (28 palm parts) are removed and not replaced.
  - `QCBush_01..14`: 14 bushes at all 14 old bush anchors (`Bush_27..40`).
  - `QCRock_01..06`: 6 rocks on open ground near removed palm anchors:
    (-393, 476), (-397, 700), (-146, 455), (119, 546), (33, 745), (118, 752), base y = 16.1.
- **Not touched:** the 6 runtime `planter_pN` models, `Yard.Hills`, `Yard.Floor`, rubble, all zone
  and safe-zone geometry, every script, every GUI file, PerfLogic.

**Variants (stage 1 shapes).**

| Variant | Name | Kind | Parts | Shapes | Triangles | Height (studs) | Height / R15 | Look |
| --- | --- | --- | ---: | --- | ---: | ---: | ---: | --- |
| A | Manhwa Oak | tree | 17 | 4 Cylinder + 13 Block | 540 | 18.48 | 3.39 | two-part tapering trunk, 2 forked branches, 3 canopy tiers (dark/mid/light), accent ribbon, blossom tuft, crown cap |
| B | Spire Poplar | tree | 16 | 4 Cylinder + 12 Block | 528 | 21.26 | 3.90 | tall narrow four-tier spire crown (7.5–12.8 studs of canopy), straight two-part trunk, 2 short branches |
| C | Leaning Fork | tree | 14 | 4 Cylinder + 10 Block | 504 | 15.38 | 2.82 | S-curved two-part trunk, 2 branches, two uneven crowns (bridge accent + blossom) |
| D | Frond Palm | tree | 15 | 3 Cylinder + 12 Block | 432 | 16.08 | 2.95 | three-part curved trunk, two tiers of four 6.4-stud frond blades (one accent), crown cap + blossom |
| BA | Clump Bush | bush | 3 | 3 Block | 36 | 1.92 | 0.35 | wide base block + raised crown + light side block |
| BB | Twin Bush | bush | 2 | 2 Block | 24 | 2.11 | 0.39 | tall dark block + one tilted light block |
| BC | Blossom Bush | bush | 4 | 4 Block | 48 | 1.95 | 0.36 | three leaf blocks + blossom block |
| RA | Boulder Pair | rock | 2 | 2 Block | 24 | 2.68 | 0.49 | tilted main boulder + small side stone |
| RB | Flat Slab | rock | 1 | 1 Block | 12 | 1.36 | 0.25 | one flat tilted slab |

Design rules for the shapes:
- Parts only: `Block` (12 tris) and `Cylinder` (96 tris). **0 Ball parts** (the old 432-tri spheres
  are the problem being removed). All bodies are `SmoothPlastic`; rocks are `Slate`.
- Trunk cylinders are solid (`CanCollide/CanQuery/CanTouch/CastShadow = true`), the same behaviour as
  the old trunks; roots, canopy, blossoms, accent blocks, fronds, bushes and rocks are decorative
  (`false`), the same behaviour as the old leaves and bushes.
- Every tree sits at its old anchor (x, z), base y = 16.10 (yard floor), with a per-prop yaw. Parts
  may sink at most 0.40 studs into the floor (old bushes sank 0.39). No tree is wider than 13 studs.
- Names are exact: `QCTree_NN_TrunkNN`, `_BarkNN` (cylinders), `_RootN`, `_LeafNN`, `_AccentN`,
  `_BlossomN`, `_StoneN` for rocks.

**Part and triangle budget — Stage 1.**

| Measure | Before (0.81.0 / live 0.84.0) | Stage 1 after | Change |
| --- | ---: | ---: | ---: |
| `Yard.Trees` parts | 251 | 236 | **-15** |
| Trees: parts / triangles | 26 trees / 223 parts / 37,620 tris | 12 trees / 186 parts / 6,012 tris | -37 parts / -31,608 tris |
| Bushes: parts / triangles | 14 / 28 / 12,096 | 14 / 41 / 492 | +13 parts / -11,604 tris |
| Rocks: parts / triangles | 0 / 0 / 0 | 6 / 9 / 108 | +9 parts / +108 tris |
| `Yard.Trees` triangles | 49,716 | 6,612 | **-43,104 (-86.7 %)** |
| Workspace parts (repo place, 0.81.0) | 2,050 | 2,035 | -15 |
| Workspace parts (live 0.84.0 place, with ZoneDressV80) | 2,086 | 2,071 | -15 |
| Parts total live (Workspace + runtime 893) | 2,979 / 3,000 | **2,964 / 3,000** | margin 36 |
| `perfv44` parts (adds Terrain object) | 2,980 / 3,000 | **2,965 / 3,000** | margin 35 |
| `perfv44` draw-call estimate | 2,991 / 3,000 | **2,976 / 3,000** | -15 |
| New Ball parts | — | 0 | |
| Texture children added (0 parts, not in the proxy formula) | 0 | 257 | |

**Pass / fail check (Stage 1).**
- PASS if: 4 tree variants each 300 ≤ triangles ≤ 900 and 12 ≤ height ≤ 22 studs; 3 bush variants
  (≤ 60 tris, ≤ 4 parts) and 2 rock variants (≤ 36 tris, ≤ 2 parts); only Block/Cylinder parts in the
  spec and in the applied place; 0 Ball parts; every tree anchor is an old tree/palm anchor and every
  old bush anchor keeps a bush; new parts ≤ old parts (net −15); live total ≤ 3,000; dry run, apply on
  a copy and second apply (no changes) all behave; repo `Place1.rbxl` sha256 unchanged.
- FAIL if: any variant misses its range, any Ball part appears, the swap adds a part, any old part is
  not matched by exact path, or the second apply changes anything.
- Checked by `devtools/tests/qctreesv80_tests.luau` (pending and applied states).

### Stage 2 — Leaf and bark texture and colour per zone (built)

**Goal.** Give every new prop a zone look: three leaf tones, a bark colour, a blossom colour, a stone
colour and one texture per role, all from the existing `terrain_v78` pool — so the manhwa worlds read
as six different habitats and the trees stop looking like the same green sprite repeated.

**Exact props touched.** All 236 new parts of `QCTree_01..12`, `QCBush_01..14`, `QCRock_01..06`
(one `Texture` child per textured face: 257 children). No other prop, script, GUI or asset is touched.
Props are grouped two per zone skin: `p1` → `QCTree_01`, `QCTree_07`; `p2` → `QCTree_02`,
`QCTree_08`; `p3` → `QCTree_03`, `QCTree_09`; `p4` → `QCTree_04`, `QCTree_10`; `p5` → `QCTree_05`,
`QCTree_11`; `p6` → `QCTree_06`, `QCTree_12`. Bushes and rocks cycle the same six skins.

**Zone skins.**

| Zone | Manhwa (plain text) | Leaf dark / mid / light | Accent block + weave | Blossom | Bark / bark dark | Stone | Leaf texture | Bark texture |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| p1 Newsstand Alley | The Sound of Your Heart | `#B85A1E` `#E8842A` `#FFC24A` | `#FF8A2B` + `path_p1` | `#FFE9C2` | `#6B4128` / `#4A2C1B` | `#6E6478` / `#54495E` | `asphalt_road` | `slab_apron` |
| p2 Bookstore Row | Lookism | `#155A78` `#1F8FB0` `#5AD8F2` | `#00D4FF` + `path_p2` | `#F2F7FF` | `#2C3D5E` / `#1E2B45` | `#56637E` / `#414C64` | `asphalt_road` | `slab_apron` |
| p3 Print House | Wind Breaker | `#2E7A4E` `#5FA83A` `#C8F53A` | `#FF6A3D` + `path_p3` | `#F4EAD6` | `#46523A` / `#2F3927` | `#5E7278` / `#47585D` | `asphalt_road` | `slab_apron` |
| p4 Webtoon Studio | Noblesse | `#3A2288` `#5B33D6` `#A98BFF` | `#5B33D6` + `path_p4` | `#F5EEFF` | `#35275A` / `#231A3D` | `#6A6490` / `#524C74` | `asphalt_road` | `slab_apron` |
| p5 Archive Tower | Tower of God | `#124A7A` `#1B78B8` `#35C8C0` | `#FFC94A` + `path_p5` | `#FFE7B0` | `#4E6278` / `#3A4A5C` | `#5F7A8C` / `#465C6C` | `asphalt_road` | `curb_stone` (white tint) |
| p6 Finale Spire | Solo Leveling | `#241448` `#4A2E9A` `#8B4DFF` | `#F0384B` + `path_p6` | `#FFBE3C` | `#1A1428` / `#120D1C` | `#4F4868` / `#3B3550` | `asphalt_road` | `slab_apron` |

How each role is textured (one `Texture` child per face, tiling in studs):

| Role | Part colour | Texture | Tint (`Texture.Color3`) | Face(s) | Tile (U × V) |
| --- | --- | --- | --- | --- | --- |
| leaf | zone leaf tone | `asphalt_road` (grey detail map) | the tone colour | Top | 2.2 × 2.2 |
| bark (cylinder) | zone bark | `slab_apron` (grey detail map) or `curb_stone` for p5 | bark colour (p5: `#FFFFFF`) | Front (wraps the cylinder) | 1.6 × 3.2 |
| root | bark dark | `slab_apron` | bark dark | Top | 1.4 × 1.4 |
| accent | zone accent | `path_p1..p6` (zone weave, untinted) | `#FFFFFF` | Top + Front | 2.0 × 2.0 |
| blossom | zone blossom | `plot_pad` (grey detail map) | blossom colour | Top | 1.6 × 1.6 |
| stone (rock) | zone stone | `slab_apron` or `curb_stone` for p5 | stone colour (p5: `#FFFFFF`) | Top + Front | 1.8 × 1.8 |

Texture pool used (10 of the 17 existing `terrain_v78/textures/asset_ids.json` keys, 0 uploads,
0 overwritten ids; `hub_lawn` stays on the lawn floor):

| Key | Asset id | Tinted | Uses | Role |
| --- | --- | --- | ---: | --- |
| `asphalt_road` | 106800482226358 | yes | 127 | leaf blocks (fine speckle grain reads as dense foliage) |
| `slab_apron` | 122155300810508 | yes | 81 | bark, roots, stone (joints/cracks read as bark plates and rock facets) |
| `curb_stone` | 112590430611044 | no | 12 | p5 bark + p5 stone (steel-blue stone blocks) |
| `plot_pad` | 95549978035895 | yes | 13 | blossom blocks |
| `path_p1` | 139663857251729 | no | 4 | p1 accent blocks |
| `path_p2` | 71906181042475 | no | 4 | p2 accent blocks |
| `path_p3` | 133639619986673 | no | 4 | p3 accent blocks |
| `path_p4` | 137091055174532 | no | 4 | p4 accent blocks |
| `path_p5` | 129033304763558 | no | 4 | p5 accent blocks |
| `path_p6` | 91256126434995 | no | 4 | p6 accent blocks |
| **Total** | | | **257** | |

**Part and triangle budget — Stage 2.** No part is added by texturing: 0 new parts, 0 new meshes,
0 new asset ids, 0 new lights. 257 `Texture` children are added (they cost 0 parts and 0 draw-call
proxies in the `perfv67` formula; their real draw cost in the engine is not measured — see Not
verified). Triangle count stays at 6,612 for the new set (textures add no triangles). Parts total
stays 2,964 / 3,000 live (2,965 `perfv44`). Instance count grows by 32 Folders + 257 Textures
(see the applied place report).

**Pass / fail check (Stage 2).**
- PASS if: every zone has 3 distinct leaf tones, distinct bark, blossom and stone colours, a valid
  hex value for every colour; all 5 texture keys per zone exist in `terrain_v78/textures/asset_ids.json`
  with a non-null integer id and state `Active`; every texture id/tint/tinted flag in the spec equals
  the ledger; no key outside the pool is used; 0 new asset ids; exactly 10 pool keys and 257 Texture
  children; every new part carries at least one texture; the applied place's `Texture` children match
  key, asset id, face, tiling and tint; the locked palette files are unchanged.
- FAIL if: any texture key is missing or not uploaded, any id differs from the ledger, a colour is
  not hex, two zones share the same leaf/bark/accent texture, or the place has a Texture child that
  the spec does not list.
- Checked by `devtools/tests/qctreesv80_tests.luau`.

### Stage 3 — Zone verge layer (built, 18 parts, 0 removals)

**Goal.** Bring the six zones back to life inside the part and proxy budget, without touching
`Yard.Trees`.

**Budget decision (fixed by the brief).** Stage 1+2 cut 15 parts (2,979 → 2,964 of 3,000; yard
49,716 → 6,612 triangles). The brief allows up to 25 new parts and keeps the total at or under 2,995
with the draw-call proxies also under 2,995. Measured on the 0.84.0 place, the `perfv44` draw-call
formula is: saved parts incl. Terrain 2,072 + runtime 893 + GUI panels 97 + 9 runtime panels − 95
hidden = **2,976** after stage 1+2. Every new Part adds 1 part and 1 draw call. The ceiling therefore
gives **18 new parts**: 2,982 parts / **2,994 draw calls** (margin 1 to 2,995). 25 parts would give
3,001 draw calls, over the ceiling. The 1,050-part zone plan is cancelled.

**What was built (all new, nothing removed).** New folder `Workspace.MapAdditions.ZoneNatureV80`
(marker `QCTreesS3 = "0.82.0"`), six zone folders `p1..p6`, **three Block parts each**:

| Part (per zone) | Role | Size (studs) | Colour | Material | Texture children (existing pool) |
| --- | --- | --- | --- | --- | --- |
| `QCGrass_pN` | lawn strip | strip width × 0.26 × 24.0 | zone `leafDark` | SmoothPlastic | `hub_lawn` on Top, **untinted `#FFFFFF`**, 8 × 8 tile (new to the pass) |
| `QCBush_pN` | shrub block | 1.55 × 1.55 × 1.55 (p3 1.55 too) | zone `leafMid` | SmoothPlastic | `asphalt_road` on Top, tint `leafLight`, 2.2 × 2.2 tile |
| `QCRock_pN` | rock slab | 1.45 (p3/p6 1.50) × 0.95 × 1.90 | zone `stone` | Slate | `slab_apron` on Top (tint `stone`) and Front (tint `stoneDark`), 1.8 × 1.8; p5 `curb_stone` untinted `#FFFFFF` |

Every part is `Anchored = true`, `Transparency = 0`, `CanCollide/CanTouch/CanQuery/CastShadow = false`
(pure decoration), and carries `QCTreesS3 = true`, `QCRole`, `QCSkin`, `QCProp`, `QCZone`, `QCTris = 12`.
Every Texture child is `QCTex_<Face>` with `QCKey` and `QCAssetId`. Each zone folder also carries
`QCGateZ`, `QCStripX0/X1/Z0/Z1`, `QCParts = 3`.

**Placement rule (validated against `zone_scene.json`, a read-only dump of every saved part in the
six lane bands).** A strip sits on the left apron between the near left wall (inner face + 0.04) and
`Ground_pN_CurbL` (−0.04), width capped at 6.0, length 24.0, on free z runs with nothing else in the
strip box. `p3` has no near wall run along its open frontage (its left wall is a slanted wall at
z −95.4..−90.6), so its strip hugs the kerb, 6.0 wide. Shrub at the gate-side end (`z1 − 2.3`), rock
slab at the far end (`z0 + 2.3`), both on the lawn top (rock sinks 0.05).

| Zone | Gate z | Strip anchor | Strip x | Strip z | Lawn (x × y × z) | Shrub (x × y × z) | Rock (x × y × z) |
| --- | ---: | --- | --- | --- | --- | --- | --- |
| p1 Newsstand Alley | 366 | left wall face x -203.6 | -203.56..-201.69 (1.87) | 214..238 | 1.87 × 0.26 × 24.0 | 1.55 × 1.55 × 1.55 yaw +5° | 1.45 × 0.95 × 1.9 yaw -8° |
| p2 Bookstore Row | 166 | left wall face x -203.6 | -203.56..-201.69 (1.87) | 59..83 | 1.87 × 0.26 × 24.0 | 1.55 × 1.55 × 1.55 yaw -5° | 1.45 × 0.95 × 1.9 yaw +8° |
| p3 Print House | -34 | kerb (open frontage, no near wall run) | -207.69..-201.69 (6.0) | -88..-64 | 6.0 × 0.26 × 24.0 | 1.55 × 1.55 × 1.55 yaw +5° | 1.5 × 0.95 × 1.9 yaw -8° |
| p4 Webtoon Studio | -234 | left wall face x -203.6 | -203.56..-201.69 (1.87) | -366..-342 | 1.87 × 0.26 × 24.0 | 1.55 × 1.55 × 1.55 yaw -5° | 1.45 × 0.95 × 1.9 yaw +8° |
| p5 Archive Tower | -434 | left wall face x -203.6 | -203.56..-201.69 (1.87) | -504..-480 | 1.87 × 0.26 × 24.0 | 1.55 × 1.55 × 1.55 yaw +5° | 1.45 × 0.95 × 1.9 yaw -8° |
| p6 Finale Spire | -634 | left wall face x -205.2 | -205.16..-201.69 (3.47) | -756..-732 | 3.47 × 0.26 × 24.0 | 1.55 × 1.55 × 1.55 yaw -5° | 1.5 × 0.95 × 1.9 yaw +8° |

**Part, triangle and texture budget — Stage 3.**

| Item | Value |
| --- | ---: |
| New parts | **18** (6 zones × 3: 6 lawns, 6 shrubs, 6 rocks) |
| New triangles | **216** (18 Blocks × 12; 0 Ball parts) |
| Removed parts | **0** |
| New `Texture` children | **24** (lawn 1 + shrub 1 + rock 2 per zone) |
| Texture keys used | 4: `hub_lawn` (new to the pass), `asphalt_road`, `slab_apron`, `curb_stone` (0 uploads, 0 new ids) |
| Workspace parts, repo place | 2,035 → **2,053** |
| Workspace parts, live 0.84.0 (+ZoneDressV80) | 2,071 → **2,089** |
| Parts total live / cap | 2,964 → **2,982** / 3,000 (margin 18) |
| `perfv44` pin / cap | 2,965 → **2,983** / 3,000 (margin 17) |
| Draw-call proxies / ceiling 2,995 | 2,976 → **2,994** (margin 1) |
| Texture children after stage 1+2+3 | 257 → **281** (pool keys 10 → 11) |

**Gaps against the brief (and why).** All three come from the 18-part draw-call ceiling and the
no-upload rule:
1. **Palm anchors: 0 restored, of 9 asked.** Frond Palm (variant D) is 15 Parts and 432 triangles. 9 anchors
   cost 135 parts; stage 3 has 18 (117 short). A palm also cannot be faked with stock Parts, and the
   place has 0 MeshPart / SpecialMesh and the texture ledger has no palm mesh. No stock Part palm is
   placed. The 14 removed anchors stay on record with their audit positions in
   `qctrees_stage3_v80.json` (`palms.anchors`). Options: (a) allow a mesh upload and rebuild the Frond
   Palm as a 1-part MeshPart (9 palms = 9 parts, draw calls after: 2,985, inside the ceiling);
   (b) free about 117 more parts in a later pass, then place 9 Frond Palms (135 parts); (c) place 1
   Frond Palm today (15 of 18 parts) and drop the zone layer.
2. **Bush cluster: one Block per zone, not several merged bush parts.** A merged prop needs a new
   uploaded mesh, which the no-upload rule forbids.
3. **Rocks: 1 per zone, not 2.** 2 rocks × 6 zones = 24 parts, over the 18-part ceiling. **Lawn
   strip: 1 per zone (built as asked).**

**Pass / fail check (Stage 3).**
- PASS if: 18 new parts, 216 triangles, 24 Texture children, 0 removals, 0 Ball parts, 0 palm
  restores; every prop is a Block with an existing `terrain_v78` texture id; `hub_lawn` is untinted and
  only on the lawn Top face; six zones keep six different skins; every strip and prop box clears every
  saved part in `zone_scene.json` (except the Terrain object and the base ground) and stays left of
  the kerb and inside the zone borders; the yard is not touched; totals 2,982 parts / 2,994 draw calls
  at or under 2,995; the apply script fails closed without stage 1+2, is idempotent and has a
  rollback; before/after renders exist for the yard and the six zones.
- FAIL if: any count differs, any prop overlaps a saved part, a texture key is missing or its id
  differs from the ledger, the yard changes, or a total passes 2,995.
- Checked by `devtools/tests/qctreesv80_s3_tests.luau` (11 tests, pending / stage 1+2 / stage 1+2+3
  states); the 11 stage 1+2 tests still pass on all three states.

---

## Part C — Built set: placements and exact paths (stages 1 + 2)

`Workspace.MapAdditions.Yard.Trees` after apply: marker attribute `QCTreesV80 = "0.82.0"`, 32 prop
folders, 236 Part children, 257 Texture children, 0 old parts.

| Prop | Variant | Skin | Old anchor | x | z | Yaw | Parts | Tris | W × H × D (studs) | H / R15 |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| `QCTree_01` | A | p1 | Tree_18 | -430 | 500 | 0 | 17 | 540 | 11.13 × 18.48 × 8.66 | 3.39 |
| `QCTree_02` | B | p2 | Tree_19 | -360 | 640 | 35 | 16 | 528 | 6.72 × 21.26 × 6.75 | 3.90 |
| `QCTree_03` | C | p3 | Tree_20 | -480 | 720 | 70 | 14 | 504 | 8.00 × 15.38 × 10.78 | 2.82 |
| `QCTree_04` | D | p4 | Palm_1 | -478 | 430 | 15 | 15 | 432 | 11.54 × 16.08 × 11.54 | 2.95 |
| `QCTree_05` | A | p5 | Tree_21 | -400 | 420 | 50 | 17 | 540 | 8.86 × 18.48 × 10.33 | 3.39 |
| `QCTree_06` | B | p6 | Tree_22 | 136 | 470 | 85 | 16 | 528 | 5.77 × 21.26 × 7.48 | 3.90 |
| `QCTree_07` | C | p1 | Tree_23 | 136 | 700 | 25 | 14 | 504 | 11.40 × 15.38 × 6.49 | 2.82 |
| `QCTree_08` | D | p2 | Palm_7 | -340 | 394 | 60 | 15 | 432 | 12.08 × 16.08 × 12.08 | 2.95 |
| `QCTree_09` | A | p3 | Tree_24 | -252 | 700 | 5 | 17 | 540 | 10.88 × 18.48 × 9.04 | 3.39 |
| `QCTree_10` | B | p4 | Tree_25 | 30 | 748 | 40 | 16 | 528 | 6.51 × 21.26 × 6.71 | 3.90 |
| `QCTree_11` | C | p5 | Tree_26 | -448 | 748 | 75 | 14 | 504 | 7.37 × 15.38 × 11.17 | 2.82 |
| `QCTree_12` | D | p6 | Palm_13 | 138 | 640 | 20 | 15 | 432 | 11.51 × 16.08 × 11.51 | 2.95 |
| `QCBush_01..14` | BA/BB/BC | p1..p6 cycle | Bush_27..40 | same | same | 0..70 | 3/2/4 | 36/24/48 | 2.7–4.3 × 1.9–2.1 × 2.9–4.0 | 0.35–0.39 |
| `QCRock_01,03,05` | RA | p1/p3/p5 | rock site | -393, -146, 33 | 476, 455, 745 | 15, 65, 50 | 2 | 24 | ≈ 3.5–4.1 × 2.68 × 3.4–3.7 | 0.49 |
| `QCRock_02,04,06` | RB | p2/p4/p6 | rock site | -397, 119, 118 | 700, 546, 752 | 40, 10, 25 | 1 | 12 | ≈ 2.8–3.3 × 1.36 × 3.1–3.2 | 0.25 |

Removed and not replaced: 14 palm anchors — `Palm_2`, `Palm_3`, `Palm_4`, `Palm_5`, `Palm_6`,
`Palm_8`, `Palm_9`, `Palm_10`, `Palm_11`, `Palm_12`, `Palm_14`, `Palm_15`, `Palm_16`, `Palm_17`
(154 parts). All 9 broadleaf anchors and all 14 bush anchors are kept. Exact x/z/yaw/part list per
prop: `props[]` and `removals[]` in `qctrees_v80.json`.

---

## Part D — Builder, apply script and tests (steps 3 + 4)

| File | What it is |
| --- | --- |
| `devtools/qctreesv80/build_qctrees.py` | Design table + validation; writes `qctrees_v80.json`. Reads `audit_v80.json` and `terrain_v78/textures/asset_ids.json` only. |
| `devtools/qctreesv80/apply_qctreesv80.luau` | Idempotent, fail-closed swap. `--!strict`, Lune, no network, no keys. |
| `devtools/tests/qctreesv80_tests.luau` | 11 Lune tests, pending and applied states; registered in `devtools/verify.mjs` `TEST_FILES`. |
| `devtools/qctreesv80/build_qctrees_s3.py` | Stage 3 builder; writes `qctrees_stage3_v80.json` from `zone_scene.json`, the stage 1+2 spec, the audit and the texture ledger. Asserts 18 parts / 216 tris / 24 textures / 2,982 / 2,994 and rejects any strip or prop that overlaps a saved part. |
| `devtools/qctreesv80/apply_qctrees_s3.luau` | Stage 3 apply: needs stage 1+2 (`QCTreesV80 = "0.82.0"` on `Yard.Trees`), else fails closed; marks `ZoneNatureV80` with `QCTreesS3 = "0.82.0"`; `--rollback` removes `ZoneNatureV80` only. |
| `devtools/qctreesv80/export_zone_scene.luau` → `zone_scene.json` | Read-only dump of every saved BasePart in the six lane bands (x −222..−148, z gateZ −194..gateZ +14, y 15.5..34): 115 / 103 / 89 / 112 / 123 / 92 parts for p1..p6. |
| `devtools/tests/qctreesv80_s3_tests.luau` | 11 Lune tests for stage 3 (spec, textures, skins, open ground, yard/palms, budget, place state with full applied check, apply guards, builder guards, doc, renders); registered in `devtools/verify.mjs` `TEST_FILES` after `qctreesv80_tests.luau`. |

Apply script behaviour:
- Default `--place Place1.rbxl`, `--data devtools/qctreesv80/qctrees_v80.json`.
- **Dry run (no `--apply`)**: checks the 251 old parts by exact path (each found once as a direct
  child of `Yard.Trees`), no unknown children, the workspace baseline (2,050; or 2,086 when
  `MapAdditions` has the `ZoneDressV80` marker — this is the current live 0.84.0 place), all 10
  texture keys against the ledger, free prop folders. Writes nothing.
- **First run with `--apply`**: creates 32 prop folders with the 236 Parts and 257 `Texture` children
  by exact path, removes the 251 old parts (the exact instances checked before, never a name search),
  sets `QCTreesV80 = "0.82.0"` and counts on `Workspace.MapAdditions.Yard.Trees`.
- **Second run**: finds the marker, verifies all 32 folders / 236 parts / 257 texture children and
  that the 251 old parts are gone, prints `already applied ... No changes written` (exit 0).
- **Fails closed** (exit 1, nothing written): missing or duplicate old part, unknown child in
  `Yard.Trees`, wrong baseline, occupied prop folder, texture key missing / id mismatch, or any swap
  that would add parts or pass the 3,000 cap.
- Idempotency and rollback: old parts are removed only, never renamed; rollback is the publisher's
  `git checkout -- Place1.rbxl`. No marker attribute is written on anything outside `Yard.Trees`.

Commands (from the repo root):

```bash
# 1. rebuild + validate the spec (writes qctrees_v80.json)
python3 devtools/qctreesv80/build_qctrees.py

# 2. dry run, apply on a copy, re-run to prove idempotency
lune run devtools/qctreesv80/apply_qctreesv80.luau
cp Place1.rbxl /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl

# 3. tests: pending repo place and applied copy
cd devtools
lune run tests/qctreesv80_tests.luau
lune run tests/qctreesv80_tests.luau /tmp/Place_qctrees_test.rbxl

# 4. stage 3: rebuild the scene dump + spec, dry run, apply on top of stage 1+2, re-run, rollback, re-apply
lune run devtools/qctreesv80/export_zone_scene.luau
python3 devtools/qctreesv80/build_qctrees_s3.py
lune run devtools/qctreesv80/apply_qctrees_s3.luau --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_test.rbxl

# 5. tests: both files on the pending place and on the stage 1+2+3 copy
cd devtools
lune run tests/qctreesv80_tests.luau && lune run tests/qctreesv80_tests.luau /tmp/Place_qctrees_test.rbxl
lune run tests/qctreesv80_s3_tests.luau && lune run tests/qctreesv80_s3_tests.luau /tmp/Place_qctrees_test.rbxl

# 6. publisher apply (writes Place1.rbxl; not run by this pass) - stage 1+2 first, then stage 3
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply
```

The apply commands for the publisher (from the repo root, after merge, in this order):

```bash
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply
```

Stage 3 refuses to run before stage 1+2 (`prereq missing: ... Yard/Trees has QCTreesV80=nil`).
Rollback of stage 3 alone: `lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --apply`
(removes `ZoneNatureV80`, 2,089 → 2,071 workspace parts, total 2,982 → 2,964; `Yard.Trees` stays).
Rollback of both: `git checkout -- Place1.rbxl`.

---

## Part E — Renders (step 5)

`promo/qctrees_v80/` — Blender 4.5.18 LTS headless Cycles prototypes, **not Roblox Studio
screenshots**, built from the raw repo place (`render_dump.json`, BEFORE) and `qctrees_v80.json`
(AFTER), with a standard R15 dummy (5.4572 studs) beside every tree.

| File | Size | Shows |
| --- | --- | --- |
| `p1.png` .. `p6.png` | 390 × 844 each | One zone tree per zone (p1 A, p2 B, p3 C, p4 D, p5 A, p6 B) with its bush and rock, BEFORE / AFTER, R15 dummy beside the tree, zone label + skin chips |
| `contact_sheet.png` | 6 boards on one page | All six zone boards |
| `render_metrics.json` | — | Cameras, dummy pose, file sizes/sha256, variant + budget summary |
| `README.md` | — | Rebuild steps |
| `yard.png`, `yard_before.png`, `yard_after.png` | 390 × 844 | Stage 3 yard board: AFTER (stage 1+2 yard, 0 palm anchors restored) with BEFORE inset; palm numbers and the 18-part decision |
| `zone_p1.png` .. `zone_p6.png` | 390 × 844 each | Stage 3 zone verge boards: AFTER (lawn strip + shrub + rock slab) with the BEFORE inset (bare apron), strip coordinates and 3-part line |
| `zone_pN_before.png`, `zone_pN_after.png` | 390 × 844 each | Stage 3 labelled frames: saved zone parts only / saved parts + the 3 verge props, R15 dummy on the road for scale |
| `contact_sheet.png` | 13 boards on one page | Refreshed: stage 3 (yard + 6 zone verges) and stage 1+2 (6 zone trees) |

Stage 3 renders use `zone_scene.json` (saved parts in each lane band) and `qctrees_stage3_v80.json`
(the 18 props); the yard uses `render_dump.json` (old yard) and `qctrees_v80.json` (stage 1+2 yard).
The Terrain object is skipped (it is an invisible volume, not a visible part).

Reference sheet: `refsheets/qctrees_v80_reference.png` (7 blocks, refreshed for stage 3: header,
views, silhouette, zone palette, hard numbers incl. stage 3 rows, do/don't, build checklist;
written by `compose_qctrees.py`).

---

## Part F — Publisher handoff (after merge)

1. **Apply, in this order** (dry run first if you like; a second run of each script is a no-op):
   `lune run devtools/qctreesv80/apply_qctreesv80.luau --apply` then
   `lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply`. Stage 1+2 works on the 0.81.0 repo
   place (2,050 Workspace parts) and on the main 0.84.0 place with ZoneDressV80 applied (2,086);
   stage 3 needs stage 1+2 applied (2,071 live / 2,035 repo) and fails closed otherwise. Both were
   run (dry run, apply, second apply; stage 3 also rollback and re-apply) on a copy of the 0.84.0
   place before merge. Result after both: 2,089 Workspace parts, 2,982 total, 2,983 `perfv44`,
   2,994 draw calls. Main already carries stage 1+2 (2,071 Workspace parts, pins 2071 / 2965 /
   2976), so on main the stage 1+2 apply prints `already applied (0.82.0)` and writes nothing, and
   stage 3 adds the 18 parts.
2. **Re-extract**: `cd devtools && lune run extract_scripts.luau` (no script source changed, but run
   it so `extracted/` stays in step with the place).
3. **Move the pins** (not changed by this design pass because `Place1.rbxl` is not edited here).
   Main already carries the stage 1+2 pins (`WORKSPACE_AFTER` **2071**, formula `… + 28 + 21`,
   `measured.parts` **2965**, `measured.drawCalls` **2976**, measured on the applied place). After
   stage 3 is applied, move only these:
   - `devtools/tests/terrain_v78_tests.luau`: `WORKSPACE_AFTER` 2071 → **2089**; the formula
     `2026 - 140 + 120 + 74 - 58 + 28 + 21` → `2026 - 140 + 120 + 74 - 58 + 28 + 39`; the comment
     add `+18 QCTreesS3`; the total 2071 + 893 = 2089 + 893 = **2,982**.
   - `devtools/tests/perfv44_tests.luau`: `measured.parts` 2965 → **2983** (label
     `rendered parts (saved 2,089 + runtime 893)`), `measured.drawCalls` 2976 → **2994**;
     `PerfLogic.Budget` stays 3000.
   - If stage 3 is not applied yet (stage 1+2 only): the pins are already 2071 / 2965 / 2976.
   - No other test pins `Yard.Trees` or `ZoneNatureV80`. `qctreesv80_tests.luau` and
     `qctreesv80_s3_tests.luau` already accept the pending, stage 1+2 and stage 1+2+3 states with
     exact counts.
4. **Version**: this pass carries `0.82.0` on the marker (`QCTreesV80`), spec and docs (pass label,
   like the 0.80.0 Stations look pass that was published as 0.84.0); `GameConfig.Version` stays the
   publisher's edit (0.84.0 on main, next publish 0.85.0 at the publisher's choice).
5. **Rollback**: stage 3 alone: `lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --apply`
   (removes `ZoneNatureV80` only). Both stages: `git checkout -- Place1.rbxl` (stage 1+2 only
   removes old parts and adds 32 folders; stage 3 only adds `ZoneNatureV80`; no other instance in the
   place is modified).
6. **Do not** re-run `atmosv78` or `sectionsv78` passes after this one if they rebuild `Yard.Trees`.

---

## Part G — Not verified / open

- **Not tested in Studio and not on a phone.** No Studio, no live place, no `publish.mjs`. All checks
  are Lune tests on the saved `.rbxl` (pending and applied copies), the builder validation and
  Blender/Pillow prototypes.
- **Texture faces on rotated blocks and cylinders** are set by the spec (Top / Front); how the tiled
  `Texture` children read under the real Atmosphere, bloom and lighting (especially `Front` on a
  leaning cylinder) is not seen headless. Manual check: apply on a copy, open in Studio, walk the
  yard at ground level and at the 6 skin angles.
- **257 Texture children** cost 0 parts and 0 proxies in the `perfv67` formula, but the real engine
  draw cost of 257 textured faces is not measured. If the phone budget gate later counts them, the
  fix is to drop leaf textures to the top tier only (keeps stage 2 colours).
- **R15 comparison** uses the standard 5.4572-stud frame; no character stands in the yard in the
  renders except the dummy.
- **Stage 3 gaps**: 0 palm anchors restored (Frond Palm D = 15 parts; 9 = 135 parts against 18
  available), 1 rock per zone instead of 2 (24 parts against 18), and no merged mesh parts (no
  uploads) — see Part B, Stage 3. The verge props are single Blocks; how the 1.87-stud lawn strip and
  the shrub read from the player camera in Studio is not seen headless.
- **Main moved on while this pass was built.** The audit and the renders use the 0.81.0 geometry of
  `Yard.Trees` (identical on 0.84.0), the swap was validated on a copy of the 0.84.0 place, and the
  swap was not run on main's `Place1.rbxl`. The 0.83.0–0.84.0 passes (Zone Dressing, Stations,
  Animation, Economy Stations) add no tree, bush or planter, and their pin values are the ones named
  in Part F.
- **Yard feels emptier at 14 palm anchors.** Stage 3 does not refill them (18-part ceiling); the old
  palm ring in the yard is now 3 palms (variant D) + 9 broadleaf variants.

## Part H — Locked-rules checklist

- Standard R15 rigs only: yes — R15 5.4572 studs is the scale unit; no rig is added or changed.
- Real manhwa titles as plain text only: yes — six titles appear in the spec, docs, sheet and render
  captions as text; no cover art, logos, likeness or scanned art.
- Free packs only: yes — no paid pack text or art.
- No PvP: yes — no combat props, arenas or PvP text.
- Version labels `0.0.0`: yes — `0.82.0`, pre-launch, below `1.0.0`.
- Navy glass palette untouched: yes — no GUI file and no `GuiTheme` value is edited.
- No uploads: yes — 11 existing `terrain_v78` texture ids across stages 1+2+3 (stage 3 adds
  `hub_lawn` from the same ledger), 0 new asset ids, 0 overwritten ids.
- No edit to `Place1.rbxl`, no `publish.mjs`, no live place: yes — repo place sha256 unchanged by
  this pass; apply is the publisher's step.
