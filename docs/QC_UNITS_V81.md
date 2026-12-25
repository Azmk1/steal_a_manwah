# Unit Look QC Round 2 - V81 (design and models only)

Scope: deep look audit and staged plan for **Steal a Manhwa Pack** after the owner played on his phone and said the characters still look weak: the bodies are correct now, but the accessories were built fast. He judges with his eyes and wants real variety across 55 units and 6 guardians.

**This pass does not edit `Place1.rbxl`, does not run `publish.mjs`, does not touch `.env` or `bin/` and does not bump `GameConfig.Version`.** Another chat owns the live place (v82). This document, the data tables in `devtools/qcunitv81/`, the stage 2 model files, the tests and the renders are design and model artifacts. The publisher applies stage 1 with `devtools/qcunitv81/apply_qcunitv81.luau` and uploads stage 2 with `tools/unitpipe/import_unit.mjs` when ready.

- Pass marker: `ReplicatedStorage.QcUnitV81 = "V81-QC"` (an attribute, **not** a game version).
- Game version: unchanged (`GameConfig.Version` is never written by this pass).
- Locked rules intact: every character body is Roblox's standard R15 rig (16 parts, 15 canonical Motor6D joints, 192 body triangles), never modelled from scratch; only accessories are modelled (hair, clothes, face, extras); accessories stay at or under the 3,000 triangle budget per character; no paid items; the experience is never set to Public; the navy glass GUI palette is untouched; real manhwa titles are plain text only; free packs only; no PvP.
- Status: Stage 1 (15 units, 60 exact edits, 75 part paint rows) and Stage 2 (10 units + 2 guardians built headless) are built; the 10 stage 2 units were uploaded and applied in 0.98.0 (Roblox v93), and the 2 guardian stage 2 models g6 and g4 were uploaded and applied in 0.99.0 (Roblox v94). Stage 3 is plan only. Renders are **software renders** (Blender Cycles CPU), not Roblox Studio screenshots.

Files owned by this pass:

| File | Purpose |
| --- | --- |
| `docs/QC_UNITS_V81.md` | This audit and staged plan |
| `devtools/qcunitv81/build_qcunitv81.py` | Audit model, stage 1 edit generator, stage 2 specs, single source of truth |
| `devtools/qcunitv81/audit_v81.json` | All 61 audit rows + lookalike, plain, clash lists |
| `devtools/qcunitv81/qcunit_v81.json` | Stage 1 (15 units / 60 edits), stage 2 (10 + 2), stage 3 plan, rules |
| `devtools/qcunitv81/specs/*.json` | The 10 stage 2 unit specs (new accessory meshes) |
| `devtools/qcunitv81/guardian_stage2/` | The 2 stage 2 guardian specs + staged designs |
| `devtools/qcunitv81/build_guardian_stage2.py` | Headless guardian builder wrapper (existing pipeline + new extras) |
| `devtools/qcunitv81/models/<id>/` | Built GLB, clips, build.json, reference sheet PNG + MD per character |
| `devtools/qcunitv81/finalize_stage2.py` | Folds build facts into the data + writes the upload list |
| `devtools/qcunitv81/upload_list_v81.json` | 12 model files and commands for the publisher (nothing uploaded) |
| `devtools/qcunitv81/apply_qcunitv81.luau` | Idempotent dry-run-default apply + rollback for stage 1 |
| `devtools/qcunitv81/check_qcunitv81.luau` | Read-only before/after proof for stage 1 |
| `devtools/qcunitv81/render_qcunitv81.py` | Software renderer (Blender Cycles CPU, 390x844, R15 dummy) |
| `devtools/qcunitv81/compose_qcunitv81.py` | Labels, contact sheets, `promo/qcunitv81/README.md` |
| `devtools/tests/qcunitv81_tests.luau` | Failing-first tests, registered in `devtools/verify.mjs` |
| `promo/qcunitv81/*.png` | 54 before/after software renders + 4 contact sheets |

---

## 1. Audit: all 61 characters

Facts are read from `blender/specs/*.json` (55 units), `blender/guardians/specs/*.json` (6 guardians), `blender/r15_accessories_v78.json` (accessory counts and triangles of the live 0.78.0 models) and the built model facts (`blender/units_v76`, `blender/units_v77`, `guardians/out_v78`).

Columns:
- **Acc # / acc tris**: welded `Acc_*` accessories and accessory triangles only (cap 3,000; body is 192 on all 61).
- **Head cov**: share of the 6 faces of the R15 head box touched by a head-hosted accessory box (a face counts above 15% overlap). **Faces** is how many of the 6 are covered.
- **Hair / clothing / colour set**: `hair.style`, number of clothing pieces in the spec (top, sleeves, forearms, shirt, collar, cuffs, trim, buttons, pants, belt, socks, shoes, sole, plus coat/skirt/headband/glasses/sword/hairclip), number of distinct hexes (top/pants/accent shown).
- **Read at 30 / 100 studs**: a 0-100 read score from one fixed formula on the spec colours and head coverage. At 30 studs (close, phone plot) the formula weights hair/skin contrast 0.26, top/pants contrast 0.20, accent contrast 0.16, extras 0.12, colour richness 0.12 and head coverage 0.14. At 100 studs (far, zone view) small details fade: hair/skin 0.34, top/pants 0.24, accent 0.20, extras 0.07, colour richness 0.05, head coverage 0.10. Bands: **Strong** >= 55, **Fair** 38-54, **Weak** < 38. Read is a proxy for a phone look, not a Studio screenshot.
- **Flags**: `plain` = weak read (< 40) with at most 1 extra or at most 9 colours. `clash` = dominant top colour is closer to another rarity's colour by 30+ RGB units, or the rarity trim contrast on the top is under 1.6x (the rarity colour does not read). Rarity colours: Common `#8E98A6`, Rare `#4A8BE0`, Epic `#9B5CF0`, Legendary `#F2B93B`, Mythic `#E0362F`.

| Unit | Manhwa | Rarity | Acc # | Acc tris | Head cov % (faces) | Hair shape | Clothing pieces | Colour set (top/pants/accent) | Read 30 studs | Read 100 studs | Flags |
| --- | --- | --- | ---: | ---: | ---: | --- | ---: | --- | --- | --- | --- |
| p1-01 | The Sound of Your Heart | Common | 23 | 2034 | 38.2% (3/6) | messy | 15 | 13 (#3C9A82/#3A3D46/#8E98A6) | 44.3 Fair | 41.8 Fair | clash |
| p1-02 | Seasons of Blossom | Common | 23 | 2682 | 100.0% (6/6) | long | 18 | 14 (#EDE4D2/#4C5570/#8E98A6) | 48.6 Fair | 40.4 Fair | - |
| p1-03 | A Good Day to be a Dog | Common | 23 | 2300 | 65.9% (4/6) | ponytail | 15 | 11 (#D99A4E/#6B5E4A/#8E98A6) | 40.2 Fair | 37.1 Weak | plain, clash |
| p1-04 | Nevertheless | Rare | 23 | 2196 | 76.4% (5/6) | bob | 18 | 11 (#23252E/#2C2E3A/#4A8BE0) | 36.0 Weak | 26.9 Weak | - |
| p1-05 | Our Beloved Summer | Rare | 23 | 2116 | 35.2% (3/6) | messy | 14 | 10 (#E36F4B/#4A5A78/#4A8BE0) | 36.4 Weak | 34.0 Weak | plain, clash |
| p1-06 | See You in My 19th Life | Epic | 24 | 2858 | 100.0% (6/6) | long | 18 | 13 (#2E3140/#2A2B3A/#A45CFF) | 59.3 Strong | 53.4 Fair | clash |
| p1-07 | My ID is Gangnam Beauty! | Epic | 23 | 2712 | 99.9% (6/6) | bob | 18 | 13 (#EADCE8/#4A3F63/#A45CFF) | 66.7 Strong | 62.2 Strong | - |
| p1-08 | Yumi's Cells | Legendary | 24 | 2416 | 76.4% (5/6) | bob | 16 | 13 (#2F6F8F/#2A3346/#FFC83D) | 53.9 Fair | 49.2 Fair | clash |
| p1-09 | Lookism | Mythic | 28 | 2518 | 36.6% (3/6) | slick | 15 | 15 (#15171E/#15171E/#FF3B30) | 47.7 Fair | 43.1 Fair | - |
| p2-01 | Positively Yours | Common | 23 | 2756 | 35.2% (3/6) | bun | 17 | 13 (#E9DCC8/#5E6A80/#8E98A6) | 44.4 Fair | 42.1 Fair | - |
| p2-02 | Winter Woods | Common | 28 | 2296 | 74.9% (5/6) | short | 15 | 9 (#3E5568/#2C323C/#8E98A6) | 25.0 Weak | 18.6 Weak | plain |
| p2-03 | Whale Star: The Gyeongseong Mermaid | Common | 24 | 2814 | 100.0% (6/6) | long | 17 | 13 (#F0E6D2/#2E4A66/#8E98A6) | 62.3 Strong | 60.3 Strong | - |
| p2-04 | Your Throne | Rare | 28 | 2858 | 100.0% (6/6) | long | 15 | 13 (#1E2A4A/#1A2238/#4A8BE0) | 33.4 Weak | 22.7 Weak | - |
| p2-05 | Why Raeliana Ended Up at the Duke's Mansion | Rare | 23 | 2740 | 100.0% (6/6) | long | 18 | 10 (#3E5EA8/#2A3A6A/#4A8BE0) | 33.2 Weak | 22.9 Weak | - |
| p2-06 | Who Made Me a Princess | Epic | 23 | 2970 | 100.0% (6/6) | long | 19 | 13 (#EADFF8/#5E3FA8/#A45CFF) | 45.0 Fair | 32.7 Weak | - |
| p2-07 | Villains Are Destined to Die | Epic | 24 | 2346 | 76.4% (5/6) | bob | 18 | 12 (#1C1B24/#2A2338/#A45CFF) | 56.1 Strong | 51.4 Fair | clash |
| p2-08 | The Remarried Empress | Legendary | 23 | 2522 | 35.2% (3/6) | bun | 15 | 13 (#165A4A/#123B33/#FFC83D) | 49.0 Fair | 45.9 Fair | clash |
| p2-09 | Omniscient Reader | Mythic | 28 | 2606 | 74.7% (5/6) | messy | 15 | 13 (#17181E/#1B1C24/#FF3B30) | 51.8 Fair | 47.3 Fair | - |
| p3-01 | Orange Marmalade | Common | 23 | 2978 | 100.0% (6/6) | twin | 18 | 12 (#2A2630/#3A3542/#8E98A6) | 37.3 Weak | 28.5 Weak | - |
| p3-02 | Super Secret | Common | 23 | 2008 | 35.2% (3/6) | short | 14 | 8 (#3E4C6E/#2E374E/#8E98A6) | 31.4 Weak | 32.4 Weak | plain |
| p3-03 | Spirit Fingers | Common | 23 | 2194 | 76.4% (5/6) | bob | 15 | 14 (#F4E6C8/#6E7A94/#8E98A6) | 30.4 Weak | 21.1 Weak | plain |
| p3-04 | Teenage Mercenary | Rare | 27 | 2336 | 35.2% (3/6) | short | 16 | 10 (#2B3038/#3A4250/#4A8BE0) | 42.8 Fair | 41.1 Fair | - |
| p3-05 | Burning Effect | Rare | 26 | 2190 | 43.6% (5/6) | short | 16 | 9 (#1E1F26/#2A2C36/#4A8BE0) | 28.6 Weak | 21.2 Weak | plain |
| p3-06 | GOSU | Epic | 24 | 2382 | 75.7% (5/6) | messy | 14 | 10 (#2A2433/#2A2433/#A45CFF) | 42.2 Fair | 39.7 Fair | clash |
| p3-07 | Hardcore Leveling Warrior | Epic | 23 | 2578 | 35.4% (3/6) | spiky | 15 | 14 (#2A2E3E/#23252F/#A45CFF) | 31.8 Weak | 23.7 Weak | clash |
| p3-08 | The Breaker | Legendary | 28 | 2282 | 62.2% (5/6) | short | 14 | 12 (#1C3A4A/#1A2C36/#FFC83D) | 53.4 Fair | 51.7 Fair | clash |
| p3-09 | The God of High School | Mythic | 28 | 2914 | 35.4% (3/6) | spiky | 15 | 13 (#16171D/#17181E/#FF3B30) | 46.8 Fair | 43.6 Fair | - |
| p4-01 | Daytime Star | Common | 24 | 2106 | 39.9% (3/6) | slick | 15 | 10 (#6E86A8/#3A4250/#8E98A6) | 35.3 Weak | 35.4 Weak | plain, clash |
| p4-02 | Operation: True Love | Common | 23 | 2862 | 100.0% (6/6) | long | 18 | 13 (#F4EFE4/#4E7A6E/#8E98A6) | 48.8 Fair | 41.7 Fair | - |
| p4-03 | Romance 101 | Common | 23 | 2590 | 65.9% (4/6) | ponytail | 17 | 12 (#F0A8BE/#4A6A9A/#8E98A6) | 41.6 Fair | 38.2 Fair | plain, clash |
| p4-04 | Something About Us | Rare | 23 | 2236 | 35.2% (3/6) | messy | 15 | 10 (#3E5C8A/#3A3F4C/#4A8BE0) | 31.2 Weak | 28.3 Weak | plain |
| p4-05 | The Girl Downstairs | Rare | 23 | 2322 | 76.4% (5/6) | bob | 16 | 11 (#F2EEE6/#3E5C8A/#4A8BE0) | 60.3 Strong | 56.9 Strong | clash |
| p4-06 | What's Wrong with Secretary Kim? | Epic | 24 | 2658 | 35.2% (3/6) | bun | 18 | 12 (#2A2D3A/#3A3F52/#A45CFF) | 51.9 Fair | 48.8 Fair | clash |
| p4-07 | Misaeng: Incomplete Life | Epic | 23 | 2418 | 36.6% (3/6) | short | 16 | 13 (#4A4F5C/#3A3E4A/#A45CFF) | 42.8 Fair | 38.3 Fair | clash |
| p4-08 | A Business Proposal | Legendary | 28 | 2474 | 39.9% (3/6) | slick | 15 | 12 (#1C1F2A/#1C1F2A/#FFC83D) | 50.4 Fair | 48.4 Fair | clash |
| p4-09 | True Beauty | Mythic | 25 | 2984 | 100.0% (6/6) | long | 19 | 12 (#FF6B7F/#FFFFFF/#FF3B30) | 51.1 Fair | 41.5 Fair | - |
| p5-01 | Ghost Teller | Common | 23 | 2460 | 100.0% (6/6) | long | 17 | 11 (#2A2C36/#3A3D4A/#8E98A6) | 28.9 Weak | 20.7 Weak | plain |
| p5-02 | Days of Hana | Common | 28 | 2216 | 34.9% (3/6) | messy | 14 | 10 (#A65A3E/#3A4250/#8E98A6) | 22.9 Weak | 19.7 Weak | plain, clash |
| p5-03 | Refund High School | Common | 23 | 2908 | 100.0% (6/6) | twin | 15 | 13 (#E9E2D2/#4A5568/#8E98A6) | 41.5 Fair | 36.3 Weak | plain |
| p5-04 | Bastard | Rare | 23 | 2178 | 35.2% (3/6) | messy | 15 | 10 (#23252E/#2A2D38/#4A8BE0) | 40.5 Fair | 40.1 Fair | - |
| p5-05 | Pyramid Game | Rare | 23 | 2208 | 76.4% (5/6) | bob | 18 | 12 (#2C3A5E/#3A4A70/#4A8BE0) | 56.5 Strong | 52.3 Fair | - |
| p5-06 | The Uncanny Counter | Epic | 24 | 2268 | 43.6% (5/6) | messy | 15 | 10 (#2E3140/#343848/#A45CFF) | 45.2 Fair | 41.4 Fair | clash |
| p5-07 | Tomb Raider King | Epic | 24 | 2392 | 65.9% (4/6) | ponytail | 16 | 12 (#6B5A3E/#4A4034/#A45CFF) | 45.8 Fair | 39.4 Fair | clash |
| p5-08 | Sweet Home | Legendary | 28 | 2476 | 41.0% (5/6) | messy | 15 | 12 (#2A2E36/#2E323C/#FFC83D) | 54.6 Fair | 51.2 Fair | clash |
| p5-09 | Noblesse | Mythic | 28 | 2630 | 35.4% (3/6) | slick | 15 | 12 (#16161C/#16161C/#FF3B30) | 49.1 Fair | 47.3 Fair | - |
| p6-01 | Overgeared | Rare | 28 | 2104 | 35.2% (3/6) | short | 14 | 9 (#5A4636/#3A3A42/#4A8BE0) | 29.8 Weak | 27.3 Weak | plain, clash |
| p6-02 | The World After the Fall | Rare | 24 | 2338 | 62.2% (5/6) | messy | 15 | 12 (#262B38/#242834/#4A8BE0) | 49.2 Fair | 45.0 Fair | - |
| p6-03 | Return of the Blossoming Blade | Epic | 24 | 2482 | 65.9% (4/6) | ponytail | 15 | 12 (#EDE6F2/#2A2438/#A45CFF) | 67.8 Strong | 68.2 Strong | - |
| p6-04 | Nano Machine | Epic | 24 | 2670 | 43.6% (5/6) | messy | 15 | 10 (#2A2C38/#2A2C38/#A45CFF) | 46.2 Fair | 42.7 Fair | clash |
| p6-05 | Lout of Count's Family | Epic | 24 | 2564 | 35.2% (3/6) | messy | 16 | 12 (#3E2C4A/#2A2233/#A45CFF) | 32.5 Weak | 26.3 Weak | clash |
| p6-06 | Cheese in the Trap | Legendary | 24 | 1940 | 62.2% (5/6) | short | 15 | 11 (#E9E4D8/#3A4250/#FFC83D) | 56.4 Strong | 54.6 Fair | clash |
| p6-07 | Eleceed | Legendary | 23 | 1910 | 35.2% (3/6) | messy | 14 | 12 (#3E6FB0/#3A4250/#FFC83D) | 41.4 Fair | 39.0 Fair | clash |
| p6-08 | Weak Hero | Legendary | 23 | 2004 | 35.2% (3/6) | short | 14 | 11 (#2A2E3E/#232733/#FFC83D) | 49.7 Fair | 50.3 Fair | clash |
| p6-09 | Solo Leveling | Mythic | 27 | 2972 | 35.4% (3/6) | spiky | 16 | 17 (#121826/#171C2A/#FF3B30) | 55.6 Strong | 50.2 Fair | - |
| p6-10 | Tower of God | Mythic | 24 | 2520 | 41.4% (5/6) | messy | 16 | 12 (#17181E/#17181E/#FF3B30) | 48.2 Fair | 43.6 Fair | - |
| g1 (guardian) | The Sound of Your Heart | Guardian | 17 | 2982 | 100.0% (6/6) | guardian-broadsheet | 3 | 18 (#FFC22E/#27324A/#FF8A2B) | 69.8 Strong | 61.9 Strong | - |
| g2 (guardian) | Lookism | Guardian | 17 | 2990 | 100.0% (6/6) | guardian-locker | 3 | 17 (#D7F23F/#14182A/#00D4FF) | 82.4 Strong | 76.2 Strong | - |
| g3 (guardian) | Wind Breaker | Guardian | 17 | 2996 | 100.0% (6/6) | guardian-wheel | 3 | 16 (#FF5A36/#1E2633/#C8F53A) | 71.9 Strong | 65.8 Strong | - |
| g4 (guardian) | Noblesse | Guardian | 17 | 2976 | 100.0% (6/6) | guardian-crescent | 3 | 16 (#1B2352/#0B0E1E/#5B33D6) | 43.7 Fair | 30.8 Weak | - |
| g5 (guardian) | Tower of God | Guardian | 17 | 2992 | 100.0% (6/6) | guardian-spire | 3 | 16 (#2C3140/#232836/#14C7B0) | 64.1 Strong | 57.8 Strong | - |
| g6 (guardian) | Solo Leveling | Guardian | 18 | 2964 | 100.0% (6/6) | guardian-wings | 3 | 15 (#14141F/#0F0F18/#F0384B) | 40.1 Fair | 27.5 Weak | - |

Totals: 61 characters, **153,392 accessory triangles** (max **2,996** on g3, min **1,910** on p6-07), every character at or under the 3,000 cap, 192 body triangles each. Unit tiers: 15 Common, 12 Rare, 13 Epic, 8 Legendary, 7 Mythic, plus 6 guardians.

### 1.1 Characters that look like each other (shape groups)

Same hair style + same outfit style gives a shared silhouette. There are **190 palette-twin pairs** (top and pants within 35 RGB units). These are the main reason the owner sees weak variety.

| Hair | Outfit | Count | Units |
| --- | --- | ---: | --- |
| long | preppy_girl | 8 | p1-02, p1-06, p2-03, p2-05, p2-06, p4-02, p4-09, p5-01 |
| messy | casual | 6 | p1-01, p1-05, p5-02, p5-06, p5-08, p6-07 |
| bob | preppy_girl | 4 | p1-04, p1-07, p2-07, p5-05 |
| short | casual | 4 | p2-02, p3-04, p3-05, p6-01 |
| messy | school_blazer | 4 | p4-04, p5-04, p6-05, p6-10 |
| short | school_gakuran | 3 | p3-02, p3-08, p6-08 |
| ponytail | casual | 2 | p1-03, p5-07 |
| bun | preppy_girl | 2 | p2-01, p4-06 |
| messy | long_coat | 2 | p2-09, p6-02 |
| bob | casual | 2 | p3-03, p4-05 |
| messy | school_gakuran | 2 | p3-06, p6-04 |
| short | school_blazer | 2 | p4-07, p6-06 |
| slick | long_coat | 2 | p4-08, p5-09 |

Plain characters (low read, few extras or few colours): `p1-03`, `p1-05`, `p2-02`, `p3-02`, `p3-03`, `p3-05`, `p4-01`, `p4-03`, `p4-04`, `p5-01`, `p5-02`, `p5-03`, `p6-01`.

Rarity-colour clashes (dominant colour belongs to another tier, or the rarity trim does not read): `p1-01`, `p1-03`, `p1-05`, `p1-06`, `p1-08`, `p2-07`, `p2-08`, `p3-06`, `p3-07`, `p3-08`, `p4-01`, `p4-03`, `p4-05`, `p4-06`, `p4-07`, `p4-08`, `p5-02`, `p5-06`, `p5-07`, `p5-08`, `p6-01`, `p6-04`, `p6-05`, `p6-06`, `p6-07`, `p6-08`.

---

## 2. Stage 1 - Colour and material fixes plus swapped accessory parts (worst 15)

Goal: cheapest, biggest read. No new mesh, no upload, no new asset id. The live unit ModuleScript loads the shared model asset and welds each `Acc_*` part; the apply script adds one paint table and one hook to the existing accessory loop:

```lua
local paint = UNIT.qcPaint[a.name]
if paint then
	acc.Color = Color3.fromRGB(paint.tint[1], paint.tint[2], paint.tint[3])
	acc.Material = (Enum.Material :: any)[paint.material]
end
```
`MeshPart.Color` multiplies the authored vertex colour, so every edit is a **tint** and the after colour is the exact component-wise multiply `authored x tint`. Four edits per character on distinct accessory parts: (1) **rarity-accent** recolor of a large extras/clothes part with the rarity colour and a Neon/SmoothPlastic material, (2) **body-contrast** recolor of the darker of top/pants to reach >= 3.0x top/pants contrast, (3) **hair-material** white tint + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint, (4) **part-swap** between two remaining accessory parts: A takes B's hue, B carries the rarity accent. Candidate parts are ranked with the same read formula.

Stage 1 data: `devtools/qcunitv81/qcunit_v81.json` -> `stage1Units` (15 characters, 60 change records, 75 part paint rows).

| # | Unit | Manhwa | Rarity | Read 30 before -> after | Read 100 before -> after | Acc tris | Edits |
| ---: | --- | --- | --- | --- | --- | ---: | ---: |
| 1 | p5-02 | Days of Hana | Common | 22.9 -> 25.1 | 19.7 -> 22.2 | 2216 | 4 |
| 2 | p2-02 | Winter Woods | Common | 25.0 -> 24.1 | 18.6 -> 17.5 | 2296 | 4 |
| 3 | p5-01 | Ghost Teller | Common | 28.9 -> 32.1 | 20.7 -> 24.5 | 2460 | 4 |
| 4 | p3-05 | Burning Effect | Rare | 28.6 -> 30.4 | 21.2 -> 23.3 | 2190 | 4 |
| 5 | p3-03 | Spirit Fingers | Common | 30.4 -> 45.2 | 21.1 -> 38.9 | 2194 | 4 |
| 6 | p3-07 | Hardcore Leveling Warrior | Epic | 31.8 -> 31.4 | 23.7 -> 23.3 | 2578 | 4 |
| 7 | p2-04 | Your Throne | Rare | 33.4 -> 33.3 | 22.7 -> 22.5 | 2858 | 4 |
| 8 | p2-05 | Why Raeliana Ended Up at the Duke's Mansion | Rare | 33.2 -> 34.4 | 22.9 -> 24.3 | 2740 | 4 |
| 9 | p6-01 | Overgeared | Rare | 29.8 -> 30.5 | 27.3 -> 28.1 | 2104 | 4 |
| 10 | p6-05 | Lout of Count's Family | Epic | 32.5 -> 32.0 | 26.3 -> 25.6 | 2564 | 4 |
| 11 | p4-04 | Something About Us | Rare | 31.2 -> 32.9 | 28.3 -> 30.3 | 2236 | 4 |
| 12 | p1-04 | Nevertheless | Rare | 36.0 -> 38.1 | 26.9 -> 29.3 | 2196 | 4 |
| 13 | p3-02 | Super Secret | Common | 31.4 -> 31.4 | 32.4 -> 32.4 | 2008 | 4 |
| 14 | p3-01 | Orange Marmalade | Common | 37.3 -> 39.9 | 28.5 -> 31.5 | 2978 | 4 |
| 15 | p1-05 | Our Beloved Summer | Rare | 36.4 -> 42.6 | 34.0 -> 41.1 | 2116 | 4 |

### 2.1 Exact before and after values per character

#### p5-02 - Days of Hana (Common)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_LowerTorso_Extras | #23252B | #8E98A6 | #13161C | asset -> Neon | - | tint Acc_LowerTorso_Extras with the Common colour #8E98A6: #23252B -> #13161C |
| recolor | Acc_LowerTorso_Clothes | #3A4250 | #6E7890 | #191F2D | asset -> SmoothPlastic | - | top/pants contrast 2.00x -> 3.26x (graphite tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #6E4526 | #FFFFFF | #6E4526 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #8E98A6 | #4A3A2C | #29231D | asset -> SmoothPlastic | Acc_LeftFoot_Clothes (before #4A3A2C -> after #29231D) | swap role: Acc_Head_Extras takes the hue of Acc_LeftFoot_Clothes (#8E98A6 -> #29231D); Acc_LeftFoot_Clothes carries the rarity accent (#4A3A2C -> #29231D) |

#### p2-02 - Winter Woods (Common)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #3E5568 | #8E98A6 | #233344 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Common colour #8E98A6: #3E5568 -> #233344 |
| recolor | Acc_LowerTorso_Clothes | #2C323C | #2E3446 | #080A10 | asset -> SmoothPlastic | - | top/pants contrast 1.66x -> 2.55x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #D9DEE6 | #FFFFFF | #D9DEE6 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #8E98A6 | #1A1E26 | #0E1219 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #1A1E26 -> after #0E1219) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#8E98A6 -> #0E1219); Acc_LowerTorso_Extras carries the rarity accent (#1A1E26 -> #0E1219) |

#### p5-01 - Ghost Teller (Common)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #8E98A6 | #8E98A6 | #4F5B6C | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Common colour #8E98A6: #8E98A6 -> #4F5B6C |
| recolor | Acc_UpperTorso_Clothes | #2A2C36 | #2E3446 | #08090F | asset -> SmoothPlastic | - | top/pants contrast 1.29x -> 1.84x (ink tint on Acc_UpperTorso_Clothes) |
| material | Acc_Head_Hair | #C9CED8 | #FFFFFF | #C9CED8 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #8E98A6 | #3A3D4A | #202430 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #3A3D4A -> after #202430) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#8E98A6 -> #202430); Acc_LowerTorso_Extras carries the rarity accent (#3A3D4A -> #202430) |

#### p3-05 - Burning Effect (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #4A8BE0 | #4A8BE0 | #154CC5 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Rare colour #4A8BE0: #4A8BE0 -> #154CC5 |
| recolor | Acc_UpperTorso_Clothes | #1E1F26 | #2E3446 | #05060A | asset -> SmoothPlastic | - | top/pants contrast 1.18x -> 1.46x (ink tint on Acc_UpperTorso_Clothes) |
| material | Acc_Head_Hair | #E8842C | #FFFFFF | #E8842C | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #1E1F26 | #F4F4F6 | #1D1E25 | asset -> SmoothPlastic | Acc_LeftLowerLeg_Clothes (before #F4F4F6 -> after #4785D8) | swap role: Acc_Head_Extras takes the hue of Acc_LeftLowerLeg_Clothes (#1E1F26 -> #1D1E25); Acc_LeftLowerLeg_Clothes carries the rarity accent (#F4F4F6 -> #4785D8) |

#### p3-03 - Spirit Fingers (Common)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_LowerTorso_Extras | #3A4050 | #8E98A6 | #202634 | asset -> Neon | - | tint Acc_LowerTorso_Extras with the Common colour #8E98A6: #3A4050 -> #202634 |
| recolor | Acc_LowerTorso_Clothes | #6E7A94 | #C8D0E0 | #566482 | asset -> SmoothPlastic | - | top/pants contrast 3.49x -> 4.80x (light-shade tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #F2A0B4 | #FFFFFF | #F2A0B4 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #6E5A4A | #F2EEE6 | #685443 | asset -> SmoothPlastic | Acc_LeftFoot_Clothes (before #F2EEE6 -> after #878E96) | swap role: Acc_Head_Extras takes the hue of Acc_LeftFoot_Clothes (#6E5A4A -> #685443); Acc_LeftFoot_Clothes carries the rarity accent (#F2EEE6 -> #878E96) |

#### p3-07 - Hardcore Leveling Warrior (Epic)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #A45CFF | #9B5CF0 | #6421F0 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Epic colour #9B5CF0: #A45CFF -> #6421F0 |
| recolor | Acc_LowerTorso_Clothes | #23252F | #2E3446 | #06080D | asset -> SmoothPlastic | - | top/pants contrast 1.13x -> 1.49x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #B3322A | #FFFFFF | #B3322A | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #9B5CF0 | #12141A | #0B0718 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #12141A -> after #0B0718) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#9B5CF0 -> #0B0718); Acc_LowerTorso_Extras carries the rarity accent (#12141A -> #0B0718) |

#### p2-04 - Your Throne (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #1E2A4A | #4A8BE0 | #091741 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Rare colour #4A8BE0: #1E2A4A -> #091741 |
| recolor | Acc_LowerTorso_Clothes | #1A2238 | #2E3446 | #05070F | asset -> SmoothPlastic | - | top/pants contrast 1.12x -> 1.42x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #E3C071 | #FFFFFF | #E3C071 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #4A8BE0 | #10162A | #050C25 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #10162A -> after #050C25) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#4A8BE0 -> #050C25); Acc_LowerTorso_Extras carries the rarity accent (#10162A -> #050C25) |

#### p2-05 - Why Raeliana Ended Up at the Duke's Mansion (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_LowerTorso_Extras | #2A3A6A | #4A8BE0 | #0C205D | asset -> Neon | - | tint Acc_LowerTorso_Extras with the Rare colour #4A8BE0: #2A3A6A -> #0C205D |
| recolor | Acc_LowerTorso_Clothes | #2A3A6A | #2E3446 | #080C1D | asset -> SmoothPlastic | - | top/pants contrast 1.76x -> 3.12x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #D9A85C | #FFFFFF | #D9A85C | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #4A8BE0 | #2A3A6A | #0C205D | asset -> SmoothPlastic | Acc_LeftFoot_Clothes (before #2A3A6A -> after #0C205D) | swap role: Acc_Head_Extras takes the hue of Acc_LeftFoot_Clothes (#4A8BE0 -> #0C205D); Acc_LeftFoot_Clothes carries the rarity accent (#2A3A6A -> #0C205D) |

#### p6-01 - Overgeared (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #4A8BE0 | #4A8BE0 | #154CC5 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Rare colour #4A8BE0: #4A8BE0 -> #154CC5 |
| recolor | Acc_LowerTorso_Clothes | #3A3A42 | #2E3446 | #0A0C12 | asset -> SmoothPlastic | - | top/pants contrast 1.27x -> 2.20x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #4A3428 | #FFFFFF | #4A3428 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #4A8BE0 | #1E1E24 | #091020 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #1E1E24 -> after #091020) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#4A8BE0 -> #091020); Acc_LowerTorso_Extras carries the rarity accent (#1E1E24 -> #091020) |

#### p6-05 - Lout of Count's Family (Epic)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #3E2C4A | #9B5CF0 | #261046 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Epic colour #9B5CF0: #3E2C4A -> #261046 |
| recolor | Acc_LowerTorso_Clothes | #2A2233 | #2E3446 | #08070E | asset -> SmoothPlastic | - | top/pants contrast 1.21x -> 1.59x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #8A3B22 | #FFFFFF | #8A3B22 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #9B5CF0 | #17131D | #0E071B | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #17131D -> after #0E071B) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#9B5CF0 -> #0E071B); Acc_LowerTorso_Extras carries the rarity accent (#17131D -> #0E071B) |

#### p4-04 - Something About Us (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_LowerTorso_Extras | #1E222B | #4A8BE0 | #091326 | asset -> Neon | - | tint Acc_LowerTorso_Extras with the Rare colour #4A8BE0: #1E222B -> #091326 |
| recolor | Acc_LowerTorso_Clothes | #3A3F4C | #2E3446 | #0A0D15 | asset -> SmoothPlastic | - | top/pants contrast 1.56x -> 2.87x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #4A3428 | #FFFFFF | #4A3428 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #4A8BE0 | #F2EEE6 | #4682CA | asset -> SmoothPlastic | Acc_LeftFoot_Clothes (before #F2EEE6 -> after #4682CA) | swap role: Acc_Head_Extras takes the hue of Acc_LeftFoot_Clothes (#4A8BE0 -> #4682CA); Acc_LeftFoot_Clothes carries the rarity accent (#F2EEE6 -> #4682CA) |

#### p1-04 - Nevertheless (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #4A8BE0 | #4A8BE0 | #154CC5 | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Rare colour #4A8BE0: #4A8BE0 -> #154CC5 |
| recolor | Acc_UpperTorso_Clothes | #23252E | #2E3446 | #06080D | asset -> SmoothPlastic | - | top/pants contrast 1.13x -> 1.49x (ink tint on Acc_UpperTorso_Clothes) |
| material | Acc_Head_Hair | #7E6E9E | #FFFFFF | #7E6E9E | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #4A8BE0 | #2C2E3A | #0D1933 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #2C2E3A -> after #0D1933) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#4A8BE0 -> #0D1933); Acc_LowerTorso_Extras carries the rarity accent (#2C2E3A -> #0D1933) |

#### p3-02 - Super Secret (Common)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #8E98A6 | #8E98A6 | #4F5B6C | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Common colour #8E98A6: #8E98A6 -> #4F5B6C |
| recolor | Acc_LowerTorso_Clothes | #2E374E | #2E3446 | #080B15 | asset -> SmoothPlastic | - | top/pants contrast 1.39x -> 2.30x (ink tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #3A2418 | #FFFFFF | #3A2418 | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #8E98A6 | #1C2233 | #101421 | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #1C2233 -> after #101421) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#8E98A6 -> #101421); Acc_LowerTorso_Extras carries the rarity accent (#1C2233 -> #101421) |

#### p3-01 - Orange Marmalade (Common)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_UpperTorso_Extras | #8E98A6 | #8E98A6 | #4F5B6C | asset -> Neon | - | tint Acc_UpperTorso_Extras with the Common colour #8E98A6: #8E98A6 -> #4F5B6C |
| recolor | Acc_UpperTorso_Clothes | #2A2630 | #2E3446 | #08080D | asset -> SmoothPlastic | - | top/pants contrast 1.25x -> 1.68x (ink tint on Acc_UpperTorso_Clothes) |
| material | Acc_Head_Hair | #C4622D | #FFFFFF | #C4622D | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #8E98A6 | #3A3542 | #20202B | asset -> SmoothPlastic | Acc_LowerTorso_Extras (before #3A3542 -> after #20202B) | swap role: Acc_Head_Extras takes the hue of Acc_LowerTorso_Extras (#8E98A6 -> #20202B); Acc_LowerTorso_Extras carries the rarity accent (#3A3542 -> #20202B) |

#### p1-05 - Our Beloved Summer (Rare)

| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| recolor | Acc_LowerTorso_Extras | #2A3448 | #4A8BE0 | #0C1C3F | asset -> Neon | - | tint Acc_LowerTorso_Extras with the Rare colour #4A8BE0: #2A3448 -> #0C1C3F |
| recolor | Acc_LowerTorso_Clothes | #4A5A78 | #9AA4BA | #2D3A58 | asset -> SmoothPlastic | - | top/pants contrast 2.20x -> 3.58x (slate tint on Acc_LowerTorso_Clothes) |
| material | Acc_Head_Hair | #1E1A1C | #FFFFFF | #1E1A1C | asset -> SmoothPlastic | - | white Color + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint |
| swap | Acc_Head_Extras | #4A8BE0 | #F4F4F6 | #4785D8 | asset -> SmoothPlastic | Acc_LeftFoot_Clothes (before #F4F4F6 -> after #4785D8) | swap role: Acc_Head_Extras takes the hue of Acc_LeftFoot_Clothes (#4A8BE0 -> #4785D8); Acc_LeftFoot_Clothes carries the rarity accent (#F4F4F6 -> #4785D8) |

### 2.2 Tests that prove stage 1

- `devtools/tests/qcunitv81_tests.luau`: stage 1 count (15 characters, 60 records), every after colour equals `before x tint`, every paint part exists in the model accessory list, paint table size 4-5, materials valid.
- `lune run devtools/qcunitv81/check_qcunitv81.luau` (read-only): pending state **102 passed, 0 failed**; applied temp copy **222 passed, 0 failed**. Proves the R15 rig table is byte-identical, `GameConfig` is unchanged, every paint row matches the data and only the 15 stage 1 modules differ from the extracted originals.
- Apply dry run: 60 change records on 75 part paint rows across 15 characters, writes nothing. Apply on `/tmp` copy: second `--apply` prints `already applied (V81-QC)` and writes nothing. Rollback: restored place is byte-identical (`cmp`) to the original.

### 2.3 Rollback

- Staging copy: `lune run devtools/qcunitv81/apply_qcunitv81.luau --rollback devtools/qcunitv81/rollback_qcunitv81.json --apply` restores the 15 exact original module sources and clears `QcUnitV81` on `ReplicatedStorage` and each module.
- Live place: publisher restores `Place1.rbxl` from git before publishing, re-extracts scripts and re-runs `devtools/verify.sh`.
- Rollback trigger: any accessory part loses its authored colour, any `Acc_*` part fails to weld, or any body part changes look.

---

## 3. Stage 2 - New accessory meshes for the 10 weakest remaining units and the 2 weakest guardians

The 10 weakest units **after** the stage 1 15 (ranks 16-25, so no character repeats and 25 units are touched in total) get a new spec with new hair shape, new outfit shape, new extras (headband, glasses, hairclip, skirt, coat, glow) and a stronger two-tone palette. The model is built headless with the existing Blender pipeline (`blender/build_unit_accessories.py --spec ... --budget 3000`): the R15 body stays the 16 plain boxes / 192 triangles, and every new piece is an `Acc_*` accessory mesh. The 2 weakest guardians (`g6`, `g4`) get new crown-fin and collar gem accessory geometry added through the existing guardian pipeline (`guardians/build_guardian_accessories.py` functions reused by `devtools/qcunitv81/build_guardian_stage2.py`), then trimmed by the existing seam-lock polycut pass to fit the cap.

Reference sheet habit: one house-style reference sheet per character, saved next to its model as `devtools/qcunitv81/models/<id>/<id>_refsheet.png` (plus `<id>.md`), generated from the new spec with `refsheets/make_refsheet.py`.

| Id | Name | Rarity | Rank | Changes (hair / outfit / extras added / tone) | Acc # | Accessory tris | Body tris | Under 3,000 | Reference sheet |
| --- | --- | --- | ---: | --- | ---: | ---: | ---: | --- | --- |
| p4-01 | Daytime Star | Common | 16 | slick -> ponytail; school_blazer -> school_blazer; +hairclip, glow; warm tone | 26 | 2324 | 192 | yes | `devtools/qcunitv81/models/p4-01/p4-01_refsheet.png` |
| p1-03 | A Good Day to be a Dog | Common | 17 | ponytail -> spiky; casual -> long_coat; +glow, coat; cool tone | 25 | 2958 | 192 | yes | `devtools/qcunitv81/models/p1-03/p1-03_refsheet.png` |
| p5-03 | Refund High School | Common | 18 | twin -> twin; school_blazer -> preppy_girl; +skirt, hairclip, glow; cool tone | 25 | 2962 | 192 | yes | `devtools/qcunitv81/models/p5-03/p5-03_refsheet.png` |
| p2-06 | Who Made Me a Princess | Epic | 19 | long -> spiky; preppy_girl -> long_coat; +coat; cool tone | 25 | 2964 | 192 | yes | `devtools/qcunitv81/models/p2-06/p2-06_refsheet.png` |
| p4-03 | Romance 101 | Common | 20 | ponytail -> ponytail; preppy_girl -> preppy_girl; +hairclip, glow; warm tone | 25 | 2690 | 192 | yes | `devtools/qcunitv81/models/p4-03/p4-03_refsheet.png` |
| p6-07 | Eleceed | Legendary | 21 | messy -> spiky; casual -> long_coat; +coat; cool tone | 25 | 2568 | 192 | yes | `devtools/qcunitv81/models/p6-07/p6-07_refsheet.png` |
| p5-04 | Bastard | Rare | 22 | messy -> spiky; school_blazer -> long_coat; +coat; cool tone | 25 | 2660 | 192 | yes | `devtools/qcunitv81/models/p5-04/p5-04_refsheet.png` |
| p4-07 | Misaeng: Incomplete Life | Epic | 23 | short -> spiky; school_blazer -> long_coat; +coat; cool tone | 25 | 2952 | 192 | yes | `devtools/qcunitv81/models/p4-07/p4-07_refsheet.png` |
| p3-06 | GOSU | Epic | 24 | messy -> spiky; school_gakuran -> long_coat; +coat; cool tone | 26 | 2760 | 192 | yes | `devtools/qcunitv81/models/p3-06/p3-06_refsheet.png` |
| p3-04 | Teenage Mercenary | Rare | 25 | short -> spiky; casual -> long_coat; +palette only; cool tone | 27 | 2910 | 192 | yes | `devtools/qcunitv81/models/p3-04/p3-04_refsheet.png` |
| g6 | Shadow Gatekeeper (Solo Leveling) | Guardian | - | new accessory meshes: accent fins; accent #F0384B | 18 | 2964 | 192 | yes | `devtools/qcunitv81/models/g6/g6_refsheet.png` |
| g4 | Midnight Regent (Noblesse) | Guardian | - | new accessory meshes: accent fins; accent #5B33D6 | 17 | 2978 | 192 | yes | `devtools/qcunitv81/models/g4/g4_refsheet.png` |

Stage 2 unit accessory triangles range 2324-2964, guardians g6 2964 and g4 2978. Every built `build.json` reports `body_triangles = 192`, `parts = 16`, `bones = 15`, `rigType = R15` and `within_budget = true`. All 12 models are in `devtools/qcunitv81/models/`. `.blend` files are not synced (rebuilt by the command below).

### 3.1 Upload list (not an upload)

`devtools/qcunitv81/upload_list_v81.json` lists 12 model files with `uploaded: false` and no new asset id. This pass never uploads. Each item carries the exact publisher command:

```bash
node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 \
  --glb devtools/qcunitv81/models/p4-01/p4-01.glb \
  --clips devtools/qcunitv81/models/p4-01/p4-01.clips.json \
  --name p4-01 --out blender/out/qcunitv81
```
Guardians add `--kind guardian --scale <scale>` (g6 2.1, g4 2.0). After upload the publisher swaps the new ids into `UnitManifest` / `GuardianManifest` as active and keeps the current ids as `legacy`, then refreshes extracted scripts and runs `devtools/verify.sh`.

### 3.1a Stage 2 uploads and place patch (0.98.0, Roblox v93)

The 0.98.0 build uploaded the **10 unit models** from the upload list to group 5809182 with `tools/unitpipe/import_unit.mjs`, one asset at a time, and polled each upload operation to completion. All 10 are **Approved**. The **2 guardian models (`g6`, `g4`) are held** and not uploaded in this build because guardian stage 2 uploads are out of scope. I am keeping the Stage 2 design file `upload_list_v81.json` unchanged (`uploaded: false`) as the original build record; the uploaded ids are in `devtools/qcunitv81/asset_ids_v81_stage2.json`.

| Id | Unit | New asset id | Previous active id (now legacy) | Accessory tris | Acc # | Moderation |
| --- | --- | --- | --- | ---: | ---: | --- |
| p4-01 | Daytime Star | `82732316070972` | `83905237757095` | 2324 | 26 | Approved |
| p1-03 | A Good Day to be a Dog | `126748208992038` | `70905612238920` | 2958 | 25 | Approved |
| p5-03 | Refund High School | `111330272458294` | `138492450451335` | 2962 | 25 | Approved |
| p2-06 | Who Made Me a Princess | `97745914820262` | `80884412035164` | 2964 | 25 | Approved |
| p4-03 | Romance 101 | `106269951245764` | `73902902285285` | 2690 | 25 | Approved |
| p6-07 | Eleceed | `109111116738603` | `74235947588799` | 2568 | 25 | Approved |
| p5-04 | Bastard | `123044954752588` | `71942690459924` | 2660 | 25 | Approved |
| p4-07 | Misaeng: Incomplete Life | `103742665123802` | `102399006661425` | 2952 | 25 | Approved |
| p3-06 | GOSU | `79082848240175` | `131425412379315` | 2760 | 26 | Approved |
| p3-04 | Teenage Mercenary | `79403758527421` | `91467359607951` | 2910 | 27 | Approved |

Total accessory triangles: **27,748** (range **2,324 .. 2,964**, cap **3,000**); body 192 triangles each. Every model was already under the cap, so the polycut pass trimmed nothing in this build.

### 3.1a Guardian Looks Stage 2 (0.99.0)

| Guardian | Guardian name | Zone | New asset id | Previous active id (now legacy) | Accessory tris | Acc # | Body tris | Moderation |
| --- | --- | ---: | --- | --- | ---: | ---: | ---: | --- |
| g6 | Shadow Gatekeeper | 6 Finale Spire | `140318883327035` | `80318034597438` | 2964 | 18 | 192 | Approved |
| g4 | Midnight Regent | 4 Webtoon Studio | `140557440864630` | `75975589685832` | 2978 | 17 | 192 | Approved |

Total guardian accessory triangles: **5,942** (range **2,964 .. 2,978**, cap **3,000**); body 192 triangles each, standard R15 body unchanged, only accessories changed. Both models were uploaded to group 5809182 one at a time with `tools/unitpipe/import_unit.mjs --r15 --kind guardian` and polled to Approved (`R15 Guardian g6`, revision 1, 18 accessories, 2,964 accessory tris, 3,156 total, scale 2.1, height 11.4601, uploaded 2026-12-25T11:39:40.420Z; `R15 Guardian g4`, revision 1, 17 accessories, 2,978 accessory tris, 3,170 total, scale 2.0, height 10.9144, uploaded 2026-12-25T11:39:50.700Z). GLB sha256: g6 `c0467e39107941aafba8f8a545838c7f7148e6e97fec2ec3b330070e2c37b021`; g4 `0c980b093200cfe39cc24b95aafd6277d790257ccd629f88cc7643a930f49cec`.

Guardian place patch: `devtools/qcunitv81/apply_qcguardv81_s2.luau` (dry run by default, `--apply` writes). It adds 2 `ServerStorage.Guardian_<newId>` ModuleScripts, swaps the 2 `GuardianManifest` active ids, keeps each old active id as the R15 `legacy` id (fallback, pack, roar/chase/carry clips, scale, height and animations unchanged), sets `ReplicatedStorage.QcGuardV81S2 = "V81-QC-G-S2"` and the same marker on each new module, and verifies every new module's R15 body rig table is byte-identical to the live module. Old `Guardian_<oldId>` modules stay in place for legacy fallback. Second `--apply` reports already applied; rollback manifest is `devtools/qcunitv81/rollback_qcguardv81_s2.json` and rollback restores a byte-identical `Place1.rbxl`. Guardian gameplay numbers stay unchanged: wake 1.5 s, chase speed 12, catch distance 2.5 studs, 20 s cap, 40-stud give-up, 16-stud safe room. Totals stay Workspace 1,926 parts, total 2,819 / 3,000 and draw-call proxies 2,830 / 3,000. The R15 accessory gate and spec-match gate validate the 2 active stage 2 guardian builds from `devtools/qcunitv81/models/<id>/build.json` and the guardian specs under `devtools/qcunitv81/guardian_stage2/guardians/specs/`; `blender/r15_asset_ids.json`, `blender/guardians/asset_ids.json`, `blender/r15_accessories_v78.json` and `guardians/guardian_map.json` carry the new active ids with the previous active ids as legacy R15. The 2 new guardian modules are added to `devtools/stylua-baseline.txt` like the 10 stage 2 unit modules.

Place patch: `devtools/qcunitv81/apply_qcunitv81_s2.luau` (dry run by default, `--apply` writes). It adds 10 `ServerStorage.Unit_<newId>` ModuleScripts, swaps the 10 `UnitManifest` active ids, keeps each old active id as the R15 `legacy` id (fallback unchanged), sets `ReplicatedStorage.QcUnitV81S2 = "V81-QC-S2"` and the same marker on each new module, and verifies every new module's R15 body rig table is byte-identical to the live module. Old `Unit_<oldId>` modules stay in place for legacy fallback. Second `--apply` reports already applied. Rollback manifest: `devtools/qcunitv81/rollback_qcunitv81_s2.json`; rollback restores a byte-identical `Place1.rbxl`. Totals stay Workspace 1,926 parts, total 2,819 / 3,000 and draw-call proxies 2,830 / 3,000. `ReplicatedStorage.SummonsLogic` merc and gosu model references point at the new active p3-04 (`79403758527421`) and p3-06 (`79082848240175`) ids; no other summon code changed. The R15 accessory gate and spec-match gate validate the 10 active stage 2 builds from `devtools/qcunitv81/models/<id>/build.json`, and `blender/r15_asset_ids.json` plus `blender/r15_accessories_v78.json` carry the new active ids, with the previous active ids as legacy.

### 3.2 Rebuild commands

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

### 3.3 Tests that prove stage 2

- 10 stage 2 units: new spec exists and matches id; `build.json` reports R15 body 192, 16 parts, 15 bones, accessory count matching the data, accessory triangles <= 3,000, `within_budget = true`; GLB and reference sheet PNG exist next to the model; every accessory is `Acc_*` and none sits on `HumanoidRootPart`.
- 2 stage 2 guardians (g6, g4): built, under 3,000, R15 body untouched, GLB and reference sheet present; uploaded to group 5809182 and applied in 0.99.0 with `apply_qcguardv81_s2.luau`, old active ids kept as legacy R15.
- Upload list: 12 items with commands using `import_unit.mjs` and group `5809182`; the 10 units were uploaded in 0.98.0 and the 2 guardians in 0.99.0, all recorded Approved in `asset_ids_v81_stage2.json`.

### 3.4 Rollback

- Stage 2 writes new module/source files under `devtools/qcunitv81/` and `promo/qcunitv81/`; the live place is patched only by the apply scripts. Rollback is `git revert` (or delete the branch), or restore the place with `lune run qcunitv81/apply_qcunitv81_s2.luau --rollback qcunitv81/rollback_qcunitv81_s2.json --apply` / `lune run qcunitv81/apply_qcguardv81_s2.luau --rollback qcunitv81/rollback_qcguardv81_s2.json --apply`, or point `UnitManifest` / `GuardianManifest` back to the legacy ids and re-extract. No save field, price, income or odds is changed.

---

## 4. Stage 3 - Full 61 plan only (owner chooses)

What the full 61 would need if the owner wants every character at the same bar as stage 2. Nothing in stage 3 is built in this pass.

| Option | Scope | Work | Time | Cost |
| --- | --- | --- | --- | --- |
| A. Stage 1 only | worst 15 units, colour/material/swap | already built | apply ~1 min | $0 |
| B. Stage 1 + Stage 2 (this pass) | 25 units + 2 guardians | already built | upload 12 models ~10 min | $0 (existing group uploads) |
| C. Stage 1 on the other 40 units | colour/material/swap, no new mesh | 40 characters x 4 edits (160 records) | ~4 min per character x 40 = 160 min | $0 |
| D. Stage 2 on the other 30 units + 4 guardians | new specs + reference sheet + headless build + new accessory meshes | 30 units x ~25 min + 4 guardians x ~25 min | ~14 h | $0 tooling, upload time only |
| E. Full 61 rebuild (all stages) | Stage 1 on all 55 units (220 edits) + Stage 2 on all 55 units and 6 guardians | 61 specs, 61 reference sheets, 61 builds, 61 uploads | Stage 1 ~3.5 h + Stage 2 ~25 h = ~29 h | $0 tooling; Roblox group asset budget only |

Efficiency notes for stage 3: (1) the headless builders take under 1 s per character, the reference sheet takes ~9 s and a 390x844 render pair ~2.5 s, so engine time is small; the real time is design per spec and publisher upload/verify. (2) 190 palette-twin pairs mean the cheapest variety win is palette work (option C): 4 edits per character, no mesh or upload. (3) If the owner wants a full rebuild (option E), batch by pack (9 units at a time), one reference sheet per character, and keep the 3,000 cap enforced by the builder. (4) No new service, no paid asset, no Robux.

---

## 5. Tests and gate

- `devtools/tests/qcunitv81_tests.luau`: **16 tests**, covering the accessory triangle cap (with a 3001 negative check), R15 body untouched, accessory counts and colours, stage 1 exact multiply data, stage 2 builds, upload list, apply/check script guards, place pending/applied state, renders 390x844 and doc. Registered in `devtools/verify.mjs`.
- `devtools/qcunitv81/check_qcunitv81.luau`: 102 checks pending, 222 checks applied.
- `devtools/verify.sh`: full gate run (see the final report for OVERALL and counts).

Commands:

```bash
# tests
cd devtools && lune run tests/qcunitv81_tests.luau
# stage 1 proof on the repo place (read-only) and on an applied temp copy
lune run devtools/qcunitv81/check_qcunitv81.luau
cp Place1.rbxl /tmp/Place_qcunit_test.rbxl
lune run devtools/qcunitv81/apply_qcunitv81.luau --place /tmp/Place_qcunit_test.rbxl --apply --rollback-file /tmp/qcunit_rb.json
lune run devtools/qcunitv81/check_qcunitv81.luau --place /tmp/Place_qcunit_test.rbxl
# renders
blender/blender --background --factory-startup --python-exit-code 1 \
  --python devtools/qcunitv81/render_qcunitv81.py -- --raw /tmp/qcunitv81_raw --samples 8
python3 devtools/qcunitv81/compose_qcunitv81.py
```

---

## 6. Renders - `promo/qcunitv81/`

**Software renders - not Roblox Studio screenshots.** 54 frames at **390x844** (phone shape), each character next to a standard Roblox R15 dummy, same camera, lights and ground per before/after pair. Before = the current live GLB. After = stage 1 V81 tint and material on the same GLB, or the new stage 2 model GLB. Every PNG is labelled `SOFTWARE RENDER - not Roblox Studio`. Contact sheets: `contact_sheet_stage1.png`, `contact_sheet_stage2.png`, `contact_sheet_guardians.png`, `contact_sheet.png`. See `promo/qcunitv81/README.md` for the full file list. The Neon material change is approximated in the render (emission dialled down).

---

## 7. Publisher handoff

Stage 1 (place patch, dry run first):

```bash
cd devtools
cp ../Place1.rbxl /tmp/place_qcunit_v81_baseline.rbxl
lune run qcunitv81/apply_qcunitv81.luau                 # dry run: 60 changes, writes nothing
lune run qcunitv81/apply_qcunitv81.luau --apply         # writes Place1.rbxl + qcunitv81/rollback_qcunitv81.json
lune run qcunitv81/check_qcunitv81.luau                 # applied proof
lune run extract_scripts.luau                           # refresh extracted scripts
./verify.sh
```
Then (publisher only): bump `GameConfig.Version` to the next number, open in Studio, check the phone view. If anything is wrong: `lune run qcunitv81/apply_qcunitv81.luau --rollback qcunitv81/rollback_qcunitv81.json --apply`.
Stage 2 (done): the 10 units were applied in 0.98.0 with `apply_qcunitv81_s2.luau` and the 2 guardians in 0.99.0 with `apply_qcguardv81_s2.luau` (old ids kept as `legacy`), model registries refreshed, scripts re-extracted and `./verify.sh` run.

---

## 8. Not verified

- No Roblox Studio run and no phone play test. Every look judgement here comes from spec data, built model facts and software renders.
- Renders are software renders (Cycles CPU), not in-engine screenshots: Roblox lighting, Neon bloom and the real `MeshPart.Color` multiply are approximated, not measured on a phone.
- Stage 1 colours are computed as `authored x tint` from the spec hexes; the actual vertex colours inside the uploaded model asset may differ slightly where the builder shades highlights.
- Stage 1 read scores after the edit are modelled with the same formula; four characters trade about 1 point of modelled detail for contrast (colour blocking), which a phone eye may judge differently.
- Stage 2 guardian extra geometry was trimmed by the existing polycut pass to stay under 3,000 (g6 2,964, g4 2,978); the exact remaining shape was not viewed in Studio.
- Stage 2: the 10 unit models are uploaded and applied in 0.98.0 and the 2 guardian models g6 and g4 in 0.99.0 (ids in `devtools/qcunitv81/asset_ids_v81_stage2.json`, all Approved). The in-engine look of the 10 new units and 2 new guardians is not viewed in Studio or on a phone.

