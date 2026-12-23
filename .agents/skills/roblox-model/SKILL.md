---
name: roblox-model
description: Build, validate and upload headless Blender R15 models and prop-kit models for Steal a Manhwa Pack. Use when adding or fixing a unit, guardian, helper or static prop, changing a Blender spec, rebuilding GLBs, or updating asset ids and ServerStorage modules.
---

# Roblox model (headless Blender 4.5)

Models are built from one JSON spec in headless Blender (CPU Cycles, no GPU, no Studio), checked
against the spec, and uploaded to group `5809182` with the Open Cloud Assets API. `Place1.rbxl`
is not edited by this skill; the place owner inserts the result later.

## When to use

- New or changed character: 55 units (`p1-01` .. `p6-10`), 6 guardians (`g1` .. `g6`), or the
  3 helper rigs.
- New or changed static prop in `propkit/`: treadmill, rebirth altar, upgrade board, lamp post,
  manhwa stall.
- A spec-vs-model mismatch from `refsheets/MISMATCHES.md`.
- An upload id, manifest, `ServerStorage` module or fallback change.

## Inputs to read first

- Approved reference sheet for this asset (`.agents/skills/reference-sheet-first/SKILL.md`).
- `blender/README.md`, `blender/UNITS.md`, `blender/GUARDIANS.md`, `propkit/README.md`,
  `tools/unitpipe/README.md`.
- `blender/r15_spec.py` (the one source of R15 part sizes, C0/C1, heights and scale).
- The asset spec: `blender/specs/<id>.json`, `blender/guardians/specs/<gid>.json` or
  `propkit/specs/<key>.json`.
- `docs/ROBLOX_PLAYBOOK.md` ART-2 to ART-4, ART-9, ART-10 and PF-4.

## Steps

1. Confirm the reference sheet is approved. If the spec and sheet disagree, stop and ask.
2. Edit the spec JSON (and the builder only if the shape needs new geometry). Keep one shared
   grid and one palette. 1 Blender unit = 1 stud; 1 stud is about 28 cm.
3. Install Blender once in a fresh chat: `bash blender/install_blender.sh`.
4. Build one model:
   - Unit: `cd blender && ./blender --background --factory-startup --python-exit-code 1 --python build_unit.py -- --spec specs/<id>.json`
   - Guardian: `--python guardians/build_guardian.py -- --spec guardians/specs/<gid>.json`
   - Prop: `./blender --background --factory-startup --python-exit-code 1 --python propkit/build_prop.py -- --spec propkit/specs/<key>.json --samples 10`
   - Helper: `propkit/build_helper.py` with `propkit/specs/helper_<tier>.json`.
   - All models: `bash blender/build_all.sh` writes to `blender/units/<id>/`.
5. Validate the build with the kit checks: `tools/verify_glb.py`, `tools/verify_rig.py`,
   `tools/verify_clips.mjs` (or the prop-kit equivalents). Look at the preview image; a
   numeric pass with a broken pose is still a failure.
6. Upload only when the checks pass and the task owns uploads:
   `node tools/unitpipe/import_unit.mjs --r15 --glb <unit.glb> --clips <unit.clips.json> --name <name>`
   (props: without `--r15`). Secrets come from `ROBLOX_API_KEY` in the environment only. Record
   the new ids in `blender/r15_asset_ids.json`, `blender/guardians/asset_ids.json` or
   `asset_ids.json` (the single source of truth), then in `ServerStorage/` modules and
   `PropManifest.lua` / `UnitManifest.lua` as the task requires. Check the asset is
   `Approved` and `Active`.
7. Regenerate the sheet: `python3 refsheets/make_refsheet.py <id>`. Fix any spec mismatch.
8. Run the checks: `node tools/unitpipe/check_r15.mjs`, `node tools/unitpipe/check_spec_match.mjs`,
   then `cd devtools && ./verify.sh`. Place insertion stays with the place owner
   (`realunits/apply_real_units.luau`, `guardians/apply_guardians.luau`, `r15/apply_r15.luau`,
   `propinsert/apply_propinsert.luau`; full order in `devtools/README-cloud.md`).
9. Report: asset id, file, triangles, part/joint counts, height in studs, checks run, and what
   was not tested (in-engine look and animation on the real rig).

## Checks

- Standard R15: 16 body parts, 15 joints with canonical C0/C1, `Humanoid.RigType = R15`,
  an `Animator`, and `Acc_*` accessories only.
- Height: units 5.4572 studs, guardians 7.6401 studs (1.4x), feet at y = 0; the whole rig is
  scaled, never one part.
- Mesh budget: one mesh at or under 20,000 triangles (~65,535 vertices). Roblox decimates
  over-limit meshes and you lose the shape.
- `check_r15.mjs` and `check_spec_match.mjs` PASS, and `check_spec_match` agrees on every color
  and `Acc_*` name.
- `model_build_facts.json` and the reference sheet agree with the built model.
- Fallback path exists (old module or stand-in) so a bad asset never breaks a hatch or spawn.
- Asset ids are unique, in group `5809182`, `Approved`, and match the manifests and modules.
- `./verify.sh` prints `OVERALL: PASS`; `Place1.rbxl` and `devtools/extracted/` untouched by a
  non-owner.
- No secrets printed or written; no `.env`.

## Common mistakes

- Building in meters or at the wrong scale: 1 stud is not 1 meter.
- Hand-placing R15 parts or inventing joints instead of using `blender/r15_spec.py`.
- Exceeding 20,000 triangles on one mesh and not noticing the automatic decimation.
- Changing the spec to match a wrong model (or the reverse) without listing the mismatch.
- Reusing a temporary or old asset id, or overwriting an id owned by another card.
- Uploading without eyes on the preview or without a `Approved` moderation state.
- Editing `Place1.rbxl`, `devtools/extracted/`, `audio/` or `promo/` from a model task.
- Reporting "done" before `check_r15.mjs`, `check_spec_match.mjs` and `./verify.sh` pass.
- Adding cover art, likeness or logos from a real manhwa title.
