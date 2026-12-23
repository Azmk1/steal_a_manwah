# luau-lsp

- URL: https://github.com/JohnnyMorganz/luau-lsp
- Licence: MIT
- What it does: Luau language server and `luau-lsp analyze` type checker; the gate checks `devtools/extracted` against the pinned Roblox definitions in `devtools/globalTypes.d.luau`.
- Verdict: keep
- Tested: 2026-12-23 - downloaded 1.71.0 Linux binary; `luau-lsp --version` printed `1.71.0`. Full analyze run not done here (needs the Rojo sourcemap and the repo's typecheck baseline).
- Use: `cd devtools && rojo sourcemap && luau-lsp analyze` (wired into `./verify.sh`)
- Reach for it when: You want type errors in Luau scripts caught headless, with the known errors in `typecheck-baseline.jsonl`.
