#!/usr/bin/env python3
"""Build the stage 2 guardian look models (OBJ meshes) and the upload list.

Model files + upload list only. This script NEVER uploads anything, never calls the Roblox
Open Cloud API and never writes an asset id. The publisher uploads only after the owner
approves the look sheet.

Run from the repo root:
    python3 devtools/qcguardv81/stage2/build_stage2_meshes.py

Reads  : devtools/qcguardv81/stage2/stage2_spec.json
Writes : devtools/qcguardv81/stage2/models/<gid>_Acc_*.obj   (12 OBJ files)
         devtools/qcguardv81/stage2/upload_list.json
Rules  : standard R15 body untouched (192 tris), accessories only, <= 3,000 tris per guardian.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPEC = json.loads((HERE / "stage2_spec.json").read_text(encoding="utf-8"))
MODELS = HERE / "models"
MODELS.mkdir(parents=True, exist_ok=True)


def write_obj(path: Path, name: str, verts: list[tuple[float, float, float]], faces: list[tuple[int, int, int]]) -> None:
    lines = [f"# {name} - guardian QC stage 2 accessory mesh (software generated, original geometry)", f"o {name}"]
    for x, y, z in verts:
        lines.append(f"v {x:.4f} {y:.4f} {z:.4f}")
    for a, b, c in faces:
        lines.append(f"f {a} {b} {c}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def eye_gem(sx: float, sy: float, sz: float):
    """8-sided faceted diamond (bipyramid): 10 vertices, 16 triangles. Centred on the origin."""
    ring = 8
    verts = [(0.0, sy / 2.0, 0.0), (0.0, -sy / 2.0, 0.0)]
    for i in range(ring):
        a = 2.0 * math.pi * i / ring
        verts.append((math.cos(a) * sx / 2.0, 0.0, math.sin(a) * sz / 2.0))
    faces = []
    top = 1
    bottom = 2
    first = 3
    for i in range(ring):
        a = first + i
        b = first + (i + 1) % ring
        faces.append((top, b, a))
        faces.append((bottom, a, b))
    return verts, faces


def ground_ring(outer: float, inner: float, thickness: float, segments: int = 16):
    """Flat warning ring (annulus) in XZ: 2 rings of vertices, 4 triangles per segment = 64."""
    assert segments == 16, "the 64-triangle budget assumes 16 segments"
    ro, ri = outer / 2.0, inner / 2.0
    h = thickness / 2.0
    verts = []
    for i in range(segments):
        a = 2.0 * math.pi * i / segments
        ca, sa = math.cos(a), math.sin(a)
        verts.append((ca * ro, h, sa * ro))   # outer top
        verts.append((ca * ri, h, sa * ri))   # inner top
        verts.append((ca * ro, -h, sa * ro))  # outer bottom
        verts.append((ca * ri, -h, sa * ri))  # inner bottom
    faces = []
    for i in range(segments):
        n = (i + 1) % segments
        ot0, it0, ob0, ib0 = 4 * i + 1, 4 * i + 2, 4 * i + 3, 4 * i + 4
        ot1, it1, ob1, ib1 = 4 * n + 1, 4 * n + 2, 4 * n + 3, 4 * n + 4
        faces.append((ot0, ot1, it0))  # top
        faces.append((it0, ot1, it1))
        faces.append((ob0, ib0, ob1))  # bottom
        faces.append((ib0, ib1, ob1))
    return verts, faces


def main() -> None:
    acc_spec = SPEC["accessories"]
    eye = acc_spec["Acc_Head_Eye"]
    ring = acc_spec["Acc_Ground_Ring"]
    uploads = []
    summary = []
    for g in SPEC["guardians"]:
        gid = g["gid"]
        s = g["scale"] / 2.0
        # --- Acc_Head_Eye ---
        ex, ey, ez = (v * s for v in eye["sizeStudsAtScale2"])
        verts, faces = eye_gem(ex, ey, ez)
        assert len(faces) == eye["triangles"] == 16
        eye_file = MODELS / f"{gid}_Acc_Head_Eye.obj"
        write_obj(eye_file, f"{gid}_Acc_Head_Eye", verts, faces)
        offset = [round(v * s, 3) for v in eye["offsetStudsAtScale2"]]
        uploads.append({
            "guardian": gid,
            "pack": g["pack"],
            "name": "Acc_Head_Eye",
            "host": eye["host"],
            "file": f"devtools/qcguardv81/stage2/models/{eye_file.name}",
            "sizeStuds": [round(ex, 3), round(ey, 3), round(ez, 3)],
            "centerStuds": offset,
            "triangles": len(faces),
            "material": "Neon",
            "color": g["read"]["eye"],
            "displayName": f"Guardian {gid} eye marker v81",
            "assetId": None,
            "uploaded": False,
            "note": "displayName + mesh only; the publisher uploads it to asset group 5809182 later, never this pass.",
        })
        # --- Acc_Ground_Ring ---
        outer = ring["outerDiameterStudsAtScale2"] * s
        inner = ring["innerDiameterStudsAtScale2"] * s
        rverts, rfaces = ground_ring(outer, inner, ring["thicknessStuds"])
        assert len(rfaces) == ring["triangles"] == 64
        ring_file = MODELS / f"{gid}_Acc_Ground_Ring.obj"
        write_obj(ring_file, f"{gid}_Acc_Ground_Ring", rverts, rfaces)
        ring_center = [0.0, round(ring["offsetStudsAtScale2"][1], 3), 0.0]
        uploads.append({
            "guardian": gid,
            "pack": g["pack"],
            "name": "Acc_Ground_Ring",
            "host": ring["host"],
            "file": f"devtools/qcguardv81/stage2/models/{ring_file.name}",
            "sizeStuds": [round(outer, 3), ring["thicknessStuds"], round(outer, 3)],
            "innerDiameterStuds": round(inner, 3),
            "centerStuds": ring_center,
            "triangles": len(rfaces),
            "material": "Neon",
            "color": g["read"]["ringBand"],
            "colorEdge": g["read"]["ringEdge"],
            "displayName": f"Guardian {gid} ground warning ring v81",
            "assetId": None,
            "uploaded": False,
            "note": "one ring mesh reused six times (scale only differs); upload once, never this pass.",
        })
        after_total = g["accessoryTrianglesBefore"] - g["reclaim"]["reclaimed"] + 16 + 64
        assert after_total <= SPEC["rules"]["triangleCap"], (gid, after_total)
        summary.append({
            "gid": gid,
            "accessoryTrianglesBefore": g["accessoryTrianglesBefore"],
            "reclaimed": g["reclaim"]["reclaimed"],
            "reclaimMesh": g["reclaim"]["mesh"],
            "reclaimBefore": g["reclaim"]["before"],
            "reclaimAfter": g["reclaim"]["after"],
            "added": 80,
            "accessoryTrianglesAfter": after_total,
            "headroom": SPEC["rules"]["triangleCap"] - after_total,
            "bodyTriangles": 192,
        })

    upload_list = {
        "pass": SPEC["pass"],
        "status": SPEC["status"],
        "uploaded": False,
        "robuxSpent": 0,
        "group": 5809182,
        "reuse": "Acc_Ground_Ring: one uploaded mesh, cloned for the six guardians with a scale factor.",
        "items": uploads,
        "totals": summary,
        "triangleCap": SPEC["rules"]["triangleCap"],
    }
    (HERE / "upload_list.json").write_text(json.dumps(upload_list, indent=2) + "\n", encoding="utf-8")
    print(f"STAGE2 MESHES OK: {len(uploads)} items, {len(list(MODELS.glob('*.obj')))} OBJ files")
    for row in summary:
        print(
            f"  {row['gid']}: accessories {row['accessoryTrianglesBefore']} - {row['reclaimed']} + 80 = "
            f"{row['accessoryTrianglesAfter']} (headroom {row['headroom']}, body {row['bodyTriangles']})"
        )


if __name__ == "__main__":
    main()
