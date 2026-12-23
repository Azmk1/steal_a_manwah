"""inspect_place.py: read-only report of Place1.rbxl.

Runs the Lune scanner (place_report.luau) in the project venv's Python and
formats the JSON result. The place file is only read, never written.

Usage:
    .venv/Scripts/python.exe inspect_place.py [path-to.rbxl]
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

DEVTOOLS = Path(__file__).resolve().parent
DEFAULT_PLACE = DEVTOOLS.parent / "Place1.rbxl"


def find_lune() -> str:
    found = shutil.which("lune")
    if found:
        return found
    candidate = Path.home() / ".rokit" / "bin" / ("lune.exe" if sys.platform == "win32" else "lune")
    if candidate.exists():
        return str(candidate)
    raise SystemExit("ERROR: lune was not found on PATH or in ~/.rokit/bin")


def run_scanner(place: Path) -> dict:
    lune = find_lune()
    scanner = DEVTOOLS / "place_report.luau"
    proc = subprocess.run(
        [lune, "run", str(scanner), str(place)],
        cwd=str(DEVTOOLS),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr or proc.stdout)
        raise SystemExit(f"ERROR: place scanner failed with exit code {proc.returncode}")
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        raise SystemExit(f"ERROR: could not parse scanner JSON: {exc}\n{proc.stdout[:1000]}") from exc


def bar(title: str) -> None:
    print()
    print(f"=== {title} ===")


def main() -> int:
    place = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else DEFAULT_PLACE
    if not place.exists():
        print(f"ERROR: place file not found: {place}")
        return 1

    report = run_scanner(place)

    print("PLACE REPORT (read-only)")
    print(f"File    : {place}")
    print(f"Size    : {report['bytes']:,} bytes ({report['bytes'] / (1024 * 1024):.2f} MB)")
    print(f"Objects : {report['totalInstances']:,} instances (all descendants)")

    bar("PARTS")
    print(f"Total base parts: {report['totalParts']:,}")
    for cls, count in sorted(report["partsByClass"].items(), key=lambda kv: (-kv[1], kv[0])):
        print(f"  {cls:<16} {count:>7,}")

    bar("SCRIPTS")
    scripts = report["scripts"]
    print(f"Total scripts: {scripts['total']:,}")
    totals = {"count": 0, "lines": 0, "chars": 0}
    for cls in ("Script", "LocalScript", "ModuleScript"):
        bucket = scripts["byClass"].get(cls)
        if not bucket:
            print(f"  {cls:<13}   0")
            continue
        totals["count"] += bucket["count"]
        totals["lines"] += bucket["lines"]
        totals["chars"] += bucket["chars"]
        print(f"  {cls:<13} {bucket['count']:>5} scripts   {bucket['lines']:>7,} lines   {bucket['chars']:>9,} chars")
    print(f"  {'TOTAL':<13} {totals['count']:>5} scripts   {totals['lines']:>7,} lines   {totals['chars']:>9,} chars")
    print("Largest scripts:")
    for s in scripts["top"]:
        print(f"  {s['class']:<12} {s['lines']:>5} lines  {s['path']}")

    bar("GUI")
    gui = report["gui"]
    print(f"ScreenGuis      : {len(gui['screenGuis'])}")
    print(f"GUI objects     : {gui['objectCount']:,} (Frame, TextLabel, ImageLabel, buttons, boxes, scrolling frames...)")
    for cls, count in sorted(gui["byClass"].items(), key=lambda kv: (-kv[1], kv[0])):
        print(f"  {cls:<16} {count:>5}")
    print("ScreenGui paths:")
    for path in gui["screenGuis"]:
        print(f"  {path}")

    bar("REMOTES")
    print(f"RemoteEvents    : {len(report['remoteEvents'])}")
    print(f"RemoteFunctions : {len(report['remoteFunctions'])}")
    print("RemoteFunctions:")
    for path in report["remoteFunctions"]:
        print(f"  {path}")
    main_remotes = [p for p in report["remoteEvents"] if not p.startswith("ServerStorage.LegacyTemplate")]
    print(f"RemoteEvents outside LegacyTemplate ({len(main_remotes)}):")
    for path in main_remotes:
        print(f"  {path}")

    bar("ZONES")
    zones = report["zones"]
    print(f"Zone gates  : {len(zones['gates'])}")
    for path in zones["gates"]:
        print(f"  {path}")
    print(f"Plots       : {len(zones['plots'])}")
    for path in zones["plots"]:
        print(f"  {path}")
    print(f"Base plots  : {len(zones['basePlots'])}")
    for path in zones["basePlots"]:
        print(f"  {path}")
    print(f"Other models with 'zone' in the name: {len(zones['otherZoneModels'])}")
    for path in zones["otherZoneModels"]:
        print(f"  {path}")

    bar("SUSPICIOUS")
    zero = report["zeroLineScripts"]
    print(f"Scripts with 0 lines (empty or whitespace): {len(zero)}")
    for s in zero:
        print(f"  [{s['class']}] {s['path']} ({s['chars']} chars)")

    dups = report["duplicates"]
    game_dups = [d for d in dups if not d.get("legacy")]
    legacy_dups = [d for d in dups if d.get("legacy")]
    print(f"Duplicate names in the same parent: {len(dups)} groups ({len(game_dups)} outside LegacyTemplate, {len(legacy_dups)} inside LegacyTemplate)")
    for d in game_dups[:20]:
        print(f"  x{d['count']}  '{d['name']}' ({', '.join(d['classes'])}) in {d['parent'] or '<root>'}")
    if len(dups) > 20:
        print(f"  ... and {len(dups) - 20} more groups (mostly LegacyTemplate event models)")

    nan = report["nanParts"]
    print(f"Parts with NaN or infinite size: {len(nan)}")
    for p in nan:
        print(f"  [{p['class']}] {p['path']} size={p['size']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
