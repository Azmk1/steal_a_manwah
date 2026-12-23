#!/usr/bin/env python3
"""One-command reference sheet generator for Steal a Manhwa Pack characters.

  python3 refsheets/make_refsheet.py p1-01             # one unit card
  python3 refsheets/make_refsheet.py g3                # one guardian
  python3 refsheets/make_refsheet.py p1-01 g1 p6-09    # several ids
  python3 refsheets/make_refsheet.py --all --jobs 3    # all 55 units + 6 guardians
  python3 refsheets/make_refsheet.py --mismatches      # rewrite refsheets/MISMATCHES.md
  python3 refsheets/make_refsheet.py --contact         # rewrite refsheets/out/contact_sheet.png
  python3 refsheets/make_refsheet.py --spec path/to/new.json --kind unit   # a brand-new character

Per character:
  1. resolve the spec (blender/specs/<id>.json or blender/guardians/specs/<gid>.json)
  2. build the model headless into the cache when the .blend is missing or stale,
     with the repo's own builders (blender/build_unit.py or build_guardian.py, --no-render)
  3. render front / 3/4 / side / back at one scale with refsheets/refsheet_views.py (Blender)
  4. lay out refsheets/out/<id>_refsheet.png and <id>.md with refsheet_template.py (Pillow)

Requirements: Python 3 with Pillow, and Blender 4.5 LTS (see refsheets/README.md for
the tool lookup order: --blender, $REFSHEET_BLENDER, blender/blender, ../.cache/blender/blender).
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from refsheet_specs import (guardian_sheet_data, load_clips, load_json, load_unit_manifest,  # noqa: E402
                            unit_sheet_data)
from refsheet_template import (SHEET_DATE, SHEET_VERSION, SheetData, ViewArt, render_markdown,  # noqa: E402
                               render_png)

TILE_SIZE = "336x420"
VIEW_ORDER = [("front", "FRONT", "0"), ("three_quarter", "3/4", "35"),
              ("side", "SIDE", "90"), ("back", "BACK", "180")]


@dataclass(frozen=True)
class Job:
    char_id: str
    kind: str          # "unit" | "guardian"
    spec_path: Path


# --------------------------------------------------------------------- tools / paths
def find_blender(explicit: str | None) -> Path:
    candidates: list[Path] = []
    if explicit:
        candidates.append(Path(explicit))
    env = os.environ.get("REFSHEET_BLENDER")
    if env:
        candidates.append(Path(env))
    candidates += [
        REPO / "blender" / "blender",
        REPO.parent / ".cache" / "blender" / "blender",
        Path.home() / ".cache" / "blender" / "blender",
    ]
    for c in candidates:
        c = c.expanduser().resolve()
        if c.exists() and os.access(c, os.X_OK):
            return c
    raise SystemExit("Blender not found. Pass --blender <path> or set REFSHEET_BLENDER. "
                     "The repo's own installer is blender/install_blender.sh (Blender 4.5.18 LTS).")


def default_cache() -> Path:
    env = os.environ.get("REFSHEET_CACHE")
    return Path(env).expanduser().resolve() if env else HERE / ".cache"


def rel(path: Path) -> str:
    try:
        return path.resolve().relative_to(REPO).as_posix()
    except ValueError:
        return path.as_posix()


def resolve_jobs(ids: list[str], spec_arg: str | None, kind_arg: str | None,
                 unit_specs: Path, guardian_specs: Path) -> list[Job]:
    if spec_arg:
        spec_path = Path(spec_arg).expanduser().resolve()
        if not spec_path.exists():
            raise SystemExit(f"spec not found: {spec_path}")
        spec = load_json(spec_path)
        char_id = str(spec.get("id") or "").strip()
        if not char_id:
            raise SystemExit(f"spec has no id: {spec_path}")
        kind = kind_arg or ("guardian" if "colors" in spec and "kind" in spec else "unit")
        return [Job(char_id, kind, spec_path)]
    jobs: list[Job] = []
    for char_id in ids:
        unit_spec = unit_specs / f"{char_id}.json"
        guardian_spec = guardian_specs / f"{char_id}.json"
        if unit_spec.exists():
            jobs.append(Job(char_id, "unit", unit_spec))
        elif guardian_spec.exists():
            jobs.append(Job(char_id, "guardian", guardian_spec))
        else:
            raise SystemExit(f"unknown id '{char_id}': no blender/specs/{char_id}.json "
                             f"and no blender/guardians/specs/{char_id}.json")
    return jobs


def all_jobs(unit_specs: Path, guardian_specs: Path) -> list[Job]:
    jobs = [Job(p.stem, "unit", p) for p in sorted(unit_specs.glob("*.json"))]
    jobs += [Job(p.stem, "guardian", guardian_specs / p.name) for p in sorted(guardian_specs.glob("g*.json"))]
    return jobs


# --------------------------------------------------------------------- build / render
def run_logged(cmd: list[str], log_path: Path, cwd: Path) -> None:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open("w", encoding="utf-8") as log:
        proc = subprocess.run(cmd, cwd=str(cwd), stdout=log, stderr=subprocess.STDOUT, text=True)
    if proc.returncode != 0:
        tail = "\n".join(log_path.read_text(encoding="utf-8", errors="replace").splitlines()[-12:])
        raise RuntimeError(f"command failed ({proc.returncode}): {' '.join(cmd[:6])} ...\n{tail}\nlog: {log_path}")


def ensure_model(job: Job, blender: Path, cache: Path) -> tuple[Path, Path, Path]:
    """Return (model_dir, blend_path, clips_path), building the model into the cache when needed."""
    out_root = cache / "models" / ("units" if job.kind == "unit" else "guardians")
    model_dir = out_root / job.char_id
    blend = model_dir / f"{job.char_id}.blend"
    clips = model_dir / f"{job.char_id}.clips.json"
    build_json = model_dir / "build.json"
    spec_mtime = job.spec_path.stat().st_mtime
    fresh = (blend.exists() and clips.exists() and build_json.exists()
             and build_json.stat().st_mtime >= spec_mtime)
    if fresh:
        return model_dir, blend, clips

    log = cache / "logs" / f"build_{job.char_id}.log"
    if job.kind == "unit":
        cmd = [str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
               "--python", str(REPO / "blender" / "build_unit.py"), "--",
               "--spec", str(job.spec_path), "--out", str(out_root), "--no-render"]
    else:
        cmd = [str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
               "--python", str(REPO / "blender" / "guardians" / "build_guardian.py"), "--",
               "--spec", str(job.spec_path), "--out", str(out_root),
               "--previews", str(out_root / "previews"), "--no-render"]
    run_logged(cmd, log, REPO)
    if not blend.exists() or not clips.exists():
        raise RuntimeError(f"build finished but {blend.name} / {clips.name} is missing (see {log})")
    return model_dir, blend, clips


def ensure_views(job: Job, spec: dict, blender: Path, cache: Path, blend: Path,
                 samples: int, force: bool) -> tuple[Path, dict]:
    view_dir = cache / "views" / job.char_id
    metrics_path = view_dir / "metrics.json"
    view_files = [view_dir / f"{job.char_id}_{name}.png" for name, _, _ in VIEW_ORDER]
    script = HERE / "refsheet_views.py"
    fresh = (not force and metrics_path.exists() and all(p.exists() for p in view_files)
             and metrics_path.stat().st_mtime >= blend.stat().st_mtime
             and metrics_path.stat().st_mtime >= script.stat().st_mtime)
    if not fresh:
        log = cache / "logs" / f"views_{job.char_id}.log"
        cmd = [str(blender), "--background", "--factory-startup", "--python-exit-code", "1",
               "--python", str(script), "--",
               "--blend", str(blend), "--out", str(view_dir), "--kind", job.kind,
               "--height", str(float(spec.get("height", 5.0 if job.kind == "unit" else 7.0))),
               "--samples", str(samples), "--size", TILE_SIZE]
        run_logged(cmd, log, REPO)
    if not metrics_path.exists():
        raise RuntimeError(f"views script wrote no metrics.json (see {cache / 'logs' / ('views_' + job.char_id + '.log')})")
    return view_dir, load_json(metrics_path)


# --------------------------------------------------------------------- one sheet
def process_one(job: Job, blender_path: str | None, cache_path: str | None, out_path: str | None,
                samples: int = 12, force: bool = False) -> dict:
    blender = find_blender(blender_path)
    cache = Path(cache_path).resolve() if cache_path else default_cache()
    out_dir = Path(out_path).resolve() if out_path else HERE / "out"
    out_dir.mkdir(parents=True, exist_ok=True)

    spec = load_json(job.spec_path)
    char_id = job.char_id
    model_dir, blend, clips_path = ensure_model(job, blender, cache)
    view_dir, metrics = ensure_views(job, spec, blender, cache, blend, samples, force)
    clips = load_clips(clips_path)
    source = rel(job.spec_path)

    if job.kind == "unit":
        manifest = load_unit_manifest(REPO / "blender" / "ServerStorage" / "UnitManifest.lua")
        data: SheetData = unit_sheet_data(spec, metrics, clips, manifest.get(char_id, ""), source)
    else:
        asset_ids = load_json(REPO / "blender" / "guardians" / "asset_ids.json")
        asset_row = (asset_ids.get("guardians") or {}).get(char_id)
        data = guardian_sheet_data(spec, metrics, clips, asset_row, source)

    views = [ViewArt(key, label, angle, view_dir / f"{char_id}_{key}.png") for key, label, angle in VIEW_ORDER]
    png_path = out_dir / f"{char_id}_refsheet.png"
    md_path = out_dir / f"{char_id}.md"
    render_png(data, views, png_path)
    md_path.write_text(render_markdown(data), encoding="utf-8")

    entry = {
        "id": char_id,
        "kind": job.kind,
        "name": data.name,
        "accent": data.accent,
        "png": png_path.name,
        "md": md_path.name,
        "png_bytes": png_path.stat().st_size,
        "mismatches": data.mismatches,
        "palette": len(data.palette),
        "views": {v.key: rel(v.path) for v in views},
    }
    return entry


def _worker(payload: tuple[Job, str | None, str | None, str | None, int, bool]) -> dict:
    job, blender, cache, out_dir, samples, force = payload
    return process_one(job, blender, cache, out_dir, samples, force)


# --------------------------------------------------------------------- index / mismatch list / contact sheet
def index_path(cache: Path) -> Path:
    return cache / "index.json"


def update_index(cache: Path, entries: list[dict]) -> dict:
    path = index_path(cache)
    index = load_json(path) if path.exists() else {}
    for e in entries:
        index[e["id"]] = e
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(index, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return index


MISMATCH_GROUPS = [
    ("Hair highlight in spec, never built (messy / spiky hair)", "hair.highlight"),
    ("Lip colour in spec, not used by the calm / tough mouth", "face.lip"),
    ("Title says round glasses, model has square frames", "round glasses"),
    ("Glow buckle requested, skirt removes the belt", "glow.buckle"),
    ("Guardian: design says left-arm band, model bands both arms", "left-arm band"),
    ("Guardian: design says wrist lines, glow plate on right arm only", "right arm only"),
    ("Guardian: spec glow2 (amber) unused; core uses glow instead", "amber diamond core"),
    ("Guardian: spec glow2 colour defined but unused on the mesh", "no face of the built model uses"),
    ("Guardian: triangle count differs from asset_ids.json", "triangles"),
    ("Height differs from the spec", "Spec height is"),
    ("Other spec / builder disagreement", ""),
]


def mismatch_group(text: str) -> str:
    for label, needle in MISMATCH_GROUPS:
        if needle and needle.lower() in text.lower():
            return label
    return MISMATCH_GROUPS[-1][0]


def write_mismatches(cache: Path, out_dir: Path) -> Path:
    idx = load_json(index_path(cache))
    entries = [idx[k] for k in sorted(idx, key=lambda k: (idx[k]["kind"] != "unit", k))]
    units = [e for e in entries if e["kind"] == "unit"]
    guardians = [e for e in entries if e["kind"] == "guardian"]
    flagged = [e for e in entries if e["mismatches"]]
    total_lines = sum(len(e["mismatches"]) for e in entries)

    groups: dict[str, list[str]] = {}
    for e in entries:
        for m in e["mismatches"]:
            groups.setdefault(mismatch_group(m), []).append(e["id"])

    lines: list[str] = []
    lines.append("# Reference sheet mismatches (spec vs built model)")
    lines.append("")
    lines.append(f"Generated {SHEET_DATE} by `refsheets/make_refsheet.py` (refsheets template v{SHEET_VERSION}). "
                 "All 55 units and 6 guardians were rebuilt in the low-poly pass; every sheet was regenerated "
                 "from the current build. Every line below is also printed on the character's sheet "
                 "(`out/<cardId>_refsheet.png`) and in `out/<cardId>.md`. Nothing was silently resolved: fix the "
                 "spec or the builder, then re-run the generator.")
    lines.append("")
    lines.append(f"- Characters reviewed: **{len(entries)}** ({len(units)} units, {len(guardians)} guardians)")
    lines.append(f"- Characters with at least one disagreement: **{len(flagged)}**")
    lines.append(f"- Total disagreement lines: **{total_lines}**")
    lines.append("- Clean characters: " + ", ".join(f"`{e['id']}`" for e in entries if not e["mismatches"]) if any(not e["mismatches"] for e in entries) else "- Clean characters: none")
    lines.append("")
    lines.append("## Groups")
    lines.append("")
    if groups:
        lines.append("| Group | Count | Cards |")
        lines.append("| --- | ---: | --- |")
        for label, ids in sorted(groups.items(), key=lambda kv: (-len(kv[1]), kv[0])):
            lines.append(f"| {label} | {len(ids)} | " + ", ".join(f"`{i}`" for i in ids) + " |")
    else:
        lines.append("No spec vs model disagreements remain: every sheet matches its built model.")
    lines.append("")
    lines.append("## Units (55 cards)")
    lines.append("")
    lines.append("| Card | Manhwa | Disagreement on the sheet |")
    lines.append("| --- | --- | --- |")
    for e in units:
        text = "<br>".join(m.replace("|", "\\|") for m in e["mismatches"]) if e["mismatches"] else "none"
        lines.append(f"| `{e['id']}` | {e['name']} | {text} |")
    lines.append("")
    lines.append("## Guardians (6)")
    lines.append("")
    lines.append("| Id | Guardian | Disagreement on the sheet |")
    lines.append("| --- | --- | --- |")
    for e in guardians:
        text = "<br>".join(m.replace("|", "\\|") for m in e["mismatches"]) if e["mismatches"] else "none"
        lines.append(f"| `{e['id']}` | {e['name']} | {text} |")
    lines.append("")
    lines.append("## Cross-file note (not a single-character model mismatch)")
    lines.append("")
    lines.append("- `blender/UNITS.md` groups the unit packs by card set (p2 = fantasy romance, p3 = action / school, "
                 "p4 = romance / office, p5 = horror / thriller, p6 = action / fantasy, with 9-10 cards each), while "
                 "`blender/GUARDIANS.md` and the guardian specs name zone 2 pack p2 \"Lookism / Bookstore Row\" and "
                 "zone 3 pack p3 \"Wind Breaker / Print House\". So the buried pack p2 / p3 names in GUARDIANS.md do "
                 "not match the manhwa titles of the p2 / p3 unit cards. The sheets print each spec's own plain-text "
                 "title and do not change either file.")
    lines.append("- `Place1.rbxl` was not edited by the refsheet or detail-fix work; the reference sheets describe "
                 "the built models, not the live place. The detail-fix pass rebuilt the changed models, updated the "
                 "specs and builders, and recorded the new asset ids with the old ids under `legacy`.")
    lines.append("")
    path = HERE / "MISMATCHES.md"
    path.write_text("\n".join(lines), encoding="utf-8")
    return path


def write_contact_sheet(cache: Path, out_dir: Path) -> Path:
    from PIL import Image, ImageDraw

    from refsheet_template import BG, CYAN, DIM, MUTED, PANEL, PANEL_EDGE, SOFT, TEXT, font

    idx = load_json(index_path(cache))
    ids = sorted(idx, key=lambda k: (idx[k]["kind"] != "unit", k))
    cols = 5
    thumb_w, thumb_h = 392, 320
    gap = 14
    pad = 24
    header_h = 74
    rows = (len(ids) + cols - 1) // cols
    width = pad * 2 + cols * thumb_w + (cols - 1) * gap
    height = header_h + pad + rows * (thumb_h + 26) + (rows - 1) * gap + pad
    canvas = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 20), "STEAL A MANHWA PACK - CHARACTER REFERENCE SHEETS", font=font("xbold", 26), fill=TEXT)
    draw.text((pad, 52), f"{len(ids)} sheets ({sum(1 for k in ids if idx[k]['kind'] == 'unit')} units + "
                         f"{sum(1 for k in ids if idx[k]['kind'] == 'guardian')} guardians) - generated {SHEET_DATE} "
                         f"by refsheets/make_refsheet.py - full-size sheets in refsheets/out/",
              font=font("regular", 12), fill=MUTED)
    for i, char_id in enumerate(ids):
        e = idx[char_id]
        col, row = i % cols, i // cols
        x = pad + col * (thumb_w + gap)
        y = header_h + pad + row * (thumb_h + 26 + gap)
        png = out_dir / e["png"]
        if png.exists():
            with Image.open(png) as im:
                thumb = im.convert("RGB").resize((thumb_w, thumb_h), Image.LANCZOS)
            canvas.paste(thumb, (x, y))
            draw.rectangle((x, y, x + thumb_w - 1, y + thumb_h - 1), outline=PANEL_EDGE, width=1)
        draw.text((x + 2, y + thumb_h + 5), f"{char_id}", font=font("bold", 13), fill=e.get("accent", CYAN))
        name_font = font("regular", 11)
        name = e["name"]
        while draw.textlength(name, font=name_font) > thumb_w - 60 and len(name) > 4:
            name = name[:-2]
        draw.text((x + 52, y + thumb_h + 6), name, font=name_font, fill=SOFT)
        if e.get("mismatches"):
            draw.text((x + thumb_w - 2, y + thumb_h + 5), f"! {len(e['mismatches'])}",
                      font=font("bold", 11), fill="#FFB648", anchor="ra")
    path = out_dir / "contact_sheet.png"
    canvas.save(path, "PNG", optimize=True)
    return path


# --------------------------------------------------------------------- CLI
def main() -> None:
    ap = argparse.ArgumentParser(description="Generate house-style character reference sheets (PNG + MD)")
    ap.add_argument("ids", nargs="*", help="card ids (p1-01) or guardian ids (g1)")
    ap.add_argument("--all", action="store_true", help="all 55 units + 6 guardians")
    ap.add_argument("--spec", help="path to one spec JSON (new character not in blender/specs yet)")
    ap.add_argument("--kind", choices=["unit", "guardian"], help="kind for --spec")
    ap.add_argument("--out", help="output directory (default refsheets/out)")
    ap.add_argument("--cache", help="cache directory for built models and views (default refsheets/.cache)")
    ap.add_argument("--blender", help="Blender binary (overrides $REFSHEET_BLENDER and defaults)")
    ap.add_argument("--samples", type=int, default=10, help="Cycles samples per view (default 10)")
    ap.add_argument("--jobs", type=int, default=1, help="parallel characters (default 1; 3 is good on 4 cores)")
    ap.add_argument("--force", action="store_true", help="re-render views even when cached views are fresh")
    ap.add_argument("--mismatches", action="store_true", help="only rewrite refsheets/MISMATCHES.md from the cache index")
    ap.add_argument("--contact", action="store_true", help="only rewrite refsheets/out/contact_sheet.png from the cache index")
    args = ap.parse_args()

    unit_specs = REPO / "blender" / "specs"
    guardian_specs = REPO / "blender" / "guardians" / "specs"
    cache = Path(args.cache).expanduser().resolve() if args.cache else default_cache()
    out_dir = Path(args.out).expanduser().resolve() if args.out else HERE / "out"
    out_dir.mkdir(parents=True, exist_ok=True)

    if args.mismatches or args.contact:
        if args.mismatches:
            path = write_mismatches(cache, out_dir)
            print(f"WROTE {rel(path)}")
        if args.contact:
            path = write_contact_sheet(cache, out_dir)
            print(f"WROTE {rel(path)}")
        return

    if args.all:
        jobs = all_jobs(unit_specs, guardian_specs)
    elif args.spec:
        jobs = resolve_jobs([], args.spec, args.kind, unit_specs, guardian_specs)
    elif args.ids:
        jobs = resolve_jobs(args.ids, None, None, unit_specs, guardian_specs)
    else:
        ap.error("give card ids, --all, --spec, --mismatches or --contact")

    if args.jobs > 1 and len(jobs) > 1:
        blender_path = str(find_blender(args.blender))
        payloads = [(j, blender_path, str(cache), str(out_dir), args.samples, args.force) for j in jobs]
        entries: list[dict] = []
        t0 = time.time()
        with ProcessPoolExecutor(max_workers=args.jobs) as pool:
            futures = {pool.submit(_worker, p): p[0].char_id for p in payloads}
            for fut in as_completed(futures):
                cid = futures[fut]
                try:
                    entry = fut.result()
                except Exception as exc:  # noqa: BLE001 - report the failing id and keep the rest running
                    print(f"FAILED {cid}: {exc}", file=sys.stderr)
                    raise SystemExit(1)
                entries.append(entry)
                print(f"OK {cid:<6} mismatches={len(entry['mismatches'])} png={entry['png_bytes'] // 1024} KB "
                      f"({time.time() - t0:.0f}s)", flush=True)
        update_index(cache, entries)
    else:
        entries = []
        t0 = time.time()
        for job in jobs:
            entry = process_one(job, args.blender, str(cache), str(out_dir), args.samples, args.force)
            entries.append(entry)
            print(f"OK {job.char_id:<6} mismatches={len(entry['mismatches'])} png={entry['png_bytes'] // 1024} KB "
                  f"({time.time() - t0:.0f}s)", flush=True)
        update_index(cache, entries)

    idx = load_json(index_path(cache))
    if args.all:
        write_mismatches(cache, out_dir)
        write_contact_sheet(cache, out_dir)
    missing = [p.name for p in sorted(unit_specs.glob("*.json")) + sorted(guardian_specs.glob("g*.json"))
               if p.stem not in idx]
    if missing:
        print(f"NOTE: {len(missing)} characters have no sheet yet: {', '.join(p[:-5] for p in missing)}")
    print(f"DONE {len(entries)} sheet(s) in {time.time() - t0:.0f}s -> {rel(out_dir)}")


if __name__ == "__main__":
    main()
