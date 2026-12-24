# Economy Pacing Simulation (0.62.0)

This stage simulates how the steal-and-hatch loop plays for a normal new player and reports
the pacing. It does not change the GUI or add art. The simulation is
`devtools/pacing_sim.mjs` (plain Node, no new dependency). Run it from `devtools/`:

```sh
node pacing_sim.mjs                 # timing tables and flags
PACING_TRACE=1 node pacing_sim.mjs  # also prints a 5-minute trace for seed 1
```

All numbers below come from that script. Every assumption is a visible constant at the top of
the file, so any of them can be changed and the model rerun.

## Assumptions

- **Session:** 5 active minutes every 20 minutes (5 on, 15 off). The sim runs 120 active minutes
  (2 hours of play, 8 hours of wall time). Times are active play time; wall time in brackets adds
  the idle gaps.
- **Loop:** the player steals one buried pack, carries it home, places it on the plot and waits
  for the 30 s hatch. One pull takes 2.5 s. A new pull cannot start while a placed card is
  hatching (the 0.61.0 rule). The player picks the highest zone that current Speed opens and
  moves at sprint speed (24 studs/s, carry slow 20%) for the fast player, or walk speed
  (16 studs/s) for the patient player. Buried pack and plot positions are read from the place.
- **Pack odds and units:** each buried pack rolls one card from that zone's `CardData` odds and
  card pool. Units use live card income (Common 1, Rare 1.5, Epic 3, Legendary 7, Mythic 15),
  rank multipliers (1 / 1.2 / 1.45 / 1.75 / 2.1, rank cap 5) and the rule that a duplicate raises
  the rank of all copies of that card. The player keeps one unit per card and sells every extra
  copy at once for the live sell value (25% of income x 40: 10 / 15 / 30 / 70 / 150).
- **Purchases:** the player buys the cheapest useful thing first, at the plot, between trips:
  Grip levels (150 x 2^level, up to 4), Intern (1,000), the first trail (Dust Runner, 2,500),
  the first summon (Teenage Mercenary, 5,000), Speed ring treadmill levels, then Editor (+14,000
  upgrade) and Producer (+45,000 upgrade). Shelf and Luck are not bought because they only
  affect pack-stand card packs, which this loop does not open. The treadmill training upgrade is
  not bought and the player never holds TRAIN to train; Speed comes from ring levels only.
- **Speed and rebirth:** Speed gates are 0 / 100 / 200 / 300 / 400 / 500. Ring levels add Speed
  at once using the live gain curve (`L^2 + 10L + 20`). At 1,000 Speed the player rebirths at
  once: Speed, coins and upgrades reset; units, helpers, trails, summons and treadmill level
  stay; income gets +25% additive per rebirth.
- **Daily goals:** live daily sets and streak bonuses. Only goals this loop can finish are
  claimed (hatch, earn, treadmill); the "steal from a zone stand" goals need a pack-stand pack,
  so the all-three streak bonus is not reached in this model.
- **Not modeled:** guardian catches (every pull lands), pack-stand card packs (free packs from
  the zone stands), Shelf/Luck, treadmill training, the 12 visible model cap (it does not change
  income; all 200 saved units pay), and the 200 carried-pack cap (this loop carries one card at
  a time).
- **Runs:** 40 seeded runs (seeds 1 to 40); the table shows the median run. Fast = sprints every
  trip; patient = walks every trip. Both use the same purchase and hatch rules.

## Targets and the 2x flag rule

Intended feel from the brief: first unit in the first 2 minutes, first Speed gate inside
10 minutes, first rebirth inside about an hour of active play, and no step that stalls for more
than 15 active minutes with nothing to buy. A step is flagged when it is more than 2x off its
target in either direction: first unit over 4:00 or under 1:00; first Speed gate over 20:00 or
under 5:00; first rebirth over 120:00 or under 30:00; stall over 15:00.

## Before: 0.61.0 curve (`2,200 + 1,400 x (L + 1)^2`)

Medians of 40 runs. Active time, with wall time in brackets.

| Milestone | Fast (sprints) | Patient (walks) | Target |
| --- | ---: | ---: | --- |
| First unit | 1:07 | 1:24 | under 2:00 |
| Income 10/s | 16:11 (61:11) | 20:04 (80:04) | - |
| Speed 100 (Zone 2) | 57:54 (222:54) | 62:22 (242:22) | under 10:00 |
| Speed 300 | 85:34 (340:34) | 91:10 (361:10) | - |
| First trail | 15:51 (60:51) | 17:48 (62:48) | - |
| First summon | 27:13 (102:13) | 29:58 (104:58) | - |
| First rebirth (1,000 Speed) | not reached in 2 h | not reached in 2 h | about 60:00 |
| Second rebirth | not reached | not reached | - |
| Longest stall with nothing to buy | 32:31 | 29:03 | under 15:00 |

State at 120 active minutes: fast income 117.6/s (units 87.6), 0 rebirths, treadmill L7,
Speed 560, helper Producer, 27 units held, 91 hatches, 63 duplicates sold. Patient income
96.5/s (units 66.5), 0 rebirths, treadmill L6, Speed 421, helper Producer, 22 units held,
73 hatches, 51 duplicates sold.

**Flags (before):**

- Fast: first Speed gate 57:54 is more than 2x over the 10:00 target. First rebirth is not
  reached (more than 2x over the 60:00 target). Stall 32:31 with nothing to buy is over the
  15:00 limit.
- Patient: first Speed gate 62:22 is more than 2x over the 10:00 target. First rebirth is not
  reached. Stall 29:03 with nothing to buy is over the 15:00 limit.
- First unit (1:07 / 1:24) is inside its range and is not flagged.

The cause is one curve: with hatch income alone (about 5/s at 5 minutes, 10/s at 16 minutes),
Speed 100 needs ring levels 1 to 3 costing 26,200 coins and rebirth needs level 10 costing
561,000 coins, so the hatch loop waits tens of minutes for each Speed level.

## What changed

Two live numbers in `GameConfig.Treadmill` (Speed ring only):

| Number | Before (0.61.0) | After (0.62.0) |
| --- | ---: | ---: |
| `Treadmill.CostBase` | 2200 | 120 |
| `Treadmill.CostQuad` | 1400 | 50 |

Cost from level L to L + 1 is now `120 + 50 x (L + 1)^2` coins:

| Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Cost before | 3,600 | 7,800 | 14,800 | 24,600 | 37,200 | 52,600 | 70,800 | 91,800 | 115,600 | 142,200 |
| Cost after | 170 | 320 | 570 | 920 | 1,370 | 1,920 | 2,570 | 3,320 | 4,170 | 5,120 |
| Speed gained | 31 | 44 | 59 | 76 | 95 | 116 | 139 | 164 | 191 | 220 |

Coins to the first Speed gate (level 3): 26,200 before, 1,060 after. Coins to 1,000 Speed
(level 10): 561,000 before, 20,450 after. Level 24 to 25: 877,200 before, 31,370 after.

Unchanged: Speed gains per level, gates 0 / 100 / 200 / 300 / 400 / 500, rebirth at 1,000 Speed
and +25% additive, card income, rank multipliers, sell values, helpers, treadmill training
rates, trails, summons, daily goals, hatch and pull timings, and the GUI.

## After: 0.62.0 curve (`120 + 50 x (L + 1)^2`)

Medians of 40 runs. Active time, with wall time in brackets.

| Milestone | Fast (sprints) | Patient (walks) | Target |
| --- | ---: | ---: | --- |
| First unit | 1:07 | 1:24 | under 2:00 |
| Income 10/s | 12:11 (42:11) | 15:20 (60:20) | - |
| Speed 100 (Zone 2) | 7:34 (22:34) | 9:07 (24:07) | under 10:00 |
| Speed 300 | 16:17 (61:17) | 19:09 (64:09) | - |
| First trail | 20:41 (80:41) | 23:54 (83:54) | - |
| First summon | 28:51 (103:51) | 34:07 (124:07) | - |
| First rebirth (1,000 Speed) | 30:53 (120:53) | 36:30 (141:30) | about 60:00 |
| Second rebirth | 39:50 (144:50) | 47:45 (182:45) | - |
| Longest stall with nothing to buy | 8:46 | 6:25 | under 15:00 |

State at 120 active minutes: fast income 301.8/s (units 98.8), 7 rebirths, treadmill L25,
Speed 0, helper Producer, 23.5 units held, 91 hatches, 67 duplicates sold. Patient income
278.8/s (units 90.5), 7 rebirths, treadmill L25, Speed 0, helper Producer, 22 units held,
66 hatches, 44.5 duplicates sold.

**Flags (after):** none for either player. First unit is inside the first 2 minutes and not
under 1:00; first Speed gate is inside 10 minutes for both players; first rebirth is inside
about an hour for both players (30:53 fast, 36:30 patient) and not under 30:00; the longest
stall with nothing to buy is 8:46 fast and 6:25 patient, under the 15:00 limit.

## Limits and watch items

- This model is the hatch loop only, as the brief defines it. A player who also opens free
  pack-stand card packs earns card income on top, so their real times will be faster than the
  table above. The model is a lower bound on income and does not include guardian catches or
  the training button, which would also change real times.
- The median run is shown; individual seeded runs vary with card rarity rolls. The fast player's
  first rebirth median (30:53) sits about a minute above the 30:00 "too fast" flag line, which
  is intended: rebirth should not arrive before half an hour of active play.
- With the cheaper curve the sim reaches treadmill level 25 and 7 rebirths by 120 active
  minutes (about 80 active minutes to level 25). The first two rebirths land at 30:53 / 39:50
  fast and 36:30 / 47:45 patient. After level 25 the model has no Speed source because it never
  trains, so rebirth stops there.
- Daily goals add a small early boost (350 coins on day set 1 for hatch 3 and earn 300). A full
  daily set is 500 to 720 coins and now stays under the first Speed gate cost of 1,060 coins;
  the old "under one treadmill level" scale is updated in `dailyv46_tests.luau`.
- Not tested in Studio: the sim is a headless model. The real 0.62.0 place change was checked by
  the full `devtools/verify.sh` gate and the live publish version, not by a phone playtest.

## Files

- `devtools/pacing_sim.mjs`: the simulation (assumptions at the top).
- `devtools/extracted/ReplicatedStorage.GameConfig.luau`, `devtools/tuning/GameConfig.luau`,
  `devtools/v55/ReplicatedStorage.GameConfig.luau`: new curve and version 0.62.0.
- `balance/BalanceConfig.lua` and `balance/BALANCE.md`: Proposed column and live note match the
  new curve; the 0.30.0 curve tables stay as the 0.30.0 model record.
- `docs/WIKI.md`, `docs/CONTROLS_GUIDE.md`, `docs/LAUNCH_DAY.md`, `docs/STORE_PAGE.md`,
  `docs/LAUNCH_PLAN.md`, `docs/DAILY_V46.md`: quote the new curve and version 0.62.0 (Roblox v57).
