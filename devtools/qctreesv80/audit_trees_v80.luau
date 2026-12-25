--!strict
-- audit_trees_v80.luau: read-only audit of every tree, bush, rock, grass patch and planted prop in
-- Place1.rbxl (QC Trees & Nature V80, design pass). Nothing in this script writes the place.
--
-- Run from devtools/:
--   lune run qctreesv80/audit_trees_v80.luau                       -- print the audit
--   lune run qctreesv80/audit_trees_v80.luau --json qctreesv80/audit_v80.json
--   lune run qctreesv80/audit_trees_v80.luau --place ../Place1.rbxl
--
-- Sources (read-only):
--   1. Workspace.MapAdditions.Yard.Trees: 17 palms, 9 broadleaf trees, 14 bushes (plain Parts).
--   2. Runtime planted props: planter_p1..p6 from ZoneArtCatalog placements + ZoneDetailCatalog
--      repeatProps, plus static sizes from zoneprops/specs/planter_pN.json and zoneprops/MODELS.md.
--   3. Adjacent nature-like props: Yard.Floor.YardFloor (hub_lawn texture), Yard.Hills (8 balls),
--      Yard.Props.Deco rubble and Terrain Zone_pN_Rubble* (no named rocks or grass patches exist).
--
-- Triangle counts are Roblox Part primitive counts: Block 12, Wedge 10, CornerWedge 10,
-- Cylinder 96, Ball 432 (devforum BasePart geometry list: Block 12, Cylinder 96, Sphere 432).
-- Mesh props use the tris recorded in zoneprops/MODELS.md.
-- R15 reference body: 5.4572 studs tall, shoulder / torso width 2.0 studs (docs/SCALE_V80.md).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3
local R15_HEIGHT = 5.4572
local R15_WIDTH = 2.0

local placePath = "../Place1.rbxl"
local jsonOut: string? = nil
local args = process.args
local i = 1
while i <= #args do
	local a = args[i]
	if a == "--place" then
		i += 1
		placePath = args[i] or error("--place needs a path")
	elseif a == "--json" then
		i += 1
		jsonOut = args[i] or error("--json needs a path")
	end
	i += 1
end

local TRIS_BY_SHAPE: { [string]: number } = {
	Block = 12,
	Wedge = 10,
	CornerWedge = 10,
	Cylinder = 96,
	Ball = 432,
}

local function shapeOf(part: any): string
	if part.ClassName == "Part" then
		local s = tostring(part.Shape)
		return string.gsub(s, "Enum.PartType.", "")
	elseif part.ClassName == "WedgePart" then
		return "Wedge"
	elseif part.ClassName == "CornerWedgePart" then
		return "CornerWedge"
	end
	return "Block"
end

local function materialOf(part: any): string
	return string.gsub(tostring(part.Material), "Enum.Material.", "")
end

local function hex(c: any): string
	return string.format(
		"%02X%02X%02X",
		math.floor(math.max(0, math.min(255, c.R * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.G * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.B * 255 + 0.5)))
	)
end

type Box = { minX: number, minY: number, minY2: number, minZ: number, maxX: number, maxY: number, maxZ: number }
local function newBox(): Box
	return { minX = 1e9, minY = 1e9, minY2 = 1e9, minZ = 1e9, maxX = -1e9, maxY = -1e9, maxZ = -1e9 }
end
local function addPoint(box: Box, p: any)
	box.minX = math.min(box.minX, p.X)
	box.maxX = math.max(box.maxX, p.X)
	box.minY = math.min(box.minY, p.Y)
	box.maxY = math.max(box.maxY, p.Y)
	box.minZ = math.min(box.minZ, p.Z)
	box.maxZ = math.max(box.maxZ, p.Z)
end
local function addPart(box: Box, part: any)
	local cf = part.CFrame
	local size = part.Size
	for _, sx in ipairs({ -0.5, 0.5 }) do
		for _, sy in ipairs({ -0.5, 0.5 }) do
			for _, sz in ipairs({ -0.5, 0.5 }) do
				local v = Vector3.new(sx * size.X, sy * size.Y, sz * size.Z)
				local ok, world = pcall(function()
					return cf:PointToWorldSpace(v)
				end)
				addPoint(box, if ok then world else cf.Position + cf:VectorToWorldSpace(v))
			end
		end
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
if root == nil then
	error("Workspace.MapAdditions missing in " .. placePath)
end
local yard = root:FindFirstChild("Yard")
local treesFolder = if yard ~= nil then yard:FindFirstChild("Trees") else nil
if treesFolder == nil then
	error("Workspace.MapAdditions.Yard.Trees missing in " .. placePath)
end

-- ---------------------------------------------------------------------------- 1. Yard.Trees
type PartRow = {
	name: string,
	className: string,
	shape: string,
	size: { number },
	pos: { number },
	colour: string,
	material: string,
	transparency: number,
	collide: boolean,
	tris: number,
}
type UnitRow = {
	key: string, -- Palm_1, Tree_18, Bush_27
	family: string, -- palm | broadleaf | bush
	parts: { PartRow },
	partCount: number,
	tris: number,
	w: number,
	h: number,
	d: number,
	minY: number,
	topY: number,
	centreX: number,
	centreZ: number,
	heightRatio: number,
	widthRatio: number,
	materials: { string },
	colours: { string },
	shapes: { [string]: number },
	read: string,
}

local groups: { [string]: { any } } = {}
local order: { string } = {}
for _, child in ipairs(treesFolder:GetChildren()) do
	if child:IsA("BasePart") then
		local name = child.Name
		local key: string? = nil
		if string.sub(name, 1, 5) == "Bush_" then
			key = "Bush_" .. (string.match(name, "^Bush_([%d]+)_[%d]+$") or "?")
		elseif string.sub(name, 1, 4) == "Palm" then
			key = "Palm_" .. (string.match(name, "^Palm%a+_([%d]+)") or "?")
		elseif string.sub(name, 1, 9) == "TreeTrunk" or string.sub(name, 1, 9) == "TreeCrown" then
			key = "Tree_" .. (string.match(name, "^Tree%a+_([%d]+)") or "?")
		end
		if key ~= nil then
			if groups[key] == nil then
				groups[key] = {}
				table.insert(order, key)
			end
			table.insert(groups[key], child)
		end
	end
end
table.sort(order, function(a: string, b: string): boolean
	local pa, na = string.match(a, "^(%a+)_(%d+)$")
	local pb, nb = string.match(b, "^(%a+)_(%d+)$")
	if pa ~= pb then
		return tostring(pa) < tostring(pb)
	end
	return tonumber(na) < tonumber(nb)
end)

local units: { UnitRow } = {}
local yardParts, yardTris = 0, 0
for _, key in ipairs(order) do
	local parts = groups[key]
	local family = string.match(key, "^(%a+)_") or "?"
	local box = newBox()
	local rows: { PartRow } = {}
	local tris = 0
	local mats: { [string]: boolean } = {}
	local cols: { [string]: boolean } = {}
	local shapes: { [string]: number } = {}
	for _, part in ipairs(parts) do
		addPart(box, part)
		local shape = shapeOf(part)
		local t = TRIS_BY_SHAPE[shape] or 12
		tris += t
		mats[materialOf(part)] = true
		cols[hex(part.Color)] = true
		shapes[shape] = (shapes[shape] or 0) + 1
		table.insert(rows, {
			name = part.Name,
			className = part.ClassName,
			shape = shape,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			pos = { part.CFrame.Position.X, part.CFrame.Position.Y, part.CFrame.Position.Z },
			colour = hex(part.Color),
			material = materialOf(part),
			transparency = part.Transparency,
			collide = part.CanCollide,
			tris = t,
		})
	end
	table.sort(rows, function(a, b)
		return a.name < b.name
	end)
	local w = box.maxX - box.minX
	local h = box.maxY - box.minY
	local d = box.maxZ - box.minZ
	local matList, colList = {}, {}
	for m in pairs(mats) do
		table.insert(matList, m)
	end
	for c in pairs(cols) do
		table.insert(colList, c)
	end
	table.sort(matList)
	table.sort(colList)
	local read = ""
	if family == "Palm" then
		read = string.format(
			"%.2f x R15 tall; 6 flat leaf slabs + 3 nut balls on a 1.8-wide cylinder; reads as a toy palm, not a tree",
			h / R15_HEIGHT
		)
	elseif family == "Tree" then
		read = string.format(
			"%.2f x R15 tall; 3 solid spheres (each 0.62/0.42/0.40 x height) on a straight cylinder; reads as a lollipop / balloon tree",
			h / R15_HEIGHT
		)
	else
		read = string.format(
			"%.2f x R15 tall, %.2f x R15 wide; two overlapping spheres; reads as a low green blob a player steps over",
			h / R15_HEIGHT,
			w / R15_WIDTH
		)
	end
	table.insert(units, {
		key = key,
		family = family,
		parts = rows,
		partCount = #rows,
		tris = tris,
		w = w,
		h = h,
		d = d,
		minY = box.minY,
		topY = box.maxY,
		centreX = (box.minX + box.maxX) / 2,
		centreZ = (box.minZ + box.maxZ) / 2,
		heightRatio = h / R15_HEIGHT,
		widthRatio = w / R15_WIDTH,
		materials = matList,
		colours = colList,
		shapes = shapes,
		read = read,
	})
	yardParts += #rows
	yardTris += tris
end

local familyCount = { Palm = 0, Tree = 0, Bush = 0 }
local familyParts = { Palm = 0, Tree = 0, Bush = 0 }
local familyTris = { Palm = 0, Tree = 0, Bush = 0 }
for _, u in ipairs(units) do
	familyCount[u.family] = (familyCount[u.family] or 0) + 1
	familyParts[u.family] = (familyParts[u.family] or 0) + u.partCount
	familyTris[u.family] = (familyTris[u.family] or 0) + u.tris
end

-- ---------------------------------------------------------------------------- 2. Planted props (runtime zone planters)
-- Sizes and triangles come from the uploaded mesh specs (zoneprops/specs + zoneprops/MODELS.md).
local PLANTERS: { [string]: { tris: number, parts: number, w: number, h: number, d: number } } = {
	planter_p1 = { tris = 532, parts = 6, w = 2.44, h = 2.57, d = 2.44 },
	planter_p2 = { tris = 532, parts = 6, w = 2.44, h = 2.57, d = 2.44 },
	planter_p3 = { tris = 532, parts = 6, w = 2.44, h = 2.57, d = 2.44 },
	planter_p4 = { tris = 532, parts = 6, w = 2.44, h = 2.57, d = 2.44 },
	planter_p5 = { tris = 532, parts = 6, w = 2.44, h = 2.57, d = 2.44 },
	planter_p6 = { tris = 532, parts = 6, w = 2.44, h = 2.57, d = 2.44 },
}
local zoneArt = game:GetService("ReplicatedStorage"):FindFirstChild("ZoneArtCatalog")
local zoneDetail = game:GetService("ReplicatedStorage"):FindFirstChild("ZoneDetailCatalog")
if zoneArt == nil or zoneDetail == nil then
	error("ReplicatedStorage.ZoneArtCatalog / ZoneDetailCatalog missing in " .. placePath)
end
local luau = require("@lune/luau")
local zoneArtCatalog = luau.load((zoneArt :: any).Source, { debugName = "ZoneArtCatalog" })()
local zoneDetailCatalog = luau.load((zoneDetail :: any).Source, { debugName = "ZoneDetailCatalog" })()
local placements: { [string]: { number } } = {}
for _, p in ipairs(zoneArtCatalog.placements()) do
	local key = tostring(p.key)
	if PLANTERS[key] ~= nil then
		placements[key] = placements[key] or {}
		table.insert(placements[key], { p.x, p.y, p.z, p.yaw })
	end
end
for _, zone in ipairs(zoneDetailCatalog.ZoneList or {}) do
	for _, r in ipairs(zone.repeatProps or {}) do
		local key = tostring(r.model or r.key)
		if PLANTERS[key] ~= nil then
			placements[key] = placements[key] or {}
			table.insert(placements[key], { r.x, r.y, r.z, r.yaw or 0 })
		end
	end
end

type PlanterRow = {
	key: string,
	tris: number,
	parts: number,
	w: number,
	h: number,
	d: number,
	heightRatio: number,
	placements: number,
	positions: { { number } },
	material: string,
	texture: string,
	read: string,
}
local planterRows: { PlanterRow } = {}
local planterPlacements, planterTris = 0, 0
for _, zid in ipairs({ "p1", "p2", "p3", "p4", "p5", "p6" }) do
	local key = "planter_" .. zid
	local spec = PLANTERS[key]
	local pos = placements[key] or {}
	planterPlacements += #pos
	planterTris += spec.tris * #pos
	table.insert(planterRows, {
		key = key,
		tris = spec.tris,
		parts = spec.parts,
		w = spec.w,
		h = spec.h,
		d = spec.d,
		heightRatio = spec.h / R15_HEIGHT,
		placements = #pos,
		positions = pos,
		material = "mesh (zone palette; 6 MeshParts, 532 tris)",
		texture = "none (vertex/palette colours)",
		read = string.format(
			"%.2f x R15 tall; a 2.44-stud box planter with a 3-sphere 8-sided shrub and 5 six-sided flowers; reads as a small flower pot beside a player, but it is the only planted prop in the zones",
			spec.h / R15_HEIGHT
		),
	})
end

-- ---------------------------------------------------------------------------- 3. Adjacent nature-like props
type AdjacentRow = { path: string, parts: number, tris: number, size: { number }, material: string, note: string }
local adjacent: { AdjacentRow } = {}

local function addPartsRow(path: string, parts: { any }, note: string)
	local box = newBox()
	local n, t = 0, 0
	local mats: { [string]: boolean } = {}
	for _, d in ipairs(parts) do
		if d:IsA("BasePart") then
			addPart(box, d)
			n += 1
			t += TRIS_BY_SHAPE[shapeOf(d)] or 12
			mats[materialOf(d)] = true
		end
	end
	local ml = {}
	for m in pairs(mats) do
		table.insert(ml, m)
	end
	table.sort(ml)
	table.insert(adjacent, {
		path = path,
		parts = n,
		tris = t,
		size = { box.maxX - box.minX, box.maxY - box.minY, box.maxZ - box.minZ },
		material = table.concat(ml, ","),
		note = note,
	})
end

local function addFolderRow(path: string, folder: any, note: string, filter: ((any) -> boolean)?)
	if folder == nil then
		return
	end
	local list = {}
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") and (filter == nil or filter(d)) then
			table.insert(list, d)
		end
	end
	addPartsRow(path, list, note)
end

local floor = if yard ~= nil then yard:FindFirstChild("Floor") else nil
if floor ~= nil then
	local p = floor:FindFirstChild("YardFloor")
	if p ~= nil then
		addPartsRow("Workspace.MapAdditions.Yard.Floor.YardFloor", { p }, "lawn plane (hub_lawn 32-stud tile); the only grass-looking surface, 0 geometry")
	end
end
addFolderRow("Workspace.MapAdditions.Yard.Hills", if yard ~= nil then yard:FindFirstChild("Hills") else nil, "8 half-buried Ball parts as rolling hills (432 tris each)")
local props = if yard ~= nil then yard:FindFirstChild("Props") else nil
addFolderRow("Workspace.MapAdditions.Yard.Props.Deco (Rubble*)", if props ~= nil then props:FindFirstChild("Deco") else nil, "rubble boxes around the yard props: the closest thing to rocks", function(d)
	return string.sub(d.Name, 1, 6) == "Rubble"
end)
for zi = 1, 6 do
	local tz = root:FindFirstChild("Terrain")
	local zf = if tz ~= nil then tz:FindFirstChild("Zone_p" .. zi) else nil
	addFolderRow("Workspace.MapAdditions.Terrain.Zone_p" .. zi .. " (Rubble*)", zf, "terrain rubble chunks + Neon shards", function(d)
		return string.find(d.Name, "_Rubble", 1, true) ~= nil
	end)
end

-- ---------------------------------------------------------------------------- 4. Keyword sweep (rocks, grass, flowers, etc.)
local KEYWORDS = {
	"Rock", "Stone", "Boulder", "Pebble", "Grass", "Flower", "Shrub", "Hedge", "Leaf", "Leaves",
	"Fern", "Reed", "Cactus", "Stump", "Log", "Vine", "Moss", "Sapling", "Canopy", "Tree", "Bush", "Palm", "Plant",
}
local keywordHits: { [string]: number } = {}
local keywordExamples: { [string]: string } = {}
for _, d in ipairs(ws:GetDescendants()) do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
		for _, k in ipairs(KEYWORDS) do
			if string.find(d.Name, k, 1, true) ~= nil then
				keywordHits[k] = (keywordHits[k] or 0) + 1
				local cur: any = d
				local segs = {}
				while cur ~= nil and cur.Parent ~= nil and cur.Parent.ClassName ~= "Workspace" do
					table.insert(segs, 1, cur.Parent.Name)
					cur = cur.Parent
				end
				keywordExamples[k] = keywordExamples[k] or table.concat(segs, ".")
				break
			end
		end
	end
end

-- ---------------------------------------------------------------------------- Report
print("QC TREES V80 AUDIT  place=" .. placePath)
print(string.format("R15 reference: height %.4f studs, shoulder width %.1f studs", R15_HEIGHT, R15_WIDTH))
print("")
print("1. YARD.TREES (saved Workspace parts)")
print(string.format("   %-10s %-8s %6s %9s %6s %6s %6s %7s  %s", "key", "family", "parts", "tris", "W", "H", "D", "H/R15", "materials / colours"))
for _, u in ipairs(units) do
	print(string.format(
		"   %-10s %-8s %6d %9d %6.2f %6.2f %6.2f %7.2f  %s / %s",
		u.key,
		u.family,
		u.partCount,
		u.tris,
		u.w,
		u.h,
		u.d,
		u.heightRatio,
		table.concat(u.materials, ","),
		table.concat(u.colours, ",")
	))
end
print(string.format(
	"   TOTALS: palms %d (%d parts, %d tris), broadleaf %d (%d parts, %d tris), bushes %d (%d parts, %d tris) -> %d parts, %d tris",
	familyCount.Palm,
	familyParts.Palm,
	familyTris.Palm,
	familyCount.Tree,
	familyParts.Tree,
	familyTris.Tree,
	familyCount.Bush,
	familyParts.Bush,
	familyTris.Bush,
	yardParts,
	yardTris
))
print("")
print("2. PLANTED PROPS (runtime zone planters, uploaded mesh models)")
for _, p in ipairs(planterRows) do
	print(string.format(
		"   %-10s parts=%d tris=%d  %.2f x %.2f x %.2f  H/R15=%.2f  placements=%d",
		p.key,
		p.parts,
		p.tris,
		p.w,
		p.h,
		p.d,
		p.heightRatio,
		p.placements
	))
end
print(string.format("   TOTALS: %d placements, %d tris (unique variants 6)", planterPlacements, planterTris))
print("")
print("3. ADJACENT NATURE-LIKE PROPS")
for _, a in ipairs(adjacent) do
	print(string.format("   %-58s parts=%3d tris=%6d  %.2f x %.2f x %.2f  %s  (%s)", a.path, a.parts, a.tris, a.size[1], a.size[2], a.size[3], a.material, a.note))
end
print("")
print("4. KEYWORD SWEEP over every Workspace BasePart")
local kws = {}
for k in pairs(keywordHits) do
	table.insert(kws, k)
end
table.sort(kws)
for _, k in ipairs(kws) do
	print(string.format("   %-8s %4d  (first parent: %s)", k, keywordHits[k], keywordExamples[k]))
end
for _, k in ipairs({ "Rock", "Stone", "Boulder", "Pebble", "Grass", "Flower", "Shrub", "Hedge", "Fern", "Reed", "Cactus", "Stump", "Vine", "Moss", "Sapling" }) do
	if keywordHits[k] == nil then
		print(string.format("   %-8s    0  (none in the place)", k))
	end
end

if jsonOut then
	fs.writeFile(jsonOut, serde.encode("json", {
		place = placePath,
		r15 = { height = R15_HEIGHT, shoulderWidth = R15_WIDTH },
		triRule = TRIS_BY_SHAPE,
		yardTrees = {
			units = units,
			totals = {
				palms = familyCount.Palm,
				broadleaf = familyCount.Tree,
				bushes = familyCount.Bush,
				parts = yardParts,
				tris = yardTris,
				palmParts = familyParts.Palm,
				palmTris = familyTris.Palm,
				treeParts = familyParts.Tree,
				treeTris = familyTris.Tree,
				bushParts = familyParts.Bush,
				bushTris = familyTris.Bush,
			},
		},
		plantedProps = { rows = planterRows, placements = planterPlacements, tris = planterTris },
		adjacent = adjacent,
		keywordSweep = keywordHits,
	}, true))
	print("")
	print("wrote " .. jsonOut)
end
