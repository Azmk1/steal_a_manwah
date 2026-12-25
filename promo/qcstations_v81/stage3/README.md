# QC Stations V81 - stage 3 phone renders (text / plate polish)

Before and after frames for the stage 3 sign and board text pass. Software render only (Pillow),
not Roblox Studio screenshots. Both frames of a pair use the same camera and the real place
geometry: `_before` is the repo place (0.103.0, stages 1 + 2 applied), `_after` is the place with
`apply_qcstationsv81.luau --stage 3 --apply` run on a copy. Text is drawn at the projected size the
phone model gives at that camera distance.

## Camera (phone, 11 studs)
- eye height: ground + 5.0 studs; stand: 11 studs horizontally in front of the sign face
- vertical FOV 70 deg (Roblox default), 390 pt tall landscape viewport, DPR 3
- frame 960 x 480 (2:1) + caption bar; the cap heights in the caption come from the same model as `check_qcstationsv81.luau`

## Views
- `gate1_speed`: Zone 1 gate: speed plate + banner strip - text lines under 12 pt: 1 -> 0; cap heights 9.1-9.1 pt -> 24.2-24.2 pt
- `gate2_speed`: Zone 2 gate: speed plate + banner strip - text lines under 12 pt: 1 -> 0; cap heights 6.7-6.7 pt -> 19.8-19.8 pt
- `zone1_sign`: Zone 1 sign - text lines under 12 pt: 0 -> 0; cap heights 25.2-34.2 pt -> 23.9-39.1 pt
- `zone2_sign`: Zone 2 sign - text lines under 12 pt: 0 -> 0; cap heights 22.3-68.5 pt -> 19.8-82.0 pt
- `altar_sign`: Rebirth altar sign - text lines under 12 pt: 1 -> 0; cap heights 5.7-14.4 pt -> 14.1-18.5 pt
- `upgrade_board`: Upgrade board - text lines under 12 pt: 1 -> 0; cap heights 7.7-7.7 pt -> 22.4-22.4 pt
- `spawn_sign`: Spawn sign header - text lines under 12 pt: 0 -> 0; cap heights 14.5-15.5 pt -> 16.6-16.9 pt
- `helper_stand`: Helper stand board - text lines under 12 pt: 11 -> 0; cap heights 4.4-10.2 pt -> 12.1-16.9 pt

## What changed on screen
- gate speed plates 15.0 -> 17.6 wide; speed billboard 300 x 44 px -> 16.4 x 2.0 studs (label hangs off the plate, anchor part removed)
- gate banners and zone signs: tag rows laid out for the runtime W82 chip (ZoneTag at x 0.17, width 0.34)
- zone sign plates 27.4 x 10.4 -> 29.0 x 11.2; billboard 27 x 10 -> 28.0 x 10.4 studs
- rebirth altar sign plate 8.8 x 5.0 -> 11.2 x 6.0; billboard 8.0 x 4.2 -> 10.4 x 5.2 studs; sub line wraps to two lines
- upgrade board label 300 x 60 px -> 5.6 x 2.8 studs (UPGRADE / BOARD on two lines)
- spawn header plate 14.0 x 1.8 -> 14.0 x 2.6; SAFE ZONE and SPAWN PLAZA stacked, both cyan #00d4ff
- helper board plate 7.4 x 4.2 -> 12.6 x 5.4; canopy, posts, frame, beacon and rows follow the wider board

## Phone list (text lines to read on a phone at 11 studs)
| where | text | before pt | after pt | need pt |
|---|---|---|---|---|
| gate1.speed | Open to all | 7.9 | 24.0 | 16 |
| gate1.banner.ZoneTag | ZONE 1 · NEWSSTAND ALLEY | 27.6 | 27.6 | 12 |
| gate1.banner.NeedTag | OPEN TO ALL | 27.6 | 27.6 | 12 |
| gate1.banner.Title | THE SOUND OF YOUR HEART | 59.7 | 59.7 | 16 |
| gate3.speed | NEEDS 200 SPEED | 5.8 | 18.8 | 16 |
| gate3.banner.ZoneTag | ZONE 3 · PRINT HOUSE | 27.6 | 27.6 | 12 |
| gate3.banner.NeedTag | NEEDS 200 SPEED | 27.6 | 27.6 | 12 |
| gate3.banner.Title | WIND BREAKER | 59.7 | 59.7 | 16 |
| gate4.speed | NEEDS 300 SPEED | 5.8 | 18.8 | 16 |
| gate4.banner.ZoneTag | ZONE 4 · WEBTOON STUDIO | 27.6 | 27.6 | 12 |
| gate4.banner.NeedTag | NEEDS 300 SPEED | 27.6 | 27.6 | 12 |
| gate4.banner.Title | NOBLESSE | 59.7 | 59.7 | 16 |
| gate5.speed | NEEDS 400 SPEED | 5.8 | 18.8 | 16 |
| gate5.banner.ZoneTag | ZONE 5 · ARCHIVE TOWER | 27.6 | 27.6 | 12 |
| gate5.banner.NeedTag | NEEDS 400 SPEED | 27.6 | 27.6 | 12 |
| gate5.banner.Title | TOWER OF GOD | 59.7 | 59.7 | 16 |
| gate6.speed | NEEDS 500 SPEED | 5.8 | 18.8 | 16 |
| gate6.banner.ZoneTag | ZONE 6 · FINALE SPIRE | 27.6 | 27.6 | 12 |
| gate6.banner.NeedTag | NEEDS 500 SPEED | 27.6 | 27.6 | 12 |
| gate6.banner.Title | SOLO LEVELING | 59.7 | 59.7 | 16 |
| zone1.ZoneTag | ZONE 1 | 33.7 | 40.0 | 12 |
| zone1.NeedTag | OPEN TO ALL | 32.9 | 27.6 | 12 |
| zone1.Title | THE SOUND OF YOUR HEART | 26.4 | 27.3 | 16 |
| zone1.Sub | NEWSSTAND ALLEY | 32.1 | 21.0 | 12 |
| zone4.ZoneTag | ZONE 4 | 33.7 | 40.0 | 12 |
| zone4.NeedTag | NEEDS 300 SPEED | 24.1 | 20.3 | 12 |
| zone4.Title | NOBLESSE | 71.7 | 78.5 | 16 |
| zone4.Sub | WEBTOON STUDIO | 32.1 | 21.0 | 12 |
| zone5.ZoneTag | ZONE 5 | 33.7 | 40.0 | 12 |
| zone5.NeedTag | NEEDS 400 SPEED | 24.1 | 20.3 | 12 |
| zone5.Title | TOWER OF GOD | 50.6 | 52.3 | 16 |
| zone5.Sub | ARCHIVE TOWER | 32.1 | 21.0 | 12 |
| zone6.ZoneTag | ZONE 6 | 33.7 | 40.0 | 12 |
| zone6.NeedTag | NEEDS 500 SPEED | 24.1 | 20.3 | 12 |
| zone6.Title | SOLO LEVELING | 46.7 | 48.3 | 16 |
| zone6.Sub | FINALE SPIRE | 32.1 | 21.0 | 12 |
| altar.Title | REBIRTH ALTAR | 14.2 | 18.3 | 16 |
| altar.Sub | NEEDS 1,000 SPEED  ·  +25% INCOME | 5.4 | 13.3 | 12 |
| upgrade.Label | UPGRADE BOARD | 7.7 | 22.1 | 16 |
| spawn.SAFE ZONE | SAFE ZONE | 16.0 | 17.9 | 16 |
| spawn.SPAWN PLAZA | SPAWN PLAZA | 15.0 | 16.5 | 16 |
| helper.Title | STUDIO ASSISTANTS | 10.0 | 17.1 | 16 |
| helper.Row1.Price | $280,000 | 6.4 | 12.3 | 12 |
| helper.Footer | Walk up and press E to hire or upgrade. | 4.4 | 12.3 | 12 |

All 64 measured lines pass after stage 3 (0 below threshold); 21 of 64 were below before.

## Rebuild
```
# from devtools/, after copying Place1.rbxl to /tmp/place_s3.rbxl and running apply --stage 3 --apply on it
lune run qcstationsv81/export_stage3_scene.luau ../Place1.rbxl qcstationsv81/stage3_scene_before.json
lune run qcstationsv81/export_stage3_scene.luau /tmp/place_s3.rbxl qcstationsv81/stage3_scene_after.json
python3 qcstationsv81/render_stage3_v81.py
```
