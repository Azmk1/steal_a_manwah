-- apply_treadmill_units.luau: per-plot treadmill + real 3D UNITS panel into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run treadmill/apply_treadmill_units.luau
-- Run it after apply_movement.luau, apply_movement_vfx.luau and apply_hatch.luau.
--
-- Does:
--   1. Removes the shared treadmill area (Workspace.MapAdditions.Yard.Pens with BasePlot1..8).
--   2. Builds one Treadmill model in front of every plot (PlotYard.Plot1..5.Treadmill):
--      deck, belt, slats, rails, neon side strips, console, speed lines, plate anchor, upgrade prompt.
--   3. Creates StarterGui.TreadmillGui (TRAIN touch button) and Remotes.TrainTreadmill, UpgradeTreadmill,
--      SetUnitHidden, SellUnit.
--   4. Writes ServerScriptService.TreadmillServer, StarterPlayerScripts.TreadmillClient and replaces
--      ServerScriptService.HatchServer (unit uids, hidden flag, sell, 3D preview template).
--   5. Patches GameConfig, GameLogic, GameServer and HudClient once.
--   6. Saves Place1.rbxl. Run extract_scripts.luau afterwards.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "treadmill"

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

local function replaceOnce(src, old, new, label)
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("patch: could not find " .. label)
	end
	return string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Workspace = mustFind(game, "Workspace")
local MapAdditions = mustFind(Workspace, "MapAdditions")
local PlotYard = mustFind(MapAdditions, "PlotYard")
local Yard = mustFind(MapAdditions, "Yard")
local FloorFolder = mustFind(Yard, "Floor")
local FloorPart = mustFind(FloorFolder, "YardFloor")
local FLOOR_Y = FloorPart.CFrame.Position.Y + FloorPart.Size.Y / 2

-- ===== 1. Remove the shared treadmill area =====
local pens = findChild(Yard, "Pens")
if pens then
	pens:Destroy()
	print("removed shared treadmill area Workspace.MapAdditions.Yard.Pens")
else
	print("shared treadmill area already removed")
end

-- ===== 2. One treadmill in front of every plot =====
local function newPart(model, name, size, cf, color, material, opts)
	opts = opts or {}
	local p = roblox.Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = opts.collide ~= false
	p.CanQuery = opts.query ~= false
	p.CanTouch = opts.touch ~= false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or roblox.Enum.Material.SmoothPlastic
	p.TopSurface = roblox.Enum.SurfaceType.Smooth
	p.BottomSurface = roblox.Enum.SurfaceType.Smooth
	p.Transparency = opts.transparency or 0
	p.Parent = model
	return p
end

local MAX_PLOTS = 5
for i = 1, MAX_PLOTS do
	local plot = mustFind(PlotYard, "Plot" .. i)
	local old = findChild(plot, "Treadmill")
	if old then
		old:Destroy()
	end
	local pad = mustFind(plot, "Pad")
	local padCF = pad.CFrame
	local cx = padCF.Position.X
	local cz = padCF.Position.Z - 29 -- 9 studs in front of the front fence (z = 686), right at the plot entrance
	local tz = cz
	local top = FLOOR_Y

	local model = roblox.Instance.new("Model")
	model.Name = "Treadmill"

	-- Deck and belt (the belt top is the standing surface).
	newPart(model, "TreadmillDeck", roblox.Vector3.new(5.2, 0.6, 9.0), roblox.CFrame.new(cx, top + 0.3, tz), roblox.Color3.fromRGB(60, 66, 84))
	newPart(model, "TreadmillBelt", roblox.Vector3.new(4.0, 0.12, 7.8), roblox.CFrame.new(cx, top + 0.66, tz), roblox.Color3.fromRGB(22, 26, 38), roblox.Enum.Material.SmoothPlastic)
	-- Moving belt slats (the client scrolls them; faster with every treadmill level).
	for s = 1, 8 do
		local off = -3.325 + (s - 1) * 0.95
		newPart(model, "Slat" .. s, roblox.Vector3.new(3.7, 0.06, 0.52), roblox.CFrame.new(cx, top + 0.75, tz + off), roblox.Color3.fromRGB(48, 58, 82), roblox.Enum.Material.SmoothPlastic, { collide = false, query = false, touch = false })
	end
	-- Side rails and glowing side strips.
	for _, side in ipairs({ { "L", -1 }, { "R", 1 } }) do
		local sx = cx + side[2] * 2.45
		newPart(model, "Rail" .. side[1], roblox.Vector3.new(0.55, 1.0, 9.0), roblox.CFrame.new(sx, top + 0.5, tz), roblox.Color3.fromRGB(95, 105, 130))
		newPart(model, "SideStrip" .. side[1], roblox.Vector3.new(0.16, 0.16, 8.2), roblox.CFrame.new(sx, top + 1.06, tz), roblox.Color3.fromRGB(30, 144, 255), roblox.Enum.Material.Neon, { collide = false, query = false, touch = false, transparency = 0.85 })
	end
	-- Console block at the plot side of the deck.
	newPart(model, "Console", roblox.Vector3.new(3.2, 1.9, 0.5), roblox.CFrame.new(cx, top + 1.55, tz + 4.35), roblox.Color3.fromRGB(32, 38, 56))
	newPart(model, "ConsoleScreen", roblox.Vector3.new(2.2, 0.8, 0.08), roblox.CFrame.new(cx, top + 1.75, tz + 4.07), roblox.Color3.fromRGB(0, 212, 255), roblox.Enum.Material.Neon, { collide = false, query = false, touch = false })
	-- Speed lines beside the rails (hidden until level 2+, animated by the client).
	for l = 1, 6 do
		local side = (l % 2 == 0) and 1 or -1
		local tier = math.floor((l - 1) / 2)
		local lx = cx + side * 3.2
		local ly = top + 1.25 + tier * 0.6
		newPart(model, "SpeedLine" .. l, roblox.Vector3.new(0.08, 0.08, 2.2), roblox.CFrame.new(lx, ly, tz), roblox.Color3.fromRGB(0, 212, 255), roblox.Enum.Material.Neon, { collide = false, query = false, touch = false, transparency = 1 })
	end
	-- Number plate anchor above the treadmill (BillboardGui is built by TreadmillClient).
	newPart(model, "PlateAnchor", roblox.Vector3.new(1, 1, 1), roblox.CFrame.new(cx, top + 5.2, tz - 0.2), roblox.Color3.fromRGB(255, 255, 255), roblox.Enum.Material.SmoothPlastic, { collide = false, query = false, touch = false, transparency = 1 })

	model:SetAttribute("Level", 0)
	model:SetAttribute("HasOwner", false)
	model:SetAttribute("Training", false)
	model:SetAttribute("TrainProgress", 0)
	model:SetAttribute("NextCost", 0)
	model:SetAttribute("NextGain", 25)
	model.Parent = plot

	local deck = mustFind(model, "TreadmillDeck")
	local prompt = roblox.Instance.new("ProximityPrompt")
	prompt.Name = "TreadmillUpgradePrompt"
	prompt.ActionText = "Upgrade Treadmill"
	prompt.ObjectText = "Treadmill"
	prompt.KeyboardKeyCode = roblox.Enum.KeyCode.F
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = deck
	model.Parent = plot
	print(string.format("built PlotYard.Plot%d.Treadmill at (%.1f, %.1f, %.1f)", i, cx, top, tz))
end

-- ===== 3. Remotes =====
local remotes = mustFind(ReplicatedStorage, "Remotes")
local function ensureRemoteClass(name, className)
	local remote = remotes:FindFirstChild(name)
	if remote and not remote:IsA(className) then
		remote:Destroy()
		remote = nil
	end
	if not remote then
		remote = roblox.Instance.new(className)
		remote.Name = name
		remote.Parent = remotes
	end
	return remote
end
ensureRemoteClass("TrainTreadmill", "RemoteEvent")
ensureRemoteClass("UpgradeTreadmill", "RemoteFunction")
ensureRemoteClass("SetUnitHidden", "RemoteFunction")
ensureRemoteClass("SellUnit", "RemoteFunction")
print("applied Remotes.TrainTreadmill, UpgradeTreadmill, SetUnitHidden, SellUnit")

-- ===== 4. TreadmillGui (TRAIN touch button) =====
local oldTreadGui = StarterGui:FindFirstChild("TreadmillGui")
if oldTreadGui then
	oldTreadGui:Destroy()
end
local treadGui = roblox.Instance.new("ScreenGui")
treadGui.Name = "TreadmillGui"
treadGui.ResetOnSpawn = false
treadGui.IgnoreGuiInset = true
treadGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
treadGui.Enabled = true
treadGui.Parent = StarterGui

local trainButton = roblox.Instance.new("TextButton")
trainButton.Name = "TrainButton"
trainButton.AnchorPoint = roblox.Vector2.new(1, 1)
trainButton.Position = roblox.UDim2.new(1, -215, 1, -270)
trainButton.Size = roblox.UDim2.fromOffset(96, 96)
trainButton.BackgroundColor3 = roblox.Color3.fromRGB(10, 40, 84)
trainButton.BackgroundTransparency = 0.08
trainButton.BorderSizePixel = 0
trainButton.Text = "TRAIN"
trainButton.TextColor3 = roblox.Color3.fromRGB(255, 255, 255)
trainButton.FontFace = roblox.Font.fromEnum(roblox.Enum.Font.GothamBlack)
trainButton.TextSize = 20
trainButton.AutoButtonColor = true
trainButton.Active = true
trainButton.Visible = false
trainButton.Parent = treadGui
local trainCorner = roblox.Instance.new("UICorner")
trainCorner.CornerRadius = roblox.UDim.new(0, 18)
trainCorner.Parent = trainButton
local trainStroke = roblox.Instance.new("UIStroke")
trainStroke.Color = roblox.Color3.fromRGB(0, 212, 255)
trainStroke.Thickness = 2.5
trainStroke.Transparency = 0.05
trainStroke.Parent = trainButton
print("applied StarterGui.TreadmillGui (TrainButton)")

-- ===== 5. Scripts =====
replaceScript(ServerScriptService, "TreadmillServer", "ModuleScript", fs.readFile(srcDir .. "/TreadmillServer.luau"))
print("applied ServerScriptService.TreadmillServer")
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile(srcDir .. "/HatchServer.luau"))
print("applied ServerScriptService.HatchServer (unit hide/show/sell + 3D preview template)")
replaceScript(StarterPlayerScripts, "TreadmillClient", "LocalScript", fs.readFile(srcDir .. "/TreadmillClient.luau"))
print("applied StarterPlayer.StarterPlayerScripts.TreadmillClient")

-- ===== 6. Patch GameConfig =====
local gameConfig = mustFind(ReplicatedStorage, "GameConfig")
local gcSrc = gameConfig.Source
if string.find(gcSrc, "GameConfig.Treadmill =", 1, true) then
	error("GameConfig is already patched. Start from the clean place: git checkout -- Place1.rbxl")
end

gcSrc = replaceOnce(gcSrc, [==[
-- Treadmill and Speed (M4)
GameConfig.TreadmillSpeedBase = 1
GameConfig.TreadmillSpeedPerLevel = 0.5
]==], [==[
-- Treadmill and Speed (M4): every plot has one treadmill. Levels cost coins and each level adds Speed.
GameConfig.Treadmill = {
	MaxLevel = 25,
	-- Cost to go from level L to L + 1: CostBase + CostQuad * (L + 1)^2  ->  150, 300, 550, 900, 1350, 1900, ...
	CostBase = 100,
	CostQuad = 50,
	-- Speed added when the treadmill reaches level L (1..MaxLevel): GainQuad * L^2 + GainLinear * L + GainBase -> 25, 45, 75, 115, 165, 225, ...
	GainQuad = 5,
	GainLinear = 5,
	GainBase = 15,
	-- Holding on the treadmill fills the train bar in TrainSeconds and pays one train gain.
	TrainSeconds = 3,
	-- Speed per second while training = TrainRateBase + TrainRatePerUpgrade * Treadmill upgrade level + TrainRatePerLevel * treadmill level
	TrainRateBase = 2,
	TrainRatePerUpgrade = 1,
	TrainRatePerLevel = 1,
	Key = "E",
	DeckHalfWidth = 2.9,
	DeckHalfLength = 4.9,
	DeckHeightDown = 1.2,
	DeckHeightUp = 6,
}
]==], "GameConfig treadmill block")

gcSrc = replaceOnce(gcSrc, [==[
	Treadmill = { Name = "Treadmill", BaseCost = 100, CostGrowth = 2, Info = "More Speed per second on the treadmill" },
]==], [==[
	Treadmill = { Name = "Treadmill", BaseCost = 100, CostGrowth = 2, Info = "More Speed per second while training on your treadmill" },
]==], "GameConfig Treadmill upgrade info")

gcSrc = replaceOnce(gcSrc, [==[
GameConfig.Upgrades.Shelf.IncomeBonusPerLevel = 0.10
]==], [==[
GameConfig.Upgrades.Shelf.IncomeBonusPerLevel = 0.10

-- UNITS panel: a duplicate sells for UnitSellPercent of its hatch value (card income * UnitHatchValuePerIncome).
GameConfig.UnitHatchValuePerIncome = 40
GameConfig.UnitSellPercent = 0.25
]==], "GameConfig unit sell config")

gameConfig.Source = gcSrc
print("patched ReplicatedStorage.GameConfig (plot treadmill config + unit sell config)")

-- ===== 7. Patch GameLogic =====
local gameLogic = mustFind(ReplicatedStorage, "GameLogic")
local glSrc = gameLogic.Source
if string.find(glSrc, "GameLogic.treadmillCost", 1, true) then
	error("GameLogic is already patched. Start from the clean place: git checkout -- Place1.rbxl")
end

glSrc = replaceOnce(glSrc, [==[
function GameLogic.speedPerSecond(data)
	local level = GameLogic.upgradeLevel(data, "Treadmill")
	return GameConfig.TreadmillSpeedBase + GameConfig.TreadmillSpeedPerLevel * level
end
]==], [==[
-- ===== Per-plot treadmill =====
-- Coins to go from the current treadmill level to the next level. nil at max level.
function GameLogic.treadmillCost(level)
	local lvl = tonumber(level) or 0
	if lvl ~= lvl then
		lvl = 0
	end
	lvl = math.max(0, math.floor(lvl))
	if lvl >= GameConfig.Treadmill.MaxLevel then
		return nil
	end
	local cfg = GameConfig.Treadmill
	return cfg.CostBase + cfg.CostQuad * (lvl + 1) * (lvl + 1)
end

-- Speed added when the treadmill reaches level (1..MaxLevel). The curve keeps rising.
function GameLogic.treadmillSpeedGain(level)
	local lvl = tonumber(level) or 0
	if lvl ~= lvl then
		lvl = 0
	end
	lvl = math.floor(lvl)
	if lvl < 1 then
		return 0
	end
	lvl = math.min(lvl, GameConfig.Treadmill.MaxLevel)
	local cfg = GameConfig.Treadmill
	return cfg.GainQuad * lvl * lvl + cfg.GainLinear * lvl + cfg.GainBase
end

-- Total Speed the treadmill levels have added by this level.
function GameLogic.treadmillSpeedAtLevel(level)
	local lvl = tonumber(level) or 0
	if lvl ~= lvl then
		lvl = 0
	end
	lvl = math.clamp(math.floor(lvl), 0, GameConfig.Treadmill.MaxLevel)
	local total = 0
	for i = 1, lvl do
		total = total + GameLogic.treadmillSpeedGain(i)
	end
	return total
end

function GameLogic.treadmillLevel(data)
	local lvl = data and data.treadmillLevel
	if type(lvl) ~= "number" or lvl ~= lvl or lvl < 0 then
		return 0
	end
	return math.clamp(math.floor(lvl), 0, GameConfig.Treadmill.MaxLevel)
end

-- Speed per second while holding on your plot treadmill (Treadmill upgrade + treadmill level).
function GameLogic.speedPerSecond(data)
	local cfg = GameConfig.Treadmill
	local upgrade = GameLogic.upgradeLevel(data, "Treadmill")
	return cfg.TrainRateBase + cfg.TrainRatePerUpgrade * upgrade + cfg.TrainRatePerLevel * GameLogic.treadmillLevel(data)
end

-- Speed paid when one train bar fills (TrainSeconds of holding).
function GameLogic.treadmillTrainGain(data)
	return GameLogic.speedPerSecond(data) * GameConfig.Treadmill.TrainSeconds
end

-- True when a root at (dx, dz, y) relative to the deck stands on the deck.
function GameLogic.onTreadmillDeck(dx, dz, y, topY)
	local cfg = GameConfig.Treadmill
	if math.abs(dx) > cfg.DeckHalfWidth or math.abs(dz) > cfg.DeckHalfLength then
		return false
	end
	return y >= topY - cfg.DeckHeightDown and y <= topY + cfg.DeckHeightUp
end

function GameLogic.isTreadmillKey(keyName)
	return keyName == GameConfig.Treadmill.Key
end

-- Visual curve for the treadmill look: faster belt, brighter strips (blue -> cyan -> white) and more speed lines.
function GameLogic.treadmillLook(level)
	local lvl = tonumber(level) or 0
	if lvl ~= lvl then
		lvl = 0
	end
	lvl = math.clamp(math.floor(lvl), 0, GameConfig.Treadmill.MaxLevel)
	local glow = math.clamp(lvl / 10, 0, 1)
	return {
		level = lvl,
		beltSpeed = 2 + lvl * 1.15,
		glow = glow,
		stripTransparency = 0.85 - 0.8 * glow,
		stripColor = {
			r = math.floor(30 + 160 * glow * glow),
			g = math.floor(144 + 90 * glow),
			b = 255,
		},
		speedLines = math.clamp(lvl - 1, 0, 6),
	}
end
]==], "GameLogic speedPerSecond -> treadmill math")

glSrc = replaceOnce(glSrc, [==[
		carried = {},
		plot = 0,
		units = {},
	}
]==], [==[
		carried = {},
		plot = 0,
		units = {},
		treadmillLevel = 0,
		nextUnitUid = 1,
	}
]==], "GameLogic sanitizeData defaults")

glSrc = replaceOnce(glSrc, [==[
	data.packsOpened = (type(data.packsOpened) == "number" and data.packsOpened > 0) and math.floor(data.packsOpened) or 0
]==], [==[
	data.packsOpened = (type(data.packsOpened) == "number" and data.packsOpened > 0) and math.floor(data.packsOpened) or 0
	local treadmillLevel = data.treadmillLevel
	if type(treadmillLevel) ~= "number" or treadmillLevel ~= treadmillLevel or treadmillLevel < 0 then
		treadmillLevel = 0
	end
	data.treadmillLevel = math.clamp(math.floor(treadmillLevel), 0, GameConfig.Treadmill.MaxLevel)
]==], "GameLogic sanitizeData treadmillLevel")

glSrc = replaceOnce(glSrc, [==[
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
]==], [==[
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
				local uid = type(unit.uid) == "number" and math.floor(unit.uid) or nil
				if uid ~= nil and (uid ~= uid or uid < 1) then
					uid = nil
				end
				table.insert(cleanUnits, {
					uid = uid,
					cardId = card.id,
					rarity = card.rarity,
					rank = math.clamp(rank, 1, GameConfig.MaxCardRank),
					dx = math.clamp(dx, -16, 16),
					dz = math.clamp(dz, -16, 16),
					hidden = unit.hidden == true,
				})
				if #cleanUnits >= GameLogic.MaxUnits then
					break
				end
			end
		end
	end
	local usedUids = {}
	for _, unit in ipairs(cleanUnits) do
		if unit.uid ~= nil and usedUids[unit.uid] then
			unit.uid = nil
		elseif unit.uid ~= nil then
			usedUids[unit.uid] = true
		end
	end
	local nextUid = 1
	local maxUid = 0
	for _, unit in ipairs(cleanUnits) do
		if unit.uid ~= nil then
			maxUid = math.max(maxUid, unit.uid)
		end
	end
	for _, unit in ipairs(cleanUnits) do
		if unit.uid == nil then
			while usedUids[nextUid] do
				nextUid = nextUid + 1
			end
			unit.uid = nextUid
			usedUids[nextUid] = true
			maxUid = math.max(maxUid, nextUid)
		end
	end
	data.units = cleanUnits
	local savedNext = type(data.nextUnitUid) == "number" and data.nextUnitUid == data.nextUnitUid and math.floor(data.nextUnitUid) or 1
	data.nextUnitUid = math.max(maxUid + 1, savedNext, 1)
]==], "GameLogic sanitizeData units uid/hidden")

glSrc = replaceOnce(glSrc, [==[
-- Next rarity in the pack pool after this one, or nil when the pack has none.
function GameLogic.nextRarity(rarity)
	local order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
	for i, r in ipairs(order) do
		if r == rarity then
			return order[i + 1]
		end
	end
	return nil
end

return GameLogic
]==], [==[
-- Next rarity in the pack pool after this one, or nil when the pack has none.
function GameLogic.nextRarity(rarity)
	local order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
	for i, r in ipairs(order) do
		if r == rarity then
			return order[i + 1]
		end
	end
	return nil
end

-- ===== UNITS panel: sell value, duplicates, sorting and totals =====
-- Hatch value of a card in coins. A duplicate unit sells for UnitSellPercent of that value.
function GameLogic.cardValue(card)
	if type(card) ~= "table" or type(card.income) ~= "number" then
		return 0
	end
	return card.income * GameConfig.UnitHatchValuePerIncome
end

function GameLogic.unitHatchValue(unit)
	if type(unit) ~= "table" then
		return 0
	end
	return GameLogic.cardValue(cardById[unit.cardId])
end

-- Coins paid for selling a duplicate unit: 25% of its hatch value (Common 10, Rare 40, Epic 150, Legendary 600, Mythic 2500).
function GameLogic.unitSellValue(unit)
	return math.floor(GameLogic.unitHatchValue(unit) * GameConfig.UnitSellPercent + 0.5)
end

function GameLogic.unitCardCount(units, cardId)
	if type(units) ~= "table" then
		return 0
	end
	local n = 0
	for _, unit in ipairs(units) do
		if type(unit) == "table" and unit.cardId == cardId then
			n = n + 1
		end
	end
	return n
end

-- The last copy of a card can never be sold. units[index] is sellable only when another copy of the same card exists.
function GameLogic.canSellUnit(units, index)
	if type(units) ~= "table" then
		return false
	end
	local unit = units[index]
	if type(unit) ~= "table" then
		return false
	end
	return GameLogic.unitCardCount(units, unit.cardId) > 1
end

function GameLogic.findUnitIndex(units, uid)
	if type(units) ~= "table" or type(uid) ~= "number" then
		return nil
	end
	for i, unit in ipairs(units) do
		if type(unit) == "table" and unit.uid == uid then
			return i
		end
	end
	return nil
end

-- Income a single unit gives per second, after the rebirth multiplier. Shown on each UNITS card.
function GameLogic.unitIncomeShown(data, unit)
	return GameLogic.unitIncomeFor(unit) * GameLogic.rebirthMultiplier(data)
end

-- Unit list sorted by income per second (highest first), then by uid.
function GameLogic.sortedUnits(units)
	local list = {}
	if type(units) == "table" then
		for _, unit in ipairs(units) do
			if type(unit) == "table" then
				table.insert(list, unit)
			end
		end
	end
	table.sort(list, function(a, b)
		local ia = GameLogic.unitIncomeFor(a)
		local ib = GameLogic.unitIncomeFor(b)
		if ia ~= ib then
			return ia > ib
		end
		return (tonumber(a.uid) or 0) < (tonumber(b.uid) or 0)
	end)
	return list
end

-- Header numbers for the UNITS panel. Hidden units count in total and income; shown counts only visible models.
function GameLogic.unitSummary(data)
	local units = (data and data.units) or {}
	local total, shown = 0, 0
	for _, unit in ipairs(units) do
		if type(unit) == "table" then
			total = total + 1
			if not unit.hidden then
				shown = shown + 1
			end
		end
	end
	return {
		total = total,
		shown = shown,
		hidden = total - shown,
		incomePerSecond = GameLogic.unitIncomePerSecond(data),
	}
end

return GameLogic
]==], "GameLogic unit panel math")

gameLogic.Source = glSrc
print("patched ReplicatedStorage.GameLogic (treadmill math + unit sell/hide/total math)")

-- ===== 8. Patch GameServer =====
local gameServer = mustFind(ServerScriptService, "GameServer")
local gsSrc = gameServer.Source
if string.find(gsSrc, "TreadmillServer", 1, true) then
	error("GameServer is already patched. Start from the clean place: git checkout -- Place1.rbxl")
end

local function patchGs(old, new, label)
	return replaceOnce(gsSrc, old, new, "GameServer " .. label)
end

gsSrc = patchGs([==[
local HatchServer = require(script.Parent:WaitForChild("HatchServer"))
]==], [==[
local HatchServer = require(script.Parent:WaitForChild("HatchServer"))
local TreadmillServer = require(script.Parent:WaitForChild("TreadmillServer"))
]==], "require TreadmillServer")

gsSrc = patchGs([==[
		carried = {},
		plot = 0,
		units = {},
	}
end
]==], [==[
		carried = {},
		plot = 0,
		units = {},
		treadmillLevel = 0,
		nextUnitUid = 1,
	}
end
]==], "defaultData treadmillLevel")

gsSrc = patchGs([==[
local guardianReleaseCardFor
local hatchServer = nil
]==], [==[
local guardianReleaseCardFor
local hatchServer = nil
local treadmillServer = nil
]==], "treadmillServer declaration")

gsSrc = patchGs([==[
		plot = data.plot or 0,
		plotShared = plotIsShared(player),
		units = data.units or {},
]==], [==[
		plot = data.plot or 0,
		plotShared = plotIsShared(player),
		treadmillLevel = GameLogic.treadmillLevel(data),
		units = data.units or {},
]==], "buildState treadmillLevel")

gsSrc = patchGs([==[
-- ===== Treadmill and zone gates (M4) =====
local treadmillDecks = {}
local function collectTreadmills()
	treadmillDecks = {}
	local yard = mapAdditions:FindFirstChild("Yard")
	local pens = yard and yard:FindFirstChild("Pens")
	if not pens then
		return
	end
	for _, pen in ipairs(pens:GetChildren()) do
		local deck = pen:FindFirstChild("TreadmillDeck")
		if deck then
			table.insert(treadmillDecks, deck)
		end
	end
end

local function onTreadmill(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		return false
	end
	local pos = hrp.Position
	for _, deck in ipairs(treadmillDecks) do
		if deck.Parent then
			local d = deck.Position
			if math.abs(pos.X - d.X) <= 4.6 and math.abs(pos.Z - d.Z) <= 8.1 and pos.Y >= d.Y and pos.Y <= d.Y + 6 then
				return true
			end
		end
	end
	return false
end

-- Standing on a treadmill raises Speed: base 1 per second, more with the Treadmill upgrade.
task.spawn(function()
	local dt = 0.5
	while true do
		task.wait(dt)
		for player, data in pairs(playerData) do
			if player.Parent and onTreadmill(player) then
				data.speed = data.speed + GameLogic.speedPerSecond(data) * dt
				updateStats(player)
				pushState(player)
			end
		end
	end
end)

-- Zone gates block the player while Speed is below the zone requirement.
]==], [==[
-- ===== Zone gates (M4) =====
-- Speed is trained on each player's own plot treadmill (TreadmillServer).
-- Zone gates block the player while Speed is below the zone requirement.
]==], "remove shared treadmill loop")

gsSrc = patchGs([==[
	player:SetAttribute("PlotIndex", plot)
	if hatchServer then
		hatchServer.onPlotAssigned(player)
	end
	pushState(player)
]==], [==[
	player:SetAttribute("PlotIndex", plot)
	if hatchServer then
		hatchServer.onPlotAssigned(player)
	end
	if treadmillServer then
		treadmillServer.onPlotAssigned(player)
	end
	pushState(player)
]==], "assignPlayerPlot treadmill hook")

gsSrc = patchGs([==[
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
]==], [==[
hatchServer = HatchServer.init({
	playerData = playerData,
	mapAdditions = mapAdditions,
	notify = notify,
	pushState = pushState,
	saveData = saveData,
	updateStats = updateStats,
	updateWalkSpeed = updateWalkSpeed,
	getPlotModel = getPlotModel,
	guardianOnCardTake = guardianOnCardTake,
	guardianReleaseCardFor = guardianReleaseCardFor,
})

-- ===== Per-plot treadmill (TreadmillServer) =====
treadmillServer = TreadmillServer.init({
	playerData = playerData,
	mapAdditions = mapAdditions,
	notify = notify,
	pushState = pushState,
	saveData = saveData,
	updateStats = updateStats,
	updateWalkSpeed = updateWalkSpeed,
	getPlotModel = getPlotModel,
})
]==], "HatchServer ctx updateStats + TreadmillServer init")

gsSrc = patchGs([==[
	if hatchServer then
		hatchServer.onCharacterAdded(player)
	end
]==], [==[
	if hatchServer then
		hatchServer.onCharacterAdded(player)
	end
	if treadmillServer then
		treadmillServer.onCharacterAdded(player)
	end
]==], "onCharacterAdded treadmill hook")

gsSrc = patchGs([==[
	if hatchServer then
		hatchServer.onPlayerAdded(player)
	end
]==], [==[
	if hatchServer then
		hatchServer.onPlayerAdded(player)
	end
	if treadmillServer then
		treadmillServer.onPlayerAdded(player)
	end
]==], "onPlayerAdded treadmill hook")

gsSrc = patchGs([==[
	if hatchServer then
		hatchServer.onPlayerRemoving(player)
	end
	saveData(player)
]==], [==[
	if hatchServer then
		hatchServer.onPlayerRemoving(player)
	end
	if treadmillServer then
		treadmillServer.onPlayerRemoving(player)
	end
	saveData(player)
]==], "PlayerRemoving treadmill hook")

gsSrc = patchGs([==[
collectTreadmills()
setupPedestals()
]==], [==[
setupPedestals()
]==], "remove collectTreadmills call")

gameServer.Source = gsSrc
print("patched ServerScriptService.GameServer (TreadmillServer wiring, shared treadmill loop removed)")

-- ===== 9. Patch HudClient =====
local hudGui = mustFind(StarterGui, "Hud")
local hudClient = mustFind(hudGui, "HudClient")
local hcSrc = hudClient.Source
if string.find(hcSrc, "renderUnitsPanel", 1, true) then
	error("HudClient is already patched. Start from the clean place: git checkout -- Place1.rbxl")
end

local function patchHc(old, new, label)
	return replaceOnce(hcSrc, old, new, "HudClient " .. label)
end

hcSrc = patchHc([==[
local BuyHelper = Remotes:WaitForChild("BuyHelper")
]==], [==[
local BuyHelper = Remotes:WaitForChild("BuyHelper")
local UpgradeTreadmill = Remotes:WaitForChild("UpgradeTreadmill")
]==], "require UpgradeTreadmill remote")

hcSrc = patchHc([==[
local rowOrder = 0
local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	rowOrder = 0
end
]==], [==[
local rowOrder = 0
local unitsView = nil
local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	content.Visible = true
	if unitsView then
		unitsView.Visible = false
	end
	rowOrder = 0
end
]==], "clearContent unitsView")

hcSrc = patchHc([==[
local state = nil
local function sortedOwned()
	local ids = {}
	if state and state.cards then
		for id in pairs(state.cards) do
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end
]==], [==[
local state = nil
local function sortedOwned()
	local ids = {}
	if state and state.cards then
		for id in pairs(state.cards) do
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- ===== UNITS panel: real 3D unit cards =====
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local SetUnitHidden = Remotes:WaitForChild("SetUnitHidden")
local SellUnit = Remotes:WaitForChild("SellUnit")
local isPhoneGrid = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)

unitsView = Instance.new("Frame")
unitsView.Name = "UnitsView"
unitsView.Position = UDim2.fromOffset(14, 64)
unitsView.Size = UDim2.new(1, -28, 1, -80)
unitsView.BackgroundTransparency = 1
unitsView.BorderSizePixel = 0
unitsView.Visible = false
unitsView.Parent = panel

local unitsHeader = Instance.new("Frame")
unitsHeader.Name = "UnitsHeader"
unitsHeader.Size = UDim2.new(1, 0, 0, 52)
unitsHeader.BackgroundColor3 = Color3.fromRGB(10, 34, 66)
unitsHeader.BackgroundTransparency = 0.1
unitsHeader.BorderSizePixel = 0
unitsHeader.Parent = unitsView
addCorner(unitsHeader, 5)
addStroke(unitsHeader, 1.4, SYS_CYAN)
local unitsTotalLabel = plainText(unitsHeader, "UnitsTotal", "TOTAL 0", UDim2.fromOffset(14, 4), UDim2.fromOffset(180, 24), Enum.Font.GothamBold, 20, Color3.fromRGB(235, 248, 255))
local unitsShownLabel = plainText(unitsHeader, "UnitsShown", "SHOWN 0", UDim2.fromOffset(200, 4), UDim2.fromOffset(180, 24), Enum.Font.GothamBold, 20, Color3.fromRGB(140, 230, 255))
local unitsIncomeLabel = plainText(unitsHeader, "UnitsIncome", "+$0/s", UDim2.new(1, -254, 0, 4), UDim2.fromOffset(240, 24), Enum.Font.GothamBold, 20, Color3.fromRGB(120, 255, 190), Enum.TextXAlignment.Right)
plainText(unitsHeader, "UnitsHint", "Hidden units keep earning. Selling a duplicate pays 25% of its value and never removes your last copy.", UDim2.fromOffset(14, 28), UDim2.new(1, -28, 0, 20), Enum.Font.GothamMedium, 13, Color3.fromRGB(160, 200, 235))

local unitsGrid = Instance.new("ScrollingFrame")
unitsGrid.Name = "UnitsGrid"
unitsGrid.Position = UDim2.fromOffset(0, 60)
unitsGrid.Size = UDim2.new(1, 0, 1, -60)
unitsGrid.BackgroundColor3 = SYS_INNER
unitsGrid.BackgroundTransparency = 0.15
unitsGrid.BorderSizePixel = 0
unitsGrid.ScrollBarThickness = 8
unitsGrid.CanvasSize = UDim2.new(0, 0, 0, 0)
unitsGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
unitsGrid.Parent = unitsView
addCorner(unitsGrid, 4)
addStroke(unitsGrid, 1, Color3.fromRGB(24, 96, 170))

local UNIT_COLS = if isPhoneGrid then 2 else 4
local unitViewportH = if isPhoneGrid then 190 else 142
local unitCellW = math.floor((736 - (UNIT_COLS - 1) * 8) / UNIT_COLS)
local unitCellH = unitViewportH + 150
local unitsLayout = Instance.new("UIGridLayout")
unitsLayout.Name = "Grid"
unitsLayout.CellSize = UDim2.fromOffset(unitCellW, unitCellH)
unitsLayout.CellPadding = UDim2.fromOffset(8, 8)
unitsLayout.SortOrder = Enum.SortOrder.LayoutOrder
unitsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
unitsLayout.Parent = unitsGrid
local unitsPad = Instance.new("UIPadding")
unitsPad.PaddingTop = UDim.new(0, 8)
unitsPad.PaddingLeft = UDim.new(0, 8)
unitsPad.PaddingRight = UDim.new(0, 8)
unitsPad.PaddingBottom = UDim.new(0, 8)
unitsPad.Parent = unitsGrid

local unitPreviewFolder = ReplicatedStorage:FindFirstChild("UnitPreviews")
local unitSpinners = {}

local function clearUnitSpinners()
	for i = #unitSpinners, 1, -1 do
		unitSpinners[i] = nil
	end
end

local function unitTemplate()
	if unitPreviewFolder then
		for _, c in ipairs(unitPreviewFolder:GetChildren()) do
			if c:IsA("Model") then
				return c
			end
		end
	end
	return nil
end

-- Stand-in model used only if the server preview template has not replicated yet.
local function fallbackUnitModel()
	local model = Instance.new("Model")
	model.Name = "UnitFallback"
	local function part(name, size, color, cf)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = cf
		p.Parent = model
		return p
	end
	local cyan = Color3.fromRGB(0, 212, 255)
	local navy = Color3.fromRGB(12, 34, 66)
	part("Torso", Vector3.new(2, 2, 1), navy, CFrame.new(0, 3, 0))
	part("Head", Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(240, 244, 250), CFrame.new(0, 4.7, 0))
	part("ArmL", Vector3.new(0.8, 2, 0.8), cyan, CFrame.new(-1.5, 3, 0))
	part("ArmR", Vector3.new(0.8, 2, 0.8), cyan, CFrame.new(1.5, 3, 0))
	part("LegL", Vector3.new(0.9, 2, 0.9), navy, CFrame.new(-0.55, 1, 0))
	part("LegR", Vector3.new(0.9, 2, 0.9), navy, CFrame.new(0.55, 1, 0))
	return model
end

local function unitActionFlow(action, uid, hidden)
	task.spawn(function()
		local ok, success, msg = pcall(function()
			if action == "sell" then
				return SellUnit:InvokeServer(uid)
			end
			return SetUnitHidden:InvokeServer(uid, hidden)
		end)
		if ok then
			toast(msg or (success and "Done." or "Cannot do that."))
		else
			toast(if action == "sell" then "Sell failed." else "Could not update unit.")
		end
	end)
end

local function buildUnitCard(parent, order, unit, st, duplicate)
	local card = cardById[unit.cardId]
	if not card then
		return
	end
	local rarityColor = RARITY_COLORS[card.rarity] or WHITE
	local perSecond = GameLogic.unitIncomeFor(unit) * GameLogic.rebirthMultiplier(st)
	local hidden = unit.hidden == true

	local frame = Instance.new("Frame")
	frame.Name = "UnitCard_" .. tostring(unit.uid or order)
	frame.Size = UDim2.fromOffset(unitCellW, unitCellH)
	frame.BackgroundColor3 = Color3.fromRGB(9, 28, 56)
	frame.BorderSizePixel = 0
	frame.LayoutOrder = order
	frame.Parent = parent
	addCorner(frame, 6)
	addStroke(frame, 1.6, rarityColor)
	addGradient(frame, hidden and Color3.fromRGB(14, 26, 46) or Color3.fromRGB(18, 48, 90), Color3.fromRGB(5, 18, 38), 90)

	-- The real 3D unit model (same rig as the plot units) inside a ViewportFrame.
	local vp = Instance.new("ViewportFrame")
	vp.Name = "UnitView"
	vp.Position = UDim2.fromOffset(8, 8)
	vp.Size = UDim2.new(1, -16, 0, unitViewportH)
	vp.BackgroundColor3 = Color3.fromRGB(4, 14, 30)
	vp.BackgroundTransparency = hidden and 0.35 or 0.05
	vp.BorderSizePixel = 0
	vp.Parent = frame
	addCorner(vp, 5)
	addStroke(vp, 1, rarityColor)

	local world = Instance.new("WorldModel")
	world.Name = "World"
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.Name = "Cam"
	cam.FieldOfView = 36
	cam.Parent = vp
	vp.CurrentCamera = cam
	local template = unitTemplate()
	local preview = template and template:Clone() or fallbackUnitModel()
	preview.Name = "Preview"
	for _, d in ipairs(preview:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("LuaSourceContainer") or d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	preview.Parent = world
	local okBox, boxCF, boxSize = pcall(function()
		return preview:GetBoundingBox()
	end)
	if okBox and boxCF and boxSize and boxSize.Magnitude > 0 then
		local center = boxCF.Position
		preview.WorldPivot = CFrame.new(center)
		local extent = math.max(boxSize.X, boxSize.Y, boxSize.Z, 0.1)
		local dist = extent * 1.15 + 1.2
		cam.CFrame = CFrame.lookAt(center + Vector3.new(0, boxSize.Y * 0.05, -dist), center)
		table.insert(unitSpinners, { model = preview, center = center, angle = (order * 37) % 360 })
	end

	if hidden then
		local tag = Instance.new("TextLabel")
		tag.Name = "HiddenTag"
		tag.BackgroundColor3 = Color3.fromRGB(40, 26, 8)
		tag.BackgroundTransparency = 0.2
		tag.BorderSizePixel = 0
		tag.Position = UDim2.fromOffset(12, 12)
		tag.Size = UDim2.fromOffset(72, 20)
		tag.Font = Enum.Font.GothamBold
		tag.Text = "HIDDEN"
		tag.TextSize = 12
		tag.TextColor3 = Color3.fromRGB(255, 200, 120)
		tag.ZIndex = 4
		tag.Parent = frame
		addCorner(tag, 3)
	end

	local y0 = 8 + unitViewportH
	local title = plainText(frame, "Title", card.name, UDim2.fromOffset(10, y0 + 2), UDim2.new(1, -20, 0, 34), Enum.Font.GothamBold, 16, hidden and Color3.fromRGB(170, 190, 210) or Color3.fromRGB(240, 248, 255), Enum.TextXAlignment.Center, true)
	title.TextScaled = true
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = 16
	titleLimit.MinTextSize = 9
	titleLimit.Parent = title
	plainText(frame, "Rarity", string.upper(card.rarity), UDim2.fromOffset(10, y0 + 36), UDim2.new(1, -20, 0, 16), Enum.Font.GothamBold, 14, rarityColor, Enum.TextXAlignment.Center)
	local rank = math.clamp(math.floor(tonumber(unit.rank) or 1), 1, GameConfig.MaxCardRank)
	local stars = string.rep("★", rank) .. string.rep("☆", GameConfig.MaxCardRank - rank)
	plainText(frame, "Stars", stars, UDim2.fromOffset(10, y0 + 52), UDim2.new(1, -20, 0, 18), Enum.Font.GothamBold, 15, Color3.fromRGB(255, 198, 70), Enum.TextXAlignment.Center)
	plainText(frame, "Income", "+$" .. formatRate(perSecond) .. "/s", UDim2.fromOffset(10, y0 + 70), UDim2.new(1, -20, 0, 18), Enum.Font.GothamBold, 15, Color3.fromRGB(120, 255, 190), Enum.TextXAlignment.Center)

	local btnY = y0 + 92
	local hideW = duplicate and math.floor((unitCellW - 26) / 2) or (unitCellW - 20)
	local hideBtn = newButton(frame, "HideBtn", hidden and "SHOW" or "HIDE", UDim2.fromOffset(10, btnY), UDim2.fromOffset(hideW, 34), Vector2.new(0, 0), hidden and Color3.fromRGB(24, 110, 90) or Color3.fromRGB(20, 74, 144), hidden and Color3.fromRGB(10, 50, 44) or Color3.fromRGB(8, 24, 52), "", function()
		unitActionFlow("hide", unit.uid, not hidden)
	end, nil, nil, 14)
	hideBtn.Icon.Visible = false
	hideBtn.Label.Position = UDim2.fromScale(0.5, 0.5)
	hideBtn.Label.Size = UDim2.fromScale(1, 1)
	hideBtn.Label.AnchorPoint = Vector2.new(0.5, 0.5)
	if duplicate then
		local sellBtn = newButton(frame, "SellBtn", "SELL $" .. commaNumber(GameLogic.unitSellValue(unit)), UDim2.fromOffset(10 + hideW + 6, btnY), UDim2.fromOffset(hideW, 34), Vector2.new(0, 0), Color3.fromRGB(150, 32, 52), Color3.fromRGB(66, 12, 26), "", function()
			unitActionFlow("sell", unit.uid, nil)
		end, nil, nil, 14)
		sellBtn.Icon.Visible = false
		sellBtn.Label.Position = UDim2.fromScale(0.5, 0.5)
		sellBtn.Label.Size = UDim2.fromScale(1, 1)
		sellBtn.Label.AnchorPoint = Vector2.new(0.5, 0.5)
	end
end

local function unitsSignature(st)
	if not st then
		return ""
	end
	local parts = {}
	for _, u in ipairs(st.units or {}) do
		if type(u) == "table" then
			table.insert(parts, tostring(u.uid) .. (u.hidden and "h" or "v") .. tostring(u.rank or 1))
		end
	end
	table.insert(parts, "|" .. tostring(st.rebirths or 0))
	return table.concat(parts, ",")
end

local unitsSigNow = nil

local function updateUnitsHeader(st)
	local summary = GameLogic.unitSummary(st or {})
	unitsTotalLabel.Text = "TOTAL " .. summary.total
	unitsShownLabel.Text = "SHOWN " .. summary.shown
	unitsIncomeLabel.Text = "+$" .. formatRate(summary.incomePerSecond) .. "/s"
end

function renderUnitsPanel(st)
	st = st or state or {}
	clearUnitSpinners()
	for _, c in ipairs(unitsGrid:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local oldEmpty = unitsView:FindFirstChild("UnitsEmpty")
	if oldEmpty then
		oldEmpty:Destroy()
	end
	content.Visible = false
	unitsView.Visible = true
	unitsSigNow = unitsSignature(st)
	updateUnitsHeader(st)
	local units = st.units or {}
	local sorted = GameLogic.sortedUnits(units)
	if #sorted == 0 then
		local empty = Instance.new("TextLabel")
		empty.Name = "UnitsEmpty"
		empty.BackgroundTransparency = 1
		empty.Position = UDim2.fromOffset(24, 78)
		empty.Size = UDim2.new(1, -48, 0, 80)
		empty.Font = Enum.Font.GothamMedium
		empty.TextSize = 18
		empty.TextWrapped = true
		empty.TextColor3 = Color3.fromRGB(170, 220, 255)
		empty.Text = "No units yet. Steal a buried card, place it in your plot, and wait 30 seconds to hatch a unit."
		empty.Parent = unitsView
		return
	end
	local counts = {}
	for _, u in ipairs(units) do
		if type(u) == "table" then
			counts[u.cardId] = (counts[u.cardId] or 0) + 1
		end
	end
	for order, unit in ipairs(sorted) do
		buildUnitCard(unitsGrid, order, unit, st, (counts[unit.cardId] or 0) > 1)
	end
end
]==], "units panel block")

hcSrc = patchHc([==[
local buyUpgradeFlow
local confirmRebirthFlow
local buyHelperFlow
local panelKind = nil
]==], [==[
local buyUpgradeFlow
local confirmRebirthFlow
local buyHelperFlow
local buyTreadmillFlow
local panelKind = nil
RunService.Heartbeat:Connect(function(dt)
	if not overlay.Visible or panelKind ~= "units" or not unitsView.Visible then
		return
	end
	for _, spin in ipairs(unitSpinners) do
		if spin.model and spin.model.Parent then
			spin.angle = (spin.angle + dt * 38) % 360
			spin.model:PivotTo(CFrame.new(spin.center) * CFrame.Angles(0, math.rad(spin.angle), 0))
		end
	end
end)
]==], "unit spinner heartbeat")

hcSrc = patchHc([==[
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
			local row = addRow(70)
			plainText(row, "Empty", "No cards yet. Take a pack from a zone stand, carry it to the Safe Zone, then open it on your own plot.", UDim2.fromOffset(16, 6), UDim2.new(1, -30, 1, -12), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245), Enum.TextXAlignment.Left, true)
		else
			for _, id in ipairs(ids) do
				local card = cardById[id]
				if card then
					local copies = state.cards[id] or 0
					local rank = math.min(GameConfig.MaxCardRank, copies)
					local row = addRow(44)
					colorBar(row, 44, RARITY_COLORS[card.rarity] or WHITE)
					plainText(row, "CardName", card.name, UDim2.fromOffset(20, 0), UDim2.new(0.58, 0, 1, 0), Enum.Font.GothamBold, 18, Color3.fromRGB(240, 240, 250))
					plainText(row, "CardInfo", "Rank " .. rank .. "/" .. GameConfig.MaxCardRank .. " | " .. card.rarity .. " | " .. card.genre .. " | +" .. card.income .. "/s", UDim2.fromScale(0.58, 0), UDim2.new(0.42, -10, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(200, 200, 220), Enum.TextXAlignment.Right)
				end
			end
		end
]==], [==[
	elseif kind == "units" then
		renderUnitsPanel(state)
]==], "openPanel units branch")

hcSrc = patchHc([==[
		local lines = {
			"Resets: Speed, coins and all 4 upgrades.",
			"Keeps: all cards and ranks, packs opened and rebirth count.",
]==], [==[
		local lines = {
			"Resets: Speed, coins and all 4 upgrades.",
			"Keeps: all cards and ranks, units, treadmill level, packs opened and rebirth count.",
]==], "rebirth keeps line")

hcSrc = patchHc([==[
				effect = "Now: +" .. formatRate(GameLogic.speedPerSecond(st)) .. " Speed/s on the treadmill"
]==], [==[
				effect = "Now: +" .. formatRate(GameLogic.speedPerSecond(st)) .. " Speed/s while training on your plot treadmill"
]==], "upgrade effect line")

hcSrc = patchHc([==[
	elseif kind == "treadmill" then
		local st = state or {}
		local lines = {
			"Speed is trained on the treadmill.",
			"Stand on a treadmill in a base pen: +" .. formatRate(GameLogic.speedPerSecond(st)) .. " Speed per second.",
			"Speed opens the zones: train to reach the next zone.",
			"Your Speed: " .. formatNumber(st.speed or 0),
		}
		for _, line in ipairs(lines) do
			local row = addRow(40)
			plainText(row, "Line", line, UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245))
		end
		local brow = addRow(64)
		local bb = newButton(brow, "OpenBoard", "OPEN UPGRADE BOARD", UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 48), Vector2.new(0, 0), Color3.fromRGB(22, 110, 190), Color3.fromRGB(10, 55, 120), "", function() openPanel("upgrades") end, nil, nil, 20)
		bb.Icon.Visible = false
		bb.Label.Position = UDim2.fromScale(0.5, 0.5)
		bb.Label.Size = UDim2.fromScale(1, 1)
		bb.Label.AnchorPoint = Vector2.new(0.5, 0.5)
]==], [==[
	elseif kind == "treadmill" then
		local st = state or {}
		local level = GameLogic.treadmillLevel(st)
		local nextCost = GameLogic.treadmillCost(level)
		local nextGain = GameLogic.treadmillSpeedGain(level + 1)
		local lines = {
			"Every plot has its own treadmill in front of the entrance.",
			"Stand on your treadmill and hold " .. GameConfig.Treadmill.Key .. " (or hold TRAIN on a phone) to train Speed.",
			"Level " .. level .. "/" .. GameConfig.Treadmill.MaxLevel .. "  |  Training: +" .. formatRate(GameLogic.speedPerSecond(st)) .. " Speed/s  |  Your Speed: " .. formatNumber(st.speed or 0),
		}
		if nextCost then
			table.insert(lines, "Next level: $" .. commaNumber(nextCost) .. " coins for +" .. nextGain .. " Speed. Each level adds Speed at once.")
		else
			table.insert(lines, "Treadmill is at max level.")
		end
		for _, line in ipairs(lines) do
			local row = addRow(40)
			plainText(row, "Line", line, UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 17, Color3.fromRGB(235, 235, 245))
		end
		if nextCost then
			local canAfford = (st.coins or 0) >= nextCost
			local brow0 = addRow(64)
			local ub = newButton(brow0, "BuyTreadmillLevel", "UPGRADE TREADMILL  $" .. commaNumber(nextCost) .. "  (+" .. nextGain .. " SPEED)", UDim2.fromOffset(16, 8), UDim2.fromOffset(400, 48), Vector2.new(0, 0), canAfford and Color3.fromRGB(22, 110, 190) or Color3.fromRGB(44, 58, 82), canAfford and Color3.fromRGB(10, 55, 120) or Color3.fromRGB(20, 30, 48), "", function() buyTreadmillFlow() end, nil, nil, 17)
			ub.Icon.Visible = false
			ub.Label.Position = UDim2.fromScale(0.5, 0.5)
			ub.Label.Size = UDim2.fromScale(1, 1)
			ub.Label.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		local brow = addRow(64)
		local bb = newButton(brow, "OpenBoard", "OPEN UPGRADE BOARD", UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 48), Vector2.new(0, 0), Color3.fromRGB(22, 110, 190), Color3.fromRGB(10, 55, 120), "", function() openPanel("upgrades") end, nil, nil, 20)
		bb.Icon.Visible = false
		bb.Label.Position = UDim2.fromScale(0.5, 0.5)
		bb.Label.Size = UDim2.fromScale(1, 1)
		bb.Label.AnchorPoint = Vector2.new(0.5, 0.5)
]==], "treadmill panel")

hcSrc = patchHc([==[
		if overlay.Visible and panelKind == "helpers" then
			openPanel("helpers", true)
		end
	end)
end

function refresh()
]==], [==[
		if overlay.Visible and panelKind == "helpers" then
			openPanel("helpers", true)
		end
	end)
end

buyTreadmillFlow = function()
	task.spawn(function()
		local ok, success, msg = pcall(function()
			return UpgradeTreadmill:InvokeServer()
		end)
		if ok then
			toast(msg or (success and "Treadmill upgraded." or "Cannot upgrade treadmill."))
		else
			toast("Treadmill upgrade failed.")
		end
		local ok2, s = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok2 and s then
			state = s
			refresh()
		end
		if overlay.Visible and panelKind == "treadmill" then
			openPanel("treadmill", true)
		end
	end)
end

function refresh()
]==], "buyTreadmillFlow")

hcSrc = patchHc([==[
	invButton.Badge.BadgeText.Text = tostring(carriedCount)
	invButton.Badge.Visible = carriedCount > 0
	if overlay.Visible and panelKind then
]==], [==[
	invButton.Badge.BadgeText.Text = tostring(carriedCount)
	invButton.Badge.Visible = carriedCount > 0
	if overlay.Visible and panelKind == "units" and unitsView.Visible then
		updateUnitsHeader(state)
		if unitsSignature(state) ~= unitsSigNow then
			renderUnitsPanel(state)
		end
	end
	if overlay.Visible and panelKind then
]==], "refresh units header/grid")

hudClient.Source = hcSrc
print("patched StarterGui.Hud.HudClient (3D unit cards, HIDE/SHOW/SELL, plot treadmill panel)")

-- ===== 10. Save =====
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
