# scalev80 — 0.82.0 Model Scale Pass (SCALE_V80)

Design, scan, apply and checks for the model scale pass (file set `scalev80`, version label
`0.82.0` on `ReplicatedStorage`). Base place: 0.81.0. The place is not edited here; the
publisher runs the apply. Full numbers: `docs/SCALE_V80.md`. Renders: `promo/scale_v80/`.

Run everything from `devtools/` (Lune 0.11.2 via rokit, `export PATH="$HOME/.rokit/bin:$PATH"`).

| File | What it does |
| --- | --- |
| `ScaleV80.luau` | Source of truth: R15 reference, targets for 3 helpers + 3 prop kits + bench zone art + static safe-zone benches and bins, kept sizes, PropServer anchors, `zoneArtScale(entry)`. Copied into the place as `ReplicatedStorage.ScaleV80`. |
| `scan_scale_v80.luau` | Read-only scan of `Place1.rbxl`: every workspace group, runtime zone art spec, template, unit and guardian with its bounding box in studs; flags `SHORT` (< 2 tall), `THIN` (< 0.8 in any direction), `GROUND` (floor art). |
| `apply_scale_v80.luau` | Dry-run by default. `--apply` writes 32 changes by exact path (3 helpers, treadmill, altar, stall, zone art bench via the `ZoneArtServer` hook, PropServer anchors, 2 static safe-zone benches + 2 bins in place) and writes `rollback_v80.json`. Idempotent: a second `--apply` prints `no changes`. `--rollback <json> --apply` restores the old sources, attributes and part sizes. |
| `ScaleCheckV80.luau` | Checker library: model bounds, feet, rigs, rootHeight / HipHeight, accessory hosts + weld code, module + hook, anchors, zone art scales, static bench/bin bounds, cap and asset-id checks. |
| `check_scale_v80.luau` | Checker CLI: `--place <path>` (default `../Place1.rbxl`), `--baseline <path>`, `--quiet`. Exit 0 = PASS. |
| `scalev80_tests.luau` | 44 Lune tests on `/tmp` copies: failing-first on 0.81.0, dry run, apply, 51/51 checker pass, idempotence, tamper, byte-identical rollback, Place1 untouched. |
| `export_render_parts.luau` | Writes `promo/scale_v80/scene_parts.json` (before/after part lists + scene layout) for the renders. |
| `scan_report.txt`, `scan_report.json` | Saved scan output of the 0.81.0 place. |

## Commands

```
# scan (read-only)
lune run scalev80/scan_scale_v80.luau --json scalev80/scan_report.json

# tests (44) — copies to /tmp, never writes Place1.rbxl
lune run scalev80/scalev80_tests.luau

# check the current place (expected to FAIL on 0.81.0: 19 passed, 29 failed, 48 total)
lune run scalev80/check_scale_v80.luau --quiet

# apply (publisher only; dry run first)
lune run scalev80/apply_scale_v80.luau
cp ../Place1.rbxl /tmp/place_scale_v80_baseline.rbxl
lune run scalev80/apply_scale_v80.luau --apply
lune run scalev80/check_scale_v80.luau --baseline /tmp/place_scale_v80_baseline.rbxl

# rollback
lune run scalev80/apply_scale_v80.luau --rollback scalev80/rollback_v80.json --apply

# renders (from the repo root)
(cd devtools && lune run scalev80/export_render_parts.luau)
./blender/blender --background --factory-startup --python promo/scale_v80/render_scale_v80.py -- --samples 24
python3 promo/scale_v80/compose_scale_v80.py
```

## What the apply touches

32 changes, exact paths only:

- `ServerStorage.Unit_131820464673726`, `Unit_72667551717722`, `Unit_126150266012387` (helpers):
  rig table + `rootHeight` + `HipHeight`, attribute `ScaleV80`.
- `ServerStorage.Pack_85881484877404` (treadmill), `Pack_113303151954593` (rebirth altar),
  `Pack_136120127217502` (manhwa stall): `parts` table, attribute `ScaleV80`.
- `ReplicatedStorage.ScaleV80`: new ModuleScript (copy of `ScaleV80.luau`).
- `ServerScriptService.ZoneArtServer`: scale block in `placeEntry` (`-- scale-v80-begin/end`).
- `ServerScriptService.PropServer`: `PLATE_ANCHOR_OFFSET`, altar sign anchor, `GUIDE_SPOTS`.
- `Workspace.MapAdditions.SectionsV78.SafeZone.Benches` (Bench1, Bench2) and `.Bins` (Bin1, Bin2):
  part sizes and CFrames scaled in place, attribute `ScaleV80` on the two folders.
- Attributes `ScaleV80` on `ZoneArtServer`, `PropServer` and `ReplicatedStorage` (`"0.82.0"`).

Part counts stay the same, no BasePart is added, no asset id changes. `GameConfig.Version`
stays `0.81.0` (the publisher sets the next label).
