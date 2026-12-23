-- AudioLogic: pure values and helpers for the client audio controller (AudioController).
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- Sound ids come from audio/asset_ids.json (creator group 5809182).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local AudioLogic = {}

-- ===== Sound ids: the single module table, built from audio/asset_ids.json =====
AudioLogic.SoundIds = {
	base_loop = "rbxassetid://119358855634678",
	zone_loop = "rbxassetid://111316297491695",
	pack_open_loop = "rbxassetid://89414962946672",
	ui_click = "rbxassetid://79550347585634",
	ui_open = "rbxassetid://139531809318464",
	ui_close = "rbxassetid://135252969748306",
	ui_buy = "rbxassetid://73503866917982",
	ui_error = "rbxassetid://123806113595769",
	coin = "rbxassetid://108485473661289",
	whoosh = "rbxassetid://114150681497658",
	footstep = "rbxassetid://104072917597705",
	guardian_alarm = "rbxassetid://127510969345486",
	land = "rbxassetid://124345057486537",
	card_lost = "rbxassetid://122277666599563",
	gate_locked = "rbxassetid://112539724288322",
	treadmill_loop = "rbxassetid://107459103622192",
}

-- SoundService group names and the default volume of each group (master volume = 1).
AudioLogic.Groups = { Music = "Music", UI = "UI", World = "World" }
AudioLogic.Defaults = {
	MusicVolume = 0.35,
	UIVolume = 0.6,
	WorldVolume = 0.7,
	MasterVolume = 1,
	Muted = false,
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
	coin = 0.25,
	footstep = 0.15,
	land = 0.2,
	whoosh = 0.3,
	guardian_alarm = 0.5,
	gate_locked = 0.5,
	card_lost = 0.5,
}

AudioLogic.MusicTracks = { base_loop = true, zone_loop = true, pack_open_loop = true }
AudioLogic.Loops = { base_loop = true, zone_loop = true, pack_open_loop = true, treadmill_loop = true }
AudioLogic.UISounds = {
	ui_click = true,
	ui_open = true,
	ui_close = true,
	ui_buy = true,
	ui_error = true,
	coin = true,
}
AudioLogic.WorldSounds = {
	whoosh = true,
	footstep = true,
	land = true,
	guardian_alarm = true,
	card_lost = true,
	gate_locked = true,
	treadmill_loop = true,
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

function AudioLogic.musicTrackForPosition(x, z)
	return AudioLogic.musicTrackForState(AudioLogic.musicStateFor(x, z))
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
	return { audioMuted = AudioLogic.Defaults.Muted, audioVolume = AudioLogic.Defaults.MasterVolume }
end

-- Clean saved settings from player data (or anything else). Bad values fall back to the defaults.
function AudioLogic.sanitizeSettings(saved)
	local s = type(saved) == "table" and saved or {}
	local muted = s.audioMuted == true
	local volume = s.audioVolume
	if volume == nil then
		volume = AudioLogic.Defaults.MasterVolume
	end
	return { audioMuted = muted, audioVolume = AudioLogic.clampVolume(volume) }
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
