--!strict
-- check_atmos.luau: pure logic check for the 0.78.0 lighting and atmosphere catalog.
-- Loads ReplicatedStorage.AtmosCatalog.luau (no Roblox APIs) and checks every readability
-- floor, the profile count and the 28 accent glow light definitions.
-- Run from devtools/: lune run atmosv78/check_atmos.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local source = fs.readFile("atmosv78/ReplicatedStorage.AtmosCatalog.luau")
local chunk = loadstring(source, "@AtmosCatalog")
if not chunk then
	error("AtmosCatalog did not compile")
end
local catalog = chunk()
local floors = catalog.Floors

local passed, failed = 0, 0
local function check(ok: boolean, label: string)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. label)
	end
end

local function hexChannels(hex: string): (number, number, number)
	local h = string.gsub(hex, "#", "")
	return tonumber(string.sub(h, 1, 2), 16) or 0, tonumber(string.sub(h, 3, 4), 16) or 0, tonumber(string.sub(h, 5, 6), 16) or 0
end

check(catalog.Version == "0.78.0", "catalog version 0.78.0")
check(catalog.SafeZoneZ == 380, "SafeZoneZ 380 matches GameConfig")
check(catalog.ZoneTopZ == 376, "ZoneTopZ 376 matches GameConfig.ZoneTopZ")
check(catalog.ZoneLength == 200, "ZoneLength 200 matches GameConfig.ZoneLengthZ")
check(#catalog.ZoneOrder == 6, "six zones in ZoneOrder")

local ids = { "safe", "p1", "p2", "p3", "p4", "p5", "p6" }
local accents = { safe = "#00D4FF", p1 = "#FF8A2B", p2 = "#00D4FF", p3 = "#C8F53A", p4 = "#5B33D6", p5 = "#14C7B0", p6 = "#F0384B" }

for _, id in ipairs(ids) do
	local p = catalog.Profiles[id]
	check(p ~= nil, id .. " profile exists")
	if p then
		check(p.accent == accents[id], id .. " accent " .. accents[id])
		check(p.brightness >= floors.brightnessMin, id .. " brightness >= " .. floors.brightnessMin)
		local ar, ag, ab = hexChannels(p.ambient)
		check(ar >= floors.ambientChannelMin and ag >= floors.ambientChannelMin and ab >= floors.ambientChannelMin, id .. " ambient channels >= " .. floors.ambientChannelMin)
		local orr, og, ob = hexChannels(p.outdoorAmbient)
		check(orr >= floors.outdoorAmbientChannelMin and og >= floors.outdoorAmbientChannelMin and ob >= floors.outdoorAmbientChannelMin, id .. " outdoorAmbient channels >= " .. floors.outdoorAmbientChannelMin)
		check(p.exposure >= floors.exposureMin and p.exposure <= floors.exposureMax, id .. " exposure in range")
		check(p.fogStart >= floors.fogStartMin, id .. " fogStart >= " .. floors.fogStartMin)
		check(p.fogEnd >= floors.fogEndMin and p.fogEnd <= floors.fogEndMax, id .. " fogEnd in range")
		check(p.fogEnd > p.fogStart + 300, id .. " fog band wider than 300 studs")
		check(p.atmosphere.density <= floors.atmosphereDensityMax, id .. " atmosphere density <= " .. floors.atmosphereDensityMax)
		check(p.atmosphere.haze >= floors.hazeMin and p.atmosphere.haze <= floors.hazeMax, id .. " haze in Roblox range 1.0..1.4")
		check(p.atmosphere.glare >= 0 and p.atmosphere.glare <= 1, id .. " glare 0..1")
		check(p.atmosphere.offset >= 0 and p.atmosphere.offset <= 1, id .. " offset 0..1")
		check(p.grade.brightness >= floors.gradeBrightnessMin, id .. " grade brightness >= " .. floors.gradeBrightnessMin)
		check(p.grade.contrast <= floors.gradeContrastMax, id .. " grade contrast <= " .. floors.gradeContrastMax)
		check(p.bloom.enabled == true, id .. " bloom on")
		check(p.bloom.intensity >= floors.bloomIntensityMin and p.bloom.intensity <= floors.bloomIntensityMax, id .. " bloom intensity in range")
		check(p.bloom.threshold >= floors.bloomThresholdMin, id .. " bloom threshold >= " .. floors.bloomThresholdMin)
		check(p.clockTime >= 17.0 and p.clockTime <= 19.5, id .. " clock time 17:00..19:30 dusk window")
		-- Guardian at the far end of the lane (198 studs) is never fogged out.
		local laneEnd = 198
		local fogFraction = math.max(0, math.min(1, (laneEnd - p.fogStart) / (p.fogEnd - p.fogStart)))
		check(fogFraction <= 0.15, id .. " fog at lane end <= 15% (got " .. string.format("%.1f%%", fogFraction * 100) .. ")")
	end
end

local slow = catalog.Slow
check(slow.bloom.enabled == false, "SLOW MODE bloom off")
check(slow.sunRays.enabled == false, "SLOW MODE sun rays off")
check(slow.atmosphere.density <= 0.13, "SLOW MODE atmosphere density <= 0.13")
check(slow.brightness >= floors.brightnessMin, "SLOW MODE brightness floor kept")
check(slow.fogStart >= 200 and slow.fogEnd >= 700, "SLOW MODE fog readable")
check(slow.grade.brightness >= floors.gradeBrightnessMin, "SLOW MODE grade brightness floor kept")
local sr, sg, sb = hexChannels(slow.outdoorAmbient)
check(sr >= floors.outdoorAmbientChannelMin and sg >= floors.outdoorAmbientChannelMin and sb >= floors.outdoorAmbientChannelMin, "SLOW MODE outdoorAmbient floor kept")

-- Lights: 4 per area (safe + six zones), all within lane bounds, range <= 60, no shadows.
local lights = catalog.Lights
check(#lights == 28, "28 accent glow lights (4 safe + 4 x 6 zones)")
local perZone: { [string]: number } = {}
local seenNames: { [string]: boolean } = {}
local laneCenters: { [string]: number } = { p1 = 277, p2 = 77, p3 = -123, p4 = -323, p5 = -523, p6 = -723 }
for _, light in ipairs(lights) do
	check(not seenNames[light.name], "unique light name " .. tostring(light.name))
	seenNames[light.name] = true
	perZone[light.zone] = (perZone[light.zone] or 0) + 1
	check(light.shadows == false, light.name .. " no shadows")
	check(light.range <= floors.lightRangeMax and light.range >= 20, light.name .. " range 20.." .. floors.lightRangeMax)
	check(light.brightness >= 1.0 and light.brightness <= 2.2, light.name .. " brightness 1.0..2.2")
	local _, _, _ = hexChannels(light.color)
	if light.zone == "safe" then
		check(light.x >= -236.5 and light.x <= -130.5, light.name .. " inside spawn plaza x")
		check(light.z >= 384 and light.z <= 472, light.name .. " inside safe yard z")
	else
		local center = laneCenters[light.zone]
		check(center ~= nil, light.name .. " known zone")
		if center then
			check(light.z >= center - 99 and light.z <= center + 99, light.name .. " inside lane z")
		end
		check(light.x >= -200.5 and light.x <= -166.5, light.name .. " inside road x")
	end
end
for _, id in ipairs(ids) do
	check((perZone[id] or 0) == 4, id .. " has 4 accent glow lights")
end
-- Edge lights sit on the road edges, ground lights sit low over the road.
local groundCount, edgeCount = 0, 0
for _, light in ipairs(lights) do
	if light.role == "ground" then
		groundCount += 1
		check(light.y <= 20.0, light.name .. " ground light low")
	elseif light.role == "edge" then
		edgeCount += 1
		check(light.x <= -200.0 or light.x >= -167.0, light.name .. " edge light on the road edge")
		check(light.y >= 20.0 and light.y <= 22.0, light.name .. " edge light height")
	else
		check(false, light.name .. " unknown role")
	end
end
check(groundCount == 16, "16 ground lights (4 safe + 2 x 6 zones)")
check(edgeCount == 12, "12 edge lights (2 x 6 zones)")

print(string.format("ATMOS V78 CHECK: %d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
