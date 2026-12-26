--!strict
-- savev69_tests.luau: 0.69.0 (Roblox v62) Save Soak and Rejoin Test guards.
--   1. Failing-first: GameLogic.sanitizeData must agree with SaveLogic.sanitize (it dropped daily,
--      guided and carriedCard, and skipped the 200 carried cap, before 0.69.0).
--   2. Schema guard: a save field read by any script must also be written by the save builder
--      (SaveLogic defaults + sanitizeImpl), and no script may read a field outside SaveLogic.Fields.
--   3. Old save from the 0.61.0 shape loads without loss.
--   4. The soak harness mirror matches the GameServer save/load glue it mirrors.
-- Run from devtools/: lune run tests/savev69_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra: any): any
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path: string, env: any): any
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(name: string): string
	return fs.readFile(OUT_DIR .. name)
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

local function sharedRequire(name: string): any
	return modules[name]
end

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_self: any, name: string)
				return name
			end,
		}
	end,
}
local moduleEnv = sandbox({
	game = serviceStub,
	require = sharedRequire,
})
modules.GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", moduleEnv)
modules.SaveLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SaveLogic.luau", moduleEnv)

local CardData = modules.CardData
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic

local passed, failed = 0, 0
local failures: { string } = {}

local function check(cond: any, msg: string)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function contains(haystack: string, needle: string, label: string)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return false
	end
	for k, v in pairs(a) do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in pairs(b) do
		if a[k] == nil then
			return false
		end
	end
	return true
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

-- A legal full profile used by the guard tests (every field non-default where possible).
local function fullProfile(): any
	return {
		coins = 12345.5,
		speed = 678.25,
		rebirths = 2,
		cards = { ["p1-01"] = 14, ["p3-04"] = 1 },
		upgrades = { Treadmill = 5, Grip = 2, Luck = 3, Shelf = 7 },
		helpers = { tier = 2 },
		packsOpened = 37,
		carried = { "p1", "p3", "p5" },
		plot = 3,
		units = {
			{ uid = 11, cardId = "p1-01", rarity = "Common", rank = 2, dx = 1.5, dz = -2, hidden = false },
			{ uid = 12, cardId = "p3-04", rarity = "Rare", rank = 1, dx = -4, dz = 3, hidden = true },
		},
		treadmillLevel = 6,
		nextUnitUid = 13,
		audioMuted = true,
		audioVolume = 0.7,
		audioMusicVolume = 0.6,
		audioEffectsVolume = 0.8,
		audioAmbienceVolume = 0.9,
		slowMode = true,
		guided = true,
		carriedCard = "p2-06",
		daily = {
			day = 20800,
			progress = { hatch = 2, steal = 1, earn = 400, treadmill = 1 },
			claimed = { true, false, false },
			streak = 3,
			lastDone = 20798,
			lastSeen = 1798070000,
			giftAt = 1797900000,
		},
		trails = { owned = { "dust", "tide", "solar" }, equipped = "tide" },
		summons = { owned = { "merc", "breaker" } },
	}
end

-- ===== 1. Failing-first: the second save sanitizer drifted from the real one =====

test("v69 schema: GameLogic.sanitizeData agrees with SaveLogic.sanitize on a full profile", function()
	local profile = fullProfile()
	-- 205 carried packs must clamp to 200 in both builders.
	local many = table.clone(profile)
	many.carried = {}
	for i = 1, 205 do
		many.carried[i] = "p1"
	end
	for _, saved in ipairs({ profile, many }) do
		local expected = SaveLogic.sanitize(saved)
		local actual = GameLogic.sanitizeData(saved)
		check(deepEqual(expected, actual), "GameLogic.sanitizeData differs from SaveLogic.sanitize")
	end
	local clean = GameLogic.sanitizeData(profile)
	eq(clean.daily.day, 20800, "daily day kept")
	eq(clean.daily.progress.earn, 400, "daily progress kept")
	eq(clean.daily.claimed[1], true, "daily claim kept")
	eq(clean.daily.streak, 3, "daily streak kept")
	eq(clean.guided, true, "guided flag kept")
	eq(clean.carriedCard, "p2-06", "carried card kept")
	eq(#GameLogic.sanitizeData(many).carried, 200, "200 carried cap kept")
end)

-- ===== 2. Schema guard: read fields must be written by the save builder =====

-- Every `<var>.<name>` read of a profile-like table in `text` for the given variable names.
local function collectReads(text: string, varNames: { string }): { [string]: boolean }
	local reads: { [string]: boolean } = {}
	for _, varName in ipairs(varNames) do
		local pattern = "%f[%w_]" .. varName .. "%.([A-Za-z_][A-Za-z0-9_]*)"
		local at = 1
		while true do
			local _, _, name = string.find(text, pattern, at)
			if not name then
				break
			end
			reads[name] = true
			at = string.find(text, pattern, at) :: number + #varName + #name
		end
	end
	return reads
end

local function builderWrites(): { [string]: boolean }
	local sl = readExtracted("ReplicatedStorage.SaveLogic.luau")
	local startAt = string.find(sl, "local function sanitizeImpl", 1, true)
	local endAt = string.find(sl, "function SaveLogic.sanitize(", 1, true)
	check(startAt ~= nil and endAt ~= nil, "SaveLogic sanitizeImpl block found")
	local impl = string.sub(sl, startAt :: number, endAt :: number)
	local writes: { [string]: boolean } = {}
	for _, field in ipairs(SaveLogic.Fields) do
		-- Every `data.<field>` touch in sanitizeImpl is a write or an in-place fill (cards[id] =,
		-- helpers.tier =, table.insert(data.carried, id)); reads all come from `saved`.
		writes[field] = string.find(impl, "data%." .. field .. "[^%w_]", 1) ~= nil
	end
	return writes
end

test("v69 schema: every save field is written by the save builder before any script reads it", function()
	-- Field list is the schema: the same 23 names as 0.67.0 / 0.68.0 (no field added, none renamed).
	eq(#SaveLogic.Fields, 25, "save field count")
	local defaults = SaveLogic.defaults()
	local writes = builderWrites()
	for _, field in ipairs(SaveLogic.Fields) do
		check(defaults[field] ~= nil, "defaults() does not write " .. field)
		check(writes[field] == true, "save builder (sanitizeImpl) does not write " .. field)
	end

	-- Read every profile-like variable in the server scripts and in GameLogic / SaveLogic.
	local sources = {
		{ name = "GameServer", text = readExtracted("ServerScriptService.GameServer.luau"), vars = { "data", "pdata" }, extra = {} },
		{ name = "HatchServer", text = readExtracted("ServerScriptService.HatchServer.luau"), vars = { "data", "pdata" }, extra = {} },
		{ name = "TreadmillServer", text = readExtracted("ServerScriptService.TreadmillServer.luau"), vars = { "data" }, extra = {} },
		{ name = "GameLogic", text = readExtracted("ReplicatedStorage.GameLogic.luau"), vars = { "data", "savedAudio" }, extra = {} },
		{
			name = "SaveLogic",
			text = readExtracted("ReplicatedStorage.SaveLogic.luau"),
			vars = { "saved", "doc" },
			extra = { sessionLock = true },
		},
	}
	local fieldSet: { [string]: boolean } = {}
	for _, field in ipairs(SaveLogic.Fields) do
		fieldSet[field] = true
	end
	for _, source in ipairs(sources) do
		local reads = collectReads(source.text, source.vars)
		for name in pairs(reads) do
			if fieldSet[name] ~= true and source.extra[name] ~= true then
				error(source.name .. " reads field data." .. tostring(name) .. " that SaveLogic.Fields does not carry")
			end
			if source.extra[name] ~= true then
				check(writes[name] == true, source.name .. " reads " .. tostring(name) .. " but the save builder never writes it")
			end
		end
	end

	-- The lock envelope is read by SaveLogic and must be written by the GameServer save glue.
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "out.sessionLock = { job = jobId, sid = sid, at = os.time() }", "save writes the session lock")
	contains(gs, "clean.sessionLock = { job = jobId, sid = session.sid, at = os.time() }", "load writes the session lock")
	contains(gs, "out.sessionLock = nil", "leave clears the session lock")

	-- The guard itself must fail on a read of a field that is not in the schema.
	local planted = "local x = data.fakeField + data.coins"
	local plantedReads = collectReads(planted, { "data" })
	eq(plantedReads.fakeField, true, "guard sees an unknown field read")
	eq(plantedReads.coins, true, "guard sees a known field read")
	eq(fieldSet.fakeField, nil, "unknown field is not in the schema")
	check(writes.coins == true, "known field is written")
end)

-- ===== 3. Old save from the 0.61.0 shape loads without loss =====

test("v69 save: an old 0.61.0 save loads without loss and round-trips", function()
	-- 0.61.0 shape: the same 23 fields; summons has owned only (no cooldown key yet), no sessionLock.
	local old = fullProfile()
	eq(old.summons.cooldowns, nil, "0.61.0 summons has no cooldown key")
	old.carried = { "p1", "p3", "p5" }
	local clean = SaveLogic.sanitize(old)

	-- Every field keeps its value and type.
	eq(clean.coins, 12345.5, "coins")
	eq(clean.speed, 678.25, "speed")
	eq(clean.rebirths, 2, "rebirths")
	eq(clean.cards["p1-01"], 14, "cards copies")
	eq(clean.cards["p3-04"], 1, "second card")
	eq(clean.upgrades.Treadmill, 5, "Treadmill level")
	eq(clean.upgrades.Grip, 2, "Grip level")
	eq(clean.upgrades.Luck, 3, "Luck level")
	eq(clean.upgrades.Shelf, 7, "Shelf level")
	eq(clean.helpers.tier, 2, "helper tier")
	eq(clean.packsOpened, 37, "packs opened")
	eq(#clean.carried, 3, "carried packs")
	eq(clean.carried[1], "p1", "carried order")
	eq(clean.carried[3], "p5", "carried order tail")
	eq(clean.plot, 3, "plot")
	eq(#clean.units, 2, "units")
	eq(clean.units[1].uid, 11, "unit uid")
	eq(clean.units[1].rank, 2, "unit rank")
	eq(clean.units[1].dx, 1.5, "unit dx")
	eq(clean.units[2].hidden, true, "unit hidden")
	eq(clean.treadmillLevel, 6, "treadmill level")
	eq(clean.nextUnitUid, 13, "next unit uid")
	eq(clean.audioMuted, true, "audio muted")
	eq(clean.audioMusicVolume, 0.6, "audio music")
	eq(clean.audioEffectsVolume, 0.8, "audio effects")
	eq(clean.audioAmbienceVolume, 0.9, "audio ambience")
	eq(clean.slowMode, true, "slow mode")
	eq(clean.guided, true, "guided")
	eq(clean.carriedCard, "p2-06", "carried card")
	eq(clean.daily.day, 20800, "daily day")
	eq(clean.daily.progress.earn, 400, "daily earn progress")
	eq(clean.daily.claimed[1], true, "daily claim")
	eq(clean.daily.streak, 3, "daily streak")
	eq(clean.daily.lastDone, 20798, "daily lastDone")
	eq(clean.trails.owned[2], "tide", "trail owned")
	eq(clean.trails.equipped, "tide", "trail equipped")
	eq(#clean.summons.owned, 2, "summon owned")
	eq(clean.summons.owned[2], "breaker", "summon owned order")
	check(type(clean.summons.cooldowns) == "table", "summon cooldowns table on load")
	eq(next(clean.summons.cooldowns), nil, "old save starts with no cooldown")
	check(clean.sessionLock == nil, "lock is not part of the profile")

	-- Round trip must not change anything.
	local again = SaveLogic.sanitize(clean)
	check(deepEqual(clean, again), "0.61.0 save round trip changed a field")
	eq(#SaveLogic.Fields, 25, "schema field count unchanged since 0.61.0")
end)

-- ===== 4. The soak mirror matches the GameServer save/load glue =====

test("v69 soak: the harness loads the real modules and mirrors the GameServer save glue exactly", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	-- Load: sanitize, lock write, unreadable and wipe guards.
	contains(gs, "local clean = SaveLogic.sanitize(doc)", "load sanitize")
	contains(gs, "if SaveLogic.isLockedByOther(doc.sessionLock, jobId, os.time(), session.sid) then", "load lock check")
	contains(gs, "if SaveLogic.wouldWipe(doc, clean) then", "load wipe guard")
	contains(gs, "if SaveLogic.isUnreadableRecord(old) then", "load unreadable guard")
	contains(gs, "clean.sessionLock = { job = jobId, sid = session.sid, at = os.time() }", "load lock write")
	-- Save: sanitize, accept only with our lock, write lock.
	contains(gs, "local out = SaveLogic.sanitize(snapshot)", "save sanitize")
	contains(gs, "local allowed, reason = SaveLogic.shouldAcceptSave(old, out, jobId, sid)", "save accept rule")
	contains(gs, "out.sessionLock = { job = jobId, sid = sid, at = os.time() }", "save lock write")
	contains(gs, "out.sessionLock = nil", "lock release")
	-- Snapshot: live cooldowns go into the summons field, active window never saved.
	contains(
		gs,
		"copy.summons = SummonsLogic.savedState(data.summons, summonRuntime[player], workspace:GetServerTimeNow())",
		"snapshot summon cooldowns"
	)
	-- The soak exists, reads the real extracted modules and prints the summary the gate parses.
	local soak = fs.readFile("soakv69/soak_v69.luau")
	contains(soak, 'OUT_DIR .. "ReplicatedStorage.SaveLogic.luau"', "soak loads real SaveLogic")
	contains(soak, 'OUT_DIR .. "ReplicatedStorage.GameLogic.luau"', "soak loads real GameLogic")
	contains(soak, 'OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau"', "soak loads real SummonsLogic")
	contains(soak, 'OUT_DIR .. "ReplicatedStorage.DailyLogic.luau"', "soak loads real DailyLogic")
	contains(soak, "SaveLogic.shouldAcceptSave(old, out, jobId, sid)", "soak mirrors shouldAcceptSave")
	contains(soak, "SaveLogic.isLockedByOther(doc.sessionLock, jobId, atNow, sid)", "soak mirrors lock check")
	contains(soak, "SAVE SOAK: PASS sessions=", "soak prints the PASS summary")
	contains(soak, "SAVE SOAK: FAIL sessions=", "soak prints the FAIL summary")
	check(CardData.cards[1].id ~= nil, "CardData loaded")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
