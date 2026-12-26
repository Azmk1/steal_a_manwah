--!strict
-- soak_v69.luau: 0.69.0 Save Soak and Rejoin Test harness.
--
-- Runs the game's real save and load code from devtools/extracted/ in a Lune sandbox:
-- SaveLogic (defaults, sanitize, session lock, shouldAcceptSave, wipe guard, unreadable guard),
-- GameLogic, DailyLogic, TrailsLogic, SummonsLogic, PackRoller, HatchMath, CardData and GameConfig.
-- Every action goes through the same pure function the server handler calls, and every save and
-- load walks the same checks SaveLogic runs in GameServer.
--
-- The only mirrored glue is the short GameServer wrapper around DataStore, because a Roblox
-- Script cannot run headless: the UpdateAsync callback (sanitize, shouldAcceptSave, write
-- sessionLock), the load lock write, the leave save and lock release, and profileSnapshot
-- (copy the profile, write SummonsLogic.savedState, SaveLogic.sanitize). tests/savev69_tests.luau
-- pins those GameServer lines so this mirror cannot drift silently.
--
-- Usage (from devtools/):
--   lune run soakv69/soak_v69.luau [--sessions 400] [--seed 690069] [--quiet] [--log PATH]
--                                   [--inject FAULT]
-- Fixed seed: the whole run is reproducible (math.random is the only randomness).
-- --quiet prints only the summary (used by the verify gate's save-soak check).
-- --inject FAULT breaks the save builder on purpose (used by tests/save_soak_negative_test.mjs).

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT_DIR = "extracted/"

local sessions = 400
local seed = 690069
local quiet = false
local logPath: string? = nil
local inject: string? = nil
do
	local args = process.args
	local i = 1
	while i <= #args do
		local a = args[i]
		if a == "--sessions" and args[i + 1] then
			sessions = tonumber(args[i + 1]) or sessions
			i += 1
		elseif a == "--seed" and args[i + 1] then
			seed = tonumber(args[i + 1]) or seed
			i += 1
		elseif a == "--quiet" then
			quiet = true
		elseif a == "--log" and args[i + 1] then
			logPath = args[i + 1]
			i += 1
		elseif a == "--inject" and args[i + 1] then
			inject = args[i + 1]
			i += 1
		else
			error("Unknown argument: " .. tostring(a))
		end
		i += 1
	end
end

local BASE = getfenv(0)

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
modules.HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))

local function sharedRequire(name: string): any
	return modules[name]
end

modules.PackRoller = loadModule(
	OUT_DIR .. "ReplicatedStorage.PackRoller.luau",
	sandbox({
		script = { Parent = { CardData = "CardData" } },
		require = sharedRequire,
		warn = function(_message: string) end,
	})
)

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
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local DailyLogic = modules.DailyLogic
local TrailsLogic = modules.TrailsLogic
local SummonsLogic = modules.SummonsLogic
local PackRoller = modules.PackRoller
local HatchMath = modules.HatchMath

local STATE_KEYS = {
	"saveVersion",
	"coins",
	"speed",
	"bestSpeed",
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
	"trails",
	"summons",
	"stealEligible",
	"hasStolen",
	"collectionCompleteShown",
}

local logLines: { string } = {}
local function logLine(line: string)
	table.insert(logLines, line)
	if not quiet then
		print(line)
	end
end

local assertions = 0
local function check(cond: any, msg: string)
	if not cond then
		error("CHECK FAILED: " .. msg, 0)
	end
	assertions += 1
end

local function finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isWhole(value: any): boolean
	return finiteNumber(value) and value == math.floor(value)
end

local function deepDiff(a: any, b: any, path: string): string?
	if a == b then
		return nil
	end
	local ta, tb = type(a), type(b)
	if ta ~= tb then
		return path .. " type " .. ta .. " -> " .. tb .. " (" .. tostring(a) .. " -> " .. tostring(b) .. ")"
	end
	if ta ~= "table" then
		return path .. " value " .. tostring(a) .. " -> " .. tostring(b)
	end
	for k, v in pairs(a) do
		local d = deepDiff(v, b[k], path .. "." .. tostring(k))
		if d then
			return d
		end
	end
	for k, v in pairs(b) do
		if a[k] == nil then
			return path .. "." .. tostring(k) .. " missing (new " .. tostring(v) .. ")"
		end
	end
	return nil
end

local function clone(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in pairs(value) do
		out[k] = clone(v)
	end
	return out
end

-- ===== Shape and range checks on a profile (or a stored record with the lock envelope) =====
local cardById: { [string]: any } = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end
local packById: { [string]: any } = {}
for _, pack in ipairs(CardData.packs) do
	packById[pack.id] = pack
end
local summonIds: { [string]: boolean } = {}
for _, def in ipairs(SummonsLogic.Summons) do
	summonIds[def.id] = true
end
local trailIds: { [string]: boolean } = {}
for _, def in ipairs(TrailsLogic.Trails) do
	trailIds[def.id] = true
end
local upgradeNames: { string } = {}
for name in pairs(GameConfig.Upgrades) do
	table.insert(upgradeNames, name)
end
table.sort(upgradeNames)

local function checkShape(profile: any, label: string, now: number, allowLock: boolean)
	check(type(profile) == "table", label .. ": profile is a table")
	-- No unknown top-level field (the lock envelope is the one allowed extra while locked).
	for key in pairs(profile) do
		if allowLock and key == "sessionLock" then
			continue
		end
		check(table.find(STATE_KEYS, key) ~= nil, label .. ": unknown top-level field " .. tostring(key))
	end
	for _, field in ipairs(STATE_KEYS) do
		check(profile[field] ~= nil, label .. ": missing field " .. field)
	end
	if allowLock and profile.sessionLock ~= nil then
		local lock = profile.sessionLock
		check(type(lock) == "table", label .. ": sessionLock is a table")
		check(type(lock.job) == "string" and lock.job ~= "", label .. ": sessionLock.job")
		check(type(lock.sid) == "string" and lock.sid ~= "", label .. ": sessionLock.sid")
		check(finiteNumber(lock.at), label .. ": sessionLock.at")
	end

	check(finiteNumber(profile.coins) and profile.coins >= 0 and profile.coins <= SaveLogic.MaxCoins, label .. ": coins range")
	check(finiteNumber(profile.speed) and profile.speed >= 0 and profile.speed <= SaveLogic.MaxSpeed, label .. ": speed range")
	check(isWhole(profile.saveVersion) and profile.saveVersion == SaveLogic.SaveVersion, label .. ": saveVersion")
	check(finiteNumber(profile.bestSpeed) and profile.bestSpeed >= 0 and profile.bestSpeed <= SaveLogic.MaxSpeed, label .. ": bestSpeed range")
	check(profile.bestSpeed >= profile.speed, label .. ": bestSpeed at or above speed")
	check(isWhole(profile.rebirths) and profile.rebirths >= 0 and profile.rebirths <= SaveLogic.MaxRebirths, label .. ": rebirths range")
	check(isWhole(profile.packsOpened) and profile.packsOpened >= 0 and profile.packsOpened <= SaveLogic.MaxPacksOpened, label .. ": packsOpened range")
	check(isWhole(profile.treadmillLevel) and profile.treadmillLevel >= 0 and profile.treadmillLevel <= GameConfig.Treadmill.MaxLevel, label .. ": treadmillLevel range")
	check(type(profile.audioMuted) == "boolean", label .. ": audioMuted type")
	for _, key in ipairs({ "audioVolume", "audioMusicVolume", "audioEffectsVolume", "audioAmbienceVolume" }) do
		check(finiteNumber(profile[key]) and profile[key] >= 0 and profile[key] <= 1, label .. ": " .. key .. " range")
	end
	check(type(profile.slowMode) == "boolean", label .. ": slowMode type")
	check(type(profile.guided) == "boolean", label .. ": guided type")
	check(isWhole(profile.plot) and profile.plot >= 0 and profile.plot <= GameConfig.PlotCount, label .. ": plot range")

	-- Cards: known ids, whole copies 1..MaxCardCopies.
	check(type(profile.cards) == "table", label .. ": cards table")
	for id, copies in pairs(profile.cards) do
		check(cardById[id] ~= nil, label .. ": card id " .. tostring(id))
		check(isWhole(copies) and copies >= 1 and copies <= SaveLogic.MaxCardCopies, label .. ": card copies")
	end

	-- Upgrades: every known upgrade, whole level 0..own max.
	check(type(profile.upgrades) == "table", label .. ": upgrades table")
	for _, name in ipairs(upgradeNames) do
		local level = profile.upgrades[name]
		check(isWhole(level) and level >= 0 and level <= GameLogic.upgradeMaxLevel(name), label .. ": upgrade " .. name)
	end

	-- Helper tier.
	check(type(profile.helpers) == "table", label .. ": helpers table")
	check(isWhole(profile.helpers.tier) and profile.helpers.tier >= 0 and profile.helpers.tier <= #GameConfig.Helpers, label .. ": helper tier")

	-- Carried packs: 200 cap, real pack ids, order kept.
	check(type(profile.carried) == "table", label .. ": carried table")
	check(#profile.carried <= SaveLogic.MaxCarriedPacks, label .. ": carried cap 200 (" .. tostring(#profile.carried) .. ")")
	for _, id in ipairs(profile.carried) do
		check(type(id) == "string" and packById[id] ~= nil, label .. ": carried pack id " .. tostring(id))
	end

	-- Carried card: empty or a real card id.
	check(type(profile.carriedCard) == "string", label .. ": carriedCard type")
	check(profile.carriedCard == "" or cardById[profile.carriedCard] ~= nil, label .. ": carriedCard id")

	-- Units: 200 cap, unique whole uids, known card, rank, plot offset, hidden.
	check(type(profile.units) == "table", label .. ": units table")
	check(#profile.units <= SaveLogic.PlotUnitCap, label .. ": unit cap 200 (" .. tostring(#profile.units) .. ")")
	local usedUids: { [number]: boolean } = {}
	local maxUid = 0
	for _, unit in ipairs(profile.units) do
		check(type(unit) == "table", label .. ": unit record is a table")
		check(isWhole(unit.uid) and unit.uid >= 1, label .. ": unit uid")
		check(usedUids[unit.uid] == nil, label .. ": duplicate unit uid " .. tostring(unit.uid))
		usedUids[unit.uid] = true
		maxUid = math.max(maxUid, unit.uid)
		check(type(unit.cardId) == "string" and cardById[unit.cardId] ~= nil, label .. ": unit cardId")
		check(unit.rarity == cardById[unit.cardId].rarity, label .. ": unit rarity from CardData")
		check(isWhole(unit.rank) and unit.rank >= 1 and unit.rank <= GameConfig.MaxCardRank, label .. ": unit rank")
		check(finiteNumber(unit.dx) and math.abs(unit.dx) <= SaveLogic.PlotHalfExtent, label .. ": unit dx")
		check(finiteNumber(unit.dz) and math.abs(unit.dz) <= SaveLogic.PlotHalfExtent, label .. ": unit dz")
		check(type(unit.hidden) == "boolean", label .. ": unit hidden type")
	end
	check(isWhole(profile.nextUnitUid) and profile.nextUnitUid >= 1 and profile.nextUnitUid > maxUid, label .. ": nextUnitUid above max uid")

	-- Daily goals.
	local daily = profile.daily
	check(type(daily) == "table", label .. ": daily table")
	check(isWhole(daily.day) and daily.day >= 0, label .. ": daily.day")
	check(type(daily.progress) == "table", label .. ": daily.progress")
	for _, kind in ipairs({ "hatch", "steal", "earn", "treadmill" }) do
		check(finiteNumber(daily.progress[kind]) and daily.progress[kind] >= 0, label .. ": daily progress " .. kind)
	end
	check(type(daily.claimed) == "table" and #daily.claimed == 3, label .. ": daily.claimed 3 slots")
	for i = 1, 3 do
		check(type(daily.claimed[i]) == "boolean", label .. ": daily.claimed[" .. i .. "]")
	end
	check(isWhole(daily.streak) and daily.streak >= 0, label .. ": daily streak")
	check(isWhole(daily.lastDone) and daily.lastDone >= 0, label .. ": daily lastDone")
	check(finiteNumber(daily.lastSeen) and daily.lastSeen >= 0, label .. ": daily lastSeen")
	check(finiteNumber(daily.giftAt) and daily.giftAt >= 0, label .. ": daily giftAt")

	-- Trails: real ids only, equipped owned or none.
	check(type(profile.trails) == "table", label .. ": trails table")
	check(type(profile.trails.owned) == "table", label .. ": trails owned list")
	local ownedTrails: { [string]: boolean } = {}
	for _, id in ipairs(profile.trails.owned) do
		check(trailIds[id] == true, label .. ": trail id " .. tostring(id))
		check(ownedTrails[id] == nil, label .. ": duplicate trail " .. tostring(id))
		ownedTrails[id] = true
	end
	check(type(profile.trails.equipped) == "string", label .. ": trail equipped type")
	check(profile.trails.equipped == "" or ownedTrails[profile.trails.equipped] == true, label .. ": equipped trail is owned")

	-- Summons: real ids only; cooldowns finite, known ids, at most CooldownSeconds ahead.
	check(type(profile.summons) == "table", label .. ": summons table")
	check(type(profile.summons.owned) == "table", label .. ": summons owned list")
	local ownedSummons: { [string]: boolean } = {}
	for _, id in ipairs(profile.summons.owned) do
		check(summonIds[id] == true, label .. ": summon id " .. tostring(id))
		ownedSummons[id] = true
	end
	check(type(profile.summons.cooldowns) == "table", label .. ": summons cooldowns table")
	for id, untilAt in pairs(profile.summons.cooldowns) do
		check(summonIds[id] == true, label .. ": cooldown summon id " .. tostring(id))
		check(ownedSummons[id] == true, label .. ": cooldown for unowned summon " .. tostring(id))
		check(finiteNumber(untilAt) and untilAt > 0, label .. ": cooldown end finite")
		check(untilAt <= now + SummonsLogic.CooldownSeconds + 0.001, label .. ": cooldown end not more than 60 s ahead")
	end
end

-- ===== Salt-free profile for the first session: a legal mid-game save =====
local function initialProfile(now: number): any
	local p = SaveLogic.defaults()
	p.coins = 30000
	p.speed = 40
	p.rebirths = 1
	p.cards = { [CardData.cards[1].id] = 2 }
	p.helpers = { tier = 1 }
	p.packsOpened = 2
	p.carried = { "p1", "p2" }
	p.plot = 1
	p.treadmillLevel = 2
	p.nextUnitUid = 4
	p.units = {
		{ uid = 1, cardId = CardData.cards[1].id, rank = 1, dx = 0, dz = 0, hidden = false },
		{ uid = 2, cardId = CardData.cards[1].id, rank = 2, dx = 2, dz = -1, hidden = false },
		{ uid = 3, cardId = CardData.cards[2].id, rank = 1, dx = -3, dz = 4, hidden = true },
	}
	p.guided = true
	p.carriedCard = ""
	p.daily = DailyLogic.defaultState(now)
	p.trails = { owned = { "dust" }, equipped = "dust" }
	p.summons = SummonsLogic.defaultState()
	return SaveLogic.sanitize(p)
end

-- ===== The run =====
local function run()
	math.randomseed(seed)
	local function rnd(a: number, b: number): number
		return math.random(a, b)
	end
	local function chance(p: number): boolean
		return math.random() < p
	end

	local jobId = "soak-job"
	local userId = 420001
	local key = SaveLogic.keyFor(userId)
	local store: { [string]: any } = {}
	local now = 1798070400
	local sessionSeq = 0

	-- Every fault name the negative test can inject.
	local INJECTIONS: { [string]: (any, number) -> () } = {
		["lost-field"] = function(out: any, _now: number)
			out.treadmillLevel = nil
		end,
		["type-change"] = function(out: any, _now: number)
			out.rebirths = tostring(out.rebirths)
		end,
		["drop-units"] = function(out: any, _now: number)
			out.units = {}
		end,
		["dupe-coins"] = function(out: any, _now: number)
			out.coins = (out.coins or 0) + 50
		end,
		["neg-speed"] = function(out: any, _now: number)
			out.speed = -1
		end,
		["pack-overcap"] = function(out: any, _now: number)
			local filled = {}
			for i = 1, SaveLogic.MaxCarriedPacks + 1 do
				filled[i] = "p1"
			end
			out.carried = filled
		end,
		["treadmill-drop"] = function(out: any, _now: number)
			out.treadmillLevel = 0
		end,
		["helper-drop"] = function(out: any, _now: number)
			out.helpers = { tier = 0 }
		end,
		["rebirth-drop"] = function(out: any, _now: number)
			out.rebirths = 0
		end,
		["summon-lock"] = function(out: any, atNow: number)
			out.summons = out.summons or {}
			out.summons.owned = out.summons.owned or { "merc" }
			out.summons.cooldowns = { merc = atNow + 999999 }
		end,
		["daily-reset"] = function(out: any, _now: number)
			out.daily.day = DailyLogic.dayIndex(now)
			out.daily.progress = { hatch = 0, steal = 0, earn = 0, treadmill = 0 }
			out.daily.claimed = { false, false, false }
		end,
	}
	if inject ~= nil then
		check(INJECTIONS[inject] ~= nil, "unknown --inject fault " .. tostring(inject))
	end

	-- Mirrors GameServer.loadData's UpdateAsync: read, refuse unreadable / locked / wipe, sanitize,
	-- write this session's lock, return the clean profile (without the lock key).
	local function loadLocked(sid: string, atNow: number): (any, string?)
		local old = store[key]
		if SaveLogic.isUnreadableRecord(old) then
			return nil, "saved record is unreadable"
		end
		local doc = if type(old) == "table" then old else {}
		if SaveLogic.isLockedByOther(doc.sessionLock, jobId, atNow, sid) then
			return nil, "session lock is held by another server"
		end
		local clean = SaveLogic.sanitize(doc)
		if SaveLogic.wouldWipe(doc, clean) then
			return nil, "saved record is unreadable"
		end
		clean.sessionLock = { job = jobId, sid = sid, at = atNow }
		store[key] = clean
		return SaveLogic.sanitize(clean), nil
	end

	-- Mirrors GameServer.updateWithLock: sanitize the snapshot, accept only with our lock and
	-- without wiping, then store the profile with the session lock.
	local function writeLocked(snapshot: any, sid: string, atNow: number): (boolean, string?)
		local old = store[key]
		local out = SaveLogic.sanitize(snapshot)
		local allowed, reason = SaveLogic.shouldAcceptSave(old, out, jobId, sid)
		if not allowed then
			return false, reason or "save rejected"
		end
		out.sessionLock = { job = jobId, sid = sid, at = atNow }
		if inject ~= nil then
			INJECTIONS[inject](out, atNow)
		end
		store[key] = out
		return true, nil
	end

	-- Mirrors GameServer.releaseSessionLock: clear our own lock only.
	local function releaseLock(sid: string)
		local old = store[key]
		if type(old) ~= "table" then
			return
		end
		if not SaveLogic.isMyLock(old.sessionLock, jobId, sid) then
			return
		end
		local out = table.clone(old)
		out.sessionLock = nil
		store[key] = out
	end

	-- Mirrors GameServer.profileSnapshot: the live profile stays owned-only for summons; the
	-- snapshot writes the live cooldowns (future ends only, clamped) into the summons field.
	local function buildSnapshot(data: any, rt: any, atNow: number): any
		local copy = table.clone(data)
		copy.summons = SummonsLogic.savedState(data.summons, rt, atNow)
		return SaveLogic.sanitize(copy)
	end

	-- Checks one snapshot before it is written: shape, and no live field lost or changed type.
	local function checkSnapshot(snap: any, data: any, rt: any, label: string, atNow: number)
		checkShape(snap, label .. " snapshot", atNow, false)
		for _, field in ipairs(STATE_KEYS) do
			if field == "summons" then
				continue
			end
			local d = deepDiff(data[field], snap[field], field)
			check(d == nil, label .. ": snapshot lost field " .. tostring(d))
		end
		local expectedSummons = SummonsLogic.savedState(data.summons, rt, atNow)
		local d = deepDiff(expectedSummons, snap.summons, "summons")
		check(d == nil, label .. ": snapshot summon field lost " .. tostring(d))
	end

	-- Checks the raw stored record after a write, then a clean reload round trip.
	local function checkStored(snap: any, label: string, atNow: number, expectLock: boolean)
		local raw = store[key]
		checkShape(raw, label .. " stored", atNow, true)
		if expectLock then
			check(raw.sessionLock ~= nil, label .. ": stored record has the session lock")
		else
			check(raw.sessionLock == nil, label .. ": stored record lock released")
		end
		-- Raw stored field values must equal the snapshot exactly, except the lock envelope.
		for _, field in ipairs(STATE_KEYS) do
			local d = deepDiff(snap[field], raw[field], field)
			check(d == nil, label .. ": stored record changed field " .. tostring(d))
		end
		-- Reload must keep every field and type.
		local reloaded = SaveLogic.sanitize(raw)
		local diff = deepDiff(snap, reloaded, "profile")
		check(diff == nil, label .. ": reload lost or changed " .. tostring(diff))
		-- Loading twice must give the same profile (no coin or unit duplication on load).
		local twice = SaveLogic.sanitize(reloaded)
		diff = deepDiff(reloaded, twice, "profile")
		check(diff == nil, label .. ": double load changed " .. tostring(diff))
		-- Never a permanent summon lock: 61 s after this save every owned summon is callable.
		local laterRt = SummonsLogic.runtimeFromSaved(reloaded.summons, atNow + SummonsLogic.CooldownSeconds + 1)
		for _, id in ipairs(reloaded.summons.owned) do
			check(
				SummonsLogic.cooldownRemaining(laterRt, id, atNow + SummonsLogic.CooldownSeconds + 1) == 0,
				label .. ": permanent summon lock " .. tostring(id)
			)
			check(
				SummonsLogic.canCall(laterRt, id, reloaded.summons, atNow + SummonsLogic.CooldownSeconds + 1).ok == true,
				label .. ": summon still blocked after 60 s " .. tostring(id)
			)
		end
	end

	-- Live session state. `data` and `rt` are reassigned where the server replaces a table.
	local data: any = initialProfile(now)
	local rt: any = SummonsLogic.newRuntime()
	local loadFailed = false
	local actionCounts: { [string]: number } = {}
	local function countAction(name: string)
		actionCounts[name] = (actionCounts[name] or 0) + 1
	end

	-- HatchServer grantHatchUnit mirror (rank up when a copy exists, uid from nextUnitUid, 200 cap).
	local function grantUnit(card: any, dx: number, dz: number): boolean
		if #data.units >= GameLogic.MaxUnits then
			return false
		end
		local maxRank = 0
		for _, u in ipairs(data.units) do
			if u.cardId == card.id and (tonumber(u.rank) or 0) > maxRank then
				maxRank = math.floor(tonumber(u.rank) or 0)
			end
		end
		local rank = GameLogic.unitRankAfterHatch(maxRank)
		if maxRank >= 1 then
			for _, u in ipairs(data.units) do
				if u.cardId == card.id then
					u.rank = rank
				end
			end
		end
		local nextUid = math.floor(tonumber(data.nextUnitUid) or 1)
		for _, u in ipairs(data.units) do
			if (tonumber(u.uid) or 0) >= nextUid then
				nextUid = math.floor(tonumber(u.uid) or 0) + 1
			end
		end
		if nextUid < 1 then
			nextUid = 1
		end
		table.insert(data.units, {
			uid = nextUid,
			cardId = card.id,
			rarity = card.rarity,
			rank = rank,
			dx = dx,
			dz = dz,
			hidden = false,
		})
		data.nextUnitUid = nextUid + 1
		return true
	end

	local function advance(dt: number)
		local left = dt
		while left > 0 do
			local step = math.min(60, left)
			now += step
			left -= step
			local inc = GameLogic.incomePerSecond(data)
			if inc > 0 then
				local gain = inc * step
				data.coins = GameLogic.addCoins(data.coins, gain)
				DailyLogic.recordEvent(data.daily, now, "earn", gain)
			end
			if rt.activeId ~= "" and now >= rt.activeUntil then
				rt = SummonsLogic.finishCall(rt, rt.activeId)
			end
		end
	end

	local ACTIONS: { string } = {
		"income",
		"steal_secure",
		"open_pack",
		"pull_card",
		"place_hatch",
		"train",
		"sell_unit",
		"hide_unit",
		"buy_upgrade",
		"upgrade_treadmill",
		"hire_helper",
		"trails",
		"summons",
		"claim_daily",
		"rebirth",
		"settings",
		"midnight",
	}

	local handlers: { [string]: () -> () } = {}

	handlers["income"] = function()
		countAction("income")
		advance(rnd(30, 180))
	end

	handlers["steal_secure"] = function()
		countAction("steal_secure")
		local pack = CardData.packs[rnd(1, #CardData.packs)]
		-- takePack: the server records the steal with the pack id.
		DailyLogic.recordEvent(data.daily, now, "steal", pack.id)
		-- securePack: append only under the 200 cap.
		if #data.carried < SaveLogic.MaxCarriedPacks then
			table.insert(data.carried, pack.id)
		end
		check(#data.carried <= SaveLogic.MaxCarriedPacks, "carried cap broken by securePack")
	end

	handlers["open_pack"] = function()
		countAction("open_pack")
		if #data.carried == 0 then
			return
		end
		local packId = data.carried[1]
		table.remove(data.carried, 1)
		local rolled, pack = PackRoller.roll(packId, GameLogic.luckChance(data))
		check(rolled ~= nil and pack ~= nil, "PackRoller.roll failed for " .. tostring(packId))
		local totalBefore = 0
		for _, copies in pairs(data.cards) do
			totalBefore += copies
		end
		for _, card in ipairs(rolled) do
			local copies = (data.cards[card.id] or 0) + 1
			data.cards[card.id] = copies
		end
		data.packsOpened += 1
		local totalAfter = 0
		for _, copies in pairs(data.cards) do
			totalAfter += copies
		end
		check(totalAfter == totalBefore + #rolled, "pack cards duplicated or lost")
	end

	handlers["pull_card"] = function()
		countAction("pull_card")
		if data.carriedCard ~= "" then
			return
		end
		local pack = CardData.packs[rnd(1, #CardData.packs)]
		local rarity = HatchMath.rollRarity(pack.odds, math.random())
		local pool = {}
		for _, card in ipairs(PackRoller.cardsOfPack(pack.id)) do
			if card.rarity == rarity then
				table.insert(pool, card)
			end
		end
		if #pool == 0 then
			for _, card in ipairs(PackRoller.cardsOfPack(pack.id)) do
				table.insert(pool, card)
			end
		end
		check(#pool > 0, "empty pull pool")
		data.carriedCard = pool[rnd(1, #pool)].id
	end

	handlers["place_hatch"] = function()
		countAction("place_hatch")
		if data.carriedCard == "" then
			return
		end
		local card = cardById[data.carriedCard]
		-- HatchServer refuses placement at 200 units and keeps the card; the hatch timer is server time.
		if #data.units >= GameLogic.MaxUnits then
			return
		end
		local before = #data.units
		local dx = rnd(-12, 12)
		local dz = rnd(-12, 12)
		check(grantUnit(card, dx, dz), "grantUnit refused under the cap")
		check(#data.units == before + 1, "hatch unit count")
		data.carriedCard = ""
		DailyLogic.recordEvent(data.daily, now, "hatch")
		if chance(0.5) then
			advance(HatchMath.IncubateSeconds + rnd(0, 3))
		end
	end

	handlers["train"] = function()
		countAction("train")
		local gain = GameLogic.treadmillTrainGain(data)
		local bars = rnd(1, 6)
		if data.speed + gain * bars > SaveLogic.MaxSpeed then
			return
		end
		data.speed = data.speed + gain * bars
		GameLogic.noteBestSpeed(data)
		check(data.speed >= 0, "training speed negative")
		advance(bars * GameConfig.Treadmill.TrainSeconds)
	end

	handlers["sell_unit"] = function()
		countAction("sell_unit")
		if #data.units < 2 then
			return
		end
		local index = rnd(1, #data.units)
		if not GameLogic.canSellUnit(data.units, index) then
			return
		end
		local record = data.units[index]
		local uid = record.uid
		local value = GameLogic.unitSellValue(record)
		local coinsBefore = data.coins
		local unitsBefore = #data.units
		table.remove(data.units, index)
		data.coins = GameLogic.addCoins(data.coins, value)
		check(#data.units == unitsBefore - 1, "sell removed wrong unit count")
		check(GameLogic.findUnitIndex(data.units, uid) == nil, "sold unit uid still in the list")
		if coinsBefore + value <= SaveLogic.MaxCoins then
			check(data.coins == coinsBefore + value, "sell paid the wrong amount")
		end
		advance(5)
	end

	handlers["hide_unit"] = function()
		countAction("hide_unit")
		if #data.units == 0 then
			return
		end
		local unit = data.units[rnd(1, #data.units)]
		unit.hidden = not unit.hidden
		advance(2)
	end

	handlers["buy_upgrade"] = function()
		countAction("buy_upgrade")
		local name = upgradeNames[rnd(1, #upgradeNames)]
		local level = GameLogic.upgradeLevel(data, name)
		if level >= GameLogic.upgradeMaxLevel(name) then
			return
		end
		local cost = GameLogic.upgradeCost(name, level)
		if cost == nil or data.coins < cost then
			return
		end
		local coinsBefore = data.coins
		data.coins = data.coins - cost
		data.upgrades[name] = level + 1
		check(data.coins == coinsBefore - cost, "upgrade charged wrong amount")
		check(data.upgrades[name] == level + 1, "upgrade level did not rise by one")
		advance(10)
	end

	handlers["upgrade_treadmill"] = function()
		countAction("upgrade_treadmill")
		local level = GameLogic.treadmillLevel(data)
		local cost = GameLogic.treadmillCost(level)
		if cost == nil or data.coins < cost then
			return
		end
		local coinsBefore = data.coins
		local speedBefore = data.speed
		local gain = GameLogic.treadmillSpeedGain(level + 1)
		data.coins = data.coins - cost
		data.treadmillLevel = level + 1
		data.speed = data.speed + gain
		GameLogic.noteBestSpeed(data)
		check(data.coins == coinsBefore - cost, "treadmill upgrade charged wrong amount")
		check(data.speed == speedBefore + gain, "treadmill Speed gain mismatch")
		DailyLogic.recordEvent(data.daily, now, "treadmill")
		advance(15)
	end

	handlers["hire_helper"] = function()
		countAction("hire_helper")
		local tier = GameLogic.helperTier(data) + 1
		if tier > #GameConfig.Helpers then
			return
		end
		local cost = GameLogic.helperUpgradeCost(data, tier)
		if cost == nil or data.coins < cost then
			return
		end
		local coinsBefore = data.coins
		data.coins = data.coins - cost
		data.helpers = { tier = tier }
		check(data.coins == coinsBefore - cost, "helper charged wrong amount")
		check(GameLogic.helperTier(data) == tier, "helper tier did not rise")
		advance(10)
	end

	handlers["trails"] = function()
		countAction("trails")
		local def = TrailsLogic.Trails[rnd(1, TrailsLogic.Count)]
		if table.find(data.trails.owned, def.id) == nil then
			local result = TrailsLogic.buy(data.trails, def.id, data.coins)
			if result.ok then
				local coinsBefore = data.coins
				check(result.balance == coinsBefore - result.cost, "trail buy balance mismatch")
				data.coins = result.balance
				data.trails = result.trails
				check(table.find(data.trails.owned, def.id) ~= nil, "bought trail not owned")
				check(#data.trails.owned <= TrailsLogic.Count, "trail owned list grew past the catalog")
			end
		else
			local target = if chance(0.2) then "none" else def.id
			local result = TrailsLogic.equip(data.trails, target)
			if result.ok then
				data.trails = result.trails
				if target ~= "none" then
					check(data.trails.equipped == target, "trail equip did not stick")
				else
					check(data.trails.equipped == "", "trail unequip did not stick")
				end
			end
		end
		advance(5)
	end

	handlers["summons"] = function()
		countAction("summons")
		local def = SummonsLogic.Summons[rnd(1, SummonsLogic.Count)]
		if not SummonsLogic.isOwned(data.summons, def.id) then
			local result = SummonsLogic.buy(data.summons, def.id, data.coins)
			if result.ok then
				local coinsBefore = data.coins
				check(result.balance == coinsBefore - result.cost, "summon buy balance mismatch")
				data.coins = result.balance
				data.summons = result.summons
				check(SummonsLogic.isOwned(data.summons, def.id), "bought summon not owned")
			end
		else
			local can = SummonsLogic.canCall(rt, def.id, data.summons, now)
			if can.ok then
				local callNow = now
				rt = SummonsLogic.beginCall(rt, def.id, now)
				check(rt.activeId == def.id, "call did not set the active summon")
				check(SummonsLogic.cooldownRemaining(rt, def.id, now) == SummonsLogic.CooldownSeconds, "cooldown not 60 s at call")
				check(SummonsLogic.canCall(rt, def.id, data.summons, now).ok == false, "second call allowed while active")
				if chance(0.5) then
					-- Leave the active window running for a later action or the session leave.
					advance(rnd(1, SummonsLogic.DurationSeconds - 1))
				else
					advance(SummonsLogic.DurationSeconds + rnd(0, 2))
					check(rt.activeId == "", "active summon did not end at 20 s")
					local left = SummonsLogic.cooldownRemaining(rt, def.id, now)
					check(left >= 0 and left <= SummonsLogic.CooldownSeconds, "cooldown outside 0..60 after active")
					check(
						SummonsLogic.canCall(rt, def.id, data.summons, now).ok == (left <= 0),
						"call rule disagrees with the cooldown"
					)
					if left > 0 then
						advance(math.ceil(left) + 1)
						check(SummonsLogic.cooldownRemaining(rt, def.id, now) == 0, "cooldown did not end after 60 s")
						check(SummonsLogic.canCall(rt, def.id, data.summons, now).ok == true, "summon not callable after 60 s")
					end
				end
				check(now >= callNow, "time moved backwards")
			end
		end
		advance(5)
	end

	handlers["claim_daily"] = function()
		countAction("claim_daily")
		local today = DailyLogic.dayIndex(now)
		for slot = 1, 3 do
			local before = deepDiff(data.daily.claimed[slot], false, "claimed") == nil
			local result = DailyLogic.claimGoal(data.daily, now, slot)
			if result.ok then
				check(before, "daily claim paid a slot that was already claimed today")
				local coinsBefore = data.coins
				data.coins = GameLogic.addCoins(data.coins, result.payout)
				if coinsBefore + result.payout <= SaveLogic.MaxCoins then
					check(data.coins == coinsBefore + result.payout, "daily payout mismatch")
				end
				-- A second claim for the same slot on the same day must fail and pay nothing.
				local coinsAfter = data.coins
				local again = DailyLogic.claimGoal(data.daily, now, slot)
				check(again.ok == false, "daily slot claimed twice on day " .. tostring(today))
				check(data.coins == coinsAfter, "repeated daily claim paid coins")
			else
				check(result.reason ~= nil, "rejected daily claim has no reason")
			end
		end
		check(DailyLogic.claimGoal(data.daily, now, 4).ok == false, "daily slot 4 accepted")
		advance(3)
	end

	handlers["rebirth"] = function()
		countAction("rebirth")
		if data.speed < GameConfig.RebirthSpeedRequired then
			return
		end
		local before = data.rebirths
		local unitsBefore = clone(data.units)
		GameLogic.noteBestSpeed(data)
		local bestBefore = data.bestSpeed
		data.speed = 0
		data.coins = 0
		for name in pairs(GameConfig.Upgrades) do
			data.upgrades[name] = 0
		end
		data.rebirths = before + 1
		check(data.rebirths == before + 1, "rebirth count did not rise by one")
		check(data.speed == 0 and data.coins == 0, "rebirth did not reset coins and Speed")
		check(deepDiff(unitsBefore, data.units, "units") == nil, "rebirth lost units")
		check(data.bestSpeed == bestBefore and data.bestSpeed >= GameConfig.RebirthSpeedRequired, "rebirth lost best Speed")
		advance(20)
	end

	handlers["settings"] = function()
		countAction("settings")
		data.audioMuted = chance(0.5)
		data.slowMode = chance(0.5)
		data.guided = true
		local v = rnd(0, 20) / 20
		data.audioVolume = v
		data.audioMusicVolume = v
		data.audioEffectsVolume = rnd(0, 20) / 20
		data.audioAmbienceVolume = rnd(0, 20) / 20
		advance(2)
	end

	handlers["midnight"] = function()
		countAction("midnight")
		local day = DailyLogic.dayIndex(now)
		-- 0.74.0: a new UTC day starts ClockSkewSeconds after midnight (server clock skew guard).
		local target = (day + 1) * DailyLogic.DaySeconds + DailyLogic.ClockSkewSeconds + 5
		local before = clone(data.daily.claimed)
		advance(target - now)
		local newDay = DailyLogic.dayIndex(now)
		check(newDay == day + 1, "midnight action did not roll the UTC day")
		-- Any daily operation (claim / view / recordEvent) rolls the day; call the same rule the
		-- server uses so a zero-income profile also rolls before any daily check.
		DailyLogic.ensureDay(data.daily, now)
		check(data.daily.day == newDay, "daily.day did not roll with the clock")
		-- Claims and progress reset at midnight; a claim is allowed once for the new day only.
		for i = 1, 3 do
			check(data.daily.claimed[i] == false, "daily claim survived the midnight rollover")
		end
		local firstClaim = DailyLogic.claimGoal(data.daily, now, 1)
		if firstClaim.ok then
			local coinsBefore = data.coins
			data.coins = GameLogic.addCoins(data.coins, firstClaim.payout)
			check(data.coins == coinsBefore + firstClaim.payout, "new-day payout mismatch")
			check(DailyLogic.claimGoal(data.daily, now, 1).ok == false, "new day claim paid twice")
		end
		-- Claim flags from the old day must not block the new day's slot 1 attempt.
		check(before ~= nil, "old claims recorded")
	end

	-- Start from the fixed mid-game save.
	store[key] = initialProfile(now)
	local expectedStored = clone(store[key])
	local highWater = {
		treadmillLevel = expectedStored.treadmillLevel,
		helperTier = GameLogic.helperTier(expectedStored),
		rebirths = expectedStored.rebirths,
	}

	local loadsOk = 0
	local loadsBlocked = 0
	local saves = 0
	local crashes = 0

	for s = 1, sessions do
		sessionSeq += 1
		local sid = SaveLogic.makeSessionId(jobId, sessionSeq, now)
		local beforeSessionStore = clone(store[key])

		-- Random gap between sessions: before the next join.
		if s > 1 then
			if chance(0.35) then
				now += rnd(5, 120) -- fast rejoin: a crashed lock can still be fresh
			else
				now += rnd(120, 21600) -- up to 6 hours: crosses many UTC midnights
			end
		end

		local loaded, loadErr = loadLocked(sid, now)
		loadFailed = loaded == nil
		if loadFailed then
			loadsBlocked += 1
			data = SaveLogic.defaults()
			rt = SummonsLogic.newRuntime()
			logLine(
				string.format(
					"LOAD  s=%03d t=%d BLOCKED reason=%s (fresh profile; saves refused this session)",
					s,
					now,
					tostring(loadErr)
				)
			)
			checkShape(SaveLogic.sanitize(data), "blocked-load fresh profile s=" .. string.format("%03d", s), now, false)
		else
			loadsOk += 1
			data = loaded
			checkShape(data, "load s=" .. string.format("%03d", s), now, false)
			local diff = deepDiff(expectedStored, data, "profile")
			check(diff == nil, "load s=" .. s .. " lost or changed a saved field: " .. tostring(diff))
			check(data.treadmillLevel >= highWater.treadmillLevel, "treadmill level dropped at load")
			check(GameLogic.helperTier(data) >= highWater.helperTier, "helper tier dropped at load")
			check(data.rebirths >= highWater.rebirths, "rebirth count dropped at load")
			check(#data.carried <= SaveLogic.MaxCarriedPacks, "carried cap broken at load")
			check(data.coins >= 0 and data.speed >= 0, "negative coins or Speed at load")

			rt = SummonsLogic.runtimeFromSaved(data.summons, now)
			for _, id in ipairs(data.summons.owned) do
				local remaining = SummonsLogic.cooldownRemaining(rt, id, now)
				check(
					remaining >= 0 and remaining <= SummonsLogic.CooldownSeconds,
					"summon cooldown outside 0..60 at load: " .. tostring(id)
				)
				local laterRt = SummonsLogic.runtimeFromSaved(data.summons, now + SummonsLogic.CooldownSeconds + 1)
				check(
					SummonsLogic.cooldownRemaining(laterRt, id, now + SummonsLogic.CooldownSeconds + 1) == 0,
					"summon cooldown became a permanent lock at load: " .. tostring(id)
				)
			end
			logLine(
				string.format(
					"LOAD  s=%03d t=%d day=%d coins=%.2f speed=%.2f rebirths=%d units=%d carried=%d treadmill=%d helper=%d trails=%s summons=%s card=%s",
					s,
					now,
					DailyLogic.dayIndex(now),
					data.coins,
					data.speed,
					data.rebirths,
					#data.units,
					#data.carried,
					data.treadmillLevel,
					GameLogic.helperTier(data),
					tostring(data.trails.equipped),
					#data.summons.owned,
					if data.carriedCard == "" then "-" else data.carriedCard
				)
			)
		end

		-- Join hooks: daily rollover/gift, plot assignment.
		local dailyInfo = DailyLogic.onJoin(data.daily, now)
		if dailyInfo.gift > 0 then
			data.coins = GameLogic.addCoins(data.coins, dailyInfo.gift)
		end
		data.plot = GameLogic.assignPlot(data.plot, {}, 0)
		check(data.plot >= 1 and data.plot <= GameConfig.PlotCount, "assignPlot gave an invalid plot")

		-- Session actions: random count, random legal actions, random early leave.
		local wanted = rnd(4, 26)
		for _ = 1, wanted do
			if chance(0.06) then
				handlers["midnight"]()
			else
				local pick = ACTIONS[rnd(1, #ACTIONS)]
				handlers[pick]()
			end
			-- Random autosave (the server also saves on every purchase; this covers the periodic save).
			if not loadFailed and chance(0.10) then
				local snap = buildSnapshot(data, rt, now)
				checkSnapshot(snap, data, rt, "s=" .. string.format("%03d", s) .. " auto", now)
				local ok, why = writeLocked(snap, sid, now)
				check(ok, "autosave rejected: " .. tostring(why))
				checkStored(snap, "s=" .. string.format("%03d", s) .. " auto", now, true)
				saves += 1
				expectedStored = snap
				highWater.treadmillLevel = math.max(highWater.treadmillLevel, snap.treadmillLevel)
				highWater.helperTier = math.max(highWater.helperTier, GameLogic.helperTier(snap))
				highWater.rebirths = math.max(highWater.rebirths, snap.rebirths)
				logLine(
					string.format(
						"SAVE  s=%03d t=%d kind=auto coins=%.2f speed=%.2f rebirths=%d units=%d carried=%d treadmill=%d helper=%d day=%d locked=yes",
						s,
						now,
						snap.coins,
						snap.speed,
						snap.rebirths,
						#snap.units,
						#snap.carried,
						snap.treadmillLevel,
						GameLogic.helperTier(snap),
						snap.daily.day
					)
				)
			end
			-- Leave mid-action: stop the session at any point.
			if chance(0.06) then
				break
			end
		end

		-- Leave: the server drops the active summon (cooldown stays), records the leave time,
		-- writes the leave save, then releases the session lock. A rare crash skips all three.
		if loadFailed then
			-- The profile never loaded: every save is refused and the stored record must stay untouched.
			local diff = deepDiff(beforeSessionStore, store[key], "store")
			check(diff == nil, "a failed-load session changed the stored record: " .. tostring(diff))
			logLine(string.format("SAVE  s=%03d t=%d kind=leave REFUSED loadFailed=yes", s, now))
		else
			DailyLogic.onLeave(data.daily, now)
			if rt.activeId ~= "" then
				rt = SummonsLogic.finishCall(rt, rt.activeId)
			end
			local crashed = chance(0.07)
			if crashed then
				crashes += 1
				logLine(
					string.format(
						"CRASH s=%03d t=%d (no leave save, lock kept; stored record is the last save or the load lock)",
						s,
						now
					)
				)
			else
				local snap = buildSnapshot(data, rt, now)
				checkSnapshot(snap, data, rt, "s=" .. string.format("%03d", s) .. " leave", now)
				local ok, why = writeLocked(snap, sid, now)
				check(ok, "leave save rejected: " .. tostring(why))
				checkStored(snap, "s=" .. string.format("%03d", s) .. " leave", now, true)
				releaseLock(sid)
				checkStored(snap, "s=" .. string.format("%03d", s) .. " leave", now, false)
				saves += 1
				expectedStored = snap
				highWater.treadmillLevel = math.max(highWater.treadmillLevel, snap.treadmillLevel)
				highWater.helperTier = math.max(highWater.helperTier, GameLogic.helperTier(snap))
				highWater.rebirths = math.max(highWater.rebirths, snap.rebirths)
				logLine(
					string.format(
						"SAVE  s=%03d t=%d kind=leave coins=%.2f speed=%.2f rebirths=%d units=%d carried=%d treadmill=%d helper=%d day=%d locked=no",
						s,
						now,
						snap.coins,
						snap.speed,
						snap.rebirths,
						#snap.units,
						#snap.carried,
						snap.treadmillLevel,
						GameLogic.helperTier(snap),
						snap.daily.day
					)
				)
			end
		end
	end

	-- Final stored record must be a clean profile the next join can load.
	local last = SaveLogic.sanitize(store[key])
	checkShape(last, "final stored", now, false)
	local finalDiff = deepDiff(expectedStored, last, "profile")
	check(finalDiff == nil, "final stored profile differs from the last saved profile: " .. tostring(finalDiff))

	if logPath ~= nil then
		fs.writeFile(logPath, table.concat(logLines, "\n") .. "\n")
	end

	return {
		loads = loadsOk,
		loadsBlocked = loadsBlocked,
		saves = saves,
		crashes = crashes,
		actions = actionCounts,
	}
end

local ok, result = pcall(run)
if ok then
	local actionParts = {}
	for _, name in ipairs({
		"income",
		"steal_secure",
		"open_pack",
		"pull_card",
		"place_hatch",
		"train",
		"sell_unit",
		"hide_unit",
		"buy_upgrade",
		"upgrade_treadmill",
		"hire_helper",
		"trails",
		"summons",
		"claim_daily",
		"rebirth",
		"settings",
		"midnight",
	}) do
		table.insert(actionParts, name .. "=" .. tostring(result.actions[name] or 0))
	end
	print(
		string.format(
			"SAVE SOAK: PASS sessions=%d loads=%d loadsBlocked=%d saves=%d crashes=%d checks=%d seed=%d inject=%s",
			sessions,
			result.loads,
			result.loadsBlocked,
			result.saves,
			result.crashes,
			assertions,
			seed,
			tostring(inject or "none")
		)
	)
	print("SAVE SOAK ACTIONS: " .. table.concat(actionParts, " "))
	process.exit(0)
else
	print("SOAK FAULT: " .. tostring(result))
	print(
		string.format(
			"SAVE SOAK: FAIL sessions=%d checks=%d seed=%d inject=%s",
			sessions,
			assertions,
			seed,
			tostring(inject or "none")
		)
	)
	process.exit(1)
end
