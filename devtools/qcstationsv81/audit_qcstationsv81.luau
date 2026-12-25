--!strict
-- audit_qcstationsv81.luau: read-only audit dump for the Stations and Signs QC pass V81.
-- Walks the world-side stations, boards, fences, gates and signs in Place1.rbxl and writes
-- devtools/qcstationsv81/audit_v81.json: every part (position, CFrame basis, size, colour,
-- material, transparency, collision) plus the GUI / prompt nodes that carry the sign text.
-- It never writes Place1.rbxl.
--
-- Run from the repo root or devtools/:
--   lune run devtools/qcstationsv81/audit_qcstationsv81.luau
--   lune run devtools/qcstationsv81/audit_qcstationsv81.luau --place /tmp/Place.rbxl --out /tmp/audit.json

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function pick(rels: { string }): string
	for _, rel in ipairs(rels) do
		if fs.isFile(rel) then
			return rel
		end
	end
	return rels[#rels]
end

local placePath = flag("--place") or pick({ "Place1.rbxl", "../Place1.rbxl" })
local outPath = flag("--out") or pick({ "devtools/qcstationsv81/audit_v81.json", "qcstationsv81/audit_v81.json" })
local game = roblox.deserializePlace(fs.readFile(placePath))
local rep = game:GetService("ReplicatedStorage")
local ws = game:GetService("Workspace")

local function v3(v: any): { number }
	return { v.X, v.Y, v.Z }
end

local FAMILIES: { { key: string, paths: { string } } } = {
	{ key = "helper_stand", paths = { "Workspace.MapAdditions.HelperStand", "Workspace.MapAdditions.SectionsV78.Stations.HelperBeacon" } },
	{ key = "rebirth_altar", paths = { "Workspace.MapAdditions.RebirthAltar", "Workspace.MapAdditions.SectionsV78.Stations.AltarFlames" } },
	{ key = "upgrade_board", paths = { "Workspace.MapAdditions.Yard.Props.UpgradeBoardModel", "Workspace.MapAdditions.SectionsV78.Stations.BoardFinial" } },
	{ key = "plot_yard", paths = {}, plot = true },
	{ key = "gates", paths = {}, gate = true },
	{ key = "zone_labels", paths = { "Workspace.MapAdditions.Signs", "Workspace.MapAdditions.Zones" }, zoneLabel = true },
	{ key = "spawn_sign", paths = { "Workspace.MapAdditions.SectionsV78.SafeZone.SpawnFrame", "Workspace.MapAdditions.SpawnLocation" } },
	{ key = "plot_dividers", paths = { "Workspace.MapAdditions.SectionsV78.PlotRow.PlotDividers" } },
}

local function resolve(dotPath: string): any?
	local node: any = game
	for part in string.gmatch(dotPath, "[^%.]+") do
		node = node:FindFirstChild(part)
		if node == nil then
			return nil
		end
	end
	return node
end

local GUI_CLASSES: { [string]: boolean } = {
	SurfaceGui = true,
	BillboardGui = true,
	TextLabel = true,
	TextButton = true,
	Frame = true,
	ImageLabel = true,
	UIStroke = true,
	UICorner = true,
	UIGradient = true,
	UIPadding = true,
	UITextSizeConstraint = true,
	ProximityPrompt = true,
	PointLight = true,
	SpotLight = true,
	Texture = true,
	Decal = true,
}

local function conv(v: any): any
	local t = typeof(v)
	if t == "EnumItem" then
		return tostring(v)
	elseif t == "Color3" then
		return { math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5) }
	elseif t == "UDim2" then
		return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
	elseif t == "UDim" then
		return { v.Scale, v.Offset }
	elseif t == "Vector2" then
		return { v.X, v.Y }
	elseif t == "Vector3" then
		return { v.X, v.Y, v.Z }
	elseif t == "CFrame" then
		return {
			v.Position.X,
			v.Position.Y,
			v.Position.Z,
			v.RightVector.X,
			v.RightVector.Y,
			v.RightVector.Z,
			v.UpVector.X,
			v.UpVector.Y,
			v.UpVector.Z,
			v.LookVector.X,
			v.LookVector.Y,
			v.LookVector.Z,
		}
	elseif t == "boolean" or t == "number" or t == "string" then
		return v
	end
	return tostring(v)
end

local PROPS = {
	"Face",
	"SizingMode",
	"Enabled",
	"MaxDistance",
	"Text",
	"TextScaled",
	"TextSize",
	"Font",
	"TextColor3",
	"BackgroundColor3",
	"BackgroundTransparency",
	"ZIndex",
	"Texture",
	"Color3",
	"Color",
	"StudsPerTileU",
	"StudsPerTileV",
	"Transparency",
	"Thickness",
	"Brightness",
	"Range",
	"ActionText",
	"ObjectText",
	"HoldDuration",
	"RequiresLineOfSight",
	"UIOffset",
	"Size",
	"Position",
	"SizeOffset",
	"StudsOffset",
	"Active",
	"AlwaysOnTop",
	"LightInfluence",
	"Visible",
	"Adornee",
	"Enabled",
	"CornerRadius",
	"Image",
}

local function get(inst: any, prop: string): any
	local ok, v = pcall(function()
		return inst[prop]
	end)
	if ok then
		return v
	end
	return nil
end

local items: { any } = {}
local function walk(inst: any, family: string, rootPath: string, repr: string)
	local cn = inst.ClassName
	local rec: any = {
		path = inst:GetFullName(),
		family = family,
		rootPath = rootPath,
		repr = repr,
		className = cn,
		name = inst.Name,
	}
	local okA, attrs = pcall(function()
		return inst:GetAttributes()
	end)
	if okA and next(attrs) ~= nil then
		rec.attrs = attrs
	end
	if inst:IsA("BasePart") then
		local cf = inst.CFrame
		local s = inst.Size
		rec.isPart = true
		rec.pos = v3(cf.Position)
		rec.size = v3(s)
		rec.right = v3(cf.RightVector)
		rec.up = v3(cf.UpVector)
		rec.look = v3(cf.LookVector)
		rec.rgb = { math.floor(inst.Color.R * 255 + 0.5), math.floor(inst.Color.G * 255 + 0.5), math.floor(inst.Color.B * 255 + 0.5) }
		rec.material = tostring(inst.Material)
		rec.transparency = inst.Transparency
		rec.collide = inst.CanCollide
		rec.query = inst.CanQuery
		rec.touch = inst.CanTouch
		rec.anchored = inst.Anchored
		rec.shape = if inst:IsA("Part") then tostring(inst.Shape) else ""
		rec.className = cn
		-- world AABB of the part
		local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
		local min = { math.huge, math.huge, math.huge }
		local max = { -math.huge, -math.huge, -math.huge }
		for _, sx in ipairs({ -hx, hx }) do
			for _, sy in ipairs({ -hy, hy }) do
				for _, sz in ipairs({ -hz, hz }) do
					local w = v3(cf.Position + cf.RightVector * sx + cf.UpVector * sy + cf.LookVector * sz)
					for i = 1, 3 do
						min[i] = math.min(min[i], w[i])
						max[i] = math.max(max[i], w[i])
					end
				end
			end
		end
		rec.aabb = { min[1], min[2], min[3], max[1], max[2], max[3] }
	end
	if GUI_CLASSES[cn] then
		for _, prop in ipairs(PROPS) do
			local v = get(inst, prop)
			if v ~= nil then
				if prop == "Font" or prop == "FontFace" then
					rec.font = tostring(get(v, "Family") or tostring(v))
				elseif cn == "TextLabel" or cn == "TextButton" or cn == "ProximityPrompt" or (cn ~= "BasePart" and not inst:IsA("BasePart")) then
					rec[prop] = conv(v)
				end
			end
		end
	end
	table.insert(items, rec)
	for _, child in ipairs(inst:GetChildren()) do
		walk(child, family, rootPath, repr)
	end
end

local familyCounts: any = {}
for _, fam in ipairs(FAMILIES) do
	local roots: { any } = {}
	if fam.plot then
		local py = resolve("Workspace.MapAdditions.PlotYard")
		if py ~= nil then
			for i = 1, 5 do
				local p = py:FindFirstChild("Plot" .. i)
				if p ~= nil then
					table.insert(roots, { node = p, repr = "Plot" .. i })
				end
			end
		end
	elseif fam.gate then
		local gates = resolve("Workspace.MapAdditions.Gates")
		if gates ~= nil then
			local names: { string } = {}
			for _, c in ipairs(gates:GetChildren()) do
				table.insert(names, c.Name)
			end
			table.sort(names)
			for _, name in ipairs(names) do
				table.insert(roots, { node = gates:FindFirstChild(name), repr = name })
			end
		end
	else
		for _, p in ipairs(fam.paths) do
			local n = resolve(p)
			if n ~= nil then
				-- zone_labels: only ZoneLabel_pN parts and Sign labels (not ZoneDeco)
				table.insert(roots, { node = n, repr = n.Name })
			end
		end
	end
	local before = #items
	for _, r in ipairs(roots) do
		if fam.zoneLabel then
			-- keep only ZoneLabel_p1..p6 anchors and Signs children
			for _, c in ipairs(r.node:GetChildren()) do
				if string.match(c.Name, "^ZoneLabel_p%d$") or string.match(c.Name, "^Label_ZoneLabel_p%d$") then
					walk(c, fam.key, c:GetFullName(), r.repr)
				end
			end
		else
			walk(r.node, fam.key, r.node:GetFullName(), r.repr)
		end
	end
	familyCounts[fam.key] = #items - before
end

-- Script source snapshot for the one script this pass may edit (PlotMachineLogic layout).
local pml = rep:FindFirstChild("PlotMachineLogic")
local layoutSource: string? = nil
if pml ~= nil and pml:IsA("ModuleScript") then
	layoutSource = (pml :: any).Source
end

local partCount = 0
for _, it in ipairs(items) do
	if it.isPart then
		partCount += 1
	end
end

local workspaceParts = 0
for _, d in ipairs(ws:GetDescendants()) do
	if d:IsA("BasePart") then
		workspaceParts += 1
	end
end

local out = {
	pass = "QC Stations V81",
	passVersion = "0.103.0",
	liveVersion = "0.102.0",
	place = placePath,
	workspaceParts = workspaceParts,
	auditParts = partCount,
	items = items,
	families = familyCounts,
	layoutSource = layoutSource,
}
fs.writeFile(outPath, serde.encode("json", out, true))
print(string.format("[qc_stations_v81] audit: %d parts in %d target families, %d instances, workspace parts %d -> %s", partCount, #FAMILIES, #items, workspaceParts, outPath))
