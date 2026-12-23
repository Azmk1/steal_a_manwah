-- GameLogic: pure gameplay calculations shared by the server and the HUD.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardData = require(ReplicatedStorage:WaitForChild("CardData"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local GameLogic = {}

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end
local packById = {}
for _, pack in ipairs(CardData.packs) do
	packById[pack.id] = pack
end

function GameLogic.getCard(id)
	return cardById[id]
end

function GameLogic.getPack(id)
	return packById[id]
end

function GameLogic.zoneForPack(packId)
	local pack = packById[packId]
	return pack and pack.zone or nil
end

-- Rank of a card: one rank per copy, from 1 to MaxCardRank.
function GameLogic.rankOf(copies)
	return math.clamp(math.floor(copies or 0), 0, GameConfig.MaxCardRank)
end

function GameLogic.rankMultiplier(rank)
	local r = math.clamp(math.floor(rank or 0), 1, GameConfig.MaxCardRank)
	return GameConfig.RankMultipliers[r] or 1
end

function GameLogic.incomeForCard(card, rank)
	return card.income * GameLogic.rankMultiplier(rank)
end

-- Total coins per second from all owned CardData cards.
function GameLogic.incomePerSecond(data)
	local total = 0
	for id, copies in pairs(data.cards or {}) do
		local card = cardById[id]
		if card and copies and copies > 0 then
			total = total + GameLogic.incomeForCard(card, GameLogic.rankOf(copies))
		end
	end
	local shelf = (data.upgrades and data.upgrades.Shelf) or 0
	total = total * (1 + GameConfig.Upgrades.Shelf.IncomeBonusPerLevel * shelf)
	total = total + GameLogic.unitBaseIncome(data)
	total = total * GameLogic.rebirthMultiplier(data)
	return total + GameLogic.helperIncome(data)
end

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
function GameLogic.rebirthMultiplier(data)
	local rebirths = math.max(0, math.floor((data and data.rebirths) or 0))
	return 1 + GameConfig.RebirthIncomeBonus * rebirths
end

-- Studio Assistant helper tier: 0 = none, 1..3 = index in GameConfig.Helpers.
function GameLogic.helperTier(data)
	local t = data and data.helpers and data.helpers.tier
	if type(t) ~= "number" then
		return 0
	end
	return math.clamp(math.floor(t), 0, #GameConfig.Helpers)
end

function GameLogic.helperInfo(data)
	return GameConfig.Helpers[GameLogic.helperTier(data)]
end

function GameLogic.helperIncome(data)
	local info = GameLogic.helperInfo(data)
	return info and info.Income or 0
end

-- Coins to pay for helper tier "tier": full price minus the price of the helper you own.
function GameLogic.helperUpgradeCost(data, tier)
	local def = GameConfig.Helpers[tier]
	if not def then
		return nil
	end
	local cur = GameLogic.helperTier(data)
	if tier <= cur then
		return nil
	end
	local credit = cur > 0 and GameConfig.Helpers[cur].Price or 0
	return def.Price - credit
end

function GameLogic.upgradeLevel(data, name)
	return (data.upgrades and data.upgrades[name]) or 0
end

function GameLogic.upgradeCost(name, currentLevel)
	local def = GameConfig.Upgrades[name]
	if not def then
		return nil
	end
	return math.floor(def.BaseCost * (def.CostGrowth ^ currentLevel))
end

function GameLogic.speedRequiredForZone(zone)
	return GameConfig.ZoneSpeedRequirements[zone] or 0
end

function GameLogic.speedPerSecond(data)
	local level = GameLogic.upgradeLevel(data, "Treadmill")
	return GameConfig.TreadmillSpeedBase + GameConfig.TreadmillSpeedPerLevel * level
end

function GameLogic.carrySlowPercent(data)
	local level = GameLogic.upgradeLevel(data, "Grip")
	local pct = GameConfig.CarrySlowPercent - GameConfig.Upgrades.Grip.SlowReductionPerLevel * level
	return math.max(0, pct)
end

-- Chance (0 to 1) that a rolled card moves up one rarity because of the Luck upgrade.
function GameLogic.luckChance(data)
	local level = GameLogic.upgradeLevel(data, "Luck")
	local pct = math.min(GameConfig.Upgrades.Luck.ChanceCap, GameConfig.Upgrades.Luck.ChancePerLevel * level)
	return pct / 100
end

-- Build clean player data from defaults plus a saved table from the DataStore.
function GameLogic.sanitizeData(saved)
	local data = {
		coins = 0,
		speed = 0,
		rebirths = 0,
		cards = {},
		upgrades = {},
		helpers = {},
		packsOpened = 0,
		carried = {},
		plot = 0,
		units = {},
	}
	if type(saved) == "table" then
		for k, v in pairs(saved) do
			if data[k] ~= nil and type(v) == type(data[k]) then
				data[k] = v
			end
		end
	end
	local cleanCards = {}
	for id, copies in pairs(data.cards) do
		if cardById[id] and type(copies) == "number" and copies > 0 then
			cleanCards[id] = math.floor(copies)
		end
	end
	data.cards = cleanCards
	local cleanUpgrades = {}
	for name in pairs(GameConfig.Upgrades) do
		local lvl = data.upgrades[name]
		if type(lvl) ~= "number" or lvl < 0 then
			lvl = 0
		end
		cleanUpgrades[name] = math.clamp(math.floor(lvl), 0, GameConfig.MaxUpgradeLevel)
	end
	data.upgrades = cleanUpgrades
	data.coins = (type(data.coins) == "number" and data.coins > 0) and data.coins or 0
	data.speed = (type(data.speed) == "number" and data.speed > 0) and data.speed or 0
	data.rebirths = (type(data.rebirths) == "number" and data.rebirths >= 0) and math.floor(data.rebirths) or 0
	data.packsOpened = (type(data.packsOpened) == "number" and data.packsOpened > 0) and math.floor(data.packsOpened) or 0
	local cleanCarried = {}
	if type(data.carried) == "table" then
		for _, id in ipairs(data.carried) do
			if type(id) == "string" and packById[id] then
				table.insert(cleanCarried, id)
			end
		end
	end
	data.carried = cleanCarried
	local plot = data.plot
	data.plot = (type(plot) == "number" and plot >= 1 and plot <= GameConfig.PlotCount) and math.floor(plot) or 0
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
	if type(data.helpers) == "table" and type(data.helpers.tier) == "number" then
		cleanHelpers.tier = math.clamp(math.floor(data.helpers.tier), 0, #GameConfig.Helpers)
	end
	data.helpers = cleanHelpers
	return data
end

-- Pick a plot for a player. savedPlot comes from saved data. taken = map of plot -> online players on it.
function GameLogic.assignPlot(savedPlot, taken, playerCount)
	taken = taken or {}
	if savedPlot and savedPlot >= 1 and savedPlot <= GameConfig.PlotCount and (taken[savedPlot] or 0) == 0 then
		return savedPlot, false
	end
	for i = 1, GameConfig.PlotCount do
		if (taken[i] or 0) == 0 then
			return i, false
		end
	end
	local wrap = ((playerCount or 0) % GameConfig.PlotCount) + 1
	return wrap, true
end

-- Zone of the first gate this position is past while Speed is too low. nil = allowed.
function GameLogic.blockedGate(z, speed)
	for zone = 1, #GameConfig.GateZ do
		if z < GameConfig.GateZ[zone] + 0.8 then
			if (speed or 0) < GameLogic.speedRequiredForZone(zone) then
				return zone
			end
		end
	end
	return nil
end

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
