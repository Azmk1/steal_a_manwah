# Blender unit builder — headless hatching NPC units (phone-only path, no PC, no Studio)

This folder builds the 55 hatching NPC units and 6 zone guardians for **Steal a Manhwa Pack** as standard
**Roblox R15 rigs** on a Linux cloud machine with no desktop, no GPU and no Roblox Studio. One JSON spec goes
in; a Roblox-ready GLB, a clips JSON, a `.blend` source, and a 3-pose Cycles preview come out.
`tools/unitpipe/import_unit.mjs --r15` then uploads the GLB as one Model asset (group 5809182); the official
Roblox R15 animation ids play on it (`idle 507766666`, `walk 507777826`, `run 507767714`), so no custom clips
are uploaded. The old custom-rig models and clips stay in `ServerStorage` as the fallback. Details:
[UNITS.md](UNITS.md) and [GUARDIANS.md](GUARDIANS.md).

```
blender/
  blender                  wrapper: runs bin/blender-4.5.18-linux-x64/blender with the local libs
  install_blender.sh       installs Blender 4.5.18 LTS into bin/ + libs/ and writes the blender wrapper (no root)
  bin/                     Blender 4.5.18 LTS (official tarball), libs/ (X11/GL .deb files, no root)
  r15_spec.py              standard R15 part sizes, joint C0/C1 values, centres, heights, scale (one source of truth)
  build_unit.py            main generator (CLI): standard R15 rig, scale 1
  unit_geom.py             primitives, palette, vertex colours, mesh objects (design boxes remapped to R15 parts)
  unit_parts.py            layout, colours, head / face / hair / glasses / headband builders
  unit_outfit.py           torso, coat, skirt, sword, arms, legs builders
  unit_anim.py             idle/walk/run poses, 15-bone armature, auto weights, actions, clips sampling
  unit_preview.py          Cycles CPU 3-pose preview sheet
  specs/                   p1-09.json, p6-09.json, p4-09.json
  units/<id>/              <id>.glb, <id>.clips.json, <id>.blend, preview.png, build.json (build.log in batch)
  build_all.sh             batch build (+ optional --upload)
  ServerStorage/           UnitManifest.lua + 55 R15 Unit_<newId>.lua + 55 legacy Unit_<oldId>.lua
  r15_asset_ids.json       all 55 R15 unit ids, rig facts, accessories and legacy fallback ids
  UNITS.md                 table of all 55 cards: rarity, manhwa, R15 model id, accessories, fallback id, preview path
  tools/upload_r15.sh      upload the 55 R15 unit models + 6 R15 guardian models (Model only, group 5809182)
  tools/assemble_r15.py    copy R15 modules into ServerStorage, write manifests + r15_asset_ids.json
  tools/make_specs.py      design table that writes all 55 specs/*.json (rarity accents applied here)
  tools/upload_all.sh      upload every spec in order (skips units already in the manifest)
  tools/cycles_test.py     small Cycles CPU test render
  tools/contact_sheet.py   tiles preview PNGs into one review sheet
  tools/make_units_md.py   writes UNITS.md from specs + manifest + build.json
  tools/test_lua_unit.mjs  runs generated Unit_*.lua under the Luau CLI with the importer's API stub
  tools/verify_glb.py      re-imports a GLB into fresh Blender and checks it against the clips rest data
  tools/verify_rig.py      checks the .blend: 15 bones, rigid weights, 3 actions, rigid deformation
  tools/verify_clips.mjs   runs the clips through the repo importer's own math and checks loops/joints
  game/                    shallow clone of https://github.com/Azmk1/steal_a_manwah.git (reference + importer).
                           Place1.rbxl is NOT edited here. Uploads only write game/tools/unitpipe/out/.
  (Not in git: bin/, units/, game/, out/, blender wrapper, *.log - see repo .gitignore.)
```

## 1. Install Blender (fresh cloud chat)

Already installed here. To redo it in a fresh cloud chat (no root needed):

```bash
git clone --depth 1 https://github.com/Azmk1/steal_a_manwah.git blender/game   # only if blender/game/ is missing
bash blender/install_blender.sh
```

`install_blender.sh` does three things:

1. Downloads the official tarball
   `https://download.blender.org/release/Blender4.5/blender-4.5.18-linux-x64.tar.xz` (361 MB) into `blender/bin/`
   and extracts it to `blender/bin/blender-4.5.18-linux-x64/`.
2. A bare Ubuntu cloud image lacks the X11/GL libraries Blender links against (even headless). The script runs
   `apt-get update` / `apt-get download` as a normal user with temporary state directories, then unpacks the
   `.deb` files into `blender/bin/libs/` (`libx11-6`, `libxrender1`, `libxfixes3`, `libxi6`, `libxkbcommon0`,
   `libsm6`, `libice6`, `libxext6`, `libxxf86vm1`, `libxrandr2`, `libxinerama1`, `libxcursor1`, `libgl1`,
   `libglx0`, `libglvnd0`, `libegl1`, `libopengl0` and their dependencies).
3. Writes `blender/blender`, a wrapper that exports `LD_LIBRARY_PATH` to those libs and execs the real binary.

**Version: Blender 4.5.18 LTS** (build 2026-12-15). Check it and Cycles on CPU:

```bash
blender/blender --version                                   # Blender 4.5.18 LTS
./blender/blender --background --factory-startup --python blender/tools/cycles_test.py -- blender/out/cycles_test.png
# -> CYCLES_OK device=CPU samples=16 size=200x150 seconds=0.84
```

The machine has 2 CPU cores and no GPU; Cycles runs on CPU with OpenImageDenoise. Previews use Cycles CPU.
System packages do not survive a sandbox archive; `blender/bin/` and `blender/units/` do (they are under `/workspace`).

## 2. Build one unit (one command)

```bash
cd blender
./blender --background --factory-startup --python-exit-code 1 --python build_unit.py -- --spec specs/p1-09.json
```

Writes `units/<id>/` with `<id>.glb`, `<id>.clips.json`, `<id>.blend`, `preview.png`, `build.json`.
Options: `--out <dir>` (default `units`), `--no-render` (≈1.1 s instead of ≈60 s), `--samples 32`,
`--res 960x640`, `--preview-only` (do not rebuild: open the existing `.blend` and render only
`preview.png`; used for cheap 512×384 / 8-sample previews, ≈4 s each).

Cheap preview for one unit or all units:

```bash
./blender --background --factory-startup --python-exit-code 1 --python build_unit.py -- \
    --spec specs/p2-01.json --preview-only --samples 8 --res 512x384
for f in specs/*.json; do ./blender --background --factory-startup --python-exit-code 1 --python build_unit.py -- --spec "$f" --preview-only --samples 8 --res 512x384 >/dev/null; done
```

All 55 specs are written by `python3 tools/make_specs.py` (edit the design table there, then rerun it).

## 3. Build a batch (one command)

```bash
bash blender/build_all.sh                 # every blender/specs/*.json  (add --upload to upload each unit too)
bash blender/build_all.sh blender/specs/p4-09.json
```

Three units with previews take ≈3 minutes. Cloud commands time out at 5 minutes, so run larger batches in
chunks (or in the background) — the script stops at the first failed unit and prints the log path.

## 4. Upload to Roblox (from the repo clone)

Project secrets `ROBLOX_API_KEY` and `ROBLOX_UNIVERSE_ID` must be set (they are in this chat). No npm install
needed; the importer uses only Node built-ins.

```bash
cd blender/game
node tools/unitpipe/import_unit.mjs --glb ../units/p1-09/p1-09.glb --clips ../units/p1-09/p1-09.clips.json --name p1-09
```

It uploads the GLB as a `Model` and converts each clip to a `KeyframeSequence` (`.rbxmx`) and uploads 3
`Animation` assets. Outputs land in `blender/game/tools/unitpipe/out/`: `<modelId>.json`, `Unit_<modelId>.lua`,
`manifest.json`, `UnitManifest.lua`, `rbxmx/<unit>/*.rbxmx`. Add `--dry-run` to test conversion without
uploads. Run uploads one at a time: `manifest.json` is read-modify-write.

To upload every unit in `specs/` sequentially (skips units already in `manifest.json`, so it can be restarted):

```bash
bash blender/tools/upload_all.sh            # progress in blender/upload.log
```

The copies of `Unit_<modelId>.lua` and `UnitManifest.lua` in `blender/ServerStorage/` are the same files, collected
for inserting into the place.

## 5. Spec format

One JSON object per unit. Only `id`/`name` are needed; everything else has defaults. Colours are `#RRGGBB`
(sRGB). Template — the real `specs/p1-09.json`:

```json
{
  "id": "p1-09",
  "name": "Lookism",
  "title": "Tough Guy - black school uniform",
  "height": 5.0,
  "build": "chunky",
  "skin": "#E6B48F",
  "hair": { "style": "slick", "color": "#101014", "highlight": "#252938" },
  "face": { "expression": "tough", "eye": "#1E1613", "brow": "#0E0E12", "lip": "#8C4A45" },
  "outfit": {
    "style": "school_gakuran",
    "top": "#15171E", "sleeves": "#15171E", "forearms": "#15171E",
    "shirt": "#F1F2F4", "collar": "#F1F2F4", "cuffs": "#F1F2F4",
    "trim": "#D9B25F", "trimMetal": 0.6, "buttons": "#E4BE6A",
    "pants": "#15171E", "belt": "#0B0C10", "shoes": "#0C0D11", "sole": "#2A2D36", "shoeAccent": "#D9B25F"
  },
  "extras": {
    "glasses": { "frame": "#16181D", "lens": "#3A4A5C" }
  }
}
```

| Field | Values | Meaning |
| --- | --- | --- |
| `id` | string | File/unit name (`p1-09`). Default: slug of `name`. |
| `name`, `title` | string | Shown in build.json / asset display name. |
| `height` | studs, default `5.0` | Total height, feet to top of hair. Roblox uses 1 stud = 0.28 m, so 5.0 studs = 1.40 m. The built character is scaled to hit this exactly. |
| `build` | `chunky` (default), `regular`, `slim` | Width / depth / limb-thickness profile. |
| `skin` | hex | Skin colour. |
| `hair.style` | `slick`, `short`, `spiky`, `messy`, `bob`, `long`, `ponytail`, `bun`, `twin`, `bald` | Hair mesh set. `long` and `bob` include front locks; `spiky` adds cone spikes; `bun` is an updo with a top knot; `twin` has two side tails; `long` can carry the hairclip. |
| `hair.color`, `hair.highlight`, `hair.clip` | hex | Main colour, optional streak colour (drawn by every hair builder that has hair, as a streak on the top / fringe), optional clip colour. |
| `face.expression` | `tough`, `calm`, `bright` | Brow angle, eye shape, lashes, mouth, blush. `bright` adds lashes, lip colour, smile and blush automatically; `calm` / `tough` draw `face.lip` as a lip-colour tint behind the mouth line when set. |
| `face.eye`, `brow`, `mouth`, `lip`, `blush` | hex | Optional overrides. |
| `outfit.style` | `school_gakuran`, `school_blazer`, `long_coat`, `preppy_girl`, `casual` | Gakuran = buttoned stand-collar uniform; blazer = shirt + tie + lapels; long_coat = high collar + inner V panel (+ glow if set); preppy_girl = V shirt, rounded collar, ribbon bow, waist band; casual = plain V shirt. |
| `outfit.top`, `sleeves`, `forearms`, `cuffs` | hex | Jacket/torso, upper arms, lower arms (e.g. skin for short sleeves), wrist cuffs. |
| `outfit.shirt`, `collar`, `tie`, `ribbon` | hex | Inner shirt, collar/cuff default, tie and ribbon colours. |
| `outfit.trim`, `trimMetal`, `buttons` | hex, 0–1, hex | Buttons, buckles, guard, pocket line, sock bands. |
| `outfit.pants`, `belt`, `socks`, `shoes`, `sole`, `shoeAccent`, `hands` | hex | Lower body colours (`hands` defaults to `skin`, e.g. gloves). |
| `extras.coat` | `{ "length": "long" \| "short" \| "none", "color", "inner" }` | Coat tail panels on the pelvis part (open front, side + back panels). `long` reaches the knees. |
| `extras.sword` | `{ "blade", "hilt", "glow", "angle" }` | Sword worn on the back (UpperTorso part), hilt over the right shoulder, glowing blade lines. |
| `extras.glow` | `{ "color", "strength", "chest", "cuffs", "buckle" }` | Emissive chest gem + V lines (only for `long_coat`, `casual`, `school_blazer`, and only when `chest` is true), cuff rings, belt buckle (bright in vertex colours, real emission in preview; there is no belt or buckle when `extras.skirt` is set, so `buckle` is false on skirted cards). No glow key = no glow. |
| `extras.headband` | `{ "color", "trim", "bow": true/false }` | Band around the forehead; optional ribbon bow on top-left. |
| `extras.glasses` | `{ "frame", "lens", "shape" }` | Frames, lenses, bridge and temples. `shape` is `"square"` (default) or `"round"` (circular frames and lenses, used where the title says round glasses). |
| `extras.skirt` | `{ "color", "trim", "length" }` | Pleated (16-sided) skirt on the pelvis part; upper legs become skin, lower legs knee socks, shoes get a sole colour. `length` in studs (default 0.72). |
| `extras.hairclip` | any truthy | Adds the hairclip (colour from `hair.clip`). |

**Rarity marker.** All 55 specs carry the card rarity in `"rarity"` and show it in the colours: Common = grey
trim, buttons and soles; Rare = blue trim + blue glow; Epic = purple trim + purple glow; Legendary = gold trim +
gold glow; Mythic = black + red trim + red glow. `tools/make_specs.py` applies this to `outfit.trim`,
`outfit.buttons`, `outfit.shoeAccent`, `outfit.sole` and `extras.glow` (chest gem where the outfit style has
one, cuff rings, belt buckle). The 55 designs are original text descriptions; no official art, logos or covers
were used.

## 6. What the generator produces and why

- **16 standard R15 body parts.** `HumanoidRootPart` (hidden 2 x 2 x 1 box) plus the 15 standard R15 parts
  (`LowerTorso`, `UpperTorso`, `Head`, `Left/RightUpperArm/LowerArm/Hand`, `Left/RightUpperLeg/LowerLeg/Foot`)
  at Roblox's exact R15 sizes and rest centres times the rig scale (`blender/r15_spec.py`), feet at y = 0, head
  above `UpperTorso`, arms hanging from the shoulders, legs from the hips. Every unit is 5.4572 studs tall
  (`HipHeight` 2.1924, `rootHeight` 3.1924). The 15 joints (`Root`, `Waist`, `Neck`, shoulders, elbows, wrists,
  hips, knees, ankles) use Roblox's canonical R15 C0/C1 values.
- **Look kept as `Acc_*` accessories.** Each builder still works in its old design-space boxes; `PartMesh`
  remaps every body part to the standard R15 box and any piece that does not fit the box (hair, hat, coat,
  skirt, sword, glasses, glow cuffs, ...) becomes an `Acc_<host>` MeshPart with its own size/centre, welded to
  its host R15 part with a `WeldConstraint`. All 55 designs stay distinct (545 `Acc_*` parts across the set).
- **Armature and weights.** `UnitRig` has 15 bones named after the 15 R15 body parts, parented like R15
  (`LowerTorso` root bone, arms from `UpperTorso`, legs from `LowerTorso`). Each body part and each `Acc_*`
  piece is locked rigidly (weight 1.0) to its host bone so the reference clips and previews bend at the joints
  without stretching. `verify_rig.py` checks this numerically.
- **Animations.** The place plays the **official Roblox R15 animation ids** through the `Animator`
  (`idle 507766666`, `walk 507777826`, `run 507767714`; no custom clip upload). The old reference \`idle\`/\`walk\`/\`run\`
  actions (30 fps) are still generated in the `.blend` and clips JSON for the preview render and the legacy
  custom-rig pipeline; they are not uploaded for the R15 models.
- **Clips JSON.** `{ unit, fps, rigType: "R15", scale, heightStuds, feetY, rest, accessories, joints, animations, clips }`:
  `rest` has the 16 R15 parts (`position`, `pivot`, `size`, `parent`, `joint`), `joints` has the 15 standard
  joints with `c0`/`c1`, `accessories` lists the `Acc_*` pieces with host and rest transform, and the 3 reference
  clips stay for the legacy pipeline.
- **GLB.** 16 nodes named exactly like the R15 parts plus one node per `Acc_*` accessory, each a mesh with
  part-local geometry and node translation = rest centre (glTF Y-up frame). Colours are baked into `COLOR_0`
  vertex colours with one white material. The armature and actions live in `<id>.blend` and are not in the GLB,
  because the unitpipe loader rebuilds the rig from the named MeshParts.
- **Clips JSON.** `{ unit, fps, rest, clips }`; `rest` has all 16 parts (`position`, `rotation`, `pivot`,
  `size`, `parent`, `joint`); each clip lists all 16 bones for every frame with `time`, `position`,
  `rotation` `[x, y, z, w]`. Clip `duration` is `frames / 30`.
- **preview.png.** One 960×640 Cycles CPU render (32 samples + denoise) showing the same unit in idle, walk
  and run poses side by side on a simple studio floor. Uses the real materials (including emission for glow).

## 7. Verification

```bash
cd blender
# 1. GLB re-imports into a fresh Blender and matches rest centres/sizes; has vertex colours
./blender --background --factory-startup --python-exit-code 1 --python tools/verify_glb.py -- units/p1-09/p1-09.glb units/p1-09/p1-09.clips.json
# 2. .blend: 15 bones, rigid weights, 3 actions, pose deformation rigid, joints bend
./blender --background units/p1-09/p1-09.blend --python-exit-code 1 --python tools/verify_rig.py
# 3. clips through the importer's own converter: seamless loops, orthonormal joint deltas, rbxmx builds
node tools/verify_clips.mjs units/p1-09/p1-09.clips.json
# 4. all 55 generated ModuleScripts in the Luau CLI (needs the luau binary from github.com/luau-lang/luau/releases)
node tools/test_lua_unit.mjs /path/to/luau
```

All three pass for p1-09, p6-09 and p4-09, and for 5 extra smoke specs covering every hair style, outfit
style and build (no renders). Measured for the three uploaded units: GLB bbox vs rest error < 0.01 studs;
loop error 1.2e-7 inside Blender and 0 on the JSON keys; joint delta translation ≤ 0.12 studs; walk hip
rotation 27.9°, run 57.3°; root bob 0.029/0.056/0.118 studs.

## 8. Proven results (2026-12-23, group `5809182`)

All 55 cards are built and uploaded: **55 Models + 165 Animations = 220 assets**. Full table with every model
id, animation id and preview path: [UNITS.md](UNITS.md). The three units from the first proof were rebuilt with
the rarity colour rule (red-black Mythic accents) and re-uploaded; their current ids are in UNITS.md.

Measured on this cloud machine (2 CPU cores, 3.8 GB RAM):

| Step | Time |
| --- | ---: |
| Build without preview (Blender start + geometry + rig + actions + GLB) | **1.1 s** per unit (55 units: 57 s) |
| Preview (512x384, 8 samples, Cycles CPU + denoise, `--preview-only`) | **3.2–4.1 s** per unit (55 units: ~4 min) |
| Preview (960x640, 32 samples, full build) | 57–60 s per unit |
| Upload (1 Model + 3 Animations, sequential, one at a time) | **15–26 s** per unit, ~20 s average |
| **All 55: build + upload (no previews)** | build 57 s + upload 18 min 41 s (+ one re-upload of p2-07) |
| **All 55: previews at 512x384 / 8 samples** | ~4 min |

Verification run on the final set:
- `verify_glb.py`, `verify_rig.py` and `verify_clips.mjs` pass on a sample of the new units (p2-06, p3-01,
  p5-07, p6-10).
- `tools/test_lua_unit.mjs` (Luau CLI + the importer's Roblox API stub) passes for **all 55** generated
  `Unit_<modelAssetId>.lua` modules: 16 parts spawned, 15 Motor6D joints, LeftHip C0/C1 equals the module's
  rest table, 3 AnimationTracks with the manifest asset ids, idle-to-walk switch, and the missing-part error.
- All 55 previews were reviewed (five contact sheets made with `tools/contact_sheet.py`). Two look-alike
  designs were changed and re-uploaded: p2-07 got a bob, p5-04 now wears a blazer. Remaining weak or repeated
  designs are listed in [UNITS.md](UNITS.md).

## 9. Putting the units into the game (next chat)

1. Insert the 56 files from `blender/ServerStorage/` into the place's `ServerStorage`: 55 ModuleScripts named
   `Unit_<modelAssetId>` and one ModuleScript named `UnitManifest`.
2. Add a server spawner (ServerScriptService) that does `local Manifest = require(ServerStorage.UnitManifest)`,
   requires `ServerStorage["Unit_" .. Manifest[cardId].modelAssetId]`, then calls
   `Unit.spawn(parent, cframe)` and `Unit.play(tracks, "idle" | "walk" | "run")`.
3. Publish the place once (another chat owns `Place1.rbxl`; this kit never edits it).
4. First in-game check: spawn one unit and confirm the 16 MeshPart names, vertex colours, facing direction
   and clip playback. None of that could be seen from the cloud chat.

## 10. What is still missing / not verified in engine

- **In-engine check (cannot be done from this cloud chat).** The upload key can upload but cannot download or
  inspect assets, and there is no Roblox Studio here, so playback was not seen in a live server. The Luau stub
  test runs the real ModuleScripts under the Luau CLI, but it is not Roblox.
- Not yet confirmed in Roblox: that the importer keeps the 16 node names as MeshPart names (the generated Lua
  reports the real part names if not), how it interprets `COLOR_0` vertex colours, and whether it keeps the
  glTF Y-up orientation (the GLB and clips JSON share one frame: character faces -Z, left at -X, 1 stud = 1
  unit; Roblox's importer may rotate by 180° - if a unit faces backwards, rotate the mesh parts or add a 180°
  fix in the loader).
- Rigid R15 parts can show seams or clip at extreme poses, like any classic Roblox body; long and short coat
  panels are rigid on the pelvis part and can intersect the legs in high kicks.
- Design variety: 55 characters are built from 9 hair styles, 5 outfit styles and the extra pieces above, so
  some silhouettes repeat (gakuran group, long-coat group, light preppy dress group). UNITS.md lists the weak
  ones. Extra pieces (capes, hats, animal ears, other weapons) would need new builders in `unit_outfit.py` /
  `unit_parts.py`.
- Assets were Approved at upload time; keep the local GLB and clips JSON (`units/<id>/`) so a moderated asset
  can be re-uploaded with the same command (a new model id is created; the old asset is left orphaned).
- The first-proof copies of p1-09, p6-09 and p4-09 (before the rarity recolour) are no longer in the manifest;
  they can be ignored or deleted in the Roblox dashboard.

## 11. Standard R15 rigs (published version 27)

Azm asked for standard Roblox R15 rigs instead of the custom rigs. All 55 units and 6 guardians were rebuilt
as proper R15 rigs and re-uploaded to group 5809182 (new `Model` ids; the old custom-rig models, modules and
custom clips stay in `ServerStorage` as the fallback).

- **Units**: 16 R15 body parts + `Acc_*` accessories (545 in total), 15 standard `Motor6D` joints with
  canonical C0/C1, `Humanoid.RigType = R15`, `HipHeight` 2.1924, height 5.4572 studs, feet at y = 0.
  Uploaded `55 Models` only (no custom clips); ids in `blender/r15_asset_ids.json` and `UNITS.md`.
- **Guardians**: same rig at scale 1.4 - height 7.6401 studs, `HipHeight` 3.0694, `rootHeight` 4.4694,
  16 R15 body parts + 13 `Acc_*` accessories each, zone looks kept (`guardians/previews/g1..g6.png`).
  Uploaded `6 Models`; ids in `blender/r15_asset_ids.json` and `guardians/asset_ids.json` (`legacy` keeps the
  old custom id + clips).
- **Animations**: official Roblox R15 ids played through the `Animator`:
  `idle = rbxassetid://507766666`, `walk = rbxassetid://507777826`, `run = rbxassetid://507767714`.
  `R15Catalog.animationSpeed(clip, speed, scale)` sets the playback speed to the ground speed
  (units: walk 5 studs/s -> x0.833, run 8 -> x0.5; guardians: chase run 14 -> x0.625, overdrive 16.1 -> x0.719,
  return walk 14 -> x1.667) so the feet do not slide badly.
- **Place**: `cd devtools && lune run r15/apply_r15.luau` inserts `ReplicatedStorage.R15Catalog`, the
  fallback-aware `UnitCatalog` / `GuardianCatalog`, the version-26 `GameServer` / `HatchServer` / `HatchMath` /
  `HudClient` sources with R15 support (`devtools/r15/sources/`), the manifests and the 55 + 55 unit modules,
  6 + 6 guardian modules and 6 pack modules. World positions are untouched.
- **Runtime**: `HatchServer` walks R15 units with `Humanoid:MoveTo` + `AutoRotate` inside the plot bounds,
  plays idle/walk/run through `Animator` with speed sync, keeps the 12-model cap, hide/show, sell, income and
  the UNITS panel 3D cards (preview clones strip joints, welds and animator); the carried backing card
  billboard hangs on the player's `RightHand` (R6 `Right Arm` / chest fallback). Fallback order for units and
  guardians: R15 module -> old custom-rig module -> part-built stand-in.
- **Checks**: `node tools/unitpipe/check_r15.mjs` reads all 61 modules plus GLB/clips JSON and confirms all 16
  R15 part names, 15 joints, C0/C1, sizes, height, feet y, GLB nodes and the fallback module;
  `devtools/tests/r15_tests.luau` (13 tests) covers `R15Catalog`, manifest completeness, modules and fallback.
  `devtools/verify.sh` runs `inspect_place.py`, the R15 check, 236 Lune tests and Selene (0 errors).
- **Not checkable here (needs Studio / a live server)**: unit facing, foot slide and animation playback.
