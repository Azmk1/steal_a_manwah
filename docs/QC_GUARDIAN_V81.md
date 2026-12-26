# Guardian QC pass V81 - Stage 3: nests, spawn A, summary board (design and tooling only)

Scope: the six zone guardians of **Steal a Manhwa Pack** (stage 3 applied in **0.107.0**, Roblox **v103**,
main at `6298450`). Stage 1 fixed the six fairness numbers and stage 2 fixed the guardian look.
Stage 3 is the guardian nest, the spawn wiring and the safe-room summary board.

**This stage was built as design and tooling only; the place-owner chat then applied it and
published 0.107.0 (Roblox v103).** The tooling never uploads an asset and never writes the
GameConfig or GameServer logic. The nest audio cue ids are documented only and not wired; spawn B
stays off. `Place1.rbxl` now carries the applied stage 3 (spawn A).

- Pass marker: `ReplicatedStorage.QcGuardianV81S3 = "V81-QC-G3"` (an attribute, not a version).
- Spawn B marker (when the flag is on): `ReplicatedStorage.QcGuardianV81S3SpawnB = true`.
- Locked numbers untouched: wake **1.5 s**, chase speed **12**, catch **2.5**, overdrive **13.8**
  after 12 s, chase cap **20 s**, give-up **40 studs**, safe room **16 studs**, nest offsets
  **22 / 4**. `GameConfig` hash `3799ce48` and `GameServer` hash `cd8a4646` are byte-identical.
- Every character rig and NPC stays a Roblox standard R15 rig; this pass models no body rig.
- Renders are **software renders, not Roblox Studio screenshots** (Pillow box renderer).

Files owned by stage 3:

| File | Purpose |
| --- | --- |
| `devtools/qcguardianv81/s3/audit_s3.luau` | Read-only audit -> `audit_s3.json` (nests, zones, safe room, scripts, audio ids) |
| `devtools/qcguardianv81/s3/audit_s3.json` | Audit snapshot (60 old nest parts, baseline 1972 ws / 2865 total / 2888 proxies, hashes) |
| `devtools/qcguardianv81/s3/build_s3_spec.py` | Builds `spec_s3.json` (6 nests, board + legibility, spawn A/B, audio, budget) |
| `devtools/qcguardianv81/s3/spec_s3.json` | Single source of truth for stage 3 |
| `devtools/qcguardianv81/s3/QcGuardS3.luau` | Shared module: apply, rollback, budget, phone legibility model, state |
| `devtools/qcguardianv81/s3/apply_s3.luau` | Apply script: dry run by default, `--apply`, `--spawn-b`, `--rollback <json> --apply` |
| `devtools/qcguardianv81/s3/check_s3.luau` | Read-only check (pending 42/0, applied 170/0) -> `check_report*.txt` |
| `devtools/qcguardianv81/s3/rollback_s3.json` | Rollback manifest (60 old nest parts, 55 added parts, marker) |
| `devtools/qcguardianv81/s3/export_s3_scene.luau` | Read-only render export -> `scene_s3.json` |
| `devtools/qcguardianv81/s3/render_s3.py` | Pillow software renderer -> `promo/qcguardianv81/s3/` |
| `devtools/tests/qcguardianv81_s3_tests.luau` | Failing-first tests (18), registered in `devtools/verify.mjs` |
| `promo/qcguardianv81/s3/` | 12 nest views (8 and 15 studs), g1 guardian before/after, board at 11 studs, contact sheet, reference sheet |
| `docs/QC_GUARDIAN_V81.md` | This stage 3 audit, table, plan, commands, rollback and phone check list |

---

## 1. Audit (read-only, before any change)

Read from `Place1.rbxl` (read-only), `devtools/extracted/ReplicatedStorage.GameConfig.luau`,
`ServerScriptService.GameServer.luau`, `devtools/qcguardianv81/QcGuardV81.luau`, the guardian map
and the audio id files. Baseline measured with the `perfv67` formula:

| Item | Before |
| --- | ---: |
| Workspace parts | 1,972 |
| Total parts (`workspace + 893 runtime`) | 2,865 |
| Draw-call proxies (static measurement) | 2,888 of 3,000 |
| Current peak baseline (pickup pass) | 2,892 of 3,000 |
| Old nest parts | 60 (6 zones x 10: `GuardianNestDisc` + 8 `GuardianNestRing_*` + `PerfV81_GuardianNestSpike_1`) |
| Nest centre | `(-161.5, gateZ - 8)` for all 6 zones |
| Guardian home | `pedestal (-183.5, gateZ - 12) + (22, 4) = (-161.5, gateZ - 8)` = nest centre |
| Nest to gate exit line | 8.8 studs |
| Nest to pedestal | 22.36 studs |
| Safe room | `SectionsV78.SafeZone`, plaza X -235.6..-131.4, Z 388.9..435.1, spawn (-188, 16.6, 416) |
| Safe-room boards | Social leaderboard (-146, 416) and GuardianGantry warning (Z 441); no guardian tell board |
| Locked numbers | wake 1.5 s, speed 12, catch 2.5, overdrive 13.8, chase 20 s, give-up 40, safe 16, offsets 22/4 |
| Script hashes | GameConfig `3799ce48/6125`, GameServer `cd8a4646/132006` |

| Guardian | Zone | Nest (X, Z) | Accent | Old ring colour | Old parts |
| --- | ---: | --- | --- | --- | ---: |
| g1 Newsstand Golem | 1 Newsstand Alley | (-161.5, 358) | `#FF8A2B` | cyan | 10 |
| g2 Hallway Tyrant | 2 Bookstore Row | (-161.5, 158) | `#00D4FF` | amber | 10 |
| g3 Courier Cyclone | 3 Print House | (-161.5, -42) | `#C8F53A` | mint | 10 |
| g4 Midnight Regent | 4 Webtoon Studio | (-161.5, -242) | `#5B33D6` | crimson | 10 |
| g5 Tower Warden | 5 Archive Tower | (-161.5, -442) | `#14C7B0` | blue | 10 |
| g6 Shadow Gatekeeper | 6 Finale Spire | (-161.5, -642) | `#F0384B` | amber | 10 |

## 2. Defect and improvement table

| # | Kind | Area | Before | After | Status |
| ---: | --- | --- | --- | --- | --- |
| D1 | defect | all 6 nests | Nest ring/spike colours do not match the guardian accent (U12). | Ring and motif use the zone accent + zone edge/accent2 colours only; no plot palette. | fixed in tooling |
| D2 | defect | all 6 nests | Generic ring + merged spike; at 15 studs a phone player cannot tell which guardian lives there. | 4 stock-part guardian motif per nest (pages, locker, wheel, crescent + crown, tower + beacon, jagged wings) + accent ring. | fixed in tooling |
| D3 | defect | all 6 nests | 10 parts per nest (disc + 8 ring bars + 1 merged spike), 1.2-stud spike reads as an obstacle. | 9 flat non-colliding parts per nest (disc + 4 ring bars + 4 motif parts); 1 part per zone handed back (60 -> 54). | fixed in tooling |
| D4 | defect | all 6 nests | Nest sits between pedestal and gate; no tooling proof it does not block the walk path. | Same centre (`gateZ - 8`); every nest part Anchored, CanCollide false, CanQuery false, CanTouch false, <= 5.2 studs tall, inside the 8.6-stud pad. | fixed in tooling |
| D5 | defect | spawn | Spawn A/B undecided; guardian home == nest centre only implied by offsets. | Spawn A chosen: home == nest centre asserted for 6/6 zones, 0 extra parts, no GameServer edit; spawn B (12 safe-yard pads) behind `--spawn-b`, off by default. | fixed in tooling |
| D6 | improvement | audio | No nest idle or nest wake cue id list. | 2 cue id lists: idle reuses `hatch_Hum` `140154812867827`; wake reuses `guardian_growl` `115947976559526` + `guardian_alarm` `135109421614413`; 0 uploads needed. Optional dedicated idle listed, not uploaded. | listed |
| D7 | defect | safe room | No guardian summary board; only the gantry warning line with numbers. | Navy glass `GuardianSummaryBoard` at (-208, 22.54, 400, Back face): 1 part + SurfaceGui + 19 text labels; title 16 pt primary, rows 12 pt secondary; 0 of 19 below threshold at 11 studs. | fixed in tooling |
| D8 | improvement | budget | 1,972 ws / 2,865 total / 2,888 proxies (peak 2,892 of 3,000). | 1,967 ws / 2,860 total / 2,884 proxies (peak 2,888 of 3,000): 60 old nest parts out, 54 new nest parts + 1 board in. | projected and checked on a temp copy |

## 3. Plan (as built)

### 3.1 Nests: one per zone, 9 stock parts (max 12)

Each new nest replaces the 10 old parts at the same centre `(-161.5, gateZ - 8)` under
`Workspace.MapAdditions.Zones.ZoneDeco_pN`:

1. `GuardianNest_Disc` - 8.6 x 0.12 x 8.6 navy `#051428` pad, SmoothPlastic, transparency 0.10.
2. `GuardianNest_Ring_N/E/S/W` - 4 bars 8.9 x 0.14 x 0.55, zone **accent**, Neon, transparency 0.15.
3. `GuardianNest_Motif_1..4` - 4 stock `Part` blocks/cylinders, zone accent + zone edge + cream
   `#FFF4D6` / ice `#EAF6FF` highlight. Each guardian has a different 4-part silhouette:
   g1 twin paper pages, g2 steel locker slab, g3 monowheel ring, g4 crescent halo + crown,
   g5 stacked stone tower + beacon, g6 jagged crimson wings + blade.

All nest parts are `Part` only (0 meshes, 0 decals, 0 lights, 0 asset ids), anchored, non-colliding,
non-query, non-touch, no shadow, <= 5.2 studs above the zone floor and inside the pad footprint.
The guardian starts at the nest centre. The round ring colour is never wrong now because the bar
colour is read from the guardian accent in `spec_s3.json`.

Zone accents: g1 `#FF8A2B` / edge `#FFD24A`, g2 `#00D4FF` / `#1E90FF`, g3 `#C8F53A` / `#FF6A3D`,
g4 `#5B33D6` / `#8B66FF`, g5 `#14C7B0` / `#FFC94A`, g6 `#F0384B` / `#C8ECFF`.

### 3.2 Spawn A wiring (chosen) and spawn B behind a flag

- **Spawn A (default, chosen):** guardian home = pedestal + (22, 4) = nest centre for all six zones
  (asserted). 0 extra parts. `GameConfig` and `GameServer` are not edited, so wake, roar, chase,
  catch, overdrive and give-up are exactly as live.
- **Spawn B (`--spawn-b`, off by default):** adds 12 safe-yard parts (6 pads + 6 glow rims) at
  X -224 / -150, Z 393 / 401 / 409, clear of the board and the spawn frame. Never inside a zone.
  When enabled it adds 12 parts and 12 proxies (workspace 1,979, proxies 2,896, still under 3,000);
  roll back first to switch mode.

### 3.3 Nest audio (id lists only, 0 uploads)

| Cue | When | Id list (reuse) | Uploads |
| --- | --- | --- | ---: |
| `nest_idle` | guardian sleeping at the nest (looping, positional, low volume) | `rbxassetid://140154812867827` (`hatch_Hum`, seamless low energy hum loop, `audio/asset_ids_v45.json`) | 0 |
| `nest_wake` | pedestal pack take or buried card take wakes the guardian | `rbxassetid://115947976559526` (`guardian_growl`, 3.0 s, `audio/asset_ids_v2.json`) + `rbxassetid://135109421614413` (`guardian_alarm`, 1.93 s, `audio/asset_ids.json`) | 0 |

Optional dedicated idle cue `guardian_nest_idle` (4.0 s seamless low breath/hum loop, mono
44.1 kHz, RMS -20 dBFS, peak -6 dBFS, group 5809182) is listed as **would need 1 upload** and is
**not uploaded**; no id is written. Nothing plays yet: adding playback is wiring for the place owner.

### 3.4 Safe-room summary board

- One part `GuardianSummaryBoard` under `SectionsV78.SafeZone`: 15.4 x 13.4 x 0.4 studs at
  (-208, 22.54, 400), navy `#051428`, SmoothPlastic, transparency 0.08, Back face (+Z toward spawn).
- `GuardianSummaryGui` SurfaceGui, 770 x 670 px (50 px/stud), navy panel `#051428` with cyan border
  `#00D4FF`, blue top bar `#1E90FF`, 2 Frames + 19 TextLabels, 0 ImageLabels (no asset id).
- Rows: title `GUARDIAN TELLS` (primary), then for each guardian: name (bold ice), zone tag
  `ZONE N` (cyan) and one plain tell line, e.g. `Tell: orange paper wings.` (light blue).
- Phone legibility model (same constants as the pack and station passes): stand 11 studs, eye
  ground + 5.0, 390 pt phone, vertical FOV 70, cap 0.70 em, advance 0.70 em, line 1.05 em,
  primary 16 pt, secondary 12 pt, text margin 0.10 studs. **19 of 19 lines pass, 0 below**;
  weakest line `B.Tell_g6` 12.31 pt vs need 12.0 pt; title 16.56 pt vs 16.0 pt.
- Board covers: 6 names, 6 zones, 6 tells. It is 25 studs from the spawn, on the open plaza left of
  the direct spawn-to-gate path; the player walks up to read at 11 studs.

### 3.5 Change counts and budget

| Step | Changes | Workspace parts | Total parts | Draw-call proxies |
| --- | --- | ---: | ---: | ---: |
| Before (0.106.0) | - | 1,972 | 2,865 | 2,888 (peak baseline 2,892) |
| Step 1: nest rebuild | 60 removed, 54 added (6 x 10 -> 6 x 9) | 1,966 | 2,859 | 2,882 (-6) |
| Step 2: summary board | 1 part + 1 SurfaceGui + 2 Frames + 19 TextLabels | 1,967 | 2,860 | 2,884 (-4) |
| Step 3: spawn A + audio | 0 parts, 0 scripts, 0 uploads | 1,967 | 2,860 | 2,884 |
| **After (spawn A)** | **115 parts changed (60 out, 55 in) + 1 SurfaceGui** | **1,967 (-5)** | **2,860 (-5)** | **2,884 (-4, peak 2,888)** |
| After (spawn B, off by default) | +12 parts | 1,979 | 2,872 | 2,896 |

6 parts are handed back from the nests (one per zone, 10 -> 9) and the board uses 1 part + 1
SurfaceGui, so the proxy count stays below the current 2,892 peak (2,884 measured, peak 2,888).

---

## 4. Commands (run from the repo root; `lune` and `python3` + Pillow on PATH)

```sh
# 0. Read-only audit (writes devtools/qcguardianv81/s3/audit_s3.json)
lune run devtools/qcguardianv81/s3/audit_s3.luau
# 1. Build the spec (validates legibility 19/19 0 below)
python3 devtools/qcguardianv81/s3/build_s3_spec.py
# 2. Dry run: validates the 60 old nest anchors, prints 115 changes, writes nothing
lune run devtools/qcguardianv81/s3/apply_s3.luau
# 3. Apply (place owner chat only; writes Place1.rbxl + rollback_s3.json)
lune run devtools/qcguardianv81/s3/apply_s3.luau --apply
#    Optional spawn B (off by default): add --spawn-b
lune run devtools/qcguardianv81/s3/apply_s3.luau --apply --spawn-b
# 4. Re-extract and gate (place owner chat)
cd devtools && lune run extract_scripts.luau && ./verify.sh
# 5. Read-only check on the applied place
lune run devtools/qcguardianv81/s3/check_s3.luau --report devtools/qcguardianv81/s3/check_report_applied.txt
# 6. Renders (software renders only)
lune run devtools/qcguardianv81/s3/export_s3_scene.luau
python3 devtools/qcguardianv81/s3/render_s3.py
# 7. Tests (18) and gate
cd devtools && lune run tests/qcguardianv81_s3_tests.luau && ./verify.sh
# 8. Publish ONLY with OVERALL: PASS, the owner's explicit yes and the place-owner chat
```

Proof on a `/tmp` copy (what this pass ran):

```sh
cp Place1.rbxl /tmp/Place_s3.rbxl
lune run devtools/qcguardianv81/s3/apply_s3.luau --apply --place /tmp/Place_s3.rbxl --rollback-out devtools/qcguardianv81/s3/rollback_s3.json
lune run devtools/qcguardianv81/s3/check_s3.luau --place /tmp/Place_s3.rbxl --report devtools/qcguardianv81/s3/check_report_applied.txt
```

`check_s3.luau`: pending place **PASS 42/0**; applied copy **PASS 170/0**
(workspace 1,967, total 2,860, proxies 2,884, 54 new nest parts, board present, legibility 19/19
0 below, spawn A, uploads 0). `qcguardianv81_s3_tests.luau`: **18 of 18 pass**.

## 5. Rollback

- On a staging copy:
  `lune run devtools/qcguardianv81/s3/apply_s3.luau --rollback devtools/qcguardianv81/s3/rollback_s3.json --apply --place /tmp/Place_s3.rbxl`
  recreates the 60 old nest parts, removes the 54 new nest parts + board part (+ the 12 spawn B
  parts if enabled), clears the marker and restores workspace 1,972 / total 2,865 / proxies 2,888.
- On the live place: publisher runs the same command against `Place1.rbxl`, or restores
  `Place1.rbxl` from git and re-runs `lune run extract_scripts.luau` and `./verify.sh`.
- Rollback manifest: `devtools/qcguardianv81/s3/rollback_s3.json` (version `V81-QC-G3`, 60 part
  snapshots, 55 added part paths, script hashes). Rollback trigger: any nest part is inside the
  gate lane or collides, any spawn B pad is in a zone, the board drops below the phone threshold,
  proxies exceed 2,892 (spawn A) or the owner rejects a nest motif.

## 6. Renders (`promo/qcguardianv81/s3/`, software renders, not Roblox Studio)

Method: `lune run devtools/qcguardianv81/s3/export_s3_scene.luau` reads `Place1.rbxl` (read-only),
`spec_s3.json` and `audit_s3.json` into `scene_s3.json`; `python3 devtools/qcguardianv81/s3/render_s3.py`
draws every frame with Pillow. Every image carries **"SOFTWARE RENDER - not Roblox Studio"**. The
guardian is a box proxy with R15 proportions plus its silhouette; it is not a screenshot.

| Files | Content |
| --- | --- |
| `g1..g6_nest_8.png`, `g1..g6_nest_15.png` | Each new nest from 8 and 15 studs on a 390x844 phone (12 frames) |
| `g1_guardian_before.png`, `g1_guardian_after.png` | One before/after of the g1 guardian at its nest (15 studs) |
| `summary_board_11.png` | Summary board seen at 11 studs with the phone legibility sizes |
| `contact_sheet.png` | All 15 frames in one board |
| `reference_sheet.png`, `reference_sheet.md` | 7-block reference sheet: 4 views, silhouette, palette + sizes, do/don't, board |

## 7. What is not verified

- No Roblox Studio run and no phone run: Studio look, SurfaceGui text rendering, font metrics,
  WorldModel/Streaming behaviour and the nest read on a real iPhone are **not tested in Studio**.
- The legibility counts are a geometric model (same as the pack and station passes), not a device
  screenshot.
- The nest audio cues are id lists only; no playback code was added and no asset was uploaded.
- The applied state was proven on a `/tmp` copy, never on `Place1.rbxl` and never published.
- Spawn B is off and unverified in the place; its 12 pads are only checked on a temp copy.

## 8. Phone check list for Azm (after the place owner applies stage 3)

1. **Nest colour:** walk up to zone 1 nest (right of the pedestal, 8 studs before gate 1): the ring
   must be orange `#FF8A2B`, not cyan. Check the other five: cyan, lime, violet, teal, crimson.
2. **Nest read at 15 studs:** from 15 studs back on each zone floor, name the guardian from its
   motif alone: paper pages, locker, wheel, crescent, tower, wings.
3. **Nest at 8 studs:** ring and motif do not clip; no spike blocks the path from pedestal to gate;
   you can walk across the nest with no snag.
4. **Spawn A:** take a pedestal pack in zone 1: the guardian must wake at the nest centre, exactly
   as now (1.5 s config / 2.2 s wake clip, roar, chase at 12, catch 2.5, overdrive at 12 s = 13.8,
   give up at 20 s or 40 studs, no catch inside 16 studs of spawn).
5. **Summary board:** stand 11 studs in front of the board at (-208, 400) near spawn: read all six
   names, zones and tell lines; nothing clips the panel edge or overlaps.
6. **Board spacing:** the board does not block the spawn-to-gate path and does not overlap the
   spawn frame, benches or beacon.
7. **Audio (if the owner wire playback):** idle hum at the nest is quiet; wake plays the growl and
   alarm once; overdrive and give-up unchanged.
8. **Spawn B (only if enabled later):** the six safe-yard pads sit inside the safe yard, never in a
   zone; respawn is on a pad; proxies stay under 3,000.
