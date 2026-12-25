# terrain_v78 - Terrain Ground Pass 0.78.0 (models and design only)

This folder holds every file of the Terrain Ground Pass. Nothing here changes
`Place1.rbxl` by itself. The full plan and the copy-paste handoff are in
[`docs/TERRAIN_V78.md`](../docs/TERRAIN_V78.md).

## Files

| File | What it does |
| --- | --- |
| `build_spec.py` | Design table (one source of truth) -> `terrain_spec.json`, `report.json`, `part_table.md` |
| `gen_textures.py` | Draws the 17 tileable PNG textures -> `textures/*.png`, `textures/material_sheet.png`, `textures/asset_ids.json` |
| `upload_textures.py` | Uploads the PNGs to creator group 5809182 (Roblox Open Cloud, secret `ROBLOX_API_KEY`) and records ids |
| `apply_terrain_v78.luau` | Lune place tool: dry run by default; `--apply` removes old ground, builds `MapAdditions.Terrain`, restyles 53 hub parts, adds Texture children, writes `ZoneDetailCatalog` |
| `terrain_v78_tests.luau` | 9 place checks (part counts, heights, roles, textures, hub, budget, catalog) |
| `export_render_dump.luau` | Dumps an applied place to JSON for the software renderer |
| `render_terrain.py` | Draws the top-down map, six zone shots and the contact sheets (Pillow + numpy) |
| `terrain_spec.json` | Generated spec read by the apply script and the renderer |
| `report.json`, `part_table.md` | Part and triangle tables |
| `texture_stats.json` | Size, hash and pixel stats of every texture |
| `zonedetail/` | Updated `zone_p1..p6.json` and `ZoneDetailCatalog.luau` (4 wall panels + 1 light per zone) |

## Commands (from the repo root)

```bash
python3 terrain_v78/build_spec.py                          # rebuild spec + tables
python3 terrain_v78/gen_textures.py                        # redraw textures (keeps uploaded ids)
python3 terrain_v78/upload_textures.py --dry-run           # show the upload plan
python3 terrain_v78/upload_textures.py --refresh           # re-check moderation of the 17 ids
lune run terrain_v78/apply_terrain_v78.luau                # dry run
lune run terrain_v78/apply_terrain_v78.luau --apply        # edits Place1.rbxl (publisher only)
lune run terrain_v78/apply_terrain_v78.luau --apply --bump-version   # also sets GameConfig.Version = 0.78.0
lune run terrain_v78/terrain_v78_tests.luau                # from devtools/: tests/terrain_v78_tests.luau
lune run terrain_v78/export_render_dump.luau Place1.rbxl terrain_v78/render_dump.json
python3 terrain_v78/render_terrain.py --ss 2
```

## Counts

- Removed: 140 old ground parts (1,680 triangles). Added: 120 Block Parts (1,440 triangles).
- Net: -20 parts, -240 triangles. Hub: 53 parts restyled in place, 0 new parts.
- Workspace saved parts: 2,026 -> 2,006 (measure_v67; the perfv44 test counts the Terrain
  object too: 2,027 -> 2,007). Runtime parts 893. Total 2,919 -> 2,899 (cap 3,000).
- 17 textures uploaded to group 5809182, all Approved. Ids: `textures/asset_ids.json`.
