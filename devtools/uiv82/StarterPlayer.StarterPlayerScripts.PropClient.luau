-- V82 wiring: world sign art (gate, gate prompt, altar, plot board, zone labels). See docs/UI_WIRE_V82.md.
-- PropClient: shows the player's current upgrade levels and next costs on the Upgrade Board model's
-- BoardScreen part through a phone-readable SurfaceGui. The text follows StateChanged and GetState
-- and is built by PropCatalog.boardText, so the board always matches the server's upgrade costs.
-- StarterPlayerScripts LocalScript (PropClient), started for every player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PropCatalog = require(ReplicatedStorage:WaitForChild("PropCatalog"))
local StateDelta = require(ReplicatedStorage:WaitForChild("StateDelta"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GetState = Remotes:WaitForChild("GetState")
local StateChangedEvent = Remotes:WaitForChild("StateChanged")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local mapAdditions = Workspace:WaitForChild("MapAdditions")

-- ===== V82 world sign art (0.82.0) =====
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

local BOARD_CONFIG = {
	order = GameConfig.UpgradeOrder,
	upgrades = GameConfig.Upgrades,
	maxLevel = GameConfig.MaxUpgradeLevel,
	treadmillMax = GameConfig.Treadmill.MaxLevel,
	rebirthBonus = GameConfig.RebirthIncomeBonus,
}

local NAVY = Color3.fromRGB(5, 20, 40)
local CYAN = Color3.fromRGB(0, 212, 255)
local WHITE = Color3.fromRGB(235, 248, 255)
local MINT = Color3.fromRGB(120, 255, 210)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local BODY_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
local BOLD_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)

-- BoardScreen is a 3.0 x 2.66 stud part; the canvas keeps that ratio (640 x 568 px at 3:1 stud-to-pixel).
local CANVAS_W = 640
local CANVAS_H = 568

local state = nil
local stateRequested = false
local lastBoardSig = nil
local screenPart = nil
local gui = nil

local function makeLabel(parent, name, position, size, font, color, align)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.FontFace = font
	label.TextColor3 = color
	label.TextScaled = true
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

local function makeDivider(parent, name, y)
	local line = Instance.new("Frame")
	line.Name = name
	line.Position = UDim2.fromOffset(32, y)
	line.Size = UDim2.fromOffset(CANVAS_W - 64, 3)
	line.BackgroundColor3 = CYAN
	line.BackgroundTransparency = 0.45
	line.BorderSizePixel = 0
	line.Parent = parent
	return line
end

local function buildGui()
	local old = playerGui:FindFirstChild("BoardScreenGui")
	if old then
		old:Destroy()
	end
	local surface = Instance.new("SurfaceGui")
	surface.Name = "BoardScreenGui"
	surface.Adornee = screenPart
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = UDim2.fromOffset(CANVAS_W, CANVAS_H)
	surface.AlwaysOnTop = false
	surface.LightInfluence = 0
	surface.ZOffset = 0.02

	local root = Instance.new("Frame")
	root.Name = "Backdrop"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = NAVY
	root.BackgroundTransparency = 0.04
	root.BorderSizePixel = 0
	root.Parent = surface
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = root
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = 3
	stroke.Transparency = 0.15
	stroke.Parent = root

	makeLabel(root, "Title", UDim2.fromOffset(32, 18), UDim2.fromOffset(CANVAS_W - 64, 62), TITLE_FONT, WHITE, Enum.TextXAlignment.Center)
	makeLabel(root, "Subtitle", UDim2.fromOffset(32, 82), UDim2.fromOffset(CANVAS_W - 64, 30), BODY_FONT, CYAN, Enum.TextXAlignment.Center)
	makeDivider(root, "DividerTop", 122)

	local order = BOARD_CONFIG.order or {}
	for i = 1, #order do
		local y = 134 + (i - 1) * 66
		makeLabel(root, "RowName" .. i, UDim2.fromOffset(32, y), UDim2.fromOffset(370, 58), BOLD_FONT, WHITE, Enum.TextXAlignment.Left)
		makeLabel(root, "RowCost" .. i, UDim2.fromOffset(404, y), UDim2.fromOffset(204, 58), BOLD_FONT, CYAN, Enum.TextXAlignment.Right)
	end

	local footY = 134 + #order * 66
	makeDivider(root, "DividerBottom", footY)
	makeLabel(root, "TreadmillLine", UDim2.fromOffset(32, footY + 8), UDim2.fromOffset(CANVAS_W - 64, 32), BODY_FONT, WHITE, Enum.TextXAlignment.Center)
	makeLabel(root, "RebirthLine", UDim2.fromOffset(32, footY + 42), UDim2.fromOffset(CANVAS_W - 64, 32), BODY_FONT, MINT, Enum.TextXAlignment.Center)
	makeLabel(root, "Hint", UDim2.fromOffset(32, CANVAS_H - 62), UDim2.fromOffset(CANVAS_W - 64, 44), BOLD_FONT, MINT, Enum.TextXAlignment.Center)

	surface.Parent = playerGui
	lastBoardSig = nil
	return surface
end

-- The plain HelperStand board labels can be older than GameConfig. Refresh them from the live
-- GameConfig.Helpers rows so the Editor price and income match the helper stand and the prompt.
local function updateHelperStandBoard()
	local info = PropCatalog.helperBoardText(nil, GameConfig)
	if #info.rows == 0 then
		return
	end
	local stand = mapAdditions:FindFirstChild("HelperStand")
	if not stand then
		return
	end
	for _, sg in ipairs(stand:GetDescendants()) do
		if sg:IsA("SurfaceGui") and sg.Name == "WindowGui" then
			local names, prices, incomes = {}, {}, {}
			for _, d in ipairs(sg:GetDescendants()) do
				if d:IsA("TextLabel") then
					if d.Name == "Name" then
						table.insert(names, d)
					elseif d.Name == "Price" then
						table.insert(prices, d)
					elseif d.Name == "Income" then
						table.insert(incomes, d)
					end
				end
			end
			local function sortByY(list)
				table.sort(list, function(a, b)
					local ay = a.Position.Y.Scale + a.Position.Y.Offset / 1000
					local by = b.Position.Y.Scale + b.Position.Y.Offset / 1000
					return ay < by
				end)
			end
			sortByY(names)
			sortByY(prices)
			sortByY(incomes)
			for i, row in ipairs(info.rows) do
				if names[i] then
					names[i].Text = row.name
				end
				if prices[i] then
					prices[i].Text = row.priceText
				end
				if incomes[i] then
					incomes[i].Text = row.incomeText
				end
			end
		end
	end
end

local function applyBoard()
	updateHelperStandBoard()
	if not gui or not gui.Parent then
		return
	end
	local root = gui:FindFirstChild("Backdrop")
	if not root then
		return
	end
	local data = PropCatalog.boardText(state, BOARD_CONFIG)
	-- Skip label writes when nothing the board shows has changed (coin/speed tick deltas never touch it).
	local sigParts = { data.title, data.subtitle, data.treadmillLine, data.rebirthLine, data.hint }
	for _, row in ipairs(data.rows) do
		table.insert(sigParts, row.name .. "|" .. row.levelText .. "|" .. row.costText)
	end
	local sig = table.concat(sigParts, "\n")
	if sig == lastBoardSig then
		return
	end
	lastBoardSig = sig
	local title = root:FindFirstChild("Title")
	if title then
		title.Text = data.title
	end
	local subtitle = root:FindFirstChild("Subtitle")
	if subtitle then
		subtitle.Text = data.subtitle
	end
	for i, row in ipairs(data.rows) do
		local nameLabel = root:FindFirstChild("RowName" .. i)
		if nameLabel then
			nameLabel.Text = row.name .. "  " .. row.levelText
		end
		local costLabel = root:FindFirstChild("RowCost" .. i)
		if costLabel then
			costLabel.Text = row.costText
			costLabel.TextColor3 = if row.maxed then MINT else CYAN
		end
	end
	local treadmillLine = root:FindFirstChild("TreadmillLine")
	if treadmillLine then
		treadmillLine.Text = data.treadmillLine
	end
	local rebirthLine = root:FindFirstChild("RebirthLine")
	if rebirthLine then
		rebirthLine.Text = data.rebirthLine
	end
	local hint = root:FindFirstChild("Hint")
	if hint then
		hint.Text = data.hint
	end
end

-- State arrives on join over StateChanged; ask GetState only if the board binds before that push lands.
local function ensureState()
	if state ~= nil or stateRequested then
		return
	end
	stateRequested = true
	task.spawn(function()
		local ok, s = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok and s and type(s) == "table" and not StateDelta.isDelta(s) then
			state = s
			applyBoard()
		end
	end)
end

local function findBoardScreen()
	local yard = mapAdditions:FindFirstChild("Yard")
	local props = yard and yard:FindFirstChild("Props")
	local board = props and props:FindFirstChild("UpgradeBoardModel")
	local screen = board and board:FindFirstChild("BoardScreen")
	if screen and screen:IsA("BasePart") then
		return screen
	end
	return nil
end

local function bindScreen()
	local part = findBoardScreen()
	if not part then
		return
	end
	if screenPart == part and gui and gui.Parent and gui.Adornee == part then
		return
	end
	screenPart = part
	if not gui or not gui.Parent then
		gui = buildGui()
	end
	if gui then
		gui.Adornee = screenPart
		applyBoard()
	end
	ensureState()
end

mapAdditions.DescendantAdded:Connect(function(d)
	if d.Name == "BoardScreen" and d:IsA("BasePart") then
		task.defer(bindScreen)
	elseif d.Name == "HelperStand" or d.Name == "WindowGui" then
		task.defer(updateHelperStandBoard)
	end
end)

StateChangedEvent.OnClientEvent:Connect(function(newState)
	if StateDelta.isDelta(newState) then
		return
	end
	state = newState
	stateRequested = true
	applyBoard()
end)


-- V82: world signs. One sign gets panel_frame on its window frame, panel_header on its top band,
-- accent_bar on its rule and a chip tile with an icon. Each sign is marked with a W82Art attribute
-- so a second call is a no-op.
local function w82Sign(window: Instance, iconName: string): boolean
	if not (window and W82.wire) or window:GetAttribute("W82Art") ~= nil then
		return false
	end
	if not W82.frame(window, W82.wire.Frame.panel) then
		return false
	end
	for _, side in ipairs({ "SideL", "SideR" }) do
		local bar = window:FindFirstChild(side)
		if bar and bar:IsA("Frame") then
			bar.BackgroundTransparency = 1
		end
	end
	local headBar = window:FindFirstChild("HeadBar")
	if headBar and headBar:IsA("Frame") then
		W82.frame(headBar, W82.wire.Frame.header)
	end
	local headerLine = window:FindFirstChild("HeaderLine")
	if headerLine and headerLine:IsA("Frame") then
		W82.frame(headerLine, W82.wire.Frame.accent)
	end
	local tile = W82.tile(window, "W82Chip", iconName, UDim2.fromScale(0.03, 0.12), UDim2.fromScale(0.11, 0.26), CYAN, 3)
	if tile then
		local zoneTag = window:FindFirstChild("ZoneTag")
		if zoneTag and zoneTag:IsA("TextLabel") then
			zoneTag.Position = UDim2.fromScale(0.17, zoneTag.Position.Y.Scale)
			zoneTag.Size = UDim2.fromScale(0.34, zoneTag.Size.Y.Scale)
		end
	end
	return true
end

-- Gate speed prompt: chip 9-slice behind the "Needs N Speed" text with a speed icon in front.
local function w82GatePrompt(bb: Instance): boolean
	if not (bb and W82.wire) or bb:GetAttribute("W82Art") ~= nil then
		return false
	end
	local label = bb:FindFirstChild("Label")
	if not (label and label:IsA("TextLabel")) then
		return false
	end
	local chip = Instance.new("Frame")
	chip.Name = "W82ChipFrame"
	chip.BackgroundTransparency = 1
	chip.BorderSizePixel = 0
	chip.Size = UDim2.fromScale(1, 1)
	chip.ZIndex = 0
	chip.Parent = bb
	if not W82.frame(chip, W82.wire.Frame.chip) then
		chip:Destroy()
		return false
	end
	if not W82.icon(chip, "speed", UDim2.fromOffset(15, 22), UDim2.fromOffset(16, 16), CYAN, 2, Vector2.new(0, 0.5)) then
		chip:Destroy()
		return false
	end
	label.Position = UDim2.fromOffset(28, 0)
	label.Size = UDim2.new(1, -40, 1, 0)
	bb:SetAttribute("W82Art", "speed_prompt")
	return true
end

local function decorateSigns(root: Instance)
	if not W82.wire then
		return
	end
	-- Gate banners (panel_frame + lock tile) and gate speed prompts (chip + speed icon).
	local gates = root:FindFirstChild("Gates")
	if gates then
		for _, gate in ipairs(gates:GetChildren()) do
			for _, d in ipairs(gate:GetDescendants()) do
				if d:IsA("SurfaceGui") and d.Name == "WindowGui" then
					for _, g in ipairs(d:GetChildren()) do
						if g:IsA("Frame") then
							w82Sign(g, "lock")
						end
					end
				elseif d:IsA("BillboardGui") and d.Name == "Label" then
					w82GatePrompt(d)
				end
			end
		end
	end
	-- Rebirth altar sign (panel_frame + rebirth tile).
	local altar = root:FindFirstChild("RebirthAltar")
	if altar then
		for _, d in ipairs(altar:GetDescendants()) do
			if d:IsA("BillboardGui") and d.Name == "AltarSign" then
				local window = d:FindFirstChild("Window")
				if window then
					w82Sign(window, "rebirth")
				end
			end
		end
	end
	-- Plot boards (panel_frame + accent_bar rule + units tile).
	local yard = root:FindFirstChild("PlotYard")
	if yard then
		for _, d in ipairs(yard:GetDescendants()) do
			if d:IsA("SurfaceGui") and d.Name == "WindowGui" and d.Parent and d.Parent.Name == "Board" then
				for _, g in ipairs(d:GetChildren()) do
					if g:IsA("Frame") then
						w82Sign(g, "units")
					end
				end
			end
		end
	end
	-- Zone labels (panel_frame + panel_header band + ranks tile).
	local signs = root:FindFirstChild("Signs")
	if signs then
		for _, d in ipairs(signs:GetDescendants()) do
			if d:IsA("BillboardGui") and string.sub(d.Name, 1, 15) == "Label_ZoneLabel" then
				local window = d:FindFirstChild("Window")
				if window then
					w82Sign(window, "ranks")
				end
			end
		end
	end
end

local signsQueued = false
local function queueSigns()
	if signsQueued then
		return
	end
	signsQueued = true
	task.defer(function()
		signsQueued = false
		decorateSigns(mapAdditions)
	end)
end
task.defer(queueSigns)
mapAdditions.DescendantAdded:Connect(function(d)
	if d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Model") or d:IsA("BasePart") then
		queueSigns()
	end
end)

-- The plain-part board has no BoardScreen, so the loop stops early; the event catches the model when it arrives.
task.spawn(function()
	for _ = 1, 60 do
		if screenPart and screenPart.Parent then
			break
		end
		bindScreen()
		task.wait(0.5)
	end
end)
