# Fresh session — 0.125.0 (Roblox v121), stage 3

Stage 3 of the fresh-session pass, plus the two leftover strings that still sent the player to the
Safe Zone. UI and copy only: no parts added or removed, no assets or sounds, no save field, no
balance, price, timing or odds change.

Apply from the repo root with:

```
lune run devtools/firstsessionv125/apply_firstsession_v125.luau --apply
```

That writes 7 script sources only: `ReplicatedStorage.GameConfig` (version bump only),
`ReplicatedStorage.FirstHelpLogic` (one shared offer rule), `StarterGui.Hud.HudClient`,
`StarterPlayer.StarterPlayerScripts.HatchClient`, `StarterPlayer.StarterPlayerScripts.TreadmillClient`,
`ServerScriptService.HatchServer` and `ServerScriptService.GameServer`. A dry run is the default
and reports `no changes` on a second run. No `.github` files are added.

## Stage 3a: the steal offer never sits on live buttons

`FirstHelpLogic.stealOfferShowing(stealOffer, guideStep)` returns true only when the server
`StealOffer` attribute is true and `GuideStep == 0`. The HUD offer card already used that rule;
now it also drives the touch PULL and TRAIN buttons:

- `HatchClient`: `showButton` adds `and not offerUp`; `stealButton.Visible = showButton` is the
  existing per-frame `Visible` path, same as the guide hiding for HUD buttons.
- `TreadmillClient`: `showTrain` adds `and not offerUp`; `trainButton.Visible = showTrain` is the
  same existing path. It requires `FirstHelpLogic`.
- `HudClient`: `showOffer` calls the shared helper instead of repeating the condition.

Nothing else is hidden and the offer card copy, buttons and layout are unchanged. The buttons come
back on the next frame when the offer closes: Go and Later both clear `StealOffer` on the server,
and the server also clears it when the offer closes on its own (guide start, card stolen, reset).

## Stage 3b: the slow-mode hint never lands on the goal card

`HudClient` adds one local flag `slowHintOpen` (no save field, no new state table). While the
automatic SLOW MODE hint shows (`slowHint.Visible = true`), the flag is set and `updateGoalCard()`
runs; `showGoal` adds `and not slowHintOpen`. `hideSlowHint()` clears the flag and calls
`updateGoalCard()` when the hint was open, so the goal card returns from the same `lastGoal`
source (`FirstHelpLogic.goalInfo(state, currentPlayerZ(), ...)` updated on the existing gated
refresh), including after the once-per-session hint is gone.

## Stage 3c: the three leftover strings

| Where | Before | After (0.125.0) |
| --- | --- | --- |
| Pull toast (`HatchServer`) | `<card name> (<rarity>)! SPRINT to the Safe Zone and place it.` | `<card name> (<rarity>)! SPRINT to your plot pad!` |
| Open-pack error 1 (`GameServer`, wrong plot) | `Stand in the Safe Zone to open the pack.` | `Stand on your plot pad to open the pack.` |
| Open-pack error 2 (`GameServer`, off pad) | `Stand in the Safe Zone to open the pack.` | `Stand on your plot pad to open the pack.` |

The pull toast drops `and place it.` so the longest card name (`Why Raeliana Ended Up at the Duke's
Mansion (Rare)!`) fits the 334 x 40 toast box at 375 and 390 wide. Left alone: the chase banner
`RUN TO THE SAFE ZONE!`, the guide-end toast, `GoalHatchDetail`, the SHOP note and the INV note.

## Fit proof (375 x 667 and 390 x 844)

Toast box 334 x 40 at 15 design px, body char width 0.52 (`GuiTheme.virtualSize` / `textFits` /
`fitTextSize`), the same helpers as 0.124.0:

- Pull toast, every one of the 55 cards: the longest string is 78 characters, 2 lines
  (`ceil(78 / 42) = 2`), height 2 x 15 x 1.22 = 36.6 <= 40. Fits at both widths.
- Open-pack error `Stand on your plot pad to open the pack.` (40 characters): 1 line,
  height 15 x 1.22 = 18.3 <= 40. Fits at both widths.

## Apply and tests

- Apply: `cd devtools && lune run firstsessionv125/apply_firstsession_v125.luau --apply` (7 script
  sources only, idempotent).
- Tests: `devtools/tests/firstsessionv125_tests.luau` (registered in `verify.mjs`) checks the
  exact copy and the unchanged strings, the shared offer rule, PULL/TRAIN hiding and return paths,
  the slow hint goal card hide/restore wiring and same goal source, the 375 and 390 fit proofs,
  and no balance, price, timing, odds, save or part change.
- The new test failed 4 of 7 before the place patch and passed 7 of 7 after it. Version pins and
  docs bumped to 0.125.0 (Roblox v121).

## Not tested without Studio

- The offer card over hidden PULL/TRAIN on a real phone, and the buttons returning after Go, Later
  and auto-close.
- The slow-mode hint hiding the goal card on a real low-FPS phone and the goal card returning after
  NO THANKS / TURN ON SLOW MODE.
- Real pull-toast and open-pack-error text on a phone.
- The known pre-existing `uiv81/uiv81_wire_tests.luau` HUD line-count failure.
