# Player data audit (safe saves)

This audit lists every place that reads or writes player data, what is stored and where.
The save key and field names are the same as before, so old saves load without changes.

## Where data is stored

| Layer | Location | Notes |
| --- | --- | --- |
| Persistent store | `DataStoreService` DataStore `ManhwaPackPlayers_v1` | One record per player. |
| Save key | `u_<UserId>` | Unchanged, built by `SaveLogic.keyFor(userId)`. |
| Record shape | 14 profile fields + `sessionLock` | `sessionLock = { job = <server JobId>, at = <unix time> }` is internal and never sent to the client. |
| Server memory | `ServerScriptService.GameServer`: `playerData[player]` | Live profile table while the player is online. Cleared on leave. |
| Server session state | `ServerScriptService.GameServer`: `saveSessions[player]` | Load/save flags, session lock state. Cleared on leave. |
| Client copy | `Remotes.GetState` (RemoteFunction) and `Remotes.StateChanged` (RemoteEvent) | `buildState(player)` sends a read-only copy to the HUD and `AudioController`. The client never writes the profile directly. |

## Stored fields and who touches them

| Field | Default | Clean range on load | Written by | Read by |
| --- | --- | --- | --- | --- |
| `coins` | `0` | finite, `0 .. 1e15` | GameServer income tick (+), `buyUpgrade` (-), `buyHelper` (-), `doRebirth` (0), Studio test hook `ManhwaStudioTest` (+); HatchServer `sellUnit` (+); TreadmillServer `upgradeTreadmill` (-) | GameServer `updateStats`, `buildState`, purchase checks, `openPackAtPlot`; HatchServer `sellUnit`; TreadmillServer `upgradeTreadmill`; HudClient state |
| `speed` | `0` | finite, `0 .. 1e9` | TreadmillServer training loop (+) and `upgradeTreadmill` (+); GameServer `doRebirth` (0), Studio test hook (+); HatchServer none | GameServer `updateStats`, `buildState`, `doRebirth` check, zone gate loop; TreadmillServer training; HudClient state |
| `rebirths` | `0` | whole, `0 .. 1000000` | GameServer `doRebirth` (+1) | GameLogic `rebirthMultiplier` (income, unit income, HUD); `updateStats`; `buildState` |
| `cards` (`cardId -> copies`) | `{}` | known CardData ids only, whole copies `1 .. 1e6` | GameServer `grantPack` (+1 per rolled card) | GameLogic `incomePerSecond`; GameServer `ownedCount`; `buildState`; HudClient |
| `upgrades` (`Treadmill/Grip/Luck/Shelf -> level`) | all `0` | whole, `0 .. 25` | GameServer `buyUpgrade` (+1), `doRebirth` (all 0) | GameLogic `upgradeLevel` (`incomePerSecond`, `carrySlowPercent`, `luckChance`, `speedPerSecond`); `buildState` |
| `helpers.tier` | `0` | whole, `0 .. 3` | GameServer `buyHelper` (set tier) | GameLogic `helperTier`, `helperIncome`, `helperUpgradeCost`; GameServer `refreshHelper`; `buildState` |
| `packsOpened` | `0` | whole, `0 .. 1e9` | GameServer `grantPack` (+1) | GameServer `buildState`; HudClient |
| `carried` (array of pack ids) | `{}` | known pack ids only, max 200 | GameServer `securePack` (+pack id), `openPackAtPlot` (removes first) | GameServer `openPackAtPlot`; `buildState`; HudClient |
| `plot` | `0` | whole, `0` or `1 .. 5` | GameServer `assignPlayerPlot` | GameServer `plotIsShared`, `getPlotModel` callers, `openPackAtPlot`, guardian loop; HatchServer `onPlotAssigned`, `placeCard`, actor step, unit spawn; TreadmillServer plot refresh, training; `buildState` |
| `units` (array of `{ uid, cardId, rarity, rank, dx, dz, hidden }`) | `{}` | known card id, rank `1 .. 5`, `dx/dz` `-16 .. 16`, unique `uid >= 1`, at most 200 per plot | HatchServer `spawnUnit` (insert, rank up, next uid), `setUnitHidden`, `sellUnit` (remove) | GameLogic `unitBaseIncome`, `unitIncomePerSecond`, `unitSummary`, `sortedUnits`, `findUnitIndex`, `canSellUnit`, `unitSellValue`; HatchServer `onPlotAssigned`, `spawnUnitModel`, `spawnRecordModel`; `buildState`; HudClient UNITS panel |
| `treadmillLevel` | `0` | whole, `0 .. GameConfig.Treadmill.MaxLevel` (25) | TreadmillServer `upgradeTreadmill` (+1) | GameLogic `treadmillLevel`, `speedPerSecond`, `treadmillTrainGain`, `treadmillLook`; TreadmillServer `refreshPlotTreadmill`, training; `buildState`; HudClient |
| `nextUnitUid` | `1` | whole, at least `max(uid) + 1`, max `1e9` | HatchServer `spawnUnit` (+1) | HatchServer `spawnUnit` |
| `audioMuted` | `false` | boolean (`true` only when saved as `true`) | GameServer `SetAudioSettings` (RemoteFunction, from HudClient SETTINGS) | GameServer `buildState`; HudClient; AudioController |
| `audioVolume` | `1` | finite, `0 .. 1` | GameServer `SetAudioSettings` | GameServer `buildState`; HudClient; AudioController |

Notes on limits:
- Visible unit models per plot are capped at 12 (`HatchMath.UnitModelCap`). Hidden units and units above the model cap still stay in the save and keep earning coins.
- Saved units per plot are capped at 200 (`SaveLogic.PlotUnitCap`, same value as `GameLogic.MaxUnits`). `HatchServer.spawnUnit` also stops adding units at 200.
- The Studio-only BindableFunction `ServerStorage.ManhwaStudioTest` (only when `RunService:IsStudio()`) can read and grant `coins` and `speed` in memory.

## Places that write the DataStore

All DataStore access is in `ServerScriptService.GameServer` through `SaveLogic`.

| Place | When | Type |
| --- | --- | --- |
| `loadData(player)` | Player joins | `UpdateAsync` claim: checks the session lock, sanitizes the record with `SaveLogic.sanitize`, writes `sessionLock` for this server, returns the clean profile. |
| `saveData(player, { critical, reason })` | Pack open (`pack_open`), upgrade (`upgrade`), secured pack (`pack_secure`), rebirth (`rebirth`), helper (`helper`) | Critical: `UpdateAsync` with lock check and 3 tries / 1 s, 2 s backoff. |
| `saveData` | Treadmill upgrade (`treadmill`), unit hatch (`hatch`), duplicate unit sell (`sell`) | Critical (called from HatchServer / TreadmillServer through `ctx.saveData`). |
| `saveData` | Audio settings (`audio`), plot assign (`plot`), unit hide/show (`unit_visibility`) | Non-critical: skipped with a `warn` when the DataStore request budget is low. |
| Autosave loop | Every 60 s (`SaveLogic.SaveIntervalSeconds`) | Non-critical: skipped with a `warn` when the budget is low. |
| `PlayerRemoving` | Player leaves | Snapshot, release memory, final critical save with retries, then clear the session lock. Skipped if the profile failed to load. |
| `BindToClose` (`shutdownSave`) | Server shutdown | Critical save for every loaded profile with retries, then clear every session lock, wait up to 25 s. |

## Reliability rules

1. **Strict schema** (`ReplicatedStorage.SaveLogic`): `SaveLogic.sanitize(saved)` fills missing fields from defaults, drops unknown fields and ids, clamps numbers to sane ranges and never errors (bad input gives a valid default profile).
2. **Session lock**: `sessionLock = { job, at }` in the saved record. A load or save only writes when the lock belongs to this server (`SaveLogic.isMyLock`) or is free/stale (`SaveLogic.isLockedByOther`, stale after 180 s; refreshed by every save, including the 60 s autosave). When the lock is at least half its timeout old, the next save runs as critical (`SaveLogic.lockRefreshDue`) so it stays fresh even if the budget is low. This stops two servers writing the same player.
3. **Retries**: `SaveLogic.MaxAttempts = 3`; `SaveLogic.retryDelay(attempt)` gives 1 s after attempt 1, 2 s after attempt 2, then stops. A lost session lock stops retries at once.
4. **Failed load**: load tries 3 times with backoff (lock conflict or DataStore error). If it still fails, the player gets a fresh default profile, a clear `[SaveData] Load failed ...` server log, and `saveData` refuses every save for that session, so the old save is not overwritten.
5. **Budget guard**: `SaveLogic.shouldSkipSave(budget, critical)` skips non-critical saves when the remaining write budget (`GetRequestBudgetForRequestType`, `StandardWrite` with `SetIncrementAsync` fallback) is under `SaveLogic.MinSaveBudget = 30`, and logs `[SaveData] Skipped ...`. Critical saves always try.
6. **Memory release on leave**: `PlayerRemoving` clears `playerData[player]`, `saveSessions[player]`, `lastGateNotice[player]`, the helper model (`clearHelper`), HatchServer tables (`pulls`, `actorsByPlayer`, `spawnedPlot`, `carriedVisuals`, `carriedConns`, active hatches) and TreadmillServer sessions. The final save task holds only one sanitized snapshot until the write finishes, then drops it.

## Load path on failure

- DataStore unavailable (local file / Studio without API access): fresh default profile in memory, `localOnly` session, no save calls.
- DataStore error or session lock held by another live server after 3 tries: fresh default profile in memory, `[SaveData] Load failed for <Name> (user <Id>): <reason>. Using a fresh default profile. This session will not save, so the existing save is not overwritten.` log, all saves refused with `[SaveData] Refused ...` log.
- Corrupt saved value (wrong types, NaN, infinite numbers, unknown ids, junk rows, too many units): `SaveLogic.sanitize` repairs it into a valid profile; the repaired profile is saved on the next save.

## Tests

`devtools/tests/savedata_tests.luau` checks schema fill, old-save load, unknown field removal, clamping (coins/Speed >= 0, treadmill table, plot, audio, upgrades, helpers, units), unique uids, corrupt input, the 200 unit plot cap, the retry schedule (3 attempts: 1 s, 2 s), the budget guard, the session lock helpers and the server save wiring in the extracted place scripts.
