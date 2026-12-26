--!strict
-- FirstHelpClient: shows the first-run guide card, one step at a time, and a thin arrow at the target.
-- The server owns the step (player attribute GuideStep: 0 hidden/done, 1..3 active) and saves Guided.
-- Steps advance only when the real action happens on the server. SKIP ends the guide.
-- Uses the existing theme (navy glass, cyan, Montserrat SemiBold headings, Medium body).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GuiTheme = require(ReplicatedStorage:WaitForChild("GuiTheme"))
local GuiLayout = require(ReplicatedStorage:WaitForChild("GuiLayout"))
local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GuideAction = Remotes:WaitForChild("GuideAction") :: RemoteEvent

local P = GuiTheme.Palette
local D = GuiTheme.Design
local FH = GuiTheme.FirstHelp

local function weightFromName(name: string): Enum.FontWeight
	if name == "Bold" then
		return Enum.FontWeight.Bold
	elseif name == "SemiBold" then
		return Enum.FontWeight.SemiBold
	end
	return Enum.FontWeight.Regular
end

local function makeFont(spec: any, fallback: Enum.Font): Font
	local ok, font = pcall(function()
		return Font.new(spec.family, weightFromName(spec.weight))
	end)
	if ok and font then
		return font :: Font
	end
	return Font.fromEnum(fallback)
end
local FONT_HEADING = makeFont(GuiTheme.Fonts.Heading, Enum.Font.BuilderSansBold)
local FONT_BODY = makeFont(GuiTheme.Fonts.Body, Enum.Font.BuilderSansMedium)
local FONT_BODY_BOLD = makeFont(GuiTheme.Fonts.BodyBold, Enum.Font.BuilderSansBold)

local function addCorner(obj: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = obj
	return c
end

local function addStroke(obj: Instance, thickness: number?, color: Color3?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 1.2
	s.Color = color or P.cyan
	s.Transparency = transparency or 0.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
	return s
end

local function addGradient(obj: Instance, top: Color3, bottom: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Name = "Gradient"
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = obj
	return g
end

local function makeLabel(
	parent: Instance,
	name: string,
	text: string,
	pos: UDim2,
	size: UDim2,
	anchor: Vector2,
	fontFace: Font,
	textSize: number,
	color: Color3,
	align: Enum.TextXAlignment
): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Text = text or ""
	t.Position = pos
	t.Size = size
	t.AnchorPoint = anchor or Vector2.new(0, 0)
	t.FontFace = fontFace or FONT_BODY
	t.TextSize = math.max(GuiLayout.MIN_TEXT, textSize or 12)
	t.TextColor3 = color or P.white
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Parent = parent
	return t
end

-- ===== ScreenGui and scaled 390 px canvas (same scheme as the HUD) =====
local gui = Instance.new("ScreenGui")
gui.Name = "FirstHelpGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 30
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = true
gui.Parent = playerGui

local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.BorderSizePixel = 0
root.Position = UDim2.fromOffset(0, 0)
root.Size = UDim2.fromOffset(D.Width, D.Height)
root.Parent = gui
local rootScale = Instance.new("UIScale")
rootScale.Name = "HelpScale"
rootScale.Scale = 1
rootScale.Parent = root

local virtualW, virtualH, uiScale = D.Width, D.Height, 1.0

-- ===== Guide card: step list, one step at a time, skip button =====
local card = Instance.new("Frame")
card.Name = "GuideCard"
card.AnchorPoint = Vector2.new(0.5, 0)
card.Position = UDim2.new(0.5, 0, 0, FH.GuideY)
card.Size = UDim2.fromOffset(FH.GuideWidth, FH.GuideHeight)
card.BackgroundColor3 = P.bgCard
card.BorderSizePixel = 0
card.Parent = root
addCorner(card, 14)
addStroke(card, 1.5, P.cyan, 0.2)
addGradient(card, P.bgCard, P.bgChip)

local titleLabel = makeLabel(
	card,
	"GuideTitle",
	FirstHelpLogic.Texts.GuideTitle,
	UDim2.fromOffset(FH.GuidePad, 8),
	UDim2.new(1, -(FH.GuidePad * 2 + FH.SkipWidth + 8), 0, 18),
	Vector2.new(0, 0),
	FONT_HEADING,
	12,
	P.cyanSoft,
	Enum.TextXAlignment.Left
)
titleLabel.TextScaled = true
local titleLimit = Instance.new("UITextSizeConstraint")
titleLimit.MaxTextSize = 12
titleLimit.MinTextSize = 12
titleLimit.Parent = titleLabel

local stepText = makeLabel(
	card,
	"GuideText",
	"",
	UDim2.fromOffset(FH.GuidePad, FH.GuideTextY),
	UDim2.new(1, -(FH.GuidePad * 2 + FH.SkipWidth + 8), 0, FH.GuideTextHeight),
	Vector2.new(0, 0),
	FONT_BODY_BOLD,
	FH.GuideTextSize,
	P.white,
	Enum.TextXAlignment.Left
)
stepText.TextWrapped = true
stepText.TextYAlignment = Enum.TextYAlignment.Top

local skipButton = Instance.new("TextButton")
skipButton.Name = "SkipButton"
skipButton.AnchorPoint = Vector2.new(1, 0.5)
skipButton.Position = UDim2.new(1, -10, 0.5, 0)
skipButton.Size = UDim2.fromOffset(FH.SkipWidth, 44)
skipButton.BackgroundColor3 = P.bgRaised
skipButton.BorderSizePixel = 0
skipButton.Text = ""
skipButton.AutoButtonColor = false
skipButton.Active = true
skipButton.Parent = card
addCorner(skipButton, 12)
addStroke(skipButton, 1.2, P.cyan, 0.3)
addGradient(skipButton, P.bgRaised, P.bgCard)
local skipLabel = makeLabel(
	skipButton,
	"Label",
	FirstHelpLogic.Texts.Skip,
	UDim2.fromScale(0.5, 0.5),
	UDim2.fromScale(0.86, 0.7),
	Vector2.new(0.5, 0.5),
	FONT_HEADING,
	12,
	P.white,
	Enum.TextXAlignment.Center
)
skipLabel.TextScaled = true
local skipLimit = Instance.new("UITextSizeConstraint")
skipLimit.MaxTextSize = 12
skipLimit.MinTextSize = 12
skipLimit.Parent = skipLabel
skipButton.Activated:Connect(function()
	GuideAction:FireServer("skip")
end)

-- Small step list: one segment per step, filled up to the current step.
local segments: { [number]: Frame } = {}
for i = 1, FirstHelpLogic.GuideCount do
	local seg = Instance.new("Frame")
	seg.Name = "StepSeg" .. i
	seg.Position = UDim2.fromOffset(FH.GuidePad + (i - 1) * 26, FH.GuideHeight - 12)
	seg.Size = UDim2.fromOffset(20, 4)
	seg.BackgroundColor3 = P.dim
	seg.BorderSizePixel = 0
	seg.Parent = card
	addCorner(seg, 100)
	segments[i] = seg
end

-- Thin arrow hint at the target (world position projected to screen, clamped on screen).
local arrow = makeLabel(
	root,
	"GuideArrow",
	"➤",
	UDim2.fromOffset(0, 0),
	UDim2.fromOffset(FH.ArrowSize, FH.ArrowSize),
	Vector2.new(0.5, 0.5),
	FONT_BODY_BOLD,
	26,
	P.cyan,
	Enum.TextXAlignment.Center
)
arrow.Rotation = 0
arrow.Visible = false
local arrowLimit = Instance.new("UITextSizeConstraint")
arrowLimit.MaxTextSize = 26
arrowLimit.MinTextSize = 16
arrowLimit.Parent = arrow

-- 0.118.0 First 30 seconds stage 1 (docs/MIN2TO12_V118.md): a second arrow shows at the
-- Rebirth Altar only when rebirth is possible (Speed >= RebirthSpeedRequired). The altar is
-- 272 studs from Plot 1, so the arrow pins to the screen edge when it is off screen.
local altarArrow = makeLabel(
	root,
	"AltarArrow",
	"➤",
	UDim2.fromOffset(0, 0),
	UDim2.fromOffset(FH.ArrowSize, FH.ArrowSize),
	Vector2.new(0.5, 0.5),
	FONT_BODY_BOLD,
	26,
	P.purple,
	Enum.TextXAlignment.Center
)
altarArrow.Rotation = 0
altarArrow.Visible = false
local altarLimit = Instance.new("UITextSizeConstraint")
altarLimit.MaxTextSize = 26
altarLimit.MinTextSize = 16
altarLimit.Parent = altarArrow

local currentStep = 0
local speedReady = false
local arrowConn: RBXScriptConnection? = nil
local arrowClock = 0

local function updateRootScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local vw, vh, s = GuiTheme.virtualSize(vp.X, vp.Y)
	virtualW, virtualH, uiScale = vw, vh, s
	rootScale.Scale = s
	root.Size = UDim2.fromOffset(vw, vh)
	local r = GuiLayout.guideCardRect(vp.X, vp.Y, FH.GuideWidth, FH.GuideHeight, s, FH.GuideY)
	card.AnchorPoint = Vector2.new(0, 0)
	card.Position = UDim2.fromOffset(r.x / s, r.y / s)
	card.Size = UDim2.fromOffset(r.w / s, r.h / s)
	skipButton.Size = UDim2.fromOffset(FH.SkipWidth, math.ceil(GuiLayout.touchTargetSize(44, s)))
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

local function mapAdditions(): Instance?
	return workspace:FindFirstChild("MapAdditions")
end

-- 0.113.0 Steal stage 1 (docs/STEAL_V113.md): step 1 asks the player to take a free pack at a
-- zone stand, so the arrow points at the nearest stand pack (PackPedestals), not a buried card.
local function nearestStandPackPosition(): Vector3?
	local map = mapAdditions()
	local folder = map and map:FindFirstChild("PackPedestals")
	if not folder then
		return nil
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local origin = if hrp then hrp.Position else Vector3.zero
	local best: Vector3? = nil
	local bestDist = math.huge
	for _, part in ipairs(folder:GetChildren()) do
		if part:IsA("BasePart") and part:GetAttribute("Available") ~= false then
			local dist = (part.Position - origin).Magnitude
			if dist < bestDist then
				bestDist = dist
				best = part.Position
			end
		end
	end
	return best
end

local function ownPlotPadPosition(): Vector3?
	local plotIndex = tonumber(player:GetAttribute("PlotIndex")) or 0
	if plotIndex <= 0 then
		return nil
	end
	local map = mapAdditions()
	local yard = map and map:FindFirstChild("PlotYard")
	local model = yard and yard:FindFirstChild("Plot" .. tostring(plotIndex))
	local pad = model and model:FindFirstChild("Pad")
	if pad and pad:IsA("BasePart") then
		return pad.Position
	end
	return nil
end

local function placeArrow(targetLabel: TextLabel, target: Vector3?): boolean
	local cam = workspace.CurrentCamera
	if target == nil or cam == nil then
		targetLabel.Visible = false
		return false
	end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		targetLabel.Visible = false
		return false
	end
	local screenPos, onScreen = cam:WorldToScreenPoint(target :: Vector3)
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
		-- Sit a short step before the target on the line from the screen center, pointing at it.
		local dx, dy = sx - centerX, sy - centerY
		local len = math.sqrt(dx * dx + dy * dy)
		if len < 1 then
			dx, dy, len = 0, -1, 1
		end
		arrowX = sx - (dx / len) * 42
		arrowY = sy - (dy / len) * 42
	else
		-- Off screen: pin the arrow to the screen edge in the target direction.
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
	local tx, ty = sx - arrowX, sy - arrowY
	targetLabel.Rotation = math.deg(math.atan2(ty, tx))
	targetLabel.Position = UDim2.fromOffset(arrowX / uiScale, arrowY / uiScale)
	targetLabel.Visible = true
	return true
end

local function updateGuideArrow()
	if currentStep < 1 then
		arrow.Visible = false
		return
	end
	-- 0.115.0 First 30 seconds stage 1: step 3 highlights the Speed "+" button in the HUD, so
	-- the world arrow hides instead of pointing at the floor ring.
	local targetKind = FirstHelpLogic.targetForStep(currentStep)
	if targetKind == "SpeedPlus" then
		arrow.Visible = false
		return
	end
	local target: Vector3? = nil
	if targetKind == "PackPedestal" then
		-- Step 1: the nearest zone stand (the free pack).
		target = nearestStandPackPosition()
	elseif targetKind == "PlotPad" then
		-- Step 2: the player's own plot pad, where the first free pack unit hatches.
		target = ownPlotPadPosition()
	end
	placeArrow(arrow, target)
end

local function updateAltarArrow()
	if not speedReady then
		altarArrow.Visible = false
		return
	end
	local map = mapAdditions()
	local altar = map and map:FindFirstChild("RebirthAltar")
	local orb = altar and altar:FindFirstChild("CrystalOrb", true)
	local target: Vector3? = nil
	if orb and orb:IsA("BasePart") then
		target = orb.Position
	end
	placeArrow(altarArrow, target)
end

local function updateArrow()
	updateGuideArrow()
	updateAltarArrow()
end

local function stopArrowLoop()
	if arrowConn then
		arrowConn:Disconnect()
		arrowConn = nil
	end
end

local function startArrowLoop()
	if arrowConn then
		return
	end
	arrowClock = 0
	arrowConn = RunService.Heartbeat:Connect(function(dt)
		arrowClock += dt
		if arrowClock < 0.08 then
			return
		end
		arrowClock = 0
		updateArrow()
	end)
end

local function syncArrowLoop()
	if currentStep >= 1 or speedReady then
		startArrowLoop()
	else
		stopArrowLoop()
		arrow.Visible = false
		altarArrow.Visible = false
	end
end

local function setStep(step: number)
	updateRootScale()
	local info = FirstHelpLogic.stepInfo(step)
	if info == nil then
		currentStep = 0
		card.Visible = false
		updateArrow()
		syncArrowLoop()
		return
	end
	currentStep = step
	titleLabel.Text = "STEP " .. tostring(step) .. " OF " .. tostring(FirstHelpLogic.GuideCount)
	stepText.Text = info.text
	for i, seg in ipairs(segments) do
		seg.BackgroundColor3 = if i <= step then P.cyan else P.dim
	end
	card.Visible = true
	updateArrow()
	syncArrowLoop()
end

-- 0.118.0 stage 1: watch leaderstats Speed and show the altar arrow only when rebirth is
-- possible. FirstHelpLogic.altarArrowVisible holds the rule.
local function setSpeedReady(ready: boolean)
	if speedReady == ready then
		return
	end
	speedReady = ready
	updateAltarArrow()
	syncArrowLoop()
end

task.spawn(function()
	local ls = player:WaitForChild("leaderstats", 30)
	local speedValue = ls and ls:WaitForChild("Speed", 30)
	if speedValue and speedValue:IsA("IntValue") then
		local function applySpeed()
			setSpeedReady(FirstHelpLogic.altarArrowVisible({ speed = speedValue.Value }))
		end
		speedValue:GetPropertyChangedSignal("Value"):Connect(applySpeed)
		applySpeed()
	end
end)

player:GetAttributeChangedSignal("GuideStep"):Connect(function()
	setStep(tonumber(player:GetAttribute("GuideStep")) or 0)
end)
setStep(tonumber(player:GetAttribute("GuideStep")) or 0)

player.AncestryChanged:Connect(function()
	if not player.Parent then
		stopArrowLoop()
		gui:Destroy()
	end
end)
