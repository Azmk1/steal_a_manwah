# Terrain Ground Pass - 0.78.0

Pass: Terrain Ground Pass. Version label: `0.78.0` (major.minor.patch form).
Status: **models and design only**. Nothing in this pass edited `Place1.rbxl`; the
publisher chat applies it with the copy-paste handoff in section 9.

State of main at sync (2026-12-25): this pass was merged on top of `a2c44af` (0.79.0,
Roblox v72). Passes 0.77.0, 0.78.0 and 0.79.0 merged while this pass waited. Re-checked
against that `Place1.rbxl` (sha256 `ca155edb78217c276aa22f3eda2dab0a856b839786331846fdb9242a9b60e7a5`):
the dry run still finds all 80 anchors (140 parts, 0 already gone), and the counts in
section 6 do not change. `devtools/zonedetail/` is unchanged since 0.76.0. Version pins in
section 9 were written against 0.76.0; on main they now name 0.79.0, so read "0.76.0" there
as "the current live version" and let the publisher choose the release number.
Reference: the locked layout and the zone detail rules of [ZONE_DETAIL.md](ZONE_DETAIL.md),
and the phone part budget of [PERF_V67.md](PERF_V67.md).

| What | Where |
| --- | --- |
| Plan (this file) | `docs/TERRAIN_V78.md` |
| Material and texture sheet | `terrain_v78/textures/` (17 PNG, `material_sheet.png`, `asset_ids.json`, `texture_stats.json`) |
| Design table, report, tables | `terrain_v78/terrain_spec.json`, `report.json`, `part_table.md` |
| Place tools | `terrain_v78/apply_terrain_v78.luau`, `terrain_v78/build_spec.py`, `terrain_v78/render_terrain.py`, `terrain_v78/export_render_dump.luau` |
| Test | `terrain_v78/terrain_v78_tests.luau` (9 checks) |
| Updated ZoneDetail sources | `terrain_v78/zonedetail/` |
| Renders | `promo/terrain_v78/` (top-down map, 6 zone shots, 4 contact sheets) |
| Folder notes | [terrain_v78/README.md](../terrain_v78/README.md), [promo/terrain_v78/README.md](../promo/terrain_v78/README.md) |

## 1. Locked layout (not changed)

| Zone | Name | Manhwa title (plain text) | Accent | Second colour | Gate z | Gate Speed | Lane centre z |
| --- | --- | --- | --- | --- | ---: | ---: | ---: |
| p1 | Newsstand Alley | The Sound of Your Heart | `#FF8A2B` | `#FFD24A` | 366 | 0 | 277 |
| p2 | Bookstore Row | Lookism | `#00D4FF` | `#F2F7FF` | 166 | 100 | 77 |
| p3 | Print House | Wind Breaker | `#C8F53A` | `#FF6A3D` | -34 | 200 | -123 |
| p4 | Webtoon Studio | Noblesse | `#5B33D6` | `#E8C15A` | -234 | 300 | -323 |
| p5 | Archive Tower | Tower of God | `#14C7B0` | `#FFC94A` | -434 | 400 | -523 |
| p6 | Finale Spire | Solo Leveling | `#F0384B` | `#8B4DFF` | -634 | 500 | -723 |

- One safe zone with five gated home plots in a row facing it: unchanged.
- Every lane is 162 studs wide and 198 studs long, centred on x = -183.5. The road is
  34 studs wide in the lane centre. The lane floor top stays at y = 16.20 and the road
  top stays at y = 16.22.
- Packs stay half-buried at their spot, with rubble and their own VFX around them.
- Titles are plain text only, no cover art. No paid items. One helper type. Gate green.
- Dark navy glass GUI stays; no GUI file is touched by this pass.

## 2. Current ground (0.76.0 place)

Read from `Place1.rbxl` (saved part scan):

- **Lane slab** `Lanes.Lane_pN_*`: one flat SmoothPlastic block 162 x 0.2 x 198, top 16.20,
  plain zone colour (`#488EEC` p1, `#805CE0` p2, `#FFA246` p4). No texture.
- **Road** `ZoneDeco_pN.Road`: one flat **Marble** block 34 x 0.1 x 198, pale
  (`#D6E8FF`, `#EADEFA`, `#F4EAD2`, `#FFF2DC`). Two Neon guide lines `RoadGuide1` and
  `RoadGuide-1` (0.9 x 0.1 x 190, 15% transparent) run 16.1 studs left and right of the centre.
- **Seams** `ZoneDeco_pN.LaneSeam` (162 x 0.2 x 2, lane colour) and `LaneSeamRoad` (34 x 0.1 x 2,
  marble) sit at the far end of p1 to p5. **p6 has no LaneSeam or LaneSeamRoad parts.**
- **Buried rubble** `ZoneDeco_pN.BuriedRubble`: 11 parts, `CardRubble_1..8` (plain Slate boxes
  1.1 to 1.9 studs wide, `#A29E9A` / `#C4C0BA`) and `CardShard_1..3` (0.4 x 1.1..1.5 x 0.4 Neon
  shards, `#00D4FF` in every zone).
- **ZoneDetail treatment** `ZoneDetail.Zone_pN.Treatment`: 2 Neon accent lines
  (`AccentLine_L/R`, 0.6 x 0.1 x 150), then 5 to 8 flat SmoothPlastic ground parts in one or two
  colours with 10% to 20% transparency (runners, bands, crosswalks, plates, a carpet, tiles, a
  rift and runes), 4 wall panels and 1 light part.
- **Hub** `MapAdditions.Yard` and `PlotYard`: `YardFloor` flat green `#68C660`; `SafeBorder`
  navy with 10% transparency; 16 `Pave*` parts and `AvenueRunner` in beige marble; 24 beige
  `#C8BEAA` borders; 5 plot `Pad` parts in marble; 5 beige `PlotDoormat` parts. No textures.

## 3. What is weak

1. The lane is a single flat colour block. At running height there is no scale, no slab joint
   and no surface detail, so speed and distance read poorly.
2. The centre road is pale **Marble** with two Neon lines. It looks like a bright runway and
   fights the dark navy glass GUI and the dark zone walls.
3. The hub mixes bright green lawn, beige marble paths and beige borders. Four colours from a
   different palette sit next to the dark zones.
4. Zone ground art is 5 to 8 loose flat rectangles with alpha. The pieces do not line up with
   the road, the curbs or the gate, and they add up to 64 parts in `Treatment`.
5. There are no curbs, no real road edge, no drains, no puddles and no manhole covers, so the
   road has no edge detail and no story.
6. Rubble is 11 plain boxes and 3 identical cyan shards in every zone, in colours that do not
   belong to the zone palette.
7. Nothing marks where one zone ends and the next begins except a recoloured seam slab.
8. No ground anywhere uses a texture, though the rest of the game already uses generated PNG
   textures (cards, signs, props).

## 4. New design

### 4.1 Common structure: 20 new parts per zone

All new ground lives in `Workspace.MapAdditions.Terrain`, one folder `Zone_p1` .. `Zone_p6`
per zone with 20 Block Parts each (120 parts total, 12 triangles each = 1,440 triangles).
Every part has the attributes `TerrainRole`, `TerrainZone`, `TerrainTexture` and `TerrainV78`.

| # | Part | Role | Size (x, y, z) | Top y | Material | Texture | Collide |
| ---: | --- | --- | --- | ---: | --- | --- | --- |
| 1 | `Ground_pN_Base` | base | 162 x 0.2 x 198 | 16.20 | SmoothPlastic | `slab_apron` (tinted) | yes |
| 2 | `Ground_pN_Road` | road | 34 x 0.08 x 198 | 16.22 | SmoothPlastic | `asphalt_road` (tinted) | yes |
| 3 | `Ground_pN_Path` | path | 6 x 0.05 x 140 | 16.26 | SmoothPlastic | `path_pN` | no |
| 4-5 | `Ground_pN_CurbL` / `CurbR` | curb | 1.1 x 0.3 x 190 | 16.42 | SmoothPlastic | `curb_stone` | no |
| 6-7 | `Ground_pN_CurbGlowL` / `CurbGlowR` | curb_glow | 0.22 x 0.04 x 176 | 16.45 | Neon (zone accent, 5% alpha) | - | no |
| 8 | `Ground_pN_BorderEntry` | border | 154 x 0.06 x 2.4 | 16.29 | Neon (zone accent, 8% alpha) | - | no |
| 9 | `Ground_pN_BorderExit` | border | 154 x 0.06 x 2.4 | 16.29 | Neon (second colour, 8% alpha) | - | no |
| 10-11 | `Ground_pN_Drain1` / `Drain2` | drain | 2.8 x 0.05 x 1.4 | 16.27 | invisible base, alpha decal | `drain_grate` | no |
| 12-13 | `Ground_pN_Puddle1` / `Puddle2` | puddle | 5.6 x 0.04 x 4.2 / 4.6 x 0.04 x 3.45 | 16.25 | invisible base, alpha decal | `puddle` | no |
| 14 | `Ground_pN_Manhole` | manhole | 4.2 x 0.06 x 4.2 | 16.25 | invisible base, alpha decal | `manhole_cover` | no |
| 15-18 | `Ground_pN_Rubble1..4` | rubble | 0.95 to 1.7 studs wide, 0.16 to 0.7 high | 16.35 to 16.89 | Slate (zone rubble colours) | - | no |
| 19-20 | `Ground_pN_RubbleShard1..2` | rubble_shard | 0.20 x 0.95 x 0.20 / 0.18 x 1.10 x 0.18 | 17.10 / 17.23 | Neon (accent / second, 5% alpha) | - | no |

Design rules:

- **Heights do not change.** The base keeps the exact footprint and top of the old lane slab
  (16.20), the road keeps the old road top (16.22). Movement, raycasts and the map proof do
  not change. Only the base and the road collide; every detail part is `CanCollide = false`,
  `CanQuery = false`, `CanTouch = false`, `CastShadow = false`.
- **One texture per surface, tiled.** Base slabs tile every 16 studs, road asphalt every
  17 studs, the path every 6 x 20 studs, curbs every 1.1 x 8 studs.
- **Two tinted detail maps.** `slab_apron` and `asphalt_road` are grey detail maps. One upload
  serves six zone colours through `Texture.Color3`: the zone base colour and road colour
  (table below).
- **Alpha decals.** Drains, puddles and the manhole are PNG images with alpha. Each sits on
  its own invisible base part (`Transparency = 1`) and is drawn by one `Texture` child on the
  Top face. Empty texels show the road or slab below, so no transparent part is needed and
  the part never z-fights the road.
- **Seams, cracks and joints are in the textures**, not in parts: slab joints and hairline
  cracks in `slab_apron`, trunk cracks in `asphalt_road`, joints and bevels in `curb_stone`.
  This adds detail at zero part cost.
- **Curbs** run 190 studs on both road edges (x = CX - 17.6 and CX + 17.6) with a thin Neon
  inlay on the road side in the zone accent. **Seams** between zones are the entry and exit
  border strips (section 4.4).
- **Rubble ring** around the buried pack spot (-175.5, gate z - 21): 4 Slate chunks in the
  zone's own 3 rubble colours and 2 Neon shards in the zone accent and second colour. The pack
  spot itself is empty, so the pack mesh and its VFX keep their place.

### 4.2 Per-zone ground design

| Zone | Base colour (`slab_apron`) | Road colour (`asphalt_road`) | Path look (`path_pN`) | Cracks | Border strip entry / exit | Rubble colours |
| --- | --- | --- | --- | --- | --- | --- |
| p1 Newsstand Alley | `#2E2B40` dark plum slate | `#3A3648` | Awning stripes: orange `#FF8A2B` and sunny yellow `#FFD24A` on a dark plum channel | Warm hairline cracks across the apron slabs and three trunk cracks on the road | `#FF8A2B` / `#FFD24A` | `#6B6A82`, `#585770`, `#7C7B96` |
| p2 Bookstore Row | `#27304F` deep navy | `#303C5E` | Cyan runner `#00D4FF` with white dashed centre line and white chevrons | Cool blue hairline cracks and a crosswalk grid on the apron | `#00D4FF` / `#F2F7FF` | `#6A748C`, `#566078`, `#7C879F` |
| p3 Print House | `#20343D` ink teal | `#2A4049` | Registration plates alternating lime `#C8F53A` and coral `#FF6A3D` with halftone dots and crop marks | Ink-dark cracks and print roller seams on the apron | `#C8F53A` / `#FF6A3D` | `#66797F`, `#53656B`, `#7A8D93` |
| p4 Webtoon Studio | `#251F4E` violet navy | `#322B62` | Violet carpet `#5B33D6` with gold `#E8C15A` double border and diamond weave | Violet-grey hairline cracks and marble veins on the apron | `#5B33D6` / `#E8C15A` | `#6E6A8F`, `#5A567A`, `#827EA3` |
| p5 Archive Tower | `#252E40` stone navy | `#303A4E` | Flagstone runner: teal `#14C7B0` and dark slate stones with bevels | Stone joint cracks and moss-dark seams on the apron | `#14C7B0` / `#FFC94A` | `#66738A`, `#545F76`, `#7A879E` |
| p6 Finale Spire | `#1B172B` obsidian navy | `#261F3C` | Obsidian `#141128` strip with violet `#8B4DFF` fissures and crimson `#F0384B` rune bars (abstract blocks, no letters) | Obsidian fissures and hairline cracks on the apron | `#F0384B` / `#8B4DFF` | `#5F5A7A`, `#4B4666`, `#716C8C` |

Per zone, in words:

- **p1 Newsstand Alley (The Sound of Your Heart, `#FF8A2B`, gate Speed 0).** Warm dark plum
  apron, dark asphalt road, awning-striped path down the middle (orange and sunny yellow, like
  a shop awning), warm cracks, orange entry strip and sunny yellow exit strip. Rubble is warm
  grey-violet. Curb Neon inlay in orange `#FF8A2B`.
- **p2 Bookstore Row (Lookism, `#00D4FF`, gate Speed 100).** Deep navy apron with a faint
  crosswalk grid on the slab, blue-grey road, cyan runner with white dashes and chevrons
  (reads like a book spine). Cyan entry strip, near-white exit strip. Cool blue-grey rubble,
  cyan inlay.
- **p3 Print House (Wind Breaker, `#C8F53A`, gate Speed 200).** Ink-teal apron with roller
  seams, teal road, path built from registration plates that alternate lime and coral with
  halftone dots and crop marks. Lime entry strip, coral exit strip. Cool grey-teal rubble,
  lime inlay.
- **p4 Webtoon Studio (Noblesse, `#5B33D6`, gate Speed 300).** Violet-navy apron with marble
  veins, violet road, violet carpet path with a gold double border and diamond weave. Violet
  entry strip, gold exit strip. Violet-grey rubble, violet inlay.
- **p5 Archive Tower (Tower of God, `#14C7B0`, gate Speed 400).** Stone-navy apron with
  joint cracks, slate-blue road, flagstone runner in teal and dark slate. Teal entry strip,
  amber exit strip. Stone grey-blue rubble, teal inlay.
- **p6 Finale Spire (Solo Leveling, `#F0384B`, gate Speed 500).** Obsidian-navy apron with
  fissures, dark violet road, obsidian path with violet fissures and crimson rune bars
  (abstract blocks, no letters). Crimson entry strip, violet exit strip. Dark violet-grey
  rubble, crimson inlay.

Shared per zone:

- **Drains:** 2 steel slotted grates (2.8 x 1.4) that hug the curb on the road side, left at
  gate z - 64 and right at gate z - 132.
- **Puddles:** 2 rain puddles, left of centre at gate z - 56 (5.6 x 4.2) and right of centre at
  gate z - 110 (4.6 x 3.45), with a ripple and a sky reflection.
- **Manhole cover:** 1 round iron cover (4.2 x 4.2), alternating sides: p1 left at gate z - 92,
  p2 right at -122, p3 left at -148, p4 right at -88, p5 left at -110, p6 right at -96.

### 4.3 How the zones blend at the borders

- **Same footprint, no gaps.** Every zone base spans gate z - 188 to gate z + 10. Zone p1 ends
  at z = 178 and p2 starts at z = 176, so neighbours overlap 2 studs at each seam. A seam
  cannot open a hole at any distance.
- **Two colour lines per seam.** Each zone ends with its exit strip (`BorderExit`, second
  colour, 2.4 studs wide, centre gate z - 186.4) and starts with its entry strip
  (`BorderEntry`, zone accent, 2.4 studs wide, centre gate z + 8.4). At the p1/p2 seam the
  player sees the sunny yellow exit line of p1, about 2.8 studs of bare slab, then the cyan
  entry line of p2. The colours hand over from zone to zone; the locked accents stay separate.
- **Curbs and inlay stop short of the seam** (190 studs long, centred on the lane), so the
  corner where two zones meet is an open slab with two colour lines, not a pile of curb ends.
- **Roads are separate per zone** (own tint and own asphalt cracks) and end inside the
  overlap, so the road colour also changes at the seam under the colour lines.
- **Hub side.** The lane runs 10 studs past the gate line into the safe-zone side. The
  restyled Yard floor, paths, borders and plot pads (section 4.4) use the same dark navy
  family, so the lane meets a dark plaza instead of bright beige marble.
- **Nothing sits on the seam plane.** Objects on top sit 0.02 to 0.06 studs above the base or
  road, and alpha decals use an invisible base with the `Texture` child on the Top face.

### 4.4 Hub restyle (53 parts in place, 0 new parts)

| Target | Parts | Change | Texture |
| --- | ---: | --- | --- |
| `Yard.Floor.YardFloor` | 1 | `#68C660` -> `#3D7A54`, SmoothPlastic, transparency 0 | `hub_lawn` |
| `Yard.Floor.SafeBorder` | 1 | colour -> `#0E1D3A`, transparency 0.10 -> 0 | `hub_safe_band` |
| `Yard.Paths.Pave*` (16 paves) | 16 | beige marble -> dark plaza `#3D4E78`, SmoothPlastic | `hub_plaza` (tinted) |
| `Yard.Paths.AvenueRunner` | 1 | beige runner -> navy `#12224A`, SmoothPlastic | `hub_avenue` |
| `Yard.Paths` borders (24) | 24 | `#C8BEAA` -> steel blue `#4B5E86`, SmoothPlastic | - |
| `PlotYard.Plot1..5.Pad` | 5 | marble -> SmoothPlastic, colour `#E9E1CF` | `plot_pad` (tint `#FBF4E6`) |
| `PlotYard.Plot1..5.PlotDoormat` | 5 | beige -> navy `#33415F`, SmoothPlastic | `hub_plaza` (tint `#3D4E78`) |

No hub part is added, removed, moved or resized. 29 of the 53 parts get a `Texture` child
(the 24 borders stay plain colour).

## 5. Material and texture sheet

All 17 textures are generated by `terrain_v78/gen_textures.py`, **uploaded to creator group
5809182** with `terrain_v78/upload_textures.py` as Image assets named `TerrainV78_*`, and all
17 show moderation state **Approved**. Ids are recorded in
[`terrain_v78/textures/asset_ids.json`](../terrain_v78/textures/asset_ids.json) and shown on
[`material_sheet.png`](../terrain_v78/textures/material_sheet.png). Every PNG is under 200 KB
(largest 182 KB, all 17 together about 2.2 MB). The look is dark, clean and stylised in the
same navy/cyan family as the dark navy glass GUI, with the locked zone accent colours. No
cover art, no character likeness, no logos, no readable text or letters in any texture.

| Key | Upload name | Asset id | File | Pixels | Tile (studs U x V) | Size | Tinted | Used on |
| --- | --- | --- | --- | --- | --- | ---: | --- | --- |
| `slab_apron` | `TerrainV78_SlabApron` | 122155300810508 | `slab_apron.png` | 512 x 512 | 16 x 16 | 131 KB | yes | `Ground_pN_Base` |
| `asphalt_road` | `TerrainV78_AsphaltRoad` | 106800482226358 | `asphalt_road.png` | 512 x 512 | 17 x 17 | 164 KB | yes | `Ground_pN_Road` |
| `curb_stone` | `TerrainV78_CurbStone` | 112590430611044 | `curb_stone.png` | 256 x 512 | 1.1 x 8 | 104 KB | no | `Ground_pN_CurbL/R` |
| `path_p1` | `TerrainV78_PathP1` | 139663857251729 | `path_p1.png` | 512 x 512 | 6 x 20 | 176 KB | no | `Ground_p1_Path` |
| `path_p2` | `TerrainV78_PathP2` | 71906181042475 | `path_p2.png` | 512 x 512 | 6 x 20 | 152 KB | no | `Ground_p2_Path` |
| `path_p3` | `TerrainV78_PathP3` | 133639619986673 | `path_p3.png` | 512 x 512 | 6 x 20 | 174 KB | no | `Ground_p3_Path` |
| `path_p4` | `TerrainV78_PathP4` | 137091055174532 | `path_p4.png` | 512 x 512 | 6 x 20 | 178 KB | no | `Ground_p4_Path` |
| `path_p5` | `TerrainV78_PathP5` | 129033304763558 | `path_p5.png` | 512 x 512 | 6 x 20 | 170 KB | no | `Ground_p5_Path` |
| `path_p6` | `TerrainV78_PathP6` | 91256126434995 | `path_p6.png` | 512 x 512 | 6 x 20 | 166 KB | no | `Ground_p6_Path` |
| `drain_grate` | `TerrainV78_DrainGrate` | 117737958639446 | `drain_grate.png` | 512 x 256 | 2.8 x 1.4 | 19 KB | no | `Ground_pN_Drain1/2` (alpha decal) |
| `puddle` | `TerrainV78_Puddle` | 73712393742063 | `puddle.png` | 512 x 384 | 5.6 x 3.8 | 73 KB | no | `Ground_pN_Puddle1/2` (alpha decal) |
| `manhole_cover` | `TerrainV78_ManholeCover` | 109771368396583 | `manhole_cover.png` | 512 x 512 | 4.2 x 4.2 | 159 KB | no | `Ground_pN_Manhole` (alpha decal) |
| `hub_lawn` | `TerrainV78_HubLawn` | 89036216829563 | `hub_lawn.png` | 512 x 512 | 32 x 32 | 163 KB | no | `Yard.Floor.YardFloor` |
| `hub_plaza` | `TerrainV78_HubPlaza` | 127418323810587 | `hub_plaza.png` | 512 x 512 | 16 x 16 | 134 KB | yes | 16 `Pave*`, 5 `PlotDoormat` |
| `hub_safe_band` | `TerrainV78_HubSafeBand` | 104832832649181 | `hub_safe_band.png` | 1024 x 256 | 24 x 10 | 14 KB | no | `Yard.Floor.SafeBorder` |
| `hub_avenue` | `TerrainV78_HubAvenue` | 76841213949187 | `hub_avenue.png` | 256 x 512 | 4.2 x 24 | 8 KB | no | `Yard.Paths.AvenueRunner` |
| `plot_pad` | `TerrainV78_PlotPad` | 95549978035895 | `plot_pad.png` | 512 x 512 | 20 x 20 | 166 KB | yes | `PlotYard.PlotN.Pad` |

Look of each texture:

- `slab_apron`: large ashlar apron slabs, bevels, joints, hairline cracks (grey detail map).
- `asphalt_road`: fine aggregate asphalt grain, worn lanes, three trunk cracks (grey detail map).
- `curb_stone`: dark steel-blue stone curb blocks with bevels and joints.
- `path_p1..p6`: the six path looks of section 4.2.
- `drain_grate`: steel slotted grate with bolts, alpha PNG.
- `puddle`: stylised rain puddle with ripple and sky reflection, alpha PNG.
- `manhole_cover`: round iron cover with bolts and a radial pattern, alpha PNG.
- `hub_lawn`: dark stylised lawn with mowing stripes and leaf flecks.
- `hub_plaza`: dark navy plaza tiles with inlay lines and corner studs (grey detail map).
- `hub_safe_band`: navy glass safe-zone band with cyan edge lines and chevron ticks.
- `hub_avenue`: navy avenue runner with cyan dashes and chevrons toward the plots.
- `plot_pad`: cream plot-yard tiles with joins, speckle and corner ticks (grey detail map).

On the placed parts the `Texture` child uses `Face = Top`, `TextureContent = rbxassetid://<id>`
and `StudsPerTileU/V` from the tile column. Tinted maps also set `Color3` to the zone colour.

## 6. Part and triangle table

All parts removed and all parts added are Block Parts (12 triangles each). Numbers match
`terrain_v78/report.json` and `terrain_v78/part_table.md`.

| Item | Parts | Triangles |
| --- | ---: | ---: |
| Old ground parts removed (6 zones) | 140 | 1,680 |
| New Terrain parts added (6 zones) | 120 | 1,440 |
| Net change (zones) | -20 | -240 |
| Hub in-place restyle (Yard + 5 plots, no new parts) | 0 | 0 |
| **Workspace saved parts (measure_v67)** | **2,026 -> 2,006** | |
| Runtime parts (unchanged) | 893 | |
| **Parts total (Workspace + runtime)** | **2,919 -> 2,899** (cap 3,000) | |

`measure_v67` skips the `Terrain` object. The perfv44 test counts it as a saved part:
saved 2,027 -> 2,007, rendered parts 2,920 -> 2,900, draw-call estimate 2,950 -> 2,900
(140 removed visible parts, 90 added visible parts: 30 of the 120 new parts are invisible
alpha-decal bases). `perfv67` budget: parts total 2,900 / 3,000; draw-call proxies
expected 2,899 / 3,000 (2,949 measured before the pass, minus the same 50-part drop;
the publisher's `perf-budget` check measures it on the applied place).

| Zone | Old ground parts removed | New ground parts | Net | Old triangles | New triangles | Net triangles | Zone parts after (280 cap) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| p1 Newsstand Alley | 24 | 20 | -4 | 288 | 240 | -48 | 200 |
| p2 Bookstore Row | 25 | 20 | -5 | 300 | 240 | -60 | 199 |
| p3 Print House | 24 | 20 | -4 | 288 | 240 | -48 | 208 |
| p4 Webtoon Studio | 22 | 20 | -2 | 264 | 240 | -24 | 227 |
| p5 Archive Tower | 24 | 20 | -4 | 288 | 240 | -48 | 231 |
| p6 Finale Spire | 21 | 20 | -1 | 252 | 240 | -12 | 217 |

Removed per zone: old lane slab 1, old road 1, road guides 2, lane seams 2 (p1 to p5 only;
`ZoneDeco_p6` has no `LaneSeam` or `LaneSeamRoad`), `BuriedRubble` 11 (8 `CardRubble` + 3
`CardShard`), old ground treatment and accent lines p1 7, p2 8, p3 7, p4 5, p5 7, p6 6.

"Zone parts after" counts ZoneDeco + ZoneDetail + the 20 new Terrain parts of the zone.
The `ZoneDetailCatalog` `Counts` (ZoneDeco + ZoneDetail only) are 180, 179, 188, 207, 211
and 197; ZoneDeco after is 82, 73, 87, 82, 108 and 82; Treatment after is 4 wall panels +
1 light per zone (24 non-light treatment parts in total, down from 64).

Full 20-part list per zone and the hub restyle table: `terrain_v78/part_table.md`.

## 7. Renders

All in [promo/terrain_v78/](../promo/terrain_v78/README.md). Software renders (Pillow +
numpy) from the applied scratch copy of `Place1.rbxl` with the real uploaded textures. They
are **illustrative software renders, not Roblox engine screenshots**.

| File | Size | Shows |
| --- | --- | --- |
| `top_down_full_layout.png` | 1680 x 3060 | Full layout from above: safe zone, 5 plots, p1..p6, key, counts, colour legend |
| `zone_p1.png` .. `zone_p6.png` | 1280 x 720 | One ground-level shot per zone from the same camera, with zone captions |
| `contact_sheet.png` | 1992 x 1694 | Map, what changed, 17 asset ids, blend rules, all 6 shots at 640 x 360 |
| `contact_sheet_640x360.png` | 1334 x 1304 | 2 x 3 grid, every shot at 640 x 360 |
| `contact_sheet_844x390.png` | 884 x 2588 | Phone landscape sheet, shots at 844 x 390 |
| `contact_sheet_390x844.png` | 446 x 2268 | Phone portrait feed at 390 px wide |

## 8. Checks run for this pass

| Check | Result |
| --- | --- |
| `python3 terrain_v78/build_spec.py` | OK: 6 zones, removed 140, added 120, net -20 parts and -240 tris |
| `python3 terrain_v78/gen_textures.py` | OK: 17 PNG (< 200 KB each, `texture_stats.json`), `material_sheet.png`, `asset_ids.json` |
| `python3 terrain_v78/upload_textures.py` (real upload) | OK: 17 of 17 uploaded to group 5809182, all Approved (see note below) |
| `lune run terrain_v78/apply_terrain_v78.luau` (dry run on `Place1.rbxl`) | OK: 80 anchors / 140 parts, 120 new parts, 53 hub parts, 17 of 17 ids |
| `lune run terrain_v78/apply_terrain_v78.luau --in <copy> --apply --bump-version` | OK on a fresh copy: all 14 PASS lines, PARTS/TRIANGLES/WORKSPACE/TEXTURES/CATALOG/VERSION printed; rerun removes 0 parts and skips everything (idempotent) |
| `lune run terrain_v78/terrain_v78_tests.luau ../scratch/Place_vb.rbxl` | 9 passed, 0 failed |
| same test on the un-applied `Place1.rbxl` | 0 passed, 9 failed (expected until the publisher applies it) |
| `lune run terrain_v78/export_render_dump.luau` + `python3 terrain_v78/render_terrain.py --ss 2` | OK: 2,006 parts, 89 parts with a Texture child; 11 PNG written |
| `node devtools/check_doc_links.mjs` | OK |
| `node devtools/check_playbook_sources.mjs` | OK |
| `Place1.rbxl` | not edited by this pass: sha256 `1c51aa0c…96bc7` at build time (0.76.0); after syncing main it is main's 0.79.0 file, sha256 `ca155edb…60e7a5` |

**Not run here:** the full `devtools/verify.sh` gate (rojo, selene, stylua, luau-lsp and
rokit are not installed in this workspace), and the repo tests that read `Place1.rbxl`
against 0.76.0 pins. Those fail until the publisher applies the pass and the pin updates
below.

**Note on the upload:** the texture upload was run from this chat with the project secret
`ROBLOX_API_KEY` set in the environment, into creator group 5809182. All 17 assets are
Approved and their real ids are in `terrain_v78/textures/asset_ids.json`. Do not upload
them again; `python3 terrain_v78/upload_textures.py --refresh` only re-checks moderation of
the recorded ids.

## 9. Handoff for the publisher chat

Copy-paste steps, run from the repo root unless a step says otherwise. Expected values are
for a place with the ground of 0.76.0 (saved Workspace parts 2,027 including the Terrain
object); they still held on the 0.79.0 place at sync time, where the dry run found all 80
anchors. On main the live version is 0.79.0 (Roblox v72), so every "0.76.0" version pin in
this section now reads 0.79.0: replace the live value, not the old one.

### Step 1 - Copy the ZoneDetail sources

```bash
cp terrain_v78/zonedetail/zone_p1.json terrain_v78/zonedetail/zone_p2.json terrain_v78/zonedetail/zone_p3.json \
   terrain_v78/zonedetail/zone_p4.json terrain_v78/zonedetail/zone_p5.json terrain_v78/zonedetail/zone_p6.json \
   terrain_v78/zonedetail/ZoneDetailCatalog.luau devtools/zonedetail/
```

Only the `treatment` lists in the six JSON files and the `Counts` blocks in the catalog
differ from `devtools/zonedetail/`. If the live branch changed those files since 0.76.0,
merge by hand: keep 4 wall panels (`WallPanel_L1`, `WallPanel_L2`, `WallPanel_R1`,
`WallPanel_R2`) and 1 light (`ZD_Light_pN`) per zone, and set `Counts` to the values in
[`terrain_v78/zonedetail/README.md`](../terrain_v78/zonedetail/README.md).

### Step 2 - Dry run, then apply

```bash
lune run terrain_v78/apply_terrain_v78.luau
lune run terrain_v78/apply_terrain_v78.luau --apply --bump-version
```

Expect: `removals: 80 anchors removed (140 parts, 1680 triangles), 0 already gone`,
14 `PASS` lines, then:

```
PARTS: removed 140, added 120, net -20; hub restyled 53 (0 new)
TRIANGLES: removed 1680, added 1440, net -240
WORKSPACE BaseParts 2026 -> 2006; runtime 893; total 2919 -> 2899
TEXTURES: 17 uploaded ids on file; Terrain parts with a Texture child 60 / 120; hub parts with a Texture child 29 / 53
CATALOG: ReplicatedStorage.ZoneDetailCatalog updated from terrain_v78/zonedetail/ZoneDetailCatalog.luau
VERSION: GameConfig.Version set to 0.78.0
saved Place1.rbxl (0.78.0)
```

What the script does: removes the old ground anchors, rebuilds `Workspace.MapAdditions.Terrain`
(6 folders x 20 Block Parts), restyles 53 hub parts in place, adds 29 hub and 60 terrain
`Texture` children from `terrain_v78/textures/asset_ids.json`, writes
`ReplicatedStorage.ZoneDetailCatalog`, and with `--bump-version` sets
`GameConfig.Version = "0.78.0"` in `ReplicatedStorage.GameConfig` (same pattern as
`devtools/r15acc76/apply_r15acc_v76.luau`). It is idempotent: a second run removes 0 parts
and rebuilds Terrain with the same 120 parts. Options: `--in`, `--out`, `--spec`, `--ids`,
`--catalog`, `--report <file>`. Without `--bump-version` the script never edits scripts.

If the dry run stops on a missing anchor, the live place differs from 0.76.0: compare the
missing name in `terrain_v78/terrain_spec.json` `removals` before you apply.

### Step 3 - Add the new test and register it

```bash
cp terrain_v78/terrain_v78_tests.luau devtools/tests/terrain_v78_tests.luau
```

In `devtools/verify.mjs`, add this line to `TEST_FILES` after
`join("tests", "fairplayv74_tests.luau"),`:

```js
	join("tests", "terrain_v78_tests.luau"),
```

The test reads `../Place1.rbxl` and `../terrain_v78/textures/asset_ids.json` when run from
`devtools/`, so the `terrain_v78/` folder must stay in the repo.

### Step 4 - Update pins in existing tests (terrain counts)

`devtools/tests/zonedetail_tests.luau`:

- Line 103:
  `local RING_MERGE_CUT = { p1 = 0, p2 = 0, p3 = 0, p4 = 0, p5 = 0, p6 = 0 }`
  (the catalog is built after the 0.44.0 ring merge, so no cut is needed).
- Line 104:
  `local EXPECTED_TOTAL = { p1 = 180, p2 = 179, p3 = 188, p4 = 207, p5 = 211, p6 = 197 }`
- Test 7 (`zone detail: treatment parts are flat, non-colliding and one zone light per zone`):
  - `eq(accent, 2, ...)` -> `eq(accent, 0, z.id .. " no accent line parts in Treatment")`
  - `check(ground >= 1, z.id .. " ground treatment")` -> `eq(ground, 0, z.id .. " no ground treatment parts in Treatment")`
  - `eq(totalTreatment, 64, "64 non-light treatment parts across six zones")` ->
    `eq(totalTreatment, 24, "24 non-light treatment parts across six zones")`

`devtools/tests/perfv44_tests.luau`:

- Line 301: `eq(measured.parts, 2900, "rendered parts (saved 2,007 + runtime 893)")`
- Line 302: `eq(measured.drawCalls, 2900, "draw call estimate")`
- Line 345: `local expectDeco = { p1 = 82, p2 = 73, p3 = 87, p4 = 82, p5 = 108, p6 = 82 }`
- Budget pins stay: parts 2950, drawCalls 2950, textures 30, lights 13, emitters 2,
  per-frame scripts 5.

No other test pins ZoneDeco or zone part totals (checked with grep).

### Step 5 - Refresh extracted scripts and the staged config

```bash
sed -i 's/GameConfig.Version = "0.76.0"/GameConfig.Version = "0.78.0"/' devtools/tuning/GameConfig.luau
cd devtools && lune run extract_scripts.luau && cd ..
```

`extract_scripts.luau` rewrites `devtools/extracted/ReplicatedStorage.GameConfig.luau` and
`devtools/extracted/ReplicatedStorage.ZoneDetailCatalog.luau` from the place. Do not hand
edit anything under `devtools/extracted/`.

### Step 6 - Version 0.78.0 pins (only if you publish this pass as 0.78.0)

The repo counts Roblox published versions one up per publish, so 0.78.0 is expected to be
**Roblox v69** (0.76.0 was v68). If your publish gets a different number, use the same
number in every line below. Replace the release pins, keep the 0.76.0 history:

| File | Line | Change |
| --- | --- | --- |
| `devtools/tests/version_tests.luau` | 29 | `local LIVE = { version = "0.78.0", roblox = 69 }` |
| `devtools/tests/version_tests.luau` | ~280 | add `elseif entry.version == "0.78.0" then eq(entry.roblox, 69, "Roblox version for " .. entry.version)` to the 0.x heading test |
| `docs/CHANGELOG.md` | 3 | intro range `0.13.0 to 0.78.0`; add the 0.78.0 sentence at the end of the release list |
| `docs/CHANGELOG.md` | top | new heading `## 0.78.0 (Roblox v69)` + Terrain Ground Pass paragraph (see draft below) |
| `docs/WIKI.md` | 3 | `current version, 0.78.0 (Roblox v69)` and a Terrain Ground Pass sentence |
| `docs/LAUNCH_PLAN.md` | 55, 158 | add the `0.78.0` release row; `\| Version \| \`0.78.0\` \|` |
| `docs/LAUNCH_DAY.md` | 3-4 | live build lines -> `0.78.0 (Roblox v69)` |
| `docs/LAUNCH_KIT.md` | 3-4 | live build lines -> `0.78.0 (Roblox v69)` |
| `devtools/launch_check.mjs` | 60 | the two test names in `checks[0].tests` -> `launch: release is 0.78.0 ...`, `... tell 0.78.0 and live numbers` |
| `devtools/tests/launchv47_tests.luau` | 144-148 | `0.76.0` -> `0.78.0` (4 places, incl. `SETTINGS must not hardcode`), WIKI/PLAN/CHANGELOG lines 157-199, `LAUNCH_DAY`/`LAUNCH_KIT` lines 389-390 and 423-424 |
| `devtools/tests/perfv44_tests.luau` | 591 | version pin `0.76.0` -> `0.78.0` |
| `devtools/tests/perfv67_tests.luau` | 190, 203, 212 | version pin and test title `0.76.0` -> `0.78.0` |
| `devtools/tests/launchkit_tests.luau` | 98, 115 | `0.76.0` -> `0.78.0` |
| `devtools/tests/pacingv70_tests.luau` | 260 | `0.76.0` -> `0.78.0` |
| `devtools/tests/pacing_v70_test.mjs` | 56 | `Steal a Manhwa Pack 0.76.0` -> `0.78.0` |
| `devtools/tests/firsthelp_tests.luau` | 528 | `0.76.0` -> `0.78.0` |
| `devtools/tests/v55_tests.luau` | 314 | `0.76.0` -> `0.78.0` |
| `devtools/tests/audiov45_tests.luau` | 654 | `0.76.0` -> `0.78.0` |
| `devtools/tests/costlabel_v63_tests.luau` | 325 | `0.76.0` -> `0.78.0` |
| `devtools/tests/unitsv65_tests.luau` | 166, 177, 179 | `0.76.0` -> `0.78.0` |
| `devtools/tests/rc_fixes_tests.luau` | 555 | `0.76.0` -> `0.78.0` |
| `devtools/tests/feel_tests.luau` | 486 | `0.76.0` -> `0.78.0` |
| `devtools/tests/dailyv46_tests.luau` | 828 | `0.76.0` -> `0.78.0` |
| `devtools/tests/musicv73_tests.luau` | 211 | `0.76.0` -> `0.78.0` |

**Do not change** the 0.76.0 history: older CHANGELOG sections, `docs/R15_ACCESSORIES_V76.md`,
the AGENTS.md accessory rule, `devtools/tests/r15_tests.luau:467`, `launchv47_tests.luau`
lines 281 and 286, and `devtools/r15acc76/*`. A quick finder for missed pins:

```bash
grep -rn '0\.76\.0' devtools/tests devtools/*.mjs docs/*.md | grep -v '^docs/CHANGELOG.md'
```

Every hit outside the history files above should move to 0.78.0; the table lists each one.
The grep filter hides `docs/CHANGELOG.md`, so add its new top heading and intro by hand
(first two rows that name `docs/CHANGELOG.md` in the table).

Draft CHANGELOG paragraph:

> Terrain Ground Pass: every zone lane gets new ground in `Workspace.MapAdditions.Terrain`:
> dark textured apron slabs, dark asphalt road, a 6-stud signature path, stone curbs with a
> Neon inlay, accent entry and exit border strips, rubble around each buried pack, 2 drain
> grates, 2 puddles and 1 manhole cover per zone. 17 generated textures (`TerrainV78_*`, group
> 5809182), 140 old ground parts removed, 120 new Block Parts added (-20 parts, -240
> triangles), 53 hub parts restyled in place. Saved Workspace parts 2,006, runtime 893, total
> 2,899 / 3,000. `GameConfig.Version` is 0.78.0. Details: `docs/TERRAIN_V78.md`; renders:
> `promo/terrain_v78/`.

### Step 7 - Run the gate

```bash
cd devtools && ./verify.sh
```

Then confirm: `fresh-export`, `lune-tests` (includes `terrain_v78_tests.luau` and the updated
`zonedetail_tests.luau`, `perfv44_tests.luau`), `perf-budget`, `price-sweep`, `doc-links`
and the negative tests all pass.

### Step 8 - Optional: refresh the renders from the live place

```bash
lune run terrain_v78/export_render_dump.luau Place1.rbxl terrain_v78/render_dump.json
python3 terrain_v78/render_terrain.py --ss 2
rm terrain_v78/render_dump.json
```

The renders in `promo/terrain_v78/` were already made from an applied copy with the same
parts and the real asset ids, so this is only needed if the place changes.

### New asset ids (already uploaded, group 5809182)

```
slab_apron        122155300810508   asphalt_road      106800482226358   curb_stone        112590430611044
path_p1           139663857251729   path_p2           71906181042475    path_p3           133639619986673
path_p4           137091055174532   path_p5           129033304763558   path_p6           91256126434995
drain_grate       117737958639446   puddle            73712393742063    manhole_cover     109771368396583
hub_lawn          89036216829563    hub_plaza         127418323810587   hub_safe_band     104832832649181
hub_avenue        76841213949187    plot_pad          95549978035895
```

### Files this pass adds (all uncommitted; no commit, push or publish was made here)

```
docs/TERRAIN_V78.md
terrain_v78/                (scripts, spec, report, part_table.md, texture_stats.json, textures/, zonedetail/)
promo/terrain_v78/          (11 PNG + README.md)
```
