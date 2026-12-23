-- AudioController: client audio controller. Owns all music and sound playback.
-- Music: SoundGroup "Music" (default 0.35). Crossfades base_loop and the zone loops in about 1.5 s.
-- UI: SoundGroup "UI" (default 0.6). Clicks, panel open/close, buys, errors and coins.
-- World: SoundGroup "World" (default 0.7). Footsteps, landings, whooshes, alarms, gates and loops near the player.
-- Every playback call is wrapped in pcall. A failed sound logs one warning and is skipped; gameplay never stops.
-- Signal sources:
--   * Remotes.AudioCue (server cues: guardian_alarm, card_lost, gate_locked, coin, ui_buy, ui_error)
--   * player attribute "TreadmillTraining" (treadmill_loop start/stop)
--   * player position every 0.2 s (music state: safe, plot, zone; each zone plays its own zone_pN_loop, old zone_loop as fallback)
--   * playUI / playWorld from HudClient, MovementClient, HatchClient and TreadmillClient

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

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

-- ===== Asset load check: a failed asset logs once and is skipped =====
local function preloadAssets()
	local ids = {}
	for key, id in pairs(AudioLogic.SoundIds) do
		ids[key] = id
	end
	for key, id in pairs(AudioLogic.SoundIdsV2) do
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
local baseTrack = nil
local currentTrack = nil
local momentToken = 0
local momentUntil = 0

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
		local snd = Instance.new("Sound")
		snd.Name = "SamMusic_" .. key
		snd.SoundId = id
		snd.Looped = true
		snd.Volume = 0
		snd.SoundGroup = musicGroup
		snd.Parent = SoundService
		return snd
	end)
	if sound then
		musicSounds[key] = sound
	end
	return sound
end

local function fadeMusic(key, targetVolume, seconds, stopWhenDone)
	local sound = getMusicSound(key)
	if not sound then
		return
	end
	stopTween(key)
	if seconds <= 0 then
		safe("music_" .. key, function()
			sound.Volume = targetVolume
			if stopWhenDone then
				sound:Stop()
			elseif not sound.IsPlaying then
				sound:Play()
			end
		end)
		return
	end
	local ok, err = pcall(function()
		if targetVolume > 0 and not sound.IsPlaying then
			sound:Play()
		end
		local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		local tween = TweenService:Create(sound, info, { Volume = targetVolume })
		musicTweens[key] = tween
		tween:Play()
		tween.Completed:Connect(function()
			if musicTweens[key] ~= tween then
				return
			end
			musicTweens[key] = nil
			if stopWhenDone then
				pcall(function()
					sound:Stop()
				end)
			end
		end)
	end)
	if not ok then
		logOnce("music_" .. key, err)
		safe("music_" .. key, function()
			sound.Volume = targetVolume
			if stopWhenDone then
				sound:Stop()
			elseif not sound.IsPlaying then
				sound:Play()
			end
		end)
	end
end

-- Never stack music: move to the new track and fade the old one out, or do nothing if it is already active.
local function switchMusic(trackKey)
	if trackKey == currentTrack then
		return
	end
	local oldKey = currentTrack
	currentTrack = trackKey
	local seconds = AudioLogic.CrossfadeSeconds
	if oldKey and oldKey ~= trackKey then
		fadeMusic(oldKey, 0, seconds, true)
	end
	if trackKey then
		fadeMusic(trackKey, 1, seconds, false)
	end
end

-- Switch the state music to one track key (base_loop, zone_loop, zone_p1_loop..zone_p6_loop).
-- A zone loop that failed to load falls back to the old single zone_loop; crossfade time is unchanged.
function AudioController.setMusicTrack(track)
	if type(track) ~= "string" or track == "" then
		track = "base_loop"
	end
	if failed[track] then
		track = AudioLogic.fallbackTrackFor(track)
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
		snd.Volume = 1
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
		snd.Volume = 1
		snd.SoundGroup = worldGroup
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
		snd.Volume = 1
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
		AudioController.playUI("ui_error")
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

-- ===== Settings: mute + master volume (saved by the server in player data) =====
function AudioController.applySettings(muted, volume)
	local clean = AudioLogic.sanitizeSettings({ audioMuted = muted, audioVolume = volume })
	if
		clean.audioMuted == settings.audioMuted
		and clean.audioVolume == settings.audioVolume
		and musicGroup
		and uiGroup
		and worldGroup
	then
		return false
	end
	settings = clean
	local volumes = AudioLogic.groupVolumes(settings.audioMuted, settings.audioVolume)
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
	return true
end

function AudioController.getSettings()
	return { audioMuted = settings.audioMuted, audioVolume = settings.audioVolume }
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

if AudioCue and AudioCue:IsA("RemoteEvent") then
	AudioCue.OnClientEvent:Connect(function(name, position)
		safe("cue_" .. tostring(name), function()
			AudioController.playCue(name, position)
		end)
	end)
end

local musicAccum = 0
RunService.Heartbeat:Connect(function(dt)
	musicAccum += dt
	if musicAccum < 0.2 then
		return
	end
	musicAccum = 0
	local ok, err = pcall(function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local track = AudioLogic.musicTrackForPosition(hrp.Position.X, hrp.Position.Z)
			-- SLOW MODE: stop zone music loops that play off screen; base/plot music stays.
			if player:GetAttribute("SlowMode") == true and type(track) == "string" and string.sub(track, 1, 5) == "zone_" then
				track = "base_loop"
			end
			AudioController.setMusicTrack(track)
		end
	end)
	if not ok then
		logOnce("music_state", err)
	end
end)

-- ===== Start =====
AudioController.applySettings(settings.audioMuted, settings.audioVolume)
baseTrack = "base_loop"
switchMusic("base_loop")
task.spawn(preloadAssets)

return AudioController
