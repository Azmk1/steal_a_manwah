# R15 character animations

Nine custom clips for the shared standard R15 skeleton, authored headless in Blender 4.5 at 30 fps.
One clip works on every unit (55 units, scale 1.0) and every guardian (6 guardians, scale 1.4).
Nothing here edits or publishes `Place1.rbxl`.

## Clips

| Clip | Length | Loop | Priority | Rig | Use |
| --- | --- | --- | --- | --- | --- |
| `idle_breathe` | 2.0 s | yes | Idle | unit | Soft breathing sway with a small head turn. |
| `idle_look` | 3.0 s | yes | Idle | unit | Glances left, right, then back to centre. |
| `walk_bouncy` | 1.0 s | yes | Movement | unit | Confident walk with more shoulder movement than the stock walk (3.2 studs/s). |
| `run_fast` | 0.7 s | yes | Movement | unit | Forward-leaning sprint with strong arm drive and a flight phase (8.0 studs/s). |
| `celebrate` | 2.2 s | no | Action | unit | Rare+ hatch one-shot: arms up, small hop, settle. |
| `carry_card` | 1.0 s | yes | Movement | unit | Holds the card in front of the chest with both hands while walking (3.0 studs/s). |
| `struggle_pull` | 1.5 s | yes | Action | unit | Leans back and tugs a buried card out of the ground, feet planted. |
| `guardian_roar` | 1.8 s | no | Action | guardian | Wake-up roar one-shot: crouch, chest out, arms wide, head back, settle. |
| `guardian_carry` | 1.0 s | yes | Movement | guardian | Heavy walk with the card held low (3.08 studs/s). |

The uploaded Animation asset ids are in `../animation_ids.json` (with length, loop flag, use and
moderation state) and in `../ServerStorage/AnimCatalog.lua` for in-game use.

## Files

- `r15_kin.py`: R15 rest tables, FK, two-bone sagittal leg IK, gait foot cycle, OBB separation-axis collision test.
- `r15_pose_specs.py`: pose functions for the nine clips.
- `check_poses.py`: pure-Python per-frame self-check. Fails on joint limit or hinge direction, IK reach, loop/one-shot closure, foot below ground or sliding, stance speed mismatch, hand/lower-arm penetration, bad hop.
- `build_animations.py`: Blender builder. Poses data-driven poses on the R15 armature, bakes real Actions, samples the evaluated rig, cross-checks against the pure-Python FK, writes `clips/*.clips.json`, saves `out/animations.blend`, renders the front/side previews and contact sheets, writes `out/build_summary.json`.
- `clips/unit_animations.clips.json`, `clips/guardian_animations.clips.json`: generated 30 fps armature-space keyframes (16 R15 parts per frame).
- `upload_animations.mjs`: converts each clip to a KeyframeSequence `.rbxmx`, uploads it as an Animation asset to group 5809182 with the Open Cloud Assets API, and writes `../animation_ids.json`. Idempotent: existing ids are skipped unless `--force`.
- `../ServerStorage/AnimCatalog.lua`: pure ModuleScript mapping clip names to ids, loop flags, lengths, priorities, use and helpers (`get`, `assetId`, `numericId`, `isLoop`, `length`, `names`, `Groups`) for one `require`.
- `../devtools/anim/AnimClipCheck.luau`, `../devtools/anim/validate_clips.luau`: validation module and CLI. Checks joint names against the R15 set, reports rotations past the sane limits, checks loop closure, `.rbxmx` Pose names/rotations, `animation_ids.json`, and with `--ids` the uploaded asset metadata.
- `../devtools/tests/animation_tests.luau`: Lune tests for the catalog and clip checks, wired into `devtools/verify.sh`.
- `../previews/<clip>/`: front and side stills at three key frames plus `contact.png` (3 columns, front above side).

## Sane joint limits

Degrees, shared by `check_poses.py` and `AnimClipCheck.luau`:
Root 35, Waist 45, Neck 60, Shoulders 175, Elbows 150, Wrists 70, Hips 125, Knees 150, Ankles 60.

## Rebuild and check

Run from the repo root:

```bash
python3 anim/check_poses.py
./blender/blender --background --factory-startup --python-exit-code 1 --python anim/build_animations.py
node anim/upload_animations.mjs --dry-run
node anim/upload_animations.mjs            # needs ROBLOX_API_KEY in the environment
cd devtools && ./verify.sh
lune run anim/validate_clips.luau --ids    # needs ROBLOX_API_KEY for --ids
```

`anim/out/` (blend, rbxmx, build summary) is ignored; rebuild it with the commands above.

## Wiring in Studio

`require(ServerStorage.AnimCatalog)` gives every clip's `assetId` (`rbxassetid://<id>`), `loop`,
`length`, `priority` and `use`. On a rig's `Animator`, load an `Animation` with that `AnimationId`,
set `track.Priority = Enum.AnimationPriority[clip.priority]`, play loops with `track.Looped = clip.loop`
and set `track:AdjustSpeed(speed / clip.naturalSpeed)` only for the gait loops (`naturalSpeed` already includes the guardian 1.4x scale).
The rigs already have standard R15 C0/C1 values at both scales, so no joint changes are needed.

## What was and was not checked

Checked headless: every frame of every clip against R15 joint names, limits, hinge direction, foot
plant/stance speed, hand collision, loop closure; Blender-evaluated rig against the pure-Python FK;
uploaded asset ids, asset type, display name and moderation state through the Open Cloud metadata API.

Not checked without Studio: in-engine playback on the real unit/guardian models, Animator blending
between clips, root motion/attachment offsets on the rigs, and the uploaded assets' internal
keyframes (the Open Cloud API does not return Animation asset content).
