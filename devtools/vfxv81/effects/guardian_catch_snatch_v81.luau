--!strict
-- guardian_catch_snatch_v81: stage 2. One inward red smoke burst when a guardian catches the player.
-- There was no world VFX on a catch before (FeelLogic caught_card / caught_pack had vfx = nil).
-- Texture: vfxkit shadow_smoke (Approved, group 5809182).

return {
	id = "guardian_catch_snatch_v81",
	stage = 2,
	trigger = "guardian_catch",
	kind = "ParticleEmitter",
	texture = "shadow_smoke",
	assetId = "rbxassetid://113742582237702",
	particleCount = 24,
	lifetime = { min = 0.35, max = 0.6 },
	duration = 0.7,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 255, 70, 90 } },
		{ t = 0.5, rgb = { 168, 40, 60 } },
		{ t = 1, rgb = { 5, 20, 40 } },
	},
	emitter = {
		shape = "Sphere",
		shapeStyle = "Surface",
		shapeInOut = "Outward",
		speed = { min = 10, max = 20 },
		spreadAngle = { x = 180, y = 180 },
		acceleration = { x = 0, y = -4, z = 0 },
		drag = 3,
		size = {
			{ t = 0, v = 0.8 },
			{ t = 0.3, v = 2.4 },
			{ t = 1, v = 0 },
		},
		transparency = {
			{ t = 0, v = 0 },
			{ t = 0.55, v = 0.2 },
			{ t = 1, v = 1 },
		},
		lightEmission = 0.5,
		lightInfluence = 0.1,
		orientation = "FacingCamera",
		rotation = { min = 0, max = 360 },
		rotSpeed = { min = -180, max = 180 },
		zOffset = 1,
	},
}
