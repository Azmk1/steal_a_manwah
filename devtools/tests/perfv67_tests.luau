--!strict
-- perfv67_tests.luau: 0.67.0 (Phone Performance Recheck v59, Roblox v60).
-- Tests the two server loop cuts (TreadmillServer training attributes, GameServer helper bob)
-- and the per-frame hook total. Failing-first: on the 0.65.0 place these tests fail
-- (Heartbeat hooks present, 360 attribute writes/s); after apply_perfv67 they pass.
-- Run from devtools/:  lune run tests/perfv67_tests.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"
local sandbox = setmetatable({}, { __index = BASE })

local function readExtracted(name: string): string
	return fs.readFile(OUT_DIR .. name)
end

local function loadModule(path: string, env: any?): any
	local chunk = loadstring(fs.readFile(path), "@" .. path)
	if not chunk then
		error("compile failed: " .. path)
	end
	setfenv(chunk, env or sandbox)
	return chunk()
end

local LoopScanner = loadModule("perf/LoopScanner.luau", sandbox)

local passed, failed = 0, 0
local failures = {}

local function check(cond: any, msg: string?)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function contains(haystack: string, needle: string, label: string)
	if string.find(haystack, needle, 1, true) == nil then
		error(label .. ": missing " .. needle, 2)
	end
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

local GATED = {
	["StarterGui.Hud.HudClient.luau"] = true,
	["StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau"] = true,
	["ReplicatedStorage.FeelController.luau"] = true,
}

local function perFrameHooks(): (number, number, number)
	local total, unconditional, heartbeat = 0, 0, 0
	for _, name in ipairs(fs.readDir(OUT_DIR)) do
		if string.sub(name, -5) == ".luau" then
			local scan = LoopScanner.scan(readExtracted(name), name)
			for _, h in ipairs(scan) do
				if h.kind ~= "Loop" then
					total += 1
					if not GATED[name] then
						unconditional += 1
					end
					if h.kind == "Heartbeat" then
						heartbeat += 1
					end
				end
			end
		end
	end
	return total, unconditional, heartbeat
end

test("TreadmillServer: no per-frame Heartbeat, 20 Hz timer, 10 Hz attribute sync", function()
	local src = readExtracted("ServerScriptService.TreadmillServer.luau")
	local scan = LoopScanner.scan(src, "TreadmillServer")
	eq(LoopScanner.countHooks(scan).Heartbeat, 0, "TreadmillServer Heartbeat hooks")
	check(string.find(src, "RunService.Heartbeat:Connect", 1, true) == nil, "no Heartbeat connect")
	contains(src, "LOOP_HZ = 20", "20 Hz loop")
	contains(src, "ATTR_HZ = 10", "10 Hz attribute sync")
	contains(src, "task.wait(LOOP_STEP)", "timer loop")
	contains(src, "if session.attrAccum >= ATTR_STEP then", "attribute sync gate")
	contains(src, "GameConfig.Treadmill.TrainSeconds", "train time still from GameConfig")
	contains(src, "pushDelta(player, { speed = data.speed, bestSpeed = data.bestSpeed })", "speed delta push kept with bestSpeed")
end)

test("TreadmillServer: 6 attributes/frame (360/s) cut to 2 attributes/sync (20/s)", function()
	local src = readExtracted("ServerScriptService.TreadmillServer.luau")
	local syncBlock = string.match(src, "%-%- training%-sync%-start(.-)%-%- training%-sync%-end")
	check(syncBlock ~= nil, "training-sync block present")
	local perSync = 0
	for _ in string.gmatch(syncBlock, ":SetAttribute%(") do
		perSync += 1
	end
	eq(perSync, 2, "attributes per sync (TrainProgress + TreadmillProgress)")
	contains(syncBlock, 'treadmill:SetAttribute("TrainProgress"', "treadmill progress")
	contains(syncBlock, 'player:SetAttribute("TreadmillProgress"', "player progress")
	for _, static in ipairs({ '"TrainerUserId"', '"Training"', '"TreadmillTraining"', '"TrainRate"' }) do
		check(string.find(syncBlock, static, 1, true) == nil, "static attribute " .. static .. " not in the sync block")
	end
	local tickHz = tonumber(string.match(src, "LOOP_HZ = (%d+)") or "0") or 0
	local attrHz = tonumber(string.match(src, "ATTR_HZ = (%d+)") or "0") or 0
	eq(tickHz, 20, "loop tick Hz")
	eq(attrHz, 10, "attribute sync Hz")
	check(tickHz % attrHz == 0, "sync divides the loop tick")
	local writesPerSecond = perSync * attrHz
	eq(writesPerSecond, 20, "attribute writes per second per training player")
	check(writesPerSecond <= 30, "under the 30 writes/s budget cap (old loop: 6 x 60 = 360)")
	-- Static fields are still set when training starts and cleared by clearTrainState.
	contains(src, 'treadmill:SetAttribute("TrainerUserId", player.UserId)', "trainer set on start")
	contains(src, 'player:SetAttribute("TreadmillTraining", true)', "player flag set on start")
	contains(src, 'player:SetAttribute("TreadmillTraining", nil)', "player flag cleared")
	-- TrainRate refreshes on Speed gain (outside the sync block), so the bar rate stays right.
	local rateOnGain = string.find(src, 'notify(player, "+" .. gained .. " Speed")', 1, true)
	check(rateOnGain ~= nil, "gain notify present")
	local rateSet =
		string.find(src, 'treadmill:SetAttribute("TrainRate", GameLogic.speedPerSecond(data))', rateOnGain, true)
	check(rateSet ~= nil, "TrainRate refreshed after a gain")
end)

test("GameServer: helper bob on a 20 Hz timer, ring check at 10 Hz, guardian Heartbeat kept", function()
	local src = readExtracted("ServerScriptService.GameServer.luau")
	local scan = LoopScanner.scan(src, "GameServer")
	eq(LoopScanner.countHooks(scan).Heartbeat, 1, "GameServer Heartbeat hooks (guardian only)")
	contains(src, "-- helper-bob-timer", "timer marker")
	contains(src, "HELPER_HZ = 20", "20 Hz helper loop")
	contains(src, "task.wait(1 / HELPER_HZ)", "helper timer wait")
	local helperStart = string.find(src, "local HELPER_HZ = 20", 1, true)
	local helperBlock = string.sub(src, helperStart, #src)
	local nextHeartbeat = string.find(helperBlock, "RunService.Heartbeat:Connect", 1, true)
	if nextHeartbeat then
		helperBlock = string.sub(helperBlock, 1, nextHeartbeat)
	end
	check(string.find(helperBlock, "RunService.Heartbeat:Connect", 1, true) == nil, "helper loop is not a Heartbeat")
	contains(helperBlock, "model:PivotTo(CFrame.lookAt(pos, pos + dir.Unit))", "helper turn kept")
	contains(helperBlock, "math.sin(t * 2.2) * 0.45", "robot fallback bob kept")
	contains(helperBlock, "helperRingNextCheck = t + 0.1", "ring check stays at 10 Hz")
	contains(helperBlock, "buyHelper(player, nextTier)", "ring buy kept")
	contains(src, "guardianFolder", "guardian folder still in script")
end)

test("per-frame hooks: 7 -> 5 unconditional, Heartbeat 9 -> 7, gated hooks untouched", function()
	local total, unconditional, heartbeat = perFrameHooks()
	-- 0.122.0: the carrying countdown adds one gated Heartbeat (only runs while CarryingCardId is
	-- set and reads at most 10 times a second), so total 10 -> 11 and Heartbeat 7 -> 8.
	eq(total, 11, "RunService per-frame hooks total")
	eq(unconditional, 5, "unconditional per-frame hooks")
	eq(heartbeat, 8, "Heartbeat hooks total")
	-- Gated hooks stay: HUD FPS sampler + UNITS spin + 0.122.0 carrying countdown, FirstHelp guide
	-- loop, FeelController loop + shake.
	local hud = LoopScanner.scan(readExtracted("StarterGui.Hud.HudClient.luau"), "HudClient")
	eq(LoopScanner.countHooks(hud).Heartbeat, 3, "HudClient gated Heartbeats")
	local feel = LoopScanner.scan(readExtracted("ReplicatedStorage.FeelController.luau"), "FeelController")
	eq(LoopScanner.countHooks(feel).RenderStep, 2, "FeelController gated render hooks")
	check(
		LoopScanner.countHooks(
			LoopScanner.scan(
				readExtracted("StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau"),
				"FirstHelpClient"
			)
		).Heartbeat == 1,
		"FirstHelpClient gated Heartbeat"
	)
	-- The remaining unconditional hooks are: MovementClient (2), MovementVfx, GameServer guardian, HatchServer.
	check(
		LoopScanner.countHooks(
			LoopScanner.scan(readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau"), "MovementClient")
		).runService == 2,
		"MovementClient hook pair kept"
	)
end)

test("Slow Mode intact and gameplay numbers unchanged", function()
	local gc = readExtracted("ReplicatedStorage.GameConfig.luau")
	contains(gc, "TrainSeconds = 3", "hatch/train timing unchanged")
	contains(gc, 'GameConfig.Version = "0.124.0"', "version")
	local slow = readExtracted("StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
	contains(slow, "disabledEmitters", "Slow Mode still disables emitters")
	contains(
		readExtracted("ReplicatedStorage.UnitPreviewLogic.luau"),
		"SLOW_LIVE_CAP = 0",
		"Slow Mode still hides previews"
	)
	contains(gc, "Speed = ", "Speed table kept")
	local perf = readExtracted("ReplicatedStorage.PerfLogic.luau")
	check(string.find(perf, "perFrameScripts = 5", 1, true) ~= nil, "PerfLogic perFrameScripts budget 5")
end)

test("Place1.rbxl carries the 0.121.0 scripts (place changed, not only extracted)", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local rp = place:FindFirstChild("ReplicatedStorage")
	local ss = place:FindFirstChild("ServerScriptService")
	check(rp ~= nil and ss ~= nil, "services exist")
	local gc = rp:FindFirstChild("GameConfig")
	local treadmill = ss:FindFirstChild("TreadmillServer")
	local gs = ss:FindFirstChild("GameServer")
	check(gc ~= nil and treadmill ~= nil and gs ~= nil, "target scripts exist")
	check(string.find(gc.Source, 'GameConfig.Version = "0.124.0"', 1, true) ~= nil, "place GameConfig 0.121.0")
	check(string.find(treadmill.Source, "LOOP_HZ = 20", 1, true) ~= nil, "place TreadmillServer timer")
	check(
		string.find(treadmill.Source, "RunService.Heartbeat:Connect", 1, true) == nil,
		"place TreadmillServer no Heartbeat"
	)
	check(string.find(gs.Source, "HELPER_HZ = 20", 1, true) ~= nil, "place GameServer helper timer")
	eq(ss:GetAttribute("PerfV67Applied"), "0.67.0", "apply marker")
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, item in ipairs(failures) do
		print("  FAILED: " .. item)
	end
	process.exit(1)
end
