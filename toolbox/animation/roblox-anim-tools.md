# roblox-anim-tools (erdinco467)

- URL: https://github.com/erdinco467/roblox-anim-tools
- Licence: MIT
- What it does: Small headless animation pipeline: Blender dumps Mixamo/rig bone poses to JSON, a Lune script turns keyframe JSON into an R15 `KeyframeSequence` `.rbxm` with priority and markers, and Python scripts upload it with Open Cloud.
- Verdict: keep
- Tested: 2026-12-23 - headed test JSON with two UpperTorso keyframes and `markers: []`: `lune run build_kfs.luau outx Test` printed `built Test 2 keys` and wrote `Test.rbxm` (732 bytes). Without `markers` it fails at `data.markers`. `dump_fbx.py` and `upload.py` not run (need Blender and an API key).
- Use: `lune run /path/to/roblox-anim-tools/build_kfs.luau out SwordSlash` (JSON file `out/SwordSlash.json` must include `markers`)
- Reach for it when: You already have keyframe JSON for R15 joints and want a `.rbxm` Animation asset without writing your own KeyframeSequence builder.
