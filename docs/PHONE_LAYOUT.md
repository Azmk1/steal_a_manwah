# Phone layout audit — Steal a Manhwa Pack (place v30)

Date: 2026-12-23. Scope: HUD, the six action buttons, timers, toasts, the PACK, UNITS, INV, SHOP,

0.125.0 Fresh session (stage 3): no layout change and no new part. While the TRY A STEAL popup is up, the touch PULL and TRAIN buttons are hidden (same `Visible` path as the guide hiding) and they return from their live rules when the offer closes. While the automatic SLOW MODE hint is visible the goal card hides and returns when the hint goes. The pull toast uses 15 design px in the 334 x 40 box: the longest card name `<card name> (<rarity>)! SPRINT to your plot pad!` wraps to 2 lines and fits at 375 and 390; the open-pack error `Stand on your plot pad to open the pack.` fits one line. Fit proof is in docs/FIRSTSESSION_V125.md.

0.124.0 Fresh session (stages 1 and 2): no layout change and no new part. Guide steps 2 and 3 use the live 16 design px text and wrap to 2 lines in the 258 x 54 design px step box (31 characters per line at 390 wide; at 375 wide the canvas scale is 0.9615 and boxes and text scale together). The take toast uses 15 design px and wraps to 2 lines in the 334 x 40 box. The UNITS empty state uses 12 design px and wraps to 3 lines in the 302 x 54 box. The goal card keeps its 72 design px height and 15 design px title and detail; the countdown switch reuses the same goal card (no new label or part). Fit proof at 375 and 390 is in docs/FIRSTSESSION_V124.md.

0.123.0 After Rebirth (stages 4 and 5): no layout rebuild and no new part. The rebirth panel adds one red 13 design px body line `Coins reset: $<coins>` (fits one line in the 278 px row box at 320 wide; max tested balance `$999,999,999,999`); each helper row grows from 114 to 132 design px to hold one 13 design px body line `Helper coins do not grow with rebirths.` under the payback line (fits one line in the 278 px box at 320 wide); no font is shrunk below 13 px.

0.122.0 After Rebirth (stages 1 to 3): no layout change and no new part. The goal card keeps its 72 design px height and 15 design px title and detail (`GoalTitleSize = 15`, `GoalDetailSize = 15`) and now shows the Collector Rank goal (`Rookie · 0 / 55 units`, `Next: Reader · best zone: Zone 6`, `Top rank reached`) and the carrying countdown (`Run back to the Safe Zone`, `<N> studs to the Safe Zone`), all checked to fit one line at 320 wide with `GuiTheme.textFits`. The rank-up and collection-complete banners reuse the existing chapter banner card sizes (`ChapterWidth = 366`, `ChapterBannerSize = 13`, `ChapterTitleSize = 18`, `ChapterLineSize = 14`) and fit at 320 wide.

0.117.0 First 30 seconds (stage 4): the pack result panel sorts cards best first, puts a `BEST` tag at the top-right of the first (rarest) card, and shows one plain summary line (`You got 9 cards. Best: Legendary.`, template `You got %d cards. Best: %s.`) in the header. The summary fits without clipping on a 320 x 568 phone at 13 px (`GuiTheme.resultSummaryWidth`), and the single result column keeps cards at least 180 px wide with 12 px readable text. The first pack shows `HATCH UNIT` and later packs show `OK`; both use the existing 42 px minimum result button height.

0.116.0 First 30 seconds (stage 3): the TRY A STEAL offer card uses `GuiLayout.stealOfferCardRect` below the top HUD rows and above Roblox's jump button, with 44 px touch targets on small phones, and it never shows while `GuideStep > 0` (the guide card stays untouched). The focused ring uses the existing hatch ring texture and `FirstHelpLogic.focusRingPixels`, at least 110 px on a 320 x 568 phone and always larger than the projected card plus padding so the card face stays readable. The world marker reads `BURIED CARD` and `Hold PULL`, shows from 26 studs away and hides at 10 studs where the real buried card takes over.

0.115.0 First 30 seconds (stage 2): during the 3 guide steps the guide card spans the full content width under the top bar (`GuiLayout.guideCardRect`) at 16 px design text, the toast sits directly under it (`GuiLayout.toastUnderGuide`) at 15 px design text in a 48 design px box, and `GuiLayout.keepClearOfGoal` keeps the goal card and toast from ever overlapping. On a 320 x 568 phone the guide text is about 13.1 actual px. The HUD action grid and Slow mode/Trails/Summon buttons are hidden while the guide runs. The slow-mode hint waits until after the guide.

Version note: the audit started on place v28 (main `1d0844e`). Before it was committed, main moved
to `f28f7d8`, the published balance tuning pass (v30): the placed `HudClient` now hides four HUD
rows behind `HUD_FEATURES` (friends row, x2 button, timers, tools), upgrades get per-upgrade caps
(Treadmill and Shelf 25, Luck 8, Grip 4) and rebirth needs 1000 Speed. `GuiTheme` and every layout
number are unchanged, and a fresh v30 place dump shows the same ScreenGui, billboard and prompt
sizes. This report uses the current v30 numbers; section D lists the rows hidden today and what
to do before enabling them.

Method: read the source and the place dumps (v28 and v30); no Studio or device playtest. Sources:
`devtools/gui/GuiTheme.luau`, `devtools/gui/HudClient.luau`, `devtools/gui/apply_gui.luau`
(HatchGui, TreadmillGui, MovementGui), `devtools/hatch/HatchClient.luau`,
`devtools/treadmill/TreadmillClient.luau`, `devtools/extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau`,
`devtools/propinsert/PropClient.luau`, `PropServer.luau`, `ReplicatedStorage.PropCatalog.luau`,
and a read-only dump of the 70,844 instances in `Place1.rbxl` (`inspect_gui.luau`).
`promo/gui/*.png` are AI mockups; they were used for layout intent only, not as measurements.

Nothing in this change edits `Place1.rbxl`, art, colours or gameplay values. The helpers were first staged at `devtools/layout/ReplicatedStorage.GuiLayout.luau`; in 0.33.0
they are applied to `Place1.rbxl`, `devtools/extracted/ReplicatedStorage.GuiLayout.luau` exists,
and `HudClient` and the prompt scripts require them. See the v33 status section at the end of
this file.

## Three worst phone problems

1. **Hatch and Treadmill prompts: the raw prompt layer sits behind the HUD and hangs off small
   phones.** The place hint ("Tap the ground in the Safe Zone to place the card", 340x42 at y 120–162)
   is hidden behind the HUD action buttons at both sizes. At 320x568 the steal ring (y 84–208) is
   behind the action grid (y 90.3–177.2) and the slow-mode row (y 182.2–213.3), the steal hint
   overlaps the ring and the action row, both 340 px hint labels hang 10 px off each side, and the
   toast (y 301.9–334.8) covers the top 31 px of PULL and TRAIN (y 304–392) while it shows. Raw
   HatchGui, TreadmillGui and MovementGui have DisplayOrder 0 and no UIScale.
2. **Every panel reaches under Roblox's jump button.** Raw panel bottom-right overlaps the jump
   circle by 19 px at 390x844 and 32.5 px at 320x568, so taps there jump instead of scroll or tap.
3. **Touch targets and labels are too small, and get worse at 320x568.** Visible HUD: SpeedPlus
   32x32, SettingsButton 36x36, SlowSwitch 26 px high; the six action buttons are 41.0 px high at
   320. Panels: CloseButton 36x36, UNITS HIDE and SELL 30 px high (the SELL $150 label shrinks to
   7 px, 5.7 px real at 320), BuyHelper 40 px high, Buy_* 42 px high and 34.5 px at 320. Most HUD
   and panel labels are 8–12 px at 390 and 0.82x smaller at 320 (action labels 9.8 px).

**Smallest visible touch target: `SpeedPlus` ("+" in the speed chip, top bar) — 32x32 px at
390x844 and 26.3x26.3 px at 320x568.** `SlowSwitch` is the thinnest visible control at 26 px high
(21.3 px at 320x568). The smallest built target is `FriendPlus` at 28x28 px (23.0x23.0 px at
320x568), but the friends row is hidden in current main (section D). See the touch-target rows
below.

## Scale model

`GuiTheme.fitScale`: `s = min(1.35, vw / 390, vh / 620)`. The HUD root is a 390-wide design canvas
with `UIScale = s` and `IgnoreGuiInset = true`; raw ScreenGuis (HatchGui, TreadmillGui, MovementGui)
have no scale. Panels: phone `w = clamp(vw - 24, 320, 460)`, `h = clamp(vh - 150, 400, 720)`;
desktop/tablet `w = clamp(vw * 0.62, 560, 860)`, `h = clamp(vh - 96, 420, 640)` (design px).

| Screen | s | Virtual canvas | Panel (design) | Panel (px) | Panel rect (px) | Jump circle (px) |
| --- | --- | --- | --- | --- | --- | --- |
| 390x844 phone | 1.0000 | 390.0 x 844.0 | 366 x 694 | 366.0 x 694.0 | x 12–378, y 75–769 | x 304–374, y 750–820 |
| 320x568 small phone | 0.8205 | 390.0 x 692.3 | 366 x 542.3 | 300.3 x 444.9 | x 9.8–310.2, y 61.5–506.5 | x 234–304, y 474–544 |
| 1024x768 tablet | 1.2387 | 826.7 x 620.0 | 560 x 524 | 693.7 x 649.1 | x 165.2–858.8, y 59.5–708.5 | x 938–1008, y 674–744 |
| 1920x1080 desktop | 1.3500 | 1422.2 x 800.0 | 860 x 640 | 1161.0 x 864.0 | x 379.5–1540.5, y 108–972 | x 1834–1904, y 986–1056 |

At 320x568 every HUD design pixel is 0.8205 real px, so a 12 design px label draws at 9.8 px and a
50 design px button is 41.0 px tall. Raw ScreenGui pixels do not shrink: PULL is 88 px on both phones.

## Safe areas

- **Roblox top bar:** about 36 px at the top. `GuiLayout.safeBounds(vw, vh)` removes `TOP_BAR = 36`
  from the top by default; left/right/bottom follow the insets passed in (device cutouts, or
  `bottom = 70 + 24` to clear the jump circle).
- **Roblox jump button:** about a 70 px circle, 16 px from the right edge and 24 px from the bottom
  edge (`JUMP_MARGIN_RIGHT = 16`, `JUMP_MARGIN_BOTTOM = 24`). Zone: x `vw-86 .. vw-16`,
  y `vh-94 .. vh-24`. At 390x844 that is x 304–374, y 750–820; at 320x568 x 234–304, y 474–544.
- **Safe bounds with jump clearance** (`top = 36`, `bottom = 94`): 390x844 → 390 x 714 (y 36–750);
  320x568 → 320 x 438 (y 36–474); 1024x768 → 1024 x 638 (y 36–674); 1920x1080 → 1920 x 950 (y 36–986).
- Panels after `GuiLayout.centerPanel` in those bounds: 390 → 366 x 694 at y 46–740; 320 → 300.3 x 438
  at y 36–474; 1024 → 693.7 x 638 at y 36–674; 1920 → 1161 x 864 at x 379.5–1540.5, y 79–943.
  All four clear the jump circle and the top bar.

Note: the 36 px and 70 px figures are practitioner targets (see `docs/ROBLOX_PLAYBOOK.md` UI-3);
real `CoreUISafeInsets` and the jump size differ per device, so pass measured insets to `safeBounds`.

## A. Will block play

Sizes are real screen pixels. "390" = 390x844, "320" = 320x568.

| Screen | Element | 390x844 (px) | 320x568 (px) | Verdict | One-line fix |
| --- | --- | --- | --- | --- | --- |
| Hatch | PlaceHint ("Tap the ground in the Safe Zone to place the card", 45 chars) | 340 x 42 at x 25–365, y 120–162; hidden behind the HUD action buttons (y 110–160) | 340 x 42 at x -10–330, y 120–162; hidden behind action buttons (y 90.3–177.2); cut 10 px each side | Block: HUD action grid (DisplayOrder 20) covers HatchGui (DisplayOrder 0); the prompt is unreadable at both sizes | Show it in the HUD toast slot (y 368) or parent it to the HUD root below the tool row and pass it through `GuiLayout.clampPanel(rect, safeBounds(vw, vh))`. |
| Hatch | RingRoot steal ring | 124 x 124 at x 133–257, y 360–484; clear of the grid, top 40 px under the toast row (y 368–408) while a toast shows | 124 x 124 at x 98–222, y 84–208; behind the action grid (y 90.3–177.2) and the slow-mode row (y 182.2–213.3, x 9.8–132.9) | Block at 320: raw bottom offset 360 on a 568-tall screen pushes the ring behind the HUD | Anchor raw prompts from the scaled virtual canvas (or give HatchGui the HUD `UIScale`) and keep the ring between the HUD rows (y > 408 design) and the movement buttons. |
| Hatch | StealHint ("Hold PULL to steal the card", 26 chars) | 340 x 30 at x 25–365, y 450–480; overlaps the ring bottom 30 px | 340 x 30 at x -10–330, y 174–204; cut 10 px each side, overlaps ring bottom 30 px and action row bottom 3 px (y 177.2) | Block at 320 (off screen); overlaps the ring at both sizes | `clampPanel(raw, safeBounds(vw, vh))` and offset it 38 px above the ring top or pin it above PULL. |
| 320 only | PULL / TRAIN vs HUD toast | PULL x 288–376, TRAIN x 192–280, y 580–668; toast x 12–378, y 368–408 → no contact | PULL x 218–306, TRAIN x 122–210, y 304–392; toast x 9.8–310.2, y 301.9–334.8 | Block at 320: the visible toast (HUD order 20) covers the top 31 px of both tap targets for 3.5 s | Put the toast in the HUD stack above the bottom button band, or lift PULL/TRAIN from `safeBounds` above the movement row on short screens. |
| Panels: PACK, UNITS, INV, SHOP, INDEX, REBIRTH, SPEED/UPGRADES, helpers, settings, results | Panel body | 366 x 694 at x 12–378, y 75–769; jump circle y 750–820 → 19 px overlap | 300.3 x 444.9 at x 9.8–310.2, y 61.5–506.5; jump circle y 474–544 → 32.5 px overlap | Block: the bottom-right corner (scroll end, last row edge) sits under Roblox's jump button, so taps there jump instead | In `relayout()` size and position the panel and the results panel with `GuiLayout.centerPanel(panelW * s, panelH * s, safeBounds(vw, vh, { bottom = 94 }))` (screen px), or divide the insets by `s` and work in design px. |
| HUD top bar | SpeedPlus "+" | 32 x 32 at x 127.7–159.7, y 58–90 | 26.3 x 26.3 at x 104.8–131.1, y 47.6–73.8 | Block: under 44 px at both sizes | `GuiLayout.touchTargetSize(32, s)` → 44 at 390, 53.6 design (44 px) at 320. |
| HUD top bar | SettingsButton | 36 x 36 at x 336–372, y 56–92 | 29.5 x 29.5 at x 275.7–305.2, y 45.9–75.5 | Block | `GuiLayout.touchTargetSize(36, s)`. |
| HUD utility | SlowSwitch | 52 x 26 at x 19–71, y 228–254 | 42.7 x 21.3 at x 15.6–58.3, y 187.1–208.4 | Block: thinnest control (26 px; 21.3 at 320) | `GuiLayout.touchTargetSize(26, s)`; extend the hit box to the full 38-high row. |
| HUD actions | PACK, UNITS, INV, SHOP, INDEX, REBIRTH | 118 x 50 at y 110–160 and y 166–216 (pass) | 96.8 x 41.0 at y 90.3–131.3 and y 136.2–177.2 | Block at 320: 41 px tall | `GuiLayout.touchTargetSize(D.ActionHeight, s)`; re-stack the utility/status rows from row bottoms, because 44 px rows need 56 design at 0.82 and collide with `UtilityY = 222`. |
| All panels | CloseButton | 36 x 36 at panel right 8, top 7 | 29.5 x 29.5 | Block | `GuiLayout.touchTargetSize(36, s)`. |
| SPEED / UPGRADES | Tabs SPEED, UPGRADES | 155 x 38, row 38 high | 127.2 x 31.2 | Block | `GuiLayout.touchTargetSize(38, s)`. |
| SPEED / UPGRADES | BuyTreadmillLevel / TREADMILL MAX | 286 x 46 | 234.7 x 37.7 | Block at 320 | `GuiLayout.touchTargetSize(46, s)`. |
| SPEED / UPGRADES | OpenBoard "OPEN UPGRADE BOARD" | 302 x 46 | 247.8 x 37.7 | Block at 320 | `GuiLayout.touchTargetSize(46, s)`. |
| SHOP / UPGRADES | Buy_* upgrade buttons | 104 x 42 | 85.3 x 34.5 | Block | `GuiLayout.touchTargetSize(42, s)`. |
| Settings | MuteToggle "SOUND: ON/OFF" | 132 x 42 | 108.3 x 34.5 | Block | `GuiLayout.touchTargetSize(42, s)`. |
| Settings | Volume - and + | 44 x 44 | 36.1 x 36.1 | Block at 320 | `GuiLayout.touchTargetSize(44, s)`. |
| UNITS | HIDE (solo 139 x 30, duplicate 66 x 30) and SELL $n (duplicate 67 x 30) | 30 px high | 24.6 px high | Block: 30 px tall at 390 too | `GuiLayout.touchTargetSize(30, s)`; give the buttons 36 design px height and a full-width row on phones. |
| UNITS | SELL $150 label inside the 67-wide button | Fits only at the 7 px minimum label size | 7 design px → 5.7 px real | Block: label far under 12 px and 1.4 px from overflow (longer values clip) | Wrap to 2 lines at 12 px, or label the button "SELL" and show the value in the card. |
| UNITS | SellDup_* | 104 x 36 | 85.3 x 29.5 | Block | `GuiLayout.touchTargetSize(36, s)`. |
| Helpers | BuyHelper_* BUY $265,000 | 108 x 40 | 88.6 x 32.8 | Block | `GuiLayout.touchTargetSize(40, s)`. |
| REBIRTH | ConfirmRebirth | 302 x 50 | 247.8 x 41.0 | Block at 320 | `GuiLayout.touchTargetSize(50, s)`. |
| REBIRTH | HeroNote (77 chars) | Fits only at 7 px, 1 line | 5.7 px | Block: 77-char note fits only at the 7 px floor | Set 12 px minimum and wrap to 2–3 lines (row grows). |
| REBIRTH | Hero labels: SPEED NEEDED 9 px, READY pill 8→7 px, Now 16→10 px | 9 / 8 / 16 | 7.4 / 6.6 / 13.1 | Block: captions and pill under 12 px | min 12 px for captions; Now row 16 px is fine. |
| PACK results | ResClose "OK" | 140 x 42 | 114.9 x 34.5 | Block | `GuiLayout.touchTargetSize(42, s)`. |
| PACK results | Tile title 12→8 px and info line 10→8 px in 78-high rows | 12 / 10 | 9.8 / 8.2 | Block at 320; the longest name "Why Raeliana Ended Up at the Duke's Mansion" (43 chars) hits the 8 px floor at 390 too | min 12 px, 2-line title, taller row. |
| HUD top bar | Text: SpeedCaption 9 px, IncomeValue 12→8 px, HelperIncomeValue 10→7 px | 9; 12 max, 8 min; 10 max, 7 min | 7.4; 9.8 max, 6.6 min; 8.2 max, 5.7 min | Block: captions and the income rows drop under 12 px at both sizes | Fixed labels at 12 px and `fitLabel` minimum 12; shorten the helper row ("+$x/s HELP"). |
| HUD utility | Text: SlowLabel 9 px | 9 | 7.4 | Block: label under 12 px at both sizes | min 12 px. |
| HUD actions | Text: labels 12 px (REBIRTH 11 px), FREE badge 10 px | 12, 11, 10 | 9.8, 9.0, 8.2 | Block at 320: every action label under 12 px | min 12 px labels; badge text 12 px. |
| HUD toast | Text: server message (e.g. 58 chars), `TextWrapped=false`, fit 13→9 px | 13 max; a 58-char line shrinks to about 11 px | About 9.1 px | Block for long messages: text drops under 12 px (fits the width by shrinking) | Set `TextWrapped=true`, 2 lines, `fitLabel(..., 334, 2 lines, 13, 12)`. |
| INV | Text: InvNote 11→8 px (286 x 48 box), line rows 12→8 px (276 x 22 box) | 11; 12 | 9.0; 9.8 | Block: note and long lines under 12 px | min 12 px, wrap the note to 3 lines and grow the row. |
| UNITS | Text: hint 10 px, rarity 8.6→7 px, longest card title fits 11 px | 10; 8.6; 11 | 8.2; 7.1; 9.0 | Block: rows under 12 px | min 12 px; hint box 26 high only fits 10 px, so give it 40 px. |
| SHOP | Text: shape and odds 10 px wrapped, duplicate card names hit 8 px, section headings 9–10 px | 10; 8; 9 | 8.2; 6.6; 7.4 | Block: long duplicate names need 19.5 px in an 18-high box (clipped) and the rest is tiny | Duplicate row height ≥ 26 px and min 12 px text. |
| INDEX | Text: pack header line 9 px | 9 | 7.4 | Block | min 12 px. |
| Panel shell | Text: section headings 10→8 px, tab labels 11→8 px | 10; 11 | 8.2; 9.0 | Block at 320 | min 12 px. |

## B. Looks tight (works, but tight or small)

| Screen | Element | 390x844 (px) | 320x568 (px) | Verdict | One-line fix |
| --- | --- | --- | --- | --- | --- |
| HUD | TopBar vs Roblox top bar | y 44–104: 8 px clear of the 36 px inset | y 36.1–85.3: 0.1 px clear only | Tight: `SafeTop = 44` assumes the inset is exactly 36 px; any larger inset covers the bar | Start the bar at `safeBounds(...).y + 8` (or 44 design on the 390 canvas). |
| HUD | TopBar cash column | CashChip 164.3 x 50; CashValue 20 px fits "$12,500" (7 chars); income 12 px fits 16 chars, shrinks below that | CashChip 134.8 x 41; CashValue 16.4 px; income 9.8 px, shrinks | Tight: layout holds for normal values; long income strings shrink to the floor (see text rows) | Keep one compact income line "+$x/s". |
| HUD | SpeedChip value | 145.7 x 50; SpeedValue fits 15 px for a 7-digit number (20 px for short numbers) | 119.6 x 41; 12.3 px for 7 digits | Tight: fits, value at 12.3 px on 320 | none for layout. |
| HUD | Toast body | 366 x 40 at x 12–378, y 368–408; 40 px clear of the jump circle | 300.3 x 32.8 at x 9.8–310.2, y 301.9–334.8 | Tight: one line, 32 px high; only the text size (above) is the problem | Keep width `min(366, vw - 24)`. |
| HUD | Bottom of visible HUD content | Toast ends y 408: 436 px of free screen below (slow-mode row ends y 260; timers and tools hidden) | Toast ends y 334.8: 233 px free below (slow-mode row ends y 213.3) | OK; raw buttons share this space and collide at 320 (section A) | Place raw buttons from the safe bounds. |
| Hatch | RingRoot vs toast at 390 | Ring y 360–484, toast row y 368–408, x 12–378 | (ring hidden at 320, section A) | Tight at 390: a visible toast covers the ring top 40 px | Keep the ring below y 408 design or move toasts above the ring. |
| SHOP | Shape / odds boxes | 10 px wrapped text needs about 24.4 px in a 24-high box | Same design, 8.2 px real | Tight: 0.4 px over the box; no scroll inside the row | Box height 26 px, min 12 px text. |
| UNITS | Hint (102 chars) | 10 px, 2 lines: needs 24.4 of 26 px | 8.2 px | Tight: fits at 10 px; at 12 px it needs about 35 px | 40 px hint box at 12 px. |
| UNITS | Longest card title (43 chars) | 11 px, 2 lines, needs 26.8 of 28 px | 9.0 px | Tight: fits by dropping under 12 px | 40 px title box at 12 px. |
| Panels | Scroll area | 338 x 624 viewport inside the panel | 277.3 x 387.5 | OK: every panel body and the results grid and the units grid are `ScrollingFrame` with `AutomaticCanvasSize = Y`, `ScrollBarThickness = 4`; nothing needs a scroll that lacks one | none. Keep the scroll and clamp the panel (section A). |
| Panels | Panel top vs Roblox top bar | y 75 (39 px below 36) | y 61.5 (25.5 px below 36) | Tight: clears the Roblox bar but the dim overlay covers the HUD top bar | Expected for a modal; the overlay is `Active = true` and hides all HUD and raw buttons while open. |
| Panels | Panel header | Title 16 px in a 50-high header; CloseButton at y 82–118 | 13.1 px; Close at y 67–96.6 | Tight: header holds; the close target is 36 px (section A) | `touchTargetSize(36, s)`. |
| PACK results | Result panel | Same size as the panel shell (366 x 694), centered; grid scrolls | 300.3 x 444.9 | Tight: same jump-circle overlap as panels (section A) | Same `centerPanel` call. |
| Movement | Sprint / Slide / Dodge | 68 x 68 at y 504–572; clear of PULL/TRAIN (580–668), ring, jump circle | 68 x 68 at y 228–296; below the slow-mode row (ends 213.3) and over empty HUD space (timers and tools hidden) | OK at both sizes in current main; they overlap the hidden timer/tool rows (y 218.3–279) and would cover them if those flags turn on (section D) | none today. |
| World | BoardSign "UPGRADE BOARD" | 360 x 60 px BillboardGui: 0.92 of screen width | 360 px on a 320 px screen: 20 px cut each side | Tight at 390, clipped at 320 | Size the billboard `UDim2.fromOffset(math.min(360, vw - 24), 60)`. |

## C. Checked, passes

| Screen | Element | 390x844 (px) | 320x568 (px) | Verdict | Fix |
| --- | --- | --- | --- | --- | --- |
| HUD top bar | Bar geometry | 366 x 60 at x 12–378, y 44–104, inside the screen | 300.3 x 49.2 at x 9.8–310.2, y 36.1–85.3 | Pass on screen and on width | none |
| HUD | PULL (StealButton) | 88 x 88 at x 288–376, y 580–668; 82 px above the jump circle top (750) | 88 x 88 at x 218–306, y 304–392; 82 px above the jump circle top (474) | Pass: ≥ 44 px, on screen, clear of the jump button; only the toast overlap at 320 (section A) | none for geometry |
| HUD | TRAIN (TrainButton) | 88 x 88 at x 192–280, y 580–668; clears PULL by 8 px and the jump circle | 88 x 88 at x 122–210, y 304–392; clears PULL by 8 px and the jump circle | Pass: ≥ 44 px, on screen, clear of the jump button; toast overlap at 320 (section A) | none for geometry |
| HUD | SpeedValue / CashValue full-size text | 20 px max, fits 7 digits (Speed 15 px) | 16.4 px max, fits 7 digits | Pass for normal values | none |
| Hatch | RingRoot at 390 | 124 x 124 at x 133–257, y 360–484; on screen, clear of the jump circle and movement buttons | — | Pass at 390 (hidden at 320, section A) | none |
| Panels | Close, scroll, units grid | Close 36 x 36 in header; scroll area 338 x 624; units grid `ScrollingFrame` 2 columns (4 on ≥ 800 wide) | Close 29.5; scroll 277.3 x 387.5 | Pass on screen and scroll: no panel content falls off screen unclamped except the jump corner | see section A |
| Treadmill | Treadmill panel (SPEED tab) | Same shell as panels; BuyTreadmillLevel, OpenBoard, Buy_* listed above | Same | Pass except the listed target sizes and the jump corner | see section A |
| Hatch / Treadmill | Close a prompt by tapping the button | PULL / TRAIN active, 88 px | 88 px | Pass | none |

## D. Hidden HUD rows in current main (v30, built but not shown)

`HudClient` sets `HUD_FEATURES = { SlowMode = true, FriendBoost = false, X2Boost = false, Tools = false,
RestockTimer = false, DailyTimer = false }`. Hidden rows stay built at the same design positions; they
are not drawn, so they do not block play today. If a flag is turned on, apply the fix first.

| Screen | Element | 390x844 (px) | 320x568 (px) | Verdict today | One-line fix before enabling |
| --- | --- | --- | --- | --- | --- |
| HUD utility | FriendRow + FriendPlus "+" (`FriendBoost = false`) | row 146 x 38 at x 168–314, y 222–260; FriendPlus 28 x 28 at x 281–309, y 227–255 | row 119.8 x 31.2 at x 137.8–257.6, y 182.2–213.3; FriendPlus 23.0 x 23.0 at x 230.6–253.5, y 186.3–209.2 | Hidden: smallest built touch target (28 x 28); FriendLabel shrinks to 8.6 px (7.1 px real at 320) | `GuiLayout.touchTargetSize(28, s)` and FriendLabel minimum 12 px. |
| HUD utility | X2Button (`X2Boost = false`) | 46 x 38 at x 320–366, y 222–260 | 37.7 x 31.2 at x 262.6–300.3, y 182.2–213.3 | Hidden: 38 px tall, under 44 | `GuiLayout.touchTargetSize(38, s)`. |
| HUD status | TimerRow1, TimerRow2 (`RestockTimer = false`, `DailyTimer = false`) | TimerRow1 174 x 35 at y 266–301; TimerRow2 174 x 35 at y 305–340 | 142.8 x 28.7 at y 218.3–247.0 and y 250.3–279.0 | Hidden: captions 8 px (6.6 at 320), values 12→8 px (9.8→6.6 at 320) | Minimum 12 px for captions and values. |
| HUD status | Tools frame, Slot1, Slot2 (`Tools = false`) | 174 x 74 at x 204–378, y 266–340; slots 84 x 74 at x 204–288 and 294–378 | 142.8 x 60.7 at x 167.4–310.2, y 218.3–279.0; slots 68.9 x 60.7 | Hidden: ToolName 8.6→7 px (7.1 at 320), slot number 9 px (7.4 at 320). At 320 the raw Sprint/Slide buttons would cover both slots (y 228–296) | Tool names minimum 12 px; move the status row up or scale the raw movement buttons before enabling. |

## World-space prompts and signs (estimates)

No ScreenGui maths can move these; sizes below are estimates with Roblox's default vertical FOV 70
and the camera square to the sign at distance `d`. `tan(hfov/2)` is 0.324 at 390x844 (0.563 aspect)
and 0.394 at 320x568, so at 10 studs the scale is about 60.3 px/stud (390) and 40.6 px/stud (320).
Confirm in a playtest; they are not in the Lune tests.

| Screen / object | Element | Size data | Estimate (390 / 320) | Verdict | One-line fix |
| --- | --- | --- | --- | --- | --- |
| Rebirth altar | RebirthAltarPrompt (ProximityPrompt, Key E, Dist 11) | System UI; Action "Rebirth - needs 500 Speed" (22 chars), Object "Rebirth Altar" | System-drawn, not game-positioned; no game px size | Not measurable with screen maths. 22 chars is a long action line for the default Roblox prompt and can wrap or truncate on narrow phones. Also stale in v30: the prompt says 500 Speed, but `GameConfig.RebirthSpeedRequired` is 1000 | Shorten Action to 16 chars or fewer with the real number ("Rebirth 1000 Speed") and keep Object "Rebirth Altar". |
| Rebirth altar | AltarSign BillboardGui | 15 x 4.2 studs, TextScaled; Title "REBIRTH ALTAR", Sub "NEEDS 500 SPEED · +25% INCOME" | About 904 / 608 px wide at 10 studs → 2.3x / 1.9x the screen; fits only beyond about 23 studs (390) / 19 studs (320) | Tight: the sign is wider than the phone screen at close range; edges clip, the centred text stays on screen. Sub is stale in v30 (says 500 Speed, requirement is 1000) | Cut the billboard to 8 studs wide (about 482 / 325 px at 10 studs); update Sub to "NEEDS 1000 SPEED · +25% INCOME". |
| Upgrade board | BoardSign BillboardGui | 360 x 60 px fixed; "UPGRADE BOARD" TextScaled | 360 px: 0.92 of screen at 390 (15 px margins); 1.125 of screen at 320 (20 px cut each side) | Tight at 390, clipped at 320 | `UDim2.fromOffset(math.min(360, vw - 24), 60)`. |
| Upgrade board | BoardScreenGui (SurfaceGui on the 3.0 x 2.66 stud BoardScreen) | Fixed 640 x 568 px canvas; Title 62 high, Subtitle 30, 4 rows 58 high (RowName 370 wide, RowCost 204 wide; text "TREADMILL  LV n/25  ·  NEXT $x"; capped upgrades show LV n/8 or n/4 and MAX), 2 footer lines 32 high, Hint 44 high; all TextScaled | Board face about 181 / 122 px wide at 10 studs → canvas drawn at about 0.28 / 0.19 scale; a 58-high row is about 16 / 11 px tall, the 44-high hint about 12 / 8 px | Tight: readable only within about 5 studs on 320; text scales with distance, no fixed phone px | Fonts already scale; the HUD "OPEN UPGRADE BOARD" button (46 px, above) is the reliable phone path, so make sure it is reachable and keep board rows short ("TREADMILL LV n/25" + cost). |
| Upgrade board | UpgradeBoardPrompt (ProximityPrompt, Key E, Dist 14) | Action "Open Upgrades" (13 chars), Object "Upgrade Board" | System UI | Pass: short strings | none. |
| Helper stand | HelperSign BillboardGui | 11.2 x 4.0 studs; rows "INTERN $500 +$5/s", hint "PRESS E OR TAP TO HIRE" | About 676 / 455 px wide at 10 studs; fits only beyond about 17 studs (390) / 14 studs (320) | Tight: wider than the screen inside those distances | Cut to 8 studs wide or shorten the rows. |
| Helper stand | HelperStandPrompt (2 prompts: Board Dist 11, Counter Dist 9) | Action "Studio Assistants" / "Helper Stand", Object "Helper Stand" / "Studio Assistants" | System UI | Tight: two prompts are swapped (action and object text are exchanged) and can show at once near the stand | Make both prompts use Action "Helper Stand" and Object "Studio Assistants", or disable one. |
| Treadmill | TreadmillUpgradePrompt (ProximityPrompt, Key F, Dist 10) | Action "Upgrade Treadmill" (17 chars), Object "Treadmill" | System UI | Pass: short strings | none. |
| Treadmill | Treadmill billboard | 6.2 x 2.3 studs, TextScaled; "TREADMILL LV n", rate/info, % bar | About 374 x 139 / 251 x 93 px at 10 studs | Pass: fits the phone width at 10 studs and beyond | none. |
| Hatch | HatchBillboard | 8 x 11 studs, images + timer panel | About 482 x 663 / 325 x 446 px at 10 studs | Tight: taller than the screen inside about 6 studs on 390; the timer panel is a child of this billboard | none required; world prop. |
| Gates (context) | SpeedReqAnchor labels | BillboardGui 320 x 44 px fixed | 0.82 of width at 390; full 320 width at 320 | Tight: fixed 320 px fills a 320 px screen edge to edge | `UDim2.fromOffset(math.min(320, vw - 24), 44)`. |

## Helpers: `ReplicatedStorage.GuiLayout`

Staged file `devtools/layout/ReplicatedStorage.GuiLayout.luau` (target instance
`ReplicatedStorage.GuiLayout`). `--!strict`, Luau tabs, no instances, no services, no Roblox
API calls. It is not in `Place1.rbxl` and not in `devtools/extracted/`, because the gate's
fresh-export check requires `extracted/` to match the place exactly. Rect is `{ x, y, w, h }` in
pixels; insets are screen pixels.

| Member | What it does |
| --- | --- |
| `MIN_TOUCH = 44`, `MIN_TEXT = 12`, `TOP_BAR = 36`, `JUMP_SIZE = 70`, `JUMP_MARGIN_RIGHT = 16`, `JUMP_MARGIN_BOTTOM = 24` | The phone targets used by the helpers and the tests. |
| `safeBounds(viewportW, viewportH, insets?)` | Safe rectangle: removes the Roblox top bar (36 px) from the top by default; `left`, `right`, `bottom` come from `insets`. Oversized or bad insets clamp to zero size, never negative or NaN. |
| `jumpZone(viewportW, viewportH, spec?)` | Square around the jump circle: 70 px, 16 px from the right, 24 px from the bottom; shrinks to fit tiny viewports. |
| `overlaps(a, b, gap?)`, `contains(bounds, rect, tolerance?)` | Rect checks. Touching edges are not an overlap; `gap` demands extra clearance. |
| `touchTargetSize(designSize, uiScale, minimum?)` | Smallest design size whose on-screen size is at least 44 px after the HUD `UIScale`; never shrinks a target that already passes. |
| `clampPanel(panel, bounds)` | Moves and, if needed, shrinks a panel rect so it sits completely inside `bounds`. |
| `centerPanel(panelW, panelH, bounds)` | Centered panel inside `bounds`, shrunk and clamped with `clampPanel`. |

Applying it in the place (owner's job; nothing else was rewritten):

1. `HudClient.relayout()`: `local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })`,
   then `local r = GuiLayout.centerPanel(panelW * s, panelH * s, safe)` and set the panel and the
   results panel `AnchorPoint = (0, 0)`, `Position = UDim2.fromOffset(r.x, r.y)`, `Size = UDim2.fromOffset(r.w, r.h)`.
   (Or work in design px: pass `virtualW, virtualH` and divide the `TOP_BAR`, `JUMP_SIZE`,
   `JUMP_MARGIN_*` insets by `s`.)
2. `HudClient`: wrap every `newButton` size with `GuiLayout.touchTargetSize(size, s)` (or add a
   `relayout` pass that sizes targets), and set the top bar top from `safeBounds`. Because 44 px
   rows need 56 design px at 0.82 scale, stack the action and utility rows from measured row
   bottoms instead of the fixed `ActionsY` / `UtilityY` / `StatusY` numbers.
3. `apply_gui.luau` (HatchGui, TreadmillGui, MovementGui): parent the raw prompts to the HUD
   scale or position them from `safeBounds` and `jumpZone`; clamp `StealHint` / `PlaceHint` with
   `clampPanel(raw, safeBounds(vw, vh))` and move the place hint into the HUD (it is hidden under
   the action grid at both sizes).
4. Text: raise the fixed labels to 12 px and the `fitLabel` minimum to 12, with taller wrapped
   boxes where the current box only fits 10 px (UNITS hint, card titles, shop duplicates, HeroNote,
   toasts).
5. World signs: `BoardSign` and gate labels use `min(fixedWidth, vw - 24)`.

## Tests

`devtools/tests/phone_layout_tests.luau` (13 tests, added to the `TEST_FILES` list in
`devtools/verify.mjs`) loads `GuiLayout` from `layout/` and `GuiTheme` from `extracted/`, and runs
every check at 390x844, 320x568, 1024x768 and 1920x1080:

- constants match this document; `safeBounds` removes the top bar, follows insets, clamps bad or
  oversized insets (no negative size, no NaN, no infinity); `jumpZone` is a 70 px square in the
  bottom-right corner inside every screen; `overlaps` / `contains` edge behaviour.
- `touchTargetSize`: for 14 design sizes from 20 to 88 px at each screen's HUD scale, the result is
  never smaller than the design size and renders at 44 px or more; bad inputs (zero, negative, NaN,
  zero scale) still give at least 44 px.
- `clampPanel` / `centerPanel` on the real `GuiTheme.panelSize` values at all four screens: the panel
  is inside the safe bounds and the screen, clears the jump button, keeps a positive size, starts
  below the top bar, and keeps at least 200 px of scroll area; off-screen, oversized and empty cases.
- HUD rows at the real `GuiTheme.Design` numbers: top bar, six action buttons (no overlaps), utility,
  status and toast rows are on screen and below the top bar at all four screens.
- All 30 built touch targets (HUD controls, panel controls, PULL, TRAIN, Sprint, Slide, Dodge;
  28 are visible today, FriendPlus and X2Button are behind HUD flags): after `touchTargetSize`,
  every one renders at 44 px or more at all four screens.
- HUD flags in current main: `SlowMode` is visible and `FriendBoost`, `X2Boost`, `RestockTimer`,
  `DailyTimer` and `Tools` are off in `extracted/StarterGui.Hud.HudClient.luau`; the test fails if a
  flag is turned on until this report is updated.
- Screen-fixed raw geometry: PULL, TRAIN and the three movement buttons are at least 44 px, on
  screen, clear of the top bar and the jump circle, and do not overlap each other; the hatch ring is
  on screen and clear of the jump circle and movement buttons; the raw hatch hints, clamped with
  `clampPanel`, stay inside the safe area and clear the jump circle at all four screens, and the
  340 px hint shrinks to the 320 px screen width.
- `layout/ReplicatedStorage.GuiLayout.luau` is `--!strict`, exports the seven functions, contains
  no `Instance.new` or `game:GetService`, and is not in `extracted/`.

Result of `node verify.mjs` from `devtools/` on main f28f7d8 after this change (Lune 0.11.2, Selene
0.33.0, StyLua 2.7.0, Rojo 7.8.1, luau-lsp 1.71.0):

- Fresh export: PASS (167 scripts in `extracted/` match `Place1.rbxl`, sha256, no extra files)
- Place inspection: PASS (70,845 objects, 855 scripts, 18,600 base parts)
- R15 rig check: PASS; spec match: PASS
- Lune tests: PASS, 334 passed, 0 failed, 334 total (12 files). `phone_layout_tests.luau` 13/13;
  the eleven other files unchanged and passing: run_tests 130, movement_vfx 27, audio 13, gui 28,
  guardian 10, savedata 17, r15 13, balance 21, propinsert 31, tuning 13, perf 18
- Gate negative test: PASS (7/7)
- Selene on `extracted`: PASS, 0 errors, 42 warnings (pre-existing), 0 parse errors
- Luau type check: PASS (935 known baseline errors, 0 new)
- StyLua format check: PASS (157 known baseline files, 0 new)
- `stylua --check` on the two new Lua files: pass
- OVERALL: PASS (9/9 checks, 10.6 s)

These tests prove the geometry after the helpers are applied. They do not prove the raw HUD or raw
buttons are fixed until `HudClient` and `apply_gui.luau` call the helpers; the raw failures are the
ones in section A.

## Not verified here

- No Studio, emulator or device playtest: rendering, real font metrics (the text fit checks use
  `GuiTheme.scaledBounds` character-width estimates, not glyph measurement), touch feel, and the
  Roblox `ProximityPrompt` system UI.
- The 36 px top bar, 70 px jump circle and its margins are practitioner targets. Real device
  `CoreUISafeInsets` vary; pass measured values to `safeBounds` / `jumpZone`.
- World billboard and sign pixel sizes are estimates at FOV 70 and a fixed distance; they were not
  measured in a running camera.
- Hidden HUD rows (section D) are not shown in the current place; their sizes come from the same
  design numbers checked in the tests, not from a rendered screen.
- Multiplayer effects (another plot's sign, several prompts in view at once) were not evaluated.

## v33 status (place 0.33.0)

Implemented in this pass (source files under `devtools/`, applied to `Place1.rbxl` with `devtools/apply_slowmode.luau`):

- Safe area and jump clearance: panels/results use `GuiLayout.centerPanel` above the jump button; PULL/TRAIN/movement/hints stay on screen.
- Prompts: `HatchClient` now calls `GuiLayout.promptRects` on show and on viewport change. `PlaceHint` and `StealHint` wrap at 12 px and stay inside the safe area; the steal ring shrinks to fit between the HUD rows and the PULL/TRAIN band on 320x568 and clears the jump button.
- Toast: wraps to 2 lines at 12 px and is placed with `GuiLayout.toastAbovePull` so it never covers PULL/TRAIN on 320x568.
- Text floor: `HudClient` `makeLabel` and `fitLabel` enforce 12 px; fixed captions, section headings, stats, settings, inventory, rebirth, PACK/INDEX/SHOP/UNITS rows and results were raised. Longer notes/card names wrap in taller rows.
- Touch targets: action buttons, slow switch, tabs, BuyTreadmill/OpenBoard, Buy_* upgrades, BuyHelper, Mute, volume, ConfirmRebirth, ResClose, UNITS HIDE/SELL and SellDup use `GuiLayout.touchTargetSize` at 44 px or more.
- World signs: BoardSign 300x60 px, AltarSign 8x4.2 studs, gate labels 300x44 px, helper sign 8 studs wide (runtime PropServer) and helper stand board rows are refreshed from live `GameConfig.Helpers`.
- Tests: `tests/phone_layout_tests.luau` (18 tests) and `tests/slowmode_tests.luau` (6 tests) cover the remaining rows and slow-mode rules.

Not verified: no Studio/device playtest; real font metrics and world billboard pixel sizes are still estimates. Hidden HUD rows remain behind flags.

## v38 status (place 0.38.0) — remaining open rows closed

Targets added: small landscape phones 640x360, 844x390 and 667x375, plus the existing 390x844, 320x568, 1024x768 and 1920x1080.

- Landscape HUD: `GuiLayout.hudLayout` stacks the HUD from measured row bottoms. On small landscape phones (vw > vh, vh <= 500) the six action buttons are one row of six in a widened left column, so every button is at least 44 px and the HUD ends above the jump button and left thumbstick area. `HudClient.relayout` uses those rows and sizes the top bar, actions and goal card to the column.
- Raw controls: `GuiLayout.rawControlRects` keeps SPRINT, SLIDE and DODGE below PULL/TRAIN in the band above the jump button on every screen, clear of the HUD rows, the hatch prompts and the left thumbstick. `MovementClient` now requires `GuiLayout` and re-lays out the buttons at startup and on viewport change.
- Prompts and toast: `GuiLayout.promptRects` and `toastAbovePull` put the ring, both hatch hints and the toast in the free centre gap on landscape and between the HUD and PULL/TRAIN on portrait. Small landscape hints shrink to the gap and wrap. HatchGui, TreadmillGui and MovementGui use DisplayOrder 18, behind the HUD at 20.
- First-goal card: `HatchClient` publishes the `HatchPrompt` attribute and `HudClient` hides the goal card while a hatch prompt is up, so it never covers the ring or hints on small phones. 0.118.0: the goal card never hides while a goal exists (it only yields to the guide card, hatch prompt and TRY A STEAL offer), is 72 design px high with 15 px title and detail, and fits one line on a 320-wide phone (`GoalTitleSize = 15`, `GoalDetailSize = 15`).
- Settings GAME VERSION row: caption, version value and game link stack on three lines (`GuiLayout.settingsVersionRects`), version still read from `GameConfig.Version`, link from `GameConfig.GameLink`; no overlap or edge overflow on a narrow panel.
- Hidden HUD rows (section D): FriendLabel 12 px and FriendPlus 44 px, X2Button 44 px, timer captions and values 12 px, tool names and slot numbers 12 px, SELL label 12 px. Flags stay off (`SlowMode = true`; `FriendBoost`, `X2Boost`, `RestockTimer`, `DailyTimer`, `Tools` = false).
- Tests: `tests/phone_layout_tests.luau` covers all seven screens, the stacked HUD, raw controls, prompts, toast, settings version/link stack, source wiring and hidden-row floors.

Not verified: no Studio/emulator/device playtest; real Roblox insets, left thumbstick reach and font glyph widths were not measured on a phone. Real DataStore behavior cannot be exercised from the cloud; save changes are covered by Lune tests over `SaveLogic` and source-wiring checks in `tests/savedata_tests.luau` and `tests/rc_fixes_tests.luau`.


## v63 status (place 0.63.0) — Cost Label Layout Check

Date: 2026-12-24. Goal: render the real HUD headlessly with the 0.62.0 costs, a 999,999 coin balance, a 7-digit top-bar balance and a six-digit cost, and fix only real layout faults. Renderer: `devtools/layout/dump_v63.luau` (data from the live `GuiTheme`, `GuiLayout`, `GameConfig`, `GameLogic`, `CardData`, `TrailsLogic`, `SummonsLogic`, `DailyLogic`, `PlotMachineLogic` and `FirstHelpLogic` modules) and `devtools/layout/render_v63.py` (PIL, real Michroma and Rajdhani fonts, real `fitLabel`/TextScaled rules). Full run: `cd devtools && PATH=<lune dir>:$PATH PYTHONPATH=/tmp/pylib python3 layout/render_v63.py` (exit 0, 0 faults, 125 renders plus `report.txt`). `LAYOUT_V62=1` draws the 0.62.0 layout for a before/after check (123 renders, 125 faults).

Renders are in `promo/hudv2/v63/`: 640x360, 844x390 and 1080x1920 for every screen; scrolling panels are saved at each scroll step that brings a new cost row into the view well (`_s<px>` suffix). Data: 0.62.0 costs (L1 170, L2 320, L3 570, L9 5,120, L24 31,370), a six-digit $123,450 cost and $1,234,567 / $999,999 / $1,480 top-bar balances.

Checks per render: text fits its box (12 px floor), no label under a button, no label, row or card past the scroll well or panel edge, no two tap targets overlapping, every tap target at least 44 px, panels and billboards clear of the top 36 px Roblox bar and the bottom 34 px phone home bar.

| Screen | Renders (prefix, 125 PNGs) | 640x360 | 844x390 | 1080x1920 |
| --- | --- | --- | --- | --- |
| Top bar, $1,480 / $999,999 / $1,234,567 and +$300/s HELPER | `hud_topbar_{1480,999999,1234567}*` (9) | PASS | PASS | PASS |
| Speed ring billboard, LV 0 $170 / LV 2 $320 / LV 24 $31,370 / six-digit $123,450 | `ring_{lv0,lv2,lv24,sixdigit}*` (12) | PASS | PASS | PASS |
| Treadmill prompt (own, NEXT $123.5K, training) | `treadmill_prompt_{own,next6,training}*` (9) | PASS | PASS | PASS |
| SPEED panel, LV 0 $170 / LV 9 $5,120 / six-digit $123,450 | `speed_panel_{lv0,lv9,sixdigit}*` (27) | PASS | PASS | PASS |
| TRAILS panel, five prices to $380,000, rich 999,999 coins | `trails_panel_rich*` (13) | PASS | PASS | PASS |
| SUMMON panel, three prices, owned / active timers | `summons_panel_{normal,owned}*` (18) | PASS | PASS | PASS |
| DAILY panel (3 goals, streak 3) | `daily_panel*` (9) | PASS | PASS | PASS |
| LEADERBOARD rows + own footer | `leaderboard_panel*` (5) | PASS | PASS | PASS |
| PACK INFO (HATCH pack panel) | `pack_info_panel*` (14) | PASS | PASS | PASS |
| HATCH results popup (4 cards, OK) | `hatch_results*` (9) | PASS | PASS | PASS |

0.62.0 layout: 125 faults. 0.63.0 layout: 0 faults. Faults fixed (smallest change in `HudClient`, `GuiTheme` untouched, no game number changed; each fix has a failing-first test in `devtools/tests/costlabel_v63_tests.luau` that fails on the 0.62.0 HUD):

1. Panel buttons in raw screen pixels used the design-space `GuiLayout.touchTargetSize(d, hudScale)`: 76 px at 640x360 (Buy/Equip/Call pairs overlapped each other, rows spilled into the next row, CloseButton covered the tabs and intro text, BuyTreadmillLevel covered the info line, daily CLAIM covered the progress label) and 36–42 px at 1080x1920. Fix: `panelTouch(d) = math.max(44, math.ceil(d))` raw px for CloseButton, Speed tabs, BuyTreadmillLevel, OpenBoard, the five trail and three summon row buttons, ClaimDaily and ResClose; the HUD-root SpeedPlus and settings gear keep the design-scaled helper. Test: "v63 panel buttons use the raw-pixel panelTouch floor, not the design-space touchTargetSize".
2. Trail BUY and EQUIPPED labels used Michroma 12 (100–122 px in an 80 px label box, 2–13 px outside the 96 px button). Fix: body bold font with 0.52 char width. Test: "v63 trail BUY and EQUIP labels use the body bold font so the cost fits the 96 px button".
3. Treadmill UPGRADE label used Michroma 12 (340 px at LV 0 to 387 px at $123,450 in a 289 px label box at 640x360). Fix: body bold font with 0.52 char width. Test: "v63 treadmill UPGRADE label uses the body bold font so the cost fits at 640x360".
4. DAILY progress label and CLAIM button shared the top-right box (text under the button). Fix: progress at top-right (106x18), CLAIM anchored bottom-right. Test: "v63 daily progress label and CLAIM button have separate boxes".
5. HATCH results popup sized its grid cells from the design panel width inside a raw-pixel grid (306 px cells crossed the grid well at 640x360 and 844x390; 4 columns in a 523 px panel at 844x390). Fix: size the grid from `resPanel.AbsoluteSize.X` (1 column at 640/844, 2 at 1080). Test: "v63 pack results grid is sized from the live raw panel width".
6. Summon name "Teenage Mercenary" (150 px in Michroma 12) ran under the BUY button at 640x360. Fix: trail and summon names wrap to two lines and the tier/price/blurb rows shift 2–4 px. Test: "v63 summon and trail names wrap to two lines and clear the BUY button".

`report.txt` lists 12 label-box squeezes at the 12 px floor that are not visible faults: the top-bar helper income line needs 14 px in its 12 px box (fits the bar, not clipped or under a button), and "SUMMON ACTIVE" needs 81 px in an 80 px label box but stays 7.5 px inside its 96 px button.

Not verified: no Studio or device playtest. The renderer draws at the viewport size in raw screen pixels from the live values; world billboards are drawn at a fixed near-camera pixel size. The 0.63.0 place change was applied with `devtools/costlabel/apply_costlabel.luau --apply` to `Place1.rbxl`, and `verify.sh` checks the re-extracted export matches.


## v64 look proof (place 0.63.0, live build Roblox v58)

Date: 2026-12-24. Art and docs only: `Place1.rbxl` did not change in 0.64.0. `devtools/layout/look_v64.py` (+ `look_v64_screens.py`) runs the 0.63.0 renderer path (`dump_v63.luau` + `render_v63.py`) over every player-facing screen: top bar, Speed ring billboard, treadmill prompt, SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, HATCH results popup, UNITS grid, UNITS detail page, first-run guide (steps 1-4), the daily WELCOME BACK card, the returning-player WELCOME BACK card and SETTINGS. Output: `promo/look_v64/` (123 PNGs, `contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`, `index.md`, `README.md`, `report.txt`).

Result: NOT clean. 64 fault lines from five real HUD faults; the other 11 screen tiles are clean at all three sizes. All five are left for the next code stage (no place edit here):

1. UNITS grid, 640x360 and 844x390: cells are sized from the design-width panel (`GuiTheme.unitCellWidth(panelW - 28, cols)`) inside the raw-pixel ScrollingFrame and `GuiTheme.unitsColumns(virtualW)` picks 4 desktop columns when virtualW is 800 or more (virtualW is 1067 at 640x360 and 1298 at 844x390). Tiles 2-4 cross the panel inner edge (up to 111 px at 640x360, 293 px at 844x390) and 12 / 10 labels clip at the grid edge. Same class as the results grid fixed in 0.63.0.
2. UNITS grid HIDE/SELL and UNITS detail BACK/HIDE, 1080x1920: `GuiLayout.touchTargetSize(30, hudScale)` in a raw-pixel panel gives 33 px at hudScale 1.35 (tile HIDE 106x33 and 50x33, SELL 50x33; detail BACK 153x33, HIDE 353x33).
3. SETTINGS MuteToggle, 1080x1920: 132x42 px (`touchTargetSize(42, hudScale)` at 1.35).
4. UNITS detail page, 640x360 and 844x390: `updateSelectedPreview` computes `detailH` from the design panel height while the detail card is raw pixels; the viewer, name and buttons drop below the card and cross the panel edge (up to 132 px viewer, 300 px buttons).
5. Daily WELCOME BACK card, 640x360 and 844x390: the line box runs under the CONTINUE button (19.4 px at 640x360, 13.4 px at 844x390) because the button is 74 px tall at hudScale 0.6.

Not verified: no Studio or device playtest; world billboards use a fixed near-camera pixel size.


## v65 units grid and welcome back fixes (place 0.65.0, live build Roblox v59)

Date: 2026-12-24. `Place1.rbxl` changed in 0.65.0 (SHA-256 `b447e97dadcc214a507ebeff0dd880cc05217fad989963034d5bd20469e9f0a6` -> `599fb70796971daf4fa6e89062aa3b2eb1719ebf2811f91b78abc41e443401d1`). `devtools/unitsv65/apply_unitsv65.luau` writes the patched `HudClient` and `GameConfig` (0.65.0) into the place; the patch files stay in `devtools/unitsv65/`. Layout only: no numbers, prices, income, Speed, hatch timing or colors changed.

Fixes for the five faults in `promo/look_v64/report.txt`:

1. UNITS grid, 640x360 and 844x390: `renderUnitsPanel` sizes tiles from the live raw view width (`local rawW = unitsView.AbsoluteSize.X`, `GuiTheme.unitsColumns(rawW)`, `GuiTheme.unitCellWidth(rawW, cols)`), not `panelW - 28` and `virtualW`. 2 columns at 640x360 (cell 170), 844x390 (233) and 1080x1920 (350).
2. UNITS tile HIDE/SELL and detail BACK/HIDE: all three `btnH` locals now read `panelTouch(30)` (raw 44 px floor) instead of `touchTargetSize(30, hudScale)`.
3. SETTINGS MuteToggle: `UDim2.fromOffset(132, panelTouch(42))`, raw 44 px.
4. UNITS detail page: `detailH` and `cardW` come from `unitsDetailCard.AbsoluteSize`. Raw card is 396.8x74 at 640x360, 495.3x104 at 844x390 and 728x708 at 1080x1920. A card 180 px or shorter uses a compact one-row strip: viewer `clamp(floor(detailH - 16), 40, 96)` at the left, name and stars/income beside it, the 182 px button block at the right; the info and hint lines are hidden because they do not fit at the 12 px floor. Above 180 px the side layout keeps a 250 px text column with the buttons under the info block; 300 px or taller keeps the stacked layout.
5. Daily WELCOME BACK card: `comebackCardH = math.max(178, 74 + 42 + 8 + comebackBtnH + 12)` with `comebackBtnH = math.ceil(GuiLayout.touchTargetSize(44, hudScale))` (74 design px at 640x360, 70 at 844x390, 44 at 1080x1920). Card height 210, 206, 180 design px; button top stays at line box end + 8.

Failing-first tests: `devtools/tests/unitsv65_tests.luau` (7 tests) fail on the 0.63.0 sources and pass after the fix.

Re-render: `devtools/layout/look_v65.py` with the 0.65.0 geometry in `dump_v63.luau` and `look_v64_screens.py` writes `promo/look_v65/` (33 PNGs, 3 contact sheets, `index.md`, `README.md`, `report.txt`). Result: 0 layout faults on UNITS grid, UNITS detail, SETTINGS and the daily WELCOME BACK card at all three sizes. 8 label-box squeezes at the 12 px floor stay in `report.txt` (not faults: two `COMMON` filter chips in UNITS, two compact `BACK` labels at 640x360 and 844x390).

Not verified: no Studio or device playtest; world billboards use a fixed near-camera pixel size.


## v66 full screen re-check (place 0.65.0, live build Roblox v59)

Date: 2026-12-24. Art and docs only: `Place1.rbxl` did not change in 0.66.0 (`sha256 599fb70796971daf4fa6e89062aa3b2eb1719ebf2811f91b78abc41e443401d1`) and the live build stays 0.65.0 (Roblox v59). `devtools/layout/look_v66.py` runs the same renderer path as the 0.64.0 proof (`dump_v63.luau` + `render_v63.py` + `look_v64_screens.py`, now on the 0.65.0 geometry) for all 16 screens at 640x360, 844x390 and 1080x1920.

Result: clean. `promo/look_v66/` holds 125 PNGs, 3 labelled contact sheets, `index.md`, `README.md` and `report.txt`; `report.txt` has 0 layout faults on every screen at every size. Comparison with `promo/look_v64/report.txt` (64 fault lines on the live 0.63.0 HUD), faults per screen at 640x360 / 844x390 / 1080x1920:

- UNITS grid: 16/14/7 -> 0/0/0. UNITS detail: 11/11/2 -> 0/0/0. SETTINGS: 0/0/1 -> 0/0/0. Daily WELCOME BACK: 1/1/0 -> 0/0/0. Total 64 -> 0.
- The other 11 screens (top bar, Speed ring billboard, treadmill prompt, SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, HATCH results popup, first-run guide, returning-player WELCOME BACK) were 0 in 0.64.0 and stay 0 at all three sizes.
- 0.65.0 changed the UNITS grid to 2 columns at all three sizes (1080x1920 now shows 2 columns of 5 tiles instead of 4), so the UNITS grid saves more scroll pages (125 renders vs 123 in 0.64.0).

Label-box squeezes at the 12 px floor (not faults, listed in `report.txt`): 11 (the 0.64.0 report had 14) - top-bar helper income line at all three sizes, two `COMMON` filter chips in UNITS at all three sizes, compact `BACK` labels in UNITS detail at 640x360 and 844x390.

No fault needs a code fix, so none is left for the next stage. Not verified: no Studio or device playtest; world billboards use a fixed near-camera pixel size.

## v67 phone performance recheck (place 0.67.0, live build Roblox v60)

Date: 2026-12-24. `Place1.rbxl` changed in 0.67.0 (SHA-256 `599fb70796971daf4fa6e89062aa3b2eb1719ebf2811f91b78abc41e443401d1` -> `54abb635cc1c369b7064bab830dfeda6ed2626450fd028431068271c728bf2c6`). `devtools/perfv67/apply_perfv67.luau` writes the patched `TreadmillServer`, `GameServer`, `PerfLogic` (perFrameScripts budget 7 -> 5) and `GameConfig` (0.67.0) into the place; the patch files stay in `devtools/perfv67/`. No layout, colour, font or GUI object changed: the phone layout is the 0.65.0 layout that `promo/look_v66/report.txt` re-checked at 640x360, 844x390 and 1080x1920 (0 layout faults), so no re-render was needed. Gameplay numbers, prices, income, Speed, hatch timing and SLOW MODE are unchanged.

Measure: `lune run perfv67/measure_v67.luau` (numbers in `docs/PERF_V67.md`). Budget gate: `node perfv67/check_budget.mjs` (named check `perf-budget`) plus the over-budget negative test `tests/perf_budget_negative_test.mjs`. Failing-first tests: `devtools/tests/perfv67_tests.luau` (6 tests) fail on the 0.65.0 sources and pass after the cuts.

Not verified on a device: the owner phone playtest on the live 0.70.0 build is the click in `docs/LAUNCH_DAY.md`.
- 0.119.0: the buy panel income tile reads `Crew income` in a wider tile (0.44 row width) so the caption fits at 320 wide; the Shelf row is 116 design px high and its hint `+12% crew income. Pays for itself fast.` is one line at 13 px in a 278-wide box at 320 wide; the Rebirth Altar income row shows `INCOME NOW` and `AFTER REBIRTH` and `Speed cost: 1,000 Speed` when not ready.
