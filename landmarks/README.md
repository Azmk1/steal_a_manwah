# Zone landmarks - six real 3D models for the far end of each zone lane

Six static landmark models for Steal a Manhwa Pack, one per zone (p1 to p6), built with the prop kit
pipeline (`propkit/prop_common.py`, `propkit/prop_models.py` primitives) in headless Blender 4.5.18 and
uploaded with `tools/unitpipe/import_unit.mjs --static` to group `5809182`. This kit only builds, previews
and uploads the models; it never edits or publishes `Place1.rbxl`, `blender/`, `audio/` or `promo/`. A later
chat inserts them.

| Zone | Manhwa | Model | Kind | Footprint W x D (studs) | Height | Parts | Tris | Model asset id | Preview |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | --- | --- |
| p1 | The Sound of Your Heart | Newsstand Kiosk Tower | `p1_newsstand` | 15.0 x 8.48 | 23.8 | 12 | 8128 | `74579586848269` | `landmarks/previews/p1.png` |
| p2 | Lookism | Lookism High School Gate | `p2_school_gate` | 16.4 x 8.0 | 25.94 | 12 | 7508 | `91945434811527` | `landmarks/previews/p2.png` |
| p3 | Wind Breaker | Wind Breaker Courier Sign | `p3_courier_sign` | 13.0 x 5.31 | 19.58 | 11 | 7532 | `79787987170370` | `landmarks/previews/p3.png` |
| p4 | Noblesse | Noblesse Dark Fountain | `p4_fountain` | 16.0 x 9.4 | 13.05 | 15 | 3748 | `133109504664026` | `landmarks/previews/p4.png` |
| p5 | Tower of God | Tower of God Tower Base | `p5_tower_base` | 16.0 x 8.4 | 25.1 | 9 | 7340 | `84610363518297` | `landmarks/previews/p5.png` |
| p6 | Solo Leveling | Solo Leveling Shadow Gate | `p6_shadow_gate` | 16.18 x 7.6 | 20.1 | 9 | 5084 | `92331348206135` | `landmarks/previews/p6.png` |

Uploaded ids are in [asset_ids.json](asset_ids.json) (the source of truth): per zone the model asset id,
part names, glow parts, size, bounds, the `Base` part entry and, for p6, the `PortalGlow` part entry.

## Look and conventions

Same kit as the units, guardians and props: blocky toy forms made of bevelled boxes, spheres, cylinders,
frustums and octagonal prisms; one white material with `COLOR_0` vertex colours; glow geometry lives in
its own named parts (`material = "Neon"` in the rest table, so the pack module sets `Material = Neon` on
them); 1 unit = 1 stud; a player is about 5 studs tall.

- **Origin = ground centre** (y = 0 is the floor), **front faces -Z**, left = -X.
- **Main body part `Base`**: every model has a part named `Base` that contains the solid two-step base on
  the floor (plus the main body mass). `asset_ids.json` has its centre and size.
- **Solid base, nothing loose**: every model sits flat on its own base at y = 0; every part touches or
  overlaps `Base` (or a part that touches `Base`), so the lane around and under the model stays clear.
  No part is thinner than 0.30 studs; no scripts or logic are in the models.
- **Cyan neon accents**: p1, p2, p3 and p4 use cyan glow parts; p5 uses cyan runes plus amber gems;
  p6 uses the violet / purple glow of the shadow gate.
- **p6 `PortalGlow`**: the portal plane is the separate part `PortalGlow` (Neon, centre `(0, 9.686, -0.095)`,
  AABB `8.58 x 16.97 x 0.89` studs extending from y = 1.2 up to 18.17). It holds the deep violet plane,
  the two spiral arms and the pale core diamond, so the game can animate it (pulse, brightness) or hide
  it as one part without touching the stone arch.
- **Sizes**: all six are within the 12 to 22 studs wide and 10 to 26 studs tall window. The footprint is
  the width x depth of the whole model (the base plinth), measured from the built geometry.

## Placement (for the chat that inserts them)

Each model is built to sit at the far end of its lane as the focal point, centred on the lane (the
map revamp put the old part-built landmarks at `x = -183.5`, `z = gateZ - 146`, facing back down the
lane toward the gate). The model front is -Z, so place it with its front toward +Z (rotate 180 degrees
around Y from the default CFrame if the inserter faces -Z down the lane). Spread over the road, the models
are 13.0 to 16.4 studs wide and 5.3 to 9.4 studs deep; the whole model stands on its own base plinth.

| Zone | Landmark | What is on it |
| --- | --- | --- |
| p1 | Newsstand Kiosk Tower | sunny yellow kiosk tower on a navy and cream plinth, dark serving window with counter, shelf and 4 magazines, 8-stripe red/cream awning, 9 stacked newspaper bundles on the plinth, navy roof and a tilted folded-newspaper sign in a cyan neon frame, cyan strips and double diamond on the upper tower |
| p2 | Lookism High School Gate | cream masonry pillars with crimson and lime bands, closed iron double gates with pickets, stone sign board (gold crest, crimson centre, navy name bars, cyan neon strips), gold-rimmed clock, open belfry with gold bell, crimson eave band, navy hip roof and gold finial |
| p3 | Wind Breaker Courier Sign | concrete pad with cyan strip, two coral posts, navy crossbeam, big coral courier sign (parcel emblem, speed lines, cyan chevrons and underline), metal three-hoop bike rack, parked blocky coral courier bike with yellow delivery box, gold wind vane with compass cross, arrow, tail fin and cyan neon compass star |
| p4 | Noblesse Dark Fountain | two-step dark plinth, octagonal dark stone basin with light rim and blue water, central stem with gold bands, noble crest (midnight shield, gold border and crown, crimson jewels, ice-blue glowing diamond), upper bowl with finial and glowing gem, two braziers with cyan flames, cyan gems inlaid on the basin faces |
| p5 | Tower of God Tower Base | two-step stone plinth, two piers and top block forming a 7.6 x 12 doorway with a chamfered arch ring and gold keystone, dark interior with a newel column and 13 winding spiral steps, gold bands and pilasters, cyan and amber arch runes, big cyan sigil and pier rune strips, glowing cyan top crystal |
| p6 | Solo Leveling Shadow Gate | two-step obsidian plinth, two pillars and two slanted beams meeting at a violet crystal keystone, jagged shards on pillars, plinth corners and beams, violet rune strips and gems, and the separate Neon `PortalGlow` plane with spiral arms and pale diamond core |

## Files

```
landmarks/
  README.md              this file
  build_landmark.py      build one landmark: GLB, clips JSON, .blend, 3/4 preview, build.json, checks
  landmark_models.py     geometry for the six landmarks + size / Base / support / thickness checks
  specs/p1.json..p6.json zone, manhwa, kind, name, title, design, size, placement, palette, preview direction
  previews/p1.png..p6.png  3/4 Cycles CPU previews (640 x 520, 16 samples) in zone floor / backdrop colours
  asset_ids.json         uploaded model asset ids, parts, glow parts, sizes, Base and PortalGlow data
  upload_all.sh          uploads the six models with tools/unitpipe/import_unit.mjs (restartable, group 5809182)
  assemble.py            writes asset_ids.json from landmarks/out/ + landmarks/out/upload/manifest.json
  out/                   build + upload output (gitignored)
```

`landmark_models.py` reuses `propkit/prop_common.py` and the `blender/unit_geom.py` primitives without
changing any file in `propkit/` or `blender/`.

## Build, preview, upload

Run from the repo root (needs `bash blender/install_blender.sh` once):

```bash
# 1. Build + 3/4 preview for every model (about 9-11 s each)
for z in p1 p2 p3 p4 p5 p6; do
  blender/blender --background --factory-startup --python-exit-code 1 --python landmarks/build_landmark.py -- \
      --spec landmarks/specs/$z.json --samples 16
done
# --no-render skips the preview (~0.3 s per model).

# 2. Upload 6 static Models to group 5809182 (needs ROBLOX_API_KEY)
bash landmarks/upload_all.sh

# 3. Write landmarks/asset_ids.json
python3 landmarks/assemble.py
```

`build_landmark.py` refuses to finish if a check fails and prints `LANDMARK_OK {...}` with the part count,
triangles, size and check result. The uploader writes `Pack_<modelAssetId>.lua`, `<modelAssetId>.json` and
`manifest.json` to `landmarks/out/upload/`.

## Checks run here

- `build_landmark.py` checks per model: width 12 to 22 studs, height 10 to 26 studs, depth at most 14,
  bottom at y = 0, `Base` exists and reaches the floor, no part thinner than 0.28 studs, every part
  connected to `Base` (touching or overlapping), no glow colour mixed into a non-glow part; p6 must have
  a glow (Neon) part named `PortalGlow`. All six pass; min part dimensions are 0.30 to 0.49 studs and all
  parts (9 to 15) are connected.
- GLB inspection (`propkit` `inspect_glb`): node names match the part list and every primitive has
  `COLOR_0`; all six pass.
- `tools/unitpipe/import_unit.mjs --static --dry-run` converts all six rest tables.
- Previews reviewed: `landmarks/previews/p1.png` .. `p6.png`. p3 had the bike moved in front of the rack
  hoops, p5 had the arch voussoirs widened into a continuous ring, and p6 had the portal swirl moved in
  front of the portal plane and its preview emission lowered so the purple reads; all three were rebuilt
  and re-uploaded after review (the ids above are the final uploads).

## Not verified in engine

There is no Roblox Studio or live server in this chat. The upload key can upload but cannot download or
inspect assets, so these were not seen inside Roblox: the MeshPart names Roblox creates from the GLB nodes
(same assumption as the units, packs and prop kit), how Roblox maps `COLOR_0`, facing direction, how
`PortalGlow` looks and animates with the live map lighting, and how the models sit at the lane ends.
The first in-game check should spawn one model, confirm its part names (including `Base` and, for p6,
`PortalGlow`), and tune `PortalGlow` brightness or transparency in the live lighting if needed.

## What I would change after seeing the renders

- **p3**: the bike and rack are still small and close together under the big sign; a wider pad (about
  1.5 studs more in Z) and a rack moved beside the bike would make both read more clearly from lane height.
- **p4**: the preview glow is almost white (prop kit emission 4.0), so the cyan of the flames and
  basin gems reads as white; in the game the Neon material keeps the cyan colour, but a lower preview
  emission like p6 would show it better.
- **p6**: the portal plane reads blue-violet rather than deep purple in the preview; the vertex colours
  are a deep violet (`#4A1FC0` plane, `#8B4DFF` swirl) and the Neon material in game will show that, but
  the preview could be pushed darker (`glow` emission nearer 0.8) to match the "dark portal" look.
