# Changelog

Player notes from 0.13.0 to 0.76.0. Releases use `major.minor.patch`: the middle number goes up for anything new (features, art, place changes), the last number only for fixes, and 1.0.0 is the public launch. The Roblox published version number stays in brackets because Roblox counts on its own. Version 0.13.0 is Roblox v13, 0.27.0 is Roblox v27, 0.30.0 is Roblox v30, 0.33.0 is Roblox v33, 0.34.0 is Roblox v34, 0.35.0 is Roblox v35, 0.36.0 is Roblox v36, 0.37.0 is Roblox v37, 0.38.0 is Roblox v38, 0.39.0 is Roblox v39, 0.40.0 is Roblox v40, 0.41.0 is Roblox v41, 0.42.0 is Roblox v42, 0.43.0 is Roblox v43, 0.44.0 is Roblox v44, 0.45.0 is Roblox v45, 0.46.0 is Roblox v46, 0.47.0 is Roblox v47, 0.48.0 is Roblox v48, 0.49.0 is Roblox v49, 0.50.0 is Roblox v50, 0.51.0 is Roblox v51, 0.52.0 is Roblox v52, 0.53.0 is Roblox v53, 0.54.0 is Roblox v54, 0.55.0 is Roblox v55, 0.56.0 is a docs-only refresh and keeps Roblox v55, 0.57.0 is an art and docs refresh that keeps Roblox v55, 0.58.0 is a video and docs refresh that keeps Roblox v55, 0.59.0 is a clip pack and docs refresh that keeps Roblox v55, 0.60.0 is a final code review and docs refresh that keeps Roblox v55, 0.61.0 is the Apply Review Fixes release and is Roblox v56, 0.62.0 is the Economy Pacing Simulation release and is Roblox v57, 0.63.0 is the Cost Label Layout Check release and is Roblox v58, 0.64.0 is the Live Look Proof and Launch Packet v58 release and keeps Roblox v58, 0.65.0 is the Units Grid and Welcome Back Faults release and is Roblox v59, 0.66.0 is the Full Screen Re-Check v59 release, is art and docs only and keeps Roblox v59, 0.67.0 is the Phone Performance Recheck v59 release and is Roblox v60, 0.68.0 is the Exploit and Fair Play Audit release and is Roblox v61, 0.69.0 is the Save Soak and Rejoin Test release and is Roblox v62, 0.70.0 is the Late Game Pacing and Content Ceiling release and is Roblox v63, 0.71.0 is the Price Consistency Sweep release and is Roblox v64, 0.72.0 is the Promo Refresh release and is Roblox v64, 0.73.0 is the Zone Music Loop Pass release and is Roblox v65, 0.74.0 is the Fair Play Follow-up release and is Roblox v66, 0.75.0 is the R15 Rig Audit release and is Roblox v67, 0.76.0 is the R15 Base Plus Accessories release and is Roblox v68. Details: `docs/FAIRPLAY_V74.md` and `docs/RIGS_V75.md`. Roblox versions 14 and 16 were saved builds and were not published.

## 0.76.0 (Roblox v68)

R15 Base Plus Accessories: the p1 Newsstand Pack (p1-01..p1-09) now uses Roblox's standard R15 rig as the body (16 R15 parts, 15 canonical joints, untouched), with our hair, clothes, face and extras as separate accessory meshes welded to the correct R15 parts. Repeatable headless pipeline in `blender/build_unit_accessories.py`. `GameConfig.Version` is 0.76.0. Same ids, names, prices, income, odds, save fields, colours, silhouette, height (5.4572 studs) and plot size; other 46 units and 6 guardians untouched; old saves still load; no Robux or paid items; experience stays not public. Table, commands and numbers: `docs/R15_ACCESSORIES_V76.md`; renders: `promo/r15acc_v76/`.

- **Pipeline:** builds the 16-box standard R15 body and fits accessory-only meshes to it (`Acc_<Host>_<Kind>`), each welded to one valid R15 host and bound to that host's canonical joint, so accessories follow the R15 joint in idle/walk/run. Clothes use a base shell over each clothed R15 host with gap-free staggered sizing; old main garment boxes are skipped.
- **Proof pack:** all 9 p1 units converted; accessory triangles 2,034 to 2,858 (max 2,858/3,000 on p1-06), 214 accessories welded, body 192 triangles each. Before/after numbers in `docs/R15_ACCESSORIES_V76.md`.
- **Gate:** new `devtools/r15acc76/check_accessories_v76.mjs` check runs in `devtools/verify.sh` as `accessories-v76`; it fails on a non-standard R15 body, a renamed/missing canonical joint, an accessory not welded to a valid R15 part, or an accessory over the 3,000 budget. New `devtools/tests/r15acc_v76_negative_test.mjs` (10 checks) proves it catches each failure. The 0.75.0 `rig-audit` check still passes.
- **Rule:** `AGENTS.md` records the R15 base plus accessories rule for later stages. Apply patch: `lune run r15acc76/apply_r15acc_v76.luau` (idempotent).

## 0.75.0 (Roblox v67)

R15 Rig Audit: every character rig, NPC and animated prop in the place is now a standard Roblox R15 rig model, and the gate locks that rule. `GameConfig.Version` is 0.75.0. No price, income, Speed, odds, look or save field changed; old saves still load; no Robux or paid items; the experience stays not public. Full table and exceptions: `docs/RIGS_V75.md`.

- **Audit:** 55 units, 6 guardians, 3 Studio Assistant helpers (Intern, Editor, Producer), the player setup, and every character rig module in `ServerStorage` were checked for `Humanoid.RigType = R15`, the 16 standard R15 body parts, the 15 canonical `Motor6D` joints in the standard R15 hierarchy, official R15 clips, and no R6 or renamed joints.
- **Fixed:** removed the dormant `ServerStorage.LegacyTemplate` folder (67,426 instances, 31 R6 Humanoid rigs, 20 old R15 Humanoids; no active script used it). `HatchServer.buildFallbackRig` was rebuilt from an R6 six-part stand-in to a standard R15 rig (16 R15 parts, 15 canonical joints, RigType R15, Animator, welded `Acc_Hair`, same colours). `HudClient` `UnitFallback` preview was rebuilt with the 16 standard R15 part names and sizes, same colours.
- **Gate:** new `devtools/rigv75/check_rigs_v75.mjs` check runs inside `devtools/verify.sh` as `rig-audit`; it reads `Place1.rbxl` (Lune scan) and the extracted place modules, needs no Roblox Studio. New `devtools/tests/rig_v75_negative_test.mjs` (8 checks) proves the check catches a renamed joint, an R6 saved rig, a missing R15 part, a module set to R6, an R6 part builder in a script, a player R6 override and dormant LegacyTemplate R6 rigs.
- **Rule:** `AGENTS.md` now records the R15 rig rule so later stages cannot regress it. Apply patch: `lune run rigv75/apply_rigfix_v75.luau` (idempotent).

## 0.74.0 (Roblox v66)

Fair Play Follow-up: closes the three items left open by the 0.68.0 audit in the place and publishes Roblox v66. `GameConfig.Version` is 0.74.0. No price, income, Speed, odds, look or save field changed; old saves still load; no Robux or paid items; the experience stays not public. Details and measured numbers: `docs/FAIRPLAY_V74.md`.

- **Server-side anti-teleport:** the server tracks each character's own last trusted position in the shared Heartbeat (`GameServer`, pure rules in `MovementMath.newTeleportTrack` / `checkTeleport`). A step faster than the legal slide speed plus an 8 stud/s margin (42 studs/s cap, 1.5 s lag credit, 6 stud slack, 80 stud vertical slack) is snapped back to the trusted position and velocity is zeroed. Normal walking, sprint, slide, dodge, jumps and falls never snap; a phone with a 1.2 s lag burst is accepted. Treadmill, trails and the 3.5 stud guardian catch distance are untouched.
- **Leaderboard writes:** the ordered leaderboard store now uses `UpdateAsync` with `SocialLogic.mergeStoreValue` (keep the higher score) instead of `SetAsync`, so two servers writing at once cannot overwrite a higher rank with a lower value. Retries and backoff stay.
- **Daily reset clock skew:** `DailyLogic.ensureDay` keeps the saved day index monotonic (a server clock behind UTC midnight cannot reset the claimed day) and starts a new day 10 s after UTC midnight (`ClockSkewSeconds`), so servers with slightly different clocks agree on the day. A saved day far in the future is reset instead of locking the player.
- Tests: new `devtools/tests/fairplayv74_tests.luau` (11 tests, 10 failing-first on 0.73.0, all 11 pass after), plus version pins updated. `devtools/verify.sh` `OVERALL: PASS`.

## 0.73.0 (Roblox v65)

Zone Music Loop Pass: six new zone music loops, one per zone, matched to each zone's accent colour and mood, wired in the place and published as Roblox v65. `GameConfig.Version` is 0.73.0. No price, income, Speed value, look, save field or other sound changed; no vocals, no Robux or paid items, and the experience stays not public. Details and measured numbers: `docs/MUSIC_V73.md`.

- Six new loops, 60-90 s each, seamless, 44.1 kHz stereo OGG Vorbis, all mastered to -18.0 LUFS and under -1.5 dBFS peak: `zone_p1_music` (The Sound of Your Heart, `#FF8A2B`, warm and bouncy, 67.200 s), `zone_p2_music` (Lookism, `#00D4FF`, cool and sleek, 62.222 s), `zone_p3_music` (Wind Breaker, `#C8F53A`, fast and bright, 65.143 s), `zone_p4_music` (Noblesse, `#5B33D6`, regal and dark, 74.667 s), `zone_p5_music` (Tower of God, `#14C7B0`, deep and mysterious, 77.143 s) and `zone_p6_music` (Solo Leveling, `#F0384B`, hard and tense, 66.462 s). Uploaded to creator group 5809182 with `audio/upload_music_v73.py` (same Open Cloud Assets API path as the other sounds; all six Approved); ids in `audio/asset_ids_v73.json`, `audio/asset_ids.json` (`musicV73Loops`) and `audio/audio_allow_list_v73.json`.
- Source and rebuild: `audio/gen_music_v73.py` (numpy synth score + ffmpeg libvorbis encode, measure and master), outputs in `audio/v73/`, numbers in `audio/v73/build_report_v73.json`. Rebuild command: `cd audio && PYTHONPATH=/tmp/pylib72 python3 gen_music_v73.py`.
- Place wiring through `devtools/musicv73/apply_musicv73.luau --apply` (staged in `devtools/musicv73/`): one Sound per zone under SoundService (`SamMusic_zone_pN_music`, Looped, Music group) that `AudioController` reuses, 1.5 s crossfade on a zone change, only the current zone track playing (the old track is paused at volume 0 and any leftover playing track is paused), music pauses when the game window is not focused and resumes on return, mute and the Music volume slider control music through the Music SoundGroup, SLOW MODE plays the base loop instead of the zone track, and a failed v73 loop falls back to the old `zone_pN_loop` then `zone_loop`. No new remote or saved field.
- Tests: new `devtools/tests/musicv73_tests.luau` (11 tests, listed in `devtools/verify.mjs`): all six ids present, one Sound per zone, single-track invariant across every zone change and rapid mid-fade switches, crossfade stops the old track, mute and volume 0 silence music, SLOW MODE, and real file checks on every uploaded OGG (format, 60-90 s, -18 LUFS, peak under -1.5 dBFS, loop seam) with a click/gap detector fixture. Failing-first: 9 of 11 failed on the pre-change code, all 11 pass after.
- Docs: new `docs/MUSIC_V73.md` (six tracks with ids, lengths, loudness, seam numbers, rebuild command and the phone listen list); `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` moved to 0.73.0 (Roblox v65).
- Place and publish: `Place1.rbxl` updated with the patch script (second run reports no changes); full `devtools/verify.sh` `OVERALL: PASS`; live publish as Roblox v65.

## 0.72.0 (Roblox v64)

Promo Refresh: re-rendered every promo image and video that showed pre-0.70.0 numbers with the existing renderers and the live 0.71.0 config, so the files for the game page and launch posts show what the game charges. Art and docs only: `Place1.rbxl` is unchanged, no code changed, and the live build stays 0.71.0 (Roblox v64). No price, odds or look change, no Robux or paid items.

- New look set `promo/look_v72/`: the full 16-screen set at 640x360, 844x390 and 1080x1920 (128 PNGs including the max-level Speed ring `ring_max_*` with `TREADMILL MAX LEVEL` / `LEVEL 35`, 3 labelled contact sheets, `index.md`, `README.md`, `report.txt`; 0 layout faults). Rendered by `devtools/layout/dump_v63.luau` + new `devtools/layout/look_v72.py` from the live 0.71.0 modules: TRAILS at 2,500 / 30,000 / 100,000 / 220,000 / 380,000, SUMMON at 5,000 / 60,000 / 260,000, PACK INFO with the 0.70.0 odds, Speed ring `NEXT $170  +31 SPEED` and the `LEVEL 35` max hint. Replaces `promo/look_v64/`, `v65` and `v66` as the current proof; those folders stay in place and now say they are history.
- New HUD set `promo/hudv2/v72/`: the 128-render HUD set of the live 0.71.0 HUD (same renderer as `v63`, new `devtools/layout/render_v72.py`, live numbers, 0 layout faults). `promo/hudv2/`, `v54/`, `v55/` and `v63/` stay in place as history; the old root `helpers_*`/`upgrade_board_*` tiles come from the retired pre-0.54 HUD renderer and are not redrawn.
- Thumbnail 05: `launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png` re-rendered with `NEXT $170  +31 SPEED` (same 1920x1080 layout, fonts and composition, 290,469 bytes). The other six thumbnails show no price and stay byte-identical.
- Trailer v3 `promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4` re-encoded from the same 900 frames with the live `NEXT $170  +31 SPEED` treadmill shot (30.000 s, 1920x1080, 30 fps, H.264 High + AAC LC 48 kHz stereo, CRF 21, poster re-rendered at 29.0 s). Same audio bed rebuilt with `make_music_058.py`; peak and loudness targets kept.
- Clip 4 `promo/clips_v59/out/v59_04_trails_treadmill_1080x1920.mp4` re-encoded from fresh clean plates with the live caption `Next level: $170 for +31 Speed.` (15.000 s, 1080x1920, 30 fps, CRF 20, same audio slice and peak target, 4,808,134 bytes).
- Price sweep: `devtools/pricesweep71/check_prices.mjs` now scans `promo/look_v72/{README.md,index.md,report.txt}` and `promo/hudv2/v72/report.txt`, and checks that the new look set, HUD set, thumb 05, trailer, poster and clip 4 exist and stay clean.
- Guard: `devtools/tests/price_sweep_negative_test.mjs` covers the new outputs too (a drifted price in `promo/look_v72/README.md` or a missing new output must fail).
- Docs: new `devtools/layout/look_v72.py`, `devtools/layout/render_v72.py`; `promo/look_v64/`, `v65/`, `v66/` READMEs marked superseded; `promo/trailer/README.md` and `promo/clips_v59/README.md` updated; `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` moved to 0.72.0 while the live build stays 0.71.0 (Roblox v64).
- Checks: full `devtools/verify.sh` `OVERALL: PASS` with `price-sweep` passing on the new files; no `publish.mjs` run (place unchanged).

## 0.71.0 (Roblox v64)

Price Consistency Sweep: one checker now reads the live numbers out of `Place1.rbxl` and checks every price, payback, treadmill level and pack odds line a player can see in the place scripts and label outputs, the docs, promo text, refsheets and manifests. 23 mismatched spots in 14 files were found and fixed. Published as Roblox v64. `GameConfig.Version` is 0.71.0. No price, odds, curve or look change, no Robux or paid items.

- Source of truth: `devtools/pricesweep71/live_numbers.luau` (Lune) deserializes `Place1.rbxl`, loads the real `GameConfig`, `TrailsLogic`, `SummonsLogic`, `PackRoller`, `GameLogic`, `HatchMath` and `CardData` from the place and runs the real label functions: trail and summon BUY labels, helper BUY labels, Producer panel row, treadmill ring (`NEXT $170  +31 SPEED`, `LEVEL 35` hint), plot board rows, PACK INFO odds for packs 1-6 and the upgrades panel. `devtools/pricesweep71/check_prices.mjs` reads that dump plus the refsheet and propkit manifests and greps every player-facing place in `docs/` (CHANGELOG excluded), 17 promo text files, 4 refsheets, `asset_ids.json`, `promo/asset_ids.json`, `propkit/specs/helper_producer.json` and `propkit/ServerStorage/PropManifest.lua`: **86 checks, 86 passed, 0 failed**.
- Place first: every label, prompt, help string and the PACK INFO odds screen already read the live config, so no shown string needed a change. Stale comments in the place scripts were fixed through `devtools/pricesweep71/apply_pricesweep71.luau --apply` (staged in `devtools/pricesweep71/`): `TrailsLogic` header prices and `380000 -> "380,000"` example, `SummonsLogic` header prices and `260000 -> "260,000"` example, `GameConfig` helper payback note (`1,000 s / 1,500 s / 9,333 s`, upgrade `1,556 s / 13,250 s`, `Producer 280,000 (upgrade 265,000)`), and `GameConfig.Version = "0.71.0"`. `Place1.rbxl` re-extracted.
- Docs and promo text fixed: `docs/LAUNCH_PLAN.md` rows 0.51.0 (Producer 280,000), 0.52.0 (trails 2,500 / 30,000 / 100,000 / 220,000 / 380,000), 0.53.0 (summons 5,000 / 60,000 / 260,000); `docs/PHONE_LAYOUT.md` `SELL $2,500` -> `SELL $150` (2 lines) and `BuyHelper_* BUY $50,000` -> `BUY $265,000`; `promo/clips_v59/make_clips_v59.py` and `promo/clips_v59/README.md` treadmill caption/ring `$3,600` -> `$170`; `promo/thumbs_v57/make_thumbs_v57.py` and `promo/trailer/make_trailer_058.py` `NEXT $3,600  +31 SPEED` -> `NEXT $170  +31 SPEED`; `refsheets/out/plot_machines_v51.md` (level 35, Producer 280,000 / upgrade 265,000, paybacks 9,333 s / 13,250 s, Intern->Producer 279,000); `refsheets/out/trails_v52.md` (30,000 / 100,000 / 220,000 / 380,000 in quote, table and checklist); `refsheets/out/summons_v53.md` (60,000 / 260,000 in quote, table, do-not line and checklist); `refsheets/out/rc2_v54.md` numbers line; `propkit/specs/helper_producer.json` `"price": 280000` and design text.
- Still shows old numbers (left for **0.72.0 Promo Refresh**; no cheap re-render path): `promo/clips_v59/out/v59_04_trails_treadmill_1080x1920.mp4`, `promo/trailer/out/manhwa_pack_trailer_1080p.mp4` and `_v3_1080p.mp4`, `launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png`, `promo/hudv2/` (and `v54/`, `v55/`, `v63/`), and `promo/look_v64/`, `v65/`, `v66/` (ring, treadmill prompt, helpers, trail/summon panels and contact sheets). The scripts that draw them now carry the live text.
- Guard: new `devtools/tests/price_sweep_negative_test.mjs` (12 checks: clean copy passes; a hard-coded place label, drifted place price, doc line, promo caption, refsheet, `asset_ids` or propkit spec must fail) wired with the checker as the `price-sweep` check in `devtools/verify.mjs` / `devtools/verify.sh`.
- Docs: new `docs/PRICE_SWEEP_V71.md` (table of all 23 mismatches with exact strings, what was already live, images left, how to run); `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` version lines to 0.71.0 (Roblox v64); version pins in `devtools/tuning/GameConfig.luau`, `devtools/v55/ReplicatedStorage.GameConfig.luau` and the tests moved to 0.71.0 (Roblox v64).
- Place and publish: `Place1.rbxl` updated through `devtools/pricesweep71/apply_pricesweep71.luau --apply`; full `devtools/verify.sh` `OVERALL: PASS` with `perf-budget`, `save-soak`, `pacing-gate` and `price-sweep` passing; live publish as Roblox v64.

## 0.70.0 (Roblox v63)

Late Game Pacing and Content Ceiling: extended `devtools/pacing_sim.mjs` from the first rebirth to the whole game and moved the ceiling so owning everything takes about 10 active hours instead of more than 48. Published as Roblox v63. `GameConfig.Version` is 0.70.0. No look change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public. No save field changed meaning, so no migration was needed.

- Sim: `devtools/pacing_sim.mjs` reads every economy number and map position from the place through `devtools/pacing_v70/numbers.luau` (extracted modules + `Place1.rbxl`); runs 40 seeds from a fresh save through all six zones, gates, trails, summons, helpers, treadmill and the 55-unit collection, with a 4-active-hour first day and a 48-active-hour cap; reports active and patient times, leftover coins at 4 hours and at the end, and flags early pacing or stalls over 15 minutes.
- Before (0.69.0 numbers, 40 seeds): first unit 1:07, Speed 100 7:38, first rebirth 31:16, shop fully bought by 1:39:18, 50 units 9:54:13, 55th unit and "own everything" not reached inside 48 active hours for more than half of the runs (Zone 1 Mythic 0.05%, Zone 2 Mythic 0.2%), 127.8M coins left unspent at the cap.
- After (0.70.0, 40 seeds): first unit 1:07, Speed 100 7:23, first rebirth 30:43 (not slower), shop bought by 2:17:57, 50 units 7:49:47, 55th unit and own everything 10:09:25 active (40:24 wall) for an active player and 13:46:34 (55:01 wall) for a patient player; 34.4M / 47.5M coins left for ranks, stand-pack cards, upgrades and more rebirths; no stalls over 15 minutes, no flags.
- Numbers changed in `Place1.rbxl` (staged in `devtools/pacingv70/`, patched with `apply_pacingv70.luau`): treadmill `MaxLevel` 25 -> 35 (same cost and Speed curves, so L1..L25 are identical; +470,450 coins and +12,635 Speed for L26..L35); trail prices 2,500 / 8,000 / 20,000 / 60,000 / 150,000 -> 2,500 / 30,000 / 100,000 / 220,000 / 380,000; summon prices 5,000 / 25,000 / 100,000 -> 5,000 / 60,000 / 260,000; Producer 60,000 -> 280,000 (upgrade 45,000 -> 265,000; `PropManifest` kept in step); buried odds p1 69.5/25/5/0.45/0.05 -> 66.5/25/6/1.5/1.0, p2 49/35/13/2.8/0.2 -> 45/34/14/5.0/2.0, p3 29/38/24/8/1 -> 30/38/22/8.5/1.5, p4 14/32/35/16/3 -> 18/32/33/14/3, p5 4/21/40/27/8 -> 14/21/38/20/7; p6 unchanged.
- Tests: new `devtools/tests/pacingv70_tests.luau` (pins the 0.70.0 numbers, the live-number sim and `docs/PACING_V70.md`), new `devtools/tests/pacing_v70_test.mjs` (runs the sim and guards early pacing, stalls and the ceiling band) wired as the `pacing-gate` check in `devtools/verify.mjs`; updated pins in `trailsv52`, `summonsv53`, `tuning`, `plotmachinesv51`, `propinsert`, `run`, `launchv47`, `rc_fixes`, `savedata` and `balance/BalanceConfig.lua`; version pins moved to 0.70.0 (Roblox v63).
- Docs: new `docs/PACING_V70.md`; `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md`, `docs/STORE_PAGE.md`, `docs/PHONE_LAYOUT.md` updated.
- Place and publish: `Place1.rbxl` updated through `devtools/pacingv70/apply_pacingv70.luau --apply`; full `devtools/verify.sh` `OVERALL: PASS` with `perf-budget`, `save-soak` and `pacing-gate` passing; live publish as Roblox v63.

## 0.69.0 (Roblox v62)

Save Soak and Rejoin Test: built `devtools/soakv69/soak_v69.luau`, a seeded save soak that runs the game's real save and load code (`SaveLogic`, `GameLogic`, `DailyLogic`, `TrailsLogic`, `SummonsLogic`, `PackRoller`, `HatchMath`, `CardData`, `GameConfig`) over 400 simulated sessions with random legal actions, early leaves, crashes, blocked loads and midnight rollovers, and logs every save and load. Published as Roblox v62. `GameConfig.Version` is 0.69.0. No price, income, Speed, hatch or training timing changed, no HUD look change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public. No save field changed meaning, so no migration was needed.

- Soak (`devtools/soakv69/soak_v69.luau`, `docs/SAVE_SOAK_V69.md`): 400 sessions with seed 690069 over a legal mid-game profile; 17 action types (income, secure pack, open pack, pull card, place hatch, train, sell unit, hide unit, buy upgrade, upgrade treadmill, hire helper, trail buy/equip, summon, claim daily, rebirth, settings, midnight rollover), 6% early leave, 7% crash (stale lock), 15% fast rejoin inside the lock window, 60 s autosave chance. Result: `SAVE SOAK: PASS sessions=400 loads=396 loadsBlocked=4 saves=758 crashes=33 checks=1192994 seed=690069 inject=none`, about 47 s; a 1,195-line log records every load, save and crash.
- Asserted on every save and load: all 23 saved fields present with valid types and ranges, no field lost or type changed, no coin or unit duplication, no negative coins or Speed, 200 carried and 200 unit caps held, unique unit uids, treadmill and helper levels never drop, rebirth count only rises, summon cooldown ends at most 60 s ahead and free after 60 s, and the daily claim stays once per day across a simulated UTC midnight rollover.
- Fault found and fixed (`GameLogic.sanitizeData`): it was a stale second save builder that dropped `daily`, `guided` and `carriedCard` and skipped the 200 carried-pack cap. It now delegates to `SaveLogic.sanitize` (staged in `devtools/savev69/ReplicatedStorage.GameLogic.luau`, applied to `Place1.rbxl` with `devtools/savev69/apply_savev69.luau --apply`). Failing-first test in `devtools/tests/savev69_tests.luau`: 3 passed / 1 failed before the fix, 4 passed / 0 failed after.
- Schema guard (`devtools/tests/savev69_tests.luau`, 4 tests): fails if a saved field is read by `GameServer`, `HatchServer`, `TreadmillServer`, `GameLogic` or `SaveLogic` without also being written by the save builder (`SaveLogic.defaults` + `sanitizeImpl`), pins the `sessionLock` envelope writes and the soak mirror strings, and loads an old 0.61.0-shape save without loss and round-trips it unchanged.
- Fault-injection test (`devtools/tests/save_soak_negative_test.mjs`, 12 checks): each of 11 modelled save faults (lost field, type change, dropped units, duplicated coins, negative Speed, 201 carried packs, treadmill drop, helper drop, rebirth drop, summon lock, daily reset) must fail the soak, and the clean control must pass.
- Gate: new named check `save-soak` in `devtools/verify.mjs` / `devtools/verify.sh` (40-session soak with seed 690069 plus the fault-injection test, about 3 s), with `perf-budget` still passing.
- Docs: new `docs/SAVE_SOAK_V69.md`; `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` and `docs/PHONE_LAYOUT.md` updated; version and Roblox pins in `devtools/tuning/GameConfig.luau`, `devtools/v55/ReplicatedStorage.GameConfig.luau` and the tests moved to 0.69.0 (Roblox v62).

## 0.68.0 (Roblox v61)

Exploit and Fair Play Audit: audited every client-callable remote, prompt, attribute and saved field in the live 0.67.0 build into `docs/FAIRPLAY_V68.md`, then closed the five server-authority holes that were left and added failing-first tests for each. Published as Roblox v61. `GameConfig.Version` is 0.68.0. No price, income, Speed, hatch or training timing changed, no HUD look change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Audit (`docs/FAIRPLAY_V68.md`): all 21 remotes (who sets the result now, does the server trust the client, worst a cheater can do), prompt and click paths, server-only flows (income tick, hatch timer, server rolls, 200 carried and 200 unit caps, leaderboard submission, save load on join), player attributes and all 23 saved fields, plus a hole / risk / fix / test table and a plain not-closed list. Already server-authoritative in 0.67.0 and kept as regression guards: prices and balances, daily claim progress, unit sell ownership and last-copy rule, trail equip ownership, summon ownership, carried and unit caps, server pack/hatch rolls, leaderboard income, save sanitize.
- H1 Summon cooldown (`SummonsLogic`, `GameServer`): the 60 s cooldown was memory-only and lost on leave, so call -> rejoin/hop -> call again skipped it. Future cooldown ends are now saved inside the existing `summons` field (clamped to 60 s, active 20 s window never saved), the save snapshot carries them in `saveData`, leave save and shutdown save, and join restores them with `runtimeFromSaved`. Two 0.53.0 summons tests that pinned the old "cooldown cleared on leave" rule were updated to the new rule.
- H2 Rebirth altar (`GameLogic.withinReach`, `GameServer.doRebirth`): `Rebirth` had no location check. The server now requires the character root within 12 studs of `MapAdditions.RebirthAltar.CrystalOrb`; Speed gate unchanged.
- H3 Treadmill upgrade (`TreadmillServer`): `UpgradeTreadmill` and `TreadmillUpgradePrompt` had no location check and the prompt had no NetGuard token. `upgradeTreadmill(player, fromRing)` now requires the owner at their own plot treadmill deck within 14 studs (the server's own SpeedRing step-in passes `fromRing = true`), and the prompt handler spends `NetGuard.check(player, "UpgradeTreadmill")`.
- H4 Helper hire (`GameServer.buyHelper`): `BuyHelper` had no location check. The owner must be within 14 studs of their own plot `HelperRing` glow; price and tier rules unchanged.
- H5 Pack-take prompt (`GameServer`): the pedestal `ProximityPrompt` path now spends the same `TakePack` NetGuard token as the remote.
- Tests: new `devtools/tests/fairplayv68_tests.luau` (15 tests: 6 failing-first on the 0.67.0 source, 9 regression guards). Pre-apply 9 passed / 6 failed; post-apply 15 passed / 0 failed.
- Docs: new `docs/FAIRPLAY_V68.md`; `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` and `docs/PHONE_LAYOUT.md` updated; version and Roblox pins in `devtools/tuning/GameConfig.luau`, `devtools/v55/ReplicatedStorage.GameConfig.luau` and the tests moved to 0.68.0 (Roblox v61).
- Checks: full `devtools/verify.sh` `OVERALL: PASS` with the `perf-budget` check passing.

## 0.67.0 (Roblox v60)

Phone Performance Recheck v59: measured the live 0.65.0 build headlessly from the real `Place1.rbxl`, wrote the numbers next to the 0.44.0 numbers in `docs/PERF_V67.md`, added a perf budget gate with an over-budget negative test, and cut the two server hot spots the measurement found. Published as Roblox v60. `GameConfig.Version` is 0.67.0. No gameplay numbers, prices, income, Speed, hatch or training timing changed, no HUD look change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public. SLOW MODE behaviour is unchanged.

- Measurement (`devtools/perfv67/measure_v67.luau`): place 70,913 instances, 18,209 BaseParts, 1,039 scripts, 4,774,668 bytes; Workspace 2,026 parts (0 MeshParts, 0 Unions; terrain separate), 1,965 visible, 861 shadow casters, 13 lights, 0 saved emitters, 46 SurfaceGui, 24 BillboardGui, 12 image labels; 341 unique asset ids (place 252 + scripts 89); runtime 893 parts -> 2,919 parts, 2,949 draw-call proxies; densest 32-stud cell 46 parts in the Newsstand Alley corridor; 6 live ViewportFrames max (81,888 extra triangles, 0 in SLOW MODE); 2 emitters at rest, 12 peak.
- Cut 1 `ServerScriptService.TreadmillServer`: the training loop is a 20 Hz timer instead of a 60 Hz Heartbeat, static training attributes are set once on start and cleared once on stop, and only `TrainProgress` + `TreadmillProgress` sync at 10 Hz (`TrainRate` refreshes only on a Speed gain). Training attribute writes 360/s -> 20/s per training player; per-player bytes at 8 players all training 69,164 -> 3,884 B/s; server outbound 553,312 -> 31,072 B/s. Speed ring, deck check, 3 s train time and the Speed delta push are unchanged.
- Cut 2 `ServerScriptService.GameServer`: the helper bob and turn run on a 20 Hz timer instead of a Heartbeat; the bob still uses `os.clock()` time, the real R15 helper keeps its idle clip, and the Helper ring check keeps its 10 Hz gate. Unconditional per-frame hooks 7 -> 5 (Heartbeat 9 -> 7).
- Gate: `devtools/perfv67/check_budget.mjs` + `perfv67/budget.json` caps parts 3,000, draw-call proxies 3,000, per-frame loops 5, per-player bytes 128 B/s idle and 4,096 B/s at 8 players all training, ViewportFrames 6, emitters 12, training attribute writes 30/s; wired into `devtools/verify.sh` / `verify.mjs` as the named check `perf-budget`; `devtools/tests/perf_budget_negative_test.mjs` proves an over-budget fixture fails (4 tests).
- Tests: `devtools/tests/perfv67_tests.luau` (6 tests, failing-first on the 0.65.0 sources); `perf_tests` hook pins 9/3/12 -> 7/3/10; `PerfLogic.Budget.perFrameScripts` 7 -> 5; version pins in the staged `GameConfig` copies and the launch/version tests move to 0.67.0 (Roblox v60).
- Docs: new `docs/PERF_V67.md` (0.44.0 vs 0.65.0 vs 0.67.0 tables, per-zone density, hooks, ViewportFrames, emitters, traffic at 1 and 8 players, cuts); `docs/WIKI.md`, `docs/LAUNCH_PLAN.md`, `docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md` and `docs/PHONE_LAYOUT.md` updated.
- Checks: full `devtools/verify.sh` `OVERALL: PASS`.

## 0.66.0 (Roblox v59)

Full Screen Re-Check v59: re-rendered every screen of the live 0.65.0 HUD at 640x360, 844x390 and 1080x1920 and compared the fault check against the 0.64.0 proof. Art and docs only: `Place1.rbxl` is unchanged (`sha256 599fb70796971daf4fa6e89062aa3b2eb1719ebf2811f91b78abc41e443401d1`), `GameConfig.Version` stays 0.65.0 and the live build stays Roblox v59. No publish, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Render set: new `devtools/layout/look_v66.py` on the same renderer path (`devtools/layout/dump_v63.luau` + `render_v63.py` + `look_v64_screens.py`, now on the 0.65.0 geometry) draws the same 16-screen set as the 0.64.0 proof: top bar, Speed ring billboard, treadmill prompt, SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, HATCH results popup, UNITS grid, UNITS detail page, first-run guide (4 steps), daily WELCOME BACK card, returning-player WELCOME BACK card and SETTINGS. 125 PNGs, 3 labelled contact sheets (`contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`), `index.md`, `README.md` and `report.txt` are in `promo/look_v66/`. `promo/look_v64/` and `promo/look_v65/` are unchanged.
- Result: clean. `promo/look_v66/report.txt` has 0 layout faults on all 16 screens at all three sizes (the 0.64.0 proof had 64 fault lines from five faults on the live 0.63.0 HUD). The report lists a per-screen, per-size comparison: UNITS grid 16/14/7 -> 0/0/0 (640x360/844x390/1080x1920), UNITS detail 11/11/2 -> 0/0/0, SETTINGS 1 at 1080x1920 -> 0, daily WELCOME BACK 1/1/0 -> 0/0/0, total 64 -> 0. The other 11 screens were 0 in 0.64.0 and stay 0.
- Squeezes: 11 label-box squeezes at the 12 px floor are listed separately in `report.txt` and are not faults (top-bar helper income line at all three sizes, two `COMMON` filter chips in UNITS at all three sizes, compact `BACK` labels at 640x360 and 844x390); the 0.64.0 report had 14.
- Checks: full `devtools/verify.sh` `OVERALL: PASS`; no publish (the live build stays Roblox v59).
- Version pins: `docs/WIKI.md` keeps `0.65.0 (Roblox v59)` and notes the 0.66.0 docs refresh; `docs/LAUNCH_PLAN.md` adds the 0.66.0 row; `docs/LAUNCH_DAY.md` shows `Docs refresh: 0.66.0 (Roblox v59, art and docs only)` and links `promo/look_v66/README.md`; `docs/LAUNCH_KIT.md` adds the `HUD look set (v66)` section; `docs/PHONE_LAYOUT.md` adds the v66 re-check section.

## 0.65.0 (Roblox v59)

Units Grid and Welcome Back Faults: fixed the five real HUD layout faults that the 0.64.0 look proof found in `promo/look_v64/report.txt`, changed nothing else, and published as Roblox v59. `GameConfig.Version` is 0.65.0. Layout only: no game numbers, prices, income, Speed or hatch timing changed, no GUI style change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- UNITS grid (640x360 and 844x390): `renderUnitsPanel` now sizes cells and picks the column count from the live raw view width (`unitsView.AbsoluteSize.X`) instead of the design-width panel and `virtualW` (`GuiTheme.unitsColumns(rawW)`, `GuiTheme.unitCellWidth(rawW, cols)`), the same way the 0.63.0 results grid was fixed. Two columns at 640x360, 844x390 and 1080x1920; tiles and labels stay inside the panel.
- UNITS tile HIDE/SELL and UNITS detail BACK/HIDE buttons: all three `btnH` values now use `panelTouch(30)` (raw 44 px floor) instead of `GuiLayout.touchTargetSize(30, hudScale)`; fixes the 33 px buttons at 1080x1920.
- SETTINGS MuteToggle: uses `panelTouch(42)` (raw 44 px) instead of `touchTargetSize(42, hudScale)`; fixes the 132x42 button at 1080x1920.
- UNITS detail page: `updateSelectedPreview` now reads `detailH` and `cardW` from the live raw card (`unitsDetailCard.AbsoluteSize`). At 640x360 the raw card is 74 px tall, so a compact one-row strip lays out the viewer, name, stars/income and buttons inside the card and hides the info and hint lines (they cannot fit at the 12 px floor); at 844x390 the same strip is 104 px tall; at 1080x1920 the stacked layout stays.
- Daily WELCOME BACK card: `comebackCardH = math.max(178, 74 + 42 + 8 + comebackBtnH + 12)` grows the card so the line box sits 8 design px above the CONTINUE button at every scale (210 design px at 640x360, 206 at 844x390, 180 at 1080x1920).
- Patch tool: new `devtools/unitsv65/` (`apply_unitsv65.luau`, patched `HudClient` and `GameConfig`, dry run by default) applied to `Place1.rbxl`; `devtools/extracted/` matches the place.
- Tests: new failing-first `devtools/tests/unitsv65_tests.luau` (7 tests; all 7 fail on the 0.63.0 source and pass after the fix); snippet pins updated in `unitsv49_tests.luau` and `wireart_tests.luau`; version pins updated to 0.65.0 in every version test and staged `GameConfig`.
- Renders: `devtools/layout/look_v65.py` on the existing renderer path (`dump_v63.luau` + `render_v63.py` + `look_v64_screens.py`, updated to the 0.65.0 geometry) re-renders UNITS grid, UNITS detail, SETTINGS and the daily WELCOME BACK card at 640x360, 844x390 and 1080x1920 into `promo/look_v65/`: 33 PNGs, 3 contact sheets, `index.md`, `README.md` and `report.txt` with 0 layout faults on all four screens at all three sizes. `promo/look_v64/` is unchanged.
- Place and publish: `Place1.rbxl` SHA-256 moved from `b447e97dadcc214a507ebeff0dd880cc05217fad989963034d5bd20469e9f0a6` to `599fb70796971daf4fa6e89062aa3b2eb1719ebf2811f91b78abc41e443401d1`; full `devtools/verify.sh` `OVERALL: PASS`; live publish as Roblox v59.
- Version pins: `docs/WIKI.md` says `0.65.0 (Roblox v59)`; `docs/LAUNCH_PLAN.md` adds the 0.65.0 row and updates the Version row; `docs/LAUNCH_DAY.md` and `docs/LAUNCH_KIT.md` show live build `0.65.0 (Roblox v59)` and point to `promo/look_v65/README.md`; `docs/PHONE_LAYOUT.md` adds the v65 section; every test version pin is 0.65.0.

## 0.64.0 (Roblox v58)

Live Look Proof and Launch Packet v58: rendered a full look set of the live 0.63.0 HUD at 640x360, 844x390 and 1080x1920, built one labelled contact sheet per phone size, and refreshed the launch packet to the live build. Art and docs only: `Place1.rbxl` is unchanged, `GameConfig.Version` stays 0.63.0 and the live build stays Roblox v58. No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Look set: new `devtools/layout/look_v64.py` and `devtools/layout/look_v64_screens.py` on the 0.63.0 renderer path (`devtools/layout/dump_v63.luau` + `devtools/layout/render_v63.py`) draw every player-facing screen: top bar, Speed ring billboard, treadmill prompt, SPEED, TRAILS, SUMMON, DAILY GOALS, LEADERBOARD, PACK INFO, HATCH results popup, UNITS grid, UNITS detail page, first-run guide (4 steps), the daily WELCOME BACK card, the returning-player WELCOME BACK card and SETTINGS. 123 PNGs, 3 labelled contact sheets (`contact_sheet_640x360.png`, `contact_sheet_844x390.png`, `contact_sheet_1080x1920.png`), `index.md`, `README.md` and `report.txt` are in `promo/look_v64/`.
- Look set check (not clean): 64 fault lines in `promo/look_v64/report.txt` from five real HUD faults; the other 11 screen tiles are clean at all three sizes. Left for the next code stage because 0.64.0 does not edit the place: (1) UNITS grid at 640x360 and 844x390 sizes its cells from the design-width panel inside the raw-pixel ScrollingFrame with 4 desktop columns, so the 2nd-4th column tiles cross the panel inner edge (up to 111 px at 640x360 and 293 px at 844x390) and their labels clip at the grid edge; (2) UNITS tile HIDE/SELL (106x33 and 50x33 px) and detail BACK/HIDE (153x33 and 353x33 px) at 1080x1920 use the design-scaled `GuiLayout.touchTargetSize(30, hudScale)` inside raw-pixel panels, so they are 33 px at hudScale 1.35; (3) SETTINGS MuteToggle at 1080x1920 is 132x42 px; (4) the UNITS detail page at 640x360 and 844x390 computes its layout from the design panel height inside the raw-pixel detail card, so the viewer, name and buttons cross the panel edge (up to 300 px); (5) the daily WELCOME BACK card line box runs under the CONTINUE button at 640x360 (19.4 px) and 844x390 (13.4 px).
- Launch packet: `docs/CHANGELOG.md` and `docs/WIKI.md` keep `0.63.0 (Roblox v58)`; `docs/LAUNCH_DAY.md` and `docs/LAUNCH_KIT.md` were already on 0.63.0 (no 0.62.0 text left), now show `Docs refresh: 0.64.0 (Roblox v58)` and point to `promo/look_v64/README.md`; the ordered dashboard click list and the phone check-off list are unchanged; `docs/LAUNCH_PLAN.md` adds the 0.64.0 row; `docs/PHONE_LAYOUT.md` adds the v64 look proof section.
- Checks: 693 Lune tests, full `devtools/verify.sh` `OVERALL: PASS` (12/12); no publish (the live build stays Roblox v58).

## 0.63.0 (Roblox v58)

Cost Label Layout Check: rendered the real HUD headlessly at 640x360, 844x390 and 1080x1920 with the 0.62.0 costs, a 999,999 coin balance, a 7-digit balance and a six-digit cost, fixed six real layout faults and published as Roblox v58. `GameConfig.Version` is 0.63.0. No GUI restyle, no game number change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Renderer: new `devtools/layout/dump_v63.luau` (live GuiTheme, GuiLayout, GameConfig, GameLogic, CardData, TrailsLogic, SummonsLogic, DailyLogic, PlotMachineLogic and FirstHelpLogic values) and `devtools/layout/render_v63.py` (real Michroma and Rajdhani fonts, real fitLabel/TextScaled rules). 125 renders plus `report.txt` under `promo/hudv2/v63/`: top bar with $1,480 / $999,999 / $1,234,567 coins, Speed ring billboard (L1 170, L2 320, L24 31,370, six-digit 123,450), treadmill prompt, SPEED panel, TRAILS panel (all five prices), SUMMON panel (three prices, owned and active timers), DAILY panel, LEADERBOARD rows, PACK INFO and the HATCH results popup. The 0.62.0 layout fails 125 checks across 123 renders; the 0.63.0 layout reports 0 faults across 125 renders.
- Panel touch floor: panel children sit in raw screen pixels, so `GuiLayout.touchTargetSize(d, hudScale)` (a design-space size) made the panel CloseButton and row buttons 76 px tall at 640x360 (overlapping each other, the tabs, the intro text and the DAILY progress label) and 36-42 px at 1080x1920. New `panelTouch(d) = max(44, ceil(d))` raw px is used for CloseButton, Speed tabs, BuyTreadmillLevel, OpenBoard, the five trail and three summon Buy/Equip/Call buttons, ClaimDaily and ResClose. The HUD-root SpeedPlus and settings gear keep the design-scaled helper.
- Cost labels: the treadmill UPGRADE label (Michroma 12, 340-387 px for "$123,450") and the trail BUY/EQUIPPED labels (Michroma 12, 100-122 px in an 80 px label box) now use the body bold font with the 0.52 char width, like the summon buttons.
- Row and grid fit: DAILY progress sits in the top-right column and CLAIM is anchored bottom-right, so they no longer share a box; trail and summon names wrap to two lines and the tier/price/blurb rows shift 2-4 px so "Teenage Mercenary" clears the BUY button at 640x360; the pack results grid sizes its cells from the live raw panel width (`resPanel.AbsoluteSize.X`) instead of the design width, which gave 306 px cells in a 396.8 px panel at 640x360 and 4 columns for a 523 px panel at 844x390.
- Tests: new `devtools/tests/costlabel_v63_tests.luau` (8 tests); each of the six layout tests fails on the 0.62.0 HUD and passes on 0.63.0.
- Checks and publish: full `devtools/verify.sh` `OVERALL: PASS`; live publish as Roblox v58. Per-screen results and the render list are in `docs/PHONE_LAYOUT.md`.
- Version pins: `docs/WIKI.md` says `0.63.0 (Roblox v58)`; `docs/LAUNCH_PLAN.md` adds the 0.63.0 row; `docs/LAUNCH_DAY.md` and `docs/LAUNCH_KIT.md` show live build `0.63.0 (Roblox v58)`; every test version pin is 0.63.0.

## 0.62.0 (Roblox v57)

Economy Pacing Simulation: simulated the hatch loop for a normal new player, fixed the treadmill Speed ring cost curve and published as Roblox v57. `GameConfig.Version` is 0.62.0. No GUI or art change, no new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Simulation: new `devtools/pacing_sim.mjs` (plain Node, no new dependency) models one new player: a 5-minute session every 20 minutes, one buried pack stolen at a time with a 2.5 s pull and a 30 s hatch, duplicate units sold (one unit kept per card), and the cheapest useful purchase first (Grip, Intern/Editor/Producer, first trail, first summon, Speed ring levels). Every assumption is a visible constant at the top; 40 seeded runs; fast (sprints) and patient (walks) players; daily goals and the 1,000 Speed rebirth are included.
- Before (0.61.0 curve `2,200 + 1,400 x (L + 1)^2`): first unit 1:07 fast / 1:24 patient (on target), but Speed 100 at 57:54 / 62:22 (target inside 10 min), first rebirth not reached in 120 active minutes (target about an hour), and a 32:31 / 29:03 active-minute stall with nothing to buy (limit 15 min). All three flags are more than 2x off.
- Change: `GameConfig.Treadmill.CostBase` 2,200 -> 120 and `GameConfig.Treadmill.CostQuad` 1,400 -> 50. Cost from level L to L + 1 is now `120 + 50 x (L + 1)^2`: L1 170, L2 320, L3 570, L4 920, L5 1,370, L6 1,920, L10 5,120. Coins to the first Speed gate (level 3) 1,060 (was 26,200); coins to 1,000 Speed at level 10 20,450 (was 561,000). Speed gains, gates, rebirth, card income, sell values, helpers, trails, summons and daily goals are unchanged.
- After: first unit 1:07 / 1:24; Speed 100 at 7:34 / 9:07; Speed 300 at 16:17 / 19:09; first trail 20:41 / 23:54; first summon 28:51 / 34:07; first rebirth at 30:53 / 36:30 (second at 39:50 / 47:45); longest stall 8:46 / 6:25. No flags for either player. Full assumptions, timing tables and flags: `docs/PACING_V62.md`.
- Place and checks: `Place1.rbxl` GameConfig now reads 0.62.0 and the new curve; SHA-256 moved from `65a319789e2b9f220834f16611ce4d2bd001257f4d0a3ff709dc3c5ca65aff00` to `2cc2731e5adb211ec34bd0b006d4f229fcf302bd2b89da62b4fc2c432ccdc4d0`; full `devtools/verify.sh` `OVERALL: PASS` and live publish as Roblox v57.
- Version pins: `docs/WIKI.md` says `0.62.0 (Roblox v57)`; `docs/LAUNCH_PLAN.md` adds the 0.62.0 row and the new curve; `docs/LAUNCH_DAY.md` and `docs/LAUNCH_KIT.md` show live build `0.62.0 (Roblox v57)` while the 0.57.0 thumbnails keep their `0.55.0` build tag; `docs/CONTROLS_GUIDE.md`, `docs/STORE_PAGE.md`, `docs/DAILY_V46.md` and `balance/BALANCE.md` quote the new curve; every test version pin is 0.62.0.

## 0.61.0 (Roblox v56)

Apply Review Fixes: applied the three fixes from the 0.60.0 Final Code Review to `Place1.rbxl` and published them as Roblox v56. `GameConfig.Version` is 0.61.0. No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Card safe through a hatch: `data.carriedCard` stays saved when the card is placed and clears only when a finished hatch grants the unit and the saved id matches that card. A failed grant restores it, and leaving or a server stop during the 30 s hatch no longer loses the card.
- One hatch at a time: a player with a placed card still hatching cannot start another pull; the pull is refused with a short wait message.
- Full unit list: placement checks `GameLogic.MaxUnits` before using the hand and returns the card; a hatch that hits the cap also returns the placed card instead of losing it.
- Leaderboard read cap: the leaderboard read loop stops at `SocialLogic.MaxRankScan` even before the final page reports finished.
- One source of code: the staged `devtools/v60/` copy and dry-run apply helper were deleted after apply; `review60_tests.luau` now checks the live `devtools/extracted/` export.
- Checks: 685 Lune tests, full `devtools/verify.sh` `OVERALL: PASS` (12/12) with launch checks and doc links. `Place1.rbxl` SHA-256 moved from `d98ff2dd8f2ee1046c5265cef6c3a798717861341f3e02d5eec28b5480de10f0` to `65a319789e2b9f220834f16611ce4d2bd001257f4d0a3ff709dc3c5ca65aff00`; the live publish left the local file unchanged.
- Version pins: `docs/WIKI.md` now says `0.61.0 (Roblox v56)`; `docs/LAUNCH_PLAN.md` adds the 0.61.0 row; `docs/LAUNCH_DAY.md` and `docs/LAUNCH_KIT.md` show live build `0.61.0 (Roblox v56)` while the 0.57.0 thumbnails keep their `0.55.0` build tag; every test version pin is 0.61.0.

## 0.60.0 (Roblox v55)

Final Code Review: read-only review of the live 0.55.0 code, tests and docs. Three real bugs found; smallest fixes and failing-first tests staged for the place owner. No edit, apply or publish of `Place1.rbxl`; the live game stays 0.55.0 (Roblox v55), and `GameConfig.Version` stays 0.55.0. No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Review report: `docs/CODE_REVIEW_V60.md` lists what was read, each finding in plain English with its fix and test name, and a short "known safe" list of checked systems. All 21 client-callable remotes go through `NetGuard` and server-owned data; no client-set value is trusted.
- Finding 1 (card loss during hatch): leaving or a server shutdown during a 30 s hatch lost the placed card, because `data.carriedCard` was cleared at placement and never restored. Fix: keep the saved card until `grantHatchUnit` succeeds, clear it only when it matches, and refuse a new pull while a placed card is hatching. Staged in `devtools/v60/ServerScriptService.HatchServer.luau`; tests `v60 review: placing a card keeps it saved until the hatch grants the unit` and `v60 review: a new pull cannot overwrite a card waiting in a hatch`.
- Finding 2 (full unit list consumes a card): a hatch that finishes at the 200-unit cap granted no unit and consumed the card. Fix: refuse placement before consuming the hand when the list is full, and return the card to the hand if a hatch still hits the cap. Staged in `devtools/v60/ServerScriptService.HatchServer.luau`; test `v60 review: a full unit list never consumes the placed card`.
- Finding 3 (leaderboard read paging): `refreshLeaderboardRead` stopped scanning at 1000 entries but continued paging ordered storage until `IsFinished`. Fix: break the page loop at `SocialLogic.MaxRankScan`. Staged in `devtools/v60/ServerScriptService.GameServer.luau`; test `v60 review: leaderboard read stops paging at MaxRankScan`.
- Fix staging and tests: `devtools/v60/apply_v60.luau` is an idempotent, dry-run-by-default script that copies the two staged server scripts into `Place1.rbxl` for the place owner; it was not run with `--write`. `devtools/tests/review60_tests.luau` has 4 tests that failed on the old staged code (0 passed, 4 failed) and pass on the fixed staged code; total Lune tests is now 685. `devtools/extracted/` and `Place1.rbxl` are unchanged; the place SHA-256 stays `d98ff2dd8f2ee1046c5265cef6c3a798717861341f3e02d5eec28b5480de10f0`.
- Version pins: `docs/CHANGELOG.md` now ends at 0.60.0 (Roblox v55); `docs/LAUNCH_PLAN.md` adds the 0.60.0 final code review row; the version and launch-doc tests pin 0.60.0 as a code review and docs refresh that keeps `GameConfig.Version` at 0.55.0 and the live build at Roblox v55 because the place file did not change.

## 0.59.0 (Roblox v55)

Launch Clip Pack: clips, post copy and docs only. Six short clips cut from Trailer v3 for phone posts, with ready-to-post captions. No edit, apply or publish of `Place1.rbxl`; the live game stays 0.55.0 (Roblox v55). No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Clips: `promo/clips_v59/out/` holds 4 vertical 1080x1920 clips (`v59_01_hook_hatch`, `v59_02_steal_chase`, `v59_03_summon`, `v59_04_trails_treadmill`) and 2 square 1080x1080 clips (`v59_05_hatch`, `v59_06_chase`). Each is 12.000-15.000 s, 30 fps, H.264 High yuv420p with AAC LC stereo 48 kHz, `+faststart`, and 2.34-4.82 MB (all under 12 MB).
- Content: hook and hatch; steal and chase with the guardian alarm; GOSU summon pulling a guardian off the player; Solar Streak trails and the treadmill Speed ring; square hatch and square chase. Each clip ends with a 3.0-3.5 s end card inside the safe area: game icon, `STEAL A MANHWA PACK`, `https://www.roblox.com/games/135232626548054`, `FREE`, and `FREE TO PLAY · NO ROBUX ITEMS`.
- Reframing and safe area: clips are cut from clean text-free 1920x1080 plates rendered with the 0.58.0 trailer scene functions. Vertical clips use an exact 607.5x1080 crop resized with LANCZOS to 1080x1920 and a smooth focal pan; square clips use an exact 1080x1080 crop with a slow pan. No stretch, no squash, no camera shake. All caption text sits inside the safe area (vertical: y 266-1432, clear of the top 230 px and bottom 384 px; square: y 150-830, clear of the top 130 px and bottom 216 px).
- Audio: `promo/clips_v59/make_clips_v59.py` splices the trailer bed WAV (`promo/trailer/music/trailer_bed_v3_058.wav`, 120 BPM bed + real game cues) on the 0.5 s beat grid and masters each WAV to -2.8 dBFS. Decoded AAC peaks are -3.1 to -3.5 dBFS sample and -3.1 to -3.4 dBFS true peak, at or below the -2.0 dBFS limit; loudness is -21.2 to -22.0 LUFS.
- Docs and post copy: `promo/clips_v59/README.md` lists files, durations, sizes, export commands, 6 two-line post captions (one per clip) and a 3-line launch post. All 6 clips were probed and 3 frames per clip (19 frames total, 4 for the trails/treadmill clip) were checked for safe area, readable text, no cover art and no likeness.
- Version pins: `docs/CHANGELOG.md` now ends at 0.59.0 (Roblox v55); `docs/LAUNCH_PLAN.md` adds the 0.59.0 clip-pack row; the version and launch-doc tests pin 0.59.0 as a clip pack and docs refresh that keeps `GameConfig.Version` at 0.55.0 and the live build at Roblox v55 because the place file did not change. `Place1.rbxl` SHA-256 is unchanged.

## 0.58.0 (Roblox v55)

Trailer v3: video, poster and docs only. A new 30-second launch trailer shows the live 0.55.0 build, with the real models, HUD panels and game sounds. No edit, apply or publish of `Place1.rbxl`; the live game stays 0.55.0 (Roblox v55). No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- New trailer: `promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4` is 30.000 s, 1920x1080, 30 fps, 900 frames, H.264 High yuv420p with AAC LC stereo 48 kHz, `+faststart`, and 5,557,727 bytes (under the 16 MB limit). The old 0.37.0 trailer `promo/trailer/out/manhwa_pack_trailer_1080p.mp4` was not changed.
- Poster: `promo/trailer/out/manhwa_pack_trailer_v3_poster.png` is the 1920x1080 end-card frame at 29.0 s (game icon, game name, real link, FREE).
- Shots and timecodes: 0.0-4.0 hatch hook (card rips open, burst on the 2.0 s beat, unit stands up); 4.0-7.0 steal (slip past the guardian, hold PULL, grab the card pack); 7.0-10.0 chase (guardian alarm and run home); 10.0-13.0 summon (GOSU pulls one guardian off the player); 13.0-16.0 trails (Solar Streak between the Speed 100 and Speed 200 gates); 16.0-19.0 treadmill (lit Speed ring at the plot front with units walking behind); 19.0-22.0 DAILY GOALS panel and goal card; 22.0-25.0 LEADERBOARD panel and top 10 board; 25.0-30.0 end card with `https://www.roblox.com/games/135232626548054` and FREE. Every cut lands on the 120 BPM 0.5 s beat grid. The full shot list is in `promo/trailer/README.md`.
- Source and look: real Blender stills in `promo/trailer/stills/` and `promo/shorts/stills/`, the real GOSU render from `promo/units_v3/p3-06_390.png`, the real 0.55.0 HUD panels from the 0.57.0 thumbnail kit (`promo/thumbs_v57/make_thumbs_v57.py`), and `launch/icon_512.png`. Dark navy glass, cyan accent and tier colours match the live game; one clean focal point per shot; no camera shake or fake zoom; no text the game does not show; manhwa titles stay plain text only with no cover art or likeness.
- Audio: new `promo/trailer/make_music_058.py` renders an original 120 BPM bed and layers the real game cues: hatch rip, burst and appear (0.72, 2.0, 2.03 s), guardian alarm and growl (7.0 s), real HUD summon-call cue `ui_toggle` (10.0 s), gate open (13.0 and 14.0 s), treadmill loop (16.0-19.0 s), coin and panel cues (19.0-25.0 s), and rebirth (25.0 s). Master peak is -2.0 dBFS in the WAV and the decoded AAC peaks at -2.5 dBFS sample / -2.2 dBFS true peak, about 2 dB under a full-scale hit and below the -1.0 dBFS ceiling; integrated loudness is -20.9 LUFS.
- Checks: `ffprobe` confirms 30.000 s, 1920x1080, 30 fps, H.264 High yuv420p, AAC LC stereo 48 kHz. Ten frames from the encoded MP4 across every cut are saved in `promo/trailer/out/check_v3/` and were reviewed for composition, correct in-game copy and no cover art or likeness.
- Version pins: `docs/CHANGELOG.md` now ends at 0.58.0 (Roblox v55); the version and launch-doc tests pin 0.58.0 as a video and docs refresh that keeps `GameConfig.Version` at 0.55.0 and the live build at Roblox v55 because the place file did not change. `Place1.rbxl` SHA-256 is unchanged.

## 0.57.0 (Roblox v55)

Thumbnail and Icon Art Refresh: images and docs only. Seven new 1920x1080 thumbnails for the live 0.55.0 build replace the old reused trailer frames in the launch click list. No edit, apply or publish of `Place1.rbxl`; the live game stays 0.55.0 (Roblox v55). No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Thumbnails: rendered 7 new 1920x1080 PNGs into `launch/thumbs_v57/` with the existing promo compositor kit (`promo/shorts/shorts_kit.py`: Michroma + Rajdhani fonts, Pillow glow and text sprites), real Blender stills of the game's R15 units and guardians, and the real GuiTheme palette and HUD copy. Each file has one clear focal point on the left, a dark clean centre and lower-right corner for Roblox overlays, and a small `0.55.0` build tag in the bottom-left corner.
- `launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png`: hatch moment, the card ripping open in a gold and cyan burst with a unit standing on the hatch pad under the real `HATCHED!` banner.
- `launch/thumbs_v57/thumb_02_guardian_chase_1920x1080.png`: the Shadow Gatekeeper chasing a card-carrying player down a zone lane with the red alarm HUD edge pulse and real `CHASE! RUN HOME` banner.
- `launch/thumbs_v57/thumb_03_summon_distract_1920x1080.png`: the real GOSU summon pulling a guardian's attention off the escaping player, with the real summon name, tier and 20s role.
- `launch/thumbs_v57/thumb_04_trail_speed_gates_1920x1080.png`: the gold Solar Streak trail running between the Zone 2 and Zone 3 Speed gates at 100 and 200 Speed.
- `launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png`: the plot treadmill and lit cyan Speed ring with its real three-line upgrade label and three units walking behind it.
- `launch/thumbs_v57/thumb_06_daily_goal_cards_1920x1080.png`: the real DAILY GOALS panel with streak, three goal rows and reset time, together with the first-goal card.
- `launch/thumbs_v57/thumb_07_leaderboard_board_1920x1080.png`: the in-world top 10 base board beside the LEADERBOARD panel with the same 10 rows and pinned YOUR RANK footer.
- Icon: checked `launch/icon_512.png` (512x512) at 32, 48, 64, 80, 96 and 128 px against the new art. The navy square, cyan frame and bursting silhouette stay sharp and match the navy, cyan and gold palette, so the icon stayed unchanged.
- Render source: new `promo/thumbs_v57/make_thumbs_v57.py` reuses `promo/shorts/shorts_kit.py`, the real model stills in `promo/trailer/stills/` and `promo/shorts/stills/`, and the real GuiTheme palette and HUD copy. Real manhwa titles stay plain text only; no cover art, character likeness or logo was used.
- Launch docs: `docs/LAUNCH_DAY.md` step 8 now lists the 7 new `launch/thumbs_v57/` files in upload order and notes the `0.55.0` build tag; `launch/picks.md`, `docs/LAUNCH_KIT.md` and `docs/LAUNCH_PLAN.md` point at the same files and add the 0.57.0 art and docs refresh row.
- Version pins: `docs/CHANGELOG.md` now ends at 0.57.0 (Roblox v55); the version and launch-doc tests pin 0.57.0 as an art and docs refresh that keeps `GameConfig.Version` at 0.55.0 and the live build at Roblox v55 because the place file did not change.

## 0.56.0 (Roblox v55)

Launch Packet Refresh: documents and art picks only. A new store page and launch-day click list match the live 0.55.0 build. No edit, apply or publish of `Place1.rbxl`; the live game stays 0.55.0 (Roblox v55). No new asset uploads, no Robux or paid items, coins only, and the experience stays not public.

- Store page: rewrote `docs/STORE_PAGE.md` with a title, subtitle, "what you do" first line, three how-to-play steps, features and a "what is free" section. Every number and feature was checked against the repo code: 6 zones, gates 0/100/200/300/400/500 Speed, 2.5 s pull, 20% carry slow, 30 s hatch, 55 cards and 55 unit characters on R15 rigs, six guardians, four upgrades, three helpers, five trails, three summons, three daily goals, top 10 leaderboard, rebirth at 1,000 Speed for +25%, and the saved return card after a day away.
- Launch-day click list: rewrote `docs/LAUNCH_DAY.md` as one ordered list of Creator Dashboard clicks only Azm can do, with the exact title, subtitle, description, icon path and pixel size, all 7 thumbnail paths and pixel sizes in upload order, the age questionnaire answers, the Public setting left OFF, and monetization left off. It ends with a phone playtest check-off list, including the 0.55.0 goal copy and return card.
- Icon and thumbnails: picked the existing `launch/icon_512.png` (512x512) and the 7 `launch/thumb_01` to `thumb_07` files (all 1920x1080). Thumbnails 1 to 3 come from `promo/set2/`; thumbnails 4 to 7 come from the trailer frames. Every file exists; no new image was made.
- Numbers corrected: `docs/LAUNCH_DAY.md` build `0.37.0 (Roblox v37)` to live build `0.55.0 (Roblox v55)` with docs refresh `0.56.0`; `docs/LAUNCH_KIT.md` heading and SETTINGS check `0.37.0` to `0.55.0`; `docs/LAUNCH_PLAN.md` thumbnail step 3 files to 7 files, Public step to Public OFF, top-bar list to include DAILY and LEADERBOARD, and the fixed future `Roblox v34` heading removed.
- Version pins: `docs/CHANGELOG.md` now ends at 0.56.0 (Roblox v55), `docs/LAUNCH_PLAN.md` has the 0.56.0 docs-only row, and the version and launch-doc tests pin the docs-only rule: the changelog top can be the next docs refresh while `GameConfig.Version` and the Roblox build stay 0.55.0 / v55 because the place file did not change.

## 0.55.0 (Roblox v55)

First Five Minutes and Comeback Hook: a faster first hatch and a quiet reason to return after a day away. No new currencies, menus, HUD buttons or asset uploads; coins only; no Robux or paid items; the experience stays not public.

- First five minutes: the hatch goal card now reads `Tap your plot. 30s hatch.` and guide step 4 reads `Tap your plot. Then wait 30s.` so a new player sees the 30 s hatch time where they act. Economy numbers, pack cost, pull time, hatch time and first unit income are unchanged.
- Comeback hook: a player who returns after a day or more away sees one quiet navy glass WELCOME BACK card with what they already own (units, cards, helper, coins) and one next thing to do (first hatch, next Speed gate, next upgrade they are saving for, or next helper). `GOT IT` dismisses it; it shows at most once per return and never stacks with the daily welcome-back gift card. The existing saved daily join/leave time records the return, so it does not repeat the same day, and a same-day rejoin does not show it again.
- Data: reuses existing saved profile data only. No new save field, remote or DataStore key. The card is built on join, cleared on leave, and saved with the existing critical save path so the join time sticks.
- HUD: no new permanent buttons. The card is centered in the safe area above the jump button and clears the left thumbstick at 640x360 and 844x390; it sits above the raw controls like the existing welcome-back and panel cards.
- Tests and screens: 8 new Lune tests in `devtools/tests/v55_tests.luau` (fail before the fix, pass after) cover the day gate, no-stack rule, same-day no-repeat, owned line, next-step priority, server join/save/leave wiring, HUD wiring, copy and the 30 s hatch number, and card layout at phone sizes. 10 renders in `promo/hudv2/v55/` show the new goal copy, guide step 4 and three card states at 640x360 and 844x390 with 0 issues.

## 0.54.0 (Roblox v54)

Release Candidate Two: a full clean-up pass on the first-hour experience. No new features, no new asset uploads, no Robux or paid items, and the experience stays not public.

- Screen audit: 42 renders in `promo/hudv2/v54/` cover every HUD screen and panel at 640x360 and 844x390 (HUD, toast, first-run guide, SETTINGS, UNITS list/empty/detail, DAILY, LEADERBOARD and its empty state, TRAILS, SUMMON and locked state, STUDIO ASSISTANTS, SPEED, REBIRTH, UPGRADE BOARD, PACK INFO, SHOP & SELL, INVENTORY, INDEX). The renderer reports 0 overlap, clipping or tap-target issues and 198 tap targets.
- Compact-landscape layout fix: the goal card and first-run guide card now sit in the free top gap between the HUD column and PULL/TRAIN instead of over the left thumbstick or DODGE. The goal card sits under the toast band so both can show together.
- Treadmill fix: the deck check now uses the live +90 degree belt rotation, so players can train along the real belt ends and can no longer train from the old sideways spot beside the machine.
- Card placement fix: placing a carried card now requires standing on your own plot pad (40 x 40), not just within 46 studs of its center.
- Pull hold fix: a held PULL cancels when the player leaves pull range, so progress cannot be finished from far away.
- Save and leave fixes: securing a pack respects the 200-pack save cap with a clear message; the save-wipe guard now counts carried packs, a carried card, daily progress, claims, streak, plot and unit ids; leaving clears the summon runtime and gate cue tables.
- Slow Mode fix: summon glow particles now read the server's saved Slow Mode flag instead of a client-only attribute. Slow Mode still never changes walk speed.
- Copy fixes: the daily streak line now says the streak keeps counting after the 7-day bonus; the rebirth panel's KEEPS list and note include the helper; the UNITS sell hint names the hatch value base (card income x 40); the WIKI summon role column matches the card blurbs.
- Locked rules kept: dark navy glass GUI, cyan accent, standard R15 rigs, plain-text manhwa titles only, free packs only, no PvP, one helper type, version labels as 0.0.0.
- New `devtools/tests/rc2v54_tests.luau` adds 9 Lune tests that failed before each fix. Version pins and docs move to 0.54.0.

## 0.53.0 (Roblox v53)

- Summons: three coin-only summon cards, each reusing an uploaded and approved character model. **Teenage Mercenary** (Rare, 5,000 coins) is a heavy shield guard, **GOSU** (Epic, 25,000 coins) is a hooded staff caster, and **The Breaker** (Legendary, 100,000 coins) is a heavy helm blade master. No new asset uploads.
- SUMMON panel: a small SUMMON button beside TRAILS opens a navy glass panel in the same style as UNITS and TRAILS. It lists the three summons in tier order with price, BUY or OWNED, a CALL button, and a live active or cooldown timer on each card. Only owned summons can be called.
- Calling a summon: sends out a server-owned NPC beside you for 20 seconds. It runs to the nearest guardian, taunts it and holds its attention at 8 studs, so that guardian chases the summon instead of you. When the time ends it plays a small vanish effect and disappears, and the guardian goes back to its normal chase (or returns home if it lost its target).
- Server checks: one summon active per player, one guardian distracted per summon, a fast double tap calls only once, 60-second cooldown per summon, and an active summon disappears if you leave. Cooldowns and ownership are saved per player as `summons = { owned }`; old saves load with nothing owned and no errors.
- Slow Mode: the summon rig still spawns and runs, but its particle effects are capped (zero extra particles). Summons cost game coins only; no Robux, passes or paid items were added.
- Locked rules kept: dark navy glass GUI, cyan accent, standard R15 rigs, plain-text manhwa titles only, free packs only, no PvP, no paid items, version labels as 0.0.0, and the experience stays not public. New `devtools/tests/summonsv53_tests.luau` adds 18 Lune tests for prices, ownership, cooldowns, one-at-a-time, leave cleanup, guardian retarget and release, save shape, old-save load and HUD/server wiring. The 21st remote keeps NetGuard at full coverage; version pins and docs move to 0.53.0.

## 0.52.0 (Roblox v52)

- Movement trails: five trails with a real look, one per tier colour already in the game. **Dust Runner** (Common `#8E98A6`, 2,500 coins) is a short soft smoke ribbon. **Tide Dash** (Rare `#4A8BE0`, 8,000 coins) is a clean blue streak line. **Violet Pulse** (Epic `#9B5CF0`, 20,000 coins) is thin long speed stripes. **Solar Streak** (Legendary `#F2B93B`, 60,000 coins) is a wide glowing gold band. **Crimson Break** (Mythic `#E0362F`, 150,000 coins) is the widest swirl with hot sparks. Each uses an existing fx texture and the existing movement ribbon code; no new asset uploads.
- Movement reward only: the equipped ribbon and its light particle ribbon show only while you sprint, slide, dodge or wall run. Standing still and walking show nothing. A new save and an old save without the trails field start with no trail equipped.
- TRAILS panel: a small TRAILS glass button beside SLOW MODE opens a navy glass panel in the same style as UNITS. It lists all five trails in tier order, each with a small live preview of its ribbon, the tier colour and price, a BUY button (or OWNED when unlocked) and an EQUIP button (EQUIPPED when worn). One trail is equipped at a time.
- Server checks and saves: BUY and EQUIP go through one `TrailAction` remote with NetGuard validation. The server checks the coin balance and ownership, deducts the price once, rejects a fast double tap without charging again, allows one equipped trail, and saves `trails = { owned, equipped }` per player. Old saves load fine as none owned, none equipped.
- Slow Mode: hides the trail particles and ribbon completely and stops the panel preview tweens, while movement speed stays exactly the same. Trails cost game coins only; no Robux, passes or paid items were added.
- Locked rules kept: dark navy glass GUI, cyan accent, standard R15 rigs, plain-text manhwa titles only, free packs only, no PvP, no paid items, version labels as 0.0.0, and the experience stays not public. New `devtools/tests/trailsv52_tests.luau` covers prices, owns/equip rules, no double charge, save shape, old-save load, slow mode, movement-only visibility and server/HUD/VFX wiring. The 20th remote keeps NetGuard at full coverage; version pins and docs move to 0.52.0.

## 0.51.0 (Roblox v51)

- Plot front cluster: each plot treadmill now stands in the open floor between the plot fence and the walkway, in the right front pocket, turned 90 degrees so a player coming home with a card sees the deck and the console with its screen facing the gate. It no longer sits in front of the entrance. The belt slats, speed lines, console glow, prompt, upgrade math and saved treadmill level are unchanged.
- Speed ring: a lit cyan ring is set into the floor next to each treadmill with a dark navy inner disc. A floating dark navy glass label in the same style as the treadmill plate shows your current treadmill level, the next Speed upgrade and its coin price, and `STEP INTO THE RING`. Step into the ring once to buy the next level; step out and in to buy again. `SPEED UPGRADE · MAX` shows at the max level. The ring does not collide and sits clear of the gate path, hatch ring, pedestal, base board and plot fence.
- Helper machine: Intern, Editor and Producer now work at a real Helper Station beside the treadmill. The station has a navy base and back panel, a real R15 helper standing on it, and its own lit cyan ring on the floor in front. The floating label shows the tier, current income per second, next tier price and what the next tier adds, for example `HELPER · INTERN` / `NOW +$1/s` / `NEXT EDITOR $14,000` / `ADDS +$9/s · STEP IN`. Step into the ring once to hire or upgrade. Visitors see the tier and `OWN PLOT TO UPGRADE`. The STUDIO ASSISTANTS panel, Helper Stand prompt and saved helper tier all still work.
- Helper rebalance: helpers are now a small flat bonus on top of unit income so hatched units stay the main earner. Intern is 1,000 coins for +$1/s (1,000 s payback). Editor is 15,000 coins for +$10/s (upgrade 14,000 for +$9/s, 1,556 s; full 1,500 s). Producer is 60,000 coins for +$30/s (upgrade 45,000 for +$20/s, 2,250 s; full 2,000 s). Intern straight to Producer costs 59,000 coins. Hatching a unit takes 30 s, so payback stays long compared with hatching. Old saves with helpers keep their tier and pay at the new rate on load.
- Placement checks: the two machines and their rings read as one small cluster in the right front pocket. Tests check that the treadmill, rings and station do not overlap each other or the plot props, that the gate path, doormat, hatch ring, pedestal and base board stay clear, and that the treadmill does not enter the walkway.
- Locked rules kept: dark navy glass GUI, cyan accent, Michroma/Rajdhani and Gotham text, standard R15 rigs, plain-text manhwa titles only, free packs only, no PvP, no paid items, version labels as 0.0.0, and the experience stays not public. New `devtools/tests/plotmachinesv51_tests.luau` adds 9 Lune tests for placement, clearances, prompt labels, step-ring triggers, server/client wiring, the new helper numbers, payback and old-save compatibility. No new asset uploads were made.

## 0.50.0 (Roblox v50)

- Leaderboard board: a freestanding top 10 board now stands on the east side of the spawn plaza. It shows rank, display name and income per second, refreshes every 15 seconds, uses an OrderedDataStore keyed by income per second, and shows a clear `NO SCORES YET` state before any score exists.
- HUD panel: a small `LEADERBOARD` button sits next to `DAILY` and opens a dark navy glass panel with the same top 10. The player's own rank is pinned at the bottom even when they are outside the top 10, and the panel shows the same empty state.
- Base showcase: each plot has a pedestal that displays that plot's best unit (highest income per second, including rebirth) as its real R15 model idling, with a small label showing the unit name, tier and income per second. It updates when the best unit changes and removes the old model. No new asset uploads were made.
- Scores and limits: server reads saved data only and ignores clients for scores; values are clamped to finite non-negative numbers up to 1,000,000,000 per second; zero scores are not published; each player is written at most once every 30 seconds with 3 tries and 1 s / 2 s backoff; data store errors keep the last board and never break the game.
- Locked rules kept: dark navy glass GUI, cyan accent, Gotham fonts, 44 px targets, standard R15 rigs, plain-text manhwa titles only, free packs only, no PvP, no paid items, version labels as 0.0.0, and the experience stays not public. 12 new Lune tests cover top 10 sorting and ties, own rank outside the top 10, the empty board state, clamping bad values, the throttled write schedule, best-unit selection and source wiring.

## 0.49.0 (Roblox v49)

- UNITS showcase: every owned unit card now shows the real 3D R15 MeshPart model in a ViewportFrame on the card, playing the unit's own idle clip and slowly turning at one turn every 7 seconds with no snap at the loop point.
- Unit detail page: tap a card to open a bigger live 3D viewer with the unit name, tier, rank and income per second under it, plus BACK, HIDE or SHOW, and SELL when you own a duplicate.
- Performance: only cards visible on screen keep a live viewer, capped at 6 at once (the detail viewer takes one slot). Off-screen and closed viewers are destroyed, and the server drops unused preview models. SLOW MODE shows a pre-rendered unit still image instead of a live 3D turn and keeps zero live viewers.
- Card art: each tier has a distinct card back and frame drawn in code with the locked accents: Common `#8E98A6` hairline, Rare `#4A8BE0` chevron, Epic `#9B5CF0` facet, Legendary `#F2B93B` sunburst, Mythic `#E0362F` crown. Titles stay plain text; no cover art. Existing navy glass HUD, cyan accent and Gotham fonts are unchanged.
- No paid items, no PvP, free packs only, standard R15 rigs only, and the experience stays not public. 17 new Lune tests cover preview selection, the cap, SLOW MODE fallback, tier art and close cleanup.

## 0.48.0 (Roblox v48)

- Player movement animations: six new standard-R15 clips for the player character, all 0.4 to 1.0 seconds: `player_sprint` (0.5 s loop), `player_slide` (0.6 s loop), `player_dodge_roll` (0.4 s one-shot), `player_wall_run` (0.5 s loop), `player_double_jump` (0.4 s one-shot) and `player_land` (0.4 s one-shot). Loops close exactly, one-shots start and end neutral, `HumanoidRootPart` stays fixed (no root motion), and no camera is animated.
- Uploaded as Animation assets to group 5809182 and recorded in `animation_ids.json` and `ServerStorage/AnimCatalog.lua` next to the existing nine clips; all six are Approved. Each state has a stock R15 fallback id (`507767714` run, `507765000` jump) if its custom id is missing or rejected.
- Wiring: `ReplicatedStorage.PlayerAnimLogic` is the pure state-to-clip map; `MovementClient` plays the clip with `Animator:LoadAnimation`, Action priority, loop flags and gait speed sync. Sprint plays run, slide plays on slide start, dodge plays roll, wall run plays on a wall, double jump plays on the second jump, and landing plays the recovery clip. Leaving a state stops only that custom track so the default set resumes; pull/carry tracks from HatchServer are not touched. Movement physics, speeds, cooldowns and the camera stay unchanged. In SLOW MODE only the run clip is kept and the other five tracks are dropped.
- Previews: one small three-frame side-view image per clip in `anim/promo/v48/`.
- Tests: new `devtools/tests/playerv48_tests.luau` (9 tests) covers the state map, state exit, missing-id stock fallback, SLOW MODE filtering, no repeated clip request, uploaded Approved ids, clip file loop/root checks and client wiring. `animation_tests.luau` and the clip validator now cover all 15 clips. No paid item, pass or ad was added and the experience was not made public.

## 0.47.0 (Roblox v47)

- Launch audit pass before 1.0.0: every number in `docs/LAUNCH_PLAN.md` section 4, `docs/WIKI.md`, `docs/CONTROLS_GUIDE.md` and `balance/BALANCE.md` was checked against `GameConfig`, `CardData`, `HatchMath`, `SaveLogic`, `GameLogic` and `SlowModeLogic`. Corrected the stale version labels to 0.47.0 and `balance/BALANCE.md`'s test count from 20 to 21, and made `balance/BALANCE.md` state clearly that Mythic 250/s and rebirth 500 Speed are the Version 27 snapshot, while the live game uses Mythic 15/s and rebirth 1,000 Speed. No game rule was changed to match docs.
- New headless launch check `devtools/launch_check.mjs` and Lune tests in `devtools/tests/launchv47_tests.luau` cover the 15 launch-day checks: pull timing and drain, carry slow, guardian catch and dodge i-frames, incubation cancel on leave, hatch grant at 30 s only, 12 model cap vs 200 saved units all paying, exact gate Speeds, treadmill cost/gain, upgrade costs, helper prices, sell value, rebirth reset/keep and +25% additive, daily rotation `dayIndex % 6`, and one-time streak and comeback payouts. Wired into `devtools/verify.sh`.
- Fixed: leaving during a hatch no longer grants the unit; an unfinished hatch is cancelled and its anchor is removed.
- Fixed: a card lost to a guardian catch now clears saved `carriedCard` and saves, so rejoining cannot restore the lost card.
- Fixed: every coin payout (income tick, daily claim, comeback gift, sell) now uses a finite, non-negative, clamped add capped at 1e15; `GameLogic.sanitizeData` also clamps huge or bad values so coins and income cannot overflow or go negative.
- Tests: new `devtools/tests/launchv47_tests.luau` (22 tests); version pins updated to 0.47.0. No paid item, pass or ad was added and the experience was not made public.

## 0.46.0 (Roblox v46)

- Daily goals: every UTC day gives every player the same three free goals from a six-day rotating set (hatch units, steal a pack from a named zone, earn coins from income, run a treadmill level). Each goal pays 150 to 250 coins on claim; a full day pays 500 to 720 coins. Progress comes only from real server events. Full rules, reward table and save fields are in `docs/DAILY_V46.md`.
- Daily streak: claiming all three goals in a day raises the streak by one. Day 3 pays a 300 coin bonus and day 7 pays a 700 coin bonus, once each. A missed day resets the streak quietly with no penalty. The streak is never sold and cannot be bought.
- Comeback gift: a saved player absent for 2 days or more gets one 300 coin welcome-back card on join with one line about Daily Goals. Once per return, never stacking; a fresh player or an absence under 2 days gets nothing.
- HUD: one DAILY button next to UNITS with a small green dot when a goal is ready to claim. The DAILY GOALS panel shows the streak with 7 marks, three goal rows with progress bars and CLAIM buttons, and the time until the 00:00 UTC reset. Claiming gives a coin pop, a short HUD banner and the existing `coin` sound id. All new surfaces use `GuiTheme` glass and hide scanlines under SLOW MODE. Portrait action grid is 4 x 2 and landscape is one row of 7; targets stay 44 px.
- Save: one new top-level `daily` field in the existing save (day, progress, claimed, streak, lastDone, lastSeen, giftAt). Old saves load as a clean zero state. No paid item, no economy number, gate speed, movement, zone look, model, rig or 0.44.0 performance budget changed; the experience is not made public.
- New test file `devtools/tests/dailyv46_tests.luau` (21 tests) with a fake UTC clock; other tests updated for version 0.46.0, the 21st save field and the 18th guarded remote.

## 0.45.0 (Roblox v45)

- Audio pass: every sound and music id is now audited in `docs/AUDIO_V45.md` with id, purpose, where it plays, Roblox approval state, length, file size and measured loudness. All 39 referenced ids are Approved and on `audio/audio_allow_list.json`; none are missing or silent.
- The two music loops over the 3 MB audio cap are cut: `base_loop` and `zone_loop` go from 45.00 s and 3,969,044 bytes to 33.000 s and 2,910,644 bytes each (under 3 MB), rebuilt, re-uploaded and given new ids. `pack_open_loop` stays 30.000 s and is rebuilt at the same music loudness. The six zone lane loops are unchanged.
- All 13 v1 effects and 6 hatch sounds are rebuilt as real generated sound at one loudness (RMS -20 dBFS, peaks at or under -1 dBFS) and re-uploaded with new ids. The 11 kept v2 effects get a per-cue playback gain so every effect lands at -20 dBFS (hatch_Burst at -21.3 dBFS because its peak cap stops it there). Spread before: 9.8 dB; after: at most 1.3 dB.
- The old free Creator Store `RebirthSound` id (`12222253`, not on the allow list) is removed so a rebirth plays one stinger, not two.
- SETTINGS has three volume sliders: Music, Effects and Ambience (the treadmill belt loop and hatch hum loop, no voice). Each saves per player in player data, with old saves migrating their one old volume into all three. Mute-all is unchanged and never changes speed, income or SLOW MODE.
- Zone music crossfades over 1.5 s: the old loop fades out while the new one fades in, from the current volume (no click), and the old loop pauses at zero so coming back to a lane resumes it in place (no restart).
- New test file `devtools/tests/audiov45_tests.luau` (16 tests); other tests updated for the new ids, fields and widgets. No economy, timing, layout, HUD look, model, movement, SLOW MODE or 0.44.0 performance budget changed. No new paid item; the experience is not made public.

## 0.44.0 (Roblox v44)

- Performance guard pass: measured the place and set budgets per category (parts, draw calls, textures, lights, particle emitters, scripts with per-frame work). Full numbers before and after are in `docs/PERF_V44.md`. Rendered parts drop from 3,045 to 2,911 (saved Workspace parts 2,152 to 2,018) and unconditional per-frame scripts drop from 11 to 7. No economy, timing, layout, gate position, HUD look, unit or guardian model, zone identity, rig or animation id changed.
- Zone decorative ring segments merged into half as many parts (134 parts cut: pedestal dais rings 16 to 8, guardian nest rings 16 to 8, Print House lamp rings 10 to 5, Archive Tower halo 36 to 18), keeping the ring radius, height and colours.
- Per-zone caps for lights and motes: at most 1 light and 4 emitters per zone, hatch motes rate 10 to 8 per second, ambient breeze capped at 2 motes per second. Audio music polling, ambient breeze, treadmill visuals and hatch prompt pose now use throttled timers instead of per-frame connections. Feel pass camera connection leak and empty VFX folder trimmed; SLOW MODE maintenance scan runs every 2 s and skips when the camera is still.
- SETTINGS has a new FPS METER toggle (off by default): when on it shows frames per second and the current mode (FULL or SLOW MODE), updated about once a second.
- Auto SLOW MODE hint: if the frame rate stays under 24 FPS for about ten seconds, one HUD-style banner offers TURN ON SLOW MODE or NO THANKS. It shows at most once per session and never again after the player answers. SLOW MODE is still a graphics-only toggle and never changes walk speed.
- Startup guard logs and skips a missing model or GUI object instead of erroring (`PerfStartupGuard` and `ZoneArtServer`), and a new test checks that every unit, guardian, prop kit and zone prop id referenced by code exists in the place.
- New tests: `devtools/tests/perfv44_tests.luau` (18 tests). No new paid item; the experience is not made public.

## 0.43.0 (Roblox v43)

- Zone detail pass: each of the six lanes now has its own identity. Newsstand Alley is Awning Street (orange and sunny yellow runners, orange cross bands, newspaper crate stacks, orange bins, sunny planters). Bookstore Row is Crosswalk Hall (white crosswalk stripes, cyan center runner, cyan reading benches, bookshop planters, crate stacks). Print House is Print Floor (lime and coral registration plates, lime center runner, paper ream crate stacks, PRINT HOUSE notice boards, lime bins). Webtoon Studio is Carpet Gallery (violet carpet with gold borders, violet studio lamp posts, violet gallery benches, gold-rim planters). Archive Tower is Flagstone Terraces (alternating dark and teal flagstones, teal terrace planters, teal stone benches, teal archive bins). Finale Spire is Rift Walk (dark obsidian strip with crimson rune bars, crimson rift lamp posts, red shadow bins, FINALE SPIRE warning boards). Each zone adds 3 pairs of existing repeat props, 9 to 12 flat ground and wall treatment parts, two Neon accent lines and one zone light; full table and part counts in `docs/ZONE_DETAIL.md`.
- Each zone stays under the 280-part zone budget (p1 219, p2 219, p3 247, p4 244, p5 268, p6 233). No new models, no layout, gate, lane width or z-height change, no economy or timing change, no new paid item and the experience is not made public. Zone signs and the two new notice boards show plain text only.
- SLOW MODE now hides every small decorative zone prop at any distance: the 18 old bin / bench / planter anchors and all 36 new repeat props (54 keys). Landmarks, zone signs, ground and wall treatment and the zone light stay.
- Tower Warden (g5) model fix: the tower shaft is 2.60 studs pre-scale wide (was 1.82) with three teal bands, a wider pointed roof and the same teal beacon, and the head crown is lowered and shrunk from six blocks to four, so g5 reads as a wide tower from 60 studs instead of a thin spire above its own head. Same R15 rig, same 1.9 scale, same 10.37-stud height, same animations, 4,422 triangles under the 6,000 cap; the old model stays as the legacy R15 fallback.
- Zone detail mock renders and the g5 before/after pair: `promo/zones_v2/`.

## 0.42.0 (Roblox v42)

- Feel pass: the screen and the sound now tell you what happens before the toast text. Ten moments get a plain-UI HUD edge pulse, a short capped camera shake, a warning banner in the dark glass look and the uploaded VFX ids. Full spec in `docs/FEEL.md`.
- Guardian: `GUARDIAN SPOTTED` when a guardian wakes (red edge pulse, smoke puff at the guardian, `guardian_alarm` + `guardian_growl`), `CHASE! RUN HOME` when it starts chasing (`whoosh`), `TOO CLOSE!` once per chase when it gets within 8 studs (silent, no dedicated sound), and `CAUGHT! CARD LOST` / `CAUGHT! PACK RETURNED` on a catch (`card_lost`).
- Hatch: `HATCH STARTED · 30s` when you place a card (`pack_land`), `HATCHED! · <card name>` when a Common hatch lands, and `<RARITY> HATCH! · <card name>` with a rarity flash and a `hatch_burst_2` burst for Rare, Epic, Legendary and Mythic (the existing `hatch_rare`, `hatch_epic`, `hatch_legendary`, `mythic_victory` stingers and hatch kit burst).
- Gate, rebirth and pack: `ZONE OPEN · <zone>` with a `gate_flash` curtain (`zone_gate_open`), `REBIRTH · x<multiplier>` with a `ripple_ring` pulse (`rebirth`), and `PACK OPENED` / `<RARITY> PACK!` with a `card_shine` sheen on Rare or better (`pack_open_loop` + `ui_open`).
- Camera shake is capped at 4.0 degrees and 0.35 seconds per event and 8.0 degrees in any rolling second. One banner, one edge pulse, one tint and one shake run at a time, and each moment fires once per event.
- SLOW MODE turns off camera shake, particle emitters, beams, screen tint and the sheen, and keeps one flash per event (the HUD edge pulse) plus the banner. Walk speed is unchanged.
- No economy, timing (hatch 1:22, gates z2 7:12, z3 11:42, z4 14:34, z5 18:53, z6 21:28), map, rig, model or animation change. No new paid item; the experience is not made public.
- Moment mock renders: `promo/feel/`.

## 0.41.0 (Roblox v41)

- Guardian silhouette pack: all six zone guardians now have their own body, head treatment and one huge readable back shape instead of reading as one big generic body. Newsstand Golem flares two giant newspaper pages, Hallway Tyrant bolts a tall school locker slab off its right shoulder, Courier Cyclone wears a giant lime-rimmed monowheel ring, Midnight Regent arches a violet crescent moon halo over its shoulders, Tower Warden carries a pointed stone spire with a teal beacon, and Shadow Gatekeeper spreads wide jagged shadow wings. Full silhouette spec in `docs/GUARDIAN_MODELS.md`.
- Each guardian is a standard Roblox R15 rig at its own uniform scale: 1.9x to 2.1x the 5.46-stud unit height (10.37 to 11.46 studs), and 11.9 to 13.2 studs to the top of its huge shape. Joint names, R15 proportions, feet at y = 0 and the roam path footprints are unchanged, so chases work the same. All six stay under the 6,000-triangle guardian budget (range 3,996 to 5,300); units stay under 3,000.
- The locked zone accents stay the same and run through the new shape and glow: #FF8A2B Newsstand Golem, #00D4FF Hallway Tyrant, #C8F53A Courier Cyclone, #5B33D6 Midnight Regent, #14C7B0 Tower Warden, #F0384B Shadow Gatekeeper. Real manhwa titles stay plain text only.
- Roar and chase read: no new animation uploads. Each guardian picks from the existing clips (guardian_roar 90714723852628, guardian_carry 126810751240787, run_fast 101417677827103) with its own playback speed: roar 0.78 to 1.35, chase 0.90 to 1.16, carry 0.88 to 1.20. Ground chase speed, Overdrive and paths are unchanged.
- Swapped in through one mapping file, `guardians/guardian_map.json`, read by `devtools/guardians/apply_guardians_v41.luau`. The 0.40.0 R15 guardians stay as the legacy R15 fallback and the old custom rigs stay as the second fallback. No gameplay, economy, map, sound or GUI change. No new paid item; the experience is not made public.
- Review renders: `promo/guardians_v2/contact_sheet_390.png` (all six at 390x390) and `promo/guardians_v2/scale_vs_unit.png` (all six beside one unit at true scale).

## 0.40.0 (Roblox v40)

- Unit models pack: all 55 playable cards now use their own R15 character silhouette instead of one body with a colour swap. Three base bodies (small 17, medium 25, heavy 13) cover the pack; 13 head shapes (cap, bun, ears, hood, spikes, twintails, halo, top hat, helm, crown, horns, wizard hat, half mask) and 19 readable props (giant paintbrush, glowing tome, backpack, camera, lantern, fan, orb, gauntlet, war hammer, spear, orb staff, scythe, banner, katana, greatsword, microphone, shield, tablet, go board) make every unit different at phone size. Every (body, head, prop) triple is unique. Full silhouette spec in `docs/UNIT_MODELS.md`.
- The locked tier accent colour runs through every head shape, body band and prop: #8E98A6 Common, #4A8BE0 Rare, #9B5CF0 Epic, #F2B93B Legendary, #E0362F Mythic, with the same hex on the glow material.
- The rig did not change. Every unit is a standard Roblox R15 rig: 16 R15 parts, 15 canonical Motor6D joints, Humanoid RigType R15, Animator, and the official R15 clips idle 507766666, walk 507777826, run 507767714. Height 5.4572 studs, HipHeight 2.1924, feet at y = 0, same ground footprint, so collisions and plot layout do not shift.
- Triangle budget kept: every unit is at most 3,000 triangles (range 2,878 to 3,000, measured on the built models; seam-locked polycut keeps the joint seams unmoved).
- Swapped in through one mapping file, `units/unit_map.json`: the 0.39.0 models stay as the legacy R15 fallback and the old custom rigs stay as the second fallback. No gameplay, economy, map, sound or GUI change. No new paid item; the experience is not made public.
- Review renders: `promo/units_v3/contact_sheet_390.png` (all 55 units at 390x390) and `promo/units_v3/units_panel_mock.png` (UNITS panel mock at phone size, 390x844 at 2x).

## 0.39.0 (Roblox v39)

- HUD look pass: every screen now uses the System Window style (see `docs/HUD_LOOK.md`). Panels, cards, rows and buttons use dark navy glass (#0a1932 to #051428), a thin cyan light edge (#00d4ff), sharp 3 px corners with small cyan corner ticks, and a faint cyan scanline inside panels. The 12-18 px rounded cards and drop shadows are gone.
- Five button and card states with one accent colour each: normal (cyan), hovered (brighter navy and full cyan edge), active (blue fill #1e90ff), disabled (slate), rare (purple #a855f7). Danger buttons and warnings stay red (#ff465a). All colours come from `GuiTheme.Look`; panels, buttons, bars and labels read them through the shared helpers, so the HUD bar, pack opening, hatch popup, UNITS panel and unit detail, upgrade board, helpers, rebirth altar, settings, toasts and goal card all pick up the new look.
- SLOW MODE stays the low-graphics toggle: it hides the inner scanlines while keeping the edges and ticks. No blur, no new images, no per-frame tween on buttons.
- Phone and tablet type sizes are in `GuiTheme.Type`; the panel title uses the tablet size on wide screens. Layout numbers, gameplay numbers, rigs, animations, models and the map are unchanged.
- New screenshots of every screen at 844x390 and 640x360 are in `promo/hudv2/`.

## 0.38.0 (Roblox v38)

- Phone polish for small phones (640x360 up to 844x390 landscape, and 320x568 portrait). On small landscape phones the six action buttons stay one row of six in a left column, the HUD ends above the jump button and left thumbstick area, and the movement buttons (SPRINT, SLIDE, DODGE) sit below PULL/TRAIN. The hatch ring, both hatch hints and the toast stay clear of the HUD, the raw buttons and the jump button. Panels still clear the jump button. Prompts now draw behind the HUD (DisplayOrder 18, HUD 20).
- Hidden HUD rows (FRIEND BOOST, x2, timers, tools) got 12 px labels and 44 px touch targets so they are safe if turned on later. The first-goal card steps out of the way while a hatch prompt is showing.
- SETTINGS: the GAME VERSION caption, version value (from `GameConfig.Version`) and game link now stack on separate lines, so they never wrap over each other or run off a narrow phone panel.
- Saves: a card in your hand now survives leaving and rejoining; leaving while a hatch is running pays out the hatched unit; two sessions of the same player on one server can no longer write over each other (per-session lock id); a save skipped by the low-budget guard is retried after 30 s instead of dropped; a failed load still refuses to overwrite a good save. Treadmill level and hatched units round-trip through the save schema.
- No economy, rig, animation, model or map change. No new paid items.

## 0.37.0 (Roblox v37)

- Launch kit build. SETTINGS now shows the game version and the game link string next to it, both read from `GameConfig`, so the build shows which version is live. No gameplay, map, rig, animation, model, economy or other GUI changes.
- New launch kit docs: `docs/LAUNCH_KIT.md` (Creator Dashboard steps), `docs/LAUNCH_DAY.md` (first hours, first 48 hours, first week) and the picked icon and 7 thumbnails in `launch/`.

## 0.36.0 (Roblox v36)

- Release-candidate fixes. No new features, art, sounds or GUI looks, and the game rules are the same.
- Join and leave: a player who leaves while their save is loading is now ignored cleanly. A unit list that is already full (200 units) no longer gets a free rank-up or an unsaved unit model when you hatch. The hatch now finishes smoothly on weak phones.
- Saves: a failed save, a bad saved record or a default profile can never wipe a player's data. A rejoin in the middle of a save keeps the older good data, and the session lock releases when a player leaves mid-save.
- Phone: panels no longer reach under the jump button on the first join, first taps on HUD buttons and unit tiles register every time, and the hatch place hint works right away on a slow phone. Treadmill prompts bind when their plot loads late.
- Performance: far treadmills, the ambient breeze, movement attributes and VFX emitters now do much less work every frame. Unit walk steps run at 20 Hz on the server.

## 0.35.0 (Roblox v35)

- A new short first-run guide shows on your first join only: four small steps (walk to a zone lane, hold PULL on a card pack, carry the card to your plot, tap your plot). It shows one step at a time with a thin arrow at the target, a step list and a SKIP button. Steps move on only when you do the action. SETTINGS has a "Show help again" button to replay it.
- A small goal card sits in the HUD: "Hatch your first unit", then "Reach 1,000 Speed to rebirth", with a progress bar. It hides itself after both goals are done.
- Empty screens now tell you what to do next: an empty UNITS list, 0 Speed on the SPEED panel and no helper yet each show one short plain sentence.
- First-session funnel events are recorded on the server in a capped local table per player: join, guide_step, guide_done, first_pull, first_hatch, first_unit_placed, first_rebirth and session_end with the session time. `devtools/funnel_report.mjs` reads a saved log file and prints counts and drop-off between steps. No external web calls and no third-party analytics.

## 0.34.0 (Roblox v34)

- Every character is now low-poly: all 55 units and 6 guardians have new models at or under 3,000 triangles each (about 181,700 triangles in total, 78.4% fewer than the full-detail models). Joint seams, material names, colours, R15 parts and the official idle/walk/run clips stay the same. If a new model fails to load, the game falls back to the previous full-detail model and then the old custom rig.

## 0.33.0 (Roblox v33)

- SLOW MODE is now a low-graphics toggle for weak phones. It never changes walk speed. When on it lowers the graphics quality level, turns off GlobalShadows, shortens shadow and render distance, turns off or thins wind streaks, particles and trails, hides far zone props and landmarks, caps animated unit rigs around the player, and stops off-screen particle spawners, sounds and zone music. The setting is saved per player and comes back on when you rejoin. SETTINGS now has a small plain label: "SLOW MODE - less graphics, same speed". On a good phone, leaving it off changes nothing.
- The Editor price on the helper stand board now reads the live GameConfig numbers (Editor $13,000, +$48/s), the same as the helper stand and the prompt. No hardcoded prices.
- Phone layout: every label has a 12 px minimum, buttons are at least 44 px to tap, the toast sits above PULL/TRAIN, the hatch ring and both hatch hints stay inside the safe area and clear the HUD and tap buttons, longer panel notes and card names wrap in taller rows, and world signs (upgrade board, altar, helper stand, gate labels) are narrower for small phones.

## 0.32.0 (Roblox v32)

- The six zone landmarks and the zone props are in: a landmark at the far end of each lane (the p6 portal glows and pulses), a zone sign at each lane entry with its manhwa title, the safe zone emblem at the base entrance, a crate stack and sandwich board by the market stalls, and a bin, bench and planter in every zone. Nothing blocks a lane, gate, plot entrance or guardian path.
- Nine new R15 character animations: units bounce when they walk, sprint when they run, breathe and look around while idle, celebrate after a Rare or better hatch, carry a card in both hands and tug when pulling a buried card; the guardian roars when it wakes, sprints in the chase and carries your card home in its heavy walk. Roblox's stock clips stay as the backup.
- 29 rebuilt unit models and 3 rebuilt guardian models are in, with the old models kept as the first fallback.
- Every zone now plays its own music loop, and new stingers play on Rare, Epic, Legendary and Mythic hatches, upgrades, rebirth, the guardian wake roar and zone gates.
- The rebirth altar now says 1,000 Speed, and the Studio Assistants prompt text is no longer swapped.
- Phone layout: the hatch and treadmill prompts draw above the HUD, panels no longer reach under Roblox's jump button, and the speed +, settings, close and UNITS HIDE / SELL buttons are 44 px or bigger to tap.

## 0.31.0 (Roblox v31)

- The game version now shows in SETTINGS under the gear icon. Releases use the new major.minor.patch label.

## 0.30.0 (Roblox v30)

- The first hour is rebalanced. Card income is now 1 / 1.5 / 3 / 7 / 15 coins per second by rarity, treadmill levels cost more and give Speed along a steadier curve, and the first rebirth now needs 1,000 Speed.
- Upgrades now stop at the end of their effect: Grip at level 4, Luck at level 8, and Treadmill and Shelf at level 25. Shelf gives +12% card income per level, and each Shelf level costs 1.6 times the one before.
- Editor now costs 13,000 coins and pays +48 coins per second.
- SLOW MODE now works, the unused HUD buttons and timers are hidden, and each zone shows its own manhwa title.

## 0.29.0 (Roblox v29)

- 32 hatched unit and guardian models were rebuilt with fixed details: hair highlights, lip color, round glasses, arm bands, glowing armor and buckle gems.

## 0.28.0 (Roblox v28)

- Each plot treadmill is now a real 3D model with neon tier parts that light up at treadmill level 1, 4 and 8.
- The rebirth altar and the upgrade board are real 3D models; the board screen shows your current upgrade levels and next costs.
- The helper stand is a real manhwa stall with real Intern, Editor and Producer characters, and hired helpers appear as real characters in your plot.
- Six lamp posts and two manhwa stalls now stand beside the plot lane, market lane and avenue.

## 0.27.0 (Roblox v27)

- Every unit and guardian now uses the standard Roblox R15 rig (16 body parts and 15 joints, plus accessories). Guardians stand 7.64 studs tall, 1.4 times the height of a normal R15 character.

## 0.26.0 (Roblox v26)

- Player saves are checked and repaired on load, retried up to 3 times, and protected so two servers cannot overwrite the same save.

## 0.25.0 (Roblox v25)

- Every zone guardian and buried pack now has its own animated 3D model, and the guardian stands 7 studs tall.

## 0.24.0 (Roblox v24)

- The new dark navy and cyan interface fits phones and puts PACK, UNITS, INV, SHOP, INDEX and REBIRTH one tap away.

## 0.23.0 (Roblox v23)

- Music, footsteps, UI clicks, guardian alarms and treadmill sounds are in the game, with sound and volume controls under the gear icon.

## 0.22.0 (Roblox v22)

- Hatched units now use 55 real 3D character models on R15 rigs, each with idle, walk and run animations.

## 0.21.0 (Roblox v21)

- The whole map has a new look with bright lighting, clear paths, restyled plots and a landmark in every zone.

## 0.20.0 (Roblox v20)

- Every plot now has its own treadmill for Speed, and the UNITS panel shows 3D character previews with HIDE and SELL buttons.

## 0.19.0 (Roblox v19)

- Each zone now has a buried card pack you can pull free, carry home and hatch into a unit that walks your plot and earns coins.

## 0.18.0 (Roblox v18)

- Sprinting, sliding, dodging, wall running and double jumping now have wind streaks, trails, dust, sparks and afterimages.

## 0.17.0 (Roblox v17)

- Sprint, slide, dodge, wall running, wall jumping and double jumping join the game.

## 0.15.0 (Roblox v15)

- Rebirth plays a jingle, coin prices show thousands with commas, and helper income gets its own line on the HUD.

## 0.13.0 (Roblox v13)

- The game opens with six zones, five plots, 55 cards, four upgrades, three Studio Assistants and rebirth.
