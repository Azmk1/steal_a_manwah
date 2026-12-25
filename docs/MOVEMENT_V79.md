# Movement and Dash Pass - 0.79.0 (Roblox v72)

0.79.0 answers the owner's 0.77.0 phone note: "the dashing should send you more forward and to work heavy deeper in the movement system." It replaces the 7-stud dodge with a 50-stud dash and adds real acceleration, friction, momentum, air control, step-up, jump buffering, landing weight, camera feel, dash whoosh and dust VFX. It keeps all 0.78.0 fairness rules and locked rules.

Apply patch: `cd devtools && lune run movement79/apply_movementv79.luau --apply` (dry run by default; a second run prints `no changes`; it sets `ReplicatedStorage.MovementV79 = "0.79.0"` and `GameConfig.Version = "0.79.0"`).

Tests: `lune run tests/movementv79_tests.luau` (20 checks covering every number below, the dash profile, anti-teleport, gates, SLOW MODE and sounds/VFX). Existing movement pins were updated in `run_tests.luau`, `fairplayv74_tests.luau`, `playerv48_tests.luau` and `tuning_tests.luau`. `devtools/verify.sh` runs all of them and must print `OVERALL: PASS`.

## Before and after numbers

| Item | Before 0.78.0 | After 0.79.0 | Where |
| --- | --- | --- | --- |
| Walk speed | 16 studs/s (12.8 carrying with no Grip) | Same 16 studs/s (12.8 carrying), now reached in 0.25 s with acceleration | `GameConfig.WalkSpeed`, `MovementMath.GroundAcceleration = 64` |
| Sprint speed | 24 studs/s (1.5x walk), instant step | Same 24 studs/s, reached in 0.375 s from a walk; stops from sprint in 0.5 s | `MovementMath.sprintSpeed`, `GroundFriction = 48` |
| Slide speed and time | 34 studs/s for 0.55 s, fixed; cooldown 0.6 s; ended on input release | 0.55 s, entry speed kept (up to 50 from a dash), settles to 34 by 0.55 s; cooldown 0.6 s; full slide finishes even if the stick is released; exit speed carries into a run or a dash | `MovementMath.slideSpeedAt`, `SlideSpeed = 34` |
| Dash distance and time | 7 studs over 0.25 s (average 28 studs/s) | **50 studs over 0.50 s** (average 100 studs/s) | `MovementMath.DodgeDistance = 50`, `DodgeDuration = 0.5` |
| Dash profile | Constant 28 studs/s | Launch **140 studs/s for 0.10 s** (14 studs), cruise **108 studs/s for 0.25 s** (27 studs), slide-out **108 to 12 studs/s over 0.15 s** (9 studs); exact total 50 studs | `MovementMath.dashSpeedAt`, `dashDistance()` |
| Dash cooldown / i-frames | 1.2 s cooldown, 0.3 s i-frames | Same 1.2 s cooldown, 0.3 s i-frames | `DodgeCooldown`, `DodgeIFrames` |
| Air dash | Works in the air, no per-airtime limit | Works in the air **once per airtime**; landing or a wall jump refreshes it | `DashAirUses = 1`, `dodgeAirAllowed` |
| Dash direction | Input or facing | Input, slide direction when launched out of a slide, otherwise facing; grounded dashes stop at a void edge instead of throwing the player off the map | `MovementClient.tryDodge`, `dashShouldStopForEdge` |
| Ground acceleration | Instant: walk/sprint applied on the next frame | 64 studs/s^2 toward the target (0 to 16 in 0.25 s; 0 to 24 in 0.375 s) | `stepGroundSpeed`, `GroundAcceleration` |
| Ground friction | Instant: sticks to a stop | 48 studs/s^2 toward zero (sprint 24 to 0 in 0.5 s; walk 16 to 0 in 0.333 s); velocity is kept while the stick is released | `stepGroundSpeed`, `GroundFriction` |
| Air control | Airborne horizontal speed mostly frozen at takeoff | Air acceleration 28 studs/s^2, air drag 6 studs/s^2; takeoff, landing and slide momentum kept; air input steers without erasing momentum | `stepAirVelocity`, `AirAcceleration`, `AirDrag` |
| Jump height | `JumpPower = 50` (about 6.4 studs at default gravity); double jump 55 (about 7.7) | Unchanged jump power and height; double jump now adds up to 5 studs/s of horizontal assist toward the stick and keeps existing momentum | `JumpPower = 50`, `DoubleJumpPower = 55`, `DoubleJumpHorizontalAssist = 5`, `doubleJumpVelocity` |
| Coyote time / jump buffer | Coyote 0.12 s; no landing buffer | Coyote 0.12 s kept; jump press buffered for 0.14 s so a jump pressed just before landing fires on touchdown | `CoyoteTime = 0.12`, `JumpBufferTime = 0.14`, `jumpBuffered` |
| Wall run | 26 studs/s, 1.1 s max, dot 0.35, 0.35 s cooldown | 26 studs/s, **1.0 s max**, dot **0.30**, **0.25 s cooldown**; wall jump 54 / push 28 / upward 8 unchanged; wall jump refreshes the air dash | `WallRunMaxTime`, `WallRunMinDot`, `WallRunCooldown` |
| Step-up | None (2-stud curbs snag) | Raises the player up to **2.0 studs** over curbs and rubble within 1.3 studs ahead, with a ceiling check and only on walkable normals | `StepUpHeight = 2.0`, `StepUpProbeDistance = 1.3`, `stepUpRise`, `tryStepUp` |
| Camera FOV and roll | Base 70, sprint 78, slide 84, dash 86, wall run 82; slide roll 10, wall roll 9; no sprint lean | Base 70, sprint 78, slide 84, **dash 92**, wall run 82; slide roll 10, wall roll 9; **sprint lean 3 degrees** | `DodgeFOV = 92`, `SprintRollDegrees = 3` |
| Landing feel | Dip 0.9 fixed, only long falls; no squashed feel on short drops | Landing dip scales with impact from 0.7x to 1.2x of 0.9 (0.63 at 6 studs/s, 1.08 at 36 studs/s); `player_land` clip, land sound and dust on any real fall; landing momentum becomes run speed | `landingDip(fallSpeed)`, `LandingDip = 0.9`, `LandingDipTime = 0.18` |
| Dash sounds | No dash whoosh; landing sound only on long falls | Dash whoosh (`whoosh` `rbxassetid://114293279859922`, on the allow list) and landing thud (`land` `rbxassetid://137164786551434`, on the allow list); no new sound asset | `AudioLogic` allow list, `MovementClient` |
| Dash VFX | Short dash rings/ghosts, no persistent speed trail in dash state | Dash speed trail (wind streaks/trail path) while `Dashing` is true, afterimages spread across the full 0.5 s window, dust burst at dash start (ground and air) and lower landing dust threshold (-6 studs/s); no new VFX upload; SLOW MODE still stops all of it | `MovementVfx`, `MovementVfxMath.DashAfterimageWindow = 0.5` |

## Dash and anti-teleport numbers

The server anti-teleport guard is unchanged for normal movement:

- Normal cap `TeleportMaxSpeed = 42` studs/s (slide 34 + 8), lag credit 1.5 s, so the idle jump budget is 42 * 1.5 = 63 studs plus 6 studs of jitter slack = **69 studs**. A 100-stud normal jump, an 80-stud jump with normal credit, vertical teleports past 80 studs plus credit and NaN positions are still rejected and snapped back.
- Dash cap `TeleportDashMaxSpeed = 150` studs/s (launch 140 + 10). It applies **only** while `MovementMath.isDashWindow(player:GetAttribute("DodgeIFrameStart"), now)` is true; the server stamps `DodgeIFrameStart` on the server when the dodge remote fires (already used for i-frames). The window is `DodgeDuration + 0.35 = 0.85 s`.
- During the window the credit cap is 150 * 0.85 + 6 = 133.5 studs. On any tick with `dashActive = false` the credit clamps back to the normal 63-stud cap, so the dash allowance never carries into normal movement.
- A legal 50-stud dash, at 60 Hz or as a 50-stud burst after a 0.4 s phone freeze in the window, is accepted without a snap. A 100-stud jump after the window is rejected. The tests simulate both cases and also check that `GameServer` contains the single dash-aware `checkTeleport(..., dashActive)` call.

## Fairness and gates

- Guardian catch is unchanged: wake 1 s, chase 14 studs/s, overdrive after 12 s at 16.1 studs/s, catch radius 3.5 studs, dash i-frames 0.3 s. A dash still does not let the guardian grab through i-frames, and a catch still loses the carried card.
- Zone gates are unchanged: `GameLogic.blockedGate(z, speed)` blocks anyone below the gate Speed inside `GateZ[zone] + 0.8`; the server gate loop pushes back to `GateZ[zone] + 2.5`, zeroes velocity and resets the teleport track. The 0.79.0 test runs a 50-stud zone-2 dash over the gate at the 10 Hz server gate rate and checks it is stopped at the gate and ends at a clear position.
- Map edges: a grounded dash checks for ground 2.2 studs ahead and stops at a void edge; dash motion is horizontal (vertical velocity zero during the dash), so it cannot throw the player off the map.

## Locked rules

- SLOW MODE stays low graphics only: `MovementMath.slowModeSpeed(baseSpeed, slowMode)` still returns the base speed unchanged on both settings; the client only hides VFX and keeps the run animation clip. No walk-speed multiplier exists.
- Old saves still load: no save field, DataStore name, key, price, income, Speed, model, animation id or GUI look changed.
- No new animation clips, sounds, VFX or uploads. Existing clips `player_sprint`, `player_slide`, `player_dodge_roll`, `player_wall_run`, `player_double_jump`, `player_land` are used as already wired in `PlayerAnimLogic`.
- Standard R15 rigs, plain-text manhwa titles, free packs only, no PvP, one helper type, 0.0.0 version labels, no paid items and the experience never set to Public all stay intact.

## Commands

```bash
cd devtools
lune run movement79/apply_movementv79.luau            # dry run
lune run movement79/apply_movementv79.luau --apply    # write Place1.rbxl
lune run extract_scripts.luau
lune run tests/movementv79_tests.luau
./verify.sh
node publish.mjs
```

## What only Azm can check on his phone

1. Dash feels clearly forward: tap DODGE while running and check it covers about three plots' width of lane (50 studs) in half a second, with a launch burst and a short slide-out, not a small hop.
2. Dash direction: from standing it goes where the camera faces; while holding a direction it goes that way; from a slide it continues the slide; in the air it works once per jump and gives a second one after landing or a wall jump.
3. Weight: start and stop feel ramped, not instant; jumping while sprinting keeps forward momentum; landing has a small dip and the `player_land` clip and thud; a jump pressed just before touchdown fires on landing.
4. Curbs and rubble: walk and sprint into small 2-stud curbs and rubble and check they do not snag the character.
5. Wall run and double jump: wall run grabs a little more easily and lasts 1.0 s; double jump steers slightly toward the stick.
6. Camera and sound: slight FOV kick on sprint and a bigger one on dash, small roll on slide with the whoosh and landing thud; confirm headphones/phone speaker levels are comfortable.
7. Trails and dust: with a trail equipped, check the speed trail shows during the whole dash, dust puffs at dash start and landing, and SLOW MODE hides all of it while walk speed stays the same.
8. Fairness: dash past a guardian within 0.3 s to avoid a catch; after the dash the guardian can catch again at 3.5 studs; dash toward a locked zone gate and check you are held before it; dash toward a map edge and check you stop instead of falling off.
9. Lag check: dash on a weak mobile connection and confirm the game never snaps you back to where you started.
