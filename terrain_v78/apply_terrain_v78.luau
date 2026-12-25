--!strict
-- apply_terrain_v78.luau: Terrain Ground Pass 0.78.0.
--
-- Run from the repo root (dry run by default, writes nothing):
--   lune run terrain_v78/apply_terrain_v78.luau
--   lune run terrain_v78/apply_terrain_v78.luau --apply                    -- edits Place1.rbxl
--   lune run terrain_v78/apply_terrain_v78.luau --in Place1.rbxl --out copy.rbxl --apply
--   lune run terrain_v78/apply_terrain_v78.luau --apply --ids some_ids.json
--
-- What it does, driven by terrain_v78/terrain_spec.json:
--   1. Removes the old ground parts (lane, road, road guides, lane seams, BuriedRubble,
--      ZoneDetail ground + accent treatment parts). Every anchor is checked before it is
--      removed; a missing anchor is an error unless the place already has MapAdditions.Terrain.
--   2. Rebuilds Workspace.MapAdditions.Terrain: one Zone_pN folder per zone with 20 new
--      ground parts (120 parts, all Block Parts, 12 triangles each). Each part carries
--      TerrainRole, TerrainZone, TerrainTexture and TerrainV78 attributes.
--   3. Restyles 53 hub parts in place (no new parts, no moved parts): colours, materials and
--      one Texture child per part.
--   4. Attaches one Texture child (Face = Top, TextureContent = rbxassetid://<id>) wherever
--      terrain_v78/textures/asset_ids.json has an assetId. A null id skips the Texture child
--      and the part keeps its tint colour; rerun with --apply after upload to add textures.
--   5. Writes terrain_v78/zonedetail/ZoneDetailCatalog.luau into ReplicatedStorage (the
--      catalog without the removed ground and accent treatment entries), if that file exists.
--   6. Checks part counts before and after, and checks that every other Workspace BasePart
--      kept its exact position and size. Prints a part and triangle table.
--   7. Optional --bump-version: sets ReplicatedStorage.GameConfig GameConfig.Version to
--      0.78.0 (same pattern as devtools/r15acc76/apply_r15acc_v76.luau). Without the flag
--      the script never edits GameConfig.Version or any other script.
--
-- Safe to run again: Terrain is rebuilt from the spec, removals already gone are skipped, and
-- textures are refreshed from the ids file.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local VERSION = "0.78.0"
local TRI_PER_BLOCK = 12
local BUDGET_WS_PARTS = 2026 -- before this pass (docs/PERF_V67.md)
local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local ACCENTS = {
	p1 = "#FF8A2B",
	p2 = "#00D4FF",
	p3 = "#C8F53A",
	p4 = "#5B33D6",
	p5 = "#14C7B0",
	p6 = "#F0384B",
}

local opts = {
	apply = false,
	dryRun = false,
	bumpVersion = false,
	inPath = "Place1.rbxl",
	outPath = "",
	specPath = "terrain_v78/terrain_spec.json",
	idsPath = "terrain_v78/textures/asset_ids.json",
	catalogPath = "terrain_v78/zonedetail/ZoneDetailCatalog.luau",
	reportPath = "",
}
do
	local i = 1
	local args = process.args
	while i <= #args do
		local a = args[i]
		if a == "--apply" then
			opts.apply = true
		elseif a == "--dry-run" then
			opts.dryRun = true
		elseif a == "--bump-version" then
			opts.bumpVersion = true
		elseif a == "--in" then
			i += 1
			opts.inPath = args[i]
		elseif a == "--out" then
			i += 1
			opts.outPath = args[i]
		elseif a == "--spec" then
			i += 1
			opts.specPath = args[i]
		elseif a == "--ids" then
			i += 1
			opts.idsPath = args[i]
		elseif a == "--catalog" then
			i += 1
			opts.catalogPath = args[i]
		elseif a == "--report" then
			i += 1
			opts.reportPath = args[i]
		else
			error("unknown argument: " .. tostring(a))
		end
		i += 1
	end
end
if opts.dryRun then
	opts.apply = false
end
if opts.outPath == "" then
	opts.outPath = opts.inPath
end

local function parseHex(hex: string): any
	local h = string.gsub(hex, "#", "")
	return roblox.Color3.fromRGB(
		tonumber(string.sub(h, 1, 2), 16) or 255,
		tonumber(string.sub(h, 3, 4), 16) or 255,
		tonumber(string.sub(h, 5, 6), 16) or 255
	)
end

local function materialOf(name: string): any
	if name == "Neon" then
		return roblox.Enum.Material.Neon
	end
	if name == "Slate" then
		return roblox.Enum.Material.Slate
	end
	if name == "Glass" then
		return roblox.Enum.Material.Glass
	end
	if name == "Granite" then
		return roblox.Enum.Material.Granite
	end
	return roblox.Enum.Material.SmoothPlastic
end

local function fmtNum(n: number): string
	if n == math.floor(n) then
		return string.format("%d", n)
	end
	local s = string.format("%.3f", n)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 0.002
end

-- Counts parts the way docs/PERF_V67.md does: every Workspace BasePart except the Workspace.Terrain
-- object (class "Terrain"), which is not a part in the part budget.
local function countParts(root: any): number
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

-- ===== Load inputs =====
if not fs.isFile(opts.specPath) then
	error("missing spec " .. opts.specPath .. " (run python3 terrain_v78/build_spec.py first)")
end
local spec = serde.decode("json", fs.readFile(opts.specPath))

local assetIds: { [string]: number } = {}
if fs.isFile(opts.idsPath) then
	local ok, doc = pcall(function()
		return serde.decode("json", fs.readFile(opts.idsPath))
	end)
	if ok and type(doc) == "table" and type(doc.textures) == "table" then
		for key, entry in pairs(doc.textures) do
			if type(entry) == "table" and type(entry.assetId) == "number" and entry.assetId > 0 then
				assetIds[key] = entry.assetId
			end
		end
	end
end
local idCount = 0
for _ in pairs(assetIds) do
	idCount += 1
end

local game = roblox.deserializePlace(fs.readFile(opts.inPath))
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapAdditions = Workspace:FindFirstChild("MapAdditions")
if not MapAdditions then
	error("Workspace.MapAdditions not found")
end

local function resolve(path: string): any
	local node: any = Workspace
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(part)
	end
	return node
end

local wsPartsBefore = countParts(Workspace)
local existingTerrain = MapAdditions:FindFirstChild("Terrain")
local alreadyApplied = existingTerrain ~= nil and existingTerrain:GetAttribute("TerrainV78") == true

-- ===== Snapshot protected Workspace BaseParts =====
-- Everything except the removed anchors and the old MapAdditions.Terrain is protected: the
-- other parts must keep their exact position and size. Hub restyle targets keep position/size.
local removalSet: { [any]: boolean } = {}
local removalList: { any } = {}
for _, r in ipairs(spec.removals) do
	local parent = resolve(r.parent)
	if not parent then
		if alreadyApplied then
			table.insert(removalList, { spec = r, node = nil, parts = 0, state = "skipped" })
		else
			error("removal parent not found: " .. tostring(r.parent) .. " (" .. tostring(r.name) .. ")")
		end
		continue
	end
	local node = parent:FindFirstChild(r.name)
	if not node then
		if alreadyApplied then
			table.insert(removalList, { spec = r, node = nil, parts = 0, state = "skipped" })
			continue
		end
		error("removal anchor not found: " .. r.parent .. "." .. r.name)
	end
	-- Anchored checks: the anchor must be the part or folder this pass designed against.
	local zoneId = string.match(r.parent, "Zone_(p%d)") or string.match(r.parent, "ZoneDeco_(p%d)")
	if r.detail_role == true then
		if not node:IsA("BasePart") then
			error("anchor " .. r.name .. " in " .. r.parent .. " is not a BasePart")
		end
		local role = node:GetAttribute("DetailRole")
		local zid = node:GetAttribute("ZoneId")
		if role ~= "ground" and role ~= "accent" then
			error(
				"anchor "
					.. r.parent
					.. "."
					.. r.name
					.. " has DetailRole "
					.. tostring(role)
					.. " (expected ground or accent)"
			)
		end
		if zid ~= zoneId then
			error("anchor " .. r.parent .. "." .. r.name .. " has ZoneId " .. tostring(zid) .. " (expected " .. tostring(zoneId) .. ")")
		end
	elseif r.kind == "folder" then
		if not node:IsA("Folder") then
			error("anchor " .. r.parent .. "." .. r.name .. " is not a Folder")
		end
		local n = countParts(node)
		if n ~= r.parts then
			error(string.format("anchor %s.%s has %d parts (expected %d)", r.parent, r.name, n, r.parts))
		end
	else
		if not node:IsA("BasePart") then
			error("anchor " .. r.parent .. "." .. r.name .. " is not a BasePart")
		end
		local sz = node.Size
		if string.sub(r.name, 1, 4) == "Lane" and r.parent == "MapAdditions.Zones" then
			if not (near(sz.X, 162) and near(sz.Z, 198)) then
				error("Lane anchor size changed: " .. r.parent .. "." .. r.name)
			end
		elseif r.name == "Road" and string.match(r.parent, "ZoneDeco_p%d$") then
			if not (near(sz.X, 34) and near(sz.Z, 198)) then
				error("Road anchor size changed: " .. r.parent .. "." .. r.name)
			end
		end
	end
	local parts = if r.kind == "folder" then countParts(node) else 1
	table.insert(removalList, { spec = r, node = node, parts = parts, state = "found" })
end

local hubList: { any } = {}
for _, u in ipairs(spec.hub_updates) do
	local parent = resolve(u.parent)
	if not parent then
		error("hub parent not found: " .. tostring(u.parent))
	end
	local node = parent:FindFirstChild(u.name)
	if not node or not node:IsA("BasePart") then
		error("hub part not found: " .. u.parent .. "." .. u.name)
	end
	table.insert(hubList, { spec = u, node = node })
end
for _, h in ipairs(hubList) do
	removalSet[h.node] = true -- excluded from the "untouched" protection list, checked separately
end

local removedNodes: { [any]: boolean } = {}
for _, item in ipairs(removalList) do
	if item.node then
		if item.spec.kind == "folder" then
			for _, d in ipairs(item.node:GetDescendants()) do
				if d:IsA("BasePart") then
					removedNodes[d] = true
				end
			end
		else
			removedNodes[item.node] = true
		end
	end
end

local protected: { any } = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		local inOldTerrain = existingTerrain ~= nil and d:IsDescendantOf(existingTerrain)
		if not removedNodes[d] and not inOldTerrain then
			local pos, size = d.CFrame.Position, d.Size
			table.insert(protected, {
				part = d,
				name = d:GetFullName(),
				x = pos.X,
				y = pos.Y,
				z = pos.Z,
				sx = size.X,
				sy = size.Y,
				sz = size.Z,
				hub = removalSet[d] == true,
			})
		end
	end
end

-- ===== Apply removals =====
local removedParts = 0
local removedTris = 0
local skippedRemovals = 0
for _, item in ipairs(removalList) do
	if item.node == nil then
		skippedRemovals += 1
	else
		item.node:Destroy()
		removedParts += item.parts
		removedTris += item.parts * TRI_PER_BLOCK
	end
end
print(string.format("removals: %d anchors removed (%d parts, %d triangles), %d already gone", #removalList - skippedRemovals, removedParts, removedTris, skippedRemovals))

if not opts.apply then
	-- ===== Dry run: print the plan, change nothing =====
	local addedParts = #spec.parts
	local roles: { [string]: number } = {}
	for _, p in ipairs(spec.parts) do
		roles[p.role] = (roles[p.role] or 0) + 1
	end
	print(string.format("DRY RUN (no file written): %s -> %s", opts.inPath, opts.outPath))
	print(string.format("  existing MapAdditions.Terrain: %s", if alreadyApplied then "yes (will be rebuilt)" else "no"))
	print(string.format("  remove %d old parts (%d triangles)", removedParts, removedTris))
	print(string.format("  add %d parts in MapAdditions.Terrain (%d triangles, %d triangles per Block Part)", addedParts, addedParts * TRI_PER_BLOCK, TRI_PER_BLOCK))
	print(string.format("  restyle %d hub parts in place (0 new parts)", #hubList))
	print(string.format("  textures: %d of %d asset ids present in %s", idCount, #spec.upload_order, opts.idsPath))
	print(string.format("  workspace parts %d -> %d (runtime 893 unchanged, total %d -> %d, cap 3000)", wsPartsBefore, wsPartsBefore - removedParts + addedParts, wsPartsBefore + 893, wsPartsBefore - removedParts + addedParts + 893))
	print(string.format("  catalog %s: %s", opts.catalogPath, if fs.isFile(opts.catalogPath) then "will be written to ReplicatedStorage.ZoneDetailCatalog" else "not present, skipped"))
	print(string.format("  version bump: %s", if opts.bumpVersion then "will set GameConfig.Version = " .. VERSION else "off (add --bump-version to set GameConfig.Version = " .. VERSION .. ")"))
	local roleNames = {}
	for k in pairs(roles) do
		table.insert(roleNames, k)
	end
	table.sort(roleNames)
	for _, k in ipairs(roleNames) do
		print(string.format("  role %-12s %d", k, roles[k]))
	end
	print("DRY RUN OK - rerun with --apply to write the place")
	return
end

-- ===== Build MapAdditions.Terrain =====
if existingTerrain then
	existingTerrain:Destroy()
end
local terrainRoot = roblox.Instance.new("Folder")
terrainRoot.Name = "Terrain"
terrainRoot:SetAttribute("TerrainV78", true)
terrainRoot:SetAttribute("Version", VERSION)
terrainRoot:SetAttribute("ZoneCount", 6)
terrainRoot:SetAttribute("PartCount", #spec.parts)
terrainRoot.Parent = MapAdditions

local zoneFolders: { [string]: any } = {}
for _, zid in ipairs(ZONE_IDS) do
	local zf = roblox.Instance.new("Folder")
	zf.Name = "Zone_" .. zid
	zf:SetAttribute("TerrainV78", true)
	zf:SetAttribute("ZoneId", zid)
	zf:SetAttribute("Accent", ACCENTS[zid])
	zf.Parent = terrainRoot
	zoneFolders[zid] = zf
end

local function attachTexture(part: any, tex: any, replaceExisting: boolean): boolean
	local key = tex.key
	local id = assetIds[key]
	local existing = part:FindFirstChild("TerrainV78_" .. key)
	if existing and not existing:IsA("Texture") then
		existing:Destroy()
		existing = nil
	end
	if not id then
		-- No uploaded asset yet: keep whatever texture is already there (rerun safety).
		return existing ~= nil
	end
	local t = existing
	if not t then
		t = roblox.Instance.new("Texture")
		t.Name = "TerrainV78_" .. key
	end
	t.Face = roblox.Enum.NormalId.Top
	t.TextureContent = roblox.Content.fromUri("rbxassetid://" .. tostring(id))
	t.StudsPerTileU = tex.studs_u
	t.StudsPerTileV = tex.studs_v
	t.Color3 = parseHex(tex.tint or "#FFFFFF")
	t.Transparency = tex.transparency or 0
	t:SetAttribute("ReservedName", "TerrainV78_" .. key)
	t:SetAttribute("TextureKey", key)
	if t.Parent ~= part then
		t.Parent = part
	end
	if not replaceExisting then
		return true
	end
	return true
end

local addedParts = 0
local texturedParts = 0
local missingTextureRoles: { [string]: number } = {}
local roleCount: { [string]: number } = {}
local perZoneAdded: { [string]: number } = {}
for _, zid in ipairs(ZONE_IDS) do
	perZoneAdded[zid] = 0
end

for _, p in ipairs(spec.parts) do
	local zf = zoneFolders[p.zone]
	if not zf then
		error("unknown zone in spec part: " .. tostring(p.zone))
	end
	local part = roblox.Instance.new("Part")
	part.Name = p.name
	part.Anchored = true
	part.Size = roblox.Vector3.new(p.size[1], p.size[2], p.size[3])
	-- Spec rotations are in degrees; CFrame.Angles takes radians.
	part.CFrame = roblox.CFrame.new(p.pos[1], p.pos[2], p.pos[3]) * roblox.CFrame.Angles(math.rad(p.rx or 0), math.rad(p.yaw or 0), math.rad(p.rz or 0))
	part.Color = parseHex(p.color)
	part.Material = materialOf(p.material)
	part.Transparency = p.transparency or 0
	part.CanCollide = p.collide == true
	part.CanQuery = p.query == true
	part.CanTouch = p.touch == true
	part.CastShadow = p.shadow == true
	part.TopSurface = roblox.Enum.SurfaceType.Smooth
	part.BottomSurface = roblox.Enum.SurfaceType.Smooth
	part:SetAttribute("TerrainV78", true)
	part:SetAttribute("TerrainRole", p.role)
	part:SetAttribute("TerrainZone", p.zone)
	part:SetAttribute("TerrainTexture", p.texture and p.texture.key or "")
	part:SetAttribute("ZoneId", p.zone)
	-- Mirror the role in DetailRole so the zone detail audit still recognises ground parts.
	part:SetAttribute("DetailRole", if p.role == "border" or p.role == "curb_glow" then "accent" else "ground")
	part.Parent = zf
	addedParts += 1
	perZoneAdded[p.zone] += 1
	roleCount[p.role] = (roleCount[p.role] or 0) + 1
	if p.texture then
		if attachTexture(part, p.texture, true) then
			texturedParts += 1
		else
			local key = p.texture.key
			missingTextureRoles[key] = (missingTextureRoles[key] or 0) + 1
		end
	end
end

-- ===== Hub restyle (in place) =====
local hubTouched = 0
local hubTextured = 0
for _, h in ipairs(hubList) do
	local u = h.spec
	local node = h.node
	node.Color = parseHex(u.color)
	node.Material = materialOf(u.material)
	node.Transparency = u.transparency or 0
	node:SetAttribute("TerrainV78Role", u.name)
	if u.texture then
		if attachTexture(node, u.texture, true) then
			hubTextured += 1
		end
	end
	hubTouched += 1
end

-- ===== ZoneDetailCatalog =====
local catalogWritten = false
if fs.isFile(opts.catalogPath) then
	local source = fs.readFile(opts.catalogPath)
	local inst = ReplicatedStorage:FindFirstChild("ZoneDetailCatalog")
	if inst and not inst:IsA("ModuleScript") then
		inst:Destroy()
		inst = nil
	end
	if not inst then
		inst = roblox.Instance.new("ModuleScript")
		inst.Name = "ZoneDetailCatalog"
		inst.Parent = ReplicatedStorage
	end
	inst.Source = source
	catalogWritten = true
end

-- ===== Optional GameConfig.Version bump (--bump-version) =====
local versionNote = "not changed (no --bump-version flag)"
if opts.bumpVersion then
	local gc = ReplicatedStorage:FindFirstChild("GameConfig")
	if not gc or not gc:IsA("ModuleScript") then
		error("ReplicatedStorage.GameConfig ModuleScript not found")
	end
	local src = gc.Source
	if string.find(src, 'GameConfig.Version = "' .. VERSION .. '"', 1, true) then
		versionNote = "already " .. VERSION
	else
		local newSrc, n = string.gsub(src, 'GameConfig%.Version = "%d+%.%d+%.%d+"', 'GameConfig.Version = "' .. VERSION .. '"', 1)
		if n ~= 1 then
			error('GameConfig.Version = "x.y.z" line not found in ReplicatedStorage.GameConfig')
		end
		gc.Source = newSrc
		versionNote = "set to " .. VERSION
	end
end

-- ===== Checks =====
local moved, resized, gone, hubMoved = 0, 0, 0, 0
local firstBad: string? = nil
for _, e in ipairs(protected) do
	local p = e.part
	local ok, desc = pcall(function()
		return p:GetFullName()
	end)
	if p.Parent == nil or not ok or desc == nil then
		if e.hub then
			hubMoved += 1
		else
			gone += 1
			firstBad = firstBad or (e.name .. " (removed)")
		end
	else
		local pos, size = p.CFrame.Position, p.Size
		local posMoved = not (near(pos.X, e.x) and near(pos.Y, e.y) and near(pos.Z, e.z))
		local sizeMoved = not (near(size.X, e.sx) and near(size.Y, e.sy) and near(size.Z, e.sz))
		if posMoved then
			if e.hub then
				hubMoved += 1
			else
				moved += 1
				firstBad = firstBad or (e.name .. " moved")
			end
		elseif sizeMoved then
			resized += 1
			firstBad = firstBad or (e.name .. " resized")
		end
	end
end

-- Removals must really be gone.
local leftovers = 0
for _, item in ipairs(removalList) do
	if item.node ~= nil and item.node.Parent ~= nil then
		leftovers += 1
	end
end

local wsPartsAfter = countParts(Workspace)
local newTerrainParts = countParts(terrainRoot)
local newTris = newTerrainParts * TRI_PER_BLOCK
local failed = false
local function check(cond: boolean, msg: string)
	if cond then
		print("  PASS  " .. msg)
	else
		print("  FAIL  " .. msg)
		failed = true
	end
end

print("")
print("TERRAIN V78 APPLY CHECK")
check(leftovers == 0, "all removal anchors destroyed")
check(gone == 0, string.format("no protected Workspace BasePart removed (%d new parts are Terrain)", newTerrainParts))
check(moved == 0, "no protected Workspace BasePart moved")
check(resized == 0, "no protected Workspace BasePart resized")
check(hubMoved == 0, string.format("%d restyled hub parts kept their position and size", #hubList))
check(newTerrainParts == 120, string.format("MapAdditions.Terrain has %d BaseParts (expected 120)", newTerrainParts))
check(wsPartsAfter <= BUDGET_WS_PARTS, string.format("Workspace BaseParts %d -> %d (budget was %d before this pass, cap 3000 total including runtime)", wsPartsBefore, wsPartsAfter, BUDGET_WS_PARTS))
check(wsPartsAfter + 893 <= 3000, string.format("Workspace + runtime 893 = %d parts (cap 3000)", wsPartsAfter + 893))

-- Per-zone totals: ZoneDeco + 280-budget split is reported by zonedetail_tests; here print the
-- raw counts for the report: old lane removed, 20 new terrain parts added per zone.
local zoneTable: { any } = {}
for _, zid in ipairs(ZONE_IDS) do
	local zdec = countParts(resolve("MapAdditions.Zones.ZoneDeco_" .. zid) or terrainRoot)
	local zd = resolve("MapAdditions.ZoneDetail.Zone_" .. zid)
	local zdParts = if zd then countParts(zd) else 0
	table.insert(zoneTable, {
		zoneId = zid,
		zoneDecoParts = zdec,
		zoneDetailParts = zdParts,
		terrainParts = perZoneAdded[zid],
	})
end
for _, row in ipairs(zoneTable) do
	check(row.terrainParts == 20, string.format("%s: Terrain parts %d", row.zoneId, row.terrainParts))
end

print("")
print(string.format("%-10s %10s %12s", "zone", "ZoneDeco", "ZoneDetail"))
for _, row in ipairs(zoneTable) do
	print(string.format("%-10s %10d %12d", row.zoneId, row.zoneDecoParts, row.zoneDetailParts))
end

local texMissingList = {}
for k in pairs(missingTextureRoles) do
	table.insert(texMissingList, k)
end
table.sort(texMissingList)

print("")
print(string.format("PARTS: removed %d, added %d, net %+d; hub restyled %d (0 new)", removedParts, addedParts, addedParts - removedParts, hubTouched))
print(string.format("TRIANGLES: removed %d, added %d, net %+d", removedTris, newTris, newTris - removedTris))
print(string.format("WORKSPACE BaseParts %d -> %d; runtime 893; total %d -> %d", wsPartsBefore, wsPartsAfter, wsPartsBefore + 893, wsPartsAfter + 893))
print(string.format("TEXTURES: %d uploaded ids on file; Terrain parts with a Texture child %d / %d; hub parts with a Texture child %d / %d", idCount, texturedParts, addedParts, hubTextured, hubTouched))
if #texMissingList > 0 then
	print("  waiting for upload ids: " .. table.concat(texMissingList, ", "))
end
print(string.format("CATALOG: %s", if catalogWritten then "ReplicatedStorage.ZoneDetailCatalog updated from " .. opts.catalogPath else "skipped (missing " .. opts.catalogPath .. ")"))
print("VERSION: GameConfig.Version " .. versionNote)

if failed then
	error("terrain v78 apply check failed: " .. tostring(firstBad or "see FAIL lines above"))
end

fs.writeFile(opts.outPath, roblox.serializePlace(game))
print("saved " .. opts.outPath .. " (" .. VERSION .. ")")

if opts.reportPath ~= "" then
	local report = {
		version = VERSION,
		inPath = opts.inPath,
		outPath = opts.outPath,
		workspacePartsBefore = wsPartsBefore,
		workspacePartsAfter = wsPartsAfter,
		runtimeParts = 893,
		removedParts = removedParts,
		addedParts = addedParts,
		netParts = addedParts - removedParts,
		removedTriangles = removedTris,
		addedTriangles = newTris,
		netTriangles = newTris - removedTris,
		hubPartsRestyled = hubTouched,
		hubPartsTextured = hubTextured,
		terrainPartsTextured = texturedParts,
		textureIdsOnFile = idCount,
		zones = zoneTable,
		roles = roleCount,
		catalogWritten = catalogWritten,
		versionNote = versionNote,
		failedChecks = failed,
	}
	fs.writeFile(opts.reportPath, serde.encode("json", report, true) .. "\n")
	print("wrote " .. opts.reportPath)
end
