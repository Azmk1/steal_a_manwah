-- MovementVfx: LocalScript for StarterPlayerScripts (sibling of MovementVfxMath).
-- Headless movement VFX for Steal a Manhwa Pack: wind streaks, body trail, dust,
-- slide sparks, dodge-dash afterimages, wall-run streaks and a double-jump air
-- ring. Everything is created on this client only.
--
-- How it reads movement:
--   * Speed comes from the HumanoidRootPart velocity every frame.
--   * Sprinting, Sliding, WallRunning and Dashing come from attributes that
--     MovementClient sets on the HumanoidRootPart (Sprinting, Sliding,
--     WallRunning, WallSide, Dashing). If an attribute is missing, a motion
--     heuristic takes over so the VFX still works alone.
--   * Q is the dodge dash key. Without the Dashing attribute, a Q press that
--     causes a speed or position jump starts the dash VFX.
--   * The wall-run camera tilt belongs to MovementClient, so this script does
--     not tilt the camera a second time.
--
-- Quality: High on desktop, Medium on touch-only phones, Low on weak phones
-- (or set QUALITY_OVERRIDE). It also drops one level on its own when frames
-- stay slow. Low quality uses fewer, shorter particles and no screen flash.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VfxMath = require(script.Parent:WaitForChild("MovementVfxMath"))
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local localPlayer = Players.LocalPlayer

-- SLOW MODE is a graphics-only toggle. When it is on, all movement VFX stop and quality is Low.
local function slowModeActive(): boolean
	return localPlayer:GetAttribute("SlowMode") == true
end

-- Uploaded asset ids (see textures/asset_ids.json). Image ids, used as is.
local ASSETS = {
	WindStreak = "rbxassetid://110680587061278",
	WindSwirl = "rbxassetid://130025732818589",
	DustPuff = "rbxassetid://118671952460796",
	ParticleRound = "rbxassetid://96035189912423",
	SpeedLine = "rbxassetid://92137364285086",
	BurstRing = "rbxassetid://133790488680331",
	Afterimage = "rbxassetid://98917491098235",
	Glow = "rbxassetid://74585671190847",
}

-- Solo Leveling system-window palette: cyan, blue, a little purple, navy.
local CYAN = Color3.fromRGB(0, 212, 255)
local BLUE = Color3.fromRGB(30, 144, 255)
local PURPLE = Color3.fromRGB(150, 90, 255)
local WHITE = Color3.fromRGB(244, 250, 255)
local DUST = Color3.fromRGB(205, 232, 255)

-- "Auto" picks by device. "High", "Medium" or "Low" force a level.
local QUALITY_OVERRIDE = "Auto"
-- Set true to test the Low profile on any device.
local FORCE_LOW_END_PHONE = false

local BASE_SPEED = VfxMath.BaseSpeed
local SPRINT_ENTER_SPEED = BASE_SPEED + 1.5
local SPRINT_EXIT_SPEED = BASE_SPEED + 0.6
local SLIDE_MIN_SPEED = 14
local SLIDE_MAX_ROOT_HEIGHT = 2.45
local WALL_MIN_SPEED = BASE_SPEED
local WALL_REACH = 3.6
local DASH_SPEED_JUMP = 4.5
local DASH_STEP_JUMP = 1.5
local DASH_ARM_SECONDS = 0.4
local DASH_COOLDOWN = 0.3
local DASH_RING_SECONDS = 0.32
local DASH_FLASH_SECONDS = 0.18

local function pickQuality(): string
	if slowModeActive() then
		return VfxMath.profile("Low").name
	end
	if QUALITY_OVERRIDE ~= "Auto" then
		return VfxMath.profile(QUALITY_OVERRIDE).name
	end
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return VfxMath.qualityFor(touchOnly, FORCE_LOW_END_PHONE)
end

local quality = pickQuality()
local profile = VfxMath.profile(quality)

-- ===== Local-only effect container =====

local fxFolder = Instance.new("Folder")
fxFolder.Name = "MovementVfxLocal"
fxFolder.Parent = Workspace
local vfx81 = VfxV81Player.new(fxFolder, localPlayer)

local function newFxPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = fxFolder
	return part
end

-- ===== Persistent emitters =====

local function makeStreakEmitter(parent: Part, lifetimeBase: number, speedMin: number, speedMax: number, maxSize: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Streaks"
	emitter.Texture = ASSETS.WindStreak
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, CYAN),
		ColorSequenceKeypoint.new(1, BLUE),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, maxSize * 0.45),
		NumberSequenceKeypoint.new(0.4, maxSize),
		NumberSequenceKeypoint.new(1, maxSize * 0.2),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.2, 0.0),
		NumberSequenceKeypoint.new(0.7, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(lifetimeBase * 0.85 * profile.lifetimeMultiplier, lifetimeBase * 1.15 * profile.lifetimeMultiplier)
	emitter.Speed = NumberRange.new(speedMin, speedMax)
	emitter.SpreadAngle = Vector2.new(5, 5)
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Rotation = NumberRange.new(0, 0)
	emitter.RotSpeed = NumberRange.new(0, 0)
	emitter.Drag = 0
	emitter.Acceleration = Vector3.new(0, 0, 0)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.ZOffset = 1.5
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Parent = parent
	return emitter
end

local cameraPart = newFxPart("CameraWind")
local cameraStreaks = makeStreakEmitter(cameraPart, 0.34, 78, 118, 2.4)

local bodyPart = newFxPart("BodyWind")
local bodyStreaks = makeStreakEmitter(bodyPart, 0.36, 14, 26, 1.8)

local swirlPart = newFxPart("BodySwirl")
local swirlEmitter = Instance.new("ParticleEmitter")
swirlEmitter.Name = "Swirls"
swirlEmitter.Texture = ASSETS.WindSwirl
swirlEmitter.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, CYAN),
	ColorSequenceKeypoint.new(0.6, BLUE),
	ColorSequenceKeypoint.new(1, PURPLE),
})
swirlEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1.0),
	NumberSequenceKeypoint.new(0.5, 2.0),
	NumberSequenceKeypoint.new(1, 2.6),
})
swirlEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.55),
	NumberSequenceKeypoint.new(0.35, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
swirlEmitter.Lifetime = NumberRange.new(0.45 * profile.lifetimeMultiplier, 0.7 * profile.lifetimeMultiplier)
swirlEmitter.Speed = NumberRange.new(1.5, 4.0)
swirlEmitter.SpreadAngle = Vector2.new(60, 60)
swirlEmitter.EmissionDirection = Enum.NormalId.Top
swirlEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
swirlEmitter.Rotation = NumberRange.new(0, 360)
swirlEmitter.RotSpeed = NumberRange.new(-120, 120)
swirlEmitter.Drag = 1.5
swirlEmitter.Acceleration = Vector3.new(0, 2, 0)
swirlEmitter.LightEmission = 1
swirlEmitter.LightInfluence = 0
swirlEmitter.ZOffset = 1
swirlEmitter.Enabled = false
swirlEmitter.Rate = 0
swirlEmitter.Parent = swirlPart

local slidePart = newFxPart("SlideTrail")
local slideDust = Instance.new("ParticleEmitter")
slideDust.Name = "SlideDust"
slideDust.Texture = ASSETS.DustPuff
slideDust.Color = ColorSequence.new(DUST)
slideDust.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.6),
	NumberSequenceKeypoint.new(0.5, 1.4),
	NumberSequenceKeypoint.new(1, 2.1),
})
slideDust.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.35),
	NumberSequenceKeypoint.new(0.4, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
slideDust.Lifetime = NumberRange.new(0.32 * profile.lifetimeMultiplier, 0.55 * profile.lifetimeMultiplier)
slideDust.Speed = NumberRange.new(2.0, 5.0)
slideDust.SpreadAngle = Vector2.new(55, 55)
slideDust.EmissionDirection = Enum.NormalId.Back
slideDust.Orientation = Enum.ParticleOrientation.FacingCamera
slideDust.Rotation = NumberRange.new(0, 360)
slideDust.RotSpeed = NumberRange.new(-70, 70)
slideDust.Drag = 3.5
slideDust.Acceleration = Vector3.new(0, 2.5, 0)
slideDust.LightEmission = 0.3
slideDust.LightInfluence = 0.5
slideDust.ZOffset = 0.5
slideDust.Enabled = false
slideDust.Rate = 0
slideDust.Parent = slidePart

local slideSparks = Instance.new("ParticleEmitter")
slideSparks.Name = "SlideSparks"
slideSparks.Texture = ASSETS.ParticleRound
slideSparks.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.5, CYAN),
	ColorSequenceKeypoint.new(1, BLUE),
})
slideSparks.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.32),
	NumberSequenceKeypoint.new(0.5, 0.18),
	NumberSequenceKeypoint.new(1, 0.04),
})
slideSparks.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.05),
	NumberSequenceKeypoint.new(0.6, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
slideSparks.Lifetime = NumberRange.new(0.14 * profile.lifetimeMultiplier, 0.26 * profile.lifetimeMultiplier)
slideSparks.Speed = NumberRange.new(9, 20)
slideSparks.SpreadAngle = Vector2.new(38, 38)
slideSparks.EmissionDirection = Enum.NormalId.Back
slideSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
slideSparks.Drag = 1
slideSparks.Acceleration = Vector3.new(0, -30, 0)
slideSparks.LightEmission = 1
slideSparks.LightInfluence = 0
slideSparks.ZOffset = 1.5
slideSparks.Enabled = false
slideSparks.Rate = 0
slideSparks.Parent = slidePart

local wallPart = newFxPart("WallWind")
local wallStreaks = makeStreakEmitter(wallPart, 0.3, 30, 54, 2.0)

-- ===== Reusable bursts (temporary parts, cleaned up by Debris) =====

local function dustBurst(position: Vector3, count: number, sizeScale: number)
	if slowModeActive() then
		return
	end
	local part = newFxPart("DustBurst")
	part.CFrame = CFrame.new(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = ASSETS.DustPuff
	emitter.Color = ColorSequence.new(DUST)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5 * sizeScale),
		NumberSequenceKeypoint.new(0.5, 1.4 * sizeScale),
		NumberSequenceKeypoint.new(1, 2.2 * sizeScale),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.35, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	local life = VfxMath.particleLifetime(0.55, quality)
	emitter.Lifetime = NumberRange.new(life * 0.7, life * 1.2)
	emitter.Speed = NumberRange.new(2.5, 6.5)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Orientation = Enum.ParticleOrientation.FacingCamera
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-70, 70)
	emitter.Drag = 4
	emitter.Acceleration = Vector3.new(0, 3.5, 0)
	emitter.LightEmission = 0.35
	emitter.LightInfluence = 0.5
	emitter.ZOffset = 0.8
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Parent = part
	emitter:Emit(count)
	Debris:AddItem(part, 3)
end

local function airBurst(position: Vector3, count: number)
	if slowModeActive() then
		return
	end
	local part = newFxPart("AirBurst")
	part.CFrame = CFrame.new(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = ASSETS.ParticleRound
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, CYAN),
		ColorSequenceKeypoint.new(1, BLUE),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(0.5, 0.26),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.6, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.22 * profile.lifetimeMultiplier, 0.36 * profile.lifetimeMultiplier)
	emitter.Speed = NumberRange.new(7, 12)
	emitter.SpreadAngle = Vector2.new(88, 88)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Drag = 3
	emitter.Acceleration = Vector3.new(0, -6, 0)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.ZOffset = 1.5
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Parent = part
	emitter:Emit(count)
	Debris:AddItem(part, 2)
end

-- ===== Billboard sprites (speed ring, air ring, afterimage ghosts) =====
-- Every sprite follows a curve from MovementVfxMath each frame.

local sprites = {}

local function makeBillboard(part: Part, texture: string, color: Color3, widthStuds: number, heightStuds: number): (BillboardGui, ImageLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "MovementVfxSprite"
	gui.Adornee = part
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.Size = UDim2.fromScale(widthStuds, heightStuds)
	gui.Parent = part

	local label = Instance.new("ImageLabel")
	label.Name = "Image"
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Image = texture
	label.ImageColor3 = color
	label.Size = UDim2.fromScale(1, 1)
	label.Parent = gui
	return gui, label
end

local function spawnRing(position: Vector3, startSize: number, endSize: number, duration: number, color: Color3)
	if slowModeActive() then
		return
	end
	local part = newFxPart("Ring")
	part.CFrame = CFrame.new(position)
	local gui, label = makeBillboard(part, ASSETS.BurstRing, color, startSize, startSize)
	table.insert(sprites, {
		kind = "ring",
		part = part,
		gui = gui,
		label = label,
		birth = os.clock(),
		duration = duration,
		startSize = startSize,
		endSize = endSize,
	})
end

local function spawnAfterimage(position: Vector3, lifetime: number, color: Color3)
	if slowModeActive() then
		return
	end
	local part = newFxPart("Afterimage")
	part.CFrame = CFrame.new(position)
	local width = 2.9
	local height = 5.8
	local gui, label = makeBillboard(part, ASSETS.Afterimage, color, width, height)
	label.ImageTransparency = VfxMath.dashAfterimageTransparency(0, lifetime)
	table.insert(sprites, {
		kind = "afterimage",
		part = part,
		gui = gui,
		label = label,
		birth = os.clock(),
		duration = lifetime,
		startSize = width,
		endSize = height,
	})
end

local function updateSprites(now: number)
	for index = #sprites, 1, -1 do
		local sprite = sprites[index]
		local age = now - sprite.birth
		if age >= sprite.duration then
			sprite.part:Destroy()
			table.remove(sprites, index)
		elseif sprite.kind == "ring" then
			local size = VfxMath.ringSize(age, sprite.duration, sprite.startSize, sprite.endSize)
			sprite.gui.Size = UDim2.fromScale(size, size)
			sprite.label.ImageTransparency = VfxMath.ringTransparency(age, sprite.duration)
		else
			local scale = VfxMath.dashAfterimageScale(age, sprite.duration)
			sprite.gui.Size = UDim2.fromScale(sprite.startSize * scale, sprite.endSize * scale)
			sprite.label.ImageTransparency = VfxMath.dashAfterimageTransparency(age, sprite.duration)
		end
	end
end

-- ===== Screen flash (dodge dash) =====

local playerGui = localPlayer:WaitForChild("PlayerGui")
local flashGui = Instance.new("ScreenGui")
flashGui.Name = "MovementVfxFlash"
flashGui.DisplayOrder = 40
flashGui.IgnoreGuiInset = true
flashGui.ResetOnSpawn = false
flashGui.Parent = playerGui

local flashFrame = Instance.new("Frame")
flashFrame.Name = "Flash"
flashFrame.BorderSizePixel = 0
flashFrame.BackgroundColor3 = CYAN
flashFrame.BackgroundTransparency = 1
flashFrame.Size = UDim2.fromScale(1, 1)
flashFrame.Parent = flashGui

local flashStart = -10

local function updateFlash(now: number)
	local alpha = VfxMath.dashFlashAlpha(now - flashStart, DASH_FLASH_SECONDS)
	if profile.screenFlash and alpha > 0.001 then
		flashFrame.BackgroundTransparency = 1 - alpha
		flashFrame.Visible = true
	else
		flashFrame.BackgroundTransparency = 1
		flashFrame.Visible = false
	end
end

-- ===== Character trail =====

local trackedCharacter = nil
local trail = nil
local trailEmitter = nil
local lastTrailIntensity = -1
local appliedTrailKey = ""

local function setupCharacter(character: Model)
	trackedCharacter = character
	trail = nil
	trailEmitter = nil
	lastTrailIntensity = -1
	appliedTrailKey = ""
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or trackedCharacter ~= character then
		return
	end
	local top = Instance.new("Attachment")
	top.Name = "MovementVfxTrailTop"
	top.Position = Vector3.new(-0.7, 1.3, 0)
	top.Parent = root

	local bottom = Instance.new("Attachment")
	bottom.Name = "MovementVfxTrailBottom"
	bottom.Position = Vector3.new(-0.7, -2.4, 0)
	bottom.Parent = root

	local newTrail = Instance.new("Trail")
	newTrail.Name = "MovementVfxTrail"
	newTrail.Attachment0 = top
	newTrail.Attachment1 = bottom
	newTrail.Texture = ASSETS.WindSwirl
	newTrail.TextureMode = Enum.TextureMode.Stretch
	newTrail.TextureLength = 1.4
	newTrail.Lifetime = 0.36 * profile.lifetimeMultiplier
	newTrail.MinLength = 0.05
	newTrail.FaceCamera = true
	newTrail.LightEmission = 1
	newTrail.LightInfluence = 0
	newTrail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, CYAN),
		ColorSequenceKeypoint.new(0.55, BLUE),
		ColorSequenceKeypoint.new(1, PURPLE),
	})
	newTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	newTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	newTrail.Enabled = false
	newTrail.Parent = root
	trail = newTrail

	local newEmitter = Instance.new("ParticleEmitter")
	newEmitter.Name = "TrailParticles"
	newEmitter.Enabled = false
	newEmitter.Rate = 0
	newEmitter.LightEmission = 1
	newEmitter.LightInfluence = 0
	newEmitter.ZOffset = 1.2
	newEmitter.EmissionDirection = Enum.NormalId.Back
	newEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	newEmitter.Parent = root
	trailEmitter = newEmitter
end

local function trailColorSequence(def)
	local core = TrailsLogic.rgb(def.coreHex)
	local main = TrailsLogic.rgb(def.colorHex)
	local fade = TrailsLogic.rgb(def.fadeHex)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(core.r, core.g, core.b)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(main.r, main.g, main.b)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(fade.r, fade.g, fade.b)),
	})
end

-- Apply the equipped trail's texture, colour and emitter shape once per trail/quality change.
local function applyTrailDef(def)
	if not trail or not trail.Parent or not trailEmitter or not trailEmitter.Parent then
		return
	end
	local key = def.id .. ":" .. tostring(profile.lifetimeMultiplier)
	if appliedTrailKey == key then
		return
	end
	appliedTrailKey = key
	lastTrailIntensity = -1
	trail.Texture = def.texture
	trail.TextureLength = def.textureLength
	trail.Lifetime = def.lifetime * profile.lifetimeMultiplier
	trail.Color = trailColorSequence(def)
	trailEmitter.Texture = def.particleTexture
	trailEmitter.Color = trailColorSequence(def)
	trailEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, def.particleSize * 0.45),
		NumberSequenceKeypoint.new(0.45, def.particleSize),
		NumberSequenceKeypoint.new(1, def.particleSize * 0.25),
	})
	trailEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.35, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	trailEmitter.Lifetime = NumberRange.new(
		def.particleLifeMin * profile.lifetimeMultiplier,
		def.particleLifeMax * profile.lifetimeMultiplier
	)
	trailEmitter.Speed = NumberRange.new(def.particleSpeedMin, def.particleSpeedMax)
	trailEmitter.SpreadAngle = Vector2.new(def.particleSpread, def.particleSpread)
end

local function updateTrail(intensity: number, active: boolean, def)
	if not trail or not trail.Parent then
		return
	end
	if trail.Enabled ~= active then
		trail.Enabled = active
	end
	if not active or not def then
		return
	end
	if math.abs(intensity - lastTrailIntensity) < 0.05 then
		return
	end
	lastTrailIntensity = intensity
	local keys = TrailsLogic.trailTransparency(def, intensity)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(keys[1].time, keys[1].value),
		NumberSequenceKeypoint.new(keys[2].time, keys[2].value),
		NumberSequenceKeypoint.new(keys[3].time, keys[3].value),
	})
	local width = TrailsLogic.trailWidth(def, intensity)
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, width),
		NumberSequenceKeypoint.new(1, width * 0.35),
	})
end

-- ===== State and helpers =====

local state = {
	grounded = false,
	sprinting = false,
	sliding = false,
	dashing = false,
	wallRunning = false,
	wallSide = 0,
	lastSpeed = 0,
	lastVelY = 0,
	lastPosition = Vector3.zero,
	qPressedAt = -10,
	dashReadyAt = 0,
	trackedDash = false,
	dashTrailUntil = 0,
}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Ground height is re-checked at 10 Hz, not on every frame.
local groundCheckAt = 0
local lastRootHeight = 99

-- Emitter properties are written only when they change (no per-frame writes).
local emitterCache = {}
local function setEmitter(emitter, enabled: boolean, rate: number?)
	local c = emitterCache[emitter]
	if not c then
		c = { enabled = emitter.Enabled, rate = emitter.Rate }
		emitterCache[emitter] = c
	end
	if c.enabled ~= enabled then
		c.enabled = enabled
		emitter.Enabled = enabled
	end
	if rate ~= nil and math.abs(c.rate - rate) >= 0.5 then
		c.rate = rate
		emitter.Rate = rate
	end
end

local function readFlag(character: Model, root: BasePart, humanoid: Humanoid, name: string): boolean?
	local value = character:GetAttribute(name)
	if value == nil then
		value = root:GetAttribute(name)
	end
	if value == nil then
		value = humanoid:GetAttribute(name)
	end
	if value == nil then
		return nil
	end
	return value == true
end

local function readNumberFlag(character: Model, root: BasePart, humanoid: Humanoid, name: string): number?
	local value = character:GetAttribute(name)
	if value == nil then
		value = root:GetAttribute(name)
	end
	if value == nil then
		value = humanoid:GetAttribute(name)
	end
	if type(value) == "number" then
		return value
	end
	return nil
end

local function groundDistance(root: BasePart): number
	local result = Workspace:Raycast(root.Position, Vector3.new(0, -8, 0), rayParams)
	if result then
		return root.Position.Y - result.Position.Y
	end
	return 99
end

local function detectWallSide(root: BasePart, moveDir: Vector3): number
	local right = moveDir:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then
		return 0
	end
	right = right.Unit
	local origin = root.Position
	local leftHit = Workspace:Raycast(origin, -right * WALL_REACH, rayParams)
	if leftHit and math.abs(leftHit.Normal.Y) < 0.35 then
		return -1
	end
	local rightHit = Workspace:Raycast(origin, right * WALL_REACH, rayParams)
	if rightHit and math.abs(rightHit.Normal.Y) < 0.35 then
		return 1
	end
	return 0
end

local function fireDash(root: BasePart, moveDir: Vector3, grounded: boolean, now: number)
	local count = VfxMath.dashAfterimageCount(quality)
	local lifetime = VfxMath.dashAfterimageLifetime(quality)
	local window = VfxMath.DashAfterimageWindow
	local ghostColors = { CYAN, BLUE, CYAN, PURPLE }

	for index = 1, count do
		local delay = VfxMath.dashAfterimageDelay(index, count, window)
		local color = ghostColors[(index - 1) % #ghostColors + 1]
		if delay <= 0 then
			if root.Parent then
				spawnAfterimage(root.Position - Vector3.new(0, 0.35, 0), lifetime, color)
			end
		else
			task.delay(delay, function()
				if root.Parent then
					spawnAfterimage(root.Position - Vector3.new(0, 0.35, 0), lifetime, color)
				end
			end)
		end
	end

	spawnRing(root.Position, 1.6, 6.8, DASH_RING_SECONDS * profile.lifetimeMultiplier, CYAN)
	spawnRing(root.Position - moveDir * 1.2, 0.9, 3.6, DASH_RING_SECONDS * 0.8 * profile.lifetimeMultiplier, BLUE)
	if grounded then
		dustBurst(root.Position - Vector3.new(0, 2.6, 0), VfxMath.burstCount(6, quality), 0.95)
	else
		airBurst(root.Position - Vector3.new(0, 0.5, 0), VfxMath.burstCount(5, quality))
	end
	if profile.screenFlash then
		flashStart = now
	end
	vfx81.play("dash_whip_v81", root.Position, { cframe = root.CFrame })
	state.dashTrailUntil = now + 0.24
	state.dashReadyAt = now + DASH_COOLDOWN
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Q then
		state.qPressedAt = os.clock()
	end
end)

local function stopAllEmitters()
	setEmitter(cameraStreaks, false, 0)
	setEmitter(bodyStreaks, false, 0)
	setEmitter(swirlEmitter, false, 0)
	setEmitter(slideDust, false, 0)
	setEmitter(slideSparks, false, 0)
	setEmitter(wallStreaks, false, 0)
	if trailEmitter then
		setEmitter(trailEmitter, false, 0)
	end
	state.dashing = false
	updateTrail(0, false, nil)
end

-- Adaptive quality: if frames stay slow for a few seconds, drop one level.
local slowSeconds = 0
local frameTimeAverage = 0.016

local function maybeDowngradeQuality(dt: number)
	frameTimeAverage = frameTimeAverage * 0.95 + dt * 0.05
	if frameTimeAverage > 1 / 32 then
		slowSeconds += dt
	else
		slowSeconds = math.max(0, slowSeconds - dt * 0.5)
	end
	if slowSeconds > 2.5 and quality ~= "Low" then
		slowSeconds = 0
		quality = if quality == "High" then "Medium" else "Low"
		profile = VfxMath.profile(quality)
		if not profile.screenFlash then
			flashFrame.Visible = false
			flashFrame.BackgroundTransparency = 1
		end
	end
end

-- ===== Main frame update =====

local function onHeartbeat(dt: number)
	local now = os.clock()
	if slowModeActive() then
		-- SLOW MODE: no wind streaks, dust, sparks, trails, rings or screen flash.
		stopAllEmitters()
		updateSprites(now)
		updateFlash(now)
		state.sprinting = false
		state.sliding = false
		state.dashing = false
		state.wallRunning = false
		state.grounded = false
		state.lastSpeed = 0
		return
	end
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil

	if not character or not root or not humanoid or humanoid.Health <= 0 then
		stopAllEmitters()
		updateSprites(now)
		updateFlash(now)
		state.sprinting = false
		state.sliding = false
		state.dashing = false
		state.wallRunning = false
		state.grounded = false
		state.lastSpeed = 0
		return
	end

	if character ~= trackedCharacter then
		setupCharacter(character)
	end

	rayParams.FilterDescendantsInstances = { character }

	local velocity = root.AssemblyLinearVelocity
	local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flatVelocity.Magnitude
	local moveDir = if speed > 0.1 then flatVelocity / speed else root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if moveDir.Magnitude < 0.01 then
		moveDir = Vector3.new(0, 0, -1)
	else
		moveDir = moveDir.Unit
	end

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	local intensity = VfxMath.windIntensity(speed)
	local feetPosition = root.Position - Vector3.new(0, 2.7, 0)

	-- Sprinting: attribute first, then speed with hysteresis.
	local sprintFlag = readFlag(character, root, humanoid, "Sprinting")
	local wasSprinting = state.sprinting
	if sprintFlag ~= nil then
		state.sprinting = sprintFlag and grounded
	elseif state.sprinting then
		state.sprinting = grounded and speed >= SPRINT_EXIT_SPEED
	else
		state.sprinting = grounded and speed >= SPRINT_ENTER_SPEED
	end

	-- Sliding: attribute first, then low root + fast on the ground.
	local slideFlag = readFlag(character, root, humanoid, "Sliding")
	if slideFlag == nil then
		slideFlag = readFlag(character, root, humanoid, "IsSliding")
	end
	local rootHeight = 99
	if grounded then
		if now >= groundCheckAt then
			lastRootHeight = groundDistance(root)
			groundCheckAt = now + 0.1
		end
		rootHeight = lastRootHeight
	else
		lastRootHeight = 99
	end
	state.sliding = if slideFlag ~= nil then slideFlag else (grounded and speed >= SLIDE_MIN_SPEED and rootHeight <= SLIDE_MAX_ROOT_HEIGHT)

	-- Wall running: attribute first, then airborne + fast + a wall beside us.
	local wallFlag = readFlag(character, root, humanoid, "WallRunning")
	if wallFlag == nil then
		wallFlag = readFlag(character, root, humanoid, "WallRun")
	end
	local wasWallRunning = state.wallRunning
	local previousWallSide = state.wallSide
	if wallFlag ~= nil then
		state.wallRunning = wallFlag
		state.wallSide = readNumberFlag(character, root, humanoid, "WallSide") or previousWallSide
	else
		local side = 0
		if not grounded and velocity.Y > -5 and speed >= WALL_MIN_SPEED then
			side = detectWallSide(root, moveDir)
		end
		state.wallRunning = side ~= 0
		state.wallSide = side
	end

	-- Dashing: attribute first, then Q press + a speed or position jump.
	local dashFlag = readFlag(character, root, humanoid, "Dashing")
	if dashFlag == nil then
		dashFlag = readFlag(character, root, humanoid, "IsDashing")
	end
	local isDashing = false
	if dashFlag ~= nil then
		isDashing = dashFlag
	elseif now >= state.dashReadyAt and now - state.qPressedAt <= DASH_ARM_SECONDS then
		local step = (root.Position - state.lastPosition).Magnitude
		if speed - state.lastSpeed >= DASH_SPEED_JUMP or step >= DASH_STEP_JUMP then
			isDashing = true
		end
	end
	if isDashing and not (dashFlag ~= nil and state.trackedDash) then
		if now >= state.dashReadyAt or dashFlag ~= nil then
			fireDash(root, moveDir, grounded, now)
			state.trackedDash = true
		end
	end
	if not isDashing then
		state.trackedDash = false
	end
	state.dashing = isDashing

	-- Sprint start: one dust puff at the feet.
	if state.sprinting and not wasSprinting then
		dustBurst(feetPosition, VfxMath.burstCount(7, quality), 0.9)
	end

	-- Landing: dust scaled by how hard the fall was.
	if grounded and not state.grounded and state.lastVelY < -6 then
		local impact = VfxMath.clamp((-state.lastVelY - 6) / 40, 0, 1)
		dustBurst(feetPosition, VfxMath.burstCount(6 + math.floor(impact * 6), quality), 0.85 + impact * 0.7)
	end

	-- Double jump: airborne and vertical speed jumps upward. Small air ring.
	if not grounded and not state.grounded and state.lastVelY < 8 and velocity.Y > 14 then
		spawnRing(root.Position - Vector3.new(0, 2.2, 0), 1.2, 4.0, 0.3 * profile.lifetimeMultiplier, CYAN)
		airBurst(root.Position - Vector3.new(0, 2.4, 0), VfxMath.burstCount(10, quality))
	end

	-- Wall kick: leaving a wall run while still in the air.
	if wasWallRunning and not state.wallRunning and not grounded then
		local side = if previousWallSide ~= 0 then previousWallSide else 1
		local right = moveDir:Cross(Vector3.yAxis)
		local kickPosition = root.Position - Vector3.new(0, 2.4, 0) + right.Unit * side * 1.2
		dustBurst(kickPosition, VfxMath.burstCount(8, quality), 1.0)
		spawnRing(kickPosition, 1.0, 3.0, 0.26 * profile.lifetimeMultiplier, BLUE)
	end

	local equippedTrail = TrailsLogic.getTrail(localPlayer:GetAttribute("EquippedTrail"))
	if equippedTrail then
		applyTrailDef(equippedTrail)
	end

	local camera = Workspace.CurrentCamera
	local windActive = state.sprinting or state.wallRunning or state.dashing
	local streakRate = VfxMath.streakRate(speed, 34 * profile.particleMultiplier)

	-- Camera wind: streaks fly past the view when sprinting or wall running.
	if camera and windActive and streakRate > 0.3 then
		cameraPart.CFrame = camera.CFrame * CFrame.new(0, 0, -34)
		setEmitter(cameraStreaks, true, streakRate)
	else
		setEmitter(cameraStreaks, false, 0)
	end

	-- Body wind: streaks peel off behind the character, plus faint swirls.
	if windActive and intensity > 0.05 then
		local bodyCenter = root.Position + Vector3.new(0, 1, 0) - moveDir * 0.9
		bodyPart.CFrame = CFrame.lookAt(bodyCenter, bodyCenter + moveDir)
		setEmitter(bodyStreaks, true, VfxMath.streakRate(speed, 20 * profile.particleMultiplier))
		swirlPart.CFrame = CFrame.new(root.Position)
		setEmitter(swirlEmitter, true, math.max(2, VfxMath.streakRate(speed, 7 * profile.particleMultiplier)))
	else
		setEmitter(bodyStreaks, false, 0)
		setEmitter(swirlEmitter, false, 0)
	end

	-- Equipped trail: only while sprinting, sliding, dodging or wall running. Never in Slow Mode.
	local trailOn = TrailsLogic.trailVisible(
		equippedTrail and equippedTrail.id or nil,
		TrailsLogic.movementActive({
			sprinting = state.sprinting,
			sliding = state.sliding,
			wallRunning = state.wallRunning,
			dashing = isDashing or now <= state.dashTrailUntil,
		}),
		false
	)
	updateTrail(intensity, trailOn, equippedTrail)
	if trailEmitter then
		if trailOn and equippedTrail then
			setEmitter(trailEmitter, true, equippedTrail.particleRate * profile.particleMultiplier)
		else
			setEmitter(trailEmitter, false, 0)
		end
	end

	-- Slide: low dust plume and cyan sparks kicked backwards.
	if state.sliding then
		local slideCenter = feetPosition + moveDir * 0.4 + Vector3.new(0, 0.25, 0)
		slidePart.CFrame = CFrame.lookAt(slideCenter, slideCenter + moveDir)
		setEmitter(slideDust, true, VfxMath.streakRate(math.max(speed, 18), 16 * profile.particleMultiplier))
		if profile.sparksEnabled then
			setEmitter(slideSparks, true, VfxMath.streakRate(math.max(speed, 18), 26 * profile.particleMultiplier))
		else
			setEmitter(slideSparks, false, 0)
		end
	else
		setEmitter(slideDust, false, 0)
		setEmitter(slideSparks, false, 0)
	end

	-- Wall run: streaks skim along the wall at the contact side. The camera tilt
	-- is done by MovementClient.
	if state.wallRunning and state.wallSide ~= 0 then
		local right = moveDir:Cross(Vector3.yAxis)
		if right.Magnitude > 0.01 then
			right = right.Unit
		else
			right = Vector3.new(1, 0, 0)
		end
		local wallCenter = root.Position + right * state.wallSide * 1.9 + Vector3.new(0, -0.4, 0) + moveDir * 1.0
		wallPart.CFrame = CFrame.lookAt(wallCenter, wallCenter + moveDir)
		setEmitter(wallStreaks, true, math.max(6, VfxMath.streakRate(speed, 24 * profile.particleMultiplier)))
	else
		setEmitter(wallStreaks, false, 0)
	end

	-- Remember this frame for the next one.
	state.grounded = grounded
	state.lastSpeed = speed
	state.lastVelY = velocity.Y
	state.lastPosition = root.Position

	updateSprites(now)
	updateFlash(now)
	maybeDowngradeQuality(dt)
end

RunService.Heartbeat:Connect(onHeartbeat)

localPlayer.CharacterAdded:Connect(function(character)
	setupCharacter(character)
end)

if localPlayer.Character then
	task.spawn(setupCharacter, localPlayer.Character)
end
