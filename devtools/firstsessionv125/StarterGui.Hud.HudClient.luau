-- V82 wiring: round 2 (toasts, result pop-up, coin pop, daily banner, welcome-back and
-- return cards, SlowSwitch toggle art, small HUD chrome). See docs/UI_WIRE_V82.md.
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
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))
local SummonsLogic = require(ReplicatedStorage:WaitForChild("SummonsLogic"))
local SocialLogic = require(ReplicatedStorage:WaitForChild("SocialLogic"))
local PerfLogic = require(ReplicatedStorage:WaitForChild("PerfLogic"))
local ReturnLogic = require(ReplicatedStorage:WaitForChild("ReturnLogic"))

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
local PackPanelClosed = Remotes:WaitForChild("PackPanelClosed")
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
local GetLeaderboard = Remotes:WaitForChild("GetLeaderboard")
local TrailAction = Remotes:WaitForChild("TrailAction")
local SummonAction = Remotes:WaitForChild("SummonAction")
-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer actions ("accept" or "later").
local StealOfferAction = Remotes:WaitForChild("StealOfferAction")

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

-- Heading: Montserrat SemiBold. Body: Montserrat Medium.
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
local formatPayback = GuiTheme.formatPayback
local commaNumber = GuiTheme.commaNumber

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end

-- Forward declarations so callbacks created early can reach functions defined later.
local openPanel, showResults, changeAudioSettings, changeSlowMode, syncSlowModeUi, toast, refresh, renderUnitsPanel, unitActionFlow, relayout
local updateDailyPanel, maybeShowComeback, maybeShowReturn, dailyViewFor, claimDailyFlow, showDailyBanner
local closePanel, closeUnitsPanel
local trailActionFlow
local summonActionFlow

local MIN_TEXT_SIZE = 13
-- 0.63.0: panel children live in raw screen pixels (the panel frame is sized in screen px), so
-- their 44 px floor is plain pixels. GuiLayout.touchTargetSize(d, hudScale) returns a design-space
-- size, which made panel buttons 76 px tall at 640x360 and 36-42 px at 1080x1920.
local function panelTouch(designSize)
	return math.max(44, math.ceil(designSize))
end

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

-- ===== V81 panel art wiring (0.81.0) =====
-- 9-slice frames and icons from assets/ui_v81. Every lookup goes through GuiTheme
-- (GuiTheme.imageUrl, GuiTheme.slice, GuiTheme.panelArt, GuiTheme.Art.Wire). While an asset id is 0
-- imageUrl returns "", every helper returns nil and the vector glass look stays as the fallback.
local ARTW = (function()
	local ART = GuiTheme.Art
	local wire = if ART then ART.Wire else nil
	local kit = { wire = wire, panelArtTile = nil }

	local function sliceRect(name)
		local s = GuiTheme.slice(name)
		if not s then
			return nil
		end
		return Rect.new(s.center[1], s.center[2], s.center[3], s.center[4])
	end

	-- Hide the vector glass parts of a frame when its art image is on screen.
	local function quiet(frame)
		frame.BackgroundTransparency = 1
		local stroke = frame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 1
		end
		local grad = frame:FindFirstChild("Gradient")
		if grad and grad:IsA("UIGradient") then
			grad.Enabled = false
		end
		for _, c in ipairs(frame:GetChildren()) do
			if c:IsA("Frame") and (string.sub(c.Name, 1, 4) == "Tick" or string.sub(c.Name, 1, 4) == "Scan") then
				c.Visible = false
			end
		end
	end

	-- Roblox image URL for an asset stem; "" while the id is 0 (vector fallback stays).
	function kit.url(name)
		if not wire or type(name) ~= "string" then
			return ""
		end
		return GuiTheme.imageUrl(name)
	end

	-- 9-slice image child over an existing frame. Returns nil when the id is 0.
	function kit.glass(frame, name, fixed)
		local url = kit.url(name)
		local sliceCenter = if url ~= "" then sliceRect(name) else nil
		if url == "" or not sliceCenter then
			return nil
		end
		local prev = frame:FindFirstChild("Art")
		if prev then
			prev:Destroy()
		end
		local img = Instance.new("ImageLabel")
		img.Name = "Art"
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Image = url
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = sliceCenter
		if fixed then
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Size = UDim2.fromOffset(fixed.X, fixed.Y)
		else
			img.Position = UDim2.fromOffset(0, 0)
			img.Size = UDim2.fromScale(1, 1)
		end
		img.ZIndex = 0
		img.Parent = frame
		quiet(frame)
		frame:SetAttribute("Art", name)
		return img
	end

	-- Square icon image (1:1). Returns nil when the icon id is 0 (the glyph text stays).
	function kit.icon(parent, name, pos, size, tint, zIndex, anchor)
		local url = kit.url(name)
		if url == "" then
			return nil
		end
		local img = Instance.new("ImageLabel")
		img.Name = "ArtIcon"
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Image = url
		img.ImageColor3 = tint or WHITE
		img.Position = pos or UDim2.fromScale(0.5, 0.5)
		img.Size = size or UDim2.fromOffset(18, 18)
		img.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
		img.ZIndex = zIndex or 2
		img.Parent = parent
		return img
	end

	-- Small tile: chip 9-slice plus a centred icon inside an existing glass frame.
	function kit.tile(frame, iconName, tint)
		if kit.url(iconName) == "" then
			return nil
		end
		kit.glass(frame, wire.Frame.chip)
		return kit.icon(frame, iconName, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.62), tint, 2)
	end

	-- Scroll edge thumb (4 x 84) on a panel or list frame.
	function kit.scrollbar(parent, pos, height)
		local name = wire and wire.Frame.scrollbar or nil
		local img = if name then kit.glass(parent, name) else nil
		if not img then
			return nil
		end
		img.AnchorPoint = Vector2.new(1, 0)
		img.Position = pos
		img.Size = UDim2.fromOffset(4, height or 84)
		img.ZIndex = 2
		return img
	end

	-- Header icon for a panel kind: the six V81 panel maps (GuiTheme.panelArt) first, then Wire.PanelIcon.
	function kit.panelIcon(kind)
		if not wire then
			return nil
		end
		local p = GuiTheme.panelArt(kind)
		if p and p.icon then
			return p.icon
		end
		return wire.PanelIcon[kind]
	end

	-- Header icon tile: chip 9-slice plus the icon for the open panel kind.
	function kit.syncPanel(tile, kind)
		if not wire or not tile then
			return nil
		end
		local icoName = kit.panelIcon(kind)
		if not icoName then
			return nil
		end
		kit.glass(tile, wire.Frame.chip)
		local old = tile:FindFirstChild("ArtIcon")
		if old then
			old:Destroy()
		end
		return kit.icon(tile, icoName, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.62), P.cyanSoft, 4)
	end

	-- Toggle state for a button whose art is a toggle (on / off).
	function kit.setToggle(button, on)
		if button then
			button:SetAttribute("ArtOn", on == true)
		end
	end

	-- Asset name for a button in a given look state.
	function kit.buttonAsset(button, stateName)
		local kind = button:GetAttribute("ArtKind")
		if not wire or not kind then
			return nil
		end
		local def = wire.Button[kind]
		if not def then
			return nil
		end
		if def.on or def.off then
			return if button:GetAttribute("ArtOn") == true then def.on else def.off
		end
		if stateName == "disabled" then
			return def.disabled or def.normal
		elseif stateName == "active" or (def.active and button:GetAttribute("ArtOn") == true) then
			return def.pressed or def.active or def.normal
		end
		return def.normal
	end

	-- V82 art: toggle with a moving knob. The toggle PNG carries the knob, so the vector Knob
	-- frame is dropped. The image slides in from the travel side when the state flips.
	-- Returns false while the toggle ids are 0 (the vector knob path stays).
	function kit.toggle(button, on)
		if not wire or not button then
			return false
		end
		local def = wire.Button.toggle
		if not def then
			return false
		end
		local asset = if on then def.on else def.off
		local url = kit.url(asset)
		if url == "" then
			return false
		end
		local img = button:FindFirstChild("Art")
		if not (img and img:IsA("ImageLabel")) then
			img = kit.glass(button, asset, button:GetAttribute("ArtFixed"))
			if not img then
				return false
			end
		end
		local prev = button:GetAttribute("ArtOn")
		img.Image = url
		img.Visible = true
		img.ZIndex = 2
		button:SetAttribute("Art", asset)
		button:SetAttribute("ArtOn", on == true)
		if prev ~= nil and prev ~= (on == true) then
			local dx = 10
			img.Position = UDim2.new(0.5, if on then -dx else dx, 0.5, 0)
			local ti = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(img, ti, { Position = UDim2.new(0.5, 0, 0.5, 0) }):Play()
		end
		return true
	end

	-- V82 art: coin pop over the cash chip: chip 9-slice + coin icon + "+$N" (13 px). It rises
	-- 32 px and fades out. Returns false while the chip or coin id is 0 (popLabel stays).
	function kit.coinPop(parent, text)
		if not parent or kit.url("chip") == "" or kit.url("coin") == "" then
			return false
		end
		local old = parent:FindFirstChild("CoinPop")
		if old then
			old:Destroy()
		end
		local pop = Instance.new("Frame")
		pop.Name = "CoinPop"
		pop.AnchorPoint = Vector2.new(0.5, 1)
		pop.Position = UDim2.new(0.5, 0, 0, -4)
		pop.Size = UDim2.fromOffset(112, 28)
		pop.BackgroundTransparency = 1
		pop.BorderSizePixel = 0
		pop.ZIndex = 40
		pop.Parent = parent
		local chip = Instance.new("ImageLabel")
		chip.Name = "Chip"
		chip.BackgroundTransparency = 1
		chip.BorderSizePixel = 0
		chip.Image = kit.url("chip")
		chip.ScaleType = Enum.ScaleType.Slice
		chip.SliceCenter = sliceRect(wire.Frame.chip)
		chip.Size = UDim2.fromScale(1, 1)
		chip.ZIndex = 40
		chip.Parent = pop
		kit.icon(pop, "coin", UDim2.fromOffset(18, 14), UDim2.fromOffset(16, 16), P.green, 41)
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Position = UDim2.fromOffset(30, 0)
		label.Size = UDim2.new(1, -34, 1, 0)
		label.FontFace = FONT_HEADING
		label.TextSize = MIN_TEXT_SIZE
		label.TextColor3 = P.green
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.Text = text or ""
		label.ZIndex = 41
		label.Parent = pop
		pop:SetAttribute("Art", "coin_pop")
		TweenService:Create(pop, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, -36),
		}):Play()
		TweenService:Create(label, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			TextTransparency = 1,
		}):Play()
		task.delay(1.15, function()
			if pop.Parent then
				pop:Destroy()
			end
		end)
		return true
	end

	return kit
end)()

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
	if opts.art then
		ARTW.glass(f, opts.art)
	end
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
	local artOn = f:GetAttribute("Art") ~= nil
	local wantTicks = opts.ticks
	if wantTicks == nil then
		wantTicks = (h == nil) or h >= 34
	end
	if artOn then
		wantTicks = false
	end
	if wantTicks then
		addSystemTicks(f, opts.tickColor or opts.stroke, opts.tickLength, opts.tickThickness, opts.tickTransparency)
	end
	local wantScan = opts.scanlines
	if wantScan == nil then
		wantScan = h ~= nil and h >= L.scanlineMinHeight
	end
	if artOn then
		wantScan = false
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
	local artKind = b:GetAttribute("ArtKind")
	local artImg = b:FindFirstChild("Art")
	if artKind and artImg and artImg:IsA("ImageLabel") then
		local asset = ARTW.buttonAsset(b, stateName)
		local url = if asset then ARTW.url(asset) else ""
		if url ~= "" then
			artImg.Image = url
			b:SetAttribute("Art", asset)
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
	-- V81 art: the style picks the 9-slice frame (primary / secondary / tab / toggle). Id 0 keeps vector.
	local artKind = opts.artKind
	if not artKind then
		if style == "primary" or style == "danger" then
			artKind = "primary"
		elseif style == "secondary" then
			artKind = "secondary"
		elseif style == "tab" then
			artKind = "tab"
		end
	end
	local artOnlyLabel = false
	if artKind and ARTW.wire then
		local def = ARTW.wire.Button[artKind]
		if def then
			local first
			if def.on or def.off then
				first = if opts.artOn == true then def.on else def.off
			elseif def.active and opts.artOn == true then
				first = def.active
			else
				first = def.normal
			end
			if ARTW.glass(b, first, opts.artFixed) then
				b:SetAttribute("ArtKind", artKind)
				if opts.artOn ~= nil then
					b:SetAttribute("ArtOn", opts.artOn == true)
				end
				artOnlyLabel = opts.artFixed ~= nil
			end
		end
	end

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

	if artOnlyLabel then
		label.Text = ""
	end
	if opts.artIcon then
		local box = b:FindFirstChild("IconBox")
		if box then
			local ico = ARTW.icon(box, opts.artIcon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.78, 0.78), WHITE, 3)
			if ico then
				local glyph = box:FindFirstChild("Glyph")
				if glyph then
					glyph.Text = ""
				end
			end
		elseif opts.artIconOnly then
			local side = math.max(16, math.min(btnW, btnH) - 18)
			local ico = ARTW.icon(b, opts.artIcon, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(side, side), WHITE, 3)
			if ico then
				label.Text = ""
			end
		end
	end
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
		art = ARTW.wire and ARTW.wire.Frame.panel or nil,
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
		art = ARTW.wire and ARTW.wire.Frame.chip or nil,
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
if ARTW.tile(speedIcon, "speed", P.cyanSoft) then
	speedGlyph.Text = ""
end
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
		artIcon = "plus",
		artIconOnly = true,
		radius = 100,
		labelSize = 16,
		minLabelSize = 13,
		strokeThickness = 1.2,
		onClick = function()
			openPanel("treadmill")
		end,
	})

-- Currency chip: icon, money value, income per second, optional helper income line.
local cashChip =
	glassCard(topBar, "CashChip", UDim2.new(0.42, 2, 0, 5), UDim2.new(0.58, -48, 1, -10), Vector2.new(0, 0), {
		art = ARTW.wire and ARTW.wire.Frame.chip or nil,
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
if ARTW.tile(cashIcon, "coin", P.cyanSoft) then
	cashGlyph.Text = ""
end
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
		artIcon = "settings",
		artIconOnly = true,
		radius = 100,
		labelSize = 17,
		minLabelSize = 13,
		strokeThickness = 1.2,
		onClick = function()
			openPanel("settings")
		end,
	})
settingsButton.Label.FontFace = FONT_BODY
if settingsButton.Label.Text ~= "" then
	settingsButton.Label.Text = "⚙"
end

-- ===== Action grid: seven big glass buttons, 4 x 2 portrait / 7 x 1 landscape =====
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.BackgroundTransparency = 1
actions.Position = UDim2.fromOffset(D.Margin, D.ActionsY)
actions.Size = UDim2.fromOffset(D.Width - D.Margin * 2, D.ActionHeight * 2 + D.ActionGap)
actions.Parent = root
local ACTION_BUTTON_ORDER = {
	"PackButton",
	"UnitsButton",
	"DailyButton",
	"LeaderboardButton",
	"InvButton",
	"ShopButton",
	"IndexButton",
	"RebirthButton",
}
local actionW = math.floor((D.Width - D.Margin * 2 - D.ActionGap * (D.ActionCols - 1)) / D.ActionCols)

local function actionPos(col, row)
	return UDim2.fromOffset((col - 1) * (actionW + D.ActionGap), (row - 1) * (D.ActionHeight + D.ActionGap))
end

newButton(
	actions,
	"PackButton",
	"Packs",
	actionPos(1, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "primary",
		icon = "",
		labelSize = 13,
		shadow = true,
		onClick = function()
			openPanel("pack")
		end,
	}
)
newButton(
	actions,
	"UnitsButton",
	"Units",
	actionPos(2, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "",
		labelSize = 13,
		shadow = true,
		onClick = function()
			openPanel("units")
		end,
	}
)
local dailyButton = newButton(
	actions,
	"DailyButton",
	"Daily",
	actionPos(3, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "",
		labelSize = 13,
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
newButton(
	actions,
	"LeaderboardButton",
	"Ranks",
	actionPos(4, 1),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		fontFace = FONT_BODY_BOLD,
		labelSize = 13,
		minLabelSize = 13,
		charWidth = 0.52,
		shadow = true,
		onClick = function()
			openPanel("leaderboard")
		end,
	}
)
local invButton = newButton(
	actions,
	"InvButton",
	"Bag",
	actionPos(1, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "",
		labelSize = 13,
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
	"Shop",
	actionPos(2, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "",
		labelSize = 13,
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
	"Card list",
	actionPos(3, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "secondary",
		icon = "",
		labelSize = 13,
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
	"Rebirth",
	actionPos(4, 2),
	UDim2.fromOffset(actionW, D.ActionHeight),
	Vector2.new(0, 0),
	{
		style = "danger",
		icon = "",
		labelSize = 13,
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
	newButton(slowRow, "SlowSwitch", "", UDim2.fromOffset(6, -3), UDim2.fromOffset(52, 44), Vector2.new(0, 0), {
		style = "glass",
		pill = true,
		artKind = "toggle",
		artOn = slowMode,
		artFixed = Vector2.new(48, 28),
		strokeThickness = 1.2,
		labelSize = 13,
		minLabelSize = 13,
		onClick = function()
			changeSlowMode(not slowMode)
		end,
	})
do
	local knob = glassCard(slowSwitch, "Knob", UDim2.fromOffset(2, 11), UDim2.fromOffset(22, 22), Vector2.new(0, 0), {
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
	-- V82: with the toggle art on, the PNG carries the knob (toggle_on / toggle_off). The vector
	-- Knob frame and the vector gradient are dropped and the image slides when the state flips.
	if ARTW.toggle(slowSwitch, slowMode) then
		local vectorKnob = slowSwitch:FindFirstChild("Knob")
		if vectorKnob then
			vectorKnob:Destroy()
		end
		local gradOn = slowSwitch:FindFirstChild("Gradient")
		if gradOn then
			gradOn.Enabled = false
		end
		applyButtonStyle(slowSwitch, "glass", true)
		return
	end
	-- id 0 fallback: the vector knob slides inside the vector pill.
	local knob = slowSwitch:FindFirstChild("Knob")
	if knob then
		local switchW = slowSwitch.Size.X.Offset
		local knobW = knob.Size.X.Offset
		knob.Position = slowMode and UDim2.fromOffset(math.max(2, switchW - knobW - 2), 11) or UDim2.fromOffset(2, 11)
		knob.BackgroundColor3 = slowMode and P.cyan or P.dim
		knob.Visible = true
	end
	ARTW.setToggle(slowSwitch, slowMode)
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
	"Slow mode",
	UDim2.new(0, 66, 0, 0),
	UDim2.new(1, -72, 1, 0),
	Vector2.new(0, 0),
	FONT_HEADING,
	MIN_TEXT_SIZE,
	P.text,
	Enum.TextXAlignment.Left
)

-- TRAILS entry: small glass button beside SLOW MODE; opens the TRAILS panel.
local trailsButton = newButton(
	root,
	"TrailsButton",
	"Trails",
	UDim2.new(0, D.Margin + 156, 0, D.UtilityY + D.UtilityHeight / 2),
	UDim2.fromOffset(104, math.ceil(GuiLayout.touchTargetSize(44, hudScale))),
	Vector2.new(0, 0.5),
	{
		style = "secondary",
		icon = "",
		artIcon = "trails",
		labelSize = 13,
		minLabelSize = 13,
		shadow = true,
		onClick = function()
			openPanel("trails")
		end,
	}
)

-- SUMMON entry: small glass button beside TRAILS; opens the SUMMON panel.
local summonButton = newButton(
	root,
	"SummonButton",
	"Summon",
	UDim2.new(0, D.Margin + 266, 0, D.UtilityY + D.UtilityHeight / 2),
	UDim2.fromOffset(104, math.ceil(GuiLayout.touchTargetSize(44, hudScale))),
	Vector2.new(0, 0.5),
	{
		style = "secondary",
		icon = "",
		artIcon = "summon",
		labelSize = 13,
		minLabelSize = 13,
		shadow = true,
		onClick = function()
			openPanel("summons")
		end,
	}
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
	"Friend boost +0%",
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
	minLabelSize = 13,
	strokeThickness = 1.2,
	onClick = function()
		toast("Friend boost comes later.")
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
		labelSize = 13,
		minLabelSize = 13,
		shadow = true,
		onClick = function()
			toast("Coin boost comes later.")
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
		"0m 0s",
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
		art = ARTW.wire and ARTW.wire.Row.normal or nil,
		radius = 12,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.35,
		strokeThickness = 1,
	}
)
-- 0.118.0 First 30 seconds stage 1: owner decision raises the goal title and detail to 15
-- design px and the goal card to 72 high so it reads on a 320-wide phone.
local goalTitle = makeLabel(
	goalCard,
	"GoalTitle",
	"",
	UDim2.fromOffset(14, 7),
	UDim2.new(1, -28, 0, 22),
	Vector2.new(0, 0),
	FONT_HEADING,
	FH.GoalTitleSize,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
fitLabel(goalTitle, D.Width - D.Margin * 2 - 28, 22, FH.GoalTitleSize, 12, 0.68)
local goalDetail = makeLabel(
	goalCard,
	"GoalDetail",
	"",
	UDim2.fromOffset(14, 29),
	UDim2.new(1, -28, 0, 20),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	FH.GoalDetailSize,
	WHITE,
	Enum.TextXAlignment.Left
)
fitLabel(goalDetail, D.Width - D.Margin * 2 - 28, 20, FH.GoalDetailSize, 12, 0.52)
local goalBarBack = glassCard(
	goalCard,
	"GoalBar",
	UDim2.fromOffset(14, FH.GoalBarY),
	UDim2.new(1, -28, 0, FH.GoalBarHeight),
	Vector2.new(0, 0),
	{
		art = ARTW.wire and ARTW.wire.Bars.track or nil,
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
if ARTW.wire then
	ARTW.glass(goalBarFill, ARTW.wire.Bars.fill)
end
local lastGoal = FirstHelpLogic.goalInfo(nil)
-- 0.122.0 After Rebirth stage 2 (docs/AFTERREBIRTH_V122.md): the carrying countdown needs the
-- live player Z. The Safe Zone line is GameConfig.SafeZoneZ; no new part or marker is used.
local function currentPlayerZ(): number?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position.Z
	end
	return nil
end
-- 0.124.0 Fresh session stage 2: true once the player is in the base (the card then says
-- "Take the card to your plot" / "Tap the ground on your plot pad.").
local function currentPlayerInBase(): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return FirstHelpLogic.playerInBase(hrp.Position.X, hrp.Position.Z)
	end
	return false
end
-- 0.125.0 Fresh session stage 3: true while the automatic SLOW MODE hint is visible. The goal
-- card yields to the hint and comes back from lastGoal when the hint goes; no new save field.
local slowHintOpen = false
local function updateGoalCard()
	local guideStep = tonumber(player:GetAttribute("GuideStep")) or 0
	-- On small phones the goal card shares the space where the hatch prompt appears; hide it then.
	-- 0.116.0: also hide the goal card while the TRY A STEAL offer card is up so they never overlap.
	-- 0.122.0: the goal card now shows the carrying countdown while carrying a stolen card, so it
	-- yields to the hatch prompt and to the sticky chase banner (ChaseBanner) instead of hiding
	-- for every carried card.
	local promptUp = player:GetAttribute("HatchPrompt") == true or player:GetAttribute("ChaseBanner") == true
	local offerUp = player:GetAttribute("StealOffer") == true
	-- 0.118.0 stage 1: the goal card never hides while a goal exists (it only yields to the
	-- guide, hatch prompt and TRY A STEAL offer that would overlap it).
	-- 0.125.0: also yields to the auto SLOW MODE hint while that hint is visible.
	local showGoal = lastGoal.visible == true and guideStep == 0 and not promptUp and not offerUp and not slowHintOpen
	goalCard.Visible = showGoal
	if showGoal then
		goalTitle.Text = lastGoal.title or ""
		fitLabel(goalTitle, D.Width - D.Margin * 2 - 28, 22, FH.GoalTitleSize, 12, 0.68)
		goalDetail.Text = lastGoal.detail or ""
		fitLabel(goalDetail, D.Width - D.Margin * 2 - 28, 20, FH.GoalDetailSize, 12, 0.52)
		goalBarFill.Size = UDim2.fromScale(math.clamp(tonumber(lastGoal.progress) or 0, 0, 1), 1)
	end
end
-- 0.115.0 First 30 seconds stage 1 and stage 2: hide the 8 action buttons and the utility
-- buttons during the 3 guide steps, bring them back after, and highlight the Speed "+" button
-- for step 3 instead of pointing the world arrow at the floor ring.
local speedGuideGlow = Instance.new("Frame")
speedGuideGlow.Name = "SpeedGuideGlow"
speedGuideGlow.BackgroundTransparency = 1
speedGuideGlow.BorderSizePixel = 0
speedGuideGlow.Visible = false
speedGuideGlow.ZIndex = 0
speedGuideGlow.Parent = speedChip
addCorner(speedGuideGlow, 100)
local speedGuideGlowStroke = addStroke(speedGuideGlow, 3, P.white, 0.05)
local speedGuideTween = nil
local function setSpeedGuideGlow(on)
	speedGuideGlow.Visible = on == true
	if on then
		if not speedGuideTween then
			speedGuideTween = TweenService:Create(
				speedGuideGlowStroke,
				TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Transparency = 0.75 }
			)
			speedGuideTween:Play()
		end
	else
		if speedGuideTween then
			speedGuideTween:Cancel()
			speedGuideTween = nil
		end
		speedGuideGlowStroke.Transparency = 0.05
	end
end
local function updateGuideHud()
	local guideStep = tonumber(player:GetAttribute("GuideStep")) or 0
	local guideOn = guideStep > 0
	actions.Visible = not guideOn
	slowRow.Visible = (not guideOn) and HUD_FEATURES.SlowMode == true
	trailsButton.Visible = not guideOn
	summonButton.Visible = not guideOn
	friendRow.Visible = (not guideOn) and HUD_FEATURES.FriendBoost == true
	x2Button.Visible = (not guideOn) and HUD_FEATURES.X2Boost == true
	setSpeedGuideGlow(guideStep == 3)
end
-- ===== 0.116.0 First 30 seconds stage 3: TRY A STEAL offer card =====
local offerCard = glassCard(
	root,
	"StealOfferCard",
	UDim2.fromScale(0.5, 0.5),
	UDim2.fromOffset(FH.OfferWidth, FH.OfferHeight),
	Vector2.new(0, 0),
	{
		art = ARTW.wire and ARTW.wire.Frame.panel or nil,
		radius = 12,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.2,
		strokeThickness = 1.4,
	}
)
offerCard.ZIndex = 14
offerCard.Visible = false
local offerTitle = makeLabel(
	offerCard,
	"OfferTitle",
	FirstHelpLogic.Offer.Title,
	UDim2.fromOffset(14, 10),
	UDim2.new(1, -28, 0, 20),
	Vector2.new(0, 0),
	FONT_HEADING,
	FH.OfferTitleSize,
	P.cyanSoft,
	Enum.TextXAlignment.Left,
	15
)
fitLabel(offerTitle, FH.OfferWidth - 28, 20, FH.OfferTitleSize, FH.OfferTitleSize, 0.68)
local offerBody = makeLabel(
	offerCard,
	"OfferBody",
	FirstHelpLogic.Offer.Body,
	UDim2.fromOffset(14, 32),
	UDim2.new(1, -28, 0, 70),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	FH.OfferTextSize,
	WHITE,
	Enum.TextXAlignment.Left,
	15
)
offerBody.TextWrapped = true
offerBody.TextYAlignment = Enum.TextYAlignment.Top
fitLabel(offerBody, FH.OfferWidth - 28, 70, FH.OfferTextSize, MIN_TEXT_SIZE, 0.52)
local offerGo = newButton(
	offerCard,
	"StealOfferGo",
	FirstHelpLogic.Offer.Go,
	UDim2.new(0, 14, 1, -12),
	UDim2.new(0.6, -18, 0, FH.OfferButtonHeight),
	Vector2.new(0, 1),
	{
		style = "primary",
		labelSize = 15,
		minLabelSize = MIN_TEXT_SIZE,
		onClick = function()
			pcall(function()
				StealOfferAction:FireServer("accept")
			end)
			offerCard.Visible = false
		end,
	}
)
offerGo.ZIndex = 16
local offerLater = newButton(
	offerCard,
	"StealOfferLater",
	FirstHelpLogic.Offer.Later,
	UDim2.new(1, -14, 1, -12),
	UDim2.new(0.4, -14, 0, FH.OfferButtonHeight),
	Vector2.new(1, 1),
	{
		style = "secondary",
		labelSize = 15,
		minLabelSize = MIN_TEXT_SIZE,
		onClick = function()
			pcall(function()
				StealOfferAction:FireServer("later")
			end)
			offerCard.Visible = false
		end,
	}
)
offerLater.ZIndex = 16
local function updateStealOffer()
	local guideStep = tonumber(player:GetAttribute("GuideStep")) or 0
	-- Never on top of the guide card, and never after the player steals.
	local showOffer = FirstHelpLogic.stealOfferShowing(player:GetAttribute("StealOffer"), guideStep)
	offerCard.Visible = showOffer
end
updateStealOffer()
player:GetAttributeChangedSignal("StealOffer"):Connect(function()
	updateStealOffer()
	updateGoalCard()
	if relayout then
		relayout()
	end
end)

local function updateGuideStageUi()
	updateGoalCard()
	updateGuideHud()
	updateStealOffer()
	if relayout then
		relayout()
	end
end
player:GetAttributeChangedSignal("GuideStep"):Connect(updateGuideStageUi)
player:GetAttributeChangedSignal("HatchPrompt"):Connect(updateGoalCard)
player:GetAttributeChangedSignal("ChaseBanner"):Connect(updateGoalCard)
player:GetAttributeChangedSignal("CarryingCardId"):Connect(updateGoalCard)
updateGoalCard()
updateGuideHud()

-- ===== Toast area =====
local TOAST_HEIGHT = math.max(D.ToastHeight, 48)
local TOAST_TEXT_SIZE = FH.ToastTextSize or 15
local toastLabel = makeLabel(
	root,
	"Toast",
	"",
	UDim2.new(0.5, 0, 0, D.ToastY),
	UDim2.fromOffset(math.min(D.ToastWidth, D.Width - D.Margin * 2), TOAST_HEIGHT),
	Vector2.new(0.5, 0),
	FONT_BODY_BOLD,
	TOAST_TEXT_SIZE,
	WHITE
)
toastLabel.BackgroundColor3 = P.bgMid
toastLabel.BackgroundTransparency = 0.06
toastLabel.BorderSizePixel = 0
toastLabel.ZIndex = 5
toastLabel.TextWrapped = true
addCorner(toastLabel, L.cornerRadius)
addStroke(toastLabel, 1.4, L.edge, 0.08)
-- V82 art: panel_frame 9-slice behind every toast; vector glass stays while the id is 0.
ARTW.glass(toastLabel, ARTW.wire and ARTW.wire.Frame.panel)
local toastPad = Instance.new("UIPadding")
toastPad.PaddingLeft = UDim.new(0, 16)
toastPad.PaddingRight = UDim.new(0, 16)
toastPad.Parent = toastLabel
fitLabel(toastLabel, math.min(D.ToastWidth, D.Width - D.Margin * 2) - 32, TOAST_HEIGHT - 8, TOAST_TEXT_SIZE, TOAST_TEXT_SIZE, 0.52)
toastLabel.Visible = false
local toastToken = 0
toast = function(text, seconds, fadeOut)
	toastToken += 1
	local myToken = toastToken
	local hold = tonumber(seconds) or D.ToastSeconds
	toastLabel.Text = text
	fitLabel(
		toastLabel,
		math.min(D.ToastWidth, virtualW - D.Margin * 2) - 32,
		TOAST_HEIGHT - 8,
		TOAST_TEXT_SIZE,
		TOAST_TEXT_SIZE,
		0.52
	)
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	toastLabel.BackgroundTransparency = 0.06
	local toastStroke = toastLabel:FindFirstChildOfClass("UIStroke")
	if toastStroke then
		toastStroke.Transparency = 0.08
	end
	local toastArt = toastLabel:FindFirstChild("Art")
	if toastArt and toastArt:IsA("ImageLabel") then
		toastArt.ImageTransparency = 0
	end
	popButton(toastLabel)
	if fadeOut then
		task.delay(hold, function()
			if toastToken ~= myToken then
				return
			end
			local ti = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(toastLabel, ti, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			if toastStroke then
				TweenService:Create(toastStroke, ti, { Transparency = 1 }):Play()
			end
			if toastArt and toastArt:IsA("ImageLabel") then
				TweenService:Create(toastArt, ti, { ImageTransparency = 1 }):Play()
			end
			task.delay(0.32, function()
				if toastToken == myToken then
					toastLabel.Visible = false
				end
			end)
		end)
	else
		task.delay(hold, function()
			if toastToken == myToken then
				toastLabel.Visible = false
			end
		end)
	end
end

-- ===== 0.118.0 First 30 seconds stage 2: zone chapter banner and card =====
-- One short banner and card per gate opening (100, 200, 300, 400, 500 Speed), once per
-- session, never saved. The server sets player attribute ZoneChapter; the chime comes from
-- the server cue and the zone music from the existing AudioController moment, all with ids
-- already in the repo.
local chapterCard = glassCard(
	root,
	"ChapterCard",
	UDim2.new(0.5, 0, 0, FH.ChapterY),
	UDim2.fromOffset(FH.ChapterWidth, FH.ChapterHeight),
	Vector2.new(0.5, 0),
	{
		art = ARTW.wire and ARTW.wire.Frame.panel or nil,
		radius = 12,
		top = P.bgCard,
		bottom = P.bgChip,
		stroke = P.cyan,
		strokeTransparency = 0.2,
		strokeThickness = 1.4,
	}
)
chapterCard.ZIndex = 13
chapterCard.Visible = false
local chapterBanner = makeLabel(
	chapterCard,
	"ChapterBanner",
	"",
	UDim2.fromOffset(14, 8),
	UDim2.new(1, -28, 0, 18),
	Vector2.new(0, 0),
	FONT_HEADING,
	FH.ChapterBannerSize,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
fitLabel(chapterBanner, FH.ChapterWidth - 28, 18, FH.ChapterBannerSize, 12, 0.68)
local chapterTitle = makeLabel(
	chapterCard,
	"ChapterTitle",
	"",
	UDim2.fromOffset(14, 28),
	UDim2.new(1, -28, 0, 26),
	Vector2.new(0, 0),
	FONT_HEADING,
	FH.ChapterTitleSize,
	WHITE,
	Enum.TextXAlignment.Left
)
fitLabel(chapterTitle, FH.ChapterWidth - 28, 26, FH.ChapterTitleSize, 12, 0.68)
local chapterLine = makeLabel(
	chapterCard,
	"ChapterLine",
	"",
	UDim2.fromOffset(14, 56),
	UDim2.new(1, -28, 0, 30),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	FH.ChapterLineSize,
	P.text,
	Enum.TextXAlignment.Left
)
chapterLine.TextWrapped = true
fitLabel(chapterLine, FH.ChapterWidth - 28, 30, FH.ChapterLineSize, 12, 0.52)
local chapterToken = 0
local function showChapter(zone: number)
	local chapter = FirstHelpLogic.zoneChapterFor(zone)
	if not chapter then
		return
	end
	chapterToken += 1
	local myToken = chapterToken
	chapterBanner.Text = chapter.banner or ""
	chapterTitle.Text = chapter.title or ""
	chapterLine.Text = chapter.line or ""
	fitLabel(chapterBanner, FH.ChapterWidth - 28, 18, FH.ChapterBannerSize, 12, 0.68)
	fitLabel(chapterTitle, FH.ChapterWidth - 28, 26, FH.ChapterTitleSize, 12, 0.68)
	fitLabel(chapterLine, FH.ChapterWidth - 28, 30, FH.ChapterLineSize, 12, 0.52)
	chapterCard.Visible = true
	local seconds = tonumber(FirstHelpLogic.ZoneChapter.Seconds) or 4.5
	pcall(function()
		local tracks = (AudioLogic :: any).ZoneLoopTracks
		local track = tracks and tracks[zone]
		if track then
			AudioController.playMusicMoment(track, seconds)
		end
	end)
	task.delay(seconds, function()
		if chapterToken == myToken then
			chapterCard.Visible = false
		end
	end)
end
player:GetAttributeChangedSignal("ZoneChapter"):Connect(function()
	local zone = tonumber(player:GetAttribute("ZoneChapter"))
	if zone then
		showChapter(zone)
	end
end)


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
-- V82 art: panel_frame 9-slice for the slow mode hint card.
ARTW.glass(slowHint, ARTW.wire and ARTW.wire.Frame.panel)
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
	local wasOpen = slowHintOpen
	slowHint.Visible = false
	slowHintOpen = false
	if wasOpen then
		updateGoalCard()
	end
end

-- 0.115.0 First 30 seconds stage 2: defer the auto SLOW MODE hint until after the guide.
player:GetAttributeChangedSignal("GuideStep"):Connect(function()
	if (tonumber(player:GetAttribute("GuideStep")) or 0) > 0 then
		hideSlowHint()
	end
end)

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
		if (tonumber(player:GetAttribute("GuideStep")) or 0) == 0 and PerfLogic.feedHint(perfHint, fps, slowMode) then
			slowHint.Visible = true
			slowHintOpen = true
			updateGoalCard()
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
		labelSize = 13,
		minLabelSize = 13,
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
		labelSize = 13,
		minLabelSize = 13,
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
-- V81 art: panel_frame 9-slice; the vector glass stays while the id is 0.
ARTW.glass(panel, ARTW.wire and ARTW.wire.Frame.panel)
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
ARTW.glass(headerStrip, ARTW.wire and ARTW.wire.Frame.header)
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
	UDim2.fromOffset(54, 0),
	UDim2.new(1, -112, 0, D.PanelHeader),
	Vector2.new(0, 0),
	FONT_HEADING,
	T.PanelTitle,
	WHITE,
	Enum.TextXAlignment.Left,
	3
)
-- V81 art: header icon tile (chip 9-slice + panel icon). It stays empty in vector fallback mode.
ARTW.panelArtTile = glassCard(panel, "PanelArtTile", UDim2.fromOffset(12, 9), UDim2.fromOffset(32, 32), Vector2.new(0, 0), {
	radius = 8,
	color = P.bgInner,
	transparency = 0.1,
	stroke = P.cyan,
	strokeTransparency = 0.5,
	strokeThickness = 1,
	ticks = false,
	scanlines = false,
})
ARTW.panelArtTile.ZIndex = 3
local closeButton =
	newButton(panel, "CloseButton", "✕", UDim2.new(1, -6, 0, 3), UDim2.fromOffset(44, 44), Vector2.new(1, 0), {
		style = "secondary",
		artIcon = "close",
		artIconOnly = true,
		radius = 100,
		labelSize = 14,
		minLabelSize = 13,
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
-- V81 art: scrollbar_thumb 9-slice at the content right edge (vector scroll bar stays as fallback).
ARTW.scrollbar(panel, UDim2.new(1, -6, 0, D.PanelHeader + 14), 84)

local rowOrder = 0
local panelKind = nil
local panelSigNow = nil
-- 0.123.0 After Rebirth stage 4: the live coin reset line on the rebirth panel. The label is
-- created with the panel and the gated loop below updates it at most 10 times a second from the
-- live coin balance (never cached from panel open).
local rebirthCoinsResetLabel: TextLabel? = nil
local rebirthCoinsResetShown = -1
local pendingPopName = nil
local unitSpinConn = nil
local unitsView = nil
local leaderboardView = nil
local leaderboardList = nil
local leaderboardEmpty = nil
local leaderboardEmptyTitle = nil
local leaderboardEmptyHint = nil
local leaderboardOwnRank = nil
local leaderboardOwnName = nil
local leaderboardOwnIncome = nil
local leaderboardOpenId = 0
local leaderboardData = nil
local leaderboardFetching = false
local state = nil

-- ===== 0.122.0 Collector Rank and collection-complete banners (docs/AFTERREBIRTH_V122.md) =====
-- Same chapter banner card and existing chime cue (the server plays the chime). The
-- collection-complete banner runs once per save and hands off to the Collector Rank banner.
local function showSharedBanner(bannerText: string, titleText: string, lineText: string, seconds: any?)
	chapterToken += 1
	local myToken = chapterToken
	chapterBanner.Text = bannerText or ""
	chapterTitle.Text = titleText or ""
	chapterLine.Text = lineText or ""
	fitLabel(chapterBanner, FH.ChapterWidth - 28, 18, FH.ChapterBannerSize, 12, 0.68)
	fitLabel(chapterTitle, FH.ChapterWidth - 28, 26, FH.ChapterTitleSize, 12, 0.68)
	fitLabel(chapterLine, FH.ChapterWidth - 28, 30, FH.ChapterLineSize, 12, 0.52)
	chapterCard.Visible = true
	local hold = tonumber(seconds) or 4.5
	task.delay(hold, function()
		if chapterToken == myToken then
			chapterCard.Visible = false
		end
	end)
end
local function showCollectionCompleteBanner()
	local info = FirstHelpLogic.collectionBannerInfo()
	showSharedBanner(info.banner, info.title, info.line, FirstHelpLogic.CollectionBanner.Seconds)
end
local function showRankUpBanner(rankIndex: number)
	local st = state
	local units = if st then FirstHelpLogic.distinctUnitCount(st.units) else 0
	local info = FirstHelpLogic.rankBannerInfo(rankIndex, units)
	if info then
		showSharedBanner(info.banner, info.title, info.line, FirstHelpLogic.RankBanner.Seconds)
	end
end
player:GetAttributeChangedSignal("CollectionBanner"):Connect(function()
	if player:GetAttribute("CollectionBanner") == true then
		showCollectionCompleteBanner()
	end
end)
player:GetAttributeChangedSignal("RankBanner"):Connect(function()
	local index = tonumber(player:GetAttribute("RankBanner"))
	if index then
		showRankUpBanner(index)
	end
end)
if player:GetAttribute("CollectionBanner") == true then
	showCollectionCompleteBanner()
end
local firstRankBanner = tonumber(player:GetAttribute("RankBanner"))
if firstRankBanner then
	showRankUpBanner(firstRankBanner)
end
local trailPreviewTweens = {}
local summonTickToken = 0

local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("GuiObject") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") and not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	for _, tw in ipairs(trailPreviewTweens) do
		pcall(function()
			(tw :: any):Cancel()
		end)
	end
	table.clear(trailPreviewTweens)
	rebirthCoinsResetLabel = nil
	rebirthCoinsResetShown = -1
	summonTickToken += 1
	content.Visible = true
	if closeUnitsPanel then
		closeUnitsPanel()
	end
	if unitsView then
		unitsView.Visible = false
	end
	leaderboardOpenId += 1
	if leaderboardView then
		leaderboardView.Visible = false
	end
	if unitSpinConn then
		unitSpinConn:Disconnect()
		unitSpinConn = nil
	end
	rowOrder = 0
end

-- ===== LEADERBOARD panel: same top 10 as the base board + pinned own rank =====
do
	leaderboardView = Instance.new("Frame")
	leaderboardView.Name = "LeaderboardView"
	leaderboardView.Position = UDim2.fromOffset(14, D.PanelHeader + 8)
	leaderboardView.Size = UDim2.new(1, -28, 1, -(D.PanelHeader + 20))
	leaderboardView.BackgroundTransparency = 1
	leaderboardView.BorderSizePixel = 0
	leaderboardView.Visible = false
	leaderboardView.Parent = panel

	local infoStrip = glassCard(
		leaderboardView,
		"LeaderboardInfo",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 28),
		Vector2.new(0, 0),
		{
			color = P.bgCard,
			transparency = 0.12,
			stroke = P.blue,
			strokeTransparency = 0.55,
			strokeThickness = 1,
			ticks = false,
			scanlines = false,
		}
	)
	local infoLabel = makeLabel(
		infoStrip,
		"LeaderboardInfoLabel",
		"Top 10 · Income per second",
		UDim2.fromOffset(10, 0),
		UDim2.new(1, -20, 1, 0),
		Vector2.new(0, 0),
		FONT_HEADING,
		12,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(infoLabel, 240, 28, 12, 12, 0.68)

	local footerH = 60
	leaderboardList = Instance.new("ScrollingFrame")
	leaderboardList.Name = "LeaderboardList"
	leaderboardList.Position = UDim2.fromOffset(0, 34)
	leaderboardList.Size = UDim2.new(1, 0, 1, -(34 + footerH + 6))
	leaderboardList.BackgroundColor3 = P.bgInner
	leaderboardList.BackgroundTransparency = 0.2
	leaderboardList.BorderSizePixel = 0
	leaderboardList.ScrollBarThickness = GuiTheme.Units.ScrollBar
	leaderboardList.ScrollBarImageColor3 = P.cyan
	leaderboardList.ScrollBarImageTransparency = 0.25
	leaderboardList.CanvasSize = UDim2.new(0, 0, 0, 0)
	leaderboardList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leaderboardList.Parent = leaderboardView
	addCorner(leaderboardList, L.cornerRadius)
	addStroke(leaderboardList, 1, L.edge, L.wellEdgeTransparency)
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = leaderboardList
	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 6)
	listPad.PaddingBottom = UDim.new(0, 6)
	listPad.PaddingLeft = UDim.new(0, 6)
	listPad.PaddingRight = UDim.new(0, 6)
	listPad.Parent = leaderboardList
	ARTW.scrollbar(leaderboardView, UDim2.new(1, -4, 0, 38), 60)

	leaderboardEmpty = Instance.new("Frame")
	leaderboardEmpty.Name = "LeaderboardEmpty"
	leaderboardEmpty.Position = leaderboardList.Position
	leaderboardEmpty.Size = leaderboardList.Size
	leaderboardEmpty.BackgroundTransparency = 1
	leaderboardEmpty.BorderSizePixel = 0
	leaderboardEmpty.Visible = false
	leaderboardEmpty.Parent = leaderboardView
	-- V81 art: empty_well 9-slice plus the ranks icon behind the empty text.
	ARTW.glass(leaderboardEmpty, ARTW.wire and ARTW.wire.Frame.empty)
	if ARTW.wire then
		ARTW.icon(leaderboardEmpty, "ranks", UDim2.new(0.5, 0, 0.2, 0), UDim2.fromOffset(28, 28), P.cyanSoft, 1)
	end
	leaderboardEmptyTitle = makeLabel(
		leaderboardEmpty,
		"LeaderboardEmptyTitle",
		"NO SCORES YET",
		UDim2.new(0.5, 0, 0.42, 0),
		UDim2.new(1, -24, 0, 26),
		Vector2.new(0.5, 0.5),
		FONT_HEADING,
		15,
		WHITE
	)
	fitLabel(leaderboardEmptyTitle, 240, 26, 15, 12, 0.68)
	leaderboardEmptyHint = makeLabel(
		leaderboardEmpty,
		"LeaderboardEmptyHint",
		"Earn income per second to appear on the board.",
		UDim2.new(0.5, 0, 0.42, 30),
		UDim2.new(1, -28, 0, 40),
		Vector2.new(0.5, 0.5),
		FONT_BODY,
		12,
		P.muted
	)
	leaderboardEmptyHint.TextWrapped = true
	leaderboardEmptyHint.TextYAlignment = Enum.TextYAlignment.Top

	local ownFooter = glassCard(
		leaderboardView,
		"OwnRankFooter",
		UDim2.new(0, 0, 1, 0),
		UDim2.new(1, 0, 0, footerH),
		Vector2.new(0, 1),
		{
			art = ARTW.wire and ARTW.wire.Row.selected or nil,
			color = P.bgCard,
			transparency = 0.08,
			stroke = P.cyan,
			strokeTransparency = 0.25,
			strokeThickness = 1.5,
			ticks = true,
			scanlines = false,
		}
	)
	local ownBar = Instance.new("Frame")
	ownBar.Name = "OwnRankBar"
	ownBar.Position = UDim2.fromOffset(6, 7)
	ownBar.Size = UDim2.fromOffset(4, footerH - 14)
	ownBar.BackgroundColor3 = P.cyan
	ownBar.BorderSizePixel = 0
	ownBar.Parent = ownFooter
	addCorner(ownBar, L.cornerRadiusTiny)
	-- V81 art: accent_bar 9-slice on the own-rank strip.
	if ARTW.wire then
		ARTW.glass(ownBar, ARTW.wire.Frame.accent)
	end
	local ownCaption = makeLabel(
		ownFooter,
		"OwnRankCaption",
		"YOUR RANK",
		UDim2.fromOffset(16, 5),
		UDim2.fromOffset(130, 14),
		Vector2.new(0, 0),
		FONT_HEADING,
		12,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(ownCaption, 120, 14, 12, 12, 0.68)
	leaderboardOwnRank = makeLabel(
		ownFooter,
		"OwnRankValue",
		"#--",
		UDim2.new(1, -10, 0, 5),
		UDim2.fromOffset(120, 16),
		Vector2.new(1, 0),
		FONT_HEADING,
		13,
		P.cyan,
		Enum.TextXAlignment.Right
	)
	leaderboardOwnName = makeLabel(
		ownFooter,
		"OwnRankName",
		player.DisplayName,
		UDim2.fromOffset(16, 27),
		UDim2.new(1, -136, 0, 17),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		13,
		WHITE,
		Enum.TextXAlignment.Left
	)
	leaderboardOwnName.TextTruncate = Enum.TextTruncate.AtEnd
	leaderboardOwnIncome = makeLabel(
		ownFooter,
		"OwnRankIncome",
		"+$0/s",
		UDim2.new(1, -10, 0, 27),
		UDim2.fromOffset(120, 17),
		Vector2.new(1, 0),
		FONT_BODY_BOLD,
		13,
		P.green,
		Enum.TextXAlignment.Right
	)
end

local renderLeaderboard = function(payload)
	if type(payload) == "table" then
		leaderboardData = payload
	end
	local data = if type(payload) == "table" then payload else {}
	local top = if type(data.top) == "table" then data.top else {}
	for _, child in ipairs(leaderboardList:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local own = if type(data.own) == "table" then data.own else nil
	local ownUserId = own and tonumber(own.userId) or nil
	local rowCount = 0
	for _, entry in ipairs(top) do
		if rowCount >= SocialLogic.TopN then
			break
		end
		if type(entry) == "table" then
			rowCount += 1
			local isOwn = ownUserId ~= nil and tonumber(entry.userId) == ownUserId
			local row = glassCard(
				leaderboardList,
				"RankRow_" .. rowCount,
				UDim2.fromOffset(0, 0),
				UDim2.new(1, -12, 0, 46),
				Vector2.new(0, 0),
				{
					art = ARTW.wire and (if isOwn then ARTW.wire.Row.selected else ARTW.wire.Row.normal) or nil,
					color = P.bgCard,
					transparency = 0.1,
					stroke = if isOwn then P.cyan else P.blue,
					strokeTransparency = if isOwn then 0.15 else 0.62,
					strokeThickness = 1,
					ticks = true,
					scanlines = false,
				}
			)
			row.LayoutOrder = rowCount
			local rankValue = tonumber(entry.rank) or rowCount
			local rankLbl = makeLabel(
				row,
				"RowRank",
				"#" .. tostring(rankValue),
				UDim2.fromOffset(8, 0),
				UDim2.fromOffset(36, 46),
				Vector2.new(0, 0),
				FONT_HEADING,
				if isOwn then 13 else 12,
				if rankValue <= 3 or isOwn then P.cyan else P.cyanSoft,
				Enum.TextXAlignment.Left
			)
			local nameLbl = makeLabel(
				row,
				"RowName",
				tostring(entry.name or ("Player " .. tostring(entry.userId or "?"))),
				UDim2.fromOffset(48, 0),
				UDim2.new(1, -48 - 94, 0, 46),
				Vector2.new(0, 0),
				FONT_BODY_BOLD,
				13,
				WHITE,
				Enum.TextXAlignment.Left
			)
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			local incomeLbl = makeLabel(
				row,
				"RowIncome",
				"+$" .. formatRate(tonumber(entry.income) or 0) .. "/s",
				UDim2.new(1, -8, 0, 0),
				UDim2.fromOffset(88, 46),
				Vector2.new(1, 0),
				FONT_BODY_BOLD,
				13,
				P.green,
				Enum.TextXAlignment.Right
			)
			incomeLbl.TextTruncate = Enum.TextTruncate.AtEnd
		end
	end
	local empty = rowCount == 0
	leaderboardEmpty.Visible = empty
	leaderboardList.Visible = not empty
	if leaderboardEmptyTitle then
		leaderboardEmptyTitle.Text = "No scores yet"
	end
	if leaderboardEmptyHint then
		leaderboardEmptyHint.Text = "Earn income per second to appear on the board."
	end
	if own then
		local rankValue = tonumber(own.rank) or 0
		leaderboardOwnRank.Text = if rankValue > 0 then "#" .. tostring(rankValue) else "UNRANKED"
		leaderboardOwnName.Text = tostring(own.name or player.DisplayName)
		leaderboardOwnIncome.Text = "+$" .. formatRate(tonumber(own.income) or 0) .. "/s"
	else
		leaderboardOwnRank.Text = "#--"
		leaderboardOwnName.Text = player.DisplayName
		leaderboardOwnIncome.Text = "+$0/s"
	end
end

local fetchLeaderboard = function()
	if leaderboardFetching then
		return
	end
	leaderboardFetching = true
	task.spawn(function()
		local ok, result = pcall(function()
			if not GetLeaderboard then
				error("GetLeaderboard remote missing")
			end
			return GetLeaderboard:InvokeServer()
		end)
		leaderboardFetching = false
		if panelKind ~= "leaderboard" or not overlay.Visible or not leaderboardView.Visible then
			return
		end
		if ok and type(result) == "table" then
			renderLeaderboard(result)
		elseif leaderboardData == nil then
			renderLeaderboard({ top = {}, own = nil, empty = true, total = 0 })
		end
	end)
end

local buildLeaderboardPanel = function()
	content.Visible = false
	leaderboardView.Visible = true
	leaderboardOpenId += 1
	local myId = leaderboardOpenId
	if leaderboardData then
		renderLeaderboard(leaderboardData)
	else
		renderLeaderboard({ top = {}, own = nil, empty = true, total = 0 })
	end
	fetchLeaderboard()
	task.spawn(function()
		while panelKind == "leaderboard" and leaderboardOpenId == myId and overlay.Visible do
			task.wait(SocialLogic.RefreshInterval)
			if panelKind == "leaderboard" and leaderboardOpenId == myId and overlay.Visible then
				fetchLeaderboard()
			end
		end
	end)
end

-- Row inside the scrolling panel content. plain = true gives a bare layout block.
local function addRow(height, bg, plain, artState)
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
	-- V81 art: list_item / list_item_selected / list_item_locked. Plain rows stay bare.
	local rowArt = artState or "normal"
	local rowAsset = if rowArt == "well" then (ARTW.wire and ARTW.wire.Frame.well) else (ARTW.wire and ARTW.wire.Row[rowArt])
	if rowAsset and ARTW.glass(f, rowAsset) then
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
	-- V81 art: accent_bar 9-slice on selected rows (the rarity colour stays as fallback).
	if ARTW.wire then
		ARTW.glass(bar, ARTW.wire.Frame.accent)
	end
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
	local tabH = panelTouch(38)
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
				artKind = "tab",
				artOn = kind == activeKind,
				fontFace = FONT_HEADING,
				labelSize = 13,
				minLabelSize = 13,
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
	elseif kind == "pack" then
		return tostring(tonumber(st.incomePerSecond) or 0)
	elseif kind == "shop" then
		local dup = 0
		for _, u in ipairs(st.units or {}) do
			if type(u) == "table" then
				dup += 1
			end
		end
		return tostring(dup)
	elseif kind == "trails" then
		local clean = TrailsLogic.sanitizeState(st.trails)
		local afford = ""
		for _, def in ipairs(TrailsLogic.Trails) do
			local owned = table.find(clean.owned, def.id) ~= nil
			afford = afford .. ((not owned and (st.coins or 0) >= def.price) and "1" or "0")
		end
		return clean.equipped .. "|" .. table.concat(clean.owned, ",") .. "|" .. afford
	elseif kind == "summons" then
		local clean = SummonsLogic.sanitizeState(st.summons)
		local rt = SummonsLogic.sanitizeRuntime(st.summons)
		local afford = ""
		for _, def in ipairs(SummonsLogic.Summons) do
			local owned = table.find(clean.owned, def.id) ~= nil
			afford = afford .. ((not owned and (st.coins or 0) >= def.price) and "1" or "0")
		end
		return table.concat(clean.owned, ",") .. "|" .. rt.activeId .. "|" .. tostring(rt.activeUntil) .. "|" .. afford
	elseif kind == "units" then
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
	return nil
end

-- ===== UNITS panel: real 3D unit cards =====
do
	local function initUnitsPanelRuntime()
		local UnitPreviewLogic = require(ReplicatedStorage:WaitForChild("UnitPreviewLogic"))
		local UnitCardArt = require(ReplicatedStorage:WaitForChild("UnitCardArt"))
		local unitsSignature
		local unitsSigNow = nil
		local updateUnitsHeader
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
			"Hidden units still earn coins. Selling a duplicate pays 25% of its hatch value (card income × 40) and never removes your last copy.",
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

		-- Unit detail page: opens over the grid when a card is tapped. Big live viewer with name,
		-- tier, rank and income per second under it, plus BACK, HIDE/SHOW and SELL.
		local backToUnitsGrid = nil
		local detailUnit = nil
		local unitsDetail = Instance.new("Frame")
		unitsDetail.Name = "UnitsDetail"
		unitsDetail.Position = UDim2.fromOffset(0, 86)
		unitsDetail.Size = UDim2.new(1, 0, 1, -86)
		unitsDetail.BackgroundTransparency = 1
		unitsDetail.BorderSizePixel = 0
		unitsDetail.Visible = false
		unitsDetail.Parent = unitsView

		local unitsDetailCard = Instance.new("Frame")
		unitsDetailCard.Name = "UnitsPreviewCard"
		unitsDetailCard.Position = UDim2.fromOffset(0, 0)
		unitsDetailCard.Size = UDim2.new(1, 0, 1, 0)
		unitsDetailCard.BackgroundColor3 = P.bgInner
		unitsDetailCard.BorderSizePixel = 0
		unitsDetailCard.Parent = unitsDetail
		addCorner(unitsDetailCard, L.cornerRadius)
		local detailArt = Instance.new("Frame")
		detailArt.Name = "DetailArt"
		detailArt.Size = UDim2.fromScale(1, 1)
		detailArt.BackgroundTransparency = 1
		detailArt.Parent = unitsDetailCard
		local detailViewerHost = Instance.new("Frame")
		detailViewerHost.Name = "DetailViewer"
		detailViewerHost.AnchorPoint = Vector2.new(0.5, 0)
		detailViewerHost.Position = UDim2.new(0.5, 0, 0, 14)
		detailViewerHost.Size = UDim2.fromOffset(196, 196)
		detailViewerHost.BackgroundColor3 = P.bgInner
		detailViewerHost.BackgroundTransparency = 0.25
		detailViewerHost.BorderSizePixel = 0
		detailViewerHost.ClipsDescendants = true
		detailViewerHost.ZIndex = 5
		detailViewerHost.Parent = unitsDetailCard
		addCorner(detailViewerHost, 10)
		local detailHostStroke = addStroke(detailViewerHost, 1.4, P.cyan, 0.35)
		local detailPlaceholder = makeLabel(
			detailViewerHost,
			"Placeholder",
			"3D",
			UDim2.fromScale(0.5, 0.5),
			UDim2.fromScale(1, 1),
			Vector2.new(0.5, 0.5),
			FONT_HEADING,
			22,
			P.cyanSoft,
			Enum.TextXAlignment.Center,
			2
		)
		detailPlaceholder.TextTransparency = 0.55
		local detailStill = Instance.new("ImageLabel")
		detailStill.Name = "Still"
		detailStill.Size = UDim2.fromScale(1, 1)
		detailStill.BackgroundTransparency = 1
		detailStill.BorderSizePixel = 0
		detailStill.Image = UnitCardArt.stillAssetId()
		detailStill.ImageRectSize = Vector2.new(UnitCardArt.StillAtlas.cell, UnitCardArt.StillAtlas.cell)
		detailStill.ScaleType = Enum.ScaleType.Fit
		detailStill.ZIndex = 3
		detailStill.Visible = false
		detailStill.Parent = detailViewerHost

		local selectedName = makeLabel(
			unitsDetailCard,
			"SelectedName",
			"Select a unit",
			UDim2.new(0, 16, 0, 214),
			UDim2.new(1, -32, 0, 24),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			16,
			WHITE,
			Enum.TextXAlignment.Left,
			6
		)
		selectedName.TextWrapped = true
		fitLabel(selectedName, 300, 24, 16, 12, 0.52)
		local selectedInfo = makeLabel(
			unitsDetailCard,
			"SelectedInfo",
			"",
			UDim2.new(0, 16, 0, 242),
			UDim2.new(1, -32, 0, 18),
			Vector2.new(0, 0),
			FONT_HEADING,
			12,
			P.cyanSoft,
			Enum.TextXAlignment.Left,
			6
		)
		fitLabel(selectedInfo, 300, 18, 12, 12, 0.72)
		local selectedStars = makeLabel(
			unitsDetailCard,
			"SelectedStars",
			"",
			UDim2.new(0, 16, 0, 263),
			UDim2.new(0.5, -16, 0, 18),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			14,
			P.gold,
			Enum.TextXAlignment.Left,
			6
		)
		local selectedIncome = makeLabel(
			unitsDetailCard,
			"SelectedIncome",
			"",
			UDim2.new(0.5, 0, 0, 263),
			UDim2.new(0.5, -16, 0, 18),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			14,
			P.green,
			Enum.TextXAlignment.Right,
			6
		)
		fitLabel(selectedIncome, 120, 18, 14, 12, 0.52)
		local selectedHint = makeLabel(
			unitsDetailCard,
			"SelectedHint",
			"",
			UDim2.new(0, 16, 0, 284),
			UDim2.new(1, -32, 0, 16),
			Vector2.new(0, 0),
			FONT_BODY,
			12,
			P.muted,
			Enum.TextXAlignment.Center,
			6
		)
		fitLabel(selectedHint, 300, 16, 12, 12, 0.5)
		local detailBackBtn = newButton(
			unitsDetailCard,
			"DetailBackBtn",
			"BACK",
			UDim2.fromOffset(10, 300),
			UDim2.fromOffset(96, 44),
			Vector2.new(0, 0),
			{
				style = "secondary",
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				strokeThickness = 1.1,
				onClick = function()
					if backToUnitsGrid then
						backToUnitsGrid()
					end
				end,
			}
		)
		detailBackBtn.ZIndex = 8
		local detailHideBtn = newButton(
			unitsDetailCard,
			"DetailHideBtn",
			"HIDE",
			UDim2.fromOffset(112, 300),
			UDim2.fromOffset(96, 44),
			Vector2.new(0, 0),
			{
				style = "secondary",
				icon = "",
				artIcon = "eye",
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				strokeThickness = 1.1,
				onClick = function()
					if detailUnit then
						unitActionFlow("hide", detailUnit.uid, not (detailUnit.hidden == true))
					end
				end,
			}
		)
		detailHideBtn.ZIndex = 8
		local detailSellBtn = newButton(
			unitsDetailCard,
			"DetailSellBtn",
			"SELL",
			UDim2.fromOffset(214, 300),
			UDim2.fromOffset(96, 44),
			Vector2.new(0, 0),
			{
				style = "danger",
				icon = "",
				artIcon = "coin",
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				strokeThickness = 1.1,
				onClick = function()
					if detailUnit then
						unitActionFlow("sell", detailUnit.uid, nil)
					end
				end,
			}
		)
		detailSellBtn.ZIndex = 8

		local unitsGrid = Instance.new("ScrollingFrame")
		unitsGrid.Name = "UnitsGrid"
		unitsGrid.Position = UDim2.fromOffset(0, 86)
		unitsGrid.Size = UDim2.new(1, 0, 1, -86)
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

		local unitsState = UnitsPanelState.new()
		local unitTileRefs = {}
		local unitTileOrder = {}
		local selectUnit = nil
		local livePool = {} -- [key] = live ViewportFrame viewer
		local previewTemplates = {} -- [cardId] = Model template clone
		local activeCardIds = {} -- ordered card ids requested from the server
		local wantedCardIds = {} -- [cardId] = true for the current plan
		local currentPlan = nil
		local previewQueue = {}
		local previewQueueBusy = false
		local previewEpoch = 0
		local detailArtKey = nil

		local function tierAccentColor(tier)
			local a = UnitCardArt.accent(tier)
			return Color3.fromRGB(a.r, a.g, a.b)
		end

		local function unitsSlowMode()
			return slowMode == true or player:GetAttribute("SlowMode") == true
		end

		local function stopUnitSpin()
			if unitSpinConn then
				unitSpinConn:Disconnect()
				unitSpinConn = nil
			end
		end

		local function parseRGB(list)
			return Color3.fromRGB(list[1], list[2], list[3])
		end

		-- Draw the tier card back: dark navy glass tinted with the tier accent plus a code-drawn motif.
		local function drawTierBack(parent, tier, hidden)
			local design = UnitCardArt.design(tier)
			local accent = tierAccentColor(tier)
			local back = Instance.new("Frame")
			back.Name = "TierBack"
			back.Size = UDim2.fromScale(1, 1)
			back.BackgroundColor3 = parseRGB(design.backTop)
			back.BorderSizePixel = 0
			back.ClipsDescendants = true
			back.ZIndex = 1
			back.Parent = parent
			addCorner(back, L.cornerRadius)
			addGradient(back, parseRGB(design.backTop), parseRGB(design.backBottom), 90)
			local wash = Instance.new("Frame")
			wash.Name = "TierWash"
			wash.Size = UDim2.fromScale(1, 1)
			wash.BackgroundColor3 = accent
			wash.BackgroundTransparency = if hidden then 0.92 else (1 - (design.accentWash or 0.1))
			wash.BorderSizePixel = 0
			wash.ZIndex = 2
			wash.Parent = back
			addCorner(wash, L.cornerRadius)

			local function bar(name, pos, size, trans, rot, anchor)
				local f = Instance.new("Frame")
				f.Name = name
				f.Position = pos
				f.Size = size
				f.AnchorPoint = anchor or Vector2.new(0, 0)
				f.Rotation = rot or 0
				f.BackgroundColor3 = accent
				f.BackgroundTransparency = trans or 0.6
				f.BorderSizePixel = 0
				f.ZIndex = 2
				f.Parent = back
				return f
			end

			local pattern = design.pattern
			if pattern == "hairline" then
				bar("LineTop", UDim2.new(0.5, 0, 0, 18), UDim2.new(0.72, 0, 0, 2), 0.55, 0, Vector2.new(0.5, 0))
				bar("LineBottom", UDim2.new(0.5, 0, 1, -18), UDim2.new(0.72, 0, 0, 2), 0.55, 0, Vector2.new(0.5, 1))
				bar("LineMid", UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0.4, 0, 0, 1), 0.8, 0, Vector2.new(0.5, 0.5))
			elseif pattern == "chevron" then
				for row = 0, 1 do
					local y = 0.68 + row * 0.12
					local trans = 0.62 - row * 0.14
					bar(
						"ChevL" .. row,
						UDim2.new(0.5, -18, y, 0),
						UDim2.fromOffset(42, 2),
						trans,
						34,
						Vector2.new(0.5, 0.5)
					)
					bar(
						"ChevR" .. row,
						UDim2.new(0.5, 18, y, 0),
						UDim2.fromOffset(42, 2),
						trans,
						-34,
						Vector2.new(0.5, 0.5)
					)
				end
				bar("LineTop", UDim2.new(0.5, 0, 0, 16), UDim2.new(0.6, 0, 0, 2), 0.5, 0, Vector2.new(0.5, 0))
			elseif pattern == "facet" then
				local len = 64
				bar("FacetTL", UDim2.new(0, 8, 0, 8), UDim2.fromOffset(len, 2), 0.6, 45, Vector2.new(0, 0))
				bar("FacetTR", UDim2.new(1, -8, 0, 8), UDim2.fromOffset(len, 2), 0.6, -45, Vector2.new(1, 0))
				bar("FacetBL", UDim2.new(0, 8, 1, -8), UDim2.fromOffset(len, 2), 0.68, -45, Vector2.new(0, 1))
				bar("FacetBR", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(len, 2), 0.68, 45, Vector2.new(1, 1))
				local gem = bar(
					"FacetDiamond",
					UDim2.new(0.5, 0, 0, 44),
					UDim2.fromOffset(22, 22),
					0.82,
					45,
					Vector2.new(0.5, 0.5)
				)
				addStroke(gem, 1.4, accent, 0.35)
			elseif pattern == "sunburst" then
				local rays = math.max(1, design.rays or 0)
				for i = 1, rays do
					local angle = -70 + (i - 1) * (140 / math.max(1, rays - 1))
					bar(
						"Ray" .. i,
						UDim2.new(0.5, 0, 0, 10),
						UDim2.fromOffset(2, 280),
						0.78,
						angle,
						Vector2.new(0.5, 0)
					)
				end
				bar("LineTop", UDim2.new(0.5, 0, 0, 14), UDim2.new(0.78, 0, 0, 2), 0.46, 0, Vector2.new(0.5, 0))
				bar("LineBottom", UDim2.new(0.5, 0, 1, -14), UDim2.new(0.78, 0, 0, 2), 0.46, 0, Vector2.new(0.5, 1))
			elseif pattern == "crown" then
				local offsets = { -28, -14, 0, 14, 28 }
				local rots = { -32, -16, 0, 16, 32 }
				for i = 1, #offsets do
					bar(
						"CrownSpike" .. i,
						UDim2.new(0.5, offsets[i], 0, 64),
						UDim2.fromOffset(10, 40),
						0.58,
						rots[i],
						Vector2.new(0.5, 1)
					)
				end
				bar("CrownBand", UDim2.new(0.5, 0, 0, 64), UDim2.fromOffset(86, 4), 0.45, 0, Vector2.new(0.5, 0.5))
				bar("SlashL", UDim2.new(0, 8, 1, -8), UDim2.fromOffset(54, 2), 0.62, -45, Vector2.new(0, 1))
				bar("SlashR", UDim2.new(1, -8, 0, 8), UDim2.fromOffset(54, 2), 0.62, 45, Vector2.new(1, 0))
			end
			return back
		end

		-- Draw the tier frame: outer stroke plus an inner line for tiers above Common.
		local function drawTierFrame(parent, tier, hidden, z)
			local design = UnitCardArt.design(tier)
			local accent = tierAccentColor(tier)
			local outer = addStroke(
				parent,
				design.outerStroke or 1.6,
				accent,
				if hidden then 0.55 else (design.outerTransparency or 0.1)
			)
			outer.Name = "TierFrame"
			local inset = design.innerInset or 0
			if inset > 0 then
				local inner = Instance.new("Frame")
				inner.Name = "TierInnerFrame"
				inner.BackgroundTransparency = 1
				inner.Position = UDim2.fromOffset(inset, inset)
				inner.Size = UDim2.new(1, -inset * 2, 1, -inset * 2)
				inner.BorderSizePixel = 0
				inner.ZIndex = z or 3
				inner.Parent = parent
				addCorner(inner, math.max(1, L.cornerRadiusTiny))
				addStroke(inner, 1, accent, if hidden then 0.75 else (design.innerTransparency or 0.4))
			end
			return outer
		end

		local function updateHostStill(host, cardId, tier, hidden)
			if not host then
				return
			end
			local still = host:FindFirstChild("Still")
			local cell = UnitCardArt.stillCell(cardId)
			local asset = UnitCardArt.stillAssetId()
			if still and still:IsA("ImageLabel") then
				if cell and asset ~= "" then
					still.Image = asset
					still.ImageRectOffset = Vector2.new(cell.x, cell.y)
					still.ImageRectSize = Vector2.new(cell.w, cell.h)
					still.Visible = true
				else
					still.Visible = false
				end
			end
			local ph = host:FindFirstChild("Placeholder")
			if ph and ph:IsA("TextLabel") then
				ph.Visible = true
				ph.TextColor3 = if hidden then P.muted else tierAccentColor(tier or "Common")
			end
		end

		local function restoreHost(host)
			if not host or not host.Parent then
				return
			end
			local still = host:FindFirstChild("Still")
			if still and still:IsA("ImageLabel") then
				still.Visible = still.Image ~= "" and still.ImageRectSize.X > 0
			end
			local ph = host:FindFirstChild("Placeholder")
			if ph then
				ph.Visible = true
			end
		end

		local function destroyViewer(key)
			local viewer = livePool[key]
			if not viewer then
				return
			end
			livePool[key] = nil
			if viewer.track then
				pcall(function()
					viewer.track:Stop(0)
				end)
			end
			if viewer.model and viewer.model.Parent then
				viewer.model:Destroy()
			end
			if viewer.viewport and viewer.viewport.Parent then
				viewer.viewport:Destroy()
			end
			restoreHost(viewer.host)
		end

		local function releaseCardViewers()
			local keys = {}
			for key, viewer in pairs(livePool) do
				if viewer.kind == "card" then
					table.insert(keys, key)
				end
			end
			for _, key in ipairs(keys) do
				destroyViewer(key)
			end
		end

		local function hostForItem(item)
			if item.kind == "detail" then
				return detailViewerHost
			end
			local info = unitTileRefs[item.uid]
			return if info then info.host else nil
		end

		-- Build one live ViewportFrame viewer for a wheel: real rig clone, idle clip, slow yaw.
		local function makeViewer(item, template)
			if livePool[item.key] then
				return livePool[item.key]
			end
			local host = hostForItem(item)
			if not host or not host.Parent or not template then
				return nil
			end
			local card = cardById[item.cardId]
			local tier = if card then card.rarity else "Common"
			local accent = tierAccentColor(tier)
			local viewport = Instance.new("ViewportFrame")
			viewport.Name = "LivePreview"
			viewport.Size = UDim2.fromScale(1, 1)
			viewport.BackgroundColor3 = P.bgInner
			viewport.BackgroundTransparency = 0.18
			viewport.BorderSizePixel = 0
			viewport.ClipsDescendants = true
			viewport.ZIndex = 5
			viewport.Parent = host
			addCorner(viewport, 8)
			addStroke(viewport, 1, accent, 0.35)
			local world = Instance.new("WorldModel")
			world.Name = "World"
			world.Parent = viewport
			local cam = Instance.new("Camera")
			cam.Name = "Cam"
			cam.FieldOfView = 36
			cam.Parent = viewport
			viewport.CurrentCamera = cam
			local okClone, model = pcall(function()
				return template:Clone()
			end)
			if not okClone or not model then
				viewport:Destroy()
				return nil
			end
			model.Name = "Preview"
			for _, d in ipairs(model:GetDescendants()) do
				if
					d:IsA("LuaSourceContainer")
					or d:IsA("BaseScript")
					or d:IsA("Sound")
					or d:IsA("ParticleEmitter")
					or d:IsA("Trail")
					or d:IsA("Beam")
					or d:IsA("Smoke")
					or d:IsA("Fire")
					or d:IsA("Sparkles")
				then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
				end
			end
			model.Parent = world
			local viewer = {
				key = item.key,
				uid = item.uid,
				cardId = item.cardId,
				kind = item.kind,
				viewport = viewport,
				world = world,
				cam = cam,
				model = model,
				host = host,
				angle = 0,
				centerCF = CFrame.new(),
			}
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local animator = nil
			if humanoid then
				animator = humanoid:FindFirstChildOfClass("Animator")
				if not animator then
					animator = Instance.new("Animator")
					animator.Parent = humanoid
				end
			end
			if animator then
				local idleAnim = animator:FindFirstChild(UnitPreviewLogic.IDLE_CLIP)
				if not idleAnim or not idleAnim:IsA("Animation") then
					idleAnim = Instance.new("Animation")
					idleAnim.Name = UnitPreviewLogic.IDLE_CLIP
					idleAnim.AnimationId = "rbxassetid://507766666"
					idleAnim.Parent = animator
				end
				local okTrack, track = pcall(function()
					return animator:LoadAnimation(idleAnim)
				end)
				if okTrack and track then
					track.Looped = true
					track.Priority = Enum.AnimationPriority.Idle
					pcall(function()
						track:Play(0)
					end)
					viewer.track = track
				end
			end
			local okBox, boxCF, boxSize = pcall(function()
				return model:GetBoundingBox()
			end)
			if not okBox or not boxCF or not boxSize or boxSize.Magnitude <= 0 then
				model:Destroy()
				viewport:Destroy()
				return nil
			end
			local center = boxCF.Position
			local extent = math.max(boxSize.X, boxSize.Y, boxSize.Z, 0.1)
			local dist = extent * 1.15 + 1.2
			cam.CFrame = CFrame.lookAt(center + Vector3.new(0, boxSize.Y * 0.05, -dist), center)
			local centerCF = CFrame.new(center)
			model.WorldPivot = centerCF
			model:PivotTo(centerCF)
			viewer.centerCF = centerCF
			livePool[item.key] = viewer
			local still = host:FindFirstChild("Still")
			if still then
				still.Visible = false
			end
			local ph = host:FindFirstChild("Placeholder")
			if ph then
				ph.Visible = false
			end
			return viewer
		end

		local function pumpPreviewQueue()
			if previewQueueBusy then
				return
			end
			previewQueueBusy = true
			task.spawn(function()
				while #previewQueue > 0 do
					local job = table.remove(previewQueue, 1)
					if job.epoch == previewEpoch then
						local ok, result
						if job.arg == "none" then
							ok, result = pcall(function()
								return UnitPreview:InvokeServer("none")
							end)
						else
							ok, result = pcall(function()
								return UnitPreview:InvokeServer(job.arg)
							end)
						end
						if job.callback and job.epoch == previewEpoch then
							job.callback(ok and result or nil)
						end
					end
				end
				previewQueueBusy = false
			end)
		end

		local function enqueuePreview(arg, callback)
			table.insert(previewQueue, { epoch = previewEpoch, arg = arg, callback = callback })
			pumpPreviewQueue()
		end

		local function applyPreviewPlan()
			if not unitsState.open or not overlay.Visible or panelKind ~= "units" or not unitsView.Visible then
				return
			end
			local sorted = GameLogic.sortedUnits((state and state.units) or {})
			local entries = {}
			for i, unit in ipairs(sorted) do
				entries[i] = { uid = unit.uid, cardId = unit.cardId }
			end
			local detailOpen = unitsState.detailOpen == true
			local slow = unitsSlowMode()
			local visible = {}
			if not detailOpen and unitsGrid.Visible then
				local gridPos = unitsGrid.AbsolutePosition
				local gridSize = unitsGrid.AbsoluteSize
				local view = { x = 0, y = 0, w = gridSize.X, h = gridSize.Y }
				local rects = {}
				for i, uid in ipairs(unitTileOrder) do
					local info = unitTileRefs[uid]
					if info and info.tile and info.tile.Parent then
						local tile = info.tile
						rects[i] = {
							x = tile.AbsolutePosition.X - gridPos.X,
							y = tile.AbsolutePosition.Y - gridPos.Y,
							w = tile.AbsoluteSize.X,
							h = tile.AbsoluteSize.Y,
						}
					else
						rects[i] = { x = 0, y = 0, w = 0, h = 0 }
					end
				end
				visible = UnitPreviewLogic.visibleIndices(rects, view)
			end
			local plan = UnitPreviewLogic.buildPlan({
				entries = entries,
				visible = visible,
				detail = detailOpen,
				selectedUid = unitsState.selectedUid,
				slowMode = slow,
			})
			currentPlan = plan
			local wanted = {}
			for _, id in ipairs(plan.liveCardIds) do
				wanted[id] = true
			end
			wantedCardIds = wanted
			local diff = UnitPreviewLogic.reconcile(livePool, plan)
			for _, key in ipairs(diff.release) do
				destroyViewer(key)
			end
			for _, item in ipairs(diff.create) do
				local template = previewTemplates[item.cardId]
				if template then
					makeViewer(item, template)
				end
			end
			local req = UnitPreviewLogic.reconcileCardIds(activeCardIds, plan.liveCardIds)
			for _, id in ipairs(req.drop) do
				enqueuePreview("drop:" .. id)
				local tpl = previewTemplates[id]
				previewTemplates[id] = nil
				if tpl and tpl.Parent then
					tpl:Destroy()
				end
			end
			local nextActive = {}
			for _, id in ipairs(req.keep) do
				table.insert(nextActive, id)
			end
			for _, id in ipairs(req.request) do
				table.insert(nextActive, id)
			end
			activeCardIds = nextActive
			for _, id in ipairs(req.request) do
				local epoch = previewEpoch
				enqueuePreview(id, function(result)
					if epoch ~= previewEpoch or not wantedCardIds[id] then
						return
					end
					local source = nil
					if typeof(result) == "Instance" and result:IsA("Model") then
						source = result
					end
					if not source then
						local folder = ReplicatedStorage:FindFirstChild("UnitPreviews")
						if folder then
							for _, child in ipairs(folder:GetChildren()) do
								if child:IsA("Model") and child:GetAttribute("CardId") == id then
									source = child
									break
								end
							end
						end
					end
					if not source then
						return
					end
					if previewTemplates[id] then
						return
					end
					local okClone, tpl = pcall(function()
						return source:Clone()
					end)
					if not okClone or not tpl then
						return
					end
					tpl.Name = "Template_" .. id
					previewTemplates[id] = tpl
					if not currentPlan then
						return
					end
					for _, item in ipairs(currentPlan.live or {}) do
						if item.cardId == id and not livePool[item.key] then
							makeViewer(item, tpl)
						end
					end
				end)
			end
			for uid in pairs(unitTileRefs) do
				if not livePool["card:" .. tostring(uid)] then
					local info = unitTileRefs[uid]
					restoreHost(if info then info.host else nil)
				end
			end
			if not livePool["detail"] then
				restoreHost(detailViewerHost)
			end
		end

		local function refreshSelectionVisuals()
			for uid, info in pairs(unitTileRefs) do
				if info.selectedGlow then
					info.selectedGlow.Visible = uid == unitsState.selectedUid
				end
			end
		end

		local function countCardUnits(cardId, sorted)
			local n = 0
			for _, unit in ipairs(sorted) do
				if unit.cardId == cardId then
					n += 1
				end
			end
			return n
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
			if not unitsState.detailOpen then
				detailUnit = nil
				return
			end
			if not found then
				detailUnit = nil
				unitsState = UnitsPanelState.back(unitsState)
				unitsDetail.Visible = false
				unitsGrid.Visible = true
				return
			end
			local card = cardById[found.cardId]
			if not card then
				return
			end
			detailUnit = found
			local tier = UnitCardArt.normalizeTier(card.rarity)
			local accent = tierAccentColor(tier)
			local rank = math.clamp(math.floor(tonumber(found.rank) or 1), 1, GameConfig.MaxCardRank)
			local hidden = found.hidden == true
			local perSecond = GameLogic.unitIncomeFor(found) * GameLogic.rebirthMultiplier(st)

			local artKey = tostring(found.cardId) .. "|" .. tier .. (if hidden then "|h" else "|v")
			if detailArtKey ~= artKey then
				detailArtKey = artKey
				for _, c in ipairs(detailArt:GetChildren()) do
					c:Destroy()
				end
				drawTierBack(detailArt, tier, hidden)
				drawTierFrame(detailArt, tier, hidden, 3)
			end
			detailHostStroke.Color = accent
			detailHostStroke.Transparency = if hidden then 0.6 else 0.22
			updateHostStill(detailViewerHost, found.cardId, tier, hidden)

			-- 0.65.0: the detail card is raw screen pixels; lay the page out from the live card size.
			local detailH = unitsDetailCard.AbsoluteSize.Y
			local cardW = unitsDetailCard.AbsoluteSize.X
			local innerW = math.max(120, cardW - 20)
			local btnH = panelTouch(30)
			local sideLayout = detailH < 300
			local compact = detailH < 180
			local viewerSize
			local nameX, nameW
			local btnX, btnY, btnW
			selectedInfo.Visible = not compact
			selectedHint.Visible = not compact
			if compact then
				-- Very short card (640x360: 74 px tall): one row. Viewer left, name and stats beside it,
				-- buttons right. The info and hint lines do not fit at the 12 px floor, so they hide.
				local pad = 8
				local innerH = math.floor(detailH - pad * 2)
				viewerSize = math.clamp(innerH, 40, 96)
				local topY = pad + math.floor((innerH - viewerSize) / 2)
				detailViewerHost.AnchorPoint = Vector2.new(0, 0)
				detailViewerHost.Position = UDim2.fromOffset(12, topY)
				detailViewerHost.Size = UDim2.fromOffset(viewerSize, viewerSize)
				local btnAreaW = 182
				local rightX = 12 + viewerSize + 12
				local rightW = math.max(96, cardW - rightX - 12 - btnAreaW - 12)
				local infoY = topY + math.floor((viewerSize - 44) / 2)
				local halfW = math.floor(rightW * 0.5)
				selectedName.Position = UDim2.fromOffset(rightX, infoY)
				selectedName.Size = UDim2.fromOffset(rightW, 24)
				selectedStars.Position = UDim2.fromOffset(rightX, infoY + 26)
				selectedStars.Size = UDim2.fromOffset(halfW, 18)
				selectedIncome.Position = UDim2.fromOffset(rightX + halfW, infoY + 26)
				selectedIncome.Size = UDim2.fromOffset(rightW - halfW, 18)
				nameX, nameW = rightX, rightW
				btnX, btnW = cardW - 8 - btnAreaW, btnAreaW
				btnY = pad + math.floor((innerH - btnH) / 2)
			elseif sideLayout then
				-- Short card: viewer left, info + buttons right so nothing clips (250 px kept for the info text).
				local widthCap = math.max(80, cardW - 12 - 14 - 12 - 250)
				viewerSize = math.clamp(math.min(math.floor(detailH - 24), widthCap), 80, 170)
				local infoBlockH = 88
				local contentH = math.max(viewerSize, infoBlockH + btnH + 2)
				local topY = math.max(8, math.floor((detailH - contentH) / 2))
				detailViewerHost.AnchorPoint = Vector2.new(0, 0)
				detailViewerHost.Position = UDim2.fromOffset(12, topY)
				detailViewerHost.Size = UDim2.fromOffset(viewerSize, viewerSize)
				local rightX = 12 + viewerSize + 14
				local rightW = math.max(120, cardW - rightX - 12)
				local infoY = topY + 4
				local halfW = math.floor(rightW * 0.5)
				selectedName.Position = UDim2.fromOffset(rightX, infoY)
				selectedName.Size = UDim2.fromOffset(rightW, 24)
				selectedInfo.Position = UDim2.fromOffset(rightX, infoY + 26)
				selectedInfo.Size = UDim2.fromOffset(rightW, 18)
				selectedStars.Position = UDim2.fromOffset(rightX, infoY + 46)
				selectedStars.Size = UDim2.fromOffset(halfW, 18)
				selectedIncome.Position = UDim2.fromOffset(rightX + halfW, infoY + 46)
				selectedIncome.Size = UDim2.fromOffset(rightW - halfW, 18)
				selectedHint.Position = UDim2.fromOffset(rightX, infoY + 66)
				selectedHint.Size = UDim2.fromOffset(rightW, 16)
				nameX, nameW = rightX, rightW
				btnX, btnW = rightX, rightW
				btnY = topY + infoBlockH + 2
			else
				viewerSize = math.clamp(
					math.floor(detailH - 150),
					GuiTheme.Units.DetailViewerMin,
					GuiTheme.Units.DetailViewerMax
				)
				local infoH = 88
				local totalH = viewerSize + infoH + 10 + btnH
				local topY = math.max(10, math.floor((detailH - totalH) / 2))
				detailViewerHost.AnchorPoint = Vector2.new(0.5, 0)
				detailViewerHost.Position = UDim2.new(0.5, 0, 0, topY)
				detailViewerHost.Size = UDim2.fromOffset(viewerSize, viewerSize)
				local infoY = topY + viewerSize + 4
				selectedName.Position = UDim2.fromOffset(16, infoY)
				selectedName.Size = UDim2.new(1, -32, 0, 24)
				selectedInfo.Position = UDim2.fromOffset(16, infoY + 26)
				selectedInfo.Size = UDim2.new(1, -32, 0, 18)
				selectedStars.Position = UDim2.fromOffset(16, infoY + 46)
				selectedStars.Size = UDim2.new(0.5, -16, 0, 18)
				selectedIncome.Position = UDim2.new(0.5, 0, 0, infoY + 46)
				selectedIncome.Size = UDim2.new(0.5, -16, 0, 18)
				selectedHint.Position = UDim2.fromOffset(16, infoY + 66)
				selectedHint.Size = UDim2.new(1, -32, 0, 16)
				nameX, nameW = 16, innerW
				btnX, btnW = 10, innerW
				btnY = infoY + infoH
			end
			detailHideBtn.Visible = true
			selectedName.Text = card.name
			selectedName.TextColor3 = if hidden then P.muted else WHITE
			selectedInfo.Text = string.upper(tier)
				.. " · Rank "
				.. rank
				.. "/"
				.. GameConfig.MaxCardRank
				.. (if hidden then " · Hidden" else "")
			selectedInfo.TextColor3 = if hidden then P.dim else accent
			selectedStars.Text = GuiTheme.formatStars(rank, GameConfig.MaxCardRank)
			selectedIncome.Text = "+$" .. formatRate(perSecond) .. "/s"
			selectedHint.Text = if unitsSlowMode()
				then "Still preview · Slow mode"
				else "Live preview"
			fitLabel(selectedName, nameW, 24, 16, 12, 0.52)
			fitLabel(selectedInfo, nameW, 18, 12, 12, 0.72)
			fitLabel(selectedIncome, math.max(80, math.floor(nameW * 0.5)), 18, 14, 12, 0.52)
			fitLabel(selectedHint, nameW, 16, 12, 12, 0.5)
			local duplicate = countCardUnits(found.cardId, sorted) > 1
			detailHideBtn.Label.Text = if hidden then "SHOW" else "HIDE"
			detailSellBtn.Visible = duplicate
			local gap = 6
			local backW = math.max(56, math.floor(btnW * 0.3))
			local sellW = if duplicate then math.max(56, math.floor(btnW * 0.32)) else 0
			local hideW = math.max(56, btnW - backW - sellW - (if duplicate then gap * 2 else gap))
			detailBackBtn.Position = UDim2.fromOffset(btnX, btnY)
			detailBackBtn.Size = UDim2.fromOffset(backW, btnH)
			detailHideBtn.Position = UDim2.fromOffset(btnX + backW + gap, btnY)
			detailHideBtn.Size = UDim2.fromOffset(hideW, btnH)
			detailSellBtn.Position = UDim2.fromOffset(btnX + backW + gap + hideW + gap, btnY)
			detailSellBtn.Size = UDim2.fromOffset(sellW, btnH)
		end

		backToUnitsGrid = function()
			unitsState = UnitsPanelState.back(unitsState)
			unitsDetail.Visible = false
			unitsGrid.Visible = true
			local sorted = GameLogic.sortedUnits((state and state.units) or {})
			refreshSelectionVisuals()
			updateSelectedPreview(state or {}, sorted)
			task.defer(applyPreviewPlan)
		end

		selectUnit = function(uid)
			if not unitsState.open then
				return
			end
			local sorted = GameLogic.sortedUnits((state and state.units) or {})
			unitsState = UnitsPanelState.select(unitsState, uid, sorted)
			refreshSelectionVisuals()
			unitsGrid.Visible = not unitsState.detailOpen
			unitsDetail.Visible = unitsState.detailOpen
			updateSelectedPreview(state or {}, sorted)
			task.defer(applyPreviewPlan)
		end

		closeUnitsPanel = function()
			unitsState = UnitsPanelState.close(unitsState)
			previewEpoch += 1
			previewQueue = {}
			local info = UnitPreviewLogic.closeCleanup(livePool, activeCardIds)
			local keys = {}
			for key in pairs(livePool) do
				table.insert(keys, key)
			end
			for _, key in ipairs(keys) do
				destroyViewer(key)
			end
			for _, tpl in pairs(previewTemplates) do
				if tpl and tpl.Parent then
					tpl:Destroy()
				end
			end
			previewTemplates = {}
			activeCardIds = {}
			wantedCardIds = {}
			currentPlan = nil
			detailUnit = nil
			detailArtKey = nil
			unitTileRefs = {}
			unitTileOrder = {}
			if info.requestNone then
				enqueuePreview("none")
			end
			stopUnitSpin()
		end

		-- Stand-in model used only if the live preview could not be fetched (R15 RIG V75: standard R15 parts).
		fallbackUnitModel = function()
			local model = Instance.new("Model")
			model.Name = "UnitFallback"
			local function part(name, size, color, center, transparency)
				local p = Instance.new("Part")
				p.Name = name
				p.Size = size
				p.Color = color
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Transparency = transparency or 0
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
				p.CFrame = CFrame.new(center)
				p.Parent = model
				return p
			end
			local cyan = P.cyan
			local navy = P.bgRaised
			part("HumanoidRootPart", Vector3.new(2, 2, 1), navy, Vector3.new(0, 3.1924, 0), 1)
			part("LowerTorso", Vector3.new(1.9914, 0.4007, 1.004), navy, Vector3.new(0, 2.3924, 0))
			part("UpperTorso", Vector3.new(1.9432, 1.698, 1.004), navy, Vector3.new(0, 3.4414, 0))
			part("Head", Vector3.new(1.159, 1.182, 1.1606), P.white, Vector3.new(0, 4.8662, 0))
			part("LeftUpperArm", Vector3.new(1.0011, 1.2416, 1.0019), cyan, Vector3.new(-1.4721, 3.62, 0))
			part("LeftLowerArm", Vector3.new(1.0011, 1.1175, 1.0019), cyan, Vector3.new(-1.4721, 2.9903, 0))
			part("LeftHand", Vector3.new(0.9843, 0.3158, 1.0283), cyan, Vector3.new(-1.4721, 2.3265, 0))
			part("RightUpperArm", Vector3.new(1.0011, 1.2416, 1.0019), cyan, Vector3.new(1.4721, 3.62, 0))
			part("RightLowerArm", Vector3.new(1.0011, 1.1175, 1.0019), cyan, Vector3.new(1.4721, 2.9903, 0))
			part("RightHand", Vector3.new(0.9843, 0.3158, 1.0283), cyan, Vector3.new(1.4721, 2.3265, 0))
			part("LeftUpperLeg", Vector3.new(0.9928, 1.3629, 0.9727), navy, Vector3.new(-0.5, 1.721, 0))
			part("LeftLowerLeg", Vector3.new(0.9928, 1.3007, 0.9728), navy, Vector3.new(-0.5, 0.8585, 0))
			part("LeftFoot", Vector3.new(1.0089, 0.312, 1.0011), navy, Vector3.new(-0.5, 0.156, 0))
			part("RightUpperLeg", Vector3.new(0.9928, 1.3629, 0.9727), navy, Vector3.new(0.5, 1.721, 0))
			part("RightLowerLeg", Vector3.new(0.9928, 1.3007, 0.9728), navy, Vector3.new(0.5, 0.8584, 0))
			part("RightFoot", Vector3.new(1.0089, 0.312, 1.0011), navy, Vector3.new(0.5, 0.1559, 0))
			return model
		end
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
					if unitsState.detailOpen then
						pendingPopName = if action == "sell" then "DetailSellBtn" else "DetailHideBtn"
					else
						pendingPopName = if action == "sell" then "SellBtn" else "HideBtn"
					end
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

		-- Card tile: tier card back + frame, real 3D host (live ViewportFrame when visible and under the cap),
		-- title, tier, rank stars, income and HIDE/SELL. Only visible cards get a live viewer.
		local function unitTileHeight()
			local btnH = panelTouch(30)
			return math.max(226, btnH + 182)
		end

		local function buildUnitTile(parent, order, unit, st, duplicate, cellW)
			local card = cardById[unit.cardId]
			if not card then
				return nil
			end
			local tier = UnitCardArt.normalizeTier(card.rarity)
			local accent = tierAccentColor(tier)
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
			tile.BackgroundColor3 = P.bgInner
			tile.BorderSizePixel = 0
			tile.LayoutOrder = order
			tile.Parent = parent
			addCorner(tile, L.cornerRadius)
			drawTierBack(tile, tier, hidden)
			drawTierFrame(tile, tier, hidden, 3)
			addSystemTicks(tile, accent, L.tickSmall, L.tickThin, if hidden then 0.3 else 0.12)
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
			bar.Size = UDim2.fromOffset(3, tileH - 122)
			bar.Position = UDim2.fromOffset(5, 108)
			bar.BackgroundColor3 = accent
			bar.BackgroundTransparency = if hidden then 0.55 else 0.2
			bar.BorderSizePixel = 0
			bar.ZIndex = 4
			bar.Parent = tile
			addCorner(bar, 100)

			local host = Instance.new("Frame")
			host.Name = "CardViewport"
			host.Position = UDim2.fromOffset(6, 6)
			host.Size = UDim2.fromOffset(math.max(40, cellW - 12), u.ViewportHeight)
			host.BackgroundColor3 = P.bgInner
			host.BackgroundTransparency = 0.18
			host.BorderSizePixel = 0
			host.ClipsDescendants = true
			host.ZIndex = 4
			host.Parent = tile
			addCorner(host, 8)
			addStroke(host, 1.2, accent, if hidden then 0.6 else 0.3)
			makeLabel(
				host,
				"Placeholder",
				"3D",
				UDim2.fromScale(0.5, 0.5),
				UDim2.fromScale(1, 1),
				Vector2.new(0.5, 0.5),
				FONT_HEADING,
				14,
				accent,
				Enum.TextXAlignment.Center,
				2
			).TextTransparency =
				0.45
			local still = Instance.new("ImageLabel")
			still.Name = "Still"
			still.Size = UDim2.fromScale(1, 1)
			still.BackgroundTransparency = 1
			still.BorderSizePixel = 0
			still.Image = UnitCardArt.stillAssetId()
			still.ImageRectSize = Vector2.new(UnitCardArt.StillAtlas.cell, UnitCardArt.StillAtlas.cell)
			still.ScaleType = Enum.ScaleType.Fit
			still.ZIndex = 3
			still.Visible = false
			still.Parent = host
			updateHostStill(host, unit.cardId, tier, hidden)

			local tagW = math.min(88, math.max(58, cellW - 24))
			local tagBg = Instance.new("Frame")
			tagBg.Name = "TierTagBg"
			tagBg.AnchorPoint = Vector2.new(1, 0)
			tagBg.Position = UDim2.new(1, -5, 0, 5)
			tagBg.Size = UDim2.fromOffset(tagW, 18)
			tagBg.BackgroundColor3 = P.bgInner
			tagBg.BackgroundTransparency = 0.15
			tagBg.BorderSizePixel = 0
			tagBg.ZIndex = 7
			tagBg.Parent = host
			addCorner(tagBg, L.cornerRadiusTiny)
			addStroke(tagBg, 1, accent, 0.45)
			local tag = makeLabel(
				tagBg,
				"TierTag",
				string.upper(tier),
				UDim2.fromScale(0.5, 0.5),
				UDim2.new(1, -6, 1, -2),
				Vector2.new(0.5, 0.5),
				FONT_HEADING,
				MIN_TEXT_SIZE,
				if hidden then P.muted else accent,
				Enum.TextXAlignment.Center,
				8
			)
			fitLabel(tag, tagW - 6, 16, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.72)

			local title = makeLabel(
				tile,
				"Title",
				card.name,
				UDim2.fromOffset(10, 105),
				UDim2.new(1, -18, 0, 32),
				Vector2.new(0, 0),
				FONT_BODY_BOLD,
				MIN_TEXT_SIZE,
				if hidden then P.muted else WHITE,
				Enum.TextXAlignment.Left,
				5
			)
			title.TextWrapped = true
			fitLabel(title, cellW - 20, 32, 13, 12, 0.52)
			local rarity = makeLabel(
				tile,
				"Rarity",
				string.upper(tier),
				UDim2.fromOffset(10, 138),
				UDim2.new(1, -18, 0, 14),
				Vector2.new(0, 0),
				FONT_HEADING,
				MIN_TEXT_SIZE,
				if hidden then P.dim else accent,
				Enum.TextXAlignment.Left,
				5
			)
			fitLabel(rarity, cellW - 20, 14, 12, 12, 0.72)
			makeLabel(
				tile,
				"Stars",
				GuiTheme.formatStars(rank, GameConfig.MaxCardRank),
				UDim2.fromOffset(10, 154),
				UDim2.new(0.55, -8, 0, 16),
				Vector2.new(0, 0),
				FONT_BODY_BOLD,
				MIN_TEXT_SIZE,
				P.gold,
				Enum.TextXAlignment.Left,
				5
			)
			local income = makeLabel(
				tile,
				"Income",
				"+$" .. formatRate(perSecond) .. "/s",
				UDim2.new(0.55, 0, 0, 154),
				UDim2.new(0.45, -10, 0, 16),
				Vector2.new(0, 0),
				FONT_BODY_BOLD,
				MIN_TEXT_SIZE,
				P.green,
				Enum.TextXAlignment.Right,
				5
			)
			fitLabel(income, math.max(40, math.floor(cellW * 0.45) - 12), 16, 12, 12, 0.52)

			local btnH = panelTouch(30)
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
					labelSize = 13,
					minLabelSize = 13,
					strokeThickness = 1.1,
					onClick = function()
						unitActionFlow("hide", unit.uid, not hidden)
					end,
				}
			)
			hideBtn.ZIndex = 6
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
						labelSize = 13,
						minLabelSize = 13,
						strokeThickness = 1.1,
						onClick = function()
							unitActionFlow("sell", unit.uid, nil)
						end,
					}
				)
				sellBtn.ZIndex = 6
			end
			local selectedGlow = Instance.new("Frame")
			selectedGlow.Name = "SelectedGlow"
			selectedGlow.Size = UDim2.fromScale(1, 1)
			selectedGlow.BackgroundTransparency = 1
			selectedGlow.BorderSizePixel = 0
			selectedGlow.ZIndex = 9
			selectedGlow.Visible = false
			selectedGlow.Parent = tile
			addCorner(selectedGlow, L.cornerRadius)
			addStroke(selectedGlow, 2.2, P.cyan, 0)
			return { tile = tile, host = host, still = still, selectedGlow = selectedGlow, tier = tier }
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

		updateUnitsHeader = function(st)
			local summary = GameLogic.unitSummary(st or {})
			unitsTotalLabel.Text = "TOTAL " .. summary.total
			unitsShownLabel.Text = "SHOWN " .. summary.shown
			unitsIncomeLabel.Text = "+$" .. formatRate(summary.incomePerSecond) .. "/s"
		end

		local previewRefreshQueued = false
		local function schedulePreviewRefresh()
			if previewRefreshQueued then
				return
			end
			previewRefreshQueued = true
			task.defer(function()
				previewRefreshQueued = false
				if
					unitsState.open
					and not unitsState.detailOpen
					and overlay.Visible
					and panelKind == "units"
					and unitsView.Visible
				then
					applyPreviewPlan()
				end
			end)
		end
		unitsGrid:GetPropertyChangedSignal("CanvasPosition"):Connect(schedulePreviewRefresh)
		unitsGrid:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedulePreviewRefresh)

		renderUnitsPanel = function(st)
			st = st or state or {}
			releaseCardViewers()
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
			panelSigNow = panelSig("units", st)
			updateUnitsHeader(st)

			-- 0.65.0: the grid is raw screen pixels; size cells from the live view width (like the results grid).
			local rawW = unitsView.AbsoluteSize.X
			local cols = GuiTheme.unitsColumns(rawW)
			local cellW = GuiTheme.unitCellWidth(rawW, cols)
			unitsLayout.CellSize = UDim2.fromOffset(cellW, unitTileHeight())

			local units = st.units or {}
			local sorted = GameLogic.sortedUnits(units)
			unitTileRefs = {}
			unitTileOrder = {}
			unitsState = if unitsState.open
				then UnitsPanelState.sync(unitsState, sorted)
				else UnitsPanelState.open(unitsState, sorted)
			if #sorted == 0 then
				unitsDetail.Visible = false
				unitsGrid.Visible = true
				local empty = glassCard(
					unitsView,
					"UnitsEmpty",
					UDim2.fromOffset(0, 86),
					UDim2.new(1, 0, 0, 132),
					Vector2.new(0, 0),
					{
						radius = D.CornerSmall,
						top = P.bgCard,
						bottom = P.bgChip,
						stroke = P.purple,
						strokeTransparency = 0.5,
					}
				)
				local et = makeLabel(
					empty,
					"EmptyTitle",
					"No units yet",
					UDim2.new(0.5, 0, 0, 18),
					UDim2.fromOffset(220, 24),
					Vector2.new(0.5, 0),
					FONT_HEADING,
					13,
					P.purple,
					Enum.TextXAlignment.Center
				)
				fitLabel(et, 220, 24, 13, 12, 0.68)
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
						table.insert(unitTileOrder, unit.uid)
					end
				end
			end
			if unitsState.detailOpen and #sorted > 0 then
				unitsDetail.Visible = true
				unitsGrid.Visible = false
			else
				unitsDetail.Visible = false
				unitsGrid.Visible = true
			end
			refreshSelectionVisuals()
			updateSelectedPreview(st, sorted)

			-- One Heartbeat for all live viewers while the UNITS panel is open (no cost when closed).
			if not unitSpinConn then
				unitSpinConn = RunService.Heartbeat:Connect(function(dt)
					if not overlay.Visible or panelKind ~= "units" or not unitsView.Visible then
						return
					end
					if UnitPreviewLogic.isSlowMode(unitsSlowMode()) then
						return
					end
					for _, viewer in pairs(livePool) do
						if viewer.model and viewer.model.Parent then
							viewer.angle = UnitPreviewLogic.advanceAngle(viewer.angle, dt, false)
							viewer.model:PivotTo(viewer.centerCF * CFrame.Angles(0, math.rad(viewer.angle), 0))
						end
					end
				end)
			end
			task.defer(applyPreviewPlan)
		end
		initUnitsPanelRuntime()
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
	return table.concat(parts, " · ")
end

local function packOddsText(pack)
	local parts = {}
	for _, r in ipairs(RARITY_ORDER) do
		local v = pack.odds[r] or 0
		table.insert(parts, r .. " " .. tostring(v) .. "%")
	end
	return table.concat(parts, " · ")
end

local function buildPackPanel()
	local st = state or {}
	local liveIncome = tonumber(st.incomePerSecond) or GameLogic.incomePerSecond(st)
	local incomeRow = addRow(40, Color3.fromRGB(26, 54, 96))
	local incomeLabel = makeLabel(
		incomeRow,
		"PackIncomeNow",
		"Income now +$" .. formatRate(liveIncome) .. "/s",
		UDim2.fromOffset(12, 0),
		UDim2.new(1, -24, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		13,
		P.green,
		Enum.TextXAlignment.Left
	)
	fitLabel(incomeLabel, 296, 24, 13, 10, 0.52)
	for _, pack in ipairs(CardData.packs) do
		local row = addRow(130)
		colorBar(row, 130, ZONE_COLORS[pack.zone] or WHITE)
		local name = makeLabel(
			row,
			"PackName",
			pack.name,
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
				.. " · "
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
			"Cards: " .. pack.cardCount .. " · " .. packShapeText(pack),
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
			"Chance per card: " .. packOddsText(pack),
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
		"Every pack is free. Take a pack from a zone stand, carry it to the Safe Zone, then open it there.",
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
				.. " · "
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
			"Chance per card: " .. packShapeText(pack),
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

	sectionRow("Sell duplicates", P.purple, 22)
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
						labelSize = 13,
						minLabelSize = 13,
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
			pack.name .. " · Zone " .. pack.zone .. ": " .. (GameConfig.ZoneNames[pack.zone] or ""),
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
				card.rarity .. " · " .. card.genre .. " · +" .. card.income .. "/s",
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
		"Carry a pack or a stolen card into the Safe Zone to keep it. In the Safe Zone, tap the ground to open a pack or place a card.",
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
	local incomePreview = GameLogic.rebirthIncomePreview(st)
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
	if ARTW.tile(icon, "rebirth", P.cyanSoft) then
		glyph.Text = ""
	end
	makeLabel(
		hero,
		"SpeedCaption",
		"Speed needed",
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
		art = ARTW.wire and ARTW.wire.Bars.track or nil,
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
		-- V81 art: bar_fill 9-slice (vector gradient stays as fallback).
		if ARTW.wire then
			ARTW.glass(fill, ARTW.wire.Bars.fill)
		end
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
		"Income multiplier: ×" .. string.sub(nowMult, 3),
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
		"NEXT " .. nextMult,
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
		"Resets Speed, coins and upgrades. Keeps cards, units, treadmill, assistants and rebirths.",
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

	-- 0.119.0 stage 3: real before/after income/s from GameLogic.rebirthIncomePreview.
	-- Not ready: the same numbers greyed, with the Speed cost.
	local incomeH = if ready then 62 else 84
	local incomeRow = addRow(incomeH)
	local captionColor = if ready then P.cyanSoft else P.muted
	local beforeColor = if ready then WHITE else P.muted
	local afterColor = if ready then P.green else P.muted
	local nowCap = makeLabel(
		incomeRow,
		"IncomeNowCaption",
		FirstHelpLogic.RebirthPanel.IncomeNow,
		UDim2.fromOffset(12, 6),
		UDim2.new(0.5, -18, 0, 16),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		captionColor,
		Enum.TextXAlignment.Left
	)
	fitLabel(nowCap, 120, 16, 13, 13, 0.68)
	local nowVal = makeLabel(
		incomeRow,
		"IncomeNow",
		"+$" .. formatRate(incomePreview.before) .. "/s",
		UDim2.fromOffset(12, 24),
		UDim2.new(0.5, -18, 0, 26),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		15,
		beforeColor,
		Enum.TextXAlignment.Left
	)
	fitLabel(nowVal, 120, 26, 15, 12, 0.54)
	local afterCap = makeLabel(
		incomeRow,
		"IncomeAfterCaption",
		FirstHelpLogic.RebirthPanel.IncomeAfter,
		UDim2.new(0.5, 6, 0, 6),
		UDim2.new(0.5, -18, 0, 16),
		Vector2.new(0, 0),
		FONT_HEADING,
		MIN_TEXT_SIZE,
		captionColor,
		Enum.TextXAlignment.Left
	)
	fitLabel(afterCap, 120, 16, 13, 13, 0.68)
	local afterVal = makeLabel(
		incomeRow,
		"IncomeAfter",
		"+$" .. formatRate(incomePreview.after) .. "/s",
		UDim2.new(0.5, 6, 0, 24),
		UDim2.new(0.5, -18, 0, 26),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		15,
		afterColor,
		Enum.TextXAlignment.Left
	)
	fitLabel(afterVal, 120, 26, 15, 12, 0.54)
	if not ready then
		local speedCost = makeLabel(
			incomeRow,
			"SpeedCost",
			string.format(FirstHelpLogic.RebirthPanel.SpeedCost, formatSpeed(need)),
			UDim2.fromOffset(12, 54),
			UDim2.new(1, -24, 0, 18),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			13,
			P.muted,
			Enum.TextXAlignment.Left
		)
		fitLabel(speedCost, 278, 18, 13, 12, 0.54)
	end

	-- 0.123.0 After Rebirth stage 4 (docs/AFTERREBIRTH_V123.md): the rebirth panel tells the
	-- truth about the reset. One red warning line with the live coin balance, comma grouped like
	-- the rest of the game. Shown in all three states (not ready, ready and after a rebirth); the
	-- gated loop at the end of this file keeps it live at most 10 times a second.
	local coinsResetRow = addRow(22, nil, true)
	local coinsReset = makeLabel(
		coinsResetRow,
		"CoinsReset",
		FirstHelpLogic.coinsResetText(st.coins),
		UDim2.fromOffset(12, 0),
		UDim2.new(1, -24, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		P.red,
		Enum.TextXAlignment.Left
	)
	fitLabel(coinsReset, 278, 18, 13, 12, 0.52)
	rebirthCoinsResetLabel = coinsReset
	rebirthCoinsResetShown = FirstHelpLogic.coinsResetValue(st.coins)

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
	for i, line in ipairs({ "Cards and ranks", "Units", "Treadmill level", "Packs opened", "Helper", "Rebirth count" }) do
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
	local confirmText = ready and ("Rebirth now (×" .. string.sub(nextMult, 3) .. ")") or ("NEEDS " .. need .. " SPEED")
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
			minLabelSize = 13,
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
	local ownText = curInfo and ("Your assistant: " .. curInfo.Name .. " (+" .. curInfo.Income .. "/s)")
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
	-- 0.120.0 Helper Stand truth: the buy point is the player's plot ring, not the hub.
	local where = addRow(26, nil, true)
	local whereLabel = makeLabel(
		where,
		"BuyPoint",
		FirstHelpLogic.Texts.HelperBuyPoint,
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY_BOLD,
		MIN_TEXT_SIZE,
		P.cyanSoft,
		Enum.TextXAlignment.Left
	)
	fitLabel(whereLabel, 294, 26, 13, 12, 0.52)
	local note = addRow(48, nil, true)
	local noteLabel = makeLabel(
		note,
		"Note",
		"You can own one assistant at a time. A higher tier replaces the old one: you pay only the difference. Assistants add coins every second.",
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
		-- 0.123.0 After Rebirth stage 5 (docs/AFTERREBIRTH_V123.md): one extra 18 px line under
		-- the payback line says helper coins do not grow with rebirths, so the row is 132 high.
		local rowH = 132
		local row = addRow(rowH)
		colorBar(row, rowH, accent[i] or P.cyan)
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
				.. " · Upgrade · $"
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
		-- 0.120.0 Helper Stand truth: payback from the live helper cost and added income.
		local paybackSeconds = GameLogic.helperPaybackSeconds(st, i)
		if paybackSeconds then
			local payback = makeLabel(
				row,
				"Payback",
				string.format(FirstHelpLogic.Texts.HelperPayback, formatPayback(paybackSeconds)),
				UDim2.fromOffset(12, 86),
				UDim2.new(1, -24, 0, 18),
				Vector2.new(0, 0),
				FONT_BODY,
				MIN_TEXT_SIZE,
				P.cyanSoft,
				Enum.TextXAlignment.Left
			)
			fitLabel(payback, 278, 18, 13, 12, 0.5)
		end
		-- 0.123.0 After Rebirth stage 5: the only helper panel copy change. Same body size 13.
		local flat = makeLabel(
			row,
			"HelperFlat",
			FirstHelpLogic.Texts.HelperNoRebirth,
			UDim2.fromOffset(12, 104),
			UDim2.new(1, -24, 0, 18),
			Vector2.new(0, 0),
			FONT_BODY,
			MIN_TEXT_SIZE,
			P.muted,
			Enum.TextXAlignment.Left
		)
		fitLabel(flat, 278, 18, 13, 12, 0.52)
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
				labelSize = 13,
				minLabelSize = 13,
				strokeThickness = 1.2,
				onClick = function()
					if i == curTier then
						toast("You already own " .. def.Name .. ".")
						sfx("ui_error")
					elseif i < curTier then
						toast("You already own a better assistant.")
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

-- ===== TRAILS panel: five movement ribbons, BUY or OWNED + EQUIP, live preview =====
local function trailRgb(hex)
	local c = TrailsLogic.rgb(hex)
	return Color3.fromRGB(c.r, c.g, c.b)
end

local function buildTrailsPanel()
	local st = state or {}
	local trails = TrailsLogic.sanitizeState(st.trails)
	local coins = tonumber(st.coins) or 0
	local intro = addRow(48, nil, true)
	local introLabel = makeLabel(
		intro,
		"TrailsNote",
		"One trail at a time. It shows while you sprint, slide, dodge or wall run. Slow mode hides trails.",
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.muted,
		Enum.TextXAlignment.Left
	)
	introLabel.TextWrapped = true
	fitLabel(introLabel, 296, 44, 12, 12, 0.5)
	for _, def in ipairs(TrailsLogic.Trails) do
		local view = TrailsLogic.rowView(trails, def.id, coins)
		local accent = trailRgb(def.colorHex)
		local row = addRow(112)
		colorBar(row, 112, accent)
		local preview =
			glassCard(row, "TrailPreview", UDim2.fromOffset(14, 14), UDim2.fromOffset(84, 72), Vector2.new(0, 0), {
				radius = 8,
				color = P.bgInner,
				transparency = 0,
				stroke = accent,
				strokeTransparency = 0.35,
				strokeThickness = 1,
			})
		preview.ClipsDescendants = true
		local glow = Instance.new("Frame")
		glow.Name = "Glow"
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.new(0.9, 0, 0, def.previewThickness + 12)
		glow.BackgroundColor3 = accent
		glow.BackgroundTransparency = 0.84
		glow.BorderSizePixel = 0
		glow.Parent = preview
		addCorner(glow, 100)
		local ribbon = Instance.new("Frame")
		ribbon.Name = "Ribbon"
		ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
		ribbon.Position = UDim2.fromScale(0.5, 0.5)
		ribbon.Size = UDim2.new(0.82, 0, 0, def.previewThickness)
		ribbon.BackgroundColor3 = accent
		ribbon.BackgroundTransparency = 0.06
		ribbon.BorderSizePixel = 0
		ribbon.Parent = preview
		addCorner(ribbon, 100)
		addGradient(ribbon, trailRgb(def.coreHex), trailRgb(def.fadeHex), 0)
		for i = 1, 2 do
			local streak = Instance.new("Frame")
			streak.Name = "Streak" .. i
			streak.AnchorPoint = Vector2.new(0, 0.5)
			streak.Position = UDim2.new(-0.35, 0, 0.3 + (i - 1) * 0.4, 0)
			streak.Size = UDim2.new(0.36, 0, 0, 2)
			streak.BackgroundColor3 = trailRgb(def.coreHex)
			streak.BackgroundTransparency = 0.12
			streak.BorderSizePixel = 0
			streak.Parent = preview
			addCorner(streak, 100)
			-- Live preview tween; SLOW MODE keeps the ribbon still.
			if not slowMode then
				local tw = TweenService:Create(
					streak,
					TweenInfo.new(1.15 + i * 0.25, Enum.EasingStyle.Linear),
					{ Position = UDim2.new(1.15, 0, 0.3 + (i - 1) * 0.4, 0) }
				)
				tw.RepeatCount = -1
				tw:Play()
				table.insert(trailPreviewTweens, tw)
			end
		end
		local name = makeLabel(
			row,
			"Name",
			def.name,
			UDim2.fromOffset(108, 1),
			UDim2.new(1, -218, 0, 33),
			Vector2.new(0, 0),
			FONT_HEADING,
			12,
			WHITE,
			Enum.TextXAlignment.Left
		)
		name.TextWrapped = true
		fitLabel(name, 130, 33, 12, 9, 0.68)
		local tier = makeLabel(
			row,
			"Tier",
			string.upper(def.tier),
			UDim2.fromOffset(108, 34),
			UDim2.new(1, -218, 0, 16),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			MIN_TEXT_SIZE,
			accent,
			Enum.TextXAlignment.Left
		)
		fitLabel(tier, 130, 16, 12, 12, 0.52)
		local price = makeLabel(
			row,
			"Price",
			if view.owned then "OWNED" else ("PRICE $" .. commaNumber(def.price)),
			UDim2.fromOffset(108, 50),
			UDim2.new(1, -218, 0, 16),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			MIN_TEXT_SIZE,
			if view.owned then P.green else P.text,
			Enum.TextXAlignment.Left
		)
		fitLabel(price, 130, 16, 12, 12, 0.52)
		local blurb = makeLabel(
			row,
			"Blurb",
			def.blurb,
			UDim2.fromOffset(108, 66),
			UDim2.new(1, -218, 0, 34),
			Vector2.new(0, 0),
			FONT_BODY,
			MIN_TEXT_SIZE,
			P.muted,
			Enum.TextXAlignment.Left
		)
		blurb.TextWrapped = true
		fitLabel(blurb, 130, 34, 12, 9, 0.5)

		local topText, topStyle, topEnabled
		if view.owned then
			topText, topStyle, topEnabled = "OWNED", "tab", false
		else
			topText, topStyle, topEnabled = "BUY $" .. commaNumber(def.price), "primary", view.affordable
		end
		newButton(
			row,
			"BuyTrail_" .. def.id,
			topText,
			UDim2.new(1, -8, 0, 12),
			UDim2.fromOffset(96, panelTouch(40)),
			Vector2.new(1, 0),
			{
				style = topStyle,
				enabled = topEnabled,
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				fontFace = FONT_BODY_BOLD,
				charWidth = 0.52,
				strokeThickness = 1.1,
				onClick = function()
					if view.owned then
						toast("You already own " .. def.name .. ".")
						sfx("ui_error")
					elseif not view.affordable then
						toast("Needs $" .. commaNumber(def.price) .. " coins.")
						sfx("ui_error")
					else
						trailActionFlow("buy", def.id)
					end
				end,
			}
		)
		newButton(
			row,
			"EquipTrail_" .. def.id,
			if view.equipped then "EQUIPPED" else "EQUIP",
			UDim2.new(1, -8, 0, 62),
			UDim2.fromOffset(96, panelTouch(40)),
			Vector2.new(1, 0),
			{
				style = if view.equipped then "primary" else "secondary",
				enabled = view.owned and not view.equipped,
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				fontFace = FONT_BODY_BOLD,
				charWidth = 0.52,
				strokeThickness = 1.1,
				onClick = function()
					if not view.owned then
						toast("Buy this trail first.")
						sfx("ui_error")
					elseif view.equipped then
						toast(def.name .. " is already equipped.")
						sfx("ui_error")
					else
						trailActionFlow("equip", def.id)
					end
				end,
			}
		)
	end
end

-- ===== SUMMON panel: three guardian-distraction summons, BUY or OWNED + CALL + timer =====
local SUMMON_ICONS = {
	merc = { glyph = "🛡", tag = "SHIELD" },
	gosu = { glyph = "✦", tag = "STAFF" },
	breaker = { glyph = "⚔", tag = "BLADE" },
}

local function summonRgb(hex)
	local c = SummonsLogic.rgb(hex)
	return Color3.fromRGB(c.r, c.g, c.b)
end

local function buildSummonsPanel()
	local st = state or {}
	local summonState = st.summons or SummonsLogic.defaultState()
	local coins = tonumber(st.coins) or 0
	local now = workspace:GetServerTimeNow()
	local intro = addRow(48, nil, true)
	local introLabel = makeLabel(
		intro,
		"SummonsNote",
		"One summon at a time. It calls a guardian for 20s and works while you steal. Slow mode keeps the model and caps its effects.",
		UDim2.fromOffset(4, 0),
		UDim2.new(1, -8, 1, 0),
		Vector2.new(0, 0),
		FONT_BODY,
		MIN_TEXT_SIZE,
		P.muted,
		Enum.TextXAlignment.Left
	)
	introLabel.TextWrapped = true
	fitLabel(introLabel, 296, 44, 12, 12, 0.5)
	local rows = {}
	for _, def in ipairs(SummonsLogic.Summons) do
		local view = SummonsLogic.rowView(summonState, def.id, coins, now)
		local accent = summonRgb(def.colorHex)
		local icon = SUMMON_ICONS[def.id] or { glyph = "✦", tag = "SUMMON" }
		local row = addRow(112)
		colorBar(row, 112, accent)
		local preview =
			glassCard(row, "SummonPreview", UDim2.fromOffset(14, 14), UDim2.fromOffset(84, 72), Vector2.new(0, 0), {
				radius = 8,
				color = P.bgInner,
				transparency = 0,
				stroke = accent,
				strokeTransparency = 0.35,
				strokeThickness = 1,
			})
		preview.ClipsDescendants = true
		local glow = Instance.new("Frame")
		glow.Name = "Glow"
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.new(0.9, 0, 0, 40)
		glow.BackgroundColor3 = accent
		glow.BackgroundTransparency = 0.84
		glow.BorderSizePixel = 0
		glow.Parent = preview
		addCorner(glow, 100)
		local glyph = makeLabel(
			preview,
			"Glyph",
			icon.glyph,
			UDim2.fromScale(0.5, 0.42),
			UDim2.fromOffset(44, 40),
			Vector2.new(0.5, 0.5),
			FONT_BODY,
			30,
			WHITE
		)
		fitLabel(glyph, 44, 40, 30, 18, 0.9)
		local tag = makeLabel(
			preview,
			"Tag",
			icon.tag,
			UDim2.new(0, 2, 1, -22),
			UDim2.new(1, -4, 0, 16),
			Vector2.new(0, 0),
			FONT_HEADING,
			MIN_TEXT_SIZE,
			accent
		)
		fitLabel(tag, 80, 16, 12, 9, 0.68)
		local name = makeLabel(
			row,
			"Name",
			def.name,
			UDim2.fromOffset(108, 1),
			UDim2.new(1, -218, 0, 33),
			Vector2.new(0, 0),
			FONT_HEADING,
			12,
			WHITE,
			Enum.TextXAlignment.Left
		)
		name.TextWrapped = true
		fitLabel(name, 130, 33, 12, 9, 0.68)
		local tier = makeLabel(
			row,
			"Tier",
			string.upper(def.tier),
			UDim2.fromOffset(108, 34),
			UDim2.new(1, -218, 0, 16),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			MIN_TEXT_SIZE,
			accent,
			Enum.TextXAlignment.Left
		)
		fitLabel(tier, 130, 16, 12, 12, 0.52)
		local price = makeLabel(
			row,
			"Price",
			if view.owned then "OWNED" else ("PRICE $" .. commaNumber(def.price)),
			UDim2.fromOffset(108, 50),
			UDim2.new(1, -218, 0, 16),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			MIN_TEXT_SIZE,
			if view.owned then P.green else P.text,
			Enum.TextXAlignment.Left
		)
		fitLabel(price, 130, 16, 12, 12, 0.52)
		local blurb = makeLabel(
			row,
			"Blurb",
			def.blurb,
			UDim2.fromOffset(108, 66),
			UDim2.new(1, -218, 0, 34),
			Vector2.new(0, 0),
			FONT_BODY,
			MIN_TEXT_SIZE,
			P.muted,
			Enum.TextXAlignment.Left
		)
		blurb.TextWrapped = true
		fitLabel(blurb, 130, 34, 12, 9, 0.5)

		local topText, topStyle, topEnabled
		if view.owned then
			topText, topStyle, topEnabled = "OWNED", "tab", false
		else
			topText, topStyle, topEnabled = "BUY $" .. commaNumber(def.price), "primary", view.affordable
		end
		newButton(
			row,
			"BuySummon_" .. def.id,
			topText,
			UDim2.new(1, -8, 0, 12),
			UDim2.fromOffset(96, panelTouch(40)),
			Vector2.new(1, 0),
			{
				style = topStyle,
				enabled = topEnabled,
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				fontFace = FONT_BODY_BOLD,
				charWidth = 0.52,
				strokeThickness = 1.1,
				onClick = function()
					if view.owned then
						toast("You already own " .. def.name .. ".")
						sfx("ui_error")
					elseif not view.affordable then
						toast("Needs $" .. commaNumber(def.price) .. " coins.")
						sfx("ui_error")
					else
						summonActionFlow("buy", def.id)
					end
				end,
			}
		)
		local callText = if view.callable or not view.owned then "CALL" else view.statusText
		local callButton = newButton(
			row,
			"CallSummon_" .. def.id,
			callText,
			UDim2.new(1, -8, 0, 62),
			UDim2.fromOffset(96, panelTouch(40)),
			Vector2.new(1, 0),
			{
				style = if view.callable then "primary" else "secondary",
				enabled = view.callable,
				radius = 8,
				labelSize = 13,
				minLabelSize = 13,
				fontFace = FONT_BODY_BOLD,
				charWidth = 0.52,
				strokeThickness = 1.1,
				onClick = function()
					local stNow = state or {}
					local live = SummonsLogic.rowView(
						stNow.summons,
						def.id,
						tonumber(stNow.coins) or 0,
						workspace:GetServerTimeNow()
					)
					if not live.owned then
						toast("Buy this summon first.")
						sfx("ui_error")
					elseif not live.callable then
						toast(live.statusText == "READY" and "Summon is not ready." or live.statusText)
						sfx("ui_error")
					else
						summonActionFlow("call", def.id)
					end
				end,
			}
		)
		table.insert(rows, { def = def, callButton = callButton })
	end

	-- One small timer loop for the open panel: updates the cooldown/active text (for example
	-- "ACTIVE 17s" or "READY IN 42s") and the CALL state without rebuilding the panel.
	local function refreshSummonTimers()
		local stNow = state or {}
		local liveState = stNow.summons or SummonsLogic.defaultState()
		local liveCoins = tonumber(stNow.coins) or 0
		local t = workspace:GetServerTimeNow()
		for _, entry in ipairs(rows) do
			local live = SummonsLogic.rowView(liveState, entry.def.id, liveCoins, t)
			local text = if live.callable or not live.owned then "CALL" else live.statusText
			if entry.callButton.Label.Text ~= text then
				entry.callButton.Label.Text = text
				fitLabel(entry.callButton.Label, 80, 28, 12, 12, 0.52)
			end
			if entry.callButton:GetAttribute("Enabled") ~= live.callable then
				applyButtonStyle(entry.callButton, if live.callable then "primary" else "secondary", live.callable)
			end
		end
	end
	refreshSummonTimers()
	-- Light 10 Hz timer while this panel is open; no extra per-frame hook. A rebuild or panel
	-- close bumps the token, so the old task exits on its next wake.
	summonTickToken += 1
	local token = summonTickToken
	task.spawn(function()
		while token == summonTickToken and overlay.Visible and panelKind == "summons" do
			task.wait(0.1)
			if token == summonTickToken and overlay.Visible and panelKind == "summons" then
				refreshSummonTimers()
			end
		end
	end)
end

local UPGRADE_ICONS = { Treadmill = "⚡", Grip = "✊", Luck = "🍀", Shelf = "📚" }

local function buildUpgradesPanel()
	local st = state or {}
	addSpeedTabs("upgrades")
	local summary = addRow(54)
	-- 0.119.0 stage 3: the income tile is wider so "Crew income" fits on a 320-wide phone.
	statTile(
		summary,
		"StatCoins",
		UDim2.new(0, 0, 0, 0),
		UDim2.new(0.26, 0, 1, 0),
		"COINS",
		formatMoney(st.coins or 0),
		WHITE
	)
	statTile(
		summary,
		"StatIncome",
		UDim2.new(0.26, 3, 0, 0),
		UDim2.new(0.44, -6, 1, 0),
		FirstHelpLogic.BuyPanel.CrewIncomeLabel,
		"+$" .. formatRate(st.incomePerSecond or 0) .. "/s",
		P.green
	)
	statTile(
		summary,
		"StatSpeed",
		UDim2.new(0.74, 6, 0, 0),
		UDim2.new(0.26, -6, 1, 0),
		"SPEED",
		formatSpeed(st.speed or 0),
		P.cyanSoft
	)

	for _, name in ipairs(GameConfig.UpgradeOrder) do
		local def = GameConfig.Upgrades[name]
		local level = GameLogic.upgradeLevel(st, name)
		local maxLevel = GameLogic.upgradeMaxLevel(name)
		local rowH = if name == "Shelf" then 116 else 98
		local row = addRow(rowH)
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
				.. " Speed/s while training on your treadmill"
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
		-- 0.119.0 stage 3: one short shelf hint line with the live percentage, one line at 320 wide.
		if name == "Shelf" then
			local shelfHint = makeLabel(
				row,
				"ShelfHint",
				FirstHelpLogic.shelfHint(),
				UDim2.fromOffset(12, 92),
				UDim2.new(1, -24, 0, 16),
				Vector2.new(0, 0),
				FONT_BODY,
				10,
				P.muted,
				Enum.TextXAlignment.Left
			)
			fitLabel(shelfHint, 278, 16, 10, 8, 0.5)
		end
		local maxed = level >= maxLevel
		local cost = GameLogic.upgradeCost(name, level)
		local canAfford = (not maxed) and (st.coins or 0) >= cost
		-- V81 art: a maxed row is selected, a row you cannot afford yet is locked (with a lock icon).
		if ARTW.wire then
			local rowArt = if maxed then ARTW.wire.Row.selected else (if not canAfford then ARTW.wire.Row.locked else ARTW.wire.Row.normal)
			if ARTW.glass(row, rowArt) and rowArt == ARTW.wire.Row.locked then
				ARTW.icon(row, "lock", UDim2.new(1, -128, 0.5, 0), UDim2.fromOffset(16, 16), P.muted, 3)
			end
		end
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
				labelSize = 13,
				minLabelSize = 13,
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
		art = ARTW.wire and ARTW.wire.Bars.track or nil,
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
		-- V81 art: bar_fill 9-slice (vector gradient stays as fallback).
		if ARTW.wire then
			ARTW.glass(fill, ARTW.wire.Bars.fill)
		end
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
		"Your speed",
		formatSpeed(st.speed or 0),
		P.cyanSoft
	)
	local nextLine
	if nextCost then
		nextLine = "Next level · $"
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
	local treadBtnH = panelTouch(46)
	if nextCost then
		local canAfford = (st.coins or 0) >= nextCost
		newButton(
			hero,
			"BuyTreadmillLevel",
			"Upgrade treadmill · $" .. commaNumber(nextCost) .. "  +" .. nextGain .. " SPEED",
			UDim2.fromOffset(14, 168),
			UDim2.new(1, -28, 0, treadBtnH),
			Vector2.new(0, 0),
			{
				style = "primary",
				enabled = canAfford,
				radius = 12,
				labelSize = 13,
				minLabelSize = 13,
				fontFace = FONT_BODY_BOLD,
				charWidth = 0.52,
				onClick = function()
					buyTreadmillFlow()
				end,
			}
		)
	else
		newButton(
			hero,
			"BuyTreadmillLevel",
			"Treadmill max level",
			UDim2.fromOffset(14, 168),
			UDim2.new(1, -28, 0, treadBtnH),
			Vector2.new(0, 0),
			{
				style = "tab",
				enabled = false,
				radius = 12,
				labelSize = 13,
				minLabelSize = 13,
				onClick = function()
					buyTreadmillFlow()
				end,
			}
		)
	end
	local info1 = addRow(46, nil, true)
	local infoLineText = if (tonumber(st.speed) or 0) <= 0
		then FirstHelpLogic.Texts.ZeroSpeed
		else "Every plot has a treadmill at the entrance. Stand on your deck and fill the train bar to add Speed."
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
		then "Hold Train on your treadmill to train."
		else ("Hold " .. GameConfig.Treadmill.Key .. " on your treadmill to train.")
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
	local openH = panelTouch(46)
	local brow = addRow(openH + 8, nil, true)
	newButton(
		brow,
		"OpenBoard",
		"Open upgrade board",
		UDim2.fromOffset(0, 4),
		UDim2.new(1, 0, 0, openH),
		Vector2.new(0, 0),
		{
			style = "secondary",
			icon = "",
			artIcon = "chevron",
			radius = 12,
			labelSize = 13,
			minLabelSize = 13,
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
		UDim2.fromOffset(132, panelTouch(42)),
		Vector2.new(1, 0.5),
		{
			style = muted and "danger" or "primary",
			labelSize = 13,
			minLabelSize = 13,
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
		local rowIcon = ({ Music = "music", Effects = "effects", Ambience = "ambience" })[caption]
		if rowIcon then
			ARTW.icon(row, rowIcon, UDim2.new(1, -18, 0, 16), UDim2.fromOffset(20, 20), P.cyanSoft, 2)
		end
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
				art = ARTW.wire and ARTW.wire.Bars.track or nil,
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
			-- V81 art: bar_fill 9-slice.
			if ARTW.wire then
				ARTW.glass(barFill, ARTW.wire.Bars.fill)
			end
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
			minLabelSize = 13,
			onClick = function()
				onChange(math.floor(math.max(0, value - 0.1) * 10 + 0.5) / 10)
			end,
		})
		newButton(row, name .. "Up", "+", UDim2.new(1, -10, 0, 39), UDim2.fromOffset(44, 44), Vector2.new(1, 0), {
			style = "secondary",
			radius = 12,
			labelSize = 18,
			minLabelSize = 13,
			onClick = function()
				onChange(math.floor(math.min(1, value + 0.1) * 10 + 0.5) / 10)
			end,
		})
		return row
	end
	addBalanceRow("Music", "MusicSlider", musicBal, function(v)
		changeAudioSettings(muted, v, effectsBal, ambienceBal)
	end)
	addBalanceRow("Effects", "EffectsSlider", effectsBal, function(v)
		changeAudioSettings(muted, musicBal, v, ambienceBal)
	end)
	addBalanceRow("Ambience", "AmbienceSlider", ambienceBal, function(v)
		changeAudioSettings(muted, musicBal, effectsBal, v)
	end)

	sectionRow("Performance", P.cyanSoft, 24)
	local slowRowPanel = addRow(70)
	local slowSettingLabel = makeLabel(
		slowRowPanel,
		"SlowModeSettingLabel",
		"Slow mode · Less graphics, same speed.",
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
			artKind = "toggle",
			artOn = slowMode,
			artFixed = Vector2.new(48, 28),
			labelSize = 13,
			minLabelSize = 13,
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
		"FPS meter · Show frame rate and mode.",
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
			artKind = "toggle",
			artOn = fpsMeterOn,
			artFixed = Vector2.new(48, 28),
			labelSize = 13,
			minLabelSize = 13,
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

	local note = addRow(84, "well", true)
	ARTW.icon(note, "info", UDim2.new(1, -18, 0, 16), UDim2.fromOffset(16, 16), P.muted, 2)
	local noteLabel = makeLabel(
		note,
		"SettingsNote",
		"Settings save to your account. Music is calm in the base and on plots; each zone lane has its own loop.",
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
			labelSize = 13,
			minLabelSize = 13,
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
		"Version",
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
		art = ARTW.wire and ARTW.wire.Frame.panel or nil,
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
	MIN_TEXT_SIZE,
	WHITE,
	Enum.TextXAlignment.Center,
	17
)
-- V82 art: chip 9-slice + check icon in front of the banner text (empty while the ids are 0).
local dailyBannerTextW = 284
do
	local tile = glassCard(dailyBanner, "DailyBannerTile", UDim2.fromOffset(8, 7), UDim2.fromOffset(24, 24), Vector2.new(0, 0), {
		radius = 8,
		color = P.bgInner,
		transparency = 0.1,
		stroke = P.green,
		strokeTransparency = 0.5,
		strokeThickness = 1,
		ticks = false,
		scanlines = false,
	})
	tile.ZIndex = 17
	if ARTW.wire and ARTW.tile(tile, "check", P.green) then
		local ico = tile:FindFirstChild("ArtIcon")
		if ico then
			ico.ZIndex = 19
		end
		dailyBannerLabel.Position = UDim2.fromOffset(38, 4)
		dailyBannerLabel.Size = UDim2.new(1, -46, 1, -8)
		dailyBannerTextW = 254
	end
end
local dailyBannerToken = 0
showDailyBanner = function(text)
	dailyBannerToken += 1
	local myToken = dailyBannerToken
	dailyBannerLabel.Text = text
	fitLabel(dailyBannerLabel, dailyBannerTextW, 30, MIN_TEXT_SIZE, 12, 0.68)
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

-- Small screens: the 44 px CONTINUE button is taller in design pixels, so grow the card
-- and keep the line box clear of the button (same box split as the DAILY progress and CLAIM fix).
local comebackBtnH = math.ceil(GuiLayout.touchTargetSize(44, hudScale))
local comebackCardH = math.max(178, 74 + 42 + 8 + comebackBtnH + 12)
local comebackCard =
	glassCard(root, "ComebackCard", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(320, comebackCardH), Vector2.new(0.5, 0.5), {
		art = ARTW.wire and ARTW.wire.Frame.panel or nil,
		radius = 10,
		stroke = P.cyan,
		strokeTransparency = 0.1,
		ticks = true,
	})
comebackCard.Visible = false
comebackCard.ZIndex = 18
-- V82 art: chip 9-slice + star icon beside the welcome-back title.
do
	local tile = glassCard(comebackCard, "ComebackTile", UDim2.fromOffset(16, 10), UDim2.fromOffset(28, 28), Vector2.new(0, 0), {
		radius = 8,
		color = P.bgInner,
		transparency = 0.1,
		stroke = P.cyan,
		strokeTransparency = 0.5,
		strokeThickness = 1,
		ticks = false,
		scanlines = false,
	})
	tile.ZIndex = 19
	if ARTW.wire and ARTW.tile(tile, "star", P.cyanSoft) then
		local title = comebackCard:FindFirstChild("ComebackTitle")
		if title then
			title.Position = UDim2.fromOffset(52, 12)
			title.Size = UDim2.new(1, -68, 0, 24)
		end
	end
end
makeLabel(
	comebackCard,
	"ComebackTitle",
	"Welcome back",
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
newButton(
	comebackCard,
	"ComebackButton",
	"Continue",
	UDim2.new(1, -16, 1, -12),
	UDim2.fromOffset(150, comebackBtnH),
	Vector2.new(1, 1),
	{
		style = "primary",
		radius = 10,
		labelSize = 13,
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

-- Quiet returning-player card (v55): screen-space child of the Hud ScreenGui, not the scaled root.
local returnShown = false
local returnCard = glassCard(
	hud,
	"ReturnCard",
	UDim2.fromOffset(0, 0),
	UDim2.fromOffset(ReturnLogic.CardWidth, ReturnLogic.CardHeight),
	Vector2.new(0, 0),
	{
		art = ARTW.wire and ARTW.wire.Frame.panel or nil,
		radius = 10,
		stroke = P.cyan,
		strokeTransparency = 0.1,
		ticks = true,
	}
)
returnCard.Visible = false
returnCard.ZIndex = 30
local returnTitle = makeLabel(
	returnCard,
	"ReturnTitle",
	ReturnLogic.Title,
	UDim2.fromOffset(16, 12),
	UDim2.new(1, -32, 0, 20),
	Vector2.new(0, 0),
	FONT_HEADING,
	14,
	P.cyanSoft,
	Enum.TextXAlignment.Left,
	31
)
local returnOwned = makeLabel(
	returnCard,
	"ReturnOwned",
	"",
	UDim2.fromOffset(16, 36),
	UDim2.new(1, -32, 0, 18),
	Vector2.new(0, 0),
	FONT_BODY,
	12,
	WHITE,
	Enum.TextXAlignment.Left,
	31
)
local returnNext = makeLabel(
	returnCard,
	"ReturnNext",
	"",
	UDim2.fromOffset(16, 58),
	UDim2.new(1, -32, 0, 46),
	Vector2.new(0, 0),
	FONT_BODY,
	12,
	P.green,
	Enum.TextXAlignment.Left,
	31
)
returnNext.TextWrapped = true
returnNext.TextYAlignment = Enum.TextYAlignment.Top
newButton(
	returnCard,
	"ReturnButton",
	ReturnLogic.DismissLabel,
	UDim2.new(1, -14, 1, -12),
	UDim2.fromOffset(116, 44),
	Vector2.new(1, 1),
	{
		style = "primary",
		radius = 10,
		labelSize = 13,
		onClick = function()
			returnCard.Visible = false
			sfx("ui_click")
		end,
	}
)

-- V82 art: chip 9-slice + star icon beside the return card title.
do
	local tile = glassCard(returnCard, "ReturnTile", UDim2.fromOffset(16, 10), UDim2.fromOffset(24, 24), Vector2.new(0, 0), {
		radius = 8,
		color = P.bgInner,
		transparency = 0.1,
		stroke = P.cyan,
		strokeTransparency = 0.5,
		strokeThickness = 1,
		ticks = false,
		scanlines = false,
	})
	tile.ZIndex = 31
	if ARTW.wire and ARTW.tile(tile, "star", P.cyanSoft) then
		returnTitle.Position = UDim2.fromOffset(48, 12)
		returnTitle.Size = UDim2.new(1, -64, 0, 20)
	end
end

maybeShowReturn = function(st)
	if returnShown or st == nil then
		return
	end
	-- Never stack with the daily welcome-back gift card.
	if st.dailyComeback ~= nil or comebackShown then
		return
	end
	local hook = st.returnHook
	if type(hook) ~= "table" then
		return
	end
	if type(hook.title) ~= "string" or type(hook.ownedLine) ~= "string" or type(hook.nextLine) ~= "string" then
		return
	end
	returnShown = true
	returnTitle.Text = hook.title
	returnOwned.Text = hook.ownedLine
	returnNext.Text = hook.nextLine
	returnCard.Visible = true
	popButton(returnCard)
end

updateDailyPanel = function(st)
	local refs = dailyPanelRefs
	if not refs then
		return
	end
	local view = dailyViewFor(st)
	refs.streakValue.Text = tostring(view.streak) .. (if view.streak == 1 then " DAY" else " DAYS")
	if view.nextBonus == 0 then
		refs.nextBonus.Text = "7-day bonus earned. Your streak keeps counting."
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
		-- V82 art: coin pop (chip + coin icon + "+$N") over the cash chip; popLabel stays for id 0.
		if not ARTW.coinPop(cashChip, "+$" .. commaNumber(payout)) then
			popLabel(cashValue, 1.15)
		end
		if bonus > 0 then
			showDailyBanner(tostring(result.streak) .. "-DAY STREAK  +$" .. commaNumber(payout))
		else
			showDailyBanner("Daily goal claimed · +$" .. commaNumber(payout))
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
		"Daily streak",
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
	local btnH = panelTouch(44)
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
			UDim2.new(1, -12, 0, 6),
			UDim2.fromOffset(106, 18),
			Vector2.new(0, 0),
			FONT_BODY,
			12,
			P.cyanSoft,
			Enum.TextXAlignment.Right
		)
		local bar =
			glassCard(row, "GoalBar_" .. i, UDim2.fromOffset(16, 30), UDim2.new(1, -140, 0, 8), Vector2.new(0, 0), {
				art = ARTW.wire and ARTW.wire.Bars.track or nil,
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
		-- V81 art: bar_fill 9-slice.
		if ARTW.wire then
			ARTW.glass(fill, ARTW.wire.Bars.fill)
		end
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
			UDim2.new(1, -12, 1, -10),
			UDim2.fromOffset(106, btnH),
			Vector2.new(1, 1),
			{
				style = "secondary",
				icon = "",
				artIcon = "check",
				radius = 10,
				labelSize = 13,
				minLabelSize = 13,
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
		"New goals every day",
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
	pack = "Pack info",
	shop = "Shop",
	index = "Card list",
	units = "Units",
	inv = "Bag",
	rebirth = "Rebirth",
	helpers = "Studio assistants",
	treadmill = "Treadmill",
	upgrades = "Upgrades",
	settings = "Settings",
	daily = "Daily goals",
	leaderboard = "Leaderboard",
	trails = "Trails",
	summons = "Summon",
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
	panelTitle.Text = panelTitles[kind] or "Info"
	ARTW.syncPanel(ARTW.panelArtTile, kind)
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
	elseif kind == "leaderboard" then
		buildLeaderboardPanel()
	elseif kind == "trails" then
		buildTrailsPanel()
	elseif kind == "summons" then
		buildSummonsPanel()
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
-- V82 art: panel_frame 9-slice on the result pop-up.
ARTW.glass(resPanel, ARTW.wire and ARTW.wire.Frame.panel)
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
-- V82 art: panel_header 9-slice on the result header band.
ARTW.glass(resHeader, ARTW.wire and ARTW.wire.Frame.header)
local resHeaderLine = Instance.new("Frame")
resHeaderLine.Name = "HeaderLine"
resHeaderLine.Size = UDim2.new(1, 0, 0, 2)
resHeaderLine.Position = UDim2.new(0, 0, 1, -2)
resHeaderLine.BackgroundColor3 = CARD_FILL
resHeaderLine.BorderSizePixel = 0
resHeaderLine.ZIndex = 3
resHeaderLine.Parent = resHeader
addGradient(resHeaderLine, L.headerLineTop, L.headerLineBottom, 0)
-- V82 art: accent_bar 9-slice on the result header rule.
if ARTW.wire then
	ARTW.glass(resHeaderLine, ARTW.wire.Frame.accent)
end

-- V82 art: chip 9-slice + pack icon in the result header (stays empty while the ids are 0).
local resTile = glassCard(resPanel, "ResTile", UDim2.fromOffset(12, 12), UDim2.fromOffset(32, 32), Vector2.new(0, 0), {
	radius = 8,
	color = P.bgInner,
	transparency = 0.1,
	stroke = P.cyan,
	strokeTransparency = 0.5,
	strokeThickness = 1,
	ticks = false,
	scanlines = false,
})
resTile.ZIndex = 3
local resTileOn = ARTW.wire ~= nil and ARTW.tile(resTile, "pack", P.cyanSoft) ~= nil
local resTileInset = if resTileOn then 36 else 0
local resTitle = makeLabel(
	resPanel,
	"ResTitle",
	"Pack opened",
	UDim2.fromOffset(16 + resTileInset, 7),
	UDim2.new(1, -32 - resTileInset, 0, 24),
	Vector2.new(0, 0),
	FONT_HEADING,
	MIN_TEXT_SIZE,
	WHITE,
	Enum.TextXAlignment.Left,
	3
)
fitLabel(resTitle, 280 - resTileInset, 24, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.68)
local resSub = makeLabel(
	resPanel,
	"ResSub",
	"",
	UDim2.fromOffset(16 + resTileInset, 33),
	UDim2.new(1, -32 - resTileInset, 0, 18),
	Vector2.new(0, 0),
	FONT_BODY,
	MIN_TEXT_SIZE,
	P.cyanSoft,
	Enum.TextXAlignment.Left,
	3
)
fitLabel(resSub, GuiTheme.resultSummaryWidth(resW, resTileInset), 18, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.52)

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

local resCloseH = panelTouch(42)
local function closeResultPanel()
	resOverlay.Visible = false
	sfx("ui_close")
	-- First Minute pass (0.108.0): the server starts the 4 s first free pack hatch on close.
	PackPanelClosed:FireServer()
end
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
		labelSize = 13,
		minLabelSize = 13,
		onClick = closeResultPanel,
	}
)
resClose.ZIndex = 4
-- 0.117.0 First 30 seconds stage 4: first pack shows HATCH UNIT so the player knows the cards
-- become a unit. Later packs keep the plain OK button.
local resHatchUnit = newButton(
	resPanel,
	"HatchUnitButton",
	FirstHelpLogic.HatchPanel.HatchUnit,
	UDim2.new(0.5, 0, 1, -10),
	UDim2.fromOffset(180, resCloseH),
	Vector2.new(0.5, 1),
	{
		style = "primary",
		radius = 12,
		labelSize = 14,
		minLabelSize = 13,
		onClick = closeResultPanel,
	}
)
resHatchUnit.Visible = false
resHatchUnit.ZIndex = 4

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
	-- 0.63.0: the grid is laid out in raw screen px, while resW is the design width.
	local rawW = resPanel.AbsoluteSize.X
	local cols = GuiTheme.resultColumns(rawW)
	local cellW = GuiTheme.resultCellWidth(rawW, cols)
	resLayout.CellSize = UDim2.fromOffset(cellW, 96)
	resLayout.CellPadding = UDim2.fromOffset(8, 8)
	-- 0.117.0 First 30 seconds stage 4: display sort only (rarest first). The rolled cards and
	-- their drop rates are unchanged; the first sorted card is the BEST card.
	local sortedCards = FirstHelpLogic.sortHatchCards(result.cards)
	local isFirstPack = result.isFirstPack == true
	resTitle.Text = string.upper(result.packName) .. " OPENED"
	fitLabel(resTitle, resW - 40 - resTileInset, 24, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.68)
	resSub.Text = FirstHelpLogic.hatchSummary(sortedCards)
	fitLabel(
		resSub,
		GuiTheme.resultSummaryWidth(rawW, resTileInset),
		GuiTheme.Results.SummaryHeight,
		GuiTheme.Results.SummaryTextSize,
		MIN_TEXT_SIZE,
		0.52
	)
	resHatchUnit.Visible = isFirstPack
	resClose.Visible = not isFirstPack
	for i, card in ipairs(sortedCards) do
		local rarityColor = RARITY_COLORS[card.rarity] or P.cyan
		local isBest = i == 1
		local tile = glassCard(
			resGrid,
			"Card_" .. card.id,
			UDim2.fromOffset(0, 0),
			UDim2.fromOffset(cellW, 78),
			Vector2.new(0, 0),
			{
				art = ARTW.wire and ARTW.wire.Row.normal or nil,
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
		-- V82 art: accent_bar 9-slice tinted with the rarity colour (vector bar stays while the id is 0).
		if ARTW.wire then
			local barArt = ARTW.glass(bar, ARTW.wire.Frame.accent)
			if barArt then
				barArt.ImageColor3 = rarityColor
			end
		end
		local bestTagW = GuiTheme.Results.BestTagWidth
		local titleRight = 24 + (if isBest then bestTagW + 6 else 0)
		local title = makeLabel(
			tile,
			"Title",
			card.name,
			UDim2.fromOffset(16, 7),
			UDim2.new(1, -titleRight, 0, 40),
			Vector2.new(0, 0),
			FONT_BODY_BOLD,
			12,
			WHITE,
			Enum.TextXAlignment.Left
		)
		title.TextWrapped = true
		local titleBoxW = cellW - titleRight - 6
		fitLabel(title, titleBoxW, 38, 12, 12, 0.52)
		if isBest then
			local tagH = GuiTheme.Results.BestTagHeight
			local tag = glassCard(
				tile,
				"BestTag",
				UDim2.new(1, -6, 0, 6),
				UDim2.fromOffset(bestTagW, tagH),
				Vector2.new(1, 0),
				{
					radius = 4,
					color = P.gold,
					top = P.gold,
					bottom = P.gold,
					transparency = 0,
					stroke = rarityColor,
					strokeTransparency = 0.05,
					strokeThickness = 1,
					ticks = false,
					scanlines = false,
				}
			)
			tag.ZIndex = 5
			local tagLabel = makeLabel(
				tag,
				"Label",
				FirstHelpLogic.HatchPanel.BestTag,
				UDim2.fromScale(0.5, 0.5),
				UDim2.fromScale(0.9, 0.8),
				Vector2.new(0.5, 0.5),
				FONT_HEADING,
				MIN_TEXT_SIZE,
				P.ink,
				Enum.TextXAlignment.Center,
				6
			)
			fitLabel(tagLabel, bestTagW - 4, tagH - 4, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.68)
		end
		local extra = if card.isNew then " · NEW!" else (" · Rank " .. card.rank .. "/" .. GameConfig.MaxCardRank)
		local info = makeLabel(
			tile,
			"Info",
			card.rarity .. " · " .. card.genre .. " · +" .. card.income .. "/s" .. extra,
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
	local gr = GuiLayout.goalCardRect(vw, vh, columnW - D.Margin * 2, FH.GoalHeight, hudScale)
	goalCard.Position = UDim2.fromOffset(gr.x / hudScale, gr.y / hudScale)
	goalCard.Size = UDim2.fromOffset(gr.w / hudScale, gr.h / hudScale)
	-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer card below the top HUD rows and above
	-- the jump button, with 44 px touch targets on small phones.
	local offerBtnH = math.max(FH.OfferButtonHeight, math.ceil(GuiLayout.touchTargetSize(44, hudScale)))
	local offerH = math.max(FH.OfferHeight, 116 + offerBtnH + 12)
	local orr = GuiLayout.stealOfferCardRect(vw, vh, FH.OfferWidth, offerH, hudScale)
	local offerDesignW = orr.w / hudScale
	local offerDesignH = orr.h / hudScale
	offerCard.Position = UDim2.fromOffset(orr.x / hudScale, orr.y / hudScale)
	offerCard.Size = UDim2.fromOffset(offerDesignW, offerDesignH)
	offerGo.Size = UDim2.new(0.6, -18, 0, offerBtnH)
	offerLater.Size = UDim2.new(0.4, -14, 0, offerBtnH)
	local offerBodyH = math.max(48, offerDesignH - 32 - offerBtnH - 24)
	offerBody.Size = UDim2.new(1, -28, 0, offerBodyH)
	fitLabel(offerBody, math.max(40, offerDesignW - 28), offerBodyH, FH.OfferTextSize, MIN_TEXT_SIZE, 0.52)
	fitLabel(offerTitle, math.max(40, offerDesignW - 28), 20, FH.OfferTitleSize, FH.OfferTitleSize, 0.68)
	local rc = GuiLayout.returnCardRect(vw, vh)
	returnCard.Position = UDim2.fromOffset(rc.x, rc.y)
	returnCard.Size = UDim2.fromOffset(rc.w, rc.h)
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
	speedGuideGlow.AnchorPoint = speedPlus.AnchorPoint
	speedGuideGlow.Position = speedPlus.Position
	speedGuideGlow.Size = UDim2.fromOffset(plusSize + 8, plusSize + 8)
	local gearSize = GuiLayout.touchTargetSize(36, hudScale)
	settingsButton.Size = UDim2.fromOffset(gearSize, gearSize)
	local closeSize = panelTouch(36)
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
	local guideStepNow = tonumber(player:GetAttribute("GuideStep")) or 0
	local toastRect
	if guideStepNow > 0 then
		local guideRect = GuiLayout.guideCardRect(vw, vh, FH.GuideWidth, FH.GuideHeight, hudScale, FH.GuideY)
		toastRect = GuiLayout.toastUnderGuide(guideRect, vw, vh, toastW, TOAST_HEIGHT, hudScale, 8 * hudScale)
	else
		toastRect = GuiLayout.toastAbovePull(vw, vh, toastW, TOAST_HEIGHT, hudScale)
	end
	toastLabel.AnchorPoint = Vector2.new(0, 0)
	toastLabel.Size = UDim2.fromOffset(toastRect.w / hudScale, toastRect.h / hudScale)
	toastLabel.Position = UDim2.fromOffset(toastRect.x / hudScale, toastRect.y / hudScale)
	fitLabel(
		toastLabel,
		math.max(40, toastRect.w / hudScale - 32),
		toastRect.h / hudScale - 8,
		TOAST_TEXT_SIZE,
		TOAST_TEXT_SIZE,
		0.52
	)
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
local lastCoins, lastSpeed, lastIncome = nil, nil, nil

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
			toast(msg or (success and "Helper hired." or "Cannot hire an assistant."))
			sfx(if success then "ui_buy" else "ui_error")
		else
			toast("Assistant purchase failed.")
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

trailActionFlow = function(action, trailId)
	task.spawn(function()
		local ok, success, payload = pcall(function()
			return TrailAction:InvokeServer(action, trailId)
		end)
		if ok then
			if success then
				local def = TrailsLogic.getTrail(trailId)
				if action == "buy" then
					toast("Trail unlocked: " .. (if def then def.name else tostring(trailId)))
				elseif def then
					toast("Trail equipped: " .. def.name)
				else
					toast("Trail unequipped.")
				end
				sfx("ui_buy")
			else
				toast(type(payload) == "string" and payload or "Trail action failed.")
				sfx("ui_error")
			end
		else
			toast("Trail action failed.")
			sfx("ui_error")
		end
		local done = ok and success == true
		if state then
			refresh()
		end
		if done and action == "buy" then
			popLabel(cashValue, 1.12)
			pendingPopName = "BuyTrail_" .. tostring(trailId)
		elseif done and action == "equip" then
			pendingPopName = "EquipTrail_" .. tostring(trailId)
		end
		if overlay.Visible and panelKind == "trails" then
			openPanel("trails", true)
		end
	end)
end

summonActionFlow = function(action, summonId)
	task.spawn(function()
		local ok, success, payload = pcall(function()
			return SummonAction:InvokeServer(action, summonId)
		end)
		if ok then
			if success then
				local def = SummonsLogic.getSummon(summonId)
				if action == "buy" then
					toast("Summon unlocked: " .. (if def then def.name else tostring(summonId)))
					sfx("ui_buy")
				else
					toast("Summon called: " .. (if def then def.name else tostring(summonId)))
					sfx("ui_toggle")
				end
			else
				toast(type(payload) == "string" and payload or "Summon action failed.")
				sfx("ui_error")
			end
		else
			toast("Summon action failed.")
			sfx("ui_error")
		end
		local done = ok and success == true
		if state then
			refresh()
		end
		if done and action == "buy" then
			popLabel(cashValue, 1.12)
			pendingPopName = "BuySummon_" .. tostring(summonId)
		elseif done and action == "call" then
			pendingPopName = "CallSummon_" .. tostring(summonId)
		end
		if overlay.Visible and panelKind == "summons" then
			openPanel("summons", true)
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
	elseif overlay.Visible and panelKind == "units" and unitsView.Visible and state then
		renderUnitsPanel(state)
	elseif overlay.Visible and panelKind == "trails" then
		openPanel("trails", true)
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
	local mult = GameLogic.rebirthMultiplier(state)
	local incomeText = "+$" .. formatRate(cardInc) .. "/s"
	if mult > 1 then
		incomeText ..= " " .. formatMult(mult)
	end
	incomeValue.Text = incomeText
	if helperInc > 0 then
		incomeValue.Position = UDim2.new(0, 43, 0, 22)
		incomeValue.Size = UDim2.new(1, -48, 0, 14)
		fitLabel(incomeValue, 92, 14, 12, 12, 0.52)
		helperIncomeValue.Text = "+$" .. formatRate(helperInc) .. "/s · 1 assistant"
		helperIncomeValue.Visible = true
		fitLabel(helperIncomeValue, 92, 12, 12, 12, 0.52)
	else
		incomeValue.Position = UDim2.new(0, 43, 0, 26)
		incomeValue.Size = UDim2.new(1, -48, 0, 16)
		fitLabel(incomeValue, 92, 16, 12, 12, 0.52)
		helperIncomeValue.Visible = false
	end

	lastGoal = FirstHelpLogic.goalInfo(state, currentPlayerZ(), player:GetAttribute("CarryingCardId") or "")
	updateGoalCard()
	local dailyView = dailyViewFor(state)
	dailyDot.Visible = dailyView.ready
	if overlay.Visible and panelKind == "daily" then
		updateDailyPanel(state)
	end
	maybeShowComeback(state)
	maybeShowReturn(state)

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
	local totalIncome = tonumber(state.incomePerSecond) or 0
	if lastIncome and totalIncome > lastIncome + 0.0001 then
		toast("+$" .. formatRate(totalIncome - lastIncome) .. "/s")
	end
	lastCoins, lastSpeed, lastIncome = coins, speed, totalIncome

	if overlay.Visible and panelKind == "units" and unitsView.Visible then
		if panelSig("units", state) ~= panelSigNow then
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

NotifyEvent.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and type(payload.text) == "string" then
		toast(payload.text, payload.seconds, payload.fade == true)
	else
		toast(payload)
	end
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

-- ===== 0.122.0 After Rebirth stage 2: live carrying countdown on the goal card =====
-- While the player carries a stolen card, the goal card shows the live distance in studs to the
-- Safe Zone line, then switches to the plot pad copy when the countdown reaches 0 or the player
-- enters the base. The loop only runs while the CarryingCardId attribute is set and reads the
-- root position at most 10 times a second (no per-frame work, no new part or marker).
-- 0.123.0 stage 4: the same gated loop also keeps the rebirth panel coin reset line live while
-- the rebirth panel is open, at most 10 times a second (no extra per-frame loop).
local carryGoalClock = 0
local rebirthCoinsClock = 0
RunService.Heartbeat:Connect(function(dt)
	if overlay.Visible and panelKind == "rebirth" and rebirthCoinsResetLabel ~= nil then
		rebirthCoinsClock += dt
		if rebirthCoinsClock >= 0.1 then
			rebirthCoinsClock = 0
			local liveCoins = if state then FirstHelpLogic.coinsResetValue(state.coins) else 0
			if liveCoins ~= rebirthCoinsResetShown then
				rebirthCoinsResetShown = liveCoins
				local label = rebirthCoinsResetLabel
				if label ~= nil then
					label.Text = FirstHelpLogic.coinsResetText(liveCoins)
				end
			end
		end
	else
		rebirthCoinsClock = 0
	end
	if player:GetAttribute("CarryingCardId") == nil then
		carryGoalClock = 0
		return
	end
	carryGoalClock += dt
	if carryGoalClock < 0.1 then
		return
	end
	carryGoalClock = 0
	if state then
		lastGoal = FirstHelpLogic.goalInfo(
			state,
			currentPlayerZ(),
			player:GetAttribute("CarryingCardId") or "",
			currentPlayerInBase()
		)
		updateGoalCard()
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
