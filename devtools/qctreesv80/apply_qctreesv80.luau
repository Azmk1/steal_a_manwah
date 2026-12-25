--!strict
-- apply_qctreesv80.luau: QC Trees & Nature V80 (0.82.0) prop swap (headless, no Studio).
--
-- Run from the REPO ROOT:
--   lune run devtools/qctreesv80/apply_qctreesv80.luau                         -- dry run: checks every anchor, writes nothing
--   lune run devtools/qctreesv80/apply_qctreesv80.luau --apply                 -- writes Place1.rbxl
--   lune run devtools/qctreesv80/apply_qctreesv80.luau --apply --place /tmp/Place_qctrees_test.rbxl
-- Options: --place <path> (default Place1.rbxl), --data <path> (default devtools/qctreesv80/qctrees_v80.json)
--
-- Reads devtools/qctreesv80/qctrees_v80.json (built by build_qctrees.py, the single source of truth).
-- Idempotent: Workspace/MapAdditions/Yard/Trees gets attribute QCTreesV80 = "0.82.0".
--   * First run: validates the 251 old Yard.Trees parts by EXACT path (17 palms, 9 broadleaf trees,
--     14 bushes) and the workspace baseline (2,050 parts on the 0.81.0 repo place, or 2,086 when the
--     ZoneDressV80 marker is present on MapAdditions), removes the 251 old parts, builds 12 trees,
--     14 bushes and 6 rocks (236 new parts, 0 Ball parts) as one Folder per prop with exact paths
--     Workspace.MapAdditions.Yard.Trees.<Prop>.<Part> and Texture children from the existing
--     terrain_v78 pool. The swap REMOVES 15 parts (236 new vs 251 old); it never adds parts.
--   * Second run: finds the marker, verifies the new props and writes nothing.
-- Any missing / duplicate old part, an unexpected part in Yard.Trees, a wrong baseline, an occupied
-- prop folder or a missing texture asset id stops before writing (exit 1, place untouched).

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
local dataPath = flag("--data") or "devtools/qctreesv80/qctrees_v80.json"
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local VERSION: string = data.version
local MARKER: string = data.marker
local FOLDER: string = data.folder

local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
if root == nil then
	error("anchor missing: Workspace/MapAdditions")
end
local yard = (root :: any):FindFirstChild("Yard")
if yard == nil then
	error("anchor missing: Workspace/MapAdditions/Yard")
end
local treesFolder = (yard :: any):FindFirstChild("Trees")
if treesFolder == nil then
	error("anchor missing: Workspace/MapAdditions/Yard/Trees")
end
treesFolder = treesFolder :: any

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

local function namedChildren(parent: any, name: string): { any }
	local out = {}
	for _, c in ipairs(parent:GetChildren()) do
		if c.Name == name then
			table.insert(out, c)
		end
	end
	return out
end

-- CFrame for a spec block: Ry(yaw) * Rx(pitch) * Rz(roll), applied in that order.
local function blockCFrame(p: any): any
	return CFrame.new(p.pos[1], p.pos[2], p.pos[3])
		* CFrame.Angles(0, math.rad(p.yaw), 0)
		* CFrame.Angles(math.rad(p.pitch), 0, 0)
		* CFrame.Angles(0, 0, math.rad(p.roll))
end

-- CFrame for a spec cylinder given by two endpoints: the local X axis (the Roblox Cylinder axis)
-- is turned from +Y onto (to - from) by the shortest rotation, after the base Rz(90).
local function cylinderCFrame(p: any): (any, number)
	local frm = Vector3.new(p.from[1], p.from[2], p.from[3])
	local to = Vector3.new(p.to[1], p.to[2], p.to[3])
	local delta = to - frm
	local length = delta.Magnitude
	local dir = delta.Unit
	local up = Vector3.new(0, 1, 0)
	local turn: any
	if math.abs(dir.Y - 1) < 1e-9 then
		turn = CFrame.new()
	elseif math.abs(dir.Y + 1) < 1e-9 then
		turn = CFrame.Angles(math.pi, 0, 0)
	else
		local axis = up:Cross(dir).Unit
		local angle = math.acos(math.clamp(up:Dot(dir), -1, 1))
		turn = CFrame.fromAxisAngle(axis, angle)
	end
	local cf = CFrame.new((frm + to) / 2) * turn * CFrame.Angles(0, 0, math.pi / 2)
	return cf, length
end

-- ---------------------------------------------------------------------------- marker / idempotency
local baselineParts = 0
for _, d in ipairs(ws:GetDescendants()) do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
		baselineParts += 1
	end
end

local marker = treesFolder:GetAttribute(MARKER)
if marker ~= nil then
	if marker ~= VERSION then
		error(string.format("Yard.Trees has %s=%s but this script is %s; refusing to mix versions", MARKER, tostring(marker), VERSION))
	end
	-- Verify the full state before saying "already applied".
	local foundParts, foundProps, foundTextures = 0, 0, 0
	for _, p in ipairs(data.props) do
		local folder = (treesFolder :: any):FindFirstChild(p.name)
		if folder == nil or folder.ClassName ~= "Folder" then
			error("marker present but prop folder missing: " .. p.folder .. "; restore Place1.rbxl from git")
		end
		foundProps += 1
		local n = 0
		for _, wp in ipairs(p.worldParts) do
			local part = folder:FindFirstChild(wp.name)
			if part == nil or not part:IsA("BasePart") then
				error("marker present but prop part missing: " .. p.folder .. "." .. wp.name .. "; restore Place1.rbxl from git")
			end
			n += 1
			for _, t in ipairs(wp.textures) do
				local child = part:FindFirstChild("QCTex_" .. t.face)
				if child == nil then
					error("marker present but texture child missing: " .. p.folder .. "." .. wp.name .. ".QCTex_" .. t.face)
				end
				foundTextures += 1
			end
		end
		if n ~= p.parts then
			error(string.format("marker present but %s has %d parts, spec says %d", p.folder, n, p.parts))
		end
		foundParts += n
	end
	for _, r in ipairs(data.removals) do
		if (treesFolder :: any):FindFirstChild(r.part) ~= nil then
			error("marker present but old part still exists: " .. r.path)
		end
	end
	if foundParts ~= data.budget.newParts then
		error(string.format("marker present but %d new parts found, spec says %d", foundParts, data.budget.newParts))
	end
	print(string.format("[qctrees_v80] already applied (%s): %d prop folders, %d new parts, %d texture children present, %d old parts gone, marker %s=%s. No changes written.", VERSION, foundProps, foundParts, foundTextures, #data.removals, MARKER, VERSION))
	print(string.format("[qctrees_v80] place file untouched: %s", placePath))
	process.exit(0)
end

-- ---------------------------------------------------------------------------- baseline + anchors
local expectedBaseline = data.budget.workspacePartsBeforeRepo
if (root :: any):GetAttribute("ZoneDressV80") ~= nil then
	expectedBaseline = data.budget.workspacePartsBeforeLive
end
if baselineParts ~= expectedBaseline then
	error(string.format("baseline mismatch: place has %d workspace parts, spec expects %d (%s baseline). Apply on the matching place.", baselineParts, expectedBaseline, if expectedBaseline == data.budget.workspacePartsBeforeLive then "0.82.0 + ZoneDressV80" else "0.81.0 repo"))
end
if baselineParts - data.budget.oldParts + data.budget.newParts > baselineParts then
	error("spec would add parts; refusing")
end
if baselineParts + data.budget.netParts + data.budget.runtimeParts > data.budget.cap then
	error("live parts total would pass the 3,000 cap; refusing")
end

-- Old anchors: all 251 old parts must exist exactly once as direct children of Yard.Trees, and
-- Yard.Trees must hold nothing else (no unknown part may be deleted silently).
local oldTargets: { any } = {}
for _, r in ipairs(data.removals) do
	local found = namedChildren(treesFolder, r.part)
	if #found == 0 then
		error("anchor missing: " .. r.path)
	elseif #found > 1 then
		error("duplicate anchor: " .. r.path .. " found " .. tostring(#found) .. " times")
	end
	local inst = found[1]
	if not inst:IsA("BasePart") then
		error("anchor invalid: " .. r.path .. " is a " .. inst.ClassName)
	end
	if inst.Parent ~= treesFolder then
		error("anchor invalid: " .. r.path .. " is not a direct child of Yard.Trees")
	end
	table.insert(oldTargets, inst)
end
local childParts, childOther = 0, 0
for _, c in ipairs(treesFolder:GetChildren()) do
	if c:IsA("BasePart") then
		childParts += 1
	else
		childOther += 1
	end
end
if childParts ~= #data.removals then
	error(string.format("Yard.Trees has %d parts, spec removes %d; refusing to leave unknown parts", childParts, #data.removals))
end
if childOther ~= 0 then
	error(string.format("Yard.Trees has %d non-part children; expected only the %d old parts", childOther, #data.removals))
end

-- New prop folders must be free and unique.
for _, p in ipairs(data.props) do
	if (treesFolder :: any):FindFirstChild(p.name) ~= nil then
		error("anchor conflict: " .. p.folder .. " already exists without the QCTreesV80 marker")
	end
end

-- Texture pool check: every texture key must exist in the uploaded terrain_v78 ledger.
local assets: any = serde.decode("json", fs.readFile("terrain_v78/textures/asset_ids.json"))
local textureUses = 0
for _, p in ipairs(data.props) do
	for _, wp in ipairs(p.worldParts) do
		if wp.shape ~= "Block" and wp.shape ~= "Cylinder" then
			error("spec part shape not allowed: " .. tostring(wp.shape))
		end
		for _, t in ipairs(wp.textures) do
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
end

print(string.format("[qctrees_v80] %s %s", VERSION, if apply then "APPLY" else "DRY RUN"))
print(string.format("  baseline       : %d workspace parts (expected %d), runtime %d -> total %d", baselineParts, expectedBaseline, data.budget.runtimeParts, baselineParts + data.budget.runtimeParts))
print(string.format("  PASS anchors   : %d old parts by exact path in %s, 0 duplicates, 0 unknown children", #oldTargets, FOLDER))
print(string.format("  PASS textures  : %d Texture children from %d existing terrain_v78 keys (0 uploads)", textureUses, #data.uniqueTextures))
print(string.format("  swap plan      : remove %d old parts, build %d new parts (%d trees, %d bushes, %d rocks), net %+d parts, %+d triangles", data.budget.oldParts, data.budget.newParts, data.budget.trees, data.budget.bushes, data.budget.rocks, data.budget.netParts, data.budget.netTriangles))

-- ---------------------------------------------------------------------------- build
local createdFolders, createdParts, createdTextures, removedParts = 0, 0, 0, 0

for _, p in ipairs(data.props) do
	local folder = roblox.Instance.new("Folder")
	folder.Name = p.name
	folder:SetAttribute(MARKER, true)
	folder:SetAttribute("QCKind", p.kind)
	folder:SetAttribute("QCVariant", p.variant)
	folder:SetAttribute("QCSkin", p.skin)
	folder:SetAttribute("QCAnchor", p.anchor)
	folder:SetAttribute("QCParts", p.parts)
	folder:SetAttribute("QCTriangles", p.triangles)
	folder.Parent = treesFolder
	createdFolders += 1
	local n = 0
	for _, wp in ipairs(p.worldParts) do
		local part = roblox.Instance.new("Part")
		part.Name = wp.name
		part.Anchored = true
		if wp.shape == "Cylinder" then
			local cf, length = cylinderCFrame(wp)
			part.Shape = shapeOf("Cylinder")
			part.Size = Vector3.new(length, wp.diameter, wp.diameter)
			part.CFrame = cf
		else
			part.Shape = shapeOf("Block")
			part.Size = Vector3.new(wp.size[1], wp.size[2], wp.size[3])
			part.CFrame = blockCFrame(wp)
		end
		part.Color = parseHex(wp.colour)
		part.Material = materialOf(wp.material)
		part.Transparency = 0
		part.TopSurface = roblox.Enum.SurfaceType.Smooth
		part.BottomSurface = roblox.Enum.SurfaceType.Smooth
		-- Trunk cylinders keep the old trunk behaviour (solid); every other part is decorative.
		local solid = wp.role == "bark"
		part.CanCollide = solid
		part.CanTouch = solid
		part.CanQuery = solid
		part.CastShadow = solid
		part:SetAttribute(MARKER, true)
		part:SetAttribute("QCRole", wp.role)
		part:SetAttribute("QCSkin", p.skin)
		part:SetAttribute("QCProp", p.name)
		part:SetAttribute("QCTris", if wp.shape == "Cylinder" then 96 else 12)
		part.Parent = folder
		n += 1
		createdParts += 1
		for _, t in ipairs(wp.textures) do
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
	if n ~= p.parts then
		error(string.format("part count mismatch for %s: built %d, spec says %d", p.folder, n, p.parts))
	end
end
if createdParts ~= data.budget.newParts then
	error(string.format("new part count mismatch: built %d, spec says %d", createdParts, data.budget.newParts))
end
if createdTextures ~= data.budget.textureChildren then
	error(string.format("texture count mismatch: built %d, spec says %d", createdTextures, data.budget.textureChildren))
end

-- Remove the 251 old parts (exact instances resolved and checked above; no name search delete).
for _, old in ipairs(oldTargets) do
	if old.Parent ~= treesFolder then
		error("old anchor moved before delete: " .. old.Name)
	end
	old:Destroy()
	removedParts += 1
end

local afterParts = baselineParts - removedParts + createdParts
if afterParts ~= baselineParts + data.budget.netParts then
	error(string.format("part budget mismatch: after %d, spec says %d", afterParts, baselineParts + data.budget.netParts))
end
if afterParts > baselineParts then
	error("swap added parts; refusing")
end
if afterParts + data.budget.runtimeParts > data.budget.cap then
	error("parts total over the 3,000 cap after swap; refusing")
end

local targetFolder: any = treesFolder
targetFolder:SetAttribute(MARKER, VERSION)
targetFolder:SetAttribute("QCTreeProps", data.budget.trees)
targetFolder:SetAttribute("QCBushProps", data.budget.bushes)
targetFolder:SetAttribute("QCRockProps", data.budget.rocks)
targetFolder:SetAttribute("QCNewParts", createdParts)
targetFolder:SetAttribute("QCRemovedParts", removedParts)
targetFolder:SetAttribute("QCTextureChildren", createdTextures)

print(string.format("  new folders    : %d prop folders (%d trees, %d bushes, %d rocks)", createdFolders, data.budget.trees, data.budget.bushes, data.budget.rocks))
print(string.format("  new parts      : %d (%d triangles; 0 Ball parts) + %d Texture children", createdParts, data.budget.newTriangles, createdTextures))
print(string.format("  removed parts  : %d (%d triangles: 17 palms, 9 broadleaf trees, 14 bushes)", removedParts, data.budget.oldTriangles))
print(string.format("  after          : workspace %d -> %d parts, total %d -> %d / %d (margin %d); perfv44 %d -> %d / %d (margin %d)", baselineParts, afterParts, baselineParts + data.budget.runtimeParts, afterParts + data.budget.runtimeParts, data.budget.cap, data.budget.cap - (afterParts + data.budget.runtimeParts), baselineParts + data.budget.runtimeParts + 1, afterParts + data.budget.runtimeParts + 1, data.budget.cap, data.budget.cap - (afterParts + data.budget.runtimeParts + 1)))

if apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
