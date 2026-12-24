#!/usr/bin/env python3
"""Sync the uploaded silhouette pack into the repo gate inputs.

Run after `bash units/upload_units.sh` has uploaded all 55 cards:

  python3 units/sync_repo.py

Reads  : units/upload/manifest.json, units/designs.json, units/models/<card>/build.json,
         blender/ServerStorage/UnitManifest.lua (current 0.39.0 mapping), blender/r15_asset_ids.json
Writes : units/unit_map.json                       the one mapping file for the place apply script
         blender/ServerStorage/Unit_<newId>.lua    the new R15 modules (from units/upload/)
         blender/ServerStorage/UnitManifest.lua    card -> new model + legacy (0.39.0) + fallback
         blender/r15_asset_ids.json                saved ids: new / legacy / fallback, accessories, tris
         blender/units/<card>/<card>.{glb,clips.json,blend}  (gitignored build outputs for the gate)
         blender/model_build_facts.json            refreshed unit facts (via Blender)
"""
import json
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLENDER = ROOT / "blender"
SS = BLENDER / "ServerStorage"
VERSION = "0.40.0"

ENTRY_RE = re.compile(
    r'\["(p\d+-\d+)"\] = \{\n'
    r'\t\tmodelAssetId = "(\d+)",\n'
    r'\t\trigType = "R15",\n'
    r'\t\tanimations = \{ ([^}]*)\},\n'
    r'\t\tfallback = \{ modelAssetId = "(\d+)", animations = \{ ([^}]*)\} \},\n'
    r'\t\tlegacy = \{ modelAssetId = "(\d+)", rigType = "R15", animations = \{ ([^}]*)\} \},\n'
    r'\t\},'
)


def main():
    designs = json.loads((ROOT / "units" / "designs.json").read_text(encoding="utf-8"))["cards"]
    upload = json.loads((ROOT / "units" / "upload" / "manifest.json").read_text(encoding="utf-8"))["units"]
    missing = [c["id"] for c in designs if c["id"] not in upload]
    if missing:
        raise SystemExit(f"upload manifest is missing {len(missing)} cards: {missing[:5]}")
    ids = json.loads((BLENDER / "r15_asset_ids.json").read_text(encoding="utf-8"))
    manifest_src = (SS / "UnitManifest.lua").read_text(encoding="utf-8")
    old_entries = {m.group(1): m for m in ENTRY_RE.finditer(manifest_src)}
    if len(old_entries) != len(designs):
        raise SystemExit(f"UnitManifest.lua has {len(old_entries)} entries, expected {len(designs)}")

    # 1. copy new modules + build outputs
    (BLENDER / "units").mkdir(parents=True, exist_ok=True)
    mapping = {}
    new_blocks = []
    for c in designs:
        card = c["id"]
        old = old_entries[card]
        old_id = old.group(2)
        up = upload[card]
        new_id = up["modelAssetId"]
        if new_id == old_id:
            raise SystemExit(f"{card}: upload id equals the 0.39.0 id")
        lua_src = ROOT / "units" / "upload" / f"Unit_{new_id}.lua"
        if not lua_src.exists():
            raise SystemExit(f"{card}: missing {lua_src}")
        shutil.copyfile(lua_src, SS / f"Unit_{new_id}.lua")
        build = json.loads((ROOT / "units" / "models" / card / "build.json").read_text(encoding="utf-8"))
        if not build["within_budget"] or build["triangles"] > 3000:
            raise SystemExit(f"{card}: over triangle budget ({build['triangles']})")
        out_dir = BLENDER / "units" / card
        out_dir.mkdir(parents=True, exist_ok=True)
        for name in (f"{card}.glb", f"{card}.clips.json", f"{card}.blend"):
            shutil.copyfile(ROOT / "units" / "models" / card / name, out_dir / name)
        up_json = json.loads((ROOT / "units" / "upload" / f"{new_id}.json").read_text(encoding="utf-8"))
        moderation = up_json["model"]["moderationState"]
        clips = old.group(3)
        fb_id, fb_clips = old.group(4), old.group(5)
        new_blocks.append(
            f'\t["{card}"] = {{\n'
            f'\t\tmodelAssetId = "{new_id}",\n'
            f'\t\trigType = "R15",\n'
            f'\t\tanimations = {{ {clips} }},\n'
            f'\t\tfallback = {{ modelAssetId = "{fb_id}", animations = {{ {fb_clips} }} }},\n'
            f'\t\tlegacy = {{ modelAssetId = "{old_id}", rigType = "R15", animations = {{ {clips} }} }},\n'
            f'\t}},'
        )
        rec = dict(ids["units"][card])
        old_legacy = dict(rec.get("legacy", {}))
        rec["modelAssetId"] = new_id
        rec["accessories"] = sorted(up["r15"]["accessories"])
        rec["triangles"] = build["triangles"]
        rec["module"] = f"ServerStorage/Unit_{new_id}.lua"
        rec["moderationState"] = moderation
        rec["fullDetailTriangles"] = build["triangles"]
        rec["legacy"] = {
            "modelAssetId": old_id,
            "module": f"ServerStorage/Unit_{old_id}.lua",
            "animations": old_legacy.get("animations", ids.get("animations", {})),
            "triangles": old_legacy.get("triangles", rec.get("fullDetailTriangles", 0)),
            "moderationState": old_legacy.get("moderationState", "Approved"),
        }
        ids["units"][card] = rec
        mapping[card] = {
            "name": c["name"],
            "tier": c["tier"],
            "zone": c["zone"],
            "zoneName": c["pack"],
            "body": c["body"],
            "head": c["head"],
            "prop": c["prop"],
            "accent": c["accent"],
            "triangles": build["triangles"],
            "modelAssetId": new_id,
            "module": f"ServerStorage/Unit_{new_id}.lua",
            "legacy": {"modelAssetId": old_id, "module": f"ServerStorage/Unit_{old_id}.lua"},
            "fallback": {"modelAssetId": fb_id, "module": f"ServerStorage/Unit_{fb_id}.lua"},
        }

    # 2. rewrite UnitManifest.lua (keep the header, replace the block)
    head, sep, _ = manifest_src.partition('local UnitManifest = {\n')
    if not sep:
        raise SystemExit("UnitManifest.lua header not found")
    head = re.sub(
        r"-- UnitManifest: uploaded asset ids for the 55 hatched unit characters\..*?(?=\n\nlocal UnitManifest = \{)",
        "-- UnitManifest: uploaded asset ids for the 55 unit characters (silhouette pack 0.40.0).\n"
        "-- Generated from units/unit_map.json by units/sync_repo.py. Do not edit by hand.\n"
        "-- Server-only ModuleScript (ServerStorage). UnitCatalog maps a card id to these modules:\n"
        "--\n"
        "--   ServerStorage.Unit_<modelAssetId>           silhouette-pack R15 rig (R15 body parts, 15 R15 joints,\n"
        "--                                              official R15 idle/walk/run clips, Acc_* silhouette parts)\n"
        "--   ServerStorage.Unit_<legacy.modelAssetId>   0.39.0 low-poly R15 model, used when the new R15 model fails\n"
        "--   ServerStorage.Unit_<fallback.modelAssetId> old custom rig, used only when both R15 models fail\n"
        "--\n"
        "-- Entries are keyed by card id (p1-01 .. p6-10).",
        head,
        count=1,
        flags=re.S,
    )
    tail = "\n}\n\nreturn UnitManifest\n" + manifest_src.split("\n}\n\nreturn UnitManifest", 1)[1]
    (SS / "UnitManifest.lua").write_text(head + "local UnitManifest = {\n" + "\n".join(new_blocks) + tail, encoding="utf-8")

    # 3. r15_asset_ids.json
    (BLENDER / "r15_asset_ids.json").write_text(json.dumps(ids, indent=2) + "\n", encoding="utf-8")

    # 4. the one mapping file
    unit_map = {
        "schema": 1,
        "version": VERSION,
        "robuxVersion": 40,
        "generatedBy": "units/sync_repo.py",
        "note": "One mapping file for the silhouette pack. devtools/units/apply_units_v40.luau reads this file, writes ServerStorage.UnitManifest + ServerStorage.Unit_<id> and sets GameConfig.Version. Nothing per unit is edited by hand.",
        "place": {"manifest": "ServerStorage.UnitManifest", "modulePrefix": "ServerStorage.Unit_", "versionModule": "ReplicatedStorage.GameConfig"},
        "counts": {"units": len(mapping), "small": sum(1 for v in mapping.values() if v["body"] == "small"), "medium": sum(1 for v in mapping.values() if v["body"] == "medium"), "heavy": sum(1 for v in mapping.values() if v["body"] == "heavy"), "minTriangles": min(v["triangles"] for v in mapping.values()), "maxTriangles": max(v["triangles"] for v in mapping.values())},
        "units": mapping,
    }
    (ROOT / "units" / "unit_map.json").write_text(json.dumps(unit_map, indent=2) + "\n", encoding="utf-8")

    # 5. refresh unit facts
    res = subprocess.run(
        [str(BLENDER / "blender"), "--background", "--factory-startup", "--python-exit-code", "1",
         "--python", str(ROOT / "units" / "collect_unit_facts.py")],
        cwd=str(ROOT), capture_output=True, text=True,
    )
    ok = "UNIT_FACTS_OK" in res.stdout
    if res.returncode != 0 or not ok:
        print(res.stdout[-2000:])
        print(res.stderr[-2000:])
        raise SystemExit("collect_unit_facts.py failed")
    print(ok[-1])
    print(f"synced 55 units -> unit_map.json, UnitManifest.lua, r15_asset_ids.json, model_build_facts.json; tris {unit_map['counts']['minTriangles']}..{unit_map['counts']['maxTriangles']}")


if __name__ == "__main__":
    main()
