# Daily Goals and Comeback Gift (0.46.0, Roblox v46)

Free reason to return on day two. No Robux, no paid items, no purchasable streak or goal.
Rules live in one pure module, `ReplicatedStorage.DailyLogic`, and are covered by `devtools/tests/dailyv46_tests.luau`.

## 1. Day boundary (UTC)

A day starts at 00:00 UTC and ends at 23:59:59 UTC. The day index is `floor(unixSeconds / 86400)`.
UTC is used so every server and every player sees the same goal set and the same reset moment,
with no daylight-saving or timezone-clock bugs. The DAILY panel shows the time until reset.
All rules take `now` (unix seconds) as a parameter, so tests use a fake clock.

## 2. Goal sets and rotation

Every player gets the same three goals on a day. The set is picked by `dayIndex % 6`
from a fixed table in `DailyLogic.GoalSets`, so it is stable within a day and rotates each day.
Zone names come from `GameConfig.ZoneNames` (p1 Newsstand Alley, p2 Bookstore Row,
p3 Print House, p4 Webtoon Studio, p5 Archive Tower, p6 Finale Spire).

| Set | Goal 1 | Goal 2 | Goal 3 |
|---|---|---|---|
| 0 | Hatch 3 units (200) | Earn $300 from income (150) | Steal a pack from Newsstand Alley (150) |
| 1 | Hatch 3 units (200) | Run 1 treadmill level (250) | Earn $400 from income (180) |
| 2 | Steal a pack from Bookstore Row (150) | Run 1 treadmill level (250) | Earn $500 from income (200) |
| 3 | Hatch 4 units (250) | Steal a pack from Print House (180) | Earn $600 from income (220) |
| 4 | Run 1 treadmill level (250) | Steal a pack from Webtoon Studio (200) | Earn $700 from income (240) |
| 5 | Hatch 4 units (250) | Run 1 treadmill level (250) | Steal a pack from Archive Tower (220) |

All coin values above are coins. Daily total is 500 to 720 coins. For scale, treadmill level 1
costs 170 coins and the first Speed gate (level 3) costs 1,060 coins since 0.62.0 (`docs/LAUNCH_PLAN.md`,
`docs/PACING_V62.md`), so a full daily set stays under the first gate and does not bend the income curve.

## 3. Progress (server events only)

The client never sends progress. The server counts real game events and stores counters per goal kind
for the current day:

- `hatch`: +1 when HatchServer finishes a hatch (`spawnUnit` succeeds and the unit is added).
- `steal`: +1 when `GameServer.takePack` succeeds with the pack id of the goal's named zone (for example `p1`). Other zones do not count that day.
- `earn`: +1 coin for each coin the income tick pays (`GameLogic.incomePerSecond`), including units and helpers. Claim rewards, the comeback gift and unit sales do not count.
- `treadmill`: +1 when TreadmillServer upgrades the treadmill one level (`upgradeTreadmill` succeeds).

Progress is capped at the goal target. Progress resets when the day index changes.

## 4. Claim and streak

- Each goal has a CLAIM button. `ClaimDaily(goalIndex)` is a NetGuard-guarded RemoteFunction: `goalIndex` is 1, 2 or 3.
- A claim pays only when the goal is complete and not yet claimed today. A repeated claim returns `Already claimed.` and pays nothing.
- Claiming pays the goal reward. The coins are added on the server; the client gets one small feel moment: coin pop on the cash label, a short HUD banner, and the existing `coin` UI sound id. No new audio upload.
- When all three goals of the day are claimed, `daily.lastDone = today` and `daily.streak` goes up by one. If yesterday was also completed, the streak continues; otherwise the new streak is 1.

### Streak bonus table

| Completed days in a row | Extra bonus (coins) |
|---|---|
| 3 | 300 |
| 7 | 700 |

The bonus is paid once when the streak reaches 3 or 7 on that day's third claim. It is never sold and never bought.
A missed day resets the streak to 0 quietly on the next day. There is no penalty, no lost coins and no shaming message.
The panel shows seven marks; filled marks = `min(streak, 7)`.

## 5. Comeback gift

- On join, the server compares `now` with `daily.lastSeen` (unix seconds, written on join and on leave).
- If the player has a saved `lastSeen > 0` and has been away for 2 days or more (172,800 seconds), the server pays 300 coins once for this return and shows one welcome-back card on join.
- The card has the gift amount and one line: "Daily Goals are here: three small goals each day, plus a streak bonus at day 3 and day 7."
- `lastSeen` is set to `now` on the same join, so a rejoin right after gets nothing. Returning after another 2+ days away earns one gift again; gifts never stack. A fresh player or an absence under 2 days gets no gift.
- The gift is paid on the server and saved with `reason = "daily_join"`. It never counts toward the `earn` goal.

## 6. Exact save fields

One new top-level field in the existing save (`SaveLogic.Fields`, DataStore `ManhwaPackPlayers_v1`, key `u_<UserId>`):

`daily = { day, progress, claimed, streak, lastDone, lastSeen, giftAt }`

| Field | Type | Meaning / clamp |
|---|---|---|
| `day` | int | UTC day index of `progress` and `claimed`; 0 = never rolled over. 0..10000000 |
| `progress` | table | `{ hatch, steal, earn, treadmill }`, each number 0..1000000, default 0 |
| `claimed` | table | three booleans `[1..3]` for today's goal slots, default false |
| `streak` | int | current completed-day streak, 0..100000 |
| `lastDone` | int | UTC day index when all 3 goals were last claimed; 0 = never |
| `lastSeen` | int | unix seconds of last join or leave; 0 = fresh save |
| `giftAt` | int | unix seconds of the last comeback gift; 0 = none |

Old saves without `daily` load with a clean default (`day = 0, lastSeen = 0`) and are upgraded on the next join.
The DataStore name, key format, session lock and save budget logic are unchanged.

## 7. HUD (0.46.0)

- One DAILY button in the action grid next to UNITS (order: PACK, UNITS, DAILY, INV, SHOP, INDEX, REBIRTH). Portrait uses 4 x 2, landscape uses one row of 7. A small green dot shows while at least one goal is complete and unclaimed.
- DAILY panel: title DAILY GOALS, streak card with 7 marks and next bonus, three goal rows with label, progress bar, progress text and CLAIM button, reset time. Built with `GuiTheme` glass surfaces and the system-window shell; CLAIM buttons meet the 44 px tap target; scanlines hide under SLOW MODE through the shared `addSystemScanlines` list.
- Welcome-back card and claim banner are `glassCard` surfaces, so they use `GuiTheme` and hide scanlines under SLOW MODE too. No new per-frame loop is added.

## 8. States checked

| Case | Result |
|---|---|
| Fresh player | today's goals at 0, streak 0, no comeback card; `lastSeen` set on join |
| Rejoin same day | progress, claimed flags and dot survive; no second claim payout; no comeback card |
| Return after one missed day | streak resets to 0 quietly, today's goals fresh, no shaming text, no comeback card |
| Absent 2+ days | same quiet streak reset plus one 300 coin gift and one welcome-back card; no gift on the next join |
