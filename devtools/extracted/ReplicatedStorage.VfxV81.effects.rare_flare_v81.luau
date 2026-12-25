--!strict
-- rare_flare_v81: stage 1. Rarity-coloured 36-particle flare when a Rare or better card lands.
-- Replaces the old 24-particle hatch_burst_2 call in FeelController (one colour for all rarities).
-- Texture: vfxkit hatch_burst_2 (Approved, group 5809182).

return {
	id = "rare_flare_v81",
	stage = 1,
	trigger = "rare_hatch",
	kind = "ParticleEmitter",
	texture = "hatch_burst_2",
	assetId = "rbxassetid://88951453941824",
	particleCount = 36,
	lifetime = { min = 0.45, max = 1.0 },
	duration = 1.2,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 240, 248, 255 } },
		{ t = 0.35, rgb = { 168, 85, 247 } },
		{ t = 1, rgb = { 5, 20, 40 } },
	},
	rarityColors = {
		Rare = {
			{ t = 0, rgb = { 240, 248, 255 } },
			{ t = 0.35, rgb = { 30, 144, 255 } },
			{ t = 1, rgb = { 5, 20, 40 } },
		},
		Epic = {
			{ t = 0, rgb = { 240, 248, 255 } },
			{ t = 0.35, rgb = { 168, 85, 247 } },
			{ t = 1, rgb = { 5, 20, 40 } },
		},
		Legendary = {
			{ t = 0, rgb = { 240, 248, 255 } },
			{ t = 0.35, rgb = { 255, 182, 39 } },
			{ t = 1, rgb = { 5, 20, 40 } },
		},
		Mythic = {
			{ t = 0, rgb = { 240, 248, 255 } },
			{ t = 0.35, rgb = { 255, 70, 90 } },
			{ t = 1, rgb = { 5, 20, 40 } },
		},
	},
	emitter = {
		shape = "Sphere",
		shapeStyle = "Surface",
		shapeInOut = "Outward",
		speed = { min = 8, max = 22 },
		spreadAngle = { x = 180, y = 180 },
		acceleration = { x = 0, y = 3, z = 0 },
		drag = 1.8,
		size = {
			{ t = 0, v = 0.5 },
			{ t = 0.25, v = 2.6 },
			{ t = 1, v = 0 },
		},
		transparency = {
			{ t = 0, v = 0 },
			{ t = 0.6, v = 0.1 },
			{ t = 1, v = 1 },
		},
		lightEmission = 1,
		lightInfluence = 0,
		orientation = "FacingCamera",
		rotation = { min = 0, max = 360 },
		rotSpeed = { min = -90, max = 90 },
		zOffset = 1.5,
	},
}
