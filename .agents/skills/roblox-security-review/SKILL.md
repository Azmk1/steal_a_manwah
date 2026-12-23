---
name: roblox-security-review
description: Review and test a Roblox remote, save schema, purchase, import or asset upload change in Steal a Manhwa Pack: authority, input guards, rate limits, abuse tests, data safety, secrets and licence. Cloud only, no Studio.
---

# Security review checklist

Use for any change to remotes, server handlers, saved data, purchases, imported models or asset
uploads. Cloud only: write and run Lune tests against pure modules; live exploit clients and
moderation outcomes are manual.

## 1. Scope list (write it first)

- **Remotes touched:** name, direction, arguments, who may call it, expected rate. They must
  come from the single remote table (for example `Net.luau` or the GameServer remote list).
- **Saved fields touched:** field, type, default, migration, old-save fixture.
- **Purchases touched:** product id, price source, grant step, receipt record step.
- **Imports/assets touched:** file, owner, licence, credit line, asset id if uploaded.
- **New client-reachable events:** `Touched`, `ProximityPrompt`, `ClickDetector`, tools, character
  events.

## 2. Authority check

- The server owns coins, Speed, cards, units, plots, damage, cooldowns and saves. Clients send
  intent and render state.
- No client script grants currency, items, wins, kicks/bans or "anti-cheat" authority. UI checks
  are convenience only.
- No `RemoteFunction:InvokeClient`. No remote accepts an arbitrary instance, path or "do this"
  command. Look up ids in server-owned tables.
- Re-check player state, ownership and balance after any yield, and do not yield between a check
  and the write that depends on it.
- New remotes are declared in the one remote table, named by intent (no `damage(player, amount)`).

## 3. Input guards (for every server handler)

Check each item and leave nothing implicit: type, `math.isfinite`/NaN/inf rejection, integer for
ids/slots, range and sane caps, ownership, state (open/closed, alive/dead, cooldown), rate limit.
Use a per-player token bucket or equivalent. Reject with a generic error; never leak internals.
Clean up on player leave and on character respawn.

## 4. Abuse tests (one test per risk, each must fail before the fix)

Add to the repo's Lune tests / a new `*_tests.luau` listed in `devtools/verify.mjs`:

| Case | Assertion |
| --- | --- |
| Wrong type (`"5"`, `{}`, `false`, `Instance`) | rejected, state unchanged |
| `NaN`, `inf`, `-inf`, negative where positive required | rejected, state unchanged |
| Huge value / huge string / deep table | rejected, no error spam, no memory blow-up |
| Unknown id, non-integer id, other player's id, not-owned item | rejected |
| Too far away / wrong place | rejected |
| Over-rate burst (many calls in one frame) | throttled, state unchanged |
| Two fast calls (buy + buy, equip + equip, claim + claim) | one succeeds, one rejected; no dupe |
| Leave mid-action, rejoin with a prompt open | no stuck lock, no free item |
| Receipt replay / duplicate `PurchaseId` | granted once; `PurchaseId` recorded before grant |
| Save load failure | defaults are not written over the save; saving is refused |
| Corrupt/partial/old save fixture | sanitized, clamped, unknown ids dropped |
| Free-form player text shown to others | filtered before display |
| Paid random item (if any) | odds visible and sum 100%; `PolicyService` gate respected |

For higher-risk changes, also run the negative test against the old code once and paste both
results. Do not weaken an existing test to make the change pass.

## 5. Data and purchases

- `UpdateAsync` with a session lock (or ProfileStore) for player saves; never raw `SetAsync`.
- `pcall` + bounded retry/backoff on DataStore calls; save on leave and in `BindToClose` (wait
  under 25 s); never yield inside `UpdateAsync`.
- Sanitize on load; versioned migrations with a fixture of the old shape; never rename datastore,
  key or field without one.
- Purchases: one idempotent `ProcessReceipt`, record `PurchaseId` before granting, read live prices
  with `GetProductInfoAsync` at purchase time, grant on the server only.

## 6. Imports, assets and secrets

- Scan imported models for `require(<number>)`, `loadstring`, `getfenv`/`setfenv`, unknown HTTP
  hosts, obfuscated strings and odd instance names. Delete what is not needed.
- Asset ledger: id map per item (asset id, hash, type, moderation, previous id), upload to group
  `5809182`, Saved before live, owner + licence + credit line. Stop if an asset needs credit we
  cannot give.
- No key in a file, log, commit or reply. One key per purpose. No `.env`. No internal content in
  this public repo.
- New client-visible text: filter player-written text before showing it; no real manhwa art,
  likeness or logos.

## 7. Verdict

End with `READY` or `BLOCKERS` listing file, line and a repro for each blocker. A verifier who did
not write the change signs off. Report what was not tested headless: real exploit client, live
purchase receipt, moderation result, DataStore throttling, Studio playtest.

## Sources

- [Adam: AI Pitfalls - Networking and Security](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Networking%20and%20Security.md) (CC BY 4.0, adapted) — client intent only, finite/range/ownership/rate, token bucket, no `InvokeClient`, secrets via `GetSecret`.
- [Adam: AI Pitfalls - Data and Monetization](https://github.com/adamdoesroblox/adam-does-roblox-vault/blob/main/01%20AI%20Workflow/Deep%20Dives/AI%20Tools/AI%20Pitfalls%20-%20Data%20and%20Monetization.md) (CC BY 4.0, adapted) — failed load blocks saving, idempotent receipts, save before grant, live prices, odds from the roll table.
- [hishambaoom security.md](https://github.com/hishambaoom/roblox-agent-skill-no-README-/blob/main/docs/security.md) (MIT) — validation, session lock, BindToClose, migrations, sanitize, backdoor scanning.
- [AntB08 starter CLAUDE.md](https://github.com/AntB08/Roblox/blob/claude/roblox-knowledge-base/templates/starter-game/CLAUDE.md) (no licence file; idea only) — remote table, Guard + RateLimiter, fail-closed policy, `ProcessReceipt`, `PolicyService`.
- [Roblox: client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary) (Official).
- [Roblox: player data and purchases](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing) (Official).
