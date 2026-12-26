-- GameLogic: pure gameplay calculations shared by the server and the HUD.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardData = require(ReplicatedStorage:WaitForChild("CardData"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))
local SummonsLogic = require(ReplicatedStorage:WaitForChild("SummonsLogic"))

local GameLogic = {}

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end
local packById = {}
for _, pack in ipairs(CardData.packs) do
	packById[pack.id] = pack
end

-- Sane numeric ranges for live and saved data. Coins stay finite and inside the same ceiling
-- that SaveLogic writes (1e15), so income can never overflow or turn negative on rejoin.
GameLogic.MaxCoins = 1e15
GameLogic.MaxSpeed = 1e9
GameLogic.MaxRebirths = 1000000
GameLogic.MaxPacksOpened = 1000000000
GameLogic.MaxCardCopies = 1000000

local function finiteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function clampNumber(value, minValue, maxValue, fallback)
	if not finiteNumber(value) then
		return fallback
	end
	if value < minValue then
		return minValue
	end
	if value > maxValue then
		return maxValue
	end
	return value
end

local function clampInt(value, minValue, maxValue, fallback)
	if not finiteNumber(value) then
		return fallback
	end
	local floored = math.floor(value)
	if floored < minValue then
		return minValue
	end
	if floored > maxValue then
		return maxValue
	end
	return floored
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
	-- 0.111.0 Retention stage 3: Crew bonus (+3% card income per owned unit, cap +600%).
	total = total * GameLogic.crewMultiplier(data)
	total = total * GameLogic.rebirthMultiplier(data)
	return total + GameLogic.helperIncome(data)
end

-- 0.119.0 Min 2 to 12 stage 3 (docs/MIN2TO12_V118.md): rebirth reset truth.
-- Returns the real income/s before and after a rebirth, using the same incomePerSecond
-- function the server uses. The after copy mirrors GameServer.doRebirth exactly: Speed,
-- coins and every upgrade reset to 0, cards, units, treadmill level, helpers and rebirths+1
-- stay, so the preview equals the post-rebirth result.
function GameLogic.rebirthIncomePreview(data)
	local source = if type(data) == "table" then data else {}
	local before = GameLogic.incomePerSecond(source)
	local afterData = {}
	for key, value in pairs(source) do
		afterData[key] = value
	end
	afterData.speed = 0
	afterData.coins = 0
	local upgrades = {}
	for name in pairs(GameConfig.Upgrades) do
		upgrades[name] = 0
	end
	afterData.upgrades = upgrades
	afterData.rebirths = math.max(0, math.floor(tonumber(source.rebirths) or 0)) + 1
	return { before = before, after = GameLogic.incomePerSecond(afterData) }
end

-- Coin add used by every server payout. Bad or huge values never produce NaN, a negative
-- balance or a number above the save ceiling (which would be clamped on the next rejoin).
function GameLogic.addCoins(current, delta)
	local base = clampNumber(current, 0, GameLogic.MaxCoins, 0)
	local change = clampNumber(delta, 0, GameLogic.MaxCoins, 0)
	return math.clamp(base + change, 0, GameLogic.MaxCoins)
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
	-- 0.112.0 early income fix: the free pack card p1-01 pays FirstPackHatch.Income.
	local base = card.income
	local firstPack = GameConfig.FirstPackHatch
	if type(firstPack) == "table" and card.id == firstPack.CardId and tonumber(firstPack.Income) then
		base = tonumber(firstPack.Income) or base
	end
	return base * GameLogic.rankMultiplier(rank)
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
	return GameLogic.unitBaseIncome(data) * GameLogic.crewMultiplier(data) * GameLogic.rebirthMultiplier(data)
end

function GameLogic.unitCount(data)
	local list = data and data.units
	if type(list) ~= "table" then
		return 0
	end
	return #list
end

-- 0.111.0 Retention stage 3: Crew bonus. +3% card income per owned unit, cap +600%.
function GameLogic.crewMultiplier(data)
	local cfg = GameConfig.Crew
	local perUnit = if type(cfg) == "table" then tonumber(cfg.IncomeBonusPerUnit) or 0 else 0
	local cap = if type(cfg) == "table" then tonumber(cfg.IncomeBonusCap) or 0 else 0
	local count = math.max(0, GameLogic.unitCount(data))
	return 1 + math.min(count * math.max(0, perUnit), math.max(0, cap))
end

-- 0.111.0 Retention stage 3: hatch coin bonus by unit rarity (Common..Mythic).
function GameLogic.hatchCoinBonus(rarity)
	local table_ = GameConfig.HatchCoinBonus
	if type(table_) ~= "table" or type(rarity) ~= "string" then
		return 0
	end
	local value = tonumber(table_[rarity]) or 0
	if value ~= value or value < 0 then
		return 0
	end
	return value
end

-- 0.115.0 First 30 seconds stage 1: the first free stand pack (no packs opened and no secured
-- packs yet) is calm and never wakes the guardian. Later stand packs wake it as before.
function GameLogic.isFreeFirstPack(data)
	if type(data) ~= "table" then
		return false
	end
	local opened = math.max(0, math.floor(tonumber(data.packsOpened) or 0))
	if opened > 0 then
		return false
	end
	local carried = if type(data.carried) == "table" then #data.carried else 0
	return carried == 0
end

-- 0.114.0 Steal stage 3: a stolen buried card hatch pays 2.0x hatch coins.
function GameLogic.stolenHatchCoinBonus(rarity)
	local mult = tonumber(GameConfig.StolenHatchCoinMultiplier) or 2
	if mult ~= mult or mult < 1 then
		mult = 1
	end
	return math.floor(GameLogic.hatchCoinBonus(rarity) * mult + 0.5)
end

-- 0.114.0 Steal stage 3: grant one copy of every card in the zone's stand pack (9 cards,
-- or 10 in Zone 6). Returns the number of card copies added. Never increments packsOpened.
function GameLogic.grantStolenPackCards(data, packId)
	if type(data) ~= "table" or type(packId) ~= "string" then
		return 0
	end
	if type(data.cards) ~= "table" then
		data.cards = {}
	end
	local prefix = packId .. "-"
	local added = 0
	for _, card in ipairs(CardData.cards) do
		if string.sub(card.id, 1, #prefix) == prefix then
			local copies = math.max(0, math.floor(tonumber(data.cards[card.id]) or 0))
			data.cards[card.id] = copies + 1
			added += 1
		end
	end
	return added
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

-- 0.120.0 Helper Stand truth: seconds for a helper (or upgrade) to pay back its live cost
-- from the live income it adds over the tier the player already owns. Nil when cost or
-- added income is not positive.
function GameLogic.helperPaybackSeconds(data, tier)
	local index = math.floor(tonumber(tier) or 0)
	local def = GameConfig.Helpers[index]
	if type(def) ~= "table" then
		return nil
	end
	local cur = GameLogic.helperTier(data)
	local curIncome = 0
	if cur > 0 and GameConfig.Helpers[cur] then
		curIncome = tonumber(GameConfig.Helpers[cur].Income) or 0
	end
	local cost
	local added
	if index > cur then
		cost = GameLogic.helperUpgradeCost(data, index)
		if cost == nil then
			cost = tonumber(def.Price) or 0
		end
		added = (tonumber(def.Income) or 0) - curIncome
	else
		cost = tonumber(def.Price) or 0
		added = tonumber(def.Income) or 0
	end
	if cost <= 0 or added <= 0 then
		return nil
	end
	return cost / added
end

-- Highest level where an upgrade still does something: its own MaxLevel, clamped to the save ceiling.
function GameLogic.upgradeMaxLevel(name)
	local def = GameConfig.Upgrades[name]
	if type(def) ~= "table" then
		return GameConfig.MaxUpgradeLevel
	end
	local maxLevel = tonumber(def.MaxLevel) or GameConfig.MaxUpgradeLevel
	if maxLevel ~= maxLevel then
		maxLevel = GameConfig.MaxUpgradeLevel
	end
	return math.clamp(math.floor(maxLevel), 0, GameConfig.MaxUpgradeLevel)
end

function GameLogic.upgradeLevel(data, name)
	local raw = data and data.upgrades and data.upgrades[name]
	local lvl: number? = nil
	if type(raw) == "number" then
		lvl = raw
	end
	if lvl == nil or lvl ~= lvl or lvl < 0 then
		return 0
	end
	return math.min(math.floor(lvl), GameLogic.upgradeMaxLevel(name))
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
	-- 0.112.0 early pacing fix: first 10 levels come from EarlyCosts; later levels use the formula.
	local early = cfg.EarlyCosts
	if type(early) == "table" then
		local earlyCost = tonumber(early[lvl + 1])
		if earlyCost then
			return earlyCost
		end
	end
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
	return cfg.TrainRateBase
		+ cfg.TrainRatePerUpgrade * upgrade
		+ cfg.TrainRatePerLevel * GameLogic.treadmillLevel(data)
end

-- Speed paid when one train bar fills (TrainSeconds of holding).
function GameLogic.treadmillTrainGain(data)
	return GameLogic.speedPerSecond(data) * GameConfig.Treadmill.TrainSeconds
end

-- True when a root at (dx, dz, y) relative to the deck stands on the deck.
-- yawDeg is the deck's world Y rotation in degrees (the live treadmill deck sits at about 90).
-- The world offset is turned into deck-local axes first so the half sizes stay width/length.
function GameLogic.onTreadmillDeck(dx, dz, y, topY, yawDeg)
	local cfg = GameConfig.Treadmill
	local yaw = math.rad(tonumber(yawDeg) or 0)
	local c, s = math.cos(yaw), math.sin(yaw)
	local lx = dx * c - dz * s
	local lz = dx * s + dz * c
	if math.abs(lx) > cfg.DeckHalfWidth or math.abs(lz) > cfg.DeckHalfLength then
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

function GameLogic.carrySlowPercent(data)
	local units = type(data) == "table" and data.units or nil
	local owned = if type(units) == "table" then #units else 0
	if owned < (GameConfig.CarrySlowMinUnits or 0) then
		return 0
	end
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
-- 0.69.0: there is one save builder only. This used to be a second, stale copy that dropped
-- `daily`, `guided` and `carriedCard` and skipped the 200 carried-pack cap. Delegate to
-- SaveLogic.sanitize so a load through here is identical to a real DataStore load.
function GameLogic.sanitizeData(saved)
	return require(ReplicatedStorage:WaitForChild("SaveLogic")).sanitize(saved)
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

-- 0.111.0 Retention stage 1: Speed used for zone gates is max(current Speed, saved bestSpeed),
-- so a rebirth resets Speed to 0 but never closes a zone the player already opened.
function GameLogic.zoneSpeed(data)
	if type(data) ~= "table" then
		return 0
	end
	local speed = clampNumber(data.speed, 0, GameLogic.MaxSpeed, 0)
	local best = clampNumber(data.bestSpeed, 0, GameLogic.MaxSpeed, speed)
	return math.max(speed, best)
end

-- Keep saved bestSpeed at or above current Speed. Returns the new bestSpeed.
function GameLogic.noteBestSpeed(data)
	if type(data) ~= "table" then
		return 0
	end
	local best = GameLogic.zoneSpeed(data)
	data.bestSpeed = best
	return best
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

-- Coins paid for selling a duplicate unit: 25% of its hatch value (Common 10, Rare 15, Epic 30, Legendary 70, Mythic 150).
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
	return GameLogic.unitIncomeFor(unit) * GameLogic.crewMultiplier(data) * GameLogic.rebirthMultiplier(data)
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

-- ===== 0.68.0 fair play: server-side reach checks =====
-- 0.67.0 already decided coins, Speed, units, trails, summons and daily claims on the server.
-- What it did not check: that the character was actually at the Rebirth Altar, the plot
-- treadmill or the Helper ring when a client message asked to use them. These helpers compare
-- the character root position with the map part position; a client-sent position is never used.
GameLogic.Reach = { RebirthAltar = 12, PlotMachine = 14, Vertical = 12 }

-- True when (px, py, pz) is within maxHorizontal studs on XZ and maxVertical studs on Y of
-- (tx, ty, tz). Any non-finite number or non-positive limit gives false.
function GameLogic.withinReach(px, py, pz, tx, ty, tz, maxHorizontal, maxVertical)
	if
		not (
			finiteNumber(px)
			and finiteNumber(py)
			and finiteNumber(pz)
			and finiteNumber(tx)
			and finiteNumber(ty)
			and finiteNumber(tz)
		)
	then
		return false
	end
	if not finiteNumber(maxHorizontal) or maxHorizontal <= 0 then
		return false
	end
	local verticalLimit = maxVertical
	if not finiteNumber(verticalLimit) then
		verticalLimit = GameLogic.Reach.Vertical
	end
	if verticalLimit <= 0 then
		return false
	end
	local dx = px - tx
	local dz = pz - tz
	if dx * dx + dz * dz > maxHorizontal * maxHorizontal then
		return false
	end
	return math.abs(py - ty) <= verticalLimit
end

return GameLogic
