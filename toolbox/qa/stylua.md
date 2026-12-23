# StyLua

- URL: https://github.com/JohnnyMorganz/StyLua
- Licence: MPL-2.0
- What it does: Luau formatter; the gate runs `--check` on exported scripts and fails on new unformatted files (baseline in `devtools/stylua-baseline.txt`).
- Verdict: keep
- Tested: 2026-12-23 - downloaded 2.7.0 Linux binary; `stylua --check ugly.luau` exited 1 on an unformatted file, then `stylua ugly.luau` rewrote it to canonical style.
- Use: `cd devtools && stylua --check extracted` (never run it to rewrite `extracted/`; edit the source in `devtools/<feature>/`)
- Reach for it when: You need the format check or want a new Luau file formatted with the repo's `stylua.toml`.
