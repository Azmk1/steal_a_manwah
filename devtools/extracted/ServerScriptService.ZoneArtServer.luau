--!strict
-- scale_v80: placeEntry scales ZoneArtCatalog / ZoneDetailCatalog models by ReplicatedStorage.ScaleV80 about the ground centre
-- ZoneArtServer: server-side loader for the six zone landmarks and the 27 zone props.
-- Each placement in ReplicatedStorage.ZoneArtCatalog has an anchor Model in
-- Workspace.MapAdditions.ZoneArt (named by its key, with the same attributes). This script loads
-- the uploaded static Model asset once, sets Anchored on every BasePart, turns the glow parts
-- to Neon, puts the plain-text zone title on each sign Panel and slowly pulses the p6 PortalGlow.
-- If an asset fails to load, a simple non-colliding plinth stays at the spot and one warning logs.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local PerfLogic = require(ReplicatedStorage:WaitForChild("PerfLogic"))
local catalog = require(ReplicatedStorage:WaitForChild("ZoneArtCatalog")) :: any
local ScaleV80 = require(ReplicatedStorage:WaitForChild("ScaleV80")) :: any -- scale-v80

local ZoneArtServer = {}

local warned: { [string]: boolean } = {}

-- 0.44.0 perf pass: per-zone light and mote caps (a zone folder keeps at most MaxZoneLights).
local zoneLights: { [Instance]: number } = {}
local zoneMotes: { [Instance]: number } = {}

local function capZoneExtras(model: Instance, anchor: Instance)
	local zoneFolder = anchor.Parent or anchor
	local lights: { Light } = {}
	local emitters: { ParticleEmitter } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Light") then
			table.insert(lights, d)
		elseif d:IsA("ParticleEmitter") then
			table.insert(emitters, d)
		end
	end
	local usedLights = zoneLights[zoneFolder] or 0
	for _, light in ipairs(lights) do
		if usedLights >= PerfLogic.MaxZoneLights then
			light:Destroy()
		else
			usedLights += 1
		end
	end
	zoneLights[zoneFolder] = usedLights
	local usedMotes = zoneMotes[zoneFolder] or 0
	for _, emitter in ipairs(emitters) do
		emitter.Rate = PerfLogic.moteRate(emitter.Rate, PerfLogic.MaxZoneMotes)
		if usedMotes >= PerfLogic.MaxMotesPerZoneModels then
			emitter:Destroy()
		else
			usedMotes += 1
		end
	end
	zoneMotes[zoneFolder] = usedMotes
end

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[ZoneArt] " .. message)
end

local function findAnchor(key: string): Model?
	local mapAdditions = PerfLogic.guardChild(Workspace, "MapAdditions", "Model", function(message: string)
		if warn ~= nil then
			warn(message)
		end
	end)
	local root = mapAdditions
		and PerfLogic.guardChild(mapAdditions, "ZoneArt", "Folder", function(message: string)
			if warn ~= nil then
				warn(message)
			end
		end)
	if root then
		for _, folderName in ipairs({ "Landmarks", "ZoneProps", "BaseProps" }) do
			local folder = root:FindFirstChild(folderName)
			local anchor = folder and folder:FindFirstChild(key)
			if anchor and anchor:IsA("Model") then
				return anchor
			end
		end
	end
	-- Zone detail repeat props live in MapAdditions.ZoneDetail.Zone_pN.Props (0.43.0).
	local detail = mapAdditions and mapAdditions:FindFirstChild("ZoneDetail")
	if detail then
		for _, zoneFolder: any in ipairs(detail:GetChildren()) do
			local props = zoneFolder:FindFirstChild("Props")
			local anchor = props and props:FindFirstChild(key)
			if anchor and anchor:IsA("Model") then
				return anchor
			end
		end
	end
	return nil
end

local function bottomCenter(model: Model): Vector3
	local base = model:FindFirstChild("Base", true)
	if base and base:IsA("BasePart") then
		local pos = base.CFrame.Position
		return Vector3.new(pos.X, pos.Y - base.Size.Y * 0.5, pos.Z)
	end
	local ok, cf, size = pcall(function()
		return model:GetBoundingBox()
	end)
	if ok and typeof(cf) == "CFrame" and typeof(size) == "Vector3" then
		return Vector3.new(cf.Position.X, cf.Position.Y - size.Y * 0.5, cf.Position.Z)
	end
	return Vector3.new(0, 0, 0)
end

local function applyPanelText(panel: BasePart, text: string)
	for _, child in ipairs(panel:GetChildren()) do
		if child:IsA("SurfaceGui") then
			child:Destroy()
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ZoneArtPanel"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Parent = panel
	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextWrapped = true
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
	label.TextStrokeTransparency = 0.7
	label.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.Parent = label
end

local function pulsePortal(part: BasePart)
	local info = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	pcall(function()
		part.Transparency = 0.05
		local tween = TweenService:Create(part, info, { Transparency = 0.45 })
		tween:Play()
	end)
end

local function simpleFallback(entry: any, parent: Instance)
	local part = Instance.new("Part")
	part.Name = "Base"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = Vector3.new(entry.width, 0.8, entry.depth)
	part.Position = Vector3.new(entry.x, entry.y + 0.4, entry.z)
	part.Color = Color3.fromRGB(18, 36, 72)
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
end

local function placeEntry(entry: any)
	local anchor = findAnchor(entry.key)
	if not anchor then
		warnOnce("anchor:" .. entry.key, "missing anchor for " .. entry.key)
		return
	end
	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(entry.assetId)
	end)
	if not ok or typeof(loaded) ~= "Instance" then
		warnOnce(
			"load:" .. tostring(entry.key),
			"LoadAsset("
				.. tostring(entry.assetId)
				.. ") failed for "
				.. tostring(entry.key)
				.. ": "
				.. tostring(loaded)
		)
		simpleFallback(entry, anchor)
		anchor:SetAttribute("ArtFallback", true)
		return
	end
	local loadedInstance = loaded :: Instance
	local model = Instance.new("Model")
	model.Name = "Model_" .. tostring(entry.key)
	local glow: { [string]: boolean } = {}
	local glowNames: { string } = entry.glowParts or {}
	for _, partName in ipairs(glowNames) do
		glow[partName] = true
	end
	local parts: { BasePart } = {}
	for _, d in ipairs(loadedInstance:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		warnOnce(
			"empty:" .. tostring(entry.key),
			"asset " .. tostring(entry.assetId) .. " has no parts for " .. tostring(entry.key)
		)
		loadedInstance:Destroy()
		simpleFallback(entry, anchor)
		anchor:SetAttribute("ArtFallback", true)
		return
	end
	for _, part in ipairs(parts) do
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
				child:Destroy()
			end
		end
		part.Anchored = true
		if entry.kind == "emblem" then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
		if glow[part.Name] then
			part.Material = Enum.Material.Neon
		end
		part.Parent = model
	end
	loadedInstance:Destroy()

	-- scale-v80-begin: uniform scale about the ground centre (factors: ReplicatedStorage.ScaleV80)
	local artScale = 1
	local scaleOk, scaleValue = pcall(function()
		return ScaleV80.zoneArtScale(entry)
	end)
	if scaleOk and typeof(scaleValue) == "number" and scaleValue ~= 1 then
		artScale = scaleValue
	end
	if artScale ~= 1 then
		local base = bottomCenter(model)
		for _, part in ipairs(parts) do
			part.Size = part.Size * artScale
			part.Position = base + (part.Position - base) * artScale
		end
	end
	-- scale-v80-end

	local target = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, math.rad(entry.yaw), 0)
	model:PivotTo(target)
	local measured = bottomCenter(model)
	local shift = Vector3.new(entry.x, entry.y, entry.z) - measured
	if shift.Magnitude > 0.001 then
		model:PivotTo(model:GetPivot() + shift)
	end
	model.Parent = anchor
	capZoneExtras(model, anchor)
	anchor:SetAttribute("ArtLoaded", true)

	if entry.panel and entry.text then
		local panel = model:FindFirstChild("Panel", true)
		if panel and panel:IsA("BasePart") then
			applyPanelText(panel, entry.text)
		end
	end
	if entry.portal then
		local portal = model:FindFirstChild("PortalGlow", true)
		if portal and portal:IsA("BasePart") then
			pulsePortal(portal)
		end
	end
end

local function placeAsync(entry: any)
	task.spawn(function()
		local ok, err = pcall(placeEntry, entry)
		if not ok then
			warnOnce("entry:" .. entry.key, "placement failed for " .. entry.key .. ": " .. tostring(err))
		end
	end)
end

-- Load all 33 placed ZoneArt models plus the 36 zone detail repeat props in parallel at
-- server start; each finishes on its own.
function ZoneArtServer.start()
	local count = 0
	for _, entry in ipairs(catalog.placements()) do
		count += 1
		placeAsync(entry)
	end
	local detail = ReplicatedStorage:FindFirstChild("ZoneDetailCatalog")
	if detail and detail:IsA("ModuleScript") then
		local detailCatalog = require(detail) :: any
		for _, zone in ipairs((detailCatalog.ZoneList or {}) :: { any }) do
			for _, entry in ipairs(zone.repeatProps or {}) do
				count += 1
				placeAsync(entry)
			end
		end
	end
	return count
end

ZoneArtServer.start()

return ZoneArtServer
