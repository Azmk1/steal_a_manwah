-- apply_audio.luau: wires the music and sound effects into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run audio/apply_audio.luau
-- Run it after the movement, hatch, treadmill, maprevamp and real unit scripts.
-- Safe to run again: it replaces AudioLogic, AudioController and its remotes, and every patch
-- checks for its own marker first.
--
-- Inserts:
--   ReplicatedStorage.AudioLogic      (ModuleScript, pure values: sound ids, music state, volumes, mute/save, cooldowns)
--   ReplicatedStorage.AudioController (ModuleScript, client playback: music crossfade, UI, world, pcall + log once)
--   ReplicatedStorage.Remotes.AudioCue        (RemoteEvent: server sound cues)
--   ReplicatedStorage.Remotes.SetAudioSettings (RemoteFunction: save mute + master volume per player)
--   SoundService.Music (0.35), SoundService.UI (0.6), SoundService.World (0.7) SoundGroups
-- Patches:
--   GameConfig     AudioPlotZones (plot pad centres and bounds for the music state)
--   GameLogic      sanitizeData saves audioMuted and audioVolume
--   GameServer     SetAudioSettings, buildState fields, gate_locked, guardian_alarm, card_lost, coin cues
--   TreadmillServer prompt upgrade plays ui_buy / ui_error
--   HudClient      settings panel (mute + volume), ui_open/ui_close on panels, ui_click on buttons, ui_buy/ui_error on buys,
--                  coin on duplicate sell, pack_open_loop on pack open
--   MovementClient whoosh on sprint start, footstep on a speed interval, land on landing, touch button clicks
--   HatchClient    touch PULL click (existing hatch sounds unchanged)
--   TreadmillClient touch TRAIN click (treadmill_loop runs from the TreadmillTraining attribute)

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "audio"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findChild(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = findChild(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local function ensureRemoteClass(parent, name, className)
	local remote = parent:FindFirstChild(name)
	if remote and not remote:IsA(className) then
		remote:Destroy()
		remote = nil
	end
	if not remote then
		remote = roblox.Instance.new(className)
		remote.Name = name
		remote.Parent = parent
	end
	return remote
end

-- Patch one occurrence. marker is a string that exists only after this patch, so a second run skips it.
local function patchText(inst, old, new, marker, label)
	local src = inst.Source
	if marker and string.find(src, marker, 1, true) then
		print("already patched: " .. label)
		return false
	end
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("patch: could not find " .. label .. " in " .. inst:GetFullName())
	end
	inst.Source = string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
	print("patched: " .. label)
	return true
end

-- Patch every occurrence of old (used for the two guardian wake hooks).
local function patchAll(inst, old, new, marker, label)
	local src = inst.Source
	if marker and string.find(src, marker, 1, true) then
		print("already patched: " .. label)
		return false
	end
	local count = 0
	local searchFrom = 1
	while true do
		local startIndex, endIndex = string.find(src, old, searchFrom, true)
		if not startIndex then
			break
		end
		src = string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
		searchFrom = startIndex + #new
		count += 1
	end
	if count == 0 then
		error("patch: could not find " .. label .. " in " .. inst:GetFullName())
	end
	inst.Source = src
	print("patched: " .. label .. " (x" .. count .. ")")
	return true
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")

-- ===== 1. AudioLogic + AudioController =====
replaceScript(ReplicatedStorage, "AudioLogic", "ModuleScript", fs.readFile(srcDir .. "/AudioLogic.luau"))
print("applied ReplicatedStorage.AudioLogic")
replaceScript(ReplicatedStorage, "AudioController", "ModuleScript", fs.readFile(srcDir .. "/AudioController.luau"))
print("applied ReplicatedStorage.AudioController")

-- ===== 2. Remotes =====
local remotes = mustFind(ReplicatedStorage, "Remotes")
ensureRemoteClass(remotes, "AudioCue", "RemoteEvent")
ensureRemoteClass(remotes, "SetAudioSettings", "RemoteFunction")
print("applied Remotes.AudioCue, Remotes.SetAudioSettings")

-- ===== 3. SoundService groups =====
local okSoundService, soundService = pcall(function()
	return game:GetService("SoundService")
end)
if okSoundService and soundService then
	for _, info in ipairs({
		{ name = "Music", volume = 0.35 },
		{ name = "UI", volume = 0.6 },
		{ name = "World", volume = 0.7 },
	}) do
		local group = findChild(soundService, info.name)
		if group and not group:IsA("SoundGroup") then
			group:Destroy()
			group = nil
		end
		if not group then
			group = roblox.Instance.new("SoundGroup")
			group.Name = info.name
			group.Parent = soundService
		end
		group.Volume = info.volume
	end
	print("applied SoundService SoundGroups Music (0.35), UI (0.6), World (0.7)")
else
	print("SoundService not available in this file; AudioController creates the groups at runtime")
end

-- ===== 4. GameConfig: plot pad zones for the music state =====
local gameConfig = mustFind(ReplicatedStorage, "GameConfig")
patchText(
	gameConfig,
	[====[
-- Entering the base yard past this Z with a pack secures it.
GameConfig.SafeZoneZ = 380
]====],
	[====[
-- Entering the base yard past this Z with a pack secures it.
GameConfig.SafeZoneZ = 380
-- Sound: plot pads for the music state. Plot1..5 pads are 40 x 40 at Z 705, 48 studs apart; the treadmill sits in front.
GameConfig.AudioPlotZones = {
	Plot1X = -200,
	PlotSpacingX = 48,
	PlotHalfX = 22,
	PlotMinZ = 668,
	PlotMaxZ = 727,
}
]====],
	"GameConfig.AudioPlotZones",
	"GameConfig AudioPlotZones"
)

-- ===== 5. GameLogic: save audioMuted and audioVolume in player data =====
local gameLogic = mustFind(ReplicatedStorage, "GameLogic")
patchText(
	gameLogic,
	[====[
		treadmillLevel = 0,
		nextUnitUid = 1,
	}
	if type(saved) == "table" then
]====],
	[====[
		treadmillLevel = 0,
		nextUnitUid = 1,
		audioMuted = false,
		audioVolume = 1,
	}
	if type(saved) == "table" then
]====],
	"audioVolume = 1,\n\t}\n\tif type(saved) == \"table\" then",
	"GameLogic sanitizeData defaults"
)
patchText(
	gameLogic,
	[====[
	data.treadmillLevel = math.clamp(math.floor(treadmillLevel), 0, GameConfig.Treadmill.MaxLevel)
	local cleanCarried = {}
]====],
	[====[
	data.treadmillLevel = math.clamp(math.floor(treadmillLevel), 0, GameConfig.Treadmill.MaxLevel)
	local audioVolume = data.audioVolume
	if type(audioVolume) ~= "number" or audioVolume ~= audioVolume then
		audioVolume = 1
	end
	data.audioVolume = math.clamp(audioVolume, 0, 1)
	data.audioMuted = data.audioMuted == true
	local cleanCarried = {}
]====],
	"data.audioMuted = data.audioMuted == true",
	"GameLogic sanitizeData audio settings"
)

-- ===== 6. GameServer: cues, settings, buildState =====
local gameServer = mustFind(ServerScriptService, "GameServer")

patchText(
	gameServer,
	[====[
local Rebirth = Remotes:WaitForChild("Rebirth")
local BuyHelper = Remotes:WaitForChild("BuyHelper")
]====],
	[====[
local Rebirth = Remotes:WaitForChild("Rebirth")
local BuyHelper = Remotes:WaitForChild("BuyHelper")
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local AudioCue = Remotes:WaitForChild("AudioCue")
local SetAudioSettings = Remotes:WaitForChild("SetAudioSettings")
]====],
	'local AudioCue = Remotes:WaitForChild("AudioCue")',
	"GameServer audio requires"
)

patchText(
	gameServer,
	[====[
		units = {},
		treadmillLevel = 0,
		nextUnitUid = 1,
	}
end
]====],
	[====[
		units = {},
		treadmillLevel = 0,
		nextUnitUid = 1,
		audioMuted = false,
		audioVolume = 1,
	}
end
]====],
	"audioVolume = 1,\n\t}\nend",
	"GameServer defaultData audio settings"
)

patchText(
	gameServer,
	[====[
local function notify(player, text)
	NotifyEvent:FireClient(player, text)
end
]====],
	[====[
local function notify(player, text)
	NotifyEvent:FireClient(player, text)
end

-- Sound cues for the client AudioController. pcall keeps audio from breaking gameplay.
local function audioCue(player, name, position)
	if not player then
		return
	end
	pcall(function()
		AudioCue:FireClient(player, name, position)
	end)
end

local function audioCueAll(name, position)
	pcall(function()
		AudioCue:FireAllClients(name, position)
	end)
end
]====],
	"local function audioCue(player, name, position)",
	"GameServer audio cue helpers"
)

patchText(
	gameServer,
	[====[
		openLuck = GameConfig.OpenLuckMultiplier,
	}
end
]====],
	[====[
		openLuck = GameConfig.OpenLuckMultiplier,
		audioMuted = data.audioMuted == true,
		audioVolume = AudioLogic.clampVolume(data.audioVolume),
	}
end
]====],
	"audioVolume = AudioLogic.clampVolume(data.audioVolume)",
	"GameServer buildState audio settings"
)

patchText(
	gameServer,
	[====[
BuyHelper.OnServerInvoke = function(player, tier)
	return buyHelperHandler(player, tier)
end
]====],
	[====[
BuyHelper.OnServerInvoke = function(player, tier)
	return buyHelperHandler(player, tier)
end

-- Sound settings: mute toggle and master volume (0..1), saved in player data.
SetAudioSettings.OnServerInvoke = function(player, muted, volume)
	local data = playerData[player]
	if not data then
		return false, "Your data is still loading."
	end
	local clean = AudioLogic.sanitizeSettings({ audioMuted = muted == true, audioVolume = volume })
	data.audioMuted = clean.audioMuted
	data.audioVolume = clean.audioVolume
	pushState(player)
	task.spawn(function()
		saveData(player)
	end)
	return true, clean
end
]====],
	"SetAudioSettings.OnServerInvoke",
	"GameServer SetAudioSettings handler"
)

patchText(
	gameServer,
	[====[
					if (lastGateNotice[player] or 0) < now - 2 then
						lastGateNotice[player] = now
						notify(player, "Needs " .. GameLogic.speedRequiredForZone(zone) .. " Speed")
					end
]====],
	[====[
					if (lastGateNotice[player] or 0) < now - 2 then
						lastGateNotice[player] = now
						notify(player, "Needs " .. GameLogic.speedRequiredForZone(zone) .. " Speed")
						audioCue(player, "gate_locked", Vector3.new(pos.X, pos.Y, GameConfig.GateZ[zone]))
					end
]====],
	'audioCue(player, "gate_locked"',
	"GameServer gate_locked cue"
)

patchAll(
	gameServer,
	[====[
	playGuardianSound("Wake", g.pos)
end
]====],
	[====[
	playGuardianSound("Wake", g.pos)
	audioCueAll("guardian_alarm", g.pos)
end
]====],
	'audioCueAll("guardian_alarm", g.pos)',
	"GameServer guardian_alarm cue"
)

patchText(
	gameServer,
	[====[
	task.spawn(function()
		pcall(function()
			player:LoadCharacter()
		end)
	end)
end
]====],
	[====[
	task.spawn(function()
		pcall(function()
			player:LoadCharacter()
		end)
		task.wait(0.15)
		if player.Parent then
			audioCue(player, "card_lost")
		end
	end)
end
]====],
	'audioCue(player, "card_lost")',
	"GameServer card_lost cue"
)

patchText(
	gameServer,
	[====[
				if inc > 0 then
					data.coins = data.coins + inc
					updateStats(player)
					pushState(player)
				end
]====],
	[====[
				if inc > 0 then
					data.coins = data.coins + inc
					updateStats(player)
					pushState(player)
					audioCue(player, "coin")
				end
]====],
	'audioCue(player, "coin")',
	"GameServer income coin cue"
)

-- ===== 7. TreadmillServer: prompt upgrade sound =====
local treadmillServer = mustFind(ServerScriptService, "TreadmillServer")
patchText(
	treadmillServer,
	[====[
	local trainRemote = remotes:WaitForChild("TrainTreadmill")
	local upgradeRemote = remotes:WaitForChild("UpgradeTreadmill")
]====],
	[====[
	local trainRemote = remotes:WaitForChild("TrainTreadmill")
	local upgradeRemote = remotes:WaitForChild("UpgradeTreadmill")
	local audioCueRemote = remotes:WaitForChild("AudioCue")

	local function fireAudioCue(player, name)
		pcall(function()
			audioCueRemote:FireClient(player, name)
		end)
	end
]====],
	"local function fireAudioCue(player, name)",
	"TreadmillServer audio cue helper"
)
patchText(
	treadmillServer,
	[====[
				prompt.Triggered:Connect(function(player)
					if not playerData[player] then
						return
					end
					upgradeTreadmill(player)
				end)
]====],
	[====[
				prompt.Triggered:Connect(function(player)
					if not playerData[player] then
						return
					end
					local ok = upgradeTreadmill(player)
					fireAudioCue(player, if ok then "ui_buy" else "ui_error")
				end)
]====],
	'fireAudioCue(player, if ok then "ui_buy" else "ui_error")',
	"TreadmillServer prompt upgrade sound"
)

-- ===== 8. MovementClient: whoosh, footsteps, land, touch button clicks =====
local movementClient = mustFind(StarterPlayerScripts, "MovementClient")
patchText(
	movementClient,
	[====[
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
]====],
	[====[
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))

-- Sound helpers: audio never breaks movement.
local function sfxWorld(name)
	pcall(function()
		AudioController.playWorld(name)
	end)
end

local function sfxUI(name)
	pcall(function()
		AudioController.playUI(name)
	end)
end
]====],
	"local function sfxWorld(name)",
	"MovementClient audio requires"
)

patchText(
	movementClient,
	[====[
local shiftHeld = false
local sprintToggled = false
local lastTapW = nil
local sprintActive = false
]====],
	[====[
local shiftHeld = false
local sprintToggled = false
local lastTapW = nil
local sprintActive = false
local lastSprinting = false
local footstepAccum = 0
]====],
	"local lastSprinting = false",
	"MovementClient audio state"
)

patchText(
	movementClient,
	[====[
			if now - airborneStart > 0.12 then
				playLandingDip()
			end
]====],
	[====[
			if now - airborneStart > 0.12 then
				playLandingDip()
				sfxWorld("land")
			end
]====],
	'sfxWorld("land")',
	"MovementClient land sound"
)

patchText(
	movementClient,
	[====[
	if state ~= "sprint" then
		sprintActive = false
	end

	-- Movement state attributes for the MovementVfx layer (read on the root part).
	root:SetAttribute("Sprinting", state == "sprint")
	root:SetAttribute("Sliding", state == "slide")
	root:SetAttribute("WallRunning", state == "wallrun")
	root:SetAttribute("WallSide", wallSideValue)
	root:SetAttribute("Dashing", state == "dodge")
]====],
	[====[
	if state ~= "sprint" then
		sprintActive = false
	end

	local sprinting = state == "sprint"
	if sprinting and not lastSprinting then
		sfxWorld("whoosh")
	end
	lastSprinting = sprinting

	-- Footsteps on a ground-speed interval while walking or running (not while sliding, dodging or wall running).
	local stepMoving = flatMove.Magnitude > 0.1 and state ~= "slide" and state ~= "dodge" and state ~= "wallrun"
	local nextAccum, stepNow = AudioLogic.nextFootstep(footstepAccum, dt, hum.WalkSpeed, stepMoving, isGrounded)
	footstepAccum = nextAccum
	if stepNow then
		sfxWorld("footstep")
	end

	-- Movement state attributes for the MovementVfx layer (read on the root part).
	root:SetAttribute("Sprinting", sprinting)
	root:SetAttribute("Sliding", state == "slide")
	root:SetAttribute("WallRunning", state == "wallrun")
	root:SetAttribute("WallSide", wallSideValue)
	root:SetAttribute("Dashing", state == "dodge")
]====],
	'sfxWorld("whoosh")',
	"MovementClient whoosh + footsteps"
)

patchText(
	movementClient,
	[====[
	if sprintButton then
		sprintButton.Activated:Connect(function()
			sprintToggled = not sprintToggled
			lastTapW = nil
		end)
	end
	if slideButton then
		slideButton.Activated:Connect(trySlide)
	end
	if dodgeButton then
		dodgeButton.Activated:Connect(tryDodge)
	end
]====],
	[====[
	if sprintButton then
		sprintButton.Activated:Connect(function()
			sfxUI("ui_click")
			sprintToggled = not sprintToggled
			lastTapW = nil
		end)
	end
	if slideButton then
		slideButton.Activated:Connect(function()
			sfxUI("ui_click")
			trySlide()
		end)
	end
	if dodgeButton then
		dodgeButton.Activated:Connect(function()
			sfxUI("ui_click")
			tryDodge()
		end)
	end
]====],
	'sfxUI("ui_click")',
	"MovementClient touch button clicks"
)

patchText(
	movementClient,
	[====[
	shiftHeld = false
	sprintToggled = false
	lastTapW = nil
	sprintActive = false
	sliding = false
	nextSlideTime = 0
]====],
	[====[
	shiftHeld = false
	sprintToggled = false
	lastTapW = nil
	sprintActive = false
	lastSprinting = false
	footstepAccum = 0
	sliding = false
	nextSlideTime = 0
]====],
	"lastSprinting = false\n\tfootstepAccum = 0\n\tsliding = false",
	"MovementClient respawn audio reset"
)

patchText(
	movementClient,
	[====[
	humanoid.Died:Connect(function()
		sliding = false
		dodging = false
		wallRunning = false
		sprintToggled = false
		shiftHeld = false
		sprintActive = false
	end)
]====],
	[====[
	humanoid.Died:Connect(function()
		sliding = false
		dodging = false
		wallRunning = false
		sprintToggled = false
		shiftHeld = false
		sprintActive = false
		lastSprinting = false
		footstepAccum = 0
	end)
]====],
	"sprintActive = false\n\t\tlastSprinting = false\n\t\tfootstepAccum = 0",
	"MovementClient death audio reset"
)

-- ===== 9. HatchClient: touch PULL click (hatch kit sounds stay as they are) =====
local hatchClient = mustFind(StarterPlayerScripts, "HatchClient")
patchText(
	hatchClient,
	[====[
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StealCard = Remotes:WaitForChild("StealCard")
local PlaceCard = Remotes:WaitForChild("PlaceCard")
]====],
	[====[
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StealCard = Remotes:WaitForChild("StealCard")
local PlaceCard = Remotes:WaitForChild("PlaceCard")
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
]====],
	'local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))',
	"HatchClient audio require"
)
patchText(
	hatchClient,
	[====[
	stealButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			startHold()
		end
	end)
]====],
	[====[
	stealButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			pcall(function()
				AudioController.playUI("ui_click")
			end)
			startHold()
		end
	end)
]====],
	'AudioController.playUI("ui_click")',
	"HatchClient PULL button click"
)

-- ===== 10. TreadmillClient: touch TRAIN click =====
local treadmillClient = mustFind(StarterPlayerScripts, "TreadmillClient")
patchText(
	treadmillClient,
	[====[
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrainTreadmill = Remotes:WaitForChild("TrainTreadmill")
]====],
	[====[
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrainTreadmill = Remotes:WaitForChild("TrainTreadmill")
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
]====],
	'local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))',
	"TreadmillClient audio require"
)
patchText(
	treadmillClient,
	[====[
	trainButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			startHold()
		end
	end)
]====],
	[====[
	trainButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			pcall(function()
				AudioController.playUI("ui_click")
			end)
			startHold()
		end
	end)
]====],
	'AudioController.playUI("ui_click")',
	"TreadmillClient TRAIN button click"
)

-- ===== 11. HudClient: settings panel, panel sounds, button clicks, buy/error/coin =====
local hudGui = mustFind(StarterGui, "Hud")
local hudClient = mustFind(hudGui, "HudClient")

patchText(
	hudClient,
	[====[
local UpgradeTreadmill = Remotes:WaitForChild("UpgradeTreadmill")

local player = Players.LocalPlayer
]====],
	[====[
local UpgradeTreadmill = Remotes:WaitForChild("UpgradeTreadmill")
local SetAudioSettings = Remotes:WaitForChild("SetAudioSettings")
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))

-- Sound helper: audio never breaks HUD actions.
local function sfx(name)
	pcall(function()
		AudioController.playUI(name)
	end)
end

local player = Players.LocalPlayer
]====],
	'local SetAudioSettings = Remotes:WaitForChild("SetAudioSettings")',
	"HudClient audio requires"
)

patchText(
	hudClient,
	[====[
	b.MouseButton1Click:Connect(function()
		if onClick then
			onClick()
		end
	end)
]====],
	[====[
	b.MouseButton1Click:Connect(function()
		sfx("ui_click")
		if onClick then
			onClick()
		end
	end)
]====],
	'sfx("ui_click")\n\t\tif onClick then',
	"HudClient button click sound"
)

patchText(
	hudClient,
	[====[
slowSwitch.MouseButton1Click:Connect(function()
	slowMode = not slowMode
]====],
	[====[
slowSwitch.MouseButton1Click:Connect(function()
	sfx("ui_click")
	slowMode = not slowMode
]====],
	'sfx("ui_click")\n\tslowMode = not slowMode',
	"HudClient slow mode click sound"
)

patchText(
	hudClient,
	[====[
x2Button.MouseButton1Click:Connect(function() toast("x2 boost comes later.") end)
]====],
	[====[
x2Button.MouseButton1Click:Connect(function()
	sfx("ui_click")
	toast("x2 boost comes later.")
end)
]====],
	'sfx("ui_click")\n\ttoast("x2 boost comes later.")',
	"HudClient x2 click sound"
)

patchText(
	hudClient,
	[====[
local smallButton = newButton(bottomRight, "SmallButton", "", UDim2.new(1, -222, 1, -122), UDim2.fromOffset(48, 48), Vector2.new(1, 1), Color3.fromRGB(22, 78, 150), Color3.fromRGB(8, 26, 54), "", function() toast("More options come later.") end, nil, nil, 16)
smallButton.Label.Text = "▫"
]====],
	[====[
local smallButton = newButton(bottomRight, "SmallButton", "", UDim2.new(1, -222, 1, -122), UDim2.fromOffset(48, 48), Vector2.new(1, 1), Color3.fromRGB(22, 78, 150), Color3.fromRGB(8, 26, 54), "", function()
	openPanel("settings")
end, nil, nil, 16)
smallButton.Label.Text = "⚙"
]====],
	'smallButton.Label.Text = "⚙"',
	"HudClient settings button"
)

patchText(
	hudClient,
	[====[
local openPanel, showResults
]====],
	[====[
local openPanel, showResults, changeAudioSettings
]====],
	"local openPanel, showResults, changeAudioSettings",
	"HudClient changeAudioSettings forward declaration"
)

patchText(
	hudClient,
	[====[
local closeButton = newButton(panel, "CloseButton", "X", UDim2.new(1, -12, 0, 8), UDim2.fromOffset(40, 40), Vector2.new(1, 0), Color3.fromRGB(24, 78, 148), Color3.fromRGB(8, 26, 54), "", function() overlay.Visible = false end, nil, nil, 20)
]====],
	[====[
local closeButton = newButton(panel, "CloseButton", "X", UDim2.new(1, -12, 0, 8), UDim2.fromOffset(40, 40), Vector2.new(1, 0), Color3.fromRGB(24, 78, 148), Color3.fromRGB(8, 26, 54), "", function()
	overlay.Visible = false
	sfx("ui_close")
end, nil, nil, 20)
]====],
	'overlay.Visible = false\n\tsfx("ui_close")',
	"HudClient panel close sound"
)

patchText(
	hudClient,
	[====[
local resClose = newButton(resPanel, "ResClose", "OK", UDim2.new(0.5, 0, 1, -14), UDim2.fromOffset(160, 46), Vector2.new(0.5, 1), Color3.fromRGB(22, 110, 190), Color3.fromRGB(10, 55, 120), "", function() resOverlay.Visible = false end, nil, nil, 22)
]====],
	[====[
local resClose = newButton(resPanel, "ResClose", "OK", UDim2.new(0.5, 0, 1, -14), UDim2.fromOffset(160, 46), Vector2.new(0.5, 1), Color3.fromRGB(22, 110, 190), Color3.fromRGB(10, 55, 120), "", function()
	resOverlay.Visible = false
	sfx("ui_close")
end, nil, nil, 22)
]====],
	'resOverlay.Visible = false\n\tsfx("ui_close")',
	"HudClient result close sound"
)

patchText(
	hudClient,
	[====[
	resOverlay.Visible = true
	resOverlay.BackgroundTransparency = 0.7
	TweenService:Create(resOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.45 }):Play()
	playWindowOpen(resPanel, resGlow, fitScaleFor(930, 630))
end
]====],
	[====[
	resOverlay.Visible = true
	resOverlay.BackgroundTransparency = 0.7
	TweenService:Create(resOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.45 }):Play()
	playWindowOpen(resPanel, resGlow, fitScaleFor(930, 630))
	sfx("ui_open")
	pcall(function()
		AudioController.playMusicMoment("pack_open_loop", AudioLogic.PackMomentSeconds)
	end)
end
]====],
	'AudioController.playMusicMoment("pack_open_loop"',
	"HudClient pack open sound"
)

patchText(
	hudClient,
	[====[
local panelTitles = { pack = "PACK INFO", shop = "SHOP", index = "INDEX", units = "UNITS", inv = "INVENTORY", rebirth = "REBIRTH", helpers = "STUDIO ASSISTANTS", treadmill = "TREADMILL", upgrades = "UPGRADE BOARD" }
]====],
	[====[
local panelTitles = { pack = "PACK INFO", shop = "SHOP", index = "INDEX", units = "UNITS", inv = "INVENTORY", rebirth = "REBIRTH", helpers = "STUDIO ASSISTANTS", treadmill = "TREADMILL", upgrades = "UPGRADE BOARD", settings = "SETTINGS" }
]====],
	'settings = "SETTINGS"',
	"HudClient settings panel title"
)

patchText(
	hudClient,
	[====[
		bb.Label.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	if not quiet then
		overlay.Visible = true
]====],
	[====[
		bb.Label.AnchorPoint = Vector2.new(0.5, 0.5)
	elseif kind == "settings" then
		local st = state or {}
		local muted = st.audioMuted == true
		local volume = AudioLogic.clampVolume(st.audioVolume)
		local pct = math.floor(volume * 100 + 0.5)
		local head = addRow(52, Color3.fromRGB(10, 34, 66))
		plainText(head, "SettingsTitle", "SOUND SETTINGS", UDim2.fromOffset(14, 0), UDim2.new(1, -28, 1, 0), Enum.Font.GothamBold, 20, Color3.fromRGB(160, 232, 255))
		local srow = addRow(86)
		plainText(srow, "MuteLabel", "Mute all music and sound", UDim2.fromOffset(16, 0), UDim2.fromScale(0.55, 1), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245))
		local muteBtn = newButton(srow, "MuteToggle", muted and "SOUND: OFF" or "SOUND: ON", UDim2.new(1, -12, 0.5, 0), UDim2.fromOffset(200, 56), Vector2.new(1, 0.5), muted and Color3.fromRGB(150, 32, 52) or Color3.fromRGB(22, 110, 190), muted and Color3.fromRGB(66, 12, 26) or Color3.fromRGB(10, 55, 120), "", function()
			changeAudioSettings(not muted, volume)
		end, nil, nil, 20)
		muteBtn.Icon.Visible = false
		muteBtn.Label.Position = UDim2.fromScale(0.5, 0.5)
		muteBtn.Label.Size = UDim2.fromScale(1, 1)
		muteBtn.Label.AnchorPoint = Vector2.new(0.5, 0.5)

		local vrow = addRow(120)
		plainText(vrow, "VolumeLabel", "Master volume: " .. pct .. "%", UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 28), Enum.Font.GothamBold, 19, Color3.fromRGB(235, 245, 255))
		local barBack = Instance.new("Frame")
		barBack.Name = "VolumeBar"
		barBack.Position = UDim2.fromOffset(16, 44)
		barBack.Size = UDim2.new(0.55, 0, 0, 22)
		barBack.BackgroundColor3 = Color3.fromRGB(4, 14, 30)
		barBack.BorderSizePixel = 0
		barBack.Parent = vrow
		addCorner(barBack, 4)
		addStroke(barBack, 1, Color3.fromRGB(30, 110, 190))
		local barFill = Instance.new("Frame")
		barFill.Name = "Fill"
		barFill.Size = UDim2.fromScale(volume, 1)
		barFill.BackgroundColor3 = SYS_CYAN
		barFill.BorderSizePixel = 0
		barFill.Parent = barBack
		addCorner(barFill, 4)
		local minus = newButton(vrow, "VolumeDown", "-", UDim2.new(1, -248, 0, 34), UDim2.fromOffset(64, 56), Vector2.new(0, 0), Color3.fromRGB(24, 78, 148), Color3.fromRGB(8, 26, 54), "", function()
			changeAudioSettings(muted, math.floor(math.max(0, volume - 0.1) * 10 + 0.5) / 10)
		end, nil, nil, 26)
		minus.Icon.Visible = false
		minus.Label.Position = UDim2.fromScale(0.5, 0.5)
		minus.Label.Size = UDim2.fromScale(1, 1)
		minus.Label.AnchorPoint = Vector2.new(0.5, 0.5)
		local plus = newButton(vrow, "VolumeUp", "+", UDim2.new(1, -12, 0, 34), UDim2.fromOffset(64, 56), Vector2.new(1, 0), Color3.fromRGB(24, 78, 148), Color3.fromRGB(8, 26, 54), "", function()
			changeAudioSettings(muted, math.floor(math.min(1, volume + 0.1) * 10 + 0.5) / 10)
		end, nil, nil, 26)
		plus.Icon.Visible = false
		plus.Label.Position = UDim2.fromScale(0.5, 0.5)
		plus.Label.Size = UDim2.fromScale(1, 1)
		plus.Label.AnchorPoint = Vector2.new(0.5, 0.5)
		local note = addRow(58)
		plainText(note, "SettingsNote", "Volume steps are 10%. Settings are saved to your player data and load again next visit. Music is calm in the base and on plots, and tense in the zone lanes.", UDim2.fromOffset(16, 0), UDim2.new(1, -32, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(150, 225, 255), Enum.TextXAlignment.Left, true)
	end
	if not quiet then
		sfx("ui_open")
		overlay.Visible = true
]====],
	'elseif kind == "settings" then',
	"HudClient settings panel + panel open sound"
)

patchText(
	hudClient,
	[====[
		if ok then
			toast(msg or (success and "Upgraded." or "Cannot buy."))
		else
			toast("Upgrade failed.")
		end
]====],
	[====[
		if ok then
			toast(msg or (success and "Upgraded." or "Cannot buy."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Upgrade failed.")
			sfx("ui_error")
		end
]====],
	'sfx(if success then "ui_buy" else "ui_error")\n\t\telse\n\t\t\ttoast("Upgrade failed.")',
	"HudClient upgrade buy/error sound"
)

patchText(
	hudClient,
	[====[
		if ok then
			toast(msg or (success and "Rebirth complete." or "Cannot rebirth."))
		else
			toast("Rebirth failed.")
		end
]====],
	[====[
		if ok then
			toast(msg or (success and "Rebirth complete." or "Cannot rebirth."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Rebirth failed.")
			sfx("ui_error")
		end
]====],
	'toast("Rebirth failed.")\n\t\t\tsfx("ui_error")',
	"HudClient rebirth buy/error sound"
)

patchText(
	hudClient,
	[====[
		if ok then
			toast(msg or (success and "Helper hired." or "Cannot buy helper."))
		else
			toast("Helper purchase failed.")
		end
]====],
	[====[
		if ok then
			toast(msg or (success and "Helper hired." or "Cannot buy helper."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Helper purchase failed.")
			sfx("ui_error")
		end
]====],
	'toast("Helper purchase failed.")\n\t\t\tsfx("ui_error")',
	"HudClient helper buy/error sound"
)

patchText(
	hudClient,
	[====[
		if ok then
			toast(msg or (success and "Treadmill upgraded." or "Cannot upgrade treadmill."))
		else
			toast("Treadmill upgrade failed.")
		end
]====],
	[====[
		if ok then
			toast(msg or (success and "Treadmill upgraded." or "Cannot upgrade treadmill."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Treadmill upgrade failed.")
			sfx("ui_error")
		end
]====],
	'toast("Treadmill upgrade failed.")\n\t\t\tsfx("ui_error")',
	"HudClient treadmill buy/error sound"
)

patchText(
	hudClient,
	[====[
		if ok then
			toast(msg or (success and "Done." or "Cannot do that."))
		else
			toast(if action == "sell" then "Sell failed." else "Could not update unit.")
		end
]====],
	[====[
		if ok then
			toast(msg or (success and "Done." or "Cannot do that."))
			if success then
				sfx(if action == "sell" then "coin" else "ui_click")
			else
				sfx("ui_error")
			end
		else
			toast(if action == "sell" then "Sell failed." else "Could not update unit.")
			sfx("ui_error")
		end
]====],
	'if action == "sell" then "coin" else "ui_click"',
	"HudClient duplicate sell coin + unit error sound"
)

patchText(
	hudClient,
	[====[
			if ready then
				confirmRebirthFlow()
			else
				toast("Rebirth needs " .. need .. " Speed.")
			end
]====],
	[====[
			if ready then
				confirmRebirthFlow()
			else
				toast("Rebirth needs " .. need .. " Speed.")
				sfx("ui_error")
			end
]====],
	'toast("Rebirth needs " .. need .. " Speed.")\n\t\t\t\tsfx("ui_error")',
	"HudClient rebirth not ready error sound"
)

patchText(
	hudClient,
	[====[
				if i == curTier then
					toast("You already own " .. def.Name .. ".")
				elseif i < curTier then
					toast("You already own a better helper.")
				else
]====],
	[====[
				if i == curTier then
					toast("You already own " .. def.Name .. ".")
					sfx("ui_error")
				elseif i < curTier then
					toast("You already own a better helper.")
					sfx("ui_error")
				else
]====],
	'toast("You already own a better helper.")\n\t\t\t\t\tsfx("ui_error")',
	"HudClient helper owned error sound"
)

patchText(
	hudClient,
	[====[
				if maxed then
					toast(def.Name .. " is at max level.")
				else
]====],
	[====[
				if maxed then
					toast(def.Name .. " is at max level.")
					sfx("ui_error")
				else
]====],
	'toast(def.Name .. " is at max level.")\n\t\t\t\t\tsfx("ui_error")',
	"HudClient max upgrade error sound"
)

patchText(
	hudClient,
	[====[
function refresh()
	if not state then
		return
	end
	speedValue.Text = formatNumber(state.speed)
]====],
	[====[
changeAudioSettings = function(muted, volume)
	local clean = AudioLogic.sanitizeSettings({ audioMuted = muted == true, audioVolume = volume })
	pcall(function()
		AudioController.applySettings(clean.audioMuted, clean.audioVolume)
	end)
	if state then
		state.audioMuted = clean.audioMuted
		state.audioVolume = clean.audioVolume
	end
	if overlay.Visible and panelKind == "settings" then
		openPanel("settings", true)
	end
	task.spawn(function()
		local ok, saved = pcall(function()
			return SetAudioSettings:InvokeServer(clean.audioMuted, clean.audioVolume)
		end)
		if not ok or saved == false then
			toast("Sound settings could not be saved.")
		end
	end)
end

function refresh()
	if not state then
		return
	end
	pcall(function()
		AudioController.applySettings(state.audioMuted == true, state.audioVolume)
	end)
	speedValue.Text = formatNumber(state.speed)
]====],
	"changeAudioSettings = function(muted, volume)",
	"HudClient changeAudioSettings + refresh apply"
)

-- ===== 12. Save =====
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
