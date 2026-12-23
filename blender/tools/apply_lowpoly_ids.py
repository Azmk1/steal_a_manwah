#!/usr/bin/env python3
"""Apply the low-poly R15 model ids (0.34.0 / Roblox v34) and keep the full-detail ids under legacy.

Reads the low-poly upload manifests written by tools/unitpipe/import_unit.mjs:
  blender/out/r15_units_lp/manifest.json
  blender/out/r15_guardians_lp/manifest.json
and the current place manifests exported in devtools/extracted/:
  devtools/extracted/ServerStorage.UnitManifest.luau
  devtools/extracted/ServerStorage.GuardianManifest.luau

For every unit card and guardian:
  - copies the new importer module into blender/ServerStorage/Unit_<newId>.lua or
    blender/guardians/ServerStorage/Guardian_<newId>.lua (old modules stay for fallback),
  - writes blender/ServerStorage/UnitManifest.lua and
    blender/guardians/ServerStorage/GuardianManifest.lua with modelAssetId = new low-poly id,
    legacy = the previous full-detail R15 model id (official R15 clips), and the existing
    old custom-rig fallback unchanged,
  - updates blender/r15_asset_ids.json and blender/guardians/asset_ids.json (new id, triangles,
    accessories, moderationState, legacy full-detail id under legacy / legacy.r15),
  - queries the Open Cloud asset API and records moderationState for every referenced id.

Run from anywhere:  python3 blender/tools/apply_lowpoly_ids.py
"""
from __future__ import annotations

import json
import os
import re
import shutil
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
BLENDER = HERE.parent
ROOT = BLENDER.parent

UNITS_OUT = BLENDER / "out" / "r15_units_lp"
GUARDS_OUT = BLENDER / "out" / "r15_guardians_lp"
LP_BUILD = BLENDER / "polycut" / "out" / "lp"
EXTRACTED = ROOT / "devtools" / "extracted"
UNIT_STORAGE = BLENDER / "ServerStorage"
GUARD_STORAGE = BLENDER / "guardians" / "ServerStorage"
R15_IDS = BLENDER / "r15_asset_ids.json"
GUARD_IDS = BLENDER / "guardians" / "asset_ids.json"
R15_ANIMATIONS = {"idle": "507766666", "walk": "507777826", "run": "507767714"}
API = "https://apis.roblox.com/assets/v1/assets/"


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, data) -> None:
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


_states: dict[str, str] = {}


def asset_state(asset_id: str) -> str:
    asset_id = str(asset_id)
    if asset_id in _states:
        return _states[asset_id]
    key = os.environ.get("ROBLOX_API_KEY")
    if not key:
        raise RuntimeError("ROBLOX_API_KEY is not set; cannot confirm Approved assets")
    req = urllib.request.Request(API + asset_id, headers={"x-api-key": key})
    with urllib.request.urlopen(req, timeout=60) as res:
        body = json.loads(res.read().decode("utf-8"))
    state = (body.get("moderationResult") or {}).get("moderationState")
    if state != "Approved":
        raise RuntimeError(f"asset {asset_id} moderationState is {state!r}, expected Approved")
    if body.get("assetType") not in ("Model", "MeshPart", "Model"):
        raise RuntimeError(f"asset {asset_id} assetType is {body.get('assetType')!r}")
    _states[asset_id] = state
    return state


# ----- Units manifest (from extracted place script, which includes the existing legacy/fallback) -----
def update_unit_manifest(src: str, new_ids: dict[str, str]) -> tuple[str, dict[str, str]]:
    old_ids: dict[str, str] = {}

    def patch(m: re.Match) -> str:
        card = m.group(1)
        body = m.group(2)
        lines = body.split("\n")
        mi = next(i for i, line in enumerate(lines) if 'modelAssetId = "' in line)
        old_id = re.search(r'modelAssetId = "(\d+)"', lines[mi]).group(1)
        old_ids[card] = old_id
        new_id = new_ids[card]
        lines[mi] = re.sub(r'modelAssetId = "\d+"', f'modelAssetId = "{new_id}"', lines[mi], count=1)
        # Drop any previous legacy line; write the full-detail R15 id as the legacy step.
        lines = [line for line in lines if not line.lstrip().startswith("legacy = {")]
        fi = next(i for i, line in enumerate(lines) if line.lstrip().startswith("fallback = {"))
        legacy = (
            f'\t\tlegacy = {{ modelAssetId = "{old_id}", rigType = "R15", '
            f'animations = {{ idle = "{R15_ANIMATIONS["idle"]}", walk = "{R15_ANIMATIONS["walk"]}", run = "{R15_ANIMATIONS["run"]}" }} }},'
        )
        lines.insert(fi + 1, legacy)
        return f'["{card}"] = {{\n' + "\n".join(lines) + "\n\t},"

    out = re.sub(r'\["(p\d-\d+)"\] = \{\n([\s\S]*?)\n\t\},', patch, src)
    if len(old_ids) != 55:
        raise RuntimeError(f"expected 55 unit entries in the extracted manifest, found {len(old_ids)}")
    return out, old_ids


# ----- Guardian manifest (from extracted place script) -----
def update_guardian_manifest(src: str, new_ids: dict[str, str]) -> tuple[str, dict[str, str]]:
    old_ids: dict[str, str] = {}

    def patch_pack(m: re.Match) -> str:
        head, body, tail = m.group(1), m.group(3), m.group(4)
        gmatch = re.search(r"(\t\tguardian = \{\n)([\s\S]*?)(\n\t\t\},\n\t\tpack = \{)", body)
        if not gmatch:
            raise RuntimeError("guardian block not found in " + head.strip())
        pack_id = re.search(r"\t(p\d) = \{", head).group(1)
        gtext = gmatch.group(2)
        old_id = re.search(r'modelAssetId = "(\d+)"', gtext).group(1)
        old_ids[pack_id] = old_id
        new_id = new_ids[pack_id]
        gtext = re.sub(r'modelAssetId = "\d+"', f'modelAssetId = "{new_id}"', gtext, count=1)
        # Remove any previous legacy block (the old custom rig stays under fallback).
        gtext = re.sub(r"\n\t\t\tlegacy = \{[\s\S]*?\n\t\t\t\},", "", gtext)
        legacy = (
            "\n\t\t\tlegacy = {\n"
            f'\t\t\t\tmodelAssetId = "{old_id}",\n'
            '\t\t\t\trigType = "R15",\n'
            "\t\t\t\tscale = 1.4,\n"
            f'\t\t\t\tanimations = {{ idle = "{R15_ANIMATIONS["idle"]}", walk = "{R15_ANIMATIONS["walk"]}", run = "{R15_ANIMATIONS["run"]}" }},\n'
            "\t\t\t},"
        )
        fb = re.search(r"\t\t\tfallback = \{[\s\S]*?\n\t\t\t\},", gtext)
        if not fb:
            raise RuntimeError("fallback block not found in " + pack_id)
        gtext = gtext[: fb.end()] + legacy + gtext[fb.end():]
        body = body[: gmatch.start()] + gmatch.group(1) + gtext + gmatch.group(3) + body[gmatch.end():]
        return head + body + tail

    out = re.sub(r"(\n\t(p\d) = \{\n)([\s\S]*?)(\n\t\},(?=\n))", patch_pack, src)
    if len(old_ids) != 6:
        raise RuntimeError(f"expected 6 guardian entries in the extracted manifest, found {len(old_ids)}")
    return out, old_ids


def main() -> None:
    new_units = load_json(UNITS_OUT / "manifest.json")["units"]
    new_guards = load_json(GUARDS_OUT / "manifest.json")["units"]
    r15_ids = load_json(R15_IDS)
    guard_ids = load_json(GUARD_IDS)
    if len(new_units) != 55 or len(new_guards) != 6:
        raise RuntimeError(f"expected 55 units + 6 guardians, found {len(new_units)} + {len(new_guards)}")

    # ---------- modules + manifests ----------
    unit_src = (EXTRACTED / "ServerStorage.UnitManifest.luau").read_text(encoding="utf-8")
    unit_new_ids = {card: str(rec["modelAssetId"]) for card, rec in new_units.items()}
    unit_src, unit_old_ids = update_unit_manifest(unit_src, unit_new_ids)
    for card, new_id in unit_new_ids.items():
        src_module = UNITS_OUT / f"Unit_{new_id}.lua"
        if not src_module.is_file():
            raise RuntimeError(f"missing importer module {src_module}")
        shutil.copyfile(src_module, UNIT_STORAGE / f"Unit_{new_id}.lua")
    (UNIT_STORAGE / "UnitManifest.lua").write_text(unit_src, encoding="utf-8")

    guard_src = (EXTRACTED / "ServerStorage.GuardianManifest.luau").read_text(encoding="utf-8")
    guard_new_ids = {gid: str(rec["modelAssetId"]) for gid, rec in new_guards.items()}
    pack_new_ids = {"p" + gid[1:]: v for gid, v in guard_new_ids.items()}
    guard_src, guard_old_ids = update_guardian_manifest(guard_src, pack_new_ids)
    for gid, new_id in guard_new_ids.items():
        src_module = GUARDS_OUT / f"Guardian_{new_id}.lua"
        if not src_module.is_file():
            raise RuntimeError(f"missing importer module {src_module}")
        shutil.copyfile(src_module, GUARD_STORAGE / f"Guardian_{new_id}.lua")
    (GUARD_STORAGE / "GuardianManifest.lua").write_text(guard_src, encoding="utf-8")

    # ---------- r15_asset_ids.json (units + guardians) ----------
    changed_units = []
    for card in sorted(new_units):
        new_id = unit_new_ids[card]
        rec = r15_ids["units"][card]
        old_id = str(rec["modelAssetId"])
        if old_id != unit_old_ids[card]:
            raise RuntimeError(f"{card}: r15_asset_ids.json id {old_id} != place id {unit_old_ids[card]}")
        build = load_json(LP_BUILD / card / "build.json")
        pc = build["polycut"]
        for flag in ("seams_preserved", "within_budget", "materials_same", "colors_preserved"):
            if pc.get(flag) is not True:
                raise RuntimeError(f"{card}: polycut {flag} is {pc.get(flag)!r}")
        rec["legacy"] = {
            "modelAssetId": old_id,
            "module": rec["module"],
            "animations": dict(rec.get("animations") or R15_ANIMATIONS),
            "triangles": rec.get("triangles"),
            "moderationState": asset_state(old_id),
        }
        rec["modelAssetId"] = new_id
        rec["rigType"] = "R15"
        rec["module"] = f"ServerStorage/Unit_{new_id}.lua"
        rec["triangles"] = pc["triangles_after"]
        rec["fullDetailTriangles"] = build.get("triangles")
        rec["accessories"] = list(new_units[card]["r15"]["accessories"])
        rec["animations"] = dict(R15_ANIMATIONS)
        rec["moderationState"] = asset_state(new_id)
        rec["fallback"]["moderationState"] = asset_state(rec["fallback"]["modelAssetId"])
        changed_units.append(card)

    changed_guards = []
    for gid in sorted(new_guards):
        new_id = guard_new_ids[gid]
        pack_id = "p" + gid[1:]
        rec = r15_ids["guardians"][gid]
        old_id = str(rec["modelAssetId"])
        if old_id != guard_old_ids[pack_id]:
            raise RuntimeError(f"{gid}: r15_asset_ids.json id {old_id} != place id {guard_old_ids[pack_id]}")
        build = load_json(LP_BUILD / gid / "build.json")
        pc = build["polycut"]
        for flag in ("seams_preserved", "within_budget", "materials_same", "colors_preserved"):
            if pc.get(flag) is not True:
                raise RuntimeError(f"{gid}: polycut {flag} is {pc.get(flag)!r}")
        rec["legacy"] = {
            "modelAssetId": old_id,
            "module": rec["module"],
            "animations": dict(rec.get("animations") or R15_ANIMATIONS),
            "triangles": rec.get("triangles"),
            "moderationState": asset_state(old_id),
        }
        rec["modelAssetId"] = new_id
        rec["rigType"] = "R15"
        rec["module"] = f"ServerStorage/Guardian_{new_id}.lua"
        rec["triangles"] = pc["triangles_after"]
        rec["fullDetailTriangles"] = build.get("triangles")
        rec["accessories"] = list(new_guards[gid]["r15"]["accessories"])
        rec["animations"] = dict(R15_ANIMATIONS)
        rec["moderationState"] = asset_state(new_id)
        rec["fallback"]["moderationState"] = asset_state(rec["fallback"]["modelAssetId"])

        g = guard_ids["guardians"][gid]
        if str(g["modelAssetId"]) != old_id:
            raise RuntimeError(f"{gid}: asset_ids.json id {g['modelAssetId']} != place id {old_id}")
        g_legacy = g.setdefault("legacy", {})
        g_legacy["r15"] = {
            "modelAssetId": old_id,
            "module": g["module"],
            "animations": dict(g.get("animations") or R15_ANIMATIONS),
            "triangles": g.get("triangles"),
            "moderationState": asset_state(old_id),
        }
        g["modelAssetId"] = new_id
        g["rigType"] = "R15"
        g["module"] = f"ServerStorage/Guardian_{new_id}.lua"
        g["triangles"] = pc["triangles_after"]
        g["accessories"] = len(new_guards[gid]["r15"]["accessories"])
        g["animations"] = dict(R15_ANIMATIONS)
        g["moderationState"] = asset_state(new_id)
        g_legacy["moderationState"] = asset_state(g_legacy.get("modelAssetId"))
        changed_guards.append(gid)

    r15_ids["animationNotes"] = (
        "Low-poly models (0.34.0, Roblox v34) keep the official R15 clips; entries rebuilt in the "
        "low-poly pass list the previous full-detail R15 model id under legacy (the old custom rig stays under fallback)."
    )
    guard_ids["r15Note"] = (
        "Guardians are standard Roblox R15 rigs (1.4x a unit, 7.64 studs) playing the official R15 clips "
        "idle 507766666 / walk 507777826 / run 507767714. The old custom-rig guardian + clips are kept under "
        "legacy (legacy.modelAssetId); low-poly guardians also list the previous full-detail R15 id under legacy.r15."
    )
    write_json(R15_IDS, r15_ids)
    write_json(GUARD_IDS, guard_ids)

    print(f"apply_lowpoly_ids: {len(changed_units)} units, {len(changed_guards)} guardians updated")
    print("unit legacy ids:", ", ".join(f"{c}={unit_old_ids[c]}" for c in sorted(unit_old_ids)))
    print("guardian legacy ids:", ", ".join(f"{p}={guard_old_ids[p]}" for p in sorted(guard_old_ids)))
    print(f"approved asset ids checked: {len(_states)}")


if __name__ == "__main__":
    main()
