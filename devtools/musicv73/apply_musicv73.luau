--!strict
-- apply_musicv73.luau: 0.73.0 (Roblox v65) Zone Music Loop Pass place patch.
-- Run from devtools/: lune run musicv73/apply_musicv73.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
--
-- What it does:
--   ReplicatedStorage.AudioLogic      (v73 zone music ids, ZoneLoopTracks -> zone_pN_music,
--                                      fallback chain, SLOW MODE helper, one-track invariant helpers)
--   ReplicatedStorage.AudioController (reuses one Sound per zone under SoundService, pauses music
--                                      when the window is not focused and resumes it, pauses any
--                                      other playing music track on a zone change, SLOW MODE helper)
--   ReplicatedStorage.GameConfig      (Version 0.73.0)
--   SoundService                       (one Sound per zone: SamMusic_zone_pN_music, Looped, Volume 0,
--                                      SoundGroup Music, SoundId from audio/asset_ids_v73.json)
-- No price, income, Speed, look, HUD layout, movement, save or economy value is changed.
-- See docs/MUSIC_V73.md.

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
local soundService = mustFind(game, "SoundService")

writeSource(mustFind(replicatedStorage, "AudioLogic"), "musicv73/ReplicatedStorage.AudioLogic.luau")
writeSource(mustFind(replicatedStorage, "AudioController"), "musicv73/ReplicatedStorage.AudioController.luau")
writeSource(mustFind(replicatedStorage, "GameConfig"), "musicv73/ReplicatedStorage.GameConfig.luau")

-- One Sound per zone under SoundService, named SamMusic_zone_pN_music (the name AudioController reuses).
local manifest = serde.decode("json", fs.readFile("../audio/asset_ids_v73.json"))
local musicGroup = mustFind(soundService, "Music")
for zone = 1, 6 do
	local key = "zone_p" .. tostring(zone) .. "_music"
	local entry = manifest.slots[key]
	if not entry or type(entry.rbxAssetId) ~= "string" then
		error("audio/asset_ids_v73.json has no uploaded id for " .. key)
	end
	local name = "SamMusic_" .. key
	local snd = soundService:FindFirstChild(name)
	if not snd then
		changes += 1
		print((if apply then "added " else "would add ") .. "SoundService." .. name .. " (" .. entry.rbxAssetId .. ")")
		if apply then
			snd = roblox.Instance.new("Sound")
			snd.Name = name
			snd.Parent = soundService
		end
	end
	if apply and snd then
		if snd.SoundId ~= entry.rbxAssetId then
			changes += 1
			snd.SoundId = entry.rbxAssetId
		end
		if snd.Looped ~= true then
			changes += 1
			snd.Looped = true
		end
		if snd.Volume ~= 0 then
			changes += 1
			snd.Volume = 0
		end
		if snd.SoundGroup ~= musicGroup then
			changes += 1
			snd.SoundGroup = musicGroup
		end
	end
end
if apply and soundService:GetAttribute("MusicV73") ~= true then
	soundService:SetAttribute("MusicV73", true)
	changes += 1
end

if apply and changes > 0 then
	fs.writeFile(placePath, roblox.serializePlace(game))
end
print(
	if changes == 0
		then "no changes"
		else string.format("%d change(s) %s", changes, if apply then "applied" else "pending (run with --apply)")
)
