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
	total = total * GameLogic.rebirthMultiplier(data)
	return total + GameLogic.helperIncome(data)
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
		treadmillLevel = 0,
		nextUnitUid = 1,
		audioMuted = false,
		audioVolume = 1,
		audioMusicVolume = 1,
		audioEffectsVolume = 1,
		audioAmbienceVolume = 1,
		slowMode = false,
		trails = TrailsLogic.defaultState(),
		summons = SummonsLogic.defaultState(),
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
		if cardById[id] then
			local count = clampInt(copies, 0, GameLogic.MaxCardCopies, 0)
			if count >= 1 then
				cleanCards[id] = count
			end
		end
	end
	data.cards = cleanCards
	local cleanUpgrades = {}
	for name in pairs(GameConfig.Upgrades) do
		local maxLevel = GameLogic.upgradeMaxLevel(name)
		cleanUpgrades[name] = clampInt(data.upgrades[name], 0, maxLevel, 0)
	end
	data.upgrades = cleanUpgrades
	data.coins = clampNumber(data.coins, 0, GameLogic.MaxCoins, 0)
	data.speed = clampNumber(data.speed, 0, GameLogic.MaxSpeed, 0)
	data.rebirths = clampInt(data.rebirths, 0, GameLogic.MaxRebirths, 0)
	data.packsOpened = clampInt(data.packsOpened, 0, GameLogic.MaxPacksOpened, 0)
	data.treadmillLevel = clampInt(data.treadmillLevel, 0, GameConfig.Treadmill.MaxLevel, 0)
	-- 0.45.0: three balance sliders (Music, Effects, Ambience). A save with only the old master
	-- audioVolume migrates that value into all three sliders; a bad value falls back to 1.
	local function clampBalance(value)
		if type(value) ~= "number" or value ~= value then
			return 1
		end
		return math.clamp(value, 0, 1)
	end
	local savedAudio = saved
	local hasBalance = type(savedAudio) == "table"
		and (savedAudio.audioMusicVolume ~= nil or savedAudio.audioEffectsVolume ~= nil or savedAudio.audioAmbienceVolume ~= nil)
	if not hasBalance and type(savedAudio) == "table" and savedAudio.audioVolume ~= nil then
		local legacy = clampBalance(savedAudio.audioVolume)
		data.audioVolume = 1
		data.audioMusicVolume = legacy
		data.audioEffectsVolume = legacy
		data.audioAmbienceVolume = legacy
	else
		data.audioVolume = clampBalance(data.audioVolume)
		data.audioMusicVolume = clampBalance(data.audioMusicVolume)
		data.audioEffectsVolume = clampBalance(data.audioEffectsVolume)
		data.audioAmbienceVolume = clampBalance(data.audioAmbienceVolume)
	end
	data.audioMuted = data.audioMuted == true
	data.slowMode = data.slowMode == true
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
				local rank = clampInt(unit.rank, 1, GameConfig.MaxCardRank, 1)
				local dx = clampNumber(unit.dx, -16, 16, 0)
				local dz = clampNumber(unit.dz, -16, 16, 0)
				local uid = nil
				if finiteNumber(unit.uid) and math.floor(unit.uid) >= 1 then
					uid = math.floor(unit.uid)
				end
				table.insert(cleanUnits, {
					uid = uid,
					cardId = card.id,
					rarity = card.rarity,
					rank = rank,
					dx = dx,
					dz = dz,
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
	local savedNext = clampInt(data.nextUnitUid, 1, 1000000000, 1)
	data.nextUnitUid = math.max(maxUid + 1, savedNext, 1)
	local cleanHelpers = { tier = 0 }
	if type(data.helpers) == "table" then
		cleanHelpers.tier = clampInt(data.helpers.tier, 0, #GameConfig.Helpers, 0)
	end
	data.helpers = cleanHelpers
	data.trails = TrailsLogic.sanitizeState(data.trails)
	data.summons = SummonsLogic.sanitizeState(data.summons)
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
