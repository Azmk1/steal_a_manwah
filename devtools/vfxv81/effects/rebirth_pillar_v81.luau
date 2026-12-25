--!strict
-- rebirth_pillar_v81: stage 3. A vertical cyan-white light column at the Rebirth Altar.
-- One Beam, so particle cost is 0. Opens from 5 to 9 studs wide and fades to purple.
-- Texture: vfxkit gate_flash (Approved, group 5809182).

return {
	id = "rebirth_pillar_v81",
	stage = 3,
	trigger = "rebirth",
	kind = "Beam",
	texture = "gate_flash",
	assetId = "rbxassetid://136694700660606",
	particleCount = 0,
	lifetime = { min = 1.2, max = 1.2 },
	duration = 1.2,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 240, 248, 255 } },
		{ t = 0.35, rgb = { 0, 212, 255 } },
		{ t = 1, rgb = { 168, 85, 247 } },
	},
	beam = {
		attachment0 = { x = 0, y = -9, z = 0 },
		attachment1 = { x = 0, y = 9, z = 0 },
		width0 = 5,
		width1 = 9,
		faceCamera = true,
		textureSpeed = 2.5,
		textureLength = 1,
		segments = 1,
		transparency = {
			{ t = 0, v = 0.1 },
			{ t = 0.45, v = 0.2 },
			{ t = 1, v = 0.8 },
		},
	},
}
