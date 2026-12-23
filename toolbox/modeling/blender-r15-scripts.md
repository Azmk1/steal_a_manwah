# Blender R15 + glTF scripts (own repo)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/blender
- Licence: Own repo (internal; no public licence file)
- What it does: Headless Blender 4.5.18 builder that turns one JSON spec into a standard R15 rig with accessories, a GLB with vertex colours, clips JSON, `.blend` and a 3-pose Cycles preview.
- Verdict: keep
- Tested: 2026-12-23 - all 66 repo Python files compile, and `python3 anim/check_poses.py` printed `POSE CHECK: PASS (0 issues)`. Blender build not run here (needs `bash blender/install_blender.sh`, 361 MB); build/upload not tested in this chat.
- Use: `cd blender && ./blender --background --factory-startup --python-exit-code 1 --python build_unit.py -- --spec specs/p1-09.json` then `node tools/verify_clips.mjs units/p1-09/p1-09.clips.json`
- Reach for it when: You need a new R15 character, guardian or prop as a Roblox Model asset from a text spec, with no Studio.
