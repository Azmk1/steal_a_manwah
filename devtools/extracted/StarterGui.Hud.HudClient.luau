-- HudClient: builds and runs the on-screen GUI for Steal a Manhwa Pack.
-- Layout, palette, fonts and number formatting come from ReplicatedStorage.GuiTheme (pure module).
-- The HUD is designed on a 390 px wide phone canvas and fitted to the viewport with one UIScale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CardData = require(ReplicatedStorage:WaitForChild("CardData"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PackRoller = require(ReplicatedStorage:WaitForChild("PackRoller"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))
local GuiTheme = require(ReplicatedStorage:WaitForChild("GuiTheme"))
local GuiLayout = require(ReplicatedStorage:WaitForChild("GuiLayout"))
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
local FeelLogic = require(ReplicatedStorage:WaitForChild("FeelLogic"))
local FeelController = require(ReplicatedStorage:WaitForChild("FeelController"))
local StateDelta = require(ReplicatedStorage:WaitForChild("StateDelta"))
local UnitsPanelState = require(ReplicatedStorage:WaitForChild("UnitsPanelState"))
local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))
local DailyLogic = require(ReplicatedStorage:WaitForChild("DailyLogic"))
local PerfLogic = require(ReplicatedStorage:WaitForChild("PerfLogic"))

-- Sound helper: audio never breaks HUD actions.
local function sfx(name)
	pcall(function()
		AudioController.playUI(name)
	end)
end

local player = Players.LocalPlayer
local hud = script.Parent
hud.IgnoreGuiInset = true
hud.ResetOnSpawn = false
hud.DisplayOrder = 20
hud.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GetState = Remotes:WaitForChild("GetState")
local PackOpenedEvent = Remotes:WaitForChild("PackOpened")
local NotifyEvent = Remotes:WaitForChild("Notify")
local StateChangedEvent = Remotes:WaitForChild("StateChanged")
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade")
local ClaimDaily = Remotes:WaitForChild("ClaimDaily")
local Rebirth = Remotes:WaitForChild("Rebirth")
local BuyHelper = Remotes:WaitForChild("BuyHelper")
local UpgradeTreadmill = Remotes:WaitForChild("UpgradeTreadmill")
local SetAudioSettings = Remotes:WaitForChild("SetAudioSettings")
local SetSlowMode = Remotes:WaitForChild("SetSlowMode")
local SetUnitHidden = Remotes:WaitForChild("SetUnitHidden")
local SellUnit = Remotes:WaitForChild("SellUnit")
local UnitPreview = Remotes:WaitForChild("UnitPreview")
local GuideAction = Remotes:WaitForChild("GuideAction")

-- HUD feature flags: unfinished controls stay built behind a flag but hidden, so no dead button or fake timer shows.
-- RESTOCK/DAILY have no server-backed global cycle or daily reset yet; re-enable them only with real server state.
local HUD_FEATURES = {
	SlowMode = true,
	FriendBoost = false,
	X2Boost = false,
	Tools = false,
	RestockTimer = false,
	DailyTimer = false,
}

-- ===== Theme aliases =====
local P = GuiTheme.Palette
local D = GuiTheme.Design
local T = GuiTheme.Text
local FH = GuiTheme.FirstHelp
local RARITY_ORDER = GuiTheme.RarityOrder
local RARITY_COLORS = GuiTheme.Rarity
local ZONE_COLORS = GuiTheme.Zones
local WHITE = P.white
local CARD_FILL = Color3.new(1, 1, 1)

-- Heading: Michroma (closest built-in to Orbitron). Body: Rajdhani (Creator Store font 12187375422).
local function makeFont(spec, fallback)
	local ok, okFont = pcall(function()
		return Font.new(spec.family, Enum.FontWeight[spec.weight] or Enum.FontWeight.Regular)
	end)
	if ok and okFont then
		return okFont
	end
	return Font.fromEnum(fallback)
end
local FONT_HEADING = makeFont(GuiTheme.Fonts.Heading, Enum.Font.BuilderSansBold)
local FONT_BODY = makeFont(GuiTheme.Fonts.Body, Enum.Font.BuilderSansMedium)
local FONT_BODY_BOLD = makeFont(GuiTheme.Fonts.BodyBold, Enum.Font.BuilderSansBold)

local formatNumber = GuiTheme.formatNumber
local formatMoney = GuiTheme.formatMoney
local formatSpeed = GuiTheme.formatSpeed
local formatRate = GuiTheme.formatRate
local formatMult = GuiTheme.formatMult
local formatTime = GuiTheme.formatTime
local commaNumber = GuiTheme.commaNumber

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end

-- Forward declarations so callbacks created early can reach functions defined later.
local openPanel, showResults, changeAudioSettings, changeSlowMode, syncSlowModeUi, toast, refresh, renderUnitsPanel, unitActionFlow, relayout
local updateDailyPanel, maybeShowComeback, dailyViewFor, claimDailyFlow, showDailyBanner
local closePanel, closeUnitsPanel

local MIN_TEXT_SIZE = 12

-- ===== Style helpers =====
-- System window look (docs/HUD_LOOK.md): navy glass, thin cyan edge, sharp corners with ticks,
-- faint scanline, one accent per state. All numbers come from GuiTheme.Look.
local L = GuiTheme.Look

local function addCorner(obj, r)
	local c = Instance.new("UICorner")
	if r >= 100 then
		c.CornerRadius = UDim.new(1, 0)
	else
		c.CornerRadius = UDim.new(0, r or D.CornerSmall)
	end
	c.Parent = obj
	return c
end

local function addStroke(obj, th, col, trans)
	local s = Instance.new("UIStroke")
	s.Thickness = th or D.Hairline
	s.Color = col or P.cyan
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
	return s
end

-- Gradient rotation 90 draws top -> bottom (c1 at top, c2 at bottom).
local function addGradient(obj, c1, c2, rot)
	local g = Instance.new("UIGradient")
	g.Name = "Gradient"
	g.Color = ColorSequence.new(c1, c2)
	g.Rotation = rot or 90
	g.Parent = obj
	return g
end

-- System window look: flat glass has no drop shadow. Kept as a no-op so old call sites stay valid.
local function addShadow(_parent, _name, _pos, _size, _anchorPoint, _radius, _lift)
	return nil
end

-- SLOW MODE is the low-graphics toggle: scanline frames hide while it is on. Ticks and hairlines stay.
local scanlineLayers = {}
local function applyScanlineVisibility()
	local hidden = player:GetAttribute("SlowMode") == true
	local write = 1
	for read = 1, #scanlineLayers do
		local line = scanlineLayers[read]
		if line.Parent then
			line.Visible = not hidden
			scanlineLayers[write] = line
			write += 1
		end
	end
	for i = write, #scanlineLayers do
		scanlineLayers[i] = nil
	end
end

-- Corner ticks: two thin bars per corner, pointing inward. Direct children of the panel.
local function addSystemTicks(f, color, length, thickness, transparency)
	if f:FindFirstChild("TickTL_H") then
		return
	end
	length = length or L.tickLength
	thickness = thickness or L.tickThickness
	color = color or L.edge
	transparency = transparency or L.tickTransparency
	local corners = {
		{ "TL", 0, 0, 1, 1 },
		{ "TR", 1, 0, -1, 1 },
		{ "BL", 0, 1, 1, -1 },
		{ "BR", 1, 1, -1, -1 },
	}
	for _, c in ipairs(corners) do
		local tag, xs, ys, dx, dy = c[1], c[2], c[3], c[4], c[5]
		local h = Instance.new("Frame")
		h.Name = "Tick" .. tag .. "H"
		h.AnchorPoint = Vector2.new(if dx > 0 then 0 else 1, if dy > 0 then 0 else 1)
		h.Position = UDim2.new(xs, 0, ys, 0)
		h.Size = UDim2.fromOffset(length, thickness)
		h.BackgroundColor3 = color
		h.BackgroundTransparency = transparency
		h.BorderSizePixel = 0
		h.ZIndex = 4
		h.Parent = f
		local v = Instance.new("Frame")
		v.Name = "Tick" .. tag .. "V"
		v.AnchorPoint = h.AnchorPoint
		v.Position = h.Position
		v.Size = UDim2.fromOffset(thickness, length)
		v.BackgroundColor3 = color
		v.BackgroundTransparency = transparency
		v.BorderSizePixel = 0
		v.ZIndex = 4
		v.Parent = f
	end
end

-- Faint inner scanline: up to 7 one-pixel cyan lines, direct children of the panel.
local function addSystemScanlines(f, heightHint)
	if f:FindFirstChild("Scan1") then
		return
	end
	local count = L.scanlineMax
	if heightHint and heightHint > 0 then
		count = math.clamp(math.floor(heightHint / L.scanlineSpacing), 2, L.scanlineMax)
	end
	local hidden = player:GetAttribute("SlowMode") == true
	for i = 1, count do
		local line = Instance.new("Frame")
		line.Name = "Scan" .. i
		line.Position = UDim2.new(0, 0, i / (count + 1), 0)
		line.Size = UDim2.new(1, 0, 0, L.scanlineThickness)
		line.BackgroundColor3 = L.scanlineColor
		line.BackgroundTransparency = L.scanlineTransparency
		line.BorderSizePixel = 0
		line.ZIndex = 1
		line.Visible = not hidden
		line.Parent = f
		table.insert(scanlineLayers, line)
	end
end
player:GetAttributeChangedSignal("SlowMode"):Connect(applyScanlineVisibility)

-- Dark navy glass surface with thin cyan light edge, sharp corners, ticks and optional scanline.
local function glassCard(parent, name, pos, size, anchorPoint, opts)
	opts = opts or {}
	local radius = opts.radius or L.cornerRadius
	if radius > L.cornerRadius and radius < 100 then
		radius = L.cornerRadius
	end
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	f.Position = pos
	f.Size = size
	f.BorderSizePixel = 0
	f.Parent = parent
	addCorner(f, radius)
	if opts.color then
		f.BackgroundColor3 = opts.color
		f.BackgroundTransparency = opts.transparency or 0
		addStroke(f, opts.strokeThickness or 1, opts.stroke or L.edge, opts.strokeTransparency or 0.35)
	else
		f.BackgroundColor3 = CARD_FILL
		f.BackgroundTransparency = opts.transparency or L.glassTransparency
		addGradient(f, L.glassTop, L.glassBottom, 90)
		addStroke(
			f,
			opts.strokeThickness or 1,
			opts.stroke or L.edge,
			opts.strokeTransparency or L.cardEdgeTransparency
		)
	end
	local h = if size.Y.Scale == 0 then size.Y.Offset else nil
	local wantTicks = opts.ticks
	if wantTicks == nil then
		wantTicks = (h == nil) or h >= 34
	end
	if wantTicks then
		addSystemTicks(f, opts.tickColor or opts.stroke, opts.tickLength, opts.tickThickness, opts.tickTransparency)
	end
	local wantScan = opts.scanlines
	if wantScan == nil then
		wantScan = h ~= nil and h >= L.scanlineMinHeight
	end
	if wantScan and radius < 100 then
		addSystemScanlines(f, h)
	end
	return f
end

-- Plain text label.
local function makeLabel(parent, name, text, pos, size, anchorPoint, fontFace, textSize, color, align, zIndex)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Text = text or ""
	t.Position = pos
	t.Size = size
	t.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	t.FontFace = fontFace or FONT_BODY
	-- Phone layout: readable floor of 12 px for every label.
	t.TextSize = math.max(MIN_TEXT_SIZE, textSize or T.Body)
	t.TextColor3 = color or WHITE
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	if zIndex then
		t.ZIndex = zIndex
	end
	t.Parent = parent
	return t
end

-- Turn a label into viewport-scaled text: TextScaled with fitted max / min size constraints.
local function fitLabel(label, boxW, boxH, maxSize, minSize, charWidth)
	-- Phone layout: never shrink readable text below 12 px.
	local floorSize = math.max(MIN_TEXT_SIZE, tonumber(minSize) or MIN_TEXT_SIZE)
	local hi, lo = GuiTheme.scaledBounds(
		label.Text,
		boxW,
		boxH,
		math.max(floorSize, tonumber(maxSize) or floorSize),
		floorSize,
		charWidth or GuiTheme.TextFit.BodyCharWidth
	)
	hi = math.max(floorSize, hi)
	lo = math.min(hi, math.max(floorSize, lo))
	label.TextScaled = true
	label.TextSize = hi
	local old = label:FindFirstChildOfClass("UITextSizeConstraint")
	if old then
		old:Destroy()
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = hi
	limit.MinTextSize = lo
	limit.Parent = label
	return label
end

-- One UIScale per element drives both the pressed state and the pop animation.
local function ensureScale(obj)
	local s = obj:FindFirstChild("Scale")
	if not s or not s:IsA("UIScale") then
		s = Instance.new("UIScale")
		s.Name = "Scale"
		s.Scale = 1
		s.Parent = obj
	end
	return s
end

local function popButton(b)
	if not b or not b.Parent then
		return
	end
	local s = ensureScale(b)
	s.Scale = 0.88
	TweenService:Create(s, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function popLabel(label, amount)
	if not label or not label.Parent then
		return
	end
	local s = ensureScale(label)
	s.Scale = amount or 1.12
	TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function pressButton(b, down)
	local s = ensureScale(b)
	local target = down and 0.94 or 1
	TweenService
		:Create(
			s,
			TweenInfo.new(down and 0.05 or 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = target }
		)
		:Play()
end

-- Button look per style and state, from GuiTheme.Look (normal, hovered, active, disabled, rare).
local function applyButtonStyle(b, style, enabled)
	local enabledNow = enabled ~= false
	local stateName = "normal"
	if not enabledNow then
		stateName = "disabled"
	elseif b:GetAttribute("Pressed") == true then
		stateName = "active"
	elseif b:GetAttribute("Hovered") == true then
		stateName = "hovered"
	end
	local c = GuiTheme.buttonColors(style, stateName)
	local grad = b:FindFirstChild("Gradient")
	local stroke = b:FindFirstChild("Stroke")
	local label = b:FindFirstChild("Label")
	local iconBox = b:FindFirstChild("IconBox")
	if grad then
		grad.Color = ColorSequence.new(c.top, c.bottom)
	end
	if stroke then
		stroke.Color = c.edge
		stroke.Transparency = c.edgeTransparency
	end
	if label then
		label.TextColor3 = c.label
	end
	if iconBox then
		iconBox.BackgroundTransparency = if enabledNow then 0.1 else 0.45
	end
	for _, child in ipairs(b:GetChildren()) do
		if child:IsA("Frame") and string.sub(child.Name, 1, 4) == "Tick" then
			child.BackgroundColor3 = c.accent
			child.BackgroundTransparency = if enabledNow then 0.05 else 0.3
		end
	end
	b:SetAttribute("Enabled", enabledNow)
	b:SetAttribute("LookState", stateName)
end

-- Button builder.
-- opts: style, icon (emoji glyph), iconOnly, badgeText, badgeColor, labelSize, minLabelSize,
--       fontFace, charWidth, radius, pill, shadow, enabled (false = disabled look), onClick, name2.
local function newButton(parent, name, text, pos, size, anchorPoint, opts)
	opts = opts or {}
	anchorPoint = anchorPoint or Vector2.new(0, 0)
	local style = opts.style or "primary"
	-- System window look: every button is a sharp-cornered glass window with corner ticks.
	local radius = L.cornerRadius
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.Position = pos
	b.Size = size
	b.AnchorPoint = anchorPoint
	b.BackgroundColor3 = CARD_FILL
	b.BorderSizePixel = 0
	b.Parent = parent
	addCorner(b, radius)
	local stroke = addStroke(b, opts.strokeThickness or D.Hairline, L.edge, L.cardEdgeTransparency)
	stroke.Name = "Stroke"
	addGradient(b, L.glassTop, L.glassBottom, 90)
	addSystemTicks(b, nil, L.tickSmall, L.tickThin, 0.12)

	local btnW = size.X.Offset
	local btnH = size.Y.Offset
	local labelW, labelX
	local iconSize = opts.iconSize or math.clamp(btnH - 18, 20, 30)
	if opts.icon and not opts.iconOnly then
		local iconBox =
			glassCard(b, "IconBox", UDim2.fromOffset(7, 0), UDim2.fromOffset(iconSize, iconSize), Vector2.new(0, 0.5), {
				radius = 8,
				color = P.bgInner,
				transparency = 0.1,
				stroke = P.cyan,
				strokeTransparency = 0.65,
				strokeThickness = 1,
			})
		iconBox.Position = UDim2.new(0, 7, 0.5, 0)
		local glyph = makeLabel(
			iconBox,
			"Glyph",
			opts.icon,
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromScale(0.82, 0.82),
			Vector2.new(0.5, 0.5),
			FONT_BODY,
			14,
			WHITE
		)
		fitLabel(glyph, iconSize - 4, iconSize - 4, math.floor(iconSize * 0.62), 9, 0.9)
		labelX = iconSize + 13
		labelW = math.max(24, btnW - labelX - 8)
	else
		labelX = 8
		labelW = math.max(24, btnW - 16)
	end
	local labelH = math.max(12, btnH - 12)
	local label = makeLabel(
		b,
		"Label",
		text or "",
		UDim2.new(0, labelX, 0.5, 0),
		UDim2.fromOffset(labelW, labelH),
		Vector2.new(0, 0.5),
		opts.fontFace or FONT_HEADING,
		opts.labelSize or T.Button,
		WHITE,
		(opts.icon and not opts.iconOnly) and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
	)
	fitLabel(
		label,
		labelW,
		labelH,
		math.max(MIN_TEXT_SIZE, opts.labelSize or T.Button),
		math.max(MIN_TEXT_SIZE, opts.minLabelSize or MIN_TEXT_SIZE),
		opts.charWidth or GuiTheme.TextFit.HeadingCharWidth
	)

	if opts.badgeText then
		local badge = Instance.new("Frame")
		badge.Name = "Badge"
		local bw = math.max(28, 12 + #tostring(opts.badgeText) * 8)
		badge.Size = UDim2.fromOffset(bw, 18)
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -4, 0, 4)
		badge.BackgroundColor3 = opts.badgeColor or P.cyan
		badge.BorderSizePixel = 0
		badge.Parent = b
		addCorner(badge, L.cornerRadiusTiny)
		local badgeText = makeLabel(
			badge,
			"BadgeText",
			tostring(opts.badgeText),
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromScale(1, 1),
			Vector2.new(0.5, 0.5),
			FONT_BODY_BOLD,
			10,
			P.ink
		)
		fitLabel(badgeText, bw - 6, 14, 10, 7, 0.52)
	end

	applyButtonStyle(b, style, opts.enabled ~= false)

	-- Hover and press only change colours (no tween); the press scale stays on the existing UIScale.
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Enabled") ~= false then
			b:SetAttribute("Hovered", true)
			applyButtonStyle(b, style, true)
		end
	end)
	b.MouseButton1Down:Connect(function()
		pressButton(b, true)
		if b:GetAttribute("Enabled") ~= false then
			b:SetAttribute("Pressed", true)
			applyButtonStyle(b, style, true)
		end
	end)
	b.MouseButton1Up:Connect(function()
		pressButton(b, false)
		if b:GetAttribute("Pressed") == true then
			b:SetAttribute("Pressed", false)
			applyButtonStyle(b, style, b:GetAttribute("Enabled") ~= false)
		end
	end)
	b.MouseLeave:Connect(function()
		pressButton(b, false)
		b:SetAttribute("Hovered", false)
		if b:GetAttribute("Pressed") == true then
			b:SetAttribute("Pressed", false)
		end
		applyButtonStyle(b, style, b:GetAttribute("Enabled") ~= false)
	end)
	b.Activated:Connect(function()
		sfx("ui_click")
		if opts.onClick then
			opts.onClick()
		end
	end)
	return b
end

-- ===== Root: 390 px phone canvas fitted to the viewport with one UIScale =====
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.BorderSizePixel = 0
root.Position = UDim2.fromOffset(0, 0)
root.Size = UDim2.fromOffset(D.Width, D.Height)
root.Parent = hud
local rootScale = Instance.new("UIScale")
rootScale.Name = "HudScale"
rootScale.Scale = 1
rootScale.Parent = root

local virtualW, virtualH = D.Width, D.Height
local hudScale = 1
local function updateRootScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local vw, vh, s = GuiTheme.virtualSize(vp.X, vp.Y)
	local changed = math.abs(vw - virtualW) > 0.5 or math.abs(vh - virtualH) > 0.5 or math.abs(s - hudScale) > 0.001
	rootScale.Scale = s
	root.Size = UDim2.fromOffset(vw, vh)
	virtualW, virtualH = vw, vh
	hudScale = s
	if changed and relayout then
		relayout()
	end
end
updateRootScale()
task.spawn(function()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateRootScale)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		updateRootScale()
		local cam2 = workspace.CurrentCamera
		if cam2 then
			cam2:GetPropertyChangedSignal("ViewportSize"):Connect(updateRootScale)
		end
	end)
end)

-- ===== Top bar: slim Speed + currency bar with the settings gear =====
addShadow(
	root,
	"TopBar_Shadow",
	UDim2.new(0, D.Margin, 0, D.TopBarY),
	UDim2.new(1, -D.Margin * 2, 0, D.TopBarHeight),
	Vector2.new(0, 0),
	18,
	4
)
local topBar = glassCard(
	root,
	"TopBar",
	UDim2.new(0, D.Margin, 0, D.TopBarY),
	UDim2.new(1, -D.Margin * 2, 0, D.TopBarHeight),
	Vector2.new(0, 0),
	{
		radius = 18,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.25,
		strokeThickness = D.Hairline,
	}
)

-- Speed chip: icon, SPEED caption, big value, round "+" (opens Speed and upgrades).
local speedChip =
	glassCard(topBar, "SpeedChip", UDim2.new(0, 6, 0, 5), UDim2.new(0.42, -8, 1, -10), Vector2.new(0, 0), {
		radius = 14,
		color = P.bgInner,
		transparency = 0.15,
		stroke = P.cyan,
		strokeTransparency = 0.55,
		strokeThickness = 1,
	})
local speedIcon =
	glassCard(speedChip, "SpeedIcon", UDim2.fromOffset(5, 0), UDim2.fromOffset(32, 32), Vector2.new(0, 0.5), {
		radius = 10,
		color = P.bgChip,
		transparency = 0,
		stroke = P.cyan,
		strokeTransparency = 0.4,
		strokeThickness = 1,
	})
speedIcon.Position = UDim2.new(0, 5, 0.05, 0)
speedIcon.Size = UDim2.new(0, 32, 0, 32)
local speedGlyph = makeLabel(
	speedIcon,
	"Glyph",
	"👟",
	UDim2.fromScale(0.5, 0.5),
	UDim2.fromScale(0.8, 0.8),
	Vector2.new(0.5, 0.5),
	FONT_BODY,
	14,
	WHITE
)
fitLabel(speedGlyph, 26, 26, 17, 10, 0.9)
makeLabel(
	speedChip,
	"SpeedCaption",
	"SPEED",
	UDim2.new(0, 43, 0, 4),
	UDim2.new(0, 60, 0, 16),
	Vector2.new(0, 0),
	FONT_HEADING,
	MIN_TEXT_SIZE,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
local speedValue = makeLabel(
	speedChip,
	"SpeedValue",
	"0",
	UDim2.new(0, 43, 0, 18),
	UDim2.new(1, -86, 0, 28),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	T.ChipValue,
	WHITE,
	Enum.TextXAlignment.Left
)
fitLabel(speedValue, 64, 28, T.ChipValue, 12, 0.54)
local speedPlus =
	newButton(speedChip, "SpeedPlus", "+", UDim2.new(1, -4, 0.5, 0), UDim2.fromOffset(32, 32), Vector2.new(1, 0.5), {
		style = "primary",
		radius = 100,
		labelSize = 16,
		minLabelSize = 12,
		strokeThickness = 1.2,
		onClick = function()
			openPanel("treadmill")
		end,
	})

-- Currency chip: icon, money value, income per second, optional helper income line.
local cashChip =
	glassCard(topBar, "CashChip", UDim2.new(0.42, 2, 0, 5), UDim2.new(0.58, -48, 1, -10), Vector2.new(0, 0), {
		radius = 14,
		color = P.bgInner,
		transparency = 0.15,
		stroke = P.blue,
		strokeTransparency = 0.5,
		strokeThickness = 1,
	})
local cashIcon = glassCard(cashChip, "CashIcon", UDim2.new(0, 5, 0, 9), UDim2.fromOffset(32, 32), Vector2.new(0, 0), {
	radius = 10,
	color = P.bgChip,
	transparency = 0,
	stroke = P.blue,
	strokeTransparency = 0.4,
	strokeThickness = 1,
})
local cashGlyph = makeLabel(
	cashIcon,
	"Glyph",
	"💵",
	UDim2.fromScale(0.5, 0.5),
	UDim2.fromScale(0.8, 0.8),
	Vector2.new(0.5, 0.5),
	FONT_BODY,
	14,
	WHITE
)
fitLabel(cashGlyph, 26, 26, 17, 10, 0.9)
local cashValue = makeLabel(
	cashChip,
	"CashValue",
	"$0",
	UDim2.new(0, 43, 0, 3),
	UDim2.new(1, -48, 0, 25),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	20,
	WHITE,
	Enum.TextXAlignment.Left
)
fitLabel(cashValue, 90, 25, 20, 11, 0.54)
local incomeValue = makeLabel(
	cashChip,
	"IncomeValue",
	"+$0/s",
	UDim2.new(0, 43, 0, 24),
	UDim2.new(1, -48, 0, 14),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	MIN_TEXT_SIZE,
	P.green,
	Enum.TextXAlignment.Left
)
fitLabel(incomeValue, 92, 14, 12, 12, 0.52)
local helperIncomeValue = makeLabel(
	cashChip,
	"HelperIncomeValue",
	"",
	UDim2.new(0, 43, 0, 37),
	UDim2.new(1, -48, 0, 12),
	Vector2.new(0, 0),
	FONT_BODY,
	MIN_TEXT_SIZE,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
fitLabel(helperIncomeValue, 92, 12, 12, 12, 0.52)
helperIncomeValue.Visible = false

local settingsButton =
	newButton(topBar, "SmallButton", "⚙", UDim2.new(1, -6, 0.5, 0), UDim2.fromOffset(36, 36), Vector2.new(1, 0.5), {
		style = "secondary",
		radius = 100,
		labelSize = 17,
		minLabelSize = 11,
		strokeThickness = 1.2,
		onClick = function()
			openPanel("settings")
		end,
	})
settingsButton.Label.FontFace = FONT_BODY
settingsButton.Label.Text = "⚙"

-- ===== Action grid: seven big glass buttons, 4 x 2 portrait / 7 x 1 landscape =====
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.BackgroundTransparency = 1
actions.Position = UDim2.fromOffset(D.Margin, D.ActionsY)
actions.Size = UDim2.fromOffset(D.Width - D.Margin * 2, D.ActionHeight * 2 + D.ActionGap)
actions.Parent = root
local ACTION_BUTTON_ORDER =
	{ "PackButton", "UnitsButton", "DailyButton", "InvButton", "ShopButton", "IndexButton", "RebirthButton" }
local actionW = math.floor((D.Width - D.Margin * 2 - D.ActionGap * (D.ActionCols - 1)) / D.ActionCols)

local function actionPos(col, row)
	return UDim2.fromOffset((col - 1) * (actionW + D.ActionGap), (row - 1) * (D.ActionHeight + D.ActionGap))
end

newButton(
	actions,
	"PackButton",
	"PACK",
	actionPos(1, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "primary",
		icon = "🎴",
		labelSize = 12,
		shadow = true,
		onClick = function()
			openPanel("pack")
		end,
	}
)
newButton(
	actions,
	"UnitsButton",
	"UNITS",
	actionPos(2, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "🃏",
		labelSize = 12,
		shadow = true,
		onClick = function()
			openPanel("units")
		end,
	}
)
local dailyButton = newButton(
	actions,
	"DailyButton",
	"DAILY",
	actionPos(3, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "🎯",
		labelSize = 11,
		shadow = true,
		onClick = function()
			openPanel("daily")
		end,
	}
)
local dailyDot = Instance.new("Frame")
dailyDot.Name = "DailyDot"
dailyDot.AnchorPoint = Vector2.new(1, 0)
dailyDot.Position = UDim2.new(1, -6, 0, 6)
dailyDot.Size = UDim2.fromOffset(11, 11)
dailyDot.BackgroundColor3 = P.green
dailyDot.BorderSizePixel = 0
dailyDot.Visible = false
dailyDot.ZIndex = 12
dailyDot.Parent = dailyButton
addCorner(dailyDot, 100)
local invButton = newButton(
	actions,
	"InvButton",
	"INV",
	actionPos(4, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "🎒",
		labelSize = 12,
		shadow = true,
		badgeText = "0",
		onClick = function()
			openPanel("inv")
		end,
	}
)
invButton.Badge.Visible = false
newButton(
	actions,
	"ShopButton",
	"SHOP",
	actionPos(1, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "🛒",
		labelSize = 12,
		badgeText = "FREE",
		badgeColor = P.green,
		shadow = true,
		onClick = function()
			openPanel("shop")
		end,
	}
)
local indexButton = newButton(
	actions,
	"IndexButton",
	"INDEX",
	actionPos(2, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "📚",
		labelSize = 12,
		badgeText = "0",
		shadow = true,
		onClick = function()
			openPanel("index")
		end,
	}
)
newButton(
	actions,
	"RebirthButton",
	"REBIRTH",
	actionPos(3, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "danger",
		icon = "🔄",
		labelSize = 11,
		shadow = true,
		onClick = function()
			openPanel("rebirth")
		end,
	}
)

-- ===== Utility row: Slow Mode, Friend Boost, x2 =====
local slowRow = glassCard(
	root,
	"SlowMode",
	UDim2.new(0, D.Margin, 0, D.UtilityY),
	UDim2.fromOffset(150, D.UtilityHeight),
	Vector2.new(0, 0),
	{
		radius = 100,
		top = P.bgChip,
		bottom = P.bgDeep,
		stroke = P.blue,
		strokeTransparency = 0.5,
		strokeThickness = 1,
	}
)
-- SLOW MODE is a graphics-only performance toggle. The client publishes the state as a player
-- attribute (SlowModeClient applies the graphics profile); walk speed is never changed.
local slowMode = player:GetAttribute("SlowMode") == true
local slowSwitch =
	newButton(slowRow, "SlowSwitch", "", UDim2.fromOffset(7, 6), UDim2.fromOffset(52, 26), Vector2.new(0, 0), {
		style = "glass",
		pill = true,
		strokeThickness = 1.2,
		labelSize = 12,
		minLabelSize = 12,
		onClick = function()
			changeSlowMode(not slowMode)
		end,
	})
do
	local knob = glassCard(slowSwitch, "Knob", UDim2.fromOffset(2, 2), UDim2.fromOffset(22, 22), Vector2.new(0, 0), {
		radius = 100,
		color = P.dim,
		transparency = 0,
		stroke = P.white,
		strokeTransparency = 0.55,
		strokeThickness = 1,
	})
	knob.ZIndex = 2
end
syncSlowModeUi = function()
	local knob = slowSwitch:FindFirstChild("Knob")
	if knob then
		local switchW = slowSwitch.Size.X.Offset
		local knobW = knob.Size.X.Offset
		knob.Position = slowMode and UDim2.fromOffset(math.max(2, switchW - knobW - 2), 2) or UDim2.fromOffset(2, 2)
		knob.BackgroundColor3 = slowMode and P.cyan or P.dim
	end
	applyButtonStyle(slowSwitch, "glass", true)
	local grad = slowSwitch:FindFirstChild("Gradient")
	if grad then
		grad.Color = slowMode and ColorSequence.new(P.cyan, P.blue) or ColorSequence.new(P.bgCard, P.bgMid)
	end
end
syncSlowModeUi()
player:SetAttribute("SlowMode", slowMode)
slowRow.Visible = HUD_FEATURES.SlowMode
makeLabel(
	slowRow,
	"SlowLabel",
	"SLOW MODE",
	UDim2.new(0, 66, 0, 0),
	UDim2.new(1, -72, 1, 0),
	Vector2.new(0, 0),
	FONT_HEADING,
	MIN_TEXT_SIZE,
	P.text,
	Enum.TextXAlignment.Left
)

local friendRow = glassCard(
	root,
	"FriendRow",
	UDim2.new(0, D.Margin + 156, 0, D.UtilityY),
	UDim2.fromOffset(146, D.UtilityHeight),
	Vector2.new(0, 0),
	{
		radius = 100,
		top = P.bgChip,
		bottom = P.bgDeep,
		stroke = P.blue,
		strokeTransparency = 0.5,
		strokeThickness = 1,
	}
)
local friendLabel = makeLabel(
	friendRow,
	"FriendLabel",
	"FRIEND BOOST +0%",
	UDim2.new(0, 10, 0, 0),
	UDim2.new(1, -56, 1, 0),
	Vector2.new(0, 0),
	FONT_HEADING,
	MIN_TEXT_SIZE,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
fitLabel(friendLabel, 86, 30, 12, 12, 0.7)
newButton(friendRow, "FriendPlus", "+", UDim2.new(1, -5, 0.5, 0), UDim2.fromOffset(44, 44), Vector2.new(1, 0.5), {
	style = "primary",
	radius = 100,
	labelSize = 15,
	minLabelSize = 12,
	strokeThickness = 1.2,
	onClick = function()
		toast("Friend Boost comes later.")
	end,
})
friendRow.Visible = HUD_FEATURES.FriendBoost

local x2Button = newButton(
	root,
	"X2Button",
	"x2",
	UDim2.new(0, D.Margin + 308, 0, D.UtilityY),
	UDim2.fromOffset(46, D.UtilityHeight),
	Vector2.new(0, 0),
	{
		style = "purple",
		pill = true,
		labelSize = 12,
		minLabelSize = 12,
		shadow = true,
		onClick = function()
			toast("x2 boost comes later.")
		end,
	}
)
x2Button.Label.Position = UDim2.new(0, 12, 0.5, 0)
x2Button.Label.Size = UDim2.new(1, -16, 1, -10)
x2Button.Label.TextXAlignment = Enum.TextXAlignment.Right
local x2Glyph = makeLabel(
	x2Button,
	"Glyph",
	"⭐",
	UDim2.new(0, 6, 0.5, 0),
	UDim2.fromOffset(16, 16),
	Vector2.new(0, 0.5),
	FONT_BODY,
	10,
	WHITE
)
x2Button.Visible = HUD_FEATURES.X2Boost

-- ===== Status row: restock + daily timers, and the Bat / Trap tool cards =====
local function timerRow(name, icon, caption, yOffset)
	local f = glassCard(
		root,
		name,
		UDim2.new(0, D.Margin, 0, D.StatusY + yOffset),
		UDim2.fromOffset(174, 46),
		Vector2.new(0, 0),
		{
			radius = 10,
			top = P.bgCard,
			bottom = P.bgChip,
			stroke = P.blue,
			strokeTransparency = 0.55,
			strokeThickness = 1,
		}
	)
	local ic = makeLabel(
		f,
		"Icon",
		icon,
		UDim2.fromOffset(6, 0),
		UDim2.fromOffset(22, 46),
		Vector2.new(0, 0),
		FONT_BODY,
		13,
		WHITE
	)
	fitLabel(ic, 22, 22, 15, 12, 0.9)
	makeLabel(
		f,
		"Caption",
		caption,
		UDim2.new(0, 32, 0, 3),
		UDim2.new(1, -38, 0, 17),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	local value = makeLabel(
		f,
		"TimerValue",
		"In 0m 0s",
		UDim2.new(0, 32, 0, 20),
		UDim2.new(1, -38, 0, 22),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		WHITE,
		Enum.TextXAlignment.Left
	)
	fitLabel(value, 126, 22, 12, 12, 0.52)
	return f
end
local timerRow1 = timerRow("TimerRow1", "🎁", "RESTOCK", 0)
local timerRow2 = timerRow("TimerRow2", "🌙", "DAILY", 50)
timerRow1.Visible = HUD_FEATURES.RestockTimer
timerRow2.Visible = HUD_FEATURES.DailyTimer

local toolsFrame = Instance.new("Frame")
toolsFrame.Name = "Tools"
toolsFrame.BackgroundTransparency = 1
toolsFrame.Position = UDim2.new(0, D.Margin + 192, 0, D.StatusY)
toolsFrame.Size = UDim2.fromOffset(174, D.StatusHeight)
toolsFrame.Parent = root
for i, info in ipairs({ { "1", "Bat", "🏏" }, { "2", "Trap (3x)", "⚙" } }) do
	local slot = glassCard(
		toolsFrame,
		"Slot" .. info[1],
		UDim2.fromOffset((i - 1) * 90, 0),
		UDim2.fromOffset(84, D.StatusHeight),
		Vector2.new(0, 0),
		{
			radius = 10,
			top = P.bgCard,
			bottom = P.bgChip,
			stroke = P.blue,
			strokeTransparency = 0.55,
			strokeThickness = 1,
		}
	)
	local numPill = glassCard(slot, "NumberPill", UDim2.fromOffset(4, 4), UDim2.fromOffset(20, 16), Vector2.new(0, 0), {
		radius = 100,
		color = P.cyan,
		transparency = 0,
		stroke = false,
	})
	local num = makeLabel(
		slot,
		"Number",
		info[1],
		UDim2.fromOffset(4, 4),
		UDim2.fromOffset(20, 16),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		P.ink,
		Enum.TextXAlignment.Center,
		2
	)
	numPill:FindFirstChildOfClass("UIStroke"):Destroy()
	numPill.BackgroundColor3 = P.cyan
	local glyph = makeLabel(
		slot,
		"Glyph",
		info[3],
		UDim2.fromScale(0.5, 0.42),
		UDim2.fromOffset(28, 28),
		Vector2.new(0.5, 0.5),
		FONT_BODY,
		16,
		WHITE
	)
	fitLabel(glyph, 26, 26, 20, 11, 0.9)
	local toolName = makeLabel(
		slot,
		"ToolName",
		string.upper(info[2]),
		UDim2.new(0, 2, 1, -20),
		UDim2.new(1, -4, 0, 16),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.text
	)
	fitLabel(toolName, 78, 16, 12, 12, 0.68)
end
toolsFrame.Visible = HUD_FEATURES.Tools

-- ===== First-goal card: compact HUD card that hides once both first goals are done =====
local goalCard = glassCard(
	root,
	"GoalCard",
	UDim2.new(0, D.Margin, 0, FH.GoalY),
	UDim2.fromOffset(D.Width - D.Margin * 2, FH.GoalHeight),
	Vector2.new(0, 0),
	{
		radius = 12,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.35,
		strokeThickness = 1,
	}
)
local goalTitle = makeLabel(
	goalCard,
	"GoalTitle",
	"",
	UDim2.fromOffset(14, 7),
	UDim2.new(1, -28, 0, 20),
	Vector2.new(0, 0),
	FONT_HEADING,
	MIN_TEXT_SIZE,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
fitLabel(goalTitle, D.Width - D.Margin * 2 - 28, 20, 12, 12, 0.68)
local goalDetail = makeLabel(
	goalCard,
	"GoalDetail",
	"",
	UDim2.fromOffset(14, 26),
	UDim2.new(1, -28, 0, 18),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	MIN_TEXT_SIZE,
	WHITE,
	Enum.TextXAlignment.Left
)
fitLabel(goalDetail, D.Width - D.Margin * 2 - 28, 18, 12, 12, 0.52)
local goalBarBack = glassCard(
	goalCard,
	"GoalBar",
	UDim2.fromOffset(14, FH.GoalBarY),
	UDim2.new(1, -28, 0, FH.GoalBarHeight),
	Vector2.new(0, 0),
	{
		radius = 100,
		color = P.bgInner,
		stroke = P.blue,
		strokeTransparency = 0.5,
		strokeThickness = 1,
	}
)
local goalBarFill = Instance.new("Frame")
goalBarFill.Name = "Fill"
goalBarFill.Size = UDim2.fromScale(0, 1)
goalBarFill.BackgroundColor3 = CARD_FILL
goalBarFill.BorderSizePixel = 0
goalBarFill.Parent = goalBarBack
addCorner(goalBarFill, 100)
addGradient(goalBarFill, P.cyan, P.blue, 0)
local lastGoal = FirstHelpLogic.goalInfo(nil)
local function updateGoalCard()
	local guideStep = tonumber(player:GetAttribute("GuideStep")) or 0
	-- On small phones the goal card shares the space where the hatch prompt appears; hide it then.
	local promptUp = player:GetAttribute("HatchPrompt") == true or player:GetAttribute("CarryingCardId") ~= nil
	local showGoal = lastGoal.visible == true and guideStep == 0 and not promptUp
	goalCard.Visible = showGoal
	if showGoal then
		goalTitle.Text = lastGoal.title or ""
		fitLabel(goalTitle, D.Width - D.Margin * 2 - 28, 20, 12, 12, 0.68)
		goalDetail.Text = lastGoal.detail or ""
		fitLabel(goalDetail, D.Width - D.Margin * 2 - 28, 18, 12, 12, 0.52)
		goalBarFill.Size = UDim2.fromScale(math.clamp(tonumber(lastGoal.progress) or 0, 0, 1), 1)
	end
end
player:GetAttributeChangedSignal("GuideStep"):Connect(updateGoalCard)
player:GetAttributeChangedSignal("HatchPrompt"):Connect(updateGoalCard)
player:GetAttributeChangedSignal("CarryingCardId"):Connect(updateGoalCard)
updateGoalCard()

-- ===== Toast area =====
local TOAST_HEIGHT = math.max(D.ToastHeight, 42)
local toastLabel = makeLabel(
	root,
	"Toast",
	"",
	UDim2.new(0.5, 0, 0, D.ToastY),
	UDim2.fromOffset(math.min(D.ToastWidth, D.Width - D.Margin * 2), TOAST_HEIGHT),
	Vector2.new(0.5, 0),
	FONT_BODY_BOLD,
	13,
	WHITE
)
toastLabel.BackgroundColor3 = P.bgMid
toastLabel.BackgroundTransparency = 0.06
toastLabel.BorderSizePixel = 0
toastLabel.ZIndex = 5
toastLabel.TextWrapped = true
addCorner(toastLabel, L.cornerRadius)
addStroke(toastLabel, 1.4, L.edge, 0.08)
local toastPad = Instance.new("UIPadding")
toastPad.PaddingLeft = UDim.new(0, 16)
toastPad.PaddingRight = UDim.new(0, 16)
toastPad.Parent = toastLabel
fitLabel(toastLabel, math.min(D.ToastWidth, D.Width - D.Margin * 2) - 32, TOAST_HEIGHT - 8, 13, 12, 0.52)
toastLabel.Visible = false
local toastToken = 0
toast = function(text)
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = text
	fitLabel(toastLabel, math.min(D.ToastWidth, virtualW - D.Margin * 2) - 32, TOAST_HEIGHT - 8, 13, 12, 0.52)
	toastLabel.Visible = true
	popButton(toastLabel)
	task.delay(D.ToastSeconds, function()
		if toastToken == myToken then
			toastLabel.Visible = false
		end
	end)
end

-- ===== Auto SLOW MODE hint + FPS meter (0.44.0 perf pass) =====
-- One meter state, one hint state per session. The sampler only runs while the meter is on
-- or the hint is still undecided; after the player answers it stops (no per-frame work).
local perfHint = PerfLogic.newHint()
local perfMeter = PerfLogic.newMeter()
local fpsMeterOn = false
local fpsValueLabel: TextLabel? = nil
local fpsToggleButton: TextButton? = nil
local perfSamplerConn: RBXScriptConnection? = nil

local slowHint = Instance.new("Frame")
slowHint.Name = "SlowModeHint"
slowHint.BackgroundColor3 = P.bgMid
slowHint.BackgroundTransparency = 0.04
slowHint.BorderSizePixel = 0
slowHint.Visible = false
slowHint.ZIndex = 12
slowHint.Parent = root
addCorner(slowHint, L.cornerRadius)
addStroke(slowHint, 1.4, L.edge, 0.08)
local slowHintTitle = makeLabel(
	slowHint,
	"SlowHintTitle",
	PerfLogic.HintText,
	UDim2.fromOffset(12, 6),
	UDim2.new(1, -24, 0, 28),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	12,
	P.text,
	Enum.TextXAlignment.Left,
	13
)
slowHintTitle.TextWrapped = true
local slowHintOn: TextButton? = nil
local slowHintOff: TextButton? = nil

local function hideSlowHint()
	slowHint.Visible = false
end

local function stopPerfSampler()
	if perfSamplerConn then
		perfSamplerConn:Disconnect()
		perfSamplerConn = nil
	end
end

local function ensurePerfSampler()
	if not PerfLogic.needsSampler(perfHint, fpsMeterOn, slowMode) then
		stopPerfSampler()
		return
	end
	if perfSamplerConn then
		return
	end
	perfMeter = PerfLogic.newMeter()
	perfSamplerConn = RunService.Heartbeat:Connect(function(dt: number)
		local fps = PerfLogic.markFrame(perfMeter, dt)
		if fps == nil then
			return
		end
		if fpsValueLabel then
			fpsValueLabel.Text = PerfLogic.meterText(fps, slowMode)
		end
		if PerfLogic.feedHint(perfHint, fps, slowMode) then
			slowHint.Visible = true
		end
	end)
end

slowHintOn = newButton(
	slowHint,
	"SlowHintOn",
	PerfLogic.HintOnText,
	UDim2.fromOffset(10, 40),
	UDim2.new(0.6, -14, 0, 44),
	Vector2.new(0, 0),
	{
		style = "primary",
		radius = 10,
		labelSize = 12,
		minLabelSize = 12,
		onClick = function()
			if PerfLogic.answerHint(perfHint, "on") then
				hideSlowHint()
				if not slowMode then
					changeSlowMode(true)
				end
				ensurePerfSampler()
			end
		end,
	}
)
slowHintOff = newButton(
	slowHint,
	"SlowHintOff",
	PerfLogic.HintOffText,
	UDim2.new(0.6, -2, 0, 40),
	UDim2.new(0.4, -10, 0, 44),
	Vector2.new(0, 0),
	{
		style = "secondary",
		radius = 10,
		labelSize = 12,
		minLabelSize = 12,
		onClick = function()
			if PerfLogic.answerHint(perfHint, "off") then
				hideSlowHint()
				ensurePerfSampler()
			end
		end,
	}
)

local function setFpsMeter(enabled: boolean)
	fpsMeterOn = enabled == true
	if fpsToggleButton then
		fpsToggleButton.Text = if fpsMeterOn then "ON" else "OFF"
	end
	ensurePerfSampler()
end

-- ===== Panel shell =====
local overlay = Instance.new("Frame")
overlay.Name = "PanelOverlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(2, 8, 18)
overlay.BackgroundTransparency = 0.35
overlay.BorderSizePixel = 0
overlay.Active = true
overlay.Visible = false
overlay.Parent = hud

local panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
local panelShadow = Instance.new("Frame")
panelShadow.Name = "PanelShadow"
panelShadow.AnchorPoint = Vector2.new(0.5, 0.5)
panelShadow.Position = UDim2.fromScale(0.5, 0.5)
panelShadow.Size = UDim2.fromOffset(panelW + 4, panelH + 4)
panelShadow.BackgroundColor3 = P.shadow
panelShadow.BackgroundTransparency = L.shadowTransparency
panelShadow.BorderSizePixel = 0
panelShadow.Parent = overlay
addCorner(panelShadow, L.cornerRadius)

local panelGlow = Instance.new("Frame")
panelGlow.Name = "PanelGlow"
panelGlow.AnchorPoint = Vector2.new(0.5, 0.5)
panelGlow.Position = UDim2.fromScale(0.5, 0.5)
panelGlow.Size = UDim2.fromOffset(panelW + 8, panelH + 8)
panelGlow.BackgroundColor3 = L.edge
panelGlow.BackgroundTransparency = L.glowTransparency
panelGlow.BorderSizePixel = 0
panelGlow.Parent = overlay
addCorner(panelGlow, L.cornerRadius)

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(panelW, panelH)
panel.BackgroundColor3 = CARD_FILL
panel.BorderSizePixel = 0
panel.Parent = overlay
addCorner(panel, L.cornerRadius)
local panelStroke = addStroke(panel, D.Hairline, L.edge, L.edgeTransparency)
addGradient(panel, L.glassTop, L.glassBottom, 90)
addSystemTicks(panel, L.edge, 14, L.tickThickness, 0.05)
addSystemScanlines(panel, panelH)
local panelScale = Instance.new("UIScale")
panelScale.Name = "Scale"
panelScale.Scale = 1
panelScale.Parent = panel

local headerStrip = Instance.new("Frame")
headerStrip.Name = "HeaderStrip"
headerStrip.Size = UDim2.new(1, 0, 0, D.PanelHeader)
headerStrip.BackgroundColor3 = CARD_FILL
headerStrip.BorderSizePixel = 0
headerStrip.ZIndex = 2
headerStrip.Parent = panel
addCorner(headerStrip, L.cornerRadius)
local headerGradient = addGradient(headerStrip, L.headerTop, L.headerBottom, 90)
local headerLine = Instance.new("Frame")
headerLine.Name = "HeaderLine"
headerLine.Size = UDim2.new(1, 0, 0, 2)
headerLine.Position = UDim2.new(0, 0, 1, -2)
headerLine.BackgroundColor3 = CARD_FILL
headerLine.BorderSizePixel = 0
headerLine.ZIndex = 3
headerLine.Parent = headerStrip
addGradient(headerLine, L.headerLineTop, L.headerLineBottom, 0)

local panelTitle = makeLabel(
	panel,
	"PanelTitle",
	"",
	UDim2.fromOffset(16, 0),
	UDim2.new(1, -70, 0, D.PanelHeader),
	Vector2.new(0, 0),
	FONT_HEADING,
	T.PanelTitle,
	WHITE,
	Enum.TextXAlignment.Left,
	3
)
local closeButton =
	newButton(panel, "CloseButton", "✕", UDim2.new(1, -8, 0, 7), UDim2.fromOffset(36, 36), Vector2.new(1, 0), {
		style = "secondary",
		radius = 100,
		labelSize = 14,
		minLabelSize = 10,
		strokeThickness = 1.2,
		onClick = function()
			closePanel()
		end,
	})
closeButton.ZIndex = 4
closeButton.Label.FontFace = FONT_BODY_BOLD

local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.Position = UDim2.fromOffset(14, D.PanelHeader + 8)
content.Size = UDim2.new(1, -28, 1, -(D.PanelHeader + 20))
content.BackgroundColor3 = P.bgInner
content.BackgroundTransparency = 0.2
content.BorderSizePixel = 0
content.ScrollBarThickness = GuiTheme.Units.ScrollBar
content.ScrollBarImageColor3 = P.cyan
content.ScrollBarImageTransparency = 0.25
content.CanvasSize = UDim2.new(0, 0, 0, 0)
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = panel
addCorner(content, L.cornerRadius)
addStroke(content, 1, L.edge, L.wellEdgeTransparency)
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, D.PanelRowGap)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = content
local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 8)
listPad.PaddingBottom = UDim.new(0, 8)
listPad.PaddingLeft = UDim.new(0, 8)
listPad.PaddingRight = UDim.new(0, 8)
listPad.Parent = content

local rowOrder = 0
local panelKind = nil
local panelSigNow = nil
local pendingPopName = nil
local unitSpinConn = nil
local unitsView = nil
local state = nil

local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("GuiObject") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") and not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	content.Visible = true
	if closeUnitsPanel then
		closeUnitsPanel()
	end
	if unitsView then
		unitsView.Visible = false
	end
	if unitSpinConn then
		unitSpinConn:Disconnect()
		unitSpinConn = nil
	end
	rowOrder = 0
end

-- Row inside the scrolling panel content. plain = true gives a bare layout block.
local function addRow(height, bg, plain)
	local f = Instance.new("Frame")
	f.Name = "Row"
	f.Size = UDim2.new(1, -20, 0, height)
	f.BorderSizePixel = 0
	rowOrder += 1
	f.LayoutOrder = rowOrder
	f.Parent = content
	if plain then
		f.BackgroundTransparency = 1
		return f
	end
	f.BackgroundColor3 = CARD_FILL
	f.BackgroundTransparency = L.cardTransparency
	addCorner(f, L.cornerRadius)
	addStroke(f, 1, L.edge, 0.55)
	addGradient(f, if bg then bg else L.States.normal.fillTop, L.glassBottom, 90)
	if height >= 44 then
		addSystemTicks(f, L.edge, L.tickSmall, L.tickThin, 0.2)
	end
	return f
end

local function colorBar(row, height, color)
	local bar = Instance.new("Frame")
	bar.Name = "ColorBar"
	bar.Size = UDim2.fromOffset(4, height - 12)
	bar.Position = UDim2.fromOffset(5, 6)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = row
	addCorner(bar, L.cornerRadiusTiny)
	return bar
end

-- Small section heading inside the panel ("FREE PACKS", "SELL DUPLICATES"...).
local function sectionRow(text, color, height)
	local rowHeight = math.max(24, height or 24)
	local row = addRow(rowHeight, nil, true)
	local label = makeLabel(
		row,
		"Section",
		string.upper(text),
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_HEADING,
		12,
		color or P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(label, 280, rowHeight, 12, 12, 0.68)
	return row
end

-- Segmented SPEED / UPGRADES tabs shown on both Speed panels.
local function addSpeedTabs(activeKind)
	local tabH = math.ceil(GuiLayout.touchTargetSize(38, hudScale))
	local row = addRow(tabH, nil, true)
	local function tab(name, text, kind, xScale, xOff, wScale, wOff)
		return newButton(
			row,
			name,
			text,
			UDim2.new(xScale, xOff, 0, 0),
			UDim2.new(wScale, wOff, 1, 0),
			Vector2.new(0, 0),
			{
				style = kind == activeKind and "primary" or "tab",
				fontFace = FONT_HEADING,
				labelSize = 11,
				minLabelSize = 8,
				radius = 10,
				onClick = function()
					if kind ~= activeKind then
						openPanel(kind, true)
					end
				end,
			}
		)
	end
	tab("TabSpeed", "SPEED", "treadmill", 0, 0, 0.5, -4)
	tab("TabUpgrades", "UPGRADES", "upgrades", 0.5, 4, 0.5, -4)
	return row
end

local function findButtonByName(name)
	if not name then
		return nil
	end
	local b = content:FindFirstChild(name, true)
	if b then
		return b
	end
	if unitsView then
		return unitsView:FindFirstChild(name, true)
	end
	return nil
end

local function panelSig(kind, st)
	st = st or {}
	if kind == "rebirth" then
		local ready = (st.speed or 0) >= GameConfig.RebirthSpeedRequired
		return tostring(ready) .. "|" .. tostring(st.rebirths or 0)
	elseif kind == "helpers" then
		local tier = GameLogic.helperTier(st)
		local can = ""
		for i = tier + 1, #GameConfig.Helpers do
			local cost = GameLogic.helperUpgradeCost(st, i) or 0
			can = can .. ((st.coins or 0) >= cost and "1" or "0")
		end
		return tier .. "|" .. can
	elseif kind == "upgrades" then
		local coins = st.coins or 0
		local sig = ""
		for _, name in ipairs(GameConfig.UpgradeOrder) do
			local level = GameLogic.upgradeLevel(st, name)
			local maxed = level >= GameLogic.upgradeMaxLevel(name)
			local cost = GameLogic.upgradeCost(name, level)
			sig = sig .. level .. ((not maxed and coins >= cost) and "1" or "0") .. ","
		end
		return sig .. ":" .. tostring(GameLogic.speedPerSecond(st))
	elseif kind == "treadmill" then
		local level = GameLogic.treadmillLevel(st)
		local cost = GameLogic.treadmillCost(level)
		local can = cost ~= nil and (st.coins or 0) >= cost
		return level .. "|" .. tostring(can) .. "|" .. tostring(GameLogic.speedPerSecond(st))
	elseif kind == "shop" then
		local dup = 0
		for _, u in ipairs(st.units or {}) do
			if type(u) == "table" then
				dup += 1
			end
		end
		return tostring(dup)
	end
	return nil
end

-- ===== UNITS panel: real 3D unit cards =====
unitsView = Instance.new("Frame")
unitsView.Name = "UnitsView"
unitsView.Position = UDim2.fromOffset(14, D.PanelHeader + 8)
unitsView.Size = UDim2.new(1, -28, 1, -(D.PanelHeader + 20))
unitsView.BackgroundTransparency = 1
unitsView.BorderSizePixel = 0
unitsView.Visible = false
unitsView.Parent = panel

local unitsHeader =
	glassCard(unitsView, "UnitsHeader", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 78), Vector2.new(0, 0), {
		radius = 10,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.55,
		strokeThickness = 1,
	})
local unitsTotalLabel = makeLabel(
	unitsHeader,
	"UnitsTotal",
	"TOTAL 0",
	UDim2.new(0, 12, 0, 5),
	UDim2.new(0.3, 0, 0, 20),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	13,
	WHITE,
	Enum.TextXAlignment.Left
)
local unitsShownLabel = makeLabel(
	unitsHeader,
	"UnitsShown",
	"SHOWN 0",
	UDim2.new(0.34, 0, 0, 5),
	UDim2.new(0.28, 0, 0, 20),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	13,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
local unitsIncomeLabel = makeLabel(
	unitsHeader,
	"UnitsIncome",
	"+$0/s",
	UDim2.new(0.62, 0, 0, 5),
	UDim2.new(0.38, -12, 0, 20),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	13,
	P.green,
	Enum.TextXAlignment.Right
)
for _, lbl in ipairs({ unitsTotalLabel, unitsShownLabel, unitsIncomeLabel }) do
	fitLabel(lbl, 100, 20, 13, 9, 0.52)
end
local unitsHint = makeLabel(
	unitsHeader,
	"UnitsHint",
	"Hidden units keep earning. Selling a duplicate pays 25% of its value and never removes your last copy.",
	UDim2.fromOffset(12, 29),
	UDim2.new(1, -24, 0, 26),
	Vector2.new(0, 0),
	FONT_BODY,
	10,
	P.muted,
	Enum.TextXAlignment.Left
)
unitsHint.TextWrapped = true
unitsHint.Size = UDim2.new(1, -24, 0, 38)
fitLabel(unitsHint, 300, 38, 12, 12, 0.5)

-- One shared preview card: a single ViewportFrame shows only the selected unit and slowly turns it.
local unitsPreviewCard =
	glassCard(unitsView, "UnitsPreviewCard", UDim2.fromOffset(0, 84), UDim2.new(1, 0, 0, 128), Vector2.new(0, 0), {
		radius = 10,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.blue,
		strokeTransparency = 0.65,
		strokeThickness = 1,
	})
local unitsPreviewViewport = Instance.new("ViewportFrame")
unitsPreviewViewport.Name = "UnitsPreview"
unitsPreviewViewport.Position = UDim2.fromOffset(8, 8)
unitsPreviewViewport.Size = UDim2.fromOffset(112, 112)
unitsPreviewViewport.BackgroundColor3 = P.bgInner
unitsPreviewViewport.BackgroundTransparency = 0.05
unitsPreviewViewport.BorderSizePixel = 0
unitsPreviewViewport.Parent = unitsPreviewCard
addCorner(unitsPreviewViewport, 8)
addStroke(unitsPreviewViewport, 1, P.cyan, 0.45)
local previewWorld = Instance.new("WorldModel")
previewWorld.Name = "World"
previewWorld.Parent = unitsPreviewViewport
local previewCam = Instance.new("Camera")
previewCam.Name = "Cam"
previewCam.FieldOfView = 36
previewCam.Parent = unitsPreviewViewport
unitsPreviewViewport.CurrentCamera = previewCam

local selectedName = makeLabel(
	unitsPreviewCard,
	"SelectedName",
	"SELECT A UNIT",
	UDim2.fromOffset(128, 8),
	UDim2.new(1, -140, 0, 24),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	14,
	WHITE,
	Enum.TextXAlignment.Left
)
selectedName.TextWrapped = true
fitLabel(selectedName, 220, 24, 14, 9, 0.52)
local selectedInfo = makeLabel(
	unitsPreviewCard,
	"SelectedInfo",
	"TAP A CARD BELOW TO PREVIEW",
	UDim2.fromOffset(128, 34),
	UDim2.new(1, -140, 0, 18),
	Vector2.new(0, 0),
	FONT_HEADING,
	9,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
fitLabel(selectedInfo, 240, 18, 9, 7, 0.72)
local selectedStars = makeLabel(
	unitsPreviewCard,
	"SelectedStars",
	"",
	UDim2.fromOffset(128, 54),
	UDim2.new(1, -140, 0, 18),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	13,
	P.gold,
	Enum.TextXAlignment.Left
)
local selectedIncome = makeLabel(
	unitsPreviewCard,
	"SelectedIncome",
	"",
	UDim2.fromOffset(128, 74),
	UDim2.new(1, -140, 0, 20),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	14,
	P.green,
	Enum.TextXAlignment.Left
)
fitLabel(selectedIncome, 220, 20, 14, 9, 0.52)
local selectedHint = makeLabel(
	unitsPreviewCard,
	"SelectedHint",
	"The 3D preview only loads while this panel is open.",
	UDim2.fromOffset(128, 95),
	UDim2.new(1, -140, 0, 30),
	Vector2.new(0, 0),
	FONT_BODY,
	9,
	P.muted,
	Enum.TextXAlignment.Left
)
selectedHint.TextWrapped = true
fitLabel(selectedHint, 220, 30, 12, 12, 0.5)

local unitsGrid = Instance.new("ScrollingFrame")
unitsGrid.Name = "UnitsGrid"
unitsGrid.Position = UDim2.fromOffset(0, 220)
unitsGrid.Size = UDim2.new(1, 0, 1, -220)
unitsGrid.BackgroundColor3 = P.bgInner
unitsGrid.BackgroundTransparency = 0.2
unitsGrid.BorderSizePixel = 0
unitsGrid.ScrollBarThickness = GuiTheme.Units.ScrollBar
unitsGrid.ScrollBarImageColor3 = P.cyan
unitsGrid.ScrollBarImageTransparency = 0.25
unitsGrid.CanvasSize = UDim2.new(0, 0, 0, 0)
unitsGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
unitsGrid.Parent = unitsView
addCorner(unitsGrid, D.CornerSmall)
addStroke(unitsGrid, 1, P.blue, 0.65)
local unitsLayout = Instance.new("UIGridLayout")
unitsLayout.Name = "Grid"
unitsLayout.CellPadding = UDim2.fromOffset(GuiTheme.Units.Gap, GuiTheme.Units.Gap)
unitsLayout.SortOrder = Enum.SortOrder.LayoutOrder
unitsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
unitsLayout.Parent = unitsGrid
local unitsPad = Instance.new("UIPadding")
unitsPad.PaddingTop = UDim.new(0, GuiTheme.Units.GridPad)
unitsPad.PaddingLeft = UDim.new(0, GuiTheme.Units.GridPad)
unitsPad.PaddingRight = UDim.new(0, GuiTheme.Units.GridPad)
unitsPad.PaddingBottom = UDim.new(0, GuiTheme.Units.GridPad)
unitsPad.Parent = unitsGrid

local unitPreviewFolder = ReplicatedStorage:FindFirstChild("UnitPreviews")
local previewModel = nil
local previewCardId = nil
local previewToken = 0
local previewAngle = 0
local previewActive = false
local previewCenter = Vector3.new()
local unitsState = UnitsPanelState.new()
local unitTileRefs = {}
local selectUnit = nil

local fallbackUnitModel = nil

local function previewFolder()
	if not unitPreviewFolder or not unitPreviewFolder.Parent then
		unitPreviewFolder = ReplicatedStorage:FindFirstChild("UnitPreviews")
	end
	return unitPreviewFolder
end

local function clearPreviewModel()
	previewModel = nil
	for _, c in ipairs(previewWorld:GetChildren()) do
		c:Destroy()
	end
end

local function stopUnitSpin()
	if unitSpinConn then
		unitSpinConn:Disconnect()
		unitSpinConn = nil
	end
end

-- Ask the server to drop the live preview clone; "none" only runs when something was requested.
local function releasePreviewRequest()
	if not previewActive then
		return
	end
	previewActive = false
	-- task.defer keeps request order: a close's "none" is always sent before a later open's card id.
	task.defer(function()
		pcall(function()
			UnitPreview:InvokeServer("none")
		end)
	end)
end

local function showPreviewModel(preview)
	if not preview then
		return
	end
	preview.Name = "Preview"
	for _, d in ipairs(preview:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif
			d:IsA("LuaSourceContainer")
			or d:IsA("Humanoid")
			or d:IsA("JointInstance")
			or d:IsA("WeldConstraint")
			or d:IsA("Animator")
			or d:IsA("Animation")
		then
			d:Destroy()
		end
	end
	preview.Parent = previewWorld
	local okBox, boxCF, boxSize = pcall(function()
		return preview:GetBoundingBox()
	end)
	if okBox and boxCF and boxSize and boxSize.Magnitude > 0 then
		local center = boxCF.Position
		preview.WorldPivot = CFrame.new(center)
		local extent = math.max(boxSize.X, boxSize.Y, boxSize.Z, 0.1)
		local dist = extent * 1.15 + 1.2
		previewCam.CFrame = CFrame.lookAt(center + Vector3.new(0, boxSize.Y * 0.05, -dist), center)
		previewAngle = 0
		preview:PivotTo(CFrame.new(center))
		previewModel = preview
		previewCenter = center
	else
		preview:Destroy()
		previewModel = nil
	end
end

-- Load the selected card's model only while the UNITS panel is open. A stale reply is ignored.
local function requestPreview(cardId)
	previewToken += 1
	local token = previewToken
	clearPreviewModel()
	previewCardId = cardId
	if not cardId then
		releasePreviewRequest()
		return
	end
	previewActive = true
	task.defer(function()
		local ok, result = pcall(function()
			return UnitPreview:InvokeServer(cardId)
		end)
		if token ~= previewToken then
			return
		end
		if not overlay.Visible or panelKind ~= "units" or not unitsView.Visible then
			releasePreviewRequest()
			return
		end
		local preview = nil
		if ok and typeof(result) == "Instance" and result:IsA("Model") then
			local okClone, clone = pcall(function()
				return result:Clone()
			end)
			if okClone and clone then
				preview = clone
			end
		elseif ok and result then
			local folder = previewFolder()
			local live = folder and folder:FindFirstChild("Preview_" .. tostring(player.UserId))
			if live and live:IsA("Model") then
				local okClone, clone = pcall(function()
					return live:Clone()
				end)
				if okClone and clone then
					preview = clone
				end
			end
		end
		if not preview then
			preview = fallbackUnitModel()
		end
		showPreviewModel(preview)
	end)
end

local function refreshSelectionVisuals()
	for uid, info in pairs(unitTileRefs) do
		local selected = uid == unitsState.selectedUid
		if info.stroke then
			info.stroke.Color = if selected then P.cyan else info.baseColor
			info.stroke.Thickness = if selected then 2.6 else 1.4
			info.stroke.Transparency = if selected then 0 else info.baseTransparency
		end
	end
end

local function updateSelectedPreview(st, sorted)
	local found = nil
	if unitsState.selectedUid ~= nil then
		for _, unit in ipairs(sorted) do
			if unit.uid == unitsState.selectedUid then
				found = unit
				break
			end
		end
	end
	if not found then
		selectedName.Text = "SELECT A UNIT"
		selectedName.TextColor3 = WHITE
		selectedInfo.Text = "TAP A CARD BELOW TO PREVIEW"
		selectedInfo.TextColor3 = P.cyanSoft
		selectedStars.Text = ""
		selectedIncome.Text = ""
		selectedHint.Text = "No unit selected."
		if previewCardId ~= nil or previewModel ~= nil then
			requestPreview(nil)
		end
		return
	end
	local card = cardById[found.cardId]
	if not card then
		return
	end
	local rank = math.clamp(math.floor(tonumber(found.rank) or 1), 1, GameConfig.MaxCardRank)
	local hidden = found.hidden == true
	local rarityColor = RARITY_COLORS[card.rarity] or WHITE
	local perSecond = GameLogic.unitIncomeFor(found) * GameLogic.rebirthMultiplier(st)
	selectedName.Text = card.name
	selectedName.TextColor3 = if hidden then P.muted else WHITE
	selectedInfo.Text = string.upper(card.rarity)
		.. "  ·  RANK "
		.. rank
		.. "/"
		.. GameConfig.MaxCardRank
		.. (if hidden then "  ·  HIDDEN" else "")
	selectedInfo.TextColor3 = if hidden then P.dim else rarityColor
	selectedStars.Text = GuiTheme.formatStars(rank, GameConfig.MaxCardRank)
	selectedIncome.Text = "+$" .. formatRate(perSecond) .. "/s"
	selectedHint.Text = "The 3D preview only loads while the UNITS panel is open."
	if previewCardId ~= found.cardId then
		requestPreview(found.cardId)
	end
end

closeUnitsPanel = function()
	unitsState = UnitsPanelState.close(unitsState)
	previewToken += 1
	previewCardId = nil
	previewAngle = 0
	clearPreviewModel()
	stopUnitSpin()
	releasePreviewRequest()
	unitTileRefs = {}
end

-- Stand-in model used only if the live preview could not be fetched.
fallbackUnitModel = function()
	local model = Instance.new("Model")
	model.Name = "UnitFallback"
	local function part(name, size, color, cf)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = cf
		p.Parent = model
		return p
	end
	local cyan = P.cyan
	local navy = P.bgRaised
	part("Torso", Vector3.new(2, 2, 1), navy, CFrame.new(0, 3, 0))
	part("Head", Vector3.new(1.2, 1.2, 1.2), P.white, CFrame.new(0, 4.7, 0))
	part("ArmL", Vector3.new(0.8, 2, 0.8), cyan, CFrame.new(-1.5, 3, 0))
	part("ArmR", Vector3.new(0.8, 2, 0.8), cyan, CFrame.new(1.5, 3, 0))
	part("LegL", Vector3.new(0.9, 2, 0.9), navy, CFrame.new(-0.55, 1, 0))
	part("LegR", Vector3.new(0.9, 2, 0.9), navy, CFrame.new(0.55, 1, 0))
	return model
end

local unitsSignature
local unitsSigNow = nil

unitActionFlow = function(action, uid, hidden)
	task.spawn(function()
		local ok, success, msg = pcall(function()
			if action == "sell" then
				return SellUnit:InvokeServer(uid)
			end
			return SetUnitHidden:InvokeServer(uid, hidden)
		end)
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
		-- The server pushes the new full state over StateChanged; no extra GetState call is needed.
		if ok and success then
			if action == "sell" then
				popLabel(cashValue, 1.12)
			end
			pendingPopName = if action == "sell" then "SellBtn" else "HideBtn"
			if state then
				refresh()
			end
			if overlay.Visible and panelKind == "units" and unitsView.Visible then
				if state and unitsSignature(state) ~= unitsSigNow then
					renderUnitsPanel(state)
				end
			elseif overlay.Visible and panelKind == "shop" then
				openPanel("shop", true)
			end
			local pb = findButtonByName(pendingPopName)
			if pb then
				popButton(pb)
			end
			pendingPopName = nil
		end
	end)
end

-- Cheap 2D card tile: rank/rarity colour bar, character name, stars, income and the HIDE/SELL buttons.
-- No 3D model lives in the tile, so 200 units cost a few text labels instead of 200 ViewportFrames.
local function unitTileHeight()
	local btnH = math.ceil(GuiLayout.touchTargetSize(30, hudScale))
	return math.max(136, btnH + 92)
end

local function buildUnitTile(parent, order, unit, st, duplicate, cellW)
	local card = cardById[unit.cardId]
	if not card then
		return nil
	end
	local rarityColor = RARITY_COLORS[card.rarity] or WHITE
	local perSecond = GameLogic.unitIncomeFor(unit) * GameLogic.rebirthMultiplier(st)
	local hidden = unit.hidden == true
	local u = GuiTheme.Units
	local rank = math.clamp(math.floor(tonumber(unit.rank) or 1), 1, GameConfig.MaxCardRank)
	local tileH = unitTileHeight()

	local tile = Instance.new("TextButton")
	tile.Name = "UnitCard_" .. tostring(unit.uid or order)
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.Size = UDim2.fromOffset(cellW, tileH)
	tile.BackgroundColor3 = CARD_FILL
	tile.BorderSizePixel = 0
	tile.LayoutOrder = order
	tile.Parent = parent
	addCorner(tile, L.cornerRadius)
	local rareTier = card.rarity == "Epic" or card.rarity == "Legendary" or card.rarity == "Mythic"
	local stateName = if hidden then "disabled" elseif rareTier then "rare" else "normal"
	local stateLook = GuiTheme.stateColors(stateName)
	local strokeColor = if hidden then stateLook.edge else rarityColor
	local strokeTransparency = if hidden then stateLook.edgeTransparency else 0.15
	local stroke = addStroke(tile, 1.4, strokeColor, strokeTransparency)
	addGradient(tile, stateLook.fillTop, stateLook.fillBottom, 90)
	addSystemTicks(tile, strokeColor, L.tickSmall, L.tickThin, if hidden then 0.3 else 0.15)
	tile.Activated:Connect(function()
		if not unitsState.open then
			return
		end
		if selectUnit then
			selectUnit(unit.uid)
		end
	end)

	local bar = Instance.new("Frame")
	bar.Name = "RankBar"
	bar.Size = UDim2.new(0, 4, 1, -12)
	bar.Position = UDim2.fromOffset(4, 6)
	bar.BackgroundColor3 = rarityColor
	bar.BorderSizePixel = 0
	bar.Parent = tile
	addCorner(bar, 100)

	local title = makeLabel(
		tile,
		"Title",
		card.name,
		UDim2.fromOffset(12, 5),
		UDim2.new(1, -18, 0, 38),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		if hidden then P.muted else WHITE,
		Enum.TextXAlignment.Left
	)
	title.TextWrapped = true
	fitLabel(title, cellW - 20, 38, 12, 12, 0.52)
	local rarity = makeLabel(
		tile,
		"Rarity",
		string.upper(card.rarity),
		UDim2.fromOffset(12, 45),
		UDim2.new(1, -18, 0, 16),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		if hidden then P.dim else rarityColor,
		Enum.TextXAlignment.Left
	)
	fitLabel(rarity, cellW - 20, 16, 12, 12, 0.72)
	makeLabel(
		tile,
		"Stars",
		GuiTheme.formatStars(rank, GameConfig.MaxCardRank),
		UDim2.fromOffset(12, 64),
		UDim2.new(0.55, -8, 0, 16),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		P.gold,
		Enum.TextXAlignment.Left
	)
	local income = makeLabel(
		tile,
		"Income",
		"+$" .. formatRate(perSecond) .. "/s",
		UDim2.new(0.55, 0, 0, 64),
		UDim2.new(0.45, -12, 0, 16),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		P.green,
		Enum.TextXAlignment.Right
	)
	fitLabel(income, math.max(40, math.floor(cellW * 0.45) - 12), 16, 12, 12, 0.52)

	local btnH = math.ceil(GuiLayout.touchTargetSize(30, hudScale))
	local btnY = tileH - btnH - 6
	local hideW = duplicate and math.floor((cellW - 22) / 2) or (cellW - 16)
	hideW = math.max(50, hideW)
	local hideBtn = newButton(
		tile,
		"HideBtn",
		if hidden then "SHOW" else "HIDE",
		UDim2.fromOffset(8, btnY),
		UDim2.fromOffset(hideW, btnH),
		Vector2.new(0, 0),
		{
			style = if hidden then "teal" else "secondary",
			radius = 8,
			labelSize = 12,
			minLabelSize = 12,
			strokeThickness = 1.1,
			onClick = function()
				unitActionFlow("hide", unit.uid, not hidden)
			end,
		}
	)
	hideBtn.ZIndex = 2
	if duplicate then
		local sellBtn = newButton(
			tile,
			"SellBtn",
			"SELL",
			UDim2.fromOffset(8 + hideW + 6, btnY),
			UDim2.fromOffset(math.max(50, cellW - 22 - hideW), btnH),
			Vector2.new(0, 0),
			{
				style = "danger",
				radius = 8,
				labelSize = 12,
				minLabelSize = 12,
				strokeThickness = 1.1,
				onClick = function()
					unitActionFlow("sell", unit.uid, nil)
				end,
			}
		)
		sellBtn.ZIndex = 2
	end
	return { stroke = stroke, baseColor = strokeColor, baseTransparency = strokeTransparency }
end

selectUnit = function(uid)
	local sorted = GameLogic.sortedUnits((state and state.units) or {})
	unitsState = UnitsPanelState.select(unitsState, uid, sorted)
	refreshSelectionVisuals()
	updateSelectedPreview(state or {}, sorted)
end

unitsSignature = function(st)
	if not st then
		return ""
	end
	local parts = {}
	for _, u in ipairs(st.units or {}) do
		if type(u) == "table" then
			table.insert(
				parts,
				tostring(u.uid) .. (u.hidden and "h" or "v") .. tostring(u.rank or 1) .. tostring(u.cardId)
			)
		end
	end
	table.insert(parts, "|" .. tostring(st.rebirths or 0))
	return table.concat(parts, ",")
end

local function updateUnitsHeader(st)
	local summary = GameLogic.unitSummary(st or {})
	unitsTotalLabel.Text = "TOTAL " .. summary.total
	unitsShownLabel.Text = "SHOWN " .. summary.shown
	unitsIncomeLabel.Text = "+$" .. formatRate(summary.incomePerSecond) .. "/s"
end

renderUnitsPanel = function(st)
	st = st or state or {}
	for _, c in ipairs(unitsGrid:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local oldEmpty = unitsView:FindFirstChild("UnitsEmpty")
	if oldEmpty then
		oldEmpty:Destroy()
	end
	content.Visible = false
	unitsView.Visible = true
	unitsSigNow = unitsSignature(st)
	updateUnitsHeader(st)

	local contentW = panelW - 28
	local cols = GuiTheme.unitsColumns(virtualW)
	local cellW = GuiTheme.unitCellWidth(contentW, cols)
	unitsLayout.CellSize = UDim2.fromOffset(cellW, unitTileHeight())

	local units = st.units or {}
	local sorted = GameLogic.sortedUnits(units)
	unitTileRefs = {}
	unitsState = if unitsState.open
		then UnitsPanelState.sync(unitsState, sorted)
		else UnitsPanelState.open(unitsState, sorted)
	if #sorted == 0 then
		local empty =
			glassCard(unitsView, "UnitsEmpty", UDim2.fromOffset(0, 212), UDim2.new(1, 0, 0, 132), Vector2.new(0, 0), {
				radius = D.CornerSmall,
				top = P.bgCard,
				bottom = P.bgChip,
				stroke = P.purple,
				strokeTransparency = 0.5,
			})
		local et = makeLabel(
			empty,
			"EmptyTitle",
			"NO UNITS YET",
			UDim2.new(0.5, 0, 0, 18),
			UDim2.fromOffset(220, 24),
			Vector2.new(0.5, 0),
			FONT_HEADING,
			13,
			P.purple,
			Enum.TextXAlignment.Center
		)
		fitLabel(et, 220, 24, 13, 9, 0.68)
		makeLabel(
			empty,
			"EmptyText",
			FirstHelpLogic.Texts.UnitsEmpty,
			UDim2.new(0.5, 0, 0, 50),
			UDim2.new(1, -40, 0, 54),
			Vector2.new(0.5, 0),
			FONT_BODY,
			12,
			P.muted,
			Enum.TextXAlignment.Center
		).TextWrapped =
			true
	else
		local counts = {}
		for _, u in ipairs(units) do
			if type(u) == "table" then
				counts[u.cardId] = (counts[u.cardId] or 0) + 1
			end
		end
		for order, unit in ipairs(sorted) do
			local info = buildUnitTile(unitsGrid, order, unit, st, (counts[unit.cardId] or 0) > 1, cellW)
			if info then
				unitTileRefs[unit.uid] = info
			end
		end
	end
	refreshSelectionVisuals()
	updateSelectedPreview(st, sorted)

	-- Spin only the one selected preview model while the UNITS panel is open (no Heartbeat cost when closed).
	if not unitSpinConn then
		unitSpinConn = RunService.Heartbeat:Connect(function(dt)
			if not overlay.Visible or panelKind ~= "units" or not unitsView.Visible then
				return
			end
			if previewModel and previewModel.Parent then
				previewAngle = (previewAngle + dt * 30) % 360
				previewModel:PivotTo(CFrame.new(previewCenter) * CFrame.Angles(0, math.rad(previewAngle), 0))
			end
		end)
	end
end

-- ===== Panel builders =====
local buyUpgradeFlow, confirmRebirthFlow, buyHelperFlow, buyTreadmillFlow

local function packShapeText(pack)
	local parts = {}
	for _, r in ipairs(RARITY_ORDER) do
		local n = pack.shape[r] or 0
		if n > 0 then
			table.insert(parts, r .. " " .. n)
		end
	end
	return table.concat(parts, "  ·  ")
end

local function packOddsText(pack)
	local parts = {}
	for _, r in ipairs(RARITY_ORDER) do
		local v = pack.odds[r] or 0
		table.insert(parts, r .. " " .. tostring(v) .. "%")
	end
	return table.concat(parts, "  |  ")
end

local function buildPackPanel()
	for _, pack in ipairs(CardData.packs) do
		local row = addRow(130)
		colorBar(row, 130, ZONE_COLORS[pack.zone] or WHITE)
		local name = makeLabel(
			row,
			"PackName",
			pack.name .. "  [" .. pack.id .. "]",
			UDim2.fromOffset(18, 8),
			UDim2.new(1, -28, 0, 20),
			Vector2.new(0, 0),
			FONT_HEADING,
			11,
			WHITE,
			Enum.TextXAlignment.Left
		)
		fitLabel(name, 280, 20, 11, 8, 0.68)
		makeLabel(
			row,
			"ZoneLine",
			"Zone "
				.. pack.zone
				.. ": "
				.. (GameConfig.ZoneNames[pack.zone] or "")
				.. "  ·  Pool: "
				.. #PackRoller.cardsOfPack(pack.id)
				.. " cards",
			UDim2.fromOffset(18, 28),
			UDim2.new(1, -28, 0, 14),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		local shape = makeLabel(
			row,
			"Shape",
			"Cards: " .. pack.cardCount .. "  ·  Shape: " .. packShapeText(pack),
			UDim2.fromOffset(18, 48),
			UDim2.new(1, -28, 0, 34),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.muted,
			Enum.TextXAlignment.Left
		)
		shape.TextWrapped = true
		local odds = makeLabel(
			row,
			"Odds",
			"Odds: " .. packOddsText(pack),
			UDim2.fromOffset(18, 84),
			UDim2.new(1, -28, 0, 38),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		odds.TextWrapped = true
	end
end

local function buildShopPanel()
	local st = state or {}
	local wallet = addRow(46)
	makeLabel(
		wallet,
		"WalletIcon",
		"💵",
		UDim2.fromOffset(10, 0),
		UDim2.fromOffset(24, 46),
		Vector2.new(0, 0),
		FONT_BODY,
		14,
		WHITE
	)
	makeLabel(
		wallet,
		"WalletValue",
		"Coins: " .. formatMoney(st.coins or 0),
		UDim2.fromOffset(38, 0),
		UDim2.new(0.58, 0, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		14,
		WHITE,
		Enum.TextXAlignment.Left
	)
	local walletIncome = makeLabel(
		wallet,
		"WalletIncome",
		"+$" .. formatRate(st.incomePerSecond or 0) .. "/s",
		UDim2.new(0.6, 0, 0, 0),
		UDim2.new(0.4, -12, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		13,
		P.green,
		Enum.TextXAlignment.Right
	)
	fitLabel(walletIncome, 100, 20, 13, 9, 0.52)

	sectionRow("FREE PACKS", P.cyanSoft, 22)
	local note = addRow(62, nil, true)
	local noteLabel = makeLabel(
		note,
		"ShopNote",
		"Free packs only. Take a pack from a zone stand, carry it to the Safe Zone, then open it on your own plot. No Robux packs.",
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.muted,
		Enum.TextXAlignment.Left
	)
	noteLabel.TextWrapped = true
	fitLabel(noteLabel, 296, 58, 12, 12, 0.5)

	for _, pack in ipairs(CardData.packs) do
		local row = addRow(116)
		colorBar(row, 116, ZONE_COLORS[pack.zone] or WHITE)
		local name = makeLabel(
			row,
			"Name",
			pack.name,
			UDim2.fromOffset(18, 7),
			UDim2.new(1, -80, 0, 20),
			Vector2.new(0, 0),
			FONT_HEADING,
			11,
			WHITE,
			Enum.TextXAlignment.Left
		)
		fitLabel(name, 210, 20, 11, 8, 0.68)
		makeLabel(
			row,
			"Zone",
			"Zone "
				.. pack.zone
				.. ": "
				.. (GameConfig.ZoneNames[pack.zone] or "")
				.. "  ·  "
				.. pack.cardCount
				.. " cards",
			UDim2.fromOffset(18, 27),
			UDim2.new(1, -90, 0, 14),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		local shape = makeLabel(
			row,
			"Shape",
			"Shape: " .. packShapeText(pack),
			UDim2.fromOffset(18, 43),
			UDim2.new(1, -28, 0, 34),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.muted,
			Enum.TextXAlignment.Left
		)
		shape.TextWrapped = true
		local odds = makeLabel(
			row,
			"Odds",
			packOddsText(pack),
			UDim2.fromOffset(18, 79),
			UDim2.new(1, -28, 0, 34),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		odds.TextWrapped = true
		local tag = glassCard(row, "FreeTag", UDim2.new(1, -9, 0, 7), UDim2.fromOffset(46, 18), Vector2.new(1, 0), {
			radius = 100,
			color = P.greenDeep,
			stroke = P.green,
			strokeTransparency = 0.3,
			strokeThickness = 1,
		})
		local tagText = makeLabel(
			tag,
			"FreeText",
			"FREE",
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromScale(1, 1),
			Vector2.new(0.5, 0.5),
			FONT_HEADING,
			8,
			P.green,
			Enum.TextXAlignment.Center
		)
		fitLabel(tagText, 40, 14, 8, 7, 0.7)
	end

	sectionRow("SELL DUPLICATES", P.purple, 22)
	local units = st.units or {}
	local counts = {}
	for _, u in ipairs(units) do
		if type(u) == "table" then
			counts[u.cardId] = (counts[u.cardId] or 0) + 1
		end
	end
	local dups = {}
	for _, u in ipairs(GameLogic.sortedUnits(units)) do
		if type(u) == "table" and (counts[u.cardId] or 0) > 1 then
			table.insert(dups, u)
		end
	end
	if #dups == 0 then
		local emptyRow = addRow(56, nil, true)
		local emptyLabel = makeLabel(
			emptyRow,
			"NoDuplicates",
			"No duplicate units yet. Hatch a duplicate card to sell it here. Selling pays 25% and never removes your last copy.",
			UDim2.fromOffset(4, 0),
			UDim2.new(1, -8, 1, 0),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.muted,
			Enum.TextXAlignment.Left
		)
		emptyLabel.TextWrapped = true
		fitLabel(emptyLabel, 296, 56, 12, 12, 0.5)
	else
		for index, u in ipairs(dups) do
			if index > 24 then
				break
			end
			local card = cardById[u.cardId]
			if card then
				local rarityColor = RARITY_COLORS[card.rarity] or WHITE
				local row = addRow(76)
				colorBar(row, 76, rarityColor)
				local title = makeLabel(
					row,
					"DupName",
					card.name,
					UDim2.fromOffset(18, 6),
					UDim2.new(1, -136, 0, 34),
					Vector2.new(0, 0),
					FONT_BODY_BOLD,
					12,
					WHITE,
					Enum.TextXAlignment.Left
				)
				title.TextWrapped = true
				fitLabel(title, 160, 34, 12, 12, 0.52)
				makeLabel(
					row,
					"DupRarity",
					string.upper(card.rarity),
					UDim2.fromOffset(18, 46),
					UDim2.fromOffset(92, 18),
					Vector2.new(0, 0),
					FONT_HEADING,
					8,
					rarityColor,
					Enum.TextXAlignment.Left
				)
				local perSecond = GameLogic.unitIncomeFor(u) * GameLogic.rebirthMultiplier(st)
				makeLabel(
					row,
					"DupIncome",
					"+$" .. formatRate(perSecond) .. "/s",
					UDim2.fromOffset(100, 46),
					UDim2.new(1, -216, 0, 18),
					Vector2.new(0, 0),
					FONT_BODY_BOLD,
					11,
					P.green,
					Enum.TextXAlignment.Left
				)
				newButton(
					row,
					"SellDup_" .. tostring(u.uid),
					"SELL $" .. commaNumber(GameLogic.unitSellValue(u)),
					UDim2.new(1, -8, 0.5, 0),
					UDim2.fromOffset(104, math.ceil(GuiLayout.touchTargetSize(36, hudScale))),
					Vector2.new(1, 0.5),
					{
						style = "danger",
						radius = 9,
						labelSize = 12,
						minLabelSize = 12,
						strokeThickness = 1.1,
						onClick = function()
							unitActionFlow("sell", u.uid, nil)
						end,
					}
				)
			end
		end
	end
end

local function buildIndexPanel()
	for _, pack in ipairs(CardData.packs) do
		local h = addRow(30, Color3.fromRGB(30, 58, 102))
		local head = makeLabel(
			h,
			"Header",
			pack.name .. "  ·  Zone " .. pack.zone .. ": " .. (GameConfig.ZoneNames[pack.zone] or ""),
			UDim2.fromOffset(12, 0),
			UDim2.new(1, -20, 1, 0),
			Vector2.new(0, 0),
			FONT_HEADING,
			MIN_TEXT_SIZE,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		fitLabel(head, 270, 26, 12, 12, 0.66)
		for _, card in ipairs(PackRoller.cardsOfPack(pack.id)) do
			local row = addRow(58)
			colorBar(row, 58, RARITY_COLORS[card.rarity] or WHITE)
			local name = makeLabel(
				row,
				"CardName",
				card.name,
				UDim2.fromOffset(16, 5),
				UDim2.new(1, -26, 0, 24),
				Vector2.new(0, 0),
				FONT_BODY_BOLD,
				MIN_TEXT_SIZE,
				WHITE,
				Enum.TextXAlignment.Left
			)
			fitLabel(name, 270, 24, 12, 12, 0.52)
			makeLabel(
				row,
				"CardInfo",
				card.rarity .. "  ·  " .. card.genre .. "  ·  +" .. card.income .. "/s",
				UDim2.fromOffset(16, 32),
				UDim2.new(1, -26, 0, 20),
				Vector2.new(0, 0),
				FONT_BODY,
				MIN_TEXT_SIZE,
				RARITY_COLORS[card.rarity] or P.muted,
				Enum.TextXAlignment.Left
			)
		end
	end
end

local function sortedOwned()
	local ids = {}
	if state and state.cards then
		for id in pairs(state.cards) do
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

local function buildInvPanel()
	local st = state or {}
	local carryingName = "Hands empty"
	if st.carrying then
		local pack = PackRoller.getPack(st.carrying)
		carryingName = pack and pack.name or st.carrying
	end
	local carried = st.carried or {}
	local plotText = "not assigned"
	if st.plot and st.plot > 0 then
		plotText = "Plot " .. st.plot .. (st.plotShared and " (SHARED)" or "")
	end
	local handName = "none"
	if st.carryingCard then
		local handCard = cardById[st.carryingCard]
		handName = handCard and handCard.name or st.carryingCard
	end
	local note = addRow(82)
	local noteLabel = makeLabel(
		note,
		"InvNote",
		"Bring a pack or a stolen card into the Safe Zone to secure it. On your own plot, tap the ground to open a pack or place a card.",
		UDim2.fromOffset(12, 0),
		UDim2.new(1, -24, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	noteLabel.TextWrapped = true
	fitLabel(noteLabel, 286, 74, 12, 12, 0.5)
	local rows = {
		"Carrying: " .. carryingName,
		"Card in hand: " .. handName,
		"Units hatched: " .. #(st.units or {}),
		"Packs carried: " .. #carried,
	}
	for i, packId in ipairs(carried) do
		local pack = PackRoller.getPack(packId)
		table.insert(rows, "   " .. i .. ". " .. (pack and pack.name or packId))
	end
	table.insert(rows, "Your plot: " .. plotText)
	table.insert(rows, "Cards owned: " .. #sortedOwned() .. " of " .. #CardData.cards)
	table.insert(rows, "Packs opened: " .. (st.packsOpened or 0))
	for _, line in ipairs(rows) do
		local row = addRow(38)
		local label = makeLabel(
			row,
			"Line",
			line,
			UDim2.fromOffset(14, 0),
			UDim2.new(1, -26, 1, 0),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			12,
			P.text,
			Enum.TextXAlignment.Left
		)
		fitLabel(label, 276, 26, 12, 12, 0.52)
	end
end

local function buildRebirthPanel()
	local st = state or {}
	local speed = st.speed or 0
	local need = GameConfig.RebirthSpeedRequired
	local rebirths = st.rebirths or 0
	local nowMult = formatMult(GameLogic.rebirthMultiplier(st))
	local nextMult = formatMult(1 + GameConfig.RebirthIncomeBonus * (rebirths + 1))
	local ready = speed >= need
	local ratio = math.clamp(speed / need, 0, 1)

	local hero = addRow(174)
	local icon = glassCard(hero, "RebirthIcon", UDim2.fromOffset(12, 12), UDim2.fromOffset(46, 46), Vector2.new(0, 0), {
		radius = 12,
		color = P.bgInner,
		stroke = P.purple,
		strokeTransparency = 0.3,
		strokeThickness = 1.2,
	})
	local glyph = makeLabel(
		icon,
		"Glyph",
		"🔄",
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(0.8, 0.8),
		Vector2.new(0.5, 0.5),
		FONT_BODY,
		14,
		WHITE
	)
	fitLabel(glyph, 36, 36, 22, 10, 0.9)
	makeLabel(
		hero,
		"SpeedCaption",
		"SPEED NEEDED",
		UDim2.fromOffset(68, 7),
		UDim2.fromOffset(130, 18),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	local nowLabel = makeLabel(
		hero,
		"Now",
		formatSpeed(speed) .. " / " .. need,
		UDim2.fromOffset(68, 22),
		UDim2.new(1, -162, 0, 24),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		16,
		WHITE,
		Enum.TextXAlignment.Left
	)
	fitLabel(nowLabel, 128, 24, 16, 12, 0.54)
	local pill = glassCard(hero, "ReadyPill", UDim2.new(1, -12, 0, 9), UDim2.fromOffset(86, 28), Vector2.new(1, 0), {
		radius = 100,
		color = ready and P.greenDeep or P.redDeep,
		stroke = ready and P.green or P.red,
		strokeTransparency = 0.25,
		strokeThickness = 1,
	})
	local pillText = makeLabel(
		pill,
		"ReadyText",
		ready and "READY" or ("NEED " .. need),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		Vector2.new(0.5, 0.5),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		ready and P.green or P.red
	)
	fitLabel(pillText, 78, 22, 12, 12, 0.7)
	local barBack = glassCard(hero, "SpeedBar", UDim2.fromOffset(12, 68), UDim2.new(1, -24, 0, 12), Vector2.new(0, 0), {
		radius = 100,
		color = P.bgInner,
		stroke = P.blue,
		strokeTransparency = 0.5,
		strokeThickness = 1,
	})
	if ratio > 0 then
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(ratio, 1)
		fill.BackgroundColor3 = CARD_FILL
		fill.BorderSizePixel = 0
		fill.Parent = barBack
		addCorner(fill, 100)
		addGradient(fill, P.cyan, P.blue, 0)
	end
	makeLabel(
		hero,
		"RebirthCount",
		"Rebirths: " .. rebirths,
		UDim2.fromOffset(12, 88),
		UDim2.fromOffset(150, 18),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		12,
		P.text,
		Enum.TextXAlignment.Left
	)
	makeLabel(
		hero,
		"IncomeMult",
		"Income multiplier: x" .. nowMult,
		UDim2.fromOffset(12, 104),
		UDim2.fromOffset(180, 18),
		Vector2.new(0, 0),
		FONT_BODY,
		11,
		P.muted,
		Enum.TextXAlignment.Left
	)
	local nextPill =
		glassCard(hero, "NextPill", UDim2.new(1, -12, 0, 86), UDim2.fromOffset(96, 28), Vector2.new(1, 0), {
			radius = 100,
			color = P.purpleDeep,
			stroke = P.purple,
			strokeTransparency = 0.25,
			strokeThickness = 1,
		})
	local nextText = makeLabel(
		nextPill,
		"NextText",
		"NEXT x" .. nextMult,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		Vector2.new(0.5, 0.5),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.white
	)
	fitLabel(nextText, 88, 22, 12, 12, 0.7)
	local note = makeLabel(
		hero,
		"HeroNote",
		"Resets Speed, coins and upgrades. Keeps cards, units, treadmill and rebirths.",
		UDim2.fromOffset(12, 120),
		UDim2.new(1, -24, 0, 44),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.muted,
		Enum.TextXAlignment.Left
	)
	note.TextWrapped = true
	fitLabel(note, 294, 44, 12, 12, 0.5)

	local cards = addRow(106, nil, true)
	local resets = glassCard(cards, "ResetsCard", UDim2.fromOffset(0, 0), UDim2.new(0.5, -4, 1, 0), Vector2.new(0, 0), {
		radius = 10,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.red,
		strokeTransparency = 0.6,
		strokeThickness = 1,
	})
	colorBar(resets, 106, P.red)
	makeLabel(
		resets,
		"ResetsTitle",
		"RESETS",
		UDim2.fromOffset(14, 8),
		UDim2.new(1, -20, 0, 14),
		Vector2.new(0, 0),
		FONT_HEADING,
		9,
		P.red,
		Enum.TextXAlignment.Left
	)
	for i, line in ipairs({ "Speed", "Coins", "All 4 upgrades" }) do
		makeLabel(
			resets,
			"ResetLine" .. i,
			line,
			UDim2.fromOffset(14, 28 + (i - 1) * 20),
			UDim2.new(1, -20, 0, 17),
			Vector2.new(0, 0),
			FONT_BODY,
			11,
			P.text,
			Enum.TextXAlignment.Left
		)
	end
	local keeps = glassCard(cards, "KeepsCard", UDim2.new(0.5, 4, 0, 0), UDim2.new(0.5, -4, 1, 0), Vector2.new(0, 0), {
		radius = 10,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.6,
		strokeThickness = 1,
	})
	colorBar(keeps, 106, P.cyan)
	makeLabel(
		keeps,
		"KeepsTitle",
		"KEEPS",
		UDim2.fromOffset(14, 8),
		UDim2.new(1, -20, 0, 14),
		Vector2.new(0, 0),
		FONT_HEADING,
		9,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	for i, line in ipairs({ "Cards and ranks", "Units", "Treadmill level", "Packs opened", "Rebirth count" }) do
		makeLabel(
			keeps,
			"KeepLine" .. i,
			line,
			UDim2.fromOffset(14, 24 + (i - 1) * 15),
			UDim2.new(1, -20, 0, 14),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.text,
			Enum.TextXAlignment.Left
		)
	end

	local rebirthH = math.ceil(GuiLayout.touchTargetSize(50, hudScale))
	local brow = addRow(rebirthH + 8, nil, true)
	local confirmText = ready and ("CONFIRM REBIRTH (x" .. nextMult .. ")") or ("NEEDS " .. need .. " SPEED")
	newButton(
		brow,
		"ConfirmRebirth",
		confirmText,
		UDim2.fromOffset(0, 4),
		UDim2.new(1, 0, 0, rebirthH),
		Vector2.new(0, 0),
		{
			style = ready and "primary" or "tab",
			enabled = ready,
			radius = 12,
			labelSize = 14,
			minLabelSize = 12,
			onClick = function()
				if ready then
					confirmRebirthFlow()
				else
					toast("Rebirth needs " .. need .. " Speed.")
					sfx("ui_error")
				end
			end,
		}
	)
end

local function buildHelpersPanel()
	local st = state or {}
	local curTier = GameLogic.helperTier(st)
	local curInfo = GameLogic.helperInfo(st)
	local ownText = curInfo and ("Your helper: " .. curInfo.Name .. " (+" .. curInfo.Income .. "/s)")
		or FirstHelpLogic.Texts.NoHelper
	local head = addRow(56)
	local now = makeLabel(
		head,
		"Now",
		ownText .. "\nHelper income: +$" .. formatRate(st.helperIncome or 0) .. "/s",
		UDim2.fromOffset(12, 4),
		UDim2.new(1, -24, 1, -8),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		12,
		P.text,
		Enum.TextXAlignment.Left
	)
	now.TextWrapped = true
	fitLabel(now, 286, 44, 12, 9, 0.52)
	local note = addRow(48, nil, true)
	local noteLabel = makeLabel(
		note,
		"Note",
		"One helper per player. A higher tier replaces the old one: you pay only the price difference. Helper income adds to coins every second.",
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		10,
		P.muted,
		Enum.TextXAlignment.Left
	)
	noteLabel.TextWrapped = true
	fitLabel(noteLabel, 296, 48, 10, 8, 0.5)

	local accent = { P.green, P.blue, P.purple }
	local glyphs = { "🎓", "✏️", "🎬" }
	for i, def in ipairs(GameConfig.Helpers) do
		local row = addRow(96)
		colorBar(row, 96, accent[i] or P.cyan)
		local tile =
			glassCard(row, "HelperIcon", UDim2.fromOffset(14, 14), UDim2.fromOffset(36, 36), Vector2.new(0, 0), {
				radius = 10,
				color = P.bgInner,
				stroke = accent[i] or P.cyan,
				strokeTransparency = 0.4,
				strokeThickness = 1,
			})
		local g = makeLabel(
			tile,
			"Glyph",
			glyphs[i] or "★",
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromScale(0.8, 0.8),
			Vector2.new(0.5, 0.5),
			FONT_BODY,
			14,
			WHITE
		)
		fitLabel(g, 28, 28, 18, 10, 0.9)
		local name = makeLabel(
			row,
			"Name",
			def.Name .. "   +$" .. formatNumber(def.Income) .. "/s",
			UDim2.fromOffset(58, 8),
			UDim2.new(1, -178, 0, 20),
			Vector2.new(0, 0),
			FONT_HEADING,
			11,
			WHITE,
			Enum.TextXAlignment.Left
		)
		fitLabel(name, 140, 20, 11, 8, 0.68)
		local infoText = "Price: $" .. commaNumber(def.Price)
		if curTier > 0 and i > curTier then
			infoText = infoText
				.. "  ·  Upgrade: pay $"
				.. commaNumber(GameLogic.helperUpgradeCost(st, i) or def.Price)
				.. " more"
		end
		local info = makeLabel(
			row,
			"Info",
			infoText,
			UDim2.fromOffset(58, 28),
			UDim2.new(1, -178, 0, 30),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.muted,
			Enum.TextXAlignment.Left
		)
		info.TextWrapped = true
		fitLabel(info, 140, 30, 10, 8, 0.5)
		makeLabel(
			row,
			"Perk",
			"Adds +$" .. formatNumber(def.Income) .. "/s to coins",
			UDim2.fromOffset(58, 62),
			UDim2.new(1, -178, 0, 16),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		local label, enabled
		if i == curTier then
			label, enabled = "OWNED", false
		elseif i < curTier then
			label, enabled = "LOWER TIER", false
		else
			local cost = GameLogic.helperUpgradeCost(st, i) or def.Price
			enabled = (st.coins or 0) >= cost
			label = (curTier == 0) and ("BUY $" .. commaNumber(cost)) or ("UPGRADE $" .. commaNumber(cost))
		end
		newButton(
			row,
			"BuyHelper_" .. i,
			label,
			UDim2.new(1, -8, 0.5, 0),
			UDim2.fromOffset(108, math.ceil(GuiLayout.touchTargetSize(40, hudScale))),
			Vector2.new(1, 0.5),
			{
				style = (i > curTier) and "primary" or "tab",
				enabled = enabled,
				radius = 10,
				labelSize = 12,
				minLabelSize = 12,
				strokeThickness = 1.2,
				onClick = function()
					if i == curTier then
						toast("You already own " .. def.Name .. ".")
						sfx("ui_error")
					elseif i < curTier then
						toast("You already own a better helper.")
						sfx("ui_error")
					else
						buyHelperFlow(i)
					end
				end,
			}
		)
	end
end

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)

local function statTile(parent, name, pos, size, caption, value, valueColor)
	local tile = glassCard(parent, name, pos, size, Vector2.new(0, 0), {
		radius = 9,
		color = P.bgInner,
		transparency = 0.1,
		stroke = P.blue,
		strokeTransparency = 0.6,
		strokeThickness = 1,
	})
	makeLabel(
		tile,
		"Caption",
		caption,
		UDim2.fromOffset(10, 4),
		UDim2.new(1, -16, 0, 16),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	local v = makeLabel(
		tile,
		"Value",
		value,
		UDim2.fromOffset(10, 17),
		UDim2.new(1, -14, 0, 24),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		14,
		valueColor or WHITE,
		Enum.TextXAlignment.Left
	)
	fitLabel(v, 92, 24, 14, 12, 0.54)
	return tile
end

local UPGRADE_ICONS = { Treadmill = "⚡", Grip = "✊", Luck = "🍀", Shelf = "📚" }

local function buildUpgradesPanel()
	local st = state or {}
	addSpeedTabs("upgrades")
	local summary = addRow(54)
	local tileW = 1 / 3 - 6
	statTile(
		summary,
		"StatCoins",
		UDim2.new(0, 0, 0, 0),
		UDim2.new(tileW, 0, 1, 0),
		"COINS",
		formatMoney(st.coins or 0),
		WHITE
	)
	statTile(
		summary,
		"StatIncome",
		UDim2.new(1 / 3, 3, 0, 0),
		UDim2.new(tileW, 0, 1, 0),
		"INCOME",
		"+$" .. formatRate(st.incomePerSecond or 0) .. "/s",
		P.green
	)
	statTile(
		summary,
		"StatSpeed",
		UDim2.new(2 / 3, 6, 0, 0),
		UDim2.new(tileW, 0, 1, 0),
		"SPEED",
		formatSpeed(st.speed or 0),
		P.cyanSoft
	)

	for _, name in ipairs(GameConfig.UpgradeOrder) do
		local def = GameConfig.Upgrades[name]
		local level = GameLogic.upgradeLevel(st, name)
		local maxLevel = GameLogic.upgradeMaxLevel(name)
		local row = addRow(98)
		local tile = glassCard(row, "UpIcon", UDim2.fromOffset(10, 12), UDim2.fromOffset(34, 34), Vector2.new(0, 0), {
			radius = 9,
			color = P.bgInner,
			stroke = P.cyan,
			strokeTransparency = 0.45,
			strokeThickness = 1,
		})
		local g = makeLabel(
			tile,
			"Glyph",
			UPGRADE_ICONS[name] or "★",
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromScale(0.8, 0.8),
			Vector2.new(0.5, 0.5),
			FONT_BODY,
			13,
			WHITE
		)
		fitLabel(g, 26, 26, 17, 10, 0.9)
		local title = makeLabel(
			row,
			"Name",
			def.Name .. "  Lv " .. level .. "/" .. maxLevel,
			UDim2.fromOffset(52, 8),
			UDim2.new(1, -172, 0, 18),
			Vector2.new(0, 0),
			FONT_HEADING,
			11,
			WHITE,
			Enum.TextXAlignment.Left
		)
		fitLabel(title, 140, 18, 11, 8, 0.68)
		local info = makeLabel(
			row,
			"Info",
			def.Info,
			UDim2.fromOffset(52, 27),
			UDim2.new(1, -172, 0, 26),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.muted,
			Enum.TextXAlignment.Left
		)
		info.TextWrapped = true
		fitLabel(info, 140, 26, 10, 8, 0.5)
		local effect = ""
		if name == "Treadmill" then
			effect = "Now: +"
				.. formatRate(GameLogic.speedPerSecond(st))
				.. " Speed/s while training on your plot treadmill"
		elseif name == "Grip" then
			effect = "Now: carry slowdown " .. GameLogic.carrySlowPercent(st) .. "%"
		elseif name == "Luck" then
			effect = "Now: +"
				.. math.floor(GameLogic.luckChance(st) * 100 + 0.5)
				.. "% chance per card to move up one rarity"
		elseif name == "Shelf" then
			effect = "Now: +"
				.. math.floor(GameConfig.Upgrades.Shelf.IncomeBonusPerLevel * level * 100 + 0.5)
				.. "% income per card"
		end
		if level >= maxLevel then
			effect = effect .. " (MAX)"
		end
		local eff = makeLabel(
			row,
			"Effect",
			effect,
			UDim2.fromOffset(52, 55),
			UDim2.new(1, -172, 0, 34),
			Vector2.new(0, 0),
			FONT_BODY,
			10,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		eff.TextWrapped = true
		fitLabel(eff, 140, 34, 10, 8, 0.5)
		local maxed = level >= maxLevel
		local cost = GameLogic.upgradeCost(name, level)
		local canAfford = (not maxed) and (st.coins or 0) >= cost
		newButton(
			row,
			"Buy_" .. name,
			maxed and "MAX" or ("BUY $" .. formatNumber(cost)),
			UDim2.new(1, -8, 0.5, 0),
			UDim2.fromOffset(104, math.ceil(GuiLayout.touchTargetSize(42, hudScale))),
			Vector2.new(1, 0.5),
			{
				style = maxed and "tab" or "primary",
				enabled = canAfford and not maxed,
				radius = 10,
				labelSize = 12,
				minLabelSize = 12,
				strokeThickness = 1.2,
				onClick = function()
					if maxed then
						toast(def.Name .. " is at max level.")
						sfx("ui_error")
					else
						buyUpgradeFlow(name)
					end
				end,
			}
		)
	end
end

local function buildTreadmillPanel()
	local st = state or {}
	addSpeedTabs("treadmill")
	local level = GameLogic.treadmillLevel(st)
	local nextCost = GameLogic.treadmillCost(level)
	local nextGain = GameLogic.treadmillSpeedGain(level + 1)
	local rate = GameLogic.speedPerSecond(st)
	local maxLevel = GameConfig.Treadmill.MaxLevel
	local hero = addRow(216)
	local tile =
		glassCard(hero, "TreadmillIcon", UDim2.new(1, -12, 0, 12), UDim2.fromOffset(44, 44), Vector2.new(1, 0), {
			radius = 12,
			color = P.bgInner,
			stroke = P.cyan,
			strokeTransparency = 0.35,
			strokeThickness = 1.2,
		})
	local g = makeLabel(
		tile,
		"Glyph",
		"🏃",
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(0.8, 0.8),
		Vector2.new(0.5, 0.5),
		FONT_BODY,
		15,
		WHITE
	)
	fitLabel(g, 34, 34, 21, 10, 0.9)
	makeLabel(
		hero,
		"SpeedCaption",
		"TREADMILL",
		UDim2.fromOffset(14, 7),
		UDim2.fromOffset(160, 18),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	local lv = makeLabel(
		hero,
		"Level",
		"LV " .. level .. " / " .. maxLevel,
		UDim2.fromOffset(14, 22),
		UDim2.new(1, -80, 0, 26),
		Vector2.new(0, 0),
		FONT_HEADING,
		16,
		WHITE,
		Enum.TextXAlignment.Left
	)
	fitLabel(lv, 200, 26, 16, 10, 0.68)
	local barBack = glassCard(hero, "LevelBar", UDim2.fromOffset(14, 54), UDim2.new(1, -28, 0, 8), Vector2.new(0, 0), {
		radius = 100,
		color = P.bgInner,
		stroke = P.blue,
		strokeTransparency = 0.5,
		strokeThickness = 1,
	})
	if level > 0 then
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(math.clamp(level / maxLevel, 0, 1), 1)
		fill.BackgroundColor3 = CARD_FILL
		fill.BorderSizePixel = 0
		fill.Parent = barBack
		addCorner(fill, 100)
		addGradient(fill, P.cyan, P.blue, 0)
	end
	statTile(
		hero,
		"TrainTile",
		UDim2.new(0, 14, 0, 72),
		UDim2.new(0.5, -18, 0, 48),
		"TRAINING",
		"+" .. formatRate(rate) .. " Speed/s",
		P.green
	)
	statTile(
		hero,
		"SpeedTile",
		UDim2.new(0.5, 4, 0, 72),
		UDim2.new(0.5, -18, 0, 48),
		"YOUR SPEED",
		formatSpeed(st.speed or 0),
		P.cyanSoft
	)
	local nextLine
	if nextCost then
		nextLine = "Next level: $"
			.. commaNumber(nextCost)
			.. " coins for +"
			.. nextGain
			.. " Speed. Each level adds Speed at once."
	else
		nextLine = "Treadmill is at max level. Keep training on the deck for Speed."
	end
	local nl = makeLabel(
		hero,
		"NextLine",
		nextLine,
		UDim2.fromOffset(14, 122),
		UDim2.new(1, -28, 0, 40),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.muted,
		Enum.TextXAlignment.Left
	)
	nl.TextWrapped = true
	fitLabel(nl, 286, 40, 12, 12, 0.5)
	local treadBtnH = math.ceil(GuiLayout.touchTargetSize(46, hudScale))
	if nextCost then
		local canAfford = (st.coins or 0) >= nextCost
		newButton(
			hero,
			"BuyTreadmillLevel",
			"UPGRADE TREADMILL  $" .. commaNumber(nextCost) .. "  +" .. nextGain .. " SPEED",
			UDim2.fromOffset(14, 168),
			UDim2.new(1, -28, 0, treadBtnH),
			Vector2.new(0, 0),
			{
				style = "primary",
				enabled = canAfford,
				radius = 12,
				labelSize = 12,
				minLabelSize = 12,
				onClick = function()
					buyTreadmillFlow()
				end,
			}
		)
	else
		newButton(
			hero,
			"BuyTreadmillLevel",
			"TREADMILL MAX LEVEL",
			UDim2.fromOffset(14, 168),
			UDim2.new(1, -28, 0, treadBtnH),
			Vector2.new(0, 0),
			{
				style = "tab",
				enabled = false,
				radius = 12,
				labelSize = 12,
				minLabelSize = 8,
				onClick = function()
					buyTreadmillFlow()
				end,
			}
		)
	end
	local info1 = addRow(46, nil, true)
	local infoLineText = if (tonumber(st.speed) or 0) <= 0
		then FirstHelpLogic.Texts.ZeroSpeed
		else "Every plot has its own treadmill in front of the entrance. Stand on your own deck and fill the train bar to earn Speed."
	local l1 = makeLabel(
		info1,
		"InfoLine",
		infoLineText,
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		10,
		P.muted,
		Enum.TextXAlignment.Left
	)
	l1.TextWrapped = true
	fitLabel(l1, 296, 46, 10, 8, 0.5)
	local info2 = addRow(34, nil, true)
	local keyText = if isTouchDevice
		then "Hold TRAIN on your plot treadmill to train."
		else ("Hold " .. GameConfig.Treadmill.Key .. " on your plot treadmill to train.")
	local l2 = makeLabel(
		info2,
		"KeyLine",
		keyText,
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		10,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(l2, 296, 34, 10, 8, 0.5)
	local openH = math.ceil(GuiLayout.touchTargetSize(46, hudScale))
	local brow = addRow(openH + 8, nil, true)
	newButton(
		brow,
		"OpenBoard",
		"OPEN UPGRADE BOARD",
		UDim2.fromOffset(0, 4),
		UDim2.new(1, 0, 0, openH),
		Vector2.new(0, 0),
		{
			style = "secondary",
			radius = 12,
			labelSize = 12,
			minLabelSize = 12,
			onClick = function()
				openPanel("upgrades", true)
			end,
		}
	)
end

local function buildSettingsPanel()
	local st = state or {}
	local muted = st.audioMuted == true
	local musicBal = AudioLogic.clampVolume(st.audioMusicVolume)
	local effectsBal = AudioLogic.clampVolume(st.audioEffectsVolume)
	local ambienceBal = AudioLogic.clampVolume(st.audioAmbienceVolume)
	sectionRow("SOUND SETTINGS", P.cyanSoft, 22)

	local srow = addRow(64)
	local muteLabel = makeLabel(
		srow,
		"MuteLabel",
		"Mute all music and sound",
		UDim2.fromOffset(14, 0),
		UDim2.new(1, -164, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		12,
		P.text,
		Enum.TextXAlignment.Left
	)
	fitLabel(muteLabel, 140, 34, 12, 9, 0.52)
	newButton(
		srow,
		"MuteToggle",
		muted and "SOUND: OFF" or "SOUND: ON",
		UDim2.new(1, -10, 0.5, 0),
		UDim2.fromOffset(132, math.ceil(GuiLayout.touchTargetSize(42, hudScale))),
		Vector2.new(1, 0.5),
		{
			style = muted and "danger" or "primary",
			labelSize = 12,
			minLabelSize = 12,
			onClick = function()
				changeAudioSettings(not muted, musicBal, effectsBal, ambienceBal)
			end,
		}
	)

	-- 0.45.0 volume balance: three sliders (Music, Effects, Ambience) in the same HUD glass style.
	-- The bar can be tapped or dragged; the -/+ buttons are 44 px touch targets for small phones.
	makeLabel(
		addRow(26, nil, true),
		"VolumeCaption",
		"VOLUME BALANCE",
		UDim2.fromOffset(14, 4),
		UDim2.fromOffset(180, 18),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	local function addBalanceRow(caption, name, value, onChange)
		local row = addRow(82)
		makeLabel(
			row,
			name .. "Caption",
			caption,
			UDim2.fromOffset(14, 4),
			UDim2.fromOffset(160, 18),
			Vector2.new(0, 0),
			FONT_HEADING,
			MIN_TEXT_SIZE,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		makeLabel(
			row,
			name .. "Value",
			math.floor(value * 100 + 0.5) .. "%",
			UDim2.fromOffset(14, 21),
			UDim2.fromOffset(100, 24),
			Vector2.new(0, 0),
			FONT_HEADING,
			17,
			WHITE,
			Enum.TextXAlignment.Left
		)
		local barBack =
			glassCard(row, name .. "Bar", UDim2.fromOffset(14, 52), UDim2.new(1, -152, 0, 18), Vector2.new(0, 0), {
				radius = 100,
				color = P.bgInner,
				stroke = P.blue,
				strokeTransparency = 0.5,
				strokeThickness = 1,
			})
		if value > 0 then
			local barFill = Instance.new("Frame")
			barFill.Name = "Fill"
			barFill.Size = UDim2.fromScale(value, 1)
			barFill.BackgroundColor3 = CARD_FILL
			barFill.BorderSizePixel = 0
			barFill.Parent = barBack
			addCorner(barFill, 100)
			addGradient(barFill, P.cyan, P.blue, 0)
		end
		barBack.Active = true
		local function valueAtX(px)
			local w = math.max(1, barBack.AbsoluteSize.X)
			local rel = math.clamp((px - barBack.AbsolutePosition.X) / w, 0, 1)
			return math.floor(rel * 10 + 0.5) / 10
		end
		local function dragTo(input)
			local nextValue = valueAtX(input.Position.X)
			if nextValue ~= value then
				onChange(nextValue)
			end
		end
		barBack.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragTo(input)
			end
		end)
		barBack.InputChanged:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			then
				if input.UserInputState == Enum.UserInputState.Change then
					dragTo(input)
				end
			end
		end)
		newButton(row, name .. "Down", "−", UDim2.new(1, -108, 0, 39), UDim2.fromOffset(44, 44), Vector2.new(1, 0), {
			style = "secondary",
			radius = 12,
			labelSize = 18,
			minLabelSize = 12,
			onClick = function()
				onChange(math.floor(math.max(0, value - 0.1) * 10 + 0.5) / 10)
			end,
		})
		newButton(row, name .. "Up", "+", UDim2.new(1, -10, 0, 39), UDim2.fromOffset(44, 44), Vector2.new(1, 0), {
			style = "secondary",
			radius = 12,
			labelSize = 18,
			minLabelSize = 12,
			onClick = function()
				onChange(math.floor(math.min(1, value + 0.1) * 10 + 0.5) / 10)
			end,
		})
		return row
	end
	addBalanceRow("MUSIC", "MusicSlider", musicBal, function(v)
		changeAudioSettings(muted, v, effectsBal, ambienceBal)
	end)
	addBalanceRow("EFFECTS", "EffectsSlider", effectsBal, function(v)
		changeAudioSettings(muted, musicBal, v, ambienceBal)
	end)
	addBalanceRow("AMBIENCE", "AmbienceSlider", ambienceBal, function(v)
		changeAudioSettings(muted, musicBal, effectsBal, v)
	end)

	sectionRow("PERFORMANCE", P.cyanSoft, 24)
	local slowRowPanel = addRow(70)
	local slowSettingLabel = makeLabel(
		slowRowPanel,
		"SlowModeSettingLabel",
		"SLOW MODE - less graphics, same speed",
		UDim2.fromOffset(14, 0),
		UDim2.new(1, -132, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		12,
		P.text,
		Enum.TextXAlignment.Left
	)
	slowSettingLabel.TextWrapped = true
	fitLabel(slowSettingLabel, 226, 60, 12, 12, 0.5)
	newButton(
		slowRowPanel,
		"SlowModeToggle",
		slowMode and "ON" or "OFF",
		UDim2.new(1, -10, 0.5, 0),
		UDim2.fromOffset(108, 44),
		Vector2.new(1, 0.5),
		{
			style = slowMode and "primary" or "secondary",
			labelSize = 12,
			minLabelSize = 12,
			onClick = function()
				changeSlowMode(not slowMode)
			end,
		}
	)

	-- FPS meter toggle: the readout stays hidden until the player turns it on.
	local fpsRowPanel = addRow(74)
	local fpsSettingLabel = makeLabel(
		fpsRowPanel,
		"FpsMeterSettingLabel",
		"FPS METER - frames per second and mode",
		UDim2.fromOffset(14, 0),
		UDim2.new(1, -132, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		12,
		P.text,
		Enum.TextXAlignment.Left
	)
	fpsSettingLabel.TextWrapped = true
	fitLabel(fpsSettingLabel, 226, 64, 12, 12, 0.5)
	fpsToggleButton = newButton(
		fpsRowPanel,
		"FpsMeterToggle",
		fpsMeterOn and "ON" or "OFF",
		UDim2.new(1, -10, 0.5, 0),
		UDim2.fromOffset(108, 44),
		Vector2.new(1, 0.5),
		{
			style = fpsMeterOn and "primary" or "secondary",
			labelSize = 12,
			minLabelSize = 12,
			onClick = function()
				setFpsMeter(not fpsMeterOn)
				if overlay.Visible and panelKind == "settings" then
					openPanel("settings", true)
				end
			end,
		}
	)
	fpsValueLabel = nil
	if fpsMeterOn then
		local fpsReadout = makeLabel(
			fpsRowPanel,
			"FpsMeterValue",
			PerfLogic.meterText(perfMeter.fps, slowMode),
			UDim2.fromOffset(14, 44),
			UDim2.new(1, -28, 0, 22),
			Vector2.new(0, 0),
			FONT_HEADING,
			13,
			P.cyanSoft,
			Enum.TextXAlignment.Left
		)
		fpsReadout.Visible = true
		fpsValueLabel = fpsReadout
	end

	local note = addRow(84, nil, true)
	local noteLabel = makeLabel(
		note,
		"SettingsNote",
		"Sliders move in 10% steps. Mute-all turns off all music and effects. Settings are saved to your player data and load again next visit. Music is calm in the base and on plots, and each zone lane has its own loop.",
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		12,
		P.muted,
		Enum.TextXAlignment.Left
	)
	noteLabel.TextWrapped = true
	fitLabel(noteLabel, 296, 84, 12, 12, 0.5)

	sectionRow("HELP", P.cyanSoft, 24)
	local helpRow = addRow(64)
	local helpLabel = makeLabel(
		helpRow,
		"HelpLabel",
		"Need the first steps again?",
		UDim2.fromOffset(14, 0),
		UDim2.new(1, -184, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		12,
		P.text,
		Enum.TextXAlignment.Left
	)
	helpLabel.TextWrapped = true
	fitLabel(helpLabel, 150, 44, 12, 12, 0.52)
	newButton(
		helpRow,
		"ShowHelpAgain",
		FirstHelpLogic.Texts.ShowHelpAgain,
		UDim2.new(1, -10, 0.5, 0),
		UDim2.fromOffset(160, math.ceil(GuiLayout.touchTargetSize(44, hudScale))),
		Vector2.new(1, 0.5),
		{
			style = "secondary",
			radius = 12,
			labelSize = 12,
			minLabelSize = 12,
			onClick = function()
				pcall(function()
					GuideAction:FireServer("show")
				end)
				toast("Help is back. Follow the arrow.")
				closePanel()
			end,
		}
	)

	-- Phone layout: caption, version and game link stack on separate lines so they never wrap over
	-- each other or leave the edge of a narrow panel. Version comes from GameConfig.Version.
	local versionLayout = GuiLayout.settingsVersionRects(290)
	local versionRow = addRow(versionLayout.height)
	local versionCaption = makeLabel(
		versionRow,
		"VersionCaption",
		"GAME VERSION",
		UDim2.fromOffset(versionLayout.caption.x, versionLayout.caption.y),
		UDim2.new(1, -28, 0, versionLayout.caption.h),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(versionCaption, 260, versionLayout.caption.h, 12, 12, 0.68)
	local versionLabel = makeLabel(
		versionRow,
		"VersionValue",
		tostring(GameConfig.Version or "0.0.0"),
		UDim2.fromOffset(versionLayout.version.x, versionLayout.version.y),
		UDim2.new(1, -28, 0, versionLayout.version.h),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		14,
		WHITE,
		Enum.TextXAlignment.Left
	)
	fitLabel(versionLabel, 260, versionLayout.version.h, 14, 12, 0.54)
	local linkLabel = makeLabel(
		versionRow,
		"GameLinkValue",
		tostring(GameConfig.GameLink or ""),
		UDim2.fromOffset(versionLayout.link.x, versionLayout.link.y),
		UDim2.new(1, -28, 0, versionLayout.link.h),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(linkLabel, 260, versionLayout.link.h, 12, 12, 0.54)
end

-- ===== Daily goals and comeback card (0.46.0) =====
local dailyPanelRefs = nil
local claimBusy = false
local comebackShown = false

local function resetClock(seconds)
	local sec = math.max(0, math.floor(tonumber(seconds) or 0))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return tostring(h) .. "h " .. tostring(m) .. "m"
	end
	return tostring(m) .. "m " .. tostring(s) .. "s"
end

dailyViewFor = function(st)
	st = st or {}
	local raw = DailyLogic.sanitizeDaily(st.daily)
	if type(st.dailyEarn) == "number" and raw.day == DailyLogic.dayIndex(os.time()) then
		raw.progress.earn = st.dailyEarn
	end
	return DailyLogic.view(raw, os.time())
end

local dailyBanner =
	glassCard(root, "DailyBanner", UDim2.new(0.5, 0, 0, D.ActionsY), UDim2.fromOffset(300, 38), Vector2.new(0.5, 0), {
		radius = 10,
		stroke = P.green,
		strokeTransparency = 0.12,
		ticks = true,
		scanlines = false,
	})
dailyBanner.Visible = false
dailyBanner.ZIndex = 16
local dailyBannerLabel = makeLabel(
	dailyBanner,
	"DailyBannerText",
	"",
	UDim2.fromOffset(8, 4),
	UDim2.new(1, -16, 1, -8),
	Vector2.new(0, 0),
	FONT_HEADING,
	12,
	WHITE,
	Enum.TextXAlignment.Center,
	17
)
local dailyBannerToken = 0
showDailyBanner = function(text)
	dailyBannerToken += 1
	local myToken = dailyBannerToken
	dailyBannerLabel.Text = text
	fitLabel(dailyBannerLabel, 284, 30, 12, 10, 0.68)
	dailyBanner.Visible = true
	local scale = ensureScale(dailyBanner)
	scale.Scale = 1.12
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(1.8, function()
		if dailyBannerToken == myToken then
			dailyBanner.Visible = false
		end
	end)
end

local comebackCard =
	glassCard(root, "ComebackCard", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(320, 178), Vector2.new(0.5, 0.5), {
		radius = 10,
		stroke = P.cyan,
		strokeTransparency = 0.1,
		ticks = true,
	})
comebackCard.Visible = false
comebackCard.ZIndex = 18
makeLabel(
	comebackCard,
	"ComebackTitle",
	"WELCOME BACK",
	UDim2.fromOffset(16, 12),
	UDim2.new(1, -32, 0, 24),
	Vector2.new(0, 0),
	FONT_HEADING,
	16,
	P.cyanSoft,
	Enum.TextXAlignment.Left,
	19
)
local comebackAmount = makeLabel(
	comebackCard,
	"ComebackAmount",
	"",
	UDim2.fromOffset(16, 40),
	UDim2.new(1, -32, 0, 28),
	Vector2.new(0, 0),
	FONT_HEADING,
	20,
	P.green,
	Enum.TextXAlignment.Left,
	19
)
local comebackLine = makeLabel(
	comebackCard,
	"ComebackLine",
	"",
	UDim2.fromOffset(16, 74),
	UDim2.new(1, -32, 0, 42),
	Vector2.new(0, 0),
	FONT_BODY,
	12,
	WHITE,
	Enum.TextXAlignment.Left,
	19
)
comebackLine.TextWrapped = true
local comebackBtnH = math.ceil(GuiLayout.touchTargetSize(44, hudScale))
newButton(
	comebackCard,
	"ComebackButton",
	"CONTINUE",
	UDim2.new(1, -16, 1, -12),
	UDim2.fromOffset(150, comebackBtnH),
	Vector2.new(1, 1),
	{
		style = "primary",
		radius = 10,
		labelSize = 12,
		onClick = function()
			comebackCard.Visible = false
			sfx("ui_click")
		end,
	}
)

maybeShowComeback = function(st)
	if comebackShown then
		return
	end
	local cb = st and st.dailyComeback
	if type(cb) ~= "table" or type(cb.amount) ~= "number" or cb.amount <= 0 then
		return
	end
	comebackShown = true
	comebackAmount.Text = "+$" .. commaNumber(cb.amount) .. " COINS"
	comebackLine.Text = tostring(cb.line or DailyLogic.ComebackLine)
	fitLabel(comebackLine, 288, 42, 12, 10, 0.52)
	comebackCard.Visible = true
	popButton(comebackCard)
end

updateDailyPanel = function(st)
	local refs = dailyPanelRefs
	if not refs then
		return
	end
	local view = dailyViewFor(st)
	refs.streakValue.Text = tostring(view.streak) .. (if view.streak == 1 then " DAY" else " DAYS")
	if view.nextBonus == 0 then
		refs.nextBonus.Text = "7-day bonus earned. Each new day starts at day 1."
	else
		local bonusCoins = if view.nextBonus == 3 then view.bonusAt3 else view.bonusAt7
		refs.nextBonus.Text = "Next streak bonus: day "
			.. tostring(view.nextBonus)
			.. " (+$"
			.. commaNumber(bonusCoins)
			.. ")"
	end
	for i, mark in ipairs(refs.marks) do
		local on = i <= view.marks
		mark.BackgroundColor3 = if on then P.cyan else P.bgInner
		local stroke = mark:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if on then P.cyan else P.blue
			stroke.Transparency = if on then 0.05 else 0.6
		end
	end
	for i, goal in ipairs(view.goals) do
		local r = refs.goals[i]
		if r then
			r.label.Text = goal.label
			r.progress.Text = tostring(math.floor(goal.progress)) .. " / " .. tostring(goal.target)
			r.fill.Size = UDim2.fromScale(math.clamp(goal.progress / math.max(1, goal.target), 0, 1), 1)
			r.fill.BackgroundColor3 = if goal.claimed then P.green else P.cyan
			r.reward.Text = if goal.claimed
				then "Reward paid: +$" .. commaNumber(goal.reward)
				else "Reward: +$" .. commaNumber(goal.reward)
			r.button.Label.Text = if goal.claimed then "CLAIMED" else "CLAIM"
			r.button:SetAttribute("Enabled", goal.canClaim)
			applyButtonStyle(r.button, if goal.canClaim then "primary" else "secondary", goal.canClaim)
		end
	end
	refs.resetLabel.Text = "Resets in " .. resetClock(view.resetIn)
end

claimDailyFlow = function(index)
	if claimBusy then
		return
	end
	claimBusy = true
	task.spawn(function()
		local callOk, success, result = pcall(function()
			return ClaimDaily:InvokeServer(index)
		end)
		claimBusy = false
		if not callOk or success ~= true then
			sfx("ui_error")
			toast(if type(result) == "string" then result else "Could not claim that goal.")
			return
		end
		if type(result) ~= "table" then
			return
		end
		local payout = tonumber(result.payout) or 0
		local bonus = tonumber(result.bonus) or 0
		sfx("coin")
		popLabel(cashValue, 1.15)
		if bonus > 0 then
			showDailyBanner(tostring(result.streak) .. "-DAY STREAK  +$" .. commaNumber(payout))
		else
			showDailyBanner("DAILY GOAL CLAIMED  +$" .. commaNumber(payout))
		end
		-- The server pushes the new full state over StateChanged before the claim returns.
		refresh()
	end)
end

local function buildDailyPanel()
	local refs = { goals = {}, marks = {} }
	dailyPanelRefs = refs
	local streakRow = addRow(92)
	colorBar(streakRow, 92, P.cyan)
	makeLabel(
		streakRow,
		"StreakCaption",
		"DAILY STREAK",
		UDim2.fromOffset(16, 6),
		UDim2.new(1, -30, 0, 16),
		Vector2.new(0, 0),
		FONT_HEADING,
		12,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	refs.streakValue = makeLabel(
		streakRow,
		"StreakValue",
		"0 DAYS",
		UDim2.fromOffset(16, 22),
		UDim2.fromOffset(180, 22),
		Vector2.new(0, 0),
		FONT_HEADING,
		15,
		WHITE,
		Enum.TextXAlignment.Left
	)
	refs.nextBonus = makeLabel(
		streakRow,
		"NextBonus",
		"",
		UDim2.fromOffset(16, 47),
		UDim2.new(1, -70, 0, 14),
		Vector2.new(0, 0),
		FONT_BODY,
		12,
		P.muted,
		Enum.TextXAlignment.Left
	)
	for i = 1, 7 do
		local mark = glassCard(
			streakRow,
			"StreakMark" .. i,
			UDim2.new(1, -16 - (8 - i) * 26, 0, 68),
			UDim2.fromOffset(22, 10),
			Vector2.new(0, 0),
			{
				radius = 4,
				color = P.bgInner,
				stroke = P.blue,
				strokeTransparency = 0.6,
				strokeThickness = 1,
				ticks = false,
				scanlines = false,
			}
		)
		table.insert(refs.marks, mark)
	end
	local btnH = math.ceil(GuiLayout.touchTargetSize(44, hudScale))
	for i = 1, 3 do
		local rowH = math.max(84, btnH + 22)
		local row = addRow(rowH)
		colorBar(row, rowH, P.blue)
		local gLabel = makeLabel(
			row,
			"GoalLabel_" .. i,
			"",
			UDim2.fromOffset(16, 6),
			UDim2.new(1, -140, 0, 18),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			13,
			WHITE,
			Enum.TextXAlignment.Left
		)
		local gProg = makeLabel(
			row,
			"GoalProgress_" .. i,
			"0 / 1",
			UDim2.new(1, -130, 0, 6),
			UDim2.fromOffset(88, 18),
			Vector2.new(0, 0),
			FONT_BODY,
			12,
			P.cyanSoft,
			Enum.TextXAlignment.Right
		)
		local bar =
			glassCard(row, "GoalBar_" .. i, UDim2.fromOffset(16, 30), UDim2.new(1, -140, 0, 8), Vector2.new(0, 0), {
				radius = 100,
				color = P.bgInner,
				stroke = P.blue,
				strokeTransparency = 0.55,
				strokeThickness = 1,
				ticks = false,
				scanlines = false,
			})
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = P.cyan
		fill.BorderSizePixel = 0
		fill.ZIndex = 3
		fill.Parent = bar
		addCorner(fill, 100)
		local reward = makeLabel(
			row,
			"GoalReward_" .. i,
			"",
			UDim2.fromOffset(16, 45),
			UDim2.fromOffset(170, 16),
			Vector2.new(0, 0),
			FONT_BODY,
			12,
			P.green,
			Enum.TextXAlignment.Left
		)
		local claimBtn = newButton(
			row,
			"ClaimDaily_" .. i,
			"CLAIM",
			UDim2.new(1, -12, 0.5, 0),
			UDim2.fromOffset(106, btnH),
			Vector2.new(1, 0.5),
			{
				style = "secondary",
				radius = 10,
				labelSize = 12,
				minLabelSize = 10,
				enabled = false,
				onClick = function()
					claimDailyFlow(i)
				end,
			}
		)
		refs.goals[i] = { label = gLabel, progress = gProg, fill = fill, reward = reward, button = claimBtn }
	end
	local resetRow = addRow(40, nil, true)
	refs.resetLabel = makeLabel(
		resetRow,
		"DailyReset",
		"",
		UDim2.fromOffset(4, 0),
		UDim2.new(0.55, -4, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		12,
		P.muted,
		Enum.TextXAlignment.Left
	)
	makeLabel(
		resetRow,
		"DailyUtc",
		"New goals 00:00 UTC",
		UDim2.new(0.55, 4, 0, 0),
		UDim2.new(0.45, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		12,
		P.muted,
		Enum.TextXAlignment.Right
	)
	updateDailyPanel(state)
	task.spawn(function()
		while panelKind == "daily" do
			task.wait(5)
			if panelKind == "daily" then
				updateDailyPanel(state)
			end
		end
	end)
end

local panelTitles = {
	pack = "PACK INFO",
	shop = "SHOP & SELL",
	index = "INDEX",
	units = "UNITS",
	inv = "INVENTORY",
	rebirth = "REBIRTH",
	helpers = "STUDIO ASSISTANTS",
	treadmill = "SPEED",
	upgrades = "UPGRADE BOARD",
	settings = "SETTINGS",
	daily = "DAILY GOALS",
}

local function playWindowOpen(frame, glow, baseScale)
	local scale = frame:FindFirstChild("Scale")
	baseScale = baseScale or 1
	if scale then
		scale.Scale = baseScale * 0.9
	end
	if glow then
		glow.BackgroundTransparency = 0.5
	end
	task.spawn(function()
		if scale then
			TweenService
				:Create(
					scale,
					TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = baseScale }
				)
				:Play()
		end
		if glow then
			TweenService:Create(
				glow,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 0.3 }
			):Play()
			task.wait(0.14)
			TweenService:Create(
				glow,
				TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 0.86 }
			):Play()
		end
	end)
end

openPanel = function(kind, quiet)
	clearContent()
	panelKind = kind
	panelSigNow = panelSig(kind, state)
	panelTitle.Text = string.upper(panelTitles[kind] or "INFO")
	if kind == "pack" then
		buildPackPanel()
	elseif kind == "shop" then
		buildShopPanel()
	elseif kind == "index" then
		buildIndexPanel()
	elseif kind == "units" then
		renderUnitsPanel(state)
	elseif kind == "inv" then
		buildInvPanel()
	elseif kind == "rebirth" then
		buildRebirthPanel()
	elseif kind == "helpers" then
		buildHelpersPanel()
	elseif kind == "upgrades" then
		buildUpgradesPanel()
	elseif kind == "treadmill" then
		buildTreadmillPanel()
	elseif kind == "settings" then
		buildSettingsPanel()
	elseif kind == "daily" then
		buildDailyPanel()
	end
	if not quiet then
		sfx("ui_open")
		overlay.Visible = true
		overlay.BackgroundTransparency = 0.65
		TweenService:Create(
			overlay,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 0.35 }
		):Play()
		playWindowOpen(panel, panelGlow, 1)
	end
	if pendingPopName then
		local pb = findButtonByName(pendingPopName)
		if pb then
			popButton(pb)
		end
		pendingPopName = nil
	end
end

closePanel = function()
	overlay.Visible = false
	clearContent()
	panelKind = nil
	sfx("ui_close")
end

-- ===== Pack result popup =====
local resOverlay = Instance.new("Frame")
resOverlay.Name = "ResultOverlay"
resOverlay.Size = UDim2.fromScale(1, 1)
resOverlay.BackgroundColor3 = Color3.fromRGB(2, 8, 18)
resOverlay.BackgroundTransparency = 0.35
resOverlay.BorderSizePixel = 0
resOverlay.Active = true
resOverlay.Visible = false
resOverlay.Parent = hud

local resW, resH = GuiTheme.panelSize(virtualW, virtualH)
local resShadow = Instance.new("Frame")
resShadow.Name = "ResultShadow"
resShadow.AnchorPoint = Vector2.new(0.5, 0.5)
resShadow.Position = UDim2.fromScale(0.5, 0.5)
resShadow.Size = UDim2.fromOffset(resW + 4, resH + 4)
resShadow.BackgroundColor3 = P.shadow
resShadow.BackgroundTransparency = L.shadowTransparency
resShadow.BorderSizePixel = 0
resShadow.Parent = resOverlay
addCorner(resShadow, L.cornerRadius)

local resGlow = Instance.new("Frame")
resGlow.Name = "ResultGlow"
resGlow.AnchorPoint = Vector2.new(0.5, 0.5)
resGlow.Position = UDim2.fromScale(0.5, 0.5)
resGlow.Size = UDim2.fromOffset(resW + 8, resH + 8)
resGlow.BackgroundColor3 = L.edge
resGlow.BackgroundTransparency = L.glowTransparency
resGlow.BorderSizePixel = 0
resGlow.Parent = resOverlay
addCorner(resGlow, L.cornerRadius)

local resPanel = Instance.new("Frame")
resPanel.Name = "ResultPanel"
resPanel.AnchorPoint = Vector2.new(0.5, 0.5)
resPanel.Position = UDim2.fromScale(0.5, 0.5)
resPanel.Size = UDim2.fromOffset(resW, resH)
resPanel.BackgroundColor3 = CARD_FILL
resPanel.BorderSizePixel = 0
resPanel.Parent = resOverlay
addCorner(resPanel, L.cornerRadius)
addStroke(resPanel, D.Hairline, L.edge, L.edgeTransparency)
addGradient(resPanel, L.glassTop, L.glassBottom, 90)
addSystemTicks(resPanel, L.edge, 14, L.tickThickness, 0.05)
addSystemScanlines(resPanel, resH)
local resScale = Instance.new("UIScale")
resScale.Name = "Scale"
resScale.Scale = 1
resScale.Parent = resPanel

local resHeader = Instance.new("Frame")
resHeader.Name = "HeaderStrip"
resHeader.Size = UDim2.new(1, 0, 0, 58)
resHeader.BackgroundColor3 = CARD_FILL
resHeader.BorderSizePixel = 0
resHeader.ZIndex = 2
resHeader.Parent = resPanel
addCorner(resHeader, L.cornerRadius)
addGradient(resHeader, L.headerTop, L.headerBottom, 90)
local resHeaderLine = Instance.new("Frame")
resHeaderLine.Name = "HeaderLine"
resHeaderLine.Size = UDim2.new(1, 0, 0, 2)
resHeaderLine.Position = UDim2.new(0, 0, 1, -2)
resHeaderLine.BackgroundColor3 = CARD_FILL
resHeaderLine.BorderSizePixel = 0
resHeaderLine.ZIndex = 3
resHeaderLine.Parent = resHeader
addGradient(resHeaderLine, L.headerLineTop, L.headerLineBottom, 0)

local resTitle = makeLabel(
	resPanel,
	"ResTitle",
	"PACK OPENED",
	UDim2.fromOffset(16, 7),
	UDim2.new(1, -32, 0, 24),
	Vector2.new(0, 0),
	FONT_HEADING,
	13,
	WHITE,
	Enum.TextXAlignment.Left,
	3
)
fitLabel(resTitle, 280, 24, 13, 9, 0.68)
local resSub = makeLabel(
	resPanel,
	"ResSub",
	"",
	UDim2.fromOffset(16, 33),
	UDim2.new(1, -32, 0, 18),
	Vector2.new(0, 0),
	FONT_BODY,
	11,
	P.cyanSoft,
	Enum.TextXAlignment.Left,
	3
)
fitLabel(resSub, 280, 18, 11, 8, 0.52)

local resGrid = Instance.new("ScrollingFrame")
resGrid.Name = "Cards"
resGrid.Position = UDim2.fromOffset(14, 66)
resGrid.Size = UDim2.new(1, -28, 1, -124)
resGrid.BackgroundColor3 = P.bgInner
resGrid.BackgroundTransparency = 0.2
resGrid.BorderSizePixel = 0
resGrid.ScrollBarThickness = GuiTheme.Units.ScrollBar
resGrid.ScrollBarImageColor3 = P.cyan
resGrid.ScrollBarImageTransparency = 0.25
resGrid.CanvasSize = UDim2.new(0, 0, 0, 0)
resGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
resGrid.Parent = resPanel
addCorner(resGrid, L.cornerRadius)
addStroke(resGrid, 1, L.edge, L.wellEdgeTransparency)
local resLayout = Instance.new("UIGridLayout")
resLayout.Name = "Grid"
resLayout.SortOrder = Enum.SortOrder.LayoutOrder
resLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
resLayout.Parent = resGrid
local resPad = Instance.new("UIPadding")
resPad.PaddingTop = UDim.new(0, 8)
resPad.PaddingLeft = UDim.new(0, 8)
resPad.PaddingBottom = UDim.new(0, 8)
resPad.PaddingRight = UDim.new(0, 8)
resPad.Parent = resGrid

local resCloseH = math.ceil(GuiLayout.touchTargetSize(42, hudScale))
local resClose = newButton(
	resPanel,
	"ResClose",
	"OK",
	UDim2.new(0.5, 0, 1, -10),
	UDim2.fromOffset(140, resCloseH),
	Vector2.new(0.5, 1),
	{
		style = "primary",
		radius = 12,
		labelSize = 12,
		minLabelSize = 9,
		onClick = function()
			resOverlay.Visible = false
			sfx("ui_close")
		end,
	}
)
resClose.ZIndex = 4

local lastResult = nil

showResults = function(result, silent)
	if not result then
		return
	end
	lastResult = result
	for _, c in ipairs(resGrid:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local cols = GuiTheme.resultColumns(resW)
	local cellW = GuiTheme.resultCellWidth(resW, cols)
	resLayout.CellSize = UDim2.fromOffset(cellW, 96)
	resLayout.CellPadding = UDim2.fromOffset(8, 8)
	local counts = {}
	for _, card in ipairs(result.cards) do
		counts[card.rarity] = (counts[card.rarity] or 0) + 1
	end
	local parts = {}
	for _, r in ipairs(RARITY_ORDER) do
		if counts[r] then
			table.insert(parts, r .. " " .. counts[r])
		end
	end
	resTitle.Text = string.upper(result.packName) .. " OPENED"
	fitLabel(resTitle, resW - 40, 24, 13, 9, 0.68)
	resSub.Text = #result.cards .. " cards  ·  " .. table.concat(parts, "  ·  ")
	fitLabel(resSub, resW - 40, 18, 11, 8, 0.52)
	for i, card in ipairs(result.cards) do
		local rarityColor = RARITY_COLORS[card.rarity] or P.cyan
		local tile = glassCard(
			resGrid,
			"Card_" .. card.id,
			UDim2.fromOffset(0, 0),
			UDim2.fromOffset(cellW, 78),
			Vector2.new(0, 0),
			{
				radius = 10,
				top = Color3.fromRGB(18, 42, 80),
				bottom = P.bgChip,
				stroke = rarityColor,
				strokeTransparency = 0.25,
				strokeThickness = 1.4,
			}
		)
		tile.LayoutOrder = i
		local bar = Instance.new("Frame")
		bar.Name = "RarityBar"
		bar.Size = UDim2.fromOffset(4, 64)
		bar.Position = UDim2.fromOffset(5, 7)
		bar.BackgroundColor3 = rarityColor
		bar.BorderSizePixel = 0
		bar.Parent = tile
		addCorner(bar, 100)
		local title = makeLabel(
			tile,
			"Title",
			card.name,
			UDim2.fromOffset(16, 7),
			UDim2.new(1, -24, 0, 40),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			12,
			WHITE,
			Enum.TextXAlignment.Left
		)
		title.TextWrapped = true
		fitLabel(title, cellW - 30, 38, 12, 12, 0.52)
		local extra = if card.isNew then "  ·  NEW!" else ("  ·  Rank " .. card.rank .. "/" .. GameConfig.MaxCardRank)
		local info = makeLabel(
			tile,
			"Info",
			card.rarity .. "  ·  " .. card.genre .. "  ·  +" .. card.income .. "/s" .. extra,
			UDim2.fromOffset(16, 52),
			UDim2.new(1, -24, 0, 24),
			Vector2.new(0, 0),
			FONT_BODY,
			MIN_TEXT_SIZE,
			P.muted,
			Enum.TextXAlignment.Left
		)
		info.TextWrapped = true
		fitLabel(info, cellW - 30, 24, 12, 12, 0.5)
		if card.isNew then
			info.TextColor3 = rarityColor
		end
	end
	if silent then
		return
	end
	resOverlay.Visible = true
	resOverlay.BackgroundTransparency = 0.65
	TweenService:Create(
		resOverlay,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 0.35 }
	):Play()
	playWindowOpen(resPanel, resGlow, 1)
	sfx("ui_open")
	pcall(function()
		AudioController.playMusicMoment("pack_open_loop", AudioLogic.PackMomentSeconds)
	end)
	local bestRarity = FeelLogic.bestRarity(result.cards)
	pcall(function()
		FeelController.trigger("pack_open", { rarity = bestRarity })
	end)
end

relayout = function()
	panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
	resW, resH = GuiTheme.panelSize(virtualW, virtualH)
	-- Phone layout: panel and results panel sit in the safe area above Roblox's jump button
	-- (36 px top bar, 94 px bottom = 70 px jump circle + 24 px margin). Coordinates are screen pixels.
	local vw, vh = hud.AbsoluteSize.X, hud.AbsoluteSize.Y
	if vw <= 0 or vh <= 0 then
		vw, vh = virtualW * hudScale, virtualH * hudScale
	end
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	-- Phone layout: rows stack from measured row bottoms. Small landscape phones (vw > vh, vh <= 500)
	-- use one row of six action buttons so the HUD column ends above the left thumbstick and the raw
	-- movement buttons can move below PULL/TRAIN in MovementClient.
	local hl = GuiLayout.hudLayout(vw, vh)
	local topBarY = hl.topBarY
	local topBarH = hl.topBarH
	local columnW = hl.width
	topBar.Position = UDim2.fromOffset(D.Margin, topBarY)
	topBar.Size = UDim2.fromOffset(columnW - D.Margin * 2, topBarH)
	local topBarShadow = root:FindFirstChild("TopBar_Shadow")
	if topBarShadow and topBarShadow:IsA("Frame") then
		topBarShadow.Position = UDim2.fromOffset(D.Margin, topBarY)
		topBarShadow.Size = UDim2.fromOffset(columnW - D.Margin * 2, topBarH)
	end
	local actionH = hl.actionH
	local cols = hl.actionCols
	local rows = hl.actionRows
	local actionsW = columnW - D.Margin * 2
	local actionWNow = hl.actionW
	actions.Position = UDim2.fromOffset(D.Margin, hl.actionsY)
	actions.Size = UDim2.fromOffset(actionsW, hl.actionsH)
	for index, name in ipairs(ACTION_BUTTON_ORDER) do
		local child = actions:FindFirstChild(name)
		if child and child:IsA("TextButton") then
			local col = ((index - 1) % cols) + 1
			local rowIndex = math.floor((index - 1) / cols) + 1
			child.Position =
				UDim2.fromOffset((col - 1) * (actionWNow + D.ActionGap), (rowIndex - 1) * (actionH + D.ActionGap))
			child.Size = UDim2.fromOffset(actionWNow, actionH)
		end
	end
	local utilH = hl.utilH
	slowRow.Position = UDim2.fromOffset(D.Margin, hl.utilityY)
	local switchH = math.max(26, math.ceil(GuiLayout.touchTargetSize(26, hudScale)))
	local switchW = math.max(52, math.ceil(GuiLayout.touchTargetSize(52, hudScale)))
	if switchH > utilH then
		switchH = utilH
	end
	if switchW > 140 then
		switchW = 140
	end
	slowSwitch.AnchorPoint = Vector2.new(0, 0.5)
	slowSwitch.Position = UDim2.new(0, 7, 0.5, 0)
	slowSwitch.Size = UDim2.fromOffset(switchW, switchH)
	-- Keep the SLOW MODE label clear of the 44 px switch on compact landscape phones.
	local slowLabelX = 7 + switchW + 6
	local slowRowW = math.max(150, slowLabelX + 84)
	slowRow.Size = UDim2.fromOffset(slowRowW, utilH)
	local slowLabel = slowRow:FindFirstChild("SlowLabel")
	if slowLabel and slowLabel:IsA("TextLabel") then
		slowLabel.Position = UDim2.new(0, slowLabelX, 0, 0)
		slowLabel.Size = UDim2.new(1, -slowLabelX - 4, 1, 0)
	end
	local slowKnob = slowSwitch:FindFirstChild("Knob")
	if slowKnob and slowKnob:IsA("Frame") then
		slowKnob.Size = UDim2.fromOffset(math.max(18, math.floor(switchW * 0.42)), math.max(18, switchH - 8))
	end
	friendRow.Position = UDim2.fromOffset(D.Margin + 156, hl.utilityY)
	friendRow.Size = UDim2.fromOffset(146, utilH)
	local friendPlus = friendRow:FindFirstChild("FriendPlus")
	if friendPlus and friendPlus:IsA("TextButton") then
		local fp = math.ceil(GuiLayout.touchTargetSize(28, hudScale))
		friendPlus.Size = UDim2.fromOffset(fp, fp)
	end
	x2Button.Position = UDim2.fromOffset(D.Margin + 308, hl.utilityY)
	x2Button.Size = UDim2.fromOffset(46, math.max(38, math.ceil(GuiLayout.touchTargetSize(38, hudScale))))
	goalCard.Position = UDim2.fromOffset(D.Margin, hl.goalY)
	goalCard.Size = UDim2.fromOffset(columnW - D.Margin * 2, FH.GoalHeight)
	dailyBanner.Position = UDim2.new(0.5, 0, 0, topBarY + topBarH + 6)
	local pr = GuiLayout.centerPanel(panelW * hudScale, panelH * hudScale, safe)
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Position = UDim2.fromOffset(pr.x, pr.y)
	panel.Size = UDim2.fromOffset(pr.w, pr.h)
	panelTitle.TextSize = GuiTheme.typeSize("PanelTitle", virtualW >= 800)
	panelShadow.AnchorPoint = Vector2.new(0, 0)
	panelShadow.Position = UDim2.fromOffset(pr.x - 2, pr.y - 2)
	panelShadow.Size = UDim2.fromOffset(pr.w + 4, pr.h + 4)
	panelGlow.AnchorPoint = Vector2.new(0, 0)
	panelGlow.Position = UDim2.fromOffset(pr.x - 4, pr.y - 4)
	panelGlow.Size = UDim2.fromOffset(pr.w + 8, pr.h + 8)
	local rr = GuiLayout.centerPanel(resW * hudScale, resH * hudScale, safe)
	resPanel.AnchorPoint = Vector2.new(0, 0)
	resPanel.Position = UDim2.fromOffset(rr.x, rr.y)
	resPanel.Size = UDim2.fromOffset(rr.w, rr.h)
	resShadow.AnchorPoint = Vector2.new(0, 0)
	resShadow.Position = UDim2.fromOffset(rr.x - 2, rr.y - 2)
	resShadow.Size = UDim2.fromOffset(rr.w + 4, rr.h + 4)
	resGlow.AnchorPoint = Vector2.new(0, 0)
	resGlow.Position = UDim2.fromOffset(rr.x - 4, rr.y - 4)
	resGlow.Size = UDim2.fromOffset(rr.w + 8, rr.h + 8)
	-- 44 px touch targets: SpeedPlus, the settings gear and the panel close button.
	local plusSize = GuiLayout.touchTargetSize(32, hudScale)
	speedPlus.Size = UDim2.fromOffset(plusSize, plusSize)
	local gearSize = GuiLayout.touchTargetSize(36, hudScale)
	settingsButton.Size = UDim2.fromOffset(gearSize, gearSize)
	local closeSize = GuiLayout.touchTargetSize(36, hudScale)
	closeButton.Size = UDim2.fromOffset(closeSize, closeSize)
	slowHint.Position = UDim2.fromOffset(D.Margin, 268)
	slowHint.Size = UDim2.fromOffset(math.clamp(columnW - D.Margin * 2, 280, D.Width - D.Margin * 2), 92)
	local hintBtnH = math.max(44, math.ceil(GuiLayout.touchTargetSize(44, hudScale)))
	if slowHintOn then
		slowHintOn.Size = UDim2.new(0.6, -14, 0, hintBtnH)
	end
	if slowHintOff then
		slowHintOff.Size = UDim2.new(0.4, -10, 0, hintBtnH)
	end
	local toastW = math.min(D.ToastWidth, virtualW - D.Margin * 2)
	local toastRect = GuiLayout.toastAbovePull(vw, vh, toastW, TOAST_HEIGHT, hudScale)
	toastLabel.AnchorPoint = Vector2.new(0, 0)
	toastLabel.Size = UDim2.fromOffset(toastRect.w / hudScale, toastRect.h / hudScale)
	toastLabel.Position = UDim2.fromOffset(toastRect.x / hudScale, toastRect.y / hudScale)
	fitLabel(toastLabel, math.max(40, toastRect.w / hudScale - 32), toastRect.h / hudScale - 8, 13, 12, 0.52)
	if syncSlowModeUi then
		syncSlowModeUi()
	end
	if overlay.Visible and panelKind == "units" and unitsView.Visible then
		renderUnitsPanel(state)
	elseif resOverlay.Visible and lastResult then
		showResults(lastResult, true)
	end
end

-- Apply the phone layout once at startup so panels clear the jump button on the first join.
relayout()
-- 0.44.0: sample frame rate for the auto SLOW MODE hint until it shows or is answered.
ensurePerfSampler()

-- ===== Purchase and settings flows =====
local lastCoins, lastSpeed = nil, nil

buyUpgradeFlow = function(name)
	task.spawn(function()
		local ok, success, msg = pcall(function()
			return BuyUpgrade:InvokeServer(name)
		end)
		if ok then
			toast(msg or (success and "Upgraded." or "Cannot buy."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Upgrade failed.")
			sfx("ui_error")
		end
		local bought = ok and success == true
		-- The server pushes the new state over StateChanged; no extra GetState call is needed.
		if state then
			refresh()
		end
		if bought then
			popLabel(cashValue, 1.12)
			pendingPopName = "Buy_" .. name
		end
		if overlay.Visible and panelKind == "upgrades" then
			openPanel("upgrades", true)
		end
	end)
end

confirmRebirthFlow = function()
	task.spawn(function()
		local ok, success, msg = pcall(function()
			return Rebirth:InvokeServer()
		end)
		if ok then
			toast(msg or (success and "Rebirth complete." or "Cannot rebirth."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Rebirth failed.")
			sfx("ui_error")
		end
		local bought = ok and success == true
		-- The server pushes the new state over StateChanged; no extra GetState call is needed.
		if state then
			refresh()
		end
		if bought then
			popLabel(cashValue, 1.12)
			popLabel(speedValue, 1.12)
			pendingPopName = "ConfirmRebirth"
		end
		if overlay.Visible and panelKind == "rebirth" then
			openPanel("rebirth", true)
		end
	end)
end

buyHelperFlow = function(tier)
	task.spawn(function()
		local ok, success, msg = pcall(function()
			return BuyHelper:InvokeServer(tier)
		end)
		if ok then
			toast(msg or (success and "Helper hired." or "Cannot buy helper."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Helper purchase failed.")
			sfx("ui_error")
		end
		local bought = ok and success == true
		-- The server pushes the new state over StateChanged; no extra GetState call is needed.
		if state then
			refresh()
		end
		if bought then
			popLabel(cashValue, 1.12)
			pendingPopName = "BuyHelper_" .. tier
		end
		if overlay.Visible and panelKind == "helpers" then
			openPanel("helpers", true)
		end
	end)
end

buyTreadmillFlow = function()
	task.spawn(function()
		local ok, success, msg = pcall(function()
			return UpgradeTreadmill:InvokeServer()
		end)
		if ok then
			toast(msg or (success and "Treadmill upgraded." or "Cannot upgrade treadmill."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Treadmill upgrade failed.")
			sfx("ui_error")
		end
		local bought = ok and success == true
		-- The server pushes the new state over StateChanged; no extra GetState call is needed.
		if state then
			refresh()
		end
		if bought then
			popLabel(cashValue, 1.12)
			popLabel(speedValue, 1.12)
			pendingPopName = "BuyTreadmillLevel"
		end
		if overlay.Visible and panelKind == "treadmill" then
			openPanel("treadmill", true)
		end
	end)
end

changeAudioSettings = function(muted, musicBalance, effectsBalance, ambienceBalance)
	sfx("ui_toggle")
	local clean = AudioLogic.sanitizeSettings({
		audioMuted = muted == true,
		audioMusicVolume = musicBalance,
		audioEffectsVolume = effectsBalance,
		audioAmbienceVolume = ambienceBalance,
	})
	pcall(function()
		AudioController.applySettings(
			clean.audioMuted,
			clean.audioVolume,
			clean.audioMusicVolume,
			clean.audioEffectsVolume,
			clean.audioAmbienceVolume
		)
	end)
	if state then
		state.audioMuted = clean.audioMuted
		state.audioVolume = clean.audioVolume
		state.audioMusicVolume = clean.audioMusicVolume
		state.audioEffectsVolume = clean.audioEffectsVolume
		state.audioAmbienceVolume = clean.audioAmbienceVolume
	end
	if overlay.Visible and panelKind == "settings" then
		openPanel("settings", true)
	end
	task.spawn(function()
		local ok, saved = pcall(function()
			return SetAudioSettings:InvokeServer(
				clean.audioMuted,
				clean.audioVolume,
				clean.audioMusicVolume,
				clean.audioEffectsVolume,
				clean.audioAmbienceVolume
			)
		end)
		if not ok or saved == false then
			toast("Sound settings could not be saved.")
		end
	end)
end

changeSlowMode = function(enabled)
	enabled = enabled == true
	if slowMode == enabled then
		return
	end
	sfx("ui_toggle")
	slowMode = enabled
	player:SetAttribute("SlowMode", slowMode)
	if state then
		state.slowMode = slowMode
	end
	if slowMode then
		hideSlowHint()
	end
	ensurePerfSampler()
	syncSlowModeUi()
	if overlay.Visible and panelKind == "settings" then
		openPanel("settings", true)
	end
	task.spawn(function()
		local ok, saved = pcall(function()
			return SetSlowMode:InvokeServer(slowMode)
		end)
		if not ok or saved == false then
			toast("Slow mode setting could not be saved.")
		end
	end)
end

-- ===== State refresh =====
refresh = function()
	if not state then
		return
	end
	-- Restore the saved SLOW MODE setting on join and keep the switch in sync.
	if state.slowMode ~= nil then
		local savedSlow = state.slowMode == true
		if slowMode ~= savedSlow then
			slowMode = savedSlow
			player:SetAttribute("SlowMode", slowMode)
			syncSlowModeUi()
			if overlay.Visible and panelKind == "settings" then
				openPanel("settings", true)
			end
		end
	end
	pcall(function()
		AudioController.applySettings(
			state.audioMuted == true,
			state.audioVolume,
			state.audioMusicVolume,
			state.audioEffectsVolume,
			state.audioAmbienceVolume
		)
	end)
	local speed = tonumber(state.speed) or 0
	local coins = tonumber(state.coins) or 0
	speedValue.Text = formatSpeed(speed)
	cashValue.Text = formatMoney(coins)
	local helperInc = state.helperIncome or 0
	local cardInc = math.max(0, (state.incomePerSecond or 0) - helperInc)
	incomeValue.Text = "+$" .. formatRate(cardInc) .. "/s  x" .. formatMult(GameLogic.rebirthMultiplier(state))
	if helperInc > 0 then
		incomeValue.Position = UDim2.new(0, 43, 0, 22)
		incomeValue.Size = UDim2.new(1, -48, 0, 14)
		fitLabel(incomeValue, 92, 14, 12, 12, 0.52)
		helperIncomeValue.Text = "+$" .. formatRate(helperInc) .. "/s HELP"
		helperIncomeValue.Visible = true
		fitLabel(helperIncomeValue, 92, 12, 12, 12, 0.52)
	else
		incomeValue.Position = UDim2.new(0, 43, 0, 26)
		incomeValue.Size = UDim2.new(1, -48, 0, 16)
		fitLabel(incomeValue, 92, 16, 12, 12, 0.52)
		helperIncomeValue.Visible = false
	end

	lastGoal = FirstHelpLogic.goalInfo(state)
	updateGoalCard()
	local dailyView = dailyViewFor(state)
	dailyDot.Visible = dailyView.ready
	if overlay.Visible and panelKind == "daily" then
		updateDailyPanel(state)
	end
	maybeShowComeback(state)

	local owned = 0
	for _ in pairs(state.cards or {}) do
		owned += 1
	end
	indexButton.Badge.BadgeText.Text = tostring(owned)
	local carriedCount = #(state.carried or {})
	invButton.Badge.BadgeText.Text = tostring(carriedCount)
	invButton.Badge.Visible = carriedCount > 0

	-- Small pop when income or Speed goes up.
	if lastCoins and coins > lastCoins + 0.0001 then
		popLabel(cashValue, 1.1)
	end
	if lastSpeed and speed > lastSpeed + 0.0001 then
		popLabel(speedValue, 1.1)
	end
	lastCoins, lastSpeed = coins, speed

	if overlay.Visible and panelKind == "units" and unitsView.Visible then
		updateUnitsHeader(state)
		if unitsSignature(state) ~= unitsSigNow then
			renderUnitsPanel(state)
		end
	end
	if overlay.Visible and panelKind then
		local sig = panelSig(panelKind, state)
		if sig and sig ~= panelSigNow then
			openPanel(panelKind, true)
		end
	end
end

StateChangedEvent.OnClientEvent:Connect(function(payload)
	if StateDelta.isDelta(payload) then
		if not state then
			return
		end
		state = StateDelta.apply(state, payload)
	else
		state = payload
	end
	refresh()
end)

PackOpenedEvent.OnClientEvent:Connect(function(result)
	showResults(result)
end)

NotifyEvent.OnClientEvent:Connect(function(text)
	toast(text)
end)

local promptPanels = { UpgradeBoardPrompt = "upgrades", RebirthAltarPrompt = "rebirth", HelperStandPrompt = "helpers" }
local function hookUpgradePrompt(prompt)
	local kind = promptPanels[prompt.Name]
	if kind and not prompt:GetAttribute("HudHooked") then
		prompt:SetAttribute("HudHooked", true)
		prompt.Triggered:Connect(function()
			openPanel(kind)
		end)
	end
end
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("ProximityPrompt") then
		hookUpgradePrompt(d)
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("ProximityPrompt") then
		hookUpgradePrompt(d)
	end
end)

task.spawn(function()
	local ok, s = pcall(function()
		return GetState:InvokeServer()
	end)
	if ok and s then
		state = s
		refresh()
	end
end)

-- ===== Timers (1 Hz, no per-frame work) =====
-- Hidden while there is no global restock cycle or daily reset; do not re-enable the old fake countdown.
task.spawn(function()
	if not (HUD_FEATURES.RestockTimer or HUD_FEATURES.DailyTimer) then
		return
	end
	while true do
		local now = os.time()
		if HUD_FEATURES.RestockTimer then
			local nextRestock = (math.floor(now / 1800) + 1) * 1800
			timerRow1.TimerValue.Text = formatTime(nextRestock - now)
		end
		if HUD_FEATURES.DailyTimer then
			local nextDay = (math.floor(now / 86400) + 1) * 86400
			timerRow2.TimerValue.Text = formatTime(nextDay - now)
		end
		task.wait(1)
	end
end)
