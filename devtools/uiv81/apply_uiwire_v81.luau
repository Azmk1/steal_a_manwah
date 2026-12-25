--!strict
-- apply_uiwire_v81.luau: 0.81.0 UI wiring hand-off patch (GuiTheme + HudClient source only).
-- Run from devtools/:
--   lune run uiv81/apply_uiwire_v81.luau [placePath]           dry run (default)
--   lune run uiv81/apply_uiwire_v81.luau [placePath] --apply   write Place1.rbxl
--
-- What it does (idempotent; a second run reports "no changes"):
--   ReplicatedStorage.GuiTheme      <- devtools/uiv81/ReplicatedStorage.GuiTheme.luau
--   StarterGui.Hud.HudClient        <- devtools/uiv81/StarterGui.Hud.HudClient.luau (wired HUD)
-- Nothing else in the place changes: no instance is added or removed, so the part budget stays at
-- 2,979 of 3,000. With every id still 0 in GuiTheme.Art.AssetIds the wired HUD draws the old vector
-- look; fill the 45 ids (Roblox group 5809182) to switch the 9-slice frames and icons on.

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

local targets = {
	{ path = { "ReplicatedStorage", "GuiTheme" }, file = "uiv81/ReplicatedStorage.GuiTheme.luau" },
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "uiv81/StarterGui.Hud.HudClient.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local node: any = game
	for _, name in ipairs(target.path) do
		node = node and node:FindFirstChild(name)
	end
	if not node then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile(target.file)
	if node.Source ~= src then
		changes += 1
		if apply then
			node.Source = src
		end
	end
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end

if changes == 0 then
	print("UI wire V81: no changes (already applied)")
else
	print(
		string.format(
			"UI wire V81: %d change%s (ReplicatedStorage.GuiTheme, StarterGui.Hud.HudClient) %s",
			changes,
			if changes == 1 then "" else "s",
			if apply then "applied to " .. placePath else "pending (dry run; add --apply to write)"
		)
	)
end
