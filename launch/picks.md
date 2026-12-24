# Launch picks — Steal a Manhwa Pack

One icon and seven thumbnails for the game page (place `135232626548054`, universe `10792638528`). The 0.57.0 art refresh made 7 new thumbnails into `launch/thumbs_v57/` for the live 0.55.0 build. The icon was checked at small size against the new art and stayed unchanged. No real manhwa cover art, character likeness, logo or scanned panel is used. Real manhwa titles stay plain text in the game and docs.

## Icon

| File | Use | Why |
| --- | --- | --- |
| `launch/icon_512.png` | Game icon (512x512, upload slot 1) | A wordless original hero silhouette steps out of a bursting cyan manhwa card on navy. Checked at 32 to 128 px against the new art; it stays sharp and matches the navy, cyan and gold palette, so it stayed unchanged. |

## Thumbnails, in upload order

All 7 files are 1920x1080 PNG, made for build 0.55.0, with a small `0.55.0` build tag in the bottom-left corner. Each has one clear focal point on the left and keeps the middle and lower-right corner clean for Roblox's own overlays.

| File | Use | Why |
| --- | --- | --- |
| `launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png` | Thumbnail 1 (main) | A real unit stands on the glowing hatch pad as the card rips open in a gold and cyan burst under the real `HATCHED!` banner, so it shows the hatch payoff. |
| `launch/thumbs_v57/thumb_02_guardian_chase_1920x1080.png` | Thumbnail 2 | The Shadow Gatekeeper chases a card-carrying player down a zone lane with the red alarm HUD edge pulse and real `CHASE! RUN HOME` banner, so it shows the threat. |
| `launch/thumbs_v57/thumb_03_summon_distract_1920x1080.png` | Thumbnail 3 | The real GOSU summon pulls a guardian's attention off the escaping player under `EPIC SUMMON` and the real 20s role line, so it shows the coin-only summon. |
| `launch/thumbs_v57/thumb_04_trail_speed_gates_1920x1080.png` | Thumbnail 4 | A player runs between the Zone 2 and Zone 3 Speed gates with the gold Solar Streak trail behind, so it shows trails and Speed gates. |
| `launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png` | Thumbnail 5 | The plot treadmill and lit cyan Speed ring with its real three-line upgrade label and three units walking behind, so it shows the Speed upgrade loop. |
| `launch/thumbs_v57/thumb_06_daily_goal_cards_1920x1080.png` | Thumbnail 6 | The real DAILY GOALS panel with streak, three goal rows and reset time sits beside the first-goal card, so it shows daily goals and the first hatch goal. |
| `launch/thumbs_v57/thumb_07_leaderboard_board_1920x1080.png` | Thumbnail 7 | The in-world top 10 base board stands beside the real LEADERBOARD panel with the same rows and pinned YOUR RANK footer, so it shows the income race. |

## Source files

| Pick | Built from |
| --- | --- |
| `launch/icon_512.png` | `promo/trailer/assets/game_icon_512.png` (uploaded icon `rbxassetid://105146130403590`, display name `SAM Icon 512`); unchanged in 0.57.0 |
| All 7 `launch/thumbs_v57/` files | `promo/thumbs_v57/make_thumbs_v57.py` using `promo/shorts/shorts_kit.py`, real model stills in `promo/trailer/stills/` and `promo/shorts/stills/`, and the real GuiTheme palette and HUD copy |

## Notes

- All 7 thumbnails are 1920x1080 PNG. The icon is 512x512 PNG.
- Every thumbnail shows only things the live 0.55.0 build shows: real R15 unit and guardian stills, the real HUD panels and labels, the hatch ring, the plot Speed ring and the Speed gates.
- The old `launch/thumb_01` to `thumb_07` files stay in the repo as earlier art; the 0.57.0 click list uses `launch/thumbs_v57/` only.
- `promo/gui/*.png` are not used: the repo README calls them layout reference only, with garbled button text.
