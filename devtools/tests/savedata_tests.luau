-- savedata_tests.luau: tests for the strict player save schema (SaveLogic), the retry schedule,
-- the budget guard and the server save wiring. Loads the exported modules from extracted/ in a
-- sandbox, so the tests check the scripts that are inside Place1.rbxl.
-- Run from devtools/:  lune run tests/savedata_tests.luau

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

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}

modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = serviceStub,
	require = sharedRequire,
}))

modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", sandbox({
	game = serviceStub,
	require = sharedRequire,
}))

local CardData = modules.CardData
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic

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

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local function assertSchema(data, label)
	for _, field in ipairs(SaveLogic.Fields) do
		check(data[field] ~= nil, (label or "profile") .. " missing field " .. field)
	end
	check(type(data.cards) == "table", "cards table")
	check(type(data.upgrades) == "table", "upgrades table")
	check(type(data.helpers) == "table" and type(data.helpers.tier) == "number", "helpers table")
	check(type(data.carried) == "table", "carried table")
	check(type(data.units) == "table", "units table")
	check(type(data.coins) == "number" and data.coins >= 0, "coins >= 0")
	check(type(data.speed) == "number" and data.speed >= 0, "speed >= 0")
	check(type(data.carriedCard) == "string", "carriedCard string")
	check(type(data.daily) == "table" and type(data.daily.progress) == "table", "daily table")
	check(type(data.audioMuted) == "boolean", "audioMuted boolean")
	check(type(data.slowMode) == "boolean", "slowMode boolean")
	check(type(data.guided) == "boolean", "guided boolean")
	check(
		type(data.audioVolume) == "number" and data.audioVolume >= 0 and data.audioVolume <= 1,
		"audioVolume 0..1"
	)
	for _, field in ipairs({ "audioMusicVolume", "audioEffectsVolume", "audioAmbienceVolume" }) do
		check(
			type(data[field]) == "number" and data[field] >= 0 and data[field] <= 1,
			field .. " 0..1"
		)
	end
	check(
		data.treadmillLevel >= 0 and data.treadmillLevel <= GameConfig.Treadmill.MaxLevel,
		"treadmillLevel in table"
	)
	check(#data.units <= SaveLogic.PlotUnitCap, "unit count at or under plot cap")
end

-- ===== 1. Save key and field names =====
test("save: DataStore name and key format are unchanged", function()
	eq(SaveLogic.DataStoreName, "ManhwaPackPlayers_v1", "DataStore name")
	eq(SaveLogic.KeyPrefix, "u_", "key prefix")
	eq(SaveLogic.keyFor(123456), "u_123456", "key for user")
	eq(#SaveLogic.Fields, 27, "schema field count")
	for _, field in ipairs({
		"coins",
		"speed",
		"rebirths",
		"cards",
		"upgrades",
		"helpers",
		"packsOpened",
		"carried",
		"plot",
		"units",
		"treadmillLevel",
		"nextUnitUid",
		"audioMuted",
		"audioVolume",
		"audioMusicVolume",
		"audioEffectsVolume",
		"audioAmbienceVolume",
		"slowMode",
		"guided",
		"carriedCard",
		"daily",
	}) do
		local found = false
		for _, name in ipairs(SaveLogic.Fields) do
			if name == field then
				found = true
			end
		end
		check(found, "schema keeps old field " .. field)
	end
end)

-- ===== 2. Schema fill with defaults =====
test("save: empty save fills every field with a safe default", function()
	local data = SaveLogic.sanitize({})
	assertSchema(data, "default")
	eq(data.coins, 0, "coins")
	eq(data.speed, 0, "speed")
	eq(data.rebirths, 0, "rebirths")
	eq(next(data.cards), nil, "cards empty")
	eq(data.upgrades.Treadmill, 0, "Treadmill upgrade")
	eq(data.upgrades.Grip, 0, "Grip upgrade")
	eq(data.upgrades.Luck, 0, "Luck upgrade")
	eq(data.upgrades.Shelf, 0, "Shelf upgrade")
	eq(data.helpers.tier, 0, "helper tier")
	eq(data.packsOpened, 0, "packsOpened")
	eq(#data.carried, 0, "carried empty")
	eq(data.plot, 0, "plot")
	eq(#data.units, 0, "units empty")
	eq(data.treadmillLevel, 0, "treadmillLevel")
	eq(data.nextUnitUid, 1, "nextUnitUid")
	eq(data.audioMuted, false, "audioMuted")
	eq(data.audioVolume, 1, "audioVolume")
	eq(data.carriedCard, "", "carriedCard default")
	eq(data.daily.day, 0, "daily day default")
	eq(data.daily.streak, 0, "daily streak default")
	eq(data.daily.lastSeen, 0, "daily lastSeen default")
	eq(data.slowMode, false, "slowMode")
	eq(data.guided, false, "guided default for a new save")
	local badSlow = SaveLogic.sanitize({ slowMode = "yes" })
	eq(badSlow.slowMode, false, "non-boolean slowMode is false")
end)

test("save: Guided is saved once and legacy saves count as guided", function()
	local fresh = SaveLogic.defaults()
	eq(fresh.guided, false, "new profile starts with guided false")
	eq(SaveLogic.sanitize({}).guided, false, "empty save starts with guided false")
	eq(SaveLogic.sanitize({ guided = false }).guided, false, "explicit guided false kept")
	eq(SaveLogic.sanitize({ guided = true }).guided, true, "explicit guided true kept")
	eq(SaveLogic.sanitize({ guided = "yes" }).guided, false, "non-boolean guided with no progress is false")
	local legacy = SaveLogic.sanitize({ coins = 75, speed = 20, packsOpened = 2 })
	eq(legacy.guided, true, "legacy save with progress counts as guided")
	local roundTrip = SaveLogic.sanitize({ guided = false, packsOpened = 1 })
	eq(roundTrip.guided, false, "explicit guided false survives a save/load round trip")
end)

test("save: partial save keeps known fields and fills the missing ones", function()
	local data = SaveLogic.sanitize({ coins = 75, treadmillLevel = 3, cards = { ["p1-01"] = 2 } })
	assertSchema(data, "partial")
	eq(data.coins, 75, "coins kept")
	eq(data.treadmillLevel, 3, "treadmill level kept")
	eq(data.cards["p1-01"], 2, "saved card kept")
	eq(data.speed, 0, "missing speed filled")
	eq(data.helpers.tier, 0, "missing helper filled")
	eq(data.upgrades.Shelf, 0, "missing upgrades filled")
	eq(data.audioVolume, 1, "missing audio volume filled")
end)

test("save: old save with the existing field names loads all values", function()
	local saved = {
		coins = 1234.5,
		speed = 500,
		rebirths = 3,
		cards = { ["p1-09"] = 2 },
		upgrades = { Treadmill = 2, Grip = 1, Luck = 0, Shelf = 4 },
		helpers = { tier = 2 },
		packsOpened = 7,
		carried = { "p1", "p3" },
		plot = 3,
		units = {
			{ uid = 5, cardId = "p1-06", rarity = "Epic", rank = 2, dx = 4.5, dz = -3, hidden = true },
		},
		treadmillLevel = 7,
		nextUnitUid = 9,
		audioMuted = true,
		audioVolume = 0.35,
		slowMode = true,
	}
	local data = SaveLogic.sanitize(saved)
	assertSchema(data, "old save")
	eq(data.coins, 1234.5, "coins")
	eq(data.speed, 500, "speed")
	eq(data.rebirths, 3, "rebirths")
	eq(data.cards["p1-09"], 2, "cards")
	eq(data.upgrades.Treadmill, 2, "Treadmill")
	eq(data.upgrades.Shelf, 4, "Shelf")
	eq(data.helpers.tier, 2, "helpers")
	eq(data.packsOpened, 7, "packsOpened")
	eq(data.carried[1], "p1", "carried 1")
	eq(data.carried[2], "p3", "carried 2")
	eq(data.plot, 3, "plot")
	eq(#data.units, 1, "unit count")
	eq(data.units[1].uid, 5, "unit uid")
	eq(data.units[1].cardId, "p1-06", "unit card")
	eq(data.units[1].rank, 2, "unit rank")
	eq(data.units[1].dx, 4.5, "unit dx")
	eq(data.units[1].dz, -3, "unit dz")
	eq(data.units[1].hidden, true, "unit hidden")
	eq(data.treadmillLevel, 7, "treadmillLevel")
	eq(data.nextUnitUid, 9, "nextUnitUid")
	eq(data.audioMuted, true, "audioMuted")
	eq(data.audioVolume, 1, "legacy master resets to 1")
	eq(data.audioMusicVolume, 0.35, "legacy audioVolume migrates to music")
	eq(data.audioEffectsVolume, 0.35, "legacy audioVolume migrates to effects")
	eq(data.audioAmbienceVolume, 0.35, "legacy audioVolume migrates to ambience")
	eq(data.slowMode, true, "slowMode saved")
	eq(data.guided, true, "legacy save without Guided loads as guided")
	local reloaded = SaveLogic.sanitize(data)
	eq(reloaded.slowMode, true, "slowMode survives save/load round trip")
	eq(reloaded.guided, true, "guided survives save/load round trip")
end)

-- ===== 3. Unknown field removal =====
test("save: unknown fields and unknown ids are dropped", function()
	local saved = {
		coins = 50,
		hacked = true,
		admin = { level = 99 },
		nested = { { 1, 2, 3 } },
		sessionLock = { job = "other", at = 1 },
		cards = { ["p1-01"] = 3, ["nope-99"] = 5, p2_01 = 2 },
		upgrades = { Treadmill = 1, Fly = 9, SpeedHack = 25 },
		helpers = { tier = 1, bonus = 999 },
		carried = { "p1", "p9", "junk", "p6" },
		units = {
			{ uid = 1, cardId = "p1-01", rank = 1, extra = "drop" },
			{ uid = 2, cardId = "missing", rank = 1 },
			{ uid = 3, cardId = "p2-06", rank = 1, cheat = true },
		},
		plot = 2,
		treadmillLevel = 1,
	}
	local data = SaveLogic.sanitize(saved)
	assertSchema(data, "unknown fields")
	local count = 0
	for _ in pairs(data) do
		count += 1
	end
	eq(count, #SaveLogic.Fields, "profile has only schema fields")
	eq(data.hacked, nil, "unknown flag dropped")
	eq(data.admin, nil, "unknown table dropped")
	eq(data.nested, nil, "unknown array dropped")
	eq(data.sessionLock, nil, "session lock is not part of the profile")
	eq(data.cards["p1-01"], 3, "known card kept")
	eq(data.cards["nope-99"], nil, "unknown card dropped")
	eq(data.cards.p2_01, nil, "near-miss card id dropped")
	eq(data.upgrades.Fly, nil, "unknown upgrade dropped")
	eq(data.upgrades.SpeedHack, nil, "unknown upgrade dropped")
	eq(data.upgrades.Treadmill, 1, "known upgrade kept")
	eq(data.helpers.bonus, nil, "unknown helper field dropped")
	eq(#data.carried, 2, "only real packs kept")
	eq(data.carried[1], "p1", "pack order 1")
	eq(data.carried[2], "p6", "pack order 2")
	eq(#data.units, 2, "unknown card unit dropped")
	eq(data.units[1].extra, nil, "unit extra field dropped")
	eq(data.units[2].cheat, nil, "unit cheat field dropped")
	eq(data.units[2].cardId, "p2-06", "second real unit kept")
end)

-- ===== 4. Number clamping =====
test("save: coins and Speed clamp at or above 0 and stay finite", function()
	local neg = SaveLogic.sanitize({ coins = -50, speed = -10 })
	eq(neg.coins, 0, "negative coins")
	eq(neg.speed, 0, "negative speed")
	local zero = SaveLogic.sanitize({ coins = 0, speed = 0 })
	eq(zero.coins, 0, "zero coins kept")
	eq(zero.speed, 0, "zero speed kept")
	local nan = SaveLogic.sanitize({ coins = 0 / 0, speed = 0 / 0 })
	eq(nan.coins, 0, "NaN coins")
	eq(nan.speed, 0, "NaN speed")
	local inf = SaveLogic.sanitize({ coins = math.huge, speed = -math.huge })
	eq(inf.coins, 0, "infinite coins")
	eq(inf.speed, 0, "negative infinite speed")
	local huge = SaveLogic.sanitize({ coins = 1e30, speed = 1e30 })
	eq(huge.coins, SaveLogic.MaxCoins, "coins clamp at max")
	eq(huge.speed, SaveLogic.MaxSpeed, "speed clamp at max")
	eq(SaveLogic.sanitize({ coins = "lots", speed = true }).coins, 0, "text coins")
end)

test("save: treadmill level clamps inside its table", function()
	eq(SaveLogic.sanitize({ treadmillLevel = 999 }).treadmillLevel, GameConfig.Treadmill.MaxLevel, "too high")
	eq(SaveLogic.sanitize({ treadmillLevel = GameConfig.Treadmill.MaxLevel }).treadmillLevel, 35, "max kept")
	eq(SaveLogic.sanitize({ treadmillLevel = -4 }).treadmillLevel, 0, "negative")
	eq(SaveLogic.sanitize({ treadmillLevel = 3.9 }).treadmillLevel, 3, "floor")
	eq(SaveLogic.sanitize({ treadmillLevel = "x" }).treadmillLevel, 0, "text")
	eq(SaveLogic.sanitize({ treadmillLevel = 0 / 0 }).treadmillLevel, 0, "NaN")
	eq(SaveLogic.sanitize({ treadmillLevel = math.huge }).treadmillLevel, 0, "infinite")
end)

test("save: other numbers, flags and ids clamp to sane ranges", function()
	local data = SaveLogic.sanitize({
		rebirths = -2,
		packsOpened = -5,
		cards = { ["p1-01"] = 2.9, ["p1-02"] = 0, ["p1-03"] = -3, ["p1-04"] = 0 / 0 },
		upgrades = { Treadmill = 99, Grip = -1, Luck = 0 / 0, Shelf = 2.7 },
		helpers = { tier = 99 },
		plot = 99,
		audioMuted = "on",
		audioVolume = 9,
		nextUnitUid = 0 / 0,
	})
	assertSchema(data, "clamp")
	eq(data.rebirths, 0, "negative rebirths")
	eq(data.packsOpened, 0, "negative packsOpened")
	eq(data.cards["p1-01"], 2, "fraction copies floor")
	eq(data.cards["p1-02"], nil, "zero copies dropped")
	eq(data.cards["p1-03"], nil, "negative copies dropped")
	eq(data.cards["p1-04"], nil, "NaN copies dropped")
	eq(data.upgrades.Treadmill, GameConfig.MaxUpgradeLevel, "upgrade capped")
	eq(data.upgrades.Grip, 0, "negative upgrade")
	eq(data.upgrades.Luck, 0, "NaN upgrade")
	eq(data.upgrades.Shelf, 2, "fraction upgrade floor")
	eq(data.helpers.tier, #GameConfig.Helpers, "helper tier capped")
	eq(data.plot, 0, "bad plot becomes 0")
	eq(data.audioMuted, false, "non-boolean mute is false")
	eq(data.audioVolume, 1, "volume above 1 clamps")
	eq(SaveLogic.sanitize({ audioVolume = -3 }).audioMusicVolume, 0, "negative volume clamps")
	eq(SaveLogic.sanitize({ audioVolume = -3 }).audioVolume, 1, "negative legacy master resets to 1")
	eq(SaveLogic.sanitize({ audioVolume = 0 / 0 }).audioVolume, 1, "NaN volume is 1")
	eq(SaveLogic.sanitize({ helpers = { tier = -1 } }).helpers.tier, 0, "negative helper tier")
	eq(SaveLogic.sanitize({ helpers = { tier = 0 / 0 } }).helpers.tier, 0, "NaN helper tier")
	eq(SaveLogic.sanitize({ helpers = { tier = 2.9 } }).helpers.tier, 2, "fraction helper floor")
	eq(SaveLogic.sanitize({ plot = 2.7 }).plot, 2, "plot floor")
	eq(SaveLogic.sanitize({ plot = -1 }).plot, 0, "negative plot")
	eq(SaveLogic.sanitize({ nextUnitUid = 0 / 0 }).nextUnitUid, 1, "NaN next uid")
	eq(SaveLogic.sanitize({ carried = { "p1", "bad", "p6" } }).carried[2], "p6", "bad carried dropped")
end)

test("save: upgrades clamp to their own cap (Luck 8, Grip 4, others 25)", function()
	local data = SaveLogic.sanitize({
		upgrades = { Treadmill = 99, Grip = 99, Luck = 99, Shelf = 99 },
	})
	assertSchema(data, "upgrade caps")
	eq(data.upgrades.Treadmill, 25, "Treadmill capped at 25")
	eq(data.upgrades.Grip, 4, "Grip capped at 4")
	eq(data.upgrades.Luck, 8, "Luck capped at 8")
	eq(data.upgrades.Shelf, 25, "Shelf capped at 25")
	local negative = SaveLogic.sanitize({ upgrades = { Grip = -5, Luck = -2 } })
	eq(negative.upgrades.Grip, 0, "negative Grip clamps to 0")
	eq(negative.upgrades.Luck, 0, "negative Luck clamps to 0")
end)

test("save: unit fields clamp and uids stay unique", function()
	local data = SaveLogic.sanitize({
		units = {
			{ uid = 5, cardId = "p1-09", rank = 99, dx = 500, dz = -500, hidden = "yes" },
			{ uid = 5, cardId = "p1-06", rank = 0, dx = 0 / 0, dz = math.huge, hidden = true },
			{ cardId = "p1-04", rank = 0 / 0, dx = -3, dz = 4 },
			{ cardId = "p1-01", rank = -4, dx = "x" },
		},
	})
	assertSchema(data, "units")
	eq(#data.units, 4, "4 valid units")
	eq(data.units[1].rank, GameConfig.MaxCardRank, "rank capped at 5")
	eq(data.units[1].dx, 16, "dx clamped to plot")
	eq(data.units[1].dz, -16, "dz clamped to plot")
	eq(data.units[1].hidden, false, "non-boolean hidden is false")
	eq(data.units[1].rarity, "Mythic", "rarity from CardData")
	eq(data.units[1].uid, 5, "first uid kept")
	eq(data.units[2].uid, 1, "duplicate uid replaced with first free")
	eq(data.units[2].rank, 1, "rank 0 becomes 1")
	eq(data.units[2].dx, 0, "NaN dx becomes 0")
	eq(data.units[2].dz, 0, "infinite dz becomes 0")
	eq(data.units[2].hidden, true, "hidden true kept")
	eq(data.units[3].uid, 2, "missing uid assigned after first free")
	eq(data.units[3].rank, 1, "NaN rank becomes 1")
	eq(data.units[4].rank, 1, "negative rank becomes 1")
	eq(data.units[4].uid, 3, "next missing uid assigned")
	eq(data.nextUnitUid, 6, "next uid follows highest")
	eq(SaveLogic.sanitize({ nextUnitUid = 50, units = { { uid = 4, cardId = "p1-01" } } }).nextUnitUid, 50, "saved next uid kept")
end)

-- ===== 5. Corrupt input =====
test("save: corrupt input never errors and returns a safe profile", function()
	local inputs = {
		nil,
		true,
		false,
		42,
		"corrupt",
		{},
		{ cards = "x", upgrades = 5, helpers = "y", units = "nope", carried = 7 },
		{ coins = 0 / 0, speed = -math.huge, rebirths = math.huge, treadmillLevel = 0 / 0, plot = 0 / 0 },
		{
			cards = { [1] = 2, p1_01 = 3, ["p1-01"] = 1 / 0 },
			upgrades = { Treadmill = 1 / 0 },
			helpers = { tier = 1 / 0 },
			carried = { { 1 }, "x", "p1" },
			plot = "2",
			audioMuted = 1,
			audioVolume = 1 / 0,
		},
		{
			units = {
				"junk",
				42,
				{ cardId = {}, rank = {}, uid = {} },
				{ cardId = "p1-01", rank = 1 / 0, dx = 0 / 0, dz = -1 / 0, uid = 0 / 0, hidden = {} },
			},
		},
	}
	for index = 1, #inputs do
		local input = inputs[index]
		local ok, data = pcall(SaveLogic.sanitize, input)
		check(ok, "sanitize errored on corrupt input #" .. tostring(index) .. ": " .. tostring(data))
		check(type(data) == "table", "corrupt input #" .. tostring(index) .. " did not return a table")
		assertSchema(data, "corrupt #" .. tostring(index))
	end
	local mixed = SaveLogic.sanitize({
		units = {
			"junk",
			42,
			{ cardId = "p1-01", rank = 1 / 0, dx = 0 / 0, dz = -1 / 0, uid = 0 / 0, hidden = {} },
		},
	})
	eq(#mixed.units, 1, "bad unit entries dropped, real card kept")
	eq(mixed.units[1].cardId, "p1-01", "real card kept")
	eq(mixed.units[1].rank, 1, "infinite rank becomes 1")
	eq(mixed.units[1].dx, 0, "NaN dx becomes 0")
	eq(mixed.units[1].dz, 0, "negative infinite dz becomes 0")
	eq(mixed.units[1].hidden, false, "non-boolean hidden becomes false")
	eq(mixed.units[1].uid, 1, "bad uid replaced")
	local nilData = SaveLogic.sanitize(nil)
	assertSchema(nilData, "nil input")
	eq(SaveLogic.sanitize("corrupt").coins, 0, "text input gives defaults")
end)

-- ===== 6. Unit cap per plot =====
test("save: unit count per plot stays at or under the plot cap", function()
	eq(SaveLogic.PlotUnitCap, 200, "plot unit cap")
	eq(SaveLogic.PlotUnitCap, GameLogic.MaxUnits, "same cap as GameLogic.MaxUnits")
	local saved = { units = {} }
	for i = 1, 260 do
		table.insert(saved.units, { uid = i, cardId = "p1-01", rank = 1, dx = 0, dz = 0 })
	end
	local data = SaveLogic.sanitize(saved)
	assertSchema(data, "unit cap")
	eq(#data.units, SaveLogic.PlotUnitCap, "units clamped to plot cap")
	eq(data.units[200].uid, 200, "last kept unit")
	check(data.units[201] == nil, "units past the cap are dropped")
	eq(data.nextUnitUid, SaveLogic.PlotUnitCap + 1, "next uid after the last kept unit")
	local seen = {}
	for _, unit in ipairs(data.units) do
		check(not seen[unit.uid], "duplicate uid " .. tostring(unit.uid))
		seen[unit.uid] = true
	end
end)

-- ===== 7. Retry schedule =====
test("save: retry schedule is 3 attempts with exponential backoff", function()
	eq(SaveLogic.MaxAttempts, 3, "max attempts")
	eq(SaveLogic.RetryBaseSeconds, 1, "base delay")
	eq(SaveLogic.retryDelay(1), 1, "wait after attempt 1")
	eq(SaveLogic.retryDelay(2), 2, "wait after attempt 2")
	eq(SaveLogic.retryDelay(3), nil, "no wait after the last attempt")
	eq(SaveLogic.retryDelay(4), nil, "no wait past max attempts")
	eq(SaveLogic.retryDelay(0), nil, "attempt 0 has no wait")
	eq(SaveLogic.retryDelay(-1), nil, "negative attempt has no wait")
	eq(SaveLogic.retryDelay("x"), nil, "bad attempt type")
	eq(SaveLogic.retryDelay(0 / 0), nil, "NaN attempt")
	local waits = {}
	for attempt = 1, SaveLogic.MaxAttempts do
		local delay = SaveLogic.retryDelay(attempt)
		if delay ~= nil then
			table.insert(waits, delay)
		end
	end
	eq(#waits, SaveLogic.MaxAttempts - 1, "two waits for three attempts")
	eq(waits[1], 1, "first wait")
	eq(waits[2], 2, "second wait")
	eq(waits[2], waits[1] * 2, "backoff doubles")
end)

-- ===== 8. Budget guard and session lock =====
test("save: budget guard skips only non-critical saves when the budget is low", function()
	eq(SaveLogic.MinSaveBudget, 30, "minimum budget")
	eq(SaveLogic.shouldSkipSave(100, false), false, "plenty of budget")
	eq(SaveLogic.shouldSkipSave(30, false), false, "budget at the limit")
	eq(SaveLogic.shouldSkipSave(29, false), true, "budget below the limit skips")
	eq(SaveLogic.shouldSkipSave(0, false), true, "empty budget skips")
	eq(SaveLogic.shouldSkipSave(5, true), false, "critical save is never skipped")
	eq(SaveLogic.shouldSkipSave(nil, false), false, "unknown budget does not skip")
	eq(SaveLogic.shouldSkipSave(0 / 0, false), false, "NaN budget does not skip")
end)

test("save: session lock helpers detect own, other and stale locks", function()
	eq(SaveLogic.LockTimeoutSeconds, 180, "lock timeout")
	check(SaveLogic.isMyLock({ job = "A", at = 1000 }, "A"), "own lock")
	check(not SaveLogic.isMyLock({ job = "B", at = 1000 }, "A"), "other lock")
	check(not SaveLogic.isMyLock(nil, "A"), "no lock")
	check(not SaveLogic.isMyLock({ job = "A" }, ""), "empty job id is never mine")
	check(SaveLogic.isLockedByOther({ job = "B", at = 1000 }, "A", 1010), "fresh other lock blocks")
	check(not SaveLogic.isLockedByOther({ job = "A", at = 1000 }, "A", 1010), "own lock does not block")
	check(not SaveLogic.isLockedByOther({ job = "B", at = 1000 }, "A", 1000 + 180), "stale lock is free")
	check(not SaveLogic.isLockedByOther(nil, "A", 1010), "missing lock is free")
	check(not SaveLogic.isLockedByOther({ job = 5, at = 1000 }, "A", 1010), "broken job is free")
	check(not SaveLogic.isLockedByOther({ job = "B" }, "A", 1010), "broken time is free")
	check(not SaveLogic.lockRefreshDue(1000, 1089), "lock refresh not due early")
	check(SaveLogic.lockRefreshDue(1000, 1090), "lock refresh due at half timeout")
	check(SaveLogic.lockRefreshDue(nil, 1000), "unknown lock time needs refresh")
end)

test("save: two sessions on the same server use different session ids", function()
	eq(SaveLogic.makeSessionId("J", 1, 1000), "J:1:1000", "session id format")
	eq(SaveLogic.makeSessionId(nil, 0 / 0, nil), string.format("%s:%d:%d", "", 0, 0), "bad session id parts become safe values")
	local lockA = { job = "J", sid = "J:1:1000", at = 1000 }
	check(SaveLogic.isMyLock(lockA, "J", "J:1:1000"), "first session owns its lock")
	check(not SaveLogic.isMyLock(lockA, "J", "J:2:1000"), "second session does not own the first lock")
	check(not SaveLogic.isLockedByOther(lockA, "J", 1010, "J:1:1000"), "owner is not blocked")
	check(SaveLogic.isLockedByOther(lockA, "J", 1010, "J:2:1000"), "second session same job is blocked")
	check(
		not SaveLogic.isLockedByOther(lockA, "J", 1000 + SaveLogic.LockTimeoutSeconds, "J:2:1000"),
		"stale lock of the other session is free"
	)
	check(
		SaveLogic.isLockedByOther({ job = "OTHER", at = 1000 }, "J", 1010, "J:2:1000"),
		"fresh lock from another server still blocks"
	)
	check(SaveLogic.isMyLock({ job = "J", at = 1000 }, "J", "J:2:1000"), "legacy lock without sid matches the job")
	local existing = { coins = 100, sessionLock = lockA }
	local snapshot = SaveLogic.sanitize({ coins = 50 })
	local blockedOk, blockedReason = SaveLogic.shouldAcceptSave(existing, snapshot, "J", "J:2:1000")
	check(not blockedOk, "second session cannot overwrite the first session lock")
	eq(blockedReason, "session lock is held by another server", "blocked reason")
	local ownOk = SaveLogic.shouldAcceptSave(existing, snapshot, "J", "J:1:1000")
	check(ownOk, "session that owns the lock can save")
end)

test("save: carried card survives sanitize and bad ids are cleared", function()
	eq(SaveLogic.sanitize({ carriedCard = "p1-01" }).carriedCard, "p1-01", "valid carried card kept")
	eq(SaveLogic.sanitize({ carriedCard = "not-a-card" }).carriedCard, "", "bad carried card cleared")
	eq(SaveLogic.sanitize({ carriedCard = 42 }).carriedCard, "", "non-string carried card cleared")
	eq(SaveLogic.sanitize({}).carriedCard, "", "missing carried card empty")
	local saved = SaveLogic.sanitize({ carriedCard = "p1-02", coins = 12 })
	local round = SaveLogic.sanitize(saved)
	eq(round.carriedCard, "p1-02", "carried card round-trips through sanitize")
end)

test("save: treadmill level and units round-trip unchanged through sanitize", function()
	local saved = SaveLogic.sanitize({
		coins = 500,
		treadmillLevel = 7,
		nextUnitUid = 9,
		units = {
			{ uid = 3, cardId = "p1-01", rank = 2, dx = 4, dz = -4 },
			{ uid = 4, cardId = "p1-02", rank = 1, dx = 0, dz = 0 },
		},
	})
	local again = SaveLogic.sanitize(saved)
	eq(again.treadmillLevel, 7, "treadmill level kept")
	eq(#again.units, 2, "unit count kept")
	eq(again.units[1].uid, 3, "unit uid kept")
	eq(again.units[1].cardId, "p1-01", "unit card kept")
	eq(again.units[1].rank, 2, "unit rank kept")
	eq(again.units[2].rank, 1, "second unit rank kept")
	eq(again.nextUnitUid, 9, "next unit uid kept")
	eq(again.coins, 500, "coins kept")
end)

-- ===== 9. Source wiring in the place scripts =====
test("save: GameServer uses SaveLogic, UpdateAsync, retries, budget guard and releases data", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("SaveLogic"))',
		"DataStoreService:GetDataStore(SaveLogic.DataStoreName)",
		"local function readSaveBudget()",
		"Enum.DataStoreRequestType.StandardWrite",
		"SaveLogic.sanitize(",
		"store:UpdateAsync(",
		"SaveLogic.isLockedByOther(doc.sessionLock, jobId, os.time(), session.sid)",
		"SaveLogic.isMyLock(",
		"SaveLogic.retryDelay(attempt)",
		"SaveLogic.shouldSkipSave(budget, critical)",
		"SaveLogic.lockRefreshDue(session.lockAt, os.time())",
		"SaveLogic.MaxAttempts",
		"SaveLogic.SaveIntervalSeconds",
		"session.loadFailed = true",
		"if not session or not session.loaded or session.loadFailed then",
		"[SaveData] Load failed for ",
		"[SaveData] Refused ",
		"[SaveData] Skipped ",
		"session.released = true",
		"playerData[player] = nil",
		"saveSessions[player] = nil",
		"lastGateNotice[player] = nil",
		"releaseSessionLock(player, session)",
		"local function shutdownSave()",
		'saveData(player, { critical = true, reason = "pack_open" })',
		'saveData(player, { critical = true, reason = "upgrade" })',
		'saveData(player, { critical = true, reason = "rebirth" })',
		'saveData(player, { critical = true, reason = "helper" })',
		'saveData(player, { critical = false, reason = "autosave" })',
		'sid = SaveLogic.makeSessionId(jobId, sessionSeq, os.time())',
		"SaveLogic.shouldAcceptSave(old, out, jobId, sid)",
		"out.sessionLock = { job = jobId, sid = sid, at = os.time() }",
		"SaveLogic.isMyLock(old.sessionLock, jobId, session.sid)",
		"SaveLogic.isLockedByOther(doc.sessionLock, jobId, os.time(), session.sid)",
		"session.deferred = true",
		"session.deferredReason = reason",
		"task.delay(SaveLogic.BudgetRetrySeconds, function()",
		"if session.released or saveSessions[player] ~= session then",
		"if not session.deferred then",
		"session.deferred = false",
	}) do
		check(string.find(gs, needle, 1, true) ~= nil, "GameServer is missing: " .. needle)
	end
	check(string.find(gs, "store:SetAsync", 1, true) == nil, "GameServer must not use SetAsync")
	check(string.find(gs, "store:GetAsync", 1, true) == nil, "GameServer must not use GetAsync")
end)

test("save: budget-skipped saves are queued and retried after 30 s", function()
	eq(SaveLogic.BudgetRetrySeconds, 30, "budget retry delay")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local skipAt = string.find(gs, "if SaveLogic.shouldSkipSave(budget, critical) then", 1, true)
	local retryAt = string.find(gs, "task.delay(SaveLogic.BudgetRetrySeconds", 1, true)
	local clearAt = string.find(gs, "session.deferred = false", 1, true)
	check(skipAt ~= nil and retryAt ~= nil and clearAt ~= nil, "budget skip, retry and clear exist")
	check(skipAt < retryAt, "retry schedule is inside the budget-skip path")
	check(retryAt < clearAt, "retry is scheduled before a later save clears the deferred flag")
end)

test("save: failed load keeps the loaded session unsavable and skips shutdown", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local failAt = string.find(gs, "session.loadFailed = true", 1, true)
	local refuseAt = string.find(gs, "if not session or not session.loaded or session.loadFailed then", 1, true)
	local shutdownAt = string.find(gs, "if session and not session.loadFailed and store and not session.localOnly then", 1, true)
	check(failAt ~= nil and refuseAt ~= nil, "failed-load guard and refuse path exist")
	check(failAt < refuseAt, "loadFailed is set before saveData checks it")
	check(shutdownAt ~= nil, "shutdown skips a failed-load session")
end)

test("save: leave during carry keeps the card and leave during hatch cancels it without a unit", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	for _, needle in ipairs({
		'pdata.carriedCard = card.id',
		'saveData(player, { critical = true, reason = "steal" })',
		'data.carriedCard = ""',
		'player:SetAttribute("CarryingCardId", savedCard.id)',
		"local function grantHatchUnit(data, hatch, dx, dz)",
	}) do
		check(string.find(hs, needle, 1, true) ~= nil, "HatchServer is missing: " .. needle)
	end
	local removeAt = string.find(hs, "api.onPlayerRemoving = function(player)", 1, true)
	check(removeAt ~= nil, "onPlayerRemoving exists")
	local removeBody = string.sub(hs, removeAt :: number, (removeAt :: number) + 2000)
	local grantAt = string.find(removeBody, "grantHatchUnit", 1, true)
	local cancelAt = string.find(removeBody, "hatch.cancelled = true", 1, true)
	local destroyAt = string.find(removeBody, "hatch.anchor:Destroy()", 1, true)
	check(grantAt == nil, "leave must not grant a unit before the 30 s hatch finished")
	check(cancelAt ~= nil and destroyAt ~= nil, "leave cancels and destroys the hatch")
	check(cancelAt < destroyAt, "hatch is marked cancelled before its anchor is destroyed")
end)

test("save: HatchServer and TreadmillServer mark critical and non-critical saves", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	for _, needle in ipairs({
		'saveData(player, { critical = true, reason = "hatch" })',
		'saveData(player, { critical = false, reason = "unit_visibility" })',
		'saveData(player, { critical = true, reason = "sell" })',
	}) do
		check(string.find(hs, needle, 1, true) ~= nil, "HatchServer is missing: " .. needle)
	end
	local ts = readExtracted("ServerScriptService.TreadmillServer.luau")
	check(
		string.find(ts, 'saveData(player, { critical = true, reason = "treadmill" })', 1, true) ~= nil,
		"TreadmillServer is missing the treadmill upgrade save"
	)
end)

test("0.113.0 retention: old saves migrate to v2 with bestSpeed equal to current Speed", function()
	eq(SaveLogic.SaveVersion, 2, "save version bumped to 2")
	local defaults = SaveLogic.defaults()
	eq(defaults.saveVersion, 2, "new save writes saveVersion 2")
	eq(defaults.bestSpeed, 0, "new save bestSpeed 0")
	local old = SaveLogic.sanitize({ speed = 420, coins = 90 })
	eq(old.saveVersion, 2, "old save without saveVersion migrates to 2")
	eq(old.bestSpeed, 420, "missing bestSpeed starts at current Speed")
	eq(old.speed, 420, "current Speed kept")
	eq(old.coins, 90, "coins kept")
	local oldHigh = SaveLogic.sanitize({ saveVersion = 1, speed = 50, bestSpeed = 700, coins = 300 })
	eq(oldHigh.saveVersion, 2, "v1 save migrates to 2")
	eq(oldHigh.bestSpeed, 700, "saved bestSpeed above current Speed is preserved")
	eq(oldHigh.coins, 300, "v1 coins kept")
	local lower = SaveLogic.sanitize({ speed = 800, bestSpeed = 100 })
	eq(lower.bestSpeed, 800, "bestSpeed never falls below current Speed")
	local bad = SaveLogic.sanitize({ speed = 123, bestSpeed = "bad" })
	eq(bad.bestSpeed, 123, "invalid bestSpeed falls back to current Speed")
	local negative = SaveLogic.sanitize({ speed = 200, bestSpeed = -50 })
	eq(negative.bestSpeed, 200, "negative bestSpeed falls back to current Speed")
end)

print("")
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("FAILED: " .. f)
	end
	process.exit(1)
end
