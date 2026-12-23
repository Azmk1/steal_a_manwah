# Rokkit

- URL: https://github.com/rojo-rbx/rokit
- Licence: MIT
- What it does: Toolchain manager that pins Rojo, Lune, Selene, StyLua, Wally, Remodel and luau-lsp versions in `devtools/rokit.toml` and installs the matching binaries.
- Verdict: keep
- Tested: 2026-12-23 - downloaded v1.2.0 Linux binary; `rokit --version` printed `rokit 1.2.0`. `rokit install` not run here (downloaded the tools directly to stay fast).
- Use: `cd devtools && rokit install` then `rokit list` to confirm the pinned versions
- Reach for it when: A fresh chat or PC needs the exact gate toolchain from `devtools/rokit.toml`.
