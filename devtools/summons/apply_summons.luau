-- apply_summons.luau: idempotent 0.53.0 summons pass into Place1.rbxl.
-- Run from devtools/:  lune run summons/apply_summons.luau [--write]
-- Dry run is the default: it prints what would change and does not touch Place1.rbxl.
-- Writes:
--   ReplicatedStorage.SummonsLogic (new ModuleScript)
--   ReplicatedStorage.Remotes.SummonAction (RemoteFunction, created if missing)
--   ReplicatedStorage.GameConfig (0.53.0)
--   ReplicatedStorage.SaveLogic (summons save field + sanitize, hasProgress)
--   ReplicatedStorage.GameLogic (summons in sanitizeData)
--   ReplicatedStorage.NetGuard (21st remote SummonAction)
--   ServerScriptService.GameServer (remote, state, server-owned summon NPC, guardian distraction, leave cleanup)
--   StarterGui.Hud.HudClient (SUMMON button + panel + cooldown timer)
-- No new asset uploads: the three summon models reuse uploaded unit modules.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local PLACE_PATH = "../Place1.rbxl"
local WRITE = table.find(process.args, "--write") ~= nil
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local function find(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = find(parent, name)
	if not child then
		error("Missing anchor " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function ensureModule(parent, name)
	local child = find(parent, name)
	if not child then
		child = roblox.Instance.new("ModuleScript")
		child.Name = name
		child.Parent = parent
		if WRITE then
			print("created " .. child:GetFullName())
		else
			print("would create " .. child:GetFullName())
		end
	end
	return child
end

local changed = 0
local function setSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source ~= source then
		changed += 1
		print((if WRITE then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
		if WRITE then
			inst.Source = source
		end
	end
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

local Remotes = mustFind(ReplicatedStorage, "Remotes")
local summonRemote = find(Remotes, "SummonAction")
if not summonRemote then
	changed += 1
	if WRITE then
		summonRemote = roblox.Instance.new("RemoteFunction")
		summonRemote.Name = "SummonAction"
		summonRemote.Parent = Remotes
		print("created " .. Remotes:GetFullName() .. ".SummonAction")
	else
		print("would create " .. Remotes:GetFullName() .. ".SummonAction")
	end
elseif summonRemote.ClassName ~= "RemoteFunction" then
	error("Anchor ReplicatedStorage.Remotes.SummonAction exists but is not a RemoteFunction")
end

local summonsModule = ensureModule(ReplicatedStorage, "SummonsLogic")
if WRITE then
	summonsModule:SetAttribute("SummonsV53", true)
end

setSource(summonsModule, "summons/ReplicatedStorage.SummonsLogic.luau")
setSource(mustFind(ReplicatedStorage, "GameConfig"), "summons/ReplicatedStorage.GameConfig.luau")
setSource(mustFind(ReplicatedStorage, "SaveLogic"), "summons/ReplicatedStorage.SaveLogic.luau")
setSource(mustFind(ReplicatedStorage, "GameLogic"), "summons/ReplicatedStorage.GameLogic.luau")
setSource(mustFind(ReplicatedStorage, "NetGuard"), "summons/ReplicatedStorage.NetGuard.luau")
setSource(mustFind(ServerScriptService, "GameServer"), "summons/ServerScriptService.GameServer.luau")
setSource(mustFind(Hud, "HudClient"), "summons/StarterGui.Hud.HudClient.luau")

if WRITE then
	if changed > 0 then
		fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
		print("APPLIED 0.53.0 summons to " .. PLACE_PATH .. " (" .. changed .. " changes)")
	else
		print("NO CHANGES: 0.53.0 summons already applied")
	end
else
	print("DRY RUN: " .. changed .. " changes would be written (add --write)")
end
