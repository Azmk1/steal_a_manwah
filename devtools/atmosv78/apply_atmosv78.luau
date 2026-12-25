--!strict
-- apply_atmosv78.luau: Lighting and Atmosphere pass, 0.78.0 (Roblox v70). DRY RUN BY DEFAULT.
-- Run from devtools/: lune run atmosv78/apply_atmosv78.luau [placePath] [--apply]
--
-- What it does when you pass --apply (nothing is written without it):
--   1. Stores the SAFE ZONE profile (blue hour hub, what spawn shows) in Lighting, Sky,
--      Atmosphere, Bloom, SunRays and ColorGrade. DepthOfField stays off. The skybox ids and
--      LightingStyle / PrioritizeLightingQuality stay as they are (see the printed check).
--   2. Rebuilds Workspace.MapAdditions.ZoneAtmos: 7 zone folders (safe, p1..p6) with 4
--      invisible anchored 1x1x1 light host parts each (28 parts, +28 PointLights, Shadows off,
--      Enabled off). AtmosClient turns on only the current area's 4 lights.
--   3. Writes ReplicatedStorage.AtmosCatalog (from atmos_profiles.json) and
--      StarterPlayer.StarterPlayerScripts.AtmosClient (LocalScript, per-zone tween + SLOW MODE).
--   4. Lowers the six existing ZoneDetail zone lights (ZD_Light_pN, 0.43.0) from Brightness 1.4
--      to 1.0 so the 70-stud wash does not flatten the darker dusk profiles. Range 70, colour
--      and Shadows = false stay the same.
--   5. Checks every pre-existing Workspace BasePart keeps its exact position and size, and
--      prints the part / light counts against the 0.67.0 perf budget.
-- Idempotent: a second run with --apply prints "no changes" and does not write the place.
-- It does NOT change GameConfig.Version, prices, income, Speed, saves, remotes or the HUD.
-- The publisher chat bumps the version label and CHANGELOG on merge (see docs/ATMOS_V78.md).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local VERSION = "0.78.0"
local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif arg ~= "--dry-run" then
		placePath = arg
	end
end

local data = serde.decode("json", fs.readFile("atmosv78/atmos_profiles.json"))
local lights = data.lights
local safe = data.profiles.safe

local game = roblox.deserializePlace(fs.readFile(placePath))
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
if not StarterPlayerScripts then
	error("Missing StarterPlayer.StarterPlayerScripts")
end

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function parseHex(hex: string): any
	local h = string.gsub(hex, "#", "")
	return roblox.Color3.fromRGB(
		tonumber(string.sub(h, 1, 2), 16) or 255,
		tonumber(string.sub(h, 3, 4), 16) or 255,
		tonumber(string.sub(h, 5, 6), 16) or 255
	)
end

local function colorHex(c: any): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(c.R * 255 + 0.5),
		math.floor(c.G * 255 + 0.5),
		math.floor(c.B * 255 + 0.5)
	)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 0.0005
end

local function colorEq(a: any, b: any): boolean
	return math.floor(a.R * 255 + 0.5) == math.floor(b.R * 255 + 0.5)
		and math.floor(a.G * 255 + 0.5) == math.floor(b.G * 255 + 0.5)
		and math.floor(a.B * 255 + 0.5) == math.floor(b.B * 255 + 0.5)
end

local function clockString(hours: number): string
	local total = math.floor(hours * 60 + 0.5)
	local h = math.floor(total / 60)
	local m = total % 60
	return string.format("%02d:%02d:00", h, m)
end

local function fmtValue(v: any): string
	local t = typeof(v)
	if t == "Color3" then
		return colorHex(v)
	elseif t == "number" then
		return tostring(math.floor(v * 1000 + 0.5) / 1000)
	end
	return tostring(v)
end

local changed = 0

local function setProp(inst: any, prop: string, value: any, label: string)
	local ok, current = pcall(function()
		return inst[prop]
	end)
	if ok and current ~= nil then
		if typeof(value) == "Color3" and typeof(current) == "Color3" then
			if colorEq(current, value) then
				return
			end
		elseif typeof(value) == "number" and typeof(current) == "number" then
			if near(current, value) then
				return
			end
		elseif current == value then
			return
		end
	end
	changed += 1
	print(string.format("  %s.%s: %s -> %s", label, prop, if ok then fmtValue(current) else "nil", fmtValue(value)))
	if apply then
		inst[prop] = value
	end
end

-- ===== 1. Lighting, sky and post effects =====
print("== Lighting (safe zone profile stored in the place; AtmosClient blends zones) ==")

local sky = mustFind(Lighting, "Sky")
local atmosphere = mustFind(Lighting, "Atmosphere")
local bloom = mustFind(Lighting, "Bloom")
local sunRays = mustFind(Lighting, "SunRays")
local grade = mustFind(Lighting, "ColorGrade")
local dof = Lighting:FindFirstChild("DepthOfField")
if dof and dof.Enabled ~= false then
	changed += 1
	print("  DepthOfField.Enabled: true -> false")
	if apply then
		dof.Enabled = false
	end
end

setProp(Lighting, "ClockTime", safe.clockTime, "Lighting")
setProp(Lighting, "TimeOfDay", clockString(safe.clockTime), "Lighting")
setProp(Lighting, "Brightness", safe.brightness, "Lighting")
setProp(Lighting, "Ambient", parseHex(safe.ambient), "Lighting")
setProp(Lighting, "OutdoorAmbient", parseHex(safe.outdoorAmbient), "Lighting")
setProp(Lighting, "ExposureCompensation", safe.exposure, "Lighting")
setProp(Lighting, "EnvironmentDiffuseScale", safe.envDiffuse, "Lighting")
setProp(Lighting, "EnvironmentSpecularScale", safe.envSpec, "Lighting")
setProp(Lighting, "ShadowSoftness", safe.shadowSoftness, "Lighting")
setProp(Lighting, "FogColor", parseHex(safe.fogColor), "Lighting")
setProp(Lighting, "FogStart", safe.fogStart, "Lighting")
setProp(Lighting, "FogEnd", safe.fogEnd, "Lighting")

setProp(sky, "SunAngularSize", safe.sky.sunAngularSize, "Sky")
setProp(sky, "MoonAngularSize", safe.sky.moonAngularSize, "Sky")
setProp(sky, "StarCount", safe.sky.starCount, "Sky")
setProp(sky, "CelestialBodiesShown", safe.sky.celestialBodiesShown, "Sky")

setProp(atmosphere, "Density", safe.atmosphere.density, "Atmosphere")
setProp(atmosphere, "Offset", safe.atmosphere.offset, "Atmosphere")
setProp(atmosphere, "Glare", safe.atmosphere.glare, "Atmosphere")
setProp(atmosphere, "Haze", safe.atmosphere.haze, "Atmosphere")
setProp(atmosphere, "Color", parseHex(safe.atmosphere.color), "Atmosphere")
setProp(atmosphere, "Decay", parseHex(safe.atmosphere.decay), "Atmosphere")

setProp(bloom, "Enabled", safe.bloom.enabled, "Bloom")
setProp(bloom, "Intensity", safe.bloom.intensity, "Bloom")
setProp(bloom, "Size", safe.bloom.size, "Bloom")
setProp(bloom, "Threshold", safe.bloom.threshold, "Bloom")

setProp(sunRays, "Enabled", safe.sunRays.enabled, "SunRays")
setProp(sunRays, "Intensity", safe.sunRays.intensity, "SunRays")
setProp(sunRays, "Spread", safe.sunRays.spread, "SunRays")

setProp(grade, "Enabled", safe.grade.enabled, "ColorGrade")
setProp(grade, "Brightness", safe.grade.brightness, "ColorGrade")
setProp(grade, "Contrast", safe.grade.contrast, "ColorGrade")
setProp(grade, "Saturation", safe.grade.saturation, "ColorGrade")
setProp(grade, "TintColor", parseHex(safe.grade.tintColor), "ColorGrade")

-- Non-scriptable lighting mode: report only (AtmosClient never touches these at runtime).
local tech = tostring((Lighting :: any).Technology)
local style = tostring((Lighting :: any).LightingStyle)
local prioritize = tostring((Lighting :: any).PrioritizeLightingQuality)
print(string.format("LIGHTING MODE: Technology=%s LightingStyle=%s PrioritizeLightingQuality=%s (keep ShadowMap / Soft / true)", tech, style, prioritize))
print(
	string.format(
		"SKY ASSETS (unchanged, no new uploads): Bk/Ft/Lf/Rt=%s Dn=%s Up=%s Sun=%s Moon=%s",
		tostring(sky.SkyboxBk),
		tostring(sky.SkyboxDn),
		tostring(sky.SkyboxUp),
		tostring(sky.SunTextureId),
		tostring(sky.MoonTextureId)
	)
)

-- ===== 2. ZoneAtmos: 28 accent glow lights =====
print("== ZoneAtmos accent glow lights ==")
local mapAdditions = mustFind(Workspace, "MapAdditions")
local ZONE_KEYS = { "safe", "p1", "p2", "p3", "p4", "p5", "p6" }

local function buildZoneAtmos(): any
	local root = roblox.Instance.new("Folder")
	root.Name = "ZoneAtmos"
	root:SetAttribute("AtmosVersion", VERSION)
	local folders: { [string]: any } = {}
	for _, key in ipairs(ZONE_KEYS) do
		local zoneFolder = roblox.Instance.new("Folder")
		zoneFolder.Name = key
		zoneFolder.Parent = root
		folders[key] = zoneFolder
	end
	for _, spec in ipairs(lights) do
		local part = roblox.Instance.new("Part")
		part.Name = spec.name
		part.Anchored = true
		part.Size = roblox.Vector3.new(1, 1, 1)
		part.CFrame = roblox.CFrame.new(spec.x, spec.y, spec.z)
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = roblox.Enum.Material.SmoothPlastic
		part.TopSurface = roblox.Enum.SurfaceType.Smooth
		part.BottomSurface = roblox.Enum.SurfaceType.Smooth
		part:SetAttribute("AtmosLight", true)
		part:SetAttribute("AtmosZone", spec.zone)
		part:SetAttribute("AtmosRole", spec.role)
		part.Parent = folders[spec.zone]
		local light = roblox.Instance.new("PointLight")
		light.Name = "Glow"
		light.Color = parseHex(spec.color)
		light.Brightness = spec.brightness
		light.Range = spec.range
		light.Shadows = spec.shadows == true
		light.Enabled = false
		light.Parent = part
	end
	return root
end

local function pget(inst: any, prop: string): any
	local ok, v = pcall(function()
		return inst[prop]
	end)
	if ok then
		return v
	end
	return nil
end

local function folderMatches(root: any): boolean
	if root == nil or not root:IsA("Folder") then
		return false
	end
	if pget(root, "Name") ~= "ZoneAtmos" then
		return false
	end
	local attrOk, attr = pcall(function()
		return root:GetAttribute("AtmosVersion")
	end)
	if not attrOk or attr ~= VERSION then
		return false
	end
	if #root:GetChildren() ~= #ZONE_KEYS then
		return false
	end
	local expectedPerZone: { [string]: number } = {}
	for _, spec in ipairs(lights) do
		expectedPerZone[spec.zone] = (expectedPerZone[spec.zone] or 0) + 1
		local zoneFolder = root:FindFirstChild(spec.zone)
		if not zoneFolder or not zoneFolder:IsA("Folder") then
			return false
		end
		local part = zoneFolder:FindFirstChild(spec.name)
		if not part or not part:IsA("Part") then
			return false
		end
		local cf = pget(part, "CFrame")
		if not cf then
			return false
		end
		local pos = cf.Position
		if not (near(pos.X, spec.x) and near(pos.Y, spec.y) and near(pos.Z, spec.z)) then
			return false
		end
		if pget(part, "Transparency") ~= 1 or pget(part, "Anchored") ~= true then
			return false
		end
		if pget(part, "CanCollide") ~= false or pget(part, "CanQuery") ~= false or pget(part, "CanTouch") ~= false then
			return false
		end
		if pget(part, "CastShadow") ~= false then
			return false
		end
		local light = part:FindFirstChildOfClass("PointLight")
		if not light then
			return false
		end
		local color = pget(light, "Color")
		if not color or not colorEq(color, parseHex(spec.color)) then
			return false
		end
		if not near(pget(light, "Brightness") or -1, spec.brightness) then
			return false
		end
		if not near(pget(light, "Range") or -1, spec.range) then
			return false
		end
		if pget(light, "Shadows") ~= false or pget(light, "Enabled") ~= false then
			return false
		end
		if #part:GetChildren() ~= 1 then
			return false
		end
	end
	for _, key in ipairs(ZONE_KEYS) do
		local zoneFolder = root:FindFirstChild(key)
		if not zoneFolder or #zoneFolder:GetChildren() ~= (expectedPerZone[key] or 0) then
			return false
		end
	end
	return true
end

-- Snapshot every existing Workspace BasePart outside ZoneAtmos (world check).
type PartSnap = { part: any, name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number }
local beforeParts: { PartSnap } = {}
local oldZoneAtmos = mapAdditions:FindFirstChild("ZoneAtmos")
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		local insideNew = false
		if oldZoneAtmos then
			local up: any = d
			while up ~= nil and up ~= Workspace do
				if up == oldZoneAtmos then
					insideNew = true
					break
				end
				up = up.Parent
			end
		end
		if not insideNew then
			local cf = pget(d, "CFrame")
			local size = pget(d, "Size")
			table.insert(beforeParts, {
				part = d,
				name = tostring(d.Name),
				x = cf.Position.X,
				y = cf.Position.Y,
				z = cf.Position.Z,
				sx = size.X,
				sy = size.Y,
				sz = size.Z,
			})
		end
	end
end
local lightsBefore = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("Light") then
		local insideNew = false
		if oldZoneAtmos then
			local up: any = d
			while up ~= nil and up ~= Workspace do
				if up == oldZoneAtmos then
					insideNew = true
					break
				end
				up = up.Parent
			end
		end
		if not insideNew then
			lightsBefore += 1
		end
	end
end

if folderMatches(oldZoneAtmos) then
	print("  ZoneAtmos already matches (7 folders, 28 lights, version " .. VERSION .. ")")
else
	changed += 1
	print(string.format("  rebuild MapAdditions.ZoneAtmos: 7 folders, %d light host parts (%d new PointLights)", #lights, #lights))
	if apply then
		if oldZoneAtmos then
			oldZoneAtmos:Destroy()
		end
		local built = buildZoneAtmos()
		built.Parent = mapAdditions
	end
end

-- ===== 2b. Existing ZoneDetail zone lights: lower the 70-stud wash =====
print("== Existing zone lights (ZoneDetail ZD_Light_pN) ==")
local zoneDetail = mapAdditions:FindFirstChild("ZoneDetail")
if zoneDetail then
	local zoneLightBrightness = tonumber(data.zoneLightBrightness) or 1.0
	for _, d in ipairs(zoneDetail:GetDescendants()) do
		if string.match(d.Name, "^ZD_Light_p%d$") then
			local light = d:FindFirstChildOfClass("PointLight")
			if light then
				setProp(light, "Brightness", zoneLightBrightness, d.Name)
			end
		end
	end
else
	print("  ZoneDetail folder missing: skipped (run zonedetail/apply_zonedetail_v43.luau first)")
end

-- ===== 3. Scripts =====
print("== Scripts ==")
local catalogSource = fs.readFile("atmosv78/ReplicatedStorage.AtmosCatalog.luau")
local clientSource = fs.readFile("atmosv78/StarterPlayer.StarterPlayerScripts.AtmosClient.luau")

local function putScript(parent: any, name: string, className: string, source: string)
	local inst = parent:FindFirstChild(name)
	if inst and not inst:IsA(className) then
		changed += 1
		print(string.format("  replace %s [%s] with %s", name, tostring(inst.ClassName), className))
		if apply then
			inst:Destroy()
			inst = nil
		else
			return
		end
	end
	if not inst then
		changed += 1
		print(string.format("  add %s [%s] in %s (%d bytes)", name, className, parent:GetFullName(), #source))
		if apply then
			local created = roblox.Instance.new(className)
			created.Name = name
			created.Source = source
			created.Parent = parent
		end
		return
	end
	if inst.Source ~= source then
		changed += 1
		print(string.format("  update source of %s in %s (%d bytes)", name, parent:GetFullName(), #source))
		if apply then
			inst.Source = source
		end
	end
end

putScript(ReplicatedStorage, "AtmosCatalog", "ModuleScript", catalogSource)
putScript(StarterPlayerScripts, "AtmosClient", "LocalScript", clientSource)

-- ===== 4. World check and counts =====
local moved, resized, gone = 0, 0, 0
local firstBad: string? = nil
for _, e in ipairs(beforeParts) do
	local p = e.part
	if p.Parent == nil then
		gone += 1
		firstBad = firstBad or (e.name .. " (removed)")
	else
		local cf = pget(p, "CFrame")
		local size = pget(p, "Size")
		if not (near(cf.Position.X, e.x) and near(cf.Position.Y, e.y) and near(cf.Position.Z, e.z)) then
			moved += 1
			firstBad = firstBad or (e.name .. " moved")
		elseif not (near(size.X, e.sx) and near(size.Y, e.sy) and near(size.Z, e.sz)) then
			resized += 1
			firstBad = firstBad or (e.name .. " resized")
		end
	end
end
if apply and (moved > 0 or resized > 0 or gone > 0) then
	error("World check failed: " .. tostring(firstBad))
end

local savedPartsAfter = 0
local lightsAfter = 0
local newAtmosParts = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		savedPartsAfter += 1
		local up: any = d
		while up ~= nil and up ~= Workspace do
			if up.Name == "ZoneAtmos" and up.ClassName == "Folder" then
				newAtmosParts += 1
				break
			end
			up = up.Parent
		end
	end
	if d:IsA("Light") then
		lightsAfter += 1
	end
end
local RUNTIME_PARTS = 893 -- docs/PERF_V67.md: zone art, detail props, landmarks, base props, helper rigs
local savedBefore = #beforeParts
print(
	string.format(
		"WORLD CHECK: %d protected BaseParts, %d moved, %d resized, %d removed; ZoneAtmos parts planned %d",
		#beforeParts,
		moved,
		resized,
		gone,
		#lights
	)
)
print(
	string.format(
		"PARTS: saved Workspace %d -> %d (+%d), runtime %d, total %d / 3000 cap",
		savedBefore,
		savedBefore + #lights,
		#lights,
		RUNTIME_PARTS,
		savedBefore + #lights + RUNTIME_PARTS
	)
)
print(string.format("LIGHTS: saved Workspace %d -> %d (+%d, all Shadows=false, Enabled=false at rest)", lightsBefore, lightsBefore + #lights, #lights))
if apply then
	print(string.format("ZoneAtmos light host parts in place: %d, saved Workspace lights in place: %d", newAtmosParts, lightsAfter))
end

if not apply then
	print(string.format("DRY RUN: %d planned changes. Re-run with --apply to write %s.", changed, placePath))
	return
end
if changed == 0 then
	print("no changes (already applied): place not written")
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d changes, %s)", placePath, changed, VERSION))
