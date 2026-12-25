--!strict
-- dash_whip_v81: stage 2. A short cyan spark whip left behind the player after a dash.
-- Replaces the old generic dustBurst + billboard work in MovementVfx for the dash beat.
-- Texture: vfxkit spark_trail (Approved, group 5809182).

return {
	id = "dash_whip_v81",
	stage = 2,
	trigger = "dash",
	kind = "ParticleEmitter",
	texture = "spark_trail",
	assetId = "rbxassetid://128148691061421",
	particleCount = 16,
	lifetime = { min = 0.18, max = 0.32 },
	duration = 0.4,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 240, 248, 255 } },
		{ t = 0.4, rgb = { 0, 212, 255 } },
		{ t = 1, rgb = { 30, 144, 255 } },
	},
	emitter = {
		shape = "Sphere",
		shapeStyle = "Surface",
		shapeInOut = "Outward",
		speed = { min = 6, max = 14 },
		spreadAngle = { x = 45, y = 45 },
		emissionDirection = "Back",
		acceleration = { x = 0, y = 2, z = 0 },
		drag = 2,
		size = {
			{ t = 0, v = 0.35 },
			{ t = 0.3, v = 1.2 },
			{ t = 1, v = 0 },
		},
		transparency = {
			{ t = 0, v = 0 },
			{ t = 0.5, v = 0.2 },
			{ t = 1, v = 1 },
		},
		lightEmission = 1,
		lightInfluence = 0,
		orientation = "VelocityParallel",
		rotation = { min = 0, max = 0 },
		rotSpeed = { min = 0, max = 0 },
		zOffset = 1.5,
	},
}
