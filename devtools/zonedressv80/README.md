# devtools/zonedressv80 — Zone Sections Dressing Pass (V80), 0.82.0

Design + models pass for the six speed-zone sections of Steal a Manhwa Pack. Nothing here edits
`Place1.rbxl` unless the publisher runs the apply command; the live place is owned by the publisher
chat. Full design notes, per-prop tables, budget and handoff: [`docs/ZONEDRESS_V80.md`](../../docs/ZONEDRESS_V80.md).
Reference sheet: `refsheets/zonedress_v80_reference.png`. Renders: `promo/zonedress_v80/`.

## Files

| File | What it is |
| --- | --- |
| `build_zonedress.py` | Design table + validation; writes `zonedress_v80.json` (single source of truth). |
| `zonedress_v80.json` | 6 zones, 72 props (36 new Parts, 24 ZoneAtmos reskins, 12 wall banners), 13 textures, budget. |
| `apply_zonedressv80.luau` | Idempotent, fail-closed Lune apply (`--apply`, `--place`, `--data`). |
| `export_render_dump.luau` | Read-only export of the raw 0.81.0 place for the renderer (`render_dump.json`); the renderer applies the spec for AFTER. |
| `render_zonedress.py` | Blender 4.5 Cycles prototype renderer (phone 390×844 + overview 760×420 before/after). |
| `compose_zonedress.py` | Pillow boards + `render_metrics.json` + `refsheets/zonedress_v80_reference.png`. |
| `render_dump.json` | Exported geometry/textures of the raw 0.81.0 place used by the renderer (BEFORE from the dump, AFTER from the spec). |

Tests: `devtools/tests/zonedressv80_tests.luau` (14 tests, pending and applied states), registered in
`devtools/verify.mjs`.

## Commands (from the repo root)

```bash
# 1. rebuild + validate the spec (writes zonedress_v80.json)
python3 devtools/zonedressv80/build_zonedress.py

# 2. dry run, then apply on a copy, then re-run to prove idempotency
lune run devtools/zonedressv80/apply_zonedressv80.luau
cp Place1.rbxl /tmp/Place_v80_test.rbxl
lune run devtools/zonedressv80/apply_zonedressv80.luau --apply --place /tmp/Place_v80_test.rbxl
lune run devtools/zonedressv80/apply_zonedressv80.luau --apply --place /tmp/Place_v80_test.rbxl   # "already applied ... No changes written"

# 3. tests: pending repo place and applied copy
cd devtools
lune run tests/zonedressv80_tests.luau
lune run tests/zonedressv80_tests.luau /tmp/Place_v80_test.rbxl
cd ..

# 4. renders + boards (raw renders go to promo/zonedress_v80/_raw/, finals beside them)
#    render_dump.json is a read-only dump of the RAW 0.81.0 place; the renderer builds BEFORE from it and AFTER from the spec
cd devtools && lune run zonedressv80/export_render_dump.luau ../Place1.rbxl zonedressv80/render_dump.json && cd ..
../repo/blender/blender --background --factory-startup --python devtools/zonedressv80/render_zonedress.py -- --samples 16
python3 devtools/zonedressv80/compose_zonedress.py

# 5. publisher apply (writes Place1.rbxl; do not run from a design pass)
lune run devtools/zonedressv80/apply_zonedressv80.luau --apply
```

After applying, the publisher must re-extract scripts and move the pins listed in
`docs/ZONEDRESS_V80.md` section 6. Do **not** re-run `atmosv78/apply_atmosv78.luau` after this pass.

## What the apply changes

- Creates `Workspace.MapAdditions.ZoneDressV80.Zone_p1..p6` with 6 new Part props each (36 parts,
  exact paths `Workspace.MapAdditions.ZoneDressV80.Zone_pN.<Name>`).
- Reskins 24 dormant `Workspace.MapAdditions.ZoneAtmos.pN.Atmos_pN_*` hosts into 12 curb lanterns and
  12 lane glyph plates (names, hierarchy, CFrames and PointLights kept; old values in `ZDV80Old_*`).
- Adds 12 `Texture` children `ZoneDressBanner` on 12 existing `ZoneDeco_pN.RunWall_*` parts.
- Raises the placed `ReplicatedStorage.PerfLogic` budget `parts` / `drawCalls` from 2950 to 3000.
- Sets `Workspace.MapAdditions:SetAttribute("ZoneDressV80", "0.82.0")`.

Budget after apply: Workspace parts 2,050 → 2,086; parts total 2,943 → 2,979 (`perfv44` 2,944 → 2,980);
draw-call proxies 2,932 → 2,992 (`perfv44` 2,933 → 2,993); cap 3,000 (margin 21 parts / 8 proxies).

Not tested in Studio: all checks are headless (Lune, Blender Cycles prototypes, Pillow sheets).
