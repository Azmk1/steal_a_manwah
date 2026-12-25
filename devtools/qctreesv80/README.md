# devtools/qctreesv80 — QC Trees & Nature V80 (pass 0.82.0)

Models and design only. **Nothing here edits `Place1.rbxl`, runs `publish.mjs` or touches the live
place.** Plan, audit answer, stage list and publisher handoff: `docs/QC_TREES_V80.md`.

| File | Role |
| --- | --- |
| `audit_trees_v80.luau` | read-only audit of every tree, bush, rock, grass patch and planted prop in `Place1.rbxl`; writes `audit_v80.json` |
| `audit_v80.json` | audit snapshot (units, planters, adjacent props, keyword sweep) |
| `build_qctrees.py` | design table + validation; reads `audit_v80.json` and `terrain_v78/textures/asset_ids.json`; writes `qctrees_v80.json` |
| `qctrees_v80.json` | single source of truth: 6 zone skins, 9 variants, 32 placements (236 parts, 6,612 tris, 257 Texture children), removals, budget, rules |
| `apply_qctreesv80.luau` | idempotent, fail-closed swap by exact path; dry run by default; marker `QCTreesV80 = "0.82.0"` on `Workspace.MapAdditions.Yard.Trees` |
| `export_render_dump.luau` → `render_dump.json` | read-only dump of the old `Yard.Trees` parts (pos, size, rotation, colour) for the BEFORE renders |
| `render_qctrees.py` | Blender 4.5 Cycles prototypes, 390 × 844, R15 dummy beside each tree → `promo/qctrees_v80/_raw/` |
| `compose_qctrees.py` | boards `p1..p6.png`, labelled before/after frames, `contact_sheet.png`, `render_metrics.json`, `promo/qctrees_v80/README.md`, `refsheets/qctrees_v80_reference.png` |
| `../tests/qctreesv80_tests.luau` | 11 Lune tests, pending and applied states (registered in `devtools/verify.mjs`) |

`promo/qctrees_v80/_raw/` holds raw Cycles frames and is not synced; rebuild it with the commands below.

## Commands (from the repo root)

```bash
python3 devtools/qctreesv80/build_qctrees.py
lune run devtools/qctreesv80/apply_qctreesv80.luau                 # dry run, writes nothing
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl   # no-op
cd devtools && lune run tests/qctreesv80_tests.luau && lune run tests/qctreesv80_tests.luau /tmp/Place_qctrees_test.rbxl
cd .. && lune run devtools/qctreesv80/export_render_dump.luau
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16
python3 devtools/qctreesv80/compose_qctrees.py
```

## Publisher

```bash
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply
```

Then move the count pins listed in `docs/QC_TREES_V80.md` part F. A second apply prints
`already applied (0.82.0)` and writes nothing. Rollback is `git checkout -- Place1.rbxl`.
