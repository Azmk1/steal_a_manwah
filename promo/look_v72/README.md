# Look set v72 - Steal a Manhwa Pack 0.72.0 Promo Refresh: live 0.71.0 HUD (Roblox v64)

Art and docs only: `Place1.rbxl` is unchanged and the live build stays 0.71.0 (Roblox v64). 0.72.0 refreshes the rendered promos so they show the live 0.70.0 prices and pack odds; no price, odds or look was changed.
The set draws the real 0.71.0 HUD headlessly with the live values from `devtools/layout/dump_v63.luau` and the real Michroma / Rajdhani fonts.

**This is the current look set.** `promo/look_v64/`, `promo/look_v65/` and `promo/look_v66/` stay in place as history and show pre-0.70.0 prices; use `promo/look_v72/` for the game page and launch posts.

- Screens: 16 on each sheet (+ steps 1-3 of the first-run guide and the max-level Speed ring `ring_max_*` as extra files)
- Sizes: 640x360, 844x390, 1080x1920
- Files: 128 PNGs + 3 contact sheets + `index.md` + `report.txt`
- Check result: CLEAN (0 faults)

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

Extra files not on the sheets: first-run guide steps 1-3 (`firsthelp_guide_step{1,2,3}_*`) and the max-level Speed ring (`ring_max_*`: live `SPEED UPGRADE · MAX` / `TREADMILL MAX LEVEL` / `LEVEL 35`).

Each tile is a full HUD screen: top bar with $1,480 coins, Speed 124 and income; the Speed ring billboard on the plot; the treadmill prompt; and the SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, UNITS (grid and detail), SETTINGS panels, the HATCH results popup, the first-run guide card and both WELCOME BACK cards.

Sample data: 12,480 coins for panels (999,999 on the TRAILS and SUMMON price check), five saved units with one hidden unit and one duplicate pair, SLOW MODE on, SOUND ON, music 70%, effects 80%, ambience 60%.

## Checks

Each render is checked for text fit (12 px floor), labels under a button, labels or tiles past the scroll well or panel edge, overlapping tap targets, tap targets under 44 px, and cards or panels inside the Roblox top bar (36 px) or the phone home bar (34 px).

The set is clean: 0 layout faults.

11 label-box squeezes at the 12 px floor are listed in `report.txt` (not faults by themselves).

Not verified: no Studio or device playtest. The renderer draws at the viewport size in raw screen pixels; world billboards use a fixed near-camera pixel size.

