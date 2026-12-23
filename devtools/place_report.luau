-- place_report.luau: read-only place scanner for the headless dev toolchain.
-- Reads the .rbxl bytes and prints a JSON report. It never writes the place file.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local bytes = fs.readFile(placePath)
local game = roblox.deserializePlace(bytes)

local BASE_PART_CLASSES = {
	Part = true,
	MeshPart = true,
	WedgePart = true,
	CornerWedgePart = true,
	UnionOperation = true,
	Seat = true,
	VehicleSeat = true,
	SpawnLocation = true,
	TrussPart = true,
	NegateOperation = true,
	IntersectOperation = true,
}

local GUI_OBJECT_CLASSES = {
	Frame = true,
	TextLabel = true,
	TextButton = true,
	TextBox = true,
	ImageLabel = true,
	ImageButton = true,
	ScrollingFrame = true,
	ViewportFrame = true,
	CanvasGroup = true,
	VideoFrame = true,
}

local function isBadNumber(n)
	return n ~= n or n == math.huge or n == -math.huge
end

local classCounts = {}
local partsByClass = {}
local totalParts = 0
local totalInstances = 0

local scripts = {}
local scriptByClass = {}
local zeroLineScripts = {}

local screenGuis = {}
local guiByClass = {}
local guiObjectCount = 0

local remoteEvents = {}
local remoteFunctions = {}

local zones = { gates = {}, plots = {}, basePlots = {}, otherZoneModels = {} }

local nanParts = {}
local duplicateMap = {}

for _, d in ipairs(game:GetDescendants()) do
	totalInstances += 1
	local class = d.ClassName
	local name = d.Name
	local path = d:GetFullName()
	classCounts[class] = (classCounts[class] or 0) + 1

	-- Duplicate names under the same parent.
	local parentPath = ""
	if d.Parent then
		parentPath = d.Parent:GetFullName()
	end
	local key = parentPath .. "\0" .. name
	local dup = duplicateMap[key]
	if not dup then
		duplicateMap[key] = { parent = parentPath, name = name, count = 1, classes = { [class] = true } }
	else
		dup.count += 1
		dup.classes[class] = true
	end

	-- Base parts and NaN / infinite sizes.
	if BASE_PART_CLASSES[class] then
		totalParts += 1
		partsByClass[class] = (partsByClass[class] or 0) + 1
		local ok, size = pcall(function()
			return d.Size
		end)
		if ok and size then
			if isBadNumber(size.X) or isBadNumber(size.Y) or isBadNumber(size.Z) then
				table.insert(nanParts, { path = path, class = class, size = tostring(size) })
			end
		end
	end

	-- Scripts.
	if class == "Script" or class == "LocalScript" or class == "ModuleScript" then
		local ok, src = pcall(function()
			return d.Source
		end)
		if not ok or type(src) ~= "string" then
			src = ""
		end
		local lines = 0
		if #src > 0 then
			lines = 1
			for _ in src:gmatch("\n") do
				lines += 1
			end
		end
		local rec = { class = class, path = path, lines = lines, chars = #src }
		table.insert(scripts, rec)
		local bucket = scriptByClass[class]
		if not bucket then
			bucket = { count = 0, lines = 0, chars = 0 }
			scriptByClass[class] = bucket
		end
		bucket.count += 1
		bucket.lines += lines
		bucket.chars += #src
		if src:match("^%s*$") then
			table.insert(zeroLineScripts, rec)
		end
	end

	-- GUI.
	if class == "ScreenGui" then
		table.insert(screenGuis, path)
	end
	if GUI_OBJECT_CLASSES[class] then
		guiObjectCount += 1
		guiByClass[class] = (guiByClass[class] or 0) + 1
	end

	-- Remotes.
	if class == "RemoteEvent" then
		table.insert(remoteEvents, path)
	elseif class == "RemoteFunction" then
		table.insert(remoteFunctions, path)
	end

	-- Zones: the game's gates, plots and base plots live under Workspace.
	if class == "Model" then
		if name:match("^ZoneGate_") then
			table.insert(zones.gates, path)
		elseif name:match("^BasePlot%d+$") then
			table.insert(zones.basePlots, path)
		elseif name:match("^Plot%d+$") and string.sub(path, 1, 10) == "Workspace." then
			table.insert(zones.plots, path)
		elseif name:lower():find("zone") then
			table.insert(zones.otherZoneModels, path)
		end
	end
end

local duplicates = {}
for _, dup in pairs(duplicateMap) do
	if dup.count > 1 then
		local classes = {}
		for c in pairs(dup.classes) do
			table.insert(classes, c)
		end
		table.sort(classes)
		table.insert(duplicates, {
			parent = dup.parent,
			name = dup.name,
			count = dup.count,
			classes = classes,
			legacy = string.find(dup.parent, "LegacyTemplate", 1, true) ~= nil,
		})
	end
end
table.sort(duplicates, function(a, b)
	if a.legacy ~= b.legacy then
		return not a.legacy
	end
	if a.count ~= b.count then
		return a.count > b.count
	end
	if a.parent ~= b.parent then
		return a.parent < b.parent
	end
	return a.name < b.name
end)

table.sort(scripts, function(a, b)
	if a.lines ~= b.lines then
		return a.lines > b.lines
	end
	return a.path < b.path
end)

table.sort(screenGuis)
table.sort(remoteEvents)
table.sort(remoteFunctions)
table.sort(zones.gates)
table.sort(zones.plots)
table.sort(zones.basePlots)
table.sort(zones.otherZoneModels)
table.sort(zeroLineScripts, function(a, b)
	return a.path < b.path
end)
table.sort(nanParts, function(a, b)
	return a.path < b.path
end)

local report = {
	place = placePath,
	bytes = #bytes,
	totalInstances = totalInstances,
	classCounts = classCounts,
	totalParts = totalParts,
	partsByClass = partsByClass,
	scripts = {
		total = #scripts,
		byClass = scriptByClass,
		top = { table.unpack(scripts, 1, math.min(15, #scripts)) },
	},
	zeroLineScripts = zeroLineScripts,
	gui = {
		screenGuis = screenGuis,
		objectCount = guiObjectCount,
		byClass = guiByClass,
	},
	remoteEvents = remoteEvents,
	remoteFunctions = remoteFunctions,
	zones = zones,
	duplicates = duplicates,
	nanParts = nanParts,
}

print(serde.encode("json", report, false))
