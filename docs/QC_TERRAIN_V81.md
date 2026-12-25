# Ground and Terrain QC Pass V81 (design and tooling)

Status: **stage 1 applied in 0.92.0 (378 edits on 297 parts) and stage 2 applied in 0.100.0
(88 edits on 56 parts, 0 BaseParts added or removed, +9 Texture children)**. Stage 2 uses marker
`ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2"` and rollback
`devtools/qcterrainv81/rollback_qcterrainv81_s2.json`. The place stays at Workspace 1,926 parts,
total 2,819 / 3,000, draw-call proxies 2,830 / 3,000 (worst case 2,839 including the 9 new
Texture children), and GameConfig.Version is 0.100.0 (Roblox v95).

Read first: `docs/TERRAIN_V78.md`, `docs/SECTIONS_V78.md`, `docs/ATMOS_V78.md`,
`docs/PERF_HEADROOM_V81.md`. The ground was audited against the 0.89.0 place (Roblox v84):
2,071 Workspace parts, partsTotal 2,964 (2,071 + 893 runtime), draw-call proxies 2,975 of
the 3,000 cap, measured with `devtools/perfv81/PlaceV81.luau` `budget(game, 893)`. Note:
the brief quotes 2,982 proxies; the repo's own formula (`perfv67/measure_v67`,
`docs/PERF_HEADROOM_V81.md` line 26) gives **2,975** on that snapshot.

While this pass was built, main moved to **0.90.0** and the perf pass V81 landed (frees 163
parts): main now measures 1,926 Workspace parts, partsTotal 2,819, draw-call proxies 2,830
with the same formula. The 378 stage 1 anchors and old values are identical on 0.90.0 and
the whole pass was re-verified there (dry run OK, check 10/10 PASS, rollback byte-identical,
sha256 `6f56929cc72e48f6f2eaeb6492c3e1a4d28f86ecbbd6d8e21dcbd661e253864f`, all tests pass).
Numbers below use the 0.90.0 main baseline (1,926 / 2,819 / 2,830) where a projection is needed.

## 1. Fault list (read from `Place1.rbxl` 0.89.0)

Stage 1 = fixed by the stage 1 plan and the apply script built here. Stage 2 = look and read
plan (numbers only, applied by the publisher later). Count = parts or strips affected.
Zone lanes are centred on x = -183.5, gates at z = 366, 166, -34, -234, -434, -634 (p1..p6).
Each lane spans z = gate - 190 .. gate + 10 after stage 1 (gate - 188 .. gate + 10 before).

| ID | Fault | Stage | Severity | Count | Where (zone, studs) |
|----|-------|-------|----------|-------|---------------------|
| G1 | Lane seam gap: base, road and canyon walls stop short; a 162 x 2 stud hole across each seam (canyon gap 4 studs) | 1 | high | 5 seams | z 176..178 (p1/p2), -24..-22 (p2/p3), -224..-222 (p3/p4), -424..-422 (p4/p5), -624..-622 (p5/p6), x -264.5..-102.5; road x -200.5..-166.5 |
| G2 | Curb inner face 0.05 studs outside the road edge on both sides | 1 | medium | 12 | x -200.55 and -166.45 (curbs at -201.10 and -165.90), z gate-184..gate+6, all 6 zones |
| G3 | Partial texture tiles at part ends (base, road, curb) | 1 | medium | 24 | 6 bases 162 x 198 (10.125 x 12.375 tiles of 16), 6 roads 34 x 198 (2 x 11.647 of 17), 12 curbs 1.1 x 190 (1 x 23.75 of 8) |
| G4 | Signature path stops 22 studs short of the far lane end | 1 | medium | 6 | Ground_pN_Path 6 x 140, z gate-166..gate-26, x -186.5..-180.5 (p1 200..340 .. p6 -800..-660) |
| G5 | Guardian nest disc floats 0.02 and 8 ring segments float 0.05 above the lane base | 1 | medium | 54 | disc (-161.5, 16.25, gate-8), 8 rings y 16.28 radius 4.4; base top 16.20, disc bottom 16.22, ring bottom 16.25, all 6 zones |
| G6 | Plot hardware floats 0.05 above the pad and fence posts straddle the pad edge | 1 | medium | 160 | Plot1..5 (cx -200,-152,-104,-56,-8): FencePost_1..15, FenceCap_1..15, Pedestal, PlotGate_n_ArchBeam; 40 x 40 pad at z 705, posts at cx +- 20 and z 685, pad top 16.60, bottoms 16.65 |
| G7 | p5 octagon pavilion wall blocks the centre path | 1 | high | 4 | ZoneDeco_p5 RunWall_8, RunWallCap_8, RunWallGlow_8_1, RunWallGlow_8_-1 at (-183.5, 16.20..28.70, -608.0), wall 15 wide x 11 tall |
| G8 | Yard floor, safe band and avenue runner cut tiles | 1 | low | 3 | YardFloor 656 x 392 (20.5 x 12.25 of 32), SafeBorder 656 x 10 (27.333 x 1 of 24), AvenueRunner 4.2 x 208 (1 x 8.667 of 24) |
| G9 | 16 Pave parts cut tiles at their edges and their 16-stud grids are out of phase at seams | 2 | medium | 16 | Yard.Paths.Pave*: e.g. PaveAvenue 35 x 210 (2.188 x 13.125 tiles), PavePlotLane 290 x 25.5 (18.125 x 1.594), PaveServicePlaza 88 x 80 (5.5 x 5.0); phase break at z 436, z 646 and x 16 |
| G10 | Colour banding: base/road albedo contrast 1.12..1.20; p4 road/path 1.09 | 2 | medium | 12 | p1 1.17, p2 1.19, p3 1.19, p4 1.20, p5 1.19, p6 1.12; p4 road/path 1.09; base/curb 1.39..1.52 |
| G11 | Curb glow is 2.2 px wide at 60 studs on 390 x 844 (below 3 px) | 2 | low | 12 | Ground_pN_CurbGlowL/R 0.22 stud wide, 6.6 px at 20 studs / 2.2 px at 60 studs (602.7 / distance px per stud at FOV 70) |
| G12 | Curbs do not collide: 0.42-stud stone block walked through | 2 | low | 12 | Ground_pN_CurbL/R top 16.42, CanCollide false, all 6 zones |
| G13 | Plot paths and dividers are untextured beige and 0.01 studs out of plane | 2 | low | 9 | SectionsV78 PlotRow PlotPath_1..5 top 16.16, DividerPath_1..4 top 16.17, colour #C8BEAA |

Totals: **13 faults** (G1..G13); stage 1: 8 faults (G1..G8), stage 2: 5 faults (G9..G13).
Affected count: stage 1 = 268 parts/strips, stage 2 = 61, total 329.

Checks that passed with no fault found:
- PlotDoormat 17 x 5.4 with u 17, v 5.4 is 1 x 1 stud square tiles on a square texture: no stretch.
- Curb and road heights: base top 16.20, road top 16.22, path top 16.26, curb top 16.42, all
  under the 2.4-stud step-up; only the 0.05 curb gap (G2) and 0.42 curb collision (G12) are faults.
- Path width 6 studs = 181 px at 20 studs and 60 px at 60 studs. The dash (60 studs / 0.60 s =
  100 studs/s) crosses the path in 0.06 s; the path is a look/read strip, not a walkable lane.
- Spawn pad (SpawnLocation -188, 16.6, 416, top 17.1) and the safe zone strip (SafeBorder
  z 381..391, top 16.455) have no gap or float.
- No z-fighting: the only coplanar pairs are the doormat/PlotPath (16.16) and lane Pave
  /DividerPath (16.16/16.17 = 0.01 apart, G13).

## 2. Stage 1: the real fixes (built here, property-only)

**378 property edits on 297 parts. 0 parts added, 0 parts removed, 0 new children, 0 new
asset ids.** Marker: `Workspace.MapAdditions` attribute `QcTerrainV81 = "V81-QC"`.
Single source of truth: `devtools/qcterrainv81/QcTerrainV81.luau` `QcTerrainV81.Edits`.

| Fault | Edit | Before -> After |
|-------|------|-----------------|
| G1 | Ground_p1..p5_Base and _Road SizeZ / PosZ | 198 @ gz-89 -> 200 @ gz-90 (z gz-190..gz+10, touches p(i+1) exactly; 10 edits) |
| G1 | Ground_p6_Base, _Road | unchanged 198 @ gz-89 (lane end stays gz-188, 0 edits) |
| G1 | CanyonPanelL/R SizeZ / PosZ (p1..p5) | 196 @ gz-89 -> 200 @ gz-90 (20 edits) |
| G1 | CanyonPanelCapL/R SizeZ / PosZ (p1..p5) | 196.4 @ gz-89 -> 200.4 @ gz-90 (20 edits) |
| G1 | CanyonPanelGlowL/R SizeZ / PosZ (p1..p5) | 190 @ gz-89 -> 200 @ gz-90 (20 edits) |
| G1 | p6 canyon walls | SizeZ only: panel 196 -> 198, cap 196.4 -> 198.4, glow 190 -> 198, z unchanged (6 edits) |
| G2 | CurbL / CurbR PosX (all 6) | CX - 17.6 -> CX - 17.55 / CX + 17.6 -> CX + 17.55 (inner face on road edge -200.5 / -166.5; 12 edits) |
| G3 | Base, Road, Curb, Path p6 TexU / TexV | Base TexU 16 -> 16.2 (6), Base TexV 16 -> 200/12 = 16.6667 p1..p5 or 16.5 p6 (6); Road TexV 17 -> same as base (6); Curb TexV 8 -> 190/24 = 7.9167, 24 stone blocks over 190 studs (12); Path p6 TexV 20 -> 19.8 so 198 studs = 10 whole tiles (1); 31 edits |
| G4 | Path SizeZ / PosZ (all 6) | p1..p5: 140 @ gz-96 -> 200 @ gz-90; p6: 140 @ gz-96 -> 198 @ gz-89 (12 edits) |
| G4 | BorderExit PosZ (p1..p5) | gz-186.4 -> gz-188.4 (stays 0.4 inside the lane end; 5 edits) |
| G5 | GuardianNestDisc PosY; GuardianNestRing_1,3..15 PosY (all 6) | disc 16.25 -> 16.23; rings 16.28 -> 16.23; one flush 0.06 layer bottom 16.20 top 16.26 on the base; 54 edits |
| G6 | Plot1..5 Pad SizeX / SizeZ | 40 x 40 -> 40.9 x 41.3 (covers all 15 post footprints; 10 edits) |
| G6 | Plot1..5 Pedestal, FencePost_1..15, FenceCap_1..15, PlotGate_n_ArchBeam PosY | -0.05: pedestal 17.15 -> 17.10; posts 18.2 -> 18.15 (gate posts 20.85 -> 20.80); caps 19.9 -> 19.85 (gate caps 25.30 -> 25.25); arch beam 26.15 -> 26.10; 160 edits |
| G7 | p5 RunWall_8, RunWallCap_8 PosX | -183.5 -> -195.5 (2 edits) |
| G7 | p5 RunWallGlow_8_1 / _-1 PosX | -183.4296 -> -195.4296 / -183.5704 -> -195.5704 (keep the 0.0704 face offset; 2 edits) |
| G8 | YardFloor TexU / TexV | 32 / 32 -> 32.8 (20 tiles) / 32.6667 (12 tiles) (2 edits) |
| G8 | SafeBorder TexU | 24 -> 656/27 (24.2963, 27 tiles) (1 edit) |
| G8 | AvenueRunner TexV | 24 -> 208/9 (23.1111, 9 tiles) (1 edit) |

Edit count by `QcTerrainV81.editCounts`: **378 edits on 297 parts**. By property: PosX 16,
PosY 214, PosZ 51, SizeX 5, SizeZ 57, TexU 8, TexV 27 (16+214+51+5+57+8+27 = 378).
By fault row: G1 86, G2 12, G3 31, G4 17, G5 54, G6 170, G7 4, G8 4 (86+12+31+17+54+170+
4+4 = 378). `check_qcterrainv81.luau` confirms all 378 landed and exactly 297 parts changed.

Not in stage 1: G9 Pave world-grid offset. `OffsetStudsU/V` is a default-0 property; setting
it and restoring 0 leaves it serialised explicitly and breaks the byte-identical rollback
guarantee. G9 is in the stage 2 plan. PlotDoormat needed no edit (1 x 1 stud square tiles).

## 3. Stage 2: applied in 0.100.0 (actual edits)

Marker: `ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2"`.
Apply: `devtools/qcterrainv81/apply_qcterrainv81_s2.luau` (dry run by default, `--apply` writes,
second `--apply` is a no-op, rollback restores a byte-identical place).
Rollback: `devtools/qcterrainv81/rollback_qcterrainv81_s2.json`.

| Fault | Change | Edits | Parts | Proxies |
|-------|--------|-------|-------|---------|
| G9 | 16 Paves onto one 16-stud world grid (origin -312, 376) with OffsetStudsU/V; 3 parts already had offset 0; PaveCraftPad offV, PaveGradeLinkW offU and PaveServicePlaza offV are fixed | 29 | 16 | 0 |
| G10 | Lighten road tint (and p4 path tint) per zone to contrast >= 1.35: p1 Base #2E2B40 / Road #4A4560 (1.36); p2 #27304F / #4A6088 (1.42); p3 #20343D / #48606E (1.46); p4 #251F4E / #554B9A (1.38), p4 Path tint #B9A6FF; p5 #252E40 / #4C5D7A (1.41); p6 #1B172B / #4A4263 (1.47) | 13 | 7 | 0 |
| G11 | Curb glow width 0.22 -> 0.30 studs, centre x and top 16.45 kept | 12 | 12 | 0 |
| G12 | Curbs CanCollide = true; actual top 16.42; step above lane base 16.20 is 0.22 studs (under the 2.4 limit) | 12 | 12 | 0 |
| G13 | Recolour PlotPath_1..5 / DividerPath_1..4 to plaza navy #3D4E78, share hub_plaza texture grid on the 9 parts, DividerPath top 16.17 -> 16.16; add 9 TerrainV78_hub_plaza Texture children (Face Top, 16 x 16, world-grid offsets, content rbxassetid://127418323810587) | 22 | 9 | +9 Texture children |

Stage 2 total: **88 edits on 56 parts**, 0 BaseParts added or removed, +9 Texture children
(Texture count 424 -> 433). The budget formula does not count Texture children, so measured
proxies stay 2,830 / 3,000; worst case including the 9 new Texture children is 2,839 / 3,000.
On the 0.89.0 audit snapshot that was 2,975 + 9 = 2,984. Dry run, second apply no-op and
byte-identical rollback were proved on temp copies before the real place was touched:
baseline sha256 `47d0514b3c5081edc4f3bd6f26113a6ce9be685af5beafdbabe1f73c3d0ee869`,
applied sha256 `8e8872a011435c95ee3bf43c9ee2a3c7e087db03525c02273db6ef16cbe65c7b`,
rollback restored the baseline sha256. `check_qcterrainv81_s2.luau` passes 12/12.

## 4. Stage 3: plan only (costed, no code in this pass)

| ID | Plan | Parts | Proxies |
|----|------|-------|---------|
| S3-1 | Lane rebuild: fold 6 non-colliding detail parts per zone (CurbGlowL/R, BorderEntry/Exit, Drain/Puddle hosts into one 512 x 1024 alpha atlas per zone) into 3 parts: lane base, road, one decal host | -30 | -30 |
| S3-2 | Signature path 6 -> 8 studs wide (x -187.5..-179.5) and path_pN re-tiled 8 x 20: 80 px at 60 studs, dash crosses in 0.08 s instead of 0.06 s (6 edits) | 0 | 0 |
| S3-3 | Paved links from each plot lane path to the speed ring (cx + 11.85, 680.35) and helper ring (cx + 16.9, 680.35): 2 parts per plot, top 16.16 | +10 | +10 |
| S3-4 | 2-stud wedge ramp per plot from doormat (16.16) to pad (16.60) at z 684.35..686.35, keeps hatch pad r 8.2 at 705 clear | +5 | +5 |
| S3-5 | Phone LOD for curb glow: drop the 12 Neon strips on low-end phones (SLOW MODE), saves 12 draw calls on weak devices only | 0 | 0 |

Stage 3 total: -15 parts, -15 proxies.

### Budget projection (cap 3,000 parts and 3,000 proxies)

| Point | Workspace parts | Parts total | Proxies |
|-------|-----------------|-------------|---------|
| Audit snapshot 0.89.0 (pre perf pass) | 2,071 | 2,964 | 2,975 |
| Main 0.90.0 today (perf pass landed) | 1,926 | 2,819 | 2,830 |
| After stage 1 (this pass, 0 delta) | 1,926 | 2,819 | 2,830 (margin 170) |
| After stage 2 (+9 proxies) | 1,926 | 2,819 | 2,839 (margin 161) |
| After stage 3 (-15 parts, -15 proxies) | 1,911 | 2,804 | 2,824 (margin 176) |

Nothing planned reaches 3,000 parts or 3,000 proxies. Stage 1 is strictly 0 parts added /
0 removed.

## 5. Files built

- `devtools/qcterrainv81/QcTerrainV81.luau`: pure module (`--!strict`, no Roblox API): fault
  list, budget, stage 2 and stage 3 plans, Pave table, `buildEdits()` (378 anchored edits),
  `transformSnapshot`, `validate` (116 checks), count helpers.
- `devtools/qcterrainv81/apply_qcterrainv81.luau`: idempotent apply. Dry run by default;
  `--apply` writes; a second `--apply` prints `already applied` and writes nothing;
  `--rollback <json> --apply` restores the exact original CFrame, Size and Texture numbers
  per edited field and clears the marker. Every anchor and old value is checked before any
  write; any mismatch stops with nothing written. Rollback verified byte-identical on the
  0.89.0 snapshot (sha256 `86d9a551d19b33d2422bbe69e6c08e29711ed62f4e036ecd73b2d3ae019d1d4a`)
  and on main 0.90.0 (sha256 `6f56929cc72e48f6f2eaeb6492c3e1a4d28f86ecbbd6d8e21dcbd661e253864f`).
- `devtools/qcterrainv81/check_qcterrainv81.luau`: read-only proof; writes
  `check_report.txt`; exit 0/1. Checks the marker, GameConfig.Version unchanged, all 378
  edits landed, validators (116), change scope (exactly 297 parts changed, 0 unexpected),
  no class/BasePart/script/asset-id change, budget <= 3,000 and equal to baseline.
- `devtools/tests/qcterrainv81_tests.luau`: 14 failing-first tests registered in
  `devtools/verify.mjs` (`TEST_FILES`). Each fault test builds BEFORE from the live place
  (or by reverting when applied) and AFTER from `Edits`, proves the fault exists before and
  is gone after.
- `devtools/qcterrainv81/export_render_dump.luau`, `render_qcterrain.py`: software render
  pipeline (no Studio), reuses `terrain_v78/render_terrain.py`.
- `promo/qcterrain_v81/`: 28 labelled PNGs: `top_down_before.png`,
  `top_down_after.png`, `zone_pN_{before,after}_{20,60}.png` (24 files, 390 x 844 phone),
  `contact_sheet_{before,after}_390x844.png`. Every image is labelled
  `SOFTWARE RENDER - not Roblox Studio`.
- `devtools/qcterrainv81/rollback_v81.json` is written by `--apply` on the publisher's
  machine and is not committed. `devtools/qcterrainv81/check_report.txt` is written by the
  check script.

## 6. Existing test pins changed (with a pending/applied branch)

The marker `Workspace.MapAdditions.QcTerrainV81 = "V81-QC"` selects the applied pins. With
the marker absent the old 0.78.0 pins apply, so both states pass:

- `devtools/tests/terrain_v78_tests.luau`: base/road SizeZ and centre Z (p1..p5 200 @ gz-90),
  p6 path SizeZ/PosZ, path SizeZ/PosZ, BorderExit Z (p1..p5 gz-188.4), CurbL/R X (+-17.55),
  Texture StudsPerTileU/V via the QcTerrainV81 edit table (base, road, curb, path p6,
  YardFloor, SafeBorder, AvenueRunner), hub fixed part Pin (Plot1/3/5 Pad SizeX 40.9,
  SizeZ 41.3).
- `devtools/tests/sectionsv78_tests.luau`: gate posts y 20.80, gate caps y 25.25, arch beam
  y 26.10.
- `devtools/qcterrainv81/QcTerrainV81S2.luau`: stage 2 pure module (88 edits on 56 parts,
  validators, colour maps, contrast helpers).
- `devtools/qcterrainv81/apply_qcterrainv81_s2.luau`: stage 2 apply/rollback with marker
  `ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2"` and byte-identical rollback.
- `devtools/qcterrainv81/check_qcterrainv81_s2.luau`: stage 2 read-only proof (12 checks).
- `devtools/qcterrainv81/rollback_qcterrainv81_s2.json`: stage 2 rollback manifest.
- `devtools/tests/qcterrainv81s2_tests.luau`: 11 stage 2 tests registered in `verify.mjs`.

## 7. Publisher commands (exact)

Run from the repo root. Stage 1 does not change GameConfig.Version.

```
# 1. dry run (default): validates all 378 anchors and old values, writes nothing
lune run devtools/qcterrainv81/apply_qcterrainv81.luau

# 2. apply: writes Place1.rbxl and devtools/qcterrainv81/rollback_v81.json
lune run devtools/qcterrainv81/apply_qcterrainv81.luau --apply

# 3. check: read-only proof, writes devtools/qcterrainv81/check_report.txt (exit 0 = PASS)
lune run devtools/qcterrainv81/check_qcterrainv81.luau --baseline Place1.rbxl --place Place1.rbxl

# 4. rollback: restores the place byte-identical to the source, clears the marker
lune run devtools/qcterrainv81/apply_qcterrainv81.luau --rollback --apply

# on a copy instead (keeps Place1.rbxl untouched):
cp Place1.rbxl /tmp/Place_qct.rbxl
lune run devtools/qcterrainv81/apply_qcterrainv81.luau --apply --place /tmp/Place_qct.rbxl
lune run devtools/qcterrainv81/check_qcterrainv81.luau --baseline Place1.rbxl --place /tmp/Place_qct.rbxl
lune run devtools/qcterrainv81/apply_qcterrainv81.luau --rollback /tmp/Place_qct.rbxl.rollback_v81.json --apply --place /tmp/Place_qct.rbxl
sha256sum Place1.rbxl /tmp/Place_qct.rbxl   # equal
```

Stage 2 commands (0.100.0, run from repo root):

```
# 1. dry run (default)
lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau

# 2. apply: writes Place1.rbxl and devtools/qcterrainv81/rollback_qcterrainv81_s2.json
lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau --apply

# 3. check: read-only proof (12 checks, exit 0 = PASS)
lune run devtools/qcterrainv81/check_qcterrainv81_s2.luau --baseline Place1.rbxl --place Place1.rbxl

# 4. rollback: restores the place byte-identical and clears the marker
lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau --rollback devtools/qcterrainv81/rollback_qcterrainv81_s2.json --apply

# 5. version bump: 0.99.0 -> 0.100.0
lune run devtools/qcunitv81/apply_version_v100.luau --apply
```

Re-render the promo images:

```
lune run devtools/qcterrainv81/export_render_dump.luau Place1.rbxl /tmp/qct_before.json
lune run devtools/qcterrainv81/export_render_dump.luau /tmp/Place_qct.rbxl /tmp/qct_after.json
python3 devtools/qcterrainv81/render_qcterrain.py --before /tmp/qct_before.json --after /tmp/qct_after.json
```

## 8. Gate, tests and what was not verified

`cd devtools && ./verify.sh` on current main tree (0.90.0): **OVERALL: PASS (19/19 checks passed, 97.3s)**.
Lune tests: 1070 passed, 0 failed, 1070 total (14 of them `tests/qcterrainv81_tests.luau`,
baseline was 1056). Selene: 0 errors, 85 warnings. Luau type check: 1394 errors (1394 known
baseline, 0 new), 19 warnings. StyLua: 369 unformatted (369 known baseline, 0 new). Perf
budget: 8/8 within cap; price sweep version 0.89.0, 94/94. `check_qcterrainv81.luau` on the
applied copy: 10 passed, 0 failed -> PASS (report in `devtools/qcterrainv81/check_report.txt`).
Rollback on a copy: sha256 `86d9a551d19b33d2422bbe69e6c08e29711ed62f4e036ecd73b2d3ae019d1d4a`
before and after, second `--apply` wrote nothing (`already applied`).

Not verified here: no Roblox Studio was opened, so the look of stage 1 under live
zone lighting, the p5 wall move against any runtime wall-run anchor, and walk feel (G12
CanCollide at stage 2) were not played. Renders are software previews, not Studio frames.
The brief's 2,982 proxy number was not reproduced; the repo formula measures 2,975.
Rollback byte-identity was verified on a copy of `Place1.rbxl` (sha256 equal); it was not
run on `Place1.rbxl` itself because this pass must not edit that file.

### Applied in 0.100.0: gate results

`cd devtools && ./verify.sh` on the 0.100.0 tree: **OVERALL: PASS (19/19 checks passed, 51.0s)**.
Lune tests: 1086 passed, 0 failed. Launch check: 15/15 (Lune 22/22). R15 accessories: 61
characters, all standard R15 bodies, max 2984/3000 unit accessory tris and 2996/3000 guardian
accessory tris. Spec match: PASS. Price sweep: version 0.100.0, 94/94. Perf budget: 8/8
within cap. Pacing gate: 16/16. Selene: 0 errors. Luau type check: 1394 known baseline,
0 new. StyLua: 381 baselined, 0 new. `check_qcterrainv81_s2.luau` on the applied place:
12 passed, 0 failed -> PASS (report in `devtools/qcterrainv81/check_report_s2.txt`).
`GameConfig.Version` is 0.100.0 and the place is published as Roblox v95.

Not verified: no Roblox Studio or phone session was opened, so the look of stage 2 under live
zone lighting, curb step feel in play, and walk paths in the real build were not played.
