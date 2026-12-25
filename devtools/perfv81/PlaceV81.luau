--!strict
-- PlaceV81: shared read-only helpers for the V81 headroom scripts (Lune + @lune/roblox).
-- Used by audit_parts.luau, apply_perfv81.luau, check_perfv81.luau and export_render_scene.luau.
-- Reads Place1.rbxl only; writes nothing to it.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local PlaceV81: any = {}

local function exists(path: string): boolean
	local ok = pcall(function()
		return fs.metadata(path)
	end)
	return ok
end

PlaceV81.exists = exists

-- Resolve a repo-relative path from either the repo root (apply/audit) or devtools/ (tests).
function PlaceV81.repoPath(rel: string): string
	if exists(rel) then
		return rel
	end
	if exists("../" .. rel) then
		return "../" .. rel
	end
	return rel
end

function PlaceV81.hex(c: any): string
	local function byte(v: number): number
		return math.floor(math.max(0, math.min(255, v * 255 + 0.5)))
	end
	return string.format("#%02X%02X%02X", byte(c.R), byte(c.G), byte(c.B))
end

function PlaceV81.colorFromHex(hex: string): any
	local h = string.upper(hex)
	local r = tonumber(string.sub(h, 2, 3), 16) or 0
	local g = tonumber(string.sub(h, 4, 5), 16) or 0
	local b = tonumber(string.sub(h, 6, 7), 16) or 0
	return roblox.Color3.fromRGB(r, g, b)
end

function PlaceV81.enumValue(enumName: string, item: string): any
	local enumTable = (roblox.Enum :: any)[enumName]
	local value = if enumTable ~= nil then enumTable[item] else nil
	if value == nil then
		error("unknown enum: " .. enumName .. "." .. item)
	end
	return value
end

function PlaceV81.shortEnum(text: string): string
	return (string.gsub(tostring(text), "^Enum%.[A-Za-z]+%.", ""))
end

function PlaceV81.fullName(game: any, inst: any): string
	local segs: { string } = {}
	local cur: any = inst
	while cur ~= nil and cur ~= game do
		table.insert(segs, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(segs, ".")
end

function PlaceV81.resolveDot(game: any, path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function isPart(d: any): boolean
	return d:IsA("BasePart") and d.ClassName ~= "Terrain"
end

-- Count the GUI draw-call proxies attached to one part, with the same formula as measure_v67:
-- enabled SurfaceGui and BillboardGui children of the part, plus their ImageLabel/ImageButton descendants.
local function guiCostOf(part: any): number
	local cost = 0
	for _, child in ipairs(part:GetChildren()) do
		if child.ClassName == "SurfaceGui" then
			if child.Enabled then
				cost += 1
			end
			for _, d in ipairs(child:GetDescendants()) do
				if (d.ClassName == "ImageLabel" or d.ClassName == "ImageButton") then
					cost += 1
				end
			end
		elseif child.ClassName == "BillboardGui" then
			if child.Enabled then
				cost += 1
			end
			for _, d in ipairs(child:GetDescendants()) do
				if (d.ClassName == "ImageLabel" or d.ClassName == "ImageButton") then
					cost += 1
				end
			end
		end
	end
	return cost
end

function PlaceV81.describePart(game: any, part: any): any
	local pos, size = part.CFrame.Position, part.Size
	local rx, ry, rz = part.CFrame:ToOrientation()
	local children: { string } = {}
	for _, child in ipairs(part:GetChildren()) do
		table.insert(children, child.ClassName .. ":" .. child.Name)
	end
	local attrs: { [string]: any } = {}
	for k, v in pairs(part:GetAttributes()) do
		local tv = type(v)
		if tv == "string" or tv == "number" or tv == "boolean" then
			attrs[k] = v
		end
	end
	return {
		path = PlaceV81.fullName(game, part),
		name = part.Name,
		parentPath = PlaceV81.fullName(game, part.Parent),
		parentClass = part.Parent.ClassName,
		className = part.ClassName,
		shape = if part:IsA("Part") then PlaceV81.shortEnum(part.Shape) else "Block",
		colour = PlaceV81.hex(part.Color),
		material = PlaceV81.shortEnum(part.Material),
		transparency = part.Transparency,
		anchored = part.Anchored,
		collide = part.CanCollide,
		touch = part.CanTouch,
		query = part.CanQuery,
		shadow = part.CastShadow,
		x = pos.X,
		y = pos.Y,
		z = pos.Z,
		sx = size.X,
		sy = size.Y,
		sz = size.Z,
		rx = math.deg(rx),
		ry = math.deg(ry),
		rz = math.deg(rz),
		children = children,
		guiCost = guiCostOf(part),
		attributes = attrs,
	}
end

-- Full restorable snapshot of one part (for rollback). CFrames are stored as raw 12 numbers.
function PlaceV81.snapshotPart(game: any, part: any): any
	local cf = part.CFrame
	local rec = PlaceV81.describePart(game, part)
	rec.cframe = { cf:GetComponents() } -- 12 numbers: x, y, z, R00..R22 (round-trips with CFrame.new)
	rec.topSurface = PlaceV81.shortEnum(part.TopSurface)
	rec.bottomSurface = PlaceV81.shortEnum(part.BottomSurface)
	return rec
end

function PlaceV81.readPlace(placePath: string): any
	return roblox.deserializePlace(fs.readFile(placePath))
end

-- All BaseParts (Terrain object excluded), sorted by path, plus script sources and runtime-replaced model info.
function PlaceV81.collect(game: any): any
	local ws = game:GetService("Workspace")
	local parts: { any } = {}
	local sources: { string } = {}
	local seen: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		if isPart(d) then
			local rec = PlaceV81.describePart(game, d)
			-- Stable unique key: siblings can share a name (for example four RebirthAltar.RunePillar),
			-- so the key adds the occurrence number of that full path in read order.
			local n = (seen[rec.path] or 0) + 1
			seen[rec.path] = n
			rec.occurrence = n
			rec.key = rec.path .. "#" .. tostring(n)
			table.insert(parts, rec)
		end
		if d:IsA("LuaSourceContainer") then
			table.insert(sources, d.Source)
		end
	end
	table.sort(parts, function(a, b)
		return a.path < b.path
	end)
	return { parts = parts, sources = sources, workspace = ws }
end

-- Budget numbers using the exact formula of devtools/perfv67/measure_v67.luau (runtime parts fixed
-- at the baseline 893 because saved Workspace geometry does not change the runtime catalog).
function PlaceV81.budget(game: any, runtimeParts: number): any
	local ws = game:GetService("Workspace")
	local parts, visible, surfaceGui, surfaceGuiOn, billboardGui, billboardGuiOn, images = 0, 0, 0, 0, 0, 0, 0
	for _, d in ipairs(ws:GetDescendants()) do
		if isPart(d) then
			parts += 1
			if d.Transparency < 1 then
				visible += 1
			end
		elseif d.ClassName == "SurfaceGui" then
			surfaceGui += 1
			if d.Enabled then
				surfaceGuiOn += 1
			end
		elseif d.ClassName == "BillboardGui" then
			billboardGui += 1
			if d.Enabled then
				billboardGuiOn += 1
			end
		elseif d.ClassName == "ImageLabel" or d.ClassName == "ImageButton" then
			images += 1
		end
	end
	local proxies = visible + runtimeParts + surfaceGui + billboardGui + images + 9
	return {
		workspaceParts = parts,
		visibleParts = visible,
		surfaceGui = surfaceGui,
		surfaceGuiEnabled = surfaceGuiOn,
		billboardGui = billboardGui,
		billboardGuiEnabled = billboardGuiOn,
		images = images,
		runtimeParts = runtimeParts,
		partsTotal = parts + runtimeParts,
		drawCallProxies = proxies,
	}
end

-- Every asset id in the place and in script sources (rbxassetid://... and Content.fromUri text).
function PlaceV81.assetIds(game: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local function addText(text: any)
		if type(text) ~= "string" then
			return
		end
		for id in string.gmatch(text, "rbxassetid://(%d+)") do
			out[id] = true
		end
	end
	for _, d in ipairs(game:GetDescendants()) do
		local cn = d.ClassName
		if cn == "MeshPart" then
			addText(d.MeshId)
		elseif cn == "SpecialMesh" then
			addText(d.MeshId)
			addText(d.TextureId)
		elseif cn == "Decal" or cn == "Texture" then
			pcall(function()
				addText(d.Texture)
			end)
			local ok, content = pcall(function()
				return d.TextureContent
			end)
			if ok and content ~= nil then
				pcall(function()
					addText(content.Uri)
				end)
			end
		elseif cn == "ImageLabel" or cn == "ImageButton" then
			addText(d.Image)
		elseif cn == "ParticleEmitter" then
			addText(d.Texture)
		elseif cn == "Sound" then
			addText(d.SoundId)
		elseif cn == "Sky" then
			for _, prop in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
				addText(d[prop])
			end
		elseif d:IsA("LuaSourceContainer") then
			addText(d.Source)
		end
	end
	return out
end

function PlaceV81.assetDelta(before: { [string]: boolean }, after: { [string]: boolean }): (number, number, { string })
	local added, removed = 0, 0
	local diff: { string } = {}
	for id in pairs(after) do
		if not before[id] then
			added += 1
			table.insert(diff, "+" .. id)
		end
	end
	for id in pairs(before) do
		if not after[id] then
			removed += 1
			table.insert(diff, "-" .. id)
		end
	end
	table.sort(diff)
	return added, removed, diff
end

function PlaceV81.writeJson(path: string, value: any): ()
	fs.writeFile(path, serde.encode("json", value, true))
end

function PlaceV81.readJson(path: string): any
	return serde.decode("json", fs.readFile(path))
end

return PlaceV81
