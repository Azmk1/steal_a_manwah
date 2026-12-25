--!strict
-- hatch_burst_v81: stage 1. One 28-particle burst when a hatch pack pops.
-- Replaces the old 70-particle four-emitter split in HatchClient (44 streaks + 26 shards).
-- Texture: vfxkit hatch_burst_2 (Approved, group 5809182).

return {
	id = "hatch_burst_v81",
	stage = 1,
	trigger = "hatch_complete",
	kind = "ParticleEmitter",
	texture = "hatch_burst_2",
	assetId = "rbxassetid://88951453941824",
	particleCount = 28,
	lifetime = { min = 0.35, max = 0.75 },
	duration = 0.9,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 0, 212, 255 } },
		{ t = 0.45, rgb = { 240, 248, 255 } },
		{ t = 1, rgb = { 30, 144, 255 } },
	},
	emitter = {
		shape = "Sphere",
		shapeStyle = "Surface",
		shapeInOut = "Outward",
		speed = { min = 14, max = 28 },
		spreadAngle = { x = 180, y = 180 },
		acceleration = { x = 0, y = -6, z = 0 },
		drag = 2.4,
		size = {
			{ t = 0, v = 0.6 },
			{ t = 0.3, v = 2.2 },
			{ t = 1, v = 0 },
		},
		transparency = {
			{ t = 0, v = 0 },
			{ t = 0.65, v = 0.15 },
			{ t = 1, v = 1 },
		},
		lightEmission = 1,
		lightInfluence = 0,
		orientation = "FacingCamera",
		rotation = { min = 0, max = 360 },
		rotSpeed = { min = -140, max = 140 },
		zOffset = 1,
	},
}
