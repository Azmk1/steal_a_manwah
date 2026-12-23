#!/usr/bin/env python3
"""Write landmarks/asset_ids.json from the build output (landmarks/out/) and the upload manifest
(landmarks/out/upload/manifest.json).

Run from the repo root after building and uploading: python3 landmarks/assemble.py
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUT = HERE / "out"
UP = OUT / "upload"
ZONES = ["p1", "p2", "p3", "p4", "p5", "p6"]


def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def main():
    manifest = load(UP / "manifest.json")
    units = manifest["units"]
    asset_ids = {
        "schema": 1,
        "group": "5809182",
        "pipeline": "landmarks/build_landmark.py (static props on the propkit pipeline) -> tools/unitpipe/import_unit.mjs --static --groupId 5809182 (Model from GLB)",
        "previewDir": "landmarks/previews/",
        "specDir": "landmarks/specs/",
        "landmarks": {},
    }
    for z in ZONES:
        spec = load(HERE / "specs" / f"{z}.json")
        build = load(OUT / z / "build.json")
        up = units.get(f"landmark_{z}")
        if not up:
            raise SystemExit(f"upload manifest has no landmark_{z}; run bash landmarks/upload_all.sh")
        if not up.get("static"):
            raise SystemExit(f"landmark_{z} was not uploaded with --static")
        model_id = str(up["modelAssetId"])
        mod_src = UP / f"Pack_{model_id}.lua"
        if not mod_src.is_file():
            raise SystemExit(f"missing generated module {mod_src}")
        entry = {
            "zone": spec["zone"],
            "pack": spec["pack"],
            "manhwa": spec.get("manhwa", ""),
            "name": spec.get("name", z),
            "kind": spec.get("kind"),
            "title": spec.get("title", ""),
            "modelAssetId": model_id,
            "static": True,
            "displayName": f"Pack landmark_{z}",
            "parts": build["parts"],
            "partNames": build["part_names"],
            "glowParts": build["glow_parts"],
            "triangles": build["triangles"],
            "sizeStuds": build["size_studs"],
            "footprintStuds": build["footprint_studs"],
            "heightStuds": build["height_studs"],
            "boundsMin": build["bounds_min"],
            "boundsMax": build["bounds_max"],
            "origin": spec.get("origin"),
            "placement": spec.get("placement"),
            "spec": f"landmarks/specs/{z}.json",
            "preview": f"landmarks/previews/{z}.png",
            "source": {"glb": f"landmarks/out/{z}/{z}.glb", "clips": f"landmarks/out/{z}/{z}.clips.json"},
        }
        rest = load(OUT / z / f"{z}.clips.json")["rest"]
        if "Base" not in rest:
            raise SystemExit(f"{z}: main body part Base is missing")
        entry["basePart"] = {"name": "Base", "center": rest["Base"]["position"], "size": rest["Base"]["size"]}
        if z == "p6":
            if "PortalGlow" not in rest or rest["PortalGlow"].get("material") != "Neon":
                raise SystemExit("p6: PortalGlow must exist and be a Neon part")
            entry["portalGlow"] = {
                "part": "PortalGlow", "material": "Neon",
                "center": rest["PortalGlow"]["position"], "size": rest["PortalGlow"]["size"],
                "note": "separate part so the game can animate (brightness/pulse) or hide it",
            }
        asset_ids["landmarks"][z] = entry
    (HERE / "asset_ids.json").write_text(json.dumps(asset_ids, indent=2) + "\n", encoding="utf-8")
    print("ASSEMBLED " + ", ".join(f"{z}={asset_ids['landmarks'][z]['modelAssetId']}" for z in ZONES))


if __name__ == "__main__":
    main()
