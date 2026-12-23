# R15 animation kit (own repo anim/ + devtools/anim)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/anim
- Licence: Own repo (internal; no public licence file)
- What it does: Headless Blender 4.5 kit that authors 30 fps R15 clips as data, checks every frame for joint limits, foot slide and loop closure, exports clips JSON and `.rbxmx`, uploads Animation assets and writes `AnimCatalog.lua`.
- Verdict: keep
- Tested: 2026-12-23 - `python3 anim/check_poses.py` printed `POSE CHECK: PASS (0 issues)` for all 9 clips; `cd devtools && lune run anim/validate_clips.luau` printed `ANIM CLIPS CHECK: PASS` (noted no local rbxmx yet). Full Blender build/upload not run here.
- Use: `python3 anim/check_poses.py && ./blender/blender --background --factory-startup --python-exit-code 1 --python anim/build_animations.py`
- Reach for it when: You need a new custom R15 clip (idle, walk, run, one-shot) with a numeric check and no Studio animation editor.
