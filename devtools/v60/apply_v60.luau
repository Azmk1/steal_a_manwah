-- apply_v60.luau: idempotent 0.60.0 "Final Code Review" fixes staged for Place1.rbxl.
-- Run from devtools/: lune run v60/apply_v60.luau [--write]
-- Dry run is the default. This pass was a read-only review: it did NOT edit Place1.rbxl.
-- It copies the reviewed v60/ sources into these scripts when the place owner runs it:
--   ServerScriptService.HatchServer
--   ServerScriptService.GameServer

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

local changed = 0
local function setSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source ~= source or not inst:GetAttribute("V60Review") then
		changed += 1
		print((if WRITE then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
		if WRITE then
			inst.Source = source
			inst:SetAttribute("V60Review", true)
		end
	end
end

local ServerScriptService = mustFind(game, "ServerScriptService")
for _, name in ipairs({ "HatchServer", "GameServer" }) do
	local inst = mustFind(ServerScriptService, name)
	if inst.ClassName ~= "Script" and inst.ClassName ~= "ModuleScript" then
		error("Anchor ServerScriptService." .. name .. " is not a Script or ModuleScript")
	end
	setSource(inst, "v60/ServerScriptService." .. name .. ".luau")
end

if WRITE then
	if changed > 0 then
		fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
		print("APPLIED 0.60.0 fixes to " .. PLACE_PATH .. " (" .. changed .. " changes)")
	else
		print("NO CHANGES: 0.60.0 fixes already applied")
	end
else
	print("DRY RUN: " .. changed .. " changes would be written (add --write)")
end
