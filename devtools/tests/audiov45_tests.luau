-- audiov45_tests.luau: 0.45.0 (Roblox v45) audio pass.
-- Run from devtools/:  lune run tests/audiov45_tests.luau
-- Covers: every referenced audio id exists in the place and is on the allow list,
-- loop lengths and file sizes within limits, the three volume sliders save and load,
-- the zone music crossfade state machine, and mute never changes speed or income.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra: { [string]: any }?)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path: string, env: any)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(name: string): string
	return fs.readFile(OUT_DIR .. name)
end

local passed, failed = 0, 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function check(cond: any, label: string)
	if not cond then
		error(label, 2)
	end
end

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, tolerance: number, label: string)
	if math.abs(actual - expected) > tolerance then
		error(string.format("%s: expected %.2f +/- %.2f, got %.2f", label, expected, tolerance, actual), 2)
	end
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
local QcAudioV81 = require("../qcaudiov81/QcAudioV81")
local allow = serde.decode("json", fs.readFile("../audio/audio_allow_list.json"))
local audit = serde.decode("json", fs.readFile("../audio/audit_v45.json"))

-- ===== 1. Referenced ids exist in the place and are on the allow list =====
local ALLOW_BY_ID = {}
local ALLOW_BY_SLOT = {}
for slot, entry in pairs(allow.sounds) do
	check(type(entry.id) == "string" and string.sub(entry.id, 1, 13) == "rbxassetid://", slot .. " id uri")
	ALLOW_BY_ID[entry.id] = { slot = slot, entry = entry }
	ALLOW_BY_SLOT[slot] = entry
	eq(entry.moderation, "Approved", slot .. " moderation")
end

local function collectPlaceAudioIds()
	local ids = {}
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local function scan(id: string)
		for assetId in string.gmatch(id, "rbxassetid://(%d+)") do
			ids[assetId] = true
		end
	end
	local function walk(inst: any)
		local ok, class = pcall(function()
			return inst.ClassName
		end)
		if ok then
			if class == "Script" or class == "LocalScript" or class == "ModuleScript" then
				local okSrc, source = pcall(function()
					return inst.Source
				end)
				if okSrc and type(source) == "string" then
					scan(source)
				end
			elseif class == "Sound" then
				local okId, soundId = pcall(function()
					return inst.SoundId
				end)
				if okId and type(soundId) == "string" then
					scan(soundId)
				end
			end
		end
		local okKids, kids = pcall(function()
			return inst:GetChildren()
		end)
		if okKids and type(kids) == "table" then
			for _, child in ipairs(kids) do
				walk(child)
			end
		end
	end
	walk(place)
	return ids
end

local PLACE_AUDIO_IDS = collectPlaceAudioIds()

local function referencedAudioIds()
	local refs = {}
	local function add(id: string, label: string)
		if type(id) ~= "string" or string.sub(id, 1, 13) ~= "rbxassetid://" then
			return
		end
		table.insert(refs, { id = id, label = label })
	end
	for slot, id in pairs(AudioLogic.SoundIds) do
		add(id, "AudioLogic.SoundIds." .. slot)
	end
	for slot, id in pairs(AudioLogic.SoundIdsV2) do
		add(id, "AudioLogic.SoundIdsV2." .. slot)
	end
	local hatch = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	local block = string.match(hatch, "local HATCH_IDS = {([^}]*)}")
	check(block ~= nil, "HATCH_IDS block in HatchClient")
	for key, id in string.gmatch(block, '(%w+) = "(rbxassetid://%d+)"') do
		if key == "Hum" or key == "Tick" or key == "Rattle" or key == "Rip" or key == "Burst" or key == "Appear" then
			add(id, "HatchClient.HATCH_IDS." .. key)
		end
	end
	add(GameConfig.RebirthSound, "GameConfig.RebirthSound")
	for slot, id in pairs(GameConfig.GuardianSounds or {}) do
		add(id, "GameConfig.GuardianSounds." .. slot)
	end
	return refs
end

test("ids: every audio id referenced by code exists in the place and is on the allow list", function()
	local refs = referencedAudioIds()
	check(#refs >= 39, "expected at least 39 audio references, got " .. tostring(#refs))
	local seen = {}
	for _, ref in ipairs(refs) do
		local digits = string.match(ref.id, "rbxassetid://(%d+)")
		check(digits ~= nil, ref.label .. " has digits")
		local entry = ALLOW_BY_ID[ref.id]
		check(entry ~= nil, ref.label .. " " .. ref.id .. " is not on audio/audio_allow_list.json")
		check(PLACE_AUDIO_IDS[digits] == true, ref.label .. " " .. ref.id .. " is not in Place1.rbxl")
		seen[ref.id] = true
	end
	-- Every allow-list id must be used by code (no dead ids on the list) and exist in the place.
	for id, entry in pairs(ALLOW_BY_ID) do
		local digits = string.match(id, "rbxassetid://(%d+)")
		check(PLACE_AUDIO_IDS[digits] == true, entry.slot .. " " .. id .. " is not in Place1.rbxl")
		check(seen[id] == true, entry.slot .. " " .. id .. " is on the allow list but not referenced")
	end
	eq(GameConfig.RebirthSound, "", "legacy RebirthSound id removed")
	for _, id in pairs(GameConfig.GuardianSounds or {}) do
		check(id == "" or ALLOW_BY_ID[id] ~= nil, "guardian sound on allow list: " .. tostring(id))
	end
end)

test("ids: allow list has 39 unique ids and matches the audit after table", function()
	local count = 0
	local afterBySlot = {}
	for _, row in ipairs(audit.after) do
		afterBySlot[row.slot] = row
	end
	for slot, entry in pairs(allow.sounds) do
		count += 1
		local row = afterBySlot[slot]
		check(row ~= nil, slot .. " missing from audit after table")
		eq(row.id, entry.id, slot .. " audit id")
		eq(row.fileSizeBytes, entry.fileSizeBytes, slot .. " audit size")
		eq(row.moderation, "Approved", slot .. " audit moderation")
		near(row.durationSeconds, entry.durationSeconds, 0.001, slot .. " audit duration")
		local qcGain = QcAudioV81.ExpectedGains[slot]
		local gain = AudioLogic.gainDbFor(slot)
		check(
			math.abs(gain - row.gainDb) <= 0.11 or (qcGain ~= nil and math.abs(gain - qcGain) <= 0.11),
			slot .. " gain matches the 0.45.0 audit table or the 0.81 family balance"
		)
	end
	eq(count, 39, "allow list count")
	eq(#audit.after, 39, "audit after count")
	eq(#audit.before, 39, "audit before count")
	eq(audit.pass, "0.45.0 (Roblox v45)", "audit pass")
	eq(allow.maxBytes, 3000000, "allow list byte cap")
	near(allow.maxLoopSeconds, 33.5, 0.001, "allow list loop cap")
end)

-- ===== 2. Loop lengths, file sizes and loudness limits =====
test("loops: all music loops are 33.5 s or less and under 3,000,000 bytes", function()
	local musicCount = 0
	for _, row in ipairs(audit.after) do
		if row.group == "music" then
			musicCount += 1
			check(row.loop == true, row.slot .. " is a loop")
			check(
				row.durationSeconds <= 33.5 + 1e-6,
				string.format("%s duration %.3f > 33.5 s", row.slot, row.durationSeconds)
			)
			check(row.fileSizeBytes < 3000000, string.format("%s size %d >= 3,000,000", row.slot, row.fileSizeBytes))
			check(row.peakDb <= -1.0 + 0.05, string.format("%s peak %.2f dBFS over -1", row.slot, row.peakDb))
			near(row.lufs, -16.0, 2.0, row.slot .. " loop loudness")
		end
	end
	check(musicCount >= 3, "music loop count")
	for _, slot in ipairs({ "base_loop", "zone_loop", "pack_open_loop" }) do
		local row = ALLOW_BY_SLOT[slot]
		check(row.durationSeconds <= 33.5, slot .. " main loop duration")
		check(row.fileSizeBytes < 3000000, slot .. " main loop size")
	end
	near(ALLOW_BY_SLOT.base_loop.durationSeconds, 33.0, 0.05, "base_loop is about 33 s")
	near(ALLOW_BY_SLOT.zone_loop.durationSeconds, 33.0, 0.05, "zone_loop is about 33 s")
	-- The old 45 s loops were 3,969,044 bytes each; the new ones must be smaller than the cap.
	check(ALLOW_BY_SLOT.base_loop.fileSizeBytes < 3000000, "base_loop under cap")
	check(ALLOW_BY_SLOT.zone_loop.fileSizeBytes < 3000000, "zone_loop under cap")
end)

test("loops: every other loop (short beds) is under 3,000,000 bytes and 33.5 s", function()
	for _, row in ipairs(audit.after) do
		if row.loop and row.group ~= "music" then
			check(row.durationSeconds <= 33.5, row.slot .. " short loop duration")
			check(row.fileSizeBytes < 3000000, row.slot .. " short loop size")
		end
	end
end)

test("effects: loudness is matched to -20 dBFS RMS with peaks at or under -1 dBFS", function()
	local effects = 0
	for _, row in ipairs(audit.after) do
		if row.group ~= "music" then
			effects += 1
			check(row.peakDb <= -1.0 + 0.05, string.format("%s peak %.2f over -1 dBFS", row.slot, row.peakDb))
			near(row.effectiveRmsDb, -20.0, 1.5, row.slot .. " matched loudness")
			-- No effect may be far louder than the rest (the old spread was 9.8 dB: ui_toggle vs rebirth).
			check(row.effectiveRmsDb >= -21.5 and row.effectiveRmsDb <= -19.5, row.slot .. " loudness window")
		end
	end
	check(effects >= 20, "effect count")
	eq(AudioLogic.EffectLoudnessTargetDb, -20.0, "loudness target")
	local auditProfile = math.abs(AudioLogic.gainDbFor("ui_toggle") - (-7.9)) <= 0.001
		and math.abs(AudioLogic.gainDbFor("guardian_growl") - (-7.5)) <= 0.001
		and math.abs(AudioLogic.gainDbFor("ui_click")) <= 0.001
	local qcProfile = math.abs(AudioLogic.gainDbFor("ui_toggle") - QcAudioV81.ExpectedGains.ui_toggle) <= 0.11
		and math.abs(AudioLogic.gainDbFor("guardian_growl") - QcAudioV81.ExpectedGains.guardian_growl) <= 0.11
		and math.abs(AudioLogic.gainDbFor("ui_click") - QcAudioV81.ExpectedGains.ui_click) <= 0.11
	check(auditProfile or qcProfile, "gain profile is either the 0.45.0 audit table or the 0.81 family balance, as a whole")
	near(AudioLogic.gainFor("ui_toggle"), 10 ^ (AudioLogic.gainDbFor("ui_toggle") / 20), 1e-9, "linear gain")
end)

-- ===== 3. Volume settings save and load =====
test("settings: three balance defaults and sanitize", function()
	local d = AudioLogic.defaultSettings()
	eq(d.audioMuted, false, "default muted")
	eq(d.audioVolume, 1, "default master")
	eq(d.audioMusicVolume, 1, "default music")
	eq(d.audioEffectsVolume, 1, "default effects")
	eq(d.audioAmbienceVolume, 1, "default ambience")
	local clean = AudioLogic.sanitizeSettings({
		audioMuted = false,
		audioMusicVolume = 0.2,
		audioEffectsVolume = 0.4,
		audioAmbienceVolume = 0.6,
	})
	eq(clean.audioMusicVolume, 0.2, "music saved")
	eq(clean.audioEffectsVolume, 0.4, "effects saved")
	eq(clean.audioAmbienceVolume, 0.6, "ambience saved")
	eq(clean.audioVolume, 1, "master stays 1")
	local clamped =
		AudioLogic.sanitizeSettings({ audioMusicVolume = 5, audioEffectsVolume = -2, audioAmbienceVolume = "loud" })
	eq(clamped.audioMusicVolume, 1, "music clamps high")
	eq(clamped.audioEffectsVolume, 0, "effects clamps low")
	eq(clamped.audioAmbienceVolume, 1, "bad ambience falls back to 1")
	local nan = AudioLogic.sanitizeSettings({ audioMusicVolume = 0 / 0 })
	eq(nan.audioMusicVolume, 1, "NaN music falls back to 1")
end)

test("settings: old save with one master volume migrates into the three sliders", function()
	local migrated = AudioLogic.sanitizeSettings({ audioMuted = true, audioVolume = 0.4 })
	eq(migrated.audioMuted, true, "mute kept")
	eq(migrated.audioVolume, 1, "legacy master resets to 1")
	eq(migrated.audioMusicVolume, 0.4, "legacy -> music")
	eq(migrated.audioEffectsVolume, 0.4, "legacy -> effects")
	eq(migrated.audioAmbienceVolume, 0.4, "legacy -> ambience")
	-- Explicit new fields win; a partly filled new save does not use the legacy master.
	local partial = AudioLogic.sanitizeSettings({ audioVolume = 0.3, audioMusicVolume = 0.9 })
	eq(partial.audioVolume, 0.3, "new save keeps master")
	eq(partial.audioMusicVolume, 0.9, "explicit music kept")
	eq(partial.audioEffectsVolume, 1, "missing effects defaults 1")
	eq(partial.audioAmbienceVolume, 1, "missing ambience defaults 1")
end)

test("settings: GameLogic save round trip keeps all three sliders and mute", function()
	local data = GameLogic.sanitizeData({
		coins = 500,
		speed = 1250,
		audioMuted = true,
		audioVolume = 1,
		audioMusicVolume = 0.3,
		audioEffectsVolume = 0.5,
		audioAmbienceVolume = 0.7,
	})
	eq(data.audioMuted, true, "mute saved")
	eq(data.audioMusicVolume, 0.3, "music saved")
	eq(data.audioEffectsVolume, 0.5, "effects saved")
	eq(data.audioAmbienceVolume, 0.7, "ambience saved")
	local reloaded = GameLogic.sanitizeData(data)
	eq(reloaded.audioMuted, true, "mute reloads")
	eq(reloaded.audioMusicVolume, 0.3, "music reloads")
	eq(reloaded.audioEffectsVolume, 0.5, "effects reloads")
	eq(reloaded.audioAmbienceVolume, 0.7, "ambience reloads")
	local legacy = GameLogic.sanitizeData({ audioVolume = 0.25 })
	eq(legacy.audioVolume, 1, "legacy master resets")
	eq(legacy.audioMusicVolume, 0.25, "legacy migrates to music")
	eq(legacy.audioEffectsVolume, 0.25, "legacy migrates to effects")
	eq(legacy.audioAmbienceVolume, 0.25, "legacy migrates to ambience")
	for _, field in ipairs({ "audioMusicVolume", "audioEffectsVolume", "audioAmbienceVolume" }) do
		eq(GameLogic.sanitizeData({ [field] = 9 })[field], 1, field .. " clamps high")
		eq(GameLogic.sanitizeData({ [field] = -9 })[field], 0, field .. " clamps low")
	end
end)

test("settings: SaveLogic schema, server handler and HUD carry the three sliders", function()
	local save = readExtracted("ReplicatedStorage.SaveLogic.luau")
	check(string.find(save, '"audioMusicVolume"', 1, true) ~= nil, "SaveLogic music field")
	check(string.find(save, '"audioEffectsVolume"', 1, true) ~= nil, "SaveLogic effects field")
	check(string.find(save, '"audioAmbienceVolume"', 1, true) ~= nil, "SaveLogic ambience field")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	check(
		string.find(
			gs,
			"SetAudioSettings.OnServerInvoke = function(player, muted, volume, musicBalance, effectsBalance, ambienceBalance)",
			1,
			true
		) ~= nil,
		"server accepts 5 args"
	)
	check(string.find(gs, "data.audioMusicVolume = clean.audioMusicVolume", 1, true) ~= nil, "server saves music")
	check(string.find(gs, "data.audioEffectsVolume = clean.audioEffectsVolume", 1, true) ~= nil, "server saves effects")
	check(
		string.find(gs, "data.audioAmbienceVolume = clean.audioAmbienceVolume", 1, true) ~= nil,
		"server saves ambience"
	)
	check(
		string.find(gs, "audioMusicVolume = AudioLogic.sanitizeSettings(data).audioMusicVolume", 1, true) ~= nil,
		"server pushes music"
	)
	local ng = readExtracted("ReplicatedStorage.NetGuard.luau")
	local schemaAt = string.find(ng, "local SCHEMAS", 1, true)
	check(schemaAt ~= nil, "NetGuard has a schema table")
	local specStart = string.find(ng, "SetAudioSettings = {", schemaAt, true)
	check(specStart ~= nil, "NetGuard has a SetAudioSettings schema")
	local specEnd = string.find(ng, "SetSlowMode = {", specStart, true)
	check(specEnd ~= nil, "NetGuard schema order")
	local spec = string.sub(ng, specStart, specEnd - 1)
	local _, kinds = string.gsub(spec, "Kind =", "Kind =")
	eq(kinds, 5, "NetGuard accepts five arguments")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	check(
		string.find(
			hud,
			"changeAudioSettings = function(muted, musicBalance, effectsBalance, ambienceBalance)",
			1,
			true
		) ~= nil,
		"HUD handler"
	)
	for _, name in ipairs({ "MusicSlider", "EffectsSlider", "AmbienceSlider", "MuteToggle" }) do
		check(string.find(hud, name, 1, true) ~= nil, "HUD widget " .. name)
	end
	check(string.find(hud, "SetAudioSettings:InvokeServer(", 1, true) ~= nil, "HUD saves through remote")
	local ac = readExtracted("ReplicatedStorage.AudioController.luau")
	check(string.find(ac, "AudioLogic.Groups.Ambience", 1, true) ~= nil, "Ambience sound group")
	check(string.find(ac, "AudioLogic.gainFor(key)", 1, true) ~= nil, "effect gain applied")
end)

test("settings: group volumes follow sliders and mute wins over every slider", function()
	local v = AudioLogic.balanceVolumes(false, 1, 1, 1, 1)
	near(v.Music, 0.35, 1e-9, "music full")
	near(v.UI, 0.6, 1e-9, "UI full")
	near(v.World, 0.7, 1e-9, "World full")
	near(v.Ambience, 0.5, 1e-9, "Ambience full")
	local half = AudioLogic.balanceVolumes(false, 1, 0.5, 0.25, 0.75)
	near(half.Music, 0.175, 1e-9, "music half")
	near(half.UI, 0.15, 1e-9, "UI quarter")
	near(half.World, 0.175, 1e-9, "World quarter")
	near(half.Ambience, 0.375, 1e-9, "ambience 75%")
	local zero = AudioLogic.balanceVolumes(false, 1, 0, 0, 0)
	eq(zero.Music, 0, "music zero")
	eq(zero.UI, 0, "UI zero")
	eq(zero.World, 0, "World zero")
	eq(zero.Ambience, 0, "ambience zero")
	for _, balance in ipairs({ 0, 0.5, 1 }) do
		local muted = AudioLogic.balanceVolumes(true, 1, balance, balance, balance)
		eq(muted.Music, 0, "muted music")
		eq(muted.UI, 0, "muted UI")
		eq(muted.World, 0, "muted World")
		eq(muted.Ambience, 0, "muted Ambience")
	end
	local settings = AudioLogic.sanitizeSettings({
		audioMuted = false,
		audioMusicVolume = 0.5,
		audioEffectsVolume = 0.5,
		audioAmbienceVolume = 0.5,
	})
	local fromSettings = AudioLogic.volumesForSettings(settings)
	near(fromSettings.Music, 0.175, 1e-9, "volumesForSettings music")
end)

-- ===== 4. Zone music crossfade state machine =====
test("crossfade: old loop fades out over 1.5 s while the new one fades in", function()
	eq(AudioLogic.CrossfadeSeconds, 1.5, "crossfade length")
	eq(AudioLogic.fadeVolume(0), 0, "fade start")
	eq(AudioLogic.fadeVolume(1), 1, "fade end")
	near(AudioLogic.fadeVolume(0.5), 0.5, 1e-9, "fade midpoint")
	local last = 0
	for i = 0, 100 do
		local v = AudioLogic.fadeVolume(i / 100)
		check(v >= last, "fade is monotonic")
		check(v >= 0 and v <= 1, "fade stays in 0..1")
		last = v
	end
	local mix = AudioLogic.newMix("zone_p1_loop")
	eq(mix.current, "zone_p1_loop", "initial track")
	eq(mix.tracks.zone_p1_loop.volume, 1, "initial volume")
	local actions = AudioLogic.startCrossfade(mix, "zone_p2_loop", 1.5)
	eq(#actions, 2, "two actions")
	eq(actions[1].key, "zone_p1_loop", "old fades out")
	eq(actions[1].kind, "fadeOut", "old action kind")
	eq(actions[1].to, 0, "old to 0")
	eq(actions[1].pauseAtEnd, true, "old paused at end")
	eq(actions[1].restart, false, "old does not restart")
	near(actions[1].seconds, 1.5, 1e-9, "old fade seconds")
	eq(actions[2].key, "zone_p2_loop", "new fades in")
	eq(actions[2].kind, "play", "new action kind")
	eq(actions[2].to, 1, "new to 1")
	eq(actions[2].restart, false, "new does not restart")
	near(actions[2].seconds, 1.5, 1e-9, "new fade seconds")
	eq(mix.active, true, "crossfade active")
	-- Halfway: both loops are partly audible, no jump.
	local events = AudioLogic.stepCrossfade(mix, 0.75)
	eq(#events, 0, "no events at halfway")
	check(mix.tracks.zone_p1_loop.volume > 0 and mix.tracks.zone_p1_loop.volume < 1, "old partly faded")
	check(mix.tracks.zone_p2_loop.volume > 0 and mix.tracks.zone_p2_loop.volume < 1, "new partly faded")
	near(mix.tracks.zone_p1_loop.volume, 0.5, 1e-9, "old half volume at midpoint")
	near(mix.tracks.zone_p2_loop.volume, 0.5, 1e-9, "new half volume at midpoint")
	-- End: old paused at 0, new playing at 1, state machine idle.
	events = AudioLogic.stepCrossfade(mix, 0.75)
	eq(#events, 1, "one pause event")
	eq(events[1], "zone_p1_loop", "old key paused")
	eq(mix.tracks.zone_p1_loop.state, "paused", "old paused")
	eq(mix.tracks.zone_p1_loop.volume, 0, "old silent")
	eq(mix.tracks.zone_p2_loop.state, "playing", "new playing")
	eq(mix.tracks.zone_p2_loop.volume, 1, "new full")
	eq(mix.active, false, "crossfade finished")
	eq(#AudioLogic.stepCrossfade(mix, 1), 0, "step after finish returns no events")
end)

test("crossfade: re-entry resumes the old loop and same-track switch does nothing (no restart)", function()
	local mix = AudioLogic.newMix("zone_p1_loop")
	AudioLogic.startCrossfade(mix, "zone_p2_loop", 1.5)
	AudioLogic.stepCrossfade(mix, 1.5)
	eq(mix.tracks.zone_p1_loop.state, "paused", "zone 1 paused while in zone 2")
	-- Same track: no actions, so the playing loop is not restarted.
	local same = AudioLogic.startCrossfade(mix, "zone_p2_loop", 1.5)
	eq(#same, 0, "same track gives no actions")
	-- Walk back into zone 1: it must resume, not play from the start.
	local back = AudioLogic.startCrossfade(mix, "zone_p1_loop", 1.5)
	eq(#back, 2, "two actions on re-entry")
	eq(back[1].key, "zone_p2_loop", "zone 2 fades out")
	eq(back[1].kind, "fadeOut", "zone 2 fade out")
	eq(back[2].key, "zone_p1_loop", "zone 1 fades back in")
	eq(back[2].kind, "resume", "zone 1 resumes (no restart)")
	eq(back[2].restart, false, "resume flag")
	eq(back[2].from, 0, "resume starts at 0")
	AudioLogic.stepCrossfade(mix, 1.5)
	eq(mix.tracks.zone_p1_loop.state, "playing", "zone 1 playing again")
	eq(mix.tracks.zone_p1_loop.volume, 1, "zone 1 full volume")
	eq(mix.tracks.zone_p2_loop.state, "paused", "zone 2 paused")
end)

test("crossfade: switching mid-fade starts from the current volume (no click, no jump)", function()
	local mix = AudioLogic.newMix("base_loop")
	AudioLogic.startCrossfade(mix, "zone_p1_loop", 1.5)
	AudioLogic.stepCrossfade(mix, 0.75)
	local oldVol = mix.tracks.base_loop.volume
	local newVol = mix.tracks.zone_p1_loop.volume
	near(oldVol, 0.5, 1e-9, "base mid fade")
	near(newVol, 0.5, 1e-9, "zone 1 mid fade")
	local actions = AudioLogic.startCrossfade(mix, "zone_p2_loop", 1.5)
	eq(#actions, 2, "two actions")
	eq(actions[1].key, "zone_p1_loop", "zone 1 fades out from its current volume")
	near(actions[1].from, newVol, 1e-9, "zone 1 fade starts at current volume")
	eq(actions[2].kind, "play", "zone 2 starts")
	AudioLogic.stepCrossfade(mix, 1.5)
	eq(mix.tracks.base_loop.state, "paused", "base paused after its fade")
	eq(mix.tracks.zone_p1_loop.state, "paused", "zone 1 paused")
	eq(mix.tracks.zone_p2_loop.state, "playing", "zone 2 playing")
	-- Non-zone switches keep the same machine (base <-> pack_open_loop).
	local actions2 = AudioLogic.startCrossfade(mix, "pack_open_loop", 1.5)
	eq(actions2[2].kind, "play", "pack moment plays")
	local actions3 = AudioLogic.startCrossfade(mix, "base_loop", 1.5)
	eq(actions3[2].kind, "resume", "base resumes after the moment")
end)

test("crossfade: bad inputs are safe", function()
	local mix = AudioLogic.newMix(nil)
	eq(#AudioLogic.startCrossfade(mix, nil, 1.5), 0, "nil target ignored")
	eq(#AudioLogic.startCrossfade(mix, "", 1.5), 0, "empty target ignored")
	eq(#AudioLogic.stepCrossfade(mix, 1), 0, "idle step safe")
	local mix2 = AudioLogic.newMix("base_loop")
	local actions = AudioLogic.startCrossfade(mix2, "zone_p1_loop", -5)
	eq(actions[1].seconds, 1.5, "bad seconds falls back to 1.5")
	AudioLogic.stepCrossfade(mix2, 0 / 0)
	eq(mix2.elapsed, 0, "NaN dt ignored")
	AudioLogic.stepCrossfade(mix2, 1.5)
	eq(mix2.tracks.zone_p1_loop.volume, 1, "completes after fallback duration")
end)

-- ===== 5. Mute never changes game state (speed or income) =====
test("mute: GameLogic keeps speed, income, rebirths and upgrades identical when muted", function()
	local base = {
		coins = 1234.5,
		speed = 560,
		rebirths = 3,
		audioVolume = 1,
		upgrades = { Treadmill = 4, Grip = 2, Luck = 1, Shelf = 3 },
	}
	local loud = GameLogic.sanitizeData(base)
	local mutedData = {}
	for k, v in pairs(base) do
		mutedData[k] = v
	end
	mutedData.audioMuted = true
	mutedData.audioMusicVolume = 0
	mutedData.audioEffectsVolume = 0
	mutedData.audioAmbienceVolume = 0
	local quiet = GameLogic.sanitizeData(mutedData)
	eq(quiet.audioMuted, true, "muted flag")
	eq(quiet.speed, loud.speed, "speed unchanged by mute")
	eq(quiet.coins, loud.coins, "coins unchanged by mute")
	eq(quiet.rebirths, loud.rebirths, "rebirths unchanged by mute")
	eq(quiet.upgrades.Treadmill, loud.upgrades.Treadmill, "treadmill level unchanged by mute")
	eq(quiet.upgrades.Grip, loud.upgrades.Grip, "grip unchanged by mute")
	eq(quiet.upgrades.Luck, loud.upgrades.Luck, "luck unchanged by mute")
	eq(quiet.upgrades.Shelf, loud.upgrades.Shelf, "shelf unchanged by mute")
	eq(quiet.slowMode, loud.slowMode, "slow mode unchanged by mute")
end)

test("mute: settings handlers only touch sound, never speed or income", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local handler = string.match(gs, "SetAudioSettings.OnServerInvoke = function%(.-\nend\n")
	check(handler ~= nil, "SetAudioSettings handler found")
	for _, forbidden in ipairs({
		"WalkSpeed",
		"speed",
		"Speed",
		"coins",
		"Coins",
		"income",
		"Income",
		"rebirth",
		"Rebirth",
	}) do
		check(string.find(handler, forbidden, 1, true) == nil, "SetAudioSettings handler must not touch " .. forbidden)
	end
	local ac = readExtracted("ReplicatedStorage.AudioController.luau")
	local apply = string.match(ac, "function AudioController.applySettings%(.-\nend\n")
	check(apply ~= nil, "applySettings found")
	for _, forbidden in ipairs({ "WalkSpeed", "coins", "SoundService", "TimePosition" }) do
		check(string.find(apply, forbidden, 1, true) == nil, "applySettings must not touch " .. forbidden)
	end
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	local change = string.match(hud, "changeAudioSettings = function%(.-\nend\n")
	check(change ~= nil, "HUD changeAudioSettings found")
	for _, forbidden in ipairs({ "WalkSpeed", "coins" }) do
		check(string.find(change, forbidden, 1, true) == nil, "HUD handler must not touch " .. forbidden)
	end
	check(
		string.find(change, "state.audioMuted = clean.audioMuted", 1, true) ~= nil,
		"HUD writes mute only to audio state"
	)
	check(
		string.find(change, "state.audioMusicVolume = clean.audioMusicVolume", 1, true) ~= nil,
		"HUD writes music only to audio state"
	)
	-- SLOW MODE walk speed and movement stay untouched in 0.45.0.
	local config = readExtracted("ReplicatedStorage.GameConfig.luau")
	check(string.find(config, 'GameConfig.Version = "0.106.0"', 1, true) ~= nil, "version 0.106.0")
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
