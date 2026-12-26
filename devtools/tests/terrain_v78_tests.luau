--!strict
-- terrain_v78_tests.luau: 0.78.0 Terrain Ground Pass checks for the saved place.
-- Run from devtools/ (after copying this file to devtools/tests/):
--   lune run tests/terrain_v78_tests.luau
--   lune run tests/terrain_v78_tests.luau ../Place1.rbxl                      -- explicit place
--   lune run tests/terrain_v78_tests.luau ../Place1.rbxl ../terrain_v78/textures/asset_ids.json
-- Also works from the repo root: lune run terrain_v78/terrain_v78_tests.luau
--
-- Covers:
--   * MapAdditions.Terrain: 6 zone folders, 20 Block Parts per zone (120), roles, attributes
--   * every terrain_spec.json part matches the place: size, position, colour, material, flags
--   * old ground parts removed (140), ZoneDetail Treatment keeps 4 wall panels + 1 light per zone
--   * ground heights unchanged (apron top 16.2, road top 16.22), accent border strips, curbs
--   * rubble ring around each buried pack, drains, puddles, manhole cover
--   * 17 textures: files under 200 KB, reserved names TerrainV78_*, uploaded ids approved,
--     Texture children on 60 terrain parts and 29 hub parts
--   * hub restyle (53 parts, no new parts, no moved parts)
--   * part budget: Workspace 1972 after PerfV81 (-163), V80 ZoneDress (+36), QCTreesV80 (-15), QCTreesS3 (+18), QcStationsV81S3 (-12) and QcPackV81 (-8), runtime 896, total 2868 / 3000; zone totals under 280
--   * ZoneDetailCatalog in the place matches terrain_v78/zonedetail/ZoneDetailCatalog.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local TV = "terrain_v78/"
local defaultPlace = "Place1.rbxl"
if fs.isFile("../terrain_v78/terrain_spec.json") then
	TV = "../terrain_v78/"
	defaultPlace = "../Place1.rbxl"
end
local placePath = defaultPlace
local idsPath = TV .. "textures/asset_ids.json"
local positional = 0
for _, a in ipairs(process.args) do
	if string.sub(a, 1, 2) ~= "--" then
		positional += 1
		if positional == 1 then
			placePath = a
		elseif positional == 2 then
			idsPath = a
		end
	end
end

local passed, failed = 0, 0
local failures: { string } = {}

local function check(cond: any, msg: string?)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: any, expected: number, eps: number, label: string?)
	if type(actual) ~= "number" or math.abs(actual - expected) > eps then
		error(string.format("%s: expected %.4f +- %.4f, got %s", label or "value", expected, eps, tostring(actual)), 2)
	end
end

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local ACCENTS = { p1 = "#FF8A2B", p2 = "#00D4FF", p3 = "#C8F53A", p4 = "#5B33D6", p5 = "#14C7B0", p6 = "#F0384B" }
local SECONDS = { p1 = "#FFD24A", p2 = "#F2F7FF", p3 = "#FF6A3D", p4 = "#E8C15A", p5 = "#FFC94A", p6 = "#8B4DFF" }
local GATE_Z = { p1 = 366, p2 = 166, p3 = -34, p4 = -234, p5 = -434, p6 = -634 }
local CX = -183.5
local ROLES_PER_ZONE = {
	base = 1, road = 1, path = 1, curb = 2, curb_glow = 2, border = 2,
	drain = 2, puddle = 2, manhole = 1, rubble = 4, rubble_shard = 2,
}
local ZONE_TOTAL_WITH_TERRAIN = { p1 = 194, p2 = 193, p3 = 202, p4 = 221, p5 = 225, p6 = 211 }
-- Guardian QC V81 stage 3 (0.107.0): nests rebuilt 10 -> 9 parts each (-1 per zone, -5 workspace parts net with the board).
local ZONE_DECO_AFTER = { p1 = 76, p2 = 67, p3 = 81, p4 = 76, p5 = 102, p6 = 76 }
local WORKSPACE_AFTER = 1967
local RUNTIME_PARTS = 896
local TOTAL_CAP = 3000
local MAX_TEXTURE_BYTES = 200 * 1024

local function hexOf(c: any): string
	local function b(v: number): number
		return math.floor(math.max(0, math.min(255, v * 255 + 0.5)))
	end
	return string.format("#%02X%02X%02X", b(c.R), b(c.G), b(c.B))
end

local function matOf(name: string): any
	local m = (roblox.Enum.Material :: any)[name]
	check(m ~= nil, "unknown material " .. tostring(name))
	return m
end

local function want(parent: any, name: string): any
	local c = parent:FindFirstChild(name)
	check(c ~= nil, "missing " .. parent:GetFullName() .. "." .. name)
	return c
end

if not fs.isFile(TV .. "terrain_spec.json") then
	error("missing " .. TV .. "terrain_spec.json (run from the repo root or from devtools/)")
end
local spec = serde.decode("json", fs.readFile(TV .. "terrain_spec.json"))
local idsDoc = serde.decode("json", fs.readFile(idsPath))
local game = roblox.deserializePlace(fs.readFile(placePath))
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapAdditions = want(Workspace, "MapAdditions")
local PERF_V81_NEST_CUT = if MapAdditions:GetAttribute("PerfV81") ~= nil then 5 else 0
local GUARDIAN_S3_CUT = if ReplicatedStorage:GetAttribute("QcGuardianV81S3") == "V81-QC-G3" then 1 else 0
local function resolve(path: string): any
	local node: any = game:GetService("Workspace")
	for seg in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(seg)
	end
	return node
end

local terrainRoot: any = MapAdditions:FindFirstChild("Terrain")

-- QC_TERRAIN_V81 pin branch: the Ground and Terrain QC pass V81 (stage 1, 378 property edits,
-- 0 parts) changes a few terrain_v78 numbers. The marker MapAdditions.QcTerrainV81 = "V81-QC"
-- selects the applied (new) pins; without it the old 0.78.0 pins apply. See docs/QC_TERRAIN_V81.md.
local QcTerrainV81 = require("../qcterrainv81/QcTerrainV81")
local QC_APPLIED = MapAdditions:GetAttribute(QcTerrainV81.Marker) == QcTerrainV81.MarkerValue
local qcEdits: { [string]: { [string]: number } } = {}
for _, e in ipairs(QcTerrainV81.Edits) do
	local m = qcEdits[e.path] or {}
	m[e.prop] = if QC_APPLIED then e.new else e.old
	qcEdits[e.path] = m
end
local function pin(path: string, prop: string, old: number): number
	local m = qcEdits[path]
	if m ~= nil and m[prop] ~= nil then
		return m[prop]
	end
	return old
end

-- QC_TERRAIN_V81 stage 2 pin branch: marker ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2"
-- changes Road part/Texture colours, p4 Path colour, curb collision and curb glow width.
local QcTerrainV81S2 = require("../qcterrainv81/QcTerrainV81S2")
local QC_S2 = ReplicatedStorage:GetAttribute(QcTerrainV81S2.Marker) == QcTerrainV81S2.MarkerValue
local function stage2Color(path: string, fallback: string): string
	if QC_S2 then
		local c = QcTerrainV81S2.PartColorByPath[path]
		if c ~= nil then
			return c
		end
	end
	return fallback
end
local function stage2TextureColor(path: string, fallback: string): string
	if QC_S2 then
		local c = QcTerrainV81S2.TextureColorByPath[path]
		if c ~= nil then
			return c
		end
	end
	return fallback
end

local function terrainParts(): { any }
	local out = {}
	if terrainRoot then
		for _, d in ipairs(terrainRoot:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function zoneFolder(zid: string): any
	check(terrainRoot ~= nil, "MapAdditions.Terrain missing (terrain pass not applied)")
	return want(terrainRoot, "Zone_" .. zid)
end

-- ===== 1. Terrain folder, zones and Block Parts =====
test("terrain v78: MapAdditions.Terrain holds six Zone_pN folders and 120 Block Parts", function()
	check(terrainRoot ~= nil and terrainRoot:IsA("Folder"), "MapAdditions.Terrain folder exists")
	eq(terrainRoot:GetAttribute("TerrainV78"), true, "Terrain.TerrainV78")
	eq(terrainRoot:GetAttribute("Version"), "0.78.0", "Terrain.Version")
	eq(terrainRoot:GetAttribute("ZoneCount"), 6, "Terrain.ZoneCount")
	eq(terrainRoot:GetAttribute("PartCount"), 120, "Terrain.PartCount")
	local folders = 0
	for _, child in ipairs(terrainRoot:GetChildren()) do
		if child:IsA("Folder") then
			folders += 1
		end
	end
	eq(folders, 6, "six zone folders")
	local total = 0
	for _, zid in ipairs(ZONE_IDS) do
		local zf = zoneFolder(zid)
		eq(zf:GetAttribute("ZoneId"), zid, zid .. " folder ZoneId")
		eq(zf:GetAttribute("Accent"), ACCENTS[zid], zid .. " folder Accent")
		eq(zf:GetAttribute("TerrainV78"), true, zid .. " folder marker")
		local roles: { [string]: number } = {}
		local n = 0
		for _, part in ipairs(zf:GetChildren()) do
			check(part:IsA("BasePart"), part.Name .. " is a BasePart")
			eq(part.ClassName, "Part", part.Name .. " class is Part")
			eq(part.Shape, roblox.Enum.PartType.Block, part.Name .. " shape is Block")
			eq(part.Anchored, true, part.Name .. " anchored")
			eq(part.TopSurface, roblox.Enum.SurfaceType.Smooth, part.Name .. " top surface")
			eq(part.BottomSurface, roblox.Enum.SurfaceType.Smooth, part.Name .. " bottom surface")
			eq(part:GetAttribute("TerrainV78"), true, part.Name .. " TerrainV78 attribute")
			eq(part:GetAttribute("TerrainZone"), zid, part.Name .. " TerrainZone")
			local role = part:GetAttribute("TerrainRole")
			check(type(role) == "string", part.Name .. " TerrainRole")
			roles[role] = (roles[role] or 0) + 1
			n += 1
		end
		eq(n, 20, zid .. " Terrain parts")
		for role, wantN in pairs(ROLES_PER_ZONE) do
			eq(roles[role] or 0, wantN, zid .. " role " .. role)
		end
		total += n
	end
	eq(total, 120, "120 terrain parts total")
	local kinds: { [string]: number } = {}
	local textures = 0
	for _, d in ipairs(terrainRoot:GetDescendants()) do
		kinds[d.ClassName] = (kinds[d.ClassName] or 0) + 1
		if d:IsA("Texture") then
			textures += 1
		end
	end
	for cls, _ in pairs(kinds) do
		check(cls == "Folder" or cls == "Part" or cls == "Texture", "unexpected class in Terrain: " .. cls)
	end
	eq(kinds["Part"], 120, "120 Terrain Parts")
end)

-- ===== 2. Spec matches the place =====
test("terrain v78: every terrain_spec.json part exists with the designed size, position and look", function()
	check(terrainRoot ~= nil, "MapAdditions.Terrain missing")
	eq(#spec.parts, 120, "spec part count")
	for _, p in ipairs(spec.parts) do
		local zf = zoneFolder(p.zone)
		local part = zf:FindFirstChild(p.name)
		check(part ~= nil, "missing part " .. p.name)
		local epath = "MapAdditions.Terrain.Zone_" .. p.zone .. "." .. p.name
		local expectSX = pin(epath, "SizeX", p.size[1])
		if QC_S2 and p.role == "curb_glow" then
			expectSX = 0.30
		end
		near(part.Size.X, expectSX, 0.002, p.name .. " size X")
		near(part.Size.Y, p.size[2], 0.002, p.name .. " size Y")
		near(part.Size.Z, pin(epath, "SizeZ", p.size[3]), 0.002, p.name .. " size Z")
		local pos = part.CFrame.Position
		near(pos.X, pin(epath, "PosX", p.pos[1]), 0.002, p.name .. " pos X")
		near(pos.Y, p.pos[2], 0.002, p.name .. " pos Y")
		near(pos.Z, pin(epath, "PosZ", p.pos[3]), 0.002, p.name .. " pos Z")
		eq(hexOf(part.Color), stage2Color(epath, p.color), p.name .. " colour")
		eq(part.Material, matOf(p.material), p.name .. " material")
		near(part.Transparency, p.transparency or 0, 0.001, p.name .. " transparency")
		eq(part.CanCollide, p.collide == true or (QC_S2 and p.role == "curb"), p.name .. " CanCollide")
		eq(part.CanQuery, p.query == true, p.name .. " CanQuery")
		eq(part.CanTouch, p.touch == true, p.name .. " CanTouch")
		eq(part.CastShadow, p.shadow == true, p.name .. " CastShadow")
		eq(part:GetAttribute("TerrainRole"), p.role, p.name .. " role")
		local key = if p.texture then p.texture.key else ""
		eq(part:GetAttribute("TerrainTexture"), key, p.name .. " texture key")
		local expectDetail = if p.role == "border" or p.role == "curb_glow" then "accent" else "ground"
		eq(part:GetAttribute("DetailRole"), expectDetail, p.name .. " DetailRole mirror")
	end
end)

-- ===== 3. Removed old ground and treatment =====
test("terrain v78: old ground parts are gone and ZoneDetail keeps only walls and lights", function()
	eq(#spec.removals, 80, "removal anchors in spec")
	local removedParts = 0
	for _, r in ipairs(spec.removals) do
		local parent = resolve(r.parent)
		check(parent ~= nil, "removal parent missing: " .. r.parent)
		check(parent:FindFirstChild(r.name) == nil, "old part still present: " .. r.parent .. "." .. r.name)
		removedParts += r.parts
	end
	eq(removedParts, 140, "140 old parts removed")
	local zonesFolder = want(MapAdditions, "Zones")
	for _, child in ipairs(zonesFolder:GetChildren()) do
		check(string.match(child.Name, "^Lane_p%d") == nil, "old lane still present: " .. child.Name)
	end
	local detailRoot = want(MapAdditions, "ZoneDetail")
	eq(detailRoot:GetAttribute("Version"), "0.43.0", "ZoneDetail version")
	for _, zid in ipairs(ZONE_IDS) do
		local deco = want(zonesFolder, "ZoneDeco_" .. zid)
		check(deco:FindFirstChild("BuriedRubble") == nil, zid .. " BuriedRubble removed")
		check(deco:FindFirstChild("Road") == nil, zid .. " old Road removed")
		check(deco:FindFirstChild("RoadGuide1") == nil, zid .. " old RoadGuide1 removed")
		check(deco:FindFirstChild("RoadGuide-1") == nil, zid .. " old RoadGuide-1 removed")
		local decoParts = 0
		for _, d in ipairs(deco:GetDescendants()) do
			if d:IsA("BasePart") then
				decoParts += 1
			end
		end
		eq(decoParts, ZONE_DECO_AFTER[zid], zid .. " ZoneDeco parts after pass")
		local treatment = want(want(detailRoot, "Zone_" .. zid), "Treatment")
		local wall, light, other = 0, 0, 0
		for _, p in ipairs(treatment:GetChildren()) do
			if p:IsA("BasePart") then
				local role = p:GetAttribute("DetailRole")
				if role == "wall" then
					wall += 1
				elseif role == "light" then
					light += 1
				else
					other += 1
				end
			end
		end
		eq(wall, 4, zid .. " wall panels kept")
		eq(light, 1, zid .. " zone light kept")
		eq(other, 0, zid .. " no old ground or accent treatment parts left")
	end
end)

-- ===== 4. Heights, accent strips and curbs =====
test("terrain v78: apron, road and path heights stay locked; accent border strips and curbs", function()
	for _, zid in ipairs(ZONE_IDS) do
		local zf = zoneFolder(zid)
		local n = tonumber(string.sub(zid, 2)) :: number
		local gz = GATE_Z[zid]
		local base = want(zf, string.format("Ground_%s_Base", zid))
		local road = want(zf, string.format("Ground_%s_Road", zid))
		local path = want(zf, string.format("Ground_%s_Path", zid))
		near(base.CFrame.Position.Y + base.Size.Y / 2, 16.2, 0.002, zid .. " apron top")
		near(road.CFrame.Position.Y + road.Size.Y / 2, 16.22, 0.002, zid .. " road top")
		near(path.CFrame.Position.Y + path.Size.Y / 2, 16.26, 0.002, zid .. " path top")
		near(base.Size.X, 162, 0.002, zid .. " apron width")
		local basePath = "MapAdditions.Terrain.Zone_" .. zid .. ".Ground_" .. zid .. "_Base"
		local roadPath = "MapAdditions.Terrain.Zone_" .. zid .. ".Ground_" .. zid .. "_Road"
		local pathPath = "MapAdditions.Terrain.Zone_" .. zid .. ".Ground_" .. zid .. "_Path"
		near(base.Size.Z, pin(basePath, "SizeZ", 198), 0.002, zid .. " apron depth")
		near(base.CFrame.Position.X, CX, 0.002, zid .. " apron centre X")
		near(base.CFrame.Position.Z, pin(basePath, "PosZ", gz - 89), 0.002, zid .. " apron centre Z")
		near(road.Size.X, 34, 0.002, zid .. " road width")
		near(road.Size.Z, pin(roadPath, "SizeZ", 198), 0.002, zid .. " road depth")
		near(road.CFrame.Position.Z, pin(roadPath, "PosZ", gz - 89), 0.002, zid .. " road centre Z")
		near(path.Size.Z, pin(pathPath, "SizeZ", 140), 0.002, zid .. " path depth")
		eq(base.CanCollide, true, zid .. " apron collision")
		eq(road.CanCollide, true, zid .. " road collision")
		eq(path.CanCollide, false, zid .. " path has no collision")
		eq(path.CanQuery, false, zid .. " path not queryable")
		near(path.CFrame.Position.X, CX, 0.002, zid .. " path centre X")
		near(path.CFrame.Position.Z, pin(pathPath, "PosZ", gz - 96), 0.002, zid .. " path centre Z")
		check(path.CFrame.Position.Y + path.Size.Y / 2 > road.CFrame.Position.Y + road.Size.Y / 2, zid .. " path sits on the road")
		-- accent border strips at both zone borders
		local entry = want(zf, string.format("Ground_%s_BorderEntry", zid))
		local exit = want(zf, string.format("Ground_%s_BorderExit", zid))
		eq(entry.Material, roblox.Enum.Material.Neon, zid .. " BorderEntry Neon")
		eq(exit.Material, roblox.Enum.Material.Neon, zid .. " BorderExit Neon")
		eq(hexOf(entry.Color), ACCENTS[zid], zid .. " BorderEntry accent colour")
		eq(hexOf(exit.Color), SECONDS[zid], zid .. " BorderExit second colour")
		check(entry.Size.Y <= 0.1 and exit.Size.Y <= 0.1, zid .. " border strips are flat")
		near(entry.CFrame.Position.X, CX, 0.002, zid .. " BorderEntry centre X")
		near(exit.CFrame.Position.X, CX, 0.002, zid .. " BorderExit centre X")
		check(entry.CFrame.Position.Z > exit.CFrame.Position.Z, zid .. " entry border is closer to the gate than exit")
		near(entry.CFrame.Position.Z, gz + 8.4, 0.002, zid .. " BorderEntry Z")
		near(exit.CFrame.Position.Z, pin("MapAdditions.Terrain.Zone_" .. zid .. ".Ground_" .. zid .. "_BorderExit", "PosZ", gz - 186.4), 0.002, zid .. " BorderExit Z")
		near(entry.Size.X, 154, 0.002, zid .. " border strip length")
		near(entry.Size.Z, 2.4, 0.002, zid .. " border strip width")
		eq(entry.CanCollide, false, zid .. " BorderEntry non-colliding")
		-- curbs and their accent glow lines
		local curbL = want(zf, string.format("Ground_%s_CurbL", zid))
		local curbR = want(zf, string.format("Ground_%s_CurbR", zid))
		local glowL = want(zf, string.format("Ground_%s_CurbGlowL", zid))
		local glowR = want(zf, string.format("Ground_%s_CurbGlowR", zid))
		near(curbL.CFrame.Position.X, pin("MapAdditions.Terrain.Zone_" .. zid .. ".Ground_" .. zid .. "_CurbL", "PosX", CX - 17.6), 0.002, zid .. " CurbL X")
		near(curbR.CFrame.Position.X, pin("MapAdditions.Terrain.Zone_" .. zid .. ".Ground_" .. zid .. "_CurbR", "PosX", CX + 17.6), 0.002, zid .. " CurbR X")
		eq(curbL.CanCollide, QC_S2, zid .. " curb collision")
		near(curbL.Size.X, 1.1, 0.002, zid .. " curb width")
		near(curbL.Size.Z, 190, 0.002, zid .. " curb length")
		near(curbL.CFrame.Position.Y + curbL.Size.Y / 2, 16.42, 0.002, zid .. " curb top")
		eq(hexOf(curbL.Color), spec.zones[n].palette.curb_fallback, zid .. " curb fallback colour")
		eq(glowL.Material, roblox.Enum.Material.Neon, zid .. " CurbGlowL Neon")
		eq(glowR.Material, roblox.Enum.Material.Neon, zid .. " CurbGlowR Neon")
		eq(hexOf(glowL.Color), ACCENTS[zid], zid .. " CurbGlowL accent")
		eq(hexOf(glowR.Color), ACCENTS[zid], zid .. " CurbGlowR accent")
		eq(glowL.CanCollide, false, zid .. " glow strip non-colliding")
		near(glowL.Size.X, if QC_S2 then 0.30 else 0.22, 0.002, zid .. " CurbGlowL width")
		near(glowR.Size.X, if QC_S2 then 0.30 else 0.22, 0.002, zid .. " CurbGlowR width")
	end
end)

-- ===== 5. Rubble ring around the buried pack =====
test("terrain v78: six rubble pieces ring each buried pack spot", function()
	for _, zid in ipairs(ZONE_IDS) do
		local zf = zoneFolder(zid)
		local packX, packZ = -175.5, GATE_Z[zid] - 21.0
		local chunks, shards = 0, 0
		for _, part in ipairs(zf:GetChildren()) do
			local role = part:GetAttribute("TerrainRole")
			if role == "rubble" or role == "rubble_shard" then
				local pos = part.CFrame.Position
				local dist = math.sqrt((pos.X - packX) ^ 2 + (pos.Z - packZ) ^ 2)
				check(dist <= 6.5, string.format("%s: %s is %.2f studs from the pack", zid, part.Name, dist))
				check(pos.Y - part.Size.Y / 2 <= 16.75, zid .. " " .. part.Name .. " sits low")
				check(part.CanCollide == false, zid .. " " .. part.Name .. " non-colliding")
				if role == "rubble" then
					chunks += 1
					eq(part.Material, roblox.Enum.Material.Slate, zid .. " " .. part.Name .. " slate")
				else
					shards += 1
					eq(part.Material, roblox.Enum.Material.Neon, zid .. " " .. part.Name .. " neon")
					local col = hexOf(part.Color)
					check(col == ACCENTS[zid] or col == SECONDS[zid], zid .. " " .. part.Name .. " accent or second colour")
				end
			end
		end
		eq(chunks, 4, zid .. " rubble chunks")
		eq(shards, 2, zid .. " neon shards")
	end
end)

-- ===== 6. Drains, puddles and manhole =====
test("terrain v78: drains, puddles and manhole covers sit on the road inside the lane", function()
	for _, zid in ipairs(ZONE_IDS) do
		local zf = zoneFolder(zid)
		local gz = GATE_Z[zid]
		local drains, puddles, manholes = 0, 0, 0
		for _, part in ipairs(zf:GetChildren()) do
			local role = part:GetAttribute("TerrainRole")
			local pos = part.CFrame.Position
			if role == "drain" or role == "puddle" or role == "manhole" then
				eq(part.CanCollide, false, zid .. " " .. part.Name .. " non-colliding")
				check(math.abs(pos.X - CX) <= 15.6, zid .. " " .. part.Name .. " inside the road width")
				check(pos.Z >= gz - 188 and pos.Z <= gz + 8, zid .. " " .. part.Name .. " inside the lane")
				near(pos.Y + part.Size.Y / 2, 16.26, 0.011, zid .. " " .. part.Name .. " top just above the road")
				check(pos.Y - part.Size.Y / 2 <= 16.235, zid .. " " .. part.Name .. " not floating")
				eq(part.Transparency, 1, zid .. " " .. part.Name .. " base is invisible (the Texture draws the PNG)")
				if role == "drain" then
					drains += 1
					near(part.Size.X, 2.8, 0.002, zid .. " drain X")
					near(part.Size.Z, 1.4, 0.002, zid .. " drain Z")
					eq(part:GetAttribute("TerrainTexture"), "drain_grate", zid .. " drain texture key")
				elseif role == "puddle" then
					puddles += 1
					eq(part.Transparency, 1, zid .. " puddle base is invisible (the Texture draws the PNG)")
					check(math.abs(part.Size.X / part.Size.Z - 4 / 3) < 0.02, zid .. " puddle face keeps the 4:3 PNG shape")
					eq(part:GetAttribute("TerrainTexture"), "puddle", zid .. " puddle texture key")
				else
					manholes += 1
					near(part.Size.X, 4.2, 0.002, zid .. " manhole X")
					near(part.Size.Z, 4.2, 0.002, zid .. " manhole Z")
					eq(part:GetAttribute("TerrainTexture"), "manhole_cover", zid .. " manhole texture key")
				end
			end
		end
		eq(drains, 2, zid .. " drains")
		eq(puddles, 2, zid .. " puddles")
		eq(manholes, 1, zid .. " manhole covers")
	end
end)

-- ===== 7. Textures ledger and Texture children =====
test("terrain v78: 17 textures under 200 KB with reserved names, uploaded ids and Texture children", function()
	eq(#spec.upload_order, 17, "17 textures in spec")
	local ledgerCount = 0
	local uploaded = 0
	for _, key in ipairs(spec.upload_order) do
		local t = spec.textures[key]
		local e = idsDoc.textures[key]
		check(e ~= nil, "asset_ids.json missing " .. key)
		ledgerCount += 1
		eq(e.reservedName, t.reserved_name, key .. " reserved name")
		check(string.sub(e.reservedName, 1, 11) == "TerrainV78_", key .. " reserved prefix TerrainV78_")
		eq(e.file, t.file, key .. " file name")
		local bytes = fs.readFile(TV .. "textures/" .. e.file)
		check(#bytes > 0 and #bytes < MAX_TEXTURE_BYTES, string.format("%s: %d bytes must be under %d", key, #bytes, MAX_TEXTURE_BYTES))
		if e.assetId ~= nil then
			check(type(e.assetId) == "number" and e.assetId > 0, key .. " assetId")
			eq(e.rbxassetid, "rbxassetid://" .. tostring(e.assetId), key .. " rbxassetid")
			eq(e.moderationState, "Approved", key .. " moderation state")
			uploaded += 1
		end
	end
	eq(ledgerCount, 17, "17 texture ledger entries")
	check(uploaded == 0 or uploaded == 17, "asset ids are either all filled or all null, got " .. uploaded)

	local terrainTex, hubTex = 0, 0
	local function checkTexture(part: any, tex: any, label: string, path: string): boolean
		local child = part:FindFirstChild("TerrainV78_" .. tex.key)
		local e = idsDoc.textures[tex.key]
		if e.assetId == nil then
			return false
		end
		check(child ~= nil and child:IsA("Texture"), label .. " has Texture TerrainV78_" .. tex.key)
		eq(child.Name, "TerrainV78_" .. tex.key, label .. " Texture name")
		eq(child.Face, roblox.Enum.NormalId.Top, label .. " Texture Face Top")
		near(child.StudsPerTileU, pin(path, "TexU", tex.studs_u), 0.001, label .. " StudsPerTileU")
		near(child.StudsPerTileV, pin(path, "TexV", tex.studs_v), 0.001, label .. " StudsPerTileV")
		eq(hexOf(child.Color3), stage2TextureColor(path, tex.tint or "#FFFFFF"), label .. " Texture Color3 tint")
		near(child.Transparency, tex.transparency or 0, 0.001, label .. " Texture transparency")
		local uri = tostring(child.TextureContent)
		check(string.find(uri, "rbxassetid://" .. tostring(e.assetId), 1, true) ~= nil, label .. " TextureContent " .. uri)
		return true
	end

	check(terrainRoot ~= nil, "MapAdditions.Terrain missing")
	for _, p in ipairs(spec.parts) do
		local part = zoneFolder(p.zone):FindFirstChild(p.name)
		check(part ~= nil, "missing part " .. p.name)
		if p.texture then
			if checkTexture(part, p.texture, p.name, "MapAdditions.Terrain.Zone_" .. p.zone .. "." .. p.name) then
				terrainTex += 1
			end
		else
			check(part:FindFirstChildWhichIsA("Texture") == nil, p.name .. " has no Texture")
		end
	end
	for _, u in ipairs(spec.hub_updates) do
		local node = resolve(u.parent)
		check(node ~= nil, "hub parent missing " .. u.parent)
		local part = node:FindFirstChild(u.name)
		check(part ~= nil and part:IsA("BasePart"), "hub part missing " .. u.parent .. "." .. u.name)
		if u.texture then
			if checkTexture(part, u.texture, u.name, u.parent .. "." .. u.name) then
				hubTex += 1
			end
		else
			check(part:FindFirstChildWhichIsA("Texture") == nil, u.name .. " has no Texture")
		end
	end
	if uploaded == 17 then
		eq(terrainTex, 60, "60 terrain parts carry a Texture")
		eq(hubTex, 29, "29 hub parts carry a Texture")
	end
end)

-- ===== 8. Hub restyle =====
test("terrain v78: 53 hub parts are restyled in place and keep their position and size", function()
	eq(#spec.hub_updates, 53, "53 hub updates")
	local fixed = {
		{ "MapAdditions.Yard.Floor", "YardFloor", -180, 15.9, 572, 656, 0.4, 392 },
		{ "MapAdditions.Yard.Floor", "SafeBorder", -180, 16.28, 386, 656, 0.35, 10 },
		{ "MapAdditions.PlotYard.Plot1", "Pad", -200, 16.35, 705, 40, 0.5, 40 },
		{ "MapAdditions.PlotYard.Plot3", "Pad", -104, 16.35, 705, 40, 0.5, 40 },
		{ "MapAdditions.PlotYard.Plot5", "Pad", -8, 16.35, 705, 40, 0.5, 40 },
	}
	local stationApplied = ReplicatedStorage:GetAttribute("QcStationsV81S2") == "V81-QC-S2"
	for _, u in ipairs(spec.hub_updates) do
		local part = want(resolve(u.parent), u.name)
		local expColor = u.color
		if stationApplied and (u.name == "PlotDoormat" or string.find(u.name, "^DividerPath_") ~= nil) then
			-- QcStationsV81S2 stage 2 recolours the plot doormats and dividers to navy3 #142C56.
			expColor = "#142C56"
		end
		eq(hexOf(part.Color), expColor, u.parent .. "." .. u.name .. " colour")
		eq(part.Material, matOf(u.material), u.parent .. "." .. u.name .. " material")
		near(part.Transparency, u.transparency or 0, 0.001, u.parent .. "." .. u.name .. " transparency")
		eq(part:GetAttribute("TerrainV78Role"), u.name, u.parent .. "." .. u.name .. " TerrainV78Role")
	end
	for _, f in ipairs(fixed) do
		local part = want(resolve(f[1]), f[2])
		local fpath = f[1] .. "." .. f[2]
		near(part.CFrame.Position.X, pin(fpath, "PosX", f[3]), 0.01, f[2] .. " X kept")
		near(part.CFrame.Position.Y, pin(fpath, "PosY", f[4]), 0.01, f[2] .. " Y kept")
		near(part.CFrame.Position.Z, pin(fpath, "PosZ", f[5]), 0.01, f[2] .. " Z kept")
		near(part.Size.X, pin(fpath, "SizeX", f[6]), 0.01, f[2] .. " width kept")
		near(part.Size.Y, pin(fpath, "SizeY", f[7]), 0.01, f[2] .. " height kept")
		near(part.Size.Z, pin(fpath, "SizeZ", f[8]), 0.01, f[2] .. " depth kept")
	end
	local paths = want(want(MapAdditions, "Yard"), "Paths")
	local paves, borders = 0, 0
	for _, part in ipairs(paths:GetChildren()) do
		if part:IsA("BasePart") then
			if string.match(part.Name, "^Pave") then
				paves += 1
			elseif string.match(part.Name, "Border_") then
				borders += 1
			end
		end
	end
	eq(paves, 16, "16 Pave parts")
	eq(borders, 24, "24 border parts")
	eq(hexOf(want(want(MapAdditions, "Yard"), "Floor").YardFloor.Color), "#3D7A54", "YardFloor lawn colour")
end)

-- ===== 9. Part budget and catalog =====
test("terrain v78: Workspace 1967 parts, total 2863 under 3000, zone totals under 280", function()
	local wsParts = 0
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			wsParts += 1
		end
	end
	eq(wsParts, WORKSPACE_AFTER, "Workspace parts after pass")
	eq(wsParts + RUNTIME_PARTS, WORKSPACE_AFTER + RUNTIME_PARTS, "Workspace + runtime")
	check(wsParts + RUNTIME_PARTS <= TOTAL_CAP, "parts total under 3000")
	eq(2026 - 140 + 120 + 74 - 58 + 28 + 21 + 18 - 163 + 66 - 12 - 20 + 12 - 5, WORKSPACE_AFTER, "2026 - 140 + 120 terrain, +74 -58 sections, +28 ZoneAtmos, +36 ZoneDressV80, -15 QCTreesV80, +18 QCTreesS3, -163 PerfV81, +66 QcStationsV81S2, -12 QcStationsV81S3, -20 QcPackV81 marks, +12 QcPackV81 trim parts, -5 QcGuardianV81S3 nests")

	local catalogSrc = fs.readFile(TV .. "zonedetail/ZoneDetailCatalog.luau")
	local placedCatalog = want(ReplicatedStorage, "ZoneDetailCatalog")
	eq(placedCatalog.ClassName, "ModuleScript", "ZoneDetailCatalog class")
	eq(placedCatalog.Source, catalogSrc, "placed ZoneDetailCatalog matches terrain_v78/zonedetail copy")
	local chunk = loadstring(catalogSrc, "@ZoneDetailCatalog")
	check(chunk ~= nil, "catalog compiles")
	local catalog = chunk()
	eq(catalog.Version, "0.43.0", "catalog version")
	eq(catalog.BudgetPartsPerZone, 280, "catalog budget")
	eq(#catalog.ZoneList, 6, "catalog zones")
	for _, z in ipairs(catalog.ZoneList) do
		local c = catalog.Counts[z.id]
		eq(c.zoneDecoParts - PERF_V81_NEST_CUT - GUARDIAN_S3_CUT, ZONE_DECO_AFTER[z.id], z.id .. " catalog ZoneDeco parts after PerfV81 nest merge and Guardian S3 nest rebuild")
		eq(c.treatmentParts, 4, z.id .. " catalog treatment parts")
		eq(c.lightParts, 1, z.id .. " catalog light parts")
		local total = c.totalParts - PERF_V81_NEST_CUT - GUARDIAN_S3_CUT + 20
		eq(total, ZONE_TOTAL_WITH_TERRAIN[z.id], z.id .. " rendered parts with Terrain")
		check(total <= 280, z.id .. " under the 280 part zone budget")
		eq(#z.treatment, 5, z.id .. " catalog treatment entries")
		for _, t in ipairs(z.treatment) do
			check(t.role == "wall" or t.role == "light", z.id .. " catalog treatment role " .. tostring(t.role))
		end
		eq(z.accent, ACCENTS[z.id], z.id .. " catalog accent")
	end
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
