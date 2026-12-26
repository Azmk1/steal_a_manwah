--!strict
-- musicv73_tests.luau: 0.73.0 (Roblox v65) Zone Music Loop Pass.
-- Run from devtools/:  lune run tests/musicv73_tests.luau
-- Covers: six zone music ids (manifest, allow list, AudioLogic, place), the place Sound per zone,
-- only one music track plays at a time, a zone change crossfades and stops the old track,
-- mute and volume 0 silence music, focus pause/resume, SLOW MODE, and the real file checks on
-- every uploaded OGG (format, 60-90 s, -18 LUFS, peak under -1.5 dBFS, loop seam).

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"
local AUDIO_DIR = "../audio/"
local V73_DIR = "../audio/v73/"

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

local function contains(haystack: string, needle: string, label: string)
	if string.find(haystack, needle, 1, true) == nil then
		error(label .. ": missing '" .. needle .. "'", 2)
	end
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
local modules = {}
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
modules.AudioLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.AudioLogic.luau",
	sandbox({
		game = serviceStub,
		require = function(name)
			return modules[name]
		end,
	})
)
local GameConfig = modules.GameConfig
local AudioLogic = modules.AudioLogic

local ZONES = {
	{ zone = "p1", slot = "zone_p1_music", title = "The Sound of Your Heart", accent = "#FF8A2B" },
	{ zone = "p2", slot = "zone_p2_music", title = "Lookism", accent = "#00D4FF" },
	{ zone = "p3", slot = "zone_p3_music", title = "Wind Breaker", accent = "#C8F53A" },
	{ zone = "p4", slot = "zone_p4_music", title = "Noblesse", accent = "#5B33D6" },
	{ zone = "p5", slot = "zone_p5_music", title = "Tower of God", accent = "#14C7B0" },
	{ zone = "p6", slot = "zone_p6_music", title = "Solo Leveling", accent = "#F0384B" },
}

local function equalModeration(entry: any, label: string)
	if entry.moderation ~= "Approved" then
		error(label .. " moderation not Approved yet: " .. tostring(entry.moderation), 2)
	end
end

-- ===== 1. Asset ids are present for all six zones =====
test("ids: asset ids exist for all six zones in the manifest, audio manifest and allow list", function()
	check(fs.isFile(AUDIO_DIR .. "asset_ids_v73.json"), "audio/asset_ids_v73.json missing")
	local doc = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids_v73.json"))
	eq(doc.release, "0.73.0 (Roblox v65)", "manifest release")
	eq(doc.uploadedCount, 6, "manifest uploaded count")
	local allow = serde.decode("json", fs.readFile(AUDIO_DIR .. "audio_allow_list_v73.json"))
	local audioManifest = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids.json"))
	check(type(audioManifest.musicV73Loops) == "table", "audio/asset_ids.json has musicV73Loops")
	local seen: { [string]: boolean } = {}
	for _, z in ipairs(ZONES) do
		local entry = doc.slots[z.slot]
		check(type(entry) == "table", z.slot .. " missing from asset_ids_v73.json")
		check(type(entry.assetId) == "string" and string.match(entry.assetId, "^%d+$") ~= nil, z.slot .. " assetId")
		eq(entry.rbxAssetId, "rbxassetid://" .. entry.assetId, z.slot .. " rbxAssetId")
		eq(entry.assetType, "Audio", z.slot .. " assetType")
		eq(entry.groupId, "5809182", z.slot .. " creator group")
		eq(entry.zone, z.zone, z.slot .. " zone")
		eq(entry.zoneTitle, z.title, z.slot .. " zone title")
		eq(entry.accent, z.accent, z.slot .. " zone accent")
		eq(entry.loop, true, z.slot .. " loop flag")
		equalModeration(entry, z.slot)
		check(not seen[entry.assetId], z.slot .. " duplicate asset id")
		seen[entry.assetId] = true
		local allowEntry = allow.sounds[z.slot]
		check(type(allowEntry) == "table", z.slot .. " missing from audio_allow_list_v73.json")
		eq(allowEntry.id, entry.rbxAssetId, z.slot .. " allow list id")
		eq(allowEntry.moderation, "Approved", z.slot .. " allow list moderation")
		eq(allowEntry.zoneTitle, z.title, z.slot .. " allow list title")
		eq(allowEntry.accent, z.accent, z.slot .. " allow list accent")
		eq(audioManifest.musicV73Loops[z.slot], entry.rbxAssetId, z.slot .. " audio/asset_ids.json musicV73Loops")
		eq(AudioLogic.SoundIdsV73[z.slot], entry.rbxAssetId, z.slot .. " AudioLogic.SoundIdsV73")
		eq(AudioLogic.soundIdFor(z.slot), entry.rbxAssetId, z.slot .. " soundIdFor")
		eq(AudioLogic.ZoneLoopTracks[tonumber(string.sub(z.zone, 2, 2)) :: any], z.slot, z.slot .. " ZoneLoopTracks")
		eq(AudioLogic.isMusicTrack(z.slot), true, z.slot .. " isMusicTrack")
		eq(AudioLogic.isLoop(z.slot), true, z.slot .. " isLoop")
		eq(AudioLogic.isZoneMusicTrack(z.slot), true, z.slot .. " isZoneMusicTrack")
	end
	eq(allow.version, "0.73.0 (Roblox v65)", "allow list version")
	eq(doc.build and doc.build.zone_p1_music ~= nil, true, "manifest keeps the build numbers")
end)

test("ids: every zone maps to its own music track and falls back to the old zone loop", function()
	for _, z in ipairs(ZONES) do
		local track = AudioLogic.musicTrackForPosition(-183.5, 0)
		check(type(track) == "string", "track for " .. z.slot)
	end
	eq(AudioLogic.musicTrackForPosition(-183.5, 277), "zone_p1_music", "zone 1 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, 100), "zone_p2_music", "zone 2 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -123), "zone_p3_music", "zone 3 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -323), "zone_p4_music", "zone 4 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -523), "zone_p5_music", "zone 5 lane")
	eq(AudioLogic.musicTrackForPosition(-183.5, -723), "zone_p6_music", "zone 6 lane")
	eq(AudioLogic.musicTrackForPosition(-188, 416), "base_loop", "safe yard")
	eq(AudioLogic.musicTrackForPosition(-200, 705), "base_loop", "plot")
	eq(AudioLogic.fallbackTrackFor("zone_p4_music"), "zone_p4_loop", "v73 loop falls back to the same zone old loop")
	eq(AudioLogic.fallbackTrackFor("zone_p4_loop"), "zone_loop", "old loop falls back to the single zone_loop")
	eq(AudioLogic.fallbackTrackFor("base_loop"), "base_loop", "other tracks unchanged")
end)

-- ===== 2. The place: one Sound per zone under SoundService =====
test("place: SoundService holds one Sound per zone with the right id, Looped and Music group", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local soundService = place:FindFirstChild("SoundService")
	check(soundService ~= nil, "SoundService missing")
	local musicGroup = soundService:FindFirstChild("Music")
	check(musicGroup ~= nil and musicGroup.ClassName == "SoundGroup", "Music SoundGroup missing")
	local doc = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids_v73.json"))
	local count = 0
	for _, child in ipairs(soundService:GetChildren()) do
		if child.ClassName == "Sound" then
			count += 1
		end
	end
	eq(count, 6, "exactly six Sounds under SoundService")
	for _, z in ipairs(ZONES) do
		local snd = soundService:FindFirstChild("SamMusic_" .. z.slot)
		check(snd ~= nil, "SoundService." .. "SamMusic_" .. z.slot .. " missing")
		eq(snd.ClassName, "Sound", z.slot .. " class")
		eq(snd.SoundId, doc.slots[z.slot].rbxAssetId, z.slot .. " SoundId")
		eq(snd.Looped, true, z.slot .. " Looped")
		eq(snd.Volume, 0, z.slot .. " starts silent")
		eq(snd.SoundGroup, musicGroup, z.slot .. " SoundGroup Music")
	end
	eq(soundService:GetAttribute("MusicV73"), true, "SoundService MusicV73 marker")
	local logic = readExtracted("ReplicatedStorage.AudioLogic.luau")
	for _, z in ipairs(ZONES) do
		contains(logic, doc.slots[z.slot].rbxAssetId, "place AudioLogic " .. z.slot .. " id")
	end
	eq(GameConfig.Version, "0.123.0", "GameConfig.Version")
end)

test("place: AudioController reuses the placed zone Sounds, pauses other tracks, focus and SLOW MODE wired", function()
	local ac = readExtracted("ReplicatedStorage.AudioController.luau")
	contains(ac, 'FindFirstChild("SamMusic_" .. key)', "reuses the placed Sound under SoundService")
	contains(ac, 'SoundService:FindFirstChild("SamMusic_" .. key)', "looks up the placed Sound by name")
	contains(ac, "AudioLogic.SoundIdsV73", "preloads v73 ids")
	-- Pause on focus loss, resume on focus gain.
	contains(ac, 'GetService("UserInputService")', "UserInputService")
	contains(ac, "UserInputService.WindowFocused", "WindowFocused")
	contains(ac, "UserInputService.WindowFocusReleased", "WindowFocusReleased")
	contains(ac, "pauseMusicForFocus", "focus pause handler")
	contains(ac, "resumeMusicForFocus", "focus resume handler")
	contains(ac, "sound:Pause()", "pauses on focus loss")
	contains(ac, "sound:Resume()", "resumes on focus gain")
	-- A zone change pauses any other playing music track, so two never stay playing.
	contains(ac, "a zone change must never leave two tracks playing", "single-track guard comment")
	contains(ac, "otherSound:Pause()", "pauses a leftover playing track")
	-- SLOW MODE goes through the pure helper (zone music -> base_loop) and never stops music.
	contains(ac, "AudioLogic.applySlowMode(track, player:GetAttribute(\"SlowMode\") == true)", "SLOW MODE helper")
	contains(ac, "AudioController.setMusicTrack(track)", "slow mode still sets music")
	-- Mute and volume use the Music SoundGroup.
	contains(ac, "musicGroup.Volume = volumes.Music", "Music group volume")
	-- Fallback chain: v73 -> old zone loop -> zone_loop.
	contains(ac, 'track = AudioLogic.fallbackTrackFor(track)', "fallback step 1")
	contains(ac, 'track = "zone_loop"', "fallback step 2")
	-- No restart on resume (Pause/Resume, never Stop on the current track).
	local guardAt = string.find(ac, "a zone change must never leave two tracks playing", 1, true)
	check(guardAt ~= nil, "zone-change guard found")
	local guardEnd = string.find(ac, "sound.Volume = action.from", guardAt :: number, true)
	check(guardEnd ~= nil, "zone-change guard end found")
	local guard = string.sub(ac, guardAt :: number, guardEnd :: number)
	contains(guard, "otherSound:Pause()", "leftover track paused")
	contains(guard, "sound:Resume()", "resumes from the paused position")
	contains(guard, "sound:Play()", "plays a fresh track")
	check(string.find(guard, "Stop()", 1, true) == nil, "a zone change must not Stop the track")
	check(string.find(guard, ":Play()", 1, true) ~= nil, "play path")
end)

-- ===== 3. Only one music track at a time =====
test("single track: a zone change crossfades 1.5 s and pauses the old track at volume 0", function()
	eq(AudioLogic.CrossfadeSeconds, 1.5, "crossfade length")
	for i = 1, #ZONES do
		local from = ZONES[i].slot
		local to = ZONES[(i % #ZONES) + 1].slot
		local mix = AudioLogic.newMix(from)
		local actions = AudioLogic.startCrossfade(mix, to, AudioLogic.CrossfadeSeconds)
		eq(#actions, 2, from .. " -> " .. to .. " two actions")
		eq(actions[1].key, from, "old key")
		eq(actions[1].kind, "fadeOut", "old fades out")
		eq(actions[1].to, 0, "old to 0")
		eq(actions[1].pauseAtEnd, true, "old pauses at end")
		near(actions[1].seconds, 1.5, 1e-9, "old fade seconds")
		eq(actions[2].key, to, "new key")
		eq(actions[2].kind, "play", "new plays")
		eq(actions[2].to, 1, "new to 1")
		near(actions[2].seconds, 1.5, 1e-9, "new fade seconds")
		eq(AudioLogic.onlyOneMusicTrack(mix), true, "crossfade in progress is allowed")
		-- Halfway: the old track is already quieter than the new one.
		AudioLogic.stepCrossfade(mix, 0.75)
		check(mix.tracks[from].volume < 0.6 and mix.tracks[to].volume > 0.4, "mid crossfade levels")
		check(mix.tracks[from].volume + mix.tracks[to].volume > 0.9, "crossfade has no silent hole")
		-- End: old paused at 0, only the new track plays.
		local events = AudioLogic.stepCrossfade(mix, 0.75)
		eq(#events, 1, "one pause event")
		eq(events[1], from, "old paused")
		eq(mix.tracks[from].state, "paused", "old state paused")
		eq(mix.tracks[from].volume, 0, "old volume 0")
		eq(mix.tracks[to].state, "playing", "new playing")
		eq(mix.tracks[to].volume, 1, "new volume 1")
		local playing = AudioLogic.playingTrackKeys(mix)
		eq(#playing, 1, "one playing track")
		eq(playing[1], to, "the new zone track is the only one playing")
		eq(AudioLogic.onlyOneMusicTrack(mix), true, "only one music track after the change")
		eq(mix.tracks[from].state ~= "playing", true, "old track is not playing")
	end
end)

test("single track: rapid zone changes and mid-fade switches never leave two tracks playing", function()
	local mix = AudioLogic.newMix("zone_p1_music")
	AudioLogic.startCrossfade(mix, "zone_p2_music", 1.5)
	AudioLogic.stepCrossfade(mix, 0.5)
	-- Jump before the first fade ends: zone 3 becomes the only fade-in, zone 1 and zone 2 pause.
	local actions = AudioLogic.startCrossfade(mix, "zone_p3_music", 1.5)
	eq(actions[1].key, "zone_p2_music", "zone 2 fades out from its current level")
	eq(actions[2].key, "zone_p3_music", "zone 3 fades in")
	AudioLogic.stepCrossfade(mix, 0.3)
	AudioLogic.startCrossfade(mix, "zone_p4_music", 1.5)
	AudioLogic.stepCrossfade(mix, 1.5)
	eq(AudioLogic.onlyOneMusicTrack(mix), true, "only one track after rapid changes")
	local playing = AudioLogic.playingTrackKeys(mix)
	eq(#playing, 1, "one playing track after rapid changes")
	eq(playing[1], "zone_p4_music", "zone 4 is the survivor")
	for _, z in ipairs({ "zone_p1_music", "zone_p2_music", "zone_p3_music" }) do
		eq(mix.tracks[z].state, "paused", z .. " paused")
		eq(mix.tracks[z].volume, 0, z .. " silent")
	end
	-- Walking back to zone 1 resumes it (no restart) and still leaves one track.
	local back = AudioLogic.startCrossfade(mix, "zone_p1_music", 1.5)
	eq(back[2].kind, "resume", "zone 1 resumes")
	eq(back[2].restart, false, "no restart")
	AudioLogic.stepCrossfade(mix, 1.5)
	eq(AudioLogic.onlyOneMusicTrack(mix), true, "only one track after walking back")
	eq(AudioLogic.playingTrackKeys(mix)[1], "zone_p1_music", "zone 1 playing")
end)

test("single track: SLOW MODE swaps zone music for base_loop and still leaves one track", function()
	for _, z in ipairs(ZONES) do
		eq(AudioLogic.applySlowMode(z.slot, true), "base_loop", z.slot .. " under SLOW MODE")
		eq(AudioLogic.applySlowMode(z.slot, false), z.slot, z.slot .. " without SLOW MODE")
	end
	eq(AudioLogic.applySlowMode("base_loop", true), "base_loop", "base stays base")
	eq(AudioLogic.applySlowMode(nil, true), nil, "nil safe")
	local mix = AudioLogic.newMix("zone_p1_music")
	local actions = AudioLogic.startCrossfade(mix, AudioLogic.applySlowMode("zone_p2_music", true), 1.5)
	eq(actions[2].key, "base_loop", "SLOW MODE switches to base_loop")
	AudioLogic.stepCrossfade(mix, 1.5)
	eq(AudioLogic.onlyOneMusicTrack(mix), true, "one track in SLOW MODE")
	eq(mix.tracks.zone_p1_music.state, "paused", "zone 1 paused in SLOW MODE")
end)

-- ===== 4. Mute and volume 0 silence music =====
test("mute: mute silences the Music group and the zone music", function()
	local muted = AudioLogic.balanceVolumes(true, 1, 1, 1, 1)
	eq(muted.Music, 0, "muted Music group volume")
	local settings = AudioLogic.sanitizeSettings({ audioMuted = true, audioMusicVolume = 1 })
	eq(AudioLogic.volumesForSettings(settings).Music, 0, "muted settings Music")
	eq(AudioLogic.effectiveVolume(AudioLogic.Defaults.MusicVolume, true, 1), 0, "effectiveVolume muted")
	local ac = readExtracted("ReplicatedStorage.AudioController.luau")
	contains(ac, "volumes = AudioLogic.volumesForSettings(settings)", "controller uses settings volumes")
	contains(ac, "musicGroup.Volume = volumes.Music", "mute/volume reach the Music group")
end)

test("volume: Music slider 0 and master volume 0 silence music, half volume halves it", function()
	eq(AudioLogic.balanceVolumes(false, 1, 0, 1, 1).Music, 0, "music slider 0")
	eq(AudioLogic.balanceVolumes(false, 0, 1, 1, 1).Music, 0, "master volume 0")
	near(AudioLogic.balanceVolumes(false, 1, 0.5, 1, 1).Music, 0.175, 1e-9, "music slider 0.5")
	local s0 = AudioLogic.sanitizeSettings({ audioMusicVolume = 0 })
	eq(AudioLogic.volumesForSettings(s0).Music, 0, "saved music volume 0")
	local sNaN = AudioLogic.sanitizeSettings({ audioMusicVolume = 0 / 0 })
	near(AudioLogic.volumesForSettings(sNaN).Music, AudioLogic.Defaults.MusicVolume, 1e-9, "NaN falls back")
end)

-- ===== 5. Real file checks: every uploaded OGG (format, length, loudness, peak, seam) =====
local function run(cmd: string, args: { string })
	local res = process.exec(cmd, args)
	if not res.ok then
		error(cmd .. " failed: " .. tostring(res.stderr), 2)
	end
	return res
end

-- Decode the seam numbers from raw f32le stereo samples.
local function seamFromFloatBytes(raw: any): { [string]: number }
	local bytes = if type(raw) == "string" then (buffer.fromstring(raw) :: any) else raw
	local nSamples = buffer.len(bytes) / 8
	check(nSamples > 1000, "too few decoded samples")
	local function l(i: number)
		return buffer.readf32(bytes, i * 8)
	end
	local function r(i: number)
		return buffer.readf32(bytes, i * 8 + 4)
	end
	local last = nSamples - 1
	local seamJump = math.max(math.abs(l(0) - l(last)), math.abs(r(0) - r(last)))
	local edge = math.min(88, math.floor(nSamples / 4)) -- 2 ms at 44.1 kHz
	local localMax = 0
	for i = 2, edge do
		-- Skip the step right after sample 0: a click at sample 0 also makes that step big,
		-- so it cannot be used as the "natural" baseline.
		local a = math.max(math.abs(l(i) - l(i - 1)), math.abs(r(i) - r(i - 1)))
		local j = last - i
		local b = math.max(math.abs(l(j + 1) - l(j)), math.abs(r(j + 1) - r(j)))
		localMax = math.max(localMax, a, b)
	end
	-- RMS around the seam (10 ms each side) and of the whole track (strided sample).
	local w = 441
	local sum = 0
	local count = 0
	for i = 0, w - 1 do
		local a = last - i
		sum += l(a) * l(a) + r(a) * r(a)
		sum += l(i) * l(i) + r(i) * r(i)
		count += 4
	end
	local seamRms = math.sqrt(sum / count)
	local total = 0
	local countAll = 0
	for i = 0, nSamples - 1, 53 do
		total += l(i) * l(i) + r(i) * r(i)
		countAll += 2
	end
	local trackRms = math.sqrt(total / countAll)
	local function db(v: number): number
		return 20 * math.log10(math.max(v, 1e-12))
	end
	return {
		samples = nSamples,
		seamJumpDb = db(seamJump),
		localMaxDb = db(localMax),
		ratio = seamJump / math.max(localMax, 1e-12),
		seamRmsDb = db(seamRms),
		trackRmsDb = db(trackRms),
		gapDb = db(seamRms) - db(trackRms),
	}
end

test("seam check: the detector catches a click and a gap, and passes a smooth loop", function()
	local smooth = buffer.create(8820 * 8)
	for i = 0, 8819 do
		local v = 0.2 * math.cos(2 * math.pi * 20 * i / 8820)
		buffer.writef32(smooth, i * 8, v)
		buffer.writef32(smooth, i * 8 + 4, v)
	end
	local okSmooth = seamFromFloatBytes(buffer.tostring(smooth))
	check(okSmooth.ratio <= 1.02, "smooth loop ratio " .. tostring(okSmooth.ratio))
	check(okSmooth.gapDb >= -3.0, "smooth loop gap " .. tostring(okSmooth.gapDb))
	local click = buffer.create(8820 * 8)
	for i = 0, 8819 do
		local v = 0.2 * math.cos(2 * math.pi * 20 * i / 8820)
		if i == 0 then
			v = 0.75
		end
		buffer.writef32(click, i * 8, v)
		buffer.writef32(click, i * 8 + 4, v)
	end
	local badClick = seamFromFloatBytes(buffer.tostring(click))
	check(badClick.ratio > 1.02, "click fixture must be caught, ratio " .. tostring(badClick.ratio))
	local gap = buffer.create(8820 * 8)
	for i = 0, 8819 do
		local v = 0.2 * math.cos(2 * math.pi * 20 * i / 8820)
		if i < 500 or i > 8819 - 500 then
			v = 0
		end
		buffer.writef32(gap, i * 8, v)
		buffer.writef32(gap, i * 8 + 4, v)
	end
	local badGap = seamFromFloatBytes(buffer.tostring(gap))
	check(badGap.gapDb < -3.0, "gap fixture must be caught, gap " .. tostring(badGap.gapDb))
end)

test("files: every uploaded OGG is 44.1 kHz stereo Vorbis, 60-90 s, -18 LUFS, peak under -1.5 dBFS, seamless loop", function()
	local doc = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids_v73.json"))
	local allow = serde.decode("json", fs.readFile(AUDIO_DIR .. "audio_allow_list_v73.json"))
	for _, z in ipairs(ZONES) do
		local slot = z.slot
		local path = V73_DIR .. slot .. ".ogg"
		check(fs.isFile(path), "missing " .. path)
		local entry = doc.slots[slot]
		local allowEntry = allow.sounds[slot]
		local size = fs.metadata(path).size
		eq(size, entry.fileSizeBytes, slot .. " file size matches the manifest")
		eq(size, allowEntry.fileSizeBytes, slot .. " file size matches the allow list")
		-- Container / codec facts from ffprobe.
		local probe = run("ffprobe", {
			"-v", "error", "-select_streams", "a:0", "-show_entries",
			"stream=codec_name,sample_rate,channels:format=duration,format_name,size", "-of", "json", path,
		})
		local info = serde.decode("json", probe.stdout)
		local stream = info.streams[1]
		eq(stream.codec_name, "vorbis", slot .. " codec vorbis")
		eq(tonumber(stream.sample_rate), 44100, slot .. " sample rate")
		eq(tonumber(stream.channels), 2, slot .. " stereo")
		contains(info.format.format_name, "ogg", slot .. " OGG container")
		local duration = tonumber(info.format.duration)
		check(duration >= 60.0 and duration <= 90.0, string.format("%s duration %.3f s outside 60-90 s", slot, duration))
		near(duration, entry.durationSeconds, 0.05, slot .. " manifest duration")
		-- Loudness and true peak from ffmpeg ebur128 on the uploaded OGG.
		local loud = run("ffmpeg", { "-hide_banner", "-nostats", "-i", path, "-filter_complex", "ebur128=peak=true", "-f", "null", "-" })
		local lufs, truePeak
		local inSummary = false
		for line in string.gmatch(loud.stderr, "[^\n]+") do
			if string.find(line, "Summary:", 1, true) then
				inSummary = true
			end
			local s = string.match(line, "^%s*(.-)%s*$")
			if inSummary and string.sub(s, 1, 2) == "I:" then
				lufs = tonumber(string.match(s, "I:%s*([%-%d%.]+)"))
			end
			if inSummary and string.sub(s, 1, 5) == "Peak:" then
				truePeak = tonumber(string.match(s, "Peak:%s*([%-%d%.]+)"))
			end
		end
		check(lufs ~= nil, slot .. " integrated LUFS measured")
		check(truePeak ~= nil, slot .. " true peak measured")
		near(lufs :: number, -18.0, 0.3, slot .. " -18 LUFS target")
		near(lufs :: number, entry.loudnessLufs, 0.1, slot .. " manifest LUFS")
		check((truePeak :: number) <= -1.5, string.format("%s true peak %.2f dBFS over -1.5", slot, truePeak :: number))
		-- Sample peak from volumedetect.
		local vol = run("ffmpeg", { "-hide_banner", "-nostats", "-i", path, "-af", "volumedetect", "-f", "null", "-" })
		local maxVol = tonumber(string.match(vol.stderr, "max_volume:%s*([%-%d%.]+)"))
		check(maxVol ~= nil, slot .. " sample peak measured")
		check((maxVol :: number) <= -1.5, string.format("%s sample peak %.2f dBFS over -1.5", slot, maxVol :: number))
		near(maxVol :: number, entry.samplePeakDb, 0.2, slot .. " manifest sample peak")
		-- Seam: decode the uploaded OGG and compare the last sample with the first.
		local raw = "/tmp/sam_music_v73_" .. slot .. ".f32"
		run("ffmpeg", { "-y", "-hide_banner", "-loglevel", "error", "-i", path, "-f", "f32le", "-acodec", "pcm_f32le", "-ac", "2", "-ar", "44100", raw })
		local seam = seamFromFloatBytes(fs.readFile(raw))
		pcall(fs.removeFile, raw)
		near(seam.samples, math.floor(duration * 44100 + 0.5), 2048, slot .. " decoded sample count")
		check(seam.ratio <= 1.02, string.format("%s loop seam click: jump %.2f dBFS vs local step %.2f dBFS (ratio %.2f)", slot, seam.seamJumpDb, seam.localMaxDb, seam.ratio))
		check(seam.gapDb >= -3.0, string.format("%s loop seam gap: seam window %.2f dB vs track %.2f dB (gap %.2f dB)", slot, seam.seamRmsDb, seam.trackRmsDb, seam.gapDb))
		-- Build report matches the measured seam.
		local b = doc.build[slot]
		check(type(b) == "table" and type(b.seam) == "table", slot .. " build numbers in manifest")
		near(b.seam.seamJumpDb, seam.seamJumpDb, 0.1, slot .. " seam jump matches the build report")
		near(b.seam.seamStepRatio, seam.ratio, 0.02, slot .. " seam ratio matches the build report")
		check(math.abs(b.seam.gapDb - seam.gapDb) <= 0.3, slot .. " seam gap matches the build report")
	end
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
