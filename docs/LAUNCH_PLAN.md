# Launch Plan — Steal a Manhwa Pack (0.33.0 to 1.0.0)

This plan takes the game from **0.33.0 (Roblox v33)** to the public **1.0.0** launch. It is a docs-only plan: it does not edit, apply, save or publish `Place1.rbxl`. Numbers come from `devtools/extracted/ReplicatedStorage.GameConfig.luau`, `CardData.luau`, `HatchMath.luau`, `SaveLogic.luau`, `SlowModeLogic.luau` and `balance/BALANCE.md`. Related docs: [ROBLOX_PLAYBOOK.md](ROBLOX_PLAYBOOK.md), [CHANGELOG.md](CHANGELOG.md), [WIKI.md](WIKI.md), [STORE_PAGE.md](STORE_PAGE.md), [CONTROLS_GUIDE.md](CONTROLS_GUIDE.md), [PERFORMANCE_AUDIT.md](PERFORMANCE_AUDIT.md), [PHONE_LAYOUT.md](PHONE_LAYOUT.md).

## 1. What "1.0.0" means here

`1.0.0` is the public launch release. The game is ready when a new player on a phone can do all of these and see the right result:

**The full loop**

1. **Steal a buried pack.** Hold PULL for 2.5 s near a buried pack (7 studs). A card lands in the hand and the guardian wakes after 1 s.
2. **Carry it home.** Carry slow is 20% until Grip is bought. A guardian catches within 3.5 studs. If caught, the card is lost. Dodge ignores a catch for 0.3 s.
3. **Incubate.** Tap the ground in your own plot. The hatch runs for 30 s inside the plot; leaving cancels it.
4. **Hatch.** The card bursts and becomes a unit that walks the plot. The unit earns coins every second: card income x rank multiplier x rebirth multiplier.
5. **Unit earns.** The coin total goes up every second. Coins and income match the WIKI table.
6. **Speed gates.** Speed opens zones 2 to 6 at 100 / 200 / 300 / 400 / 500. Speed does not change walk speed.
7. **Rebirth.** At 1,000 Speed the Rebirth Altar works. It needs a confirm tap. It resets Speed, coins and upgrades, keeps cards, units, treadmill level and helper, and adds +25% income (additive).

**Six zones**

Zone 1 Newsstand Alley (0), Zone 2 Bookstore Row (100), Zone 3 Print House (200), Zone 4 Webtoon Studio (300), Zone 5 Archive Tower (400), Zone 6 Finale Spire (500). Each zone has a pack stand, a buried pack, a guardian and its plain-text manhwa title. A gate stops the player when Speed is too low. A gate opens when Speed is high enough.

**Saves across rejoin**

A player who leaves and rejoins gets the same coins, Speed, rebirths, cards, upgrades, helper, carried packs, plot, units, treadmill level and SLOW MODE setting. Save data uses DataStore `ManhwaPackPlayers_v1`, key `u_<UserId>`. It autosaves every 60 s, retries 3 times (1 s, 2 s), uses a 180 s session lock, and saves on leave and on server close.

**Phone controls**

On a 390x844 phone and a 320x568 phone: move stick, jump, SPRINT, SLIDE, DODGE, PULL and TRAIN all work. Labels are at least 12 px. Tap targets are at least 44 px. No panel or prompt sits under the jump button. The toast does not cover PULL or TRAIN.

**Slow mode**

SLOW MODE is a graphics-only toggle in SETTINGS with the label "SLOW MODE - less graphics, same speed". It lowers graphics, turns off shadows and particles, hides far props and sounds, and keeps 6 animated unit rigs. It never changes walk speed. The setting is saved and comes back on after rejoin. Leaving it off changes nothing on a good phone.

**No blocking bugs**

- No error that stops a player from joining, moving, stealing, hatching, earning, buying or rebirthing.
- No lost save on rejoin.
- No gate that opens early or stays locked at the right Speed.
- No way to keep a unit without the 30 s hatch finishing.
- `cd devtools && ./verify.sh` ends with `OVERALL: PASS`.

## 2. Release ladder: 0.33.0 to 1.0.0

The number rule (see [AGENTS.md](../AGENTS.md)): the middle number goes up for anything new, the last only for fixes, and `1.0.0` is the launch. Work is either **in game** (code, place, docs; agent chat owns and verifies) or **outside game** (game page, icon, thumbnail, questionnaire, clips, post; Azm).

| Version | In or out | What goes in it | Who does it |
| --- | --- | --- | --- |
| `0.33.0` | baseline | Current published build. Graphics-only SLOW MODE, live Editor price, phone layout fixes, six zones, 55 cards, saves. | Done (Roblox v33). |
| `0.33.1` | in game, docs only | This launch plan, the doc link check, and the stale-doc fixes listed in section 4. No place change, no publish. | Agent chat. |
| `0.34.0` | in game | Phone performance and join-time fixes from [PERFORMANCE_AUDIT.md](PERFORMANCE_AUDIT.md): cap live 3D previews in the UNITS panel, stop loading every preview at join, cache unit/guardian/prop templates, lower streaming radius to 400-512. Run `verify.sh` and publish after Azm's yes. | Agent chat builds and verifies; Azm gives the yes and publishes. |
| `0.35.0` | in game | First-session help and analytics from [PLAYBOOK_GAPS.md](PLAYBOOK_GAPS.md): server-side one-time funnel events (join, first hatch done, zone 2 gate, first purchase), a short first-plot hint. Run `verify.sh` and publish after Azm's yes. | Agent chat builds and verifies; Azm gives the yes and publishes. |
| `0.36.0` | in game | Release candidate. Fix every bug Azm finds in the real-phone playtest (section 5). Set the version label, changelog, SETTINGS label and docs to match. Save the build with `node publish.mjs --saved` first. | Agent chat fixes and verifies; Azm playtests and approves. |
| `0.37.0` | outside game | Launch kit, no game build change: game page text, icon, thumbnail, genre, devices, age/experience questionnaire, social clips, launch post. Use the files in `promo/set2/`, `promo/shorts/` and `promo/trailer/` and the uploaded asset ids in `promo/asset_ids.json`. | Azm in the Creator Dashboard and social apps. |
| `0.85.0` | in game, docs and tests | Heavy Idle and Walk: upload ANIM_V81 stage 1 unit clips `idle_heavy_v81` (asset 95335671051802) and `walk_heavy_v81` (asset 94184246698900) to group 5809182, map idle and walk on all 55 units through `AnimCatalog` with the Animator loader and stock R15 fallback, keep 2,979 / 3,000 parts and 2,990 / 3,000 proxies; published Roblox v80. | Agent chat applies and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.84.0` | in game, docs and tests | Economy Stations: apply the Economy Stations Look Pass (STATIONS_V80) to 8 station families (17 placements): 78 new parts, 78 removed, 35 edited in place, 31 attrs, 3 new containers; part-neutral (Workspace 2,086, total 2,979 / 3,000, proxies 2,990 / 3,000, was 2,992); `StationsV80 = "0.80.0"` marker; `PropReplaced = true` on swapped station models; published Roblox v79. | Agent chat applies and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.83.0` | in game, docs and tests | Zone Dressing: apply the Zone Sections Dressing Pass V80 (72 props: 36 new Part props, 24 reskinned `ZoneAtmos` hosts as 12 curb lanterns and 12 lane glyph plates, 12 wall banner Textures; 13 existing textures, 0 new asset ids); Workspace parts 2,050 -> 2,086, total 2,979 / 3,000, perfv44 2,980; draw-call proxies 2,992 / 3,000, perfv44 2,993; `PerfLogic` budget 2,950 -> 3,000; pins moved in `terrain_v78_tests`, `perfv44_tests` and `devtools/perfv44/PerfLogic.luau`; published Roblox v78. | Agent chat applies and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.82.0` | in game, docs and tests | Model Scale Pass: apply SCALE_V80 (32 changes, 9 model types, 28 placed instances): helpers to R15 height 5.4572 (intern x1.18622, editor x1.09155, producer x1.05986), treadmill/altar/stall x1.6, zone-art benches x1.26904 (2.50 tall), static benches x1.66667 and bins x1.6; PropServer plate, altar sign and guide spot anchors; `ReplicatedStorage.ScaleV80` module and `ZoneArtServer.placeEntry` hook; 51/51 checker, 44 tests; no BasePart added (2,051 parts, 2,944 / 3,000), instances 3,919 -> 3,920; published Roblox v77. | Agent chat applies and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.81.0` | in game, docs and tests | UI Text and Voice: apply the UI Text V80 pass (136 edits, marker `UiTextV80=0.79.0`), switch headings/labels to Montserrat SemiBold and body/hints to Montserrat Medium including world labels, drop `string.upper` on panel titles, new number/rate/multiplier/time formatters, top-bar helper line `+$30/s · 1 assistant`, raw touch labels Pull/Train/Sprint/Slide/Dodge with cleared glyphs, a `Hold` ring label and a 13 px floor, pack-info Zone/Cards/Chance per card rows, assistant board prices matching GameConfig and gate 1 `Open to all`; published Roblox v76. | Agent chat applies and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.80.0` | in game, docs and tests | World Merge: Terrain Ground Pass (120 textured ground parts, 17 textures from `terrain_v78/textures/asset_ids.json`, 140 old ground parts removed, 53 hub parts restyled), Safe Zone and Plots Pass (58 decorative ring parts removed, 74 new parts, 17 navy glass signs) and Lighting and Atmosphere Pass (blue hour safe-zone profile, 28 ZoneAtmos glow hosts off at rest, `AtmosCatalog` and `AtmosClient`, zone lights 1.0); saved Workspace 2,051, total 2,944 / 3,000, draw-call proxies 2,933 / 3,000; publishes Roblox v74. | Agent chat applies and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.79.0` | in game, docs and tests | Movement and Dash Pass: 50-stud dash over 0.50 s (launch/cruise/slide-out, one air use, 1.2 s cooldown, 0.3 s i-frames), real acceleration 64 and friction 48, air control 28 and drag 6, momentum slide, 2-stud step-up, 0.14 s jump buffer with 0.12 s coyote, tightened wall run (1.0 s, dot 0.30, 0.25 s cooldown), landing squash and dip, sprint lean, dash FOV 92, dash trail/dust and allowed whoosh/land sounds; normal anti-teleport 42 studs/s with dash-only 150 studs/s inside the server-stamped 0.85 s window; numbers in `docs/MOVEMENT_V79.md`; publishes Roblox v72. | Agent chat builds and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.78.0` | in game, docs and tests | Guardian Accessories Pass: all 6 guardians (g1..g6) on standard R15 body (192 tris) plus welded accessories under 3,000 accessory tris each; gate extended to all 61 characters with negative test; renders and contact sheets in `promo/guardsacc_v78/`; publishes Roblox v71. | Agent chat builds and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.77.0` | in game, docs and tests | R15 Accessories Packs 2 to 6: convert the remaining 46 units (p2-p6) to standard R15 body plus accessory-only hair, clothes, face and extras welded to R15 parts, all 55 units converted; highest accessory count 2,984/3,000 (p4-09); extend `devtools/r15acc76/check_accessories_v76.mjs` to all 55 units and clips celebrate/carry_card/struggle_pull, `devtools/tests/r15acc_v76_negative_test.mjs` to 13 checks; before/after renders and pack contact sheets in `promo/r15acc_v77/`; `docs/R15_ACCESSORIES_V77.md`; version 0.77.0 (Roblox v69); publish Roblox v69. | Done (Roblox v69). |
| `0.76.0` | in game, docs and tests | R15 Base Plus Accessories: p1 Newsstand Pack (p1-01..p1-09) on standard R15 body plus accessory-only hair, clothes, face and extras welded to R15 parts; new `devtools/r15acc76/check_accessories_v76.mjs` gate + `devtools/tests/r15_acc_v76_negative_test.mjs` (10 checks); `docs/R15_ACCESSORIES_V76.md`; version 0.76.0 (Roblox v68); publish Roblox v68. | Done (Roblox v68). |
| `0.75.0` | in game, docs and tests | R15 Rig Audit: every character rig is standard R15 (55 units, 6 guardians, 3 helpers, player setup), removed dormant `ServerStorage.LegacyTemplate` R6 kit, rebuilt HatchServer and HudClient fallback rigs as standard R15, new `devtools/rigv75/check_rigs_v75.mjs` gate check plus `devtools/tests/rig_v75_negative_test.mjs` (8 checks), `docs/RIGS_V75.md`, version 0.75.0 (Roblox v67); publish Roblox v67. | Done (Roblox v67). |
| `0.74.0` | in game, docs and tests | Fair Play Follow-up: close the three open 0.68.0 items in `Place1.rbxl` (`devtools/fairplayv74/apply_fairplayv74.luau`): server-side anti-teleport check in the shared Heartbeat using `MovementMath` movement budget (+42 studs/s cap, 1.5 s lag credit, 6 stud snap-back), `UpdateAsync` + `SocialLogic.mergeStoreValue` max merge for the ordered leaderboard store, and `DailyLogic` monotonic day + 10 s skew window for the daily reset; new `devtools/tests/fairplayv74_tests.luau` (11 tests, 10 failing-first), `docs/FAIRPLAY_V74.md`, version 0.74.0 (Roblox v66); publish Roblox v66. | Done (Roblox v66). |
| `0.73.0` | in game, docs and tests | Zone Music Loop Pass: six new seamless stereo zone music loops, one per zone, matched to each zone accent (p1 `#FF8A2B`, p2 `#00D4FF`, p3 `#C8F53A`, p4 `#5B33D6`, p5 `#14C7B0`, p6 `#F0384B`), 60-90 s, 44.1 kHz OGG Vorbis, all at -18.0 LUFS and under -1.5 dBFS peak (`audio/gen_music_v73.py`, outputs `audio/v73/`, manifest `audio/asset_ids_v73.json`); uploaded with `audio/upload_music_v73.py` (all six Approved); wired in `Place1.rbxl` through `devtools/musicv73/apply_musicv73.luau --apply`: one Sound per zone under SoundService, 1.5 s crossfade, only one track playing, pause when the window is not focused, mute and Music volume control music, SLOW MODE safe; new `devtools/tests/musicv73_tests.luau` (11 tests) and `docs/MUSIC_V73.md`; publish Roblox v65. | Done (Roblox v65). |
| `0.72.0` | in game, docs and tests | Promo Refresh (art and docs only; live build stays 0.71.0, Roblox v64): new `promo/look_v72/` full 16-screen look set at 640x360, 844x390 and 1080x1920 with live prices and odds (`devtools/layout/look_v72.py`, 128 PNGs, 3 contact sheets, 0 faults), new `promo/hudv2/v72/` HUD set (`devtools/layout/render_v72.py`, 128 renders, 0 faults), thumb 05 redrawn with `NEXT $170  +31 SPEED`, trailer v3 and clip 4 re-encoded with live numbers, price sweep extended to the new outputs. | Done (art only; live build 0.71.0). |
| `0.71.0` | in game, docs and tests | Price Consistency Sweep: add `devtools/pricesweep71/live_numbers.luau` (reads the live prices, odds, treadmill curve and label strings straight out of `Place1.rbxl`), `devtools/pricesweep71/check_prices.mjs` (86 checks: place scripts and label outputs, docs, promo text, refsheet manifests, propkit spec, `asset_ids.json`), `devtools/tests/price_sweep_negative_test.mjs` (12 checks: a wrong label, place price, doc line, caption, manifest or asset id must fail) and `docs/PRICE_SWEEP_V71.md`; fix every superseded 0.69.0 number shown in docs, promo captions, refsheets and the Producer prop spec, and the stale comments in `TrailsLogic`, `SummonsLogic` and `GameConfig` (`devtools/pricesweep71/apply_pricesweep71.luau`); no price, odds or look change; new `price-sweep` check in `devtools/verify.mjs`; publish Roblox v64. | Done (Roblox v64). |
| `0.70.0` | in game, docs and tests | Late Game Pacing and Content Ceiling: extend `devtools/pacing_sim.mjs` from the first rebirth to the whole game on live numbers (`devtools/pacing_v70/numbers.luau`, 40 seeds, 4-active-hour first day, 48-hour cap, gates/trails/summons/helpers/treadmill/50 units/55th unit/leftover coins, active and patient); write `docs/PACING_V70.md` with the target line, the goal table and before/after numbers; stretch trail, summon and Producer prices, deepen treadmill levels 25 -> 35 and raise p1..p5 buried odds; add `devtools/tests/pacingv70_tests.luau`, `devtools/tests/pacing_v70_test.mjs` and the `pacing-gate` check; publish as Roblox v63. | Agent chat builds and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.69.0` | in game, docs and tests | Save Soak and Rejoin Test: add `devtools/soakv69/soak_v69.luau` (400 seeded sessions on the real save/load modules with all 17 action types, early leaves, crashes, blocked loads and midnight rollovers; every save and load checked for lost fields, type changes, duplication, negative coins/Speed, 200 carried and unit caps, treadmill/helper/rebirth drops, summon cooldowns and the once-per-day claim); add `devtools/tests/savev69_tests.luau` (schema guard + 0.61.0-save test + soak mirror pins) and `devtools/tests/save_soak_negative_test.mjs` (11 fault injections); fix `GameLogic.sanitizeData` (stale second save builder that dropped `daily`, `guided`, `carriedCard` and the carried cap) to delegate to `SaveLogic.sanitize`; add the named `save-soak` gate check (40 sessions); write `docs/SAVE_SOAK_V69.md`; publish as Roblox v62. | Agent chat builds and publishes; Azm phone playtest and dashboard steps in LAUNCH_DAY.md. |
| `0.68.0` | in game, docs and tests | Exploit and Fair Play Audit: audit all 21 remotes, prompts, attributes and saved fields into `docs/FAIRPLAY_V68.md` (who sets it now, does the server trust the client, worst case), close the five remaining server-authority holes (summon 60 s cooldown saved across rejoin, Rebirth Altar reach, treadmill upgrade reach + prompt NetGuard, Helper ring reach, pack-take prompt NetGuard) with failing-first `devtools/tests/fairplayv68_tests.luau` (15 tests: 6 failing-first, 9 guards), keep the `perf-budget` gate passing, publish as Roblox v61, refresh docs, run `verify.sh` and sync by whitelist. | Done (Roblox v61). |
| `0.67.0` | in game, docs and tests | Phone Performance Recheck v59: measure the live 0.65.0 build headlessly from `Place1.rbxl` into `docs/PERF_V67.md` next to the 0.44.0 numbers (instances, parts, MeshParts, SurfaceGui/BillboardGui, unique assets, 32-stud part density by zone, per-frame hooks, ViewportFrames, emitters, traffic at 1 and 8 players); cut `TreadmillServer` (60 Hz Heartbeat -> 20 Hz timer, 6 attributes/frame -> 2 at 10 Hz: 360 -> 20 writes/s, 8-player per-player bytes 69,164 -> 3,884 B/s) and the `GameServer` helper bob (Heartbeat -> 20 Hz timer: unconditional per-frame hooks 7 -> 5) with failing-first `devtools/tests/perfv67_tests.luau`; add the `perf-budget` gate (`devtools/perfv67/check_budget.mjs` + `budget.json`, caps parts 3,000 / draw calls 3,000 / per-frame loops 5 / per-player bytes) with the over-budget negative test `tests/perf_budget_negative_test.mjs`; publish as Roblox v60; refresh docs; run `verify.sh` and sync by whitelist. | Done (Roblox v60). |
| `0.66.0` | outside game, art and docs only | Full Screen Re-Check v59: add `devtools/layout/look_v66.py` and re-render the same 16-screen set as the 0.64.0 proof against the live 0.65.0 HUD at 640x360, 844x390 and 1080x1920 into `promo/look_v66/` with 3 labelled contact sheets, `index.md`, `README.md` and `report.txt`; 0 layout faults (0.64.0 had 64), 11 label-box squeezes noted separately; refresh the launch docs and add the v66 section to `docs/PHONE_LAYOUT.md`; no place change, no publish (live build stays 0.65.0, Roblox v59); run `verify.sh` and sync by whitelist. | Done (Roblox v59 kept). |
| `0.65.0` | in game, docs and tests | Units Grid and Welcome Back Faults: fix the five real HUD layout faults from `promo/look_v64/report.txt` in `Place1.rbxl` (`devtools/unitsv65/`): UNITS grid cells and columns from the live raw view width, raw-pixel `panelTouch` floor for the UNITS tile and detail buttons and the SETTINGS MuteToggle, UNITS detail page laid out from the live raw card size (compact one-row strip at 640x360 and 844x390), daily WELCOME BACK card grown so the line box clears CONTINUE; failing-first tests in `devtools/tests/unitsv65_tests.luau`; re-render the four fixed screens at 640x360, 844x390 and 1080x1920 into `promo/look_v65/` (0 layout faults); publish as Roblox v59. | Done (Roblox v59). |
| `0.64.0` | outside game, art and docs only | Live Look Proof and Launch Packet v58: add `devtools/layout/look_v64.py`, `look_v64_screens.py` (on `dump_v63.luau` + `render_v63.py`) and draw every HUD screen at 640x360, 844x390 and 1080x1920 into `promo/look_v64/` with 3 labelled contact sheets, `index.md`, `README.md` and `report.txt`; record five real HUD faults for the next code stage (UNITS grid edge and 33 px buttons, UNITS detail overflow, SETTINGS MuteToggle 42 px, daily WELCOME BACK line under CONTINUE); refresh the launch packet (`docs/LAUNCH_DAY.md`, `docs/LAUNCH_KIT.md`, `docs/CHANGELOG.md`, `docs/PHONE_LAYOUT.md`); no place change, no publish (live build stays 0.63.0, Roblox v58); run `verify.sh` and sync by whitelist. | Done (Roblox v58 kept). |
| `0.63.0` | in game, docs and tests | Cost Label Layout Check: add `devtools/layout/dump_v63.luau` and `devtools/layout/render_v63.py`; render the live HUD at 640x360, 844x390 and 1080x1920 with the 0.62.0 costs, 999,999 coins, a 7-digit balance and a six-digit cost into `promo/hudv2/v63/`; fix the six real layout faults found (panel raw-pixel 44 px touch floor, body bold trail and treadmill cost labels, DAILY progress vs CLAIM boxes, results grid sized from the raw panel width, wrapping trail and summon names) with a failing-first test each; bump `GameConfig.Version` to 0.63.0, update version pins and `docs/PHONE_LAYOUT.md`, run `verify.sh`, publish live as Roblox v58, and sync by whitelist. | Done (Roblox v58). |
| `0.62.0` | in game, docs and tests | Economy Pacing Simulation: add `devtools/pacing_sim.mjs` (plain Node, every assumption as a top constant, 40 seeded runs, patient and fast players, 5 active min every 20 min) and `docs/PACING_V62.md`; fix the three clear pacing flags from the hatch loop by changing `GameConfig.Treadmill.CostBase` 2200 -> 120 and `GameConfig.Treadmill.CostQuad` 1400 -> 50 (L1 170, L2 320, L3 570, 1,060 coins to the first Speed gate, 20,450 to rebirth); bump `GameConfig.Version` to 0.62.0, update docs that quote the old curve or version, update version/number pins, run `verify.sh`, publish live as Roblox v57, and sync by whitelist. | Done (Roblox v57). |
| `0.61.0` | in game, docs and tests | Apply Review Fixes: apply the three 0.60.0 fixes to `Place1.rbxl` (keep `data.carriedCard` until a hatch grants the unit and clear only on a match; block a new pull while a placed card hatches; refuse placement before consuming the hand when the saved unit list is full and return the card if a hatch hits the cap; stop leaderboard read paging at `SocialLogic.MaxRankScan`), delete the staged `devtools/v60/` copy and apply helper, point `review60_tests.luau` at `extracted/`, bump `GameConfig.Version` to 0.61.0, update launch docs and pins, run `verify.sh`, publish live as Roblox v56, and sync by whitelist. | Done (Roblox v56). |
| `0.60.0` | in game, review and staged fixes | Final Code Review: read the live 0.55.0 server/client code, tests and docs end to end; report real bugs in `docs/CODE_REVIEW_V60.md`; add 4 failing-first Lune tests; stage the smallest fixes in `devtools/v60/` with an idempotent dry-run apply script (`v60/apply_v60.luau`). No `Place1.rbxl` edit and no publish; live build stays 0.55.0 (Roblox v55). | Done (review and staged fixes, live build Roblox v55). |
| `0.59.0` | outside game, clips and docs only | Launch Clip Pack: 4 vertical 1080x1920 clips (hook and hatch, steal and chase, GOSU summon, trails and treadmill) and 2 square 1080x1080 clips (hatch, chase), each 12.0-15.0 s and under 12 MB, cut from Trailer v3 with real crops and clean pans, captions and the end-card link and FREE inside the safe area, and audio spliced from the trailer bed at -2.0 dBFS or lower; `promo/clips_v59/README.md` adds 6 post captions and a 3-line launch post. No `Place1.rbxl` edit and no publish. | Done (clips and docs refresh, live build Roblox v55). |
| `0.58.0` | outside game, video and docs only | Trailer v3: a new 30.000 s, 1920x1080, 30 fps H.264/AAC launch trailer at `promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4` plus a 1920x1080 poster at `promo/trailer/out/manhwa_pack_trailer_v3_poster.png`, showing the live 0.55.0 build (hatch, steal, chase, GOSU summon, Solar Streak gates, treadmill Speed ring, DAILY panel, LEADERBOARD board, end card with the real link and FREE) from real renders and real game sounds, with a 120 BPM bed and cuts on the beat. The old 0.37.0 trailer stays untouched; no `Place1.rbxl` edit and no publish. | Done (video and docs refresh, live build Roblox v55). |
| `0.57.0` | outside game, art and docs only | Thumbnail and Icon Art Refresh: render 7 new 1920x1080 thumbnails into `launch/thumbs_v57/` from the existing promo kit, real model stills and the real GuiTheme; check the icon at small size and keep it if it reads; point `docs/LAUNCH_DAY.md` step 8 at the new files in upload order and note the `0.55.0` build tag; update changelog and version pins. No `Place1.rbxl` edit and no publish. | Done (art and docs refresh, live build Roblox v55). |
| `0.56.0` | outside game, docs only | Launch Packet Refresh: rewrite `docs/STORE_PAGE.md` and `docs/LAUNCH_DAY.md` for the live 0.55.0 build; check every number and feature against `GameConfig` and the code; pick the icon and all 7 thumbnails; keep the Public setting OFF and monetization off; update version pins and docs. No `Place1.rbxl` edit and no publish. | Done (docs refresh, live build Roblox v55). |
| `0.55.0` | in game, docs and tests | First Five Minutes and Comeback Hook: the first-run goal card and guide step 4 name the 30 s hatch; a returning player back after a day or more sees one quiet, dismissible WELCOME BACK card with what they already own and one next step (first hatch, next Speed gate, next upgrade saving for, or next helper), never stacking with the daily welcome-back gift card and saved by the existing join/leave time so it does not repeat the same day; no new HUD buttons, currencies or menus; 8 new Lune tests and 10 phone renders in `promo/hudv2/v55/`. | Done (Roblox v55). |
| `0.54.0` | in game, docs and tests | Release Candidate Two clean-up: compact-landscape goal/guide cards moved into the free top gap; rotated treadmill deck check; plot-pad card placement; held pull cancels out of range; 200-pack save cap; save-wipe guard covers carried and daily progress; leave table cleanup; Slow Mode summon burst reads server flag; daily/rebirth/sell/WIKI copy fixes; 42 HUD renders in `promo/hudv2/v54/`. | Done (Roblox v54). |
| `0.53.0` | in game, docs and tests | Summons pass: three coin-only summons reusing uploaded unit models (Teenage Mercenary 5,000, GOSU 60,000, The Breaker 260,000 coins; 0.70.0 prices); SUMMON panel in the navy glass HUD with BUY or OWNED, CALL, and live active/cooldown timer; a called summon is a server-owned NPC for 20 s that pulls one guardian to chase it; 60 s cooldown per summon, one active at a time, leave cleanup, saved `summons = { owned }` with clean old-save load; Slow Mode keeps the rig and caps its particles. | Done (Roblox v53). |
| `0.52.0` | in game, docs and tests | Movement Trails pass: five coin-only trails, one per tier colour (Common #8E98A6, Rare #4A8BE0, Epic #9B5CF0, Legendary #F2B93B, Mythic #E0362F) at 2,500 / 30,000 / 100,000 / 220,000 / 380,000 coins (0.70.0 prices); each is a particle ribbon shown only while sprinting, sliding, dodging or wall running; TRAILS panel in the navy glass HUD with five rows, BUY or OWNED + EQUIP and live ribbon previews; server-checked buy/equip with one equipped at a time, saved per player, default none; old saves load fine; Slow Mode hides trail particles and keeps walk speed unchanged. | Done (Roblox v52). |
| `0.51.0` | in game, docs and tests | Plot Machines pass: each plot treadmill moves to the right front pocket, turned across the plot front, with a lit Speed ring step-in upgrade label; helpers become a Helper Station machine with a lit Helper ring and a prompt showing tier, income/s, next price and what it adds; helper prices/income rebalanced (Intern 1,000/+1/s, Editor 15,000/+10/s, Producer 280,000/+30/s; 0.70.0 prices) with long payback so units stay the main earner; old saves keep their tier at the new rate. | Done (Roblox v51). |
| `0.50.0` | in game, docs and tests | Leaderboard + base showcase pass: base top 10 board near spawn, HUD LEADERBOARD panel with pinned own rank, best-unit pedestal on each plot, ordered store keyed by income per second with clamped values and throttled server writes. | Done (Roblox v50). |
| `0.49.0` | in game, docs and tests | Unit showcase + card art pass: live 3D unit cards with the real idle clip and a 7 s slow turn, capped visible-only viewers with cleanup, unit detail page, code-drawn tier card backs/frames, SLOW MODE rendered stills. | Done (Roblox v49). |
| `0.48.0` | in game, docs and tests | Player movement animations pass: six R15 player clips (sprint, slide, dodge roll, wall run, double jump, land recovery), uploaded and recorded with Approved ids, wired through the movement states with stock fallback, SLOW MODE keeps only the run clip. | Done (Roblox v48). |
| `0.47.0` | in game, docs and tests | Launch audit pass: number truth audit of the launch docs, headless `devtools/launch_check.mjs` plus Lune tests for the 15 launch-day checks, and fixes for leave-cancels-hatch, caught-card rejoin and clamped coin payouts. | Done (Roblox v47). |
| `1.0.0` | in game + outside | Final launch publish. Agent chat sets `GameConfig.Version = "1.0.0"`, writes the `## 1.0.0` heading with the current Roblox build number in `docs/CHANGELOG.md`, runs `verify.sh`, stages `--saved`, then live publish. Azm makes the experience public and posts the launch post. | Agent chat prepares and verifies; Azm gives the final go, publishes and makes it public. |

Gate for every in-game version: `lune run extract_scripts.luau` (if a place script changed), `cd devtools && ./verify.sh` shows `OVERALL: PASS`, the version label matches in `GameConfig.Version`, `docs/CHANGELOG.md` and SETTINGS, and Azm said yes.

## 3. What only Azm can do

These steps need the owner account, a real phone, or Robux. An agent chat cannot do them.

### Creator Dashboard settings

1. Open `create.roblox.com` and sign in as Azm.
2. Open **Creations** and select **Steal a Manhwa Pack** (place `135232626548054`, universe `10792638528`).
3. **Experience details**: paste the name, short description and full description from [STORE_PAGE.md](STORE_PAGE.md) (the same values are in [LAUNCH_DAY.md](LAUNCH_DAY.md) steps 3 to 6). Set genre, supported devices (phone, tablet, PC), and playable regions.
4. **Icon**: upload `launch/icon_512.png` (512x512) or pick `SAM Icon 512` (`rbxassetid://105146130403590`) from group `5809182`.
5. **Thumbnails**: upload the 7 new 0.57.0 files from [LAUNCH_DAY.md](LAUNCH_DAY.md) step 8 in that order, starting with `launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png` as the main thumbnail. Each is 1920x1080 with a small `0.55.0` build tag.
6. **Age and experience questionnaire**: answer every question about content, violence, gambling, chat and paid random items. Save the result. Do not hide anything: cards and packs are free and coins are not sold.
7. **Monetization / permissions**: keep paid items, passes, premium payouts and ads off unless you decide to add them. Keep the experience not Public: the Public setting stays **OFF** until the explicit `1.0.0` go call.
8. **Social links**: add the group or community link only if you have one.

### Play test on a real phone

1. Install or open the Roblox app on a real phone. Join the experience from the page preview or private playtest link, not from a saved place. The Public setting stays OFF.
2. Use a phone on the small side if you have one (around 320x568 to 390x844) on a normal mobile connection.
3. Run the 15 checks in section 5. Time each step. Write down any failure with the screen and the time.
4. Rejoin once after the test and confirm the save came back.
5. Turn SLOW MODE on, rejoin, and confirm it stays on and Speed stays the same.

### Publish to public

1. Give the place-owner chat an explicit **yes** to publish, one version at a time.
2. Confirm `./verify.sh` showed `OVERALL: PASS` and the saved build (`node publish.mjs --saved`) printed `PUBLISHED: version N`.
3. After the live publish, open the experience page in a logged-out browser and join as a normal player.
4. Keep the previous saved version number ready to roll back if a blocker appears in the first 30 minutes.

### Any payment or ads

Any Robux purchase, pass, developer product, premium payout or ad needs Azm's decision and Azm's account. No agent spends Robux or uploads paid items without explicit permission.

### The final go call

Only Azm decides that 1.0.0 is public. Before the go call, read the section 5 results, the risk list in section 6 and the changelog. If any blocking check failed, stop and keep the game at the last good version.

## 4. Numbers that match the code now

Source of truth is the extracted place config (`devtools/extracted/`) and `devtools/tuning/`, which match each other. Model times are from [BALANCE.md](../balance/BALANCE.md) (`balance/BalanceConfig.lua` Proposed column, applied in 0.30.0).

| Item | Value in code / balance | Source |
| --- | --- | --- |
| Hatch time | 30 s incubate; rip starts at 28.4 s; warning at 5 s left | `HatchMath` |
| Pull | 2.5 s hold, range 7 studs, ring drains 0.5/s (2 s full to empty) | `HatchMath` |
| Restock | buried pack 15 s; pack stand 5 s | `HatchMath`, `GameServer` |
| Plot unit cap | 12 visible models, 200 saved units; all saved units pay | `HatchMath`, `SaveLogic` |
| Zone gates | Zone 1: 0, Zone 2: 100, Zone 3: 200, Zone 4: 300, Zone 5: 400, Zone 6: 500 Speed | `GameConfig.ZoneSpeedRequirements` |
| Guardian | wakes after 1 s, chase 14 studs/s, catch 3.5 studs, Overdrive after 12 s at +15% (16.1 studs/s) | `GameConfig` |
| Treadmill level cost | `120 + 50 x (L + 1)^2`: L1 170, L2 320, L3 570, L4 920, L5 1,370, L6 1,920, L10 5,120 (0.62.0; was `2,200 + 1,400 x (L + 1)^2`) | `GameConfig.Treadmill` |
| Treadmill Speed gain | `L^2 + 10 x L + 20`: +31, +44, +59, +76, +95, +116 (cumulative 31, 75, 134, 210, 305, 421); cap L35 = 21,910 total (L25 = 9,275; 0.70.0) | `GameConfig.Treadmill` |
| Treadmill level 24 to 25 / 25 to 26 / 34 to 35 | 31,370 / 33,920 / 61,370 coins; all 35 levels 749,700 coins (0.70.0; L1..L25 unchanged) | formula above |
| Plot machines | Treadmill in the right front pocket (plot X +14.2, Z 674.75), turned +90 degrees so the console faces the gate; Speed ring at X +11.85, Z 680.35; Helper ring at X +16.9, Z 680.35; Helper Station at X +16.9, Z 683.4; gate path X -8.5..+8.5 stays clear | `PlotMachineLogic.Layout` |
| Training rate | `0.2 + 0.02 x Treadmill upgrade + 0.02 x treadmill level` Speed/s; bar 3 s; one bar at start = 0.6 Speed | `GameConfig.Treadmill` |
| Card income per second | Common 1, Rare 1.5, Epic 3, Legendary 7, Mythic 15 | `CardData`, `GameConfig` |
| Rank multipliers (1 to 5) | 1.0, 1.2, 1.45, 1.75, 2.1 | `GameConfig.RankMultipliers` |
| Upgrades | Treadmill 100 x2, max 25; Grip 150 x2, max 4 (-5% carry slow each, 20% clears); Luck 200 x2, max 8 (+5% each, cap +40%); Shelf 400 x1.6, max 25 (+12% card income each) | `GameConfig.Upgrades` |
| Sell value | 25% of card income x 40: Common 10, Rare 15, Epic 30, Legendary 70, Mythic 150 | `GameConfig` |
| Helpers | Intern 1,000 / +1/s; Editor 15,000 / +10/s (upgrade 14,000, adds +9/s); Producer 280,000 / +30/s (upgrade 265,000, adds +20/s); Intern to Producer 279,000; flat, not multiplied. Payback: full 1,000 / 1,500 / 9,333 s; upgrade 1,556 / 13,250 s; 0.70.0 stretch keeps hatching the main earner | `GameConfig.Helpers` |
| Rebirth | 1,000 Speed; +25% additive income per rebirth; resets Speed, coins, upgrades; keeps cards, units, treadmill level, helper, packs, rebirth count | `GameConfig`, `GameLogic` |
| Cards and packs | 55 cards; p1 to p5: 9 cards, shape 3/2/2/1/1; p6: 10 cards, shape 0/2/3/3/2 | `CardData` |
| Buried odds (C/R/E/L/M %) | p1 66.5/25/6/1.5/1.0; p2 45/34/14/5.0/2.0; p3 30/38/22/8.5/1.5; p4 18/32/33/14/3; p5 14/21/38/20/7; p6 0/10/35/40/15 (0.70.0) | `CardData` |
| 12 units in plot (model) | median 15:46 (target 14:00-20:00) | `balance/BALANCE.md` |
| Zone 6 gate time (model) | median 21:28 (target 19:00-24:00) | `balance/BALANCE.md` |
| First rebirth (model) | needs 1,000 Speed; median 34:00 (target 30:00-40:00); second at 55:50; 1.9 rebirths in 60 min | `balance/BALANCE.md` |
| Plots | 5 plots at 40 x 40 studs; extra players share a plot and see SHARED | `GameConfig.PlotCount` |
| Save | DataStore `ManhwaPackPlayers_v1`, key `u_<UserId>`, autosave 60 s, 3 tries (1 s, 2 s), lock 180 s | `SaveLogic` |
| Slow mode | quality 1, no global shadows, shadow 120, render 256, no wind/particles/trails, props hidden past 260, 6 animated units, sound 160, music 180; walk speed unchanged; saved field `slowMode` | `SlowModeLogic`, `SaveLogic` |
| Version | `0.85.0` | `GameConfig.Version`, `docs/CHANGELOG.md`; SETTINGS reads `GameConfig.Version`; 0.85.0 published Roblox v80; 0.84.0 published Roblox v79; 0.83.0 published Roblox v78; 0.82.0 published Roblox v77; 0.81.0 published Roblox v76; 0.80.0 published Roblox v74; 0.79.0 published Roblox v72; 0.78.0 published Roblox v71; 0.77.0 published Roblox v69; 0.76.0 published Roblox v68; 0.75.0 published Roblox v67; 0.74.0 published Roblox v66; 0.73.0 published Roblox v65; 0.72.0 was art and docs only and kept Roblox v64 |
| Docs refresh | `0.64.0` (Roblox v58) | Live Look Proof and Launch Packet v58: `devtools/layout/look_v64.py`, `look_v64_screens.py`, `promo/look_v64/` look set (123 PNGs, 3 contact sheets, `index.md`, `README.md`, `report.txt`), launch packet refreshed to 0.63.0 (Roblox v58), five real HUD faults recorded for the next code stage | `docs/CHANGELOG.md` |
| Daily and return hook | 3 goals per day reset at 00:00 UTC, rewards 150-250 coins each; streak day 3 +300, day 7 +700; 2+ days away gives a +300 coin gift; 1+ day away shows one WELCOME BACK card with owned items and one next step | `DailyLogic`, `ReturnLogic` |
| Trails | Dust Runner 2,500 / Tide Dash 30,000 / Violet Pulse 100,000 / Solar Streak 220,000 / Crimson Break 380,000 coins; one equipped at a time; default none; coin-only; only sprint, slide, dodge or wall run; Slow Mode hides them | `TrailsLogic.Trails` |
| Summons | Teenage Mercenary 5,000 / GOSU 60,000 / The Breaker 260,000 coins; one active at a time; 60 s cooldown per summon; 20 s NPC pulls one guardian; leave cleanup; saved `summons = { owned }`; Slow Mode caps particles; coin-only | `SummonsLogic.Summons` |

### Stale doc fixes in this change

- `docs/LAUNCH_PLAN.md` section 4 Version row: said `0.33.0`. Changed to **0.47.0** (SETTINGS already reads `GameConfig.Version`). Added the `0.47.0` ladder row.
- `docs/WIKI.md` line 3: said "current version, 0.46.0 (Roblox v46)". Changed to **0.47.0 (Roblox v47)**.
- `docs/CHANGELOG.md`: intro range and Roblox number map now end at **0.47.0 (Roblox v47)**, with a new top entry.
- `balance/BALANCE.md`: the 250/s Mythic income and 500 Speed rebirth numbers are the **Version 27 snapshot** (the `Current` column), not live values. The live game since 0.30.0 matches the Proposed column: Mythic **15/s**, rebirth **1,000 Speed**, sell **10/15/30/70/150**. The sheet now labels the snapshot table, model and watchlist as v27 instead of "live", and states that the Proposed column matches the live game. `BalanceConfig.lua` was not changed because `balance_tests.luau` pins the v27 snapshot.
- `balance/BALANCE.md` test count row: said `20 Lune tests`; `balance_tests.luau` runs **21** tests. Changed to 21.
- `docs/CONTROLS_GUIDE.md` numbers were checked against `MovementMath`, `GameConfig`, `GameLogic`, `HatchMath` and `SaveLogic`: walk 16 / carry 12.8, sprint 1.5x, slide 34 x 0.55 s (0.6 s cooldown), dodge 7 studs x 0.25 s (0.3 s i-frames, 1.2 s cooldown), pull 2.5 s / 7 studs / 2 s drain, hatch 30 s, training 0.6 per bar, treadmill L1 3,600 / +31, Zone 2 at 100 and rebirth at 1,000 / +25%. No number needed a change.
- No game rule was changed to match a doc.

### 0.56.0 truth check fixes

- `docs/LAUNCH_DAY.md` said `Current build: 0.37.0 (Roblox v37)`. Rewritten for live build **0.55.0 (Roblox v55)** and docs refresh **0.56.0**, as one ordered click list.
- `docs/LAUNCH_KIT.md` heading and SETTINGS check said `0.37.0 (Roblox v37)`. Changed to live build **0.55.0 (Roblox v55)**; it now points to `LAUNCH_DAY.md` for the clicks, the 7 picks and the age answers.
- `docs/LAUNCH_PLAN.md` section 3 said to upload 3 `promo/set2/` thumbnails and set the experience to **Public**. Changed to the 7 picked files and the Public setting stays **OFF**.
- `docs/LAUNCH_PLAN.md` section 5 check 2 listed the top bar without DAILY and LEADERBOARD. Added both to match the live HUD.
- `docs/LAUNCH_PLAN.md` 1.0.0 ladder row named a fixed `Roblox v34` heading. Changed to "the current Roblox build number".
- `docs/STORE_PAGE.md` listed 55 cards and the core loop but missed daily goals, the top 10 leaderboard, the five trails, the three summons and the saved WELCOME BACK card. Rewritten for 0.55.0 with every number checked against `GameConfig`, `HatchMath`, `CardData`, `DailyLogic`, `ReturnLogic`, `TrailsLogic`, `SummonsLogic`, `SocialLogic` and `SaveLogic`.
- No game rule or live number was changed to match a doc. `Place1.rbxl` was not edited or published.

## 5. Launch-day test script (phone, first 30 minutes)

Run on a real phone, from the page preview or private playtest link, on mobile data. The Public setting stays OFF. Use a stopwatch. Tick each check only when the expected result is seen.

| # | Check | Expected result |
| --- | --- | --- |
| 1 | Join the game from the page. Time to first frame with the HUD. | Join to playable in 10 s or less on a mid-range phone. No error screen or empty HUD. |
| 2 | Read the top bar: coins, Speed, income, PACK, UNITS, DAILY, LEADERBOARD, INV, SHOP, INDEX, REBIRTH, gear. | All buttons are visible, at least 44 px, and none overlaps the Roblox jump button. |
| 3 | Find your plot from the plot board. Walk to the pad and stand on the treadmill. | The plot board shows your name. The TRAIN button appears on your own deck only. |
| 4 | Hold TRAIN for one full bar. | The bar fills in 3 s and Speed goes up by 0.6 (0.0 to 0.6). |
| 5 | Walk through Zone 1 gate (0 Speed). Try Zone 2 gate at under 100 Speed. | Zone 1 opens. Zone 2 stops you and shows the Speed need. |
| 6 | Hold PULL on the Zone 1 buried pack for 2.5 s, then let go once on a second try. | The ring fills in 2.5 s and a card lands in your hand. On release it drains and nothing is pulled. |
| 7 | Run home with the card; let the guardian catch you once, then dodge once. | Carry is slower by 20%. A catch loses the card and respawns you in the base yard. DODGE slips past a catch. |
| 8 | Take a pack from the Zone 1 stand, carry it past the SAFE ZONE line, return to your plot with empty hands and tap the ground. | The pack is secured in carried packs. Tapping the ground opens it and cards go to the collection. |
| 9 | Place a card in your plot and wait 30 s without leaving. | Countdown runs 30 to 0, warning shows at 5 s, card bursts at 0, and one unit walks the plot. |
| 10 | Watch the coin counter for 10 s, then open UNITS. | Coins rise every second. The unit shows its model, rarity, stars and income; HIDE and SELL are tappable. |
| 11 | Open SHOP and buy Treadmill level 1 when you have 170 coins. | Coins fall by 170 and Speed goes up by 31. The upgrade board shows the new level. |
| 12 | Open the gear icon, tap SLOW MODE on, and check walk speed; then rejoin. | Label reads "SLOW MODE - less graphics, same speed". Walk speed does not change. After rejoin SLOW MODE is still on. |
| 13 | Leave the game for 10 s, rejoin, and check coins, Speed, cards, units, treadmill level and SLOW MODE. | All values come back. No reset to 0 and no duplicate unit. |
| 14 | On the Rebirth Altar at under 1,000 Speed, tap it; then check the REBIRTH panel. | It says 1,000 Speed and does not rebirth under 1,000. The panel asks for a confirm tap. |
| 15 | Play to about 30 minutes: pass Zone 2 (100), Zone 3 (200), Zone 4 (300), Zone 5 (400), Zone 6 (500), fill 12 units, and rebirth once. | Gates open at the exact Speed values. 12 unit models show. Rebirth resets Speed, coins and upgrades, keeps cards, units and treadmill level, and income is x1.25. No crash or lost save. |

If any check fails, stop the launch and log it for the next fix release before 1.0.0.

## 6. Top 5 launch risks and cheap mitigations

| Risk | Why it can break launch | Cheap mitigation in our control |
| --- | --- | --- |
| 1. Phone lag or slow join | The UNITS panel makes one live 3D viewport per unit (up to 200), and plot join makes serial asset loads. Returning players on weak phones can wait 13-40 s (estimate). | Cap live previews, stop loading all previews at join, cache templates and lower streaming radius (shipped in 0.34.0). Ask testers to try SLOW MODE. Re-run check 1 and 10 on a real phone. |
| 2. Save loss or overwrite | A DataStore failure or lock bug loses a player's coins and units, and players do not come back after that. | Keep `UpdateAsync`, the session lock, 3 retries, sanitize on load, leave and close saves. Never rename the DataStore, key or saved fields. Run the rejoin check (13) on every candidate and before 1.0.0. |
| 3. IP or moderation complaint | The zones use real manhwa titles. A rights complaint could take the experience down. | Keep titles as plain text only, with no cover art, likeness, logos or scanned panels. Keep the "not affiliated" line on the page and in the WIKI. If a complaint comes, change the zone title text only; no art changes. |
| 4. New players do not find the loop | No tutorial, no funnel tracking, several HUD rows hidden. A new player may not hatch in the first 3 minutes. | First-plot hints and server funnel events shipped in 0.35.0. Use the store description and first-5-minutes steps as the page text. Test checks 3 to 9 with a person who has never seen the game. |
| 5. Broken or out-of-sync release | A publish without `OVERALL: PASS`, a version label mismatch, or a bad build with no rollback plan. | Run `./verify.sh` and require `OVERALL: PASS`. Stage `--saved` first, then live. Match the version in `GameConfig.Version`, `docs/CHANGELOG.md` and SETTINGS. Keep the previous saved version number to roll back in the first 30 minutes. |

## Checks for this doc

```sh
node devtools/check_doc_links.mjs        # every relative link in docs/ resolves
cd devtools && node check_playbook_sources.mjs
cd devtools && ./verify.sh --only playbook-sources   # same check through the gate
```
