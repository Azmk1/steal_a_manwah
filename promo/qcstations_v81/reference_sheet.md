# QC Stations & Signs V81 — reference sheet (Markdown twin)

![QC Stations & Signs V81 reference sheet](reference_sheet.png)

Steal a Manhwa Pack · pass 0.103.0 for live 0.102.0 (place 135232626548054, Roblox v97) · 2026-12-25 · design and tooling only (Place1.rbxl not edited, nothing published)

## 1. Station elevations (AFTER state, one scale per cell, R15 5.4572 studs bar)

| Station | Width × height (st) | Height / R15 | Parts in view |
| --- | --- | --- | --- |
| Helper stand | 8.6 × 7.9 | 1.45× | 12 |
| Treadmill + Speed rings | 28.1 × 5.7 | 1.05× | 18 |
| Rebirth altar + sign | 11.0 × 10.1 | 1.85× | 10 |
| Upgrade board | 16.6 × 11.9 | 2.19× | 8 |
| Hatch pad | 13.2 × 0.1 | 0.01× | 17 |
| Plot fence + dividers | 45.8 × 9.4 | 1.73× | 32 |
| Zone gate (Zone 1) | 162.0 × 29.9 | 5.48× | 7 |
| Zone sign (Zone 1) | 27.4 × 13.3 | 2.44× | 4 |

## 2. Sign plate proportions

| Plate | Size (st) | Aspect | Note |
| --- | --- | --- | --- |
| Helper Board | 7.4 × 4.2 | 1.76:1 | stand 690.9 |
| Altar sign | 8.8 × 5.0 | 1.76:1 | altar sign anchor |
| Board screen | 6.2 × 4.2 | 1.48:1 | upgrade board |
| Plot board | 9.5 × 4.2 | 2.26:1 | plot 1..5 |
| Zone sign | 27.4 × 10.4 | 2.63:1 | billboard 27 x 10 + 0.2 frame |
| Gate banner | 155.6 × 11.0 | 14.15:1 | zone gate (drawn 1:8) |
| Spawn header | 14.0 × 1.8 | 7.78:1 | spawn frame |
| Speed plate | 15.0 × 2.4 | 6.25:1 | zone gate |

## 3. Trim widths

strip 0.08 · glow line 0.10 · edge trim 0.12 · sign frame 0.16 · outer trim 0.20 · plate edge 0.30 · post trim 0.40 studs.

## 4. Palette

| Hex | Where it goes |
| --- | --- |
| `#051428` | navy1 · board / banner body, sign plate body |
| `#0A1932` | navy2 · outer panels, helper counter |
| `#142C56` | navy3 · counter top, fence rails, gate posts, dividers |
| `#00D4FF` | cyan · frames, glow lines, screen, ring, arrows |
| `#1E90FF` | blue · secondary trim, plot board top, hatch core |
| `#F2B93B` | gold · altar flame + board finial only (warm accent) |

## 5. Hard numbers

- **R15 scale:** 5.4572 studs tall, 192-triangle standard R15 body, 15 body parts; counter top 18.8 st = 1.10 m above 16.16 ground
- **Parts budget:** workspace 1,926 → 1,992 of 3,000 · total 2,819 → 2,885 · proxies 2,830 → 2,896 of 3,000
- **Stage 1:** 222 part edits, 0 adds, 0 removes, 0 script edits, 0 textures, 0 uploads
- **Stage 2:** 131 property edits + 66 added parts, 0 textures, 0 uploads, 0 scripts, +876 triangles
- **Stage 3:** planned only: text / icon polish and part merges that lower the count (docs/QC_STATIONS_V81.md part E)
- **Frozen gameplay:** hatch 30 s · pull 2.5 s at 7 studs · guardian wake 1.5 s, chase 12, catch 2.5 s · treadmill 120 + 50 x (L+1)^2, max 35 · rebirth 1,000 Speed + 25% · gates 0/100/200/300/400/500 Speed
- **PropServer rule:** the 4 station models (HelperStand, Plot Treadmill, RebirthAltar, UpgradeBoardModel) are replaced unless PropReplaced = true; all 8 models carry PropReplaced = true and StationsV80, never remove them

## 6. Do and don't

**Do**
- Snap every base to the real ground top under it: 16.16 plaza / board pad, 16.10 yard floor, 16.60 plot pad, 16.22 gate road.
- Keep one navy glass family with a single cyan frame line per plate; trim widths 0.10 to 0.20 studs (reference block 3).
- Keep CanCollide off for added trim, frames and plates; station bodies keep their existing collide flags.

**Don't**
- Do not add textures, uploads or MeshParts in stages 1 and 2; every added part is a stock Part with no asset id.
- Do not change gameplay numbers, scripts, units, helpers, guardians, terrain, audio, HUD, movement or saves.
- Do not touch SpeedLines / TreadmillClient runtime streaks and rings; they scroll on purpose.

## 7. Build checklist

- [ ] pending state: 20 passed, 0 failed — the 23 stage-1 defects and 13 stage-2 defects are present before the fix
- [ ] applied state: 27 passed, 0 failed — every stage-1 and stage-2 defect fixed, 308/308 contacts hold, both markers set
- [ ] second --apply is a no-op; --rollback restores workspace 1,926 parts and clears QcStationsV81 and QcStationsV81S2
- [ ] workspace parts 1,992 of 3,000, proxies 2,896 of 3,000, 0 texture children added, 0 asset ids added, 0 scripts changed
- [ ] PropReplaced = true and StationsV80 kept on all 8 station models (PropServer must not swap the stations back)
