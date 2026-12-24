-- UnitCardArt: pure data for the 0.49.0 tier card backs and frames, plus the SLOW MODE still atlas.
-- No Roblox APIs. HudClient converts the RGB tables to Color3; Lune tests check the exact accents.
-- Titles stay plain text; no cover art is stored or drawn.

local UnitCardArt = {}

UnitCardArt.TierOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

-- Locked tier accents from docs/UNIT_MODELS.md (also the card art accents).
UnitCardArt.TierAccents = {
	Common = { hex = "#8E98A6", r = 142, g = 152, b = 166 },
	Rare = { hex = "#4A8BE0", r = 74, g = 139, b = 224 },
	Epic = { hex = "#9B5CF0", r = 155, g = 92, b = 240 },
	Legendary = { hex = "#F2B93B", r = 242, g = 185, b = 59 },
	Mythic = { hex = "#E0362F", r = 224, g = 54, b = 47 },
}

-- One distinct code-drawn card back + frame per tier.
-- frame: outer/inner stroke style. pattern: motif code drawn behind the unit.
-- backTop/backBottom: dark navy card back tinted with the tier accent.
-- accentWash: strength of the accent tint on the card back (0..1).
-- rays: sunburst lines (Legendary). facets: corner facet wedges (Epic). crownSpikes: Mythic crown.
UnitCardArt.Designs = {
	Common = {
		tier = "Common",
		accent = "Common",
		frame = "single",
		pattern = "hairline",
		badge = "dot",
		backTop = { 18, 30, 48 },
		backBottom = { 8, 17, 31 },
		accentWash = 0.10,
		outerStroke = 1.4,
		outerTransparency = 0.22,
		innerInset = 0,
		innerTransparency = 1,
		cornerTicks = 4,
		bars = 1,
		rays = 0,
		facets = 0,
		crownSpikes = 0,
	},
	Rare = {
		tier = "Rare",
		accent = "Rare",
		frame = "double",
		pattern = "chevron",
		badge = "chevron",
		backTop = { 12, 32, 62 },
		backBottom = { 6, 16, 36 },
		accentWash = 0.17,
		outerStroke = 1.6,
		outerTransparency = 0.12,
		innerInset = 4,
		innerTransparency = 0.38,
		cornerTicks = 4,
		bars = 2,
		rays = 0,
		facets = 0,
		crownSpikes = 0,
	},
	Epic = {
		tier = "Epic",
		accent = "Epic",
		frame = "facet",
		pattern = "facet",
		badge = "diamond",
		backTop = { 34, 22, 70 },
		backBottom = { 10, 13, 38 },
		accentWash = 0.23,
		outerStroke = 1.8,
		outerTransparency = 0.06,
		innerInset = 4,
		innerTransparency = 0.30,
		cornerTicks = 2,
		bars = 1,
		rays = 0,
		facets = 4,
		crownSpikes = 0,
	},
	Legendary = {
		tier = "Legendary",
		accent = "Legendary",
		frame = "sunburst",
		pattern = "sunburst",
		badge = "sun",
		backTop = { 58, 42, 16 },
		backBottom = { 16, 15, 24 },
		accentWash = 0.27,
		outerStroke = 2.0,
		outerTransparency = 0.0,
		innerInset = 4,
		innerTransparency = 0.22,
		cornerTicks = 4,
		bars = 2,
		rays = 9,
		facets = 0,
		crownSpikes = 0,
	},
	Mythic = {
		tier = "Mythic",
		accent = "Mythic",
		frame = "crown",
		pattern = "crown",
		badge = "crown",
		backTop = { 70, 18, 24 },
		backBottom = { 20, 9, 20 },
		accentWash = 0.32,
		outerStroke = 2.2,
		outerTransparency = 0.0,
		innerInset = 5,
		innerTransparency = 0.16,
		cornerTicks = 4,
		bars = 2,
		rays = 0,
		facets = 0,
		crownSpikes = 5,
	},
}

function UnitCardArt.normalizeTier(tier)
	local wanted = string.upper(tostring(tier or ""))
	for _, name in ipairs(UnitCardArt.TierOrder) do
		if string.upper(name) == wanted then
			return name
		end
	end
	return "Common"
end

function UnitCardArt.accent(tier)
	local name = UnitCardArt.normalizeTier(tier)
	return UnitCardArt.TierAccents[name]
end

function UnitCardArt.design(tier)
	local name = UnitCardArt.normalizeTier(tier)
	return UnitCardArt.Designs[name]
end

-- Unique style id per tier; tests check these are all distinct.
function UnitCardArt.styleKey(tier)
	local name = UnitCardArt.normalizeTier(tier)
	local d = UnitCardArt.Designs[name]
	return name .. "_" .. d.frame .. "_" .. d.pattern
end

-- SLOW MODE rendered stills: 8 x 7 atlas of the 55 real unit renders, 256 px cells.
UnitCardArt.StillAtlas = {
	assetId = "rbxassetid://89052378569538",
	cols = 8,
	rows = 7,
	cell = 256,
	cards = {
		["p1-01"] = { x = 0, y = 0 },
		["p1-02"] = { x = 256, y = 0 },
		["p1-03"] = { x = 512, y = 0 },
		["p1-04"] = { x = 768, y = 0 },
		["p1-05"] = { x = 1024, y = 0 },
		["p1-06"] = { x = 1280, y = 0 },
		["p1-07"] = { x = 1536, y = 0 },
		["p1-08"] = { x = 1792, y = 0 },
		["p1-09"] = { x = 0, y = 256 },
		["p2-01"] = { x = 256, y = 256 },
		["p2-02"] = { x = 512, y = 256 },
		["p2-03"] = { x = 768, y = 256 },
		["p2-04"] = { x = 1024, y = 256 },
		["p2-05"] = { x = 1280, y = 256 },
		["p2-06"] = { x = 1536, y = 256 },
		["p2-07"] = { x = 1792, y = 256 },
		["p2-08"] = { x = 0, y = 512 },
		["p2-09"] = { x = 256, y = 512 },
		["p3-01"] = { x = 512, y = 512 },
		["p3-02"] = { x = 768, y = 512 },
		["p3-03"] = { x = 1024, y = 512 },
		["p3-04"] = { x = 1280, y = 512 },
		["p3-05"] = { x = 1536, y = 512 },
		["p3-06"] = { x = 1792, y = 512 },
		["p3-07"] = { x = 0, y = 768 },
		["p3-08"] = { x = 256, y = 768 },
		["p3-09"] = { x = 512, y = 768 },
		["p4-01"] = { x = 768, y = 768 },
		["p4-02"] = { x = 1024, y = 768 },
		["p4-03"] = { x = 1280, y = 768 },
		["p4-04"] = { x = 1536, y = 768 },
		["p4-05"] = { x = 1792, y = 768 },
		["p4-06"] = { x = 0, y = 1024 },
		["p4-07"] = { x = 256, y = 1024 },
		["p4-08"] = { x = 512, y = 1024 },
		["p4-09"] = { x = 768, y = 1024 },
		["p5-01"] = { x = 1024, y = 1024 },
		["p5-02"] = { x = 1280, y = 1024 },
		["p5-03"] = { x = 1536, y = 1024 },
		["p5-04"] = { x = 1792, y = 1024 },
		["p5-05"] = { x = 0, y = 1280 },
		["p5-06"] = { x = 256, y = 1280 },
		["p5-07"] = { x = 512, y = 1280 },
		["p5-08"] = { x = 768, y = 1280 },
		["p5-09"] = { x = 1024, y = 1280 },
		["p6-01"] = { x = 1280, y = 1280 },
		["p6-02"] = { x = 1536, y = 1280 },
		["p6-03"] = { x = 1792, y = 1280 },
		["p6-04"] = { x = 0, y = 1536 },
		["p6-05"] = { x = 256, y = 1536 },
		["p6-06"] = { x = 512, y = 1536 },
		["p6-07"] = { x = 768, y = 1536 },
		["p6-08"] = { x = 1024, y = 1536 },
		["p6-09"] = { x = 1280, y = 1536 },
		["p6-10"] = { x = 1536, y = 1536 },
	},
}

-- Atlas crop for a card id, or nil when the card has no still.
function UnitCardArt.stillCell(cardId)
	local cell = UnitCardArt.StillAtlas.cards[tostring(cardId or "")]
	if not cell then
		return nil
	end
	return { x = cell.x, y = cell.y, w = UnitCardArt.StillAtlas.cell, h = UnitCardArt.StillAtlas.cell }
end

function UnitCardArt.stillAssetId()
	return UnitCardArt.StillAtlas.assetId
end

return UnitCardArt
