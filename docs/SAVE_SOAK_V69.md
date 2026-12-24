# Save Soak and Rejoin Test — 0.69.0 (Roblox v62)

Every player system now writes to the save: units, coins, Speed, treadmill level, helpers, plot
machines, trails, summons, daily progress, rebirth count and summon cooldown ends. Nobody has
played the game yet, so `devtools/soakv69/soak_v69.luau` proves the saves hold by running the
game's real save and load code over hundreds of seeded sessions.

## 1. What the soak runs

The harness loads the real extracted modules from `devtools/extracted/` (never a copy):

- `SaveLogic` — schema, `defaults`, `sanitize`, session lock (`isLockedByOther`, `isMyLock`,
  `makeSessionId`), `shouldAcceptSave`, `wouldWipe`, `isUnreadableRecord`
- `GameLogic` — `sanitizeData`, income, upgrade/treadmill/helper costs and caps, helper tier,
  unit helpers, luck chance
- `DailyLogic` — `defaultState`, `sanitizeDaily`, `ensureDay`, `recordEvent`, `claimGoal`,
  `onJoin`, `onLeave`, UTC day index
- `TrailsLogic` — `buy`, `equip`, `sanitizeState`
- `SummonsLogic` — `buy`, `canCall`, `beginCall`, `finishCall`, `savedState`, `runtimeFromSaved`
- `PackRoller`, `HatchMath`, `CardData`, `GameConfig`

`GameServer`, `HatchServer` and `TreadmillServer` are Roblox scripts and cannot run headless, so
the soak mirrors only their DataStore glue, line for line: `loadData` (sanitize, unreadable guard,
lock check, wipe guard, lock write), `saveData` (`shouldAcceptSave`, sanitize, lock write),
`profileSnapshot` (clone live data, `SummonsLogic.savedState(data.summons, rt, now)` into
`summons`, `SaveLogic.sanitize`), `releaseSessionLock` and the two saves on leave/shutdown.
`devtools/tests/savev69_tests.luau` pins those source lines in `GameServer` and the same strings
in the soak, so the mirror cannot drift without a failing test. In the soak, `time` is an integer
clock that replaces `os.time()` / `workspace:GetServerTimeNow()`.

## 2. Scenario

- Fixed seed `690069` (one `math.randomseed` stream), fixed start time `1798070400`,
  user id `420001`, key `u_420001`, job id `soak-job`.
- Starts from a legal mid-game save: 30,000 coins, Speed 40, 1 rebirth, 2 copies of `p1-01`,
  3 units (one duplicate, one hidden), helper tier 1, 2 packs opened, 2 carried packs, plot 1,
  treadmill level 2, trail `dust` owned and equipped, guide shown.
- Each session: load (or a blocked load when a crashed lock is still fresh), then a random number
  of actions (3–18), random 60 s autosave chance, 6% early leave, 7% crash (no leave save, lock
  stays in the store), then a random gap to the next session (15% fast rejoin 5–120 s, else
  120–21600 s).
- Actions: income tick, secure a stolen pack, open a carried pack, pull a card, place a hatch,
  train on the treadmill, sell a unit, hide a unit, buy an upgrade, upgrade the treadmill, hire a
  helper, buy/equip a trail, call a summon, claim the daily, rebirth, change settings, advance to
  the next UTC midnight (rewind to `day+1 00:00:05` and re-check the daily reset).

## 3. Asserted on every save and load

- Shape (`checkShape`): all 23 `SaveLogic.Fields` present, no unknown keys, every field type and
  range valid, coins/Speed/rebirths non-negative and finite, carried packs ≤ 200, plot units ≤ 200,
  unique unit uids, `nextUnitUid` above the highest uid, summon cooldowns only for owned summons
  and each future end at most 60 s ahead.
- No field lost, no type changed: deep diff of live data vs snapshot vs raw stored record vs
  reloaded record vs a double load; the `sessionLock` envelope is the only extra stored key.
- No coin or unit duplication: coins and Speed only change by the authorised action delta and the
  reloaded value equals the stored value; every unit uid is unique and a reloaded save has the
  same units and counts; a save refused by the lock/wipe/unreadable rules leaves the store
  byte-identical.
- Treadmill and helper levels never drop, rebirth count only rises, the 200 carried cap holds.
- Summon cooldown never becomes a permanent lock: every stored cooldown end is at most `now+60`,
  and `runtimeFromSaved(stored, now+61)` has zero remaining cooldown and `canCall` true.
- Daily claim stays once per day across the simulated midnight rollover: `day` rolls to the next
  UTC day, progress and claims reset, and a second claim in the same day is refused.

## 4. Numbers (seed 690069)

Full run: `lune run soakv69/soak_v69.luau --sessions 400 --seed 690069 --log <path>`

| Measure | Value |
| --- | --- |
| Sessions | 400 |
| Loads | 396 loaded; 4 blocked by a fresh crashed lock (fresh profile, saves refused, store unchanged) |
| Saves | 758 accepted (367 leave, 391 autosave) + 4 refused leave saves in blocked sessions = 762 logged |
| Crashes (lock left in store) | 33 |
| Checks | 1,192,994 |
| Log lines | 1,195 (every LOAD, SAVE and CRASH, one line each) |
| Wall time | about 47 s |

Action counts over the 400 sessions: income 220, steal/secure 212, open pack 219, pull card 208,
place hatch 209, train 201, sell unit 222, hide unit 237, buy upgrade 217, upgrade treadmill 246,
hire helper 208, trail 184, summon 216, claim daily 222, rebirth 206, settings 223, midnight 449.

The full run is clean: `SAVE SOAK: PASS sessions=400 loads=396 loadsBlocked=4 saves=758 crashes=33 checks=1192994 seed=690069 inject=none`.

Gate run: `lune run soakv69/soak_v69.luau --sessions 40 --seed 690069 --quiet` — about 1.5 s, part of
the named `save-soak` check in `devtools/verify.sh` (with the fault-injection test, about 3.1 s).

## 5. Faults found and fixed

1. **`GameLogic.sanitizeData` was a stale second save builder.** It was a copy of the old sanitizer
   that did not know the newer saved fields: `daily`, `guided` and `carriedCard` were silently
   dropped (they were not in its default table, so the copy loop skipped them), and it had no
   200 carried-pack cap. Any load through it lost the daily streak/claims, the guide flag and the
   card in hand. Fixed by delegating to the one real builder:
   `GameLogic.sanitizeData(saved)` now returns `require(ReplicatedStorage:WaitForChild("SaveLogic")).sanitize(saved)`.
   Staged in `devtools/savev69/ReplicatedStorage.GameLogic.luau`, applied to `Place1.rbxl` with
   `devtools/savev69/apply_savev69.luau --apply` (with the 0.69.0 `GameConfig.Version`).
   Failing-first test: `v69 schema: GameLogic.sanitizeData agrees with SaveLogic.sanitize on a
   full profile` in `devtools/tests/savev69_tests.luau`. Before the fix (extracted 0.68.0
   sources): 3 passed, 1 failed. After the fix: 4 passed, 0 failed.
   No save field changed meaning, so no migration was needed. Existing tests that called
   `sanitizeData` or pinned its old source lines were updated to load `SaveLogic` and to pin the
   delegation.

No other save or load fault was found. The soak did not fail any invariant after the harness
itself was corrected (zero-income profiles needed the same `ensureDay` call the server's daily
actions make before a midnight rollover was checked).

## 6. Guards added

- `devtools/tests/savev69_tests.luau` (4 tests):
  1. `GameLogic.sanitizeData` equals `SaveLogic.sanitize` on a full profile and on 205 carried packs
     (failing-first test above).
  2. Schema guard: every `SaveLogic.Fields` entry is written by `defaults()` and by `sanitizeImpl`
     (direct, keyed or nested write); every `data.<field>` / `pdata.<field>` / `saved.<field>` /
     `doc.<field>` read in `GameServer`, `HatchServer`, `TreadmillServer`, `GameLogic` and
     `SaveLogic` is in `SaveLogic.Fields` (or is the `sessionLock` envelope, which the guard also
     requires the GameServer to write and clear). A planted read of `data.fakeField` proves the
     scanner catches an unwritten read.
  3. Old 0.61.0-shape save (all 23 fields, summons without `cooldowns`, no `sessionLock`) loads
     without loss, gets an empty cooldown table, and round-trips unchanged.
  4. The soak loads the real extracted modules and mirrors the `GameServer` save/load glue strings.
- `devtools/tests/save_soak_negative_test.mjs` (12 assertions): the clean soak passes, and each of
  the 11 injected faults fails with `SOAK FAULT:` and `SAVE SOAK: FAIL`: lost field, type change
  (rebirths as string), dropped units, duplicated coins, negative Speed, 201 carried packs,
  treadmill level drop, helper tier drop, rebirth drop, summon cooldown lock, daily progress reset.
- Named check `save-soak` in `devtools/verify.mjs` (runs the 40-session soak and the negative test).

## 7. What the soak cannot reach

- Real Roblox `DataStoreService` behaviour: network latency, `UpdateAsync` retry counts and
  DataStore budget/throttling, `GetRequestBudgetForRequestType`, write errors, server shutdown
  order and Roblox's own request limits. The soak mirrors the callback logic, not the service.
- Real multi-server races: two live servers with real job ids and real wall clocks; the soak
  simulates stale locks and fresh locks with the real `SaveLogic` lock rules, but not Roblox
  scheduling or clock skew between servers.
- Live Roblox `workspace:GetServerTimeNow()` drift, player join/leave ordering with character
  spawn, `PlayerRemoving`/`BindToClose` timing, and Studio/device Studio behaviour.
- Client-side state and HUD (what the player sees), physics and R15 rigs, guardians, plots shared
  by two players on the same server, leaderboards, and anything on the Roblox website or Creator
  Dashboard.
- Publishing itself (version number Roblox assigns, live place load).

These need the owner's phone playtest and the dashboard clicks in `docs/LAUNCH_DAY.md`.
