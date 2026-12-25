# Economy Stations Look Pass - promo renders (0.80.0 / STATIONS_V80)

Proxy renders of the nine station families after the 0.80.0 look pass, each with an R15 dummy beside the station for scale. The dummy is the canonical R15 part set scaled to the real body height 5.4572 studs (eye line ~5.0, hand ~3.0).

| File | Size | Content |
|---|---|---|
| `01_rebirth_altar.png` | 390 × 844 | Rebirth Altar, dummy front-left |
| `02_helper_stand.png` | 390 × 844 | Helper Stand (board text readable), dummy right |
| `03_treadmill_deck.png` | 390 × 844 | Treadmill Deck (Plot 2), dummy front-left |
| `04_helper_station.png` | 390 × 844 | Helper Station (Plot 3), dummy front-left |
| `05_upgrade_board.png` | 390 × 844 | Upgrade Board with the runtime status-window preview, dummy left |
| `06_trails_stop.png` | 390 × 844 | Trails Stop, dummy right |
| `07_summon_pads.png` | 390 × 844 | Summon Pads, dummy right |
| `08_market_mart.png` | 390 × 844 | Manhwa Mart, dummy right |
| `09_market_books.png` | 390 × 844 | Book Stall, dummy left |
| `overview.png` | 1280 × 720 | Wide overview of the map, dummy by the Helper Stand |
| `reference_sheet.png` | 1680 × 1741 | The reference sheet: views, silhouette strip, palette, hard numbers, do/don't, checklist |

These are **proxy renders**, not in-engine screenshots: headless Blender (Cycles CPU, 16 samples) draws the placed part boxes, colours, materials, signs and GUIs from the spec data (`devtools/stationsv80/scene_v80.json`, `sections_v78/scene_v78.json`, the 0.78 sign text and the helper board / upgrade screen layouts). Lights, bloom and atmosphere differ in Roblox.

## Regenerate

From the repo root, with the applied place copy at `/tmp/Place_v80_applied.rbxl`:

```bash
# 1. Dump the applied scene (2090 parts) to scene_v80.json
lune run stationsv80/dump_scene.luau /tmp/Place_v80_applied.rbxl stationsv80/scene_v80.json   # run from devtools/

# 2. Render the 9 phone shots + overview (~100 s; optional --only 02,05 and --draft)
../repo/blender/blender --background --factory-startup --python devtools/stationsv80/render_stations_v80.py

# 3. Compose the reference sheet
python3 devtools/stationsv80/compose_stations_v80.py
```

`render_stations_v80.py` writes the phone PNGs and `overview.png` into `promo/stations_v80/`; `compose_stations_v80.py` writes `reference_sheet.png`. Fonts come from `refsheets/fonts/` (Poppins). The spec that drives everything is `devtools/stationsv80/stations_v80.json` (built by `devtools/stationsv80/build_stations_v80.py`).

`Place1.rbxl` is not modified by this pass; the renders were taken from an applied copy in `/tmp`.
