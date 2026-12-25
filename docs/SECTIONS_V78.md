# Steal a Manhwa Pack - 0.78.0 Safe Zone and Plots Pass (models and design only)

| Item | Value |
|---|---|
| Pass | 0.78.0 Safe Zone and Plots Pass |
| Scope | Models and design only: place data, apply script, tests, renders, this doc |
| `Place1.rbxl` in this repo | **Not edited by this pass.** Landed on main at `0e13cb5` (0.78.0 terrain pass merged after the 0.79.0 movement pass). That place has sha256 starting `ca155edb78217c27` and `GameConfig.Version` `0.79.0`; see the landing check in section 7 |
| Live place / `publish.mjs` / uploads | **Not touched**. No API keys used |
| New asset ids | **0** (74 plain `Part` blocks, 17 text-only `SurfaceGui`s, no meshes, no images, no sounds) |
| Version labels | Files and marker use `0.78.0` (0.0.0 form). `GameConfig.Version` is not changed by this pass (it is `0.79.0` on main at landing); the publisher bumps it |
| Data source of truth | `sections_v78/sections_v78.json` (written by `sections_v78/build_sections_v78.py`) |
| Apply script | `sections_v78/apply_sections_v78.luau` (dry run by default, `--apply` writes, idempotent) |
| Tests | `sections_v78/sectionsv78_tests.luau` (19 tests, to add to `devtools/tests/` at merge) |
| Renders | `promo/sections_v78/` (22 renders + 3 contact sheets + 4 boards) |

No gameplay script changed. Coins, Speed, prices, odds, rebirth cost, helper tiers, trails, summons,
HUD panels, remotes and save data are untouched. No paid items, no PvP, one helper type, free packs only,
real manhwa titles as plain text only, no cover art.

---

## 1. What is weak in the safe zone and the plot row now (0.76.0 place)

Facts are from `sections_v78/scene_v77.json` (dump of the real `Place1.rbxl`, 2,021 Workspace
BaseParts) and `devtools/maprevamp/apply_maprevamp.luau`.

### 1.1 Safe zone

1. **Spawn has no frame.** `SpawnLocation` is a bare 8x8 white pad on a 106x48 plaza. The only spawn
   mark is a flat ring built from 40 parts (`BaseFx.SpawnRing_1..22`, `BaseFx.SpawnRingInner_1..18`,
   y 16.19, 0.06 tall). It reads as a floor decal and costs 40 of the 3,000 phone part slots.
2. **No "SAFE ZONE" label in the yard.** The manhwa title banners are on the outside face of the front
   wall (`TitleBanners`, z 376.35, x -486..-270 and -84..132), outside the 162-stud wall opening
   (x -264.5..-102.5). A player at spawn sees no text that names the safe zone or the way to the zones.
3. **No marker at the safe line.** The safe band (z 381..391) is a flat strip with a text label; the
   162-stud wall opening has no frame, so the route to Zone Gate 1 is unbounded on both sides.
4. **No centrepiece.** The spawn plaza (x -236.5..-130.5, z 388..436) is empty between the spawn pad
   (-188, 416), the leaderboard board at x -146 and the plaza edge; the nearest landmarks are the Torii
   gate at z 540 and the safe crystal at (-68, 386), both far from spawn.
5. **Leaderboard is hard to spot from 42 studs.** `SocialBoard.BoardScreen` is 11x10 at (-146, 23.6,
   416) facing -X (the right side for spawn). Its only "LEADERBOARD" text is inside the screen; the top
   is a 0.22-thick glow strip at y 28.92. Nothing above the board names it at a glance.
6. **Guardian rules have no world sign.** "Guardians wake in 1s / catch at 3.5 studs" and the speed
   gates 0/100/200/300/400/500 exist only in HUD panels and small gate labels, not on the road.
7. **Bare avenue.** 210 studs of 35-wide pavement (z 436..646) with two trim lines and the Torii; no
   overhead signs, no lamps between z 436 and z 643. The two lane lamps at z 643.4 are the first.
8. **Market stalls have no sign.** `ManhwaStall_1` (-120, 464.2, serves toward -Z) and `ManhwaStall_2`
   (-212, 512, serves toward +X) are wood boxes with bare 3.95x2.24 back panels. The `SellStall` counter
   top is red.
9. **Services have no entry mark.** The east service plaza (x 16..104, z 648..728) holds the helper
   stand (42, 690) and rebirth altar (72, 700), but the entry from the plot lane at x 16..19 is open
   grass and paving with nothing naming it.
10. **No benches, no bins, no plaza seating.** The yard has none (`scene_v77.json`).
11. **Both rings in a plot glow cyan.** `SpeedRing.RingGlow` and `HelperRing.RingGlow` are both
    rgb(0, 212, 255), so the Speed ring and the Helper ring do not read as two different stations.

### 1.2 Plot row

1. **Accents repeat.** `PLOT_ACCENTS = { cyan, blue }` alternates (`apply_maprevamp.luau:685, 767`):
   Plots 1/3/5 are cyan, Plots 2/4 are blue. The five plots have no identity of their own.
2. **No plot number at the gate.** Every plot board says `YOUR PLOT` (`apply_maprevamp.luau:694`),
   and the boards stand at z 728.2, 43 studs behind the gate line. Nothing on the fence says which
   plot is which.
3. **Gates are low fence openings.** Each gate is two posts 0.9 x 3.1 x 0.9 (y 18.2, top 19.75) with a
   1.25 x 0.35 cap (top 20.075): a 3.45-stud fence next to 7.8-stud machines. Clear width is 16.10
   studs (inner faces cx +- 8.05); the doormat is 17.0 wide, wider than the gate gap. No arch, no beam.
4. **No paths to or between plots.** Treadmill (cx +14.2, z 671.55..677.95), Speed ring (cx +11.85, z
   680.35), Helper ring (cx +16.9, z 680.35) and Helper station (cx +16.9, z 683.4) stand on the raw
   lane edge and front strip; helpers/rings sit on grass/dirt seams. Pads are 40 x 40 at z 685..725
   with 8-stud grass gaps (48-stud pitch) and no path between plots.
5. **The plot floor marks are all cyan on all plots**: 16 `HatchPadRing` segments, 8 `HatchPadMark`
   bars, `HatchPadCore`, 4 pad edges. At a distance the row is one repeated cyan pattern.
6. **No light and no separation at the back.** Boards at z 728.2 are unlit; divider gaps between plots
   are dark grass with nothing in them.
7. **Front rails do not match a taller gate.** `FenceRail_1..4` are 11.5 long from the corner post
   (cx +- 20) to the old inner post at cx +- 8.5; a wider gate needs new rail lengths.

---

## 2. Reference sheet (seven blocks)

This pass is a prop and layout set; the reference sheet below is the written sheet for it. The
Blender proxies in `promo/sections_v78/` show the same views in 3D.

### Blocks 1-4: front, side, back, 3/4 views

Front elevations (1 monospace column = 1 stud, not to scale; headings in studs):

```
SPAWN FRAME (front, from the spawn pad looking +Z)        ZONE GATEWAY (front, from spawn looking -Z)
  |<------------------ 14.0 --------------->|               |<-------------------------- 48.8 -------------------------->|
  |  SAFE ZONE        SPAWN PLAZA          |  y 24.96       | [orb]          ZONE WALKWAY            [orb] |  y 32.16
  +----------------------------------------+  header 1.8    +------------ 26.0 header 3.6 -----------+  y 28.56
  |  (post 0.8)                  (post 0.8)|  y 23.16       |  pylon 1.8                    pylon 1.8  |  y 27.66
  |  x -194.6                    x -181.4  |  y 16.16       |  x -207.0                     x -160.0   |  y 16.16
  |<---------------- 12.4 clear ---------->|                |<---------------- 45.2 clear ----------->|

PLOT GATE (front, from the lane looking +Z)               STORY BEACON (front, at -222, 416)
  |<-------------------- 21.6 -------------------->|         |    /\    |  crystal 2.4 x 3.0, yaw 45, top 28.86
  | PLOT n | HOME PLOT | SPEED |  HELPERS         | y 26.75  |   /  \   |
  +-----------------------------------------------+ y 25.55  |  [collar 2.6]  y 25.36..25.86
  |  post 1.3                          post 1.3  |          |  ||shaft 2.0 x 9.0||  + 2 gold fins 0.45 x 6.4
  |  x = cx - 9.3                  x = cx + 9.3  |          |  [plinth 4.2 x 0.7]  y 16.16..16.86
  |<-------------- 17.3 clear ------------------->|         |  [base glow 5.6 x 0.06, cyan neon]
```

* **Front**: `overview_after.png`, `gate_plot1..5.png`, `spawn_view_toward_plots.png`,
  `spawn_view_toward_zones.png`, `station_*.png`.
* **Side / 3-4**: `overview_after.png` (3/4 aerial from the back-right), `station_rebirth_altar.png`,
  `station_helper_stand.png`, `station_helper_station.png`, `station_market_mart.png` (north side, the
  serving side), `station_market_books.png` (east side, the serving side).
* **Back**: `spawn_from_avenue_after.png` shows the Back faces of the spawn header and the guardian
  gantry (the player sees them when walking back from the plots).

### Block 5: silhouette test

* Plot gate at 35 studs (`gate_plot2.png` ...): two 8.4-stud posts + 21.6 x 1.2 beam rise to y 26.75,
  about 7 studs above the tallest machine (console top y 18.6). In `overview_after.png` the five
  arches read as five separate "P" shapes along the lane.
* Spawn frame: a 14 x 1.8 bar at y 23.16..24.96 above the pad, visible against the sky from the avenue
  (`spawn_from_avenue_after.png`).
* Guardian gantry: a 39.5 x 2.2 bar at y 26.1..28.3 across the whole avenue; its lit chips are the
  brightest thing at the plaza edge.
* Beacon: 12.7 studs of shaft + plinth + crystal (16.16..28.86) with a 45-degree cyan crystal and gold
  fins, a vertical shape that no other prop in the yard has.
* All new signs are plain text on navy glass; no picture, cover or logo appears in any silhouette.

### Block 6: palette hex codes and roles

| Hex | RGB | Role in this pass |
|---|---|---|
| `#051428` | 5, 20, 40 | Navy base (sign text on chips, ring inner) |
| `#0a192f` | 10, 25, 50 | Navy glass sign fill, beams, headers, bench seat, posts |
| `#142c56` | 20, 44, 86 | Navy 3: shaft, bench base, bin body, lamp arms, stall counters |
| `#00d4ff` | 0, 212, 255 | Plot 1 accent, speed ring glow, chips, zone orbs, runner, nebula lights |
| `#1e90ff` | 30, 144, 255 | Plot 2 accent, helper ring glow, helper station panel, helper beacon |
| `#8cffd2` | 140, 255, 210 | Plot 3 accent |
| `#ffbe3c` | 255, 190, 60 | Plot 4 accent, gold: headings, collar, fins, flames, finial, walkway runner |
| `#a855f7` | 168, 85, 247 | Plot 5 accent |
| `#f4f8ff` | 244, 248, 255 | White text, fence rails, beam text |
| `#c8ecff` | 200, 236, 255 | Lamp heads (path lamps, lane lamp heads) |
| `#ff465a` | 255, 70, 90 | Guardian warning heading |
| `#e83c4a` | 232, 60, 74 | Market stall roof, torii red (existing, kept) |
| `#4a8be0` | 74, 139, 224 | Tier Rare: summon pad 1 |
| `#9b5cf0` | 155, 92, 240 | Tier Epic: summon pad 2 |
| `#f2b93b` | 242, 185, 59 | Tier Legendary: summon pad 3 |
| `#8e98a6` | 142, 152, 166 | Tier Common: trails row 1 |
| `#e0362f` | 224, 54, 47 | Tier Mythic: trails row 5 |
| `#c8beaa` | 200, 190, 170 | Stone path fill (approaches, dividers) |

Tier colours are the live `SummonsLogic.TierColors` and `TrailsLogic.TierColors` values
(`#4A8BE0`, `#9B5CF0`, `#F2B93B`, `#8E98A6`, `#E0362F`).

### Block 7: exact sizes in studs, do / don't

Exact sizes (all plain Parts; position is the part centre x, y, z):

| Part | Position | Size (x, y, z) | Color / material |
|---|---|---|---|
| SpawnFrame_PostNW/NE/SW/SE | (-194.6 / -181.4, 19.66, 409.5 / 422.5) | 0.8, 7.0, 0.8 | navy2 / SmoothPlastic, collide |
| SpawnFrame_BeamN | (-188, 23.46, 409.5) | 14.0, 0.6, 0.7 | navy2 |
| SpawnFrame_Header | (-188, 24.06, 422.5) | 14.0, 1.8, 0.7 | navy2, 2 GUIs |
| ZoneGateway_PylonL/R | (-207 / -160, 21.91, 380) | 1.8, 11.5, 1.8 | navy2, collide |
| ZoneGateway_TopBeam | (-183.5, 28.41, 380) | 48.8, 1.5, 2.0 | navy2 |
| ZoneGateway_Header | (-183.5, 30.36, 380) | 26.0, 3.6, 0.6 | navy2, 1 GUI (Back) |
| ZoneGateway_OrbL/R | (-207 / -160, 29.71, 380) | 1.1, 1.1, 1.1 | cyan neon, Ball |
| StoryBeacon_BaseGlow | (-222, 16.19, 416) | 5.6, 0.06, 5.6 | cyan neon, tr 0.35 |
| StoryBeacon_Plinth | (-222, 16.51, 416) | 4.2, 0.7, 4.2 | navy2, collide |
| StoryBeacon_Shaft | (-222, 21.36, 416) | 2.0, 9.0, 2.0 | navy3, collide |
| StoryBeacon_Collar | (-222, 25.61, 416) | 2.6, 0.5, 2.6 | gold |
| StoryBeacon_Crystal | (-222, 27.36, 416) | 2.4, 3.0, 2.4, yaw 45 | cyan neon, tr 0.12 |
| StoryBeacon_FinL/R | (-223.15 / -220.85, 20.06, 416) | 0.45, 6.4, 1.4 | gold |
| SocialHeader | (-145.65, 29.78, 416) | 0.5, 1.5, 11.0 | navy2, 1 GUI (Left) |
| SocialBaseGlow | (-147.45, 16.72, 416) | 0.12, 0.12, 12.2 | gold neon |
| GuardianGantry_PostL/R | (-202.9 / -164.1, 21.1, 441) | 0.9, 10.0, 0.9 | navy2, collide |
| GuardianGantry_Header | (-183.5, 27.2, 441) | 39.5, 2.2, 0.7 | navy2, 2 GUIs |
| PlotRowGantry_PostL/R | (-202.9 / -164.1, 21.1, 630) | 0.9, 10.0, 0.9 | navy2, collide |
| PlotRowGantry_Header | (-183.5, 27.2, 630) | 39.5, 2.2, 0.7 | navy2, 1 GUI (Front) |
| ZoneWalkRunner | (-183.5, 16.20, 376.5) | 10.0, 0.06, 9.0 | gold neon, tr 0.25 |
| PathLamp_*_Post / _Head | 5 lamp posts (see 3.2) | 0.5, 5.4, 0.5 / 2.6, 0.4, 0.6 | navy2 collide / ice neon |
| Bench1_Base/Seat/Back | (-232.6 / -233.05, 16.435 / 16.85 / 17.185, 423.8) | 0.8, 0.55, 3.0 / 1.15, 0.28, 3.4 / 0.24, 0.95, 3.4 | navy3 / navy2, collide |
| Bench2_Base/Seat/Back | (58, 16.435 / 16.85 / 17.185, 719.8 / 719.8 / 720.2) | 3.0, 0.55, 0.8 / 3.4, 0.28, 1.15 / 3.4, 0.95, 0.24 | navy3 / navy2, collide |
| Bin1_Body / Bin1_Lid | (-150.5, 16.835 / 17.6, 427.5) | 1.1, 1.35, 1.1 / 1.35, 0.18, 1.35 | navy3 collide / cyan neon |
| Bin2_Body / Bin2_Lid | (63, 16.835 / 17.6, 719.4) | same as Bin1 | same as Bin1 |
| PlotGate_n_ArchBeam | (cx, 26.15, 685.0) | 21.6, 1.2, 1.5 | navy2, 1 GUI (Front) |
| PlotPath_n | (cx, 16.12, 675.75) | 5.0, 0.08, 8.5 | stone, collide |
| DividerPath_1..4 | (cx + 24, 16.13, 698.75) | 2.4, 0.08, 54.5 | stone, collide |
| ServicePortal_PostA/B | (18.5, 21.16, 651 / 667) | 1.0, 10.0, 1.0 | navy2, collide |
| ServicePortal_Header | (18.5, 27.16, 659) | 1.0, 2.0, 18.0 | navy2, 1 GUI (Left) |
| HelperBeacon | (42, 25.05, 688.4) | 2.4, 0.7, 0.5 | blue neon |
| AltarFlame_L/R | (70.5 / 73.5, 26.85, 703.3) | 0.9, 1.1, 0.9, yaw 45 | gold neon |
| SummonPad_1/2/3 | (-313, 16.20, 559.2 / 566.0 / 572.8) | 4.6, 0.08, 5.0 | tier Rare / Epic / Legendary neon, tr 0.15 |
| SummonBoard | (-322, 18.80, 566) | 0.5, 5.4, 10.0 | navy2, collide, 1 GUI (Right) |
| TrailsStop | (-203, 19.5, 540) | 0.5, 6.8, 4.6 | navy2, collide, 1 GUI (Right) |
| BoardFinial | (-262, 28.7, 656) | 1.4, 0.6, 1.4 | gold neon |

Plot centres: `cx` = -200, -152, -104, -56, -8 (Plots 1..5).

Do:

* Keep every new sign as plain text on navy glass with the live numbers and live titles.
* Keep every new prop as a plain Part block (12 triangles); no meshes, no uploads.
* Keep the guard: any missing or duplicate anchor stops the apply script before it writes.
* Keep the plot gate pass-through at 17.3 studs or wider and the hatch pad circle (r = 8.2) clear.
* Update `LIVE` in `build_sections_v78.py` and re-apply on a fresh place if `GameConfig` numbers change.

Don't:

* Don't put prices ("$") on any new sign; the live billboards (`Treadmill`, plot boards, `SellSign`)
  already show prices from the server, and `price sweep` scans place text for drifted prices.
* Don't add `ProximityPrompt`, click detectors, scripts or images to the new dressing (tests forbid it).
* Don't move, resize or hide any prompt part, station, ring, pad, board or doormat (92 locked anchors).
* Don't re-run `devtools/maprevamp/apply_maprevamp.luau` after this pass (it rebuilds the 58 removed
  rings and resets the plot accents).
* Don't use cover art, logos, character likeness or manhwa titles inside a picture.

---

## 3. New layout design

### 3.1 One look at the map (z axis, -Z = zones, +Z = plots)

```
 z 366  Zone Gate 1 (zones p1..p6 start here, unchanged)
 z 372  front wall opening x -264.5..-102.5
 z 372..381  ZoneWalkRunner (gold neon, 10 x 9) on PaveSafeLink -> leads to the gateway
 z 380  ZoneGateway frame: pylons x -207 / -160, header at y 28.6..32.2 "ZONE WALKWAY"
 z 381..391  safe band (existing)
 z 388..436  spawn plaza: StoryBeacon (-222, 416), SpawnFrame (x -188, z 409.5..422.5),
             SocialHeader + Leaderboard at x -145.65, Bench1 (-232.6, 423.8), Bin1 (-150.5, 427.5)
 z 436  plaza edge
 z 441  GuardianGantry: Front = GUARDIAN WARNING (read from spawn, 25 studs ahead),
        Back = SPEED GATES zone 1..6 (read from the avenue, walking back)
 z 436..646  avenue x -201..-166: PathLamps at z 441 both sides; Torii 540; TrailsStop (-203, 540)
 z 630  PlotRowGantry: Front = HOME PLOTS 1-5 (read from spawn / avenue)
 z 646..671.5  plot lane
 z 651..667  ServicePortal at x 18.5 (east entry of the services plaza, header "STUDIO SERVICES")
 z 671.5..680  PlotPath_n (5 wide) from lane to doormat, flush top 16.16
 z 671.5..726  DividerPath_1..4 at x = cx + 24 (2.4 wide) between plots
 z 671.5..678  treadmill deck (cx + 14.2, z 674.75) and its prompt, unchanged
 z 685  plot gate: posts cx +- 9.3 (1.3 x 8.4), caps y 25.30, arch beam y 26.15 "PLOT n"
 z 685..725  plot pads (unchanged)
 z 728  plot boards (unchanged positions, accent stroke)
```

### 3.2 Safe zone: 48 new parts

| Model | Part | Pos (x, y, z) | Size | Look | Role |
|---|---|---|---|---|---|
| SpawnFrame | PostNW, PostNE | (-194.6 / -181.4, 19.66, 409.5) | 0.8 x 7.0 x 0.8 | navy2, collide | north pair (zones side) |
| SpawnFrame | PostSW, PostSE | (-194.6 / -181.4, 19.66, 422.5) | 0.8 x 7.0 x 0.8 | navy2, collide | south pair (plots side) |
| SpawnFrame | BeamN | (-188, 23.46, 409.5) | 14.0 x 0.6 x 0.7 | navy2 | ties the north pair |
| SpawnFrame | Header | (-188, 24.06, 422.5) | 14.0 x 1.8 x 0.7 | navy2 + 2 GUIs | "SAFE ZONE" readable from spawn and from the avenue |
| ZoneGateway | PylonL, PylonR | (-207 / -160, 21.91, 380) | 1.8 x 11.5 x 1.8 | navy2, collide | frame the safe line; opening 45.2 studs |
| ZoneGateway | TopBeam | (-183.5, 28.41, 380) | 48.8 x 1.5 x 2.0 | navy2 | carries the header and orbs |
| ZoneGateway | Header | (-183.5, 30.36, 380) | 26.0 x 3.6 x 0.6 | navy2 + 1 GUI (Back) | "ZONE WALKWAY / ZONES 1-6 AHEAD ..." read from spawn |
| ZoneGateway | OrbL, OrbR | (-207 / -160, 29.71, 380) | 1.1 x 1.1 x 1.1 | cyan neon, Ball | cyan globes on the beam |
| StoryBeacon | BaseGlow | (-222, 16.19, 416) | 5.6 x 0.06 x 5.6 | cyan neon, tr 0.35 | light pool on the plaza |
| StoryBeacon | Plinth | (-222, 16.51, 416) | 4.2 x 0.7 x 4.2 | navy2, collide | pedestal |
| StoryBeacon | Shaft | (-222, 21.36, 416) | 2.0 x 9.0 x 2.0 | navy3, collide | 12.7-stud vertical landmark |
| StoryBeacon | Collar | (-222, 25.61, 416) | 2.6 x 0.5 x 2.6 | gold | gold band under the crystal |
| StoryBeacon | Crystal | (-222, 27.36, 416) | 2.4 x 3.0 x 2.4, yaw 45 | cyan neon, tr 0.12 | 45-degree cyan crystal, top 28.86 |
| StoryBeacon | FinL, FinR | (-223.15 / -220.85, 20.06, 416) | 0.45 x 6.4 x 1.4 | gold | twin gold fins on the shaft |
| SocialBoardDress | SocialHeader | (-145.65, 29.78, 416) | 0.5 x 1.5 x 11.0 | navy2 + 1 GUI (Left) | "LEADERBOARD / TOP INCOME" above the existing screen, read from spawn at 42 studs, letters start at y 29.03 |
| SocialBoardDress | SocialBaseGlow | (-147.45, 16.72, 416) | 0.12 x 0.12 x 12.2 | gold neon | gold light line at the plinth base |
| GuardianGantry | PostL, PostR | (-202.9 / -164.1, 21.1, 441) | 0.9 x 10.0 x 0.9 | navy2, collide | flank the avenue mouth |
| GuardianGantry | Header | (-183.5, 27.2, 441) | 39.5 x 2.2 x 0.7 | navy2 + 2 GUIs | warning + speed gates |
| PlotRowGantry | PostL, PostR | (-202.9 / -164.1, 21.1, 630) | 0.9 x 10.0 x 0.9 | navy2, collide | flank the avenue before the plot row |
| PlotRowGantry | Header | (-183.5, 27.2, 630) | 39.5 x 2.2 x 0.7 | navy2 + 1 GUI (Front) | "HOME PLOTS · 1-5" |
| ZoneWalkRunner | runner | (-183.5, 16.20, 376.5) | 10.0 x 0.06 x 9.0 | gold neon, tr 0.25 | lit walkway strip from the wall line to the gateway |
| PathLamps | 5 x Post + Head | (-205.6, 441), (-161.4, 441), (28, 662), (94, 662), (-60, 483.6); post y base+2.7, head y base+5.6 | 0.5 x 5.4 x 0.5 + 2.6 x 0.4 x 0.6 | navy2 collide + ice neon | light the avenue mouth, the services entry and the market lane |
| Benches | Bench1 (facing +X) | (-232.6, 423.8) base/seat/back y 16.435 / 16.85 / 17.185 | 0.8 x 0.55 x 3.0, 1.15 x 0.28 x 3.4, 0.24 x 0.95 x 3.4 | navy3 + navy2, collide | seat facing the beacon and spawn |
| Benches | Bench2 (facing -Z) | (58, 719.8) | 3.0 x 0.55 x 0.8, 3.4 x 0.28 x 1.15, 3.4 x 0.95 x 0.24 | navy3 + navy2, collide | rest pocket by the altar, faces the plaza |
| Bins | Bin1 | (-150.5, 427.5) body/lid y 16.835 / 17.6 | 1.1 x 1.35 x 1.1 + lid 1.35 x 0.18 x 1.35 | navy3 + cyan neon | beside the leaderboard |
| Bins | Bin2 | (63, 719.4) | same as Bin1 | navy3 + cyan neon | beside Bench2 |

### 3.3 Plot row: 14 new parts and per-plot identity

Plot accents (one per plot, used on fence caps, pad edges, hatch rings/marks, board stroke and
header line, treadmill strips and speed lines, and the gate arch):

| Plot | cx | Accent | Name | Gate clear width | Arch text |
|---|---|---|---|---|---|
| 1 | -200 | `#00d4ff` | CYAN | 17.30 | PLOT 1 / HOME PLOT / SPEED / HELPERS |
| 2 | -152 | `#1e90ff` | BLUE | 17.30 | PLOT 2 / HOME PLOT / SPEED / HELPERS |
| 3 | -104 | `#8cffd2` | MINT | 17.30 | PLOT 3 / HOME PLOT / SPEED / HELPERS |
| 4 | -56 | `#ffbe3c` | GOLD | 17.30 | PLOT 4 / HOME PLOT / SPEED / HELPERS |
| 5 | -8 | `#a855f7` | PURPLE | 17.30 | PLOT 5 / HOME PLOT / SPEED / HELPERS |

| Model | Part | Pos | Size | Look | Role |
|---|---|---|---|---|---|
| PlotRow/PlotGates | PlotGate_n_ArchBeam (5) | (cx, 26.15, 685) | 21.6 x 1.2 x 1.5 | navy2, non-colliding, Front GUI | sits on the two tall post caps (top 25.55); beam top 26.75; text faces the plot lane |
| PlotRow/PlotPaths | PlotPath_n (5) | (cx, 16.12, 675.75) | 5.0 x 0.08 x 8.5 | stone, collide, top 16.16 | approach path from the lane (z 671.5) to the doormat (z 680.0), flush with both |
| PlotRow/PlotDividers | DividerPath_1..4 | (cx + 24, 16.13, 698.75) = x -176, -128, -80, -32 | 2.4 x 0.08 x 54.5 | stone, collide, top 16.17 | path between plot n and n+1, z 671.5..726.0, runs under the existing lane lamps at z 678.6 |

Per plot restyles (same 68 ops on each plot, see section 4): fence caps/edges/hatch marks/board top to
the plot accent, Board GUI stroke + header line to the accent, `SpeedRing.RingGlow` stays cyan (now
named by the SPEED chip), `HelperRing.RingGlow` becomes blue `#1e90ff`, `HelperStation.BackPanel`
blue, `HelperStation.Base` navy2, `Treadmill.SideStripL/R` and `SpeedLine1..6` to the plot accent.

### 3.4 Stations and market: 12 new parts + 2 signs on existing parts

| Station | Dressing | Position | What makes it read at a glance |
|---|---|---|---|
| Rebirth altar (locked: dais 10x10 at 72, 700; orb (72, 21.4, 700), prompt 11, reach 12) | AltarFlame_L, AltarFlame_R (gold neon 0.9 x 1.1 x 0.9, yaw 45) on the gold arch top; DaisTrimLow/High now gold; ServicePortal header names it | flames (70.5 / 73.5, 26.85, 703.3); header x 18.5, z 651..667 | gold arch + twin gold flames above the cyan orb; "STUDIO SERVICES · HELPERS · REBIRTH ALTAR" frames the entry from the plot lane |
| Treadmill deck (locked: deck (cx+14.2, 16.4, 674.75), prompt on deck) | Plot accent on Treadmill strips and speed lines; PlotPath_n leads from the lane straight to the deck and speed ring | per plot, cx + 14.2, z 674.75 | PLOT n arch shows the SPEED chip (cyan); deck strips and speed lines take the plot accent |
| Helper station rings (Intern, Editor, Producer) | HelperRing.RingGlow -> blue; HelperStation.BackPanel blue; HelperStation.Base navy2; plot arch HELPERS chip (blue) | per plot, ring (cx+16.9, 16.14, 680.35), station (cx+16.9, 16.6, 683.4) | the two rings now differ: cyan = Speed, blue = Helpers; blue chip on the arch |
| Helper stand (safe zone; prompts on Board and Counter) | HelperBeacon (blue neon 2.4 x 0.7 x 0.5) on the roof front edge; CounterTrim/Low -> blue | beacon (42, 25.05, 688.4) | blue roof + blue trim + blue beacon bar over the 3 tier orbs |
| Trails stop (HUD panel, new non-interactive marker) | TrailsStop board (navy glass, 0.5 x 6.8 x 4.6) with 5 tier rows; no prompt | (-203, 19.5, 540), Right (+X) face down the avenue beside the Torii | 4.6 x 6.8 sign with gold "TRAILS" + 5 tier colour bars; lists Dust Runner, Tide Dash, Violet Pulse, Solar Streak, Crimson Break |
| Summon pads (new non-interactive dressing at the SummonArch end pad) | 3 flat tier pads (4.6 x 5.0) + SummonBoard (0.5 x 5.4 x 10.0) | pads (-313, 16.20, 559.2 / 566.0 / 572.8); board (-322, 18.80, 566), Right (+X) face | three coloured pads (Rare blue, Epic purple, Legendary gold) lead the eye to the board listing Teenage Mercenary, GOSU, The Breaker |
| Upgrade board (prompt on BoardPost) | BoardFinial (gold neon 1.4 x 0.6 x 1.4) on BoardTop; BoardGlow/Glow2 -> gold | (-262, 28.7, 656) | gold cap over the cyan board frame; existing billboard "UPGRADES" stays |
| Leaderboard (SocialBoard screen faces -X) | SocialHeader + SocialBaseGlow; BoardBack navy2, Plinth navy3, TopGlow gold | (-145.65, 29.78, 416) | gold "LEADERBOARD" header above the screen, visible from spawn |
| Market stalls | Stall BackPanel signs (text only); BackPanel navy2, CounterBase navy3, CounterTop gold | ManhwaStall_1 BackPanel (-120, 18.5, 465.12) Front (-Z); ManhwaStall_2 BackPanel (-212.92, 18.5, 512) Front (+X after yaw -90) | "MANHWA MART" / "BOOK STALL" + "STORY STALL" on the stall's serving side; roofs stay red; SellStall counter top gold |

The trails panel and the summon panel are **HUD-only** in 0.76.0: there is no world trails station and
no world summon pad in `Place1.rbxl` (only `SummonArch` at (-300, 566) with its sign and the west end
pad paving). The TrailsStop board and the three SummonPads are therefore new **non-interactive**
dressing; they carry no prompt, no script and no remote. The HUD panels stay as they are.

### 3.5 Signs: 17 new SurfaceGuis (navy glass, plain text)

| # | Part | Face | Read from | Text (title / lines) |
|---|---|---|---|---|
| 1 | SpawnFrame_Header `V78SpanHeaderFront` | Front (-Z) | spawn pad, 6.5 studs | SAFE ZONE / SPAWN PLAZA |
| 2 | SpawnFrame_Header `V78SpanHeaderBack` | Back (+Z) | avenue, walking to spawn | SAFE ZONE / SPAWN PLAZA |
| 3 | ZoneGateway_Header `V78Gateway` | Back (+Z) | spawn plaza, 36 studs | ZONE WALKWAY / ZONES 1-6 AHEAD · SAFE ZONE ENDS AT THIS LINE / GUARDIANS WAKE PAST THIS LINE · GATES 0/100/200/300/400/500 |
| 4 | SocialHeader `V78SocialHeader` | Left (-X) | spawn, 42 studs | LEADERBOARD / TOP INCOME |
| 5 | GuardianGantry_Header `V78GuardianWarn` | Front (-Z) | spawn, 25 studs | GUARDIAN WARNING / PAST THE SAFE LINE · GUARDIANS WAKE IN 1.5s · CATCH AT 2.5 STUDS |
| 6 | GuardianGantry_Header `V78SpeedGates` | Back (+Z) | avenue, walking back | SPEED GATES / chips ZONE 1 · 0, ZONE 2 · 100, ZONE 3 · 200, ZONE 4 · 300, ZONE 5 · 400, ZONE 6 · 500 |
| 7 | PlotRowGantry_Header `V78PlotRow` | Front (-Z) | spawn / avenue | HOME PLOTS · 1-5 / PLOT 1 TO PLOT 5 · SPEED & HELPER STATIONS AT EVERY GATE |
| 8-12 | PlotGate_n_ArchBeam `V78PlotGateN` | Front (-Z) | plot lane | PLOT n / HOME PLOT / chips SPEED (cyan), HELPERS (blue) |
| 13 | ServicePortal_Header `V78ServicePortal` | Left (-X) | plot lane, east entry | STUDIO SERVICES / HELPERS · REBIRTH ALTAR |
| 14 | SummonBoard `V78SummonBoard` | Right (+X) | west path / pads | SUMMON PADS / OPEN THE SUMMON PANEL FROM THE HUD / RARE · TEENAGE MERCENARY, EPIC · GOSU, LEGENDARY · THE BREAKER / ONE AT A TIME · PULLS A GUARDIAN FOR 20s |
| 15 | TrailsStop `V78TrailsStop` | Right (+X) | avenue | TRAILS / OPEN THE TRAILS PANEL FROM THE HUD / COMMON · DUST RUNNER, RARE · TIDE DASH, EPIC · VIOLET PULSE, LEGENDARY · SOLAR STREAK, MYTHIC · CRIMSON BREAK / ONE AT A TIME · SHOWS WHILE YOU SPRINT, SLIDE, DODGE OR WALL RUN |
| 16 | ManhwaStall_1/BackPanel `V78MartSign` | Front (-Z) | market lane north side | MANHWA MART / STORY STALL |
| 17 | ManhwaStall_2/BackPanel `V78BookSign` | Front (+X) | avenue | BOOK STALL / STORY STALL |

Visible from spawn (no turn, 22° lens or better):
* Guardian warning: 25 studs straight ahead on the +Z side (`spawn_view_toward_plots.png`).
* Spawn frame "SAFE ZONE": 6.5 studs overhead in the same view.
* Leaderboard header: 42 studs to the east (x -145.65), faces -X toward spawn (`spawn_from_avenue_after.png` shows the board line).
* Zone walkway gateway: 36 studs behind spawn toward -Z, read when turning to the zones (`spawn_view_toward_zones.png`).
* Plot row gantry: 214 studs ahead at z 630; 39.5 studs wide (the broad bar is visible in `overview_after.png`).

Fonts and glass: navy fill `#0a192f` at 0.94 opacity, 2 px accent `UIStroke` at 0.08 transparency,
`UICorner` radius 3-14 px, `PixelsPerStud` 24-96, `LightInfluence = 0`, GothamBlack / GothamBold /
Gotham faces created with `roblox.Font.new("GothamBlack")` the same way as `apply_maprevamp.luau`.
All labels are `TextScaled`; the longest static line is 64 characters (inside the 26-stud gateway
header).

### 3.6 Walkway to the zones (no tram)

A tram was rejected: a moving tram needs runtime parts and a script (not in this design-only pass),
and it would change the locked walk times and pacing between the safe zone and Gate 1. The walkway is
built from parts only: the existing `PaveSafeLink` plus the new 10 x 9 gold `ZoneWalkRunner` (y 16.20,
z 372..381), framed by the 48.8-stud `ZoneGateway` at the safe line (z 380) with a "ZONE WALKWAY"
header, and closed by the existing safe band. Cost: the gateway frame (6 parts) + runner (1 part) +
2 path lamps.

### 3.7 What is removed (58 parts)

| Source | Parts | Why safe |
|---|---|---|
| `MapAdditions/BaseFx/SpawnRing_1..22` + `SpawnRingInner_1..18` | 40 | flat decorative floor ring around spawn (blue SmoothPlastic + cyan Neon wedges, y 16.19, tr 0.10/0.15); no prompt, no GUI, no script reference (grep over `devtools/extracted`, `devtools/tests`, `devtools/*.mjs`, `devtools/*.luau` outside the builder `apply_maprevamp.luau` returns 0 hits) |
| `MapAdditions/Yard/Floor/SafeCrystalRing_1..18` | 18 | flat ring segments around the safe crystal at (-68, 386); `SafeCrystal` and `SafeCrystalCore` stay; no script/test reference |

The 58 parts are removed with `Destroy` in the apply script; `sections_v78/removed_v77.json` keeps
their name, position, size, yaw, colour and material for rollback (`git checkout -- Place1.rbxl` also
restores them). They free 58 parts and 58 draw calls and pay for the 74 new parts and 17 signs.

### 3.8 Restyles (354 parts, 359 operations)

* Per plot (x5, 68 ops each): gate posts and caps (move + resize + colour), front rails (move + resize),
  15 fence caps, 4 pad edges (colour + transparency 0.30), HatchPadCore, 16 HatchPadRing, 8 HatchPadMark,
  BoardTop, Board child GUIs (2 SurfaceGuis x UIStroke + HeaderLine), 2 treadmill side strips, 6 speed
  lines, HelperRing RingGlow/RingInner, HelperStation BackPanel/Base.
* Shared (14 ops): HelperStand CounterTrim + CounterTrimLow -> blue; RebirthAltar DaisTrimLow/High ->
  gold; SellStall CounterTop -> gold; ManhwaStall_1/_2 BackPanel navy2, CounterBase navy3, CounterTop
  gold; SocialBoard BoardBack navy2, Plinth navy3, TopGlow gold; UpgradeBoardModel BoardGlow/Glow2 gold;
  6 x LampPost (LampHead_L/R ice, LampArm navy3).

Only colour, transparency and the gate posts/caps/front rails change position or size (see section 4).
`Board` positions, sizes and prompts do not change (its SurfaceGui stroke/header colour changes).

---

## 4. Coordinate change log

### 4.1 Parts that move or change size (15 per plot, 75 in total; positions in studs)

| Part (per plot) | Old pos | New pos | Old size | New size |
|---|---|---|---|---|
| FencePost_2 | (cx - 8.5, 18.2, 685) | (cx - 9.3, 20.85, 685) | 0.9, 3.1, 0.9 | 1.3, 8.4, 1.3 |
| FencePost_3 | (cx + 8.5, 18.2, 685) | (cx + 9.3, 20.85, 685) | 0.9, 3.1, 0.9 | 1.3, 8.4, 1.3 |
| FenceCap_2 | (cx - 8.5, 19.9, 685) | (cx - 9.3, 25.30, 685) | 1.25, 0.35, 1.25 | 1.8, 0.5, 1.8 |
| FenceCap_3 | (cx + 8.5, 19.9, 685) | (cx + 9.3, 25.30, 685) | 1.25, 0.35, 1.25 | 1.8, 0.5, 1.8 |
| FenceRail_1 | (cx - 14.25, 17.60, 685) | (cx - 14.65, 17.60, 685) | 11.5, 0.55, 0.38 | 10.7, 0.55, 0.38 |
| FenceRail_2 | (cx - 14.25, 18.95, 685) | (cx - 14.65, 18.95, 685) | 11.5, 0.55, 0.38 | 10.7, 0.55, 0.38 |
| FenceRail_3 | (cx + 14.25, 17.60, 685) | (cx + 14.65, 17.60, 685) | 11.5, 0.55, 0.38 | 10.7, 0.55, 0.38 |
| FenceRail_4 | (cx + 14.25, 18.95, 685) | (cx + 14.65, 18.95, 685) | 11.5, 0.55, 0.38 | 10.7, 0.55, 0.38 |

cx = -200, -152, -104, -56, -8 for Plots 1..5 (example Plot 1: post left from (-208.5, 18.2, 685) to
(-209.3, 20.85, 685); rail left from (-214.25, 17.6, 685) to (-214.65, 17.6, 685)).
Every moved part gets `V78Old_Position`, `V78Old_Size`, `V78Old_Color` attributes with the old value
as text, plus `V78Touched = true`.

Effect on movement:
* Gate clear width: 16.10 -> **17.30 studs** (+1.2); the 17.0-stud doormat now fits inside the gate gap.
* Post inner face: cx - 8.65 / cx + 8.65 (was cx - 8.05 / cx + 8.05): the gap gets wider, never narrower.
* Rail ends meet the new posts at cx +- 9.3 (rail outer end stays at the corner post cx +- 20).
* Gate beam bottom 25.55, post top 25.05, cap 25.05..25.55: everything above 25 studs, nothing in the walk path.
* New colliding parts were checked against 35 keep-out rectangles and 5 circles (gate passages, machine
  clusters, hatch pad r 8.2, pedestal, boards, prompt approach zones, avenue, spawn pad, altar, helper
  stand, upgrade board, torii, summon arch/pads approach, market lane): 0 hits.

### 4.2 Nothing else changed size or position

All other restyles change `Color` or `Transparency` only (stored as `V78Old_Color` /
`V78Old_Transparency`).

### 4.3 Locked anchors: not moved (92 entries in `sections_v78.json` -> `locked`)

| Anchor | Position (x, y, z) | Size | Prompt / reach (unchanged) |
|---|---|---|---|
| SpawnLocation | -188, 16.6, 416 | 8 x 1 x 8 | spawn; top 17.1 |
| HelperStand.Board | 42, 20.92, 690.9 | 7.4 x 4.2 x 0.4 | ProximityPrompt (helper tiers) |
| HelperStand.Counter | 42, 17.36, 690 | 8 x 2.4 x 2.6 | ProximityPrompt (helper tiers) |
| HelperStand.CounterTop | 42, 18.68, 690 | 8.6 x 0.25 x 3 | - |
| RebirthAltar.CrystalOrb | 72, 21.4, 700 | 1.5 x 1.5 x 1.5 | ProximityPrompt, 1,000 Speed, +25% additive (reach 12, 11 studs) |
| RebirthAltar.DaisStep1 / DaisStep2 | 72, 16.46 / 17.06, 700 | 10 x 0.6 x 10 / 7.4 x 0.6 x 7.4 | - |
| RebirthAltar.AltarSignAnchor | 72, 30.2, 703 | billboard | 3.2 studs above the new gold flames (top 27.4) |
| UpgradeBoardModel.BoardPost | -262, 19.6, 656 | 1.2 x 7 x 1.2 | ProximityPrompt (upgrade board) |
| UpgradeBoardModel.BoardStep / BoardSign | -262, 16.33, 656 / -262, 29.4, 656 | 2.6 x 0.35 x 13.4 / billboard | finial top 29.0, below the billboard anchor |
| SocialBoard.BoardScreen / BoardBack / BoardPlinth | -146, 23.6, 416 / -145.65, 22.53, 416 / -145.75, 16.46, 416 | 11 x 10 x 0.3 / 11.6 x 12.74 x 0.6 / 12 x 0.6 x 3.2 (yaw 90) | leaderboard screen faces -X |
| SummonArch.TopBeam / SummonSignAnchor | -300, 30.05, 566 / -300, 36.35, 566 | 2.8 x 1.8 x 15 / billboard | sign chip unchanged |
| SellStall.Counter | 8, 18.1, 492 | 10 x 4 x 5 | - |
| ToriiGate.PillarL / PillarR | -195.5 / -171.5, 25.15, 540 | 2.8 x 18 x 2.8 | - |
| Yard/Floor.SafeCrystal / SafeCrystalCore | unchanged | unchanged | - |
| Plot anchors (per plot) | Pad (cx, 16.35, 705) 40x40; TreadmillDeck (cx+14.2, 16.4, 674.75) 5.2x0.6x9 yaw 90 (prompt); SpeedRing RingGlow/RingInner (cx+11.85, 16.14/16.19, 680.35); HelperRing RingGlow/RingInner (cx+16.9, 16.14/16.19, 680.35); HelperStation Base (cx+16.9, 16.6, 683.4), BackPanel (cx+16.9, 18.3, 684.1); Board (cx, 23.2, 728.2) 9.5x4.2x0.8; BoardPost (cx, 20.85, 728.5); BoardPostL/R (cx +- 4.3, 19.75, 728.4); Pedestal (cx - 13, 716); PlotDoormat (cx, 16.12, 682.7) 17x0.08x5.4 | unchanged | prompts unchanged (9 prompt parts in total; the test checks all 9) |

No `ProximityPrompt` exists anywhere under `MapAdditions/SectionsV78` (the new dressing has 0 prompts).

---

## 5. Part count and triangle table

Every new part is a plain `Part` block: **12 triangles** each (2 per face x 6 faces), 0 mesh data.

| Model | Parts | Triangles | Draw calls added (parts + SurfaceGuis) |
|---|---|---|---|
| SafeZone/SpawnFrame | 6 | 72 | 8 (6 + 2 GUIs) |
| SafeZone/ZoneGateway | 6 | 72 | 7 |
| SafeZone/StoryBeacon | 7 | 84 | 7 |
| SafeZone/SocialBoardDress | 2 | 24 | 3 |
| SafeZone/GuardianGantry | 3 | 36 | 5 |
| SafeZone/PlotRowGantry | 3 | 36 | 4 |
| SafeZone/ZoneWalkRunner | 1 | 12 | 1 |
| SafeZone/PathLamps | 10 | 120 | 10 |
| SafeZone/Benches | 6 | 72 | 6 |
| SafeZone/Bins | 4 | 48 | 4 |
| PlotRow/PlotGates | 5 | 60 | 10 (5 + 5 GUIs) |
| PlotRow/PlotPaths | 5 | 60 | 5 |
| PlotRow/PlotDividers | 4 | 48 | 4 |
| Stations/ServicePortal | 3 | 36 | 4 |
| Stations/HelperBeacon | 1 | 12 | 1 |
| Stations/AltarFlames | 2 | 24 | 2 |
| Stations/SummonPads | 4 | 48 | 5 |
| Stations/TrailsStop | 1 | 12 | 2 |
| Stations/BoardFinial | 1 | 12 | 1 |
| GUIs on existing stall panels | 0 | 0 | 2 |
| **Total** | **74** | **888** | **91** |

Budget math (`docs/PERF_V67.md`: cap 3,000 parts / 3,000 draw-call proxies; baseline measured on
0.76.0 with `devtools/perfv67/measure_v67.luau`: `partsTotal = 2,919`, `drawCallProxies = 2,949`):

| Measure | Before | Removed | Added | After | Cap | Margin |
|---|---|---|---|---|---|---|
| Parts (`wsParts + runtimeParts`) | 2,919 | -58 | +74 | **2,935** | 3,000 | 65 |
| Draw-call proxies (`wsVisible + runtimeParts + SurfaceGui + BillboardGui + images + 9`) | 2,949 | -58 | +74 parts + 17 GUIs | **2,982** | 3,000 | 18 |

Measured on the patched temp copy with the real `devtools/perfv67/measure_v67.luau`:
`WORKSPACE parts=2042 (MeshPart 0, Union 0, other 1) visible=1981 SurfaceGui=63 (63 on) BillboardGui=24
(19 on) images=12 ... runtime=893 partsTotal=2935 drawCallProxies=2982`.

New asset ids: **none** (0). No `MeshPart`, `UnionOperation`, `SpecialMesh`, `SurfaceAppearance`,
`Decal`, `Texture`, `Sound`, `ImageLabel`, `ImageButton`, `Script`, `LocalScript`, `ModuleScript` or
`ProximityPrompt` exists under `MapAdditions/SectionsV78` (the test asserts this).

If budget is ever tight at merge: drop the two market signs (-2 GUIs), the two bins (-4 parts), or the
PlotRow gantry (-3 parts, -1 GUI). Do not cut gate arches or the warning gantry first.

---

## 6. Renders (`promo/sections_v78/`)

All renders are **Blender 4.5.18 Cycles proxy renders** built from the real placed coordinates
(`sections_v78/scene_v77.json` before, `sections_v78/scene_v78.json` after, 1,092 / 1,108 parts in the
rendered region), with sign text drawn from the same sign data in the real Michroma / Rajdhani fonts.
They are not in-engine Roblox screenshots.

| File | Size | Shows |
|---|---|---|
| `overview_before.png`, `overview_after.png` | 1280x720 | safe zone + avenue + plot row from the same aerial camera |
| `before_after_overview.png` | 2616x898 | the two overviews side by side with labels |
| `spawn_from_avenue_before.png`, `spawn_from_avenue_after.png` | 1024x576 | walking from the avenue to spawn: speed-gate gantry, SAFE ZONE frame, leaderboard, beacon |
| `before_after_spawn.png` | 2120x766 | the two above side by side |
| `gate_plot1..5.png` | 1024x576 | one shot per plot gate: arch, plot number, SPEED / HELPERS chips, path, machines |
| `gate_plot1_before.png` | 1024x576 | same camera before (low posts, cyan only, no number) |
| `before_after_gate_plot1.png` | 2120x766 | plot 1 gate before / after |
| `spawn_view_toward_plots.png` | 1024x576 | from spawn looking to plots: SAFE ZONE frame + GUARDIAN WARNING gantry |
| `spawn_view_toward_zones.png` | 1024x576 | from the plaza east side looking to the zones: StoryBeacon, SAFE ZONE frame, gold walkway runner, ZONE WALKWAY gateway |
| `station_rebirth_altar.png` | 1024x576 | rebirth altar: gold arch, twin flames, cyan orb, gold trim |
| `station_helper_stand.png` | 1024x576 | helper stand: blue roof, blue trim, beacon, tier orbs, board |
| `station_treadmill_deck.png` | 1024x576 | Plot 2: tall posts, PLOT 2 arch (BLUE), treadmill deck, speed ring, helper station |
| `station_helper_station.png` | 1024x576 | Plot 4: helper ring (blue glow) + helper station + gate post |
| `station_upgrade_board.png` | 1024x576 | upgrade board from the avenue: gold glow strips, gold finial, cyan frame |
| `station_trails_stop.png` | 1024x576 | trails stop beside the Torii: TRAILS + 5 tier rows |
| `station_summon_pads.png` | 1024x576 | SummonArch, 3 tier pads, SUMMON PADS board |
| `station_market_mart.png` | 1024x576 | ManhwaStall_1 from its serving side: MANHWA MART sign |
| `station_market_books.png` | 1024x576 | ManhwaStall_2 from the avenue: BOOK STALL sign |
| `station_sell_stall.png` | 1024x576 | sell stall with gold counter top and awning |
| `contact_sheet_640x360.png` | 1600x1530 | 19 labelled tiles, small phone landscape |
| `contact_sheet_844x390.png` | 1720x1640 | 19 labelled tiles, phone landscape |
| `contact_sheet_1080x1920.png` | 1080x1920 | 19 labelled tiles, phone portrait |
| `before_after_vs_look_v72.png` | 1660x1076 | promo/look_v72 HUD tiles vs new world signs, then before/after overview |

Rebuild: `./blender/blender --background --factory-startup --python sections_v78/render_sections_v78.py`
(needs the Blender install used by `refsheets/`), then `python3 sections_v78/compose_sections_v78.py`.

---

## 7. Checks run and what is NOT verified

Checks run in this chat (all on a temp copy `/tmp/Place_v78_preview.rbxl`; the repo `Place1.rbxl`
was never written):

| Check | Result |
|---|---|
| `python3 sections_v78/build_sections_v78.py` | spec written: 74 parts (888 tris), 17 GUIs, 58 removals, 354 restyle ops, 92 locked anchors untouched, 35 keep-out rects + 5 circles passed, budget 2,935 / 2,982 |
| `lune run sections_v78/apply_sections_v78.luau --place /tmp/Place_v78_preview.rbxl` (dry run) | exit 0, anchors checked, no file written |
| `... --apply` on the temp copy | exit 0, 509 changes, 23 folders, 74 parts, 17 GUIs, wrote the copy (sha256 starts `65067262e76ef07b`) |
| second `--apply` on the same copy | "already applied (0.78.0) ... No changes written", sha256 unchanged (`65067262e76ef07b`) |
| `lune run ../sections_v78/sectionsv78_tests.luau /tmp/Place_v78_preview.rbxl` (from `devtools/`) | **19 passed, 0 failed**; printed budget `wsParts=2042 partsTotal=2935 ... drawCallProxies=2982` |
| `devtools/perfv67/measure_v67.luau` pointed at the temp copy | `partsTotal=2935 drawCallProxies=2982` (same as the budget table) |
| place dump of the temp copy vs `scene_v78.json` | 2,037 parts, 0 path/pos/size/colour diffs |
| `git status --short Place1.rbxl` / sha256 | clean, `1c51aa0cb3cd4eb4` (before and after) |
| `cd devtools && ./verify.sh` before changes | `OVERALL: PASS (18/18 checks passed)`, 756 Lune tests pass |
| `cd devtools && ./verify.sh` after adding `sections_v78/`, `docs/SECTIONS_V78.md`, `promo/sections_v78/` | **`OVERALL: PASS (18/18 checks passed, 47.7s)`**; Lune 756 passed, 0 failed; Perf budget PASS; Price sweep 94/94, version=0.76.0 |
| `cd devtools && ./verify.sh` on newest main (`0e13cb5`, before merge) | **`OVERALL: PASS (18/18 checks passed, 48.6s)`**; Price sweep 94/94, version=0.79.0 |
| Dry run, apply, measure and tests on the newest main place (`0e13cb5`) | dry run exit 0 (509 changes); copy apply 509 changes, second apply no-op (sha256 starts `d6e9ed9bb7473157`); partsTotal 2,935, drawCallProxies 2,982; tests 19 passed, 0 failed. No anchor moved, no script change |

NOT verified (must be checked in engine by the publisher before a release):

* No Roblox Studio or phone run in this chat: the on-screen look of the 17 new SurfaceGuis (TextScaled,
  TextWrapped, font faces, glass colours) is NOT seen in engine. Check on a phone that the long lines
  ("GUARDIANS WAKE IN 1.5s ...", trails footer, gateway footer) stay inside their headers.
* Collision/walk feel was checked by AABB math only, not by walking: posts at spawn frame (12.4
  opening), gateway (45.2), plot gates (17.3), service portal (15.0).
* The apply script was run on a copy of the 0.76.0 place. If another chat changed the yard before
  merge, re-dump `scene_v77.json`, rebuild and dry-run first; a missing anchor stops the script.
* The market signs sit on `ManhwaStall_1/_2.BackPanel` Front faces. The stall serves from the -Z side
  (stall 1) and the +X side (stall 2); confirm in Studio that the text reads on the customer side.

### Landing check on newest main (commit `0e13cb5`, after the terrain pass)

Main moved after this pass was first checked: `0e13cb5` merged `terrain_v78/`, `docs/TERRAIN_V78.md`
and `promo/terrain_v78/`, and `a2c44af` merged the 0.79.0 movement pass before it.
`Place1.rbxl` on main now has sha256 starting `ca155edb78217c27` (was `1c51aa0cb3cd4eb4` on 0.76.0)
and `GameConfig.Version` is `0.79.0`.

Re-checked on that newest main place, with the same scripts and data (nothing changed):

* Scene dump (`dump_scene.luau Place1.rbxl /tmp/scene_newmain.json`) vs `sections_v78/scene_v77.json`:
  1,995 parts in range, 0 added, 0 removed, 0 changed. The terrain pass added Terrain data and
  textures, not BaseParts in the folders this pass touches. **No anchor moved.**
* `lune run sections_v78/apply_sections_v78.luau` (dry run, newest main place): exit 0, 509 changes
  planned (58 removals, 354 restyles, 2 GUIs on existing parts, 74 new parts, 17 GUIs, 23 folders).
* `--apply --place /tmp/Place_v78_preview2.rbxl` (copy of the newest main place): 509 changes, wrote
  the copy (sha256 starts `d6e9ed9bb7473157`). Second `--apply`: "already applied (0.78.0) ... No
  changes written", sha256 unchanged.
* `measure_v67.luau` on that copy: `partsTotal = 2,935`, `drawCallProxies = 2,982` (same as the 0.76.0
  baseline numbers, because the terrain pass added no BaseParts).
* `lune run ../sections_v78/sectionsv78_tests.luau /tmp/Place_v78_preview2.rbxl` (from `devtools/`):
  19 passed, 0 failed.

---

## 8. Copy-paste handoff for the publisher chat

### Files to copy into the repo (all under `sections_v78/`, `docs/`, `promo/`)

```
sections_v78/build_sections_v78.py      spec builder + validator (writes sections_v78.json, removed_v77.json, scene_v78.json)
sections_v78/sections_v78.json          THE DATA: 74 parts, 17 GUIs, 354 restyles, 58 removals, 92 locked anchors, budget
sections_v78/apply_sections_v78.luau    idempotent apply script (dry run default; --apply writes; fails closed)
sections_v78/sectionsv78_tests.luau     Lune test file (19 tests) -> copy to devtools/tests/
sections_v78/render_sections_v78.py     Blender proxy renderer
sections_v78/compose_sections_v78.py    Pillow boards + contact sheets
sections_v78/dump_scene.luau            read-only BasePart dump: lune run sections_v78/dump_scene.luau [place] [out json]
sections_v78/dump_place.luau            read-only text tree dump (place_dump.txt)
sections_v78/scene_v77.json             before scene (0.76.0 dump)
sections_v78/scene_v78.json             after scene (for renders)
sections_v78/removed_v77.json           rollback data for the 58 removed parts
docs/SECTIONS_V78.md                    this doc
promo/sections_v78/*.png                renders, boards, contact sheets
```

### Commands (from the repo root; `lune` is on PATH or use `~/bin/lune_bin/lune`)

```bash
# 1. Check anchors only (writes nothing). It loads Place1.rbxl, applies in memory, prints counts and exits 0.
lune run sections_v78/apply_sections_v78.luau

# 2. Write the place (marker MapAdditions.SectionsV78 = "0.78.0"; 509 changes; second run writes nothing).
lune run sections_v78/apply_sections_v78.luau --apply

# 3. Add the test to the gate.
cp sections_v78/sectionsv78_tests.luau devtools/tests/sectionsv78_tests.luau
#    In devtools/verify.mjs TEST_FILES, add this line after join("tests", "fairplayv74_tests.luau"),:
#      join("tests", "sectionsv78_tests.luau"),

# 4. Gate (add `lune run extract_scripts.luau` first only if the merge changed any script).
cd devtools && ./verify.sh
```

If the yard changed since 0.76.0: `lune run sections_v78/dump_scene.luau Place1.rbxl sections_v78/scene_v77.json`
then `python3 sections_v78/build_sections_v78.py` and step 1 again. Any missing anchor stops the run
before the file is written. Do NOT re-run `devtools/maprevamp/apply_maprevamp.luau` after step 2: it
recreates the 58 removed rings and resets the plot accents. Rollback: `git checkout -- Place1.rbxl`
(removed part data in `sections_v78/removed_v77.json`).

### Coordinates the publisher needs (all in `sections_v78/sections_v78.json`)

* Safe zone: SpawnFrame posts x -194.6 / -181.4, z 409.5 / 422.5, header (-188, 24.06, 422.5);
  ZoneGateway pylons (-207, 21.91, 380) and (-160, 21.91, 380), top beam y 28.41, header (-183.5,
  30.36, 380); StoryBeacon (-222, 416); SocialHeader (-145.65, 29.78, 416); GuardianGantry header
  (-183.5, 27.2, 441); PlotRowGantry header (-183.5, 27.2, 630); ZoneWalkRunner (-183.5, 16.20, 376.5);
  PathLamps (-205.6, 441), (-161.4, 441), (28, 662), (94, 662), (-60, 483.6); Bench1 (-232.6, 423.8),
  Bench2 (58, 719.8); Bin1 (-150.5, 427.5), Bin2 (63, 719.4).
* Plot row: arch beams (cx, 26.15, 685); paths (cx, 16.12, 675.75) 5 x 8.5; dividers (cx + 24, 16.13,
  698.75) 2.4 x 54.5; gate posts moved to (cx +- 9.3, 20.85, 685) size 1.3 x 8.4 x 1.3; caps
  (cx +- 9.3, 25.30, 685) size 1.8 x 0.5 x 1.8; front rails (cx +- 14.65, 17.60 / 18.95, 685) 10.7 long.
* Stations: ServicePortal posts (18.5, 651 / 667), header (18.5, 27.16, 659); HelperBeacon (42, 25.05,
  688.4); AltarFlames (70.5 / 73.5, 26.85, 703.3); SummonPads (-313, 16.20, 559.2 / 566.0 / 572.8);
  SummonBoard (-322, 18.80, 566); TrailsStop (-203, 19.5, 540); BoardFinial (-262, 28.7, 656);
  market signs on ManhwaStall_1/2 BackPanel.
* Removed: `BaseFx/SpawnRing_1..22`, `BaseFx/SpawnRingInner_1..18`, `Yard/Floor/SafeCrystalRing_1..18`.

### Part counts

* New: **74 plain Parts, 888 triangles** (12 each), **17 SurfaceGuis** (15 on new parts + 2 on the
  stall back panels), **0 new asset ids**, 0 scripts, 0 prompts, 0 images.
* Removed: **58** decorative ring parts.
* Totals after apply (0.76.0 baseline measured 2,919 parts / 2,949 draw-call proxies):
  **2,935 parts (margin 65 to 3,000)** and **2,982 draw-call proxies (margin 18 to 3,000)**; verified
  on the temp copy with `perfv67/measure_v67.luau`.

### Version labels

* Marker attribute `MapAdditions.SectionsV78 = "0.78.0"` (0.0.0 form); doc and files use `0.78.0`.
* No script edited, so `GameConfig.Version` stays `0.76.0` until the publisher bumps it for the release
  (update `docs/CHANGELOG.md` and the version tests in the same merge as usual).

### Tests to add (in `sections_v78/sectionsv78_tests.luau`)

Copy to `devtools/tests/sectionsv78_tests.luau` and add it to `TEST_FILES` in `devtools/verify.mjs`
(see step 3). It is failing-first: on the unpatched 0.76.0 place it fails on the marker and removals;
after `--apply` it passes. It runs from `devtools/`, reads `../sections_v78/sections_v78.json`,
`extracted/ReplicatedStorage.GameConfig.luau`, `TrailsLogic.luau` and `SummonsLogic.luau`, and checks:

1. Marker `SectionsV78 = "0.78.0"`, part/removed/gui counts (74 / 58 / 17).
2. 74 new BaseParts, all plain `Part`, no mesh/union/image/sound/script/prompt classes under `SectionsV78`.
3. Every new part matches the spec: position, size, colour, material, transparency, `CanCollide`, anchored.
4. Triangles: 74 x 12 = 888.
5. 58 removed parts absent; `SafeCrystal` and `SafeCrystalCore` kept.
6. 92 locked anchors unchanged (position + size); the 9 prompt parts still have their `ProximityPrompt`
   (helper Board + Counter, 5 treadmill decks, rebirth orb, upgrade board post); 0 prompts in new dressing.
7. Plot gates: posts 1.3 x 8.4 x 1.3 at cx +- 9.3 y 20.85; caps 1.8 x 0.5 x 1.8 y 25.30; clear width
   17.3 > old 16.1; rails 10.7; arch beams at (cx, 26.15, 685) with PLOT n / HOME PLOT / SPEED / HELPERS.
8. Plot paths (cx, 16.12, 675.75) top 16.16 flush; dividers (cx + 24, 16.13, 698.75).
9. Plot accent restyle on pad edges / hatch marks / ring, board stroke + header, accent on caps;
   HelperRing glow blue, SpeedRing glow cyan.
10. Old values stored (`V78Old_Size`, `V78Old_Position`, `V78Touched`); Board and SpawnLocation not moved.
11. Signs carry live numbers: wake `1`s and catch `3.5` match GameConfig; speed-gate chips match
    `ZoneSpeedRequirements` (0/100/200/300/400/500); gateway footer gate list; SAFE ZONE, HOME PLOTS,
    LEADERBOARD, STUDIO SERVICES texts.
12. Summon board rows contain the 3 live `SummonsLogic` names; trails stop rows contain the 5 live
    `TrailsLogic` names (uppercase, plain text).
13. Market signs: MANHWA MART / BOOK STALL + STORY STALL on the stall back panels.
14. 15 SurfaceGuis on new parts + 2 on stalls = 17; every sign has a glass Backdrop; no `$` text;
    `TextScaled` on every label; 0 images.
15. Sign faces: Front/Back/Left/Right as listed in 3.5; gantry 25 studs past spawn, leaderboard 42 studs
    east, gateway 36 studs toward the zones.
16. Clearance in place: no colliding new part in the 22 plot keep-outs + 10 station/avenue keep-outs +
    5 hatch circles (r 8.2).
17. Station dressing positions and non-colliding flags; portal opening >= 15 studs.
18. Budget on the loaded place: `partsTotal <= 3000` and `drawCallProxies <= 3000` with runtimeParts 893,
    plus the spec formulas (2,919 - 58 + 74 = 2,935; 2,949 - 58 + 74 + 17 = 2,982).
19. Restyle count: 354 ops, 349 parts carry `V78Touched`.
