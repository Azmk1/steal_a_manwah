#!/usr/bin/env python3
"""Write zoneprops/asset_ids.json and zoneprops/MODELS.md from the build output
(zoneprops/out/<id>/build.json, zoneprops/sheets/, zoneprops/previews/) and the upload manifest
(zoneprops/out/upload/manifest.json).

Run from the repo root after building, making the sheets and uploading:
    python3 zoneprops/assemble.py
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
UP = OUT / "upload"
SHEETS = HERE / "sheets"
PREVIEWS = HERE / "previews"
SPECS = HERE / "specs"

GROUPS = [
    ("zone_sign", "Zone entry signs (6)"),
    ("street_prop", "Street props (18: bin, bench, planter per zone)"),
    ("market_prop", "Market props (2)"),
    ("base_floor", "Safe zone floor emblem (1)"),
]


def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def main():
    manifest = load(UP / "manifest.json")
    units = manifest["units"]
    spec_paths = sorted(SPECS.glob("*.json"))
    models = {}
    order = []
    for group_key, _ in GROUPS:
        for sp in spec_paths:
            spec = load(sp)
            if spec.get("group") != group_key:
                continue
            mid = spec["id"]
            order.append(mid)
            build_path = OUT / mid / "build.json"
            if not build_path.is_file():
                raise SystemExit(f"missing build output {build_path}; run zoneprops/build_zoneprop.py")
            build = load(build_path)
            checks = build["checks"]
            up = units.get(mid)
            if not up:
                raise SystemExit(f"upload manifest has no {mid}; run bash zoneprops/upload_all.sh")
            if not up.get("static"):
                raise SystemExit(f"{mid} was not uploaded with --static")
            model_id = str(up["modelAssetId"])
            up_json = UP / f"{model_id}.json"
            up_doc = load(up_json) if up_json.is_file() else {}
            mod_state = (up_doc.get("model") or {}).get("moderationState")
            if not (SHEETS / f"{mid}.png").is_file():
                raise SystemExit(f"missing reference sheet zoneprops/sheets/{mid}.png")
            if not (PREVIEWS / f"{mid}.png").is_file():
                raise SystemExit(f"missing preview zoneprops/previews/{mid}.png")
            rest = load(OUT / mid / f"{mid}.clips.json")["rest"]
            if "Base" not in rest:
                raise SystemExit(f"{mid}: main part Base is missing")
            entry = {
                "group": group_key,
                "kind": build["kind"],
                "zone": build.get("zone"),
                "zoneId": build.get("zoneId"),
                "manhwa": build.get("manhwa"),
                "accent": spec.get("accent"),
                "accentName": spec.get("accentName"),
                "name": build["name"],
                "title": build.get("title"),
                "modelAssetId": model_id,
                "displayName": f"Pack {mid}",
                "static": True,
                "moderationState": mod_state,
                "partCount": build["parts"],
                "partNames": build["part_names"],
                "glowParts": build["glow_parts"],
                "triangles": build["triangles"],
                "triBudget": build["tri_budget"],
                "sizeStuds": {"width": build["width_studs"], "height": build["height_studs"], "depth": build["depth_studs"]},
                "boundsMin": build["bounds_min"],
                "boundsMax": build["bounds_max"],
                "origin": spec.get("origin"),
                "placement": spec.get("placement"),
                "spec": f"zoneprops/specs/{mid}.json",
                "sheet": f"zoneprops/sheets/{mid}.png",
                "preview": f"zoneprops/previews/{mid}.png",
                "source": {"glb": f"zoneprops/out/{mid}/{mid}.glb", "clips": f"zoneprops/out/{mid}/{mid}.clips.json"},
            }
            entry["basePart"] = {"name": "Base", "center": rest["Base"]["position"], "size": rest["Base"]["size"]}
            if "Panel" in rest:
                psize = rest["Panel"]["size"]
                want = (spec.get("panel") or {}).get("surfaceSize") or []
                surface = [round(want[0], 2), round(want[1], 2)] if want else [psize[0], psize[1]]
                entry["panel"] = {
                    "part": "Panel",
                    "material": "vertex colour (not Neon)",
                    "center": rest["Panel"]["position"],
                    "size": psize,
                    "frontFace": "Front (-Z)",
                    "surfaceSize": surface,
                    "minSurfaceStuds": [2.0, 1.0],
                    "note": ("blank dark panel, flat, at least 2 x 1 studs; put a SurfaceGui with the plain-text "
                             f"title on the Front face ({surface[0]} x {surface[1]} studs)"),
                }
                if mid == "market_sandwich_board":
                    entry["panel"].update({
                        "frontFace": "Front (-Z, tilted 10 deg back)",
                        "slabThickness": 0.14,
                        "tiltDeg": 10,
                        "note": ("blank dark panel, flat slab 0.14 studs thick tilted 10 deg with the A-frame; "
                                 f"{surface[0]} x {surface[1]} studs surface (AABB {psize[0]:.2f} x {psize[1]:.2f} x "
                                 f"{psize[2]:.2f}); put a SurfaceGui with plain market text on the Front face"),
                    })
            if mid == "safe_zone_emblem":
                entry["shield"] = {
                    "widthStuds": build["width_studs"],
                    "heightStuds": build["height_studs"],
                    "depthStuds": build["depth_studs"],
                    "note": "flat shield plate; top edge points -Z toward the gate, tip points +Z",
                }
            models[mid] = entry
    zones = {}
    for sp in spec_paths:
        spec = load(sp)
        zid = spec.get("zoneId")
        if zid and zid.startswith("p"):
            z = zones.setdefault(zid, {"zone": spec["zone"], "zoneId": zid, "manhwa": spec.get("manhwa"),
                                       "accent": spec.get("accent")})
            if spec.get("accentName"):
                z["accentName"] = spec["accentName"]
    tri_values = [m["triangles"] for m in models.values()]
    street = [m["triangles"] for m in models.values() if m["group"] == "street_prop"]
    doc = {
        "schema": 1,
        "group": "5809182",
        "pipeline": ("zoneprops/make_specs.py -> zoneprops/build_zoneprop.py (propkit pipeline, static GLB) -> "
                     "zoneprops/render_sheet_views.py + zoneprops/make_sheets.py (reference sheet) -> "
                     "tools/unitpipe/import_unit.mjs --static --groupId 5809182 -> zoneprops/assemble.py"),
        "sheetDir": "zoneprops/sheets/",
        "previewDir": "zoneprops/previews/",
        "specDir": "zoneprops/specs/",
        "counts": {
            "models": len(models),
            "sheets": len(list(SHEETS.glob("*.png"))),
            "previews": len(list(PREVIEWS.glob("*.png"))),
            "zoneSigns": sum(1 for m in models.values() if m["group"] == "zone_sign"),
            "streetProps": sum(1 for m in models.values() if m["group"] == "street_prop"),
            "marketProps": sum(1 for m in models.values() if m["group"] == "market_prop"),
            "floorEmblems": sum(1 for m in models.values() if m["group"] == "base_floor"),
        },
        "triangleRange": {"min": min(tri_values), "max": max(tri_values)},
        "streetPropTriangleRange": {"min": min(street), "max": max(street), "limit": 900},
        "signPanel": {"part": "Panel", "surfaceSizeStuds": [3.6, 2.1], "sizeStuds": [3.6, 2.1, 0.14],
                      "frontFace": "Front (-Z)", "note": "same blank Panel on all six zone signs"},
        "sandwichBoardPanel": {"part": "Panel", "surfaceSizeStuds": [2.5, 2.3], "slabThickness": 0.14, "tiltDeg": 10,
                               "frontFace": "Front (-Z, tilted 10 deg back)",
                               "note": "blank front panel of market_sandwich_board; AABB is 2.50 x 2.29 x 0.53 because of the tilt"},
        "namingRules": {
            "zoneSigns": "zone_sign_p1 .. zone_sign_p6 (one per zone, shared frame shape)",
            "streetProps": "bin_pN, bench_pN, planter_pN for N = 1..6",
            "marketProps": "market_crate_stack, market_sandwich_board",
            "floorEmblem": "safe_zone_emblem",
            "mainPart": "Base (sits on the floor at y = 0)",
            "panelPart": "Panel (blank text panel, separate flat part, not Neon)",
            "neonParts": "only parts whose name contains Accent or Glow (thin accent strips), Material = Neon",
        },
        "zones": {k: zones[k] for k in sorted(zones)},
        "byZone": {
            zid: {
                "zone": zones[zid]["zone"], "manhwa": zones[zid]["manhwa"], "accent": zones[zid]["accent"],
                "sign": f"zone_sign_{zid}", "bin": f"bin_{zid}", "bench": f"bench_{zid}", "planter": f"planter_{zid}",
            } for zid in sorted(zones)
        },
        "models": models,
        "ids": {mid: models[mid]["modelAssetId"] for mid in order},
    }
    (HERE / "asset_ids.json").write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")

    # ---- generated id table
    lines = ["# Zone prop asset ids", "",
             "Generated by `zoneprops/assemble.py` from `out/<id>/build.json` and `out/upload/manifest.json`. "
             "Do not edit by hand.", ""]
    for group_key, title in GROUPS:
        lines += [f"## {title}", "",
                  "| Id | Name | Zone | Accent | Model asset id | Parts | Tris | Budget | Size (studs, x/y/z) | Panel (studs) | Sheet | Preview |",
                  "| --- | --- | --- | --- | --- | ---: | ---: | ---: | --- | --- | --- | --- |"]
        for mid in order:
            m = models[mid]
            if m["group"] != group_key:
                continue
            panel = (f"{m['panel']['size'][0]:.2f} x {m['panel']['size'][1]:.2f}" if "panel" in m else "-")
            size = f"{m['sizeStuds']['width']:.2f} x {m['sizeStuds']['height']:.2f} x {m['sizeStuds']['depth']:.2f}"
            lines.append(f"| `{mid}` | {m['name']} | {m['zoneId']} | `{m['accent']}` | `{m['modelAssetId']}` | "
                         f"{m['partCount']} | {m['triangles']} | {m['triBudget']} | {size} | {panel} | "
                         f"`{m['sheet']}` | `{m['preview']}` |")
        lines.append("")
    lines += ["## Safe zone emblem", "",
              f"- `safe_zone_emblem` model asset id `{models['safe_zone_emblem']['modelAssetId']}`: flat shield plate "
              f"{models['safe_zone_emblem']['sizeStuds']['width']:.2f} studs wide, "
              f"{models['safe_zone_emblem']['sizeStuds']['height']:.2f} studs tall, "
              f"{models['safe_zone_emblem']['triangles']} triangles; Neon outline part `EmblemGlow`, gold core `EmblemCore`.", ""]
    (HERE / "MODELS.md").write_text("\n".join(lines), encoding="utf-8")
    print("ASSEMBLED " + json.dumps({"models": len(models), "triRange": [min(tri_values), max(tri_values)],
                                     "streetRange": [min(street), max(street)]}))


if __name__ == "__main__":
    main()
