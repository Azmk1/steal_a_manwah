--!strict
-- SlowModeClient: applies the SLOW MODE graphics profile on this client only.
-- SLOW MODE is a graphics toggle for weak phones. It never changes walk speed.
-- When the toggle is off nothing here runs and the place looks exactly as before.
-- When on:
--   * lower the saved quality level, drop GlobalShadows and shorten shadow/render distance
--   * VFX scripts read the SlowMode attribute and thin or stop wind streaks, particles and trails
--   * hide distant zone props and landmarks beyond the profile distance
--   * cap the number of unit rigs animating around the player
--   * stop off-screen particle spawners and positional sounds (music is handled by AudioController)

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserSettings = game:GetService("UserGameSettings")
local Workspace = game:GetService("Workspace")

local SlowModeLogic = require(ReplicatedStorage:WaitForChild("SlowModeLogic"))

local player = Players.LocalPlayer
local mapAdditions = Workspace:WaitForChild("MapAdditions")

local state = {
	applied = false,
	qualitySaved = false,
	savedQuality = nil :: any,
	savedShadows = true,
	savedPrioritize = true,
	savedStreamingRadius = nil :: any,
	hiddenProps = {} :: { [Instance]: Instance },
	disabledEmitters = {} :: { [Instance]: boolean },
	pausedSounds = {} :: { [Instance]: boolean },
	stoppedUnits = {} :: { [Instance]: boolean },
	loopRunning = false,
	lastApplyPos = nil :: Vector3?,
}

local function slowActive(): boolean
	return player:GetAttribute("SlowMode") == true
end

local function getQualitySettings(): any
	return UserSettings
end

local function applyGraphics(enabled: boolean)
	if enabled then
		if not state.qualitySaved then
			local settings = getQualitySettings()
			if settings then
				local ok, saved = pcall(function()
					return settings.SavedQualityLevel
				end)
				if ok then
					state.savedQuality = saved
					state.qualitySaved = true
				end
			end
			state.savedShadows = Lighting.GlobalShadows
			local okPrior, savedPrior = pcall(function()
				return (Lighting :: any).PrioritizeLightingQuality
			end)
			if okPrior then
				state.savedPrioritize = savedPrior == true
			end
			local okRadius, radius = pcall(function()
				return Workspace.StreamingTargetRadius
			end)
			if okRadius and type(radius) == "number" then
				state.savedStreamingRadius = radius
			end
		end
		local profile = SlowModeLogic.profile(true)
		local settings = getQualitySettings()
		if settings then
			pcall(function()
				local enumValue = (Enum :: any).SavedQualitySetting[profile.qualitySetting]
				if enumValue ~= nil then
					settings.SavedQualityLevel = enumValue
				end
			end)
		end
		pcall(function()
			Lighting.GlobalShadows = profile.globalShadows
		end)
		pcall(function()
			(Lighting :: any).PrioritizeLightingQuality = profile.prioritizeLightingQuality
		end)
		pcall(function()
			if type(state.savedStreamingRadius) == "number" and state.savedStreamingRadius > profile.renderDistance then
				Workspace.StreamingTargetRadius = profile.renderDistance
			end
		end)
	else
		if state.qualitySaved then
			local settings = getQualitySettings()
			if settings and state.savedQuality ~= nil then
				pcall(function()
					settings.SavedQualityLevel = state.savedQuality
				end)
			end
		end
		pcall(function()
			Lighting.GlobalShadows = state.savedShadows
		end)
		pcall(function()
			(Lighting :: any).PrioritizeLightingQuality = state.savedPrioritize
		end)
		pcall(function()
			if type(state.savedStreamingRadius) == "number" then
				Workspace.StreamingTargetRadius = state.savedStreamingRadius
			end
		end)
		state.qualitySaved = false
	end
end

local function cameraPosition(): Vector3
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.CFrame.Position
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return Vector3.new(0, 0, 0)
end

local function modelPosition(model: Instance): Vector3?
	if model:IsA("BasePart") then
		return model.Position
	end
	if model:IsA("Model") then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				return d.Position
			end
		end
		local okPivot, cf = pcall(function()
			return (model :: Model):GetPivot()
		end)
		if okPivot then
			return cf.Position
		end
	end
	return nil
end

local function setModelHidden(model: Instance, hidden: boolean)
	if hidden then
		if state.hiddenProps[model] == nil and model.Parent ~= nil then
			state.hiddenProps[model] = model.Parent
			model.Parent = nil
		end
	elseif state.hiddenProps[model] ~= nil then
		local parent = state.hiddenProps[model]
		state.hiddenProps[model] = nil
		if model.Parent == nil and parent ~= nil then
			model.Parent = parent
		end
	end
end

local function hidesSmallDecor(model: Instance, profile: SlowModeLogic.Profile): boolean
	if not profile.enabled then
		return false
	end
	if model:GetAttribute("SlowHide") == true then
		return true
	end
	return SlowModeLogic.hidesDecor(model:GetAttribute("ArtKind"), true)
end

local function updateZoneProps(profile: SlowModeLogic.Profile)
	local camPos = cameraPosition()
	local zoneArt = mapAdditions:FindFirstChild("ZoneArt")
	if zoneArt then
		for _, folderName in ipairs({ "Landmarks", "ZoneProps" }) do
			local folder = zoneArt:FindFirstChild(folderName)
			if folder then
				for _, model in ipairs(folder:GetChildren()) do
					local pos = modelPosition(model)
					local distance = if pos then (pos - camPos).Magnitude else 0
					local hide = hidesSmallDecor(model, profile) or SlowModeLogic.beyondDistance(distance, profile)
					setModelHidden(model, hide)
				end
			end
		end
	end
	-- Zone detail repeat props (0.43.0): hide all small decorative props at any distance.
	local zoneDetail = mapAdditions:FindFirstChild("ZoneDetail")
	if zoneDetail then
		for _, zoneFolder in ipairs(zoneDetail:GetChildren()) do
			local props = zoneFolder:FindFirstChild("Props")
			if props then
				for _, model in ipairs(props:GetChildren()) do
					local pos = modelPosition(model)
					local distance = if pos then (pos - camPos).Magnitude else 0
					local hide = hidesSmallDecor(model, profile) or SlowModeLogic.beyondDistance(distance, profile)
					setModelHidden(model, hide)
				end
			end
		end
	end
end

local function stopRigAnimations(model: Instance)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local ok, tracks = pcall(function()
			return animator:GetPlayingAnimationTracks()
		end)
		if ok and type(tracks) == "table" then
			for _, track in ipairs(tracks) do
				pcall(function()
					track:Stop()
				end)
			end
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			pcall(function()
				d.Enabled = false
			end)
		end
	end
end

local function updateUnits(profile: SlowModeLogic.Profile)
	local units = mapAdditions:FindFirstChild("Units")
	if not units then
		return
	end
	local camPos = cameraPosition()
	local rigs: { { id: any, distance: number } } = {}
	for _, model in ipairs(units:GetChildren()) do
		if model:IsA("Model") then
			local pos = modelPosition(model)
			local distance = if pos then (pos - camPos).Magnitude else 0
			table.insert(rigs, { id = model, distance = distance })
		end
	end
	local kept = SlowModeLogic.chooseAnimated(rigs, profile)
	for _, rig in ipairs(rigs) do
		if not SlowModeLogic.shouldAnimate(rig.id, kept) then
			stopRigAnimations(rig.id)
			state.stoppedUnits[rig.id] = true
		end
	end
end

local function isOnScreen(cam: Camera, pos: Vector3): boolean
	local ok, point, onScreen = pcall(function()
		return cam:WorldToViewportPoint(pos)
	end)
	if not ok then
		return true
	end
	local vp = cam.ViewportSize
	return onScreen == true and point.X >= -64 and point.X <= vp.X + 64 and point.Y >= -64 and point.Y <= vp.Y + 64
end

local function sourcePosition(inst: Instance): Vector3?
	local current: Instance? = inst
	while current ~= nil and current ~= Workspace do
		if current:IsA("BasePart") then
			return current.Position
		end
		current = current.Parent
	end
	return nil
end

local function updateSpawners(profile: SlowModeLogic.Profile)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cameraPosition()
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			local pos = sourcePosition(d)
			if pos then
				local distance = (pos - camPos).Magnitude
				local keep = SlowModeLogic.shouldKeepSpawner(distance, isOnScreen(cam, pos), profile)
				if keep then
					if state.disabledEmitters[d] ~= nil then
						state.disabledEmitters[d] = nil
						pcall(function()
							(d :: any).Enabled = true
						end)
					end
				else
					state.disabledEmitters[d] = true
					pcall(function()
						(d :: any).Enabled = false
					end)
				end
			end
		elseif d:IsA("Sound") then
			local pos = sourcePosition(d)
			if pos then
				local distance = (pos - camPos).Magnitude
				local keep = SlowModeLogic.shouldKeepSound(distance, isOnScreen(cam, pos), profile)
				if keep then
					if state.pausedSounds[d] ~= nil then
						state.pausedSounds[d] = nil
						pcall(function()
							(d :: any):Resume()
						end)
					end
				else
					if state.pausedSounds[d] == nil then
						state.pausedSounds[d] = true
						pcall(function()
							(d :: any):Pause()
						end)
					end
				end
			end
		end
	end
end

local function restoreAll()
	for model in pairs(state.hiddenProps) do
		setModelHidden(model, false)
	end
	for emitter in pairs(state.disabledEmitters) do
		pcall(function()
			(emitter :: any).Enabled = true
		end)
	end
	state.disabledEmitters = {}
	for sound in pairs(state.pausedSounds) do
		pcall(function()
			(sound :: any):Resume()
		end)
	end
	state.pausedSounds = {}
	state.stoppedUnits = {}
end

local function apply()
	local enabled = slowActive()
	if enabled then
		local profile = SlowModeLogic.profile(true)
		applyGraphics(true)
		updateZoneProps(profile)
		updateUnits(profile)
		updateSpawners(profile)
		state.applied = true
	else
		if state.applied then
			restoreAll()
			applyGraphics(false)
			state.applied = false
		end
	end
end

local function startLoop()
	if state.loopRunning then
		return
	end
	state.loopRunning = true
	task.spawn(function()
		-- 0.44.0 perf pass: 2 s timer and skip the zone prop scan while the camera is still.
		while state.loopRunning do
			if slowActive() then
				local camPos = cameraPosition()
				local last = state.lastApplyPos
				if last == nil or (camPos - last).Magnitude >= 4 then
					state.lastApplyPos = camPos
					local ok, err = pcall(apply)
					if not ok then
						warn("[SlowModeClient] " .. tostring(err))
					end
				end
				task.wait(2)
			else
				state.loopRunning = false
				break
			end
		end
	end)
end

player:GetAttributeChangedSignal("SlowMode"):Connect(function()
	state.lastApplyPos = nil
	local ok, err = pcall(apply)
	if not ok then
		warn("[SlowModeClient] " .. tostring(err))
	end
	if slowActive() then
		startLoop()
	end
end)

apply()
if slowActive() then
	startLoop()
end
