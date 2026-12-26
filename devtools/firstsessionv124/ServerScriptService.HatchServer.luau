-- HatchServer: server authority for steal, carry, place, incubate, spawn and unit wandering.
-- Started by GameServer with HatchServer.init(ctx). Pure numbers come from HatchMath.
-- The hatch timer, unit spawn and unit income all run here (server clock), so every player sees the same hatch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local HatchMath = require(ReplicatedStorage:WaitForChild("HatchMath"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))
local CardData = require(ReplicatedStorage:WaitForChild("CardData"))
local PackRoller = require(ReplicatedStorage:WaitForChild("PackRoller"))
local UnitCatalog = require(ReplicatedStorage:WaitForChild("UnitCatalog"))
local NetGuard = require(ReplicatedStorage:WaitForChild("NetGuard"))
local AssetCache = require(ReplicatedStorage:WaitForChild("AssetCache"))
local Funnel = require(ReplicatedStorage:WaitForChild("Funnel"))
local UnitPreviewLogic = require(ReplicatedStorage:WaitForChild("UnitPreviewLogic"))
local SocialLogic = require(ReplicatedStorage:WaitForChild("SocialLogic"))
local RigCache = require(script.Parent:WaitForChild("RigCache"))

-- Real buried pack models: GuardianManifest maps a pack id to ServerStorage.Pack_<modelAssetId> modules.
local okGuardianCatalog, GuardianCatalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("GuardianCatalog", 10))
end)
if not okGuardianCatalog or type(GuardianCatalog) ~= "table" then
	GuardianCatalog = nil
	warn(
		"[HatchServer] GuardianCatalog missing: "
			.. tostring(okGuardianCatalog)
			.. " - buried cards use the part-built card."
	)
end

-- Standard R15 catalog: part names, joint names, official R15 animation ids and walk/run clip speed sync.
local okR15Catalog, R15Catalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("R15Catalog", 10))
end)
if not okR15Catalog or type(R15Catalog) ~= "table" then
	R15Catalog = nil
	warn("[HatchServer] R15Catalog missing: " .. tostring(okR15Catalog) .. " - R15 units use fixed speed clips.")
end

-- Custom R15 clips (ServerStorage.AnimCatalog) and their one-time loader (ReplicatedStorage.R15AnimClips).
-- Stock R15 clips from the module stay as the fallback whenever a custom track is missing.
local okAnimCatalog, AnimCatalog = pcall(function()
	return require(ServerStorage:WaitForChild("AnimCatalog", 10))
end)
if not okAnimCatalog or type(AnimCatalog) ~= "table" then
	AnimCatalog = nil
	warn("[HatchServer] AnimCatalog missing: " .. tostring(okAnimCatalog) .. " - units keep the stock R15 clips.")
end
local okAnimClips, R15AnimClips = pcall(function()
	return require(ReplicatedStorage:WaitForChild("R15AnimClips", 10))
end)
if not okAnimClips or type(R15AnimClips) ~= "table" then
	R15AnimClips = nil
	warn("[HatchServer] R15AnimClips missing: " .. tostring(okAnimClips) .. " - units keep the stock R15 clips.")
end

-- ANIM_V81 stages 2-4: clip data and the shared AnimationPlayer helper for the hatch chain and variation.
local okAnimV81Clips, AnimV81Clips = pcall(function()
	return require(ReplicatedStorage:WaitForChild("AnimV81Clips", 10))
end)
if not okAnimV81Clips or type(AnimV81Clips) ~= "table" then
	AnimV81Clips = nil
end
local okAnimationPlayer, AnimationPlayerModule = pcall(function()
	return require(ReplicatedStorage:WaitForChild("AnimationPlayer", 10))
end)
local AnimationPlayer = nil
if okAnimV81Clips and okAnimationPlayer and AnimV81Clips and type(AnimationPlayerModule) == "table" then
	AnimationPlayer = AnimationPlayerModule.new(AnimV81Clips)
end

local HatchServer = {}

local RARITY_COLORS = {
	Common = Color3.fromRGB(159, 182, 201),
	Rare = Color3.fromRGB(30, 144, 255),
	Epic = Color3.fromRGB(157, 78, 221),
	Legendary = Color3.fromRGB(255, 182, 39),
	Mythic = Color3.fromRGB(255, 51, 95),
}

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end

local function formatCoins(n)
	local v = tonumber(n) or 0
	if math.abs(v - math.floor(v + 0.5)) < 1e-6 then
		return tostring(math.floor(v + 0.5))
	end
	return string.format("%.2f", v)
end

-- ===== Part-built fallback rig: standard R15 (R15 RIG V75) =====
-- Used only when the new R15 unit module, legacy R15 module and old fallback module all fail.
local function buildFallbackRig(rarity)
	local tint = RARITY_COLORS[rarity] or RARITY_COLORS.Common
	local skin = Color3.fromRGB(245, 214, 184)
	local dark = Color3.fromRGB(28, 36, 56)
	local rig = Instance.new("Model")
	rig.Name = "UnitRig"
	local FALLBACK_R15 = {
		{
			name = "HumanoidRootPart",
			parent = nil,
			joint = nil,
			size = { 2, 2, 1 },
			center = { 0, 3.1924, 0 },
			c0 = nil,
			c1 = nil,
			group = "root",
		},
		{
			name = "LowerTorso",
			parent = "HumanoidRootPart",
			joint = "Root",
			size = { 1.9914, 0.4007, 1.004 },
			center = { 0, 2.3924, 0 },
			c0 = { 0, -1, 0 },
			c1 = { 0, -0.2, 0 },
			group = "torso",
		},
		{
			name = "UpperTorso",
			parent = "LowerTorso",
			joint = "Waist",
			size = { 1.9432, 1.698, 1.004 },
			center = { 0, 3.4414, 0 },
			c0 = { 0, 0.2, 0 },
			c1 = { 0, -0.849, 0 },
			group = "torso",
		},
		{
			name = "Head",
			parent = "UpperTorso",
			joint = "Neck",
			size = { 1.159, 1.182, 1.1606 },
			center = { 0, 4.8662, 0 },
			c0 = { 0, 0.849, 0 },
			c1 = { 0, -0.5758, 0 },
			group = "skin",
		},
		{
			name = "LeftUpperArm",
			parent = "UpperTorso",
			joint = "LeftShoulder",
			size = { 1.0011, 1.2416, 1.0019 },
			center = { -1.4721, 3.62, 0 },
			c0 = { -0.9716, 0.5975, 0 },
			c1 = { 0.5005, 0.4189, 0 },
			group = "tint",
		},
		{
			name = "LeftLowerArm",
			parent = "LeftUpperArm",
			joint = "LeftElbow",
			size = { 1.0011, 1.1175, 1.0019 },
			center = { -1.4721, 2.9903, 0 },
			c0 = { 0.0005, -0.3549, 0 },
			c1 = { 0.0005, 0.2748, 0 },
			group = "tint",
		},
		{
			name = "LeftHand",
			parent = "LeftLowerArm",
			joint = "LeftWrist",
			size = { 0.9843, 0.3158, 1.0283 },
			center = { -1.4721, 2.3265, 0 },
			c0 = { 0.0005, -0.5322, 0 },
			c1 = { 0.0005, 0.1316, 0 },
			group = "tint",
		},
		{
			name = "RightUpperArm",
			parent = "UpperTorso",
			joint = "RightShoulder",
			size = { 1.0011, 1.2416, 1.0019 },
			center = { 1.4721, 3.62, 0 },
			c0 = { 0.9716, 0.5975, 0 },
			c1 = { -0.5005, 0.4189, 0 },
			group = "tint",
		},
		{
			name = "RightLowerArm",
			parent = "RightUpperArm",
			joint = "RightElbow",
			size = { 1.0011, 1.1175, 1.0019 },
			center = { 1.4721, 2.9903, 0 },
			c0 = { 0, -0.355, 0 },
			c1 = { 0, 0.2747, 0 },
			group = "tint",
		},
		{
			name = "RightHand",
			parent = "RightLowerArm",
			joint = "RightWrist",
			size = { 0.9843, 0.3158, 1.0283 },
			center = { 1.4721, 2.3265, 0 },
			c0 = { 0, -0.5322, 0 },
			c1 = { 0, 0.1316, 0 },
			group = "tint",
		},
		{
			name = "LeftUpperLeg",
			parent = "LowerTorso",
			joint = "LeftHip",
			size = { 0.9928, 1.3629, 0.9727 },
			center = { -0.5, 1.721, 0 },
			c0 = { -0.5, -0.2, 0 },
			c1 = { 0, 0.4714, 0 },
			group = "dark",
		},
		{
			name = "LeftLowerLeg",
			parent = "LeftUpperLeg",
			joint = "LeftKnee",
			size = { 0.9928, 1.3007, 0.9728 },
			center = { -0.5, 0.8585, 0 },
			c0 = { 0, -0.4493, 0 },
			c1 = { 0, 0.4132, 0 },
			group = "dark",
		},
		{
			name = "LeftFoot",
			parent = "LeftLowerLeg",
			joint = "LeftAnkle",
			size = { 1.0089, 0.312, 1.0011 },
			center = { -0.5, 0.156, 0 },
			c0 = { 0, -0.5965, 0 },
			c1 = { 0, 0.106, 0 },
			group = "dark",
		},
		{
			name = "RightUpperLeg",
			parent = "LowerTorso",
			joint = "RightHip",
			size = { 0.9928, 1.3629, 0.9727 },
			center = { 0.5, 1.721, 0 },
			c0 = { 0.5, -0.2, 0 },
			c1 = { 0, 0.4714, 0 },
			group = "dark",
		},
		{
			name = "RightLowerLeg",
			parent = "RightUpperLeg",
			joint = "RightKnee",
			size = { 0.9928, 1.3007, 0.9728 },
			center = { 0.5, 0.8584, 0 },
			c0 = { 0, -0.4492, 0 },
			c1 = { 0, 0.4134, 0 },
			group = "dark",
		},
		{
			name = "RightFoot",
			parent = "RightLowerLeg",
			joint = "RightAnkle",
			size = { 1.0089, 0.312, 1.0011 },
			center = { 0.5, 0.1559, 0 },
			c0 = { 0, -0.5965, 0 },
			c1 = { 0, 0.106, 0 },
			group = "dark",
		},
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
end

function HatchServer.init(ctx)
	local playerData = ctx.playerData
	local mapAdditions = ctx.mapAdditions
	local notify = ctx.notify
	local pushState = ctx.pushState
	local saveData = ctx.saveData
	local getPlotModel = ctx.getPlotModel
	local guardianOnCardTake = ctx.guardianOnCardTake
	local guardianReleaseCardFor = ctx.guardianReleaseCardFor
	local updateStats = ctx.updateStats
	local advanceGuide = ctx.advanceGuide
	local onDailyEvent = ctx.onDailyEvent
	local onFirstUnitLanded = ctx.onFirstUnitLanded
	local onCardStolen = ctx.onCardStolen

	local function ensureFolder(name)
		local folder = mapAdditions:FindFirstChild(name)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = name
			folder.Parent = mapAdditions
		end
		return folder
	end
	local hatchesFolder = ensureFolder("Hatches")
	local unitsFolder = ensureFolder("Units")
	local buriedFolder = ensureFolder("BuriedCards")

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function ensureRemote(name)
		local remote = remotes:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = remotes
		end
		return remote
	end
	local function ensureRemoteFunction(name)
		local remote = remotes:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = remotes
		end
		return remote
	end
	local stealRemote = ensureRemote("StealCard")
	local placeRemote = ensureRemote("PlaceCard")

	-- Sound cues for the client AudioController (hatch stingers, pack_land, struggle_tick).
	local audioCueRemote = remotes:FindFirstChild("AudioCue")
	local function audioCue(player, name, position)
		if not player or not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		pcall(function()
			audioCueRemote:FireClient(player, name, position)
		end)
	end
	local function audioCueAll(name, position)
		if not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		pcall(function()
			audioCueRemote:FireAllClients(name, position)
		end)
	end

	-- Feel pass cue (0.42.0): one moment per event, client renders it (docs/FEEL.md).
	local function feelCue(player, moment, data)
		if not player or not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		local payload = data or {}
		payload.moment = moment
		pcall(function()
			audioCueRemote:FireClient(player, "feel", payload)
		end)
	end

	local function vfxCue(player, payload)
		if not player or not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		pcall(function()
			audioCueRemote:FireClient(player, "vfx81", payload)
		end)
	end

	-- Real unit models: ServerStorage.UnitManifest maps card id -> modelAssetId + idle/walk/run ids.
	-- ServerStorage.Unit_<modelAssetId> ModuleScripts build the rigs. Modules load lazily and are cached.
	local M = nil
	local okManifest, manifest = pcall(function()
		return require(ServerStorage:WaitForChild("UnitManifest", 5))
	end)
	if okManifest and type(manifest) == "table" then
		M = manifest
	else
		warn(
			"[HatchServer] ServerStorage.UnitManifest failed to load: "
				.. tostring(manifest)
				.. " - hatched units use the part-built stand-in."
		)
	end

	local unitModules = {} -- [cardId] = ModuleScript table, or false when missing/failed (do not retry)
	local legacyModules = {} -- [cardId] = old custom-rig fallback module table, or false when missing/failed
	local legacyR15Modules = {} -- [cardId] = old R15 fallback module table, or false when missing/failed
	local warnedCards = {}
	local previewFolder = ReplicatedStorage:FindFirstChild("UnitPreviews")
	if not previewFolder then
		previewFolder = Instance.new("Folder")
		previewFolder.Name = "UnitPreviews"
		previewFolder.Parent = ReplicatedStorage
	end

	local function warnOnce(key, message)
		if warnedCards[key] then
			return
		end
		warnedCards[key] = true
		warn("[HatchServer] " .. message)
	end

	-- Cached module for a card. Loads ServerStorage["Unit_" .. M[cardId].modelAssetId] on first use only.
	local function getUnitModule(cardId)
		local cached = unitModules[cardId]
		if cached ~= nil then
			if cached == false then
				return nil
			end
			return cached
		end
		local mod, err = UnitCatalog.loadModule(M, cardId, function(moduleName)
			return require(ServerStorage[moduleName])
		end)
		if not mod then
			unitModules[cardId] = false
			warnOnce(
				"module:" .. tostring(cardId),
				tostring(err) .. ". Using the part-built stand-in unit for " .. tostring(cardId) .. "."
			)
			return nil
		end
		unitModules[cardId] = mod
		return mod
	end

	-- Old R15 module for a card (entry.legacy in UnitManifest), used when the new R15 model fails.
	local function getLegacyUnitModule(cardId)
		local cached = legacyR15Modules[cardId]
		if cached ~= nil then
			if cached == false then
				return nil
			end
			return cached
		end
		local mod, err = UnitCatalog.loadLegacyModule(M, cardId, function(moduleName)
			return require(ServerStorage[moduleName])
		end)
		if not mod then
			legacyR15Modules[cardId] = false
			warnOnce("legacy_r15:" .. tostring(cardId), tostring(err) .. " for " .. tostring(cardId) .. ".")
			return nil
		end
		legacyR15Modules[cardId] = mod
		return mod
	end

	-- Legacy custom-rig module for a card (entry.fallback in UnitManifest), used when both R15 models fail.
	local function getFallbackUnitModule(cardId)
		local cached = legacyModules[cardId]
		if cached ~= nil then
			if cached == false then
				return nil
			end
			return cached
		end
		local mod, err = UnitCatalog.loadFallbackModule(M, cardId, function(moduleName)
			return require(ServerStorage[moduleName])
		end)
		if not mod then
			legacyModules[cardId] = false
			warnOnce("fallback:" .. tostring(cardId), tostring(err) .. " for " .. tostring(cardId) .. ".")
			return nil
		end
		legacyModules[cardId] = mod
		return mod
	end

	-- Buried pack models: ServerStorage.GuardianManifest maps pack id -> pack model id.
	-- ServerStorage.Pack_<modelAssetId> ModuleScripts build the static pack models. Loaded lazily.
	local guardianManifest = nil
	local okGuardianManifest, gManifest = pcall(function()
		return require(ServerStorage:WaitForChild("GuardianManifest", 5))
	end)
	if okGuardianManifest and type(gManifest) == "table" then
		guardianManifest = gManifest
	else
		warn(
			"[HatchServer] ServerStorage.GuardianManifest failed to load: "
				.. tostring(gManifest)
				.. " - buried cards use the part-built card."
		)
	end

	local packModules = {} -- [packId] = ModuleScript table, or false when missing/failed (do not retry)

	local function getPackModule(packId)
		local cached = packModules[packId]
		if cached ~= nil then
			if cached == false then
				return nil
			end
			return cached
		end
		if not GuardianCatalog then
			packModules[packId] = false
			warnOnce(
				"pack:" .. tostring(packId),
				"GuardianCatalog missing; using the part-built buried card for " .. tostring(packId) .. "."
			)
			return nil
		end
		local mod, err = GuardianCatalog.loadPackModule(guardianManifest, packId, function(moduleName)
			return require(ServerStorage[moduleName])
		end)
		if not mod then
			packModules[packId] = false
			warnOnce(
				"pack:" .. tostring(packId),
				tostring(err) .. ". Using the part-built buried card for " .. tostring(packId) .. "."
			)
			return nil
		end
		packModules[packId] = mod
		return mod
	end

	-- ===== Parallel preload at server start =====
	-- Every unit rig and buried pack model builds once in the background (one LoadAsset per asset, all
	-- concurrent). The built template stays in RigCache; join, hatch and preview only :Clone() it.
	if M then
		for cardId in pairs(M) do
			local id = cardId
			RigCache.preload(AssetCache.unitKey(id, false), function(folder, buildCF)
				local mod = getUnitModule(id)
				if not mod then
					error("unit module missing for " .. tostring(id))
				end
				return mod.spawn(folder, buildCF)
			end)
		end
	end
	if guardianManifest then
		for packId in pairs(guardianManifest) do
			local id = packId
			RigCache.preload(AssetCache.packKey(id), function(folder, buildCF)
				local mod = getPackModule(id)
				if not mod then
					error("pack module missing for " .. tostring(id))
				end
				return mod.spawn(folder, buildCF)
			end)
		end
	end

	-- ===== UNITS panel live previews =====
	-- Up to UnitPreviewLogic.MAX_LIVE (6) live rig previews per player. The panel asks for each visible
	-- card id, drops previews that leave the screen ("drop:<id>") and clears all of them on close ("none").
	-- Each preview keeps the real R15 rig: Humanoid, Animator, idle Animation and Motor6D joints.
	local livePreviews = {} -- [player] = { [cardId] = Model }

	local function previewMap(player)
		local map = livePreviews[player]
		if not map then
			map = {}
			livePreviews[player] = map
		end
		return map
	end

	local function releaseLivePreview(player, cardId)
		local map = livePreviews[player]
		if not map then
			return false
		end
		if cardId ~= nil then
			local model = map[cardId]
			map[cardId] = nil
			if model and model.Parent then
				model:Destroy()
			end
			return model ~= nil
		end
		for id, model in pairs(map) do
			if model and model.Parent then
				model:Destroy()
			end
			map[id] = nil
		end
		livePreviews[player] = nil
		return true
	end

	local function makePreviewFromTemplate(template, cardId)
		if not template then
			return nil
		end
		-- Clone the whole rig so the client can play the real idle clip in its ViewportFrame.
		local okClone, preview = pcall(function()
			return template:Clone()
		end)
		if not okClone or not preview then
			return nil
		end
		preview.Name = "UnitPreview_" .. tostring(cardId)
		for _, d in ipairs(preview:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("BaseScript") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		preview.WorldPivot = template:GetPivot()
		preview:PivotTo(CFrame.new())
		local entry = M and M[cardId]
		preview:SetAttribute("CardId", cardId)
		preview:SetAttribute("ModelAssetId", entry and tostring(entry.modelAssetId) or "")
		return preview
	end

	-- Build one anchored preview template from the cached unit rig (R15 template first, legacy second).
	local function tryPreviewModule(cardId, mod, legacyR15)
		if not mod then
			return false
		end
		local cacheKey
		if legacyR15 then
			cacheKey = AssetCache.unitLegacyR15Key(cardId)
		else
			cacheKey = AssetCache.unitKey(cardId, mod.rigType ~= "R15")
		end
		local template = RigCache.getTemplate(cacheKey)
		if not template then
			RigCache.ensure(cacheKey, function(folder, buildCF)
				return mod.spawn(folder, buildCF)
			end)
			template = RigCache.getTemplate(cacheKey)
		end
		if not template then
			return false
		end
		local preview = makePreviewFromTemplate(template, cardId)
		if not preview then
			return false
		end
		RigCache.putTemplate(AssetCache.previewKey(cardId), preview)
		return true
	end

	local function ensurePreviewTemplate(cardId)
		local key = AssetCache.previewKey(cardId)
		if RigCache.getTemplate(key) then
			return true
		end
		if tryPreviewModule(cardId, getUnitModule(cardId)) then
			return true
		end
		if tryPreviewModule(cardId, getLegacyUnitModule(cardId), true) then
			return true
		end
		if tryPreviewModule(cardId, getFallbackUnitModule(cardId)) then
			return true
		end
		local card = cardById[cardId]
		local rig = buildFallbackRig(card and card.rarity or "Common")
		local preview = makePreviewFromTemplate(rig, cardId)
		pcall(function()
			rig:Destroy()
		end)
		if not preview then
			return false
		end
		RigCache.putTemplate(key, preview)
		return true
	end

	local function makeLivePreview(player, cardId)
		local map = previewMap(player)
		local existing = map[cardId]
		if existing and existing.Parent then
			return existing
		end
		local count = 0
		for _, model in pairs(map) do
			if model and model.Parent then
				count += 1
			end
		end
		if count >= UnitPreviewLogic.MAX_LIVE then
			return nil
		end
		if not ensurePreviewTemplate(cardId) then
			return nil
		end
		if not player.Parent then
			return nil
		end
		local preview = RigCache.cloneTemplate(AssetCache.previewKey(cardId), previewFolder, CFrame.new())
		if not preview then
			return nil
		end
		preview.Name = "Preview_" .. tostring(player.UserId) .. "_" .. tostring(cardId)
		preview:SetAttribute("CardId", cardId)
		map[cardId] = preview
		return preview
	end

	-- ===== State =====
	local pulls = {} -- [player] = { player, holding, progress, target, hrp }
	local gripWarningShown = {} -- [player] = true after the one low-Grip toast this session (never saved)
	local hatches = {} -- active hatch records
	local hatchSeq = 0
	local actors = {} -- [model] = actor
	local actorsByPlayer = {} -- [player] = { actor, ... }
	local spawnedPlot = {} -- [player] = plot index
	local carriedVisuals = {} -- [player] = BillboardGui
	local carriedConns = {} -- [player] = { RBXScriptConnection }
	local buried = {} -- { part, baseCF, x, z, packId, zone, wobbling, visual }
	local unitAccum = 0

	-- ===== Player avatar clips: struggle_pull while pulling, carry_card while carrying =====
	-- Loaded once per character; stopped when neither state applies, so the default Roblox animations return.
	local playerClips = {} -- [player] = { humanoid, tracks, current }
	local function stopPlayerCustom(player)
		local entry = playerClips[player]
		if not entry or not entry.tracks or not R15AnimClips then
			return
		end
		R15AnimClips.stopAll(entry.tracks)
		entry.current = nil
	end
	local function playPlayerClip(player, clipName)
		if not AnimCatalog or not R15AnimClips then
			return
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum then
			return
		end
		local entry = playerClips[player]
		if not entry or entry.humanoid ~= hum then
			local ok, loaded = pcall(R15AnimClips.load, hum, AnimCatalog.PlayerClips)
			entry = { humanoid = hum, tracks = if ok then loaded else nil, current = nil }
			playerClips[player] = entry
		end
		if not entry.tracks or not entry.tracks[clipName] or entry.current == clipName then
			return
		end
		entry.current = clipName
		pcall(R15AnimClips.play, entry.tracks, nil, clipName, nil, AnimCatalog.FadeLoop)
	end
	local function refreshPlayerClips(player)
		local state = pulls[player]
		if state and state.holding then
			playPlayerClip(player, "struggle_pull")
		elseif player:GetAttribute("CarryingCardId") then
			playPlayerClip(player, "carry_card")
		else
			stopPlayerCustom(player)
		end
	end

	-- ===== Buried cards (real pack model when it loads, part-built card as the fallback) =====
	-- Show/hide one buried pack: the real model when present (anchor Part stays hidden), else the
	-- part-built card (anchor Part + Glow + CardFace SurfaceGuis + BuriedGlow light).
	local function setBuriedVisible(b, visible)
		if b.visual then
			b.part.Transparency = 1
			for _, d in ipairs(b.visual:GetDescendants()) do
				if d:IsA("BasePart") then
					local base = d:GetAttribute("BaseTransparency")
					d.Transparency = visible and (type(base) == "number" and base or 0) or 1
				elseif d:IsA("SurfaceGui") or d:IsA("PointLight") then
					d.Enabled = visible
				end
			end
			return
		end
		b.part.Transparency = visible and 0 or 1
		for _, d in ipairs(b.part:GetChildren()) do
			if d:IsA("BasePart") then
				local base = d:GetAttribute("BaseTransparency")
				d.Transparency = visible and (type(base) == "number" and base or 0.35) or 1
			elseif d:IsA("SurfaceGui") or d:IsA("PointLight") then
				d.Enabled = visible
			end
		end
	end

	-- Keep the visual model synced with the anchor Part (pull wobble and reset).
	local function setBuriedCFrame(b, cf)
		b.part.CFrame = cf
		if b.visual then
			pcall(function()
				b.visual:PivotTo(cf)
			end)
		end
	end

	-- Spawn the uploaded pack model at the anchor's CFrame. Returns the Model, or nil to keep the part-built card.
	local function spawnBuriedVisual(b)
		local packMod = getPackModule(b.packId)
		if not packMod then
			return nil
		end
		local ok, visual = pcall(function()
			return RigCache.spawn(AssetCache.packKey(b.packId), function(folder, buildCF)
				return packMod.spawn(folder, buildCF)
			end, buriedFolder, b.baseCF)
		end)
		if ok and typeof(visual) == "Instance" then
			visual.Name = "BuriedPack_" .. b.packId
			visual:SetAttribute("PackId", b.packId)
			visual:SetAttribute("BuriedVisual", true)
			return visual
		end
		warnOnce(
			"spawn:" .. b.packId,
			"buried pack model for "
				.. b.packId
				.. " failed to spawn: "
				.. tostring(visual)
				.. ". Using the part-built buried card."
		)
		return nil
	end

	for _, child in ipairs(buriedFolder:GetChildren()) do
		if child:IsA("BasePart") then
			local packId = child:GetAttribute("PackId")
			if type(packId) == "string" then
				local pack = PackRoller.getPack(packId)
				local b = {
					part = child,
					baseCF = child.CFrame,
					x = child.Position.X,
					z = child.Position.Z,
					packId = packId,
					zone = pack and pack.zone or (tonumber(string.match(packId, "%d+")) or 1),
					wobbling = false,
				}
				child:SetAttribute("Available", true)
				child:SetAttribute("Puller", nil)
				child:SetAttribute("PullProgress", nil)
				child.CFrame = b.baseCF
				b.visual = spawnBuriedVisual(b)
				setBuriedVisible(b, true)
				table.insert(buried, b)
			end
		end
	end

	local function releaseTarget(state, resetProgress)
		local target = state.target
		if target and target.part.Parent and target.part:GetAttribute("Puller") == state.player.UserId then
			target.part:SetAttribute("Puller", nil)
			target.part:SetAttribute("PullProgress", nil)
		end
		state.target = nil
		if resetProgress then
			state.progress = 0
			state.player:SetAttribute("PullProgress", nil)
		end
	end

	local function unlockHrp(state)
		local hrp = state.hrp
		if hrp and hrp.Parent then
			hrp.Anchored = false
		end
		state.hrp = nil
	end

	local function findBuriedForPlayer(player, maxDist)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			return nil
		end
		local best, bestDist = nil, math.huge
		for _, b in ipairs(buried) do
			if b.part.Parent and b.part:GetAttribute("Available") == true then
				local d = HatchMath.distance2D(hrp.Position.X, hrp.Position.Z, b.x, b.z)
				if d <= maxDist and d < bestDist then
					best, bestDist = b, d
				end
			end
		end
		return best
	end

	-- ===== Pulling =====
	local completePull

	stealRemote.OnServerEvent:Connect(function(player, holding)
		if not NetGuard.check(player, "StealCard", holding) then
			return
		end
		local data = playerData[player]
		if not data then
			return
		end
		local state = pulls[player]
		if not state then
			return
		end
		if not holding then
			state.holding = false
			unlockHrp(state)
			refreshPlayerClips(player)
			return
		end
		if state.holding then
			return
		end
		if player:GetAttribute("CarryingCardId") then
			notify(player, "You already carry a card.")
			return
		end
		-- A placed card stays in data.carriedCard until its hatch grants the unit; do not overwrite it.
		if type(data.carriedCard) == "string" and data.carriedCard ~= "" then
			notify(player, "Your placed card is still hatching. Wait for it to finish before pulling another.")
			return
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not hrp then
			return
		end
		local target = state.target
		if target then
			local valid = target.part.Parent
				and target.part:GetAttribute("Available") == true
				and target.part:GetAttribute("Puller") == player.UserId
				and HatchMath.distance2D(hrp.Position.X, hrp.Position.Z, target.x, target.z)
					<= HatchMath.PullRange + 0.5
			if not valid then
				releaseTarget(state, true)
				target = nil
			end
		end
		if not target then
			target = findBuriedForPlayer(player, HatchMath.PullRange + 0.5)
			if not target then
				notify(player, "Move closer to a buried card.")
				return
			end
			local puller = target.part:GetAttribute("Puller")
			if puller ~= nil and puller ~= player.UserId then
				notify(player, "Someone else is pulling this card.")
				return
			end
			state.target = target
			target.part:SetAttribute("Puller", player.UserId)
		end
		state.holding = true
		state.hrp = hrp
		-- 0.119.0 stage 3: warn a low-Grip player when the pull starts (never during the chase).
		-- 0.120.0: show it at most once per session, like the chapter banners (never saved).
		local gripWarning = FirstHelpLogic.gripWarning(
			GameLogic.upgradeLevel(data, "Grip"),
			player:GetAttribute("CarryingCardId") ~= nil,
			gripWarningShown[player] == true
		)
		if gripWarning then
			gripWarningShown[player] = true
			notify(player, gripWarning)
		end
		hrp.Anchored = true
		pcall(function()
			hrp.AssemblyLinearVelocity = Vector3.zero
		end)
		player:SetAttribute("PullProgress", math.max(state.progress, 0.001))
		refreshPlayerClips(player)
	end)

	-- ===== Placing =====
	local startHatch

	placeRemote.OnServerEvent:Connect(function(player, pos)
		if not NetGuard.check(player, "PlaceCard", pos) then
			return
		end
		local data = playerData[player]
		if not data then
			return
		end
		local cardId = player:GetAttribute("CarryingCardId")
		if not cardId then
			return
		end
		local card = cardById[cardId]
		if not card then
			player:SetAttribute("CarryingCardId", nil)
			player:SetAttribute("CarryingCardRarity", nil)
			return
		end
		local units = type(data.units) == "table" and data.units or {}
		if #units >= GameLogic.MaxUnits then
			notify(
				player,
				"Your unit list is full ("
					.. tostring(GameLogic.MaxUnits)
					.. "). Sell a duplicate before placing another card."
			)
			return
		end
		local plotIndex = data.plot or 0
		local model = plotIndex > 0 and getPlotModel(plotIndex) or nil
		local pad = model and model:FindFirstChild("Pad")
		if not pad then
			notify(player, "You have no plot yet.")
			return
		end
		local cx, cz = pad.Position.X, pad.Position.Z
		local groundY = pad.Position.Y + pad.Size.Y / 2
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not hrp or not HatchMath.isInPlot(cx, cz, hrp.Position.X, hrp.Position.Z) then
			notify(player, "Stand on your plot pad to place the card.")
			return
		end
		local x, z = HatchMath.clampToPlot(cx, cz, pos.X, pos.Z)
		player:SetAttribute("CarryingCardId", nil)
		player:SetAttribute("CarryingCardRarity", nil)
		-- Keep data.carriedCard until the hatch grants the unit, so leave or shutdown returns the card.
		if guardianReleaseCardFor then
			guardianReleaseCardFor(player)
		end
		startHatch(player, card, plotIndex, x, z, groundY)
		Funnel.log(player, "first_unit_placed", { cardId = card.id, plot = plotIndex })
	end)
	-- ===== Pull completion: roll the card from the zone pack and put it in the player's hand =====
	completePull = function(player, state)
		local target = state.target
		state.holding = false
		state.progress = 0
		unlockHrp(state)
		player:SetAttribute("PullProgress", nil)
		state.target = nil
		if not target then
			return
		end
		target.part:SetAttribute("Puller", nil)
		target.part:SetAttribute("PullProgress", nil)
		setBuriedCFrame(target, target.baseCF)
		local pack = PackRoller.getPack(target.packId)
		local card = nil
		if pack then
			local rarity = HatchMath.rollRarity(pack.odds, math.random())
			local pool = {}
			for _, c in ipairs(PackRoller.cardsOfPack(target.packId)) do
				if c.rarity == rarity then
					table.insert(pool, c)
				end
			end
			if #pool == 0 then
				for _, c in ipairs(PackRoller.cardsOfPack(target.packId)) do
					table.insert(pool, c)
				end
			end
			if #pool > 0 then
				card = pool[math.random(1, #pool)]
			end
		end
		if not card then
			target.part:SetAttribute("Available", true)
			return
		end
		target.part:SetAttribute("Available", false)
		setBuriedVisible(target, false)
		player:SetAttribute("CarryingCardId", card.id)
		player:SetAttribute("CarryingCardRarity", card.rarity)
		-- Save the card in hand so leaving during the carry does not lose it.
		local pdata = playerData[player]
		if pdata then
			pdata.carriedCard = card.id
			-- 0.116.0 First 30 seconds stage 3: a stolen card marks the save forever, so the
			-- TRY A STEAL offer never appears again for this player.
			pdata.hasStolen = true
			if onCardStolen then
				onCardStolen(player)
			end
			task.spawn(function()
				saveData(player, { critical = true, reason = "steal" })
			end)
		end
		refreshPlayerClips(player)
		notify(player, card.name .. " (" .. card.rarity .. ")! SPRINT to the Safe Zone and place it.")
		Funnel.log(player, "first_pull", { packId = target.packId, cardId = card.id })
		if guardianOnCardTake then
			guardianOnCardTake(target.zone, player)
		end
		task.delay(HatchMath.BuriedRestockSeconds, function()
			if target.part.Parent and target.part:GetAttribute("Available") == false then
				target.part:SetAttribute("Available", true)
				setBuriedVisible(target, true)
				audioCueAll("pack_land", target.part.Position)
			end
		end)
	end

	-- ===== Carried card above the head (replicates to all players) =====
	local function refreshCarriedVisual(player)
		local old = carriedVisuals[player]
		if old then
			old:Destroy()
			carriedVisuals[player] = nil
		end
		local cardId = player:GetAttribute("CarryingCardId")
		if not cardId then
			return
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end
		-- Hold the card at the right hand (R15 RightHand, or R6 Right Arm); older rigs fall back to the chest.
		local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local host = hand or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or hrp
		local rarity = player:GetAttribute("CarryingCardRarity") or "Common"
		local bb = Instance.new("BillboardGui")
		bb.Name = "CarriedCardBillboard"
		bb.Size = UDim2.fromScale(2.4, 3.4)
		bb.StudsOffset = if hand then Vector3.new(0, 1.7, 0) else Vector3.new(0, 4.4, 0)
		bb.MaxDistance = 120
		bb.LightInfluence = 0
		bb.Adornee = host
		local halo = Instance.new("ImageLabel")
		halo.Name = "Halo"
		halo.BackgroundTransparency = 1
		halo.AnchorPoint = Vector2.new(0.5, 0.5)
		halo.Position = UDim2.fromScale(0.5, 0.5)
		halo.Size = UDim2.fromScale(1.25, 1.25)
		halo.Image = "rbxassetid://87327778504195"
		halo.ImageTransparency = 0.35
		halo.ScaleType = Enum.ScaleType.Fit
		halo.Parent = bb
		local img = Instance.new("ImageLabel")
		img.Name = "Card"
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(0.72, 1)
		img.Image = HatchMath.cardBackFor(rarity)
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = bb
		bb.Parent = host
		carriedVisuals[player] = bb
	end

	-- ===== Hatch start and timer =====
	local function removeHatch(hatch)
		for i, h in ipairs(hatches) do
			if h == hatch then
				table.remove(hatches, i)
				break
			end
		end
	end

	local spawnUnitModel
	local spawnUnit
	local refreshPedestalForPlot

	startHatch = function(player, card, plotIndex, x, z, groundY, duration, firstPack)
		hatchSeq += 1
		local id = hatchSeq
		local hatchSeconds = tonumber(duration) or HatchMath.IncubateSeconds
		local startTime = workspace:GetServerTimeNow()
		local anchor = Instance.new("Part")
		anchor.Name = "Hatch_" .. id
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = CFrame.new(x, groundY + 5.2, z)
		anchor:SetAttribute("HatchId", id)
		anchor:SetAttribute("CardId", card.id)
		anchor:SetAttribute("CardName", card.name)
		anchor:SetAttribute("Rarity", card.rarity)
		anchor:SetAttribute("StartTime", startTime)
		anchor:SetAttribute("Duration", hatchSeconds)
		anchor:SetAttribute("OwnerId", player.UserId)
		anchor.Parent = hatchesFolder
		local hatch = {
			id = id,
			player = player,
			ownerId = player.UserId,
			card = card,
			plotIndex = plotIndex,
			x = x,
			z = z,
			groundY = groundY,
			startTime = startTime,
			duration = hatchSeconds,
			firstPack = firstPack == true,
			anchor = anchor,
			cancelled = false,
		}
		table.insert(hatches, hatch)
		if hatch.firstPack then
			notify(player, card.name .. " is hatching! " .. hatchSeconds .. " seconds.")
		else
			notify(player, card.name .. " placed! Hatching in " .. hatchSeconds .. " seconds.")
		end
		audioCue(player, "pack_land")
		feelCue(player, "hatch_start", { position = anchor.Position, name = card.name, seconds = hatchSeconds })
		pushState(player)
		task.spawn(function()
			while not hatch.cancelled and workspace:GetServerTimeNow() < startTime + hatchSeconds do
				task.wait(0.05)
			end
			if hatch.cancelled or not anchor.Parent or not player.Parent then
				removeHatch(hatch)
				return
			end
			local pdata = playerData[player]
			if not pdata then
				removeHatch(hatch)
				return
			end
			spawnUnit(player, pdata, hatch)
			task.wait(HatchMath.BurstKeepSeconds)
			if anchor.Parent then
				anchor:Destroy()
			end
			removeHatch(hatch)
		end)
		return hatch
	end

	-- First Minute pass (0.108.0): after the first free pack's 9-card panel closes, start the 4 s
	-- hatch on the player's own plot pad. Uses startHatch (timer, anchor, HatchClient ring/burst)
	-- and spawnUnit (unit rig, hatch clips, income and save); no new assets.
	local function startFirstPackHatch(player, plotIndex)
		local data = playerData[player]
		if not data then
			return false
		end
		local cfg = GameConfig.FirstPackHatch
		local card = cardById[cfg.CardId]
		if not card then
			return false
		end
		local plot = data.plot or 0
		local model = plot > 0 and getPlotModel(plot) or nil
		local pad = model and model:FindFirstChild("Pad")
		if not pad then
			return false
		end
		local cx, cz = pad.Position.X, pad.Position.Z
		local groundY = pad.Position.Y + pad.Size.Y / 2
		startHatch(player, card, plot, cx, cz, groundY, cfg.Seconds, true)
		return true
	end

	-- ===== Unit NPCs: spawn, wander and animate =====
	-- Legacy custom rigs (old unitpipe modules and the part-built stand-in) move by PivotTo: the root is anchored
	-- and the joints swing by hand. Used for the old Unit_<id> fallback modules and the part-built stand-in.
	local function prepareRig(rig, humanoid, root)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.AutoRotate = false
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		pcall(function()
			humanoid.BreakJointsOnDeath = false
			humanoid.EvaluateStateMachine = false
		end)
		for _, d in ipairs(rig:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = (d == root)
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
	end

	-- Standard R15 rigs walk with their Humanoid: free root, AutoRotate on, official R15 clips through the Animator.
	local function prepareR15Rig(rig, humanoid, root, hipHeight)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.AutoRotate = true
		humanoid.WalkSpeed = 0
		pcall(function()
			humanoid.BreakJointsOnDeath = false
		end)
		pcall(function()
			humanoid.UseJumpPower = true
			humanoid.JumpPower = 28
		end)
		if type(hipHeight) == "number" and hipHeight > 0 then
			humanoid.HipHeight = hipHeight
		end
		-- LowerTorso and UpperTorso collide so the Humanoid stands on the plot Pad; accessories and limbs never jam.
		for _, d in ipairs(rig:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = (d.Name == "LowerTorso" or d.Name == "UpperTorso")
				d.CanTouch = false
				d.CanQuery = false
			end
		end
	end

	-- Play a clip when it changes. R15 rigs first try the custom clip from AnimCatalog (idle_heavy_v81, walk_heavy_v81,
	-- run_fast, celebrate, carry_card, struggle_pull) and keep the stock R15 clip as
	-- the fallback. R15 rigs also get a playback speed scale so walk/run feet match the ground speed.
	local function playClip(actor, clipName, speed)
		local play = actor.modulePlay
		local clips = actor.clips
		if not clips or not play then
			return
		end
		-- Custom clip choice (nil = stock clip only).
		if actor.hatching then
			return
		end
		local customName = nil
		local custom = actor.customClips
		if actor.isR15 and custom and AnimCatalog then
			if clipName == "idle" then
				if actor.celebrateUntil > os.clock() then
					local celebrateName, celebrateCustom = AnimCatalog.unitClipFor("celebrate", false, false)
					customName = if celebrateCustom then celebrateName else nil
				else
					if
						actor.currentClip ~= "idle_heavy_v81"
						and actor.currentClip ~= "idle_breathe"
						and actor.currentClip ~= "idle_look"
					then
						actor.idleToggle = not actor.idleToggle
					end
					local name, isCustom = AnimCatalog.unitClipFor("idle", false, actor.idleToggle)
					customName = if isCustom then name else nil
				end
			elseif clipName == "walk" then
				local name, isCustom = AnimCatalog.unitClipFor("walk", actor.run == true, false)
				customName = if isCustom then name else nil
			elseif clipName == "run" then
				local name, isCustom = AnimCatalog.unitClipFor("run", true, false)
				customName = if isCustom then name else nil
			end
		end
		if customName and custom and custom[customName] then
			local speedScale = AnimCatalog.animationSpeed(customName, speed or 0, actor.scale or 1)
			if actor.currentClip == customName then
				if speedScale and actor.currentSpeedScale ~= speedScale then
					local track = custom[customName]
					if track then
						pcall(function()
							track:AdjustSpeed(speedScale)
						end)
					end
					actor.currentSpeedScale = speedScale
				end
				return
			end
			actor.currentClip = customName
			actor.currentSpeedScale = speedScale
			local fade = if AnimCatalog.isLoop(customName) then AnimCatalog.FadeLoop else AnimCatalog.FadeAction
			local ok, err = pcall(R15AnimClips.play, custom, clips, customName, speedScale, fade)
			if not ok then
				warn(
					"[HatchServer] custom clip '"
						.. customName
						.. "' failed for "
						.. tostring(actor.record and actor.record.cardId)
						.. ": "
						.. tostring(err)
				)
			end
			return
		end
		-- Stock R15 clip fallback (also used by custom-rig and part-built actors).
		local speedScale = nil
		if actor.isR15 and R15Catalog then
			speedScale = R15Catalog.animationSpeed(clipName, speed or 0, actor.scale or 1)
		end
		local stockKey = if customName then "stock:" .. clipName else clipName
		if actor.currentClip == stockKey then
			if speedScale and actor.currentSpeedScale ~= speedScale then
				-- Same clip at a new speed (walk <-> run is a different clip, so this only retunes an already playing clip).
				local track = clips[clipName]
				if track then
					pcall(function()
						track:AdjustSpeed(speedScale)
					end)
				end
				actor.currentSpeedScale = speedScale
			end
			return
		end
		actor.currentClip = stockKey
		actor.currentSpeedScale = speedScale
		if actor.isR15 and custom and R15AnimClips then
			pcall(R15AnimClips.stopAll, custom, nil)
		end
		local ok, err = pcall(play, clips, clipName, speedScale)
		if not ok then
			warn(
				"[HatchServer] Unit.play('"
					.. tostring(clipName)
					.. "') failed for "
					.. tostring(actor.record and actor.record.cardId)
					.. ": "
					.. tostring(err)
			)
		end
	end

	-- r15 = { scale, rootHeight, hipHeight } for a standard R15 actor, nil for a legacy custom-rig actor.
	local function newActor(player, record, model, humanoid, root, groundY, x, z, clips, joints, modulePlay, r15)
		local actor = {
			player = player,
			record = record,
			model = model,
			humanoid = humanoid,
			root = root,
			clips = clips,
			joints = joints,
			modulePlay = modulePlay,
			currentClip = nil,
			currentSpeedScale = nil,
			customClips = nil,
			idleToggle = false,
			celebrateUntil = 0,
			hatching = false,
			hatchState = nil,
			hatchRecords = nil,
			hatchUntil = 0,
			pendingCelebrate = false,
			isR15 = r15 ~= nil,
			scale = r15 and r15.scale or 1,
			rootHeight = r15 and r15.rootHeight or HatchMath.UnitLegacyRootHeight,
			hipHeight = r15 and r15.hipHeight or nil,
			x = x,
			z = z,
			prevX = x,
			prevZ = z,
			groundY = groundY,
			yaw = 0,
			state = "idle",
			targetX = x,
			targetZ = z,
			run = false,
			nextThink = os.clock() + 1.0 + math.random() * 1.5,
			emoteKind = nil,
			emoteStart = 0,
			emoteUntil = 0,
			spinFix = false,
			stuckTime = 0,
			repathAt = 0,
			walkPhase = math.random() * 6.28,
			idleDelay = 0,
		}
		model:SetAttribute("OwnerId", player.UserId)
		model:SetAttribute("CardId", record.cardId)
		model:SetAttribute("UnitRank", record.rank)
		if not actor.isR15 then
			model:PivotTo(CFrame.new(x, groundY + actor.rootHeight, z))
		end
		actors[model] = actor
		local list = actorsByPlayer[player]
		if not list then
			list = {}
			actorsByPlayer[player] = list
		end
		table.insert(list, actor)
		playClip(actor, UnitCatalog.clipFor("idle", false))
		return actor
	end

	-- 0.109.0 First Minute stage 3: landing payoff at the unit's feet on the plot pad. Runs when
	-- hatch_pop_v81 completes and hatch_land_v81 starts, so the ring, whoosh, pack_land and the
	-- first-hatch label match the landing moment. The first-pack hatch is always celebrated too,
	-- even when the unit is Common.
	local function hatchLandingCue(actor, clipName)
		if not actor or clipName ~= "hatch_land_v81" then
			return
		end
		local player = actor.player
		local feet = Vector3.new(tonumber(actor.x) or 0, (tonumber(actor.groundY) or 0) + 0.15, tonumber(actor.z) or 0)
		vfxCue(player, { effect = "hatch_land_ring_v81", position = feet })
		if actor.firstPackHatch then
			audioCue(player, "whoosh", feet)
			audioCue(player, "pack_land", feet)
			local income = actor.firstHatchIncome
				or (GameConfig.FirstPackHatch and GameConfig.FirstPackHatch.Income)
				or 1
			notify(player, {
				text = "FIRST HATCH +$" .. formatCoins(income) .. "/s",
				seconds = GameConfig.FirstHatchNoticeSeconds or 2.5,
				fade = true,
			})
		end
	end

	-- Finish the hatch pop/land chain: return to idle, or play celebrate after a Rare+ hatch.
	local function finishUnitHatch(actor)
		if not actor or not actor.hatching then
			return
		end
		actor.hatching = false
		actor.hatchState = nil
		actor.hatchRecords = nil
		actor.hatchUntil = 0
		if actor.pendingCelebrate then
			actor.pendingCelebrate = false
			local celebrateName = "celebrate_v81"
			if AnimCatalog and AnimCatalog.unitClipFor then
				local mapped = AnimCatalog.unitClipFor("celebrate", false, false)
				if type(mapped) == "string" then
					celebrateName = mapped
				end
			end
			actor.celebrateUntil = os.clock()
				+ (AnimCatalog and (AnimCatalog.length(celebrateName) or AnimCatalog.length("celebrate")) or 1.6)
		end
		actor.currentClip = nil
		playClip(actor, UnitCatalog.clipFor("idle", false), 0)
	end

	-- Start the hatch pop -> land chain once on spawn and hook track.Completed to advanceChain.
	local function startUnitHatchChain(actor)
		if not actor or not actor.isR15 or actor.hatching then
			return false
		end
		if not AnimationPlayer or not AnimV81Clips or not actor.customClips then
			return false
		end
		local names = if AnimCatalog and AnimCatalog.HatchChain
			then AnimCatalog.HatchChain
			else { "hatch_pop_v81", "hatch_land_v81" }
		local records = {}
		for _, name in ipairs(names) do
			local track = actor.customClips[name]
			local clip = AnimV81Clips.Clips and AnimV81Clips.Clips[name]
			if not track or not clip then
				return false
			end
			records[name] = { name = name, clip = clip, track = track }
		end
		local rarity = actor.record and actor.record.rarity
		local unitKey = actor.record and actor.record.cardId
		local state = AnimationPlayer:startChain(records, "HatchChain", rarity, unitKey)
		if not state then
			return false
		end
		actor.hatchRecords = records
		actor.hatchState = state
		actor.hatching = true
		actor.currentClip = names[1]
		actor.hatchUntil = os.clock() + AnimationPlayer:chainFrames("HatchChain") / AnimV81Clips.Fps + 0.5
		local function onCompleted(completedName)
			if not actor.hatching or actor.currentClip ~= completedName then
				return
			end
			local advanced = AnimationPlayer:advanceChain(records, actor.hatchState)
			if advanced then
				actor.currentClip = advanced
				hatchLandingCue(actor, advanced)
			else
				finishUnitHatch(actor)
			end
		end
		for name, rec in pairs(records) do
			if rec.track and rec.track.Completed then
				rec.track.Completed:Connect(function()
					onCompleted(name)
				end)
			end
		end
		return true
	end

	-- One rarity head-tilt offset per unit rig on spawn (welded accessories follow the Neck Motor6D).
	local function applyUnitVariation(actor)
		if not actor or not actor.isR15 or not actor.model or not AnimationPlayer then
			return
		end
		local rarity = actor.record and actor.record.rarity
		local uid = tonumber(actor.record and actor.record.uid) or 1
		local direction = if uid % 2 == 0 then 1 else -1
		pcall(AnimationPlayer.applyRigVariation, AnimationPlayer, actor.model, rarity, direction)
	end

	local function destroyActor(actor)
		local model = actor.model
		actors[model] = nil
		local list = actorsByPlayer[actor.player]
		if list then
			for i, a in ipairs(list) do
				if a == actor then
					table.remove(list, i)
					break
				end
			end
		end
		if model and model.Parent then
			model:Destroy()
		end
	end

	local function clearUnits(player)
		local list = actorsByPlayer[player]
		if not list then
			return
		end
		local copy = table.clone(list)
		for _, a in ipairs(copy) do
			destroyActor(a)
		end
		actorsByPlayer[player] = nil
	end

	local function countActors(player)
		local list = actorsByPlayer[player]
		return list and #list or 0
	end

	-- Standard R15 unit: the Humanoid walks to its wander target (AutoRotate faces the move direction) and the
	-- official R15 idle / walk / run clips play through the Animator at a speed that matches the ground speed.
	local function stepR15Actor(actor, dt, now, cx, cz, half)
		local model, humanoid, root = actor.model, actor.humanoid, actor.root
		if not model or not model.Parent or not humanoid or not humanoid.Parent or not root or not root.Parent then
			return false
		end
		local groundY = actor.groundY
		if actor.hatching and actor.hatchUntil > 0 and now > actor.hatchUntil then
			finishUnitHatch(actor)
		end
		local pos = root.Position
		-- Pushed off the pad: put the unit back inside the plot and let it idle.
		if not HatchMath.isInPlot(cx, cz, pos.X, pos.Z, half) then
			local x, z = HatchMath.clampToPlot(cx, cz, pos.X, pos.Z, half)
			actor.x, actor.z = x, z
			model:PivotTo(CFrame.new(x, groundY + actor.rootHeight, z))
			humanoid.WalkSpeed = 0
			actor.state = "idle"
			actor.nextThink = now + 0.3
			actor.emoteUntil = 0
			actor.emoteKind = nil
			playClip(actor, UnitCatalog.clipFor("idle", false), 0)
			return true
		end
		if pos.Y < groundY + actor.rootHeight - 3 then
			-- Fell below the pad (should not happen): lift the rig back on top of it.
			model:PivotTo(CFrame.new(actor.x, groundY + actor.rootHeight, actor.z))
		end
		if actor.state == "idle" then
			playClip(actor, UnitCatalog.clipFor("idle", false), 0)
			if actor.emoteUntil > now and actor.emoteKind == "spin" then
				local k = math.clamp((now - actor.emoteStart) / HatchMath.UnitEmoteSeconds, 0, 1)
				model:PivotTo(
					CFrame.new(pos.X, groundY + actor.rootHeight, pos.Z)
						* CFrame.Angles(0, actor.yaw + k * math.pi * 2, 0)
				)
			elseif actor.spinFix then
				actor.spinFix = false
				model:PivotTo(CFrame.new(pos.X, groundY + actor.rootHeight, pos.Z) * CFrame.Angles(0, actor.yaw, 0))
			end
			if now >= actor.nextThink then
				if actor.emoteUntil <= now and math.random() < 0.32 then
					actor.emoteKind = (math.random() < 0.5) and "hop" or "spin"
					actor.emoteStart = now
					actor.emoteUntil = now + HatchMath.UnitEmoteSeconds
					actor.nextThink = now + HatchMath.UnitEmoteSeconds + 0.6
					if actor.emoteKind == "hop" then
						pcall(function()
							humanoid.Jump = true
						end)
					else
						local look = root.CFrame.LookVector
						actor.yaw = math.atan2(-look.X, -look.Z)
						actor.spinFix = true
					end
				else
					local tx, tz = HatchMath.wanderTarget(cx, cz, math.random(), math.random(), half)
					local dist = HatchMath.distance2D(pos.X, pos.Z, tx, tz)
					actor.targetX, actor.targetZ = tx, tz
					actor.run = dist >= HatchMath.UnitRunDistance
					actor.state = "walk"
					actor.emoteUntil = 0
					actor.emoteKind = nil
					actor.spinFix = false
					actor.stuckTime = 0
					actor.repathAt = now + 0.5
					actor.prevX, actor.prevZ = pos.X, pos.Z
					local walkSpeed = actor.run and HatchMath.UnitRunSpeed or HatchMath.UnitWalkSpeed
					humanoid.WalkSpeed = walkSpeed
					humanoid:MoveTo(Vector3.new(tx, groundY, tz))
					playClip(actor, UnitCatalog.clipFor("walk", actor.run), walkSpeed)
				end
			end
		elseif actor.state == "walk" then
			local walkSpeed = actor.run and HatchMath.UnitRunSpeed or HatchMath.UnitWalkSpeed
			humanoid.WalkSpeed = walkSpeed
			playClip(actor, UnitCatalog.clipFor("walk", actor.run), walkSpeed)
			if now >= actor.repathAt then
				actor.repathAt = now + 0.5
				humanoid:MoveTo(Vector3.new(actor.targetX, groundY, actor.targetZ))
			end
			local moved = HatchMath.distance2D(actor.prevX, actor.prevZ, pos.X, pos.Z)
			actor.prevX, actor.prevZ = pos.X, pos.Z
			if moved < walkSpeed * dt * 0.25 then
				actor.stuckTime += dt
			else
				actor.stuckTime = math.max(0, actor.stuckTime - dt * 2)
			end
			local arrived = HatchMath.distance2D(pos.X, pos.Z, actor.targetX, actor.targetZ) <= HatchMath.UnitArrive
			if arrived or actor.stuckTime > 1.5 then
				humanoid:MoveTo(Vector3.new(pos.X, groundY, pos.Z))
				humanoid.WalkSpeed = 0
				actor.state = "idle"
				actor.nextThink = now
					+ HatchMath.UnitIdleMin
					+ math.random() * (HatchMath.UnitIdleMax - HatchMath.UnitIdleMin)
				actor.emoteUntil = 0
				actor.emoteKind = nil
				actor.stuckTime = 0
				playClip(actor, UnitCatalog.clipFor("idle", false), 0)
			end
		end
		actor.x, actor.z = pos.X, pos.Z
		return true
	end

	local function stepActor(actor, dt, now)
		local model = actor.model
		local player = actor.player
		local data = playerData[player]
		if not model or not model.Parent or not player.Parent or not data then
			return false
		end
		local plotIndex = data.plot or 0
		local plotModel = plotIndex > 0 and getPlotModel(plotIndex) or nil
		local pad = plotModel and plotModel:FindFirstChild("Pad")
		if not pad then
			return true
		end
		local cx, cz = pad.Position.X, pad.Position.Z
		local half = HatchMath.PlotHalfExtent
		actor.groundY = pad.Position.Y + pad.Size.Y / 2
		if actor.isR15 then
			return stepR15Actor(actor, dt, now, cx, cz, half)
		end
		local x, z = actor.x, actor.z
		if not HatchMath.isInPlot(cx, cz, x, z, half) then
			x, z = HatchMath.clampToPlot(cx, cz, x, z, half)
			actor.x, actor.z = x, z
			actor.state = "idle"
			actor.nextThink = now + 0.3
			playClip(actor, UnitCatalog.clipFor("idle", false))
		end
		if actor.state == "idle" then
			playClip(actor, UnitCatalog.clipFor("idle", false))
			if now >= actor.nextThink then
				if actor.emoteUntil <= now and math.random() < 0.32 then
					actor.emoteKind = (math.random() < 0.5) and "hop" or "spin"
					actor.emoteStart = now
					actor.emoteUntil = now + HatchMath.UnitEmoteSeconds
					actor.nextThink = now + HatchMath.UnitEmoteSeconds + 0.6
				else
					local tx, tz = HatchMath.wanderTarget(cx, cz, math.random(), math.random(), half)
					local dist = HatchMath.distance2D(x, z, tx, tz)
					actor.targetX, actor.targetZ = tx, tz
					actor.run = dist >= HatchMath.UnitRunDistance
					actor.state = "walk"
					actor.emoteUntil = 0
					playClip(actor, UnitCatalog.clipFor("walk", actor.run))
				end
			end
		elseif actor.state == "walk" then
			local speed = actor.run and HatchMath.UnitRunSpeed or HatchMath.UnitWalkSpeed
			local nx, nz, _, before = HatchMath.stepToward(x, z, actor.targetX, actor.targetZ, speed * dt)
			nx, nz = HatchMath.clampToPlot(cx, cz, nx, nz, half)
			x, z = nx, nz
			actor.x, actor.z = x, z
			local mx = actor.targetX - x
			local mz = actor.targetZ - z
			if before > 1e-4 then
				actor.yaw = math.atan2(-mx, -mz)
			end
			if HatchMath.distance2D(x, z, actor.targetX, actor.targetZ) <= HatchMath.UnitArrive then
				actor.state = "idle"
				actor.nextThink = now
					+ HatchMath.UnitIdleMin
					+ math.random() * (HatchMath.UnitIdleMax - HatchMath.UnitIdleMin)
				actor.emoteUntil = 0
				playClip(actor, UnitCatalog.clipFor("idle", false))
			end
		end
		local yOff = 0
		local yaw = actor.yaw
		if actor.emoteUntil > now and actor.emoteKind then
			local k = math.clamp((now - actor.emoteStart) / HatchMath.UnitEmoteSeconds, 0, 1)
			if actor.emoteKind == "hop" then
				yOff = math.sin(k * math.pi) * 1.4
			else
				yaw = actor.yaw + k * math.pi * 2
			end
		end
		local pos = Vector3.new(x, actor.groundY + HatchMath.UnitRootHeight + yOff, z)
		local facing = Vector3.new(pos.X - math.sin(yaw), pos.Y, pos.Z - math.cos(yaw))
		model:PivotTo(CFrame.lookAt(pos, facing))
		local joints = actor.joints
		if joints then
			local moving = actor.state == "walk"
			local rate = moving and (actor.run and 12 or 8.5) or 2.2
			actor.walkPhase += rate * dt
			local swing = moving and (math.sin(actor.walkPhase) * (actor.run and 0.8 or 0.55)) or 0
			local idle = moving and 0 or math.sin(actor.walkPhase) * 0.07
			joints.armL.C0 = joints.armLBase * CFrame.Angles(swing + idle, 0, math.rad(4))
			joints.armR.C0 = joints.armRBase * CFrame.Angles(-swing - idle, 0, math.rad(-4))
			joints.legL.C0 = joints.legLBase * CFrame.Angles(-swing, 0, 0)
			joints.legR.C0 = joints.legRBase * CFrame.Angles(swing, 0, 0)
		end
		return true
	end

	local function updateUnits(dt, now)
		unitAccum += dt
		if unitAccum < 1 / 20 then
			return
		end
		local step = math.min(unitAccum, 0.1)
		unitAccum = 0
		local dead = {}
		for _, actor in pairs(actors) do
			local ok, alive = pcall(stepActor, actor, step, now)
			if not ok or not alive then
				table.insert(dead, actor)
			end
		end
		for _, actor in ipairs(dead) do
			pcall(destroyActor, actor)
		end
	end
	-- Spawn a unit rig from a loaded module: standard R15 when the module says rigType = "R15" (Humanoid
	-- walk + official R15 clips), else the old custom-rig unitpipe module (anchored root + joint swing).
	local function spawnFromUnitModule(mod, cardId, x, z, groundY, isFallback, legacyR15, parentFolder)
		if type(mod) ~= "table" then
			return nil
		end
		if mod.rigType == "R15" then
			local scale = tonumber(mod.scale) or 1
			if scale <= 0 then
				scale = 1
			end
			local rootHeight = tonumber(mod.rootHeight)
				or (R15Catalog and R15Catalog.rootHeight(scale))
				or HatchMath.UnitRootHeight
			local hipHeight = tonumber(mod.hipHeight) or (R15Catalog and R15Catalog.hipHeight(scale)) or nil
			local cf = CFrame.new(x, groundY + rootHeight, z)
			local r15Key = if legacyR15 then AssetCache.unitLegacyR15Key(cardId) else AssetCache.unitKey(cardId, false)
			local ok, rig, hum, tracks = pcall(function()
				return RigCache.spawn(r15Key, function(folder, buildCF)
					return mod.spawn(folder, buildCF)
				end, parentFolder or unitsFolder, cf)
			end)
			if ok and rig and hum then
				local rootPart = rig.PrimaryPart or rig:FindFirstChild("HumanoidRootPart")
				local okPrep = rootPart ~= nil
				if okPrep then
					okPrep = pcall(prepareR15Rig, rig, hum, rootPart, hipHeight)
				end
				if okPrep then
					-- Custom clips: one track per clip, loaded once on this spawned rig; the stock tracks stay as fallback.
					local customClips = nil
					if AnimCatalog and R15AnimClips then
						local okCustom, loadedCustom = pcall(R15AnimClips.load, hum, AnimCatalog.UnitClips)
						if okCustom then
							customClips = loadedCustom
						end
					end
					return {
						model = rig,
						humanoid = hum,
						root = rootPart,
						clips = tracks,
						custom = customClips,
						modulePlay = mod.play,
						kind = "r15",
						r15 = { scale = scale, rootHeight = rootHeight, hipHeight = hipHeight or 0 },
					}
				end
				pcall(function()
					rig:Destroy()
				end)
				warn(
					"[HatchServer] R15 unit rig for "
						.. tostring(cardId)
						.. " failed to prepare. Trying the legacy fallback model."
				)
			elseif ok and typeof(rig) == "Instance" then
				pcall(function()
					rig:Destroy()
				end)
				warn(
					"[HatchServer] R15 unit model for "
						.. tostring(cardId)
						.. " returned no Humanoid. Trying the legacy fallback model."
				)
			else
				warn(
					"[HatchServer] R15 unit model for "
						.. tostring(cardId)
						.. " failed to spawn: "
						.. tostring(rig)
						.. ". Trying the legacy fallback model."
				)
			end
			return nil
		end
		local spawnCF = CFrame.new(x, groundY + HatchMath.UnitLegacyRootHeight, z)
		local ok, rig, hum, tracks = pcall(function()
			return RigCache.spawn(AssetCache.unitKey(cardId, isFallback), function(folder, buildCF)
				return mod.spawn(folder, buildCF)
			end, parentFolder or unitsFolder, spawnCF)
		end)
		if ok and rig and hum then
			local rootPart = rig.PrimaryPart or rig:FindFirstChild("HumanoidRootPart")
			local okPrep = rootPart ~= nil
			if okPrep then
				okPrep = pcall(prepareRig, rig, hum, rootPart)
			end
			if okPrep then
				return {
					model = rig,
					humanoid = hum,
					root = rootPart,
					clips = tracks,
					modulePlay = mod.play,
					kind = if isFallback then "legacy" else "unitpipe",
					r15 = nil,
				}
			end
			pcall(function()
				rig:Destroy()
			end)
			warn(
				"[HatchServer] Unit rig for "
					.. tostring(cardId)
					.. " failed to prepare. Using the part-built stand-in unit."
			)
		elseif ok and typeof(rig) == "Instance" then
			pcall(function()
				rig:Destroy()
			end)
			warn(
				"[HatchServer] Unit model for "
					.. tostring(cardId)
					.. " returned no Humanoid. Using the part-built stand-in unit."
			)
		else
			warn(
				"[HatchServer] Unit model for "
					.. tostring(cardId)
					.. " failed to spawn: "
					.. tostring(rig)
					.. ". Using the part-built stand-in unit."
			)
		end
		return nil
	end

	-- Spawn order: new R15 model -> legacy R15 model (entry.legacy) -> old custom-rig fallback
	-- model (entry.fallback) -> part-built stand-in.
	spawnUnitModel = function(player, record, x, z, groundY)
		if record.hidden then
			return nil
		end
		if not player.Parent or countActors(player) >= HatchMath.UnitModelCap then
			return nil
		end
		local spawned = spawnFromUnitModule(getUnitModule(record.cardId), record.cardId, x, z, groundY, false)
		if not spawned then
			spawned = spawnFromUnitModule(getLegacyUnitModule(record.cardId), record.cardId, x, z, groundY, false, true)
		end
		if not spawned then
			spawned = spawnFromUnitModule(getFallbackUnitModule(record.cardId), record.cardId, x, z, groundY, true)
		end
		if not spawned then
			local rig, hum, r, j = buildFallbackRig(record.rarity)
			prepareRig(rig, hum, r)
			spawned = {
				model = rig,
				humanoid = hum,
				root = r,
				clips = nil,
				modulePlay = nil,
				kind = "fallback",
				r15 = nil,
				joints = j,
			}
		end
		local model = spawned.model
		model.Name = "HatchedUnit_" .. tostring(record.cardId)
		model.Parent = unitsFolder
		local actor = newActor(
			player,
			record,
			model,
			spawned.humanoid,
			spawned.root,
			groundY,
			x,
			z,
			spawned.clips,
			spawned.joints,
			spawned.modulePlay,
			spawned.r15
		)
		actor.kind = spawned.kind
		actor.customClips = spawned.custom
		applyUnitVariation(actor)
		return actor
	end

	-- ===== Burst at 30 s: add the unit to saved data and spawn its NPC =====
	-- Add the hatched unit to saved data only. Used only by the burst after the full 30 s hatch.
	local function grantHatchUnit(data, hatch, dx, dz)
		local card = hatch.card
		if type(data) ~= "table" or type(card) ~= "table" then
			return nil
		end
		if type(data.units) ~= "table" then
			data.units = {}
		end
		-- Full unit list: do not rank up, do not spawn an unsaved model, and keep the saved data unchanged.
		if #data.units >= GameLogic.MaxUnits then
			return nil
		end
		local maxRank = 0
		for _, u in ipairs(data.units) do
			if type(u) == "table" and u.cardId == card.id and (tonumber(u.rank) or 0) > maxRank then
				maxRank = math.floor(tonumber(u.rank) or 0)
			end
		end
		local rank = GameLogic.unitRankAfterHatch(maxRank)
		if maxRank >= 1 then
			for _, u in ipairs(data.units) do
				if type(u) == "table" and u.cardId == card.id then
					u.rank = rank
				end
			end
		end
		local nextUid = math.floor(tonumber(data.nextUnitUid) or 1)
		for _, u in ipairs(data.units) do
			if type(u) == "table" and (tonumber(u.uid) or 0) >= nextUid then
				nextUid = math.floor(tonumber(u.uid) or 0) + 1
			end
		end
		if nextUid < 1 then
			nextUid = 1
		end
		local record = {
			uid = nextUid,
			cardId = card.id,
			rarity = card.rarity,
			rank = rank,
			dx = dx or 0,
			dz = dz or 0,
			hidden = false,
		}
		data.nextUnitUid = nextUid + 1
		table.insert(data.units, record)
		return record
	end

	spawnUnit = function(player, data, hatch)
		local card = hatch.card
		local model = getPlotModel(hatch.plotIndex)
		local pad = model and model:FindFirstChild("Pad")
		local cx = pad and pad.Position.X or hatch.x
		local cz = pad and pad.Position.Z or hatch.z
		local groundY = pad and (pad.Position.Y + pad.Size.Y / 2) or hatch.groundY
		local dx, dz = HatchMath.clampOffsetToPlot(hatch.x - cx, hatch.z - cz)
		local record = grantHatchUnit(data, hatch, dx, dz)
		if not record then
			if data.carriedCard == card.id and not player:GetAttribute("CarryingCardId") then
				player:SetAttribute("CarryingCardId", card.id)
				player:SetAttribute("CarryingCardRarity", card.rarity)
			end
			notify(player, "Your unit list is full (" .. tostring(GameLogic.MaxUnits) .. "). No unit was added.")
			pushState(player)
			return
		end
		-- The first free pack hatch grants its own unit; it never clears a carried card.
		if not hatch.firstPack and data.carriedCard == card.id then
			data.carriedCard = ""
		end
		local rank = record.rank
		local sx, sz = HatchMath.clampToPlot(cx, cz, cx + dx, cz + dz)
		if onDailyEvent then
			onDailyEvent(player, "hatch")
		end
		-- 0.111.0 Retention stage 3: hatch coin bonus by rarity (Common 100 .. Mythic 1,500).
		-- 0.114.0 Steal stage 3: a stolen buried card hatch pays 2.0x hatch coins and grants one
		-- copy of every card in the zone's stand pack (9 cards, or 10 in Zone 6), all at once.
		local stolenHatch = not hatch.firstPack
		local hatchBonus = if stolenHatch
			then GameLogic.stolenHatchCoinBonus(card.rarity)
			else GameLogic.hatchCoinBonus(card.rarity)
		if hatchBonus > 0 then
			data.coins = GameLogic.addCoins(data.coins, hatchBonus)
		end
		local stolenCards = 0
		if stolenHatch then
			local packId = string.match(tostring(card.id), "^(p%d+)%-")
			if packId and GameLogic.getPack(packId) then
				stolenCards = GameLogic.grantStolenPackCards(data, packId)
				if updateStats then
					updateStats(player)
				end
			end
		end
		local inc = GameLogic.unitIncomeShown(data, record)
		local actor = spawnUnitModel(player, record, sx, sz, groundY)
		if actor then
			actor.firstPackHatch = hatch.firstPack == true
			actor.firstHatchIncome = inc
			startUnitHatchChain(actor)
		end
		-- Rare or better hatch (and the first-pack hatch even when Common): after the pop/land chain
		-- the unit plays the one-shot celebrate clip, then returns to idle.
		if
			actor
			and AnimCatalog
			and (
				hatch.firstPack == true
				or card.rarity == "Rare"
				or card.rarity == "Epic"
				or card.rarity == "Legendary"
				or card.rarity == "Mythic"
			)
		then
			actor.pendingCelebrate = true
			if not actor.hatching then
				actor.celebrateUntil = os.clock()
					+ (AnimCatalog.length("celebrate_v81") or AnimCatalog.length("celebrate") or 1.6)
				playClip(actor, "idle", 0)
			end
		end
		-- v2 hatch stinger per rarity (Rare / Epic / Legendary; Mythic plays the victory jingle).
		if card.rarity == "Rare" then
			audioCue(player, "hatch_rare")
		elseif card.rarity == "Epic" then
			audioCue(player, "hatch_epic")
		elseif card.rarity == "Legendary" then
			audioCue(player, "hatch_legendary")
		elseif card.rarity == "Mythic" then
			audioCue(player, "mythic_victory")
		end
		local anchorPos = if hatch.anchor and hatch.anchor.Parent
			then hatch.anchor.Position
			else Vector3.new(hatch.x, groundY + 5.2, hatch.z)
		if card.rarity == "Rare" or card.rarity == "Epic" or card.rarity == "Legendary" or card.rarity == "Mythic" then
			feelCue(player, "hatch_rare_lands", { position = anchorPos, rarity = card.rarity, name = card.name })
		else
			feelCue(player, "hatch_lands", { position = anchorPos, rarity = card.rarity, name = card.name })
		end
		Funnel.log(player, "first_hatch", { cardId = card.id, rarity = card.rarity, rank = rank })
		if hatch.firstPack and advanceGuide then
			advanceGuide(player, "hatch")
		end
		if hatch.firstPack and onFirstUnitLanded then
			onFirstUnitLanded(player)
		end
		local hatchText = card.name .. " hatched! +" .. formatCoins(inc) .. "/s"
		if stolenCards > 0 then
			hatchText ..= " · +" .. tostring(stolenCards) .. " cards"
		end
		if hatchBonus > 0 then
			hatchText ..= " · +" .. formatCoins(hatchBonus) .. " coins"
		end
		notify(player, hatchText)
		pushState(player)
		if refreshPedestalForPlot then
			refreshPedestalForPlot(hatch.plotIndex or (data.plot or 0))
		end
		task.spawn(function()
			saveData(player, { critical = true, reason = "hatch" })
		end)
	end

	-- ===== Public hooks for GameServer =====
	local api = {}

	-- First Minute pass (0.108.0): GameServer calls this once when the first free pack panel closes.
	api.startFirstPackHatch = startFirstPackHatch

	-- ===== Best unit pedestal on each plot =====
	-- Each plot has one display part (Plot.Pedestal) built in the place. The server picks the highest
	-- income per second unit among the plot's owners, shows that unit's real R15 model idling on the
	-- pedestal and keeps a small name / tier / income label above it. Only the server picks and builds
	-- it; the old display is destroyed whenever the best unit changes or the plot empties.
	local pedestalStates = {}

	local function destroyPedestalDisplay(state)
		if state and state.display then
			pcall(function()
				state.display:Destroy()
			end)
			state.display = nil
		end
	end

	local function updatePedestalLabel(pedestal, best)
		if not pedestal or not pedestal.Parent then
			return
		end
		local gui = pedestal:FindFirstChild("PedestalLabel")
		if not gui then
			return
		end
		local nameLbl = gui:FindFirstChild("UnitName", true)
		local infoLbl = gui:FindFirstChild("UnitInfo", true)
		if not best then
			gui.Enabled = false
			return
		end
		gui.Enabled = true
		if nameLbl then
			nameLbl.Text = best.card.name
		end
		if infoLbl then
			infoLbl.Text = string.upper(tostring(best.card.rarity or "Common"))
				.. " · +$"
				.. formatCoins(best.income)
				.. "/s"
			local rarityColor = RARITY_COLORS[best.card.rarity]
			if rarityColor then
				infoLbl.TextColor3 = rarityColor
			end
		end
	end

	local function bestUnitForPlot(plotIndex, excludePlayer)
		local best = nil
		for owner, ownerData in pairs(playerData) do
			if
				owner ~= excludePlayer
				and owner.Parent
				and ownerData.plot == plotIndex
				and type(ownerData.units) == "table"
			then
				local unit = SocialLogic.pickBestUnit(ownerData.units, function(record)
					return GameLogic.unitIncomeShown(ownerData, record)
				end)
				if unit then
					local card = cardById[unit.cardId]
					local income = SocialLogic.clampIncome(GameLogic.unitIncomeShown(ownerData, unit))
					if card and income > 0 then
						local uid = tonumber(unit.uid) or 0
						if
							best == nil
							or income > best.income
							or (income == best.income and owner.UserId < best.playerId)
							or (income == best.income and owner.UserId == best.playerId and uid < best.uid)
						then
							best = {
								unit = unit,
								card = card,
								income = income,
								playerId = owner.UserId,
								uid = uid,
							}
						end
					end
				end
			end
		end
		return best
	end

	local function buildPedestalDisplay(plotModel, pedestal, best)
		local topY = pedestal.Position.Y + pedestal.Size.Y / 2
		local x = pedestal.Position.X
		local z = pedestal.Position.Z
		local spawned =
			spawnFromUnitModule(getUnitModule(best.card.id), best.card.id, x, z, topY, false, false, plotModel)
		if not spawned or spawned.kind ~= "r15" then
			if spawned and spawned.model then
				pcall(function()
					spawned.model:Destroy()
				end)
			end
			spawned =
				spawnFromUnitModule(getLegacyUnitModule(best.card.id), best.card.id, x, z, topY, false, true, plotModel)
		end
		if not spawned or spawned.kind ~= "r15" then
			if spawned and spawned.model then
				pcall(function()
					spawned.model:Destroy()
				end)
			end
			return nil
		end
		local model = spawned.model
		model.Name = "BestUnitDisplay"
		model:SetAttribute("PedestalDisplay", true)
		model:SetAttribute("CardId", best.card.id)
		model:SetAttribute("OwnerId", best.playerId)
		local root = spawned.root
		local rootPos = if root then root.Position else Vector3.new(x, topY + HatchMath.UnitRootHeight, z)
		local pad = plotModel:FindFirstChild("Pad")
		local targetX = if pad then pad.Position.X else x
		local targetZ = if pad then pad.Position.Z else (z - 8)
		local yaw = math.atan2(-(targetX - rootPos.X), -(targetZ - rootPos.Z))
		pcall(function()
			model:PivotTo(CFrame.new(rootPos) * CFrame.Angles(0, yaw, 0))
		end)
		-- The pedestal model is a real R15 rig, but it is anchored and never walks or collides.
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.Massless = true
			end
		end
		if spawned.humanoid then
			pcall(function()
				spawned.humanoid.WalkSpeed = 0
				spawned.humanoid.JumpPower = 0
				spawned.humanoid.AutoRotate = false
				spawned.humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end)
		end
		local custom = nil
		if AnimCatalog and R15AnimClips and spawned.humanoid then
			local okCustom, loaded = pcall(R15AnimClips.load, spawned.humanoid, AnimCatalog.UnitClips)
			if okCustom then
				custom = loaded
			end
		end
		local actorStub = {
			record = { cardId = best.card.id },
			model = model,
			humanoid = spawned.humanoid,
			clips = spawned.clips,
			modulePlay = spawned.modulePlay,
			customClips = custom,
			idleToggle = false,
			celebrateUntil = 0,
			currentClip = nil,
			currentSpeedScale = nil,
			isR15 = true,
			scale = spawned.r15 and spawned.r15.scale or 1,
		}
		local okPlay = pcall(playClip, actorStub, "idle", 0)
		if not okPlay or not actorStub.currentClip then
			local idleTrack = spawned.clips and spawned.clips.idle
			if idleTrack then
				pcall(function()
					idleTrack.Looped = true
					idleTrack.Priority = Enum.AnimationPriority.Idle
					idleTrack:Play(0.1)
				end)
			end
		end
		return model
	end

	refreshPedestalForPlot = function(plotIndex, excludePlayer)
		if type(plotIndex) ~= "number" or plotIndex <= 0 then
			return
		end
		local plotModel = getPlotModel(plotIndex)
		if not plotModel then
			return
		end
		local pedestal = plotModel:FindFirstChild("Pedestal")
		if not pedestal then
			return
		end
		local state = pedestalStates[plotIndex]
		if not state then
			state = {}
			pedestalStates[plotIndex] = state
		end
		local best = bestUnitForPlot(plotIndex, excludePlayer)
		if not best then
			destroyPedestalDisplay(state)
			state.signature = nil
			state.cardId = nil
			updatePedestalLabel(pedestal, nil)
			return
		end
		local signature = tostring(best.card.id)
			.. "|"
			.. tostring(best.card.name)
			.. "|"
			.. tostring(best.card.rarity)
			.. "|"
			.. formatCoins(best.income)
		updatePedestalLabel(pedestal, best)
		if state.cardId == best.card.id and state.display and state.display.Parent == plotModel then
			state.signature = signature
			return
		end
		destroyPedestalDisplay(state)
		local model = buildPedestalDisplay(plotModel, pedestal, best)
		if model then
			state.display = model
			state.cardId = best.card.id
			state.signature = signature
		else
			state.signature = nil
			state.cardId = nil
			warn("[HatchServer] Could not build the best unit pedestal model for " .. tostring(best.card.id))
		end
	end

	api.refreshPlotPedestal = function(plotIndex, excludePlayer)
		refreshPedestalForPlot(plotIndex, excludePlayer)
	end

	api.refreshPedestal = function(player)
		local data = playerData[player]
		if not data then
			return
		end
		refreshPedestalForPlot(data.plot or 0)
	end

	local function findActorForRecord(player, record)
		local list = actorsByPlayer[player]
		if not list then
			return nil
		end
		for _, a in ipairs(list) do
			if a.record == record then
				return a
			end
		end
		return nil
	end

	local function spawnRecordModel(player, record)
		local data = playerData[player]
		if not data then
			return false
		end
		local plotIndex = data.plot or 0
		local model = plotIndex > 0 and getPlotModel(plotIndex) or nil
		local pad = model and model:FindFirstChild("Pad")
		if not pad then
			return false
		end
		local cx, cz = pad.Position.X, pad.Position.Z
		local groundY = pad.Position.Y + pad.Size.Y / 2
		local dx, dz = HatchMath.clampOffsetToPlot(tonumber(record.dx) or 0, tonumber(record.dz) or 0)
		return spawnUnitModel(player, record, cx + dx, cz + dz, groundY) ~= nil
	end

	-- HIDE / SHOW a unit in the plot. Hidden units stay in data.units and keep earning coins.
	api.setUnitHidden = function(player, uid, hidden)
		local data = playerData[player]
		if not data or type(data.units) ~= "table" then
			return false, "No units yet."
		end
		if type(hidden) ~= "boolean" then
			return false, "Bad request."
		end
		local index = GameLogic.findUnitIndex(data.units, tonumber(uid))
		if not index then
			return false, "Unit not found."
		end
		local record = data.units[index]
		if record.hidden == hidden then
			return true, hidden and "Unit is already hidden." or "Unit is already shown."
		end
		if hidden then
			record.hidden = true
			local actor = findActorForRecord(player, record)
			if actor then
				destroyActor(actor)
			end
		else
			record.hidden = false
			if not findActorForRecord(player, record) and not spawnRecordModel(player, record) then
				record.hidden = true
				return false, "Your plot is full of unit models. Hide another unit first."
			end
		end
		local text = hidden and "Unit hidden. It still earns coins." or "Unit shown in the Safe Zone."
		notify(player, text)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = false, reason = "unit_visibility" })
		end)
		return true, text
	end

	-- SELL a duplicate unit for coins. The last copy of a card can never be sold.
	api.sellUnit = function(player, uid)
		local data = playerData[player]
		if not data or type(data.units) ~= "table" then
			return false, "No units yet."
		end
		local index = GameLogic.findUnitIndex(data.units, tonumber(uid))
		if not index then
			return false, "Unit not found."
		end
		if not GameLogic.canSellUnit(data.units, index) then
			return false, "You cannot sell your last copy of a card."
		end
		local record = data.units[index]
		local value = GameLogic.unitSellValue(record)
		local actor = findActorForRecord(player, record)
		local sprayPos = (actor and actor.root) and actor.root.Position or nil
		if actor then
			destroyActor(actor)
		end
		table.remove(data.units, index)
		data.coins = GameLogic.addCoins(data.coins, value)
		if updateStats then
			updateStats(player)
		end
		if refreshPedestalForPlot then
			refreshPedestalForPlot(data.plot or 0)
		end
		local card = cardById[record.cardId]
		local text = "Sold duplicate " .. (card and card.name or "unit") .. " for +$" .. formatCoins(value)
		notify(player, text)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = true, reason = "sell" })
		end)
		if sprayPos then
			vfxCue(player, { effect = "sale_coin_spray_v81", position = sprayPos + Vector3.new(0, 1.5, 0) })
		end
		return true, text
	end

	api.onPlayerAdded = function(player)
		pulls[player] = { player = player, holding = false, progress = 0, target = nil, hrp = nil }
		local connA = player:GetAttributeChangedSignal("CarryingCardId"):Connect(function()
			refreshCarriedVisual(player)
			refreshPlayerClips(player)
		end)
		local connB = player:GetAttributeChangedSignal("CarryingCardRarity"):Connect(function()
			refreshCarriedVisual(player)
		end)
		carriedConns[player] = { connA, connB }
		-- Restore a card that was in the player's hand when they left.
		local data = playerData[player]
		local savedCard = data and type(data.carriedCard) == "string" and cardById[data.carriedCard] or nil
		if savedCard and not player:GetAttribute("CarryingCardId") then
			player:SetAttribute("CarryingCardId", savedCard.id)
			player:SetAttribute("CarryingCardRarity", savedCard.rarity)
		end
		refreshCarriedVisual(player)
		if data and data.plot and refreshPedestalForPlot then
			refreshPedestalForPlot(data.plot)
		end
	end

	api.onCharacterAdded = function(player)
		local state = pulls[player]
		if state then
			state.holding = false
			unlockHrp(state)
			releaseTarget(state, true)
		end
		refreshCarriedVisual(player)
		playerClips[player] = nil
		refreshPlayerClips(player)
	end

	api.onPlotAssigned = function(player)
		local data = playerData[player]
		if not data then
			return
		end
		local plotIndex = data.plot or 0
		if plotIndex <= 0 or spawnedPlot[player] == plotIndex then
			return
		end
		clearUnits(player)
		spawnedPlot[player] = plotIndex
		if refreshPedestalForPlot then
			refreshPedestalForPlot(plotIndex)
		end
		local model = getPlotModel(plotIndex)
		local pad = model and model:FindFirstChild("Pad")
		if not pad then
			return
		end
		local cx, cz = pad.Position.X, pad.Position.Z
		local groundY = pad.Position.Y + pad.Size.Y / 2
		local units = type(data.units) == "table" and data.units or {}
		for _, record in ipairs(units) do
			if countActors(player) >= HatchMath.UnitModelCap then
				break
			end
			if type(record) == "table" and not record.hidden and cardById[record.cardId] then
				local dx, dz = HatchMath.clampOffsetToPlot(tonumber(record.dx) or 0, tonumber(record.dz) or 0)
				spawnUnitModel(player, record, cx + dx, cz + dz, groundY)
			end
		end
	end

	api.dropCard = function(player, quiet)
		if not player:GetAttribute("CarryingCardId") then
			return
		end
		player:SetAttribute("CarryingCardId", nil)
		player:SetAttribute("CarryingCardRarity", nil)
		local data = playerData[player]
		if data and data.carriedCard and data.carriedCard ~= "" then
			data.carriedCard = ""
			task.spawn(function()
				saveData(player, { critical = false, reason = "carry" })
			end)
		end
		if not quiet then
			notify(player, "You dropped the card.")
		end
	end

	api.onPlayerRemoving = function(player)
		gripWarningShown[player] = nil
		local state = pulls[player]
		if state then
			state.holding = false
			unlockHrp(state)
			releaseTarget(state, true)
			pulls[player] = nil
		end
		-- A hatch still running when the player leaves is cancelled: no unit is granted unless the
		-- full 30 s hatch already finished and spawnUnit ran.
		for i = #hatches, 1, -1 do
			local hatch = hatches[i]
			if hatch.ownerId == player.UserId then
				hatch.cancelled = true
				if hatch.anchor.Parent then
					hatch.anchor:Destroy()
				end
				table.remove(hatches, i)
			end
		end
		local leavingPlot = playerData[player] and playerData[player].plot or 0
		clearUnits(player)
		spawnedPlot[player] = nil
		playerClips[player] = nil
		releaseLivePreview(player)
		if refreshPedestalForPlot then
			refreshPedestalForPlot(leavingPlot, player)
		end
		local bb = carriedVisuals[player]
		if bb then
			bb:Destroy()
			carriedVisuals[player] = nil
		end
		local conns = carriedConns[player]
		if conns then
			for _, c in ipairs(conns) do
				c:Disconnect()
			end
			carriedConns[player] = nil
		end
	end

	-- ===== Heartbeat: pull ring, drain, wobble and units =====
	local lastSync = 0
	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		local now = os.clock()
		local syncNow = now - lastSync >= 0.05
		if syncNow then
			lastSync = now
		end
		for player, state in pairs(pulls) do
			if not player.Parent or not playerData[player] then
				state.holding = false
				unlockHrp(state)
				releaseTarget(state, true)
				pulls[player] = nil
			else
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local target = state.target
				if not hrp or not hum or hum.Health <= 0 then
					state.holding = false
					unlockHrp(state)
					releaseTarget(state, true)
				elseif target then
					local available = target.part.Parent ~= nil
						and target.part:GetAttribute("Available") == true
						and target.part:GetAttribute("Puller") == player.UserId
					if not available then
						state.holding = false
						unlockHrp(state)
						releaseTarget(state, true)
					elseif state.holding then
						local heldDist = HatchMath.distance2D(hrp.Position.X, hrp.Position.Z, target.x, target.z)
						if heldDist > HatchMath.PullRange + 2.5 then
							state.holding = false
							unlockHrp(state)
							releaseTarget(state, true)
						else
							state.progress = HatchMath.advancePull(state.progress, dt, true)
							if HatchMath.isPullComplete(state.progress) then
								completePull(player, state)
							elseif syncNow then
								player:SetAttribute("PullProgress", state.progress)
								target.part:SetAttribute("PullProgress", state.progress)
								if now - (state.lastStruggleTick or 0) >= 0.4 then
									state.lastStruggleTick = now
									audioCue(player, "struggle_tick", target.part.Position)
								end
							end
						end
					else
						local dist = HatchMath.distance2D(hrp.Position.X, hrp.Position.Z, target.x, target.z)
						if dist > HatchMath.PullRange + 2.5 then
							releaseTarget(state, true)
						else
							state.progress = HatchMath.advancePull(state.progress, dt, false)
							if state.progress <= 0 then
								releaseTarget(state, true)
							elseif syncNow then
								player:SetAttribute("PullProgress", state.progress)
								target.part:SetAttribute("PullProgress", state.progress)
							end
						end
					end
				end
			end
		end
		for _, b in ipairs(buried) do
			local part = b.part
			if part.Parent then
				local p = part:GetAttribute("PullProgress")
				if type(p) == "number" and p > 0 then
					b.wobbling = true
					local amp = 0.06 + 0.22 * p
					local wob = math.sin(now * 26) * amp
					setBuriedCFrame(
						b,
						b.baseCF * CFrame.Angles(0, 0, wob) * CFrame.new(0, -0.25 * p + math.abs(wob) * 0.4, 0)
					)
				elseif b.wobbling then
					b.wobbling = false
					setBuriedCFrame(b, b.baseCF)
				end
			end
		end
		updateUnits(dt, now)
	end)

	-- UNITS panel remotes: HIDE / SHOW and SELL. Both handlers re-check ownership from playerData.
	local hideRemote = ensureRemoteFunction("SetUnitHidden")
	local sellRemote = ensureRemoteFunction("SellUnit")
	hideRemote.OnServerInvoke = function(player, uid, hidden)
		if not NetGuard.check(player, "SetUnitHidden", uid, hidden) then
			return false, "Request rejected."
		end
		if not playerData[player] then
			return false, "Your data is still loading."
		end
		return api.setUnitHidden(player, uid, hidden)
	end
	sellRemote.OnServerInvoke = function(player, uid)
		if not NetGuard.check(player, "SellUnit", uid) then
			return false, "Request rejected."
		end
		if not playerData[player] then
			return false, "Your data is still loading."
		end
		return api.sellUnit(player, uid)
	end

	-- UNITS previews: cardId asks for one live rig, "drop:<cardId>" frees one, "none" frees all.
	-- Live clones live in ReplicatedStorage.UnitPreviews only while the panel shows them.
	local previewRemote = ensureRemoteFunction("UnitPreview")
	previewRemote.OnServerInvoke = function(player, cardId)
		if not NetGuard.check(player, "UnitPreview", cardId) then
			return false
		end
		local previewArg: any = cardId
		if previewArg == "none" then
			releaseLivePreview(player)
			return true
		end
		if type(previewArg) == "string" and string.sub(previewArg, 1, 5) == "drop:" then
			local dropId = string.sub(previewArg, 6)
			if dropId == "" then
				return false
			end
			return releaseLivePreview(player, dropId)
		end
		if not playerData[player] then
			return false
		end
		if type(cardById[previewArg]) ~= "table" then
			return false
		end
		local model = makeLivePreview(player, cardId)
		if not model then
			return false
		end
		return model
	end

	return api
end

return HatchServer
