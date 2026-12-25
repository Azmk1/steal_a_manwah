# promo/uitxt_v80 — UI text pass mockups (0.79.0)

Design and mockup only. Nothing here reads or writes `Place1.rbxl` or publishes.

11 screens at **390×844**, drawn with the real Montserrat Medium and SemiBold fonts (the two weights
of the Roblox built-in Montserrat family), plus a 360×780 copy of each screen (UIScale 0.9231) so
every label can be checked against the 12.0 real px floor.

Design canvas: navy glass `#051428 → #0a1932`, cyan `#00d4ff` hairlines, blue `#1e90ff` highlights,
panels x12..378, y44..740 (clears the jump circle at y750), 44 px minimum tap targets.
Full copy rules, contrast ratios, number rules and the before/after table for every string are in
[`docs/UI_TEXT_V80.md`](../../docs/UI_TEXT_V80.md).

## Screens

| Screen | 390×844 | 360×780 |
| --- | --- | --- |
| HUD with goal card | `01_hud_goal_390x844.png` | `01_hud_goal_360x780.png` |
| Pull prompt | `02_pull_prompt_390x844.png` | `02_pull_prompt_360x780.png` |
| Hatch reveal + pack popup | `03_hatch_reveal_390x844.png` | `03_hatch_reveal_360x780.png` |
| Units page + card | `04_units_page_390x844.png` | `04_units_page_360x780.png` |
| Speed gate | `05_speed_gate_390x844.png` | `05_speed_gate_360x780.png` |
| Rebirth + confirm | `06_rebirth_390x844.png` | `06_rebirth_360x780.png` |
| Treadmill | `07_treadmill_390x844.png` | `07_treadmill_360x780.png` |
| Shop | `08_shop_390x844.png` | `08_shop_360x780.png` |
| Settings | `09_settings_390x844.png` | `09_settings_360x780.png` |
| Tutorial | `10_tutorial_390x844.png` | `10_tutorial_360x780.png` |
| Studio assistants | `11_studio_assistants_390x844.png` | `11_studio_assistants_360x780.png` |

Sheets: `contact_sheet_390x844.png`, `contact_sheet_360x780.png`.
Reports: `fit_report.txt` (fit, tap and size-floor checks), `text_inventory.txt` (every drawn string).

## Rebuild

```
python3 promo/uitxt_v80/render_uitxt_v80.py
```

Needs Python 3 with Pillow. `render_uitxt_v80.py` is the entry point; `screens_v80.py` holds the 11
screens; `core_v80.py` is the drawing core (tokens, type scale, formatters, widgets).
The script exits non-zero if any text does not fit its box or any tap target is under 44 px.

Last run: 11 screens, 239 drawn texts, 55 tap targets, 0 fit failures, minimum role 13 design px
(12.0 real px at 360×780).

## Notes

- Demo data is fixed per screen: coins $12,480, +$94/s, ×1.25, Speed 1,250, 5 cards, 1 hidden.
  The gate screen uses Speed 124 / 200 to show a locked gate.
- World backdrops are drawn stand-ins, not Roblox renders.
- The 360×780 files are a resample of the 390×844 canvas (scale proof), not separate layouts.
- Real manhwa titles are plain text only. No paid packs, no PvP, no cover art.
