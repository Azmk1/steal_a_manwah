# Phone performance recheck — 0.67.0 (Roblox v60)

Owner brief: nobody has measured phone cost since 0.44.0 and a lot went in after that (zone
detail, landmarks, signs, props, VFX pack 2, 55 unit models, guardians, trails, summons,
daily, leaderboard, plot machines, two layout passes). The owner plays on an iPhone and a
phone that stutters loses him the game. This pass measures the live 0.65.0 build headlessly
from the real `Place1.rbxl`, writes the numbers next to the 0.44.0 numbers, adds a perf
budget gate with an over-budget negative test, and cuts only the hot spots the measurement
found.

Nothing in this pass changes gameplay numbers, prices, income, Speed, hatch or training
timing, the HUD look, R15 rigs, the zone identities or SLOW MODE. No paid item is added and
the experience is not made public.

## Method

- `devtools/perfv67/measure_v67.luau` reads `Place1.rbxl` and `devtools/extracted/`
  (read-only) and prints the phone cost numbers. `lune run perfv67/measure_v67.luau` is the
  human summary, `--json` is what the budget gate reads.
  - Run before the cuts: saved place sha256 `599fb70796971daf4fa6e89062aa3b2eb1719ebf2811f91b78abc41e443401d1`
    (live 0.65.0, the same place as 0.66.0). Run after the cuts: place sha256 is recorded in
    `docs/PHONE_LAYOUT.md` and the CHANGELOG.
  - Part counts: Workspace parts by class (Terrain is reported separately, not counted as a
    part), runtime parts from `ZoneDetailCatalog.Counts` (`repeatPropParts` 328, `oldZoneArtParts`
    222, `landmarkParts` 68) + base props (8 + 8 + 5) + prop swap net and 3 display helper rigs
    (+254, same formula as 0.44.0).
  - GPU load proxies: unique asset ids (mesh, image, sound) from place properties and scripts;
    part density on a 32-stud grid over Workspace parts, top 12 cells named by the nearest zone
    label in `MapAdditions.Zones` (zone names from `GuardianManifest`).
  - Per-frame work: `devtools/perf/LoopScanner.luau` over every extracted script. Unconditional
    RunService hooks count as per-frame loops; hooks that only run while a panel, effect or
    tutorial is active (`HudClient` ×2, `FirstHelpClient` ×1, `FeelController` ×2) are gated.
  - Traffic: `StateDelta.message` JSON size encoded with the real module, full state size from
    `RemoteFrequency.stateBytes(units, cards)` (typical 25 units / 12 cards, max 200 / 55, plus
    the fixed fields added after 0.44.0), attribute replication at 24 bytes per write (the
    0.44.0 audit figure), and the training attribute write rate parsed from the actual
    `TreadmillServer` source (`LOOP_HZ`, `ATTR_HZ`, `SetAttribute` calls in the training sync
    block). Attributes on a player object replicate to every client in the server, so at 8
    players a training player's attributes reach all 8 clients.
  - Limits: no Studio or phone profiler was available. Draw-call proxies, frame cost and
    traffic are estimates from instance counts and code paths. Not tested in Studio or on a
    device.

## Budget and measured baseline

| Category | Cap (0.67.0 gate) | 0.44.0 after | 0.65.0 before | 0.67.0 after |
| --- | ---: | ---: | ---: | ---: |
| Parts (saved Workspace + runtime 893) | 3,000 | 2,911 | 2,919 | **2,919** |
| Draw-call proxies (estimate, same formula as 0.44.0) | 3,000 | 2,935 | 2,949 | **2,949** |
| Per-frame loops (unconditional RunService hooks) | 5 | 7 | 7 | **5** |
| Per-player bytes/s (1 player, steady idle) | 128 | n/a | 44 | **44** |
| Per-player bytes/s (8 players, all training) | 4,096 | n/a | 69,164 | **3,884** |
| Treadmill training attribute writes/s (per training player) | 30 | n/a | 360 | **20** |
| ViewportFrames live per client (UNITS panel) | 6 | 6 | 6 | **6** |
| Particle emitters live at once (peak, no SLOW MODE) | 12 | n/a | 12 | **12** |

Saved Workspace parts rose +8 since 0.44.0 (2,018 -> 2,026) and GUI objects +6 (85 -> 91:
46 SurfaceGui, 24 BillboardGui, 12 image labels/buttons, one added sign and board after
0.44.0). Runtime parts are unchanged at 893. No new geometry is added by 0.67.0; the whole
change is on the server scripts.

`check_budget.mjs` fails when any row is over its cap. `tests/perf_budget_negative_test.mjs`
proves it: `perfv67/fixtures/over_budget.json` (all 8 metrics over) exits 1 with every
category named, `perfv67/fixtures/over_parts_only.json` exits 1 on `partsTotal` alone,
`clean.json` exits 0, and the live place exits 0. Before the cuts the live measurement failed
3 of 8 caps (`perFrameScripts` 7 > 5, `perPlayerBytesAt8Players` 69,164 > 4,096,
`trainingAttrWritesPerSecond` 360 > 30).

## Place, assets and rigs (0.65.0 place, unchanged in 0.67.0)

| Item | Count |
| --- | ---: |
| Total instances in the place | 70,913 |
| Total BaseParts (saved, all services) | 18,209 |
| Scripts in the place | 1,039 |
| Place file size | 4,774,668 bytes |
| Workspace parts | 2,026 (Terrain separate: 1) |
| Workspace visible parts (`Transparency < 1`) | 1,965 |
| Workspace shadow casters | 861 |
| Workspace MeshParts / Unions | 0 / 0 (all Workspace geometry is Parts; the 3,703 MeshParts and 2,099 Unions in the place are the ServerStorage rig models) |
| Workspace lights | 13 (6 zone + 6 buried card glows + 1 altar orb) |
| Workspace particle emitters (saved) | 0 (the 2 ambient emitters are created by `AmbientWind`) |
| SurfaceGui (Workspace) | 46 (all enabled) |
| BillboardGui (Workspace) | 24 (19 enabled) |
| ImageLabel/ImageButton (Workspace) | 12 |
| Unique asset ids (place + scripts) | 341 (place 252 = 106 mesh + 146 image; scripts add 89 sound/image/mesh ids) |
| Unit model templates (`UnitManifest`) | 55 cards -> 165 model ids (main, fallback, legacy R15) |
| Guardian / card pack templates (`GuardianManifest`) | 6 packs each (guardian main, legacy, fallback + pack model) |

Runtime parts by source: zone repeat props 328, old zone art 222, landmarks 68, base props 21,
prop swap + 3 display helper rigs 254 -> **893**.

## Part density per region (32-stud cells, Workspace)

Highest part density is the walking corridor through the zones, not a plot yard: the planter,
bin and crate repeat props sit along it. Top cells:

| Rank | Parts in the 32-stud cell | Cell centre (x, z) | Nearest zone label |
| --- | ---: | --- | --- |
| 1 | 46 | (-176, 688) | Newsstand Alley |
| 2 | 46 | (-80, 688) | Newsstand Alley |
| 3 | 45 | (-144, 688) | Newsstand Alley |
| 4 | 45 | (-48, 688) | Newsstand Alley |
| 5 | 43 | (-208, 720) | Newsstand Alley |
| 6 | 43 | (-112, 720) | Newsstand Alley |
| 7 | 43 | (-16, 720) | Newsstand Alley |
| 8 | 42 | (-144, 720) | Newsstand Alley |
| 9 | 42 | (-48, 720) | Newsstand Alley |
| 10 | 42 | (80, 688) | Newsstand Alley |
| 11 | 36 | (-176, -48) | Print House |
| 12 | 32 | (-176, 144) | Bookstore Row |

The busiest single cell holds 46 parts (1.6 % of Workspace parts). No cell holds a landmark,
a zone ring or a plot yard at that density.

## Client and server scripts on a frame or heartbeat

| Hook | File | State |
| --- | --- | --- |
| Heartbeat | `GameServer` (guardian chase + step summons) | unconditional, kept |
| Heartbeat | `HatchServer` (pull ring, drain, wobble, unit sync at 20 Hz) | unconditional, kept |
| Heartbeat | `MovementClient` | unconditional, kept |
| RenderStep | `MovementClient` (`MovementCamera`) | unconditional, kept |
| Heartbeat | `MovementVfx` (ground raycast already gated to 10 Hz) | unconditional, kept |
| Heartbeat ×2 | `HudClient` (FPS sampler until answered, UNITS preview spin) | gated |
| Heartbeat | `FirstHelpClient` (guide arrow) | gated |
| RenderStep ×2 | `FeelController` (disconnect when idle, shake unbind) | gated |
| Heartbeat | `TreadmillServer` | **removed in 0.67.0 -> 20 Hz timer** |
| Heartbeat | `GameServer` (helper bob + Helper ring) | **removed in 0.67.0 -> 20 Hz timer** |

Unconditional per-frame RunService hooks: 7 -> **5** (Heartbeat 9 -> 7, RenderStep 3 -> 3,
total RunService hooks 12 -> 10). Connections per player: the client binds 3 RunService
hooks (2 unconditional + 1 gated FeelController loop when an effect runs), plus one
`Heartbeat` per open UNITS panel (preview spin, disconnected on close) and the FPS sampler
while the hint is undecided. Timers (not per-frame): `AmbientWind` 10 Hz, `TreadmillClient`
30 Hz, `HatchClient` 30 Hz pose + 5 Hz bury scan, `AudioController` 4 Hz, `SlowModeClient`
2 s, HUD 1 Hz loop (off unless a HUD timer is shown), income tick 1 Hz, autosave 60 s,
leaderboard write poll 5 s (server writes at most every 30 s), board refresh 15 s, pack
secure save on secure, guardian/hatch 20 Hz.

## ViewportFrame count and cost

`UnitPreviewLogic.MAX_LIVE = 6`, `SLOW_LIVE_CAP = 0`. At most 6 live ViewportFrames exist per
client, only while the UNITS grid or the UNITS detail page is open (one pooled viewer per
wheel slot and the detail page, `UnitPreviewLogic.newPool/reconcile`); the pool is not
created before the panel opens and the frames are destroyed/emptied on close. Cost estimate
from the 0.44.0 model audit (average 25 MeshParts, 13,648 triangles per unit rig): 6 ×
13,648 = **81,888 extra triangles** plus 6 extra render passes, and 0 in SLOW MODE. No other
script creates a ViewportFrame.

## Particle emitters live at once

| State | Emitters | Notes |
| --- | ---: | --- |
| Saved place | 0 | 0 enabled |
| At rest (character spawned) | 2 | `AmbientWind` leaves + paper scraps, rate capped at 2 motes/s (`PerfLogic.MaxAmbientMoteRate`) |
| Peak, no SLOW MODE | 12 | 2 ambient + up to 5 active hatch motes (1 per plot, rate capped at 8/s, `MaxHatchMoteRate`) + 1 summon burst + up to 4 movement VFX (sprint, slide dust, slide sparks, wall streaks); `FeelController` bursts are short-lived and destroyed after the effect |
| SLOW MODE | 0 (ambient/movement/hatch motes off) | `SlowModeClient` disables world emitters and hides small decor; previews 0 |

## Data per player per second (1 player and simulated 8 players)

Steady state per player, measured/estimated from the script path:

| Stream | Size | Rate | Per player/s |
| --- | ---: | --- | ---: |
| Income tick delta (`StateDelta.message({coins, dailyEarn})`) | 44 B | 1 Hz | 44 |
| Full state (typical: 25 units, 12 cards) | 3,378 B | join, rebirth, structural change only | not steady |
| Full state (max: 200 units, 55 cards) | 20,802 B | join, rebirth, structural change only | not steady |
| Leaderboard payload | top rows, on panel open; board refresh 15 s | open only | not steady |
| Daily payload | once on open and once on claim | action only | 0 |
| Player attributes (idle) | only changed values replicate | change only | 0 |
| Treadmill training attributes | 24 B per attribute write | before 360/s, after 20/s | **before 8,640, after 480** |

| Scenario | Before (0.65.0) | After (0.67.0) |
| --- | ---: | ---: |
| 1 player idle: per-player bytes/s | 44 | 44 |
| 1 player training: per-player bytes/s (own attributes + delta) | 8,684 | **524** |
| 1 player training: server outbound bytes/s | 8,684 | **524** |
| 8 players idle: per-player bytes/s | 44 | 44 |
| 8 players all training: per-player bytes/s (7 other players' attributes + own + delta) | 69,164 | **3,884** |
| 8 players all training: server outbound bytes/s | 553,312 | **31,072** |

The 8-player cap is the same 4,096 B/s steady per-player cap that `RemoteFrequency` uses.
The cut: the training loop used to rewrite 6 attributes on every frame (TrainerUserId,
Training, TrainProgress, TrainRate, TreadmillProgress, TreadmillTraining). Now the static
fields are written once when training starts and cleared once by `clearTrainState`, the two
progress attributes sync at 10 Hz, and `TrainRate` refreshes only when Speed changes. The
client bar (`TreadmillClient`) reads the same attributes and still fills in `TrainSeconds` = 3.

## What was cut (each with a before/after number and a failing-first test)

### 1. TreadmillServer training loop: 60 Hz Heartbeat -> 20 Hz timer, 6 attributes/frame -> 2 at 10 Hz

- File: `ServerScriptService.TreadmillServer` (`devtools/perfv67/apply_perfv67.luau`).
- Loop tick 60 -> 20 Hz (`LOOP_HZ = 20`, `task.wait(LOOP_STEP)`), speed ring check and deck
  check still run on every tick (50 ms), training progress still fills in `TrainSeconds`.
- Attribute writes per training player: 6 × 60 = 360/s -> 2 × 10 = **20/s** (−94 %).
- Per-player bytes/s at 8 players all training: 69,164 -> **3,884** (−94 %); server outbound
  553,312 -> **31,072** B/s (−94 %).
- `TrainRate` is refreshed on a Speed gain; the Speed delta push is unchanged.
- Failing-first: `tests/perfv67_tests.luau` tests 1 and 2 fail on the 0.65.0 source (Heartbeat
  found, no sync block) and pass after apply.

### 2. GameServer helper bob: 60 Hz Heartbeat -> 20 Hz timer

- File: `ServerScriptService.GameServer` (`devtools/perfv67/apply_perfv67.luau`).
- Helper bob and turn run on a 20 Hz timer (`HELPER_HZ = 20`); the bob still uses
  `os.clock()` time (`math.sin(t * 2.2) * 0.45`), the real R15 helper still plays its idle
  clip, and the Helper ring check keeps its 10 Hz gate (`helperRingNextCheck = t + 0.1`).
- Unconditional per-frame hooks: 7 -> **5** (the two removed loops no longer run every frame).
- Failing-first: `tests/perfv67_tests.luau` test 3 fails on 0.65.0 (2 GameServer Heartbeats)
  and passes after apply; `tests/perf_tests.luau` pins 9/3/12 -> 7/3/10.

### 3. Budget gate and negative test (new)

- `devtools/perfv67/check_budget.mjs` + `perfv67/budget.json` + `perfv67/fixtures/`:
  named check `perf-budget` in `devtools/verify.sh` / `verify.mjs`. Fails when parts
  (> 3,000), draw-call proxies (> 3,000), per-frame loops (> 5), per-player bytes (> 128 B/s
  idle, > 4,096 B/s at 8 players all training) or the extra caps (viewport 6, emitters 12,
  training attribute writes 30/s) are exceeded.
- `devtools/tests/perf_budget_negative_test.mjs`: 4 tests (clean fixture passes, all-over
  fixture fails on all 8 metrics, parts-only fixture fails on `partsTotal` alone, live place
  passes).

## Not cut (measured and left alone)

- Parts, GUI, lights, emitters, ViewportFrames and unique assets: all inside the 0.44.0
  caps; no geometry change was needed and the look is untouched.
- Guardian chase Heartbeat and HatchServer Heartbeat: movement is gameplay-visible at 60 Hz.
- MovementVfx and MovementClient hooks: the ground raycast is already gated to 10 Hz and
  movement attributes are already written only on change; both stay.
- Gated HUD, FirstHelp and FeelController hooks: they only run while the panel, guide or
  effect is active and already disconnect when idle.

## Checks

- `lune run perfv67/measure_v67.luau` before and after (numbers above).
- `node perfv67/check_budget.mjs` -> `PERF BUDGET: PASS (8/8 within cap)`.
- `node tests/perf_budget_negative_test.mjs` -> 4 passed, 0 failed.
- `lune run tests/perfv67_tests.luau` -> 6 passed, 0 failed (failing-first: 0 passed, 6 failed
  on the 0.65.0 place).
- Full `devtools/verify.sh` -> `OVERALL: PASS`.

Not verified: no Studio or phone playtest; draw calls, frame time and traffic are estimates.
