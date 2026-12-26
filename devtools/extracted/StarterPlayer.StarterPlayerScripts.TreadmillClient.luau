-- V82 wiring: treadmill plate, speed ring and helper station art. See docs/UI_WIRE_V82.md.
-- TreadmillClient: visuals and input for the per-plot treadmills.
-- Belt slats, side strips, speed lines and the number plate follow the treadmill Level attribute.
-- Hold E (PC) or hold the TRAIN touch button while standing on your own treadmill to train Speed.
-- The train bar above the treadmill follows the server's Training and TrainProgress attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FirstHelpLogic = require(ReplicatedStorage:WaitForChild("FirstHelpLogic"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local PlotMachineLogic = require(ReplicatedStorage:WaitForChild("PlotMachineLogic"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrainTreadmill = Remotes:WaitForChild("TrainTreadmill")
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local treadGui = playerGui:WaitForChild("TreadmillGui", 10)
local plotYard = Workspace:WaitForChild("MapAdditions"):WaitForChild("PlotYard")

-- ===== V82 world sign art (0.82.0) =====
local WHITE = Color3.fromRGB(240, 248, 255)
-- 9-slice frames, chip tiles and icons from assets/ui_v81 for the world signs. Every lookup goes
-- through GuiTheme (imageUrl, slice, Art.Wire). While an id is 0 each helper returns nil and the
-- sign keeps its vector look.
local W82 = (function()
	local fallback = {
		wire = nil,
		url = function()
			return ""
		end,
		frame = function()
			return nil
		end,
		icon = function()
			return nil
		end,
		tile = function()
			return nil
		end,
	}
	local ok, theme = pcall(require, ReplicatedStorage:WaitForChild("GuiTheme"))
	if not ok or type(theme) ~= "table" or type(theme.imageUrl) ~= "function" then
		return fallback
	end
	local art = theme.Art
	local wire = if art then art.Wire else nil
	if not wire then
		return fallback
	end
	local kit = { wire = wire }

	local function sliceRect(name)
		local s = theme.slice(name)
		if not s then
			return nil
		end
		return Rect.new(s.center[1], s.center[2], s.center[3], s.center[4])
	end

	-- Roblox image URL for an asset stem; "" while the id is 0.
	function kit.url(name)
		if type(name) ~= "string" then
			return ""
		end
		return theme.imageUrl(name)
	end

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
	end

	-- 9-slice image child over an existing sign frame. nil while the id is 0.
	function kit.frame(frame, name)
		local url = kit.url(name)
		if url == "" then
			return nil
		end
		local prev = frame:FindFirstChild("W82Art")
		if prev then
			if prev:GetAttribute("Asset") == name and prev.Image == url then
				return prev
			end
			prev:Destroy()
		end
		local img = Instance.new("ImageLabel")
		img.Name = "W82Art"
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Image = url
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = sliceRect(name)
		img.Position = UDim2.fromOffset(0, 0)
		img.Size = UDim2.fromScale(1, 1)
		img.ZIndex = 0
		img.Parent = frame
		img:SetAttribute("Asset", name)
		quiet(frame)
		frame:SetAttribute("W82Art", name)
		return img
	end

	-- Square icon image; nil while the id is 0.
	function kit.icon(parent, name, pos, size, tint, zIndex, anchor)
		local url = kit.url(name)
		if url == "" then
			return nil
		end
		local img = Instance.new("ImageLabel")
		img.Name = "W82Icon"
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

	-- Chip tile: a square Frame with the chip 9-slice and one icon. nil while chip or icon id is 0.
	function kit.tile(parent, name, iconName, pos, size, tint, zIndex)
		if not parent or kit.url(iconName) == "" or kit.url(wire.Frame.chip) == "" then
			return nil
		end
		local old = parent:FindFirstChild(name)
		if old then
			return old
		end
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Position = pos
		f.Size = size
		f.ZIndex = zIndex or 2
		f.Parent = parent
		kit.frame(f, wire.Frame.chip)
		kit.icon(f, iconName, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.62), tint or WHITE, (zIndex or 2) + 1)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.Name = "Square"
		ratio.AspectRatio = 1
		ratio.Parent = f
		return f
	end

	return kit
end)()

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)

local CYAN = Color3.fromRGB(0, 212, 255)
local BLUE = Color3.fromRGB(30, 144, 255)
local DEEP_NAVY = Color3.fromRGB(5, 20, 40)
local MUTED = Color3.fromRGB(142, 172, 208)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local BODY_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)

local function formatNumber(n)
	n = tonumber(n) or 0
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n))
end

-- ===== Number plate, train bar and hint above each plot treadmill =====
local function makeBillboard(model)
	local anchor = model:FindFirstChild("PlateAnchor") or model:FindFirstChild("TreadmillDeck") or model:FindFirstChild("Belt") or model.PrimaryPart
	if not anchor then
		return nil
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "TreadmillPlate"
	bb.Adornee = anchor
	bb.Size = UDim2.fromScale(6.2, 2.3)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 80
	bb.LightInfluence = 0
	bb.Parent = model

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = DEEP_NAVY
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = 1.6
	stroke.Transparency = 0.15
	stroke.Parent = panel
	-- V82 art: panel_frame 9-slice + chip tile with the speed icon (vector glass stays while the id is 0).
	W82.frame(panel, W82.wire and W82.wire.Frame.panel)
	W82.tile(panel, "W82Chip", "speed", UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.1, 0.26), CYAN, 3)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.19)
	title.Size = UDim2.fromScale(0.94, 0.34)
	-- GUI polish: title font
	title.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(235, 248, 255)
	title.Text = "TREADMILL  LV 0"
	title.Parent = panel
	local titleStroke = Instance.new("UIStroke")
	titleStroke.Color = DEEP_NAVY
	titleStroke.Thickness = 1.4
	titleStroke.Transparency = 0.25
	titleStroke.Parent = title

	local info = Instance.new("TextLabel")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.AnchorPoint = Vector2.new(0.5, 0.5)
	info.Position = UDim2.fromScale(0.5, 0.47)
	info.Size = UDim2.fromScale(0.94, 0.24)
	-- GUI polish: info font
	info.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
	info.TextScaled = true
	info.TextColor3 = CYAN
	info.Text = ""
	info.Parent = panel

	local barBack = Instance.new("Frame")
	barBack.Name = "BarBack"
	barBack.AnchorPoint = Vector2.new(0.5, 0.5)
	barBack.Position = UDim2.fromScale(0.5, 0.79)
	barBack.Size = UDim2.fromScale(0.88, 0.2)
	barBack.BackgroundColor3 = Color3.fromRGB(10, 25, 50)
	barBack.BorderSizePixel = 0
	barBack.Visible = false
	barBack.Parent = panel
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 6)
	barCorner.Parent = barBack
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = CYAN
	barStroke.Thickness = 1
	barStroke.Transparency = 0.2
	barStroke.Parent = barBack
	W82.frame(barBack, W82.wire and W82.wire.Bars.track)

	local barFill = Instance.new("Frame")
	barFill.Name = "BarFill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = barFill
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(CYAN, BLUE)
	grad.Parent = barFill
	W82.frame(barFill, W82.wire and W82.wire.Bars.fill)
	if barFill:FindFirstChild("W82Art") then
		grad.Enabled = false
	end

	local barText = Instance.new("TextLabel")
	barText.Name = "BarText"
	barText.BackgroundTransparency = 1
	barText.Size = UDim2.fromScale(1, 1)
	-- GUI polish: bar font
	barText.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
	barText.TextScaled = true
	barText.TextColor3 = Color3.fromRGB(245, 252, 255)
	barText.Text = "0%"
	barText.ZIndex = 2
	barText.Parent = barBack

	return { billboard = bb, panel = panel, title = title, info = info, barBack = barBack, barFill = barFill, barText = barText }
end

-- Navy glass plate for the Speed ring and the Helper Station; same style as the treadmill plate.
local function makeMachineBoard(parent, anchor, name, sizeX, sizeY, offsetY, rowDefs)
	if not (anchor and anchor:IsA("BasePart")) then
		return nil
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Adornee = anchor
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.Size = UDim2.fromScale(sizeX, sizeY)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 80
	bb.LightInfluence = 0
	bb.Parent = parent
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = DEEP_NAVY
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = 1.4
	stroke.Transparency = 0.16
	stroke.Parent = panel
	-- V82 art: panel_frame 9-slice + chip tile (speed ring: speed icon, helper station: star icon).
	W82.frame(panel, W82.wire and W82.wire.Frame.panel)
	local tileIcon = if name == "SpeedRingLabel" then "speed" else "star"
	W82.tile(panel, "W82Chip", tileIcon, UDim2.fromScale(0.03, 0.08), UDim2.fromScale(0.13, 0.22), CYAN, 3)
	local labels = {}
	for _, row in ipairs(rowDefs) do
		local label = Instance.new("TextLabel")
		label.Name = row.Name
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, row.Y)
		label.Size = UDim2.fromScale(0.94, row.H)
		label.FontFace = row.Font
		label.TextScaled = true
		label.TextColor3 = row.Color
		label.Text = ""
		label.Parent = panel
		labels[row.Name] = label
	end
	return { billboard = bb, labels = labels }
end

-- ===== Collect the 5 plot treadmills =====
-- Each plot's Treadmill model is either the plain-part one (TreadmillDeck + Slat1..6) or the real uploaded
-- model (Belt + BeltSlat1..6) that PropServer swaps in at runtime. Plot child changes re-register the visuals.
local treadmills = {}

local function registerTreadmill(i, model)
	local prev = treadmills[i]
	if prev and prev.model == model then
		return prev
	end
	if prev and prev.ui and prev.ui.billboard then
		prev.ui.billboard:Destroy()
	end
	treadmills[i] = nil
	if not (model and model:IsA("Model")) then
		return nil
	end
	local isReal = model:FindFirstChild("Belt") ~= nil and model:FindFirstChild("BeltSlat1") ~= nil
	local deck
	if isReal then
		deck = model:FindFirstChild("Belt")
	else
		deck = model:FindFirstChild("TreadmillDeck") or model:FindFirstChild("Belt") or model:FindFirstChild("DeckFrame")
	end
	local deckCF = if deck then deck.CFrame else CFrame.new()
	local tm = {
		plot = i,
		model = model,
		deck = deck,
		deckCF = deckCF,
		-- World direction of the model's local +Z (the belt run direction), so a turned treadmill scrolls correctly.
		axis = deckCF:VectorToWorldSpace(Vector3.new(0, 0, 1)),
		slats = {},
		strips = {},
		lines = {},
		level = -1,
		look = nil,
		ui = makeBillboard(model),
		-- Real model: 6 belt slats 0.5 apart on a 3.0 stud loop around the Belt centre.
		-- Plain-part fallback: 4 slats 1.9 apart on the 7.6 stud loop around TreadmillDeck.
		spacing = if isReal then 0.5 else 1.9,
		span = if isReal then 3.0 else 7.6,
	}
	for _, c in ipairs(model:GetChildren()) do
		if c:IsA("BasePart") then
			local slatIdx = tonumber(string.match(c.Name, "^Slat(%d+)$") or string.match(c.Name, "^BeltSlat(%d+)$"))
			local lineIdx = tonumber(string.match(c.Name, "^SpeedLine(%d+)$"))
			local rel = deckCF:PointToObjectSpace(c.CFrame.Position)
			if slatIdx then
				if isReal then
					c.Anchored = true
				end
				local baseOff
				if isReal then
					-- Real slats start 0.22 studs behind the Belt centre (imported local z -1.48 .. +1.02).
					baseOff = (slatIdx - 1) * tm.spacing + 0.22
				else
					baseOff = ((rel.Z + tm.span / 2) % tm.span + tm.span) % tm.span
				end
				table.insert(tm.slats, {
					part = c,
					index = slatIdx,
					localX = rel.X,
					localY = rel.Y,
					baseOff = baseOff,
				})
			elseif c.Name == "ConsoleDisplay" or (not isReal and (c.Name == "SideStripL" or c.Name == "SideStripR")) then
				-- Both models follow the level glow on the console display. The real model has no plain side
				-- strips; its Tier1_..Tier3_ neon parts stay under TreadmillServer control so hidden tiers never flash.
				table.insert(tm.strips, c)
			elseif lineIdx and not isReal then
				table.insert(tm.lines, {
					part = c,
					index = lineIdx,
					localX = rel.X,
					localY = rel.Y,
					baseOff = (lineIdx - 1) * 1.7,
				})
			end
		end
	end
	table.sort(tm.slats, function(a, b)
		return a.index < b.index
	end)
	table.sort(tm.lines, function(a, b)
		return a.index < b.index
	end)
	treadmills[i] = tm
	return tm
end

local function bindPlot(i)
	local plot = plotYard:FindFirstChild("Plot" .. i)
	local model = plot and plot:FindFirstChild("Treadmill")
	local current = treadmills[i]
	if current and current.model == model then
		return
	end
	if model then
		registerTreadmill(i, model)
	elseif current then
		if current.ui and current.ui.billboard then
			current.ui.billboard:Destroy()
		end
		treadmills[i] = nil
	end
end

-- ===== Speed ring and Helper Station plates (same navy glass style as the treadmill plate) =====
local machineLabels = {}

local function destroyMachineLabels(i)
	local state = machineLabels[i]
	if not state then
		return
	end
	if state.speed and state.speed.billboard then
		state.speed.billboard:Destroy()
	end
	if state.helper and state.helper.billboard then
		state.helper.billboard:Destroy()
	end
	machineLabels[i] = nil
end

local function boardSet(board, key, value)
	local label = board.labels[key]
	if not label then
		return
	end
	local cache = board.cache
	if not cache then
		cache = {}
		board.cache = cache
	end
	if cache[key] == value then
		return
	end
	cache[key] = value
	label.Text = value
	label.Visible = value ~= ""
end

local function bindMachines(i)
	local plot = plotYard:FindFirstChild("Plot" .. i)
	if not plot then
		destroyMachineLabels(i)
		return
	end
	local ring = plot:FindFirstChild("SpeedRing")
	local ringGlow = ring and ring:FindFirstChild("RingGlow")
	local station = plot:FindFirstChild("HelperStation")
	local stationBase = station and station:FindFirstChild("Base")
	local state = machineLabels[i]
	if not state then
		state = {}
		machineLabels[i] = state
	end
	if state.speedModel ~= ring then
		if state.speed and state.speed.billboard then
			state.speed.billboard:Destroy()
		end
		state.speed = nil
		state.speedModel = ring
	end
	if ring and ringGlow and not state.speed then
		local size = PlotMachineLogic.Layout.Labels.SpeedSize
		state.speed = makeMachineBoard(ring, ringGlow, "SpeedRingLabel", size.X, size.Y, PlotMachineLogic.Layout.Labels.SpeedOffsetY, {
			{ Name = "Title", Y = 0.19, H = 0.30, Font = TITLE_FONT, Color = WHITE },
			{ Name = "Info", Y = 0.47, H = 0.24, Font = BODY_FONT, Color = CYAN },
			{ Name = "Hint", Y = 0.77, H = 0.16, Font = BODY_FONT, Color = MUTED },
		})
	end
	if state.helperModel ~= station then
		if state.helper and state.helper.billboard then
			state.helper.billboard:Destroy()
		end
		state.helper = nil
		state.helperModel = station
	end
	if station and stationBase and not state.helper then
		local size = PlotMachineLogic.Layout.Labels.HelperSize
		state.helper = makeMachineBoard(station, stationBase, "HelperStationLabel", size.X, size.Y, PlotMachineLogic.Layout.Labels.HelperOffsetY, {
			{ Name = "Title", Y = 0.14, H = 0.22, Font = TITLE_FONT, Color = CYAN },
			{ Name = "Now", Y = 0.36, H = 0.19, Font = BODY_FONT, Color = WHITE },
			{ Name = "Next", Y = 0.57, H = 0.19, Font = BODY_FONT, Color = WHITE },
			{ Name = "Add", Y = 0.80, H = 0.16, Font = BODY_FONT, Color = MUTED },
		})
	end
end

local watchedPlots = {}
local function watchPlot(i)
	local plot = plotYard:FindFirstChild("Plot" .. i)
	if not plot then
		return
	end
	bindPlot(i)
	bindMachines(i)
	if watchedPlots[i] == plot then
		return
	end
	watchedPlots[i] = plot
	plot.ChildAdded:Connect(function(child)
		if child.Name == "Treadmill" then
			bindPlot(i)
		elseif child.Name == "SpeedRing" or child.Name == "HelperStation" or child.Name == "HelperRing" then
			bindMachines(i)
		end
	end)
	plot.ChildRemoved:Connect(function(child)
		if child.Name == "Treadmill" then
			task.defer(bindPlot, i)
		elseif child.Name == "SpeedRing" or child.Name == "HelperStation" or child.Name == "HelperRing" then
			task.defer(bindMachines, i)
		end
	end)
end

for i = 1, GameConfig.PlotCount do
	watchPlot(i)
end
-- Plots can stream in after join on a slow phone: bind them when their model arrives.
plotYard.ChildAdded:Connect(function(child)
	local i = tonumber(string.match(child.Name, "^Plot(%d+)$"))
	if i and i >= 1 and i <= GameConfig.PlotCount then
		watchPlot(i)
	end
end)

-- ===== Input: hold E (PC) or hold the Train button (phone) =====
local trainButton = treadGui and treadGui:FindFirstChild("TrainButton")
local holding = false

local function ownTreadmill()
	local plotIndex = player:GetAttribute("PlotIndex")
	if type(plotIndex) ~= "number" or plotIndex <= 0 then
		return nil
	end
	return treadmills[plotIndex]
end

-- Text on the Speed ring and Helper Station follows the local player's own state on their plot,
-- and the plot treadmill / station attributes when they visit another plot.
local function refreshMachineLabels()
	local ownIndex = player:GetAttribute("PlotIndex")
	for i, state in pairs(machineLabels) do
		local ownPlot = ownIndex == i
		local speed = state.speed
		if speed and speed.billboard and speed.billboard.Parent then
			local tmModel = state.speedModel and state.speedModel.Parent and state.speedModel.Parent:FindFirstChild("Treadmill")
			local level, cost, gain
			if ownPlot and player:GetAttribute("OwnTreadmillLevel") ~= nil then
				level = tonumber(player:GetAttribute("OwnTreadmillLevel")) or 0
				cost = tonumber(player:GetAttribute("OwnTreadmillCost")) or 0
				gain = tonumber(player:GetAttribute("OwnTreadmillGain")) or 0
			else
				level = tonumber(tmModel and tmModel:GetAttribute("Level")) or 0
				cost = tonumber(tmModel and tmModel:GetAttribute("NextCost")) or 0
				gain = tonumber(tmModel and tmModel:GetAttribute("NextGain")) or 0
			end
			local text = PlotMachineLogic.speedLabel(level, cost, gain)
			boardSet(speed, "Title", text.title)
			boardSet(speed, "Info", text.info)
			boardSet(speed, "Hint", text.hint)
		end
		local helper = state.helper
		if helper and helper.billboard and helper.billboard.Parent then
			local text
			if ownPlot then
				text = PlotMachineLogic.helperLabel(tonumber(player:GetAttribute("HelperTier")) or 0, GameConfig.Helpers)
			else
				local station = state.helperModel
				text = PlotMachineLogic.visitorHelperLabel(tonumber(station and station:GetAttribute("Tier")) or 0, GameConfig.Helpers)
			end
			boardSet(helper, "Title", text.title)
			boardSet(helper, "Now", text.nowLine)
			boardSet(helper, "Next", text.nextLine)
			boardSet(helper, "Add", text.addLine)
		end
	end
end

local function standingOnOwn()
	local tm = ownTreadmill()
	if not tm or not tm.deck then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return false
	end
	local dp = tm.deck.Position
	local _, ry = tm.deck.CFrame:ToOrientation()
	local topY = dp.Y + tm.deck.Size.Y / 2
	return GameLogic.onTreadmillDeck(hrp.Position.X - dp.X, hrp.Position.Z - dp.Z, hrp.Position.Y, topY, math.deg(ry))
end

local function startHold()
	if holding then
		return
	end
	if not standingOnOwn() then
		return
	end
	holding = true
	TrainTreadmill:FireServer(true)
end

local function stopHold()
	if not holding then
		return
	end
	holding = false
	TrainTreadmill:FireServer(false)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard and GameLogic.isTreadmillKey(input.KeyCode.Name) then
		startHold()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Keyboard and GameLogic.isTreadmillKey(input.KeyCode.Name) then
		stopHold()
	end
end)

if trainButton then
	trainButton.Visible = false
	trainButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			pcall(function()
				AudioController.playUI("ui_click")
			end)
			startHold()
		end
	end)
	trainButton.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			stopHold()
		end
	end)
end

player.CharacterAdded:Connect(function()
	stopHold()
end)
player.CharacterRemoving:Connect(function()
	stopHold()
end)

-- ===== Per-frame visuals and throttled UI refresh =====
local clock = 0
local uiAccum = 1
local visualAccum = 1
local VISUAL_STEP = 1 / 30
local VISUAL_RANGE = 90

-- 0.44.0 perf pass: 30 Hz timer instead of a per-frame Heartbeat connection.
task.spawn(function()
	while true do
		local dt = VISUAL_STEP
		clock += dt
	uiAccum += dt
	visualAccum += dt
	local refreshUi = uiAccum >= 0.08
	if refreshUi then
		uiAccum = 0
	end
	local stepVisual = visualAccum >= VISUAL_STEP
	if stepVisual then
		visualAccum %= VISUAL_STEP
	end
	local own = ownTreadmill()
	local standing = standingOnOwn()
	if holding and not standing then
		stopHold()
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local rootPos = if root then root.Position else nil

	for i, tm in pairs(treadmills) do
		local model = tm.model
		if not model.Parent then
			if tm.ui and tm.ui.billboard then
				tm.ui.billboard:Destroy()
			end
			treadmills[i] = nil
		else
			local level = tonumber(model:GetAttribute("Level")) or 0
			if level ~= tm.level then
				tm.level = level
				tm.look = GameLogic.treadmillLook(level)
				local look = tm.look
				if look then
					-- Glowing side strips and speed lines only change with the level.
					local stripColor = Color3.fromRGB(look.stripColor.r, look.stripColor.g, look.stripColor.b)
					for _, strip in ipairs(tm.strips) do
						strip.Color = stripColor
						strip.Transparency = look.stripTransparency
					end
					for _, line in ipairs(tm.lines) do
						line.part.Transparency = (line.index <= look.speedLines) and 0.35 or 1
					end
				end
			end
			local look = tm.look
			-- Animate only the treadmill you are near, at 30 Hz: far plots do no frame work.
			local near = rootPos ~= nil and tm.deck ~= nil and (tm.deck.Position - rootPos).Magnitude <= VISUAL_RANGE
			if look and near and stepVisual then
				-- Belt slats scroll toward the front of the treadmill; faster with each level.
				local shift = (clock * look.beltSpeed) % tm.span
				local deckCF = tm.deckCF
				for _, slat in ipairs(tm.slats) do
					local off = (slat.baseOff + shift) % tm.span - tm.span / 2
					slat.part.CFrame = deckCF:PointToWorldSpace(Vector3.new(slat.localX, slat.localY, off))
				end
				-- Speed lines appear beside the rails from level 2 up.
				if look.speedLines > 0 then
					local lineSpeed = 6 + look.beltSpeed * 1.4
					local lineSpan = 11
					for _, line in ipairs(tm.lines) do
						if line.index <= look.speedLines then
							local off = ((line.baseOff + clock * lineSpeed) % lineSpan) - lineSpan / 2
							line.part.CFrame = deckCF:PointToWorldSpace(Vector3.new(line.localX, line.localY, off))
						end
					end
				end
				end
			if refreshUi and tm.ui then
				local training = model:GetAttribute("Training") == true
				local progress = math.clamp(tonumber(model:GetAttribute("TrainProgress")) or 0, 0, 1)
				local ownPlot = own ~= nil and own.plot == i
				local infoText
				if ownPlot and training then
					local rate = tonumber(model:GetAttribute("TrainRate")) or 0
					infoText = "TRAINING  +" .. formatNumber(rate) .. " SPEED/s"
				elseif ownPlot then
					local keyText = if isTouchDevice then "TRAIN" else "HOLD " .. GameConfig.Treadmill.Key
					infoText = keyText .. " TO TRAIN"
				else
					local nextCost = tonumber(model:GetAttribute("NextCost")) or 0
					local nextGain = tonumber(model:GetAttribute("NextGain")) or 0
					if nextCost > 0 then
						infoText = "NEXT $" .. formatNumber(nextCost) .. "  +" .. nextGain .. " SPEED"
					else
						infoText = "MAX LEVEL"
					end
				end
				local cache = tm.uiCache
				if not cache then
					cache = {}
					tm.uiCache = cache
				end
				local titleText = "TREADMILL  LV " .. level
				if cache.title ~= titleText then
					cache.title = titleText
					tm.ui.title.Text = titleText
				end
				if cache.info ~= infoText then
					cache.info = infoText
					tm.ui.info.Text = infoText
				end
				if cache.barVisible ~= training then
					cache.barVisible = training
					tm.ui.barBack.Visible = training
				end
				if training then
					tm.ui.barFill.Size = UDim2.fromScale(progress, 1)
					local pctText = tostring(math.floor(progress * 100 + 0.5)) .. "%"
					if cache.pct ~= pctText then
						cache.pct = pctText
						tm.ui.barText.Text = pctText
					end
				end
			end
		end
	end

	if refreshUi then
		refreshMachineLabels()
	end

	if refreshUi and trainButton then
		-- 0.125.0 Fresh session stage 3: the TRY A STEAL popup hides TRAIN so nothing behind the card
		-- is tappable; the button returns from this same rule when the offer closes.
		local offerUp = FirstHelpLogic.stealOfferShowing(player:GetAttribute("StealOffer"), player:GetAttribute("GuideStep"))
		local showTrain = isTouchDevice and standing and not offerUp
		if trainButton.Visible ~= showTrain then
			trainButton.Visible = showTrain
		end
	end
		task.wait(dt)
	end
end)
