-- export_rbxmx.luau: writes every ANIM_V81 clip (stages 1 and 2) as upload-ready KeyframeSequence .rbxmx files.
-- Run from devtools/:  lune run animv81/export_rbxmx.luau
-- Output: animv81/out/rbxmx/<clip>.rbxmx for idle_heavy_v81, walk_heavy_v81, hatch_pop_v81, hatch_land_v81, celebrate_v81, carry_card_v81
-- These are the same bytes AnimationPlayer.toRbxmx produces; upload them to group 5809182 with the
-- repo uploader, then pass the returned asset ids to AnimationPlayer.prepareRig.

local fs = require("@lune/fs")

local BASE = getfenv(0)
local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local chunk = loadstring(fs.readFile(path), "@" .. path)
	setfenv(chunk, env)
	return chunk()
end

local Clips = loadModule("animv81/anim_v81_clips.luau", sandbox({}))
local AnimationPlayer = loadModule("animv81/AnimationPlayer.luau", sandbox({}))
local Player = AnimationPlayer.new(Clips)

if not fs.isDir("animv81/out") then
	fs.writeDir("animv81/out")
end
if not fs.isDir("animv81/out/rbxmx") then
	fs.writeDir("animv81/out/rbxmx")
end

for _, name in ipairs(Clips.Order) do
	local issues = Player:validate(name)
	if #issues > 0 then
		error(name .. " failed validation: " .. table.concat(issues, "; "))
	end
	local xml = Player:toRbxmx(name)
	local path = "animv81/out/rbxmx/" .. name .. ".rbxmx"
	fs.writeFile(path, xml)
	print(string.format("wrote %s (%d bytes, %d frames, %s)", path, #xml, Clips.Clips[name].frames, Clips.Clips[name].priority))
end
