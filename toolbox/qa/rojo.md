# Rojo

- URL: https://github.com/rojo-rbx/rojo
- Licence: MPL-2.0
- What it does: Roblox project tool: builds `.rbxl`/`.rbxm` from a folder tree and a `default.project.json`, and makes the sourcemap used by the luau-lsp type check.
- Verdict: keep
- Tested: 2026-12-23 - downloaded 7.8.1 Linux binary; `rojo init` then `rojo build -o test.rbxl` built a 1,936-byte place; `rojo build default.project.json` built Flux to a 373,907-byte `.rbxm`.
- Use: `rojo build default.project.json -o out.rbxm` (and `rojo sourcemap` for luau-lsp)
- Reach for it when: You build a model/plugin/library from source folders or need a sourcemap for the type check.
