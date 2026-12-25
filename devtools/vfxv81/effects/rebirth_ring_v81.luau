--!strict
-- rebirth_ring_v81: stage 3. A wide purple ring races out across the altar pad.
-- Same family as hatch_land_ring_v81, but gold-tier rebirth colours (purple to cyan).
-- One Beam, so particle cost is 0. Texture: vfxkit ripple_ring (Approved, group 5809182).

return {
	id = "rebirth_ring_v81",
	stage = 3,
	trigger = "rebirth",
	kind = "Beam",
	texture = "ripple_ring",
	assetId = "rbxassetid://120891337225639",
	particleCount = 0,
	lifetime = { min = 1.0, max = 1.0 },
	duration = 1.0,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 168, 85, 247 } },
		{ t = 0.5, rgb = { 0, 212, 255 } },
		{ t = 1, rgb = { 5, 20, 40 } },
	},
	beam = {
		attachment0 = { x = -9, y = 0, z = 0 },
		attachment1 = { x = 9, y = 0, z = 0 },
		width0 = 18,
		width1 = 18,
		faceCamera = false,
		textureSpeed = 1.4,
		textureLength = 1,
		segments = 1,
		transparency = {
			{ t = 0, v = 0.1 },
			{ t = 0.5, v = 0.25 },
			{ t = 1, v = 0.75 },
		},
	},
}
