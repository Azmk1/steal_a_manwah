# VFX Polish Pass - VFX_V81 (design and tooling only)

Scope: the world effects of **Steal a Manhwa Pack** on hatch, rare card, guardian wake, guardian
catch, sale, rebirth and dash. Stages 1, 2 and 3 are built now as twelve reusable modules in
`devtools/vfxv81/`. Real manhwa titles stay plain text. Free packs only. No PvP. The navy glass palette is unchanged. Version labels stay `0.0.0`.

This work does **not** edit `Place1.rbxl`, does **not** run `publish.mjs` and does **not** touch
the live place. Another chat owns the place. The publisher applies the files later with the
steps in section 5.

Status at 0.86.0 (live): audit done, stages 1, 2 and 3 built (12 modules, 35 tests, 24 preview
images).

---

## 0. Audit of the effects in 0.86.0

Sources: `devtools/extracted/StarterPlayer.StarterPlayerScripts.HatchClient.luau`,
`ReplicatedStorage.FeelLogic.luau`, `ReplicatedStorage.FeelController.luau`,
`StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau`,
`StarterPlayer.StarterPlayerScripts.SlowModeClient.luau`, `vfxkit/asset_ids.json`.

| Beat | What plays now (0.86.0) | One line: why it reads weak or cheap |
| --- | --- | --- |
| Hatch (pack pops) | `HatchClient.runHatch`: a GUI `BurstFlash` billboard image plus **four** emitters at once: `streakBurst:Emit(44)` + `shardBurstCyan:Emit(10)` + `shardBurstBlue:Emit(8)` + `shardBurstViolet:Emit(8)` = 70 particles | **Cheap and heavy:** 70 particles from 4 emitters for one beat (over the 60 cap), a flat billboard flash that ignores the world, and every hatch looks the same on a Common card as on a Mythic. |
| Rare card | `FeelLogic.Moments.hatch_rare_lands`: one `hatch_burst_2` emitter, 24 particles, `seconds = 0.45`; `FeelController` colours all rarities the same purple (the moment colour, not the card rarity); `hatch_lands` has **no** VFX | **Weak:** one small puff for the biggest moment in the game, one colour for Rare through Mythic, and no card-face sweep, so a Rare pull looks like a slightly bigger Common. |
| Guardian wake | `FeelLogic.Moments.guardian_spots`: one `shadow_smoke` emitter, **8** particles, `seconds = 0.7`, red tint, spawned at `g.pos` by `FeelController` | **Weak:** 8 small red puffs do not read as a 7.6-stud guardian rising; no ground ring, no sense of weight or radius, and the smoke does not climb. |
| Guardian catch | `FeelLogic.Moments.caught_card` / `caught_pack`: `vfx = nil` - only a red screen edge pulse, tint, shake and the `card_lost` sound | **Empty:** the moment the guardian grabs you has no world effect at all; the card simply vanishes. |
| Sale (sell duplicate / coins) | No world VFX. `SellUnit` only plays the `coin` sound and rebuilds the HUD card; `HudClient` pops the button | **Cheap:** selling a duplicate pays coins with zero visual reward in the world; the only feedback is a UI pop and a sound. |
| Rebirth | `FeelLogic.Moments.rebirth`: one `ripple_ring` Beam for `0.8 s`, purple, plus screen tint, edge and shake | **Thin:** a single flat ring with no beam column and no follow-up ring; the biggest reset in the game looks like a puddle ripple. |
| Dash | `MovementVfx`: `dashBurst` uses `VfxMath.burstCount(5..6)` dust particles + a billboard speed ring + short screen flash and afterimage ghosts; the trail is the equipped trail | **Muddy:** the same brown dust puff as a normal landing, so the 50-stud dash escape does not read as a fast cyan whip; it is lost against the trail. |

Other facts that shape this pass:

- **Part budget:** 2,964 of 3,000 used. Every effect here adds **0 saved parts**: the runtime
  creates one invisible anchored host part per play and destroys it when the effect ends
  (at most **1** part alive per effect).
- **SLOW MODE** already stops FeelController VFX (`effects.vfx and not slow`) and MovementVfx
  (`slowModeActive()`), and `SlowModeClient` disables ParticleEmitters. Every new effect is
  gated by `VfxV81Player` on the player's `SlowMode` attribute and stops live hosts the
  moment Slow Mode turns on.
- **Textures:** all nine vfxkit textures are Approved, Active and in the repo under
  `vfxkit/textures/`. No new image is uploaded in this pass. `terrain_v78/textures/asset_ids.json`
  holds ground and hub textures (slab, asphalt, path_p1..p6, puddle, ...) that do not fit a VFX
  sprite, so the plan uses the vfxkit FX textures only. Existing hatch kit and devtools/vfx
  textures are not needed.

---

## 1. Rules for every VFX V81 effect

| Rule | Value | How it is enforced |
| --- | --- | --- |
| Particles per effect | **60 or fewer** (one-shot `Emit(n)`, never `Rate > 0`) | `particleCount` in each module; test "particle cap" and "emitted particle count" |
| Emitters per effect | **One** `ParticleEmitter` OR one `Beam`, never both, one live instance per effect id | `kind` + one def table; `VfxV81Player` refuses a second play while alive; test "one emitter per effect at a time" |
| Parts | **At most 1** host part per play, invisible, anchored, no collide/touch/query/shadow, destroyed at end | `newHost` in `VfxV81Player`; test "every effect adds at most 1 part" and "host part flags" |
| SLOW MODE | **Every effect off**: `play()` returns false, live effects stop on toggle | `isSlow()` gate + `SlowMode` attribute signal; tests "Slow Mode ON" and "Slow Mode ON while play is live" |
| Textures | Only textures already in the repo (vfxkit `asset_ids.json`, all Approved) | test "every texture id exists in a repo asset_ids map" and "vfxkit Approved + PNG file" |
| Lifetime | Particle `Lifetime` 0.15..1.0 s; host stays 0.25..1.2 s | test "lifetime: positive, ordered, short" |
| Per-frame work | None: one `task.delay(duration)` cleanup per play | source check test (no RenderStepped / Heartbeat / while true) |
| Palette | Cyan `#00d4ff`, blue `#1e90ff`, purple `#a855f7`, red `#ff465a`, gold `#ffb627`, navy `#051428`, white `#f0f8ff`; rarity colours Rare `#1e90ff`, Epic `#a855f7`, Legendary `#ffb627`, Mythic `#ff465a` | colour keypoint tests; matches `GuiTheme` / `FeelLogic.RarityColors` |
| Versions | Labels stay `0.0.0` | `VfxV81Catalog.VersionLabel`; version test in `devtools/tests/version_tests.luau` unchanged |

---

## 2. Stage plan

Three stages in order. All three stages are built now (12 effects, 4 per stage).

### Stage 1 - Hatch and rare-card effects (built)

| Effect | What the player sees | Particles | Texture used | Lifetime | Host / trigger | Pass or fail check |
| --- | --- | ---: | --- | --- | --- | --- |
| `hatch_burst_v81` | One cyan-white six-spoke burst that pops out of the pack, drifts up 0.3 studs, then falls away | **28** | `hatch_burst_2` (`rbxassetid://88951453941824`) | 0.35..0.75 s (host 0.9 s) | Hatch pack burst (replaces the 70-particle 4-emitter burst) | PASS: 1 emitter, 1 part, `Emit(28)`, `Enabled=false`, `Rate=0`, 28 <= 60, no parts in Slow Mode. FAIL: 2 emitters, > 28 particles, host alive after 0.9 s |
| `hatch_land_ring_v81` | A flat cyan ring snaps out on the ground under the unit as the pack opens (pack "lands") | **0** (Beam) | `ripple_ring` (`rbxassetid://120891337225639`) | 0.7 s | Hatch pack burst, ground at unit feet | PASS: 1 Beam, 2 Attachments, `FaceCamera=false`, `Width0 = 11`, 1 part, 0 particles. FAIL: face-on beam, extra part, particle count > 0 |
| `rare_flare_v81` | Rarity-coloured flare behind the card: blue Rare, purple Epic, gold Legendary, red Mythic, each with a white core and navy fade | **36** | `hatch_burst_2` (`rbxassetid://88951453941824`) | 0.45..1.0 s (host 1.2 s) | Rare+ card lands (`Rare`, `Epic`, `Legendary`, `Mythic` only) | PASS: 1 emitter, 1 part, `Emit(36)`, second colour keypoint equals the rarity colour, unknown rarity falls back to purple. FAIL: > 36 particles, one colour for all rarities |
| `rare_sheen_v81` | One diagonal light sweep across the revealed card face, tinted by rarity | **0** (Beam) | `card_shine` (`rbxassetid://120557679845539`) | 0.55 s | Rare+ card reveal (card face) | PASS: 1 Beam, `FaceCamera=true`, 4.6 studs wide and tall, 1 part, 0 particles. FAIL: extra part, wrong colour, plays on Common |

#### Stage 1 per-effect detail

**`hatch_burst_v81`** - `kind = ParticleEmitter`, trigger `hatch_complete`. Sphere/Surface/Outward,
speed 14..28, spread 180 x 180, drag 2.4, acceleration (0, -6, 0), size 0.6 -> 2.2 -> 0 studs,
transparency 0 -> 0.15 -> 1, colour cyan `#00d4ff` -> white `#f0f8ff` -> blue `#1e90ff`,
`LightEmission = 1`, `LightInfluence = 0`, `FacingCamera`, rotation 0..360, rotSpeed -140..140.
Plays at the pack anchor (unit chest height). This is one emitter and 28 particles where 0.86.0
uses four emitters and 70 particles.

**`hatch_land_ring_v81`** - `kind = Beam`, trigger `hatch_complete`. Attachments +-5 studs on X,
`Width0 = Width1 = 11`, `FaceCamera = false` (lies flat), `TextureSpeed = 1.2`,
`TextureLength = 1`, `Segments = 1`, cyan `#00d4ff` -> blue `#1e90ff`, transparency 0.15 -> 0.25
-> 0.65. Plays 0.3 studs above the ground under the unit.

**`rare_flare_v81`** - `kind = ParticleEmitter`, trigger `rare_hatch`. Sphere/Surface/Outward,
speed 8..22, spread 180 x 180, drag 1.8, acceleration (0, +3, 0), size 0.5 -> 2.6 -> 0 studs,
transparency 0 -> 0.1 -> 1, `LightEmission = 1`, `FacingCamera`, rotation 0..360, rotSpeed
-90..90. `rarityColors` holds one colour ramp per rarity: Rare `#1e90ff`, Epic `#a855f7`,
Legendary `#ffb627`, Mythic `#ff465a`; each starts white `#f0f8ff` and fades to navy `#051428`.
The default (unknown rarity) ramp is the Epic purple.

**`rare_sheen_v81`** - `kind = Beam`, trigger `rare_reveal`. Attachments +-2.3 studs on Y around
the card centre, `Width0 = Width1 = 4.6`, `FaceCamera = true`, `TextureSpeed = 2.4`,
`Segments = 1`, transparency 0.7 -> 0.05 -> 0.8, same `rarityColors` ramps as `rare_flare_v81`
(no white core: Rare blue, Epic purple, Legendary gold, Mythic red).

### Stage 2 - Guardian and chase effects (built)

| Effect | What the player sees | Particles | Texture used | Lifetime | Host / trigger | Pass or fail check |
| --- | --- | ---: | --- | --- | --- | --- |
| `guardian_wake_smoke_v81` | A red-rimmed dark smoke column climbs around the guardian as it rises from sleep | **20** | `shadow_smoke` (`rbxassetid://113742582237702`) | 0.6..1.0 s (host 1.15 s) | Guardian wake (`guardian_spots`), at `g.pos` + 2.5 studs | PASS: 1 emitter, 1 part, `Emit(20)`, red -> navy ramp, upward acceleration. FAIL: > 20 particles, flat grey smoke, host alive after 1.15 s |
| `guardian_wake_ring_v81` | A flat red ring expands on the ground under the guardian's feet | **0** (Beam) | `ripple_ring` (`rbxassetid://120891337225639`) | 0.8 s | Guardian wake, at guardian feet | PASS: 1 Beam, `FaceCamera=false`, `Width0 = 15`, 1 part, 0 particles. FAIL: face-on beam or > 1 part |
| `guardian_catch_snatch_v81` | A fast inward red smoke snap at the catching guardian's hands: the card is knocked loose | **24** | `shadow_smoke` (`rbxassetid://113742582237702`) | 0.35..0.6 s (host 0.7 s) | Guardian catch (`caught_card` and `caught_pack`), at `g.pos` | PASS: 1 emitter, 1 part, `Emit(24)`, speed 10..20 with downward pull, 0 effects in Slow Mode. FAIL: > 24 particles, no effect on catch, emitter left Enabled |
| `dash_whip_v81` | A short white-cyan-blue spark whip left behind the player after a dash, pointing back along the dash | **16** | `spark_trail` (`rbxassetid://128148691061421`) | 0.18..0.32 s (host 0.4 s) | Player dash (chase escape move), at the dash start, oriented by the dash CFrame | PASS: 1 emitter, 1 part, `Emit(16)`, `EmissionDirection=Back`, `VelocityParallel`, 0 effects in Slow Mode. FAIL: > 16 particles, dust-coloured, plays while Slow Mode is on |

#### Stage 2 per-effect detail

**`guardian_wake_smoke_v81`** - `kind = ParticleEmitter`, trigger `guardian_wake`.
Sphere/Volume/Outward, speed 3..8, spread 180 x 180, drag 2, acceleration (0, +4, 0), size
1.2 -> 2.8 -> 0.2 studs, transparency 0.1 -> 0.35 -> 1, colour red `#ff465a` -> dark red
`(120, 34, 58)` -> navy `#051428`, `LightEmission = 0.35`, `LightInfluence = 0.2`,
`FacingCamera`, rotation 0..360, rotSpeed -60..60. Plays 2.5 studs above `g.pos` so it wraps a
7.6-stud guardian's torso and head.

**`guardian_wake_ring_v81`** - `kind = Beam`, trigger `guardian_wake`. Attachments +-7 studs on
X, `Width0 = Width1 = 15`, `FaceCamera = false`, `TextureSpeed = 1.0`, `Segments = 1`,
red `#ff465a` -> navy `#051428`, transparency 0.1 -> 0.2 -> 0.7. Plays 0.2 studs above the
guardian nest pad.

**`guardian_catch_snatch_v81`** - `kind = ParticleEmitter`, trigger `guardian_catch`.
Sphere/Surface/Outward, speed 10..20, spread 180 x 180, drag 3, acceleration (0, -4, 0), size
0.8 -> 2.4 -> 0 studs, transparency 0 -> 0.2 -> 1, colour red `#ff465a` -> dark red
`(168, 40, 60)` -> navy `#051428`, `LightEmission = 0.5`, `LightInfluence = 0.1`,
`FacingCamera`, rotation 0..360, rotSpeed -180..180. Plays at `g.pos` + 2 studs (hands height).

**`dash_whip_v81`** - `kind = ParticleEmitter`, trigger `dash`. Sphere/Surface/Outward, speed
6..14, spread 45 x 45, `EmissionDirection = Back`, drag 2, acceleration (0, +2, 0), size
0.35 -> 1.2 -> 0 studs, transparency 0 -> 0.2 -> 1, colour white `#f0f8ff` -> cyan `#00d4ff` ->
blue `#1e90ff`, `LightEmission = 1`, `VelocityParallel`, rotation 0, rotSpeed 0. Play with
`{ cframe = dashCFrame }` so "Back" points along the dash direction.

### Stage 3 - Station and economy effects (built)

| Effect | What the player sees | Particles | Texture used | Lifetime | Host / trigger | Pass or fail check |
| --- | --- | ---: | --- | --- | --- | --- |
| `sale_coin_spray_v81` | A short gold coin spray up from the sold unit's card, curling down under gravity | **18** | `coin_pop` (`rbxassetid://125061771999394`) | 0.35..0.55 s (host 0.65 s) | Duplicate sell (`SellUnit` success), at the unit / card position | PASS: 1 emitter, 1 part, `Emit(18)`, gold `#ffd24a` -> `#ffb627`, 0 parts in Slow Mode. FAIL: > 18 particles, no effect on sell, 2 emitters |
| `rebirth_pillar_v81` | A vertical cyan-white light column at the Rebirth Altar that opens from 5 to 9 studs and fades to purple | **0** (Beam) | `gate_flash` (`rbxassetid://136694700660606`) | 1.2 s (host 1.2 s) | Rebirth complete (`rebirth`), at the altar crystal | PASS: 1 Beam, `FaceCamera=true`, 18 studs tall, 1 part, 0 particles. FAIL: > 1 part, particle count > 0, plays in Slow Mode |
| `rebirth_ring_v81` | A wide purple ring races out across the altar pad after the column | **0** (Beam) | `ripple_ring` (`rbxassetid://120891337225639`) | 1.0 s (host 1.0 s) | Rebirth complete, flat on the altar pad | PASS: 1 Beam, `FaceCamera=false`, `Width0 = 18`, 1 part, 0 particles. FAIL: face-on beam, > 1 part, extra particles |
| `station_train_spark_v81` | A small cyan spark kick off the treadmill deck when one train bar fills or a treadmill level is bought | **9** | `spark_trail` (`rbxassetid://128148691061421`) | 0.15..0.25 s (host 0.25 s) | Treadmill train bar complete and treadmill upgrade purchase | PASS: 1 emitter, 1 part, `Emit(9)`, cyan -> blue, 0 effects in Slow Mode. FAIL: > 9 particles, > 1 part, emits continuously (`Rate > 0`) |

#### Stage 3 per-effect detail

**`sale_coin_spray_v81`** - `kind = ParticleEmitter`, trigger `unit_sale`. Sphere/Surface/Outward,
speed 6..12, spread 35 x 35, `EmissionDirection = Top`, drag 1.5, acceleration (0, -8, 0), size
0.5 -> 1.1 -> 0 studs, transparency 0 -> 0.15 -> 1, colour gold-white `(255, 214, 90)` -> gold
`#ffb627` -> dark gold `(138, 90, 18)`, `LightEmission = 1`, `LightInfluence = 0`,
`FacingCamera`, rotation 0..360, rotSpeed -120..120. Plays 1.5 studs above the sold unit's
root so the coins arc up from the card. The `coin` sound cue already exists; this adds the
world effect only.

**`rebirth_pillar_v81`** - `kind = Beam`, trigger `rebirth`. Attachments +-9 studs on Y (18
studs tall), `Width0 = 5` opening to `Width1 = 9`, `FaceCamera = true`, `TextureSpeed = 2.5`,
`Segments = 1`, colour white `#f0f8ff` -> cyan `#00d4ff` -> purple `#a855f7`, transparency
0.1 -> 0.2 -> 0.8. Plays at the altar crystal, 4 studs above its centre so the column rises
from the pad and out past the orb.

**`rebirth_ring_v81`** - `kind = Beam`, trigger `rebirth`. Same family as `hatch_land_ring_v81`
with rebirth colours and a wider pad ring: attachments +-9 studs on X, `Width0 = Width1 = 18`,
`FaceCamera = false`, `TextureSpeed = 1.4`, `Segments = 1`, purple `#a855f7` -> cyan
`#00d4ff` -> navy `#051428`, transparency 0.1 -> 0.25 -> 0.75. Plays flat on the altar pad,
0.25 studs above the ground.

**`station_train_spark_v81`** - `kind = ParticleEmitter`, trigger `treadmill_train`.
Sphere/Surface/Outward, speed 7..13, spread 55 x 55, `EmissionDirection = Top`, drag 2.5,
acceleration (0, +3, 0), size 0.3 -> 0.9 -> 0 studs, transparency 0 -> 0.15 -> 1, colour white
`#f0f8ff` -> cyan `#00d4ff` -> blue `#1e90ff`, `LightEmission = 1`, `VelocityParallel`,
rotation 0, rotSpeed 0. One burst of 9 particles in 0.25 s at the treadmill deck, 0.4 studs
above the deck top.

Stage 3 cost: **27 particles** total across the four effects (18 + 0 + 0 + 9), 2 beams, and 0
saved parts. Total across all 12 effects: 151 particles per full set, 36 the highest single
effect.

---

## 3. Modules, tests and previews (stages 1, 2 and 3)

| File | What it is |
| --- | --- |
| `devtools/vfxv81/effects/hatch_burst_v81.luau` | Pure data: stage 1 emitter (28 particles, `hatch_burst_2`) |
| `devtools/vfxv81/effects/hatch_land_ring_v81.luau` | Pure data: stage 1 Beam (0 particles, `ripple_ring`) |
| `devtools/vfxv81/effects/rare_flare_v81.luau` | Pure data: stage 1 emitter (36 particles, rarity colours) |
| `devtools/vfxv81/effects/rare_sheen_v81.luau` | Pure data: stage 1 Beam (0 particles, `card_shine`) |
| `devtools/vfxv81/effects/guardian_wake_smoke_v81.luau` | Pure data: stage 2 emitter (20 particles, `shadow_smoke`) |
| `devtools/vfxv81/effects/guardian_wake_ring_v81.luau` | Pure data: stage 2 Beam (0 particles, `ripple_ring`) |
| `devtools/vfxv81/effects/guardian_catch_snatch_v81.luau` | Pure data: stage 2 emitter (24 particles, `shadow_smoke`) |
| `devtools/vfxv81/effects/dash_whip_v81.luau` | Pure data: stage 2 emitter (16 particles, `spark_trail`) |
| `devtools/vfxv81/effects/sale_coin_spray_v81.luau` | Pure data: stage 3 emitter (18 particles, `coin_pop`) |
| `devtools/vfxv81/effects/rebirth_pillar_v81.luau` | Pure data: stage 3 Beam (0 particles, `gate_flash`) |
| `devtools/vfxv81/effects/rebirth_ring_v81.luau` | Pure data: stage 3 Beam (0 particles, `ripple_ring`) |
| `devtools/vfxv81/effects/station_train_spark_v81.luau` | Pure data: stage 3 emitter (9 particles, `spark_trail`) |
| `devtools/vfxv81/VfxV81Catalog.luau` | Pure loader: order, stage names, caps (`MaxParticlesPerEffect = 60`, `MaxPartsPerEffect = 1`), `get`, `list`, `listStage`, `particleCount`, `colorSteps` |
| `devtools/vfxv81/VfxV81Player.luau` | Runtime: `VfxV81Player.new(parent, player)` -> `:play(id, position, opts?)`, `:stopAll()`, `:activeCount()`, `:isSlow()`, `:destroy()`. One host Part, one emitter or beam, Slow Mode gate, `task.delay` cleanup, no per-frame loop |
| `devtools/vfxv81/apply_vfxv81.luau` | Idempotent place tool: dry run by default, `--apply` writes `Place1.rbxl` (place owner only). Installs `ReplicatedStorage.VfxV81` |
| `devtools/vfxv81/vfxv81_tests.luau` | 35 Lune tests (see below) |
| `devtools/vfxv81/export_previews.luau` | Writes deterministic 2D preview frames to `devtools/vfxv81/out/vfx_v81_frames.json` |
| `devtools/vfxv81/render_previews.py` | Renders 24 PNGs into `promo/vfx_v81/` |

`VfxV81Player.play(effectId, position, opts?)` options: `cframe` (host CFrame, e.g. dash facing),
`rarity` (`"Rare"`, `"Epic"`, `"Legendary"`, `"Mythic"`), `color` (`{r, g, b}` 0..255 override),
`parent` (override the effect container for that play). Returns `true` only when an effect was
started; `false` when Slow Mode is on, the effect is unknown, the position is not a Vector3, or
the same effect is already live.

Example wiring (client):

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Catalog = require(VfxV81:WaitForChild("VfxV81Catalog"))
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local player = Players.LocalPlayer
local fxFolder = Instance.new("Folder")
fxFolder.Name = "VfxV81Local"
fxFolder.Parent = workspace
local vfx = VfxV81Player.new(fxFolder, player)

-- hatch burst frame
vfx.play("hatch_burst_v81", anchor.Position + Vector3.new(0, 3, 0))
vfx.play("hatch_land_ring_v81", anchor.Position + Vector3.new(0, 0.3, 0))

-- rare+ card landing
vfx.play("rare_flare_v81", anchorPos + Vector3.new(0, 3, 0), { rarity = card.rarity })
vfx.play("rare_sheen_v81", anchorPos + Vector3.new(0, 3, 0), { rarity = card.rarity })

-- guardian wake
vfx.play("guardian_wake_smoke_v81", g.pos + Vector3.new(0, 2.5, 0))
vfx.play("guardian_wake_ring_v81", g.pos + Vector3.new(0, 0.2, 0))

-- guardian catch
vfx.play("guardian_catch_snatch_v81", g.pos + Vector3.new(0, 2, 0))

-- dash
vfx.play("dash_whip_v81", root.Position, { cframe = dashCFrame })

-- stage 3, from the shared AudioCue "vfx81" router (see section 5, step 3d)
-- sale (payload from api.sellUnit): play at the sold unit's root + 1.5 studs
-- rebirth (payload from doRebirth): pillar at the altar orb + 4 studs, ring at the pad
-- treadmill (payload from upgradeTreadmill and the train bar): spark at the deck + 0.4 studs
```

### Tests (`cd devtools && lune run vfxv81/vfxv81_tests.luau`) - 35 tests

All 12 effects (stage 1: 4, stage 2: 4, stage 3: 4) run through the shared loops: id, particle
count, `Rate = 0`, `Enabled = false` default, Slow Mode off, Approved existing texture id, and
1 host part max.

- **Data (13):** order and stage split (4 + 4 + 4), ids match module file names, catalog metadata
  and caps, required fields and types, particle cap 60, particle counts per kind (emitters
  1..60, beams 0), one emitter OR one beam per effect, lifetime bounds and host duration, Slow
  Mode opt-in flag, texture id present in the repo maps, vfxkit Approved + PNG file, colour
  keypoints and 4 rarity ramps on both rare effects, stage 3 budget (18 + 0 + 0 + 9 = 27
  particles, train burst 0.25 s, pillar 1.2 s, ring flat, pillar face-on).
- **Settings (8):** emitter enum/range checks, size and transparency keypoints (0..1, ordered,
  ends transparent, shrinks), beam attachments/width/speed/segments/FaceCamera, stage 1
  triggers, stage 2 triggers, stage 3 triggers (`unit_sale`, 2x `rebirth`, `treadmill_train`),
  catalog helpers and rarity fallback, ground rings flat and card sheen face-on.
- **Runtime (11):** Slow Mode ON refuses every effect and adds nothing; Slow Mode toggled on
  stops live effects and play resumes when off; at most 1 part and exactly 1 emitter or beam
  per effect (loop over all 12); emitted count equals `particleCount` and <= 60; second play
  while live refused (one emitter at a time); cleanup delay equals duration, destroys the host
  and allows replay; unknown id and bad position refused with no parts; host part flags;
  rarity colour, unknown fallback and explicit override; emitter instance settings (off, Rate 0,
  texture, lifetime, sequences, shape, orientation); beam instance settings (widths, camera,
  attachments).
- **Source and outputs (3):** Slow Mode gate, `task.delay`, no per-frame loop, no `any`,
  `--!strict`; 24 preview PNGs exist (12 contact sheets + 12 peak stills); this doc names every
  built effect and all three stages.

### Previews (`promo/vfx_v81/`)

For each of the 12 built effects:

- `promo/vfx_v81/<id>_contact.png` - 4 frames in one row (`t = 0.10, 0.32, 0.55, 0.80` of the
  host duration) on the navy palette, with a header (id, stage, particles, texture) and the
  lifetime / host / Slow Mode line.
- `promo/vfx_v81/<id>_peak.png` - one 512 x 512 still at the peak (`min(0.30 * duration,
  0.45 * max lifetime)` for emitters, `0.40 * duration` for beams).

Rebuild (from the repo root; needs Lune 0.11.2 and Pillow 13):

```sh
cd devtools
lune run vfxv81/export_previews.luau
cd ..
python3 devtools/vfxv81/render_previews.py
```

The previews are a deterministic 2D projection of the module numbers drawn with the real
vfxkit textures, not an engine render.

---

## 4. Phone cost of the built effects

| Effect | Kind | Particles (one-shot) | Live PPS | Parts per play | Live at once |
| --- | --- | ---: | ---: | ---: | ---: |
| `hatch_burst_v81` | ParticleEmitter | 28 | 0 (`Rate = 0`) | 1 | 0.9 s |
| `hatch_land_ring_v81` | Beam | 0 | 0 | 1 | 0.7 s |
| `rare_flare_v81` | ParticleEmitter | 36 | 0 (`Rate = 0`) | 1 | 1.2 s |
| `rare_sheen_v81` | Beam | 0 | 0 | 1 | 0.55 s |
| `guardian_wake_smoke_v81` | ParticleEmitter | 20 | 0 (`Rate = 0`) | 1 | 1.15 s |
| `guardian_wake_ring_v81` | Beam | 0 | 0 | 1 | 0.8 s |
| `guardian_catch_snatch_v81` | ParticleEmitter | 24 | 0 (`Rate = 0`) | 1 | 0.7 s |
| `dash_whip_v81` | ParticleEmitter | 16 | 0 (`Rate = 0`) | 1 | 0.4 s |
| `sale_coin_spray_v81` | ParticleEmitter | 18 | 0 (`Rate = 0`) | 1 | 0.65 s |
| `rebirth_pillar_v81` | Beam | 0 | 0 | 1 | 1.2 s |
| `rebirth_ring_v81` | Beam | 0 | 0 | 1 | 1.0 s |
| `station_train_spark_v81` | ParticleEmitter | 9 | 0 (`Rate = 0`) | 1 | 0.25 s |

Worst realistic case (a hatch + a rare flare + a sheen at once): 64 particles over 1.2 s,
3 short-lived host parts, 0 saved parts, 0 loops. Rebirth (pillar + ring) is 2 host parts and 0
particles over 1.2 s. A sale (18) or one train bar (9) is one host part and under 0.7 s. With
Slow Mode on: **0** effects, **0** particles, **0** parts.

---

## 5. Exact apply steps for the publisher

Do these only when your chat owns `Place1.rbxl`. From the repo root after sync:

```sh
# 1. Tests (no place change)
cd devtools && lune run vfxv81/vfxv81_tests.luau          # expects: LUNE TESTS: 35 passed, 0 failed, 35 total

# 2. Install the modules into ReplicatedStorage.VfxV81 (dry run first, then write; place owner only)
lune run vfxv81/apply_vfxv81.luau
lune run vfxv81/apply_vfxv81.luau --apply

# 3. Wire the triggers in the place scripts the owner keeps in devtools/ sources:
# 3a. HatchClient.luau (runHatch, burst frame): keep the UI flash and sounds, remove the four
#     emitter calls (streakBurst:Emit(44), shardBurstCyan:Emit(10), shardBurstBlue:Emit(8),
#     shardBurstViolet:Emit(8)) and the makeBurstEmitter setup; create one VfxV81Player on the
#     client at startup (as in section 3) and call:
#       vfx.play("hatch_burst_v81", anchor.Position + Vector3.new(0, 3, 0))
#       vfx.play("hatch_land_ring_v81", anchor.Position + Vector3.new(0, 0.3, 0))
# 3b. FeelLogic.luau + FeelController.luau: change hatch_rare_lands.vfx to
#       { name = "rare_flare_v81", kind = "VfxV81", rarityAware = true }
#     and in FeelController.trigger, where effects.vfx and not slow is checked, branch on
#     kind == "VfxV81": play rare_flare_v81 at payload.position + Vector3.new(0, 3, 0) with
#     { rarity = rarity }, and for hatch_rare_lands also play rare_sheen_v81 there (same rarity).
#     guardian_spots.vfx -> name = "guardian_wake_smoke_v81", kind = "VfxV81": play at
#     payload.position + Vector3.new(0, 2.5, 0) and play guardian_wake_ring_v81 at
#     payload.position + Vector3.new(0, 0.2, 0).
#     caught_card.vfx and caught_pack.vfx (both nil today) -> name = "guardian_catch_snatch_v81",
#     kind = "VfxV81": play at payload.position + Vector3.new(0, 2, 0).
#     Keep the existing Slow Mode check; VfxV81Player checks SlowMode too.
# 3c. MovementVfx.luau (dash start, where dashTrailUntil is set): after the existing slow check,
#     call vfx.play("dash_whip_v81", root.Position, { cframe = root.CFrame }) with the same
#     VfxV81Player instance pattern (parent = the MovementVfxLocal folder, player = localPlayer).
# 3d. Stage 3 means three short edits in the place scripts the owner keeps in devtools/ sources
#     plus one new cue branch on the client. All three use the existing Remotes.AudioCue event
#     with the cue name "vfx81" and a payload table; AudioController.playCue (AudioController.luau
#     line 596) returns false for names it does not know, so the audio side ignores it.
#
#     Client router - FeelRunner.luau: it already connects AudioCue.OnClientEvent (lines 43-56)
#     and already handles "feel", "zone_gate_open" and "rebirth". Create one VfxV81Player there
#     at startup (same pattern as section 3: fxFolder in workspace, player = LocalPlayer), then
#     add one more branch to that same handler:
#       elseif name == "vfx81" and type(payload) == "table" then
#           if type(payload.effect) == "string" and typeof(payload.position) == "Vector3" then
#               vfx.play(payload.effect, payload.position)
#           end
#           if type(payload.second) == "string" and typeof(payload.secondPosition) == "Vector3" then
#               vfx.play(payload.second, payload.secondPosition)
#           end
#     VfxV81Player refuses every play while SlowMode is on, so this branch needs no extra check.
#
#     (i) Unit sale - ServerScriptService.HatchServer.luau, api.sellUnit(player, uid) (lines
#     2178-2211; the SellUnit RemoteFunction OnServerInvoke at lines 2451-2469 calls it). It
#     already looks up the sold unit model with
#       local actor = findActorForRecord(player, record)     -- line 2192
#     and removes it with destroyActor(actor). Right after that lookup, before destroyActor(actor),
#     save its position:
#       local sprayPos = (actor and actor.root) and actor.root.Position or nil
#     and before `return true, text` (after pushState), fire the cue through the existing
#     audioCueRemote (line 246; add a 3-line local vfxCue that calls
#     audioCueRemote:FireClient(player, "vfx81", payload) inside pcall):
#       if sprayPos then
#           vfxCue(player, { effect = "sale_coin_spray_v81", position = sprayPos + Vector3.new(0, 1.5, 0) })
#       end
#     The coin sound ("coin") is not changed.
#
#     (ii) Rebirth - ServerScriptService.GameServer.luau, doRebirth(player) (lines 3308-3347;
#     Rebirth.OnServerInvoke at line 1243 calls it through rebirthHandler). It already finds
#       local altar = mapAdditions:FindFirstChild("RebirthAltar")      -- line 3314
#       local orb = altar and altar:FindFirstChild("CrystalOrb")      -- line 3315
#     Right after `audioCue(player, "rebirth")` (line 3342; AudioCue is the local RemoteEvent in
#     GameServer) add:
#       if orb then
#           pcall(function()
#               AudioCue:FireClient(player, "vfx81", {
#                   effect = "rebirth_pillar_v81",
#                   position = orb.Position + Vector3.new(0, 4, 0),
#                   second = "rebirth_ring_v81",
#                   secondPosition = Vector3.new(orb.Position.X, orb.Position.Y - orb.Size.Y * 0.5 + 0.25, orb.Position.Z),
#               })
#           end)
#       end
#     If the altar pad top is lower than the orb underside, lower secondPosition to the pad top.
#
#     (iii) Treadmill train beat and upgrade - ServerScriptService.TreadmillServer.luau. It
#     already has audioCueRemote (line 55) and fireAudioCue(player, name) (lines 57-61). Give
#     fireAudioCue an optional payload argument:
#       local function fireAudioCue(player, name, payload)
#           pcall(function() audioCueRemote:FireClient(player, name, payload) end)
#       end
#     The deck lookup already exists in atOwnTreadmill (lines 200-203), and the treadmill model
#     comes from plotTreadmill(data.plot or 0):
#       local treadmill = plotTreadmill(data.plot or 0)
#       local deck = treadmill and (treadmill:FindFirstChild("TreadmillDeck")
#           or treadmill:FindFirstChild("Belt") or treadmill:FindFirstChild("DeckFrame"))
#       local deckPos = deck and deck.Position + Vector3.new(0, 0.4, 0) or nil
#     Train bar fill: in the 10/20 Hz loop, inside `if gained > 0 then` (lines 369-383), after
#     notify(player, "+" .. gained .. " Speed"), add:
#       if deckPos then fireAudioCue(player, "vfx81", { effect = "station_train_spark_v81", position = deckPos }) end
#     Upgrade bought: in upgradeTreadmill(player, fromRing) (lines 209-241), before
#     `return true, text`, add the same line (deckPos from the treadmill lookup above).
#     Existing fireAudioCue(player, "level_up") and "ui_error" calls keep their 2 arguments.

# 4. Re-export, verify and publish (place owner only, after OVERALL: PASS and an explicit yes)
lune run extract_scripts.luau
./verify.sh
node publish.mjs --saved      # then node publish.mjs with the owner's yes

# 5. Manual phone check after publish
#    - Hatch a pack: one 28-particle burst + one flat ring; no 70-particle shower.
#    - Hatch a Rare+ card: rarity colour flare + card sweep.
#    - Wake a guardian: red smoke column + ground ring. Get caught: red snatch burst.
#    - Dash: short cyan spark whip behind the player.
#    - Sell a duplicate unit: 18 gold coins arc up from the card for 0.65 s (coin sound unchanged).
#    - Rebirth at the altar: 18-stud pillar for 1.2 s, then a flat 18-stud ring on the pad.
#    - Treadmill: one train bar fills, or a level is bought: 9 cyan sparks at the deck for 0.25 s.
#    - Turn SLOW MODE on: none of the above play; the game speed is unchanged.
```

The apply tool only adds the `ReplicatedStorage.VfxV81` folder, its `effects` folder and 12
ModuleScripts (dry run on current main prints `16 change(s) pending`); it does not edit any
existing script and does not touch `Place1.rbxl` without `--apply`.

---

## 6. Locked rules check

- Standard R15 rigs only: no rig, model or accessory is touched by this pass.
- Real manhwa titles as plain text: no title, art, cover or likeness is added; the preview card
  face is a blank wordless card with a cyan frame.
- Free packs only, no PvP: no balance, price, odds, save field or remote is touched.
- Navy glass palette unchanged: no GUI file is changed; colours reuse the palette and the
  `FeelLogic.RarityColors` values.
- Version labels `0.0.0`: no `GameConfig.Version`, changelog or settings label is changed.
- No new image upload: all 12 uses are existing Approved vfxkit textures (7 distinct:
  `hatch_burst_2`, `card_shine`, `shadow_smoke`, `spark_trail`, `ripple_ring`, `coin_pop`,
  `gate_flash`); group 5809182 is not touched.
- `Place1.rbxl`, `publish.mjs`, `.env` and `bin/` are not edited or synced.

## 7. What was and was not checked

Checked headless: `lune run vfxv81/vfxv81_tests.luau` (35 passed), `lune run
vfxv81/export_previews.luau` (12 effects), `python3 devtools/vfxv81/render_previews.py` (24
PNGs), a look at the 8 new stage 3 contact sheets and peak stills, a dry run of `lune run
vfxv81/apply_vfxv81.luau` (reads `Place1.rbxl` only, reports 16 pending changes), and
`devtools/verify.sh` (OVERALL: PASS; see the sync report for the exact test counts).

Not checked: live playback in Roblox Studio or on a phone, real particle visuals under the
0.78.0 lighting and bloom, how the gold coins and the gold-tier rebirth column read on a small
screen, the real phone frame time, and the wiring in step 3 (not applied here). Manual step:
place owner runs the steps in section 5, then checks the nine beats on a phone with Slow Mode
off and on.
