--!strict
-- export_station_scene.luau: read-only scene dump for the promo/qcstations_v81 software renders.
-- Run from devtools/: lune run qcstationsv81/export_station_scene.luau <place path> <out json>
-- Dumps every visible BasePart inside the station regions (helper stand, rebirth altar, upgrade
-- board, plot 1 and 2, zone 1 gate + sign, spawn sign) with its full CFrame basis.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = process.args[1] or "../Place1.rbxl"
local outPath = process.args[2] or "qcstationsv81/scene_before.json"
local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")

local REGIONS = {
	{ "helper_stand", 42, 21, 690, 14, 14, 14 },
	{ "rebirth_altar", 72, 20, 700, 14, 14, 14 },
	{ "upgrade_board", -262, 21, 656, 14, 14, 14 },
	{ "plot", -200, 18, 700, 26, 12, 32 },
	{ "plot2", -152, 18, 700, 26, 12, 32 },
	{ "gate", -183.5, 30, 320, 88, 26, 100 },
	{ "spawn", -188, 22, 416, 14, 10, 14 },
}

local function vec(v: any): { number }
	return { v.X, v.Y, v.Z }
end

local parts: { any } = {}
for _, c in ipairs(ws:GetDescendants()) do
	if c:IsA("BasePart") and c.ClassName ~= "Terrain" and c.Transparency < 0.98 then
		local p = c.CFrame.Position
		local region = nil
		for _, r in ipairs(REGIONS) do
			if math.abs(p.X - r[2]) <= r[5] and math.abs(p.Y - r[3]) <= r[6] and math.abs(p.Z - r[4]) <= r[7] then
				region = r[1]
				break
			end
		end
		if region ~= nil then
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
				region = region,
				name = c.Name,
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
fs.writeFile(outPath, serde.encode("json", { parts = parts, count = #parts, source = placePath }, true))
print(string.format("[qcstationsv81] scene %s: %d parts from %s", outPath, #parts, placePath))
