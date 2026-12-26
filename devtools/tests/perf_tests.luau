-- perf_tests.luau: table-driven tests for the performance-audit helpers in devtools/perf/.
-- Loads the pure helpers in a sandbox and scans the exported scripts in extracted/, so the
-- tests check the real place scripts without Roblox Studio.
-- Run from devtools/:  lune run tests/perf_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"
local PERF_DIR = "perf/"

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

local PartBudget = loadModule(PERF_DIR .. "PartBudget.luau", sandbox({}))
local RemoteFrequency = loadModule(PERF_DIR .. "RemoteFrequency.luau", sandbox({}))
local LoopScanner = loadModule(PERF_DIR .. "LoopScanner.luau", sandbox({}))
local ChurnCheck = loadModule(PERF_DIR .. "ChurnCheck.luau", sandbox({}))
local JoinBudget = loadModule(PERF_DIR .. "JoinBudget.luau", sandbox({}))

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

local function extractedFiles()
	local names = {}
	for _, name in ipairs(fs.readDir(OUT_DIR)) do
		if string.sub(name, -5) == ".luau" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

local function findHook(findings, kind, line)
	for _, item in ipairs(findings) do
		if item.kind == kind and (line == nil or item.line == line) then
			return item
		end
	end
	return nil
end

local function metricList(result)
	local list = {}
	for _, breach in ipairs(result.breaches) do
		table.insert(list, breach.metric)
	end
	table.sort(list)
	return table.concat(list, ",")
end

local function flagList(result)
	local list = {}
	for _, flag in ipairs(result.flags) do
		table.insert(list, flag.metric)
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- ===== PartBudget: report parsing =====
local FIXTURE_REPORT = [[
PLACE REPORT (read-only)
File    : Place1.rbxl
Size    : 4,437,243 bytes (4.23 MB)
Objects : 70,844 instances (all descendants)

=== PARTS ===
Total base parts: 18,600
  Part              12,500
  MeshPart           3,703
  UnionOperation     2,099
  WedgePart            268
  Seat                  16
  CornerWedgePart       13
  SpawnLocation          1

=== SCRIPTS ===
Total scripts: 854
  Script          539 scripts    28,168 lines     788,037 chars
  LocalScript     109 scripts    17,392 lines     541,452 chars
  ModuleScript    206 scripts    53,261 lines   2,067,633 chars
  TOTAL           854 scripts    98,821 lines   3,397,122 chars
Largest scripts:
  ModuleScript  3805 lines  ServerStorage.LegacyTemplate.ServerStorage.Modules.Things

=== GUI ===
ScreenGuis      : 29
GUI objects     : 884 (Frame, TextLabel, ImageLabel, buttons, boxes, scrolling frames...)

=== REMOTES ===
RemoteEvents    : 129
RemoteFunctions : 12
RemoteFunctions:
  ReplicatedStorage.Remotes.GetState
]]

test("PartBudget parses the inspect_place.py report format", function()
	local parsed = PartBudget.parseReport(FIXTURE_REPORT)
	eq(parsed.objects, 70844, "objects")
	eq(parsed.bytes, 4437243, "bytes")
	eq(parsed.totalParts, 18600, "total parts")
	eq(parsed.parts.Part, 12500, "Part")
	eq(parsed.parts.MeshPart, 3703, "MeshPart")
	eq(parsed.parts.UnionOperation, 2099, "UnionOperation")
	eq(parsed.parts.SpawnLocation, 1, "SpawnLocation")
	eq(parsed.totalScripts, 854, "total scripts")
	eq(parsed.scripts.ModuleScript.count, 206, "ModuleScript count")
	eq(parsed.scripts.ModuleScript.lines, 53261, "ModuleScript lines")
	eq(parsed.scripts.Script.chars, 788037, "Script chars")
	eq(parsed.totalScriptLines, 98821, "total script lines")
	eq(parsed.totalScriptChars, 3397122, "total script chars")
	eq(parsed.remoteEvents, 129, "remote events")
	eq(parsed.remoteFunctions, 12, "remote functions")
	eq(parsed.screenGuis, 29, "screen guis")
	eq(parsed.guiObjects, 884, "gui objects")
end)

test("PartBudget parser headers still match inspect_place.py", function()
	local src = fs.readFile("inspect_place.py")
	for _, needle in ipairs({
		"Objects",
		"Size",
		"Total base parts:",
		"Total scripts:",
		"TOTAL",
		"ScreenGuis",
		"GUI objects",
		"RemoteEvents",
		"RemoteFunctions",
	}) do
		check(string.find(src, needle, 1, true) ~= nil, "inspect_place.py no longer prints: " .. needle)
	end
end)

-- ===== PartBudget: budget checks =====
-- Scene stats measured in the audit (Workspace only; ServerStorage is a separate, dormant cost).
local MEASURED_SCENE = {
	renderedParts = 2417,
	triangleLoad = 908367, -- 60 units x average 13,648 + 6 guardians x average 14,917
	shadowCasters = 945,
	touchParts = 404,
	queryParts = 410,
	invisibleShadowCasters = 49,
	decals = 0,
	maxTextureSize = 720,
	unions = 0,
	meshPartsInWorkspace = 0,
	legacyParts = 16183,
}

test("PartBudget flags the measured Workspace breaches", function()
	local result = PartBudget.check(MEASURED_SCENE)
	check(result.ok == false, "should have breaches")
	eq(result.checked, 11, "checked metrics")
	eq(metricList(result), "invisibleShadowCasters,legacyParts,shadowCasters,touchParts", "breach metrics")
	local byMetric = {}
	for _, breach in ipairs(result.breaches) do
		byMetric[breach.metric] = breach
	end
	eq(byMetric.shadowCasters.value, 945, "shadow value")
	eq(byMetric.shadowCasters.over, 445, "shadow over")
	eq(byMetric.touchParts.over, 354, "touch over")
	eq(byMetric.invisibleShadowCasters.value, 49, "invisible shadow value")
	eq(byMetric.legacyParts.value, 16183, "legacy parts value")
end)

test("PartBudget keeps the average triangle load under budget and flags the worst case", function()
	local average = PartBudget.check({ triangleLoad = 908367 })
	eq(metricList(average), "", "average case")
	local worst = PartBudget.check({ triangleLoad = 1127712 }) -- 60 x 17,084 + 6 x 17,112
	eq(metricList(worst), "triangleLoad", "worst case")
	eq(worst.breaches[1].over, 127712, "worst-case overage")
end)

test("PartBudget accepts a clean scene and custom budgets", function()
	local clean = PartBudget.check({ renderedParts = 2000, triangleLoad = 500000, shadowCasters = 300, touchParts = 0 })
	check(clean.ok == true, "clean scene")
	eq(clean.checked, 4, "only supplied metrics are checked")
	eq(#clean.breaches, 0, "no breaches")
	local strict = PartBudget.check({ renderedParts = 2000 }, { renderedParts = 1000 })
	eq(metricList(strict), "renderedParts", "custom budget")
	eq(strict.breaches[1].budget, 1000, "custom limit")
end)

-- ===== RemoteFrequency =====
test("RemoteFrequency state size matches the measured maxed JSON", function()
	eq(RemoteFrequency.stateBytes(200, 55), 20802, "maxed profile JSON bytes")
	eq(RemoteFrequency.stateBytes(0, 0), 637, "empty profile bytes")
	eq(RemoteFrequency.stateBytes(0, 55) - RemoteFrequency.stateBytes(0, 0), 55 * 43, "cards term")
	eq(RemoteFrequency.stateBytes(200, 0) - RemoteFrequency.stateBytes(0, 0), 200 * 89, "units term")
end)

test("RemoteFrequency passes a delta plan at 1 Hz and 10 Hz training attributes", function()
	local entries = {
		{ name = "StateChanged (delta)", kind = "server", rateHz = 1, bytes = 80 },
		{ name = "AudioCue.coin", kind = "server", rateHz = 1, bytes = 120 },
		{ name = "StealCard", kind = "client", rateHz = 0.5, bytes = 20 },
		{ name = "TrainProgress", kind = "attribute", rateHz = 10 },
	}
	local result = RemoteFrequency.check(entries)
	check(result.ok == true, "delta plan should pass: " .. flagList(result))
	eq(result.totalBytesPerSecond, 80 + 120 + 10 + 240, "bytes per second")
	eq(#result.rows, 4, "row count")
	eq(result.rows[4].bytes, 24, "attribute default bytes")
end)

test("RemoteFrequency flags the full state push at 1 Hz and at 4 Hz", function()
	local once = RemoteFrequency.check({
		{ name = "StateChanged", kind = "server", rateHz = 1, bytes = RemoteFrequency.stateBytes(200, 55) },
		{ name = "AudioCue.coin", kind = "server", rateHz = 1, bytes = 120 },
	})
	check(once.ok == false, "1 Hz full state should fail")
	eq(flagList(once), "bytesPerSecond,fullStateBytes", "1 Hz flags")
	eq(once.totalBytesPerSecond, 20922, "1 Hz total")

	local training = RemoteFrequency.check({
		{ name = "StateChanged", kind = "server", rateHz = 4, bytes = RemoteFrequency.stateBytes(200, 55) },
		{ name = "AudioCue.coin", kind = "server", rateHz = 1, bytes = 120 },
	})
	eq(flagList(training), "bytesPerSecond,fullStateBytes", "4 Hz flags")
	eq(training.totalBytesPerSecond, 20802 * 4 + 120, "4 Hz total")
end)

test("RemoteFrequency flags per-frame attributes and client spam", function()
	local attribute = RemoteFrequency.check({ { name = "TrainProgress", kind = "attribute", rateHz = 60 } })
	check(attribute.ok == false, "60 Hz attribute should fail")
	eq(flagList(attribute), "attributeWritesPerSecond", "attribute flags")
	eq(attribute.totalBytesPerSecond, 1440, "attribute bytes per second")

	local client = RemoteFrequency.check({ { name = "Dodge", kind = "client", rateHz = 12, bytes = 8 } })
	eq(flagList(client), "clientCallsPerSecond", "client flags")

	local twoAttributes = RemoteFrequency.check({
		{ name = "TrainProgress", kind = "attribute", rateHz = 10 },
		{ name = "TreadmillProgress", kind = "attribute", rateHz = 10 },
	})
	check(twoAttributes.ok == true, "10 Hz attributes should pass")
end)

test("RemoteFrequency flags aggregate bytes even when each entry is small", function()
	local entries = {}
	for i = 1, 5 do
		table.insert(entries, { name = "patch_" .. i, kind = "server", rateHz = 1, bytes = 1000 })
	end
	local result = RemoteFrequency.check(entries)
	check(result.ok == false, "aggregate should fail")
	eq(flagList(result), "bytesPerSecond", "aggregate-only flag")
	eq(result.flags[1].name, "*", "aggregate flag name")
	eq(result.totalBytesPerSecond, 5000, "aggregate total")
end)

-- ===== LoopScanner =====
test("LoopScanner finds hooks and loops and skips comments", function()
	local src = table.concat({
		'local RunService = game:GetService("RunService")',
		"-- RunService.Heartbeat:Connect(function() end)",
		"RunService.Heartbeat:Connect(function(dt)",
		"\tprint(dt)",
		"end)",
		'RunService:BindToRenderStep("Cam", 1, function() end)',
		"while true do",
		"\ttask.wait(1)",
		"end",
	}, "\n")
	local found = LoopScanner.scan(src, "fixture.luau")
	eq(#found, 3, "finding count")
	eq(found[1].kind, "Heartbeat", "first kind")
	eq(found[1].line, 3, "first line")
	eq(found[1].name, "anonymous", "first name")
	eq(found[2].kind, "RenderStep", "second kind")
	eq(found[2].line, 6, "second line")
	eq(found[2].name, "Cam", "second name")
	eq(found[3].kind, "Loop", "third kind")
	eq(found[3].line, 7, "third line")
	local counts = LoopScanner.countHooks(found)
	eq(counts.Heartbeat, 1, "heartbeat count")
	eq(counts.RenderStep, 1, "render step count")
	eq(counts.Loop, 1, "loop count")
	eq(counts.runService, 2, "run service count")
	eq(counts.total, 3, "total count")
	eq(LoopScanner.format(found[1]), "fixture.luau:3 Heartbeat(anonymous)", "format")
end)

test("LoopScanner finds the always-on client hooks at their audited lines", function()
	local movement =
		LoopScanner.scan(readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau"), "MovementClient")
	local heartbeat = findHook(movement, "Heartbeat", 1029)
	check(heartbeat ~= nil, "MovementClient Heartbeat at line 1029")
	eq(heartbeat.name, "anonymous", "MovementClient callback")
	local camera = findHook(movement, "RenderStep", 1034)
	check(camera ~= nil, "MovementClient BindToRenderStep at line 1034")
	eq(camera.name, "MovementCamera", "camera bind name")

	local vfx = LoopScanner.scan(
		readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau"),
		"MovementVfx"
	)
	local vfxHook = findHook(vfx, "Heartbeat", 1026)
	check(vfxHook ~= nil, "MovementVfx Heartbeat at line 1026")
	eq(vfxHook.name, "onHeartbeat", "MovementVfx callback")

	-- 0.44.0 perf pass: AmbientWind, TreadmillClient, HatchClient and AudioController use throttled
	-- task.wait timers instead of per-frame Heartbeat connections.
	local windSrc = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau")
	local wind = LoopScanner.scan(windSrc, "AmbientWind")
	check(findHook(wind, "Heartbeat") == nil, "AmbientWind has no Heartbeat hook")
	check(string.find(windSrc, "task.wait(0.1)", 1, true) ~= nil, "AmbientWind 10 Hz timer")

	local treadmillSrc = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	local treadmill = LoopScanner.scan(treadmillSrc, "TreadmillClient")
	check(findHook(treadmill, "Heartbeat") == nil, "TreadmillClient has no Heartbeat hook")
	check(string.find(treadmillSrc, "task.wait(dt)", 1, true) ~= nil, "TreadmillClient 30 Hz timer")

	local hatchSrc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	local hatch = LoopScanner.scan(hatchSrc, "HatchClient")
	check(findHook(hatch, "Heartbeat") == nil, "HatchClient has no Heartbeat hook")
	check(findHook(hatch, "Loop", 351) ~= nil, "HatchClient runHatch while-true loop at line 351")
	check(string.find(hatchSrc, "task.wait(dt)", 1, true) ~= nil, "HatchClient 30 Hz timer")

	local audioSrc = readExtracted("ReplicatedStorage.AudioController.luau")
	local audio = LoopScanner.scan(audioSrc, "AudioController")
	check(findHook(audio, "Heartbeat") == nil, "AudioController has no Heartbeat hook")
	check(string.find(audioSrc, "task.wait(0.25)", 1, true) ~= nil, "AudioController 4 Hz timer")

	-- Files changed by the phone performance fixes are checked by hook kind and count, not a fixed line.
	local hud = LoopScanner.scan(readExtracted("StarterGui.Hud.HudClient.luau"), "HudClient")
	check(findHook(hud, "Heartbeat") ~= nil, "HudClient panel-only Heartbeat exists")
	check(findHook(hud, "Loop") ~= nil, "HudClient 1 Hz timer loop exists")
end)

test("LoopScanner counts every RunService hook in the active scripts", function()
	local sources = {}
	for _, name in ipairs(extractedFiles()) do
		table.insert(sources, { file = name, source = readExtracted(name) })
	end
	local all = LoopScanner.scanAll(sources)
	local counts = LoopScanner.countHooks(all)
	-- 0.44.0 perf pass removes 4 client Heartbeats (AmbientWind, TreadmillClient, HatchClient,
	-- AudioController) and adds the gated HUD FPS sampler. 0.67.0 moves the TreadmillServer loop
	-- and the GameServer helper bob to 20 Hz timers, so 9 -> 7 (5 client + 2 server); 0.122.0 adds the gated carrying-countdown Heartbeat, so 7 -> 8 (6 client + 2 server).
	eq(counts.Heartbeat, 8, "Heartbeat hooks (6 client + 2 server)")
	-- 0.42.0 feel pass adds FeelController: one RenderStepped loop (disconnected when idle) and one
	-- camera-priority BindToRenderStep shake (unbound when done), both gated by SLOW MODE.
	eq(counts.RenderStep, 3, "RenderStep hooks (MovementClient camera + FeelController loop and shake)")
	eq(counts.Stepped, 0, "Stepped hooks")
	eq(counts.PreRender, 0, "PreRender hooks")
	eq(counts.runService, 11, "RunService hooks total")

	local feel = LoopScanner.scan(readExtracted("ReplicatedStorage.FeelController.luau"), "FeelController")
	check(findHook(feel, "RenderStep", nil) ~= nil, "FeelController bounded render hooks exist")
	local feelSrc = readExtracted("ReplicatedStorage.FeelController.luau")
	check(string.find(feelSrc, "renderConn:Disconnect()", 1, true) ~= nil, "FeelController disconnects idle loop")
	check(string.find(feelSrc, 'UnbindFromRenderStep("FeelShake")', 1, true) ~= nil, "FeelController unbinds shake")

	local server = LoopScanner.scan(readExtracted("ServerScriptService.GameServer.luau"), "GameServer")
	eq(LoopScanner.countHooks(server).Heartbeat, 1, "GameServer guardian Heartbeat only (helper bob is a timer)")
	local hatchServer = LoopScanner.scan(readExtracted("ServerScriptService.HatchServer.luau"), "HatchServer")
	check(findHook(hatchServer, "Heartbeat") ~= nil, "HatchServer Heartbeat")
	local treadmillServer =
		LoopScanner.scan(readExtracted("ServerScriptService.TreadmillServer.luau"), "TreadmillServer")
	check(findHook(treadmillServer, "Heartbeat") == nil, "TreadmillServer has no Heartbeat (20 Hz timer)")
end)

-- ===== ChurnCheck =====
test("ChurnCheck flags unpooled churn per event and per minute", function()
	local events = {
		{ name = "Dodge VFX on Medium", instances = 25, emitters = 1, perMinute = 50 },
		{ name = "Hatch billboard + sounds + emitters", instances = 16, sounds = 6, emitters = 5, perMinute = 2 },
		{ name = "Dust burst per landing", instances = 1, emitters = 1, perMinute = 120 },
		{ name = "Audio world cue", instances = 1, sounds = 1, perMinute = 6 },
	}
	local result = ChurnCheck.check(events)
	check(result.ok == false, "should flag")
	eq(#result.flags, 6, "flag count")
	eq(result.totals.instancesPerMinute, 1408, "instances per minute")
	eq(result.totals.soundsPerMinute, 18, "sounds per minute")
	eq(result.totals.emittersPerMinute, 180, "emitters per minute")
	local seen = {}
	for _, flag in ipairs(result.flags) do
		seen[flag.name .. ":" .. flag.metric] = true
	end
	check(seen["Dodge VFX on Medium:instancesPerEvent"] == true, "dodge per-event flag")
	check(seen["Dodge VFX on Medium:instancesPerMinute"] == true, "dodge per-minute flag")
	check(seen["Hatch billboard + sounds + emitters:soundsPerEvent"] == true, "hatch sound flag")
	check(seen["Hatch billboard + sounds + emitters:emittersPerEvent"] == true, "hatch emitter flag")
	check(seen["Dust burst per landing:instancesPerMinute"] == true, "dust per-minute flag")
	check(seen["Audio world cue:instancesPerEvent"] == nil, "audio cue is fine")
end)

test("ChurnCheck ignores pooled objects and accepts small events", function()
	eq(ChurnCheck.totalPerEvent({ instances = 3, sounds = 2, emitters = 1 }), 6, "total per event")
	local pooled = ChurnCheck.check({
		{ name = "Pooled billboard", instances = 0, sounds = 0, emitters = 0, perMinute = 120, pooled = true },
		{ name = "Audio world cue", instances = 1, sounds = 1, perMinute = 6 },
	})
	check(pooled.ok == true, "pooled plan should pass")
	eq(pooled.totals.instancesPerMinute, 6, "pooled instances per minute")
	eq(pooled.totals.soundsPerMinute, 6, "pooled sounds per minute")
	local strict = ChurnCheck.check({ { name = "Ring", instances = 3, perMinute = 1 } }, { maxInstancesPerEvent = 2 })
	eq(strict.ok, false, "custom budget")
	eq(strict.flags[1].budget, 2, "custom limit")
end)

-- ===== JoinBudget =====
test("JoinBudget asset stage multiplies by the per-call range", function()
	local stage = JoinBudget.assetStage("Unit previews (15 cards)", 15)
	eq(stage.minMs, 1500, "min")
	eq(stage.maxMs, 7500, "max")
	local none = JoinBudget.assetStage("Unit previews (0 cards)", 0)
	eq(none.minMs, 0, "zero min")
	eq(none.maxMs, 0, "zero max")
	local custom = JoinBudget.assetStage("Slow", 3, 200, 400)
	eq(custom.minMs, 600, "custom min")
	eq(custom.maxMs, 1200, "custom max")
end)

test("JoinBudget new-player join fits the 8 s playable budget", function()
	local est = JoinBudget.estimate({
		{ label = "Client scripts + HUD + audio preloads", minMs = 1000, maxMs = 2500 },
		{ label = "DataStore load + plot assign", minMs = 500, maxMs = 1500 },
		JoinBudget.assetStage("Unit previews (0 cards)", 0),
		JoinBudget.assetStage("Spawned unit models (0)", 0),
	})
	eq(est.minMs, 1500, "min")
	eq(est.maxMs, 4000, "max")
	eq(#est.rows, 4, "rows")
	local verdict = JoinBudget.check(est)
	check(verdict.ok == true, "new player should fit")
	eq(verdict.overMs, 0, "overage")
end)

test("JoinBudget returning player with 25 cards blows the budget", function()
	local est = JoinBudget.estimate({
		{ label = "Client scripts + HUD + audio preloads", minMs = 1000, maxMs = 2500 },
		{ label = "DataStore load + plot assign", minMs = 500, maxMs = 1500 },
		JoinBudget.assetStage("Unit previews (25 cards)", 25),
		JoinBudget.assetStage("Spawned unit models (12)", 12),
	})
	eq(est.minMs, 5200, "min")
	eq(est.maxMs, 22500, "max")
	local verdict = JoinBudget.check(est)
	check(verdict.ok == false, "should exceed the default budget")
	eq(verdict.overMs, 14500, "overage")
	eq(JoinBudget.check(est, 30000).ok, true, "custom budget")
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
