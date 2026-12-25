# promo/uip_art_v81 — UI panel art pass V81 (0.81.0)

Design and image art only. Nothing here reads or writes `Place1.rbxl` or publishes. No 3D parts.

Six panels at **390×844**, drawn from the real 9-slice PNG files in `assets/ui_v81/`
(no hand-drawn screens): Units, Shop and packs, Rebirth, Settings, Daily goals, Leaderboard.
Each panel shows a header, a scroll list item, a selected state, a locked state and an empty state.

Locked rules kept: navy glass palette `#051428 → #0a1932`, cyan `#00d4ff`, blue `#1e90ff`;
free packs only; no PvP; real manhwa titles are plain text only (no cover art or likeness);
version labels stay in 0.0.0 form (the Settings panel shows `Version 0.81.0`).

## Files

| File | What it is |
| --- | --- |
| `00_reference_sheet.png` | One sheet with all six panels, palette, hard numbers, icon set and 9-slice strip |
| `01_units_390x844.png` | Units: selected unit, hidden unit row (long title wraps), locked slot, empty state, Show / Sell |
| `02_shop_and_packs_390x844.png` | Shop and packs: Packs / Trails / Assistants tabs, free packs, locked Print Run pack, empty state, Open |
| `03_rebirth_390x844.png` | Rebirth: Speed well and bar, ready row, keeps row, locked next milestone, empty state, Rebirth now (×1.25) |
| `04_settings_390x844.png` | Settings: Music / Effects / Ambience rows, Slow mode and FPS meter toggles, locked row, empty state, Show help again |
| `05_daily_goals_390x844.png` | Daily goals: claimable goal, in-progress goal, locked goal, empty state, Claim +$500 |
| `06_leaderboard_390x844.png` | Leaderboard: own rank selected, two rank rows, locked Top 10 row, empty state, Refresh |
| `contact_sheet_390x844.png` | All six panels on one page |
| `render_report.txt` | Per-panel text counts, minimum text px, state gate, asset sizes |
| `image_uses.json` | Every image each panel draws (name, kind, size, ratio), mirrored in `GuiTheme.Art.Uses` |

## Rebuild

```
python3 devtools/uiv81/make_uiv81_art.py
cd devtools && lune run uiv81/uiv81_tests.luau
```

The script draws the 45 assets into `assets/ui_v81/` (each under 60 KB), then composites the
panels from those saved files and exits non-zero if any text is under 13 px, any ratio is
invalid or any button is under 44 px. It needs Python 3 with Pillow and the Montserrat fonts in
`promo/uitxt_v80/fonts/`.

## Upload and apply (publisher chat)

1. Upload all 45 PNGs in `assets/ui_v81/` to Roblox group **5809182** (21 frames + 24 icons at 2x).
   Use the stage-art upload ledger to record each asset id, hash and moderation result.
2. Paste the ids into `devtools/uiv81/ReplicatedStorage.GuiTheme.luau` → `Art.AssetIds`
   (`panel_frame = 123...`). `0` means not uploaded yet; `GuiTheme.imageUrl` returns `""` then.
3. From `devtools/`: `lune run uiv81/apply_uiv81.luau` (dry run, expect 1 pending change),
   then `lune run uiv81/apply_uiv81.luau --apply`, then run it again to confirm "no changes".
4. `lune run extract_scripts.luau`, then `./verify.sh` (expect `OVERALL: PASS`), then publish
   with `node publish.mjs` only on the owner's explicit yes.
5. Next pass: wire `HudClient` to `GuiTheme.Art` (`ScaleType.Slice` ImageLabels for frames,
   `ImageLabel` icons with `ImageColor3`), then publish.

This pass only adds the assets, the GuiTheme module and these renders. `HudClient` still uses
its vector panels, so the live look does not change until step 5.
