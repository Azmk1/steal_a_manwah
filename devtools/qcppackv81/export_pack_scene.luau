--!strict
-- export_pack_scene.luau: read-only scene dump for the promo/qcppackv81 software renders.
-- Run from devtools/: lune run qcppackv81/export_pack_scene.luau <place path> <out json>
-- Dumps every visible BasePart in the pack podium zones (p1..p6) and plots 1 and 5 (hatch pads)
-- with its full CFrame basis. The place is never written.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = process.args[1] or "../Place1.rbxl"
local outPath = process.args[2] or "qcppackv81/scene_before.json"
local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")

local PODIUM_Z = { 354, 154, -46, -246, -446, -646 }
local REGIONS: { any } = {}
for i, z in ipairs(PODIUM_Z) do
	table.insert(REGIONS, { "podium_p" .. tostring(i), -183.5, 19.0, z, 12, 6, 12 })
end
for _, plot in ipairs({ { 1, -200 }, { 5, -8 } }) do
	table.insert(REGIONS, { "hatch_plot" .. tostring(plot[1]), plot[2], 18.0, 705, 14, 5, 14 })
end

local function vec(v: any): { number }
	return { v.X, v.Y, v.Z }
end

local parts: { any } = {}
for _, c in ipairs(ws:GetDescendants()) do
	if c:IsA("BasePart") and c.ClassName ~= "Terrain" and c.Transparency < 0.98 then
		local p = c.CFrame.Position
		for _, r in ipairs(REGIONS) do
			if math.abs(p.X - r[2]) <= r[5] and math.abs(p.Y - r[3]) <= r[6] and math.abs(p.Z - r[4]) <= r[7] then
				local shape = "Block"
				if c:IsA("Part") then
					local sh = tostring(c.Shape)
					if string.find(sh, "Cylinder") then
						shape = "Cylinder"
					elseif string.find(sh, "Ball") then
						shape = "Ball"
					end
				end
				local cf = c.CFrame
				table.insert(parts, {
					region = r[1],
					name = c.Name,
					path = c:GetFullName(),
					x = p.X,
					y = p.Y,
					z = p.Z,
					sx = c.Size.X,
					sy = c.Size.Y,
					sz = c.Size.Z,
					right = vec(cf.RightVector),
					up = vec(cf.UpVector),
					look = vec(cf.LookVector),
					r = math.floor(c.Color.R * 255 + 0.5),
					g = math.floor(c.Color.G * 255 + 0.5),
					b = math.floor(c.Color.B * 255 + 0.5),
					transparency = c.Transparency,
					material = (string.gsub(tostring(c.Material), "^Enum%.Material%.", "")),
					shape = shape,
				})
			end
		end
	end
end
fs.writeFile(outPath, serde.encode("json", { parts = parts, count = #parts, source = placePath }, true))
print(string.format("[qcppackv81] scene %s: %d parts from %s", outPath, #parts, placePath))
