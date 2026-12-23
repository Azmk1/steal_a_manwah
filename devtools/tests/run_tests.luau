-- run_tests.luau: table-driven tests for the pure game logic numbers.
-- Loads the read-only exported modules from devtools/extracted/ in a sandbox,
-- so the tests check the real place logic without Roblox Studio.

local fs = require("@lune/fs")
local process = require("@lune/process")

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

local modules = {}
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
modules.GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b }
		end,
	},
}))

local function sharedRequire(name)
	return modules[name]
end

modules.PackRoller = loadModule(OUT_DIR .. "ReplicatedStorage.PackRoller.luau", sandbox({
	script = { Parent = { CardData = "CardData" } },
	require = sharedRequire,
	warn = function() end,
}))

modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = {
		GetService = function()
			return {
				WaitForChild = function(_, name)
					return name
				end,
			}
		end,
	},
	require = sharedRequire,
}))

local CardData = modules.CardData
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local PackRoller = modules.PackRoller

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
		check(
			approx(actual, expected),
			string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
		)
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

-- ===== 1. Income per rarity =====
local RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
local EXPECTED_INCOME = { Common = 1, Rare = 4, Epic = 15, Legendary = 60, Mythic = 250 }

local cardsByRarity = {}
for _, card in ipairs(CardData.cards) do
	if not cardsByRarity[card.rarity] then
		cardsByRarity[card.rarity] = {}
	end
	table.insert(cardsByRarity[card.rarity], card)
end

for _, rarity in ipairs(RARITIES) do
	test("income per second for " .. rarity .. " = " .. EXPECTED_INCOME[rarity], function()
		local list = cardsByRarity[rarity]
		check(list and #list > 0, "no cards with rarity " .. rarity)
		for _, card in ipairs(list) do
			eq(card.income, EXPECTED_INCOME[rarity], card.id .. " CardData income")
			eq(GameLogic.incomeForCard(card, 1), EXPECTED_INCOME[rarity], card.id .. " incomeForCard rank 1")
		end
	end)
end

test("total cards in CardData = 55", function()
	eq(#CardData.cards, 55, "card count")
end)

-- ===== 2. Rank multipliers =====
local EXPECTED_RANK_MULTIPLIERS = { 1.0, 1.15, 1.3, 1.5, 1.75 }

test("GameConfig.RankMultipliers table", function()
	eq(#GameConfig.RankMultipliers, #EXPECTED_RANK_MULTIPLIERS, "length")
	for i, expected in ipairs(EXPECTED_RANK_MULTIPLIERS) do
		eq(GameConfig.RankMultipliers[i], expected, "rank " .. i)
	end
end)

for rank, expected in ipairs(EXPECTED_RANK_MULTIPLIERS) do
	test(string.format("rank %d multiplier = %s", rank, tostring(expected)), function()
		eq(GameLogic.rankMultiplier(rank), expected, "rankMultiplier")
		local mythic = cardsByRarity.Mythic[1]
		eq(GameLogic.incomeForCard(mythic, rank), 250 * expected, "Mythic income at rank " .. rank)
	end)
end

-- ===== 3. Zone Speed requirements =====
local EXPECTED_ZONE_SPEED = { 0, 100, 200, 300, 400, 500 }

test("GameConfig.ZoneSpeedRequirements table", function()
	eq(#GameConfig.ZoneSpeedRequirements, #EXPECTED_ZONE_SPEED, "length")
	for i, expected in ipairs(EXPECTED_ZONE_SPEED) do
		eq(GameConfig.ZoneSpeedRequirements[i], expected, "zone " .. i)
	end
end)

for zone, expected in ipairs(EXPECTED_ZONE_SPEED) do
	test(string.format("zone %d Speed need = %d", zone, expected), function()
		eq(GameLogic.speedRequiredForZone(zone), expected, "speedRequiredForZone")
		eq(GameConfig.ZoneSpeedRequirements[zone], expected, "config value")
	end)
end

test("blockedGate stops low Speed at zone 2 gate", function()
	eq(GameLogic.blockedGate(100, 0), 2, "speed 0 at z=100")
	eq(GameLogic.blockedGate(100, 99), 2, "speed 99 at z=100")
	eq(GameLogic.blockedGate(100, 100), nil, "speed 100 passes zone 2")
end)

-- ===== 4. Rebirth =====
local EXPECTED_REBIRTH = {
	{ 0, 1.0 },
	{ 1, 1.25 },
	{ 2, 1.5 },
	{ 3, 1.75 },
	{ 4, 2.0 },
}

for _, row in ipairs(EXPECTED_REBIRTH) do
	local rebirths, expected = row[1], row[2]
	test(string.format("rebirth x%d multiplier = %s", rebirths, tostring(expected)), function()
		eq(GameLogic.rebirthMultiplier({ rebirths = rebirths }), expected, "rebirthMultiplier")
		eq(250 * GameLogic.rebirthMultiplier({ rebirths = rebirths }), 250 * expected, "Mythic income after rebirth")
	end)
end

test("rebirth needs 500 Speed and gives +25% additive", function()
	eq(GameConfig.RebirthSpeedRequired, 500, "RebirthSpeedRequired")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "RebirthIncomeBonus")
	eq(GameLogic.rebirthMultiplier({ rebirths = 2 }), 1.5, "additive: 1 + 0.25 * 2, not 1.25^2")
	eq(GameLogic.rebirthMultiplier({}), 1.0, "missing rebirths field")
end)

test("incomePerSecond: one Mythic rank 1, no rebirths", function()
	local data = { cards = { ["p1-09"] = 1 }, upgrades = {}, rebirths = 0, helpers = { tier = 0 } }
	eq(GameLogic.incomePerSecond(data), 250, "base Mythic income")
end)

test("incomePerSecond: one Mythic rank 1, 2 rebirths", function()
	local data = { cards = { ["p1-09"] = 1 }, upgrades = {}, rebirths = 2, helpers = { tier = 0 } }
	eq(GameLogic.incomePerSecond(data), 375, "250 * 1.5")
end)

test("incomePerSecond: Mythic rank 5, 2 rebirths, Shelf level 1", function()
	local data = {
		cards = { ["p1-09"] = 5 },
		upgrades = { Shelf = 1 },
		rebirths = 2,
		helpers = { tier = 0 },
	}
	-- 250 * 1.75 rank * 1.10 shelf * 1.5 rebirth = 721.875
	eq(GameLogic.incomePerSecond(data), 721.875, "stacked multipliers")
end)

-- ===== 5. Upgrade costs (100 / 150 / 200 / 250, doubling) =====
local UPGRADE_BASES = { Treadmill = 100, Grip = 150, Luck = 200, Shelf = 250 }
local UPGRADE_ORDER = { "Treadmill", "Grip", "Luck", "Shelf" }

for _, name in ipairs(UPGRADE_ORDER) do
	local base = UPGRADE_BASES[name]
	test(string.format("upgrade %s base cost = %d, growth x2", name, base), function()
		local def = GameConfig.Upgrades[name]
		check(def ~= nil, "missing upgrade " .. name)
		eq(def.BaseCost, base, "BaseCost")
		eq(def.CostGrowth, 2, "CostGrowth")
		eq(GameLogic.upgradeCost(name, 0), base, "level 0 cost")
	end)

	for level = 1, 4 do
		local expected = math.floor(base * (2 ^ level))
		test(string.format("upgrade %s level %d cost = %d", name, level, expected), function()
			eq(GameLogic.upgradeCost(name, level), expected, "level " .. level)
		end)
	end

	test(string.format("upgrade %s cost doubles from level 0 to 24", name), function()
		for level = 0, 23 do
			local current = GameLogic.upgradeCost(name, level)
			local nextCost = GameLogic.upgradeCost(name, level + 1)
			eq(nextCost, current * 2, "level " .. level .. " -> " .. (level + 1))
		end
	end)
end

-- ===== 6. Pack counts =====
local EXPECTED_PACK_CARDS = { p1 = 9, p2 = 9, p3 = 9, p4 = 9, p5 = 9, p6 = 10 }
local EXPECTED_SHAPE = {
	p1 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
	p2 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
	p3 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
	p4 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
	p5 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
	p6 = { Common = 0, Rare = 2, Epic = 3, Legendary = 3, Mythic = 2 },
}

local packById = {}
for _, pack in ipairs(CardData.packs) do
	packById[pack.id] = pack
end

for _, id in ipairs({ "p1", "p2", "p3", "p4", "p5", "p6" }) do
	local expectedCards = EXPECTED_PACK_CARDS[id]
	test(string.format("pack %s has %d cards", id, expectedCards), function()
		local pack = packById[id]
		check(pack ~= nil, "missing pack " .. id)
		eq(pack.cardCount, expectedCards, "cardCount field")
		eq(#PackRoller.cardsOfPack(id), expectedCards, "cards with id prefix " .. id)
		local shapeSum = 0
		for _, rarity in ipairs(RARITIES) do
			local count = pack.shape[rarity] or 0
			shapeSum += count
			eq(count, EXPECTED_SHAPE[id][rarity], "shape " .. rarity)
		end
		eq(shapeSum, expectedCards, "shape sum")
		local oddsSum = 0
		for _, rarity in ipairs(RARITIES) do
			oddsSum += pack.odds[rarity] or 0
		end
		check(math.abs(oddsSum - 100) < 1e-6, string.format("odds sum: expected 100, got %s", tostring(oddsSum)))
	end)
end

test("pack zones map to 1..6", function()
	for i = 1, 6 do
		eq(GameLogic.zoneForPack("p" .. i), i, "zoneForPack p" .. i)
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
