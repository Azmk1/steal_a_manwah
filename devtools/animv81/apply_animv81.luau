--!strict
-- apply_animv81.luau: 0.85.0 ANIM_V81 stage 1 wiring for the units.
-- Run from devtools/:
--   lune run animv81/apply_animv81.luau            dry run (default)
--   lune run animv81/apply_animv81.luau --apply    write ../Place1.rbxl
--
-- Writes ServerStorage.AnimCatalog from animv81/ServerStorage.AnimCatalog.luau (the two approved heavy
-- clip ids from animv81/asset_ids.json, unitClipFor: idle -> idle_heavy_v81, walk -> walk_heavy_v81) and
-- updates the ServerScriptService.HatchServer idle alternation guard so the new idle name does not toggle.
-- Keeps the stock R15 fallback and the Animator:LoadAnimation loader path (R15AnimClips). Idempotent.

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

local catalogSource = fs.readFile("animv81/ServerStorage.AnimCatalog.luau")
for _, name in ipairs({ "idle_heavy_v81", "walk_heavy_v81" }) do
	local rec = idByName[name]
	if not rec or not rec.id or rec.moderationState ~= "Approved" then
		error("animv81/asset_ids.json needs an Approved id for " .. name)
	end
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
local catalog = mustFind(mustFind(game, "ServerStorage"), "AnimCatalog")
local hatch = mustFind(mustFind(game, "ServerScriptService"), "HatchServer")

local changes = 0

if catalog.Source ~= catalogSource then
	changes += 1
	print((if apply then "wrote " else "would write ") .. "ServerStorage.AnimCatalog")
	if apply then
		catalog.Source = catalogSource
	end
end

local oldComment =
	"-- Play a clip when it changes. R15 rigs first try the custom clip from AnimCatalog (idle_breathe / idle_look\n\t-- alternate, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) and keep the stock R15 clip as"
local newComment =
	"-- Play a clip when it changes. R15 rigs first try the custom clip from AnimCatalog (idle_heavy_v81, walk_heavy_v81,\n\t-- run_fast, celebrate, carry_card, struggle_pull) and keep the stock R15 clip as"
local oldGuard = '\t\t\t\t\tif actor.currentClip ~= "idle_breathe" and actor.currentClip ~= "idle_look" then'
local newGuard =
	'\t\t\t\t\tif actor.currentClip ~= "idle_heavy_v81" and actor.currentClip ~= "idle_breathe" and actor.currentClip ~= "idle_look" then'

local hatchSource = hatch.Source
if string.find(hatchSource, newComment, 1, true) == nil then
	local at = string.find(hatchSource, oldComment, 1, true)
	if not at then
		error("ServerScriptService.HatchServer: playClip comment anchor not found")
	end
	if string.find(hatchSource, oldComment, at + 1, true) then
		error("ServerScriptService.HatchServer: playClip comment anchor found twice")
	end
	hatchSource = string.sub(hatchSource, 1, at - 1) .. newComment .. string.sub(hatchSource, at + #oldComment)
	changes += 1
	print((if apply then "wrote " else "would write ") .. "ServerScriptService.HatchServer comment")
end
if string.find(hatchSource, newGuard, 1, true) == nil then
	local at = string.find(hatchSource, oldGuard, 1, true)
	if not at then
		error("ServerScriptService.HatchServer: idle guard anchor not found")
	end
	if string.find(hatchSource, oldGuard, at + 1, true) then
		error("ServerScriptService.HatchServer: idle guard anchor found twice")
	end
	hatchSource = string.sub(hatchSource, 1, at - 1) .. newGuard .. string.sub(hatchSource, at + #oldGuard)
	changes += 1
	print((if apply then "wrote " else "would write ") .. "ServerScriptService.HatchServer idle guard")
end
if apply and changes > 0 then
	hatch.Source = hatchSource
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
