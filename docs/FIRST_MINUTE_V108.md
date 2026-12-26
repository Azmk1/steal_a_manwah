# First Minute Pass — 0.109.0 (Roblox v105)

This is the spec for the 0.108.0 and 0.109.0 First Minute releases. It covers stages 1 to 5.
0.108.0 (Roblox v104) shipped stages 1 and 2; 0.109.0 (Roblox v105) ships stages 3, 4 and 5.
Live build before the 0.109.0 release: 0.108.0 (Roblox publish counter 104).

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

## Stage 3 — first-hatch landing payoff (0.109.0, script sources only, existing assets only)

- The hatch land ring `hatch_land_ring_v81` no longer fires in `HatchClient` at the burst frame
  (about 0.7 s before the unit lands). `HatchClient` keeps the hatch burst flash and
  `hatch_burst_v81` at the hatch anchor.
- `HatchServer.hatchLandingCue` runs from the hatch chain's `track.Completed` handler only when
  `AnimationPlayer:advanceChain` moves from `hatch_pop_v81` to `hatch_land_v81` — the landing
  moment. It sends `vfxCue(player, { effect = "hatch_land_ring_v81", position = feet })` with the
  feet position `Vector3.new(actor.x, actor.groundY + 0.15, actor.z)` on the plot pad, so the flat
  ring sits at the NPC's feet when the unit lands.
- The hatch chain already plays the hatch pop clip `rbxassetid://89410383494932`
  (`hatch_pop_v81`) then the hatch land clip `rbxassetid://131641605717217` (`hatch_land_v81`).
  The first-pack hatch now sets `actor.pendingCelebrate = true` even when the unit is Common, so
  after the land clip it plays the celebrate clip `rbxassetid://130724089273505` (`celebrate_v81`).
  Commons therefore do not land silently.
- On the first-pack landing the server plays whoosh `rbxassetid://114293279859922` and pack_land
  `rbxassetid://80925751424332` at the feet through the existing `AudioCue` path.
- On the first-pack landing the server sends the timed notice `"FIRST HATCH +$1/s"` (income read
  from the hatched unit, `formatCoins(inc)`) through the existing `NotifyEvent` notice path. The
  HUD shows it in the existing toast notice style and fades it out after
  `GameConfig.FirstHatchNoticeSeconds = 2.5` s (0.3 s fade).
- `HatchClient` ring removal does not shift the `runHatch` while-loop line (perf test stays at
  line 350).

## Stage 4 — carry speed until the first unit (0.109.0, config and GameLogic)

- `GameConfig.CarrySlowMinUnits = 1`. `GameConfig.CarrySlowPercent` stays 20 and the Grip upgrade
  stays unchanged.
- `GameLogic.carrySlowPercent(data)` returns 0 while `#data.units < GameConfig.CarrySlowMinUnits`.
  After the player owns one unit it returns exactly the old value:
  `max(0, 20 - 5 * Grip level)` (20% at Grip 0, 15% at Grip 1, 0% at Grip 4 or higher).
- `GameServer.updateWalkSpeed` keeps applying `speed * (1 - GameLogic.carrySlowPercent(data) / 100)`;
  no walk speed or movement code was changed.

## Stage 5 — visible income (0.109.0, script sources only)

- The Packs panel (`buildPackPanel`, panel title "Pack info") now starts with an `Income now` row:
  `"Income now +$" .. formatRate(liveIncome) .. "/s"`. `liveIncome` is read from live state
  (`state.incomePerSecond`, falling back to `GameLogic.incomePerSecond(state)`); no number is
  hard-coded. The panel refreshes when income changes (`panelSig` for `pack`).
- When total income rises in the HUD `refresh()` (first unit hatch, rank-up, helper, etc.), the HUD
  pops a short `"+$X/s"` toast with the increase (`formatRate(totalIncome - lastIncome)`), using
  the existing `toast` notice path. It does not pop on the first state load or when income falls.
- The toast helper now accepts an optional hold time and fade flag; `NotifyEvent` still accepts a
  plain string and also accepts `{ text, seconds, fade }` for the first-hatch label.

## Verification

- `lune run extract_scripts.luau`, then `./verify.sh` must print `OVERALL: PASS (20/20 ...)`.
- Part counts stay **Workspace 1,967 / total 2,860 / proxies 2,884 (peak 2,888)**.
- Tests: `firsthelp_tests` covers the 3 guide steps, real price/gain, Safe Zone copy, 4 s timer
  math, first-pack-only wiring, NetGuard, and the 0.109.0 stages 3, 4 and 5 (landing cue order,
  clips/audio ids, first-hatch label/fade, carry slow before and after the first unit, live pack
  panel income and income-rise toast); `tuning_tests` and `launchv47_tests` cover carry slow and
  docs; `fairplayv68_tests` covers 22 guarded remotes; `version_tests` pins 0.109.0 (Roblox v105).
- Not verified: Studio playtest, rendering, phone input, live DataStore writes. The landing clip
  transition, ring position, audio and notice timing are checked only by code and headless tests.

## Files

- 0.108.0 apply tool: `devtools/firstminutev108/apply_firstminute_v108.luau` (dry run default,
  `--apply`, idempotent; 12 script sources).
- 0.109.0 apply tool: `devtools/firstminutev109/apply_firstminute_v109.luau` (dry run default,
  `--apply`, idempotent; 5 script sources; rollback is the previous script copies in git).
- 0.109.0 script sources: `GameConfig`, `GameLogic`, `HatchServer`, `HatchClient`, `HudClient`.
- Tuning source: `devtools/tuning/GameConfig.luau`.
- Specs/tests: `devtools/tests/firsthelp_tests.luau`, `tuning_tests.luau`,
  `fairplayv68_tests.luau`, `v55_tests.luau`, `version_tests.luau`, `launchv47_tests.luau`,
  `pacingv70_tests.luau`.
- Docs: this file, `CHANGELOG.md`, `WIKI.md`, `LAUNCH_KIT.md`, `LAUNCH_DAY.md`, `LAUNCH_PLAN.md`,
  `UI_TEXT_V80.md`, `STORE_PAGE.md`, `CONTROLS_GUIDE.md`, `FEEL.md`, `PHONE_LAYOUT.md`.
