--!strict
-- export_render_dump.luau: read-only render dump of the old Yard.Trees props for the BEFORE renders
-- (QC Trees & Nature V80, step 5). Nothing in this script writes the place.
--
-- Run from the repo root:
--   lune run devtools/qctreesv80/export_render_dump.luau
--   lune run devtools/qctreesv80/export_render_dump.luau --place Place1.rbxl --out devtools/qctreesv80/render_dump.json
--
-- Output: { place, folder, units: { <anchor>: { parts: [{ name, shape, size, pos, rot, colour,
-- material, transparency, tris }] } } }, where rot is the 3x3 rotation matrix in row-major order
-- (R00 R01 R02 R10 R11 R12 R20 R21 R22), part-local -> world, Roblox axes (X right, Y up, Z back).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "Place1.rbxl"
local outPath = "devtools/qctreesv80/render_dump.json"
local args = process.args
local i = 1
while i <= #args do
	local a = args[i]
	if a == "--place" then
		i += 1
		placePath = args[i] or error("--place needs a path")
	elseif a == "--out" then
		i += 1
		outPath = args[i] or error("--out needs a path")
	end
	i += 1
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local workspace = game:GetService("Workspace")
local mapAdditions = workspace:FindFirstChild("MapAdditions")
local yard = mapAdditions and mapAdditions:FindFirstChild("Yard")
local trees = yard and yard:FindFirstChild("Trees")
if not trees then
	error("Workspace.MapAdditions.Yard.Trees not found")
end

local TRI: { [string]: number } = { Block = 12, Ball = 432, Cylinder = 96 }
local units: { [string]: any } = {}
local order: { string } = {}
local function round(v: number, d: number): number
	local m = 10 ^ d
	return math.floor(v * m + 0.5) / m
end

local unitParts: { [string]: { any } } = {}
for _, c in ipairs(trees:GetChildren()) do
	if c:IsA("BasePart") then
		local name = c.Name
		local key = ""
		if string.sub(name, 1, 5) == "Bush_" then
			key = "Bush_" .. (string.match(name, "^Bush_([%d]+)_[%d]+$") or "?")
		elseif string.sub(name, 1, 4) == "Palm" then
			key = "Palm_" .. (string.match(name, "^Palm%a+_([%d]+)") or "?")
		else
			key = "Tree_" .. (string.match(name, "^Tree%a+_([%d]+)") or "?")
		end
		if not unitParts[key] then
			unitParts[key] = {}
			table.insert(order, key)
		end
		table.insert(unitParts[key], c)
	end
end
table.sort(order, function(a: string, b: string): boolean
	local pa, na = string.match(a, "^(%a+)_(%d+)$")
	local pb, nb = string.match(b, "^(%a+)_(%d+)$")
	if pa ~= pb then
		return (pa or "") < (pb or "")
	end
	return tonumber(na) < tonumber(nb)
end)
for _, key in ipairs(order) do
	local parts = {}
	for _, c in ipairs(unitParts[key]) do
		if c:IsA("BasePart") then
			local shape = "Block"
			local okShape, shapeVal = pcall(function()
				return (c :: any).Shape
			end)
			if okShape and shapeVal ~= nil then
				shape = tostring(shapeVal):gsub("Enum.PartType.", "")
			end
			local cf = (c :: any).CFrame
			local pos = cf.Position
			local right = cf.RightVector
			local up = cf.UpVector
			local look = cf.LookVector
			local colour = (c :: any).Color
			local mat = (c :: any).Material
			table.insert(parts, {
				name = c.Name,
				shape = shape,
				size = { round((c :: any).Size.X, 4), round((c :: any).Size.Y, 4), round((c :: any).Size.Z, 4) },
				pos = { round(pos.X, 4), round(pos.Y, 4), round(pos.Z, 4) },
				rot = {
					round(right.X, 6), round(up.X, 6), round(-look.X, 6),
					round(right.Y, 6), round(up.Y, 6), round(-look.Y, 6),
					round(right.Z, 6), round(up.Z, 6), round(-look.Z, 6),
				},
				colour = string.format(
					"#%02X%02X%02X",
					math.floor(colour.R * 255 + 0.5),
					math.floor(colour.G * 255 + 0.5),
					math.floor(colour.B * 255 + 0.5)
				),
				material = tostring(mat):gsub("Enum.Material.", ""),
				transparency = round((c :: any).Transparency, 3),
				tris = TRI[shape] or 0,
			})
		end
	end
	units[key] = { parts = parts }
end

local out = {
	place = placePath,
	folder = "Workspace.MapAdditions.Yard.Trees",
	unitOrder = order,
	units = units,
}
fs.writeFile(outPath, serde.encode("json", out, false))
print(string.format("WROTE %s: %d units, %d parts", outPath, #order, (function()
	local n = 0
	for _, k in ipairs(order) do
		n += #units[k].parts
	end
	return n
end)()))
