#!/usr/bin/env python3
"""Apply the uploaded 0.78.0 guardian accessory models to repo gate inputs and modules.

Reads guardians/upload_v78/manifest.json + Guardian_<newId>.lua, guardians/out_v78/<gid>/build.json,
and keeps the 0.77.0 active R15 guardian id as legacy and the old custom rig as fallback.
"""
import json
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLENDER = ROOT / "blender"
SS = BLENDER / "guardians" / "ServerStorage"
OUT = BLENDER / "guardians" / "out"
VERSION = "0.78.0"
ROBUX_VERSION = 70
CLIPS = {"idle": "507766666", "walk": "507777826", "run": "507767714"}

upload = json.loads((ROOT / "guardians" / "upload_v78" / "manifest.json").read_text())["units"]
designs = json.loads((ROOT / "guardians" / "designs.json").read_text())["guardians"]
r15_ids = json.loads((BLENDER / "r15_asset_ids.json").read_text())
asset_ids = json.loads((BLENDER / "guardians" / "asset_ids.json").read_text())
gmap = json.loads((ROOT / "guardians" / "guardian_map.json").read_text())
manifest_path = SS / "GuardianManifest.lua"
manifest = manifest_path.read_text()

for d in designs:
    gid = d["id"]
    pack = d["pack"]
    up = upload[gid]
    new_id = up["modelAssetId"]
    r15 = up["r15"]
    build = json.loads((ROOT / "guardians" / "out_v78" / gid / "build.json").read_text())
    old_r15 = r15_ids["guardians"][gid]
    old_active = str(old_r15["modelAssetId"])
    old_total = int(old_r15.get("fullDetailTriangles", old_r15["triangles"]))
    acc_names = r15["accessories"]
    total = int(build["triangles"])
    acc_tris = int(build["accessory_triangles"])
    body_tris = int(build["body_triangles"])

    # Copy generated module and built artifacts into gate locations.
    mod_src = ROOT / "guardians" / "upload_v78" / f"Guardian_{new_id}.lua"
    shutil.copyfile(mod_src, SS / f"Guardian_{new_id}.lua")
    dst = OUT / gid
    dst.mkdir(parents=True, exist_ok=True)
    for suffix in (".glb", ".clips.json", ".blend"):
        shutil.copyfile(ROOT / "guardians" / "out_v78" / gid / f"{gid}{suffix}",
                        dst / f"{gid}{suffix}")

    # r15_asset_ids guardian record
    entry = old_r15
    entry["modelAssetId"] = new_id
    entry["module"] = f"ServerStorage/Guardian_{new_id}.lua"
    entry["accessories"] = acc_names
    entry["triangles"] = total
    entry["accessoryTriangles"] = acc_tris
    entry["bodyTriangles"] = body_tris
    entry["accessoryBudget"] = 3000
    entry["fullDetailTriangles"] = total
    entry["legacy"] = {
        "modelAssetId": old_active,
        "module": f"ServerStorage/Guardian_{old_active}.lua",
        "animations": dict(CLIPS),
        "triangles": old_total,
        "moderationState": "Approved",
    }

    # asset_ids guardian record
    ae = asset_ids["guardians"][gid]
    ae["modelAssetId"] = new_id
    ae["module"] = f"ServerStorage/Guardian_{new_id}.lua"
    ae["triangles"] = total
    ae["accessories"] = len(acc_names)
    ae["moderationState"] = up.get("model", {}).get("moderationState", "Approved")
    ae["source"]["glb"] = f"blender/guardians/out/{gid}/{gid}.glb"
    ae["source"]["clips"] = f"blender/guardians/out/{gid}/{gid}.clips.json"
    ae["preview"] = f"promo/guardsacc_v78/after/{gid}.png"
    ae["accessoryTriangles"] = acc_tris
    ae["bodyTriangles"] = body_tris
    ae["accessoryBudget"] = 3000
    ae["legacy"]["r15"] = {
        "modelAssetId": old_active,
        "module": f"ServerStorage/Guardian_{old_active}.lua",
        "animations": dict(CLIPS),
        "triangles": old_total,
        "moderationState": "Approved",
    }

    # guardian_map entry
    gm = gmap["guardians"][gid]
    gm["modelAssetId"] = new_id
    gm["module"] = f"ServerStorage/Guardian_{new_id}.lua"
    gm["moduleSource"] = f"blender/guardians/ServerStorage/Guardian_{new_id}.lua"
    gm["triangles"] = total
    gm["accessories"] = acc_names
    gm["accessoryTriangles"] = acc_tris
    gm["bodyTriangles"] = body_tris
    gm["accessoryBudget"] = 3000
    gm["legacy"] = {
        "modelAssetId": old_active,
        "module": f"ServerStorage/Guardian_{old_active}.lua",
        "moduleSource": f"blender/guardians/ServerStorage/Guardian_{old_active}.lua",
    }
    # fallback (custom rig) unchanged

    # GuardianManifest.lua: replace active block fields and legacy R15 id/scale inside this pack block
    pat = re.compile(r"(\n\t" + pack + r" = \{\n)([\s\S]*?)(\n\t\},(?=\n\tp\d|\n\}))")
    m = pat.search(manifest)
    if not m:
        raise SystemExit(f"manifest block missing for {pack}")
    body = m.group(2)
    body = re.sub(r"(\t\tguardian = \{\n\t\t\tmodelAssetId = \")\d+(\")",
                  lambda mm: mm.group(1) + new_id + mm.group(2), body, count=1)
    scale_txt = ("%g" % float(d["scale"]))
    body = re.sub(r"(\t\t\tmodelAssetId = \"\d+\",\n\t\t\trigType = \"R15\",\n\t\t\tscale = )[\d.]+(,\n\t\t\theightStuds = )[\d.]+",
                  lambda mm: mm.group(1) + scale_txt + mm.group(2) + str(d["heightStuds"]), body, count=1)
    body = re.sub(r"(legacy = \{\n\t\t\t\tmodelAssetId = \")\d+(\",\n\t\t\t\trigType = \"R15\",\n\t\t\t\tscale = )[\d.]+",
                  lambda mm: mm.group(1) + old_active + mm.group(2) + ("%g" % float(d["scale"])), body, count=1)
    # keep roar/chase/carry and animations as they are (unchanged)
    manifest = manifest[:m.start(2)] + body + manifest[m.end(2):]

manifest = manifest.replace("Guardian silhouette pack 0.41.0 (Roblox v41)", "Guardian accessories pack 0.78.0 (Roblox v70)")
manifest = manifest.replace("standard Roblox R15 guardian silhouette pack\n--                                                             (per-guardian scale 1.9x..2.1x, Acc_* silhouette parts)",
                            "standard Roblox R15 guardian accessories model\n--                                                             (per-guardian scale 1.9x..2.1x, plain 192-tri body + Acc_* accessories)")
manifest = manifest.replace("0.40.0 R15 guardian, used when the new R15 model fails", "0.77.0 R15 guardian, used when the new R15 model fails")
manifest_path.write_text(manifest)

gmap["version"] = VERSION
gmap["robuxVersion"] = ROBUX_VERSION
gmap["generatedBy"] = "guardians/sync_repo_v78.py"
gmap["counts"]["minTriangles"] = min(v["triangles"] for v in gmap["guardians"].values())
gmap["counts"]["maxTriangles"] = max(v["triangles"] for v in gmap["guardians"].values())
(BLENDER / "r15_asset_ids.json").write_text(json.dumps(r15_ids, indent=2) + "\n")
(BLENDER / "guardians" / "asset_ids.json").write_text(json.dumps(asset_ids, indent=2) + "\n")
(ROOT / "guardians" / "guardian_map.json").write_text(json.dumps(gmap, indent=2) + "\n")

# guard fact collector now reads out_v78
p = ROOT / "guardians" / "collect_guardian_facts.py"
s = p.read_text()
s = s.replace('blend = BLENDER / "guardians" / "out" / gid / f"{gid}.blend"',
              'blend = ROOT / "guardians" / "out_v78" / gid / f"{gid}.blend"')
p.write_text(s)
res = subprocess.run([str(BLENDER / "blender"), "--background", "--factory-startup", "--python-exit-code", "1",
                      "--python", str(ROOT / "guardians" / "collect_guardian_facts.py")],
                     cwd=str(ROOT), capture_output=True, text=True)
if res.returncode != 0 or "GUARDIAN_FACTS_OK" not in res.stdout:
    print(res.stdout[-2000:]); print(res.stderr[-2000:]); raise SystemExit("facts failed")
print([l for l in res.stdout.splitlines() if "GUARDIAN_FACTS_OK" in l][-1])
print("SYNC V78 OK")
