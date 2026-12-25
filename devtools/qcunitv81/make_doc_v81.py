#!/usr/bin/env python3
"""make_doc_v81.py - generate docs/QC_UNITS_V81.md from audit_v81.json, qcunit_v81.json and upload_list_v81.json."""
import json
from pathlib import Path

H = Path("devtools/qcunitv81")
audit = json.load(open(H / "audit_v81.json"))
data = json.load(open(H / "qcunit_v81.json"))
rows = {r["id"]: r for r in audit["rows"]}


def colset(r):
    pk = r["paletteKey"]
    return f"{r['colourCount']} ({pk['top']}/{pk['pants']}/{pk['accent']})"


def flags(r):
    f = []
    if r["plain"]:
        f.append("plain")
    if r["clash"]:
        f.append("clash")
    return ", ".join(f) if f else "-"


L = []
A = L.append
A("# Unit Look QC Round 2 - V81 (design and models only)\n")
A("Scope: deep look audit and staged plan for **Steal a Manhwa Pack** after the owner played on his phone and said the characters still look weak: the bodies are correct now, but the accessories were built fast. He judges with his eyes and wants real variety across 55 units and 6 guardians.\n")
A("**This pass does not edit `Place1.rbxl`, does not run `publish.mjs`, does not touch `.env` or `bin/` and does not bump `GameConfig.Version`.** Another chat owns the live place (v82). This document, the data tables in `devtools/qcunitv81/`, the stage 2 model files, the tests and the renders are design and model artifacts. The publisher applies stage 1 with `devtools/qcunitv81/apply_qcunitv81.luau` and uploads stage 2 with `tools/unitpipe/import_unit.mjs` when ready.\n")
A("- Pass marker: `ReplicatedStorage.QcUnitV81 = \"V81-QC\"` (an attribute, **not** a game version).")
A("- Game version: unchanged (`GameConfig.Version` is never written by this pass).")
A("- Locked rules intact: every character body is Roblox's standard R15 rig (16 parts, 15 canonical Motor6D joints, 192 body triangles), never modelled from scratch; only accessories are modelled (hair, clothes, face, extras); accessories stay at or under the 3,000 triangle budget per character; no paid items; the experience is never set to Public; the navy glass GUI palette is untouched; real manhwa titles are plain text only; free packs only; no PvP.")
A("- Status: Stage 1 (15 units, 60 exact edits, 75 part paint rows) and Stage 2 (10 units + 2 guardians built headless) are built. Stage 3 is plan only. Renders are **software renders** (Blender Cycles CPU), not Roblox Studio screenshots.\n")
A("Files owned by this pass:\n")
A("| File | Purpose |\n| --- | --- |\n| `docs/QC_UNITS_V81.md` | This audit and staged plan |\n| `devtools/qcunitv81/build_qcunitv81.py` | Audit model, stage 1 edit generator, stage 2 specs, single source of truth |\n| `devtools/qcunitv81/audit_v81.json` | All 61 audit rows + lookalike, plain, clash lists |\n| `devtools/qcunitv81/qcunit_v81.json` | Stage 1 (15 units / 60 edits), stage 2 (10 + 2), stage 3 plan, rules |\n| `devtools/qcunitv81/specs/*.json` | The 10 stage 2 unit specs (new accessory meshes) |\n| `devtools/qcunitv81/guardian_stage2/` | The 2 stage 2 guardian specs + staged designs |\n| `devtools/qcunitv81/build_guardian_stage2.py` | Headless guardian builder wrapper (existing pipeline + new extras) |\n| `devtools/qcunitv81/models/<id>/` | Built GLB, clips, build.json, reference sheet PNG + MD per character |\n| `devtools/qcunitv81/finalize_stage2.py` | Folds build facts into the data + writes the upload list |\n| `devtools/qcunitv81/upload_list_v81.json` | 12 model files and commands for the publisher (nothing uploaded) |\n| `devtools/qcunitv81/apply_qcunitv81.luau` | Idempotent dry-run-default apply + rollback for stage 1 |\n| `devtools/qcunitv81/check_qcunitv81.luau` | Read-only before/after proof for stage 1 |\n| `devtools/qcunitv81/render_qcunitv81.py` | Software renderer (Blender Cycles CPU, 390x844, R15 dummy) |\n| `devtools/qcunitv81/compose_qcunitv81.py` | Labels, contact sheets, `promo/qcunitv81/README.md` |\n| `devtools/tests/qcunitv81_tests.luau` | Failing-first tests, registered in `devtools/verify.mjs` |\n| `promo/qcunitv81/*.png` | 54 before/after software renders + 4 contact sheets |\n")

A("---\n\n## 1. Audit: all 61 characters\n")
A("Facts are read from `blender/specs/*.json` (55 units), `blender/guardians/specs/*.json` (6 guardians), `blender/r15_accessories_v78.json` (accessory counts and triangles of the live 0.78.0 models) and the built model facts (`blender/units_v76`, `blender/units_v77`, `guardians/out_v78`).\n")
A("Columns:")
A("- **Acc # / acc tris**: welded `Acc_*` accessories and accessory triangles only (cap 3,000; body is 192 on all 61).")
A("- **Head cov**: share of the 6 faces of the R15 head box touched by a head-hosted accessory box (a face counts above 15% overlap). **Faces** is how many of the 6 are covered.")
A("- **Hair / clothing / colour set**: `hair.style`, number of clothing pieces in the spec (top, sleeves, forearms, shirt, collar, cuffs, trim, buttons, pants, belt, socks, shoes, sole, plus coat/skirt/headband/glasses/sword/hairclip), number of distinct hexes (top/pants/accent shown).")
A("- **Read at 30 / 100 studs**: a 0-100 read score from one fixed formula on the spec colours and head coverage. At 30 studs (close, phone plot) the formula weights hair/skin contrast 0.26, top/pants contrast 0.20, accent contrast 0.16, extras 0.12, colour richness 0.12 and head coverage 0.14. At 100 studs (far, zone view) small details fade: hair/skin 0.34, top/pants 0.24, accent 0.20, extras 0.07, colour richness 0.05, head coverage 0.10. Bands: **Strong** >= 55, **Fair** 38-54, **Weak** < 38. Read is a proxy for a phone look, not a Studio screenshot.")
A("- **Flags**: `plain` = weak read (< 40) with at most 1 extra or at most 9 colours. `clash` = dominant top colour is closer to another rarity's colour by 30+ RGB units, or the rarity trim contrast on the top is under 1.6x (the rarity colour does not read). Rarity colours: Common `#8E98A6`, Rare `#4A8BE0`, Epic `#9B5CF0`, Legendary `#F2B93B`, Mythic `#E0362F`.\n")
A("| Unit | Manhwa | Rarity | Acc # | Acc tris | Head cov % (faces) | Hair shape | Clothing pieces | Colour set (top/pants/accent) | Read 30 studs | Read 100 studs | Flags |\n| --- | --- | --- | ---: | ---: | ---: | --- | ---: | --- | --- | --- | --- |")
units = [r for r in audit["rows"] if r["kind"] == "unit"]
guards = [r for r in audit["rows"] if r["kind"] == "guardian"]
for r in units + guards:
    rid = r["id"] + (" (guardian)" if r["kind"] == "guardian" else "")
    A(f"| {rid} | {r['manhwa']} | {r['rarity']} | {r['accessoryCount']} | {r['accessoryTriangles']} | {r['headCoveragePct']}% ({r['headFaces']}/6) | {r['hairShape']} | {r['clothingPieces']} | {colset(r)} | {r['read30']} {r['band30']} | {r['read100']} {r['band100']} | {flags(r)} |")
A("")
A("Totals: 61 characters, **153,392 accessory triangles** (max **2,996** on g3, min **1,910** on p6-07), every character at or under the 3,000 cap, 192 body triangles each. Unit tiers: 15 Common, 12 Rare, 13 Epic, 8 Legendary, 7 Mythic, plus 6 guardians.\n")

A("### 1.1 Characters that look like each other (shape groups)\n")
A("Same hair style + same outfit style gives a shared silhouette. There are **190 palette-twin pairs** (top and pants within 35 RGB units). These are the main reason the owner sees weak variety.\n")
A("| Hair | Outfit | Count | Units |\n| --- | --- | ---: | --- |")
for g in audit["lookalikes"]["shapeGroups"]:
    A(f"| {g['hair']} | {g['outfit']} | {g['count']} | {', '.join(g['ids'])} |")
A("")
A("Plain characters (low read, few extras or few colours): " + ", ".join(f"`{x}`" for x in audit["plain"]) + ".\n")
A("Rarity-colour clashes (dominant colour belongs to another tier, or the rarity trim does not read): " + ", ".join(f"`{x}`" for x in audit["rarityClash"]) + ".\n")

A("---\n\n## 2. Stage 1 - Colour and material fixes plus swapped accessory parts (worst 15)\n")
A("Goal: cheapest, biggest read. No new mesh, no upload, no new asset id. The live unit ModuleScript loads the shared model asset and welds each `Acc_*` part; the apply script adds one paint table and one hook to the existing accessory loop:\n")
A("```lua\nlocal paint = UNIT.qcPaint[a.name]\nif paint then\n\tacc.Color = Color3.fromRGB(paint.tint[1], paint.tint[2], paint.tint[3])\n\tacc.Material = (Enum.Material :: any)[paint.material]\nend\n```")
A("`MeshPart.Color` multiplies the authored vertex colour, so every edit is a **tint** and the after colour is the exact component-wise multiply `authored x tint`. Four edits per character on distinct accessory parts: (1) **rarity-accent** recolor of a large extras/clothes part with the rarity colour and a Neon/SmoothPlastic material, (2) **body-contrast** recolor of the darker of top/pants to reach >= 3.0x top/pants contrast, (3) **hair-material** white tint + matte SmoothPlastic so the authored hair colour is not darkened by a grey import tint, (4) **part-swap** between two remaining accessory parts: A takes B's hue, B carries the rarity accent. Candidate parts are ranked with the same read formula.\n")
A("Stage 1 data: `devtools/qcunitv81/qcunit_v81.json` -> `stage1Units` (15 characters, 60 change records, 75 part paint rows).\n")
A("| # | Unit | Manhwa | Rarity | Read 30 before -> after | Read 100 before -> after | Acc tris | Edits |\n| ---: | --- | --- | --- | --- | --- | ---: | ---: |")
for st in data["stage1Units"]:
    A(f"| {st['readRank']} | {st['unit']} | {st['manhwa']} | {st['rarity']} | {st['read30Before']} -> {st['read30After']} | {st['read100Before']} -> {st['read100After']} | {st['accessoryTriangles']} | {len(st['edits'])} |")
A("")
A("### 2.1 Exact before and after values per character\n")
for st in data["stage1Units"]:
    A(f"#### {st['unit']} - {st['manhwa']} ({st['rarity']})\n")
    A("| Kind | Part | Before colour | Tint | After colour | Material before -> after | Swap partner | Why |\n| --- | --- | --- | --- | --- | --- | --- | --- |")
    for e in st["edits"]:
        other = e.get("otherPart", "-")
        if e["kind"] == "swap":
            other = f"{e['otherPart']} (before {e['otherBefore']['color']} -> after {e['otherAfter']['color']})"
        A(f"| {e['kind']} | {e['part']} | {e['before']['color']} | {e['tint']} | {e['after']['color']} | asset -> {e['after']['material']} | {other} | {e['why']} |")
    A("")
A("### 2.2 Tests that prove stage 1\n")
A("- `devtools/tests/qcunitv81_tests.luau`: stage 1 count (15 characters, 60 records), every after colour equals `before x tint`, every paint part exists in the model accessory list, paint table size 4-5, materials valid.")
A("- `lune run devtools/qcunitv81/check_qcunitv81.luau` (read-only): pending state **102 passed, 0 failed**; applied temp copy **222 passed, 0 failed**. Proves the R15 rig table is byte-identical, `GameConfig` is unchanged, every paint row matches the data and only the 15 stage 1 modules differ from the extracted originals.")
A("- Apply dry run: 60 change records on 75 part paint rows across 15 characters, writes nothing. Apply on `/tmp` copy: second `--apply` prints `already applied (V81-QC)` and writes nothing. Rollback: restored place is byte-identical (`cmp`) to the original.\n")
A("### 2.3 Rollback\n")
A("- Staging copy: `lune run devtools/qcunitv81/apply_qcunitv81.luau --rollback devtools/qcunitv81/rollback_qcunitv81.json --apply` restores the 15 exact original module sources and clears `QcUnitV81` on `ReplicatedStorage` and each module.")
A("- Live place: publisher restores `Place1.rbxl` from git before publishing, re-extracts scripts and re-runs `devtools/verify.sh`.")
A("- Rollback trigger: any accessory part loses its authored colour, any `Acc_*` part fails to weld, or any body part changes look.\n")

A("---\n\n## 3. Stage 2 - New accessory meshes for the 10 weakest remaining units and the 2 weakest guardians\n")
A("The 10 weakest units **after** the stage 1 15 (ranks 16-25, so no character repeats and 25 units are touched in total) get a new spec with new hair shape, new outfit shape, new extras (headband, glasses, hairclip, skirt, coat, glow) and a stronger two-tone palette. The model is built headless with the existing Blender pipeline (`blender/build_unit_accessories.py --spec ... --budget 3000`): the R15 body stays the 16 plain boxes / 192 triangles, and every new piece is an `Acc_*` accessory mesh. The 2 weakest guardians (`g6`, `g4`) get new crown-fin and collar gem accessory geometry added through the existing guardian pipeline (`guardians/build_guardian_accessories.py` functions reused by `devtools/qcunitv81/build_guardian_stage2.py`), then trimmed by the existing seam-lock polycut pass to fit the cap.\n")
A("Reference sheet habit: one house-style reference sheet per character, saved next to its model as `devtools/qcunitv81/models/<id>/<id>_refsheet.png` (plus `<id>.md`), generated from the new spec with `refsheets/make_refsheet.py`.\n")
A("| Id | Name | Rarity | Rank | Changes (hair / outfit / extras added / tone) | Acc # | Accessory tris | Body tris | Under 3,000 | Reference sheet |\n| --- | --- | --- | ---: | --- | ---: | ---: | ---: | --- | --- |")
for s in data["stage2Units"]:
    c = s["changes"]
    b = s["build"]
    ch = f"{c['hair']}; {c['outfit']}; +{', '.join(c['extrasAdded']) if c['extrasAdded'] else 'palette only'}; {c['tone']} tone"
    A(f"| {s['unit']} | {s['manhwa']} | {s['rarity']} | {s['readRank']} | {ch} | {b['accessoryCount']} | {b['accessoryTriangles']} | {b['bodyTriangles']} | {'yes' if b['withinBudget'] else 'no'} | `devtools/qcunitv81/models/{s['unit']}/{s['unit']}_refsheet.png` |")
for s in data["stage2Guardians"]:
    b = s["build"]
    A(f"| {s['guardian']} | {s['name']} ({s['manhwa']}) | Guardian | - | new accessory meshes: {s['extra']}; accent {s['accent']} | {b['accessoryCount']} | {b['accessoryTriangles']} | {b['bodyTriangles']} | {'yes' if b['withinBudget'] else 'no'} | `devtools/qcunitv81/models/{s['guardian']}/{s['guardian']}_refsheet.png` |")
A("")
us = [s["build"]["accessoryTriangles"] for s in data["stage2Units"]]
gs = [s["build"]["accessoryTriangles"] for s in data["stage2Guardians"]]
A(f"Stage 2 unit accessory triangles range {min(us)}-{max(us)}, guardians g6 {gs[0]} and g4 {gs[1]}. Every built `build.json` reports `body_triangles = 192`, `parts = 16`, `bones = 15`, `rigType = R15` and `within_budget = true`. All 12 models are in `devtools/qcunitv81/models/`. `.blend` files are not synced (rebuilt by the command below).\n")
A("### 3.1 Upload list (not an upload)\n")
A("`devtools/qcunitv81/upload_list_v81.json` lists 12 model files with `uploaded: false` and no new asset id. This pass never uploads. Each item carries the exact publisher command:\n")
A("```bash\nnode tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 \\\n  --glb devtools/qcunitv81/models/p4-01/p4-01.glb \\\n  --clips devtools/qcunitv81/models/p4-01/p4-01.clips.json \\\n  --name p4-01 --out blender/out/qcunitv81\n```")
A("Guardians add `--kind guardian --scale <scale>` (g6 2.1, g4 2.0). After upload the publisher swaps the new ids into `UnitManifest` / `GuardianManifest` as active and keeps the current ids as `legacy`, then refreshes extracted scripts and runs `devtools/verify.sh`.\n")
A("### 3.2 Rebuild commands\n")
A("```bash\npython3 devtools/qcunitv81/build_qcunitv81.py\nfor id in p4-01 p1-03 p5-03 p2-06 p4-03 p6-07 p5-04 p4-07 p3-06 p3-04; do\n  blender/blender --background --factory-startup --python-exit-code 1 \\\n    --python blender/build_unit_accessories.py -- \\\n    --spec devtools/qcunitv81/specs/$id.json --out devtools/qcunitv81/models --budget 3000 --no-render\ndone\nblender/blender --background --factory-startup --python-exit-code 1 \\\n  --python devtools/qcunitv81/build_guardian_stage2.py -- --only g6,g4 --out devtools/qcunitv81/models --budget 3000\npython3 devtools/qcunitv81/finalize_stage2.py\n```\n")
A("### 3.3 Tests that prove stage 2\n")
A("- 10 stage 2 units: new spec exists and matches id; `build.json` reports R15 body 192, 16 parts, 15 bones, accessory count matching the data, accessory triangles <= 3,000, `within_budget = true`; GLB and reference sheet PNG exist next to the model; every accessory is `Acc_*` and none sits on `HumanoidRootPart`.")
A("- 2 stage 2 guardians (g6, g4): built, under 3,000, R15 body untouched, GLB and reference sheet present.")
A("- Upload list: 12 items, `uploaded = false`, no model asset id, commands use `import_unit.mjs` and group `5809182`.\n")
A("### 3.4 Rollback\n")
A("- Stage 2 writes only new files under `devtools/qcunitv81/` and `promo/qcunitv81/`; the live place is untouched. Rollback is `git revert` (or delete the branch). After the publisher uploads, the old ids stay in place as `legacy`: point `UnitManifest` / `GuardianManifest` back to the legacy ids and re-extract. No save field, price, income or odds is changed.\n")

A("---\n\n## 4. Stage 3 - Full 61 plan only (owner chooses)\n")
A("What the full 61 would need if the owner wants every character at the same bar as stage 2. Nothing in stage 3 is built in this pass.\n")
A("| Option | Scope | Work | Time | Cost |\n| --- | --- | --- | --- | --- |")
A("| A. Stage 1 only | worst 15 units, colour/material/swap | already built | apply ~1 min | $0 |")
A("| B. Stage 1 + Stage 2 (this pass) | 25 units + 2 guardians | already built | upload 12 models ~10 min | $0 (existing group uploads) |")
A("| C. Stage 1 on the other 40 units | colour/material/swap, no new mesh | 40 characters x 4 edits (160 records) | ~4 min per character x 40 = 160 min | $0 |")
A("| D. Stage 2 on the other 30 units + 4 guardians | new specs + reference sheet + headless build + new accessory meshes | 30 units x ~25 min + 4 guardians x ~25 min | ~14 h | $0 tooling, upload time only |")
A("| E. Full 61 rebuild (all stages) | Stage 1 on all 55 units (220 edits) + Stage 2 on all 55 units and 6 guardians | 61 specs, 61 reference sheets, 61 builds, 61 uploads | Stage 1 ~3.5 h + Stage 2 ~25 h = ~29 h | $0 tooling; Roblox group asset budget only |")
A("")
A("Efficiency notes for stage 3: (1) the headless builders take under 1 s per character, the reference sheet takes ~9 s and a 390x844 render pair ~2.5 s, so engine time is small; the real time is design per spec and publisher upload/verify. (2) 190 palette-twin pairs mean the cheapest variety win is palette work (option C): 4 edits per character, no mesh or upload. (3) If the owner wants a full rebuild (option E), batch by pack (9 units at a time), one reference sheet per character, and keep the 3,000 cap enforced by the builder. (4) No new service, no paid asset, no Robux.\n")

A("---\n\n## 5. Tests and gate\n")
A("- `devtools/tests/qcunitv81_tests.luau`: **14 tests**, covering the accessory triangle cap (with a 3001 negative check), R15 body untouched, accessory counts and colours, stage 1 exact multiply data, stage 2 builds, upload list, apply/check script guards, place pending/applied state, renders 390x844 and doc. Registered in `devtools/verify.mjs`.")
A("- `devtools/qcunitv81/check_qcunitv81.luau`: 102 checks pending, 222 checks applied.")
A("- `devtools/verify.sh`: full gate run (see the final report for OVERALL and counts).\n")
A("Commands:\n")
A("```bash\n# tests\ncd devtools && lune run tests/qcunitv81_tests.luau\n# stage 1 proof on the repo place (read-only) and on an applied temp copy\nlune run devtools/qcunitv81/check_qcunitv81.luau\ncp Place1.rbxl /tmp/Place_qcunit_test.rbxl\nlune run devtools/qcunitv81/apply_qcunitv81.luau --place /tmp/Place_qcunit_test.rbxl --apply --rollback-file /tmp/qcunit_rb.json\nlune run devtools/qcunitv81/check_qcunitv81.luau --place /tmp/Place_qcunit_test.rbxl\n# renders\nblender/blender --background --factory-startup --python-exit-code 1 \\\n  --python devtools/qcunitv81/render_qcunitv81.py -- --raw /tmp/qcunitv81_raw --samples 8\npython3 devtools/qcunitv81/compose_qcunitv81.py\n```\n")

A("---\n\n## 6. Renders - `promo/qcunitv81/`\n")
A("**Software renders - not Roblox Studio screenshots.** 54 frames at **390x844** (phone shape), each character next to a standard Roblox R15 dummy, same camera, lights and ground per before/after pair. Before = the current live GLB. After = stage 1 V81 tint and material on the same GLB, or the new stage 2 model GLB. Every PNG is labelled `SOFTWARE RENDER - not Roblox Studio`. Contact sheets: `contact_sheet_stage1.png`, `contact_sheet_stage2.png`, `contact_sheet_guardians.png`, `contact_sheet.png`. See `promo/qcunitv81/README.md` for the full file list. The Neon material change is approximated in the render (emission dialled down).\n")

A("---\n\n## 7. Publisher handoff\n")
A("Stage 1 (place patch, dry run first):\n")
A("```bash\ncd devtools\ncp ../Place1.rbxl /tmp/place_qcunit_v81_baseline.rbxl\nlune run qcunitv81/apply_qcunitv81.luau                 # dry run: 60 changes, writes nothing\nlune run qcunitv81/apply_qcunitv81.luau --apply         # writes Place1.rbxl + qcunitv81/rollback_qcunitv81.json\nlune run qcunitv81/check_qcunitv81.luau                 # applied proof\nlune run extract_scripts.luau                           # refresh extracted scripts\n./verify.sh\n```")
A("Then (publisher only): bump `GameConfig.Version` to the next number, open in Studio, check the phone view. If anything is wrong: `lune run qcunitv81/apply_qcunitv81.luau --rollback qcunitv81/rollback_qcunitv81.json --apply`.")
A("Stage 2 (after stage 1): read `devtools/qcunitv81/upload_list_v81.json`, run the 12 commands, add the 12 new ids to `UnitManifest` / `GuardianManifest` (keep the current ids as `legacy`), refresh the model registry, re-extract and run `./verify.sh`.\n")

A("---\n\n## 8. Not verified\n")
A("- No Roblox Studio run and no phone play test. Every look judgement here comes from spec data, built model facts and software renders.")
A("- Renders are software renders (Cycles CPU), not in-engine screenshots: Roblox lighting, Neon bloom and the real `MeshPart.Color` multiply are approximated, not measured on a phone.")
A("- Stage 1 colours are computed as `authored x tint` from the spec hexes; the actual vertex colours inside the uploaded model asset may differ slightly where the builder shades highlights.")
A("- Stage 1 read scores after the edit are modelled with the same formula; four characters trade about 1 point of modelled detail for contrast (colour blocking), which a phone eye may judge differently.")
A("- Stage 2 guardian extra geometry was trimmed by the existing polycut pass to stay under 3,000 (g6 2,964, g4 2,978); the exact remaining shape was not viewed in Studio.")
A("- Stage 2 models are not uploaded and no new asset ids exist yet.\n")

doc = "\n".join(L) + "\n"
Path("docs/QC_UNITS_V81.md").write_text(doc, encoding="utf-8")
print("doc chars", len(doc), "lines", doc.count("\n"))
