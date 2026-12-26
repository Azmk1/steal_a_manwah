# First 30 Seconds V115 (0.115.0)

Date: 2026-12-26. Scope: stages 1 and 2 of the First 30 Seconds plan, published as Roblox v111.
This build was made from the owner instructions only: `docs/FIRST2MIN_V115.md` was missing from the
workspace before this file was created. Stages 3 and 4 are not in this build; decision 5 says if
only three stages ship, Stage 4 is the one to drop.

## Stage 1: an honest first 30 seconds

- **New guide copy**
  1. `Take a free pack from a stand.` (target: nearest stand pack, `PackPedestal`)
  2. `Close the pack to hatch your free unit.` (target: own plot pad, `PlotPad`)
  3. `Tap + on Speed: 70 coins for +31 Speed.` (target: HUD Speed "+" button, `SpeedPlus`)
- **Calm free first stand pack:** `GameLogic.isFreeFirstPack(data)` is true when `packsOpened == 0`
  and no pack is carried. For that one pack `GameServer.takePack` skips `guardianOnTake`, so there
  is no guardian wake, no alarm and no red banner. Later stand packs still wake the guardian, and
  buried-card guardian values are unchanged (stand 1.5 s / 12, card 0.5 s / 17.5).
  The old first-pack warning (`firstPackWarned`) is removed.
- **Correct pad toast:** `Pack secured! Step on your hatch pad to open it.` (was mouse-only wording).
- **Step 3 target:** `FirstHelpLogic.targetForStep(step)` returns the target id per step;
  `FirstHelpClient` hides the world arrow for `SpeedPlus`, and `HudClient` shows a pulsing
  `SpeedGuideGlow` stroke behind the Speed "+" button only while `GuideStep == 3`.
- **Delayed steal toast:** `FirstHelpLogic.GuideDoneToastDelay = 3.6` s (the purchase toast is
  3.5 s), sent with `task.delay` and guarded on the player still being present with `GuideStep == 0`,
  so the treadmill purchase toast is not overwritten.

## Stage 2: clear the stage for the guide

- **HUD hides during the guide:** `updateGuideHud()` hides the 8 action buttons, the Slow mode row,
  Trails, Summon (and the hidden friend/x2 buttons) while `GuideStep > 0`, and restores them from
  `HUD_FEATURES` when the guide ends.
- **Guide card:** full content width under the top bar (`GuiLayout.guideCardRect`), 366 x 100
  design px, 12 px side margins; text at **16 px design** (`GuiTheme.FirstHelp.GuideTextSize`),
  text box 54 design px tall for two lines.
- **Toast:** sits directly under the guide card while the guide runs (`GuiLayout.toastUnderGuide`),
  text at **15 px design** (`GuiTheme.FirstHelp.ToastTextSize`), box height 48 design px (two lines).
- **Goal card never overlaps toast:** `GuiLayout.keepClearOfGoal` is used by `toastAbovePull`;
  if the toast touches the goal card it moves above it when there is room, otherwise below it.
- **320-wide phone:** guide text is 16 x `GuiTheme.fitScale(320, 568)` = about 13.1 actual px
  (at least 13 px); card spans the content width.
- **Slow-mode hint deferred:** `PerfLogic.feedHint` and `slowHint` only run while `GuideStep == 0`;
  an active guide hides `slowHint` at once. Slow mode stays graphics-only; walk speed is 16 and
  slow mode never changes it.

## Hard limits kept

No balance values changed, no place layout or part edits, no new assets or uploads. First upgrade
0:19, third 1:26 and rebirth 12:00 do not move. Stolen card reward and guardian values stay as in
0.114.0. No paywalls, PvP or paid items; experience stays Private.

## Apply and tests

- Apply: `cd devtools && lune run first2minv115/apply_first2min_v115.luau --apply` (8 script
  sources only: GameConfig, FirstHelpLogic, GameLogic, GuiLayout, GuiTheme, GameServer,
  FirstHelpClient, HudClient).
- Tests: `devtools/tests/first2minv115_tests.luau` (registered in `verify.mjs`) covers the calm
  free first pack (no guardian alarm/wake/warning), corrected pad toast, delayed steal toast,
  guide copy and Speed button target, HUD hiding/returning, guide and toast not overlapping,
  goal and toast not overlapping, 16/15 px text and 320 phone readability, and deferred slow hint.
  Existing `firsthelp_tests`, `phone_layout_tests`, `feel_tests`, `qcaudiov81_tests`,
  `version_tests`, `launchv47_tests` and version pins are updated to 0.115.0 / Roblox v111.

## Stage 3 (added in 0.116.0): TRY A STEAL offer copy

The 0.115.0 plan document did not contain Stage 3 copy when the 0.116.0 build started, so the
copy was written here in the same short sentence style as the guide and the toasts, and then
shipped in `docs/FIRST2MIN_V116.md`:

- Offer title: `TRY A STEAL`
- Offer body: `A buried card is out in the zone. It pays the zone's whole card set. A guardian will chase you, so SPRINT back.`
- Buttons: `Go` and `Later`
- World marker: `BURIED CARD` and `Hold PULL`

The player word is `buried card` everywhere. Stage 3 is not in 0.115.0; it ships in 0.116.0.

## Stage 4 (added in 0.117.0): pack panel copy

The 0.115.0 plan document did not contain Stage 4 copy when the 0.117.0 build started, so the
copy was written here in the same short sentence style as the guide and the toasts, and then
shipped in `docs/FIRST2MIN_V117.md`:

- **Summary line:** `You got 9 cards. Best: Legendary.` (plain words; template
  `You got %d cards. Best: %s.`, singular `You got 1 card. Best: %s.`). Zone 6 packs show
  `You got 10 cards. Best: ... .`
- **BEST tag:** `BEST`, on the top card of the sorted panel (the rarest card).
- **First-pack button:** `HATCH UNIT`; later packs keep `OK`.
- **Sort order (display only):** Mythic, Legendary, Epic, Rare, Common.

Stage 4 is not in 0.115.0; it ships in 0.117.0.

## Result

Published as 0.115.0 (Roblox v111). Part counts unchanged: Workspace 1,967 / total 2,860,
draw-call proxies 2,884 (peak 2,888). Guide text 16 px design, toast text 15 px design.
