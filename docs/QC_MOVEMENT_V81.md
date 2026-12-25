# Movement Feel QC Round 2 - V81 (design and models only)

Scope: deep movement audit and staged plan for **Steal a Manhwa Pack** after the owner played
0.79.0 on his iPhone and said: *"the dashing should send you more forward and to work heavy
deeper in the movement system."*

**This pass does not edit `Place1.rbxl`, does not run `publish.mjs` and does not bump
`GameConfig.Version`.** Another chat owns the live place (0.87.0 era, performance headroom
pass). This document, the data tables in `devtools/qcmovev81/`, the tests and the renders are
design and model artifacts. The publisher chat applies stage 1 and stage 2 with
`apply_qcmovev81.luau` when it is ready.

- Pass marker: `ReplicatedStorage.QcMoveV81 = "V81-QC"` (an attribute, **not** a game version).
- Game version: unchanged (`GameConfig.Version` stays whatever the live build has).
- Locked rules intact: every human character, unit, guardian and NPC stays a standard Roblox R15 rig; plain-text manhwa titles only; free packs only; coins only, no paid items; no PvP;
  the experience is never set to Public; SLOW MODE never changes walk speed; saves, prices,
  income, Speed and asset ids are untouched.
- Status: Stage 1 and Stage 2 are built as data tables (38 edits), an idempotent
  dry-run-default apply script, a read-only check script and 53 Lune tests. Stage 3 is plan
  only. Renders are software renders (not Roblox Studio screenshots).

Files owned by this pass:

| File | Purpose |
| --- | --- |
| `docs/QC_MOVEMENT_V81.md` | This audit and staged plan |
| `devtools/qcmovev81/QcMoveV81.luau` | Pure data tables (stage 1: 9 edits, stage 2: 29 edits, stage 3 plan), source transform, anti-teleport numbers |
| `devtools/qcmovev81/apply_qcmovev81.luau` | Idempotent apply + rollback (dry run by default) |
| `devtools/qcmovev81/check_qcmovev81.luau` | Read-only before/after proof |
| `devtools/qcmovev81/export_movement_scene.luau` | Read-only geometry + avatar proxy export for renders |
| `devtools/qcmovev81/render_movement_phone.py` | Software 390x844 renderer (Pillow) |
| `devtools/qcmovev81/render_before.json`, `render_after.json` | Exported render scenes |
| `devtools/qcmovev81/check_report.txt` | Proof report from the temp-copy apply |
| `devtools/tests/qcmovev81_tests.luau` | Failing-first numeric tests, registered in `devtools/verify.mjs` |
| `promo/qcmovev81/*.png` | Before/after renders (dash, slide, landing dip, wall run) + contact sheet |

---

## 1. Why the old numbers still feel light

0.79.0 replaced the 7-stud dodge with a 50-stud dash and added ramps, air control, landing
dip and step-up. The owner still says it is not forward enough and not heavy enough. Reading
the live code explains why:

1. **The dash is front-loaded and short-tailed.** 140 studs/s for 0.10 s (14 studs), then
   cruise only 0.25 s at 108, then a 0.15 s slide-out to 12. The player feels a snap, then a
   short coast, then a pop back to running. Average is 100 but the *sustained* forward part is
   only 27 studs.
2. **Ground moves snap at both ends for sprint.** 64 studs/s^2 reaches walk in 0.25 s and
   sprint in 0.375 s; friction 48 stops sprint in 0.50 s. On a phone that reads as light.
3. **The air barely commits.** Air drag 6 studs/s^2 erases 36% of a 24 studs/s jump in one
   second, and air acceleration 28 lets the stick erase momentum quickly.
4. **Landing has no speed cost.** On touchdown the code does
   `currentSpeed = math.max(currentSpeed, landSpeed)`, so every landing keeps 100% of
   horizontal speed. The dip is 0.9 studs for 0.18 s (0.63 at 6 studs/s, 1.08 at 36). It
   reads as a camera bob, not weight.
5. **Slide is fixed and shorter than the new dash window.** 0.55 s at 34 studs/s; the dash is
   0.50 s, so a slide into dash has almost no overlap.
6. **Wall run stops early.** 1.0 s at 26 studs/s is 26 studs, and the wall jump push (28) and
   forward (8) are timid.
7. **Touch controls put DODGE farthest from the right thumb.** On the row the order is
   DODGE, SLIDE, SPRINT from left to right, so the urgent button is the leftmost of the three.

The owner's note maps to two changes: **more forward** = longer dash distance and longer
sustained cruise; **heavier and deeper** = softer launch peak, longer slide-out tail, slower
ramps and stops, landing speed bleed, deeper dip, longer slide, stronger wall run and wall
jump. Stage 1 and 2 below do that without touching fairness, saves, economy or the 42 studs/s
normal anti-teleport cap.

---

## 2. Audit: every movement constant

Live values read from `devtools/extracted/ReplicatedStorage.MovementMath.luau`,
`devtools/extracted/ReplicatedStorage.GameConfig.luau`,
`devtools/extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau`,
`devtools/extracted/ReplicatedStorage.GuiLayout.luau` and
`devtools/extracted/ServerScriptService.MovementGuard.luau` on main (0.87.0 era, movement
system from 0.79.0).

### 2.1 Speeds and dash

| Constant | Live value | Set in | Too light / snappy? | Target |
| --- | ---: | --- | --- | ---: |
| `GameConfig.WalkSpeed` | 16 studs/s | `GameConfig.luau` | No (locked) | 16 |
| `BaseWalkSpeed` | 16 studs/s | `MovementMath` | No (mirror) | 16 |
| `SprintMultiplier` | 1.5 (24 studs/s) | `MovementMath` | No | 1.5 |
| `DodgeDistance` | 50 studs | `MovementMath` | **Too short** (owner: more forward) | **60** (stage 1) |
| `DodgeDuration` | 0.50 s | `MovementMath` | **Too short** for launch/cruise/tail | **0.60** (stage 1) |
| `DodgeCooldown` | 1.2 s | `MovementMath` | Slightly light for a 60-stud dash | **1.35** (stage 1) |
| `DodgeIFrames` | 0.3 s | `MovementMath` | No (fairness, keep) | 0.3 |
| `DashLaunchTime` | 0.10 s | `MovementMath` | Keep | 0.10 |
| `DashLaunchSpeed` | 140 studs/s | `MovementMath` | **Too snappy** peak | **132** (stage 1) |
| `DashCruiseTime` | 0.25 s | `MovementMath` | **Too short** sustained send | **0.30** (stage 1) |
| `DashCruiseSpeed` | 108 studs/s | `MovementMath` | Too low for "more forward" | **116** (stage 1) |
| `DashSlideOutTime` | 0.15 s | `MovementMath` | **Too short** tail | **0.20** (stage 1) |
| `DashSlideOutEndSpeed` | 12 studs/s | `MovementMath` | **Too snappy** exit | **4** (stage 1) |
| `DashChainExitSpeed` | (does not exist) | `MovementMath` | Missing slide->dash chain exit | **10** (stage 2) |
| `DashAirUses` | 1 | `MovementMath` | No (fairness) | 1 |
| `DodgeRollDegrees` | 22 deg | `MovementMath` | Too much camera whip on a longer dash | **18** (stage 1) |
| `DodgeSpinDegrees` | 360 deg | `MovementMath` | No (visual) | 360 |
| `AfterimageCount` | 5 | `MovementMath` | No (VFX cap) | 5 |
| `AfterimageLifetime` | 0.28 s | `MovementMath` | No | 0.28 |
| `AfterimageInterval` | 0.045 s | `MovementMath` | No | 0.045 |

Stage 1 profile check: launch 132 x 0.10 = **13.2**, cruise 116 x 0.30 = **34.8**, slide-out
(116 + 4) / 2 x 0.20 = **12.0**. Total **60.0 studs in 0.60 s**, average **100 studs/s**.

### 2.2 Acceleration, friction and air

| Constant | Live value | Set in | Too light / snappy? | Target |
| --- | ---: | --- | --- | ---: |
| `GroundAcceleration` | 64 studs/s^2 | `MovementMath` | **Too snappy** (sprint in 0.375 s) | **52** (stage 2) |
| `GroundFriction` | 48 studs/s^2 | `MovementMath` | **Too snappy** stop (sprint stop in 0.50 s) | **40** (stage 2) |
| `AirAcceleration` | 28 studs/s^2 | `MovementMath` | A bit loose in the air | **24** (stage 2) |
| `AirDrag` | 6 studs/s^2 | `MovementMath` | **Too much drag**; momentum dies | **4** (stage 2) |
| `SlideSpeed` | 34 studs/s | `MovementMath` | Slightly fast / light | **32** (stage 2) |
| `SlideDuration` | 0.55 s | `MovementMath` | Shorter than the new dash | **0.60** (stage 2) |
| `SlideCooldown` | 0.6 s | `MovementMath` | Blocks slide->dash chain | **0.50** (stage 2) |
| `SlideRollDegrees` | 10 deg | `MovementMath` | Light lean | **12** (stage 2) |
| `JumpPower` | 50 studs/s | `MovementMath` | Owner: keep height | 50 |
| `DoubleJumpPower` | 55 studs/s | `MovementMath` | Slight | **56** (stage 3) |
| `DoubleJumpHorizontalAssist` | 5 studs/s | `MovementMath` | Too light | **7** (stage 3) |
| `MaxAirJumps` | 1 | `MovementMath` | No (locked feel) | 1 |
| `CoyoteTime` | 0.12 s | `MovementMath` | Slightly tight on a phone | **0.14** (stage 3) |
| `JumpBufferTime` | 0.14 s | `MovementMath` | Slightly tight on a phone | **0.16** (stage 3) |
| `StepUpHeight` | 2.0 studs | `MovementMath` | Shallow for curbs/rubble | **2.4** (stage 2) |
| `StepUpProbeDistance` | 1.3 studs | `MovementMath` | Short at sprint speed | **1.5** (stage 2) |

### 2.3 Wall run and wall jump

| Constant | Live value | Set in | Too light / snappy? | Target |
| --- | ---: | --- | --- | ---: |
| `WallRunSpeed` | 26 studs/s | `MovementMath` | Light | **27** (stage 2) |
| `WallRunMaxTime` | 1.0 s | `MovementMath` | Too short (26 studs total) | **1.15** (stage 2) |
| `WallRunDetectDistance` | 2.4 studs | `MovementMath` | No | 2.4 |
| `WallRunMinDot` | 0.30 | `MovementMath` | Slightly strict | **0.28** (stage 2) |
| `WallRunUpwardSpeed` | 2 studs/s | `MovementMath` | No | 2 |
| `WallRunCooldown` | 0.25 s | `MovementMath` | Light re-grab | **0.30** (stage 2) |
| `WallJumpPower` | 54 studs/s | `MovementMath` | Timid | **56** (stage 2) |
| `WallJumpPush` | 28 studs/s | `MovementMath` | Timid | **30** (stage 2) |
| `WallJumpForward` | 8 studs/s | `MovementMath` | Timid (not enough forward) | **10** (stage 2) |

Stage 2 wall run: 27 x 1.15 = **31.05 studs** (old 26 x 1.0 = 26.0, +19.4%).

### 2.4 Landing, camera and input

| Constant / literal | Live value | Set in | Too light / snappy? | Target |
| --- | ---: | --- | --- | ---: |
| `LandingDip` | 0.9 studs | `MovementMath` | Shallow | **1.15** (stage 2) |
| `LandingDipTime` | 0.18 s | `MovementMath` | Fast recovery | **0.24** (stage 2) |
| `landingDip` scale | 0.7 + 0.5 x impact | `MovementMath.landingDip` | Shallow at the low end | **0.75 + 0.55 x impact** (stage 2) |
| `LandingSpeedKeep` | (does not exist; landing keeps 100%) | `MovementClient` | **No weight**: landing keeps all speed | **0.82** (stage 2) |
| Landing trigger | air > 0.12 s or fall > 8 studs/s | `MovementClient` | Slightly high threshold | 0.10 s / 6 studs/s (stage 3) |
| Landing squash | clip `player_land` 0.40 s, dip 0.18 s | `PlayerAnimLogic`, `MovementClient` | Clip is one-shot; heavy V81 clip exists | bind heavy clip in animation pass (see `docs/ANIM_PLAYER_V81.md`) |
| `LandingSpeedKeep` use | `currentSpeed = max(currentSpeed, landSpeed)` | `MovementClient` | **Bug for weight** | `landSpeed * 0.82` (stage 2) |
| `BaseFOV` | 70 | `MovementMath` | No | 70 |
| `SprintFOV` | 78 | `MovementMath` | Slight | **80** (stage 3) |
| `SlideFOV` | 84 | `MovementMath` | Slight | **86** (stage 3) |
| `DodgeFOV` | 92 | `MovementMath` | Too wide / snappy | **88** (stage 3) |
| `WallRunFOV` | 80 | `MovementMath` | Slight | **82** (stage 3) |
| `FovLerpSpeed` | 10 | `MovementMath` | Snappy | **8** (stage 3) |
| `SprintRollDegrees` | 3 deg | `MovementMath` | Light | **4** (stage 3) |
| Wall camera roll | 9 deg | `MovementClient` (`targetRoll = ±9`) | Light | **10** (stage 3) |
| Camera roll lerp | 14 / s | `MovementClient` | Snappy | 12 / s (stage 3, doc note) |
| `DoubleTapWindow` (PC double-tap W) | 0.28 s | `MovementMath` | Slightly loose | **0.25** (stage 3) |
| `SlideKeys` / `DodgeKey` / `SprintHoldKeys` | Ctrl+C / Q / Shift | `MovementMath` | No | same |
| Touch button size | 68 x 68 px | `GuiLayout.rawControlRects` | Below thumb comfort | **76 x 76** (stage 3) |
| Touch gap | 6 px | `GuiLayout.rawControlRects` | Tight | **8** (stage 3) |
| Touch row order (left to right) | DODGE, SLIDE, SPRINT | `GuiLayout.rawControlRects` | **DODGE farthest from right thumb** | **SPRINT, SLIDE, DODGE** (stage 3) |
| DODGE reach from bottom-right (390x844) | 363 px centre distance | `GuiLayout.rawControlRects` | Too far | **314 px** (stage 3) |
| Touch row Y (390x844) | `vh - 272 - 68` = 504 | `GuiLayout.rawControlRects` | Above PULL/TRAIN, clear of jump | `vh - 272 - 76` = 496 (stage 3) |

### 2.5 Anti-teleport and fairness (do not weaken)

| Constant | Live value | Set in | Change | Target |
| --- | ---: | --- | --- | ---: |
| `TeleportMaxSpeed` | 42 studs/s | `MovementMath` (`SlideSpeed + 8`) | Normal movement cap | **42** (stays) |
| `TeleportDashMaxSpeed` | 150 studs/s | `MovementMath` (`DashLaunchSpeed + 10`) | Derived from launch | **142** (stage 1: 132 + 10) |
| `TeleportDashWindowSeconds` | 0.85 s | `MovementMath` (`DodgeDuration + 0.35`) | Derived from dash | **0.95** (stage 1: 0.60 + 0.35) |
| `TeleportLagCreditSeconds` | 1.5 s | `MovementMath` | Lag credit | 1.5 |
| `TeleportSlackStuds` | 6 studs | `MovementMath` | Jitter slack | 6 |
| `TeleportVerticalSlackStuds` | 80 studs | `MovementMath` | Vertical slack | 80 |
| Normal jump budget | 69 studs (42 x 1.5 + 6) | derived | Unchanged | 69 |
| Dash credit cap | 133.5 studs (0.85 s) | derived | Covers the longer dash | **140.9 studs** (142 x 0.95 + 6) |
| Guardian wake / chase / catch | 1 s / 14 / 3.5 studs | `GameConfig` | Unchanged | same |
| Zone gate pushback | `GateZ + 2.5` | `GameServer` | Unchanged | same |

The dash cap is honest: it is still derived from the real dash peak (`DashLaunchSpeed + 10`)
and the real window (`DodgeDuration + 0.35`). The 60-stud dash fits with **80.9 studs** of
margin under the window credit cap, and on any tick outside the server-stamped window the
credit clamps back to the 63-stud normal cap. Tests simulate a 60 Hz dash, a 0.40 s phone
freeze followed by the 60-stud burst, a 160-stud jump after the dash, and a 100-stud normal
jump after the window; only the legal dash is accepted.

---

## 3. Stage 1 - Dash weight and forward send

Goal: the dash sends the player **more forward** and feels **heavier**: a softer launch,
longer and faster cruise, longer slide-out tail ending slower, a little more recovery and less
camera whip.

### 3.1 Changes (data table: `QcMoveV81.Stage1`)

| # | Key | Before | After | Unit | Where |
| ---: | --- | ---: | ---: | --- | --- |
| 1 | `DodgeDistance` | 50 | **60** | studs | `MovementMath` |
| 2 | `DodgeDuration` | 0.5 | **0.6** | s | `MovementMath` |
| 3 | `DodgeCooldown` | 1.2 | **1.35** | s | `MovementMath` |
| 4 | `DodgeRollDegrees` | 22 | **18** | deg | `MovementMath` |
| 5 | `DashLaunchSpeed` | 140 | **132** | studs/s | `MovementMath` |
| 6 | `DashCruiseTime` | 0.25 | **0.30** | s | `MovementMath` |
| 7 | `DashCruiseSpeed` | 108 | **116** | studs/s | `MovementMath` |
| 8 | `DashSlideOutTime` | 0.15 | **0.20** | s | `MovementMath` |
| 9 | `DashSlideOutEndSpeed` | 12 | **4** | studs/s | `MovementMath` |

Derived after stage 1:

| Derived item | Before | After |
| --- | ---: | ---: |
| Average dash speed | 100 studs/s | 100 studs/s (60 / 0.60) |
| Launch segment | 14.0 studs (140 x 0.10) | 13.2 studs (132 x 0.10) |
| Cruise segment | 27.0 studs (108 x 0.25) | 34.8 studs (116 x 0.30) |
| Slide-out segment | 9.0 studs ((108 + 12)/2 x 0.15) | 12.0 studs ((116 + 4)/2 x 0.20) |
| Total dash distance | 50.0 studs | **60.0 studs** |
| Dash window (`DodgeDuration + 0.35`) | 0.85 s | **0.95 s** |
| Dash anti-teleport cap (`DashLaunchSpeed + 10`) | 150 studs/s | **142 studs/s** |
| Dash credit cap inside window | 133.5 studs | **140.9 studs** |
| Margin of a legal dash under the cap | 83.5 studs | **80.9 studs** |
| Normal movement cap / jump budget | 42 studs/s / 69 studs | 42 / 69 (unchanged) |
| i-frames / air dash uses | 0.3 s / 1 | 0.3 s / 1 (unchanged) |

### 3.2 Tests that prove stage 1

- One numeric test per change: `change DodgeDistance: 50 -> 60`, ... (`qcmovev81_tests.luau`,
  9 change tests). They load the patched module and compare the number (`eq`/`near`), not a
  string.
- `dash stage 1: 60 studs over 0.60 s, launch 13.2 + cruise 34.8 + slide-out 12.0`:
  `dashDistance()`, `dodgeSpeed()`, `dashSpeedAt` at 0, 0.1, 0.4, 0.5, 0.6, numeric
  integration at 10,000 steps, `dodgeEndTime`, cooldown ready/blocked, i-frames, air uses.
- `anti-teleport stage 1: normal 42, dash 142 for 0.95 s, 60-stud dash stays inside the
  window`: cap values, credit cap 140.9, margin 80.9, normal budget 69, window open at 0 and
  0.95 s, closed at 0.951 s, a 60 Hz dash accepted at every one of 36 steps, a 0.40 s freeze
  plus 60-stud burst accepted, a 160-stud jump after the dash rejected, a 100-stud normal
  jump after the window rejected, credit clamped back to 63.
- `qcmovev81: apply script ...`: dry-run default, `--apply`, `--rollback`, no `GameConfig.Version`
  write, no network, no key.
- `check_qcmovev81.luau` on a temp copy: after `MovementMath` equals the stage transform;
  every stage 1 number matches; old 140 is gone; 60 Hz dash accepted; `GameConfig` source
  unchanged; exactly 2 script sources changed.

### 3.3 Rollback

- On a staging copy: `lune run devtools/qcmovev81/apply_qcmovev81.luau --rollback devtools/qcmovev81/rollback_qc81.json --apply`
  restores the two exact original script sources and clears the `QcMoveV81` attribute.
- On the live place: publisher restores `Place1.rbxl` from git (`git checkout -- Place1.rbxl`)
  before publishing, then re-extracts scripts and re-runs `./verify.sh`.
- Rollback trigger: dash feels too long in a lane, any zone gate can be crossed with the dash,
  or any snap-back appears on a laggy phone.

---

## 4. Stage 2 - Ground, air, landing, slide chain, step-up and wall run weight

Goal: every ground contact feels like weight. Ramps and stops are slower, air keeps more
momentum, landings dip deeper and bleed speed, slides last long enough to chain into a dash
and exit with momentum, curbs step higher, and the wall run carries further with a stronger
wall jump.

### 4.1 Changes (data table: `QcMoveV81.Stage2`, 24 MovementMath edits + 5 MovementClient edits)

| # | Key | Before | After | Unit | Where |
| ---: | --- | ---: | ---: | --- | --- |
| 9b | `TeleportMaxSpeed` (formula `SlideSpeed + 8` -> `42`) | 42 | **42** | studs/s | `MovementMath` |
| 10 | `GroundAcceleration` | 64 | **52** | studs/s^2 | `MovementMath` |
| 11 | `GroundFriction` | 48 | **40** | studs/s^2 | `MovementMath` |
| 12 | `AirAcceleration` | 28 | **24** | studs/s^2 | `MovementMath` |
| 13 | `AirDrag` | 6 | **4** | studs/s^2 | `MovementMath` |
| 14 | `SlideSpeed` | 34 | **32** | studs/s | `MovementMath` |
| 15 | `SlideDuration` | 0.55 | **0.60** | s | `MovementMath` |
| 16 | `SlideCooldown` | 0.6 | **0.50** | s | `MovementMath` |
| 17 | `SlideRollDegrees` | 10 | **12** | deg | `MovementMath` |
| 18 | `LandingDip` | 0.9 | **1.15** | studs | `MovementMath` |
| 19 | `LandingDipTime` | 0.18 | **0.24** | s | `MovementMath` |
| 20 | `LandingSpeedKeep` (new) | none (keep 100%) | **0.82** | fraction | `MovementMath` + `MovementClient` |
| 21 | `landingDip` scale | `0.7 + 0.5 x impact` | **`0.75 + 0.55 x impact`** | formula | `MovementMath.landingDip` |
| 22 | `StepUpHeight` | 2.0 | **2.4** | studs | `MovementMath` |
| 23 | `StepUpProbeDistance` | 1.3 | **1.5** | studs | `MovementMath` |
| 24 | `WallRunSpeed` | 26 | **27** | studs/s | `MovementMath` |
| 25 | `WallRunMaxTime` | 1.0 | **1.15** | s | `MovementMath` |
| 26 | `WallRunMinDot` | 0.30 | **0.28** | dot | `MovementMath` |
| 27 | `WallRunCooldown` | 0.25 | **0.30** | s | `MovementMath` |
| 28 | `WallJumpPower` | 54 | **56** | studs/s | `MovementMath` |
| 29 | `WallJumpPush` | 28 | **30** | studs/s | `MovementMath` |
| 30 | `WallJumpForward` | 8 | **10** | studs/s | `MovementMath` |
| 31 | `DashChainExitSpeed` (new) | none | **10** | studs/s | `MovementMath` |
| 32 | `dashExitSpeed(edgeStop, fromSlide)` (new) | none | edge 0 / slide 10 / normal 4 | studs/s | `MovementMath` |
| 33 | client: `dodgeFromSlide` declaration | none | **1 state flag** | bool | `MovementClient` |
| 34 | client: capture slide before `sliding = false` | none | **1 capture** | flag | `MovementClient` |
| 35 | client: dash end speed | `0 or DashSlideOutEndSpeed` | **`dashExitSpeed(edgeStop, dodgeFromSlide)`** | call | `MovementClient` |
| 36 | client: reset on spawn | none | **1 reset** | flag | `MovementClient` |
| 37 | client: landing speed keep | `max(currentSpeed, landSpeed)` | **`max(currentSpeed, landSpeed * LandingSpeedKeep)`** | call | `MovementClient` |

Derived after stage 2:

| Derived item | Before | After |
| --- | ---: | ---: |
| Walk ramp 0 -> 16 | 0.25 s | **0.308 s** (16 / 52) |
| Sprint ramp 0 -> 24 | 0.375 s | **0.462 s** (24 / 52) |
| Walk stop 16 -> 0 | 0.333 s | **0.40 s** (16 / 40) |
| Sprint stop 24 -> 0 | 0.50 s | **0.60 s** (24 / 40) |
| Air momentum after 1 s (from 24) | 18.0 | **20.0** (drag 4) |
| Air steering in 0.1 s | 2.8 | **2.4** (accel 24) |
| Landing dip at 6 studs/s | 0.63 studs | **0.8625 studs** |
| Landing dip at 36 studs/s | 1.08 studs | **1.495 studs** |
| Landing speed from sprint 24 | 24 (100%) | **19.68** (82%) |
| Slide distance from 24 entry | 18.7 studs (34 x 0.55) | **19.2 studs** (32 x 0.60) |
| Slide->dash exit speed | 4 (same as a normal dash) | **10** |
| Step-up max | 2.0 studs within 1.3 | **2.4 studs within 1.5** |
| Wall run distance | 26.0 studs | **31.05 studs** (+19.4%) |
| Wall jump (power / push / forward) | 54 / 28 / 8 | **56 / 30 / 10** |
| Normal anti-teleport cap vs slide | 42 >= 34 + 8 | **42 >= 32 + 8** (unchanged cap) |

Landing "squash": stage 2 changes the camera dip and speed bleed in the movement module. The
visual squash itself comes from the heavy `player_land_heavy_v81` clip (0.867 s, Root -0.62,
knees -104, 0.667 s slow rise) built in `docs/ANIM_PLAYER_V81.md`; the publisher maps that clip
in the animation pass. No new rig, clip or sound is created here, and every character stays a
standard R15 rig.

### 4.2 Tests that prove stage 2

- 29 numeric change tests (`change GroundAcceleration: 64 -> 52`, ... `change
  client_landingSpeedKeep ...`): each loads the patched source and checks the number or the
  numeric call-site count.
- `stage 2 ground and air: accel 52, friction 40, air 24 / drag 4`: 0.1 s ramp 5.2, 0.1 s
  friction 12, sprint stop reaches 0 in 0.60 s, air drag leaves 20 of 24 after 1 s, air accel
  2.4 in 0.1 s, coyote and buffer unchanged in stage 2.
- `stage 2 landing: dip 1.15 / 0.24 s, scale 0.8625..1.495, speed keep 0.82`: exact dip at 6
  and 36 studs/s, 24 x 0.82 = 19.68, minimum dip.
- `stage 2 step-up: 2.4 studs within 1.5 studs ahead`: rise 2.4, reject 2.41 and steep normals.
- `stage 2 wall run and wall jump ...`: 27 x 1.15 = 31.05 vs old 26.0, active at 1.15 s,
  stops at 1.16 s, dot 0.28 accepted and 0.27 rejected, jump 56 / 30 / 10.
- `stage 2 slide and slide->dash chain ...`: 32 / 0.60 / 0.50 / 12, entry momentum settles to
  32 at 0.60 s, 42 cap still covers 32 + 8, chain exit 10, edge 0, normal 4.
- `check_qcmovev81.luau` on a temp copy: all after numbers loaded from the after module equal
  the table; old numbers are gone; no asset id, GUI, rig or class change; exactly 2 script
  sources changed.

### 4.3 Rollback

- `lune run devtools/qcmovev81/apply_qcmovev81.luau --rollback devtools/qcmovev81/rollback_qc81.json --apply`
  restores both script sources and clears the marker.
- Rollback trigger: a landing bleeds too much and feels sticky, any dash/landing timing clip
  desyncs (for example `player_land` longer than 0.24 s), or a wall run carries the player
  past a lane wall in a way the map does not expect.

---

## 5. Stage 3 - Air recovery, camera and phone controls (plan only, not applied)

Goal: the air feels fair on a phone, the camera reads heavier without making anyone queasy,
and the touch buttons sit under the right thumb. This stage is **not** in the apply script
yet; it is pinned in `QcMoveV81.Stage3Plan` and `QcMoveV81.Stage3Touch` and tested for its
numbers so the next pass can apply it with the same tool shape.

### 5.1 Changes

| # | Key | Before | After | Unit | Where |
| ---: | --- | ---: | ---: | --- | --- |
| 38 | `DoubleJumpPower` | 55 | **56** | studs/s | `MovementMath` |
| 39 | `DoubleJumpHorizontalAssist` | 5 | **7** | studs/s | `MovementMath` |
| 40 | `CoyoteTime` | 0.12 | **0.14** | s | `MovementMath` |
| 41 | `JumpBufferTime` | 0.14 | **0.16** | s | `MovementMath` |
| 42 | `SprintFOV` | 78 | **80** | deg | `MovementMath` |
| 43 | `SlideFOV` | 84 | **86** | deg | `MovementMath` |
| 44 | `DodgeFOV` | 92 | **88** | deg | `MovementMath` |
| 45 | `WallRunFOV` | 80 | **82** | deg | `MovementMath` |
| 46 | `FovLerpSpeed` | 10 | **8** | 1/s | `MovementMath` |
| 47 | `SprintRollDegrees` | 3 | **4** | deg | `MovementMath` |
| 48 | Wall camera roll | 9 | **10** | deg | `MovementClient` (`targetRoll`) |
| 49 | Camera roll lerp | 14 | **12** | 1/s | `MovementClient` (`cameraRoll`) |
| 50 | `DoubleTapWindow` (PC double-tap W) | 0.28 | **0.25** | s | `MovementMath` |
| 51 | Landing trigger | air > 0.12 s or fall > 8 | **0.10 s or 6** | s / studs/s | `MovementClient` |
| 52 | Touch button size | 68 x 68 | **76 x 76** | px | `GuiLayout.rawControlRects` |
| 53 | Touch gap | 6 | **8** | px | `GuiLayout.rawControlRects` |
| 54 | Touch row order (left to right) | DODGE, SLIDE, SPRINT | **SPRINT, SLIDE, DODGE** | order | `GuiLayout.rawControlRects` |
| 55 | DODGE centre reach, 390x844 | 363 px | **314 px** | px | derived from `rawControlRects` |
| 56 | Touch row Y, 390x844 | `vh - 272 - 68` = 504 | **`vh - 272 - 76` = 496** | px | `GuiLayout.rawControlRects` |

Touch layout after stage 3 on 390x844 (right edge `vw - 14 = 376`, right-to-left):

- DODGE: x 300..376, y 496..572 (centre 338, 534), reach 314 px from the bottom-right corner.
- SLIDE: x 216..292 (gap 8), same y.
- SPRINT: x 132..208 (gap 8), same y.
- PULL and TRAIN stay at y 580..668, so the movement row still clears PULL/TRAIN by 8 px,
  clears Roblox's jump button and stays out of the left thumbstick area (checked by
  `GuiLayout` tests, `docs/PHONE_LAYOUT.md`).
- PC: double-tap W toggles sprint inside 0.25 s (was 0.28 s), S cancels the toggle, Shift
  still holds sprint. No keyboard prompts are shown on PC.

### 5.2 Tests that prove stage 3 (when it is built)

- One numeric test per change in `qcmovev81_tests.luau` (the stage 3 plan pin test covers the
  numbers today).
- Phone layout gate at 390x844, 320x568, 1024x768 and 1920x1080: taps >= 44 px, gaps >= 8 px,
  no overlap with PULL/TRAIN, the jump zone, the top bar or the left thumbstick
  (`phone_layout_tests.luau` + `GuiLayout` checks).
- A camera test: sorted roll and FOV target per state; `approachFov` monotonic at 8 / s.
- A jump test: coyote available at 0.14 s and not at 0.15 s; jump buffer at 0.16 s and not at
  0.17 s; double jump assist adds 7 studs/s toward the stick without erasing momentum.

### 5.3 Rollback

- Stage 3 is plan only; if built later, it must ship as its own stage 3 data list with its own
  rollback manifest and marker value (`V81-QC-S3`). Rollback = restore place from git or
  `--rollback` with the stage 3 manifest; rollback trigger: any motion sickness report from
  camera roll/FOV, any button overlap on 320x568, or coyote/buffer letting a player jump twice.

---

## 6. Before/after renders (software, 390x844)

Files: `promo/qcmovev81/` - `dash_before.png`, `dash_after.png`, `slide_before.png`,
`slide_after.png`, `landing_dip_before.png`, `landing_dip_after.png`, `wall_run_before.png`,
`wall_run_after.png`, `contact_sheet.png`.

Method (same shape as the perf pass):

1. `lune run devtools/qcmovev81/export_movement_scene.luau before devtools/qcmovev81/render_before.json`
   exports real lane p1 geometry from `Place1.rbxl` (read-only: ground, curbs and `RunWall_*`
   parts within 130 studs) plus box-proxy R15 avatars at positions computed from the live
   `MovementMath` numbers.
2. `lune run devtools/qcmovev81/export_movement_scene.luau after devtools/qcmovev81/render_after.json`
   exports the same geometry with positions computed from the stage 1 + stage 2 numbers.
3. `python3 devtools/qcmovev81/render_movement_phone.py` draws both frames with the same
   camera, light and geometry; only the movement numbers differ.

The avatar is a box proxy (standard R15 proportions, about 5.46 studs tall), **not** a
character render. These are **software renders, not Roblox Studio screenshots**. Each image
carries a `SOFTWARE RENDER - not Roblox Studio` caption and the exact before/after numbers.
What the pairs show:

- Dash: ghost frames over the dash window; before ends at 50 studs, after at 60 studs (+10).
- Slide: three frames of the low slide; before 34 studs/s for 0.55 s (18.7 studs), after 32
  studs/s for 0.60 s (19.2 studs), with the longer 0.60 s window.
- Landing dip: same camera height rule minus `landingDip(30)`; before 0.99 studs, after 1.37
  studs, with the avatar squash proxy deeper.
- Wall run: three frames along the real wall; before 26 studs, after 31.05 studs.

---

## 7. What the tests and scripts check, and how to run them

```bash
# 1. Numeric tests (also run by devtools/verify.sh)
cd devtools
lune run tests/qcmovev81_tests.luau

# 2. Dry run on the live place (reads only, writes nothing)
cd ..
lune run devtools/qcmovev81/apply_qcmovev81.luau

# 3. Temp-copy proof (never edit Place1.rbxl in this design pass)
cp Place1.rbxl /tmp/Place_qc81_before.rbxl
cp Place1.rbxl /tmp/Place_qc81_after.rbxl
lune run devtools/qcmovev81/apply_qcmovev81.luau --apply --place /tmp/Place_qc81_after.rbxl \
  --rollback-file /tmp/rollback_qc81.json
lune run devtools/qcmovev81/check_qcmovev81.luau \
  --baseline /tmp/Place_qc81_before.rbxl --place /tmp/Place_qc81_after.rbxl \
  --rollback-file /tmp/rollback_qc81.json

# 4. Idempotency and rollback on the copy
lune run devtools/qcmovev81/apply_qcmovev81.luau --apply --place /tmp/Place_qc81_after.rbxl
#    -> "already applied ... No changes written."
lune run devtools/qcmovev81/apply_qcmovev81.luau --rollback /tmp/rollback_qc81.json --apply \
  --place /tmp/Place_qc81_after.rbxl
#    -> marker cleared, both sources restored; cmp with the baseline copy matches.

# 5. Renders
lune run devtools/qcmovev81/export_movement_scene.luau before devtools/qcmovev81/render_before.json
lune run devtools/qcmovev81/export_movement_scene.luau after devtools/qcmovev81/render_after.json
python3 devtools/qcmovev81/render_movement_phone.py

# 6. Gate
cd devtools && ./verify.sh
```

Failing-first note: before this pass, `QcMoveV81.luau`, its tests and the apply script did not
exist; the change tests load a patched `MovementMath` in memory and check the new numbers, so
running them on the old code fails (the new constants and `dashExitSpeed` do not exist) and
passing after the transform proves each change. On the repo place the tests pass in the
`pending` state and also pass in the `applied` state after the publisher applies the patch.
`verify.sh` must print `OVERALL: PASS`.

Pins in older test files that read `MovementMath` directly (`run_tests.luau`,
`launchv47_tests.luau`, `movementv79_tests.luau`, `animv81_stage4_tests.luau`) are updated to
accept either the pending profile (50 studs / 0.50 s) or the applied profile (60 studs / 0.60 s)
as a whole, never a range and never a mix.

---

## 8. Apply commands for the publisher chat

From the repo root, after sync, **place owner only**:

```bash
# 0. Read-only tests first (no place change)
lune run devtools/tests/qcmovev81_tests.luau

# 1. Dry run (validates every anchor, writes nothing)
lune run devtools/qcmovev81/apply_qcmovev81.luau

# 2. Apply to the live place (writes Place1.rbxl + devtools/qcmovev81/rollback_qc81.json)
lune run devtools/qcmovev81/apply_qcmovev81.luau --apply

# 3. Re-export and gate
cd devtools
lune run extract_scripts.luau
lune run tests/qcmovev81_tests.luau
./verify.sh
#    must end with: OVERALL: PASS

# 4. Check report (optional proof on the applied place)
cd ..
lune run devtools/qcmovev81/check_qcmovev81.luau --baseline /tmp/Place_qc81_before.rbxl --place Place1.rbxl

# 5. Publish ONLY with OVERALL: PASS, the owner's explicit yes and the place-owner chat
cd devtools && node publish.mjs
```

Rollback command (place owner only):

```bash
lune run devtools/qcmovev81/apply_qcmovev81.luau --rollback devtools/qcmovev81/rollback_qc81.json --apply
```

The apply script never changes `GameConfig.Version`, never adds an asset id or a new instance
class, never edits a save field, price, income or Speed value, and never runs `publish.mjs`.
The publisher chat decides the release label for the next build.

---

## 9. What is not verified

- No Roblox Studio run: the dash/slide/landing/wall-run **feel** (timing, camera, framing,
  collisions) is not tested in the engine here. Everything above is R0-R4/R5 headless proof
  plus software renders.
- No phone playtest: touch button reach, thumb comfort, the 0.95 s dash window on a weak
  mobile connection and real iPhone frame pacing need the owner on his phone.
- No live apply: this pass does not edit `Place1.rbxl`, so the `applied` state is proven only
  on a `/tmp` copy by `check_qcmovev81.luau`.
- Animation clip binding for `player_land_heavy_v81`, `player_dodge_heavy_v81` and the other
  V81 clips is a separate animation pass (`docs/ANIM_PLAYER_V81.md`); only the movement
  numbers and camera dip are covered here.
- Manual checks for the owner after apply: (1) tap DODGE while running and check it covers
  about 60 studs in 0.60 s with a softer launch and a longer settle; (2) sprint, stop and
  jump: ramps and stops feel heavier, air keeps momentum; (3) drop from a roof and check the
  dip (1.15 base, 1.495 hard) and the 18% speed loss; (4) slide then dash and check the exit
  speed 10; (5) wall run and wall jump distance; (6) dash past a guardian inside 0.3 s and
  dash into a locked zone gate and map edge; (7) dash on a weak connection and check no
  snap-back.
