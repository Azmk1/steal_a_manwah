# Performance guard pass — 0.44.0 (Roblox v44)

Owner brief: the game must hold a steady frame rate on a weak phone, and when it does not,
the player sees why and can fix it in one tap. This pass measures the place, cuts the hot
spots left by the 0.40.0 to 0.43.0 passes, and adds an FPS meter, an auto SLOW MODE hint,
a startup guard and a reference-id check.

Nothing in this pass changes economy numbers, timings, the layout, gate positions, the HUD
look, unit or guardian models, the six zone identities, R15 rigs or animation ids. No paid
item is added and the experience is not made public. SLOW MODE stays a low-graphics toggle
and never changes walk speed.

## Method

- `devtools/perfv44/measure_place.luau` reads `Place1.rbxl` (read-only) and prints the counts
  per category (saved parts, lights, emitters, images, GUIs) and the zone detail / zone art
  folders. Run it before and after with `lune run perfv44/measure_place.luau`.
- Runtime part counts come from the saved catalogs: `ZoneDetailCatalog.Counts`
  (`oldZoneArtParts` 37 × 6, `repeatPropParts` 44 + 52 + 48 + 68 + 52 + 64, `landmarkParts`
  12 + 12 + 11 + 15 + 9 + 9), base props 8 + 8 + 5 (`zoneprops/asset_ids.json`), and the
  runtime prop swap + 3 display helper rigs (+254 net, `docs/PERFORMANCE_AUDIT.md` and
  `ServerStorage.PropManifest`).
- Per-frame work is counted with `devtools/perf/LoopScanner.luau` over the active scripts in
  `devtools/extracted/`. Unconditional hooks are the per-frame scripts; hooks gated by a
  panel, an active effect or an open tutorial are listed separately.
- Textures are unique image asset ids: the saved place images plus the image ids in
  `HatchClient`, `MovementVfx`, `AmbientWind` and `FeelLogic` (the 6 hatch sound ids are not
  images).
- Limits: no Roblox Studio or phone profiler was available. Draw calls and frame time are
  estimates from instance counts and code paths. Not tested in Studio.

## Budget and measured baseline (before this pass)

| Category | Budget (0.44.0) | Before (0.43.0) | Gap | After (0.44.0) |
| --- | ---: | ---: | ---: | ---: |
| Parts (rendered Workspace parts) | 2,950 | 3,045 (saved 2,152 + runtime 893) | +95 over | **2,911** (saved 2,018 + runtime 893) |
| Draw calls (estimate) | 2,950 | 3,069 (visible 2,091 + runtime 893 + 85 GUI) | +119 over | **2,935** (visible 1,957 + 893 + 85) |
| Textures (unique image ids) | 30 | 30 | 0 | **30** |
| Lights (Workspace) | 13 | 13 (6 zone + 6 buried card glows + 1 altar orb) | 0 | **13** (max 1 per zone) |
| Particle emitters (active at rest) | 2 | 2 (ambient leaves + paper scraps) | 0 | **2** (plus capped per-hatch motes) |
| Scripts with per-frame work (unconditional) | 7 | 11 (7 client + 4 server) | +4 over | **7** (3 client + 4 server) |

Notes on the numbers:

- Draw calls are an estimate: visible saved BaseParts (`Transparency < 1`) + runtime parts +
  saved SurfaceGui/BillboardGui/ImageLabel objects (45 + 19 + 12 = 76) + 9 runtime art panels
  (6 zone signs, 2 notice boards, 1 helper sign). Roblox may batch some of these.
- Active emitters at rest: 0 in the saved place + 2 from `AmbientWind` (leaves, paper scraps)
  when the character exists. `MovementVfx` emitters stay disabled until an effect runs;
  `FeelController` creates and destroys its VFX per event; each hatch has 5 emitters while
  active and its motes rate is now capped.
- Unconditional per-frame hooks before: client `MovementClient` (Heartbeat + camera bind),
  `MovementVfx`, `AmbientWind`, `TreadmillClient`, `HatchClient`, `AudioController`, and
  `HudClient` (spin gated by the panel); server `GameServer` ×2, `HatchServer`,
  `TreadmillServer`. Gated hooks that remain: `HudClient` unit spin (panel open only),
  `HudClient` FPS sampler (meter on or hint undecided only), `FirstHelpClient` arrow (guide
  open only), `FeelController` render loop (active effect only) and camera shake (shake only).

## What was cut

### 1. Zone ring segments merged (134 parts)

Each zone's decorative ring was made of many small Neon segments. They now use half as many
parts: the kept segment doubles its tangent length so the ring keeps its radius, height,
colour, material and arc coverage.

| Zone | Ring groups merged | Parts before | Parts after | Cut |
| --- | --- | ---: | ---: | ---: |
| p1 Newsstand Alley | pedestal dais 16→8, guardian nest 16→8 | 114 | 98 | 16 |
| p2 Bookstore Row | pedestal dais 16→8, guardian nest 16→8 | 105 | 89 | 16 |
| p3 Print House | pedestal 16→8, guardian nest 16→8, 4 lamp rings 10→5 | 139 | 103 | 36 |
| p4 Webtoon Studio | pedestal dais 16→8, guardian nest 16→8 | 114 | 98 | 16 |
| p5 Archive Tower | pedestal 16→8, guardian nest 16→8, halo 36→18 | 158 | 124 | 34 |
| p6 Finale Spire | pedestal dais 16→8, guardian nest 16→8 | 112 | 96 | 16 |
| **Total** | 19 ring groups | 742 | **608** | **134** |

Saved Workspace parts drop from 2,152 to 2,018 (−6.2%). No other Workspace part moved or
changed size (checked by the apply script). Zone part totals (zone budget 280):
p1 203, p2 203, p3 211, p4 228, p5 234, p6 217.

### 2. Per-zone light and mote caps

- `PerfLogic.MaxZoneLights = 1`: `ZoneArtServer` counts lights per zone folder and removes
  any extra light from loaded zone art models. The saved place has exactly 1 zone light per
  zone (6 total), plus 6 buried card glows and 1 altar orb outside the zones.
- `PerfLogic.MaxZoneMotes = 24`, `MaxMotesPerZoneModels = 4`, `MaxHatchMoteRate = 8`,
  `MaxAmbientMoteRate = 2`: loaded zone models keep at most 4 emitters per zone and their
  rate is clamped; hatch motes rate drops from 10 to 8/s (burst 16/s → capped 24/s) and the
  ambient breeze rate is capped at 2 motes/s together (was about 3.6/s on a high profile).

### 3. Per-frame connections replaced with throttled timers (4 removed)

| Script | Before | After |
| --- | --- | --- |
| `ReplicatedStorage.AudioController` | `Heartbeat` every frame, throttled to 5 Hz inside | 4 Hz `task.wait(0.25)` timer |
| `StarterPlayerScripts.MovementVfx.AmbientWind` | `Heartbeat` every frame, throttled to 10 Hz inside | 10 Hz `task.wait(0.1)` timer |
| `StarterPlayerScripts.TreadmillClient` | `Heartbeat` every frame, visual step 30 Hz inside | 30 Hz `task.wait(dt)` timer |
| `StarterPlayerScripts.HatchClient` | `Heartbeat` every frame (pull pose + 20 Hz prompt refresh) | 30 Hz `task.wait(dt)` timer |

Functionality is unchanged: same update rates, same input, same remote calls, same look.

### 4. Trimmed what the feel and slow-mode passes left running

- `FeelController`: the camera `ViewportSize` connection was re-created on every
  `CurrentCamera` change without disconnecting the old one; now one connection is kept and
  the old one is disconnected. The empty `FeelVfx` folder is destroyed after its last VFX
  host is removed instead of staying in `Workspace`.
- `SlowModeClient`: the SLOW MODE maintenance loop ran every 1 s and scanned every emitter
  and sound in `Workspace` each time; it now runs every 2 s and skips the scan while the
  camera has moved less than 4 studs.
- The new FPS sampler in `HudClient` runs only while the meter is on or the hint is still
  undecided, and disconnects itself after the hint is shown and answered (or SLOW MODE is
  already on).

## FPS meter in SETTINGS

- PERFORMANCE section: `FPS METER - frames per second and mode`, a toggle `FpsMeterToggle`
  (default OFF) and a readout `FpsMeterValue` that is built only while the toggle is ON.
- The readout shows `58 FPS · FULL` or `27 FPS · SLOW MODE` and updates about once a second
  (`PerfLogic.markFrame`, `PerfLogic.meterText`). The toggle is per session (not saved).
- No per-frame work while the meter is off and the hint is decided.

## Auto SLOW MODE hint

- The HUD samples frames with `PerfLogic.newMeter()` / `markFrame` about once a second.
  `PerfLogic.feedHint` counts seconds under 24 FPS (`PerfLogic.LowFps = 24`). After 10
  seconds in a row (`PerfLogic.HintSeconds = 10`) it returns true once and the HUD shows one
  banner `SlowModeHint` in the HUD style (navy glass, cyan edge, sharp corner, ticks): text
  "Low frame rate? Turn on SLOW MODE for smoother play." and two 44 px buttons:
  `SlowHintOn` ("TURN ON SLOW MODE") and `SlowHintOff` ("NO THANKS").
- The banner appears at most once per session. The first answer (`PerfLogic.answerHint`)
  marks the hint decided; it never appears again. TURN ON calls the normal `changeSlowMode`
  flow (same server save, never touches walk speed). A recovered frame rate resets the
  streak; SLOW MODE already on suppresses the hint.

## Startup guard and reference check

- `ReplicatedStorage.PerfLogic.guardChild` / `guardDescendant` log one warning and return
  nil for a missing or wrong-class object, so callers skip it instead of erroring.
- `StarterPlayerScripts.PerfStartupGuard` (new LocalScript) checks the four ScreenGuis
  (`Hud`, `HatchGui`, `MovementGui`, `TreadmillGui`), the map folders (`ZoneArt`,
  `ZoneDetail`, `BuriedCards`, `Hatches`, `Units`, `PlotYard`, `Gates`), the `Remotes`
  folder and the performance catalogs, and logs every missing object once without erroring.
- `ZoneArtServer` uses the guard for `MapAdditions` and `ZoneArt` and keeps its existing
  log-and-skip path for a missing anchor or failed asset.
- `devtools/tests/perfv44_tests.luau` checks every unit id in `UnitManifest`, every guardian
  and pack id in `GuardianManifest`, every prop kit and helper id in `PropManifest`, every
  zone prop and landmark id in `ZoneArtCatalog` / `ZoneDetailCatalog`, and that every anchor
  exists in `Place1.rbxl`.

## Tests

- `devtools/tests/perfv44_tests.luau` (18 tests, wired into `devtools/verify.mjs`): FPS
  meter (3), hint rule (4), budgets per category and ring merge (3), startup guard (2),
  reference ids (5), locked clips and version (1).
- Updated lock tests: `perf_tests` (hook lines and counts), `gui_tests` (two gated HUD
  Heartbeats), `zonedetail_tests` (ring-merged place counts), version labels in
  `feel_tests`, `firsthelp_tests`, `launchkit_tests`, `rc_fixes_tests`.

## Not verified in engine

- No Studio or phone playtest. Frame rate, draw calls and fill rate are estimates.
- Manual checks on a real phone: (1) open SETTINGS, turn FPS METER on, read FPS in FULL and
  in SLOW MODE; (2) on a weak phone run a lane with units and a hatch active and confirm the
  banner appears after about 10 s, turns SLOW MODE on with one tap, and never appears again
  after NO THANKS or after turning it on; (3) check the six lanes: rings, footprint and
  light still read the same as 0.43.0.
- The new `PerfStartupGuard` log output and the timing of the hint/sampler were not run in
  Studio; the logic is covered by Lune tests only.
