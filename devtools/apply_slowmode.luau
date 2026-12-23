-- apply_slowmode.luau: idempotent place patcher for 0.33.0 (slow-mode graphics toggle,
-- live helper/board prices, phone layout polish).
-- Run from devtools/:  lune run apply_slowmode.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local PLACE_PATH = "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function setSource(inst, path)
	inst.Source = fs.readFile(path)
	print("wrote " .. inst:GetFullName() .. " <- " .. path)
end

local function ensureInstance(className, parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing.ClassName ~= className then
			existing:Destroy()
			existing = nil
		end
	end
	if not existing then
		existing = roblox.Instance.new(className)
		existing.Name = name
		existing.Parent = parent
		print("created " .. existing:GetFullName())
	end
	return existing
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Workspace = mustFind(game, "Workspace")

-- ===== Scripts =====
setSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
setSource(mustFind(ReplicatedStorage, "GameLogic"), "tuning/GameLogic.luau")
setSource(mustFind(ReplicatedStorage, "MovementMath"), "movement/MovementMath.luau")
setSource(mustFind(ReplicatedStorage, "SaveLogic"), "savedata/SaveLogic.luau")
setSource(mustFind(ReplicatedStorage, "PropCatalog"), "propinsert/PropCatalog.luau")
setSource(mustFind(ReplicatedStorage, "NetGuard"), "tuning/NetGuard.luau")
setSource(mustFind(ReplicatedStorage, "GuiLayout"), "layout/ReplicatedStorage.GuiLayout.luau")
setSource(ensureInstance("ModuleScript", ReplicatedStorage, "SlowModeLogic"), "slowmode/ReplicatedStorage.SlowModeLogic.luau")

setSource(mustFind(ServerScriptService, "GameServer"), "propinsert/GameServer.luau")
setSource(mustFind(StarterPlayerScripts, "MovementClient"), "tuning/MovementClient.luau")
local vfxFolder = mustFind(StarterPlayerScripts, "MovementVfx")
setSource(mustFind(vfxFolder, "MovementVfx"), "movement/MovementVfx.luau")
setSource(mustFind(vfxFolder, "AmbientWind"), "movement/AmbientWind.luau")
setSource(mustFind(StarterPlayerScripts, "PropClient"), "propinsert/PropClient.luau")
setSource(mustFind(ServerScriptService, "PropServer"), "propinsert/PropServer.luau")
setSource(mustFind(ReplicatedStorage, "AudioController"), "audio/AudioController.luau")
setSource(mustFind(mustFind(StarterGui, "Hud"), "HudClient"), "gui/HudClient.luau")
setSource(ensureInstance("LocalScript", StarterPlayerScripts, "SlowModeClient"), "slowmode/StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")

-- HatchClient ships from a shared source; the placed copy adds the GUI-polish heading font patch.
do
	local source = fs.readFile("hatch/HatchClient.luau")
	local oldFont = "\tcountLabel.Font = Enum.Font.GothamBold"
	local newFont = "\t-- GUI polish: heading font\n\tcountLabel.FontFace = Font.new(\"rbxasset://fonts/families/Michroma.json\", Enum.FontWeight.Regular)"
	local index = string.find(source, oldFont, 1, true)
	if index then
		source = string.sub(source, 1, index - 1) .. newFont .. string.sub(source, index + #oldFont)
	end
	mustFind(StarterPlayerScripts, "HatchClient").Source = source
	print("wrote StarterPlayer.StarterPlayerScripts.HatchClient <- hatch/HatchClient.luau (GUI polish patch)")
end

-- ===== Remote =====
local Remotes = mustFind(ReplicatedStorage, "Remotes")
ensureInstance("RemoteFunction", Remotes, "SetSlowMode")

-- ===== Helper stand static board labels: read live from GameConfig =====
do
	local GameConfigSource = fs.readFile("tuning/GameConfig.luau")
	local helpers = {}
	local block = string.match(GameConfigSource, "GameConfig%.Helpers%s*=%s*(%b{})")
	if block then
		for name, price, income in string.gmatch(block, "Name%s*=%s*\"([^\"]+)\"[^}]-Price%s*=%s*(%d+)[^}]-Income%s*=%s*(%d+)") do
			table.insert(helpers, { name = string.upper(name), price = tonumber(price), income = tonumber(income) })
		end
	end
	local function commas(n)
		local res = tostring(math.floor(n))
		while true do
			local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
			if count == 0 then
				break
			end
			res = nextRes
		end
		return res
	end
	local mapAdditions = mustFind(Workspace, "MapAdditions")
	local helper = mapAdditions:FindFirstChild("HelperStand")
	if helper and #helpers > 0 then
		local rowsByY = {}
		for _, d in ipairs(helper:GetDescendants()) do
			if d.ClassName == "SurfaceGui" and d.Name == "WindowGui" then
				local names, prices, incomes = {}, {}, {}
				for _, label in ipairs(d:GetDescendants()) do
					if label.ClassName == "TextLabel" then
						if label.Name == "Name" then
							table.insert(names, label)
						elseif label.Name == "Price" then
							table.insert(prices, label)
						elseif label.Name == "Income" then
							table.insert(incomes, label)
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
				for i, row in ipairs(helpers) do
					if names[i] then
						names[i].Text = row.name
					end
					if prices[i] then
						prices[i].Text = "$" .. commas(row.price)
					end
					if incomes[i] then
						incomes[i].Text = "+$" .. commas(row.income) .. "/s"
					end
				end
			end
		end
	end
end

-- ===== World billboards: phone-friendly widths =====
local mapAdditions = mustFind(Workspace, "MapAdditions")
do
	local yard = mapAdditions:FindFirstChild("Yard")
	local props = yard and yard:FindFirstChild("Props")
	local board = props and props:FindFirstChild("UpgradeBoardModel")
	local boardSign = board and board:FindFirstChild("BoardSign")
	if boardSign then
		for _, d in ipairs(boardSign:GetDescendants()) do
			if d.ClassName == "BillboardGui" then
				d.Size = roblox.UDim2.fromOffset(300, 60)
			end
		end
	end
	local altar = mapAdditions:FindFirstChild("RebirthAltar")
	if altar then
		for _, d in ipairs(altar:GetDescendants()) do
			if d.ClassName == "BillboardGui" then
				d.Size = roblox.UDim2.fromScale(8, 4.2)
			end
		end
	end
	local gates = mapAdditions:FindFirstChild("Gates")
	if gates then
		for _, gate in ipairs(gates:GetChildren()) do
			for _, d in ipairs(gate:GetDescendants()) do
				if d.ClassName == "BillboardGui" and d.Name ~= "Banner" then
					d.Size = roblox.UDim2.fromOffset(300, 44)
				end
			end
		end
	end
end

-- ===== HatchGui raw hints: phone text floor and wrapping =====
do
	local hatchGui = StarterGui:FindFirstChild("HatchGui")
	if hatchGui then
		for _, hintName in ipairs({ "StealHint", "PlaceHint" }) do
			local hint = hatchGui:FindFirstChild(hintName)
			if hint then
				hint.TextWrapped = true
				local limit = hint:FindFirstChildOfClass("UITextSizeConstraint")
				if limit then
					limit.MinTextSize = 12
					limit.MaxTextSize = math.max(12, limit.MaxTextSize)
				end
			end
		end
	end
end

-- ===== Prompt text fixes (helper stand and rebirth) =====
do
	local mapAdditions2 = mustFind(Workspace, "MapAdditions")
	local helper = mapAdditions2:FindFirstChild("HelperStand")
	if helper then
		for _, d in ipairs(helper:GetDescendants()) do
			if d.ClassName == "ProximityPrompt" then
				d.ActionText = "Hire or Upgrade"
				d.ObjectText = "Studio Assistants"
			end
		end
	end
end

fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
print("saved " .. PLACE_PATH)
