# R15 Base Plus Accessories Guardians - 0.78.0 (Roblox v71)

0.78.0 Guardian Accessories Pass converts all 6 zone guardians (g1..g6) to Roblox's standard R15 body plus accessory-only meshes. Every guardian body is the 16 plain R15 boxes at canonical sizes and rest centres with the 15 canonical Motor6D joints and the guardian's existing uniform scale (1.9x..2.1x): **192 body triangles**. All guardian modelling - clothes, face, head pieces, the huge zone silhouette and the glow - is in separate `Acc_*` accessory meshes, each welded to one valid R15 host part (never `HumanoidRootPart`), under the **3,000 accessory triangle** budget per guardian.

The same rule as 0.76.0/0.77.0 holds: the body is never sculpted or re-modelled. The build uses `guardians/build_guardian_accessories.py` (same plain-R15-body-plus-accessories logic as `blender/build_unit_accessories.py`, adapted for the guardian shapes in `blender/guardians/guardian_models.py` and `guardians/guardian_silhouette.py`). Ids, names, colours, clip names, chase speed (14 studs/s), wake time (1 s), catch range (3.5), scales, heights and save fields are unchanged. Old saves still load. No paid items.

## Guardian table

"Before" is the 0.77.0 guardian silhouette model (`guardians/models/gN/build.json`): R15 rig with sculpted geometry on the R15 body parts plus 13 `Acc_*` silhouette parts. "After" is the 0.78.0 model (`guardians/out_v78/gN/build.json`): plain R15 body plus welded accessories. Highest guardian accessory count: **2,996 / 3,000 on g3** (Courier Cyclone).

| Guardian | Name | Shape kept | Scale / height (studs) | Before total tris | Before body/acc tris | Before Acc_* parts | After body tris | After accessory tris | After total tris | After Acc_* parts | Under 3,000 | New model id |
| --- | --- | --- | --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
| g1 | Newsstand Golem | broadsheet twin newspaper pages | 2.1 / 11.4601 | 4,690 | 1,952 / 2,738 | 13 | 192 | 2,982 | 3,174 | 17 | yes | 117765987939311 |
| g2 | Hallway Tyrant | locker slab | 2.0 / 10.9144 | 4,182 | 1,448 / 2,734 | 13 | 192 | 2,990 | 3,182 | 17 | yes | 102799194777393 |
| g3 | Courier Cyclone | wheel ring | 1.9 / 10.3687 | 3,996 | 1,528 / 2,468 | 13 | 192 | 2,996 | 3,188 | 17 | yes | 132874713197033 |
| g4 | Midnight Regent | crescent halo | 2.0 / 10.9144 | 5,300 | 1,700 / 3,600 | 13 | 192 | 2,976 | 3,168 | 17 | yes | 75975589685832 |
| g5 | Tower Warden | spire/tower with spikes and beacon | 1.9 / 10.3687 | 4,422 | 1,420 / 3,002 | 13 | 192 | 2,992 | 3,184 | 17 | yes | 96801249064799 |
| g6 | Shadow Gatekeeper | shadow wings | 2.1 / 11.4601 | 4,908 | 1,802 / 3,106 | 13 | 192 | 2,964 | 3,156 | 18 | yes | 80318034597438 |

Totals after: **103 welded accessories**, **17,900 accessory triangles**, 192 body triangles each. Highest accessory triangle count: **2,996 on g3**. No guardian is over budget. g4 needed the seam-locked fallback trim (raw 3,752 accessory tris -> 2,976); g5's spikes, tower shaft and beacon stay on `Acc_UpperTorso_Extras` / `Acc_Head_Extras`; g1's newspaper pages, g2's locker, g3's wheel, g4's crescent and g6's wings stay on their `Acc_*_Extras` parts.

## What changed

- **Body:** each guardian now has 16 plain standard R15 boxes (192 tris, canonical sizes and rest centres scaled by the guardian's unchanged scale) and 15 canonical Motor6D joints (`Root`, `Waist`, `Neck`, `LeftShoulder`, `LeftElbow`, `LeftWrist`, `RightShoulder`, `RightElbow`, `RightWrist`, `LeftHip`, `LeftKnee`, `LeftAnkle`, `RightHip`, `RightKnee`, `RightAnkle`) with canonical C0/C1 values. The old model's sculpted body geometry is gone from the body parts.
- **Accessories:** each R15 host has an `Acc_<Host>_Look` accessory with the guardian's outfit, face and head details mapped into the R15 host proportions, and silhouettes use `Acc_<Host>_Extras`. Every accessory is a separate mesh, welded to a valid R15 host with `WeldConstraint`, parented in the rig, and bound to that host's joint so it follows the host through every clip. `HumanoidRootPart` has no accessory; old hidden root detail geometry is dropped.
- **Clips:** official R15 `idle` 507766666, `walk` 507777826 and `run` 507767714 stay on every guardian module. Per-guardian `roar`, `chase` and `carry` choices stay unchanged in `GuardianManifest`: `guardian_roar` (90714723852628), `guardian_carry` (126810751240787) and `run_fast` (101417677827103), with the same per-guardian clip and speed. `AnimCatalog.GuardianClips` loads all three and `GameServer` picks them through `GuardianCatalog.guardianAnimFor`; because accessories are welded to the R15 hosts, they stay attached in `guardian_roar`, `guardian_carry` and the movement clips.
- **Ids and mapping:** new model ids are listed above. The 0.77.0 active R15 guardian id is kept as `legacy` in `GuardianManifest` / `guardian_map.json` / `asset_ids.json`; the old custom-rig guardian stays as the last fallback (`fallback`). Names, pack ids, zone names, accents, shape labels, scales, heights and anim speeds are unchanged.
- **Gate:** `devtools/r15acc76/check_accessories_v76.mjs` now covers **all 61 characters (55 units + 6 guardians)** against `blender/r15_accessories_v78.json`, checking canonical joints/scales, plain body triangles, welded accessories, valid hosts, accessory-only budget <= 3,000, GuardianManifest active ids and per-guardian clips, AnimCatalog.GuardianClips and GameServer wiring, plus build.json and GLB facts. `devtools/tests/r15acc_v76_negative_test.mjs` is now 18 checks (13 unit + 5 guardian negative cases: renamed joint, over-budget accessories, missing `guardian_roar`, bad host, broken weld).
- **Place:** `devtools/guardsacc78/apply_guardsacc_v78.luau` inserts the 6 new guardian modules, swaps `ServerStorage.GuardianManifest`, and sets `ReplicatedStorage.GameConfig.Version = "0.78.0"`. `devtools/publish.mjs` publishes 0.78.0 as Roblox v71. Old modules stay in `ServerStorage` as legacy/fallback history.
- **Docs and renders:** `docs/CHANGELOG.md`, `docs/WIKI.md`, `AGENTS.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md` and `docs/LAUNCH_KIT.md` moved to 0.78.0 (Roblox v71). Before/after tiles, a group shot of all six, and phone-size contact sheets are in `promo/guardsacc_v78/`.

## Build, gate and render commands

```bash
# Build all six guardians (plain R15 body + accessories, budget 3,000)
blender/blender --background --factory-startup --python-exit-code 1 \
  --python guardians/build_guardian_accessories.py -- --out guardians/out_v78 --budget 3000

# Each guardian GLB/clips was uploaded with tools/unitpipe/import_unit.mjs --r15 --kind guardian
# --scale <design scale> --groupId 5809182; uploaded ids are in guardians/upload_v78/manifest.json.
# Sync the uploaded ids into the repo gate inputs and modules:
python3 guardians/sync_repo_v78.py

# Gate check and negative test (61 characters)
cd devtools
node r15acc76/check_accessories_v76.mjs
node tests/r15acc_v76_negative_test.mjs

# Place patch, extract, full gate and publish
lune run guardsacc78/apply_guardsacc_v78.luau
lune run extract_scripts.luau
./verify.sh
node publish.mjs
```

Before/after renders and sheets were made with:

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python guardians/render_tiles.py -- --only g1,g2,g3,g4,g5,g6 \
  --models guardians/models_v77_before --out promo/guardsacc_v78/before --samples 12 --plot-bg
blender/blender --background --factory-startup --python-exit-code 1 \
  --python guardians/render_tiles.py -- --only g1,g2,g3,g4,g5,g6 \
  --models guardians/out_v78 --out promo/guardsacc_v78/after --samples 12 --plot-bg
python3 devtools/guardsacc78/make_group_and_sheets.py
```

## What only Azm can check on phone

- Each guardian in the live game (zones 1..6): wake-up roar, chase and carry-return animations keep every accessory and the big silhouette attached to the body, with no detached or floating parts.
- Guardian scale, height and collision/catch distance feel right on phone (wake 1 s after entering, chase at 14 studs/s, catch at 3.5 studs); g5 still reads as the spiky Tower Warden.
- Gear/avatar rendering on low-end phone: vertex colours, glow and the dark navy HUD remain readable; no missing meshes after a rejoin or legacy fallback.
- Old save loads with the same coins, cards, units, helpers, rebirth and carried card.
- Experience visibility stays Private (Public OFF), monetization Off, and no paid items.
