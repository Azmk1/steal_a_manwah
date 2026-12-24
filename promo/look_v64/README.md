# Look set v64 - Steal a Manhwa Pack 0.63.0 (Roblox v58)

> **Superseded by `promo/look_v72/`** (0.72.0 Promo Refresh, live 0.71.0 prices and odds). This folder stays as history and shows pre-0.70.0 prices.

Art and docs only: `Place1.rbxl` is unchanged and the live build stays 0.63.0 (Roblox v58).
The set draws the real 0.63.0 HUD headlessly with the live values from `devtools/layout/dump_v63.luau` and the real Michroma / Rajdhani fonts.

- Screens: 16 on each sheet (+ steps 1-3 of the first-run guide as extra files)
- Sizes: 640x360, 844x390, 1080x1920
- Files: 123 PNGs + 3 contact sheets + `index.md` + `report.txt`
- Check result: 64 faults, listed in report.txt

## Contact sheets

- [`contact_sheet_640x360.png`](contact_sheet_640x360.png) - 16 labelled tiles for that phone size
- [`contact_sheet_844x390.png`](contact_sheet_844x390.png) - 16 labelled tiles for that phone size
- [`contact_sheet_1080x1920.png`](contact_sheet_1080x1920.png) - 16 labelled tiles for that phone size

## What each tile is

1. **Top bar (coins, Speed, income)** - `hud_topbar_1480_<size>.png`
2. **Speed ring billboard (LV 2, $320)** - `ring_lv2_<size>.png`
3. **Treadmill prompt (NEXT $123.5K)** - `treadmill_prompt_next6_<size>.png`
4. **SPEED panel** - `speed_panel_lv2_<size>.png`
5. **TRAILS panel** - `trails_panel_rich_<size>.png`
6. **SUMMON panel** - `summons_panel_rich_<size>.png`
7. **DAILY GOALS panel** - `daily_panel_<size>.png`
8. **LEADERBOARD panel** - `leaderboard_panel_<size>.png`
9. **PACK INFO panel** - `pack_info_panel_<size>.png`
10. **HATCH results popup** - `hatch_results_<size>.png`
11. **UNITS grid** - `units_panel_<size>.png`
12. **UNITS detail page** - `units_detail_<size>.png`
13. **First-run guide (step 4 of 4)** - `firsthelp_guide_step4_<size>.png`
14. **WELCOME BACK daily gift card** - `welcome_back_daily_<size>.png`
15. **WELCOME BACK returning-player card** - `welcome_back_return_<size>.png`
16. **SETTINGS panel** - `settings_panel_<size>.png`

Each tile is a full HUD screen: top bar with $1,480 coins, Speed 124 and income; the Speed ring billboard on the plot; the treadmill prompt; and the SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, UNITS (grid and detail), SETTINGS panels, the HATCH results popup, the first-run guide card and both WELCOME BACK cards.

Sample data: 12,480 coins for panels (999,999 on the TRAILS and SUMMON price check), five saved units with one hidden unit and one duplicate pair, SLOW MODE on, SOUND ON, music 70%, effects 80%, ambience 60%.

## Checks

Each render is checked for text fit (12 px floor), labels under a button, labels or tiles past the scroll well or panel edge, overlapping tap targets, tap targets under 44 px, and cards or panels inside the Roblox top bar (36 px) or the phone home bar (34 px).

The set is NOT clean: 64 fault lines in [`report.txt`](report.txt) from five real HUD faults. Place code was not changed (0.64.0 is art and docs only); these are left for the next code stage.

1. **UNITS grid, 640x360 and 844x390** - tiles are sized from the design-width panel (`GuiTheme.unitCellWidth(panelW - 28, cols)`) inside the raw-pixel ScrollingFrame, and `GuiTheme.unitsColumns(virtualW)` picks 4 desktop columns on landscape phones whose virtualW is 800 or more. The 2nd-4th column tiles cross the panel inner edge (up to 111 px at 640x360 and 293 px at 844x390) and their labels are clipped at the grid edge.
2. **UNITS grid HIDE/SELL and UNITS detail BACK/HIDE, 1080x1920** - those buttons use `GuiLayout.touchTargetSize(30, hudScale)` inside a raw-pixel panel; at hudScale 1.35 the floor comes out at 33 px (tile HIDE 106x33 and 50x33, SELL 50x33, detail BACK 153x33 and HIDE 353x33).
3. **SETTINGS MuteToggle, 1080x1920** - 132x42 px (`touchTargetSize(42, hudScale)` at hudScale 1.35), 2 px under the 44 px floor.
4. **UNITS detail page, 640x360 and 844x390** - `updateSelectedPreview` computes `detailH` from the design-height panel while the detail card is raw pixels; the viewer, name and buttons sit below the card and cross the panel edge (up to 132 px for the viewer and 300 px for the buttons).
5. **WELCOME BACK daily gift card, 640x360 and 844x390** - the line box (16,74,288,42) runs under the CONTINUE button (top at y 92 design px because the button is 74 px tall at hudScale 0.6); the line sits under the button by 19.4 px at 640x360 and 13.4 px at 844x390.

The other 11 screen tiles are clean at all three sizes.

14 label-box squeezes at the 12 px floor are listed in `report.txt` (not faults by themselves).

Not verified: no Studio or device playtest. The renderer draws at the viewport size in raw screen pixels; world billboards use a fixed near-camera pixel size.

