# Steal a Manhwa Pack — Steal Stages 3 and 4 (0.114.0, Roblox v110)

0.114.0 is the Steal Stages 3 and 4 release and is Roblox v110. Both stages ship together:
Stage 3 raises the stolen-hatch reward, and Stage 4 makes the buried-card guardian a real risk.
Script and config sources only; no place layout edits, no asset or sound uploads.

## Stage 3 — Raise the reward (script and config only)

- **Stolen hatch cards:** when a stolen buried card hatches (`hatch.firstPack ~= true`),
  `HatchServer.spawnUnit` also calls `GameLogic.grantStolenPackCards(data, packId)`. That adds
  one copy of every card in the zone's stand pack: **9 cards** in zones 1 to 5 and **10 cards**
  in Zone 6. `data.packsOpened` does not change.
- **2.0x hatch coins:** `GameConfig.StolenHatchCoinMultiplier = 2.0` and
  `GameLogic.stolenHatchCoinBonus(rarity)` double the existing hatch coin bonus:
  Common 200, Rare 300, Epic 600, Legendary 1,400, Mythic 3,000. At Zone 1 odds the expected
  coin payout is **+295 coins** per stolen hatch (base 147.5).
- **One hatch result:** the unit, all granted cards and the 2x coins are saved together in the
  existing `hatch` save and reported in the one hatch notice, for example
  `<card> hatched! +X/s · +9 cards · +200 coins`. There is no separate card panel or new remote.
- **Unchanged:** the FIRST HATCH notice, the landing ring at the unit's feet, hatch timing
  (4.0 s stolen, 4 s first pack), pull time (2.0 s), and the first free pack hatch (normal coins,
  no card grant).

## Stage 4 — Make the risk real (script and config only)

- **Per-source timers and speeds:** `GameConfig.GuardianCardWakeSeconds = 0.5` and
  `GameConfig.GuardianCardSpeed = 17.5`. Stand-pack guardians keep
  `GuardianWakeSeconds = 1.5` and `GuardianSpeed = 12`.
- **Separate values everywhere:** `GameServer.guardianChaseSpeed(g)` reads the card speed when
  `g.cardCarried == true`, otherwise the stand speed. Both the heartbeat chase step and the
  chase/overdrive clip playback use it; overdrive adds its existing +15% on top
  (stand 13.8, buried card 20.125).
- **Wake:** a buried card starts its chase at 0.5 s without waiting for the wake clip chain.
  Stand packs still start at 1.5 s.
- **Cues:** only existing cues are used — `guardian_alarm` on wake, `guardian_growl` at chase
  start, `near_catch` and the catch cues, the safe-zone cue, and the pack secure line. No new
  audio or asset ids.

## Not changed

- Stand-pack wake (1.5 s) and chase speed (12), catch radius 2.5, overdrive +15%, give-up and
  chase limits.
- Pull time 2.0 s, stolen hatch 4.0 s, movement speeds, treadmill costs, ring costs, gate
  thresholds, rebirth multiplier, Crew cap, hatch coin bonus table.
- No map or part edits, no asset or sound uploads, no paid items; experience stays Private.

## Expected value (Zone 1 after the free pack)

- Exact model using live `GameLogic` formulas and rank multipliers: stolen card grant
  **9.468/s**, hatch unit **2.184/s**, total **11.65/s** (plan target about +11.67/s), plus
  **+295 coins** (2.0x).
- Loop rates with the shared economy times (stand pack 48 s walk / 32 s sprint; steal loop
  56.65 s / 39.75 s): stealing **0.2057/s walking** and **0.2931/s sprinting**, against a stand
  pack at **0.1860/s** and **0.2790/s**. Stealing is slightly better for a player who will take
  the risk; the stand pack stays a good safe choice.

## Chase outcomes (normal pull side, Zone 1)

Player 7 studs +X of the buried card at (-168.5, 345), guardian home (-161.5, 358), gate Z 366,
Safe Zone Z 380, catch radius 2.5.

- **Walking at Grip 0..4:** caught at Z 355 to 358, before the gate.
- **Sprinting at Grip 0:** reaches the Safe Zone line with the guardian about **4.19 studs**
  behind (over the 2.5 catch radius); test asserts 4.17 ± 0.25 studs.

## Tests

- New `devtools/tests/stealv114_tests.luau`: config values, 2.0x coins and 295 coin EV, every
  zone card grant (9/10), HatchServer one-result wiring and unchanged FIRST HATCH/landing cue,
  per-source GameServer wake/speed wiring, EV comparison, and walk-caught / sprint-escape chase
  simulation.
- `balance_tests.luau`, `version_tests.luau`, `launchv47_tests.luau`, `launch_check.mjs`,
  `pacing_v70_test.mjs` and version pins updated to 0.114.0 (Roblox v110).

## Files

- Apply tool: `devtools/stealv114/apply_steal_v114.luau` (dry run default, `--apply`,
  idempotent, marker-free script swap).
- Script sources (4): `ReplicatedStorage.GameConfig`, `ReplicatedStorage.GameLogic`,
  `ServerScriptService.GameServer`, `ServerScriptService.HatchServer`.
- Tuning: `devtools/tuning/GameConfig.luau` (version), `balance/BalanceConfig.lua`,
  `balance/BALANCE.md`.
- Docs: this file, `CHANGELOG.md`, `WIKI.md`, `CONTROLS_GUIDE.md`, `FEEL.md`, `STORE_PAGE.md`,
  `LAUNCH_PLAN.md`, `LAUNCH_DAY.md`, `LAUNCH_KIT.md`.

## Verification

- `lune run extract_scripts.luau`, then `./verify.sh` must print `OVERALL: PASS (20/20 ...)`.
- Part counts stay **Workspace 1,967 / total 2,860 / proxies 2,884 (peak 2,888)**.
- Not verified: Studio playtest, live rendering, phone input, live DataStore writes.
