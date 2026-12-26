# After Rebirth — 0.122.0 (Roblox v118)

Stages 1, 2 and 3 of the After Rebirth pass. All UI and copy only: no new parts, no new assets
or sounds, no new instances and no balance changes. The rebirth panel and the helper panel copy
are not touched in this build. Stages 4 and 5 shipped in 0.123.0: see
[docs/AFTERREBIRTH_V123.md](AFTERREBIRTH_V123.md).

Apply from the repo root with:

```
lune run devtools/afterrebirthv122/apply_afterrebirth_v122.luau --apply
```

That writes 5 script sources only: `ReplicatedStorage.GameConfig` (version bump only),
`ReplicatedStorage.FirstHelpLogic`, `ReplicatedStorage.SaveLogic`,
`ServerScriptService.GameServer` and `StarterGui.Hud.HudClient`. A dry run is the default and
reports `no changes` on a second run. No `.github` files are added.

## Pacing anchor (owner decision, 0.122.0)

The owner accepted the **live-faithful curve**. There is **no balance pass** in this build and
no pacing number changes: `GameConfig`, prices, gate Speed values, hatch timings and rewards
are exactly the ones already live in 0.121.0.

What changed is the measurement. `devtools/pacing_sim.mjs` now mirrors
`GameLogic.incomePerSecond` exactly (card income from `state.cards` with the rank 1 to 5
multipliers and Shelf, unit income with the `FirstPackHatch.Income` override and the Crew
count, rebirth multiplier and helper), models the real card grant on pack open and on stolen
hatch, the 2.5x stolen-hatch coin multiplier, the 200-unit cap (lowest duplicate sold for 25%
of 40 s of income) and Speed ring buys at any time. It compares `GameLogic.incomePerSecond`
against the sim at startup (`verifyIncomeParity`) and exits with code 2 on any mismatch.
`devtools/pacing_v70/numbers.luau` now dumps `maxUnits`, `stolenHatchCoinMultiplier` and four
income probe states for that check.

**The old 12:00 anchor is retired.** The old `first rebirth 12:00` target came from a sim that
ignored card income (and unit income from cards), so it never matched the live game. Do not
use it as a target again.

Live-faithful anchor line (owner numbers accepted for this pass):

- **First rebirth: about 3:40.**
- **Third Speed ring: 0:23.**
- **Speed gates: 0:23 / 0:28 / 0:36 / 0:47 / 1:05.**

Measured 40-seed medians (`node devtools/pacing_sim.mjs`, `PACING_MAX_HOURS=24`, no balance
changes) bracket the anchor: active — first unit 0:19, Speed ring 1 / 2 / 3 = 0:17 / 0:19 /
0:20, gates 0:21 / 0:24 / 0:30 / 0:40 / 0:56, first rebirth **3:14**, 55th unit 7:26:48,
ownEverything 7:26:50; patient — ring 3 0:27, gates 0:28 / 0:31 / 0:37 / 0:47 / 1:03, first
rebirth **4:36**, 55th unit 10:50:51, ownEverything 10:50:53. The owner anchor sits inside the
active and patient bracket and is the reference line in `docs/LAUNCH_PLAN.md` and
`docs/FEEL.md`.

## 1. Collector Rank

Nine tiers on **distinct units owned** (unique `cardId` in the saved `data.units` list). The
first and last names are owner-given; the seven middle names were chosen for this build and
stay fixed.

| Tier | Rank name | Distinct units |
| --- | --- | --- |
| 1 | Rookie | 0 |
| 2 | Reader | 3 |
| 3 | Scout | 6 |
| 4 | Collector | 10 |
| 5 | Curator | 15 |
| 6 | Archivist | 21 |
| 7 | Chronicler | 28 |
| 8 | Legend | 36 |
| 9 | Manhwa Master | 45 |

Shown in the existing goal card with the existing progress bar (`GoalTitleSize = 15`,
`GoalDetailSize = 15`; no new part and no new label).

Exact templates (`FirstHelpLogic.Texts`):

- Rank goal title: `%s · %d / %d units` → e.g. `Rookie · 0 / 55 units`,
  `Manhwa Master · 45 / 55 units`.
- Rank goal detail: `Next: %s · best zone: Zone %d` → e.g.
  `Next: Reader · best zone: Zone 6`.
- Top rank detail: `Top rank reached`.

Rules:

- The goal card shows the rank goal **instead of a gate or rebirth goal once all 55 cards are
  owned** (`state.cards` has 55 distinct ids with at least one copy). Before 55 of 55 cards the
  goal card is unchanged (hatch goal first, then gate or rebirth goal). The hatch goal stays
  first when the player owns no unit yet.
- Progress bar: `(units - tier.units) / (nextTier.units - tier.units)`, clamped 0 to 1; full
  (1) at the top rank.
- Best zone: count the cards not yet in the units list per pack zone (card id prefix `p1` to
  `p6` = Zone 1 to Zone 6). The zone with the most missing units wins; a tie goes to the
  higher zone (better cards). When no unit is missing the top rank detail `Top rank reached`
  shows instead.
- Unit count comes only from the save (`data.units`); the server passes it in the state and
  the HUD uses `FirstHelpLogic.distinctUnitCount`.
- Rank-up plays the existing chapter banner card (`ChapterCard`) with the existing chime cue
  (`level_up`, played by the server through `audioCue`), 4.5 s. Banner copy:
  - Banner line: `COLLECTOR RANK`
  - Title: the rank name (e.g. `Scout`)
  - Line: `New rank. %d / %d units.` → e.g. `New rank. 6 / 55 units.`
  - The rank-up banner is **session only and never saved** (`rankBannerShown[player]`), and
    the first rank seen on join is not announced.

## 2. Carrying countdown

While the player carries a stolen card (`CarryingCardId` attribute set), the goal card shows
the run back to the Safe Zone with the live distance in studs. The distance is measured from
the existing `HumanoidRootPart` Z to the existing Safe Zone line `GameConfig.SafeZoneZ`
(380): `round(SafeZoneZ - playerZ)`, never below 0. No new part, no new marker and no map
change.

Exact copy (`FirstHelpLogic.Texts`):

- Title: `Run back to the Safe Zone`
- Detail: `%s studs to the Safe Zone` → e.g. `75 studs to the Safe Zone`,
  `0 studs to the Safe Zone`. The number uses the game's `commaNumber` (the maximum is 380
  at Z 0, so no comma appears in normal play).

Progress bar fills as the player gets closer: `1 - distance / SafeZoneZ`, clamped 0 to 1.

Yield rules (same as the goal card already does):

- The goal card yields to the hatch prompt (`HatchPrompt == true`) and to the sticky chase
  banner. The server now sets a `ChaseBanner` player attribute at chase start and clears it on
  guardian return, guardian catch and summon distract (and sets it again when a chase resumes
  after a summon). The HUD goal card hides while `ChaseBanner == true`.
- The HUD recomputes the goal while carrying at most 10 times a second (0.1 s throttle on
  `RunService.Heartbeat`) and only while `CarryingCardId` is set; no per-frame work. The
  carried card wins over the hatch, gate, rebirth and rank goals while it lasts.

## 3. Collection complete banner

One time only per save, when all 55 cards are owned. Uses the existing chapter banner card
and the existing chime cue (`level_up`), 4.5 s.

Exact copy:

- Banner line: `COLLECTION COMPLETE`
- Title: `All 55 cards owned!`
- Line: `Every card found. Collector Rank is next.`

Flow: the server sees the 55th card in `updateStats`, marks the save flag, plays the chime
and sets the `CollectionBanner` attribute. The HUD shows the collection banner. After its
4.5 s the server hands off to the Collector Rank banner for the current rank.

Saved as one boolean, `collectionCompleteShown`. Save schema goes from v2 to **v3**:

- `SaveLogic.SaveVersion = 3`; `collectionCompleteShown` is in `Fields` and `defaults()`
  (`false`) and `sanitizeImpl()`.
- Migration: old saves without the field load as `false`, so a save that already owns all 55
  cards sees the banner once on its next update, then never again.
- A `true` flag counts as save progress (`hasProgress`) so it is never wiped.
- The server writes it and saves critical (`reason = "collection_complete"`) immediately, so
  a rejoin never shows the banner twice.

## 4. Tests

`devtools/tests/afterrebirthv122_tests.luau` (registered in `devtools/verify.mjs`) checks:

- every rank tier name, threshold and boundary, and the exact title and detail copy;
- distinct units only, best zone with the tie rule, and the rank goal at 55 of 55 cards
  replacing gate, Rebirth ready and rebirth goals (54 of 55 keeps the normal goal);
- the rank-up banner copy, existing chime cue and session-only wiring;
- the carrying countdown numbers at the Safe Zone line, 10 / 20 / 80 / 190 / 280 / 380 studs
  out, beyond the line, the buried-card spot, rounding, progress and the yield rules;
- the collection-complete banner copy, firing once per save, never twice, save v3 migration
  and the one-trigger server wiring;
- every new string fitting one line at 320 wide at 15 design px (goal card) and the chapter
  banner card sizes (banners).

`devtools/tests/pacing_v70_test.mjs` and `devtools/tests/pacingv70_tests.luau` pin the live
0.122.0 numbers and the live-faithful early pacing bands. Version pins in the other tests,
`docs/CHANGELOG.md`, `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`,
`docs/LAUNCH_KIT.md` and `docs/PHONE_LAYOUT.md` are bumped to 0.122.0 (Roblox v118).

## 5. Not tested without Studio

- The real banner screen placement over the live HUD on a phone (chapter card positions are
  unchanged, but the new copy was only checked by `GuiTheme.textFits`).
- The live Heartbeat countdown feel while a guardian chases and the hatch prompt appears in
  the same moment.
- The real once-per-save banner flow across a DataStore save and a rejoin on the live place.
- The chime level and timing with the chapter banner in the Roblox client.

## 6. Phone checklist

1. Join on a phone on a save with 0 to 6 distinct units: the goal card shows the normal goal
   until all 55 cards are owned.
2. Open the goal card area: title reads `Rookie · 0 / 55 units`, detail reads
   `Next: Reader · best zone: Zone 6` (or the next rank for your save).
3. Hatch a new distinct card: after the unit lands, the rank banner appears with banner line
   `COLLECTOR RANK`, the new rank name and `New rank. N / 55 units.` with the chime.
4. Steal a buried card: the goal card reads `Run back to the Safe Zone` and
   `<N> studs to the Safe Zone`; the number drops as you run back. Start a chase: the goal
   card hides while the chase banner shows. Trigger a hatch prompt: the goal card hides.
5. On a 55 of 55 cards save: the collection banner appears once with
   `COLLECTION COMPLETE` / `All 55 cards owned!` / `Every card found. Collector Rank is next.`,
   then the Collector Rank banner appears. Rejoin: the collection banner does not appear
   again, and the goal card reads `Manhwa Master · 45 / 55 units` style copy.
6. Check the goal card text fits one line on a 320-wide phone at 15 design px.
