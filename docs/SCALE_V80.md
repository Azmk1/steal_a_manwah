# Model Scale Pass — SCALE_V80 (Version 0.82.0)

Status: design + tooling ready. The place is not edited in this pass. The publisher applies it
with `devtools/scalev80/apply_scale_v80.luau`.

- Base place: `Place1.rbxl` of main `e33cf68` (0.81.0, Roblox v76) — 974,740 bytes, sha256
  `a4848139927c751ca999f0eef750e439bcf7fa8d9db2483dc30c6d556f36f452`.
- Pass label: `0.82.0` on `ReplicatedStorage` (attribute `ScaleV80`). `GameConfig.Version` stays
  `0.81.0`; the publisher sets the next label. 0.80.0 = World Merge, 0.81.0 = UI Text and Voice.
- File set keeps the requested name `scalev80` / `SCALE_V80.md`.
- Reference body: standard Roblox R15 user — height 5.4572, shoulder width about 2, hands about
  2.2–2.5 (about 3 with accessories). Units stay as they are: they already use the R15 body.

## 1. Reference body (R15)

| Measure | Value (studs) | Use |
| --- | --- | --- |
| Body height | 5.4572 | every target is checked against it |
| Shoulder / torso width | 2.0 | bench and console depth, backrest width |
| Hand size | 2.2–2.5 (about 3 with accessories) | clearances, helper props |
| R15 rig | 15 Motor6D parts, `Humanoid.RigType = R15` | helpers keep a standard R15 rig |

Targets from the R15 body: bench 2.5 tall, sign boards 3–5, crates 2–3, lamps 6–8, trees 12–22,
station consoles 3–4.5.

## 2. Scan (0.81.0 place)

`devtools/scalev80/scan_scale_v80.luau` reads `Place1.rbxl` only. Saved output:
`devtools/scalev80/scan_report.txt` and `.json`.

| Space | Rows | What a row is |
| --- | --- | --- |
| Workspace | 144 | every folder / Model group with parts, or one part: bounds in studs, y range, kinds |
| Runtime zone art | 34 | every `ZoneArtCatalog` spec entry: `sizeStuds` before the `placeEntry` hook |
| Templates | 14 | `ServerStorage` pack / template models |
| Units | 55 | R15 guard / NPC / helper models |
| Guardians | 6 | giant guardian models |

Flags on the 0.81.0 place:

- Workspace: `SHORT` 15 groups (152 parts, y < 2.0), `THIN` 4 groups (any side < 0.8),
  `GROUND` 28 groups (base on the ground: pads, paths, rings, terrain layers, hills, deco).

`SHORT` = a player should see or use it and its own bounds are under 2 studs tall. `THIN` = any
direction under 0.8 studs. `GROUND` = base on the ground plane, not a height fault.

### 2.1 Short or thin rows and what happens

Bounds are the scan row bounds in studs (bounds of the group, not of one part). The middle
number is the height.

| Row | Bounds X × Y × Z | Flags | Decision |
| --- | --- | --- | --- |
| `Workspace.MapAdditions` (spawn pad) | 8.00 × 1.00 × 8.00 | SHORT | Keep: flat spawn pad, 8 studs wide. |
| `Workspace.MapAdditions.PackPedestals` | 5.00 × 1.00 × 1005.0 | SHORT | Keep: 6 pack pedestals spread across the zones; 1.0 pad height, the pack model sits on top. |
| `Workspace.MapAdditions.Zones` (label anchors `ZoneLabel_p1..p6`) | 1.00 × 1.00 × 1001.0 | SHORT | Keep: 6 anchors, each 1 × 1 × 1, Transparency 1.0, invisible billboard label anchors. |
| `SectionsV78.Stations.AltarFlames` | 4.27 × 1.10 × 1.27 | SHORT | Keep: gold neon flames on the old altar arch. `PropServer.replaceAltar()` destroys the old altar model at runtime and spawns `Pack_113303151954593`. |
| `SectionsV78.PlotRow.PlotGates` | 213.6 × 1.20 × 1.50 | SHORT | Keep: 5 arch header beams at y 25.5–26.7 (about 10 above the floor) on 10-stud posts. |
| `Terrain.Zone_p1..p6` | 162.0 × 1.24 × 198.0 each | SHORT | Keep: terrain rim layers at y 16.0–17.2. |
| **`SectionsV78.SafeZone.Benches`** (Bench1, Bench2) | **292.9 × 1.50 × 298.3** | SHORT | **Rescale ×1.66667 → 2.50 tall** (static parts, see 3.6). |
| **`SectionsV78.SafeZone.Bins`** (Bin1, Bin2) | **214.9 × 1.53 × 293.3** | SHORT | **Rescale ×1.6 → 2.44 tall** (static parts, see 3.6). |
| `SectionsV78.Stations.BoardFinial` | 1.40 × 0.60 × 1.40 | SHORT, THIN | Keep: gold neon finial on the world board top at y 28.4–29.0. |
| `SectionsV78.Stations.HelperBeacon` | 2.40 × 0.70 × 0.50 | SHORT, THIN | Keep: blue neon beacon disc at y 24.7–25.4 above the guide desk. |
| `SectionsV78.Stations.TrailsStop` | 0.50 × 6.80 × 4.60 | THIN | Keep: billboard panel, 0.5 thick, 6.8 tall. |
| `Yard.TitleBanners` | 618.0 × 12.0 × 0.35 | THIN | Keep: sky banner, 12 studs tall. |
| Runtime `bench_p1..p6` | 3.60 × 1.97 × 1.30 | SHORT | **Rescale ×1.26904 → 4.57 × 2.50 × 1.65** (12 placements). |

`GROUND` (28 rows) marks groups whose base sits on the ground plane (walk runners, paths, rings,
terrain, hills, zone deco) — it is not a height fault. Two landmarks stay over the tree range on
purpose: `landmark_p2` (25.94, the world landmark) and `Tree_20` (22.32, near the plot edge).

## 3. Targets and result

Sizes are `X × Y × Z` in studs. The whole model is scaled as one piece, so feet stay on the
ground at their anchors and the model keeps its shape. Full tables with part rows:
`devtools/scalev80/ScaleV80.luau`.

### 3.1 Rescaled models — 9 unique models, 28 placed instances

| Model (path) | Current size | Target size | Scale | Reason |
| --- | --- | --- | --- | --- |
| `Unit_131820464673726` helper_intern (1 placement) | 2.249 × 4.6005 × 1.2835 | **2.668 × 5.457 × 1.522** | ×1.18622 | Chibi helper was 0.84 of R15 height. Now 1.0 R15 height; rootHeight 1.872 → 2.2497, HipHeight 2.0717. |
| `Unit_72667551717722` helper_editor (1) | 2.827 × 4.9995 × 1.484 | **3.086 × 5.457 × 1.620** | ×1.09155 | 0.92 of R15 height. Now 1.0 R15 height; rootHeight 2.11 → 2.3326, HipHeight 2.1481. |
| `Unit_126150266012387` helper_producer (1) | 2.903 × 5.149 × 1.489 | **3.077 × 5.457 × 1.578** | ×1.05986 | 0.94 of R15 height. Now 1.0 R15 height; rootHeight 2.119 → 2.2745, HipHeight 2.0943. |
| `Pack_85881484877404` treadmill (5) | 2.54 × 2.45 × 3.98; feet 0.10 | **4.064 × 3.92 × 6.368**; feet 0 | ×1.6 | Console/station: 2.45 tall is 0.45 of R15. Console top 2.55 → 4.08 (target 3–4.5); belt 2.78 wide fits the 3.95 R15 arm span. 37 parts. |
| `Pack_113303151954593` rebirth_altar (1) | 6.00 × 5.37 × 6.00 | **9.60 × 8.592 × 9.60** | ×1.6 | Station centre piece: 5.37 tall was under R15. Bowl rim 2.28 → 3.65 (0.67 of R15 height), core gem 5.76 (eye level), halo 8.59. 24 parts. |
| `Pack_136120127217502` manhwa_stall (3) | 4.86 × 4.635 × 3.134 | **7.776 × 7.416 × 5.014** | ×1.6 | Market station: roof was below the player head. Ridge 7.30 (1.84 above the R15 head), counter top 2.06, depth 5.01. 37 parts. |
| Zone art `bench_p1..p6` (12) | 3.60 × 1.97 × 1.30 | **4.5685 × 2.50 × 1.6497** | ×1.26904 | Bench target 2.5 tall. Backrest top 2.50, seat 1.65, width 4.57. |
| `SafeZone.Benches` Bench1 + Bench2 (2 static groups) | 3.40 × 1.50 × 1.15 (Bench2) | **5.667 × 2.50 × 1.917**; seat top 1.38 | ×1.66667 | Static safe-zone bench was 1.50 tall (0.27 of R15). Bench target 2.5. |
| `SafeZone.Bins` Bin1 + Bin2 (2 static groups) | 1.35 × 1.525 × 1.35 | **2.16 × 2.44 × 2.16** | ×1.6 | Static bin was 1.525 tall, lid 1.35 wide. Crate/street prop target 2–3. |

Totals: helpers 3, prop kits 3, bench zone art family 1 (6 variants, 12 placements), static
bench family 1 (2 groups, 6 parts), static bin family 1 (2 groups, 4 parts) — 9 unique model
types, 28 placed instances.

### 3.2 Kept sizes (checked, no change)

| Row | Size | Why kept |
| --- | --- | --- |
| `upgrade_board` (zone art and static board) | 4.06 × 4.14 × 0.95 | Sign board 3–5 ✓ |
| `zone_sign` (6) | 4.40 × 5.73 × 1.37 | Sign board 3–5 ✓ |
| `PathLamps` lamp post | 3.32 × 6.04 × 1.15 | Lamp 6–8 ✓ (lamp head 3.0 studs above floor) |
| `market_crate_stack` | 2.46 × 2.78 × 2.43 | Crate 2–3 ✓ |
| Trees | 12.5–22.3 | Tree 12–22 ✓ |
| `SafeZone.PathLamps` group | 5.86 tall | Lamp 6–8, 0.14 under 6.0; lamp head reads at 1.4–2.0 of R15. Kept to avoid touching 34 shared lamp parts again. |
| `Stations` console desk | 3.5–4.2 | Station console 3–4.5 ✓ |
| Units, guardians | R15 / giant | Already R15 body plus accessories. |

### 3.3 Zone art hook

`ZoneArtServer.placeEntry` gets a block between `-- scale-v80-begin` and `-- scale-v80-end`:

```lua
local spec = ReplicatedStorage:FindFirstChild("ScaleV80")
local k = spec and spec.zoneArtScale and spec.zoneArtScale(model.Name)
if k and k > 1 then
    local pivot = model:GetPivot()
    model:ScaleTo(model:GetScale() * k)
    model:PivotTo(pivot)
end
```

The model scales about its bottom centre (the existing `placeEntry` pivot) before `PivotTo`, so
the placement height does not change. `zoneArtScale` returns 1.26904 for the 6 bench variants
and 1 for every other entry. No model is added or removed.

### 3.4 Helper scale details

| Helper | Rig | Scale | rootHeight old → new | HipHeight new | Flag still open |
| --- | --- | --- | --- | --- | --- |
| helper_intern | R15 | ×1.18622 | 1.872 → **2.2497** | 2.0717 | chibi head 1.49× R15 head height, 1.29× width; shoulders 0.68× R15 |
| helper_editor | R15 | ×1.09155 | 2.11 → **2.3326** | 2.1481 | chibi head 1.38× R15 head height, 1.38× width; shoulders 0.78× R15 |
| helper_producer | R15 | ×1.05986 | 2.119 → **2.2745** | 2.0943 | chibi head 1.46× R15 head height, 1.30× width; shoulders 0.78× R15 |

Uniform scale gives each helper the R15 standing height 5.4572 with feet on the floor, and the
rig table, `rootHeight`, `HipHeight` and attribute scale with it. A uniform scale cannot change
proportions: the helper heads are still a chibi kit (1.38–1.49× the R15 head ratio 0.2166) and
the shoulders are 0.68–0.78× the R15 width. That is a model kit limit, recorded here and in
`ScaleV80.luau` as a known flag.

### 3.5 Prop anchors (PropServer)

| Anchor | Before | After |
| --- | --- | --- |
| `PLATE_ANCHOR_OFFSET` (treadmill plate) | (0, 5.2, −0.2) | (0, 8.32, −0.32) |
| Altar sign anchor (rebirth altar) | y 7.6 | y 12.16 |
| `GUIDE_SPOTS` x | ±2.9 | ±3.3 |
| `GUIDE_SPOTS` z (editor / producer / intern) | −2.6 / −2.8 / −2.6 | −4.16 / −4.48 / −4.16 |

After scale: altar top 8.59, sign 12.16 (3.57 above top); treadmill console top 3.92, plate 8.32
(4.40 above top); helper stand gaps: editor–producer 0.22, roof clearance 0.86.

### 3.6 Static safe-zone props (Workspace)

`MapAdditions.SectionsV78.SafeZone.Benches` and `.Bins` hold plain Parts. They scale in place;
anchor stays on the ground plane y 16.16.

| Group | Parts | Anchor | Size before → after | Centre move |
| --- | --- | --- | --- | --- |
| Bench1 (west side) | Base, Seat, Back | ground, min X edge (back of bench) | 1.15 × 1.50 × 3.40 → 1.917 × 2.50 × 5.667 (Base 0.8 × 0.55 × 3.0 → 1.333 × 0.917 × 5.0) | scaled away from the back edge, y from 16.16 |
| Bench2 (east side) | Base, Seat, Back | ground, max Z edge (back of bench) | 3.40 × 1.50 × 1.15 → 5.667 × 2.50 × 1.917 | scaled away from the back edge, y from 16.16 |
| Bin1, Bin2 | Body, Lid (Neon) | ground, centre | 1.35 × 1.525 × 1.35 → 2.16 × 2.44 × 2.16 (Body 1.1 × 1.35 × 1.1 → 1.76 × 2.16 × 1.76; Lid 1.35 × 0.18 → 2.16 × 0.288) | y from 16.16, x/z centre unchanged |

Rotations are unchanged (yaw 0). Benches grow along +X (Bench1) / −Z (Bench2), away from the
wall side their backrest faces. Seat top: 0.83 → 1.38 above the floor.

## 4. Apply script — 32 changes

`devtools/scalev80/apply_scale_v80.luau` is a dry run by default. `--apply` writes by exact
path and saves `rollback_v80.json`. `--rollback <json> --apply` restores sources, attributes,
part sizes and CFrames.

| Target | Change records |
| --- | --- |
| `ServerStorage` 3 helper Units | source rewrite + attribute `ScaleV80` each: 6 |
| `ServerStorage` 3 prop Packs | `parts` table rewrite + attribute `ScaleV80` each: 6 |
| `ReplicatedStorage.ScaleV80` | new ModuleScript (copy of `ScaleV80.luau`): 1 |
| `ServerScriptService.ZoneArtServer` | source hook + attribute `scale_v80`: 2 |
| `ServerScriptService.PropServer` | 3 source edits (plate offset, altar sign, guide spots) + attribute `scale_v80`: 4 |
| `ReplicatedStorage` | attribute `ScaleV80 = "0.82.0"`: 1 |
| `SafeZone.Benches` | 6 part edits (size + CFrame for 3 parts × 2 benches) + folder attribute: 7 |
| `SafeZone.Bins` | 4 part edits (size + CFrame for 2 parts × 2 bins) + folder attribute: 5 |
| **Total** | **32 change records** |

Second `--apply`: `no changes`. Place file size: 974,740 → 986,142 bytes. No BasePart added or
removed (2,051 before and after); instances 3,919 → 3,920 (one ModuleScript). Asset ids: 0 new,
0 removed.

## 5. Perf caps (`docs/PERF_V67.md`)

| Cap | Limit | 0.81.0 place | After apply | Headroom |
| --- | --- | --- | --- | --- |
| Workspace BaseParts + runtime parts | 3,000 | 2,051 + 893 = 2,944 | 2,944 | 56 |
| Instances | — | 3,919 | 3,920 | — |
| Draw-call proxy (grouped parts, units) | 3,000 | units worst 2,984; guardians 2,996 | unchanged | — |

The pass adds no BasePart and no draw call: scaled models keep their part count and material
count. The only new instance is one ModuleScript.

## 6. Renders — `promo/scale_v80/`

Box-proxy renders (headless Blender, fixed orthographic camera, 24 samples, same lights and
camera per pair, standard R15 dummy 5.457 studs beside every prop). Not Studio screenshots.

| File | Shows |
| --- | --- |
| `helper_stand_before_after.png` | helper_intern, helper_editor, helper_producer + R15 |
| `treadmill_before_after.png` | treadmill + R15 |
| `rebirth_altar_before_after.png` | rebirth_altar + R15 |
| `manhwa_stall_before_after.png` | manhwa_stall + R15 |
| `bench_before_after.png` | bench zone art (box proxy) + R15 |
| `safe_zone_before_after.png` | Bench2 + Bin1 static parts (from the saved place parts) + R15 |
| `kept_lineup_strip.png` | upgrade_board, lamp post, zone_sign, crate stack + R15 (after sizes) |
| `contact_sheet.png` | all strips, 1688 × 3636 |
| `raw/` | 12 single frames, 844 × 390 |

Raw frames come from `export_render_parts.luau` → `scene_parts.json`; `render_scale_v80.py`
renders; `compose_scale_v80.py` adds captions.

## 7. Verification

| Check | Result |
| --- | --- |
| Lune tests `scalev80_tests.luau` | **44 passed, 0 failed, 44 total** |
| Checker on 0.81.0 place (unpatched) | FAIL: 19 passed, 29 failed, 48 total |
| Checker on patched `/tmp` copy | PASS: 51 passed, 0 failed, 51 total (with `--baseline`) |
| Dry run on 0.81.0 place | 32 change(s), writes nothing |
| Apply on `/tmp` copy | saved 32 change(s); second apply: `no changes`; rollback: byte-identical 974,740 bytes |
| Tamper test | changed `rootHeight` + altar anchor → 2 failed checks, named |
| Place1.rbxl touched by tests | no (sha256 unchanged) |
| Gate `devtools/verify.sh` | **OVERALL: PASS (19/19 checks, 77.7s)**; Lune tests 880 passed, 0 failed (836 base + 44 scalev80); place inspection objects=3,919, parts=2,050 |

Checker covers: R15 rigs, part counts, `rootHeight` / `HipHeight`, bounds vs targets, feet on
ground, module present and version, ZoneArtServer hook, PropServer anchors, zone art bench
scale, static bench/bin bounds, part cap, no BasePart change, instances 3,919 → 3,920, asset
ids unchanged, `GameConfig.Version` untouched.

## 8. Publisher handoff

```
cd devtools
cp ../Place1.rbxl /tmp/place_scale_v80_baseline.rbxl
lune run scalev80/apply_scale_v80.luau            # dry run: 32 change(s)
lune run scalev80/apply_scale_v80.luau --apply    # writes Place1.rbxl + scalev80/rollback_v80.json
lune run scalev80/check_scale_v80.luau --baseline /tmp/place_scale_v80_baseline.rbxl
```

Then: bump `GameConfig.Version` to `0.82.0` (or the next number), run `devtools/verify.sh`,
open in Studio, check the phone view.

## 9. Not verified

- No Roblox Studio run and no phone play test. Bone rigs, accessory welds, humanoid physics,
  `ScaleTo` on rigged helpers and the `placeEntry` hook are checked by headless source and
  bounds only.
- Renders are box proxies, not in-engine screenshots. Material, lighting and neon look is not
  shown.
- Guide stand clearances (editor–producer gap 0.22, roof clearance 0.86) and the altar sign
  height are computed, not walked in game.
- 0.81.0 scan facts come from the saved scan report of the current `Place1.rbxl`; a later place
  edit can move paths and numbers.
- Helper proportions (chibi heads, narrow shoulders) stay after the uniform scale.
