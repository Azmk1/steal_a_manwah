-- tuning_tests.luau: locks in the balance tuning, upgrade caps, slow mode, zone titles,
-- HUD flags and the shared NetGuard validation/rate limits.
-- Loads the exported copies from extracted/ and checks the place banners, signs and gates in Place1.rbxl.
-- Run from devtools/:  lune run tests/tuning_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local passed, failed = 0, 0
local failures = {}

local function approx(a, b)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= 1e-9 * scale
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	if type(expected) == "number" then
		check(approx(actual, expected), string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
	else
		check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
	end
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local function contains(haystack, needle, label)
	check(type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil, (label or "text") .. ": missing " .. tostring(needle))
end

local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b }
		end,
	},
}))
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
local SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
local SaveLogic
local function tuningRequire(name)
	if name == "GameConfig" then
		return GameConfig
	elseif name == "CardData" then
		return CardData
	elseif name == "DailyLogic" then
		return DailyLogic
	elseif name == "TrailsLogic" then
		return TrailsLogic
	elseif name == "SummonsLogic" then
		return SummonsLogic
	elseif name == "SaveLogic" then
		return SaveLogic
	end
	return nil
end
SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({
	game = {
		GetService = function()
			return {
				WaitForChild = function(_, name)
					return name
				end,
			}
		end,
	},
	require = tuningRequire,
}))
local GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = {
		GetService = function()
			return {
				WaitForChild = function(_, name)
					return name
				end,
			}
		end,
	},
	require = tuningRequire,
}))
local MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
local GuardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox({}))

-- ===== 1. Balance proposal applied =====
test("tuning: balance proposal applied to GameConfig and CardData", function()
	local incomes = { Common = 1, Rare = 1.5, Epic = 3, Legendary = 7, Mythic = 15 }
	for _, card in ipairs(CardData.cards) do
		eq(card.income, incomes[card.rarity], card.id .. " income")
	end
	local ranks = { 1.0, 1.2, 1.45, 1.75, 2.1 }
	for i, value in ipairs(ranks) do
		eq(GameConfig.RankMultipliers[i], value, "rank multiplier " .. i)
	end
	eq(GameConfig.Treadmill.MaxLevel, 35, "Treadmill.MaxLevel")
	eq(GameConfig.Treadmill.CostBase, 120, "Treadmill.CostBase")
	eq(GameConfig.Treadmill.CostQuad, 50, "Treadmill.CostQuad")
	eq(GameConfig.Treadmill.GainQuad, 1, "Treadmill.GainQuad")
	eq(GameConfig.Treadmill.GainLinear, 10, "Treadmill.GainLinear")
	eq(GameConfig.Treadmill.GainBase, 20, "Treadmill.GainBase")
	eq(GameConfig.Treadmill.TrainRateBase, 0.8, "Treadmill.TrainRateBase")
	eq(GameConfig.Treadmill.TrainRatePerUpgrade, 0.10, "Treadmill.TrainRatePerUpgrade")
	eq(GameConfig.Treadmill.TrainRatePerLevel, 0.06, "Treadmill.TrainRatePerLevel")
	eq(GameConfig.Upgrades.Shelf.BaseCost, 400, "Shelf.BaseCost")
	eq(GameConfig.Upgrades.Shelf.CostGrowth, 1.6, "Shelf.CostGrowth")
	eq(GameConfig.Upgrades.Shelf.IncomeBonusPerLevel, 0.12, "Shelf.IncomeBonusPerLevel")
	eq(GameConfig.RebirthSpeedRequired, 1000, "RebirthSpeedRequired")
	local helpers = { { "Intern", 1000, 1 }, { "Editor", 15000, 10 }, { "Producer", 280000, 30 } }
	for i, row in ipairs(helpers) do
		eq(GameConfig.Helpers[i].Name, row[1], "helper " .. i .. " name")
		eq(GameConfig.Helpers[i].Price, row[2], row[1] .. " price")
		eq(GameConfig.Helpers[i].Income, row[3], row[1] .. " income")
	end
end)

test("tuning: treadmill gates, coin costs and first-hour times use the proposed curve", function()
	local gates = { 100, 200, 300, 400, 500 }
	local expectedLevel = { 3, 4, 5, 6, 7 }
	local expectedCum = { 134, 210, 305, 421, 560 }
	for i = 1, 5 do
		eq(GameLogic.treadmillSpeedAtLevel(expectedLevel[i]), expectedCum[i], "cumulative Speed at level " .. expectedLevel[i])
		check(GameLogic.treadmillSpeedAtLevel(expectedLevel[i] - 1) < gates[i], "gate " .. i .. " not open one level early")
		check(GameLogic.treadmillSpeedAtLevel(expectedLevel[i]) >= gates[i], "gate " .. i .. " open at level " .. expectedLevel[i])
	end
	eq(GameLogic.treadmillSpeedAtLevel(10), 1135, "level 10 cumulative Speed clears rebirth")
	check(GameLogic.treadmillSpeedAtLevel(9) < GameConfig.RebirthSpeedRequired, "level 9 misses rebirth")
	local function coinsToLevel(target)
		local total = 0
		for level = 0, target - 1 do
			total += GameLogic.treadmillCost(level)
		end
		return total
	end
	eq(coinsToLevel(3), 310, "coins to zone 2 gate (0.113.0 early costs)")
	eq(coinsToLevel(4), 500, "coins to zone 3 gate")
	eq(coinsToLevel(5), 770, "coins to zone 4 gate")
	eq(coinsToLevel(6), 1170, "coins to zone 5 gate")
	eq(coinsToLevel(7), 1790, "coins to zone 6 gate")
	eq(coinsToLevel(10), 5510, "coins to first rebirth")
	-- 0.113.0 retention training: 0.8/s base; 10:25 to the last gate, 20:50 to rebirth from level 0.
	eq(GameLogic.speedPerSecond({}), 0.8, "base train rate")
	eq(GameConfig.ZoneSpeedRequirements[6] / 0.8, 625, "pure training seconds to zone 6")
	eq(GameConfig.RebirthSpeedRequired / 0.8, 1250, "pure training seconds to rebirth")
	check(HatchMath.IncubateSeconds <= 180, "first hatch lands under 3 minutes")
	eq(HatchMath.IncubateSeconds, 4, "IncubateSeconds (0.113.0 Steal stage 2)")
end)

-- ===== 2. Upgrade caps =====
test("tuning: Luck caps at 8 and Grip caps at 4 so no level is wasted", function()
	eq(GameConfig.Upgrades.Luck.MaxLevel, 8, "Luck.MaxLevel")
	eq(GameConfig.Upgrades.Grip.MaxLevel, 4, "Grip.MaxLevel")
	eq(GameConfig.Upgrades.Treadmill.MaxLevel, 25, "Treadmill.MaxLevel")
	eq(GameConfig.Upgrades.Shelf.MaxLevel, 25, "Shelf.MaxLevel")
	eq(GameLogic.upgradeMaxLevel("Luck"), 8, "upgradeMaxLevel Luck")
	eq(GameLogic.upgradeMaxLevel("Grip"), 4, "upgradeMaxLevel Grip")
	eq(GameLogic.upgradeMaxLevel("Treadmill"), 25, "upgradeMaxLevel Treadmill")
	eq(GameLogic.upgradeMaxLevel("Shelf"), 25, "upgradeMaxLevel Shelf")
	eq(GameLogic.upgradeMaxLevel("Unknown"), 25, "unknown upgrade falls back to save ceiling")

	eq(GameLogic.luckChance({ upgrades = { Luck = 4 } }), 0.2, "Luck 4 = 20%")
	eq(GameLogic.luckChance({ upgrades = { Luck = 8 } }), 0.4, "Luck 8 = 40% cap")
	eq(GameLogic.luckChance({ upgrades = { Luck = 25 } }), 0.4, "Luck 25 stays at 40% cap")
	local oneUnit = { { uid = 1, cardId = "p1-01", rank = 1 } }
	eq(GameConfig.CarrySlowMinUnits, 1, "carry slow starts after the first unit")
	eq(GameLogic.carrySlowPercent({ upgrades = { Grip = 0 } }), 0, "no unit = no carry slow")
	eq(GameLogic.carrySlowPercent({ units = oneUnit, upgrades = { Grip = 0 } }), 20, "one unit + Grip 0 = 20% slow")
	eq(GameLogic.carrySlowPercent({ units = oneUnit, upgrades = { Grip = 4 } }), 0, "one unit + Grip 4 clears carry slow")
	eq(GameLogic.carrySlowPercent({ units = oneUnit, upgrades = { Grip = 25 } }), 0, "one unit + Grip 25 never goes negative")

	local sanitized = GameLogic.sanitizeData({
		upgrades = { Treadmill = 99, Grip = 25, Luck = 25, Shelf = 99 },
	})
	eq(sanitized.upgrades.Luck, 8, "saved Luck clamps to 8")
	eq(sanitized.upgrades.Grip, 4, "saved Grip clamps to 4")
	eq(sanitized.upgrades.Treadmill, 25, "saved Treadmill clamps to 25")
	eq(sanitized.upgrades.Shelf, 25, "saved Shelf clamps to 25")
	eq(GameLogic.upgradeLevel({ upgrades = { Luck = 25, Grip = 25 } }, "Luck"), 8, "upgradeLevel clamps Luck")
	eq(GameLogic.upgradeLevel({ upgrades = { Luck = 25, Grip = 25 } }, "Grip"), 4, "upgradeLevel clamps Grip")
end)

test("tuning: HUD panel and board show per-upgrade max and MAX at the cap", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local maxLevel = GameLogic.upgradeMaxLevel(name)", "HUD per-upgrade max")
	contains(hud, "\"/\" .. maxLevel", "HUD level title shows own max")
	contains(hud, "maxed and \"MAX\"", "HUD button shows MAX")
	contains(hud, "local maxed = level >= maxLevel", "HUD maxed check uses own cap")
	local gameServer = readExtracted("ServerScriptService.GameServer.luau")
	contains(gameServer, "GameLogic.upgradeMaxLevel(name)", "server buy check uses own cap")
	local saveLogic = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(saveLogic, "def.MaxLevel", "save clamp uses per-upgrade MaxLevel")
	local propCatalog = readExtracted("ReplicatedStorage.PropCatalog.luau")
	contains(propCatalog, "local rowMax = cleanLevel", "board uses per-upgrade max")
	contains(propCatalog, "LV \" .. lvl .. \"/\" .. rowMax", "board level text uses own max")
end)

-- ===== 3. Slow mode =====
test("tuning: slow mode is a graphics toggle that changes no walk speed", function()
	eq(GameConfig.WalkSpeed, 16, "base walk speed")
	eq(GameConfig.SlowModeWalkSpeed, nil, "old slow walk speed is gone")
	eq(MovementMath.SlowModeMultiplier, nil, "old speed multiplier is gone")
	eq(MovementMath.slowModeSpeed(16, true), 16, "16 stays 16")
	eq(MovementMath.slowModeSpeed(12.8, true), 12.8, "carry slow stays the same")
	eq(MovementMath.slowModeSpeed(16, false), 16, "off keeps base")

	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'player:SetAttribute("SlowMode", slowMode)', "HUD publishes SlowMode attribute")
	contains(hud, "Slow mode · Less graphics, same speed.", "SETTINGS label")
	contains(hud, 'WaitForChild("SetSlowMode")', "HUD saves the setting over SetSlowMode")
	contains(hud, "state.slowMode", "HUD restores the saved setting")
	check(string.find(hud, "applyWalkSpeed", 1, true) == nil, "old walk-speed helper is gone")
	check(string.find(hud, "hum.WalkSpeed", 1, true) == nil, "HUD must not set Humanoid.WalkSpeed directly")
	local move = readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	contains(move, '"BaseWalkSpeed"', "MovementClient reads server base speed")
	contains(move, 'player:GetAttribute("SlowMode") == true', "MovementClient reads SlowMode attribute")
	contains(move, "MovementMath.slowModeSpeed(baseSpeed", "MovementClient keeps using the shared speed rule")
	contains(move, "local targetSpeed = if sprintActive then MovementMath.sprintSpeed(moveSpeed) else moveSpeed", "walk speed uses the shared result")
	contains(move, "currentSpeed = MovementMath.stepGroundSpeed(currentSpeed, targetSpeed, dt)", "sprint stays on top")
	local slowClient = readExtracted("StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
	contains(slowClient, 'GetAttributeChangedSignal("SlowMode")', "client listens for the slow-mode attribute")
	contains(slowClient, "Lighting.GlobalShadows = profile.globalShadows", "slow mode drops GlobalShadows")
	contains(slowClient, "UserGameSettings", "slow mode lowers saved quality")
	contains(slowClient, "Workspace.StreamingTargetRadius", "slow mode shortens the render distance")
	local vfx = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
	contains(vfx, 'GetAttribute("SlowMode")', "movement VFX reads slow mode")
	contains(vfx, "stopAllEmitters()", "slow mode stops movement VFX")
	local wind = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau")
	contains(wind, 'GetAttribute("SlowMode") == true', "ambient wind reads slow mode")
	local audio = readExtracted("ReplicatedStorage.AudioController.luau")
	contains(audio, 'GetAttribute("SlowMode") == true', "zone music stops in slow mode")
end)

-- ===== 4. Zone titles =====
local REQUIRED_TITLES = {
	"The Sound of Your Heart",
	"Lookism",
	"Wind Breaker",
	"Noblesse",
	"Tower of God",
	"Solo Leveling",
}

test("tuning: zone titles match GuardianManifest and CardData", function()
	local titleSet = {}
	for _, wanted in ipairs(REQUIRED_TITLES) do
		titleSet[wanted] = true
	end
	local cardNames = {}
	local matchingCards = 0
	for _, card in ipairs(CardData.cards) do
		cardNames[card.name] = card.id
		if titleSet[card.name] then
			matchingCards += 1
		end
	end
	for i, wanted in ipairs(REQUIRED_TITLES) do
		eq(GameConfig.ZoneTitles[i], wanted, "GameConfig.ZoneTitles[" .. i .. "]")
		eq(GuardianManifest["p" .. i].manhwa, wanted, "GuardianManifest p" .. i .. " manhwa")
	end
	-- CardData carries five of the six zone titles (there is no Wind Breaker card); every card that
	-- shares a title with a zone must use the same plain-text name.
	eq(matchingCards, 5, "five CardData cards share a zone title")
	for _, wanted in ipairs({ "The Sound of Your Heart", "Lookism", "Noblesse", "Tower of God", "Solo Leveling" }) do
		check(cardNames[wanted] ~= nil, "CardData has a card named " .. wanted)
	end
	eq(#GameConfig.ZoneTitles, 6, "six zone titles")
end)

test("tuning: maprevamp source uses the new titles and gate names", function()
	local src = fs.readFile("maprevamp/apply_maprevamp.luau")
	for i, wanted in ipairs(REQUIRED_TITLES) do
		contains(src, 'title = "' .. wanted .. '"', "maprevamp zone " .. i .. " title")
	end
	local safe = { "The_Sound_of_Your_Heart", "Lookism", "Wind_Breaker", "Noblesse", "Tower_of_God", "Solo_Leveling" }
	for i, name in ipairs(safe) do
		contains(src, 'gate = "ZoneGate_' .. i .. '_' .. name .. '"', "maprevamp gate " .. i)
	end
	for _, old in ipairs({
		"ZoneGate_1_Solo_Leveling",
		"ZoneGate_2_Tower_of_God",
		"ZoneGate_3_Omniscient_Reader",
		"ZoneGate_4_Lookism",
		"ZoneGate_5_True_Beauty",
		"ZoneGate_6_Finale_Spire",
		"Omniscient Reader",
		"True Beauty",
	}) do
		check(string.find(src, old, 1, true) == nil, "stale title/gate in maprevamp: " .. old)
	end
end)

test("tuning: place banners, signs and gates show each zone's own manhwa; zone 1 gate is not Solo Leveling", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local map = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
	check(map ~= nil, "MapAdditions exists")
	local banners = map:FindFirstChild("Yard"):FindFirstChild("TitleBanners")
	local signs = map:FindFirstChild("Signs")
	local gates = map:FindFirstChild("Gates")
	local safe = { "The_Sound_of_Your_Heart", "Lookism", "Wind_Breaker", "Noblesse", "Tower_of_God", "Solo_Leveling" }
	local oldTitles = { "OMNISCIENT READER", "TRUE BEAUTY", "FINALE SPIRE" }
	for i, wanted in ipairs(REQUIRED_TITLES) do
		local upper = string.upper(wanted)
		local bannerTitle = banners:FindFirstChild("TitleBanner_" .. i).WindowGui.Window.Title
		eq(bannerTitle.Text, upper, "TitleBanner_" .. i .. " text")
		local signTitle = signs:FindFirstChild("Label_ZoneLabel_p" .. i).Window.Title
		eq(signTitle.Text, upper, "zone " .. i .. " sign text")
		for _, old in ipairs(oldTitles) do
			check(signTitle.Text ~= old and bannerTitle.Text ~= old, "stale old title on zone " .. i)
		end
		local gateName = "ZoneGate_" .. i .. "_" .. safe[i]
		local gate = gates:FindFirstChild(gateName)
		check(gate ~= nil, "gate model " .. gateName)
		local titles = 0
		local texts = {}
		for _, d in ipairs(gate.Banner:GetDescendants()) do
			if d:IsA("TextLabel") then
				if d.Name == "Title" then
					eq(d.Text, upper, gateName .. " banner title")
					titles += 1
				end
				table.insert(texts, string.upper(d.Text))
			end
		end
		eq(titles, 2, gateName .. " has front and back banner titles")
		if i == 1 then
			eq(gate.Name, "ZoneGate_1_The_Sound_of_Your_Heart", "zone 1 gate name")
			for _, text in ipairs(texts) do
				check(string.find(text, "SOLO LEVELING", 1, true) == nil, "zone 1 gate must not say Solo Leveling: " .. text)
			end
		end
	end
	local expectedGateNames = {}
	for i, name in ipairs(safe) do
		expectedGateNames["ZoneGate_" .. i .. "_" .. name] = true
	end
	for _, gate in ipairs(gates:GetChildren()) do
		check(expectedGateNames[gate.Name] == true, "gate renamed to a current title: " .. gate.Name)
	end
	-- The place scripts include NetGuard and the applied config.
	local rs = place:FindFirstChild("ReplicatedStorage")
	local netGuard = rs:FindFirstChild("NetGuard")
	check(netGuard ~= nil and netGuard.ClassName == "ModuleScript", "ReplicatedStorage.NetGuard ModuleScript")
	contains(rs:FindFirstChild("GameConfig").Source, "ZoneTitles", "place GameConfig has ZoneTitles")
	contains(rs:FindFirstChild("CardData").Source, "income = 15", "place CardData has proposed income")
end)

-- ===== 5. HUD flags =====
test("tuning: HUD hides the dead buttons and fake timers behind flags", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	for _, snippet in ipairs({
		"local HUD_FEATURES = {",
		"SlowMode = true,",
		"FriendBoost = false,",
		"X2Boost = false,",
		"Tools = false,",
		"RestockTimer = false,",
		"DailyTimer = false,",
		"friendRow.Visible = HUD_FEATURES.FriendBoost",
		"x2Button.Visible = HUD_FEATURES.X2Boost",
		"toolsFrame.Visible = HUD_FEATURES.Tools",
		"timerRow1.Visible = HUD_FEATURES.RestockTimer",
		"timerRow2.Visible = HUD_FEATURES.DailyTimer",
		"if not (HUD_FEATURES.RestockTimer or HUD_FEATURES.DailyTimer) then",
	}) do
		contains(hud, snippet, "HUD flag wiring")
	end
	-- The hidden controls keep their code paths so they can come back later.
	for _, kept in ipairs({ "FriendPlus", "X2Button", "TimerRow1", "TimerRow2", "\"Slot\" .. info[1]", "ToolName" }) do
		contains(hud, kept, "hidden widget code kept")
	end
end)

-- ===== 6. NetGuard =====
local clockNow = 1000
local warnings = {}
local NetGuard = loadModule(OUT_DIR .. "ReplicatedStorage.NetGuard.luau", sandbox({
	os = {
		clock = function()
			return clockNow
		end,
	},
	warn = function(message)
		table.insert(warnings, tostring(message))
	end,
}))

local VALID_ARGS = {
	GetState = {},
	TakePack = { "p1" },
	OpenPack = {},
	PackPanelClosed = {},
	BuyUpgrade = { "Treadmill" },
	Rebirth = {},
	BuyHelper = { 2 },
	SetAudioSettings = { true, 0.5, 1, 1, 1 },
	SetSlowMode = { true },
	StealCard = { true },
	PlaceCard = { { X = 1, Y = 2, Z = 3 } },
	SetUnitHidden = { 7, true },
	SellUnit = { 7 },
	TrainTreadmill = { false },
	UpgradeTreadmill = {},
	Dodge = {},
	UnitPreview = { "none" },
	GuideAction = { "show" },
	ClaimDaily = { 1 },
	GetLeaderboard = {},
	TrailAction = { "buy", "dust" },
	SummonAction = { "buy", "merc" },
}
local REMOTE_ORDER = {
	"GetState",
	"TakePack",
	"OpenPack",
	"PackPanelClosed",
	"BuyUpgrade",
	"Rebirth",
	"BuyHelper",
	"SetAudioSettings",
	"SetSlowMode",
	"StealCard",
	"PlaceCard",
	"SetUnitHidden",
	"SellUnit",
	"TrainTreadmill",
	"UpgradeTreadmill",
	"Dodge",
	"UnitPreview",
	"GuideAction",
	"ClaimDaily",
	"GetLeaderboard",
	"TrailAction",
	"SummonAction",
}

local function callGuard(player, name, args)
	return NetGuard.check(player, name, table.unpack(args or {}, 1, #(args or {})))
end

test("tuning: NetGuard covers all 22 client-callable remotes with limits and schemas", function()
	eq(#NetGuard.RemoteNames, 22, "declared remote count")
	for i, name in ipairs(REMOTE_ORDER) do
		eq(NetGuard.RemoteNames[i], name, "remote order " .. i)
		local limit = NetGuard.RateLimits[name]
		check(type(limit) == "table", "limit for " .. name)
		check(type(limit.Rate) == "number" and limit.Rate > 0, name .. " Rate > 0")
		check(type(limit.Burst) == "number" and limit.Burst >= 1 and limit.Burst == math.floor(limit.Burst), name .. " Burst whole >= 1")
		local schema = NetGuard.Schemas[name]
		check(type(schema) == "table", "schema for " .. name)
		eq(#schema, #VALID_ARGS[name], name .. " schema arg count")
	end
	local totalLimits = 0
	for _ in pairs(NetGuard.RateLimits) do
		totalLimits += 1
	end
	eq(totalLimits, 22, "exactly 22 rate limits")
	local totalSchemas = 0
	for _ in pairs(NetGuard.Schemas) do
		totalSchemas += 1
	end
	eq(totalSchemas, 22, "exactly 22 schemas")

	local wiring = {
		GameServer = { "GetState", "TakePack", "OpenPack", "PackPanelClosed", "BuyUpgrade", "Rebirth", "BuyHelper", "SetAudioSettings", "SetSlowMode", "GuideAction", "ClaimDaily", "GetLeaderboard", "TrailAction", "SummonAction" },
		HatchServer = { "StealCard", "PlaceCard", "SetUnitHidden", "SellUnit", "UnitPreview" },
		TreadmillServer = { "TrainTreadmill", "UpgradeTreadmill" },
		MovementGuard = { "Dodge" },
	}
	local checked = 0
	for scriptName, names in pairs(wiring) do
		local src = readExtracted("ServerScriptService." .. scriptName .. ".luau")
		contains(src, 'WaitForChild("NetGuard")', scriptName .. " requires NetGuard")
		for _, name in ipairs(names) do
			contains(src, 'NetGuard.check(player, "' .. name .. '"', scriptName .. " guard " .. name)
			checked += 1
		end
	end
	eq(checked, 22, "22 guarded handler sites")
	contains(readExtracted("ServerScriptService.GameServer.luau"), "NetGuard.clearPlayer(player)", "GameServer clears buckets on leave")
	contains(readExtracted("ServerScriptService.MovementGuard.luau"), "NetGuard.clearPlayer(player)", "MovementGuard clears buckets on leave")
end)

test("tuning: NetGuard accepts every normal call with no warning", function()
	NetGuard.reset()
	warnings = {}
	clockNow = 1000
	for _, name in ipairs(REMOTE_ORDER) do
		local player = { Name = "Normal" }
		local ok, reason = callGuard(player, name, VALID_ARGS[name])
		eq(ok, true, name .. " normal call ok")
		eq(reason, nil, name .. " normal call reason")
	end
	eq(#warnings, 0, "normal calls log no warnings: " .. table.concat(warnings, " | "))
end)

test("tuning: NetGuard rejects wrong types, bad ranges, NaN and wrong arg counts with a warning", function()
	local cases = {
		{ "TakePack", { "p9" } },
		{ "TakePack", { 3 } },
		{ "TakePack", {} },
		{ "BuyUpgrade", { "Fly" } },
		{ "BuyUpgrade", { nil } },
		{ "BuyUpgrade", { "Treadmill", "Treadmill" } },
		{ "BuyHelper", { 0 } },
		{ "BuyHelper", { 4 } },
		{ "BuyHelper", { 1.5 } },
		{ "BuyHelper", { "2" } },
		{ "SetAudioSettings", { "true", 0.5 } },
		{ "SetAudioSettings", { true, 2 } },
		{ "SetAudioSettings", { true, 0 / 0 } },
		{ "SetAudioSettings", { true, math.huge } },
		{ "SetAudioSettings", { true, 0.5, 1 } },
		{ "SetSlowMode", { "yes" } },
		{ "SetSlowMode", { true, false } },
		{ "SetSlowMode", {} },
		{ "StealCard", { 1 } },
		{ "StealCard", {} },
		{ "PlaceCard", { "pos" } },
		{ "PlaceCard", { { X = math.huge, Y = 0, Z = 0 } } },
		{ "PlaceCard", { { X = 0, Y = 0, Z = 20000 } } },
		{ "PlaceCard", { { A = 1 } } },
		{ "SetUnitHidden", { 0, true } },
		{ "SetUnitHidden", { 1.5, true } },
		{ "SetUnitHidden", { 7, "yes" } },
		{ "SellUnit", { -1 } },
		{ "SellUnit", { 1.5 } },
		{ "SellUnit", { "7" } },
		{ "TrainTreadmill", { nil } },
		{ "TrainTreadmill", {} },
		{ "GetState", { "extra" } },
		{ "OpenPack", { 1 } },
		{ "Rebirth", { true } },
		{ "UpgradeTreadmill", { 1 } },
		{ "Dodge", { 1 } },
		{ "UnitPreview", { "" } },
		{ "UnitPreview", { 7 } },
		{ "UnitPreview", { string.rep("x", 33) } },
		{ "UnitPreview", {} },
		{ "GuideAction", { "hack" } },
		{ "GuideAction", { true } },
		{ "GuideAction", {} },
		{ "GuideAction", { "show", "skip" } },
	}
	NetGuard.reset()
	warnings = {}
	clockNow = 2000
	for index, case in ipairs(cases) do
		local player = { Name = "Bad" .. index }
		local okCall, ok, reason = pcall(callGuard, player, case[1], case[2])
		check(okCall, "NetGuard must not throw on case " .. index)
		eq(ok, false, "case " .. index .. " (" .. case[1] .. ") rejected")
		check(type(reason) == "string" and #reason > 0, "case " .. index .. " has a reason")
	end
	eq(#warnings, #cases, "one warning per rejected call")
	for _, message in ipairs(warnings) do
		check(string.find(message, "[NetGuard]", 1, true) == 1, "warning prefix: " .. message)
	end
	-- Unknown remote names are rejected and warned once, not throwing.
	local okUnknown, rejected, reasonUnknown = pcall(function()
		return NetGuard.check({ Name = "X" }, "NotARemote")
	end)
	check(okUnknown, "unknown remote does not throw")
	eq(rejected, false, "unknown remote rejected")
	check(type(reasonUnknown) == "string", "unknown remote reason")
end)

test("tuning: NetGuard rate limits per player, refills over time and clears on leave", function()
	NetGuard.reset()
	warnings = {}
	clockNow = 3000
	for _, name in ipairs(REMOTE_ORDER) do
		local limit = NetGuard.RateLimits[name]
		local player = { Name = "Spammer" }
		local args = VALID_ARGS[name]
		for i = 1, limit.Burst do
			local ok = callGuard(player, name, args)
			eq(ok, true, name .. " burst call " .. i)
		end
		local ok = callGuard(player, name, args)
		eq(ok, false, name .. " rejects call past burst")
		-- Another player still has a full bucket.
		local other = { Name = "Other" }
		eq(callGuard(other, name, args), true, name .. " other player unaffected")
		-- Refill: after 1/Rate seconds one more call is allowed.
		clockNow += (1 / limit.Rate) + 0.0001
		eq(callGuard(player, name, args), true, name .. " refilled after 1/Rate")
		eq(callGuard(player, name, args), false, name .. " only one token refilled")
		-- Long wait refills to Burst, never above.
		clockNow += 1000
		for i = 1, limit.Burst do
			eq(callGuard(player, name, args), true, name .. " full bucket call " .. i)
		end
		eq(callGuard(player, name, args), false, name .. " bucket capped at Burst")
		-- clearPlayer drops the bucket.
		NetGuard.clearPlayer(player)
		clockNow += 0.0001
		eq(callGuard(player, name, args), true, name .. " bucket cleared on leave")
		clockNow += 0.001
	end
	check(#warnings >= 15, "rate limit warnings logged")
	for _, message in ipairs(warnings) do
		check(string.find(message, "[NetGuard]", 1, true) == 1, "warning prefix: " .. message)
	end
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
