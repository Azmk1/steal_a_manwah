# Player Movement Animation Polish - ANIM_PLAYER_V81 (models and design only)

Scope: the player's own avatar clips (6 tracks). Standard Roblox R15 body plus welded accessories only; no body rig is modelled. Real manhwa titles stay plain text. Free packs only. No PvP. Version label stays `0.0.0` - this document and the files it lists are not a release.

This work does **not** edit `Place1.rbxl`, does **not** run `publish.mjs` and does **not** touch the live place. The publisher uploads the `.rbxmx` clips and maps them in the next build.

Status: Stage 4 uploaded to group 5809182 (all Approved) and mapped in place for 0.87.0 (Roblox v82) with the old clips kept as fallback. Asset ids: `player_sprint_heavy_v81` 89521406459027, `player_slide_heavy_v81` 108473292188389, `player_dodge_heavy_v81` 108727425215184, `player_wall_run_v81` 127015713597623, `player_land_heavy_v81` 85412154954566, `player_double_jump_v81` 79935207032511. Stage 4 built (6 heavy player clips, playback helper, 24 tests, 6 contact sheets). Same format as stages 1-3 of `docs/ANIM_V81.md`.

Files: `devtools/animv81/anim_v81_clips.luau` (data), `devtools/animv81/AnimationPlayer.luau` (sampler, validator, `.rbxmx`, rig load, `playerPlayback` / `playPlayer`), `devtools/animv81/animv81_stage4_tests.luau` (24 tests), `devtools/animv81/export_rbxmx.luau`, `devtools/animv81/render_strips.py`, `promo/anim_v81/player_*_contact.png`.

---

## 1. Audit of the six player clips in the game

Sources: `anim/clips/player_animations.clips.json`, `anim/r15_pose_specs.py` (`_player_sprint`, `_player_slide`, `_player_dodge_keys`, `_player_wall_run`, `_player_double_jump_keys`, `_player_land_keys`), `devtools/extracted/ReplicatedStorage.PlayerAnimLogic.luau`, `devtools/extracted/ServerStorage.AnimCatalog.luau`, `docs/MOVEMENT_V79.md`.

| Clip | Frames / length | Loop | Natural speed | What looks light |
| --- | ---: | --- | ---: | --- |
| `player_sprint` | 15 / 0.5 s | yes | 12 | Pure `sin/cos` cycle at a fixed cadence: 15 frames cover only 6 studs at 12 studs/s, hip swing about 78 degrees, arm swing only 64 degrees and no eased contact or heavy down frame. |
| `player_slide` | 18 / 0.6 s | yes | - | Loops a low lean-back glide with both legs held out (hips 65 / 31, knees only -8 / -10): no tucked leg, no impact drop, no rise back to stance, and it loops instead of ending. |
| `player_dodge_roll` | 12 / 0.4 s | no | - | Keyed tuck (5 keys in 0.4 s) but symmetric arms and legs with no shoulder plant, and 0.4 s is shorter than the 0.50 s dash window so the clip ends before the dash does. |
| `player_wall_run` | 15 / 0.5 s | yes | 12 | Same flat sine cadence as sprint; the tilt is small (Waist rz 13) and the wall arm is held out at rz -94 with almost no change, so it reads as a run with one arm lifted. |
| `player_double_jump` | 12 / 0.4 s | no | - | 0.4 s snap with no hold at the tuck (tuck at f5, already extending by f8) and symmetric legs, so the second jump has no clear tuck-then-extend beat. |
| `player_land` | 12 / 0.4 s | no | - | Dip peaks at 0.2 s and is gone by 0.33 s: 6 frames to return to neutral, no heavy hold and no slow rise, so a hard fall looks the same as a small step. |

All six share three problems: short 0.4-0.5 s cycles, constant-amplitude sine formulas for the loops (`player_sprint`, `player_slide`, `player_wall_run`), and no ease-in impact or hold on the one-shots. The clips live at 30 fps on the standard R15 skeleton with `Action` priority.

---

## 2. Plan

Six heavy replacements, same state names in `PlayerAnimLogic`, same R15 body, new clip names with `_heavy_v81` / `_v81` suffix so old tracks stay valid until the publisher swaps the map:

| Clip | Replaces | Frames | Length | Loop | Priority | Natural speed | Fix |
| --- | --- | ---: | ---: | --- | --- | ---: | --- |
| `player_sprint_heavy_v81` | `player_sprint` | 20 | 0.667 s | yes | Action | 16 | Longer stride and deeper lean, 2-step cycle with eased contact/down/passing/push, 10.67 studs per cycle (old: 6). |
| `player_slide_heavy_v81` | `player_slide` | 22 | 0.733 s | no | Action | - | One-shot: low body on the left leg, right leg tucked under, hold, rise to stance. Covers the 0.50 s dash window. |
| `player_dodge_heavy_v81` | `player_dodge_roll` | 24 | 0.800 s | no | Action | - | One-shot roll with weight on the right shoulder (Waist rz -24, Root rz -10, Root y -0.62), no full spin. Covers the 0.50 s dash window. |
| `player_wall_run_v81` | `player_wall_run` | 20 | 0.667 s | yes | Action | 12 | Tilted 2-step run (Root rz 8, Waist rz 12) with the left arm planted on the wall (rz -92..-96) and the right arm driving. |
| `player_land_heavy_v81` | `player_land` | 26 | 0.867 s | no | Action | - | Hard impact at f3 (Root -0.62, knees -104), heavy hold, then a 20-frame (0.667 s) slow rise into the idle stance. |
| `player_double_jump_v81` | `player_double_jump` | 20 | 0.667 s | no | Action | - | Dip, deep knee tuck (Left knee -118) with a hold, then legs and arms extend, settling to the idle stance. |

Shared start/end pose for every one-shot: the `idle_heavy_v81` frame 0 stance (Root y -0.03, Root rx 1, Waist 4, Neck -3, shoulders 3 / rz -3..3, elbows 14, wrists -6, knees -2, ankles 2).

Joint convention is the same as stages 1-3: `rx` forward swing (positive = limb forward, torso lean forward), `ry` twist, `rz` side; `Root` offset `y` negative = body settles down. All clips are sampled at 30 fps and written Linear in the `.rbxmx` because easing is baked into every frame.

### 2.1 Key poses

**`player_sprint_heavy_v81`** (left foot leads; frame 10 mirrors frame 0; frame 20 = frame 0)

| Frame | Easing | Root y | Left leg (Hip/Knee/Ankle) | Right leg | Arms L / R shoulder rx (elbow) | Torso Root rx, Waist rx/ry, Neck rx/ry |
| ---: | --- | ---: | --- | --- | --- | --- |
| 0 | Linear | -0.10 | 44 / -18 / 12 | -34 / -26 / -22 | -46 (58) / 52 (74) | 8, 16 / -8, -14 / 8 |
| 2 | QuadIn | -0.22 | 34 / -46 / 4 | -40 / -38 / -26 | -38 (62) / 44 (78) | 9, 19 / -5, -15 / 5 |
| 5 | QuadOut | -0.06 | 8 / -16 / 2 | -10 / -74 / -8 | -12 (66) / 14 (68) | 7, 15 / 0, -13 / 0 |
| 7 | SineInOut | 0.00 | -20 / -14 / -26 | 28 / -56 / 6 | 18 (70) / -16 (62) | 8, 14 / 5, -13 / -4 |
| 10-17 | mirror | -0.10..0.00 | mirror of 0-7 | mirror of 0-7 | mirror of 0-7 | mirror of 0-7 |
| 20 | Linear | -0.10 | same as frame 0 | same as frame 0 | same as frame 0 | same as frame 0 |

**`player_slide_heavy_v81`** (one shot, starts and ends on the idle stance)

| Frame | Easing | Root y | Torso (Root rx, Waist rx/ry, Neck rx/ry) | Left leg (Hip/Knee/Ankle) | Right leg (Hip/Knee/Ankle) | Arms L / R shoulder rx, rz (elbow) |
| ---: | --- | ---: | --- | --- | --- | --- |
| 0 | Linear | -0.03 | idle stance | 0 / -2 / 2 | 0 / -2 / 2 | 3, -3 (14) / 3, 3 (14) |
| 2 | QuadIn | -0.18 | 8, 8 / 0, 2 / 0 | 40 / -64 / 10 | 16 / -52 / 0 | -14, -20 (50) / 10, 20 (54) |
| 6 | CubicOut | -0.52 | -16, -10 / -6, 18 / 6 | 74 / -8 / 14 | 34 / -112 / -10 | -34, -26 (30) / 22, 24 (64) |
| 13 | SineInOut | -0.56 | -18, -12 / -7, 20 / 7 | 70 / -6 / 16 | 30 / -116 / -8 | -30, -28 (28) / 26, 22 (60) |
| 17 | QuadOut | -0.18 | 0, 0 / 0, 2 / 0 | 30 / -40 / 8 | 8 / -44 / 0 | -6, -12 (32) / 8, 12 (34) |
| 22 | SineInOut | -0.03 | idle stance | 0 / -2 / 2 | 0 / -2 / 2 | 3, -3 (14) / 3, 3 (14) |

**`player_dodge_heavy_v81`** (one shot, starts and ends on the idle stance; right shoulder carries the roll)

| Frame | Easing | Root y | Root (rx, ry, rz) | Waist (rx, ry, rz) | Neck (rx, ry, rz) | Arms L / R shoulder rx, rz (elbow) | Left leg (Hip/Knee/Ankle) | Right leg (Hip/Knee/Ankle) |
| ---: | --- | ---: | --- | --- | --- | --- | --- | --- |
| 0 | Linear | -0.03 | idle stance | | | | | |
| 3 | QuadIn | -0.20 | 14, -6, -4 | 18, -4, -8 | 8, 4, 6 | 35, -14 (70) / 45, 18 (82) | 30 / -50 / 10 | 26 / -46 / 8 |
| 7 | CubicOut | -0.56 | 30, -16, -10 | 38, -10, -24 | 16, 10, 16 | 64, -16 (96) / 84, 28 (100) | 78 / -112 / 12 | 62 / -104 / 10 |
| 12 | SineInOut | -0.62 | 24, -8, -6 | 32, -4, -12 | 10, 4, 8 | 50, -14 (70) / 62, 20 (76) | 92 / -84 / 6 | 40 / -80 / 0 |
| 16 | QuadOut | -0.30 | 10, 0, -2 | 12, 0, -4 | 0, 0, 2 | 20, -10 (40) / 26, 12 (44) | 34 / -42 / 8 | 8 / -32 / -4 |
| 20 | SineInOut | -0.10 | 3, 0, 0 | 6, 0, 0 | -2, 0, 0 | 8, -5 (22) / 8, 5 (22) | 8 / -12 / 4 | 4 / -10 / 2 |
| 24 | SineInOut | -0.03 | idle stance | | | | | |

**`player_wall_run_v81`** (left arm on the wall; the left leg leads; frame 20 = frame 0). Root rx 6, Root rz 8, Waist rz 12 and Neck rz -8 hold through every frame.

| Frame | Easing | Root y | Waist rx/ry | Neck rx/ry | Left shoulder rx, rz (elbow) | Right shoulder rx (elbow) | Left leg (Hip/Knee/Ankle) | Right leg (Hip/Knee/Ankle) |
| ---: | --- | ---: | --- | --- | --- | --- | --- | --- |
| 0 | Linear | -0.09 | 12 / -6 | -12 / 5 | 10, -94 (22) | 46 (56) | 38 / -18 / 12 | -32 / -24 / -20 |
| 2 | QuadIn | -0.20 | 14 / -4 | -13 / 3 | 6, -92 (24) | 38 (62) | 30 / -46 / 4 | -38 / -36 / -24 |
| 5 | QuadOut | -0.07 | 12 / 0 | -12 / 0 | 8, -92 (26) | -8 (66) | 8 / -16 / 2 | -10 / -72 / -8 |
| 7 | SineInOut | -0.01 | 11 / 4 | -12 / -3 | 10, -96 (28) | -36 (60) | -18 / -14 / -24 | 26 / -54 / 6 |
| 10 | Linear | -0.09 | 12 / 6 | -12 / -5 | 14, -96 (24) | -42 (58) | -32 / -24 / -20 | 38 / -18 / 12 |
| 12 | QuadIn | -0.20 | 14 / 4 | -13 / -3 | 8, -94 (26) | -34 (64) | -38 / -36 / -24 | 30 / -46 / 4 |
| 15 | QuadOut | -0.07 | 12 / 0 | -12 / 0 | 6, -92 (24) | 8 (68) | -10 / -72 / -8 | 8 / -16 / 2 |
| 17 | SineInOut | -0.01 | 11 / -4 | -12 / 3 | 14, -96 (28) | 40 (60) | 26 / -54 / 6 | -18 / -14 / -24 |

**`player_land_heavy_v81`** (one shot, ends on the idle stance)

| Frame | Easing | Root y | Root rx | Waist rx | Neck rx | Shoulders rx, rz (elbow) | Hips (rx, rz) / Knees / Ankles |
| ---: | --- | ---: | ---: | ---: | ---: | --- | --- |
| 0 | Linear | -0.02 | 4 | 10 | 4 | 26, -26..26 (24) | 14, 4 / -16 / -6 |
| 3 | QuadIn | -0.62 | 18 | 26 | -8 | 42, -34..34 (52) | 62, 6 / -104 / 22 |
| 6 | SineOut | -0.58 | 16 | 24 | -10 | 36, -28..28 (46) | 58, 6 / -96 / 20 |
| 12 | SineInOut | -0.34 | 10 | 15 | -7 | 20, -14..14 (30) | 34, 3 / -56 / 12 |
| 19 | SineInOut | -0.14 | 5 | 8 | -4 | 8, -6..6 (20) | 12, 1 / -22 / 6 |
| 26 | SineOut | -0.03 | 1 | 4 | -3 | 3, -3..3 (14) | 0, 0 / -2 / 2 (idle stance) |

**`player_double_jump_v81`** (one shot, starts and ends on the idle stance)

| Frame | Easing | Root y | Root rx | Waist rx | Neck rx | Shoulders rx, rz (elbow) | Left leg (Hip, z / Knee / Ankle) | Right leg (Hip, z / Knee / Ankle) |
| ---: | --- | ---: | ---: | ---: | ---: | --- | --- | --- |
| 0 | Linear | -0.03 | 1 | 4 | -3 | 3, -3..3 (14) | 0 / -2 / 2 | 0 / -2 / 2 |
| 4 | QuadIn | -0.12 | 6 | 10 | 2 | -14, -10..10 (34) | 30, 4 / -58 / 18 | 30, -4 / -58 / 18 |
| 8 | CubicOut | 0.10 | -6 | 10 | 8 | 46, -10..10 (80) | 78, 6 / -118 / 30 | 68, -6 / -104 / 26 |
| 12 | SineInOut | 0.08 | -5 | 8 | 6 | 42, -12..12 (74) | 70, 6 / -108 / 28 | 58, -6 / -94 / 24 |
| 16 | CubicOut | 0.00 | -2 | -4 | -6 | -28, -32..32 (18) | -8, 2 / -8 / -18 | -6, -2 / -6 / -16 |
| 20 | SineInOut | -0.03 | 1 | 4 | -3 | 3, -3..3 (14) | 0 / -2 / 2 | 0 / -2 / 2 |

---

## 3. Speed sync and dash window (numbers read from the extracted game scripts)

- **Sprint:** `GameConfig.WalkSpeed = 16`, `MovementMath.SprintMultiplier = 1.5`, so sprint is 24 studs/s. `player_sprint_heavy_v81` has `naturalSpeed = 16`: `speedScale = 24 / 16 = 1.5`, cycle time `(20 / 30) / 1.5 = 0.444 s`, 10.67 studs per cycle at natural speed (old clip: 12 * 0.5 = 6 studs). Walking at 16 studs/s plays it at 1.0. Same `clamp(groundSpeed / (naturalSpeed * rigScale), 0.4, 3.5)` rule as `AnimCatalog.animationSpeed` (old clip used natural speed 12 -> 2.0x for the same sprint).
- **Wall run:** `MovementMath.WallRunSpeed = 26`, `naturalSpeed = 12` -> `speedScale = 26 / 12 = 2.167`.
- **Slide and dodge one-shots:** speed 1, no natural speed. `MovementMath.DodgeDuration = 0.50 s` (`DodgeDistance = 50`). `player_slide_heavy_v81` = 22/30 = 0.733 s (0.233 s margin), `player_dodge_heavy_v81` = 24/30 = 0.800 s (0.300 s margin). The old `player_dodge_roll` (0.4 s) and `player_sprint` rule are read from `PlayerAnimLogic.luau` by the tests.
- **Helpers:** `AnimationPlayer.playerPlayback(clip, groundSpeed, rigScale)` returns `{ clip, speedScale, naturalSpeed, lengthSeconds, cycleSeconds, loop, oneShot }`; `playPlayer(records, clip, groundSpeed, rigScale, fade)` plays the track with that speed and the standard fade (0.25 s loop, 0.10 s action).

---

## 4. Code checks (`devtools/animv81/animv81_stage4_tests.luau`, 24 tests; total across stages 115: 35 + 30 + 26 + 24)

- clip data: 6 clips in order, rig `player`, `PlayerClips`, one clip set (16 clips total), version 0.0.0, `PlayerClipFor` maps every old `PlayerAnimLogic.States` entry to a new heavy name;
- frame counts 20 / 22 / 24 / 20 / 26 / 20 and lengths, loop points (sprint and wall run close at frame 20), one-shot flags, natural speeds (sprint 16, wall run 12, others none), priority Action;
- key poses sorted, start at 0, end on the last frame, 15 exact R15 joints per key, all limbs and limits on every sampled frame, validation passes, easing used;
- loops close: sprint frame 20 equals frame 0, wall run frame 20 equals frame 0 (sampled);
- sprint: lean Waist rx >= 14 and Root rx >= 6 on every frame, front hip >= 40, back hip <= -30, Root y never positive, step drop <= -0.20, cycle distance >= 1.5x the old clip (old natural speed and length read from `PlayerAnimLogic`), arms oppose legs, frame 10 mirrors frame 0, QuadIn after contact;
- sprint speed: WalkSpeed 16 * SprintMultiplier 1.5 = 24, `playerPlayback(sprint, 24, 1).speedScale = 1.5` inside the clamp, cycle 0.444 s, walk speed plays at 1.0;
- slide: low body <= -0.52 with >= 8 frames at or below -0.40, right knee tucked <= -100 while the left knee stays >= -20, leans back, starts and ends on the idle stance;
- dodge: depth <= -0.56, shoulder plant Waist rz <= -20 and Root rz <= -8 held >= 5 frames with Waist rx >= 30, right arm leads the plant, starts and ends on the idle stance;
- dash window: `MovementMath.DodgeDuration = 0.5` and `DodgeDistance = 50` read from the extracted file; slide 0.733 s and dodge 0.800 s both cover it with margin; old dodge 0.4 s was shorter; one-shot plans play at speed 1 and report the full length;
- wall run: left arm rz -90..-120 on every frame, tilt Root rz >= 6 and Waist rz >= 10, stride hip >= 35, step drop <= -0.18, Root y never positive, legs mirror at frame 10, right arm swings both ways, speed 26 / 12 inside the clamp;
- land: ends in the idle stance (all 15 joints and offset equal `idle_heavy_v81` frame 0), impact <= -0.60 by frame 4, knee dip <= -100, hold >= 4 frames at or below -0.50, rise >= 18 frames (0.667 s, old clip rose in 6), still low at frame 12 and rising at frame 19, starts braced with arms out;
- double jump: tuck hip >= 75 with knee <= -115 in the first half, extend after the tuck at frame >= 14 with knees >= -10 and ankles <= -15, Root lifts on the tuck, chest opens and arms open on the extend, starts and ends on the idle stance;
- playback: plans for all six, unknown clip nil; `playPlayer` plays sprint at 1.5x with loop fade, land stops it and plays at speed 1 with action fade, missing track false;
- `.rbxmx`: 21 / 23 / 25 / 21 / 27 / 21 Keyframes x 16 R15 part poses, Loop and Priority (Action) tokens, deterministic output, the land clip's last keyframe poses equal the idle clip's first keyframe poses;
- rig: R15 rig with welded `Acc_*` accessories passes `rigIssues`; all six load through `prepareRig` onto the Animator, `buildKeyframeSequence` Keyframe counts match, missing asset id rejected; 6 contact sheets exist.

Previews: `promo/anim_v81/player_sprint_heavy_v81_contact.png`, `player_slide_heavy_v81_contact.png`, `player_dodge_heavy_v81_contact.png`, `player_wall_run_v81_contact.png`, `player_land_heavy_v81_contact.png`, `player_double_jump_v81_contact.png` (side view, forward to the right, 4 x 2, 8 frames each). Rebuild all sixteen sheets with `python3 devtools/animv81/render_strips.py` (needs Pillow and lune, or `LUNE=<path>`).

---

## 5. Locked rules check

- Standard R15 body + accessories only: 15 R15 joints and 16 R15 parts; no body rig is modelled.
- Real manhwa titles stay plain text: nothing added by this work.
- Free packs only, no PvP: unchanged; no balance, price, speed or save field is touched.
- Version labels `0.0.0`: no `GameConfig.Version`, changelog or settings label is changed.
- `Place1.rbxl`, `publish.mjs`, `.env` and `bin/` are not touched or synced.

---

## 6. What was and was not checked

Checked headless: `lune run animv81/animv81_tests.luau` (35 passed), `lune run animv81/animv81_stage2_tests.luau` (30 passed), `lune run animv81/animv81_stage3_tests.luau` (26 passed), `lune run animv81/animv81_stage4_tests.luau` (24 passed, 115 total), `lune run animv81/export_rbxmx.luau` (16 clips), `python3 devtools/animv81/render_strips.py`, and a look at all six new contact sheets.

Not checked: live Animator playback in Roblox, blending between sprint/land/dash states, the real dash and slide motion timing driven by `MovementClient`, the wall run tilt and wall-arm reach (z-axis, not visible in the side-view sheets; checked by tests only), accessory follow-through on the player avatar, and the actual upload (no asset ids exist yet). Manual step: place owner uploads the six `.rbxmx` clips, then checks on phone there.

---

## 7. Apply commands for the publisher (from repo root, after sync)

```sh
# 1. Tests (no place change)
cd devtools
lune run animv81/animv81_tests.luau
lune run animv81/animv81_stage2_tests.luau
lune run animv81/animv81_stage3_tests.luau
lune run animv81/animv81_stage4_tests.luau
# 2. Build upload-ready KeyframeSequence .rbxmx files from the Luau data (no Studio).
#    Writes all sixteen clips into animv81/out/rbxmx/
lune run animv81/export_rbxmx.luau
# 3. Upload the six player files to group 5809182 as Animation assets:
#    animv81/out/rbxmx/player_sprint_heavy_v81.rbxmx
#    animv81/out/rbxmx/player_slide_heavy_v81.rbxmx
#    animv81/out/rbxmx/player_dodge_heavy_v81.rbxmx
#    animv81/out/rbxmx/player_wall_run_v81.rbxmx
#    animv81/out/rbxmx/player_land_heavy_v81.rbxmx
#    animv81/out/rbxmx/player_double_jump_v81.rbxmx
#    (same Open Cloud upload flow as anim/upload_animations.mjs; keep the ids in the stage 4 id table).
# 4. Place owner only:
#    - PlayerAnimLogic.States: point each state at its heavy clip and add the ids to PlayerAnimLogic.Clips:
#      sprint -> player_sprint_heavy_v81 (length 0.667, loop true, naturalSpeed 16, slowMode true)
#      slide  -> player_slide_heavy_v81  (length 0.733, loop false, naturalSpeed nil)
#      dodge  -> player_dodge_heavy_v81  (length 0.800, loop false, naturalSpeed nil)
#      wallrun -> player_wall_run_v81    (length 0.667, loop true, naturalSpeed 12)
#      doublejump -> player_double_jump_v81 (length 0.667, loop false, naturalSpeed nil)
#      land   -> player_land_heavy_v81   (length 0.867, loop false, naturalSpeed nil)
#      Keep the old names and stock ids as fallback until the new ids are live.
#    - AnimCatalog: add the six heavy clips to AnimCatalog.PlayerMovementClips with the same numbers.
#    - Client: load the six ids with AnimationPlayer.loadRig and play the sprint/wall-run loops with
#      AnimationPlayer.playPlayer(records, clip, groundSpeed, 1, fade); play slide/dodge/land/doublejump as
#      one shots (speed 1). The 0.50 s dash window is covered by the 0.733 s slide and 0.800 s dodge.
#    - Then: lune run extract_scripts.luau && ./verify.sh && node publish.mjs
```

## 8. What only Azm can check on his phone

1. Sprint feels heavier: longer stride, deeper forward lean, feet do not slide at 24 studs/s.
2. Slide covers the whole 0.50 s dash and reads low with one leg tucked under; the exit back to running is clean.
3. Dodge covers the whole dash with weight on the shoulder, no snap at the end.
4. Wall run tilts toward the wall and the left arm stays on the wall.
5. Landing after a high fall dips hard and rises slowly into the idle stance; a short hop still uses the same clip and is covered by the 0.18 s landing dip.
6. Double jump reads: tuck, then extend.
