--!strict
-- FeelController: client runtime for the 0.42.0 feel pass (docs/FEEL.md).
-- Plain-UI HUD edge pulse, screen tint, warning banner, rarity flash and a capped rotational camera shake,
-- plus the existing VFX ids (shadow_smoke, hatch_burst_2, gate_flash, ripple_ring, card_shine).
-- SLOW MODE: no camera shake, no particle emitters or beams, at most one flash per event (the edge pulse).
-- Never reads or writes WalkSpeed. Per-frame work runs only while an effect is alive.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FeelLogic = require(ReplicatedStorage:WaitForChild("FeelLogic"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FeelController = {}

type ActiveEdge = { color: Color3, start: number, seconds: number, alpha: number }
type ActiveTint = { color: Color3, start: number, seconds: number, alpha: number }
type ActiveSheen = { start: number, seconds: number }
type ActiveBanner = { start: number, seconds: number }
type ActiveShake = { start: number, seconds: number, degrees: number }

local lastTimes: { [string]: number } = {}
local shakeState = { windowStart = -10, used = 0 }
local activeEdge: ActiveEdge? = nil
local activeTint: ActiveTint? = nil
local activeSheen: ActiveSheen? = nil
local activeBanner: ActiveBanner? = nil
local stickyBanner = false
local activeShake: ActiveShake? = nil
local shakeBound = false
local renderConn: RBXScriptConnection? = nil
local liveVfx: { [string]: boolean } = {}

local function hexColor(hex: string): Color3
	local clean = string.gsub(hex, "#", "")
	local ok, color = pcall(function()
		return Color3.fromHex("#" .. clean)
	end)
	if ok then
		return color
	end
	return Color3.fromRGB(0, 212, 255)
end

-- ===== GUI (built once) =====
local feelGui = playerGui:FindFirstChild("FeelGui")
if feelGui and not feelGui:IsA("ScreenGui") then
	feelGui:Destroy()
	feelGui = nil
end
if not feelGui then
	local gui = Instance.new("ScreenGui")
	gui.Name = "FeelGui"
	gui.DisplayOrder = 25
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true
	gui.Parent = playerGui
	feelGui = gui
end
local guiRoot = feelGui :: ScreenGui

local tintFrame = Instance.new("Frame")
tintFrame.Name = "Tint"
tintFrame.Size = UDim2.fromScale(1, 1)
tintFrame.BackgroundColor3 = Color3.fromRGB(255, 70, 90)
tintFrame.BackgroundTransparency = 1
tintFrame.BorderSizePixel = 0
tintFrame.Visible = false
tintFrame.ZIndex = 1
tintFrame.Parent = guiRoot

local edgeTop = Instance.new("Frame")
edgeTop.Name = "EdgeTop"
edgeTop.Size = UDim2.new(1, 0, 0, 6)
edgeTop.Position = UDim2.fromOffset(0, 0)
edgeTop.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
edgeTop.BackgroundTransparency = 1
edgeTop.BorderSizePixel = 0
edgeTop.ZIndex = 3
edgeTop.Parent = guiRoot
local edgeBottom = Instance.new("Frame")
edgeBottom.Name = "EdgeBottom"
edgeBottom.Size = UDim2.new(1, 0, 0, 6)
edgeBottom.Position = UDim2.new(0, 0, 1, -6)
edgeBottom.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
edgeBottom.BackgroundTransparency = 1
edgeBottom.BorderSizePixel = 0
edgeBottom.ZIndex = 3
edgeBottom.Parent = guiRoot
local edgeLeft = Instance.new("Frame")
edgeLeft.Name = "EdgeLeft"
edgeLeft.Size = UDim2.new(0, 6, 1, 0)
edgeLeft.Position = UDim2.fromOffset(0, 0)
edgeLeft.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
edgeLeft.BackgroundTransparency = 1
edgeLeft.BorderSizePixel = 0
edgeLeft.ZIndex = 3
edgeLeft.Parent = guiRoot
local edgeRight = Instance.new("Frame")
edgeRight.Name = "EdgeRight"
edgeRight.Size = UDim2.new(0, 6, 1, 0)
edgeRight.Position = UDim2.new(1, -6, 0, 0)
edgeRight.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
edgeRight.BackgroundTransparency = 1
edgeRight.BorderSizePixel = 0
edgeRight.ZIndex = 3
edgeRight.Parent = guiRoot

-- Sheen for rare pack opens (existing card_shine texture).
local sheenLabel = Instance.new("ImageLabel")
sheenLabel.Name = "Sheen"
sheenLabel.AnchorPoint = Vector2.new(0.5, 0.5)
sheenLabel.Position = UDim2.fromScale(0.5, 0.5)
sheenLabel.Size = UDim2.fromScale(0.55, 0.55)
sheenLabel.BackgroundTransparency = 1
sheenLabel.Image = FeelLogic.VfxAssets.card_shine.assetId
sheenLabel.ImageColor3 = Color3.fromRGB(255, 255, 255)
sheenLabel.ImageTransparency = 1
sheenLabel.Rotation = -18
sheenLabel.Visible = false
sheenLabel.ZIndex = 4
sheenLabel.Parent = guiRoot

-- Warning banner: navy glass strip under the top bar, accent edge and corner ticks, Montserrat SemiBold text.
local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 86)
banner.Size = UDim2.fromOffset(330, 46)
banner.BackgroundColor3 = Color3.fromRGB(10, 25, 50)
banner.BorderSizePixel = 0
banner.Visible = false
banner.ZIndex = 5
banner.Parent = guiRoot

local bannerCorner = Instance.new("UICorner")
bannerCorner.CornerRadius = UDim.new(0, 3)
bannerCorner.Parent = banner

local bannerGradient = Instance.new("UIGradient")
bannerGradient.Color = ColorSequence.new(Color3.fromRGB(10, 25, 50), Color3.fromRGB(5, 20, 40))
bannerGradient.Rotation = 90
bannerGradient.Parent = banner

local bannerStroke = Instance.new("UIStroke")
bannerStroke.Color = Color3.fromRGB(0, 212, 255)
bannerStroke.Thickness = 1.5
bannerStroke.Transparency = 0.08
bannerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
bannerStroke.Parent = banner

local tickBars: { Frame } = {}
do
	type CornerDef = { tag: string, xs: number, ys: number, dx: number, dy: number }
	local corners: { CornerDef } = {
		{ tag = "TL", xs = 0, ys = 0, dx = 1, dy = 1 },
		{ tag = "TR", xs = 1, ys = 0, dx = -1, dy = 1 },
		{ tag = "BL", xs = 0, ys = 1, dx = 1, dy = -1 },
		{ tag = "BR", xs = 1, ys = 1, dx = -1, dy = -1 },
	}
	for _, c in ipairs(corners) do
		local anchor = Vector2.new(if c.dx > 0 then 0 else 1, if c.dy > 0 then 0 else 1)
		local h = Instance.new("Frame")
		h.Name = "Tick" .. c.tag .. "H"
		h.AnchorPoint = anchor
		h.Position = UDim2.fromScale(c.xs, c.ys)
		h.Size = UDim2.fromOffset(7, 1.5)
		h.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
		h.BackgroundTransparency = 0.08
		h.BorderSizePixel = 0
		h.ZIndex = 6
		h.Parent = banner
		table.insert(tickBars, h)
		local v = Instance.new("Frame")
		v.Name = "Tick" .. c.tag .. "V"
		v.AnchorPoint = anchor
		v.Position = UDim2.fromScale(c.xs, c.ys)
		v.Size = UDim2.fromOffset(1.5, 7)
		v.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
		v.BackgroundTransparency = 0.08
		v.BorderSizePixel = 0
		v.ZIndex = 6
		v.Parent = banner
		table.insert(tickBars, v)
	end
end

local bannerText = Instance.new("TextLabel")
bannerText.Name = "Text"
bannerText.BackgroundTransparency = 1
bannerText.Position = UDim2.fromOffset(12, 4)
bannerText.Size = UDim2.new(1, -24, 1, -8)
bannerText.Font = Enum.Font.BuilderSansBold
local okFont, headingFont = pcall(function()
	return Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
end)
if okFont and headingFont then
	bannerText.FontFace = headingFont
end
bannerText.Text = ""
bannerText.TextColor3 = Color3.fromRGB(240, 248, 255)
bannerText.TextScaled = true
bannerText.TextStrokeColor3 = Color3.fromRGB(5, 20, 40)
bannerText.TextStrokeTransparency = 0.3
bannerText.ZIndex = 7
bannerText.Parent = banner
local bannerLimit = Instance.new("UITextSizeConstraint")
bannerLimit.MinTextSize = 13
bannerLimit.MaxTextSize = 20
bannerLimit.Parent = bannerText

local function layoutBanner()
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(390, 844)
	local vw = math.max(240, vp.X)
	local height = if vp.Y <= 500 then 38 else 46
	local width = math.clamp(vw * 0.84, 240, 430)
	local top = if vp.Y <= 500 then 14 else 86
	banner.Size = UDim2.fromOffset(width, height)
	banner.Position = UDim2.new(0.5, 0, 0, top)
	bannerLimit.MaxTextSize = if vp.Y <= 500 then 17 else 20
end
layoutBanner()
-- 0.44.0 perf pass: keep one viewport connection and disconnect the old camera's connection.
local camViewportConn: RBXScriptConnection? = nil
local function watchCamera()
	if camViewportConn then
		camViewportConn:Disconnect()
		camViewportConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		camViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(layoutBanner)
	end
	layoutBanner()
end
watchCamera()
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)

-- ===== VFX (existing vfxkit ids, one live instance per name) =====
local function vfxFolder(): Folder
	local existing = Workspace:FindFirstChild("FeelVfx")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "FeelVfx"
	folder.Parent = Workspace
	return folder
end

local vfx81 = VfxV81Player.new(vfxFolder(), player)

local function newAnchor(name: string, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.5, 0.5, 0.5)
	part.CFrame = CFrame.new(position)
	part.Parent = vfxFolder()
	return part
end

local function spawnParticleVfx(
	name: string,
	assetId: string,
	position: Vector3,
	seconds: number,
	emit: number,
	color: Color3
)
	if liveVfx[name] then
		return
	end
	liveVfx[name] = true
	local ok = pcall(function()
		local host = newAnchor("Feel_" .. name, position)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = name
		emitter.Texture = assetId
		emitter.Enabled = false
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(0.25, math.max(0.3, seconds))
		emitter.Speed = NumberRange.new(6, 16)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.4),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Color = ColorSequence.new(color)
		emitter.LightEmission = 0.5
		emitter.Drag = 2
		emitter.Parent = host
		emitter:Emit(math.max(1, emit))
		task.delay(seconds + 0.4, function()
			if host.Parent then
				host:Destroy()
			end
			-- 0.44.0 perf pass: do not leave an empty FeelVfx folder in Workspace.
			local folder = Workspace:FindFirstChild("FeelVfx")
			if folder and #folder:GetChildren() == 0 then
				folder:Destroy()
			end
			liveVfx[name] = nil
		end)
	end)
	if not ok then
		liveVfx[name] = nil
	end
end

local function spawnBeamVfx(
	name: string,
	assetId: string,
	position: Vector3,
	seconds: number,
	flat: boolean,
	color: Color3
)
	if liveVfx[name] then
		return
	end
	liveVfx[name] = true
	local ok = pcall(function()
		local host = newAnchor("Feel_" .. name, position)
		local a0 = Instance.new("Attachment")
		local a1 = Instance.new("Attachment")
		if flat then
			a0.Position = Vector3.new(-6, 0, 0)
			a1.Position = Vector3.new(6, 0, 0)
		else
			a0.Position = Vector3.new(0, -9, 0)
			a1.Position = Vector3.new(0, 9, 0)
		end
		a0.Parent = host
		a1.Parent = host
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Texture = assetId
		beam.Color = ColorSequence.new(color)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.5, 0.05),
			NumberSequenceKeypoint.new(1, 0.6),
		})
		beam.Width0 = if flat then 12 else 4.2
		beam.Width1 = if flat then 12 else 8.4
		beam.FaceCamera = not flat
		beam.TextureSpeed = if flat then 1 else 6
		beam.LightEmission = 0.6
		beam.Enabled = true
		beam.Parent = host
		task.delay(seconds, function()
			if host.Parent then
				host:Destroy()
			end
			-- 0.44.0 perf pass: do not leave an empty FeelVfx folder in Workspace.
			local folder = Workspace:FindFirstChild("FeelVfx")
			if folder and #folder:GetChildren() == 0 then
				folder:Destroy()
			end
			liveVfx[name] = nil
		end)
	end)
	if not ok then
		liveVfx[name] = nil
	end
end

local function spawnMomentVfx(
	name: string,
	assetId: string,
	kind: string,
	position: Vector3,
	seconds: number,
	emit: number,
	color: Color3
)
	if kind == "ParticleEmitter" then
		spawnParticleVfx(name, assetId, position, seconds, emit, color)
	elseif kind == "Beam" then
		spawnBeamVfx(name, assetId, position, seconds, name == "ripple_ring", color)
	end
end

-- ===== Camera shake (bounded, rotates only, unbound when done) =====
local function applyShake()
	local cam = Workspace.CurrentCamera
	local s = activeShake
	if not cam or not s then
		return
	end
	if player:GetAttribute("SlowMode") == true then
		activeShake = nil
		return
	end
	local elapsed = os.clock() - s.start
	if elapsed >= s.seconds then
		activeShake = nil
		return
	end
	local x, y = FeelLogic.shakeAngles(s.degrees, s.seconds, elapsed)
	if x == 0 and y == 0 then
		return
	end
	cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(x), math.rad(y), 0)
end

local function syncShakeBinding()
	local want = activeShake ~= nil and player:GetAttribute("SlowMode") ~= true
	if want and not shakeBound then
		shakeBound = true
		RunService:BindToRenderStep("FeelShake", Enum.RenderPriority.Camera.Value + 1, applyShake)
	elseif not want and shakeBound then
		shakeBound = false
		RunService:UnbindFromRenderStep("FeelShake")
	end
end

local function playerPosition(): Vector3
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local cam = Workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.new(0, 0, 0)
end

local function setEdge(now: number)
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(390, 844)
	local gap = if vp.Y <= 500 then 10 else 0
	edgeTop.Position = UDim2.fromOffset(0, gap)
	edgeBottom.Position = UDim2.new(0, 0, 1, -gap - 6)
	edgeTop.Visible = true
	edgeBottom.Visible = true
	edgeLeft.Visible = true
	edgeRight.Visible = true
	local e = activeEdge
	if not e then
		edgeTop.BackgroundTransparency = 1
		edgeBottom.BackgroundTransparency = 1
		edgeLeft.BackgroundTransparency = 1
		edgeRight.BackgroundTransparency = 1
		return
	end
	local alpha = FeelLogic.pulseAlpha(e.alpha, e.seconds, now - e.start)
	local transparency = 1 - alpha
	for _, bar in ipairs({ edgeTop, edgeBottom, edgeLeft, edgeRight }) do
		bar.BackgroundColor3 = e.color
		bar.BackgroundTransparency = transparency
	end
end

local function hideAll()
	activeEdge = nil
	activeTint = nil
	activeSheen = nil
	activeBanner = nil
	stickyBanner = false
	activeShake = nil
	edgeTop.BackgroundTransparency = 1
	edgeBottom.BackgroundTransparency = 1
	edgeLeft.BackgroundTransparency = 1
	edgeRight.BackgroundTransparency = 1
	tintFrame.Visible = false
	tintFrame.BackgroundTransparency = 1
	sheenLabel.Visible = false
	sheenLabel.ImageTransparency = 1
	banner.Visible = false
	syncShakeBinding()
end

local function hasActive(now: number): boolean
	if activeEdge and now - activeEdge.start < activeEdge.seconds then
		return true
	end
	if activeTint and now - activeTint.start < activeTint.seconds then
		return true
	end
	if activeSheen and now - activeSheen.start < activeSheen.seconds then
		return true
	end
	if activeBanner and (stickyBanner or now - activeBanner.start < activeBanner.seconds) then
		return true
	end
	if activeShake and now - activeShake.start < activeShake.seconds then
		return true
	end
	return false
end

local function step(now: number)
	-- Edge pulse
	if activeEdge and now - activeEdge.start >= activeEdge.seconds then
		activeEdge = nil
	end
	setEdge(now)
	-- Screen tint
	local t = activeTint
	if t then
		if now - t.start >= t.seconds or player:GetAttribute("SlowMode") == true then
			activeTint = nil
			tintFrame.Visible = false
			tintFrame.BackgroundTransparency = 1
		else
			local alpha = FeelLogic.pulseAlpha(t.alpha, t.seconds, now - t.start)
			tintFrame.BackgroundColor3 = t.color
			tintFrame.BackgroundTransparency = 1 - alpha
			tintFrame.Visible = alpha > 0.001
		end
	end
	-- Sheen sweep
	local s = activeSheen
	if s then
		local elapsed = now - s.start
		if elapsed >= s.seconds or player:GetAttribute("SlowMode") == true then
			activeSheen = nil
			sheenLabel.Visible = false
			sheenLabel.ImageTransparency = 1
		else
			local k = math.clamp(elapsed / s.seconds, 0, 1)
			sheenLabel.Visible = true
			sheenLabel.Position = UDim2.fromScale(0.18 + 0.64 * k, 0.4)
			sheenLabel.ImageTransparency = 0.15 + 0.85 * k
		end
	end
	-- Banner (a sticky banner stays up until clearBanner; it never fades out on time)
	local b = activeBanner
	if b then
		if stickyBanner then
			banner.Visible = true
			banner.BackgroundTransparency = 0
		elseif now - b.start >= b.seconds then
			activeBanner = nil
			banner.Visible = false
		else
			local left = b.seconds - (now - b.start)
			banner.BackgroundTransparency = if left < 0.2 then math.clamp(1 - left / 0.2, 0, 0.9) else 0
		end
	end
	-- Shake
	if activeShake and now - activeShake.start >= activeShake.seconds then
		activeShake = nil
	end
	syncShakeBinding()
	if not hasActive(now) then
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		if not stickyBanner then
			banner.Visible = false
		end
	end
end

local function ensureRenderLoop()
	if renderConn then
		return
	end
	renderConn = RunService.RenderStepped:Connect(function()
		step(os.clock())
	end)
end

-- ===== Public trigger =====
function FeelController.trigger(momentId: string, data: { [string]: any }?): boolean
	local payload: { [string]: any } = if data then data else {}
	local now = os.clock()
	local slow = player:GetAttribute("SlowMode") == true
	local rarity = payload.rarity
	if not FeelLogic.claim(lastTimes, momentId, now) then
		return false
	end
	local effects = FeelLogic.effectsFor(momentId, slow, rarity)
	if not effects then
		return false
	end
	local color = hexColor(effects.color)
	-- Banner replaces any current banner (never stacks). A sticky banner (0.110.0 chase_start) is
	-- not replaced by a later non-sticky banner; it stays until clearBanner on chase_end.
	local rawDef: any = (FeelLogic.Moments :: any)[momentId]
	local isSticky = rawDef ~= nil and rawDef.sticky == true
	if effects.banner ~= nil and effects.banner ~= "" then
		if isSticky or not stickyBanner then
			bannerText.Text = FeelLogic.bannerText(momentId, payload)
			bannerStroke.Color = color
			for _, bar in ipairs(tickBars) do
				bar.BackgroundColor3 = color
			end
			banner.BackgroundTransparency = 0
			banner.Visible = true
			activeBanner = { start = now, seconds = effects.duration }
			stickyBanner = isSticky
		end
	end
	-- One edge pulse (the one allowed flash in SLOW MODE).
	if effects.edge then
		activeEdge = {
			color = hexColor(effects.edge.color),
			start = now,
			seconds = effects.edge.seconds,
			alpha = effects.edge.alpha,
		}
		setEdge(now)
	end
	-- Screen tint / rarity flash (off in SLOW MODE).
	if effects.tint and not slow then
		activeTint = {
			color = hexColor(effects.tint.color),
			start = now,
			seconds = effects.tint.seconds,
			alpha = effects.tint.alpha,
		}
		tintFrame.BackgroundColor3 = activeTint.color
		tintFrame.BackgroundTransparency = 1 - activeTint.alpha
		tintFrame.Visible = true
	end
	-- Results panel sheen (off in SLOW MODE).
	if effects.sheen and not slow then
		activeSheen = { start = now, seconds = 0.45 }
	end
	-- Camera shake with the per-event and per-second caps (nil in SLOW MODE).
	local shakePlan = FeelLogic.planShake(shakeState, momentId, now, slow)
	if shakePlan then
		activeShake = { start = now, seconds = shakePlan.seconds, degrees = shakePlan.degrees }
		syncShakeBinding()
	end
	-- VFX V81 effects and existing VFX ids (off in SLOW MODE: no particle emitters, no beams).
	if effects.vfx and not slow then
		local pos = payload.position
		local position = if typeof(pos) == "Vector3" then pos else playerPosition()
		if effects.vfx.kind == "VfxV81" then
			if effects.vfx.name == "rare_flare_v81" then
				vfx81.play("rare_flare_v81", position + Vector3.new(0, 3, 0), { rarity = rarity })
				vfx81.play("rare_sheen_v81", position + Vector3.new(0, 3, 0), { rarity = rarity })
			elseif effects.vfx.name == "guardian_wake_smoke_v81" then
				vfx81.play("guardian_wake_smoke_v81", position + Vector3.new(0, 2.5, 0))
				vfx81.play("guardian_wake_ring_v81", position + Vector3.new(0, 0.2, 0))
			elseif effects.vfx.name == "guardian_catch_snatch_v81" then
				vfx81.play("guardian_catch_snatch_v81", position + Vector3.new(0, 2, 0))
			end
		else
			spawnMomentVfx(
				effects.vfx.name,
				effects.vfx.assetId,
				effects.vfx.kind,
				position,
				effects.vfx.seconds,
				effects.vfx.emit,
				color
			)
		end
	end
	ensureRenderLoop()
	return true
end

function FeelController.isSlow(): boolean
	return player:GetAttribute("SlowMode") == true
end

-- Clear the sticky chase banner (0.110.0 stage 3, called on the chase_end cue).
function FeelController.clearBanner()
	activeBanner = nil
	stickyBanner = false
	banner.Visible = false
end

-- Reset visuals when the player leaves or respawns; one-shot effects only.
player.CharacterRemoving:Connect(function()
	hideAll()
end)

player:GetAttributeChangedSignal("SlowMode"):Connect(function()
	if player:GetAttribute("SlowMode") == true then
		activeTint = nil
		activeSheen = nil
		activeShake = nil
		tintFrame.Visible = false
		sheenLabel.Visible = false
		syncShakeBinding()
	end
end)

return FeelController
