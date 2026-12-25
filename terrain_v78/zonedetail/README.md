# terrain_v78/zonedetail

Updated ZoneDetail source files for the Terrain Ground Pass 0.78.0. They replace the
files of the same name in `devtools/zonedetail/`.

## What changed

- `zone_p1.json` .. `zone_p6.json`: the `treatment` list keeps only the 4 wall panels
  (`WallPanel_L1`, `WallPanel_L2`, `WallPanel_R1`, `WallPanel_R2`) and the 1 zone light
  (`ZD_Light_pN`). The old ground treatment parts and the 2 accent line parts are removed,
  because the new ground in `MapAdditions.Terrain` carries the accent strips and ground art.
- `ZoneDetailCatalog.luau`: rebuilt from those JSON files by the same 0.43.0 generator
  (version stays `0.43.0`). New `Counts`:

| Zone | totalParts | zoneDecoParts | treatmentParts | lightParts |
| --- | ---: | ---: | ---: | ---: |
| p1 | 180 | 82 | 4 | 1 |
| p2 | 179 | 73 | 4 | 1 |
| p3 | 188 | 87 | 4 | 1 |
| p4 | 207 | 82 | 4 | 1 |
| p5 | 211 | 108 | 4 | 1 |
| p6 | 197 | 82 | 4 | 1 |

`totalParts` counts ZoneDeco + ZoneDetail parts only. The 20 new ground parts of each zone
live in `MapAdditions.Terrain`, so the full zone totals are 200, 199, 208, 227, 231 and
217 parts (under the 280 per-zone cap).

## How to use

Copy `zone_p1.json` .. `zone_p6.json` and `ZoneDetailCatalog.luau` over
`devtools/zonedetail/`. The apply script `terrain_v78/apply_terrain_v78.luau --apply`
writes `terrain_v78/zonedetail/ZoneDetailCatalog.luau` into `ReplicatedStorage` in the
place. Test pins to update are listed in `docs/TERRAIN_V78.md` section 9.
