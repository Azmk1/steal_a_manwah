-- AudioController: client audio controller. Owns all music and sound playback.
-- Music: SoundGroup "Music" (default 0.35). Crossfades base_loop and the zone loops in about 1.5 s.
-- UI: SoundGroup "UI" (default 0.6). Clicks, panel open/close, buys, errors and coins.
-- World: SoundGroup "World" (default 0.7). Footsteps, landings, whooshes, alarms, gates and loops near the player.
-- 0.73.0: the six zone music loops are Sound instances under SoundService named SamMusic_zone_pN_music.
-- The controller reuses those Sounds (one per zone), so a zone change never creates a second copy.
-- Mute and the Music volume slider act on the Music SoundGroup, so they control zone music too.
-- Every playback call is wrapped in pcall. A failed sound logs one warning and is skipped; gameplay never stops.
-- Signal sources:
--   * Remotes.AudioCue (server cues: guardian_alarm, card_lost, gate_locked, coin, ui_buy, ui_error)
--   * player attribute "TreadmillTraining" (treadmill_loop start/stop)
--   * player position every 0.2 s (music state: safe, plot, zone; each zone plays its own 0.73.0 zone_pN_music loop, old zone_pN_loop then zone_loop as fallback)
--   * UserInputService.WindowFocused / WindowFocusReleased (0.73.0): music pauses while the game window is not focused and resumes where it left off
--   * playUI / playWorld from HudClient, MovementClient, HatchClient and TreadmillClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local UserInputService = game:GetService("UserInputService")

local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
local AudioCue = Remotes and Remotes:FindFirstChild("AudioCue")

local AudioController = {}

local logged = {}
local failed = {}
local lastPlayed = {}
local settings = AudioLogic.sanitizeSettings(nil)

local musicGroup = nil
local uiGroup = nil
local worldGroup = nil
local ambienceGroup = nil

local function logOnce(key, err)
	if logged[key] then
		return
	end
	logged[key] = true
	warn("[Audio] " .. tostring(key) .. " failed: " .. tostring(err))
end

local function safe(key, fn)
	local ok, result = pcall(fn)
	if not ok then
		logOnce(key, result)
		return nil
	end
	return result
end

-- ===== Sound groups =====
local function ensureGroup(name, volume)
	local group = SoundService:FindFirstChild(name)
	if group and not group:IsA("SoundGroup") then
		group:Destroy()
		group = nil
	end
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
	end
	group.Volume = volume
	return group
end

musicGroup = safe("group_music", function()
	return ensureGroup(AudioLogic.Groups.Music, AudioLogic.Defaults.MusicVolume)
end)
uiGroup = safe("group_ui", function()
	return ensureGroup(AudioLogic.Groups.UI, AudioLogic.Defaults.UIVolume)
end)
worldGroup = safe("group_world", function()
	return ensureGroup(AudioLogic.Groups.World, AudioLogic.Defaults.WorldVolume)
end)
ambienceGroup = safe("group_ambience", function()
	return ensureGroup(AudioLogic.Groups.Ambience, AudioLogic.Defaults.AmbienceVolume)
end)

-- ===== Asset load check: a failed asset logs once and is skipped =====
local function preloadAssets()
	local ids = {}
	for key, id in pairs(AudioLogic.SoundIds) do
		ids[key] = id
	end
	for key, id in pairs(AudioLogic.SoundIdsV2) do
		ids[key] = id
	end
	for key, id in pairs(AudioLogic.SoundIdsV73) do
		ids[key] = id
	end
	for key, id in pairs(ids) do
		task.spawn(function()
			local ok, err = pcall(function()
				local probe = Instance.new("Sound")
				probe.SoundId = id
				ContentProvider:PreloadAsync({ probe }, function(_contentId, status)
					if status ~= Enum.AssetFetchStatus.Success then
						failed[key] = true
						logOnce(key, "asset did not load (" .. tostring(status) .. ")")
					end
				end)
				probe:Destroy()
			end)
			if not ok then
				logOnce("preload_" .. tostring(key), err)
			end
		end)
	end
end

-- ===== Music channel =====
local musicSounds = {}
local musicTweens = {}
local pausedTracks = {}
local baseTrack = nil
local currentTrack = nil
local momentToken = 0
local momentUntil = 0
-- 0.45.0 crossfade state machine (AudioLogic.newMix / startCrossfade / stepCrossfade).
-- A track that fades out is paused at volume 0, not stopped, so re-entering a zone resumes it in place.
local mix = AudioLogic.newMix(nil)
-- 0.73.0: music pauses while the game window is not focused (no sound while Alt-Tabbed).
local windowFocused = true
local focusPaused = {}

local function stopTween(key)
	local tween = musicTweens[key]
	if tween then
		musicTweens[key] = nil
		pcall(function()
			tween:Cancel()
		end)
	end
end

local function getMusicSound(key)
	local existing = musicSounds[key]
	if existing and existing.Parent then
		return existing
	end
	local id = AudioLogic.soundIdFor(key)
	if not id then
		return nil
	end
	local sound = safe("music_" .. key, function()
		-- 0.73.0: reuse the one Sound per zone that sits under SoundService in the place.
		local placed = SoundService:FindFirstChild("SamMusic_" .. key)
		local snd = if placed and placed:IsA("Sound") then placed else nil
		if not snd then
			snd = Instance.new("Sound")
			snd.Name = "SamMusic_" .. key
			snd.Parent = SoundService
		end
		snd.SoundId = id
		snd.Looped = true
		snd.Volume = 0
		snd.SoundGroup = musicGroup
		return snd
	end)
	if sound then
		musicSounds[key] = sound
	end
	return sound
end

local function applyMusicAction(action, seconds)
	local key = action.key
	local sound = getMusicSound(key)
	if not sound then
		return
	end
	stopTween(key)
	-- V81 audio QC: the crossfade target carries the music family gain (AudioLogic.gainFor).
	local gain = AudioLogic.gainFor(key)
	local target = action.to * gain
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	if action.kind == "fadeOut" then
		safe("music_" .. key, function()
			local tween = TweenService:Create(sound, info, { Volume = target })
			musicTweens[key] = tween
			tween:Play()
			tween.Completed:Connect(function()
				if musicTweens[key] ~= tween then
					return
				end
				musicTweens[key] = nil
				if action.pauseAtEnd then
					pcall(function()
						sound.Volume = 0
						sound:Pause()
					end)
					pausedTracks[key] = true
				end
			end)
		end)
		return
	end
	safe("music_" .. key, function()
		-- 0.73.0: a zone change must never leave two tracks playing. Pause any other music
		-- Sound that is still audible, except the track that is fading out in this crossfade.
		for otherKey, otherSound in pairs(musicSounds) do
			if otherKey ~= key and otherSound and otherSound.IsPlaying then
				local otherTrack = mix.tracks[otherKey]
				if not (otherTrack and otherTrack.state == "fadingOut") then
					stopTween(otherKey)
					pcall(function()
						otherSound.Volume = 0
						otherSound:Pause()
					end)
					pausedTracks[otherKey] = true
				end
			end
		end
		if pausedTracks[key] then
			-- Resume where the track was left: no restart when the player comes back to a zone.
			pausedTracks[key] = nil
			sound:Resume()
		elseif not sound.IsPlaying then
			sound:Play()
		end
		-- Not focused: keep the fade going but hold the sound paused until the window is back.
		if not windowFocused then
			pcall(function()
				sound:Pause()
			end)
			focusPaused[key] = true
		end
		sound.Volume = action.from * gain
		local tween = TweenService:Create(sound, info, { Volume = target })
		musicTweens[key] = tween
		tween:Play()
		tween.Completed:Connect(function()
			if musicTweens[key] ~= tween then
				return
			end
			musicTweens[key] = nil
		end)
	end)
end

-- 0.45.0: crossfade through the AudioLogic state machine. ZONE -> next lane fades the old loop out
-- over 1.5 s while the new one fades in. Switching to the current track does nothing (no restart);
-- a track heard before resumes from where it paused (no restart on re-entry).
local function switchMusic(trackKey)
	if trackKey == currentTrack then
		return
	end
	currentTrack = trackKey
	local actions = AudioLogic.startCrossfade(mix, trackKey, AudioLogic.CrossfadeSeconds)
	for _, action in ipairs(actions) do
		applyMusicAction(action, action.seconds or AudioLogic.CrossfadeSeconds)
	end
	AudioLogic.stepCrossfade(mix, 0)
end

-- Switch the state music to one track key (base_loop, zone_loop, zone_p1_loop..zone_p6_loop).
-- A zone loop that failed to load falls back to the old single zone_loop; crossfade time is unchanged.
function AudioController.setMusicTrack(track)
	if type(track) ~= "string" or track == "" then
		track = "base_loop"
	end
	if failed[track] then
		track = AudioLogic.fallbackTrackFor(track)
		if failed[track] then
			-- The old 27-29 s zone loop is the last fallback.
			track = "zone_loop"
		end
	end
	if track == baseTrack then
		return
	end
	baseTrack = track
	if currentTrack == "pack_open_loop" and os.clock() < momentUntil then
		return
	end
	switchMusic(track)
end

-- 0.73.0: pause every music Sound that is playing while the window is not focused.
local function pauseMusicForFocus()
	if not windowFocused then
		return
	end
	windowFocused = false
	for key, sound in pairs(musicSounds) do
		if sound and sound.Parent and sound.IsPlaying then
			stopTween(key)
			pcall(function()
				sound:Pause()
			end)
			focusPaused[key] = true
		end
	end
end

-- 0.73.0: back in focus, resume only the current track from where it paused (no restart).
local function resumeMusicForFocus()
	if windowFocused then
		return
	end
	windowFocused = true
	local pending = focusPaused
	focusPaused = {}
	for key in pairs(pending) do
		if key == currentTrack then
			local sound = musicSounds[key]
			if sound and sound.Parent then
				pcall(function()
					sound:Resume()
				end)
			end
		end
	end
end

function AudioController.setMusicState(state)
	AudioController.setMusicTrack(AudioLogic.musicTrackForState(state))
end

-- Short music accent (pack_open_loop) on the music channel, then back to the state track.
function AudioController.playMusicMoment(key, seconds)
	if failed[key] or not AudioLogic.isMusicTrack(key) then
		return false
	end
	seconds = math.max(0.5, tonumber(seconds) or AudioLogic.PackMomentSeconds)
	momentToken += 1
	local token = momentToken
	momentUntil = os.clock() + seconds
	switchMusic(key)
	task.delay(seconds, function()
		if token == momentToken and currentTrack == key then
			switchMusic(baseTrack or "base_loop")
		end
	end)
	return true
end

-- ===== UI channel =====
local uiSounds = {}

local function getUISound(key)
	local existing = uiSounds[key]
	if existing and existing.Parent then
		return existing
	end
	local id = AudioLogic.soundIdFor(key)
	if not id then
		return nil
	end
	local sound = safe("ui_" .. key, function()
		local snd = Instance.new("Sound")
		snd.Name = "SamUI_" .. key
		snd.SoundId = id
		snd.Looped = false
		snd.Volume = AudioLogic.gainFor(key)
		snd.SoundGroup = uiGroup
		snd.Parent = SoundService
		return snd
	end)
	if sound then
		uiSounds[key] = sound
	end
	return sound
end

local function startOnce(key, sound)
	local ok, err = pcall(function()
		sound:Stop()
		sound.TimePosition = 0
		sound:Play()
	end)
	if not ok then
		failed[key] = true
		logOnce(key, err)
		return false
	end
	return true
end

function AudioController.playUI(key)
	if failed[key] or not AudioLogic.soundIdFor(key) then
		return false
	end
	local now = os.clock()
	if not AudioLogic.canPlay(lastPlayed[key], now, AudioLogic.cooldownFor(key)) then
		return false
	end
	local sound = getUISound(key)
	if not sound then
		return false
	end
	lastPlayed[key] = now
	return startOnce(key, sound)
end

-- ===== World channel =====
local worldLocal = {}
local positional = {}
local worldFolder = nil

local function getWorldLocalSound(key)
	local existing = worldLocal[key]
	if existing and existing.Parent then
		return existing
	end
	local id = AudioLogic.soundIdFor(key)
	if not id then
		return nil
	end
	local sound = safe("world_" .. key, function()
		local snd = Instance.new("Sound")
		snd.Name = "SamWorld_" .. key
		snd.SoundId = id
		snd.Looped = AudioLogic.isLoop(key)
		snd.Volume = AudioLogic.gainFor(key)
		-- Looping world beds use the Ambience group; one-shots use World (Effects slider).
		snd.SoundGroup = if AudioLogic.isLoop(key) and ambienceGroup then ambienceGroup else worldGroup
		snd.Parent = SoundService
		return snd
	end)
	if sound then
		worldLocal[key] = sound
	end
	return sound
end

local function stopPositional(key)
	local item = positional[key]
	if not item then
		return
	end
	positional[key] = nil
	pcall(function()
		item.sound:Stop()
		item.sound:Destroy()
		item.part:Destroy()
	end)
end

local function stopAllPositional()
	for key in pairs(positional) do
		stopPositional(key)
	end
end

local function hearPosition(pos)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return true
	end
	local dx = hrp.Position.X - pos.X
	local dy = hrp.Position.Y - pos.Y
	local dz = hrp.Position.Z - pos.Z
	local limit = AudioLogic.WorldHearDistance
	return (dx * dx + dy * dy + dz * dz) <= (limit * limit)
end

local function playWorldAt(key, pos)
	stopPositional(key)
	local id = AudioLogic.soundIdFor(key)
	if not id then
		return false
	end
	local item = safe("world_" .. key, function()
		if not worldFolder or not worldFolder.Parent then
			local folder = Instance.new("Folder")
			folder.Name = "SamAudioWorld"
			folder.Parent = workspace
			worldFolder = folder
		end
		local part = Instance.new("Part")
		part.Name = "SamAudio_" .. key
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.new(0.5, 0.5, 0.5)
		part.CFrame = CFrame.new(pos)
		part.Parent = worldFolder
		local snd = Instance.new("Sound")
		snd.Name = "SamWorld_" .. key
		snd.SoundId = id
		snd.Volume = AudioLogic.gainFor(key)
		snd.Looped = false
		snd.RollOffMinDistance = 12
		snd.RollOffMaxDistance = 95
		snd.SoundGroup = worldGroup
		snd.Parent = part
		snd:Play()
		return { part = part, sound = snd }
	end)
	if not item then
		return false
	end
	positional[key] = item
	item.sound.Ended:Connect(function()
		if positional[key] and positional[key].sound == item.sound then
			stopPositional(key)
		end
	end)
	task.delay(8, function()
		if positional[key] and positional[key].sound == item.sound then
			stopPositional(key)
		end
	end)
	return true
end

function AudioController.playWorld(key, position)
	if failed[key] or not AudioLogic.soundIdFor(key) then
		return false
	end
	local now = os.clock()
	if not AudioLogic.canPlay(lastPlayed[key], now, AudioLogic.cooldownFor(key)) then
		return false
	end
	if typeof(position) == "Vector3" then
		if not hearPosition(position) then
			return false
		end
		lastPlayed[key] = now
		return playWorldAt(key, position)
	end
	local sound = getWorldLocalSound(key)
	if not sound then
		return false
	end
	lastPlayed[key] = now
	if AudioLogic.isLoop(key) then
		if not sound.IsPlaying then
			local ok, err = pcall(function()
				sound.TimePosition = 0
				sound:Play()
			end)
			if not ok then
				failed[key] = true
				logOnce(key, err)
				return false
			end
		end
		return true
	end
	return startOnce(key, sound)
end

-- ===== Treadmill loop (server attribute TreadmillTraining) =====
local treadmill = { on = false }

local function startTreadmill()
	if treadmill.on or failed.treadmill_loop then
		return
	end
	local sound = getWorldLocalSound("treadmill_loop")
	if not sound then
		return
	end
	treadmill.on = true
	local ok, err = pcall(function()
		sound.TimePosition = 0
		sound:Play()
	end)
	if not ok then
		treadmill.on = false
		failed.treadmill_loop = true
		logOnce("treadmill_loop", err)
	end
end

local function stopTreadmill()
	treadmill.on = false
	local sound = worldLocal.treadmill_loop
	if sound then
		pcall(function()
			sound:Stop()
		end)
	end
end

function AudioController.setTreadmillLoop(on)
	if on == true then
		startTreadmill()
	else
		stopTreadmill()
	end
end

-- ===== Server cues =====
function AudioController.playCue(name, position)
	if type(name) ~= "string" then
		return false
	end
	if name == "gate_locked" then
		return AudioController.playWorld("gate_locked", position)
	elseif name == "guardian_alarm" then
		return AudioController.playWorld("guardian_alarm", position)
	elseif name == "card_lost" then
		return AudioController.playWorld("card_lost")
	elseif name == "coin" then
		return AudioController.playUI("coin")
	elseif AudioLogic.UISounds[name] then
		return AudioController.playUI(name)
	elseif AudioLogic.WorldSounds[name] then
		return AudioController.playWorld(name, position)
	end
	return false
end

-- ===== Settings: mute, master volume and the three balance sliders (saved by the server) =====
function AudioController.applySettings(muted, volume, musicBalance, effectsBalance, ambienceBalance)
	local clean = AudioLogic.sanitizeSettings({
		audioMuted = muted == true,
		audioVolume = volume,
		audioMusicVolume = musicBalance,
		audioEffectsVolume = effectsBalance,
		audioAmbienceVolume = ambienceBalance,
	})
	if
		clean.audioMuted == settings.audioMuted
		and clean.audioVolume == settings.audioVolume
		and clean.audioMusicVolume == settings.audioMusicVolume
		and clean.audioEffectsVolume == settings.audioEffectsVolume
		and clean.audioAmbienceVolume == settings.audioAmbienceVolume
		and musicGroup
		and uiGroup
		and worldGroup
		and ambienceGroup
	then
		return false
	end
	settings = clean
	local volumes = AudioLogic.volumesForSettings(settings)
	if musicGroup then
		safe("group_music", function()
			musicGroup.Volume = volumes.Music
		end)
	end
	if uiGroup then
		safe("group_ui", function()
			uiGroup.Volume = volumes.UI
		end)
	end
	if worldGroup then
		safe("group_world", function()
			worldGroup.Volume = volumes.World
		end)
	end
	if ambienceGroup then
		safe("group_ambience", function()
			ambienceGroup.Volume = volumes.Ambience
		end)
	end
	return true
end

function AudioController.getSettings()
	return {
		audioMuted = settings.audioMuted,
		audioVolume = settings.audioVolume,
		audioMusicVolume = settings.audioMusicVolume,
		audioEffectsVolume = settings.audioEffectsVolume,
		audioAmbienceVolume = settings.audioAmbienceVolume,
	}
end

-- ===== Stop on death, respawn and leaving =====
function AudioController.stopTransient()
	stopTreadmill()
	for _, sound in pairs(uiSounds) do
		pcall(function()
			sound:Stop()
		end)
	end
	for _, sound in pairs(worldLocal) do
		pcall(function()
			sound:Stop()
		end)
	end
	stopAllPositional()
	for key in pairs(AudioLogic.WorldSounds) do
		lastPlayed[key] = nil
	end
end

function AudioController.stopAll()
	AudioController.stopTransient()
	for key, sound in pairs(musicSounds) do
		stopTween(key)
		pcall(function()
			sound.Volume = 0
			sound:Stop()
		end)
	end
	pausedTracks = {}
	focusPaused = {}
	mix = AudioLogic.newMix(nil)
	currentTrack = nil
	baseTrack = nil
	momentToken += 1
end

-- ===== Lifecycle =====
local function hookCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum.Died:Connect(function()
			safe("lifecycle", function()
				AudioController.stopTransient()
			end)
		end)
	end
end

player.CharacterRemoving:Connect(function()
	safe("lifecycle", function()
		AudioController.stopTransient()
	end)
end)

player.CharacterAdded:Connect(function(char)
	safe("lifecycle", function()
		AudioController.stopTransient()
		lastPlayed = {}
	end)
	task.spawn(hookCharacter, char)
end)
if player.Character then
	task.spawn(hookCharacter, player.Character)
end

Players.PlayerRemoving:Connect(function(leaving)
	if leaving == player then
		safe("lifecycle", function()
			AudioController.stopAll()
		end)
	end
end)
player.AncestryChanged:Connect(function()
	if not player:IsDescendantOf(game) then
		safe("lifecycle", function()
			AudioController.stopAll()
		end)
	end
end)

-- ===== Inputs: treadmill attribute, server cues, music state =====
player:GetAttributeChangedSignal("TreadmillTraining"):Connect(function()
	safe("treadmill_loop", function()
		AudioController.setTreadmillLoop(player:GetAttribute("TreadmillTraining") == true)
	end)
end)

-- 0.73.0: pause music when the game window loses focus, resume it when focus comes back.
safe("focus_init", function()
	windowFocused = UserInputService.WindowFocused ~= false
end)
UserInputService.WindowFocused:Connect(function()
	safe("focus_gain", resumeMusicForFocus)
end)
UserInputService.WindowFocusReleased:Connect(function()
	safe("focus_lost", pauseMusicForFocus)
end)

if AudioCue and AudioCue:IsA("RemoteEvent") then
	AudioCue.OnClientEvent:Connect(function(name, position)
		safe("cue_" .. tostring(name), function()
			AudioController.playCue(name, position)
		end)
	end)
end

-- 0.44.0 perf pass: 4 Hz timer instead of a per-frame Heartbeat connection.
task.spawn(function()
	while true do
		task.wait(0.25)
		local ok, err = pcall(function()
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				local track = AudioLogic.musicTrackForPosition(hrp.Position.X, hrp.Position.Z)
				-- SLOW MODE: zone music loops do not play while SLOW MODE is on; base/plot music stays.
				-- Music still plays and crossfades, and only one track plays at a time.
				track = AudioLogic.applySlowMode(track, player:GetAttribute("SlowMode") == true)
				AudioController.setMusicTrack(track)
			end
		end)
		if not ok then
			logOnce("music_state", err)
		end
	end
end)

-- ===== Start =====
AudioController.applySettings(
	settings.audioMuted,
	settings.audioVolume,
	settings.audioMusicVolume,
	settings.audioEffectsVolume,
	settings.audioAmbienceVolume
)
baseTrack = "base_loop"
mix = AudioLogic.newMix(nil)
switchMusic("base_loop")
task.spawn(preloadAssets)

return AudioController
