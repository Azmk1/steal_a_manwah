--!strict
-- measure_place.luau: read-only measurement of Place1.rbxl for the 0.44.0 perf pass.
-- Run from devtools/: lune run perfv44/measure_place.luau [placePath]
-- Prints counts per category: parts, draw-call groups, textures, lights, particle emitters,
-- scripts with per-frame work, workspace groups and zone detail/art counts.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "../Place1.rbxl"
for _, arg in ipairs(require("@lune/process").args) do
	if not string.find(arg, "^-") then
		placePath = arg
	end
end

local place = roblox.deserializePlace(fs.readFile(placePath))
local Workspace = place:FindFirstChild("Workspace") :: any
local MapAdditions = Workspace:FindFirstChild("MapAdditions") :: any

local function walk(root: any, fn: (any) -> ())
	fn(root)
	for _, d in ipairs(root:GetDescendants()) do
		fn(d)
	end
end

local function isPart(inst: any): boolean
	return inst:IsA("BasePart")
end

local out: { [string]: any } = {}

-- Whole place totals
local totalInstances, totalParts, totalScripts = 0, 0, 0
walk(place, function(d)
	totalInstances += 1
	if d:IsA("BasePart") then
		totalParts += 1
	end
	if d:IsA("LuaSourceContainer") then
		totalScripts += 1
	end
end)
out.place = { instances = totalInstances, parts = totalParts, scripts = totalScripts }
out.placeBytes = #fs.readFile(placePath)

-- Workspace groups (one level under MapAdditions and top level)
local groups: { any } = {}
for _, child in ipairs(Workspace:GetChildren()) do
	local parts, lights, emitters, images, decals, textures, guis = 0, 0, 0, 0, 0, 0, 0
	walk(child, function(d)
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		elseif d:IsA("ParticleEmitter") then
			emitters += 1
		elseif d:IsA("Decal") then
			decals += 1
		elseif d:IsA("Texture") then
			textures += 1
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
			images += 1
		elseif d:IsA("ScreenGui") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			guis += 1
		end
	end)
	table.insert(groups, {
		name = child.Name,
		className = child.ClassName,
		parts = parts,
		lights = lights,
		emitters = emitters,
		images = images,
		decals = decals,
		textures = textures,
		guis = guis,
	})
	if child.Name == "MapAdditions" then
		for _, sub in ipairs(child:GetChildren()) do
			local sp, sl, se, simg, sg, shadows, neon, transparent, touch, query, collide = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
			walk(sub, function(d)
				if d:IsA("BasePart") then
					sp += 1
					if d.CastShadow then
						shadows += 1
					end
					if d.Material == roblox.Enum.Material.Neon then
						neon += 1
					end
					if d.Transparency >= 0.99 then
						transparent += 1
					end
					if d.CanTouch then
						touch += 1
					end
					if d.CanQuery then
						query += 1
					end
					if d.CanCollide then
						collide += 1
					end
				elseif d:IsA("Light") then
					sl += 1
				elseif d:IsA("ParticleEmitter") then
					se += 1
				elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
					simg += 1
				elseif d:IsA("ScreenGui") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
					sg += 1
				end
			end)
			table.insert(groups, {
				name = "MapAdditions." .. sub.Name,
				className = sub.ClassName,
				parts = sp,
				lights = sl,
				emitters = se,
				images = simg,
				guis = sg,
				shadow = shadows,
				neon = neon,
				transparent = transparent,
				touch = touch,
				query = query,
				collide = collide,
			})
		end
	end
end
out.groups = groups

-- Workspace flags and classes
local wsStats = {
	parts = 0,
	part = 0,
	meshPart = 0,
	union = 0,
	wedge = 0,
	other = 0,
	shadow = 0,
	neon = 0,
	transparent = 0,
	touch = 0,
	query = 0,
	collide = 0,
	anchored = 0,
	lights = 0,
	pointLights = 0,
	spotLights = 0,
	surfaceLights = 0,
	emitters = 0,
	activeEmitters = 0,
	beams = 0,
	trails = 0,
	decals = 0,
	textures = 0,
	surfaceGuis = 0,
	billboardGuis = 0,
	screenGuis = 0,
	images = 0,
	uniqueImages = 0,
	meshes = 0,
}
local uniqueImages: { [string]: boolean } = {}
local wsScripts = {}
walk(Workspace, function(d)
	if d:IsA("BasePart") then
		wsStats.parts += 1
		if dClassName == "Part" then
			wsStats.part += 1
		elseif dClassName == "MeshPart" then
			wsStats.meshPart += 1
		elseif dClassName == "UnionOperation" then
			wsStats.union += 1
		elseif dClassName == "WedgePart" then
			wsStats.wedge += 1
		else
			wsStats.other += 1
		end
		if d.CastShadow then
			wsStats.shadow += 1
		end
		if d.Material == roblox.Enum.Material.Neon then
			wsStats.neon += 1
		end
		if d.Transparency >= 0.99 then
			wsStats.transparent += 1
		end
		if d.CanTouch then
			wsStats.touch += 1
		end
		if d.CanQuery then
			wsStats.query += 1
		end
		if d.CanCollide then
			wsStats.collide += 1
		end
		if d.Anchored then
			wsStats.anchored += 1
		end
	elseif d:IsA("Light") then
		wsStats.lights += 1
		if dClassName == "PointLight" then
			wsStats.pointLights += 1
		elseif dClassName == "SpotLight" then
			wsStats.spotLights += 1
		elseif dClassName == "SurfaceLight" then
			wsStats.surfaceLights += 1
		end
	elseif d:IsA("ParticleEmitter") then
		wsStats.emitters += 1
		if d.Enabled then
			wsStats.activeEmitters += 1
		end
	elseif d:IsA("Beam") then
		wsStats.beams += 1
	elseif d:IsA("Trail") then
		wsStats.trails += 1
	elseif d:IsA("Decal") then
		wsStats.decals += 1
		if d.Texture ~= "" then
			uniqueImages[d.Texture] = true
		end
	elseif d:IsA("Texture") then
		wsStats.textures += 1
		if d.Texture ~= "" then
			uniqueImages[d.Texture] = true
		end
	elseif d:IsA("SurfaceGui") then
		wsStats.surfaceGuis += 1
	elseif d:IsA("BillboardGui") then
		wsStats.billboardGuis += 1
	elseif d:IsA("ScreenGui") then
		wsStats.screenGuis += 1
	elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
		wsStats.images += 1
		if d.Image ~= "" then
			uniqueImages[d.Image] = true
		end
	elseif d:IsA("SpecialMesh") or d:IsA("BlockMesh") or d:IsA("CylinderMesh") or d:IsA("SphereMesh") then
		wsStats.meshes += 1
	elseif d:IsA("LuaSourceContainer") then
		table.insert(wsScripts, d:GetFullName())
	end
end)
local uniqueCount = 0
for _ in pairs(uniqueImages) do
	uniqueCount += 1
end
wsStats.uniqueImages = uniqueCount
out.workspace = wsStats
out.workspaceScripts = wsScripts

-- Texture / image count whole place (replicated only = outside ServerStorage)
local repImages: { [string]: boolean } = {}
local repImagesByClass: { [string]: number } = {}
local repLightCounts: { [string]: number } = {}
local repEmitterCount = 0
for _, top in ipairs(place:GetChildren()) do
	if top.Name == "ServerStorage" or top.Name == "ServerScriptService" then
		continue
	end
	walk(top, function(d)
		if d:IsA("Decal") or d:IsA("Texture") then
			local key = d.ClassName
			repImagesByClass[key] = (repImagesByClass[key] or 0) + 1
			local tex = d.Texture
			if type(tex) == "string" and tex ~= "" then
				repImages[tex] = true
			end
		elseif d:IsA("Sky") then
			repImagesByClass["Sky"] = (repImagesByClass["Sky"] or 0) + 1
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
			if d.Image ~= "" then
				repImages[d.Image] = true
			end
		elseif d:IsA("Light") then
			repLightCounts[d.ClassName] = (repLightCounts[d.ClassName] or 0) + 1
		elseif d:IsA("ParticleEmitter") then
			repEmitterCount += 1
		end
	end)
end
local repImageCount = 0
for _ in pairs(repImages) do
	repImageCount += 1
end
out.replicated = {
	uniqueImages = repImageCount,
	imagesByClass = repImagesByClass,
	lights = repLightCounts,
	emitters = repEmitterCount,
}

-- Sky and Lighting
local Lighting = place:FindFirstChild("Lighting") :: any
local sky = Lighting and Lighting:FindFirstChildOfClass("Sky")
out.lighting = {
	technology = tostring(Lighting and Lighting.Technology),
	globalShadows = Lighting and Lighting.GlobalShadows,
	skyStarCount = sky and sky.StarCount,
	skyTextures = if sky then {
		sky.SkyboxBk,
		sky.SkyboxDn,
		sky.SkyboxFt,
		sky.SkyboxLf,
		sky.SkyboxRt,
		sky.SkyboxUp,
	} else {},
}
out.streaming = {
	enabled = Workspace.StreamingEnabled,
	minRadius = Workspace.StreamingMinRadius,
	targetRadius = Workspace.StreamingTargetRadius,
}

-- ZoneDetail per zone
local ZoneDetail = MapAdditions and MapAdditions:FindFirstChild("ZoneDetail")
local zoneDetail: any = {}
if ZoneDetail then
	for _, zf in ipairs(ZoneDetail:GetChildren()) do
		local props = zf:FindFirstChild("Props")
		local treatment = zf:FindFirstChild("Treatment")
		local anchorCount = props and #props:GetChildren() or 0
		local treatmentParts, lights, treatmentNeon, accent = 0, 0, 0, 0
		if treatment then
			walk(treatment, function(d)
				if d:IsA("BasePart") then
					treatmentParts += 1
					if d.Material == roblox.Enum.Material.Neon then
						treatmentNeon += 1
					end
				elseif d:IsA("Light") then
					lights += 1
				end
			end)
		end
		local anchors = {}
		if props then
			for _, a in ipairs(props:GetChildren()) do
				table.insert(anchors, a.Name .. ":" .. tostring(a:GetAttribute("ArtKind")) .. ":" .. tostring(a:GetAttribute("SlowHide")))
			end
		end
		table.insert(zoneDetail, {
			name = zf.Name,
			props = anchorCount,
			treatmentParts = treatmentParts,
			treatmentNeon = treatmentNeon,
			lights = lights,
			anchors = anchors,
			children = #zf:GetChildren(),
		})
	end
end
out.zoneDetail = zoneDetail

local ZoneArt = MapAdditions and MapAdditions:FindFirstChild("ZoneArt")
local zoneArt: any = {}
if ZoneArt then
	for _, folder in ipairs(ZoneArt:GetChildren()) do
		local names = {}
		for _, a in ipairs(folder:GetChildren()) do
			table.insert(names, a.Name)
		end
		table.insert(zoneArt, { name = folder.Name, count = #names, anchors = names })
	end
end
out.zoneArt = zoneArt

print(serde.encode("json", out))
