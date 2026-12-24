# Look set v65 - Steal a Manhwa Pack 0.65.0 (Roblox v59)

> **Superseded by `promo/look_v72/`** (0.72.0 Promo Refresh, live 0.71.0 prices and odds). This folder stays as history and shows pre-0.70.0 prices.

Re-render of the four screens fixed in 0.65.0: UNITS grid, UNITS detail, SETTINGS and the daily WELCOME BACK card.
The set draws the real 0.65.0 HUD headlessly with the live values from `devtools/layout/dump_v63.luau` and the real Michroma / Rajdhani fonts.

- Screens: 4 (UNITS grid, UNITS detail, SETTINGS, daily WELCOME BACK card)
- Sizes: 640x360, 844x390, 1080x1920
- Files: 33 PNGs + 3 contact sheets + `index.md` + `report.txt`
- Check result: CLEAN (0 faults)

## Contact sheets

- [`contact_sheet_640x360.png`](contact_sheet_640x360.png) - 4 labelled tiles for that phone size
- [`contact_sheet_844x390.png`](contact_sheet_844x390.png) - 4 labelled tiles for that phone size
- [`contact_sheet_1080x1920.png`](contact_sheet_1080x1920.png) - 4 labelled tiles for that phone size

## Checks

Each render is checked for text fit (12 px floor), labels under a button, labels or tiles past the scroll well or panel edge, overlapping tap targets, tap targets under 44 px, and cards or panels inside the Roblox top bar (36 px) or the phone home bar (34 px).

The set is clean: 0 layout faults on all four screens at all three sizes.

8 label-box squeezes at the 12 px floor are listed in `report.txt` (not faults by themselves).

History: the 0.64.0 proof of the live 0.63.0 HUD stays in `promo/look_v64/`; its report lists the five faults fixed here.

Not verified: no Studio or device playtest. The renderer draws at the viewport size in raw screen pixels; world billboards use a fixed near-camera pixel size.

