# Exploit and Fair Play Audit — 0.68.0 (Roblox v61)

Read-only audit of the live 0.67.0 (Roblox v60) build, then five server-authority fixes applied to
`Place1.rbxl` and published as 0.68.0 (Roblox v61). Every number, price, income, Speed value,
hatch timing and look is unchanged. No new asset uploads, no Robux items, coins only, and the
experience stays not public.

- Source audit target: `devtools/extracted/` at 0.67.0 (commit `e476cff`), `Place1.rbxl` sha
  `54abb635cc1c369b7064bab830dfeda6ed2626450fd028431068271c728bf2c6`.
- Fix staging: `devtools/fairplayv68/apply_fairplayv68.luau` (dry run by default, `--apply` writes
  `Place1.rbxl`, re-run reports "no changes").
- Tests: `devtools/tests/fairplayv68_tests.luau` (15 tests: 6 failing-first on the 0.67.0 source,
  9 regression guards). Pre-apply: 9 passed, 6 failed. Post-apply: 15 passed, 0 failed.
- `devtools/verify.sh` ends `OVERALL: PASS` with the `perf-budget` check still passing.

## What was read

- All 21 client-callable remotes in `ReplicatedStorage.NetGuard` (schema + token bucket) and
  every handler in `ServerScriptService.GameServer`, `ServerScriptService.HatchServer`,
  `ServerScriptService.TreadmillServer` and `ServerScriptService.MovementGuard`.
- Every other player-triggerable path: `ProximityPrompt.Triggered` (`TakePack` pedestal prompt,
  `TreadmillUpgradePrompt`), `ClickDetector.MouseClick` (plot pad `OpenPack`), the plot
  `SpeedRing` / `HelperRing` step-in loops, the helper ring click, and the client call sites in
  `HudClient`, `HatchClient`, `TreadmillClient`, `MovementClient`, `PropClient`, `FirstHelpClient`.
- Shared logic: `GameLogic`, `SaveLogic`, `DailyLogic`, `TrailsLogic`, `SummonsLogic`,
  `NetGuard`, `HatchMath`, `PackRoller`, `PlotMachineLogic`, `MovementMath`, `SocialLogic`,
  `CardData`, `GameConfig`.
- All 23 saved fields in `SaveLogic.Fields`, the session lock / load / save / leave / shutdown
  path in `GameServer`, and every server-written player attribute.

## 1. Remote audit (all 21 client-callable remotes)

"Sets it now" = what owns the result on the server in 0.67.0. "Trusts client" = does the server
take a balance, price, result or position from the client message.

| Remote | Client sends | Handler | Who sets it now (0.67.0) | Trusts client? | Worst a cheater can do (0.67.0) |
| --- | --- | --- | --- | --- | --- |
| `GetState` | nothing | GameServer 1151 | Server builds state from own `playerData` | No | Read own state only (rate limited) |
| `TakePack` | pack id `p1..p6` | GameServer 1192 -> `takePack` | Server checks pedestal `Available`, not carrying, `(hrp - ped) <= REACH_DISTANCE`; server sets `CarryingPackId` and "steal" daily event | No (server position, server state) | Take a pack only while standing at a stocked pedestal, one at a time |
| `OpenPack` | nothing | GameServer 1199 -> `openPackAtPlot(player, data.plot)` | Server checks own plot, standing on the pad, owned carried pack or saved `carriedCard`; `grantPack` rolls cards on the server; 200 carried cap | No | Open one owned pack at a time on own pad |
| `BuyUpgrade` | upgrade name enum | GameServer 1210 -> `buyUpgrade` | Server price `GameLogic.upgradeCost(name, level)`, server coins/level, level cap | No (name only) | Buy an upgrade at its listed price when affordable |
| `Rebirth` | nothing | GameServer 1220 -> `doRebirth` | Server Speed gate `data.speed >= 1,000`; **no location check in 0.67.0** | Speed: no. **Location: not checked** | **HOLE H2**: rebirth from any zone / far from the Rebirth Altar |
| `BuyHelper` | tier `1..3` | GameServer 1226 -> `buyHelper` | Server price `GameLogic.helperUpgradeCost(data, tier)` (cumulative), server coins; **no location check in 0.67.0** | Coins: no. **Location: not checked** | **HOLE H4**: hire/upgrade a helper from anywhere without reaching the Helper Station ring |
| `SetAudioSettings` | mute bool + 4 volumes | GameServer 1281 | Own audio fields only, each clamped `0..1`; saved | No | Change own volume only |
| `SetSlowMode` | bool | GameServer 1309 | Own `slowMode` field only; saved | No | Toggle own graphics only (walk speed unchanged) |
| `StealCard` | hold/let go bool | HatchServer 752 | Server checks range, `Puller`, `Available`; server 2.5 s pull timer, server rarity/card roll (`HatchMath.rollRarity(pack.odds, math.random())`), server sets `CarryingCardId`, restock timer | No (bool only) | Pull a buried card at its range; no card id or result is sent |
| `PlaceCard` | position (Vector3, axes <= 10000) | HatchServer 827 | Server checks own plot, standing on own plot, card from hand/`carriedCard`; `HatchMath.clampToPlot`; server 30 s timer -> `grantHatchUnit` (rank, uid, 200 cap) | Position clamped to own plot; no card/unit from client | Place an owned card inside own plot only |
| `SetUnitHidden` | uid int, hidden bool | HatchServer 2094 | `GameLogic.findUnitIndex(data.units, uid)` in own list | No (uid only) | Hide/show one own unit |
| `SellUnit` | uid int | HatchServer 2133 | `findUnitIndex(data.units, uid)` in own list, `canSellUnit` refuses the last copy, value `unitSellValue(record)` from the server record | No (uid only) | Sell one own duplicate unit for its server value |
| `TrainTreadmill` | hold/let go bool | TreadmillServer 220 | Server checks own plot treadmill, `deckStanding` on start **and each 20 Hz tick**, progress from server `dt / TrainSeconds`, gain `GameLogic.treadmillTrainGain(data)` | No (bool only) | Train Speed only while standing on own deck |
| `UpgradeTreadmill` | nothing | TreadmillServer 265 -> `upgradeTreadmill` | Server cost `GameLogic.treadmillCost(level)`, server coins/level; **no location check in 0.67.0** | Coins: no. **Location: not checked** | **HOLE H3**: buy treadmill levels from anywhere (remote), and the `TreadmillUpgradePrompt` path had no NetGuard token |
| `Dodge` | nothing | MovementGuard | Server cooldown `MovementMath.DodgeCooldown - 0.05`, alive check, server stamps `DodgeIFrameStart` | No | Dodge at the server rate only |
| `UnitPreview` | card id string <= 32 | HatchServer | Preview model only; no coins, units or save change | No | Preview a card model |
| `GuideAction` | `show` / `skip` | GameServer 1326 | Own guide flags only | No | Skip own guide |
| `ClaimDaily` | slot `1..3` | GameServer 1159 -> `DailyLogic.claimGoal(data.daily, os.time(), slot)` | Server daily record only: needs `progress[kind] >= target` (from server `recordEvent`), one claim per slot per day, server payout + streak bonus | No | Claim a completed goal once per day |
| `GetLeaderboard` | nothing | GameServer 2961 | Read-only copy of the server board (`SocialLogic.sortEntries`) | No | Read the board; no submit remote exists |
| `TrailAction` | `buy`/`equip` + trail id enum | GameServer 1235 | `TrailsLogic.buy(current, id, data.coins)` (server price/balance) and `TrailsLogic.equip(current, id)` (owned only) | No | Buy/equip own trail at listed price |
| `SummonAction` | `buy`/`call` + summon id enum | GameServer 2522 | `SummonsLogic.buy(owned, id, data.coins)`; `canCall(currentRt, id, owned, now)` -> owned, none active, cooldown; `beginCall` reserves 20 s + 60 s before yield; **runtime cooldown lost on leave in 0.67.0** | No. **Cooldown persistence: missing** | **HOLE H1**: call, leave/rejoin or hop servers, call again with no 60 s wait |

## 2. Prompt and click paths (not remotes)

| Path | Trigger | Server check (0.67.0) | Verdict |
| --- | --- | --- | --- |
| Pedestal `ProximityPrompt` (`TakePack`) | engine `Triggered` | `takePack`: distance `REACH_DISTANCE`, `Available`, not carrying. **No NetGuard token in 0.67.0** | **HOLE H5**: prompt path not rate limited (spam only, no gain) |
| `TreadmillUpgradePrompt` | engine `Triggered` | `upgradeTreadmill`: server coins; **no NetGuard and no location check in 0.67.0** | **HOLE H3** |
| Plot pad `ClickDetector` (`OpenPack`) | `MouseClick` clicks pad i | `openPackAtPlot(player, i)` checks `data.plot == i`, standing on pad, owned pack | Safe (own plot only) |
| Plot `SpeedRing` step-in | server 20 Hz loop | `standingInRing` server position check; one upgrade per step-in; calls `upgradeTreadmill` | Safe |
| Plot `HelperRing` step-in | server 10 Hz loop | `insideRing` server position check; `buyHelper(player, nextTier)`; cumulative price | Safe |
| `RebirthAltarPrompt` | client opens HUD panel; HUD confirm calls `Rebirth:InvokeServer()` | Only the Speed gate on the server in 0.67.0 | **HOLE H2** |
| `UpgradeBoardPrompt`, `HelperStandPrompt` | HUD panel only | Panel opens; the buy goes through the remotes above | Covered by H3 / H4 |

## 3. Attributes and save fields a client can write

- **Roblox rule:** attribute changes made on a client never replicate to the server. Every
  gameplay attribute is set by the server: `CarryingPackId`, `CarryingCardId`,
  `CarryingCardRarity`, `PlotIndex`, `PackFullNotice`, `DodgeIFrameStart`, `TreadmillTraining`,
  `TreadmillProgress` (player) and `Available`, `Puller`, `PullProgress`, `Training`,
  `TrainProgress`, `TrainRate`, `TrainerUserId`, `Level`, `HasOwner`, `NextCost`, `NextGain`,
  `Lid`, `PackId` (map parts). The client reads them for display and sends **asks** only.
- **Character position** is client-owned physics in Roblox. Every distance check reads the
  character root position the server has; a teleport or speed exploit changes that position.
  This audit does not close that (see "Not closed").
- **Save load on join** (`GameServer.loadData` -> `SaveLogic.sanitize`): only the server writes
  DataStore (`UpdateAsync` with a session lock, job id + session id). A client never sends a
  save field. Load sanitizes every field (numbers clamped: coins <= 1e15, speed <= 1e9,
  rebirths <= 1e6, cards <= 1e6 copies, units <= 200, carried <= 200, treadmill <= 25,
  helper tier 0..3; unknown fields dropped; `carriedCard` only real card ids; `daily`, `trails`,
  `summons` re-sanitized). A record locked by another server or unreadable gives a fresh profile
  and that session refuses every save, so a bad load never overwrites a good save. Leader stats
  are set from the sanitized profile. **Trusts client: no.**

| Saved field | Written by (server only) | Notes |
| --- | --- | --- |
| `coins`, `speed`, `rebirths` | income tick, sell, daily claim, purchases, training, rebirth | Server clauses; client never sends an amount |
| `cards`, `packsOpened`, `carried`, `carriedCard`, `units`, `nextUnitUid` | `grantPack`, `securePack`, `completePull`, `grantHatchUnit`, `sellUnit`, `setUnitHidden` | 200 carried cap; 200 unit cap; server rolls and uids |
| `upgrades`, `helpers`, `treadmillLevel`, `plot` | `buyUpgrade`, `buyHelper`, `upgradeTreadmill`, `assignPlayerPlot` | Prices/levels from server tables; plot from `GameLogic.assignPlot` |
| `daily` | `DailyLogic` from join, `recordEvent` (server events only), `claimGoal` | Claim needs server `progress[kind] >= target` |
| `trails` | `TrailsLogic.buy` / `equip` | Equip requires owned; unowned equip dropped on load |
| `summons` | `SummonsLogic.buy`; 0.68.0 adds future cooldown ends | Owned ids sanitized; runtime active window never saved |
| `audioMuted`, `audioVolume`, `audioMusicVolume`, `audioEffectsVolume`, `audioAmbienceVolume`, `slowMode`, `guided` | settings remotes, guide action | Own preferences only; walk speed unaffected |

## 4. Server-only flows checked

| Flow | Who sets it now | Trusts client? | Worst a cheater can do |
| --- | --- | --- | --- |
| Income tick (1 Hz) | Server computes `GameLogic.incomePerSecond(data)` from own units/cards/helpers/rebirths and `recordEvent("earn")` | No | Nothing: no remote sends an income or amount |
| Treadmill training Speed | Server 20 Hz timer, `dt / TrainSeconds`, `treadmillTrainGain(data)`, deck + trainer re-checked each tick | No | Stand on own deck only |
| Hatch and pack pulls | `completePull` server roll, `startHatch` server 30 s timer, `grantHatchUnit` server rank/uid | No | Normal hatch timing only |
| Pack secure and 200 carried cap | `securePack` at `Z >= SafeZoneZ`, `#data.carried >= MaxCarriedPacks` refused | No | Up to 200 carried packs |
| Unit sell and hide | `findUnitIndex(own units, uid)`, `canSellUnit` last-copy rule, `unitSellValue(record)` | No | Sell own duplicates only |
| Plot machine buy/upgrade | Server prices; location was missing (H2-H4) | **Location only** | **Fixed in 0.68.0** |
| Leaderboard submission | `writeLeaderboardScore(player, data)` from `SocialLogic.clampIncome(GameLogic.incomePerSecond(data))`; `GetLeaderboard` read-only; name from moderated `DisplayName` | No | Nothing: no client write; board can only show the server income |
| Save load on join | Server DataStore with session lock, sanitize, wipe guard, failed-load no-save | No | Nothing from the client |
| Daily goal progress and CLAIM | `recordEvent` called only by server events; `claimGoal` checks server progress and one claim per slot/day | No | Claim each completed goal once per day |
| Rebirth | Speed gate + (0.68.0) altar reach on server | Speed: no; location was missing | **Fixed in 0.68.0 (H2)** |

## 5. Holes found and closed in 0.68.0

| # | Hole | Risk | Fix | Test name (`devtools/tests/fairplayv68_tests.luau`) |
| --- | --- | --- | --- | --- |
| H1 | **Summon cooldown lost on leave/rejoin.** `summonRuntime[player]` was memory-only and cleared on leave; the save kept only owned ids. | Cooldown bypass: call (20 s active, 60 s cooldown), leave or hop servers, call again at once. Summon distraction can be chained with no wait. | `SummonsLogic.savedState(owned, runtime, now)` writes only future cooldown ends (clamped to `now + CooldownSeconds`) into the existing `summons` save field; `sanitizeState` keeps clean cooldown ends; `SummonsLogic.runtimeFromSaved(saved, now)` restores them on join (never the active window). `GameServer.profileSnapshot` is used by `saveData`, the leave save and the shutdown save; join writes `summonRuntime[player] = runtimeFromSaved(...)`. | `fairplay v68: summon cooldown survives a rejoin (cooldown bypass closed)`; `fairplay v68: save snapshot keeps future cooldown ends only, never the active window` |
| H2 | **Rebirth had no altar location check.** `doRebirth` checked only `data.speed >= 1,000`; `Rebirth:InvokeServer()` worked from any zone. | Cheater rebirts from anywhere, skipping the Rebirth Altar and the trip back to the Safe Zone. | `GameLogic.Reach.RebirthAltar = 12` and `GameLogic.withinReach(...)` (server character root vs `MapAdditions.RebirthAltar.CrystalOrb`); `doRebirth` rejects with "Stand at the Rebirth Altar to rebirth." outside 12 studs or 12 studs of height. | `fairplay v68: rebirth requires the character at the Rebirth Altar` |
| H3 | **Treadmill upgrade had no location check.** `UpgradeTreadmill` remote and `TreadmillUpgradePrompt.Triggered` never checked the player was at their own plot treadmill; the prompt path also skipped NetGuard. | Cheater buys treadmill levels from across the map; prompt can be spammed without the remote rate limit. | `TreadmillServer.atOwnTreadmill(player, data)` compares the character root with the own plot `TreadmillDeck` (or Belt / DeckFrame) at `GameLogic.Reach.PlotMachine = 14`; `upgradeTreadmill(player, fromRing)` refuses a far ask; the server's own `SpeedRing` step-in passes `fromRing = true` (its position check already ran); the prompt handler now calls `NetGuard.check(player, "UpgradeTreadmill")`. | `fairplay v68: treadmill upgrade requires the owner at their plot treadmill` |
| H4 | **Helper hire/upgrade had no location check.** `BuyHelper` remote was usable from anywhere. | Cheater hires/upgrades the helper without going to the plot Helper ring/station. | `buyHelper` compares the character root with the own plot `HelperRing` glow at `GameLogic.Reach.PlotMachine = 14`; refuses with "Stand at your Helper Station to hire or upgrade a helper." | `fairplay v68: helper hire requires the owner at their Helper ring` |
| H5 | **Pack-take prompt had no rate limit.** `ProximityPrompt.Triggered` called `takePack` without a NetGuard token while the remote spent one. | Spam of `takePack` (state checks still blocked any gain; rejected calls/notify noise only). | Prompt handler calls `NetGuard.check(player, "TakePack", packId)` before `takePack`. | `fairplay v68: pack-take prompt spends the same NetGuard token as the remote` |

Holes found: **5**. Closed: **5**. All 5 failing-first tests fail on the 0.67.0 source (6 failures
because H1 has two tests) and pass on 0.68.0.

### Not closed (and why)

> Follow-up 0.74.0: all three items below are now closed or bounded with tests; see
> `docs/FAIRPLAY_V74.md`.

- **Client-owned character position (teleport / speed exploit).** Every reach check (altar, plot
  treadmill, Helper ring, pedestal, buried card, pad, gates) uses the character root position on
  the server. A teleport exploit moves that root, so the checks cannot stop a teleport into range.
  Closing it needs server-side movement ownership or an anti-teleport monitor (velocity/step
  history), which changes how movement feels and is out of scope for this audit. The checks still
  stop every remote/prompt ask from a normal character standing away from the part.
- **Leaderboard writes use `SetAsync` (not `UpdateAsync`).** A server crash between reads could
  overwrite a newer score with an older one, but a client cannot write or submit a score; the
  value is always the server's own `incomePerSecond`. Not a client-writable hole; left as is.
- **`workspace:GetServerTimeNow()` clock skew across servers.** Saved cooldown ends are absolute
  server times; a small clock difference between servers can shorten or lengthen the remaining
  cooldown by that difference. Remaining time is clamped to at most `CooldownSeconds`, so a bad
  record can never create a longer lock or a permanently locked summon. Judged acceptable.

### Already closed before 0.68.0 (regression guards kept)

These were already server-authoritative in 0.67.0. Their tests pass on both the 0.67.0 and 0.68.0
sources and stay in the same test file as guards:

| Checked | Test name |
| --- | --- |
| No remote carries coins or Speed; every price comes from a server table; negative/NaN gains ignored | `fairplay v68 guard: no remote carries coins or Speed; every price is a server table` |
| Daily claim needs server progress, pays once, rejects a repeat and a slot outside 1..3 | `fairplay v68 guard: a daily claim needs server progress and pays once` |
| Sell of a unit not owned or the last copy is rejected; value from the server record | `fairplay v68 guard: sell of a unit not owned or the last copy is rejected` |
| Trail equipped but not bought is rejected and dropped on load | `fairplay v68 guard: a trail equipped but not bought is rejected and dropped on load` |
| Summon not bought cannot be called; second call while one is active is rejected | `fairplay v68 guard: a summon not bought cannot be called` |
| 200 carried packs cap and 200 unit cap | `fairplay v68 guard: carried packs and units cap at 200` |
| Hatching and pack pulls are server rolls; no client card id | `fairplay v68 guard: hatching and pack pulls are server rolls with no client card id` |
| Leaderboard score comes only from server income; no submit remote | `fairplay v68 guard: leaderboard score is only written from server income` |
| Save load clamps out-of-range values from the record and drops unknown fields | `fairplay v68 guard: save load clamps out-of-range values from the record` |

Note: two 0.53.0 summons tests (`devtools/tests/summonsv53_tests.luau`) pinned the old rule
"runtime cooldowns are not saved / free after leave". 0.68.0 changes that rule to close H1, and
those two tests were updated to the new rule (cooldown saved and still active after rejoin); no
assertion was weakened.

## 6. Verification

- `lune run tests/fairplayv68_tests.luau` before apply (0.67.0 source): 9 passed, 6 failed.
- `lune run fairplayv68/apply_fairplayv68.luau --apply` (5 scripts written) then
  `lune run extract_scripts.luau`: `fairplayv68_tests.luau` 15 passed, 0 failed.
- `devtools/verify.sh`: `OVERALL: PASS`, perf-budget check passes, 721 Lune tests
  (706 + 15).
- Published as Roblox v61; whitelist sync keeps `.env`, `bin/` and temporary workflows out of main.
