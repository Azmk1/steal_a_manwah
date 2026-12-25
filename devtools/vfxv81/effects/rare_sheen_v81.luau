--!strict
-- rare_sheen_v81: stage 1. One rarity-coloured light sweep across the revealed card face.
-- A Beam, so particle cost is 0. Texture: vfxkit card_shine (Approved, group 5809182).

return {
	id = "rare_sheen_v81",
	stage = 1,
	trigger = "rare_reveal",
	kind = "Beam",
	texture = "card_shine",
	assetId = "rbxassetid://120557679845539",
	particleCount = 0,
	lifetime = { min = 0.55, max = 0.55 },
	duration = 0.55,
	slowMode = false,
	color = {
		{ t = 0, rgb = { 30, 144, 255 } },
		{ t = 1, rgb = { 240, 248, 255 } },
	},
	rarityColors = {
		Rare = {
			{ t = 0, rgb = { 30, 144, 255 } },
			{ t = 1, rgb = { 240, 248, 255 } },
		},
		Epic = {
			{ t = 0, rgb = { 168, 85, 247 } },
			{ t = 1, rgb = { 240, 248, 255 } },
		},
		Legendary = {
			{ t = 0, rgb = { 255, 182, 39 } },
			{ t = 1, rgb = { 240, 248, 255 } },
		},
		Mythic = {
			{ t = 0, rgb = { 255, 70, 90 } },
			{ t = 1, rgb = { 240, 248, 255 } },
		},
	},
	beam = {
		attachment0 = { x = 0, y = -2.3, z = 0 },
		attachment1 = { x = 0, y = 2.3, z = 0 },
		width0 = 4.6,
		width1 = 4.6,
		faceCamera = true,
		textureSpeed = 2.4,
		textureLength = 1,
		segments = 1,
		transparency = {
			{ t = 0, v = 0.7 },
			{ t = 0.35, v = 0.05 },
			{ t = 1, v = 0.8 },
		},
	},
}
