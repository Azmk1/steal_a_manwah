#!/usr/bin/env python3
"""render_v72.py -- 0.72.0 Promo Refresh: HUD look set redrawn with the live 0.71.0 numbers.

Runs the existing render_v63 renderer (same live data from layout/dump_v63.luau,
fonts, fit rules and checks) into promo/hudv2/v72/ instead of promo/hudv2/v63/.
Includes the live max-level Speed ring (ring_max_*, LEVEL 35).

Run from devtools/:
    PATH=<lune dir>:$PATH PYTHONPATH=<pylib> python3 layout/render_v72.py
"""
from __future__ import annotations

import sys

import render_v63 as base

base.OUT_DIR = base.REPO / "promo" / "hudv2" / "v72"
base.REPORT_TITLE = "0.72.0 Promo Refresh - HUD look set of the live 0.71.0 HUD (Roblox v64)"

if __name__ == "__main__":
    sys.exit(base.main())
