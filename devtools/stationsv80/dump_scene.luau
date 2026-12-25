--!strict
-- dump_scene.luau: read-only snapshot of Workspace BaseParts (full CFrame basis) for the 0.80.0 renders.
-- Run from devtools/: lune run stationsv80/dump_scene.luau [place path] [out json]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = process.args[1] or "../Place1.rbxl"
local outPath = process.args[2] or "stationsv80/scene_v80.json"
local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")

local function vec(v: any): { number }
	return { v.X, v.Y, v.Z }
end

local parts = {}
for _, c in ipairs(ws:GetDescendants()) do
	if c:IsA("BasePart") and c.ClassName ~= "Terrain" then
		local p = c.CFrame.Position
		local s = c.Size
		local cf = c.CFrame
		local shape = "Block"
		if c:IsA("Part") then
			local sh = tostring(c.Shape)
			if string.find(sh, "Cylinder") then
				shape = "Cylinder"
			elseif string.find(sh, "Ball") then
				shape = "Ball"
			end
		end
		table.insert(parts, {
			name = c.Name,
			path = string.gsub(c:GetFullName(), "%.", "/"),
			className = c.ClassName,
			x = p.X,
			y = p.Y,
			z = p.Z,
			sx = s.X,
			sy = s.Y,
			sz = s.Z,
			right = vec(cf.RightVector),
			up = vec(cf.UpVector),
			look = vec(cf.LookVector),
			r = math.floor(c.Color.R * 255 + 0.5),
			g = math.floor(c.Color.G * 255 + 0.5),
			b = math.floor(c.Color.B * 255 + 0.5),
			transparency = c.Transparency,
			material = tostring(c.Material),
			shape = shape,
			collide = c.CanCollide,
		})
	end
end
fs.writeFile(outPath, serde.encode("json", { parts = parts, count = #parts }, true))
print("parts", #parts)
