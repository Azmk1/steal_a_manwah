--!strict
-- apply_animv81_v87.luau: 0.87.0 ANIM_V81 stages 2-4 wiring for units, guardians and the player.
-- Run from devtools/ with the uploaded ids already recorded in animv81/asset_ids.json:
--   lune run animv81/apply_animv81_v87.luau            dry run (default)
--   lune run animv81/apply_animv81_v87.luau --apply    write ../Place1.rbxl
-- Idempotent: every staged source is compared before it is written.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local ids = serde.decode("json", fs.readFile("animv81/asset_ids.json"))
local idByName = {}
for _, clip in ipairs(ids.clips or {}) do
	idByName[clip.name] = clip
end

local required = {
	"hatch_pop_v81",
	"hatch_land_v81",
	"celebrate_v81",
	"carry_card_v81",
}
local stage34 = {
	"guardian_wake_v81",
	"guardian_roar_v81",
	"guardian_chase_v81",
	"guardian_catch_v81",
	"player_sprint_heavy_v81",
	"player_slide_heavy_v81",
	"player_dodge_heavy_v81",
	"player_wall_run_v81",
	"player_land_heavy_v81",
	"player_double_jump_v81",
}
if fs.isFile("animv81/ReplicatedStorage.PlayerAnimLogic.luau") then
	for _, name in ipairs(stage34) do
		table.insert(required, name)
	end
end
for _, name in ipairs(required) do
	local rec = idByName[name]
	if not rec or not rec.id or rec.moderationState ~= "Approved" then
		error("animv81/asset_ids.json needs an Approved id for " .. name)
	end
end

local catalogSource = fs.readFile("animv81/ServerStorage.AnimCatalog.luau")
for _, name in ipairs(required) do
	local rec = idByName[name]
	if string.find(catalogSource, "id = " .. rec.id .. ",", 1, true) == nil then
		error("ServerStorage.AnimCatalog.luau does not carry the recorded id for " .. name)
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
local replicated = mustFind(game, "ReplicatedStorage")
local serverStorage = mustFind(game, "ServerStorage")
local serverScript = mustFind(game, "ServerScriptService")
local starterPlayer = mustFind(game, "StarterPlayer")
local starterScripts = mustFind(starterPlayer, "StarterPlayerScripts")

local changes = 0

local function writeSource(parent: any, name: string, className: string, source: string, label: string)
	local existing = parent:FindFirstChild(name)
	if existing then
		if not existing:IsA(className) then
			error(label .. " exists but is not a " .. className)
		end
		if existing.Source ~= source then
			changes += 1
			print((if apply then "wrote " else "would write ") .. label)
			if apply then
				existing.Source = source
			end
		end
	else
		changes += 1
		print((if apply then "added " else "would add ") .. label)
		if apply then
			local item = roblox.Instance.new(className)
			item.Name = name
			item.Source = source
			item.Parent = parent
		end
	end
end

writeSource(serverStorage, "AnimCatalog", "ModuleScript", catalogSource, "ServerStorage.AnimCatalog")
writeSource(
	replicated,
	"AnimV81Clips",
	"ModuleScript",
	fs.readFile("animv81/anim_v81_clips.luau"),
	"ReplicatedStorage.AnimV81Clips"
)
local animationPlayerSource = string.gsub(
	fs.readFile("animv81/AnimationPlayer.luau"),
	"^%-%-!strict\n",
	"--!nonstrict\n",
	1
)
writeSource(
	replicated,
	"AnimationPlayer",
	"ModuleScript",
	animationPlayerSource,
	"ReplicatedStorage.AnimationPlayer"
)
writeSource(
	serverScript,
	"HatchServer",
	"ModuleScript",
	fs.readFile("animv81/ServerScriptService.HatchServer.luau"),
	"ServerScriptService.HatchServer"
)
if fs.isFile("animv81/ServerScriptService.GameServer.luau") then
	writeSource(
		serverScript,
		"GameServer",
		"Script",
		fs.readFile("animv81/ServerScriptService.GameServer.luau"),
		"ServerScriptService.GameServer"
	)
end
if fs.isFile("animv81/ReplicatedStorage.PlayerAnimLogic.luau") then
	writeSource(
		replicated,
		"PlayerAnimLogic",
		"ModuleScript",
		fs.readFile("animv81/ReplicatedStorage.PlayerAnimLogic.luau"),
		"ReplicatedStorage.PlayerAnimLogic"
	)
end
if fs.isFile("animv81/StarterPlayer.StarterPlayerScripts.MovementClient.luau") then
	writeSource(
		starterScripts,
		"MovementClient",
		"LocalScript",
		fs.readFile("animv81/StarterPlayer.StarterPlayerScripts.MovementClient.luau"),
		"StarterPlayerScripts.MovementClient"
	)
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
