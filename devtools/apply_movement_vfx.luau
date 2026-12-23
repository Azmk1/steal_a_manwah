-- apply_movement_vfx.luau: writes the movement VFX layer into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run apply_movement_vfx.luau [placePath] [srcDir]
-- Safe to run again: it replaces StarterPlayer.StarterPlayerScripts.MovementVfx.
--
-- Inserts a Folder "MovementVfx" under StarterPlayer.StarterPlayerScripts holding:
--   MovementVfxMath (ModuleScript): pure number functions for the VFX
--   MovementVfx     (LocalScript) : wind streaks, trail, dust, sparks, dash afterimages
--   AmbientWind     (LocalScript) : light ambient breeze with leaves and paper scraps
-- MovementVfx reads the attributes that MovementClient sets on the HumanoidRootPart:
--   Sprinting, Sliding, WallRunning, WallSide, Dashing
-- Textures are Roblox Image assets; their ids are listed in vfx/asset_ids.json.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "movement"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findChild(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = findChild(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")

local old = StarterPlayerScripts:FindFirstChild("MovementVfx")
if old then
	old:Destroy()
end

local folder = roblox.Instance.new("Folder")
folder.Name = "MovementVfx"

local function addScript(className, name, fileName)
	local inst = roblox.Instance.new(className)
	inst.Name = name
	inst.Source = fs.readFile(srcDir .. "/" .. fileName)
	inst.Parent = folder
	return inst
end

addScript("ModuleScript", "MovementVfxMath", "MovementVfxMath.luau")
addScript("LocalScript", "MovementVfx", "MovementVfx.luau")
addScript("LocalScript", "AmbientWind", "AmbientWind.luau")
folder.Parent = StarterPlayerScripts
print("applied StarterPlayer.StarterPlayerScripts.MovementVfx (MovementVfxMath, MovementVfx, AmbientWind)")

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
