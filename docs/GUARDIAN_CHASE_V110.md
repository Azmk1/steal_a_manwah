# Guardian Chase — 0.110.0 (Roblox v106)

This is the spec for the 0.110.0 Guardian Chase release. It covers stages 1 to 5.
Live build before this release: 0.109.0 (Roblox publish counter 105).
0.110.0 publishes Roblox v106.

Script and config only: no map or part edits, no asset uploads, no paid items, the experience
stays Private, and every sound and VFX id is an existing approved id. Part counts stay
Workspace 1,967 / total 2,860 / draw-call proxies 2,884 (peak 2,888).
No new saved flags: the escape reward and the first-pack warning are session-only state.
The applied scripts are `GameConfig`, `FirstHelpLogic`, `FeelLogic`, `FeelController`,
`FeelRunner` and `GameServer`; the apply tool is `devtools/guardianchasev110/apply_guardianchase_v110.luau`
(dry run by default, `--apply` writes `Place1.rbxl`, idempotent).

## Owner decisions (fixed)

- Stand packs wake in **1.5 s**. Buried-card wake stays **2.2 s**
  (`GameConfig.GuardianWakeSeconds = 1.5`, `GameConfig.GuardianCardWakeSeconds = 2.2`).
- **10 coins** per escaped chase (`GameConfig.GuardianEscapeCoins = 10`), paid when the player
  crosses **Z 380** (`GameConfig.SafeZoneZ`), and only when a real chase happened (the guardian
  reached `chasing` or `overdrive` for that player).
- **0.6 s** hold before respawn (`GameConfig.GuardianCatchHoldSeconds = 0.6`).
- Guide step 1 text is **"Take a free pack. Run to the Safe Zone!"** (same 3-step guide, same
  phone box; it fits in 2 lines at the current guide style).

## Stage 1 — honest catch copy and a clear warning before the first pack

- Catch toast on a pack: `Caught! Pack back on its stand.` (was `Caught! Pack returned`, which
  could read as returned to the player). The pack really is back on its stand.
- Catch toast on a card: `Caught! Card lost.` (unchanged, still honest).
- `caught_pack` banner: `Caught — pack back on its stand.` (was `Caught — pack returned.`).
  `caught_card` banner stays `Caught — card lost.`
- Clear warning before the first pack: when a new player on guide step 1 first steps into a zone
  lane, the server sends one notice: `The guardian wakes when you take a pack. Run to the Safe Zone!`
  It fires once per session (no saved flag), before any pack is taken.
- Guide step 1: `Take a free pack. Run to the Safe Zone!` (docs/FIRST_MINUTE_V108.md guide, 3
  steps kept; the other two steps are unchanged).

## Stage 2 — real 1.5 s wake on stand packs, alarm and growl split

- Stand packs (`guardianOnTake`): `wakeAt = now + 1.5`. The chase starts at 1.5 s even while the
  wake clip chain is still playing (`g.wakeFromCard = false`), so the wake is a real 1.5 s.
- Buried cards (`guardianOnCardTake`): `wakeAt = now + 2.2` **and** the wake clip chain still
  finishes first, so the buried-card wake stays 2.2 s (`g.wakeFromCard = true`).
- Audio split:
  - Wake (`guardianOnTake` / `guardianOnCardTake`): `guardian_alarm` `rbxassetid://135109421614413`
    (existing, all clients) only.
  - Chase start (`waking -> chasing`): `guardian_growl` `rbxassetid://115947976559526` (existing,
    to the chased player at the guardian) only.
  - `FeelLogic.MomentSounds.guardian_spots = { "guardian_alarm" }`,
    `chase_start = { "guardian_growl" }`, `near_catch = { "whoosh" }`.

## Stage 3 — sticky banner, ring pulse, accelerating stomp, near-catch whoosh

- Sticky banner: `chase_start` banner text is `RUN TO THE SAFE ZONE!` (red `#ff465a`) and is
  sticky (`sticky = true` in `FeelLogic.Moments.chase_start`). `FeelController` keeps a sticky
  banner visible until `FeelController.clearBanner()` is called. The server sends the
  `chase_end` cue when the chase stops (return, give-up, catch, safe); `FeelRunner` clears the
  sticky banner on `chase_end`. While the sticky banner is up, a later non-sticky banner (such as
  the `near_catch` `Too close!` moment) does not replace it; that moment's edge pulse, shake and
  whoosh still play. The `caught_pack` / `caught_card` banner shows after `chase_end` has cleared
  the sticky banner. The `chase_end` cue also fires on distract and catch.
- Red ring pulse every **1.5 s** (`GameConfig.GuardianChaseRingSeconds = 1.5`): the server sends
  `vfx81` with existing `guardian_wake_ring_v81` (red flat ring, texture `ripple_ring`
  `rbxassetid://120891337225639`) at the guardian's feet on chase start and every 1.5 s while
  chasing (`g.nextRingAt`).
- Stomp every **0.5 s** far, faster as the guardian closes: `FeelLogic.stompInterval(distance)`
  returns 0.5 s at 20+ studs, 0.25 s at 8 studs or closer, linear between
  (`StompBaseSeconds = 0.5`, `StompMinSeconds = 0.25`, `StompFarDistance = 20`,
  `StompNearDistance = 8`). The server plays the existing `land` sound
  `rbxassetid://137164786551434` at the guardian (`audioCue(p, "land", g.pos)`) on each stomp
  (`g.nextStompAt`). The 0.25 s floor stays above the 0.2 s `land` cooldown, so every stomp is
  heard.
- Whoosh when the catch is near: at the existing `near_catch` moment (distance <= 8,
  `FeelLogic.NearCatchDistance`), once per chase, the server plays the existing `whoosh`
  `rbxassetid://114293279859922` at the guardian (`audioCue(p, "whoosh", g.pos)`) and
  `FeelLogic.Moments.near_catch.sounds = { "whoosh" }`.
- `near_catch` and `chase_start` are sent once per chase; the timers and `nearCatchSent` reset in
  `guardianReturn`.

## Stage 4 — safe cue and +10 coins at Z 380 after a real escaped chase

- A "real chase" means the guardian reached `chasing` or `overdrive` for that player.
- When a real chase ends without a catch and the player is still alive and carrying (or already
  past `SafeZoneZ`), the server marks a transient per-player escape flag (`guardianEscaped[player]`,
  **not saved**). Releases in the lane without escaping, losing the pack/card, and being caught do
  not set it.
- When a marked player crosses `Z >= GameConfig.SafeZoneZ` (380), the server pays
  `GameConfig.GuardianEscapeCoins` (10) once: adds coins with `GameLogic.addCoins`, updates the
  HUD (`updateStats`, `pushDelta(player, { coins = data.coins })`), saves through the existing
  `saveData` path, sends the notice `Safe! The guardian stopped. +10 coins`, the `chase_safe`
  feel cue (banner `Safe! The guardian stopped.`, cyan `#00d4ff`, 1.4 s, edge pulse, existing
  `coin` sound `rbxassetid://102556437726392`) and the `coin` audio cue. The marker is cleared
  on payout, catch, and player removal. No new saved field is added.
- `FeelLogic.Moments.chase_safe` is added to the moments list (`Order` has 12 moments).

## Stage 5 — 0.6 s hold before respawn

- `GameConfig.GuardianCatchHoldSeconds = 0.6`. After `guardianCatch` takes the pack or card and
  plays the catch clip, the respawn task waits 0.6 s before `player:LoadCharacter()`, so the
  player sees the catch. The existing `card_lost` cue still plays 0.15 s after respawn.
- `g.catchUntil` uses `math.max(catch clip length, 0.6)`, so the guardian holds the catch state
  for at least the 0.6 s hold.

## Existing assets used (no uploads)

| Use | Id | Existing slot |
| --- | --- | --- |
| Wake alarm | `rbxassetid://135109421614413` | `guardian_alarm` |
| Chase start growl | `rbxassetid://115947976559526` | `guardian_growl` |
| Stomp | `rbxassetid://137164786551434` | `land` |
| Near-catch whoosh | `rbxassetid://114293279859922` | `whoosh` |
| Safe cue coin | `rbxassetid://102556437726392` | `coin` |
| Red ring pulse | `guardian_wake_ring_v81` + `ripple_ring` `rbxassetid://120891337225639` | VFX V81 |

## Files changed

- `ReplicatedStorage.GameConfig`: `GuardianCardWakeSeconds = 2.2`,
  `GuardianChaseRingSeconds = 1.5`, `GuardianEscapeCoins = 10`,
  `GuardianCatchHoldSeconds = 0.6`; version 0.110.0.
- `ReplicatedStorage.FirstHelpLogic`: guide step 1 text.
- `ReplicatedStorage.FeelLogic`: moment sounds split, sticky `chase_start` (`RUN TO THE SAFE
  ZONE!`), `near_catch` whoosh, honest `caught_pack` banner, new `chase_safe` moment,
  `stompInterval` and its constants.
- `ReplicatedStorage.FeelController`: sticky banner support and `clearBanner`.
- `StarterPlayer.StarterPlayerScripts.FeelRunner`: `chase_end` clears the sticky banner.
- `ServerScriptService.GameServer`: 1.5 s / 2.2 s wake split, alarm/growl split, first-pack
  warning, chase ring/stomp/whoosh cues, `chase_end` cue, transient escape flag and +10 coin
  payout at Z 380, 0.6 s catch hold, honest pack catch copy.
- `docs/FEEL.md`, `docs/UI_TEXT_V80.md`, `docs/WIKI.md`, `docs/CHANGELOG.md`, `docs/LAUNCH_DAY.md`,
  `docs/LAUNCH_KIT.md`, `docs/LAUNCH_PLAN.md`, `docs/CONTROLS_GUIDE.md` updated to match.

## Checks

- `devtools/tests/feel_tests.luau`: 12 moments, sticky `chase_start`, `chase_safe`, sound slots,
  `stompInterval` numbers, FEEL.md agreement, server cue counts.
- `devtools/tests/firsthelp_tests.luau`: guide step 1 exact text and phone fit, 0.110.0 version,
  guardian chase stages 1 to 5 checks.
- `devtools/tests/launchv47_tests.luau` and `devtools/tests/version_tests.luau`: 0.110.0
  (Roblox v106) pins and docs.
- `devtools/tests/guardian_tests.luau`, `sectionsv78_tests.luau`, `wireart_tests.luau`,
  `qcaudiov81_tests.luau`: wake 1.5 s and 2.2 s, alarm/growl split, whoosh near catch.
- `./verify.sh` must print `OVERALL: PASS (20/20 checks passed ...)`.
