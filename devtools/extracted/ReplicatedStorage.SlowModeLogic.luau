--!strict
-- SlowModeLogic: pure numbers and helpers for SLOW MODE (a graphics-only performance toggle).
-- No Roblox APIs, so the Lune tests load this exact file.
--
-- Owner decision (0.33.0): SLOW MODE is for weak phones. It lowers graphics, thins VFX, hides
-- distant zone props and landmarks, caps animated unit rigs and stops off-screen music and
-- particle spawners. It must never change walk speed.

export type Profile = {
	enabled: boolean,
	qualityLevel: number,
	qualitySetting: string,
	globalShadows: boolean,
	prioritizeLightingQuality: boolean,
	shadowDistance: number,
	renderDistance: number,
	vfxQuality: string,
	ambientWind: boolean,
	windStreaks: boolean,
	particles: boolean,
	trails: boolean,
	screenFlash: boolean,
	hideDistance: number,
	maxAnimatedUnits: number,
	particleDistance: number,
	soundDistance: number,
	musicDistance: number,
}

local SlowModeLogic = {}

SlowModeLogic.Label = "Slow mode · Less graphics, same speed."
SlowModeLogic.DefaultEnabled = false
SlowModeLogic.MinQualityLevel = 1
SlowModeLogic.OffQualityLevel = 10

local OFF: Profile = {
	enabled = false,
	qualityLevel = SlowModeLogic.OffQualityLevel,
	qualitySetting = "Automatic",
	globalShadows = true,
	prioritizeLightingQuality = true,
	shadowDistance = 512,
	renderDistance = math.huge,
	vfxQuality = "High",
	ambientWind = true,
	windStreaks = true,
	particles = true,
	trails = true,
	screenFlash = true,
	hideDistance = math.huge,
	maxAnimatedUnits = math.huge,
	particleDistance = math.huge,
	soundDistance = math.huge,
	musicDistance = math.huge,
}

local ON: Profile = {
	enabled = true,
	qualityLevel = SlowModeLogic.MinQualityLevel,
	qualitySetting = "QualityLevel1",
	globalShadows = false,
	prioritizeLightingQuality = false,
	shadowDistance = 120,
	renderDistance = 256,
	vfxQuality = "Low",
	ambientWind = false,
	windStreaks = false,
	particles = false,
	trails = false,
	screenFlash = false,
	hideDistance = 260,
	maxAnimatedUnits = 6,
	particleDistance = 140,
	soundDistance = 160,
	musicDistance = 180,
}

SlowModeLogic.OnProfile = ON
SlowModeLogic.OffProfile = OFF

-- Saved setting: only true turns it on.
function SlowModeLogic.sanitize(value: any): boolean
	return value == true
end

-- Profile for the toggle state. Off returns the untouched good-phone profile.
function SlowModeLogic.profile(enabled: any): Profile
	if enabled == true then
		return ON
	end
	return OFF
end

-- Small decorative zone props that SLOW MODE hides at any distance (owner decision 0.43.0).
SlowModeLogic.SmallDecorKinds = {
	bin = true,
	bench = true,
	planter = true,
	detail_bin = true,
	detail_bench = true,
	detail_planter = true,
	detail_crate = true,
	detail_board = true,
	detail_lamp = true,
}

-- True when the prop kind is a small decorative zone prop and SLOW MODE is on.
function SlowModeLogic.hidesDecor(kind: any, slowEnabled: any): boolean
	if slowEnabled ~= true then
		return false
	end
	return SlowModeLogic.SmallDecorKinds[kind] == true
end

-- True when a prop entry (catalog placement or anchor attributes) is hidden in SLOW MODE.
function SlowModeLogic.shouldHideProp(entry: any, slowEnabled: any): boolean
	if type(entry) ~= "table" or slowEnabled ~= true then
		return false
	end
	if entry.slowHide == true then
		return true
	end
	return SlowModeLogic.hidesDecor(entry.kind, true)
end

-- SLOW MODE never changes walk speed. Kept as a function so movement code and tests share one rule.
function SlowModeLogic.walkSpeed(baseSpeed: any, _slowEnabled: any): number
	local base = tonumber(baseSpeed)
	if base == nil or base ~= base or base == math.huge or base == -math.huge then
		return 0
	end
	if base <= 0 then
		return 0
	end
	return base
end

local function finiteDistance(distance: any): number
	local d = tonumber(distance)
	if d == nil or d ~= d then
		return 0
	end
	if d == math.huge or d == -math.huge then
		return math.huge
	end
	return math.max(0, d)
end

-- True when a zone prop, landmark, particle spawner or sound source is beyond the profile distance.
function SlowModeLogic.beyondDistance(distance: any, profile: Profile?): boolean
	local p = profile or ON
	return finiteDistance(distance) > p.hideDistance
end

-- True when an object stays visible within the profile distance.
function SlowModeLogic.withinDistance(distance: any, limit: number?): boolean
	local maxDistance = tonumber(limit)
	if maxDistance == nil or maxDistance ~= maxDistance then
		return true
	end
	return finiteDistance(distance) <= maxDistance
end

-- True when a particle emitter or sound stays active: near enough and, when checked, on screen.
function SlowModeLogic.shouldKeepSpawner(distance: any, onScreen: boolean, profile: Profile?): boolean
	local p = profile or ON
	if onScreen ~= true then
		return false
	end
	if p.enabled then
		return finiteDistance(distance) <= p.particleDistance
	end
	return true
end

-- Off-screen sound check for positional sounds.
function SlowModeLogic.shouldKeepSound(distance: any, onScreen: boolean, profile: Profile?): boolean
	local p = profile or ON
	if onScreen ~= true then
		return false
	end
	if p.enabled then
		return finiteDistance(distance) <= p.soundDistance
	end
	return true
end

-- Cap animated unit rigs around the player: returns the nearest `maxAnimatedUnits` ids.
-- rigs = { { id = any, distance = number }, ... }
function SlowModeLogic.chooseAnimated(rigs: { { id: any, distance: number } }, profile: Profile?): { any }
	local p = profile or ON
	local copy = table.clone(rigs or {})
	table.sort(copy, function(a, b)
		return finiteDistance(a.distance) < finiteDistance(b.distance)
	end)
	local keep: { any } = {}
	local limit = p.maxAnimatedUnits
	for index, rig in ipairs(copy) do
		if index > limit then
			break
		end
		table.insert(keep, rig.id)
	end
	return keep
end

-- True when the rig id is in the kept list from chooseAnimated.
function SlowModeLogic.shouldAnimate(id: any, kept: { any }): boolean
	for _, keptId in ipairs(kept or {}) do
		if keptId == id then
			return true
		end
	end
	return false
end

-- True during slow mode when a zone music track belongs to a far lane and should stop.
function SlowModeLogic.shouldPlayZoneMusic(track: any, distance: any, profile: Profile?): boolean
	local p = profile or ON
	if type(track) ~= "string" then
		return false
	end
	if not p.enabled then
		return true
	end
	return finiteDistance(distance) <= p.musicDistance
end

return SlowModeLogic
