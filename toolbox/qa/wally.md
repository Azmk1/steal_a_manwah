# Wally

- URL: https://github.com/UpliftGames/wally
- Licence: MPL-2.0
- What it does: Luau package manager; installs packages from `wally.toml` (for example React Lua or Flux) into a Rojo project.
- Verdict: keep
- Tested: 2026-12-23 - downloaded 0.3.2 Linux binary; `wally init` wrote a valid `wally.toml` with `[package]`, registry, realm and `[dependencies]`. No package install run (no need in this repo yet).
- Use: `wally init` then add a dependency to `wally.toml` and run `wally install`
- Reach for it when: A UI library or Luau package must be pinned and vendored into the project.
