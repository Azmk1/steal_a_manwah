-- apply_zoneart.luau: installs the zone landmarks and zone props (headless, no Studio).
-- Run from devtools/: lune run zoneart/apply_zoneart.luau [placePath]
--
-- What it does:
--   1. Removes the old part-built landmark models in MapAdditions.Zones.ZoneDeco_pN
--      (part name prefixes Portal, Tower, Book, Comic, Mirror, Spire) so the uploaded
--      landmark Models stand on the same spot instead.
--   2. Rebuilds MapAdditions.ZoneArt: Landmarks / ZoneProps / BaseProps with one anchor
--      Model per placement (attributes carry position, yaw, asset id and sign text).
--   3. Inserts ReplicatedStorage.ZoneArtCatalog and ServerScriptService.ZoneArtServer.
--   4. World check: every other workspace BasePart keeps its exact position and size
--      (no pad, hatch ring, buried pack, nest, spawn or gate moves).
-- Safe to run again.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))

local catalog = require("./ZoneArtCatalog")

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local Workspace = mustFind(game, "Workspace")
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local MapAdditions = mustFind(Workspace, "MapAdditions")

-- ===== 0. World snapshot (before) =====
local function snapshotWorkspace()
	local list = {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") then
			local pos, size = d.CFrame.Position, d.Size
			table.insert(list, {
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
	return list
end

local OLD_LANDMARK_PREFIXES = { "Portal", "Tower", "Book", "Comic", "Mirror", "Spire" }
local function isOldLandmarkPart(d)
	local fullName = d:GetFullName()
	if not string.find(fullName, ".MapAdditions.Zones.ZoneDeco_p", 1, true) then
		return false
	end
	for _, prefix in ipairs(OLD_LANDMARK_PREFIXES) do
		if string.sub(d.Name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local before = snapshotWorkspace()
local removedExpected = {}
for _, e in ipairs(before) do
	if isOldLandmarkPart(e.part) then
		removedExpected[e.part] = true
	end
end
local expectedRemovedCount = 0
for _ in pairs(removedExpected) do
	expectedRemovedCount += 1
end
print(string.format("world snapshot: %d workspace BaseParts (%d old part-built landmark parts)", #before, expectedRemovedCount))

-- ===== 1. Remove the old part-built landmarks =====
local Landmarks = catalog.placementsOfKind("landmark")
if #Landmarks ~= 6 then
	error("ZoneArtCatalog: expected 6 landmarks, found " .. tostring(#Landmarks))
end
local removed = 0
local zonesFolder = mustFind(MapAdditions, "Zones")
for zone = 1, 6 do
	local deco = mustFind(zonesFolder, "ZoneDeco_p" .. zone)
	for _, child in ipairs(deco:GetChildren()) do
		if child:IsA("BasePart") and isOldLandmarkPart(child) then
			child:Destroy()
			removed += 1
		end
	end
end
if removed ~= expectedRemovedCount then
	error(string.format("Removed %d old landmark parts, expected %d", removed, expectedRemovedCount))
end
print(string.format("removed %d old part-built landmark parts", removed))

-- ===== 2. Rebuild MapAdditions.ZoneArt anchors =====
local oldZoneArt = MapAdditions:FindFirstChild("ZoneArt")
if oldZoneArt then
	oldZoneArt:Destroy()
end
local zoneArt = roblox.Instance.new("Folder")
zoneArt.Name = "ZoneArt"
zoneArt.Parent = MapAdditions
local folders = {}
for _, folderName in ipairs({ "Landmarks", "ZoneProps", "BaseProps" }) do
	local folder = roblox.Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = zoneArt
	folders[folderName] = folder
end

local placements = catalog.placements()
local counts = {}
for _, entry in ipairs(placements) do
	local folderName = catalog.folderName(entry)
	local folder = folders[folderName]
	local anchor = roblox.Instance.new("Model")
	anchor.Name = entry.key
	anchor:SetAttribute("ArtKey", entry.key)
	anchor:SetAttribute("ArtKind", entry.kind)
	anchor:SetAttribute("ArtZone", entry.zone)
	anchor:SetAttribute("AssetId", entry.assetId)
	anchor:SetAttribute("ArtX", entry.x)
	anchor:SetAttribute("ArtY", entry.y)
	anchor:SetAttribute("ArtZ", entry.z)
	anchor:SetAttribute("ArtYaw", entry.yaw)
	anchor:SetAttribute("Width", entry.width)
	anchor:SetAttribute("Depth", entry.depth)
	if entry.text then
		anchor:SetAttribute("SignText", entry.text)
	end
	anchor.Parent = folder
	counts[entry.kind] = (counts[entry.kind] or 0) + 1
end
print(string.format("built MapAdditions.ZoneArt: %d anchors (%d landmarks, %d zone signs, %d bins, %d benches, %d planters, %d market, %d emblem)", #placements, counts.landmark or 0, counts.zone_sign or 0, counts.bin or 0, counts.bench or 0, counts.planter or 0, (counts.crate or 0) + (counts.board or 0), counts.emblem or 0))

-- ===== 3. Scripts =====
replaceScript(ReplicatedStorage, "ZoneArtCatalog", "ModuleScript", fs.readFile("zoneart/ZoneArtCatalog.luau"))
replaceScript(ServerScriptService, "ZoneArtServer", "Script", fs.readFile("zoneart/ZoneArtServer.luau"))
print("applied ReplicatedStorage.ZoneArtCatalog and ServerScriptService.ZoneArtServer")

-- ===== 4. Placement checks against the catalog (clearance and facing) =====
local function checkPlacement(entry)
	local fp = catalog.footprint(entry.x, entry.z, entry.width, entry.depth, entry.yaw)
	if entry.kind == "landmark" then
		local road = catalog.roadFootprint(entry.zone)
		local sideClear = math.min(fp.x1 - road.x1, road.x2 - fp.x2)
		if sideClear < catalog.LandmarkClearance - 0.001 then
			error(string.format("%s: only %.2f studs clear of the road edge", entry.key, sideClear))
		end
		local nest = catalog.nestPoint(entry.zone)
		local nestGap = catalog.gapBetween(fp, { x1 = nest.x - 4.4, x2 = nest.x + 4.4, z1 = nest.z - 4.4, z2 = nest.z + 4.4 })
		if nestGap < catalog.LandmarkClearance then
			error(string.format("%s: only %.2f studs clear of the guardian nest", entry.key, nestGap))
		end
		local pack = catalog.packPoint(entry.zone)
		local packGap = catalog.gapBetween(fp, { x1 = pack.x - 2.0, x2 = pack.x + 2.0, z1 = pack.z - 2.0, z2 = pack.z + 2.0 })
		if packGap < catalog.LandmarkClearance then
			error(string.format("%s: only %.2f studs clear of the buried pack", entry.key, packGap))
		end
		local front = catalog.frontVector(entry.yaw)
		if front.z <= 0.99 then
			error(string.format("%s: landmark must face the lane (+Z)", entry.key))
		end
	elseif entry.kind == "zone_sign" or entry.kind == "bin" or entry.kind == "bench" or entry.kind == "planter" then
		local road = catalog.roadFootprint(entry.zone)
		local gap = catalog.gapBetween(fp, road)
		if gap < 1.0 then
			error(string.format("%s: only %.2f studs clear of the road", entry.key, gap))
		end
		local nest = catalog.nestPoint(entry.zone)
		if catalog.gapBetween(fp, { x1 = nest.x - 4.4, x2 = nest.x + 4.4, z1 = nest.z - 4.4, z2 = nest.z + 4.4 }) < 2.0 then
			error(string.format("%s: too close to the guardian nest", entry.key))
		end
		local pack = catalog.packPoint(entry.zone)
		if catalog.gapBetween(fp, { x1 = pack.x - 2.0, x2 = pack.x + 2.0, z1 = pack.z - 2.0, z2 = pack.z + 2.0 }) < 2.0 then
			error(string.format("%s: too close to the buried pack", entry.key))
		end
	end
	if entry.kind == "zone_sign" then
		if type(entry.text) ~= "string" or entry.text ~= catalog.ZoneTitles[entry.zone] then
			error(string.format("%s: sign title mismatch", entry.key))
		end
	end
end
for _, entry in ipairs(placements) do
	checkPlacement(entry)
end
print("catalog checks: 6 landmarks clear of road/nest/pack, 24 zone props clear of road/nest/pack, 6 sign titles")

-- ===== 5. World check (after): every protected part keeps its exact position and size =====
local function near(a, b)
	return math.abs(a - b) <= 0.001
end
local function isZoneArtPart(fullName)
	return string.find(fullName, ".MapAdditions.ZoneArt", 1, true) ~= nil
end
local moved, resized, gone, unexpectedGone = 0, 0, 0, 0
local firstBad = nil
for _, e in ipairs(before) do
	local p = e.part
	local okParent = p.Parent ~= nil
	if not okParent then
		gone += 1
		if removedExpected[p] then
			-- expected: old part-built landmark replaced by the uploaded model anchor
		else
			unexpectedGone += 1
			firstBad = firstBad or (e.name .. " (removed)")
		end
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
local addedCount = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") and d.Parent ~= nil and isZoneArtPart(d:GetFullName()) then
		addedCount += 1
	end
end
print(string.format(
	"WORLD CHECK: %d workspace BaseParts before, %d moved, %d resized, %d removed (%d expected old landmarks), %d unexpected removed, %d new ZoneArt parts in the saved place",
	#before, moved, resized, gone, expectedRemovedCount, unexpectedGone, addedCount
))
if moved > 0 or resized > 0 or unexpectedGone > 0 then
	error("World check failed: " .. tostring(firstBad))
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
