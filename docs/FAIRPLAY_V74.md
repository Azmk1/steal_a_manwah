# Fair Play Follow-up — 0.74.0 (Roblox v66)

Follow-up to `docs/FAIRPLAY_V68.md`. The 0.68.0 audit closed five holes and left three open
items. This release closes all three in `Place1.rbxl`, each with a failing-first test. Every
price, income, Speed value, odds, look and save field is unchanged; old saves still load; no
new remote and no Robux or paid items; the experience stays not public.

- Source before this release: live 0.73.0 (Roblox v65), `devtools/extracted/` at commit `4e20aa5`.
- Patch: `devtools/fairplayv74/apply_fairplayv74.luau` (dry run by default, `--apply` writes
  `Place1.rbxl`, second run prints `no changes`; sources in `devtools/fairplayv74/`).
- Tests: `devtools/tests/fairplayv74_tests.luau` (11 tests). On the 0.73.0 source: 1 passed,
  10 failed. After apply: 11 passed, 0 failed.
- `devtools/verify.sh` ends `OVERALL: PASS`; publish prints `PUBLISHED` for Roblox v66.

## Open item 1 — client-owned character position (anti-teleport)

**Closed headlessly with a server-side movement budget and snap-back.** Roblox still gives the
client physics ownership of its character. The server now trusts only its own position track:

- `ReplicatedStorage.MovementMath` (pure, in Lune tests):
  - `newTeleportTrack(x, y, z, now)` starts the track at the server's own root position.
  - `checkTeleport(track, x, y, z, now)` adds `TeleportMaxSpeed * dt` to a credit bucket capped
    at `TeleportMaxSpeed * TeleportLagCreditSeconds`, compares the horizontal step against
    `credit + TeleportSlackStuds` and the vertical step against `credit + TeleportVerticalSlackStuds`.
    A step over the limit, a NaN/inf position or a bad time returns `true` and keeps the last
    trusted position. A legal step updates the trusted position and spends its horizontal length
    from the credit.
- Numbers (owner decision, in the module and tests):
  - `TeleportMaxSpeed = MovementMath.SlideSpeed + 8 = 42` studs/s. The fastest legal horizontal
    move is slide 34 (sprint 24 = 16 x 1.5, dodge 28, wall run 26, wall jump push 28), so 42
    leaves an 8 stud/s margin for phone replication.
  - `TeleportLagCreditSeconds = 1.5`: a phone can lose 1.5 s of updates (up to ~60 studs at
    slide speed, 36 studs at sprint) and still be accepted. A cheater is bounded to about
    46 studs/s average and 69 studs in one jump instead of unlimited.
  - `TeleportSlackStuds = 6` covers per-tick jitter; `TeleportVerticalSlackStuds = 80` covers
    jump 50, double jump 55, wall jump 54 and normal falls (a 90-stud fall over 0.8 s passes;
    a 300-stud vertical jump snaps).
- `ServerScriptService.GameServer` runs the check in the one existing `RunService.Heartbeat`
  (no new per-frame loop): for every loaded player with a live character root, it seeds the
  track on the first tick, calls `MovementMath.checkTeleport`, and on a rejected step puts the
  root back at `CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation` and zeroes
  `AssemblyLinearVelocity`. It does not kick, log-spam or penalise coins/Speed. The track is
  cleared on `CharacterAdded` (spawn, respawn, guardian catch), on leave, and at the gate
  pushback because the server moved the character itself.
- Not broken: the treadmill only checks the deck and progress (no movement); trails attach to
  the character parts and follow the root after a snap; the guardian catch still uses
  `MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)`
  with the same 3.5 stud radius.
- **Risk and limit:** the check can only react after a server tick sees the root move. A
  cheater can still move up to 69 studs per 1.5 s; it is bounded, not zero. On a phone with
  more than 1.5 s of complete position loss, a snap-back is possible. The phone test below
  is the acceptance check; if it snaps a normal player, raise `TeleportLagCreditSeconds` in
  `MovementMath` (and the test) before any further tuning.

## Open item 2 — leaderboard `SetAsync` (now `UpdateAsync`)

**Closed.** `ServerScriptService.GameServer.writeLeaderboardScore` now writes the ordered
store (`ManhwaPackLeaderboard_v1`) with:

```lua
orderedStore:UpdateAsync(tostring(userId), function(oldValue)
	return SocialLogic.mergeStoreValue(oldValue, value)
end)
```

`SocialLogic.mergeStoreValue(oldValue, incomingValue)` returns the higher finite non-negative
integer (incoming wins when old is nil, text, NaN or negative; a negative or NaN incoming
cannot lower the rank; fractional values are floored). The retry loop
(`SocialLogic.MaxAttempts`, `retryDelay`) and the `pcall` wrapper stay, and a client still has
no submit remote. No `orderedStore:SetAsync` remains.

## Open item 3 — daily reset clock skew across servers

**Closed with a bounded skew guard.** `ReplicatedStorage.DailyLogic.ensureDay` (pure, used by
`onJoin`, `onLeave`, the 1 Hz income tick, `recordEvent`, `claimGoal` and the HUD view) now:

- never rolls the saved day index backward: if this server's `os.time()` day is behind the
  saved day (clock has not reached UTC midnight yet), the record keeps the saved day and its
  claimed flags, so a player cannot claim daily again by hopping to a lagging server;
- starts a new day only `ClockSkewSeconds = 10` seconds after UTC midnight, so servers whose
  clocks differ by up to 10 s agree on which day it is;
- resets a saved day more than `MaxClockSkewDays = 1` day ahead of the server clock instead of
  locking the player out.

All daily code still uses the server clock (`os.time()`), never anything from the client. No
save field was added or changed. The remaining window is a clock difference larger than 10 s
between two servers at the exact UTC midnight; Roblox servers use NTP, so this is not expected
in practice and cannot be measured headlessly.

## Not verified headlessly (Azm's phone check)

- Real exploit clients and real server clock skew cannot be run in the cloud. The logic is
  proven by Lune tests only (R4) plus place assertions (R5).
- Not tested in Studio: snap-back feel on a real phone, physics ownership, real DataStore
  throttling and two live servers writing the leaderboard at once.

## What to check on a phone

1. Laggy phone walk, sprint, slide and dodge in a zone and in the base yard: the character
   must never jump back or stutter. Watch the guardian chase near the 3.5 stud catch: catches
   must feel the same.
2. Stand on the plot treadmill and train: progress and Speed gain must work as before. Run
   with a trail equipped and confirm the trail still follows the character after a hard turn.
3. Join, claim two daily goals, leave, rejoin quickly and try to claim the same slot again:
   the game must say "Already claimed." (no second payout). Check that daily goals reset once
   after UTC midnight (00:00 UTC = 7:00 PM New York in winter).
4. If a normal phone on a bad connection ever snaps back, report it and raise
   `MovementMath.TeleportLagCreditSeconds` as noted above.
