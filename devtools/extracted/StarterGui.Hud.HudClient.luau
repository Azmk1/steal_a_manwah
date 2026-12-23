-- HudClient: builds and runs the on-screen GUI for Steal a Manhwa Pack.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardData = require(ReplicatedStorage:WaitForChild("CardData"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PackRoller = require(ReplicatedStorage:WaitForChild("PackRoller"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GetState = Remotes:WaitForChild("GetState")
local PackOpenedEvent = Remotes:WaitForChild("PackOpened")
local NotifyEvent = Remotes:WaitForChild("Notify")
local StateChangedEvent = Remotes:WaitForChild("StateChanged")
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade")
local Rebirth = Remotes:WaitForChild("Rebirth")
local BuyHelper = Remotes:WaitForChild("BuyHelper")

local player = Players.LocalPlayer
local hud = script.Parent
hud.IgnoreGuiInset = true
local playerGui = player:WaitForChild("PlayerGui")

local RARITY_ORDER = PackRoller.RarityOrder
local RARITY_COLORS = {
	Common = Color3.fromRGB(170, 170, 180),
	Rare = Color3.fromRGB(70, 160, 255),
	Epic = Color3.fromRGB(170, 90, 255),
	Legendary = Color3.fromRGB(255, 180, 40),
	Mythic = Color3.fromRGB(255, 70, 90),
}
local ZONE_COLORS = {
	Color3.fromRGB(100, 220, 90),
	Color3.fromRGB(255, 215, 70),
	Color3.fromRGB(240, 200, 140),
	Color3.fromRGB(245, 245, 250),
	Color3.fromRGB(140, 200, 255),
	Color3.fromRGB(190, 120, 240),
}
-- Solo Leveling "System window" palette
local SYS_DEEP = Color3.fromRGB(5, 20, 40)
local SYS_MID = Color3.fromRGB(10, 25, 50)
local SYS_CYAN = Color3.fromRGB(0, 212, 255)
local SYS_BLUE = Color3.fromRGB(30, 144, 255)
local SYS_RED = Color3.fromRGB(255, 70, 90)
local SYS_ROW = Color3.fromRGB(14, 36, 68)
local SYS_INNER = Color3.fromRGB(4, 14, 30)
local SYS_FONT = Enum.Font.GothamBold
local OUTLINE = SYS_BLUE
local WHITE = Color3.fromRGB(255, 255, 255)
local DARK = Color3.fromRGB(38, 30, 52)

local cardById = {}
for _, card in ipairs(CardData.cards) do
	cardById[card.id] = card
end

-- ===== Helpers =====
local TweenService = game:GetService("TweenService")

-- Slightly angular corners: clamp the radius to 6 px.
local function addCorner(obj, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.min(r, 6))
	c.Parent = obj
	return c
end

-- Thin glowing hairline borders.
local function addStroke(obj, th, col)
	local s = Instance.new("UIStroke")
	s.Thickness = math.min(th, 2)
	s.Color = col or OUTLINE
	s.Parent = obj
	return s
end

local function addGradient(obj, c1, c2, rot)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c1, c2)
	g.Rotation = rot or 0
	g.Parent = obj
	return g
end

-- Soft outer glow: a slightly larger translucent frame drawn under the element.
local function addGlow(parent, pos, size, anchorPoint, color, pad)
	local g = Instance.new("Frame")
	g.Name = "Glow"
	pad = pad or 4
	g.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	g.Position = pos
	g.Size = UDim2.new(size.X.Scale, size.X.Offset + pad * 2, size.Y.Scale, size.Y.Offset + pad * 2)
	g.BackgroundColor3 = color or SYS_CYAN
	g.BackgroundTransparency = 0.86
	g.BorderSizePixel = 0
	g.Parent = parent
	addCorner(g, 8)
	return g
end

-- Faint horizontal scanlines for System windows.
local function addScanlines(parent, spacing, transparency)
	local holder = Instance.new("Frame")
	holder.Name = "Scanlines"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ClipsDescendants = true
	holder.ZIndex = 1
	holder.Parent = parent
	for i = 1, 72 do
		local line = Instance.new("Frame")
		line.Name = "Line" .. i
		line.BackgroundColor3 = SYS_CYAN
		line.BackgroundTransparency = transparency or 0.94
		line.BorderSizePixel = 0
		line.Position = UDim2.new(0, 0, 0, (i - 1) * (spacing or 7))
		line.Size = UDim2.new(1, 0, 0, 1)
		line.ZIndex = 1
		line.Parent = holder
	end
	return holder
end

-- Dark navy glass window with blue hairline border, scanlines and a header strip.
local function styleWindow(frame, headerHeight)
	frame.BackgroundColor3 = SYS_MID
	frame.BackgroundTransparency = 0
	addCorner(frame, 6)
	addStroke(frame, 2, SYS_CYAN)
	addGradient(frame, Color3.fromRGB(10, 25, 50), Color3.fromRGB(5, 20, 45), 90)
	addScanlines(frame, 7, 0.94)
	if headerHeight then
		local strip = Instance.new("Frame")
		strip.Name = "HeaderStrip"
		strip.Size = UDim2.new(1, 0, 0, headerHeight)
		strip.BackgroundColor3 = Color3.fromRGB(8, 30, 60)
		strip.BackgroundTransparency = 0.08
		strip.BorderSizePixel = 0
		strip.ZIndex = 2
		strip.Parent = frame
		local line = Instance.new("Frame")
		line.Name = "HeaderLine"
		line.Size = UDim2.new(1, 0, 0, 2)
		line.Position = UDim2.new(0, 0, 1, -2)
		line.BackgroundColor3 = SYS_CYAN
		line.BackgroundTransparency = 0.2
		line.BorderSizePixel = 0
		line.ZIndex = 3
		line.Parent = strip
	end
end

-- Letter-spaced uppercase header text.
local function spaced(text)
	return (string.gsub(string.upper(text), "%w", "%0 "))
end

-- Window open animation: quick scale-up with a soft blue glow pulse.
local function playWindowOpen(frame, glow, baseScale)
	local scale = frame:FindFirstChild("Scale")
	baseScale = baseScale or 1
	if scale then
		scale.Scale = baseScale * 0.88
	end
	if glow then
		glow.BackgroundTransparency = 0.5
	end
	task.spawn(function()
		if scale then
			TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = baseScale }):Play()
		end
		if glow then
			TweenService:Create(glow, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.4 }):Play()
			task.wait(0.14)
			TweenService:Create(glow, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.86 }):Play()
		end
	end)
end

-- Fit a window inside the viewport (phone size).
local function fitScaleFor(w, h)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1348, 720)
	return math.min(1, (vp.X - 24) / w, (vp.Y - 24) / h)
end

-- Root frame holds all HUD widgets so one UIScale can fit them to phone screens.
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.BorderSizePixel = 0
root.Position = UDim2.fromOffset(0, 0)
root.Size = UDim2.fromOffset(1000, 720)
root.Parent = hud
local rootScale = Instance.new("UIScale")
rootScale.Name = "HudScale"
rootScale.Scale = 1
rootScale.Parent = root
local function updateRootScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local s = math.min(1, vp.X / 1000, vp.Y / 720)
	rootScale.Scale = s
	root.Size = UDim2.fromOffset(vp.X / s, vp.Y / s)
end
updateRootScale()
task.spawn(function()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateRootScale)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		updateRootScale()
		local c2 = workspace.CurrentCamera
		if c2 then
			c2:GetPropertyChangedSignal("ViewportSize"):Connect(updateRootScale)
		end
	end)
end)

-- Text with heavy outline, for HUD elements on the 3D view
local function hudText(parent, name, text, pos, size, anchorPoint, font, textSize, color, strokeTh, align)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Text = text
	t.Position = pos
	t.Size = size
	t.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	t.Font = SYS_FONT
	t.TextSize = textSize or 24
	t.TextColor3 = color or WHITE
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.TextStrokeTransparency = 1
	if strokeTh then
		addStroke(t, strokeTh, OUTLINE)
	end
	t.Parent = parent
	return t
end

-- Plain text, for panel rows
local function plainText(parent, name, text, pos, size, font, textSize, color, align, wrapped)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Text = text
	t.Position = pos
	t.Size = size
	t.Font = (font == Enum.Font.FredokaOne) and SYS_FONT or font
	t.TextSize = textSize
	t.TextColor3 = color
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextWrapped = wrapped or false
	t.Parent = parent
	return t
end

local function newButton(parent, name, text, pos, size, anchorPoint, c1, c2, icon, onClick, badgeText, badgeColor, labelSize)
	local edge = SYS_CYAN
	if c1 and c1.R > 0.6 and c1.G < 0.5 and c1.B < 0.5 then
		edge = Color3.fromRGB(255, 90, 110)
	end
	addGlow(parent, pos, size, anchorPoint, edge, 4)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.Position = pos
	b.Size = size
	b.AnchorPoint = anchorPoint or Vector2.new(0, 0)
	b.BackgroundColor3 = SYS_MID
	b.BorderSizePixel = 0
	b.Parent = parent
	addCorner(b, 5)
	addStroke(b, 2, edge)
	addGradient(b, c1 or Color3.fromRGB(18, 48, 92), c2 or Color3.fromRGB(8, 24, 50), 90)
	local h = size.Y.Offset
	local iconSize = h - 14
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "Icon"
	iconFrame.Size = UDim2.fromOffset(iconSize, iconSize)
	iconFrame.Position = UDim2.new(0, 8, 0.5, 0)
	iconFrame.AnchorPoint = Vector2.new(0, 0.5)
	iconFrame.BackgroundColor3 = Color3.fromRGB(10, 44, 86)
	iconFrame.BackgroundTransparency = 0.2
	iconFrame.BorderSizePixel = 0
	iconFrame.Parent = b
	addCorner(iconFrame, 4)
	addStroke(iconFrame, 1, edge)
	hudText(iconFrame, "Glyph", icon or "", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), SYS_FONT, math.floor(iconSize * 0.55), WHITE, 0)
	hudText(b, "Label", text, UDim2.new(0, iconSize + 12, 0.5, 0), UDim2.new(1, -(iconSize + 16), 1, 0), Vector2.new(0, 0.5), SYS_FONT, labelSize or math.floor(h * 0.34), WHITE, 1.5)
	if badgeText then
		local bf = Instance.new("Frame")
		bf.Name = "Badge"
		bf.Size = UDim2.fromOffset(math.max(34, 16 + #badgeText * 12), 28)
		bf.Position = UDim2.new(1, -14, 0, 6)
		bf.AnchorPoint = Vector2.new(0.5, 0.5)
		bf.BackgroundColor3 = badgeColor or SYS_CYAN
		bf.BorderSizePixel = 0
		bf.Parent = b
		addCorner(bf, 4)
		addStroke(bf, 1, SYS_CYAN)
		hudText(bf, "BadgeText", badgeText, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), SYS_FONT, 17, Color3.fromRGB(4, 18, 36), 0)
	end
	b.MouseButton1Click:Connect(function()
		if onClick then
			onClick()
		end
	end)
	return b
end

local function formatNumber(n)
	n = tonumber(n) or 0
	if n >= 1e12 then
		return string.format("%.1fT", n / 1e12)
	elseif n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n))
end

-- Full number with commas, e.g. 50000 -> "50,000".
local function commaNumber(n)
	local res = tostring(math.floor(tonumber(n) or 0))
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

local function formatRate(n)
	n = tonumber(n) or 0
	if n > 0 and n < 10 then
		local txt = string.format("%.1f", n)
		return (string.gsub(txt, "%.0$", ""))
	end
	return formatNumber(n)
end

local function formatMult(n)
	local s = string.format("%.2f", tonumber(n) or 1)
	s = string.gsub(s, "0$", "")
	if string.sub(s, -1) == "." then
		s = s .. "0"
	end
	return s
end

local function formatTime(sec)
	sec = math.max(0, math.floor(sec))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return "In " .. h .. "h " .. m .. "m " .. s .. "s"
	end
	return "In " .. m .. "m " .. s .. "s"
end

local openPanel, showResults

-- ===== Left top: Slow Mode, SHOP, INDEX, REBIRTH =====
local leftTop = Instance.new("Frame")
leftTop.Name = "LeftTop"
leftTop.BackgroundTransparency = 1
leftTop.Position = UDim2.new(0, 14, 0, 96)
leftTop.Size = UDim2.fromOffset(210, 290)
leftTop.Parent = root

local slowMode = false
local function applyWalkSpeed()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = slowMode and GameConfig.SlowModeWalkSpeed or GameConfig.WalkSpeed
	end
end

local slowRow = Instance.new("Frame")
slowRow.Name = "SlowMode"
slowRow.BackgroundTransparency = 1
slowRow.Position = UDim2.fromOffset(0, 0)
slowRow.Size = UDim2.fromOffset(210, 34)
slowRow.Parent = leftTop

local slowSwitch = Instance.new("TextButton")
slowSwitch.Name = "SlowSwitch"
slowSwitch.Text = ""
slowSwitch.AutoButtonColor = false
slowSwitch.Size = UDim2.fromOffset(66, 32)
slowSwitch.BackgroundColor3 = SYS_DEEP
slowSwitch.BorderSizePixel = 0
slowSwitch.Parent = slowRow
addCorner(slowSwitch, 16)
addStroke(slowSwitch, 3, OUTLINE)
local slowKnob = Instance.new("Frame")
slowKnob.Name = "Knob"
slowKnob.Size = UDim2.fromOffset(28, 28)
slowKnob.Position = UDim2.fromOffset(2, 2)
slowKnob.BackgroundColor3 = Color3.fromRGB(50, 70, 100)
slowKnob.BorderSizePixel = 0
slowKnob.Parent = slowSwitch
addCorner(slowKnob, 14)
addStroke(slowKnob, 2, OUTLINE)
hudText(slowRow, "SlowLabel", "Slow Mode", UDim2.fromOffset(74, 0), UDim2.fromOffset(136, 34), Vector2.new(0, 0), Enum.Font.GothamBold, 22, WHITE, 2, Enum.TextXAlignment.Left)
slowSwitch.MouseButton1Click:Connect(function()
	slowMode = not slowMode
	slowKnob.Position = slowMode and UDim2.fromOffset(36, 2) or UDim2.fromOffset(2, 2)
	slowKnob.BackgroundColor3 = slowMode and SYS_CYAN or Color3.fromRGB(50, 70, 100)
	applyWalkSpeed()
end)

newButton(leftTop, "ShopButton", "SHOP", UDim2.fromOffset(0, 44), UDim2.fromOffset(196, 68), Vector2.new(0, 0), Color3.fromRGB(22, 78, 150), Color3.fromRGB(8, 26, 54), "🛒", function() openPanel("shop") end, "NEW", SYS_CYAN)
local indexButton = newButton(leftTop, "IndexButton", "INDEX", UDim2.fromOffset(0, 124), UDim2.fromOffset(196, 68), Vector2.new(0, 0), Color3.fromRGB(18, 66, 132), Color3.fromRGB(8, 24, 50), "📚", function() openPanel("index") end, "0", SYS_CYAN)
newButton(leftTop, "RebirthButton", "REBIRTH", UDim2.fromOffset(0, 204), UDim2.fromOffset(196, 68), Vector2.new(0, 0), Color3.fromRGB(150, 32, 52), Color3.fromRGB(66, 12, 26), "🔄", function() openPanel("rebirth") end)

-- ===== Bottom left: speed, cash, friend boost =====
local bottomLeft = Instance.new("Frame")
bottomLeft.Name = "BottomLeft"
bottomLeft.BackgroundTransparency = 1
bottomLeft.AnchorPoint = Vector2.new(0, 1)
bottomLeft.Position = UDim2.new(0, 12, 1, -10)
bottomLeft.Size = UDim2.fromOffset(460, 150)
bottomLeft.Parent = root

local speedRow = Instance.new("Frame")
speedRow.Name = "SpeedRow"
speedRow.BackgroundTransparency = 1
speedRow.Position = UDim2.fromOffset(0, 6)
speedRow.Size = UDim2.fromOffset(320, 46)
speedRow.Parent = bottomLeft
speedRow.BackgroundColor3 = SYS_DEEP
speedRow.BackgroundTransparency = 0.35
addCorner(speedRow, 5)
addStroke(speedRow, 1, SYS_BLUE)
local speedIcon = Instance.new("Frame")
speedIcon.Name = "SpeedIcon"
speedIcon.Size = UDim2.fromOffset(40, 40)
speedIcon.Position = UDim2.fromOffset(0, 3)
speedIcon.BackgroundColor3 = Color3.fromRGB(12, 46, 92)
speedIcon.BorderSizePixel = 0
speedIcon.Parent = speedRow
addCorner(speedIcon, 20)
addStroke(speedIcon, 3, OUTLINE)
hudText(speedIcon, "Glyph", "👟", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), Enum.Font.FredokaOne, 22, WHITE, 0)
local speedPlus = newButton(speedRow, "SpeedPlus", "+", UDim2.fromOffset(42, 22), UDim2.fromOffset(26, 26), Vector2.new(0, 0), Color3.fromRGB(24, 92, 170), Color3.fromRGB(10, 44, 96), "", function() openPanel("treadmill") end, nil, nil, 20)
speedPlus.Icon.Visible = false
speedPlus.Label.Position = UDim2.fromScale(0.5, 0.5)
speedPlus.Label.Size = UDim2.fromScale(1, 1)
speedPlus.Label.AnchorPoint = Vector2.new(0.5, 0.5)
local speedValue = hudText(speedRow, "SpeedValue", "0", UDim2.fromOffset(76, 0), UDim2.fromOffset(240, 46), Vector2.new(0, 0), SYS_FONT, 30, WHITE, 1.5, Enum.TextXAlignment.Left)

local cashRow = Instance.new("Frame")
cashRow.Name = "CashRow"
cashRow.BackgroundTransparency = 1
cashRow.Position = UDim2.fromOffset(0, 56)
cashRow.Size = UDim2.fromOffset(400, 44)
cashRow.Parent = bottomLeft
cashRow.BackgroundColor3 = SYS_DEEP
cashRow.BackgroundTransparency = 0.35
addCorner(cashRow, 5)
addStroke(cashRow, 1, SYS_BLUE)
local cashIcon = Instance.new("Frame")
cashIcon.Name = "CashIcon"
cashIcon.Size = UDim2.fromOffset(40, 40)
cashIcon.Position = UDim2.fromOffset(0, 2)
cashIcon.BackgroundColor3 = Color3.fromRGB(12, 46, 92)
cashIcon.BorderSizePixel = 0
cashIcon.Parent = cashRow
addCorner(cashIcon, 20)
addStroke(cashIcon, 3, OUTLINE)
hudText(cashIcon, "Glyph", "💵", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), Enum.Font.FredokaOne, 22, WHITE, 0)
local cashValue = hudText(cashRow, "CashValue", "$0", UDim2.fromOffset(48, 0), UDim2.fromOffset(132, 44), Vector2.new(0, 0), SYS_FONT, 30, WHITE, 1.5, Enum.TextXAlignment.Left)
local incomeValue = hudText(cashRow, "IncomeValue", "+$0/s", UDim2.fromOffset(184, 6), UDim2.fromOffset(204, 34), Vector2.new(0, 0), Enum.Font.FredokaOne, 24, Color3.fromRGB(255, 255, 255), 2.5, Enum.TextXAlignment.Left)
-- Second, smaller line under the card rate: helper income is flat and not multiplied by rebirths.
local helperIncomeValue = hudText(cashRow, "HelperIncomeValue", "", UDim2.fromOffset(186, 26), UDim2.fromOffset(200, 17), Vector2.new(0, 0), Enum.Font.GothamBold, 13, Color3.fromRGB(120, 240, 220), 0, Enum.TextXAlignment.Left)
helperIncomeValue.Visible = false

local friendRow = Instance.new("Frame")
friendRow.Name = "FriendRow"
friendRow.BackgroundTransparency = 1
friendRow.Position = UDim2.fromOffset(0, 106)
friendRow.Size = UDim2.fromOffset(400, 40)
friendRow.Parent = bottomLeft
friendRow.BackgroundColor3 = SYS_DEEP
friendRow.BackgroundTransparency = 0.35
addCorner(friendRow, 5)
addStroke(friendRow, 1, SYS_BLUE)
hudText(friendRow, "FriendLabel", "Friend Boost: +0%", UDim2.fromOffset(8, 0), UDim2.fromOffset(292, 40), Vector2.new(0, 0), SYS_FONT, 22, Color3.fromRGB(150, 215, 255), 1.2, Enum.TextXAlignment.Left)
local friendPlus = newButton(friendRow, "FriendPlus", "+", UDim2.fromOffset(302, 5), UDim2.fromOffset(30, 30), Vector2.new(0, 0), Color3.fromRGB(24, 92, 170), Color3.fromRGB(10, 44, 96), "", function() toast("Friend Boost comes later.") end, nil, nil, 22)
friendPlus.Icon.Visible = false
friendPlus.Label.Position = UDim2.fromScale(0.5, 0.5)
friendPlus.Label.Size = UDim2.fromScale(1, 1)
friendPlus.Label.AnchorPoint = Vector2.new(0.5, 0.5)

-- ===== Right column: PACK, UNITS, INV =====
local rightCol = Instance.new("Frame")
rightCol.Name = "RightColumn"
rightCol.BackgroundTransparency = 1
rightCol.AnchorPoint = Vector2.new(1, 0)
rightCol.Position = UDim2.new(1, -10, 0, 300)
rightCol.Size = UDim2.fromOffset(96, 300)
rightCol.Parent = root
newButton(rightCol, "PackButton", "PACK", UDim2.fromOffset(0, 0), UDim2.fromOffset(92, 92), Vector2.new(0, 0), Color3.fromRGB(20, 74, 144), Color3.fromRGB(8, 24, 52), "🎴", function() openPanel("pack") end, nil, nil, 18)
newButton(rightCol, "UnitsButton", "UNITS", UDim2.fromOffset(0, 100), UDim2.fromOffset(92, 92), Vector2.new(0, 0), Color3.fromRGB(18, 66, 132), Color3.fromRGB(8, 22, 48), "🃏", function() openPanel("units") end, nil, nil, 16)
local invButton = newButton(rightCol, "InvButton", "INV", UDim2.fromOffset(0, 200), UDim2.fromOffset(92, 92), Vector2.new(0, 0), Color3.fromRGB(20, 74, 144), Color3.fromRGB(8, 24, 52), "🎒", function() openPanel("inv") end, "0", SYS_CYAN, 17)
invButton.Badge.Visible = false

-- ===== Bottom right: timers, x2, small button =====
local bottomRight = Instance.new("Frame")
bottomRight.Name = "BottomRight"
bottomRight.BackgroundTransparency = 1
bottomRight.AnchorPoint = Vector2.new(1, 1)
bottomRight.Position = UDim2.new(1, -10, 1, -10)
bottomRight.Size = UDim2.fromOffset(320, 210)
bottomRight.Parent = root

local function timerRow(name, icon, c1, c2, yOffset)
	addGlow(bottomRight, UDim2.new(1, 0, 1, yOffset), UDim2.fromOffset(290, 52), Vector2.new(1, 1), SYS_CYAN, 3)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(1, 1)
	f.Position = UDim2.new(1, 0, 1, yOffset)
	f.Size = UDim2.fromOffset(290, 52)
	f.BackgroundColor3 = SYS_MID
	f.BorderSizePixel = 0
	f.Parent = bottomRight
	addCorner(f, 5)
	addStroke(f, 2, SYS_CYAN)
	addGradient(f, Color3.fromRGB(12, 36, 68), Color3.fromRGB(5, 20, 40), 90)
	hudText(f, "Icon", icon, UDim2.fromOffset(6, 4), UDim2.fromOffset(44, 44), Vector2.new(0, 0), SYS_FONT, 24, WHITE, 0)
	hudText(f, "TimerValue", "In 0m 0s", UDim2.fromOffset(54, 0), UDim2.fromOffset(230, 52), Vector2.new(0, 0), SYS_FONT, 22, WHITE, 1.5, Enum.TextXAlignment.Left)
	return f
end
local timerRow2 = timerRow("TimerRow2", "🌙", SYS_CYAN, SYS_BLUE, 0)
local timerRow1 = timerRow("TimerRow1", "🎁", SYS_CYAN, SYS_BLUE, -58)

local x2Button = Instance.new("TextButton")
x2Button.Name = "X2Button"
x2Button.Text = ""
x2Button.AnchorPoint = Vector2.new(1, 1)
x2Button.Position = UDim2.new(1, -150, 1, -118)
x2Button.Size = UDim2.fromOffset(64, 64)
x2Button.BackgroundColor3 = SYS_MID
x2Button.BorderSizePixel = 0
x2Button.Parent = bottomRight
addCorner(x2Button, 32)
addStroke(x2Button, 2, SYS_CYAN)
addGradient(x2Button, Color3.fromRGB(16, 52, 100), Color3.fromRGB(6, 22, 44), 90)
hudText(x2Button, "Glyph", "⭐", UDim2.fromScale(0.5, 0.42), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), Enum.Font.FredokaOne, 30, WHITE, 0)
hudText(x2Button, "X2Text", "x2", UDim2.new(0.5, 14, 0.5, 10), UDim2.fromOffset(40, 26), Vector2.new(0.5, 0.5), SYS_FONT, 20, SYS_CYAN, 1.2)
x2Button.MouseButton1Click:Connect(function() toast("x2 boost comes later.") end)
local smallButton = newButton(bottomRight, "SmallButton", "", UDim2.new(1, -222, 1, -122), UDim2.fromOffset(48, 48), Vector2.new(1, 1), Color3.fromRGB(22, 78, 150), Color3.fromRGB(8, 26, 54), "", function() toast("More options come later.") end, nil, nil, 16)
smallButton.Label.Text = "▫"
smallButton.Label.Position = UDim2.fromScale(0.5, 0.5)
smallButton.Label.Size = UDim2.fromScale(1, 1)
smallButton.Label.AnchorPoint = Vector2.new(0.5, 0.5)

-- ===== Bottom center: tool slots =====
local toolsFrame = Instance.new("Frame")
toolsFrame.Name = "Tools"
toolsFrame.BackgroundTransparency = 1
toolsFrame.AnchorPoint = Vector2.new(0.5, 1)
toolsFrame.Position = UDim2.new(0.5, 0, 1, -12)
toolsFrame.Size = UDim2.fromOffset(150, 70)
toolsFrame.Parent = root
for i, info in ipairs({ { "1", "Bat", "🏏" }, { "2", "Trap (3x)", "⚙" } }) do
	local slot = Instance.new("Frame")
	slot.Name = "Slot" .. info[1]
	slot.Position = UDim2.fromOffset((i - 1) * 76, 2)
	slot.Size = UDim2.fromOffset(68, 68)
	slot.BackgroundColor3 = SYS_DEEP
	slot.BackgroundTransparency = 0.2
	slot.BorderSizePixel = 0
	slot.Parent = toolsFrame
	addCorner(slot, 5)
	addStroke(slot, 1.5, SYS_CYAN)
	hudText(slot, "Number", info[1], UDim2.fromOffset(6, 2), UDim2.fromOffset(20, 20), Vector2.new(0, 0), SYS_FONT, 15, SYS_CYAN, 0, Enum.TextXAlignment.Left)
	hudText(slot, "Glyph", info[3], UDim2.fromScale(0.5, 0.42), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), SYS_FONT, 24, WHITE, 0)
	hudText(slot, "ToolName", info[2], UDim2.fromOffset(0, 44), UDim2.new(1, 0, 0, 20), Vector2.new(0, 0), SYS_FONT, 14, WHITE, 1.2)
end

-- ===== Toast =====
local toastLabel = hudText(root, "Toast", "", UDim2.new(0.5, 0, 0, 86), UDim2.fromOffset(700, 42), Vector2.new(0.5, 0), SYS_FONT, 22, WHITE, 1.5)
toastLabel.BackgroundColor3 = SYS_DEEP
toastLabel.BackgroundTransparency = 0.18
toastLabel.BorderSizePixel = 0
addCorner(toastLabel, 5)
addStroke(toastLabel, 1.5, SYS_CYAN)
toastLabel.Visible = false
local toastToken = 0
function toast(text)
	toastToken = toastToken + 1
	local myToken = toastToken
	toastLabel.Text = text
	toastLabel.Visible = true
	task.delay(3.5, function()
		if toastToken == myToken then
			toastLabel.Visible = false
		end
	end)
end

-- ===== Panels =====
local overlay = Instance.new("Frame")
overlay.Name = "PanelOverlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(2, 8, 18)
overlay.BackgroundTransparency = 0.45
overlay.BorderSizePixel = 0
overlay.Visible = false
overlay.Parent = hud

local panelGlow = addGlow(overlay, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(780, 560), Vector2.new(0.5, 0.5), SYS_CYAN, 6)
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(780, 560)
panel.BackgroundColor3 = SYS_MID
panel.BorderSizePixel = 0
panel.Parent = overlay
styleWindow(panel, 56)
local panelScale = Instance.new("UIScale")
panelScale.Name = "Scale"
panelScale.Parent = panel

local panelTitle = plainText(panel, "PanelTitle", "", UDim2.fromOffset(24, 8), UDim2.fromOffset(640, 42), Enum.Font.FredokaOne, 24, Color3.fromRGB(235, 248, 255))
panelTitle.ZIndex = 3
addStroke(panelTitle, 1.5, SYS_BLUE)
local closeButton = newButton(panel, "CloseButton", "X", UDim2.new(1, -12, 0, 8), UDim2.fromOffset(40, 40), Vector2.new(1, 0), Color3.fromRGB(24, 78, 148), Color3.fromRGB(8, 26, 54), "", function() overlay.Visible = false end, nil, nil, 20)
closeButton.ZIndex = 4
closeButton.Label.Position = UDim2.fromScale(0.5, 0.5)
closeButton.Label.Size = UDim2.fromScale(1, 1)
closeButton.Label.AnchorPoint = Vector2.new(0.5, 0.5)

local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.Position = UDim2.fromOffset(14, 64)
content.Size = UDim2.new(1, -28, 1, -80)
content.BackgroundColor3 = SYS_INNER
content.BackgroundTransparency = 0.15
content.BorderSizePixel = 0
content.ScrollBarThickness = 8
content.CanvasSize = UDim2.new(0, 0, 0, 0)
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = panel
addCorner(content, 4)
addStroke(content, 1, Color3.fromRGB(24, 96, 170))
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 6)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = content
local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 8)
listPad.PaddingBottom = UDim.new(0, 8)
listPad.PaddingLeft = UDim.new(0, 8)
listPad.PaddingRight = UDim.new(0, 8)
listPad.Parent = content

local rowOrder = 0
local function clearContent()
	for _, c in ipairs(content:GetChildren()) do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	rowOrder = 0
end

local function addRow(height, bg)
	local f = Instance.new("Frame")
	f.Name = "Row"
	f.Size = UDim2.new(1, -4, 0, height)
	f.BackgroundColor3 = bg or SYS_ROW
	f.BackgroundTransparency = 0.12
	f.BorderSizePixel = 0
	f.Parent = content
	rowOrder = rowOrder + 1
	f.LayoutOrder = rowOrder
	addCorner(f, 5)
	local st = addStroke(f, 1, Color3.fromRGB(30, 110, 190))
	st.Transparency = 0.35
	return f
end

local function colorBar(row, height, color)
	local bar = Instance.new("Frame")
	bar.Name = "ColorBar"
	bar.Size = UDim2.fromOffset(8, height - 8)
	bar.Position = UDim2.fromOffset(4, 4)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = row
	addCorner(bar, 4)
end

local state = nil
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

local panelTitles = { pack = "PACK INFO", shop = "SHOP", index = "INDEX", units = "UNITS", inv = "INVENTORY", rebirth = "REBIRTH", helpers = "STUDIO ASSISTANTS", treadmill = "TREADMILL", upgrades = "UPGRADE BOARD" }

local buyUpgradeFlow
local confirmRebirthFlow
local buyHelperFlow
local panelKind = nil
local panelSigNow = nil
local function panelSig(kind, st)
	st = st or {}
	if kind == "rebirth" then
		local ready = (st.speed or 0) >= GameConfig.RebirthSpeedRequired
		return tostring(ready) .. "|" .. tostring(st.rebirths or 0)
	elseif kind == "helpers" then
		local t = GameLogic.helperTier(st)
		local can = ""
		for i = t + 1, #GameConfig.Helpers do
			local cost = GameLogic.helperUpgradeCost(st, i) or 0
			can = can .. ((st.coins or 0) >= cost and "1" or "0")
		end
		return t .. "|" .. can
	end
	return nil
end
function openPanel(kind, quiet)
	clearContent()
	panelKind = kind
	panelSigNow = panelSig(kind, state)
	panelTitle.Text = spaced(panelTitles[kind] or "INFO")
	if kind == "pack" then
		for _, pack in ipairs(CardData.packs) do
			local row = addRow(118)
			colorBar(row, 118, ZONE_COLORS[pack.zone] or WHITE)
			plainText(row, "PackName", pack.name .. "  [" .. pack.id .. "]  -  Zone " .. pack.zone .. ": " .. GameConfig.ZoneNames[pack.zone], UDim2.fromOffset(20, 6), UDim2.new(1, -30, 0, 30), Enum.Font.FredokaOne, 23, Color3.fromRGB(160, 232, 255))
			local shapeParts = {}
			for _, r in ipairs(RARITY_ORDER) do
				local n = pack.shape[r] or 0
				if n > 0 then
					table.insert(shapeParts, r .. " " .. n)
				end
			end
			plainText(row, "Shape", "Cards: " .. pack.cardCount .. "   Shape: " .. table.concat(shapeParts, ", "), UDim2.fromOffset(20, 38), UDim2.new(1, -30, 0, 26), Enum.Font.GothamMedium, 18, Color3.fromRGB(225, 225, 235))
			local oddsParts = {}
			for _, r in ipairs(RARITY_ORDER) do
				local v = pack.odds[r] or 0
				table.insert(oddsParts, r .. " " .. tostring(v) .. "%")
			end
			plainText(row, "Odds", "Odds: " .. table.concat(oddsParts, " | "), UDim2.fromOffset(20, 64), UDim2.new(1, -30, 0, 26), Enum.Font.GothamMedium, 18, Color3.fromRGB(140, 220, 255))
			plainText(row, "Pool", "Card pool: " .. #PackRoller.cardsOfPack(pack.id) .. " cards", UDim2.fromOffset(20, 90), UDim2.new(1, -30, 0, 22), Enum.Font.GothamMedium, 16, Color3.fromRGB(190, 190, 210))
		end
	elseif kind == "shop" then
		local row = addRow(76)
		plainText(row, "Message", "Free packs only in v1. No Robux packs. Take a pack from a zone stand, carry it to the Safe Zone, then open it on your own plot.", UDim2.fromOffset(16, 6), UDim2.new(1, -30, 1, -12), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245), Enum.TextXAlignment.Left, true)
		for _, pack in ipairs(CardData.packs) do
			local r2 = addRow(44)
			colorBar(r2, 44, ZONE_COLORS[pack.zone] or WHITE)
			plainText(r2, "Name", pack.name .. "  -  Zone " .. pack.zone .. ": " .. GameConfig.ZoneNames[pack.zone], UDim2.fromOffset(20, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245))
		end
	elseif kind == "index" then
		for _, pack in ipairs(CardData.packs) do
			local h = addRow(34, Color3.fromRGB(10, 34, 66))
			plainText(h, "Header", pack.name .. "  -  Zone " .. pack.zone .. ": " .. GameConfig.ZoneNames[pack.zone], UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), Enum.Font.FredokaOne, 20, Color3.fromRGB(160, 232, 255))
			for _, card in ipairs(PackRoller.cardsOfPack(pack.id)) do
				local row = addRow(42)
				colorBar(row, 42, RARITY_COLORS[card.rarity] or WHITE)
				plainText(row, "CardName", card.name, UDim2.fromOffset(20, 0), UDim2.new(0.62, 0, 1, 0), Enum.Font.GothamBold, 18, Color3.fromRGB(240, 240, 250))
				plainText(row, "CardInfo", card.rarity .. " | " .. card.genre .. " | +" .. card.income .. "/s", UDim2.fromScale(0.62, 0), UDim2.new(0.38, -10, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(200, 200, 220), Enum.TextXAlignment.Right)
			end
		end
	elseif kind == "units" then
		local ids = sortedOwned()
		local unitList = (state and state.units) or {}
		local unitHead = addRow(46, Color3.fromRGB(10, 34, 66))
		plainText(unitHead, "UnitsHead", "Hatched units: " .. #unitList .. "     Unit income: +$" .. formatRate((state and state.unitIncome) or 0) .. "/s     Steal a buried card, then place it in your plot to hatch a unit.", UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), Enum.Font.GothamBold, 16, Color3.fromRGB(160, 232, 255))
		for i, unit in ipairs(unitList) do
			local ucard = cardById[unit.cardId]
			if ucard then
				local urow = addRow(40)
				colorBar(urow, 40, RARITY_COLORS[ucard.rarity] or WHITE)
				plainText(urow, "UnitName", ucard.name, UDim2.fromOffset(20, 0), UDim2.new(0.58, 0, 1, 0), Enum.Font.GothamBold, 17, Color3.fromRGB(240, 240, 250))
				plainText(urow, "UnitInfo", "Unit " .. i .. " | Rank " .. (unit.rank or 1) .. "/" .. GameConfig.MaxCardRank .. " | " .. ucard.rarity .. " | +" .. formatRate(GameLogic.unitIncomeFor(unit)) .. "/s", UDim2.fromScale(0.58, 0), UDim2.new(0.42, -10, 1, 0), Enum.Font.GothamMedium, 15, Color3.fromRGB(200, 200, 220), Enum.TextXAlignment.Right)
			end
		end
		if #ids == 0 then
			local row = addRow(70)
			plainText(row, "Empty", "No cards yet. Take a pack from a zone stand, carry it to the Safe Zone, then open it on your own plot.", UDim2.fromOffset(16, 6), UDim2.new(1, -30, 1, -12), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245), Enum.TextXAlignment.Left, true)
		else
			for _, id in ipairs(ids) do
				local card = cardById[id]
				if card then
					local copies = state.cards[id] or 0
					local rank = math.min(GameConfig.MaxCardRank, copies)
					local row = addRow(44)
					colorBar(row, 44, RARITY_COLORS[card.rarity] or WHITE)
					plainText(row, "CardName", card.name, UDim2.fromOffset(20, 0), UDim2.new(0.58, 0, 1, 0), Enum.Font.GothamBold, 18, Color3.fromRGB(240, 240, 250))
					plainText(row, "CardInfo", "Rank " .. rank .. "/" .. GameConfig.MaxCardRank .. " | " .. card.rarity .. " | " .. card.genre .. " | +" .. card.income .. "/s", UDim2.fromScale(0.58, 0), UDim2.new(0.42, -10, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(200, 200, 220), Enum.TextXAlignment.Right)
				end
			end
		end
	elseif kind == "inv" then
		local carryingName = "Hands empty"
		if state and state.carrying then
			local pack = PackRoller.getPack(state.carrying)
			carryingName = pack and pack.name or state.carrying
		end
		local carried = (state and state.carried) or {}
		local plotText = "not assigned"
		if state and state.plot and state.plot > 0 then
			plotText = "Plot " .. state.plot .. (state.plotShared and " (SHARED)" or "")
		end
		local cardInHand = state and state.carryingCard
		local handName = "none"
		if cardInHand then
			local handCard = cardById[cardInHand]
			handName = handCard and handCard.name or cardInHand
		end
		local rows = {
			"Carrying: " .. carryingName,
			"Card in hand: " .. handName,
			"Units hatched: " .. #((state and state.units) or {}),
			"Packs carried: " .. #carried,
		}
		for i, packId in ipairs(carried) do
			local pack = PackRoller.getPack(packId)
			table.insert(rows, "   " .. i .. ". " .. (pack and pack.name or packId))
		end
		table.insert(rows, "Your plot: " .. plotText)
		table.insert(rows, "Cards owned: " .. #sortedOwned() .. " of " .. #CardData.cards)
		table.insert(rows, "Packs opened: " .. ((state and state.packsOpened) or 0))
		local note = addRow(42)
		plainText(note, "InvNote", "Bring a pack or a stolen card into the Safe Zone to secure it. On your own plot, click the ground to open a pack or place a card.", UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(150, 225, 255))
		for _, line in ipairs(rows) do
			local row = addRow(38)
			plainText(row, "Line", line, UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245))
		end
	elseif kind == "rebirth" then
		local st = state or {}
		local speed = st.speed or 0
		local need = GameConfig.RebirthSpeedRequired
		local rebirths = st.rebirths or 0
		local nowMult = formatMult(GameLogic.rebirthMultiplier(st))
		local nextMult = formatMult(1 + GameConfig.RebirthIncomeBonus * (rebirths + 1))
		local ready = speed >= need
		local head = addRow(46, Color3.fromRGB(10, 34, 66))
		plainText(head, "Now", "Speed: " .. formatNumber(speed) .. " / " .. need .. " needed     Rebirths: " .. rebirths .. "     Income multiplier: x" .. nowMult, UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), Enum.Font.GothamBold, 18, Color3.fromRGB(235, 245, 255))
		local lines = {
			"Resets: Speed, coins and all 4 upgrades.",
			"Keeps: all cards and ranks, packs opened and rebirth count.",
			"New income multiplier: 1 + 25% per rebirth  ->  x" .. nextMult,
		}
		for _, line in ipairs(lines) do
			local row = addRow(40)
			plainText(row, "Line", line, UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245))
		end
		local brow = addRow(64)
		local confirmText = ready and ("CONFIRM REBIRTH (x" .. nextMult .. ")") or ("NEEDS " .. need .. " SPEED")
		local cb = newButton(brow, "ConfirmRebirth", confirmText, UDim2.fromOffset(16, 8), UDim2.fromOffset(360, 48), Vector2.new(0, 0), ready and Color3.fromRGB(22, 110, 190) or Color3.fromRGB(44, 58, 82), ready and Color3.fromRGB(10, 55, 120) or Color3.fromRGB(20, 30, 48), "", function()
			if ready then
				confirmRebirthFlow()
			else
				toast("Rebirth needs " .. need .. " Speed.")
			end
		end, nil, nil, 20)
		cb.Icon.Visible = false
		cb.Label.Position = UDim2.fromScale(0.5, 0.5)
		cb.Label.Size = UDim2.fromScale(1, 1)
		cb.Label.AnchorPoint = Vector2.new(0.5, 0.5)
	elseif kind == "helpers" then
		local st = state or {}
		local curTier = GameLogic.helperTier(st)
		local curInfo = GameLogic.helperInfo(st)
		local head = addRow(46, Color3.fromRGB(10, 34, 66))
		local ownText = curInfo and ("Your helper: " .. curInfo.Name .. " (+" .. curInfo.Income .. "/s)") or "Your helper: none yet"
		plainText(head, "Now", ownText .. "     Helper income: +$" .. formatRate(st.helperIncome or 0) .. "/s", UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), Enum.Font.GothamBold, 18, Color3.fromRGB(235, 245, 255))
		local note = addRow(46)
		plainText(note, "Note", "One helper per player. A higher tier replaces the old one: you pay only the price difference. Helper income adds to coins every second.", UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 16, Color3.fromRGB(150, 225, 255), Enum.TextXAlignment.Left, true)
		local barCols = { Color3.fromRGB(26, 188, 172), Color3.fromRGB(40, 120, 235), Color3.fromRGB(160, 90, 255) }
		for i, def in ipairs(GameConfig.Helpers) do
			local row = addRow(84)
			colorBar(row, 84, barCols[i] or SYS_CYAN)
			plainText(row, "Name", def.Name .. "   +$" .. formatNumber(def.Income) .. "/s", UDim2.fromOffset(20, 6), UDim2.new(0.6, 0, 0, 30), Enum.Font.FredokaOne, 23, Color3.fromRGB(160, 232, 255))
			local info = "Price: $" .. commaNumber(def.Price)
			if curTier > 0 and i > curTier then
				info = info .. "   Upgrade: pay $" .. commaNumber(GameLogic.helperUpgradeCost(st, i) or def.Price) .. " more"
			end
			plainText(row, "Info", info, UDim2.fromOffset(20, 40), UDim2.new(0.62, 0, 0, 26), Enum.Font.GothamMedium, 18, Color3.fromRGB(225, 225, 235))
			local label, buyable
			if i == curTier then
				label, buyable = "OWNED", false
			elseif i < curTier then
				label, buyable = "LOWER TIER", false
			else
				local cost = GameLogic.helperUpgradeCost(st, i) or def.Price
				buyable = (st.coins or 0) >= cost
				label = (curTier == 0) and ("BUY $" .. commaNumber(cost)) or ("UPGRADE $" .. commaNumber(cost))
			end
			local btn = newButton(row, "BuyHelper_" .. i, label, UDim2.new(1, -10, 0.5, 0), UDim2.fromOffset(180, 54), Vector2.new(1, 0.5), buyable and Color3.fromRGB(22, 110, 190) or Color3.fromRGB(44, 58, 82), buyable and Color3.fromRGB(10, 55, 120) or Color3.fromRGB(20, 30, 48), "", function()
				if i == curTier then
					toast("You already own " .. def.Name .. ".")
				elseif i < curTier then
					toast("You already own a better helper.")
				else
					buyHelperFlow(i)
				end
			end, nil, nil, 18)
			btn.Icon.Visible = false
			btn.Label.Position = UDim2.fromScale(0.5, 0.5)
			btn.Label.Size = UDim2.fromScale(1, 1)
			btn.Label.AnchorPoint = Vector2.new(0.5, 0.5)
		end
	elseif kind == "upgrades" then
		local st = state or {}
		local note = addRow(46, Color3.fromRGB(10, 34, 66))
		plainText(note, "Note", "Coins: $" .. formatNumber(st.coins or 0) .. "   Income: +$" .. formatRate(st.incomePerSecond or 0) .. "/s   Speed: " .. formatNumber(st.speed or 0) .. "   Treadmill: +" .. formatRate(GameLogic.speedPerSecond(st)) .. "/s", UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), Enum.Font.GothamMedium, 17, Color3.fromRGB(235, 235, 245))
		for _, name in ipairs(GameConfig.UpgradeOrder) do
			local def = GameConfig.Upgrades[name]
			local level = (st.upgrades and st.upgrades[name]) or 0
			local row = addRow(88)
			plainText(row, "Name", def.Name .. "  Lv " .. level .. "/" .. GameConfig.MaxUpgradeLevel, UDim2.fromOffset(16, 4), UDim2.new(0.5, 0, 0, 30), Enum.Font.FredokaOne, 23, Color3.fromRGB(160, 232, 255))
			plainText(row, "Info", def.Info, UDim2.fromOffset(16, 34), UDim2.new(0.5, 0, 0, 24), Enum.Font.GothamMedium, 17, Color3.fromRGB(185, 205, 235))
			local effect = ""
			if name == "Treadmill" then
				effect = "Now: +" .. formatRate(GameLogic.speedPerSecond(st)) .. " Speed/s on the treadmill"
			elseif name == "Grip" then
				effect = "Now: carry slowdown " .. GameLogic.carrySlowPercent(st) .. "%"
			elseif name == "Luck" then
				effect = "Now: +" .. math.floor(GameLogic.luckChance(st) * 100 + 0.5) .. "% chance per card to move up one rarity"
			elseif name == "Shelf" then
				effect = "Now: +" .. math.floor(GameConfig.Upgrades.Shelf.IncomeBonusPerLevel * level * 100 + 0.5) .. "% income per card"
			end
			plainText(row, "Effect", effect, UDim2.fromOffset(16, 58), UDim2.new(0.66, 0, 0, 24), Enum.Font.GothamMedium, 16, Color3.fromRGB(140, 220, 255))
			local maxed = level >= GameConfig.MaxUpgradeLevel
			local cost = GameLogic.upgradeCost(name, level)
			local canAfford = (st.coins or 0) >= cost
			local btn = newButton(row, "Buy_" .. name, maxed and "MAX" or ("BUY $" .. formatNumber(cost)), UDim2.new(1, -10, 0.5, 0), UDim2.fromOffset(180, 54), Vector2.new(1, 0.5), canAfford and Color3.fromRGB(22, 110, 190) or Color3.fromRGB(44, 58, 82), canAfford and Color3.fromRGB(10, 55, 120) or Color3.fromRGB(20, 30, 48), "", function()
				if maxed then
					toast(def.Name .. " is at max level.")
				else
					buyUpgradeFlow(name)
				end
			end, nil, nil, 20)
			btn.Icon.Visible = false
			btn.Label.Position = UDim2.fromScale(0.5, 0.5)
			btn.Label.Size = UDim2.fromScale(1, 1)
			btn.Label.AnchorPoint = Vector2.new(0.5, 0.5)
		end
	elseif kind == "treadmill" then
		local st = state or {}
		local lines = {
			"Speed is trained on the treadmill.",
			"Stand on a treadmill in a base pen: +" .. formatRate(GameLogic.speedPerSecond(st)) .. " Speed per second.",
			"Speed opens the zones: train to reach the next zone.",
			"Your Speed: " .. formatNumber(st.speed or 0),
		}
		for _, line in ipairs(lines) do
			local row = addRow(40)
			plainText(row, "Line", line, UDim2.fromOffset(16, 0), UDim2.new(1, -30, 1, 0), Enum.Font.GothamMedium, 19, Color3.fromRGB(235, 235, 245))
		end
		local brow = addRow(64)
		local bb = newButton(brow, "OpenBoard", "OPEN UPGRADE BOARD", UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 48), Vector2.new(0, 0), Color3.fromRGB(22, 110, 190), Color3.fromRGB(10, 55, 120), "", function() openPanel("upgrades") end, nil, nil, 20)
		bb.Icon.Visible = false
		bb.Label.Position = UDim2.fromScale(0.5, 0.5)
		bb.Label.Size = UDim2.fromScale(1, 1)
		bb.Label.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	if not quiet then
		overlay.Visible = true
		overlay.BackgroundTransparency = 0.7
		TweenService:Create(overlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.45 }):Play()
		playWindowOpen(panel, panelGlow, fitScaleFor(790, 570))
	end
end

-- ===== Pack result popup =====
local resOverlay = Instance.new("Frame")
resOverlay.Name = "ResultOverlay"
resOverlay.Size = UDim2.fromScale(1, 1)
resOverlay.BackgroundColor3 = Color3.fromRGB(2, 8, 18)
resOverlay.BackgroundTransparency = 0.45
resOverlay.BorderSizePixel = 0
resOverlay.Visible = false
resOverlay.Parent = hud

local resGlow = addGlow(resOverlay, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(920, 620), Vector2.new(0.5, 0.5), SYS_CYAN, 6)
local resPanel = Instance.new("Frame")
resPanel.Name = "ResultPanel"
resPanel.AnchorPoint = Vector2.new(0.5, 0.5)
resPanel.Position = UDim2.fromScale(0.5, 0.5)
resPanel.Size = UDim2.fromOffset(920, 620)
resPanel.BackgroundColor3 = SYS_MID
resPanel.BorderSizePixel = 0
resPanel.Parent = resOverlay
styleWindow(resPanel, 82)
local resScale = Instance.new("UIScale")
resScale.Name = "Scale"
resScale.Parent = resPanel

local resTitle = plainText(resPanel, "ResTitle", "PACK OPENED", UDim2.fromOffset(24, 8), UDim2.fromOffset(760, 40), Enum.Font.FredokaOne, 28, WHITE)
resTitle.ZIndex = 3
addStroke(resTitle, 1.5, SYS_BLUE)
local resSub = plainText(resPanel, "ResSub", "", UDim2.fromOffset(24, 50), UDim2.fromOffset(760, 24), Enum.Font.GothamMedium, 17, Color3.fromRGB(165, 212, 245))
resSub.ZIndex = 3
local resClose = newButton(resPanel, "ResClose", "OK", UDim2.new(0.5, 0, 1, -14), UDim2.fromOffset(160, 46), Vector2.new(0.5, 1), Color3.fromRGB(22, 110, 190), Color3.fromRGB(10, 55, 120), "", function() resOverlay.Visible = false end, nil, nil, 22)
resClose.Icon.Visible = false
resClose.Label.Position = UDim2.fromScale(0.5, 0.5)
resClose.Label.Size = UDim2.fromScale(1, 1)
resClose.Label.AnchorPoint = Vector2.new(0.5, 0.5)

local resGrid = Instance.new("ScrollingFrame")
resGrid.Name = "Cards"
resGrid.Position = UDim2.fromOffset(18, 92)
resGrid.Size = UDim2.new(1, -36, 1, -160)
resGrid.BackgroundColor3 = SYS_INNER
resGrid.BackgroundTransparency = 0.15
resGrid.BorderSizePixel = 0
resGrid.ScrollBarThickness = 8
resGrid.CanvasSize = UDim2.new(0, 0, 0, 0)
resGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
resGrid.Parent = resPanel
addCorner(resGrid, 4)
addStroke(resGrid, 1, Color3.fromRGB(24, 96, 170))
local resLayout = Instance.new("UIGridLayout")
resLayout.CellSize = UDim2.fromOffset(420, 86)
resLayout.CellPadding = UDim2.fromOffset(10, 10)
resLayout.SortOrder = Enum.SortOrder.LayoutOrder
resLayout.Parent = resGrid
local resPad = Instance.new("UIPadding")
resPad.PaddingTop = UDim.new(0, 10)
resPad.PaddingLeft = UDim.new(0, 10)
resPad.PaddingBottom = UDim.new(0, 10)
resPad.Parent = resGrid

function showResults(result)
	for _, c in ipairs(resGrid:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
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
	resTitle.Text = result.packName .. " OPENED"
	resSub.Text = #result.cards .. " cards: " .. table.concat(parts, ", ")
	for i, card in ipairs(result.cards) do
		local rarityColor = RARITY_COLORS[card.rarity] or SYS_CYAN
		local tile = Instance.new("Frame")
		tile.Name = "Card_" .. card.id
		tile.Size = UDim2.fromOffset(420, 86)
		tile.BackgroundColor3 = Color3.fromRGB(12, 34, 66)
		tile.BackgroundTransparency = 0.08
		tile.BorderSizePixel = 0
		tile.LayoutOrder = i
		tile.Parent = resGrid
		addCorner(tile, 5)
		addStroke(tile, 2, rarityColor)
		addGradient(tile, Color3.fromRGB(16, 44, 84), Color3.fromRGB(7, 22, 46), 90)
		local bar = Instance.new("Frame")
		bar.Name = "RarityBar"
		bar.Size = UDim2.fromOffset(8, 86)
		bar.BackgroundColor3 = rarityColor
		bar.BorderSizePixel = 0
		bar.Parent = tile
		addCorner(bar, 3)
		local title = plainText(tile, "Title", card.name, UDim2.fromOffset(20, 6), UDim2.new(1, -30, 0, 40), Enum.Font.FredokaOne, 22, WHITE, Enum.TextXAlignment.Left, true)
		addStroke(title, 1.2, Color3.fromRGB(20, 110, 200))
		local extra = card.isNew and "  NEW!" or ("  Rank " .. card.rank .. "/" .. GameConfig.MaxCardRank)
		local info = plainText(tile, "Info", card.rarity .. " | " .. card.genre .. " | +" .. card.income .. "/s" .. extra, UDim2.fromOffset(20, 48), UDim2.new(1, -30, 0, 28), Enum.Font.GothamBold, 16, Color3.fromRGB(170, 205, 240), Enum.TextXAlignment.Left)
		if card.isNew then
			info.TextColor3 = rarityColor
		end
	end
	resOverlay.Visible = true
	resOverlay.BackgroundTransparency = 0.7
	TweenService:Create(resOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.45 }):Play()
	playWindowOpen(resPanel, resGlow, fitScaleFor(930, 630))
end

-- ===== State =====
local refresh
buyUpgradeFlow = function(name)
	task.spawn(function()
		local ok, success, msg = pcall(function()
			return BuyUpgrade:InvokeServer(name)
		end)
		if ok then
			toast(msg or (success and "Upgraded." or "Cannot buy."))
		else
			toast("Upgrade failed.")
		end
		local ok2, s = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok2 and s then
			state = s
			refresh()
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
		else
			toast("Rebirth failed.")
		end
		local ok2, s = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok2 and s then
			state = s
			refresh()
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
		else
			toast("Helper purchase failed.")
		end
		local ok2, s = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok2 and s then
			state = s
			refresh()
		end
		if overlay.Visible and panelKind == "helpers" then
			openPanel("helpers", true)
		end
	end)
end

function refresh()
	if not state then
		return
	end
	speedValue.Text = formatNumber(state.speed)
	cashValue.Text = "$" .. formatNumber(state.coins)
	local helperInc = state.helperIncome or 0
	local cardInc = math.max(0, (state.incomePerSecond or 0) - helperInc)
	incomeValue.Text = "+$" .. formatRate(cardInc) .. "/s x" .. formatMult(GameLogic.rebirthMultiplier(state))
	if helperInc > 0 then
		incomeValue.TextSize = 22
		incomeValue.Position = UDim2.fromOffset(184, 0)
		incomeValue.Size = UDim2.fromOffset(204, 28)
		helperIncomeValue.Text = "Helper +$" .. formatRate(helperInc) .. "/s"
		helperIncomeValue.Visible = true
	else
		incomeValue.TextSize = 24
		incomeValue.Position = UDim2.fromOffset(184, 6)
		incomeValue.Size = UDim2.fromOffset(204, 34)
		helperIncomeValue.Visible = false
	end
	local owned = 0
	for _ in pairs(state.cards or {}) do
		owned = owned + 1
	end
	indexButton.Badge.BadgeText.Text = tostring(owned)
	local carriedCount = #(state.carried or {})
	invButton.Badge.BadgeText.Text = tostring(carriedCount)
	invButton.Badge.Visible = carriedCount > 0
	if overlay.Visible and panelKind then
		local sig = panelSig(panelKind, state)
		if sig and sig ~= panelSigNow then
			openPanel(panelKind, true)
		end
	end
end

StateChangedEvent.OnClientEvent:Connect(function(newState)
	state = newState
	refresh()
end)

PackOpenedEvent.OnClientEvent:Connect(function(result)
	showResults(result)
end)

NotifyEvent.OnClientEvent:Connect(function(text)
	toast(text)
end)

player.CharacterAdded:Connect(function()
	task.wait(0.3)
	applyWalkSpeed()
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

-- ===== Timers =====
task.spawn(function()
	while true do
		local now = os.time()
		local nextRestock = (math.floor(now / 1800) + 1) * 1800
		local nextDay = (math.floor(now / 86400) + 1) * 86400
		timerRow1.TimerValue.Text = formatTime(nextRestock - now)
		timerRow2.TimerValue.Text = formatTime(nextDay - now)
		task.wait(1)
	end
end)
