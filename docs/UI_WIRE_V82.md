# UI wiring round 2 (V82)

Status: plan, tooling and tests written; place not touched (publisher applies).
Round 1 (V81, merge `7b3fda1`) put `panel_frame`, `panel_header`, `chip`, `accent_bar`,
`list_item*`, buttons, bars and the 24 icons on the panels and the top bar. This round closes the
gaps round 1 listed as open. Design and tooling only: `Place1.rbxl` is not edited here, no 3D part
is added, no instance is added or removed, nothing is published.

Locked rules: navy glass palette (#051428 to #0a1932, cyan #00d4ff, blue #1e90ff), Montserrat,
sentence case, real manhwa titles as plain text only, free packs only, no PvP, version labels
0.0.0, standard R15 rigs. Round 2 adds no new text, so the wording rules do not change.

## Inputs and outputs

| Input | Output |
| --- | --- |
| `devtools/uiv81/StarterGui.Hud.HudClient.luau` (round 1 wired HUD) | `devtools/uiv82/StarterGui.Hud.HudClient.luau` |
| `devtools/extracted/StarterPlayer.StarterPlayerScripts.PropClient.luau` | `devtools/uiv82/StarterPlayer.StarterPlayerScripts.PropClient.luau` |
| `devtools/extracted/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau` | `devtools/uiv82/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau` |

`devtools/uiv81/ReplicatedStorage.GuiTheme.luau` (built by round 1) is unchanged: every role this
round needs already exists in `GuiTheme.Art.Wire`, and all 45 ids stay 0 in `Art.AssetIds`.

`devtools/uiv82/wire_uiv82.py` is the patcher (dry run by default, `--apply` writes, each output
carries a `-- V82 wiring` marker so a second run is a no-op). `devtools/uiv82/apply_uiwire_v82.luau`
is the hand-off script (dry run by default, `--apply`, idempotent) in the same style as
`devtools/uiv81/apply_uiwire_v81.luau`. It sets four script sources in `Place1.rbxl` and nothing
else: `ReplicatedStorage.GuiTheme`, `StarterGui.Hud.HudClient`,
`StarterPlayer.StarterPlayerScripts.PropClient`, `StarterPlayer.StarterPlayerScripts.TreadmillClient`.

## Round 1 gaps that are now closed

| # | Gap | Fault found | Fix |
| --- | --- | --- | --- |
| 1 | Toasts | `toastLabel` was a plain vector `TextLabel` (corner + stroke only) | `ARTW.glass(toastLabel, wire.Frame.panel)`; layout, 42 px height, padding and 13 px floor unchanged |
| 1 | Hatch result card | `resPanel`, `resHeader`, `resHeaderLine`, card tiles and `RarityBar` were all vector | `panel_frame` on `resPanel`, `panel_header` on `resHeader`, `accent_bar` on the header rule and on the rarity bar (tinted by rarity colour), `list_item` on each card tile, `chip` + pack icon tile in the header (`ResTile`), title and sub shift right when the tile is on |
| 1 | Coin pop | `claimDailyFlow` called `popLabel(cashValue, 1.15)` only (no art) | new `ARTW.coinPop(cashChip, "+$N")`: `chip` 9-slice + `coin` icon + 13 px label, rises 32 px and fades over 1.1 s, one pop at a time; returns false while the id is 0 and `popLabel` stays as fallback |
| 1 | Daily claim banner | `dailyBanner` was a vector glass card, text 12 px literal | `panel_frame` art, `chip` + `check` icon tile (`DailyBannerTile`) in front, label text width 284 to 254 when the tile is on, text size `MIN_TEXT_SIZE` |
| 1 | Welcome-back card | `comebackCard` was vector | `panel_frame` art, `chip` + `star` icon tile (`ComebackTile`) beside the title, title shifts from x 16 to 52 |
| 1 | Return card | `returnCard` was vector | `panel_frame` art, `chip` + `star` icon tile (`ReturnTile`), title shifts from x 16 to 48 |
| 2 | Gate banner / prompt, altar sign, plot board, zone labels | all world signs were vector frames in the place, no script touched them | new `W82` world kit in `PropClient` (same lookups as `ARTW`, all through `GuiTheme`) plus `decorateSigns`: `panel_frame` on gate banners, altar sign, plot boards and zone labels; `panel_header` on zone label top bands; `accent_bar` on plot board header rules; `chip` + icon tiles (gate `lock`, gate prompt `speed`, altar `rebirth`, plot board `units`, zone label `ranks`); gate speed prompt gets a `chip` behind the text and a `speed` icon in front |
| 2 | Treadmill ring labels | `TreadmillPlate`, `SpeedRingLabel`, `HelperStationLabel` were vector billboards built in `TreadmillClient` | `W82` world kit in `TreadmillClient`: `panel_frame` on the plate panel and on both machine boards, `bar_track` / `bar_fill` on the train bar, `chip` + `speed` icon tile on the plate and speed ring, `chip` + `star` icon tile on the helper station |
| 3 | SlowSwitch | the knob was a vector `Knob` frame; the toggle PNG also carries a knob, so art-on showed two knobs | new `ARTW.toggle(button, on)`: drops the vector `Knob`, disables the vector gradient, swaps `toggle_on` / `toggle_off`, and slides the image 10 px from the travel side with a 0.14 s tween when the state flips; id 0 keeps the vector knob slide |
| 4 | Small HUD chrome | `topBar`, `speedChip`, `cashChip`, `goalCard` and `slowHint` were still vector | `panel_frame` on `topBar` and `slowHint`, `chip` on `speedChip` and `cashChip`, `list_item` on `goalCard`; left alone on purpose: `slowRow`, the slow switch, the small round `+` / gear buttons, `friendRow`-style pills and the action grid (pill radius 100 or 36 px tiles, the 9-slice chip and row art do not fit) |
| 5 | Id-0 fallback | new helpers must not draw without ids | `ARTW.glass/icon/tile/toggle/coinPop` and `W82.frame/icon/tile` all return nil/false while the id is 0 or `GuiTheme.Art.Wire` is missing; every vector look stays as it was |
| 6 | Tests | round 1 tests only covered V81 | `devtools/uiv81/uiv81_wire_tests.luau` reads the V82 HUD and adds checks 29 to 45 (see below) |
| 7 | Renders | round 1 had six panels only | `devtools/uiv82/wire_uiv82_render.py` re-renders the six panels plus one toast, one result pop-up and one world billboard at 390x844 into `promo/ui_wire_v82/`, with a before/after contact sheet and `wire_report.txt` |
| 8 | Plan | none | this file |
| 9 | Sync | none | whitelist route: helper branch + temporary workflow, three-dot diff, merge `--no-ff`, branch and workflow deleted |
| 10 | Gate | none | `devtools/verify.sh` run in the temporary workflow |

## Assets used (round 2 additions per screen)

| Screen / sign | panel_frame | panel_header | accent_bar | chip | list_item | icons |
| --- | --- | --- | --- | --- | --- | --- |
| Toast | yes | | | | | |
| Result pop-up | yes | yes | header rule, rarity bar | header tile | card tiles | pack |
| Coin pop | | | | pop chip | | coin |
| Daily claim banner | yes | | | banner tile | | check |
| Welcome-back card | yes | | | title tile | | star |
| Return card | yes | | | title tile | | star |
| HUD top bar / chips / goal / slow hint | yes | | | chips | goal card | |
| Gate banner | yes | | | tile | | lock |
| Gate speed prompt | | | | prompt chip | | speed |
| Altar sign | yes | | | tile | | rebirth |
| Plot board | yes | | header rule | tile | | units |
| Zone label | yes | yes | | tile | | ranks |
| Treadmill plate | yes | | | tile | | speed |
| Speed ring label | yes | | | tile | | speed |
| Helper station label | yes | | | tile | | star |

No new asset is invented; every name is from `GuiTheme.Art.Wire` or `GuiTheme.Art.Icons`.

## Tests added (uiv81_wire_tests.luau)

Existing checks 1 to 28 stay (check 5 line-growth limit raised, check 23 made independent of whether
the publisher has already applied round 1). New checks, one per fault above:

29. V82 HUD carries the marker, stays under the line growth limit, keeps `MIN_TEXT_SIZE = 13`.
30. No raw `rbxassetid` in the V82 HUD, `PropClient` or `TreadmillClient`.
31. Toast gets `panel_frame` through `ARTW.glass` and keeps padding and height.
32. Daily banner: `panel_frame` art, `DailyBannerTile` with `check`, text width and position shift.
33. Welcome-back card and return card: `panel_frame` art, `star` tile, title shift.
34. Result pop-up: `panel_frame`, `panel_header`, `accent_bar` rule, `list_item` tiles, rarity
    `accent_bar` tint, `ResTile` with `pack`, title/sub shift works in `showResults`.
35. Coin pop: helper exists; id 0 returns false and keeps `popLabel`; ids set create one `CoinPop`
    with `chip` art, `coin` icon and a 13 px label; a second call replaces the first.
36. SlowSwitch runtime: ids 0 keep the vector Knob and slide it; ids set destroy the Knob, show
    `toggle_on` / `toggle_off` and slide the image on a state flip.
37. Small HUD chrome: `topBar`, `speedChip`, `cashChip`, `goalCard` and `slowHint` carry art; the
    pills that were left alone still have no art.
38. World signs: `PropClient` decorates gate, gate prompt, altar, plot board and zone label through
    `W82` (GuiTheme only, id-0 safe, idempotent attribute); `TreadmillClient` does the plate, the
    speed ring and the helper station plus the train bar.
39. World kit runtime: `W82.frame/icon/tile` return nil at id 0; with ids set they add `W82Art`,
    `W82Icon`, the chip tile with a square aspect constraint, and keep one `W82Art`.
40. Check that no world sign script writes a raw image id and that all lookups call
    `theme.imageUrl` / `theme.slice`.
41. `apply_uiwire_v82.luau`: dry run reports the pending count and writes nothing; `--apply` writes
    four sources once; a second run reports no changes; instance and part counts unchanged.
42. Render output in `promo/ui_wire_v82/`: six panels, toast, result pop-up, world billboard, after
    sheet, before/after sheet, report gates (panels 6, extras 3, min text 13, failures 0).
43. `promo/ui_wire_v82/README.md` records the locked rules and group 5809182.
44. `docs/UI_WIRE_V82.md` lists the plan items and the apply steps.
45. `Art.AssetIds` still all 0 (already check 28; kept as the last gate).

## Apply steps for the publisher

From `devtools/` (order matters: round 1 first if it is not applied yet):

1. `lune run uiv81/apply_uiwire_v81.luau ../Place1.rbxl` - dry run, read the count.
2. `lune run uiv81/apply_uiwire_v81.luau ../Place1.rbxl --apply` - round 1 GuiTheme + HUD.
3. `lune run uiv82/apply_uiwire_v82.luau ../Place1.rbxl` - dry run, read the count (4 on an
   untouched place).
4. `lune run uiv82/apply_uiwire_v82.luau ../Place1.rbxl --apply` - writes GuiTheme, HudClient,
   PropClient, TreadmillClient.
5. Re-run step 4: it must print `UI wire V82: no changes (already applied)`.
6. Publish. Until the 45 ids are filled in `GuiTheme.Art.AssetIds` the build draws the old vector
   look; after the ids are filled the new frames, chips and icons turn on with no script change.

## Not verified

- No Studio play run, no live place publish, no phone run (design and tooling only).
- Renders are Pillow mock-ups from the real `assets/ui_v81` PNGs at the wired layout sizes; they are
  not Roblox engine frames.
- `Place1.rbxl` is not patched in this branch; the publisher applies it.
