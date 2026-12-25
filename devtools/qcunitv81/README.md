# devtools/qcunitv81 - Unit Look QC pass V81 (design and models only)

Full audit and staged plan: [docs/QC_UNITS_V81.md](../../docs/QC_UNITS_V81.md).
Renders: [promo/qcunitv81/README.md](../../promo/qcunitv81/README.md) (software renders, not Studio).

Rules this folder obeys: bodies are standard R15 (16 parts, 15 Motor6D, 192 body triangles), only
accessories are modelled, accessories stay at or under 3,000 triangles per character, no paid items,
never Public, navy glass palette untouched, manhwa titles plain text only, free packs only, no PvP.
This pass never edits or publishes `Place1.rbxl`, never runs `publish.mjs`, never touches `.env` or
`bin/`, never bumps `GameConfig.Version` and never uploads asset ids.

## Files

| File | What it is |
| --- | --- |
| `build_qcunitv81.py` | Builds `audit_v81.json`, `qcunit_v81.json`, stage 2 specs and the stage 3 plan |
| `audit_v81.json` | All 61 audit rows (read 30, read 100, coverage, hair, clothing, colours, flags) + lists |
| `qcunit_v81.json` | Stage 1 (15 units / 60 edits / 75 part paint rows), stage 2 (10 + 2), stage 3 plan, rules |
| `specs/<id>.json` | 10 new stage 2 unit specs |
| `guardian_stage2/` | 2 new guardian specs (g6, g4) + staged designs for the existing guardian builder |
| `build_guardian_stage2.py` | Wrapper that reuses `guardians/build_guardian_accessories.py` with new extras |
| `models/<id>/` | Built GLB, clips.json, build.json, `<id>_refsheet.png` (reference sheet next to the model), `<id>.md` |
| `finalize_stage2.py` | Folds build facts into `qcunit_v81.json`, writes `upload_list_v81.json` |
| `upload_list_v81.json` | 12 model files and the publisher upload commands (`uploaded: false`, no ids) |
| `apply_qcunitv81.luau` | Stage 1 apply: dry run by default, `--apply` writes, `--rollback <json> --apply` restores, idempotent |
| `check_qcunitv81.luau` | Read-only proof of stage 1: pending (102 checks) and applied (222 checks) |
| `check_report.txt` | Captured output: pending check, dry run, temp apply, applied check, second apply, rollback + `cmp` |
| `render_qcunitv81.py` | Blender Cycles CPU software renderer (390x844, character next to an R15 dummy) |
| `compose_qcunitv81.py` | Captions, contact sheets, `promo/qcunitv81/README.md`, `render_report.json` |
| `make_doc_v81.py` | Regenerates `docs/QC_UNITS_V81.md` from the data files |
| `render_metrics.json`, `render_report.json` | Render facts |

## Stage 1 commands (run from the repo root)

```bash
cp Place1.rbxl /tmp/place_qcunit_v81_baseline.rbxl
lune run devtools/qcunitv81/apply_qcunitv81.luau                                     # dry run, writes nothing
lune run devtools/qcunitv81/apply_qcunitv81.luau --apply                             # writes Place1.rbxl + rollback_qcunitv81.json
lune run devtools/qcunitv81/check_qcunitv81.luau                                     # applied proof
lune run devtools/qcunitv81/apply_qcunitv81.luau --rollback devtools/qcunitv81/rollback_qcunitv81.json --apply
```

The apply script adds one `qcPaint` table and one tint hook per stage 1 unit ModuleScript (hook inside
the existing `Acc_*` welding loop) and sets `ReplicatedStorage:SetAttribute("QcUnitV81", "V81-QC")`.
It fails closed on a partial state, never edits the R15 rig table or `GameConfig`, and a second
`--apply` prints `already applied (V81-QC)` and writes nothing.

## Stage 2 rebuild

```bash
python3 devtools/qcunitv81/build_qcunitv81.py
for id in p4-01 p1-03 p5-03 p2-06 p4-03 p6-07 p5-04 p4-07 p3-06 p3-04; do
  blender/blender --background --factory-startup --python-exit-code 1 \
    --python blender/build_unit_accessories.py -- \
    --spec devtools/qcunitv81/specs/$id.json --out devtools/qcunitv81/models --budget 3000 --no-render
done
blender/blender --background --factory-startup --python-exit-code 1 \
  --python devtools/qcunitv81/build_guardian_stage2.py -- --only g6,g4 --out devtools/qcunitv81/models --budget 3000
python3 devtools/qcunitv81/finalize_stage2.py
```

## Renders

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python devtools/qcunitv81/render_qcunitv81.py -- --raw /tmp/qcunitv81_raw --samples 8
python3 devtools/qcunitv81/compose_qcunitv81.py
```

## Tests

`devtools/tests/qcunitv81_tests.luau` (registered in `devtools/verify.mjs`): 14 tests.
Run from `devtools/`: `lune run tests/qcunitv81_tests.luau`.
