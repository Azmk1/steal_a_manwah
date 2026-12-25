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
