--!strict
-- export_render_dump.luau: read-only scene dump for the ZoneDress V80 Blender renders.
-- Run from devtools/:
--   lune run zonedressv80/export_render_dump.luau [place] [out json]
-- Defaults: ../Place1.rbxl -> zonedressv80/render_dump.json
-- Dumps every visible BasePart (except Terrain object) in the lane corridor with its transform,
-- colour, material, shape, transparency and Texture children, plus the reskin host anchors and
-- banner wall anchors. The Python renderer builds "before" (raw place) and "after" (spec applied).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = process.args[1] or "../Place1.rbxl"
local outPath = process.args[2] or "zonedressv80/render_dump.json"
local specPath = "zonedressv80/zonedress_v80.json"

local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")
local spec: any = serde.decode("json", fs.readFile(specPath))

local function hex(c: any): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(math.max(0, math.min(255, c.R * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.G * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.B * 255 + 0.5)))
	)
end

local function fullName(inst: any): string
	local segs = {}
	local cur = inst
	while cur ~= nil and cur ~= game do
		table.insert(segs, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(segs, ".")
end

local function assetIdOf(t: any): string
	local ok, uri = pcall(function()
		return t.TextureContent.Uri
	end)
	if ok and type(uri) == "string" then
		return uri
	end
	return tostring(t.Texture)
end

local parts = {}
for _, d in ipairs(ws:GetDescendants()) do
	if not d:IsA("BasePart") or d.ClassName == "Terrain" then
		continue
	end
	local p = d.CFrame.Position
	local s = d.Size
	if p.Y > 70 or p.X < -274 or p.X > -94 or p.Z < -842 or p.Z > 404 then
		continue
	end
	if d.Transparency >= 0.99 then
		continue
	end
	local rx, ry, rz = d.CFrame:ToOrientation()
	local textures = {}
	for _, ch in ipairs(d:GetChildren()) do
		if ch.ClassName == "Texture" then
			table.insert(textures, {
				assetId = assetIdOf(ch),
				face = tostring(ch.Face):gsub("Enum.NormalId.", ""),
				u = ch.StudsPerTileU,
				v = ch.StudsPerTileV,
				tint = hex(ch.Color3),
				name = ch.Name,
			})
		end
	end
	table.insert(parts, {
		name = d.Name,
		path = fullName(d),
		x = p.X,
		y = p.Y,
		z = p.Z,
		sx = s.X,
		sy = s.Y,
		sz = s.Z,
		yaw = math.deg(ry),
		rx = math.deg(rx),
		rz = math.deg(rz),
		colour = hex(d.Color),
		mat = tostring(d.Material):gsub("Enum.Material.", ""),
		shape = (if d:IsA("Part") then tostring(d.Shape):gsub("Enum.PartType.", "") else "Block"),
		tr = d.Transparency,
		textures = textures,
	})
end

-- Anchors (raw look of the reskinned hosts + banner walls) so the renderer can show "before" and "after".
local function findName(name: string): any
	for _, d in ipairs(ws:GetDescendants()) do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local anchors = {}
for _, r in ipairs(spec.reskins) do
	local host = findName(r.host)
	if host ~= nil then
		local p, s = host.CFrame.Position, host.Size
		anchors[r.path] = { x = p.X, y = p.Y, z = p.Z, sx = s.X, sy = s.Y, sz = s.Z, colour = hex(host.Color), mat = tostring(host.Material):gsub("Enum.Material.", ""), shape = tostring(host.Shape):gsub("Enum.PartType.", "") }
	end
end
local walls = {}
for _, b in ipairs(spec.banners) do
	local wall: any = nil
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == string.match(b.path, "([^%.]+)$") and d.Parent.Name == "ZoneDeco_" .. b.zone then
			wall = d
			break
		end
	end
	if wall ~= nil then
		local p, s = wall.CFrame.Position, wall.Size
		walls[b.path] = { x = p.X, y = p.Y, z = p.Z, sx = s.X, sy = s.Y, sz = s.Z, colour = hex(wall.Color) }
	end
end

fs.writeFile(outPath, serde.encode("json", {
	count = #parts,
	anchors = anchors,
	walls = walls,
	parts = parts,
}, true))
print(string.format("render dump: %d parts -> %s", #parts, outPath))
