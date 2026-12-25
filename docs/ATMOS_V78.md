# Lighting and Atmosphere Pass - 0.78.0 (Roblox v70)

Status: design, data and prototype renders only. `Place1.rbxl` was **not** edited, `publish.mjs` was **not** run, and the live place was **not** touched. The publisher chat merges this pass with `apply_atmosv78.luau` (section 10).

Goal: one dark navy world with cyan `#00d4ff` and blue `#1e90ff` light that matches the dark navy glass GUI (see `HUD_LOOK.md`). Each zone keeps its own manhwa identity and accent, but the sky, fog, exposure and glow light read as one place. The look is always readable on a phone and never dark enough to hide a guardian chasing you.

## 1. Rules this pass keeps

- Dark navy glass GUI stays. No GUI file is changed.
- Real manhwa titles stay plain text only (in the zone labels). No cover art.
- No PvP, no paid items, free packs only.
- One helper type: `Profile` in `AtmosClient`. No other type is added.
- Version labels use the 0.0.0 form (0.78.0, 0.76.0, 0.67.0, 0.43.0).
- No new asset ids. The existing Sky skybox ids stay.
- No change to Speed, coins, income, saves, remotes, prices or the HUD.
- SLOW MODE is only the low-graphics toggle. It never changes walk speed.

## 2. Readability floors (every zone, checked by `check_atmos.luau`)

| Setting | Floor | Why |
| --- | --- | --- |
| `Lighting.Brightness` | >= 2.20 | lane and props stay lit at dusk |
| `Lighting.OutdoorAmbient` | every channel >= 134 | shadows never go black |
| `Lighting.Ambient` | every channel >= 78 | faces turned away from the sun stay readable |
| `Lighting.ExposureCompensation` | 0.22 to 0.40 | dark navy mood without mud |
| `Lighting.FogStart` | >= 150 | a guardian 82 studs ahead gets 0% fog |
| `Lighting.FogEnd` | 560 to 900 | lane end (198 studs) gets <= 15% fog |
| `Atmosphere.Density` / `Haze` | <= 0.33 / 1.00 to 1.40 | haze tints sky, never hides play |
| `Bloom.Intensity` / `Threshold` | 0.90 to 1.15 / >= 0.90 | glow light lines only, no white wash |
| `ColorCorrection.Brightness` / `Contrast` | >= 0.04 / <= 0.12 | clear phone image |
| Any PointLight `Range` | <= 60 | local pools, no full-lane wash |

## 3. Files (all under `devtools/atmosv78/`)

| File | What it is |
| --- | --- |
| `atmos_profiles.json` | Source of truth: 7 profiles (safe, p1 to p6), SLOW MODE profile, 28 glow lights, floors, area map |
| `build_catalog.py` | Turns the JSON into `ReplicatedStorage.AtmosCatalog.luau` (data only, no code) |
| `StarterPlayer.StarterPlayerScripts.AtmosClient.luau` | Client LocalScript: blends the look per area, switches glow lights, handles SLOW MODE |
| `apply_atmosv78.luau` | Idempotent place tool. Dry run by default; `--apply` writes the place |
| `check_atmos.luau` | Pure catalog check: 394 checks (floors, lights, profiles, area map) |
| `render_atmos.py` | Ray-cast prototype renderer for `promo/atmos_v78/` |
| `inspect_atmos.luau`, `inspect_layout.luau`, `inspect_colors.luau` | Read-only place inspectors used for the real coordinates |

How the look changes at run time (`AtmosClient`, client only):

1. The place stores the **safe zone** profile in `Lighting`, `Sky`, `Atmosphere`, `Bloom`, `SunRays` and `ColorGrade`. So the first frame at spawn is already right, even before the script runs.
2. A 2 Hz `task.wait` timer reads the player position. No per-frame loop is added.
3. Area rule: safe zone when `z >= 380` (safe line) or `x` is outside the corridor `-262..-105`; else zone `pN = floor((376 - z) / 200) + 1`, clamped to 1..6.
4. A new area must read the same twice (0.5 s apart), so standing on a border cannot flicker. Then the look tweens over 0.8 s (Sine in/out).
5. Glow lights: only the current area's 4 lights are on. `MapAdditions.ZoneAtmos` has 7 folders (safe, p1..p6) with 4 invisible light host parts each.

## 4. Zone plans

Quick view: [contact sheet 390 px wide](../promo/atmos_v78/contact_sheet_390w.png) (phone sizes) and [contact sheet](../promo/atmos_v78/contact_sheet.png) (844x390 tiles).

| Zone | Manhwa (plain text) | Identity | Mood | Clock | Accent | Second |
| --- | --- | --- | --- | --- | --- | --- |
| p1 | The Sound of Your Heart | awning street | Golden Hour Market | 17:25 | `#FF8A2B` | `#FFD24A` |
| p2 | Lookism | school crosswalk hall | Blue Hour Study Hall | 18:15 | `#00D4FF` | `#F2F7FF` |
| p3 | Wind Breaker | ink and paper print floor | Ink Press Dusk | 18:35 | `#C8F53A` | `#FF6A3D` |
| p4 | Noblesse | violet carpet gallery | Violet Gallery Night | 18:55 | `#5B33D6` | `#E8C15A` |
| p5 | Tower of God | flagstone tower terraces | Harbor Mist Teal | 18:45 | `#14C7B0` | `#FFC94A` |
| p6 | Solo Leveling | obsidian rift walk | Crimson Rift Night | 19:20 | `#F0384B` | `#8B4DFF` |

All zones use the existing skybox (ids in section 8.3) with `CelestialBodiesShown = true`. The table below gives the sky body sizes and every lighting, fog and post value. "Atmo" is `Atmosphere` in this order: Density / Offset / Glare / Haze, then Color and Decay. "Grade" is `ColorCorrectionEffect`: Brightness / Contrast / Saturation, then TintColor. "Rays" is `SunRaysEffect`: Intensity / Spread.

| Zone | Sun / Moon / Stars | `Brightness` | `Ambient` | `OutdoorAmbient` | Exposure | EnvDiff / EnvSpec / Soft | Fog color | Fog start-end | Atmo | Bloom (on / I / S / T) | Rays | Grade |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| safe | 12 / 10 / 600 | 2.30 | `#5A6E92` | `#8FA8CE` | 0.25 | 0.85 / 0.65 / 0.25 | `#0B1C38` | 210-900 | 0.30 / 0.20 / 0.10 / 1.25, `#6FB4FF`, `#14325E` | true, 0.95, 24, 0.95 | 0.05 / 0.65 | +0.04 / +0.10 / +0.06, `#EEF6FF` |
| p1 | 16 / 10 / 500 | 2.50 | `#55617E` | `#A6928A` | 0.22 | 0.85 / 0.60 / 0.22 | `#1E1A33` | 160-620 | 0.28 / 0.15 / 0.12 / 1.15, `#FFB66B`, `#3A2440` | true, 1.00, 22, 1.00 | 0.10 / 0.75 | +0.04 / +0.10 / +0.16, `#FFF1E2` |
| p2 | 14 / 10 / 800 | 2.35 | `#566E96` | `#8FB4E0` | 0.25 | 0.90 / 0.75 / 0.25 | `#0A2142` | 170-680 | 0.30 / 0.18 / 0.10 / 1.20, `#7FD4FF`, `#10325E` | true, 1.05, 24, 0.95 | 0.06 / 0.70 | +0.05 / +0.10 / +0.18, `#EAF6FF` |
| p3 | 13 / 10 / 900 | 2.40 | `#58627C` | `#98A28C` | 0.28 | 0.85 / 0.65 / 0.25 | `#131F38` | 165-640 | 0.28 / 0.14 / 0.08 / 1.10, `#C6DC9A`, `#1D2B4A` | true, 1.00, 22, 0.98 | 0.07 / 0.70 | +0.04 / +0.11 / +0.20, `#F4FFEA` |
| p4 | 12 / 11 / 1100 | 2.25 | `#4F5680` | `#8A86C0` | 0.32 | 0.85 / 0.70 / 0.28 | `#140F33` | 160-600 | 0.30 / 0.16 / 0.08 / 1.15, `#9C86FF`, `#231A55` | true, 1.05, 24, 0.95 | 0.04 / 0.70 | +0.05 / +0.10 / +0.18, `#F1ECFF` |
| p5 | 13 / 10 / 900 | 2.30 | `#4E6A84` | `#86B8C2` | 0.30 | 0.90 / 0.70 / 0.26 | `#0A2733` | 150-580 | 0.32 / 0.20 / 0.10 / 1.35, `#7FE0D6`, `#0F3A4A` | true, 0.95, 22, 1.00 | 0.05 / 0.65 | +0.05 / +0.10 / +0.16, `#EAFFFB` |
| p6 | 11 / 12 / 1500 | 2.20 | `#524E74` | `#9488B0` | 0.38 | 0.90 / 0.75 / 0.30 | `#1B0F24` | 150-560 | 0.32 / 0.18 / 0.12 / 1.25, `#FF7A8A`, `#3A1638` | true, 1.10, 24, 0.92 | 0.03 / 0.60 | +0.06 / +0.10 / +0.16, `#FFECF0` |

### 4.1 Zone accent glow lights (ground and edges)

Every one of the 28 new lights is a `PointLight` named `Glow` in a 1x1x1 invisible anchored host part. All have `Shadows = false`, `Enabled = false` at rest. Ground lights sit 1.1 studs above the road surface (y 17.4); edge lights sit just inside the two road edges at y 21 (4.7 studs above the road), so they wash the kerb accent lines and canyon wall base. Lane facts: road x `-200.5..-166.5`, lane x `-264.5..-102.5`, floor y 16.2, walls to y 40.2, lane centre z = gate z - 89.

| Zone | Light | Where (x, y, z) | Color | Brightness | Range |
| --- | --- | --- | --- | --- | --- |
| safe | `Atmos_safe_SpawnW` | -206, 19.5, 410 | `#00D4FF` | 1.6 | 34 |
| safe | `Atmos_safe_SpawnE` | -161, 19.5, 410 | `#00D4FF` | 1.6 | 34 |
| safe | `Atmos_safe_Line` | -183.5, 19, 384 | `#1E90FF` | 1.7 | 38 |
| safe | `Atmos_safe_Avenue` | -183.5, 20, 470 | `#1E90FF` | 1.5 | 36 |
| p1 | `Atmos_p1_GroundA` | -191, 17.4, 332 | `#FF8A2B` | 1.8 | 30 |
| p1 | `Atmos_p1_GroundB` | -176, 17.4, 248 | `#FF8A2B` | 1.8 | 30 |
| p1 | `Atmos_p1_EdgeL` / `EdgeR` | -200.2 / -166.8, 21, 290 | `#FFD24A` | 1.25 | 26 |
| p2 | `Atmos_p2_GroundA` | -191, 17.4, 138 | `#00D4FF` | 1.8 | 32 |
| p2 | `Atmos_p2_GroundB` | -176, 17.4, 62 | `#00D4FF` | 1.8 | 32 |
| p2 | `Atmos_p2_EdgeL` / `EdgeR` | -200.2 / -166.8, 21, 100 | `#1E90FF` | 1.35 | 28 |
| p3 | `Atmos_p3_GroundA` | -191, 17.4, -80 | `#C8F53A` | 1.7 | 30 |
| p3 | `Atmos_p3_GroundB` | -176, 17.4, -152 | `#C8F53A` | 1.7 | 30 |
| p3 | `Atmos_p3_EdgeL` / `EdgeR` | -200.2 / -166.8, 21, -116 | `#FF6A3D` | 1.25 | 26 |
| p4 | `Atmos_p4_GroundA` | -191, 17.4, -290 | `#5B33D6` | 2.0 | 32 |
| p4 | `Atmos_p4_GroundB` | -176, 17.4, -356 | `#5B33D6` | 2.0 | 32 |
| p4 | `Atmos_p4_EdgeL` / `EdgeR` | -200.2 / -166.8, 21, -324 | `#E8C15A` | 1.20 | 26 |
| p5 | `Atmos_p5_GroundA` | -191, 17.4, -472 | `#14C7B0` | 1.8 | 32 |
| p5 | `Atmos_p5_GroundB` | -176, 17.4, -566 | `#14C7B0` | 1.8 | 32 |
| p5 | `Atmos_p5_EdgeL` / `EdgeR` | -200.2 / -166.8, 21, -524 | `#FFC94A` | 1.15 | 26 |
| p6 | `Atmos_p6_GroundA` | -191, 17.4, -690 | `#F0384B` | 2.0 | 34 |
| p6 | `Atmos_p6_GroundB` | -176, 17.4, -770 | `#F0384B` | 2.0 | 34 |
| p6 | `Atmos_p6_EdgeL` / `EdgeR` | -200.2 / -166.8, 21, -724 | `#8B4DFF` | 1.35 | 28 |

Ground lights follow the zone accent (p4 is a deep violet, so it uses the top of the allowed brightness). Edge lights use the zone's second colour, or blue `#1E90FF` in p2, so the road edges read as a frame around the accent pools. `Atmos_safe_SpawnW/E` are cyan `#00D4FF` and `Atmos_safe_Line/Avenue` are blue `#1E90FF`: the two colours of the GUI.

### 4.2 Zone mood notes

- **p1 Golden Hour Market (The Sound of Your Heart, awning street).** Last warm light of day. Warm magenta-brown fog `#1E1A33`, orange atmosphere and sun rays 0.10. The lane reads as a sunset street: orange pools on the road, yellow edge wash, warm tint `#FFF1E2`.
- **p2 Blue Hour Study Hall (Lookism, school crosswalk hall).** Deep blue hour. Fog `#0A2142`, cyan atmosphere, bright white crosswalk stripes under a cyan road runner. Cyan pools, blue edge wash. This zone is the reference for the GUI match and for the before/after image.
- **p3 Ink Press Dusk (Wind Breaker, ink and paper print floor).** Cool green-grey dusk. Fog `#131F38`, pale lime atmosphere, lime ground pools and red-orange edge wash. Exposure 0.28 keeps the dark green floor tiles open.
- **p4 Violet Gallery Night (Noblesse, violet carpet gallery).** Night gallery. Deep violet fog `#140F33`, lilac atmosphere, 1100 stars. Violet pools, gold edge wash. Exposure 0.32 and the top brightness of the new lights (2.0) keep the dark violet visible.
- **p5 Harbor Mist Teal (Tower of God, flagstone tower terraces).** Misty harbour evening. Teal fog `#0A2733`, haze 1.35 (the highest) and teal atmosphere; teal pools, warm gold edge wash.
- **p6 Crimson Rift Night (Solo Leveling, obsidian rift walk).** The darkest and reddest stop. Fog `#1B0F24`, crimson atmosphere, 1500 stars, the top brightness (2.20), exposure 0.38 and the top bloom (1.10) balance the dark rift strip. Red pools, violet edge wash. The lane ends on the spire's low red glow line.

## 5. Safe zone at spawn (Blue Hour Hub)

Spawn facts (read from the place): `SpawnLocation` at (-188, 16.6, 416), 8x1x8. Spawn plaza 106x48 centred (-183.5, 412), x `-236.5..-130.5`, z `388..436`. Blue spawn ring radius 7.6 `#1E90FF` and inner cyan ring radius 5.6 `#00D4FF` around (-188, 416). Safe border band z 386 (z 381..391), front glow line z 381 and back glow line z 391 in `#F5FAFF`. Safe line for the area rule: z 380. Front wall z 368..376 with the open gate at the lane mouth, title banners in dark navy `#0A1932`.

The safe zone uses the `safe` row in section 4 (clock 17:40, fog `#0B1C38` 210-900, atmosphere `#6FB4FF` / `#14325E`, bloom 0.95, grade +0.04 / +0.10 / +0.06 `#EEF6FF`). What the player sees at spawn:

- Navy sky above the plaza, low warm sun left of the gate, soft cyan haze on the horizon.
- The plaza floor lit neutral; the spawn pad and the blue and cyan rings crisp (their Neon parts sit well below the bloom threshold of 0.95).
- A bright cyan safe line across the yard, with the white safe border just behind it.
- The two cyan pools from `SpawnW` and `SpawnE` flank the spawn ring; the blue `Atmos_safe_Line` pool sits on the safe line; `Atmos_safe_Avenue` lights the road to the training area behind the player.
- Through the gate the p1 lane shows warm orange light far away. This tells the player where the market is before they walk in.
- In the lane, the p1 look begins when the player passes z 376 inside the corridor; the 0.8 s tween starts when z < 376 is read twice, so the gate line is a soft change, not a cut.

Render: [safe_spawn.png](../promo/atmos_v78/safe_spawn.png) (camera (-183.5, 23.2, 448) looking at the gate and the safe line).

## 6. SLOW MODE

SLOW MODE is the existing low-graphics toggle (player attribute `SlowMode`, set by `SlowModeClient`). `AtmosClient` only listens to that attribute. It touches no walk speed, coins, income, saves or remotes. The existing `SlowModeClient` work stays as it is (GlobalShadows off, quality level down, shorter streaming radius, small decor and emitters hidden).

What the atmosphere pass adds to SLOW MODE:

- `MapAdditions.ZoneAtmos`: all 28 glow lights off (0 new lights on).
- `Bloom.Enabled = false`; `SunRays.Enabled = false`.
- One fixed dusk profile for the whole world, no zone tween and no zone timer reads:

| SLOW MODE profile | Value |
| --- | --- |
| Clock / Brightness | 17:50 / 2.35 |
| Ambient / OutdoorAmbient | `#5A6E92` / `#8FAAE0` |
| Exposure | 0.25 |
| EnvDiff / EnvSpec / Soft | 0.60 / 0.30 / 0.30 |
| Fog color / start-end | `#0B1C38` / 220-760 |
| Sky | sun 14, moon 10, stars 400 |
| Atmosphere | density 0.12, offset 0.10, glare 0.04, haze 1.00, `#8FB8E8` / `#14325E` |
| Bloom / SunRays | Off / Off |
| ColorGrade | +0.04 / +0.04 / +0.06, `#F2F7FF` |

The 28 saved host parts and their `PointLight` instances stay in the place, but disabled, so leaving SLOW MODE needs no rebuild. Render: [p2_slowmode.png](../promo/atmos_v78/p2_slowmode.png).

## 7. Readability proof from the renders

These are ray-cast prototype renders from the real place coordinates and prop lists (`devtools/zonedetail/zone_p*.json`), not Roblox Studio screenshots. Shadows are not modelled. A dark guardian proxy stands 82 studs ahead of the camera in every zone shot and 194 studs away in the safe spawn shot. The check passes when the guardian body brightness is >= 0.10, the contrast to the road beside it is >= 2.0, and fog at the guardian is <= 15%. Full output: [report.txt](../promo/atmos_v78/report.txt), raw numbers: [render_metrics.json](../promo/atmos_v78/render_metrics.json).

| Shot | Guardian body | Road | Contrast | Fog at guardian | Fog at lane end (198 studs) | Verdict |
| --- | --- | --- | --- | --- | --- | --- |
| p1 | 0.107 | 0.487 | 3.43 | 0% | 8.3% | PASS |
| p2 | 0.136 | 0.516 | 3.05 | 0% | 5.5% | PASS |
| p3 | 0.111 | 0.529 | 3.60 | 0% | 6.9% | PASS |
| p4 | 0.101 | 0.438 | 3.24 | 0% | 8.6% | PASS |
| p5 | 0.114 | 0.544 | 3.62 | 0% | 11.2% | PASS |
| p6 | 0.128 | 0.440 | 2.76 | 0% | 11.7% | PASS |
| p2 SLOW MODE | 0.109 | 0.490 | 3.38 | 0% | 0% | PASS |
| safe spawn | 0.156 | 0.505 | 2.70 | 0% | n/a | PASS |
| before, 0.76.0 (p2) | 0.108 | 0.706 | 4.77 | 0% | n/a | reference |

The same check on the 844x390 phone-size renders also passes for every shot (lowest contrast 2.69, lowest body brightness 0.100 in p4; p4 sits on the 0.10 floor in the phone-size render, so keep its exposure at 0.32 if any value in p4 changes).

## 8. Performance plan against `PERF_V67.md`

### 8.1 Lights and shadows

| Item | Before (0.76.0) | After 0.78.0 | Cap / note |
| --- | --- | --- | --- |
| Saved Workspace lights | 13 | 41 (13 + 28 new `PointLight`) | no light cap in `PERF_V67.md`; 3,000 part cap applies |
| New lights on at once | n/a | 4 in the lane, 8 near the safe line (safe 4 + p1 4), 0 in SLOW MODE | local pools only |
| New lights with shadows | n/a | 0 (`Shadows = false`, host `CastShadow = false`) | shadow maps unchanged |
| Existing lights with shadows | unchanged | unchanged | only cost that grows is enabled PointLights |
| Light range | ZD zone lights range 70 | new lights 26 to 38; ZD zone lights stay range 70 | floor <= 60 for new lights |
| Existing ZD_Light_pN Brightness | 1.4 | 1.0 (range 70, colour, shadows unchanged) | one value per zone, set by the apply tool |

The 28 new host parts are `Transparency = 1`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false`, `Anchored = true`. They add 28 parts but no draw calls.

### 8.2 Caps from `PERF_V67.md` (expected values after the publisher applies the pass)

| Metric | Cap | 0.67.0 value | Expected 0.78.0 |
| --- | --- | --- | --- |
| Parts (saved Workspace + runtime 893) | 3,000 | 2,919 | 2,948 (saved 2,027 -> 2,055, +28) |
| Draw-call proxies (estimate) | 3,000 | 2,949 | 2,949 (+0, host parts are invisible) |
| Per-frame loops (unconditional RunService hooks) | 5 | 5 | 5 (+0; the zone check is a 2 Hz timer) |
| Per-player bytes/s, 1 player idle | 128 | 44 | 44 (+0) |
| Per-player bytes/s, 8 players all training | 4,096 | 3,884 | 3,884 (+0) |
| Particle emitters live at once (peak) | 12 | 12 | 12 (+0, none added) |
| Viewport frames | 6 | 6 | 6 (+0) |
| Saved Workspace particle emitters | n/a | 0 | 0 (+0) |
| New asset ids | n/a | n/a | 0 |

Effects: the pass uses the five effect instances already in `Lighting` (`Sky`, `Atmosphere`, `Bloom`, `SunRays`, `ColorCorrectionEffect`). No new effect instance is added. `DepthOfField` stays off. One client LocalScript is added (one `require`, one attribute signal, one `task.wait(0.5)` loop), and one ModuleScript holds data only. In SLOW MODE the added cost is zero lights, zero bloom, zero sun rays, no timer reads and one Atmosphere with density 0.12.

Part headroom: 2,948 of 3,000 leaves 52 parts. Do not add more parts in 0.78.0 without removing others.

### 8.3 Properties that need Studio or a place tool (not scriptable at run time)

| Property | Required value | Why |
| --- | --- | --- |
| `Lighting.Technology` | `ShadowMap` | read-only and deprecated at run time; keep the current value |
| `Lighting.LightingStyle` | `Soft` | not scriptable; Soft equals the ShadowMap style |
| `Lighting.PrioritizeLightingQuality` | `true` | not scriptable; keep as is |
| `Sky.SkyboxBk`, `SkyboxFt`, `SkyboxLf`, `SkyboxRt` | `rbxassetid://6444884337` | existing skybox, unchanged |
| `Sky.SkyboxDn` | `rbxassetid://6444884785` | existing skybox, unchanged |
| `Sky.SkyboxUp` | `rbxassetid://6412503613` | existing skybox, unchanged |
| `Sky.SunTextureId` | `rbxassetid://6196665106` | existing sun, unchanged |
| `Sky.MoonTextureId` | `rbxassetid://6444320592` | existing moon, unchanged |
| New host parts `CastShadow` | `false` | set in the place file by `apply_atmosv78.luau` (needs the place tool) |
| New `PointLight` `Enabled` | `false` at rest | set in the place file by `apply_atmosv78.luau`; `AtmosClient` turns on 4 at run time |

All other values in section 4 are set by `AtmosClient` with `TweenService`; the apply tool stores the safe zone profile and the 28 lights. The apply tool prints the three lighting mode values and the five sky asset ids on every run, so the publisher can see that they did not change.

## 9. Files in `promo/atmos_v78/`

| File | Size | Shows |
| --- | --- | --- |
| `p1.png` ... `p6.png` | 960x540 | one shot per zone from the play camera (96.7 deg view) |
| `p1_844x390.png` ... `p6_844x390.png` | 844x390 | same shots at phone size |
| `safe_spawn.png`, `safe_spawn_844x390.png` | 960x540, 844x390 | safe zone at spawn, looking at the safe line and the p1 gate |
| `p2_slowmode.png`, `p2_slowmode_844x390.png` | 960x540, 844x390 | SLOW MODE version of p2 |
| `before_076_844x390.png` | 844x390 | p2 under the 0.76.0 look (13:30, fog `#BAE2FF` 340-1600) |
| `before_after.png` | 1760x724 | 0.76.0 vs 0.78.0 side by side with the real `look_v72` HUD top bar on top |
| `contact_sheet.png` | 1756x1618 | all six zones in 844x390 tiles |
| `contact_sheet_390w.png` | 390x2028 | phone sheet: safe, p1 to p6, SLOW MODE, 390 px wide |
| `report.txt`, `render_metrics.json` | text | render numbers and readability verdicts |

Every render is a prototype, not an in-engine screenshot. The first real check is the Studio/phone smoke test in section 10.6.

## 10. Copy-paste handoff for the publisher chat

Ownership: this pass owns `Lighting` values, the 28 ZoneAtmos lights, the six ZD zone light brightness values, `ReplicatedStorage.AtmosCatalog` and `StarterPlayer.StarterPlayerScripts.AtmosClient`. It touches nothing else in `Place1.rbxl`. `GameConfig.Version`, `CHANGELOG.md`, `WIKI.md`, the SETTINGS version label and test version pins are the publisher's merge job.

### 10.1 Commands (run from the repo root, `lune` on PATH)

```bash
cd devtools
lune run atmosv78/check_atmos.luau
# expect: ATMOS V78 CHECK: 394 passed, 0 failed

lune run atmosv78/apply_atmosv78.luau
# dry run, writes nothing. On the current 0.76.0 place it prints:
#   DRY RUN: 39 planned changes. Re-run with --apply to write ../Place1.rbxl.
# Check: LIGHTING MODE: Technology=Enum.Technology.ShadowMap LightingStyle=Enum.LightingStyle.Soft PrioritizeLightingQuality=true
#        SKY ASSETS (unchanged, no new uploads): ... rbxassetid://6444884337 ... etc.
#        WORLD CHECK: ... 0 moved, 0 resized, 0 removed
#        PARTS: saved Workspace 2027 -> 2055 (+28), runtime 893, total 2948 / 3000 cap
#        LIGHTS: saved Workspace 13 -> 41 (+28, all Shadows=false, Enabled=false at rest)

lune run atmosv78/apply_atmosv78.luau --apply
# expect: saved ../Place1.rbxl (39 changes, 0.78.0)

lune run atmosv78/apply_atmosv78.luau --apply
# idempotent check, expect: no changes (already applied): place not written

lune run extract_scripts.luau
./verify.sh
```

If the publisher's place already has other merges, the number of planned changes can differ; the script prints every old -> new value and the world check must still show 0 moved, 0 resized, 0 removed. If `ZoneDetail` is missing, the script prints a skip line: run `lune run zonedetail/apply_zonedetail_v43.luau` (dry run then `--apply`) first.

### 10.2 What the apply tool changes (all printed old -> new)

- `Lighting`: `ClockTime` 17.667, `TimeOfDay` "17:40:00", `Brightness` 2.3, `Ambient` `#5A6E92`, `OutdoorAmbient` `#8FA8CE`, `ExposureCompensation` 0.25, `EnvironmentDiffuseScale` 0.85, `EnvironmentSpecularScale` 0.65, `ShadowSoftness` 0.25, `FogColor` `#0B1C38`, `FogStart` 210, `FogEnd` 900.
- `Sky`: `SunAngularSize` 12, `MoonAngularSize` 10, `StarCount` 600, `CelestialBodiesShown` true.
- `Atmosphere`: `Density` 0.30, `Offset` 0.20, `Glare` 0.10, `Haze` 1.25, `Color` `#6FB4FF`, `Decay` `#14325E`.
- `Bloom`: `Enabled` true, `Intensity` 0.95, `Size` 24, `Threshold` 0.95.
- `SunRays`: `Enabled` true, `Intensity` 0.05, `Spread` 0.65.
- `ColorGrade` (`ColorCorrectionEffect`): `Enabled` true, `Brightness` 0.04, `Contrast` 0.10, `Saturation` 0.06, `TintColor` `#EEF6FF`.
- `DepthOfField.Enabled` false if it was on.
- `Workspace.MapAdditions.ZoneAtmos`: 7 folders (safe, p1..p6), 4 host parts each, 28 `PointLight` (table in section 4.1), folder attribute `AtmosVersion = "0.78.0"`.
- `ZoneDetail`: `ZD_Light_p1` ... `ZD_Light_p6` `PointLight.Brightness` 1.4 -> 1.0.
- `ReplicatedStorage.AtmosCatalog` (ModuleScript, data), `StarterPlayer.StarterPlayerScripts.AtmosClient` (LocalScript).

These are the stored safe zone values. The other six zone profiles and the SLOW MODE profile live in `AtmosCatalog` and are applied by `AtmosClient`; the exact numbers are the table in section 4 and `devtools/atmosv78/atmos_profiles.json`.

### 10.3 Studio-only settings to keep (do not change on merge)

- `Lighting.Technology = ShadowMap`, `Lighting.LightingStyle = Soft`, `Lighting.PrioritizeLightingQuality = true`.
- Sky ids: Bk/Ft/Lf/Rt `rbxassetid://6444884337`, Dn `rbxassetid://6444884785`, Up `rbxassetid://6412503613`, Sun `rbxassetid://6196665106`, Moon `rbxassetid://6444320592`.
- Do not add particles, beams, SpotLights or SurfaceLights in this pass.

### 10.4 New asset ids

None. No upload is needed.

### 10.5 Publisher merge steps after the apply

1. `GameConfig.Version = "0.78.0"` (the apply tool does not bump it). Keep the 0.0.0 form.
2. Add the 0.78.0 entry at the top of `docs/CHANGELOG.md` (short paragraph + proof numbers + link to this file and `promo/atmos_v78/`), and add the 0.78.0 sentence at the top of `docs/WIKI.md`.
3. Update the SETTINGS label and the version pins that mention 0.76.0 (for example `devtools/tests/pacing_v70_test.mjs` header text and `devtools/tests/r15acc_v76_negative_test.mjs`), the same way earlier version bumps did.
4. Run `lune run extract_scripts.luau` and `./verify.sh` (gate must stay green), then publish with `publish.mjs` as usual. `GameConfig.Version` 0.78.0 records Roblox v70 when published.
5. Do not edit `promo/atmos_v78/` or `devtools/atmosv78/` by hand; if a number changes, edit `atmos_profiles.json`, run `python3 devtools/atmosv78/build_catalog.py`, then `apply_atmosv78.luau` again.

### 10.6 Smoke test after publish (phone)

1. Spawn: navy sky, blue hour plaza, cyan line across the yard, two cyan pools beside the spawn ring, warm orange lane through the gate. No white sky, no black screen.
2. Walk p1 to p6: each gate opens onto a new colour; the change takes about 0.8 s and does not flash. The guardian is visible from the gate to the catch distance in every zone.
3. Turn SLOW MODE on: glow lights off, bloom off, sun rays off, one dusk look everywhere, the world still reads. Walk speed is exactly the same (check the SPEED panel number before and after).
4. Turn SLOW MODE off: the zone look returns over 0.8 s.
5. Rejoin: the first frame at spawn is the safe look (no bright 13:30 flash).
6. Weak phone check in one lane and at spawn.

### 10.7 Rollback

Delete `Workspace.MapAdditions.ZoneAtmos`, `ReplicatedStorage.AtmosCatalog`, `StarterPlayer.StarterPlayerScripts.AtmosClient`; set `ZD_Light_pN` `Brightness` back to 1.4; restore the 0.76.0 values: `ClockTime` 13.5, `Brightness` 2.6, `Ambient` `#7688A0`, `OutdoorAmbient` `#9EB4CC`, `ExposureCompensation` 0.12, `EnvironmentDiffuseScale` 1, `EnvironmentSpecularScale` 1, `ShadowSoftness` 0.18, `FogColor` `#BAE2FF`, `FogStart` 340, `FogEnd` 1600; `Atmosphere` 0.24 / 0.12 / 0.08 / 1.05, `#CDE6FF`, `#78A0D7`; `Bloom` 0.72 / 20 / 1.15; `SunRays` 0.06 / 0.8; `ColorGrade` 0.03 / 0.05 / 0.12, `#FFFAF4`; restore `Sky` sun, moon and star sizes from the previous place save.
