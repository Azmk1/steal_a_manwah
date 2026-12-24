#!/usr/bin/env python3
"""Sync the uploaded guardian silhouette pack (0.41.0 / Roblox v41) into the repo gate inputs.

Run after `bash guardians/upload_guardians.sh` uploaded all six guardians:

  python3 guardians/sync_repo.py

Reads  : guardians/designs.json, guardians/upload/manifest.json, guardians/models/<gid>/build.json,
         guardians/upload/Guardian_<newId>.lua, guardians/upload/<newId>.json,
         blender/guardians/ServerStorage/GuardianManifest.lua (current 0.40.0 mapping),
         blender/guardians/asset_ids.json, blender/r15_asset_ids.json
Writes : guardians/guardian_map.json                         the one mapping file for the apply script
         blender/guardians/ServerStorage/Guardian_<newId>.lua the six new R15 modules
         blender/guardians/ServerStorage/GuardianManifest.lua guardian -> new model + roar/chase/carry
                                                              choice + legacy (0.40.0 R15) + fallback
         blender/guardians/asset_ids.json, blender/r15_asset_ids.json
         blender/guardians/out/gN/gN.{glb,clips.json,blend}   (gitignored build outputs for the gate)
         blender/model_build_facts.json                       refreshed guardians section (via Blender)
"""
import json
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLENDER = ROOT / "blender"
SS = BLENDER / "guardians" / "ServerStorage"
VERSION = "0.41.0"

CLIPS = {"idle": "507766666", "walk": "507777826", "run": "507767714"}
ALLOWED_CLIPS = {"guardian_roar": "90714723852628", "guardian_carry": "126810751240787", "run_fast": "101417677827103"}

BLOCK_RE = re.compile(r"\n\t(p\d) = \{\n([\s\S]*?)\n\t\},(?=\n|\n\})")


def parse_old_manifest(src):
    packs = {}
    for m in BLOCK_RE.finditer(src):
        pack_id, body = m.group(1), m.group(2)
        g = re.search(r"guardian = \{([\s\S]*?)\n\t\t\},\n\t\tpack = \{", body)
        if not g:
            raise SystemExit(f"GuardianManifest.lua: no guardian block for {pack_id}")
        gb = g.group(1)
        zone = int(re.search(r"zone = (\d+)", body).group(1))
        name = re.search(r'\n\t\tname = "([^"]+)"', body).group(1)
        manhwa = re.search(r'\n\t\tmanhwa = "([^"]+)"', body).group(1)
        zone_name = re.search(r'\n\t\tzoneName = "([^"]+)"', body).group(1)
        pk = re.search(r'pack = \{\s*modelAssetId = "(\d+)",\s*name = "([^"]+)",\s*emblem = "([^"]+)",\s*rank = (\d+),', body)
        old_id = re.search(r'modelAssetId = "(\d+)"', gb).group(1)
        old_scale = float(re.search(r"scale = ([\d.]+)", gb).group(1))
        fb = re.search(r'fallback = \{\s*modelAssetId = "(\d+)",\s*animations = \{([\s\S]*?)\},\s*\}', gb)
        lg = re.search(r'legacy = \{\s*modelAssetId = "(\d+)",\s*rigType = "R15",\s*scale = [\d.]+,\s*animations = \{([\s\S]*?)\},\s*\}', gb)
        if not (pk and fb and lg):
            raise SystemExit(f"GuardianManifest.lua: incomplete block for {pack_id}")
        packs[pack_id] = {
            "zone": zone, "name": name, "manhwa": manhwa, "zoneName": zone_name,
            "packModelAssetId": pk.group(1), "packName": pk.group(2), "emblem": pk.group(3), "rank": int(pk.group(4)),
            "oldId": old_id, "oldScale": old_scale,
            "fallbackId": fb.group(1), "fallbackAnims": dict(re.findall(r'(\w+) = "(\d+)"', fb.group(2))),
            "legacyR15Id": lg.group(1),
        }
    if len(packs) != 6:
        raise SystemExit(f"GuardianManifest.lua has {len(packs)} pack blocks, expected 6")
    return packs


def anim_lua(design, slot):
    clip = design["anims"][slot]
    speed = design["anims"][slot + "Speed"]
    return f'\t\t\t{slot} = {{ clip = "{clip}", speed = {speed} }},'


def build_manifest(packs, designs, upload):
    head = '''--!strict
-- GuardianManifest: uploaded asset ids for the six zone guardians and the six buried card packs.
-- Guardian silhouette pack 0.41.0 (Roblox v41): generated from guardians/guardian_map.json by
-- guardians/sync_repo.py. Do not edit by hand.
-- Server-only ModuleScript (ServerStorage). GuardianCatalog maps a zone or pack id to these modules:
--
--   ServerStorage.Guardian_<guardian.modelAssetId>            standard Roblox R15 guardian silhouette pack
--                                                             (per-guardian scale 1.9x..2.1x, Acc_* silhouette parts)
--   ServerStorage.Guardian_<guardian.legacy.modelAssetId>     0.40.0 R15 guardian, used when the new R15 model fails
--   ServerStorage.Guardian_<guardian.fallback.modelAssetId>   old custom guardian rig, last fallback
--   ServerStorage.Pack_<pack.modelAssetId>                    static buried card pack model
--
-- Entries are keyed by pack id (p1..p6). zone is the number 1..6.
-- roar / chase / carry pick the existing clip and playback speed for wake, chase and card-carry return.

local GuardianManifest = {
'''
    blocks = []
    for d in designs:
        pack_id = d["pack"]
        p = packs[pack_id]
        up = upload[d["id"]]
        r15 = up["r15"]
        gate = d["anims"]
        fb_anims = "\n".join(f'\t\t\t\t\t{k} = "{p["fallbackAnims"][k]}",' for k in ("idle", "walk", "run"))
        blocks.append(f'''\t{pack_id} = {{
\t\tzone = {p["zone"]},
\t\tpackId = "{pack_id}",
\t\tname = "{p["name"]}",
\t\tmanhwa = "{p["manhwa"]}",
\t\tzoneName = "{p["zoneName"]}",
\t\tguardian = {{
\t\t\tmodelAssetId = "{up["modelAssetId"]}",
\t\t\trigType = "R15",
\t\t\tscale = {gate_scale(d)},
\t\t\theightStuds = {d["heightStuds"]},
{anim_lua(d, "roar")}
{anim_lua(d, "chase")}
{anim_lua(d, "carry")}
\t\t\tanimations = {{
\t\t\t\tidle = "{CLIPS["idle"]}",
\t\t\t\twalk = "{CLIPS["walk"]}",
\t\t\t\trun = "{CLIPS["run"]}",
\t\t\t}},
\t\t\tfallback = {{
\t\t\t\tmodelAssetId = "{p["fallbackId"]}",
\t\t\t\tanimations = {{
{fb_anims}
\t\t\t\t}},
\t\t\t}},
\t\t\tlegacy = {{
\t\t\t\tmodelAssetId = "{p["oldId"]}",
\t\t\t\trigType = "R15",
\t\t\t\tscale = {fmt_num(p["oldScale"])},
\t\t\t\tanimations = {{ idle = "{CLIPS["idle"]}", walk = "{CLIPS["walk"]}", run = "{CLIPS["run"]}" }},
\t\t\t}},
\t\t}},
\t\tpack = {{
\t\t\tmodelAssetId = "{p["packModelAssetId"]}",
\t\t\tname = "{p["packName"]}",
\t\t\temblem = "{p["emblem"]}",
\t\t\trank = {p["rank"]},
\t\t}},
\t}},''')
    return head + "\n".join(blocks) + "\n}\n\nreturn GuardianManifest\n"


def fmt_num(v):
    s = f"{float(v):.6f}".rstrip("0").rstrip(".")
    return s if s else "0"


def gate_scale(d):
    return fmt_num(d["scale"])


def main():
    designs = json.loads((ROOT / "guardians" / "designs.json").read_text(encoding="utf-8"))["guardians"]
    upload = json.loads((ROOT / "guardians" / "upload" / "manifest.json").read_text(encoding="utf-8"))["units"]
    missing = [d["id"] for d in designs if d["id"] not in upload]
    if missing:
        raise SystemExit(f"upload manifest is missing guardians: {missing}")
    manifest_src = (SS / "GuardianManifest.lua").read_text(encoding="utf-8")
    packs = parse_old_manifest(manifest_src)
    asset_ids = json.loads((BLENDER / "guardians" / "asset_ids.json").read_text(encoding="utf-8"))
    r15_ids = json.loads((BLENDER / "r15_asset_ids.json").read_text(encoding="utf-8"))

    mapping = {}
    for d in designs:
        gid = d["id"]
        pack_id = d["pack"]
        p = packs[pack_id]
        up = upload[gid]
        new_id = up["modelAssetId"]
        already = asset_ids["guardians"][gid]["modelAssetId"] == new_id
        if not already and (new_id == p["oldId"] or new_id == p["legacyR15Id"] or new_id == p["fallbackId"]):
            raise SystemExit(f"{gid}: upload id {new_id} collides with an existing guardian id")
        lua_src = ROOT / "guardians" / "upload" / f"Guardian_{new_id}.lua"
        if not lua_src.exists():
            raise SystemExit(f"{gid}: missing {lua_src}")
        shutil.copyfile(lua_src, SS / f"Guardian_{new_id}.lua")
        build = json.loads((ROOT / "guardians" / "models" / gid / "build.json").read_text(encoding="utf-8"))
        if not build["within_budget"] or build["triangles"] > 6000:
            raise SystemExit(f"{gid}: over triangle budget ({build['triangles']})")
        out_dir = BLENDER / "guardians" / "out" / gid
        out_dir.mkdir(parents=True, exist_ok=True)
        for name in (f"{gid}.glb", f"{gid}.clips.json", f"{gid}.blend"):
            shutil.copyfile(ROOT / "guardians" / "models" / gid / name, out_dir / name)
        up_json = json.loads((ROOT / "guardians" / "upload" / f"{new_id}.json").read_text(encoding="utf-8"))
        moderation = up_json["model"]["moderationState"]
        anim_cfg = {}
        for slot in ("roar", "chase", "carry"):
            clip = d["anims"][slot]
            speed = d["anims"][slot + "Speed"]
            if clip not in ALLOWED_CLIPS:
                raise SystemExit(f"{gid}: {slot} clip {clip} is not an existing animation")
            if not (0.4 <= speed <= 3.5):
                raise SystemExit(f"{gid}: {slot} speed {speed} out of range")
            anim_cfg[slot] = {"clip": clip, "speed": speed, "id": ALLOWED_CLIPS[clip]}
        accessories = sorted(up["r15"]["accessories"])
        triangles = build["triangles"]
        old_full = float(d["heightStuds"])
        # --- asset_ids.json (full guardian history) ---
        rec = dict(asset_ids["guardians"][gid])
        old_r15 = rec["legacy"]["r15"]["modelAssetId"] if already else rec["modelAssetId"]
        old_rec_tris = rec["legacy"]["r15"].get("triangles", rec.get("triangles", 0)) if already else rec.get("triangles", 0)
        # The manifest legacy entry is always the 0.40.0 R15 model, also when this script runs again.
        p["oldId"] = old_r15
        p["oldScale"] = 1.4
        rec.update({
            "name": d["name"], "zone": d["zone"], "zoneName": p["zoneName"], "packId": pack_id, "manhwa": d["manhwa"],
            "kind": d["kind"], "shape": d["shape"], "shapeLabel": d["shapeLabel"], "accent": d["accent"],
            "title": d["shapeLabel"], "heightStuds": d["heightStuds"], "scale": d["scale"],
            "parts": 16, "bones": 15, "triangles": triangles, "modelAssetId": new_id,
            "animations": dict(CLIPS),
            "anim": {k: {"clip": v["clip"], "speed": v["speed"]} for k, v in anim_cfg.items()},
            "module": f"ServerStorage/Guardian_{new_id}.lua",
            "preview": f"promo/guardians_v2/{gid}_390.png",
            "source": {
                "spec": f"blender/guardians/specs/{gid}.json",
                "glb": f"blender/guardians/out/{gid}/{gid}.glb",
                "clips": f"blender/guardians/out/{gid}/{gid}.clips.json",
            },
            "rigType": "R15", "rootHeight": d["rootHeight"], "hipHeight": d["hipHeight"],
            "accessories": len(accessories), "moderationState": moderation,
        })
        rec["legacy"] = {
            **rec.get("legacy", {}),
            "r15": {
                "modelAssetId": old_r15,
                "module": f"ServerStorage/Guardian_{old_r15}.lua",
                "animations": dict(CLIPS),
                "triangles": old_rec_tris,
                "moderationState": rec.get("moderationState", "Approved"),
            },
        }
        asset_ids["guardians"][gid] = rec

        # --- r15_asset_ids.json (gate inputs) ---
        r = dict(r15_ids["guardians"][gid])
        already_r = r["modelAssetId"] == new_id
        old_r15 = r["legacy"]["modelAssetId"] if already_r else r["modelAssetId"]
        old_r15_tris = r["legacy"].get("triangles", r.get("fullDetailTriangles", 0)) if already_r else r.get("fullDetailTriangles", r.get("triangles", 0))
        r.update({
            "name": d["name"], "zone": d["zone"], "zoneName": p["zoneName"], "packId": pack_id,
            "modelAssetId": new_id, "rigType": "R15", "scale": d["scale"], "heightStuds": d["heightStuds"],
            "shape": d["shape"], "accent": d["accent"],
            "rootHeight": d["rootHeight"], "hipHeight": d["hipHeight"], "bodyParts": 16,
            "accessories": accessories, "triangles": triangles,
            "animations": dict(CLIPS),
            "anim": {k: {"clip": v["clip"], "speed": v["speed"]} for k, v in anim_cfg.items()},
            "module": f"ServerStorage/Guardian_{new_id}.lua",
            "fallback": r.get("fallback", {"modelAssetId": p["fallbackId"], "animations": p["fallbackAnims"],
                                            "module": f"ServerStorage/Guardian_{p['fallbackId']}.lua",
                                            "moderationState": "Approved"}),
            "legacy": {
                "modelAssetId": old_r15,
                "module": f"ServerStorage/Guardian_{old_r15}.lua",
                "animations": dict(CLIPS),
                "triangles": old_r15_tris,
                "moderationState": r.get("moderationState", "Approved"),
            },
            "fullDetailTriangles": triangles,
            "moderationState": moderation,
        })
        r15_ids["guardians"][gid] = r

        mapping[gid] = {
            "id": gid, "pack": pack_id, "zone": d["zone"], "name": d["name"], "manhwa": d["manhwa"],
            "zoneName": p["zoneName"], "accent": d["accent"], "shape": d["shape"], "shapeLabel": d["shapeLabel"],
            "scale": d["scale"], "heightStuds": d["heightStuds"], "rootHeight": d["rootHeight"],
            "hipHeight": d["hipHeight"], "feetY": 0.0, "triangles": triangles,
            "accessories": accessories,
            "animations": dict(CLIPS),
            "anim": anim_cfg,
            "modelAssetId": new_id,
            "module": f"ServerStorage/Guardian_{new_id}.lua",
            "moduleSource": f"blender/guardians/ServerStorage/Guardian_{new_id}.lua",
            "legacy": {
                "modelAssetId": old_r15,
                "module": f"ServerStorage/Guardian_{old_r15}.lua",
                "moduleSource": f"blender/guardians/ServerStorage/Guardian_{old_r15}.lua",
            },
            "fallback": {
                "modelAssetId": p["fallbackId"],
                "module": f"ServerStorage/Guardian_{p['fallbackId']}.lua",
            },
            "packAssetId": p["packModelAssetId"],
        }

    # --- write manifest + json files ---
    (SS / "GuardianManifest.lua").write_text(build_manifest(packs, designs, upload), encoding="utf-8")
    (BLENDER / "guardians" / "asset_ids.json").write_text(json.dumps(asset_ids, indent=2) + "\n", encoding="utf-8")
    (BLENDER / "r15_asset_ids.json").write_text(json.dumps(r15_ids, indent=2) + "\n", encoding="utf-8")

    guardian_map = {
        "schema": 1,
        "version": VERSION,
        "robuxVersion": 41,
        "generatedBy": "guardians/sync_repo.py",
        "note": "One mapping file for the guardian silhouette pack. devtools/guardians/apply_guardians_v41.luau reads this file, writes ServerStorage.GuardianManifest + ServerStorage.Guardian_<id>, applies the 0.41.0 GuardianCatalog/GameServer scripts and sets GameConfig.Version. Nothing per guardian is edited by hand.",
        "place": {
            "manifest": "ServerStorage.GuardianManifest",
            "modulePrefix": "ServerStorage.Guardian_",
            "versionModule": "ReplicatedStorage.GameConfig",
            "scripts": {"GuardianCatalog": "ReplicatedStorage.GuardianCatalog", "GameServer": "ServerScriptService.GameServer"},
        },
        "sources": {
            "manifest": "blender/guardians/ServerStorage/GuardianManifest.lua",
            "moduleDir": "blender/guardians/ServerStorage",
            "scripts": {
                "GuardianCatalog": "devtools/guardians41/GuardianCatalog.luau",
                "GameServer": "devtools/guardians41/GameServer.luau",
            },
        },
        "counts": {
            "guardians": len(mapping),
            "minTriangles": min(v["triangles"] for v in mapping.values()),
            "maxTriangles": max(v["triangles"] for v in mapping.values()),
            "minHeightStuds": min(v["heightStuds"] for v in mapping.values()),
            "maxHeightStuds": max(v["heightStuds"] for v in mapping.values()),
            "minScale": min(v["scale"] for v in mapping.values()),
            "maxScale": max(v["scale"] for v in mapping.values()),
        },
        "guardians": mapping,
    }
    (ROOT / "guardians" / "guardian_map.json").write_text(json.dumps(guardian_map, indent=2) + "\n", encoding="utf-8")

    # --- refresh guardian facts (Blender) ---
    res = subprocess.run(
        [str(BLENDER / "blender"), "--background", "--factory-startup", "--python-exit-code", "1",
         "--python", str(ROOT / "guardians" / "collect_guardian_facts.py")],
        cwd=str(ROOT), capture_output=True, text=True,
    )
    if res.returncode != 0 or "GUARDIAN_FACTS_OK" not in res.stdout:
        print(res.stdout[-2000:])
        print(res.stderr[-2000:])
        raise SystemExit("collect_guardian_facts.py failed")
    line = [ln for ln in res.stdout.splitlines() if "GUARDIAN_FACTS_OK" in ln][-1]
    print(line)
    print(f"synced 6 guardians -> guardian_map.json, GuardianManifest.lua, asset_ids.json, r15_asset_ids.json, model_build_facts.json; tris {guardian_map['counts']['minTriangles']}..{guardian_map['counts']['maxTriangles']}")


if __name__ == "__main__":
    main()
