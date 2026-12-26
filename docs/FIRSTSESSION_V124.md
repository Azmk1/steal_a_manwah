# Fresh session — 0.124.0 (Roblox v120), stages 1 and 2 (stages 1-3 live)

Status: stages 1 and 2 shipped in 0.124.0 (Roblox v120). Stage 3 shipped in 0.125.0 (Roblox v121)
from `docs/FIRSTSESSION_V125.md`; stages 1 to 3 are now live.

Stages 1 and 2 of the fresh-session pass. One goal: every word on the card road points at the
player's plot pad, and the carrying countdown stops saying it is done while the card cannot be
placed. UI and copy only plus one pure countdown rule: no parts added or removed, no assets or
sounds, no save field, no balance, price, timing or odds change.

Apply from the repo root with:

```
lune run devtools/firstsessionv124/apply_firstsession_v124.luau --apply
```

That writes 6 script sources only: `ReplicatedStorage.GameConfig` (version bump only),
`ReplicatedStorage.FirstHelpLogic`, `StarterGui.Hud.HudClient`, `ServerScriptService.GameServer`,
`ServerScriptService.HatchServer` and `StarterPlayer.StarterPlayerScripts.HatchClient`. A dry run
is the default and reports `no changes` on a second run. No `.github` files are added.

## Stage 1: the destination is the plot pad, not the Safe Zone

The pack opens only on the player's own plot pad. The 351-stud run to the Safe Zone hatched
nothing, so the card road now points at the plot pad. Guide steps stay 16 design px, short and
plain, and the layout of every screen is unchanged.

| Where | Before | After (0.124.0) |
| --- | --- | --- |
| Guide step 2 (`Steps[2].text`) | `Close the pack to hatch your free unit.` | `Take the cards to your plot pad and tap the ground there.` |
| Guide step 3 (`Steps[3].text`) | `Tap + on Speed: 70 coins for +31 Speed.` | `Tap + to open the Speed panel. Train on your plot treadmill.` |
| Take toast (`GameServer`) | `You took the <pack>. SPRINT to the Safe Zone!` | `You took the <pack>. Take it to your plot pad!` |
| UNITS empty state (`Texts.UnitsEmpty`) | `Take a free pack from a zone stand and open it in the Safe Zone.` | `Take a free pack from a zone stand and open it on your plot pad. The Rebirth Altar on your plot needs 1,000 Speed.` |
| Place card hint, touch (`HatchClient`) | `Tap the ground in the Safe Zone to place the card` | `Tap the ground on your plot pad to place the card` |
| Place card hint, desktop (`HatchClient`) | `Click the ground in the Safe Zone to place the card` | `Click the ground on your plot pad to place the card` |
| Place card error (`HatchServer`) | `Stand in the Safe Zone to place the card.` | `Stand on your plot pad to place the card.` |

Guide step 3 no longer says tapping `+` trains Speed: `+` only opens the Speed panel. The step
now says the Speed panel opens from `+` and that training happens on the treadmill at the
player's plot. The first Speed price (70 coins) and gain (+31 Speed) are unchanged.

**Rebirth Altar requirement:** it fit in an existing screen without new layout work, so it is
included as the second sentence of the UNITS empty state: `The Rebirth Altar on your plot needs
1,000 Speed.` The empty-state text box is 302 x 54 design px at 12 px, which holds 3 lines;
the new text needs 3 lines and still fits.

## Stage 2: the carrying countdown switch

While the player carries a stolen card the goal card keeps the studs countdown far out:
`Run back to the Safe Zone` / `<N> studs to the Safe Zone` (title and detail unchanged from
0.122.0). The Safe Zone line Z 380 is the base entrance, 325 studs before the plot pad, so the
old countdown reached `0 studs to the Safe Zone` long before the plot pad.

Now, when the distance reaches 0 (player Z at or past `GameConfig.SafeZoneZ`, including the
rounded 0 at Z 379.6) **or** the player enters the base (`FirstHelpLogic.playerInBase(x, z)` is
true: no longer in a zone lane), the card switches to:

- Title: `Take the card to your plot`
- Sub (detail): `Tap the ground on your plot pad.`
- Progress bar: full (1). The old `0 studs to the Safe Zone` text is never shown.

`FirstHelpLogic.carryGoalInfo(playerZ, inBase?)` and `FirstHelpLogic.goalInfo(state, playerZ,
carryingCard, inBase?)` keep the existing template and fit helpers. The HUD reads the root part
X and Z at most 10 times a second in the existing gated `RunService.Heartbeat` loop (still 3
Heartbeat hooks in `HudClient`, no new loop, no new part). Pure helpers: `playerInBase(x, z)`,
`carryDistance(playerZ)`, `carryGoalInfo`.

## Fit proof at 375 and 390 wide

`GuiTheme.textFits` with the live boxes and text sizes. At 375 x 667 the canvas scale is
0.9615 and every box and text size scales together; at 390 x 844 the scale is 1.0.

| String | Design box / size | 375 x 667 (scale 0.9615) | 390 x 844 (scale 1.0) |
| --- | --- | --- | --- |
| `Take the card to your plot` (26 chars, heading 0.68) | 338 x 22, 15 px | box 325.0 x 21.2, size 14.42, 33 per line, 1 line, fits | box 338.0 x 22.0, size 15.0, 33 per line, 1 line, fits |
| `Tap the ground on your plot pad.` (32 chars, body 0.52) | 338 x 20, 15 px | box 325.0 x 19.2, size 14.42, 43 per line, 1 line, fits | box 338.0 x 20.0, size 15.0, 43 per line, 1 line, fits |
| Step 2 `Take the cards to your plot pad and tap the ground there.` (57 chars, body 0.52) | 258 x 54, 16 px | box 248.1 x 51.9, size 15.38, 31 per line, 2 lines, fits | box 258.0 x 54.0, size 16.0, 31 per line, 2 lines, fits |
| Step 3 `Tap + to open the Speed panel. Train on your plot treadmill.` (60 chars, body 0.52) | 258 x 54, 16 px | box 248.1 x 51.9, size 15.38, 31 per line, 2 lines, fits | box 258.0 x 54.0, size 16.0, 31 per line, 2 lines, fits |
| Take toast `You took the Newsstand Pack. Take it to your plot pad!` (54 chars, worst pack name, body 0.52) | 334 x 40, 15 px | box 321.2 x 38.5, size 14.42, 42 per line, 2 lines, fits | box 334.0 x 40.0, size 15.0, 42 per line, 2 lines, fits |
| UNITS empty state (114 chars, body 0.52) | 302 x 54, 12 px | box 290.4 x 51.9, size 11.54, 48 per line, 3 lines, fits | box 302.0 x 54.0, size 12.0, 48 per line, 3 lines, fits |

The take toast was checked against every pack name; `Newsstand Pack` (14 characters) is the
longest. `TextSize` is never shrunk below the live size. The old far-out strings (`Run back to
the Safe Zone`, `380 studs to the Safe Zone`) still fit at both widths.

## Tests

`devtools/tests/firstsessionv124_tests.luau` (registered in `verify.mjs`) checks:

- the exact new copy strings and that the new copy is wired in the live scripts;
- the countdown switch: studs copy far out for 305 / 370 / 379.4 / 190 / 0 / -60, plot copy at
  379.6 / 380 / 400 / 705 / 5000 and when `inBase` is true, full bar, no `0 studs` copy ever,
  missing Z keeps the normal goal, carrying wins over rank and hatch goals;
- the pure base helper (`playerInBase` at zone lane, Safe Zone line, past the line, plot Z,
  outside the corridor, missing or NaN values) and HUD wiring (existing root part only, no new
  loop, Heartbeat count stays 3, no new part);
- fit proofs at 375 x 667 and 390 x 844 for both countdown strings, all three guide steps, the
  take toast for every pack and the UNITS empty state;
- no price, income, timing, odds, save or part change: the apply script writes the 6 scripts
  above only (no instances added or removed, never `GameLogic` or `SaveLogic`), `GameConfig`
  differs from the 0.123.0 copy only by the version line, gameplay constants pinned, save
  schema stays v3.

The new test failed 6 of 6 before the place patch and passed 6 of 6 after it. Version pins and
docs bumped to 0.124.0 (Roblox v120).

## Left out (not in this brief)

Took in stage 3 (0.125.0): the pull toast now reads `<card name> (<rarity>)! SPRINT to your plot
pad!` and both open-pack errors now read `Stand on your plot pad to open the pack.`

Still left alone on the wider game: the chase banner `RUN TO THE SAFE ZONE!` (running to the Safe
Zone is still the right advice while a guardian chases you), the guide-end toast `... SPRINT to
the Safe Zone.`, `GoalHatchDetail`, the SHOP note `carry it to the Safe Zone` and the INV note.

## Not tested without Studio

- The guide card and toast look on a real phone (2-line wrap of steps 2 and 3, 2-line toast).
- The countdown switch while running back with a stolen card in a real chase.
- The place hint and error on a real plot pad.
- The known pre-existing `uiv81/uiv81_wire_tests.luau` HUD line-count failure.
