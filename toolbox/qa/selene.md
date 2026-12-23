# Selene

- URL: https://github.com/Kampfkarren/selene
- Licence: MPL-2.0
- What it does: Luau linter with a Roblox standard library; our gate runs it on `devtools/extracted` and requires 0 errors and 0 parse errors.
- Verdict: keep
- Tested: 2026-12-23 - downloaded 0.33.0 Linux binary; linted a bad Luau file with `std = "roblox"` -> `1 errors, 1 warnings, 0 parse errors`, exit 1.
- Use: `cd devtools && selene extracted` (config in `devtools/selene.toml`)
- Reach for it when: A Luau script changed and you need undefined globals, deprecated calls or bad patterns caught before publish.
