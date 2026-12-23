-- apply_savedata.luau: applies reliable player save data to Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run savedata/apply_savedata.luau
-- Safe to run again: it replaces ReplicatedStorage.SaveLogic and every patch checks its own marker.
-- Run it after the movement, hatch, treadmill, maprevamp, realunits, audio, GUI and guardian scripts.
--
-- Adds:
--   ReplicatedStorage.SaveLogic  (ModuleScript: strict schema, defaults, session lock, retry, budget rules)
-- Patches (marker checked):
--   ServerScriptService.GameServer       SaveLogic schema, session lock, 3-try retry with backoff,
--                                        non-critical 60 s autosave, budget guard, failed-load no-save,
--                                        memory release on leave, shutdown save + lock release
--   ServerScriptService.HatchServer      saveData critical flags and reasons
--   ServerScriptService.TreadmillServer  saveData critical flag and reason

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "savedata"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findChild(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = findChild(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local function patchText(inst, old, new, marker, label)
	local src = inst.Source
	if marker and string.find(src, marker, 1, true) then
		print("already patched: " .. label)
		return false
	end
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("patch: could not find " .. label .. " in " .. inst:GetFullName())
	end
	inst.Source = string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
	print("patched: " .. label)
	return true
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")

-- ===== 1. ReplicatedStorage.SaveLogic =====
replaceScript(ReplicatedStorage, "SaveLogic", "ModuleScript", fs.readFile(srcDir .. "/SaveLogic.luau"))
print("applied ReplicatedStorage.SaveLogic (strict schema, session lock, retry, budget rules)")

-- ===== 2. ServerScriptService.GameServer =====
local gameServer = mustFind(ServerScriptService, "GameServer")

patchText(
	gameServer,
	[[-- DataStore works only when the place is published. In a local file, data stays for the session.
local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("ManhwaPackPlayers_v1")
	end)
	if ok then
		store = result
	end
end
local playerData = {}]],
	[[-- DataStore works only when the place is published. In a local file, data stays for the session.
local SaveLogic = require(ReplicatedStorage:WaitForChild("SaveLogic"))
local jobId = game.JobId
if type(jobId) ~= "string" or jobId == "" then
	jobId = "local_" .. tostring(os.time()) .. "_" .. tostring(math.floor(os.clock() * 100000))
end
local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(SaveLogic.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[SaveData] DataStore unavailable: " .. tostring(result) .. " - progress stays in memory for this session.")
	end
end
local playerData = {}
-- [player] = { loaded, loadFailed, hasLock, localOnly, saving, pending, pendingReason, released }
local saveSessions = {}
local pendingWrites = 0]],
	"local saveSessions = {}",
	"GameServer SaveLogic + session state"
)

patchText(
	gameServer,
	[[local function defaultData()
	return {
		coins = 0,
		speed = 0,
		rebirths = 0,
		cards = {},
		upgrades = { Treadmill = 0, Grip = 0, Luck = 0, Shelf = 0 },
		helpers = { tier = 0 },
		packsOpened = 0,
		carried = {},
		plot = 0,
		units = {},
		treadmillLevel = 0,
		nextUnitUid = 1,
		audioMuted = false,
		audioVolume = 1,
	}
end]],
	[[local function defaultData()
	return SaveLogic.defaults()
end]],
	"return SaveLogic.defaults()",
	"GameServer defaultData uses SaveLogic"
)

patchText(
	gameServer,
	[[local function loadData(player)
	local saved = nil
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			saved = result
		end
	end
	local data = GameLogic.sanitizeData(saved)
	playerData[player] = data
	return data
end

local function saveData(player)
	local data = playerData[player]
	if not data or not store then
		return
	end
	pcall(function()
		store:SetAsync("u_" .. player.UserId, data)
	end)
end]],
	[[local function readSaveBudget()
	if not store then
		return nil
	end
	local ok, value = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardWrite)
	end)
	if ok and type(value) == "number" then
		return value
	end
	ok, value = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementAsync)
	end)
	if ok and type(value) == "number" then
		return value
	end
	return nil
end

-- Save with UpdateAsync so the write only lands when this server still owns the session lock.
local function updateWithLock(player, snapshot)
	local key = SaveLogic.keyFor(player.UserId)
	local blocked = false
	local ok, result = pcall(function()
		return store:UpdateAsync(key, function(old)
			local doc = type(old) == "table" and old or nil
			if doc ~= nil and not SaveLogic.isMyLock(doc.sessionLock, jobId) then
				blocked = true
				return nil
			end
			local out = SaveLogic.sanitize(snapshot)
			out.sessionLock = { job = jobId, at = os.time() }
			return out
		end)
	end)
	if blocked then
		return false, "session lock is held by another server"
	end
	if not ok then
		return false, tostring(result)
	end
	if result == nil then
		return false, "save was cancelled"
	end
	return true, nil
end

-- Up to SaveLogic.MaxAttempts tries with exponential backoff (1 s, then 2 s).
local function runSaveAttempts(player, snapshot, session)
	local lastErr = nil
	for attempt = 1, SaveLogic.MaxAttempts do
		local ok, err = updateWithLock(player, snapshot)
		if ok then
			if session then
				session.lockAt = os.time()
			end
			return true, nil
		end
		lastErr = err
		if err == "session lock is held by another server" then
			break
		end
		local delay = SaveLogic.retryDelay(attempt)
		if delay then
			task.wait(delay)
		end
	end
	return false, lastErr
end

local function releaseSessionLock(player, session)
	if not store or not session or not session.hasLock then
		return true
	end
	local key = SaveLogic.keyFor(player.UserId)
	local ok, result = pcall(function()
		return store:UpdateAsync(key, function(old)
			if type(old) ~= "table" then
				return nil
			end
			if not SaveLogic.isMyLock(old.sessionLock, jobId) then
				return nil
			end
			local out = table.clone(old)
			out.sessionLock = nil
			return out
		end)
	end)
	if ok then
		session.hasLock = false
		return true
	end
	warn("[SaveData] Could not release session lock for user " .. tostring(player.UserId) .. ": " .. tostring(result))
	return false
end

local function loadData(player)
	local session = {
		loaded = false,
		loadFailed = false,
		hasLock = false,
		lockAt = nil,
		localOnly = false,
		saving = false,
		pending = false,
		pendingReason = nil,
		released = false,
	}
	saveSessions[player] = session
	local fresh = SaveLogic.defaults()
	if not store then
		session.loaded = true
		session.localOnly = true
		playerData[player] = fresh
		return fresh
	end
	local key = SaveLogic.keyFor(player.UserId)
	local record = nil
	local lastErr = nil
	for attempt = 1, SaveLogic.MaxAttempts do
		local blocked = false
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(old)
				local doc = type(old) == "table" and old or {}
				if SaveLogic.isLockedByOther(doc.sessionLock, jobId, os.time()) then
					blocked = true
					return nil
				end
				local clean = SaveLogic.sanitize(doc)
				clean.sessionLock = { job = jobId, at = os.time() }
				return clean
			end)
		end)
		if ok and not blocked and type(result) == "table" then
			record = result
			break
		end
		if blocked then
			lastErr = "session lock is held by another server"
		else
			lastErr = tostring(result)
		end
		local delay = SaveLogic.retryDelay(attempt)
		if delay then
			task.wait(delay)
		end
	end
	if not record then
		session.loaded = true
		session.loadFailed = true
		playerData[player] = fresh
		warn(
			"[SaveData] Load failed for "
				.. player.Name
				.. " (user "
				.. tostring(player.UserId)
				.. "): "
				.. tostring(lastErr)
				.. ". Using a fresh default profile. This session will not save, so the existing save is not overwritten."
		)
		return fresh
	end
	session.hasLock = true
	session.lockAt = os.time()
	session.loaded = true
	local data = SaveLogic.sanitize(record)
	playerData[player] = data
	if session.released then
		playerData[player] = nil
		releaseSessionLock(player, session)
	end
	return data
end

-- Save the live profile. A profile that failed to load is never saved.
-- opts.critical = true for leaving, shutdown and large purchases; non-critical saves skip when the budget is low.
local function saveData(player, opts)
	opts = opts or {}
	local critical = opts.critical == true
	local reason = opts.reason or "save"
	local session = saveSessions[player]
	if not session or not session.loaded or session.loadFailed then
		if session and session.loadFailed then
			warn("[SaveData] Refused " .. reason .. " save for user " .. tostring(player.UserId) .. ": the profile did not load.")
		end
		return false
	end
	if not store or session.localOnly or not playerData[player] then
		return false
	end
	if not critical and session.hasLock and SaveLogic.lockRefreshDue(session.lockAt, os.time()) then
		critical = true -- keep the session lock fresh even when the budget is low
	end
	local budget = readSaveBudget()
	if SaveLogic.shouldSkipSave(budget, critical) then
		warn(
			"[SaveData] Skipped "
				.. reason
				.. " save for "
				.. player.Name
				.. " (user "
				.. tostring(player.UserId)
				.. "): DataStore request budget is low ("
				.. tostring(budget)
				.. " < "
				.. tostring(SaveLogic.MinSaveBudget)
				.. ")."
		)
		return false
	end
	session.pending = true
	session.pendingReason = reason
	if session.saving then
		return true
	end
	session.saving = true
	pendingWrites += 1
	local ok, err = true, nil
	while session.pending do
		if session.released or not playerData[player] then
			session.pending = false
			session.pendingReason = nil
			break
		end
		local snap = SaveLogic.sanitize(playerData[player])
		local useReason = session.pendingReason or reason
		session.pending = false
		session.pendingReason = nil
		ok, err = runSaveAttempts(player, snap, session)
		if not ok then
			warn("[SaveData] " .. useReason .. " save failed for " .. player.Name .. " (user " .. tostring(player.UserId) .. "): " .. tostring(err))
			break
		end
	end
	session.saving = false
	pendingWrites -= 1
	return ok, err
end]],
	"local function readSaveBudget()",
	"GameServer reliable load/save (SaveLogic, session lock, retry, budget guard)"
)

patchText(
	gameServer,
	[[	data.packsOpened = (data.packsOpened or 0) + 1
	updateStats(player)
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	data.packsOpened = (data.packsOpened or 0) + 1
	updateStats(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "pack_open" })
	end)]],
	'reason = "pack_open"',
	"GameServer pack open save"
)

patchText(
	gameServer,
	[[	data.coins = data.coins - cost
	data.upgrades[name] = level + 1
	updateStats(player)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	data.coins = data.coins - cost
	data.upgrades[name] = level + 1
	updateStats(player)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "upgrade" })
	end)]],
	'reason = "upgrade"',
	"GameServer upgrade purchase save"
)

patchText(
	gameServer,
	[[	data.audioMuted = clean.audioMuted
	data.audioVolume = clean.audioVolume
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	data.audioMuted = clean.audioMuted
	data.audioVolume = clean.audioVolume
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = false, reason = "audio" })
	end)]],
	'reason = "audio"',
	"GameServer audio settings save"
)

patchText(
	gameServer,
	[[	data.carried = data.carried or {}
	table.insert(data.carried, packId)
	restockPedestal(packId)
	guardianReleaseFor(player, packId)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	data.carried = data.carried or {}
	table.insert(data.carried, packId)
	restockPedestal(packId)
	guardianReleaseFor(player, packId)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "pack_secure" })
	end)]],
	'reason = "pack_secure"',
	"GameServer secured pack save"
)

patchText(
	gameServer,
	[[	if treadmillServer then
		treadmillServer.onPlotAssigned(player)
	end
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	if treadmillServer then
		treadmillServer.onPlotAssigned(player)
	end
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = false, reason = "plot" })
	end)]],
	'reason = "plot"',
	"GameServer plot assign save"
)

patchText(
	gameServer,
	[[	data.rebirths = (data.rebirths or 0) + 1
	updateStats(player)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	data.rebirths = (data.rebirths or 0) + 1
	updateStats(player)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "rebirth" })
	end)]],
	'reason = "rebirth"',
	"GameServer rebirth save"
)

patchText(
	gameServer,
	[[	data.coins = data.coins - cost
	data.helpers = { tier = tier }
	updateStats(player)
	refreshHelper(player)
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)]],
	[[	data.coins = data.coins - cost
	data.helpers = { tier = tier }
	updateStats(player)
	refreshHelper(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "helper" })
	end)]],
	'reason = "helper"',
	"GameServer helper purchase save"
)

patchText(
	gameServer,
	[[Players.PlayerRemoving:Connect(function(player)
	releaseCarriedPack(player)
	if hatchServer then
		hatchServer.onPlayerRemoving(player)
	end
	if treadmillServer then
		treadmillServer.onPlayerRemoving(player)
	end
	saveData(player)
	clearHelper(player)
	playerData[player] = nil
	updatePlotBoards()
end)]],
	[[Players.PlayerRemoving:Connect(function(player)
	releaseCarriedPack(player)
	if hatchServer then
		hatchServer.onPlayerRemoving(player)
	end
	if treadmillServer then
		treadmillServer.onPlayerRemoving(player)
	end
	local session = saveSessions[player]
	local data = playerData[player]
	local snapshot = nil
	if session then
		session.released = true
		if data and not session.loadFailed then
			snapshot = SaveLogic.sanitize(data)
		end
	end
	-- Release the live profile and every per-player table now, so server memory does not grow.
	playerData[player] = nil
	saveSessions[player] = nil
	lastGateNotice[player] = nil
	clearHelper(player)
	updatePlotBoards()
	if not session then
		return
	end
	if session.loadFailed then
		warn("[SaveData] Skipped leave save for " .. player.Name .. " (user " .. tostring(player.UserId) .. "): the profile did not load.")
		return
	end
	if not store or session.localOnly or snapshot == nil then
		return
	end
	pendingWrites += 1
	task.spawn(function()
		-- Wait for an in-flight save, write the final profile, then release the session lock.
		local waited = 0
		while session.saving and waited < 15 do
			task.wait(0.1)
			waited += 0.1
		end
		local ok, err = runSaveAttempts(player, snapshot, session)
		if not ok then
			warn("[SaveData] Leave save failed for " .. player.Name .. " (user " .. tostring(player.UserId) .. "): " .. tostring(err))
		end
		releaseSessionLock(player, session)
		pendingWrites -= 1
	end)
end)]],
	"local snapshot = nil",
	"GameServer PlayerRemoving leave save and memory release"
)

patchText(
	gameServer,
	[[-- Autosave every 60 seconds
 task.spawn(function()
	while true do
		task.wait(60)
		for player in pairs(playerData) do
			saveData(player)
		end
	end
end)

game:BindToClose(function()
	for player in pairs(playerData) do
		saveData(player)
	end
end)]],
	[[-- Autosave every SaveLogic.SaveIntervalSeconds (60 s). Non-critical: skipped when the request budget is low.
task.spawn(function()
	while true do
		task.wait(SaveLogic.SaveIntervalSeconds)
		for player in pairs(playerData) do
			task.spawn(function()
				saveData(player, { critical = false, reason = "autosave" })
			end)
		end
	end
end)

-- Shutdown: save every loaded profile, release every session lock, and wait for the writes to finish.
local function shutdownSave()
	for player, data in pairs(playerData) do
		local session = saveSessions[player]
		if session and not session.loadFailed and store and not session.localOnly then
			local snapshot = SaveLogic.sanitize(data)
			pendingWrites += 1
			task.spawn(function()
				local waited = 0
				while session.saving and waited < 10 do
					task.wait(0.1)
					waited += 0.1
				end
				local ok, err = runSaveAttempts(player, snapshot, session)
				if not ok then
					warn("[SaveData] Shutdown save failed for user " .. tostring(player.UserId) .. ": " .. tostring(err))
				end
				releaseSessionLock(player, session)
				pendingWrites -= 1
			end)
		end
	end
	local started = os.clock()
	while pendingWrites > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
	for player in pairs(playerData) do
		playerData[player] = nil
		saveSessions[player] = nil
	end
end

game:BindToClose(function()
	shutdownSave()
end)]],
	"local function shutdownSave()",
	"GameServer 60 s autosave and shutdown save"
)

-- ===== 3. ServerScriptService.HatchServer =====
local hatchServer = mustFind(ServerScriptService, "HatchServer")

patchText(
	hatchServer,
	[[		local inc = GameLogic.unitIncomeFor(record) * GameLogic.rebirthMultiplier(data)
		notify(player, card.name .. " hatched! +" .. formatCoins(inc) .. "/s")
		pushState(player)
		task.spawn(function()
			saveData(player)
		end)]],
	[[		local inc = GameLogic.unitIncomeFor(record) * GameLogic.rebirthMultiplier(data)
		notify(player, card.name .. " hatched! +" .. formatCoins(inc) .. "/s")
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = true, reason = "hatch" })
		end)]],
	'reason = "hatch"',
	"HatchServer hatch save"
)

patchText(
	hatchServer,
	[[		local text = hidden and "Unit hidden. It still earns coins." or "Unit shown in your plot."
		notify(player, text)
		pushState(player)
		task.spawn(function()
			saveData(player)
		end)]],
	[[		local text = hidden and "Unit hidden. It still earns coins." or "Unit shown in your plot."
		notify(player, text)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = false, reason = "unit_visibility" })
		end)]],
	'reason = "unit_visibility"',
	"HatchServer unit visibility save"
)

patchText(
	hatchServer,
	[[		local text = "Sold duplicate " .. (card and card.name or "unit") .. " for +$" .. formatCoins(value)
		notify(player, text)
		pushState(player)
		task.spawn(function()
			saveData(player)
		end)]],
	[[		local text = "Sold duplicate " .. (card and card.name or "unit") .. " for +$" .. formatCoins(value)
		notify(player, text)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = true, reason = "sell" })
		end)]],
	'reason = "sell"',
	"HatchServer sell unit save"
)

-- ===== 4. ServerScriptService.TreadmillServer =====
local treadmillServer = mustFind(ServerScriptService, "TreadmillServer")

patchText(
	treadmillServer,
	[[		local text = "Treadmill level " .. (level + 1) .. ": +" .. gain .. " Speed"
		notify(player, text)
		task.spawn(function()
			saveData(player)
		end)]],
	[[		local text = "Treadmill level " .. (level + 1) .. ": +" .. gain .. " Speed"
		notify(player, text)
		task.spawn(function()
			saveData(player, { critical = true, reason = "treadmill" })
		end)]],
	'reason = "treadmill"',
	"TreadmillServer upgrade save"
)

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
