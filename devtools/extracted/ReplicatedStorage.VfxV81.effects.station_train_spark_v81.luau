--!strict
-- station_train_spark_v81: stage 3. A small cyan spark kick off the treadmill deck.
-- Plays when one train bar fills or a treadmill level is bought.
-- Texture: vfxkit spark_trail (Approved, group 5809182).

return {
	id = "station_train_spark_v81",
	stage = 3,
	trigger = "treadmill_train",
	kind = "ParticleEmitter",
	texture = "spark_trail",
	assetId = "rbxassetid://128148691061421",
	particleCount = 9,
	lifetime = { min = 0.15, max = 0.25 },
	duration = 0.25,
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
		speed = { min = 7, max = 13 },
		spreadAngle = { x = 55, y = 55 },
		emissionDirection = "Top",
		acceleration = { x = 0, y = 3, z = 0 },
		drag = 2.5,
		size = {
			{ t = 0, v = 0.3 },
			{ t = 0.3, v = 0.9 },
			{ t = 1, v = 0 },
		},
		transparency = {
			{ t = 0, v = 0 },
			{ t = 0.5, v = 0.15 },
			{ t = 1, v = 1 },
		},
		lightEmission = 1,
		lightInfluence = 0,
		orientation = "VelocityParallel",
		rotation = { min = 0, max = 0 },
		rotSpeed = { min = 0, max = 0 },
		zOffset = 1.2,
	},
}
