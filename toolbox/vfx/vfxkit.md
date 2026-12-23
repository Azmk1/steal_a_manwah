# VFX texture kit (own repo vfxkit/ + ServerStorage/VfxCatalog.lua)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/vfxkit
- Licence: Own repo (internal; no public licence file)
- What it does: Builds and validates the nine original VFX PNGs (power-of-two, transparent border, under 200 KB), uploads them to group 5809182 with Open Cloud, and pairs them with a pure-data `VfxCatalog` effect kit and low-quality variant.
- Verdict: keep
- Tested: 2026-12-23 - with Pillow 13.0.0 and numpy 2.5.5: `python3 vfxkit/build_vfx2.py --only verify` printed `VERIFY: PASS (9 textures checked)`. Upload not run (needs `ROBLOX_API_KEY`).
- Use: `python3 vfxkit/build_vfx2.py --only verify` then `python3 vfxkit/upload_vfx2.py --dry-run`
- Reach for it when: You need new or changed 2D VFX textures and effect budgets that fit the phone palette and particle budget.
