# Performance Audit: Steal a Manhwa Pack (phone)

- Audit date: 2026-12-23
- Place: `Place1.rbxl`, version 28, 4,437,243 bytes (4.23 MB)
- Repo: `Azmk1/steal_a_manwah`, `main` at `1d0844e` (includes the version 28 prop kit and the rebuilt detail-fix models)
- Method: read-only. `devtools/inspect_place.py` for the place summary; Lune 0.11.2 scans of `Place1.rbxl` for base part flags, groups, sizes and positions; the exported active scripts in `devtools/extracted/` (166 scripts); `blender/r15_asset_ids.json`, `blender/guardians/asset_ids.json` and `ServerStorage.PropManifest` for rig and prop triangles and part counts; a JSON encode of a maxed save state for remote payload size; `hatch/README.md` and `devtools/vfx/asset_ids.json` for image sizes.
- Limits: no Roblox Studio or phone profiler was available. Frame time, `InsertService:LoadAsset` latency and network bytes are estimates from counts and code paths, marked "estimate" where used. The place file stores image asset IDs, not pixels, so legacy and VFX texture sizes could not be measured offline.
- Deliverables: this report; `devtools/perf/PartBudget.luau`, `RemoteFrequency.luau`, `LoopScanner.luau`, `ChurnCheck.luau`, `JoinBudget.luau`; `devtools/tests/perf_tests.luau` (18 tests, wired into `devtools/verify.mjs`). `Place1.rbxl`, `blender/`, `audio/`, `promo/`, gameplay numbers, art and GUI are not changed.

## 1. Measured baseline

### 1.1 Place totals

| Metric | Value | Source |
| --- | --- | --- |
| File size | 4,437,243 bytes (4.23 MB) | `inspect_place.py` |
| Instances (all descendants) | 70,844 | `inspect_place.py` |
| Scripts | 854 (539 Script, 109 LocalScript, 206 ModuleScript), 98,821 lines, 3,397,122 chars | `inspect_place.py` |
| Active scripts (outside `ServerStorage.LegacyTemplate`) | 166 (2 Script, 7 LocalScript, 157 ModuleScript) | `inspect_place.py`, Lune |
| Dormant scripts in `ServerStorage.LegacyTemplate` | 688 (537 Script, 102 LocalScript, 49 ModuleScript) | Lune class count |
| Base parts, whole place | 18,600 | `inspect_place.py` |
| Base parts, rendered in `Workspace` | 2,417 (2,411 Part + 1 SpawnLocation in `MapAdditions`, 5 Part in `Workspace.steal_an_egg`) | Lune |
| Base parts, dormant in `ServerStorage.LegacyTemplate` | 16,183 (10,084 Part, 3,703 MeshPart, 2,099 UnionOperation, 268 WedgePart, 16 Seat, 13 CornerWedgePart) | Lune |
| Active remotes | 8 RemoteEvents (7 in place + runtime `Dodge`), 10 RemoteFunctions | `inspect_place.py`, `MovementGuard.luau:12-19` |
| Dormant remotes in `LegacyTemplate` | 122 RemoteEvents + 2 RemoteFunctions (report shows 129 / 12 in total) | `inspect_place.py` |

`ServerStorage.LegacyTemplate` holds 67,426 of 70,844 instances (95.2%), 16,183 of 18,600 base parts (87.0%) and 688 of 854 scripts (80.6%). It never runs: no active script names it, and ServerStorage does not replicate to clients. The non-legacy ServerStorage has 11 Pack modules (6 buried cards + 5 prop models), 113 Unit modules (55 units + 55 legacy fallbacks + 3 display helpers), 12 Guardian modules and 4 manifests (`UnitManifest`, `GuardianManifest`, `PropManifest`, `Eclipse Animator Saves`).

### 1.2 Rendered scene (`Workspace`)

- Parts: 2,417. Shapes: 2,151 blocks, 184 balls, 82 cylinders. 0 MeshParts, 0 Unions, 0 Decals, 0 Textures, 0 scripts, 0 ParticleEmitters. Terrain is empty.
- Triangles, map: the 2,151 blocks are about 26k triangles (12 each), plus balls and cylinders; no mesh geometry in the saved map.
- Version 28 prop swap (`ServerScriptService.PropServer.luau`, called at `GameServer.luau:2018-2021` before `TreadmillServer.init`): replaces 5 plot treadmills (24 → 37 parts each), the rebirth altar (48 → 24), the upgrade board (8 → 17), the helper stand (13 → 37) and 6 lamp posts (5 → 16) + 2 manhwa stalls (4 → 37) in `MapAdditions.LaneProps`, and adds 3 display helper rigs (16 parts each) and one `HelperSign` BillboardGui. When all prop models load, `Workspace` grows from 2,417 to about 2,676 BaseParts (+259 net) and gains 64,172 prop triangles (5 × 6,728 treadmill, 6 × 1,404 lamp, 3 × 5,444 stall, 3,488 altar, 2,288 board; from `PropManifest`). Prop models are cached as a template after the first spawn and cloned for the other plots/spots (`PropServer.luau` `spawnProp`).
- Triangles, characters (exact, from the asset JSON):

| Rig group | Count | Triangles each | Total | BaseParts each |
| --- | --- | --- | --- | --- |
| R15 units | 55 | 11,936–17,084 (average 13,648) | 750,628 | 25–29 (16 body + 9–13 accessories) |
| R15 guardians | 6 | 13,048–17,112 (average 14,917) | 89,500 | 29 (16 body + 13 accessories) |
| Display helpers | 3 | not listed in `PropManifest` | — | 16 each (idle clip) |

- Live cap: 12 unit models per plot (`HatchMath.UnitModelCap = 12`) × 5 plots (`GameConfig.PlotCount = 5`) + 6 guardians = 66 rigs. Average case: 908,367 triangles and 1,674 BaseParts. Worst case (largest unit every time): 1,127,712 triangles and 1,914 BaseParts. That is before player avatars, hired helper rigs (16 parts each), prop models and VFX.

### 1.3 Part flags in `Workspace` (2,417 parts)

| Flag | Count | Notes |
| --- | --- | --- |
| `CastShadow = true` | 945 (39.1%) | 296 do not collide, 93 are Neon, 216 have volume < 1, 121 have a side < 0.2, 49 are fully transparent |
| `CanCollide = true` | 686 | |
| `CanQuery = true` | 410 | only 3 active scripts call `Workspace:Raycast` |
| `CanTouch = true` | 404 | 0 `.Touched` handlers in active scripts |
| Transparency ≥ 0.99 | 55 | 49 of them still cast shadows |

| Group | Parts | Shadow | Touch | Query | Collide |
| --- | --- | --- | --- | --- | --- |
| Zones | 1,090 | 247 | 209 | 209 | 263 |
| PlotYard | 570 | 340 | 45 | 45 | 255 |
| Yard | 480 | 227 | 90 | 90 | 102 |
| Gates | 96 | 30 | 24 | 24 | 24 |
| RebirthAltar | 48 | 28 | 0 | 6 | 9 |
| BaseFx | 40 | 0 | 0 | 0 | 0 |
| LaneProps | 38 | 38 | 16 | 16 | 16 |
| SkyClouds | 18 | 0 | 0 | 0 | 0 |
| HelperStand | 13 | 11 | 8 | 8 | 5 |
| BuriedCards | 12 | 12 | 0 | 0 | 0 |
| PackPedestals | 6 | 6 | 6 | 6 | 6 |
| SpawnLocation | 1 | 1 | 1 | 1 | 1 |

- Prop models add their own flags at runtime: `PropServer.setSolid` sets `CanCollide`, `CanTouch` and `CanQuery` to true on the named solid parts of every swapped prop (for example 5 treadmill part sets, 9 helper-stand parts, 8 stall parts, 2 lamp parts).
- Lights: 208 PointLights in the place, 7 in `Workspace` (6 buried card glows, `RebirthAltar.CrystalOrb`); 201 PointLights and 176 SurfaceLights are in `LegacyTemplate`.
- GUI in `Workspace`: 45 SurfaceGuis, 19 BillboardGuis, 9 ProximityPrompts, 5 ClickDetectors, 4 ScreenGuis active (`Hud`, `HatchGui`, `MovementGui`, `TreadmillGui`). `PropClient` adds a `BoardScreenGui` SurfaceGui (about 20 GUI objects) to the player's `PlayerGui` when `BoardScreen` arrives.
- Lighting: `Technology = ShadowMap`, `GlobalShadows = true`; Sky (6 faces, `StarCount = 1200`), Atmosphere, Bloom, SunRays, ColorCorrection; DepthOfField off.
- Streaming: `StreamingEnabled = true`, `StreamingMinRadius = 64`, `StreamingTargetRadius = 1024`; no `ModelStreamingMode` set on any model.

### 1.4 Textures and decals

- Active decals: 0. Active textures in `Workspace`: 0 (the 6 buried card faces are `SurfaceGui` + `ImageLabel`, one card-back image `70879242605548`, 512 × 720).
- Hatch kit images: 9 sprites (512 × 512, 512 × 720, 256 × 256) and 5 card backs (512 × 720) per `hatch/README.md`. Largest recorded active image: 720 px, under 1024.
- VFX: 10 image IDs (`devtools/vfx/asset_ids.json`, used in `MovementVfx.luau:33-42` and `AmbientWind.luau:16-17`). The source PNGs are not in the repo, so their pixel size is not measured; confirm each upload is ≤ 512 px.
- Dormant: `LegacyTemplate` has 667 Decals, 876 Textures and 200 unique image IDs; sizes cannot be read from the `.rbxl` (asset delivery needs auth) and do not matter once the folder is deleted.

### 1.5 RunService hooks (all active scripts)

`LoopScanner` finds 12 `RunService` hooks: 11 `Heartbeat` (7 client, 4 server) and 1 `BindToRenderStep`; 0 `Stepped`, 0 `RenderStepped`. On the client, 7 callbacks run from join: 6 `Heartbeat` + 1 render-step camera bind. One more `Heartbeat` runs only while the UNITS panel is open. The new version 28 scripts (`PropServer`, `PropClient`, `PropCatalog`) add no `RunService` hook; `PropClient` adds a 0.5 s × 60 polling task (stopped when `BoardScreen` is found) and a `StateChanged` handler. `perf_tests.luau` locks the hook counts and lines.

## 2. Phone will feel this (ranked)

### P1. The UNITS panel creates one live 3D viewport per unit (up to 200) and spins all of them every frame

- **Cost:** 200 cards (the save cap, `SaveLogic.PlotUnitCap = 200`) create 200 ViewportFrames, 200 WorldModels, 200 Cameras, cloned rigs of 25–29 MeshParts each (about 5,600 MeshParts) and their GUI labels on panel open. Each viewport draws that unit's model (13,648 triangles on average), so the panel renders about 2.7M extra triangles per frame through 200 render passes, and the spin loop calls `PivotTo` 200 times per frame. On a phone this is a long hitch on open, very low FPS while open, and a large memory spike. `unitTemplate(cardId)` also scans the whole `UnitPreviews` folder for every card (up to 200 × 55 = 11,000 iterations).
- **Where:** `StarterGui.Hud.HudClient.luau:1148-1215` (`buildUnitCard`), `:1288-1348` (`renderUnitsPanel`), `:1340-1351` (spin Heartbeat), `:1061-1070` (`unitTemplate`); server templates `ServerScriptService.HatchServer.luau:280-343`.
- **Measured:** code read; caps from `SaveLogic.PlotUnitCap` and `HatchMath.UnitModelCap`; triangles and part counts from `blender/r15_asset_ids.json`.
- **Fix:** Show flat 2D cards in the grid (card art image, rarity frame, stats) and one shared preview ViewportFrame for the selected unit; cache `cardId -> template` in a table; rotate only the selected model.

### P2. Server start and every plot assign do serial `InsertService:LoadAsset` calls

- **Cost:** 20 asset loads run before server scripts finish: 6 buried packs, 6 guardians, 5 prop models and 3 display helper rigs. Every player with saved units adds 1 `LoadAsset` per distinct owned card (up to 55, for previews), 1 per spawned unit model (up to 12) and 1 for a hired helper rig — 14 to 68 sequential web fetches on the server thread before `pushState` reaches the client. At an assumed 0.1–0.5 s per call that is 1.4–6.8 s minimum and 6.8–34 s for a 55-card save (see section 5). Each distinct card also leaves a cloned 25–29-part template in `ReplicatedStorage.UnitPreviews`, kept for the server lifetime and replicated to every client (up to 55 models, about 1,500 parts). Prop models are cached after the first spawn (`PropServer.luau` `spawnProp`), but unit rigs and helper rigs are not: every `Unit_*.spawn` and `spawnHelperModel` call runs `InsertService:LoadAsset` again (`Unit_*.luau:100`, `Guardian_*.luau:104`, `Pack_*.luau:67`).
- **Where:** `PropServer.luau` (init called at `GameServer.luau:2018-2021`; prop keys `treadmill`, `rebirth_altar`, `upgrade_board`, `lamp_post`, `manhwa_stall` + helpers `helper_intern`, `helper_editor`, `helper_producer` through `PropCatalog.luau:364-417`); `HatchServer.luau:395-402` (`spawnBuriedVisual`) and `Pack_*.luau:67`; `GameServer.luau:1283` (`setupGuardians`, called at `:2212`) and `Guardian_*.luau:104`; `GameServer.luau:1837-1848` (`buildHelperModel` → `propServer.spawnHelperModel`); `HatchServer.luau:1435-1469` (`onPlotAssigned`: `ensurePreview` over all units at `:1457`, `spawnUnitModel` at `:1466`), `:328-343` (`ensurePreview`), `:1229-1250` (`spawnUnitModel`), `:280-320` (`publishPreview`); `GameServer.luau:1552-1582` (`assignPlayerPlot`, `refreshHelper` at `:1570`), `:2061-2087` (`onPlayerAdded`).
- **Measured:** call graph from extracted scripts; `HatchMath.UnitModelCap = 12`; 55 cards in `CardData`; `PropManifest` keys; asset counts from `blender/*asset_ids.json`.
- **Fix:** Cache the built rig for each unit, guardian and helper model on the server (or bake the templates into ServerStorage) and `:Clone()` it; preload all templates with `task.spawn` at start; publish a preview only when the UNITS panel opens.

### P3. Full state table pushed every second and 4× per second while training

- **Cost:** A JSON encode of a maxed state (200 units, 55 cards, 7 upgrades, 3 helpers) is 20,802 bytes (units 17,893, cards 2,366, other 543). Roblox binary encoding is smaller; budget about 8–15 KB per push (estimate). The 1 Hz income tick sends that to every player with income (8–15 KB/s each); training sends it at 4 Hz (30–60 KB/s). On every push the client runs `HudClient.refresh()` plus `PropClient.applyBoard()` (new in version 28: `PropCatalog.boardText` and about 18 label text writes, `PropClient.luau:202-205`), and a signature check that can rebuild the open panel. After BuyUpgrade, BuyHelper, Rebirth, UpgradeTreadmill, SellUnit and SetUnitHidden the client calls `GetState:InvokeServer()` even though the server already pushed the new state; at join both `HudClient` and `PropClient` call `GetState`.
- **Where:** `ServerScriptService.GameServer.luau:2144-2160` (income tick, `pushState` at `:2155`, `audioCue("coin")` at `:2156`), `ServerScriptService.TreadmillServer.luau:294-298` (`pushState` every 0.25 s), `GameServer.luau:215` (`pushState`); client `HudClient.luau:2472-2475`, `:2458-2469`, `PropClient.luau:202-205`; extra `GetState` calls at `HudClient.luau:1123, 2281, 2311, 2342, 2372, 2513` and `PropClient.luau:219-224`.
- **Measured:** Python JSON encode of the maxed profile; call sites from extracted scripts; `RemoteFrequency.stateBytes(200, 55) = 20802` in `perf_tests.luau`.
- **Fix:** Send a scalar delta on ticks (`coins`, `speed`, income values; 80 bytes JSON) and keep the full state for structural changes; delete the extra `GetState` calls after actions that already push state.

### P4. Always-on client per-frame loops do work when the player is idle

| # | File:line | Hook | Work every frame | Fix |
| --- | --- | --- | --- | --- |
| 1 | `StarterPlayer.StarterPlayerScripts.MovementClient.luau:620` | `Heartbeat` | `stepCharacter`, then `refreshButtons()`; 5 `root:SetAttribute` writes at `:466-470` even when values do not change; on touch, repaints 3 buttons | Write attributes only on state change; repaint buttons only when state changes |
| 2 | `MovementClient.luau:625` | `BindToRenderStep("MovementCamera")` | Reads camera; multiplies CFrame roll and writes FOV | Move into `stepCharacter` while rolling, or stop the bind when camera roll and FOV are settled |
| 3 | `StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau:871` | `Heartbeat` → `onHeartbeat` (`:664`) | 5 attribute reads; one downward raycast at `:718` (`groundDistance`) on every grounded frame; up to 2 wall raycasts in the fallback (`:734`); part CFrames, emitter size/rate writes, trail, sprites, flash | Raycast only when airborne/landing or every 0.1 s; skip emitter/CFrame writes when nothing changed |
| 4 | `StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau:119` | `Heartbeat` → `onHeartbeat` (`:98`) | `area.CFrame = CFrame.lookAt(...)` every frame; 2 emitter `Enabled` and `Rate` writes every frame | Update at 10–15 Hz or when the player moves > 2 studs |
| 5 | `StarterPlayer.StarterPlayerScripts.TreadmillClient.luau:358` | `Heartbeat` | Loops every registered treadmill (5): 6 slat CFrames each on the real model (30), `ConsoleDisplay` Color + Transparency writes, speed lines on the plain fallback; `ownTreadmill()` and `standingOnOwn()` lookups every frame | Animate only the treadmill the player stands on/near, at 30 Hz; write strips only when the level changes |
| 6 | `StarterPlayer.StarterPlayerScripts.HatchClient.luau:798` | `Heartbeat` | Pull pose on Motor6D `C0`s while pulling; every 0.05 s `refreshStealUi()` loops 6 buried cards and writes 24 ring segment colors even with no change | Update ring colors only on value change; run the bury scan at 5 Hz |
| 7 | `ReplicatedStorage.AudioController.luau:635` | `Heartbeat` | Throttled to 0.2 s (5 Hz): `pcall` + `HumanoidRootPart` lookup + `setMusicState` | Use a 0.25 s timer or a zone-change signal |
| 8 | `StarterGui.Hud.HudClient.luau:1340` | `Heartbeat` (only while UNITS panel is open) | `PivotTo` for every unit card (up to 200) | See P1 |

**Cost:** 7 callbacks run from join on every phone (6 Heartbeat + 1 render-step bind) and 6 of them do work before the character even moves. Items 1 and 3 are the most expensive because they write replicated attributes and cast rays every frame. **Measured:** code read of each hook; `LoopScanner` confirms 12 RunService hooks in the place (11 Heartbeat, 1 BindToRenderStep; 7 client Heartbeat including the gated panel hook). **Fix:** Apply the per-row fixes; target at most 2 always-on per-frame client callbacks (movement state + one throttled VFX tick).

### P5. Server per-frame replication and polling

- **Cost:** A training player causes 6 attribute writes per frame (about 360/s, replicated to every client) plus a full `pushState` every 0.25 s. Every chasing or returning guardian and every hired helper sends a 60 Hz `PivotTo` of a whole rig (guardian: 29 BaseParts; helper: real 16-part rig or the old robot). Pulling sets 2 attributes at 20 Hz and wobbles a buried card CFrame every frame. `updateUnits` calls `pcall` once per actor per tick (up to 66 actors, about 1,980 pcalls/s). Each active hatch polls at 20 Hz for 30 s; the carrying-pack safe-zone loop polls at 10 Hz.
- **Where:** `TreadmillServer.luau:258-300` (attributes at `:288-293`), `GameServer.luau:1382-1445` (guardian move at `:1425`/`:1443` → `setGuardianCFrame` `:1000`), `GameServer.luau:1952-1971` (helper `PivotTo` at `:1968`), `HatchServer.luau:1519-1589` (`PullProgress` at `:1554-1555`, `:1566-1567`; card wobble at `:1581`; `updateUnits` at `:1589`), `HatchServer.luau:1126-1143` (30 Hz step + `pcall`), `HatchServer.luau:746-747` (hatch poll), `GameServer.luau:1468-1470` (10 Hz safe-zone loop).
- **Measured:** code read; hook line scan; `TreadmillServer.luau:258-300` and `TreadmillClient.luau:358-443` (the client reads treadmill attributes every frame).
- **Fix:** Set static attributes once; write training progress at 10 Hz (or set `TrainStartTime` and compute progress on the client); move guardians/helpers at 15–20 Hz; replace the hatch poll with one check at `startTime + 30`; step units at 10–15 Hz and keep `pcall` outside the per-actor path.

### P6. Runtime character and prop load (triangles and parts)

- **Cost:** With all 5 plots full, the server simulates and every client renders 60 R15 units + 6 guardians = 66 rigs: 1,674–1,914 BaseParts and 908,367 triangles on average, 1,127,712 triangles at worst (before player avatars, hired helpers, prop models and VFX). Each rig also carries a Humanoid, Animator and animation tracks, and every rig is server-simulated at 30 Hz. With `StreamingTargetRadius = 1024`, all 5 plots (289–340 studs from spawn) are always in range, so no rig is streamed out. Version 28 adds 3 display helper rigs (16 parts each, idle clip playing), 1 helper rig per hired helper in a plot, and 17 prop models (about +259 parts and 64,172 triangles in `Workspace`).
- **Where:** `HatchServer.luau:1435-1469` (up to 12 units per plot), `GameServer.luau:1283` (6 guardians), `PropServer.luau` (prop swap), `GameServer.luau:1837-1848` (hired helper rig); counts from `blender/r15_asset_ids.json`, `blender/guardians/asset_ids.json` and `ServerStorage.PropManifest.luau`.
- **Measured:** exact triangle and accessory counts in the asset JSON files; prop triangles in `PropManifest`; cap constants (`HatchMath.UnitModelCap = 12`, `GameConfig.PlotCount = 5`).
- **Fix:** Lower the live model cap per plot (for example 4–6) and show the rest as 2D cards, or replace distant plot units with a low-part stand-in and keep full rigs only near the local player; drop accessories above 9 on touch devices.

### P7. Streaming settings do not fit the map, and `TreadmillClient` misses streamed plots

- **Cost:** Spawn is at (-188, 16.6, 416). Plot pads are at z = 705, x = -200..-8, which is 289–340 studs from spawn — outside the 64-stud `StreamingMinRadius`, so the plots are not guaranteed to exist when `TreadmillClient` runs. Version 28 adds `plot.ChildAdded`/`ChildRemoved` hooks for the treadmill swap, but the startup loop still binds only the `Plot{i}` models it finds at that moment (`TreadmillClient.luau:251-268`) and there is no `plotYard.ChildAdded` retry: if a `Plot` model is not streamed in yet on a slow phone, its treadmill visuals and billboards never attach until the player rejoins. Separately, `StreamingTargetRadius = 1024` covers almost the whole 1,422-stud map (only the zone 6 buried card at 1,071 studs is outside), so at join the phone still streams everything while paying for pop-in; no model uses `ModelStreamingMode`.
- **Where:** `Workspace` streaming properties; `TreadmillClient.luau:154-268` (`registerTreadmill`, `bindPlot`, startup loop), `:23` (`WaitForChild("PlotYard")`); positions from the place scan (`MapAdditions.SpawnLocation (-188, 16.6, 416)`, `BuriedCard_p1 (-175.5, 16.9, 345)`).
- **Measured:** Lune position dump; code read.
- **Fix:** Bind a `plotYard.ChildAdded` handler (or `WaitForChild("Plot" .. i)`) for plots that arrive later; lower `StreamingTargetRadius` to 400–512 and keep `StreamingMinRadius` at 64–128.

### P8. Every hatch builds a billboard on every client and runs a per-frame loop for 33 seconds

- **Cost:** `createHatch` creates 27 instances per hatch on every client: 16 GUI parts, 6 Sounds and 5 ParticleEmitters. `runHatch` then runs `while true do ... task.wait()` on every client for the 30 s incubation plus 2.6 s burst, writing bar, halo, crack, ring, shake and sound properties every frame (tick and rattle every second). With 10 players hatching, each client carries up to 10 extra frame loops. The server also creates and destroys one anchor Part per hatch and polls it at 20 Hz.
- **Where:** `StarterPlayer.StarterPlayerScripts.HatchClient.luau:146-289` (`createHatch`), `:293-498` (`runHatch`; `while true` at `:372`, `task.wait()` at `:450`), `:506-510`; server `HatchServer.luau:735-761` (anchor + poll loop).
- **Measured:** `Instance.new`/`makeImage`/`makeSound`/`makeBurstEmitter` counts in `createHatch`; `ChurnCheck` in `perf_tests.luau`; `HatchMath.IncubateSeconds = 30`, `BurstKeepSeconds = 2.6`.
- **Fix:** Pool one billboard, 6 Sounds and 5 emitters per client and reuse them for the next hatch; drive all active hatches from one shared Heartbeat or tweens; replace the server poll with one completion check.

### P9. VFX instance churn and two afterimage systems at once

- **Cost:** One dodge on a Medium-quality phone creates 25 instances that are destroyed within about 0.6 s: 5 Neon `DodgeAfterimage` Parts from `MovementClient`, 4 billboard afterimages (Part + BillboardGui + ImageLabel each = 12), 2 rings (6) and 1 dust burst (Part + ParticleEmitter = 2). At the 1.2 s dodge cooldown that is at most 50 dodges/min, about 1,300 instances/min. The Neon Parts and the billboard afterimages show the same dodge twice. Every landing adds a dust Part + emitter (Debris removes it after 3 s); dust/air bursts are never pooled.
- **Where:** `MovementClient.luau:119-149` (`spawnAfterimage`: Part + Tween per call, called at `:373-376` every 0.045 s during a dodge); `MovementVfx.luau:252-287` (`dustBurst`), `:288-325` (`airBurst`), `:350-405` (`spawnRing`, `spawnAfterimage`, `updateSprites`), `:588-616` (`fireDash`).
- **Measured:** code read; `MovementVfxMath` Medium profile (4 afterimages); `MovementMath.AfterimageCount = 5`, `AfterimageInterval = 0.045`; `ChurnCheck` in `perf_tests.luau`.
- **Fix:** Keep persistent burst emitters and small pools of parts/billboards (8–12) that are reused; delete one of the two afterimage paths.

### P10. Map part flags waste shadow, touch and raycast work

- **Cost:** 945 of 2,417 Workspace parts cast shadows under ShadowMap global shadows, including 296 non-colliding decor parts, 93 Neon parts, 216 parts with volume < 1, 121 with a side < 0.2 and 49 fully transparent anchors (`PlateAnchor`, `SpeedLine1-6` ×5, `SpeedReqAnchor` ×6, `SafeZoneText`, `AltarSignAnchor`) that are invisible yet still shadow casters. `PlotYard` alone has 340 shadow casters of 570 parts; the 38 `LaneProps` parts all cast shadows. All 404 `CanTouch` flags are dead: no active script connects `.Touched`; `PropServer.setSolid` even turns `CanTouch` back on for the swapped prop parts. `CanQuery` is on for 410 parts, including decorative trim, while the only raycasts are wall-run/ground probes (`MovementClient.luau:284, 308`, `MovementVfx.luau:563, 577, 581`) and card placement (`HatchClient.luau:608`), so every probe tests decor it cannot hit.
- **Where:** `Workspace.MapAdditions` (Zones, PlotYard, Yard, Gates, RebirthAltar, HelperStand, BuriedCards, PackPedestals, LaneProps); `PropServer.luau` `setSolid`; numbers from the Lune flag scan.
- **Measured:** Lune scan of all Workspace BaseParts (flags, size, Transparency, Material, group); grep for `.Touched` and `:Raycast(` in `devtools/extracted/`.
- **Fix:** Set `CastShadow = false` on Neon, transparent, tiny (side < 0.2) and non-colliding decor; set `CanTouch = false` everywhere in `Workspace` (also in `setSolid`); keep `CanQuery = true` only on floors, gates, canyon panels, prop walk surfaces and obstacles.

### P11. Leftover `Workspace.steal_an_egg` baseplates are hidden but fully flagged

- **Cost:** 5 large `SmoothPlastic` Parts named `Baseplate` in `Workspace.steal_an_egg`, all with `CanCollide`, `CanTouch`, `CanQuery`, `CastShadow` on. The 318 × 16 × 1,422 slab at (-183.5, 8, -124.5) has its top at y = 16.0, which is 0.1–0.2 studs below `Lane_p*` (top 16.2) and `YardFloor` (top 16.1); its 452,196-stud² top face is never seen or stood on, yet it is a shadow caster and raycast target. The four 78 × 32/3 × 1,212 strips sit 2.5 studs behind the colliding `CanyonPanelL/R` (x = -265/-102, top y = 40.2) and outside the corridor; only the rim above y = 40.2 is visible. `CanTouch`/`CanQuery` on all 5 do nothing.
- **Where:** `Workspace.steal_an_egg` (5 Parts); positions and sizes from the Lune workspace scan; `MapAdditions.Zones.ZoneDeco_p*/Lane_p*` and `Yard.Floor.YardFloor` cover the corridor.
- **Measured:** Lune dump of positions, sizes, covering floors and flags.
- **Fix:** Delete the 318 × 16 × 1,422 slab (or keep one fallback floor with `CanTouch = false`, `CanQuery = false`, `CastShadow = false`); keep the four rim strips only if the rim above the panels is visible, with `CanTouch = false`, `CanQuery = false`, `CanCollide = false`, `CastShadow = false`.

## 3. Cheap polish

### C1. Delete `ServerStorage.LegacyTemplate`

Not a phone FPS cost (ServerStorage does not replicate), but it is 95.2% of all instances (67,426), 16,183 base parts (10,084 Part, 3,703 MeshPart, 2,099 UnionOperation, 268 WedgePart, 16 Seat, 13 CornerWedgePart), 688 dead scripts, 2,077 ParticleEmitters, 201 PointLights, 176 SurfaceLights, 667 Decals, 876 Textures (200 image IDs), 122 RemoteEvents, 2 RemoteFunctions and 25 ScreenGuis. It bloats the 4.23 MB place, server memory and server start deserialization; no active script references it. **Fix:** delete the folder (keep it in git history if needed). This removes every dormant union, mesh part, decal and texture in one step.

### C2. Preload 3 sounds at join, not 16

`AudioController.luau:80-99` (called at `:657`) spawns 16 tasks that create 16 probe Sounds and call `ContentProvider:PreloadAsync` at join, including 13 one-shots that may not play for minutes, while the map and character are loading. **Fix:** preload `base_loop`, `ui_click` and `ui_open` at join; preload each cue on first use.

### C3. Pool positional world sounds

`AudioController.luau:360-410` (`playWorldAt`) creates a Part and a Sound, connects `Ended` and destroys both (or waits 8 s at `:404`) for every positional cue. **Fix:** reuse 3 Part + Sound pairs from a pool.

### C4. HUD and board micro-costs

- The 1 Hz timer writes two TextLabels every second even when the text is unchanged (`HudClient.luau:2522-2530`). **Fix:** cache the last string.
- `HudClient.luau:396-405` connects `ViewportSize` on every new `CurrentCamera` without disconnecting the old camera's connection (old camera is usually destroyed, so it is small). **Fix:** keep one connection and reconnect on change.
- `HudClient.luau:2509-2513` and `PropClient.luau:196-200` run their `DescendantAdded` handlers for every streamed part, unit part, VFX part and hatch anchor. **Fix:** keep it, or move prompt/screen hookup to `CollectionService`.
- `renderUnitsPanel` (`HudClient.luau:1288-1348`) rebuilds every card on any signature change while the panel is open (`:2458-2462`), again in `unitActionFlow` (`:1123-1140`), and again on `UnitPreviews.ChildAdded` (`:1359-1363`) — up to three rebuilds for one hide/sell. **Fix:** update the one changed card, and debounce rebuilds.
- `showResults` (`HudClient.luau:2034-2160`) destroys and recreates every result tile on each pack open. **Fix:** pool 7 result tiles.
- `PropClient.luau:202-205` rebuilds the whole board text (string formatting + about 18 label writes) on every `StateChanged` push, including each 1 Hz income tick and 4 Hz training tick. **Fix:** skip the board update unless an upgrade level, cost or rebirth value changed.

### C5. Server polling loops

- Safe zone loop: `task.wait(0.1)` over all players at 10 Hz (`GameServer.luau:1468-1480`). **Fix:** 0.25 s or check on zone/plot change.
- Hatch timer: `task.wait(0.05)` per active hatch for 30 s (`HatchServer.luau:746-747`). **Fix:** one completion check per hatch (see P5).
- `updateUnits`: `pcall(stepActor, ...)` per actor at 30 Hz (`HatchServer.luau:1126-1143`). **Fix:** 10–15 Hz for distant actors; remove `pcall` from the hot path.

### C6. `TreadmillClient` builds a billboard for every treadmill at join and rebuilds it on the prop swap

`TreadmillClient.luau:40-146` (14 `Instance.new` per billboard) runs for each registered treadmill (up to 5 → 70 GUI instances) and `registerTreadmill` (`:154-232`) destroys and recreates the billboard whenever the `Treadmill` model is replaced; at server start `PropServer` swaps all 5 treadmills, so a client that bound the plain treadmill first pays for two billboards for the same plot. **Fix:** keep one billboard per plot model and reuse it, create it only for the local plot (or one shared billboard that follows the nearest treadmill), and update at 10 Hz.

### C7. VFX quality on touch phones

`MovementVfx` already has automatic quality drop (`maybeDowngradeQuality`, `MovementVfx.luau:644`). `MovementVfx.luau:69-77` and `AmbientWind.luau:28-35` give Medium to every touch-only phone (`FORCE_LOW_END_PHONE = false`). **Fix:** start touch-only phones on Low, and let the automatic upgrade/downgrade adjust.

## 4. Checked and clean

- **Plot owner leaves:** `HatchServer.luau:1482-1500` cancels hatches, clears pulls/actors and calls `clearUnits` (`:919`), which destroys unit models, carried billboards and disconnects `carriedConns`. `GameServer.luau:2094-2116` clears helpers (`clearHelper` at `:1824` called at `:2115`), `TreadmillServer.luau` clears the session and train attributes (`onPlayerRemoving` at `:332`), `MovementGuard.luau:63-64` clears `lastAccepted`, and `playerData`/`saveSessions` are dropped. No unit, helper or prop model leak was found.
- **Prop templates:** `PropServer.spawnProp` keeps one template clone per prop key (`templates[key]`) instead of re-fetching per plot; prop models are destroyed and replaced once at server start, not per player.
- **Hatch client:** `activeHatches[anchor]` is cleared on both exit paths (`HatchClient.luau:496-497` and the cancel path), the billboard is destroyed, and the anchor (with its Sounds and emitters) is destroyed by the server (`HatchServer.luau:761`).
- **MovementVfx:** `sprites` entries are removed and their parts destroyed in `updateSprites` (`:385-405`); `fxFolder` is client-only.
- **Audio:** positional entries are removed on `Ended` and on the 8 s fallback (`AudioController.luau:399-410`); preload probes are destroyed after each preload.
- **HUD:** `unitSpinners` is cleared by `clearUnitSpinners` (`:1054-1058`); `unitSpinConn` is disconnected in `clearContent` (`:861-864`) and guarded against duplicate connection (`:1339`). `PropClient`'s bind loop stops once `BoardScreen` is bound or after 60 tries.
- **Remotes:** 18 runtime remotes (8 RemoteEvents, 10 RemoteFunctions). Client calls are event-driven: `StealCard` on hold start/stop, `TrainTreadmill` on hold start/stop, `PlaceCard` on tap, `Dodge` on dodge (server rate-limits it). `Guardian` alarm cues are the only `FireAllClients` broadcasts (`GameServer.luau:1248, 1264`). Version 28 adds no remote.
- No `.Touched` handlers, no scripts or VFX parts in `Workspace`, no MeshParts, Unions, Decals or Textures in `Workspace`, empty Terrain.

## 5. Join time and first minute

### 5.1 What loads at server start and at player join

Server start:
1. `GameServer` requires 13 modules (including `PropCatalog`, `PropServer`, `PropManifest` via PropServer); `HatchServer.init` requires `UnitManifest`, `GuardianManifest` and 6 pack modules, then spawns 6 buried pack models (`HatchServer.luau:395-402`) — 6 `InsertService:LoadAsset` calls (`Pack_*.luau:67`).
2. `setupPedestals` (`GameServer.luau:680`, called at `:2211`) builds 6 pedestals (slab, crystals, ring, mask, plate, 2 SurfaceGuis with frames/leaves/text, light, prompt — 40+ instances each).
3. `setupGuardians` (`:1283`, called at `:2212`) requires 6 guardian modules and spawns 6 rigs — 6 more `InsertService:LoadAsset` calls (`Guardian_*.luau:104`), each 29 BaseParts + Humanoid + Animator.
4. `PropServer.init` (`:2018-2021`) calls `spawnProp` for 5 prop keys (treadmill, rebirth_altar, upgrade_board, lamp_post, manhwa_stall) — 5 `InsertService:LoadAsset` calls (`PropCatalog.luau:403-417`, `Pack_*.luau:67`) — and 3 display helper rigs (`helper_intern`, `helper_editor`, `helper_producer`) — 3 more `InsertService:LoadAsset` calls (`Unit_*.luau:100`). It clones prop templates for 5 treadmills, 6 lamp posts, 2 lane stalls and 3 stalls (helper stand + lane), builds 3 helper rigs and adds the `HelperSign` BillboardGui.
5. `LegacyTemplate` (67,426 instances) is deserialized into server memory.
6. The income loop, autosave loop, safe-zone loop and 4 server Heartbeats start.

Player join:
1. The engine clones 4 StarterGuis: `Hud`, `HatchGui` (68 descendants), `MovementGui` (24), `TreadmillGui` (10). `HudClient` (in StarterGui) and 6 `StarterPlayerScripts` LocalScripts start (`MovementClient`, `HatchClient`, `TreadmillClient`, `MovementVfx`, `AmbientWind`, `PropClient`); they require 11 modules (`CardData`, `GameConfig`, `PackRoller`, `GameLogic`, `GuiTheme`, `MovementMath`, `AudioLogic`, `AudioController`, `HatchMath`, `MovementVfxMath`, `PropCatalog`).
2. `AudioController` creates 3 SoundGroups, starts `base_loop` and spawns 16 preload tasks (see C2).
3. `TreadmillClient` waits for `PlotYard`, scans plots once, builds up to 5 billboards (70 GUI instances), connects `plot.ChildAdded`/`ChildRemoved` and starts its Heartbeat.
4. `HudClient` builds the HUD (52 `Instance.new` call sites in the file), scans `workspace:GetDescendants()` for prompts (`:2500-2504`), calls `GetState:InvokeServer()` (`:2513`), starts the 1 Hz timer and connects 5 signals.
5. `PropClient` connects `mapAdditions.DescendantAdded` and `StateChanged`, calls `GetState:InvokeServer()` (`PropClient.luau:219-224`), runs a 0.5 s bind retry loop up to 60 times (`:208-216`), and builds `BoardScreenGui` (about 20 GUI objects) once `BoardScreen` streams in.
6. `HatchClient` waits for the `MapAdditions` folders, starts the hatch visual hook and its Heartbeat. `MovementVfx` and `AmbientWind` create their local parts/emitters and start their Heartbeats.
7. Server: DataStore `UpdateAsync` load (`GameServer.luau:330-396`, up to 3 attempts), `assignPlayerPlot` (`:1552-1582`) → `refreshHelper` (`:1570`: 1 `LoadAsset` for a hired helper rig) → `hatchServer.onPlotAssigned` (`HatchServer.luau:1435-1469`: 1 `LoadAsset` per distinct owned card for previews + 1 per spawned unit model, up to 12) → `treadmillServer.onPlotAssigned` → `pushState` (`:1578`) → a non-critical DataStore save for the plot (`:1579-1581`). `task.delay(1)` pushes state again (`:2084-2086`).

### 5.2 Estimate for a mid-range phone

Assumption: one `InsertService:LoadAsset` call takes 0.1–0.5 s on a server (planning range; measure it in Studio). Engine boot and Roblox's own loading are excluded from the stage table.

| Stage | New player | Returning, 10–25 distinct cards | Late game, 55 cards |
| --- | --- | --- | --- |
| Client start, HUD, board bind, 5 billboards, 16 audio preloads (estimate) | 1.0–2.5 s | 1.0–2.5 s | 1.0–2.5 s |
| DataStore load + plot assign overhead | 0.5–1.5 s (up to +3 s on retry) | 0.5–1.5 s | 0.5–1.5 s |
| Hired helper rig `LoadAsset` (1, players with a helper) | 0 | 0.1–0.5 s | 0.1–0.5 s |
| Preview `LoadAsset` (N distinct cards) | 0 | 1.0–12.5 s | 5.5–27.5 s |
| Unit model `LoadAsset` (min(N, 12)) | 0 | 1.0–5.0 s (10 cards) to 1.2–6.0 s (12) | 1.2–6.0 s |
| Engine, character, initial streaming (not measured here) | 2–4 s | 2–4 s | 2–4 s |
| **Total to playable** | **about 4–8 s** | **about 8–25 s** | **about 13–40 s** |

- Server start adds about 2–10 s (20 serial `LoadAsset` calls) before the first player's plot assign can run at full speed; a player who joins immediately after server boot waits behind this.
- The join stall for a returning player happens on the server thread inside `onPlotAssigned` before `pushState`, so the HUD stays without plot/unit data until it finishes.
- The LoadAsset range is the largest unknown. At 50 ms per call the returning-player stall falls to about 1–3 s; at 1 s per call it can pass 30 s.
- If unit, guardian and helper templates are cached and cloned instead of fetched (P2), a returning player drops to the client + DataStore + engine path, about 4–8 s.

### 5.3 Changes that cut join time the most

1. **Cache unit templates (P2):** build each unit rig once per server, or bake the models into ServerStorage, and `:Clone()`; removes 13–67 `LoadAsset` calls from plot assign and 11 of the 20 server-start fetches (guardians, prop templates, helpers).
2. **Do not publish previews at join (P1/P2):** publish one template only when the UNITS panel opens; removes up to 55 rig clones and their replication from join.
3. **Load the 20 server-start models in parallel or from baked models (P2):** removes the serial fetch queue from server start.
4. **Lazy audio preload (C2) and on-demand treadmill billboards (C6/P7):** removes 13 preloads, 70 GUI instances and a billboard rebuild from the join frame.
5. **Lower `StreamingTargetRadius` to 400–512 (P7):** the phone stops pulling the whole map at join.
6. **Delta state on ticks (P3):** first-minute traffic drops from 8–15 KB/s (30–60 KB/s while training) to under 0.5 KB/s.

### 5.4 First minute

- Every second: full `StateChanged` (8–15 KB late-game) + `coin` cue for each player with income; `HudClient.refresh()` and `PropClient.applyBoard()` (board text rebuild) on the client, and a panel rebuild when the panel signature changes.
- While training: full state at 4 Hz, 6 attribute writes per frame, treadmill client about 40–90 property writes per frame.
- First hatch: 27 instances and 6 Sounds on every client, plus a 33 s per-frame loop per hatch.
- UNITS panel: up to 200 live viewport cards (P1).
- Movement: 6 always-on client Heartbeats + 1 render-step bind + dodge VFX churn (P4, P9).
- As plots fill: up to 66 server-simulated R15 rigs (908k–1.13M triangles), 3 display helpers and hired helper rigs, 17 prop models (64k triangles), plus the 2,676-part Workspace (P6).

## 6. Re-run the checks

```
cd devtools
./verify.sh            # full gate: fresh-export, inspect, r15, spec-match, tests, self-test, selene, types, format
```

`verify.sh` runs the full gate: fresh-export (re-extracts `Place1.rbxl` and compares with `extracted/`), `inspect_place.py`, the R15 rig check, the spec-match check, all Lune test files, the gate negative test, Selene, the luau-lsp type check and the stylua check. In the audit environment the Lune tests, place inspection, R15, spec-match, Selene and gate self-test checks passed: 305 Lune tests (287 existing + the 18 new `perf_tests.luau` tests), 0 failed. The remaining gate checks (`fresh`, `types`, `format`) need rojo, luau-lsp and stylua, which were not installed in the audit sandbox. The helper budgets and measured fixtures live in `devtools/perf/*.luau` and `devtools/tests/perf_tests.luau`.
