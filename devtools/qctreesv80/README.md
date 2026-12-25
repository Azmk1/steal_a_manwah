# devtools/qctreesv80 — QC Trees & Nature V80 (pass 0.82.0)

Models and design only. **Nothing here edits `Place1.rbxl`, runs `publish.mjs` or touches the live
place.** Plan, audit answer, stage list and publisher handoff: `docs/QC_TREES_V80.md`.

Stages 1 + 2 (yard trees) and stage 3 (zone verge layer, 18 parts) are built in this folder.

| File | Role |
| --- | --- |
| `audit_trees_v80.luau` | read-only audit of every tree, bush, rock, grass patch and planted prop in `Place1.rbxl`; writes `audit_v80.json` |
| `audit_v80.json` | audit snapshot (units, planters, adjacent props, keyword sweep) |
| `build_qctrees.py` | design table + validation; reads `audit_v80.json` and `terrain_v78/textures/asset_ids.json`; writes `qctrees_v80.json` |
| `qctrees_v80.json` | stage 1+2 source of truth: 6 zone skins, 9 variants, 32 placements (236 parts, 6,612 tris, 257 Texture children), removals, budget, rules |
| `apply_qctreesv80.luau` | idempotent, fail-closed swap by exact path; dry run by default; marker `QCTreesV80 = "0.82.0"` on `Workspace.MapAdditions.Yard.Trees` |
| `export_render_dump.luau` → `render_dump.json` | read-only dump of the old `Yard.Trees` parts (pos, size, rotation, colour) for the BEFORE renders |
| `export_zone_scene.luau` → `zone_scene.json` | read-only dump of every saved BasePart in the six lane bands (x −222..−148, z gateZ −194..gateZ +14, y 15.5..34) for the open-ground check and the zone BEFORE frames |
| `build_qctrees_s3.py` | stage 3 builder; reads `zone_scene.json`, `qctrees_v80.json`, `audit_v80.json`, the texture ledger and the zone gates; writes `qctrees_stage3_v80.json` (asserts 18 parts / 216 tris / 24 textures / 2,982 / 2,994) |
| `qctrees_stage3_v80.json` | stage 3 source of truth: 6 zones × 3 props (`QCGrass_pN`, `QCBush_pN`, `QCRock_pN`), strip coordinates, textures, palms record (0 restored), budget, rollback |
| `apply_qctrees_s3.luau` | stage 3 apply: needs stage 1+2 (`QCTreesV80 = "0.82.0"` on `Yard.Trees`), else fails closed; marks `ZoneNatureV80` with `QCTreesS3 = "0.82.0"`; dry run by default; `--rollback` removes `ZoneNatureV80` only |
| `render_qctrees.py` | stage 1+2 Blender 4.5 Cycles prototypes, 390 × 844, R15 dummy beside each tree → `promo/qctrees_v80/_raw/` |
| `render_qctrees_s3.py` | stage 3 renders: yard before/after and six zone frames before/after (saved zone parts + the 3 verge props), R15 dummy on the road; picks a camera with a clear line to the strip → `promo/qctrees_v80/_raw/` |
| `compose_qctrees.py` | stage 1+2 boards `p1..p6.png`, labelled frames, `render_metrics.json`, `promo/qctrees_v80/README.md`, `refsheets/qctrees_v80_reference.png` |
| `compose_qctrees_s3.py` | stage 3 boards `yard.png`, `zone_p1..p6.png` with labelled frames, refreshed `contact_sheet.png` (13 boards), `stage3` block in `render_metrics.json`, promo README |
| `../tests/qctreesv80_tests.luau` | 11 Lune tests, pending / stage 1+2 / stage 1+2+3 states (registered in `devtools/verify.mjs`) |
| `../tests/qctreesv80_s3_tests.luau` | 11 Lune tests for stage 3 (registered in `devtools/verify.mjs`) |

`promo/qctrees_v80/_raw/` holds raw Cycles frames and is not synced; rebuild it with the commands below.

## Commands (from the repo root)

```bash
python3 devtools/qctreesv80/build_qctrees.py
python3 devtools/qctreesv80/build_qctrees_s3.py
lune run devtools/qctreesv80/apply_qctreesv80.luau                 # dry run, writes nothing
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl   # no-op
lune run devtools/qctreesv80/apply_qctrees_s3.luau --place /tmp/Place_qctrees_test.rbxl            # dry run on the stage 1+2 copy
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_test.rbxl    # no-op
lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --apply --place /tmp/Place_qctrees_test.rbxl
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_test.rbxl
cd devtools && lune run tests/qctreesv80_tests.luau && lune run tests/qctreesv80_s3_tests.luau
cd devtools && lune run tests/qctreesv80_tests.luau /tmp/Place_qctrees_test.rbxl && lune run tests/qctreesv80_s3_tests.luau /tmp/Place_qctrees_test.rbxl
cd .. && lune run devtools/qctreesv80/export_render_dump.luau && lune run devtools/qctreesv80/export_zone_scene.luau
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees.py -- --samples 16
blender --background --factory-startup --python devtools/qctreesv80/render_qctrees_s3.py -- --samples 16
python3 devtools/qctreesv80/compose_qctrees.py
python3 devtools/qctreesv80/compose_qctrees_s3.py
```

## Publisher

```bash
lune run devtools/qctreesv80/apply_qctreesv80.luau --apply   # stage 1+2 first
lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply    # stage 3; fails closed without stage 1+2
```

Then move the count pins listed in `docs/QC_TREES_V80.md` part F. A second apply of either script
prints `already applied (0.82.0)` and writes nothing. Stage 3 rollback:
`lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --apply` (removes `ZoneNatureV80`
only). Both stages: `git checkout -- Place1.rbxl`.
