--!strict
-- sale_coin_spray_v81: stage 3. A short gold coin spray up from the sold unit's card.
-- Plays when a duplicate unit sells for coins; the coin sound already exists.
-- Texture: vfxkit coin_pop (Approved, group 5809182).

return {
	id = "sale_coin_spray_v81",
	stage = 3,
	trigger = "unit_sale",
	kind = "ParticleEmitter",
	texture = "coin_pop",
	assetId = "rbxassetid://125061771999394",
	particleCount = 18,
	lifetime = { min = 0.35, max = 0.55 },
	duration = 0.65,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 255, 214, 90 } },
		{ t = 0.5, rgb = { 255, 182, 39 } },
		{ t = 1, rgb = { 138, 90, 18 } },
	},
	emitter = {
		shape = "Sphere",
		shapeStyle = "Surface",
		shapeInOut = "Outward",
		speed = { min = 6, max = 12 },
		spreadAngle = { x = 35, y = 35 },
		emissionDirection = "Top",
		acceleration = { x = 0, y = -8, z = 0 },
		drag = 1.5,
		size = {
			{ t = 0, v = 0.5 },
			{ t = 0.3, v = 1.1 },
			{ t = 1, v = 0 },
		},
		transparency = {
			{ t = 0, v = 0 },
			{ t = 0.55, v = 0.15 },
			{ t = 1, v = 1 },
		},
		lightEmission = 1,
		lightInfluence = 0,
		orientation = "FacingCamera",
		rotation = { min = 0, max = 360 },
		rotSpeed = { min = -120, max = 120 },
		zOffset = 1.2,
	},
}
