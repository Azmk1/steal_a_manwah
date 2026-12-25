--!strict
-- apply_sections_v78.luau: 0.78.0 Safe Zone and Plots Pass (headless, no Studio).
-- Run from the REPO ROOT:
--   lune run sections_v78/apply_sections_v78.luau                 -- dry run: checks every anchor, writes nothing
--   lune run sections_v78/apply_sections_v78.luau --apply         -- writes Place1.rbxl
--   lune run sections_v78/apply_sections_v78.luau --apply --place /tmp/Place_v78_preview.rbxl
-- Optional: --data <path> (default sections_v78/sections_v78.json)
--
-- Reads the data written by sections_v78/build_sections_v78.py (single source of truth).
-- Idempotent: Workspace/MapAdditions gets the attribute SectionsV78 = "0.78.0".
--   * First run: validates anchors, removes the 58 decorative ring parts, restyles 354 parts/children,
--     adds the SectionsV78 models (74 plain Parts, 17 SurfaceGuis, 0 new asset ids), sets the marker.
--   * Second run: finds the marker and writes nothing.
-- Every changed BasePart property stores its old value as attribute "V78Old_<Property>" on that part.
-- Any missing or duplicate anchor stops the run before the file is written.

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

local placePath = flag("--place") or "Place1.rbxl"
local dataPath = flag("--data") or "sections_v78/sections_v78.json"
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local VERSION: string = data.version
local MARKER: string = data.marker

local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
if root == nil then
	error("anchor missing: Workspace/MapAdditions")
end
if root.ClassName ~= "Model" and root.ClassName ~= "Folder" then
	error("anchor invalid: Workspace/MapAdditions is " .. root.ClassName)
end

-- ---------------------------------------------------------------------------- marker / idempotency
local marker = root:GetAttribute(MARKER)
if marker ~= nil then
	if marker ~= VERSION then
		error(string.format("MapAdditions has %s=%s but this script is %s; refusing to mix versions", MARKER, tostring(marker), VERSION))
	end
	if root:FindFirstChild("SectionsV78") == nil then
		error("marker present but Workspace/MapAdditions/SectionsV78 is missing; restore Place1.rbxl from git before re-applying")
	end
	print(string.format("[sections_v78] already applied (%s): SectionsV78 folder present, marker %s=%s. No changes written.", VERSION, MARKER, VERSION))
	print(string.format("[sections_v78] place file untouched: %s", placePath))
	process.exit(0)
end
if root:FindFirstChild("SectionsV78") ~= nil then
	error("Workspace/MapAdditions/SectionsV78 exists without the marker; restore Place1.rbxl from git before applying")
end

local createdFolders = 0
local createdParts = 0
local createdGuis = 0
local restyled = 0
local removed = 0
local changed = 0

-- ---------------------------------------------------------------------------- helpers
local function splitPath(rel: string): { string }
	local out = {}
	for seg in string.gmatch(rel, "[^/]+") do
		table.insert(out, seg)
	end
	return out
end

local function resolve(base: any, rel: string): any?
	local cur: any = base
	for _, seg in ipairs(splitPath(rel)) do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function resolvePattern(base: any, rel: string): { any }
	local cur: { any } = { base }
	for _, seg in ipairs(splitPath(rel)) do
		local nxt: { any } = {}
		for _, inst in ipairs(cur) do
			if seg == "*" then
				for _, c in ipairs(inst:GetChildren()) do
					table.insert(nxt, c)
				end
			else
				local c = inst:FindFirstChild(seg)
				if c ~= nil then
					table.insert(nxt, c)
				end
			end
		end
		cur = nxt
	end
	return cur
end

local function toColor3(t: { number }): any
	return roblox.Color3.fromRGB(t[1], t[2], t[3])
end

local function toVector3(t: { number }): any
	return roblox.Vector3.new(t[1], t[2], t[3])
end

local function valToString(v: any): string
	if type(v) == "number" then
		return string.format("%.3f", v)
	end
	local ok, s = pcall(function()
		return string.format("%.3f,%.3f,%.3f", v.X, v.Y, v.Z)
	end)
	if ok then
		return s
	end
	local ok2, s2 = pcall(function()
		return string.format("%.3f,%.3f,%.3f", v.R * 255, v.G * 255, v.B * 255)
	end)
	if ok2 then
		return s2
	end
	return tostring(v)
end

local function setProp(inst: any, key: string, val: any)
	if key == "Color" or key == "BackgroundColor3" or key == "TextColor3" then
		inst[key] = toColor3(val)
	elseif key == "Position" then
		inst.CFrame = roblox.CFrame.new(val[1], val[2], val[3])
	elseif key == "Size" then
		inst.Size = toVector3(val)
	else
		inst[key] = val
	end
end

local function setProps(inst: any, set: { [string]: any })
	for key, val in pairs(set) do
		setProp(inst, key, val)
	end
end

local function ensureFolder(parent: any, name: string): any
	for _, c in ipairs(parent:GetChildren()) do
		if c.Name == name then
			if c.ClassName == "Folder" or c.ClassName == "Model" then
				return c
			end
			error("anchor conflict: " .. c:GetFullName() .. " is a " .. c.ClassName .. ", expected Folder")
		end
	end
	local f = roblox.Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	createdFolders += 1
	return f
end

-- Same convention as devtools/maprevamp/apply_maprevamp.luau: FontFace built from the family name string.
local FONT = {
	black = "GothamBlack",
	bold = "GothamBold",
	regular = "Gotham",
}
local ALIGN = {
	left = roblox.Enum.TextXAlignment.Left,
	center = roblox.Enum.TextXAlignment.Center,
	right = roblox.Enum.TextXAlignment.Right,
}

-- Navy glass sign from the data items (plain text only; no images, no asset ids).
local function buildGui(part: any, spec: any)
	local sg = roblox.Instance.new("SurfaceGui")
	sg.Name = spec.name
	sg.Face = roblox.Enum.NormalId[spec.face]
	sg.SizingMode = roblox.Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = spec.ppu
	sg.LightInfluence = 0
	sg.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
	sg.ClipsDescendants = false
	for _, it in ipairs(spec.items) do
		local r = it.rect
		if it.kind == "panel" then
			local f = roblox.Instance.new("Frame")
			f.Name = "Backdrop"
			f.BackgroundColor3 = toColor3(it.color)
			f.BackgroundTransparency = 0.06
			f.BorderSizePixel = 0
			f.Position = roblox.UDim2.fromScale(r[1], r[2])
			f.Size = roblox.UDim2.fromScale(r[3], r[4])
			local corner = roblox.Instance.new("UICorner")
			corner.CornerRadius = roblox.UDim.new(0, spec.corner_px)
			corner.Parent = f
			local stroke = roblox.Instance.new("UIStroke")
			stroke.Color = toColor3(it.stroke or spec.accent)
			stroke.Thickness = spec.stroke_px
			stroke.Transparency = 0.08
			stroke.Parent = f
			f.Parent = sg
		elseif it.kind == "chip" then
			local f = roblox.Instance.new("Frame")
			f.Name = "Chip"
			f.BackgroundColor3 = toColor3(it.color)
			f.BackgroundTransparency = 0
			f.BorderSizePixel = 0
			f.Position = roblox.UDim2.fromScale(r[1], r[2])
			f.Size = roblox.UDim2.fromScale(r[3], r[4])
			local corner = roblox.Instance.new("UICorner")
			corner.CornerRadius = roblox.UDim.new(0, math.max(2, math.floor(spec.corner_px / 2)))
			corner.Parent = f
			local t = roblox.Instance.new("TextLabel")
			t.Name = "Label"
			t.BackgroundTransparency = 1
			t.Position = roblox.UDim2.fromScale(0.04, 0.06)
			t.Size = roblox.UDim2.fromScale(0.92, 0.88)
			t.FontFace = roblox.Font.new(FONT[it.font] or FONT.black)
			t.Text = it.text
			t.TextColor3 = toColor3(it.textColor)
			t.TextScaled = true
			t.TextXAlignment = roblox.Enum.TextXAlignment.Center
			t.TextYAlignment = roblox.Enum.TextYAlignment.Center
			t.Parent = f
			f.Parent = sg
		elseif it.kind == "bar" then
			local f = roblox.Instance.new("Frame")
			f.Name = "Bar"
			f.BackgroundColor3 = toColor3(it.color)
			f.BackgroundTransparency = 0
			f.BorderSizePixel = 0
			f.Position = roblox.UDim2.fromScale(r[1], r[2])
			f.Size = roblox.UDim2.fromScale(r[3], r[4])
			f.Parent = sg
		elseif it.kind == "text" then
			local t = roblox.Instance.new("TextLabel")
			t.Name = "Text"
			t.BackgroundTransparency = 1
			t.Position = roblox.UDim2.fromScale(r[1], r[2])
			t.Size = roblox.UDim2.fromScale(r[3], r[4])
			t.FontFace = roblox.Font.new(FONT[it.font] or FONT.bold)
			t.Text = it.text
			t.TextColor3 = toColor3(it.color)
			t.TextScaled = true
			t.TextWrapped = it.wrap == true
			t.TextXAlignment = ALIGN[it.align] or roblox.Enum.TextXAlignment.Left
			t.TextYAlignment = roblox.Enum.TextYAlignment.Center
			t.Parent = sg
		else
			error("unknown gui item kind: " .. tostring(it.kind))
		end
	end
	sg.Parent = part
	createdGuis += 1
end

-- ---------------------------------------------------------------------------- 1. removals
local removedLog = {}
for _, rel in ipairs(data.remove) do
	local inst = resolve(root, rel)
	if inst == nil then
		error("remove anchor missing: " .. rel)
	end
	if not inst:IsA("BasePart") then
		error("remove anchor is not a BasePart: " .. rel)
	end
	table.insert(removedLog, rel)
	removed += 1
	inst:Destroy()
	changed += 1
end

-- ---------------------------------------------------------------------------- 2. restyles
for _, op in ipairs(data.restyle) do
	local part = resolve(root, op.part)
	if part == nil then
		error("restyle anchor missing: " .. op.part)
	end
	if not part:IsA("BasePart") then
		error("restyle anchor is not a BasePart: " .. op.part)
	end
	for key, val in pairs(op.set) do
		local old = if key == "Position" then part.CFrame.Position else part[key]
		if old == nil then
			error(string.format("restyle property missing: %s.%s", op.part, key))
		end
		part:SetAttribute("V78Old_" .. key, valToString(old))
		setProp(part, key, val)
	end
	if next(op.set) ~= nil then
		part:SetAttribute("V78Touched", true)
		restyled += 1
		changed += 1
	end
	if op.children ~= nil then
		for childPath, cset in pairs(op.children) do
			local targets = resolvePattern(part, childPath)
			if #targets == 0 then
				error(string.format("restyle child anchor missing: %s -> %s", op.part, childPath))
			end
			for _, t in ipairs(targets) do
				setProps(t, cset)
			end
			restyled += 1
			changed += 1
		end
	end
end

-- ---------------------------------------------------------------------------- 3. GUIs on existing parts
for _, g in ipairs(data.guiOnExisting) do
	local part = resolve(root, g.part)
	if part == nil then
		error("gui anchor missing: " .. g.part)
	end
	if not part:IsA("BasePart") then
		error("gui anchor is not a BasePart: " .. g.part)
	end
	for _, c in ipairs(part:GetChildren()) do
		if c:IsA("SurfaceGui") and c.Name == g.gui.name then
			error(string.format("gui already exists: %s/%s", g.part, g.gui.name))
		end
	end
	buildGui(part, g.gui)
	changed += 1
end

-- ---------------------------------------------------------------------------- 4. new models and parts
local functionsFolder = ensureFolder(root, "SectionsV78")
for _, modelPath in ipairs(data.models) do
	local folder = functionsFolder
	for _, seg in ipairs(splitPath(modelPath)) do
		folder = ensureFolder(folder, seg)
	end
end

for _, p in ipairs(data.parts) do
	local segs = splitPath(p.path)
	if segs[1] ~= "SectionsV78" then
		error("part path must start with SectionsV78/: " .. p.path)
	end
	local name = segs[#segs]
	local parent = root
	for i = 1, #segs - 1 do
		parent = ensureFolder(parent, segs[i])
	end
	if parent:FindFirstChild(name) ~= nil then
		error("part already exists: " .. p.path)
	end
	local part = roblox.Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Shape = roblox.Enum.PartType[p.shape or "Block"]
	part.Size = toVector3(p.size)
	part.CFrame = roblox.CFrame.new(p.pos[1], p.pos[2], p.pos[3]) * roblox.CFrame.Angles(0, math.rad(p.yaw or 0), 0)
	part.Color = toColor3(p.color)
	part.Material = roblox.Enum.Material[p.material]
	part.Transparency = p.transparency or 0
	part.CanCollide = p.collide == true
	part.CanQuery = p.query == true
	part.CanTouch = p.touch == true
	part.CastShadow = p.shadow == true
	part.TopSurface = roblox.Enum.SurfaceType.Smooth
	part.BottomSurface = roblox.Enum.SurfaceType.Smooth
	part.Parent = parent
	createdParts += 1
	changed += 1
	if p.gui ~= nil then
		for _, g in ipairs(p.gui) do
			buildGui(part, g)
			changed += 1
		end
	end
end
-- ---------------------------------------------------------------------------- 5. marker + write
local expectedParts = #data.parts
if createdParts ~= expectedParts then
	error(string.format("part count mismatch: created %d, expected %d", createdParts, expectedParts))
end
local expectedGuis = data.budget.newSurfaceGuis
if createdGuis ~= expectedGuis then
	error(string.format("gui count mismatch: created %d, expected %d", createdGuis, expectedGuis))
end
if removed ~= #data.remove then
	error(string.format("removed %d, expected %d", removed, #data.remove))
end

root:SetAttribute(MARKER, VERSION)
root:SetAttribute("SectionsV78Parts", createdParts)
root:SetAttribute("SectionsV78Removed", removed)
root:SetAttribute("SectionsV78Guis", createdGuis)
changed += 1

print(string.format("[sections_v78] %s %s", VERSION, if apply then "APPLY" else "DRY RUN"))
print(string.format("  place          : %s", placePath))
print(string.format("  removed parts  : %d (BaseFx spawn rings, Yard/Floor safe crystal ring)", removed))
print(string.format("  restyled       : %d parts/children (V78Old_<Property> attributes stored on BaseParts)", restyled))
print(string.format("  new folders    : %d", createdFolders))
print(string.format("  new parts      : %d plain Parts (%d triangles)", createdParts, createdParts * data.budget.trianglesPerPart))
print(string.format("  new SurfaceGuis: %d (%d on new parts, %d on existing parts)", createdGuis, createdGuis - #data.guiOnExisting, #data.guiOnExisting))
print(string.format("  new asset ids  : 0"))
print(string.format("  budget after   : parts %d / %d, draw calls %d / %d (see docs/SECTIONS_V78.md)", data.budget.afterParts, data.budget.cap, data.budget.afterDrawCalls, data.budget.cap))

if apply then
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s (%d changes)", placePath, changed))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
