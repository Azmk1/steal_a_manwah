# Steal a Manhwa Pack Wiki

This page explains how the game plays and the exact numbers behind each system in the current version, 0.110.0 (Roblox v106). The 0.110.0 Guardian Chase release applies stages 1 to 5 from `docs/GUARDIAN_CHASE_V110.md` with `lune run devtools/guardianchasev110/apply_guardianchase_v110.luau --apply` (6 script sources only): honest catch copy and a clear warning before the first pack, a real 1.5 s stand-pack wake (buried card 2.2 s) with alarm and growl split, a sticky `RUN TO THE SAFE ZONE!` banner, red ring pulse every 1.5 s, stomp every 0.5 s speeding up as the guardian closes, whoosh at near catch, `Safe! The guardian stopped.` and +10 coins at Z 380 after a real escaped chase (no new saved flags), a 0.6 s hold before respawn, and guide step 1 `Take a free pack. Run to the Safe Zone!`. Workspace 1,967 parts, total 2,860 / 3,000, draw-call proxies 2,884 / 3,000 (peak 2,888); no map or part edits, no asset uploads, no paid items, experience stays Private; details in `docs/GUARDIAN_CHASE_V110.md`. The 0.109.0 First Minute release applies stages 3, 4 and 5 from `docs/FIRST_MINUTE_V108.md` with `lune run devtools/firstminutev109/apply_firstminute_v109.luau --apply` (5 script sources only): the land ring fires at the unit's feet on the plot pad at the landing moment (when `hatch_pop_v81` advances to `hatch_land_v81`), the first-pack hatch plays the celebrate clip even when Common and plays whoosh and pack_land at the landing, the note `FIRST HATCH +$1/s` fades out after 2.5 s, `GameConfig.CarrySlowMinUnits = 1` removes the 20% carry slow until the first unit exists and then returns unchanged, and the Packs panel shows live `Income now +$X/s` while a short `+$X/s` notice pops when income rises. Workspace 1,967 parts, total 2,860 / 3,000, draw-call proxies 2,884 / 3,000 (peak 2,888); no map or part edits, no asset uploads, no paid items, experience stays Private; details in `docs/FIRST_MINUTE_V108.md`. The 0.108.0 First Minute release applies stages 1 and 2 from `docs/FIRST_MINUTE_V108.md` with `lune run devtools/firstminutev108/apply_firstminute_v108.luau --apply` (12 script sources only): the first-run guide is 3 steps (take a free pack from a stand, close the pack to hatch your unit, buy Speed for 170 coins: +31 Speed), player destination copy uses `Safe Zone`, and closing the 9-card panel of the first free stand pack starts a 4 s hatch that spawns one guaranteed Common unit (`p1-01`, +1/s) on the player's plot; later packs and pull hatches stay the 30 s hatch. Workspace 1,967 parts, total 2,860 / 3,000, draw-call proxies 2,884 / 3,000 (peak 2,888); no audio playback wiring, no paid items, experience stays Private; details in `docs/FIRST_MINUTE_V108.md`. The 0.107.0 Guardian Nests Stage 3 release applies Guardian QC V81 stage 3 with `lune run devtools/qcguardianv81/s3/apply_s3.luau --apply` (marker `ReplicatedStorage.QcGuardianV81S3 = "V81-QC-G3"`, rollback `devtools/qcguardianv81/s3/rollback_s3.json`): six guardian nests rebuilt to 9 flat non-colliding stock parts each (54 parts total, one part handed back per zone), ring and motif in zone accent colours only, spawn A only (0 extra parts), and the navy glass `GuardianSummaryBoard` (19 TextLabels, 0 images) in the safe room at (-208, 400); 60 nest parts out, 54 in, 1 board in, 0 script edits, 0 asset ids, 0 uploads; Workspace 1,967 parts, total 2,860 / 3,000, draw-call proxies 2,884 / 3,000 (peak 2,888); the nest audio cue ids are documented only and not wired, spawn B stays off; gameplay numbers and locked words unchanged (details in `docs/QC_GUARDIAN_V81.md`). The 0.106.0 Pack Pickup and Hatch Pad release applies QC Pickup V81 stages 1 to 3 with `devtools/qcpickupv81/apply_qcpickupv81.luau --apply` (markers `ReplicatedStorage.QcPickupV81 = "V81-QC-PK1"`, `ReplicatedStorage.QcPickupV81S2 = "V81-QC-PK2"`, `ReplicatedStorage.QcPickupV81S3 = "V81-QC-PK3"`, rollback `devtools/qcpickupv81/rollback_qcpickupv81.json`): carried pack model (3 stock parts welded to the R15 UpperTorso, driven by the new shared `ReplicatedStorage.PackCarryV81` module and `PackCarryClient`), pickup whoosh `rbxassetid://114293279859922` and reused `hatch_land_ring_v81` ring `rbxassetid://120891337225639` (0 uploads), prompt / pack / PackSign hide and 5 s restock, and the plot hatch pad hookup (navy idle, cyan ready, blue hatching, new `HatchPadClient`); 16 GameServer script edits and 3 new scripts; 0 Workspace parts added, 0 asset ids, 0 uploads; Workspace 1,972 parts, total 2,868 / 3,000, draw-call proxies 2,892 / 3,000 peak; gameplay numbers and locked words unchanged (details in `docs/QC_PICKUP_V81.md`). The 0.105.0 Pack Podiums and Pickup QC release applies QC Pack V81 stages 1 to 3 with `devtools/qcppackv81/apply_qcppackv81.luau --apply` (markers `ReplicatedStorage.QcPackV81 = "V81-QC-P"`, `ReplicatedStorage.QcPackV81S2 = "V81-QC-P2"`, `ReplicatedStorage.QcPackV81S3 = "V81-QC-P3"`, rollback `devtools/qcppackv81/rollback_qcppackv81.json`): 59 part edits, 59 colour / material edits, 12 new trim and beacon parts, 20 stale hatch-pad mark parts removed, 1 GameServer pack accent edit and 3 GameServer PackSign edits; 0 parts added by scripts, 0 textures, 0 asset ids, 0 uploads and 0 new scripts; Workspace falls from 1,980 to 1,972 parts, total 2,865 / 3,000, draw-call proxies 2,888 / 3,000; phone legibility 0 of 18 PackSign lines below threshold (was 12 of 12); prices, income, tiers, animations, units, guardians, terrain, audio, HUD, movement and saves are unchanged (details in `docs/QC_PACK_V81.md`). The 0.104.0 Station Sign Text and Part Merges release applies QC Stations & Signs V81 stage 3 with `devtools/qcstationsv81/apply_qcstationsv81.luau --stage 3 --apply` (marker `ReplicatedStorage.QcStationsV81S3 = "V81-QC-S3"`, rollback `devtools/qcstationsv81/rollback_stage3_qcstationsv81.json`): 32 part edits (sign plates, bars, helper stand roof, beacon and legs), 103 GUI edits (Size, Position, StudsOffset, Adornee, Parent, wrap, colours; 6 zone gate speed billboards re-parented to their plates) and 12 invisible anchor parts removed (6 SpeedReqAnchor, 6 ZoneLabel_pN); 0 parts added, 0 textures, 0 asset ids, 0 scripts and 0 text edits (all 265 locked strings stay identical); Workspace 1,980 parts, total 2,873 / 3,000, draw-call proxies 2,896 / 3,000; phone legibility 64/64 text lines pass with 0 below; prices, income, tiers, animations, units, guardians, terrain, audio, HUD, movement and saves are unchanged; details in `docs/QC_STATIONS_V81.md`. The 0.103.0 Station and Sign Cleanup release applies QC Stations & Signs V81 stages 1 and 2 with `devtools/qcstationsv81/apply_qcstationsv81.luau --apply` (markers `ReplicatedStorage.QcStationsV81 = "V81-QC-S"` and `ReplicatedStorage.QcStationsV81S2 = "V81-QC-S2"`, rollback `devtools/qcstationsv81/rollback_qcstationsv81.json`): 222 alignment edits and 131 colour / material edits plus 66 new stock trim, frame, console and sign-plate parts across the helper stand, treadmill and Speed ring, rebirth altar and sign, upgrade board, hatch pad, plot fences and dividers, six zone gates and signs and the spawn sign; 0 textures, 0 asset ids, 0 uploads and 0 script edits, Workspace 1,992 parts, total 2,885 / 3,000, draw-call proxies 2,896 / 3,000; stage 3 text polish is not built; prices, income, tiers, animations, units, guardians, terrain, audio, HUD, movement and saves are unchanged; details in `docs/QC_STATIONS_V81.md`. The 0.102.0 Helper Model Rebuild release swaps the 3 real helpers (Intern, Editor, Producer) to new uploaded models in group 5809182 with `devtools/qchelpersv81/s2/apply_qchelpersv81_s2.luau --apply` (marker `ReplicatedStorage.QcHelpersV81S2 = "V81-QC-H-S2"`, rollback `devtools/qchelpersv81/s2/rollback_qchelpersv81_s2.json`): Intern `137422559062990` (2,360 accessory triangles, 2,552 total), Editor `126501349164833` (2,008, 2,200) and Producer `123389423812832` (2,142, 2,334) are the standard R15 body (192 triangles) plus welded accessories only, with the old ids kept as the legacy fallback in `PropManifest`; no BaseParts or draw-call proxies added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; prices, income, tiers, animations, units, guardians, terrain, movement, audio, UI and VFX unchanged; details in `docs/QC_HELPERS_V81.md`. The 0.101.0 Helper Proportion QC release applies Helper and NPC Proportion QC pass V81 with `devtools/qchelpersv81/apply_qchelpersv81.luau --apply` (marker `ReplicatedStorage.QcHelpersV81 = "V81-QC-H"`, rollback `devtools/qchelpersv81/rollback_qchelpersv81.json`): 54 rig-row source edits across the 3 real helpers (Intern, Editor, Producer) move every body part to standard R15 rows and pivots, set head x1.05 / x1.08 / x1.06, rootHeight 3.1924 and HipHeight 2.1924, and add the marker on ReplicatedStorage and the 3 helper modules plus one `ReplicatedStorage.QcHelpersV81` ModuleScript; 0 BaseParts and 0 draw-call proxies added, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; prices, income, tiers, helper ids, units, guardians, terrain, movement, audio, UI and VFX unchanged; details in `docs/QC_HELPERS_V81.md`. The 0.100.0 Terrain Stage 2 release applies Ground and Terrain QC pass V81 stage 2 with `devtools/qcterrainv81/apply_qcterrainv81_s2.luau --apply` (marker `ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2"`, rollback `devtools/qcterrainv81/rollback_qcterrainv81_s2.json`): 88 edits on 56 parts close the remaining ground and hub issues, fix curb glow width and curb collision, recolor road, base and plot path surfaces for contrast, and add 9 `TerrainV78_hub_plaza` Texture children; no BaseParts added or removed, totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000 (worst case 2,839 including the 9 new Texture children), gameplay, units, guardians, movement, audio, UI and VFX unchanged; details in `docs/QC_TERRAIN_V81.md`. The 0.99.0 Guardian Looks Stage 2 release uploads 2 new guardian accessory models to group 5809182 (all Approved): g6 Shadow Gatekeeper `140318883327035` (2,964 accessory triangles, 18 accessories) and g4 Midnight Regent `140557440864630` (2,978, 17; 5,942 total, under the 3,000 cap each, body 192 each), swaps their active ids in `GuardianManifest` with `devtools/qcunitv81/apply_qcguardv81_s2.luau --apply` (marker `QcGuardV81S2 = "V81-QC-G-S2"`, old active ids kept as legacy R15, fallback unchanged), inserts 2 new `ServerStorage.Guardian_<id>` modules with R15 body tables byte-identical to the live modules, and leaves every guardian gameplay number (wake 1.5 s, chase speed 12, catch distance 2.5 studs, 20 s cap, 40-stud give-up, 16-stud safe room), movement, ground, terrain, audio, UI and VFX unchanged; rollback is `devtools/qcunitv81/rollback_qcguardv81_s2.json`, ids are in `devtools/qcunitv81/asset_ids_v81_stage2.json`, and no parts or proxies are added (Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000); details in `docs/QC_UNITS_V81.md`. The 0.98.0 Unit Looks Stage 2 release uploads 10 new unit accessory models to group 5809182 (all Approved) and swaps their accessory meshes in `Place1.rbxl` with 10 new `ServerStorage` modules: p4-01, p1-03, p5-03, p2-06, p4-03, p6-07, p5-04, p4-07, p3-06 and p3-04 (accessory triangles 2,324 to 2,964, 27,748 total, body 192 each); every R15 body table is byte-identical, the old active model ids stay as `legacy`, the rollback manifest is `devtools/qcunitv81/rollback_qcunitv81_s2.json`, and the ids are in `devtools/qcunitv81/asset_ids_v81_stage2.json`; terrain stage 2 stays unapplied, movement, guardians, ground, audio, UI and VFX are unchanged, and no parts or proxies are added (Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000); details in `docs/QC_UNITS_V81.md`. The 0.97.0 Effects release installs the 12 VFX V81 effects into `ReplicatedStorage.VfxV81` and wires them into seven place scripts with 25 anchored edits: hatch burst and ground ring, rare hatch flare and card sheen, guardian wake smoke and ring, guardian catch snatch, dash whip, sale coin spray, rebirth pillar and ring, and treadmill train sparks; all effects are one-shot, at most one invisible host part per live effect, and off in Slow Mode; the guardian gantry sign now reads 1.5s and 2.5 studs to match the live guardian numbers; movement numbers, guardian numbers, units, ground, audio levels and UI art are unchanged, no new asset ids or uploads, and part and proxy totals stay Workspace 1,926 parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000; VFX module tests 35/35, wiring tests 9/9, terrain stage 2, unit stage 2 uploads and guardian stage 2 uploads stay unapplied. Details in `docs/VFX_V81.md`. The 0.96.0 Guardian Fairness release applies Guardian QC pass V81 stage 1 only to `Place1.rbxl`: 5 anchored edits to `GameConfig` and `GameServer` set guardian wake 1 -> 1.5 s, chase speed 14 -> 12 studs/s and catch radius 3.5 -> 2.5 studs, and add a 20 s chase cap, a 40-stud give-up distance and a 16-stud safe spawn room; the fairness numbers U1 to U7 hold (24 no-dash routes fair, 24 first-dash routes escape, a dash away always escapes) and Overdrive stays +15% after 12 s (13.8 studs/s vs carry 12.8); movement numbers (dash 60/0.6 and the rest), units, ground, audio, UI, guardian rigs and R15 bodies are unchanged, and no new parts or instances are added (parts stay Workspace 1,926, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000); guardian stage 2 accessory uploads stay unuploaded, and VFX wiring, terrain stage 2 and unit stage 2 uploads stay unapplied. Details in `docs/QC_GUARDIANS_V81.md`. The 0.95.0 Movement Feel release applies Movement Feel QC round 2 (V81) stages 1 and 2 to `Place1.rbxl`: 38 edits to `MovementMath` and `MovementClient` only set the dash to 60 studs over 0.60 s (launch 132, cruise 116 for 0.30 s, slide-out 0.20 s down to 4, cooldown 1.35 s, roll 18 degrees), ground accel 52, friction 40, air 24, drag 4, slide 32 for 0.60 s, landing dip 1.15 with speed keep 0.82, step-up 2.4, wall run 27 for 1.15 s and wall jump 56/30/10; anti-teleport stays 42 studs/s normal and 142 studs/s inside a 0.95 s dash window; no new asset ids or uploads and no instance or part added (parts stay Workspace 1,926, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000); guardian speed, catch distance, chase timing, units, ground, audio numbers and gameplay numbers are unchanged, SLOW MODE stays a graphics-only toggle, and terrain stage 2, unit stage 2 uploads, guardian stage 1 and VFX wiring stay unapplied. Details in `docs/QC_MOVEMENT_V81.md`. The 0.94.0 Audio Mix release applies the Audio QC pass (V81) to `Place1.rbxl`: 11 edits to existing sound settings and playback code in `AudioLogic`, `AudioController`, `GameServer` and `HatchServer` balance 45 sounds across 12 families, shorten the coin, footstep, whoosh and struggle_tick gaps, make gate_locked play one cue, add the Overdrive and pack secured cues, and let the music crossfade carry the music gain; no new asset ids or uploads and no instance or part added (parts stay Workspace 1,926, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000); gameplay numbers, terrain stage 2, unit stage 2 uploads, movement QC, guardian stage 1 and VFX wiring stay unapplied. Details in `docs/QC_AUDIO_V81.md`. The 0.93.0 UI Wiring release applies UI wiring round 2 (V82) to `Place1.rbxl`: `HudClient`, `PropClient` and `TreadmillClient` now draw the 45 approved panel art images on the toast, hatch result pop-up, coin pop, daily reward card, welcome-back and return cards, HUD top bar, gate banner and speed prompt, altar sign, plot board, zone label, treadmill plate, speed ring label and helper station label, and the SETTINGS toggle uses the on/off images; every helper falls back to the plain vector look when an id is 0, and no instance or part is added (parts stay Workspace 1,926, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000); terrain stage 2, unit stage 2 uploads, movement QC, audio QC, guardian stage 1 and VFX wiring stay unapplied. Details in `docs/UI_WIRE_V82.md`. The 0.92.0 Ground Fix release applies Ground and Terrain QC stage 1 to `Place1.rbxl`: 378 property edits on 297 parts close the 2-stud lane seams, align the curbs to the road edge, fix partial texture tiles, extend the paths to the lane ends, ground the guardian nests, seat the plot pads and fence hardware, move the p5 wall off the path and fix the hub floor tiles, with no parts added or removed and no proxies added; part and proxy totals stay Workspace 1,926 parts, total 2,819 / 3,000 and draw-call proxies 2,830 / 3,000; terrain stage 2, unit stage 2 uploads, movement QC, audio QC, guardian stage 1 and VFX wiring stay unapplied. Details in `docs/QC_TERRAIN_V81.md`. The 0.91.0 Unit Colours release applies Unit Look QC stage 1 to 15 units in `Place1.rbxl`: 60 change records and 75 part paint rows add a rarity-accent recolour, a body-contrast tint, a white matte hair fix and one part swap per unit, with no new parts, no new asset ids and no uploads; the R15 body stays untouched, the 3,000 accessory triangle cap holds, part and proxy totals stay Workspace 1,926 parts, total 2,819 / 3,000 and draw-call proxies 2,830 / 3,000; terrain QC, movement QC, audio QC, guardian stage 1, VFX wiring and UI wire rounds stay unapplied. Details in `docs/QC_UNITS_V81.md`. The 0.90.0 Perf Headroom release applies the V81 perf merge/delete pass and the QCTreesV80 stage 3 zone layer: 163 parts and 163 proxies freed (Workspace 2,071 -> 1,908; total 2,964 -> 2,801; proxies 2,975 -> 2,812), then `ZoneNatureV80` adds 18 parts for a final 1,926 Workspace parts, total 2,819 / 3,000, draw-call proxies 2,830 / 3,000 (perfv44 2,820 / 2,831); movement QC and VFX stay unapplied. Details in `docs/PERF_HEADROOM_V81.md` and `docs/QC_TREES_V80.md`. The 0.89.0 UI Wire release applies the V81 panel wiring to `Place1.rbxl`: `GuiTheme` and `HudClient` are the only two ModuleScript sources changed, no instance or part is added (part budget stays 2,964 / 3,000), and the HUD panels now draw the 9-slice frames and 24 icons through `GuiTheme.Art.Wire` and the `ARTW` helper from the 45 approved ids, with a 13 px text floor and a 44 px close button; the movement QC, performance headroom, VFX and tree stage 3 place changes stay unapplied. Details in `docs/UI_WIRE_V81.md`. The 0.88.0 UI Art Upload release puts all 45 UI panel art PNGs on Roblox group 5809182 (all Approved: 21 nine-slice frames and 24 icons from `assets/ui_v81/`), records every id in `devtools/uiv81/asset_ids.json` and fills `GuiTheme.Art.AssetIds`; the place patches one ModuleScript source only (`ReplicatedStorage.GuiTheme`), adds no parts or instances (part budget stays 2,964 / 3,000), and `HudClient` still draws its vector look until the next wiring pass. Details in `devtools/uiv81/README.md`. The 0.87.0 Hatch, Guardian and Player Clips release uploads and maps the remaining 14 ANIM_V81 clips to group 5809182 (all Approved, two-pass upload): units play the hatch chain `hatch_pop_v81` (`89410383494932`) -> `hatch_land_v81` (`131641605717217`) -> `celebrate_v81` (`130724089273505`, Rare+ after the chain) plus `carry_card_v81` (`121557659401402`), with rig variation applied once at spawn; guardians play the `GuardianWakeChain` `guardian_wake_v81` (`135967320626358`) -> `guardian_roar_v81` (`128364427078931`), chase and overdrive on `guardian_chase_v81` (`77657303194824`) with the guardianPlayback speed scale, and `guardian_catch_v81` (`91424825045411`) on catch; players play the six heavy clips `player_sprint_heavy_v81` (`89521406459027`), `player_slide_heavy_v81` (`108473292188389`), `player_dodge_heavy_v81` (`108727425215184`), `player_wall_run_v81` (`127015713597623`), `player_land_heavy_v81` (`85412154954566`) and `player_double_jump_v81` (`79935207032511`). Every old clip name stays as fallback, rigs stay standard R15 plus accessories, no new parts/GUI/audio and no Robux or paid items; details in `docs/ANIM_V81.md` and `docs/ANIM_PLAYER_V81.md`. The 0.86.0 New Trees release applies the Trees and Nature QC pass to the base yard: 251 old Part trees, bushes and palms (49,716 triangles, 42 Ball parts) are replaced by 32 prop folders with 236 mesh Parts (12 Manhwa Oak, Spire Poplar, Leaning Fork and Frond Palm trees, 14 bushes and 6 rocks; 6,612 triangles, 0 Ball parts) and 257 Texture children from 10 existing textures; Workspace parts 2,086 -> 2,071, total 2,964 / 3,000 and draw-call proxies 2,975 / 3,000; details in `docs/QC_TREES_V80.md`. The 0.85.0 Heavy Idle and Walk release adds two new unit animation clips, `idle_heavy_v81` and `walk_heavy_v81`: every unit now stands with a lower, slower breath and walks with a heavy dip, loaded through the Animator with the stock R15 clips as fallback; details in `docs/ANIM_V81.md`. The 0.84.0 Economy Stations release applies the Economy Stations Look Pass to the eight station families (17 placements): navy glass bodies with cyan edge glow and blue trim, screens at eye line, counters at hand height, and a roof or hood you can walk under; 78 new parts replace 78 old ones, so Workspace stays 2,086 parts, total stays 2,979 / 3,000 and draw-call proxies are 2,990 / 3,000 (down 2 from 2,992); details in `docs/STATIONS_V80.md`. The 0.83.0 Zone Dressing release applies the Zone Sections Dressing Pass V80 to the six speed zones: 36 new decorative Part props (kerb kiosks, racks, crates and lanterns) plus 24 reskinned curb lanterns and lane glyph plates and 12 wall banners, for 72 props placed in two kerb bands with no new asset ids; Workspace parts 2,050 -> 2,086, total 2,979 / 3,000 and draw-call proxies 2,992 / 3,000; details in `docs/ZONEDRESS_V80.md`. The 0.82.0 Model Scale Pass release scales the 3 Studio Assistant helpers to full R15 height (5.4572 studs), the treadmill, rebirth altar and manhwa stall x1.6, the zone-art and static benches to 2.5 studs tall and the static bins x1.6, and moves the treadmill plate, altar sign and helper guide anchors to match; details in `docs/SCALE_V80.md`. The 0.81.0 UI Text and Voice release applies the UI Text V80 pass (sentence-case labels, Montserrat SemiBold and Medium fonts, full commas under 10,000 with compact K/M/B/T above, × multipliers, timers without "In ", raw touch labels Pull, Train, Sprint, Slide, Dodge and ring label Hold, 13 px floor, the +$30/s · 1 assistant helper line, pack-info Zone/Cards/Chance per card rows, assistant board prices matching GameConfig and gate 1 Open to all; details in `docs/UI_TEXT_V80.md`). The 0.80.0 World Merge release lands the Terrain Ground Pass (textured zone lane ground in `Workspace.MapAdditions.Terrain`, 120 parts and 17 uploaded textures, 140 old ground parts removed, 53 hub parts restyled), the Safe Zone and Plots Pass (58 decorative ring parts removed, 74 new parts and 17 navy glass signs on the safe zone and 5-plot home row) and the Lighting and Atmosphere Pass (blue hour safe-zone profile stored in Lighting, seven zone looks blended by `AtmosClient`, 28 ZoneAtmos glow hosts off at rest, SLOW MODE turns the glow lights, bloom and sun rays off). The 0.79.0 Movement and Dash Pass release turns the dodge into a 50-stud dash over 0.50 s (140 studs/s launch, 108 cruise, 108-to-12 slide-out; 1.2 s cooldown, 0.3 s i-frames, one air dash per jump) and deepens movement with real ground acceleration (64 studs/s^2) and friction (48), air control (28) and drag (6) that keep momentum through jumps and landings, a slide that keeps entry speed and can lead into a dash, 2-stud step-up, a 0.14 s jump buffer with 0.12 s coyote time, a tightened wall run (1.0 s, dot 0.30, 0.25 s cooldown), double jump assist, landing squash with `player_land` and a scaled camera dip, sprint lean and dash FOV kick, dash trail/dust, dash whoosh and landing thud; the normal anti-teleport cap stays 42 studs/s and rises to 150 studs/s only inside the server-stamped 0.85 s dash window; the before/after numbers are in `docs/MOVEMENT_V79.md`. The 0.78.0 Guardian Accessories Pass release converts all 6 zone guardians (g1..g6) to the standard Roblox R15 body (plain 192-triangle body, 15 canonical joints) with all guardian modelling as accessory-only meshes under 3,000 accessory triangles per guardian (highest 2,996 on g3); silhouettes, colours, ids, names, clip names, chase speed, wake time, catch range, scales and heights stay the same, the gate now checks all 61 characters (55 units + 6 guardians), and the guardian table, clips and commands are in `docs/R15_ACCESSORIES_V78.md`. The 0.77.0 R15 Accessories Packs 2 to 6 release converts the remaining 46 units (all of p2 Bookstore Pack, p3 Print Run Pack, p4 Studio Pack, p5 Archive Pack and p6 Finale Pack) to the standard Roblox R15 body plus accessory-only hair, clothes, face and extras welded to the correct R15 parts, so all 55 units are converted; the `accessories-v76` gate now checks all 55 units and the animation clips celebrate, carry_card and struggle_pull, and the numbers, complex-outfit notes and commands are in `docs/R15_ACCESSORIES_V77.md`. The 0.76.0 R15 Base Plus Accessories release converted the p1 Newsstand Pack (p1-01..p1-09) to the same pipeline, with a new `accessories-v76` gate check and negative test, and the numbers and commands in `docs/R15_ACCESSORIES_V76.md`; same ids, prices, income, odds, saves, colours, silhouette and height. The 0.75.0 R15 Rig Audit removes the last R6 rigs, rebuilds the HatchServer fallback unit rig as standard R15, adds the `rig-audit` gate check and negative test, and records the full table in `docs/RIGS_V75.md`; same gameplay numbers and look. The 0.74.0 Fair Play Follow-up keeps the same HUD look and gameplay numbers and closes the three open 0.68.0 items: a server-side anti-teleport check (snap back to the server's own last trusted position when a step is faster than Speed allows plus a short phone lag allowance), `UpdateAsync` leaderboard writes with a max merge so two servers cannot clobber a rank, and a daily-reset clock skew guard (the saved day never rolls backward and a new day starts 10 s after UTC midnight); the numbers and limits are in `docs/FAIRPLAY_V74.md`. The 0.73.0 Zone Music Loop Pass adds six seamless stereo zone music loops, one per zone (62-77 s, -18 LUFS), wired in the place with a 1.5 s crossfade; the track ids, lengths, loudness and seam numbers are in `docs/MUSIC_V73.md`. The 0.72.0 Promo Refresh was art and docs only: it re-renders the promo images and videos with the live numbers, and the live build stays 0.71.0 (Roblox v64). The 0.70.0 late game pacing pass stretches the late trail, summon, Producer and treadmill costs and raises the buried pack tail odds so owning everything takes about 10 active hours; the before/after numbers and every changed value are in `docs/PACING_V70.md`. The 0.69.0 save soak and rejoin test keeps the same HUD look and gameplay numbers and proves the saves with 400 seeded sessions on the real save and load code, plus a schema guard and a 0.61.0-save load test; the numbers and the one save-builder fault it fixed are in `docs/SAVE_SOAK_V69.md`. The 0.68.0 exploit and fair play audit keeps the same HUD look and gameplay numbers and closes the last server-authority gaps (summon cooldown saved across rejoin, Rebirth Altar, treadmill and Helper ring reach checks, pack-take prompt rate limit); the tables are in `docs/FAIRPLAY_V68.md`. The 0.66.0 docs refresh was a full-screen HUD re-check of the 0.65.0 build (Roblox v59). The 0.67.0 phone performance recheck keeps the same HUD look and gameplay numbers and cuts server hot spots (see `docs/PERF_V67.md`).

## The loop

1. Run down a zone lane. Each of the six zones has one buried card pack, one pack stand and a sleeping guardian.
2. Hold E on PC or PULL on phone within 7 studs of the buried pack for 2.5 seconds. If you let go, the ring drains at 0.5 per second, or 2 seconds from full to empty. Finishing the pull puts one card in your hand, rolled from that pack's odds, and wakes the guardian after 1 second. The buried pack restocks 15 seconds later.
3. Run to the Safe Zone. Carrying a card or a pack cuts your walk speed by 20% once you own your first unit (no carry slow before that) and until you buy Grip. A guardian chases at 12 studs per second, catches within 2.5 studs, and enters Overdrive after 12 seconds of chase at +15% speed, or 13.8 studs per second. Leave the zone or place the card to end the chase. If you are caught, a carried card is lost and a carried pack returns to its stand.
4. Or take a pack from a zone stand. Carry it into the base yard past the SAFE ZONE line and it is secured in your carried packs list. The stand restocks 5 seconds after a pack is secured.
5. On your own plot, click or tap the ground. With a card in hand, you place the card and start a 30-second hatch. With empty hands, you open your first secured pack and add its cards to your card collection.
6. When the 30-second hatch finishes, it bursts and adds one unit of that card to your plot. The unit walks around your plot and earns coins every second. If you leave before the timer ends, the hatch is cancelled and no unit is made.
7. Spend coins on treadmill levels, upgrades, Studio Assistant helpers, movement trails and summons. Train Speed to pass the zone gates. At 1,000 Speed you can rebirth for +25% income.

## Zones and guardians

| Zone | Zone name | Pack | Featured title | Guardian | Speed to enter |
| --- | --- | --- | --- | --- | --- |
| 1 | Newsstand Alley | Newsstand Pack (9 cards) | The Sound of Your Heart | Newsstand Golem | 0 |
| 2 | Bookstore Row | Bookstore Pack (9 cards) | Lookism | Hallway Tyrant | 100 |
| 3 | Print House | Print Run Pack (9 cards) | Wind Breaker | Courier Cyclone | 200 |
| 4 | Webtoon Studio | Studio Pack (9 cards) | Noblesse | Midnight Regent | 300 |
| 5 | Archive Tower | Archive Pack (9 cards) | Tower of God | Tower Warden | 400 |
| 6 | Finale Spire | Finale Pack (10 cards) | Solo Leveling | Shadow Gatekeeper | 500 |

Guardian facts:

- Each guardian is a standard Roblox R15 rig scaled 1.9 to 2.1 times the 5.46-stud height of a unit (10.37 to 11.46 studs tall); with its huge back shape the top reaches 11.9 to 13.2 studs, about 2.2 to 2.4 times a unit. Guardians have 16 body parts and 15 joints, plus accessory parts, with idle, walk and run animations. Each guardian picks its own existing clip and speed for the wake roar, the chase and the card-carry return. They have no attack animations.
- Guardians sleep until someone takes a pack or card in their zone. Stand packs wake them in a real 1.5 seconds; a buried card wakes them in 2.2 seconds. They chase at 12 studs per second.
- A catch happens within 2.5 studs. If a chase lasts 12 seconds, the guardian enters Overdrive and moves 15% faster, at 13.8 studs per second. A caught pack goes back on its stand; a caught card is lost. A real escaped chase pays +10 coins when you cross Z 380.
- A dash moves 50 studs in 0.50 seconds (launch burst, cruise, then slide-out), makes you immune to a catch for 0.3 seconds and works in the air once per jump. Cooldown is 1.2 seconds. Ground acceleration is 64 studs/s^2, friction 48, air control 28, air drag 6; 2-stud curbs step up, jumps buffer for 0.14 s after a press and coyote time is 0.12 s. Full numbers: `docs/MOVEMENT_V79.md`.
- A guardian returns home when you leave its zone, place the card, or get caught. Leaving its zone or placing the card ends the chase safely.
- If a guardian catches you, a carried card is lost and a carried pack returns to its stand. You respawn in the base yard.

### Buried packs and pack stands

Both use the same six packs, but they roll cards in different ways.

- **Buried pack:** one per zone. One card is rolled using the pack's rarity odds. The Luck upgrade does not change buried pack rolls.
- **Pack stand:** one per zone. The stand restocks 5 seconds after a secured pack is taken. Opening the pack on your plot gives the fixed card counts in the pack shape. Luck gives each card in a stand pack a chance to move up one rarity.

Rarity order is Common, Rare, Epic, Legendary, Mythic.

| Pack | Stand pack shape (Common/Rare/Epic/Legendary/Mythic) | Buried card odds, percent (Common/Rare/Epic/Legendary/Mythic) |
| --- | --- | --- |
| Newsstand Pack | 3/2/2/1/1 | 66.5/25/6/1.5/1.0 |
| Bookstore Pack | 3/2/2/1/1 | 45/34/14/5.0/2.0 |
| Print Run Pack | 3/2/2/1/1 | 30/38/22/8.5/1.5 |
| Studio Pack | 3/2/2/1/1 | 18/32/33/14/3 |
| Archive Pack | 3/2/2/1/1 | 14/21/38/20/7 |
| Finale Pack | 0/2/3/3/2 | 0/10/35/40/15 |

The Finale Pack has no Common cards. The other five packs have 9 cards each and the Finale Pack has 10, for 55 cards in total.

## Speed and gates

Speed is a progression stat. It opens gates and unlocks rebirth, but it does not change how fast you walk, sprint, slide or dodge. Base walk speed is 16 studs per second, sprint is 1.5x for 24 studs per second, slide is 34 studs per second, and dodge covers 7 studs in 0.25 seconds.

| Gate | Zone name | Speed needed |
| --- | --- | --- |
| Zone 1 | Newsstand Alley | 0 |
| Zone 2 | Bookstore Row | 100 |
| Zone 3 | Print House | 200 |
| Zone 4 | Webtoon Studio | 300 |
| Zone 5 | Archive Tower | 400 |
| Zone 6 | Finale Spire | 500 |

You gain Speed in two ways:

- Train on your plot treadmill. Each filled 3-second bar pays 3 seconds of your training rate: 0.2 Speed per second, plus 0.02 per Treadmill upgrade level, plus 0.02 per treadmill level.
- Buy a treadmill level. The Speed gain for that level is added to your Speed at once.

Your Speed resets to 0 when you rebirth. Your treadmill level stays.

## Treadmill levels

Every plot has one treadmill in the right front pocket, between the plot fence and the walkway, turned across the plot front so you see it when you come home with a card. The console faces the gate. Stand on your own deck and hold E on PC or TRAIN on phone. One player trains on a treadmill at a time. A full bar takes 3 seconds and pays `3 x (0.2 + 0.02 x Treadmill upgrade level + 0.02 x treadmill level)` Speed. At the very start, with no upgrades and treadmill level 0, one bar pays 0.6 Speed.

Next to the treadmill is a lit cyan Speed ring on the floor. Its floating label shows your current level, the next Speed upgrade and its coin price (for example `SPEED UPGRADE · LV 0` / `NEXT $170  +31 SPEED` / `STEP INTO THE RING`). Step into the ring once to buy the next level; step out and in again to buy another. At the max level it reads `SPEED UPGRADE · MAX`. The treadmill prompt (F on PC, tap on phone) and the Speed panel still work. The belt animation, upgrade math and saved treadmill level are unchanged. The ring sits clear of the gate path, hatch ring, pedestal, base board and plot fence.

The cost to go from treadmill level L to L + 1 is `120 + 50 x (L + 1)^2` coins. The Speed gained when reaching level L is `L^2 + 10 x L + 20`.

| Level | Cost for this level | Speed gained | Total Speed from treadmill levels |
| --- | --- | --- | --- |
| 1 | 170 | +31 | 31 |
| 2 | 320 | +44 | 75 |
| 3 | 570 | +59 | 134 |
| 4 | 920 | +76 | 210 |
| 5 | 1,370 | +95 | 305 |
| 6 | 1,920 | +116 | 421 |

Reaching level 6 costs 5,270 coins in total and gives 421 Speed from the levels alone. The treadmill's maximum level is 35, which gives 21,910 Speed in total. Level 25 costs 33,920 coins and the last level, 34 to 35, costs 61,370 coins; all 35 levels cost 749,700 coins in total. Levels 1 to 25 cost and give the same as before 0.70.0. Higher levels also make the belt move faster, brighten the side strips and add speed lines from level 2.

Buy levels from the Speed panel or treadmill panel, or use the treadmill prompt: F on PC, or tap the prompt on phone. The treadmill level is kept on rebirth.

## Trails

Open the TRAILS panel from the TRAILS button beside SLOW MODE. Each trail is a coin-only, buy-once ribbon that shows behind your character only while you sprint, slide, dodge or wall run. Walking and standing still show nothing, and a new save starts with no trail equipped. Tap BUY to unlock a trail, then tap EQUIP to wear it. Only one trail can be equipped at a time, and your owned trails and equipped trail are saved.

| Trail | Tier | Colour | Price (coins) | Look |
| --- | --- | --- | --- | --- |
| Dust Runner | Common | `#8E98A6` | 2,500 | Short soft smoke ribbon |
| Tide Dash | Rare | `#4A8BE0` | 30,000 | Clean blue streak line |
| Violet Pulse | Epic | `#9B5CF0` | 100,000 | Thin long speed stripes |
| Solar Streak | Legendary | `#F2B93B` | 220,000 | Wide glowing gold band |
| Crimson Break | Mythic | `#E0362F` | 380,000 | Widest swirl with hot sparks |

SLOW MODE hides all trail particles and ribbons, keeps movement speed exactly the same, and keeps the TRAILS panel previews still. Trails cost game coins only; there are no Robux trails or paid items.

## Summons

Open the SUMMON panel from the SUMMON button beside TRAILS. Each summon is a coin-only, buy-once helper that reuses an uploaded character model. Tap BUY to unlock it, then tap CALL to send it out. Only owned summons can be called. The card shows the price (or OWNED), a CALL button, and the live active or cooldown timer.

| Summon | Title | Tier | Price (coins) | Role |
| --- | --- | --- | --- | --- |
| Teenage Mercenary | Teenage Mercenary | Rare | 5,000 | Heavy shield guard |
| GOSU | GOSU | Epic | 60,000 | Hooded staff caster |
| The Breaker | The Breaker | Legendary | 260,000 | Heavy helm blade master |

A called summon spawns beside you as a server-owned NPC for 20 seconds. It runs to the nearest guardian, taunts it, and holds its attention at 8 studs. That one guardian chases the summon instead of you for the rest of the call, up to 20 seconds. When the call ends, the summon plays a small vanish effect and disappears, and the guardian returns to its normal chase, or goes home if it lost its target. The risk and the card stay yours: one guardian is distracted per summon, and you can still be caught by another guardian.

One summon can be active per player. Each summon has a 60-second cooldown that starts when called. A fast double tap only calls once. If you leave the game, your active summon disappears and its guardian returns to normal. Slow Mode still shows the summon rig, but caps its particles. Summons and cooldowns are checked on the server and saved per player as `summons = { owned }`; old saves start with nothing owned and no errors. Summons cost game coins only; there are no Robux summons or paid items.

## Upgrade board

The Upgrade Board has four upgrades. Each one has its own level cap. The cost for the next level is `base cost x growth^current level`.

| Upgrade | Base cost | Growth per level | Max level | Effect per level |
| --- | --- | --- | --- | --- |
| Treadmill | 100 | x2 | 25 | +0.02 Speed per second while training on your treadmill. |
| Grip | 150 | x2 | 4 | Reduces carry slowdown by 5 percentage points. |
| Luck | 200 | x2 | 8 | +5% chance per card in a stand pack to move up one rarity. |
| Shelf | 400 | x1.6 | 25 | +12% card collection income. |

- **Grip:** carry slowdown starts at 20% once the player owns a first unit (no carry slow before that, `GameConfig.CarrySlowMinUnits = 1`). At Grip level 4 the slowdown is 0%, and the upgrade is at its max level.
- **Luck:** the chance is capped at +40% at Luck level 8, which is the max level. Luck applies to stand packs only, not buried cards.
- **Shelf:** at level 25, the max level, the bonus is +300% card collection income. Shelf does not increase unit income or helper income.
- **Treadmill:** at level 25, the max level, it adds +0.50 Speed per second while training, on top of your base rate and treadmill level.
- All four upgrade levels reset to 0 on rebirth.

## Packs, cards and income

Your coins per second are:

`((card collection income x (1 + 0.12 x Shelf level)) + unit income) x (1 + 0.25 x rebirths) + helper income`

Coins are added every 1 second.

Base income for a card or unit at rank 1 depends on rarity:

| Rarity | Income per second at rank 1 |
| --- | --- |
| Common | 1 |
| Rare | 1.5 |
| Epic | 3 |
| Legendary | 7 |
| Mythic | 15 |

Ranks run from 1 to 5 and use these multipliers:

| Rank | Multiplier |
| --- | --- |
| 1 | 1.00 |
| 2 | 1.20 |
| 3 | 1.45 |
| 4 | 1.75 |
| 5 | 2.10 |

Opening a stand pack adds every rolled card to your card collection. Extra copies raise that card's rank, up to rank 5. A card in your collection pays once at its rank, not once per copy, so copies beyond the fifth add no card collection income. For example, 3 copies of a Common card are rank 3 and pay 1.45 coins per second before multipliers. Shelf and rebirth multiply card collection income.

A buried card does not go into your card collection. It hatches into a unit, and units earn separately as described below. The INDEX panel lists all 55 cards by pack; it does not track which cards you own.

## Helpers

Studio Assistant helpers pay coins every second. You can own one helper at a time. A higher tier replaces the old one, and an upgrade costs the new helper's full price minus the price of the helper you already own.

| Helper | Full price | Cost to upgrade from the previous tier | Income |
| --- | --- | --- | --- |
| Intern | 1,000 coins | 1,000 coins | +1 coin per second |
| Editor | 15,000 coins | 14,000 coins | +10 coins per second |
| Producer | 280,000 coins | 265,000 coins | +30 coins per second |

- Going straight from Intern to Producer costs 279,000 coins.
- Helpers are a small bonus on top of unit income. Full payback is 1,000 s for Intern, 1,500 s for Editor and 9,333 s for Producer; upgrading Intern to Editor takes 1,556 s to pay back (+$9/s for $14,000) and Editor to Producer takes 13,250 s (+$20/s for $265,000). Hatching a unit takes 30 s, so units stay the main earner.
- You cannot downgrade to a lower tier.
- Helper income is flat. It is added after Shelf and rebirth multipliers, so it is not multiplied by either one.
- Your helper stays on rebirth and appears as a real Intern, Editor or Producer character standing on the Helper Station in your plot front, beside the treadmill.
- The Helper Station has its own lit ring on the floor in front of it. The floating label shows the tier, current income per second, next tier price and what it adds (for example `HELPER · INTERN` / `NOW +$1/s` / `NEXT EDITOR $14,000` / `ADDS +$9/s · STEP IN`). Step into the ring once to hire or upgrade; step out and in again to buy the next tier.
- Visitors to your plot see the station's tier and `OWN PLOT TO UPGRADE` on its label.
- Buy or upgrade helpers from the STUDIO ASSISTANTS panel, the Helper Stand prompt, or the Helper ring on your plot.
- Old saves keep their helper tier and pay at the new rate after this update.

## Rebirth

Rebirth needs 1,000 Speed. You can start it from the REBIRTH panel or the Rebirth Altar prompt, and you must confirm.

- **Resets:** Speed to 0, coins to 0, and all four upgrade levels to 0.
- **Keeps:** card collection and card ranks, units, treadmill level, packs opened, carried packs, helper and rebirth count.
- **Bonus:** each rebirth adds +25% income to card collection and units. The multiplier is `1 + 0.25 x rebirths`, added not multiplied. It is x1.25 after 1 rebirth, x1.50 after 2, x2.00 after 4 and x3.50 after 10.
- The rebirth multiplier does not apply to helper income.

## Units and selling

Hatching a card adds one unit of that card to your plot. A unit earns its card's base income times its rank multiplier times the rebirth multiplier.

- **Rank:** the first copy of a card hatches at rank 1. Hatching a duplicate raises every unit of that same card by one rank, up to rank 5. Each unit still earns its own income. For example, 2 Mythic units at rank 2 each earn 18 coins per second, for 36 coins per second before rebirth.
- **Income:** unit income is multiplied by rebirths but not by Shelf.
- **Plot model cap:** up to 12 unit models can be shown on one plot. More units can still be saved and keep earning coins. If 12 models are already shown, the UNITS panel will not show another unit until you hide one.
- **Saved unit cap:** up to 200 units can be saved per player. A hatch at the 200 cap does not add a saved unit.
- **Movement:** unit models stay within 16 studs of the plot center. They walk at 5 studs per second and run at 8 studs per second when their target is at least 9 studs away.
- **UNITS panel:** units are sorted by income, highest first. Each card shows its real R15 unit model in a ViewportFrame, idling and slowly turning (one turn every 7 seconds), with the card back and frame drawn in its tier accent: Common `#8E98A6`, Rare `#4A8BE0`, Epic `#9B5CF0`, Legendary `#F2B93B`, Mythic `#E0362F`. Up to 6 visible cards keep live 3D viewers (1 detail viewer + 5 cards); off-screen viewers stop rendering and are cleaned up. Tap a card for the unit detail page: a bigger live viewer with the unit name, tier, rank and income per second under it, plus BACK, HIDE or SHOW, and SELL when you own a duplicate. In SLOW MODE cards show a pre-rendered still image instead of a live turn. Titles stay plain text; no cover art. HIDE removes the model from your plot but the unit keeps earning coins. The panel uses 2 columns on phone and 4 on PC.
- **SHOP & SELL panel:** also lists up to 24 duplicate units with SELL buttons.

Selling a duplicate pays 25% of its hatch value, where hatch value is card income x 40. Sell value depends on rarity, not rank.

| Rarity | Sell value |
| --- | --- |
| Common | 10 coins |
| Rare | 15 coins |
| Epic | 30 coins |
| Legendary | 70 coins |
| Mythic | 150 coins |

Selling removes only the unit you sell. The last copy of a card can never be sold.

### Leaderboard and plot showcase

- **Base board:** a top 10 board stands on the east side of the spawn plaza at `(-146, 23.6, 416)`, facing the spawn pad. It shows rank, display name and income per second, refreshes every 15 seconds from the server score store and shows `NO SCORES YET` when the store is empty.
- **HUD panel:** the `LEADERBOARD` button sits next to `DAILY` in the top action row (4 x 2 grid on portrait and landscape phones). It opens a navy glass panel with the same top 10 and a pinned `YOUR RANK` footer at the bottom that always shows the player's own rank, name and income per second, even outside the top 10. The pinned rank shows `UNRANKED` when the player has no income per second yet.
- **Scores:** the game uses OrderedDataStore `ManhwaPackLeaderboard_v1`, keyed by UserId, with the value stored as income per second times 100 (integer hundredths). The server reads saved player data only, never a client-sent score, clamps every value to a finite non-negative number up to 1,000,000,000 per second, and does not publish a zero score. Each player's score is written at most once every 30 seconds with 3 tries and 1 s / 2 s backoff; a data store error keeps the last board and never stops play.
- **Plot pedestal:** each plot has a pedestal at its back-left corner. It shows the plot's best unit (highest income per second, including the owner's rebirth multiplier) as the real R15 model idling, with a small label showing the unit name, tier and income per second. The display updates when the best unit changes or the plot's owners change, and the old model is removed. Ties go to the lower unit id, then the lower owner UserId on a shared plot. No new model or image uploads are used for the board or pedestal.

### Movement animations

The player character uses six standard-R15 clips built for movement: run while sprinting (`player_sprint`), a low slide (`player_slide`) held for the slide length, a dodge roll (`player_dodge_roll`), a tilted wall run (`player_wall_run`), a double-jump tuck (`player_double_jump`) and a short land recovery (`player_land`). Each state plays one clip; when the state ends the custom track stops and the default Roblox animation set resumes. Clips have no root motion and no camera motion, and movement speeds, cooldowns and the camera are unchanged. In SLOW MODE only the run clip stays; the other five movement clips are dropped.

## FAQ

**Can I lose a unit?** No. Once the 30-second hatch finishes, the unit is saved. If you leave during the hatch, the hatch is cancelled and no unit is made.

**Does Speed make me run faster?** No. Speed only opens gates and unlocks rebirth. Walk, sprint, slide and dodge speeds do not change as your Speed stat rises.

**How do I open a pack?** Stand on your own plot with empty hands and click or tap the ground. If you are holding a card, place the card first.

**Does Luck help with buried packs?** No. Luck only gives cards in a stand pack a chance to move up one rarity. Buried cards use the pack's rarity odds.

**What happens when all 5 plots have owners?** Extra players share a plot, and the plot board shows SHARED. On a shared plot, only one player can train on the treadmill at a time. Each owner keeps their own treadmill level, and the treadmill model shows the highest level on that plot.

**Do helpers get stronger after rebirth?** No. Helper income is a flat amount and is not multiplied by rebirths or Shelf.

Featured manhwa titles are named as plain text. This game is not affiliated with or endorsed by the rights holders.
