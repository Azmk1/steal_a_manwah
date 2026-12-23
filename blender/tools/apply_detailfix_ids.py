#!/usr/bin/env python3
"""Apply rebuilt R15 model ids from the detail-fix uploads (keeps old ids under `legacy`).

Reads the upload manifests written by tools/unitpipe/import_unit.mjs:
  blender/out/r15_units/manifest.json
  blender/out/r15_guardians/manifest.json
and the current saved ids:
  blender/r15_asset_ids.json
  blender/guardians/asset_ids.json

For every card whose model id changed it:
  - copies the new importer module into blender/ServerStorage/Unit_<newId>.lua or
    blender/guardians/ServerStorage/Guardian_<newId>.lua (old modules stay for fallback),
  - updates UnitManifest.lua / GuardianManifest.lua to the new model id,
  - updates blender/r15_asset_ids.json (modelAssetId, accessories, triangles, module) and adds
    `legacy: { modelAssetId, module, animations }` with the previous R15 id,
  - updates blender/guardians/asset_ids.json (modelAssetId, module, triangles, accessories) and adds
    `legacy.r15` with the previous R15 id (keeping the old custom-rig id in `legacy`),
  - updates blender/GUARDIANS.md ids/triangle counts for the changed guardians.
Run from anywhere:  python3 blender/tools/apply_detailfix_ids.py
Then refresh docs with: python3 blender/tools/make_units_md.py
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
R15_IDS = BLENDER / "r15_asset_ids.json"
GUARD_IDS = BLENDER / "guardians" / "asset_ids.json"
R15_ANIMATIONS = {"idle": "507766666", "walk": "507777826", "run": "507767714"}


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, data: dict) -> None:
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    new_units = load_json(UNITS_OUT / "manifest.json")["units"]
    new_guards = load_json(GUARDS_OUT / "manifest.json")["units"]
    r15_ids = load_json(R15_IDS)
    guard_ids = load_json(GUARD_IDS)

    changed_units: list[str] = []
    changed_guards: list[str] = []

    # ---------- units ----------
    unit_manifest_path = UNIT_STORAGE / "UnitManifest.lua"
    unit_manifest_src = unit_manifest_path.read_text(encoding="utf-8")
    for card in sorted(new_units):
        rec = new_units[card]
        new_id = str(rec["modelAssetId"])
        entry = r15_ids["units"][card]
        old_id = str(entry["modelAssetId"])
        if new_id == old_id:
            continue
        changed_units.append(card)
        src_module = UNITS_OUT / f"Unit_{new_id}.lua"
        if not src_module.is_file():
            raise RuntimeError(f"missing importer module {src_module}")
        shutil.copyfile(src_module, UNIT_STORAGE / f"Unit_{new_id}.lua")
        build = load_json(BLENDER / "units" / card / "build.json")
        legacy = {
            "modelAssetId": old_id,
            "module": entry["module"],
            "animations": dict(entry["animations"]),
        }
        entry["modelAssetId"] = new_id
        entry["accessories"] = list(rec["r15"]["accessories"])
        entry["triangles"] = build["triangles"]
        entry["module"] = f"ServerStorage/Unit_{new_id}.lua"
        entry["animations"] = dict(R15_ANIMATIONS)
        entry["legacy"] = legacy
        pat = re.compile(r'(\["' + re.escape(card) + r'"\] = \{\s*modelAssetId = ")\d+(")')
        unit_manifest_src, n = pat.subn(lambda m: m.group(1) + new_id + m.group(2), unit_manifest_src)
        if n != 1:
            raise RuntimeError(f"could not update UnitManifest.lua for {card} (matched {n})")
    unit_manifest_path.write_text(unit_manifest_src, encoding="utf-8")

    # ---------- guardians ----------
    guard_manifest_path = GUARD_STORAGE / "GuardianManifest.lua"
    guard_manifest_src = guard_manifest_path.read_text(encoding="utf-8")
    for gid in sorted(new_guards):
        rec = new_guards[gid]
        new_id = str(rec["modelAssetId"])
        entry = r15_ids["guardians"][gid]
        old_id = str(entry["modelAssetId"])
        if new_id == old_id:
            continue
        changed_guards.append(gid)
        src_module = GUARDS_OUT / f"Guardian_{new_id}.lua"
        if not src_module.is_file():
            raise RuntimeError(f"missing importer module {src_module}")
        shutil.copyfile(src_module, GUARD_STORAGE / f"Guardian_{new_id}.lua")
        build = load_json(BLENDER / "guardians" / "out" / gid / "build.json")
        legacy = {
            "modelAssetId": old_id,
            "module": entry["module"],
            "animations": dict(entry["animations"]),
        }
        entry["modelAssetId"] = new_id
        entry["accessories"] = list(rec["r15"]["accessories"])
        entry["triangles"] = build["triangles"]
        entry["module"] = f"ServerStorage/Guardian_{new_id}.lua"
        entry["animations"] = dict(R15_ANIMATIONS)
        entry["legacy"] = legacy

        g_entry = guard_ids["guardians"][gid]
        g_legacy = g_entry.setdefault("legacy", {})
        g_legacy["r15"] = {
            "modelAssetId": old_id,
            "module": g_entry["module"],
            "animations": dict(g_entry["animations"]),
        }
        g_entry["modelAssetId"] = new_id
        g_entry["module"] = f"ServerStorage/Guardian_{new_id}.lua"
        g_entry["triangles"] = build["triangles"]
        g_entry["accessories"] = len(rec["r15"]["accessories"])
        g_entry["rigType"] = "R15"
        g_entry["animations"] = dict(R15_ANIMATIONS)
        g_entry["rootHeight"] = rec["r15"]["rootHeight"]
        g_entry["hipHeight"] = rec["r15"]["hipHeight"]
        g_entry["heightStuds"] = round(rec["r15"]["heightStuds"], 2)
        g_entry["scale"] = rec["r15"]["scale"]

        pack = g_entry["packId"]
        pat = re.compile(
            r'(\t' + re.escape(pack) + r' = \{[\s\S]*?guardian = \{\s*modelAssetId = ")\d+(")'
        )
        guard_manifest_src, n = pat.subn(lambda m: m.group(1) + new_id + m.group(2), guard_manifest_src, count=1)
        if n != 1:
            raise RuntimeError(f"could not update GuardianManifest.lua for {gid} (matched {n})")

    guard_manifest_path.write_text(guard_manifest_src, encoding="utf-8")

    r15_ids["animationNotes"] = (
        "Rebuilt detail-fix models keep the official R15 clips; entries rebuilt in the detail-fix pass list "
        "the previous R15 model id under legacy (the old custom rig stays under fallback)."
    )
    guard_ids["r15Note"] = (
        "Guardians are standard Roblox R15 rigs (1.4x a unit, 7.64 studs) playing the official R15 clips "
        "idle 507766666 / walk 507777826 / run 507767714. The old custom-rig guardian + clips are kept under "
        "legacy (legacy.modelAssetId); detail-fix guardians also list the previous R15 id under legacy.r15."
    )
    write_json(R15_IDS, r15_ids)
    write_json(GUARD_IDS, guard_ids)

    # ---------- GUARDIANS.md (ids + triangles for changed guardians) ----------
    md_path = BLENDER / "GUARDIANS.md"
    if changed_guards and md_path.exists():
        md = md_path.read_text(encoding="utf-8")
        for gid in changed_guards:
            g_entry = guard_ids["guardians"][gid]
            old = r15_ids["guardians"][gid]["legacy"]
            old_id = old["modelAssetId"]
            new_id = g_entry["modelAssetId"]
            md = md.replace(f"`{old_id}`", f"`{new_id}`")
            md = md.replace(f"Guardian_{old_id}.lua", f"Guardian_{new_id}.lua")
            md = md.replace(f"| {gid} |", f"| {gid} |")
        # refresh triangle counts in the summary table + per-guardian Mesh line
        for gid in changed_guards:
            e = guard_ids["guardians"][gid]
            new_tris = e["triangles"]
            old_tris = None
            for old_rec in (load_json(GUARD_IDS).get("guardians") or {}).values():
                pass
            m = re.search(r"\| " + re.escape(gid) + r" \|[^\n]*\| (\d+) \| `" + re.escape(e["modelAssetId"]) + r"`", md)
            if m:
                old_tris = int(m.group(1))
                md = md.replace(m.group(0), m.group(0).replace(f" {old_tris} ", f" {new_tris} "), 1)
            if old_tris is not None:
                md = md.replace(f"{old_tris} triangles", f"{new_tris} triangles")
        md_path.write_text(md, encoding="utf-8")

    print(f"apply_detailfix_ids: {len(changed_units)} units, {len(changed_guards)} guardians updated")
    print("units:", ", ".join(changed_units))
    print("guardians:", ", ".join(changed_guards))


if __name__ == "__main__":
    main()
