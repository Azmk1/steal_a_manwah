# Retention Stages 1 to 5 (0.111.0, Roblox v107)

0.111.0 is the Retention Stages 1 to 5 release and is Roblox v107. It applies all five stages with
`lune run devtools/retentionv111/apply_retention_v111.luau --apply` (6 script sources only, 0 instances or parts added or removed):

- `ReplicatedStorage.GameConfig`
- `ReplicatedStorage.GameLogic`
- `ReplicatedStorage.SaveLogic`
- `ServerScriptService.GameServer`
- `ServerScriptService.HatchServer`
- `ServerScriptService.TreadmillServer`

Workspace stays 1,967 parts, total 2,860 / 3,000, draw-call proxies 2,884 / 3,000 (peak 2,888). No map or part edits, no asset uploads, no paid items, experience stays Private, and only existing asset ids are used (`level_up`, `rbxassetid://84177179195001`). `devtools/extracted/` is regenerated from `Place1.rbxl` (450 scripts).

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
- Ring costs and Speed gains are unchanged: cost to go from level L to L + 1 is `120 + 50 x (L + 1)^2`, gain at level L is `L^2 + 10 x L + 20`, max level 35 (21,910 total Speed).
- Pacing simulator (`devtools/pacing_sim.mjs`, live numbers from `pacing_v70/numbers.luau`, median of 40 seeded runs, active play time):

| Goal | Active player | Patient player |
| --- | --- | --- |
| First Speed level (treadmill level 1) | 2:49 | 3:39 |
| Second Speed level (treadmill level 2) | 3:57 | 5:00 |
| Third Speed level (treadmill level 3) | 5:29 | 6:23 |
| Speed 100 gate (Zone 2) | 5:30 | 6:24 |
| Speed 500 gate (Zone 6) | 17:44 | 21:07 |
| First rebirth (1,000 Speed) | 25:57 | 30:12 |
| Own everything (active hours) | 9:56:43 | 13:06:23 |

The simulator now models Crew bonus, hatch coin bonuses, best Speed gates and the new training rates. The early-pacing flag targets were updated to the new intent (first Speed gate about 8:00, first rebirth inside about 45:00); no stall over 15 active minutes stays.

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

Apply tool: `devtools/retentionv111/apply_retention_v111.luau` (dry run by default, `--apply` writes `Place1.rbxl`, idempotent; script copies in `devtools/retentionv111/` are formatted with `stylua`). Rollback: republish the prior 0.110.0 place file; no data rollback is needed because save v1 saves migrate forward and keep all fields.
