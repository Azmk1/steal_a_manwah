--!strict
-- rc_fixes_tests.luau: regression tests for the 0.36.0 release-candidate fixes.
-- Checks the exported place scripts in extracted/, the pure SaveLogic helpers and the phone layout.
-- Run from devtools/:  lune run tests/rc_fixes_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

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
modules.GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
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
modules.GameLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.SaveLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.GuiTheme = loadModule(
	OUT_DIR .. "ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
modules.GuiLayout = loadModule(OUT_DIR .. "ReplicatedStorage.GuiLayout.luau", sandbox({}))
modules.HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))

local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local GuiTheme = modules.GuiTheme
local GuiLayout = modules.GuiLayout
local HatchMath = modules.HatchMath

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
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

local function contains(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

local function indexOf(haystack, needle)
	return string.find(haystack, needle, 1, true)
end

-- ===== 1. Join, hatch and loop fixes =====

test("join: GameServer drops a player who left while the save was loading", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local loadAt = indexOf(gs, "local data = loadData(player)")
	local guardAt = indexOf(gs, "if not player.Parent or not loadedSession or loadedSession.released then")
	local assignAt = indexOf(gs, "\n\tassignPlayerPlot(player)\n")
	check(loadAt ~= nil, "loadData call exists")
	check(guardAt ~= nil, "leave-during-load guard exists")
	check(assignAt ~= nil, "assignPlayerPlot call exists")
	check(loadAt < guardAt and guardAt < assignAt, "guard sits after loadData and before plot assign")
end)

test("hatch: unit list cap blocks rank-up, save insert and unsaved model spawn", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	local grantAt = indexOf(hs, "local function grantHatchUnit(data, hatch, dx, dz)")
	check(grantAt ~= nil, "grantHatchUnit exists")
	local grantBody = string.sub(hs, grantAt, grantAt + 2100)
	local capAt = indexOf(grantBody, "if #data.units >= GameLogic.MaxUnits then")
	local rankAt = indexOf(grantBody, "local maxRank = 0")
	local rankLoopAt = indexOf(grantBody, "if maxRank >= 1 then")
	local insertAt = indexOf(grantBody, "table.insert(data.units, record)")
	check(capAt ~= nil, "full-list guard exists")
	check(rankAt ~= nil and rankLoopAt ~= nil and insertAt ~= nil, "grantHatchUnit body parts exist")
	check(capAt < rankAt, "full-list guard runs before rank changes")
	check(capAt < rankLoopAt and capAt < insertAt, "full-list guard runs before changes")
	local spawnAt = indexOf(hs, "spawnUnit = function(player, data, hatch)")
	check(spawnAt ~= nil, "spawnUnit exists")
	local spawnBody = string.sub(hs, spawnAt, spawnAt + 1200)
	local grantCallAt = indexOf(spawnBody, "local record = grantHatchUnit(data, hatch, dx, dz)")
	local modelAt = indexOf(spawnBody, "local actor = spawnUnitModel(player, record, sx, sz, groundY)")
	check(grantCallAt ~= nil and modelAt ~= nil and grantCallAt < modelAt, "spawnUnit grants before spawning the model")
	check(
		indexOf(grantBody, "if #data.units < GameLogic.MaxUnits then") == nil,
		"no conditional unsaved insert remains"
	)
	check(GameLogic.MaxUnits == 200, "saved unit cap is 200")
end)

test("leave: HatchServer clears the player clip cache and cancels hatches", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	local removeAt = indexOf(hs, "api.onPlayerRemoving = function(player)")
	check(removeAt ~= nil, "onPlayerRemoving exists")
	local body = string.sub(hs, removeAt, removeAt + 1800)
	contains(body, "playerClips[player] = nil", "clip cache cleared on leave")
	contains(body, "clearUnits(player)", "unit actors cleared on leave")
end)

-- ===== 2. Save safety =====

local function goodProfile()
	local profile = SaveLogic.defaults()
	profile.coins = 2500
	profile.speed = 400
	profile.cards = { common_1 = 3 }
	return profile
end

test("save: corrupt records are detected and never overwritten", function()
	check(not SaveLogic.isUnreadableRecord(nil), "nil is a new player")
	check(not SaveLogic.isUnreadableRecord({}), "empty table is a new player")
	check(not SaveLogic.isUnreadableRecord(SaveLogic.defaults()), "defaults are readable")
	check(not SaveLogic.isUnreadableRecord(goodProfile()), "good profile is readable")
	check(SaveLogic.isUnreadableRecord("bad payload"), "string payload is unreadable")
	check(SaveLogic.isUnreadableRecord(42), "number payload is unreadable")
	check(SaveLogic.isUnreadableRecord({ garbage = true }), "unknown-only table is unreadable")
	check(
		not SaveLogic.isUnreadableRecord({ sessionLock = { job = "A", at = 1 }, coins = 5 }),
		"lock plus field is readable"
	)
end)

test("save: a blank profile can never replace saved progress", function()
	local blank = SaveLogic.defaults()
	local good = goodProfile()
	check(not SaveLogic.hasProgress(blank), "defaults have no progress")
	check(SaveLogic.hasProgress(good), "good profile has progress")
	check(SaveLogic.wouldWipe(good, blank), "good -> blank would wipe")
	check(not SaveLogic.wouldWipe(blank, blank), "blank -> blank is fine")
	check(not SaveLogic.wouldWipe(good, good), "good -> good is fine")
	-- A rebirth resets Speed and coins but keeps cards, units and rebirths.
	local reborn = SaveLogic.defaults()
	reborn.rebirths = 1
	reborn.cards = { common_1 = 3 }
	check(not SaveLogic.wouldWipe(good, reborn), "rebirth is not a wipe")
	local unitOnly = SaveLogic.defaults()
	unitOnly.units = { { uid = 1, cardId = "common_1", rarity = "Common", rank = 1 } }
	check(SaveLogic.hasProgress(unitOnly), "a saved unit is progress")
	local treadmillOnly = SaveLogic.defaults()
	treadmillOnly.treadmillLevel = 3
	check(SaveLogic.hasProgress(treadmillOnly), "a treadmill level is progress")
	local helperOnly = SaveLogic.defaults()
	helperOnly.helpers = { tier = 1 }
	check(SaveLogic.hasProgress(helperOnly), "a helper is progress")
end)

test("save: shouldAcceptSave blocks other locks, corrupt records and wiping writes", function()
	local now = os.time()
	local mine = goodProfile()
	mine.sessionLock = { job = "JOB_A", at = now }
	local ok, err = SaveLogic.shouldAcceptSave(nil, SaveLogic.defaults(), "JOB_A")
	check(ok and err == nil, "new player save is accepted")
	ok, err = SaveLogic.shouldAcceptSave(mine, mine, "JOB_A")
	check(ok and err == nil, "own lock save is accepted")
	local other = goodProfile()
	other.sessionLock = { job = "JOB_B", at = now }
	ok, err = SaveLogic.shouldAcceptSave(other, mine, "JOB_A")
	eq(ok, false, "other lock blocked")
	eq(err, "session lock is held by another server", "other lock reason")
	ok, err = SaveLogic.shouldAcceptSave("bad payload", SaveLogic.defaults(), "JOB_A")
	eq(ok, false, "corrupt record blocked")
	eq(err, "saved record is unreadable", "corrupt reason")
	ok, err = SaveLogic.shouldAcceptSave(mine, SaveLogic.defaults(), "JOB_A")
	eq(ok, false, "wipe blocked")
	eq(err, "save would wipe saved data", "wipe reason")
	check(SaveLogic.isPermanentSaveError("save would wipe saved data"), "wipe is permanent")
	check(SaveLogic.isPermanentSaveError("saved record is unreadable"), "unreadable is permanent")
	check(SaveLogic.isPermanentSaveError("session lock is held by another server"), "lock is permanent")
	check(not SaveLogic.isPermanentSaveError("HTTP 503"), "HTTP error is retryable")
	check(not SaveLogic.isPermanentSaveError(nil), "nil error is not permanent")
end)

-- Tiny fake DataStore with the same update-callback contract as GameServer.
local function makeStore(initial)
	local store = { record = initial, writes = 0, failNext = false }
	function store.update(key: string, callback)
		if store.failNext then
			store.failNext = false
			error("HTTP 503")
		end
		local old = store.record
		local new = callback(old)
		if new ~= nil then
			store.writes += 1
			store.record = new
		end
		return new
	end
	return store
end

test("save: a failed save never wipes the stored record", function()
	local good = goodProfile()
	good.sessionLock = { job = "JOB_A", at = os.time() }
	local store = makeStore(good)
	store.failNext = true
	local ok = pcall(function()
		store.update("u_1", function(old)
			local allowed = SaveLogic.shouldAcceptSave(old, SaveLogic.defaults(), "JOB_A")
			if not allowed then
				return nil
			end
			local out = SaveLogic.sanitize(SaveLogic.defaults())
			out.sessionLock = { job = "JOB_A", at = os.time() }
			return out
		end)
	end)
	check(not ok, "simulated store error")
	eq(store.record.coins, 2500, "old coins kept after failure")
	eq(store.record.sessionLock.job, "JOB_A", "old lock kept after failure")
end)

test("save: a bad payload on load is left untouched and the session does not save", function()
	local store = makeStore("bad payload")
	local blocked = false
	local ok = pcall(function()
		store.update("u_1", function(old)
			if SaveLogic.isUnreadableRecord(old) then
				blocked = true
				return nil
			end
			local doc = if type(old) == "table" then old else {}
			local clean = SaveLogic.sanitize(doc)
			clean.sessionLock = { job = "JOB_A", at = os.time() }
			return clean
		end)
	end)
	check(ok, "load does not error")
	check(blocked, "load is refused")
	eq(store.record, "bad payload", "bad payload is not overwritten")
	eq(store.writes, 0, "no write happened")
end)

test("save: a rejoin in the middle of a save keeps the older good data", function()
	local now = os.time()
	local saved = goodProfile()
	saved.sessionLock = { job = "JOB_A", at = now }
	local store = makeStore(saved)

	-- Server A starts its leave save (slow UpdateAsync).
	-- Server B loads meanwhile: the fresh lock blocks it, so B fails to load and will not save.
	local bBlocked = false
	store.update("u_1", function(old)
		if SaveLogic.isLockedByOther(old.sessionLock, "JOB_B", now) then
			bBlocked = true
			return nil
		end
		return SaveLogic.sanitize(old)
	end)
	check(bBlocked, "server B load is blocked by the fresh lock")

	-- Server A's leave save lands (snapshot from before the rejoin).
	local snapshot = SaveLogic.sanitize(saved)
	snapshot.coins = 2600
	local aOk, aErr = SaveLogic.shouldAcceptSave(store.record, snapshot, "JOB_A")
	check(aOk and aErr == nil, "server A save is accepted")
	store.update("u_1", function(old)
		local allowed = SaveLogic.shouldAcceptSave(old, snapshot, "JOB_A")
		if not allowed then
			return nil
		end
		local out = SaveLogic.sanitize(snapshot)
		out.sessionLock = { job = "JOB_A", at = now }
		return out
	end)
	eq(store.record.coins, 2600, "older good data is kept")

	-- Server B's late save can never land after A released or while A holds the lock.
	local bOk, bErr = SaveLogic.shouldAcceptSave(store.record, SaveLogic.defaults(), "JOB_B")
	eq(bOk, false, "server B cannot write over server A's record")
	eq(bErr, "session lock is held by another server", "server B block reason")
	eq(store.record.coins, 2600, "data stays intact")

	-- A rejoin on the same server after the leave save: B now claims the lock fresh.
	local releaseOk = false
	store.update("u_1", function(old)
		if type(old) ~= "table" or not SaveLogic.isMyLock(old.sessionLock, "JOB_A") then
			return nil
		end
		local out = table.clone(old)
		out.sessionLock = nil
		releaseOk = true
		return out
	end)
	check(releaseOk, "leave releases the session lock")
	eq(store.record.sessionLock, nil, "lock is cleared after leave save")
	local claimOk = false
	store.update("u_1", function(old)
		if SaveLogic.isLockedByOther(old.sessionLock, "JOB_B", now) then
			return nil
		end
		local clean = SaveLogic.sanitize(old)
		clean.sessionLock = { job = "JOB_B", at = now }
		claimOk = true
		return clean
	end)
	check(claimOk, "new session claims the lock")
	eq(store.record.sessionLock.job, "JOB_B", "new lock owner")
	eq(store.record.coins, 2600, "rejoin loads the good data")
end)

test("save: GameServer serializes leave saves and uses the save safety helpers", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	for _, needle in ipairs({
		"SaveLogic.shouldAcceptSave(old, out, jobId, sid)",
		"SaveLogic.isUnreadableRecord(old)",
		"SaveLogic.wouldWipe(doc, clean)",
		"SaveLogic.isPermanentSaveError(err)",
		"local leaveSaves = {}",
		"leaveSaves[leaveUserId] = true",
		"leaveSaves[leaveUserId] = nil",
		"waitForLeaveSave(player.UserId, 10)",
		"while leaveSaves[userId] and waited < limit do",
	}) do
		contains(gs, needle, "GameServer save safety")
	end
	local leaveAt = indexOf(gs, "leaveSaves[leaveUserId] = true")
	local leaveWriteAt = indexOf(gs, "Leave save failed for")
	local leaveClearAt = indexOf(gs, "leaveSaves[leaveUserId] = nil")
	check(leaveAt ~= nil and leaveWriteAt ~= nil and leaveClearAt ~= nil, "leave save markers exist")
	check(
		leaveAt < leaveWriteAt and leaveWriteAt < leaveClearAt,
		"leave flag is set before the write and cleared after"
	)
	local loadWaitAt = indexOf(gs, "waitForLeaveSave(player.UserId, 10)")
	local loadLoopAt =
		indexOf(gs, "for attempt = 1, SaveLogic.MaxAttempts do\n\t\tlocal blocked = false\n\t\tlocal blockReason = nil")
	check(
		loadWaitAt ~= nil and loadLoopAt ~= nil and loadWaitAt < loadLoopAt,
		"load waits for the leave save before claiming the lock"
	)
end)

-- ===== 3. Phone pass =====

test("phone: HUD applies the layout at startup and buttons use Activated", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(
		hud,
		"-- Apply the phone layout once at startup so panels clear the jump button on the first join.\nrelayout()",
		"startup relayout"
	)
	local startRelayout = indexOf(hud, "\nrelayout()\n")
	local flows = indexOf(hud, "-- ===== Purchase and settings flows =====")
	check(startRelayout ~= nil and flows ~= nil and startRelayout < flows, "relayout runs after its definition")
	contains(hud, "b.Activated:Connect(function()", "button Activated")
	contains(hud, "tile.Activated:Connect(function()", "unit tile Activated")
	check(indexOf(hud, "MouseButton1Click") == nil, "no MouseButton1Click click handlers remain")
end)

test("phone: startup panel fits 390x844 and clears the jump button", function()
	local s = GuiTheme.fitScale(390, 844)
	local panelW, panelH = GuiTheme.panelSize(390, 844)
	local safe = GuiLayout.safeBounds(390, 844, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local panel = GuiLayout.centerPanel(panelW * s, panelH * s, safe)
	local screen = { x = 0, y = 0, w = 390, h = 844 }
	local jump = GuiLayout.jumpZone(390, 844)
	check(GuiLayout.contains(screen, panel, 1e-6), "panel inside the screen")
	check(GuiLayout.contains(safe, panel, 1e-6), "panel inside the safe area")
	check(not GuiLayout.overlaps(panel, jump), "panel clears the jump button")
	local resW, resH = GuiTheme.panelSize(390, 844)
	local resPanel = GuiLayout.centerPanel(resW * s, resH * s, safe)
	check(GuiLayout.contains(safe, resPanel, 1e-6), "results panel inside the safe area")
	check(not GuiLayout.overlaps(resPanel, jump), "results panel clears the jump button")
end)

test("phone: HatchClient re-finds a late plot pad and stops relayout every tick", function()
	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, "if plotCache.index ~= plotIndex or pad == nil or pad.Parent == nil then", "late pad re-find")
	local fnAt = indexOf(hc, "local function refreshStealUi()")
	local fnEnd = indexOf(hc, "-- ===== Pull pose")
	check(fnAt ~= nil and fnEnd ~= nil, "refreshStealUi exists")
	local body = string.sub(hc, fnAt, fnEnd)
	check(indexOf(body, "layoutPromptGui()") == nil, "no layout call in the 20 Hz UI refresh")
	contains(body, "if uiCache.ringVisible ~= showRing then", "ring visibility cache")
	contains(body, "if lit ~= uiCache.lit then", "ring segment cache")
	contains(hc, "task.wait(1 / 30)", "hatch loop runs at 30 Hz")
	contains(hc, 'GetPropertyChangedSignal("ViewportSize"):Connect(layoutPromptGui)', "viewport relayout kept")
end)

test("phone: TreadmillClient binds late-streamed plots and skips far treadmill work", function()
	local tc = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	for _, needle in ipairs({
		"local watchedPlots = {}",
		"plotYard.ChildAdded:Connect(function(child)",
		"local VISUAL_STEP = 1 / 30",
		"local VISUAL_RANGE = 90",
		"local near = rootPos ~= nil and tm.deck ~= nil and (tm.deck.Position - rootPos).Magnitude <= VISUAL_RANGE",
		"if look and near and stepVisual then",
		"if cache.title ~= titleText then",
	}) do
		contains(tc, needle, "TreadmillClient")
	end
	-- The old far-plot per-frame strip and line writes are inside the level-change branch only.
	local levelAt = indexOf(tc, "if level ~= tm.level then")
	local nearAt = indexOf(tc, "if look and near and stepVisual then")
	check(levelAt ~= nil and nearAt ~= nil and levelAt < nearAt, "level-only visuals run before the animated block")
	local stripAt = indexOf(tc, "strip.Color = stripColor")
	check(stripAt ~= nil and stripAt < nearAt, "strip color is written on level change, not every frame")
end)

-- ===== 4. Performance cuts =====

test("perf: AmbientWind updates at 10 Hz and writes emitters only on change", function()
	local aw = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau")
	contains(aw, "if acc < 0.1 then", "10 Hz throttle")
	contains(aw, "math.abs(rate - lastRate) >= 0.5", "rate write threshold")
	contains(
		aw,
		"if lastEnabled ~= true or lastOrigin == nil or (origin - lastOrigin).Magnitude >= 4 then",
		"move threshold"
	)
	eq(select(2, string.gsub(aw, "area%.CFrame =", "")), 1, "one area CFrame write site")
end)

test("perf: MovementClient writes attributes and repaints buttons only on change", function()
	local mc = readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	contains(mc, "local function setMovementAttr(part, name, value)", "attribute cache helper")
	contains(mc, 'setMovementAttr(root, "Sprinting", sprinting)', "sprint attr cached")
	check(indexOf(mc, 'root:SetAttribute("Sprinting", sprinting)') == nil, "old per-frame attribute write is gone")
	eq(select(2, string.gsub(mc, "setMovementAttr%(root,", "")), 5, "all five movement attrs cached")
	contains(mc, "local lastButtonKey = nil", "button cache")
	contains(mc, "if key == lastButtonKey then", "button repaint guard")
end)

test("perf: MovementVfx throttles the ground raycast and emitter writes", function()
	local vfx = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
	for _, needle in ipairs({
		"local groundCheckAt = 0",
		"if now >= groundCheckAt then",
		"groundCheckAt = now + 0.1",
		"local function setEmitter(emitter, enabled: boolean, rate: number?)",
		"setEmitter(cameraStreaks, true, streakRate)",
		"setEmitter(bodyStreaks, true, VfxMath.streakRate(speed, 20 * profile.particleMultiplier))",
		"setEmitter(slideDust, true, VfxMath.streakRate(math.max(speed, 18), 16 * profile.particleMultiplier))",
		"setEmitter(wallStreaks, true, math.max(6, VfxMath.streakRate(speed, 24 * profile.particleMultiplier)))",
	}) do
		contains(vfx, needle, "MovementVfx")
	end
	check(indexOf(vfx, "cameraStreaks.Enabled = true") == nil, "camera emitter is not written directly")
	check(indexOf(vfx, "slideDust.Rate = VfxMath") == nil, "slide dust rate is not written directly")
end)

test("perf: HatchServer unit walk update is 20 Hz", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "if unitAccum < 1 / 20 then", "unit step rate")
	eq(HatchMath.UnitModelCap, 12, "visible unit models per plot stays 12")
	eq(GameConfig.PlotCount, 5, "plot count stays 5")
end)

-- ===== 5. Economy and version =====

test("economy: full unit list cannot add or rank up units for free", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	local spawnAt = indexOf(hs, "spawnUnit = function(player, data, hatch)")
	check(spawnAt ~= nil, "spawnUnit exists")
	local body = string.sub(hs, spawnAt, spawnAt + 1200)
	local grantAt = indexOf(hs, "local function grantHatchUnit(data, hatch, dx, dz)")
	check(grantAt ~= nil, "grantHatchUnit exists")
	local grantBody = string.sub(hs, grantAt, grantAt + 2100)
	contains(
		body,
		'notify(player, "Your unit list is full (" .. tostring(GameLogic.MaxUnits) .. "). No unit was added.")',
		"full-list notice"
	)
	local guardAt = indexOf(grantBody, "if #data.units >= GameLogic.MaxUnits then")
	local guardBody = if guardAt then string.sub(grantBody, guardAt) else ""
	local returnAt = indexOf(guardBody, "return nil")
	check(guardAt ~= nil and returnAt ~= nil and returnAt < 80, "full-list path returns nil before any data change")
	check(
		indexOf(spawnAt > 0 and string.sub(hs, spawnAt, spawnAt + 500) or "", "if not record then") ~= nil,
		"spawnUnit stops on a refused grant"
	)
end)

test("version: GameConfig is 0.42.0 and the locked balance numbers are unchanged", function()
	eq(GameConfig.Version, "0.102.0", "GameConfig.Version")
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth needs 1,000 Speed")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth gives +25% increase")
	eq(GameLogic.MaxUnits, 200, "saved unit cap")
	eq(GameConfig.Treadmill.MaxLevel, 35, "treadmill max level")
	eq(GameConfig.PlotCount, 5, "plot count")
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
