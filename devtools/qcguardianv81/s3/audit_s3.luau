--!strict
-- audit_s3.luau: read-only audit for Guardian QC pass V81, stage 3 (nests, spawn A, summary board).
-- Reads Place1.rbxl (deserialized in memory, never written), the extracted GameConfig/GameServer,
-- the guardian map and the audio id files. Writes only devtools/qcguardianv81/s3/audit_s3.json.
-- Run from the repo root or devtools/:
--   lune run devtools/qcguardianv81/s3/audit_s3.luau
--   lune run devtools/qcguardianv81/s3/audit_s3.luau --place /tmp/Place.rbxl --out /tmp/audit_s3.json

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local PlaceV81 = require("../../perfv81/PlaceV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function pick(rels: { string }): string
	for _, rel in ipairs(rels) do
		if fs.isFile(rel) then
			return rel
		end
	end
	return rels[1]
end

local placePath = flag("--place") or pick({ "Place1.rbxl", "../Place1.rbxl" })
local outPath = flag("--out") or pick({
	"devtools/qcguardianv81/s3/audit_s3.json",
	"qcguardianv81/s3/audit_s3.json",
	"../devtools/qcguardianv81/s3/audit_s3.json",
})
local extracted = pick({ "devtools/extracted", "extracted" })
local RUNTIME_PARTS = 893 -- same fixed catalog/runtime count as devtools/perfv67/measure_v67.luau

local game = roblox.deserializePlace(fs.readFile(placePath))
local rep = game:GetService("ReplicatedStorage")
local server = game:GetService("ServerScriptService")
local ws = game:GetService("Workspace")
local Map = ws:FindFirstChild("MapAdditions") :: any

local function sourceOf(path: string): string
	local inst = PlaceV81.resolveDot(game, path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		error("missing script " .. path)
	end
	return (inst :: any).Source
end

-- Deterministic djb2 hash (32-bit) so the check can prove the scripts were not touched.
local function hashText(text: string): string
	local h: number = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 4294967296
	end
	return string.format("%08x", h)
end

local gameConfig = sourceOf("ReplicatedStorage.GameConfig")
local gameServer = sourceOf("ServerScriptService.GameServer")

local function numIn(src: string, pattern: string): number?
	return tonumber(string.match(src, pattern) or "") or nil
end

local lockedNumbers = {
	GuardianWakeSeconds = numIn(gameConfig, "GameConfig%.GuardianWakeSeconds%s*=%s*([%d%.]+)"),
	GuardianSpeed = numIn(gameConfig, "GameConfig%.GuardianSpeed%s*=%s*([%d%.]+)"),
	GuardianCatchRadius = numIn(gameConfig, "GameConfig%.GuardianCatchRadius%s*=%s*([%d%.]+)"),
	GuardianChaseSeconds = numIn(gameConfig, "GameConfig%.GuardianChaseSeconds%s*=%s*([%d%.]+)"),
	GuardianGiveUpDistance = numIn(gameConfig, "GameConfig%.GuardianGiveUpDistance%s*=%s*([%d%.]+)"),
	GuardianSafeSpawnRoom = numIn(gameConfig, "GameConfig%.GuardianSafeSpawnRoom%s*=%s*([%d%.]+)"),
	GuardianNestSideOffset = numIn(gameConfig, "GameConfig%.GuardianNestSideOffset%s*=%s*([%d%.]+)"),
	GuardianNestBackOffset = numIn(gameConfig, "GameConfig%.GuardianNestBackOffset%s*=%s*([%d%.]+)"),
	OverdriveSpeedBonus = numIn(gameConfig, "GameConfig%.OverdriveSpeedBonus%s*=%s*([%d%.]+)"),
	GetawaySeconds = numIn(gameConfig, "GameConfig%.GetawaySeconds%s*=%s*([%d%.]+)"),
}

-- ===== zones from the existing pass data + place geometry =====
local zones = {
	{ zone = 1, pack = "p1", gid = "g1", name = "Newsstand Golem", manhwa = "The Sound of Your Heart", zoneName = "Newsstand Alley", accent = "#FF8A2B", accentName = "tangerine orange", edge = "#FFD24A", shape = "broadsheet", tell = "Tell: orange paper wings." },
	{ zone = 2, pack = "p2", gid = "g2", name = "Hallway Tyrant", manhwa = "Lookism", zoneName = "Bookstore Row", accent = "#00D4FF", accentName = "cyan", edge = "#1E90FF", shape = "locker", tell = "Tell: steel locker slab." },
	{ zone = 3, pack = "p3", gid = "g3", name = "Courier Cyclone", manhwa = "Wind Breaker", zoneName = "Print House", accent = "#C8F53A", accentName = "lime", edge = "#FF6A3D", shape = "wheel", tell = "Tell: lime wheel ring." },
	{ zone = 4, pack = "p4", gid = "g4", name = "Midnight Regent", manhwa = "Noblesse", zoneName = "Webtoon Studio", accent = "#5B33D6", accentName = "indigo violet", edge = "#8B66FF", shape = "crescent", tell = "Tell: violet halo." },
	{ zone = 5, pack = "p5", gid = "g5", name = "Tower Warden", manhwa = "Tower of God", zoneName = "Archive Tower", accent = "#14C7B0", accentName = "jade teal", edge = "#FFC94A", shape = "spire", tell = "Tell: teal tower beacon." },
	{ zone = 6, pack = "p6", gid = "g6", name = "Shadow Gatekeeper", manhwa = "Solo Leveling", zoneName = "Finale Spire", accent = "#F0384B", accentName = "crimson red", edge = "#C8ECFF", shape = "wings", tell = "Tell: jagged red wings." },
}

-- Dusk palette per zone (copied from AtmosCatalog / QcGuardV81 data).
local dusk = {
	[1] = { mood = "Golden Hour Market", ambient = "#55617E", fog = "#1E1A33", sky = "#FFB66B", accent2 = "#FFD24A" },
	[2] = { mood = "Blue Hour Study Hall", ambient = "#566E96", fog = "#0A2142", sky = "#7FD4FF", accent2 = "#F2F7FF" },
	[3] = { mood = "Ink Press Dusk", ambient = "#58627C", fog = "#131F38", sky = "#C6DC9A", accent2 = "#FF6A3D" },
	[4] = { mood = "Violet Gallery Night", ambient = "#4F5680", fog = "#140F33", sky = "#9C86FF", accent2 = "#E8C15A" },
	[5] = { mood = "Tower Dusk", ambient = "#4E6A84", fog = "#0A2733", sky = "#7FE0D6", accent2 = "#FFC94A" },
	[6] = { mood = "Crimson Rift Night", ambient = "#524E74", fog = "#1B0F24", sky = "#FF7A8A", accent2 = "#8B4DFF" },
}

local safeRoomZone = Map:FindFirstChild("SectionsV78") and Map.SectionsV78:FindFirstChild("SafeZone")
local zonesFolder = Map:FindFirstChild("Zones") :: any
local spawnPart = Map:FindFirstChild("SpawnLocation")

local function zoneOut(z: any): any
	local gateZ = 366 - 200 * (z.zone - 1)
	local zMin = 376 - z.zone * 200
	local deco = zonesFolder and zonesFolder:FindFirstChild("ZoneDeco_p" .. tostring(z.zone))
	local oldNest: { any } = {}
	if deco then
		for _, d in ipairs(deco:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "GuardianNestDisc" or string.match(d.Name, "^GuardianNestRing_%d+$") or string.match(d.Name, "^PerfV81_GuardianNestSpike_%d+$")) then
				table.insert(oldNest, PlaceV81.describePart(game, d))
			end
		end
	end
	table.sort(oldNest, function(a, b)
		return a.name < b.name
	end)
	local walls: { any } = {}
	if deco then
		for _, d in ipairs(deco:GetDescendants()) do
			if d:IsA("BasePart") and string.match(d.Name, "^RunWall_%d+$") then
				local p = d.CFrame.Position
				table.insert(walls, { name = d.Name, x = p.X, z = p.Z, sx = d.Size.X, sz = d.Size.Z, sy = d.Size.Y })
			end
		end
	end
	local pedestal = { x = -183.5, y = 16.2, z = gateZ - 12 }
	local nest = { x = -161.5, y = 16.2, z = gateZ - 8 }
	local homeComputed = {
		x = pedestal.x + (lockedNumbers.GuardianNestSideOffset or 22),
		y = 16.2,
		z = pedestal.z + (lockedNumbers.GuardianNestBackOffset or 4),
	}
	return {
		zone = z.zone,
		pack = z.pack,
		gid = z.gid,
		name = z.name,
		manhwa = z.manhwa,
		zoneName = z.zoneName,
		accent = z.accent,
		accentName = z.accentName,
		edge = z.edge,
		shape = z.shape,
		tell = z.tell,
		dusk = dusk[z.zone],
		gateZ = gateZ,
		zMin = zMin,
		nest = nest,
		pedestal = pedestal,
		buried = { x = -175.5, y = 16.2, z = gateZ - 21 },
		guardianHomeComputed = homeComputed,
		homeMatchesNest = math.abs(homeComputed.x - nest.x) < 1e-6 and math.abs(homeComputed.z - nest.z) < 1e-6,
		nestToPedestal = math.sqrt((nest.x - pedestal.x) ^ 2 + (nest.z - pedestal.z) ^ 2),
		nestToExit = (gateZ + 0.8) - nest.z,
		oldNestParts = oldNest,
		oldNestPartCount = #oldNest,
		runWalls = walls,
		decoPath = deco and PlaceV81.fullName(game, deco) or nil,
	}
end

local zoneList: { any } = {}
for _, z in ipairs(zones) do
	table.insert(zoneList, zoneOut(z))
end

-- ===== safe room audit =====
local safeParts: { any } = {}
if Map then
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") then
			local p = d.CFrame.Position
			if p.X > -245 and p.X < -125 and p.Z > 375 and p.Z < 445 then
				table.insert(safeParts, {
					name = d.Name,
					path = PlaceV81.fullName(game, d),
					x = p.X,
					y = p.Y,
					z = p.Z,
					sx = d.Size.X,
					sy = d.Size.Y,
					sz = d.Size.Z,
					colour = PlaceV81.hex(d.Color),
					material = PlaceV81.shortEnum(d.Material),
				})
			end
		end
	end
end
table.sort(safeParts, function(a, b)
	return a.path < b.path
end)

local safeGuis: { any } = {}
for _, d in ipairs(game:GetDescendants()) do
	if d.ClassName == "SurfaceGui" or d.ClassName == "BillboardGui" then
		local parent = d.Parent
		if parent and parent:IsA("BasePart") then
			local p = parent.CFrame.Position
			if p.X > -245 and p.X < -125 and p.Z > 375 and p.Z < 445 then
				table.insert(safeGuis, {
					className = d.ClassName,
					name = d.Name,
					parent = PlaceV81.fullName(game, parent),
					x = p.X,
					y = p.Y,
					z = p.Z,
				})
			end
		end
	end
end
table.sort(safeGuis, function(a, b)
	return a.parent < b.parent
end)

-- ===== audio catalogue (existing ids only; nothing uploaded) =====
local audioFiles = {
	"audio/asset_ids.json",
	"../audio/asset_ids.json",
	"audio/asset_ids_v2.json",
	"../audio/asset_ids_v2.json",
	"audio/asset_ids_v45.json",
	"../audio/asset_ids_v45.json",
}
local knownIds: { [string]: string } = {
	guardian_alarm = "rbxassetid://135109421614413",
	guardian_growl = "rbxassetid://115947976559526",
	whoosh = "rbxassetid://114293279859922",
	card_lost = "rbxassetid://82976269865078",
	hatch_Hum = "rbxassetid://140154812867827",
	treadmill_loop = "rbxassetid://82473455706804",
	base_loop = "rbxassetid://124167503256989",
	zone_loop = "rbxassetid://121386713840481",
}
local presentInAudioFiles: { string } = {}
for _, rel in ipairs(audioFiles) do
	local text = if fs.isFile(rel) then fs.readFile(rel) else ""
	if text ~= "" then
		local short = string.match(rel, "([^/]+)$") or rel
		if table.find(presentInAudioFiles, short) == nil then
			table.insert(presentInAudioFiles, short)
		end
		for name, id in pairs(knownIds) do
			if string.find(text, id, 1, true) ~= nil then
				knownIds[name] = id
			end
		end
	end
end

local budget = PlaceV81.budget(game, RUNTIME_PARTS)
local assets = PlaceV81.assetIds(game)
local assetCount = 0
for _ in pairs(assets) do
	assetCount += 1
end

local audit: any = {
	schema = 1,
	pass = "Guardian QC pass V81 - stage 3 (nests, spawn A, summary board)",
	stage = 3,
	designOnly = true,
	place = placePath,
	placeParts = budget.workspaceParts,
	budget = budget,
	budgetBaselinePeakProxies = 2892,
	assetCount = assetCount,
	runtimePartsConstant = RUNTIME_PARTS,
	markers = {
		s3 = tostring(rep:GetAttribute("QcGuardianV81S3")),
		spawnB = tostring(rep:GetAttribute("QcGuardianV81S3SpawnB")),
	},
	lockedNumbers = lockedNumbers,
	overdriveSpeed = (lockedNumbers.GuardianSpeed or 0) * (1 + (lockedNumbers.OverdriveSpeedBonus or 0)),
	scriptHashes = {
		GameConfig = { length = #gameConfig, hash = hashText(gameConfig) },
		GameServer = { length = #gameServer, hash = hashText(gameServer) },
	},
	zones = zoneList,
	oldNestPartsTotal = (function()
		local n = 0
		for _, z in ipairs(zoneList) do
			n += z.oldNestPartCount
		end
		return n
	end)(),
	safeRoom = {
		safeZonePath = safeRoomZone and PlaceV81.fullName(game, safeRoomZone) or nil,
		spawn = spawnPart and {
			path = PlaceV81.fullName(game, spawnPart),
			x = spawnPart.CFrame.Position.X,
			y = spawnPart.CFrame.Position.Y,
			z = spawnPart.CFrame.Position.Z,
		} or nil,
		parts = safeParts,
		guis = safeGuis,
	},
	audio = {
		filesRead = presentInAudioFiles,
		knownIds = knownIds,
	},
	proposedBoard = { x = -208, z = 400, groundY = 16.14 },
}

fs.writeFile(outPath, serde.encode("json", audit, true))
print(string.format("[qcguardianv81/s3] audit wrote %s", outPath))
print(string.format("  place          : %s", placePath))
print(string.format("  workspace parts: %d, partsTotal %d, draw-call proxies %d (peak baseline 2892 of 3000)", budget.workspaceParts, budget.partsTotal, budget.drawCallProxies))
print(string.format("  old nest parts : %d (6 zones x 10)", audit.oldNestPartsTotal))
for _, z in ipairs(zoneList) do
	print(string.format("  %s zone %d %-18s nest (%.1f, %.1f) home-match=%s old-nest=%d accent %s", z.gid, z.zone, z.name, z.nest.x, z.nest.z, tostring(z.homeMatchesNest), z.oldNestPartCount, z.accent))
end
print(string.format("  locked numbers : wake %s, speed %s, catch %s, chase %s, give-up %s, safe room %s, nest offsets %s/%s, overdrive %.1f", tostring(lockedNumbers.GuardianWakeSeconds), tostring(lockedNumbers.GuardianSpeed), tostring(lockedNumbers.GuardianCatchRadius), tostring(lockedNumbers.GuardianChaseSeconds), tostring(lockedNumbers.GuardianGiveUpDistance), tostring(lockedNumbers.GuardianSafeSpawnRoom), tostring(lockedNumbers.GuardianNestSideOffset), tostring(lockedNumbers.GuardianNestBackOffset), audit.overdriveSpeed))
print(string.format("  audio ids      : %s", table.concat(presentInAudioFiles, ", ")))
