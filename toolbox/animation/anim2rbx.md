# anim2rbx

- URL: https://github.com/jiwonz/anim2rbx
- Licence: MIT
- What it does: Rust library and CLI that converts animation files (for example FBX) into Roblox `KeyframeSequence` `.rbxm` format.
- Verdict: keep
- Tested: 2026-12-23 - downloaded v0.2.0 Linux binary; `anim2rbx --help` printed usage `anim2rbx [OPTIONS] <INPUT>`. Conversion of a real clip not run (the repo has no sample animation file; its tests are Rust integration tests).
- Use: `anim2rbx animation.fbx -o output.rbxm --verbose`
- Reach for it when: You have an FBX/glTF clip and need a quick `.rbxm` KeyframeSequence without Blender scripting.
