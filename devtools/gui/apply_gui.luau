-- apply_gui.luau: applies the GUI polish to Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run gui/apply_gui.luau
-- Run it after the movement, hatch, treadmill, maprevamp, realunits and audio scripts.
-- Safe to run again: it replaces GuiTheme and HudClient, rebuilds HatchGui and TreadmillGui,
-- restyles MovementGui buttons in place, and every patch checks for its own marker first.
--
-- Inserts:
--   ReplicatedStorage.GuiTheme   (ModuleScript: palette, layout numbers, fonts, formatting, text fit)
--   StarterGui.Hud.HudClient     (LocalScript: new HUD and every panel, same remotes and flows)
-- Rebuilds:
--   StarterGui.HatchGui          (StealButton, RingRoot[RingSprite, Seg1..24, RingText], StealHint, PlaceHint)
--   StarterGui.TreadmillGui      (TrainButton)
-- Restyles in place:
--   StarterGui.MovementGui       (SprintButton, SlideButton, DodgeButton)
-- Patches (marker checked):
--   MovementClient               paintButton idle/active colours for navy glass buttons
--   HatchClient                  countdown label uses the heading font
--   TreadmillClient              billboard title/info/bar labels use heading/body fonts

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "gui"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findChild(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = findChild(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local function patchText(inst, old, new, marker, label)
	local src = inst.Source
	if marker and string.find(src, marker, 1, true) then
		print("already patched: " .. label)
		return false
	end
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("patch: could not find " .. label .. " in " .. inst:GetFullName())
	end
	inst.Source = string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
	print("patched: " .. label)
	return true
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local StarterGui = mustFind(game, "StarterGui")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")

-- ===== Palette and fonts for the static touch GUIs =====
-- System window look (docs/HUD_LOOK.md): navy glass, thin cyan edge, sharp corners with ticks.
local COL = {
	deep = roblox.Color3.fromRGB(5, 20, 40),
	mid = roblox.Color3.fromRGB(10, 25, 50),
	card = roblox.Color3.fromRGB(14, 34, 64),
	raised = roblox.Color3.fromRGB(22, 62, 114),
	inner = roblox.Color3.fromRGB(6, 22, 46),
	cyan = roblox.Color3.fromRGB(0, 212, 255),
	blue = roblox.Color3.fromRGB(30, 144, 255),
	white = roblox.Color3.fromRGB(240, 248, 255),
	shadow = roblox.Color3.fromRGB(1, 6, 14),
	teal = roblox.Color3.fromRGB(18, 132, 138),
	tealDeep = roblox.Color3.fromRGB(6, 26, 44),
}
local CORNER = 4
local TICK_LEN = 9
local TICK_THICK = 1.5
local HEADING_FAMILY = "rbxasset://fonts/families/Michroma.json"
local BODY_FAMILY = "rbxassetid://12187375422" -- Rajdhani (Creator Store font family)

local function makeFont(family, weight, fallback)
	local ok, f = pcall(function()
		return roblox.Font.new(family, weight or roblox.Enum.FontWeight.Regular)
	end)
	if ok and f then
		return f
	end
	return roblox.Font.fromEnum(fallback or roblox.Enum.Font.GothamBold)
end
local FONT_HEADING = makeFont(HEADING_FAMILY, roblox.Enum.FontWeight.Regular, roblox.Enum.Font.GothamBlack)
local FONT_BODY_BOLD = makeFont(BODY_FAMILY, roblox.Enum.FontWeight.Bold, roblox.Enum.Font.GothamBold)

local function new(className, parent, name)
	local o = roblox.Instance.new(className)
	if name then
		o.Name = name
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function corner(parent, radius, name)
	local c = new("UICorner", parent, name)
	if radius >= 100 then
		c.CornerRadius = roblox.UDim.new(1, 0)
	else
		c.CornerRadius = roblox.UDim.new(0, math.min(radius, CORNER))
	end
	return c
end

-- Corner ticks: two thin bars per corner, direct children of the panel.
local function ticks(frame, color)
	for _, child in ipairs(frame:GetChildren()) do
		if string.sub(child.Name, 1, 4) == "Tick" then
			child:Destroy()
		end
	end
	local corners = {
		{ "TL", 0, 0, 1, 1 },
		{ "TR", 1, 0, -1, 1 },
		{ "BL", 0, 1, 1, -1 },
		{ "BR", 1, 1, -1, -1 },
	}
	for _, c in ipairs(corners) do
		local tag, xs, ys, dx, dy = c[1], c[2], c[3], c[4], c[5]
		local anchor = roblox.Vector2.new(if dx > 0 then 0 else 1, if dy > 0 then 0 else 1)
		local h = new("Frame", frame, "Tick" .. tag .. "H")
		h.AnchorPoint = anchor
		h.Position = roblox.UDim2.new(xs, 0, ys, 0)
		h.Size = roblox.UDim2.fromOffset(TICK_LEN, TICK_THICK)
		h.BackgroundColor3 = color
		h.BackgroundTransparency = 0.08
		h.BorderSizePixel = 0
		local v = new("Frame", frame, "Tick" .. tag .. "V")
		v.AnchorPoint = anchor
		v.Position = roblox.UDim2.new(xs, 0, ys, 0)
		v.Size = roblox.UDim2.fromOffset(TICK_THICK, TICK_LEN)
		v.BackgroundColor3 = color
		v.BackgroundTransparency = 0.08
		v.BorderSizePixel = 0
	end
end

local function stroke(parent, color, thickness, transparency, name)
	local s = new("UIStroke", parent, name)
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = roblox.Enum.ApplyStrokeMode.Border
	return s
end

local function gradient(parent, top, bottom, name, rotation)
	local g = new("UIGradient", parent, name or "Gradient")
	g.Color = roblox.ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	return g
end

-- Add (or refresh) the glass look shared by touch buttons: navy glass, cyan hairline, ticks.
local function glassify(button)
	button.BackgroundColor3 = COL.mid
	button.BackgroundTransparency = 0.04
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Active = true
	local oldCorner = button:FindFirstChildOfClass("UICorner")
	if oldCorner then
		oldCorner:Destroy()
	end
	corner(button, CORNER)
	local st = button:FindFirstChild("Stroke")
	if not st or not st:IsA("UIStroke") then
		if st then
			st:Destroy()
		end
		st = stroke(button, COL.cyan, 1.6, 0.14, "Stroke")
	end
	st.Color = COL.cyan
	st.Thickness = 1.6
	st.Transparency = 0.14
	local grad = button:FindFirstChild("Gradient")
	if not grad or not grad:IsA("UIGradient") then
		if grad then
			grad:Destroy()
		end
		grad = gradient(button, COL.raised, COL.inner, "Gradient", 90)
	end
	ticks(button, COL.cyan)
end

-- Label + glyph children for a round touch button. The parent TextButton keeps Text = "".
local function addButtonFace(button, caption, glyphText, maxLabel)
	local oldLabel = button:FindFirstChild("Label")
	if oldLabel then
		oldLabel:Destroy()
	end
	local oldGlyph = button:FindFirstChild("Glyph")
	if oldGlyph then
		oldGlyph:Destroy()
	end
	button.Text = ""
	local glyph = new("TextLabel", button, "Glyph")
	glyph.BackgroundTransparency = 1
	glyph.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
	glyph.Position = roblox.UDim2.fromScale(0.5, 0.34)
	glyph.Size = roblox.UDim2.fromScale(0.52, 0.36)
	glyph.FontFace = FONT_BODY_BOLD
	glyph.Text = glyphText
	glyph.TextColor3 = COL.white
	glyph.TextScaled = true
	local glyphLimit = new("UITextSizeConstraint", glyph)
	glyphLimit.MaxTextSize = 22
	glyphLimit.MinTextSize = 10
	local label = new("TextLabel", button, "Label")
	label.BackgroundTransparency = 1
	label.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
	label.Position = roblox.UDim2.fromScale(0.5, 0.72)
	label.Size = roblox.UDim2.fromScale(0.84, 0.3)
	label.FontFace = FONT_HEADING
	label.Text = caption
	label.TextColor3 = COL.white
	label.TextScaled = true
	local limit = new("UITextSizeConstraint", label)
	limit.MaxTextSize = maxLabel or 12
	limit.MinTextSize = 12
end

-- ===== 1. GuiTheme and HudClient =====
replaceScript(ReplicatedStorage, "GuiTheme", "ModuleScript", fs.readFile(srcDir .. "/GuiTheme.luau"))
print("applied ReplicatedStorage.GuiTheme")

local hud = mustFind(StarterGui, "Hud")
for _, child in ipairs(hud:GetChildren()) do
	if child:IsA("GuiObject") then
		child:Destroy()
	end
end
replaceScript(hud, "HudClient", "LocalScript", fs.readFile(srcDir .. "/HudClient.luau"))
hud.IgnoreGuiInset = true
hud.ResetOnSpawn = false
hud.DisplayOrder = 20
hud.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
hud.Enabled = true
print("applied StarterGui.Hud.HudClient")

-- ===== 2. HatchGui: PULL button, progress ring and hints =====
local oldHatch = StarterGui:FindFirstChild("HatchGui")
if oldHatch then
	oldHatch:Destroy()
end
local hatchGui = new("ScreenGui", StarterGui, "HatchGui")
hatchGui.ResetOnSpawn = false
hatchGui.IgnoreGuiInset = true
hatchGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
hatchGui.Enabled = true

local stealShadow = new("Frame", hatchGui, "StealShadow")
stealShadow.AnchorPoint = roblox.Vector2.new(1, 1)
stealShadow.Position = roblox.UDim2.new(1, -14, 1, -170)
stealShadow.Size = roblox.UDim2.fromOffset(88, 88)
stealShadow.BackgroundColor3 = COL.shadow
stealShadow.BackgroundTransparency = 0.5
stealShadow.BorderSizePixel = 0
corner(stealShadow, 26)

local stealButton = new("TextButton", hatchGui, "StealButton")
stealButton.AnchorPoint = roblox.Vector2.new(1, 1)
stealButton.Position = roblox.UDim2.new(1, -14, 1, -176)
stealButton.Size = roblox.UDim2.fromOffset(88, 88)
stealButton.BackgroundColor3 = COL.card
stealButton.BackgroundTransparency = 0
stealButton.BorderSizePixel = 0
stealButton.Text = "PULL"
stealButton.TextColor3 = COL.white
stealButton.FontFace = FONT_HEADING
stealButton.TextSize = 18
stealButton.AutoButtonColor = false
stealButton.Active = true
stealButton.Visible = false
corner(stealButton, CORNER)
stroke(stealButton, COL.cyan, 1.6, 0.14, "Stroke")
gradient(stealButton, COL.raised, COL.inner, "Gradient", 90)
ticks(stealButton, COL.cyan)
addButtonFace(stealButton, "PULL", "✋", 14)

local ringRoot = new("Frame", hatchGui, "RingRoot")
ringRoot.AnchorPoint = roblox.Vector2.new(0.5, 1)
ringRoot.Position = roblox.UDim2.new(0.5, 0, 1, -360)
ringRoot.Size = roblox.UDim2.fromOffset(124, 124)
ringRoot.BackgroundTransparency = 1
ringRoot.BorderSizePixel = 0
ringRoot.Visible = false

local ringSprite = new("ImageLabel", ringRoot, "RingSprite")
ringSprite.Size = roblox.UDim2.fromScale(1, 1)
ringSprite.BackgroundTransparency = 1
ringSprite.Image = "rbxassetid://78527503737632"
ringSprite.ImageTransparency = 0.45
ringSprite.ScaleType = roblox.Enum.ScaleType.Fit
ringSprite.ZIndex = 1

for i = 1, 24 do
	local ang = (i - 1) / 24 * math.pi * 2
	local seg = new("Frame", ringRoot, "Seg" .. i)
	seg.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
	seg.Position = roblox.UDim2.fromOffset(62 + math.cos(ang) * 43, 62 + math.sin(ang) * 43)
	seg.Size = roblox.UDim2.fromOffset(6, 14)
	seg.Rotation = math.deg(ang) + 90
	seg.BackgroundColor3 = roblox.Color3.fromRGB(18, 40, 72)
	seg.BorderSizePixel = 0
	seg.ZIndex = 2
	corner(seg, 3)
end

local ringText = new("TextLabel", ringRoot, "RingText")
ringText.AnchorPoint = roblox.Vector2.new(0.5, 0.5)
ringText.Position = roblox.UDim2.fromScale(0.5, 0.5)
ringText.Size = roblox.UDim2.fromOffset(84, 34)
ringText.BackgroundTransparency = 1
ringText.Text = "E"
ringText.FontFace = FONT_HEADING
ringText.TextScaled = true
ringText.TextColor3 = COL.cyan
ringText.TextStrokeColor3 = COL.deep
ringText.TextStrokeTransparency = 0.25
ringText.ZIndex = 3
local ringLimit = new("UITextSizeConstraint", ringText)
ringLimit.MaxTextSize = 20
ringLimit.MinTextSize = 10

local stealHint = new("TextLabel", hatchGui, "StealHint")
stealHint.AnchorPoint = roblox.Vector2.new(0.5, 1)
stealHint.Position = roblox.UDim2.new(0.5, 0, 1, -364)
stealHint.Size = roblox.UDim2.fromOffset(340, 30)
stealHint.BackgroundTransparency = 1
stealHint.Text = ""
stealHint.FontFace = FONT_BODY_BOLD
stealHint.TextScaled = true
stealHint.TextColor3 = COL.cyan
stealHint.TextStrokeColor3 = COL.deep
stealHint.TextStrokeTransparency = 0.15
stealHint.ZIndex = 5
stealHint.Visible = false
local stealHintLimit = new("UITextSizeConstraint", stealHint)
stealHintLimit.MaxTextSize = 15
stealHintLimit.MinTextSize = 9

local placeHint = new("TextLabel", hatchGui, "PlaceHint")
placeHint.AnchorPoint = roblox.Vector2.new(0.5, 0)
placeHint.Position = roblox.UDim2.new(0.5, 0, 0, 120)
placeHint.Size = roblox.UDim2.fromOffset(340, 42)
placeHint.BackgroundColor3 = COL.mid
placeHint.BackgroundTransparency = 0.08
placeHint.BorderSizePixel = 0
placeHint.Text = ""
placeHint.FontFace = FONT_BODY_BOLD
placeHint.TextScaled = true
placeHint.TextColor3 = roblox.Color3.fromRGB(226, 240, 255)
placeHint.Visible = false
corner(placeHint, CORNER)
stroke(placeHint, COL.cyan, 1.4, 0.14, "Stroke")
gradient(placeHint, COL.mid, COL.deep, "Gradient", 90)
ticks(placeHint, COL.cyan)
local placeLimit = new("UITextSizeConstraint", placeHint)
placeLimit.MaxTextSize = 14
placeLimit.MinTextSize = 12
print("applied StarterGui.HatchGui (StealButton, RingRoot, StealHint, PlaceHint)")

-- ===== 3. TreadmillGui: TRAIN button =====
local oldTread = StarterGui:FindFirstChild("TreadmillGui")
if oldTread then
	oldTread:Destroy()
end
local treadGui = new("ScreenGui", StarterGui, "TreadmillGui")
treadGui.ResetOnSpawn = false
treadGui.IgnoreGuiInset = true
treadGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
treadGui.Enabled = true

local trainShadow = new("Frame", treadGui, "TrainShadow")
trainShadow.AnchorPoint = roblox.Vector2.new(1, 1)
trainShadow.Position = roblox.UDim2.new(1, -110, 1, -170)
trainShadow.Size = roblox.UDim2.fromOffset(88, 88)
trainShadow.BackgroundColor3 = COL.shadow
trainShadow.BackgroundTransparency = 0.5
trainShadow.BorderSizePixel = 0
corner(trainShadow, 26)

local trainButton = new("TextButton", treadGui, "TrainButton")
trainButton.AnchorPoint = roblox.Vector2.new(1, 1)
trainButton.Position = roblox.UDim2.new(1, -110, 1, -176)
trainButton.Size = roblox.UDim2.fromOffset(88, 88)
trainButton.BackgroundColor3 = COL.mid
trainButton.BackgroundTransparency = 0
trainButton.BorderSizePixel = 0
trainButton.Text = "TRAIN"
trainButton.TextColor3 = COL.white
trainButton.FontFace = FONT_HEADING
trainButton.TextSize = 16
trainButton.AutoButtonColor = false
trainButton.Active = true
trainButton.Visible = false
corner(trainButton, CORNER)
stroke(trainButton, COL.cyan, 1.6, 0.14, "Stroke")
gradient(trainButton, COL.teal, COL.tealDeep, "Gradient", 90)
ticks(trainButton, COL.cyan)
addButtonFace(trainButton, "TRAIN", "🏃", 13)
print("applied StarterGui.TreadmillGui (TrainButton)")

-- ===== 4. MovementGui: restyle SPRINT, SLIDE, DODGE in place =====
local moveGui = StarterGui:FindFirstChild("MovementGui")
if moveGui then
	moveGui.ResetOnSpawn = false
	moveGui.IgnoreGuiInset = true
	moveGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
	local layout = {
		SprintButton = { caption = "SPRINT", glyph = "»", offsetX = -14, order = 3 },
		SlideButton = { caption = "SLIDE", glyph = "▼", offsetX = -88, order = 2 },
		DodgeButton = { caption = "DODGE", glyph = "✦", offsetX = -162, order = 1 },
	}
	for name, info in pairs(layout) do
		local b = moveGui:FindFirstChild(name)
		if b and b:IsA("TextButton") then
			b.AnchorPoint = roblox.Vector2.new(1, 1)
			b.Position = roblox.UDim2.new(1, info.offsetX, 1, -272)
			b.Size = roblox.UDim2.fromOffset(68, 68)
			glassify(b)
			addButtonFace(b, info.caption, info.glyph, 10)
		else
			print("warning: MovementGui." .. name .. " not found")
		end
	end
	print("applied StarterGui.MovementGui (restyled SPRINT, SLIDE, DODGE)")
else
	print("warning: StarterGui.MovementGui not found")
end

-- ===== 5. Patch MovementClient paintButton (idle navy glass, coloured when active) =====
local movementClient = mustFind(StarterPlayerScripts, "MovementClient")
patchText(
	movementClient,
	"\tbutton.BackgroundColor3 = active and activeColor or Color3.fromRGB(28, 32, 46)",
	"\t-- GUI polish: navy glass idle, coloured glass when active\n"
		.. "\tbutton.BackgroundColor3 = active and activeColor or Color3.fromRGB(10, 25, 50)\n"
		.. "\tlocal buttonGrad = button:FindFirstChild(\"Gradient\")\n"
		.. "\tif buttonGrad and buttonGrad:IsA(\"UIGradient\") then\n"
		.. "\t\tlocal top = if active then activeColor else Color3.fromRGB(24, 52, 96)\n"
		.. "\t\tbuttonGrad.Color = ColorSequence.new(top, Color3.fromRGB(6, 20, 42))\n"
		.. "\tend",
	"-- GUI polish: navy glass idle",
	"MovementClient.paintButton glass colours"
)

-- ===== 6. Patch HatchClient countdown font =====
local hatchClient = mustFind(StarterPlayerScripts, "HatchClient")
patchText(
	hatchClient,
	"\tcountLabel.Font = Enum.Font.GothamBold",
	"\t-- GUI polish: heading font\n"
		.. "\tcountLabel.FontFace = Font.new(\"rbxasset://fonts/families/Michroma.json\", Enum.FontWeight.Regular)",
	"-- GUI polish: heading font",
	"HatchClient countdown font"
)

-- ===== 7. Patch TreadmillClient billboard title, info and bar fonts =====
local treadmillClient = mustFind(StarterPlayerScripts, "TreadmillClient")
patchText(
	treadmillClient,
	"\ttitle.Font = Enum.Font.GothamBlack",
	"\t-- GUI polish: title font\n"
		.. "\ttitle.FontFace = Font.new(\"rbxasset://fonts/families/Michroma.json\", Enum.FontWeight.Regular)",
	"-- GUI polish: title font",
	"TreadmillClient billboard title font"
)
patchText(
	treadmillClient,
	"\tinfo.Font = Enum.Font.GothamBold",
	"\t-- GUI polish: info font\n"
		.. "\tinfo.FontFace = Font.new(\"rbxassetid://12187375422\", Enum.FontWeight.SemiBold)",
	"-- GUI polish: info font",
	"TreadmillClient billboard info font"
)
patchText(
	treadmillClient,
	"\tbarText.Font = Enum.Font.GothamBlack",
	"\t-- GUI polish: bar font\n"
		.. "\tbarText.FontFace = Font.new(\"rbxasset://fonts/families/Michroma.json\", Enum.FontWeight.Regular)",
	"-- GUI polish: bar font",
	"TreadmillClient billboard bar font"
)

-- ===== 8. Save =====
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
