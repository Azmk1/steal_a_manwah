-- AudioLogic: pure values and helpers for the client audio controller (AudioController).
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- Sound ids come from audio/asset_ids.json, audio/asset_ids_v2.json and audio/asset_ids_v73.json (creator group 5809182).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local AudioLogic = {}

-- ===== Sound ids: the single module table, built from audio/asset_ids.json =====
AudioLogic.SoundIds = {
	base_loop = "rbxassetid://124167503256989",
	zone_loop = "rbxassetid://121386713840481",
	pack_open_loop = "rbxassetid://125586466564693",
	ui_click = "rbxassetid://83071040334733",
	ui_open = "rbxassetid://73643115087318",
	ui_close = "rbxassetid://81934629983940",
	ui_buy = "rbxassetid://128119841648721",
	ui_error = "rbxassetid://135907174389361",
	coin = "rbxassetid://102556437726392",
	whoosh = "rbxassetid://114293279859922",
	footstep = "rbxassetid://102526574661641",
	guardian_alarm = "rbxassetid://135109421614413",
	land = "rbxassetid://137164786551434",
	card_lost = "rbxassetid://82976269865078",
	gate_locked = "rbxassetid://103976142338017",
	treadmill_loop = "rbxassetid://82473455706804",
}

-- ===== Sound ids v2 (audio/asset_ids_v2.json, same creator group 5809182) =====
-- Six zone music loops, hatch / rebirth / level-up stingers, the mythic victory jingle and gameplay cues.
-- SoundIds above stays the v1 table (16 ids); these are looked up with AudioLogic.soundIdFor(name).
AudioLogic.SoundIdsV2 = {
	zone_p1_loop = "rbxassetid://73515183282614",
	zone_p2_loop = "rbxassetid://120013562110208",
	zone_p3_loop = "rbxassetid://72463393497041",
	zone_p4_loop = "rbxassetid://117632118765371",
	zone_p5_loop = "rbxassetid://139123166328193",
	zone_p6_loop = "rbxassetid://85143639472695",
	hatch_rare = "rbxassetid://108316443233782",
	hatch_epic = "rbxassetid://126341345083039",
	hatch_legendary = "rbxassetid://73938070713857",
	rebirth = "rbxassetid://123094375600858",
	level_up = "rbxassetid://84177179195001",
	guardian_growl = "rbxassetid://115947976559526",
	pack_land = "rbxassetid://80925751424332",
	struggle_tick = "rbxassetid://138965277715231",
	ui_toggle = "rbxassetid://83617196210951",
	zone_gate_open = "rbxassetid://105854041508846",
	mythic_victory = "rbxassetid://96998423263907",
}

-- ===== Sound ids v73 (audio/asset_ids_v73.json, 0.73.0 Zone Music Loop Pass) =====
-- Six 60-90 s seamless stereo OGG zone music loops, one per zone (creator group 5809182).
-- Looked up by AudioLogic.soundIdFor(name). The old 27-29 s zone_pN_loop ids stay in SoundIdsV2
-- as the fallback when a v73 loop fails to load.
AudioLogic.SoundIdsV73 = {
	zone_p1_music = "rbxassetid://104537834845125",
	zone_p2_music = "rbxassetid://115508008193717",
	zone_p3_music = "rbxassetid://79910980256158",
	zone_p4_music = "rbxassetid://113075457265938",
	zone_p5_music = "rbxassetid://129948968344177",
	zone_p6_music = "rbxassetid://97635287825546",
}

-- Sound id for any cue name: the v1 table first, then v2, then v73.
function AudioLogic.soundIdFor(name)
	if type(name) ~= "string" then
		return nil
	end
	return AudioLogic.SoundIds[name] or AudioLogic.SoundIdsV2[name] or AudioLogic.SoundIdsV73[name]
end

-- Zone music loop per zone 1..6 (0.73.0): one 60-90 s track per zone.
AudioLogic.ZoneLoopTracks = {
	[1] = "zone_p1_music",
	[2] = "zone_p2_music",
	[3] = "zone_p3_music",
	[4] = "zone_p4_music",
	[5] = "zone_p5_music",
	[6] = "zone_p6_music",
}

-- 0.45.0 loudness balance: effect playback gain in dB, from the ffmpeg audit (audio/audit_v45.json).
-- Every effect is matched to the same RMS loudness (-20 dBFS) without pushing any peak above -1 dBFS.
-- Sound ids audio/audio_allow_list.json. Zero = no change.
-- 0.81.0 (V81 audio QC) family balance: one target loudness per family, solved from the
-- file loudness, the group volume (UI 0.6, World 0.7, Ambience 0.5, Music 0.35) and the
-- HatchClient multiplier. Effective RMS dBFS at default sliders, master 1.0:
--   ui_tick -28, ui_result -26, coin -28, hatch -22, hatch_windup -26, guardian -18,
--   footstep -30, movement -24, world_cue -24, stinger -22, ambience -28, music -27.1 LUFS.
-- Music keys are applied to the crossfade volume in AudioController. Hatch keys are
-- applied to the HatchClient base volumes (hatch_Rattle is solved at 0.70, ramp end).
-- Numbers and peaks: docs/QC_AUDIO_V81.md and devtools/qcaudiov81/QcAudioV81.luau.
AudioLogic.EffectGainDb = {
	ui_click = -3.6,
	ui_open = -3.6,
	ui_close = -3.6,
	ui_toggle = -11.4,
	ui_buy = -1.6,
	ui_error = -1.6,
	coin = -3.6,
	whoosh = -0.9,
	land = -0.9,
	footstep = -6.9,
	guardian_alarm = 5.1,
	guardian_growl = -2.4,
	card_lost = -0.9,
	gate_locked = -0.9,
	zone_gate_open = -6.1,
	struggle_tick = -5.5,
	pack_land = -2.5,
	hatch_rare = 0.9,
	hatch_epic = -2.0,
	hatch_legendary = 1.3,
	mythic_victory = -0.8,
	rebirth = 4.3,
	level_up = 0.4,
	hatch_Hum = 11.1,
	hatch_Tick = 6.2,
	hatch_Rattle = 0.2,
	hatch_Rip = 0.8,
	hatch_Burst = 3.8,
	hatch_Appear = 4.2,
	treadmill_loop = -2.0,
	base_loop = -2.0,
	zone_loop = -2.0,
	pack_open_loop = -2.1,
	zone_p1_loop = -2.0,
	zone_p2_loop = -2.0,
	zone_p3_loop = -2.0,
	zone_p4_loop = -2.0,
	zone_p5_loop = -2.0,
	zone_p6_loop = -2.0,
}
AudioLogic.EffectLoudnessTargetDb = -20.0

function AudioLogic.gainDbFor(name)
	if type(name) ~= "string" then
		return 0
	end
	local db = AudioLogic.EffectGainDb[name]
	if type(db) ~= "number" or db ~= db then
		return 0
	end
	return db
end

-- Linear volume multiplier for an effect cue (1 = no change).
function AudioLogic.gainFor(name)
	return 10 ^ (AudioLogic.gainDbFor(name) / 20)
end

-- Zone number 1..6 for a world Z in the zone lanes (clamped to 1..6), or nil when Z is not a number.
function AudioLogic.zoneForZ(z)
	if type(z) ~= "number" or z ~= z then
		return nil
	end
	local zone = math.floor((GameConfig.ZoneTopZ - z) / GameConfig.ZoneLengthZ) + 1
	if zone < 1 then
		return 1
	elseif zone > 6 then
		return 6
	end
	return zone
end

-- Fallback when a zone music asset fails to load: a v73 loop falls back to the matching old
-- 27-29 s zone_pN_loop, and any old zone_pN_loop falls back to the single zone_loop.
function AudioLogic.fallbackTrackFor(track)
	if type(track) == "string" then
		local zone = string.match(track, "^zone_p(%d)_music$")
		if zone then
			return "zone_p" .. zone .. "_loop"
		end
		if string.match(track, "^zone_p%d_loop$") then
			return "zone_loop"
		end
	end
	return track
end

-- True for a 0.73.0 zone music loop (zone_p1_music .. zone_p6_music).
function AudioLogic.isZoneMusicTrack(name)
	return type(name) == "string" and string.match(name, "^zone_p%d_music$") ~= nil
end

-- SLOW MODE: zone music loops do not play while SLOW MODE is on; the base loop plays instead.
-- SLOW MODE never changes walk speed, coins or income, and music still plays and crossfades.
function AudioLogic.applySlowMode(track, slowMode)
	if slowMode == true and type(track) == "string" and string.sub(track, 1, 5) == "zone_" then
		return "base_loop"
	end
	return track
end

-- SoundService group names and the default volume of each group (master volume = 1).
AudioLogic.Groups = { Music = "Music", UI = "UI", World = "World", Ambience = "Ambience" }
AudioLogic.Defaults = {
	MusicVolume = 0.35,
	UIVolume = 0.6,
	WorldVolume = 0.7,
	AmbienceVolume = 0.5,
	MasterVolume = 1,
	Muted = false,
	MusicBalance = 1,
	EffectsBalance = 1,
	AmbienceBalance = 1,
}

AudioLogic.CrossfadeSeconds = 1.5
AudioLogic.PackMomentSeconds = 4.5
AudioLogic.WorldHearDistance = 140

-- A sound cannot start again inside its cooldown, so the same sound never plays twice at the same moment.
AudioLogic.PlayGap = 0.06
AudioLogic.Cooldowns = {
	ui_click = 0.05,
	ui_open = 0.12,
	ui_close = 0.12,
	ui_buy = 0.12,
	ui_error = 0.15,
	coin = 2.0,
	footstep = 0.24,
	land = 0.2,
	whoosh = 0.5,
	guardian_alarm = 0.5,
	gate_locked = 0.5,
	card_lost = 0.5,
	hatch_rare = 0.3,
	hatch_epic = 0.3,
	hatch_legendary = 0.3,
	mythic_victory = 1.0,
	rebirth = 0.5,
	level_up = 0.5,
	ui_toggle = 0.05,
	zone_gate_open = 0.4,
	pack_land = 0.3,
	struggle_tick = 0.4,
	guardian_growl = 1.0,
}

AudioLogic.MusicTracks = {
	base_loop = true,
	zone_loop = true,
	pack_open_loop = true,
	zone_p1_loop = true,
	zone_p2_loop = true,
	zone_p3_loop = true,
	zone_p4_loop = true,
	zone_p5_loop = true,
	zone_p6_loop = true,
	zone_p1_music = true,
	zone_p2_music = true,
	zone_p3_music = true,
	zone_p4_music = true,
	zone_p5_music = true,
	zone_p6_music = true,
}
AudioLogic.Loops = {
	base_loop = true,
	zone_loop = true,
	pack_open_loop = true,
	treadmill_loop = true,
	zone_p1_loop = true,
	zone_p2_loop = true,
	zone_p3_loop = true,
	zone_p4_loop = true,
	zone_p5_loop = true,
	zone_p6_loop = true,
	zone_p1_music = true,
	zone_p2_music = true,
	zone_p3_music = true,
	zone_p4_music = true,
	zone_p5_music = true,
	zone_p6_music = true,
}
AudioLogic.UISounds = {
	ui_click = true,
	ui_open = true,
	ui_close = true,
	ui_buy = true,
	ui_error = true,
	coin = true,
	hatch_rare = true,
	hatch_epic = true,
	hatch_legendary = true,
	mythic_victory = true,
	rebirth = true,
	level_up = true,
	ui_toggle = true,
}
AudioLogic.WorldSounds = {
	whoosh = true,
	footstep = true,
	land = true,
	guardian_alarm = true,
	card_lost = true,
	gate_locked = true,
	treadmill_loop = true,
	zone_gate_open = true,
	pack_land = true,
	struggle_tick = true,
	guardian_growl = true,
}

-- ===== Music state from the player position =====
-- safe: base yard above the safe zone line (spawn, shop, upgrade board, helpers, rebirth altar)
-- plot: inside one of the 5 plot pads (including the treadmill in front of the entrance)
-- zone: in the zone lanes past the safe zone line (Z < SafeZoneZ)
AudioLogic.MusicStates = { safe = "base_loop", plot = "base_loop", zone = "zone_loop" }

local function isInPlot(x, z)
	local zones = GameConfig.AudioPlotZones
	if not zones then
		return false
	end
	for i = 1, GameConfig.PlotCount do
		local cx = zones.Plot1X + (i - 1) * zones.PlotSpacingX
		if math.abs(x - cx) <= zones.PlotHalfX and z >= zones.PlotMinZ and z <= zones.PlotMaxZ then
			return true
		end
	end
	return false
end

function AudioLogic.musicStateFor(x, z)
	if type(x) ~= "number" or type(z) ~= "number" or x ~= x or z ~= z then
		return "safe"
	end
	if z < GameConfig.SafeZoneZ then
		return "zone"
	end
	if isInPlot(x, z) then
		return "plot"
	end
	return "safe"
end

function AudioLogic.musicTrackForState(state)
	return AudioLogic.MusicStates[state] or "base_loop"
end

-- Zone lanes use the per-zone loop (zone_p1_loop .. zone_p6_loop); safe and plot use base_loop.
function AudioLogic.musicTrackForPosition(x, z)
	local state = AudioLogic.musicStateFor(x, z)
	if state == "zone" then
		local zone = AudioLogic.zoneForZ(z)
		local track = zone and AudioLogic.ZoneLoopTracks[zone]
		if track then
			return track
		end
		return "zone_loop"
	end
	return AudioLogic.musicTrackForState(state)
end

function AudioLogic.isMusicTrack(name)
	return AudioLogic.MusicTracks[name] == true
end

function AudioLogic.isLoop(name)
	return AudioLogic.Loops[name] == true
end

-- ===== Cooldown guard =====
function AudioLogic.canPlay(lastTime, now, gap)
	if type(now) ~= "number" or now ~= now then
		return false
	end
	local g = tonumber(gap) or AudioLogic.PlayGap
	if g < 0 or g ~= g then
		g = 0
	end
	if type(lastTime) ~= "number" or lastTime ~= lastTime then
		return true
	end
	return (now - lastTime) >= g - 1e-9
end

function AudioLogic.cooldownFor(name)
	return AudioLogic.Cooldowns[name] or AudioLogic.PlayGap
end

-- ===== Settings: mute, master volume and saving =====
function AudioLogic.clampVolume(volume)
	if type(volume) ~= "number" or volume ~= volume then
		return AudioLogic.Defaults.MasterVolume
	end
	if volume < 0 then
		return 0
	elseif volume > 1 then
		return 1
	end
	return volume
end

function AudioLogic.defaultSettings()
	return {
		audioMuted = AudioLogic.Defaults.Muted,
		audioVolume = AudioLogic.Defaults.MasterVolume,
		audioMusicVolume = AudioLogic.Defaults.MusicBalance,
		audioEffectsVolume = AudioLogic.Defaults.EffectsBalance,
		audioAmbienceVolume = AudioLogic.Defaults.AmbienceBalance,
	}
end

local function clampBalance(value, fallback)
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end
	return value
end

-- Clean saved settings from player data (or anything else). Bad values fall back to the defaults.
-- Old saves stored one master audioVolume; when the three balance fields are missing, that
-- master value becomes the starting balance for Music, Effects and Ambience (migration).
function AudioLogic.sanitizeSettings(saved)
	local s = type(saved) == "table" and saved or {}
	local muted = s.audioMuted == true
	local hasBalance = s.audioMusicVolume ~= nil or s.audioEffectsVolume ~= nil or s.audioAmbienceVolume ~= nil
	local legacyMaster = nil
	if not hasBalance and s.audioVolume ~= nil then
		legacyMaster = clampBalance(s.audioVolume, AudioLogic.Defaults.MasterVolume)
	end
	local master = AudioLogic.Defaults.MasterVolume
	if legacyMaster == nil and s.audioVolume ~= nil then
		master = AudioLogic.clampVolume(s.audioVolume)
	end
	local fallback = legacyMaster or 1
	return {
		audioMuted = muted,
		audioVolume = master,
		audioMusicVolume = clampBalance(s.audioMusicVolume, fallback),
		audioEffectsVolume = clampBalance(s.audioEffectsVolume, fallback),
		audioAmbienceVolume = clampBalance(s.audioAmbienceVolume, fallback),
	}
end

function AudioLogic.toggleMute(muted)
	return not (muted == true)
end

-- Volume of one SoundService group after the mute toggle and the master volume slider.
function AudioLogic.effectiveVolume(baseVolume, muted, masterVolume)
	if muted == true then
		return 0
	end
	return (tonumber(baseVolume) or 0) * AudioLogic.clampVolume(masterVolume)
end

function AudioLogic.groupVolumes(muted, masterVolume)
	return {
		Music = AudioLogic.effectiveVolume(AudioLogic.Defaults.MusicVolume, muted, masterVolume),
		UI = AudioLogic.effectiveVolume(AudioLogic.Defaults.UIVolume, muted, masterVolume),
		World = AudioLogic.effectiveVolume(AudioLogic.Defaults.WorldVolume, muted, masterVolume),
	}
end

-- 0.45.0 volume balance: Music slider scales the Music group, Effects scales UI + World one-shots,
-- Ambience scales the Ambience loop group (treadmill belt loop). Mute wins over every slider.
function AudioLogic.balanceVolumes(muted, masterVolume, musicBalance, effectsBalance, ambienceBalance)
	if muted == true then
		return { Music = 0, UI = 0, World = 0, Ambience = 0 }
	end
	local master = AudioLogic.clampVolume(masterVolume)
	local m = clampBalance(musicBalance, 1)
	local e = clampBalance(effectsBalance, 1)
	local a = clampBalance(ambienceBalance, 1)
	return {
		Music = AudioLogic.Defaults.MusicVolume * master * m,
		UI = AudioLogic.Defaults.UIVolume * master * e,
		World = AudioLogic.Defaults.WorldVolume * master * e,
		Ambience = AudioLogic.Defaults.AmbienceVolume * master * a,
	}
end

-- Group volumes from a settings table returned by sanitizeSettings.
function AudioLogic.volumesForSettings(settings)
	local s = type(settings) == "table" and settings or AudioLogic.defaultSettings()
	return AudioLogic.balanceVolumes(
		s.audioMuted == true,
		s.audioVolume,
		s.audioMusicVolume,
		s.audioEffectsVolume,
		s.audioAmbienceVolume
	)
end

-- ===== Zone music crossfade state machine =====
-- Pure state: current track, the track fading out, and each track's state/volume.
-- A track that fades out is paused at volume 0, never stopped, so coming back to a zone
-- resumes it from the saved position (no restart) and the fade never starts on a click.
function AudioLogic.newMix(current)
	local mix = {
		current = current or nil,
		old = nil,
		active = false,
		elapsed = 0,
		seconds = AudioLogic.CrossfadeSeconds,
		oldFrom = 0,
		newFrom = 0,
		tracks = {},
	}
	if type(current) == "string" and current ~= "" then
		mix.tracks[current] = { state = "playing", volume = 1 }
	end
	return mix
end

-- Cosine ease: starts and ends with zero slope, so the fade has no click.
function AudioLogic.fadeVolume(progress)
	local p = tonumber(progress) or 0
	if p ~= p or p <= 0 then
		return 0
	end
	if p >= 1 then
		return 1
	end
	return 0.5 - 0.5 * math.cos(math.pi * p)
end

-- Start a crossfade to target. Returns the actions for the controller:
--   { key, kind = "fadeOut" | "fadeIn" | "play" | "resume", from, to, seconds, restart = false, pauseAtEnd }
-- Calling it with the current track returns no actions (no restart).
function AudioLogic.startCrossfade(mix, target, seconds)
	local actions = {}
	if type(mix) ~= "table" or type(target) ~= "string" or target == "" then
		return actions
	end
	if target == mix.current then
		return actions
	end
	local dur = tonumber(seconds) or mix.seconds or AudioLogic.CrossfadeSeconds
	if dur ~= dur or dur <= 0 then
		dur = AudioLogic.CrossfadeSeconds
	end
	local oldKey = mix.current
	-- If a fade-out was already running when a new switch starts, that track is done fading:
	-- its tween still pauses it at 0 in the controller, so mark it paused here too.
	if mix.active and mix.old and mix.old ~= oldKey and mix.old ~= target and mix.tracks[mix.old] then
		mix.tracks[mix.old].state = "paused"
		mix.tracks[mix.old].volume = 0
	end
	local oldTrack = oldKey and mix.tracks[oldKey]
	local oldFrom = 1
	if oldTrack and type(oldTrack.volume) == "number" then
		oldFrom = oldTrack.volume
	end
	mix.old = oldKey
	mix.oldFrom = oldFrom
	mix.current = target
	mix.elapsed = 0
	mix.seconds = dur
	mix.active = true
	if oldKey and oldKey ~= target then
		mix.tracks[oldKey] = { state = "fadingOut", volume = oldFrom }
		table.insert(actions, {
			key = oldKey,
			kind = "fadeOut",
			from = oldFrom,
			to = 0,
			seconds = dur,
			restart = false,
			pauseAtEnd = true,
		})
	end
	local targetTrack = mix.tracks[target]
	local kind = "play"
	local newFrom = 0
	if targetTrack then
		if targetTrack.state == "paused" or targetTrack.state == "stopped" then
			kind = "resume"
			newFrom = 0
		elseif
			targetTrack.state == "fadingOut"
			or targetTrack.state == "fadingIn"
			or targetTrack.state == "playing"
		then
			kind = "fadeIn"
			newFrom = type(targetTrack.volume) == "number" and targetTrack.volume or 0
		else
			kind = "resume"
		end
	end
	mix.newFrom = newFrom
	mix.tracks[target] = { state = "fadingIn", volume = newFrom }
	table.insert(actions, {
		key = target,
		kind = kind,
		from = newFrom,
		to = 1,
		seconds = dur,
		restart = false,
		pauseAtEnd = false,
	})
	return actions
end

-- Advance the crossfade by dt seconds. Returns the keys to pause now (fade-out finished).
function AudioLogic.stepCrossfade(mix, dt)
	local events = {}
	if type(mix) ~= "table" or not mix.active then
		return events
	end
	local step = tonumber(dt) or 0
	if step ~= step or step < 0 then
		step = 0
	end
	mix.elapsed = math.min(mix.seconds, mix.elapsed + step)
	local t = mix.elapsed / mix.seconds
	local ease = AudioLogic.fadeVolume(t)
	local oldKey = mix.old
	if oldKey and mix.tracks[oldKey] then
		mix.tracks[oldKey].volume = mix.oldFrom * (1 - ease)
	end
	if mix.current and mix.tracks[mix.current] then
		mix.tracks[mix.current].volume = mix.newFrom + (1 - mix.newFrom) * ease
	end
	if mix.elapsed >= mix.seconds - 1e-9 then
		if oldKey and mix.tracks[oldKey] then
			mix.tracks[oldKey].state = "paused"
			mix.tracks[oldKey].volume = 0
			table.insert(events, oldKey)
		end
		if mix.current and mix.tracks[mix.current] then
			mix.tracks[mix.current].state = "playing"
			mix.tracks[mix.current].volume = 1
		end
		mix.active = false
		mix.old = nil
	end
	return events
end

-- Which tracks in a mix are playing now (state "playing" or fading in), sorted for stable tests.
-- A settled mix must have exactly one playing track: the current zone track.
function AudioLogic.playingTrackKeys(mix)
	local keys = {}
	if type(mix) ~= "table" or type(mix.tracks) ~= "table" then
		return keys
	end
	for key, track in pairs(mix.tracks) do
		if type(track) == "table" and (track.state == "playing" or track.state == "fadingIn") then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return keys
end

-- True when no more than one track is playing and, after a crossfade ends, the old track is
-- paused at volume 0. A zone change therefore never leaves two tracks playing.
function AudioLogic.onlyOneMusicTrack(mix)
	local playing = AudioLogic.playingTrackKeys(mix)
	if #playing > 1 then
		return false
	end
	if type(mix) ~= "table" or type(mix.tracks) ~= "table" then
		return true
	end
	if mix.active then
		return true
	end
	if #playing == 1 and playing[1] ~= mix.current then
		return false
	end
	for key, track in pairs(mix.tracks) do
		if key ~= mix.current and type(track) == "table" and track.volume > 0 then
			return false
		end
	end
	return true
end

-- ===== Footsteps =====
AudioLogic.WalkFootstepSeconds = 0.42
AudioLogic.SprintFootstepSeconds = 0.30
AudioLogic.FastFootstepSpeed = 20

-- Seconds between footsteps for a ground speed (studs/s). nil = not moving.
function AudioLogic.footstepInterval(speed)
	local v = tonumber(speed) or 0
	if v ~= v or v < 1 then
		return nil
	end
	if v >= AudioLogic.FastFootstepSpeed then
		return AudioLogic.SprintFootstepSeconds
	end
	local k = math.clamp((v - 12) / (AudioLogic.FastFootstepSpeed - 12), 0, 1)
	return AudioLogic.WalkFootstepSeconds + (AudioLogic.SprintFootstepSeconds - AudioLogic.WalkFootstepSeconds) * k
end

-- Advance the footstep timer. Returns the new accumulator and true when a footstep should play now.
function AudioLogic.nextFootstep(accum, dt, speed, moving, grounded)
	accum = tonumber(accum) or 0
	dt = tonumber(dt) or 0
	if accum ~= accum or accum < 0 then
		accum = 0
	end
	if dt ~= dt or dt < 0 then
		dt = 0
	end
	if not moving or not grounded then
		return 0, false
	end
	local interval = AudioLogic.footstepInterval(speed)
	if not interval then
		return accum, false
	end
	accum += dt
	if accum >= interval then
		return accum - interval, true
	end
	return accum, false
end

return AudioLogic
