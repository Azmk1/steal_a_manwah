# Lune

- URL: https://github.com/lune-org/lune
- Licence: MPL-2.0
- What it does: Standalone Luau runtime with Roblox file support; reads `.rbxl`/`.rbxm`, runs the repo's 16 Lune test files, and powers the idempotent place patch scripts.
- Verdict: keep
- Tested: 2026-12-23 - downloaded v0.11.2 Linux binary; ran a Luau sum script -> `lune sum 55`; `cd devtools && lune run tests/gui_tests.luau` -> `28 passed, 0 failed`; `lune run anim/validate_clips.luau` -> `ANIM CLIPS CHECK: PASS`.
- Use: `cd devtools && lune run tests/<name>_tests.luau` (or `lune run extract_scripts.luau` after a place change)
- Reach for it when: Any headless Luau work: tests, reading the place, or keyframe/asset scripts.
