--!strict
-- apply_playeranim.luau: 0.48.0 (Roblox v48) player movement animations pass.
-- Run from devtools/: lune run launch/apply_playeranim.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
-- Adds ReplicatedStorage.PlayerAnimLogic when missing, and writes the changed scripts:
--   ReplicatedStorage.GameConfig (Version 0.48.0)
--   ReplicatedStorage.PlayerAnimLogic (new pure state-to-clip map)
--   ServerStorage.AnimCatalog (six player movement clip ids)
--   StarterPlayer.StarterPlayerScripts.MovementClient (player animation wiring)
-- No existing instance is removed; no Workspace, GUI, model, economy or movement number changes.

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

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local serverStorage = mustFind(game, "ServerStorage")
local starterPlayer = mustFind(game, "StarterPlayer")
local starterPlayerScripts = mustFind(starterPlayer, "StarterPlayerScripts")

-- New pure module: add once to ReplicatedStorage, then keep its source in sync.
local logicPath = "extracted/ReplicatedStorage.PlayerAnimLogic.luau"
local logic = replicatedStorage:FindFirstChild("PlayerAnimLogic")
if not logic then
	changes += 1
	print((if apply then "added " else "would add ") .. "ReplicatedStorage.PlayerAnimLogic <- " .. logicPath)
	if apply then
		logic = roblox.Instance.new("ModuleScript")
		logic.Name = "PlayerAnimLogic"
		logic.Source = fs.readFile(logicPath)
		logic.Parent = replicatedStorage
	end
else
	writeSource(logic, logicPath)
end

writeSource(mustFind(replicatedStorage, "GameConfig"), "extracted/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(serverStorage, "AnimCatalog"), "extracted/ServerStorage.AnimCatalog.luau")
writeSource(mustFind(starterPlayerScripts, "MovementClient"), "extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau")

if changes == 0 then
	print("playeranim: place is already up to date, 0 changes")
elseif apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print("playeranim: applied " .. tostring(changes) .. " changes to " .. placePath)
else
	print("playeranim: dry run, " .. tostring(changes) .. " changes (add --apply to write " .. placePath .. ")")
end
