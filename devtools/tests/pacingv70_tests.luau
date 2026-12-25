--!strict
-- pacingv70_tests.luau: 0.70.0 (Roblox v63) Late Game Pacing and Content Ceiling.
-- Pins the changed place numbers (pack odds, trail/summon prices, Producer, treadmill 35 levels),
-- checks the early curve is unchanged, checks devtools/pacing_sim.mjs reads the live numbers through
-- pacing_v70/numbers.luau with no typed-in copies, checks docs/PACING_V70.md and the pacing gate.
-- Run from devtools/:  lune run tests/pacingv70_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local passed, failed = 0, 0
local failures = {}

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
local moduleEnv = sandbox({
	game = {
		GetService = function()
			return {
				WaitForChild = function(_self: any, name: string)
					return name
				end,
			}
		end,
	},
	require = function(name: string): any
		return modules[name]
	end,
})
modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", moduleEnv)
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", moduleEnv)
local PropManifest = loadModule(OUT_DIR .. "ServerStorage.PropManifest.luau", sandbox({}))

local CardData = modules.CardData
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local TrailsLogic = modules.TrailsLogic
local SummonsLogic = modules.SummonsLogic

local function readExtracted(name: string): string
	return fs.readFile(OUT_DIR .. name .. ".luau")
end

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function contains(haystack: string, needle: string, label: string)
	check(type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil, label .. ": missing " .. needle)
end

local function test(name: string, fn: () -> ())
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

-- ===== 1. Trails, summons and Producer prices =====
test("v70 prices: trails 2,500 / 30,000 / 100,000 / 220,000 / 380,000", function()
	local expected = { dust = 2500, tide = 30000, pulse = 100000, solar = 220000, crimson = 380000 }
	local total = 0
	for i, def in ipairs(TrailsLogic.Trails) do
		local want = ({ "dust", "tide", "pulse", "solar", "crimson" })[i]
		eq(def.id, want, "trail order " .. i)
		eq(def.price, expected[def.id], def.id .. " price")
		check(def.price % 100 == 0, def.id .. " whole coin price")
		total += def.price
	end
	eq(total, 732500, "all five trails total")
	eq(TrailsLogic.Trails[1].price, 2500, "Dust Runner unchanged")
end)

test("v70 prices: summons 5,000 / 60,000 / 260,000", function()
	local expected = { merc = 5000, gosu = 60000, breaker = 260000 }
	local total = 0
	for i, def in ipairs(SummonsLogic.Summons) do
		local want = ({ "merc", "gosu", "breaker" })[i]
		eq(def.id, want, "summon order " .. i)
		eq(def.price, expected[def.id], def.id .. " price")
		total += def.price
	end
	eq(total, 325000, "all three summons total")
	eq(SummonsLogic.Summons[1].price, 5000, "Teenage Mercenary unchanged")
end)

test("v70 prices: Producer 280,000 (upgrade 265,000), Intern and Editor unchanged, manifest in step", function()
	eq(GameConfig.Helpers[1].Price, 1000, "Intern price")
	eq(GameConfig.Helpers[1].Income, 1, "Intern income")
	eq(GameConfig.Helpers[2].Price, 15000, "Editor price")
	eq(GameConfig.Helpers[2].Income, 10, "Editor income")
	eq(GameConfig.Helpers[3].Name, "Producer", "Producer name")
	eq(GameConfig.Helpers[3].Price, 280000, "Producer price")
	eq(GameConfig.Helpers[3].Income, 30, "Producer income")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 1), 1000, "Intern from none")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 2), 14000, "Editor from Intern")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 3), 265000, "Producer from Editor")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 3), 279000, "Producer straight from Intern")
	eq(PropManifest.helpers.helper_producer.price, 280000, "PropManifest Producer price")
	eq(PropManifest.helpers.helper_intern.price, 1000, "PropManifest Intern price")
	eq(PropManifest.helpers.helper_editor.price, 15000, "PropManifest Editor price")
end)

-- ===== 2. Treadmill: 35 levels, curve unchanged for 1..25 =====
test("v70 treadmill: 35 levels with the same cost and Speed curve as 0.69.0", function()
	eq(GameConfig.Treadmill.MaxLevel, 35, "Treadmill.MaxLevel")
	eq(GameConfig.Treadmill.CostBase, 120, "CostBase unchanged")
	eq(GameConfig.Treadmill.CostQuad, 50, "CostQuad unchanged")
	eq(GameConfig.Treadmill.GainQuad, 1, "GainQuad unchanged")
	eq(GameConfig.Treadmill.GainLinear, 10, "GainLinear unchanged")
	eq(GameConfig.Treadmill.GainBase, 20, "GainBase unchanged")
	-- Levels 1..25 cost and give exactly what they did before 0.70.0.
	local earlyCosts = { 170, 320, 570, 920, 1370, 1920, 2570, 3320, 4170, 5120 }
	for level = 0, 9 do
		eq(GameLogic.treadmillCost(level), earlyCosts[level + 1], "cost from level " .. level)
	end
	eq(GameLogic.treadmillCost(24), 31370, "level 24 to 25 cost unchanged")
	-- New late levels.
	eq(GameLogic.treadmillCost(25), 33920, "level 25 to 26 cost")
	eq(GameLogic.treadmillCost(34), 61370, "level 34 to 35 cost")
	eq(GameLogic.treadmillCost(35), nil, "no cost at max level")
	eq(GameLogic.treadmillCost(40), nil, "no cost past max level")
	local totalCost = 0
	local prev = 0
	for level = 0, GameConfig.Treadmill.MaxLevel - 1 do
		local cost = GameLogic.treadmillCost(level)
		check(cost ~= nil and cost > prev, "cost must keep rising at level " .. level)
		prev = cost :: number
		totalCost += cost :: number
	end
	eq(totalCost, 749700, "all 35 treadmill levels cost")
	check(totalCost - 279250 == 470450, "late levels add 470,450 coins")
	eq(GameLogic.treadmillSpeedGain(1), 31, "L1 Speed unchanged")
	eq(GameLogic.treadmillSpeedGain(25), 895, "L25 Speed")
	eq(GameLogic.treadmillSpeedGain(35), 1595, "L35 Speed")
	eq(GameLogic.treadmillSpeedAtLevel(10), 1135, "L10 total Speed clears rebirth (unchanged)")
	eq(GameLogic.treadmillSpeedAtLevel(25), 9275, "L25 total Speed unchanged")
	eq(GameLogic.treadmillSpeedAtLevel(35), 21910, "L35 total Speed")
	check(GameLogic.treadmillSpeedAtLevel(35) - 9275 == 12635, "late levels add 12,635 Speed")
	-- Gates still open at the same levels L3..L7.
	local gates = { 100, 200, 300, 400, 500 }
	for i = 1, 5 do
		local firstLevel = nil
		for level = 1, GameConfig.Treadmill.MaxLevel do
			if GameLogic.treadmillSpeedAtLevel(level) >= gates[i] then
				firstLevel = level
				break
			end
		end
		eq(firstLevel, i + 2, "gate " .. i .. " opens at level " .. (i + 2))
	end
	-- Save clamp and upgrade caps follow the 35-level treadmill, the Treadmill upgrade stays 25.
	eq(GameConfig.Upgrades.Treadmill.MaxLevel, 25, "Treadmill upgrade max unchanged")
	eq(GameLogic.upgradeMaxLevel("Treadmill"), 25, "upgradeMaxLevel Treadmill unchanged")
	eq(SaveLogic.sanitize({ treadmillLevel = 999 }).treadmillLevel, 35, "save clamps treadmill level to 35")
	eq(SaveLogic.sanitize({ treadmillLevel = 35 }).treadmillLevel, 35, "level 35 saved")
	eq(SaveLogic.sanitize({ treadmillLevel = 30 }).treadmillLevel, 30, "level 30 saved")
	eq(GameLogic.treadmillLevel({ treadmillLevel = 30 }), 30, "level 30 kept")
end)

-- ===== 3. Buried pack odds =====
test("v70 odds: p1..p5 tail raises, every row sums to 100 and p6 is unchanged", function()
	local expected = {
		p1 = { Common = 66.5, Rare = 25, Epic = 6, Legendary = 1.5, Mythic = 1.0 },
		p2 = { Common = 45, Rare = 34, Epic = 14, Legendary = 5.0, Mythic = 2.0 },
		p3 = { Common = 30, Rare = 38, Epic = 22, Legendary = 8.5, Mythic = 1.5 },
		p4 = { Common = 18, Rare = 32, Epic = 33, Legendary = 14, Mythic = 3 },
		p5 = { Common = 14, Rare = 21, Epic = 38, Legendary = 20, Mythic = 7 },
		p6 = { Common = 0, Rare = 10, Epic = 35, Legendary = 40, Mythic = 15 },
	}
	local old = {
		p1 = { Common = 69.5, Rare = 25, Epic = 5, Legendary = 0.45, Mythic = 0.05 },
		p2 = { Common = 49, Rare = 35, Epic = 13, Legendary = 2.8, Mythic = 0.2 },
		p3 = { Common = 29, Rare = 38, Epic = 24, Legendary = 8, Mythic = 1 },
		p4 = { Common = 14, Rare = 32, Epic = 35, Legendary = 16, Mythic = 3 },
		p5 = { Common = 4, Rare = 21, Epic = 40, Legendary = 27, Mythic = 8 },
		p6 = { Common = 0, Rare = 10, Epic = 35, Legendary = 40, Mythic = 15 },
	}
	local shapes = {
		p1 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		p2 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		p3 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		p4 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		p5 = { Common = 3, Rare = 2, Epic = 2, Legendary = 1, Mythic = 1 },
		p6 = { Common = 0, Rare = 2, Epic = 3, Legendary = 3, Mythic = 2 },
	}
	local seen = 0
	for _, pack in ipairs(CardData.packs) do
		seen += 1
		local want = expected[pack.id]
		check(want ~= nil, "unknown pack " .. tostring(pack.id))
		local sum = 0
		for rarity, weight in pairs(want) do
			eq(pack.odds[rarity], weight, pack.id .. " " .. rarity .. " odds")
			eq(pack.shape[rarity], shapes[pack.id][rarity], pack.id .. " " .. rarity .. " shape")
			sum += weight
		end
		eq(sum, 100, pack.id .. " odds sum to 100")
		if pack.id == "p1" or pack.id == "p2" or pack.id == "p3" then
			check(pack.odds.Mythic > old[pack.id].Mythic, pack.id .. " Mythic must rise")
			check(pack.odds.Legendary >= old[pack.id].Legendary, pack.id .. " Legendary must not drop")
		elseif pack.id == "p4" or pack.id == "p5" then
			check(pack.odds.Common > old[pack.id].Common, pack.id .. " Common must rise (it was the last-card wall)")
		end
	end
	eq(seen, 6, "six packs")
	eq(#CardData.cards, 55, "55 cards stay")
	-- Zone 1 and Zone 2 Mythic walls are gone: at least 10x and 5x the old chance.
	check(CardData.packs[1].odds.Mythic >= old.p1.Mythic * 10, "p1 Mythic at least 10x")
	check(CardData.packs[2].odds.Mythic >= old.p2.Mythic * 5, "p2 Mythic at least 5x")
	-- The early pack shape is unchanged, so the first pull odds still favour Common.
	check(CardData.packs[1].odds.Common > CardData.packs[1].odds.Rare, "p1 still Common-heavy")
end)

-- ===== 4. Early numbers untouched =====
test("v70 early game: gates, rebirth, ranks, sell values, upgrade boards unchanged", function()
	eq(GameConfig.Version, "0.104.0", "version")
	local gates = { 0, 100, 200, 300, 400, 500 }
	for i = 1, 6 do
		eq(GameConfig.ZoneSpeedRequirements[i], gates[i], "gate " .. i)
	end
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth Speed")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth bonus")
	eq(GameConfig.WalkSpeed, 16, "walk speed")
	eq(GameConfig.CarrySlowPercent, 20, "carry slow")
	local incomes = { Common = 1, Rare = 1.5, Epic = 3, Legendary = 7, Mythic = 15 }
	for _, card in ipairs(CardData.cards) do
		eq(card.income, incomes[card.rarity], card.id .. " income")
	end
	local ranks = { 1.0, 1.2, 1.45, 1.75, 2.1 }
	for i, value in ipairs(ranks) do
		eq(GameConfig.RankMultipliers[i], value, "rank multiplier " .. i)
	end
	eq(GameConfig.Upgrades.Grip.BaseCost, 150, "Grip base cost")
	eq(GameConfig.Upgrades.Grip.MaxLevel, 4, "Grip max")
	eq(GameConfig.Upgrades.Luck.BaseCost, 200, "Luck base cost")
	eq(GameConfig.Upgrades.Luck.MaxLevel, 8, "Luck max")
	eq(GameConfig.Upgrades.Shelf.BaseCost, 400, "Shelf base cost")
	eq(GameConfig.Upgrades.Shelf.MaxLevel, 25, "Shelf max")
	eq(GameConfig.Upgrades.Treadmill.BaseCost, 100, "Treadmill upgrade base cost")
end)

-- ===== 5. Sim uses live numbers =====
test("v70 sim: reads live numbers from the place and carries no typed-in copies", function()
	local sim = fs.readFile("pacing_sim.mjs")
	contains(sim, "pacing_v70/numbers.luau", "sim live-number source")
	contains(sim, "PACING SUMMARY:", "sim machine-readable summary")
	contains(sim, "loadLiveNumbers", "sim loader")
	check(string.find(sim, "PACING_NUMBERS_FILE", 1, true) == nil, "temporary numbers-file hook must be gone")
	for _, typed in ipairs({ "69.5", "49, 35", "9275", "380000", "280000", "0.45", "2.8," }) do
		check(string.find(sim, typed, 1, true) == nil, "typed-in live number in pacing_sim.mjs: " .. typed)
	end
	local numbers = fs.readFile("pacing_v70/numbers.luau")
	contains(numbers, "deserializePlace", "numbers reads Place1.rbxl")
	contains(numbers, "ReplicatedStorage.GameConfig.luau", "numbers reads GameConfig")
	contains(numbers, "ReplicatedStorage.CardData.luau", "numbers reads CardData")
	contains(numbers, "ReplicatedStorage.TrailsLogic.luau", "numbers reads TrailsLogic")
	contains(numbers, "ReplicatedStorage.SummonsLogic.luau", "numbers reads SummonsLogic")
	contains(numbers, "PropManifest", "numbers reads the helper manifest")
	local patch = fs.readFile("pacingv70/apply_pacingv70.luau")
	contains(patch, "pacingv70/ReplicatedStorage.GameConfig.luau", "patch writes GameConfig")
	contains(patch, "pacingv70/ServerStorage.PropManifest.luau", "patch writes PropManifest")
end)

-- ===== 6. Docs and gate wiring =====
test("v70 docs: PACING_V70 target line, before/after rows and the changed numbers", function()
	local doc = fs.readFile("../docs/PACING_V70.md")
	contains(doc, "**Target:", "target line")
	contains(doc, "| **Own everything** | **10:09:25 (40:24:25)** | **13:46:34 (55:01:34)** |", "after own-everything row")
	contains(doc, "| **55th unit (all cards)** | **not reached / not reached** | **10:09:23 / 13:46:32** |", "before/after 55th unit row")
	contains(doc, "| First unit | 1:07 / 1:24 | 1:07 / 1:24 (unchanged) |", "first unit row")
	contains(doc, "| First rebirth (1,000 Speed) | 31:16 / 37:14 | 30:43 / 35:07 (not slower) |", "first rebirth row")
	contains(doc, "| Trail: Crimson Break (last shop item) | 1:39:18 / 1:53:50 | 2:17:57 / 2:33:45 |", "last shop row")
	contains(doc, "66.5 / 25 / 6 / 1.5 / 1.0", "p1 odds row")
	contains(doc, "45 / 34 / 14 / 5.0 / 2.0", "p2 odds row")
	contains(doc, "| Treadmill max level | 1:17:01 / 1:30:13 (L25) | 1:42:42 / 1:54:46 (L35) |", "treadmill row")
	contains(doc, "| Producer full price | 60,000 | 280,000 |", "producer row")
	contains(doc, "Left over after owning everything", "left-over section")
	local changelog = fs.readFile("../docs/CHANGELOG.md")
	contains(changelog, "## 0.70.0 (Roblox v63)", "CHANGELOG heading")
	contains(changelog, "docs/PACING_V70.md", "CHANGELOG link")
	local balance = fs.readFile("../balance/BalanceConfig.lua")
	contains(balance, "MaxLevel = { Current = 25, Proposed = 35,", "balance treadmill max")
	contains(balance, "Proposed = 280000, Reason = \"0.70.0 pacing pass", "balance Producer price")
end)

test("v70 gate: verify.mjs lists the Lune test and the pacing-gate check", function()
	local verify = fs.readFile("verify.mjs")
	contains(verify, 'join("tests", "pacingv70_tests.luau")', "Lune test list")
	contains(verify, 'id: "pacing-gate"', "pacing-gate check")
	contains(verify, 'runPacingGate', "pacing-gate runner")
	contains(verify, 'join("tests", "pacing_v70_test.mjs")', "node pacing test")
	local gateTest = fs.readFile("tests/pacing_v70_test.mjs")
	contains(gateTest, "PACING GATE:", "gate summary line")
	contains(gateTest, "PACING_TRIALS", "gate uses a small trial count")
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
