# Steal a Manhwa Pack — Steal Stages 1 and 2 (0.113.0, Roblox v109)

0.113.0 is the Steal Stages 1 and 2 release and is Roblox v109. It ships stages 1 and 2 only.
Stages 3 and 4 ship together in the next build. Guardian speeds and wake times and the stolen-hatch
reward shape are unchanged in this build.

## Owner decisions (fixed)

- **Reward shape:** a stolen hatch grants the zone's stand-pack cards plus the unit plus 2x hatch
  coins. No separate card panel. (Next build; unchanged here.)
- **Guardian asymmetry:** buried cards wake in 0.5 s and chase at 17.5; stand packs stay at 1.5 s
  and 12. (Next build; unchanged here.)
- **Word choice:** player copy uses **SPRINT**, not the neutral word "run". Sprint already exists
  in the game.
- **Stages 3 and 4** ship together in the next build.

## Stage 1 — Teach it (script sources only)

- **Guide arrow target:** `FirstHelpClient` step 1 now calls `nearestStandPackPosition()` and reads
  `Workspace.MapAdditions.PackPedestals` (the zone stand packs). `nearestBuriedCardPosition` is
  removed. Step 1 asks the player to take a free pack at a stand, so the arrow points at a stand.
  Step 2 still points at the player's own plot pad.
- **Guide-end toast:** `FirstHelpLogic.Texts.GuideDoneToast = "You can steal a buried card too!
  Hold PULL, then SPRINT to the Safe Zone."` `GameServer.advanceGuide` shows it once when the
  guide completes naturally (not on skip).
- **Goal card copy:** `FirstHelpLogic.Texts.GoalHatchDetail = "Steal a buried card, then SPRINT to
  the Safe Zone."` The title stays `Hatch your first unit`.
- **Touch hint and desktop hint:** `HatchClient` shows `Hold Pull to steal a buried card.` on
  touch and `Hold E to steal a buried card.` on desktop (was `steal this pack` / `pull the buried
  card`).
- **SPRINT copy:** guide step 1 is `Take a free pack. SPRINT to Safe Zone!`; take-pack, pull
  completion and first-pack guardian warning notices say `SPRINT to the Safe Zone`.

## Stage 2 — Shorten the loop (script and config only)

- **Pull time:** `HatchMath.PullSeconds` 2.5 -> 2.0. The pull ring fills in 2.0 s; release drain
  stays 0.5/s (2 s full to empty) and range stays 7 studs.
- **Stolen-card hatch time:** `HatchMath.IncubateSeconds` 30 -> 4. `RipStartSeconds` 28.4 -> 2.4
  (rip still starts 1.6 s before the burst) and `WarnSeconds` 5 -> 2 (last 2 s of the 4 s hatch).
  `FirstPackHatch.Seconds` stays 4. `startHatch` still reads an explicit duration, then
  `HatchMath.IncubateSeconds`.
- **Hatch banner:** `FeelLogic.bannerText("hatch_start", data)` reads `data.seconds` and returns
  `Hatching · <N>s` with the real hatch seconds (for example `Hatching · 4s`). `HatchServer`
  sends `seconds = hatchSeconds` in the `hatch_start` feel cue. Without a value the fallback is
  `Hatching`.

## Not changed

- Guardian wake and chase numbers (`GuardianWakeSeconds = 1.5`, `GuardianCardWakeSeconds = 2.2`,
  `GuardianSpeed = 12`, overdrive and catch radius).
- Stolen-hatch reward: one unit, hatch coin bonus and income as before. No card panel.
- Ring Speed gains, training rates 0.8 / 0.10 / 0.06, Crew cap, hatch coin bonuses, gates and the
  rebirth multiplier.
- No map or part edits, no asset or sound uploads, only existing asset ids in use, no paid items,
  experience stays Private.

## Tests

- `devtools/tests/firsthelp_tests.luau`: new `steal 0.113.0` tests cover the guide arrow target
  (`nearestStandPackPosition`, `PackPedestals`, no buried-card target for step 1), the guide-end
  toast wiring, the goal-card and touch-hint copy, pull 2.0 s, stolen-card hatch 4 s and the
  `seconds` field on the hatch-start cue.
- `devtools/tests/feel_tests.luau`: banner text `Hatching · 4s`, real seconds for 30 s, fallback
  `Hatching`, and the `seconds = hatchSeconds` server field.
- `devtools/tests/run_tests.luau`, `launchv47_tests.luau`, `v55_tests.luau`,
  `tuning_tests.luau`, `plotmachinesv51_tests.luau`, `balance_tests.luau`: timings, warning and
  copy updated to the 0.113.0 numbers.
- `devtools/tests/pacing_v70_test.mjs`: live header 0.113.0; the ceiling band moves earlier with
  the 4 s hatch (active 5-10 active hours, patient 8-13 active hours). Early targets still pass.
- `devtools/tests/version_tests.luau`: 0.113.0 (Roblox v109).

## Files

- Apply tool: `devtools/stealv113/apply_steal_v113.luau` (dry run default, `--apply`, idempotent).
- Script sources (8): `ReplicatedStorage.GameConfig`, `ReplicatedStorage.FirstHelpLogic`,
  `ReplicatedStorage.HatchMath`, `ReplicatedStorage.FeelLogic`,
  `StarterPlayer.StarterPlayerScripts.FirstHelpClient`,
  `StarterPlayer.StarterPlayerScripts.HatchClient`, `ServerScriptService.GameServer`,
  `ServerScriptService.HatchServer`.
- Tuning source: `devtools/tuning/GameConfig.luau`; balance table `balance/BalanceConfig.lua`.
- Docs: this file, `CHANGELOG.md`, `WIKI.md`, `CONTROLS_GUIDE.md`, `FEEL.md`, `STORE_PAGE.md`,
  `LAUNCH_PLAN.md`, `LAUNCH_DAY.md`, `LAUNCH_KIT.md`, `balance/BALANCE.md`.

## Verification

- `lune run extract_scripts.luau`, then `./verify.sh` must print `OVERALL: PASS (20/20 ...)`.
- Part counts stay **Workspace 1,967 / total 2,860 / proxies 2,884 (peak 2,888)**.
- Not verified: Studio playtest, rendering, phone input, live DataStore writes. The arrow target,
  touch hint and toast position are checked by code and headless tests only.
