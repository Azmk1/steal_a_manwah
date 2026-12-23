# Guardians and buried card packs

Six real 3D guardian characters (one per zone, packs p1 to p6) and six buried card pack models, built in
Blender with the same kit as the unit characters (`blender/UNITS.md`) and uploaded with the same pipeline
(`tools/unitpipe/import_unit.mjs`: Model from GLB, Animation from .rbxmx). The place loads them through
`ServerStorage.GuardianManifest` + one module per model; the old part-built guardian and buried card stay
as the fallback when a module or asset fails to load.

## Shared facts

- Guardians: 16 parts, 15 bones, one mesh material with vertex colours, R15-style rig (`UnitRig`, object name kept
  as `UnitRig` so `blender/tools/verify_rig.py` checks them unchanged), **7.0 studs tall** (1.96 m Roblox) =
  **1.4x the 5.0-stud unit characters**. Scale varies 1.366 to 1.409 per body.
- Clips per guardian: exactly `idle`, `walk`, `run` (30 fps, looping, same names and lengths as the unit clips).
  No attack clips.
  - `idle`: 1.0 s, 30 frames - breathing / ready stance (sleeping, waking)
  - `walk`: 0.9 s, 27 frames - heavy stomp walk (returning home)
  - `run`: 0.6 s, 18 frames - hunched sprint with long reach (chasing, overdrive)
- Buried card packs: static prop models, no rig and no clips. Card-sized slab **2.0 x 2.8 x 0.22 studs** (the same
  size as the `BuriedCard_pN` anchor Part), a rank emblem on the front face, rank pips equal to the zone number,
  Neon glow strips and a rubble ring with three crystal shards. Placed at the anchor's exact CFrame, so the pack
  sits half-buried exactly where the map revamp put it (`BuriedCard_pN` in `Workspace.MapAdditions.BuriedCards`).
- Source scripts and specs are committed here; build outputs (`blender/guardians/out/`) are gitignored.
  Uploaded asset ids live in `blender/guardians/asset_ids.json` and `ServerStorage/GuardianManifest.lua`.

## Guardians

| Id | Zone | Pack | Manhwa / zone | Guardian | Title | Height | Tris | Model asset id | Preview |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| g1 | 1 | p1 | The Sound of Your Heart / Newsstand Alley (newsstand, bright cartoon) | **Newsstand Golem** | Sunny newsprint brute with a rolled paper club | 7.0 studs (x1.394) | 15988 | `122187296430779` | `previews/g1.png` |
| g2 | 2 | p2 | Lookism / Bookstore Row (high school street) | **Hallway Tyrant** | Lime gakuran delinquent with sunglasses and a wooden practice sword | 7.0 studs (x1.366) | 14928 | `74007754984684` | `previews/g2.png` |
| g3 | 3 | p3 | Wind Breaker / Print House (bike courier city) | **Courier Cyclone** | Coral bike-courier racer with an aero helmet and delivery box | 7.0 studs (x1.403) | 12832 | `107694496552993` | `previews/g3.png` |
| g4 | 4 | p4 | Noblesse / Webtoon Studio (dark noble mansion) | **Midnight Regent** | Porcelain vampire noble in a midnight tailcoat and crimson cravat | 7.0 studs (x1.397) | 17112 | `124135993644760` | `previews/g4.png` |
| g5 | 5 | p5 | Tower of God / Archive Tower (tower) | **Tower Warden** | Basalt tower-turret sentinel with gold bands and an amber core | 7.0 studs (x1.405) | 13936 | `115831810605135` | `previews/g5.png` |
| g6 | 6 | p6 | Solo Leveling / Finale Spire (shadow gate) | **Shadow Gatekeeper** | Horned obsidian knight with a cyan visor slit and violet shadow mantle | 7.0 studs (x1.409) | 14596 | `92732402737135` | `previews/g6.png` |

### g1 - Newsstand Golem (zone 1, Newsstand Alley (newsstand, bright cartoon))

- **Pack**: p1 (The Sound of Your Heart) - Sunny newsprint brute with a rolled paper club
- **Design**: Bright yellow newsstand body, red newsboy cap and awning stripes, cream front-page panel, cyan glow badge, rolled newspaper club on the back, white gloves. Reads against the blue lane floor.
- **Palette** (stands out against the zone floor): body `#FFC22E`, body_dark `#E0931A`, trim `#F2453D`, accent `#FFF7E0`, glow `#35D6FF`, glow2 `#FFE066`, skin `#FFD9B0`, eye `#FFFFFF`, floor `#488EEC`, backdrop `#12346E`
- **Mesh**: 16 parts, 15 bones, 15988 triangles, scale x1.3937, height 7.0 studs
- **Model asset id**: `122187296430779`
- **Animations**: idle `138526104686701`, walk `132137172453328`, run `129833980348903`
- **Module**: `ServerStorage/Guardian_122187296430779.lua` - **Spec**: `specs/g1.json` - **Preview**: `previews/g1.png`

### g2 - Hallway Tyrant (zone 2, Bookstore Row (high school street))

- **Pack**: p2 (Lookism) - Lime gakuran delinquent with sunglasses and a wooden practice sword
- **Design**: Acid lime gakuran jacket with navy lapels and white shirt, crimson tie, lime-lens sunglasses, black pompadour with a lime streak, crimson left-arm band, wooden practice sword on the back. Reads against the purple lane floor.
- **Palette** (stands out against the zone floor): body `#D7F23F`, body_dark `#14182A`, trim `#FF3B5C`, accent `#F4F6FA`, glow `#C8F53A`, glow2 `#FFE066`, skin `#F0C39A`, eye `#FFFFFF`, floor `#805CE0`, backdrop `#4C2A96`
- **Mesh**: 16 parts, 15 bones, 14928 triangles, scale x1.3661, height 7.0 studs
- **Model asset id**: `74007754984684`
- **Animations**: idle `73799445016805`, walk `122454808272476`, run `112545490664681`
- **Module**: `ServerStorage/Guardian_74007754984684.lua` - **Spec**: `specs/g2.json` - **Preview**: `previews/g2.png`

### g3 - Courier Cyclone (zone 3, Print House (bike courier city))

- **Pack**: p3 (Wind Breaker) - Coral bike-courier racer with an aero helmet and delivery box
- **Design**: Coral-orange windbreaker with a white chevron, white aero helmet with a cyan visor and orange stripe, cyan-glowing delivery box on the back with a spare wheel, white cycling tights stripes, glowing shin and wrist lines. Reads against the teal lane floor.
- **Palette** (stands out against the zone floor): body `#FF5A36`, body_dark `#D23B1F`, trim `#F7F9FC`, accent `#2BE8FF`, glow `#2BE8FF`, glow2 `#FFE14D`, skin `#F0C39A`, eye `#FFFFFF`, floor `#30A684`, backdrop `#0C685A`
- **Mesh**: 16 parts, 15 bones, 12832 triangles, scale x1.4034, height 7.0 studs
- **Model asset id**: `107694496552993`
- **Animations**: idle `93328398844648`, walk `83291876866118`, run `109854493655637`
- **Module**: `ServerStorage/Guardian_107694496552993.lua` - **Spec**: `specs/g3.json` - **Preview**: `previews/g3.png`

### g4 - Midnight Regent (zone 4, Webtoon Studio (dark noble mansion))

- **Pack**: p4 (Noblesse) - Porcelain vampire noble in a midnight tailcoat and crimson cravat
- **Design**: Midnight-indigo tailcoat with a high collar and long coat tails, white shirt, crimson cravat and lining, gold epaulettes and buttons, ice-blue chest gem and cuffs, swept silver hair, crimson glowing eyes. Reads against the orange lane floor.
- **Palette** (stands out against the zone floor): body `#1B2352`, body_dark `#0B0E1E`, trim `#E8C15A`, accent `#C21F4A`, glow `#7FE3FF`, glow2 `#FF3B6B`, skin `#F2ECF4`, eye `#FFFFFF`, floor `#FFA246`, backdrop `#16244A`
- **Mesh**: 16 parts, 15 bones, 17112 triangles, scale x1.3972, height 7.0 studs
- **Model asset id**: `124135993644760`
- **Animations**: idle `139453874764486`, walk `76078319425534`, run `95724683790645`
- **Module**: `ServerStorage/Guardian_124135993644760.lua` - **Spec**: `specs/g4.json` - **Preview**: `previews/g4.png`

### g5 - Tower Warden (zone 5, Archive Tower (tower))

- **Pack**: p5 (Tower of God) - Basalt tower-turret sentinel with gold bands and an amber core
- **Design**: Stacked basalt stone blocks with gold bands, crenellated tower-turret head with glowing amber eyes, amber diamond core, gold-capped pauldrons, tower shield with a glowing emblem on the back, gold-armoured boots. Reads against the lilac lane floor.
- **Palette** (stands out against the zone floor): body `#2C3140`, body_dark `#1B1F2B`, trim `#FFC53D`, accent `#FFC53D`, glow `#FFE066`, glow2 `#FF9F1C`, skin `#D9C7A3`, eye `#FFE066`, floor `#CEB2FF`, backdrop `#8462CC`
- **Mesh**: 16 parts, 15 bones, 13936 triangles, scale x1.4049, height 7.0 studs
- **Model asset id**: `115831810605135`
- **Animations**: idle `118977643919933`, walk `134941115164819`, run `101635669479864`
- **Module**: `ServerStorage/Guardian_115831810605135.lua` - **Spec**: `specs/g5.json` - **Preview**: `previews/g5.png`

### g6 - Shadow Gatekeeper (zone 6, Finale Spire (shadow gate))

- **Pack**: p6 (Solo Leveling) - Horned obsidian knight with a cyan visor slit and violet shadow mantle
- **Design**: Obsidian plate armour with silver cheek guards, swept horns and a helm crest, glowing cyan visor slit, cyan diamond core and V lines, violet collar and tassets, tattered shadow mantle with glowing hems, greatsword with a cyan edge on the back. Reads against the crimson lane floor.
- **Palette** (stands out against the zone floor): body `#14141F`, body_dark `#0A0A12`, trim `#8A4DFF`, accent `#B9C4E0`, glow `#39E6FF`, glow2 `#B26BFF`, skin `#2A2842`, eye `#9BF3FF`, floor `#B03050`, backdrop `#58142A`
- **Mesh**: 16 parts, 15 bones, 14596 triangles, scale x1.4092, height 7.0 studs
- **Model asset id**: `92732402737135`
- **Animations**: idle `118317233021545`, walk `101787318827812`, run `80688142296491`
- **Module**: `ServerStorage/Guardian_92732402737135.lua` - **Spec**: `specs/g6.json` - **Preview**: `previews/g6.png`

## Buried card packs

| Id | Zone | Pack | Emblem | Rank pips | Parts | Tris | Model asset id |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | 1 | Newsstand Pack | star | 1 | 32 | 3256 | `134857414908818` |
| p2 | 2 | Bookstore Pack | chevron | 2 | 32 | 3256 | `103558548029048` |
| p3 | 3 | Print House Pack | bolt | 3 | 33 | 3364 | `108445265188979` |
| p4 | 4 | Webtoon Studio Pack | crown | 4 | 36 | 3688 | `104558751563171` |
| p5 | 5 | Archive Tower Pack | tower | 5 | 37 | 3796 | `109005604457790` |
| p6 | 6 | Finale Spire Pack | gate | 6 | 36 | 3688 | `120590273623924` |

### p1 - Newsstand Pack (zone 1)

- **Title**: Buried Newsstand pack - navy slab, gold border, cyan star medal, 1 rank pip
- **Design**: Deep navy slab with a gold border and gold corner studs, teal-cyan inset, hex gold medal with a four-point star glyph, 1 gold rank pip, cyan glow strips and crest, grey rubble ring with 3 cyan crystal shards.
- **Palette**: body `#12346E`, body_dark `#0A1E44`, trim `#FFC43C`, accent `#00D4FF`, glow `#00D4FF`, glow2 `#FFE066`, stone `#8C93A3`, stone_light `#B3BAC8`
- **Mesh**: 32 parts, 3256 triangles; slab 2.0 x 2.8 x 0.22 studs; emblem `star`, rank 1 (1 pips)
- **Model asset id**: `134857414908818` - **Module**: `ServerStorage/Pack_134857414908818.lua` - **Spec**: `pack_specs/p1.json`

### p2 - Bookstore Pack (zone 2)

- **Title**: Buried Bookstore pack - purple slab, gold border, amber chevron medal, 2 rank pips
- **Design**: Royal purple slab with a gold border and gold corner studs, brighter purple inset, hex gold medal with a double chevron glyph, 2 amber rank pips, amber glow strips and crest, grey rubble ring with 3 amber crystal shards.
- **Palette**: body `#4C2A96`, body_dark `#2A1458`, trim `#FFC43C`, accent `#FFC43C`, glow `#FFD666`, glow2 `#FFE9A8`, stone `#8C93A3`, stone_light `#B3BAC8`
- **Mesh**: 32 parts, 3256 triangles; slab 2.0 x 2.8 x 0.22 studs; emblem `chevron`, rank 2 (2 pips)
- **Model asset id**: `103558548029048` - **Module**: `ServerStorage/Pack_103558548029048.lua` - **Spec**: `pack_specs/p2.json`

### p3 - Print House Pack (zone 3)

- **Title**: Buried Print House pack - deep teal slab, cream border, mint lightning medal, 3 rank pips
- **Design**: Deep teal slab with a cream border and cream corner studs, brighter teal inset, hex cream medal with a mint lightning bolt glyph, 3 mint rank pips, mint glow strips and crest, grey rubble ring with 3 mint crystal shards.
- **Palette**: body `#0C685A`, body_dark `#063A32`, trim `#F5EAD0`, accent `#5CFFC8`, glow `#5CFFC8`, glow2 `#FFE9A8`, stone `#8C93A3`, stone_light `#B3BAC8`
- **Mesh**: 33 parts, 3364 triangles; slab 2.0 x 2.8 x 0.22 studs; emblem `bolt`, rank 3 (3 pips)
- **Model asset id**: `108445265188979` - **Module**: `ServerStorage/Pack_108445265188979.lua` - **Spec**: `pack_specs/p3.json`

### p4 - Webtoon Studio Pack (zone 4)

- **Title**: Buried Webtoon Studio pack - midnight slab, sun-gold border, crimson crown medal, 4 rank pips
- **Design**: Midnight navy slab with a sun-gold border and gold corner studs, brighter navy inset, hex gold medal with a crimson gem and gold crown glyph, 4 gold rank pips, gold glow strips and crest, grey rubble ring with 3 gold crystal shards.
- **Palette**: body `#16244A`, body_dark `#0A1228`, trim `#FFD840`, accent `#FF5C60`, glow `#FFD840`, glow2 `#FF6B70`, stone `#8C93A3`, stone_light `#B3BAC8`
- **Mesh**: 36 parts, 3688 triangles; slab 2.0 x 2.8 x 0.22 studs; emblem `crown`, rank 4 (4 pips)
- **Model asset id**: `104558751563171` - **Module**: `ServerStorage/Pack_104558751563171.lua` - **Spec**: `pack_specs/p4.json`

### p5 - Archive Tower Pack (zone 5)

- **Title**: Buried Archive Tower pack - dusk purple slab, pink-white border, pink tower medal, 5 rank pips
- **Design**: Dusk purple slab with a pink-white border and studs, brighter purple inset, hex pale-pink medal with a stepped pink tower glyph, 5 pink rank pips, pink glow strips and crest, grey rubble ring with 3 pink crystal shards.
- **Palette**: body `#5A3CA6`, body_dark `#2A1B5A`, trim `#FFDEE8`, accent `#FF8CBA`, glow `#FF8CBA`, glow2 `#FFE9F2`, stone `#8C93A3`, stone_light `#B3BAC8`
- **Mesh**: 37 parts, 3796 triangles; slab 2.0 x 2.8 x 0.22 studs; emblem `tower`, rank 5 (5 pips)
- **Model asset id**: `109005604457790` - **Module**: `ServerStorage/Pack_109005604457790.lua` - **Spec**: `pack_specs/p5.json`

### p6 - Finale Spire Pack (zone 6)

- **Title**: Buried Finale Spire pack - shadow-violet slab, sun-gold border, violet gate medal, 6 rank pips
- **Design**: Shadow-violet slab with a sun-gold border and gold corner studs, deep violet inset, hex gold medal with a violet diamond gate and horn glyph, 6 gold rank pips, gold glow strips and crest, grey rubble ring with 3 violet crystal shards.
- **Palette**: body `#1C1430`, body_dark `#0E0A1C`, trim `#FFBA2C`, accent `#9B6BFF`, glow `#B06BFF`, glow2 `#FFBA2C`, stone `#8C93A3`, stone_light `#B3BAC8`
- **Mesh**: 36 parts, 3688 triangles; slab 2.0 x 2.8 x 0.22 studs; emblem `gate`, rank 6 (6 pips)
- **Model asset id**: `120590273623924` - **Module**: `ServerStorage/Pack_120590273623924.lua` - **Spec**: `pack_specs/p6.json`

## Preview images

One 3/4 Cycles render per guardian (idle pose, 640x640, zone-tinted floor and backdrop), committed under
`blender/guardians/previews/`:

![Newsstand Golem](guardians/previews/g1.png)

![Hallway Tyrant](guardians/previews/g2.png)

![Courier Cyclone](guardians/previews/g3.png)

![Midnight Regent](guardians/previews/g4.png)

![Tower Warden](guardians/previews/g5.png)

![Shadow Gatekeeper](guardians/previews/g6.png)

## Files

- `blender/guardians/specs/g1.json` .. `g6.json` - guardian specs (zone, name, look, palette, floor/backdrop colour)
- `blender/guardians/pack_specs/p1.json` .. `p6.json` - buried pack specs (emblem, palette)
- `blender/guardians/guardian_common.py` - palette, `GuardianCtx`, GLB export / inspection, static rest table
- `blender/guardians/guardian_models.py` - the six guardian part builders (`newsstand`, `hallway`, `courier`, `noble`, `warden`, `shadow`)
- `blender/guardians/guardian_anim.py` - idle / walk / run cycles (30 fps, same rig and export path as the unit clips)
- `blender/guardians/guardian_preview.py` - 3/4 Cycles preview render
- `blender/guardians/build_guardian.py` - builds one guardian (`--spec`, `--out`, `--previews`, `--no-render`, ...)
- `blender/guardians/pack_models.py`, `blender/guardians/build_pack.py` - buried pack geometry and build
- `blender/guardians/upload_all.sh` - uploads all 12 models + 18 clips with `tools/unitpipe/import_unit.mjs`
- `blender/guardians/assemble.py` - writes `asset_ids.json`, `ServerStorage/` modules and this file
- `blender/guardians/asset_ids.json` - uploaded ids (source of truth for the manifest)
- `blender/guardians/ServerStorage/` - `GuardianManifest.lua`, `Guardian_<modelAssetId>.lua` x6, `Pack_<modelAssetId>.lua` x6
- `blender/guardians/previews/g1.png` .. `g6.png` - guardian 3/4 previews
- `devtools/guardians/apply_guardians.luau` - inserts the modules, `ReplicatedStorage.GuardianCatalog`, `GameServer`, `HatchServer` into `Place1.rbxl`
- `devtools/guardians/GuardianCatalog.luau` - pure zone/pack -> module, clip and root-lift helpers (also loaded by tests)
- `devtools/guardians/GameServer.luau`, `devtools/guardians/HatchServer.luau` - patched place scripts (real models + part-built fallback)
- `devtools/tests/guardian_tests.luau` - manifest mapping, clip choice, root lift and fallback tests

## Build, verify, upload, apply

Run from the repo root unless noted. `blender/blender` is installed by `bash blender/install_blender.sh`.

```bash
# 1. Build one guardian (add --previews to render, --no-render to skip rendering)
blender/blender --background --factory-startup --python-exit-code 1 \
  --python blender/guardians/build_guardian.py -- --spec blender/guardians/specs/g1.json --previews
# 2. Build one buried pack
blender/blender --background --factory-startup --python-exit-code 1 \
  --python blender/guardians/build_pack.py -- --spec blender/guardians/pack_specs/p1.json
# 3. Verify a guardian (from blender/: GLB re-import, rig, clips)
cd blender
./blender --background --factory-startup --python-exit-code 1 --python tools/verify_glb.py -- guardians/out/g1/g1.glb guardians/out/g1/g1.clips.json
./blender --background guardians/out/g1/g1.blend --python-exit-code 1 --python tools/verify_rig.py
node tools/verify_clips.mjs guardians/out/g1/g1.clips.json
cd ..
# 4. Upload all 6 guardians (Model + 3 Animations) and 6 packs (static Model) - needs ROBLOX_API_KEY + ROBLOX_UNIVERSE_ID
bash blender/guardians/upload_all.sh
# 5. Write asset_ids.json, ServerStorage modules and this file
python3 blender/guardians/assemble.py
# 6. Apply to the place, re-extract scripts, run the full verify
cd devtools
lune run guardians/apply_guardians.luau
lune run extract_scripts.luau
PATH="<dir with lune and selene>:$PATH" ./verify.sh
```

## How the place uses the assets

- **Guardians (`GameServer`)**: on boot `setupGuardians` asks `GuardianCatalog` for the zone's module
  (`ServerStorage.Guardian_<id>`), spawns the rig with `mod.spawn(guardianFolder, cframe)` lifted by
  `mod.rootHeight` (HumanoidRootPart centre) so the feet sit exactly on the old guardian home position, anchors only
  the root, zeroes Humanoid movement and plays clips by state through `mod.play`: `idle` when sleeping or waking,
  `run` when chasing or in overdrive, `walk` when returning home. The home position comes from the unchanged
  `PackPedestals`: `ped.Position + (GuardianNestSideOffset, CorridorY, GuardianNestBackOffset)`. If the manifest entry,
  module, spawn or rig preparation fails, the existing part-built `makeGuardianModel` stand-in is used and a warning
  is logged; the bob animation is kept for the stand-in only.
- **Buried packs (`HatchServer`)**: each `BuriedCard_pN` anchor Part keeps its exact CFrame, attributes and children.
  `HatchServer` spawns `Pack_<id>.spawn(buriedFolder, baseCF)` as a sibling Model, hides the anchor Part and its
  part-built children (Glow, CardFace SurfaceGuis, BuriedGlow light) while the real model is shown, restores each part's
  `BaseTransparency` on restock, and keeps the model glued to the anchor during the pull wobble (`PivotTo`). If the
  pack module or model fails, the part-built card is shown as before and a warning is logged once per pack.
- **Mapping (`GuardianCatalog`, ReplicatedStorage)**: pure functions - `packIdFor`, `entryFor`,
  `guardianAssetIdFor`, `guardianModuleNameFor`, `packAssetIdFor`, `packModuleNameFor`, `loadGuardianModule`,
  `loadPackModule`, `clipForState`, `rootLift`.
- **Apply script (`devtools/guardians/apply_guardians.luau`)**: replaces the 13 ServerStorage modules,
  `ReplicatedStorage.GuardianCatalog`, `ServerScriptService.GameServer` and `ServerScriptService.HatchServer`;
  leaves `Unit_*` modules and all world parts untouched. Safe to run again.
