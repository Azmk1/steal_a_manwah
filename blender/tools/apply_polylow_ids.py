#!/usr/bin/env python3
"""Apply the low-poly R15 model ids from the upload manifests (keeps old ids under `legacy`).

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
  - updates blender/r15_asset_ids.json (modelAssetId, accessories, triangles, module) and keeps the
    previous R15 id used by the live place under `legacy` (existing legacy is preserved; when a card
    had no legacy entry yet, the previous model id becomes the legacy id),
  - updates blender/guardians/asset_ids.json (modelAssetId, module, triangles, accessories) and the
    `legacy.r15` entry (keeps the old custom-rig id in `legacy`),
  - updates blender/GUARDIANS.md ids/triangle counts for the changed guardians.
Run from anywhere:  python3 blender/tools/apply_polylow_ids.py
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
        if "legacy" not in entry or not entry["legacy"]:
            entry["legacy"] = {
                "modelAssetId": old_id,
                "module": entry["module"],
                "animations": dict(entry["animations"]),
            }
        entry["modelAssetId"] = new_id
        entry["accessories"] = list(rec["r15"]["accessories"])
        entry["triangles"] = build["triangles"]
        entry["module"] = f"ServerStorage/Unit_{new_id}.lua"
        entry["animations"] = dict(R15_ANIMATIONS)
        pat = re.compile(r'(\["' + re.escape(card) + r'"\] = \{\s*modelAssetId = ")\d+(")')
        unit_manifest_src, n = pat.subn(lambda m: m.group(1) + new_id + m.group(2), unit_manifest_src)
        if n != 1:
            raise RuntimeError(f"could not update UnitManifest.lua for {card} (matched {n})")
    unit_manifest_path.write_text(unit_manifest_src, encoding="utf-8")

    # ---------- guardians ----------
    guard_manifest_path = GUARD_STORAGE / "GuardianManifest.lua"
    guard_manifest_src = guard_manifest_path.read_text(encoding="utf-8")
    guard_md_edits: dict[str, dict] = {}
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
        old_tris = int(entry.get("triangles", 0))
        if "legacy" not in entry or not entry["legacy"]:
            entry["legacy"] = {
                "modelAssetId": old_id,
                "module": entry["module"],
                "animations": dict(entry["animations"]),
            }
        legacy_id = str(entry["legacy"]["modelAssetId"])
        entry["modelAssetId"] = new_id
        entry["accessories"] = list(rec["r15"]["accessories"])
        entry["triangles"] = build["triangles"]
        entry["module"] = f"ServerStorage/Guardian_{new_id}.lua"
        entry["animations"] = dict(R15_ANIMATIONS)

        g_entry = guard_ids["guardians"][gid]
        g_legacy = g_entry.setdefault("legacy", {})
        g_legacy["r15"] = {
            "modelAssetId": legacy_id,
            "module": f"ServerStorage/Guardian_{legacy_id}.lua",
            "animations": dict(R15_ANIMATIONS),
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
        guard_md_edits[gid] = {
            "old_id": old_id, "new_id": new_id, "old_tris": old_tris,
            "new_tris": build["triangles"], "legacy_id": legacy_id,
        }

        pack = g_entry["packId"]
        pat = re.compile(
            r'(\t' + re.escape(pack) + r' = \{[\s\S]*?guardian = \{\s*modelAssetId = ")\d+(")'
        )
        guard_manifest_src, n = pat.subn(lambda m: m.group(1) + new_id + m.group(2), guard_manifest_src, count=1)
        if n != 1:
            raise RuntimeError(f"could not update GuardianManifest.lua for {gid} (matched {n})")

    guard_manifest_path.write_text(guard_manifest_src, encoding="utf-8")

    r15_ids["animationNotes"] = (
        "Low-poly pass: every unit and guardian was rebuilt with a triangle budget (units <= 6,000, "
        "guardians <= 8,000) and re-uploaded; modelAssetId is the new upload. legacy.modelAssetId is "
        "the previous R15 model still referenced by the live place until a later chat swaps it in; "
        "the old custom rig stays under fallback."
    )
    guard_ids["r15Note"] = (
        "Guardians are standard Roblox R15 rigs (1.4x a unit, 7.64 studs) playing the official R15 clips "
        "idle 507766666 / walk 507777826 / run 507767714. Low-poly rebuilt guardians list the new R15 "
        "modelAssetId and keep the previous R15 id under legacy.r15; the old custom-rig guardian + clips "
        "stay under legacy."
    )
    write_json(R15_IDS, r15_ids)
    write_json(GUARD_IDS, guard_ids)

    # ---------- GUARDIANS.md (ids + triangles for changed guardians) ----------
    md_path = BLENDER / "GUARDIANS.md"
    if guard_md_edits and md_path.exists():
        md = md_path.read_text(encoding="utf-8")
        for gid, ed in guard_md_edits.items():
            marker = f"### {gid} - "
            start = md.find(marker)
            if start < 0:
                raise RuntimeError(f"GUARDIANS.md missing section {marker}")
            nxt = md.find("\n### ", start + len(marker))
            end = nxt if nxt >= 0 else len(md)
            sec = md[start:end]
            sec = sec.replace(f"`{ed['old_id']}`", f"`{ed['new_id']}`")
            sec = sec.replace(f"Guardian_{ed['old_id']}.lua", f"Guardian_{ed['new_id']}.lua")
            sec = sec.replace(f", {ed['old_tris']} triangles,", f", {ed['new_tris']} triangles,")
            if "- **Legacy R15 id**" not in sec:
                legacy_line = (
                    f"- **Legacy R15 id** (previous R15 model, kept for fallback): "
                    f"`{ed['legacy_id']}` (`ServerStorage/Guardian_{ed['legacy_id']}.lua`)\n"
                )
                sec = re.sub(r"(- \*\*Legacy fallback\*\*:[^\n]*\n)", r"\1" + legacy_line, sec, count=1)
            md = md[:start] + sec + md[end:]
        # summary table row
        for gid, ed in guard_md_edits.items():
            row_re = re.compile(r"^\| " + re.escape(gid) + r" \|.*$", re.M)
            def fix_row(m: re.Match) -> str:
                row = m.group(0)
                row = row.replace(f"| {ed['old_tris']} |", f"| {ed['new_tris']} |")
                row = row.replace(f"`{ed['old_id']}`", f"`{ed['new_id']}`")
                return row
            md = row_re.sub(fix_row, md)
        md_path.write_text(md, encoding="utf-8")

    print(f"apply_polylow_ids: {len(changed_units)} units, {len(changed_guards)} guardians updated")
    print("units:", ", ".join(changed_units))
    print("guardians:", ", ".join(changed_guards))


if __name__ == "__main__":
    main()
