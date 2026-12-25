--!strict
-- apply_uiwire_v82.luau: 0.82.0 UI wiring round 2 hand-off patch (script sources only).
-- Run from devtools/:
--   lune run uiv82/apply_uiwire_v82.luau [placePath]           dry run (default)
--   lune run uiv82/apply_uiwire_v82.luau [placePath] --apply   write Place1.rbxl
--
-- What it does (idempotent; a second run reports "no changes"):
--   ReplicatedStorage.GuiTheme                          <- devtools/uiv81/ReplicatedStorage.GuiTheme.luau
--   StarterGui.Hud.HudClient                            <- devtools/uiv82/StarterGui.Hud.HudClient.luau
--   StarterPlayer.StarterPlayerScripts.PropClient       <- devtools/uiv82/StarterPlayer.StarterPlayerScripts.PropClient.luau
--   StarterPlayer.StarterPlayerScripts.TreadmillClient  <- devtools/uiv82/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau
-- Nothing else in the place changes: no instance is added or removed, so the part budget stays at
-- 2,979 of 3,000. GuiTheme is the round 1 build (Art.Wire plus 45 asset ids, all 0 until the
-- publisher fills them); it is already current when round 1 was applied, so then only 3 sources
-- change. With every id still 0 the build draws the old vector look.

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
	{ path = { "StarterGui", "Hud", "HudClient" }, file = "uiv82/StarterGui.Hud.HudClient.luau" },
	{ path = { "StarterPlayer", "StarterPlayerScripts", "PropClient" }, file = "uiv82/StarterPlayer.StarterPlayerScripts.PropClient.luau" },
	{ path = { "StarterPlayer", "StarterPlayerScripts", "TreadmillClient" }, file = "uiv82/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau" },
}

local changes = 0
local changed: { string } = {}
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
		table.insert(changed, table.concat(target.path, "."))
		if apply then
			node.Source = src
		end
	end
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end

if changes == 0 then
	print("UI wire V82: no changes (already applied)")
else
	print(
		string.format(
			"UI wire V82: %d change%s (%s) %s",
			changes,
			if changes == 1 then "" else "s",
			table.concat(changed, ", "),
			if apply then "applied to " .. placePath else "pending (dry run; add --apply to write)"
		)
	)
end
