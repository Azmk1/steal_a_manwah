# Retention Stages 1 to 5 and 0.112.0 Early Pacing (0.112.0, Roblox v108)

0.112.0 is the Early Pacing Fix release and is Roblox v108. It applies the early pacing pass with
`lune run devtools/pacingv112/apply_pacing_v112.luau --apply` (3 script sources only, 0 instances or parts added or removed):

- `ReplicatedStorage.GameConfig`
- `ReplicatedStorage.GameLogic`
- `ReplicatedStorage.FirstHelpLogic`

0.111.0 was the Retention Stages 1 to 5 release and is Roblox v107. It applied all five retention stages with
`lune run devtools/retentionv111/apply_retention_v111.luau --apply` (6 script sources only, 0 instances or parts added or removed):

- `ReplicatedStorage.GameConfig`
- `ReplicatedStorage.GameLogic`
- `ReplicatedStorage.SaveLogic`
- `ServerScriptService.GameServer`
- `ServerScriptService.HatchServer`
- `ServerScriptService.TreadmillServer`

Workspace stays 1,967 parts, total 2,860 / 3,000, draw-call proxies 2,884 / 3,000 (peak 2,888). No map or part edits, no asset uploads, no paid items, experience stays Private, and only existing asset ids are used (`level_up`, `rbxassetid://84177179195001`). `devtools/extracted/` is regenerated from `Place1.rbxl` (450 scripts).

## 0.112.0 Early pacing fix

- `GameConfig.Treadmill.EarlyCosts = { 70, 100, 140, 190, 270, 400, 620, 880, 1220, 1620 }` sets the first 10 Speed ring costs (index 1 = level 0 -> 1). `GameLogic.treadmillCost(level)` reads `EarlyCosts[lvl + 1]` for levels 0..9 and keeps `120 + 50 x (lvl + 1)^2` from level 10 up, so levels 11..35 keep the 0.70.0 costs and the late game stays where it was. First 10 levels cost 5,510 coins in total (was 20,450); all 35 levels cost 734,760 coins (was 749,700); the late levels 26..35 still add 470,450 coins.
- `GameConfig.FirstPackHatch.Income = 3` and `GameLogic.unitIncomeFor(unit)` pays `FirstPackHatch.Income` for `p1-01`, the free pack card. `CardData` incomes stay unchanged; the other 54 cards keep their rarity income. The first free pack still hatches in 4 s with the Common hatch coin bonus of 100.
- `FirstHelpLogic` reads `EarlyCosts[1]` so guide step 3 shows `Buy Speed for 70 coins: +31 Speed.`
- Ring Speed gains, training rates 0.8 / 0.10 / 0.06, Crew cap +600%, hatch coin bonuses 100 / 150 / 300 / 700 / 1,500, gate thresholds and the rebirth multiplier are unchanged.
- The pacing simulator now models the live free first pack (walk to the Zone 1 stand, 4 s hatch, 100 coin Common bonus) and reads `FirstPackHatch.Income`; its early pacing targets are first unit about 0:30, first Speed gate about 2:00 and first rebirth about 18:00. Active 40-run median (patient in brackets):

| Goal | Active player | Patient player |
| --- | --- | --- |
| First Speed level (treadmill level 1) | 0:19 (0:26) | 0:26 |
| Second Speed level (treadmill level 2) | 0:55 (1:19) | 1:19 |
| Third Speed level (treadmill level 3) | 1:26 (1:33) | 1:33 |
| Speed 100 gate (Zone 2) | 1:27 | 1:34 |
| Speed 500 gate (Zone 6) | 6:34 | 8:54 |
| First rebirth (1,000 Speed) | 12:00 | 16:16 |
| Own everything (active hours) | 9:50:04 | 13:04:04 |

Targets: active first Speed level <= 0:40, second <= 1:20, third <= 2:15, first rebirth <= 14:00. The active medians pass all four, with no pacing or stall flags and no stall over 15 active minutes.

## Stage 1: Best Speed keeps zones open after rebirth

- The save schema is now `SaveLogic.SaveVersion = 2` with 25 fields (was 23). New saved fields: `saveVersion` and `bestSpeed`.
- `GameLogic.zoneSpeed(data)` is `max(current Speed, saved bestSpeed)` (both clamped to the saved Speed ceiling). `GameLogic.noteBestSpeed(data)` keeps `bestSpeed` at or above current Speed. `GameServer.updateStats` calls `noteBestSpeed` on each player stat update.
- The zone gate check uses `GameLogic.blockedGate(pos.Z, GameLogic.zoneSpeed(data))`, so every gate uses the best Speed the player has reached, not only the current Speed.
- `doRebirth` calls `noteBestSpeed` before it resets Speed to 0 and it never clears `bestSpeed`. After a rebirth, current Speed is 0 but the saved best Speed stays. The Rebirth panel/Altar still confirm and still reset Speed, coins and upgrades; cards, units, treadmill level, helper, carried packs and rebirths are kept.
- Player view: every zone gate the player already opened stays passable after a rebirth even while current Speed is low; the Speed HUD shows the current Speed, and saving `bestSpeed` means rejoining does not close a zone either.

### Save migration (no progress lost)

- Old saves with no `saveVersion` and no `bestSpeed` still load. Missing, non-number or negative `bestSpeed` falls back to the player's current Speed, so a player who already opened zones starts with `bestSpeed` at least equal to that current Speed.
- `SaveLogic.sanitize` writes `saveVersion = 2` and stores `bestSpeed = max(current Speed, saved bestSpeed)`. A saved best Speed never falls below current Speed, so zones cannot close on a later save.
- New saves start with `saveVersion = 2`, `bestSpeed = 0` and `speed = 0`.
- Tests cover migration of an old save, keeping a saved best Speed above current Speed, and refusing to store best Speed below current Speed.

## Stage 2: Faster training (0.8 / 0.10 / 0.06)

- `GameConfig.Treadmill.TrainRateBase = 0.8`, `TrainRatePerUpgrade = 0.10`, `TrainRatePerLevel = 0.06`.
- One filled 3-second treadmill bar pays `3 x (0.8 + 0.10 x Treadmill upgrade level + 0.06 x treadmill level)` Speed. At the start one bar pays 2.4 Speed (was 0.6); at Treadmill upgrade 25 and treadmill level 35 the rate is `0.8 + 0.10 x 25 + 0.06 x 35 = 5.4` Speed/s, so one bar pays 16.2 Speed.
- Speed gains are unchanged: gain at level L is `L^2 + 10 x L + 20`, max level 35 (21,910 total Speed). 0.111.0 left ring costs at `120 + 50 x (L + 1)^2`; 0.112.0 cuts the first 10 ring costs (see the 0.112.0 section above) and keeps the formula from level 11.
- Pacing simulator (`devtools/pacing_sim.mjs`, live numbers from `pacing_v70/numbers.luau`, median of 40 seeded runs, active play time) after the 0.112.0 early pacing fix:

| Goal | Active player | Patient player |
| --- | --- | --- |
| First Speed level (treadmill level 1) | 0:19 | 0:26 |
| Second Speed level (treadmill level 2) | 0:55 | 1:19 |
| Third Speed level (treadmill level 3) | 1:26 | 1:33 |
| Speed 100 gate (Zone 2) | 1:27 | 1:34 |
| Speed 500 gate (Zone 6) | 6:34 | 8:54 |
| First rebirth (1,000 Speed) | 12:00 | 16:16 |
| Own everything (active hours) | 9:50:04 | 13:04:04 |

The simulator models Crew bonus, hatch coin bonuses, best Speed gates, the free first pack and free pack income, and the new training rates. The early-pacing flag targets are first unit about 0:30, first Speed gate about 2:00 and first rebirth inside about 18:00; no stall over 15 active minutes stays.

## Stage 3: Crew bonus and hatch coin bonuses

- `GameConfig.Crew = { IncomeBonusPerUnit = 0.03, IncomeBonusCap = 6.0 }`.
- `GameLogic.crewMultiplier(data) = 1 + min(unitCount x 0.03, 6.0)`. It applies to combined card collection and unit base income, before the rebirth multiplier. Helper income is flat and is not multiplied by Crew or rebirth. The cap adds +600% at 200 units (achievable unit records cap at 55, so records alone give up to +165%).
- `GameLogic.unitIncomePerSecond` and `GameLogic.unitIncomeShown` include the Crew multiplier. The UNITS panel and income displays use these functions.
- Hatch coin bonuses (`GameConfig.HatchCoinBonus`, `GameLogic.hatchCoinBonus(rarity)`) are paid once when a unit hatches in `HatchServer.spawnUnit`, added with the clamped coin helper:

| Rarity | Bonus coins |
| --- | --- |
| Common | 100 |
| Rare | 150 |
| Epic | 300 |
| Legendary | 700 |
| Mythic | 1,500 |

The hatch notification appends ` · +<n> coins` when a bonus is paid (for example a Common hatch ends with ` · +100 coins`). Hatch coin bonuses are coins only, not paid items, and they do not change card/unit income.

## Stage 4: SPEED panel buys a level anywhere

- `TreadmillServer.upgradeTreadmill(player, fromRing, fromPanel)` keeps the same cost, gain and level rules.
- The SPEED panel remote (`upgradeRemote.OnServerInvoke`) calls it with `fromPanel = true`, so a player can buy the next treadmill level from the SPEED panel anywhere, without standing at their own treadmill.
- The treadmill prompt still calls `upgradeTreadmill(player)` and still requires `atOwnTreadmill` (own plot, on/near the treadmill). The Speed ring still calls `upgradeTreadmill(player, true)` and keeps its step-in rule on the player's own plot.
- NetGuard schema is unchanged: `UpgradeTreadmill` still takes 0 arguments. Visitors still cannot use another player's ring or prompt.

## Stage 5: One-shot rebirth-ready cue

- `GameConfig.RebirthReadyText = "Rebirth ready! Go to the Rebirth Altar."` and `GameConfig.RebirthReadyCue = "level_up"` (existing sound `rbxassetid://84177179195001`).
- `GameServer.updateStats` fires the server notification and audio cue once when the player's current Speed first reaches `GameConfig.RebirthSpeedRequired` (1,000). A transient `rebirthReadyCued` flag in `GameServer` prevents repeats.
- The flag is cleared in `doRebirth` and on `PlayerRemoving`, so the cue can fire once again on the next rebirth cycle, and rejoining does not repeat it without reaching 1,000 Speed again.

## Tests and verification

`./verify.sh` must print `OVERALL: PASS (20/20 ...)`. It includes:

- save migration: old save without `saveVersion`/`bestSpeed` gets `saveVersion = 2` and `bestSpeed = current Speed`; saved best Speed is preserved and never below current Speed;
- rebirth keeps zones open: `doRebirth` keeps best Speed, `GameLogic.zoneSpeed` equals best Speed after Speed resets to 0, and gates the player already opened still pass;
- crew multiplier and cap, hatch coin bonus values and payout, training rates 0.8 / 0.10 / 0.06, panel buy anywhere plus prompt/ring rules, and the one-shot rebirth-ready cue text/cue;
- version pins, docs checks, pacing gate, part/proxy budget, no paid items and Private experience.

0.112.0 adds explicit checks for `EarlyCosts` / `treadmillCost`, the 734,760 coin total and unchanged level 26..35 total, `FirstPackHatch.Income = 3` on `p1-01` units, and the active 40-run pacing targets (L1 <= 40 s, L2 <= 80 s, L3 <= 135 s, rebirth <= 840 s) with the late-game bands unchanged.

Apply tool: `devtools/pacingv112/apply_pacing_v112.luau` (dry run by default, `--apply` writes `Place1.rbxl`, idempotent; script copies in `devtools/pacingv112/` are formatted with `stylua`). The 0.111.0 retention apply tool remains `devtools/retentionv111/apply_retention_v111.luau`. Rollback: republish the prior 0.111.0 place file; no data rollback is needed because the save schema is unchanged.
