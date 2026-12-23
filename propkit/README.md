# Prop kit - real 3D models for the remaining plain-part world props

This folder builds, previews and uploads the last 8 real 3D models of Steal a Manhwa Pack with the same
headless cloud pipeline as the unit and guardian kits (`blender/` + `tools/unitpipe/import_unit.mjs`,
group `5809182`). It never edits `Place1.rbxl`; a later chat inserts the models.

| # | Key | Model | Kind | Size (studs, x/y/z) | Parts | Tris | Asset |
| ---: | --- | --- | --- | --- | ---: | ---: | --- |
| 1 | `helper_intern` | Intern | R15 helper, idle + walk | 4.6 tall | 16 | 15644 | Model + 2 Animations |
| 2 | `helper_editor` | Editor | R15 helper, idle + walk | 5.0 tall | 16 | 15412 | Model + 2 Animations |
| 3 | `helper_producer` | Producer | R15 helper, idle + walk | 5.15 tall | 16 | 15888 | Model + 2 Animations |
| 4 | `treadmill` | Per-Plot Treadmill | static prop | 2.54 x 2.45 x 3.98 | 37 | 6728 | Model |
| 5 | `rebirth_altar` | Rebirth Altar | static prop | 6.0 x 5.37 x 6.0 | 24 | 3488 | Model |
| 6 | `upgrade_board` | Upgrade Board | static prop | 4.06 x 4.14 x 0.95 | 17 | 2288 | Model |
| 7 | `lamp_post` | Lane Lamp Post | static prop | 3.32 x 6.04 x 1.15 | 16 | 1404 | Model |
| 8 | `manhwa_stall` | Manhwa Stall | static prop | 4.86 x 4.64 x 3.13 | 37 | 5444 | Model |

Uploaded ids are in `../asset_ids.json` (the single source of truth) and in the generated table
[PROP_IDS.md](PROP_IDS.md). Previews are in `../previews/<key>.png`.

## Style and scale

Same kit as the 55 units and 6 guardians: blocky toy forms made of bevelled boxes, spheres, cylinders and
frustums, one white material with `COLOR_0` vertex colours, glow parts as `Neon` material, clean named parts,
1 unit = 1 stud, a player is about 5 studs tall. Character parts face -Z (front), left limbs at -X.
Static prop origin = ground centre (y = 0 is the floor), front faces -Z.

- **Helpers** match `GameConfig.Helpers`: Intern tier 1 (500 coins, +5/s, teal, young, lanyard + ID badge,
  notepad and pencil), Editor tier 2 (5000 coins, +30/s, blue blazer with gold trim, gold glasses, red pen in
  hand and behind the ear), Producer tier 3 (50000 coins, +200/s, sharp purple suit with gold accents, gold
  watch, gold-topped cane). 16 R15-named MeshParts, 15 bones, rigid weights, clips `idle` (1.0 s) and `walk`
  (0.9 s), same clips JSON contract as the units (`tools/unitpipe/import_unit.mjs`).
- **Treadmill** is a real running machine 3.98 studs long and 2.54 wide: deck, belt with 6 slats, side rails,
  grab handle, console risers, console body, a neon cyan `ConsoleDisplay` with readout bars and two buttons.
- **Rebirth Altar** is a 6.0-stud-wide octagonal stone pedestal with a bowl, a 16-segment stone ring with gold
  runes and cyan gems, and a floating cyan octahedron core with white sparks. 5.4 studs tall.
- **Upgrade Board** is a 4.06-stud-wide wall-standing sign frame (4.14 tall) with a blank dark `BoardScreen`
  (3.0 x 2.66 studs, front face -Z) for the game to cover with a SurfaceGui.
- **Lane props**: a slim octagonal lamp post with two cyan neon lantern heads (6.0 tall, 1.15 x 1.15 base),
  and a wooden manhwa stall with a plank counter, a shelf of six books, counter stacks, a leaning featured
  book and an 8-stripe red/cream pitched roof. Place both at the lane edge, clear of the road.

## Files

```
propkit/
  README.md              this file
  prop_common.py         palette, PropCtx, GLB export, static rest table, 3/4 preview render
  prop_models.py         geometry for treadmill, rebirth_altar, upgrade_board, lamp_post, manhwa_stall
  helper_models.py       geometry for Intern, Editor, Producer (R15 parts)
  helper_anim.py         idle + walk poses, 15-bone armature, rigid weights, clip export
  build_prop.py          build one static prop: GLB, clips JSON, .blend, 3/4 preview, build.json
  build_helper.py        build one helper: GLB, clips JSON, .blend, 3/4 preview, build.json
  specs/*.json           8 specs (design, palette, height/tier/price/income, preview direction)
  upload_all.sh          uploads all 8 with tools/unitpipe/import_unit.mjs (restartable)
  assemble.py            writes ../asset_ids.json, ServerStorage/, PropManifest.lua and PROP_IDS.md
  ServerStorage/         generated Pack_<id>.lua (5 props), Unit_<id>.lua (3 helpers), PropManifest.lua
  PROP_IDS.md            generated id table with the treadmill tier parts
  out/                   build + upload output (gitignored)
```

`prop_common.py`, `helper_anim.py` and `build_helper.py` reuse `blender/unit_geom.py`, `blender/unit_parts.py`,
`blender/guardians/guardian_common.py` and `blender/guardians/guardian_preview.py` without changing `blender/`.

## Build, preview, upload

Run from the repo root (needs `bash blender/install_blender.sh` once):

```bash
# 1. Build + 3/4 preview for every model (about 7-10 s each on 2 CPU cores)
for f in treadmill rebirth_altar upgrade_board lamp_post manhwa_stall; do
  blender/blender --background --factory-startup --python-exit-code 1 --python propkit/build_prop.py -- \
      --spec propkit/specs/$f.json --samples 10
done
for f in helper_intern helper_editor helper_producer; do
  blender/blender --background --factory-startup --python-exit-code 1 --python propkit/build_helper.py -- \
      --spec propkit/specs/$f.json --samples 12
done
# --no-render skips the preview; --preview-only (helpers) re-renders from the saved .blend.

# 2. Upload 5 prop Models + 3 helper Models with idle/walk Animations (needs ROBLOX_API_KEY, ROBLOX_UNIVERSE_ID)
bash propkit/upload_all.sh

# 3. Write asset_ids.json, propkit/ServerStorage/ and PROP_IDS.md
python3 propkit/assemble.py
```

Uploads are sequential because `manifest.json` is read-modify-write. `upload_all.sh` skips names already in
`out/upload/manifest.json`. Never put a key in a file.

## How the game uses the assets

- **Static props**: `asset_ids.json` -> `props.<key>.modelAssetId`. The generated `ServerStorage.Pack_<id>`
  ModuleScript (`propkit/ServerStorage/Pack_<modelAssetId>.lua`) loads the Model with
  `InsertService:LoadAsset`, rebuilds the named anchored MeshParts around the origin (`Pack.spawn(parent, cframe)`,
  origin = ground centre, front = -Z), sets `Material = Neon` on glow parts (`BaseTransparency` kept as an
  attribute). `Pack_<id>` modules build `Model` named `Pack_<key>` with no collisions; adapt collision in the
  inserter if a prop should block players (e.g. the stall counter or treadmill deck).
- **Helpers**: `asset_ids.json` -> `helpers.<key>` (`modelAssetId`, `animations.idle`, `animations.walk`,
  `price`, `income`, `tier`). The generated `ServerStorage.Unit_<id>` ModuleScript works exactly like the 55
  unit modules: `Unit.spawn(parent, cframe)` returns `rig, humanoid, tracks`; `Unit.play(tracks, "idle")` or
  `"walk"`. `Unit.rootHeight` is the HumanoidRootPart centre above the feet.
- **PropManifest**: `propkit/ServerStorage/PropManifest.lua` lists every key -> model id, module name, part
  names and treadmill tiers, so the inserter needs no hard-coded ids.

### Treadmill upgrade tiers (show/hide parts)

The treadmill is one Model. Its three upgrade tiers are separate Neon MeshParts so the game can show or hide
them by level (README tier rule in `specs/treadmill.json` and `asset_ids.json`):

| Tier | Suggested min level | Colour | Parts |
| ---: | ---: | --- | --- |
| 1 | 1 | `#1E90FF` blue | `Tier1_GlowStrip_L`, `Tier1_GlowStrip_R`, `Tier1_SpeedChevron_L`, `Tier1_SpeedChevron_R` |
| 2 | 4 | `#00D4FF` cyan | `Tier2_GlowStrip_L`, `Tier2_GlowStrip_R`, `Tier2_SpeedChevron_L`, `Tier2_SpeedChevron_R` |
| 3 | 8 | `#F2FBFF` white | `Tier3_GlowStrip_L`, `Tier3_GlowStrip_R`, `Tier3_SpeedChevron_L`, `Tier3_SpeedChevron_R` |

Show each tier whose `minLevel` is <= the treadmill level, and hide every `Tier*` part at level 0. In the
spec the tiers are cumulative (1 chevron at tier 1, 2 more at tier 2, 3 more at tier 3, plus the strips).
The neon display is the part `ConsoleDisplay`; the preview shows all three tiers at once.

### Upgrade Board screen

`BoardScreen` is the blank dark panel (3.0 x 2.66 studs, front face -Z, centre `(0, 1.98, -0.225)`). Put a
`SurfaceGui` on its `Front` face to fill it with the upgrade text.

## Checks run here

- `blender/tools/verify_glb.py` (GLB re-import, node names, rest centres/sizes): passes for the 3 helpers.
- `blender/tools/verify_rig.py`: 15 bones, 16 parts, rigid weights and both actions pass; the only reported
  failure is `action run missing`, which is expected because helper NPCs only have `idle` and `walk`.
- `tools/unitpipe/import_unit.mjs --dry-run`: all 8 inputs convert (5 static rest tables; 3 helpers x 2
  `.rbxmx` clips).
- Previews reviewed: `../previews/*.png`.

## Not verified in engine

There is no Roblox Studio or live server in this chat. The upload key can upload but cannot download or
inspect assets, so these were not seen inside Roblox: MeshPart names created from the GLB nodes (same
assumption as the units and packs), how Roblox maps `COLOR_0`, facing direction, clip playback, SurfaceGui
text fit on `BoardScreen`, and how the tiers look in the live map lighting.
