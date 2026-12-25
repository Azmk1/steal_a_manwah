# promo/terrain_v78 - Terrain Ground Pass 0.78.0 renders

Software renders (Pillow + numpy, not Roblox engine screenshots) drawn from the applied
place parts (`scratch/Place_full.rbxl`, built by `terrain_v78/apply_terrain_v78.luau --apply`
from `Place1.rbxl`) and the 17 real uploaded PNG textures, tinted the way the engine tints
them with `Texture.Color3`.

| File | Size | What it shows |
| --- | --- | --- |
| `top_down_full_layout.png` | 1680 x 3060 | Full layout from above: safe zone, 5 home plots, p1..p6 zones with key, counts and colour legend |
| `zone_p1.png` | 1280 x 720 | Ground-level shot in p1 Newsstand Alley ("Awning Street") |
| `zone_p2.png` | 1280 x 720 | Ground-level shot in p2 Bookstore Row ("Crosswalk Hall") |
| `zone_p3.png` | 1280 x 720 | Ground-level shot in p3 Print House ("Print Floor") |
| `zone_p4.png` | 1280 x 720 | Ground-level shot in p4 Webtoon Studio ("Carpet Gallery") |
| `zone_p5.png` | 1280 x 720 | Ground-level shot in p5 Archive Tower ("Flagstone Terraces") |
| `zone_p6.png` | 1280 x 720 | Ground-level shot in p6 Finale Spire ("Rift Walk") |
| `contact_sheet.png` | 1992 x 1694 | Map, what changed, uploaded asset ids, blend rules, and all 6 zone shots at 640 x 360 |
| `contact_sheet_640x360.png` | 1334 x 1304 | Every zone shot at 640 x 360 (2 x 3 grid) |
| `contact_sheet_844x390.png` | 884 x 2588 | Phone landscape sheet: every zone shot at 844 x 390 |
| `contact_sheet_390x844.png` | 446 x 2268 | Phone portrait feed sized to a 390 px wide phone screen |

Every shot uses the same camera position inside its zone: `(CX - 7.5, 21.6, gateZ - 86)`
looking at `(CX + 2.5, 17.4, gateZ - 20)`, 54 degree field of view (CX = -183.5).

## Rebuild

```bash
lune run terrain_v78/export_render_dump.luau Place1.rbxl terrain_v78/render_dump.json
python3 terrain_v78/render_terrain.py --ss 2
python3 terrain_v78/render_terrain.py --only sheets      # sheets only (uses saved PNGs)
```

The map and shots show the applied Terrain Ground Pass. The dark gate banner slab at the
top of each shot is the real gate sign part (160 x 11 x 1.4 at y 38.6), not a ground part.
