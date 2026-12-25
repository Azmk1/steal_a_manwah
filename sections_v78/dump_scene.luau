--!strict
-- dump_scene.luau: read-only snapshot of Workspace BaseParts for sections_v78 renders and checks.
-- Run from repo root: lune run sections_v78/dump_scene.luau [place path] [out json]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

-- Optional args: <place path> <out json> (defaults: Place1.rbxl, sections_v78/scene_v77.json)
local placePath = process.args[1] or "Place1.rbxl"
local outPath = process.args[2] or "sections_v78/scene_v77.json"
local game = roblox.deserializePlace(fs.readFile(placePath))
local function find(parent, name)
	for _, c in ipairs(parent:GetChildren()) do
		if c.Name == name then
			return c
		end
	end
	return nil
end
local ws = find(game, "Workspace") :: any
local parts = {}
local function hasDesc(inst, className)
	for _, d in ipairs(inst:GetDescendants()) do
		if d.ClassName == className then
			return true
		end
	end
	return false
end
local function walk(inst, prefix)
	local kids = inst:GetChildren()
	table.sort(kids, function(a, b)
		return a.Name < b.Name
	end)
	for _, c in ipairs(kids) do
		local path = prefix .. "/" .. c.Name
		if c:IsA("BasePart") then
			local p = c.CFrame.Position
			local s = c.Size
			local rx, ry, rz = c.CFrame:ToOrientation()
			table.insert(parts, {
				name = c.Name,
				path = path,
				className = c.ClassName,
				x = p.X,
				y = p.Y,
				z = p.Z,
				sx = s.X,
				sy = s.Y,
				sz = s.Z,
				yaw = math.deg(ry),
				rx = math.deg(rx),
				rz = math.deg(rz),
				r = math.floor(c.Color.R * 255 + 0.5),
				g = math.floor(c.Color.G * 255 + 0.5),
				b = math.floor(c.Color.B * 255 + 0.5),
				transparency = c.Transparency,
				material = tostring(c.Material),
				shape = (if c:IsA("Part") then tostring(c.Shape) else "Block"),
				collide = c.CanCollide,
				surfaceGui = hasDesc(c, "SurfaceGui"),
				billboardGui = hasDesc(c, "BillboardGui"),
				prompt = hasDesc(c, "ProximityPrompt"),
				light = hasDesc(c, "PointLight"),
			})
		elseif c.ClassName ~= "Terrain" and c.ClassName ~= "Camera" and not c:IsA("Folder") and not c:IsA("Model") then
			-- skip GUI descendants leaf classes
		end
		if c.ClassName == "Model" or c.ClassName == "Folder" or c.ClassName == "SpawnLocation" then
			walk(c, path)
		end
	end
end
walk(ws, "Workspace")
fs.writeFile(outPath, serde.encode("json", { parts = parts, count = #parts }, true))
print("parts", #parts)
