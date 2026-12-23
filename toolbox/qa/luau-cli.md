# Luau CLI

- URL: https://github.com/luau-lang/luau
- Licence: MIT
- What it does: Official standalone Luau binaries (`luau`, `luau-analyze`, `luau-compile`); runs generated `Unit_*.lua` modules against the importer's API stub in `blender/tools/test_lua_unit.mjs`.
- Verdict: keep
- Tested: 2026-12-23 - downloaded release 0.751 Linux binaries; `./luau l.luau` printed `luau ok 10`. `node blender/tools/test_lua_unit.mjs` failed here only because the gitignored `blender/game/` importer clone with `out/manifest.json` is missing.
- Use: `node blender/tools/test_lua_unit.mjs /path/to/luau`
- Reach for it when: You want to execute pure Luau modules under a stub without Roblox, for example generated unit ModuleScripts.
