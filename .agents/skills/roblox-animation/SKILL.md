---
name: roblox-animation
description: Author, validate and wire R15 animation clips for Steal a Manhwa Pack. Use when adding or editing a unit, guardian or helper animation, changing AnimCatalog or animation_ids.json, fixing loop, pose or joint problems, or reviewing animation playback code.
---

# Roblox animation

Animation is authored as data (30 fps poses on the standard R15 skeleton), built headless in
Blender, checked by pure-Python pose rules, uploaded to group `5809182`, and wired through one
pure catalog. Every clip works on 55 units (scale 1.0) and 6 guardians (scale 1.4).

## When to use

- New or changed clip in `anim/` or `propkit/helper_anim.py`.
- Changing `ServerStorage/AnimCatalog.lua`, `animation_ids.json` or a manifest clip entry.
- Wiring `Animator:LoadAnimation`, priorities, loop flags, speed sync or keyframe markers.
- A stuck, sliding, snapping or silently missing animation.

## Inputs to read first

- Approved reference sheet or contact sheet (`.agents/skills/reference-sheet-first/SKILL.md`).
- `anim/README.md` (clips, joint limits, commands), `blender/r15_spec.py`,
  `docs/ROBLOX_PLAYBOOK.md` ART-5 to ART-7.
- `ServerStorage/AnimCatalog.lua` (one require for every clip id, loop, length, priority, use
  and `naturalSpeed`), `devtools/anim/AnimClipCheck.luau`, `devtools/anim/validate_clips.luau`.
- The rig module that will play the clip (`ServerStorage/Unit_*.lua`, `Guardian_*.lua`).

## Steps

1. Confirm the reference/contact sheet is approved. State clip name, length, loop, priority,
   rig (`unit` or `guardian`) and use.
2. Put pose data in `anim/r15_pose_specs.py` (helpers: `propkit/helper_anim.py`). Keep the
   standard R15 skeleton and joint names; never rename joints.
3. Run the pure-Python self-check: `python3 anim/check_poses.py`. It fails on joint limits,
   hinge direction, IK reach, loop/one-shot closure, feet below ground or sliding, stance speed
   mismatch, hand/lower-arm penetration and bad hops.
4. Build with Blender: `./blender/blender --background --factory-startup --python-exit-code 1 --python anim/build_animations.py`.
   It writes `anim/clips/*.clips.json`, `anim/out/animations.blend`, previews and contact
   sheets. Look at `previews/<clip>/contact.png` against the sheet before upload.
5. Validate: `cd devtools && lune run anim/validate_clips.luau` (add `--ids` with
   `ROBLOX_API_KEY` to check uploaded metadata).
6. Upload only when validated: `node anim/upload_animations.mjs --dry-run` first, then
   `node anim/upload_animations.mjs` (needs `ROBLOX_API_KEY` in the environment; idempotent,
   group `5809182`). It writes `animation_ids.json` and `ServerStorage/AnimCatalog.lua`.
7. Wire playback on the rig's `Animator`: `animator:LoadAnimation(anim)`, cache each track,
   set `Enum.AnimationPriority[clip.priority]`, `track.Looped = clip.loop`, and for the two gait
   loops only `track:AdjustSpeed(speed / clip.naturalSpeed)`. Fire gameplay events from
   keyframe markers, not `task.wait`. Free tracks on cleanup.
8. Extend or add checks in `devtools/tests/animation_tests.luau` (catalog completeness, ids,
   loop flags, priorities, clip checks). Run `cd devtools && ./verify.sh`.
9. Report: clip name, length, loop, priority, asset id, checks run, and what is still untested
   (in-engine playback, Animator blending, internal keyframes).

## Checks

- 30 fps; clip is either a seamless loop or a one-shot with a settled final pose.
- Every frame names only standard R15 joints and stays inside the sane limits: Root 35, Waist
  45, Neck 60, Shoulders 175, Elbows 150, Wrists 70, Hips 125, Knees 150, Ankles 60 (degrees).
- Feet stay at or above y = 0 for planted stances; speed matches the clip's natural gait speed
  (`walk_bouncy` 3.2 studs/s, `run_fast` 8.0, `carry_card` 3.0, `guardian_carry` 3.08).
- `check_poses.py`, `validate_clips.luau`, `animation_tests.luau` and `./verify.sh` pass.
- `animation_ids.json` and `AnimCatalog` agree: name, id, loop, length, priority, rig, use.
- Uploaded asset is `Approved`; no temporary Studio-only ids.
- Playback uses `Animator:LoadAnimation`, never `Humanoid:LoadAnimation`; tracks are cached;
  priorities are explicit; markers drive timing.
- Report states "not tested in Studio" with the exact next check.

## Common mistakes

- Using `Humanoid:LoadAnimation`; it is deprecated and can create a client-only Animator.
- Copying `RegisterKeyframeSequence` temporary ids that only load in Studio; live servers get
  silent no-ops. Upload real Animation assets instead.
- Calling `LoadAnimation` in a loop instead of caching tracks, or never stopping/freeing them.
- Wrong priority so an Idle clip masks an Action clip, or forgetting `Looped = false` on a
  one-shot.
- Hard-coded `task.wait` timing instead of keyframe markers; waits drift with speed and lag.
- Skipping `check_poses.py` or the contact-sheet look; numbers can pass while the pose is broken.
- Adding a clip to the pose file but not to the catalog, tests, manifest or `animation_ids.json`.
- Claiming in-engine playback was verified without Studio.
