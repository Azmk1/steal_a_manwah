#!/usr/bin/env python3
"""build_guitheme_v81.py - assemble the drop-in V81 GuiTheme module.

Takes the current 0.81.0 text theme (devtools/uitxtv81/ReplicatedStorage.GuiTheme.luau), drops its
final `return GuiTheme` line, and appends the V81 panel art block (devtools/uiv81/GuiThemeArt_V81.luau,
which ends with `return GuiTheme`). Writes devtools/uiv81/ReplicatedStorage.GuiTheme.luau.
Design/image only: makes no Roblox instances and touches no part of Place1.rbxl.

Run from repo root:  python3 devtools/uiv81/build_guitheme_v81.py
"""
from __future__ import annotations

from pathlib import Path

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "uitxtv81" / "ReplicatedStorage.GuiTheme.luau"
ART = HERE / "GuiThemeArt_V81.luau"
OUT = HERE / "ReplicatedStorage.GuiTheme.luau"
RETURN = "return GuiTheme\n"


def main() -> int:
    base = BASE.read_text(encoding="utf-8")
    art = ART.read_text(encoding="utf-8")
    if not base.rstrip().endswith("return GuiTheme"):
        raise SystemExit("base GuiTheme does not end with `return GuiTheme`")
    if not art.rstrip().endswith("return GuiTheme"):
        raise SystemExit("art block does not end with `return GuiTheme`")
    if "GuiTheme.Art" in base:
        raise SystemExit("base GuiTheme already has a GuiTheme.Art block")
    head = base
    if not head.endswith(RETURN):
        head = head.rstrip() + "\n"
    head = head[: -len(RETURN)]
    if not head.endswith("\n\n"):
        head += "\n\n"
    OUT.write_text(head + art, encoding="utf-8", newline="\n")
    print("GuiTheme:", OUT, len((head + art).encode("utf-8")), "bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
