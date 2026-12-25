-- export_poses.luau: writes the sampled ANIM_V81 poses (stages 1, 2 and 3) to JSON for the preview renderer.
-- Run from devtools/:  lune run animv81/export_poses.luau
-- Writes animv81/anim_v81_sampled.json (same numbers AnimationPlayer produces at runtime).

local fs = require("@lune/fs")
local serde = require("@lune/serde")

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

local out = { fps = Clips.Fps, clips = {} }
for _, name in ipairs(Clips.Order) do
	local sampled = Player:sampleClip(name)
	table.insert(out.clips, {
		name = name,
		frames = sampled.clip.frames,
		loop = sampled.clip.loop,
		frameData = sampled.frames,
	})
end
fs.writeFile("animv81/anim_v81_sampled.json", serde.encode("json", out, true) .. "\n")
print("wrote animv81/anim_v81_sampled.json (" .. #out.clips .. " clips)")
