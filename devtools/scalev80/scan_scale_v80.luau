--!strict
-- scan_scale_v80.luau: read-only scale scan of Place1.rbxl (0.82.0 model scale pass, SCALE_V80).
--
-- Run from devtools/:
--   lune run scalev80/scan_scale_v80.luau                    -- print the report
--   lune run scalev80/scan_scale_v80.luau --place <path>     -- other place file
--   lune run scalev80/scan_scale_v80.luau --json out.json    -- also write the rows as JSON
--   lune run scalev80/scan_scale_v80.luau --runtime          -- include ServerStorage templates (default on)
--
-- It lists every model and visual group in Workspace with its bounding box in studs (exact AABB
-- from the part CFrames), the runtime zone art (ZoneArtCatalog / ZoneDetailCatalog, loaded from the
-- uploaded assets at server start; the Workspace anchors are empty), the ServerStorage prop and
-- helper modules, the 55 unit rigs and the 6 guardian rigs.
--
-- Flags (thresholds from the owner brief):
--   SHORT  height under 2.0 studs and not a ground layer: too small for a player to see or use
--   THIN   any direction under 0.8 studs (flat pads and rings are marked GROUND / FLAT)
--   GROUND floor, path, ring, pad or base layer (never a scale target)
-- Units (standard R15 + accessories) and guardians are reported and never flagged for size.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3

local placePath = "../Place1.rbxl"
local jsonOut: string? = nil
local args = process.args
local i = 1
while i <= #args do
	local arg = args[i]
	if arg == "--place" then
		i += 1
		placePath = args[i] or error("--place needs a path")
	elseif arg == "--json" then
		i += 1
		jsonOut = args[i] or error("--json needs a path")
	elseif string.sub(arg, 1, 2) ~= "--" then
		placePath = arg
	end
	i += 1
end

type Box = { minX: number, minY: number, minZ: number, maxX: number, maxY: number, maxZ: number }

local function newBox(): Box
	return { minX = 1e9, minY = 1e9, minZ = 1e9, maxX = -1e9, maxY = -1e9, maxZ = -1e9 }
end

local function addPoint(box: Box, p: any)
	box.minX = math.min(box.minX, p.X)
	box.maxX = math.max(box.maxX, p.X)
	box.minY = math.min(box.minY, p.Y)
	box.maxY = math.max(box.maxY, p.Y)
	box.minZ = math.min(box.minZ, p.Z)
	box.maxZ = math.max(box.maxZ, p.Z)
end

local function corner(cf: any, x: number, y: number, z: number): any
	local v = Vector3.new(x, y, z)
	local ok, world = pcall(function()
		return cf:PointToWorldSpace(v)
	end)
	if ok then
		return world
	end
	return cf.Position + cf:VectorToWorldSpace(v)
end

local function addPart(box: Box, part: any): boolean
	local okCf, cf = pcall(function()
		return part.CFrame
	end)
	local okSize, size = pcall(function()
		return part.Size
	end)
	if not (okCf and okSize) or typeof(cf) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return false
	end
	for _, sx in ipairs({ -0.5, 0.5 }) do
		for _, sy in ipairs({ -0.5, 0.5 }) do
			for _, sz in ipairs({ -0.5, 0.5 }) do
				addPoint(box, corner(cf, sx * size.X, sy * size.Y, sz * size.Z))
			end
		end
	end
	return true
end

type Row = {
	kind: string, -- "workspace" | "runtime" | "template" | "unit" | "guardian"
	path: string,
	parts: number,
	w: number,
	h: number,
	d: number,
	minY: number,
	flags: { string },
	note: string,
	where: string,
}

local rows: { Row } = {}

local function classifyGroundLayer(box: Box): boolean
	local h = box.maxY - box.minY
	return h < 0.7 and box.maxY < 17.2
end

local function looksLikeGround(path: string): boolean
	if string.find(path, "%.Floor$") or string.find(path, "%.Floor%.") then
		return true
	end
	if string.find(path, "%.Paths$") or string.find(path, "%.Paths%.") then
		return true
	end
	if string.find(path, "%.Hills$") then
		return true
	end
	if string.find(path, "Pave") or string.find(path, "Border") or string.find(path, "Baseplate") then
		return true
	end
	if string.find(path, "%.ZoneDeco_p") or string.find(path, "%.Treatment$") or string.find(path, "%.Treatment%.") then
		return true
	end
	return false
end

local function addRow(kind: string, path: string, parts: number, box: Box, where: string, note: string)
	local w = box.maxX - box.minX
	local h = box.maxY - box.minY
	local d = box.maxZ - box.minZ
	local flags: { string } = {}
	local ground = kind == "workspace" and (classifyGroundLayer(box) or looksLikeGround(path))
	local flatThin = math.min(w, h, d) < 0.8 and h < 0.6 and math.max(w, d) >= 2.0
	if kind == "workspace" or kind == "runtime" or kind == "template" then
		if ground then
			table.insert(flags, "GROUND")
		else
			if h < 2.0 then
				table.insert(flags, "SHORT")
			end
			if math.min(w, h, d) < 0.8 then
				table.insert(flags, "THIN")
				if flatThin then
					table.insert(flags, "FLAT")
				end
			end
		end
	end
	table.insert(rows, {
		kind = kind,
		path = path,
		parts = parts,
		w = w,
		h = h,
		d = d,
		minY = box.minY,
		flags = flags,
		note = note,
		where = where,
	})
end

local function addPartsUnit(kind: string, path: string, parts: { any }, where: string, note: string)
	local box = newBox()
	local n = 0
	for _, part in ipairs(parts) do
		if addPart(box, part) then
			n += 1
		end
	end
	if n > 0 then
		addRow(kind, path, n, box, where, note)
	end
end

-- ===== 1. Workspace visual units =====
local game = roblox.deserializePlace(fs.readFile(placePath))
local workspace = game:GetService("Workspace")
local SKIP_ROOTS = { steal_an_egg = true, Camera = true }

local function walk(inst: any, path: string, depth: number)
	local directParts: { any } = {}
	local containers: { any } = {}
	for _, child in ipairs(inst:GetChildren()) do
		if child:IsA("BasePart") then
			table.insert(directParts, child)
		elseif child:IsA("Model") or child.ClassName == "Folder" or child.ClassName == "Workspace" then
			table.insert(containers, child)
		end
	end
	if #directParts > 0 and depth > 0 then
		if inst.Name == "Trees" then
			-- Yard.Trees: palms (Palm*), broadleaf trees (Tree*) and bushes (Bush*); group by trailing index.
			local groups: { [string]: { any } } = {}
			local notes: { [string]: string } = {}
			for _, part in ipairs(directParts) do
				local name = part.Name
				local n = string.match(name, "_([%d]+)_[%d]+$") or string.match(name, "_([%d]+)$")
				if n then
					local prefix, note
					if string.sub(name, 1, 5) == "Bush_" then
						prefix, note = "Bush_", "bush (decor, 2 balls)"
					elseif string.sub(name, 1, 4) == "Tree" then
						prefix, note = "Tree_", "broadleaf tree (trunk + 3 crown balls)"
					else
						prefix, note = "Palm_", "palm tree (trunk, crown, 6 leaves, 3 nuts)"
					end
					local key = prefix .. n
					groups[key] = groups[key] or {}
					table.insert(groups[key], part)
					notes[key] = note
				end
			end
			local names: { string } = {}
			for key in pairs(groups) do
				table.insert(names, key)
			end
			table.sort(names)
			for _, key in ipairs(names) do
				addPartsUnit("workspace", path .. "." .. key, groups[key], "Workspace", notes[key])
			end
		else
			addPartsUnit("workspace", path, directParts, "Workspace", "folder group")
		end
	end
	for _, child in ipairs(containers) do
		local ok, err = pcall(function()
			walk(child, path .. "." .. child.Name, depth + 1)
		end)
		if not ok then
			-- e.g. Terrain: not a part container
			local _ = err
		end
	end
end

for _, child in ipairs(workspace:GetChildren()) do
	if not SKIP_ROOTS[child.Name] and child.Name ~= "Terrain" then
		if child:IsA("BasePart") then
			addPartsUnit("workspace", "Workspace." .. child.Name, { child }, "Workspace", "loose part")
		elseif child:IsA("Model") or child.ClassName == "Folder" then
			walk(child, "Workspace." .. child.Name, 1)
		end
	end
end
-- Baseplate model: one ground row.
do
	local egg = workspace:FindFirstChild("steal_an_egg")
	if egg then
		local parts: { any } = {}
		for _, d in ipairs(egg:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
		addPartsUnit("workspace", "Workspace.steal_an_egg", parts, "Workspace", "baseplate + base ground")
	end
end

-- ===== 2. Module helpers (ServerStorage templates) =====
local serverStorage = game:GetService("ServerStorage")
local replicatedStorage = game:GetService("ReplicatedStorage")

local function tableAfter(src: string, marker: string): string
	local startIdx = string.find(src, marker, 1, true)
	if not startIdx then
		error("table marker not found: " .. marker)
	end
	local open = string.find(src, "{", startIdx, true) :: number
	local depth = 0
	local k = open
	local inStr = false
	while k <= #src do
		local c = string.sub(src, k, k)
		if inStr then
			if c == '"' then
				inStr = false
			end
		elseif c == '"' then
			inStr = true
		elseif c == "{" then
			depth += 1
		elseif c == "}" then
			depth -= 1
			if depth == 0 then
				break
			end
		end
		k += 1
	end
	return string.sub(src, open, k)
end

local function moduleTable(module: any, key: string): any
	local src = module.Source
	if key == "parts" or key == "rig" then
		return luau.load("return " .. tableAfter(src, "\n\t" .. key .. " = {"), { debugName = module.Name })()
	end
	local owner = if key == "accessories" then "local UNIT = " else "local PACK = "
	local tbl = luau.load("return " .. tableAfter(src, owner), { debugName = module.Name })()
	return tbl[key]
end

local function partsBox(parts: { any }): Box
	local box = newBox()
	for _, p in ipairs(parts) do
		addPoint(box, Vector3.new(p.center[1] - p.size[1] / 2, p.center[2] - p.size[2] / 2, p.center[3] - p.size[3] / 2))
		addPoint(box, Vector3.new(p.center[1] + p.size[1] / 2, p.center[2] + p.size[2] / 2, p.center[3] + p.size[3] / 2))
	end
	return box
end

-- Prop modules from PropManifest + buried pack modules from GuardianManifest.
local propManifest = luau.load(serverStorage:FindFirstChild("PropManifest").Source, { debugName = "PropManifest" })()
local guardianManifest = luau.load(serverStorage:FindFirstChild("GuardianManifest").Source, { debugName = "GuardianManifest" })()

local function describePack(moduleName: string, label: string, where: string)
	local module = serverStorage:FindFirstChild(moduleName)
	if not module or not module:IsA("ModuleScript") then
		table.insert(rows, { kind = "template", path = moduleName, parts = 0, w = 0, h = 0, d = 0, minY = 0, flags = {}, note = "MISSING module", where = where })
		return
	end
	local parts = moduleTable(module, "parts")
	local box = partsBox(parts)
	addRow("template", string.format("%s (ServerStorage.%s)", label, moduleName), #parts, box, where, "runtime prop module parts table (feet y = " .. string.format("%.2f", box.minY) .. ")")
end

for _, key in ipairs({ "treadmill", "rebirth_altar", "upgrade_board", "lamp_post", "manhwa_stall" }) do
	local entry = propManifest.props[key]
	if entry and entry.modelAssetId then
		describePack("Pack_" .. tostring(entry.modelAssetId), key, "PropServer runtime prop")
	end
end

local function describeUnit(moduleName: string, label: string, where: string, kind: string)
	local module = serverStorage:FindFirstChild(moduleName)
	if not module or not module:IsA("ModuleScript") then
		table.insert(rows, { kind = kind, path = label, parts = 0, w = 0, h = 0, d = 0, minY = 0, flags = {}, note = "MISSING module " .. moduleName, where = where })
		return
	end
	local src = module.Source
	local rig = moduleTable(module, "rig")
	local box = partsBox(rig)
	local head: any = nil
	for _, p in ipairs(rig) do
		if p.name == "Head" then
			head = p
		end
	end
	local headTxt = if head then string.format("head %.3f x %.3f x %.3f", head.size[1], head.size[2], head.size[3]) else "no Head part"
	local accCount = select(2, string.gsub(src, "\n\t{ name = \"Acc_", ""))
	table.insert(rows, {
		kind = kind,
		path = label,
		parts = #rig + accCount,
		w = box.maxX - box.minX,
		h = box.maxY - box.minY,
		d = box.maxZ - box.minZ,
		minY = box.minY,
		flags = {},
		note = string.format("%d rig parts + %d accessories, %s, feet y = %.4f", #rig, accCount, headTxt, box.minY),
		where = where,
	})
end

-- Helpers (3): the Unit_ modules listed in propManifest.helpers (key helper_intern ...).
if propManifest.helpers then
	for _, key in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
		local entry = propManifest.helpers[key]
		if entry and entry.modelAssetId then
			describeUnit("Unit_" .. tostring(entry.modelAssetId), key, "PropServer helper stand", "template")
		end
	end
end

-- 55 units + 6 guardians (main R15 models from the manifests).
local unitManifest = luau.load(serverStorage:FindFirstChild("UnitManifest").Source, { debugName = "UnitManifest" })()
local unitIds: { string } = {}
for cardId in pairs(unitManifest) do
	table.insert(unitIds, cardId)
end
table.sort(unitIds)
for _, cardId in ipairs(unitIds) do
	local entry = unitManifest[cardId]
	describeUnit("Unit_" .. tostring(entry.modelAssetId), "unit " .. cardId, "UnitCatalog (Standard R15)", "unit")
end
for _, packId in ipairs({ "p1", "p2", "p3", "p4", "p5", "p6" }) do
	local entry = guardianManifest[packId]
	if entry then
		if entry.guardian and entry.guardian.modelAssetId then
			describeUnit("Guardian_" .. tostring(entry.guardian.modelAssetId), "guardian " .. packId .. " " .. tostring(entry.name or ""), "GuardianCatalog (R15 + accessories)", "guardian")
		elseif entry.modelAssetId then
			describeUnit("Guardian_" .. tostring(entry.modelAssetId), "guardian " .. packId .. " " .. tostring(entry.name or ""), "GuardianCatalog (R15 + accessories)", "guardian")
		end
		local pack = entry.pack
		if pack and pack.modelAssetId then
			describePack("Pack_" .. tostring(pack.modelAssetId), "buried pack " .. packId, "GuardianCatalog buried card pack")
		end
	end
end

-- ===== 3. Runtime zone art from the catalogs (specs sizeStuds) =====
local function readJson(path: string): any
	return serde.decode("json", fs.readFile(path))
end

local zoneArtCatalog = luau.load(replicatedStorage:FindFirstChild("ZoneArtCatalog").Source, { debugName = "ZoneArtCatalog" })()
local zoneDetailCatalog = luau.load(replicatedStorage:FindFirstChild("ZoneDetailCatalog").Source, { debugName = "ZoneDetailCatalog" })()

type SpecInfo = { count: number, w: number, h: number, d: number, note: string }
local specs: { [string]: SpecInfo } = {}
local specOrder: { string } = {}

local function addPlacement(specId: string, note: string)
	local info = specs[specId]
	if not info then
		local w, h, d
		local ok
		if string.match(specId, "^landmark_p[1-6]$") then
			ok, w, h, d = pcall(function()
				local sc = readJson("../landmarks/specs/" .. string.sub(specId, 10) .. ".json").sizeStuds
				return sc.width, sc.height, sc.depth
			end)
		elseif specId == "lamp_post" then
			ok, w, h, d = pcall(function()
				local sc = readJson("../propkit/specs/lamp_post.json").sizeStuds
				return sc.width, sc.height, sc.depth
			end)
		else
			ok, w, h, d = pcall(function()
				local sc = readJson("../zoneprops/specs/" .. specId .. ".json").sizeStuds
				return sc.width, sc.height, sc.depth
			end)
		end
		if not ok then
			info = { count = 0, w = 0, h = 0, d = 0, note = "spec missing" }
		else
			info = { count = 0, w = w, h = h, d = d, note = note }
		end
		specs[specId] = info
		table.insert(specOrder, specId)
	end
	info.count += 1
end

for _, entry in ipairs(zoneArtCatalog.placements()) do
	addPlacement(tostring(entry.key), "ZoneArtCatalog")
end
for _, zone in ipairs(zoneDetailCatalog.ZoneList or {}) do
	for _, entry in ipairs(zone.repeatProps or {}) do
		local key = tostring(entry.model or entry.key)
		addPlacement(key, "ZoneDetailCatalog")
	end
end
table.sort(specOrder)
for _, specId in ipairs(specOrder) do
	local info = specs[specId]
	table.insert(rows, {
		kind = "runtime",
		path = "zoneart:" .. specId,
		parts = 0,
		w = info.w,
		h = info.h,
		d = info.d,
		minY = 0,
		flags = {},
		note = string.format("%s, %d placement(s), spec sizeStuds", info.note, info.count),
		where = "ZoneArtServer runtime",
	})
end

-- ===== Flags for runtime rows (same thresholds) =====
for _, row in ipairs(rows) do
	if row.kind == "runtime" then
		if string.find(row.path, "safe_zone_emblem", 1, true) then
			table.insert(row.flags, "GROUND")
		else
			if row.h < 2.0 then
				table.insert(row.flags, "SHORT")
			end
			if math.min(row.w, row.h, row.d) < 0.8 then
				table.insert(row.flags, "THIN")
			end
		end
	end
end

-- ===== Report =====
local function fmtRow(row: Row): string
	local flags = if #row.flags > 0 then table.concat(row.flags, ",") else "-"
	return string.format(
		"%-9s %-7s %-6s %7.2f x %7.2f x %7.2f  %s  %s  %s",
		row.kind,
		flags,
		tostring(row.parts),
		row.w,
		row.h,
		row.d,
		row.path,
		if row.kind == "runtime" then "" else string.format("(y %.1f..%.1f)", row.minY, row.minY + row.h),
		row.note
	)
end

local function hasFlag(flags: { string }, flag: string): boolean
	for _, f in ipairs(flags) do
		if f == flag then
			return true
		end
	end
	return false
end

local function count(kind: string, flag: string?): number
	local n = 0
	for _, row in ipairs(rows) do
		if row.kind == kind and (flag == nil or hasFlag(row.flags, flag)) then
			n += 1
		end
	end
	return n
end

print("SCALE V80 SCAN  place=" .. placePath)
print(string.format("rows: workspace=%d runtime=%d templates=%d units=%d guardians=%d", count("workspace"), count("runtime"), count("template"), count("unit"), count("guardian")))
print(
	string.format(
		"flags: workspace SHORT=%d THIN=%d GROUND=%d | runtime SHORT=%d THIN=%d",
		count("workspace", "SHORT"),
		count("workspace", "THIN"),
		count("workspace", "GROUND"),
		count("runtime", "SHORT"),
		count("runtime", "THIN")
	)
)
print("")
for _, kind in ipairs({ "workspace", "runtime", "template" }) do
	print("===== " .. string.upper(kind) .. " =====")
	local list: { Row } = {}
	for _, row in ipairs(rows) do
		if row.kind == kind then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a, b)
		if a.h ~= b.h then
			return a.h < b.h
		end
		return a.path < b.path
	end)
	for _, row in ipairs(list) do
		print(fmtRow(row))
	end
	print("")
end
print("===== UNITS (55, Standard R15 + accessories; kept) =====")
for _, row in ipairs(rows) do
	if row.kind == "unit" then
		print(fmtRow(row))
	end
end
print("")
print("===== GUARDIANS (6, R15 + accessories; kept) =====")
for _, row in ipairs(rows) do
	if row.kind == "guardian" then
		print(fmtRow(row))
	end
end

if jsonOut then
	fs.writeFile(jsonOut, serde.encode("json", { place = placePath, rows = rows }, true))
	print("")
	print("wrote " .. jsonOut)
end
