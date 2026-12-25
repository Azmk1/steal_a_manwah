# R15 Base Plus Accessories - 0.76.0 (Roblox v68)

Release: 0.76.0, Roblox v68. Proof pack: p1 Newsstand Pack, all 9 units converted. The other 46 units and 6 guardians are unchanged in this stage.

## Rule

The character body is Roblox's standard R15 rig, used as-is: 16 standard R15 parts and the 15 canonical `Motor6D` joints, untouched, with `Humanoid.RigType = R15`. No body, limb or head shape is sculpted or modelled again. All modelling work is accessory meshes only: hair, clothes, face and small extras. Each accessory is its own mesh (`Acc_<Host>_<Kind>`) welded to one valid R15 host part (`Head`, `UpperTorso`, `LowerTorso`, `UpperArm`, `LowerArm`, `Hand`, `UpperLeg`, `LowerLeg`, `Foot`), so it follows that R15 joint when the unit animates.

## Pipeline

`blender/build_unit_accessories.py` (headless Blender) rebuilds a unit from its existing spec on the standard R15 base:

1. Creates the 16 plain R15 body boxes (12 triangles each, 192 body triangles, `skin` material) with the canonical R15 names, sizes and joint hierarchy from `tools/unitpipe/lib/r15_rig.mjs` / `docs/RIGS_V75.md`.
2. Reuses the existing unit builders (`unit_parts.py`, `unit_outfit.py`) through `AccessoryCtx`. Face goes to `Acc_Head_Face`, hair to `Acc_Head_Hair`, head extras to `Acc_Head_Extras`, clothes details to `Acc_<Host>_Clothes`, and overflow/silhouette extras to `Acc_<Host>_Extras`.
3. Main garment boxes/caps are skipped (`unit_outfit.py` `r15_accessories` flag); instead each clothed R15 host gets one base shell box (12 triangles) puffed over the body box with a per-host factor (torso 1.012/1.004, upper arm 1.020, lower arm 1.040, hand 1.025, upper leg 1.020, lower leg 1.045, foot 1.035) to cover the body box and avoid coplanar faces. Skirt outfits keep the pants colour on a hidden inner box (12 triangles) so the full spec colour set stays on the mesh; the visible shell stays the skirt colour.
4. `seamlock.py` locks each accessory to one R15 host; `unit_anim.py` binds each accessory to that host's canonical joint; `build_unit.py` writes the R15 rig with the accessories welded to the host parts.
5. Finalizes: 16 R15 parts, 15 canonical joints, accessory meshes `Acc_*` welded to valid R15 parts, official R15 clips `507766666` / `507777826` / `507767714`, height 5.4572 studs, plot size unchanged.
6. Exports `<id>.glb`, `<id>.clips.json`, `<id>.blend` and `build.json` (triangle counts, host list, accessory list) into `blender/units_v76/<id>/`.
7. `import_unit.mjs --r15` uploads the model to Roblox, writes `Unit_<modelAssetId>.lua` and the manifest entry. `apply_r15acc_v76.luau` swaps the 9 active modules and manifest rows in `Place1.rbxl`, keeps each card's `legacy` fallback on its original 0.75.0 module, and sets `GameConfig.Version = "0.76.0"`. `extract_scripts.luau` refreshes `devtools/extracted/`.

### Commands

Build one unit (repeat for p1-01..p1-09):

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python blender/build_unit_accessories.py -- \
  --spec blender/specs/p1-01.json --out blender/units_v76 --budget 3000
```

Upload one unit:

```bash
node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 \
  --glb blender/units_v76/p1-01/p1-01.glb \
  --clips blender/units_v76/p1-01/p1-01.clips.json \
  --name p1-01 --out blender/out/r15_units_v76
```

Apply to the place and refresh extracted scripts:

```bash
cd devtools
lune run r15acc76/apply_r15acc_v76.luau
lune run extract_scripts.luau
```

Collect built-model facts (for `spec-match`):

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python blender/tools/collect_model_facts.py -- \
  --units blender/units_v76 --guardians blender/guardians/out \
  --out blender/model_build_facts.json
```

Gate check and negative test:

```bash
cd devtools
node r15acc76/check_accessories_v76.mjs
node tests/r15acc_v76_negative_test.mjs
```

Before/after renders and contact sheet:

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python units/render_tiles.py -- --only p1-01,p1-02,p1-03,p1-04,p1-05,p1-06,p1-07,p1-08,p1-09 \
  --models blender/units_v76 --out promo/r15acc_v76/after --samples 8 --plot-bg
python3 devtools/r15acc76/make_contact_sheets.py
```

## Before/after numbers

"Before" is the 0.75.0 full-detail R15 model (body + sculpted outfit/hair/extras meshes). "After" is the 0.76.0 standard R15 body (192 triangles) plus accessory meshes only. Budget: accessory triangles only <= 3,000 per character.

| Unit | Before total tris | Before Acc_* parts | After body tris | After accessory tris | After total tris | After Acc_* parts | Under 3,000 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| p1-01 | 2,974 | 11 | 192 | 2,034 | 2,226 | 23 | yes |
| p1-02 | 2,962 | 11 | 192 | 2,682 | 2,874 | 23 | yes |
| p1-03 | 2,970 | 11 | 192 | 2,300 | 2,492 | 23 | yes |
| p1-04 | 2,990 | 11 | 192 | 2,196 | 2,388 | 23 | yes |
| p1-05 | 2,970 | 11 | 192 | 2,116 | 2,308 | 23 | yes |
| p1-06 | 2,978 | 12 | 192 | 2,858 | 3,050 | 24 | yes |
| p1-07 | 3,000 | 11 | 192 | 2,712 | 2,904 | 23 | yes |
| p1-08 | 2,978 | 12 | 192 | 2,416 | 2,608 | 24 | yes |
| p1-09 | 2,968 | 14 | 192 | 2,518 | 2,710 | 28 | yes |

Totals: 214 welded accessories; 21,832 accessory triangles; average 2,426 accessory triangles per unit; maximum 2,858 (p1-06), 142 below the 3,000 budget. Body triangles are 192 per unit (standard R15 base).

All 9 units keep the same ids, names, prices, income, odds, save fields, colours, silhouette, height (5.4572 studs) and plot size. The other 46 units and 6 guardians are untouched.

## Gate check

`devtools/r15acc76/check_accessories_v76.mjs` runs in `devtools/verify.sh` as `accessories-v76`. It checks each converted unit (p1-01..p1-09) in `extracted/` and `blender/units_v76/`:

- body is the standard R15 rig: 16 standard R15 parts, 15 canonical joints in the R15 hierarchy, `Humanoid.RigType = R15`, height 5.4572;
- every accessory is welded to one valid R15 part via its canonical joint, listed in the module, `UnitManifest`, `blender/r15_asset_ids.json` and `blender/r15_accessories_v76.json`;
- built GLB facts and `build.json` agree (16 body parts, accessory count, welded hosts, accessory triangle total <= 3,000);
- no interim/removed module is referenced.

`devtools/tests/r15acc_v76_negative_test.mjs` (10 checks) proves the gate fails on a non-standard R15 body, a renamed/missing joint, an accessory not welded to a valid R15 part, and an accessory over budget. The 0.75.0 rig audit (`rig-audit`) still passes.

## Renders

Before images (`promo/r15acc_v76/before/`), after images (`promo/r15acc_v76/after/`), and contact sheets (`promo/r15acc_v76/contact_sheet.png`, `contact_sheet_720w.png`) use the same look as `promo/look_v72` on a plain plot background, rendered with `units/render_tiles.py` and `devtools/r15acc76/make_contact_sheets.py`.

## Later stages

The same pipeline can convert the other 46 units and the 6 guardians: each needs a spec, the same build command, upload, manifest/module swap and gate row. Guardians reuse the same R15 base + accessory approach with their own larger accessory shapes and animation clips. This stage intentionally converts only the p1 proof pack.

## Limits

- Verified headlessly: build, spec match, R15 check, rig audit, new gate, negative test, renders and contact sheets. Not verified in Roblox Studio or on a phone.
- Phone checks for Azm: open the p1 pack units in game and confirm the R15 body moves cleanly (no gaps between accessories and body during idle/walk/run), colours match the old units, p1-02/04/06/07 skirts and p1-06 long coat read as before, and the plot size/height looks right next to untouched units.
