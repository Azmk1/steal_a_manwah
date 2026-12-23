# Zone props - entry signs, street props, market props and the safe zone floor emblem

27 static 3D models for Steal a Manhwa Pack, built with the prop kit pipeline (`propkit/prop_common.py`
primitives, headless Blender 4.5.18) and uploaded with `tools/unitpipe/import_unit.mjs --static` to group
`5809182`. This kit builds, previews, makes one reference sheet per model and uploads the models; it never
edits or publishes `Place1.rbxl`, `blender/`, `audio/`, `promo/` or `refsheets/`. A later chat inserts the
models (the Landmarks and Animation Wiring chat owns the place right now).

| Set | Count | Ids | Size W x H x D (studs) | Parts | Tris | Budget |
| --- | ---: | --- | --- | ---: | ---: | ---: |
| Zone entry signs | 6 | `zone_sign_p1` .. `zone_sign_p6` | 4.40 x 5.73 x 1.36 | 11 | 1,084 | 2,000 |
| Street bins | 6 | `bin_p1` .. `bin_p6` | 1.42 x 2.42 x 1.42 | 8 | 388 | 600 |
| Street benches | 6 | `bench_p1` .. `bench_p6` | 3.60 x 1.97 x 1.33 | 12 | 592 | 800 |
| Street planters | 6 | `planter_p1` .. `planter_p6` | 2.44 x 2.57 x 2.44 | 6 | 532 | 750 |
| Market crate stack | 1 | `market_crate_stack` | 2.46 x 2.78 x 2.43 | 8 | 528 | 800 |
| Market sandwich board | 1 | `market_sandwich_board` | 3.14 x 3.66 x 2.47 | 8 | 396 | 700 |
| Safe zone floor emblem | 1 | `safe_zone_emblem` | 10.00 x 0.62 x 10.74 | 5 | 660 | 900 |

**Totals:** 27 models, 27 reference sheets (`sheets/<id>.png`), 27 previews (`previews/<id>.png`).
Triangle range for all 27 models: **388 to 1,084**. Street props: **388 to 592**, every one under the
900-triangle limit. Uploaded ids, part names, glow parts, `Base` and `Panel` data: [asset_ids.json](asset_ids.json)
and the generated table [MODELS.md](MODELS.md).

## Naming rules

| Thing | Rule | Examples |
| --- | --- | --- |
| Zone entry signs | `zone_sign_pN`, N = zone number 1 to 6 | `zone_sign_p1`, `zone_sign_p6` |
| Street bins | `bin_pN`, one per zone | `bin_p1` .. `bin_p6` |
| Street benches | `bench_pN`, one per zone | `bench_p1` .. `bench_p6` |
| Street planters | `planter_pN`, one per zone | `planter_p1` .. `planter_p6` |
| Market props | `market_<what>` | `market_crate_stack`, `market_sandwich_board` |
| Floor emblem | `safe_zone_emblem` | `safe_zone_emblem` |
| Main part (every model) | `Base`, sits on the floor at y = 0 | `Base` |
| Blank text panel | `Panel`, separate flat part, never Neon | `Panel` |
| Neon accent parts | only names with `Accent` or `Glow`, thin strips, `Material = Neon` | `AccentStripTop`, `BinAccent`, `EmblemGlow` |
| Other parts | clear PascalCase names, `_L` / `_R` for left / right pairs | `FrameBezel`, `Leg_L`, `FootCap_R` |
| Asset display name | `Pack <id>` (written by `import_unit.mjs --static`) | `Pack zone_sign_p1` |
| Files | `specs/<id>.json`, `sheets/<id>.png`, `previews/<id>.png`, `out/upload/Pack_<modelId>.lua` | |

Part names in full:

- **Zone sign** (11 parts, identical on all six): `Base`, `Frame`, `FrameBezel`, `Panel`, `SignHeader`,
  `AccentStripTop`, `AccentStrip_L`, `AccentStrip_R`, `FootCap_L`, `FootCap_R`, `CrestDiamond`.
- **Bin** (8): `Base`, `BinBandLow`, `BinBandHigh`, `BinRim`, `BinLid`, `BinKnob`, `BinSlot`, `BinAccent`.
- **Bench** (12): `Base`, `Leg_L`, `Leg_R`, `Seat`, `Backrest`, `BackPost_L`, `BackPost_R`, `BenchDivider`,
  `FootCap_L`, `FootCap_R`, `BenchAccent_Seat`, `BenchAccent_Back`.
- **Planter** (6): `Base`, `PlanterRim`, `Soil`, `Shrub`, `Flowers`, `PlanterAccent`.
- **Crate stack** (8): `Base`, `CrateA_Bands`, `CrateA_Label`, `CrateB`, `CrateB_Bands`, `CrateC`,
  `CrateC_Band`, `CrateTopBook`. No Neon parts.
- **Sandwich board** (8): `Base`, `BoardFront`, `BoardBack`, `TopHinge`, `PanelBezel`, `Panel`,
  `AccentStripTop`, `AccentStripBase`.
- **Safe zone emblem** (5): `Base`, `ShieldTrim`, `ShieldField`, `EmblemGlow`, `EmblemCore`.

## Sign panels

The game writes the zone title (or market text) as **plain text** on a `SurfaceGui` on the `Front` face of
the separate `Panel` part. Panels are flat, dark (`#0B1322` on signs, `#061022` on the sandwich board), not
Neon, and larger than the 2 x 1 stud minimum so text reads from 20 studs away (a player is about 5 studs tall).

| Model | Part | Surface size (W x H) | Slab | Centre (x, y, z) | Front face | Notes |
| --- | --- | --- | ---: | --- | --- | --- |
| `zone_sign_p1` .. `zone_sign_p6` | `Panel` | **3.60 x 2.10 studs** | 0.14 | (0.00, 3.98, -0.345) | -Z | same size, centre and frame on all six signs |
| `market_sandwich_board` | `Panel` | **2.50 x 2.30 studs** | 0.14 | (0.00, 1.89, -0.755) | -Z, tilted 10 deg back | measured AABB 2.50 x 2.29 x 0.54 because of the tilt |

All six zone signs share one frame shape: `Base` foot 3.90 x 1.30 studs with a step and a 0.92-wide post,
`Frame` board 4.40 x 2.96 x 0.58 studs, steel `FrameBezel`, `SignHeader` cap and a gold `CrestDiamond`.
Only the palette changes between the six: the three Neon strips (`AccentStripTop`, `AccentStrip_L`,
`AccentStrip_R`) use the zone accent colour, everything else is the shared navy / steel / gold frame.

## Zone colour sets

| Zone | Manhwa (plain text) | Locale | Accent | Accent hex | Second colour | Dark | Preview floor / backdrop |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| p1 | The Sound of Your Heart | Newsstand Alley | warm orange | `#FF8A2B` | sunny yellow `#FFD24A` | `#1B2A4A` / `#101827` | `#4C8FE8` / `#12346E` |
| p2 | Lookism | Bookstore Row | cyan | `#00D4FF` | clean white `#F2F7FF` | `#1E2A52` / `#131B38` | `#805CE0` / `#4C2A96` |
| p3 | Wind Breaker | Print House | lime | `#C8F53A` | coral `#FF6A3D` | `#18294A` / `#0E1A33` | `#30A684` / `#0C685A` |
| p4 | Noblesse | Webtoon Studio | deep violet | `#5B33D6` | gold `#E8C15A` | `#161C40` / `#10152F` | `#FFA246` / `#16244A` |
| p5 | Tower of God | Archive Tower | teal | `#14C7B0` | amber `#FFC94A` | `#3E3B58` / `#24213A` | `#CEB2FF` / `#8462CC` |
| p6 | Solo Leveling | Finale Spire | red | `#F0384B` | violet `#8B4DFF` | `#1E1A38` / `#141128` | `#B03050` / `#58142A` |

Every zone gets the same four models: `zone_sign_pN`, `bin_pN`, `bench_pN`, `planter_pN`. The zone accent
is the Neon strip colour on all four. Real manhwa titles stay plain text: no title, logo or cover art is
baked into any mesh or texture.

## Model rules (checked by `build_zoneprop.py`)

- **Scale and origin**: 1 unit = 1 stud; origin = ground centre, y = 0 is the floor, front faces -Z, left is -X.
- **`Base` main part** on the floor at y = 0 in all 27 models, and every other part touches or overlaps
  `Base` (directly or through another part) so nothing floats.
- **No thin parts**: every part is at least 0.12 studs thick on every axis (the flat `Panel` is 0.14).
- **Vertex colours**: one white export material with `COLOR_0` on every primitive (checked in the GLB).
- **Neon only on accent strips**: parts whose faces use a glow colour get `material = "Neon"` in the rest
  table; their names must contain `Accent` or `Glow`, their thinnest side is at most 0.24 studs, and no part
  may mix glow and non-glow faces. `Panel` is never Neon. `market_crate_stack` has no Neon at all.
- **Triangle budgets**: printed on every reference sheet and recorded in `asset_ids.json`
  (`triBudget`). Street props must also stay under 900 triangles (`kind` = `bin`, `bench`, `planter`).
- **Zone signs**: 5 to 7 studs tall (5.73), shared frame shape, separate flat `Panel` >= 2 x 1 studs.
- **Sandwich board**: separate flat `Panel` >= 2 x 1 studs (2.50 x 2.30), tilted with the A-frame front.
- **Safe zone emblem**: flat plate exactly 10.00 studs wide, 0.62 studs tall (players walk over it), shield
  outline: 10-stud top edge, shoulders, angled V to the tip; `Base` is not Neon, `EmblemGlow` is the Neon
  outline, `EmblemCore` is a gold shield.
- **No scripts**: every upload is a static Model (`--static`), no code in any asset.

## Files

```
zoneprops/
  README.md              this file
  make_specs.py          design table: writes all 27 specs/*.json (zone colours, sizes, budgets, palette, do/don't)
  zoneprop_models.py     geometry builders for the seven kinds + validate_zoneprop checks
  build_zoneprop.py      build one model: GLB, clips JSON, .blend, 3/4 preview, build.json, checks
  render_sheet_views.py  Blender side of the sheet: 4 orthographic views + metrics.json
  make_sheets.py         Pillow layout: sheets/<id>.png (7 house-style blocks, tri budget printed)
  upload_all.sh          uploads the 27 models with tools/unitpipe/import_unit.mjs (restartable, group 5809182)
  assemble.py            writes asset_ids.json and MODELS.md from out/ + out/upload/manifest.json
  specs/<id>.json        27 specs
  sheets/<id>.png        27 reference sheets (1680 px wide)
  previews/<id>.png      27 3/4 Cycles CPU previews (640 x 520, 12 samples)
  asset_ids.json         uploaded ids, triangles, budgets, parts, Base and Panel data (source of truth)
  MODELS.md              generated id table (do not edit by hand)
  out/                   build + upload output (gitignored)
```

`zoneprop_models.py` reuses `propkit/prop_common.py` and the `blender/unit_geom.py` primitives without
changing any file in `propkit/`, `blender/` or `refsheets/` (sheets use the Poppins fonts in `refsheets/fonts/`).

## Build, sheet, upload, assemble

Run from the repo root (needs `bash blender/install_blender.sh` once and `pip install pillow`):

```bash
# 1. Write the 27 specs from the design table
python3 zoneprops/make_specs.py

# 2. Build + 3/4 preview + checks for every model (about 8-13 s each)
for s in zoneprops/specs/*.json; do
  blender/blender --background --factory-startup --python-exit-code 1 \
    --python zoneprops/build_zoneprop.py -- --spec "$s" --samples 12
done
# --no-render skips the preview (~0.4 s per model).

# 3. Reference sheet for every model: renders the 4 views (about 10 s) then writes sheets/<id>.png
python3 zoneprops/make_sheets.py --all
# one model: python3 zoneprops/make_sheets.py zone_sign_p1
# layout only, reuse the existing views: python3 zoneprops/make_sheets.py --all --no-views

# 4. Upload the 27 static Models to group 5809182 (needs ROBLOX_API_KEY)
bash zoneprops/upload_all.sh

# 5. Write asset_ids.json and MODELS.md
python3 zoneprops/assemble.py
```

`build_zoneprop.py` refuses to finish if a check fails and prints `ZONEPROP_OK {...}` with parts,
triangles, budget and size. `make_sheets.py` prints `SHEET_OK <id>` and fails if a sheet would show a
SPEC vs MODEL mismatch. The uploader writes `Pack_<modelAssetId>.lua`, `<modelAssetId>.json` and
`manifest.json` to `zoneprops/out/upload/`.

## How the game uses the assets

- `asset_ids.json` -> `models.<id>.modelAssetId`; `byZone.pN` lists the four models of each zone
  (`sign`, `bin`, `bench`, `planter`); `ids` is a flat id map.
- Static Models spawn like the other prop kit props: rebuild the named anchored MeshParts around the origin
  (origin = ground centre, front = -Z), set `Material = Neon` on `glowParts` (and only on those).
- **Zone signs**: put a `SurfaceGui` on the `Front` face of `Panel` (3.60 x 2.10 studs) with the zone title
  from `GameConfig.ZoneTitles` as plain text. `Panel` is dark and not Neon so light text stays readable.
- **Sandwich board**: put a `SurfaceGui` on the `Front` face of `Panel` (2.50 x 2.30 studs) for market text.
- **Safe zone emblem**: lay it flat on the base entrance floor at `SafeZoneZ = 380` with the shield top
  edge (-Z) toward the gate; the plate is 0.62 studs tall, so players walk over it.
- **Lane clearance**: signs stand on a 3.90 x 1.30 stud foot at the lane edge; bins 1.42 x 1.42, benches
  3.60 x 1.33 and planters 2.44 x 2.44 studs; place them at the lane edge or beside stalls, never in the road.

## Checks run here

- `build_zoneprop.py` ran for all 27 models and every check passed: `Base` on the floor at y = 0, every part
  connected to `Base`, minimum part dimension 0.12 studs, Neon only on `Accent*` / `*Glow` strip parts,
  triangles within budget (street props under 900), `Panel` flat and at least 2 x 1 studs and not Neon on
  the signs and the sandwich board, emblem width 10.00 studs and flat, spec size vs measured size within
  0.35 studs, GLB nodes match the part list and every primitive has `COLOR_0`.
- Zone signs p1..p6 have identical part names, part count (11), sizes (4.40 x 5.73 x 1.36) and triangle
  count (1,084); only the palette differs.
- `make_sheets.py --all` wrote 27 sheets with no SPEC vs MODEL mismatch box; the triangle budget and measured
  triangles are printed on every sheet.
- `tools/unitpipe/import_unit.mjs --static --dry-run` converted all 27 rest tables before upload.
- Previews and sheets were reviewed as images: accent strips, blank panels, shrub/flowers, crate stack and
  the shield emblem read as designed.

## Not verified in engine

There is no Roblox Studio or live server in this chat. The upload key can upload but cannot download or
inspect assets, so these were not seen inside Roblox: the MeshPart names Roblox creates from the GLB nodes
(same assumption as the units, packs, prop kit and landmarks), how Roblox maps `COLOR_0`, facing direction,
how the Neon strips look in live map lighting, `SurfaceGui` text fit on `Panel`, and how the models sit in
the lanes. The first in-game check should spawn one of each kind, confirm the part names (including `Base`
and `Panel`), and check that the six signs read as one family at lane distance.

## First three props to place

1. **`safe_zone_emblem`** at the base entrance (`SafeZoneZ = 380`): the flat shield plate marks the safe
   floor first and costs only 660 triangles.
2. **`zone_sign_p1`** at the Newsstand Alley entry (then the other five signs): the signs are the main
   landmark players read from 20 studs away and the first thing that needs the title text.
3. **`market_sandwich_board`** by the base market stalls: the blank front `Panel` gives the market its first
   readable text spot and it points players toward the stalls.
