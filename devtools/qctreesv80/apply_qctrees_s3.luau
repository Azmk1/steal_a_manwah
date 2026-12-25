--!strict
-- apply_qctrees_s3.luau: QC Trees & Nature V80 (0.82.0) stage 3, zone verge layer (headless, no Studio).
--
-- Run from the REPO ROOT:
--   lune run devtools/qctreesv80/apply_qctrees_s3.luau                          -- dry run: checks everything, writes nothing
--   lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply                  -- writes Place1.rbxl
--   lune run devtools/qctreesv80/apply_qctrees_s3.luau --apply --place /tmp/Place_qctrees_s3_test.rbxl
--   lune run devtools/qctreesv80/apply_qctrees_s3.luau --rollback --apply       -- removes ZoneNatureV80 (stage 1+2 stays)
-- Options: --place <path> (default Place1.rbxl), --data <path> (default devtools/qctreesv80/qctrees_stage3_v80.json)
--
-- Reads devtools/qctreesv80/qctrees_stage3_v80.json (built by build_qctrees_s3.py, the single source of truth).
-- Requires stage 1+2: Workspace/MapAdditions/Yard/Trees must carry QCTreesV80 = "0.82.0"; otherwise the script
-- stops before writing (fail closed).
-- First run: adds Workspace/MapAdditions/ZoneNatureV80 with 6 zone folders (p1..p6) x 3 Block parts
-- (QCGrass_pN lawn strip, QCBush_pN shrub block, QCRock_pN rock slab) = 18 parts, 216 triangles,
-- 24 Texture children from 4 existing terrain_v78 keys (hub_lawn is new to the pass). Removes nothing.
-- ZoneNatureV80 gets attribute QCTreesS3 = "0.82.0".
-- Second run: finds the marker, verifies every zone folder, part and texture, writes nothing.
-- Rollback: removes ZoneNatureV80 only; Yard.Trees is not touched.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "Place1.rbxl"
local dataPath = flag("--data") or "devtools/qctreesv80/qctrees_stage3_v80.json"
local apply = table.find(args, "--apply") ~= nil
local rollback = table.find(args, "--rollback") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local VERSION: string = data.version
local MARKER: string = data.marker
local FOLDER: string = data.folder
local NAME = "ZoneNatureV80"

local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions") :: any
if root == nil then
	error("anchor missing: Workspace/MapAdditions")
end
local yard = root:FindFirstChild("Yard") :: any
local treesFolder = if yard ~= nil then yard:FindFirstChild("Trees") else nil

local function splitPath(rel: string): { string }
	local out = {}
	for seg in string.gmatch(rel, "[^/]+") do
		table.insert(out, seg)
	end
	return out
end

local function parseHex(hex: string): any
	local h = string.upper(hex)
	local r = tonumber(string.sub(h, 2, 3), 16) or 0
	local g = tonumber(string.sub(h, 4, 5), 16) or 0
	local b = tonumber(string.sub(h, 6, 7), 16) or 0
	return roblox.Color3.fromRGB(r, g, b)
end

local function materialOf(name: string): any
	local m = (roblox.Enum.Material :: any)[name]
	if m == nil then
		error("unknown material in spec: " .. tostring(name))
	end
	return m
end

local function shapeOf(name: string): any
	local s = (roblox.Enum.PartType :: any)[name]
	if s == nil then
		error("unknown shape in spec: " .. tostring(name))
	end
	return s
end

local function normalOf(name: string): any
	local n = (roblox.Enum.NormalId :: any)[name]
	if n == nil then
		error("unknown texture face in spec: " .. tostring(name))
	end
	return n
end

local function blockCFrame(p: any): any
	return CFrame.new(p.pos[1], p.pos[2], p.pos[3])
		* CFrame.Angles(0, math.rad(p.yaw), 0)
		* CFrame.Angles(math.rad(p.pitch), 0, 0)
		* CFrame.Angles(0, 0, math.rad(p.roll))
end

local function countWsParts(): number
	local n = 0
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

-- World-space AABB of a part (all 8 corners of its box through its CFrame).
local function partAabb(part: any): { number }
	local cf = part.CFrame
	local s = part.Size / 2
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local w = cf:PointToWorldSpace(Vector3.new(sx * s.X, sy * s.Y, sz * s.Z))
				minX, maxX = math.min(minX, w.X), math.max(maxX, w.X)
				minY, maxY = math.min(minY, w.Y), math.max(maxY, w.Y)
				minZ, maxZ = math.min(minZ, w.Z), math.max(maxZ, w.Z)
			end
		end
	end
	return { minX, maxX, minY, maxY, minZ, maxZ }
end

local function propAabb(p: any): { number }
	local b = p.bounds
	return { b.minX, b.maxX, b.minY, b.maxY, b.minZ, b.maxZ }
end

local function overlaps(a: { number }, b: { number }, eps: number): boolean
	return a[1] < b[2] - eps and b[1] < a[2] - eps
		and a[3] < b[4] - eps and b[3] < a[4] - eps
		and a[5] < b[6] - eps and b[5] < a[6] - eps
end

-- Read-only footprint check: a new prop must not overlap any existing part near the lane.
-- Allowed: the Terrain object, the zone ground/road/kerb/tiles (anything whose top is at or below 16.30)
-- and the left wall runs a prop is placed against.
local function footprintConflicts(p: any): { string }
	local out = {}
	local a = propAabb(p)
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			local path = d:GetFullName()
			if string.find(path, "Workspace.MapAdditions.ZoneNatureV80", 1, true) then
				continue
			end
			local b = partAabb(d)
			if overlaps(a, b, 1e-3) then
				local allowed = b[4] <= 16.31
				if not allowed and d.Name == "SignPylon-1" then
					allowed = false
				end
				if not allowed then
					table.insert(out, string.format("%s (x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f)", d:GetFullName(), b[1], b[2], b[3], b[4], b[5], b[6]))
				end
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------------------- rollback
if rollback then
	local folder = root:FindFirstChild(NAME)
	if folder == nil then
		print(string.format("[qctrees_s3] rollback: %s is absent; nothing to remove.", FOLDER))
		process.exit(0)
	end
	folder = folder :: any
	local mk = folder:GetAttribute(MARKER)
	if mk ~= VERSION then
		error(string.format("%s has %s=%s, this script is %s; refusing to roll back an unknown state", FOLDER, MARKER, tostring(mk), VERSION))
	end
	-- Count what is inside before removing it; refuse if the folder holds anything unexpected.
	local zonesFound, partsFound, otherFound = 0, 0, 0
	for _, c in ipairs(folder:GetChildren()) do
		if c.ClassName == "Folder" then
			zonesFound += 1
			for _, d in ipairs(c:GetChildren()) do
				if d:IsA("BasePart") then
					partsFound += 1
				else
					otherFound += 1
				end
			end
		else
			otherFound += 1
		end
	end
	if zonesFound ~= data.budget.zones or partsFound ~= data.budget.newParts or otherFound ~= 0 then
		error(string.format("rollback refused: %s holds %d folders, %d parts, %d other children; spec expects %d / %d / 0", FOLDER, zonesFound, partsFound, otherFound, data.budget.zones, data.budget.newParts))
	end
	local before = countWsParts()
	folder:Destroy()
	local after = countWsParts()
	print(string.format("[qctrees_s3] %s ROLLBACK: remove %d zone parts under %s", VERSION, partsFound, FOLDER))
	print(string.format("  workspace parts: %d -> %d (runtime %d -> total %d)", before, after, data.budget.runtimeParts, after + data.budget.runtimeParts))
	if after ~= before - data.budget.newParts then
		error("rollback part count mismatch; refusing to write")
	end
	if apply then
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback --apply to write the place.")
	end
	process.exit(0)
end

-- ---------------------------------------------------------------------------- prereq: stage 1+2
if treesFolder == nil then
	error("prereq missing: Workspace/MapAdditions/Yard/Trees; apply stage 1+2 first (apply_qctreesv80.luau --apply)")
end
local s2marker = (treesFolder :: any):GetAttribute(data.prereq.marker)
if s2marker ~= data.prereq.value then
	error(string.format("prereq missing: %s has %s=%s, stage 3 needs %s; apply stage 1+2 first (apply_qctreesv80.luau --apply)", data.prereq.path, data.prereq.marker, tostring(s2marker), data.prereq.value))
end

-- ---------------------------------------------------------------------------- idempotency
local existing = root:FindFirstChild(NAME)
if existing ~= nil then
	existing = existing :: any
	local mk = existing:GetAttribute(MARKER)
	if mk ~= VERSION then
		error(string.format("%s already exists with %s=%s but this script is %s; refusing to mix versions", FOLDER, MARKER, tostring(mk), VERSION))
	end
	local zonesFound, partsFound, texFound = 0, 0, 0
	for _, z in ipairs(data.zones) do
		local zf = existing:FindFirstChild(z.id)
		if zf == nil or zf.ClassName ~= "Folder" then
			error("marker present but zone folder missing: " .. FOLDER .. "." .. z.id .. "; restore Place1.rbxl from git")
		end
		zonesFound += 1
		for _, p in ipairs(data.props) do
			if p.zone == z.id then
				local part = zf:FindFirstChild(p.name)
				if part == nil or not part:IsA("BasePart") then
					error("marker present but prop part missing: " .. p.path .. "; restore Place1.rbxl from git")
				end
				partsFound += 1
				if part:GetAttribute("QCProp") ~= p.name or part:GetAttribute("QCSkin") ~= p.skin or part:GetAttribute("QCRole") ~= p.role then
					error("marker present but prop attributes differ: " .. p.path)
				end
				for _, t in ipairs(p.textures) do
					local child = part:FindFirstChild("QCTex_" .. t.face)
					if child == nil then
						error("marker present but texture child missing: " .. p.path .. ".QCTex_" .. t.face)
					end
					texFound += 1
				end
			end
		end
	end
	if zonesFound ~= data.budget.zones or partsFound ~= data.budget.newParts or texFound ~= data.budget.textureChildren then
		error(string.format("marker present but found %d zones, %d parts, %d textures; spec says %d / %d / %d", zonesFound, partsFound, texFound, data.budget.zones, data.budget.newParts, data.budget.textureChildren))
	end
	print(string.format("[qctrees_s3] already applied (%s): %d zone folders, %d parts, %d texture children present, marker %s=%s. No changes written.", VERSION, zonesFound, partsFound, texFound, MARKER, VERSION))
	print(string.format("[qctrees_s3] place file untouched: %s", placePath))
	process.exit(0)
end

-- ---------------------------------------------------------------------------- baseline + budget
local baseline = countWsParts()
local live = root:GetAttribute("ZoneDressV80") ~= nil
local expectedBase = if live then data.budget.workspacePartsS2Live else data.budget.workspacePartsS2Repo
-- Perf Headroom V81 (0.87.0) may be applied before this layer; its marker records the exact part delta.
local perfSaved = 0
if root:GetAttribute("PerfV81") ~= nil then
	perfSaved = tonumber(root:GetAttribute("PerfV81PartsSaved")) or 0
end
local expected = expectedBase - perfSaved
if baseline ~= expected then
	error(string.format("baseline mismatch: place has %d workspace parts, spec expects %d (%s baseline after stage 1+2%s). Apply stage 1+2 first, or apply on the matching place.", baseline, expected, if live then "live 0.84.0 + ZoneDressV80" else "repo 0.81.0", if perfSaved > 0 then string.format(" and PerfV81 -%d", perfSaved) else ""))
end
local after = baseline + data.budget.newParts
local totalAfter = after + data.budget.runtimeParts
local perfvAfter = after + data.budget.wsPartsOffset + data.budget.runtimeParts
-- drawCalls = saved parts (incl. Terrain) + runtime parts + GUI panels + 9 runtime panels - 95 hidden parts
local drawAfter = perfvAfter + 97 + 9 - 95
if totalAfter > data.budget.cap or perfvAfter > data.budget.cap or drawAfter > data.budget.proxyCeiling then
	error(string.format("budget: after %d parts / %d draw calls would pass the cap %d or the proxy ceiling %d; refusing", totalAfter, drawAfter, data.budget.cap, data.budget.proxyCeiling))
end

-- Texture pool check: every texture key must exist in the uploaded terrain_v78 ledger.
local assets: any = serde.decode("json", fs.readFile("terrain_v78/textures/asset_ids.json"))
local textureUses = 0
for _, p in ipairs(data.props) do
	if p.shape ~= "Block" then
		error("spec part shape not allowed: " .. tostring(p.shape))
	end
	for _, t in ipairs(p.textures) do
		local meta = assets.textures[t.key]
		if meta == nil then
			error("texture key not in terrain_v78/textures/asset_ids.json: " .. t.key)
		end
		if meta.assetId == nil then
			error("texture has no uploaded asset id: " .. t.key)
		end
		if t.assetId ~= ("rbxassetid://" .. tostring(meta.assetId)) then
			error(string.format("texture id mismatch for %s: spec %s, ledger %s", t.key, tostring(t.assetId), tostring(meta.assetId)))
		end
		textureUses += 1
	end
end
if textureUses ~= data.budget.textureChildren then
	error(string.format("spec texture count %d, budget says %d", textureUses, data.budget.textureChildren))
end

print(string.format("[qctrees_s3] %s %s (stage 3, zone verge layer)", VERSION, if apply then "APPLY" else "DRY RUN"))
print(string.format("  prereq         : %s has %s=%s (stage 1+2 applied)", data.prereq.path, data.prereq.marker, data.prereq.value))
print(string.format("  baseline       : %d workspace parts (expected %d, %s), runtime %d -> total %d", baseline, expected, if live then "live + ZoneDressV80" else "repo", data.budget.runtimeParts, baseline + data.budget.runtimeParts))
print(string.format("  PASS textures  : %d Texture children from %d existing terrain_v78 keys (%s), 0 uploads", textureUses, #data.uniqueTextures, table.concat(data.uniqueTextures, ", ")))
print(string.format("  plan           : add %d parts in %d zones (%d per zone: lawn strip, shrub, rock slab), 0 removed, %+d triangles, 0 palms restored", data.budget.newParts, data.budget.zones, data.budget.partsPerZone, data.budget.newTriangles))

-- ---------------------------------------------------------------------------- footprint check
for _, p in ipairs(data.props) do
	local conflicts = footprintConflicts(p)
	if #conflicts > 0 then
		error(string.format("footprint conflict for %s: %s", p.path, table.concat(conflicts, "; ")))
	end
end
print(string.format("  PASS footprint : %d props on open verge ground, 0 overlaps with saved parts", #data.props))

-- ---------------------------------------------------------------------------- build
local createdFolders, createdParts, createdTextures = 0, 0, 0
local folder = roblox.Instance.new("Folder")
folder.Name = NAME
folder:SetAttribute(MARKER, VERSION)
folder:SetAttribute("QCStage", data.stage)
folder:SetAttribute("QCZones", data.budget.zones)
folder:SetAttribute("QCNewParts", data.budget.newParts)
folder:SetAttribute("QCRemovedParts", 0)
folder:SetAttribute("QCTextureChildren", textureUses)
folder:SetAttribute("QCPalmsRestored", 0)
folder.Parent = root

for _, z in ipairs(data.zones) do
	local zf = roblox.Instance.new("Folder")
	zf.Name = z.id
	zf:SetAttribute(MARKER, VERSION)
	zf:SetAttribute("QCZone", z.id)
	zf:SetAttribute("QCGateZ", z.gateZ)
	zf:SetAttribute("QCStripX0", z.strip.x0)
	zf:SetAttribute("QCStripX1", z.strip.x1)
	zf:SetAttribute("QCStripZ0", z.strip.z0)
	zf:SetAttribute("QCStripZ1", z.strip.z1)
	zf:SetAttribute("QCParts", z.parts)
	zf.Parent = folder
	createdFolders += 1
	local n = 0
	for _, p in ipairs(data.props) do
		if p.zone ~= z.id then
			continue
		end
		local part = roblox.Instance.new("Part")
		part.Name = p.name
		part.Anchored = true
		part.Shape = shapeOf(p.shape)
		part.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
		part.CFrame = blockCFrame(p)
		part.Color = parseHex(p.colour)
		part.Material = materialOf(p.material)
		part.Transparency = 0
		part.TopSurface = roblox.Enum.SurfaceType.Smooth
		part.BottomSurface = roblox.Enum.SurfaceType.Smooth
		-- Verge props are pure decoration: never block, touch or ray-hit.
		part.CanCollide = p.solid == true
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part:SetAttribute(MARKER, true)
		part:SetAttribute("QCRole", p.role)
		part:SetAttribute("QCSkin", p.skin)
		part:SetAttribute("QCProp", p.name)
		part:SetAttribute("QCZone", p.zone)
		part:SetAttribute("QCTris", p.tris)
		part.Parent = zf
		n += 1
		createdParts += 1
		for _, t in ipairs(p.textures) do
			local tex = roblox.Instance.new("Texture")
			tex.Name = "QCTex_" .. t.face
			tex.Face = normalOf(t.face)
			tex.TextureContent = roblox.Content.fromUri(t.assetId)
			tex.StudsPerTileU = t.tileU
			tex.StudsPerTileV = t.tileV
			tex.Color3 = parseHex(t.tint)
			tex.Transparency = 0
			tex:SetAttribute(MARKER, true)
			tex:SetAttribute("QCKey", t.key)
			tex:SetAttribute("QCAssetId", tostring(t.assetId))
			tex.Parent = part
			createdTextures += 1
		end
	end
	if n ~= z.parts then
		error(string.format("part count mismatch for zone %s: built %d, spec says %d", z.id, n, z.parts))
	end
end
if createdParts ~= data.budget.newParts then
	error(string.format("new part count mismatch: built %d, spec says %d", createdParts, data.budget.newParts))
end
if createdTextures ~= data.budget.textureChildren then
	error(string.format("texture count mismatch: built %d, spec says %d", createdTextures, data.budget.textureChildren))
end

local afterParts = countWsParts()
if afterParts ~= baseline + data.budget.netParts then
	error(string.format("part budget mismatch: after %d, spec says %d", afterParts, baseline + data.budget.netParts))
end
if afterParts + data.budget.runtimeParts > data.budget.cap then
	error("parts total over the 3,000 cap after stage 3; refusing")
end

print(string.format("  new folders    : %d zone folders x %d parts under %s", createdFolders, data.budget.partsPerZone, FOLDER))
print(string.format("  new parts      : %d (%d triangles; 0 Ball parts) + %d Texture children", createdParts, data.budget.newTriangles, createdTextures))
print(string.format("  removed parts  : 0"))
print(string.format("  after          : workspace %d -> %d parts, total %d -> %d / %d (margin %d); perfv44 %d -> %d; draw calls %d -> %d / %d (ceiling %d, margin %d)", baseline, afterParts, baseline + data.budget.runtimeParts, afterParts + data.budget.runtimeParts, data.budget.cap, data.budget.cap - (afterParts + data.budget.runtimeParts), data.budget.runtimeParts + 1 + baseline, data.budget.runtimeParts + 1 + afterParts, data.budget.drawCallsBeforeLive, drawAfter, data.budget.cap, data.budget.proxyCeiling, data.budget.proxyCeiling - drawAfter))

if apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
