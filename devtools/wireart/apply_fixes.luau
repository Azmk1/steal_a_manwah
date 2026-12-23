-- apply_fixes.luau: small data fixes in the saved place that are not script text.
-- Run from devtools/: lune run wireart/apply_fixes.luau [placePath]
--   1. RebirthAltarPrompt: "Rebirth - needs 1,000 Speed" and AltarSign Sub: "NEEDS 1,000 SPEED  ·  +25% INCOME"
--      (GameConfig.RebirthSpeedRequired = 1000).
--   2. Helper stand prompts had ActionText/ObjectText swapped: Action "Hire or Upgrade", Object "Studio Assistants".
-- World positions are untouched. Safe to run again.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))
local Workspace = game:FindFirstChild("Workspace")
local MapAdditions = Workspace and Workspace:FindFirstChild("MapAdditions")
if not MapAdditions then
	error("Workspace.MapAdditions missing")
end

local fixedAltar, fixedHelper, fixedSign = 0, 0, 0
local altar = MapAdditions:FindFirstChild("RebirthAltar")
if altar then
	for _, d in ipairs(altar:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "RebirthAltarPrompt" then
			d.ActionText = "Rebirth - needs 1,000 Speed"
			d.ObjectText = "Rebirth Altar"
			fixedAltar += 1
		elseif d:IsA("TextLabel") and d.Name == "Sub" then
			-- AltarSign BillboardGui sub line: follow GameConfig.RebirthSpeedRequired (1,000 Speed).
			d.Text = "NEEDS 1,000 SPEED  ·  +25% INCOME"
			fixedSign += 1
		end
	end
end
local helper = MapAdditions:FindFirstChild("HelperStand")
if helper then
	for _, d in ipairs(helper:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "HelperStandPrompt" then
			d.ActionText = "Hire or Upgrade"
			d.ObjectText = "Studio Assistants"
			fixedHelper += 1
		end
	end
end
if fixedAltar ~= 1 then
	error("Expected 1 RebirthAltarPrompt, found " .. tostring(fixedAltar))
end
if fixedHelper < 1 then
	error("Expected at least 1 HelperStandPrompt, found " .. tostring(fixedHelper))
end
if fixedSign ~= 1 then
	error("Expected 1 AltarSign Sub label, found " .. tostring(fixedSign))
end
print(
	string.format(
		"fixed %d rebirth altar prompt, %d altar sign label, %d helper stand prompts",
		fixedAltar,
		fixedSign,
		fixedHelper
	)
)
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
