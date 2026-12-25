--!strict
-- export_zone_scene.luau: read-only dump of every BasePart in the six zone bands for the QC Trees V80
-- stage 3 pass (open-ground check + BEFORE/AFTER zone renders). Nothing in this script writes the place.
--
-- Run from the repo root:
--   lune run devtools/qctreesv80/export_zone_scene.luau
--   lune run devtools/qctreesv80/export_zone_scene.luau --place Place1.rbxl --out devtools/qctreesv80/zone_scene.json
--
-- Output: { place, band, zones: { p1..p6: { gateZ, zlo, zhi, xlo, xhi, parts: [ { path, name, className,
-- shape, pos, size, rot, colour, material, transparency, textures: [ { key, face, tileU, tileV, tint } ] } ] } } }
-- The zone band is x -222..-148, z gateZ-194..gateZ+14, parts whose vertical range touches 15.5..34.
-- Yard parts are skipped (the yard is its own render scene).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "Place1.rbxl"
local outPath = "devtools/qctreesv80/zone_scene.json"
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
local ws = game:GetService("Workspace")
local config = serde.decode("json", fs.readFile("devtools/qctreesv80/qctrees_v80.json"))
local zoneDress = serde.decode("json", fs.readFile("devtools/zonedressv80/zonedress_v80.json"))
local gates: { [string]: number } = {}
for _, z in ipairs(zoneDress.zones) do
	gates[z.id] = z.gateZ
end

local assets: any = serde.decode("json", fs.readFile("terrain_v78/textures/asset_ids.json"))
local keyById: { [string]: string } = {}
for key, meta in pairs(assets.textures) do
	if meta.assetId ~= nil then
		keyById[tostring(meta.assetId)] = key
	end
end

local XLO, XHI = -222.0, -148.0
local YLO, YHI = 15.5, 34.0

local function round(v: number, d: number): number
	local m = 10 ^ d
	return math.floor(v * m + 0.5) / m
end

local function textureInfo(child: any): any?
	local uri = ""
	local content = child.TextureContent
	if content ~= nil then
		local ok, u = pcall(function()
			return content.Uri
		end)
		if ok and type(u) == "string" then
			uri = u
		end
	end
	if uri == "" then
		uri = tostring(child.Texture)
	end
	local id = string.match(uri, "(%d+)") or ""
	local key = keyById[id] or "?"
	local col = child.Color3
	return {
		key = key,
		assetId = id,
		face = tostring(child.Face):gsub("Enum.NormalId.", ""),
		tileU = round(child.StudsPerTileU, 3),
		tileV = round(child.StudsPerTileV, 3),
		tint = string.format("#%02X%02X%02X", math.floor(col.R * 255 + 0.5), math.floor(col.G * 255 + 0.5), math.floor(col.B * 255 + 0.5)),
		transparency = round(child.Transparency, 3),
	}
end

local zonesOut: { [string]: any } = {}
for _, z in ipairs(config.zones) do
	local g = gates[z.id]
	local zlo, zhi = g - 194.0, g + 14.0
	zonesOut[z.id] = { gateZ = g, zlo = zlo, zhi = zhi, xlo = XLO, xhi = XHI, parts = {} }
end

local all: { any } = {}
for _, d in ipairs(ws:GetDescendants()) do
	if d:IsA("BasePart") then
		table.insert(all, d)
	end
end

local counts: { [string]: number } = {}
for _, z in ipairs(config.zones) do
	local id = z.id
	local out = zonesOut[id].parts
	for _, d in ipairs(all) do
		local ok, cf = pcall(function()
			return (d :: any).CFrame
		end)
		if ok and cf ~= nil then
			local p = cf.Position
			local s = (d :: any).Size
			local y0, y1 = p.Y - s.Y / 2, p.Y + s.Y / 2
			if p.X + s.X / 2 >= XLO and p.X - s.X / 2 <= XHI and p.Z + s.Z / 2 >= zonesOut[id].zlo and p.Z - s.Z / 2 <= zonesOut[id].zhi and y1 >= YLO and y0 <= YHI then
				local path = d:GetFullName()
				if not string.find(path, "Workspace.MapAdditions.Yard", 1, true) then
					local shape = "Block"
					local okShape, sv = pcall(function()
						return (d :: any).Shape
					end)
					if okShape and sv ~= nil then
						shape = tostring(sv):gsub("Enum.PartType.", "")
					end
					local colour = (d :: any).Color
					local textures = {}
					for _, ch in ipairs(d:GetChildren()) do
						if ch.ClassName == "Texture" then
							local t = textureInfo(ch)
							if t ~= nil then
								table.insert(textures, t)
							end
						end
					end
					table.insert(out, {
						path = path,
						name = d.Name,
						className = d.ClassName,
						shape = shape,
						pos = { round(p.X, 3), round(p.Y, 3), round(p.Z, 3) },
						size = { round(s.X, 3), round(s.Y, 3), round(s.Z, 3) },
						rot = {
							round(cf.RightVector.X, 6), round(cf.UpVector.X, 6), round(-cf.LookVector.X, 6),
							round(cf.RightVector.Y, 6), round(cf.UpVector.Y, 6), round(-cf.LookVector.Y, 6),
							round(cf.RightVector.Z, 6), round(cf.UpVector.Z, 6), round(-cf.LookVector.Z, 6),
						},
						colour = string.format("#%02X%02X%02X", math.floor(colour.R * 255 + 0.5), math.floor(colour.G * 255 + 0.5), math.floor(colour.B * 255 + 0.5)),
						material = tostring((d :: any).Material):gsub("Enum.Material.", ""),
						transparency = round((d :: any).Transparency, 3),
						textures = textures,
					})
				end
			end
		end
	end
	counts[id] = #out
end

fs.writeFile(outPath, serde.encode("json", { place = placePath, band = { xlo = XLO, xhi = XHI, ylo = YLO, yhi = YHI }, zones = zonesOut }, false))
print(string.format("WROTE %s: p1=%d p2=%d p3=%d p4=%d p5=%d p6=%d parts", outPath, counts.p1, counts.p2, counts.p3, counts.p4, counts.p5, counts.p6))
