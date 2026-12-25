# Launch Day — Creator Dashboard Click List

Live build: 0.98.0 (Roblox v93)
Unit Looks Stage 2: 0.98.0 (Roblox v93), 10 new unit accessory models uploaded to group 5809182 (all Approved; ids in devtools/qcunitv81/asset_ids_v81_stage2.json) and applied with devtools/qcunitv81/apply_qcunitv81_s2.luau: p4-01, p1-03, p5-03, p2-06, p4-03, p6-07, p5-04, p4-07, p3-06 and p3-04 swap to the new accessory meshes with R15 body tables byte-identical and old model ids kept as legacy; accessory triangles 2,324..2,964 (27,748 total, under the 3,000 cap, no trim); guardian stage 2 models g6 and g4 held and not uploaded; movements, guardians, ground, audio, UI and VFX unchanged; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [QC_UNITS_V81.md](QC_UNITS_V81.md)
Effects: 0.97.0 (Roblox v92), 12 VFX V81 effects installed in `ReplicatedStorage.VfxV81` and wired with 25 anchored edits: hatch burst and ground ring, rare hatch flare and card sheen, guardian wake smoke and ring, guardian catch snatch, dash whip, sale coin spray, rebirth pillar and ring, treadmill train sparks; guardian gantry sign now reads 1.5s and 2.5 studs; movement numbers, guardian numbers, units, ground, audio levels and UI art unchanged; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; effects off in Slow Mode; details in [VFX_V81.md](VFX_V81.md)
Guardian Fairness: 0.96.0 (Roblox v91), Guardian QC pass V81 stage 1 applied with `devtools/qcguardv81/apply_qcguardv81.luau`: 5 anchored edits to `GameConfig` and `GameServer` set wake 1 -> 1.5 s, chase speed 14 -> 12 studs/s, catch radius 3.5 -> 2.5 studs, and add the 20 s chase cap, 40-stud give-up distance and 16-stud safe spawn room; movement, units, ground, audio and UI unchanged; guardian stage 2 accessory uploads not done; no new parts, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [QC_GUARDIANS_V81.md](QC_GUARDIANS_V81.md)
Movement Feel: 0.95.0 (Roblox v90), Movement Feel QC round 2 (V81) stages 1 and 2 applied with `devtools/qcmovev81/apply_qcmovev81.luau`: 38 edits to `MovementMath` and `MovementClient` set dash 60 studs over 0.60 s (launch 132, cruise 116 at 0.30 s, slide-out 0.20 s to 4, cooldown 1.35 s, roll 18), ground accel 52, friction 40, air 24, drag 4, slide 32 for 0.60 s, landing dip 1.15 with speed keep 0.82, step-up 2.4, wall run 27 for 1.15 s and wall jump 56/30/10; guardian speed, catch distance and chase timing are unchanged; no new sounds or uploads and no parts added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [QC_MOVEMENT_V81.md](QC_MOVEMENT_V81.md)
Audio Mix: 0.94.0 (Roblox v89), Audio QC pass (V81) applied with `devtools/qcaudiov81/apply_qcaudiov81.luau`: 11 edits to existing sound settings and playback code in `AudioLogic`, `AudioController`, `GameServer` and `HatchServer`, 45 sounds balanced across 12 families, no new sounds or uploads, no parts added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [QC_AUDIO_V81.md](QC_AUDIO_V81.md)
UI Wiring: 0.93.0 (Roblox v88), UI wiring round 2 applied to `HudClient`, `PropClient` and `TreadmillClient`: toasts, the hatch result pop-up, coin pop, daily reward card, gate banner and speed prompt, altar sign, plot board, zone label and treadmill signs draw the 45 approved panel art images, the SETTINGS toggle uses the on/off art, and id 0 falls back to the vector look; no parts added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [UI_WIRE_V82.md](UI_WIRE_V82.md)
Ground Fix: 0.92.0 (Roblox v87), Ground and Terrain QC stage 1 applied: 378 property edits on 297 parts close the 2-stud lane seams, align curbs, fix tile seams, extend paths, ground guardian nests, seat plot hardware, move the p5 wall off the path and fix hub floor tiles; no parts added or removed, no proxies added; totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [QC_TERRAIN_V81.md](QC_TERRAIN_V81.md)
Unit Colours: 0.91.0 (Roblox v86), Unit Look QC stage 1 applied to the 15 worst units: 60 change records and 75 part paint rows (rarity-accent recolour, body contrast, matte hair, one part swap), no new parts or uploads, R15 body untouched; totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; details in [QC_UNITS_V81.md](QC_UNITS_V81.md)
Perf Headroom: 0.90.0 (Roblox v85), PerfV81 merges and fallback deletes free 163 parts and 163 proxies, then QCTreesV80 stage 3 adds `ZoneNatureV80` (18 parts): Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000 (perfv44 2,820 / 2,831); details in [PERF_HEADROOM_V81.md](PERF_HEADROOM_V81.md) and [QC_TREES_V80.md](QC_TREES_V80.md)
UI Wire: 0.89.0 (Roblox v84), V81 panel wiring applied to `GuiTheme` and `HudClient`: 9-slice frames and the 24 icons draw from the 45 approved ids, 13 px text floor, 44 px close button, no parts or instances added; details in [UI_WIRE_V81.md](UI_WIRE_V81.md)
UI Art Upload: 0.88.0 (Roblox v83), 45 UI panel art PNGs uploaded to group 5809182 and all Approved, ids recorded in `devtools/uiv81/asset_ids.json` and filled into `GuiTheme.Art.AssetIds`, one ModuleScript source patched, no parts or instances added; details in [uiv81 README](../devtools/uiv81/README.md)
Hatch, Guardian and Player Clips: 0.87.0 (Roblox v82), 14 remaining ANIM_V81 clips uploaded to group 5809182 and mapped: units hatch pop -> land -> celebrate, carry card and spawn variation; guardians wake -> roar -> heavy chase and catch; players play the six heavy movement clips, with every old name kept as fallback; details in [ANIM_V81.md](ANIM_V81.md) and [ANIM_PLAYER_V81.md](ANIM_PLAYER_V81.md)
New Trees: 0.86.0 (Roblox v81), 251 old yard Part trees, bushes and palms (49,716 triangles, 42 Ball parts) become 32 prop folders with 236 mesh Parts (4 tree kinds, 14 bushes, 6 rocks; 6,612 triangles, 0 Ball parts; 10 reused textures); Workspace 2,071 parts, total 2,964 / 3,000, proxies 2,975 / 3,000; details in [QC_TREES_V80.md](QC_TREES_V80.md)
Heavy Idle and Walk: 0.85.0 (Roblox v80), unit idle uses `idle_heavy_v81` (asset 95335671051802) and walk uses `walk_heavy_v81` (asset 94184246698900), Animator-loader tracks with the stock R15 clips as fallback; details in [ANIM_V81.md](ANIM_V81.md)
Economy Stations: 0.84.0 (Roblox v79), navy glass look on the 8 station families (17 placements), 78 new parts replace 78 old, total 2,979 / 3,000, proxies 2,990 / 3,000; details in [STATIONS_V80.md](STATIONS_V80.md)
Zone Dressing: 0.83.0 (Roblox v78), 72 zone props (36 new kerb props, 12 curb lanterns and 12 lane glyphs reskinned from ZoneAtmos hosts, 12 wall banners), Workspace 2,086 parts, total 2,979 / 3,000, proxies 2,992 / 3,000; details in [ZONEDRESS_V80.md](ZONEDRESS_V80.md)
Model Scale: 0.82.0 (Roblox v77), helpers at full R15 height, treadmill, altar and stall x1.6, benches 2.5 tall, bins x1.6, plate, sign and helper anchors moved; details in [SCALE_V80.md](SCALE_V80.md)
UI Text and Voice: 0.81.0 (Roblox v76), sentence-case UI text, Montserrat fonts, number and time formatting, touch labels and ring label, board prices and gate 1 tag; details in [UI_TEXT_V80.md](UI_TEXT_V80.md)
World Merge: 0.80.0 (Roblox v74), terrain ground pass, safe zone and plots pass, lighting and atmosphere pass; details in [TERRAIN_V78.md](TERRAIN_V78.md), [SECTIONS_V78.md](SECTIONS_V78.md) and [ATMOS_V78.md](ATMOS_V78.md)
Movement and Dash Pass: 0.79.0 (Roblox v72), 50-stud dash over 0.50 s, deeper acceleration/friction/air/slide/step-up/landing feel, dash whoosh and dust; details in [MOVEMENT_V79.md](MOVEMENT_V79.md)
Guardian Accessories Pass: 0.78.0 (Roblox v71), all 6 guardians on standard R15 body plus accessory-only meshes; details in [R15_ACCESSORIES_V78.md](R15_ACCESSORIES_V78.md)
R15 Accessories Packs 2 to 6: 0.77.0 (Roblox v69), all 55 units on standard R15 body plus accessory-only meshes; details in [R15_ACCESSORIES_V77.md](R15_ACCESSORIES_V77.md)
R15 Base Plus Accessories: 0.76.0 (Roblox v68), p1 Newsstand Pack; details in [R15_ACCESSORIES_V76.md](R15_ACCESSORIES_V76.md)
R15 Rig Audit: 0.75.0 (Roblox v67), every character rig is standard R15; details in [RIGS_V75.md](RIGS_V75.md)
Fair play: 0.74.0 (Roblox v66): anti-teleport snap-back, UpdateAsync leaderboard, daily clock skew guard, details in [FAIRPLAY_V74.md](FAIRPLAY_V74.md))
Zone music: 0.73.0 (Roblox v65): six zone loops, details in [MUSIC_V73.md](MUSIC_V73.md))
Docs refresh: 0.66.0 (Roblox v59, art and docs only)
Promo refresh: 0.72.0 (Roblox v64, art and docs only; live build stays 0.71.0)
Game: Steal a Manhwa Pack
Place id: `135232626548054`
Universe id: `10792638528`
Page: `roblox.com/games/135232626548054`

This is a click list for Azm only. Keep the experience not Public: the Public setting stays OFF. Keep monetization off. The 0.98.0 place is published (Roblox v93); only Azm clicks the dashboard steps below and does the phone playtest.

Related docs: [STORE_PAGE.md](STORE_PAGE.md), [LAUNCH_KIT.md](LAUNCH_KIT.md), [LAUNCH_PLAN.md](LAUNCH_PLAN.md), [CHANGELOG.md](CHANGELOG.md).

Saves: the live 0.69.0 save soak (400 seeded sessions on the real save and load code, every save and load checked, the one save-builder fault fixed, schema guard and 0.61.0-save test) is in [SAVE_SOAK_V69.md](SAVE_SOAK_V69.md).

Fair play: the 0.68.0 audit (all 21 remotes, prompt paths, attributes and saved fields, hole / risk / fix / test table) is in [FAIRPLAY_V68.md](FAIRPLAY_V68.md).

Phone performance: live 0.67.0 numbers and the budget gate are in [PERF_V67.md](PERF_V67.md) (same HUD look as 0.65.0/0.66.0). HUD look set for the live 0.71.0 build (current, live prices and odds): [promo/look_v72/README.md](../promo/look_v72/README.md) (16 screens at 3 phone sizes plus the max-level Speed ring; replaces look_v64/v65/v66, which stay as history). Older 0.65.0 set: [promo/look_v65/README.md](../promo/look_v65/README.md) (four fixed screens: UNITS grid, UNITS detail, SETTINGS, daily WELCOME BACK card; one labelled contact sheet per phone size: 640x360, 844x390, 1080x1920). The check is clean (0 layout faults in [promo/look_v65/report.txt](../promo/look_v65/report.txt)); the full 0.64.0 set of the 0.63.0 HUD stays in [promo/look_v64/README.md](../promo/look_v64/README.md). Full re-check of all 16 screens in 0.66.0: [promo/look_v66/README.md](../promo/look_v66/README.md) (0 layout faults in [promo/look_v66/report.txt](../promo/look_v66/report.txt)).

## Ordered dashboard clicks

1. Open `https://create.roblox.com` and sign in as Azm. Click **Creations** in the left menu, then click **Steal a Manhwa Pack** (place `135232626548054`, universe `10792638528`).
2. Click **Experience Details** (or **Basic Info**) in the left menu.
3. In the **Title** field, paste: `Steal a Manhwa Pack`
4. In the **Subtitle** (short description) field, paste:
   `Steal packs from six zones, outrun the guardian, and hatch 55 characters that earn coins on your plot. Train up, unlock zones, and rebirth.`
5. In the **Description** field, paste this block as is:

```text
What you do: Steal a buried pack from a zone, carry it home, and hatch it into a character that earns coins on your plot.

How to play:
1. Hold PULL on phone (or E on PC) near a buried pack for 2.5 seconds, then run home. Carrying slows you by 20%. The zone guardian wakes after 1 second and chases you; DODGE slips past a catch. You can also take a free pack from the zone stand, carry it past the SAFE ZONE line, and open it on your plot.
2. Tap the ground on your own plot to place the card. It hatches in 30 seconds into a character on a standard R15 rig and starts earning coins every second.
3. Train on the treadmill in front of your plot, buy upgrades and helpers with coins, and earn Speed to open the next zone. Pass all six gates, then rebirth at 1,000 Speed for +25% income.

Features:
- Six zones, each with a buried pack, a free pack stand, a sleeping guardian and a Speed gate. The gates open at 0, 100, 200, 300, 400 and 500 Speed.
- 55 unit characters on standard R15 rigs, six guardians, and 55 cards across five rarities. Duplicate cards raise a unit's rank up to 5.
- 30-second hatches and coin income every second. A plot shows up to 12 unit models, and all 200 saved units keep earning.
- Four coin upgrades: Treadmill, Grip, Luck and Shelf. Treadmill level 1 costs 170 coins and adds 31 Speed.
- A Helper Station with three coin-only helpers: Intern (1,000 coins, +1 coin/s), Editor (15,000 coins, +10 coins/s) and Producer (280,000 coins, +30 coins/s).
- The game has five trails, from Dust Runner at 2,500 coins to Crimson Break at 380,000 coins. One trail is equipped at a time and shows while you sprint, slide, dodge or wall run.
- The game has three summons: Teenage Mercenary (5,000 coins), GOSU (60,000 coins) and The Breaker (260,000 coins). Each pulls one guardian's attention for 20 seconds, with a 60-second cooldown per summon.
- There are three daily goals each day (resets at 00:00 UTC), a daily streak with bonuses at day 3 and day 7, and a +300 coin gift after 2 days away.
- A top 10 income leaderboard, a best-unit pedestal on each plot, and a saved WELCOME BACK card after a day away with what you own and one next step.
- A UNITS panel with 3D previews, HIDE and SHOW, and SELL for duplicates. Coins and progress save across rejoins.
- SLOW MODE in SETTINGS: less graphics, same walk speed. It lowers shadows, particles and distant sounds, and it never changes walk speed.

What is free: The game is free to play. Every pack is free: buried packs and zone stand packs cost no coins and no Robux. Coins come from your units. Every upgrade, helper, trail and summon costs coins only. There are no Robux items, passes, loot boxes, ads or paid boosts. There is no PvP.

The zones use the titles The Sound of Your Heart, Lookism, Wind Breaker, Noblesse, Tower of God and Solo Leveling as plain text only. There is no cover art, character likeness or logo from those titles. This game is not affiliated with or endorsed by the rights holders.
```

6. Stay on **Experience Details**. In **Genre**, pick `Adventure`. In **Tags**, add `Steal`, then `Simulator`, then `Collect`, then `Action`, then `Adventure` (skip any tag not in the list). In **Supported Devices**, tick `Phone`, `Tablet` and `PC`. In **Playable Regions**, pick `All regions`. Click **Save Changes**.
7. Click **Icon** (Game Icon) in the left menu. Click **Upload Image** and pick `launch/icon_512.png` (512x512 PNG). The 0.57.0 art refresh checked this icon at small sizes against the new thumbnails and kept it unchanged. If the already uploaded icon `SAM Icon 512` (`rbxassetid://105146130403590`) is listed instead, pick it. Click **Submit** / **Save**.
8. Click **Thumbnails** in the left menu. Upload these 7 new 0.57.0 files in this order. All are 1920x1080 PNG and were made for the 0.55.0 build; each has a small `0.55.0` build tag in the bottom-left corner and keeps the middle and lower-right corner clear of detail for Roblox's own overlays. Wait for all 7 to show **Approved**, then click **Save**.
   1. `launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png` (main thumbnail: card ripping open with the burst and a unit standing up)
   2. `launch/thumbs_v57/thumb_02_guardian_chase_1920x1080.png` (guardian chase with the red alarm HUD edge pulse)
   3. `launch/thumbs_v57/thumb_03_summon_distract_1920x1080.png` (GOSU summon pulling a guardian off the player)
   4. `launch/thumbs_v57/thumb_04_trail_speed_gates_1920x1080.png` (Solar Streak trail running between two Speed gates)
   5. `launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png` (treadmill Speed ring at the plot front with units walking behind)
   6. `launch/thumbs_v57/thumb_06_daily_goal_cards_1920x1080.png` (DAILY panel and the goal card together)
   7. `launch/thumbs_v57/thumb_07_leaderboard_board_1920x1080.png` (top 10 base board with the LEADERBOARD panel)
9. Click **Age Guidelines** / **Questionnaire** in the left menu. Start the questionnaire and answer each line exactly as shown:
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
   Click **Submit** / **Save Answers** when the quiz ends.
10. Click **Monetization** in the left menu. Confirm every item is **Off**: paid items, passes, developer products, premium payouts and ads. Monetization stays off. Do not set a price.
11. Click **Permissions** (or **Private Servers / Paid Access**). Confirm no paid or private feature is on.
12. Click **Settings** → **Visibility** (also shown as **Experience Visibility** or **Privacy**). Set **Visibility** to `Private`, or leave the visibility menu with **Public OFF**. Confirm the Public setting is **OFF**. Click **Save Changes**. Do not make the experience Public.
13. Open the experience page preview or your private playtest link. Confirm the page shows the title, the subtitle, the description, the icon and all 7 thumbnails. Confirm the page is not Public and no Robux purchase is offered.

## Phone playtest check-off list

Play on a real phone from the private playtest link or page preview, not from a saved place. Use a small phone if you have one (about 320x568 to 390x844). Tick each line only when you see the result.

- [ ] **Join and HUD:** Join from the page preview. The HUD loads with no error screen. Top bar shows coins, Speed, income, PACK, UNITS, DAILY, LEADERBOARD, INV, SHOP, INDEX, REBIRTH and the gear icon. Buttons are easy to tap (at least 44 px) and none sits under the jump button.
- [ ] **First-five-minutes copy:** The goal card reads `Hatch your first unit` and `Tap your plot. Wait 30s.` Guide step 4 reads `Tap your plot, then wait 30s.` Packs is the first action button.
- [ ] **Treadmill and Speed gate:** Walk to your plot and stand on the treadmill deck. Hold TRAIN for one full bar: it fills in 3 s and Speed goes from 0 to 0.6. Stand under 100 Speed at the Zone 2 gate: it stops you and shows the Speed need. Zone 1 opens at 0.
- [ ] **Pull and escape:** Hold PULL near a buried pack for 2.5 seconds; a card lands in your hand. On a second try, release before the end and check that the ring drains and nothing is pulled. Run home: carrying is 20% slower, the guardian wakes after 1 second, a catch within 3.5 studs loses the card, and DODGE slips past one catch.
- [ ] **Free stand pack:** Take a pack from the Zone 1 stand (no coins and no Robux cost), carry it past the SAFE ZONE line, return to your plot with empty hands and tap the ground. The pack opens and its cards go to your collection.
- [ ] **First hatch and first coins:** Place a card on your own plot pad and wait 30 seconds without leaving. The timer runs 30 to 0, the warning shows at 5 seconds left, and one unit on a standard R15 rig walks the plot. Watch the coin counter for 10 seconds: it rises every second. Open UNITS: the unit shows its model, rarity and income, and HIDE and SELL work.
- [ ] **Coin prices:** With enough coins, Treadmill level 1 costs 170 coins and adds 31 Speed. The Speed ring shows the next price (for example `NEXT $170  +31 SPEED`). Upgrade board base costs are Treadmill 100, Grip 150, Luck 200, Shelf 400 coins. Intern helper costs 1,000 coins; Editor 15,000; Producer 280,000.
- [ ] **Daily goals and comeback hook:** Open DAILY: three goals for the day, claim a finished one, and check the streak bonus at day 3 (+300 coins) and day 7 (+700 coins). If you have a saved account last seen 1 day or more ago, the quiet WELCOME BACK card shows what you own and one next step; tap GOT IT to hide it. If the account was away 2 days or more, the daily +300 coin gift card shows instead, never both. Rejoin the same day: the WELCOME BACK card does not show again.
- [ ] **Trails, summons and helpers:** Open TRAILS: five trails with prices 2,500 / 30,000 / 100,000 / 220,000 / 380,000 coins; buy one, equip it, and see it only while you sprint, slide, dodge or wall run. Open SUMMON: three summons at 5,000 / 60,000 / 260,000 coins; call one and check it pulls one guardian for 20 seconds, then shows a 60-second cooldown. At the Helper Station, buy Intern for 1,000 coins and check +1 coin/s.
- [ ] **Leaderboard:** Open LEADERBOARD: the top 10 income list shows, and your own rank is pinned when you have income.
- [ ] **SLOW MODE:** Open the gear icon and turn Slow mode on. The label reads `Slow mode · Less graphics, same speed.` Check that walk speed does not change. Rejoin and confirm Slow mode stays on.
- [ ] **Save across rejoin:** Leave for 10 seconds, rejoin, and check coins, Speed, cards, units, treadmill level, upgrades, helper, equipped trail, owned summons, daily streak and SLOW MODE all come back. No reset to 0 and no duplicate unit.
- [ ] **Rebirth:** At under 1,000 Speed, tap the Rebirth Altar: it does not rebirth and says 1,000 Speed is needed. At 1,000 Speed, the REBIRTH panel asks for a confirm tap. Confirm: Speed, coins and upgrades reset; cards, units, treadmill level, helper, packs and rebirth count stay; income rises by +25%.
- [ ] **All six gates:** Pass Zone 2 at 100, Zone 3 at 200, Zone 4 at 300, Zone 5 at 400 and Zone 6 at 500 Speed. Each gate opens at the exact value and stays closed below it.
- [ ] **Locked rules:** No PvP, no paid items or Robux prompt, real manhwa titles appear as plain text only, and SETTINGS shows `GAME VERSION 0.89.0` with `roblox.com/games/135232626548054`.
- [ ] **Model scale:** Sit on a safe-zone bench and check the seat height, stand on your plot treadmill and check the plate sits under your feet, check the rebirth altar sign height, and stand beside each helper (Intern, Editor, Producer) to check their height matches yours and they do not overlap the stall.
- [ ] **Zone dressing:** Walk each zone and check the 6 zone banners read clearly from the lane, the curb lanterns glow and the lane glyph plates show the path texture, and no new prop blocks the centre path, a pack pedestal, a buried pack or a plot entrance.
- [ ] **Economy stations:** Stand at each of the eight station families (Rebirth Altar, Helper Stand, Treadmill Deck, Helper Station, Upgrade Board, Trails Stop, Summon Pads, Manhwa Mart and Book Stall) and check the screen is at eye level, the counter is at hand height, and you can walk under the station hood or roof without a bump.
- [ ] **Heavy idle and walk:** Watch units across the map and check all 55 stand with a lower, slower breath and walk with a heavy dip, in idle and walk, with no T-pose and no floating feet; accessories stay attached to standard R15 bodies.
- [ ] **Unit looks stage 2 (0.98.0):** On your phone, check each of the 10 updated units: p4-01, p1-03, p5-03, p2-06, p4-03, p6-07, p5-04, p4-07, p3-06 and p3-04. See each in your plot and on the UNITS page next to a unit that kept its old look, and confirm the new hair, outfit and extra parts read clearly on the small screen.
- [ ] **Effects (0.97.0):** On your phone, hatch a unit and watch the burst and ground ring; dash and watch the cyan whip; let a guardian wake and watch the smoke and ring; sell a duplicate, rebirth at the altar and fill a treadmill train bar to see the coins, pillar/ring and deck sparks; turn SLOW MODE on and confirm none of these effects play while the game still feels smooth; confirm SETTINGS shows 0.97.0 (Roblox v92); details in [VFX_V81.md](VFX_V81.md).
- [ ] **Guardian fairness (0.96.0):** On your phone, let a guardian wake: there is a 1.5 s tell before it starts to move, the chase runs at 12 studs/s so a carry walk (12.8) can just outrun it and a dash pulls away (dash 60 studs over 0.60 s is unchanged), the catch only happens when you are inside 2.5 studs, the chase caps at 20 s and gives up at 40 studs, and the safe spawn room is 16 studs; confirm the SETTINGS version row reads 0.96.0 (Roblox v91); details in [QC_GUARDIANS_V81.md](QC_GUARDIANS_V81.md).
- [ ] **Movement feel (0.95.0):** On your phone, dash across the plot (60 studs over 0.60 s, with a heavier launch and a longer slide-out), dash again straight after (it is blocked until the 1.35 s cooldown ends), jump and land (landing dip 1.15 with 18% speed bleed; lighter air control at 24 accel / 4 drag, slide 32 for 0.60 s, step-up 2.4), and run into a wall and jump off it (wall run 27 studs/s for 1.15 s, wall jump 56 up / 30 push / 10 forward); confirm guardian speed, catch distance and chase timing feel the same, and the SETTINGS version row reads 0.95.0 (Roblox v90); details in [QC_MOVEMENT_V81.md](QC_MOVEMENT_V81.md).
- [ ] **Audio mix (0.94.0):** On your phone speaker, hatch a unit (the hatch hum and burst are audible and do not spike), let a guardian wake (the alarm is clearly louder than footsteps, and Overdrive plays a growl at the guardian), tap a UI button (clicks and toggles are quieter than before, and a locked gate plays one sound), and run a treadmill (the loop sits behind the music); securing a pack plays the buy chime, coins tick at most once per 2 s, Slow Mode still switches to the base loop, mute still silences everything, and the SETTINGS version row reads 0.94.0 (Roblox v89). If the game is too quiet on your phone speaker, raise SETTINGS > SOUND SETTINGS > MASTER VOLUME with the + button (10% steps) and check SOUND: ON; details in [QC_AUDIO_V81.md](QC_AUDIO_V81.md).
- [ ] **UI wiring (0.93.0):** Check the SETTINGS toggle (on and off show the art knob, no double knob), a toast, the daily reward card, the hatch result pop-up (frame, rarity bar and card tiles), the gate sign and the treadmill signs (plate and speed ring). Confirm frames and icons draw, text stays readable at 13 px or more, no button is blank, and the SETTINGS version row reads 0.93.0 (Roblox v88); details in [UI_WIRE_V82.md](UI_WIRE_V82.md).
- [ ] **Ground fix (0.92.0):** Walk the hub and one zone edge: look for the closed wall gap at the zone seam, clean tile seams on the hub floor and road, the p5 wall clear of the centre path, and level ground under the props (guardian nests, plot pads and fence posts, no floating pieces). Confirm the SETTINGS version row reads 0.92.0 (Roblox v87); details in [QC_TERRAIN_V81.md](QC_TERRAIN_V81.md).
- [ ] **Unit colours (0.91.0):** Open the UNITS page and look at the 15 recoloured units (p5-02, p2-02, p5-01, p3-05, p3-03, p3-07, p2-04, p2-05, p6-01, p6-05, p4-04, p1-04, p3-02, p3-01, p1-05) in your plot: confirm the rarity accent pops, the top and pants are easier to tell apart, the hair is not grey, and the body and outfit look the same shape with no missing or broken accessory. Confirm the SETTINGS version row reads 0.91.0 (Roblox v86); details in [QC_UNITS_V81.md](QC_UNITS_V81.md).
- [ ] **Perf headroom (0.90.0):** Walk one zone and look at the guardian nests, the zen gardens and the yard trees for gaps or floating pieces. Confirm the SETTINGS version row reads 0.90.0 (Roblox v85) and the map has no missing or floating merged parts; details in [PERF_HEADROOM_V81.md](PERF_HEADROOM_V81.md) and [QC_TREES_V80.md](QC_TREES_V80.md).
- [ ] **UI wire (0.89.0):** Open UNITS, SHOP, REBIRTH, SETTINGS, DAILY and LEADERBOARD. Confirm the 9-slice frames and icons draw, all text is at least 13 px, no image is missing, and the SETTINGS version row reads 0.89.0 (Roblox v84).
- [ ] **UI art upload (0.88.0):** Confirm the 45 panel images still load in group 5809182 with no missing image; details in [uiv81 README](../devtools/uiv81/README.md).
- [ ] **Hatch, guardian and player clips (0.87.0):** Hatch a pack and check a unit plays pop, land and celebrate in order (Rare+ celebrate after the hatch chain); watch a guardian wake and check it plays wake then roar then chases with a heavy run, and plays the catch clip when it grabs you; sprint, dodge (dash pulls the long slide with a hard landing), wall run, double jump and land and check the six heavy player clips play with no T-pose and accessories stay attached.
- [ ] **New trees:** Look at the base yard under the blue-hour light and check the 12 new trees (Manhwa Oak, Spire Poplar, Leaning Fork, Frond Palm) look like real trees, no trunk floats above the ground or sinks into it, and the 14 bushes and 6 rocks keep every zone and the yard from looking empty.
