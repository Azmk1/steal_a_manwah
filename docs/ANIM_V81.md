# Unit Animation Polish - ANIM_V81 (models and design only)

Scope: 55 hatched characters (units) and 6 guardians. Standard Roblox R15 body plus welded accessories only; no body rig is modelled. Real manhwa titles stay plain text. Free packs only. No PvP. Version label stays `0.0.0` - this document and the files it lists are not a release.

This work does **not** edit `Place1.rbxl`, does **not** run `publish.mjs` and does **not** touch the live place. Another chat owns the place. The publisher applies the stage files later.

Status: Stage 1 is applied and published in 0.85.0 (Roblox v80): uploaded to group 5809182 and mapped on all 55 units (`idle_heavy_v81` -> idle, `walk_heavy_v81` -> walk). Stage 2 is built (clips, player module, tests, previews) and is not applied yet. Stage 3 is planned here only.

---

## 0. Audit of the animations in 0.83.0 (Roblox v78)

Source: `ServerStorage/AnimCatalog.lua`, `animation_ids.json`, `anim/clips/*.clips.json`, `devtools/extracted/ReplicatedStorage.R15AnimClips.luau`, `ServerScriptService.HatchServer.luau`, `ServerScriptService.GameServer.luau`.

15 custom R15 tracks exist. Every one is authored in Blender at 30 fps and uploaded to group `5809182`.

### 0.1 Unit and guardian tracks (9 shared clips)

| Clip | Length | Frames | Loop | Priority | Natural speed | Used for | Who plays it |
| --- | ---: | ---: | --- | --- | ---: | --- | --- |
| `idle_breathe` | 2.0 s | 60 | yes | Idle | - | Standing idle, soft breath sway + small head turn | Every unit (55), alternates with `idle_look` |
| `idle_look` | 3.0 s | 90 | yes | Idle | - | Standing idle, glance left/right/centre | Every unit (55), alternates with `idle_breathe` |
| `walk_bouncy` | 1.0 s | 30 | yes | Movement | 3.2 | Unit walk + guardian returning walk | Every unit (55); guardians via `AnimCatalog.guardianClipFor("returning")` |
| `run_fast` | 0.7 s | 21 | yes | Movement | 8.0 | Unit run; guardian chase and overdrive | Every unit (55); every guardian (6) |
| `celebrate` | 2.2 s | 66 | no | Action | - | Rare+ hatch one-shot: arms up, small hop, settle | Every unit (55) with `celebrateUntil` |
| `carry_card` | 1.0 s | 30 | yes | Movement | 3.0 | Carry walk with the card at the chest | Every unit (55); player avatar |
| `struggle_pull` | 1.5 s | 45 | yes | Action | - | Pull a buried card out of the ground | Player avatar; also loaded on units |
| `guardian_roar` | 1.8 s | 54 | no | Action | - | Guardian wake-up roar: crouch, chest out, arms wide | Every guardian (6), `waking` state |
| `guardian_carry` | 1.0 s | 30 | yes | Movement | 3.08 | Guardian heavy walk with card held low | Every guardian (6), `returning` + card |

Stock Roblox R15 clips `idle` 507766666, `walk` 507777826 and `run` 507767714 stay as fallback when a custom track is not loaded.

### 0.2 Player avatar tracks (6 clips, not units)

| Clip | Length | Frames | Loop | Priority | Used for |
| --- | ---: | ---: | --- | --- | --- |
| `player_sprint` | 0.5 s | 15 | yes | Action | Player sprint loop |
| `player_slide` | 0.6 s | 18 | yes | Action | Player slide loop |
| `player_dodge_roll` | 0.4 s | 12 | no | Action | Player dodge roll one-shot |
| `player_wall_run` | 0.5 s | 15 | yes | Action | Player wall-run loop |
| `player_double_jump` | 0.4 s | 12 | no | Action | Player double jump one-shot |
| `player_land` | 0.4 s | 12 | no | Action | Player landing recovery one-shot |

`struggle_pull` and `carry_card` are also loaded on the player avatar (2 clips, `AnimCatalog.PlayerClips`).

### 0.3 What is reused for every character

- All **55 units** load the same 7 tracks: `idle_breathe`, `idle_look`, `walk_bouncy`, `run_fast`, `celebrate`, `carry_card`, `struggle_pull` (`AnimCatalog.UnitClips`). No unit has its own clip, speed, length or weight.
- All **6 guardians** load the same 3 tracks: `run_fast`, `guardian_roar`, `guardian_carry` (`AnimCatalog.GuardianClips`), at scale 1.4. Per-guardian manifest entries (`roar.clip`, `chase.clip`, `carry.clip`) all point at these same three clips (`R15_ACCESSORIES_V78.md`).
- Idle is a 2 s / 3 s alternation for all units. Walk is the same 1.0 s, 30-frame, 3.2 studs/s bouncy cycle for a small unit and a huge guardian alike.

### 0.4 Why the motion reads stiff and light

1. **One motion for every body type.** A 0.8-stud card seller and an 11.5-stud guardian use the same cadence and amplitudes. Nothing carries weight: no drop on contact, no settle after a step, no slow push-off.
2. **Constant-amplitude sine loops.** `idle_breathe` and `walk_bouncy` are pure `sin/cos` curves (breath amplitude about 2 degrees on the chest, walk arm swing 38 degrees, vertical bob about 0.125 studs). Nothing eases in or out, so the body never "hits" a pose or "holds" one.
3. **No beat structure.** The only keyed beat clips are `celebrate` (9 keys) and `guardian_roar` (8 keys). Idle and walk have no contact/down/passing/up poses.
4. **Unity easing everywhere.** The old `.rbxmx` output writes `EasingStyle 0` (Linear) on every Pose. All softening had to come from the formula itself.
5. **Idle never settles.** `idle_breathe` floats up and down by 0.035 studs; there is no weight drop, no head turn held, no difference between "standing alert" and "standing bored".
6. **Arms and torso do not oppose.** `walk_bouncy` uses a large 16 degree upper-torso yaw against a 38 degree arm swing; on heavy characters it reads as a hop, not a stride.
7. **Hatch celebration is one small hop.** `celebrate` is 2.2 s for every rarity and every unit size, so 55 characters share one flat reaction.

---

## 1. Stage plan

Three stages, in order. Each stage owns its clip names, its data files and its tests. No stage edits `Place1.rbxl`; the publisher applies the committed files later.

### Stage 1 - Idle and walk for all characters (built now)

- **Clips:** `idle_heavy_v81` (30 frames, 30 fps = 1.0 s loop), `walk_heavy_v81` (24 frames, 30 fps = 0.8 s loop, 2 steps).
- **Data:** `devtools/animv81/anim_v81_clips.luau` (Luau tables, 15 exact R15 joint names, root offset).
- **Player:** `devtools/animv81/AnimationPlayer.luau` (`new(Clips)` -> sample / validate / toRbxmx / buildKeyframeSequence / prepareRig / loadRig / play / stopAll).
- **Route:** the publisher uploads the two clips from the `.rbxmx` output, then swaps the R15 unit mapping `idle_breathe|idle_look -> idle_heavy_v81` and `walk_bouncy -> walk_heavy_v81` in `AnimCatalog.unitClipFor` (stock fallback stays). Existing clip names stay for old references until stage 2.
- **Why it fixes the stiffness:** slow deep breath with an eased settle, low stance, a real contact/down/passing/up walk with a fast drop (QuadIn), slow push-off (QuadOut), 0.14-stud root drop and opposite arm/leg swing.

#### Stage 1 clip details

| Clip | Frames | Length | Loop | Priority | Natural speed | Rig | Use |
| --- | ---: | ---: | --- | --- | ---: | --- | --- |
| `idle_heavy_v81` | 30 | 1.0 s | yes | Idle | - | unit | Every unit standing loop |
| `walk_heavy_v81` | 24 | 0.8 s | yes | Movement | 2.6 | unit | Every unit walk / guardian walk |

**`idle_heavy_v81` key poses** (frame: pose):

| Frame | Easing into this pose | Root y | Key joints (degrees) | Read |
| ---: | --- | ---: | --- | --- |
| 0 | SineInOut | -0.03 | Waist 4, Neck -3, Shoulders 3 / z -3..3, Elbows 14, Knees -2, Ankles 2 | Low resting stance, slight hunch |
| 7 | SineInOut | -0.015 | Waist 2, Neck -4 / y 2, Shoulders 1 / z -4..4, Elbows 12, Knees -1 | Inhale starts, chest opens, head starts to turn |
| 15 | SineOut | -0.01 | Waist 1, Neck -5 / y 4, Shoulders 0 / z -5..5, Elbows 11 | Peak inhale, chest out, head turned 4 degrees |
| 22 | SineInOut | -0.055 | Waist 6, Neck -1 / y 0, Shoulders 5 / z -2..2, Elbows 17, Knees -3, Ankles 3 | Exhale, weight drops, shoulders roll forward |
| 30 | SineInOut | -0.03 | Same as frame 0 | Seamless loop |

**`walk_heavy_v81` key poses** (left foot leads first half, right foot mirrors it):

| Frame | Easing into this pose | Root y | Left leg (Hip/Knee/Ankle) | Right leg (Hip/Knee/Ankle) | Arms (L / R shoulder rx, elbow) | Torso (Waist rx/ry, Neck rx/ry) |
| ---: | --- | ---: | --- | --- | --- | --- |
| 0 | Linear | -0.06 | 24 / -6 / 8 | -18 / -14 / -14 | -24 (18) / 24 (30) | 6 / -4, -4 / 4 |
| 3 | QuadIn | -0.14 | 18 / -26 / 0 | -24 / -28 / -20 | -14 (16) / 14 (26) | 8 / -2, -5 / 2 |
| 6 | QuadOut | -0.04 | 2 / -6 / 0 | 8 / -42 / -8 | 0 (18) / 0 (18) | 6 / 0, -4 / 0 |
| 9 | SineInOut | 0.00 | -12 / -8 / -14 | 20 / -18 / 6 | 14 (24) / -14 (16) | 5 / 3, -4 / -2 |
| 12 | Linear | -0.06 | -18 / -14 / -14 | 24 / -6 / 8 | 24 (30) / -24 (18) | 6 / 4, -4 / -4 |
| 15 | QuadIn | -0.14 | -24 / -28 / -20 | 18 / -26 / 0 | 14 (26) / -14 (16) | 8 / 2, -5 / -2 |
| 18 | QuadOut | -0.04 | 8 / -42 / -8 | 2 / -6 / 0 | 0 (18) / 0 (18) | 6 / 0, -4 / 0 |
| 21 | SineInOut | 0.00 | 20 / -18 / 6 | -12 / -8 / -14 | -14 (16) / 14 (24) | 5 / -3, -4 / 2 |
| 24 | Linear | -0.06 | 24 / -6 / 8 | -18 / -14 / -14 | -24 (18) / 24 (30) | 6 / -4, -4 / 4 |

Shoulder z stays -5 (left) / +5 (right) through the walk; wrists stay at -6. Root rx 2..4 leans the body forward.
Every source key is sampled to a keyframe on every frame 0..N. Roblox `KeyframeSequence` Pose easing only offers Linear, Constant, Elastic, Cubic, Bounce, CubicV2, so the eased curve is baked into the 30/24 sampled frames and every Pose is written as Linear.

#### Stage 1 checks (code)

`cd devtools && lune run animv81/animv81_tests.luau` - **35 tests** in `devtools/animv81/animv81_tests.luau`:

- clip metadata: names, order, 30 fps, frame counts, seconds, loop/priority/rig/natural speed;
- data: sorted key poses, exact R15 joint set (15), no missing limb, unknown joint, joint limits, easing names valid and easing curves hit 0 and 1;
- sampling: frames + 1 keyframes, times sorted and spaced 1/30 s, loop point matches (frame N == frame 0), every sampled frame has all 15 joints, QuadIn ease check, weight drop (walk <= -0.12 studs, idle >= -0.06), opposite arm/leg swing, frame 12 mirrors frame 0;
- validation: both clips pass; a broken clip reports missing limb, over-limit angle, unknown joint and bad easing;
- `.rbxmx`: KeyframeSequence root, Loop, Priority token, 31 / 25 Keyframes, 16 Poses each, Pose names are R15 parts (never joint names), no missing part, first/last Keyframe match, orthogonal rotations inside joint limits, Euler math equals `CFrame.Angles`;
- Roblox instance: `buildKeyframeSequence` builds KeyframeSequence with 31 Keyframes and 16 Poses;
- R15 rig load: a real R15 rig (16 parts + 15 Motor6D + Humanoid + Animator, built with `@lune/roblox`) passes `rigIssues`; both clips load through `prepareRig` onto the rig's Animator with the right AnimationId; `loadRig` creates a missing Animator; missing joint / missing part / missing asset id / unknown clip are rejected with named errors; `play` and `stopAll` stop the previous track and retune loops; source check: one `animator:LoadAnimation` call, no legacy Humanoid loader, no invented asset ids;
- previews: both contact sheets exist.

Preview strips: `promo/anim_v81/idle_heavy_v81_contact.png` and `promo/anim_v81/walk_heavy_v81_contact.png` (side view, forward to the right, 4 x 2, 8 frames each). Rebuild with `lune run animv81/export_poses.luau` then `python3 devtools/animv81/render_strips.py`.

#### Stage 1 apply command for the publisher (from repo root, after sync)

```sh
# 1. Tests (no place change)
cd devtools && lune run animv81/animv81_tests.luau
# 2. Build the two upload-ready KeyframeSequence .rbxmx files from the Luau data (no Studio)
lune run animv81/export_rbxmx.luau
#    -> animv81/out/rbxmx/idle_heavy_v81.rbxmx and walk_heavy_v81.rbxmx
# 3. Upload them as Animation assets to group 5809182 with the repo uploader (dry run first), then add the two ids
#    to the stage 1 asset id table the place owner builds (same flow as anim/upload_animations.mjs).
# 4. Place owner only: wire idle_heavy_v81 / walk_heavy_v81 in AnimCatalog.unitClipFor and the unit playback
#    (HatchServer + GameServer use R15AnimClips.play with the Animator, Looped, Priority, fade 0.25 / 0.1),
#    then: lune run extract_scripts.luau && ./verify.sh && node publish.mjs
```

Stage 1 uploaded asset ids (recorded in `devtools/animv81/asset_ids.json`, both Approved in group 5809182, display names `idle_heavy_v81` and `walk_heavy_v81`):

| Clip | Asset id | AnimationId |
| --- | ---: | --- |
| `idle_heavy_v81` | 95335671051802 | `rbxassetid://95335671051802` |
| `walk_heavy_v81` | 94184246698900 | `rbxassetid://94184246698900` |

0.85.0 wiring: `devtools/animv81/apply_version_v85.luau` plus `devtools/animv81/apply_animv81.luau` write `ServerStorage.AnimCatalog` (both clips, `unitClipFor` idle -> `idle_heavy_v81` and walk -> `walk_heavy_v81`, 9 unit clips loaded) and the `ServerScriptService.HatchServer` idle guard. `R15AnimClips` loads tracks through `animator:LoadAnimation`; the stock R15 idle/walk/run clips stay as fallback when a custom track is missing. The uploader is `node devtools/animv81/upload_animv81.mjs` (skips any clip already in `asset_ids.json`).

### Stage 2 - Hatch and celebrate poses (built)

- **Clips (all R15 units share the same 4 tracks, same as stage 1):**

| Clip | Frames | Length | Loop | Priority | Natural speed | Rig | Use |
| --- | ---: | ---: | --- | --- | ---: | --- | --- |
| `hatch_pop_v81` | 36 | 1.2 s | no | Action | - | unit | Pack bursts and the unit rises: crouch, burst up, apex, fall toward landing |
| `hatch_land_v81` | 20 | 0.667 s | no | Action | - | unit | Touch down, small squash, look up, settle to the `idle_heavy_v81` start pose |
| `celebrate_v81` | 48 | 1.6 s | no | Action | - | unit | Rare+ hatch celebration: dip, arms up, weight shift left and right, settle |
| `carry_card_v81` | 30 | 1.0 s | yes | Movement | 2.4 | unit | Card held at chest height with both hands while walking heavy |

- **Hatch chain:** `AnimV81Clips.HatchChain = { "hatch_pop_v81", "hatch_land_v81" }` (56 frames = 1.867 s total, then `idle_heavy_v81`). `AnimationPlayer.startChain` plays `hatch_pop_v81`; `advanceChain` plays `hatch_land_v81`; the next call returns nil. Hook `track.Completed` to `advanceChain` in the place. The last frame of the chain equals frame 0 of `idle_heavy_v81`, so the unit blends into idle with no jump.

**Key poses**

| Clip | Keys (frame: pose, easing into the pose) |
| --- | --- |
| `hatch_pop_v81` | f0 crouch tuck (Root y -0.24, Waist 10, shoulders 34 / elbows 95, hips 18 / knees -38) Linear; f4 deepest compress (Root -0.28, Waist 12, elbows 108) QuadIn; f10 burst up (Root +0.12, Waist -5, shoulders 120 / rz -22, knees -6, ankles -14) CubicOut; f16 apex (Root +0.30, Waist -6, Neck -8, shoulders 148 / rz -16) SineOut; f22 fall start (Root +0.22, shoulders 100) QuadIn; f28 falling (Root +0.16, shoulders 60) Linear; f36 pre-touch (Root +0.10, shoulders 44, elbows 38, hips 10, knees -20) Linear |
| `hatch_land_v81` | f0 pre-touch (= pop f36) Linear; f5 contact (Root -0.02, Waist 8, knees -34) QuadIn; f8 squash (Root -0.22, Waist 11, shoulders 14 / rz -10, elbows 46, hips 24 / knees -50) QuadOut; f13 recover (Root -0.06, Neck -14) SineInOut; f17 look up hold (Root -0.03, Neck -16) SineOut; f20 neutral (= `idle_heavy_v81` f0) SineInOut |
| `celebrate_v81` | f0 neutral Linear; f4 dip (Root -0.10, Waist 7, shoulders -6 / elbows 22) QuadIn; f9 arms up snap (Root +0.02, shoulders 140 / rz -14, Neck -10) CubicOut; f14 peak (Root +0.06, Waist -4, shoulders 152 / rz -10, Neck -12 / y 3) SineOut; f20 weight shift left (Waist rx 2 / y 5 / z 5, left arm 140, right arm 128) SineInOut; f26 pump (Waist -2 / y -3, left arm 156, right arm 120) SineInOut; f32 weight shift right (Waist 2 / y -5 / z -5, left arm 128, right arm 140) SineInOut; f38 arms lower (shoulders 60) QuadIn; f43 settle SineInOut; f48 neutral SineInOut |
| `carry_card_v81` | f0 L contact (Root -0.05, shoulders 44/40, rz +14/-14 inward, elbows 90/94) Linear; f4 down L (Root -0.10, Waist 7) QuadIn; f7 passing (Root -0.03) QuadOut; f11 up (Root -0.01) SineInOut; f15 R contact (mirror) Linear; f19 down R QuadIn; f22 passing R QuadOut; f26 up R SineInOut; f30 = f0 Linear |

Wrists stay at -14 (card grip) and both shoulders stay raised forward at 40..44 degrees with elbows bent 90..94 degrees, so the card stays at chest height on every frame.

**Rarity variation (same clips for all 55 units)**

`AnimV81Clips.Variation` holds one small profile per card rarity (read from the unit's card / accessory set): `headTiltDeg`, `armSwingScale`, `cadenceScale`, `phaseFrames`.

| Rarity | Head tilt (Neck.z) | Arm swing scale | Cadence scale | Loop phase frames |
| --- | ---: | ---: | ---: | ---: |
| Common | 0.0 | 0.95 | 1.00 | 0 |
| Rare | 2.5 | 1.00 | 1.00 | 1 |
| Epic | 4.5 | 1.04 | 1.02 | 2 |
| Legendary | 6.5 | 1.08 | 1.04 | 3 |
| Mythic | 8.5 | 1.12 | 1.06 | 4 |

Safe limits: `MaxHeadTiltDeg 9`, arm swing scale 0.90..1.12, cadence 0.94..1.06, phase 0..4 frames, seed jitter 2 percent. `AnimationPlayer.variationFor` clamps every value, unknown or nil rarity falls back to Common, and baked poses clamp Neck to 60 degrees and shoulders to 175 degrees.

How the runtime applies it (no extra uploads):
- `AnimationPlayer.applyRigVariation(model, rarity, direction)` tilts the Head by rotating the rig's Neck Motor6D C0 once at spawn (Animator writes Transform, so the C0 offset stays for every clip; welded accessories follow). `clearRigVariation(model)` restores the base C0.
- `AnimationPlayer.playWithVariation(records, clip, rarity, unitKey, groundSpeed, rigScale, fade)` plays the shared track with cadence `base * cadenceScale * seed jitter` and a loop phase offset `(phaseFrames + seed * (1 + phaseFrames)) / 30` seconds for loops, so units of the same rarity do not move in sync. `unitKey` is the unit card id (deterministic `unitSeed`, 0..1).
- `samplePose / sampleClip / poseParts / toRbxmx / buildKeyframeSequence` take an optional `rarity` to bake the same variation into a sampled pose (tests use this; the uploaded clips stay neutral).

**Code checks (new file `devtools/animv81/animv81_stage2_tests.luau`, 30 tests; stage 1 file still 35 tests, total 65)**

- clip data: 4 clips in order on the one clip set, frame counts 36 / 20 / 48 / 30 and lengths, loop flags, priority, rig, natural speed, version label 0.0.0;
- keys: sorted, start/end bounds, 15 exact R15 joints per key pose, sampled limbs and limits on every frame, validation passes, easing names known and at least 2 eased segments per clip;
- hatch chain: `HatchChain` order, `nextChainClip`, `chainFrames` = 56, pop last frame equals land first frame, land last frame equals `idle_heavy_v81` first frame, pop apex >= 0.25 studs and crouch >= -0.28, land squash <= -0.15 between contact and recover with Neck look-up <= -10, `startChain` / `advanceChain` play pop then land then stop with the Action fade (0.10 s);
- celebrate: one-shot returns to its first pose, arms reach >= 140 degrees within the 175 limit, weight shifts to both sides, root arc stays small;
- carry: loop closes at frame 30, both hands hold the card (shoulders >= 30, elbows >= 75, inward rz) on every frame, QuadIn easing after contact, legs alternate at frames 0 and 15;
- variation: 5 rarities inside the safe amplitude, Common < Mythic, nil/unknown fall back to Common, baked poses change Neck tilt and shoulder swing and stay inside limits, `unitSeed` deterministic and in range, playback plan cadence/phase (0 phase for one-shots), `applyRigVariation` rotates Neck.C0 and `clearRigVariation` restores the base, `playWithVariation` sets loop phase, uses cadence speed and stops the other track;
- `.rbxmx` + rig: 37 / 21 / 49 / 31 Keyframes x 16 R15 part poses, Loop and Priority tokens, deterministic output, every clip loads on a real R15 rig Animator in Lune, missing asset id rejected, 4 contact sheets exist.

Previews: `promo/anim_v81/hatch_pop_v81_contact.png`, `hatch_land_v81_contact.png`, `celebrate_v81_contact.png`, `carry_card_v81_contact.png` (side view, forward to the right, 4 x 2, 8 frames each). Rebuild all six sheets with `cd devtools && lune run animv81/export_poses.luau && cd .. && python3 devtools/animv81/render_strips.py`.

#### Stage 2 apply commands for the publisher (from repo root, after sync)

```sh
# 1. Tests (no place change)
cd devtools
lune run animv81/animv81_tests.luau
lune run animv81/animv81_stage2_tests.luau
# 2. Build upload-ready KeyframeSequence .rbxmx files from the Luau data (no Studio).
#    Writes all six clips: idle_heavy_v81, walk_heavy_v81, hatch_pop_v81, hatch_land_v81, celebrate_v81, carry_card_v81
lune run animv81/export_rbxmx.luau
# 3. Upload the four new files in animv81/out/rbxmx/ to group 5809182 as Animation assets:
#    hatch_pop_v81.rbxmx, hatch_land_v81.rbxmx, celebrate_v81.rbxmx, carry_card_v81.rbxmx
#    (same Open Cloud upload flow as anim/upload_animations.mjs; keep the returned ids in the stage 2 id table).
# 4. Place owner only:
#    - AnimCatalog.unitClipFor: hatch -> hatch_pop_v81, celebrate -> celebrate_v81, carry -> carry_card_v81
#      (keep the old celebrate / carry_card clips as fallback until the new ids are live).
#    - Unit spawn (HatchServer): attach the stage 2 ids with R15AnimClips.load, call
#      AnimationPlayer.applyRigVariation(unitModel, card.rarity, direction) once,
#      play the hatch with AnimationPlayer.startChain(records, "HatchChain", card.rarity, card.id)
#      and hook each track.Completed to AnimationPlayer.advanceChain(records, state).
#    - Loops: AnimationPlayer.playWithVariation(records, clipName, card.rarity, card.id, groundSpeed, scale, fade).
#    - Then: lune run extract_scripts.luau && ./verify.sh && node publish.mjs
```

### Stage 3 - Guardian wake and chase (planned)

- **Clips:** `guardian_wake_v81` (60 frames, 2.0 s, one-shot, Action) and `guardian_chase_v81` (20 frames, 0.667 s, loop, Movement, natural speed 5.6 at scale 1.4). Works on the 6 guardian R15 rigs (scale 1.9..2.1, welded accessories follow the hosts).
- **Key poses:** `guardian_wake_v81` - f0 sleeping slump (Root y -0.10, Waist 10, Neck 8), f10 shudder (small 2 degree tremor on Head/arms), f20 rise (Root -0.04, Waist 2), f28 chest out (Root -0.02, Waist -4, Neck -14 back), f36 peak roar (arms wide: shoulder rx 6, rz -78 / +78, elbows 18, Root -0.01), f48 settle (Root -0.06, shoulders rz 30), f60 neutral. `guardian_chase_v81` - f0 left contact (Root -0.08, Waist 8 forward), f3 down (Root -0.16, QuadIn), f6 passing (Root -0.05), f10 right contact, f13 down, f16 passing, f20 loop; arm drive 34 degrees, torso yaw 10 degrees.
- **Easing:** `SineIn` fill up to the raise, `CubicOut` on the chest-out snap, `QuadIn` on the drop after contact, `QuadOut` on the push, `SineInOut` on hold/settle.
- **Code checks:** extend the harness: guardian clip frame counts, loop closure for chase, wake returns to first neutral pose, one-shot wake holds the peak for at least 8 frames, shoulder rz within 175 limit, Root y never positive during chase, `rigIssues` passes on the guardian 16-part R15 rig at scale 1.9 and 2.1 (accessory parts under any host are ignored), rbxmx 61 / 21 Keyframes, preview strips for wake (8 frames) and chase (8 frames).
- **Apply:** place owner only - upload the two clips, point `AnimCatalog.guardianClipFor("waking")` to `guardian_wake_v81` and `chasing|overdrive` to `guardian_chase_v81`, keep `guardian_carry` and `run_fast` as fallback, then run the same extract / verify / publish flow.

---

## 2. Locked rules check

- Standard R15 body + accessories only: clips use the 15 R15 joints and 16 R15 parts; no body rig is modelled.
- Real manhwa titles stay plain text: no art or titles added by this work.
- Free packs only, no PvP: unchanged; no balance, price or save field is touched.
- Version labels `0.0.0`: no `GameConfig.Version`, changelog or settings label is changed.
- `Place1.rbxl`, `publish.mjs`, `.env` and `bin/` are not touched or synced.

## 3. What was and was not checked

Checked headless: `lune run animv81/animv81_tests.luau` (35 passed), `lune run animv81/animv81_stage2_tests.luau` (30 passed, 65 total), `lune run animv81/export_rbxmx.luau`, `lune run animv81/export_poses.luau`, `python3 devtools/animv81/render_strips.py`, and a look at all six contact sheets.

Not checked: live Animator playback in Roblox, blending between clips, the hatch chain driven by real `track.Completed` events, Neck.C0 head tilt with live accessories, accessory follow-through on the welded guardian meshes, and the actual upload (no asset ids exist yet). Manual step: place owner uploads the `.rbxmx` clips, then checks on phone that hatch, celebrate, carry and walk play in order and that accessories stay attached.
