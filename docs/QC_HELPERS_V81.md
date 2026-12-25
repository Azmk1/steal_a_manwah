# Helper and NPC Proportion QC Pass — V81 (design and tooling only)

Scope: audit and fix the Studio Assistant helper NPCs so they stand next to standard R15 bodies without reading as chibi toys. **This design pass did not edit `Place1.rbxl`; the publisher applied the edit list with `devtools/qchelpersv81/apply_qchelpersv81.luau` in 0.101.0 (Roblox v96). This pass adds no part and uploads no asset ids.**

## 0. Helper count: brief vs repo

The brief says six helpers. The repo and `Place1.rbxl` contain **three** helper characters: Intern (`helper_intern`), Editor (`helper_editor`) and Producer (`helper_producer`). There are 3 propkit specs (`propkit/specs/helper_*.json`), 3 `PropManifest` helper entries and 3 `ServerStorage.Unit_<id>` modules (no other helper models exist in the place). This pass audits and fixes all three real rigs and does not invent three more. At runtime the stand shows those three models and each hired helper clones one of them, so every helper a player sees uses one of these three rigs.

- Pass marker: `ReplicatedStorage.QcHelpersV81 = "V81-QC-H"` (an attribute and an inserted pure ModuleScript, **not** a game version).
- Game version: `0.101.0` (Roblox v96); the pass itself does not change the version, the publisher does.
- Place after apply: 0 BaseParts added or removed (1,926 Workspace parts, 1,927 BaseParts total), 1 new ModuleScript (`ReplicatedStorage.QcHelpersV81`), total 2,819 / 3,000 parts, draw-call proxies 2,830 / 3,000.

## 1. Reference body: standard R15 (R15 dummy, scale 1)

Reference numbers are read from the repo's own standard R15 rig (`tools/unitpipe/lib/r15_rig.mjs`, same numbers as `blender/r15_spec.py` and `devtools/r15/R15Catalog.luau`). Units 5, 15 and 16 blind all checks with this table.

| Measure | Value (studs) |
| --- | --- |
| Total height | 5.4572 |
| Head size (X x Y x Z) | 1.159 x 1.182 x 1.1606 |
| Head height / total height | 0.2166 |
| Head centre / neck pivot Y | 4.8662 / 4.2904 |
| Neck offset from UpperTorso centre | 0.849 |
| Shoulder pivot | (-0.9716, 4.0389, 0), span 1.9432 |
| Hip pivot | (-0.5, 2.1924, 0), span 1.0 |
| Leg length (hip pivot to feet) | 2.1924 |
| Upper arm size | 1.0011 x 1.2416 x 1.0019 |
| Foot size | 1.0089 x 0.312 x 1.0011 |
| rootHeight / HipHeight | 3.1924 / 2.1924 |
| UpperTorso size | 1.9432 x 1.698 x 1.004 |
| LowerTorso size | 1.9914 x 0.4007 x 1.004 |

## 2. Audit of the real helper geometry (before)

Source of truth: the 16-row `rig` table in each live `ServerStorage.Unit_<id>` module (`devtools/extracted/ServerStorage.Unit_131820464673726.luau`, `Unit_72667551717722.luau`, `Unit_126150266012387.luau`). The module writes each loaded mesh part's `Size`, `CFrame`, `HipHeight` and each Motor6D pivot from this table, so these numbers are what the player actually sees. Helper triangle totals come from `asset_ids.json` (`helpers.*.triangles`). The 0.82.0 ScaleV80 pass already made every helper 5.4572 tall with feet on the floor; it could not change proportions.

### 2.1 Intern (`helper_intern`, `131820464673726`)

| Measure | Before (measured) | After (target) | Rule |
| --- | --- | --- | --- |
| Head size (X x Y x Z) | 1.4899 x 1.7603 x 1.3736 | 1.2169 x 1.2411 x 1.2186 | 1.0-1.1x R15 head |
| Head scale vs R15 (X / Y / Z) | 1.2855 / 1.4893 / 1.1835 | 1.05 / 1.05 / 1.05 | 1.00-1.10 |
| Head height / total height | 1.4893 | 1.05 | R15 0.2166, ratio 1.0-1.1x |
| Head centre Y / head bottom Y | 4.577 / 3.6968 | 4.8958 / 4.2753 | R15 centre 4.8662, bottom 4.2752 (torso top 4.2904) |
| Head pivot (neck) Y / neck offset | 3.6328 / 0.4187 | 4.2904 / 0.849 | 4.2904 / 0.849 |
| Shoulder pivot Y / half span | 3.3398 / 0.7592 | 4.0389 / 0.9716 | 4.0389 / 0.9716 |
| Hip pivot Y / half span | 1.9567 / 0.4164 | 2.1924 / 0.5 | 2.1924 / 0.5 |
| Total height (feet to head top) | 5.4572 (feet 0.0) | 5.5164 (feet -0.0001) | 5.4572 +/- 2% (5.3481..5.5663) |
| Leg length (hip pivot to feet) | 1.9567 | 2.1925 | 2.1924 |
| Arm thickness upper (X x Y x Z) | 0.8529 x 0.9846 x 0.567 | 1.0011 x 1.2416 x 1.0019 | 1.0011 x 1.2416 x 1.0019 |
| Lower arm thickness X | 0.5065 | 1.0011 | 1.0011 |
| Hand size (L / R) | 0.548 x 0.6417 x 0.6892 / 0.548 x 0.7022 x 0.5979 | 0.9843 x 0.3158 x 1.0283 / 0.9843 x 0.3158 x 1.0283 | 0.9843 x 0.3158 x 1.0283 |
| Foot size (X x Y x Z) | 0.6963 x 0.516 x 1.1945 | 1.0089 x 0.312 x 1.0011 | 1.0089 x 0.312 x 1.0011 |
| Foot centre Z | -0.2301 | 0.0 | 0 |
| UpperTorso size | 1.9703 x 1.2574 x 1.0035 | 1.9432 x 1.698 x 1.004 | 1.9432 x 1.698 x 1.004 |
| LowerTorso size | 1.4567 x 0.6204 x 0.8576 | 1.9914 x 0.4007 x 1.004 | 1.9914 x 0.4007 x 1.004 |
| rootHeight / HipHeight | 2.2497 / 2.0717 | 3.1924 / 2.1924 | 3.1924 / 2.1924 |

Head against R15: before the head bottom sits at 3.6968 versus the R15 torso top 4.2904 (it sinks 0.5936 studs into the chest) and the head centre is -0.2892 studs below the R15 head centre. After, the head bottom stays on the R15 line 4.2753 and the head centre is 4.8958; the head is 1.05x the R15 head (1.05x height) so the hair and face stay readable. The neck pivot stays at 4.2904.

### 2.2 Editor (`helper_editor`, `72667551717722`)

| Measure | Before (measured) | After (target) | Rule |
| --- | --- | --- | --- |
| Head size (X x Y x Z) | 1.5991 x 1.6253 x 1.5271 | 1.2517 x 1.2766 x 1.2534 | 1.0-1.1x R15 head |
| Head scale vs R15 (X / Y / Z) | 1.3797 / 1.375 / 1.3158 | 1.08 / 1.08 / 1.08 | 1.00-1.10 |
| Head height / total height | 1.375 | 1.08 | R15 0.2166, ratio 1.0-1.1x |
| Head centre Y / head bottom Y | 4.6445 / 3.8318 | 4.9135 / 4.2752 | R15 centre 4.8662, bottom 4.2752 (torso top 4.2904) |
| Head pivot (neck) Y / neck offset | 3.7669 / 0.4344 | 4.2904 / 0.849 | 4.2904 / 0.849 |
| Shoulder pivot Y / half span | 3.4635 / 0.858 | 4.0389 / 0.9716 | 4.0389 / 0.9716 |
| Hip pivot Y / half span | 2.0292 / 0.4454 | 2.1924 / 0.5 | 2.1924 / 0.5 |
| Total height (feet to head top) | 5.4572 (feet 0.0) | 5.5519 (feet -0.0001) | 5.4572 +/- 2% (5.3481..5.5663) |
| Leg length (hip pivot to feet) | 2.0292 | 2.1925 | 2.1924 |
| Arm thickness upper (X x Y x Z) | 1.0162 x 1.0217 x 0.7171 | 1.0011 x 1.2416 x 1.0019 | 1.0011 x 1.2416 x 1.0019 |
| Lower arm thickness X | 0.6135 | 1.0011 | 1.0011 |
| Hand size (L / R) | 0.5676 x 0.4563 x 0.56 / 0.5676 x 0.7117 x 0.6342 | 0.9843 x 0.3158 x 1.0283 / 0.9843 x 0.3158 x 1.0283 | 0.9843 x 0.3158 x 1.0283 |
| Foot size (X x Y x Z) | 0.8263 x 0.5349 x 1.2389 | 1.0089 x 0.312 x 1.0011 | 1.0089 x 0.312 x 1.0011 |
| Foot centre Z | -0.239 | 0.0 | 0 |
| UpperTorso size | 2.1853 x 1.3044 x 1.0588 | 1.9432 x 1.698 x 1.004 | 1.9432 x 1.698 x 1.004 |
| LowerTorso size | 2.1143 x 0.9944 x 1.1876 | 1.9914 x 0.4007 x 1.004 | 1.9914 x 0.4007 x 1.004 |
| rootHeight / HipHeight | 2.3326 / 2.1481 | 3.1924 / 2.1924 | 3.1924 / 2.1924 |

Head against R15: before the head bottom sits at 3.8318 versus the R15 torso top 4.2904 (it sinks 0.4586 studs into the chest) and the head centre is -0.2217 studs below the R15 head centre. After, the head bottom stays on the R15 line 4.2752 and the head centre is 4.9135; the head is 1.08x the R15 head (1.08x height) so the hair and face stay readable. The neck pivot stays at 4.2904.

### 2.3 Producer (`helper_producer`, `126150266012387`)

| Measure | Before (measured) | After (target) | Rule |
| --- | --- | --- | --- |
| Head size (X x Y x Z) | 1.5124 x 1.7212 x 1.4488 | 1.2285 x 1.2529 x 1.2302 | 1.0-1.1x R15 head |
| Head scale vs R15 (X / Y / Z) | 1.3049 / 1.4562 / 1.2483 | 1.06 / 1.06 / 1.06 | 1.00-1.10 |
| Head height / total height | 1.4562 | 1.06 | R15 0.2166, ratio 1.0-1.1x |
| Head centre Y / head bottom Y | 4.5966 / 3.736 | 4.9017 / 4.2752 | R15 centre 4.8662, bottom 4.2752 (torso top 4.2904) |
| Head pivot (neck) Y / neck offset | 3.6724 / 0.4239 | 4.2904 / 0.849 | 4.2904 / 0.849 |
| Shoulder pivot Y / half span | 3.3756 / 0.8373 | 4.0389 / 0.9716 | 4.0389 / 0.9716 |
| Hip pivot Y / half span | 1.9777 / 0.4345 | 2.1924 / 0.5 | 2.1924 / 0.5 |
| Total height (feet to head top) | 5.4572 (feet 0.0) | 5.5282 (feet -0.0001) | 5.4572 +/- 2% (5.3481..5.5663) |
| Leg length (hip pivot to feet) | 1.9777 | 2.1925 | 2.1924 |
| Arm thickness upper (X x Y x Z) | 1.0249 x 0.9963 x 0.6995 | 1.0011 x 1.2416 x 1.0019 | 1.0011 x 1.2416 x 1.0019 |
| Lower arm thickness X | 0.5988 | 1.0011 | 1.0011 |
| Hand size (L / R) | 0.5543 x 0.4451 x 0.5458 / 0.5543 x 1.9968 x 0.5511 | 0.9843 x 0.3158 x 1.0283 / 0.9843 x 0.3158 x 1.0283 | 0.9843 x 0.3158 x 1.0283 |
| Foot size (X x Y x Z) | 0.8055 x 0.5214 x 1.2072 | 1.0089 x 0.312 x 1.0011 | 1.0089 x 0.312 x 1.0011 |
| Foot centre Z | -0.2332 | 0.0 | 0 |
| UpperTorso size | 2.1303 x 1.2708 x 1.0461 | 1.9432 x 1.698 x 1.004 | 1.9432 x 1.698 x 1.004 |
| LowerTorso size | 1.8431 x 1.1118 x 1.1362 | 1.9914 x 0.4007 x 1.004 | 1.9914 x 0.4007 x 1.004 |
| rootHeight / HipHeight | 2.2745 / 2.0943 | 3.1924 / 2.1924 | 3.1924 / 2.1924 |

Head against R15: before the head bottom sits at 3.736 versus the R15 torso top 4.2904 (it sinks 0.5544 studs into the chest) and the head centre is -0.2696 studs below the R15 head centre. After, the head bottom stays on the R15 line 4.2752 and the head centre is 4.9017; the head is 1.06x the R15 head (1.06x height) so the hair and face stay readable. The neck pivot stays at 4.2904.

## 3. Fault table (numbered H1 to H16)

| Fault | Title | Helpers | Measured (before) | Target | Severity |
| --- | --- | --- | --- | --- | --- |
| H1 | Head too tall | all 3 | head height 1.3750-1.4893x R15 head (1.49 Intern, 1.38 Editor, 1.46 Producer) | 1.00-1.10x | high |
| H2 | Head too wide and deep | all 3 | head width 1.2855-1.3797x, depth 1.1835-1.3258x R15 head | 1.00-1.10x | high |
| H3 | Head sits too low against the R15 torso | all 3 | head bottom 3.6968 / 3.8318 / 3.7360 vs R15 torso top 4.2904; head centre 0.2217-0.2892 below R15 head centre | head bottom on R15 head bottom line 4.2752; head centre = R15 centre + (scale-1) x half R15 head height | high |
| H4 | Neck joint too low | all 3 | Neck pivot 3.6328 / 3.7669 / 3.6724 vs 4.2904; offset from UpperTorso centre 0.4187-0.4344 vs 0.849 | Neck pivot 4.2904, offset 0.849 | high |
| H5 | Shoulders too narrow | all 3 | shoulder pivot x 0.7592 / 0.8580 / 0.8373 vs 0.9716 (0.78x / 0.88x / 0.86x R15 span) | x 0.9716, span 1.9432 | high |
| H6 | Shoulders and arms sit too low | all 3 | shoulder pivot y 3.3398 / 3.4635 / 3.3756 vs 4.0389 (-0.5754 to -0.6991) | 4.0389 | high |
| H7 | Torso walls do not match R15 | all 3 | UpperTorso height 1.2574 / 1.3044 / 1.2708 vs 1.698; LowerTorso height 0.6204 / 0.9944 / 1.1118 vs 0.4007; torso z centre -0.03 to -0.04 | R15 UpperTorso 1.9432 x 1.698 x 1.004, LowerTorso 1.9914 x 0.4007 x 1.004 | high |
| H8 | Hip joints too low and too narrow | all 3 | hip pivot y 1.9567 / 2.0292 / 1.9777 vs 2.1924; x 0.4164 / 0.4454 / 0.4345 vs 0.5 | y 2.1924, x 0.5 | high |
| H9 | Legs too short | all 3 | hip pivot to feet 1.9567 / 2.0292 / 1.9777 vs 2.1924 (0.89x-0.93x) | 2.1924 | medium |
| H10 | Arms too thin | all 3 | upper arm z 0.5670 / 0.7171 / 0.6995 vs 1.0019; lower arm x 0.5065 / 0.6135 / 0.5988 vs 1.0011 | upper arm 1.0011 x 1.2416 x 1.0019, lower arm 1.0011 x 1.1175 x 1.0019 | medium |
| H11 | Hands and held props off the R15 hand box | all 3 | hands 0.548-0.568 wide vs 0.9843; Producer right hand 1.9968 tall holds the cane; notepad/pencil in Intern hands | R15 hand 0.9843 x 0.3158 x 1.0283; props ride the standard hand part | medium |
| H12 | Feet too narrow, tall and long, shifted forward | all 3 | foot 0.6963-0.8263 x 0.5160-0.5349 x 1.1945-1.2389 vs 1.0089 x 0.312 x 1.0011; z centre -0.23 to -0.24 vs 0 | 1.0089 x 0.312 x 1.0011, z centre 0 | medium |
| H13 | Rig height settings not R15 | all 3 | rootHeight 2.2497 / 2.3326 / 2.2745 vs 3.1924; HipHeight 2.0717 / 2.1481 / 2.0943 vs 2.1924 | rootHeight 3.1924, HipHeight 2.1924 | high |
| H14 | Helper bodies are a hand-built chibi kit, not standard R15 body plus accessories | all 3 | propkit/build_helper.py models every body part from scratch (16 custom-proportion R15 parts, 15,412-15,888 triangles) | standard R15 body (192 triangles) plus accessories only; this pass scales the R15-sized hosts and attachment points without modelling a new body | high |
| H15 | Accessory triangle cost far over the 3,000 cap | all 3 | accessory triangles 15,452 / 15,220 / 15,696 (x5.07-x5.23 the 3,000 cap) | <= 3,000 accessories per helper (proposed rebuild 2,400 / 2,600 / 2,800) | high |
| H16 | Helper total height is only right because of the 0.82.0 uniform scale | all 3 | total height 5.4572 = 1.000x R15 (pass), but proportion is 4.6 / 5.0 / 5.15 chibi kit x 1.18 / 1.09 / 1.06 | 5.4572 +/- 2% with standard R15 proportions | info |

Pass row (not a fault): total height before is 5.4572 = 1.000x R15 on all three, feet at y = 0, 16 R15 part names and 15 canonical joint names, `Humanoid.RigType = R15`. The 0.82.0 uniform scale got the height right; H1-H16 are the proportion, attachment and budget faults left.

## 4. Proposed fix per helper (standard R15 body + scaled accessories)

Rule from AGENTS.md (0.78.0): the body is always Roblox's standard R15 rig as-is; we never model the body rig from scratch. The fix keeps the standard R15 body rows (`devtools/qchelpersv81/QcHelpersV81.luau` `R15Rig`, 16 parts, 15 canonical joints, 192 body triangles) and only scales the helper's accessory-bearing parts and their attachment points:

- **Body rows**: LowerTorso, UpperTorso, both arms, both hands, both legs and both feet take the exact R15 sizes, rest centres and joint pivots (shoulders at +/-0.9716, y 4.0389; hips at +/-0.5, y 2.1924; feet at y 0; arm thickness 1.0011 x 1.2416 x 1.0019; foot 1.0089 x 0.312 x 1.0011).
- **Accessory hosts / scaled parts**: Head is the one part off the R15 box because hair, face, glasses and head extras ride on it. It is scaled about the standard R15 head bottom line (4.2752), keeping the standard neck pivot (0, 4.2904, 0) and head x/z centre 0: Intern x1.05, Editor x1.08, Producer x1.06. That keeps the head in the 1.0-1.1x band and the total height inside 2% of R15 (see table below).
- **Attachment points**: every joint pivot (neck, shoulders, elbows, wrists, hips, knees, ankles) is the standard R15 pivot. `Unit.rootHeight` becomes 3.1924 and `humanoid.HipHeight` becomes 2.1924 on all three.
- **Held items and clothes**: hoodie, blazer, skirt, suit, lanyard, badge, glasses, watch, notepad, pencil and cane ride their host part boxes (hands, torso, head, legs, feet) and scale with them. No new mesh is modelled in this pass; the loaded helper mesh parts are re-sized and re-attached by the module's own rig table.

| Helper | Head scale | New head size (X x Y x Z) | New total height | vs R15 | Why this factor |
| --- | ---: | --- | ---: | ---: | --- |
| Intern | x1.05 | 1.2169 x 1.2411 x 1.2186 | 5.5164 | +1.08% | tousled hair and hoodie collar need 5% over the R15 head; face and hair stay readable |
| Editor | x1.08 | 1.2517 x 1.2766 x 1.2534 | 5.5519 | +1.74% | navy bob, glasses and the pen behind the ear sit on the head part; 8% keeps them readable |
| Producer | x1.06 | 1.2285 x 1.2529 x 1.2302 | 5.5282 | +1.3% | slick hair and suit collar need 6% over the R15 head; cane and watch are the biggest extras |

### 4.1 Triangle budget (3,000 accessory triangles, body 192)

Live helper assets are full chibi models, so their whole mesh is the body plus clothes/hair/props. Recost against the R15 Base Plus Accessories rule (body 192 triangles, accessories <= 3,000):

| Helper | Live total tris | R15 body | Live accessory tris | Over 3,000 cap | Change by this pass | Proposed rebuild accessory cap | Proposed total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Intern | 15,644 | 192 | 15,452 | +12,452 | 0 (rig table only, no mesh edit) | 2,400 | 2,592 |
| Editor | 15,412 | 192 | 15,220 | +12,220 | 0 (rig table only, no mesh edit) | 2,600 | 2,792 |
| Producer | 15,888 | 192 | 15,696 | +12,696 | 0 (rig table only, no mesh edit) | 2,800 | 2,992 |

- **Stage 1 (this apply)**: 0 triangles added or removed. The mesh is not edited; the 54 source edits only change rig sizes, centres, pivots, rootHeight and HipHeight. The helper stays over the 3,000 accessory cap until stage 2.
- **Stage 2 (proposal, not uploaded by this pass)**: rebuild each helper as the standard R15 body (192 tris) plus accessories only, with accessory caps 2,400 (Intern) / 2,600 (Editor) / 2,800 (Producer), all at or under 3,000 (x5.07-x5.23 cut from today). The existing `blender/build_unit_accessories.py` pipeline with a 3,000 polycut budget is the target builder; this pass does not upload anything and does not invent asset ids.

## 5. Apply tooling (`devtools/qchelpersv81/`)

| File | Purpose |
| --- | --- |
| `build_qchelpersv81.py` | Builds the audit, pure module, render scene and this doc from the live rig tables |
| `QcHelpersV81.luau` | Pure module: R15 reference, per-helper edit list (beforeRig/afterRig, rootHeight, HipHeight, triangle cost), faults, pure `patchSource` / `metrics` / `checkRig` functions; inserted into `ReplicatedStorage` |
| `apply_qchelpersv81.luau` | Dry run by default; `--apply` writes `Place1.rbxl` + rollback JSON; marker `QcHelpersV81 = V81-QC-H`; second run is a no-op; `--rollback <json> --apply` restores byte-identical file |
| `check_qchelpersv81.luau` | Read-only place check, PASS or FAIL per case, writes `check_report.txt` |
| `check_report.txt` | Captured pending check, dry run, temp apply, applied check, second apply, rollback + `cmp` |
| `render_qchelpers_v81.py` | Blender Cycles CPU software renderer (800x800, helper next to standard R15 dummy, front + side) |
| `compose_qchelpers_v81.py` | Labels, contact sheet, `promo/qchelpers_v81/README.md`, `render_report.json` |
| `audit_v81.json`, `render_scene.json` | Machine-readable audit and scene data |
| `devtools/tests/qchelpersv81_tests.luau` | Failing-first Lune tests, registered in `devtools/verify.mjs` |

### 5.1 Edits in the apply list

- 3 helper modules x 18 edits = 54 source edits: 16 rig rows each (beforeRig -> afterRig) + `Unit.rootHeight` + `humanoid.HipHeight`.
- 1 new ModuleScript `ReplicatedStorage.QcHelpersV81` (source = `devtools/qchelpersv81/QcHelpersV81.luau`) with attribute `QcHelpersV81 = V81-QC-H`.
- 1 attribute on `ReplicatedStorage`: `QcHelpersV81 = V81-QC-H`; the same attribute on each of the 3 patched helper modules.
- Total change records: 54 source edits + 1 insert + 4 markers = 59. Second `--apply` prints `already applied (V81-QC-H)` and writes nothing. Partial state fails closed.
- Untouched: helper `modelAssetId`s and animation ids, `PropManifest`, `GameConfig`, save fields, prices, income, units, guardians, movement, audio, UI, VFX, terrain, other scripts.
- Parts and proxies: 0 BaseParts added or removed (1,926 Workspace parts, 1,927 BaseParts total), 0 GUI/light/texture proxies added, 1 ModuleScript added (instances 4,198 -> 4,199). Totals stay 2,819 / 3,000 parts and 2,830 / 3,000 draw-call proxies.

### 5.2 Publisher commands (from the repo root or `devtools/`)

```bash
cp Place1.rbxl /tmp/place_qchelpers_v81_baseline.rbxl
lune run devtools/qchelpersv81/apply_qchelpersv81.luau                                      # dry run, writes nothing
lune run devtools/qchelpersv81/apply_qchelpersv81.luau --apply                              # writes Place1.rbxl + devtools/qchelpersv81/rollback_qchelpersv81.json
lune run devtools/qchelpersv81/check_qchelpersv81.luau --place Place1.rbxl                 # applied proof, writes check_report.txt
lune run devtools/qchelpersv81/apply_qchelpersv81.luau --rollback devtools/qchelpersv81/rollback_qchelpersv81.json --apply
# from devtools/ the same commands with qchelpersv81/... paths and ../Place1.rbxl
```

Applied status (0.101.0, Roblox v96): dry run wrote nothing; `--apply` wrote `Place1.rbxl` (sha256 `c9c7458ecc590b8e203c2a08feb56dafb43a8d24d98f29129cf2f475d06ea5b7` right after the helper apply; `97987a6a2eff2e84079ed1d1274ef557c3ceb3ed7fcc615157df63a21437740e` after the 0.101.0 version bump and formatted `QcHelpersV81` module); a second `--apply` changed nothing; `check_qchelpersv81.luau --place Place1.rbxl` passed 43/43 in state=applied; rollback manifest is `devtools/qchelpersv81/rollback_qchelpersv81.json` (byte-identical rollback proven on temp copies).

## 6. Renders (software, not Studio)

`promo/qchelpers_v81/` holds 12 frames: for each of the 3 real helpers, a before and an after frame, from the front and from the side, with a standard R15 dummy standing beside the helper at the same camera distance (800x800, Blender Cycles CPU). `ref_helper_*.png` are the existing propkit preview reference sheets used first; the before/after frames are our own renders. `contact_sheet.png` puts every pair together, `render_report.json` records the frames and the fact they are not Studio screenshots.

## 7. Verification

- `devtools/tests/qchelpersv81_tests.luau` (registered in `devtools/verify.mjs`): at least 12 failing-first tests (audit, targets, triangle recost, apply dry run/idempotent/rollback, tamper detection, partial-state fail-closed, check report, renders, doc, registration).
- `cd devtools && ./verify.sh` must print `OVERALL: PASS (19/19 checks ...)` and all Lune tests pass.
- `check_report.txt` records the real applied place check (43 passed, 0 failed, state=applied, GameConfig 0.101.0); pending, dry-run, second-apply no-op and byte-identical rollback runs are checked by `devtools/tests/qchelpersv81_tests.luau`.

## 8. What a player sees (plain words)

After the publisher applies and publishes, the helpers at the stand and in plots look like normal adults next to the standard R15 players and units: no more giant chibi heads, arms and shoulders sit at human height, hips and legs match, and the feet are standard R15 feet. Heads stay a little bigger than R15 (5-8%) so hair and face still read at phone distance. Their held items (cane, notepad, pencil, glasses, watch) ride the standard hand and head boxes, so they look more compact than before. Prices, income, helper tiers, idle/walk clips, the helper stand, units, guardians, terrain, HUD and audio do not change, and parts and draw calls do not grow. Until you apply and publish, players see no change at all.

## 9. Not verified

- No Roblox Studio run. The 0.101.0 build was published as Roblox v96. Mesh behaviour on the real uploaded helper assets (how MeshParts look when re-sized from the rig table to the R15 rows) is checked headless from module source, not viewed in Studio. Exact manual check: stand at the helper stand and next to a plot helper, compare with your avatar; look for stretched accessories such as the Producer cane or Intern notepad, which ride the standard hand box.
- Renders are box proxies built from the real rig rows and spec colours, not the uploaded mesh and not Studio screenshots.
- The 3,000 accessory triangle cap is not met by the live helper meshes (H15); stage 2 rebuild and upload are the fix.


## 10. Stage 2 rebuild: standard R15 body plus accessories (design, models, uploads)

This stage rebuilds the 3 real helpers (Intern, Editor, Producer) as the untouched standard Roblox R15 body (16 parts, 15 canonical joints, **192 body triangles**, height 5.4572 studs = 1.0x R15) plus welded accessories only, under the 3,000 accessory triangle rule. It never edits `Place1.rbxl` and never publishes. The old helper model ids stay as the legacy fallback.

### 10.1 Builder

- `devtools/qchelpersv81/s2/build_helper_stage2.py` runs inside headless Blender 4.5 and reuses `blender/build_unit_accessories.py` (`AccessoryCtx`, `build_face`, `build_hair`, `build_head_extras`, `build_torso`, `build_lower`, `build_arm`, `build_leg`, the seam-lock polycut and GLB export). It adds one helper extras step per helper (Intern: hoodie collar/drawstrings/pocket, lanyard + ID badge, glasses, watch, notepad in the left hand, pencil in the right hand; Editor: gold pocket square/lapel pin/buttons, red pen behind the right ear and in the right hand, gold glasses, navy bob + hairclip, pencil skirt; Producer: purple fedora, gold watch with cyan dot, dark cane with gold handle and tip in the right hand, gold tie/buttons/pocket square, suit coat tails).
- Specs live in `devtools/qchelpersv81/s2/specs/helper_*.json`; outputs in `devtools/qchelpersv81/s2/models/<helper>/` (`<helper>.glb`, `.clips.json`, `.blend`, `build.json`).
- Held props (notepad, pencil, pen, cane) and the watches ride the standard R15 hand and lower-arm boxes; glasses, hair and hat ride the R15 head box. No body part is modelled or scaled.

### 10.2 Before and after triangle counts

| Helper | Old model id (legacy) | New model id (stage 2) | Before total | Before accessories | Body | New accessories | Cap | New total | Under 3,000 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Intern (`helper_intern`) | 131820464673726 | 137422559062990 | 15,644 | 15,452 | 192 | 2,360 | 2,400 | 2,552 | yes |
| Editor (`helper_editor`) | 72667551717722 | 126501349164833 | 15,412 | 15,220 | 192 | 2,008 | 2,600 | 2,200 | yes |
| Producer (`helper_producer`) | 126150266012387 | 123389423812832 | 15,888 | 15,696 | 192 | 2,142 | 2,800 | 2,334 | yes |

All 3 models were uploaded with the Open Cloud Assets API (`POST https://apis.roblox.com/assets/v1/assets`, creator group 5809182, short display names `R15 Unit Helper Intern`, `R15 Unit Helper Editor`, `R15 Unit Helper Producer`) and are **Approved** (state Active, revision 1). Ids, hashes and approval state: `devtools/qchelpersv81/s2/asset_ids_s2.json`. The old helper ids and their `ServerStorage.Unit_<oldId>` modules stay in place as the legacy fallback.

### 10.3 Mapping module, check and tests

- `devtools/qchelpersv81/s2/QcHelpersV81S2.luau`: pure mapping (no Roblox APIs) of helper key -> new model id, module name, legacy id/module, cap, triangle counts. Marker `QcHelpersV81S2 = "V81-QC-H-S2"`.
- `devtools/qchelpersv81/s2/check_helpers_s2.luau`: read-only check (mapping, assets, built models, GLB hashes, module sources, place state pending/applied, renders, docs, gate and apply guards). Prints `HELPERS S2 CHECK: PASS (...)`. Wired into `devtools/verify.mjs` as the `helpers-s2` check.
- `devtools/tests/qchelpersv81_s2_tests.luau`: failing-first Lune tests (registered in `devtools/verify.mjs`): caps 2,400 / 2,600 / 2,800, R15 body untouched (192 tris), old ids kept as legacy, asset ids Approved in group 5809182, real apply dry run / apply / second-apply no-op / byte-identical rollback on a `/tmp` copy, tamper detection, renders, docs and gate.
- `devtools/qchelpersv81/s2/modules/Unit_<newId>.luau`: the 3 generated standard R15 helper modules (16 R15 parts, 15 joints, welded accessories, official R15 clips).

### 10.4 Renders

`promo/qchelpers_v81/s2/` holds 18 software renders (Blender 4.5 Cycles CPU, 800x800, front / side / 3/4, helper next to a standard R15 dummy, same camera): `<helper>_<before|after>_<view>.png`, one reference sheet per helper `<helper>_refsheet_s2.png`, `contact_sheet_s2.png`, `README.md`. `before` frames are box proxies built from the live chibi helper rig rows (`devtools/qchelpersv81/render_scene.json`) with the propkit spec colours; `after` frames are the built stage 2 `.blend` models (R15 body + welded accessories) in rest pose. They are software renders, not Roblox Studio screenshots.

### 10.5 Publisher commands (place owner only; from the repo root)

```bash
cp Place1.rbxl /tmp/place_qchelpers_s2_baseline.rbxl
lune run devtools/qchelpersv81/s2/apply_qchelpersv81_s2.luau                         # dry run, writes nothing
lune run devtools/qchelpersv81/s2/apply_qchelpersv81_s2.luau --apply                 # writes Place1.rbxl + devtools/qchelpersv81/s2/rollback_qchelpersv81_s2.json
lune run devtools/qchelpersv81/s2/check_helpers_s2.luau                              # applied proof
lune run devtools/qchelpersv81/s2/apply_qchelpersv81_s2.luau --rollback devtools/qchelpersv81/s2/rollback_qchelpersv81_s2.json --apply
cd devtools && lune run extract_scripts.luau && ./verify.sh
```

The apply inserts `ServerStorage.Unit_<newId>` for the 3 helpers, points `PropManifest.helpers[*]` at the new `modelAssetId` / `moduleName`, adds `legacy = { modelAssetId, moduleName, animations }` with the old ids, sets the marker and leaves prices, income, tiers, animations, `GameConfig.Version`, units, guardians, movement, audio, UI, VFX and terrain untouched. It is idempotent (second run prints `already applied (V81-QC-H-S2)`) and fails closed on a partial state.

Applied status (0.102.0, Roblox v97): dry run wrote nothing; `--apply` wrote `Place1.rbxl` (sha256 `6989def3bb6a14d16336f60b76ee58150742fac6619a88cc710365b9512cf838` right after the stage 2 helper apply; `b8c49d5e06eb6181d7c6288496909fc807bd4f02ea35296d7cde7b7182166f3f` after the 0.102.0 version bump); a second `--apply` changed nothing; `check_helpers_s2.luau` passes 13/13 in state=applied; the 3 legacy `Unit_<oldId>` modules stay in ServerStorage; rollback manifest is `devtools/qchelpersv81/s2/rollback_qchelpersv81_s2.json`. Workspace stays 1,926 parts, total 2,819 / 3,000, proxies 2,830 / 3,000 (instances 4,199 -> 4,202). Published as Roblox v97.

### 10.6 Not verified

- No Roblox Studio run. Accessory deformation on the live idle and walk clips is not seen headless. Manual check: apply, stand at the helper stand and next to a plot helper, watch all 3 helpers in idle and walk and confirm the notepad/pencil (Intern), pen (Editor) and cane (Producer) stay on the R15 hands without clipping, the glasses and fedora stay on the R15 head, and the old helper modules are still in `ServerStorage` as fallback.
- Renders are software renders of the built `.blend` in rest pose, not Studio screenshots and not the uploaded mesh in motion.
