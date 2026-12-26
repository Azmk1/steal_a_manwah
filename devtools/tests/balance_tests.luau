-- balance_tests.luau: sanity tests for balance/BalanceConfig.lua (the tuning proposal).
-- Loads the pure data table in a sandbox, checks the live GameConfig / CardData / HatchMath /
-- GameServer values now match the Proposed column (applied), then checks the proposal's own sanity.

local fs = require("@lune/fs")
local process = require("@lune/process")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"
local CONFIG_PATH = "../balance/BalanceConfig.lua"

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

local Balance = loadModule(CONFIG_PATH, sandbox({}))
local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b }
		end,
	},
}))
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local GameServerSrc = fs.readFile(OUT_DIR .. "ServerScriptService.GameServer.luau")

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

local RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

-- ===== Flatten the config into leaves =====
local leaves = {}
local function walk(node, path)
	if type(node) ~= "table" then
		return
	end
	if node.Current ~= nil or node.Proposed ~= nil or node.Reason ~= nil then
		table.insert(leaves, { path = path, leaf = node })
		return
	end
	for k, v in pairs(node) do
		local key = if type(k) == "number" then "[" .. tostring(k) .. "]" else "." .. tostring(k)
		walk(v, path .. key)
	end
end
walk(Balance, "Balance")

local function leaf(path)
	local node = Balance
	for part in string.gmatch(path, "[^%.]+") do
		local name, index = string.match(part, "^(%w+)%[(%d+)%]$")
		if name then
			node = node[name][tonumber(index)]
		else
			node = node[part]
		end
		check(type(node) == "table", "missing config path " .. path)
	end
	return node
end

local function cur(path)
	return leaf(path).Current
end

local function prop(path)
	return leaf(path).Proposed
end

-- ===== 1. Shape of the module =====
test("balance: module is pure data with Version 27 and a Name", function()
	eq(type(Balance), "table", "config type")
	eq(Balance.Version, 27, "Version")
	check(type(Balance.Name) == "string" and #Balance.Name > 0, "Name")
	eq(type(Balance.CardIncome), "table", "CardIncome table")
	eq(type(Balance.Helpers), "table", "Helpers table")
	check(#Balance.Helpers == 3, "three helper tiers")
end)

test("balance: the table has no functions and no keys other than Current, Proposed, Reason on leaves", function()
	local seen = 0
	local function scan(node, path)
		if type(node) == "function" then
			error("function found at " .. path)
		end
		if type(node) ~= "table" then
			return
		end
		if node.Current ~= nil or node.Proposed ~= nil or node.Reason ~= nil then
			seen += 1
			check(type(node.Current) == "number", path .. ".Current must be a number")
			check(type(node.Proposed) == "number", path .. ".Proposed must be a number")
			check(type(node.Reason) == "string", path .. ".Reason must be a string")
			for key in pairs(node) do
				local okKey = key == "Current" or key == "Proposed" or key == "Reason" or key == "Rank" or key == "Zone"
				check(okKey, "unexpected key " .. tostring(key) .. " at " .. path)
			end
			return
		end
		for k, v in pairs(node) do
			scan(v, path .. "." .. tostring(k))
		end
	end
	scan(Balance, "Balance")
	eq(seen, 64, "value leaf count")
end)

test("balance: every leaf has a short non-empty reason", function()
	for _, entry in ipairs(leaves) do
		local reason = entry.leaf.Reason
		check(type(reason) == "string", entry.path .. " reason type")
		check(#reason > 0, entry.path .. " reason empty")
		check(#reason <= 160, entry.path .. " reason too long (" .. tostring(#reason) .. ")")
		check(string.find(reason, "\n", 1, true) == nil, entry.path .. " reason has a newline")
	end
end)

test("balance: every Proposed value is positive, except the zone 1 gate which stays 0", function()
	for _, entry in ipairs(leaves) do
		if entry.path == "Balance.ZoneSpeedRequirements[1]" then
			eq(entry.leaf.Proposed, 0, "zone 1 Speed gate")
		else
			check(entry.leaf.Proposed > 0, entry.path .. " Proposed must be > 0, got " .. tostring(entry.leaf.Proposed))
		end
		check(entry.leaf.Current >= 0, entry.path .. " Current must be >= 0")
	end
end)

test("balance: the proposal actually changes numbers", function()
	local changed = 0
	for _, entry in ipairs(leaves) do
		if entry.leaf.Current ~= entry.leaf.Proposed then
			changed += 1
		end
	end
	check(changed >= 10, "expected at least 10 changed values, saw " .. tostring(changed))
end)

-- ===== 2. Applied: the live game matches the Proposed column =====
test("applied: CardIncome matches every card in CardData", function()
	local seen = {}
	for _, card in ipairs(CardData.cards) do
		eq(prop("CardIncome." .. card.rarity), card.income, card.id .. " income")
		seen[card.rarity] = true
	end
	for _, rarity in ipairs(RARITIES) do
		check(seen[rarity], "no cards of rarity " .. rarity)
	end
end)

test("applied: rank multipliers, caps and treadmill match GameConfig", function()
	eq(prop("MaxCardRank"), GameConfig.MaxCardRank, "MaxCardRank")
	eq(#Balance.RankMultipliers, GameConfig.MaxCardRank, "rank multiplier count")
	for i, mult in ipairs(GameConfig.RankMultipliers) do
		eq(Balance.RankMultipliers[i].Rank, i, "rank index " .. i)
		eq(Balance.RankMultipliers[i].Proposed, mult, "rank " .. i)
	end
	for _, name in ipairs({
		"MaxLevel",
		"CostBase",
		"CostQuad",
		"GainQuad",
		"GainLinear",
		"GainBase",
		"TrainSeconds",
		"TrainRateBase",
		"TrainRatePerUpgrade",
		"TrainRatePerLevel",
	}) do
		eq(prop("Treadmill." .. name), GameConfig.Treadmill[name], "Treadmill." .. name)
	end
	local early = Balance.Treadmill.EarlyCosts
	check(type(early) == "table" and #early == #GameConfig.Treadmill.EarlyCosts, "EarlyCosts count")
	for i, cost in ipairs(early) do
		eq(cost, GameConfig.Treadmill.EarlyCosts[i], "Treadmill.EarlyCosts[" .. i .. "]")
	end
	eq(prop("FirstPackHatch.Income"), GameConfig.FirstPackHatch.Income, "FirstPackHatch.Income")
	eq(prop("MaxUpgradeLevel"), GameConfig.MaxUpgradeLevel, "MaxUpgradeLevel")
	for i, req in ipairs(GameConfig.ZoneSpeedRequirements) do
		eq(Balance.ZoneSpeedRequirements[i].Zone, i, "zone index " .. i)
		eq(Balance.ZoneSpeedRequirements[i].Proposed, req, "zone " .. i .. " Speed")
	end
end)

test("applied: upgrades, rebirth, sell values and helpers match GameConfig", function()
	for _, name in ipairs({ "Treadmill", "Grip", "Luck", "Shelf" }) do
		eq(prop("Upgrades." .. name .. ".BaseCost"), GameConfig.Upgrades[name].BaseCost, name .. " BaseCost")
		eq(prop("Upgrades." .. name .. ".CostGrowth"), GameConfig.Upgrades[name].CostGrowth, name .. " CostGrowth")
	end
	eq(prop("Upgrades.Grip.SlowReductionPerLevel"), GameConfig.Upgrades.Grip.SlowReductionPerLevel, "Grip SlowReductionPerLevel")
	eq(prop("Upgrades.Luck.ChancePerLevel"), GameConfig.Upgrades.Luck.ChancePerLevel, "Luck ChancePerLevel")
	eq(prop("Upgrades.Luck.ChanceCap"), GameConfig.Upgrades.Luck.ChanceCap, "Luck ChanceCap")
	eq(prop("Upgrades.Shelf.IncomeBonusPerLevel"), GameConfig.Upgrades.Shelf.IncomeBonusPerLevel, "Shelf IncomeBonusPerLevel")
	eq(prop("UnitHatchValuePerIncome"), GameConfig.UnitHatchValuePerIncome, "UnitHatchValuePerIncome")
	eq(prop("UnitSellPercent"), GameConfig.UnitSellPercent, "UnitSellPercent")
	eq(prop("RebirthSpeedRequired"), GameConfig.RebirthSpeedRequired, "RebirthSpeedRequired")
	eq(prop("RebirthIncomeBonus"), GameConfig.RebirthIncomeBonus, "RebirthIncomeBonus")
	for i, helper in ipairs(GameConfig.Helpers) do
		eq(Balance.Helpers[i].Name, helper.Name, "helper " .. i .. " name")
		eq(prop("Helpers[" .. i .. "].Price"), helper.Price, helper.Name .. " price")
		eq(prop("Helpers[" .. i .. "].Income"), helper.Income, helper.Name .. " income")
	end
end)

test("applied: hatch timings and restock match HatchMath and GameServer", function()
	eq(prop("Hatch.PullSeconds"), HatchMath.PullSeconds, "PullSeconds")
	eq(prop("Hatch.PullRange"), HatchMath.PullRange, "PullRange")
	eq(prop("Hatch.BuriedRestockSeconds"), HatchMath.BuriedRestockSeconds, "BuriedRestockSeconds")
	eq(prop("Hatch.IncubateSeconds"), HatchMath.IncubateSeconds, "IncubateSeconds")
	eq(prop("Hatch.RipStartSeconds"), HatchMath.RipStartSeconds, "RipStartSeconds")
	eq(prop("Hatch.WarnSeconds"), HatchMath.WarnSeconds, "WarnSeconds")
	eq(prop("Hatch.UnitModelCap"), HatchMath.UnitModelCap, "UnitModelCap")
	eq(prop("Hatch.StolenHatchCoinMultiplier"), GameConfig.StolenHatchCoinMultiplier, "StolenHatchCoinMultiplier")
	eq(prop("Hatch.GuardianWakeSeconds"), GameConfig.GuardianWakeSeconds, "GuardianWakeSeconds")
	eq(prop("Hatch.GuardianSpeed"), GameConfig.GuardianSpeed, "GuardianSpeed")
	eq(prop("Hatch.GuardianCardWakeSeconds"), GameConfig.GuardianCardWakeSeconds, "GuardianCardWakeSeconds")
	eq(prop("Hatch.GuardianCardSpeed"), GameConfig.GuardianCardSpeed, "GuardianCardSpeed")
	local restock = string.match(GameServerSrc, "local%s+RESTOCK_SECONDS%s*=%s*(%d+)")
	check(restock ~= nil, "RESTOCK_SECONDS not found in GameServer")
	eq(prop("Hatch.PackRestockSeconds"), tonumber(restock), "PackRestockSeconds")
end)

test("applied: sell values are 10 / 15 / 30 / 70 / 150 and rise with rarity", function()
	local expected = { 10, 15, 30, 70, 150 }
	local factor = prop("UnitHatchValuePerIncome") * prop("UnitSellPercent")
	for i, rarity in ipairs(RARITIES) do
		local sell = math.floor(prop("CardIncome." .. rarity) * factor + 0.5)
		eq(sell, expected[i], rarity .. " sell value")
		if i > 1 then
			check(sell > expected[i - 1], "sell values must rise")
		end
	end
end)

test("applied: per-upgrade caps stop where the effect ends (Luck 8, Grip 4)", function()
	eq(GameConfig.Upgrades.Luck.MaxLevel, prop("Upgrades.Luck.ChanceCap") / prop("Upgrades.Luck.ChancePerLevel"), "Luck cap = 40% / 5%")
	eq(GameConfig.Upgrades.Luck.MaxLevel, 8, "Luck cap level")
	eq(GameConfig.Upgrades.Grip.MaxLevel, GameConfig.CarrySlowPercent / prop("Upgrades.Grip.SlowReductionPerLevel"), "Grip cap = 20% / 5%")
	eq(GameConfig.Upgrades.Grip.MaxLevel, 4, "Grip cap level")
	eq(GameConfig.Upgrades.Treadmill.MaxLevel, GameConfig.MaxUpgradeLevel, "Treadmill keeps 25 levels")
	eq(GameConfig.Upgrades.Shelf.MaxLevel, GameConfig.MaxUpgradeLevel, "Shelf keeps 25 levels")
end)

-- ===== 3. Proposed column is sane =====
test("proposed: card income rises by rarity and sell values rise with it", function()
	local factor = prop("UnitHatchValuePerIncome") * prop("UnitSellPercent")
	local prevIncome, prevSell = 0, 0
	for _, rarity in ipairs(RARITIES) do
		local income = prop("CardIncome." .. rarity)
		check(income > prevIncome, rarity .. " income must be > " .. tostring(prevIncome))
		local sell = math.floor(income * factor + 0.5)
		check(sell > prevSell, rarity .. " sell value must be > " .. tostring(prevSell))
		prevIncome, prevSell = income, sell
	end
	eq(prevSell, math.floor(prop("CardIncome.Mythic") * factor + 0.5), "Mythic sell value")
end)

test("proposed: rank multipliers start at 1 and rise strictly for every rank", function()
	local count = prop("MaxCardRank")
	eq(#Balance.RankMultipliers, count, "one entry per rank")
	eq(prop("RankMultipliers[1]"), 1, "rank 1 multiplier")
	local prev = 0
	for i = 1, count do
		local mult = prop("RankMultipliers[" .. i .. "]")
		eq(Balance.RankMultipliers[i].Rank, i, "rank index " .. i)
		check(mult > prev, "rank " .. i .. " multiplier must rise")
		prev = mult
	end
	check(prev <= 3, "rank 5 multiplier should stay a modest bonus, got " .. tostring(prev))
end)

test("proposed: every treadmill level costs more than the one before", function()
	local t = {}
	for _, name in ipairs({ "MaxLevel", "CostBase", "CostQuad", "GainQuad", "GainLinear", "GainBase", "TrainSeconds", "TrainRateBase", "TrainRatePerUpgrade", "TrainRatePerLevel" }) do
		t[name] = prop("Treadmill." .. name)
	end
	check(t.MaxLevel >= 10, "MaxLevel too small")
	check(t.TrainSeconds > 0, "TrainSeconds must be > 0")
	local prev = 0
	local early = Balance.Treadmill.EarlyCosts
	for level = 0, t.MaxLevel - 1 do
		local cost = tonumber(early[level + 1]) or (t.CostBase + t.CostQuad * (level + 1) * (level + 1))
		check(cost > prev, "cost from level " .. level .. " must rise")
		check(cost > 0, "cost from level " .. level .. " must be positive")
		prev = cost
	end
end)

test("proposed: every treadmill level gives more Speed than the one before", function()
	local t = {}
	for _, name in ipairs({ "MaxLevel", "GainQuad", "GainLinear", "GainBase" }) do
		t[name] = prop("Treadmill." .. name)
	end
	check(t.MaxLevel >= 10, "MaxLevel too small")
	local prev = 0
	local cum = { [0] = 0 }
	for level = 1, t.MaxLevel do
		local gain = t.GainQuad * level * level + t.GainLinear * level + t.GainBase
		check(gain > prev, "Speed gain at level " .. level .. " must rise")
		check(gain > 0, "Speed gain at level " .. level .. " must be positive")
		prev = gain
		cum[level] = cum[level - 1] + gain
	end
	check(cum[1] >= 20, "level 1 should be a visible Speed purchase, got " .. tostring(cum[1]))
end)

test("proposed: gates rise, one treadmill level opens at most one gate, and the last gate comes before rebirth", function()
	local t = {}
	for _, name in ipairs({ "MaxLevel", "GainQuad", "GainLinear", "GainBase" }) do
		t[name] = prop("Treadmill." .. name)
	end
	local cum = { [0] = 0 }
	for level = 1, t.MaxLevel do
		cum[level] = cum[level - 1] + t.GainQuad * level * level + t.GainLinear * level + t.GainBase
	end
	local prevReq = -1
	for i, entry in ipairs(Balance.ZoneSpeedRequirements) do
		local req = entry.Proposed
		eq(entry.Zone, i, "zone index " .. i)
		check(req > prevReq, "zone " .. i .. " Speed requirement must rise")
		prevReq = req
		if i >= 2 then
			local firstLevel = nil
			for level = 1, t.MaxLevel do
				if cum[level] >= req then
					firstLevel = level
					break
				end
			end
			check(firstLevel ~= nil, "zone " .. i .. " gate is not reachable at max treadmill level")
			check(cum[firstLevel] < prop("RebirthSpeedRequired"), "zone " .. i .. " gate must not also reach the rebirth requirement")
		end
	end
	local prevCum, prevZone = 0, 0
	for level = 1, t.MaxLevel do
		local opened = 0
		for i = 1, #Balance.ZoneSpeedRequirements do
			local req = Balance.ZoneSpeedRequirements[i].Proposed
			if req > 0 and prevCum < req and cum[level] >= req then
				opened += 1
			end
		end
		check(opened <= 1, "treadmill level " .. level .. " opens " .. tostring(opened) .. " gates at once")
		prevCum, prevZone = cum[level], prevZone + opened
	end
	eq(prevZone, 5, "all five Speed gates open across the treadmill levels")
end)

test("proposed: rebirth needs more than the last gate and is reachable at max treadmill level", function()
	local req = prop("RebirthSpeedRequired")
	local lastGate = prop("ZoneSpeedRequirements[6]")
	check(req > lastGate, "RebirthSpeedRequired must sit above the 500 Speed gate")
	check(req > prop("ZoneSpeedRequirements[5]"), "rebirth above zone 5 gate")
	local t = {}
	for _, name in ipairs({ "MaxLevel", "GainQuad", "GainLinear", "GainBase" }) do
		t[name] = prop("Treadmill." .. name)
	end
	local cum = 0
	for level = 1, t.MaxLevel do
		cum += t.GainQuad * level * level + t.GainLinear * level + t.GainBase
	end
	check(cum >= req, "max treadmill level must reach the rebirth requirement")
	check(prop("RebirthIncomeBonus") > 0 and prop("RebirthIncomeBonus") <= 1, "RebirthIncomeBonus in (0, 1]")
	eq(prop("RebirthIncomeBonus"), 0.25, "+25% additive bonus stays")
end)

test("proposed: helpers cost more, pay more and pay back slowly so hatching stays the main earner", function()
	local prevPrice, prevIncome = 0, 0
	for i = 1, #Balance.Helpers do
		local name = Balance.Helpers[i].Name
		local price = prop("Helpers[" .. i .. "].Price")
		local income = prop("Helpers[" .. i .. "].Income")
		check(type(name) == "string" and #name > 0, "helper " .. i .. " name")
		check(price > prevPrice, name .. " price must be > " .. tostring(prevPrice))
		check(income > prevIncome, name .. " income must be > " .. tostring(prevIncome))
		if i > 1 then
			local payback = (price - prevPrice) / (income - prevIncome)
			check(payback >= 1000, name .. " upgrade payback " .. string.format("%.0f", payback) .. " s is too fast")
		end
		prevPrice, prevIncome = price, income
	end
end)

test("proposed: upgrades stay sane (growth > 1, Grip clears carry slow, Luck reaches its cap)", function()
	for _, name in ipairs({ "Treadmill", "Grip", "Luck", "Shelf" }) do
		check(prop("Upgrades." .. name .. ".BaseCost") > 0, name .. " BaseCost")
		check(prop("Upgrades." .. name .. ".CostGrowth") > 1, name .. " CostGrowth must be > 1")
	end
	local gripPerLevel = prop("Upgrades.Grip.SlowReductionPerLevel")
	check(gripPerLevel > 0, "Grip slow reduction")
	check(gripPerLevel * 4 >= GameConfig.CarrySlowPercent, "four Grip levels should clear the carry slow")
	local luckPerLevel = prop("Upgrades.Luck.ChancePerLevel")
	local luckCap = prop("Upgrades.Luck.ChanceCap")
	check(luckPerLevel > 0 and luckCap > 0, "Luck values positive")
	check(luckCap <= luckPerLevel * prop("MaxUpgradeLevel"), "Luck cap reachable before MaxUpgradeLevel")
	check(prop("Upgrades.Shelf.IncomeBonusPerLevel") > 0, "Shelf bonus")
	check(prop("Upgrades.Shelf.CostGrowth") < 2, "Shelf growth below x2 to keep the late wall away")
end)

test("proposed: hatch timings stay positive and ordered", function()
	check(prop("Hatch.PullSeconds") > 0, "PullSeconds")
	check(prop("Hatch.PullRange") > 0, "PullRange")
	check(prop("Hatch.BuriedRestockSeconds") > 0, "BuriedRestockSeconds")
	check(prop("Hatch.PackRestockSeconds") > 0, "PackRestockSeconds")
	local incubate = prop("Hatch.IncubateSeconds")
	check(incubate > 0, "IncubateSeconds")
	check(prop("Hatch.RipStartSeconds") > 0 and prop("Hatch.RipStartSeconds") < incubate, "RipStartSeconds inside the hatch")
	check(prop("Hatch.WarnSeconds") > 0 and prop("Hatch.WarnSeconds") < incubate, "WarnSeconds inside the hatch")
	local cap = prop("Hatch.UnitModelCap")
	check(cap >= 1 and cap == math.floor(cap), "UnitModelCap is a positive whole number")
end)

test("proposed: 0.113.0 retention training rates are 0.8 / 0.10 / 0.06", function()
	local base = prop("Treadmill.TrainRateBase")
	local perLevel = prop("Treadmill.TrainRatePerLevel")
	local perUpgrade = prop("Treadmill.TrainRatePerUpgrade")
	local maxLevel = prop("Treadmill.MaxLevel")
	local zone6 = prop("ZoneSpeedRequirements[6]")
	local rebirth = prop("RebirthSpeedRequired")
	eq(base, 0.8, "proposed base training rate")
	eq(perUpgrade, 0.10, "proposed Treadmill upgrade training rate")
	eq(perLevel, 0.06, "proposed treadmill level training rate")
	local pureZone6 = zone6 / base
	local pureRebirth = rebirth / base
	check(pureZone6 >= 10 * 60, string.format("holding E from level 0 reaches zone 6 in %.0f s; must take 10 min or more", pureZone6))
	check(pureRebirth >= 20 * 60, string.format("holding E from level 0 reaches rebirth in %.0f s; must take 20 min or more", pureRebirth))
	local maxRate = base + perLevel * maxLevel + perUpgrade * prop("MaxUpgradeLevel")
	eq(maxRate, 5.4, "max training rate: 0.8 + 0.06 x 35 + 0.10 x 25")
	local maxRebirth = rebirth / maxRate
	check(maxRebirth >= 2 * 60, string.format("rebirth by pure training at max level takes %.0f s; must take 2 min or more", maxRebirth))
	-- The live game uses the 0.113.0 retention proposal: zone 6 in 625 s and pure level 0 rebirth in 1250 s.
	eq(GameConfig.Treadmill.TrainRateBase, base, "live TrainRateBase")
	eq(GameConfig.Treadmill.TrainRatePerUpgrade, perUpgrade, "live TrainRatePerUpgrade")
	eq(GameConfig.Treadmill.TrainRatePerLevel, perLevel, "live TrainRatePerLevel")
	check(GameConfig.ZoneSpeedRequirements[6] / GameConfig.Treadmill.TrainRateBase >= 10 * 60, "live base training reaches zone 6 in 10 min or more")
	check(GameConfig.RebirthSpeedRequired / GameConfig.Treadmill.TrainRateBase >= 20 * 60, "live pure rebirth training takes 20 min or more")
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
