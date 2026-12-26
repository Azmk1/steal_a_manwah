-- SaveLogic: strict player save schema, save key, session lock, retry schedule and DataStore budget rules.
-- Pure module: no Roblox APIs, so the Lune tests load it directly.
-- The DataStore name and key prefix are the existing ones, so old saves keep loading.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardData = require(ReplicatedStorage:WaitForChild("CardData"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local DailyLogic = require(ReplicatedStorage:WaitForChild("DailyLogic"))
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))
local SummonsLogic = require(ReplicatedStorage:WaitForChild("SummonsLogic"))

local SaveLogic = {}

-- Existing DataStore name and key format: keep them so old saves load.
SaveLogic.DataStoreName = "ManhwaPackPlayers_v1"
SaveLogic.KeyPrefix = "u_"
-- 0.111.0 Retention stage 1: save schema v2 adds bestSpeed. Old fills (no saveVersion, no
-- bestSpeed) migrate with bestSpeed = their current Speed.
-- 0.122.0 After Rebirth stage 3 (docs/AFTERREBIRTH_V122.md): save schema v3 adds the one-time
-- collection-complete banner boolean collectionCompleteShown. Old saves without it load as
-- false, so a save that already owns all 55 cards sees the banner once on its next update.
SaveLogic.SaveVersion = 3

-- Save timing and reliability.
SaveLogic.SaveIntervalSeconds = 60
SaveLogic.MaxAttempts = 3
SaveLogic.RetryBaseSeconds = 1
SaveLogic.LockTimeoutSeconds = 180
SaveLogic.MinSaveBudget = 30
-- A non-critical save skipped by the budget guard is queued and retried after this many seconds.
SaveLogic.BudgetRetrySeconds = 30

-- Sane number ranges.
SaveLogic.MaxCoins = 1e15
SaveLogic.MaxSpeed = 1e9
SaveLogic.MaxRebirths = 1000000
SaveLogic.MaxPacksOpened = 1000000000
SaveLogic.MaxCardCopies = 1000000
SaveLogic.MaxCarriedPacks = 200
SaveLogic.MaxNextUnitUid = 1000000000
-- Saved units per player plot. Visible unit models per plot are capped separately at 12 (HatchMath.UnitModelCap).
SaveLogic.PlotUnitCap = 200
SaveLogic.PlotHalfExtent = 16

-- The exact saved field names. Any other field is dropped on load and on save.
SaveLogic.Fields = {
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

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end
local packById = {}
for _, pack in ipairs(CardData.packs) do
	packById[pack.id] = pack
end
local upgradeNames = {}
for name in pairs(GameConfig.Upgrades) do
	table.insert(upgradeNames, name)
end
table.sort(upgradeNames)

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

-- Fresh default profile. Every call returns new tables.
function SaveLogic.defaults()
	local upgrades = {}
	for _, name in ipairs(upgradeNames) do
		upgrades[name] = 0
	end
	return {
		saveVersion = SaveLogic.SaveVersion,
		coins = 0,
		speed = 0,
		bestSpeed = 0,
		rebirths = 0,
		cards = {},
		upgrades = upgrades,
		helpers = { tier = 0 },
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
		guided = false,
		carriedCard = "",
		daily = DailyLogic.defaultState(0),
		trails = TrailsLogic.defaultState(),
		summons = SummonsLogic.defaultState(),
		stealEligible = true,
		hasStolen = false,
		collectionCompleteShown = false,
	}
end

-- DataStore key for a user id. Same "u_<UserId>" key as before.
function SaveLogic.keyFor(userId)
	return SaveLogic.KeyPrefix .. tostring(userId)
end

local function sanitizeImpl(saved)
	local data = SaveLogic.defaults()
	if type(saved) ~= "table" then
		return data
	end

	-- Numbers: finite and inside a sane range.
	data.coins = clampNumber(saved.coins, 0, SaveLogic.MaxCoins, 0)
	local savedSpeed = clampNumber(saved.speed, 0, SaveLogic.MaxSpeed, 0)
	data.speed = savedSpeed
	-- 0.111.0 Retention stage 1: an old save without bestSpeed starts at its current Speed.
	-- A saved bestSpeed never falls below current Speed, so zones never close again.
	local savedBest = clampNumber(saved.bestSpeed, 0, SaveLogic.MaxSpeed, savedSpeed)
	data.bestSpeed = math.max(savedSpeed, savedBest)
	data.saveVersion = SaveLogic.SaveVersion
	data.rebirths = clampInt(saved.rebirths, 0, SaveLogic.MaxRebirths, 0)
	data.packsOpened = clampInt(saved.packsOpened, 0, SaveLogic.MaxPacksOpened, 0)
	data.treadmillLevel = clampInt(saved.treadmillLevel, 0, GameConfig.Treadmill.MaxLevel, 0)

	-- Cards: known CardData ids only, whole copies >= 1.
	if type(saved.cards) == "table" then
		for id, copies in pairs(saved.cards) do
			if type(id) == "string" and cardById[id] and finiteNumber(copies) and copies >= 1 then
				data.cards[id] = clampInt(copies, 1, SaveLogic.MaxCardCopies, 1)
			end
		end
	end

	-- Upgrades: every known upgrade name, whole level inside its own cap (Luck 8, Grip 4, others 25).
	if type(saved.upgrades) == "table" then
		for _, name in ipairs(upgradeNames) do
			local def = GameConfig.Upgrades[name]
			local maxLevel = (type(def) == "table" and tonumber(def.MaxLevel)) or GameConfig.MaxUpgradeLevel
			data.upgrades[name] = clampInt(saved.upgrades[name], 0, maxLevel, 0)
		end
	end

	-- Helpers: tier inside the helper table (0 = none).
	if type(saved.helpers) == "table" then
		data.helpers.tier = clampInt(saved.helpers.tier, 0, #GameConfig.Helpers, 0)
	end

	-- Carried card: a real card id held in the player's hand across a rejoin, or empty.
	if type(saved.carriedCard) == "string" and cardById[saved.carriedCard] then
		data.carriedCard = saved.carriedCard
	else
		data.carriedCard = ""
	end

	-- Carried packs: real pack ids only, saved order kept.
	if type(saved.carried) == "table" then
		for _, id in ipairs(saved.carried) do
			if #data.carried >= SaveLogic.MaxCarriedPacks then
				break
			end
			if type(id) == "string" and packById[id] then
				table.insert(data.carried, id)
			end
		end
	end

	-- Plot: 0 (none) or a real plot index.
	if finiteNumber(saved.plot) then
		local plot = math.floor(saved.plot)
		if plot >= 1 and plot <= GameConfig.PlotCount then
			data.plot = plot
		end
	end

	-- Audio settings and the SLOW MODE graphics toggle. Old saves have only audioVolume (master);
	-- it becomes the starting value of the three balance sliders when those fields are missing.
	data.audioMuted = saved.audioMuted == true
	local hasBalance = saved.audioMusicVolume ~= nil
		or saved.audioEffectsVolume ~= nil
		or saved.audioAmbienceVolume ~= nil
	if not hasBalance and saved.audioVolume ~= nil then
		local legacy = clampNumber(saved.audioVolume, 0, 1, 1)
		data.audioVolume = 1
		data.audioMusicVolume = legacy
		data.audioEffectsVolume = legacy
		data.audioAmbienceVolume = legacy
	else
		data.audioVolume = clampNumber(saved.audioVolume, 0, 1, 1)
		data.audioMusicVolume = clampNumber(saved.audioMusicVolume, 0, 1, 1)
		data.audioEffectsVolume = clampNumber(saved.audioEffectsVolume, 0, 1, 1)
		data.audioAmbienceVolume = clampNumber(saved.audioAmbienceVolume, 0, 1, 1)
	end
	data.slowMode = saved.slowMode == true

	-- First-run guide flag (0.35.0). New saves show the guide once. Saves made before this field
	-- existed already have progress, so they count as guided and the guide never shows for them.
	if type(saved.guided) == "boolean" then
		data.guided = saved.guided
	else
		local hasLegacyProgress = saved.coins ~= nil
			or saved.speed ~= nil
			or saved.rebirths ~= nil
			or saved.cards ~= nil
			or saved.upgrades ~= nil
			or saved.helpers ~= nil
			or saved.packsOpened ~= nil
			or saved.carried ~= nil
			or saved.plot ~= nil
			or saved.units ~= nil
			or saved.treadmillLevel ~= nil
		data.guided = hasLegacyProgress == true
	end

	-- 0.116.0 First 30 seconds stage 3: fresh saves can see the TRY A STEAL offer once per
	-- session until they steal a card. Old saves that already finished the guide (or have
	-- legacy progress) never become eligible. hasStolen blocks the offer forever.
	if type(saved.stealEligible) == "boolean" then
		data.stealEligible = saved.stealEligible
	else
		data.stealEligible = data.guided ~= true
	end
	data.hasStolen = saved.hasStolen == true
	-- 0.122.0 save v3: the collection-complete banner fired once for this save. Missing in older
	-- saves, which load as false and show it once when all 55 cards are owned.
	data.collectionCompleteShown = saved.collectionCompleteShown == true

	-- Units on the player plot: known card id, rank, plot offset, hidden flag and a unique uid.
	local cleanUnits = {}
	if type(saved.units) == "table" then
		for _, unit in ipairs(saved.units) do
			if #cleanUnits >= SaveLogic.PlotUnitCap then
				break
			end
			if type(unit) == "table" then
				local card = type(unit.cardId) == "string" and cardById[unit.cardId] or nil
				if card then
					local record = {
						uid = nil,
						cardId = card.id,
						rarity = card.rarity,
						rank = clampInt(unit.rank, 1, GameConfig.MaxCardRank, 1),
						dx = clampNumber(unit.dx, -SaveLogic.PlotHalfExtent, SaveLogic.PlotHalfExtent, 0),
						dz = clampNumber(unit.dz, -SaveLogic.PlotHalfExtent, SaveLogic.PlotHalfExtent, 0),
						hidden = unit.hidden == true,
					}
					if finiteNumber(unit.uid) then
						local uid = math.floor(unit.uid)
						if uid >= 1 then
							record.uid = uid
						end
					end
					table.insert(cleanUnits, record)
				end
			end
		end
	end

	-- Unique uids: keep the first copy, replace duplicates and fill missing uids.
	local usedUids = {}
	for _, unit in ipairs(cleanUnits) do
		if unit.uid ~= nil and usedUids[unit.uid] then
			unit.uid = nil
		elseif unit.uid ~= nil then
			usedUids[unit.uid] = true
		end
	end
	local maxUid = 0
	for _, unit in ipairs(cleanUnits) do
		if unit.uid ~= nil then
			maxUid = math.max(maxUid, unit.uid)
		end
	end
	local nextUid = 1
	for _, unit in ipairs(cleanUnits) do
		if unit.uid == nil then
			while usedUids[nextUid] do
				nextUid += 1
			end
			unit.uid = nextUid
			usedUids[nextUid] = true
			maxUid = math.max(maxUid, nextUid)
		end
	end
	data.units = cleanUnits
	local savedNext = clampInt(saved.nextUnitUid, 1, SaveLogic.MaxNextUnitUid, 1)
	data.nextUnitUid = math.max(maxUid + 1, savedNext, 1)

	-- Daily goals, streak and comeback state (0.46.0). Old saves load as a clean zero state.
	data.daily = DailyLogic.sanitizeDaily(saved.daily)

	-- Movement trails (0.52.0). Old saves without this field load as none owned, none equipped.
	data.trails = TrailsLogic.sanitizeState(saved.trails)

	-- Summons (0.53.0). Old saves without this field load as nothing owned; runtime timers are never saved.
	data.summons = SummonsLogic.sanitizeState(saved.summons)

	return data
end

-- Build a clean profile from any saved value. Bad or corrupt input never errors: it gives safe defaults.
function SaveLogic.sanitize(saved)
	local ok, result = pcall(sanitizeImpl, saved)
	if ok and type(result) == "table" then
		return result
	end
	return SaveLogic.defaults()
end

-- ===== Session lock =====
-- The lock lives in the saved record as sessionLock = { job = <server job id>, sid = <session id>, at = <unix time> }.
-- sid separates two sessions of the same player on the same server (a fast rejoin during a leave save).
-- Old locks without sid still work by matching job id only.
function SaveLogic.makeSessionId(jobId, counter, now)
	local job = type(jobId) == "string" and jobId or ""
	local c = finiteNumber(counter) and math.floor(counter) or 0
	local t = finiteNumber(now) and math.floor(now) or 0
	return job .. ":" .. tostring(c) .. ":" .. tostring(t)
end

function SaveLogic.isMyLock(lock, jobId, sessionId)
	if type(lock) ~= "table" or type(jobId) ~= "string" or jobId == "" or lock.job ~= jobId then
		return false
	end
	if type(sessionId) == "string" and sessionId ~= "" and lock.sid ~= nil then
		return lock.sid == sessionId
	end
	return true
end

-- True when another server, or another session on the same server, holds a fresh lock.
-- A missing, broken or stale lock counts as free.
function SaveLogic.isLockedByOther(lock, jobId, now, sessionId)
	if type(lock) ~= "table" then
		return false
	end
	if SaveLogic.isMyLock(lock, jobId, sessionId) then
		return false
	end
	if type(lock.job) ~= "string" or lock.job == "" then
		return false
	end
	if not finiteNumber(lock.at) then
		return false
	end
	if not finiteNumber(now) then
		now = os.time()
	end
	-- Same job id but a different sid: another live session of this player on this server.
	if lock.job == jobId and type(lock.sid) == "string" and lock.sid ~= "" then
		return (now - lock.at) < SaveLogic.LockTimeoutSeconds
	end
	return (now - lock.at) < SaveLogic.LockTimeoutSeconds
end

-- The session lock is refreshed by every successful save. A non-critical save still runs
-- when the lock is at least half its timeout old, so the lock never goes stale while online.
function SaveLogic.lockRefreshDue(lockAt, now)
	if not finiteNumber(lockAt) or not finiteNumber(now) then
		return true
	end
	return (now - lockAt) >= math.floor(SaveLogic.LockTimeoutSeconds / 2)
end

-- ===== Save safety =====
-- True when a profile has progress that a default profile must never replace.
function SaveLogic.hasProgress(doc)
	if type(doc) ~= "table" then
		return false
	end
	if (tonumber(doc.coins) or 0) > 0 or (tonumber(doc.speed) or 0) > 0 then
		return true
	end
	if (tonumber(doc.rebirths) or 0) > 0 or (tonumber(doc.packsOpened) or 0) > 0 then
		return true
	end
	if type(doc.cards) == "table" and next(doc.cards) ~= nil then
		return true
	end
	if type(doc.units) == "table" and #doc.units > 0 then
		return true
	end
	if (tonumber(doc.treadmillLevel) or 0) > 0 then
		return true
	end
	if type(doc.helpers) == "table" and (tonumber(doc.helpers.tier) or 0) > 0 then
		return true
	end
	if type(doc.trails) == "table" and type(doc.trails.owned) == "table" and #doc.trails.owned > 0 then
		return true
	end
	if type(doc.summons) == "table" and type(doc.summons.owned) == "table" and #doc.summons.owned > 0 then
		return true
	end
	if type(doc.carried) == "table" and #doc.carried > 0 then
		return true
	end
	if type(doc.carriedCard) == "string" and doc.carriedCard ~= "" then
		return true
	end
	if doc.collectionCompleteShown == true then
		return true
	end
	if (tonumber(doc.plot) or 0) > 0 or (tonumber(doc.nextUnitUid) or 0) > 1 then
		return true
	end
	if type(doc.daily) == "table" then
		local daily = doc.daily
		if
			(tonumber(daily.streak) or 0) > 0
			or (tonumber(daily.lastDone) or 0) > 0
			or (tonumber(daily.giftAt) or 0) > 0
		then
			return true
		end
		if type(daily.progress) == "table" then
			for _, value in pairs(daily.progress) do
				if (tonumber(value) or 0) > 0 then
					return true
				end
			end
		end
		if type(daily.claimed) == "table" then
			for _, value in pairs(daily.claimed) do
				if value == true then
					return true
				end
			end
		end
	end
	if type(doc.upgrades) == "table" then
		for _, value in pairs(doc.upgrades) do
			if (tonumber(value) or 0) > 0 then
				return true
			end
		end
	end
	return false
end

-- True when writing `incoming` over `existing` would erase saved progress.
function SaveLogic.wouldWipe(existing, incoming)
	return SaveLogic.hasProgress(existing) and not SaveLogic.hasProgress(incoming)
end

-- A saved record this code can read: nil/empty table (new player) or a table with at least one known field.
-- Anything else (a string, a number, or a table with no known field) is corrupt and must not be overwritten.
function SaveLogic.isUnreadableRecord(saved)
	if saved == nil then
		return false
	end
	if type(saved) ~= "table" then
		return true
	end
	if next(saved) == nil then
		return false
	end
	for _, field in ipairs(SaveLogic.Fields) do
		if saved[field] ~= nil then
			return false
		end
	end
	return true
end

-- Decide whether a save write may replace the saved record.
-- Returns true, nil when the write is safe; false, reason when the write must be cancelled.
function SaveLogic.shouldAcceptSave(existing, snapshot, jobId, sessionId)
	local doc = if type(existing) == "table" then existing else nil
	if doc ~= nil and not SaveLogic.isMyLock(doc.sessionLock, jobId, sessionId) then
		return false, "session lock is held by another server"
	end
	if SaveLogic.isUnreadableRecord(existing) then
		return false, "saved record is unreadable"
	end
	if SaveLogic.wouldWipe(doc, snapshot) then
		return false, "save would wipe saved data"
	end
	return true, nil
end

-- True for a save error that a retry cannot fix: stop the attempt loop at once.
function SaveLogic.isPermanentSaveError(err)
	return err == "session lock is held by another server"
		or err == "save would wipe saved data"
		or err == "saved record is unreadable"
end

-- ===== Retry schedule =====
-- Seconds to wait after failed attempt number `attempt` (1-based). nil when no attempt remains.
-- With MaxAttempts = 3: after attempt 1 wait 1 s, after attempt 2 wait 2 s, after attempt 3 stop.
function SaveLogic.retryDelay(attempt)
	if not finiteNumber(attempt) then
		return nil
	end
	attempt = math.floor(attempt)
	if attempt < 1 or attempt >= SaveLogic.MaxAttempts then
		return nil
	end
	return SaveLogic.RetryBaseSeconds * (2 ^ (attempt - 1))
end

-- ===== DataStore budget guard =====
-- True when a non-critical save should be skipped because the request budget is low.
-- Critical saves (leaving, shutdown, large purchases) are always attempted.
-- An unknown budget (nil/NaN from a failed budget call) does not skip: the retry loop handles throttling.
function SaveLogic.shouldSkipSave(budget, critical)
	if critical == true then
		return false
	end
	if not finiteNumber(budget) then
		return false
	end
	return budget < SaveLogic.MinSaveBudget
end

return SaveLogic
