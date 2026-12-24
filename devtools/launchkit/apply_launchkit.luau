-- apply_launchkit.luau: applies the 0.37.0 launch-kit badge to Place1.rbxl (headless, no Studio).
-- Run from devtools/:  lune run launchkit/apply_launchkit.luau            (dry run)
--                      lune run launchkit/apply_launchkit.luau --apply    (write the place)
-- Idempotent: a second --apply run changes nothing and does not rewrite the place.
--
-- Writes:
--   ReplicatedStorage.GameConfig            (tuning/GameConfig.luau, Version 0.37.0 + GameLink)
--   StarterGui.Hud.HudClient                (launchkit/HudClient.luau, version + game link row)

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

local changes = 0

local function writeSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

writeSource(mustFind(ReplicatedStorage, "GameConfig"), "tuning/GameConfig.luau")
writeSource(mustFind(Hud, "HudClient"), "launchkit/HudClient.luau")

local marker = ReplicatedStorage:GetAttribute("LaunchKitVersion")
if marker ~= "0.37.0" then
	changes += 1
	print((if apply then "set " else "would set ") .. "ReplicatedStorage LaunchKitVersion = 0.37.0")
	if apply then
		ReplicatedStorage:SetAttribute("LaunchKitVersion", "0.37.0")
	end
end

if changes == 0 then
	print("already applied: launch kit 0.37.0 is in " .. placePath)
	return
end

if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s))")
