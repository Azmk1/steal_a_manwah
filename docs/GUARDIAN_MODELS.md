# Guardian models - silhouette pass 0.41.0 (Roblox v41)

The six zone guardians are the scariest thing on the screen. Each guardian gets its own body,
head treatment and one huge readable shape, so the six are clearly different from each other
and from all 55 units at phone size and from 60 studs away. The locked zone accents stay the
same. The source table is `guardians/designs.json` (written by `guardians/design_table.py`); the
Blender builder (`guardians/build_guardians.py` + `guardians/guardian_silhouette.py`) and this
document both read that one table. The Blender meshes pass through the seam-locked polycut
pipeline in `blender/polycut/seamlock.py` with a 6,000-triangle budget per guardian.

Real manhwa titles are plain text names only. No cover art, no logos, no character likeness.

## Rig and rules

- Standard Roblox **R15** rigs: 16 standard body parts (`HumanoidRootPart` + the 15 R15 parts),
  15 canonical `Motor6D` joints (`Root`, `Waist`, `Neck`, shoulders, elbows, wrists, hips, knees,
  ankles), `Humanoid.RigType = R15`, `Animator`. **Joint names, rig proportions, standard part
  sizes and the roam path footprints do not change** - only the uniform rig scale changes, so
  `GameServer` moves the guardians along the same paths at the same ground speed.
- Each guardian is a uniform scale of the standard R15 rig. The rig **height** is 1.9x to 2.1x the
  5.4572-stud unit height (**10.37 to 11.46 studs**); with the huge back shape the top reaches
  11.86 to 13.20 studs (**2.15x to 2.42x** a unit). Feet stay at **y = 0**; `HipHeight` and
  `rootHeight` scale with the rig and are read from each generated module.
- All huge shapes, head pieces and glows are welded `Acc_*` accessory geometry. The 16 body
  parts keep exact R15 sizes and rest centres.
- Animations: the existing ids only, no new uploads. Official R15 `idle` 507766666, `walk`
  507777826, `run` 507767714 plus the two guardian animations `guardian_roar` 90714723852628 and
  `guardian_carry` 126810751240787 (and the shared `run_fast` 101417677827103 for the chase).
- Triangle budget: **at most 6,000 triangles per guardian** (units stay under 3,000).

## Zone accents (locked, do not change)

| Pack | Zone | Manhwa (text only) | Guardian | Accent | Accent name |
| --- | ---: | --- | --- | --- | --- |
| p1 | 1 | The Sound of Your Heart | Newsstand Golem | `#FF8A2B` | tangerine orange |
| p2 | 2 | Lookism | Hallway Tyrant | `#00D4FF` | cyan |
| p3 | 3 | Wind Breaker | Courier Cyclone | `#C8F53A` | lime |
| p4 | 4 | Noblesse | Midnight Regent | `#5B33D6` | indigo violet |
| p5 | 5 | Tower of God | Tower Warden | `#14C7B0` | jade teal |
| p6 | 6 | Solo Leveling | Shadow Gatekeeper | `#F0384B` | crimson red |

The accent colour is the guardian's glow material: the huge shape edge, the head piece and the
chest core all use it, so the eye finds the zone colour first from across the map.

## Guardian silhouette spec

| Guardian | Height | x unit | Huge readable shape | Head treatment | Accent glow | Why it reads from 60 studs on a phone |
| --- | ---: | ---: | --- | --- | --- | --- |
| **g1 Newsstand Golem** (p1) | 11.46 studs | 2.1x | `broadsheet`: twin giant flat newspaper pages (1.95 x 3.05 studs pre-scale, both flared up and out from the back past the head, top 12.86 studs) | Newsprint cap: wide folded-paper brim with a folded orange peak and an orange eye visor bar | Orange headline bars, page spines and a glowing chest sun diamond `#FF8A2B` | Two huge flat rectangles rise on both sides of the head; nobody else in the game is a flat bright page, so the shape reads as paper at once. |
| **g2 Hallway Tyrant** (p2) | 10.91 studs | 2.0x | `locker`: one giant steel school locker slab (1.45 x 3.20 x 0.92 studs pre-scale) bolted to the back, offset right and taller than the head (top 12.73 studs) | Tall swept pompadour crest and a wide dark-framed cyan sunglasses bar | Cyan locker vent slats, door handle strip and visor bar `#00D4FF` | A single tall dark slab breaks the right shoulder line above the head; the cyan vents flash on the dark slab. Asymmetric, unlike any unit prop. |
| **g3 Courier Cyclone** (p3) | 10.37 studs | 1.9x | `wheel`: one giant wheel ring (3.60 studs pre-scale diameter, 3.00-stud lime rim on the front face) mounted behind the back, wider than the torso (top 11.86 studs) | Long swept-back aero helmet tail with a lime spine and a wide lime visor | Lime rim ring, glowing hub cap, spoke bars and visor `#C8F53A` | A big lime-rimmed circle frames the whole torso. No unit has a large ring, so the circle stands out on the smallest phone. |
| **g4 Midnight Regent** (p4) | 10.91 studs | 2.0x | `crescent`: giant violet crescent moon halo arching over both shoulders (arc of 13 blocks, radius 1.56 studs pre-scale, tips pointing down-out, top 13.19 studs) | Tall swept silver crest under a floating violet crown ring | Violet inner crescent edge, crown ring and collar gem `#5B33D6` | A tall open crescent curve stands above both shoulders with a glowing inner edge. The open arc is unlike any block, blade or wing on a unit. |
| **g5 Tower Warden** (p5) | 10.37 studs | 1.9x | `spire`: wide stacked stone tower rising from the back to a broad pointed roof and beacon (2.60 studs pre-scale wide with three tiers and buttresses, top 12.69 studs; model `93711675827844`, old `114207286700876` kept as legacy) | Low four-block crenellated band around the head and twin glowing teal eye bars | Teal beacon tip, tower bands and slits and chest core `#14C7B0` | A wide stone tower with teal bands and a glowing teal beacon rises behind the head. At 60 studs the shaft is wider than the head, so it reads as a tower, not a thin spire. |
| **g6 Shadow Gatekeeper** (p6) | 11.46 studs | 2.1x | `wings`: two huge wide jagged shadow wings (three angular blades per side reaching ~3 studs pre-scale from centre, top 13.20 studs) | Long swept-back obsidian horns and a crimson visor slit | Crimson wing edge strips and a glowing back core diamond `#F0384B` | The widest shape in the game: two jagged wings reach far past both shoulders with red glow edges, so it fills the phone width. |

Shape families are all different: flat rectangles (g1), one vertical slab (g2), a circle (g3),
an open crescent (g4), a wide stone tower with a teal beacon (g5), wide wings (g6). Each one is far larger than
any unit prop (units carry handheld props and small headgear; guardians carry a building-sized
shape on the back).

## Roar and chase read per guardian

Each guardian picks one of the two existing guardian animations for its wake (roar) and its
return-with-card read, and its own chase animation and playback speed. All ids already exist;
nothing new is uploaded. Ground chase speed and paths are unchanged - only the animation
playback speed scale changes, so gameplay balance stays the same.

| Guardian | Wake (roar) | Roar speed | Chase clip | Chase speed | Carry clip | Carry speed |
| --- | --- | ---: | --- | ---: | --- | ---: |
| g1 Newsstand Golem | `guardian_roar` 90714723852628 | 0.82 | `run_fast` 101417677827103 | 0.92 | `guardian_carry` 126810751240787 | 0.95 |
| g2 Hallway Tyrant | `guardian_roar` 90714723852628 | 1.12 | `run_fast` 101417677827103 | 1.08 | `guardian_carry` 126810751240787 | 1.05 |
| g3 Courier Cyclone | `guardian_carry` 126810751240787 | 1.35 | `run_fast` 101417677827103 | 1.16 | `guardian_carry` 126810751240787 | 1.20 |
| g4 Midnight Regent | `guardian_roar` 90714723852628 | 0.78 | `guardian_carry` 126810751240787 | 1.00 | `guardian_carry` 126810751240787 | 0.90 |
| g5 Tower Warden | `guardian_carry` 126810751240787 | 0.85 | `guardian_carry` 126810751240787 | 0.90 | `guardian_carry` 126810751240787 | 0.88 |
| g6 Shadow Gatekeeper | `guardian_roar` 90714723852628 | 1.05 | `run_fast` 101417677827103 | 1.12 | `guardian_carry` 126810751240787 | 1.00 |

## Mapping, apply and review

- One mapping file: `guardians/guardian_map.json`. One apply script:
  `devtools/guardians/apply_guardians_v41.luau` (run from `devtools/`). It swaps in the six new
  `ServerStorage.Guardian_<id>` modules, writes `ServerStorage.GuardianManifest`, writes the
  updated `ReplicatedStorage.GuardianCatalog` and `ServerScriptService.GameServer` (per-guardian
  roar / chase / carry choice and speeds), and sets `GameConfig.Version = "0.41.0"`. The 0.40.0
  R15 guardians stay as the `legacy` R15 fallback and the old custom rigs stay as `fallback`.
- Sources and exports live under `guardians/`: `guardians/models/gN/` holds `gN.blend`,
  `gN.glb`, `gN.clips.json` and `build.json`; `guardians/upload/` holds the uploaded ids and
  generated modules. Gate inputs (`blender/guardians/specs`, `asset_ids.json`,
  `ServerStorage/GuardianManifest.lua`, `ServerStorage/Guardian_<id>.lua`,
  `blender/model_build_facts.json`) are refreshed by `guardians/sync_repo.py`.
- Review renders: `promo/guardians_v2/contact_sheet_390.png` (all six at 390x390) and
  `promo/guardians_v2/scale_vs_unit.png` (guardian side by side with a unit at true scale).
