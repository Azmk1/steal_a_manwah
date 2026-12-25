--!strict
-- export_render_scene.luau: read-only scene dump for the promo/perfv81 phone renders.
-- Run from the repo root (or devtools/):
--   lune run devtools/perfv81/export_render_scene.luau <place> <out.json>
-- Dumps every visible BasePart (Transparency < 1, Terrain excluded) with colour, material, shape,
-- size, position and rotation. The Python renderer draws BEFORE from the baseline copy and AFTER
-- from the applied copy with the same cameras. Read-only: never writes the place.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("./PlaceV81")

local placePath = process.args[1] or "Place1.rbxl"
local outPath = process.args[2] or "devtools/perfv81/render_scene.json"

local game = PlaceV81.readPlace(placePath)
local ws = game:GetService("Workspace")
local parts: { any } = {}
for _, d in ipairs(ws:GetDescendants()) do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" and d.Transparency < 1 then
		if d.Transparency >= 0.99 then
			continue
		end
		local p, s = d.CFrame.Position, d.Size
		if p.Y > 180 or p.Y < 5 then
			continue
		end
		local rx, ry, rz = d.CFrame:ToOrientation()
		table.insert(parts, {
			name = d.Name,
			x = p.X,
			y = p.Y,
			z = p.Z,
			sx = s.X,
			sy = s.Y,
			sz = s.Z,
			rx = math.deg(rx),
			ry = math.deg(ry),
			rz = math.deg(rz),
			colour = PlaceV81.hex(d.Color),
			mat = PlaceV81.shortEnum(d.Material),
			shape = if d:IsA("Part") then PlaceV81.shortEnum(d.Shape) else "Block",
			tr = d.Transparency,
		})
	end
end
PlaceV81.writeJson(outPath, { place = placePath, count = #parts, parts = parts })
print(string.format("render scene: %d visible parts from %s -> %s", #parts, placePath, outPath))
