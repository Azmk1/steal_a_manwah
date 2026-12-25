# Launch Kit — Steal a Manhwa Pack

Live build: 0.99.0 (Roblox v94)
Guardian Looks Stage 2: 0.99.0 (Roblox v94): 2 new guardian accessory models uploaded to group 5809182 (all Approved; ids in devtools/qcunitv81/asset_ids_v81_stage2.json) and applied with devtools/qcunitv81/apply_qcguardv81_s2.luau --apply (marker QcGuardV81S2 = "V81-QC-G-S2", rollback devtools/qcunitv81/rollback_qcguardv81_s2.json): g6 Shadow Gatekeeper 140318883327035 (2,964 accessory triangles, 18 accessories) and g4 Midnight Regent 140557440864630 (2,978, 17) swap their accessory meshes with R15 body tables byte-identical and old active ids kept as legacy R15; 5,942 total under the 3,000 cap each; guardian gameplay numbers, fallback, pack, movement, ground, terrain, audio, UI and VFX unchanged; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in QC_UNITS_V81.md
Unit Looks Stage 2: 0.98.0 (Roblox v93): 10 new unit accessory models uploaded to group 5809182 (all Approved; ids in devtools/qcunitv81/asset_ids_v81_stage2.json) and applied with devtools/qcunitv81/apply_qcunitv81_s2.luau --apply (marker QcUnitV81S2 = "V81-QC-S2", rollback devtools/qcunitv81/rollback_qcunitv81_s2.json): p4-01, p1-03, p5-03, p2-06, p4-03, p6-07, p5-04, p4-07, p3-06 and p3-04 swap their accessory meshes with R15 body tables byte-identical and old ids kept as legacy; accessory triangles 2,324..2,964 (27,748 total, under 3,000, no trim); guardian stage 2 models g6 and g4 held; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in QC_UNITS_V81.md
Effects: 0.97.0 (Roblox v92): 12 VFX V81 effects installed in `ReplicatedStorage.VfxV81` and wired with 25 anchored edits from `devtools/vfxv81/apply_vfx_wiring_v97.luau --apply` (rollback `devtools/vfxv81/rollback_vfx_wiring_v97.json`): hatch burst and ring replace the four old emitters and 70 particles; rare hatch flare and card sheen; guardian wake smoke and ring plus catch snatch; dash whip; sale coin spray, rebirth pillar and ring, treadmill train sparks; guardian gantry sign updated to 1.5s and 2.5 studs; effects one-shot, at most one invisible host part per live effect, off in Slow Mode; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; VFX module tests 35/35, wiring tests 9/9; movement numbers, guardian numbers, units, ground, audio levels and UI art unchanged; terrain stage 2, unit stage 2 uploads and guardian stage 2 uploads stay unapplied; details in [VFX_V81.md](VFX_V81.md)
Guardian Fairness: 0.96.0 (Roblox v91): Guardian QC pass V81 stage 1 only (`devtools/qcguardv81/apply_qcguardv81.luau --apply`) sets `GameConfig` and `GameServer` only with 5 anchored edits: guardian wake 1 -> 1.5 s, chase speed 14 -> 12 studs/s, catch radius 3.5 -> 2.5 studs, 20 s chase cap, 40-stud give-up distance, 16-stud safe spawn room; fairness U1 to U7 hold; movement numbers, units, ground, audio and UI unchanged; guardian stage 2 accessories not uploaded; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; VFX wiring, terrain stage 2 and unit stage 2 uploads stay unapplied; details in [QC_GUARDIANS_V81.md](QC_GUARDIANS_V81.md)
Movement Feel: 0.95.0 (Roblox v90): Movement Feel QC round 2 (V81) stages 1 and 2 (`devtools/qcmovev81/apply_qcmovev81.luau --apply`) sets `MovementMath` and `MovementClient` only with 38 edits: dash 60 studs over 0.60 s (launch 132, cruise 116 at 0.30 s, slide-out 0.20 s to 4, cooldown 1.35 s, roll 18), ground accel 52 / friction 40, air 24 / drag 4, slide 32 for 0.60 s, landing dip 1.15 with speed keep 0.82, step-up 2.4, wall run 27 for 1.15 s, wall jump 56/30/10; anti-teleport stays 42 normal / 142 in a 0.95 s dash window; guardian speed, catch distance and chase timing unchanged; no new asset ids or uploads, no instance or part added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; terrain stage 2, unit stage 2 uploads, guardian stage 1 and VFX wiring stay unapplied; details in [QC_MOVEMENT_V81.md](QC_MOVEMENT_V81.md)
Audio Mix: 0.94.0 (Roblox v89): Audio QC pass (V81) (`devtools/qcaudiov81/apply_qcaudiov81.luau --apply`) sets `AudioLogic`, `AudioController`, `GameServer` and `HatchServer` only with 11 edits: coin 2.0 s, footstep 0.24 s, whoosh 0.50 s, struggle_tick 0.40 s client and server, one gate_locked cue, Overdrive growl and pack secured cues added, and a balanced gain table for 45 sounds across 12 families; no new asset ids or uploads, no instance or part added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; gameplay numbers, terrain stage 2, unit stage 2 uploads, movement QC, guardian stage 1 and VFX wiring stay unapplied; details in [QC_AUDIO_V81.md](QC_AUDIO_V81.md)
UI Wiring: 0.93.0 (Roblox v88): UI wiring round 2 (`devtools/uiv82/apply_uiwire_v82.luau --apply`) sets `HudClient`, `PropClient` and `TreadmillClient` only; toasts, hatch result pop-up, coin pop, daily reward card, HUD top bar and chips, gate sign and speed prompt, altar sign, plot board, zone label and treadmill signs draw the 45 approved panel art images, the SETTINGS toggle uses the on/off art, and id 0 falls back to the vector look; no instance or part added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; terrain stage 2, unit stage 2 uploads, movement QC, audio QC, guardian stage 1 and VFX wiring stay unapplied; details in [UI_WIRE_V82.md](UI_WIRE_V82.md)
Ground Fix: 0.92.0 (Roblox v87): Ground and Terrain QC stage 1 applied (378 property edits on 297 parts: closed 2-stud lane seams, aligned curbs, whole-tile textures, longer paths, grounded guardian nests, seated plot pads and fence hardware, p5 wall moved off the path, fixed hub floor tiles), no parts added or removed, no proxies added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; terrain stage 2, unit stage 2 uploads, movement QC, audio QC, guardian stage 1 and VFX wiring stay unapplied; details in [QC_TERRAIN_V81.md](QC_TERRAIN_V81.md)
Unit Colours: 0.91.0 (Roblox v86): Unit Look QC stage 1 applied to the 15 worst units (60 change records, 75 part paint rows: rarity-accent recolour, body contrast, matte hair, one part swap), no new parts, no new asset ids, no uploads, R15 body untouched, 3,000 accessory triangle cap holds, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; terrain QC, movement QC, audio QC, guardian stage 1, VFX wiring and UI wire rounds stay unapplied; details in [QC_UNITS_V81.md](QC_UNITS_V81.md)
Perf Headroom: 0.90.0 (Roblox v85): PerfV81 frees 163 parts and 163 proxies (57 merges, 76 runtime-replaced fallback deletes) and QCTreesV80 stage 3 adds `ZoneNatureV80` (6 zone folders, 18 parts, 216 triangles, 24 Texture children), for a final Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000 (perfv44 2,820 / 2,831); movement QC and VFX stay unapplied; details in [PERF_HEADROOM_V81.md](PERF_HEADROOM_V81.md) and [QC_TREES_V80.md](QC_TREES_V80.md)
UI Wire: 0.89.0 (Roblox v84): V81 UI wiring applied to the place (`GuiTheme` and `HudClient` only): 9-slice frames and 24 icons draw from the 45 approved ids, 13 px text floor, 44 px close button, no instances or parts added (part budget 2,964 / 3,000); movement QC, perf headroom, VFX and tree stage 3 stay unapplied; details in [UI_WIRE_V81.md](UI_WIRE_V81.md) and [uiv81 README](../devtools/uiv81/README.md)
UI Art Upload: 0.88.0 (Roblox v83): 45 UI panel art PNGs (21 nine-slice frames, 24 icons) uploaded to group 5809182, all Approved, exact display names, ids in `devtools/uiv81/asset_ids.json` and `GuiTheme.Art.AssetIds`, no new parts or instances (part budget 2,964 / 3,000), `HudClient` still uses its vector look until 0.89.0; details in [uiv81 README](../devtools/uiv81/README.md)
Hatch, Guardian and Player Clips: 0.87.0 (Roblox v82): 14 remaining ANIM_V81 clips uploaded to group 5809182 and mapped (units hatch pop/land/celebrate, carry card, spawn variation; guardians wake/roar/heavy chase and catch; players six heavy movement clips), every old name kept as fallback, all Approved; details in [ANIM_V81.md](ANIM_V81.md) and [ANIM_PLAYER_V81.md](ANIM_PLAYER_V81.md)
New Trees: 0.86.0 (Roblox v81): the Trees and Nature QC pass replaces 251 old yard Part trees, bushes and palms (49,716 triangles, 42 Ball parts) with 32 prop folders and 236 mesh Parts (12 Manhwa Oak, Spire Poplar, Leaning Fork and Frond Palm trees, 14 bushes, 6 rocks; 6,612 triangles, 0 Ball parts; 10 reused textures, 0 uploads), yard triangles -43,104 (-86.7%), Workspace 2,071 parts, total 2,964 / 3,000, proxies 2,975 / 3,000; details in [QC_TREES_V80.md](QC_TREES_V80.md)
Heavy Idle and Walk: 0.85.0 (Roblox v80): unit idle `idle_heavy_v81` (asset 95335671051802) and walk `walk_heavy_v81` (asset 94184246698900) on all 55 units, Animator-loader tracks with stock R15 fallback; details in [ANIM_V81.md](ANIM_V81.md)
Economy Stations: 0.84.0 (Roblox v79): navy glass look on the 8 station families (17 placements), 78 new parts replace 78 old, 0 new asset ids, Workspace 2,086 parts, total 2,979 / 3,000, draw-call proxies 2,990 / 3,000; details in [STATIONS_V80.md](STATIONS_V80.md)
Zone Dressing: 0.83.0 (Roblox v78): 72 zone props in the six speed zones (36 new kerb props, 12 curb lanterns, 12 lane glyph plates, 12 wall banners), 13 reused textures, Workspace 2,086 parts, total 2,979 / 3,000, draw-call proxies 2,992 / 3,000; details in [ZONEDRESS_V80.md](ZONEDRESS_V80.md)
Model Scale: 0.82.0 (Roblox v77): helpers scaled to full R15 height 5.4572, treadmill, rebirth altar and manhwa stall x1.6, zone-art benches and static benches to 2.5 tall, bins x1.6, plate, altar sign and helper guide anchors moved to match; details in [SCALE_V80.md](SCALE_V80.md)
UI Text and Voice: 0.81.0 (Roblox v76): sentence-case UI text, Montserrat SemiBold and Medium fonts, full commas under 10,000 with compact K/M/B/T above, × multipliers, timers without "In ", touch labels Pull/Train/Sprint/Slide/Dodge with a Hold ring label and 13 px floor, +$30/s · 1 assistant helper line, pack-info Zone/Cards/Chance per card rows, assistant board prices matching GameConfig and gate 1 Open to all; details in [UI_TEXT_V80.md](UI_TEXT_V80.md)
World Merge: 0.80.0 (Roblox v74): textured zone lanes and restyled hub (17 textures), safe zone and 5-plot home row signs (58 ring parts removed, 74 new parts), blue hour hub with seven zone looks and 28 glow lights off at rest; details in [TERRAIN_V78.md](TERRAIN_V78.md), [SECTIONS_V78.md](SECTIONS_V78.md) and [ATMOS_V78.md](ATMOS_V78.md)
Movement and Dash Pass: 0.79.0 (Roblox v72): 50-stud dash over 0.50 s, real ground acceleration and friction, air momentum, momentum slide, 2-stud step-up, jump buffer, tightened wall run, landing squash, sprint lean, dash trail/dust and allowed whoosh/land sounds; details in [MOVEMENT_V79.md](MOVEMENT_V79.md)
Guardian accessories: 0.78.0 (Roblox v71): all 6 guardians use the standard R15 body with silhouette, outfit and glow as welded accessory meshes under 3,000 accessory tris each; details in [R15_ACCESSORIES_V78.md](R15_ACCESSORIES_V78.md)
R15 accessories packs 2 to 6: 0.77.0 (Roblox v69): all 55 units use the standard R15 body with hair, clothes, face and extras as welded accessory meshes; details in [R15_ACCESSORIES_V77.md](R15_ACCESSORIES_V77.md)
R15 base plus accessories: 0.76.0 (Roblox v68): p1 Newsstand Pack units use the same standard R15 body plus welded accessory meshes; details in [R15_ACCESSORIES_V76.md](R15_ACCESSORIES_V76.md)
R15 rig audit: 0.75.0 (Roblox v67): every character rig is standard R15, dormant R6 LegacyTemplate removed, fallback rigs rebuilt as R15; details in [RIGS_V75.md](RIGS_V75.md)
Fair play: 0.74.0 (Roblox v66): server anti-teleport, UpdateAsync leaderboard merge, daily clock skew guard; details in [FAIRPLAY_V74.md](FAIRPLAY_V74.md))
Zone music: 0.73.0 (Roblox v65): six seamless stereo zone loops at -18 LUFS, wired in the place; ids, lengths, seam numbers and the phone listen list in [MUSIC_V73.md](MUSIC_V73.md))
Docs refresh: 0.66.0 (Roblox v59, art and docs only)
Promo refresh: 0.72.0 (Roblox v64, art and docs only; live build stays 0.71.0)
Place id: `135232626548054`
Universe id: `10792638528`
Page: `roblox.com/games/135232626548054`

Use [LAUNCH_DAY.md](LAUNCH_DAY.md) as the one ordered list of Creator Dashboard clicks. This kit lists the picks and the rules behind them.

Related docs: [STORE_PAGE.md](STORE_PAGE.md), [LAUNCH_DAY.md](LAUNCH_DAY.md), [CHANGELOG.md](CHANGELOG.md), [WIKI.md](WIKI.md), [picks.md](../launch/picks.md).

## Icon and thumbnails

All 7 thumbnails are new 0.57.0 art made for the 0.55.0 build. The icon stayed unchanged after a small-size check against the new art. No real manhwa cover art, character likeness, logo or scanned panel is used.

- Icon: `launch/icon_512.png` (512x512 PNG). Checked at 32 to 128 px and kept unchanged. Or pick the uploaded `SAM Icon 512` (`rbxassetid://105146130403590`).
- Thumbnails, in upload order (all 1920x1080 PNG, each with a small `0.55.0` build tag in the bottom-left corner and the middle and lower-right corner kept clean for Roblox overlays):
  1. `launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png` (main: hatch moment with ripping card, burst and unit standing up)
  2. `launch/thumbs_v57/thumb_02_guardian_chase_1920x1080.png` (guardian chase with the red alarm HUD edge pulse)
  3. `launch/thumbs_v57/thumb_03_summon_distract_1920x1080.png` (GOSU summon pulling a guardian off the player)
  4. `launch/thumbs_v57/thumb_04_trail_speed_gates_1920x1080.png` (Solar Streak trail between two Speed gates)
  5. `launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png` (treadmill Speed ring at the plot front with units walking behind)
  6. `launch/thumbs_v57/thumb_06_daily_goal_cards_1920x1080.png` (DAILY panel and the goal card together)
  7. `launch/thumbs_v57/thumb_07_leaderboard_board_1920x1080.png` (top 10 base board with the LEADERBOARD panel)

Why each image is picked is in [picks.md](../launch/picks.md). The render source is `promo/thumbs_v57/make_thumbs_v57.py`.

## HUD look set (v72, current)

Current proof, drawn from the live 0.71.0 HUD with the live 0.70.0 prices and pack odds: `devtools/layout/look_v72.py` rendered the same 16-screen set at 640x360, 844x390 and 1080x1920 into `promo/look_v72/` (128 PNGs including the max-level Speed ring `ring_max_*`, 3 labelled contact sheets `contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`, `index.md`, `README.md`, `report.txt`; 0 layout faults). The HUD set is in `promo/hudv2/v72/` (`devtools/layout/render_v72.py`, 128 renders, 0 layout faults). Thumb 05 shows `NEXT $170  +31 SPEED`; the trailer v3 and clip 4 are re-encoded with live numbers. 0.72.0 is art and docs only; the live build stays 0.71.0 (Roblox v64). Sets v66, v65 and v64 stay in place as history and show pre-0.70.0 prices.

## HUD look set (v66)

Full re-check of the live 0.65.0 HUD: `devtools/layout/look_v66.py` re-rendered the same 16-screen set as the 0.64.0 proof (top bar, Speed ring billboard, treadmill prompt, SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, HATCH results popup, UNITS grid, UNITS detail page, first-run guide, both WELCOME BACK cards, SETTINGS) at 640x360, 844x390 and 1080x1920 into `promo/look_v66/`: 125 PNGs, one labelled contact sheet per phone size (`contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`), `index.md`, `README.md` and `report.txt`. The check is clean: 0 layout faults on all 16 screens at all three sizes (the 0.64.0 proof had 64 fault lines from five faults; all five are fixed in 0.65.0). 11 label-box squeezes at the 12 px floor are listed separately and are not faults. No place change and no publish in 0.66.0; the live build stays 0.65.0 (Roblox v59). See [promo/look_v66/README.md](../promo/look_v66/README.md).

## HUD look set (v65)

The four screens fixed in 0.65.0 (UNITS grid, UNITS detail, SETTINGS, daily WELCOME BACK card) were re-rendered headlessly at 640x360, 844x390 and 1080x1920 into `promo/look_v65/`: 33 PNGs, one labelled contact sheet per phone size (`contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`), `index.md`, `README.md` and `report.txt`. The check is clean: 0 layout faults on all four screens at all three sizes. Published in 0.65.0 as Roblox v59 (live build 0.65.0). See [promo/look_v65/README.md](../promo/look_v65/README.md). The 0.64.0 proof of the old 0.63.0 HUD stays in `promo/look_v64/`.

## HUD look set (v64)

The live 0.63.0 HUD was rendered headlessly at 640x360, 844x390 and 1080x1920 into `promo/look_v64/`: 16 screens per size, one labelled contact sheet per phone size (`contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`), `index.md`, `README.md` and `report.txt`. Screens: top bar, Speed ring billboard, treadmill prompt, SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, HATCH results popup, UNITS grid and detail page, first-run guide, both WELCOME BACK cards and SETTINGS. The check is not clean: `promo/look_v64/report.txt` lists 64 fault lines from five real HUD faults (UNITS grid edge at 640x360 and 844x390, 33 px UNITS buttons at 1080x1920, 42 px SETTINGS mute button at 1080x1920, UNITS detail overflow at 640x360 and 844x390, daily WELCOME BACK line under CONTINUE). No place change and no publish in 0.64.0; the live build stays 0.63.0 (Roblox v58). See [promo/look_v64/README.md](../promo/look_v64/README.md).

## Age and experience questionnaire

Answer each line as shown:

- Violence, blood or gore: **No**
- Horror or frightening content: **No**
- Real-world drugs, alcohol or tobacco: **No**
- Profanity or crude language: **No**
- Romance or suggestive themes: **No**
- Gambling, casino games or simulated betting: **No**
- Paid random items, loot boxes or paid crates: **No** (cards and packs are free; coins are earned in game and no Robux item is sold)
- Purchases or in-game currency for real money: **No** (no pass, developer product or Robux price is set)
- Ads or sponsored content: **No**
- Player-made content or free-form chat: **No** (no custom chat and no player text)
- Third-party links or off-platform redirects: **No**
- Users under 13 are allowed: **Yes**

## Visibility and monetization

- Keep the experience not Public: set visibility to Private and leave **Public OFF**. Do not make the experience Public in this stage.
- Confirm monetization is **Off**: paid items, passes, developer products, premium payouts and ads.
- Confirm no paid or private feature is on in Permissions.
- Check the page preview shows the icon, all 7 thumbnails and the text from [STORE_PAGE.md](STORE_PAGE.md).
- Run the phone playtest check-off list at the end of [LAUNCH_DAY.md](LAUNCH_DAY.md) before any later Public decision.
