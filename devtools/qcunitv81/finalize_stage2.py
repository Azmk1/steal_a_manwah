#!/usr/bin/env python3
"""finalize_stage2.py - fold the built stage 2 model facts into qcunit_v81.json and write the
upload list for the publisher. This script never uploads anything; it only reads the built
build.json files under devtools/qcunitv81/models/ and lists the exact commands to run."""
from __future__ import annotations

import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
MODELS = HERE / "models"


def main() -> None:
    data_path = HERE / "qcunit_v81.json"
    data = json.loads(data_path.read_text(encoding="utf-8"))
    uploads = []
    for entry in data["stage2Units"]:
        cid = entry["unit"]
        b = json.loads((MODELS / cid / "build.json").read_text(encoding="utf-8"))
        entry["build"] = {
            "model": f"devtools/qcunitv81/models/{cid}/{cid}.glb",
            "clips": f"devtools/qcunitv81/models/{cid}/{cid}.clips.json",
            "buildJson": f"devtools/qcunitv81/models/{cid}/build.json",
            "refsheet": f"devtools/qcunitv81/models/{cid}/{cid}_refsheet.png",
            "refsheetMarkdown": f"devtools/qcunitv81/models/{cid}/{cid}.md",
            "accessoryCount": len(b["accessories"]),
            "accessoryTriangles": b["accessory_triangles"],
            "bodyTriangles": b["body_triangles"],
            "totalTriangles": b["triangles"],
            "withinBudget": b["within_budget"],
            "accessoryBudget": b["accessory_budget"],
            "accessories": [a["name"] for a in b["accessories"]],
        }
        uploads.append({
            "id": cid,
            "kind": "unit",
            "name": entry["manhwa"],
            "rarity": entry["rarity"],
            "spec": entry["spec"],
            "glb": entry["build"]["model"],
            "clips": entry["build"]["clips"],
            "refsheet": entry["build"]["refsheet"],
            "accessoryCount": entry["build"]["accessoryCount"],
            "accessoryTriangles": entry["build"]["accessoryTriangles"],
            "bodyTriangles": entry["build"]["bodyTriangles"],
            "withinBudget": entry["build"]["withinBudget"],
            "uploaded": False,
            "command": (
                "node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 "
                f"--glb devtools/qcunitv81/models/{cid}/{cid}.glb "
                f"--clips devtools/qcunitv81/models/{cid}/{cid}.clips.json "
                f"--name {cid} --out blender/out/qcunitv81"
            ),
        })
    for entry in data["stage2Guardians"]:
        gid = entry["guardian"]
        b = json.loads((MODELS / gid / "build.json").read_text(encoding="utf-8"))
        entry["build"] = {
            "model": f"devtools/qcunitv81/models/{gid}/{gid}.glb",
            "clips": f"devtools/qcunitv81/models/{gid}/{gid}.clips.json",
            "buildJson": f"devtools/qcunitv81/models/{gid}/build.json",
            "refsheet": f"devtools/qcunitv81/models/{gid}/{gid}_refsheet.png",
            "refsheetMarkdown": f"devtools/qcunitv81/models/{gid}/{gid}.md",
            "accessoryCount": len(b["accessories"]),
            "accessoryTriangles": b["accessory_triangles"],
            "bodyTriangles": b["body_triangles"],
            "totalTriangles": b["triangles"],
            "withinBudget": b["within_budget"],
            "accessoryBudget": b["accessory_budget"],
            "accessories": [a["name"] for a in b["accessories"]],
        }
        uploads.append({
            "id": gid,
            "kind": "guardian",
            "name": entry["name"],
            "rarity": "Guardian",
            "spec": entry["spec"],
            "glb": entry["build"]["model"],
            "clips": entry["build"]["clips"],
            "refsheet": entry["build"]["refsheet"],
            "accessoryCount": entry["build"]["accessoryCount"],
            "accessoryTriangles": entry["build"]["accessoryTriangles"],
            "bodyTriangles": entry["build"]["bodyTriangles"],
            "withinBudget": entry["build"]["withinBudget"],
            "uploaded": False,
            "command": (
                "node tools/unitpipe/import_unit.mjs --r15 --kind guardian "
                f"--scale {entry.get('scale', b.get('scale'))} --groupId 5809182 "
                f"--glb devtools/qcunitv81/models/{gid}/{gid}.glb "
                f"--clips devtools/qcunitv81/models/{gid}/{gid}.clips.json "
                f"--name {gid} --out blender/out/qcunitv81"
            ),
        })
    data["stage2UploadList"] = "devtools/qcunitv81/upload_list_v81.json"
    data_path.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8")
    upload_list = {
        "schema": 1,
        "pass": "QC Unit Look V81",
        "uploaded": False,
        "note": "Model files and commands only. This pass never uploads. The publisher runs the commands, then adds the new model ids to UnitManifest / GuardianManifest as active and keeps the current ids as legacy.",
        "count": len(uploads),
        "items": uploads,
    }
    (HERE / "upload_list_v81.json").write_text(json.dumps(upload_list, indent=1) + "\n", encoding="utf-8")
    for u in uploads:
        print(f"{u['id']:6} {u['kind']:8} acc={u['accessoryCount']:2} acc_tris={u['accessoryTriangles']:4} body={u['bodyTriangles']} budget={u['withinBudget']}")
    print(f"upload list: {len(uploads)} models, uploaded=False")


if __name__ == "__main__":
    main()
