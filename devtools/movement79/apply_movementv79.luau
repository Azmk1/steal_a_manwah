--!strict
-- apply_movementv79.luau: 0.79.0 (Roblox v72) Movement and Dash Pass place patch.
-- Run from devtools/: lune run movement79/apply_movementv79.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: matching sources and
-- the GameServer patch are skipped and a second run reports "no changes".
--
-- What it does:
--   ReplicatedStorage.MovementMath                                  (dash profile + acceleration helpers)
--   StarterPlayer.StarterPlayerScripts.MovementClient               (dash, momentum, air, step-up)
--   StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx      (dash speed trail + dust)
--   StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfxMath  (dash afterimage window)
--   ServerScriptService.GameServer                                  (dash-window anti-teleport rate)
-- No price, income, Speed, save field, model or animation id is changed.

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

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local changes = 0
local function writeSource(inst: any, path: string)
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

local function replaceOnce(src: string, old: string, new: string, label: string): string
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("GameServer: could not find " .. label)
	end
	local again = string.find(src, old, endIndex + 1, true)
	if again then
		error("GameServer: anchor found twice for " .. label)
	end
	return string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
end

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local serverScriptService = mustFind(game, "ServerScriptService")
local starterPlayer = mustFind(game, "StarterPlayer")
local starterPlayerScripts = mustFind(starterPlayer, "StarterPlayerScripts")
local movementVfx = mustFind(starterPlayerScripts, "MovementVfx")

writeSource(mustFind(replicatedStorage, "MovementMath"), "movement79/ReplicatedStorage.MovementMath.luau")
writeSource(
	mustFind(starterPlayerScripts, "MovementClient"),
	"movement79/StarterPlayer.StarterPlayerScripts.MovementClient.luau"
)
writeSource(
	mustFind(movementVfx, "MovementVfx"),
	"movement79/StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau"
)
writeSource(
	mustFind(movementVfx, "MovementVfxMath"),
	"movement79/StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfxMath.luau"
)

-- Server anti-teleport: allow the higher rate only inside the server-stamped dodge window.
local gameServer = mustFind(serverScriptService, "GameServer")
local serverSource = gameServer.Source
local oldCheck = "\t\t\tif not track then\n"
	.. "\t\t\t\tteleportTracks[player] = MovementMath.newTeleportTrack(pos.X, pos.Y, pos.Z, now)\n"
	.. "\t\t\telseif MovementMath.checkTeleport(track, pos.X, pos.Y, pos.Z, now) then\n"
	.. "\t\t\t\thrp.CFrame = CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation\n"
	.. "\t\t\t\tpcall(function()\n"
	.. "\t\t\t\t\thrp.AssemblyLinearVelocity = Vector3.zero\n"
	.. "\t\t\t\tend)\n"
	.. "\t\t\tend\n"
local newCheck = "\t\t\tif not track then\n"
	.. "\t\t\t\tteleportTracks[player] = MovementMath.newTeleportTrack(pos.X, pos.Y, pos.Z, now)\n"
	.. "\t\t\telse\n"
	.. "\t\t\t\tlocal dashActive = MovementMath.isDashWindow(player:GetAttribute(\"DodgeIFrameStart\"), now)\n"
	.. "\t\t\t\tif MovementMath.checkTeleport(track, pos.X, pos.Y, pos.Z, now, dashActive) then\n"
	.. "\t\t\t\t\thrp.CFrame = CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation\n"
	.. "\t\t\t\t\tpcall(function()\n"
	.. "\t\t\t\t\t\thrp.AssemblyLinearVelocity = Vector3.zero\n"
	.. "\t\t\t\t\tend)\n"
	.. "\t\t\t\tend\n"
	.. "\t\t\tend\n"
local markerText = "local dashActive = MovementMath.isDashWindow(player:GetAttribute(\"DodgeIFrameStart\"), now)"
if string.find(serverSource, markerText, 1, true) then
	-- Already patched: check that the rest of the call matches the expected source.
	if not string.find(serverSource, "if MovementMath.checkTeleport(track, pos.X, pos.Y, pos.Z, now, dashActive) then", 1, true) then
		error("GameServer: dash-window marker found but checkTeleport call is not the expected line")
	end
	-- Repair the 0.79.0 first-apply tail left behind by an older patch draft (idempotent).
	local brokenTail = "\t\t\tend\n"
		.. "\t\t\t\thrp.CFrame = CFrame.new(track.x, track.y, track.z) * hrp.CFrame.Rotation\n"
		.. "\t\t\t\tpcall(function()\n"
		.. "\t\t\t\t\thrp.AssemblyLinearVelocity = Vector3.zero\n"
		.. "\t\t\t\tend)\n"
		.. "\t\t\tend\n"
	if string.find(serverSource, brokenTail, 1, true) then
		serverSource = replaceOnce(serverSource, brokenTail, "\t\t\tend\n", "duplicate anti-teleport tail")
		changes += 1
		print((if apply then "repaired " else "would repair ") .. "ServerScriptService.GameServer (duplicate anti-teleport tail)")
		if apply then
			gameServer.Source = serverSource
		end
	end
else
	serverSource = replaceOnce(serverSource, oldCheck, newCheck, "anti-teleport check block")
	changes += 1
	print((if apply then "patched " else "would patch ") .. "ServerScriptService.GameServer (dash-window anti-teleport rate)")
	if apply then
		gameServer.Source = serverSource
	end
end

-- Release label: GameConfig.Version 0.78.0 -> 0.79.0 (idempotent).
local gameConfig = mustFind(replicatedStorage, "GameConfig")
local configSource = gameConfig.Source
if string.find(configSource, 'GameConfig.Version = "0.79.0"', 1, true) then
	-- already bumped
else
	configSource = replaceOnce(
		configSource,
		'GameConfig.Version = "0.78.0"',
		'GameConfig.Version = "0.79.0"',
		"GameConfig version label"
	)
	changes += 1
	print((if apply then "patched " else "would patch ") .. "ReplicatedStorage.GameConfig (version 0.79.0)")
	if apply then
		gameConfig.Source = configSource
	end
end

local marker = replicatedStorage:GetAttribute("MovementV79")
if marker ~= "0.79.0" then
	changes += 1
	print((if apply then "set " else "would set ") .. "ReplicatedStorage MovementV79 = 0.79.0")
	if apply then
		replicatedStorage:SetAttribute("MovementV79", "0.79.0")
	end
end

if changes == 0 then
	print("no changes")
	return
end
if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s))")
