--!strict
-- slowmode_tests.luau: locks in SLOW MODE as a graphics-only toggle for weak phones.
-- Loads SlowModeLogic from extracted/, checks profiles, distances, animated rig cap and the
-- source wiring for graphics, VFX, hiding, audio and save/restore.
-- Run from devtools/:  lune run tests/slowmode_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT_DIR = "extracted/"

local BASE = getfenv(0)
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

local SlowModeLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SlowModeLogic.luau", sandbox({}))

test("slow mode: label and saved sanitize", function()
	eq(SlowModeLogic.Label, "Slow mode · Less graphics, same speed.", "exact SETTINGS label")
	eq(SlowModeLogic.DefaultEnabled, false, "off by default")
	eq(SlowModeLogic.sanitize(true), true, "true stays on")
	eq(SlowModeLogic.sanitize(false), false, "false stays off")
	eq(SlowModeLogic.sanitize(nil), false, "nil is off")
	eq(SlowModeLogic.sanitize("yes"), false, "text is off")
	eq(SlowModeLogic.sanitize(1), false, "number is off")
end)

test("slow mode: walk speed is unchanged on and off", function()
	eq(SlowModeLogic.walkSpeed(16, false), 16, "off base 16")
	eq(SlowModeLogic.walkSpeed(16, true), 16, "on base 16")
	eq(SlowModeLogic.walkSpeed(12.8, true), 12.8, "carry slow 12.8")
	eq(SlowModeLogic.walkSpeed(24, true), 24, "sprint 24")
	eq(SlowModeLogic.walkSpeed(0, true), 0, "zero base")
	eq(SlowModeLogic.walkSpeed(nil, true), 0, "nil base")
	eq(SlowModeLogic.walkSpeed("18", true), 18, "text base")
	eq(SlowModeLogic.walkSpeed(0 / 0, true), 0, "NaN base")
	eq(SlowModeLogic.walkSpeed(math.huge, true), 0, "inf base")
end)

test("slow mode: on profile lowers every graphics flag, off profile changes nothing", function()
	local off = SlowModeLogic.profile(false)
	local on = SlowModeLogic.profile(true)
	eq(off.enabled, false, "off profile disabled")
	eq(on.enabled, true, "on profile enabled")
	eq(off.qualityLevel, SlowModeLogic.OffQualityLevel, "off keeps full quality")
	eq(off.globalShadows, true, "off keeps GlobalShadows")
	eq(off.prioritizeLightingQuality, true, "off keeps lighting priority")
	eq(off.vfxQuality, "High", "off keeps High VFX")
	eq(off.ambientWind, true, "off keeps ambient wind")
	eq(off.windStreaks, true, "off keeps wind streaks")
	eq(off.particles, true, "off keeps particles")
	eq(off.trails, true, "off keeps trails")
	eq(off.screenFlash, true, "off keeps screen flash")
	eq(off.hideDistance, math.huge, "off hides nothing")
	eq(off.maxAnimatedUnits, math.huge, "off caps no units")
	eq(off.particleDistance, math.huge, "off keeps every particle spawner")
	eq(off.soundDistance, math.huge, "off keeps every sound")
	eq(off.musicDistance, math.huge, "off keeps all music")
	eq(off.renderDistance, math.huge, "off keeps full render distance")

	check(on.qualityLevel < off.qualityLevel, "lower QualityLevel")
	eq(on.qualityLevel, SlowModeLogic.MinQualityLevel, "lowest QualityLevel")
	eq(on.qualitySetting, "QualityLevel1", "saved quality level 1")
	eq(on.globalShadows, false, "drops GlobalShadows")
	eq(on.prioritizeLightingQuality, false, "drops lighting priority")
	check(on.shadowDistance < off.shadowDistance, "shorter shadow distance")
	check(on.renderDistance < off.renderDistance, "shorter render distance")
	eq(on.vfxQuality, "Low", "Low VFX profile")
	eq(on.ambientWind, false, "ambient wind off")
	eq(on.windStreaks, false, "wind streaks off")
	eq(on.particles, false, "particles off")
	eq(on.trails, false, "trails off")
	eq(on.screenFlash, false, "screen flash off")
	check(on.hideDistance < off.hideDistance and on.hideDistance > 0, "finite hide distance")
	check(on.maxAnimatedUnits > 0 and on.maxAnimatedUnits < 20, "small animated unit cap")
	check(on.particleDistance > 0 and on.particleDistance < on.hideDistance, "particle distance inside hide distance")
	check(on.soundDistance > 0, "sound distance set")
	check(on.musicDistance > 0 and on.musicDistance < on.hideDistance, "music distance set")
end)

test("slow mode: distant props, particles, sounds and names follow the profile", function()
	local on = SlowModeLogic.profile(true)
	local off = SlowModeLogic.profile(false)
	eq(SlowModeLogic.beyondDistance(100, on), false, "near prop stays")
	eq(SlowModeLogic.beyondDistance(400, on), true, "far prop hidden")
	eq(SlowModeLogic.beyondDistance(400, off), false, "off hides nothing")
	eq(SlowModeLogic.beyondDistance(math.huge, on), true, "infinite distance hidden")
	eq(SlowModeLogic.beyondDistance(0 / 0, on), false, "NaN distance treated as near")

	eq(SlowModeLogic.shouldKeepSpawner(50, true, on), true, "near on-screen particles keep")
	eq(SlowModeLogic.shouldKeepSpawner(50, false, on), false, "off-screen particles stop")
	eq(SlowModeLogic.shouldKeepSpawner(500, true, on), false, "far particles stop")
	eq(SlowModeLogic.shouldKeepSpawner(500, true, off), true, "off keeps particles")
	eq(SlowModeLogic.shouldKeepSound(50, false, on), false, "off-screen sound stops")
	eq(SlowModeLogic.shouldKeepSound(500, true, on), false, "far sound stops")
	eq(SlowModeLogic.shouldKeepSound(500, true, off), true, "off keeps sound")
	eq(SlowModeLogic.shouldPlayZoneMusic("zone_p2_loop", 400, on), false, "far zone music stops")
	eq(SlowModeLogic.shouldPlayZoneMusic("zone_p2_loop", 50, on), true, "near zone music stays")
	eq(SlowModeLogic.shouldPlayZoneMusic("zone_p2_loop", 400, off), true, "off keeps zone music")
	eq(SlowModeLogic.shouldPlayZoneMusic(nil, 50, on), false, "nil track false")
end)

test("slow mode: caps animated unit rigs to the nearest few", function()
	local on = SlowModeLogic.profile(true)
	local rigs = {
		{ id = "far1", distance = 90 },
		{ id = "near1", distance = 4 },
		{ id = "mid1", distance = 20 },
		{ id = "far2", distance = 60 },
		{ id = "near2", distance = 8 },
		{ id = "mid2", distance = 30 },
		{ id = "mid3", distance = 25 },
		{ id = "far3", distance = 80 },
	}
	local kept = SlowModeLogic.chooseAnimated(rigs, on)
	eq(#kept, on.maxAnimatedUnits, "cap count")
	eq(kept[1], "near1", "nearest first")
	eq(kept[2], "near2", "second nearest")
	eq(kept[3], "mid1", "third nearest")
	eq(SlowModeLogic.shouldAnimate("near1", kept), true, "kept rig animates")
	eq(SlowModeLogic.shouldAnimate("far3", kept), false, "far rig stops")
	eq(#SlowModeLogic.chooseAnimated(rigs, SlowModeLogic.profile(false)), #rigs, "off keeps every rig")
	eq(#SlowModeLogic.chooseAnimated({}, on), 0, "empty rig list")
	local few = { { id = "a", distance = 1 }, { id = "b", distance = 2 } }
	eq(#SlowModeLogic.chooseAnimated(few, on), 2, "fewer rigs than the cap all stay")
end)

test("slow mode: client and HUD wiring covers graphics, VFX, hiding, audio and save/restore", function()
	local client = readExtracted("StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
	contains(client, 'player:GetAttribute("SlowMode") == true', "client reads SlowMode")
	contains(client, 'GetAttributeChangedSignal("SlowMode")', "client reacts to the toggle")
	contains(client, "Lighting.GlobalShadows = profile.globalShadows", "drops GlobalShadows")
	contains(client, "UserGameSettings", "lowers the saved quality level")
	contains(client, "Workspace.StreamingTargetRadius", "shortens render distance")
	contains(client, 'FindFirstChild("ZoneArt")', "finds zone art")
	contains(client, '"Landmarks"', "hides distant landmarks")
	contains(client, '"ZoneProps"', "hides distant zone props")
	contains(client, 'FindFirstChild("Units")', "finds unit folder")
	contains(client, "SlowModeLogic.chooseAnimated", "caps animated units")
	contains(client, "SlowModeLogic.shouldKeepSpawner", "stops off-screen particle spawners")
	contains(client, "SlowModeLogic.shouldKeepSound", "stops off-screen sounds")
	check(string.find(client, "Applied = true", 1, true) == nil, "sanity")

	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "Slow mode · Less graphics, same speed.", "SETTINGS label text")
	contains(hud, 'WaitForChild("SetSlowMode")', "save remote")
	contains(hud, "state.slowMode", "restores saved setting")
	contains(hud, "changeSlowMode", "toggle handler")
	check(string.find(hud, "applyWalkSpeed", 1, true) == nil, "no walk speed helper")

	local server = readExtracted("ServerScriptService.GameServer.luau")
	contains(server, "SetSlowMode.OnServerInvoke", "server handler")
	contains(server, "data.slowMode = enabled == true", "server sanitizes")
	contains(server, "slowMode = data.slowMode == true", "state carries slowMode")
	contains(server, '"SetSlowMode"', "NetGuard checked")

	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(save, '"slowMode"', "save schema field")
	contains(save, "data.slowMode = saved.slowMode == true", "save sanitize")
	local logic = readExtracted("ReplicatedStorage.GameLogic.luau")
	contains(
		logic,
		'require(ReplicatedStorage:WaitForChild("SaveLogic")).sanitize(saved)',
		"GameLogic sanitize delegates to SaveLogic"
	)
	local net = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(net, "SetSlowMode = { Rate = 5, Burst = 8 }", "NetGuard rate limit")
	contains(net, 'SetSlowMode = { { Kind = "boolean" } }', "NetGuard schema")

	local vfx = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
	contains(vfx, 'GetAttribute("SlowMode") == true', "movement VFX reads the toggle")
	contains(vfx, "stopAllEmitters()", "movement VFX stops")
	contains(vfx, 'return VfxMath.profile("Low").name', "Low VFX profile picked")
	local wind = readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau")
	contains(wind, 'GetAttribute("SlowMode") == true', "ambient wind reads the toggle")
	contains(wind, "leafEmitter.Enabled = false", "ambient wind stops")
	local audio = readExtracted("ReplicatedStorage.AudioController.luau")
	contains(audio, 'GetAttribute("SlowMode") == true', "music checks slow mode")
	contains(audio, "AudioLogic.applySlowMode(track, player:GetAttribute(\"SlowMode\") == true)", "far zone music goes through the SLOW MODE helper")
	local logic = readExtracted("ReplicatedStorage.AudioLogic.luau")
	contains(logic, 'string.sub(track, 1, 5) == "zone_"', "far zone music stops")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
