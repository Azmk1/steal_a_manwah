# Final Code Review — 0.60.0 (Roblox v55)

> Status in 0.62.0: all three fixes below are applied in `Place1.rbxl`, the staged `devtools/v60/` copy and apply helper were removed, and the live build is 0.62.0 (Roblox v57). This report stays as the 0.60.0 review record.

Read-only review of the live 0.55.0 code before launch. This pass did **not** edit, apply or
publish `Place1.rbxl`, and it did **not** edit `devtools/extracted/` or bump
`GameConfig.Version`. The live game stays 0.55.0 (Roblox v55). The smallest fixes are staged in
`devtools/v60/` with `devtools/v60/apply_v60.luau` (dry-run by default) for the place owner to
apply in a later pass.

## What was read

- Rules and docs: `AGENTS.md`, `docs/CHANGELOG.md`, `devtools/SAVE_DATA_AUDIT.md`,
  `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/STORE_PAGE.md`.
- Server source under `devtools/extracted/`: `ServerScriptService.GameServer.luau` (income tick,
  pack take/secure/open, upgrades, daily claim, trails, summons, rebirth, helpers, guardians and
  catch, leaderboard writes/reads, save load/update/lock/leave/shutdown, remotes),
  `ServerScriptService.HatchServer.luau` (pull, carry, place, 30 s hatch, unit grant, sell/hide,
  leave, heartbeat), `ServerScriptService.TreadmillServer.luau` (training, Speed ring, upgrades),
  `ServerScriptService.MovementGuard.luau`, `ServerScriptService.RigCache.luau`.
- Shared and pure modules under `devtools/extracted/`: `GameConfig`, `GameLogic`, `SaveLogic`,
  `NetGuard`, `HatchMath`, `PackRoller`, `CardData`, `DailyLogic`, `TrailsLogic`, `SummonsLogic`,
  `SocialLogic`, `StateDelta`, `MovementMath`, `PlotMachineLogic`, `PropCatalog`, `AssetCache`,
  `GuardianCatalog`.
- Client source for remote calls and local state: `HudClient.luau`, `HatchClient.luau`,
  `TreadmillClient.luau`, `MovementClient.luau` and the `StarterGui` / `StarterPlayerScripts`
  wiring. All 21 client-callable remotes use `NetGuard` and server-owned state.

## Findings

### 1. Leaving or a server shutdown during a 30 s hatch loses the placed card

Plain English: `placeRemote` cleared the hand and set `data.carriedCard = ""` as soon as the card
was placed. If the player left, or the server saved on shutdown, before the 30 s hatch finished,
the hatch was cancelled with no unit and the saved card was already gone. With the existing
`carriedCard = ""` at placement, a player also lost the card if a second pull overwrote the same
single saved slot while the first card was still hatching.

Fix: keep the saved card until `grantHatchUnit` succeeds, clear it only when it matches the
hatched card, and refuse a new pull while a placed card is still hatching. Files:
`devtools/v60/ServerScriptService.HatchServer.luau` (source in `devtools/v60/`); apply with
`devtools/v60/apply_v60.luau --write` when the place owner is ready.

Tests: `v60 review: placing a card keeps it saved until the hatch grants the unit` and
`v60 review: a new pull cannot overwrite a card waiting in a hatch`
(`devtools/tests/review60_tests.luau`).

### 2. A full unit list (200) consumes the placed card and adds nothing

Plain English: `grantHatchUnit` refuses to add a unit when the saved unit list is at 200, but
the placed card had already been cleared from the hand and saved state. The player saw "No unit
was added" and lost the card with no unit and no coins.

Fix: refuse card placement before consuming the hand when the saved unit list is full, and if a
hatch still reaches the cap, put the card back in the hand. File:
`devtools/v60/ServerScriptService.HatchServer.luau`.

Test: `v60 review: a full unit list never consumes the placed card`
(`devtools/tests/review60_tests.luau`).

### 3. Leaderboard read keeps paging ordered storage past `MaxRankScan`

Plain English: `refreshLeaderboardRead` stops scanning entries at `SocialLogic.MaxRankScan`
(1000), but after the inner break it checked only `pages.IsFinished` and kept calling
`AdvanceToNextPageAsync()` through the whole ordered store. The loop exit depended on the total
number of stored entries, so a large store made the read run far past the intended scan cap.

Fix: break the outer page loop as soon as `scanned >= SocialLogic.MaxRankScan`, before fetching
the next page. File: `devtools/v60/ServerScriptService.GameServer.luau`.

Test: `v60 review: leaderboard read stops paging at MaxRankScan`
(`devtools/tests/review60_tests.luau`).

All four review tests failed on the old staged source (0 passed, 4 failed) and pass on the fixed
staged source. The live `devtools/extracted/` copies stay unchanged because `Place1.rbxl` was
not edited in this pass.

## Known safe (checked, no bug found)

- **Server authority:** every remote goes through `NetGuard` (type, range, enum, position,
  rate limit). Coins, Speed, treadmill level, upgrades, helpers, rebirths, trails, summons,
  units and saved fields are read and changed on the server only; client-sent values are intent
  arguments, not balances. Client-owned attribute changes cannot reach the server.
- **Income and payouts:** the one-second tick uses sanitized server data and `GameLogic.addCoins`
  (finite, non-negative, capped). Selling a unit, daily claims, pack cards and rebirth use the
  server profile; a sale/claim is checked and mutated before any yield, so replaying a remote
  cannot pay twice. Pack open removes one owned pack and grants its cards once.
- **Leave and catch:** income stops when `playerData[player]` is cleared. A caught pack is cleared
  and its pedestal restocked; a caught card is cleared and saved as lost by design. A leaving
  player's carried pack is released and the guardian is told to return.
- **Saves:** `UpdateAsync` with the session lock (job id + session id), retry with backoff,
  permanent-error stop, sanitize on load/save, unreadable-record and wipe guards, failed-load
  session refuses all saves, leave save snapshots after cleanup, shutdown save waits for writes,
  session lock release on leave/shutdown, budget guard with deferred retry. Carried card is saved
  on pull, units on hatch/sell/hide, purchases and rebirth immediately.
- **Daily goals and streak:** one claim per goal per day, all-goals completion required for the
  streak, day rollover resets progress/claims, comeback gift only after a full day away, and
  protected against replay.
- **Leaderboard writes:** score is computed from server data only, clamped, offline name cached,
  writes throttled and non-fatal on failure; only the read paging cap above was wrong.
- **Loops and waits:** income tick, autosave, gate/secure heartbeats, pull drain, hatch timer,
  summons step, treadmill training (dt clamped to 0.1) and `RigCache` hard timeout are bounded
  or exit on leave/cancel.
- **Number truth:** `GameConfig`, `GameLogic`, `HatchMath`, `SaveLogic`, `CardData` pack odds,
  upgrade caps, treadmill curve, helper prices, rebirth threshold and bonus, plot extents, cap
  200 units, pull 2.5 s, hatch 30 s, carry slow 20% and Speed gates all match what the server
  and HUD use (also covered by existing launch and balance tests).

## Verification

- `lune run tests/review60_tests.luau`: 4 passed, 0 failed (before fixes on the old code:
  0 passed, 4 failed).
- `cd devtools && ./verify.sh`: see the 0.60.0 changelog entry and final report.
- `Place1.rbxl` SHA-256 unchanged:
  `d98ff2dd8f2ee1046c5265cef6c3a798717861341f3e02d5eec28b5480de10f0`.
