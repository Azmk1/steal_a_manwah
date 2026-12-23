#!/usr/bin/env python3
"""Assemble the standard-R15 deliverables from the unitpipe upload results.

Reads the upload manifests under blender/out/r15_units and blender/out/r15_guardians (gitignored)
plus the existing legacy manifests, and writes the committed files:

  blender/ServerStorage/Unit_<newId>.lua            standard R15 unit modules (copies of the importer output)
  blender/ServerStorage/UnitManifest.lua            R15 model id + official R15 clips, with legacy fallback per card
  blender/guardians/ServerStorage/Guardian_<newId>.lua   standard R15 guardian modules
  blender/guardians/ServerStorage/GuardianManifest.lua   R15 guardian + fallback + unchanged pack entries
  blender/r15_asset_ids.json                        all R15 unit + guardian asset ids and rig facts
  blender/guardians/asset_ids.json                  updated: new R15 id/clips per guardian, old id kept under "legacy"

Old custom-rig Unit_<oldId>.lua and Guardian_<oldId>.lua modules stay in ServerStorage as the fallback.
Run from the repo root:  python3 blender/tools/assemble_r15.py
"""
from __future__ import annotations

import json
import re
import shutil
from pathlib import Path

HERE = Path(__file__).resolve().parent
BLENDER = HERE.parent
ROOT = BLENDER.parent
UNITS_OUT = BLENDER / "out" / "r15_units"
GUARDS_OUT = BLENDER / "out" / "r15_guardians"
UNIT_STORAGE = BLENDER / "ServerStorage"
GUARD_STORAGE = BLENDER / "guardians" / "ServerStorage"
GUARD_ASSET_IDS = BLENDER / "guardians" / "asset_ids.json"
R15_ASSET_IDS = BLENDER / "r15_asset_ids.json"

R15_ANIMATIONS = {"idle": "507766666", "walk": "507777826", "run": "507767714"}
GROUP_ID = "5809182"


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def lua_str(value) -> str:
    return '"' + str(value).replace("\\", "\\\\").replace('"', '\\"') + '"'


# ----- Legacy unit manifest (old custom-rig ids; also reads the new format on a re-run) -----
def read_unit_legacy(path: Path) -> dict:
    src = path.read_text(encoding="utf-8")
    legacy = {}
    for m in re.finditer(
        r'\["(p\d-\d+)"\] = \{\s*modelAssetId = "(\d+)",\s*(?:rigType = "R15",\s*animations = \{[^}]*\},\s*)?'
        r'(?:fallback = \{ modelAssetId = "(\d+)", animations = \{ idle = "(\d+)", walk = "(\d+)", run = "(\d+)" \} \},?|'
        r'animations = \{ idle = "(\d+)", walk = "(\d+)", run = "(\d+)" \} \},?)',
        src,
    ):
        card = m.group(1)
        if m.group(3):
            legacy[card] = {
                "modelAssetId": m.group(3),
                "animations": {"idle": m.group(4), "walk": m.group(5), "run": m.group(6)},
            }
        else:
            legacy[card] = {
                "modelAssetId": m.group(2),
                "animations": {"idle": m.group(7), "walk": m.group(8), "run": m.group(9)},
            }
    return legacy


# ----- Legacy guardian manifest (old custom-rig ids; also reads the new format on a re-run) -----
def read_guardian_manifest(path: Path) -> dict:
    src = path.read_text(encoding="utf-8")
    entries = {}
    for m in re.finditer(r"\n\t(p\d) = \{\n(.*?)\n\t\},(?=\n)", src, re.S):
        pack_id, body = m.group(1), m.group(2)

        def grab(pattern: str, text: str = body):
            hit = re.search(pattern, text, re.S)
            if not hit:
                raise RuntimeError(f"could not parse {pattern!r} in GuardianManifest {pack_id}")
            return hit.groups()

        zone = int(grab(r"zone = (\d+),")[0])
        entry_pack_id = grab(r'packId = "([^"]+)"')[0]
        name = grab(r'name = "([^"]+)"')[0]
        manhwa = grab(r'manhwa = "([^"]+)"')[0]
        zone_name = grab(r'zoneName = "([^"]+)"')[0]
        g = re.search(r"guardian = \{(.*?)\n\t\t\},\n\t\tpack = \{", body, re.S).group(1)
        fb = re.search(
            r'fallback = \{\s*modelAssetId = "(\d+)",\s*animations = \{\s*idle = "(\d+)",\s*walk = "(\d+)",\s*run = "(\d+)",?\s*\},?\s*\},?',
            g,
            re.S,
        )
        if fb:
            legacy_id = fb.group(1)
            legacy_anims = {"idle": fb.group(2), "walk": fb.group(3), "run": fb.group(4)}
        else:
            legacy_id = re.search(r'modelAssetId = "(\d+)"', g).group(1)
            anims = re.search(r'animations = \{\s*idle = "(\d+)",\s*walk = "(\d+)",\s*run = "(\d+)",?\s*\}', g, re.S)
            legacy_anims = {"idle": anims.group(1), "walk": anims.group(2), "run": anims.group(3)}
        p = re.search(
            r'pack = \{\s*modelAssetId = "(\d+)",\s*name = "([^"]*)",\s*emblem = "([^"]*)",\s*rank = (\d+),\s*\}',
            body,
            re.S,
        )
        entries[pack_id] = {
            "zone": zone,
            "packId": entry_pack_id,
            "name": name,
            "manhwa": manhwa,
            "zoneName": zone_name,
            "guardianAssetId": legacy_id,
            "guardianAnimations": legacy_anims,
            "pack": {
                "modelAssetId": p.group(1),
                "name": p.group(2),
                "emblem": p.group(3),
                "rank": int(p.group(4)),
            },
        }
    return entries


def write_unit_manifest(legacy: dict, r15_units: dict) -> None:
    lines = [
        "--!strict",
        "-- UnitManifest: uploaded asset ids for the 55 hatched unit characters.",
        "-- Generated by blender/tools/assemble_r15.py from blender/out/r15_units/manifest.json + the legacy manifest.",
        "-- Do not edit by hand. Rebuild with blender/build_unit.py and upload with blender/tools/upload_r15.sh.",
        "-- Server-only ModuleScript (ServerStorage). UnitCatalog maps a card id to these modules:",
        "--",
        "--   ServerStorage.Unit_<modelAssetId>        standard Roblox R15 rig (R15 body parts, 15 R15 joints,",
        "--                                            official R15 idle/walk/run clips, Acc_* accessory parts)",
        "--   ServerStorage.Unit_<fallback.modelAssetId>  old custom rig, used only when the R15 model fails",
        "--",
        "-- Entries are keyed by card id (p1-01 .. p6-10). fallback holds the old custom-rig model + clip ids.",
        "",
        "local UnitManifest = {",
    ]
    for card in sorted(r15_units):
        r = r15_units[card]
        old = legacy.get(card)
        if old is None:
            raise RuntimeError(f"no legacy fallback entry for {card} in the old UnitManifest")
        lines += [
            f'\t["{card}"] = {{',
            f'\t\tmodelAssetId = "{r["modelAssetId"]}",',
            '\t\trigType = "R15",',
            f'\t\tanimations = {{ idle = "{R15_ANIMATIONS["idle"]}", walk = "{R15_ANIMATIONS["walk"]}", run = "{R15_ANIMATIONS["run"]}" }},',
            f'\t\tfallback = {{ modelAssetId = "{old["modelAssetId"]}", animations = {{ idle = "{old["animations"]["idle"]}", walk = "{old["animations"]["walk"]}", run = "{old["animations"]["run"]}" }} }},',
            "\t},",
        ]
    lines += ["}", "", "return UnitManifest", ""]
    (UNIT_STORAGE / "UnitManifest.lua").write_text("\n".join(lines), encoding="utf-8")


def write_guardian_manifest(legacy: dict, r15_guards: dict) -> None:
    lines = [
        "--!strict",
        "-- GuardianManifest: uploaded asset ids for the six zone guardians and the six buried card packs.",
        "-- Generated by blender/tools/assemble_r15.py from blender/out/r15_guardians/manifest.json + the legacy manifest.",
        "-- Do not edit by hand. Rebuild with blender/guardians/build_guardian.py and upload with blender/tools/upload_r15.sh.",
        "-- Server-only ModuleScript (ServerStorage). GuardianCatalog maps a zone or pack id to these modules:",
        "--",
        "--   ServerStorage.Guardian_<guardian.modelAssetId>            standard Roblox R15 guardian (1.4x height,",
        "--                                                             official R15 idle/walk/run clips, Acc_* parts)",
        "--   ServerStorage.Guardian_<guardian.fallback.modelAssetId>   old custom guardian rig, fallback only",
        "--   ServerStorage.Pack_<pack.modelAssetId>                    static buried card pack model",
        "--",
        "-- Entries are keyed by pack id (p1..p6). zone is the number 1..6.",
        "",
        "local GuardianManifest = {",
    ]
    for pack_id in sorted(legacy):
        old = legacy[pack_id]
        r = r15_guards["g" + str(old["zone"])]
        lines += [
            f'\t{pack_id} = {{',
            f'\t\tzone = {old["zone"]},',
            f'\t\tpackId = "{old["packId"]}",',
            f'\t\tname = {lua_str(old["name"])},',
            f'\t\tmanhwa = {lua_str(old["manhwa"])},',
            f'\t\tzoneName = {lua_str(old["zoneName"])},',
            "\t\tguardian = {",
            f'\t\t\tmodelAssetId = "{r["modelAssetId"]}",',
            '\t\t\trigType = "R15",',
            f'\t\t\tscale = {r["r15"]["scale"]},',
            f'\t\t\theightStuds = {r["r15"]["heightStuds"]},',
            "\t\t\tanimations = {",
            f'\t\t\t\tidle = "{R15_ANIMATIONS["idle"]}",',
            f'\t\t\t\twalk = "{R15_ANIMATIONS["walk"]}",',
            f'\t\t\t\trun = "{R15_ANIMATIONS["run"]}",',
            "\t\t\t},",
            "\t\t\tfallback = {",
            f'\t\t\t\tmodelAssetId = "{old["guardianAssetId"]}",',
            "\t\t\t\tanimations = {",
            f'\t\t\t\t\tidle = "{old["guardianAnimations"]["idle"]}",',
            f'\t\t\t\t\twalk = "{old["guardianAnimations"]["walk"]}",',
            f'\t\t\t\t\trun = "{old["guardianAnimations"]["run"]}",',
            "\t\t\t\t},",
            "\t\t\t},",
            "\t\t},",
            "\t\tpack = {",
            f'\t\t\tmodelAssetId = "{old["pack"]["modelAssetId"]}",',
            f'\t\t\tname = {lua_str(old["pack"]["name"])},',
            f'\t\t\temblem = {lua_str(old["pack"]["emblem"])},',
            f'\t\t\trank = {old["pack"]["rank"]},',
            "\t\t},",
            "\t},",
        ]
    lines += ["}", "", "return GuardianManifest", ""]
    (GUARD_STORAGE / "GuardianManifest.lua").write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    unit_manifest = load_json(UNITS_OUT / "manifest.json")["units"]
    guard_manifest = load_json(GUARDS_OUT / "manifest.json")["units"]
    legacy_units = read_unit_legacy(UNIT_STORAGE / "UnitManifest.lua")
    legacy_guards = read_guardian_manifest(GUARD_STORAGE / "GuardianManifest.lua")
    if len(unit_manifest) != 55:
        raise RuntimeError(f"expected 55 R15 units, found {len(unit_manifest)}")
    if len(guard_manifest) != 6:
        raise RuntimeError(f"expected 6 R15 guardians, found {len(guard_manifest)}")

    # Copy the generated R15 modules into ServerStorage (old Unit_<oldId> / Guardian_<oldId> files stay).
    unit_ids = set()
    for card, rec in unit_manifest.items():
        mid = rec["modelAssetId"]
        if mid in unit_ids:
            raise RuntimeError(f"duplicate unit model id {mid}")
        unit_ids.add(mid)
        src = UNITS_OUT / f"Unit_{mid}.lua"
        shutil.copyfile(src, UNIT_STORAGE / f"Unit_{mid}.lua")
    guard_ids = set()
    for gid, rec in guard_manifest.items():
        mid = rec["modelAssetId"]
        if mid in guard_ids:
            raise RuntimeError(f"duplicate guardian model id {mid}")
        guard_ids.add(mid)
        src = GUARDS_OUT / f"Guardian_{mid}.lua"
        shutil.copyfile(src, GUARD_STORAGE / f"Guardian_{mid}.lua")

    write_unit_manifest(legacy_units, unit_manifest)
    write_guardian_manifest(legacy_guards, guard_manifest)

    # blender/r15_asset_ids.json: every R15 model id + rig facts + legacy fallback ids.
    r15_ids = {
        "schema": 1,
        "group": GROUP_ID,
        "rigType": "R15",
        "animations": R15_ANIMATIONS,
        "animationSource": "official Roblox R15 animation ids played through the Animator (no custom clips uploaded)",
        "units": {},
        "guardians": {},
    }
    for card in sorted(unit_manifest):
        rec = unit_manifest[card]
        mid = rec["modelAssetId"]
        build = load_json(BLENDER / "units" / card / "build.json")
        old = legacy_units[card]
        r15_ids["units"][card] = {
            "modelAssetId": mid,
            "rigType": "R15",
            "scale": rec["r15"]["scale"],
            "heightStuds": rec["r15"]["heightStuds"],
            "rootHeight": rec["r15"]["rootHeight"],
            "hipHeight": rec["r15"]["hipHeight"],
            "bodyParts": rec["r15"]["bodyParts"],
            "accessories": rec["r15"]["accessories"],
            "triangles": build["triangles"],
            "animations": R15_ANIMATIONS,
            "module": f"ServerStorage/Unit_{mid}.lua",
            "fallback": {
                "modelAssetId": old["modelAssetId"],
                "animations": old["animations"],
                "module": f"ServerStorage/Unit_{old['modelAssetId']}.lua",
            },
        }
    asset_ids = load_json(GUARD_ASSET_IDS)
    for gid in sorted(guard_manifest):
        rec = guard_manifest[gid]
        mid = rec["modelAssetId"]
        build = load_json(BLENDER / "guardians" / "out" / gid / "build.json")
        g_entry = asset_ids["guardians"][gid]
        old = legacy_guards[g_entry["packId"]]
        if "legacy" not in g_entry:
            g_entry["legacy"] = {
                "modelAssetId": g_entry["modelAssetId"],
                "animations": g_entry["animations"],
                "heightStuds": g_entry["heightStuds"],
                "scale": g_entry.get("scale"),
                "module": g_entry["module"],
            }
        g_entry["modelAssetId"] = mid
        g_entry["rigType"] = "R15"
        g_entry["animations"] = dict(R15_ANIMATIONS)
        g_entry["heightStuds"] = round(rec["r15"]["heightStuds"], 2)
        g_entry["scale"] = rec["r15"]["scale"]
        g_entry["rootHeight"] = rec["r15"]["rootHeight"]
        g_entry["hipHeight"] = rec["r15"]["hipHeight"]
        g_entry["parts"] = 16
        g_entry["bones"] = 15
        g_entry["accessories"] = len(rec["r15"]["accessories"])
        g_entry["triangles"] = build["triangles"]
        g_entry["module"] = f"ServerStorage/Guardian_{mid}.lua"
        r15_ids["guardians"][gid] = {
            "name": g_entry["name"],
            "zone": g_entry["zone"],
            "zoneName": g_entry["zoneName"],
            "packId": g_entry["packId"],
            "modelAssetId": mid,
            "rigType": "R15",
            "scale": rec["r15"]["scale"],
            "heightStuds": rec["r15"]["heightStuds"],
            "rootHeight": rec["r15"]["rootHeight"],
            "hipHeight": rec["r15"]["hipHeight"],
            "bodyParts": rec["r15"]["bodyParts"],
            "accessories": rec["r15"]["accessories"],
            "triangles": build["triangles"],
            "animations": R15_ANIMATIONS,
            "module": f"ServerStorage/Guardian_{mid}.lua",
            "fallback": {
                "modelAssetId": old["guardianAssetId"],
                "animations": old["guardianAnimations"],
                "module": f"ServerStorage/Guardian_{old['guardianAssetId']}.lua",
            },
        }
    asset_ids["schema"] = 2
    asset_ids["rigType"] = "R15"
    asset_ids["r15Note"] = (
        "Guardians are standard Roblox R15 rigs (1.4x a unit, 7.64 studs) playing the official R15 clips "
        "idle 507766666 / walk 507777826 / run 507767714. The old custom-rig guardian + clips are kept under 'legacy'."
    )
    GUARD_ASSET_IDS.write_text(json.dumps(asset_ids, indent=2) + "\n", encoding="utf-8")
    R15_ASSET_IDS.write_text(json.dumps(r15_ids, indent=2) + "\n", encoding="utf-8")
    print(f"R15 assemble: {len(unit_manifest)} unit modules + {len(guard_manifest)} guardian modules copied into ServerStorage")
    print(f"wrote {UNIT_STORAGE / 'UnitManifest.lua'}")
    print(f"wrote {GUARD_STORAGE / 'GuardianManifest.lua'}")
    print(f"wrote {R15_ASSET_IDS.relative_to(ROOT)} and updated {GUARD_ASSET_IDS.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
