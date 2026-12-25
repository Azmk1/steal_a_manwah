--!strict
-- apply_uitxtv81.luau: 0.81.0 UI Text and Voice hand-work place patch.
-- Run from devtools/:
--   lune run uitxtv81/apply_uitxtv81.luau [placePath]           dry run (default)
--   lune run uitxtv81/apply_uitxtv81.luau [placePath] --apply   write Place1.rbxl
--
-- What it does (idempotent; a second run reports "no changes"):
--   ReplicatedStorage.GuiTheme / GuiLayout / FeelController / GameConfig
--   StarterGui.Hud.HudClient
--   StarterPlayer.StarterPlayerScripts.FirstHelpClient / HatchClient / TreadmillClient / PropClient
--   ServerScriptService.PropServer / ZoneArtServer / GameServer
--   StarterGui raw touch GUIs: HatchGui, TreadmillGui, MovementGui labels, ring label "Hold",
--     cleared glyphs and UITextSizeConstraint floor 13
--   Static world labels: gate 1 tag "Open to all", assistant board prices and incomes match GameConfig
--   All text FontFaces: Montserrat SemiBold (headings/labels) and Montserrat Medium (body/hints)

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local function montserrat(weight: string): any
	return roblox.Font.new(MONTSERRAT, roblox.Enum.FontWeight[weight])
end

local changes = 0
local function note(kind: string, detail: string)
	changes += 1
	if apply then
		print("wrote " .. kind .. ": " .. detail)
	end
end

local function findPath(root: any, path: { string }): any
	local node = root
	for _, name in ipairs(path) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

local function isText(inst: any): boolean
	local ok, cls = pcall(function()
		return inst.ClassName
	end)
	return ok and (cls == "TextLabel" or cls == "TextButton" or cls == "TextBox")
end

local function setText(inst: any, text: string, label: string)
	if inst.Text ~= text then
		note("text", label .. " -> " .. string.format("%q", text))
		if apply then
			inst.Text = text
		end
	end
end

-- 1. Script sources.
local targets = {
	{ path = { "ReplicatedStorage", "GuiTheme" }, file = "ReplicatedStorage.GuiTheme.luau" },
	{ path = { "ReplicatedStorage", "GuiLayout" }, file = "ReplicatedStorage.GuiLayout.luau" },
	{ path = { "ReplicatedStorage", "FeelController" }, file = "ReplicatedStorage.FeelController.luau" },
	{ path = { "ReplicatedStorage", "GameConfig" }, file = "ReplicatedStorage.GameConfig.luau" },
	{ path = { "ReplicatedStorage", "SlowModeLogic" }, file = "ReplicatedStorage.SlowModeLogic.luau" },
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "StarterGui.Hud.HudClient.luau" },
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "FirstHelpClient" },
		file = "StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "HatchClient" },
		file = "StarterPlayer.StarterPlayerScripts.HatchClient.luau",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "TreadmillClient" },
		file = "StarterPlayer.StarterPlayerScripts.TreadmillClient.luau",
	},
	{
		path = { "StarterPlayer", "StarterPlayerScripts", "PropClient" },
		file = "StarterPlayer.StarterPlayerScripts.PropClient.luau",
	},
	{ path = { "ServerScriptService", "PropServer" }, file = "ServerScriptService.PropServer.luau" },
	{ path = { "ServerScriptService", "ZoneArtServer" }, file = "ServerScriptService.ZoneArtServer.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
}
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("uitxtv81/" .. target.file)
	if inst.Source ~= src then
		note("script", table.concat(target.path, "."))
		if apply then
			inst.Source = src
		end
	end
end

-- 2. Raw touch GUIs: labels, cleared glyphs, "Hold" ring label, text size floor 13.
local starterGui = findPath(game, { "StarterGui" })
local hatchGui = starterGui and starterGui:FindFirstChild("HatchGui")
local treadGui = starterGui and starterGui:FindFirstChild("TreadmillGui")
local movementGui = starterGui and starterGui:FindFirstChild("MovementGui")

local rawLabels = {
	{ hatchGui and hatchGui:FindFirstChild("StealButton") and hatchGui.StealButton:FindFirstChild("Label"), "Pull" },
	{ hatchGui and hatchGui:FindFirstChild("StealButton") and hatchGui.StealButton:FindFirstChild("Glyph"), "" },
	{
		hatchGui and hatchGui:FindFirstChild("RingRoot") and hatchGui.RingRoot:FindFirstChild("RingText"),
		"Hold",
	},
	{ treadGui and treadGui:FindFirstChild("TrainButton") and treadGui.TrainButton:FindFirstChild("Label"), "Train" },
	{ treadGui and treadGui:FindFirstChild("TrainButton") and treadGui.TrainButton:FindFirstChild("Glyph"), "" },
	{
		movementGui and movementGui:FindFirstChild("SprintButton") and movementGui.SprintButton:FindFirstChild("Label"),
		"Sprint",
	},
	{
		movementGui and movementGui:FindFirstChild("SprintButton") and movementGui.SprintButton:FindFirstChild("Glyph"),
		"",
	},
	{
		movementGui and movementGui:FindFirstChild("SlideButton") and movementGui.SlideButton:FindFirstChild("Label"),
		"Slide",
	},
	{
		movementGui and movementGui:FindFirstChild("SlideButton") and movementGui.SlideButton:FindFirstChild("Glyph"),
		"",
	},
	{
		movementGui and movementGui:FindFirstChild("DodgeButton") and movementGui.DodgeButton:FindFirstChild("Label"),
		"Dodge",
	},
	{
		movementGui and movementGui:FindFirstChild("DodgeButton") and movementGui.DodgeButton:FindFirstChild("Glyph"),
		"",
	},
}
for _, item in ipairs(rawLabels) do
	local inst, text = item[1], item[2]
	if not inst then
		error("Missing raw touch GUI label")
	end
	setText(inst, text, inst:GetFullName())
end

for _, guiName in ipairs({ "HatchGui", "TreadmillGui", "MovementGui" }) do
	local gui = starterGui and starterGui:FindFirstChild(guiName)
	if not gui then
		error("Missing StarterGui." .. guiName)
	end
	for _, d in ipairs(gui:GetDescendants()) do
		if d.ClassName == "UITextSizeConstraint" then
			local parent = d.Parent
			local owner = parent and parent.Parent
			local maxSize = tonumber(d.MaxTextSize) or 13
			if parent and parent.Name == "Label" and owner then
				if owner.Name == "StealButton" or owner.Name == "TrainButton" then
					maxSize = 15
				elseif
					owner.Name == "SprintButton"
					or owner.Name == "SlideButton"
					or owner.Name == "DodgeButton"
				then
					maxSize = 13
				end
			end
			local minSize = 13
			if maxSize < minSize then
				maxSize = minSize
			end
			if d.MinTextSize ~= minSize or d.MaxTextSize ~= maxSize then
				note("constraint", d:GetFullName() .. " " .. minSize .. ".." .. maxSize)
				if apply then
					d.MinTextSize = minSize
					d.MaxTextSize = maxSize
				end
			end
		end
	end
end

-- 3. Static label text fixes (gate 1 tag and stale assistant board rows).
local boardTexts = {
	PRODUCER = { price = "$280,000", income = "+$30/s" },
	EDITOR = { price = "$15,000", income = "+$10/s" },
	INTERN = { price = "$1,000", income = "+$1/s" },
}
for _, d in ipairs(game:GetDescendants()) do
	if isText(d) then
		local txt = d.Text
		if txt == "OPEN - NEEDS 0 SPEED" then
			setText(d, "Open to all", d:GetFullName())
		end
		local full = d:GetFullName()
		if string.find(full, "Workspace.MapAdditions.HelperStand.Board", 1, true) then
			local row = d.Parent
			local nameLabel = row and row:FindFirstChild("Name")
			local key = nameLabel and nameLabel.Text
			local wanted = key and boardTexts[key]
			if wanted then
				if d.Name == "Price" then
					setText(d, wanted.price, full)
				elseif d.Name == "Income" then
					setText(d, wanted.income, full)
				end
			end
		end
	end
end

-- 4. Fonts: all Text objects become Montserrat SemiBold (headings/labels) or Medium (body/hints).
local fontForFamily = {
	GothamBlack = "SemiBold",
	GothamBold = "SemiBold",
	Gotham = "Medium",
	["rbxasset://fonts/families/GothamBlack"] = "SemiBold",
	["rbxasset://fonts/families/GothamBold"] = "SemiBold",
	["rbxasset://fonts/families/Gotham"] = "Medium",
	["rbxasset://fonts/families/FredokaOne.json"] = "SemiBold",
	["rbxasset://fonts/families/Michroma.json"] = "SemiBold",
	["rbxassetid://12187375422"] = "Medium",
	["rbxasset://fonts/families/LegacyArial.json"] = "Medium",
}
for _, d in ipairs(game:GetDescendants()) do
	if isText(d) then
		local ok, ff = pcall(function()
			return d.FontFace
		end)
		if ok and ff then
			local okFam, family = pcall(function()
				return ff.Family
			end)
			local okWeight, weight = pcall(function()
				return ff.Weight
			end)
			local famStr = if okFam then tostring(family) else ""
			local weightStr = if okWeight then tostring(weight) else ""
			if famStr ~= MONTSERRAT or not string.find(weightStr, "SemiBold", 1, true) and not string.find(weightStr, "Medium", 1, true) then
				local wantedWeight = fontForFamily[famStr]
				if wantedWeight == nil then
					if famStr == MONTSERRAT then
						wantedWeight = "Medium"
					end
				end
				if wantedWeight ~= nil then
					local same = famStr == MONTSERRAT and string.find(weightStr, wantedWeight, 1, true) ~= nil
					if not same then
						note("font", d:GetFullName() .. " -> " .. wantedWeight)
						if apply then
							d.FontFace = montserrat(wantedWeight)
						end
					end
				end
			end
		end
	end
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
if changes == 0 then
	print("UI text V81: no changes (already applied)")
else
	print(
		string.format(
			"UI text V81: %d changes %s",
			changes,
			if apply then "applied to " .. placePath else "pending (dry run; add --apply to write)"
		)
	)
end
