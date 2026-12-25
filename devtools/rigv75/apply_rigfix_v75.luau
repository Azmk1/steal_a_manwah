--!strict
-- apply_rigfix_v75.luau: 0.75.0 R15 Rig Audit place patch (place owner only).
-- 1. Deletes the dormant ServerStorage.LegacyTemplate folder (old 3rd-party kit with 31 R6
--    Humanoid rigs; no active script references it, ServerStorage does not replicate).
-- 2. Rebuilds the HatchServer part-built fallback unit rig as a standard R15 rig
--    (16 R15 parts, 15 canonical Motor6D joints, Humanoid RigType R15, Animator).
-- 3. Rebuilds the HudClient UnitFallback preview stand-in with the 16 standard R15 part names.
-- 4. Bumps GameConfig.Version 0.74.0 -> 0.75.0.
-- Idempotent: a second run finds the R15 RIG V75 marker and changes nothing.
-- Run from devtools/: lune run rigv75/apply_rigfix_v75.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local PLACE_PATH = "../Place1.rbxl"
local MARKER = "R15 RIG V75"

local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
local serverStorage = game:GetService("ServerStorage")
local serverScriptService = game:GetService("ServerScriptService")
local starterGui = game:GetService("StarterGui")
local replicatedStorage = game:GetService("ReplicatedStorage")

local changed = false
local notes: { string } = {}

-- 1. Remove dormant LegacyTemplate (old R6 kit).
local legacy = serverStorage:FindFirstChild("LegacyTemplate")
if legacy then
	local count = 0
	local r6 = 0
	for _, d in ipairs(legacy:GetDescendants()) do
		count += 1
		if d.ClassName == "Humanoid" and string.find(tostring(d.RigType), "R6", 1, true) then
			r6 += 1
		end
	end
	legacy:Destroy()
	changed = true
	table.insert(notes, `removed ServerStorage.LegacyTemplate ({count} instances, {r6} R6 Humanoids)`)
else
	table.insert(notes, "ServerStorage.LegacyTemplate already absent")
end

-- 2. HatchServer part-built fallback unit rig -> standard R15 rig.
local hatchServer = serverScriptService:FindFirstChild("HatchServer", true)
if not hatchServer or not hatchServer:IsA("ModuleScript") then
	error("RIG FIX V75: ServerScriptService.HatchServer ModuleScript not found")
end
local hsSrc = hatchServer.Source
if string.find(hsSrc, MARKER, 1, true) then
	table.insert(notes, "HatchServer fallback rig already R15")
else
	local startMarker = "-- ===== Part-built fallback rig (used when the unitpipe Model asset cannot be loaded) ====="
	local endMarker = "\n\nfunction HatchServer.init(ctx)"
	local s = string.find(hsSrc, startMarker, 1, true)
	if not s then
		error("RIG FIX V75: HatchServer fallback rig start anchor not found")
	end
	local e = string.find(hsSrc, endMarker, s, true)
	if not e then
		error("RIG FIX V75: HatchServer fallback rig end anchor not found")
	end
	local newBlock = [==[-- ===== Part-built fallback rig: standard R15 (R15 RIG V75) =====
-- Used only when the new R15 unit module, legacy R15 module and old fallback module all fail.
local function buildFallbackRig(rarity)
	local tint = RARITY_COLORS[rarity] or RARITY_COLORS.Common
	local skin = Color3.fromRGB(245, 214, 184)
	local dark = Color3.fromRGB(28, 36, 56)
	local rig = Instance.new("Model")
	rig.Name = "UnitRig"
	local FALLBACK_R15 = {
		{ name = "HumanoidRootPart", parent = nil, joint = nil, size = { 2, 2, 1 }, center = { 0, 3.1924, 0 }, c0 = nil, c1 = nil, group = "root" },
		{ name = "LowerTorso", parent = "HumanoidRootPart", joint = "Root", size = { 1.9914, 0.4007, 1.004 }, center = { 0, 2.3924, 0 }, c0 = { 0, -1, 0 }, c1 = { 0, -0.2, 0 }, group = "torso" },
		{ name = "UpperTorso", parent = "LowerTorso", joint = "Waist", size = { 1.9432, 1.698, 1.004 }, center = { 0, 3.4414, 0 }, c0 = { 0, 0.2, 0 }, c1 = { 0, -0.849, 0 }, group = "torso" },
		{ name = "Head", parent = "UpperTorso", joint = "Neck", size = { 1.159, 1.182, 1.1606 }, center = { 0, 4.8662, 0 }, c0 = { 0, 0.849, 0 }, c1 = { 0, -0.5758, 0 }, group = "skin" },
		{ name = "LeftUpperArm", parent = "UpperTorso", joint = "LeftShoulder", size = { 1.0011, 1.2416, 1.0019 }, center = { -1.4721, 3.62, 0 }, c0 = { -0.9716, 0.5975, 0 }, c1 = { 0.5005, 0.4189, 0 }, group = "tint" },
		{ name = "LeftLowerArm", parent = "LeftUpperArm", joint = "LeftElbow", size = { 1.0011, 1.1175, 1.0019 }, center = { -1.4721, 2.9903, 0 }, c0 = { 0.0005, -0.3549, 0 }, c1 = { 0.0005, 0.2748, 0 }, group = "tint" },
		{ name = "LeftHand", parent = "LeftLowerArm", joint = "LeftWrist", size = { 0.9843, 0.3158, 1.0283 }, center = { -1.4721, 2.3265, 0 }, c0 = { 0.0005, -0.5322, 0 }, c1 = { 0.0005, 0.1316, 0 }, group = "tint" },
		{ name = "RightUpperArm", parent = "UpperTorso", joint = "RightShoulder", size = { 1.0011, 1.2416, 1.0019 }, center = { 1.4721, 3.62, 0 }, c0 = { 0.9716, 0.5975, 0 }, c1 = { -0.5005, 0.4189, 0 }, group = "tint" },
		{ name = "RightLowerArm", parent = "RightUpperArm", joint = "RightElbow", size = { 1.0011, 1.1175, 1.0019 }, center = { 1.4721, 2.9903, 0 }, c0 = { 0, -0.355, 0 }, c1 = { 0, 0.2747, 0 }, group = "tint" },
		{ name = "RightHand", parent = "RightLowerArm", joint = "RightWrist", size = { 0.9843, 0.3158, 1.0283 }, center = { 1.4721, 2.3265, 0 }, c0 = { 0, -0.5322, 0 }, c1 = { 0, 0.1316, 0 }, group = "tint" },
		{ name = "LeftUpperLeg", parent = "LowerTorso", joint = "LeftHip", size = { 0.9928, 1.3629, 0.9727 }, center = { -0.5, 1.721, 0 }, c0 = { -0.5, -0.2, 0 }, c1 = { 0, 0.4714, 0 }, group = "dark" },
		{ name = "LeftLowerLeg", parent = "LeftUpperLeg", joint = "LeftKnee", size = { 0.9928, 1.3007, 0.9728 }, center = { -0.5, 0.8585, 0 }, c0 = { 0, -0.4493, 0 }, c1 = { 0, 0.4132, 0 }, group = "dark" },
		{ name = "LeftFoot", parent = "LeftLowerLeg", joint = "LeftAnkle", size = { 1.0089, 0.312, 1.0011 }, center = { -0.5, 0.156, 0 }, c0 = { 0, -0.5965, 0 }, c1 = { 0, 0.106, 0 }, group = "dark" },
		{ name = "RightUpperLeg", parent = "LowerTorso", joint = "RightHip", size = { 0.9928, 1.3629, 0.9727 }, center = { 0.5, 1.721, 0 }, c0 = { 0.5, -0.2, 0 }, c1 = { 0, 0.4714, 0 }, group = "dark" },
		{ name = "RightLowerLeg", parent = "RightUpperLeg", joint = "RightKnee", size = { 0.9928, 1.3007, 0.9728 }, center = { 0.5, 0.8584, 0 }, c0 = { 0, -0.4492, 0 }, c1 = { 0, 0.4134, 0 }, group = "dark" },
		{ name = "RightFoot", parent = "RightLowerLeg", joint = "RightAnkle", size = { 1.0089, 0.312, 1.0011 }, center = { 0.5, 0.1559, 0 }, c0 = { 0, -0.5965, 0 }, c1 = { 0, 0.106, 0 }, group = "dark" },
	}
	local parts: { [string]: Part } = {}
	local function skinColor(group: string): Color3
		if group == "root" then
			return dark
		elseif group == "skin" then
			return skin
		elseif group == "tint" then
			return tint
		elseif group == "torso" then
			return tint
		end
		return dark
	end
	for _, p in ipairs(FALLBACK_R15) do
		local part = Instance.new("Part")
		part.Name = p.name
		part.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Color = skinColor(p.group)
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = if p.group == "root" then 1 else 0
		part.CFrame = CFrame.new(p.center[1], p.center[2], p.center[3])
		part.Parent = rig
		parts[p.name] = part
	end
	-- Acc_Hair keeps the old dark hair silhouette on the new standard R15 head.
	local hair = Instance.new("Part")
	hair.Name = "Acc_Hair"
	hair.Size = Vector3.new(1.34, 0.5, 1.34)
	hair.CanCollide = false
	hair.CanTouch = false
	hair.CanQuery = false
	hair.TopSurface = Enum.SurfaceType.Smooth
	hair.BottomSurface = Enum.SurfaceType.Smooth
	hair.Color = dark
	hair.Material = Enum.Material.SmoothPlastic
	hair.CFrame = CFrame.new(0, 5.25, 0)
	hair.Parent = rig
	local hairWeld = Instance.new("WeldConstraint")
	hairWeld.Part0 = parts.Head
	hairWeld.Part1 = hair
	hairWeld.Parent = parts.Head
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2.1924
	humanoid.Parent = rig
	local animator = Instance.new("Animator")
	animator.Parent = humanoid
	rig.PrimaryPart = parts.HumanoidRootPart
	rig.WorldPivot = parts.HumanoidRootPart.CFrame
	local jointObjs: { [string]: Motor6D } = {}
	for _, p in ipairs(FALLBACK_R15) do
		if p.parent ~= nil and p.joint ~= nil then
			local m = Instance.new("Motor6D")
			m.Name = p.joint
			m.Part0 = parts[p.parent]
			m.Part1 = parts[p.name]
			m.C0 = CFrame.new(p.c0[1], p.c0[2], p.c0[3])
			m.C1 = CFrame.new(p.c1[1], p.c1[2], p.c1[3])
			m.Parent = m.Part0
			jointObjs[p.joint] = m
		end
	end
	local shoulderL = jointObjs.LeftShoulder
	local shoulderR = jointObjs.RightShoulder
	local hipL = jointObjs.LeftHip
	local hipR = jointObjs.RightHip
	return rig,
		humanoid,
		parts.HumanoidRootPart,
		{
			armL = shoulderL,
			armR = shoulderR,
			legL = hipL,
			legR = hipR,
			armLBase = shoulderL.C0,
			armRBase = shoulderR.C0,
			legLBase = hipL.C0,
			legRBase = hipR.C0,
		}
end]==]
	hsSrc = string.sub(hsSrc, 1, s - 1) .. newBlock .. string.sub(hsSrc, e)
	hatchServer.Source = hsSrc
	changed = true
	table.insert(notes, "HatchServer fallback rig -> standard R15 (16 parts, 15 Motor6D joints)")
end

-- 3. HudClient UnitFallback preview stand-in -> standard R15 part names/sizes.
local hud = starterGui:FindFirstChild("Hud", true)
local hudClient = hud and hud:FindFirstChild("HudClient")
if not hudClient or not hudClient:IsA("LocalScript") then
	error("RIG FIX V75: StarterGui.Hud.HudClient LocalScript not found")
end
local hcSrc = hudClient.Source
local goodStart = "\t\t-- Stand-in model used only if the live preview could not be fetched (R15 RIG V75: standard R15 parts)."
local badStart = "\\t\\t-- Stand-in model used only if the live preview could not be fetched (R15 RIG V75: standard R15 parts)."
if string.find(hcSrc, goodStart, 1, true) then
	table.insert(notes, "HudClient fallback preview already R15")
else
	local startMarker = "\t\t-- Stand-in model used only if the live preview could not be fetched."
	if string.find(hcSrc, badStart, 1, true) then
		startMarker = badStart
	end
	local endMarker = "\n\t\tunitActionFlow = function(action, uid, hidden)"
	local s = string.find(hcSrc, startMarker, 1, true)
	if not s then
		error("RIG FIX V75: HudClient fallback preview start anchor not found")
	end
	local e = string.find(hcSrc, endMarker, s, true)
	if not e then
		error("RIG FIX V75: HudClient fallback preview end anchor not found")
	end
	local newBlock = [==[\t\t-- Stand-in model used only if the live preview could not be fetched (R15 RIG V75: standard R15 parts).
\t\tfallbackUnitModel = function()
\t\t\tlocal model = Instance.new("Model")
\t\t\tmodel.Name = "UnitFallback"
\t\t\tlocal function part(name, size, color, center, transparency)
\t\t\t\tlocal p = Instance.new("Part")
\t\t\t\tp.Name = name
\t\t\t\tp.Size = size
\t\t\t\tp.Color = color
\t\t\t\tp.Anchored = true
\t\t\t\tp.CanCollide = false
\t\t\t\tp.CanQuery = false
\t\t\t\tp.CanTouch = false
\t\t\t\tp.Transparency = transparency or 0
\t\t\t\tp.TopSurface = Enum.SurfaceType.Smooth
\t\t\t\tp.BottomSurface = Enum.SurfaceType.Smooth
\t\t\t\tp.CFrame = CFrame.new(center)
\t\t\t\tp.Parent = model
\t\t\t\treturn p
\t\t\tend
\t\t\tlocal cyan = P.cyan
\t\t\tlocal navy = P.bgRaised
\t\t\tpart("HumanoidRootPart", Vector3.new(2, 2, 1), navy, Vector3.new(0, 3.1924, 0), 1)
\t\t\tpart("LowerTorso", Vector3.new(1.9914, 0.4007, 1.004), navy, Vector3.new(0, 2.3924, 0))
\t\t\tpart("UpperTorso", Vector3.new(1.9432, 1.698, 1.004), navy, Vector3.new(0, 3.4414, 0))
\t\t\tpart("Head", Vector3.new(1.159, 1.182, 1.1606), P.white, Vector3.new(0, 4.8662, 0))
\t\t\tpart("LeftUpperArm", Vector3.new(1.0011, 1.2416, 1.0019), cyan, Vector3.new(-1.4721, 3.62, 0))
\t\t\tpart("LeftLowerArm", Vector3.new(1.0011, 1.1175, 1.0019), cyan, Vector3.new(-1.4721, 2.9903, 0))
\t\t\tpart("LeftHand", Vector3.new(0.9843, 0.3158, 1.0283), cyan, Vector3.new(-1.4721, 2.3265, 0))
\t\t\tpart("RightUpperArm", Vector3.new(1.0011, 1.2416, 1.0019), cyan, Vector3.new(1.4721, 3.62, 0))
\t\t\tpart("RightLowerArm", Vector3.new(1.0011, 1.1175, 1.0019), cyan, Vector3.new(1.4721, 2.9903, 0))
\t\t\tpart("RightHand", Vector3.new(0.9843, 0.3158, 1.0283), cyan, Vector3.new(1.4721, 2.3265, 0))
\t\t\tpart("LeftUpperLeg", Vector3.new(0.9928, 1.3629, 0.9727), navy, Vector3.new(-0.5, 1.721, 0))
\t\t\tpart("LeftLowerLeg", Vector3.new(0.9928, 1.3007, 0.9728), navy, Vector3.new(-0.5, 0.8585, 0))
\t\t\tpart("LeftFoot", Vector3.new(1.0089, 0.312, 1.0011), navy, Vector3.new(-0.5, 0.156, 0))
\t\t\tpart("RightUpperLeg", Vector3.new(0.9928, 1.3629, 0.9727), navy, Vector3.new(0.5, 1.721, 0))
\t\t\tpart("RightLowerLeg", Vector3.new(0.9928, 1.3007, 0.9728), navy, Vector3.new(0.5, 0.8584, 0))
\t\t\tpart("RightFoot", Vector3.new(1.0089, 0.312, 1.0011), navy, Vector3.new(0.5, 0.1559, 0))
\t\t\treturn model
\t\tend]==]
	newBlock = string.gsub(newBlock, "\\t", "\t")
	hcSrc = string.sub(hcSrc, 1, s - 1) .. newBlock .. string.sub(hcSrc, e)
	hudClient.Source = hcSrc
	changed = true
	table.insert(notes, "HudClient UnitFallback preview -> 16 standard R15 parts")
end

-- 4. GameConfig.Version 0.74.0 -> 0.75.0.
local gameConfig = replicatedStorage:FindFirstChild("GameConfig")
if not gameConfig or not gameConfig:IsA("ModuleScript") then
	error("RIG FIX V75: ReplicatedStorage.GameConfig ModuleScript not found")
end
local gcSrc = gameConfig.Source
if string.find(gcSrc, 'GameConfig.Version = "0.75.0"', 1, true) then
	table.insert(notes, "GameConfig.Version already 0.75.0")
elseif string.find(gcSrc, 'GameConfig.Version = "0.74.0"', 1, true) then
	gameConfig.Source = string.gsub(gcSrc, 'GameConfig.Version = "0.74.0"', 'GameConfig.Version = "0.75.0"', 1)
	changed = true
	table.insert(notes, "GameConfig.Version -> 0.75.0")
else
	error("RIG FIX V75: GameConfig.Version 0.74.0 anchor not found")
end

if changed then
	fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
end
for _, n in ipairs(notes) do
	print("RIG FIX V75: " .. n)
end
print(if changed then "RIG FIX V75: wrote Place1.rbxl" else "RIG FIX V75: already applied, no change")
