-- apply_hatch.luau: writes the steal-and-hatch loop into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run apply_hatch.luau
-- Run it on the movement baseline place (git checkout -- Place1.rbxl, then run this).
--
-- Inserts:
--   ReplicatedStorage.HatchMath                    (ModuleScript, pure math)
--   ServerScriptService.HatchServer                (ModuleScript, server authority)
--   StarterPlayer.StarterPlayerScripts.HatchClient (LocalScript, UI, input, hatch visuals)
--   ServerStorage.UnitManifest + ServerStorage.Unit_97788675523379 (unitpipe placeholder unit)
--   ReplicatedStorage.Remotes.StealCard, PlaceCard (RemoteEvents)
--   Workspace.MapAdditions.BuriedCards (BuriedCard_p1..p6), Hatches, Units folders
--   StarterGui.HatchGui (PULL button, progress ring, hints)
-- Patches ReplicatedStorage.GameLogic and ServerScriptService.GameServer.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "hatch"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findChild(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = findChild(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local ServerStorage = mustFind(game, "ServerStorage")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Workspace = mustFind(game, "Workspace")
local MapAdditions = mustFind(Workspace, "MapAdditions")

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local function readSource(path)
	return fs.readFile(path)
end

local function replaceOnce(src, old, new, label)
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("patch: could not find " .. label)
	end
	if string.find(src, new, 1, true) then
		-- already patched (idempotent)
	end
	return string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
end

-- ===== 1. Scripts =====
replaceScript(ReplicatedStorage, "HatchMath", "ModuleScript", readSource(srcDir .. "/HatchMath.luau"))
print("applied ReplicatedStorage.HatchMath")
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", readSource(srcDir .. "/HatchServer.luau"))
print("applied ServerScriptService.HatchServer")
replaceScript(StarterPlayerScripts, "HatchClient", "LocalScript", readSource(srcDir .. "/HatchClient.luau"))
print("applied StarterPlayer.StarterPlayerScripts.HatchClient")

-- Unitpipe placeholder unit: the proven test unit (model 97788675523379).
local unitLuaDir = "../tools/unitpipe/out"
local function unitFile(name, fallback)
	local outPath = unitLuaDir .. "/" .. name
	if fs.isFile(outPath) then
		return fs.readFile(outPath)
	end
	return fs.readFile("../tools/unitpipe/examples/" .. fallback)
end
replaceScript(ServerStorage, "UnitManifest", "ModuleScript", unitFile("UnitManifest.lua", "UnitManifest.lua"))
replaceScript(ServerStorage, "Unit_97788675523379", "ModuleScript", unitFile("Unit_97788675523379.lua", "Unit_97788675523379.lua"))
print("applied ServerStorage.UnitManifest + ServerStorage.Unit_97788675523379 (placeholder test unit)")

-- ===== 2. Remotes =====
local remotes = mustFind(ReplicatedStorage, "Remotes")
local function ensureRemote(name)
	local remote = remotes:FindFirstChild(name)
	if not remote then
		remote = roblox.Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotes
	end
	return remote
end
ensureRemote("StealCard")
ensureRemote("PlaceCard")
print("applied Remotes.StealCard, Remotes.PlaceCard")

-- ===== 3. Folders + buried cards =====
local function ensureFolder(parent, name)
	local folder = parent:FindFirstChild(name)
	if not folder then
		folder = roblox.Instance.new("Folder")
		folder.Name = name
		folder.Parent = parent
	end
	return folder
end
local Hatches = ensureFolder(MapAdditions, "Hatches")
ensureFolder(MapAdditions, "Units")
local BuriedCards = ensureFolder(MapAdditions, "BuriedCards")

local CARD_COMMON = "rbxassetid://70879242605548"
local ZONE_COLORS = {
	roblox.Color3.fromRGB(0, 212, 255),
	roblox.Color3.fromRGB(0, 212, 255),
	roblox.Color3.fromRGB(0, 212, 255),
	roblox.Color3.fromRGB(178, 102, 255),
	roblox.Color3.fromRGB(178, 102, 255),
	roblox.Color3.fromRGB(255, 204, 64),
}
local GROUND_Y = 16.2

for _, old in ipairs(BuriedCards:GetChildren()) do
	old:Destroy()
end

local pedestals = mustFind(MapAdditions, "PackPedestals")
for _, ped in ipairs(pedestals:GetChildren()) do
	if ped:IsA("BasePart") and ped:GetAttribute("PackId") then
		local packId = ped:GetAttribute("PackId")
		local zone = tonumber(string.match(packId, "%d+")) or 1
		local accent = ZONE_COLORS[zone] or ZONE_COLORS[1]
		local okCF, pedCF = pcall(function()
			return ped.CFrame
		end)
		if not okCF or not pedCF then
			error("no CFrame on " .. ped.Name)
		end
		local x = pedCF.Position.X + 8
		local z = pedCF.Position.Z - 9
		local baseCF = roblox.CFrame.new(x, GROUND_Y + 0.7, z)
			* roblox.CFrame.Angles(math.rad(-12), math.rad(22), math.rad(6))

		local card = roblox.Instance.new("Part")
		card.Name = "BuriedCard_" .. packId
		card.Anchored = true
		card.CanCollide = false
		card.CanQuery = false
		card.CanTouch = false
		card.Size = roblox.Vector3.new(2.0, 2.8, 0.22)
		card.CFrame = baseCF
		card.Color = roblox.Color3.fromRGB(5, 20, 40)
		card.Material = roblox.Enum.Material.SmoothPlastic
		card.TopSurface = roblox.Enum.SurfaceType.Smooth
		card.BottomSurface = roblox.Enum.SurfaceType.Smooth
		card:SetAttribute("PackId", packId)
		card:SetAttribute("Zone", zone)
		card:SetAttribute("Available", true)
		card.Parent = BuriedCards

		for _, face in ipairs({ roblox.Enum.NormalId.Front, roblox.Enum.NormalId.Back }) do
			local sg = roblox.Instance.new("SurfaceGui")
			sg.Name = "CardFace"
			sg.Face = face
			sg.LightInfluence = 0
			sg.Parent = card
			local img = roblox.Instance.new("ImageLabel")
			img.Name = "CardBack"
			img.Size = roblox.UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Image = CARD_COMMON
			img.ScaleType = roblox.Enum.ScaleType.Fit
			img.Parent = sg
		end

		local glow = roblox.Instance.new("Part")
		glow.Name = "Glow"
		glow.Anchored = true
		glow.CanCollide = false
		glow.CanQuery = false
		glow.CanTouch = false
		glow.Shape = roblox.Enum.PartType.Cylinder
		glow.Size = roblox.Vector3.new(0.08, 5.2, 5.2)
		glow.CFrame = roblox.CFrame.new(x, GROUND_Y + 0.06, z) * roblox.CFrame.Angles(0, 0, math.rad(90))
		glow.Color = accent
		glow.Material = roblox.Enum.Material.Neon
		glow.Transparency = 0.45
		glow:SetAttribute("BaseTransparency", 0.45)
		glow.Parent = card

		local light = roblox.Instance.new("PointLight")
		light.Name = "BuriedGlow"
		light.Color = accent
		light.Brightness = 1.4
		light.Range = 10
		light.Shadows = false
		light.Parent = card
		print(string.format("buried card %s at (%.1f, %.1f) zone %d", packId, x, z, zone))
	end
end

-- ===== 4. HatchGui (touch PULL button, progress ring, hints) =====
local oldGui = StarterGui:FindFirstChild("HatchGui")
if oldGui then
	oldGui:Destroy()
end
local gui = roblox.Instance.new("ScreenGui")
gui.Name = "HatchGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
gui.Enabled = true
gui.Parent = StarterGui

local function corner(parent, radius)
	local c = roblox.Instance.new("UICorner")
	c.CornerRadius = roblox.UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function stroke(parent, color, thickness, transparency)
	local s = roblox.Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

-- PULL touch button (shown by HatchClient on touch devices only, above the SPRINT button)
local stealButton = roblox.Instance.new("TextButton")
stealButton.Name = "StealButton"
stealButton.AnchorPoint = roblox.Vector2.new(1, 1)
stealButton.Position = roblox.UDim2.new(1, -120, 1, -270)
stealButton.Size = roblox.UDim2.fromOffset(96, 96)
stealButton.BackgroundColor3 = roblox.Color3.fromRGB(10, 40, 84)
stealButton.BackgroundTransparency = 0.08
stealButton.BorderSizePixel = 0
stealButton.Text = "PULL"
stealButton.TextColor3 = roblox.Color3.fromRGB(255, 255, 255)
stealButton.FontFace = roblox.Font.fromEnum(roblox.Enum.Font.GothamBlack)
stealButton.TextSize = 22
stealButton.AutoButtonColor = true
stealButton.Active = true
stealButton.Visible = false
stealButton.Parent = gui
corner(stealButton, 18)
stroke(stealButton, roblox.Color3.fromRGB(0, 212, 255), 2.5, 0.05)

-- Progress ring (24 cyan segments around the kit's energy ring sprite)
local ringRoot = roblox.Instance.new("Frame")
ringRoot.Name = "RingRoot"
ringRoot.AnchorPoint = roblox.Vector2.new(0.5, 1)
ringRoot.Position = roblox.UDim2.new(0.5, 0, 1, -150)
ringRoot.Size = roblox.UDim2.fromOffset(124, 124)
ringRoot.BackgroundTransparency = 1
ringRoot.BorderSizePixel = 0
ringRoot.Visible = false
ringRoot.Parent = gui

local ringSprite = roblox.Instance.new("ImageLabel")
ringSprite.Name = "RingSprite"
ringSprite.Size = roblox.UDim2.fromScale(1, 1)
ringSprite.BackgroundTransparency = 1
ringSprite.Image = "rbxassetid://78527503737632"
ringSprite.ImageTransparency = 0.45
ringSprite.ScaleType = roblox.Enum.ScaleType.Fit
ringSprite.ZIndex = 1
ringSprite.Parent = ringRoot

for i = 1, 24 do
	local ang = (i - 1) / 24 * math.pi * 2
	local seg = roblox.Instance.new("Frame")
	seg.Name = "Seg" .. i
	seg.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
	seg.Position = roblox.UDim2.fromOffset(62 + math.cos(ang) * 43, 62 + math.sin(ang) * 43)
	seg.Size = roblox.UDim2.fromOffset(6, 14)
	seg.Rotation = math.deg(ang) + 90
	seg.BackgroundColor3 = roblox.Color3.fromRGB(18, 40, 72)
	seg.BorderSizePixel = 0
	seg.ZIndex = 2
	seg.Parent = ringRoot
	corner(seg, 3)
end

local ringText = roblox.Instance.new("TextLabel")
ringText.Name = "RingText"
ringText.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
ringText.Position = roblox.UDim2.fromScale(0.5, 0.5)
ringText.Size = roblox.UDim2.fromOffset(76, 30)
ringText.BackgroundTransparency = 1
ringText.Text = "E"
ringText.FontFace = roblox.Font.fromEnum(roblox.Enum.Font.GothamBlack)
ringText.TextSize = 22
ringText.TextColor3 = roblox.Color3.fromRGB(0, 212, 255)
ringText.TextStrokeColor3 = roblox.Color3.fromRGB(5, 20, 40)
ringText.TextStrokeTransparency = 0.25
ringText.ZIndex = 3
ringText.Parent = ringRoot

local stealHint = roblox.Instance.new("TextLabel")
stealHint.Name = "StealHint"
stealHint.AnchorPoint = roblox.Vector2.new(0.5, 1)
stealHint.Position = roblox.UDim2.new(0.5, 0, 1, -280)
stealHint.Size = roblox.UDim2.fromOffset(540, 30)
stealHint.BackgroundTransparency = 1
stealHint.Text = ""
stealHint.FontFace = roblox.Font.fromEnum(roblox.Enum.Font.GothamBold)
stealHint.TextSize = 22
stealHint.TextColor3 = roblox.Color3.fromRGB(0, 212, 255)
stealHint.TextStrokeColor3 = roblox.Color3.fromRGB(5, 20, 40)
stealHint.TextStrokeTransparency = 0.15
stealHint.ZIndex = 5
stealHint.Visible = false
stealHint.Parent = gui

local placeHint = roblox.Instance.new("TextLabel")
placeHint.Name = "PlaceHint"
placeHint.AnchorPoint = roblox.Vector2.new(0.5, 0)
placeHint.Position = roblox.UDim2.new(0.5, 0, 0, 136)
placeHint.Size = roblox.UDim2.fromOffset(580, 36)
placeHint.BackgroundColor3 = roblox.Color3.fromRGB(5, 20, 40)
placeHint.BackgroundTransparency = 0.2
placeHint.BorderSizePixel = 0
placeHint.Text = ""
placeHint.FontFace = roblox.Font.fromEnum(roblox.Enum.Font.GothamBold)
placeHint.TextSize = 22
placeHint.TextColor3 = roblox.Color3.fromRGB(0, 212, 255)
placeHint.Visible = false
placeHint.Parent = gui
corner(placeHint, 6)
stroke(placeHint, roblox.Color3.fromRGB(0, 212, 255), 1.4, 0.2)

print("applied StarterGui.HatchGui (StealButton, RingRoot, StealHint, PlaceHint)")
-- ===== 5. Patch GameLogic (unit income + saved units) =====
local gameLogic = mustFind(ReplicatedStorage, "GameLogic")
local glSrc = gameLogic.Source
if string.find(glSrc, "GameLogic.unitIncomeFor", 1, true) then
	error("GameLogic is already patched. Start from the clean place: git checkout -- Place1.rbxl")
end

glSrc = replaceOnce(glSrc, [=[
-- Rebirth multiplier: 1 + 25% per rebirth. Applies to all card income.
]=], [=[
-- ===== Hatched units (steal-and-hatch loop) =====
-- One unit earns its card's income * rank multiplier; the rebirth multiplier is applied in incomePerSecond.
GameLogic.MaxUnits = 200

function GameLogic.unitIncomeFor(unit)
	if type(unit) ~= "table" then
		return 0
	end
	local card = cardById[unit.cardId]
	if not card then
		return 0
	end
	local rank = math.clamp(math.floor(tonumber(unit.rank) or 1), 1, GameConfig.MaxCardRank)
	return card.income * GameLogic.rankMultiplier(rank)
end

function GameLogic.unitBaseIncome(data)
	local list = data and data.units
	if type(list) ~= "table" then
		return 0
	end
	local total = 0
	for _, unit in ipairs(list) do
		total = total + GameLogic.unitIncomeFor(unit)
	end
	return total
end

function GameLogic.unitIncomePerSecond(data)
	return GameLogic.unitBaseIncome(data) * GameLogic.rebirthMultiplier(data)
end

function GameLogic.unitCount(data)
	local list = data and data.units
	if type(list) ~= "table" then
		return 0
	end
	return #list
end

-- Rank of a unit after hatching: 1 for the first copy, +1 per extra copy, capped at MaxCardRank.
function GameLogic.unitRankAfterHatch(existingRank)
	local r = math.floor(tonumber(existingRank) or 0)
	if r < 1 then
		return 1
	end
	return math.min(GameConfig.MaxCardRank, r + 1)
end

-- Rebirth multiplier: 1 + 25% per rebirth. Applies to all card income.
]=], "GameLogic rebirth comment")

glSrc = replaceOnce(glSrc, [=[
	total = total * (1 + GameConfig.Upgrades.Shelf.IncomeBonusPerLevel * shelf)
	total = total * GameLogic.rebirthMultiplier(data)
	return total + GameLogic.helperIncome(data)
]=], [=[
	total = total * (1 + GameConfig.Upgrades.Shelf.IncomeBonusPerLevel * shelf)
	total = total + GameLogic.unitBaseIncome(data)
	total = total * GameLogic.rebirthMultiplier(data)
	return total + GameLogic.helperIncome(data)
]=], "GameLogic incomePerSecond")

glSrc = replaceOnce(glSrc, [=[
		carried = {},
		plot = 0,
	}
]=], [=[
		carried = {},
		plot = 0,
		units = {},
	}
]=], "GameLogic sanitizeData defaults")

glSrc = replaceOnce(glSrc, [=[
	local cleanHelpers = { tier = 0 }
]=], [=[
	local cleanUnits = {}
	for _, unit in ipairs(data.units) do
		if type(unit) == "table" then
			local card = cardById[unit.cardId]
			if card then
				local rank = type(unit.rank) == "number" and math.floor(unit.rank) or 1
				local dx = type(unit.dx) == "number" and unit.dx or 0
				local dz = type(unit.dz) == "number" and unit.dz or 0
				if dx ~= dx then
					dx = 0
				end
				if dz ~= dz then
					dz = 0
				end
				table.insert(cleanUnits, {
					cardId = card.id,
					rarity = card.rarity,
					rank = math.clamp(rank, 1, GameConfig.MaxCardRank),
					dx = math.clamp(dx, -16, 16),
					dz = math.clamp(dz, -16, 16),
				})
				if #cleanUnits >= GameLogic.MaxUnits then
					break
				end
			end
		end
	end
	data.units = cleanUnits
	local cleanHelpers = { tier = 0 }
]=], "GameLogic sanitizeData helpers")

gameLogic.Source = glSrc
print("patched ReplicatedStorage.GameLogic (unit income + saved units)")

-- ===== 6. Patch GameServer (wiring for HatchServer, cards carried, guardian card chase) =====
local gameServer = mustFind(ServerScriptService, "GameServer")
local gsSrc = gameServer.Source
if string.find(gsSrc, "HatchServer", 1, true) then
	error("GameServer is already patched. Start from the clean place: git checkout -- Place1.rbxl")
end

local function patch(src, old, new, label)
	return replaceOnce(src, old, new, "GameServer " .. label)
end

gsSrc = patch(
	gsSrc,
	[=[
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
]=],
	[=[
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local HatchServer = require(script.Parent:WaitForChild("HatchServer"))
]=],
	"require HatchServer"
)

gsSrc = patch(
	gsSrc,
	[=[
		carried = {},
		plot = 0,
	}
]=],
	[=[
		carried = {},
		plot = 0,
		units = {},
	}
]=],
	"defaultData units"
)

gsSrc = patch(
	gsSrc,
	[=[
local guardians = {}
local guardianOnTake
local guardianReleaseFor
]=],
	[=[
local guardians = {}
local guardianOnTake
local guardianReleaseFor
local guardianReleaseCardFor
local hatchServer = nil
]=],
	"forward declarations"
)

gsSrc = patch(
	gsSrc,
	[=[
		plotShared = plotIsShared(player),
		openLuck = GameConfig.OpenLuckMultiplier,
]=],
	[=[
		plotShared = plotIsShared(player),
		units = data.units or {},
		unitIncome = GameLogic.unitIncomePerSecond(data),
		carryingCard = player:GetAttribute("CarryingCardId"),
		carryingCardRarity = player:GetAttribute("CarryingCardRarity"),
		openLuck = GameConfig.OpenLuckMultiplier,
]=],
	"buildState"
)

gsSrc = patch(
	gsSrc,
	[=[
	if player:GetAttribute("CarryingPackId") then
		speed = speed * (1 - GameLogic.carrySlowPercent(data) / 100)
	end
]=],
	[=[
	if player:GetAttribute("CarryingPackId") or player:GetAttribute("CarryingCardId") then
		speed = speed * (1 - GameLogic.carrySlowPercent(data) / 100)
	end
]=],
	"updateWalkSpeed carry slow"
)

gsSrc = patch(
	gsSrc,
	[=[
	g.player = nil
	g.packIdCarried = nil
	g.overdrive = false
	setGuardianCFrame(g, g.home, g.home + Vector3.new(-1, 0, 0))
]=],
	[=[
	g.player = nil
	g.packIdCarried = nil
	g.cardCarried = false
	g.overdrive = false
	setGuardianCFrame(g, g.home, g.home + Vector3.new(-1, 0, 0))
]=],
	"guardianSleep"
)

gsSrc = patch(
	gsSrc,
	[=[
	g.player = nil
	g.packIdCarried = nil
	g.overdrive = false
	g.state = "returning"
]=],
	[=[
	g.player = nil
	g.packIdCarried = nil
	g.cardCarried = false
	g.overdrive = false
	g.state = "returning"
]=],
	"guardianReturn"
)

gsSrc = patch(
	gsSrc,
	[=[
function guardianReleaseFor(player, packId)
	for _, g in pairs(guardians) do
		if g.player == player and (g.packIdCarried == packId or g.packIdCarried == nil) then
			guardianReturn(g)
		end
	end
end
]=],
	[=[
function guardianOnCardTake(zone, player)
	local g = guardians[zone]
	if not g then
		return
	end
	g.player = player
	g.packIdCarried = nil
	g.cardCarried = true
	g.wakeAt = os.clock() + GameConfig.GuardianWakeSeconds
	g.overdrive = false
	g.state = "waking"
	playGuardianSound("Wake", g.pos)
end

function guardianReleaseFor(player, packId)
	for _, g in pairs(guardians) do
		if g.player == player and not g.cardCarried and (g.packIdCarried == packId or g.packIdCarried == nil) then
			guardianReturn(g)
		end
	end
end

function guardianReleaseCardFor(player)
	for _, g in pairs(guardians) do
		if g.player == player and g.cardCarried then
			guardianReturn(g)
		end
	end
end
]=],
	"guardian card functions"
)

gsSrc = patch(
	gsSrc,
	[=[
				player = nil,
				packIdCarried = nil,
				wakeAt = 0,
]=],
	[=[
				player = nil,
				packIdCarried = nil,
				cardCarried = false,
				wakeAt = 0,
]=],
	"guardian record"
)

gsSrc = patch(
	gsSrc,
	[=[
local function guardianCatch(g, player)
	local packId = player:GetAttribute("CarryingPackId")
	if packId == g.packIdCarried then
		player:SetAttribute("CarryingPackId", nil)
	end
	local ped = g.ped
	ped:SetAttribute("TakenBy", nil)
	setPedestalTaken(ped, false)
	updateWalkSpeed(player)
	playGuardianSound("Caught", g.pos)
	notify(player, "Caught! Pack returned")
	guardianReturn(g)
	pushState(player)
	task.spawn(function()
		pcall(function()
			player:LoadCharacter()
		end)
	end)
end
]=],
	[=[
local function stillCarrying(g, p)
	if g.cardCarried then
		return p:GetAttribute("CarryingCardId") ~= nil
	end
	return p:GetAttribute("CarryingPackId") == g.packIdCarried
end

local function guardianCatch(g, player)
	if g.cardCarried then
		player:SetAttribute("CarryingCardId", nil)
		player:SetAttribute("CarryingCardRarity", nil)
		notify(player, "Caught! Card lost")
	else
		local packId = player:GetAttribute("CarryingPackId")
		if packId == g.packIdCarried then
			player:SetAttribute("CarryingPackId", nil)
		end
		local ped = g.ped
		ped:SetAttribute("TakenBy", nil)
		setPedestalTaken(ped, false)
		playGuardianSound("Caught", g.pos)
		notify(player, "Caught! Pack returned")
	end
	updateWalkSpeed(player)
	guardianReturn(g)
	pushState(player)
	task.spawn(function()
		pcall(function()
			player:LoadCharacter()
		end)
	end)
end
]=],
	"guardianCatch"
)

gsSrc = patch(
	gsSrc,
	[=[
				if hrp and p:GetAttribute("CarryingPackId") == g.packIdCarried and inZone(zone, hrp.Position) then
]=],
	[=[
				if hrp and stillCarrying(g, p) and inZone(zone, hrp.Position) then
]=],
	"guardian wake check"
)

gsSrc = patch(
	gsSrc,
	[=[
			if not hrp or p:GetAttribute("CarryingPackId") ~= g.packIdCarried then
]=],
	[=[
			if not hrp or not stillCarrying(g, p) then
]=],
	"guardian chase check"
)

gsSrc = patch(
	gsSrc,
	[=[
	local plot = GameLogic.assignPlot(data.plot or 0, taken, count)
	data.plot = plot
	updatePlotBoards()
	refreshHelper(player)
	pushState(player)
]=],
	[=[
	local plot = GameLogic.assignPlot(data.plot or 0, taken, count)
	data.plot = plot
	updatePlotBoards()
	refreshHelper(player)
	player:SetAttribute("PlotIndex", plot)
	if hatchServer then
		hatchServer.onPlotAssigned(player)
	end
	pushState(player)
]=],
	"assignPlayerPlot"
)

gsSrc = patch(
	gsSrc,
	[=[
	if data.plot ~= plotIndex then
		return false, "This is not your plot."
	end
]=],
	[=[
	if data.plot ~= plotIndex then
		return false, "This is not your plot."
	end
	if player:GetAttribute("CarryingCardId") then
		return false, "Place your card on the ground first."
	end
]=],
	"openPackAtPlot card guard"
)

gsSrc = patch(
	gsSrc,
	[=[
			cd.MouseClick:Connect(function(player)
				local ok, msg = openPackAtPlot(player, i)
]=],
	[=[
			cd.MouseClick:Connect(function(player)
				if player:GetAttribute("CarryingCardId") then
					return
				end
				local ok, msg = openPackAtPlot(player, i)
]=],
	"setupPlotClicks card guard"
)

gsSrc = patch(
	gsSrc,
	[=[
-- ===== Players =====
rebirthHandler = doRebirth
buyHelperHandler = buyHelper
]=],
	[=[
-- ===== Steal and hatch loop (HatchServer) =====
hatchServer = HatchServer.init({
	playerData = playerData,
	mapAdditions = mapAdditions,
	notify = notify,
	pushState = pushState,
	saveData = saveData,
	updateWalkSpeed = updateWalkSpeed,
	getPlotModel = getPlotModel,
	guardianOnCardTake = guardianOnCardTake,
	guardianReleaseCardFor = guardianReleaseCardFor,
})

-- ===== Players =====
rebirthHandler = doRebirth
buyHelperHandler = buyHelper
]=],
	"HatchServer init"
)

gsSrc = patch(
	gsSrc,
	[=[
local function onCharacterAdded(player, character)
	local hum = character:WaitForChild("Humanoid", 10)
	if hum then
		updateWalkSpeed(player)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			releaseCarriedPack(player)
		end)
	end
end
]=],
	[=[
local function onCharacterAdded(player, character)
	local hum = character:WaitForChild("Humanoid", 10)
	if hum then
		updateWalkSpeed(player)
	end
	if hatchServer then
		hatchServer.onCharacterAdded(player)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			releaseCarriedPack(player)
			if hatchServer then
				hatchServer.dropCard(player, false)
			end
		end)
	end
end
]=],
	"onCharacterAdded"
)

gsSrc = patch(
	gsSrc,
	[=[
	player:GetAttributeChangedSignal("CarryingPackId"):Connect(function()
		updateWalkSpeed(player)
	end)
	player.CharacterAdded:Connect(function(character)
]=],
	[=[
	player:GetAttributeChangedSignal("CarryingPackId"):Connect(function()
		updateWalkSpeed(player)
	end)
	player:GetAttributeChangedSignal("CarryingCardId"):Connect(function()
		updateWalkSpeed(player)
	end)
	if hatchServer then
		hatchServer.onPlayerAdded(player)
	end
	player.CharacterAdded:Connect(function(character)
]=],
	"onPlayerAdded"
)

gsSrc = patch(
	gsSrc,
	[=[
Players.PlayerRemoving:Connect(function(player)
	releaseCarriedPack(player)
	saveData(player)
]=],
	[=[
Players.PlayerRemoving:Connect(function(player)
	releaseCarriedPack(player)
	if hatchServer then
		hatchServer.onPlayerRemoving(player)
	end
	saveData(player)
]=],
	"PlayerRemoving"
)

gameServer.Source = gsSrc
print("patched ServerScriptService.GameServer (HatchServer wiring, card carry slow, guardian card chase)")

-- ===== 7. Patch HudClient (UNITS panel and INV panel list hatched units) =====
local hudGui = mustFind(StarterGui, "Hud")
local hudClient = mustFind(hudGui, "HudClient")
local hcSrc = hudClient.Source
if not string.find(hcSrc, "Hatched units:", 1, true) then
	hcSrc = replaceOnce(hcSrc, [=[
	elseif kind == "units" then
		local ids = sortedOwned()
		if #ids == 0 then
]=], [=[
	elseif kind == "units" then
		local ids = sortedOwned()
		local unitList = (state and state.units) or {}
		local unitHead = addRow(46, Color3.fromRGB(10, 34, 66))
		plainText(unitHead, "UnitsHead", "Hatched units: " .. #unitList .. "     Unit income: +$" .. formatRate((state and state.unitIncome) or 0) .. "/s     Steal a buried card, then place it in your plot to hatch a unit.", UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), Enum.Font.GothamBold, 16, Color3.fromRGB(160, 232, 255))
		for i, unit in ipairs(unitList) do
			local ucard = cardById[unit.cardId]
			if ucard then
				local urow = addRow(40)
				colorBar(urow, 40, RARITY_COLORS[ucard.rarity] or WHITE)
				plainText(urow, "UnitName", ucard.name, UDim2.fromOffset(20, 0), UDim2.new(0.58, 0, 1, 0), Enum.Font.GothamBold, 17, Color3.fromRGB(240, 240, 250))
				plainText(urow, "UnitInfo", "Unit " .. i .. " | Rank " .. (unit.rank or 1) .. "/" .. GameConfig.MaxCardRank .. " | " .. ucard.rarity .. " | +" .. formatRate(GameLogic.unitIncomeFor(unit)) .. "/s", UDim2.fromScale(0.58, 0), UDim2.new(0.42, -10, 1, 0), Enum.Font.GothamMedium, 15, Color3.fromRGB(200, 200, 220), Enum.TextXAlignment.Right)
			end
		end
		if #ids == 0 then
]=], "HudClient units header")
	hcSrc = replaceOnce(hcSrc, [=[
		local rows = {
			"Carrying: " .. carryingName,
			"Packs carried: " .. #carried,
		}
]=], [=[
		local cardInHand = state and state.carryingCard
		local handName = "none"
		if cardInHand then
			local handCard = cardById[cardInHand]
			handName = handCard and handCard.name or cardInHand
		end
		local rows = {
			"Carrying: " .. carryingName,
			"Card in hand: " .. handName,
			"Units hatched: " .. #((state and state.units) or {}),
			"Packs carried: " .. #carried,
		}
]=], "HudClient inv rows")
	hcSrc = replaceOnce(hcSrc, [=[
		plainText(note, "InvNote", "Bring a pack into the Safe Zone to secure it. Then stand on your own plot and click the ground to open the pack.", UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(150, 225, 255))
]=], [=[
		plainText(note, "InvNote", "Bring a pack or a stolen card into the Safe Zone to secure it. On your own plot, click the ground to open a pack or place a card.", UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(150, 225, 255))
]=], "HudClient inv note")
	hudClient.Source = hcSrc
	print("patched StarterGui.Hud.HudClient (UNITS and INV panels show hatched units)")
else
	print("HudClient already patched for units")
end

-- ===== 8. Save =====
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
