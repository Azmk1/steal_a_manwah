--!strict
-- guardian_wake_smoke_v81: stage 2. One red-rim smoke column as a guardian wakes.
-- Replaces the old 8-particle shadow_smoke puff in FeelController (guardian_spots).
-- Texture: vfxkit shadow_smoke (Approved, group 5809182).

return {
	id = "guardian_wake_smoke_v81",
	stage = 2,
	trigger = "guardian_wake",
	kind = "ParticleEmitter",
	texture = "shadow_smoke",
	assetId = "rbxassetid://113742582237702",
	particleCount = 20,
	lifetime = { min = 0.6, max = 1.0 },
	duration = 1.15,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 255, 70, 90 } },
		{ t = 0.4, rgb = { 120, 34, 58 } },
		{ t = 1, rgb = { 5, 20, 40 } },
	},
	emitter = {
		shape = "Sphere",
		shapeStyle = "Volume",
		shapeInOut = "Outward",
		speed = { min = 3, max = 8 },
		spreadAngle = { x = 180, y = 180 },
		acceleration = { x = 0, y = 4, z = 0 },
		drag = 2,
		size = {
			{ t = 0, v = 1.2 },
			{ t = 0.4, v = 2.8 },
			{ t = 1, v = 0.2 },
		},
		transparency = {
			{ t = 0, v = 0.1 },
			{ t = 0.6, v = 0.35 },
			{ t = 1, v = 1 },
		},
		lightEmission = 0.35,
		lightInfluence = 0.2,
		orientation = "FacingCamera",
		rotation = { min = 0, max = 360 },
		rotSpeed = { min = -60, max = 60 },
		zOffset = 0.5,
	},
}
