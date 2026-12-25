--!strict
-- apply_zonedressv80.luau: Zone Sections Dressing Pass (V80), 0.82.0 (headless, no Studio).
-- Run from the REPO ROOT:
--   lune run devtools/zonedressv80/apply_zonedressv80.luau                  -- dry run: checks every anchor, writes nothing
--   lune run devtools/zonedressv80/apply_zonedressv80.luau --apply          -- writes Place1.rbxl
--   lune run devtools/zonedressv80/apply_zonedressv80.luau --apply --place /tmp/Place_v80_preview.rbxl
-- Options: --place <path> (default Place1.rbxl), --data <path> (default devtools/zonedressv80/zonedress_v80.json)
--
-- Reads devtools/zonedressv80/zonedress_v80.json (built by build_zonedress.py, the single source of truth).
-- Idempotent: Workspace/MapAdditions gets attribute ZoneDressV80 = "0.82.0".
--   * First run: validates the 0.81.0 baseline (2,050 workspace parts), builds
--     MapAdditions.ZoneDressV80.Zone_p1..p6 (36 new Part props, 6 per zone, exact paths),
--     reskins 24 dormant ZoneAtmos host parts into 24 glow props (2 curb lanterns + 2 lane glyphs per
--     zone; names, hierarchy, CFrame and PointLights stay, so AtmosClient keeps working),
--     hangs 12 tiled wall banners (Texture children on 12 existing ZoneDeco run walls) and raises the
--     placed ReplicatedStorage.PerfLogic parts/drawCalls budget from 2950 to the documented 3000 cap.
--     Every changed host part stores its old values in ZDV80Old_<Property> attributes and ZDV80Touched = true.
--   * Second run: finds the marker and writes nothing.
-- Any missing anchor, duplicate part, wrong baseline or unexpected script source stops before writing.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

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
local dataPath = flag("--data") or "devtools/zonedressv80/zonedress_v80.json"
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
if root.ClassName ~= "Folder" and root.ClassName ~= "Model" then
	error("anchor invalid: Workspace/MapAdditions is " .. root.ClassName)
end

local function splitPath(rel: string): { string }
	local out = {}
	for seg in string.gmatch(rel, "[^/]+") do
		table.insert(out, seg)
	end
	return out
end

-- Full dot path (Workspace.MapAdditions.X.Y) -> instance, or nil plus the missing segment.
local function resolveDot(path: string): (any?, string?)
	local segs = splitPath((string.gsub(path, "%.", "/")))
	local cur: any = game
	for i, seg in ipairs(segs) do
		if cur == nil then
			return nil, table.concat(segs, ".", 1, i - 1)
		end
		cur = cur:FindFirstChild(seg)
	end
	if cur == nil then
		return nil, path
	end
	return cur, nil
end

-- Count children with a name in one parent: more than one is a duplicate anchor.
local function countNamed(parent: any, name: string): number
	local n = 0
	for _, c in ipairs(parent:GetChildren()) do
		if c.Name == name then
			n += 1
		end
	end
	return n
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

local function hexOfColor(c: any): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(math.max(0, math.min(255, c.R * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.G * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.B * 255 + 0.5)))
	)
end

-- ---------------------------------------------------------------------------- marker / idempotency
local marker = root:GetAttribute(MARKER)
local existingFolder = root:FindFirstChild(FOLDER)
if marker ~= nil then
	if marker ~= VERSION then
		error(string.format("MapAdditions has %s=%s but this script is %s; refusing to mix versions", MARKER, tostring(marker), VERSION))
	end
	if existingFolder == nil then
		error("marker present but Workspace/MapAddictions? Workspace/MapAdditions/" .. FOLDER .. " is missing; restore Place1.rbxl from git before re-applying")
	end
	-- Verify the full state before saying "already applied".
	local foundParts, foundReskins, foundBanners = 0, 0, 0
	for _, p in ipairs(data.newParts) do
		local inst = resolveDot(p.path)
		if inst == nil then
			error("marker present but new prop missing: " .. p.path .. "; restore Place1.rbxl from git")
		end
		foundParts += 1
	end
	for _, r in ipairs(data.reskins) do
		local inst = resolveDot(r.path)
		if inst == nil or (inst :: any):GetAttribute("ZDV80Touched") ~= true then
			error("marker present but reskinned host is not marked: " .. r.path .. "; restore Place1.rbxl from git")
		end
		foundReskins += 1
	end
	for _, b in ipairs(data.banners) do
		local inst = resolveDot(b.path)
		if inst == nil or (inst :: any):FindFirstChild(b.childName) == nil then
			error("marker present but wall banner missing: " .. b.path .. "; restore Place1.rbxl from git")
		end
		foundBanners += 1
	end
	print(string.format("[zonedress_v80] already applied (%s): %d new props, %d reskinned hosts, %d wall banners present, marker %s=%s. No changes written.", VERSION, foundParts, foundReskins, foundBanners, MARKER, VERSION))
	print(string.format("[zonedress_v80] place file untouched: %s", placePath))
	process.exit(0)
end
if existingFolder ~= nil then
	error("Workspace/MapAdditions/" .. FOLDER .. " exists without the marker; restore Place1.rbxl from git before applying")
end

-- ---------------------------------------------------------------------------- baseline + anchor validation
local function countWorkspaceParts(): number
	local n = 0
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

local baselineParts = countWorkspaceParts()
local expectedBaseline = data.baseline.workspaceParts
if baselineParts ~= expectedBaseline then
	error(string.format("baseline mismatch: place has %d workspace parts, spec expects %d (0.81.0 baseline). Apply on the 0.81.0 place.", baselineParts, expectedBaseline))
end
print(string.format("[zonedress_v80] %s %s", VERSION, if apply then "APPLY" else "DRY RUN"))
print(string.format("  baseline       : %d workspace parts (expected %d), runtime 893 -> total %d", baselineParts, expectedBaseline, data.baseline.partsTotal))

-- Reskin anchors: 24 dormant ZoneAtmos hosts.
local reskinTargets: { any } = {}
local seenReskin: { [string]: boolean } = {}
for _, r in ipairs(data.reskins) do
	local inst, missing = resolveDot(r.path)
	if inst == nil then
		error("anchor missing: " .. r.path .. " (stopped at " .. tostring(missing) .. ")")
	end
	local instAny: any = inst
	if not instAny:IsA("BasePart") then
		error("anchor invalid: " .. r.path .. " is a " .. instAny.ClassName .. ", expected BasePart")
	end
	if instAny.Name ~= r.host then
		error("anchor invalid: " .. r.path .. " name is " .. instAny.Name .. ", expected " .. r.host)
	end
	if seenReskin[r.path] then
		error("duplicate reskin anchor: " .. r.path)
	end
	seenReskin[r.path] = true
	local light = instAny:FindFirstChildOfClass("PointLight")
	if light == nil then
		error("anchor invalid: " .. r.path .. " has no PointLight child (ZoneAtmos host expected)")
	end
	table.insert(reskinTargets, instAny)
end

-- Banner anchor walls: 12 existing ZoneDeco run walls; check the wall is still where the spec expects.
local bannerTargets: { any } = {}
for _, b in ipairs(data.banners) do
	local inst, missing = resolveDot(b.path)
	if inst == nil then
		error("anchor missing: " .. b.path .. " (stopped at " .. tostring(missing) .. ")")
	end
	local wall: any = inst
	if not wall:IsA("BasePart") then
		error("anchor invalid: " .. b.path .. " is a " .. wall.ClassName .. ", expected BasePart")
	end
	local p = wall.CFrame.Position
	local s = wall.Size
	if math.abs(p.X - b.wall.x) > 0.05 or math.abs(p.Z - b.wall.z) > 0.05 then
		error(string.format("anchor moved: %s at (%.2f,%.2f), spec expects (%.2f,%.2f)", b.path, p.X, p.Z, b.wall.x, b.wall.z))
	end
	if math.abs(s.Z - b.wall.length) > 0.25 or math.abs(s.Y - b.wall.height) > 0.25 then
		error(string.format("anchor resized: %s is %.1f x %.1f, spec expects %.1f x %.1f", b.path, s.Z, s.Y, b.wall.length, b.wall.height))
	end
	table.insert(bannerTargets, wall)
end

-- New prop paths must be free.
for _, p in ipairs(data.newParts) do
	local existing = resolveDot(p.path)
	if existing ~= nil then
		error("anchor conflict: " .. p.path .. " already exists without the ZoneDressV80 marker")
	end
	local parentPath = string.match(p.path, "^(.*)%.[^%.]+$") or ""
	local parent = resolveDot(parentPath)
	if parent ~= nil and countNamed(parent, p.name) > 0 then
		error("duplicate anchor: " .. p.path)
	end
end

-- PerfLogic budget module (placed ModuleScript).
local replicatedStorage = game:GetService("ReplicatedStorage")
local perfLogic = replicatedStorage:FindFirstChild("PerfLogic")
if perfLogic == nil or perfLogic.ClassName ~= "ModuleScript" then
	error("anchor missing: ReplicatedStorage.PerfLogic ModuleScript")
end
local perfSource: string = (perfLogic :: any).Source
local function countPlain(haystack: string, needle: string): number
	local n, start = 0, 1
	while true do
		local i, j = string.find(haystack, needle, start, true)
		if i == nil then
			break
		end
		n += 1
		start = j + 1
	end
	return n
end
local perfOld = countPlain(perfSource, "parts = 2950,") == 1 and countPlain(perfSource, "drawCalls = 2950,") == 1
local perfNew = countPlain(perfSource, "parts = 3000,") == 1 and countPlain(perfSource, "drawCalls = 3000,") == 1
if not perfOld and not perfNew then
	error("anchor invalid: ReplicatedStorage.PerfLogic does not have parts = 2950,/drawCalls = 2950, or 3000,; refusing to edit it")
end
print(string.format("  PASS anchors    : %d reskin hosts, %d banner walls, 36 free prop paths, PerfLogic budget %s", #reskinTargets, #bannerTargets, if perfOld then "2950 -> 3000" else "already 3000"))

-- ---------------------------------------------------------------------------- helpers
local function attachTexture(part: any, tex: any, childName: string): any
	local existing = part:FindFirstChild(childName)
	if existing ~= nil and not existing:IsA("Texture") then
		existing:Destroy()
		existing = nil
	end
	local t = existing
	if t == nil then
		t = roblox.Instance.new("Texture")
		t.Name = childName
	end
	t.Face = roblox.Enum.NormalId[tex.face]
	t.TextureContent = roblox.Content.fromUri(tostring(tex.assetId))
	t.StudsPerTileU = tex.studsPerTileU
	t.StudsPerTileV = tex.studsPerTileV
	t.Color3 = parseHex(tex.tintHex or "#FFFFFF")
	t.Transparency = 0
	t:SetAttribute("ZDV80TextureKey", tex.key)
	t:SetAttribute("ZDV80AssetId", tostring(tex.assetId))
	if t.Parent ~= part then
		t.Parent = part
	end
	return t
end

local createdFolders, createdParts, reskinned, banners = 0, 0, 0, 0
local textureChildren, perfChanged = 0, 0

local function ensureFolder(parent: any, name: string): any
	for _, c in ipairs(parent:GetChildren()) do
		if c.Name == name then
			if c.ClassName == "Folder" or c.ClassName == "Model" then
				return c
			end
			error("anchor conflict: " .. c:GetFullName() .. " is a " .. c.ClassName .. ", expected Folder")
		end
	end
	local f = roblox.Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	createdFolders += 1
	return f
end

local dressRoot = ensureFolder(root, FOLDER)
dressRoot:SetAttribute(MARKER, true)
dressRoot:SetAttribute("Version", VERSION)
local zoneFolders: { [string]: any } = {}
for _, zid in ipairs(data.zoneOrder) do
	local zf = ensureFolder(dressRoot, "Zone_" .. zid)
	zf:SetAttribute("ZoneDressV80", true)
	zf:SetAttribute("ZoneId", zid)
	for _, z in ipairs(data.zones) do
		if z.id == zid then
			zf:SetAttribute("Title", z.title)
			zf:SetAttribute("Accent", z.accent.hex)
			break
		end
	end
	zoneFolders[zid] = zf
end

-- ---------------------------------------------------------------------------- 1. 36 new props (6 per zone)
for _, p in ipairs(data.newParts) do
	local zf = zoneFolders[p.zone]
	if zf == nil then
		error("unknown zone in spec: " .. tostring(p.zone))
	end
	local part = roblox.Instance.new("Part")
	part.Name = p.name
	part.Anchored = true
	part.Size = roblox.Vector3.new(p.size[1], p.size[2], p.size[3])
	part.CFrame = roblox.CFrame.new(p.pos[1], p.pos[2], p.pos[3])
		* roblox.CFrame.Angles(math.rad(p.rot[1] or 0), math.rad(p.rot[2] or 0), math.rad(p.rot[3] or 0))
	part.Shape = shapeOf(p.shape)
	part.Color = parseHex(p.colour)
	part.Material = materialOf(p.material)
	part.Transparency = p.transparency or 0
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = roblox.Enum.SurfaceType.Smooth
	part.BottomSurface = roblox.Enum.SurfaceType.Smooth
	part:SetAttribute("ZoneDressV80", true)
	part:SetAttribute("ZDV80Kind", "part")
	part:SetAttribute("ZDV80Zone", p.zone)
	part:SetAttribute("ZDV80Texture", if p.texture then p.texture.key else "")
	part:SetAttribute("ZDV80R15Ratio", p.silhouette.r15Ratio)
	part:SetAttribute("ZDV80Class", p.silhouette.class)
	part.Parent = zf
	createdParts += 1
	if p.texture then
		attachTexture(part, p.texture, "ZoneDressTex")
		textureChildren += 1
	end
end

-- ---------------------------------------------------------------------------- 2. 24 reskinned dormant host parts
for i, r in ipairs(data.reskins) do
	local part = reskinTargets[i]
	if part:GetAttribute("ZDV80Touched") ~= true then
		part:SetAttribute("ZDV80Old_Size", string.format("%.3f,%.3f,%.3f", part.Size.X, part.Size.Y, part.Size.Z))
		part:SetAttribute("ZDV80Old_Shape", tostring(part.Shape))
		part:SetAttribute("ZDV80Old_Colour", hexOfColor(part.Color))
		part:SetAttribute("ZDV80Old_Material", tostring(part.Material))
		part:SetAttribute("ZDV80Old_Transparency", part.Transparency)
		part:SetAttribute("ZDV80Old_CanCollide", part.CanCollide)
		part:SetAttribute("ZDV80Old_CanQuery", part.CanQuery)
		part:SetAttribute("ZDV80Old_CanTouch", part.CanTouch)
		part:SetAttribute("ZDV80Old_CastShadow", part.CastShadow)
		part:SetAttribute("ZDV80Touched", true)
	end
	part:SetAttribute("ZDV80Kind", "reskin")
	part:SetAttribute("ZDV80Zone", r.zone)
	part:SetAttribute("ZDV80Role", r.role)
	part:SetAttribute("ZDV80PropName", r.name)
	part.Anchored = true
	part.Size = roblox.Vector3.new(r.set.size[1], r.set.size[2], r.set.size[3])
	part.Shape = shapeOf(r.set.shape)
	part.Color = parseHex(r.set.colour)
	part.Material = materialOf(r.set.material)
	part.Transparency = r.set.transparency
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute("ZDV80Texture", if r.texture then r.texture.key else "")
	if r.texture then
		attachTexture(part, r.texture, r.texture.childName or "ZoneDressTex")
		textureChildren += 1
	else
		local stale = part:FindFirstChild("ZoneDressTex")
		if stale ~= nil then
			stale:Destroy()
		end
	end
	reskinned += 1
end

-- ---------------------------------------------------------------------------- 3. 12 wall banners (Texture on existing run walls)
for i, b in ipairs(data.banners) do
	local wall = bannerTargets[i]
	attachTexture(wall, b.texture, b.childName)
	wall:SetAttribute("ZDV80Banner", b.texture.key)
	wall:SetAttribute("ZDV80BannerZone", b.zone)
	textureChildren += 1
	banners += 1
end

-- ---------------------------------------------------------------------------- 4. PerfLogic budget 2950 -> 3000
if perfOld then
	local nextSource = string.gsub(perfSource, "parts = 2950,", "parts = 3000,", 1)
	nextSource = string.gsub(nextSource, "drawCalls = 2950,", "drawCalls = 3000,", 1)
	if countPlain(nextSource, "parts = 3000,") ~= 1 or countPlain(nextSource, "drawCalls = 3000,") ~= 1 then
		error("PerfLogic budget edit did not land exactly once; refusing to write")
	end
	(perfLogic :: any).Source = nextSource
	perfChanged = 1
else
	perfChanged = 0
end

-- ---------------------------------------------------------------------------- 5. marker + write
if createdParts ~= data.budget.newParts then
	error(string.format("new part count mismatch: created %d, expected %d", createdParts, data.budget.newParts))
end
if reskinned ~= data.budget.reskinnedParts then
	error(string.format("reskin count mismatch: %d, expected %d", reskinned, data.budget.reskinnedParts))
end
if banners ~= data.budget.banners then
	error(string.format("banner count mismatch: %d, expected %d", banners, data.budget.banners))
end
root:SetAttribute(MARKER, VERSION)
root:SetAttribute("ZDV80NewParts", createdParts)
root:SetAttribute("ZDV80Reskins", reskinned)
root:SetAttribute("ZDV80Banners", banners)

local afterParts = baselineParts + createdParts
print(string.format("  new folders    : %d (MapAdditions.%s + 6 Zone_pN)", createdFolders, FOLDER))
print(string.format("  new props      : %d Part + %d Texture children (12 tris each, 0 new asset ids)", createdParts, textureChildren))
print(string.format("  reskinned      : %d dormant ZoneAtmos host parts -> 2 curb lanterns + 2 lane glyphs per zone (0 new parts, PointLights kept)", reskinned))
print(string.format("  wall banners   : %d Texture children on existing ZoneDeco run walls (0 new parts)", banners))
print(string.format("  props placed   : %d (12 per zone x 6)", createdParts + reskinned + banners))
print(string.format("  PerfLogic      : budget parts/drawCalls 2950 -> 3000 (%s)", if perfChanged == 1 then "edited" else "already 3000"))
print(string.format("  after          : workspace %d parts, total %d / %d (margin %d); draw-call proxies %d / %d (margin %d)", afterParts, data.budget.partsTotalAfter, data.cap, data.cap - data.budget.partsTotalAfter, data.budget.drawCallProxiesAfter, data.cap, data.cap - data.budget.drawCallProxiesAfter))

if apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
