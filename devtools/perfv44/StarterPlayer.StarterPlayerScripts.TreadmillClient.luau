-- TreadmillClient: visuals and input for the per-plot treadmills.
-- Belt slats, side strips, speed lines and the number plate follow the treadmill Level attribute.
-- Hold E (PC) or hold the TRAIN touch button while standing on your own treadmill to train Speed.
-- The train bar above the treadmill follows the server's Training and TrainProgress attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))
local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrainTreadmill = Remotes:WaitForChild("TrainTreadmill")
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local treadGui = playerGui:WaitForChild("TreadmillGui", 10)
local plotYard = Workspace:WaitForChild("MapAdditions"):WaitForChild("PlotYard")

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)

local CYAN = Color3.fromRGB(0, 212, 255)
local BLUE = Color3.fromRGB(30, 144, 255)
local DEEP_NAVY = Color3.fromRGB(5, 20, 40)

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

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.19)
	title.Size = UDim2.fromScale(0.94, 0.34)
	-- GUI polish: title font
	title.FontFace = Font.new("rbxasset://fonts/families/Michroma.json", Enum.FontWeight.Regular)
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
	info.FontFace = Font.new("rbxassetid://12187375422", Enum.FontWeight.SemiBold)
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

	local barText = Instance.new("TextLabel")
	barText.Name = "BarText"
	barText.BackgroundTransparency = 1
	barText.Size = UDim2.fromScale(1, 1)
	-- GUI polish: bar font
	barText.FontFace = Font.new("rbxasset://fonts/families/Michroma.json", Enum.FontWeight.Regular)
	barText.TextScaled = true
	barText.TextColor3 = Color3.fromRGB(245, 252, 255)
	barText.Text = "0%"
	barText.ZIndex = 2
	barText.Parent = barBack

	return { billboard = bb, panel = panel, title = title, info = info, barBack = barBack, barFill = barFill, barText = barText }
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
	local tm = {
		plot = i,
		model = model,
		deck = deck,
		slats = {},
		strips = {},
		lines = {},
		level = -1,
		look = nil,
		ui = makeBillboard(model),
		-- Real model: 6 belt slats 0.5 apart on a 3.0 stud loop around the Belt centre.
		-- Plain-part model: the old 0.95 spacing on the 7.6 stud loop around TreadmillDeck.
		spacing = if isReal then 0.5 else 0.95,
		span = if isReal then 3.0 else 7.6,
		deckX = 0,
		deckZ = 0,
	}
	if deck then
		tm.deckX = deck.Position.X
		tm.deckZ = deck.Position.Z
	end
	for _, c in ipairs(model:GetChildren()) do
		if c:IsA("BasePart") then
			local slatIdx = tonumber(string.match(c.Name, "^Slat(%d+)$") or string.match(c.Name, "^BeltSlat(%d+)$"))
			local lineIdx = tonumber(string.match(c.Name, "^SpeedLine(%d+)$"))
			if slatIdx then
				if isReal then
					c.Anchored = true
				end
				table.insert(tm.slats, {
					part = c,
					index = slatIdx,
					baseY = c.Position.Y,
					-- Real slats start 0.22 studs behind the Belt centre (imported local z -1.48 .. +1.02).
					baseOff = (slatIdx - 1) * tm.spacing + (if isReal then 0.22 else 0),
				})
			elseif c.Name == "ConsoleDisplay" or (not isReal and (c.Name == "SideStripL" or c.Name == "SideStripR")) then
				-- Both models follow the level glow on the console display. The real model has no plain side
				-- strips; its Tier1_..Tier3_ neon parts stay under TreadmillServer control so hidden tiers never flash.
				table.insert(tm.strips, c)
			elseif lineIdx and not isReal then
				table.insert(tm.lines, {
					part = c,
					index = lineIdx,
					baseX = c.Position.X,
					baseY = c.Position.Y,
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

local watchedPlots = {}
local function watchPlot(i)
	local plot = plotYard:FindFirstChild("Plot" .. i)
	if not plot then
		return
	end
	bindPlot(i)
	if watchedPlots[i] == plot then
		return
	end
	watchedPlots[i] = plot
	plot.ChildAdded:Connect(function(child)
		if child.Name == "Treadmill" then
			bindPlot(i)
		end
	end)
	plot.ChildRemoved:Connect(function(child)
		if child.Name == "Treadmill" then
			task.defer(bindPlot, i)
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

-- ===== Input: hold E (PC) or hold the TRAIN button (phone) =====
local trainButton = treadGui and treadGui:FindFirstChild("TrainButton")
local holding = false

local function ownTreadmill()
	local plotIndex = player:GetAttribute("PlotIndex")
	if type(plotIndex) ~= "number" or plotIndex <= 0 then
		return nil
	end
	return treadmills[plotIndex]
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
	local topY = dp.Y + tm.deck.Size.Y / 2
	return GameLogic.onTreadmillDeck(hrp.Position.X - dp.X, hrp.Position.Z - dp.Z, hrp.Position.Y, topY)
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
				for _, slat in ipairs(tm.slats) do
					local off = (slat.baseOff + shift) % tm.span - tm.span / 2
					slat.part.CFrame = CFrame.new(tm.deckX, slat.baseY, tm.deckZ + off)
				end
				-- Speed lines appear beside the rails from level 2 up.
				if look.speedLines > 0 then
					local lineSpeed = 6 + look.beltSpeed * 1.4
					local lineSpan = 11
					for _, line in ipairs(tm.lines) do
						if line.index <= look.speedLines then
							local p = line.part
							local off = ((line.baseOff + clock * lineSpeed) % lineSpan) - lineSpan / 2
							p.CFrame = CFrame.new(line.baseX, line.baseY, tm.deckZ + off)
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

	if refreshUi and trainButton then
		local showTrain = isTouchDevice and standing
		if trainButton.Visible ~= showTrain then
			trainButton.Visible = showTrain
		end
	end
		task.wait(dt)
	end
end)
