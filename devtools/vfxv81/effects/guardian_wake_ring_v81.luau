--!strict
-- guardian_wake_ring_v81: stage 2. Flat red ground ring under the guardian as it wakes.
-- A Beam, so particle cost is 0. Texture: vfxkit ripple_ring (Approved, group 5809182).

return {
	id = "guardian_wake_ring_v81",
	stage = 2,
	trigger = "guardian_wake",
	kind = "Beam",
	texture = "ripple_ring",
	assetId = "rbxassetid://120891337225639",
	particleCount = 0,
	lifetime = { min = 0.8, max = 0.8 },
	duration = 0.8,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 255, 70, 90 } },
		{ t = 1, rgb = { 5, 20, 40 } },
	},
	beam = {
		attachment0 = { x = -7, y = 0, z = 0 },
		attachment1 = { x = 7, y = 0, z = 0 },
		width0 = 15,
		width1 = 15,
		faceCamera = false,
		textureSpeed = 1,
		textureLength = 1,
		segments = 1,
		transparency = {
			{ t = 0, v = 0.1 },
			{ t = 0.5, v = 0.2 },
			{ t = 1, v = 0.7 },
		},
	},
}
