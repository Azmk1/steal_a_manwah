--!strict
-- TrailsLogic: pure definitions, buy/equip rules, save sanitize and visibility rules for 0.52.0.
-- No Roblox APIs, so the Lune tests load it directly.
-- Owner brief 0.52.0: five trails, one per existing tier colour (Common #8E98A6, Rare #4A8BE0,
-- Epic #9B5CF0, Legendary #F2B93B, Mythic #E0362F); coin prices 2,500 / 30,000 / 100,000 / 220,000 /
-- 380,000 (0.70.0); one equipped at a time, default none; trails show only while sprinting, sliding, dodging
-- or wall running; SLOW MODE hides the trail completely and never changes movement speed.

export type TrailDef = {
	id: string,
	name: string,
	tier: string,
	colorHex: string,
	coreHex: string,
	fadeHex: string,
	price: number,
	blurb: string,
	texture: string,
	textureLength: number,
	width: number,
	lifetime: number,
	alphaStart: number,
	alphaMid: number,
	particleTexture: string,
	particleRate: number,
	particleSize: number,
	particleSpeedMin: number,
	particleSpeedMax: number,
	particleSpread: number,
	particleLifeMin: number,
	particleLifeMax: number,
	previewThickness: number,
}

export type TrailState = {
	owned: { string },
	equipped: string,
}

export type ActionResult = {
	ok: boolean,
	reason: string?,
	trails: TrailState,
	cost: number?,
	balance: number?,
}

local TrailsLogic = {}

TrailsLogic.NoneId = "none"

-- Locked tier colours already used for cards and units.
TrailsLogic.TierColors = {
	Common = "#8E98A6",
	Rare = "#4A8BE0",
	Epic = "#9B5CF0",
	Legendary = "#F2B93B",
	Mythic = "#E0362F",
}

-- Existing fx/ and VfxCatalog texture ids. No new uploads.
local TEXTURE = {
	DustPuff = "rbxassetid://118671952460796",
	WindStreak = "rbxassetid://110680587061278",
	WindSwirl = "rbxassetid://130025732818589",
	ParticleRound = "rbxassetid://96035189912423",
	SpeedLine = "rbxassetid://92137364285086",
	Glow = "rbxassetid://74585671190847",
	SparkTrail = "rbxassetid://128148691061421",
}

-- Order is tier order: Common, Rare, Epic, Legendary, Mythic.
-- 0.70.0 pacing pass: prices 2,500 / 30,000 / 100,000 / 220,000 / 380,000 (docs/PACING_V70.md).
local TRAILS: { TrailDef } = {
	{
		id = "dust",
		name = "Dust Runner",
		tier = "Common",
		colorHex = "#8E98A6",
		coreHex = "#E8EEF4",
		fadeHex = "#66707E",
		price = 2500,
		blurb = "Short soft smoke ribbon",
		texture = TEXTURE.DustPuff,
		textureLength = 1.0,
		width = 1.05,
		lifetime = 0.26,
		alphaStart = 0.32,
		alphaMid = 0.58,
		particleTexture = TEXTURE.ParticleRound,
		particleRate = 8,
		particleSize = 0.55,
		particleSpeedMin = 0.8,
		particleSpeedMax = 1.8,
		particleSpread = 28,
		particleLifeMin = 0.18,
		particleLifeMax = 0.3,
		previewThickness = 6,
	},
	{
		id = "tide",
		name = "Tide Dash",
		tier = "Rare",
		colorHex = "#4A8BE0",
		coreHex = "#DCEBFF",
		fadeHex = "#2C63B8",
		price = 30000,
		blurb = "Clean blue streak line",
		texture = TEXTURE.WindStreak,
		textureLength = 1.6,
		width = 1.3,
		lifetime = 0.4,
		alphaStart = 0.22,
		alphaMid = 0.46,
		particleTexture = TEXTURE.WindStreak,
		particleRate = 12,
		particleSize = 0.6,
		particleSpeedMin = 1.4,
		particleSpeedMax = 2.8,
		particleSpread = 10,
		particleLifeMin = 0.2,
		particleLifeMax = 0.36,
		previewThickness = 8,
	},
	{
		id = "pulse",
		name = "Violet Pulse",
		tier = "Epic",
		colorHex = "#9B5CF0",
		coreHex = "#F0E2FF",
		fadeHex = "#6D39C4",
		price = 100000,
		blurb = "Thin long speed stripes",
		texture = TEXTURE.SpeedLine,
		textureLength = 2.2,
		width = 1.2,
		lifetime = 0.5,
		alphaStart = 0.2,
		alphaMid = 0.42,
		particleTexture = TEXTURE.SpeedLine,
		particleRate = 14,
		particleSize = 0.5,
		particleSpeedMin = 2.0,
		particleSpeedMax = 3.6,
		particleSpread = 6,
		particleLifeMin = 0.22,
		particleLifeMax = 0.4,
		previewThickness = 7,
	},
	{
		id = "solar",
		name = "Solar Streak",
		tier = "Legendary",
		colorHex = "#F2B93B",
		coreHex = "#FFF6CE",
		fadeHex = "#C47A12",
		price = 220000,
		blurb = "Wide glowing gold band",
		texture = TEXTURE.Glow,
		textureLength = 1.8,
		width = 1.75,
		lifetime = 0.62,
		alphaStart = 0.14,
		alphaMid = 0.36,
		particleTexture = TEXTURE.Glow,
		particleRate = 16,
		particleSize = 0.85,
		particleSpeedMin = 2.2,
		particleSpeedMax = 4.2,
		particleSpread = 18,
		particleLifeMin = 0.28,
		particleLifeMax = 0.48,
		previewThickness = 10,
	},
	{
		id = "crimson",
		name = "Crimson Break",
		tier = "Mythic",
		colorHex = "#E0362F",
		coreHex = "#FFD6CC",
		fadeHex = "#8C1B18",
		price = 380000,
		blurb = "Widest swirl with hot sparks",
		texture = TEXTURE.WindSwirl,
		textureLength = 2.6,
		width = 1.95,
		lifetime = 0.72,
		alphaStart = 0.08,
		alphaMid = 0.3,
		particleTexture = TEXTURE.SparkTrail,
		particleRate = 20,
		particleSize = 0.95,
		particleSpeedMin = 2.8,
		particleSpeedMax = 5.2,
		particleSpread = 22,
		particleLifeMin = 0.3,
		particleLifeMax = 0.55,
		previewThickness = 12,
	},
}

local BY_ID: { [string]: TrailDef } = {}
for _, def in ipairs(TRAILS) do
	BY_ID[def.id] = def
end

TrailsLogic.Trails = TRAILS
TrailsLogic.Count = #TRAILS
TrailsLogic.ByName = BY_ID
TrailsLogic.TextureIds = TEXTURE

local function finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function clamp01(value: any): number
	if not finiteNumber(value) then
		return 0
	end
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end
	return value
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Full number with commas for toast and button text: 380000 -> "380,000".
function TrailsLogic.commaNumber(value: any): string
	local n = if finiteNumber(value) then math.floor(value) else 0
	if n < 0 then
		return "-" .. TrailsLogic.commaNumber(-n)
	end
	local res = tostring(n)
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

-- Fresh empty state. Old saves without trails load as this: nothing owned, nothing equipped.
function TrailsLogic.defaultState(): TrailState
	return { owned = {}, equipped = "" }
end

function TrailsLogic.getTrail(id: any): TrailDef?
	if type(id) ~= "string" then
		return nil
	end
	return BY_ID[id]
end

function TrailsLogic.isTrailId(value: any): boolean
	return type(value) == "string" and BY_ID[value] ~= nil
end

-- "none" or "" clears the equipped trail. Every other value must be a real trail id.
function TrailsLogic.isEquipTarget(value: any): boolean
	return value == TrailsLogic.NoneId or value == "" or TrailsLogic.isTrailId(value)
end

-- Hex colour string "#RRGGBB" to 0..255 channels. Bad input gives white.
function TrailsLogic.rgb(hex: any): { r: number, g: number, b: number }
	if type(hex) ~= "string" then
		return { r = 255, g = 255, b = 255 }
	end
	local body = if string.sub(hex, 1, 1) == "#" then string.sub(hex, 2) else hex
	if #body ~= 6 or string.find(body, "[^0-9a-fA-F]") ~= nil then
		return { r = 255, g = 255, b = 255 }
	end
	local r = tonumber(string.sub(body, 1, 2), 16) or 255
	local g = tonumber(string.sub(body, 3, 4), 16) or 255
	local b = tonumber(string.sub(body, 5, 6), 16) or 255
	return { r = r, g = g, b = b }
end

-- Any saved value to a clean state: real ids only, no duplicates, tier order kept, equipped must be owned.
function TrailsLogic.sanitizeState(raw: any): TrailState
	local out = TrailsLogic.defaultState()
	if type(raw) ~= "table" then
		return out
	end
	local ownedSet: { [string]: boolean } = {}
	if type(raw.owned) == "table" then
		for _, id in ipairs(raw.owned) do
			if type(id) == "string" and BY_ID[id] ~= nil then
				ownedSet[id] = true
			end
		end
	end
	for _, def in ipairs(TRAILS) do
		if ownedSet[def.id] then
			table.insert(out.owned, def.id)
		end
	end
	local equipped = raw.equipped
	if type(equipped) == "string" and ownedSet[equipped] then
		out.equipped = equipped
	end
	return out
end

function TrailsLogic.isOwned(trails: any, id: any): boolean
	if type(id) ~= "string" then
		return false
	end
	local clean = TrailsLogic.sanitizeState(trails)
	return table.find(clean.owned, id) ~= nil
end

function TrailsLogic.isEquipped(trails: any, id: any): boolean
	if type(id) ~= "string" or id == "" then
		return false
	end
	local clean = TrailsLogic.sanitizeState(trails)
	return clean.equipped == id
end

-- What one TRAILS row shows: owned flag, equipped flag, and whether the player can afford it now.
function TrailsLogic.rowView(
	trails: any,
	id: any,
	coins: any
): { owned: boolean, equipped: boolean, affordable: boolean, price: number }
	local def = TrailsLogic.getTrail(id)
	local clean = TrailsLogic.sanitizeState(trails)
	if not def then
		return { owned = false, equipped = false, affordable = false, price = 0 }
	end
	local owned = table.find(clean.owned, def.id) ~= nil
	return {
		owned = owned,
		equipped = clean.equipped == def.id,
		affordable = finiteNumber(coins) and coins >= def.price,
		price = def.price,
	}
end

-- Buy one trail with coins. The server calls this with live data; it never mutates its inputs.
-- A trail can be bought once only, so a fast double tap is rejected without charging again.
function TrailsLogic.buy(trails: any, id: any, coins: any): ActionResult
	local clean = TrailsLogic.sanitizeState(trails)
	local balance = if finiteNumber(coins) then coins else 0
	local def = TrailsLogic.getTrail(id)
	if not def then
		return { ok = false, reason = "Unknown trail.", trails = clean, balance = balance }
	end
	if table.find(clean.owned, def.id) ~= nil then
		return { ok = false, reason = "You already own " .. def.name .. ".", trails = clean, balance = balance }
	end
	if balance < def.price then
		return {
			ok = false,
			reason = "Needs $" .. TrailsLogic.commaNumber(def.price) .. " coins.",
			trails = clean,
			balance = balance,
		}
	end
	local owned = table.clone(clean.owned)
	table.insert(owned, def.id)
	table.sort(owned, function(a, b)
		local ia = table.find(TRAILS, BY_ID[a])
		local ib = table.find(TRAILS, BY_ID[b])
		return (ia or 0) < (ib or 0)
	end)
	local nextTrails: TrailState = { owned = owned, equipped = clean.equipped }
	return { ok = true, trails = nextTrails, cost = def.price, balance = balance - def.price }
end

-- Equip one owned trail (or "none" / "" to clear). One trail is equipped at a time.
function TrailsLogic.equip(trails: any, id: any): ActionResult
	local clean = TrailsLogic.sanitizeState(trails)
	if id == TrailsLogic.NoneId or id == "" then
		return { ok = true, trails = { owned = table.clone(clean.owned), equipped = "" } }
	end
	local def = TrailsLogic.getTrail(id)
	if not def then
		return { ok = false, reason = "Unknown trail.", trails = clean }
	end
	if table.find(clean.owned, def.id) == nil then
		return { ok = false, reason = "Buy this trail first.", trails = clean }
	end
	return {
		ok = true,
		trails = { owned = table.clone(clean.owned), equipped = def.id },
	}
end

-- Movement states that make an equipped trail show: sprint, slide, dodge dash, wall run.
function TrailsLogic.movementActive(flags: any): boolean
	if type(flags) ~= "table" then
		return false
	end
	return flags.sprinting == true or flags.sliding == true or flags.wallRunning == true or flags.dashing == true
end

-- The trail shows only while a movement state above is active, a real trail is equipped, and SLOW MODE is off.
function TrailsLogic.trailVisible(equippedId: any, movementOn: any, slowMode: any): boolean
	if slowMode == true or movementOn ~= true then
		return false
	end
	return TrailsLogic.isTrailId(equippedId)
end

-- Ribbon transparency keys for a Trail.Transparency NumberSequence (3 points).
function TrailsLogic.trailTransparency(def: TrailDef, intensity: any): { { time: number, value: number } }
	local i = clamp01(intensity)
	return {
		{ time = 0, value = lerp(def.alphaStart + 0.22, def.alphaStart, i) },
		{ time = 0.45, value = lerp(def.alphaMid + 0.16, def.alphaMid, i) },
		{ time = 1, value = 1 },
	}
end

-- Ribbon width in studs by movement intensity (45% of max at rest of the curve, 100% at full).
function TrailsLogic.trailWidth(def: TrailDef, intensity: any): number
	return lerp(def.width * 0.45, def.width, clamp01(intensity))
end

-- Ribbon colour keys: core at the root, tier colour mid, darker tier fade at the tail.
function TrailsLogic.colorKeys(def: TrailDef): { { time: number, hex: string } }
	return {
		{ time = 0, hex = def.coreHex },
		{ time = 0.45, hex = def.colorHex },
		{ time = 1, hex = def.fadeHex },
	}
end

return TrailsLogic
