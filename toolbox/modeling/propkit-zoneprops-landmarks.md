# Prop kit, zone props and landmarks (own repo kits)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/propkit
- Licence: Own repo (internal; no public licence file)
- What it does: Three static-model kits on the same headless Blender pipeline: `propkit/` (5 props + 3 R15 helpers), `zoneprops/` (27 zone signs, bins, benches, planters, emblem) and `landmarks/` (6 zone landmarks), each with specs, previews, reference sheets and an Open Cloud uploader.
- Verdict: keep
- Tested: 2026-12-23 - `propkit/`, `zoneprops/` and `landmarks/` Python files compile with 0 errors. Build, preview and upload not run here (needs Blender + `ROBLOX_API_KEY`).
- Use: `blender/blender --background --factory-startup --python-exit-code 1 --python zoneprops/build_zoneprop.py -- --spec zoneprops/specs/zone_sign_p1.json --samples 12`
- Reach for it when: You need a new static map prop or landmark with a checked triangle budget, part rules and a uploadable Model.
