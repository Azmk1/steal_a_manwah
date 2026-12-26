--!strict
-- numbers.luau: live-number dump for the 0.70.0 pacing sim.
-- Loads the real extracted modules (the same code the place runs) plus the map positions in
-- Place1.rbxl, and prints one JSON object. pacing_sim.mjs runs this with Lune so the model
-- never carries typed-in copies of economy numbers.
-- Run from devtools/:  lune run pacing_v70/numbers.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local OUT_DIR = "extracted/"
local BASE = getfenv(0)

local function sandbox(extra: any): any
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path: string, env: any): any
	local chunk, err = loadstring(fs.readFile(path), "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local modules: { [string]: any } = {}
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r: number, g: number, b: number)
				return { r, g, b }
			end,
		},
	})
)
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
modules.PropManifest = loadModule(OUT_DIR .. "ServerStorage.PropManifest.luau", sandbox({}))

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_self: any, name: string)
				return name
			end,
		}
	end,
}
local moduleEnv = sandbox({ game = serviceStub, require = function(name: string): any
	return modules[name]
end })
modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", moduleEnv)
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", moduleEnv)

local CardData = modules.CardData
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local DailyLogic = modules.DailyLogic
local TrailsLogic = modules.TrailsLogic
local SummonsLogic = modules.SummonsLogic
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))

-- Map positions, read from the live place file.
local game = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
local function findNamed(parent: any, name: string): any
	for _, d in parent:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function posOf(inst: any): any
	local ok, cf = pcall(function()
		return inst.CFrame
	end)
	if ok and cf then
		return cf.Position
	end
	local ok2, piv = pcall(function()
		return inst:GetPivot()
	end)
	if ok2 and piv then
		return piv.Position
	end
	return nil
end
local map = findNamed(game, "MapAdditions")
local function xz(p: any): any
	return { x = p.X, z = p.Z }
end
local plotPad = xz(posOf(map.PlotYard.Plot1.Pad))
local altarOrb = xz(posOf(map.RebirthAltar.CrystalOrb))
local buried: any = {}
local pedestals: any = {}
for _, pack in ipairs(CardData.packs) do
	for _, part in map.BuriedCards:GetChildren() do
		if part.Name == "BuriedCard_" .. pack.id then
			buried[pack.id] = xz(posOf(part))
		end
	end
	for _, part in map.PackPedestals:GetChildren() do
		if part.Name == "Pedestal_" .. pack.id then
			pedestals[pack.id] = xz(posOf(part))
		end
	end
end

local packs: any = {}
local cardsOfPack: any = {}
local cards: any = {}
for _, card in ipairs(CardData.cards) do
	table.insert(cards, { id = card.id, name = card.name, rarity = card.rarity, income = card.income })
end
for _, pack in ipairs(CardData.packs) do
	table.insert(packs, {
		id = pack.id,
		name = pack.name,
		zone = pack.zone,
		odds = pack.odds,
		shape = pack.shape,
		buried = buried[pack.id],
		pedestal = pedestals[pack.id],
	})
	local list: any = {}
	for _, card in ipairs(CardData.cards) do
		if string.sub(card.id, 1, #pack.id + 1) == pack.id .. "-" then
			table.insert(list, { id = card.id, name = card.name, rarity = card.rarity, income = card.income })
		end
	end
	cardsOfPack[pack.id] = list
end

local treadmillCosts: any = {}
local treadmillGains: any = {}
for level = 0, GameConfig.Treadmill.MaxLevel - 1 do
	table.insert(treadmillCosts, GameLogic.treadmillCost(level))
end
for level = 1, GameConfig.Treadmill.MaxLevel do
	table.insert(treadmillGains, GameLogic.treadmillSpeedGain(level))
end
local treadmillTotalSpeed: any = {}
local run = 0
for level = 1, GameConfig.Treadmill.MaxLevel do
	run += treadmillGains[level]
	treadmillTotalSpeed[level] = run
end

local upgrades: any = {}
for name, def in pairs(GameConfig.Upgrades) do
	upgrades[name] = {
		baseCost = def.BaseCost,
		costGrowth = def.CostGrowth,
		maxLevel = def.MaxLevel,
	}
end

local trails: any = {}
for _, trail in ipairs(TrailsLogic.Trails) do
	table.insert(trails, { id = trail.id, name = trail.name, tier = trail.tier, price = trail.price })
end
local summons: any = {}
for _, summon in ipairs(SummonsLogic.Summons) do
	table.insert(summons, { id = summon.id, name = summon.name, tier = summon.tier, price = summon.price })
end
local helpers: any = {}
for _, helper in ipairs(GameConfig.Helpers) do
	table.insert(helpers, { name = helper.Name, price = helper.Price, income = helper.Income })
end

-- 0.122.0 live-faithful curve: probe states run through the real GameLogic.incomePerSecond so
-- pacing_sim.mjs can prove its income math (card income + unit income + Shelf + Crew + rebirth +
-- helper) matches the game code. Covers cards only, units only, both, Shelf, rebirth and helper.
local function probeUnit(cardId: string, rank: number): any
	return { uid = 0, cardId = cardId, rarity = "Common", rank = rank, dx = 0, dz = 0, hidden = false }
end
local incomeProbes: any = {}
local probeStates: any = {
	{
		name = "cards_only",
		data = { cards = { ["p1-01"] = 1, ["p1-04"] = 2, ["p1-08"] = 4 }, units = {}, upgrades = { Shelf = 0 }, rebirths = 0, helpers = { tier = 0 } },
	},
	{
		name = "units_only",
		data = {
			cards = {},
			units = { probeUnit("p1-01", 1), probeUnit("p2-06", 3), probeUnit("p2-06", 3) },
			upgrades = { Shelf = 0 },
			rebirths = 0,
			helpers = { tier = 0 },
		},
	},
	{
		name = "cards_and_units_crew_shelf_rebirth_helper",
		data = {
			cards = { ["p1-01"] = 1, ["p1-02"] = 3, ["p2-09"] = 5 },
			units = { probeUnit("p1-01", 2), probeUnit("p1-04", 1), probeUnit("p3-06", 5) },
			upgrades = { Shelf = 7 },
			rebirths = 2,
			helpers = { tier = 2 },
		},
	},
	{
		name = "max_rank_cards_full_crew",
		data = {
			cards = { ["p1-09"] = 5, ["p6-10"] = 9 },
			units = {
				probeUnit("p1-01", 5),
				probeUnit("p1-01", 5),
				probeUnit("p2-05", 4),
				probeUnit("p6-10", 5),
			},
			upgrades = { Shelf = 0 },
			rebirths = 1,
			helpers = { tier = 3 },
		},
	},
}
for _, probe in ipairs(probeStates) do
	table.insert(incomeProbes, {
		name = probe.name,
		data = probe.data,
		income = GameLogic.incomePerSecond(probe.data),
		unitBase = GameLogic.unitBaseIncome(probe.data),
		crew = GameLogic.crewMultiplier(probe.data),
	})
end

local dump = {
	version = GameConfig.Version,
	maxUnits = GameLogic.MaxUnits,
	stolenHatchCoinMultiplier = GameConfig.StolenHatchCoinMultiplier,
	incomeProbes = incomeProbes,
	walkSpeed = GameConfig.WalkSpeed,
	carrySlowPercent = GameConfig.CarrySlowPercent,
	zoneSpeedRequirements = GameConfig.ZoneSpeedRequirements,
	plotCount = GameConfig.PlotCount,
	safeZoneZ = GameConfig.SafeZoneZ,
	maxCardRank = GameConfig.MaxCardRank,
	rankMultipliers = GameConfig.RankMultipliers,
	unitHatchValuePerIncome = GameConfig.UnitHatchValuePerIncome,
	unitSellPercent = GameConfig.UnitSellPercent,
	rebirthSpeedRequired = GameConfig.RebirthSpeedRequired,
	rebirthIncomeBonus = GameConfig.RebirthIncomeBonus,
	crewBonusPerUnit = GameConfig.Crew.IncomeBonusPerUnit,
	crewBonusCap = GameConfig.Crew.IncomeBonusCap,
	firstPackHatch = {
		seconds = GameConfig.FirstPackHatch.Seconds,
		cardId = GameConfig.FirstPackHatch.CardId,
		rarity = GameConfig.FirstPackHatch.Rarity,
		income = GameConfig.FirstPackHatch.Income,
	},
	hatchCoinBonus = GameConfig.HatchCoinBonus,
	treadmill = {
		maxLevel = GameConfig.Treadmill.MaxLevel,
		costBase = GameConfig.Treadmill.CostBase,
		costQuad = GameConfig.Treadmill.CostQuad,
		gainQuad = GameConfig.Treadmill.GainQuad,
		gainLinear = GameConfig.Treadmill.GainLinear,
		gainBase = GameConfig.Treadmill.GainBase,
		trainRateBase = GameConfig.Treadmill.TrainRateBase,
		trainRatePerUpgrade = GameConfig.Treadmill.TrainRatePerUpgrade,
		trainRatePerLevel = GameConfig.Treadmill.TrainRatePerLevel,
		trainSeconds = GameConfig.Treadmill.TrainSeconds,
		costs = treadmillCosts,
		gains = treadmillGains,
		totalSpeedAtLevel = treadmillTotalSpeed,
	},
	upgrades = upgrades,
	shelfBonusPerLevel = GameConfig.Upgrades.Shelf.IncomeBonusPerLevel,
	gripSlowPerLevel = GameConfig.Upgrades.Grip.SlowReductionPerLevel,
	luckPerLevel = GameConfig.Upgrades.Luck.ChancePerLevel,
	luckCap = GameConfig.Upgrades.Luck.ChanceCap,
	helpers = helpers,
	propManifestHelperPrices = {
		intern = modules.PropManifest.helpers.helper_intern.price,
		editor = modules.PropManifest.helpers.helper_editor.price,
		producer = modules.PropManifest.helpers.helper_producer.price,
	},
	trails = trails,
	summons = summons,
	packs = packs,
	cards = cards,
	cardsOfPack = cardsOfPack,
	timings = {
		pullSeconds = HatchMath.PullSeconds,
		incubateSeconds = HatchMath.IncubateSeconds,
		buriedRestockSeconds = HatchMath.BuriedRestockSeconds,
		hatchRingRadius = 8,
	},
	daily = {
		daySeconds = DailyLogic.DaySeconds,
		goalSets = DailyLogic.GoalSets,
		streakBonus = {
			{ streak = 3, bonus = DailyLogic.StreakBonus[3] or 0 },
			{ streak = 7, bonus = DailyLogic.StreakBonus[7] or 0 },
		},
	},
	places = {
		plotPad = plotPad,
		altarOrb = altarOrb,
	},
}

print(serde.encode("json", dump))
