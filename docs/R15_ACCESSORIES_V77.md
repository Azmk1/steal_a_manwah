# R15 Base Plus Accessories Packs 2 to 6 - 0.77.0 (Roblox v69)

Release: 0.77.0, Roblox v69. All **55 unit characters** now use the R15 base plus accessories pipeline: p1 Newsstand Pack was converted in 0.76.0, and this stage converts the remaining **46 units** (all of p2 Bookstore Pack, p3 Print Run Pack, p4 Studio Pack, p5 Archive Pack and p6 Finale Pack). The 6 guardians are unchanged and not started in this stage.

## Rule

Unchanged from 0.76.0: every character body is Roblox's own standard R15 rig, used as-is (16 standard R15 parts, 15 canonical `Motor6D` joints, `Humanoid.RigType = R15`). No body, limb or head shape is modelled or sculpted. All modelling work is accessory meshes only: hair, clothes, face and small extras. Each accessory is its own mesh (`Acc_<Host>_<Kind>`) welded to one valid R15 host part (`Head`, `UpperTorso`, `LowerTorso`, `UpperArm`, `LowerArm`, `Hand`, `UpperLeg`, `LowerLeg`, `Foot`), so it follows that R15 joint when the unit animates.

## Pipeline

Same pipeline as `docs/R15_ACCESSORIES_V76.md`: `blender/build_unit_accessories.py` builds the 16 plain R15 body boxes (12 triangles each, 192 body triangles) and fits accessory-only meshes to that rig from the existing unit spec. Clothes use the per-host base shell, hair/face/extras are separate `Acc_*` meshes, `seamlock.py` locks each accessory to one host and the build writes the R15 rig with accessories welded to their host parts. Each unit keeps its existing id, name, price, income, odds, save fields, colours, silhouette, height (5.4572 studs), plot size and official R15 clips.

This stage (`0.77.0`) built p2-p6 in bounded batches (one pack at a time) into `blender/units_v77/<id>/`, uploaded each with `import_unit.mjs --r15 --groupId 5809182`, then patched the place with `devtools/r15acc77/apply_r15acc_v77.luau` (inserts the 46 new `ServerStorage.Unit_<modelAssetId>` modules, points `UnitManifest` active ids at them and keeps each card's previous 0.75.0/0.76.0 module as `legacy`, sets `GameConfig.Version = "0.77.0"`). `extract_scripts.luau` refreshed `devtools/extracted/` (406 scripts). `blender/r15_accessories_v77.json` now lists all 55 converted units, and `blender/r15_accessories_v76.json` stays as the historical p1 registry.

### Commands

Build one unit (repeat for the 46 ids p2-01..p6-10):

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python blender/build_unit_accessories.py -- \
  --spec blender/specs/p2-01.json --out blender/units_v77 --budget 3000
```

Upload one unit:

```bash
node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 \
  --glb blender/units_v77/p2-01/p2-01.glb \
  --clips blender/units_v77/p2-01/p2-01.clips.json \
  --name p2-01 --out blender/out/r15_units_v77_p2
```

Apply to the place and refresh extracted scripts:

```bash
cd devtools
lune run r15acc77/apply_r15acc_v77.luau
lune run extract_scripts.luau
```

Gate check and negative test:

```bash
cd devtools
node r15acc76/check_accessories_v76.mjs
node tests/r15acc_v76_negative_test.mjs
```

Before/after renders and pack contact sheets:

```bash
blender/blender --background --factory-startup --python-exit-code 1 \
  --python units/render_tiles.py -- --only p2-01,p2-02,p2-03,p2-04,p2-05,p2-06,p2-07,p2-08,p2-09 \
  --models blender/units_v77 --out promo/r15acc_v77/after --samples 8 --plot-bg
python3 devtools/r15acc77/make_contact_sheets.py
```

## Before/after numbers

"Before" is the 0.76.0 full-detail R15 model (`units/models/<id>/build.json`: 16 R15 body parts plus sculpted outfit/hair/extras meshes). "After" is the 0.77.0 standard R15 body (192 triangles) plus accessory meshes only. Budget: accessory triangles only <= 3,000 per character. All numbers below come from `blender/r15_accessories_v77.json` and the built `build.json` facts.

| Unit | Name | Converted in | Before total tris | Before Acc_* parts | After body tris | After accessory tris | After total tris | After Acc_* parts | Under 3,000 | Budget note |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| p1-01 | The Sound of Your Heart | 0.76.0 | 2,974 | 11 | 192 | 2,034 | 2,226 | 23 | yes |  |
| p1-02 | Seasons of Blossom | 0.76.0 | 2,962 | 11 | 192 | 2,682 | 2,874 | 23 | yes |  |
| p1-03 | A Good Day to be a Dog | 0.76.0 | 2,970 | 11 | 192 | 2,300 | 2,492 | 23 | yes |  |
| p1-04 | Nevertheless | 0.76.0 | 2,990 | 11 | 192 | 2,196 | 2,388 | 23 | yes |  |
| p1-05 | Our Beloved Summer | 0.76.0 | 2,970 | 11 | 192 | 2,116 | 2,308 | 23 | yes |  |
| p1-06 | See You in My 19th Life | 0.76.0 | 2,978 | 12 | 192 | 2,858 | 3,050 | 24 | yes |  |
| p1-07 | My ID is Gangnam Beauty! | 0.76.0 | 3,000 | 11 | 192 | 2,712 | 2,904 | 23 | yes |  |
| p1-08 | Yumi's Cells | 0.76.0 | 2,978 | 12 | 192 | 2,416 | 2,608 | 24 | yes |  |
| p1-09 | Lookism | 0.76.0 | 2,968 | 14 | 192 | 2,518 | 2,710 | 28 | yes |  |
| p2-01 | Positively Yours | 0.77.0 | 2,990 | 11 | 192 | 2,756 | 2,948 | 23 | yes |  |
| p2-02 | Winter Woods | 0.77.0 | 2,974 | 14 | 192 | 2,296 | 2,488 | 28 | yes |  |
| p2-03 | Whale Star: The Gyeongseong Mermaid | 0.77.0 | 2,974 | 12 | 192 | 2,814 | 3,006 | 24 | yes |  |
| p2-04 | Your Throne | 0.77.0 | 2,950 | 14 | 192 | 2,858 | 3,050 | 28 | yes |  |
| p2-05 | Why Raeliana Ended Up at the Duke's Mansion | 0.77.0 | 2,970 | 11 | 192 | 2,740 | 2,932 | 23 | yes |  |
| p2-06 | Who Made Me a Princess | 0.77.0 | 2,968 | 11 | 192 | 2,970 | 3,162 | 23 | yes | raw 3,316 total -> trimmed |
| p2-07 | Villains Are Destined to Die | 0.77.0 | 2,968 | 12 | 192 | 2,346 | 2,538 | 24 | yes |  |
| p2-08 | The Remarried Empress | 0.77.0 | 2,998 | 11 | 192 | 2,522 | 2,714 | 23 | yes |  |
| p2-09 | Omniscient Reader | 0.77.0 | 2,970 | 14 | 192 | 2,606 | 2,798 | 28 | yes |  |
| p3-01 | Orange Marmalade | 0.77.0 | 2,970 | 11 | 192 | 2,978 | 3,170 | 23 | yes | raw 3,328 total -> trimmed |
| p3-02 | Super Secret | 0.77.0 | 2,970 | 11 | 192 | 2,008 | 2,200 | 23 | yes |  |
| p3-03 | Spirit Fingers | 0.77.0 | 2,976 | 11 | 192 | 2,194 | 2,386 | 23 | yes |  |
| p3-04 | Teenage Mercenary | 0.77.0 | 2,990 | 13 | 192 | 2,336 | 2,528 | 27 | yes |  |
| p3-05 | Burning Effect | 0.77.0 | 2,992 | 14 | 192 | 2,190 | 2,382 | 26 | yes |  |
| p3-06 | GOSU | 0.77.0 | 2,988 | 12 | 192 | 2,382 | 2,574 | 24 | yes |  |
| p3-07 | Hardcore Leveling Warrior | 0.77.0 | 2,992 | 11 | 192 | 2,578 | 2,770 | 23 | yes |  |
| p3-08 | The Breaker | 0.77.0 | 2,972 | 14 | 192 | 2,282 | 2,474 | 28 | yes |  |
| p3-09 | The God of High School | 0.77.0 | 2,878 | 14 | 192 | 2,914 | 3,106 | 28 | yes |  |
| p4-01 | Daytime Star | 0.77.0 | 2,982 | 12 | 192 | 2,106 | 2,298 | 24 | yes |  |
| p4-02 | Operation: True Love | 0.77.0 | 2,970 | 11 | 192 | 2,862 | 3,054 | 23 | yes |  |
| p4-03 | Romance 101 | 0.77.0 | 2,970 | 11 | 192 | 2,590 | 2,782 | 23 | yes |  |
| p4-04 | Something About Us | 0.77.0 | 2,978 | 11 | 192 | 2,236 | 2,428 | 23 | yes |  |
| p4-05 | The Girl Downstairs | 0.77.0 | 2,982 | 11 | 192 | 2,322 | 2,514 | 23 | yes |  |
| p4-06 | What's Wrong with Secretary Kim? | 0.77.0 | 2,970 | 12 | 192 | 2,658 | 2,850 | 24 | yes |  |
| p4-07 | Misaeng: Incomplete Life | 0.77.0 | 2,974 | 11 | 192 | 2,418 | 2,610 | 23 | yes |  |
| p4-08 | A Business Proposal | 0.77.0 | 2,986 | 14 | 192 | 2,474 | 2,666 | 28 | yes |  |
| p4-09 | True Beauty | 0.77.0 | 2,916 | 13 | 192 | 2,984 | 3,176 | 25 | yes | raw 3,656 total -> trimmed |
| p5-01 | Ghost Teller | 0.77.0 | 2,996 | 11 | 192 | 2,460 | 2,652 | 23 | yes |  |
| p5-02 | Days of Hana | 0.77.0 | 2,976 | 14 | 192 | 2,216 | 2,408 | 28 | yes |  |
| p5-03 | Refund High School | 0.77.0 | 2,960 | 11 | 192 | 2,908 | 3,100 | 23 | yes |  |
| p5-04 | Bastard | 0.77.0 | 2,972 | 11 | 192 | 2,178 | 2,370 | 23 | yes |  |
| p5-05 | Pyramid Game | 0.77.0 | 2,990 | 11 | 192 | 2,208 | 2,400 | 23 | yes |  |
| p5-06 | The Uncanny Counter | 0.77.0 | 2,998 | 12 | 192 | 2,268 | 2,460 | 24 | yes |  |
| p5-07 | Tomb Raider King | 0.77.0 | 2,978 | 12 | 192 | 2,392 | 2,584 | 24 | yes |  |
| p5-08 | Sweet Home | 0.77.0 | 2,978 | 14 | 192 | 2,476 | 2,668 | 28 | yes |  |
| p5-09 | Noblesse | 0.77.0 | 2,966 | 14 | 192 | 2,630 | 2,822 | 28 | yes |  |
| p6-01 | Overgeared | 0.77.0 | 2,978 | 14 | 192 | 2,104 | 2,296 | 28 | yes |  |
| p6-02 | The World After the Fall | 0.77.0 | 2,986 | 12 | 192 | 2,338 | 2,530 | 24 | yes |  |
| p6-03 | Return of the Blossoming Blade | 0.77.0 | 2,978 | 12 | 192 | 2,482 | 2,674 | 24 | yes |  |
| p6-04 | Nano Machine | 0.77.0 | 2,982 | 12 | 192 | 2,670 | 2,862 | 24 | yes |  |
| p6-05 | Lout of Count's Family | 0.77.0 | 2,980 | 12 | 192 | 2,564 | 2,756 | 24 | yes |  |
| p6-06 | Cheese in the Trap | 0.77.0 | 2,982 | 12 | 192 | 1,940 | 2,132 | 24 | yes |  |
| p6-07 | Eleceed | 0.77.0 | 2,974 | 11 | 192 | 1,910 | 2,102 | 23 | yes |  |
| p6-08 | Weak Hero | 0.77.0 | 2,994 | 11 | 192 | 2,004 | 2,196 | 23 | yes |  |
| p6-09 | Solo Leveling | 0.77.0 | 2,914 | 13 | 192 | 2,972 | 3,164 | 27 | yes | raw 3,368 total -> trimmed |
| p6-10 | Tower of God | 0.77.0 | 2,976 | 12 | 192 | 2,520 | 2,712 | 24 | yes |  |

Totals (all 55): **1,348 welded accessories**, **135,492 accessory triangles**, average 2,463.5 accessory triangles per unit, maximum **2,984** (p4-09), 16 below the 3,000 budget. Body triangles are 192 per unit. p1 (0.76.0) accounts for 214 accessories and 21,832 accessory triangles; this stage's 46 units account for **1,134 welded accessories** and **113,660 accessory triangles** (average 2,470.9, maximum **2,984** on p4-09).

No unit was left over budget and no character lost a required silhouette piece. The pipeline's existing seamlock/decimate pass trims raw geometry to the cap; four units started above the 3,000 accessory cap and needed that automatic trim (numbers are total triangles before -> after, with final accessory triangles):

- p2-06: 3,316 -> 3,162 total triangles; final accessory triangles 2,970 (192 body + 2,970 = 3,162).
- p3-01: 3,328 -> 3,170 total triangles; final accessory triangles 2,978 (192 body + 2,978 = 3,170).
- p4-09: 3,656 -> 3,176 total triangles; final accessory triangles 2,984 (192 body + 2,984 = 3,176).
- p6-09: 3,368 -> 3,164 total triangles; final accessory triangles 2,972 (192 body + 2,972 = 3,164).

All other 42 units built within the cap (their small seam cleanup stayed below 3,192 total triangles). Highest final accessory count is 2,984 on p4-09.

All 55 units keep the same ids, names, prices, income, odds, save fields, colours, silhouette, height (5.4572 studs) and plot size. Old saves still load; no paid items were added; the experience stays not public.

## Complex outfits - extra care

- **Long coats** (p2-04 Your Throne, p2-08 The Remarried Empress, p2-09 Omniscient Reader, p4-08 A Business Proposal, p5-09 Noblesse, p6-02 The World After the Fall, p6-09 Solo Leveling): the coat tails are kept as accessory meshes on `UpperTorso`/`LowerTorso`/`UpperLeg` hosts over the standard R15 body, with the inner colour strip on the torso front so the long silhouette reads as before. p6-09 keeps its red chest mark and sword beside the long coat; p2-08 keeps the crown and staff.
- **Skirts** (p2-01, p2-03, p2-05, p2-06, p2-07, p3-01, p4-02, p4-03, p4-06, p4-09, p5-01, p5-05): the 0.72-length skirt shell is an accessory over the upper legs with a hidden inner pants-colour box, so the skirt colour and trim read on top and the full spec colour set stays present. p4-09 (True Beauty) also keeps its bow headband, hairclip and blue/white skirt; it is the highest accessory count in the game at 2,984 triangles.
- **Hats, headbands, crowns and hair pieces** (p2-06, p2-08, p3-05, p3-09, p4-05, p4-09, p5-06, p6-04): headwear sits on `Acc_Head_Extras` / `Acc_Head_Hair` welded to the `Head` rig part, so it turns with the head in every clip. Tall crowns (p2-08) and spiky hair (p3-07, p3-09, p6-09) keep their full silhouette within the budget.
- **Masks and faces / glasses** (p3-03, p4-07, plus every face): glasses and face detail are separate `Acc_Head_Face` / `Acc_Head_Extras` meshes welded to `Head`; the R15 head shape itself is untouched.
- **Swords and back extras** (p3-07 Hardcore Leveling Warrior, p5-07 Tomb Raider King, p6-03 Return of the Blossoming Blade, p6-09 Solo Leveling): the sword/back piece is an accessory welded to the torso/back host, so it stays attached through idle, walk, run, celebrate, carry and struggle clips.
- **Glow accents**: chest, cuff and buckle glow pieces are separate `Acc_*` accessories (not lights, not body edits) and follow their host part.

## Clips and welds

Every accessory is welded to a valid R15 host part in its module. Accessories therefore follow that host's canonical joint through the official idle (`507766666`), walk (`507777826`) and run (`507767714`) clips, and through the extra clips `celebrate`, `carry_card` and `struggle_pull` used by the game animation catalog (`ServerStorage.AnimCatalog`). The gate now checks all 55 units and verifies that `AnimCatalog` contains `celebrate`, `carry_card`, `struggle_pull` and `UnitClips`, and that `HatchServer` loads `AnimCatalog.UnitClips` on R15 units. Because welds bind to canonical R15 host parts, no extra per-clip script is needed.

## Gate check

`devtools/r15acc76/check_accessories_v76.mjs` runs in `devtools/verify.sh` as `accessories-v76`; it now reads `blender/r15_accessories_v77.json` and checks **all 55 converted units** (build facts from `blender/units_v77/` for p2-p6 and `blender/units_v76/` for p1). For each unit it checks:

- body is the standard R15 rig: 16 standard R15 parts, 15 canonical joints in the R15 hierarchy, `Humanoid.RigType = R15`, height 5.4572;
- every accessory is welded to one valid R15 part via its canonical joint, listed in the module, `UnitManifest`, `blender/r15_asset_ids.json` and `blender/r15_accessories_v77.json`;
- built GLB facts and `build.json` agree (16 body parts, accessory count, welded hosts, accessory triangle total <= 3,000);
- animation clips cover idle/walk/run plus `celebrate`, `carry_card` and `struggle_pull` through `AnimCatalog` and `UnitClips` wiring;
- no interim/removed module is referenced.

`devtools/tests/r15acc_v76_negative_test.mjs` now has **13 checks**: it still catches a non-standard R15 body, renamed/missing joint, unwelded accessory and over-budget accessory, and now also catches a missing `celebrate` clip, a renamed p4 joint and a bad host on p6. The 0.75.0 rig audit (`rig-audit`) still passes.

## Renders

Before images (`promo/r15acc_v77/before/<id>.png`) and after images (`promo/r15acc_v77/after/<id>.png`) cover all 46 converted units on a plain plot background, same look as `promo/look_v72`. Contact sheets are grouped by pack (`p2`..`p6`) in `promo/r15acc_v77/`:

- `contact_sheet_p<2..6>.png` - 1600x1148 (same size as `promo/look_v72/contact_sheet_640x360.png`), before/after side by side;
- `contact_sheet_p<2..6>_844x390.png` - 1600x996 (same size as `promo/look_v72/contact_sheet_844x390.png`);
- `contact_sheet_p<2..6>_1080x1920.png` - 1600x2996 (same size as `promo/look_v72/contact_sheet_1080x1920.png`), tall phone layout;
- `contact_sheet_p<2..6>_720w.png` - 720 px wide phone copy of the landscape sheet.

## Limits

- Verified headlessly: build, spec match, R15 gate on all 55 units, 13-check negative test, rig audit, renders and contact sheets. Not verified in Roblox Studio or on a phone.
- Phone checks for Azm: open all six packs and confirm the R15 body moves cleanly with accessories staying attached to the body through idle, walk, run, celebrate, carry and struggle clips; check colours and silhouette against the old units (especially long coats p2-04/p2-08/p2-09/p4-08/p5-09/p6-02/p6-09, skirts p2-01/p2-03/p2-05/p2-06/p2-07/p3-01/p4-02/p4-03/p4-06/p4-09/p5-01/p5-05, hats/crowns/headbands and masks/glasses, swords/back pieces); confirm height 5.4572 and plot size look right next to untouched guardians; confirm old saves load and the experience is still not Public.
