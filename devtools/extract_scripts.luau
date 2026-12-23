-- extract_scripts.luau: read-only export of the game's own scripts.
-- Copies script sources out of Place1.rbxl into devtools/extracted/ as .luau files.
-- Skips the ServerStorage.LegacyTemplate copy so the export stays small.
-- The place file is never modified.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local outDir = process.args[2] or "extracted"

local game = roblox.deserializePlace(fs.readFile(placePath))

pcall(fs.writeDir, outDir)

local count = 0
for _, d in ipairs(game:GetDescendants()) do
	local class = d.ClassName
	if class == "Script" or class == "LocalScript" or class == "ModuleScript" then
		local path = d:GetFullName()
		if not string.find(path, "LegacyTemplate", 1, true) then
			local ok, src = pcall(function()
				return d.Source
			end)
			if ok and type(src) == "string" then
				fs.writeFile(outDir .. "/" .. path .. ".luau", src)
				count += 1
				print("extracted " .. class .. " " .. path)
			end
		end
	end
end

print(string.format("Extracted %d scripts to %s/", count, outDir))
