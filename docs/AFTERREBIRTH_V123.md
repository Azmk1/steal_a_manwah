# After Rebirth — 0.123.0 (Roblox v119), stages 4 and 5

Stages 4 and 5 of the After Rebirth pass. Stages 1, 2 and 3 shipped in 0.122.0
(`docs/AFTERREBIRTH_V122.md`). All UI and copy only: no new parts, no new assets or sounds, no
new save field, no new instances and no balance changes. Nothing playable changes. With this
build the after-rebirth plan is complete: all five stages are live.

Apply from the repo root with:

```
lune run devtools/afterrebirthv123/apply_afterrebirth_v123.luau --apply
```

That writes 3 script sources only: `ReplicatedStorage.GameConfig` (version bump only),
`ReplicatedStorage.FirstHelpLogic` (new copy templates and pure coin reset text helpers) and
`StarterGui.Hud.HudClient` (rebirth panel coin reset line, helper panel flat line). A dry run
is the default and reports `no changes` on a second run. No `.github` files are added.

## Stage 4: rebirth panel tells the truth about the coin reset

Under the existing INCOME NOW / AFTER REBIRTH block (`GameLogic.rebirthIncomePreview`, live
since 0.119.0) the rebirth panel now shows one line in the existing red warning colour
(`GuiTheme.Palette.red`, the same red the panels use for the RESETS card and warning copy).

Final wording (full wording used, not the short fallback):

- Template (`FirstHelpLogic.RebirthPanel.CoinsReset`): `Coins reset: $%s`
- Examples: `Coins reset: $49,940`, `Coins reset: $210,852`, `Coins reset: $0`.
- Pure helpers: `FirstHelpLogic.coinsResetValue(coins)` and
  `FirstHelpLogic.coinsResetText(coins)`. The value is clamped to a whole non-negative coin
  count: 0, negative, nil, bad, NaN and infinite values read `0`, so the line never shows a
  negative number or `NaN`. The number uses the same comma grouping as `GuiTheme.commaNumber`,
  the game's coin grouping elsewhere.

Fit: at 320 wide the panel content row gives a 278 px box at the panel's existing body text
size of **13 design px** (`MIN_TEXT_SIZE`, the same size as the Speed cost and payback body
lines). At 13 px the full wording fits one line, including a very large balance such as
`Coins reset: $999,999,999,999` (31 characters). So the short fallback `Resets: $%s` was **not**
used. The code keeps the full wording and `fitLabel(coinsReset, 278, 18, 13, 12, 0.52)`; the
font is not shrunk below 13 px.

Shown in all three panel states:

1. Speed below 1,000 (panel greyed, `Speed cost: 1,000 Speed` line still there): the red
   `Coins reset` line shows the live balance.
2. Speed at or above 1,000 and ready: the line shows the live balance.
3. After a rebirth: the panel rebuilds and the line shows the new live balance (close to `$0`
   right after the reset, then climbing again).

Live read: the line is not cached from panel open. The existing gated `RunService.Heartbeat`
loop at the end of `HudClient` (the 0.122.0 carrying countdown loop, no new Heartbeat hook)
checks the label while `overlay.Visible and panelKind == "rebirth"` and refreshes it at most
10 times a second (0.1 s throttle) from the live `state.coins` balance. Each time
`state.coins` changes, the label text is rewritten. The label is cleared when panel content is
cleared (`clearContent`).

## Stage 5: helper panel says helper coins do not grow with rebirths

The helper panel keeps the existing payback line `Pays back in %s` and all payback numbers.
Each of the three helper rows now shows one short line directly under the payback line, same
body size (13 design px):

- Final wording (`FirstHelpLogic.Texts.HelperNoRebirth`):
  `Helper coins do not grow with rebirths.`
- The short fallback `Helper coins stay flat after rebirth.` was **not** used: the full wording
  fits one line at 320 wide at 13 px in the 278 px row box (39 characters).
- The row height grows from 114 to 132 design px to hold the extra 18 px line; colour is the
  panel's muted body colour.
- This is the only copy change in the helper panel. Prices, the plot ring, the Helper Stand
  board, the buy point line and the payback numbers are untouched.

Truth check: `GameLogic.incomePerSecond` returns `total + GameLogic.helperIncome(data)` after
the rebirth multiplier, so helper coins stay flat across rebirths. A save with the Editor
helper pays 10 coins/s at 0 rebirths and 10 coins/s at 7 rebirths (tested).

## Tests

`devtools/tests/afterrebirthv123_tests.luau` (registered in `devtools/verify.mjs`) checks:

- the exact copy strings for stage 4 and stage 5, and that existing rebirth and helper copy is
  unchanged;
- coin reset formatting: `$49,940`, `$210,852`, `$0`, under 1,000, whole coins, large balance,
  very large balance, same grouping as `GuiTheme.commaNumber`, negatives / NaN / infinite / nil
  / bad values clamp to 0 and never show `-` or `NaN`;
- rebirth panel wiring: label created in the rebirth panel under the income block and outside
  the ready-only branches, red warning colour, 13 px fit, live loop while the panel is open at
  most 10 times a second, no extra `Heartbeat` hook (still 3);
- helper panel wiring: exact wording from shared logic, 13 px fit at 320 wide, payback and buy
  copy unchanged, row height 132;
- helper income flat across rebirths and the coin line fitting one line for the test balances;
- no price, income, save or gameplay constant changed: helper prices and incomes, rebirth
  numbers, first pack income, stolen hatch multiplier, upgrade costs, treadmill costs and
  gates, save version still 3 and no new save field, `GameConfig` differs from the 0.122.0
  copy only by the version line, and the apply script writes only the 3 scripts above.

The new test failed 6 of 6 before the place patch and passed 6 of 6 after it. Version pins in
the other tests, `docs/CHANGELOG.md`, `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`,
`docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` and `docs/PHONE_LAYOUT.md` are bumped to 0.123.0
(Roblox v119).

## Not tested without Studio

- The real rebirth panel look with all three states on a phone (colour, spacing and scroll
  position of the new line above the RESETS card).
- The live update of the coin reset line while coins tick on a real save.
- The helper panel rows at 132 design px in the real scrolling panel on a phone.
- The `uiv81/uiv81_wire_tests.luau` HUD line-count failure, which is known and expected.

## Phone checklist

1. Open the Rebirth panel (Rebirth Altar) on a phone: under INCOME NOW / AFTER REBIRTH read the
   red line `Coins reset: $<your coins>`. Wait a few seconds: the number climbs as coins come
   in.
2. Confirm the line is there when Speed is below 1,000 (greyed, with the Speed cost line), when
   Speed is at or above 1,000 (ready) and after a rebirth.
3. Open the Helper Stand / helper panel: each assistant row shows `Pays back in ...` and under
   it `Helper coins do not grow with rebirths.`, one line, same size, no clipping.
4. Check the helper prices and payback times are the same as before.
5. Check the rebirth panel's Speed cost line and RESETS / KEEPS cards are unchanged.
