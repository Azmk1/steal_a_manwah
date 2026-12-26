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

modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))

local function sharedRequire(name)
	return modules[name]
end

modules.PackRoller = loadModule(OUT_DIR .. "ReplicatedStorage.PackRoller.luau", sandbox({
	script = { Parent = { CardData = "CardData" } },
	require = sharedRequire,
	warn = function() end,
}))

modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({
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
local EXPECTED_INCOME = { Common = 1, Rare = 1.5, Epic = 3, Legendary = 7, Mythic = 15 }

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
local EXPECTED_RANK_MULTIPLIERS = { 1.0, 1.2, 1.45, 1.75, 2.1 }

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
		eq(GameLogic.incomeForCard(mythic, rank), 15 * expected, "Mythic income at rank " .. rank)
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
		eq(15 * GameLogic.rebirthMultiplier({ rebirths = rebirths }), 15 * expected, "Mythic income after rebirth")
	end)
end

test("rebirth needs 1000 Speed and gives +25% additive", function()
	eq(GameConfig.RebirthSpeedRequired, 1000, "RebirthSpeedRequired")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "RebirthIncomeBonus")
	eq(GameLogic.rebirthMultiplier({ rebirths = 2 }), 1.5, "additive: 1 + 0.25 * 2, not 1.25^2")
	eq(GameLogic.rebirthMultiplier({}), 1.0, "missing rebirths field")
end)

test("incomePerSecond: one Mythic rank 1, no rebirths", function()
	local data = { cards = { ["p1-09"] = 1 }, upgrades = {}, rebirths = 0, helpers = { tier = 0 } }
	eq(GameLogic.incomePerSecond(data), 15, "base Mythic income")
end)

test("incomePerSecond: one Mythic rank 1, 2 rebirths", function()
	local data = { cards = { ["p1-09"] = 1 }, upgrades = {}, rebirths = 2, helpers = { tier = 0 } }
	eq(GameLogic.incomePerSecond(data), 22.5, "15 * 1.5")
end)

test("incomePerSecond: Mythic rank 5, 2 rebirths, Shelf level 1", function()
	local data = {
		cards = { ["p1-09"] = 5 },
		upgrades = { Shelf = 1 },
		rebirths = 2,
		helpers = { tier = 0 },
	}
	-- 15 * 2.1 rank * 1.12 shelf * 1.5 rebirth = 52.92
	eq(GameLogic.incomePerSecond(data), 52.92, "stacked multipliers")
end)

-- ===== 5. Upgrade costs (100 / 150 / 200 / 400; x2, x2, x2, x1.6) =====
local UPGRADE_BASES = { Treadmill = 100, Grip = 150, Luck = 200, Shelf = 400 }
local UPGRADE_GROWTH = { Treadmill = 2, Grip = 2, Luck = 2, Shelf = 1.6 }
local UPGRADE_ORDER = { "Treadmill", "Grip", "Luck", "Shelf" }

for _, name in ipairs(UPGRADE_ORDER) do
	local base = UPGRADE_BASES[name]
	local growth = UPGRADE_GROWTH[name]
	test(string.format("upgrade %s base cost = %d, growth x%s", name, base, tostring(growth)), function()
		local def = GameConfig.Upgrades[name]
		check(def ~= nil, "missing upgrade " .. name)
		eq(def.BaseCost, base, "BaseCost")
		eq(def.CostGrowth, growth, "CostGrowth")
		eq(GameLogic.upgradeCost(name, 0), base, "level 0 cost")
	end)

	for level = 1, 4 do
		local expected = math.floor(base * (growth ^ level))
		test(string.format("upgrade %s level %d cost = %d", name, level, expected), function()
			eq(GameLogic.upgradeCost(name, level), expected, "level " .. level)
		end)
	end

	test(string.format("upgrade %s cost follows base * growth^level from level 0 to 24", name), function()
		for level = 0, 24 do
			local expected = math.floor(base * (growth ^ level))
			eq(GameLogic.upgradeCost(name, level), expected, "level " .. level)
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

-- ===== 7. Studio Assistant helpers (M10) =====
local EXPECTED_HELPERS = {
	{ Name = "Intern", Price = 1000, Income = 1 },
	{ Name = "Editor", Price = 15000, Income = 10 },
	{ Name = "Producer", Price = 280000, Income = 30 },
}

test("GameConfig.Helpers has 3 tiers with price and income", function()
	eq(#GameConfig.Helpers, #EXPECTED_HELPERS, "helper count")
	for i, expected in ipairs(EXPECTED_HELPERS) do
		local def = GameConfig.Helpers[i]
		check(def ~= nil, "missing helper tier " .. i)
		eq(def.Name, expected.Name, "tier " .. i .. " name")
		eq(def.Price, expected.Price, "tier " .. i .. " price")
		eq(def.Income, expected.Income, "tier " .. i .. " income")
	end
end)

for i, expected in ipairs(EXPECTED_HELPERS) do
	test(string.format("helper %s income = +%d/s", expected.Name, expected.Income), function()
		local data = { cards = {}, upgrades = {}, rebirths = 0, helpers = { tier = i } }
		eq(GameLogic.helperTier(data), i, "helperTier")
		eq(GameLogic.helperInfo(data).Name, expected.Name, "helperInfo name")
		eq(GameLogic.helperIncome(data), expected.Income, "helperIncome")
		eq(GameLogic.incomePerSecond(data), expected.Income, "incomePerSecond with no cards")
	end)
end

test("no helper gives 0 helper income", function()
	eq(GameLogic.helperIncome({ helpers = { tier = 0 } }), 0, "tier 0")
	eq(GameLogic.helperIncome({}), 0, "missing helpers")
	eq(GameLogic.helperIncome(nil), 0, "nil data")
end)

test("helperTier clamps bad values", function()
	eq(GameLogic.helperTier({ helpers = { tier = -3 } }), 0, "negative")
	eq(GameLogic.helperTier({ helpers = { tier = 99 } }), 3, "too high")
	eq(GameLogic.helperTier({ helpers = { tier = 2.9 } }), 2, "floor")
	eq(GameLogic.helperTier({ helpers = { tier = "Editor" } }), 0, "non-number")
end)

test("helperUpgradeCost: first hire pays full price", function()
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 1), 1000, "Intern")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 2), 15000, "Editor")
	eq(GameLogic.helperUpgradeCost({}, 3), 280000, "Producer")
end)

test("helperUpgradeCost: upgrade pays the price difference", function()
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 2), 14000, "Intern -> Editor")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 3), 279000, "Intern -> Producer")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 3), 265000, "Editor -> Producer")
end)

test("helperUpgradeCost: same or lower tier and bad tier return nil", function()
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 2), nil, "same tier")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 1), nil, "lower tier")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 4), nil, "unknown tier")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 0), nil, "tier 0")
end)

test("incomePerSecond: helper income is added after the rebirth multiplier", function()
	local data = {
		cards = { ["p1-09"] = 1 },
		upgrades = {},
		rebirths = 2,
		helpers = { tier = 2 },
	}
	-- cards: 15 * 1.5 = 22.5; Editor adds flat 10 (not multiplied) = 32.5
	eq(GameLogic.incomePerSecond(data), 32.5, "cards + flat helper income")
end)

test("incomePerSecond: Producer with Mythic rank 5, 1 rebirth, Shelf level 2", function()
	local data = {
		cards = { ["p6-09"] = 5 },
		upgrades = { Shelf = 2 },
		rebirths = 1,
		helpers = { tier = 3 },
	}
	-- 15 * 2.1 rank * 1.24 shelf * 1.25 rebirth = 48.825; + 30 helper = 78.825
	eq(GameLogic.incomePerSecond(data), 78.825, "stacked")
end)

test("sanitizeData keeps rebirths and helper tier, clamps bad helper tier", function()
	local saved = {
		coins = 1234,
		speed = 500,
		rebirths = 3,
		upgrades = { Treadmill = 2, Grip = 1, Luck = 0, Shelf = 4 },
		helpers = { tier = 2 },
		plot = 3,
	}
	local data = GameLogic.sanitizeData(saved)
	eq(data.rebirths, 3, "rebirths saved")
	eq(GameLogic.helperTier(data), 2, "helper tier saved")
	eq(data.coins, 1234, "coins saved")
	eq(data.speed, 500, "speed saved")

	local bad = GameLogic.sanitizeData({ rebirths = -2, helpers = { tier = 99 } })
	eq(bad.rebirths, 0, "negative rebirths clamped")
	eq(GameLogic.helperTier(bad), 3, "too-high tier clamped")
end)

test("rebirth multiplier for more rebirths and bad input", function()
	eq(GameLogic.rebirthMultiplier({ rebirths = 10 }), 3.5, "10 rebirths = 1 + 0.25 * 10")
	eq(GameLogic.rebirthMultiplier({ rebirths = -5 }), 1.0, "negative rebirths = 1.0")
	eq(GameLogic.rebirthMultiplier(nil), 1.0, "nil data = 1.0")
end)

-- ===== 8. MovementMath: sprint, slide, dodge, wall run and camera =====
local MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))

test("movement: DoubleTapWindow is 0.28 s", function()
	eq(MovementMath.DoubleTapWindow, 0.28, "DoubleTapWindow")
end)

test("movement: sprintSpeed multiplies the base walk speed", function()
	eq(MovementMath.SprintMultiplier, 1.5, "SprintMultiplier")
	eq(MovementMath.sprintSpeed(16), 24, "WalkSpeed 16 while sprinting")
	eq(MovementMath.sprintSpeed(8), 12, "carry-slow speed while sprinting")
end)

test("movement: slow mode changes no walk speed", function()
	eq(MovementMath.SlowModeMultiplier, nil, "no slow-mode speed multiplier")
	eq(MovementMath.slowModeSpeed(16, false), 16, "toggle off keeps base speed")
	eq(MovementMath.slowModeSpeed(16, true), 16, "toggle on keeps base speed")
	eq(MovementMath.slowModeSpeed(12.8, true), 12.8, "carry-slow speed stays the same")
	eq(MovementMath.slowModeSpeed(24, true), 24, "sprint speed stays the same")
	eq(MovementMath.slowModeSpeed(0, true), 0, "zero base stays zero")
	eq(MovementMath.slowModeSpeed(nil, true), 0, "nil base gives 0")
end)

test("movement: double-tap W within window is accepted", function()
	check(MovementMath.canDoubleTap(10, 10.1), "tap 0.1 s later")
	check(MovementMath.canDoubleTap(10, 10 + MovementMath.DoubleTapWindow), "tap at the window edge")
end)

test("movement: double-tap W outside window or missing is rejected", function()
	check(not MovementMath.canDoubleTap(10, 10.3), "tap 0.3 s later")
	check(not MovementMath.canDoubleTap(nil, 10), "no first tap")
	check(not MovementMath.canDoubleTap(10, 9.0), "clock before first tap")
end)

test("movement: nextSprintState toggles on at double tap", function()
	local on, clear = MovementMath.nextSprintState(false, 10, 10.1)
	eq(on, true, "toggled sprint")
	eq(clear, true, "tap memory cleared")
end)

test("movement: nextSprintState toggles off on another W press", function()
	local on, clear = MovementMath.nextSprintState(true, 10, 10.1)
	eq(on, false, "toggled sprint")
	eq(clear, true, "tap memory cleared")
end)

test("movement: first W press only remembers the tap", function()
	local on, clear = MovementMath.nextSprintState(false, nil, 10)
	eq(on, false, "toggled sprint")
	eq(clear, false, "tap memory kept")
end)

-- Dual-state pins: pending 0.87.0 movement or the V81 QC stage 1+2 profile, each as one exact set.
local QC_NEW = MovementMath.DodgeDistance == 60

test("movement: slide speed, duration and cooldown", function()
	check(MovementMath.SlideSpeed > MovementMath.BaseWalkSpeed, "slide is faster than walking")
	eq(MovementMath.SlideDuration, if QC_NEW then 0.6 else 0.55, "SlideDuration")
	eq(MovementMath.SlideCooldown, if QC_NEW then 0.5 else 0.6, "SlideCooldown")
	check(MovementMath.slideReady(1.6, 1.6), "ready at cooldown end")
	check(not MovementMath.slideReady(1.6, 1.5), "not ready before cooldown end")
	eq(MovementMath.slideCooldownEnd(2), if QC_NEW then 2.5 else 2.6, "slideCooldownEnd")
end)

test("movement: dash distance is 45 to 55 studs (or 60 after V81 QC)", function()
	if QC_NEW then
		eq(MovementMath.DodgeDistance, 60, "DodgeDistance (V81 QC)")
		return
	end
	check(MovementMath.DodgeDistance >= 45 and MovementMath.DodgeDistance <= 55, "distance in range")
	eq(MovementMath.DodgeDistance, 50, "DodgeDistance")
end)

test("movement: dash takes 0.50 s (0.60 s after V81 QC) and averages 100 studs/s", function()
	eq(MovementMath.DodgeDuration, if QC_NEW then 0.6 else 0.5, "DodgeDuration")
	eq(MovementMath.dodgeSpeed(), 100, "DodgeDistance / DodgeDuration")
	eq(MovementMath.dodgeEndTime(5), if QC_NEW then 5.6 else 5.5, "dodgeEndTime")
end)

test("movement: dodge cooldown is 1.2 s (1.35 s after V81 QC)", function()
	local cooldown = if QC_NEW then 1.35 else 1.2
	eq(MovementMath.DodgeCooldown, cooldown, "DodgeCooldown")
	check(MovementMath.dodgeReady(cooldown, cooldown), "ready at cooldown end")
	check(not MovementMath.dodgeReady(cooldown, cooldown - 0.01), "not ready before cooldown end")
	eq(MovementMath.dodgeCooldownEnd(3), 3 + cooldown, "dodgeCooldownEnd")
end)

test("movement: dash i-frames last 0.3 s", function()
	eq(MovementMath.DodgeIFrames, 0.3, "DodgeIFrames")
	check(MovementMath.isDodgeInvulnerable(100, 100), "at dodge start")
	check(MovementMath.isDodgeInvulnerable(100, 100.15), "middle of dodge")
	check(MovementMath.isDodgeInvulnerable(100, 100 + MovementMath.DodgeIFrames), "at the i-frame edge")
	check(not MovementMath.isDodgeInvulnerable(100, 100.31), "after i-frames end")
	check(not MovementMath.isDodgeInvulnerable(nil, 100), "no dodge started")
	check(not MovementMath.isDodgeInvulnerable(100, 99.9), "before dodge start")
end)

test("movement: guardian 3.5 stud catch works without i-frames", function()
	check(MovementMath.canGuardianCatch(0, 3.5, false), "on top of the guardian")
	check(MovementMath.canGuardianCatch(3.0, 3.5, false), "3.0 studs")
	check(MovementMath.canGuardianCatch(3.5, 3.5, false), "exactly at the catch range")
	check(not MovementMath.canGuardianCatch(3.51, 3.5, false), "just outside the catch range")
end)

test("movement: guardian catch never grabs during dash i-frames", function()
	local dodgeStart = 50
	local duringDash = MovementMath.isDodgeInvulnerable(dodgeStart, dodgeStart + 0.1)
	check(duringDash, "i-frames are active")
	check(not MovementMath.canGuardianCatch(0, 3.5, duringDash), "0 studs during dash")
	check(not MovementMath.canGuardianCatch(2.0, 3.5, duringDash), "2 studs during dash")
	check(not MovementMath.canGuardianCatch(3.5, 3.5, duringDash), "3.5 studs during dash")
	local afterDash = MovementMath.isDodgeInvulnerable(dodgeStart, dodgeStart + 0.35)
	check(MovementMath.canGuardianCatch(3.0, 3.5, afterDash), "catch works again after dash")
end)

test("movement: coyote time is 0.12 s", function()
	eq(MovementMath.CoyoteTime, 0.12, "CoyoteTime")
	check(MovementMath.coyoteAvailable(4, 4.0), "right after leaving the ground")
	check(MovementMath.coyoteAvailable(4, 4.12), "at the coyote edge")
	check(not MovementMath.coyoteAvailable(4, 4.13), "coyote expired")
	check(not MovementMath.coyoteAvailable(nil, 4), "no ground time")
end)

test("movement: double jump gives one air jump", function()
	eq(MovementMath.MaxAirJumps, 1, "MaxAirJumps")
	check(MovementMath.DoubleJumpPower > 0, "double jump power")
	eq(MovementMath.airJumpsLeft(0), 1, "before use")
	eq(MovementMath.airJumpsLeft(1), 0, "after one air jump")
	eq(MovementMath.airJumpsLeft(5), 0, "never negative")
end)

test("movement: wall run starts only when moving into the wall", function()
	check(MovementMath.canStartWallRun(-0.5), "moving into wall")
	check(MovementMath.canStartWallRun(-MovementMath.WallRunMinDot), "at the minimum dot")
	check(not MovementMath.canStartWallRun(-0.2), "too shallow")
	check(not MovementMath.canStartWallRun(0.5), "moving away from wall")
end)

test("movement: wall run stops on time, wall loss or input release", function()
	check(MovementMath.wallRunActive(0.3, true, false), "running")
	check(MovementMath.wallRunActive(MovementMath.WallRunMaxTime, true, false), "at max time")
	check(not MovementMath.wallRunActive(MovementMath.WallRunMaxTime + 0.01, true, false), "time up")
	check(not MovementMath.wallRunActive(0.3, false, false), "wall lost")
	check(not MovementMath.wallRunActive(0.3, true, true), "input released")
end)

test("movement: wall run and wall jump numbers", function()
	check(MovementMath.WallRunSpeed > MovementMath.BaseWalkSpeed, "wall run is faster than walking")
	check(MovementMath.WallJumpPower > 0, "wall jump power")
	check(MovementMath.WallJumpPush > 0, "wall jump push away from the wall")
	check(MovementMath.WallRunCooldown > 0, "wall run cooldown")
end)

test("movement: FOV widens for sprint, slide, dodge and wall run", function()
	eq(MovementMath.fovTarget("normal"), MovementMath.BaseFOV, "normal FOV")
	eq(MovementMath.fovTarget("sprint"), MovementMath.SprintFOV, "sprint FOV")
	eq(MovementMath.fovTarget("slide"), MovementMath.SlideFOV, "slide FOV")
	eq(MovementMath.fovTarget("dodge"), MovementMath.DodgeFOV, "dodge FOV")
	eq(MovementMath.fovTarget("wallrun"), MovementMath.WallRunFOV, "wall run FOV")
	check(MovementMath.SprintFOV > MovementMath.BaseFOV, "sprint widens FOV")
	local step = MovementMath.approachFov(MovementMath.BaseFOV, MovementMath.SprintFOV, 0.016)
	check(step > MovementMath.BaseFOV and step < MovementMath.SprintFOV, "FOV moves toward the target")
end)

test("movement: landing dip is positive and short", function()
	check(MovementMath.LandingDip > 0, "LandingDip")
	check(MovementMath.LandingDipTime > 0 and MovementMath.LandingDipTime < 0.5, "LandingDipTime")
end)

test("movement: touch controls show on touch devices only", function()
	check(MovementMath.useTouchControls(true, false), "phone: touch only")
	check(not MovementMath.useTouchControls(true, true), "touch laptop with keyboard")
	check(not MovementMath.useTouchControls(false, true), "PC: keyboard and mouse")
	check(not MovementMath.useTouchControls(false, false), "no touch input")
	check(not MovementMath.useTouchControls(nil, nil), "missing input types")
end)

test("movement: keyboard binds (Ctrl/C slide, Q dodge, Shift/W sprint)", function()
	check(MovementMath.isSlideKey("LeftControl"), "Left Ctrl slides")
	check(MovementMath.isSlideKey("C"), "C slides")
	check(not MovementMath.isSlideKey("Q"), "Q is not slide")
	check(MovementMath.isDodgeKey("Q"), "Q dodges")
	check(not MovementMath.isDodgeKey("C"), "C is not dodge")
	check(MovementMath.isSprintHoldKey("LeftShift"), "Left Shift holds sprint")
	check(MovementMath.isSprintHoldKey("RightShift"), "Right Shift holds sprint")
	eq(MovementMath.SprintToggleKey, "W", "W double-tap toggles sprint")
end)

test("movement: touch GUI has SPRINT, SLIDE, DODGE and no JUMP", function()
	local names = {}
	for _, name in ipairs(MovementMath.TouchButtons) do
		names[name] = true
	end
	eq(#MovementMath.TouchButtons, 3, "button count")
	check(names.SprintButton, "SPRINT button")
	check(names.SlideButton, "SLIDE button")
	check(names.DodgeButton, "DODGE button")
	for _, removed in ipairs(MovementMath.RemovedButtons) do
		check(removed == "JumpButton" or removed == "Jump", "removed list only names the jump button")
	end
	local hasJump = false
	for _, name in ipairs(MovementMath.TouchButtons) do
		if string.find(string.lower(name), "jump", 1, true) then
			hasJump = true
		end
	end
	check(not hasJump, "no JUMP button in the touch GUI")
end)

-- ===== 9. HatchMath: steal pull, incubation timing, rarity odds, plot bounds =====
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))

test("hatch: pull key is E and holding 2.0 s fills the ring", function()
	eq(HatchMath.PullKey, "E", "PullKey")
	check(HatchMath.isStealKey("E"), "E steals")
	check(not HatchMath.isStealKey("F"), "F does not steal")
	eq(HatchMath.PullSeconds, 2.0, "PullSeconds (0.113.0 Steal stage 2)")
	local p = 0
	for _ = 1, 20 do
		p = HatchMath.advancePull(p, 0.1, true)
	end
	eq(p, 1, "2.0 s of holding fills the ring")
	check(HatchMath.isPullComplete(p), "ring complete")
end)

test("hatch: pull progress clamps at 0 and 1", function()
	eq(HatchMath.advancePull(0, 10, false), 0, "never negative")
	eq(HatchMath.advancePull(0.9, 10, true), 1, "never over 1")
	eq(HatchMath.advancePull(1, 0.1, true), 1, "stays at 1")
	eq(HatchMath.advancePull(0.01, 1, false), 0, "drain clamps at 0")
	eq(HatchMath.advancePull(0, 0, true), 0, "zero dt")
end)

test("hatch: letting go drains the ring back in 2 s", function()
	eq(HatchMath.DrainPerSecond, 0.5, "DrainPerSecond")
	eq(HatchMath.advancePull(1, 1, false), 0.5, "half drained after 1 s")
	eq(HatchMath.advancePull(1, 2, false), 0, "fully drained after 2 s")
	local p = HatchMath.advancePull(0.6, 0.2, true) -- +0.1
	p = HatchMath.advancePull(p, 0.2, false) -- -0.1
	eq(p, 0.6, "hold then release")
end)

test("hatch: pull completes only at progress 1", function()
	check(not HatchMath.isPullComplete(0.99), "0.99 is not complete")
	check(HatchMath.isPullComplete(1), "1 is complete")
	check(not HatchMath.isPullComplete(nil), "nil is not complete")
end)

test("hatch: pull range is 7 studs and distance is 2D", function()
	eq(HatchMath.PullRange, 7, "PullRange")
	eq(HatchMath.distance2D(0, 0, 3, 4), 5, "3-4-5")
	check(HatchMath.isNearBuriedCard(0, 0, 5, 4), "within range")
	check(HatchMath.isNearBuriedCard(7, 0, 0, 0), "exactly at range")
	check(not HatchMath.isNearBuriedCard(7.01, 0, 0, 0), "outside range")
end)

test("hatch: incubation lasts 4 s with a 2.4 s rip start", function()
	eq(HatchMath.IncubateSeconds, 4, "IncubateSeconds (0.113.0 Steal stage 2)")
	eq(HatchMath.RipStartSeconds, 2.4, "RipStartSeconds")
	local t0 = 1000
	eq(HatchMath.incubationProgress(t0, t0), 0, "start progress")
	eq(HatchMath.incubationProgress(t0, t0 + 2), 0.5, "half way")
	eq(HatchMath.incubationProgress(t0, t0 + 4), 1, "done")
	eq(HatchMath.incubationProgress(t0, t0 + 40), 1, "clamped after 4 s")
	eq(HatchMath.incubationProgress(t0, t0 - 5), 0, "clamped before start")
	eq(HatchMath.secondsLeft(t0, t0 + 2), 2, "2 s left")
	eq(HatchMath.timeUntilDone(t0, t0 + 2), 2, "2 s until done")
	eq(HatchMath.timeUntilDone(t0, t0 + 5), 0, "no negative time left")
	check(not HatchMath.isHatchDone(t0, t0 + 3.99), "not done at 3.99")
	check(HatchMath.isHatchDone(t0, t0 + 4), "done at 4")
end)

test("hatch: countdown text counts 4 to 00 and warns at 2 s", function()
	local t0 = 500
	eq(HatchMath.countdownSeconds(t0, t0), 4, "4 at start")
	eq(HatchMath.countdownSeconds(t0, t0 + 0.2), 4, "4 at 0.2 s")
	eq(HatchMath.countdownSeconds(t0, t0 + 1), 3, "3 at 1 s")
	eq(HatchMath.countdownSeconds(t0, t0 + 3.5), 1, "1 at 3.5 s")
	eq(HatchMath.countdownSeconds(t0, t0 + 4), 0, "0 at 4 s")
	eq(HatchMath.formatCountdown(30), "30", "text 30")
	eq(HatchMath.formatCountdown(5), "05", "text 05")
	eq(HatchMath.formatCountdown(0), "00", "text 00")
	check(not HatchMath.isWarning(3), "3 s left is safe")
	check(HatchMath.isWarning(2), "2 s left warns")
	check(HatchMath.isWarning(1), "1 s left warns")
end)

test("hatch: rip crops 118 pixels over the last 1.6 s", function()
	local t0 = 200
	eq(HatchMath.RipPixels, 118, "RipPixels")
	check(not HatchMath.isRipping(t0, t0 + 2.39), "not ripping before 2.4")
	check(HatchMath.isRipping(t0, t0 + 2.4), "ripping at 2.4")
	eq(HatchMath.ripProgress(t0, t0 + 2.4), 0, "rip starts at 0")
	eq(HatchMath.ripProgress(t0, t0 + 4), 1, "rip ends at 1")
	check(math.abs(HatchMath.ripProgress(t0, t0 + 3.2) - 0.5) < 1e-9, "half rip at 3.2 s")
	eq(HatchMath.cropPixels(0), 0, "no crop")
	eq(HatchMath.cropPixels(0.5), 59, "half crop")
	eq(HatchMath.cropPixels(1), 118, "full crop")
	eq(HatchMath.CardWidth, 512, "card width")
	eq(HatchMath.CardHeight, 720, "card height")
	eq(HatchMath.WarnSeconds, 2, "WarnSeconds")
end)

test("hatch: glow, cracks and smoothstep ramps", function()
	eq(HatchMath.glowIntensity(0), 0, "glow at start")
	eq(HatchMath.glowIntensity(1), 1, "glow at end")
	check(HatchMath.glowIntensity(0.5) > 0 and HatchMath.glowIntensity(0.5) < 1, "glow mid")
	eq(HatchMath.crackAlpha(0.5), 0, "no cracks before 52%")
	eq(HatchMath.crackAlpha(0.95), 1, "full cracks after 92%")
	check(HatchMath.crackAlpha(0.7) > 0 and HatchMath.crackAlpha(0.7) < 1, "cracks mid")
	eq(HatchMath.smoothstep(0, 1, 0.5), 0.5, "smoothstep midpoint")
	eq(HatchMath.smoothstep(0, 1, -1), 0, "smoothstep clamp low")
	eq(HatchMath.smoothstep(0, 1, 2), 1, "smoothstep clamp high")
end)

test("hatch: rarity roll follows pack p1 odds", function()
	local odds = CardData.packs[1].odds
	-- 0.70.0 p1 odds: 66.5 / 25 / 6 / 1.5 / 1.0 (docs/PACING_V70.md).
	eq(odds.Common, 66.5, "p1 Common odds")
	eq(HatchMath.rollRarity(odds, 0), "Common", "first common")
	eq(HatchMath.rollRarity(odds, 0.5), "Common", "middle common")
	eq(HatchMath.rollRarity(odds, 0.664), "Common", "end common")
	eq(HatchMath.rollRarity(odds, 0.666), "Rare", "start rare")
	eq(HatchMath.rollRarity(odds, 0.914), "Rare", "end rare")
	eq(HatchMath.rollRarity(odds, 0.916), "Epic", "start epic")
	eq(HatchMath.rollRarity(odds, 0.974), "Epic", "end epic")
	eq(HatchMath.rollRarity(odds, 0.976), "Legendary", "start legendary")
	eq(HatchMath.rollRarity(odds, 0.995), "Mythic", "mythic")
	eq(HatchMath.rollRarity(odds, 0.99999), "Mythic", "last value")
end)

test("hatch: rarity roll works for every pack and p6 never rolls Common", function()
	for _, pack in ipairs(CardData.packs) do
		local seen = {}
		for i = 0, 1999 do
			local r = HatchMath.rollRarity(pack.odds, (i + 0.5) / 2000)
			check(r ~= nil, "rarity for " .. pack.id)
			seen[r] = (seen[r] or 0) + 1
		end
		if pack.id == "p6" then
			check(seen.Common == nil, "p6 never rolls Common")
			check(seen.Rare and seen.Rare > 0, "p6 rolls Rare")
			check(seen.Mythic and seen.Mythic > 0, "p6 rolls Mythic")
		else
			check(seen.Common and seen.Common > 0, pack.id .. " rolls Common")
			check(seen.Mythic and seen.Mythic > 0, pack.id .. " rolls Mythic")
		end
	end
	eq(HatchMath.rollRarity({}, 0.5), nil, "empty odds")
	eq(HatchMath.rollRarity(nil, 0.5), nil, "nil odds")
end)

test("hatch: card backs and tints exist for all rarities", function()
	for _, rarity in ipairs(RARITIES) do
		check(type(HatchMath.cardBackFor(rarity)) == "string", rarity .. " card back")
		check(string.find(HatchMath.cardBackFor(rarity), "rbxassetid://", 1, true) == 1, rarity .. " asset id")
		local tint = HatchMath.tintFor(rarity)
		eq(#tint, 3, rarity .. " tint channels")
	end
	eq(HatchMath.cardBackFor("Unknown"), HatchMath.CardBack.Common, "unknown falls back to Common")
end)

test("hatch: plot bounds keep placement inside the plot", function()
	eq(HatchMath.PlotHalfExtent, 16, "PlotHalfExtent")
	local cx, cz = -200, 705
	check(HatchMath.isInPlot(cx, cz, cx + 16, cz - 16), "corner inside")
	check(not HatchMath.isInPlot(cx, cz, cx + 16.1, cz), "outside")
	local x, z = HatchMath.clampToPlot(cx, cz, cx + 50, cz - 50)
	eq(x, cx + 16, "clamped x")
	eq(z, cz - 16, "clamped z")
	x, z = HatchMath.clampToPlot(cx, cz, cx - 3, cz + 4)
	eq(x, cx - 3, "inside x unchanged")
	eq(z, cz + 4, "inside z unchanged")
	local dx, dz = HatchMath.clampOffsetToPlot(25, -30)
	eq(dx, 16, "offset x clamped")
	eq(dz, -16, "offset z clamped")
end)

test("hatch: wander targets and steps keep units inside the plot", function()
	local cx, cz = -152, 705
	eq(select(1, HatchMath.wanderTarget(cx, cz, 0, 0)), cx - 16, "r=0 gives min x")
	eq(select(2, HatchMath.wanderTarget(cx, cz, 1, 1)), cz + 16, "r=1 gives max z")
	eq(select(1, HatchMath.wanderTarget(cx, cz, 0.5, 0.5)), cx, "r=0.5 gives center")
	for i = 0, 20 do
		local x, z = HatchMath.wanderTarget(cx, cz, i / 20, 1 - i / 20)
		check(HatchMath.isInPlot(cx, cz, x, z), "wander target inside plot")
	end
	local x, z, arrived = HatchMath.stepToward(0, 0, 3, 4, 1)
	eq(x, 0.6, "step x")
	eq(z, 0.8, "step z")
	check(not arrived, "not arrived yet")
	x, z, arrived = HatchMath.stepToward(0, 0, 3, 4, 10)
	eq(x, 3, "arrived x")
	eq(z, 4, "arrived z")
	check(arrived, "arrived")
	eq(HatchMath.walkSpeedForDistance(3), HatchMath.UnitWalkSpeed, "near target walks")
	eq(HatchMath.walkSpeedForDistance(15), HatchMath.UnitRunSpeed, "far target runs")
	check(HatchMath.UnitRunSpeed > HatchMath.UnitWalkSpeed, "run is faster")
end)

-- ===== 10. Hatched units: income with rank and rebirth multipliers, saved data =====

test("units: income per rarity at rank 1 = 1 / 1.5 / 3 / 7 / 15", function()
	eq(GameLogic.unitIncomeFor({ cardId = "p1-01", rank = 1 }), 3, "free pack p1-01 unit pays FirstPackHatch.Income 3")
	eq(GameLogic.unitIncomeFor({ cardId = "p1-04", rank = 1 }), 1.5, "Rare unit")
	eq(GameLogic.unitIncomeFor({ cardId = "p1-06", rank = 1 }), 3, "Epic unit")
	eq(GameLogic.unitIncomeFor({ cardId = "p1-08", rank = 1 }), 7, "Legendary unit")
	eq(GameLogic.unitIncomeFor({ cardId = "p1-09", rank = 1 }), 15, "Mythic unit")
	eq(GameLogic.unitIncomeFor({ cardId = "nope", rank = 1 }), 0, "unknown card")
	eq(GameLogic.unitIncomeFor(nil), 0, "nil unit")
end)

test("units: income = card income x rank multiplier", function()
	for rank, mult in ipairs(EXPECTED_RANK_MULTIPLIERS) do
		eq(GameLogic.unitIncomeFor({ cardId = "p6-09", rank = rank }), 15 * mult, "Mythic unit rank " .. rank)
		eq(GameLogic.unitIncomeFor({ cardId = "p1-06", rank = rank }), 3 * mult, "Epic unit rank " .. rank)
	end
	eq(GameLogic.unitIncomeFor({ cardId = "p1-09", rank = 99 }), 15 * 2.1, "rank clamped at 5")
	eq(GameLogic.unitIncomeFor({ cardId = "p1-09", rank = 0 }), 15, "rank 0 treated as 1")
end)

test("units: income = card income x rank multiplier x rebirth multiplier", function()
	local data = {
		units = { { cardId = "p1-09", rank = 1 } },
		rebirths = 2,
		cards = {},
		upgrades = {},
		helpers = { tier = 0 },
	}
	eq(GameLogic.unitIncomePerSecond(data), 15 * 1.03 * 1.5, "Mythic unit, 2 rebirths, 1 unit = Crew x1.03")
	local data2 = {
		units = { { cardId = "p1-06", rank = 3 }, { cardId = "p1-04", rank = 2 } },
		rebirths = 1,
		cards = {},
		upgrades = {},
		helpers = { tier = 0 },
	}
	-- (3 * 1.45 + 1.5 * 1.2) * 1.06 * 1.25 = (4.35 + 1.8) * 1.06 * 1.25 = 8.14875
	eq(GameLogic.unitIncomePerSecond(data2), 8.14875, "Epic rank 3 + Rare rank 2, 1 rebirth, 2 units = Crew x1.06")
end)

test("units: incomePerSecond adds unit income and keeps card, Shelf and helper math", function()
	local data = {
		cards = { ["p1-09"] = 1 },
		units = { { cardId = "p1-06", rank = 1 }, { cardId = "p1-06", rank = 1 } },
		upgrades = { Shelf = 1 },
		rebirths = 2,
		helpers = { tier = 2 },
	}
	-- cards: 15 * 1.12 = 16.8; units: 3 + 3 = 6; Crew x1.06; rebirth x1.5; helper: 10 flat
	-- (16.8 + 6) * 1.06 * 1.5 = 36.252
	eq(GameLogic.incomePerSecond(data), 36.252 + 10, "cards + units with Crew, rebirth and helper")
	local noUnits = { cards = { ["p1-09"] = 1 }, upgrades = { Shelf = 1 }, rebirths = 2, helpers = { tier = 2 } }
	eq(GameLogic.incomePerSecond(noUnits), 25.2 + 10, "no units unchanged")
	eq(GameLogic.unitIncomePerSecond(noUnits), 0, "no units = 0 unit income")
	eq(GameLogic.unitIncomePerSecond(nil), 0, "nil data = 0")
end)

test("units: rank after hatch goes 1 -> 2 -> ... -> 5 and stops", function()
	eq(GameLogic.unitRankAfterHatch(nil), 1, "first copy rank 1")
	eq(GameLogic.unitRankAfterHatch(0), 1, "no copy rank 1")
	eq(GameLogic.unitRankAfterHatch(1), 2, "second copy rank 2")
	eq(GameLogic.unitRankAfterHatch(3), 4, "fourth copy rank 4")
	eq(GameLogic.unitRankAfterHatch(4), 5, "fifth copy rank 5")
	eq(GameLogic.unitRankAfterHatch(5), 5, "cap at 5")
	eq(GameLogic.MaxUnits, 200, "unit save cap")
end)

test("units: sanitizeData keeps hatched units, clamps bad values and keeps their income", function()
	local saved = {
		units = {
			{ cardId = "p1-09", rarity = "Mythic", rank = 2, dx = 4.5, dz = -3 },
			{ cardId = "p2-06", rank = 99, dx = 500, dz = -500 },
			{ cardId = "missing", rank = 1 },
			"junk",
			{ cardId = "p1-01", rank = -4, dx = "x" },
		},
	}
	local data = GameLogic.sanitizeData(saved)
	eq(#data.units, 3, "3 valid units kept")
	eq(data.units[1].cardId, "p1-09", "unit 1 card")
	eq(data.units[1].rarity, "Mythic", "rarity from CardData")
	eq(data.units[1].rank, 2, "rank kept")
	eq(data.units[1].dx, 4.5, "dx kept")
	eq(data.units[1].dz, -3, "dz kept")
	eq(data.units[2].rank, 5, "rank clamped to 5")
	eq(data.units[2].dx, 16, "dx clamped to plot")
	eq(data.units[2].dz, -16, "dz clamped to plot")
	eq(data.units[3].rank, 1, "negative rank becomes 1")
	eq(data.units[3].dx, 0, "bad dx becomes 0")
	-- saved units keep paying after join: (15 * 1.2 + 3 * 2.1 + 3) * Crew 1.09 = 27.3 * 1.09
	eq(GameLogic.incomePerSecond(data), (15 * 1.2 + 3 * 2.1 + 3) * 1.09, "saved units pay after load with Crew")
	local empty = GameLogic.sanitizeData({})
	eq(#empty.units, 0, "no saved units = empty list")
	eq(GameLogic.unitIncomePerSecond(empty), 0, "no unit income")
end)

-- ===== Plot treadmill and UNITS panel =====
test("treadmill: cost curve rises and stops at max level", function()
	local expected = { 70, 100, 140, 190, 270, 400 }
	for level = 0, 5 do
		eq(GameLogic.treadmillCost(level), expected[level + 1], "cost from level " .. level)
	end
	local prev = 0
	for level = 0, GameConfig.Treadmill.MaxLevel - 1 do
		local cost = GameLogic.treadmillCost(level)
		eq(cost ~= nil and cost > prev, true, "cost must keep rising at level " .. level)
		prev = cost or prev
	end
	eq(GameLogic.treadmillCost(GameConfig.Treadmill.MaxLevel), nil, "no cost at max level")
	eq(GameLogic.treadmillCost(GameConfig.Treadmill.MaxLevel + 5), nil, "no cost past max level")
	eq(GameLogic.treadmillCost(24), 120 + 50 * 625, "level 24 cost")
	eq(GameLogic.treadmillCost(nil), 70, "bad level falls back to level 0")
	-- Coins to reach the 500 Speed gate (level 7): 70+100+140+190+270+400+620 (0.113.0 early costs)
	local coinsToLevel6 = 70 + 100 + 140 + 190 + 270 + 400
	eq(coinsToLevel6, 1170, "coins to level 6")
	eq(coinsToLevel6 + GameLogic.treadmillCost(6), 1790, "coins to level 7 (500 gate)")
end)

test("treadmill: Speed gain per level rises and clears the 500 Speed gate", function()
	local gains = { 31, 44, 59, 76, 95, 116, 139 }
	for level = 1, 7 do
		eq(GameLogic.treadmillSpeedGain(level), gains[level], "gain at level " .. level)
	end
	local prev = 0
	for level = 1, GameConfig.Treadmill.MaxLevel do
		local gain = GameLogic.treadmillSpeedGain(level)
		eq(gain > prev, true, "gain must keep rising at level " .. level)
		prev = gain
	end
	eq(GameLogic.treadmillSpeedGain(0), 0, "level 0 adds no Speed")
	eq(GameLogic.treadmillSpeedAtLevel(0), 0, "start Speed 0")
	eq(GameLogic.treadmillSpeedAtLevel(1), 31, "after level 1")
	eq(GameLogic.treadmillSpeedAtLevel(2), 75, "after level 2")
	eq(GameLogic.treadmillSpeedAtLevel(3), 134, "after level 3 (100 gate)")
	eq(GameLogic.treadmillSpeedAtLevel(4), 210, "after level 4 (200 gate)")
	eq(GameLogic.treadmillSpeedAtLevel(5), 305, "after level 5 (300 gate)")
	eq(GameLogic.treadmillSpeedAtLevel(6), 421, "after level 6 (400 gate)")
	eq(GameLogic.treadmillSpeedAtLevel(7), 560, "after level 7 (500 gate)")
	eq(GameLogic.treadmillSpeedAtLevel(10), 1135, "after level 10 (rebirth 1000)")
	eq(GameLogic.treadmillSpeedAtLevel(GameConfig.Treadmill.MaxLevel) >= 1000, true, "max level clears the rebirth requirement")
end)

test("treadmill: training rate combines base, Treadmill upgrade and treadmill level", function()
	local fresh = GameLogic.sanitizeData({})
	eq(fresh.treadmillLevel, 0, "new player treadmill level 0")
	eq(GameLogic.speedPerSecond(fresh), 0.8, "base 0.8 Speed/s")
	eq(GameLogic.treadmillTrainGain(fresh), 2.4, "3 s bar pays 2.4 Speed")
	local trained = { treadmillLevel = 4, upgrades = { Treadmill = 3 } }
	eq(GameLogic.treadmillLevel(trained), 4, "level read")
	eq(GameLogic.speedPerSecond(trained), 0.8 + 0.10 * 3 + 0.06 * 4, "0.8 + 0.30 upgrade + 0.24 level")
	eq(GameLogic.treadmillTrainGain(trained), 3 * (0.8 + 0.30 + 0.24), "3 s bar pays 4.02 Speed")
	eq(GameLogic.speedPerSecond({ treadmillLevel = 999, upgrades = { Treadmill = 25 } }), 0.8 + 2.5 + 2.1, "levels capped at 35, max 5.4 Speed/s")
	eq(GameLogic.isTreadmillKey("E"), true, "E trains")
	eq(GameLogic.isTreadmillKey("F"), false, "F does not train")
	eq(GameLogic.onTreadmillDeck(0, 0, 16.75, 16.7), true, "on deck")
	eq(GameLogic.onTreadmillDeck(2.8, -4.8, 16.75, 16.7), true, "deck corner")
	eq(GameLogic.onTreadmillDeck(3.0, 0, 16.75, 16.7), false, "too far left/right")
	eq(GameLogic.onTreadmillDeck(0, 5.0, 16.75, 16.7), false, "too far front/back")
	eq(GameLogic.onTreadmillDeck(0, 0, 15.4, 16.7), false, "below deck")
	eq(GameLogic.onTreadmillDeck(0, 0, 22.8, 16.7), false, "above deck")
end)

test("treadmill: look improves with level", function()
	local l0 = GameLogic.treadmillLook(0)
	local l5 = GameLogic.treadmillLook(5)
	local l10 = GameLogic.treadmillLook(10)
	local l25 = GameLogic.treadmillLook(25)
	eq(l0.beltSpeed < l5.beltSpeed and l5.beltSpeed < l10.beltSpeed, true, "belt gets faster")
	eq(l0.glow, 0, "no glow at level 0")
	eq(l10.glow, 1, "full glow at level 10")
	eq(l5.glow > l0.glow and l5.glow < l10.glow, true, "glow ramps")
	eq(l10.stripTransparency < l5.stripTransparency and l5.stripTransparency < l0.stripTransparency, true, "strips get brighter")
	eq(l0.speedLines, 0, "no speed lines at level 0")
	eq(l5.speedLines > 0, true, "speed lines at level 5")
	eq(l10.speedLines, 6, "max 6 speed lines")
	eq(l25.speedLines, 6, "speed lines capped")
	eq(l25.beltSpeed > l10.beltSpeed, true, "belt still faster past glow cap")
	eq(l10.stripColor.r > l0.stripColor.r, true, "strip colour warms toward white")
end)

test("units: sell value is 25% of hatch value per rarity", function()
	eq(GameLogic.cardValue({ income = 3 }), 120, "Epic hatch value 3 * 40")
	eq(GameLogic.unitSellValue({ cardId = "p1-01" }), 10, "Common sell 10")
	eq(GameLogic.unitSellValue({ cardId = "p1-04" }), 15, "Rare sell 15")
	eq(GameLogic.unitSellValue({ cardId = "p1-06" }), 30, "Epic sell 30")
	eq(GameLogic.unitSellValue({ cardId = "p1-08" }), 70, "Legendary sell 70")
	eq(GameLogic.unitSellValue({ cardId = "p1-09" }), 150, "Mythic sell 150")
	eq(GameLogic.unitSellValue({ cardId = "nope" }), 0, "unknown card sells for 0")
	eq(GameLogic.unitSellValue(nil), 0, "nil unit sells for 0")
	eq(GameLogic.unitSellValue({ cardId = "p1-09", rank = 5 }), 150, "sell value does not depend on rank")
	eq(GameConfig.UnitSellPercent, 0.25, "sell percent")
end)

test("units: only duplicates can be sold, never the last copy", function()
	local units = {
		{ uid = 1, cardId = "p1-06", rank = 2 },
		{ uid = 2, cardId = "p1-06", rank = 2 },
		{ uid = 3, cardId = "p1-09", rank = 1 },
	}
	eq(GameLogic.unitCardCount(units, "p1-06"), 2, "two copies")
	eq(GameLogic.unitCardCount(units, "p1-09"), 1, "one copy")
	eq(GameLogic.canSellUnit(units, 1), true, "duplicate sellable")
	eq(GameLogic.canSellUnit(units, 2), true, "second duplicate sellable")
	eq(GameLogic.canSellUnit(units, 3), false, "last copy protected")
	eq(GameLogic.findUnitIndex(units, 2), 2, "find by uid")
	eq(GameLogic.findUnitIndex(units, 99), nil, "unknown uid")
	table.remove(units, 1)
	eq(GameLogic.canSellUnit(units, 1), false, "remaining copy is now the last copy")
	eq(GameLogic.canSellUnit(units, 2), false, "mythic still protected")
	eq(GameLogic.canSellUnit(units, 9), false, "missing index")
	eq(GameLogic.canSellUnit(nil, 1), false, "nil units")
end)

test("units: header totals count hidden units and hidden units keep earning", function()
	local data = {
		units = {
			{ uid = 1, cardId = "p1-01", rank = 1, hidden = true },
			{ uid = 2, cardId = "p1-06", rank = 1, hidden = false },
			{ uid = 3, cardId = "p1-09", rank = 2 },
			{ uid = 4, cardId = "p1-06", rank = 2 },
		},
		rebirths = 1,
	}
	local summary = GameLogic.unitSummary(data)
	eq(summary.total, 4, "4 total units")
	eq(summary.shown, 3, "3 shown units")
	eq(summary.hidden, 1, "1 hidden unit")
	-- (3 + 3 + 15 * 1.2 + 3 * 1.2) * Crew 1.12 * 1.25 rebirth = 38.64 (p1-01 pays 3)
	eq(summary.incomePerSecond, (3 + 3 + 18 + 3.6) * 1.12 * 1.25, "total income includes the hidden unit and Crew")
	local sorted = GameLogic.sortedUnits(data.units)
	eq(#sorted, 4, "all units sorted")
	eq(sorted[1].uid, 3, "mythic first")
	eq(sorted[2].uid, 4, "rank 2 epic second")
	eq(sorted[3].uid, 1, "hidden common and rank 1 epic tie at 3, common uid first")
	eq(sorted[4].uid, 2, "rank 1 epic last on tie")
	eq(GameLogic.unitIncomeShown(data, data.units[3]), 15 * 1.2 * 1.12 * 1.25, "card income uses rank, Crew and rebirth")
	eq(GameLogic.unitSummary({}).total, 0, "empty summary")
	eq(GameLogic.unitSummary(nil).incomePerSecond, 0, "nil summary income 0")
end)

test("units: sanitizeData saves treadmill level, unit uids and hidden flags", function()
	local data = GameLogic.sanitizeData({
		treadmillLevel = 7,
		units = {
			{ cardId = "p1-06", rank = 1, hidden = true },
			{ uid = 1, cardId = "p1-06", rank = 2 },
			{ uid = 1, cardId = "p1-09", rank = 1, hidden = "yes" },
		},
	})
	eq(data.treadmillLevel, 7, "treadmill level kept")
	eq(data.units[1].hidden, true, "hidden kept")
	eq(data.units[1].uid, 2, "missing uid assigned after the existing uid")
	eq(data.units[2].uid, 1, "first uid kept")
	eq(data.units[3].uid, 3, "duplicate uid replaced")
	eq(data.units[3].hidden, false, "non-boolean hidden is false")
	eq(data.nextUnitUid, 4, "next uid follows the highest")
	eq(data.units[3].cardId, "p1-09", "card kept")
	eq(GameLogic.sanitizeData({ treadmillLevel = 999 }).treadmillLevel, GameConfig.Treadmill.MaxLevel, "treadmill level capped")
	eq(GameLogic.sanitizeData({ treadmillLevel = -4 }).treadmillLevel, 0, "negative level clamped")
	eq(GameLogic.sanitizeData({ treadmillLevel = "x" }).treadmillLevel, 0, "bad level becomes 0")
	eq(GameLogic.sanitizeData({ nextUnitUid = 50, units = { { uid = 4, cardId = "p1-01" } } }).nextUnitUid, 50, "saved next uid kept")
	eq(GameLogic.sanitizeData({ units = { { cardId = "p1-01" } } }).nextUnitUid, 2, "next uid after first unit")
end)

-- ===== Real unit models: manifest mapping, module fallback and clip selection =====
local UnitCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.UnitCatalog.luau", sandbox({}))
local UnitManifest = loadModule(OUT_DIR .. "ServerStorage.UnitManifest.luau", sandbox({}))

test("unit catalog: all 55 cards map to a real unit model and module", function()
	local seen = {}
	local count = 0
	for _, card in ipairs(CardData.cards) do
		local entry = UnitCatalog.entryFor(UnitManifest, card.id)
		check(entry ~= nil, "no manifest entry for " .. card.id)
		local assetId = UnitCatalog.modelAssetIdFor(UnitManifest, card.id)
		eq(type(assetId), "string", card.id .. " asset id type")
		eq(assetId, tostring(entry.modelAssetId), card.id .. " asset id")
		eq(UnitCatalog.moduleNameFor(UnitManifest, card.id), "Unit_" .. assetId, card.id .. " module name")
		for _, clip in ipairs(UnitCatalog.Clips) do
			eq(type(entry.animations[clip]), "string", card.id .. " " .. clip .. " clip")
		end
		check(not seen[assetId], "duplicate model id " .. assetId)
		seen[assetId] = true
		local moduleSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. UnitCatalog.moduleNameFor(UnitManifest, card.id) .. ".luau")
		check(string.find(moduleSrc, "function Unit.spawn", 1, true) ~= nil, card.id .. " module has spawn")
		check(string.find(moduleSrc, "function Unit.play", 1, true) ~= nil, card.id .. " module has play")
		check(string.find(moduleSrc, "modelAssetId = \"" .. assetId .. "\"", 1, true) ~= nil, card.id .. " module asset id")
		count += 1
	end
	eq(count, 55, "card count")
	eq(count, #CardData.cards, "every card mapped")
	eq(#UnitCatalog.Clips, 3, "three clips")
	-- The primary entries are the standard R15 models; the old custom-rig ids stay as the legacy fallback.
	eq(UnitManifest["p1-01"].rigType, "R15", "p1-01 is an R15 entry")
	eq(UnitManifest["p1-01"].fallback.modelAssetId, "110100635786883", "p1-01 fallback model id")
	eq(UnitCatalog.moduleNameFor(UnitManifest, "p1-09"), "Unit_" .. UnitManifest["p1-09"].modelAssetId, "p1-09 module")
	eq(UnitCatalog.fallbackModuleNameFor(UnitManifest, "p1-09"), "Unit_118918940445755", "p1-09 fallback module")
	eq(UnitCatalog.fallbackModuleNameFor(UnitManifest, "p6-09"), "Unit_92832529664703", "p6-09 fallback module")
	eq(UnitCatalog.fallbackModuleNameFor(UnitManifest, "p6-10"), "Unit_105009350760046", "p6-10 fallback module")
end)

test("unit catalog: card id to model id helpers reject missing or bad entries", function()
	eq(UnitCatalog.moduleNameFor(UnitManifest, "nope-99"), nil, "unknown card")
	eq(UnitCatalog.modelAssetIdFor(UnitManifest, nil), nil, "nil card")
	eq(UnitCatalog.entryFor(nil, "p1-01"), nil, "nil manifest")
	local custom = {
		numId = { modelAssetId = 123, animations = { idle = "1", walk = "2", run = "3" } },
		strId = { modelAssetId = "456", animations = { idle = "1", walk = "2", run = "3" } },
		noModel = { animations = { idle = "1", walk = "2", run = "3" } },
		noClips = { modelAssetId = "789" },
		shortClips = { modelAssetId = "789", animations = { idle = "1", walk = "2" } },
		emptyId = { modelAssetId = "", animations = { idle = "1", walk = "2", run = "3" } },
	}
	eq(UnitCatalog.moduleNameFor(custom, "numId"), "Unit_123", "numeric id to string")
	eq(UnitCatalog.moduleNameFor(custom, "strId"), "Unit_456", "string id")
	eq(UnitCatalog.entryFor(custom, "noModel"), nil, "missing model id")
	eq(UnitCatalog.entryFor(custom, "noClips"), nil, "missing animations")
	eq(UnitCatalog.entryFor(custom, "shortClips"), nil, "missing run clip")
	eq(UnitCatalog.entryFor(custom, "emptyId"), nil, "empty model id")
end)

test("unit catalog: missing or bad module falls back with a clear warning", function()
	local r15Name = UnitCatalog.moduleNameFor(UnitManifest, "p1-09")
	local asked = nil
	local mod, err = UnitCatalog.loadModule(UnitManifest, "p1-09", function(name)
		asked = name
		error("Missing child " .. name)
	end)
	eq(asked, r15Name, "loader asked for the manifest module")
	eq(mod, nil, "failed module is nil")
	check(type(err) == "string" and string.find(err, r15Name, 1, true) ~= nil, "error names the module")
	check(string.find(err, "failed to load", 1, true) ~= nil, "error says failed to load")

	local noPlay, errPlay = UnitCatalog.loadModule(UnitManifest, "p1-01", function()
		return { spawn = function() end }
	end)
	eq(noPlay, nil, "module without play is rejected")
	check(string.find(errPlay, "spawn/play", 1, true) ~= nil, "error says spawn/play missing")

	local noCard, errCard = UnitCatalog.loadModule(UnitManifest, "zone9-01", function()
		error("should not be called")
	end)
	eq(noCard, nil, "unknown card has no module")
	check(string.find(errCard, "zone9-01", 1, true) ~= nil, "error names the card")

	local good = UnitCatalog.loadModule(UnitManifest, "p1-01", function(name)
		return { name = name, spawn = function() end, play = function() end }
	end)
	check(type(good) == "table" and good.name == UnitCatalog.moduleNameFor(UnitManifest, "p1-01"), "valid module loads")
end)

test("unit catalog: clip name selection for idle, walk and run", function()
	eq(UnitCatalog.clipFor("idle", false), "idle", "idle")
	eq(UnitCatalog.clipFor("idle", true), "idle", "idle ignores run flag")
	eq(UnitCatalog.clipFor("walk", false), "walk", "walk")
	eq(UnitCatalog.clipFor("walk", true), "run", "far walk target uses run")
	eq(UnitCatalog.clipFor("run", false), "run", "run state")
	eq(UnitCatalog.clipFor(nil, nil), "idle", "missing state is idle")
	eq(UnitCatalog.clipFor("unknown", true), "idle", "unknown state is idle")
	eq(UnitCatalog.FallbackClip, "idle", "fallback clip")
	eq(table.concat(UnitCatalog.Clips, ","), "idle,walk,run", "clip list")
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
