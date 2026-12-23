# roblox-vfxmith

- URL: https://github.com/Frxctured/roblox-vfxmith
- Licence: MIT
- What it does: VFX skill pack with a searchable library of about 1,200 real open-source Roblox effects, each card listing every layer's values, plus effect-type studies, texture ids by role and a Studio capture/review kit.
- Verdict: keep
- Tested: 2026-12-23 - shallow clone; MIT `LICENSE` read; `library/` has 4 top-level entries and `skills/` has 6 (vfx, vfx-find, vfx-make, vfx-review, etc.). The Studio capture kit was not run (needs Studio): that part is untested - needs PC.
- Use: Read `library/` cards and `knowledge/` tables to pick emitter, beam and trail values, then encode them in `VfxCatalog.lua` / `devtools/vfx/`.
- Reach for it when: You are writing a new VFX in data and want real reference values for particles, beams, timing and texture roles.
