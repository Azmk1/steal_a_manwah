--!strict
-- apply_zonedetail_v43.luau: zone detail pass, 0.43.0 (Roblox v43).
-- Run from devtools/: lune run zonedetail/apply_zonedetail_v43.luau [placePath] [--dry-run]
--
-- One apply script, one prop list per zone (zonedetail/zone_p1.json .. zone_p6.json):
--   1. Rebuilds Workspace.MapAdditions.ZoneDetail: one Zone_pN folder per zone with detail prop
--      anchors in Props (loaded by ZoneArtServer from the uploaded zone prop models), a Treatment
--      folder with the ground and wall parts plus two accent line strips, and one zone light.
--   2. Writes zonedetail/ZoneDetailCatalog.luau from the six JSON prop lists and puts it in
--      ReplicatedStorage.ZoneDetailCatalog (generated; do not edit by hand).
--   3. Applies ServerScriptService.ZoneArtServer (loads ZoneDetail props too), SlowModeLogic and
--      SlowModeClient (SLOW MODE hides the small decorative zone props at any distance).
--   4. Marks the 18 old bin / bench / planter anchors with SlowHide = true.
--   5. Checks prop clearance (road, nest, buried pack), per-zone part budget (280 parts) and that
--      every pre-existing Workspace BasePart keeps its exact position and size. Sets
--      GameConfig.Version = "0.43.0".
-- Safe to run again: ZoneDetail is rebuilt from the JSON lists.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "../Place1.rbxl"
local dryRun = false
for _, arg in ipairs(process.args) do
	if arg == "--dry-run" then
		dryRun = true
	else
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local VERSION = "0.43.0"
local BUDGET_PARTS = 280
local CX = -183.5
local LANE_Y = 16.2
local ROAD_HALF = 17.0
local GATE_Z = { 366, 166, -34, -234, -434, -634 }
local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local ACCENTS = {
	p1 = "#FF8A2B",
	p2 = "#00D4FF",
	p3 = "#C8F53A",
	p4 = "#5B33D6",
	p5 = "#14C7B0",
	p6 = "#F0384B",
}
local OLD_PROP_PARTS = { sign = 11, bin = 8, bench = 12, planter = 6 }
local OLD_PROP_PARTS_TOTAL = OLD_PROP_PARTS.sign + OLD_PROP_PARTS.bin + OLD_PROP_PARTS.bench + OLD_PROP_PARTS.planter

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function parseHex(hex: string)
	local h = string.gsub(hex, "#", "")
	return roblox.Color3.fromRGB(
		tonumber(string.sub(h, 1, 2), 16) or 255,
		tonumber(string.sub(h, 3, 4), 16) or 255,
		tonumber(string.sub(h, 5, 6), 16) or 255
	)
end

local function mat(name: string)
	if name == "Neon" then
		return roblox.Enum.Material.Neon
	end
	return roblox.Enum.Material.SmoothPlastic
end

local function fmtNum(n: number): string
	if n == math.floor(n) then
		return string.format("%d", n)
	end
	local s = string.format("%.4f", n)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function quote(s: string): string
	local out = string.gsub(s, "\\", "\\\\")
	out = string.gsub(out, '"', '\\"')
	out = string.gsub(out, "\n", "\\n")
	return '"' .. out .. '"'
end

local function emitValue(value: any, indent: number): string
	local kind = type(value)
	if kind == "number" then
		return fmtNum(value :: number)
	elseif kind == "string" then
		return quote(value :: string)
	elseif kind == "boolean" then
		return if value then "true" else "false"
	elseif kind == "table" then
		local tabs = string.rep("\t", indent)
		local inner = string.rep("\t", indent + 1)
		local isArray = true
		local maxIndex = 0
		for key in pairs(value) do
			if type(key) ~= "number" or key ~= math.floor(key) or key < 1 then
				isArray = false
				break
			end
			if key > maxIndex then
				maxIndex = key
			end
		end
		if isArray then
			for i = 1, maxIndex do
				if value[i] == nil then
					isArray = false
					break
				end
			end
		end
		if isArray then
			if maxIndex == 0 then
				return "{}"
			end
			local lines = {}
			for i = 1, maxIndex do
				table.insert(lines, inner .. emitValue(value[i], indent + 1) .. ",")
			end
			return "{\n" .. table.concat(lines, "\n") .. "\n" .. tabs .. "}"
		else
			local keys = {}
			for key in pairs(value) do
				table.insert(keys, key)
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			if #keys == 0 then
				return "{}"
			end
			local lines = {}
			for _, key in ipairs(keys) do
				local name = tostring(key)
				local keyText = if string.match(name, "^[%a_][%w_]*$") then name else "[" .. quote(name) .. "]"
				table.insert(lines, inner .. keyText .. " = " .. emitValue(value[key], indent + 1) .. ",")
			end
			return "{\n" .. table.concat(lines, "\n") .. "\n" .. tabs .. "}"
		end
	end
	return "nil"
end

-- ===== Read the six prop lists =====
local zones = {}
for _, zoneId in ipairs(ZONE_IDS) do
	local path = "zonedetail/zone_" .. zoneId .. ".json"
	if not fs.isFile(path) then
		error("Missing prop list " .. path)
	end
	local data = serde.decode("json", fs.readFile(path))
	table.insert(zones, data)
end
if #zones ~= 6 then
	error("expected 6 zone prop lists")
end

-- ===== Validate placements against the locked lane geometry =====
local function footprint(px: number, pz: number, width: number, depth: number, yaw: number)
	local turned = math.abs(math.floor(yaw / 90 + 0.5)) % 2 == 1
	local w = if turned then depth else width
	local d = if turned then width else depth
	return { x1 = px - w / 2, x2 = px + w / 2, z1 = pz - d / 2, z2 = pz + d / 2 }
end

local function gapBetween(a: any, b: any): number
	local dx = math.max(a.x1 - b.x2, b.x1 - a.x2, 0)
	local dz = math.max(a.z1 - b.z2, b.z1 - a.z2, 0)
	return math.max(dx, dz)
end

local function roadFootprint(zone: number)
	local gz = GATE_Z[zone]
	return { x1 = CX - ROAD_HALF, x2 = CX + ROAD_HALF, z1 = gz - 188, z2 = gz + 10 }
end

local seenKeys: { [string]: boolean } = {}
for _, zone in ipairs(zones) do
	local z = zone.zone
	local gz = GATE_Z[z]
	if zone.accent ~= ACCENTS[zone.zoneId] then
		error(zone.zoneId .. ": accent mismatch " .. tostring(zone.accent))
	end
	if #zone.repeatProps ~= 6 then
		error(zone.zoneId .. ": expected 6 repeat props, found " .. tostring(#zone.repeatProps))
	end
	if #zone.repeatPropTypes ~= 3 then
		error(zone.zoneId .. ": expected 3 repeat prop types")
	end
	local road = roadFootprint(z)
	local nest = { x = CX + 22, z = gz - 8 }
	local pack = { x = -175.5, z = gz - 21 }
	for _, entry in ipairs(zone.repeatProps) do
		if seenKeys[entry.key] then
			error("duplicate prop key " .. tostring(entry.key))
		end
		seenKeys[entry.key] = true
		local fp = footprint(entry.x, entry.z, entry.width, entry.depth, entry.yaw)
		if gapBetween(fp, road) < 1.0 then
			error(string.format("%s: only %.2f studs clear of the road", entry.key, gapBetween(fp, road)))
		end
		if gapBetween(fp, { x1 = nest.x - 4.4, x2 = nest.x + 4.4, z1 = nest.z - 4.4, z2 = nest.z + 4.4 }) < 2.0 then
			error(entry.key .. ": too close to the guardian nest")
		end
		if gapBetween(fp, { x1 = pack.x - 2, x2 = pack.x + 2, z1 = pack.z - 2, z2 = pack.z + 2 }) < 2.0 then
			error(entry.key .. ": too close to the buried pack")
		end
		if entry.z < gz - 188 or entry.z > gz + 8 then
			error(entry.key .. ": outside the lane")
		end
	end
end

-- ===== Existing part counts per zone (before adding detail) =====
local Workspace = mustFind(game, "Workspace")
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local MapAdditions = mustFind(Workspace, "MapAdditions")
local ZonesFolder = mustFind(MapAdditions, "Zones")

local zoneDecoParts: { [number]: number } = {}
for z = 1, 6 do
	local deco = mustFind(ZonesFolder, "ZoneDeco_p" .. z)
	local count = 0
	for _, d in ipairs(deco:GetDescendants()) do
		if d:IsA("BasePart") then
			count += 1
		end
	end
	zoneDecoParts[z] = count
end

local counts: { [string]: any } = {}
local slowHide: { [string]: boolean } = {}
for _, zone in ipairs(zones) do
	local z = zone.zone
	local propParts = 0
	for _, entry in ipairs(zone.repeatProps) do
		propParts += entry.parts
		if entry.slowHide == true then
			slowHide[entry.key] = true
		end
	end
	for _, old in ipairs({ "bin", "bench", "planter" }) do
		slowHide[old .. "_p" .. z] = true
	end
	local treatmentParts = 0
	local lightParts = 0
	for _, part in ipairs(zone.treatment) do
		if part.role == "light" then
			lightParts += 1
		else
			treatmentParts += 1
		end
	end
	local total = zoneDecoParts[z]
		+ OLD_PROP_PARTS_TOTAL
		+ zone.landmark.parts
		+ propParts
		+ treatmentParts
		+ lightParts
	if total > BUDGET_PARTS then
		error(string.format("%s: %d parts is over the %d part zone budget", zone.zoneId, total, BUDGET_PARTS))
	end
	counts[zone.zoneId] = {
		zoneDecoParts = zoneDecoParts[z],
		oldZoneArtParts = OLD_PROP_PARTS_TOTAL,
		landmarkParts = zone.landmark.parts,
		repeatPropModels = #zone.repeatProps,
		repeatPropParts = propParts,
		treatmentParts = treatmentParts,
		lightParts = lightParts,
		newDetailParts = propParts + treatmentParts + lightParts,
		totalParts = total,
		budget = BUDGET_PARTS,
	}
end

-- ===== Generate ZoneDetailCatalog.luau from the JSON lists =====
local catalogZones = {}
for _, zone in ipairs(zones) do
	local repeatProps = {}
	for _, entry in ipairs(zone.repeatProps) do
		local item: any = {
			key = entry.key,
			zone = zone.zone,
			model = entry.model,
			kind = entry.kind,
			assetId = entry.assetId,
			x = entry.x,
			y = entry.y,
			z = entry.z,
			yaw = entry.yaw,
			width = entry.width,
			depth = entry.depth,
			parts = entry.parts,
			glowParts = entry.glowParts,
			slowHide = entry.slowHide == true,
			panel = entry.panel == true,
		}
		if entry.text ~= nil then
			item.text = entry.text
		end
		table.insert(repeatProps, item)
	end
	table.insert(catalogZones, {
		id = zone.zoneId,
		zone = zone.zone,
		zoneName = zone.zoneName,
		manhwa = zone.manhwa,
		identity = zone.identity,
		accent = zone.accent,
		second = zone.second,
		lightColor = zone.lightColor,
		landmark = zone.landmark,
		budget = { partsPerZone = BUDGET_PARTS },
		repeatPropTypes = zone.repeatPropTypes,
		repeatProps = repeatProps,
		treatment = zone.treatment,
	})
end

local catalogData: any = {
	Version = VERSION,
	BudgetPartsPerZone = BUDGET_PARTS,
	Accents = ACCENTS,
	SlowModeHide = slowHide,
	Counts = counts,
	ZoneList = catalogZones,
}
local catalogSource = "--!strict\n"
	.. "-- ZoneDetailCatalog: generated by devtools/zonedetail/apply_zonedetail_v43.luau from\n"
	.. "-- devtools/zonedetail/zone_p1.json .. zone_p6.json. Do not edit by hand (0.43.0, Roblox v43).\n"
	.. "-- One prop list per zone drives the repeat props, ground and wall treatment, accent line,\n"
	.. "-- light colour, part counts and the SLOW MODE small-decor hide list.\n\n"
	.. "local ZoneDetailCatalog: any = "
	.. emitValue(catalogData, 0)
	.. "\n\nreturn ZoneDetailCatalog\n"

print(
	string.format(
		"catalog: %d zones, %d repeat props, %d SLOW MODE hide keys, budget %d parts per zone",
		#catalogZones,
		(function()
			local n = 0
			for _ in pairs(seenKeys) do
				n += 1
			end
			return n
		end)(),
		(function()
			local n = 0
			for _ in pairs(slowHide) do
				n += 1
			end
			return n
		end)(),
		BUDGET_PARTS
	)
)

if dryRun then
	for _, id in ipairs(ZONE_IDS) do
		local c = counts[id]
		print(
			string.format(
				"dry run %s: old %d + new %d = %d / %d parts",
				id,
				c.totalParts - c.newDetailParts,
				c.newDetailParts,
				c.totalParts,
				BUDGET_PARTS
			)
		)
	end
	return
end

-- ===== Snapshot protected workspace parts (exclude ZoneDetail, which this script owns) =====
local function isZoneDetailPart(d: any): boolean
	local ok, fullName = pcall(function()
		return d:GetFullName()
	end)
	if not ok or type(fullName) ~= "string" then
		return false
	end
	return string.find(fullName, ".MapAdditions.ZoneDetail", 1, true) ~= nil
end

local before = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") and not isZoneDetailPart(d) then
		local pos, size = d.CFrame.Position, d.Size
		table.insert(before, {
			part = d,
			name = d:GetFullName(),
			x = pos.X,
			y = pos.Y,
			z = pos.Z,
			sx = size.X,
			sy = size.Y,
			sz = size.Z,
		})
	end
end
print(string.format("world snapshot: %d protected workspace BaseParts", #before))

-- ===== Rebuild MapAdditions.ZoneDetail =====
local oldDetail = MapAdditions:FindFirstChild("ZoneDetail")
if oldDetail then
	oldDetail:Destroy()
end
local detailRoot = roblox.Instance.new("Folder")
detailRoot.Name = "ZoneDetail"
detailRoot:SetAttribute("Version", VERSION)
detailRoot.Parent = MapAdditions

local newParts = 0
local newAnchors = 0
for _, zone in ipairs(zones) do
	local zoneFolder = roblox.Instance.new("Folder")
	zoneFolder.Name = "Zone_" .. zone.zoneId
	zoneFolder:SetAttribute("Zone", zone.zone)
	zoneFolder:SetAttribute("ZoneId", zone.zoneId)
	zoneFolder:SetAttribute("Accent", zone.accent)
	zoneFolder:SetAttribute("LightColor", zone.lightColor)
	zoneFolder:SetAttribute("Identity", zone.identity)
	zoneFolder.Parent = detailRoot

	local propsFolder = roblox.Instance.new("Folder")
	propsFolder.Name = "Props"
	propsFolder.Parent = zoneFolder
	for _, entry in ipairs(zone.repeatProps) do
		local anchor = roblox.Instance.new("Model")
		anchor.Name = entry.key
		anchor:SetAttribute("ArtKey", entry.key)
		anchor:SetAttribute("ArtKind", entry.kind)
		anchor:SetAttribute("ArtZone", zone.zone)
		anchor:SetAttribute("ArtDetail", true)
		anchor:SetAttribute("AssetId", entry.assetId)
		anchor:SetAttribute("ArtX", entry.x)
		anchor:SetAttribute("ArtY", entry.y)
		anchor:SetAttribute("ArtZ", entry.z)
		anchor:SetAttribute("ArtYaw", entry.yaw)
		anchor:SetAttribute("Width", entry.width)
		anchor:SetAttribute("Depth", entry.depth)
		anchor:SetAttribute("SlowHide", entry.slowHide == true)
		if entry.text ~= nil then
			anchor:SetAttribute("SignText", entry.text)
		end
		anchor.Parent = propsFolder
		newAnchors += 1
	end

	local treatmentFolder = roblox.Instance.new("Folder")
	treatmentFolder.Name = "Treatment"
	treatmentFolder.Parent = zoneFolder
	for _, spec in ipairs(zone.treatment) do
		local part = roblox.Instance.new("Part")
		part.Name = spec.name
		part.Anchored = true
		part.Size = roblox.Vector3.new(spec.size[1], spec.size[2], spec.size[3])
		part.CFrame = roblox.CFrame.new(spec.x, spec.y, spec.z)
		part.Color = parseHex(spec.color)
		part.Material = mat(spec.material)
		part.Transparency = spec.transparency or 0
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = roblox.Enum.SurfaceType.Smooth
		part.BottomSurface = roblox.Enum.SurfaceType.Smooth
		part:SetAttribute("DetailRole", spec.role)
		part:SetAttribute("ZoneId", zone.zoneId)
		part.Parent = treatmentFolder
		if spec.light ~= nil then
			local light = roblox.Instance.new("PointLight")
			light.Name = "ZD_ZoneLight"
			light.Color = parseHex(spec.color)
			light.Brightness = spec.light.brightness
			light.Range = spec.light.range
			light.Shadows = spec.light.shadows == true
			light.Parent = part
		end
		newParts += 1
	end
end
print(
	string.format(
		"built MapAdditions.ZoneDetail: 6 zones, %d prop anchors, %d treatment/light parts",
		newAnchors,
		newParts
	)
)

-- ===== Mark the old 18 bin / bench / planter anchors for SLOW MODE =====
local zoneArt = MapAdditions:FindFirstChild("ZoneArt")
local marked = 0
if zoneArt then
	local zoneProps = zoneArt:FindFirstChild("ZoneProps")
	if zoneProps then
		for _, anchor in ipairs(zoneProps:GetChildren()) do
			if anchor:IsA("Model") and slowHide[anchor.Name] == true then
				anchor:SetAttribute("SlowHide", true)
				marked += 1
			end
		end
	end
end
print(string.format("marked %d old zone prop anchors SlowHide = true", marked))

-- ===== Scripts =====
local function putScript(parent: any, name: string, className: string, source: string)
	local inst = parent:FindFirstChild(name)
	if inst and not inst:IsA(className) then
		inst:Destroy()
		inst = nil
	end
	if not inst then
		inst = roblox.Instance.new(className)
		inst.Name = name
		inst.Parent = parent
	end
	inst.Source = source
end

local catalogOutPath = "zonedetail/ZoneDetailCatalog.luau"
fs.writeFile(catalogOutPath, catalogSource)
putScript(ReplicatedStorage, "ZoneDetailCatalog", "ModuleScript", catalogSource)
putScript(ServerScriptService, "ZoneArtServer", "Script", fs.readFile("zoneart/ZoneArtServer.luau"))
putScript(
	ReplicatedStorage,
	"SlowModeLogic",
	"ModuleScript",
	fs.readFile("slowmode/ReplicatedStorage.SlowModeLogic.luau")
)
putScript(
	StarterPlayerScripts,
	"SlowModeClient",
	"LocalScript",
	fs.readFile("slowmode/StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
)
print("applied ZoneDetailCatalog, ZoneArtServer, SlowModeLogic, SlowModeClient")

-- ===== GameConfig.Version =====
local gameConfig = mustFind(ReplicatedStorage, "GameConfig")
local configSource: string = gameConfig.Source
if string.find(configSource, 'GameConfig.Version = "' .. VERSION .. '"', 1, true) then
	print("GameConfig.Version already " .. VERSION)
else
	local count
	configSource, count =
		string.gsub(configSource, 'GameConfig%.Version = "[%d%.]+"', 'GameConfig.Version = "' .. VERSION .. '"', 1)
	if count ~= 1 then
		error("could not set GameConfig.Version")
	end
	gameConfig.Source = configSource
	print("set GameConfig.Version = " .. VERSION)
end

-- ===== World check (protected parts unchanged) =====
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 0.001
end
local moved, resized, gone = 0, 0, 0
local firstBad: string? = nil
for _, e in ipairs(before) do
	local p = e.part
	if p.Parent == nil then
		gone += 1
		firstBad = firstBad or (e.name .. " (removed)")
	else
		local pos, size = p.CFrame.Position, p.Size
		if not (near(pos.X, e.x) and near(pos.Y, e.y) and near(pos.Z, e.z)) then
			moved += 1
			firstBad = firstBad or (e.name .. " moved")
		elseif not (near(size.X, e.sx) and near(size.Y, e.sy) and near(size.Z, e.sz)) then
			resized += 1
			firstBad = firstBad or (e.name .. " resized")
		end
	end
end
local detailParts = 0
for _, d in ipairs(detailRoot:GetDescendants()) do
	if d:IsA("BasePart") then
		detailParts += 1
	end
end
print(
	string.format(
		"WORLD CHECK: %d protected BaseParts, %d moved, %d resized, %d removed, %d new ZoneDetail BaseParts",
		#before,
		moved,
		resized,
		gone,
		detailParts
	)
)
if moved > 0 or resized > 0 or gone > 0 then
	error("World check failed: " .. tostring(firstBad))
end
for _, id in ipairs(ZONE_IDS) do
	local c = counts[id]
	print(
		string.format(
			"PARTS %s: total %d / %d (old %d, new detail %d)",
			id,
			c.totalParts,
			BUDGET_PARTS,
			c.totalParts - c.newDetailParts,
			c.newDetailParts
		)
	)
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (0.43.0)")
