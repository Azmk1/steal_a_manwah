# Guardian Accessories Pass before/after renders - 0.78.0 (Roblox v71)

Before (`before/g1.png`..`before/g6.png`) is the 0.77.0 guardian silhouette model (R15 rig with sculpted geometry on the body parts plus 13 `Acc_*` silhouette parts). After (`after/g1.png`..`after/g6.png`) is the 0.78.0 model: plain standard R15 body (192 triangles) plus welded accessory meshes under 3,000 accessory triangles. Plain plot background, same look and fonts as `promo/r15acc_v77` / `promo/look_v72`.

- Group shot of all six after models (`group_shot.png`, 1800x1280): g1 Newsstand Golem, g2 Hallway Tyrant, g3 Courier Cyclone, g4 Midnight Regent, g5 Tower Warden, g6 Shadow Gatekeeper.
- Before/after contact sheets with each guardian labelled (same sizes as `promo/look_v72`):

| Sheet | Size | File |
| --- | --- | --- |
| Landscape contact sheet | 1600x1148 | `contact_sheet.png` |
| Wide phone sheet | 1600x996 | `contact_sheet_844x390.png` |
| Portrait phone contact sheet | 1600x2996 (1080x1920 layout) | `contact_sheet_1080x1920.png` |
| 720w phone copy | 720x517 | `contact_sheet_720w.png` |

Highest guardian accessory triangle count: **2,996 / 3,000 on g3** (Courier Cyclone). All six are within budget; totals and the full guardian table are in `docs/R15_ACCESSORIES_V78.md`. Rebuild the group shot and sheets with `python3 devtools/guardsacc78/make_group_and_sheets.py`.
