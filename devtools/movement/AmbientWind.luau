-- AmbientWind: optional LocalScript for StarterPlayerScripts (sibling of
-- MovementVfxMath and MovementVfx). Adds a light ambient breeze around the
-- player: tiny leaves and paper scraps drift past, and sprinting makes the
-- breeze stronger. Client-only and light enough for phones.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VfxMath = require(script.Parent:WaitForChild("MovementVfxMath"))

local localPlayer = Players.LocalPlayer

local ASSETS = {
	Leaf = "rbxassetid://71456086202069",
	PaperScrap = "rbxassetid://117225773217318",
}

local BREEZE_DIRECTION = Vector3.new(0.8, 0, 0.45).Unit
local AREA_SIZE = Vector3.new(44, 18, 44)
local SPRINT_BOOST = 2.5
local LEAF_COLOR = Color3.fromRGB(140, 226, 166)
local PAPER_COLOR = Color3.fromRGB(232, 240, 255)

local QUALITY_OVERRIDE = "Auto"

local function pickQuality(): string
	if QUALITY_OVERRIDE ~= "Auto" then
		return VfxMath.profile(QUALITY_OVERRIDE).name
	end
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return VfxMath.qualityFor(touchOnly, false)
end

local quality = pickQuality()
local profile = VfxMath.profile(quality)

local fxFolder = Instance.new("Folder")
fxFolder.Name = "AmbientWindLocal"
fxFolder.Parent = Workspace

local area = Instance.new("Part")
area.Name = "AmbientWindArea"
area.Anchored = true
area.CanCollide = false
area.CanTouch = false
area.CanQuery = false
area.CastShadow = false
area.Massless = true
area.Transparency = 1
area.Size = AREA_SIZE
area.Parent = fxFolder

local function makeDriftEmitter(name: string, texture: string, color: Color3, sizeMin: number, sizeMax: number, spin: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeMin),
		NumberSequenceKeypoint.new(0.5, sizeMax),
		NumberSequenceKeypoint.new(1, sizeMin * 0.9),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.15),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(3.2, 5.0)
	emitter.Speed = NumberRange.new(3.5, 7.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-spin, spin)
	emitter.Drag = 0.4
	emitter.Acceleration = Vector3.new(0, -2.2, 0)
	emitter.LightEmission = 0.2
	emitter.LightInfluence = 0.7
	emitter.ZOffset = 0.5
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Parent = area
	return emitter
end

local leafEmitter = makeDriftEmitter("Leaves", ASSETS.Leaf, LEAF_COLOR, 0.35, 0.6, 100)
local paperEmitter = makeDriftEmitter("PaperScraps", ASSETS.PaperScrap, PAPER_COLOR, 0.3, 0.5, 150)

-- Base rate scales with the quality profile's ambient count.
local baseRate = profile.ambientCount * 0.12

local function onHeartbeat()
	-- SLOW MODE (graphics toggle) turns the ambient leaf/paper breeze off.
	if localPlayer:GetAttribute("SlowMode") == true then
		leafEmitter.Enabled = false
		leafEmitter.Rate = 0
		paperEmitter.Enabled = false
		paperEmitter.Rate = 0
		return
	end
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root then
		leafEmitter.Enabled = false
		paperEmitter.Enabled = false
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local origin = root.Position + Vector3.new(0, 4, 0)

	-- The box volume sits around the player, pointing along the breeze.
	area.CFrame = CFrame.lookAt(origin, origin + BREEZE_DIRECTION)
	local rate = VfxMath.ambientRate(baseRate, speed, SPRINT_BOOST)
	leafEmitter.Enabled = true
	leafEmitter.Rate = rate * 0.6
	paperEmitter.Enabled = true
	paperEmitter.Rate = rate * 0.4
end

RunService.Heartbeat:Connect(onHeartbeat)
