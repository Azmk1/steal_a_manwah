--!strict
-- AtmosClient: per-zone lighting and atmosphere for 0.78.0 (Roblox v70), client only.
-- Reads ReplicatedStorage.AtmosCatalog (pure data) and blends Lighting, Sky, Atmosphere, Bloom,
-- SunRays and ColorGrade to the profile of the area the player stands in:
--   * safe zone (z >= SafeZoneZ, or x outside the corridor) -> Profiles.safe
--   * zone p1..p6 from the lane Z: floor((ZoneTopZ - z) / ZoneLength) + 1, clamped to 1..6
-- A zone change tweens over TweenSeconds (0.8 s). Two equal 0.5 s reads are needed first, so
-- hovering on a lane border cannot flicker the look.
-- Accent glow lights (Workspace.MapAdditions.ZoneAtmos): only the current area's lights stay
-- enabled, so at most 4 new PointLights are on at once (8 near the safe zone line).
-- SLOW MODE (player attribute "SlowMode" == true, set by the existing toggle):
--   * all 28 glow lights off, Bloom off, SunRays off, Atmosphere density 0.12, Haze 1.00
--   * one fixed readable dusk profile (Slow in the catalog), no zone tweens
--   * walk speed, coins, income, saves and remotes are never touched
-- No per-frame hooks: one 2 Hz zone check loop, one attribute signal, TweenService only on a
-- zone change. Every connection is owned by this LocalScript for the life of the player.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AtmosCatalog = require(ReplicatedStorage:WaitForChild("AtmosCatalog"))

type Profile = {
	id: string,
	clockTime: number,
	brightness: number,
	ambient: string,
	outdoorAmbient: string,
	exposure: number,
	envDiffuse: number,
	envSpec: number,
	shadowSoftness: number,
	fogColor: string,
	fogStart: number,
	fogEnd: number,
	sky: {
		celestialBodiesShown: boolean,
		moonAngularSize: number,
		starCount: number,
		sunAngularSize: number,
	},
	atmosphere: {
		color: string,
		decay: string,
		density: number,
		glare: number,
		haze: number,
		offset: number,
	},
	bloom: { enabled: boolean, intensity: number, size: number, threshold: number },
	sunRays: { enabled: boolean, intensity: number, spread: number },
	grade: { enabled: boolean, brightness: number, contrast: number, saturation: number, tintColor: string },
}

local catalog: any = AtmosCatalog
local profiles: { [string]: Profile } = catalog.Profiles
local slowProfile: Profile = catalog.Slow
local TWEEN_SECONDS: number = catalog.TweenSeconds
local SAFE_KEY = "safe"
local ZONE_ORDER: { string } = catalog.ZoneOrder

local player = Players.LocalPlayer

local sky: any = Lighting:FindFirstChild("Sky") or Lighting:FindFirstChildOfClass("Sky")
local atmosphere: any = Lighting:FindFirstChild("Atmosphere") or Lighting:FindFirstChildOfClass("Atmosphere")
local bloom: any = Lighting:FindFirstChild("Bloom") or Lighting:FindFirstChildOfClass("BloomEffect")
local sunRays: any = Lighting:FindFirstChild("SunRays") or Lighting:FindFirstChildOfClass("SunRaysEffect")
local grade: any = Lighting:FindFirstChild("ColorGrade") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect")

if not (sky and atmosphere and bloom and sunRays and grade) then
	warn("[AtmosClient] Lighting children missing (Sky / Atmosphere / Bloom / SunRays / ColorGrade); atmosphere off")
	return
end

local state = {
	current = SAFE_KEY :: string,
	pending = "" :: string,
	pendingReads = 0 :: number,
	slow = false :: boolean,
	tweens = {} :: { Tween },
}

local function hex(value: string): Color3
	local r = tonumber(string.sub(value, 2, 3), 16) or 0
	local g = tonumber(string.sub(value, 4, 5), 16) or 0
	local b = tonumber(string.sub(value, 6, 7), 16) or 0
	return Color3.fromRGB(r, g, b)
end

local function cancelTweens()
	for _, tween in ipairs(state.tweens) do
		tween:Cancel()
	end
	table.clear(state.tweens)
end

local function tweenTo(target: Instance, seconds: number, goals: { [string]: any })
	if seconds <= 0 then
		for key, value in pairs(goals) do
			(target :: any)[key] = value
		end
		return
	end
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local tween = TweenService:Create(target, info, goals)
	table.insert(state.tweens, tween)
	tween:Play()
end

-- Apply one profile. seconds = 0 sets values at once (join and SLOW MODE). Booleans are set
-- directly because TweenService does not blend them.
local function applyProfile(profile: Profile, seconds: number, slow: boolean)
	cancelTweens()
	local bloomOn = profile.bloom.enabled and not slow
	local raysOn = profile.sunRays.enabled and not slow
	bloom.Enabled = bloomOn
	sunRays.Enabled = raysOn
	grade.Enabled = profile.grade.enabled
	sky.CelestialBodiesShown = profile.sky.celestialBodiesShown

	tweenTo(Lighting, seconds, {
		Ambient = hex(profile.ambient),
		Brightness = profile.brightness,
		ClockTime = profile.clockTime,
		EnvironmentDiffuseScale = profile.envDiffuse,
		EnvironmentSpecularScale = profile.envSpec,
		ExposureCompensation = profile.exposure,
		FogColor = hex(profile.fogColor),
		FogEnd = profile.fogEnd,
		FogStart = profile.fogStart,
		OutdoorAmbient = hex(profile.outdoorAmbient),
		ShadowSoftness = profile.shadowSoftness,
	})
	tweenTo(sky, seconds, {
		MoonAngularSize = profile.sky.moonAngularSize,
		StarCount = profile.sky.starCount,
		SunAngularSize = profile.sky.sunAngularSize,
	})
	tweenTo(atmosphere, seconds, {
		Color = hex(profile.atmosphere.color),
		Decay = hex(profile.atmosphere.decay),
		Density = profile.atmosphere.density,
		Glare = profile.atmosphere.glare,
		Haze = profile.atmosphere.haze,
		Offset = profile.atmosphere.offset,
	})
	tweenTo(bloom, seconds, {
		Intensity = profile.bloom.intensity,
		Size = profile.bloom.size,
		Threshold = profile.bloom.threshold,
	})
	tweenTo(sunRays, seconds, {
		Intensity = profile.sunRays.intensity,
		Spread = profile.sunRays.spread,
	})
	tweenTo(grade, seconds, {
		Brightness = profile.grade.brightness,
		Contrast = profile.grade.contrast,
		Saturation = profile.grade.saturation,
		TintColor = hex(profile.grade.tintColor),
	})
end

local zoneAtmosFolder: Instance? = nil

local function lightFolder(): Instance?
	if zoneAtmosFolder ~= nil and zoneAtmosFolder.Parent ~= nil then
		return zoneAtmosFolder
	end
	local mapAdditions = Workspace:FindFirstChild("MapAdditions")
	local found = mapAdditions and mapAdditions:FindFirstChild("ZoneAtmos")
	zoneAtmosFolder = found
	return found
end

-- Only the current area's accent lights are enabled; SLOW MODE turns all of them off.
local function setLights(area: string, slow: boolean)
	local folder = lightFolder()
	if not folder then
		return
	end
	for _, areaFolder in ipairs(folder:GetChildren()) do
		local enabled = (not slow) and areaFolder.Name == area
		for _, part in ipairs(areaFolder:GetChildren()) do
			local light = part:FindFirstChildOfClass("PointLight")
			if light then
				(light :: any).Enabled = enabled
			end
		end
	end
end

local function areaAt(x: number, z: number): string
	if z >= catalog.SafeZoneZ then
		return SAFE_KEY
	end
	if x < catalog.CorridorXMin or x > catalog.CorridorXMax then
		return SAFE_KEY
	end
	local index = math.floor((catalog.ZoneTopZ - z) / catalog.ZoneLength) + 1
	if index < 1 then
		index = 1
	elseif index > #ZONE_ORDER then
		index = #ZONE_ORDER
	end
	return ZONE_ORDER[index]
end

local function playerPosition(): (number?, number?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local p = root.Position
		return p.X, p.Z
	end
	return nil, nil
end

local function applyArea(area: string, seconds: number)
	state.current = area
	local profile = profiles[area] or profiles[SAFE_KEY]
	if state.slow then
		applyProfile(slowProfile, 0, true)
		setLights(area, true)
	else
		applyProfile(profile, seconds, false)
		setLights(area, false)
	end
end

local function onSlowChanged()
	local slow = player:GetAttribute("SlowMode") == true
	if slow == state.slow then
		return
	end
	state.slow = slow
	state.pending = ""
	state.pendingReads = 0
	if slow then
		cancelTweens()
		applyProfile(slowProfile, 0, true)
		setLights(state.current, true)
	else
		applyArea(state.current, TWEEN_SECONDS)
	end
end

-- Join: set the current area at once (no tween).
state.slow = player:GetAttribute("SlowMode") == true
do
	local x, z = playerPosition()
	if x ~= nil and z ~= nil then
		state.current = areaAt(x, z)
	end
end
applyArea(state.current, 0)

player:GetAttributeChangedSignal("SlowMode"):Connect(onSlowChanged)

-- Zone watcher: 2 Hz timer (not a RunService hook), paused while SLOW MODE is on.
task.spawn(function()
	while true do
		task.wait(0.5)
		if not state.slow then
			local x, z = playerPosition()
			if x ~= nil and z ~= nil then
				local area = areaAt(x, z)
				if area == state.current then
					state.pending = ""
					state.pendingReads = 0
				elseif area == state.pending then
					state.pendingReads += 1
					if state.pendingReads >= 2 then
						state.pending = ""
						state.pendingReads = 0
						applyArea(area, TWEEN_SECONDS)
					end
				else
					state.pending = area
					state.pendingReads = 1
				end
			end
		end
	end
end)
