# Headless dev tools (no Roblox Studio)

Tools and one verify command for the Steal a Manhwa Pack PC place (`Place1.rbxl`).
Everything here works from the command line. Studio is never opened or attached.
`Place1.rbxl` and `.env` are only read, never written.

## One command

From the project root:

```bat
devtools\verify.cmd
```

Or from `devtools\`:

```bat
verify.cmd
```

It runs all gate checks and prints a summary with PASS or FAIL (see
`verify.mjs` for the full list):

1. Fresh export check (`extract_scripts.luau` re-export compared to `extracted/`)
2. `inspect_place.py` (read-only place report) plus `check_r15.mjs` and `check_spec_match.mjs`
3. Every `tests/*_tests.luau` file listed in `verify.mjs` (currently 15 files)
4. `tests/gate_negative_test.mjs`, `selene`, the Luau type check and the StyLua check

PASS means: the place was read, all Lune tests passed, and Selene found 0 errors
and 0 parse errors. Selene warnings are shown as findings; they are in the
place's own scripts, which this folder does not rewrite.

## Installed tools

Installed with Rokkit 1.2.0 (`rokit.toml` in this folder). Rokkit puts shims in
`%USERPROFILE%\.rokit\bin`, which is on PATH.

| Tool | Version | Rokkit source | What it does |
| --- | --- | --- | --- |
| Rokkit | 1.2.0 | (already installed) | Toolchain manager for Roblox CLI tools. |
| Rojo | 7.8.1 | `rojo-rbx/rojo` | Roblox project build/sync tool. Not needed for verify. |
| Lune | 0.11.2 | `lune-org/lune` | Standalone Luau runtime. Reads `.rbxl` files and runs the tests. |
| Selene | 0.33.0 | `Kampfkarren/selene` | Luau linter with the Roblox standard library. |
| StyLua | 2.7.0 | `JohnnyMorganz/StyLua` | Luau formatter. Config is `stylua.toml`. |
| Wally | 0.3.2 | `UpliftGames/wally` | Luau package manager. Not needed for verify. |
| Remodel | 0.11.0 | `rojo-rbx/remodel` | Roblox file Lua-script tool. Installed but cannot open this place (see Notes). |

Check versions:

```bat
rokit list
rojo --version & lune --version & selene --version & stylua --version & wally --version & remodel --version
```

### Python environment

`devtools\.venv` is a Python 3.11 venv. The project's Python script runs from it:

```bat
devtools\.venv\Scripts\python.exe devtools\inspect_place.py
```

Notes:

- Remodel (`rojo-rbx/remodel`) is a Rust CLI that runs Lua 5.3 scripts, not a Python
  module. It is installed as a standalone CLI via Rokkit.
- Remodel 0.11.0 fails on this place with `Decompression failed. Input invalid or too long?`.
  It is the latest release. So the read-only parsing is done by Lune's Roblox
  deserializer instead, and `inspect_place.py` in the venv runs the Lune scanner
  (`place_report.luau`) and formats the JSON report.
- The PyPI package named `remodel` is a different project (web tool) and was not installed.

## Files

| File | Purpose |
| --- | --- |
| `verify.cmd` / `verify.mjs` | One-command check and PASS/FAIL summary. |
| `inspect_place.py` | Read-only place report: parts, scripts, GUI, remotes, zones, suspicious items. |
| `place_report.luau` | Lune scanner used by `inspect_place.py`. Reads the place bytes only. |
| `extract_scripts.luau` | Read-only export of the place scripts (not LegacyTemplate) into `extracted/`. |
| `extracted/` | Exported `.luau` sources: GameLogic, GameConfig, CardData, PackRoller, GuiTheme, HudClient and the rest. |
| `tests/run_tests.luau` | Table-driven Lune tests for the pure logic numbers. |
| `tests/gui_tests.luau` | Lune tests for GuiTheme palette, number formatting, layout and text fit rules. |
| `tests/savedata_tests.luau` | Lune tests for the save schema, clamps, corrupt input, unit cap, retry schedule, budget guard and session lock. |
| `tests/guardian_tests.luau`, `tests/r15_tests.luau` | Lune tests for the guardian/pack manifest, R15 catalog (part list, joint map, heights, clip speed), R15 manifests for 55 units + 6 guardians, the legacy fallback path and place wiring. |
| `propinsert/`, `tests/propinsert_tests.luau` | Prop kit: `PropCatalog.luau`, `PropServer.luau`, `PropClient.luau`, patched `GameServer` / `TreadmillServer` / `TreadmillClient`, `apply_propinsert.luau` (run last) and Lune tests for the manifest, treadmill tiers, board text, fallback and wiring. |
| `r15/R15Catalog.luau`, `r15/apply_r15.luau`, `r15/sources/` | Standard R15 data/helpers, the idempotent apply script (`lune run r15/apply_r15.luau`) and the place script sources with the R15 changes. |
| `savedata/SaveLogic.luau`, `savedata/apply_savedata.luau` | Source of the strict save schema module and the idempotent apply script (`lune run savedata/apply_savedata.luau`). |
| `SAVE_DATA_AUDIT.md` | Audit of every place that reads or writes player data, stored fields and save rules. |
| `gui/GuiTheme.luau`, `gui/HudClient.luau`, `gui/apply_gui.luau` | Source of the GUI polish: theme module, HUD script and the idempotent apply script (`lune run gui/apply_gui.luau`). |
| `selene.toml` | Selene config (`std = "roblox"`). |
| `stylua.toml` | StyLua formatter config. |
| `rokit.toml` | Rokkit tool manifest. |

## Run each tool by hand

Run these from `devtools\`:

```bat
:: Re-export sources from the place (read-only on the place)
lune run extract_scripts.luau

:: Place report
.venv\Scripts\python.exe inspect_place.py

:: Logic tests
lune run tests\run_tests.luau

:: Lint the exported sources
selene extracted

:: Formatting check (does not rewrite files)
stylua --check extracted
```

## What the tests check

The tests load the real exported `GameConfig`, `CardData`, `PackRoller`, and
`GameLogic` modules in a Lune sandbox (`game:GetService` and `require` are stubbed)
and check:

- Income per rarity per second: Common 1, Rare 1.5, Epic 3, Legendary 7, Mythic 15
- Rank multipliers: 1, 1.2, 1.45, 1.75, 2.1
- Zone Speed needs: 0, 100, 200, 300, 400, 500
- Rebirth: needs 1,000 Speed, +25% additive per rebirth (not compounding)
- Upgrades: base costs 100 / 150 / 200 / 400; growth x2 / x2 / x2 / x1.6; caps Treadmill 25, Grip 4, Luck 8, Shelf 25
- Pack counts: p1..p5 have 9 cards, p6 has 10 cards; shape sums and odds sums (100)
- Total 55 cards; pack zones 1..6; a few `GameLogic` checks (`incomePerSecond`, `blockedGate`)

Result at setup time: **60 passed, 0 failed, 60 total**.

## Notes

- Do not run Stylua without `--check` unless you want files rewritten; it would only
  touch `extracted/` copies, never the place.
- Selene warnings (29 at setup time) are real findings in the place's scripts.
  To fix them, change the source project and re-export; do not edit the place here.
