--!strict
-- VfxCatalog: VFX pack 2 texture ids and suggested ParticleEmitter / Beam settings for
-- Steal a Manhwa Pack. Pure data plus pure helpers: no Roblox APIs and no Instance.new.
-- Require it on the server or client with require(ServerStorage.VfxCatalog); the Lune
-- tests load it straight from ServerStorage/VfxCatalog.lua.
--
-- Keypoint format (plain tables so the module runs in Lune):
--   size         = { { time = 0, value = 1.2 }, ... }         studs, time 0..1 (NumberSequence; Beam width0 -> width1)
--   transparency = { { time = 0, value = 1 }, ... }           0 = opaque, 1 = invisible (NumberSequence)
--   color        = { { time = 0, color = "#ffffff" }, ... }   0..1, time 0..1 (ColorSequence)
--   lifetime     = { min = 0.35, max = 0.55 }                 seconds (NumberRange.new)
--   rate         = particles/s for a ParticleEmitter, pulses/s for a Beam
--   easing       = { style = "Quad", direction = "Out" }      Enum.EasingStyle / Enum.EasingDirection
--
-- Each effect has:
--   id, assetId, file, kind ("ParticleEmitter" or "Beam"), where, budget,
--   properties (full quality) and lowQuality (same shape, rate and lifetime halved).
-- budget = the most instances of that effect that may be alive at once on one client.
--
-- Low quality rule: use lowQuality when more than LowQualityAliveLimit (12) effects are
-- alive at once, or when the player has the performance switch on. See shouldUseLowQuality.
--
-- Uploaded ids: vfxkit/asset_ids.json (creator group 5809182). Sources: vfxkit/textures/.

local VfxCatalog = {}

VfxCatalog.GroupId = 5809182
VfxCatalog.Pack = "vfx2"
VfxCatalog.LowQualityAliveLimit = 12

VfxCatalog.Order = {
	"hatch_burst_2",
	"card_shine",
	"coin_pop",
	"gate_flash",
	"shadow_smoke",
	"spark_trail",
	"zone_mote_warm",
	"zone_mote_cool",
	"ripple_ring",
}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in pairs(value) do
		out[key] = deepCopy(inner)
	end
	return out
end

-- Low-quality variant: same property set, with rate and both lifetime bounds halved.
local function lowVariant(properties: any): any
	local low = deepCopy(properties)
	low.rate = properties.rate * 0.5
	low.lifetime = { min = properties.lifetime.min * 0.5, max = properties.lifetime.max * 0.5 }
	return low
end

VfxCatalog.Effects = {
	hatch_burst_2 = {
		name = "hatch_burst_2",
		id = 88951453941824,
		assetId = "rbxassetid://88951453941824",
		file = "vfxkit/textures/hatch_burst_2.png",
		kind = "ParticleEmitter",
		where = "Legendary or Mythic hatch: at the hatch anchor when the 30 s timer ends and the card bursts.",
		budget = 2,
		properties = {
			rate = 36,
			lifetime = { min = 0.35, max = 0.55 },
			size = {
				{ time = 0, value = 1.2 },
				{ time = 0.35, value = 5.2 },
				{ time = 1, value = 8.0 },
			},
			transparency = {
				{ time = 0, value = 0.05 },
				{ time = 0.25, value = 0.0 },
				{ time = 0.75, value = 0.35 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.5, color = "#eaf9ff" },
				{ time = 1, color = "#cfefff" },
			},
			lightEmission = 1,
			lightInfluence = 0,
			easing = { style = "Quad", direction = "Out" },
			speed = { min = 0.5, max = 1.5 },
			spreadAngle = { x = 180, y = 180 },
			rotation = { min = 0, max = 0 },
			rotSpeed = { min = -20, max = 20 },
			drag = 0.5,
			acceleration = { x = 0, y = 0, z = 0 },
			orientation = "FacingCamera",
			shape = "Sphere",
			zOffset = 1.2,
		},
	},
	card_shine = {
		name = "card_shine",
		id = 120557679845539,
		assetId = "rbxassetid://120557679845539",
		file = "vfxkit/textures/card_shine.png",
		kind = "Beam",
		where = "Rare or better card pull: one Beam sweep across the card face in the reveal panel; can also drive an ImageLabel sweep.",
		budget = 2,
		properties = {
			rate = 0.8,
			lifetime = { min = 0.40, max = 0.50 },
			size = {
				{ time = 0, value = 4.6 },
				{ time = 1, value = 4.6 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.18, value = 0 },
				{ time = 0.72, value = 0.1 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.5, color = "#eaf9ff" },
				{ time = 1, color = "#9fdcff" },
			},
			lightEmission = 1,
			lightInfluence = 0,
			easing = { style = "Quad", direction = "Out" },
			textureSpeed = 2.4,
			textureLength = 1,
			textureMode = "Wrap",
			segments = 6,
			faceCamera = false,
		},
	},
	coin_pop = {
		name = "coin_pop",
		id = 125061771999394,
		assetId = "rbxassetid://125061771999394",
		file = "vfxkit/textures/coin_pop.png",
		kind = "ParticleEmitter",
		where = "Income pickups: at the player's plot income point or coin label when coins are collected (Emit 3-5 per pop).",
		budget = 6,
		properties = {
			rate = 24,
			lifetime = { min = 0.30, max = 0.50 },
			size = {
				{ time = 0, value = 0.5 },
				{ time = 0.35, value = 1.1 },
				{ time = 1, value = 0.35 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.10, value = 0.05 },
				{ time = 0.65, value = 0.25 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#fff8e6" },
				{ time = 0.5, color = "#ffe28a" },
				{ time = 1, color = "#ffb627" },
			},
			lightEmission = 1,
			lightInfluence = 0,
			easing = { style = "Back", direction = "Out" },
			speed = { min = 3, max = 7 },
			spreadAngle = { x = 55, y = 55 },
			rotation = { min = 0, max = 360 },
			rotSpeed = { min = -120, max = 120 },
			drag = 3,
			acceleration = { x = 0, y = 7, z = 0 },
			orientation = "FacingCamera",
			shape = "Sphere",
			zOffset = 1.2,
		},
	},
	gate_flash = {
		name = "gate_flash",
		id = 136694700660606,
		assetId = "rbxassetid://136694700660606",
		file = "vfxkit/textures/gate_flash.png",
		kind = "Beam",
		where = "Zone gate opening: vertical Beam from the gate threshold to the top of the gate frame when a zone unlocks or a player passes through.",
		budget = 1,
		properties = {
			rate = 1.0,
			lifetime = { min = 0.80, max = 0.90 },
			size = {
				{ time = 0, value = 4.2 },
				{ time = 1, value = 8.4 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.15, value = 0.05 },
				{ time = 0.70, value = 0.15 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.4, color = "#bff4ff" },
				{ time = 1, color = "#9fdcff" },
			},
			lightEmission = 1,
			lightInfluence = 0,
			easing = { style = "Quad", direction = "Out" },
			textureSpeed = 6.0,
			textureLength = 1,
			textureMode = "Wrap",
			segments = 10,
			faceCamera = false,
		},
	},
	shadow_smoke = {
		name = "shadow_smoke",
		id = 113742582237702,
		assetId = "rbxassetid://113742582237702",
		file = "vfxkit/textures/shadow_smoke.png",
		kind = "ParticleEmitter",
		where = "p6 zone and the Shadow Gatekeeper: one lazy looping emitter per zone area, plus a puff behind the gatekeeper during its alarm or chase.",
		budget = 4,
		properties = {
			rate = 10,
			lifetime = { min = 1.2, max = 1.8 },
			size = {
				{ time = 0, value = 1.6 },
				{ time = 0.4, value = 3.0 },
				{ time = 1, value = 4.2 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.15, value = 0.2 },
				{ time = 0.65, value = 0.55 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.5, color = "#dff7ff" },
				{ time = 1, color = "#9fdcff" },
			},
			lightEmission = 0.15,
			lightInfluence = 0.6,
			easing = { style = "Sine", direction = "Out" },
			speed = { min = 0.6, max = 1.6 },
			spreadAngle = { x = 70, y = 70 },
			rotation = { min = 0, max = 360 },
			rotSpeed = { min = -25, max = 25 },
			drag = 1.2,
			acceleration = { x = 0, y = 1.2, z = 0 },
			orientation = "FacingCamera",
			shape = "Box",
			zOffset = 0.4,
		},
	},
	spark_trail = {
		name = "spark_trail",
		id = 128148691061421,
		assetId = "rbxassetid://128148691061421",
		file = "vfxkit/textures/spark_trail.png",
		kind = "ParticleEmitter",
		where = "Sprint trail: on the local character's HumanoidRootPart while sprinting (speed above walk speed).",
		budget = 3,
		properties = {
			rate = 28,
			lifetime = { min = 0.20, max = 0.35 },
			size = {
				{ time = 0, value = 0.55 },
				{ time = 0.3, value = 0.38 },
				{ time = 1, value = 0.06 },
			},
			transparency = {
				{ time = 0, value = 0.05 },
				{ time = 0.55, value = 0.25 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.5, color = "#bff4ff" },
				{ time = 1, color = "#9fdcff" },
			},
			lightEmission = 1,
			lightInfluence = 0,
			easing = { style = "Quad", direction = "Out" },
			speed = { min = 2, max = 5 },
			spreadAngle = { x = 35, y = 35 },
			rotation = { min = 0, max = 0 },
			rotSpeed = { min = 0, max = 0 },
			drag = 2,
			acceleration = { x = 0, y = 1.5, z = 0 },
			orientation = "VelocityParallel",
			shape = "Sphere",
			zOffset = 1.5,
		},
	},
	zone_mote_warm = {
		name = "zone_mote_warm",
		id = 121853039371105,
		assetId = "rbxassetid://121853039371105",
		file = "vfxkit/textures/zone_mote_warm.png",
		kind = "ParticleEmitter",
		where = "Warm zones (spawn, lane, market): one low-rate Box emitter per zone volume so gold motes drift through the air.",
		budget = 2,
		properties = {
			rate = 4,
			lifetime = { min = 3.0, max = 4.5 },
			size = {
				{ time = 0, value = 0.35 },
				{ time = 0.5, value = 0.55 },
				{ time = 1, value = 0.30 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.18, value = 0.12 },
				{ time = 0.78, value = 0.38 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#fff8e6" },
				{ time = 0.5, color = "#ffe28a" },
				{ time = 1, color = "#ffb627" },
			},
			lightEmission = 0.9,
			lightInfluence = 0.4,
			easing = { style = "Sine", direction = "InOut" },
			speed = { min = 0.4, max = 1.1 },
			spreadAngle = { x = 180, y = 180 },
			rotation = { min = 0, max = 360 },
			rotSpeed = { min = -40, max = 40 },
			drag = 0.4,
			acceleration = { x = 0, y = 0.5, z = 0 },
			orientation = "FacingCamera",
			shape = "Box",
			zOffset = 0.5,
		},
	},
	zone_mote_cool = {
		name = "zone_mote_cool",
		id = 96210597603457,
		assetId = "rbxassetid://96210597603457",
		file = "vfxkit/textures/zone_mote_cool.png",
		kind = "ParticleEmitter",
		where = "Cool zones (p6, Shadow Gate, canyon, night zones): one low-rate Box emitter per zone volume so cyan-blue motes drift through the air.",
		budget = 2,
		properties = {
			rate = 4,
			lifetime = { min = 3.2, max = 4.8 },
			size = {
				{ time = 0, value = 0.35 },
				{ time = 0.5, value = 0.55 },
				{ time = 1, value = 0.30 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.18, value = 0.12 },
				{ time = 0.78, value = 0.38 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.5, color = "#cfefff" },
				{ time = 1, color = "#00d4ff" },
			},
			lightEmission = 0.9,
			lightInfluence = 0.3,
			easing = { style = "Sine", direction = "InOut" },
			speed = { min = 0.4, max = 1.1 },
			spreadAngle = { x = 180, y = 180 },
			rotation = { min = 0, max = 360 },
			rotSpeed = { min = -40, max = 40 },
			drag = 0.4,
			acceleration = { x = 0, y = 0.45, z = 0 },
			orientation = "FacingCamera",
			shape = "Box",
			zOffset = 0.5,
		},
	},
	ripple_ring = {
		name = "ripple_ring",
		id = 120891337225639,
		assetId = "rbxassetid://120891337225639",
		file = "vfxkit/textures/ripple_ring.png",
		kind = "Beam",
		where = "Landing or rebirth pulse: flat on the ground under the player after a hard landing, and on the Rebirth Altar when a rebirth completes. Use two ground attachments 12 studs apart with FaceCamera = false so the ring stays flat.",
		budget = 2,
		properties = {
			rate = 1.0,
			lifetime = { min = 0.70, max = 0.90 },
			size = {
				{ time = 0, value = 12.0 },
				{ time = 1, value = 12.0 },
			},
			transparency = {
				{ time = 0, value = 1 },
				{ time = 0.12, value = 0 },
				{ time = 0.55, value = 0.25 },
				{ time = 1, value = 1 },
			},
			color = {
				{ time = 0, color = "#ffffff" },
				{ time = 0.5, color = "#dff7ff" },
				{ time = 1, color = "#9fdcff" },
			},
			lightEmission = 1,
			lightInfluence = 0,
			easing = { style = "Quad", direction = "Out" },
			textureSpeed = 0,
			textureLength = 1,
			textureMode = "Clamp",
			segments = 4,
			faceCamera = false,
		},
	},
}

-- Derived data: every effect gets its low-quality set (rate and lifetime halved).
for _, name in ipairs(VfxCatalog.Order) do
	local effect = VfxCatalog.Effects[name]
	effect.lowQuality = lowVariant(effect.properties)
end

function VfxCatalog.get(name: string)
	return VfxCatalog.Effects[name]
end

function VfxCatalog.assetId(name: string): string?
	local effect = VfxCatalog.Effects[name]
	return effect and effect.assetId or nil
end

function VfxCatalog.numericId(name: string): number?
	local effect = VfxCatalog.Effects[name]
	return effect and effect.id or nil
end

function VfxCatalog.propertiesFor(name: string, lowQuality: boolean?)
	local effect = VfxCatalog.Effects[name]
	if not effect then
		return nil
	end
	return if lowQuality then effect.lowQuality else effect.properties
end

-- Cost in particles per second for one instance at the chosen quality.
-- A Beam emits no particles, so its particle cost is 0 at both qualities.
function VfxCatalog.particleRate(name: string, lowQuality: boolean?): number
	local effect = VfxCatalog.Effects[name]
	if not effect or effect.kind ~= "ParticleEmitter" then
		return 0
	end
	local properties = if lowQuality then effect.lowQuality else effect.properties
	return properties.rate
end

-- Rule for the low-quality variant: more than 12 effects alive at once, or the
-- player has the performance switch on.
function VfxCatalog.shouldUseLowQuality(aliveEffects: number, performanceSwitchOn: boolean): boolean
	return performanceSwitchOn == true or aliveEffects > VfxCatalog.LowQualityAliveLimit
end

-- Returns a copy of the ordered effect names so callers cannot mutate VfxCatalog.Order.
function VfxCatalog.names(): { string }
	return table.clone(VfxCatalog.Order)
end

return VfxCatalog
