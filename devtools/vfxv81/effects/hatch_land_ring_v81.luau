--!strict
-- hatch_land_ring_v81: stage 1. Flat cyan ground ring under the unit as the hatch pack pops.
-- A Beam, so particle cost is 0. Texture: vfxkit ripple_ring (Approved, group 5809182).

return {
	id = "hatch_land_ring_v81",
	stage = 1,
	trigger = "hatch_complete",
	kind = "Beam",
	texture = "ripple_ring",
	assetId = "rbxassetid://120891337225639",
	particleCount = 0,
	lifetime = { min = 0.7, max = 0.7 },
	duration = 0.7,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 0, 212, 255 } },
		{ t = 1, rgb = { 30, 144, 255 } },
	},
	beam = {
		attachment0 = { x = -5, y = 0, z = 0 },
		attachment1 = { x = 5, y = 0, z = 0 },
		width0 = 11,
		width1 = 11,
		faceCamera = false,
		textureSpeed = 1.2,
		textureLength = 1,
		segments = 1,
		transparency = {
			{ t = 0, v = 0.15 },
			{ t = 0.5, v = 0.25 },
			{ t = 1, v = 0.65 },
		},
	},
}
