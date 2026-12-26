# Steal a Manhwa Pack - balance sheet and tuning proposal

> **Note (0.121.0, Roblox v117):** Deeper Chase (`docs/DEEPERCHASE_V121.md`) moves the buried card 61 studs inside the gate (Zone 1 X -195, Z 305, each next zone -200 Z; off the path lane and clear of the gate), raises the buried guardian speed 17.5 -> 19.5 studs/s (stand pack stays 12) and raises the stolen-hatch coin multiplier 2.0x -> 2.5x (368.75 coin EV at p1 odds) because the walk loop is now 62.12 s. Pull 2.0 s, stolen hatch 4.0 s, movement, treadmill, ring costs, gates, rebirth multiplier and Crew cap are unchanged. Apply with `devtools/deeperchasev121/apply_deeperchase_v121.luau --apply`.

> **Note (0.114.0, Roblox v110):** Steal Stages 3 and 4 (`docs/STEAL_V114.md`) raise the stolen-hatch reward (one copy of every zone stand-pack card: 9 cards, or 10 in Zone 6, plus 2.0x hatch coins at 0.114.0, raised to 2.5x / 368.75 coin EV at 0.121.0; 295 coin EV at p1 odds at 0.114.0) and split guardian wake/speed by source: buried card 0.5 s / 17.5 studs/s at 0.114.0 (19.5 at 0.121.0), stand pack stays 1.5 s / 12. Pull 2.0 s, stolen hatch 4.0 s, movement, treadmill, ring costs, gates, rebirth multiplier and Crew cap are unchanged. Apply with `devtools/stealv114/apply_steal_v114.luau --apply`.

> **Note (0.113.0, Roblox v109):** Steal Stages 1 and 2 (`docs/STEAL_V113.md`) shorten the buried-card loop: pull 2.5 s -> 2.0 s (`Hatch.PullSeconds`), stolen-card hatch 30 s -> 4 s (`Hatch.IncubateSeconds`, rip start 2.4 s, warn 2 s), and the hatch banner shows the real seconds. The guide arrow points at the nearest stand pack, one guide-end toast teaches stealing a buried card, and the goal card and touch hint name the buried card and use `SPRINT`. Guardian speeds and wake times, the stolen-hatch reward shape and all other numbers are unchanged. Apply with `devtools/stealv113/apply_steal_v113.luau --apply`.

> **Note (0.112.0, Roblox v108):** Early Pacing Fix (`docs/RETENTION_V111.md`) cuts the first 10 Speed ring costs to `GameConfig.Treadmill.EarlyCosts = { 70, 100, 140, 190, 270, 400, 620, 880, 1220, 1620 }` (5,510 coins to rebirth; level 11+ keeps `120 + 50 x (L + 1)^2`), and raises the free pack card `p1-01` unit income to `FirstPackHatch.Income = 3` coins/s through `GameLogic.unitIncomeFor`. `BalanceConfig.lua` Proposed carries both values.

> **Note (0.71.0, Roblox v64):** Price Consistency Sweep (`docs/PRICE_SWEEP_V71.md`) changes no price, odds or curve. It only makes every shown price, payback, treadmill level and pack odds line match the live 0.70.0 config, and adds the `price-sweep` check.

> **Later change (0.70.0, Roblox v63):** `docs/PACING_V70.md` stretches late prices, deepens treadmill levels 25 -> 35 and raises buried pack tail odds. Live values now differ from the Version 27 snapshot below for treadmill `MaxLevel` and Producer `Price`; `BalanceConfig.lua` `Proposed` columns for those two follow the 0.70.0 place.


Status: the Proposed column was applied to the game in **0.30.0 (Roblox v30)**. This sheet was written against **0.27.0 (Roblox v27)** (`Place1.rbxl`, `main` at `9df37e7`): the `Current` numbers below are that earlier snapshot, and `Proposed` is what the live game now uses. `balance/BalanceConfig.lua` still holds both columns, and `devtools/tests/balance_tests.luau` checks that the live `GameConfig`, `CardData` and `HatchMath` match the Proposed column.

**Live now (0.62.0):** the Proposed column matches the live game; the Current column is a Version 27 snapshot (not live). In particular, live Mythic income is **15/s** (the snapshot says 250/s) and live rebirth is **1,000 Speed** (the snapshot says 500 Speed). **0.62.0 pacing fix:** `Treadmill.CostBase` 2,200 -> 120 and `Treadmill.CostQuad` 1,400 -> 50, so cost(L) = `120 + 50 x (L + 1)^2`: L1..L10 cost 170..5,120 and 20,450 coins reach 1,000 Speed. The full hatch-loop pacing sim and before/after times are in `docs/PACING_V62.md`. The 0.30.0 curve tables and proposed curve below stay as the 0.30.0 model record; `BalanceConfig.lua` Proposed holds the live 0.62.0 curve. Every "Current" table and curve below is kept as the v27 comparison, not as live numbers.

| File | What it is |
|---|---|
| `balance/BalanceConfig.lua` | The proposal: every tuned number as `{ Current, Proposed, Reason }`, with the game's own field names. Pure data, no logic. |
| `balance/economy_model.py` | The model that produced the tables (Python 3; `openpyxl` only for the spreadsheet). Reads `BalanceConfig.lua` and `CardData`. |
| `balance/BALANCE.xlsx` | Sheets: README, Checkpoints, PerMinute, Gates, Changes, Problems, WatchList. |
| `devtools/tests/balance_tests.luau` | 21 Lune tests: the `Proposed` column must match the live game, the `Current` column must match the v27 snapshot, and the proposal must be sane. Wired into `devtools/verify.sh`. |

**The three worst spots in the v27 snapshot (Current column, not live)**

1. **All gates and the rebirth are open at 0:52.** Treadmill L1..L6 cost 5,150 coins (15 s of first-pack income) and give 25/45/75/115/165/225 Speed. One p1 pack pays 351/s, so the player buys L6 (650 Speed) after one more pack and passes every gate and the rebirth requirement at once.
2. **Rebirth is a cheap loop, and the treadmill makes it free.** Rebirth needs 500 Speed (the last gate) and keeps the treadmill level. Training gives `2 + upgradeLevel + treadmillLevel` Speed/s: after L25 (reached at 9:52 in the model) it is 27/s, so 500 Speed takes 18.5 s. The model records **211 rebirths in 60 minutes** (first at 0:52, 18 by 10:00), a 53.8x multiplier and 61,431/s income at 60 minutes. A player who never trains is stuck at Speed 0 at L25, because training is then the only Speed source.
3. **Treadmill levels skip gates, and the hatch loop is 120x weaker than the free pack next to it.** Cumulative Speed 25/70/145/260/425/650 against gates 100/200/300/400/500 crosses at L3, L4, L5, L5, L6 (zones 4 and 5 open together). Meanwhile a p1 buried pull is worth 2.84/s (69.5% Common) versus 351/s from one p1 pack, so the namesake hatch loop barely matters: the model's main player never reaches 12 units (9 by 10 minutes) once the rebirth loop takes over.

**First change made (Proposed column, live since 0.30.0):** `Treadmill.CostQuad` 50 -> 1400 with `Treadmill.CostBase` 100 -> 2200 (L1..L10 cost 3,600..142,200; 561,000 coins to 1,000 Speed), together with `CardIncome` 1/4/15/60/250 -> 1/1.5/3/7/15 and `RebirthSpeedRequired` 500 -> 1000. Those three fields decide when zones and rebirth open; everything else in the config is tuning around them.

---

## 1. What the Version 27 snapshot contained

All numbers below were read from `devtools/extracted/` at version 27 (commit `9df37e7`) and are the `Current` column of `BalanceConfig.lua`; they are the v27 snapshot, not the live game. The Lune tests keep the snapshot equal to `BalanceConfig.lua` and keep the Proposed column equal to the live `GameConfig`, `CardData` and `HatchMath`.

| Area | Version 27 snapshot (not live) | Source |
|---|---|---|
| Card income per second | Common 1, Rare 4, Epic 15, Legendary 60, Mythic 250 | `CardData.cards[].income` |
| Rank multipliers (copies 1..5) | 1, 1.15, 1.3, 1.5, 1.75 | `GameConfig.RankMultipliers` |
| Speed gates | 0 / 100 / 200 / 300 / 400 / 500 | `GameConfig.ZoneSpeedRequirements` |
| Treadmill cost, level L | `100 + 50 (L+1)^2`: 150, 300, 550, 900, 1350, 1900, 2550, ... 31,350 | `GameConfig.Treadmill`, `GameLogic.treadmillCost` |
| Treadmill Speed gain, level L | `5L^2 + 5L + 15`: 25, 45, 75, 115, 165, 225, 295, 375, 465, 565 | `GameConfig.Treadmill`, `GameLogic.treadmillSpeedGain` |
| Training rate | `2 + upgradeLevel + treadmillLevel` Speed/s, 3 s bar | `GameConfig.Treadmill`, `GameLogic.speedPerSecond` |
| Upgrades (100 x 2^level etc.) | Treadmill 100/x2, Grip 150/x2 (-5% carry slow per level), Luck 200/x2 (+5% per level, cap 40), Shelf 250/x2 (+10% per level) | `GameConfig.Upgrades` |
| Rebirth | 500 Speed, +25% additive, resets Speed/coins/upgrades, keeps cards/units/helpers/treadmill level | `GameLogic.rebirthMultiplier`, `GameServer` rebirth handler |
| Helpers | 0.51.0 live rebalance: Intern 1,000/+1/s, Editor 15,000/+10/s, Producer 60,000/+30/s (flat, not multiplied by rebirth; long payback so units stay the main earner) | `GameConfig.Helpers`, `GameLogic.incomePerSecond` |
| Sell value | `floor(income x 40 x 0.25 + 0.5)` = 10 / 40 / 150 / 600 / 2500 | `GameConfig.UnitHatchValuePerIncome`, `UnitSellPercent` |
| Hatch | pull 2.5 s, range 7, buried restock 15 s, incubate 30 s, rip at 28.4 s, warn 5 s | `HatchMath` |
| Packs and units | pack restock 5 s, 12 unit models per plot, 200 units saved and all pay, 55 cards, p1..p5 = 3C/2R/2E/1L/1M, p6 = 0/2/3/3/2 | `GameServer.RESTOCK_SECONDS`, `HatchMath.UnitModelCap`, `GameLogic.MaxUnits`, `CardData` |

Mechanics that drive the model:

- A pedestal pack is **free**; its shape rolls a random card of each rarity (with replacement). Five packs put every card of a 9-card zone at rank 5; a card pays `income x rankMultiplier(copies)`, one value per card id (copies raise the rank, they do not add card instances). A maxed p1..p5 zone pays 614/s (351 x 1.75); all 55 cards pay 4,354/s.
- A buried card rolls the zone's `odds` (p1: 69.5% Common, 0.05% Mythic; p6: 15% Mythic), incubates 4 s and becomes a unit paying `income x rank`; a stolen hatch also grants one copy of every zone stand-pack card and 2.0x hatch coins (0.114.0) (duplicates raise the rank of all copies). Units are repeatable; packs stop at rank 5.
- `income/s = (cards x (1 + 0.10 x Shelf) + units) x (1 + 0.25 x rebirths) + helper`. Shelf multiplies cards only.
- Travel (from the read-only place dump): spawn (-188, 416), Plot 1 pad (-200, 705), SafeZoneZ 380, zone 1 pedestal / buried card at z 354 / 345 at 0.114.0 (buried card at z 305 from 0.121.0), minus 200 per zone; walk 16, sprint 24, carry slow 20%. Pack round trip 30.1 / 48.8 / 67.5 / 86.3 / 105.0 / 123.8 s by zone; hatch round trip 33.4 / 52.2 / 70.9 / 89.7 / 108.4 / 127.2 s.

## 2. What good looks like

Genre fit for Roblox steal games, used as the design targets:

- **First hatch under 3 minutes.** The core steal-and-hatch loop has to pay off in the first session.
- **First big upgrade around 8-12 minutes.** One purchase that visibly changes income (Editor helper or Shelf 5).
- **First rebirth inside an hour**, and it should be a goal of its own, not a side effect of the last gate.
- No dead spot of minutes where nothing happens, no wall that needs hours, nothing that finishes in the first minute.

Targets chosen for the whole hour (the proposed `Gates` sheet has the same list): zone 2 gate at 6-9 min, zone 3 at 10-13, zone 4 at 13-16, 12 units at 14-20, zone 5 at 17-21, **Mythic zone (zone 6, 500 Speed) at 19-24**, first rebirth at 30-40, second rebirth at 50-60, 1-4 rebirths in the hour, income about 25-30x higher at 60 minutes than at 1 minute.

## 3. The model

`python3 balance/economy_model.py` runs 40 trials (seeds 1..40, 0.25 s steps, 60 minutes) for `Current` and `Proposed` with the **same player policy**, so the comparison is fair:

- Solo player on Plot 1, starts at spawn with 0 coins, 0 cards, 0 units, 0 Speed, never waits.
- Alternates one pedestal pack run and one buried-card (hatch) run. Pack slot: lowest open zone whose pack is not yet rank 5. Hatch slot: highest open zone (the best buried odds the player can reach). Travel is straight-line at sprint speed (24 studs/s, 19.2 while carrying), plus 0.5 s per interact; no guardian catches the player (a guardian would slow both scenarios the same way).
- At each decision point (run done), in order:
  1. Rebirth when Speed >= `RebirthSpeedRequired` (the HUD invites it, so the player presses it).
  2. Buy the next treadmill level when affordable and Speed is below the rebirth requirement.
  3. Buy the next helper tier when affordable and payback (cost / new income) <= 300 s.
  4. Buy the next Shelf level when affordable and payback <= 180 s.
  5. Buy Grip (up to 4 levels), Luck (up to 8), Treadmill upgrade levels when the cost is <= 10 s of income.
- Trains on the treadmill only when the treadmill is maxed and Speed is below the next target.
- Diagnostics on the same configs: pack-only player, hatch-only player, and pure training times (hold E, no coins).

Checkpoint Speed and zone are the **peak values seen during that minute**; a rebirth resets Speed to 0, so in `Current` the minute samples jump around while the player trains and rebirthed repeatedly. All checkpoint numbers are means of 40 trials; milestone times are medians.

## 4. Current curve (v27 snapshot, not live)

**Checkpoints (v27 snapshot; mean of 40 trials)**

| Min | Coins | Coins earned in min | Income/s | Peak Speed | Zone | Treadmill | Rebirths | Mult | Units | Shelf | Helper |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | 3,528 | 14,988 | 428 | 0 | 1 | 6 | 1 | 1.25 | 0 | 0 | - |
| 5 | 49,800 | 98,291 | 1,862 | 0 | 1 | 15 | 8 | 3.00 | 4 | 0 | - |
| 10 | 4,554 | 206,941 | 5,591 | 222 | 3 | 25 | 18 | 5.50 | 9 | 6 | Editor |
| 20 | 32,616 | 886,275 | 16,750 | 444 | 5 | 25 | 55 | 14.76 | 9 | 7.8 | Producer |
| 30 | 39,060 | 1,492,486 | 17,338 | 77 | 1.1 | 25 | 94 | 24.50 | 9 | 0.9 | Producer |
| 60 | 114,121 | 3,507,268 | 61,431 | 376 | 4.2 | 25 | 211 | 53.80 | 9 | 8.1 | Producer |

Income growth: 428/s at 1 min -> 61,431/s at 60 min (143x), almost all of it from the rebirth multiplier (53.8x) and one maxed zone.

**Milestones**

| Milestone | Current | Note |
|---|---:|---|
| First pack opened | 0:18 | free, 351/s |
| First treadmill level / first rebirth | 0:52 | L1..L6 = 5,150 coins; 650 Speed; rebirth |
| First helper / Shelf / upgrade | 9:56 | nothing but treadmill levels is bought before L25 |
| First hatch placed / done | 0:52 / 1:22 | on pace |
| Zone 2 / 3 / 4 / 5 / 6 gate | 0:52 | p10 = p90 = 0:52 |
| First Editor / Shelf 5 / Producer | 9:56 / 9:56 / 16:48 | after the treadmill is maxed |
| 12 units in plot | not reached | loop player stops at 9 units by 10:00; hatch-only player: 7:30 |
| First / second rebirth | 0:52 / 1:22 | 211 rebirths in 60 min |
| Treadmill maxed (L25) | 9:52 | first training at 9:52 |
| Pure training, level 0, to 500 Speed | 4:10 | 0:19 at L25 (27 Speed/s) |
| First run inside zone 6 | not reached | the player is reborn at Speed 0 before it can run there |

## 5. Where the v27 snapshot curve is off

There is no dead spot and no wall in the current curve - the opposite. Everything is finished in the first ten minutes, then the same nineteen-second loop runs for the rest of the hour.

1. **First free pack is too big.** p1..p5 packs all roll 3 Commons + 2 Rare + 2 Epic + 1 Legendary + 1 Mythic: one pack = 351/s, a maxed zone 614/s, all cards 4,354/s. Intern (500, +5/s) is 70x smaller than the first pack, and treadmill L1..L3 cost 13 s of it.
2. **All Speed gates at once.** L1..L6 = 5,150 coins = 15 s of first-pack income, 650 Speed. Model: zones 2-6 crossed at 0:52 (p10 = p90 = 0:52), rebirth at 0:52.
3. **Treadmill levels skip gates.** Cumulative Speed 25/70/145/260/425/650 vs gates 100/200/300/400/500: crossings at L3, L4, L5, L5, L6. L5 gives 165 Speed (> the 100-point gate step) and opens zones 4 and 5 together; L6 (650) also passes the 500 rebirth requirement.
4. **Rebirth is free to repeat.** Rebirth needs 500 Speed (the last gate) and keeps the treadmill level. Training = 2 + upgrade + treadmill level Speed/s: Treadmill upgrade levels 1..6 cost 6,300 coins for +6/s; at L25 training gives 27/s -> 500 Speed in 18.5 s. Model: L25 at 9:52, **211 rebirths in 60 min**, multiplier 53.8x, income 61,431/s. Since L25 is the last level, training is then the only Speed source: a player who never trains is stuck at Speed 0.
5. **The Treadmill upgrade is a training shortcut.** 100 x 2^level for +1 Speed/s per level: six levels (6,300 coins) raise the level-0 rate from 2/s to 8/s. This is what turns point 4 into a loop.
6. **Hatch loop vs pedestal pack.** Buried EV per pull: p1 2.84/s (0.085/s of run) vs a p1 pack at 351/s (11.7/s of run) - about 120x. The main loop player never gets to 12 units (9 by 10:00); only a hatch-only player does (7:30).
7. **Helpers age badly.** Helper income is flat (not multiplied by rebirth): Producer's +200/s is 0.3% of 60-minute income in the model, and every helper is first bought at 9:56 because treadmill levels eat every coin before that.
8. **Shelf wall.** Cost doubles per level for +10% of card income only: level 10 = 128,000, level 15 = 4.1M, level 20 = 131M. The current model tops out around Shelf 8-10.
9. **Pack cap and pack shapes.** Packs stop paying once every card in a zone is rank 5 (5 packs, more when Luck bumps divert Commons: the Current model opens about 10 p1 packs in 10 minutes and only maxes zone 1 at 6:41), so 30 packs end the card economy with nothing in the HUD saying so. Also p1..p5 all roll the same 9-card shape while the run grows from 30 s to 105 s: pack value per second of run falls 11.7 -> 3.3/s (Current) and 1.13 -> 0.32/s (Proposed); only p6 (10 cards, 2 Mythic guaranteed) is worth a long run (0.51/s).
10. **Plot display cap.** 12 unit models show, but up to 200 units are saved and all pay; nothing tells the player that unit 13+ is invisible. In the proposed model 33 units exist at 60 min, so 21 are hidden and still pay.

## 6. Proposed numbers (`balance/BalanceConfig.lua`)

The full table with reasons is in the file; the `Changes` sheet lists all 58 leaves. `Current` is the v27 snapshot; `Proposed` is the live game since 0.30.0. The numbers that move:

| Field | Current | Proposed | Why (short) |
|---|---:|---:|---|
| `CardIncome` Common/Rare/Epic/Legendary/Mythic | 1 / 4 / 15 / 60 / 250 | 1 / 1.5 / 3 / 7 / 15 | p1 pack 351/s -> 34/s; maxed zone 614 -> 71.4/s; all cards 4,354 -> 489/s; p6 pack 733 -> 63/s |
| `RankMultipliers` | 1 / 1.15 / 1.3 / 1.5 / 1.75 | 1 / 1.2 / 1.45 / 1.75 / 2.1 | rank 5 = 2.1x: a maxed zone is worth twice rank 1 |
| `Treadmill.CostBase` / `CostQuad` | 100 / 50 | 120 / 50 | 0.62.0 (was 2,200 / 1,400): cost `120 + 50(L+1)^2`: L1..L10 = 170..5,120, 20,450 coins to 1,000 Speed |
| `Treadmill.GainQuad/Linear/Base` | 5 / 5 / 15 | 1 / 10 / 20 | gains 31/44/59/76/95/116/139/164/191/220 |
| `Treadmill.TrainRateBase/PerUpgrade/PerLevel` | 2 / 1 / 1 | 0.2 / 0.02 / 0.02 | pure training: 8:20 to zone 2, 41:40 to zone 6, 83:20 to rebirth |
| `Upgrades.Shelf` BaseCost / CostGrowth / bonus | 250 / 2 / 0.10 | 400 / 1.6 / 0.12 | level 10 = 27,490 (was 128,000), level 15 = 288,240 (was 4.1M) |
| `RebirthSpeedRequired` | 500 | 1,000 | rebirth is a goal above the last gate (L10), not a side effect |
| `Helpers` Editor Price / Income | 5,000 / 30 | 13,000 / 48 | upgrade 12,500 for +43/s (291 s payback) = the 9-10 minute big upgrade |
| `Helpers` Producer Price / Income | 50,000 / 200 | 50,000 / 200 | unchanged; bought ~17 min, 20% of 60-minute income |

0.51.0 helper rebalance: live helpers are now Intern 1,000/+1/s (1,000 s full payback), Editor 15,000/+10/s (upgrade 14,000, adds +9/s, 1,556 s; full 1,500 s) and Producer 60,000/+30/s (upgrade 45,000, adds +20/s, 2,250 s; full 2,000 s); Intern straight to Producer is 59,000. `BalanceConfig.lua` Proposed holds these live values; unit hatching (30 s) stays the main earner.

Unchanged: speed gates 0/100/200/300/400/500, `RebirthIncomeBonus` 0.25, Grip/Luck/Treadmill upgrade base costs, `MaxCardRank` 5, `MaxUpgradeLevel` 25, `Treadmill.MaxLevel` 25 and `TrainSeconds` 3, sell formula (sells become 10 / 15 / 30 / 70 / 150), all hatch timings (2.5 s pull, 7 range, 15 s buried restock, 30 s incubate, 28.4 s rip, 5 s warn, 5 s pack restock, 12 unit models).

**Treadmill and gates in the proposal**

Costs below are the live 0.62.0 curve (the 0.30.0 Costs were 3,600 / 7,800 / 14,800 / 24,600 / 37,200 / 52,600 / 70,800 / 91,800 / 115,600 / 142,200); Speed gains and gate levels are unchanged.

| Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Cost | 170 | 320 | 570 | 920 | 1,370 | 1,920 | 2,570 | 3,320 | 4,170 | 5,120 |
| Gain | 31 | 44 | 59 | 76 | 95 | 116 | 139 | 164 | 191 | 220 |
| Cumulative Speed | 31 | 75 | 134 | 210 | 305 | 421 | 560 | 724 | 915 | 1,135 |
| Opens | - | - | Zone 2 | Zone 3 | Zone 4 | Zone 5 | Zone 6 | - | - | Rebirth (1,000) |

One gate per level for L3..L7 (the Lune tests enforce "no treadmill level opens two gates" and "the last gate gives less Speed than the rebirth requirement"). Pure training, level 0: 100 Speed 8:20, 500 Speed 41:40, 1,000 Speed 83:20; at L25 (0.2 + 0.5 + upgrades) 1,000 Speed takes at least 13.9 min - training is a top-up, never a way to skip the treadmill or the gates.

## 7. Proposed curve

**Checkpoints (mean of 40 trials)**

| Min | Coins | Coins earned in min | Income/s | Peak Speed | Zone | Treadmill | Rebirths | Mult | Units | Shelf | Helper |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | 409 | 1,384 | 40 | 0 | 1 | 0 | 0 | 1.00 | 0 | 1.0 | Intern |
| 5 | 9,535 | 5,879 | 106 | 31 | 1 | 1 | 0 | 1.00 | 4.0 | 3.2 | Intern |
| 10 | 10,278 | 10,531 | 190 | 134 | 2 | 3 | 0 | 1.00 | 8.2 | 4.2 | Editor |
| 20 | 37,817 | 26,703 | 448 | 412 | 5 | 5.9 | 0 | 1.00 | 13.4 | 5.0 | Producer |
| 30 | 68,786 | 30,289 | 508 | 862 | 6 | 8.7 | 0 | 1.00 | 17.0 | 5.5 | Producer |
| 60 | 156,590 | 58,106 | 989 | 125 | 1.8 | 14 | 2 | 1.48 | 33.2 | 7.4 | Producer |

Income growth: 40/s at 1 min -> 106 at 5 -> 190 at 10 -> 448 at 20 -> 508 at 30 -> 989/s at 60 (25x). At 60 minutes: cards ~585/s, units ~174/s, Producer 200/s.

**Milestones (median; first pack, zone 2..6 gate p10-p90)**

| Milestone | Current | Proposed | Target |
|---|---:|---:|---|
| First pack opened | 0:18 | 0:18 | 0:15-0:30 |
| First helper / Shelf 1 | 9:56 | 0:52 | 0:30-2:00 |
| First hatch placed / done (unit 1) | 0:52 / 1:22 | 0:52 / 1:22 | under 3:00 |
| First treadmill level | 0:52 | 2:59 | 2:00-4:00 |
| Zone 2 gate (100 Speed) | 0:52 | 7:12 (p10 7:12, p90 9:18) | 6:00-9:00 |
| First big upgrade (Editor) | 9:56 | 9:02 | 8:00-12:00 |
| Shelf 5 | 9:56 | 11:42 | 8:00-12:00 |
| Zone 3 gate (200) | 0:52 | 11:42 (11:12-12:00) | 10:00-13:00 |
| Zone 4 gate (300) | 0:52 | 14:34 (14:12-15:16) | 13:00-16:00 |
| 12 units in plot | not reached | 15:46 | 14:00-20:00 |
| First Producer | 16:48 | 16:52 | 15:00-20:00 |
| Zone 5 gate (400) | 0:52 | 18:53 (18:31-19:37) | 17:00-21:00 |
| Zone 6 gate = Mythic zone (500) | 0:52 | 21:28 (20:58-22:34) | 19:00-24:00 |
| First run inside zone 6 | not reached | 22:14 | 20:00-25:00 |
| First rebirth | 0:52 | 34:00 | 30:00-40:00 |
| Second rebirth | 1:22 | 55:50 | 50:00-60:00 |
| Rebirths in 60 min | 211 | 1.9 | 1-4 |
| Treadmill maxed (L25) | 9:52 | not reached | - |
| Pure training, level 0, to 500 Speed | 4:10 | 41:40 | 30:00+ |
| Pure training, level 0, to 1,000 Speed | 4:10 | 83:20 | - |
| Pure training, L25, to rebirth | 0:19 | 23:49 | 5:00+ |

**How the hour reads in the proposal (seed 1 for times, medians for the rest):** pack 0:18 (40/s) -> Intern and Shelf 1 at 0:52 -> first unit 1:22 -> treadmill L1 2:59 -> zone 1 maxed 7:42 -> L3 at 7:12 opens zone 2 -> Editor 9:02, Shelf 5 11:42 -> L4/L5/L6 at 11:12-18:27 -> L7 at 21:23 opens zone 6 (21:28) and hatches move to zone 6 for its Mythic odds -> 12 units at 15:46 -> Producer 16:22 -> L8/L9/L10 at 24:40-33:26 -> **first rebirth 33:26** (mult 1.25) -> Shelf levels re-bought, L11 39:16, L12 43:36, L13 49:35, L14 56:08 -> **second rebirth 56:08** (mult 1.5) -> about 1,100/s at 60 min; the player is back in zone 6 around 65 min. Pack zones: zone 1 maxed 7:42, zone 2 29:12, zone 3 48:45, zone 4 starts 51:21; **first run in zone 6 at 22:14**.

**Diagnostics (same policy, 10 trials)**

| Scenario | Current | Proposed |
|---|---:|---:|
| Pack-only player: zone 6 gate / income at 60 min | 0:48 / 6,971/s | 20:26 / 987/s |
| Hatch-only player: zone 6 gate / income at 60 min / 12 units | 0:52 / 38,435/s / 7:30 | 31:16 / 510/s / 7:30 |
| Zone 1 / 2 / 3 maxed (5+ packs) | 6:41 / - / - | 7:42 / 29:12 / 48:45 |

The current pack-only and hatch-only incomes are also high only because those players reach the same rebirth-training loop; the loop, not the pack or hatch numbers, sets the current 60-minute income.

## 8. Playtest watchlist - 10 numbers

| # | Number to watch | v27 snapshot (model) | Proposed target | Why it matters |
|---:|---|---|---|---|
| 1 | Time to first hatch (unit 1) | 1:22 | under 3:00 (model 1:22) | Core steal-and-hatch loop must beat the 3-minute first-session rule. |
| 2 | First pack income (p1 pack) | 351/s | 30-40/s (model 34/s) | One free pack must not buy the first treadmill levels and three zones. |
| 3 | Time to first treadmill level | 0:52 | 2:00-4:00 (model 2:59) | First Speed purchase should need a few pack and hatch runs. |
| 4 | Time to zone 2 gate (100 Speed) | 0:52 | 6:00-9:00 (model 7:12) | First wall: checks L1..L3 cost against income at 5-9 minutes. |
| 5 | First big upgrade (Editor or Shelf 5) | 9:56, after treadmill L25 | 8:00-12:00 (model Editor 9:02, Shelf 5 11:42) | The 8-12 minute milestone: one purchase must visibly change income. |
| 6 | Time to 12 units in the plot | not reached by the loop player (9 units; hatch-only 7:30) | 14:00-20:00 (model 15:46) | The plot should fill through the hour; check units 13+ still pay while hidden. |
| 7 | Time to Mythic zone (zone 6, 500 Speed) | 0:52 | 19:00-24:00 (model 21:28) | Last zone should be a mid-session goal, not a first-minute side effect. |
| 8 | First rebirth time / rebirths in 60 min | 0:52 / 211 | 30:00-40:00 / 1-4 (model 34:00 / 1.9) | Prestige inside the hour; check +25% additive and that Speed must be re-earned. |
| 9 | Pure training time, level 0, to 500 Speed | 4:10 (0:19 at L25) | 30:00+ (model 41:40; 23:49 at L25) | Holding E must never beat stealing; the treadmill is a top-up. |
| 10 | Income at 60 minutes (card / unit / helper) | 61,431/s, mult 53.8x | 800-1,200/s (model 989/s: 585 / 174 / 200) | Total growth should be ~25-30x in the hour, not 50x from rebirth spam. |

## 9. Reproduce

```bash
python3 balance/economy_model.py        # prints the tables above and rewrites balance/BALANCE.xlsx (~50 s)
cd devtools && ./verify.sh              # place inspect + all Lune tests (incl. balance_tests) + Selene
```

Notes and limits:

- The model is deterministic per seed, and every number in this doc and in the workbook comes from it. The player is one policy, not a population study; it presses Rebirth as soon as Speed allows, which is what makes the current loop show up.
- Travel is straight-line (no pathing around the corridor walls) and guardians are ignored, so all run times are lower bounds; both columns use the same times.
- Pack shapes, buried odds and gate positions are not in `BalanceConfig.lua` (they live in `CardData` / `GameConfig.GateZ`); problem 9 recommends a later data pass on p4/p5 pack shapes and problem 10 a HUD hint for hidden units.
- `Place1.rbxl` is unchanged by the balance config (`git diff origin/main --stat` shows no place file); `BalanceConfig.lua` is data only for this sheet, and the live game reads `GameConfig`, whose values match the Proposed column.
