-- audio_tests.luau: table-driven tests for the audio pure logic (AudioLogic) and the saved mute/volume data.
-- Loads the exported modules from extracted/ in a sandbox, like run_tests.luau, so the tests check
-- the scripts that are inside Place1.rbxl.
-- Run from devtools/:  lune run tests/audio_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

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

modules.PackRoller = loadModule(
	OUT_DIR .. "ReplicatedStorage.PackRoller.luau",
	sandbox({
		script = { Parent = { CardData = "CardData" } },
		require = sharedRequire,
		warn = function() end,
	})
)

local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}

modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))
modules.SaveLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.SaveLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)

modules.GameLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)

modules.AudioLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.AudioLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)

local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local AudioLogic = modules.AudioLogic

local passed, failed = 0, 0
local failures = {}

local function approx(a, b)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= 1e-9 * scale
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	if type(expected) == "number" then
		check(
			approx(actual, expected),
			string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
		)
	else
		check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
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

-- ===== 1. Single sound id table built from audio/asset_ids.json =====
test("audio: sound id table matches audio/asset_ids.json (all 16 ids)", function()
	local raw = serde.decode("json", fs.readFile("../audio/asset_ids.json"))
	local expected = {}
	local count = 0
	for name, id in pairs(raw.musicLoops) do
		expected[name] = id
		count += 1
	end
	for name, id in pairs(raw.oneShots) do
		expected[name] = id
		count += 1
	end
	eq(count, 16, "json slot count")
	local seen = 0
	for name, id in pairs(expected) do
		eq(AudioLogic.SoundIds[name], id, name .. " id")
		check(string.sub(id, 1, 13) == "rbxassetid://", name .. " asset uri")
		seen += 1
	end
	for name, id in pairs(AudioLogic.SoundIds) do
		eq(expected[name], id, name .. " present in json")
		check(type(id) == "string" and string.sub(id, 1, 13) == "rbxassetid://", name .. " uri")
	end
	eq(seen, 16, "every json id is in SoundIds")
	eq(AudioLogic.SoundIds.base_loop, "rbxassetid://124167503256989", "base_loop")
	eq(AudioLogic.SoundIds.zone_loop, "rbxassetid://121386713840481", "zone_loop")
	eq(AudioLogic.SoundIds.pack_open_loop, "rbxassetid://125586466564693", "pack_open_loop")
	eq(AudioLogic.SoundIds.treadmill_loop, "rbxassetid://82473455706804", "treadmill_loop")
end)

-- ===== 2. Volume defaults and SoundService groups =====
test("audio: default group volumes are music 0.35, UI 0.6, world 0.7", function()
	eq(AudioLogic.Defaults.MusicVolume, 0.35, "music default")
	eq(AudioLogic.Defaults.UIVolume, 0.6, "UI default")
	eq(AudioLogic.Defaults.WorldVolume, 0.7, "world default")
	eq(AudioLogic.Defaults.MasterVolume, 1, "master default")
	eq(AudioLogic.Defaults.Muted, false, "muted default")
	eq(AudioLogic.CrossfadeSeconds, 1.5, "crossfade seconds")
	eq(AudioLogic.Groups.Music, "Music", "music group")
	eq(AudioLogic.Groups.UI, "UI", "UI group")
	eq(AudioLogic.Groups.World, "World", "world group")

	local full = AudioLogic.groupVolumes(false, 1)
	eq(full.Music, 0.35, "music group volume")
	eq(full.UI, 0.6, "UI group volume")
	eq(full.World, 0.7, "world group volume")

	local half = AudioLogic.groupVolumes(false, 0.5)
	eq(half.Music, 0.175, "music at 50%")
	eq(half.UI, 0.3, "UI at 50%")
	eq(half.World, 0.35, "world at 50%")

	local quiet = AudioLogic.groupVolumes(true, 1)
	eq(quiet.Music, 0, "muted music")
	eq(quiet.UI, 0, "muted UI")
	eq(quiet.World, 0, "muted world")

	local clamped = AudioLogic.groupVolumes(false, 4)
	eq(clamped.Music, 0.35, "master above 1 clamps")
	eq(AudioLogic.effectiveVolume(0.5, false, -2), 0, "master below 0 clamps")
	eq(AudioLogic.effectiveVolume(0.5, true, 0.5), 0, "mute wins")
end)

-- ===== 3. Music state from player position =====
test("audio: music state is safe on the base yard and spawn", function()
	eq(AudioLogic.musicStateFor(-188, 416), "safe", "spawn")
	eq(AudioLogic.musicStateFor(-183, 600), "safe", "plot lane")
	eq(AudioLogic.musicStateFor(-262, 656), "safe", "upgrade board")
	eq(AudioLogic.musicStateFor(42, 690), "safe", "helper stand")
	eq(AudioLogic.musicStateFor(72, 700), "safe", "rebirth altar")
	eq(AudioLogic.musicStateFor(-183, 380), "safe", "on the safe zone line")
	eq(AudioLogic.musicStateFor(-176, 705), "safe", "gap between plots")
	eq(AudioLogic.musicStateFor(-200, 660), "safe", "inside the gate lane")
end)

test("audio: music state is plot on every plot pad and its treadmill", function()
	for i = 1, GameConfig.PlotCount do
		local cx = -200 + (i - 1) * 48
		eq(AudioLogic.musicStateFor(cx, 705), "plot", "plot " .. i .. " centre")
		eq(AudioLogic.musicStateFor(cx + 19, 705), "plot", "plot " .. i .. " pad edge")
		eq(AudioLogic.musicStateFor(cx, 676), "plot", "plot " .. i .. " treadmill")
		eq(AudioLogic.musicStateFor(cx, 725), "plot", "plot " .. i .. " back fence")
	end
	eq(GameConfig.PlotCount, 5, "plot count")
end)

test("audio: music state is zone in the zone lanes", function()
	eq(AudioLogic.musicStateFor(-183.5, 277), "zone", "zone 1 lane")
	eq(AudioLogic.musicStateFor(-183.5, 77), "zone", "zone 2 lane")
	eq(AudioLogic.musicStateFor(-183.5, -123), "zone", "zone 3 lane")
	eq(AudioLogic.musicStateFor(-183.5, -323), "zone", "zone 4 lane")
	eq(AudioLogic.musicStateFor(-183.5, -523), "zone", "zone 5 lane")
	eq(AudioLogic.musicStateFor(-183.5, -723), "zone", "zone 6 lane")
	eq(AudioLogic.musicStateFor(-175.5, 345), "zone", "buried card p1")
	eq(AudioLogic.musicStateFor(-183, 379), "zone", "just past the safe zone line")
	eq(AudioLogic.musicStateFor(-183, 366), "zone", "gate 1")
	eq(AudioLogic.musicStateFor(-250, 100), "zone", "lane edge")
	eq(AudioLogic.musicStateFor(0 / 0, 100), "safe", "NaN x")
	eq(AudioLogic.musicStateFor(nil, 100), "safe", "nil x")
end)

test("audio: music track choice is base_loop for safe and plot, one zone loop per zone", function()
	eq(AudioLogic.musicTrackForState("safe"), "base_loop", "safe track")
	eq(AudioLogic.musicTrackForState("plot"), "base_loop", "plot track")
	eq(AudioLogic.musicTrackForState("zone"), "zone_loop", "zone track")
	eq(AudioLogic.musicTrackForState("unknown"), "base_loop", "unknown track")
	eq(AudioLogic.musicTrackForState(nil), "base_loop", "nil track")
	eq(AudioLogic.musicTrackForPosition(-188, 416), "base_loop", "spawn")
	eq(AudioLogic.musicTrackForPosition(-200, 705), "base_loop", "plot")
	eq(AudioLogic.musicTrackForPosition(-183.5, 277), "zone_p1_music", "zone 1 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, 100), "zone_p2_music", "zone 2 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -123), "zone_p3_music", "zone 3 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -323), "zone_p4_music", "zone 4 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -523), "zone_p5_music", "zone 5 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -723), "zone_p6_music", "zone 6 lane")
	eq(AudioLogic.fallbackTrackFor("zone_p4_music"), "zone_p4_loop", "v73 zone loop falls back to the old zone loop")
	eq(AudioLogic.fallbackTrackFor("zone_p4_loop"), "zone_loop", "old zone_loop is the fallback")
	eq(AudioLogic.fallbackTrackFor("base_loop"), "base_loop", "non-zone track unchanged")
	eq(AudioLogic.isMusicTrack("base_loop"), true, "base_loop is music")
	eq(AudioLogic.isMusicTrack("zone_loop"), true, "zone_loop is music")
	eq(AudioLogic.isMusicTrack("pack_open_loop"), true, "pack_open_loop is music")
	eq(AudioLogic.isMusicTrack("ui_click"), false, "ui_click is not music")
	eq(AudioLogic.isLoop("treadmill_loop"), true, "treadmill_loop loops")
	eq(AudioLogic.isLoop("guardian_alarm"), false, "guardian_alarm is one-shot")
end)

-- ===== 4. Mute and save logic =====
test("audio: mute and volume defaults and sanitize", function()
	local d = AudioLogic.defaultSettings()
	eq(d.audioMuted, false, "default muted")
	eq(d.audioVolume, 1, "default volume")
	eq(AudioLogic.sanitizeSettings(nil).audioMuted, false, "nil muted")
	eq(AudioLogic.sanitizeSettings(nil).audioVolume, 1, "nil volume")
	eq(AudioLogic.sanitizeSettings({}).audioVolume, 1, "empty volume")
	local saved = AudioLogic.sanitizeSettings({ audioMuted = true, audioVolume = 0.4 })
	eq(saved.audioMuted, true, "saved muted")
	-- Legacy migration: a save with only the old master audioVolume copies it into all three sliders.
	eq(saved.audioVolume, 1, "legacy master resets to 1")
	eq(saved.audioMusicVolume, 0.4, "legacy volume migrates to music")
	eq(saved.audioEffectsVolume, 0.4, "legacy volume migrates to effects")
	eq(saved.audioAmbienceVolume, 0.4, "legacy volume migrates to ambience")
	local explicit = AudioLogic.sanitizeSettings({ audioMuted = false, audioMusicVolume = 0.2, audioEffectsVolume = 0.6, audioAmbienceVolume = 0.8 })
	eq(explicit.audioMusicVolume, 0.2, "saved music balance")
	eq(explicit.audioEffectsVolume, 0.6, "saved effects balance")
	eq(explicit.audioAmbienceVolume, 0.8, "saved ambience balance")
	eq(AudioLogic.sanitizeSettings({ audioMuted = "yes", audioVolume = 2 }).audioMuted, false, "bad muted is false")
	eq(AudioLogic.sanitizeSettings({ audioMuted = true, audioVolume = 2 }).audioVolume, 1, "volume above 1 clamps")
	eq(AudioLogic.sanitizeSettings({ audioVolume = -0.5 }).audioMusicVolume, 0, "volume below 0 clamps")
	eq(AudioLogic.sanitizeSettings({ audioVolume = -0.5 }).audioVolume, 1, "legacy negative resets master")
	eq(AudioLogic.sanitizeSettings({ audioVolume = 0 / 0 }).audioVolume, 1, "NaN volume is 1")
	eq(AudioLogic.sanitizeSettings({ audioVolume = "loud" }).audioVolume, 1, "text volume is 1")
	eq(AudioLogic.toggleMute(false), true, "unmuted toggles to muted")
	eq(AudioLogic.toggleMute(true), false, "muted toggles to unmuted")
	eq(AudioLogic.toggleMute(nil), true, "nil toggles to muted")
end)

test("audio: saved mute and volume survive GameLogic.sanitizeData round trip", function()
	local data = GameLogic.sanitizeData({ coins = 250, audioMuted = true, audioVolume = 0.35, slowMode = true })
	eq(data.audioMuted, true, "muted saved")
	eq(data.audioVolume, 1, "legacy master resets to 1")
	eq(data.audioMusicVolume, 0.35, "legacy volume migrates to music")
	eq(data.audioEffectsVolume, 0.35, "legacy volume migrates to effects")
	eq(data.audioAmbienceVolume, 0.35, "legacy volume migrates to ambience")
	eq(data.slowMode, true, "slow mode saved")
	eq(data.coins, 250, "coins kept")
	local reloaded = GameLogic.sanitizeData(data)
	eq(reloaded.audioMuted, true, "muted reloads")
	eq(reloaded.audioVolume, 1, "master reloads")
	eq(reloaded.audioMusicVolume, 0.35, "music balance reloads")
	eq(reloaded.audioEffectsVolume, 0.35, "effects balance reloads")
	eq(reloaded.audioAmbienceVolume, 0.35, "ambience balance reloads")
	eq(reloaded.slowMode, true, "slow mode reloads")

	local defaults = GameLogic.sanitizeData({})
	eq(defaults.audioMuted, false, "missing muted defaults false")
	eq(defaults.audioVolume, 1, "missing volume defaults 1")
	eq(defaults.slowMode, false, "missing slow mode defaults false")
	local badSlow = GameLogic.sanitizeData({ slowMode = "on" })
	eq(badSlow.slowMode, false, "non-boolean slow mode becomes false")
	local bad = GameLogic.sanitizeData({ audioMuted = "on", audioVolume = 9 })
	eq(bad.audioMuted, false, "bad muted becomes false")
	eq(bad.audioVolume, 1, "volume above 1 clamps")
	local nan = GameLogic.sanitizeData({ audioMuted = true, audioVolume = 0 / 0 })
	eq(nan.audioMuted, true, "muted kept with NaN volume")
	eq(nan.audioVolume, 1, "NaN volume becomes 1")
	eq(GameLogic.sanitizeData({ audioVolume = -3 }).audioMusicVolume, 0, "negative volume becomes 0")
	eq(GameLogic.sanitizeData({ audioVolume = 0 }).audioEffectsVolume, 0, "zero volume kept")
	eq(GameLogic.sanitizeData({ audioVolume = 0 }).audioAmbienceVolume, 0, "zero volume kept for ambience")
end)

-- ===== 5. Same-moment dedupe and footstep timing =====
test("audio: cooldown guard blocks the same sound twice at the same moment", function()
	eq(AudioLogic.canPlay(nil, 5, 0.1), true, "first play")
	eq(AudioLogic.canPlay(5, 5, 0.1), false, "same moment")
	eq(AudioLogic.canPlay(5, 5.02, 0.1), false, "inside the cooldown")
	eq(AudioLogic.canPlay(5, 5.1, 0.1), true, "at the cooldown edge")
	eq(AudioLogic.canPlay(5, 5.05, 0), true, "zero gap allows a replay")
	eq(AudioLogic.canPlay(nil, 0 / 0, 0.1), false, "NaN time")
	eq(AudioLogic.canPlay(5, 5.01, -1), true, "negative gap is zero")
	eq(AudioLogic.cooldownFor("ui_click"), 0.05, "ui_click cooldown")
	check(AudioLogic.cooldownFor("coin") == 0.25 or AudioLogic.cooldownFor("coin") == 2.0, "coin cooldown (0.45.0 0.25 s or 0.81 2.0 s)")
	check(AudioLogic.cooldownFor("footstep") == 0.15 or AudioLogic.cooldownFor("footstep") == 0.24, "footstep cooldown (0.45.0 0.15 s or 0.81 0.24 s)")
	eq(AudioLogic.cooldownFor("unknown"), AudioLogic.PlayGap, "unknown cooldown")
	check(AudioLogic.PlayGap > 0, "default play gap")
end)

test("audio: footstep interval is faster when sprinting and silent when idle or airborne", function()
	eq(AudioLogic.footstepInterval(0), nil, "standing still")
	eq(AudioLogic.footstepInterval(0.5), nil, "almost still")
	eq(AudioLogic.footstepInterval(-5), nil, "negative speed")
	eq(AudioLogic.footstepInterval(8), 0.42, "slow mode walk")
	eq(AudioLogic.footstepInterval(16), 0.36, "normal walk speed 16")
	eq(AudioLogic.footstepInterval(24), 0.30, "sprint speed 24")
	eq(AudioLogic.footstepInterval(40), 0.30, "faster than sprint clamps")
	check(AudioLogic.footstepInterval(24) < AudioLogic.footstepInterval(16), "sprint steps faster than walk")
	local last = 1
	for speed = 8, 24 do
		local v = AudioLogic.footstepInterval(speed)
		check(v <= last, "interval must not rise with speed at " .. speed)
		last = v
	end

	local accum, play = AudioLogic.nextFootstep(0, 0.2, 16, true, true)
	eq(accum, 0.2, "accumulates while walking")
	eq(play, false, "no step yet")
	accum, play = AudioLogic.nextFootstep(0.3, 0.1, 16, true, true)
	eq(play, true, "step at the interval")
	check(accum < 0.36 and accum >= 0, "accumulator keeps the remainder")
	accum, play = AudioLogic.nextFootstep(0.3, 0.5, 16, false, true)
	eq(accum, 0, "not moving resets")
	eq(play, false, "not moving is silent")
	accum, play = AudioLogic.nextFootstep(0.3, 0.5, 16, true, false)
	eq(accum, 0, "airborne resets")
	eq(play, false, "airborne is silent")
	accum, play = AudioLogic.nextFootstep(0.3, 0.2, 24, true, true)
	eq(play, true, "sprint step at 0.30")
	check(accum < 0.3, "sprint remainder")
	accum, play = AudioLogic.nextFootstep(0, 0.05, 16, true, true)
	eq(play, false, "short frame does not step")
	eq(accum, 0.05, "short frame accumulates")
end)

-- ===== 6. Exported place scripts carry the audio wiring =====
local function readExtracted(rel)
	return fs.readFile(OUT_DIR .. rel)
end

local function contains(src, needle, label)
	check(string.find(src, needle, 1, true) ~= nil, label .. " missing: " .. needle)
end

test("audio: AudioController owns playback with groups, crossfade, pcall and log once", function()
	local src = readExtracted("ReplicatedStorage.AudioController.luau")
	contains(src, "SoundGroup", "controller groups")
	contains(src, "AudioLogic.CrossfadeSeconds", "controller crossfade")
	contains(src, "switchMusic(trackKey)", "controller single music switch")
	contains(src, "pcall", "controller pcall")
	contains(src, "logOnce", "controller log once")
	contains(src, "failed[key] = true", "controller skips failed asset")
	contains(src, "PreloadAsync", "controller asset load check")
	contains(src, "TreadmillTraining", "controller treadmill loop attribute")
	contains(src, "AudioCue", "controller cue remote")
	contains(src, "stopTransient", "controller stop on death/respawn")
	contains(src, "stopAll", "controller stop on leaving")
end)

test("audio: server scripts send guardian_alarm, card_lost, gate_locked, coin and buy/error cues", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'audioCueAll("guardian_alarm", g.pos)', "guardian alarm cue")
	contains(gs, 'audioCue(player, "card_lost")', "card lost cue")
	contains(gs, 'audioCue(player, "gate_locked"', "gate locked cue")
	contains(gs, 'audioCue(player, "coin")', "income coin cue")
	contains(gs, "SetAudioSettings.OnServerInvoke", "settings save handler")
	contains(gs, "audioMuted = data.audioMuted == true", "state muted")
	contains(gs, "audioVolume = AudioLogic.clampVolume(data.audioVolume)", "state volume")
	local ts = readExtracted("ServerScriptService.TreadmillServer.luau")
	contains(ts, 'fireAudioCue(player, if ok then "level_up" else "ui_error")', "treadmill prompt level up/error")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "api.sellUnit = function(player, uid)", "duplicate sell handler kept")
	contains(hs, "sellRemote.OnServerInvoke", "SellUnit remote kept")
end)

test("audio: HUD, movement, hatch and treadmill clients call the controller and keep hatch sounds", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'sfx("ui_click")', "HUD button click")
	contains(hud, 'sfx("ui_open")', "HUD panel open")
	contains(hud, 'sfx("ui_close")', "HUD panel close")
	contains(hud, 'sfx(if success then "ui_buy" else "ui_error")', "HUD buy/error")
	contains(hud, 'sfx(if action == "sell" then "coin" else "ui_click")', "HUD sell coin")
	contains(hud, 'elseif kind == "settings" then', "HUD settings panel")
	contains(hud, "changeAudioSettings = function(muted, musicBalance, effectsBalance, ambienceBalance)", "HUD settings save")
	contains(hud, "MusicSlider", "HUD music slider")
	contains(hud, "EffectsSlider", "HUD effects slider")
	contains(hud, "AmbienceSlider", "HUD ambience slider")
	contains(hud, "AudioController.playMusicMoment", "HUD pack moment")

	local mv = readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	contains(mv, 'sfxWorld("whoosh")', "sprint whoosh")
	contains(mv, 'sfxWorld("footstep")', "footstep hook")
	contains(mv, 'sfxWorld("land")', "land hook")
	contains(mv, "AudioLogic.nextFootstep", "footstep interval")

	local hc = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hc, "sounds.hum:Play()", "existing hatch hum sound")
	contains(hc, "ui.sounds.burst:Play()", "existing hatch burst sound")
	contains(hc, 'AudioController.playUI("ui_click")', "PULL button click")

	local tc = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	contains(tc, 'AudioController.playUI("ui_click")', "TRAIN button click")

	local gl = readExtracted("ReplicatedStorage.GameLogic.luau")
	local sl = readExtracted("ReplicatedStorage.SaveLogic.luau")
	contains(gl, 'require(ReplicatedStorage:WaitForChild("SaveLogic")).sanitize(saved)', "GameLogic sanitize delegates")
	contains(sl, "data.audioMuted = saved.audioMuted == true", "saved muted")
	contains(sl, "data.audioMusicVolume = clampNumber(saved.audioMusicVolume, 0, 1, 1)", "saved music balance")
	contains(sl, "data.audioEffectsVolume = clampNumber(saved.audioEffectsVolume, 0, 1, 1)", "saved effects balance")
	contains(sl, "data.audioAmbienceVolume = clampNumber(saved.audioAmbienceVolume, 0, 1, 1)", "saved ambience balance")
	local gc = readExtracted("ReplicatedStorage.GameConfig.luau")
	contains(gc, "GameConfig.AudioPlotZones", "plot zone config")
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
