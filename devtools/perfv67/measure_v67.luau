--!strict
-- measure_v67.luau: 0.67.0 "Phone Performance Recheck" headless measurement.
-- Reads the real ../Place1.rbxl and the extracted scripts (read-only) and prints the phone cost
-- numbers used in docs/PERF_V67.md and by check_budget.mjs.
-- Run from devtools/:
--   lune run perfv67/measure_v67.luau          (human summary)
--   lune run perfv67/measure_v67.luau --json   (machine JSON for the budget gate)

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local OUT_DIR = "extracted/"
local BASE = getfenv(0)
local sandbox = setmetatable({}, { __index = BASE })

local function readExtracted(name: string): string
	return fs.readFile(OUT_DIR .. name)
end

local function loadModule(path: string, env: any?): any
	local chunk = loadstring(fs.readFile(path), "@" .. path)
	if not chunk then
		error("compile failed: " .. path)
	end
	setfenv(chunk, env or sandbox)
	return chunk()
end

local LoopScanner = loadModule("perf/LoopScanner.luau", sandbox)
local RemoteFrequency = loadModule("perf/RemoteFrequency.luau", sandbox)
local StateDelta = loadModule(OUT_DIR .. "ReplicatedStorage.StateDelta.luau", setmetatable({}, { __index = BASE }))

local placeBytes = fs.readFile("../Place1.rbxl")
local place = roblox.deserializePlace(placeBytes)
local Workspace = place:FindFirstChild("Workspace") :: any
local MapAdditions = Workspace:FindFirstChild("MapAdditions") :: any

-- ===== 1. Instance counts =====

local metrics: { [string]: any } = {}

local function isPartClass(d: any): boolean
	return d:IsA("BasePart") and d.ClassName ~= "Terrain"
end
local function isLightClass(cn: string): boolean
	return cn == "PointLight" or cn == "SpotLight" or cn == "SurfaceLight"
end

local instances, allParts, allScripts, terrains = 0, 0, 0, 0
for _, d in ipairs(place:GetDescendants()) do
	instances += 1
	local cn = d.ClassName
	if d:IsA("BasePart") then
		if cn == "Terrain" then
			terrains += 1
		else
			allParts += 1
		end
	end
	if d:IsA("LuaSourceContainer") then
		allScripts += 1
	end
end

local wsParts, wsVisible, wsShadow, wsTouch, wsQuery, wsCollide = 0, 0, 0, 0, 0, 0
local wsMeshParts, wsUnions, wsOtherParts = 0, 0, 0
local wsLights, wsEmitters, wsEmittersOn = 0, 0, 0
local wsSurfaceGui, wsBillboardGui = 0, 0
local wsSurfaceGuiEnabled, wsBillboardGuiEnabled = 0, 0
local wsImages = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	local cn = d.ClassName
	if isPartClass(d) then
		wsParts += 1
		if d.Transparency < 1 then
			wsVisible += 1
		end
		if d.CastShadow then
			wsShadow += 1
		end
		if d.CanTouch then
			wsTouch += 1
		end
		if d.CanQuery then
			wsQuery += 1
		end
		if d.CanCollide then
			wsCollide += 1
		end
		if cn == "MeshPart" then
			wsMeshParts += 1
		elseif cn == "UnionOperation" then
			wsUnions += 1
		elseif cn ~= "Part" then
			wsOtherParts += 1
		end
	elseif isLightClass(cn) then
		wsLights += 1
	elseif cn == "ParticleEmitter" then
		wsEmitters += 1
		if d.Enabled then
			wsEmittersOn += 1
		end
	elseif cn == "SurfaceGui" then
		wsSurfaceGui += 1
		if d.Enabled then
			wsSurfaceGuiEnabled += 1
		end
	elseif cn == "BillboardGui" then
		wsBillboardGui += 1
		if d.Enabled then
			wsBillboardGuiEnabled += 1
		end
	elseif cn == "ImageLabel" or cn == "ImageButton" then
		wsImages += 1
	end
end

-- ===== 2. Unique assets =====

local placeIds: { [string]: { kind: string, where: string } } = {}
local function addAsset(id: string, kind: string, where: string)
	if id ~= "" and placeIds[id] == nil then
		placeIds[id] = { kind = kind, where = where }
	end
end
local function idsIn(text: any, kind: string, where: string)
	if type(text) ~= "string" then
		return
	end
	for id in string.gmatch(text, "rbxassetid://(%d+)") do
		addAsset(id, kind, where)
	end
end

for _, d in ipairs(place:GetDescendants()) do
	local cn = d.ClassName
	if cn == "MeshPart" then
		idsIn((d :: any).MeshId, "mesh", cn .. ":" .. d.Name)
	elseif cn == "SpecialMesh" then
		idsIn((d :: any).MeshId, "mesh", cn)
		idsIn((d :: any).TextureId, "image", cn)
	elseif cn == "Decal" or cn == "Texture" then
		idsIn((d :: any).Texture, "image", cn)
	elseif cn == "ImageLabel" or cn == "ImageButton" then
		idsIn((d :: any).Image, "image", cn)
	elseif cn == "ParticleEmitter" then
		idsIn((d :: any).Texture, "image", cn)
	elseif cn == "Sound" then
		idsIn((d :: any).SoundId, "sound", cn)
	elseif cn == "Sky" then
		for _, prop in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
			idsIn((d :: any)[prop], "image", "Sky")
		end
	end
end

local placeAssetIds: { [string]: boolean } = {}
for id in pairs(placeIds) do
	placeAssetIds[id] = true
end

local scriptAssetIds: { [string]: boolean } = {}
for _, name in ipairs(fs.readDir(OUT_DIR)) do
	if string.sub(name, -5) == ".luau" then
		local source = readExtracted(name)
		for id in string.gmatch(source, "rbxassetid://(%d+)") do
			scriptAssetIds[id] = true
		end
	end
end

local uniqueAll: { [string]: boolean } = {}
local byKind = { mesh = {}, image = {}, sound = {}, other = {} }
for id, info in pairs(placeIds) do
	uniqueAll[id] = true
	byKind[info.kind][id] = true
end
local scriptOnly = 0
for id in pairs(scriptAssetIds) do
	if not uniqueAll[id] then
		scriptOnly += 1
	end
	uniqueAll[id] = true
end
local function countKeys(t: { [string]: any }): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

-- ===== 3. Runtime parts (catalog formula from perfv44, re-measured) =====

local ZoneDetail = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneDetailCatalog.luau", sandbox)
local repeatPropParts, oldZoneArtParts, landmarkParts = 0, 0, 0
for _, z in ipairs(ZoneDetail.ZoneList) do
	local c = ZoneDetail.Counts[z.id]
	repeatPropParts += c.repeatPropParts
	oldZoneArtParts += c.oldZoneArtParts
	landmarkParts += c.landmarkParts
end
-- Base props (8 + 8 + 5) + prop swap net + 3 display helper rigs (254, from docs/PERFORMANCE_AUDIT.md).
local runtimeZoneParts = repeatPropParts + oldZoneArtParts + landmarkParts
local runtimeParts = runtimeZoneParts + 21 + 254
local partsTotal = wsParts + runtimeParts

-- Live rigs are uploaded model templates referenced by the manifests (55 unit cards, 6 guardians, 6 card packs).
local unitManifest = loadModule(OUT_DIR .. "ServerStorage.UnitManifest.luau", sandbox)
local guardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox)
local unitCards = countKeys(unitManifest)
local guardianPacks = countKeys(guardianManifest)
local unitModelIds: { [string]: boolean } = {}
for _, entry in pairs(unitManifest) do
	if type(entry) == "table" then
		if entry.modelAssetId then
			unitModelIds[tostring(entry.modelAssetId)] = true
		end
		if type(entry.fallback) == "table" and entry.fallback.modelAssetId then
			unitModelIds[tostring(entry.fallback.modelAssetId)] = true
		end
		if type(entry.legacy) == "table" and entry.legacy.modelAssetId then
			unitModelIds[tostring(entry.legacy.modelAssetId)] = true
		end
	end
end
-- UnitPreviewLogic caps live ViewportFrames per client.
local previewSrc = readExtracted("ReplicatedStorage.UnitPreviewLogic.luau")
local maxLive = tonumber(string.match(previewSrc, "MAX_LIVE = (%d+)") or "0") or 0
local slowLiveCap = tonumber(string.match(previewSrc, "SLOW_LIVE_CAP = (%d+)") or "0") or 0
local prevAvgParts = 25
local prevAvgTriangles = 13648 -- docs/PERFORMANCE_AUDIT.md (measured 0.44.0 model audit)

-- ===== 4. Part density grid (32 stud cells), zones named =====

local function partXZ(d: any): (number?, number?)
	local ok, pos = pcall(function()
		return d.CFrame.Position
	end)
	if ok and typeof(pos) == "Vector3" then
		return pos.X, pos.Z
	end
	return nil, nil
end

local CELL = 32
local cells: { [string]: { n: number, x: number, z: number } } = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if isPartClass(d) then
		local px, pz = partXZ(d)
		if px ~= nil and pz ~= nil then
			local cx = math.floor(px / CELL)
			local cz = math.floor(pz / CELL)
			local key = tostring(cx) .. ":" .. tostring(cz)
			local c = cells[key]
			if not c then
				c = { n = 0, x = cx * CELL + CELL / 2, z = cz * CELL + CELL / 2 }
				cells[key] = c
			end
			c.n += 1
		end
	end
end

-- Zone centers: the ZoneLabel_p1..p6 parts in MapAdditions.Zones. Zone names from GuardianManifest.
local zoneAnchors: { { name: string, x: number, z: number } } = {}
local zonesFolder = MapAdditions and MapAdditions:FindFirstChild("Zones")
if zonesFolder then
	for _, child in ipairs(zonesFolder:GetChildren()) do
		local id = string.match(child.Name, "^ZoneLabel_(p%d)")
		if id then
			local px, pz = partXZ(child)
			if px ~= nil and pz ~= nil then
				local name = id
				local g = guardianManifest[id]
				if type(g) == "table" and type(g.zoneName) == "string" then
					name = string.match(g.zoneName, "^(.-)%s*%(") or g.zoneName
				end
				table.insert(zoneAnchors, { name = name, x = px, z = pz })
			end
		end
	end
end
local function nearestZone(x: number, z: number): string
	local best, bestD = "Map edge", math.huge
	for _, a in ipairs(zoneAnchors) do
		local dx, dz = x - a.x, z - a.z
		local d = dx * dx + dz * dz
		if d < bestD then
			bestD = d
			best = a.name
		end
	end
	return best, math.sqrt(bestD)
end

local cellList = {}
for _, c in pairs(cells) do
	local zoneName, dist = nearestZone(c.x, c.z)
	table.insert(cellList, { n = c.n, x = c.x, z = c.z, zone = zoneName, dist = dist })
end
table.sort(cellList, function(a, b)
	if a.n == b.n then
		if a.x == b.x then
			return a.z < b.z
		end
		return a.x < b.x
	end
	return a.n > b.n
end)
local topCells = {}
for i = 1, math.min(12, #cellList) do
	table.insert(topCells, cellList[i])
end

-- Parts per Workspace group (top level folders).
local groupList = {}
for _, child in ipairs(Workspace:GetChildren()) do
	local n = 0
	for _, d in ipairs(child:GetDescendants()) do
		if isPartClass(d) then
			n += 1
		end
	end
	table.insert(groupList, { name = child.Name, parts = n })
end
table.sort(groupList, function(a, b)
	if a.parts == b.parts then
		return a.name < b.name
	end
	return a.parts > b.parts
end)

-- ===== 5. Per-frame hooks =====

local GATED = {
	["StarterGui.Hud.HudClient.luau"] = true,
	["StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau"] = true,
	["ReplicatedStorage.FeelController.luau"] = true,
}
local hookList = {}
local hookCounts = { Heartbeat = 0, RenderStep = 0, Stepped = 0, PreRender = 0, runService = 0 }
local unconditionalScripts: { [string]: boolean } = {}
local perFrameHooks = 0
for _, name in ipairs(fs.readDir(OUT_DIR)) do
	if string.sub(name, -5) == ".luau" then
		local source = readExtracted(name)
		local scan = LoopScanner.scan(source, name)
		for _, h in ipairs(scan) do
			local gated = GATED[name] == true
			table.insert(hookList, { file = name, line = h.line, kind = h.kind, name = h.name, gated = gated })
			if h.kind ~= "Loop" and not gated then
				perFrameHooks += 1
				unconditionalScripts[name] = true
			end
		end
		local counts = LoopScanner.countHooks(scan)
		hookCounts.Heartbeat += counts.Heartbeat
		hookCounts.RenderStep += counts.RenderStep
		hookCounts.Stepped += counts.Stepped
		hookCounts.PreRender += counts.PreRender
		hookCounts.runService += counts.runService
	end
end
table.sort(hookList, function(a, b)
	if a.file == b.file then
		return a.line < b.line
	end
	return a.file < b.file
end)
local perFrameScripts = perFrameHooks

-- ===== 6. Server loop traffic (TreadmillServer training attributes) =====

local treadmillSrc = readExtracted("ServerScriptService.TreadmillServer.luau")
local function trainingAttributeTraffic(source: string)
	local tickHz, attrHz = 60, 60
	local attrsPerSync = 0
	if string.find(source, "attrAccum >= ATTR_STEP", 1, true) then
		tickHz = tonumber(string.match(source, "LOOP_HZ = (%d+)") or "20") or 20
		attrHz = tonumber(string.match(source, "ATTR_HZ = (%d+)") or "10") or 10
		local syncBlock = string.match(source, "%-%- training%-sync%-start(.-)%-%- training%-sync%-end") or ""
		for _ in string.gmatch(syncBlock, ":SetAttribute%(") do
			attrsPerSync += 1
		end
	else
		local block = string.match(source, "session%.progress %+= dt(.-)session%.pushAccum %+= dt") or ""
		for _ in string.gmatch(block, ":SetAttribute%(") do
			attrsPerSync += 1
		end
	end
	local attrWritesPerSecond = attrHz * attrsPerSync -- per training player
	return {
		tickHz = tickHz,
		attrHz = attrHz,
		attrsPerSync = attrsPerSync,
		attrWritesPerSecond = attrWritesPerSecond,
	}
end
local trainingTraffic = trainingAttributeTraffic(treadmillSrc)

-- Helper loop: Heartbeat or throttled timer.
local gameSrc = readExtracted("ServerScriptService.GameServer.luau")
local helperLoopHz = 60
if string.find(gameSrc, "-- helper-bob-timer", 1, true) then
	helperLoopHz = tonumber(string.match(gameSrc, "HELPER_HZ = (%d+)") or "20") or 20
end

-- ===== 7. Data per player per second (1 player and simulated 8 players) =====

local ATTR_BYTES = 24
local PLAYERS = 8
local deltaBytes = #serde.encode("json", StateDelta.message({ coins = 1234567, dailyEarn = 9876 }))
local stateTypical = RemoteFrequency.stateBytes(25, 12)
local stateMax = RemoteFrequency.stateBytes(200, 55)
-- Fixed extra state fields added after 0.44.0 (trails, summons, daily, audio, slowMode, returnHook).
local extraStateBytes = 420
local function trafficScenario(players: number, trainingPlayers: number)
	local writesPerTrainingPlayer = trainingTraffic.attrWritesPerSecond
	local idlePerPlayer = deltaBytes -- 1 Hz income tick
	local trainingOwn = trainingTraffic.attrHz * trainingTraffic.attrsPerSync * ATTR_BYTES
	-- Attributes on a player object replicate to every client in the server.
	local perPlayerInbound = idlePerPlayer + players * (if trainingPlayers > 0 then trainingOwn else 0)
	local serverOutbound = players * idlePerPlayer + players * trainingPlayers * writesPerTrainingPlayer * ATTR_BYTES
	return {
		players = players,
		trainingPlayers = trainingPlayers,
		perPlayerBytesPerSecond = perPlayerInbound,
		serverOutboundBytesPerSecond = serverOutbound,
	}
end
local oneIdle = trafficScenario(1, 0)
local oneTraining = trafficScenario(1, 1)
local eightIdle = trafficScenario(PLAYERS, 0)
local eightAllTraining = trafficScenario(PLAYERS, PLAYERS)

-- ===== 8. Particle emitters and ViewportFrame cost =====

local ambientEmitterCount = 0
do
	local src = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau")
	for _ in string.gmatch(src, 'makeDriftEmitter%(%"') do
		ambientEmitterCount += 1
	end
end
local PerfLogic = loadModule(OUT_DIR .. "ReplicatedStorage.PerfLogic.luau", sandbox)
local emittersAtRest = wsEmittersOn + ambientEmitterCount
-- Peak without SLOW MODE: ambient 2 + hatch motes (1 per active hatch, max 5 plots) + 1 summon burst
-- + up to 4 movement VFX emitters (sprint, slide dust, slide sparks, wall streaks).
local MaxHatches = 5
local emittersPeak = ambientEmitterCount + MaxHatches + 1 + 4
local viewportsMaxLive = maxLive
local viewportTriangles = maxLive * prevAvgTriangles

metrics.place = {
	instances = instances,
	parts = allParts,
	terrains = terrains,
	scripts = allScripts,
	bytes = #placeBytes,
}
metrics.workspace = {
	parts = wsParts,
	meshParts = wsMeshParts,
	unions = wsUnions,
	otherParts = wsOtherParts,
	visible = wsVisible,
	shadowCasters = wsShadow,
	touch = wsTouch,
	query = wsQuery,
	collide = wsCollide,
	lights = wsLights,
	emitters = wsEmitters,
	emittersEnabled = wsEmittersOn,
	surfaceGui = wsSurfaceGui,
	surfaceGuiEnabled = wsSurfaceGuiEnabled,
	billboardGui = wsBillboardGui,
	billboardGuiEnabled = wsBillboardGuiEnabled,
	images = wsImages,
}
metrics.assets = {
	uniqueTotal = countKeys(uniqueAll),
	placeIds = countKeys(placeAssetIds),
	scriptOnlyIds = scriptOnly,
	mesh = countKeys(byKind.mesh),
	image = countKeys(byKind.image),
	sound = countKeys(byKind.sound),
	other = countKeys(byKind.other),
}
metrics.runtime = {
	repeatPropParts = repeatPropParts,
	oldZoneArtParts = oldZoneArtParts,
	landmarkParts = landmarkParts,
	zoneParts = runtimeZoneParts,
	baseAndProps = 21 + 254,
	runtimeParts = runtimeParts,
	partsTotal = partsTotal,
	visibleTotal = wsVisible + runtimeParts,
	unitCards = unitCards,
	unitModelIds = countKeys(unitModelIds),
	guardianPacks = guardianPacks,
}
metrics.density = {
	cellSize = CELL,
	topCells = topCells,
	zones = #zoneAnchors,
	groups = groupList,
}
metrics.hooks = {
	counts = hookCounts,
	gatedFiles = 3,
	perFrameScripts = perFrameScripts,
	unconditional = unconditionalScripts,
	list = hookList,
}
metrics.traffic = {
	trainingLoop = trainingTraffic,
	helperLoopHz = helperLoopHz,
	deltaBytes = deltaBytes,
	stateTypicalBytes = stateTypical,
	stateMaxBytes = stateMax,
	stateExtraBytes = extraStateBytes,
	attributeBytes = ATTR_BYTES,
	onePlayerIdle = oneIdle,
	onePlayerTraining = oneTraining,
	eightPlayersIdle = eightIdle,
	eightPlayersAllTraining = eightAllTraining,
}
metrics.effects = {
	emittersSaved = wsEmitters,
	emittersEnabledSaved = wsEmittersOn,
	ambientEmitters = ambientEmitterCount,
	emittersAtRest = emittersAtRest,
	emittersPeak = emittersPeak,
	maxHatchMoteRate = PerfLogic.MaxHatchMoteRate,
	maxAmbientMoteRate = PerfLogic.MaxAmbientMoteRate,
	viewportFramesMaxLive = viewportsMaxLive,
	viewportFramesSlowCap = slowLiveCap,
	viewportAvgTriangles = prevAvgTriangles,
	viewportTrianglesMax = viewportTriangles,
}

-- Draw-call proxies: visible saved parts + runtime parts + saved GUI objects (SurfaceGui +
-- BillboardGui + image labels/buttons) + 9 runtime art panels, the same estimate as 0.44.0.
local drawCallProxies = wsVisible + runtimeParts + wsSurfaceGui + wsBillboardGui + wsImages + 9
metrics.runtime.drawCallProxies = drawCallProxies

-- Budget check fields (checked by check_budget.mjs).
metrics.budgetMetrics = {
	partsTotal = partsTotal,
	drawCallProxies = drawCallProxies,
	perFrameScripts = perFrameScripts,
	perPlayerBytesPerSecond = oneIdle.perPlayerBytesPerSecond,
	perPlayerBytesAt8Players = eightAllTraining.perPlayerBytesPerSecond,
	viewportFramesLive = viewportsMaxLive,
	particleEmittersPeak = emittersPeak,
	trainingAttrWritesPerSecond = trainingTraffic.attrWritesPerSecond,
}

if table.find(process.args, "--json") then
	print(serde.encode("json", metrics))
else
	print(
		string.format("PLACE instances=%d parts=%d scripts=%d bytes=%d", instances, allParts, allScripts, #placeBytes)
	)
	print(
		string.format(
			"WORKSPACE parts=%d (MeshPart %d, Union %d, other %d) visible=%d shadow=%d lights=%d emitters=%d (%d on) "
				.. "SurfaceGui=%d (%d on) BillboardGui=%d (%d on) images=%d",
			wsParts,
			wsMeshParts,
			wsUnions,
			wsOtherParts,
			wsVisible,
			wsShadow,
			wsLights,
			wsEmitters,
			wsEmittersOn,
			wsSurfaceGui,
			wsSurfaceGuiEnabled,
			wsBillboardGui,
			wsBillboardGuiEnabled,
			wsImages
		)
	)
	print(
		string.format(
			"ASSETS unique=%d place=%d scriptOnly=%d mesh=%d image=%d sound=%d other=%d",
			countKeys(uniqueAll),
			countKeys(placeAssetIds),
			scriptOnly,
			countKeys(byKind.mesh),
			countKeys(byKind.image),
			countKeys(byKind.sound),
			countKeys(byKind.other)
		)
	)
	print(
		string.format(
			"RUNTIME zoneParts=%d (repeat %d, oldArt %d, landmark %d) base+props=%d runtime=%d partsTotal=%d drawCallProxies=%d",
			runtimeZoneParts,
			repeatPropParts,
			oldZoneArtParts,
			landmarkParts,
			runtimeParts - runtimeZoneParts,
			runtimeParts,
			partsTotal,
			wsVisible + runtimeParts + wsSurfaceGui + wsBillboardGui + wsImages + 9
		)
	)
	print(
		string.format(
			"RIGS unitCards=%d unitModelIds=%d guardianPacks=%d (ServerStorage uploaded model templates)",
			unitCards,
			countKeys(unitModelIds),
			guardianPacks
		)
	)
	print("DENSITY top 32-stud cells:")
	for i, c in ipairs(topCells) do
		print(string.format("  %2d. %3d parts at (%.0f, %.0f) zone=%s", i, c.n, c.x, c.z, c.zone))
	end
	print("GROUPS " .. #groupList .. " top-level Workspace children (top 8):")
	for i = 1, math.min(8, #groupList) do
		print(string.format("  %s=%d", groupList[i].name, groupList[i].parts))
	end
	print(
		string.format(
			"HOOKS heartbeat=%d renderStep=%d stepped=%d preRender=%d runService=%d perFrameHooks=%d",
			hookCounts.Heartbeat,
			hookCounts.RenderStep,
			hookCounts.Stepped,
			hookCounts.PreRender,
			hookCounts.runService,
			perFrameScripts
		)
	)
	for _, h in ipairs(hookList) do
		print(
			string.format(
				"  %s %s:%d %s%s",
				h.kind,
				h.file,
				h.line,
				h.name,
				if h.gated then " (gated)" else " (unconditional)"
			)
		)
	end
	print(
		string.format(
			"TRAFFIC trainingTickHz=%d attrHz=%d attrsPerSync=%d attrWritesPerSecond=%d helperLoopHz=%d",
			trainingTraffic.tickHz,
			trainingTraffic.attrHz,
			trainingTraffic.attrsPerSync,
			trainingTraffic.attrWritesPerSecond,
			helperLoopHz
		)
	)
	print(
		string.format(
			"TRAFFIC delta=%dB stateTypical=%dB stateMax=%dB | 1p idle=%dB/s train=%dB/s out=%dB/s | "
				.. "8p idle=%dB/s train(client)=%dB/s out=%dB/s",
			deltaBytes,
			stateTypical,
			stateMax,
			oneIdle.perPlayerBytesPerSecond,
			oneTraining.perPlayerBytesPerSecond,
			oneTraining.serverOutboundBytesPerSecond,
			eightIdle.perPlayerBytesPerSecond,
			eightAllTraining.perPlayerBytesPerSecond,
			eightAllTraining.serverOutboundBytesPerSecond
		)
	)
	print(
		string.format(
			"EFFECTS emittersAtRest=%d emittersPeak=%d (ambient %d, hatchMoteRate=%d, ambientMoteRate=%d) "
				.. "viewportFramesMaxLive=%d slowCap=%d viewportTrianglesMax=%d",
			emittersAtRest,
			emittersPeak,
			ambientEmitterCount,
			PerfLogic.MaxHatchMoteRate,
			PerfLogic.MaxAmbientMoteRate,
			viewportsMaxLive,
			slowLiveCap,
			viewportTriangles
		)
	)
end
