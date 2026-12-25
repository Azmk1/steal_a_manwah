-- fairplayv74_tests.luau: 0.74.0 (Roblox v66) Fair Play Follow-up.
-- Failing-first tests for the three open items from docs/FAIRPLAY_V68.md:
--   1. server-side anti-teleport check (MovementMath track + GameServer Heartbeat wiring)
--   2. leaderboard ordered-store writes use UpdateAsync with a max merge (SocialLogic)
--   3. cross-server daily reset clock skew guard (DailyLogic)
-- These fail on the 0.73.0 source and pass after apply_fairplayv74.luau.
-- Run from devtools/: lune run tests/fairplayv74_tests.luau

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

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local modules = {}
modules.MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SocialLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SocialLogic.luau", sandbox({}))

local MovementMath = modules.MovementMath
local DailyLogic = modules.DailyLogic
local SocialLogic = modules.SocialLogic

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function countOf(haystack, needle)
	local n = 0
	local at = 1
	while true do
		local hit = string.find(haystack, needle, at, true)
		if not hit then
			break
		end
		n += 1
		at = hit + #needle
	end
	return n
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

-- ===== 1. Anti-teleport (server trusts its own movement track) =====

test("fairplay v74: normal walking, sprint, slide and dodge never snap", function()
	eq(type(MovementMath.newTeleportTrack), "function", "MovementMath.newTeleportTrack exists")
	eq(type(MovementMath.checkTeleport), "function", "MovementMath.checkTeleport exists")
	local track = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local now = 0
	local x = 0
	local dt = 1 / 60
	-- 10 s of sprinting at 24 studs/s plus a 34 studs/s slide burst and one 50-stud dash
	-- in the server-stamped dash window (0.79.0).
	for i = 1, 600 do
		now += dt
		local speed = 24
		local dashActive = false
		if i >= 100 and i < 133 then
			speed = 34 -- slide 0.55 s
		elseif i >= 200 and i < 230 then
			speed = MovementMath.dashSpeedAt((i - 200) * dt) -- dash 50 studs in 0.50 s
			dashActive = true
		end
		x += speed * dt
		eq(
			MovementMath.checkTeleport(track, x, 5, 0, now, dashActive),
			false,
			"legal move accepted at step " .. i
		)
	end
	eq(MovementMath.TeleportMaxSpeed >= MovementMath.SlideSpeed, true, "max speed covers slide speed")
	eq(MovementMath.TeleportMaxSpeed >= MovementMath.sprintSpeed(MovementMath.BaseWalkSpeed), true, "covers sprint")
	eq(MovementMath.TeleportDashMaxSpeed >= MovementMath.dodgeSpeed(), true, "dash cap covers dash")
	check(MovementMath.TeleportMaxSpeed < MovementMath.dodgeSpeed(), "normal cap stays below dash speed")
end)

test("fairplay v74: a teleport step past the budget is rejected and the trusted position stays put", function()
	local track = MovementMath.newTeleportTrack(10, 5, 20, 0)
	local snapped = MovementMath.checkTeleport(track, 130, 5, 20, 1 / 60)
	eq(snapped, true, "120-stud jump in one tick is rejected")
	eq(track.x, 10, "trusted X unchanged")
	eq(track.y, 5, "trusted Y unchanged")
	eq(track.z, 20, "trusted Z unchanged")
	-- A small legal step afterwards is accepted from the old trusted spot.
	eq(MovementMath.checkTeleport(track, 10.3, 5, 20, 2 / 60), false, "legal step after snap is accepted")
	-- A cheater cannot save credit past the lag cap: 3 s idle then a 100-stud jump still snaps.
	local idle = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local t = 0
	for _ = 1, 180 do
		t += 1 / 60
		MovementMath.checkTeleport(idle, 0, 5, 0, t)
	end
	eq(MovementMath.checkTeleport(idle, 100, 5, 0, t + 1 / 60), true, "idle credit is capped")
	local maxJump = MovementMath.TeleportMaxSpeed * MovementMath.TeleportLagCreditSeconds
		+ MovementMath.TeleportSlackStuds
	check(maxJump <= 80, "capped jump budget stays small (" .. tostring(maxJump) .. " studs)")
end)

test("fairplay v74: a laggy phone jump after a 1.2 s freeze is accepted, not snapped", function()
	local track = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local now = 0
	local dt = 1 / 30 -- 30 Hz phone tick
	-- The server ticks while the phone's position updates are delayed for 1.2 s.
	for _ = 1, 36 do
		now += dt
		eq(MovementMath.checkTeleport(track, 0, 5, 0, now), false, "standing still during lag")
	end
	-- Burst arrives: 1.2 s of sprinting (24 studs/s) plus jitter = 30 studs in one server tick.
	eq(MovementMath.checkTeleport(track, 30, 5, 0, now + dt), false, "30-stud lag burst accepted")
	-- A second phone: 1.2 s of slide speed (34 studs/s) = ~40 studs in one server tick.
	local slideTrack = MovementMath.newTeleportTrack(0, 5, 0, 0)
	local slideNow = 0
	for _ = 1, 36 do
		slideNow += dt
		MovementMath.checkTeleport(slideTrack, 0, 5, 0, slideNow)
	end
	eq(MovementMath.checkTeleport(slideTrack, 40, 5, 0, slideNow + dt), false, "40-stud lag burst accepted")
end)

test("fairplay v74: normal jump and fall are accepted, a vertical teleport is rejected", function()
	local track = MovementMath.newTeleportTrack(0, 40, 0, 0)
	local now = 0
	-- Fall 90 studs over 0.8 s (about 112 studs/s at the end; normal Roblox gravity).
	for i = 1, 24 do
		now += 0.8 / 24
		local y = 40 - 90 * (i / 24) ^ 2
		eq(MovementMath.checkTeleport(track, 0, y, 0, now), false, "fall step " .. i)
	end
	eq(MovementMath.checkTeleport(track, 0, 400, 0, now + 1 / 60), true, "300-stud vertical teleport rejected")
	local nanTrack = MovementMath.newTeleportTrack(0, 5, 0, 0)
	eq(MovementMath.checkTeleport(nanTrack, 0 / 0, 5, 0, 1 / 60), true, "NaN position rejected")
	eq(MovementMath.checkTeleport(nanTrack, 0, 5, math.huge, 1 / 60), true, "inf position rejected")
end)

test("fairplay v74: GameServer runs the anti-teleport check and keeps the guardian catch and trails", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	eq(countOf(gs, "MovementMath.checkTeleport(track, pos.X, pos.Y, pos.Z, now, dashActive)"), 1, "heartbeat check")
	eq(countOf(gs, "MovementMath.newTeleportTrack(pos.X, pos.Y, pos.Z, now)"), 1, "track seeded from server root")
	contains(gs, "hrp.CFrame = CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation", "snap back to trusted")
	contains(gs, "hrp.AssemblyLinearVelocity = Vector3.zero", "snap zeroes velocity")
	contains(gs, "local teleportTracks = {}", "track table exists")
	check(countOf(gs, "teleportTracks[player] = nil") >= 3, "track reset on respawn, leave and gate pushback")
	contains(
		gs,
		"MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)",
		"guardian catch distance unchanged"
	)
	contains(gs, "treadmillServer.onCharacterAdded(player)", "treadmill wiring unchanged")
	local trails = readExtracted("ReplicatedStorage.TrailsLogic.luau")
	contains(trails, "function TrailsLogic.equip(", "trails logic unchanged")
end)

-- ===== 2. Leaderboard ordered store uses UpdateAsync with a max merge =====

test("fairplay v74: leaderboard merge keeps the higher score and ignores bad old values", function()
	eq(type(SocialLogic.mergeStoreValue), "function", "SocialLogic.mergeStoreValue exists")
	eq(SocialLogic.mergeStoreValue(5000, 3000), 5000, "lower incoming write keeps the higher old rank")
	eq(SocialLogic.mergeStoreValue(3000, 5000), 5000, "higher incoming write wins")
	eq(SocialLogic.mergeStoreValue(5000, 5000), 5000, "equal keeps the value")
	eq(SocialLogic.mergeStoreValue(nil, 4200), 4200, "nil old takes incoming")
	eq(SocialLogic.mergeStoreValue("bad", 4200), 4200, "text old takes incoming")
	eq(SocialLogic.mergeStoreValue(0 / 0, 4200), 4200, "NaN old takes incoming")
	eq(SocialLogic.mergeStoreValue(5000, -10), 5000, "negative incoming cannot lower the rank")
	eq(SocialLogic.mergeStoreValue(5000, 0 / 0), 5000, "NaN incoming cannot lower the rank")
	eq(SocialLogic.mergeStoreValue(100, 250.9), 250, "store value stays an integer")
end)

test("fairplay v74: two servers writing at once cannot clobber a rank (UpdateAsync merge)", function()
	-- Fake ordered store: UpdateAsync reads the current value, applies the callback and writes it.
	local store = { ["12345"] = 1000 }
	local function serverWrite(incoming)
		local newValue = SocialLogic.mergeStoreValue(store["12345"], incoming)
		store["12345"] = newValue
		return newValue
	end
	-- Server A writes a newer, higher score; server B (stale read 1000) writes an older, lower one.
	eq(serverWrite(SocialLogic.scoreToStore(30)), 3000, "server A writes 30 coins/s")
	eq(serverWrite(SocialLogic.scoreToStore(20)), 3000, "server B cannot lower the rank to 20 coins/s")
	eq(store["12345"], 3000, "stored rank is the higher score")
	eq(SocialLogic.storeToScore(store["12345"]), 30, "board reads back 30 coins/s")
end)

test("fairplay v74: GameServer writes the ordered store with UpdateAsync and never SetAsync", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	eq(countOf(gs, "orderedStore:SetAsync"), 0, "no SetAsync on the ordered store")
	contains(gs, "orderedStore:UpdateAsync(tostring(userId), function(oldValue)", "UpdateAsync write")
	contains(gs, "return SocialLogic.mergeStoreValue(oldValue, value)", "max merge in the callback")
	contains(gs, "for attempt = 1, SocialLogic.MaxAttempts do", "retry loop kept")
	contains(gs, "task.wait(SocialLogic.retryDelay(attempt))", "backoff kept")
end)

-- ===== 3. Daily reset clock skew between servers =====

local DAY = 86400

local function completeAllGoals(raw)
	local goals = DailyLogic.goalsForDay(raw.day)
	for _, goal in ipairs(goals) do
		raw.progress[goal.kind] = goal.target
	end
end

test("fairplay v74: daily day never rolls backward on a server whose clock is behind", function()
	local day = 20000
	local midnight = day * DAY
	-- Server A is 5 s past UTC midnight (day D) and the player claims slot 1 there.
	local raw = DailyLogic.defaultState(midnight + 5)
	completeAllGoals(raw)
	local first = DailyLogic.claimGoal(raw, midnight + 5, 1)
	eq(first.ok, true, "claim on the ahead server")
	eq(raw.day, day, "claimed day is D")
	-- Server B's clock is 5 s behind UTC midnight (day D - 1).
	local lagNow = midnight - 5
	eq(DailyLogic.ensureDay(raw, lagNow), false, "lagging clock does not reset the day")
	eq(raw.day, day, "saved day stays D")
	eq(raw.claimed[1], true, "claimed flag kept")
	-- Re-earning on server B must not unlock a second payout for the same goal.
	DailyLogic.recordEvent(raw, lagNow, "earn", 1000000)
	DailyLogic.recordEvent(raw, lagNow, "hatch", 100)
	local again = DailyLogic.claimGoal(raw, lagNow, 1)
	eq(again.ok, false, "second claim on the lagging server rejected")
	eq(again.reason, "Already claimed.", "rejected as already claimed")
	-- Forward rollover works normally on the next real day.
	eq(DailyLogic.ensureDay(raw, midnight + DAY + 60), true, "next UTC day rolls over")
	eq(raw.day, day + 1, "day advanced to D + 1")
	eq(raw.claimed[1], false, "claimed flags reset on the new day")
end)

test("fairplay v74: a server clock a few seconds ahead cannot start the new day early", function()
	local day = 20000
	local midnight = day * DAY
	local raw = DailyLogic.defaultState(midnight + 60)
	completeAllGoals(raw)
	eq(DailyLogic.claimGoal(raw, midnight + 60, 1).ok, true, "claim on day D")
	-- Server A is 2 s past the next UTC midnight; within ClockSkewSeconds it keeps day D.
	local aheadNow = midnight + DAY + 2
	eq(DailyLogic.ensureDay(raw, aheadNow), false, "early rollover held inside the skew window")
	eq(raw.day, day, "day stays D inside the skew window")
	completeAllGoals(raw)
	eq(DailyLogic.claimGoal(raw, aheadNow, 1).ok, false, "no second claim inside the skew window")
	-- After ClockSkewSeconds the new day starts.
	local settled = midnight + DAY + DailyLogic.ClockSkewSeconds + 1
	eq(DailyLogic.ensureDay(raw, settled), true, "new day starts after the skew window")
	eq(raw.day, day + 1, "day advanced to D + 1")
end)

test("fairplay v74: a saved day far in the future is treated as a bad record, not a lock", function()
	local day = 20000
	local raw = DailyLogic.defaultState(day * DAY)
	raw.day = day + 500
	raw.claimed = { true, true, true }
	local now = day * DAY + 100
	eq(DailyLogic.ensureDay(raw, now), true, "far-future day resets")
	eq(raw.day, day, "day reset to the server day")
	eq(raw.claimed[1], false, "claimed flags cleared")
	eq(raw.claimed[2], false, "claimed flags cleared")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
