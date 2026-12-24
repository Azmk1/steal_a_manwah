-- apply_hudv2.luau: applies the 0.39.0 System Window HUD look to Place1.rbxl (headless, no Studio).
-- Run from devtools/:  lune run hudv2/apply_hudv2.luau            (dry run)
--                      lune run hudv2/apply_hudv2.luau --apply    (write the place)
-- Idempotent: a second --apply run changes nothing and does not rewrite the place.
--
-- Writes:
--   ReplicatedStorage.GuiTheme            (gui/GuiTheme.luau: Look, Type, buttonColors)
--   StarterGui.Hud.HudClient              (launchkit/HudClient.luau: shared helpers use GuiTheme.Look)
--   ReplicatedStorage.GameConfig          (tuning/GameConfig.luau: Version 0.39.0)
-- Rebuilds:
--   StarterGui.HatchGui                   (PULL, ring, hints in the new glass look)
--   StarterGui.TreadmillGui               (TRAIN in the new glass look)
-- Restyles in place:
--   StarterGui.MovementGui                (SPRINT, SLIDE, DODGE in the new glass look)
-- Look spec: docs/HUD_LOOK.md.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	end
end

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

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

local changes = 0

local function writeSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

writeSource(mustFind(ReplicatedStorage, "GuiTheme"), "gui/GuiTheme.luau")
writeSource(mustFind(Hud, "HudClient"), "launchkit/HudClient.luau")
writeSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")

-- ===== Palette and fonts for the static touch GUIs (docs/HUD_LOOK.md) =====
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
	c.CornerRadius = roblox.UDim.new(0, radius or CORNER)
	return c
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

-- Navy glass surface for the static touch buttons: sharp corner, cyan hairline, ticks.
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
	button:SetAttribute("LookState", "normal")
end

-- Label + glyph children for a square touch button. The parent TextButton keeps Text = "".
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
	glyphLimit.MinTextSize = 12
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

local lookDone = ReplicatedStorage:GetAttribute("HudLookVersion") == "0.39.0"
if not lookDone then
	-- ===== HatchGui: PULL button, progress ring and hints =====
	do
		local oldHatch = StarterGui:FindFirstChild("HatchGui")
		local sameName = oldHatch ~= nil and oldHatch:FindFirstChild("StealButton") ~= nil
		if oldHatch and not sameName then
			oldHatch:Destroy()
			oldHatch = nil
		end
		local hatchGui = oldHatch
		if not hatchGui then
			changes += 1
			print((if apply then "created " else "would create ") .. "StarterGui.HatchGui")
			if not apply then
				hatchGui = nil
			else
				hatchGui = new("ScreenGui", StarterGui, "HatchGui")
			end
		end
		if hatchGui then
			if hatchGui.DisplayOrder ~= 18 then
				changes += 1
				hatchGui.DisplayOrder = 18
			end
			hatchGui.ResetOnSpawn = false
			hatchGui.IgnoreGuiInset = true
			hatchGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
			hatchGui.Enabled = true
			for _, child in ipairs(hatchGui:GetChildren()) do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			local stealShadow = new("Frame", hatchGui, "StealShadow")
			stealShadow.AnchorPoint = roblox.Vector2.new(1, 1)
			stealShadow.Position = roblox.UDim2.new(1, -14, 1, -170)
			stealShadow.Size = roblox.UDim2.fromOffset(88, 88)
			stealShadow.BackgroundColor3 = COL.shadow
			stealShadow.BackgroundTransparency = 0.45
			stealShadow.BorderSizePixel = 0
			corner(stealShadow, CORNER)

			local stealButton = new("TextButton", hatchGui, "StealButton")
			stealButton.AnchorPoint = roblox.Vector2.new(1, 1)
			stealButton.Position = roblox.UDim2.new(1, -14, 1, -176)
			stealButton.Size = roblox.UDim2.fromOffset(88, 88)
			stealButton.BackgroundColor3 = COL.card
			stealButton.BackgroundTransparency = 0.04
			stealButton.BorderSizePixel = 0
			stealButton.Text = ""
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
				corner(seg, 2)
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
			ringLimit.MinTextSize = 12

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
			stealHintLimit.MinTextSize = 12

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
			changes += 1
			print((if apply then "applied " else "would apply ") .. "StarterGui.HatchGui (System Window look)")
		end
	end

	-- ===== TreadmillGui: TRAIN button =====
	do
		local oldTread = StarterGui:FindFirstChild("TreadmillGui")
		local sameName = oldTread ~= nil and oldTread:FindFirstChild("TrainButton") ~= nil
		if oldTread and not sameName then
			oldTread:Destroy()
			oldTread = nil
		end
		local treadGui = oldTread
		if not treadGui then
			changes += 1
			print((if apply then "created " else "would create ") .. "StarterGui.TreadmillGui")
			if apply then
				treadGui = new("ScreenGui", StarterGui, "TreadmillGui")
			end
		end
		if treadGui then
			if treadGui.DisplayOrder ~= 18 then
				changes += 1
				treadGui.DisplayOrder = 18
			end
			treadGui.ResetOnSpawn = false
			treadGui.IgnoreGuiInset = true
			treadGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
			treadGui.Enabled = true
			for _, child in ipairs(treadGui:GetChildren()) do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			local trainShadow = new("Frame", treadGui, "TrainShadow")
			trainShadow.AnchorPoint = roblox.Vector2.new(1, 1)
			trainShadow.Position = roblox.UDim2.new(1, -110, 1, -170)
			trainShadow.Size = roblox.UDim2.fromOffset(88, 88)
			trainShadow.BackgroundColor3 = COL.shadow
			trainShadow.BackgroundTransparency = 0.45
			trainShadow.BorderSizePixel = 0
			corner(trainShadow, CORNER)

			local trainButton = new("TextButton", treadGui, "TrainButton")
			trainButton.AnchorPoint = roblox.Vector2.new(1, 1)
			trainButton.Position = roblox.UDim2.new(1, -110, 1, -176)
			trainButton.Size = roblox.UDim2.fromOffset(88, 88)
			trainButton.BackgroundColor3 = COL.mid
			trainButton.BackgroundTransparency = 0.04
			trainButton.BorderSizePixel = 0
			trainButton.Text = ""
			trainButton.AutoButtonColor = false
			trainButton.Active = true
			trainButton.Visible = false
			corner(trainButton, CORNER)
			stroke(trainButton, COL.cyan, 1.6, 0.14, "Stroke")
			gradient(trainButton, COL.teal, COL.tealDeep, "Gradient", 90)
			ticks(trainButton, COL.cyan)
			addButtonFace(trainButton, "TRAIN", "🏃", 13)
			changes += 1
			print((if apply then "applied " else "would apply ") .. "StarterGui.TreadmillGui (System Window look)")
		end
	end

	-- ===== MovementGui: restyle SPRINT, SLIDE, DODGE in place =====
	local moveGui = StarterGui:FindFirstChild("MovementGui")
	if moveGui then
		moveGui.DisplayOrder = 18
		moveGui.ResetOnSpawn = false
		moveGui.IgnoreGuiInset = true
		moveGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
		local layout = {
			SprintButton = { caption = "SPRINT", glyph = "»" },
			SlideButton = { caption = "SLIDE", glyph = "▼" },
			DodgeButton = { caption = "DODGE", glyph = "✦" },
		}
		for name, info in pairs(layout) do
			local b = moveGui:FindFirstChild(name)
			if b and b:IsA("TextButton") then
				glassify(b)
				addButtonFace(b, info.caption, info.glyph, 12)
			else
				print("warning: MovementGui." .. name .. " not found")
			end
		end
		changes += 1
		print((if apply then "restyled " else "would restyle ") .. "StarterGui.MovementGui")
	else
		print("warning: StarterGui.MovementGui not found")
	end
end

local marker = ReplicatedStorage:GetAttribute("HudLookVersion")
if marker ~= "0.39.0" then
	changes += 1
	print((if apply then "set " else "would set ") .. "ReplicatedStorage HudLookVersion = 0.39.0")
	if apply then
		ReplicatedStorage:SetAttribute("HudLookVersion", "0.39.0")
	end
end

if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end
if changes == 0 then
	print("already applied: System Window look 0.39.0 is in " .. placePath)
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s))")
