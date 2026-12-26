-- HatchClient: steal ring + hold input, place-card ground click/tap, pull pose, and hatch visuals/sounds.
-- Hatch visuals for every player come from server anchors in Workspace.MapAdditions.Hatches and the shared
-- server clock, so all players see the same timer and burst. Duration comes from the anchor (30 s card
-- hatch, 4 s first free pack hatch). Art and sound ids are the hatch kit's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local HatchMath = require(ReplicatedStorage:WaitForChild("HatchMath"))
local PerfLogic = require(ReplicatedStorage:WaitForChild("PerfLogic"))
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local GuiLayout = require(ReplicatedStorage:WaitForChild("GuiLayout"))
local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StealCard = Remotes:WaitForChild("StealCard")
local PlaceCard = Remotes:WaitForChild("PlaceCard")
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hatchGui = playerGui:WaitForChild("HatchGui", 10)
local mapAdditions = Workspace:WaitForChild("MapAdditions")
local buriedFolder = mapAdditions:WaitForChild("BuriedCards")
local hatchesFolder = mapAdditions:WaitForChild("Hatches")
local plotYard = mapAdditions:WaitForChild("PlotYard")

local vfxFolder = Instance.new("Folder")
vfxFolder.Name = "VfxV81HatchLocal"
vfxFolder.Parent = Workspace
local vfx = VfxV81Player.new(vfxFolder, player)

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)

-- Hatch kit asset ids (hatch/asset_ids.json, creator group 5809182).
local HATCH_IDS = {
	Halo = "rbxassetid://87327778504195",
	Ring = "rbxassetid://78527503737632",
	Cracks = "rbxassetid://103839879956339",
	BurstFlash = "rbxassetid://76453324998174",
	Streak = "rbxassetid://78064507440982",
	ShardCyan = "rbxassetid://73148762438479",
	ShardBlue = "rbxassetid://77210296845841",
	ShardViolet = "rbxassetid://131900901856584",
	Shadow = "rbxassetid://107549164816701",
	CardCommon = "rbxassetid://70879242605548",
	CardRare = "rbxassetid://116947423440498",
	CardEpic = "rbxassetid://97341459973752",
	CardLegendary = "rbxassetid://103113815367403",
	CardMythic = "rbxassetid://109396267923671",
	Hum = "rbxassetid://140154812867827",
	Tick = "rbxassetid://97874412510930",
	Rattle = "rbxassetid://102010471451614",
	Rip = "rbxassetid://77367033604365",
	Burst = "rbxassetid://128683805480339",
	Appear = "rbxassetid://103634509110748",
}

local RARITY_TINT = {
	Common = Color3.fromRGB(159, 182, 201),
	Rare = Color3.fromRGB(30, 144, 255),
	Epic = Color3.fromRGB(157, 78, 221),
	Legendary = Color3.fromRGB(255, 182, 39),
	Mythic = Color3.fromRGB(255, 51, 95),
}

local CARD_BOTTOM = 0.79
local CENTER = Vector2.new(0.5, 0.5)
local CYAN = Color3.fromRGB(0, 212, 255)
local BLUE = Color3.fromRGB(30, 144, 255)
local RED = Color3.fromRGB(255, 51, 95)
local DEEP_NAVY = Color3.fromRGB(5, 20, 40)
local LIT = Color3.fromRGB(0, 212, 255)
local DIM = Color3.fromRGB(18, 40, 72)

local WARN_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, RED),
	ColorSequenceKeypoint.new(1, RED),
})
local COOL_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, CYAN),
	ColorSequenceKeypoint.new(1, BLUE),
})

local function solidSequence(color)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color),
		ColorSequenceKeypoint.new(1, color),
	})
end

-- ===== Hatch billboard (kit layout) =====

local function makeImage(parent, image, position, size, zIndex)
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.ScaleType = Enum.ScaleType.Fit
	label.Image = image
	label.AnchorPoint = CENTER
	label.Position = position
	label.Size = size
	label.ZIndex = zIndex
	label.Visible = false
	label.Parent = parent
	return label
end

local function makeSound(parent, id, volume, looped, key)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	-- 0.45.0 loudness balance: effect gain from AudioLogic (audio/audit_v45.json).
	local gain = if key and AudioLogic.gainFor then AudioLogic.gainFor(key) else 1
	sound.Volume = volume * gain
	sound.Looped = looped
	sound.RollOffMinDistance = 6
	sound.RollOffMaxDistance = 85
	-- Hatch sounds follow the Effects balance (World group); the hum loop bed follows Ambience.
	local groups = SoundService
	local groupName = if looped then AudioLogic.Groups.Ambience else AudioLogic.Groups.World
	local group = groups and groups:FindFirstChild(groupName)
	if group then
		sound.SoundGroup = group
	end
	sound.Parent = parent
	return sound
end

local function createHatch(anchor, cardImage, tint)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HatchBillboard"
	billboard.Adornee = anchor
	billboard.Size = UDim2.fromScale(8, 11) -- 8 studs wide, 11 studs tall
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 75
	billboard.LightInfluence = 0
	billboard.Parent = anchor

	local shadow = makeImage(billboard, HATCH_IDS.Shadow, UDim2.fromScale(0.5, 0.95), UDim2.fromScale(0.62, 0.28), 1)
	local halo = makeImage(billboard, HATCH_IDS.Halo, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.70, 0.51), 2)
	local ring = makeImage(billboard, HATCH_IDS.Ring, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.725, 0.527), 3)
	local card = makeImage(billboard, cardImage, UDim2.fromScale(0.5, 0.56), UDim2.fromScale(0.45, 0.46), 4)
	local cracks = makeImage(billboard, HATCH_IDS.Cracks, UDim2.fromScale(0.5, 0.56), UDim2.fromScale(0.45, 0.46), 5)
	local flash = makeImage(billboard, HATCH_IDS.BurstFlash, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.725, 0.527), 6)

	local timerPanel = Instance.new("Frame")
	timerPanel.Name = "TimerPanel"
	timerPanel.AnchorPoint = CENTER
	timerPanel.Position = UDim2.fromScale(0.5, 0.085)
	timerPanel.Size = UDim2.fromScale(0.42, 0.10)
	timerPanel.BackgroundColor3 = DEEP_NAVY
	timerPanel.BackgroundTransparency = 0.12
	timerPanel.BorderSizePixel = 0
	timerPanel.ZIndex = 7
	timerPanel.Visible = false
	timerPanel.Parent = billboard
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 12)
	panelCorner.Parent = timerPanel
	local timerStroke = Instance.new("UIStroke")
	timerStroke.Color = CYAN
	timerStroke.Thickness = 1.4
	timerStroke.Transparency = 0.1
	timerStroke.Parent = timerPanel

	local barBack = Instance.new("Frame")
	barBack.Name = "BarBack"
	barBack.AnchorPoint = CENTER
	barBack.Position = UDim2.fromScale(0.5, 0.74)
	barBack.Size = UDim2.fromScale(0.84, 0.18)
	barBack.BackgroundColor3 = Color3.fromRGB(10, 25, 50)
	barBack.BorderSizePixel = 0
	barBack.ZIndex = 8
	barBack.Parent = timerPanel
	local barBackCorner = Instance.new("UICorner")
	barBackCorner.CornerRadius = UDim.new(0, 5)
	barBackCorner.Parent = barBack
	local barFill = Instance.new("Frame")
	barFill.Name = "BarFill"
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.ZIndex = 9
	barFill.Parent = barBack
	local barFillCorner = Instance.new("UICorner")
	barFillCorner.CornerRadius = UDim.new(0, 5)
	barFillCorner.Parent = barFill
	local barGradient = Instance.new("UIGradient")
	barGradient.Color = COOL_COLOR
	barGradient.Parent = barFill

	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "Countdown"
	countLabel.AnchorPoint = CENTER
	countLabel.Position = UDim2.fromScale(0.5, 0.36)
	countLabel.Size = UDim2.fromScale(0.88, 0.56)
	countLabel.BackgroundTransparency = 1
	-- GUI polish: heading font
	countLabel.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
	countLabel.TextScaled = true
	countLabel.Text = "30"
	countLabel.TextColor3 = CYAN
	countLabel.TextStrokeColor3 = DEEP_NAVY
	countLabel.TextStrokeTransparency = 0.35
	countLabel.ZIndex = 9
	countLabel.Parent = timerPanel

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "HatchMotes"
	motes.Texture = HATCH_IDS.Streak
	motes.Color = solidSequence(tint)
	-- 0.44.0 perf pass: cap the hatch motes emitter rate.
	motes.Rate = PerfLogic.moteRate(10, PerfLogic.MaxHatchMoteRate)
	motes.Lifetime = NumberRange.new(0.8, 1.4)
	motes.Speed = NumberRange.new(2.2, 4.6)
	motes.SpreadAngle = Vector2.new(28, 28)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Orientation = Enum.ParticleOrientation.VelocityParallel
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.35, 1.0),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Enabled = false
	motes.Parent = anchor

	local sounds = {
		hum = makeSound(anchor, HATCH_IDS.Hum, 0.28, true, "hatch_Hum"),
		tick = makeSound(anchor, HATCH_IDS.Tick, 0.35, false, "hatch_Tick"),
		rattle = makeSound(anchor, HATCH_IDS.Rattle, 0.25, false, "hatch_Rattle"),
		rip = makeSound(anchor, HATCH_IDS.Rip, 0.65, false, "hatch_Rip"),
		burst = makeSound(anchor, HATCH_IDS.Burst, 0.85, false, "hatch_Burst"),
		appear = makeSound(anchor, HATCH_IDS.Appear, 0.70, false, "hatch_Appear"),
	}

	return {
		billboard = billboard,
		shadow = shadow,
		halo = halo,
		ring = ring,
		card = card,
		cracks = cracks,
		flash = flash,
		timerPanel = timerPanel,
		timerStroke = timerStroke,
		barFill = barFill,
		barGradient = barGradient,
		countLabel = countLabel,
		motes = motes,
		sounds = sounds,
	}
end
-- ===== Hatch timeline (server-timed) =====
local activeHatches = {}

local function runHatch(anchor)
	if activeHatches[anchor] then
		return
	end
	activeHatches[anchor] = true
	local startTime = anchor:GetAttribute("StartTime")
	local rarity = anchor:GetAttribute("Rarity")
	local duration = tonumber(anchor:GetAttribute("Duration")) or HatchMath.IncubateSeconds
	for _ = 1, 60 do
		if anchor.Parent == nil then
			activeHatches[anchor] = nil
			return
		end
		startTime = anchor:GetAttribute("StartTime")
		rarity = anchor:GetAttribute("Rarity")
		duration = tonumber(anchor:GetAttribute("Duration")) or HatchMath.IncubateSeconds
		if type(startTime) == "number" and type(rarity) == "string" and duration > 0 then
			break
		end
		task.wait(0.05)
	end
	if type(startTime) ~= "number" or type(rarity) ~= "string" then
		activeHatches[anchor] = nil
		return
	end

	local ui = createHatch(anchor, HatchMath.cardBackFor(rarity), RARITY_TINT[rarity] or RARITY_TINT.Common)
	local cardHome = UDim2.fromScale(0.5, 0.56)
	local firstElapsed = Workspace:GetServerTimeNow() - startTime

	ui.card.Visible = true
	ui.halo.Visible = true
	ui.ring.Visible = true
	ui.shadow.Visible = true
	ui.timerPanel.Visible = true
	ui.countLabel.Text = HatchMath.formatCountdown(duration)
	ui.barFill.Size = UDim2.fromScale(1, 1)
	if firstElapsed < 0.6 then
		ui.card.ImageTransparency = 1
		ui.card.Position = cardHome + UDim2.fromOffset(0, 28)
		ui.card.Rotation = -7
		ui.halo.ImageTransparency = 0.7
		ui.ring.ImageTransparency = 1
		ui.shadow.ImageTransparency = 1
		TweenService:Create(
			ui.card,
			TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ ImageTransparency = 0, Position = cardHome, Rotation = 0 }
		):Play()
		TweenService:Create(ui.halo, TweenInfo.new(0.6), { ImageTransparency = 0.42 }):Play()
		TweenService:Create(ui.ring, TweenInfo.new(0.6), { ImageTransparency = 0.15 }):Play()
		TweenService:Create(ui.shadow, TweenInfo.new(0.5), { ImageTransparency = 0.2 }):Play()
	else
		ui.card.Position = cardHome
		ui.halo.ImageTransparency = 0.42
		ui.ring.ImageTransparency = 0.15
		ui.shadow.ImageTransparency = 0.2
	end
	ui.sounds.hum:Play()
	ui.motes.Enabled = true

	-- Crop the card and crack overlay from the top; the bottom edge stays put.
	local function setCrop(pixels)
		local cut = math.clamp(math.floor(pixels), 0, HatchMath.CardHeight)
		local remainingFraction = (HatchMath.CardHeight - cut) / HatchMath.CardHeight
		for _, layer in ipairs({ ui.card, ui.cracks }) do
			layer.AnchorPoint = Vector2.new(0.5, 1)
			layer.Position = UDim2.fromScale(0.5, CARD_BOTTOM)
			layer.Size = UDim2.fromScale(0.45, 0.46 * remainingFraction)
			layer.ImageRectOffset = Vector2.new(0, cut)
			layer.ImageRectSize = Vector2.new(HatchMath.CardWidth, HatchMath.CardHeight - cut)
		end
	end

	local lastFrame = os.clock()
	local lastSecond = -1
	local ringAngle = 0
	local warningState = false
	local ripStarted = false
	local cancelled = false

	while true do
		if anchor.Parent == nil then
			cancelled = true
			break
		end
		local nowServer = Workspace:GetServerTimeNow()
		local elapsed = nowServer - startTime
		if elapsed >= duration then
			break
		end
		local now = os.clock()
		local dt = now - lastFrame
		lastFrame = now
		local progress = HatchMath.incubationProgress(startTime, nowServer, duration)
		local remainingTime = HatchMath.secondsLeft(startTime, nowServer, duration)
		local secondsLeft = HatchMath.countdownSeconds(startTime, nowServer, duration)

		ui.barFill.Size = UDim2.fromScale(remainingTime / duration, 1)
		local warn = HatchMath.isWarning(secondsLeft)
		if warn ~= warningState then
			warningState = warn
			local liveColor = if warn then RED else CYAN
			ui.countLabel.TextColor3 = liveColor
			ui.timerStroke.Color = liveColor
			ui.barGradient.Color = if warn then WARN_COLOR else COOL_COLOR
		end

		if elapsed >= 0.6 and secondsLeft ~= lastSecond then
			lastSecond = secondsLeft
			ui.countLabel.Text = HatchMath.formatCountdown(secondsLeft)
			ui.sounds.tick:Play()
			ui.sounds.rattle.Volume = (0.25 + 0.45 * progress) * AudioLogic.gainFor("hatch_Rattle")
			ui.sounds.rattle:Play()
		end

		local intensity = HatchMath.glowIntensity(progress)
		ui.halo.ImageTransparency = 0.42 - 0.42 * intensity
		local haloScale = 1 + 0.12 * intensity
		ui.halo.Size = UDim2.fromScale(0.70 * haloScale, 0.51 * haloScale)

		local crackAlpha = HatchMath.crackAlpha(progress)
		ui.cracks.Visible = crackAlpha > 0
		if not ripStarted then
			ui.cracks.ImageTransparency = 1 - 0.92 * crackAlpha
		end

		ringAngle = (ringAngle + (55 + 230 * intensity) * dt) % 360
		ui.ring.Rotation = ringAngle
		ui.ring.ImageTransparency = 0.15 - 0.15 * intensity
		local ringScale = 1 + 0.05 * intensity
		ui.ring.Size = UDim2.fromScale(0.725 * ringScale, 0.527 * ringScale)
		ui.motes.Rate = PerfLogic.moteRate(10 + 32 * intensity, PerfLogic.MaxHatchMoteRate + 16)

		local shake = 1 + 11 * intensity * intensity
		local shakeX = math.sin(now * 47) * shake + math.sin(now * 71) * shake * 0.35
		local shakeY = math.cos(now * 39) * shake * 0.55
		local ripProgress = HatchMath.ripProgress(startTime, nowServer, duration)

		if ripProgress <= 0 then
			ui.card.AnchorPoint = CENTER
			ui.card.Position = cardHome + UDim2.fromOffset(shakeX, shakeY)
			ui.card.Rotation = math.sin(now * 31) * shake * 0.12
			if ui.cracks.Visible then
				ui.cracks.AnchorPoint = CENTER
				ui.cracks.Position = ui.card.Position
				ui.cracks.Rotation = ui.card.Rotation
			end
		else
			if not ripStarted then
				ripStarted = true
				ui.sounds.rip:Play()
				ui.cracks.ImageTransparency = 0.08
			end
			setCrop(HatchMath.cropPixels(ripProgress))
			ui.card.Rotation = 0
			ui.cracks.Rotation = math.sin(now * 43) * 1.4
		end

		task.wait(1 / 30)
	end

	if cancelled then
		ui.sounds.hum:Stop()
		ui.motes.Enabled = false
		ui.billboard:Destroy()
		activeHatches[anchor] = nil
		return
	end

	-- Burst frame.
	ui.countLabel.Text = "00"
	ui.card.Visible = false
	ui.cracks.Visible = false
	ui.halo.Visible = false
	ui.ring.Visible = false
	ui.timerPanel.Visible = false
	ui.motes.Enabled = false
	ui.sounds.hum:Stop()
	ui.sounds.burst:Play()
	task.delay(0.12, function()
		if ui.sounds.appear.Parent then
			ui.sounds.appear:Play()
		end
	end)

	ui.flash.Visible = true
	ui.flash.ImageTransparency = 0
	ui.flash.Size = UDim2.fromScale(0.52, 0.378)
	TweenService:Create(
		ui.flash,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(0.98, 0.7127), ImageTransparency = 1 }
	):Play()
	task.delay(0.47, function()
		ui.flash.Visible = false
	end)

	local anchorPos = anchor.Position
	vfx.play("hatch_burst_v81", anchorPos + Vector3.new(0, 3, 0))
	-- 0.109.0 First Minute stage 3: the land ring is fired by HatchServer at the unit's feet
	-- at the exact landing moment (when hatch_pop_v81 ends and hatch_land_v81 starts).
	TweenService:Create(ui.shadow, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()

	task.wait(HatchMath.BurstKeepSeconds)
	ui.billboard:Destroy()
	activeHatches[anchor] = nil
end

local function startHatchVisual(watched)
	if watched:IsA("BasePart") then
		task.spawn(runHatch, watched)
	end
end

hatchesFolder.ChildAdded:Connect(startHatchVisual)
for _, child in ipairs(hatchesFolder:GetChildren()) do
	startHatchVisual(child)
end

-- ===== HUD, ring and hints =====
local ringRoot = hatchGui and hatchGui:WaitForChild("RingRoot", 10)
local ringText = ringRoot and ringRoot:WaitForChild("RingText")
local ringSprite = ringRoot and ringRoot:WaitForChild("RingSprite")
local stealHint = hatchGui and hatchGui:WaitForChild("StealHint")
local placeHint = hatchGui and hatchGui:WaitForChild("PlaceHint")
local stealButton = hatchGui and hatchGui:FindFirstChild("StealButton")
local segments = {}
if ringRoot then
	for i = 1, 24 do
		local seg = ringRoot:FindFirstChild("Seg" .. i)
		if seg then
			table.insert(segments, seg)
		end
	end
end

local holding = false
local nearCard = false
local plotCache = { index = -1, pad = nil }

local function getOwnPad()
	local plotIndex = player:GetAttribute("PlotIndex")
	if type(plotIndex) ~= "number" or plotIndex <= 0 then
		return nil
	end
	local pad = plotCache.pad
	-- Re-find the pad while it is nil or gone: the plot can stream in after join.
	if plotCache.index ~= plotIndex or pad == nil or pad.Parent == nil then
		local model = plotYard:FindFirstChild("Plot" .. plotIndex)
		plotCache.index = plotIndex
		pad = model and model:FindFirstChild("Pad") or nil
		plotCache.pad = pad
	end
	return pad
end

local function findNearBuried()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return false
	end
	for _, part in ipairs(buriedFolder:GetChildren()) do
		if part:IsA("BasePart") and part:GetAttribute("Available") == true then
			local p = part.Position
			if HatchMath.isNearBuriedCard(hrp.Position.X, hrp.Position.Z, p.X, p.Z) then
				return true
			end
		end
	end
	return false
end

-- 0.116.0 First 30 seconds stage 3: nearest available buried card (2D distance from the player).
local function findNearestBuried()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return nil, math.huge
	end
	local best, bestDist = nil, math.huge
	for _, part in ipairs(buriedFolder:GetChildren()) do
		if part:IsA("BasePart") and part:GetAttribute("Available") == true then
			local p = part.Position
			local d = HatchMath.distance2D(hrp.Position.X, hrp.Position.Z, p.X, p.Z)
			if d < bestDist then
				best, bestDist = part, d
			end
		end
	end
	return best, bestDist
end

local function startHold()
	if holding then
		return
	end
	if player:GetAttribute("CarryingCardId") then
		return
	end
	if not findNearBuried() then
		return
	end
	holding = true
	StealCard:FireServer(true)
end

local function stopHold()
	if not holding then
		return
	end
	holding = false
	StealCard:FireServer(false)
end

-- ===== Place the carried card on your own plot =====
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = true

local function tryPlaceAt(screenPos)
	if player:GetAttribute("CarryingCardId") == nil then
		return
	end
	local pad = getOwnPad()
	if not pad then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local exclude = { hatchesFolder, buriedFolder }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	raycastParams.FilterDescendantsInstances = exclude
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 400, raycastParams)
	if not result then
		return
	end
	local hit = result.Position
	local cx, cz = pad.Position.X, pad.Position.Z
	if not HatchMath.isInPlot(cx, cz, hit.X, hit.Z) then
		return
	end
	local padTop = pad.Position.Y + pad.Size.Y / 2
	if math.abs(hit.Y - padTop) > 4 then
		return
	end
	PlaceCard:FireServer(hit)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if HatchMath.isStealKey(input.KeyCode.Name) then
			startHold()
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		tryPlaceAt(UserInputService:GetMouseLocation())
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if HatchMath.isStealKey(input.KeyCode.Name) then
			stopHold()
		end
	elseif input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		stopHold()
	end
end)

UserInputService.TouchTapInWorld:Connect(function(position, processedByUI)
	if processedByUI then
		return
	end
	tryPlaceAt(position)
end)

if stealButton then
	stealButton.Visible = false
	stealButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			pcall(function()
				AudioController.playUI("ui_click")
			end)
			startHold()
		end
	end)
	stealButton.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			stopHold()
		end
	end)
end

-- Phone layout: keep the steal ring and both raw hints inside the safe area, off the HUD rows
-- above and off the PULL/TRAIN tap band below. Runs on show and when the viewport changes.
local function layoutPromptGui()
	if not hatchGui or not ringRoot then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(390, 844)
	local rects = GuiLayout.promptRects(vp.X, vp.Y)
	local ring = rects.ring
	local scale = if ring.w > 0 then ring.w / 124 else 1
	ringRoot.AnchorPoint = Vector2.new(0, 0)
	ringRoot.Position = UDim2.fromOffset(ring.x, ring.y)
	ringRoot.Size = UDim2.fromOffset(ring.w, ring.h)
	for i, seg in ipairs(segments) do
		local ang = (i - 1) / 24 * math.pi * 2
		seg.Position = UDim2.fromOffset(ring.w / 2 + math.cos(ang) * 43 * scale, ring.h / 2 + math.sin(ang) * 43 * scale)
		seg.Size = UDim2.fromOffset(6 * scale, 14 * scale)
	end
	if ringText then
		ringText.Size = UDim2.fromOffset(84 * scale, 34 * scale)
	end
	if stealHint then
		local r = rects.steal
		stealHint.AnchorPoint = Vector2.new(0, 0)
		stealHint.Position = UDim2.fromOffset(r.x, r.y)
		stealHint.Size = UDim2.fromOffset(r.w, r.h)
		stealHint.TextWrapped = true
		local limit = stealHint:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MinTextSize = GuiLayout.MIN_TEXT
			limit.MaxTextSize = math.max(GuiLayout.MIN_TEXT, limit.MaxTextSize)
		end
	end
	if placeHint then
		local r = rects.place
		placeHint.AnchorPoint = Vector2.new(0, 0)
		placeHint.Position = UDim2.fromOffset(r.x, r.y)
		placeHint.Size = UDim2.fromOffset(r.w, r.h)
		placeHint.TextWrapped = true
		local limit = placeHint:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MinTextSize = GuiLayout.MIN_TEXT
			limit.MaxTextSize = math.max(GuiLayout.MIN_TEXT, limit.MaxTextSize)
		end
	end
end

layoutPromptGui()
task.spawn(function()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(layoutPromptGui)
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local cam2 = Workspace.CurrentCamera
		if cam2 then
			cam2:GetPropertyChangedSignal("ViewportSize"):Connect(layoutPromptGui)
		end
		layoutPromptGui()
	end)
end)

local uiCache = {
	ringVisible = nil,
	lit = -1,
	ringText = nil,
	hint = nil,
	stealButton = nil,
	placeText = nil,
	promptVisible = nil,
}

local function refreshStealUi()
	if not hatchGui or not ringRoot then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local alive = hum ~= nil and hum.Health > 0
	local carrying = player:GetAttribute("CarryingCardId") ~= nil
	local progress = player:GetAttribute("PullProgress")
	progress = type(progress) == "number" and math.clamp(progress, 0, 1) or 0
	if carrying and holding then
		holding = false
	end
	nearCard = alive and not carrying and findNearBuried()
	local showRing = alive and not carrying and (nearCard or holding or progress > 0)
	if uiCache.ringVisible ~= showRing then
		uiCache.ringVisible = showRing
		ringRoot.Visible = showRing
		if showRing then
			uiCache.lit = -1 -- repaint every segment when the ring comes back
		end
	end
	if showRing then
		local lit = math.ceil(progress * #segments)
		if lit ~= uiCache.lit then
			uiCache.lit = lit
			for i, seg in ipairs(segments) do
				seg.BackgroundColor3 = (i <= lit) and LIT or DIM
			end
		end
		if ringSprite then
			ringSprite.Rotation = (os.clock() * (40 + 220 * progress)) % 360
		end
		if ringText then
			local label = if holding or progress > 0
				then tostring(math.floor(progress * 100 + 0.5)) .. "%"
				else "Hold"
			if label ~= uiCache.ringText then
				uiCache.ringText = label
				ringText.Text = label
			end
		end
	end
	if stealHint then
		if stealHint.Visible ~= showRing then
			stealHint.Visible = showRing
		end
		if showRing then
			local hint = if isTouchDevice
				then "Hold Pull to steal a buried card."
				else "Hold " .. HatchMath.PullKey .. " to steal a buried card."
			if uiCache.hint ~= hint then
				uiCache.hint = hint
				stealHint.Text = hint
			end
		end
	end
	if stealButton then
		-- 0.125.0 Fresh session stage 3: the TRY A STEAL popup hides PULL so nothing behind the card
		-- is tappable; the button returns from this same rule when the offer closes.
		local offerUp = FirstHelpLogic.stealOfferShowing(player:GetAttribute("StealOffer"), player:GetAttribute("GuideStep"))
		local showButton = isTouchDevice and alive and not carrying and not offerUp and (nearCard or holding or progress > 0)
		if uiCache.stealButton ~= showButton then
			uiCache.stealButton = showButton
			stealButton.Visible = showButton
		end
	end
	local pad = getOwnPad()
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local insidePlot = pad ~= nil
		and hrp ~= nil
		and HatchMath.isInPlot(pad.Position.X, pad.Position.Z, hrp.Position.X, hrp.Position.Z, HatchMath.PlotHalfExtent + 6)
	if placeHint then
		local showPlace = carrying and alive and insidePlot
		if placeHint.Visible ~= showPlace then
			placeHint.Visible = showPlace
		end
		if showPlace then
			local placeText = if isTouchDevice then "Tap the ground on your plot pad to place the card" else "Click the ground on your plot pad to place the card"
			if uiCache.placeText ~= placeText then
				uiCache.placeText = placeText
				placeHint.Text = placeText
			end
		end
	end
	-- Tell the HUD when a hatch prompt is on screen so the first-goal card can move out of its way.
	local promptVisible = showRing or (carrying and alive and insidePlot)
	if uiCache.promptVisible ~= promptVisible then
		uiCache.promptVisible = promptVisible
		player:SetAttribute("HatchPrompt", promptVisible or nil)
	end
end
-- ===== 0.116.0 First 30 seconds stage 3: TRY A STEAL arrow, marker and focused ring =====
local OFFER = FirstHelpLogic.Offer
local OFFER_CFG = FirstHelpLogic.StealOffer
local offerFont = Font.fromEnum(Enum.Font.BuilderSansBold)
pcall(function()
	offerFont = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
end)

local stealOfferGui = Instance.new("ScreenGui")
stealOfferGui.Name = "StealOfferGui"
stealOfferGui.ResetOnSpawn = false
stealOfferGui.IgnoreGuiInset = true
stealOfferGui.DisplayOrder = 29
stealOfferGui.Enabled = true
stealOfferGui.Parent = playerGui

local offerArrow = Instance.new("TextLabel")
offerArrow.Name = "StealOfferArrow"
offerArrow.BackgroundTransparency = 1
offerArrow.BorderSizePixel = 0
offerArrow.Text = "➤"
offerArrow.AnchorPoint = CENTER
offerArrow.Size = UDim2.fromOffset(34, 34)
offerArrow.FontFace = offerFont
offerArrow.TextSize = 26
offerArrow.TextColor3 = CYAN
offerArrow.TextXAlignment = Enum.TextXAlignment.Center
offerArrow.TextYAlignment = Enum.TextYAlignment.Center
offerArrow.Visible = false
offerArrow.Parent = stealOfferGui

local offerRing = Instance.new("ImageLabel")
offerRing.Name = "BuriedCardFocusRing"
offerRing.BackgroundTransparency = 1
offerRing.BorderSizePixel = 0
offerRing.Image = HATCH_IDS.Ring -- existing hatch ring texture in the repo

offerRing.ScaleType = Enum.ScaleType.Fit
offerRing.AnchorPoint = CENTER
offerRing.ImageTransparency = 0.08
offerRing.Visible = false
offerRing.Parent = stealOfferGui

local offerMarker = nil
local offerMarkerPart = nil

local function buildOfferMarker(part)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BuriedCardOfferMarker"
	billboard.Adornee = part
	billboard.Size = UDim2.fromScale(5.6, 2.6)
	billboard.StudsOffset = Vector3.new(0, 3.4, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = OFFER_CFG.MarkerMaxDistance
	billboard.LightInfluence = 0
	billboard.Enabled = false
	billboard.Parent = part
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BackgroundColor3 = DEEP_NAVY
	plate.BackgroundTransparency = 0.12
	plate.BorderSizePixel = 0
	plate.Size = UDim2.fromScale(1, 1)
	plate.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = 1.6
	stroke.Transparency = 0.1
	stroke.Parent = plate
	local title = Instance.new("TextLabel")
	title.Name = "MarkerTitle"
	title.BackgroundTransparency = 1
	title.BorderSizePixel = 0
	title.Position = UDim2.fromScale(0.04, 0.06)
	title.Size = UDim2.fromScale(0.92, 0.48)
	title.FontFace = offerFont
	title.Text = OFFER.MarkerTitle
	title.TextColor3 = CYAN
	title.TextStrokeColor3 = DEEP_NAVY
	title.TextStrokeTransparency = 0.35
	title.TextScaled = true
	title.Parent = plate
	local hint = Instance.new("TextLabel")
	hint.Name = "MarkerHint"
	hint.BackgroundTransparency = 1
	hint.BorderSizePixel = 0
	hint.Position = UDim2.fromScale(0.04, 0.54)
	hint.Size = UDim2.fromScale(0.92, 0.36)
	hint.FontFace = offerFont
	hint.Text = OFFER.MarkerHint
	hint.TextColor3 = Color3.fromRGB(240, 248, 255)
	hint.TextStrokeColor3 = DEEP_NAVY
	hint.TextStrokeTransparency = 0.35
	hint.TextScaled = true
	hint.Parent = plate
	return billboard
end

local function projectedCardSpan(part, cam)
	local half = part.Size * 0.5
	local center = part.Position
	local rx = part.CFrame.RightVector * half.X
	local uy = part.CFrame.UpVector * half.Y
	local edgePoints = {
		center + rx,
		center - rx,
		center + uy,
		center - uy,
		center + rx + uy,
		center - rx - uy,
		center + rx - uy,
		center - rx + uy,
	}
	local screen = {}
	for _, point in ipairs(edgePoints) do
		local sp, onScreen = cam:WorldToScreenPoint(point)
		if not onScreen or sp.Z <= 0 then
			return 0, 0
		end
		table.insert(screen, sp)
	end
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	for _, sp in ipairs(screen) do
		minX = math.min(minX, sp.X)
		maxX = math.max(maxX, sp.X)
		minY = math.min(minY, sp.Y)
		maxY = math.max(maxY, sp.Y)
	end
	return math.max(0, maxX - minX), math.max(0, maxY - minY)
end

local function updateOfferArrow(targetPos, cam, vp)
	if not targetPos or not cam or vp.X <= 0 or vp.Y <= 0 then
		offerArrow.Visible = false
		return
	end
	local screenPos, onScreen = cam:WorldToScreenPoint(targetPos)
	local sx, sy = screenPos.X, screenPos.Y
	local safe = GuiLayout.safeBounds(vp.X, vp.Y, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local centerX, centerY = vp.X * 0.5, vp.Y * 0.5
	local arrowX, arrowY
	if
		onScreen
		and screenPos.Z > 0
		and sx >= safe.x
		and sx <= safe.x + safe.w
		and sy >= safe.y
		and sy <= safe.y + safe.h
	then
		local dx, dy = sx - centerX, sy - centerY
		local len = math.sqrt(dx * dx + dy * dy)
		if len < 1 then
			dx, dy, len = 0, -1, 1
		end
		arrowX = sx - (dx / len) * 42
		arrowY = sy - (dy / len) * 42
	else
		local dx, dy = sx - centerX, sy - centerY
		local len = math.max(1, math.sqrt(dx * dx + dy * dy))
		local ux, uy = dx / len, dy / len
		local halfW, halfH = safe.w * 0.5 - 28, safe.h * 0.5 - 28
		local scale = math.min(halfW / math.max(0.001, math.abs(ux)), halfH / math.max(0.001, math.abs(uy)))
		arrowX = centerX + ux * scale
		arrowY = centerY + uy * scale
	end
	arrowX = math.clamp(arrowX, safe.x + 22, safe.x + safe.w - 22)
	arrowY = math.clamp(arrowY, safe.y + 22, safe.y + safe.h - 22)
	offerArrow.Rotation = math.deg(math.atan2(sy - arrowY, sx - arrowX))
	offerArrow.Position = UDim2.fromOffset(arrowX, arrowY)
	offerArrow.Visible = true
end

local function refreshStealOfferUi()
	local active = player:GetAttribute("StealHuntActive") == true
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local alive = hum ~= nil and hum.Health > 0 and hrp ~= nil
	local carrying = player:GetAttribute("CarryingCardId") ~= nil
	local target, dist = nil, math.huge
	if active and alive and not carrying then
		target, dist = findNearestBuried()
	end
	if target ~= offerMarkerPart then
		if offerMarker then
			offerMarker:Destroy()
			offerMarker = nil
		end
		offerMarkerPart = target
		if target then
			offerMarker = buildOfferMarker(target)
		end
	end
	local showMarker = target ~= nil and FirstHelpLogic.markerVisible(dist)
	if offerMarker then
		offerMarker.Enabled = showMarker
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(0, 0)
	local targetPos = if target then target.Position + Vector3.new(0, 1.4, 0) else nil
	if targetPos and cam then
		updateOfferArrow(targetPos, cam, vp)
	else
		offerArrow.Visible = false
	end
	local showRing = false
	local ringX, ringY, ringPx = 0, 0, 0
	if target and cam and vp.X > 0 and vp.Y > 0 and FirstHelpLogic.focusRingVisible(dist) then
		local screenPos, onScreen = cam:WorldToScreenPoint(target.Position)
		if onScreen and screenPos.Z > 0 then
			local cardW, cardH = projectedCardSpan(target, cam)
			ringPx = FirstHelpLogic.focusRingPixels(vp.X, vp.Y, cardW, cardH)
			ringX, ringY = screenPos.X, screenPos.Y
			showRing = true
		end
	end
	if showRing then
		offerRing.Position = UDim2.fromOffset(ringX, ringY)
		offerRing.Size = UDim2.fromOffset(ringPx, ringPx)
		offerRing.Rotation = (os.clock() * 24) % 360
	end
	offerRing.Visible = showRing
end

-- ===== Pull pose: lean back, arms forward, tug while the ring fills =====
local POSE_NAMES = {
	Waist = true,
	RootJoint = true,
	LeftShoulder = true,
	RightShoulder = true,
	Neck = true,
	LeftHip = true,
	RightHip = true,
	["Left Shoulder"] = true,
	["Right Shoulder"] = true,
	["Left Hip"] = true,
	["Right Hip"] = true,
}
local poseJoints = {}
local poseActive = false
local poseCharacter = nil

local function collectPoseJoints(char)
	poseJoints = {}
	if not char then
		return
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and POSE_NAMES[d.Name] then
			local c0 = d.C0
			-- Joint-local axis that points along the torso's left-right (X) axis. Swinging on this
			-- axis bends every limb (R6 and R15 joints carry different baked rotations) the same way.
			poseJoints[d] = { c0 = c0, name = d.Name, axis = c0:VectorToObjectSpace(Vector3.new(1, 0, 0)) }
		end
	end
end

local function restorePose()
	for motor, info in pairs(poseJoints) do
		if motor.Parent ~= nil then
			motor.C0 = info.c0
		end
	end
	poseJoints = {}
end

local function applyPose(progress, now)
	local osc = math.sin(now * 13)
	local k = 0.55 + 0.45 * progress
	-- Positive angle on the left-right axis: limb or torso moves back (+Z). Negative: forward (-Z).
	for motor, info in pairs(poseJoints) do
		if motor.Parent == nil then
			poseJoints[motor] = nil
		else
			local n = info.name
			local angle = nil
			if n == "Waist" or n == "RootJoint" then
				-- Lean the torso back, away from the buried card.
				angle = math.rad(16 + 7 * osc) * k
			elseif n == "LeftShoulder" or n == "RightShoulder" or n == "Left Shoulder" or n == "Right Shoulder" then
				-- Arms reach forward and tug.
				angle = math.rad(62 + 10 * osc) * k
			elseif n == "Neck" then
				angle = math.rad(-10) * k
			elseif n == "LeftHip" or n == "Left Hip" then
				-- Left foot forward, right foot back for a braced stance.
				angle = math.rad(16 + 4 * osc) * k
			elseif n == "RightHip" or n == "Right Hip" then
				angle = math.rad(-(10 - 4 * osc)) * k
			end
			if angle then
				motor.C0 = info.c0 * CFrame.fromAxisAngle(info.axis, angle)
			end
		end
	end
end

local uiAccum = 0
-- 0.44.0 perf pass: 30 Hz timer instead of a per-frame Heartbeat connection.
task.spawn(function()
	while true do
		local dt = 1 / 30
		local char = player.Character
		local progress = player:GetAttribute("PullProgress")
		local hasPull = type(progress) == "number" and progress > 0
		if hasPull then
			if not poseActive or poseCharacter ~= char then
				restorePose()
				collectPoseJoints(char)
				poseCharacter = char
				poseActive = true
			end
			applyPose(progress, os.clock())
		elseif poseActive then
			restorePose()
			poseActive = false
		end
		uiAccum += dt
		if uiAccum >= 0.05 then
			uiAccum = 0
			refreshStealUi()
			refreshStealOfferUi()
		end
		task.wait(dt)
	end
end)

player.CharacterAdded:Connect(function()
	stopHold()
	if poseActive then
		restorePose()
		poseActive = false
	end
	poseCharacter = nil
end)

player.CharacterRemoving:Connect(function()
	stopHold()
end)

refreshStealUi()
refreshStealOfferUi()
