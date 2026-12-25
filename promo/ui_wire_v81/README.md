# UI wiring pass V81 · promo renders (0.81.0)

After-wiring renders of the six HudClient panels, drawn from the wired code
(`devtools/uiv81/StarterGui.Hud.HudClient.luau`) and the real `assets/ui_v81/` PNGs.

| File | What it shows |
| --- | --- |
| `01_units_390x844.png` | Units panel, wired |
| `02_shop_and_packs_390x844.png` | Shop and packs panel, wired |
| `03_rebirth_390x844.png` | Rebirth panel, wired |
| `04_settings_390x844.png` | Settings panel, wired |
| `05_daily_goals_390x844.png` | Daily goals panel, wired |
| `06_leaderboard_390x844.png` | Leaderboard panel, wired |
| `contact_sheet_after_390x844.png` | All six after-wiring panels, 3 × 2 |
| `contact_sheet_before_after_390x844.png` | Before (art pass, `promo/uip_art_v81/`) on top, after (wired) below, one column per panel |
| `wire_report.txt` | Per-panel counts, asset list, 360 wide check, gates |

Regenerate: `python3 devtools/uiv81/wire_uiv81_render.py` (from the repo root).

## What the wiring adds

- Panel frames, headers and scroll surfaces use the 9-slice frames (`panel_frame`, `panel_header`).
- Rows: `list_item`, `list_item_selected` (selected / maxed / own leaderboard row, with `accent_bar`),
  `list_item_locked` (locked upgrade rows, with `lock`), `inset_well` on the settings note row,
  `empty_well` on empty lists (leaderboard shows `ranks`).
- Buttons: `button_primary` / `button_primary_pressed` / `button_disabled` and
  `button_secondary` / `button_secondary_pressed` / `button_disabled`; tabs `tab_normal` / `tab_active`;
  toggles `toggle_on` / `toggle_off`; `chip` tiles for header icons.
- Bars: `bar_track` + `bar_fill` on Rebirth speed, level and goal bars and the Daily goal bars.
- `scrollbar_thumb` on the leaderboard and panel scroll edge.
- Icons from the 24-icon set only: `units`, `pack`, `shop`, `rebirth`, `settings`, `daily`, `ranks`,
  `close`, `chevron`, `lock`, `check`, `plus`, `eye`, `coin`, `speed`, `info`, `star`, `bag`, `cardlist`,
  `trails`, `summon`, `music`, `effects`, `ambience`.

## Gates (from `wire_report.txt`)

- 6 panels at 390 × 844, 0 failures, min text 13 px.
- Every panel image drawn is an asset the wired HUD uses (0 hidden).
- 360 wide: uniform scale 0.9231, widest text 241.5 px of 312 px content, 0 clipped.
- 45 of 45 assets used by the wired HUD.

## Rules kept

- Navy glass palette (#051428 to #0a1932, cyan #00d4ff, blue #1e90ff), Montserrat, sentence case.
- Real manhwa titles are plain text only; no cover art, logos or character likeness.
- Free packs only, no PvP, no 3D parts.
- Version labels read 0.81.0; HUD version labels read 0.0.0.
- Asset ids stay 0 in `GuiTheme.Art.AssetIds` until the publisher uploads the 45 PNGs to group 5809182;
  with ids at 0 the wired HUD shows the old vector look.
- These are Pillow mockups of the panel layout, not Roblox Studio screenshots.
