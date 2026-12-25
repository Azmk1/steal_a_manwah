# sections_v78 - 0.78.0 Safe Zone and Plots Pass renders

Blender 4.5.18 Cycles proxy renders for the 0.78.0 design pass, built from the real placed coordinates:
`sections_v78/scene_v77.json` (current 0.76.0 place, before) and `sections_v78/scene_v78.json`
(after the patch: 58 decorative rings removed, 354 restyles, 74 new parts, 17 navy glass signs).
Sign text is drawn from the same sign data with the real Michroma / Rajdhani fonts
(`promo/trailer/fonts/`) and the navy glass palette from `docs/HUD_LOOK.md`.

**These are proxy renders, not in-engine Roblox screenshots.** No Roblox Studio or phone run was made in
this pass; the on-screen fit of the SurfaceGui text in engine is on the publisher checklist in
`docs/SECTIONS_V78.md` section 7.

## Renders (22)

| File | Size | Shows |
|---|---|---|
| `overview_before.png` / `overview_after.png` | 1280x720 | aerial of safe zone, avenue and plot row (before / after, same camera) |
| `spawn_from_avenue_before.png` / `spawn_from_avenue_after.png` | 1024x576 | walking from the avenue to spawn: speed-gate gantry, SAFE ZONE frame, leaderboard line |
| `spawn_view_toward_plots.png` | 1024x576 | from spawn toward the plots: SAFE ZONE frame + GUARDIAN WARNING gantry |
| `spawn_view_toward_zones.png` | 1024x576 | from the plaza east side: StoryBeacon, SAFE ZONE frame, gold walkway runner, ZONE WALKWAY gateway |
| `gate_plot1_before.png` | 1024x576 | plot 1 gate before (low posts, cyan only, no number) |
| `gate_plot1.png` ... `gate_plot5.png` | 1024x576 | one shot per plot gate: tall posts, PLOT n arch, SPEED / HELPERS chips, path, machines |
| `station_rebirth_altar.png` | 1024x576 | gold arch, twin gold flames, cyan orb, gold dais trim |
| `station_helper_stand.png` | 1024x576 | blue roof, blue trim, tier orbs, helper board |
| `station_treadmill_deck.png` | 1024x576 | Plot 2: PLOT 2 arch (BLUE), SPEED chip, treadmill deck, speed ring, helper station |
| `station_helper_station.png` | 1024x576 | Plot 4: helper ring with blue glow, helper station |
| `station_upgrade_board.png` | 1024x576 | upgrade board with gold glow and gold finial |
| `station_trails_stop.png` | 1024x576 | TrailsStop board beside the Torii gate |
| `station_summon_pads.png` | 1024x576 | SummonArch, 3 tier pads, SUMMON PADS board |
| `station_market_mart.png` | 1024x576 | ManhwaStall_1 from its serving side: MANHWA MART / STORY STALL |
| `station_market_books.png` | 1024x576 | ManhwaStall_2 from the avenue: BOOK STALL / STORY STALL |
| `station_sell_stall.png` | 1024x576 | sell stall with gold counter top |

## Boards (4)

| File | Size | Shows |
|---|---|---|
| `before_after_overview.png` | 2616x894 | overview before / after with labels |
| `before_after_spawn.png` | 2120x754 | spawn approach before / after |
| `before_after_gate_plot1.png` | 2120x754 | plot 1 gate before / after |
| `before_after_vs_look_v72.png` | 1660x1076 | promo/look_v72 HUD tiles (untouched) vs the new world signs, then the before/after overview |

## Contact sheets at phone sizes (3)

Same sizes as `promo/look_v72`:

* `contact_sheet_640x360.png` (1600x1370) - 19 labelled tiles
* `contact_sheet_844x390.png` (1720x1450) - 19 labelled tiles
* `contact_sheet_1080x1920.png` (1080x1920) - 19 labelled tiles

## Rebuild

```bash
python3 sections_v78/build_sections_v78.py                                  # only if the spec or scene changed
./blender/blender --background --factory-startup --python sections_v78/render_sections_v78.py -- --samples 14
python3 sections_v78/compose_sections_v78.py
```
