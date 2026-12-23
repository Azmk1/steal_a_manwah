# VFX pack 2 guide — Steal a Manhwa Pack

Nine original, wordless VFX textures and their effect kit for rare hatches, card pulls, income
pickups, zone gates, the p6 zone / Shadow Gatekeeper, sprinting, zone particles and landing or
rebirth pulses. Everything here is built for phones first: power-of-two RGBA PNGs, transparent
borders, each file under 200 KB, small budgets and a low-quality variant that halves rate and
lifetime.

Nothing in this pack edits or publishes `Place1.rbxl`. The place owner inserts the catalog and
calls it when ready.

| What | Where |
| --- | --- |
| Texture PNGs | `vfxkit/textures/<name>.png` |
| Uploaded ids + moderation state | `vfxkit/asset_ids.json` (creator group `5809182`, asset type `Image`) |
| Generator + validator | `vfxkit/build_vfx2.py` |
| Uploader | `vfxkit/upload_vfx2.py` |
| Effect kit module (pure data) | `ServerStorage/VfxCatalog.lua` |
| Lune tests | `devtools/tests/vfx_catalog_tests.luau` |

## 1. Textures (all Approved Image assets)

| Texture | Size | Bytes | Asset id | What it is |
| --- | --- | ---: | --- | --- |
| `hatch_burst_2` | 512 × 512 | 195,010 | `88951453941824` | Bigger, sharper six-spoke burst ring for a Legendary or Mythic hatch |
| `card_shine` | 256 × 256 | 20,248 | `120557679845539` | Thin diagonal light streak that sweeps across a card face |
| `coin_pop` | 128 × 128 | 13,959 | `125061771999394` | Small soft gold coin glint for income pickups |
| `gate_flash` | 256 × 512 | 70,084 | `136694700660606` | Vertical cyan light curtain for a zone gate opening |
| `shadow_smoke` | 256 × 256 | 31,615 | `113742582237702` | Soft dark smoke puff with a cyan rim light |
| `spark_trail` | 64 × 64 | 3,908 | `128148691061421` | Small bright cyan-white spark for the sprint trail |
| `zone_mote_warm` | 32 × 32 | 1,174 | `121853039371105` | Tiny warm gold drifting mote |
| `zone_mote_cool` | 32 × 32 | 1,157 | `96210597603457` | Tiny cool cyan-blue drifting mote |
| `ripple_ring` | 512 × 512 | 122,687 | `120891337225639` | Flat elliptical ground ripple ring for a landing or rebirth pulse |

Validation (`python3 vfxkit/build_vfx2.py --only verify`): every file is an RGBA PNG (color type 6),
power-of-two, at most 512 px, has a fully transparent border and visible alpha, and is under
204,800 bytes. Every id in `vfxkit/asset_ids.json` has `moderationState = "Approved"` and
`state = "Active"`. The Lune test checks the PNG headers, sizes, byte counts and ids again.

## 2. Effects: where they play and what they cost

`PPS` means particles per second for one live instance (the `ParticleEmitter.Rate` while the effect
is emitting). `budget` is the most instances of that effect that may be alive at once on one
client. A `Beam` emits no particles, so its particle cost is 0 at both qualities; its `rate` in the
catalog is pulses per second instead.

| Effect | Kind | Where it is meant to play | Budget | Full PPS | Low PPS | Budgeted full → low PPS |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `hatch_burst_2` | ParticleEmitter | Legendary or Mythic hatch: at the hatch anchor when the 30 s timer ends and the card bursts | 2 | 36 | 18 | 72 → 36 |
| `card_shine` | Beam | Rare or better card pull: one sweep across the card face in the reveal panel (also works as an `ImageLabel` sweep) | 2 | 0 (0.8 beam pulses/s) | 0 (0.4 pulses/s) | 0 → 0 |
| `coin_pop` | ParticleEmitter | Income pickups: at the player's plot income point or coin label when coins are collected | 6 | 24 | 12 | 144 → 72 |
| `gate_flash` | Beam | Zone gate opening: vertical curtain from the gate threshold to the top of the frame when a zone unlocks or a player passes through | 1 | 0 (1.0 beam pulses/s) | 0 (0.5 pulses/s) | 0 → 0 |
| `shadow_smoke` | ParticleEmitter | p6 zone and the Shadow Gatekeeper: one lazy looping emitter per zone area and a puff behind the gatekeeper during its alarm or chase | 4 | 10 | 5 | 40 → 20 |
| `spark_trail` | ParticleEmitter | Sprint trail: on the local character's `HumanoidRootPart` while sprinting (speed above walk speed) | 3 | 28 | 14 | 84 → 42 |
| `zone_mote_warm` | ParticleEmitter | Warm zones (spawn, lane, market): one low-rate Box emitter per zone volume | 2 | 4 | 2 | 8 → 4 |
| `zone_mote_cool` | ParticleEmitter | Cool zones (p6, Shadow Gate, canyon, night zones): one low-rate Box emitter per zone volume | 2 | 4 | 2 | 8 → 4 |
| `ripple_ring` | Beam | Landing or rebirth pulse: flat on the ground after a hard landing, and on the Rebirth Altar when a rebirth completes | 2 | 0 (1.0 beam pulses/s) | 0 (0.5 pulses/s) | 0 → 0 |

Totals:

- One live instance of every particle effect running at once costs **106 particles/s** at full
  quality and **53 particles/s** at low quality.
- With every budget slot full (24 effect instances alive at once), the worst case is
  **356 particles/s** at full quality and **178 particles/s** at low quality. Beams add 0
  particles/s.
- One-shot effects: a `hatch_burst_2` burst is about 16 particles (36/s × 0.45 s), a `coin_pop`
  pop is about 10 particles (24/s × 0.4 s) when driven by `Rate`, or use `Emit(3–5)` for a smaller
  pop. `budget` counts live instances, not particles.

## 3. Low-quality rule

Use the `lowQuality` property set when **either** of these is true:

1. **More than 12 effects are alive at once** (all effects from this kit, across all players and
   zones on this client), or
2. **The player has the performance switch on.**

The module exposes the rule as pure logic:

```lua
VfxCatalog.LowQualityAliveLimit -- 12
VfxCatalog.shouldUseLowQuality(aliveEffects, performanceSwitchOn) -- true when aliveEffects > 12 or the switch is on
```

An effect counts as alive while it is enabled with a non-zero rate, or while a one-shot burst or
Beam is still visible. The low-quality variant halves `rate` and both `lifetime` bounds and keeps
`size`, `transparency`, `color`, `lightEmission`, `lightInfluence`, `easing`, the kind-specific
properties and `budget` the same. `VfxCatalog.particleRate(name, true)` gives the halved cost.

## 4. Using the catalog

`ServerStorage/VfxCatalog.lua` is pure data plus pure helpers. It creates no instances and uses no
Roblox APIs, so the Lune tests load it directly. Each entry has `id`, `assetId`, `file`, `kind`
(`"ParticleEmitter"` or `"Beam"`), `where`, `budget`, `properties` and `lowQuality`.

```lua
local ServerStorage = game:GetService("ServerStorage")
local VfxCatalog = require(ServerStorage.VfxCatalog)

local function numberSequence(keypoints)
	local items = {}
	for _, kp in ipairs(keypoints) do
		table.insert(items, NumberSequenceKeypoint.new(kp.time, kp.value))
	end
	return NumberSequence.new(items)
end

local function colorSequence(keypoints)
	local items = {}
	for _, kp in ipairs(keypoints) do
		table.insert(items, ColorSequenceKeypoint.new(kp.time, Color3.fromHex(kp.color)))
	end
	return ColorSequence.new(items)
end

-- Pick the quality set from the shared rule.
local useLow = VfxCatalog.shouldUseLowQuality(aliveEffects, performanceSwitchOn)
local effect = VfxCatalog.get("coin_pop")
local props = VfxCatalog.propertiesFor("coin_pop", useLow)

if effect.kind == "ParticleEmitter" then
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = effect.assetId
	emitter.Rate = props.rate
	emitter.Lifetime = NumberRange.new(props.lifetime.min, props.lifetime.max)
	emitter.Size = numberSequence(props.size)
	emitter.Transparency = numberSequence(props.transparency)
	emitter.Color = colorSequence(props.color)
	emitter.LightEmission = props.lightEmission
	emitter.LightInfluence = props.lightInfluence
	emitter.Speed = NumberRange.new(props.speed.min, props.speed.max)
	emitter.SpreadAngle = Vector2.new(props.spreadAngle.x, props.spreadAngle.y)
	emitter.Rotation = NumberRange.new(props.rotation.min, props.rotation.max)
	emitter.RotSpeed = NumberRange.new(props.rotSpeed.min, props.rotSpeed.max)
	emitter.Drag = props.drag
	emitter.Acceleration = Vector3.new(props.acceleration.x, props.acceleration.y, props.acceleration.z)
	emitter.Orientation = Enum.ParticleOrientation[props.orientation]
	emitter.Shape = Enum.ParticleEmitterShape[props.shape]
	emitter.ZOffset = props.zOffset
	-- easing: TweenInfo.new(duration, Enum.EasingStyle[props.easing.style], Enum.EasingDirection[props.easing.direction])
else
	-- Beam: textureSpeed -> TextureSpeed, textureLength -> TextureLength,
	-- textureMode -> Enum.TextureMode[props.textureMode], segments -> Segments,
	-- faceCamera -> FaceCamera; size[1].value / size[#size].value -> Width0 / Width1.
end
```

Beam placement notes:

- `card_shine`: put the two `Attachment`s on the left and right edges of the card face; the Beam
  width (`size` values, 4.6 studs) spans the card height. `textureSpeed = 2.4` sweeps the streak.
- `gate_flash`: put the attachments at the gate threshold and the top of the gate frame; the Beam
  width opens from 4.2 to 8.4 studs (`size` keypoints). `textureSpeed = 6.0` scrolls the curtain.
- `ripple_ring`: put both attachments flat on the ground, 12 studs apart, with their up vectors
  pointing up and `FaceCamera = false`, so the elliptical ripple stays flat on the floor. Beam
  width (`size`, 12 studs) covers the ring; tween the attachment spread or root scale for the
  pulse.

Respect `budget`: count live instances per effect on the client and do not spawn past the budget.
If the next spawn would pass it, reuse an existing instance or skip the spawn. Keep emitters on
invisible anchor parts with `Anchored = true`, `CanCollide = false`, `CanTouch = false`,
`CanQuery = false` and `CastShadow = false`, as the current movement VFX does.

## 5. Checks

From the repo root:

```bash
python3 vfxkit/build_vfx2.py              # rebuild all nine PNGs and validate them
python3 vfxkit/build_vfx2.py --only verify
python3 vfxkit/upload_vfx2.py --dry-run   # show upload state
python3 vfxkit/upload_vfx2.py --refresh   # re-check moderation of recorded ids
```

With the repo virtual environment (`devtools/.venv`), use its Python for Pillow:

```bash
devtools/.venv/bin/python vfxkit/build_vfx2.py --only verify
devtools/.venv/bin/python vfxkit/upload_vfx2.py --refresh
cd devtools && lune run tests/vfx_catalog_tests.luau
cd devtools && ./verify.sh
```

## 6. Not verified in engine

There is no Roblox Studio or phone profiler in the cloud chat. The PNGs were reviewed as local
preview sheets, and the upload API reports all nine as `Approved`, but how the effects look under
the game's lighting, how the beams sit on real card and gate geometry, and the real phone frame
time were not measured. Check those on the first in-game use.
