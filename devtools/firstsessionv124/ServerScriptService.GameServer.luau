-- GameServer: player data (coins, speed, rebirths, cards), pack pedestals, carrying and opening packs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local PackRoller = require(ReplicatedStorage:WaitForChild("PackRoller"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))
local FeelLogic = require(ReplicatedStorage:WaitForChild("FeelLogic"))
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local NetGuard = require(ReplicatedStorage:WaitForChild("NetGuard"))
local DailyLogic = require(ReplicatedStorage:WaitForChild("DailyLogic"))
local ReturnLogic = require(ReplicatedStorage:WaitForChild("ReturnLogic"))
local SocialLogic = require(ReplicatedStorage:WaitForChild("SocialLogic"))
local PlotMachineLogic = require(ReplicatedStorage:WaitForChild("PlotMachineLogic"))
local StateDelta = require(ReplicatedStorage:WaitForChild("StateDelta"))
local AssetCache = require(ReplicatedStorage:WaitForChild("AssetCache"))
local Funnel = require(ReplicatedStorage:WaitForChild("Funnel"))
local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))
local RigCache = require(script.Parent:WaitForChild("RigCache"))
local HatchServer = require(script.Parent:WaitForChild("HatchServer"))
local TreadmillServer = require(script.Parent:WaitForChild("TreadmillServer"))

-- Real prop models: PropServer swaps the plain-part plot props for PropManifest models, PropCatalog picks helpers.
local okPropCatalog, PropCatalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("PropCatalog", 10))
end)
if not okPropCatalog or type(PropCatalog) ~= "table" then
	PropCatalog = nil
	warn("[GameServer] PropCatalog missing: " .. tostring(okPropCatalog) .. " - helpers use the floating robot.")
end
local okPropServer, PropServer = pcall(function()
	return require(script.Parent:WaitForChild("PropServer", 10))
end)
if not okPropServer or type(PropServer) ~= "table" then
	PropServer = nil
	warn("[GameServer] PropServer missing: " .. tostring(okPropServer) .. " - props use the plain-part models.")
end

-- Real guardian models: GuardianManifest maps a zone to ServerStorage.Guardian_<modelAssetId> modules.
local okGuardianCatalog, GuardianCatalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("GuardianCatalog", 10))
end)
if not okGuardianCatalog or type(GuardianCatalog) ~= "table" then
	GuardianCatalog = nil
	warn(
		"[GameServer] GuardianCatalog missing: "
			.. tostring(okGuardianCatalog)
			.. " - guardians use the part-built stand-in."
	)
end

-- Standard R15 catalog: official R15 animation ids and walk/run clip speed sync for the R15 guardians.
local okR15Catalog, R15Catalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("R15Catalog", 10))
end)
if not okR15Catalog or type(R15Catalog) ~= "table" then
	R15Catalog = nil
	warn("[GameServer] R15Catalog missing: " .. tostring(okR15Catalog) .. " - R15 guardians use fixed speed clips.")
end

-- Custom R15 clips (ServerStorage.AnimCatalog) and their one-time loader (ReplicatedStorage.R15AnimClips).
-- Stock R15 clips from the module stay as the fallback whenever a custom track is missing.
local okAnimCatalog, AnimCatalog = pcall(function()
	return require(ServerStorage:WaitForChild("AnimCatalog", 10))
end)
if not okAnimCatalog or type(AnimCatalog) ~= "table" then
	AnimCatalog = nil
	warn("[GameServer] AnimCatalog missing: " .. tostring(okAnimCatalog) .. " - guardians keep the stock R15 clips.")
end
local okAnimClips, R15AnimClips = pcall(function()
	return require(ReplicatedStorage:WaitForChild("R15AnimClips", 10))
end)
if not okAnimClips or type(R15AnimClips) ~= "table" then
	R15AnimClips = nil
	warn("[GameServer] R15AnimClips missing: " .. tostring(okAnimClips) .. " - guardians keep the stock R15 clips.")
end

-- ANIM_V81 stages 3-4: clip data and the shared AnimationPlayer helper for the guardian wake chain and chase scale.
local okAnimV81Clips, AnimV81Clips = pcall(function()
	return require(ReplicatedStorage:WaitForChild("AnimV81Clips", 10))
end)
if not okAnimV81Clips or type(AnimV81Clips) ~= "table" then
	AnimV81Clips = nil
end
local okAnimationPlayer, AnimationPlayerModule = pcall(function()
	return require(ReplicatedStorage:WaitForChild("AnimationPlayer", 10))
end)
local AnimationPlayer = nil
if okAnimV81Clips and okAnimationPlayer and AnimV81Clips and type(AnimationPlayerModule) == "table" then
	AnimationPlayer = AnimationPlayerModule.new(AnimV81Clips)
end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ClaimDaily = Remotes:FindFirstChild("ClaimDaily")
if not ClaimDaily then
	ClaimDaily = Instance.new("RemoteFunction")
	ClaimDaily.Name = "ClaimDaily"
	ClaimDaily.Parent = Remotes
end
local GetLeaderboard = Remotes:FindFirstChild("GetLeaderboard")
if not GetLeaderboard then
	GetLeaderboard = Instance.new("RemoteFunction")
	GetLeaderboard.Name = "GetLeaderboard"
	GetLeaderboard.Parent = Remotes
end
local TrailAction = Remotes:FindFirstChild("TrailAction")
if not TrailAction then
	TrailAction = Instance.new("RemoteFunction")
	TrailAction.Name = "TrailAction"
	TrailAction.Parent = Remotes
end
local SummonAction = Remotes:FindFirstChild("SummonAction")
if not SummonAction then
	SummonAction = Instance.new("RemoteFunction")
	SummonAction.Name = "SummonAction"
	SummonAction.Parent = Remotes
end
-- First Minute pass (0.108.0): the HUD tells the server when the 9-card pack panel closes.
local PackPanelClosed = Remotes:FindFirstChild("PackPanelClosed")
if not PackPanelClosed then
	PackPanelClosed = Instance.new("RemoteEvent")
	PackPanelClosed.Name = "PackPanelClosed"
	PackPanelClosed.Parent = Remotes
end
-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer actions ("accept" or "later").
local StealOfferAction = Remotes:FindFirstChild("StealOfferAction")
if not StealOfferAction then
	StealOfferAction = Instance.new("RemoteEvent")
	StealOfferAction.Name = "StealOfferAction"
	StealOfferAction.Parent = Remotes
end
local GetState = Remotes:WaitForChild("GetState")
local TakePack = Remotes:WaitForChild("TakePack")
local OpenPack = Remotes:WaitForChild("OpenPack")
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade")
local PackOpenedEvent = Remotes:WaitForChild("PackOpened")
local NotifyEvent = Remotes:WaitForChild("Notify")
local StateChangedEvent = Remotes:WaitForChild("StateChanged")
local Rebirth = Remotes:WaitForChild("Rebirth")
local BuyHelper = Remotes:WaitForChild("BuyHelper")
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local PackCarry = require(ReplicatedStorage:WaitForChild("PackCarryV81"))
local AudioCue = Remotes:WaitForChild("AudioCue")
local SetAudioSettings = Remotes:WaitForChild("SetAudioSettings")
local SetSlowMode = Remotes:WaitForChild("SetSlowMode")
local GuideAction = Remotes:WaitForChild("GuideAction")

-- Full number with commas for toast text, e.g. 4500 -> "4,500".
local function commaNumber(n)
	local res = tostring(math.floor(tonumber(n) or 0))
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

-- DataStore works only when the place is published. In a local file, data stays for the session.
local SaveLogic = require(ReplicatedStorage:WaitForChild("SaveLogic"))
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))
local SummonsLogic = require(ReplicatedStorage:WaitForChild("SummonsLogic"))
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
		warn(
			"[SaveData] DataStore unavailable: " .. tostring(result) .. " - progress stays in memory for this session."
		)
	end
end
-- Leaderboard ordered store: income per second keyed by UserId. Server reads and writes only;
-- every call is wrapped in pcall so a DataStore error never breaks the game.
local orderedStore = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(SocialLogic.DataStoreName)
	end)
	if ok then
		orderedStore = result
	else
		warn(
			"[Leaderboard] OrderedDataStore unavailable: "
				.. tostring(result)
				.. " - leaderboard stays empty for this session."
		)
	end
end

local playerData = {}
-- 0.74.0 anti-teleport: [player] = MovementMath teleport track (last trusted root position + lag credit).
local teleportTracks = {}
-- One welcome-back card per return, for the current session only (not saved).
local dailyComeback = {}
-- Returning-player card shown once per return after a day away (0.55.0). Cleared on leave.
local returnHook = {}
-- [player] = { loaded, loadFailed, hasLock, localOnly, saving, pending, pendingReason, released }
local saveSessions = {}
local pendingWrites = 0
local sessionSeq = 0
local leaveSaves = {} -- [userId] = true while a leave save is still running
local RESTOCK_SECONDS = 5
local REACH_DISTANCE = 30

local ZONE_COLORS = {
	Color3.fromRGB(100, 220, 90),
	Color3.fromRGB(255, 215, 70),
	Color3.fromRGB(240, 200, 140),
	Color3.fromRGB(245, 245, 250),
	Color3.fromRGB(140, 200, 255),
	Color3.fromRGB(190, 120, 240),
}

local mapAdditions = workspace:WaitForChild("MapAdditions")

local function defaultData()
	return SaveLogic.defaults()
end

-- Forward declarations for the guardian system (defined below).
local guardians = {}
local guardianOnTake
local guardianReleaseFor
local guardianReleaseCardFor
local summonRuntime = {}
local summonRecords = {}
local hatchServer = nil
local treadmillServer = nil
local function plotIsShared(player)
	local data = playerData[player]
	if not data or not data.plot or data.plot == 0 then
		return false
	end
	for _, other in pairs(playerData) do
		if other ~= data and other.plot == data.plot then
			return true
		end
	end
	return false
end

local function notify(player, text)
	NotifyEvent:FireClient(player, text)
end

-- Sound cues for the client AudioController. pcall keeps audio from breaking gameplay.
local function audioCue(player, name, position)
	if not player then
		return
	end
	pcall(function()
		AudioCue:FireClient(player, name, position)
	end)
end

local function audioCueAll(name, position)
	pcall(function()
		AudioCue:FireAllClients(name, position)
	end)
end

-- Feel pass cue (0.42.0): server-driven only, once per event (docs/FEEL.md).
local function feelCue(player, moment, data)
	if not player then
		return
	end
	local payload = data or {}
	payload.moment = moment
	pcall(function()
		AudioCue:FireClient(player, "feel", payload)
	end)
end

local function cardRank(copies)
	return math.min(GameConfig.MaxCardRank, copies)
end

local function ownedCount(data)
	local n = 0
	for _ in pairs(data.cards) do
		n = n + 1
	end
	return n
end

-- 0.111.0 Retention stage 5: [player] = true after the one-shot rebirth-ready cue for this life.
local rebirthReadyCued = {}
-- 0.118.0 First 30 seconds stage 2: zone chapter state, session only and never saved.
-- [player] = { [zone] = true } once a chapter has shown; [player] = previous Speed for crossings.
local zoneChaptersShown = {}
local zoneChapterLast = {}
-- 0.122.0 After Rebirth (docs/AFTERREBIRTH_V122.md): [player] = last Collector Rank index
-- announced this session. Session only, never saved.
local rankBannerShown = {}
-- Forward declaration so updateStats can schedule the one-time collection-complete save.
local saveData

local function showRankBanner(player, rankIndex)
	local ok, info = pcall(FirstHelpLogic.rankBannerInfo, rankIndex, 0)
	if not ok or type(info) ~= "table" then
		return
	end
	local seconds = tonumber(FirstHelpLogic.RankBanner.Seconds) or 4.5
	player:SetAttribute("RankBanner", rankIndex)
	audioCue(player, FirstHelpLogic.RankBanner.Chime or "level_up")
	task.delay(seconds, function()
		if player.Parent and player:GetAttribute("RankBanner") == rankIndex then
			player:SetAttribute("RankBanner", nil)
		end
	end)
end

local function updateStats(player)
	local data = playerData[player]
	if not data then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	ls.Coins.Value = data.coins
	ls.Speed.Value = data.speed
	ls.Rebirths.Value = data.rebirths
	ls.Cards.Value = ownedCount(data)
	-- 0.111.0 Retention stage 1: bestSpeed only rises, so zones stay open after a rebirth.
	GameLogic.noteBestSpeed(data)
	-- 0.111.0 Retention stage 5: one-shot cue when current Speed first reaches the rebirth gate.
	if (data.speed or 0) >= GameConfig.RebirthSpeedRequired and not rebirthReadyCued[player] then
		rebirthReadyCued[player] = true
		notify(player, GameConfig.RebirthReadyText)
		audioCue(player, GameConfig.RebirthReadyCue)
	end
	-- 0.118.0 First 30 seconds stage 2: one chapter per gate opening (100..500 Speed), once
	-- per session. Session-only table, never written to the save.
	local nowSpeed = math.max(0, tonumber(data.speed) or 0)
	local prevSpeed = zoneChapterLast[player]
	if prevSpeed == nil then
		zoneChapterLast[player] = nowSpeed
	else
		zoneChapterLast[player] = nowSpeed
		local crossed = FirstHelpLogic.crossedChapters(prevSpeed, nowSpeed, zoneChaptersShown[player])
		if #crossed > 0 then
			local shown = zoneChaptersShown[player] or {}
			zoneChaptersShown[player] = shown
			local chapterSeconds = tonumber(FirstHelpLogic.ZoneChapter.Seconds) or 4.5
			local chime = FirstHelpLogic.ZoneChapter.Chime or GameConfig.RebirthReadyCue
			for i, zone in ipairs(crossed) do
				shown[zone] = true
				task.delay((i - 1) * (chapterSeconds + 0.4), function()
					if not player.Parent or not playerData[player] then
						return
					end
					player:SetAttribute("ZoneChapter", zone)
					audioCue(player, chime)
					task.delay(chapterSeconds, function()
						if player.Parent and player:GetAttribute("ZoneChapter") == zone then
							player:SetAttribute("ZoneChapter", nil)
						end
					end)
				end)
			end
		end
	end
	-- 0.122.0 After Rebirth stage 1 and stage 3 (docs/AFTERREBIRTH_V122.md): Collector Rank on
	-- distinct units owned from the save, and the one-time collection-complete banner when all 55
	-- cards are owned. The rank-up banner is session only (rankBannerShown, never saved). The
	-- collection boolean collectionCompleteShown is saved (save v3) and fires once per save.
	local unitsDistinct = FirstHelpLogic.distinctUnitCount(data.units)
	local rankNow = FirstHelpLogic.rankIndexFor(unitsDistinct)
	local seenRank = rankBannerShown[player]
	if seenRank == nil then
		rankBannerShown[player] = rankNow
	elseif rankNow > seenRank then
		rankBannerShown[player] = rankNow
		if not FirstHelpLogic.collectionCompletePending(data.cards, data.collectionCompleteShown) then
			showRankBanner(player, rankNow)
		end
	end
	if FirstHelpLogic.collectionCompletePending(data.cards, data.collectionCompleteShown) then
		data.collectionCompleteShown = true
		local collectionSeconds = tonumber(FirstHelpLogic.CollectionBanner.Seconds) or 4.5
		player:SetAttribute("CollectionBanner", true)
		audioCue(player, FirstHelpLogic.CollectionBanner.Chime or "level_up")
		task.delay(collectionSeconds, function()
			if player.Parent and player:GetAttribute("CollectionBanner") == true then
				player:SetAttribute("CollectionBanner", nil)
			end
			local liveData = playerData[player]
			if player.Parent and liveData then
				local finalRank = FirstHelpLogic.rankIndexFor(FirstHelpLogic.distinctUnitCount(liveData.units))
				rankBannerShown[player] = finalRank
				showRankBanner(player, finalRank)
			end
		end)
		task.spawn(function()
			saveData(player, { critical = true, reason = "collection_complete" })
		end)
	end
	-- 0.51.0: local labels on the plot Speed ring and Helper Station read these attributes.
	local tLevel = GameLogic.treadmillLevel(data)
	local tCost = GameLogic.treadmillCost(tLevel)
	player:SetAttribute("OwnTreadmillLevel", tLevel)
	player:SetAttribute("OwnTreadmillCost", tCost or 0)
	player:SetAttribute("OwnTreadmillGain", if tCost then GameLogic.treadmillSpeedGain(tLevel + 1) else 0)
	local hTier = GameLogic.helperTier(data)
	local hInfo = GameLogic.helperInfo(data)
	local hNext = GameConfig.Helpers[hTier + 1]
	local hNextCost = if hNext then GameLogic.helperUpgradeCost(data, hTier + 1) or 0 else 0
	local hNextAdd = if hNext then math.max(0, hNext.Income - (if hInfo then hInfo.Income else 0)) else 0
	player:SetAttribute("HelperTier", hTier)
	player:SetAttribute("HelperIncome", GameLogic.helperIncome(data))
	player:SetAttribute("HelperNextPrice", hNextCost)
	player:SetAttribute("HelperNextAdded", hNextAdd)
	-- 0.52.0: MovementVfx reads the equipped trail id from this attribute; owns count is for UI/debug.
	local trailState = TrailsLogic.sanitizeState(data.trails)
	player:SetAttribute("EquippedTrail", trailState.equipped)
	player:SetAttribute("OwnedTrails", #trailState.owned)
	-- 0.53.0: owned count and active summon id for UI/debug.
	local summonState = SummonsLogic.sanitizeState(data.summons)
	player:SetAttribute("OwnedSummons", #summonState.owned)
	local summonRec = summonRecords[player]
	player:SetAttribute("ActiveSummon", if summonRec then summonRec.id else "")
end

local function buildState(player)
	local data = playerData[player]
	if not data then
		return nil
	end
	if not data.daily then
		data.daily = DailyLogic.defaultState(0)
	end
	DailyLogic.ensureDay(data.daily, os.time())
	return {
		coins = data.coins,
		speed = data.speed,
		bestSpeed = GameLogic.zoneSpeed(data),
		rebirths = data.rebirths,
		rebirthMultiplier = GameLogic.rebirthMultiplier(data),
		helperTier = GameLogic.helperTier(data),
		helperIncome = GameLogic.helperIncome(data),
		cards = data.cards,
		upgrades = data.upgrades,
		helpers = data.helpers or { tier = 0 },
		packsOpened = data.packsOpened or 0,
		incomePerSecond = GameLogic.incomePerSecond(data),
		speedPerSecond = GameLogic.speedPerSecond(data),
		carrying = PackCarry.getCarriedPack(player),
		carried = data.carried or {},
		plot = data.plot or 0,
		plotShared = plotIsShared(player),
		treadmillLevel = GameLogic.treadmillLevel(data),
		units = data.units or {},
		unitIncome = GameLogic.unitIncomePerSecond(data),
		carryingCard = player:GetAttribute("CarryingCardId"),
		carryingCardRarity = player:GetAttribute("CarryingCardRarity"),
		openLuck = GameConfig.OpenLuckMultiplier,
		audioMuted = data.audioMuted == true,
		audioVolume = AudioLogic.clampVolume(data.audioVolume),
		audioMusicVolume = AudioLogic.sanitizeSettings(data).audioMusicVolume,
		audioEffectsVolume = AudioLogic.sanitizeSettings(data).audioEffectsVolume,
		audioAmbienceVolume = AudioLogic.sanitizeSettings(data).audioAmbienceVolume,
		slowMode = data.slowMode == true,
		trails = TrailsLogic.sanitizeState(data.trails),
		summons = SummonsLogic.stateFor(data.summons, summonRuntime[player]),
		daily = data.daily,
		dailyEarn = data.daily and data.daily.progress.earn or 0,
		dailyComeback = dailyComeback[player],
		returnHook = returnHook[player],
	}
end

local function pushState(player)
	if player.Parent then
		StateChangedEvent:FireClient(player, buildState(player))
	end
end

-- Tick pushes: send only the changed scalar fields. Full state stays for join, rebirth and structural changes.
local function pushDelta(player, patch)
	if not player.Parent or not playerData[player] then
		return
	end
	local payload = StateDelta.message(patch)
	if payload then
		StateChangedEvent:FireClient(player, payload)
	else
		pushState(player)
	end
end

local function createLeaderstats(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({ "Coins", "Speed", "Rebirths", "Cards" }) do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Value = 0
		v.Parent = ls
	end
	ls.Parent = player
end

local function readSaveBudget()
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

-- Save with UpdateAsync so the write only lands when this session still owns the session lock.
local function updateWithLock(player, snapshot, session)
	local key = SaveLogic.keyFor(player.UserId)
	local sid = session and session.sid or nil
	local blocked = false
	local blockReason = nil
	local ok, result = pcall(function()
		return store:UpdateAsync(key, function(old)
			local out = SaveLogic.sanitize(snapshot)
			local allowed, reason = SaveLogic.shouldAcceptSave(old, out, jobId, sid)
			if not allowed then
				blocked = true
				blockReason = reason
				return nil
			end
			out.sessionLock = { job = jobId, sid = sid, at = os.time() }
			return out
		end)
	end)
	if blocked then
		return false, blockReason or "session lock is held by another server"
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
		local ok, err = updateWithLock(player, snapshot, session)
		if ok then
			if session then
				session.lockAt = os.time()
			end
			return true, nil
		end
		lastErr = err
		if SaveLogic.isPermanentSaveError(err) then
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
			if not SaveLogic.isMyLock(old.sessionLock, jobId, session.sid) then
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

-- A new session waits for the old leave save of the same player on this server before it loads.
local function waitForLeaveSave(userId, limit)
	local waited = 0
	while leaveSaves[userId] and waited < limit do
		task.wait(0.1)
		waited += 0.1
	end
end

local function loadData(player)
	sessionSeq += 1
	local session = {
		loaded = false,
		loadFailed = false,
		hasLock = false,
		lockAt = nil,
		localOnly = false,
		saving = false,
		pending = false,
		pendingReason = nil,
		deferred = false,
		deferredReason = nil,
		retryScheduled = false,
		released = false,
		sid = SaveLogic.makeSessionId(jobId, sessionSeq, os.time()),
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
	waitForLeaveSave(player.UserId, 10)
	for attempt = 1, SaveLogic.MaxAttempts do
		local blocked = false
		local blockReason = nil
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(old)
				if SaveLogic.isUnreadableRecord(old) then
					blocked = true
					blockReason = "saved record is unreadable"
					return nil
				end
				local doc = type(old) == "table" and old or {}
				if SaveLogic.isLockedByOther(doc.sessionLock, jobId, os.time(), session.sid) then
					blocked = true
					blockReason = "session lock is held by another server"
					return nil
				end
				local clean = SaveLogic.sanitize(doc)
				if SaveLogic.wouldWipe(doc, clean) then
					blocked = true
					blockReason = "saved record is unreadable"
					return nil
				end
				clean.sessionLock = { job = jobId, sid = session.sid, at = os.time() }
				return clean
			end)
		end)
		if ok and not blocked and type(result) == "table" then
			record = result
			break
		end
		if blocked then
			lastErr = blockReason or "session lock is held by another server"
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
		if not session.released then
			playerData[player] = fresh
		end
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
-- 0.68.0 fair play: the save snapshot carries the live summon cooldowns (future ends only,
-- never the 20 s active window). The live profile keeps owned-only summons.
local function profileSnapshot(player)
	local data = playerData[player]
	if not data then
		return nil
	end
	local copy = table.clone(data)
	copy.summons = SummonsLogic.savedState(data.summons, summonRuntime[player], workspace:GetServerTimeNow())
	return SaveLogic.sanitize(copy)
end

function saveData(player, opts)
	opts = opts or {}
	local critical = opts.critical == true
	local reason = opts.reason or "save"
	local session = saveSessions[player]
	if not session or not session.loaded or session.loadFailed then
		if session and session.loadFailed then
			warn(
				"[SaveData] Refused "
					.. reason
					.. " save for user "
					.. tostring(player.UserId)
					.. ": the profile did not load."
			)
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
				.. "). Retrying in "
				.. tostring(SaveLogic.BudgetRetrySeconds)
				.. " s."
		)
		-- Keep the skipped save queued and retry it later instead of dropping it.
		session.deferred = true
		session.deferredReason = reason
		if not session.retryScheduled then
			session.retryScheduled = true
			task.delay(SaveLogic.BudgetRetrySeconds, function()
				session.retryScheduled = false
				if session.released or saveSessions[player] ~= session then
					return
				end
				if not session.deferred then
					return
				end
				local retryReason = session.deferredReason or reason
				saveData(player, { critical = false, reason = retryReason })
			end)
		end
		return false
	end
	session.deferred = false
	session.deferredReason = nil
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
		local snap = profileSnapshot(player)
		if not snap then
			session.pending = false
			session.pendingReason = nil
			break
		end
		local useReason = session.pendingReason or reason
		session.pending = false
		session.pendingReason = nil
		ok, err = runSaveAttempts(player, snap, session)
		if not ok then
			warn(
				"[SaveData] "
					.. useReason
					.. " save failed for "
					.. player.Name
					.. " (user "
					.. tostring(player.UserId)
					.. "): "
					.. tostring(err)
			)
			break
		end
	end
	session.saving = false
	pendingWrites -= 1
	return ok, err
end

-- ===== First-session guide (0.35.0) =====
-- GuideStep is a player attribute: 0 = hidden/done, 1..3 = active step. Guided is saved in the profile.
local function setGuideStep(player, step)
	if type(step) ~= "number" or step < 1 or step > FirstHelpLogic.GuideCount then
		player:SetAttribute("GuideStep", 0)
		return false
	end
	player:SetAttribute("GuideStep", step)
	Funnel.log(player, "guide_step", { step = step })
	return true
end

-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer session state. Saved eligibility and
-- hasStolen live in SaveLogic; the rest is per session. Fresh saves only, once per session,
-- never after a stolen card, after the first unit lands and the steal toast has shown, and
-- never while the guide card is up.
local stealOfferSessions = {}
local function maybeShowStealOffer(player)
	local data = playerData[player]
	local st = stealOfferSessions[player]
	if not data or not st or st.shown or st.active or st.dismissed then
		return
	end
	local guideStep = tonumber(player:GetAttribute("GuideStep")) or 0
	local show = FirstHelpLogic.stealOfferVisible({
		fresh = data.stealEligible == true,
		stolenBefore = data.hasStolen == true,
		shown = st.shown,
		firstUnitLanded = st.firstUnitLanded,
		toastShown = st.toastShown,
		guideStep = guideStep,
	})
	if show then
		st.shown = true
		player:SetAttribute("StealOffer", true)
	end
end

local function finishGuide(player, skipped, step)
	local data = playerData[player]
	if not data then
		return
	end
	data.guided = true
	player:SetAttribute("GuideStep", 0)
	Funnel.log(player, "guide_done", { skipped = skipped == true, step = step })
	task.spawn(function()
		saveData(player, { critical = true, reason = "guide" })
	end)
end

local function advanceGuide(player, action)
	local data = playerData[player]
	if not data then
		return false
	end
	local step = tonumber(player:GetAttribute("GuideStep")) or 0
	local newStep, completed, skipped = FirstHelpLogic.advance(step, action)
	if skipped then
		finishGuide(player, true, step)
		return true
	end
	if completed then
		finishGuide(player, false, step)
		-- 0.113.0 Steal stage 1: one guide-end toast that tells the player they can steal a buried card.
		-- 0.115.0 First 30 seconds stage 1: delay the steal toast so the treadmill purchase
		-- toast shows first and the steal toast is not overwritten.
		task.delay(FirstHelpLogic.GuideDoneToastDelay or 3.6, function()
			if player.Parent and playerData[player] and (tonumber(player:GetAttribute("GuideStep")) or 0) == 0 then
				notify(player, FirstHelpLogic.Texts.GuideDoneToast)
				local st = stealOfferSessions[player]
				if st then
					st.toastShown = true
					-- 0.116.0: after the steal toast has shown, offer the first steal (fresh saves only).
					task.delay(FirstHelpLogic.OfferDelayAfterToast or 3.6, function()
						if
							player.Parent
							and playerData[player]
							and (tonumber(player:GetAttribute("GuideStep")) or 0) == 0
						then
							maybeShowStealOffer(player)
						end
					end)
				end
			end
		end)
		return true
	end
	if newStep ~= step and newStep >= 1 then
		player:SetAttribute("GuideStep", newStep)
		Funnel.log(player, "guide_step", { step = newStep })
		return true
	end
	return false
end

local function startGuide(player, fromShow)
	local data = playerData[player]
	if not data then
		return
	end
	if fromShow == true or data.guided ~= true then
		-- 0.116.0: the TRY A STEAL offer never sits on top of the guide card.
		player:SetAttribute("StealOffer", nil)
		player:SetAttribute("GuideStep", 1)
		Funnel.log(player, "guide_step", { step = 1 })
	else
		player:SetAttribute("GuideStep", 0)
	end
end

-- ===== Carry slowdown and walk speed (M4: Grip upgrade) =====
local function updateWalkSpeed(player)
	local data = playerData[player]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not data or not hum then
		return
	end
	local speed = GameConfig.WalkSpeed
	if PackCarry.getCarriedPack(player) or player:GetAttribute("CarryingCardId") then
		speed = speed * (1 - GameLogic.carrySlowPercent(data) / 100)
	end
	player:SetAttribute("BaseWalkSpeed", speed)
	hum.WalkSpeed = speed
end

-- ===== Pack pedestals =====
local pedestalByPack = {}

local function setPedestalTaken(ped, taken)
	ped:SetAttribute("Available", not taken)
	-- QC Pickup V81 stage 2: the prompt hides first (the moment the pack leaves), then the pack box
	-- and its PackSign hide or return together from the same flag on the 5 s restock.
	local prompt = ped:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = not taken
	end
	local visual = ped:FindFirstChild("PackVisual")
	if visual then
		visual.Transparency = taken and 1 or 0
		for _, sg in ipairs(visual:GetChildren()) do
			if sg:IsA("SurfaceGui") then
				sg.Enabled = not taken
			end
		end
	end
	local packSign = ped:FindFirstChild("PackSign")
	if packSign and packSign:IsA("BillboardGui") then
		packSign.Enabled = not taken
	end
end

local function restockPedestal(packId)
	local ped = pedestalByPack[packId]
	if not ped then
		return
	end
	task.delay(RESTOCK_SECONDS, function()
		if ped.Parent then
			ped:SetAttribute("TakenBy", nil)
			setPedestalTaken(ped, false)
		end
	end)
end

-- ===== Pedestal pack decoration: buried pack with rubble, crystals, glow ring and clover plate =====
-- QC Pack V81 stage 2: locked ZONEDRESS_V80 zone accents (p1 gold, p2 cyan, p3 mint, p4 purple, p5 blue, p6 gold).
local PEDESTAL_ACCENTS = {
	Color3.fromRGB(255, 190, 60),
	Color3.fromRGB(0, 212, 255),
	Color3.fromRGB(140, 255, 210),
	Color3.fromRGB(168, 85, 247),
	Color3.fromRGB(30, 144, 255),
	Color3.fromRGB(255, 190, 60),
}
local CLOVER_TEXT = { "x12", "x25", "x40", "x60", "x90", "x150" }

local function buildPackDecor(ped, pack)
	local zone = pack.zone
	local accent = PEDESTAL_ACCENTS[zone] or Color3.fromRGB(0, 212, 255)
	local old = ped:FindFirstChild("Decor")
	if old then
		old:Destroy()
	end
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	local topY = ped.Position.Y + ped.Size.Y / 2
	local cx, cz = ped.Position.X, ped.Position.Z
	local rng = Random.new(zone * 7919 + 13)
	local function dpart(name, size, cf, color, material, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Parent = decor
		return p
	end
	-- Broken grey stone slabs around the pack base: inner opening about 2.6, outer about 6.9 studs.
	for i = 1, 6 do
		local ang = math.rad(30 + (i - 1) * 60 + rng:NextNumber(-5, 5))
		local len = 2.15 + rng:NextNumber(0, 0.4)
		local wid = 1.45 + rng:NextNumber(0, 0.35)
		local thick = 0.42
		local pitch = math.rad(24 + rng:NextNumber(0, 11))
		local rIn = 1.3 + rng:NextNumber(0, 0.1)
		local cr = rIn + (len / 2) * math.cos(pitch) - (thick / 2) * math.sin(pitch)
		local cy = topY + (len / 2) * math.sin(pitch) + (thick / 2) * math.cos(pitch) - 0.06
		local cf = CFrame.new(cx + math.cos(ang) * cr, cy, cz + math.sin(ang) * cr)
			* CFrame.Angles(0, -ang, 0)
			* CFrame.Angles(0, 0, pitch)
			* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.15, 0.15))
		local g = rng:NextInteger(104, 140)
		dpart("RubbleSlab", Vector3.new(len, thick, wid), cf, Color3.fromRGB(g, g + 2, g + 6), Enum.Material.Slate)
	end
	-- Glowing crystal shards beside and behind the pack.
	for _, baseAng in ipairs({ 128, 152, 176, 205, 224 }) do
		local ang = math.rad(baseAng + rng:NextNumber(-7, 7))
		local r = 2.35 + rng:NextNumber(0, 0.55)
		local h = 1.5 + rng:NextNumber(0, 0.9)
		local tilt = math.rad(10 + rng:NextNumber(0, 20))
		local base = Vector3.new(cx + math.cos(ang) * r, topY - 0.12, cz + math.sin(ang) * r)
		local baseCF = CFrame.new(base) * CFrame.Angles(0, -ang, 0) * CFrame.Angles(0, 0, -tilt)
		local center = baseCF:PointToWorldSpace(Vector3.new(0, h / 2, 0))
		local cf = CFrame.new(center) * CFrame.Angles(0, -ang, 0) * CFrame.Angles(0, 0, -tilt)
		dpart("CrystalShard", Vector3.new(0.42, h, 0.42), cf, accent, Enum.Material.Neon)
		local tip = Instance.new("WedgePart")
		tip.Name = "CrystalTip"
		tip.Anchored = true
		tip.CanCollide = false
		tip.Size = Vector3.new(0.42, 0.8, 0.8)
		tip.Color = accent
		tip.Material = Enum.Material.Neon
		tip.TopSurface = Enum.SurfaceType.Smooth
		tip.BottomSurface = Enum.SurfaceType.Smooth
		tip.CFrame = cf * CFrame.new(0, h / 2 + 0.22, 0) * CFrame.Angles(math.rad(135), 0, 0)
		tip.Parent = decor
	end
	-- Flat glowing ring on the plinth top plus a soft point light.
	local ring = dpart(
		"GlowRing",
		Vector3.new(0.1, 6.2, 6.2),
		CFrame.new(cx, topY + 0.05, cz) * CFrame.Angles(0, 0, math.rad(90)),
		accent,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	ring.Transparency = 0.25
	dpart(
		"GlowRingMask",
		Vector3.new(0.12, 4.9, 4.9),
		CFrame.new(cx, topY + 0.07, cz) * CFrame.Angles(0, 0, math.rad(90)),
		ped.Color,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	local light = Instance.new("PointLight")
	light.Name = "PackGlow"
	light.Color = accent
	light.Brightness = 1.6
	light.Range = 11
	light.Shadows = false
	light.Parent = ring
	-- Dark clover plate with a green border and the zone number.
	local plateAng = math.rad(60)
	local pr = 2.9
	local plateCF = CFrame.new(cx + math.cos(plateAng) * pr, topY + 0.58, cz + math.sin(plateAng) * pr)
		* CFrame.Angles(math.rad(-14), math.rad(-18), 0)
	local plate = dpart(
		"CloverPlate",
		Vector3.new(2.2, 1.1, 0.14),
		plateCF,
		Color3.fromRGB(8, 24, 20),
		Enum.Material.SmoothPlastic
	)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "CloverGui"
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 64
		sg.LightInfluence = 0
		sg.Parent = plate
		local border = Instance.new("Frame")
		border.Name = "PlateFrame"
		border.Size = UDim2.fromScale(1, 1)
		border.BackgroundColor3 = Color3.fromRGB(8, 24, 20)
		border.BackgroundTransparency = 0.1
		border.BorderSizePixel = 0
		border.Parent = sg
		local bs = Instance.new("UIStroke")
		bs.Color = Color3.fromRGB(90, 230, 120)
		bs.Thickness = 3
		bs.Parent = border
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 6)
		bc.Parent = border
		local leafCol = Color3.fromRGB(80, 230, 120)
		for li, lp in ipairs({ { 24, 22 }, { 13, 35 }, { 35, 35 }, { 24, 48 } }) do
			local leaf = Instance.new("Frame")
			leaf.Name = "CloverLeaf" .. li
			leaf.Size = UDim2.fromOffset(22, 22)
			leaf.Position = UDim2.fromOffset(lp[1], lp[2])
			leaf.AnchorPoint = Vector2.new(0.5, 0.5)
			leaf.BackgroundColor3 = leafCol
			leaf.BorderSizePixel = 0
			leaf.Parent = border
			local lc = Instance.new("UICorner")
			lc.CornerRadius = UDim.new(1, 0)
			lc.Parent = leaf
		end
		local stem = Instance.new("Frame")
		stem.Name = "CloverStem"
		stem.Size = UDim2.fromOffset(5, 18)
		stem.Position = UDim2.fromOffset(32, 62)
		stem.AnchorPoint = Vector2.new(0.5, 0.5)
		stem.BackgroundColor3 = leafCol
		stem.BorderSizePixel = 0
		stem.Rotation = -35
		stem.Parent = border
		local txt = Instance.new("TextLabel")
		txt.Name = "CloverText"
		txt.BackgroundTransparency = 1
		txt.Position = UDim2.fromOffset(56, 4)
		txt.Size = UDim2.new(1, -62, 1, -8)
		txt.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
		txt.TextScaled = true
		txt.Text = CLOVER_TEXT[zone] or "x12"
		txt.TextColor3 = Color3.fromRGB(180, 255, 190)
		txt.Parent = border
		local ts = Instance.new("UIStroke")
		ts.Color = Color3.fromRGB(20, 90, 40)
		ts.Thickness = 2
		ts.Parent = txt
	end
	decor.Parent = ped
end

local function setupPedestals()
	local folder = mapAdditions:WaitForChild("PackPedestals")
	for _, ped in ipairs(folder:GetChildren()) do
		if ped:IsA("BasePart") then
			local packId = ped:GetAttribute("PackId")
			local pack = packId and PackRoller.getPack(packId)
			if pack then
				pedestalByPack[packId] = ped
				ped.Size = Vector3.new(7, 1, 7)
				local zoneColor = ZONE_COLORS[pack.zone] or Color3.fromRGB(255, 200, 80)
				-- Greybox pack box standing on the pedestal (plain text only)
				local visual = Instance.new("Part")
				visual.Name = "PackVisual"
				visual.Anchored = true
				visual.CanCollide = false
				visual.Size = Vector3.new(3.4, 4, 0.9)
				-- Sunk into the plinth top: 1.5 of the pack height (4) is below the floor line = 37.5%.
				visual.CFrame = CFrame.new(ped.Position + Vector3.new(0, 1.0, 0))
				visual.Color = Color3.fromRGB(215, 215, 222)
				visual.Material = Enum.Material.SmoothPlastic
				visual.Parent = ped
				-- QC Pack V81 stage 3: the pack name and card count moved from the 3.4-stud box face
				-- to the read-able overhead PackSign billboard built below the prompt (same words).
				buildPackDecor(ped, pack)
				-- QC Pack V81 stage 3: readable pack sign (same words: pack name, card count, Take Pack).
				-- Size 11.0 x 4.6 studs at 5.2 studs above the pedestal; phone model rows P*.T / P*.C / P*.A.
				local sign = Instance.new("BillboardGui")
				sign.Name = "PackSign"
				sign.Size = UDim2.fromScale(11.0, 4.6)
				sign.StudsOffsetWorldSpace = Vector3.new(0, 5.2, 0)
				sign.MaxDistance = 60
				sign.LightInfluence = 0
				sign.Adornee = ped
				sign.Parent = ped
				local plate = Instance.new("Frame")
				plate.Name = "Plate"
				plate.Size = UDim2.fromScale(1, 1)
				plate.BackgroundColor3 = Color3.fromRGB(10, 25, 50)
				plate.BackgroundTransparency = 0.08
				plate.BorderSizePixel = 0
				plate.Parent = sign
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 18)
				corner.Parent = plate
				local edge = Instance.new("UIStroke")
				edge.Color = zoneColor
				edge.Thickness = 3
				edge.Parent = plate
				local function signText(name, text, yScale, yPos, color)
					local lbl = Instance.new("TextLabel")
					lbl.Name = name
					lbl.BackgroundTransparency = 1
					lbl.AnchorPoint = Vector2.new(0.5, 0)
					lbl.Position = UDim2.fromScale(0.5, yPos)
					lbl.Size = UDim2.fromScale(0.927, yScale)
					lbl.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
					lbl.TextColor3 = color
					lbl.Text = text
					lbl.TextScaled = true
					lbl.TextWrapped = true
					lbl.Parent = plate
					return lbl
				end
				signText("Title", string.upper(pack.name), 0.435, 0.04, Color3.fromRGB(242, 248, 255))
				signText("Cards", pack.cardCount .. " CARDS", 0.163, 0.50, zoneColor)
				signText("Action", "Take Pack", 0.217, 0.70, Color3.fromRGB(0, 212, 255))
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = "Take Pack"
				prompt.ObjectText = pack.name
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 12
				prompt.RequiresLineOfSight = false
				prompt.Parent = ped
				prompt.Triggered:Connect(function(player)
					-- 0.68.0 fair play: the prompt path uses the same NetGuard bucket as the remote.
					if not NetGuard.check(player, "TakePack", packId) then
						return
					end
					local ok, msg = takePack(player, packId)
					if not ok then
						notify(player, msg)
					end
				end)
				setPedestalTaken(ped, false)
			end
		end
	end
end

-- ===== Carrying and opening =====
function releaseCarriedPack(player)
	local packId = PackCarry.getCarriedPack(player)
	if not packId then
		return
	end
	PackCarry.setCarriedPack(player, nil)
	restockPedestal(packId)
	guardianReleaseFor(player, packId)
	pushState(player)
end

function takePack(player, packId)
	local ped = pedestalByPack[packId]
	if not ped then
		return false, "Unknown pack."
	end
	if not ped:GetAttribute("Available") then
		return false, "This stand is empty. Wait for a restock."
	end
	if PackCarry.getCarriedPack(player) then
		return false, "You already carry a pack."
	end
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - ped.Position).Magnitude > REACH_DISTANCE then
		return false, "Walk to the pack stand first."
	end
	local pack = PackRoller.getPack(packId)
	ped:SetAttribute("TakenBy", player.UserId)
	setPedestalTaken(ped, true)
	-- QC Pickup V81 stage 2: grab feedback. Reuses the whoosh sound cue and the hatch_land_ring_v81
	-- effect (1 host part, 0 particles) from PackCarryV81.Pickup; no new asset id.
	audioCue(player, PackCarry.Pickup.soundCue, ped.Position)
	pcall(function()
		AudioCue:FireClient(player, "vfx81", {
			effect = PackCarry.Pickup.effect,
			position = ped.Position
				+ Vector3.new(PackCarry.Pickup.offset[1], PackCarry.Pickup.offset[2], PackCarry.Pickup.offset[3]),
		})
	end)
	local freeFirstPack = GameLogic.isFreeFirstPack(data)
	PackCarry.setCarriedPack(player, packId)
	DailyLogic.recordEvent(data.daily, os.time(), "steal", packId)
	pushState(player)
	notify(player, "You took the " .. pack.name .. ". Take it to your plot pad!")
	-- 0.115.0 First 30 seconds stage 1: the free first stand pack is calm: no guardian wake,
	-- no alarm and no red banner. Later stand packs still wake the guardian.
	if not freeFirstPack then
		guardianOnTake(pack.zone, player, packId)
	end
	advanceGuide(player, "take")
	return true, pack.name
end

-- ===== Opening packs =====
local function grantPack(player, data, packId)
	local rolled, pack = PackRoller.roll(packId, GameLogic.luckChance(data))
	if not rolled or not pack then
		return nil
	end
	local results = {}
	for _, card in ipairs(rolled) do
		local copies = (data.cards[card.id] or 0) + 1
		data.cards[card.id] = copies
		table.insert(results, {
			id = card.id,
			name = card.name,
			rarity = card.rarity,
			genre = card.genre,
			income = card.income,
			rank = cardRank(copies),
			isNew = (copies == 1),
		})
	end
	-- 0.117.0 First 30 seconds stage 4: mark the first free pack so the result panel can show the
	-- HATCH UNIT button. Display flag only; drop rates and rewards stay the same.
	local isFirstPack = (data.packsOpened or 0) == 0
	data.packsOpened = (data.packsOpened or 0) + 1
	updateStats(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "pack_open" })
	end)
	return { packId = packId, packName = pack.name, cards = results, isFirstPack = isFirstPack }
end

-- Pack opening at the player's own plot (Part B). Implemented in the plot section below.
local openPackAtPlot
-- Helper robot refresh (M10). Implemented after the plot section below.
local refreshHelper

-- ===== Upgrades (M4) =====
local function buyUpgrade(player, name)
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	local def = GameConfig.Upgrades[name]
	if not def then
		return false, "Unknown upgrade."
	end
	local level = GameLogic.upgradeLevel(data, name)
	if level >= GameLogic.upgradeMaxLevel(name) then
		return false, def.Name .. " is at max level."
	end
	local cost = GameLogic.upgradeCost(name, level)
	if data.coins < cost then
		return false, "Needs $" .. commaNumber(cost) .. " coins."
	end
	data.coins = data.coins - cost
	data.upgrades[name] = level + 1
	updateStats(player)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "upgrade" })
	end)
	audioCue(player, "level_up")
	return true, def.Name .. " upgraded to level " .. (level + 1)
end

-- ===== Remotes =====
-- Every client-callable remote goes through NetGuard first (shared validation + rate limit).
GetState.OnServerInvoke = function(player)
	if not NetGuard.check(player, "GetState") then
		return false, "Request rejected."
	end
	return buildState(player)
end

-- Daily goal claim. The client sends only the goal slot; progress and payout are server state.
ClaimDaily.OnServerInvoke = function(player, goalIndex)
	if not NetGuard.check(player, "ClaimDaily", goalIndex) then
		return false, "Request rejected."
	end
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	if not data.daily then
		data.daily = DailyLogic.defaultState(0)
	end
	local result = DailyLogic.claimGoal(data.daily, os.time(), goalIndex)
	if not result.ok then
		return false, result.reason
	end
	data.coins = GameLogic.addCoins(data.coins, result.payout)
	updateStats(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "daily_claim" })
	end)
	return true,
		{
			goalIndex = result.goalIndex,
			label = result.label,
			reward = result.reward,
			bonus = result.bonus,
			payout = result.payout,
			streak = result.streak,
			allDone = result.allDone,
		}
end

TakePack.OnServerInvoke = function(player, packId)
	if not NetGuard.check(player, "TakePack", packId) then
		return false, "Request rejected."
	end
	return takePack(player, packId)
end

OpenPack.OnServerInvoke = function(player)
	if not NetGuard.check(player, "OpenPack") then
		return false, "Request rejected."
	end
	local data = playerData[player]
	if not data then
		return nil, "Your data is still loading."
	end
	return openPackAtPlot(player, data.plot or 0)
end

BuyUpgrade.OnServerInvoke = function(player, name)
	if not NetGuard.check(player, "BuyUpgrade", name) then
		return false, "Request rejected."
	end
	return buyUpgrade(player, name)
end

-- Rebirth and helper handlers are assigned after their functions are defined (see below).
local rebirthHandler
local buyHelperHandler
Rebirth.OnServerInvoke = function(player)
	if not NetGuard.check(player, "Rebirth") then
		return false, "Request rejected."
	end
	return rebirthHandler(player)
end
BuyHelper.OnServerInvoke = function(player, tier)
	if not NetGuard.check(player, "BuyHelper", tier) then
		return false, "Request rejected."
	end
	return buyHelperHandler(player, tier)
end

-- Movement trails (0.52.0): BUY unlocks with coins, EQUIP picks one owned trail or "none".
-- The handler runs without a yield, so a fast double tap sees the updated owner and balance.
TrailAction.OnServerInvoke = function(player, action, trailId)
	if not NetGuard.check(player, "TrailAction", action, trailId) then
		return false, "Request rejected."
	end
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	local current = TrailsLogic.sanitizeState(data.trails)
	if action == "buy" then
		local result = TrailsLogic.buy(current, trailId, data.coins)
		if not result.ok then
			return false, result.reason or "Cannot buy trail."
		end
		data.trails = result.trails
		data.coins = result.balance or data.coins
		updateStats(player)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = true, reason = "trail_buy" })
		end)
		local def = TrailsLogic.getTrail(trailId)
		local text = "Trail unlocked: " .. (if def then def.name else tostring(trailId))
		notify(player, text)
		return true, { trails = data.trails, cost = result.cost or 0 }
	elseif action == "equip" then
		local result = TrailsLogic.equip(current, trailId)
		if not result.ok then
			return false, result.reason or "Cannot equip trail."
		end
		data.trails = result.trails
		updateStats(player)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = false, reason = "trail_equip" })
		end)
		local def = TrailsLogic.getTrail(trailId)
		local text = if def then ("Trail equipped: " .. def.name) else "Trail unequipped."
		notify(player, text)
		return true, { trails = data.trails }
	end
	return false, "Unknown trail action."
end

-- Sound settings: mute toggle, master volume and the three balance sliders (0..1), saved per player.
-- This only writes audio fields; it never touches speed, coins or income.
SetAudioSettings.OnServerInvoke = function(player, muted, volume, musicBalance, effectsBalance, ambienceBalance)
	if not NetGuard.check(player, "SetAudioSettings", muted, volume, musicBalance, effectsBalance, ambienceBalance) then
		return false, "Request rejected."
	end
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	local clean = AudioLogic.sanitizeSettings({
		audioMuted = muted == true,
		audioVolume = volume,
		audioMusicVolume = musicBalance,
		audioEffectsVolume = effectsBalance,
		audioAmbienceVolume = ambienceBalance,
	})
	data.audioMuted = clean.audioMuted
	data.audioVolume = clean.audioVolume
	data.audioMusicVolume = clean.audioMusicVolume
	data.audioEffectsVolume = clean.audioEffectsVolume
	data.audioAmbienceVolume = clean.audioAmbienceVolume
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = false, reason = "audio" })
	end)
	return true, clean
end

-- SLOW MODE graphics toggle: saved per player with the other settings, restored on rejoin.
SetSlowMode.OnServerInvoke = function(player, enabled)
	if not NetGuard.check(player, "SetSlowMode", enabled) then
		return false, "Request rejected."
	end
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	data.slowMode = enabled == true
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = false, reason = "slowmode" })
	end)
	return true, data.slowMode
end

-- First-run guide: skip ends it, show replays it from step 1 (Guided stays true).
GuideAction.OnServerEvent:Connect(function(player, action)
	if not NetGuard.check(player, "GuideAction", action) then
		return
	end
	local data = playerData[player]
	if not data then
		return
	end
	if action == "skip" then
		advanceGuide(player, "skip")
	elseif action == "show" then
		startGuide(player, true)
	end
end)

-- 0.116.0 First 30 seconds stage 3: Go starts the nearest buried-card hunt (arrow, marker and
-- focused ring); Later dismisses the offer for this session only.
StealOfferAction.OnServerEvent:Connect(function(player, action)
	if not NetGuard.check(player, "StealOfferAction", action) then
		return
	end
	local data = playerData[player]
	local st = stealOfferSessions[player]
	if not data or not st then
		return
	end
	if action == "later" then
		if player:GetAttribute("StealOffer") == true and st.shown and not st.dismissed then
			st.dismissed = true
			player:SetAttribute("StealOffer", nil)
		end
	elseif action == "accept" then
		if
			player:GetAttribute("StealOffer") == true
			and st.shown
			and not st.dismissed
			and not st.active
			and not data.hasStolen
		then
			st.active = true
			player:SetAttribute("StealOffer", nil)
			player:SetAttribute("StealHuntActive", true)
		end
	end
end)

-- ===== Zone gates (M4) =====
-- Speed is trained on each player's own plot treadmill (TreadmillServer).
-- Zone gates block the player while Speed is below the zone requirement.
local lastGateNotice = {}
local lastGatePassed = {} -- [player] = highest zone gate passed (zone_gate_open cue once per gate)
-- Guardian Chase 0.110.0: session-only state, never saved. guardianEscaped marks a real chase that
-- ended without a catch, paid once when the player crosses Z 380.
local guardianEscaped = {}
task.spawn(function()
	while true do
		task.wait(0.1)
		for player, data in pairs(playerData) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				local pos = hrp.Position
				-- 0.111.0 Retention stage 1: zones use max(current Speed, saved bestSpeed).
				local zone = GameLogic.blockedGate(pos.Z, GameLogic.zoneSpeed(data))
				if not zone then
					local passed = 0
					for z = 1, #GameConfig.GateZ do
						if pos.Z <= GameConfig.GateZ[z] - 1.0 then
							passed = z
						end
					end
					if passed > (lastGatePassed[player] or 0) then
						lastGatePassed[player] = passed
						audioCue(player, "zone_gate_open", Vector3.new(pos.X, pos.Y, GameConfig.GateZ[passed]))
					end
				end
				if zone then
					local backZ = GameConfig.GateZ[zone] + 2.5
					hrp.CFrame = hrp.CFrame + Vector3.new(0, 0, backZ - pos.Z)
					-- Server-authorized gate pushback: re-seed the anti-teleport track at the new spot.
					teleportTracks[player] = nil
					pcall(function()
						hrp.AssemblyLinearVelocity = Vector3.zero
					end)
					local now = os.clock()
					if (lastGateNotice[player] or 0) < now - 2 then
						lastGateNotice[player] = now
						-- 0.118.0 stage 1: the gate toast names the next gate (owner copy).
						notify(player, FirstHelpLogic.gateGoalTitle(zone))
						audioCue(player, "gate_locked", Vector3.new(pos.X, pos.Y, GameConfig.GateZ[zone]))
					end
				end
			end
		end
	end
end)

-- ===== Guardians (Part A) =====
local guardianFolder = mapAdditions:FindFirstChild("Guardians")
if not guardianFolder then
	guardianFolder = Instance.new("Folder")
	guardianFolder.Name = "Guardians"
	guardianFolder.Parent = mapAdditions
end

local function makeGuardianModel(zone, color)
	local model = Instance.new("Model")
	model.Name = "Guardian_z" .. zone
	local function gpart(name, size, offset, col, mat)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.Size = size
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Color = col or Color3.new(1, 1, 1)
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = CFrame.new(offset)
		p.Parent = model
		return p
	end
	local dark = Color3.fromRGB(42, 34, 60)
	gpart("Body", Vector3.new(5.6, 6, 4), Vector3.new(0, 4.2, 0), dark)
	gpart("Belly", Vector3.new(4.2, 2.2, 0.4), Vector3.new(0, 3.4, -2.05), color)
	gpart("Head", Vector3.new(3.8, 3.2, 3.6), Vector3.new(0, 9.0, 0), dark)
	for _, sx in ipairs({ -1, 1 }) do
		gpart(
			"Eye",
			Vector3.new(0.9, 0.7, 0.35),
			Vector3.new(sx * 1.0, 9.2, -1.85),
			Color3.fromRGB(255, 245, 120),
			Enum.Material.Neon
		)
		gpart("Horn", Vector3.new(0.7, 1.8, 0.7), Vector3.new(sx * 1.3, 11.0, 0), color)
		gpart("Arm", Vector3.new(1.5, 4.2, 1.5), Vector3.new(sx * 3.55, 4.6, 0), dark)
	end
	model.PrimaryPart = model:FindFirstChild("Body")
	return model
end

local function playGuardianSound(kind, position)
	local id = GameConfig.GuardianSounds and GameConfig.GuardianSounds[kind]
	if type(id) ~= "string" or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "Guardian" .. kind
	sound.SoundId = id
	sound.Volume = 1
	sound.Parent = workspace
	pcall(function()
		sound:Play()
	end)
	task.delay(5, function()
		sound:Destroy()
	end)
end

local function setGuardianCFrame(g, pos, lookAtPos)
	local dir = g.facing
	if lookAtPos then
		dir = Vector3.new(lookAtPos.X - pos.X, 0, lookAtPos.Z - pos.Z)
	end
	if dir.Magnitude < 0.01 then
		dir = g.facing
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	g.facing = dir
	local bob = 0
	-- The part-built stand-in floats and bobs; the R15 and custom-rig guardians have walk/run clips for that.
	if g.kind == "fallback" and (g.state == "chasing" or g.state == "overdrive" or g.state == "returning") then
		bob = math.abs(math.sin(os.clock() * 9)) * 0.35
	end
	g.pos = pos
	local base = pos + Vector3.new(0, bob, 0)
	-- pivotLift = rig pivot (HumanoidRootPart centre) height above the feet, 0 for the stand-in.
	local lift = g.pivotLift or 0
	local pivotPos = base + Vector3.new(0, lift, 0)
	g.model:PivotTo(CFrame.lookAt(pivotPos, pivotPos + dir))
end

-- ===== Real guardian models: lazy cached module load, clip switching, part-built fallback =====
local guardianManifest = nil
local guardianManifestTried = false
local guardianModules = {} -- [zone] = module table, or false when missing/failed (do not retry)

local function getGuardianManifest()
	if guardianManifestTried then
		return guardianManifest
	end
	guardianManifestTried = true
	local ok, manifest = pcall(function()
		return require(ServerStorage:WaitForChild("GuardianManifest", 5))
	end)
	if ok and type(manifest) == "table" then
		guardianManifest = manifest
	else
		warn(
			"[GameServer] ServerStorage.GuardianManifest failed to load: "
				.. tostring(manifest)
				.. " - guardians use the part-built stand-in."
		)
	end
	return guardianManifest
end

local function getGuardianModule(zone)
	local cached = guardianModules[zone]
	if cached ~= nil then
		if cached == false then
			return nil
		end
		return cached
	end
	if not GuardianCatalog then
		guardianModules[zone] = false
		return nil
	end
	local mod, err = GuardianCatalog.loadGuardianModule(getGuardianManifest(), zone, function(moduleName)
		return require(ServerStorage[moduleName])
	end)
	if not mod then
		guardianModules[zone] = false
		warn(
			"[GameServer] "
				.. tostring(err)
				.. ". Using the part-built stand-in guardian for zone "
				.. tostring(zone)
				.. "."
		)
		return nil
	end
	guardianModules[zone] = mod
	return mod
end

-- Old R15 guardian module (guardian.legacy in GuardianManifest), used when the new R15 model fails.
local function getLegacyGuardianModule(zone)
	if not GuardianCatalog then
		return nil
	end
	local mod, err = GuardianCatalog.loadLegacyGuardianModule(getGuardianManifest(), zone, function(moduleName)
		return require(ServerStorage[moduleName])
	end)
	if not mod then
		warn("[GameServer] " .. tostring(err) .. ".")
		return nil
	end
	return mod
end

-- Legacy custom-rig guardian module (guardian.fallback in GuardianManifest), used when both R15 models fail.
local function getFallbackGuardianModule(zone)
	if not GuardianCatalog then
		return nil
	end
	local mod, err = GuardianCatalog.loadFallbackGuardianModule(getGuardianManifest(), zone, function(moduleName)
		return require(ServerStorage[moduleName])
	end)
	if not mod then
		warn("[GameServer] " .. tostring(err) .. ".")
		return nil
	end
	return mod
end

local function prepareGuardianRig(rig, humanoid, root)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	pcall(function()
		humanoid.BreakJointsOnDeath = false
		humanoid.EvaluateStateMachine = false
	end)
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = (d == root)
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
end

-- R15 and custom-rig guardians play clips through their module; the part-built stand-in has none.
local function guardianHasClips(g)
	return (g.kind == "r15" or g.kind == "guardian_r15_legacy" or g.kind == "guardianpipe")
		and g.clips ~= nil
		and g.modulePlay ~= nil
end

-- Playback speed scale for R15 guardians: run chasing/overdrive, walk returning home, 1 for idle.
local function guardianClipSpeed(g, clipName, speed)
	if R15Catalog and (g.kind == "r15" or g.kind == "guardian_r15_legacy") then
		return R15Catalog.animationSpeed(clipName, speed or 0, g.scale or 1)
	end
	return nil
end

local function playGuardianClip(g, clipName, speed)
	if not guardianHasClips(g) then
		return
	end
	local speedScale = guardianClipSpeed(g, clipName, speed)
	if g.currentClip == clipName then
		if speedScale and g.currentSpeedScale ~= speedScale then
			-- Same clip, new ground speed (chasing -> overdrive): retune the playing clip in place.
			local track = g.clips[clipName]
			if track then
				pcall(function()
					track:AdjustSpeed(speedScale)
				end)
			end
			g.currentSpeedScale = speedScale
		end
		return
	end
	g.currentClip = clipName
	g.currentSpeedScale = speedScale
	local ok, err = pcall(g.modulePlay, g.clips, clipName, speedScale)
	if not ok then
		warn(
			"[GameServer] Guardian.play('"
				.. tostring(clipName)
				.. "') failed for zone "
				.. tostring(g.zone)
				.. ": "
				.. tostring(err)
		)
	end
end

-- Per-guardian animation choice (0.41.0): GuardianManifest guardian.roar / .chase / .carry pick the clip and
-- the speed multiplier. Returns clip, true, speedBonus, or nil to use AnimCatalog.guardianClipFor.
local function guardianStateAnim(g, state)
	if state == "waking" and g.roarClip then
		return g.roarClip, true, g.roarSpeed
	elseif (state == "chasing" or state == "overdrive") and g.chaseClip then
		return g.chaseClip, true, g.chaseSpeed
	elseif state == "returning" and (g.cardCarried == true or g.cardCarriedOnReturn == true) and g.carryClip then
		return g.carryClip, true, g.carrySpeed
	end
	return nil
end

-- ANIM_V81 stage 3: guardian wake chain (guardian_wake_v81 -> guardian_roar_v81). The chain advances when
-- the playing track fires Completed; a timeout finishes it if the event is missed.
local function clearGuardianWake(g)
	g.wakingChain = false
	g.wakeChainState = nil
	g.wakeRecords = nil
	g.wakeChainUntil = 0
end

local function finishGuardianWake(g)
	clearGuardianWake(g)
end

local function startGuardianWakeChain(g)
	if not AnimationPlayer or not AnimV81Clips or not g.customClips then
		return false
	end
	local records = g.customClips
	local wakeRecord = records.guardian_wake_v81
	local roarRecord = records.guardian_roar_v81
	if not wakeRecord or not wakeRecord.track or not roarRecord or not roarRecord.track then
		return false
	end
	local guardianId = "g" .. tostring(g.zone)
	local chainState = AnimationPlayer:startChain(records, "GuardianWakeChain", nil, guardianId)
	if not chainState then
		return false
	end
	clearGuardianWake(g)
	g.wakingChain = true
	g.wakeChainState = chainState
	g.wakeRecords = records
	g.wakeChainUntil = os.clock() + AnimationPlayer:chainFrames("GuardianWakeChain") / AnimV81Clips.Fps + 0.5
	g.currentClip = "guardian_wake_v81"
	g.currentSpeedScale = 1
	local function onCompleted(name)
		if not g.wakingChain or g.currentClip ~= name then
			return
		end
		local advanced = AnimationPlayer:advanceChain(records, g.wakeChainState)
		if advanced then
			g.currentClip = advanced
			g.currentSpeedScale = 1
		else
			finishGuardianWake(g)
			g.currentClip = nil
		end
	end
	wakeRecord.track.Completed:Connect(function()
		onCompleted("guardian_wake_v81")
	end)
	roarRecord.track.Completed:Connect(function()
		onCompleted("guardian_roar_v81")
	end)
	return true
end

-- Play the clip for a guardian state. R15 guardians first try the custom clip from AnimCatalog
-- (guardian_roar on wake, run_fast for the chase, guardian_carry when returning with a card) and keep the
-- stock R15 clip (idle / run / walk) as the fallback. 0.41.0: the manifest picks per guardian which of the
-- two guardian clips / run_fast fits its roar and chase and the playback speed multiplier.
-- 0.114.0 Steal stage 4: chase speed is per source type. Buried-card guardians chase at 19.5;
-- stand-pack guardians stay at 12; overdrive applies its bonus to whichever base is active.
local function guardianChaseSpeed(g)
	if g and g.cardCarried == true then
		return tonumber(GameConfig.GuardianCardSpeed) or GameConfig.GuardianSpeed
	end
	return GameConfig.GuardianSpeed
end

local function playGuardianStateClip(g, state)
	if not guardianHasClips(g) then
		return
	end
	local speed = nil
	if state == "chasing" or state == "overdrive" then
		speed = guardianChaseSpeed(g) * ((state == "overdrive") and (1 + GameConfig.OverdriveSpeedBonus) or 1)
	elseif state == "returning" then
		speed = GameConfig.GuardianSpeed
	end
	local custom = g.customClips
	if AnimCatalog and R15AnimClips and custom then
		if state == "waking" and startGuardianWakeChain(g) then
			return
		end
		local name, isCustom
		local speedBonus = nil
		if
			(state == "chasing" or state == "overdrive")
			and custom.guardian_chase_v81
			and AnimationPlayer
			and AnimV81Clips
		then
			clearGuardianWake(g)
			name, isCustom = "guardian_chase_v81", true
		elseif state == "catch" and custom.guardian_catch_v81 and AnimationPlayer and AnimV81Clips then
			clearGuardianWake(g)
			name, isCustom = "guardian_catch_v81", true
		else
			local chosen, chosenCustom, chosenSpeed = guardianStateAnim(g, state)
			if chosen then
				name, isCustom, speedBonus = chosen, chosenCustom, chosenSpeed
			else
				name, isCustom =
					AnimCatalog.guardianClipFor(state, g.cardCarried == true or g.cardCarriedOnReturn == true)
			end
		end
		if isCustom and name and custom[name] then
			local speedScale
			if name == "guardian_chase_v81" and AnimationPlayer then
				local plan = AnimationPlayer:guardianPlayback(name, "g" .. tostring(g.zone), speed or 0, g.scale or 1)
				speedScale = if plan
					then plan.speedScale
					else AnimCatalog.animationSpeed(name, speed or 0, g.scale or 1)
			else
				speedScale = AnimCatalog.animationSpeed(name, speed or 0, g.scale or 1)
			end
			if speedBonus then
				speedScale = (if speedScale then speedScale else 1) * speedBonus
			end
			if g.currentClip == name then
				if speedScale and g.currentSpeedScale ~= speedScale then
					local track = custom[name]
					if track then
						pcall(function()
							track:AdjustSpeed(speedScale)
						end)
					end
					g.currentSpeedScale = speedScale
				end
				return
			end
			g.currentClip = name
			g.currentSpeedScale = speedScale
			local fade = if AnimCatalog.isLoop(name) then AnimCatalog.FadeLoop else AnimCatalog.FadeAction
			local ok, err = pcall(R15AnimClips.play, custom, g.clips, name, speedScale, fade)
			if not ok then
				warn(
					"[GameServer] custom clip '"
						.. name
						.. "' failed for zone "
						.. tostring(g.zone)
						.. ": "
						.. tostring(err)
				)
			end
			return
		end
		-- Stock clip next: stop any custom clip that is still playing.
		R15AnimClips.stopAll(custom, nil)
	end
	local clipName = "idle"
	if GuardianCatalog then
		clipName = GuardianCatalog.clipForState(state)
	end
	playGuardianClip(g, clipName, speed)
end

-- Spawn a guardian rig from a loaded module. The root stays anchored and the server moves the rig by PivotTo
-- (setGuardianCFrame); clips play through the Animator. Returns the rig record or nil.
local function spawnGuardianFromModule(mod, kind, zone, home)
	local lift = GuardianCatalog.rootLift(mod)
	local startCF =
		CFrame.lookAt(home + Vector3.new(0, lift, 0), home + Vector3.new(0, lift, 0) + Vector3.new(-1, 0, 0))
	-- Built once per zone at server start (preloaded in parallel), then cloned from RigCache.
	local ok, rig, hum, tracks = pcall(function()
		local cacheKey
		if kind == "r15" then
			cacheKey = AssetCache.guardianKey(zone, false)
		elseif kind == "guardian_r15_legacy" then
			cacheKey = AssetCache.guardianLegacyR15Key(zone)
		else
			cacheKey = AssetCache.guardianKey(zone, true)
		end
		return RigCache.spawn(cacheKey, function(folder, buildCF)
			return mod.spawn(folder, buildCF)
		end, guardianFolder, startCF)
	end)
	if ok and rig and hum then
		local rootPart = rig.PrimaryPart or rig:FindFirstChild("HumanoidRootPart")
		local okPrep = rootPart ~= nil
		if okPrep then
			okPrep = pcall(prepareGuardianRig, rig, hum, rootPart)
		end
		if okPrep then
			-- Custom clips: one track per clip, loaded once on this spawned rig; the stock tracks stay as fallback.
			local customClips = nil
			if AnimCatalog and R15AnimClips then
				local okCustom, loadedCustom = pcall(R15AnimClips.load, hum, AnimCatalog.GuardianClips)
				if okCustom then
					customClips = loadedCustom
				end
			end
			return {
				model = rig,
				humanoid = hum,
				root = rootPart,
				clips = tracks,
				custom = customClips,
				modulePlay = mod.play,
				kind = kind,
				pivotLift = lift,
				scale = tonumber(mod.scale) or 1,
			}
		end
		pcall(function()
			rig:Destroy()
		end)
		warn(
			"[GameServer] Guardian rig for zone "
				.. tostring(zone)
				.. " failed to prepare. Using the part-built stand-in guardian."
		)
	elseif ok and typeof(rig) == "Instance" then
		pcall(function()
			rig:Destroy()
		end)
		warn(
			"[GameServer] Guardian model for zone "
				.. tostring(zone)
				.. " returned no Humanoid. Using the part-built stand-in guardian."
		)
	else
		warn(
			"[GameServer] Guardian model for zone "
				.. tostring(zone)
				.. " failed to spawn: "
				.. tostring(rig)
				.. ". Using the part-built stand-in guardian."
		)
	end
	return nil
end

-- Spawn one guardian rig: new R15 model -> legacy R15 model -> old custom-rig fallback -> part-built stand-in.
local function spawnGuardian(zone, color, home)
	local mod = getGuardianModule(zone)
	if mod then
		local kind = if mod.rigType == "R15" then "r15" else "guardianpipe"
		local spawned = spawnGuardianFromModule(mod, kind, zone, home)
		if spawned then
			return spawned
		end
	end
	local legacyMod = getLegacyGuardianModule(zone)
	if legacyMod then
		local spawned = spawnGuardianFromModule(legacyMod, "guardian_r15_legacy", zone, home)
		if spawned then
			return spawned
		end
	end
	local fbMod = getFallbackGuardianModule(zone)
	if fbMod then
		local spawned = spawnGuardianFromModule(fbMod, "guardianpipe", zone, home)
		if spawned then
			return spawned
		end
	end
	local fallback = makeGuardianModel(zone, color)
	fallback:PivotTo(CFrame.new(0, -500, 0))
	fallback.Parent = guardianFolder
	return {
		model = fallback,
		humanoid = nil,
		root = nil,
		clips = nil,
		custom = nil,
		modulePlay = nil,
		kind = "fallback",
		pivotLift = 0,
		scale = 1,
	}
end

local function guardianSleep(g)
	clearGuardianWake(g)
	g.state = "sleeping"
	g.player = nil
	g.packIdCarried = nil
	g.cardCarried = false
	g.cardCarriedOnReturn = false
	g.overdrive = false
	g.nearCatchSent = false
	g.nextRingAt = 0
	g.nextStompAt = 0
	g.wakeFromCard = false
	g.distractedBy = nil
	g.priorState = nil
	setGuardianCFrame(g, g.home, g.home + Vector3.new(-1, 0, 0))
	playGuardianStateClip(g, "sleeping")
end

local guardianReturn
function guardianReturn(g)
	if not g or g.state == "sleeping" then
		return
	end
	local p = g.player
	local wasRealChase = g.state == "chasing" or g.state == "overdrive"
	-- 0.110.0 stage 4: a real chase that ends without a catch while the player still carries the
	-- pack or card is a real escape. Caught (state catching), released or secured items do not set it.
	if wasRealChase and p then
		local carrying = false
		if g.cardCarried then
			carrying = p:GetAttribute("CarryingCardId") ~= nil
		elseif g.packIdCarried ~= nil then
			carrying = PackCarry.getCarriedPack(p) == g.packIdCarried
		end
		if carrying then
			guardianEscaped[p] = true
		end
		p:SetAttribute("ChaseBanner", nil)
		audioCue(p, "chase_end")
	end
	clearGuardianWake(g)
	g.player = nil
	g.packIdCarried = nil
	g.distractedBy = nil
	g.priorState = nil
	-- Remember a card the guardian is bringing home: the walk back plays guardian_carry.
	g.cardCarriedOnReturn = g.cardCarried == true
	g.cardCarried = false
	g.overdrive = false
	g.nearCatchSent = false
	g.nextRingAt = 0
	g.nextStompAt = 0
	g.wakeFromCard = false
	g.state = "returning"
	playGuardianStateClip(g, "returning")
end

function guardianOnTake(zone, player, packId)
	local g = guardians[zone]
	if not g then
		return
	end
	g.player = player
	g.packIdCarried = packId
	-- 0.110.0 stage 2: a stand pack wakes in a real 1.5 s (chase starts even while the wake clip finishes).
	g.wakeAt = os.clock() + GameConfig.GuardianWakeSeconds
	g.wakeFromCard = false
	g.overdrive = false
	-- A live summon keeps the guardian's attention; the new target is chased when the summon ends.
	if g.distractedBy then
		g.cardCarried = false
	else
		g.state = "waking"
		playGuardianStateClip(g, "waking")
	end
	playGuardianSound("Wake", g.pos)
	-- 0.110.0 stage 2: alarm plays on wake; the growl is held for chase start.
	audioCueAll("guardian_alarm", g.pos)
	feelCue(player, "guardian_spots", { position = g.pos })
end

function guardianOnCardTake(zone, player)
	local g = guardians[zone]
	if not g then
		return
	end
	g.player = player
	g.packIdCarried = nil
	g.cardCarried = true
	-- 0.114.0 Steal stage 4: a buried card wakes in 0.5 s and chases at 19.5 (stand packs stay 1.5 s / 12).
	g.wakeAt = os.clock() + (GameConfig.GuardianCardWakeSeconds or 0.5)
	g.wakeFromCard = true
	g.overdrive = false
	-- A live summon keeps the guardian's attention; the new target is chased when the summon ends.
	if g.distractedBy then
		g.packIdCarried = nil
	else
		g.state = "waking"
		playGuardianStateClip(g, "waking")
	end
	playGuardianSound("Wake", g.pos)
	-- 0.110.0 stage 2: alarm plays on wake; the growl is held for chase start.
	audioCueAll("guardian_alarm", g.pos)
	feelCue(player, "guardian_spots", { position = g.pos })
end

function guardianReleaseFor(player, packId)
	for _, g in pairs(guardians) do
		if g.player == player and not g.cardCarried and (g.packIdCarried == packId or g.packIdCarried == nil) then
			if g.distractedBy then
				-- The summon still holds the guardian until its timer ends; then it returns home.
				g.player = nil
				g.packIdCarried = nil
				g.wakeAt = 0
			else
				guardianReturn(g)
			end
		end
	end
end

function guardianReleaseCardFor(player)
	for _, g in pairs(guardians) do
		if g.player == player and g.cardCarried then
			if g.distractedBy then
				g.player = nil
				g.cardCarried = false
				g.wakeAt = 0
			else
				guardianReturn(g)
			end
		end
	end
end

local function setupGuardians()
	for _, c in ipairs(guardianFolder:GetChildren()) do
		c:Destroy()
	end
	guardians = {}
	-- Preload every guardian rig in parallel first; each zone builds once and clones from its template.
	for _, ped in ipairs(mapAdditions.PackPedestals:GetChildren()) do
		local packId = ped:GetAttribute("PackId")
		local pack = packId and PackRoller.getPack(packId)
		if pack then
			local zone = pack.zone
			local mod = getGuardianModule(zone)
			if mod then
				local zoneId = zone
				local legacy = mod.rigType ~= "R15"
				RigCache.preload(AssetCache.guardianKey(zoneId, legacy), function(folder, buildCF)
					local loaded = getGuardianModule(zoneId)
					if not loaded then
						error("guardian module missing for zone " .. tostring(zoneId))
					end
					return loaded.spawn(folder, buildCF)
				end)
			end
		end
	end
	for _, ped in ipairs(mapAdditions.PackPedestals:GetChildren()) do
		local packId = ped:GetAttribute("PackId")
		local pack = packId and PackRoller.getPack(packId)
		if pack then
			local zone = pack.zone
			local color = ZONE_COLORS[zone] or Color3.fromRGB(255, 200, 80)
			local home = Vector3.new(
				ped.Position.X + GameConfig.GuardianNestSideOffset,
				GameConfig.CorridorY,
				ped.Position.Z + GameConfig.GuardianNestBackOffset
			)
			local rig = spawnGuardian(zone, color, home)
			local model = rig.model
			model.Name = "Guardian_z" .. tostring(zone)
			local animCfg = nil
			if GuardianCatalog and GuardianCatalog.guardianAnimFor then
				animCfg = GuardianCatalog.guardianAnimFor(getGuardianManifest(), zone)
			end
			local g = {
				zone = zone,
				ped = ped,
				packId = packId,
				model = model,
				humanoid = rig.humanoid,
				root = rig.root,
				clips = rig.clips,
				customClips = rig.custom,
				modulePlay = rig.modulePlay,
				kind = rig.kind,
				pivotLift = rig.pivotLift,
				scale = rig.scale or 1,
				roarClip = animCfg and animCfg.roar.clip or nil,
				roarSpeed = animCfg and animCfg.roar.speed or nil,
				chaseClip = animCfg and animCfg.chase.clip or nil,
				chaseSpeed = animCfg and animCfg.chase.speed or nil,
				carryClip = animCfg and animCfg.carry.clip or nil,
				carrySpeed = animCfg and animCfg.carry.speed or nil,
				currentClip = nil,
				currentSpeedScale = nil,
				cardCarriedOnReturn = false,
				home = home,
				pos = home,
				facing = Vector3.new(-1, 0, 0),
				state = "sleeping",
				player = nil,
				packIdCarried = nil,
				cardCarried = false,
				wakeAt = 0,
				wakeFromCard = false,
				buriedGrowlSent = false,
				wakingChain = false,
				wakeChainState = nil,
				wakeRecords = nil,
				wakeChainUntil = 0,
				catchUntil = 0,
				chaseStart = 0,
				nextRingAt = 0,
				nextStompAt = 0,
				overdrive = false,
			}
			guardians[zone] = g
			guardianSleep(g)
		end
	end
end

local function inZone(zone, pos)
	local zGate = GameConfig.GateZ[zone]
	local zMin = GameConfig.ZoneTopZ - zone * GameConfig.ZoneLengthZ
	return pos.Z <= zGate + 0.8
		and pos.Z >= zMin - 2
		and pos.X >= GameConfig.CorridorXMin - 2
		and pos.X <= GameConfig.CorridorXMax + 2
end

local function clampToZone(zone, pos)
	local zGate = GameConfig.GateZ[zone]
	local zMin = GameConfig.ZoneTopZ - zone * GameConfig.ZoneLengthZ
	return Vector3.new(
		math.clamp(pos.X, GameConfig.CorridorXMin + 2, GameConfig.CorridorXMax),
		GameConfig.CorridorY,
		math.clamp(pos.Z, zMin + 2, zGate + 2)
	)
end

-- 0.121.0 Deeper Chase: last-stretch growl line for a buried-card chase. Zone 1 uses Z 340;
-- deeper zones use the same 26 studs before their own gate.
local function buriedGrowlLineZ(zone)
	return GameConfig.GateZ[zone] - (GameConfig.GateZ[1] - GameConfig.BuriedGrowlZ)
end

local function stillCarrying(g, p)
	if g.cardCarried then
		return p:GetAttribute("CarryingCardId") ~= nil
	end
	return PackCarry.getCarriedPack(p) == g.packIdCarried
end

-- QC_GUARDIANS_V81 stage 1: safe spawn room. The guardian can never catch a player inside
-- GameConfig.GuardianSafeSpawnRoom studs of the map spawn (backstop for the safe yard).
local function guardianInSafeSpawnRoom(pos)
	local spawnPart = mapAdditions and mapAdditions:FindFirstChild("SpawnLocation")
	if not spawnPart or not spawnPart:IsA("BasePart") then
		return pos.Z >= GameConfig.SafeZoneZ
	end
	local sdx = pos.X - spawnPart.Position.X
	local sdz = pos.Z - spawnPart.Position.Z
	return (sdx * sdx + sdz * sdz) <= (GameConfig.GuardianSafeSpawnRoom * GameConfig.GuardianSafeSpawnRoom)
end

local function guardianCatch(g, player)
	guardianEscaped[player] = nil
	player:SetAttribute("ChaseBanner", nil)
	if g.cardCarried then
		player:SetAttribute("CarryingCardId", nil)
		player:SetAttribute("CarryingCardRarity", nil)
		-- A caught card is gone: clear the saved carriedCard too, so a rejoin cannot bring it back.
		local caughtData = playerData[player]
		if caughtData then
			caughtData.carriedCard = ""
			task.spawn(function()
				saveData(player, { critical = true, reason = "caught_card" })
			end)
		end
		notify(player, "Caught! Card lost.")
		audioCue(player, "chase_end")
		feelCue(player, "caught_card", { position = g.pos })
	else
		local packId = PackCarry.getCarriedPack(player)
		if packId == g.packIdCarried then
			PackCarry.setCarriedPack(player, nil)
		end
		local ped = g.ped
		ped:SetAttribute("TakenBy", nil)
		setPedestalTaken(ped, false)
		playGuardianSound("Caught", g.pos)
		-- 0.110.0 stage 1: honest copy. The pack goes back on its stand, not back to the player.
		notify(player, "Caught! Pack back on its stand.")
		audioCue(player, "chase_end")
		feelCue(player, "caught_pack", { position = g.pos })
	end
	updateWalkSpeed(player)
	g.state = "catching"
	-- 0.110.0 stage 5: hold 0.6 s before respawn so the player sees the catch; never shorter than the clip.
	local hold = GameConfig.GuardianCatchHoldSeconds or 0.6
	g.catchUntil = os.clock() + math.max(AnimCatalog and AnimCatalog.length("guardian_catch_v81") or 0.6, hold)
	playGuardianStateClip(g, "catch")
	pushState(player)
	task.spawn(function()
		task.wait(hold)
		pcall(function()
			player:LoadCharacter()
		end)
		task.wait(0.15)
		if player.Parent then
			audioCue(player, "card_lost")
		end
	end)
end

local stepSummons = nil
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	for zone, g in pairs(guardians) do
		if g.wakingChain and g.wakeChainUntil > 0 and now > g.wakeChainUntil then
			finishGuardianWake(g)
			g.currentClip = nil
		end
		if g.state == "waking" then
			-- 0.110.0 stage 2: stand packs start at 1.5 s even while the wake clip finishes.
			-- 0.114.0 Steal stage 4: buried cards start at 0.5 s too, while the alarm clip finishes.
			if now >= g.wakeAt then
				local p = g.player
				local hrp = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if hrp and stillCarrying(g, p) and inZone(zone, hrp.Position) then
					g.state = "chasing"
					g.chaseStart = now
					g.nearCatchSent = false
					g.buriedGrowlSent = false
					g.nextRingAt = now
					g.nextStompAt = now + FeelLogic.StompBaseSeconds
					playGuardianStateClip(g, "chasing")
					-- 0.122.0: the goal card yields to the sticky chase banner while this attribute is set.
					p:SetAttribute("ChaseBanner", true)
					feelCue(p, "chase_start", { position = g.pos })
					-- 0.110.0 stage 2: growl plays on chase start (alarm played on wake).
					audioCue(p, "guardian_growl", g.pos)
				else
					guardianReturn(g)
				end
			end
		elseif g.state == "catching" then
			if now >= (g.catchUntil or 0) then
				guardianReturn(g)
			end
		elseif g.state == "chasing" or g.state == "overdrive" then
			local p = g.player
			local hrp = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not hrp or not stillCarrying(g, p) then
				guardianReturn(g)
			else
				local targetPos = hrp.Position
				if not inZone(zone, targetPos) then
					guardianReturn(g)
				else
					-- 0.121.0 Deeper Chase: buried-card chase plays the existing growl again at the last stretch.
					if g.cardCarried == true and not g.buriedGrowlSent and targetPos.Z >= buriedGrowlLineZ(zone) then
						g.buriedGrowlSent = true
						audioCue(p, "guardian_growl", g.pos)
					end
					if g.state == "chasing" and (now - g.chaseStart) >= GameConfig.GetawaySeconds then
						g.state = "overdrive"
						playGuardianStateClip(g, "overdrive")
						notify(p, "Guardian Overdrive!")
						audioCue(p, "guardian_growl", g.pos)
					end
					-- 0.110.0 stage 3: red ring pulse on chase start and every 1.5 s.
					if now >= (g.nextRingAt or 0) then
						g.nextRingAt = now + GameConfig.GuardianChaseRingSeconds
						pcall(function()
							AudioCue:FireClient(p, "vfx81", {
								effect = "guardian_wake_ring_v81",
								position = g.pos + Vector3.new(0, 0.2, 0),
							})
						end)
					end
					local speed = guardianChaseSpeed(g)
						* ((g.state == "overdrive") and (1 + GameConfig.OverdriveSpeedBonus) or 1)
					local flat = Vector3.new(targetPos.X, GameConfig.CorridorY, targetPos.Z)
					local delta = flat - g.pos
					local dist = Vector3.new(delta.X, 0, delta.Z).Magnitude
					local step = speed * dt
					local newPos = g.pos
					if dist <= step then
						newPos = flat
					else
						newPos = g.pos + Vector3.new(delta.X, 0, delta.Z).Unit * step
					end
					newPos = clampToZone(zone, newPos)
					setGuardianCFrame(g, newPos, flat)
					local dx = targetPos.X - newPos.X
					local dz = targetPos.Z - newPos.Z
					local catchDistance = math.sqrt(dx * dx + dz * dz)
					-- 0.110.0 stage 3: stomp every 0.5 s far, faster as the guardian closes (0.25 s floor).
					if now >= (g.nextStompAt or 0) then
						g.nextStompAt = now + FeelLogic.stompInterval(catchDistance)
						audioCue(p, "land", g.pos)
					end
					if not g.nearCatchSent and catchDistance <= FeelLogic.NearCatchDistance then
						g.nearCatchSent = true
						feelCue(p, "near_catch", { position = g.pos })
						-- 0.110.0 stage 3: whoosh when the catch is near (moved from chase start).
						audioCue(p, "whoosh", g.pos)
					end
					if
						(now - g.chaseStart) >= GameConfig.GuardianChaseSeconds
						or catchDistance >= GameConfig.GuardianGiveUpDistance
					then
						guardianReturn(g)
					else
						local invulnerable = MovementMath.isDodgeInvulnerable(p:GetAttribute("DodgeIFrameStart"), now)
						if
							MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)
							and not guardianInSafeSpawnRoom(targetPos)
						then
							guardianCatch(g, p)
						end
					end
				end
			end
		elseif g.state == "distracted" then
			local summon = g.distractedBy
			if not summon or not summon.pos then
				guardianReturn(g)
			else
				local targetPos = summon.pos
				local speed = GameConfig.GuardianSpeed
					* ((g.overdrive == true) and (1 + GameConfig.OverdriveSpeedBonus) or 1)
				local flat = Vector3.new(targetPos.X, GameConfig.CorridorY, targetPos.Z)
				local delta = flat - g.pos
				local dist = Vector3.new(delta.X, 0, delta.Z).Magnitude
				local step = speed * dt
				local newPos = g.pos
				if dist <= step then
					newPos = flat
				else
					newPos = g.pos + Vector3.new(delta.X, 0, delta.Z).Unit * step
				end
				newPos = clampToZone(zone, newPos)
				setGuardianCFrame(g, newPos, flat)
			end
		elseif g.state == "returning" then
			local delta = g.home - g.pos
			local dist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			local step = GameConfig.GuardianSpeed * dt
			if dist <= step then
				guardianSleep(g)
			else
				local newPos = g.pos + Vector3.new(delta.X, 0, delta.Z).Unit * step
				setGuardianCFrame(g, newPos, g.home)
			end
		end
	end
	-- 0.74.0 anti-teleport: the server trusts its own movement track, not the client position.
	-- A step past the Speed-based budget is snapped back to the last trusted position.
	for player in pairs(playerData) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local pos = hrp.Position
			local track = teleportTracks[player]
			if not track then
				teleportTracks[player] = MovementMath.newTeleportTrack(pos.X, pos.Y, pos.Z, now)
			else
				local dashActive = MovementMath.isDashWindow(player:GetAttribute("DodgeIFrameStart"), now)
				if MovementMath.checkTeleport(track, pos.X, pos.Y, pos.Z, now, dashActive) then
					hrp.CFrame = CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation
					pcall(function()
						hrp.AssemblyLinearVelocity = Vector3.zero
					end)
				end
			end
		end
	end
	-- Summons share this one server Heartbeat, so no extra per-frame hook is added.
	if stepSummons then
		stepSummons(dt)
	end
end)

-- ===== Summons (0.53.0): server-owned NPC holds one guardian for 20 s =====
local summonFolder = mapAdditions:FindFirstChild("Summons")
if not summonFolder then
	summonFolder = Instance.new("Folder")
	summonFolder.Name = "Summons"
	summonFolder.Parent = mapAdditions
end

local okUnitCatalog, UnitCatalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("UnitCatalog", 10))
end)
if not okUnitCatalog or type(UnitCatalog) ~= "table" then
	UnitCatalog = nil
	warn("[GameServer] UnitCatalog missing: summons cannot reuse uploaded unit models.")
end
local summonManifest = nil
local summonManifestTried = false
local summonModules = {}

local function getSummonModule(cardId)
	local cached = summonModules[cardId]
	if cached ~= nil then
		if cached == false then
			return nil
		end
		return cached
	end
	if not UnitCatalog then
		summonModules[cardId] = false
		return nil
	end
	if not summonManifestTried then
		summonManifestTried = true
		local ok, manifest = pcall(function()
			return require(ServerStorage:WaitForChild("UnitManifest", 5))
		end)
		if ok and type(manifest) == "table" then
			summonManifest = manifest
		else
			warn("[GameServer] ServerStorage.UnitManifest failed for summons: " .. tostring(manifest))
		end
	end
	if not summonManifest then
		summonModules[cardId] = false
		return nil
	end
	local mod, err = UnitCatalog.loadModule(summonManifest, cardId, function(moduleName)
		return require(ServerStorage[moduleName])
	end)
	if not mod then
		summonModules[cardId] = false
		warn("[GameServer] Summon model " .. tostring(cardId) .. " failed: " .. tostring(err))
		return nil
	end
	summonModules[cardId] = mod
	return mod
end

local function prepareSummonRig(rig, humanoid, root)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	pcall(function()
		humanoid.BreakJointsOnDeath = false
		humanoid.EvaluateStateMachine = false
	end)
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = (d == root)
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
end

local function spawnSummonModel(player, def, pos, lookAtPos)
	local mod = getSummonModule(def.cardId)
	if not mod then
		return nil
	end
	local lift = tonumber(mod.rootHeight) or 3.192
	local pivotPos = pos + Vector3.new(0, lift, 0)
	local dir = Vector3.new(lookAtPos.X - pos.X, 0, lookAtPos.Z - pos.Z)
	if dir.Magnitude < 0.01 then
		dir = Vector3.new(-1, 0, 0)
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	local startCF = CFrame.lookAt(pivotPos, pivotPos + dir)
	local ok, rig, hum, tracks = pcall(function()
		return RigCache.spawn(AssetCache.unitKey(def.cardId, false), function(folder, buildCF)
			return mod.spawn(folder, buildCF)
		end, summonFolder, startCF)
	end)
	if ok and rig and hum then
		local root = rig.PrimaryPart or rig:FindFirstChild("HumanoidRootPart")
		if root and pcall(prepareSummonRig, rig, hum, root) then
			rig.Name = "Summon_" .. def.id .. "_" .. tostring(player.Name)
			rig:SetAttribute("Owner", player.UserId)
			rig:SetAttribute("SummonId", def.id)
			rig:SetAttribute("SlowModeCap", true)
			return {
				model = rig,
				humanoid = hum,
				root = root,
				tracks = tracks,
				modulePlay = mod.play,
				lift = lift,
			}
		end
		if typeof(rig) == "Instance" then
			pcall(function()
				rig:Destroy()
			end)
		end
	end
	warn("[GameServer] Summon model " .. tostring(def.cardId) .. " failed to spawn.")
	return nil
end

local function setSummonCFrame(rec, pos, lookAtPos)
	local dir = Vector3.new(lookAtPos.X - pos.X, 0, lookAtPos.Z - pos.Z)
	if dir.Magnitude < 0.01 then
		dir = rec.facing
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	rec.facing = dir
	rec.pos = pos
	local pivotPos = pos + Vector3.new(0, rec.lift or 3.192, 0)
	rec.model:PivotTo(CFrame.lookAt(pivotPos, pivotPos + dir))
end

local function playSummonClip(rec, clipName)
	if rec.clip == clipName then
		return
	end
	if not rec.tracks or not rec.modulePlay then
		return
	end
	rec.clip = clipName
	local speedScale = 1
	if clipName == "run" and R15Catalog then
		speedScale = R15Catalog.animationSpeed("run", SummonsLogic.RunSpeed, 1)
	end
	pcall(rec.modulePlay, rec.tracks, clipName, speedScale)
end

-- Small original glow burst using the existing 0.52.0 Glow texture id. Slow Mode skips it;
-- the summon rig and its movement still show.
local function summonParticleBurst(player, position, colorHex)
	local data = player and playerData[player]
	local slow = if data then data.slowMode == true else player ~= nil and player:GetAttribute("SlowMode") == true
	if not SummonsLogic.effectsAllowed(slow) then
		return
	end
	local c = SummonsLogic.rgb(colorHex)
	local holder = Instance.new("Part")
	holder.Name = "SummonBurst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Position = position + Vector3.new(0, 3.2, 0)
	holder.Parent = summonFolder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "GlowBurst"
	emitter.Texture = SummonsLogic.EffectTexture
	emitter.Color = ColorSequence.new(Color3.fromRGB(c.r, c.g, c.b))
	emitter.LightEmission = 0.7
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 1.4),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.25, SummonsLogic.VanishSeconds)
	emitter.Speed = NumberRange.new(3, 8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = SummonsLogic.effectRate(SummonsLogic.EffectRate, false)
	emitter.Enabled = true
	emitter.Parent = holder
	task.delay(SummonsLogic.VanishSeconds + 0.15, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
end

local function guardianDistract(g, summon)
	if not g then
		return false
	end
	if g.distractedBy then
		return false
	end
	g.priorState = g.state
	g.priorChaseStart = g.chaseStart
	g.distractedBy = summon
	g.state = "distracted"
	g.nearCatchSent = false
	g.nextRingAt = 0
	g.nextStompAt = 0
	if g.player then
		g.player:SetAttribute("ChaseBanner", nil)
	end
	audioCue(g.player, "chase_end")
	playGuardianStateClip(g, "chasing")
	return true
end

local function releaseGuardianFromSummon(g, summon)
	if not g or g.distractedBy ~= summon then
		return
	end
	g.distractedBy = nil
	local prior = g.priorState
	g.priorState = nil
	local p = g.player
	local hrp = p and p.Parent and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	local carrying = p ~= nil and p.Parent ~= nil and stillCarrying(g, p)
	local inside = hrp ~= nil and inZone(g.zone, hrp.Position)
	local outcome = SummonsLogic.resumeState(prior, carrying, inside)
	if outcome == "return" then
		g.overdrive = false
		guardianReturn(g)
	else
		g.state = outcome
		g.overdrive = outcome == "overdrive"
		g.chaseStart = os.clock()
		g.nearCatchSent = false
		if p and p.Parent then
			p:SetAttribute("ChaseBanner", true)
		end
		playGuardianStateClip(g, outcome)
	end
end

local function endSummonFor(player, vanished)
	local rec = summonRecords[player]
	if rec then
		summonRecords[player] = nil
		local g = rec.guardian
		if g and g.distractedBy == rec then
			releaseGuardianFromSummon(g, rec)
		end
		local rt = summonRuntime[player]
		if rt then
			summonRuntime[player] = SummonsLogic.finishCall(rt, rec.id)
		end
		local model = rec.model
		if model then
			if vanished ~= false then
				summonParticleBurst(player, rec.pos, rec.colorHex)
				task.delay(SummonsLogic.VanishSeconds, function()
					if model then
						pcall(function()
							model:Destroy()
						end)
					end
				end)
			else
				pcall(function()
					model:Destroy()
				end)
			end
		end
	else
		local rt = summonRuntime[player]
		if rt and rt.activeId ~= "" then
			summonRuntime[player] = SummonsLogic.finishCall(rt, rt.activeId)
		end
	end
	if player.Parent then
		updateStats(player)
		pushState(player)
	end
end

local function startSummon(player, data, def, now)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil, "Your character is not ready."
	end
	local flat = Vector3.new(root.Position.X, GameConfig.CorridorY, root.Position.Z)
	local function pickEntry()
		local entries = {}
		for zone, g in pairs(guardians) do
			table.insert(entries, {
				zone = zone,
				x = g.pos.X,
				z = g.pos.Z,
				state = g.state,
				ownerId = if g.player == player then player.UserId else 0,
				distracted = g.distractedBy ~= nil,
			})
		end
		return SummonsLogic.pickGuardian(entries, flat.X, flat.Z, player.UserId)
	end
	local firstPick = pickEntry()
	if not firstPick then
		return nil, "No guardian is free."
	end
	local spawnPos = clampToZone(firstPick.zone, flat + Vector3.new(SummonsLogic.SpawnOffset, 0, 0))
	local spawned = spawnSummonModel(player, def, spawnPos, flat)
	if not spawned then
		return nil, "Summon could not spawn."
	end
	-- Re-pick after the one yield, so a guardian distracted in the meantime is skipped.
	local pick = pickEntry()
	local g = pick and guardians[pick.zone] or nil
	if not g then
		pcall(function()
			spawned.model:Destroy()
		end)
		return nil, "No guardian is free."
	end
	local rec = {
		id = def.id,
		def = def,
		owner = player,
		model = spawned.model,
		humanoid = spawned.humanoid,
		root = spawned.root,
		tracks = spawned.tracks,
		modulePlay = spawned.modulePlay,
		lift = spawned.lift,
		pos = spawnPos,
		facing = Vector3.new(-1, 0, 0),
		colorHex = def.colorHex,
		guardian = g,
		zone = g.zone,
		endsAt = now + SummonsLogic.DurationSeconds,
		taunted = false,
		clip = "",
	}
	if not guardianDistract(g, rec) then
		pcall(function()
			spawned.model:Destroy()
		end)
		return nil, "Guardian is busy."
	end
	summonRecords[player] = rec
	setSummonCFrame(rec, rec.pos, g.pos)
	playSummonClip(rec, "run")
	summonParticleBurst(player, rec.pos, rec.colorHex)
	return rec
end

-- Server-checked BUY and CALL. BUY charges coins once and saves. CALL reserves the active
-- window and cooldown before the spawn yield, so a fast double tap cannot spawn two summons.
SummonAction.OnServerInvoke = function(player, action, summonId)
	local now = workspace:GetServerTimeNow()
	if not NetGuard.check(player, "SummonAction", action, summonId) then
		return false, "Request rejected."
	end
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	local owned = SummonsLogic.sanitizeState(data.summons)
	if action == "buy" then
		local result = SummonsLogic.buy(owned, summonId, data.coins)
		if not result.ok then
			return false, result.reason or "Cannot buy summon."
		end
		data.summons = result.summons
		data.coins = result.balance or data.coins
		updateStats(player)
		pushState(player)
		task.spawn(function()
			saveData(player, { critical = true, reason = "summon_buy" })
		end)
		local def = SummonsLogic.getSummon(summonId)
		local text = "Summon unlocked: " .. (if def then def.name else tostring(summonId))
		notify(player, text)
		return true, { summons = SummonsLogic.stateFor(data.summons, summonRuntime[player]), cost = result.cost or 0 }
	elseif action == "call" then
		local currentRt = summonRuntime[player] or SummonsLogic.newRuntime()
		local check = SummonsLogic.canCall(currentRt, summonId, owned, now)
		if not check.ok then
			return false, check.reason or "Cannot call summon."
		end
		if summonRecords[player] then
			return false, "A summon is already active."
		end
		local def = SummonsLogic.getSummon(summonId)
		if not def then
			return false, "Unknown summon."
		end
		-- Reserve the active window and cooldown before any yield.
		local nextRt = SummonsLogic.beginCall(currentRt, summonId, now)
		summonRuntime[player] = nextRt
		local rec, err = startSummon(player, data, def, now)
		if not rec then
			summonRuntime[player] = currentRt
			updateStats(player)
			return false, err or "Summon failed."
		end
		updateStats(player)
		pushState(player)
		notify(player, "Summon called: " .. def.name)
		return true, { summons = SummonsLogic.stateFor(data.summons, summonRuntime[player]), cost = 0 }
	end
	return false, "Unknown summon action."
end

-- Summon step, driven by the guardian Heartbeat: run toward the guardian, hold/kite at the
-- hold distance, end at 20 s.
stepSummons = function(dt)
	dt = math.min(dt, 0.1)
	local serverNow = workspace:GetServerTimeNow()
	for player, rec in pairs(summonRecords) do
		if not player.Parent or not player.Character then
			endSummonFor(player, false)
		elseif serverNow >= rec.endsAt then
			endSummonFor(player, true)
		else
			local g = rec.guardian
			if g and g.distractedBy == rec then
				local targetPos = g.pos
				local delta = targetPos - rec.pos
				local dist = Vector3.new(delta.X, 0, delta.Z).Magnitude
				local step = SummonsLogic.RunSpeed * dt
				local newPos = rec.pos
				if not rec.taunted and dist <= SummonsLogic.TauntRange then
					rec.taunted = true
					summonParticleBurst(player, rec.pos, rec.colorHex)
				end
				local lookAt = targetPos
				if dist < SummonsLogic.HoldDistance then
					-- Too close: kite away from the guardian, clamped to the zone.
					local away = Vector3.new(rec.pos.X - targetPos.X, 0, rec.pos.Z - targetPos.Z)
					if away.Magnitude > 0.01 then
						newPos = rec.pos + away.Unit * step
						lookAt = newPos + away.Unit * 4
					end
				elseif dist > SummonsLogic.HoldDistance + 2 and dist > 0.01 then
					newPos = rec.pos + Vector3.new(delta.X, 0, delta.Z).Unit * step
				end
				newPos = clampToZone(rec.zone, newPos)
				local moved = Vector3.new(newPos.X - rec.pos.X, 0, newPos.Z - rec.pos.Z).Magnitude
				setSummonCFrame(rec, newPos, lookAt)
				playSummonClip(rec, if moved > 0.001 then "run" else "idle")
			else
				playSummonClip(rec, "idle")
			end
		end
	end
end

-- ===== Securing packs in the Safe Zone =====
local function securePack(player, packId)
	local data = playerData[player]
	if not data then
		return
	end
	data.carried = data.carried or {}
	if #data.carried >= SaveLogic.MaxCarriedPacks then
		if player:GetAttribute("PackFullNotice") ~= packId then
			player:SetAttribute("PackFullNotice", packId)
			notify(player, "Pack list is full. Open a pack in the Safe Zone first.")
		end
		return
	end
	player:SetAttribute("PackFullNotice", nil)
	PackCarry.setCarriedPack(player, nil)
	table.insert(data.carried, packId)
	restockPedestal(packId)
	guardianReleaseFor(player, packId)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "pack_secure" })
	end)
	-- 0.115.0 First 30 seconds stage 1: correct the pad toast: the hatch pad opens the pack
	-- when the player steps on it (or taps the ground there), not a mouse-only click.
	notify(player, "Pack secured! Step on your hatch pad to open it.")
	audioCue(player, "ui_buy")
end

task.spawn(function()
	while true do
		task.wait(0.1)
		for player, data in pairs(playerData) do
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				-- 0.110.0 stage 4: +10 coins at Z 380 after a real escaped chase (no saved flag).
				if guardianEscaped[player] == true and hrp.Position.Z >= GameConfig.SafeZoneZ then
					guardianEscaped[player] = nil
					local reward = GameConfig.GuardianEscapeCoins
					data.coins = GameLogic.addCoins(data.coins, reward)
					updateStats(player)
					local coinsPatch = { coins = data.coins }
					pushDelta(player, coinsPatch)
					notify(player, "Safe! The guardian stopped. +" .. tostring(reward) .. " coins")
					feelCue(player, "chase_safe", {})
					audioCue(player, "coin")
					task.spawn(function()
						saveData(player, { critical = true, reason = "guardian_escape" })
					end)
				end
			end
			local packId = PackCarry.getCarriedPack(player)
			if packId and hrp and hrp.Position.Z >= GameConfig.SafeZoneZ then
				securePack(player, packId)
			end
		end
	end
end)

-- ===== Plots and opening (Part B) =====
local plotFxFolder = mapAdditions:FindFirstChild("PlotFx")
if not plotFxFolder then
	plotFxFolder = Instance.new("Folder")
	plotFxFolder.Name = "PlotFx"
	plotFxFolder.Parent = mapAdditions
end

local function getPlotModel(index)
	local py = mapAdditions:FindFirstChild("PlotYard")
	if not py then
		return nil
	end
	return py:FindFirstChild("Plot" .. index)
end

local function updatePlotBoards()
	for i = 1, GameConfig.PlotCount do
		local model = getPlotModel(i)
		if model then
			local owners = {}
			for player, data in pairs(playerData) do
				if data.plot == i then
					table.insert(owners, player)
				end
			end
			local board = model:FindFirstChild("Board")
			if board then
				for _, sg in ipairs(board:GetChildren()) do
					if sg:IsA("SurfaceGui") then
						local title = sg:FindFirstChild("BoardTitle")
						local ownerLbl = sg:FindFirstChild("BoardOwner")
						local luckLbl = sg:FindFirstChild("BoardLuck")
						if #owners > 1 then
							if title then
								title.Text = "SHARED"
							end
							if ownerLbl then
								local names = {}
								for _, p in ipairs(owners) do
									table.insert(names, p.DisplayName)
								end
								ownerLbl.Text = table.concat(names, " + ")
							end
						elseif #owners == 1 then
							if title then
								title.Text = "YOUR PLOT"
							end
							if ownerLbl then
								ownerLbl.Text = owners[1].DisplayName
							end
						else
							if title then
								title.Text = "PLOT " .. i
							end
							if ownerLbl then
								ownerLbl.Text = "free"
							end
						end
						if luckLbl then
							luckLbl.Text = "OPENING LUCK " .. string.format("%.1fx", GameConfig.OpenLuckMultiplier)
						end
					end
				end
			end
		end
	end
end

-- ===== Leaderboard and base showcase =====
-- Top 10 scores are ordered by income per second from the server's saved player data only.
-- Clients never send a score: GetLeaderboard takes no arguments and reads the server cache.
local leaderboardEntries = {}
local leaderboardNames = {}
local leaderboardLastWrite = {}
local leaderboardWriting = {}
local leaderboardReading = false
local socialBoardGui = nil

local function findSocialBoard()
	if socialBoardGui and socialBoardGui.Parent then
		return socialBoardGui
	end
	local model = mapAdditions:FindFirstChild("SocialBoard")
	if not model then
		return nil
	end
	local screen = model:FindFirstChild("BoardScreen") or model:FindFirstChild("BoardScreen", true)
	local gui = screen and screen:FindFirstChild("BoardGui") or model:FindFirstChild("BoardGui", true)
	if gui and gui:IsA("SurfaceGui") then
		socialBoardGui = gui
		return gui
	end
	return nil
end

local function formatSocialIncome(value)
	local n = SocialLogic.clampIncome(value)
	if n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 100000 then
		return string.format("%.1fK", n / 1000)
	end
	local rounded = math.floor(n + 0.5)
	if math.abs(n - rounded) < 1e-6 then
		return commaNumber(rounded)
	end
	return string.format("%.2f", n)
end

local function updateSocialBoard()
	local gui = findSocialBoard()
	if not gui then
		return
	end
	local payload = SocialLogic.buildBoard(leaderboardEntries, nil)
	local top = payload.top or {}
	for i = 1, SocialLogic.TopN do
		local row = gui:FindFirstChild("Row_" .. i, true)
		local entry = top[i]
		if row then
			row.Visible = entry ~= nil
			if entry then
				local rankLbl = row:FindFirstChild("Rank", true)
				local nameLbl = row:FindFirstChild("Name", true)
				local incomeLbl = row:FindFirstChild("Income", true)
				if rankLbl then
					rankLbl.Text = "#" .. tostring(entry.rank)
				end
				if nameLbl then
					nameLbl.Text = tostring(entry.name)
				end
				if incomeLbl then
					incomeLbl.Text = "+$" .. formatSocialIncome(entry.income) .. "/s"
				end
			end
		end
	end
	local empty = #top == 0
	local emptyLbl = gui:FindFirstChild("Empty", true)
	if emptyLbl then
		emptyLbl.Visible = empty
	end
	local emptySub = gui:FindFirstChild("EmptySub", true)
	if emptySub then
		emptySub.Visible = empty
	end
end

local function resolveLeaderboardName(userId, onlinePlayer)
	if onlinePlayer then
		local name = SocialLogic.cleanName(onlinePlayer.DisplayName, "Player " .. tostring(userId))
		leaderboardNames[userId] = name
		return name
	end
	local cached = leaderboardNames[userId]
	if cached then
		return cached
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local clean = if ok
		then SocialLogic.cleanName(name, "Player " .. tostring(userId))
		else "Player " .. tostring(userId)
	leaderboardNames[userId] = clean
	return clean
end

local function refreshLeaderboardRead()
	if leaderboardReading then
		return
	end
	if not orderedStore then
		updateSocialBoard()
		return
	end
	leaderboardReading = true
	local ok, result = pcall(function()
		local entries = {}
		local scanned = 0
		local pages =
			orderedStore:GetSortedAsync(false, SocialLogic.PageSize, 1, SocialLogic.scoreToStore(SocialLogic.MaxIncome))
		while pages do
			local items = pages:GetCurrentPage()
			for _, item in ipairs(items) do
				if scanned >= SocialLogic.MaxRankScan then
					break
				end
				local userId = SocialLogic.validUserId(tonumber(item.key))
				if userId then
					local online = Players:GetPlayerByUserId(userId)
					local name = resolveLeaderboardName(userId, online)
					table.insert(entries, {
						userId = userId,
						name = name,
						income = SocialLogic.storeToScore(item.value),
					})
					scanned += 1
				end
			end
			if scanned >= SocialLogic.MaxRankScan then
				break
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
		return entries
	end)
	leaderboardReading = false
	if ok and type(result) == "table" then
		leaderboardEntries = SocialLogic.sortEntries(result)
	else
		warn("[Leaderboard] ordered store read failed: " .. tostring(result) .. " - keeping the last board.")
	end
	updateSocialBoard()
end

local function writeLeaderboardScore(player, data, opts)
	if not player or not data or not orderedStore then
		return
	end
	local userId = player.UserId
	local income = SocialLogic.clampIncome(GameLogic.incomePerSecond(data))
	if not SocialLogic.shouldPublishScore(income) then
		return
	end
	local now = os.clock()
	if not SocialLogic.shouldWrite(leaderboardLastWrite[userId], now) then
		return
	end
	if leaderboardWriting[userId] then
		return
	end
	leaderboardLastWrite[userId] = now
	leaderboardWriting[userId] = true
	local displayName = SocialLogic.cleanName(player.DisplayName, "Player " .. tostring(userId))
	local value = SocialLogic.scoreToStore(income)
	task.spawn(function()
		local saved = false
		for attempt = 1, SocialLogic.MaxAttempts do
			local ok, err = pcall(function()
				-- 0.74.0: UpdateAsync + max merge so a second server writing at once cannot
				-- overwrite a higher rank with a lower value.
				orderedStore:UpdateAsync(tostring(userId), function(oldValue)
					return SocialLogic.mergeStoreValue(oldValue, value)
				end)
			end)
			if ok then
				saved = true
				break
			end
			warn(
				"[Leaderboard] write failed for user "
					.. tostring(userId)
					.. " (attempt "
					.. attempt
					.. "/"
					.. SocialLogic.MaxAttempts
					.. "): "
					.. tostring(err)
			)
			if attempt < SocialLogic.MaxAttempts then
				task.wait(SocialLogic.retryDelay(attempt))
			end
		end
		leaderboardWriting[userId] = false
		if saved then
			leaderboardNames[userId] = displayName
			local nextEntries = {}
			local found = false
			for _, entry in ipairs(leaderboardEntries) do
				if entry.userId == userId then
					table.insert(nextEntries, { userId = userId, name = displayName, income = income })
					found = true
				else
					table.insert(nextEntries, entry)
				end
			end
			if not found then
				table.insert(nextEntries, { userId = userId, name = displayName, income = income })
			end
			leaderboardEntries = SocialLogic.sortEntries(nextEntries)
			updateSocialBoard()
		end
	end)
end

local function leaderboardPayloadFor(player, data)
	local ownIncome = if data then SocialLogic.clampIncome(GameLogic.incomePerSecond(data)) else 0
	return SocialLogic.buildBoard(leaderboardEntries, {
		userId = player.UserId,
		name = player.DisplayName,
		income = ownIncome,
	})
end

GetLeaderboard.OnServerInvoke = function(player)
	if not NetGuard.check(player, "GetLeaderboard") then
		return { top = {}, own = nil, empty = true, total = 0, updatedAt = os.time() }
	end
	local data = playerData[player]
	if not data then
		return { top = {}, own = nil, empty = true, total = 0, updatedAt = os.time() }
	end
	return leaderboardPayloadFor(player, data)
end

-- Read the ordered store every RefreshInterval seconds. Errors keep the last board.
task.spawn(function()
	while true do
		refreshLeaderboardRead()
		task.wait(SocialLogic.RefreshInterval)
	end
end)

-- Write each player's saved income score at most once per WriteInterval seconds.
task.spawn(function()
	while true do
		task.wait(SocialLogic.WritePollSeconds)
		for player, data in pairs(playerData) do
			if player.Parent then
				writeLeaderboardScore(player, data)
			end
		end
	end
end)

local function assignPlayerPlot(player)
	local data = playerData[player]
	if not data then
		return
	end
	local taken = {}
	local count = 0
	for other, otherData in pairs(playerData) do
		if other ~= player then
			count = count + 1
			if otherData.plot and otherData.plot > 0 then
				taken[otherData.plot] = (taken[otherData.plot] or 0) + 1
			end
		end
	end
	local plot = GameLogic.assignPlot(data.plot or 0, taken, count)
	data.plot = plot
	updatePlotBoards()
	refreshHelper(player)
	player:SetAttribute("PlotIndex", plot)
	if hatchServer then
		hatchServer.onPlotAssigned(player)
	end
	if treadmillServer then
		treadmillServer.onPlotAssigned(player)
	end
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = false, reason = "plot" })
	end)
end

local function makeFxPart(name, size, cf, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color or Color3.new(1, 1, 1)
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = plotFxFolder
	return p
end

-- Short open animation: pack pops up, shakes twice, then bursts into card tiles.
local function playOpenFx(player, plotIndex, cardCount)
	local model = getPlotModel(plotIndex)
	local pad = model and model:FindFirstChild("Pad")
	if not pad then
		return
	end
	local cx = pad.Position.X
	local cz = pad.Position.Z
	local topY = pad.Position.Y + pad.Size.Y / 2
	local groundY = topY + 1.9
	local peakY = groundY + 6
	local box = makeFxPart(
		"OpeningPack",
		Vector3.new(3.2, 3.8, 0.9),
		CFrame.new(cx, groundY, cz),
		Color3.fromRGB(238, 238, 244)
	)
	local stripe = makeFxPart(
		"OpeningPackStripe",
		Vector3.new(3.4, 0.7, 1.0),
		CFrame.new(cx, groundY, cz),
		Color3.fromRGB(255, 190, 60)
	)
	local function setPack(y, xoff)
		if box.Parent then
			box.CFrame = CFrame.new(cx + xoff, y, cz)
		end
		if stripe.Parent then
			stripe.CFrame = CFrame.new(cx + xoff, y, cz)
		end
	end
	-- pop up
	local t0 = os.clock()
	local popDur = 0.25
	while os.clock() - t0 < popDur do
		local k = (os.clock() - t0) / popDur
		setPack(groundY + (peakY - groundY) * (1 - (1 - k) ^ 2), 0)
		task.wait()
	end
	setPack(peakY, 0)
	-- shake twice
	for _ = 1, 2 do
		for _, xo in ipairs({ -0.9, 0.9, -0.9, 0.9, 0 }) do
			setPack(peakY, xo)
			task.wait(0.045)
		end
		task.wait(0.05)
	end
	-- burst into card tiles
	box:Destroy()
	stripe:Destroy()
	local tiles = {}
	local n = math.max(cardCount, 1)
	for i = 1, n do
		local ang = (i - 1) / n * math.pi * 2
		local tile = makeFxPart(
			"CardTileFx",
			Vector3.new(1.6, 0.2, 2.2),
			CFrame.new(cx, peakY, cz),
			Color3.fromRGB(245, 245, 252)
		)
		table.insert(tiles, { part = tile, ang = ang })
	end
	local b0 = os.clock()
	local burstDur = 0.45
	while os.clock() - b0 < burstDur do
		local k = (os.clock() - b0) / burstDur
		for _, t in ipairs(tiles) do
			if t.part.Parent then
				local r = 2.5 + k * 7
				local y = peakY + math.sin(k * math.pi) * 3.5 - k * 1.5
				t.part.CFrame = CFrame.new(cx + math.cos(t.ang) * r, y, cz + math.sin(t.ang) * r)
					* CFrame.Angles(math.rad(220 * k) + t.ang, t.ang, 0)
				t.part.Transparency = math.max(0, (k - 0.55) / 0.45)
			end
		end
		task.wait()
	end
	for _, t in ipairs(tiles) do
		if t.part.Parent then
			t.part:Destroy()
		end
	end
end

-- First Minute pass (0.108.0): [player] = { plotIndex } while the first free pack's 9-card panel is
-- open. The pending 4 s hatch starts when the HUD reports the panel closed.
local firstPackPending = {}

-- Open a carried pack at the player's own plot. Returns ok, message.
function openPackAtPlot(player, plotIndex)
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	if not data.plot or data.plot == 0 then
		return false, "You have no plot yet."
	end
	if data.plot ~= plotIndex then
		return false, "Stand in the Safe Zone to open the pack."
	end
	if player:GetAttribute("CarryingCardId") then
		return false, "Place your card on the ground first."
	end
	-- Open the first secured pack in the carried list. A pack still in hand (edge case) also works.
	local packId = nil
	local fromCarried = false
	data.carried = data.carried or {}
	if #data.carried > 0 then
		packId = data.carried[1]
		fromCarried = true
	else
		packId = PackCarry.getCarriedPack(player)
	end
	if not packId then
		return false, "No secured pack. Take a pack from a zone stand first."
	end
	local model = getPlotModel(plotIndex)
	local pad = model and model:FindFirstChild("Pad")
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not pad or not hrp then
		return false, "Cannot open here."
	end
	local pos = hrp.Position
	local d = pad.Position
	if math.abs(pos.X - d.X) > pad.Size.X / 2 or math.abs(pos.Z - d.Z) > pad.Size.Z / 2 then
		return false, "Stand in the Safe Zone to open the pack."
	end
	-- Pack is consumed now.
	if fromCarried then
		table.remove(data.carried, 1)
	else
		PackCarry.setCarriedPack(player, nil)
		restockPedestal(packId)
		guardianReleaseFor(player, packId)
		updateWalkSpeed(player)
	end
	local isFirstPack = (data.packsOpened or 0) == 0
	local result = grantPack(player, data, packId)
	if not result then
		return false, "Unknown pack."
	end
	if isFirstPack then
		firstPackPending[player] = { plotIndex = plotIndex }
	end
	pushState(player)
	task.spawn(function()
		playOpenFx(player, plotIndex, #result.cards)
		PackOpenedEvent:FireClient(player, result)
	end)
	return true, result.packName
end

-- First Minute pass (0.108.0): the HUD fires PackPanelClosed when the 9-card panel closes. Only
-- the first free pack has a pending 4 s hatch; later packs and pull card hatches do nothing here.
PackPanelClosed.OnServerEvent:Connect(function(player)
	if not NetGuard.check(player, "PackPanelClosed") then
		return
	end
	local pending = firstPackPending[player]
	if not pending then
		return
	end
	firstPackPending[player] = nil
	if hatchServer and hatchServer.startFirstPackHatch then
		local data = playerData[player]
		hatchServer.startFirstPackHatch(player, pending.plotIndex or (data and data.plot) or 0)
	end
end)

-- ===== QC Pickup V81 stage 3: plot hatch pad hookup =====
-- Standing on your own plot hatch pad while carrying a pack (pack in hand or secured packs) opens
-- one pack at the pad through the existing openPackAtPlot path; step off the pad to rearm. The pad
-- publishes HatchPadState (idle / ready / hatching) for HatchPadClient. Existing hatch animation,
-- the 30 s hatch and the 2.5 s pull are unchanged and card hatches still land where the player taps.
local padArmed = {}
local function padHatchActive(player)
	local folder = mapAdditions:FindFirstChild("Hatches")
	if not folder then
		return false
	end
	for _, anchor in ipairs(folder:GetChildren()) do
		if anchor:GetAttribute("OwnerId") == player.UserId then
			return true
		end
	end
	return false
end
local function padRefreshPlayer(player, data)
	local plotIndex = data.plot or 0
	local state = "idle"
	if plotIndex > 0 then
		local model = getPlotModel(plotIndex)
		local core = model and model:FindFirstChild("HatchPadCore")
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local onPad = false
		if core and core:IsA("BasePart") and hrp and hum and hum.Health > 0 then
			onPad = PackCarry.isOnPad(core.Position.X, core.Position.Z, hrp.Position.X, hrp.Position.Z)
		end
		local carrying = PackCarry.getCarriedPack(player) ~= nil or #(data.carried or {}) > 0
		local hatching = padHatchActive(player)
		state = PackCarry.padState(onPad, carrying, hatching)
		if onPad and carrying and not hatching then
			if not padArmed[player] then
				padArmed[player] = true
				if not player:GetAttribute("CarryingCardId") then
					openPackAtPlot(player, plotIndex)
				end
			end
		elseif not onPad then
			padArmed[player] = nil
		end
	end
	if player:GetAttribute(PackCarry.Pad.attribute) ~= state then
		player:SetAttribute(PackCarry.Pad.attribute, state)
	end
end
task.spawn(function()
	while true do
		task.wait(0.1)
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Parent == nil or playerData[player] == nil then
				padArmed[player] = nil
			else
				padRefreshPlayer(player, playerData[player])
			end
		end
	end
end)

local function setupPlotClicks()
	for i = 1, GameConfig.PlotCount do
		local model = getPlotModel(i)
		local pad = model and model:FindFirstChild("Pad")
		if pad then
			local cd = pad:FindFirstChildOfClass("ClickDetector")
			if not cd then
				cd = Instance.new("ClickDetector")
				cd.Name = "OpenClick"
				cd.MaxActivationDistance = 200
				cd.Parent = pad
			end
			cd.MouseClick:Connect(function(player)
				if player:GetAttribute("CarryingCardId") then
					return
				end
				local ok, msg = openPackAtPlot(player, i)
				if not ok then
					notify(player, msg)
				end
			end)
		end
	end
end

-- ===== Rebirth altar and Studio Assistant helpers (M8, M10) =====
local function formatMult(n)
	local s = string.format("%.2f", n)
	s = string.gsub(s, "0$", "")
	if string.sub(s, -1) == "." then
		s = s .. "0"
	end
	return s
end

local function playRebirthSound(player)
	if not GameConfig.RebirthSound or GameConfig.RebirthSound == "" then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local snd = Instance.new("Sound")
	snd.Name = "RebirthJingle"
	snd.SoundId = GameConfig.RebirthSound
	snd.Volume = 0.8
	snd.Parent = hrp
	snd:Play()
	task.delay(5, function()
		if snd.Parent then
			snd:Destroy()
		end
	end)
end

-- 0.68.0 fair play: true when the character root is standing at a map part, read from the
-- server's own character and map positions. A dead or missing character is never near.
local function nearPart(player, part, maxHorizontal)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not part or not hrp or not hum or hum.Health <= 0 then
		return false
	end
	local p = hrp.Position
	local t = part.Position
	return GameLogic.withinReach(p.X, p.Y, p.Z, t.X, t.Y, t.Z, maxHorizontal, GameLogic.Reach.Vertical)
end

local function doRebirth(player)
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	-- 0.68.0 fair play: a client Rebirth ask only works at the Rebirth Altar on this server.
	local altar = mapAdditions:FindFirstChild("RebirthAltar")
	local orb = altar and altar:FindFirstChild("CrystalOrb")
	if not nearPart(player, orb, GameLogic.Reach.RebirthAltar) then
		return false, "Stand at the Rebirth Altar to rebirth."
	end
	local need = GameConfig.RebirthSpeedRequired
	if (data.speed or 0) < need then
		return false, "Rebirth needs " .. need .. " Speed."
	end
	-- 0.111.0 Retention stage 1: keep the highest Speed in bestSpeed so zones stay open.
	GameLogic.noteBestSpeed(data)
	data.speed = 0
	data.coins = 0
	rebirthReadyCued[player] = nil
	for name in pairs(GameConfig.Upgrades) do
		data.upgrades[name] = 0
	end
	data.rebirths = (data.rebirths or 0) + 1
	if hatchServer and hatchServer.refreshPedestal then
		hatchServer.refreshPedestal(player)
	end
	Funnel.log(player, "first_rebirth", { rebirths = data.rebirths })
	updateStats(player)
	updateWalkSpeed(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "rebirth" })
	end)
	task.spawn(function()
		playRebirthSound(player)
	end)
	audioCue(player, "rebirth")
	if orb then
		pcall(function()
			AudioCue:FireClient(player, "vfx81", {
				effect = "rebirth_pillar_v81",
				position = orb.Position + Vector3.new(0, 4, 0),
				second = "rebirth_ring_v81",
				secondPosition = Vector3.new(orb.Position.X, orb.Position.Y - orb.Size.Y * 0.5 + 0.25, orb.Position.Z),
			})
		end)
	end
	local text = "Rebirth " .. data.rebirths .. " - income x" .. formatMult(GameLogic.rebirthMultiplier(data))
	notify(player, text)
	return true, text
end

-- Studio Assistant helper visuals: the real Intern / Editor / Producer model in the owner's plot,
-- or the old floating robot when the model cannot load. propServer is set in the init section below.
local propServer = nil
local helperFolder = Instance.new("Folder")
helperFolder.Name = "Helpers"
helperFolder.Parent = mapAdditions
local helperVisuals = {}

local function clearHelper(player)
	local vis = helperVisuals[player]
	if vis and vis.model then
		vis.model:Destroy()
	end
	helperVisuals[player] = nil
	for _, m in ipairs(helperFolder:GetChildren()) do
		if m:GetAttribute("Owner") == player.UserId then
			m:Destroy()
		end
	end
end

local function refreshHelperStation(plotIndex)
	if type(plotIndex) ~= "number" or plotIndex <= 0 then
		return
	end
	local plotModel = getPlotModel(plotIndex)
	local station = plotModel and plotModel:FindFirstChild("HelperStation")
	if not station then
		return
	end
	local bestTier, bestIncome, owners = 0, 0, 0
	for _, data in pairs(playerData) do
		if (data.plot or 0) == plotIndex then
			owners += 1
			bestTier = math.max(bestTier, GameLogic.helperTier(data))
			bestIncome = math.max(bestIncome, GameLogic.helperIncome(data))
		end
	end
	station:SetAttribute("HasOwner", owners > 0)
	station:SetAttribute("Tier", bestTier)
	station:SetAttribute("Income", bestIncome)
end

local function buildHelperModel(player, tier, plotModel)
	local def = GameConfig.Helpers[tier]
	if not def then
		return nil
	end
	local layout = PlotMachineLogic.Layout.HelperStation
	local pad = plotModel and plotModel:FindFirstChild("Pad")
	local station = plotModel and plotModel:FindFirstChild("HelperStation")
	local base = station and station:FindFirstChild("Base")
	local feetCF
	if base and base:IsA("BasePart") then
		local bp = base.CFrame.Position
		local topY = bp.Y + base.Size.Y / 2
		local feetZ = bp.Z - (layout.Z - layout.HelperFeet.OffZ)
		feetCF = CFrame.new(bp.X, topY, feetZ)
	elseif pad and pad:IsA("BasePart") then
		local topY = pad.CFrame.Position.Y + pad.Size.Y / 2
		feetCF = CFrame.new(pad.CFrame.Position.X + 13, topY, pad.CFrame.Position.Z - 12)
	else
		return nil
	end
	-- Real Intern / Editor / Producer model playing its idle clip while it works in the owner's plot.
	local helperKey = if PropCatalog then PropCatalog.helperKeyForTier(tier) else nil
	if propServer and helperKey then
		local rig = propServer.spawnHelperModel(helperFolder, helperKey, feetCF, "idle")
		if rig then
			local root = rig:FindFirstChild("HumanoidRootPart")
			local rootPos = if root then root.Position else (feetCF.Position + Vector3.new(0, 1.872, 0))
			rig.Name = "Helper_" .. player.Name
			rig:SetAttribute("Owner", player.UserId)
			rig:SetAttribute("Tier", tier)
			helperVisuals[player] = { model = rig, basePos = rootPos, animated = true }
			return rig
		end
	end
	-- Fallback: the old floating robot when the helper model cannot load.
	local basePos = feetCF.Position + Vector3.new(0, 3.4, 0)
	local model = Instance.new("Model")
	model.Name = "Helper_" .. player.Name
	local function hpart(name, shape, size, color, neon, cf)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
		if shape then
			p.Shape = shape
		end
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local body = hpart("Body", Enum.PartType.Ball, Vector3.new(2.2, 2.2, 2.2), def.Body, false, CFrame.new(basePos))
	hpart(
		"EyeRing",
		Enum.PartType.Ball,
		Vector3.new(1.25, 1.25, 0.4),
		def.Trim,
		false,
		CFrame.new(basePos + Vector3.new(0, 0.15, -0.95))
	)
	hpart(
		"Eye",
		Enum.PartType.Ball,
		Vector3.new(0.95, 0.95, 0.5),
		Color3.fromRGB(230, 250, 255),
		true,
		CFrame.new(basePos + Vector3.new(0, 0.15, -1.1))
	)
	hpart("ArmL", nil, Vector3.new(0.45, 1.6, 0.45), def.Trim, false, CFrame.new(basePos + Vector3.new(-1.3, -0.5, 0)))
	hpart("ArmR", nil, Vector3.new(0.45, 1.6, 0.45), def.Trim, false, CFrame.new(basePos + Vector3.new(1.3, -0.5, 0)))
	hpart(
		"Antenna",
		Enum.PartType.Ball,
		Vector3.new(0.55, 0.55, 0.55),
		def.Trim,
		true,
		CFrame.new(basePos + Vector3.new(0, 1.3, 0))
	)
	model.PrimaryPart = body
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("Tier", tier)
	model.Parent = helperFolder
	helperVisuals[player] = { model = model, basePos = basePos }
	return model
end

refreshHelper = function(player)
	clearHelper(player)
	local data = playerData[player]
	if not data then
		return
	end
	local plotIndex = data.plot or 0
	if plotIndex > 0 then
		refreshHelperStation(plotIndex)
	end
	local tier = GameLogic.helperTier(data)
	if tier <= 0 or plotIndex <= 0 then
		return
	end
	local plotModel = getPlotModel(plotIndex)
	if plotModel then
		buildHelperModel(player, tier, plotModel)
	end
end

local function buyHelper(player, tier)
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	-- 0.68.0 fair play: the owner must be at their plot Helper ring/station before a client
	-- BuyHelper ask can hire or upgrade. The server's own ring step-in check is at the same ring.
	local plotModel = data.plot and data.plot > 0 and getPlotModel(data.plot) or nil
	local ring = plotModel and plotModel:FindFirstChild("HelperRing")
	local glow = ring and (ring:FindFirstChild("RingGlow") or ring:FindFirstChild("RingInner"))
	if not nearPart(player, glow, GameLogic.Reach.PlotMachine) then
		return false, "Stand at your plot Helper Ring to hire or upgrade a helper."
	end
	tier = tonumber(tier)
	local def = GameConfig.Helpers[tier or 0]
	if not def then
		return false, "Unknown helper."
	end
	local cur = GameLogic.helperTier(data)
	if tier == cur then
		return false, "You already own " .. def.Name .. "."
	end
	if tier < cur then
		return false, "You already own a better helper."
	end
	local cost = GameLogic.helperUpgradeCost(data, tier)
	if data.coins < cost then
		return false, "Needs $" .. commaNumber(cost) .. " coins."
	end
	data.coins = data.coins - cost
	data.helpers = { tier = tier }
	updateStats(player)
	refreshHelper(player)
	pushState(player)
	task.spawn(function()
		saveData(player, { critical = true, reason = "helper" })
	end)
	local text
	if cur == 0 then
		text = "Helper hired: " .. def.Name .. " (+" .. def.Income .. "/s)"
	else
		text = "Helper upgraded to " .. def.Name .. " (+" .. def.Income .. "/s)"
	end
	notify(player, text)
	return true, text
end

-- Bob the helpers on the Helper Station top and turn them to face their owner. The same loop
-- also checks the lit Helper ring in front of the station: one helper buy/upgrade per step-in.
-- helper-bob-timer: 0.67.0 perf pass, 20 Hz timer instead of a per-frame Heartbeat. The bob and
-- the turn still use os.clock() time, so helpers look the same; the ring check keeps its 10 Hz gate.
local helperRingInside = {}
local helperRingNextCheck = 0
local HELPER_HZ = 20
task.spawn(function()
	while true do
		task.wait(1 / HELPER_HZ)
		local t = os.clock()
		for player, vis in pairs(helperVisuals) do
			local model = vis.model
			if not model or not model.Parent then
				helperVisuals[player] = nil
			else
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local target = hrp and hrp.Position or (vis.basePos + Vector3.new(0, 0, -8))
				-- The real helper plays its idle clip in place; the old robot fallback keeps its bob.
				local pos = if vis.animated
					then vis.basePos
					else vis.basePos + Vector3.new(0, math.sin(t * 2.2) * 0.45, 0)
				local dir = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
				if dir.Magnitude < 0.5 then
					dir = Vector3.new(0, 0, -1)
				end
				model:PivotTo(CFrame.lookAt(pos, pos + dir.Unit))
			end
		end
		if t >= helperRingNextCheck then
			helperRingNextCheck = t + 0.1
			for player, data in pairs(playerData) do
				local inside = false
				if player.Parent and data.plot and data.plot > 0 then
					local plotModel = getPlotModel(data.plot)
					local ring = plotModel and plotModel:FindFirstChild("HelperRing")
					local glow = ring and (ring:FindFirstChild("RingGlow") or ring:FindFirstChild("RingInner"))
					local char = player.Character
					local hrp = char and char:FindFirstChild("HumanoidRootPart")
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if
						glow
						and hrp
						and hum
						and hum.Health > 0
						and math.abs(hrp.Position.Y - glow.CFrame.Position.Y) <= 6
					then
						inside = PlotMachineLogic.insideRing(
							hrp.Position.X - glow.CFrame.Position.X,
							hrp.Position.Z - glow.CFrame.Position.Z,
							PlotMachineLogic.Layout.HelperRing.TriggerRadius
						)
					end
				end
				local was = helperRingInside[player] == true
				helperRingInside[player] = inside
				if inside and not was then
					local nextTier = GameLogic.helperTier(data) + 1
					if nextTier <= #GameConfig.Helpers then
						local ok = buyHelper(player, nextTier)
						audioCue(player, if ok then "level_up" else "ui_error")
					else
						notify(player, "Helper is at max tier.")
						audioCue(player, "ui_error")
					end
				end
			end
		end
	end
end)

-- Studio-only test hook: a local Studio test can read data or grant coins and Speed. Off in a published game.
if RunService:IsStudio() then
	local bf = Instance.new("BindableFunction")
	bf.Name = "ManhwaStudioTest"
	bf.Parent = game:GetService("ServerStorage")
	bf.OnInvoke = function(action, player, a, b)
		local d = player and playerData[player]
		if not d then
			return false
		end
		if action == "grant" then
			d.coins = d.coins + (a or 0)
			d.speed = d.speed + (b or 0)
			updateStats(player)
			pushState(player)
			return true, d.coins, d.speed
		elseif action == "get" then
			return true,
				{
					coins = d.coins,
					speed = d.speed,
					rebirths = d.rebirths,
					cards = d.cards,
					upgrades = d.upgrades,
					helpers = d.helpers,
				}
		end
		return false
	end
end

-- ===== Steal and hatch loop (HatchServer) =====
hatchServer = HatchServer.init({
	playerData = playerData,
	mapAdditions = mapAdditions,
	notify = notify,
	pushState = pushState,
	saveData = saveData,
	updateStats = updateStats,
	updateWalkSpeed = updateWalkSpeed,
	getPlotModel = getPlotModel,
	guardianOnCardTake = guardianOnCardTake,
	guardianReleaseCardFor = guardianReleaseCardFor,
	advanceGuide = advanceGuide,
	onFirstUnitLanded = function(player)
		local st = stealOfferSessions[player]
		if st then
			st.firstUnitLanded = true
			maybeShowStealOffer(player)
		end
	end,
	onCardStolen = function(player)
		local st = stealOfferSessions[player]
		if st then
			st.active = false
		end
		player:SetAttribute("StealHuntActive", nil)
		player:SetAttribute("StealOffer", nil)
	end,
	onDailyEvent = function(player, kind, detail)
		local data = playerData[player]
		if data and data.daily then
			DailyLogic.recordEvent(data.daily, os.time(), kind, detail)
		end
	end,
})

-- ===== Real prop models (treadmill, altar, board, helper stand, lamp posts, stalls) =====
if PropServer then
	propServer = PropServer.init({
		mapAdditions = mapAdditions,
	})
end

-- ===== Per-plot treadmill (TreadmillServer) =====
treadmillServer = TreadmillServer.init({
	playerData = playerData,
	mapAdditions = mapAdditions,
	notify = notify,
	pushState = pushState,
	pushDelta = pushDelta,
	saveData = saveData,
	updateStats = updateStats,
	updateWalkSpeed = updateWalkSpeed,
	getPlotModel = getPlotModel,
	advanceGuide = advanceGuide,
	onDailyEvent = function(player, kind, detail)
		local data = playerData[player]
		if data and data.daily then
			DailyLogic.recordEvent(data.daily, os.time(), kind, detail)
		end
	end,
})

-- ===== Players =====
rebirthHandler = doRebirth
buyHelperHandler = buyHelper
local function onCharacterAdded(player, character)
	-- New character (spawn, respawn or guardian catch): start a fresh anti-teleport track.
	teleportTracks[player] = nil
	local hum = character:WaitForChild("Humanoid", 10)
	if hum then
		updateWalkSpeed(player)
	end
	if hatchServer then
		hatchServer.onCharacterAdded(player)
	end
	if treadmillServer then
		treadmillServer.onCharacterAdded(player)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			releaseCarriedPack(player)
			if hatchServer then
				hatchServer.dropCard(player, false)
			end
		end)
	end
end

local function onPlayerAdded(player)
	createLeaderstats(player)
	local data = loadData(player)
	-- The player may have left while the save was loading: do nothing for a gone player.
	local loadedSession = saveSessions[player]
	if not player.Parent or not loadedSession or loadedSession.released then
		return
	end
	-- 0.68.0 fair play: restore saved summon cooldowns (never the active window) at join.
	summonRuntime[player] = SummonsLogic.runtimeFromSaved(data.summons, workspace:GetServerTimeNow())
	if not data.daily then
		data.daily = DailyLogic.defaultState(0)
	end
	local dailyInfo = DailyLogic.onJoin(data.daily, os.time())
	if dailyInfo.gift > 0 then
		data.coins = GameLogic.addCoins(data.coins, dailyInfo.gift)
		dailyComeback[player] = { amount = dailyInfo.gift, line = dailyInfo.line }
		returnHook[player] = nil
		task.spawn(function()
			saveData(player, { critical = true, reason = "daily_join" })
		end)
	else
		dailyComeback[player] = nil
		-- Reuses the saved profile only; never stacks with the daily welcome-back gift card.
		local hookInfo = ReturnLogic.build(data, dailyInfo.awaySeconds, dailyInfo.gift)
		returnHook[player] = hookInfo
		if hookInfo ~= nil then
			-- saveData stores the daily.lastSeen join time, so the card does not repeat the same day.
			task.spawn(function()
				saveData(player, { critical = true, reason = "return_hook" })
			end)
		end
	end
	assignPlayerPlot(player)
	updateStats(player)
	Funnel.log(player, "join", { firstJoin = data and data.guided ~= true or false })
	-- 0.116.0 First 30 seconds stage 3: fresh saves only, once per session. A player who
	-- dismissed the offer with Later and still has never stolen sees it again next session.
	local returningOffer = data.stealEligible == true
		and data.hasStolen ~= true
		and data.guided == true
		and #(data.units or {}) > 0
	stealOfferSessions[player] = {
		shown = false,
		dismissed = false,
		active = false,
		firstUnitLanded = returningOffer,
		toastShown = returningOffer,
	}
	player:SetAttribute("StealOffer", nil)
	player:SetAttribute("StealHuntActive", nil)
	if returningOffer then
		task.delay(2.0, function()
			if player.Parent and playerData[player] then
				maybeShowStealOffer(player)
			end
		end)
	end
	startGuide(player, false)
	player:GetAttributeChangedSignal(PackCarry.Attribute):Connect(function()
		updateWalkSpeed(player)
	end)
	player:GetAttributeChangedSignal("CarryingCardId"):Connect(function()
		updateWalkSpeed(player)
	end)
	if hatchServer then
		hatchServer.onPlayerAdded(player)
	end
	if treadmillServer then
		treadmillServer.onPlayerAdded(player)
	end
	writeLeaderboardScore(player, data)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Funnel.log(player, "session_end", {})
	-- 0.53.0: a leaving player's summon disappears at once and its guardian is released.
	endSummonFor(player, false)
	releaseCarriedPack(player)
	if hatchServer then
		hatchServer.onPlayerRemoving(player)
	end
	if treadmillServer then
		treadmillServer.onPlayerRemoving(player)
	end
	local session = saveSessions[player]
	local data = playerData[player]
	if data and data.daily then
		DailyLogic.onLeave(data.daily, os.time())
	end
	dailyComeback[player] = nil
	returnHook[player] = nil
	rebirthReadyCued[player] = nil
	zoneChaptersShown[player] = nil
	zoneChapterLast[player] = nil
	rankBannerShown[player] = nil
	local snapshot = nil
	if session then
		session.released = true
		if data and not session.loadFailed then
			snapshot = profileSnapshot(player)
		end
	end
	-- Final score write only when the throttled schedule allows it (never more often than WriteInterval).
	if data then
		writeLeaderboardScore(player, data)
	end
	-- Release the live profile and every per-player table now, so server memory does not grow.
	NetGuard.clearPlayer(player)
	Funnel.clearPlayer(player)
	playerData[player] = nil
	saveSessions[player] = nil
	teleportTracks[player] = nil
	lastGateNotice[player] = nil
	lastGatePassed[player] = nil
	guardianEscaped[player] = nil
	stealOfferSessions[player] = nil
	summonRuntime[player] = nil
	firstPackPending[player] = nil
	clearHelper(player)
	helperRingInside[player] = nil
	if data and data.plot and data.plot > 0 then
		refreshHelperStation(data.plot)
	end
	updatePlotBoards()
	if not session then
		return
	end
	if session.loadFailed then
		warn(
			"[SaveData] Skipped leave save for "
				.. player.Name
				.. " (user "
				.. tostring(player.UserId)
				.. "): the profile did not load."
		)
		return
	end
	if not store or session.localOnly or snapshot == nil then
		return
	end
	pendingWrites += 1
	local leaveUserId = player.UserId
	leaveSaves[leaveUserId] = true
	task.spawn(function()
		-- Wait for an in-flight save, write the final profile, then release the session lock.
		local waited = 0
		while session.saving and waited < 15 do
			task.wait(0.1)
			waited += 0.1
		end
		local ok, err = runSaveAttempts(player, snapshot, session)
		if not ok then
			warn(
				"[SaveData] Leave save failed for "
					.. player.Name
					.. " (user "
					.. tostring(player.UserId)
					.. "): "
					.. tostring(err)
			)
		end
		releaseSessionLock(player, session)
		leaveSaves[leaveUserId] = nil
		pendingWrites -= 1
	end)
end)

-- ===== Income tick (M3) =====
-- Every second, each owned CardData card pays coins: card income * rank multiplier * Shelf bonus.
task.spawn(function()
	while true do
		task.wait(GameConfig.IncomeTickSeconds)
		local now = os.time()
		for player, data in pairs(playerData) do
			if player.Parent then
				if not data.daily then
					data.daily = DailyLogic.defaultState(now)
				end
				local dayChanged = DailyLogic.ensureDay(data.daily, now)
				local inc = GameLogic.incomePerSecond(data)
				if inc > 0 then
					data.coins = GameLogic.addCoins(data.coins, inc)
					local progressed = DailyLogic.recordEvent(data.daily, now, "earn", inc)
					updateStats(player)
					if dayChanged then
						pushState(player)
					elseif progressed then
						pushDelta(player, { coins = data.coins, dailyEarn = data.daily.progress.earn })
					else
						-- Income tick: send one scalar field instead of the whole 20 KB state table.
						pushDelta(player, { coins = data.coins })
					end
					audioCue(player, "coin")
				elseif dayChanged then
					pushState(player)
				end
			end
		end
	end
end)

-- Autosave every SaveLogic.SaveIntervalSeconds (60 s). Non-critical: skipped when the request budget is low.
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
			local snapshot = profileSnapshot(player)
			if not snapshot then
				continue
			end
			pendingWrites += 1
			task.spawn(function()
				local waited = 0
				while session.saving and waited < 10 do
					task.wait(0.1)
					waited += 0.1
				end
				local ok, err = runSaveAttempts(player, snapshot, session)
				if not ok then
					warn(
						"[SaveData] Shutdown save failed for user " .. tostring(player.UserId) .. ": " .. tostring(err)
					)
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
		Funnel.log(player, "session_end", {})
		Funnel.clearPlayer(player)
		playerData[player] = nil
		saveSessions[player] = nil
	end
end

game:BindToClose(function()
	shutdownSave()
end)

setupPedestals()
setupGuardians()
setupPlotClicks()
updatePlotBoards()
updateSocialBoard()
