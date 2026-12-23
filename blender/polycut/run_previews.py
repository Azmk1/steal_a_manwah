#!/usr/bin/env python3
"""Build before/after polycut models for a list of characters and render the preview cards.

  python3 blender/polycut/run_previews.py p4-09 p2-06 ... g1 g2 g3 g4 g5 g6

For each id:
  1. builds the full-detail model (no --polycut) into blender/polycut/out/before/<id>/
  2. builds the seam-locked low-poly model (--polycut --budget 3000) into
     blender/polycut/out/lp/<id>/ (reused if already built)
  3. renders FRONT / 3/4 / SIDE orthographic views from both .blend files with
     refsheets/refsheet_views.py (house style, plain background)
  4. composes blender/polycut/previews/<id>_before_after.png with make_preview_sheet.py
     and appends a row to blender/polycut/previews/index.json
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BLENDER_DIR = HERE.parent
REPO = BLENDER_DIR.parent

VIEWS_DIR = HERE / "previews" / "views"
BEFORE_OUT = HERE / "out" / "before"
AFTER_OUT = HERE / "out" / "lp"
LOGS = HERE / "tmp" / "logs"
PREVIEWS = HERE / "previews"


def run(cmd: list[str], log: Path) -> None:
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open("w", encoding="utf-8") as f:
        proc = subprocess.run(cmd, cwd=str(BLENDER_DIR), stdout=f, stderr=subprocess.STDOUT, text=True)
    if proc.returncode != 0:
        tail = "\n".join(log.read_text(encoding="utf-8", errors="replace").splitlines()[-12:])
        raise RuntimeError(f"command failed ({proc.returncode}): {' '.join(cmd[:8])}\n{tail}\nlog: {log}")


def spec_for(char_id: str) -> tuple[Path, str, float, str]:
    unit = BLENDER_DIR / "specs" / f"{char_id}.json"
    guardian = BLENDER_DIR / "guardians" / "specs" / f"{char_id}.json"
    if unit.exists():
        spec = json.loads(unit.read_text(encoding="utf-8"))
        return unit, "unit", float(spec.get("height", 5.0)), str(spec.get("name", char_id))
    if guardian.exists():
        spec = json.loads(guardian.read_text(encoding="utf-8"))
        return guardian, "guardian", float(spec.get("height", 7.0)), str(spec.get("name", char_id))
    raise SystemExit(f"unknown id {char_id}")


def build_before(spec: Path, kind: str, char_id: str, blender: Path) -> Path:
    out_root = BEFORE_OUT
    blend = out_root / char_id / f"{char_id}.blend"
    if blend.exists():
        return blend
    if kind == "unit":
        run([str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
             "--python", str(BLENDER_DIR / "build_unit.py"), "--",
             "--spec", str(spec), "--out", str(out_root), "--no-render"],
            LOGS / f"before_{char_id}.log")
    else:
        run([str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
             "--python", str(BLENDER_DIR / "guardians" / "build_guardian.py"), "--",
             "--spec", str(spec), "--out", str(out_root), "--previews", str(out_root / "previews"),
             "--no-render"],
            LOGS / f"before_{char_id}.log")
    return blend


def build_after(spec: Path, kind: str, char_id: str, blender: Path, budget: int) -> Path:
    blend = AFTER_OUT / char_id / f"{char_id}.blend"
    if blend.exists():
        return blend
    if kind == "unit":
        run([str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
             "--python", str(BLENDER_DIR / "build_unit.py"), "--",
             "--spec", str(spec), "--out", str(AFTER_OUT), "--no-render", "--polycut",
             "--budget", str(budget)],
            LOGS / f"after_{char_id}.log")
    else:
        run([str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
             "--python", str(BLENDER_DIR / "guardians" / "build_guardian.py"), "--",
             "--spec", str(spec), "--out", str(AFTER_OUT), "--previews", str(AFTER_OUT / "previews"),
             "--no-render", "--polycut", "--budget", str(budget)],
            LOGS / f"after_{char_id}.log")
    return blend


def render_views(blend: Path, out_dir: Path, kind: str, height: float, char_id: str,
                 blender: Path, samples: int, size: str) -> None:
    metrics = out_dir / "metrics.json"
    if metrics.exists() and all((out_dir / f"{char_id}_{v}.png").exists()
                                for v in ("front", "three_quarter", "side")):
        return
    run([str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
         "--python", str(REPO / "refsheets" / "refsheet_views.py"), "--",
         "--blend", str(blend), "--out", str(out_dir), "--kind", kind,
         "--height", str(height), "--samples", str(samples), "--size", size],
        LOGS / f"views_{char_id}_{out_dir.name}.log")


def tris_from_build(build_json: Path) -> tuple[int, int, dict]:
    b = json.loads(build_json.read_text(encoding="utf-8"))
    after = int(b.get("triangles", 0))
    r = b.get("polycut") or {}
    lod_geom = int(r.get("triangles_before", after))
    return after, lod_geom, b


def main() -> None:
    ap = argparse.ArgumentParser(description="Render before/after polycut preview cards")
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--budget", type=int, default=3000)
    ap.add_argument("--samples", type=int, default=8)
    ap.add_argument("--size", default="336x420")
    ap.add_argument("--blender", default=str(BLENDER_DIR / "blender"))
    args = ap.parse_args()
    blender = Path(args.blender)
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(HERE))
    from make_preview_sheet import compose  # noqa: E402

    index_path = PREVIEWS / "index.json"
    index = json.loads(index_path.read_text(encoding="utf-8")) if index_path.exists() else {}

    for char_id in args.ids:
        spec, kind, height, name = spec_for(char_id)
        before_blend = build_before(spec, kind, char_id, blender)
        after_blend = build_after(spec, kind, char_id, blender, args.budget)
        before_build = json.loads((before_blend.parent / "build.json").read_text(encoding="utf-8"))
        before_tris = int(before_build["triangles"])
        after_tris, lod_geom, after_build = tris_from_build(after_blend.parent / "build.json")
        bdir = VIEWS_DIR / f"{char_id}_before"
        adir = VIEWS_DIR / f"{char_id}_after"
        render_views(before_blend, bdir, kind, height, char_id, blender, args.samples, args.size)
        render_views(after_blend, adir, kind, height, char_id, blender, args.samples, args.size)
        out_png = PREVIEWS / f"{char_id}_before_after.png"
        compose(char_id, name, kind, bdir, adir, before_tris, after_tris, out_png)
        r = after_build.get("polycut") or {}
        index[char_id] = {
            "id": char_id, "kind": kind, "name": name,
            "preview": out_png.name,
            "triangles_before": before_tris,
            "triangles_lod_geometry": lod_geom,
            "triangles_after": after_tris,
            "saved": before_tris - after_tris,
            "within_budget": after_tris <= args.budget,
            "seams_preserved": bool(r.get("seams_preserved", False)),
            "materials_same": bool(r.get("materials_same", False)),
            "saved_pct": round(100.0 * (before_tris - after_tris) / max(before_tris, 1), 2),
        }
        index_path.write_text(json.dumps(dict(sorted(index.items())), indent=2) + "\n", encoding="utf-8")
        print(f"OK {char_id:<6} {before_tris:>6} -> {after_tris:>5}  {out_png.name}", flush=True)


if __name__ == "__main__":
    main()
