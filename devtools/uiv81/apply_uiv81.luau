--!strict
-- apply_uiv81.luau: 0.81.0 UI panel art hand-off patch (GuiTheme source only).
-- Run from devtools/:
--   lune run uiv81/apply_uiv81.luau [placePath]           dry run (default)
--   lune run uiv81/apply_uiv81.luau [placePath] --apply   write Place1.rbxl
--
-- What it does (idempotent; a second run reports "no changes"):
--   ReplicatedStorage.GuiTheme <- devtools/uiv81/ReplicatedStorage.GuiTheme.luau
--   That module is the V81 text-pass GuiTheme plus the Art table (tokens, slices, icons, six
--   panel maps, image uses) and the helpers imageUrl / slice / panelArt.
-- Nothing else in the place changes: no instances are added or removed, so the part budget
-- stays at 2,979 of 3,000. HudClient keeps its vector fallback until the image ids are filled
-- in Art.AssetIds and HudClient is wired in the next pass.
--
-- Before --apply: upload assets/ui_v81/*.png to Roblox group 5809182 and put the returned ids
-- in Art.AssetIds (0 = not uploaded yet, imageUrl returns "").

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local target = game:FindFirstChild("ReplicatedStorage") and game.ReplicatedStorage:FindFirstChild("GuiTheme")
if not target then
	error("Missing script ReplicatedStorage.GuiTheme")
end

local src = fs.readFile("uiv81/ReplicatedStorage.GuiTheme.luau")
local changes = 0
if target.Source ~= src then
	changes += 1
	if apply then
		target.Source = src
	end
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end

if changes == 0 then
	print("UI art V81: no changes (already applied)")
else
	print(
		string.format(
			"UI art V81: %d change (ReplicatedStorage.GuiTheme) %s",
			changes,
			if apply then "applied to " .. placePath else "pending (dry run; add --apply to write)"
		)
	)
end
