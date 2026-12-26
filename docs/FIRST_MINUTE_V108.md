# First Minute Pass — 0.108.0 (Roblox v104)

This is the spec for the 0.108.0 First Minute release. It covers stages 1 and 2 only.
Live build before this release: 0.107.0 (Roblox publish counter 103).

## Decisions (owner, fixed)

- The free stand pack hatches **one guaranteed Common unit at +1/s**. The 9 rolled cards stay as they are.
- The **4 s hatch starts when the player closes the 9-card card panel** (the OK button).
- The guide goes from 4 steps to **3**: take pack, hatch unit, buy Speed. Buried-card carry and place
  are taught by the goal card instead.

## Stage 1 — copy and guide (script sources only)

- Guide steps are 3 and every step names a real action in today's build:
  1. `take` — "Take a free pack from a stand." (the zone stand TakePack prompt)
  2. `hatch` — "Close the pack to hatch your unit." (close the card panel; 4 s hatch; new unit)
  3. `speed` — "Buy Speed for 170 coins: +31 Speed." (first treadmill level: `treadmillCost(0)` = 170
     coins, `treadmillSpeedGain(1)` = +31 Speed; checked by `firsthelp_tests` against `GameLogic`).
- Step 3 shows the real price and gain. The guide advances on the real server actions:
  `takePack` -> `advanceGuide(player, "take")`; the first pack unit hatch ->
  `advanceGuide(player, "hatch")`; a successful treadmill level purchase ->
  `advanceGuide(player, "speed")`.
- One destination phrase everywhere the player is told where to go: **"Safe Zone"**. "home",
  "your plot" and "your own plot" are dropped from player-facing destination copy (shop note, Safe
  Zone note, chase banner, pull toast, place hint, treadmill prompts, pack errors, return line,
  goal card and empty states).
- Goal card: `Hatch your first unit` / "Carry a buried card to the Safe Zone and place it." It now
  teaches buried-card carry and place.
- Step 2 arrow points at the player's own plot pad where the first unit hatches. Step 1 points at
  the nearest zone stand.

## Stage 2 — first free pack hatch (scripts and `GameConfig` only)

- `GameConfig.FirstPackHatch = { Seconds = 4, CardId = "p1-01", Rarity = "Common", Income = 1 }`.
  `p1-01` (The Sound of Your Heart) is Common with income 1, so the unit earns +1/s at rank 1.
- `HatchMath.FirstPackHatchSeconds = 4`. The hatch timer helpers take an optional duration that
  defaults to the 30 s `IncubateSeconds`; the 4 s hatch uses the same helpers (countdown 4..0, rip
  starts 1.6 s before the end, at 2.4 s).
- Server flow:
  - `openPackAtPlot` notes the first pack (`packsOpened == 0` before `grantPack`) and keeps
    `firstPackPending[player]`. `grantPack` is unchanged: the 9 cards and `packsOpened` work as before.
  - The HUD fires the new `PackPanelClosed` RemoteEvent when the card panel OK button closes.
    `GameServer` validates it with `NetGuard` (rate 5 / burst 8, no args) and calls
    `hatchServer.startFirstPackHatch(player, plotIndex)` once for the pending first pack.
  - `HatchServer.startFirstPackHatch` calls the existing `startHatch` on the player's own plot pad
    with `cfg.Seconds` (4) and `firstPack = true`. The existing anchor path gives the HUD the
    existing hatch ring, countdown and burst; `spawnUnit` uses the existing unit spawn path and
    hatch clips (`hatch_pop_v81`, `hatch_land_v81`). No new assets or clips.
  - `spawnUnit` logs `first_hatch`, adds the unit to the save, shows the unit and advances guide
    step 2 (`advanceGuide(player, "hatch")`). The first pack hatch never clears `data.carriedCard`.
  - Later packs and pull card hatches do nothing new: no pending entry, `PackPanelClosed` is
    ignored, and `startHatch` keeps the 30 s default.
- `PackPanelClosed` is created by `GameServer` at start if missing. No place instance or part was
  added or edited: the place file change is script sources only.

## Verification

- `lune run extract_scripts.luau`, then `./verify.sh` must print `OVERALL: PASS (20/20 ...)`.
- Part counts stay **Workspace 1,967 / total 2,860 / proxies 2,884 (peak 2,888)**.
- Tests: `firsthelp_tests` covers the 3 guide steps, real price/gain, Safe Zone copy, 4 s timer
  math, first-pack-only wiring and NetGuard; `tuning_tests` and `fairplayv68_tests` cover 22
  guarded remotes; `version_tests` and `launchv47_tests` pin 0.108.0 (Roblox v104), the changelog
  and the docs.
- Not verified: Studio playtest, rendering, phone input, live DataStore writes. The 4 s hatch
  countdown and the unit landing are checked only by code and headless tests.

## Files

- Apply tool: `devtools/firstminutev108/apply_firstminute_v108.luau` (dry run default, `--apply`,
  idempotent; 12 script sources; rollback is the previous script copies in git).
- Script sources: `GameConfig`, `FirstHelpLogic`, `HatchMath`, `NetGuard`, `FeelLogic`,
  `ReturnLogic`, `GameServer`, `HatchServer`, `TreadmillServer`, `FirstHelpClient`, `HatchClient`,
  `HudClient`.
- Tuning source: `devtools/tuning/GameConfig.luau`.
- Specs/tests: `devtools/tests/firsthelp_tests.luau`, `tuning_tests.luau`,
  `fairplayv68_tests.luau`, `v55_tests.luau`, `version_tests.luau`, `launchv47_tests.luau`,
  `pacingv70_tests.luau`.
- Docs: this file, `CHANGELOG.md`, `WIKI.md`, `LAUNCH_KIT.md`, `LAUNCH_DAY.md`, `LAUNCH_PLAN.md`,
  `UI_TEXT_V80.md`, `STORE_PAGE.md`, `CONTROLS_GUIDE.md`, `FEEL.md`, `PHONE_LAYOUT.md`.
