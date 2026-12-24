# 0.55.0 "First Five Minutes and Comeback Hook" — screen reference sheet

Owner brief 0.55.0 (2026-12-24) is the approval for this pass. This sheet covers the new quiet
return card and the updated first-run guide and goal card copy. It keeps the locked navy glass
look and changes no economy number, button row or asset.

## 1. Header

- **Name:** Returning-player card and first-hatch copy (0.55.0, Roblox v55).
- **What it is:** One dismissible card shown once after a day or more away, plus small guide and
  goal-card copy fixes that point to the 30 s hatch.
- **Purpose:** A returning player sees what they own and the one next step; a new player knows
  the placed card needs 30 s to hatch and then pays coins.
- **Version:** 0.55.0. Builds on 0.54.0 (Roblox v54, merge `84376130`, 673 Lune tests).

## 2. Views (states, same scale)

| State | 390 x 844 portrait | 640 x 360 compact landscape | 844 x 390 compact landscape |
| --- | --- | --- | --- |
| Return card shown | centered in safe area, 340 x 156 screen px | centered in safe area, 340 x 156 px | centered in safe area, 340 x 156 px |
| Return card dismissed | hidden; no permanent button added | hidden | hidden |
| Daily welcome-back gift present | existing daily card shows; return card suppressed | same | same |
| Guide step 4 | `FIRST STEPS`, step text `Tap your plot. Then wait 30s.`, SKIP | free top gap, 2 lines fit | free top gap, 2 lines fit |
| Goal card, no unit yet | `Hatch your first unit` / `Steal a card and tap your plot. 30s hatch.` | free top gap under toast | free top gap under toast |

## 3. Silhouette

The return card reads as one small navy glass sheet with a cyan edge, a cyan title line, two
short left-aligned text rows and one 44 px `GOT IT` button at the lower right. It never covers
the jump circle or the left thumbstick.

## 4. Palette (locked, matches GuiTheme)

| Swatch | Hex | Role |
| --- | --- | --- |
| Navy deep | `#051428` | card bottom stop, page backdrop |
| Navy mid | `#0a1932` | card top stop |
| Cyan | `#00d4ff` | edge, title, accent |
| Blue | `#1e90ff` | `GOT IT` button fill |
| White / Muted | `#f0f8ff` / `#8eacd0` | own line+next line / hint |

Body font Rajdhani, headings Michroma. Titles stay plain text; no cover art or likeness.

## 5. Hard numbers

- Return card screen rect: width `min(340, vw - 24)`, height `min(156, safe.h - 8)`, centered in
  `GuiLayout.safeBounds(vw, vh, { bottom = 94 })`. At 640x360: x 150..490, y 73..229. At
  844x390: x 252..592, y 88..244. Clears jump (y >= 266 / 296) and left thumbstick (top 240 / 270).
- Card text: title 14 px screen heading; owned line 12 px body; next line 12 px body bold,
  wrapped to at most 2 lines; button 44 px high, 116 px wide, lower right, 12 px label.
- Guide card: 318 x 90 design (existing rect from `GuiLayout.guideCardRect`), step text body
  14 design bold, 2 lines.
- Goal card: existing `GuiLayout.goalCardRect`, detail 12 design bold, one line.
- First session numbers unchanged: pull 2.5 s, carry slow 20%, hatch 30 s, hatch value = card
  income x 40, first zone Common cards pay 1 coin/s, income tick 1 s, first pack free.
- Return hook gate: away >= 86,400 s (1 day); suppressed when daily gift > 0 (away >= 172,800 s);
  day is saved through existing `daily.lastSeen` on join and leave; no new save field.

## 6. Do and don't

- Do show one card only: if the daily welcome-back gift card shows, hide the return card.
- Don't add a new permanent HUD button or a new menu.
- Do state owned counts from saved data and one next step: first hatch, next Speed gate, or next
  upgrade/helper they are saving for.
- Don't change pack cost, pull time, hatch time, income or any locked economy number.
- Do dismiss on tap/click/gamepad with `GOT IT`; don't auto-stack on later state pushes.
- Don't rename a DataStore, key or saved field.

## 7. Build checklist

- `devtools/tests/v55_tests.luau` fails before the change and passes after.
- `devtools/layout/render_v55.py` renders guide step 4, goal card and return card at 640x360 and
  844x390 into `promo/hudv2/v55/` with 0 issues; every image is viewed.
- `lune run extract_scripts.luau`, then `./verify.sh` prints `OVERALL: PASS`.
- Return hook: at most once per return, never with daily card, saved via `daily.lastSeen`.
