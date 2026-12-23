-- apply_maprevamp.luau: rebuilds the world map of Steal a Manhwa Pack (headless, no Studio).
-- Run from devtools/: lune run maprevamp/apply_maprevamp.luau [placePath]
--
-- Keeps every server anchor at the same world position:
--   PackPedestals.Pedestal_p1..p6, Zones.ZoneLabel_p1..p6, Signs.Label_ZoneLabel_p1..p6,
--   Gates.ZoneGate_*, PlotYard.Plot1..5 (Pad, Treadmill parts, BoardPost, Board, prompts),
--   BuriedCards.BuriedCard_p1..p6, SpawnLocation, RebirthAltar, HelperStand, UpgradeBoardModel prompt.
-- Rebuilds the visuals: lighting, yard, paths, plots, props, banners, zones, landmarks.
-- Safe to run again: generated folders and plot/zone decor are recreated from scratch.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))

local MAT = roblox.Enum.Material
local SHAPE = roblox.Enum.PartType
local FONT = { GothamBold = "GothamBold", GothamBlack = "GothamBlack" }
local NORMAL = roblox.Enum.NormalId
local SURFSIZE = roblox.Enum.SurfaceGuiSizingMode
local TXALIGN = roblox.Enum.TextXAlignment
local TYALIGN = roblox.Enum.TextYAlignment

local function rgb(r, g, b)
	return roblox.Color3.fromRGB(r, g, b)
end

local C = {
	navy = rgb(5, 20, 40),
	navy2 = rgb(10, 25, 50),
	navy3 = rgb(20, 44, 86),
	blue = rgb(30, 144, 255),
	cyan = rgb(0, 212, 255),
	white = rgb(245, 250, 255),
	ice = rgb(224, 240, 255),
	cream = rgb(240, 233, 216),
	stone = rgb(231, 224, 207),
	stoneMid = rgb(200, 190, 170),
	stoneDark = rgb(150, 142, 130),
	rubble = rgb(196, 192, 186),
	rubbleDark = rgb(162, 158, 154),
	gold = rgb(255, 190, 60),
	goldLight = rgb(255, 224, 136),
	red = rgb(232, 60, 74),
	redDark = rgb(176, 36, 52),
	grass = rgb(104, 198, 96),
	grassLight = rgb(130, 216, 114),
	grassDark = rgb(84, 176, 86),
	wood = rgb(226, 184, 118),
	woodDark = rgb(156, 106, 66),
	trunk = rgb(190, 140, 90),
	leaf = rgb(62, 186, 86),
	leafLight = rgb(96, 208, 104),
	leafDark = rgb(46, 158, 74),
	mint = rgb(140, 255, 210),
	sky = rgb(186, 226, 255),
}

-- Fixed world constants used by the server scripts (do not change).
local GATE_Z = { 366, 166, -34, -234, -434, -634 }
local CX = -183.5 -- lane, gate and pedestal center X
local PAD_Z = 705
local YARD_Y = 16.1 -- yard floor top
local LANE_Y = 16.2 -- zone lane top (GameConfig.CorridorY)
local PAD_TOP = 16.65 -- plot pad top
local PAVE_TOP = 16.16 -- paving top in the yard

-- ===== Lookup and build helpers =====
local function find(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = find(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local Workspace = mustFind(game, "Workspace")
local MapAdditions = mustFind(Workspace, "MapAdditions")

local function clearChildren(parent)
	for _, child in ipairs(parent:GetChildren()) do
		child:Destroy()
	end
end

local function freshFolder(parent, name)
	local old = find(parent, name)
	if old then
		old:Destroy()
	end
	local folder = roblox.Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function v3(x, y, z)
	return roblox.Vector3.new(x, y, z)
end

local function cf(x, y, z, rx, ry, rz)
	return roblox.CFrame.new(x, y, z) * roblox.CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local function checkFinite(n, label)
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		error("Bad number for " .. tostring(label) .. ": " .. tostring(n))
	end
end

local function addPart(parent, name, size, cframe, color, material, opts)
	opts = opts or {}
	checkFinite(size.X, name .. ".Size.X")
	checkFinite(size.Y, name .. ".Size.Y")
	checkFinite(size.Z, name .. ".Size.Z")
	local pos = cframe.Position
	checkFinite(pos.X, name .. ".Pos.X")
	checkFinite(pos.Y, name .. ".Pos.Y")
	checkFinite(pos.Z, name .. ".Pos.Z")
	local p = roblox.Instance.new(opts.class or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or MAT.SmoothPlastic
	p.TopSurface = roblox.Enum.SurfaceType.Smooth
	p.BottomSurface = roblox.Enum.SurfaceType.Smooth
	if opts.shape then
		p.Shape = opts.shape
	end
	p.Transparency = opts.transparency or 0
	p.CanCollide = opts.collide == true
	p.CanQuery = opts.query == true
	p.CanTouch = opts.touch == true
	p.CastShadow = opts.shadow ~= false and opts.collide == true
	if opts.reflectance then
		p.Reflectance = opts.reflectance
	end
	p.Parent = parent
	return p
end

local function box(parent, name, sx, sy, sz, x, y, z, color, material, opts)
	return addPart(parent, name, v3(sx, sy, sz), cf(x, y, z), color, material, opts)
end

local function deco(parent, name, sx, sy, sz, x, y, z, color, material, opts)
	opts = opts or {}
	opts.collide = opts.collide == true
	opts.query = false
	opts.touch = false
	opts.shadow = false
	return addPart(parent, name, v3(sx, sy, sz), cf(x, y, z), color, material or MAT.SmoothPlastic, opts)
end

-- Vertical cylinder (axis along Y). Size given as diameter and height.
local function cylY(parent, name, diameter, height, x, y, z, color, material, opts)
	opts = opts or {}
	opts.shape = SHAPE.Cylinder
	checkFinite(diameter, name .. ".diameter")
	checkFinite(height, name .. ".height")
	return addPart(parent, name, v3(height, diameter, diameter), cf(x, y, z, 0, 0, 90), color, material, opts)
end

-- Vertical cylinder facing Z (axis along Z), for portal discs and mirrors.
local function discZ(parent, name, diameter, thickness, x, y, z, color, material, opts)
	opts = opts or {}
	opts.shape = SHAPE.Cylinder
	return addPart(parent, name, v3(thickness, diameter, diameter), cf(x, y, z, 0, 90, 0), color, material, opts)
end

local function ball(parent, name, diameter, x, y, z, color, material, opts)
	opts = opts or {}
	opts.shape = SHAPE.Ball
	return addPart(parent, name, v3(diameter, diameter, diameter), cf(x, y, z), color, material, opts)
end

-- Ring of box segments in the XY plane (facing Z).
local function ringXY(parent, name, x, y, z, radius, thickness, depth, color, material, opts, segments)
	segments = segments or 12
	local segLen = 2 * radius * math.tan(math.pi / segments) * 1.06
	for i = 1, segments do
		local a = ((i - 0.5) / segments) * math.pi * 2
		addPart(
			parent,
			name .. "_" .. i,
			v3(segLen, thickness, depth),
			cf(x + math.cos(a) * radius, y + math.sin(a) * radius, z, 0, 0, math.deg(a) + 90),
			color,
			material,
			opts
		)
	end
end

-- Flat ring on the ground (XZ plane).
local function ringXZ(parent, name, x, y, z, radius, thickness, depth, color, material, opts, segments)
	segments = segments or 16
	local segLen = 2 * radius * math.tan(math.pi / segments) * 1.06
	for i = 1, segments do
		local a = ((i - 0.5) / segments) * math.pi * 2
		addPart(
			parent,
			name .. "_" .. i,
			v3(segLen, depth, thickness),
			cf(x + math.cos(a) * radius, y, z + math.sin(a) * radius, 0, -(math.deg(a) + 90), 0),
			color,
			material,
			opts
		)
	end
end

-- ===== UI helpers (System window style) =====
local function addCorner(obj, px)
	local c = roblox.Instance.new("UICorner")
	c.CornerRadius = roblox.UDim.new(0, px)
	c.Parent = obj
	return c
end

local function addStroke(obj, color, thickness, transparency)
	local s = roblox.Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = roblox.Enum.ApplyStrokeMode.Border
	s.Parent = obj
	return s
end

local function addGradient(obj, c1, c2, rot)
	local g = roblox.Instance.new("UIGradient")
	g.Color = roblox.ColorSequence.new(c1, c2)
	g.Rotation = rot or 90
	g.Parent = obj
	return g
end

local function frame(parent, name, pos, size, color, opts)
	opts = opts or {}
	local f = roblox.Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color or C.navy2
	f.BackgroundTransparency = opts.transparency or 0
	f.BorderSizePixel = 0
	if opts.zindex then
		f.ZIndex = opts.zindex
	end
	f.Parent = parent
	return f
end

local function label(parent, name, text, pos, size, color, opts)
	opts = opts or {}
	local t = roblox.Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Position = pos
	t.Size = size
	t.Text = text
	t.TextColor3 = color or C.white
	t.FontFace = roblox.Font.new(opts.font or FONT.GothamBold)
	t.TextScaled = opts.fixedSize == nil
	if opts.fixedSize then
		t.TextSize = opts.fixedSize
	end
	if opts.xalign then
		t.TextXAlignment = opts.xalign
	end
	if opts.yalign then
		t.TextYAlignment = opts.yalign
	end
	if opts.stroke then
		t.TextStrokeColor3 = opts.stroke
		t.TextStrokeTransparency = opts.strokeTransparency or 0.2
	end
	if opts.zindex then
		t.ZIndex = opts.zindex
	end
	t.Parent = parent
	return t
end

-- Navy glass panel with accent hairline border and gradient.
local function glass(parent, name, pos, size, accent, cornerPx, strokePx, opacity)
	local f = frame(parent, name, pos, size, C.navy2, { transparency = opacity or 0.06 })
	addCorner(f, cornerPx or 10)
	addStroke(f, accent or C.cyan, strokePx or 2, 0.05)
	addGradient(f, rgb(13, 32, 64), rgb(5, 18, 38), 90)
	return f
end

local function surfaceGui(part, face, pixelsPerStud)
	local sg = roblox.Instance.new("SurfaceGui")
	sg.Name = "WindowGui"
	sg.Face = face
	sg.SizingMode = SURFSIZE.PixelsPerStud
	sg.PixelsPerStud = pixelsPerStud or 8
	sg.LightInfluence = 0
	sg.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
	sg.ClipsDescendants = false
	sg.Parent = part
	return sg
end

-- Small floating nameplate billboard (plain text, no images).
local function chipBillboard(anchor, title, accent, widthStuds, heightStuds, maxDistance)
	for _, c in ipairs(anchor:GetChildren()) do
		if c:IsA("BillboardGui") then
			c:Destroy()
		end
	end
	local bb = roblox.Instance.new("BillboardGui")
	bb.Name = "Chip"
	bb.Adornee = anchor
	bb.Size = roblox.UDim2.fromScale(widthStuds, heightStuds)
	bb.StudsOffset = roblox.Vector3.new(0, 0, 0)
	bb.MaxDistance = maxDistance or 100
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.ClipsDescendants = false
	bb.Parent = anchor
	local win = glass(bb, "Window", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), accent, 10, 2, 0.06)
	label(win, "Title", title, roblox.UDim2.new(0.05, 0, 0.08, 0), roblox.UDim2.new(0.9, 0, 0.84, 0), C.white, {
		font = FONT.GothamBlack,
		stroke = C.navy,
		strokeTransparency = 0.25,
	})
	return bb
end

-- ===== 1. Lighting, sky and post effects =====
local function styleLighting()
	local lighting = mustFind(game, "Lighting")
	lighting.Ambient = rgb(118, 136, 160)
	lighting.OutdoorAmbient = rgb(158, 180, 204)
	lighting.Brightness = 2.6
	lighting.TimeOfDay = "13:30:00"
	lighting.GeographicLatitude = 30
	lighting.ExposureCompensation = 0.12
	lighting.EnvironmentDiffuseScale = 1
	lighting.EnvironmentSpecularScale = 1
	lighting.GlobalShadows = true
	lighting.ShadowSoftness = 0.18
	lighting.FogColor = C.sky
	lighting.FogStart = 340
	lighting.FogEnd = 1600

	local sky = find(lighting, "Sky")
	if sky then
		sky.CelestialBodiesShown = true
		sky.SunAngularSize = 18
		sky.MoonAngularSize = 11
		sky.StarCount = 1200
	end

	local atmo = find(lighting, "Atmosphere")
	if atmo then
		atmo.Density = 0.24
		atmo.Offset = 0.12
		atmo.Glare = 0.08
		atmo.Haze = 1.05
		atmo.Color = rgb(205, 230, 255)
		atmo.Decay = rgb(120, 160, 215)
	end

	local bloom = find(lighting, "Bloom")
	if bloom then
		bloom.Enabled = true
		bloom.Intensity = 0.72
		bloom.Size = 20
		bloom.Threshold = 1.15
	end

	local rays = find(lighting, "SunRays")
	if rays then
		rays.Enabled = true
		rays.Intensity = 0.06
		rays.Spread = 0.8
	end

	local dof = find(lighting, "DepthOfField")
	if dof then
		dof.Enabled = false
	end

	local grade = find(lighting, "ColorGrade")
	if not grade then
		grade = roblox.Instance.new("ColorCorrectionEffect")
		grade.Name = "ColorGrade"
		grade.Parent = lighting
	end
	grade.Enabled = true
	grade.Brightness = 0.03
	grade.Contrast = 0.05
	grade.Saturation = 0.12
	grade.TintColor = rgb(255, 250, 244)
	print("styled Lighting (bright sky, warm sun, soft bloom, light distance fog, shadows)")
end

-- ===== 2. Old baseplate walls around the zone corridor =====
local function restyleOldBase()
	local egg = mustFind(Workspace, "steal_an_egg")
	for _, p in ipairs(egg:GetChildren()) do
		if p:IsA("BasePart") then
			for _, c in ipairs(p:GetChildren()) do
				if c.ClassName == "Texture" or c.ClassName == "Decal" then
					c:Destroy()
				end
			end
			p.Material = MAT.SmoothPlastic
			local sy = p.Size.Y
			if sy <= 16.5 then
				p.Color = rgb(92, 182, 86) -- ground under the lanes
			elseif sy >= 30 then
				p.Color = rgb(198, 214, 236) -- light stone canyon walls
			else
				p.Color = rgb(244, 248, 255) -- white canyon caps
			end
		end
	end
	print("restyled old corridor baseplates (checker textures removed)")
end

-- ===== 3. Yard floor, walls, safe zone =====
local function restyleWalls(yard)
	local walls = mustFind(yard, "Walls")
	local specs = {
		{ name = "WallLeft", x = -512, z = 572, sx = 8, sz = 400, cap = true },
		{ name = "WallRight", x = 152, z = 572, sx = 8, sz = 400, cap = true },
		{ name = "WallBack", x = -180, z = 772, sx = 672, sz = 8, cap = true },
		{ name = "WallFrontLeft", x = -427.5, z = 372, sx = 172, sz = 8, cap = true },
		{ name = "WallFrontRight", x = 64, z = 372, sx = 176, sz = 8, cap = true },
	}
	for _, w in ipairs(specs) do
		local wall = find(walls, w.name)
		local cap = find(walls, w.name .. "Cap")
		wall.Size = v3(w.sx, 18, w.sz)
		wall.CFrame = cf(w.x, YARD_Y + 9, w.z)
		wall.Color = rgb(24, 52, 104)
		wall.Material = MAT.SmoothPlastic
		wall.Transparency = 0
		if cap then
			cap.Size = v3(w.sx + 0.6, 1.5, w.sz + 0.6)
			cap.CFrame = cf(w.x, YARD_Y + 18.75, w.z)
			cap.Color = rgb(238, 244, 252)
			cap.Material = MAT.SmoothPlastic
			cap.Transparency = 0
		end
	end
	-- Close the front wall opening beside the lane so the only way out is gate 1.
	local function addWing(suffix, x, width)
		for _, name in ipairs({ "WallFrontWing" .. suffix, "WallFrontWing" .. suffix .. "Cap" }) do
			local old = find(walls, name)
			if old then
				old:Destroy()
			end
		end
		local wing = roblox.Instance.new("Part")
		wing.Name = "WallFrontWing" .. suffix
		wing.Anchored = true
		wing.Size = v3(width, 18, 8)
		wing.CFrame = cf(x, YARD_Y + 9, 372)
		wing.Color = rgb(24, 52, 104)
		wing.Material = MAT.SmoothPlastic
		wing.CanCollide = true
		wing.Parent = walls
		local cap = roblox.Instance.new("Part")
		cap.Name = "WallFrontWing" .. suffix .. "Cap"
		cap.Anchored = true
		cap.Size = v3(width + 0.6, 1.5, 8.6)
		cap.CFrame = cf(x, YARD_Y + 18.75, 372)
		cap.Color = rgb(238, 244, 252)
		cap.Material = MAT.SmoothPlastic
		cap.Parent = walls
	end
	addWing("L", (-341.5 + -264.5) / 2, 77) -- X -341.5..-264.5
	addWing("R", (-102.5 + -24) / 2, 78.5) -- X -102.5..-24
	-- Cyan base glow strips on the inner wall faces.
	for _, c in ipairs(walls:GetChildren()) do
		if string.sub(c.Name, 1, 8) == "WallGlow" then
			c:Destroy()
		end
	end
	local strips = {
		{ "WallGlowL", 0.25, 0.35, 396, -507.75, YARD_Y + 0.32, 572 },
		{ "WallGlowR", 0.25, 0.35, 396, 147.75, YARD_Y + 0.32, 572 },
		{ "WallGlowB", 668, 0.35, 0.25, -180, YARD_Y + 0.32, 767.75 },
		{ "WallGlowFL", 168, 0.35, 0.25, -427.5, YARD_Y + 0.32, 376.25 },
		{ "WallGlowFR", 172, 0.35, 0.25, 64, YARD_Y + 0.32, 376.25 },
		{ "WallGlowWL", 73, 0.35, 0.25, -303, YARD_Y + 0.32, 376.25 },
		{ "WallGlowWR", 74.5, 0.35, 0.25, -63.25, YARD_Y + 0.32, 376.25 },
	}
	for _, s in ipairs(strips) do
		deco(walls, s[1], s[2], s[3], s[4], s[5], s[6], s[7], C.cyan, MAT.Neon)
	end
end

local function restyleSafeZone(floor)
	local border = mustFind(floor, "SafeBorder")
	border.Color = C.cyan
	border.Material = MAT.SmoothPlastic
	border.Transparency = 0.1
	local glowFront = mustFind(floor, "SafeGlowFront")
	local glowBack = mustFind(floor, "SafeGlowBack")
	for _, g in ipairs({ glowFront, glowBack }) do
		g.Color = C.white
		g.Material = MAT.Neon
		g.Transparency = 0.05
	end
	local textPart = mustFind(floor, "SafeZoneText")
	textPart.Transparency = 1
	for _, c in ipairs(textPart:GetChildren()) do
		c:Destroy()
	end
	local sg = surfaceGui(textPart, NORMAL.Top, 10)
	local txt =
		label(sg, "SafeText", "SAFE ZONE", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), C.white, {
			font = FONT.GothamBlack,
			stroke = C.navy,
			strokeTransparency = 0.1,
		})
	txt.TextStrokeColor3 = C.navy
	local crystal = mustFind(floor, "SafeCrystal")
	local core = mustFind(floor, "SafeCrystalCore")
	crystal.Color = C.cyan
	crystal.Material = MAT.Neon
	crystal.Transparency = 0.1
	core.Color = C.white
	core.Material = MAT.Neon
	core.Transparency = 0
	for _, c in ipairs(floor:GetChildren()) do
		if c.Name == "SafeCrystalHalo" or string.sub(c.Name, 1, 15) == "SafeCrystalRing" then
			c:Destroy()
		end
	end
	ringXZ(floor, "SafeCrystalRing", -68, YARD_Y + 0.08, 386, 5.6, 0.7, 0.08, C.cyan, MAT.Neon, {
		collide = false,
		transparency = 0.15,
	}, 18)
end

local function styleSpawn()
	local spawn = mustFind(MapAdditions, "SpawnLocation")
	spawn.Color = rgb(244, 248, 255)
	spawn.Material = MAT.SmoothPlastic
	spawn.Transparency = 0
	spawn.Anchored = true
	spawn.CanCollide = true
	spawn.CanQuery = true
	spawn.CanTouch = true
	-- Flat medallion ring around the spawn pad on the plaza.
	local decoFolder = freshFolder(MapAdditions, "BaseFx")
	ringXZ(decoFolder, "SpawnRing", -188, PAVE_TOP + 0.03, 416, 7.6, 1.0, 0.06, C.blue, MAT.SmoothPlastic, {
		transparency = 0.1,
	}, 22)
	ringXZ(decoFolder, "SpawnRingInner", -188, PAVE_TOP + 0.03, 416, 5.6, 0.4, 0.06, C.cyan, MAT.Neon, {
		transparency = 0.2,
	}, 18)
end

local function rebuildYard()
	local yard = mustFind(MapAdditions, "Yard")
	local floor = mustFind(yard, "Floor")
	local yardFloor = mustFind(floor, "YardFloor")
	yardFloor.Color = C.grass
	yardFloor.Material = MAT.SmoothPlastic
	yardFloor.Transparency = 0
	for _, c in ipairs(floor:GetChildren()) do
		if c.Name == "GridX" or c.Name == "GridZ" then
			c:Destroy()
		end
	end
	restyleSafeZone(floor)
	restyleWalls(yard)
	local platform = find(yard, "Platform")
	if platform then
		platform:Destroy()
	end
	styleSpawn()
	print("styled yard floor, walls, safe zone and spawn")
end

-- ===== 4. Paved paths (clean stone tiles) =====
local function pave(parent, name, x1, z1, x2, z2, color, top)
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local sx, sz = math.abs(x2 - x1), math.abs(z2 - z1)
	top = top or PAVE_TOP
	return addPart(parent, name, v3(sx, 0.08, sz), cf(cx, top - 0.04, cz), color or C.stone, MAT.Marble, {
		collide = true,
		query = true,
		touch = true,
		shadow = false,
	})
end

local function inlay(parent, name, cx, cz, sx, sz, color, material, opts)
	opts = opts or {}
	opts.collide = false
	opts.query = false
	opts.touch = false
	opts.shadow = false
	return addPart(
		parent,
		name,
		v3(sx, 0.05, sz),
		cf(cx, PAVE_TOP + 0.02, cz),
		color,
		material or MAT.SmoothPlastic,
		opts
	)
end

local function borderInlay(parent, name, x1, z1, x2, z2, color)
	local w = 0.8
	inlay(parent, name .. "_N", (x1 + x2) / 2, z1 + w / 2 + 0.5, (x2 - x1) - 1.6, w, color)
	inlay(parent, name .. "_S", (x1 + x2) / 2, z2 - w / 2 - 0.5, (x2 - x1) - 1.6, w, color)
	inlay(parent, name .. "_W", x1 + w / 2 + 0.5, (z1 + z2) / 2, w, (z2 - z1) - 1.6, color)
	inlay(parent, name .. "_E", x2 - w / 2 - 0.5, (z1 + z2) / 2, w, (z2 - z1) - 1.6, color)
end

local function rebuildPaths()
	local yard = mustFind(MapAdditions, "Yard")
	local paths = freshFolder(yard, "Paths")

	-- Spawn plaza and the link to the safe zone.
	pave(paths, "PaveSpawnPlaza", -236.5, 388, -130.5, 436, C.stone)
	pave(paths, "PaveSafeLink", -236.5, 376.2, -130.5, 388, C.stone)
	borderInlay(paths, "SpawnPlazaBorder", -236.5, 388, -130.5, 436, C.stoneMid)

	-- Main avenue from spawn to the plot lane, and the plot lane in front of the plots.
	pave(paths, "PaveAvenue", -201, 436, -166, 646, C.stone)
	pave(paths, "PavePlotLane", -274, 646, 16, 671.5, C.stone)
	inlay(paths, "AvenueRunner", CX, 541, 4.2, 208, C.stoneMid)
	inlay(paths, "AvenueTrimL", -200.2, 541, 0.5, 208, C.cyan, MAT.Neon, { transparency = 0.2 })
	inlay(paths, "AvenueTrimR", -166.8, 541, 0.5, 208, C.cyan, MAT.Neon, { transparency = 0.2 })
	inlay(paths, "PlotLaneTrim", CX, 646.6, 288, 0.5, C.cyan, MAT.Neon, { transparency = 0.2 })

	-- East services plaza (helper stand and rebirth altar).
	pave(paths, "PaveServicePlaza", 16, 648, 104, 728, C.stone)
	borderInlay(paths, "ServicePlazaBorder", 16, 648, 104, 728, C.stoneMid)
	inlay(paths, "ServicePlazaLine", 60, 648.8, 84, 0.5, C.cyan, MAT.Neon, { transparency = 0.2 })

	-- West upgrade board pad.
	pave(paths, "PaveBoardPad", -292, 642, -274, 676, C.stone)
	borderInlay(paths, "BoardPadBorder", -292, 642, -274, 676, C.stoneMid)

	-- East market branch: stall, grades pad, craft machine.
	pave(paths, "PaveMarketLane", -166, 470, 40, 482, C.stone)
	pave(paths, "PaveSellPad", -2, 482, 18, 506, C.stone)
	borderInlay(paths, "SellPadBorder", -2, 482, 18, 506, C.stoneMid)
	pave(paths, "PaveGardenSouth", 28, 482, 40, 563, C.stone)
	pave(paths, "PaveGradeLinkW", 40, 549, 49.5, 561, C.stone)
	pave(paths, "PaveGradeLinkE", 60.5, 549, 76, 561, C.stone)
	pave(paths, "PaveCraftSouth", 64, 561, 76, 600, C.stone)
	pave(paths, "PaveCraftEast", 76, 588, 112, 600, C.stone)
	pave(paths, "PaveCraftPad", 112, 584, 138, 616, C.stone)
	borderInlay(paths, "CraftPadBorder", 112, 584, 138, 616, C.stoneMid)

	-- West garden path to the summon arch.
	pave(paths, "PaveWestPath", -304, 560, -201, 572, C.stone)
	pave(paths, "PaveWestEnd", -320, 556, -304, 576, C.stone)
	borderInlay(paths, "WestEndBorder", -320, 556, -304, 576, C.stoneMid)

	print("built paved paths (spawn, gates, plot row, services)")
	return paths
end
-- ===== 5. Plot row: pads, fences, hatch markers, boards, treadmills =====
local PLOT_ACCENTS = { C.cyan, C.blue }

local function plotBoardGui(part, face, accent)
	local sg = surfaceGui(part, face, 24)
	local back = glass(sg, "Backdrop", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), accent, 10, 2, 0.04)
	frame(back, "HeaderLine", roblox.UDim2.new(0, 12, 0, 6), roblox.UDim2.new(1, -24, 0, 3), accent, {})
	label(
		back,
		"BoardTitle",
		"YOUR PLOT",
		roblox.UDim2.new(0.02, 0, 0.06, 0),
		roblox.UDim2.new(0.96, 0, 0.3, 0),
		C.goldLight,
		{
			font = FONT.GothamBlack,
			stroke = C.navy,
			strokeTransparency = 0.2,
		}
	)
	label(back, "BoardOwner", "-", roblox.UDim2.new(0.02, 0, 36, 0), roblox.UDim2.new(0.96, 0, 0.28, 0), C.white, {
		font = FONT.GothamBold,
		stroke = C.navy,
		strokeTransparency = 0.3,
	})
	label(
		back,
		"BoardLuck",
		"OPENING LUCK 1.0x",
		roblox.UDim2.new(0.02, 0, 0.7, 0),
		roblox.UDim2.new(0.96, 0, 0.24, 0),
		C.mint,
		{
			font = FONT.GothamBold,
		}
	)
	return sg
end

local function restyleTreadmill(tm, cx)
	local colors = {
		TreadmillDeck = C.navy2,
		TreadmillBelt = rgb(38, 50, 74),
		RailL = C.blue,
		RailR = C.blue,
		Console = C.navy,
	}
	for _, c in ipairs(tm:GetChildren()) do
		if c:IsA("BasePart") then
			if colors[c.Name] then
				c.Color = colors[c.Name]
				c.Material = MAT.SmoothPlastic
			elseif string.sub(c.Name, 1, 4) == "Slat" then
				c.Color = rgb(110, 170, 235)
				c.Material = MAT.SmoothPlastic
			elseif c.Name == "ConsoleScreen" then
				c.Color = C.cyan
				c.Material = MAT.Neon
			elseif c.Name == "SideStripL" or c.Name == "SideStripR" then
				c.Material = MAT.Neon
			elseif string.sub(c.Name, 1, 9) == "SpeedLine" then
				c.Material = MAT.Neon
				c.Color = C.cyan
			end
		end
	end
	-- Low seat border under the deck so it reads as a station at the plot entrance.
	local old = find(tm, "TreadmillSeat")
	if old then
		old:Destroy()
	end
	box(tm, "TreadmillSeat", 6.4, 0.08, 9.6, cx, PAVE_TOP + 0.02, 676, C.stoneMid, MAT.SmoothPlastic, {
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
end

local function rebuildPlot(i)
	local plotYard = mustFind(MapAdditions, "PlotYard")
	local model = mustFind(plotYard, "Plot" .. i)
	local cx = -200 + (i - 1) * 48
	local accent = PLOT_ACCENTS[((i - 1) % 2) + 1]

	-- Keep only the server anchors; rebuild the rest.
	local keep = { Pad = true, BoardPost = true, Board = true, Treadmill = true }
	for _, c in ipairs(model:GetChildren()) do
		if not keep[c.Name] then
			c:Destroy()
		end
	end

	local pad = mustFind(model, "Pad")
	pad.Color = rgb(247, 242, 231)
	pad.Material = MAT.Marble
	pad.Transparency = 0
	pad.Anchored = true
	pad.CanCollide = true

	-- Floor tile lines (flush with the pad top).
	local lineColor = rgb(212, 200, 176)
	for _, off in ipairs({ -15, -10, -5, 0, 5, 10, 15 }) do
		deco(
			model,
			"FloorLineX_" .. (off + 16),
			0.22,
			0.05,
			39.4,
			cx + off,
			PAD_TOP - 0.025,
			PAD_Z,
			lineColor,
			MAT.SmoothPlastic
		)
		deco(
			model,
			"FloorLineZ_" .. (off + 16),
			39.4,
			0.05,
			0.22,
			cx,
			PAD_TOP - 0.025,
			PAD_Z + off,
			lineColor,
			MAT.SmoothPlastic
		)
	end

	-- Hatch pad marker: flat ring, soft core and four corner marks at the plot center.
	ringXZ(model, "HatchPadRing", cx, PAD_TOP - 0.025, PAD_Z, 6.2, 0.55, 0.05, accent, MAT.Neon, {
		transparency = 0.2,
	}, 16)
	cylY(model, "HatchPadCore", 9.6, 0.04, cx, PAD_TOP - 0.02, PAD_Z, accent, MAT.Neon, {
		transparency = 0.88,
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
	for idx, corner in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		local bx, bz = cx + corner[1] * 9.6, PAD_Z + corner[2] * 9.6
		deco(
			model,
			"HatchPadMarkA_" .. idx,
			2.6,
			0.05,
			0.5,
			bx - corner[1] * 1.05,
			PAD_TOP - 0.025,
			bz,
			accent,
			MAT.Neon,
			{
				transparency = 0.25,
			}
		)
		deco(
			model,
			"HatchPadMarkB_" .. idx,
			0.5,
			0.05,
			2.6,
			bx,
			PAD_TOP - 0.025,
			bz - corner[2] * 1.05,
			accent,
			MAT.Neon,
			{
				transparency = 0.25,
			}
		)
	end

	-- Low coloured border inside the pad edges.
	local ec = accent
	deco(model, "PadEdgeN", 38.4, 0.05, 0.6, cx, PAD_TOP - 0.025, 685.5, ec, MAT.SmoothPlastic, { transparency = 0.35 })
	deco(model, "PadEdgeS", 38.4, 0.05, 0.6, cx, PAD_TOP - 0.025, 724.5, ec, MAT.SmoothPlastic, { transparency = 0.35 })
	deco(
		model,
		"PadEdgeW",
		0.6,
		0.05,
		38.4,
		cx - 19.5,
		PAD_TOP - 0.025,
		PAD_Z,
		ec,
		MAT.SmoothPlastic,
		{ transparency = 0.35 }
	)
	deco(
		model,
		"PadEdgeE",
		0.6,
		0.05,
		38.4,
		cx + 19.5,
		PAD_TOP - 0.025,
		PAD_Z,
		ec,
		MAT.SmoothPlastic,
		{ transparency = 0.35 }
	)

	-- Entrance doormat between the treadmill and the fence gap.
	pave(model, "PlotDoormat", cx - 8.5, 680, cx + 8.5, 685.4, C.stoneMid, PAVE_TOP)

	-- Fence: 15 posts with caps, two rails per side, 17 stud wide entrance at the treadmill side.
	local postPos = {}
	local function addPost(x, z)
		table.insert(postPos, { x, z })
	end
	addPost(cx - 20, 685)
	addPost(cx - 8.5, 685)
	addPost(cx + 8.5, 685)
	addPost(cx + 20, 685)
	for _, ox in ipairs({ -20, -10, 0, 10, 20 }) do
		addPost(cx + ox, 725)
	end
	for _, sz in ipairs({ 695, 705, 715 }) do
		addPost(cx - 20, sz)
		addPost(cx + 20, sz)
	end
	for k, p in ipairs(postPos) do
		box(
			model,
			"FencePost_" .. k,
			0.9,
			3.1,
			0.9,
			p[1],
			PAD_TOP + 1.55,
			p[2],
			C.navy2,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		box(
			model,
			"FenceCap_" .. k,
			1.25,
			0.35,
			1.25,
			p[1],
			PAD_TOP + 3.25,
			p[2],
			accent,
			MAT.SmoothPlastic,
			{ collide = true }
		)
	end
	local railColor = rgb(244, 248, 255)
	local railIdx = 0
	local function rail(x1, z1, x2, z2)
		local cxr, czr = (x1 + x2) / 2, (z1 + z2) / 2
		for _, h in ipairs({ 0.95, 2.3 }) do
			railIdx = railIdx + 1
			box(
				model,
				"FenceRail_" .. railIdx,
				0.38,
				0.55,
				0.38,
				cxr,
				PAD_TOP + h,
				czr,
				railColor,
				MAT.SmoothPlastic,
				{ collide = true }
			)
			local r = find(model, "FenceRail_" .. railIdx)
			if math.abs(x2 - x1) >= math.abs(z2 - z1) then
				r.Size = v3(math.abs(x2 - x1), 0.55, 0.38)
			else
				r.Size = v3(0.38, 0.55, math.abs(z2 - z1))
			end
		end
	end
	rail(cx - 20, 685, cx - 8.5, 685)
	rail(cx + 8.5, 685, cx + 20, 685)
	rail(cx - 20, 725, cx + 20, 725)
	rail(cx - 20, 685, cx - 20, 725)
	rail(cx + 20, 685, cx + 20, 725)

	-- Plot board: server updates BoardTitle, BoardOwner and BoardLuck on the BoardGui SurfaceGuis.
	local board = mustFind(model, "Board")
	board.Color = C.navy2
	board.Material = MAT.SmoothPlastic
	for _, c in ipairs(board:GetChildren()) do
		c:Destroy()
	end
	plotBoardGui(board, NORMAL.Front, accent)
	plotBoardGui(board, NORMAL.Back, accent)
	local boardPost = mustFind(model, "BoardPost")
	boardPost.Color = C.navy2
	boardPost.Material = MAT.SmoothPlastic
	box(
		model,
		"BoardPostL",
		0.8,
		6.2,
		0.8,
		cx - 4.3,
		PAD_TOP + 3.1,
		728.4,
		C.navy3,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(
		model,
		"BoardPostR",
		0.8,
		6.2,
		0.8,
		cx + 4.3,
		PAD_TOP + 3.1,
		728.4,
		C.navy3,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(
		model,
		"BoardTop",
		10.3,
		0.5,
		1.1,
		cx,
		25.5,
		728.2,
		accent,
		MAT.SmoothPlastic,
		{ collide = false, query = false, touch = false, shadow = false }
	)

	-- Treadmill (same model, parts and positions; restyled).
	local tm = mustFind(model, "Treadmill")
	restyleTreadmill(tm, cx)
end

local function rebuildPlots()
	for i = 1, 5 do
		rebuildPlot(i)
	end
	print("rebuilt 5 plots (pad, hatch marker, fence, board, treadmill look)")
end

-- ===== 6. Yard props, helper stand and rebirth altar =====
local function rebuildTorii(props)
	local model = mustFind(props, "ToriiGate")
	clearChildren(model)
	local gx, gz = CX, 540
	local base = YARD_Y + 0.05
	box(model, "PillarL", 2.8, 18, 2.8, gx - 12, base + 9, gz, C.red, MAT.SmoothPlastic, { collide = true })
	box(model, "PillarR", 2.8, 18, 2.8, gx + 12, base + 9, gz, C.red, MAT.SmoothPlastic, { collide = true })
	box(model, "LowerBeam", 24, 1.2, 2.6, gx, base + 13.6, gz, C.red, MAT.SmoothPlastic, { collide = true })
	box(model, "TopBeam", 29.5, 1.6, 3.4, gx, base + 17.2, gz, C.red, MAT.SmoothPlastic, { collide = true })
	box(model, "TopCap", 31.5, 0.9, 4.2, gx, base + 18.45, gz, C.navy2, MAT.SmoothPlastic, { collide = true })
	box(model, "PlinthL", 3.8, 1.0, 3.8, gx - 12, YARD_Y + 0.5, gz, C.stoneMid, MAT.SmoothPlastic, { collide = true })
	box(model, "PlinthR", 3.8, 1.0, 3.8, gx + 12, YARD_Y + 0.5, gz, C.stoneMid, MAT.SmoothPlastic, { collide = true })
	box(model, "ToriiGlow", 20, 0.35, 0.35, gx, base + 12.85, gz, C.gold, MAT.Neon, {})
end

local function rebuildSellStall(props)
	local model = mustFind(props, "SellStall")
	local newX, newZ = 8, 492
	local counter = mustFind(model, "Counter")
	local shiftX = newX - counter.CFrame.Position.X
	local shiftZ = newZ - counter.CFrame.Position.Z
	for _, c in ipairs(model:GetChildren()) do
		if string.sub(c.Name, 1, 5) == "Stall" then
			c:Destroy()
		end
	end
	for _, p in ipairs(model:GetChildren()) do
		if
			p:IsA("BasePart")
			and p.Name ~= "SellSignAnchor"
			and (math.abs(shiftX) > 0.01 or math.abs(shiftZ) > 0.01)
		then
			p.CFrame = p.CFrame + roblox.Vector3.new(shiftX, 0, shiftZ)
			if p.Name == "Counter" then
				p.Color = rgb(238, 230, 214)
				p.Material = MAT.SmoothPlastic
			elseif p.Name == "CounterTop" then
				p.Color = C.red
			elseif p.Name == "Post" then
				p.Color = C.navy2
			elseif p.Name == "AwningStripe" then
				p.Material = MAT.SmoothPlastic
			end
		end
	end
	local anchor = mustFind(model, "SellSignAnchor")
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = cf(newX, 29.5, newZ)
	chipBillboard(anchor, "SELL STALL", C.gold, 9, 2.2, 110)
	box(
		model,
		"StallBase",
		11.2,
		0.5,
		6.2,
		newX,
		PAVE_TOP + 0.25,
		newZ,
		C.stoneMid,
		MAT.SmoothPlastic,
		{ collide = true }
	)
end

local function rebuildCraftMachine(props)
	local model = mustFind(props, "CraftMachine")
	local body = mustFind(model, "Body")
	body.Color = rgb(30, 62, 116)
	body.Material = MAT.SmoothPlastic
	local top = mustFind(model, "Top")
	top.Color = rgb(238, 244, 252)
	top.Material = MAT.SmoothPlastic
	for _, c in ipairs(model:GetChildren()) do
		if string.sub(c.Name, 1, 5) == "Craft" and c:IsA("BasePart") and c.Name ~= "CraftSignAnchor" then
			c:Destroy()
		end
	end
	box(
		model,
		"CraftPad",
		13.4,
		0.5,
		10.4,
		125,
		PAVE_TOP + 0.25,
		600,
		C.stoneMid,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(model, "CraftPanel", 6.4, 3.4, 0.4, 125, 21.6, 595.8, C.cyan, MAT.Neon, { transparency = 0.1 })
	box(model, "CraftSideL", 0.5, 7.5, 0.5, 119.2, 20.6, 596.2, C.cyan, MAT.Neon, { transparency = 0.1 })
	box(model, "CraftSideR", 0.5, 7.5, 0.5, 130.8, 20.6, 596.2, C.cyan, MAT.Neon, { transparency = 0.1 })
	box(model, "CraftTopStrip", 9.2, 0.35, 0.5, 125, 26.3, 596.0, C.gold, MAT.Neon, {})
	box(model, "CraftBeam", 12.6, 0.5, 0.6, 125, 27.0, 600, C.gold, MAT.SmoothPlastic, {})
	local anchor = mustFind(model, "CraftSignAnchor")
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	chipBillboard(anchor, "CRAFT MACHINE", C.cyan, 13, 2.6, 110)
end

local function rebuildGradesPad(props)
	local model = mustFind(props, "GradesTraitsPad")
	local outer = mustFind(model, "PadOuter")
	outer.Color = rgb(236, 228, 210)
	outer.Material = MAT.Marble
	local inner = mustFind(model, "PadInner")
	inner.Color = rgb(196, 228, 255)
	inner.Material = MAT.SmoothPlastic
	for _, c in ipairs(model:GetChildren()) do
		if
			string.sub(c.Name, 1, 6) == "Grades"
			and c:IsA("BasePart")
			and c.Name ~= "GradesSignAnchor"
			and c.Name ~= "GradesSubAnchor"
		then
			c:Destroy()
		end
	end
	ringXZ(model, "GradesRing", 55, 16.62, 555, 3.25, 0.45, 0.05, C.cyan, MAT.Neon, { transparency = 0.2 }, 16)
	for idx, corner in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		deco(
			model,
			"GradesGem_" .. idx,
			1.1,
			0.4,
			1.1,
			55 + corner[1] * 4.4,
			16.75,
			555 + corner[2] * 4.4,
			C.gold,
			MAT.Neon,
			{
				transparency = 0.1,
			}
		)
	end
	local signAnchor = mustFind(model, "GradesSignAnchor")
	signAnchor.Transparency = 1
	signAnchor.CanCollide = false
	signAnchor.CanQuery = false
	signAnchor.CanTouch = false
	chipBillboard(signAnchor, "GRADES & TRAITS", C.gold, 13, 2.6, 100)
	local subAnchor = mustFind(model, "GradesSubAnchor")
	subAnchor.Transparency = 1
	subAnchor.CanCollide = false
	subAnchor.CanQuery = false
	subAnchor.CanTouch = false
end

local function rebuildSummonArch(props)
	local model = mustFind(props, "SummonArch")
	clearChildren(model)
	local ax, az = -300, 566
	local base = YARD_Y + 0.05
	box(model, "PillarL", 2.4, 13, 2.4, ax, base + 6.5, az - 6, C.navy3, MAT.SmoothPlastic, { collide = true })
	box(model, "PillarR", 2.4, 13, 2.4, ax, base + 6.5, az + 6, C.navy3, MAT.SmoothPlastic, { collide = true })
	box(model, "TopBeam", 2.8, 1.8, 15, ax, base + 13.9, az, C.navy2, MAT.SmoothPlastic, { collide = true })
	box(model, "ArchCap", 3.6, 0.7, 16.4, ax, base + 15.15, az, C.gold, MAT.SmoothPlastic, { collide = true })
	addPart(model, "Gem", v3(3, 3, 3), cf(ax, base + 17.0, az, 0, 45, 45), C.cyan, MAT.Neon, {
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
	box(model, "ArchBandL", 2.7, 0.7, 2.7, ax, base + 2.0, az - 6, C.gold, MAT.Neon, {})
	box(model, "ArchBandR", 2.7, 0.7, 2.7, ax, base + 2.0, az + 6, C.gold, MAT.Neon, {})
	box(model, "ArchGlowL", 0.4, 9.5, 0.4, ax - 1.35, base + 7.0, az - 6, C.cyan, MAT.Neon, { transparency = 0.1 })
	box(model, "ArchGlowR", 0.4, 9.5, 0.4, ax - 1.35, base + 7.0, az + 6, C.cyan, MAT.Neon, { transparency = 0.1 })
	local anchor = roblox.Instance.new("Part")
	anchor.Name = "SummonSignAnchor"
	anchor.Anchored = true
	anchor.Size = v3(1, 1, 1)
	anchor.CFrame = cf(ax, base + 20.2, az)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = model
	chipBillboard(anchor, "SUMMON", C.cyan, 9, 2.2, 100)
end

local function rebuildUpgradeBoard(props)
	local model = mustFind(props, "UpgradeBoardModel")
	local dx, dz = -24, 159 -- from (-238, 497) to (-262, 656)
	local post = mustFind(model, "BoardPost")
	local slab = mustFind(model, "BoardSlab")
	local face = mustFind(model, "BoardFace")
	local sign = mustFind(model, "BoardSign")
	if post.CFrame.Position.X > -250 then -- original spot; move once so the board faces the plot lane
		for _, p in ipairs({ post, slab, face, sign }) do
			p.CFrame = p.CFrame + roblox.Vector3.new(dx, 0, dz)
		end
	end
	post.Color = C.navy2
	post.Material = MAT.SmoothPlastic
	slab.Color = C.navy
	slab.Material = MAT.SmoothPlastic
	face.Color = C.navy2
	face.Material = MAT.SmoothPlastic
	sign.Transparency = 1
	sign.CanCollide = false
	sign.CanQuery = false
	sign.CanTouch = false
	for _, c in ipairs(face:GetChildren()) do
		c:Destroy()
	end
	for _, nid in ipairs({ NORMAL.Left, NORMAL.Right }) do
		local sg = surfaceGui(face, nid, 22)
		local back =
			glass(sg, "Backdrop", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), C.cyan, 8, 5, 0.04)
		label(back, "Head", "SYSTEM", roblox.UDim2.new(0, 28, 0, 18), roblox.UDim2.new(1, -56, 0, 30), C.cyan, {
			font = FONT.GothamBold,
			xalign = TXALIGN.Left,
		})
		label(back, "Title", "UPGRADES", roblox.UDim2.new(0, 28, 0, 52), roblox.UDim2.new(1, -56, 0, 74), C.goldLight, {
			font = FONT.GothamBlack,
			stroke = C.navy,
			strokeTransparency = 0.2,
		})
		frame(back, "Line", roblox.UDim2.new(0, 28, 0, 132), roblox.UDim2.new(1, -56, 0, 4), C.cyan, {})
		label(
			back,
			"Row1",
			"TREADMILL  ·  GRIP",
			roblox.UDim2.new(0, 28, 0, 150),
			roblox.UDim2.new(1, -56, 0, 52),
			C.white,
			{
				font = FONT.GothamBold,
			}
		)
		label(
			back,
			"Row2",
			"LUCK  ·  SHELF",
			roblox.UDim2.new(0, 28, 0, 208),
			roblox.UDim2.new(1, -56, 0, 52),
			C.white,
			{
				font = FONT.GothamBold,
			}
		)
		label(
			back,
			"Foot",
			"PRESS F OR TAP TO OPEN",
			roblox.UDim2.new(0, 28, 0, 286),
			roblox.UDim2.new(1, -56, 0, 36),
			C.mint,
			{
				font = FONT.GothamBold,
			}
		)
	end
	-- Easy-to-reach prompt and a clean frame around the board.
	for _, c in ipairs(post:GetChildren()) do
		if c.ClassName == "ProximityPrompt" and c.Name == "UpgradeBoardPrompt" then
			c.MaxActivationDistance = 14
			c.RequiresLineOfSight = false
			c.HoldDuration = 0
		end
	end
	for _, c in ipairs(model:GetChildren()) do
		local n = c.Name
		if n == "BoardTop" or n == "BoardStep" or string.sub(n, 1, 9) == "BoardGlow" then
			c:Destroy()
		end
	end
	box(
		model,
		"BoardTop",
		1.5,
		0.5,
		12.8,
		-262,
		28.15,
		656,
		C.cyan,
		MAT.SmoothPlastic,
		{ collide = false, query = false, touch = false, shadow = false }
	)
	box(model, "BoardGlow", 0.25, 5.6, 0.35, -261.28, 24.7, 650.6, C.cyan, MAT.Neon, {})
	box(model, "BoardGlow2", 0.25, 5.6, 0.35, -261.28, 24.7, 661.4, C.cyan, MAT.Neon, {})
	box(
		model,
		"BoardStep",
		2.6,
		0.35,
		13.4,
		-262,
		PAVE_TOP + 0.17,
		656,
		C.stoneMid,
		MAT.SmoothPlastic,
		{ collide = true }
	)
end

local function rebuildHelperStand(helper)
	local counter = mustFind(helper, "Counter")
	counter.Color = C.navy3
	counter.Material = MAT.SmoothPlastic
	local top = mustFind(helper, "CounterTop")
	top.Color = rgb(238, 244, 252)
	top.Material = MAT.SmoothPlastic
	for _, name in ipairs({ "CounterTrim", "CounterTrimLow" }) do
		local t = find(helper, name)
		if t then
			t.Color = C.cyan
			t.Material = MAT.Neon
			t.Transparency = 0.05
		end
	end
	local board = mustFind(helper, "Board")
	board.Color = C.navy2
	board.Material = MAT.SmoothPlastic
	for _, c in ipairs(board:GetChildren()) do
		if c.ClassName == "SurfaceGui" then
			c:Destroy()
		end
	end
	local rows = {
		{ name = "INTERN", price = "$500", income = "+$5/s", color = rgb(26, 188, 172) },
		{ name = "EDITOR", price = "$13,000", income = "+$48/s", color = rgb(40, 120, 235) },
		{ name = "PRODUCER", price = "$50,000", income = "+$200/s", color = rgb(160, 90, 255) },
	}
	for _, nid in ipairs({ NORMAL.Front, NORMAL.Back }) do
		local sg = surfaceGui(board, nid, 96)
		local back =
			glass(sg, "Backdrop", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), C.cyan, 10, 3, 0.04)
		frame(
			back,
			"TopBar",
			roblox.UDim2.fromScale(0, 0),
			roblox.UDim2.new(1, 0, 0, 0.2),
			rgb(8, 30, 60),
			{ transparency = 0.05 }
		)
		label(
			back,
			"Title",
			"STUDIO ASSISTANTS",
			roblox.UDim2.new(0.04, 0, 0.02, 0),
			roblox.UDim2.new(0.92, 0, 0.16, 0),
			C.cyan,
			{
				font = FONT.GothamBlack,
				xalign = TXALIGN.Left,
			}
		)
		for k, r in ipairs(rows) do
			local y = 0.24 + (k - 1) * 0.185
			local row = frame(
				back,
				"Row" .. k,
				roblox.UDim2.new(0.04, 0, y, 0),
				roblox.UDim2.new(0.92, 0, 0.16, 0),
				rgb(14, 36, 72),
				{ transparency = 0 }
			)
			addCorner(row, 8)
			frame(row, "Bar", roblox.UDim2.fromScale(0, 0), roblox.UDim2.new(0.012, 0, 1, 0), r.color, {})
			label(row, "Name", r.name, roblox.UDim2.new(0.04, 0, 0, 0), roblox.UDim2.new(0.36, 0, 1, 0), C.white, {
				font = FONT.GothamBlack,
				xalign = TXALIGN.Left,
			})
			label(row, "Price", r.price, roblox.UDim2.new(0.4, 0, 0, 0), roblox.UDim2.new(0.3, 0, 1, 0), C.goldLight, {
				font = FONT.GothamBold,
			})
			label(row, "Income", r.income, roblox.UDim2.new(0.7, 0, 0, 0), roblox.UDim2.new(0.28, 0, 1, 0), C.mint, {
				font = FONT.GothamBold,
				xalign = TXALIGN.Right,
			})
		end
		label(
			back,
			"Footer",
			"WALK UP AND PRESS E TO HIRE OR UPGRADE",
			roblox.UDim2.new(0.04, 0, 0.84, 0),
			roblox.UDim2.new(0.92, 0, 0.12, 0),
			rgb(160, 200, 235),
			{
				font = FONT.GothamBold,
			}
		)
	end
	for _, c in ipairs(helper:GetChildren()) do
		if string.sub(c.Name, 1, 4) == "Help" then
			c:Destroy()
		end
	end
	for idx, orb in ipairs({ mustFind(helper, "TierOrb1"), mustFind(helper, "TierOrb2"), mustFind(helper, "TierOrb3") }) do
		orb.Size = v3(0.8, 0.8, 0.8)
		orb.Shape = SHAPE.Ball
		orb.Material = MAT.Neon
		orb.Color = rows[idx].color
		orb.CFrame = cf(39.6 + (idx - 1) * 2.4, 19.35, 689.2)
	end
	-- Canopy: two posts, roof and a glowing trim line.
	box(
		helper,
		"HelpPostL",
		0.6,
		8.0,
		0.6,
		42 - 4.6,
		16.16 + 4.0,
		688.8,
		C.navy2,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(
		helper,
		"HelpPostR",
		0.6,
		8.0,
		0.6,
		42 + 4.6,
		16.16 + 4.0,
		688.8,
		C.navy2,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(helper, "HelpRoof", 10.8, 0.5, 4.6, 42, 24.45, 690.2, C.blue, MAT.SmoothPlastic, { collide = true })
	box(helper, "HelpRoofTrim", 11.2, 0.25, 0.5, 42, 24.45, 687.9, C.white, MAT.Neon, {})
	box(helper, "HelpPad", 10.4, 0.06, 5.4, 42, PAVE_TOP + 0.03, 690.0, C.stoneMid, MAT.SmoothPlastic, {})
end

local function rebuildAltar(altar)
	local step1 = mustFind(altar, "DaisStep1")
	step1.Color = C.navy2
	step1.Material = MAT.Marble
	local step2 = mustFind(altar, "DaisStep2")
	step2.Color = C.navy3
	step2.Material = MAT.Marble
	for _, c in ipairs(altar:GetChildren()) do
		if c:IsA("BasePart") then
			if c.Name == "RunePillar" then
				c.Color = C.navy3
				c.Material = MAT.SmoothPlastic
			elseif c.Name == "PillarRuneLow" or c.Name == "PillarRuneHigh" then
				c.Color = C.cyan
				c.Material = MAT.Neon
			elseif c.Name == "PillarCap" then
				c.Color = C.white
				c.Material = MAT.SmoothPlastic
			elseif c.Name == "PurpleGlowRing" then
				c.Color = C.gold
				c.Material = MAT.Neon
				c.Transparency = 0.15
			elseif c.Name == "PurpleRingMask" then
				c.Color = C.navy2
				c.Material = MAT.SmoothPlastic
			elseif c.Name == "CrystalOrb" then
				c.Color = C.cyan
				c.Material = MAT.Neon
				c.Transparency = 0.05
			elseif c.Name == "OrbCore" then
				c.Color = C.white
				c.Material = MAT.Neon
			end
		end
	end
	for _, c in ipairs(altar:GetChildren()) do
		if string.sub(c.Name, 1, 5) == "Altar" then
			c:Destroy()
		end
	end
	ringXZ(altar, "AltarHalo", 72, PAVE_TOP + 0.03, 700, 7.0, 0.75, 0.06, C.gold, MAT.Neon, { transparency = 0.15 }, 20)
	box(
		altar,
		"AltarArchL",
		0.9,
		9.4,
		0.9,
		72 - 3.2,
		16.16 + 4.7,
		703.3,
		C.navy2,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(
		altar,
		"AltarArchR",
		0.9,
		9.4,
		0.9,
		72 + 3.2,
		16.16 + 4.7,
		703.3,
		C.navy2,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	box(altar, "AltarArchTop", 8.0, 0.8, 0.9, 72, 25.9, 703.3, C.gold, MAT.SmoothPlastic, { collide = true })
	local anchor = roblox.Instance.new("Part")
	anchor.Name = "AltarSignAnchor"
	anchor.Anchored = true
	anchor.Size = v3(1, 1, 1)
	anchor.CFrame = cf(72, 30.2, 703.0)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = altar
	local bb = roblox.Instance.new("BillboardGui")
	bb.Name = "AltarSign"
	bb.Adornee = anchor
	bb.Size = roblox.UDim2.fromScale(15, 4.2)
	bb.MaxDistance = 140
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = anchor
	local win = glass(bb, "Window", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), C.gold, 12, 2, 0.05)
	label(
		win,
		"Title",
		"REBIRTH ALTAR",
		roblox.UDim2.new(0.04, 0, 0.08, 0),
		roblox.UDim2.new(0.92, 0, 0.46, 0),
		C.goldLight,
		{
			font = FONT.GothamBlack,
			stroke = C.navy,
			strokeTransparency = 0.2,
		}
	)
	-- Sign text follows GameConfig.RebirthSpeedRequired (1,000 Speed), never a hard-coded old value.
	label(
		win,
		"Sub",
		"NEEDS 1,000 SPEED  ·  +25% INCOME",
		roblox.UDim2.new(0.04, 0, 0.56, 0),
		roblox.UDim2.new(0.92, 0, 0.36, 0),
		C.cyan,
		{
			font = FONT.GothamBold,
		}
	)
end

-- Rebirth altar and helper stand prompts use the current wording (the saved place had 500 Speed and swapped
-- helper stand prompt texts). Called at the end of rebuildProps so a re-run keeps them right.
local function fixPrompts()
	local altar = MapAdditions:FindFirstChild("RebirthAltar")
	if altar then
		for _, d in ipairs(altar:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Name == "RebirthAltarPrompt" then
				d.ActionText = "Rebirth - needs 1,000 Speed"
				d.ObjectText = "Rebirth Altar"
			end
		end
	end
	local helper = MapAdditions:FindFirstChild("HelperStand")
	if helper then
		for _, d in ipairs(helper:GetDescendants()) do
			if d:IsA("ProximityPrompt") and d.Name == "HelperStandPrompt" then
				d.ActionText = "Hire or Upgrade"
				d.ObjectText = "Studio Assistants"
			end
		end
	end
	print("fixed rebirth altar and helper stand prompt text")
end

local function rebuildProps()
	local props = mustFind(MapAdditions.Yard, "Props")
	rebuildTorii(props)
	rebuildSellStall(props)
	rebuildCraftMachine(props)
	rebuildGradesPad(props)
	rebuildSummonArch(props)
	rebuildUpgradeBoard(props)
	rebuildHelperStand(mustFind(MapAdditions, "HelperStand"))
	rebuildAltar(mustFind(MapAdditions, "RebirthAltar"))
	fixPrompts()
	print("restyled yard props, helper stand, rebirth altar and upgrade board")
end
-- ===== 7. Trees, hills, clouds, crates, rubble, title banners =====
local function rngFrom(seed)
	local state = seed % 233280
	return function()
		state = (state * 9301 + 49297) % 233280
		return state / 233280
	end
end

local function palmTree(parent, idx, x, z, baseY, trunkH, leafLen)
	cylY(parent, "PalmTrunk_" .. idx, 1.8, trunkH, x, baseY + trunkH / 2, z, C.trunk, MAT.SmoothPlastic, {
		collide = true,
		query = true,
		touch = true,
	})
	local topY = baseY + trunkH
	box(parent, "PalmCrown_" .. idx, 2.6, 1.2, 2.6, x, topY, z, C.leafDark, MAT.SmoothPlastic, {})
	for k = 1, 6 do
		local a = (k - 1) / 6 * math.pi * 2 + idx * 0.4
		local len = leafLen
		local lx, lz = x + math.cos(a) * len * 0.44, z + math.sin(a) * len * 0.44
		local leaf = roblox.Instance.new("Part")
		leaf.Name = "PalmLeaf_" .. idx .. "_" .. k
		leaf.Anchored = true
		leaf.Size = v3(len, 0.35, 2.3)
		leaf.CFrame = roblox.CFrame.new(lx, topY + 0.45, lz)
			* roblox.CFrame.Angles(0, -a, 0)
			* roblox.CFrame.Angles(0, 0, math.rad(-20))
		leaf.Color = (k % 2 == 0) and C.leafLight or C.leaf
		leaf.Material = MAT.SmoothPlastic
		leaf.CanCollide = false
		leaf.CanQuery = false
		leaf.CanTouch = false
		leaf.Parent = parent
	end
	for k = 1, 3 do
		local a = k / 3 * math.pi * 2
		ball(
			parent,
			"PalmNut_" .. idx .. "_" .. k,
			0.9,
			x + math.cos(a) * 0.9,
			topY - 0.2,
			z + math.sin(a) * 0.9,
			C.woodDark,
			MAT.SmoothPlastic,
			{}
		)
	end
end

local function toyTree(parent, idx, x, z, baseY, height, tone)
	cylY(parent, "TreeTrunk_" .. idx, 2.0, height * 0.48, x, baseY + height * 0.24, z, C.woodDark, MAT.SmoothPlastic, {
		collide = true,
		query = true,
		touch = true,
	})
	local topY = baseY + height * 0.62
	local mainTone = tone or C.leaf
	ball(parent, "TreeCrown_" .. idx .. "_1", height * 0.62, x, topY, z, mainTone, MAT.SmoothPlastic, {})
	ball(
		parent,
		"TreeCrown_" .. idx .. "_2",
		height * 0.42,
		x - height * 0.2,
		topY - height * 0.1,
		z + 0.4,
		C.leafLight,
		MAT.SmoothPlastic,
		{}
	)
	ball(
		parent,
		"TreeCrown_" .. idx .. "_3",
		height * 0.4,
		x + height * 0.22,
		topY - height * 0.06,
		z - 0.4,
		C.leafDark,
		MAT.SmoothPlastic,
		{}
	)
end

local function bush(parent, idx, x, z, baseY, d, tone)
	ball(parent, "Bush_" .. idx .. "_1", d, x, baseY + d * 0.36, z, tone or C.leaf, MAT.SmoothPlastic, {})
	ball(
		parent,
		"Bush_" .. idx .. "_2",
		d * 0.72,
		x + d * 0.42,
		baseY + d * 0.28,
		z + d * 0.18,
		C.leafLight,
		MAT.SmoothPlastic,
		{}
	)
end

local function rebuildGreenery()
	local yard = mustFind(MapAdditions, "Yard")
	local trees = freshFolder(yard, "Trees")
	local n = 0
	local palms = {
		{ -478, 430, 13 },
		{ -400, 470, 15 },
		{ -352, 508, 12 },
		{ -470, 650, 14 },
		{ -392, 706, 13 },
		{ -330, 742, 12 },
		{ -340, 394, 11 },
		{ -96, 394, 11 },
		{ -140, 448, 10 },
		{ 130, 430, 14 },
		{ 132, 520, 12 },
		{ 124, 552, 13 },
		{ 138, 640, 12 },
		{ 132, 752, 14 },
		{ -246, 748, 13 },
		{ 26, 752, 13 },
		{ 112, 746, 14 },
	}
	for _, p in ipairs(palms) do
		n = n + 1
		palmTree(trees, n, p[1], p[2], YARD_Y, p[3], 8.5)
	end
	local rounds = {
		{ -430, 500, 20 },
		{ -360, 640, 22 },
		{ -480, 720, 24 },
		{ -400, 420, 19 },
		{ 136, 470, 20 },
		{ 136, 700, 22 },
		{ -252, 700, 20 },
		{ 30, 748, 20 },
		{ -448, 748, 22 },
	}
	for _, t in ipairs(rounds) do
		n = n + 1
		toyTree(trees, n, t[1], t[2], YARD_Y, t[3], C.leaf)
	end
	local bushes = {
		{ -500, 480, 2.8 },
		{ -330, 420, 2.4 },
		{ -250, 460, 2.2 },
		{ 141, 560, 2.6 },
		{ 100, 750, 2.6 },
		{ -206, 760, 2.4 },
		{ 60, 750, 2.6 },
		{ -500, 700, 2.8 },
		{ 20, 440, 2.2 },
		{ -150, 440, 2.2 },
		{ 141, 410, 2.6 },
		{ -140, 750, 2.6 },
		{ -486, 600, 2.4 },
		{ 141, 600, 2.4 },
	}
	for _, b in ipairs(bushes) do
		n = n + 1
		bush(trees, n, b[1], b[2], YARD_Y, b[3], C.leaf)
	end

	-- Rolling toy hills outside the yard walls.
	local hills = mustFind(yard, "Hills")
	clearChildren(hills)
	local hillSpecs = {
		{ -640, 18, 560, 130, 64, 200, 1 },
		{ -400, 22, 860, 180, 70, 130, 0 },
		{ -140, 24, 880, 220, 80, 150, 1 },
		{ 150, 20, 850, 170, 60, 120, 0 },
		{ 280, 16, 560, 130, 56, 180, 1 },
		{ -620, 12, 760, 130, 50, 140, 0 },
		{ 270, 14, 740, 120, 46, 150, 0 },
		{ 0, 16, 890, 240, 60, 120, 1 },
	}
	for k, h in ipairs(hillSpecs) do
		ball(hills, "Hill_" .. k, 1, h[1], h[2], h[3], (h[7] == 1) and C.grassLight or C.grass, MAT.SmoothPlastic, {
			shape = SHAPE.Ball,
		})
		local hill = find(hills, "Hill_" .. k)
		hill.Size = v3(h[4], h[5], h[6])
		hill.CanCollide = false
		hill.CanQuery = false
		hill.CanTouch = false
		hill.CastShadow = false
	end

	-- A few soft clouds high above the map.
	local clouds = freshFolder(MapAdditions, "SkyClouds")
	local cloudSpecs = {
		{ -420, 120, 520 },
		{ -160, 138, 40 },
		{ -300, 126, -420 },
		{ 40, 132, 340 },
		{ -520, 116, -180 },
		{ -40, 142, 760 },
	}
	for k, c in ipairs(cloudSpecs) do
		for j, puff in ipairs({ { -9, 0, 18 }, { 2, 3, 28 }, { 12, -1, 20 } }) do
			ball(
				clouds,
				"Cloud_" .. k .. "_" .. j,
				puff[3],
				c[1] + puff[1] * 1.6,
				c[2] + puff[2],
				c[3] + (j - 2) * 5,
				C.white,
				MAT.SmoothPlastic,
				{
					transparency = 0.06,
				}
			)
		end
	end
	print("rebuilt greenery (palms, toy trees, hills, clouds)")
end

local function crate(parent, idx, x, y, z, s, rot)
	local body = addPart(
		parent,
		"Crate_" .. idx,
		v3(s, s, s),
		cf(x, y, z, 0, rot or 0, 0),
		C.wood,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	addPart(
		parent,
		"CrateStrapX_" .. idx,
		v3(s * 1.06, s * 0.2, s * 1.06),
		cf(x, y, z, 0, rot or 0, 0),
		C.navy2,
		MAT.SmoothPlastic,
		{ collide = false, query = false, touch = false }
	)
	addPart(
		parent,
		"CrateLid_" .. idx,
		v3(s * 1.08, s * 0.2, s * 1.08),
		cf(x, y + s * 0.36, z, 0, rot or 0, 0),
		C.woodDark,
		MAT.SmoothPlastic,
		{ collide = false, query = false, touch = false }
	)
	return body
end

local function rubblePile(parent, prefix, cx, cz, baseY, count, seed, accent)
	local rnd = rngFrom(seed)
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2 + rnd() * 0.8
		local r = 0.5 + rnd() * 2.2
		local w = 1.1 + rnd() * 1.2
		local h = 0.7 + rnd() * 0.9
		local d = 0.9 + rnd() * 1.0
		local block = roblox.Instance.new("Part")
		block.Name = prefix .. "_" .. i
		block.Anchored = true
		block.Size = v3(w, h, d)
		block.CFrame = roblox.CFrame.new(cx + math.cos(a) * r, baseY + h * 0.42, cz + math.sin(a) * r)
			* roblox.CFrame.Angles(math.rad((rnd() - 0.5) * 24), math.rad(rnd() * 180), math.rad((rnd() - 0.5) * 24))
		block.Color = (i % 2 == 0) and C.rubble or C.rubbleDark
		block.Material = MAT.Slate
		block.CanCollide = false
		block.CanQuery = false
		block.CanTouch = false
		block.Parent = parent
	end
	if accent then
		for i = 1, 2 do
			local a = rnd() * math.pi * 2
			local c = roblox.Instance.new("Part")
			c.Name = prefix .. "_Crystal_" .. i
			c.Anchored = true
			c.Size = v3(0.42, 1.0 + rnd() * 0.6, 0.42)
			c.CFrame = roblox.CFrame.new(cx + math.cos(a) * 1.6, baseY + 0.62, cz + math.sin(a) * 1.6)
				* roblox.CFrame.Angles(
					math.rad((rnd() - 0.5) * 30),
					math.rad(rnd() * 180),
					math.rad((rnd() - 0.5) * 30)
				)
			c.Color = accent
			c.Material = MAT.Neon
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.Parent = parent
		end
	end
end

local function rebuildYardDeco()
	local props = mustFind(MapAdditions.Yard, "Props")
	local decoFolder = freshFolder(props, "Deco")
	crate(decoFolder, 1, 22, YARD_Y + 1.2, 510, 2.4, 8)
	crate(decoFolder, 2, 25.6, YARD_Y + 1.2, 511.5, 2.4, -12)
	crate(decoFolder, 3, 23.8, YARD_Y + 3.62, 510.7, 2.2, 24)
	crate(decoFolder, 4, 104, YARD_Y + 1.1, 606.5, 2.2, 6)
	crate(decoFolder, 5, 104.2, YARD_Y + 3.3, 606.6, 2.0, -18)
	crate(decoFolder, 6, 107.8, YARD_Y + 1.1, 609.5, 2.2, 16)
	rubblePile(decoFolder, "RubbleWest", -282, 700, YARD_Y, 6, 7, C.blue)
	rubblePile(decoFolder, "RubbleBack", -40, 748, YARD_Y, 6, 13, C.cyan)
	rubblePile(decoFolder, "RubbleEast", 90, 744, YARD_Y, 6, 29, C.gold)
	rubblePile(decoFolder, "RubbleGarden", 98, 520, YARD_Y, 5, 41, C.blue)
end

local function rebuildTitleBanners()
	local yard = mustFind(MapAdditions, "Yard")
	local folder = freshFolder(yard, "TitleBanners")
	local specs = {
		{ x = -458, zone = 1, title = "The Sound of Your Heart", accent = rgb(0, 212, 255) },
		{ x = -378, zone = 2, title = "Lookism", accent = rgb(255, 196, 60) },
		{ x = -298, zone = 3, title = "Wind Breaker", accent = rgb(92, 255, 200) },
		{ x = -56, zone = 4, title = "Noblesse", accent = rgb(255, 216, 64) },
		{ x = 24, zone = 5, title = "Tower of God", accent = rgb(255, 140, 186) },
		{ x = 104, zone = 6, title = "Solo Leveling", accent = rgb(255, 186, 44) },
	}
	for k, s in ipairs(specs) do
		local part =
			addPart(folder, "TitleBanner_" .. k, v3(56, 12, 0.35), cf(s.x, 24.6, 376.35), C.navy2, MAT.SmoothPlastic, {
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			})
		local sg = surfaceGui(part, NORMAL.Back, 8)
		local win =
			glass(sg, "Window", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), s.accent, 14, 3, 0.02)
		frame(
			win,
			"SideL",
			roblox.UDim2.fromScale(0, 0),
			roblox.UDim2.new(0.018, 0, 1, 0),
			s.accent,
			{ transparency = 0.05 }
		)
		frame(
			win,
			"SideR",
			roblox.UDim2.new(0.982, 0, 0, 0),
			roblox.UDim2.new(0.018, 0, 1, 0),
			s.accent,
			{ transparency = 0.05 }
		)
		label(
			win,
			"ZoneTag",
			"ZONE " .. s.zone,
			roblox.UDim2.new(0.05, 0, 0.06, 0),
			roblox.UDim2.new(0.4, 0, 0.22, 0),
			s.accent,
			{
				font = FONT.GothamBold,
				xalign = TXALIGN.Left,
			}
		)
		label(
			win,
			"Title",
			string.upper(s.title),
			roblox.UDim2.new(0.05, 0, 0.28, 0),
			roblox.UDim2.new(0.9, 0, 0.66, 0),
			C.white,
			{
				font = FONT.GothamBlack,
				stroke = C.navy,
				strokeTransparency = 0.15,
			}
		)
	end
	print("hung 6 manhwa title banners on the front wall")
end

-- ===== 8. Zones =====
local ZONES = {
	{
		n = 1,
		pack = "p1",
		lane = "Lane_p1_Newsstand_Alley",
		gate = "ZoneGate_1_The_Sound_of_Your_Heart",
		title = "The Sound of Your Heart",
		place = "Newsstand Alley",
		speed = 0,
		P = {
			ground = rgb(72, 142, 236),
			road = rgb(214, 232, 255),
			main = rgb(18, 52, 110),
			wall = rgb(28, 74, 148),
			trim = rgb(0, 212, 255),
			accent = rgb(0, 212, 255),
			light = rgb(236, 246, 255),
			dark = rgb(5, 20, 40),
		},
	},
	{
		n = 2,
		pack = "p2",
		lane = "Lane_p2_Bookstore_Row",
		gate = "ZoneGate_2_Lookism",
		title = "Lookism",
		place = "Bookstore Row",
		speed = 100,
		P = {
			ground = rgb(128, 92, 224),
			road = rgb(234, 222, 250),
			main = rgb(76, 42, 150),
			wall = rgb(98, 58, 186),
			trim = rgb(255, 196, 60),
			accent = rgb(255, 196, 60),
			light = rgb(255, 244, 214),
			dark = rgb(24, 12, 56),
		},
	},
	{
		n = 3,
		pack = "p3",
		lane = "Lane_p3_Print_House",
		gate = "ZoneGate_3_Wind_Breaker",
		title = "Wind Breaker",
		place = "Print House",
		speed = 200,
		P = {
			ground = rgb(48, 166, 132),
			road = rgb(244, 234, 210),
			main = rgb(12, 104, 90),
			wall = rgb(18, 132, 114),
			trim = rgb(245, 234, 208),
			accent = rgb(92, 255, 200),
			light = rgb(252, 246, 230),
			dark = rgb(6, 42, 38),
		},
	},
	{
		n = 4,
		pack = "p4",
		lane = "Lane_p4_Webtoon_Studio",
		gate = "ZoneGate_4_Noblesse",
		title = "Noblesse",
		place = "Webtoon Studio",
		speed = 300,
		P = {
			ground = rgb(255, 162, 70),
			road = rgb(255, 242, 220),
			main = rgb(22, 36, 74),
			wall = rgb(34, 52, 102),
			trim = rgb(255, 216, 64),
			accent = rgb(255, 92, 96),
			light = rgb(255, 248, 232),
			dark = rgb(10, 18, 40),
		},
	},
	{
		n = 5,
		pack = "p5",
		lane = "Lane_p5_Archive_Tower",
		gate = "ZoneGate_5_Tower_of_God",
		title = "Tower of God",
		place = "Archive Tower",
		speed = 400,
		P = {
			ground = rgb(206, 178, 255),
			road = rgb(250, 243, 255),
			main = rgb(132, 98, 204),
			wall = rgb(158, 124, 224),
			trim = rgb(255, 222, 232),
			accent = rgb(255, 140, 186),
			light = rgb(255, 248, 254),
			dark = rgb(32, 20, 64),
		},
	},
	{
		n = 6,
		pack = "p6",
		lane = "Lane_p6_Finale_Spire",
		gate = "ZoneGate_6_Solo_Leveling",
		title = "Solo Leveling",
		place = "Finale Spire",
		speed = 500,
		P = {
			ground = rgb(176, 48, 80),
			road = rgb(250, 226, 170),
			main = rgb(88, 20, 42),
			wall = rgb(116, 28, 54),
			trim = rgb(255, 186, 44),
			accent = rgb(255, 186, 44),
			light = rgb(255, 246, 220),
			dark = rgb(18, 14, 36),
		},
	},
}

local function wallSeg(parent, idx, x1, z1, x2, z2, h, P, thick)
	thick = thick or 2.0
	local dx, dz = x2 - x1, z2 - z1
	local len = math.sqrt(dx * dx + dz * dz)
	local mx, mz = (x1 + x2) / 2, (z1 + z2) / 2
	local yaw = math.deg(math.atan(dx, dz))
	local base = LANE_Y
	addPart(
		parent,
		"RunWall_" .. idx,
		v3(thick, h, len),
		cf(mx, base + h / 2, mz, 0, yaw, 0),
		P.wall,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	addPart(
		parent,
		"RunWallCap_" .. idx,
		v3(thick + 0.5, 0.5, len + 0.4),
		cf(mx, base + h + 0.25, mz, 0, yaw, 0),
		P.trim,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	local px, pz = math.cos(math.rad(yaw)), -math.sin(math.rad(yaw))
	for _, side in ipairs({ -1, 1 }) do
		local ox, oz = px * side * (thick / 2 + 0.06), pz * side * (thick / 2 + 0.06)
		addPart(
			parent,
			"RunWallGlow_" .. idx .. "_" .. side,
			v3(0.12, 0.5, len - 1.2),
			cf(mx + ox, base + h * 0.62, mz + oz, 0, yaw, 0),
			P.accent,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
	end
end

local function zoneWalls(decoFolder, z, gz)
	local P = z.P
	local idx = 0
	local function seg(x1, z1, x2, z2, h, thick)
		idx = idx + 1
		wallSeg(decoFolder, idx, x1, z1, x2, z2, h or 16, P, thick)
	end
	if z.n == 1 then
		seg(-204.6, gz - 46, -204.6, gz - 98)
		seg(-204.6, gz - 108, -204.6, gz - 156)
		seg(-162.4, gz - 52, -162.4, gz - 104)
		seg(-162.4, gz - 114, -162.4, gz - 162)
		seg(-204.6, gz - 98, -214, gz - 98)
		seg(-162.4, gz - 104, -153, gz - 104)
		seg(-204.6, gz - 156, -215, gz - 156)
		seg(-162.4, gz - 162, -152, gz - 162)
	elseif z.n == 2 then
		seg(-204.6, gz - 46, -204.6, gz - 70)
		seg(-204.6, gz - 78, -204.6, gz - 110)
		seg(-162.4, gz - 46, -162.4, gz - 70)
		seg(-162.4, gz - 78, -162.4, gz - 110)
		seg(-204.6, gz - 110, -226, gz - 110)
		seg(-162.4, gz - 110, -141, gz - 110)
	elseif z.n == 3 then
		seg(-209, gz - 46, -219, gz - 72)
		seg(-224, gz - 84, -236, gz - 116)
		seg(-158, gz - 46, -148, gz - 72)
		seg(-143, gz - 84, -131, gz - 116)
	elseif z.n == 4 then
		seg(-204.6, gz - 46, -204.6, gz - 68, 12)
		seg(-204.6, gz - 76, -204.6, gz - 100, 16)
		seg(-204.6, gz - 108, -204.6, gz - 132, 11)
		seg(-162.4, gz - 54, -162.4, gz - 80, 15)
		seg(-162.4, gz - 88, -162.4, gz - 110, 11)
		seg(-162.4, gz - 118, -162.4, gz - 144, 17)
		seg(-204.6, gz - 100, -214, gz - 100, 16)
		seg(-162.4, gz - 80, -153, gz - 80, 15)
	elseif z.n == 5 then
		seg(-204.6, gz - 46, -204.6, gz - 70)
		seg(-204.6, gz - 78, -204.6, gz - 100)
		seg(-162.4, gz - 46, -162.4, gz - 70)
		seg(-162.4, gz - 78, -162.4, gz - 100)
		local pz = gz - 146
		local R = 29
		for _, a in ipairs({ 45, 90, 135, 180, 225, 270, 315 }) do
			local a1 = math.rad(a - 15)
			local a2 = math.rad(a + 15)
			seg(CX + R * math.sin(a1), pz + R * math.cos(a1), CX + R * math.sin(a2), pz + R * math.cos(a2), 11)
		end
	else
		seg(-206.4, gz - 46, -206.4, gz - 78, 18, 2.4)
		seg(-206.4, gz - 86, -206.4, gz - 124, 18, 2.4)
		seg(-160.6, gz - 46, -160.6, gz - 78, 18, 2.4)
		seg(-160.6, gz - 86, -160.6, gz - 124, 18, 2.4)
		seg(-206.4, gz - 124, -226, gz - 124, 18, 2.4)
		seg(-160.6, gz - 124, -141, gz - 124, 18, 2.4)
	end
end

-- ===== Landmarks =====
local function buildPortal(decoFolder, bz, P)
	local cx = CX
	cylY(
		decoFolder,
		"PortalDais1",
		24,
		0.5,
		cx,
		LANE_Y + 0.25,
		bz,
		P.dark,
		MAT.Marble,
		{ collide = true, query = true, touch = true }
	)
	cylY(
		decoFolder,
		"PortalDais2",
		18,
		0.5,
		cx,
		LANE_Y + 0.75,
		bz,
		P.wall,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	ringXZ(
		decoFolder,
		"PortalDaisRing",
		cx,
		LANE_Y + 1.05,
		bz,
		7.6,
		0.6,
		0.08,
		P.accent,
		MAT.Neon,
		{ transparency = 0.1 },
		18
	)
	for _, sx in ipairs({ -1, 1 }) do
		local px = cx + sx * 8.4
		box(
			decoFolder,
			"PortalPylon" .. sx,
			3.6,
			26,
			3.6,
			px,
			LANE_Y + 0.5 + 13,
			bz,
			P.dark,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		box(
			decoFolder,
			"PortalPylonGlow" .. sx,
			0.7,
			22,
			0.3,
			px,
			LANE_Y + 0.5 + 13,
			bz + 1.85,
			P.accent,
			MAT.Neon,
			{ transparency = 0.05 }
		)
		box(
			decoFolder,
			"PortalPylonGlowB" .. sx,
			0.7,
			22,
			0.3,
			px,
			LANE_Y + 0.5 + 13,
			bz - 1.85,
			P.accent,
			MAT.Neon,
			{ transparency = 0.05 }
		)
		box(
			decoFolder,
			"PortalPylonCap" .. sx,
			4.4,
			1.0,
			4.4,
			px,
			LANE_Y + 0.5 + 26.5,
			bz,
			P.trim,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		ball(decoFolder, "PortalPylonOrb" .. sx, 1.6, px, LANE_Y + 0.5 + 28.4, bz, P.accent, MAT.Neon, {})
		-- Side obelisks.
		box(
			decoFolder,
			"PortalObelisk" .. sx,
			2.2,
			7,
			2.2,
			cx + sx * 15.5,
			LANE_Y + 3.5,
			bz + 3,
			P.wall,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		box(
			decoFolder,
			"PortalObeliskTip" .. sx,
			1.4,
			1.6,
			1.4,
			cx + sx * 15.5,
			LANE_Y + 7.8,
			bz + 3,
			P.accent,
			MAT.Neon,
			{}
		)
	end
	box(
		decoFolder,
		"PortalLintel",
		23,
		3.2,
		3.6,
		cx,
		LANE_Y + 0.5 + 27.4,
		bz,
		P.main,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	box(
		decoFolder,
		"PortalLintelCap",
		24.6,
		0.8,
		4.2,
		cx,
		LANE_Y + 0.5 + 29.4,
		bz,
		P.trim,
		MAT.SmoothPlastic,
		{ collide = true }
	)
	ringXY(
		decoFolder,
		"PortalRing",
		cx,
		LANE_Y + 14.2,
		bz,
		5.8,
		1.0,
		1.0,
		P.accent,
		MAT.Neon,
		{ transparency = 0.05 },
		16
	)
	discZ(decoFolder, "PortalMembrane", 11.0, 0.25, cx, LANE_Y + 14.2, bz, P.accent, MAT.Neon, { transparency = 0.6 })
	for k, f in ipairs({ { -5.5, 34, 0 }, { 6, 36, 0.6 }, { 0, 39, 0 } }) do
		addPart(
			decoFolder,
			"PortalCube_" .. k,
			v3(1.7, 1.7, 1.7),
			cf(cx + f[1], f[2], bz + f[3], 25, 30 + k * 15, 20),
			P.accent,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
				transparency = 0.1,
			}
		)
	end
end

local function buildTower(decoFolder, bz, P)
	local cx = CX
	cylY(
		decoFolder,
		"TowerDais1",
		24,
		0.6,
		cx,
		LANE_Y + 0.3,
		bz,
		P.dark,
		MAT.Marble,
		{ collide = true, query = true, touch = true }
	)
	cylY(
		decoFolder,
		"TowerDais2",
		19,
		0.5,
		cx,
		LANE_Y + 0.85,
		bz,
		P.wall,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	ringXZ(
		decoFolder,
		"TowerDaisRing",
		cx,
		LANE_Y + 1.14,
		bz,
		8.2,
		0.6,
		0.08,
		P.trim,
		MAT.Neon,
		{ transparency = 0.1 },
		18
	)
	local baseY = LANE_Y + 1.1
	local widths = { 15, 13.4, 11.8, 10.2, 8.6, 7.0 }
	for i, w in ipairs(widths) do
		local h = 6
		local y = baseY + (i - 0.5) * h
		box(
			decoFolder,
			"TowerTier_" .. i,
			w,
			h,
			w,
			cx,
			y,
			bz,
			(i % 2 == 1) and P.main or P.wall,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		box(
			decoFolder,
			"TowerBand_" .. i,
			w + 0.5,
			0.55,
			w + 0.5,
			cx,
			baseY + i * h - 0.28,
			bz,
			P.trim,
			MAT.SmoothPlastic,
			{}
		)
	end
	local topY = baseY + 6 * 6
	-- Gold door on the north face and two torches.
	box(decoFolder, "TowerDoorFrame", 5.6, 9.2, 0.5, cx, baseY + 4.6, bz + 7.62, P.trim, MAT.SmoothPlastic, {})
	box(decoFolder, "TowerDoor", 4.4, 8.2, 0.3, cx, baseY + 4.1, bz + 7.95, P.accent, MAT.Neon, { transparency = 0.2 })
	for _, sx in ipairs({ -1, 1 }) do
		cylY(
			decoFolder,
			"TowerTorchPost" .. sx,
			0.8,
			4.6,
			cx + sx * 9.6,
			LANE_Y + 2.3,
			bz + 9.6,
			P.dark,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		ball(decoFolder, "TowerTorchFlame" .. sx, 1.5, cx + sx * 9.6, LANE_Y + 5.2, bz + 9.6, C.goldLight, MAT.Neon, {})
	end
	ringXY(
		decoFolder,
		"TowerCrownRing",
		cx,
		topY + 2.4,
		bz,
		4.6,
		0.7,
		0.7,
		P.trim,
		MAT.Neon,
		{ transparency = 0.05 },
		14
	)
	addPart(decoFolder, "TowerCrownGem", v3(2.4, 2.4, 2.4), cf(cx, topY + 4.2, bz, 0, 45, 45), P.trim, MAT.Neon, {
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
	for k, f in ipairs({ { -6, 30, 0 }, { 6, 34, 0.5 }, { -5, 38, -0.5 }, { 5.5, 42, 0 } }) do
		addPart(
			decoFolder,
			"TowerFloat_" .. k,
			v3(1.2, 1.2, 1.2),
			cf(cx + f[1], f[2], bz + f[3], 20, 30 + k * 17, 25),
			P.trim,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
	end
end

local function buildBook(decoFolder, bz, P)
	local cx = CX
	cylY(
		decoFolder,
		"BookDais1",
		22,
		0.5,
		cx,
		LANE_Y + 0.25,
		bz,
		P.main,
		MAT.Marble,
		{ collide = true, query = true, touch = true }
	)
	cylY(
		decoFolder,
		"BookDais2",
		16,
		0.4,
		cx,
		LANE_Y + 0.7,
		bz,
		P.light,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	ringXZ(
		decoFolder,
		"BookDaisRing",
		cx,
		LANE_Y + 0.94,
		bz,
		7.0,
		0.55,
		0.08,
		P.accent,
		MAT.Neon,
		{ transparency = 0.1 },
		18
	)
	local tilt = math.rad(22)
	local coverW, coverL = 11.5, 17
	local rise = coverW * math.sin(tilt)
	local run = coverW * math.cos(tilt)
	local spineY = LANE_Y + 1.9
	for _, sx in ipairs({ -1, 1 }) do
		local ccx = cx + sx * (run / 2 + 0.1)
		local ccy = spineY + rise / 2
		local coverCF = roblox.CFrame.new(ccx, ccy, bz) * roblox.CFrame.Angles(0, 0, -sx * tilt)
		addPart(
			decoFolder,
			"BookCover" .. sx,
			v3(coverW, 1.1, coverL),
			coverCF,
			P.main,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		local nx, ny = sx * math.sin(tilt), math.cos(tilt)
		local pageCF = roblox.CFrame.new(ccx + nx * 0.74, ccy + ny * 0.74, bz) * roblox.CFrame.Angles(0, 0, -sx * tilt)
		addPart(
			decoFolder,
			"BookPages" .. sx,
			v3(coverW - 0.9, 0.36, coverL - 1.4),
			pageCF,
			P.light,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		local lineCF = roblox.CFrame.new(ccx + nx * 0.94, ccy + ny * 0.94, bz) * roblox.CFrame.Angles(0, 0, -sx * tilt)
		addPart(decoFolder, "BookLines" .. sx, v3(coverW - 2.8, 0.08, 0.3), lineCF, P.accent, MAT.Neon, {
			collide = false,
			query = false,
			touch = false,
			shadow = false,
		})
		addPart(
			decoFolder,
			"BookLines2_" .. sx,
			v3(coverW - 3.6, 0.08, 0.3),
			roblox.CFrame.new(ccx + nx * 0.94, ccy + ny * 0.94, bz + 2.4) * roblox.CFrame.Angles(0, 0, -sx * tilt),
			P.accent,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
	end
	discZ(
		decoFolder,
		"BookSpine",
		1.8,
		16.8,
		cx,
		spineY - 0.1,
		bz,
		P.trim,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	local pageSpecs = { { -1.6, -18, P.light }, { -0.2, -4, P.accent }, { 1.3, 12, P.light }, { 2.5, 26, P.light } }
	for k, pg in ipairs(pageSpecs) do
		local cfPage = roblox.CFrame.new(cx + pg[1], spineY + 7.2, bz) * roblox.CFrame.Angles(0, 0, math.rad(pg[2]))
		addPart(
			decoFolder,
			"BookFlip_" .. k,
			v3(0.25, 10.5, 13.5),
			cfPage,
			pg[3],
			(k == 2) and MAT.Neon or MAT.SmoothPlastic,
			{
				collide = false,
				query = false,
				touch = false,
				transparency = (k == 2) and 0.45 or 0,
				shadow = false,
			}
		)
	end
	local orbY = spineY + 15.5
	ball(decoFolder, "BookOrb", 3.6, cx, orbY, bz, P.accent, MAT.Neon, {})
	ringXY(decoFolder, "BookOrbRing", cx, orbY, bz + 0.4, 3.2, 0.4, 0.4, P.trim, MAT.Neon, { transparency = 0.1 }, 12)
	ball(decoFolder, "BookOrbSmallL", 1.2, cx - 4.8, orbY - 1.5, bz + 0.5, P.light, MAT.Neon, {})
	ball(decoFolder, "BookOrbSmallR", 1.2, cx + 4.8, orbY + 1.0, bz + 0.5, P.light, MAT.Neon, {})
end

local function buildComicWall(decoFolder, bz, P)
	local cx = CX
	cylY(
		decoFolder,
		"ComicDais",
		22,
		0.5,
		cx,
		LANE_Y + 0.25,
		bz,
		P.light,
		MAT.Marble,
		{ collide = true, query = true, touch = true }
	)
	cylY(
		decoFolder,
		"ComicDaisTop",
		16,
		0.35,
		cx,
		LANE_Y + 0.65,
		bz,
		P.trim,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	ringXZ(
		decoFolder,
		"ComicDaisRing",
		cx,
		LANE_Y + 0.88,
		bz,
		7.2,
		0.6,
		0.08,
		P.accent,
		MAT.Neon,
		{ transparency = 0.1 },
		18
	)
	local panels = {
		{ -11.6, 9.0, 17, -16, P.light, P.accent },
		{ -3.9, 9.6, 21, -6, P.main, P.trim },
		{ 3.9, 9.6, 19, 6, P.main, P.trim },
		{ 11.6, 9.0, 16, 16, P.light, P.accent },
	}
	for k, s in ipairs(panels) do
		local w, h, yaw, innerCol, decoCol = s[2], s[3], s[4], s[5], s[6]
		local zOff = ((k == 2) or (k == 3)) and -0.8 or 0
		local baseCF = roblox.CFrame.new(cx + s[1], LANE_Y + 1.0, bz + zOff) * roblox.CFrame.Angles(0, math.rad(yaw), 0)
		addPart(
			decoFolder,
			"ComicFrame_" .. k,
			v3(w, h, 0.9),
			baseCF * roblox.CFrame.new(0, h / 2, 0),
			(k % 2 == 1) and P.trim or P.main,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		addPart(
			decoFolder,
			"ComicInner_" .. k,
			v3(w - 1.4, h - 1.4, 0.35),
			baseCF * roblox.CFrame.new(0, h / 2, 0.5),
			innerCol,
			MAT.SmoothPlastic,
			{ collide = false, query = false, touch = false }
		)
		addPart(
			decoFolder,
			"ComicArtA_" .. k,
			v3(w - 3.2, 0.7, 0.25),
			baseCF * roblox.CFrame.new(0, h * 0.28, 0.75) * roblox.CFrame.Angles(0, 0, math.rad(22)),
			decoCol,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
		addPart(
			decoFolder,
			"ComicArtB_" .. k,
			v3(2.6, 2.6, 0.3),
			baseCF * roblox.CFrame.new(-w * 0.16, h * 0.62, 0.74) * roblox.CFrame.Angles(0, 0, math.rad(45)),
			decoCol,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
		addPart(
			decoFolder,
			"ComicArtC_" .. k,
			v3(w - 4.4, 0.5, 0.22),
			baseCF * roblox.CFrame.new(0.3, h * 0.16, 0.74),
			P.main,
			MAT.SmoothPlastic,
			{ collide = false, query = false, touch = false }
		)
	end
	local bursts = { { 0, 25.2, 1.0, 11, 2.0 }, { -8.2, 23.4, 2.2, 6.2, 1.2 }, { 8.4, 23.0, 2.0, 6.0, 1.2 } }
	for k, b in ipairs(bursts) do
		local by = LANE_Y + b[2]
		addPart(
			decoFolder,
			"ComicBurstA_" .. k,
			v3(b[4], b[5], 0.5),
			cf(cx + b[1], by, bz + b[3], 0, 0, 45),
			P.trim,
			MAT.Neon,
			{ transparency = 0.05 }
		)
		addPart(
			decoFolder,
			"ComicBurstB_" .. k,
			v3(b[4], b[5], 0.5),
			cf(cx + b[1], by, bz + b[3], 0, 0, -45),
			P.trim,
			MAT.Neon,
			{ transparency = 0.05 }
		)
		ball(
			decoFolder,
			"ComicBurstCore_" .. k,
			b[5] * 1.3,
			cx + b[1],
			by,
			bz + b[3] + 0.3,
			P.accent,
			MAT.Neon,
			{ transparency = 0.1 }
		)
	end
end

local function buildMirror(decoFolder, bz, P)
	local cx = CX
	cylY(
		decoFolder,
		"MirrorDais1",
		23,
		0.5,
		cx,
		LANE_Y + 0.25,
		bz,
		P.light,
		MAT.Marble,
		{ collide = true, query = true, touch = true }
	)
	cylY(
		decoFolder,
		"MirrorDais2",
		17,
		0.5,
		cx,
		LANE_Y + 0.75,
		bz,
		P.trim,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	ringXZ(
		decoFolder,
		"MirrorDaisRing",
		cx,
		LANE_Y + 1.05,
		bz,
		7.2,
		0.6,
		0.08,
		P.accent,
		MAT.Neon,
		{ transparency = 0.1 },
		18
	)
	local mirrorY = LANE_Y + 14.6
	local frameCol = rgb(238, 176, 150)
	ringXY(
		decoFolder,
		"MirrorFrame",
		cx,
		mirrorY,
		bz,
		6.6,
		1.15,
		1.2,
		frameCol,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true },
		18
	)
	discZ(decoFolder, "MirrorGlass", 11.9, 0.25, cx, mirrorY, bz, rgb(176, 232, 255), MAT.Neon, { transparency = 0.5 })
	addPart(
		decoFolder,
		"MirrorShine1",
		v3(0.35, 8.4, 0.4),
		cf(cx - 2.2, mirrorY + 0.3, bz + 0.25, 0, 0, 28),
		C.white,
		MAT.Neon,
		{ transparency = 0.15 }
	)
	addPart(
		decoFolder,
		"MirrorShine2",
		v3(0.28, 5.6, 0.4),
		cf(cx + 1.1, mirrorY + 0.6, bz + 0.25, 0, 0, 28),
		C.white,
		MAT.Neon,
		{ transparency = 0.2 }
	)
	for _, sx in ipairs({ -1, 1 }) do
		box(
			decoFolder,
			"MirrorPillar" .. sx,
			2.0,
			16,
			2.0,
			cx + sx * 9.6,
			LANE_Y + 1.0 + 8,
			bz,
			P.light,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		box(
			decoFolder,
			"MirrorPillarBand" .. sx,
			2.24,
			1.0,
			2.24,
			cx + sx * 9.6,
			LANE_Y + 1.0 + 11.2,
			bz,
			P.accent,
			MAT.SmoothPlastic,
			{}
		)
		box(
			decoFolder,
			"MirrorPillarCap" .. sx,
			2.7,
			0.8,
			2.7,
			cx + sx * 9.6,
			LANE_Y + 1.0 + 16.4,
			bz,
			P.trim,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		addPart(
			decoFolder,
			"MirrorDiamond" .. sx,
			v3(1.5, 1.5, 1.5),
			cf(cx + sx * 9.6, LANE_Y + 19.2, bz, 0, 45, 45),
			P.accent,
			MAT.Neon,
			{}
		)
	end
	box(
		decoFolder,
		"MirrorStand",
		3.6,
		6.2,
		2.4,
		cx,
		LANE_Y + 1.0 + 3.1,
		bz,
		P.light,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	box(decoFolder, "MirrorStandBand", 3.9, 0.8, 2.7, cx, LANE_Y + 1.0 + 4.6, bz, frameCol, MAT.SmoothPlastic, {})
	local floaters = {
		{ -4.8, 22.6, 1.8, 1.3 },
		{ 5.0, 24.2, 1.6, 1.5 },
		{ -9.0, 36.0, 0.6, 1.2 },
		{ 9.2, 38.4, 0.4, 1.4 },
		{ 0.4, 40.6, 0.2, 1.1 },
	}
	for k, f in ipairs(floaters) do
		addPart(
			decoFolder,
			"MirrorFloat_" .. k,
			v3(f[4], f[4], f[4]),
			cf(cx + f[1], LANE_Y + f[2], bz + f[3], 35, 45, 20),
			(k % 2 == 1) and P.accent or C.white,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
	end
end

local function buildSpire(decoFolder, bz, P)
	local cx = CX
	box(
		decoFolder,
		"SpireBase1",
		24,
		1.0,
		24,
		cx,
		LANE_Y + 0.5,
		bz,
		P.dark,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	box(
		decoFolder,
		"SpireBase2",
		19,
		1.0,
		19,
		cx,
		LANE_Y + 1.5,
		bz,
		P.main,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	box(
		decoFolder,
		"SpireBase3",
		14.5,
		1.0,
		14.5,
		cx,
		LANE_Y + 2.5,
		bz,
		P.dark,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	box(decoFolder, "SpireBelt1", 25, 0.5, 25, cx, LANE_Y + 0.85, bz, P.trim, MAT.SmoothPlastic, {})
	box(decoFolder, "SpireBelt2", 20, 0.5, 20, cx, LANE_Y + 1.85, bz, P.trim, MAT.SmoothPlastic, {})
	box(decoFolder, "SpireBelt3", 15.5, 0.5, 15.5, cx, LANE_Y + 2.85, bz, P.trim, MAT.SmoothPlastic, {})
	-- Crimson runner from the road up to the dais.
	deco(decoFolder, "SpireCarpet", 7, 0.06, 13, cx, LANE_Y + 0.05, bz + 18.5, rgb(206, 36, 66), MAT.SmoothPlastic)
	deco(decoFolder, "SpireCarpetL", 0.45, 0.08, 13, cx - 3.6, LANE_Y + 0.06, bz + 18.5, P.trim, MAT.Neon)
	deco(decoFolder, "SpireCarpetR", 0.45, 0.08, 13, cx + 3.6, LANE_Y + 0.06, bz + 18.5, P.trim, MAT.Neon)
	-- Spire tiers.
	local widths = { 11.0, 9.6, 8.2, 6.8, 5.4, 4.2, 3.2 }
	local baseY = LANE_Y + 3.0
	for i, w in ipairs(widths) do
		local h = 6
		box(
			decoFolder,
			"SpireTier_" .. i,
			w,
			h,
			w,
			cx,
			baseY + (i - 0.5) * h,
			bz,
			(i % 2 == 1) and P.main or P.dark,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		box(
			decoFolder,
			"SpireTierBand_" .. i,
			w + 0.6,
			0.5,
			w + 0.6,
			cx,
			baseY + (i - 1) * h + 0.3,
			bz,
			P.trim,
			MAT.SmoothPlastic,
			{}
		)
	end
	local topY = baseY + #widths * 6
	ball(decoFolder, "SpireCrownBall", 2.8, cx, topY + 1.6, bz, P.trim, MAT.Neon, { transparency = 0.05 })
	addPart(
		decoFolder,
		"SpireStarA",
		v3(11, 1.1, 1.1),
		cf(cx, topY + 4.0, bz, 0, 0, 45),
		P.trim,
		MAT.Neon,
		{ transparency = 0.05 }
	)
	addPart(
		decoFolder,
		"SpireStarB",
		v3(11, 1.1, 1.1),
		cf(cx, topY + 4.0, bz, 0, 0, -45),
		P.trim,
		MAT.Neon,
		{ transparency = 0.05 }
	)
	addPart(
		decoFolder,
		"SpireStarSpike",
		v3(1.1, 5.4, 1.1),
		cf(cx, topY + 6.4, bz),
		P.trim,
		MAT.Neon,
		{ transparency = 0.05 }
	)
	ringXY(decoFolder, "SpireRing1", cx, topY - 3.4, bz, 3.8, 0.55, 0.55, P.trim, MAT.Neon, { transparency = 0.05 }, 12)
	ringXY(decoFolder, "SpireRing2", cx, topY - 8.2, bz, 5.2, 0.55, 0.55, P.trim, MAT.Neon, { transparency = 0.1 }, 14)
	box(
		decoFolder,
		"SpireCrest",
		2.4,
		3.0,
		0.5,
		cx,
		LANE_Y + 9.5,
		bz + 4.6,
		rgb(255, 72, 94),
		MAT.Neon,
		{ transparency = 0.05 }
	)
	-- Four ruby pedestals and two braziers.
	for _, s in ipairs({ { -9.6, -9.6 }, { 9.6, -9.6 }, { -9.6, 9.6 }, { 9.6, 9.6 } }) do
		local px, pz = cx + s[1], bz + s[2]
		box(
			decoFolder,
			"SpirePedestal_" .. s[1] .. "_" .. s[2],
			2.0,
			2.6,
			2.0,
			px,
			LANE_Y + 1.0 + 1.3,
			pz,
			P.trim,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		addPart(
			decoFolder,
			"SpireRuby_" .. s[1] .. "_" .. s[2],
			v3(1.7, 1.7, 1.7),
			cf(px, LANE_Y + 4.4, pz, 0, 45, 45),
			rgb(255, 72, 94),
			MAT.Neon,
			{ transparency = 0.05 }
		)
	end
	for _, sx in ipairs({ -1, 1 }) do
		local bx, bzr = cx + sx * 7.2, bz + 14.2
		box(
			decoFolder,
			"SpireBrazierPost" .. sx,
			1.0,
			4.4,
			1.0,
			bx,
			LANE_Y + 2.2,
			bzr,
			P.dark,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		box(
			decoFolder,
			"SpireBrazierBowl" .. sx,
			2.4,
			0.8,
			2.4,
			bx,
			LANE_Y + 4.6,
			bzr,
			P.trim,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		ball(
			decoFolder,
			"SpireBrazierFlame" .. sx,
			1.6,
			bx,
			LANE_Y + 5.9,
			bzr,
			rgb(255, 150, 40),
			MAT.Neon,
			{ transparency = 0.05 }
		)
		ball(decoFolder, "SpireBrazierFlameCore" .. sx, 0.8, bx, LANE_Y + 6.6, bzr, C.goldLight, MAT.Neon, {})
	end
end

-- ===== Zone side decor =====
local function crystalCluster(decoFolder, prefix, x, z, baseY, P, seed, scale)
	local rnd = rngFrom(seed)
	local count = 3
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2 + rnd() * 0.6
		local d = 0.6 + rnd() * 0.45
		local h = (2.2 + rnd() * 1.6) * (scale or 1)
		local px, pz = x + math.cos(a) * 0.9, z + math.sin(a) * 0.9
		addPart(
			decoFolder,
			prefix .. "_" .. i,
			v3(d, h, d),
			cf(px, baseY + h * 0.45, pz, (rnd() - 0.5) * 24, rnd() * 180, (rnd() - 0.5) * 24),
			(i % 2 == 1) and P.accent or P.wall,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
				transparency = 0.08,
			}
		)
	end
	box(decoFolder, prefix .. "_Base", 3.6, 0.5, 3.6, x, baseY + 0.25, z, C.rubble, MAT.Slate, { collide = true })
end

local function lanternPost(decoFolder, prefix, x, z, baseY, P)
	cylY(decoFolder, prefix .. "_Post", 0.6, 6.4, x, baseY + 3.2, z, P.dark, MAT.SmoothPlastic, { collide = true })
	ball(decoFolder, prefix .. "_Lamp", 1.7, x, baseY + 7.0, z, P.light, MAT.Neon, { transparency = 0.05 })
	ringXZ(decoFolder, prefix .. "_Ring", x, baseY + 6.3, z, 1.2, 0.25, 0.2, P.accent, MAT.Neon, {}, 10)
end

local function zoneSideDecor(decoFolder, z, gz)
	local P = z.P
	local base = LANE_Y
	if z.n == 1 then
		crystalCluster(decoFolder, "Z1CrystalA", -232, gz - 70, base, P, 11)
		crystalCluster(decoFolder, "Z1CrystalB", -134, gz - 92, base, P, 17)
		crystalCluster(decoFolder, "Z1CrystalC", -230, gz - 120, base, P, 23)
	elseif z.n == 2 then
		crystalCluster(decoFolder, "Z2CrystalA", -232, gz - 74, base, P, 31)
		crystalCluster(decoFolder, "Z2CrystalB", -134, gz - 98, base, P, 37)
		for k, f in ipairs({ { -240, 26, gz - 96 }, { -128, 30, gz - 62 }, { -136, 33, gz - 130 } }) do
			addPart(
				decoFolder,
				"Z2GoldFloat_" .. k,
				v3(1.4, 1.4, 1.4),
				cf(f[1], f[2], f[3], 20, 30 + k * 16, 25),
				P.trim,
				MAT.Neon,
				{
					collide = false,
					query = false,
					touch = false,
					shadow = false,
				}
			)
		end
	elseif z.n == 3 then
		lanternPost(decoFolder, "Z3LampA", -226, gz - 64, base, P)
		lanternPost(decoFolder, "Z3LampB", -142, gz - 64, base, P)
		lanternPost(decoFolder, "Z3LampC", -226, gz - 112, base, P)
		lanternPost(decoFolder, "Z3LampD", -142, gz - 112, base, P)
		local rnd = rngFrom(53)
		for i = 1, 5 do
			local px = -235 + rnd() * 34
			local pz = gz - 52 - rnd() * 70
			if px > -206 and px < -160 then
				px = px - 34
			end
			addPart(
				decoFolder,
				"Z3Page_" .. i,
				v3(1.5, 0.06, 2.0),
				cf(px, base + 0.06, pz, 0, rnd() * 180, 0),
				P.light,
				MAT.SmoothPlastic,
				{
					collide = false,
					query = false,
					touch = false,
					shadow = false,
				}
			)
		end
	elseif z.n == 4 then
		local rnd = rngFrom(61)
		for i = 1, 6 do
			local px = (i % 2 == 0) and (-245 + rnd() * 28) or (-127 + rnd() * 20)
			local pz = gz - 52 - rnd() * 84
			cylY(
				decoFolder,
				"Z4Splat_" .. i,
				2.6 + rnd() * 1.8,
				0.05,
				px,
				base + 0.055,
				pz,
				(i % 3 == 0) and P.trim or ((i % 3 == 1) and P.accent or P.main),
				MAT.SmoothPlastic,
				{
					collide = false,
					query = false,
					touch = false,
					shadow = false,
				}
			)
		end
		for k, f in ipairs({ { -232, gz - 86 }, { -132, gz - 74 } }) do
			local lx, lz = f[1], f[2]
			cylY(
				decoFolder,
				"Z4BurstPost_" .. k,
				0.7,
				7.5,
				lx,
				base + 3.75,
				lz,
				P.main,
				MAT.SmoothPlastic,
				{ collide = true }
			)
			addPart(
				decoFolder,
				"Z4BurstA_" .. k,
				v3(6.4, 0.9, 0.6),
				cf(lx, base + 8.6, lz, 0, 0, 45),
				P.trim,
				MAT.Neon,
				{}
			)
			addPart(
				decoFolder,
				"Z4BurstB_" .. k,
				v3(6.4, 0.9, 0.6),
				cf(lx, base + 8.6, lz, 0, 0, -45),
				P.trim,
				MAT.Neon,
				{}
			)
		end
	elseif z.n == 5 then
		for i, f in ipairs({
			{ -230, gz - 70, 1.8 },
			{ -136, gz - 88, 1.5 },
			{ -228, gz - 116, 1.7 },
			{ -138, gz - 128, 1.4 },
		}) do
			box(
				decoFolder,
				"Z5DiamondBase_" .. i,
				3.0,
				0.5,
				3.0,
				f[1],
				base + 0.25,
				f[2],
				P.light,
				MAT.SmoothPlastic,
				{ collide = true }
			)
			addPart(
				decoFolder,
				"Z5Diamond_" .. i,
				v3(f[3], f[3], f[3]),
				cf(f[1], base + 1.9, f[2], 0, 45, 45),
				(i % 2 == 1) and P.accent or C.white,
				MAT.Neon,
				{
					collide = false,
					query = false,
					touch = false,
					shadow = false,
					transparency = 0.05,
				}
			)
		end
		for i, f in ipairs({ { -244, gz - 96 }, { -126, gz - 60 }, { -124, gz - 110 } }) do
			ringXZ(
				decoFolder,
				"Z5Halo_" .. i,
				f[1],
				base + 0.06,
				f[2],
				2.4,
				0.45,
				0.06,
				P.trim,
				MAT.Neon,
				{ transparency = 0.15 },
				12
			)
		end
	else
		for i, f in ipairs({ { -228, gz - 62 }, { -139, gz - 62 }, { -228, gz - 112 }, { -139, gz - 112 } }) do
			local bx, bzr = f[1], f[2]
			box(
				decoFolder,
				"Z6BrazierPost_" .. i,
				1.0,
				4.4,
				1.0,
				bx,
				base + 2.2,
				bzr,
				P.dark,
				MAT.SmoothPlastic,
				{ collide = true }
			)
			box(
				decoFolder,
				"Z6BrazierBowl_" .. i,
				2.4,
				0.8,
				2.4,
				bx,
				base + 4.6,
				bzr,
				P.trim,
				MAT.SmoothPlastic,
				{ collide = true }
			)
			ball(
				decoFolder,
				"Z6BrazierFlame_" .. i,
				1.5,
				bx,
				base + 5.8,
				bzr,
				rgb(255, 150, 40),
				MAT.Neon,
				{ transparency = 0.05 }
			)
		end
		crystalCluster(decoFolder, "Z6CrystalA", -238, gz - 90, base, P, 71)
		crystalCluster(decoFolder, "Z6CrystalB", -130, gz - 88, base, P, 77)
	end
end

-- ===== Zone sign, gate and ground =====
local function restyleZoneSign(z, gz, Signs)
	local bb = mustFind(Signs, "Label_ZoneLabel_p" .. z.n)
	for _, c in ipairs(bb:GetChildren()) do
		c:Destroy()
	end
	bb.Size = roblox.UDim2.fromScale(27, 10)
	bb.StudsOffset = roblox.Vector3.new(0, 2.2, 0)
	bb.MaxDistance = 340
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.ClipsDescendants = false
	local P = z.P
	local win = glass(bb, "Window", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), P.accent, 14, 3, 0.04)
	frame(
		win,
		"SideL",
		roblox.UDim2.fromScale(0, 0),
		roblox.UDim2.new(0.016, 0, 1, 0),
		P.accent,
		{ transparency = 0.05 }
	)
	frame(
		win,
		"SideR",
		roblox.UDim2.new(0.984, 0, 0, 0),
		roblox.UDim2.new(0.016, 0, 1, 0),
		P.accent,
		{ transparency = 0.05 }
	)
	frame(
		win,
		"HeadBar",
		roblox.UDim2.fromScale(0, 0),
		roblox.UDim2.new(1, 0, 0.26, 0),
		rgb(8, 30, 60),
		{ transparency = 0.05 }
	)
	label(
		win,
		"ZoneTag",
		"ZONE " .. z.n,
		roblox.UDim2.new(0.05, 0, 0.03, 0),
		roblox.UDim2.new(0.36, 0, 0.2, 0),
		P.accent,
		{
			font = FONT.GothamBold,
			xalign = TXALIGN.Left,
		}
	)
	local needText = (z.speed > 0) and ("NEEDS " .. z.speed .. " SPEED") or "OPEN TO ALL"
	label(
		win,
		"NeedTag",
		needText,
		roblox.UDim2.new(0.42, 0, 0.03, 0),
		roblox.UDim2.new(0.53, 0, 0.2, 0),
		(z.speed > 0) and C.goldLight or C.mint,
		{
			font = FONT.GothamBold,
			xalign = TXALIGN.Right,
		}
	)
	label(
		win,
		"Title",
		string.upper(z.title),
		roblox.UDim2.new(0.04, 0, 0.28, 0),
		roblox.UDim2.new(0.92, 0, 0.44, 0),
		C.white,
		{
			font = FONT.GothamBlack,
			stroke = P.dark,
			strokeTransparency = 0.15,
		}
	)
	label(
		win,
		"Sub",
		string.upper(z.place),
		roblox.UDim2.new(0.04, 0, 0.73, 0),
		roblox.UDim2.new(0.92, 0, 0.22, 0),
		P.light,
		{
			font = FONT.GothamBold,
		}
	)
end

local function restyleGate(z, gz, Gates)
	local model = mustFind(Gates, z.gate)
	local P = z.P
	local postL = mustFind(model, "PostL")
	local postR = mustFind(model, "PostR")
	local beam = mustFind(model, "TopBeam")
	local banner = mustFind(model, "Banner")
	local anchor = mustFind(model, "SpeedReqAnchor")
	for _, p in ipairs({ postL, postR }) do
		p.Color = P.wall
		p.Material = MAT.SmoothPlastic
		p.Transparency = 0
	end
	beam.Color = P.dark
	beam.Material = MAT.SmoothPlastic
	beam.Transparency = 0
	banner.Color = C.navy
	banner.Material = MAT.SmoothPlastic
	banner.Transparency = 0
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	for _, c in ipairs(model:GetChildren()) do
		if string.sub(c.Name, 1, 5) == "GateX" then
			c:Destroy()
		end
	end
	for _, side in ipairs({ { "L", -263 }, { "R", -104 } }) do
		for k, y in ipairs({ 21.5, 28.5, 35.5 }) do
			box(
				model,
				"GateXBand" .. side[1] .. k,
				3.35,
				0.9,
				3.35,
				side[2],
				y,
				gz,
				P.accent,
				MAT.Neon,
				{ transparency = 0.05 }
			)
		end
		box(model, "GateXCap" .. side[1], 3.7, 1.0, 3.7, side[2], 42.6, gz, P.dark, MAT.SmoothPlastic, {})
		ball(model, "GateXOrb" .. side[1], 1.8, side[2], 44.3, gz, P.accent, MAT.Neon, {})
	end
	box(model, "GateXBeamGlow", 156, 0.35, 0.5, CX, 44.1, gz, P.accent, MAT.Neon, {})
	for _, c in ipairs(banner:GetChildren()) do
		if c.ClassName == "SurfaceGui" then
			c:Destroy()
		end
	end
	local needText = (z.speed > 0) and ("NEEDS " .. z.speed .. " SPEED") or "OPEN TO ALL"
	for _, nid in ipairs({ NORMAL.Front, NORMAL.Back }) do
		local sg = surfaceGui(banner, nid, 8)
		local win =
			glass(sg, "Window", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), P.accent, 10, 3, 0.02)
		frame(
			win,
			"SideL",
			roblox.UDim2.fromScale(0, 0),
			roblox.UDim2.new(0.008, 0, 1, 0),
			P.accent,
			{ transparency = 0.05 }
		)
		frame(
			win,
			"SideR",
			roblox.UDim2.new(0.992, 0, 0, 0),
			roblox.UDim2.new(0.008, 0, 1, 0),
			P.accent,
			{ transparency = 0.05 }
		)
		label(
			win,
			"ZoneTag",
			"ZONE " .. z.n .. "  ·  " .. string.upper(z.place),
			roblox.UDim2.new(0.03, 0, 0.05, 0),
			roblox.UDim2.new(0.5, 0, 0.24, 0),
			P.accent,
			{
				font = FONT.GothamBold,
				xalign = TXALIGN.Left,
			}
		)
		label(
			win,
			"NeedTag",
			needText,
			roblox.UDim2.new(0.5, 0, 0.05, 0),
			roblox.UDim2.new(0.47, 0, 0.24, 0),
			(z.speed > 0) and C.goldLight or C.mint,
			{
				font = FONT.GothamBold,
				xalign = TXALIGN.Right,
			}
		)
		label(
			win,
			"Title",
			string.upper(z.title),
			roblox.UDim2.new(0.03, 0, 0.3, 0),
			roblox.UDim2.new(0.94, 0, 0.64, 0),
			C.white,
			{
				font = FONT.GothamBlack,
				stroke = P.dark,
				strokeTransparency = 0.15,
			}
		)
	end
end

local function restyleBuriedCard(z, gz)
	local cards = mustFind(MapAdditions, "BuriedCards")
	local card = mustFind(cards, "BuriedCard_" .. z.pack)
	local P = z.P
	for _, c in ipairs(card:GetChildren()) do
		if c.ClassName == "SurfaceGui" then
			c:Destroy()
		elseif c.Name == "Glow" then
			c.Color = P.accent
			c.Material = MAT.Neon
			c.Transparency = 0.45
			c:SetAttribute("BaseTransparency", 0.45)
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
		elseif c.ClassName == "PointLight" then
			c.Color = P.accent
			c.Brightness = 1.4
			c.Range = 11
			c.Shadows = false
		end
	end
	for _, face in ipairs({ NORMAL.Front, NORMAL.Back }) do
		local sg = roblox.Instance.new("SurfaceGui")
		sg.Name = "CardFace"
		sg.Face = face
		sg.SizingMode = roblox.Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 50
		sg.LightInfluence = 0
		sg.Parent = card
		local img = roblox.Instance.new("ImageLabel")
		img.Name = "CardBack"
		img.Size = roblox.UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = "rbxassetid://70879242605548"
		img.ScaleType = roblox.Enum.ScaleType.Fit
		img.Parent = sg
	end
	local light = find(card, "BuriedGlow")
	if not light then
		local l = roblox.Instance.new("PointLight")
		l.Name = "BuriedGlow"
		l.Color = P.accent
		l.Brightness = 1.4
		l.Range = 11
		l.Shadows = false
		l.Parent = card
	end
end

local function restylePedestal(z, pedZ)
	local pedestals = mustFind(MapAdditions, "PackPedestals")
	local ped = mustFind(pedestals, "Pedestal_" .. z.pack)
	ped.Color = z.P.dark
	ped.Material = MAT.Marble
	ped.Transparency = 0
	ped.Anchored = true
	ped.CanCollide = true
end

local function buildZone(z)
	local gz = GATE_Z[z.n]
	local pedZ = gz - 12
	local cardZ = gz - 21
	local P = z.P
	local zones = mustFind(MapAdditions, "Zones")
	local Gates = mustFind(MapAdditions, "Gates")
	local Signs = mustFind(MapAdditions, "Signs")

	-- Lane ground restyle (same part, position and size).
	local lane = mustFind(zones, z.lane)
	lane.Color = P.ground
	lane.Material = MAT.SmoothPlastic
	lane.Transparency = 0

	-- Label anchor stays in place; the billboard in Signs carries the styled sign.
	local labelPart = mustFind(zones, "ZoneLabel_p" .. z.n)
	labelPart.Transparency = 1
	labelPart.CanCollide = false
	labelPart.CanQuery = false
	labelPart.CanTouch = false
	labelPart.CastShadow = false
	labelPart.Anchored = true

	local decoFolder = freshFolder(zones, "ZoneDeco_p" .. z.n)

	-- Coloured canyon panels on the old corridor walls (inner faces).
	for _, side in ipairs({ { "L", -264.9, 0.45 }, { "R", -102.1, -0.45 } }) do
		local px = side[2]
		addPart(
			decoFolder,
			"CanyonPanel" .. side[1],
			v3(0.8, 24, 196),
			cf(px, LANE_Y + 12, gz - 89),
			P.wall,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		addPart(
			decoFolder,
			"CanyonPanelCap" .. side[1],
			v3(1.2, 0.6, 196.4),
			cf(px, LANE_Y + 24.3, gz - 89),
			P.trim,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		addPart(
			decoFolder,
			"CanyonPanelGlow" .. side[1],
			v3(0.2, 0.8, 190),
			cf(px + side[3], LANE_Y + 18, gz - 89),
			P.accent,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
	end

	-- Road from gate to landmark and back, with glowing guide lines.
	addPart(decoFolder, "Road", v3(34, 0.08, 198), cf(CX, LANE_Y - 0.02, gz - 89), P.road, MAT.Marble, {
		collide = true,
		query = true,
		touch = true,
		shadow = false,
	})
	for _, sx in ipairs({ -1, 1 }) do
		deco(
			decoFolder,
			"RoadGuide" .. sx,
			0.9,
			0.06,
			190,
			CX + sx * 16.1,
			LANE_Y + 0.01,
			gz - 89,
			P.accent,
			MAT.Neon,
			{ transparency = 0.15 }
		)
	end

	-- Pedestal dais and guardian nest marker (both stay clear of the card and gate line).
	cylY(
		decoFolder,
		"PedestalDais",
		12,
		0.12,
		CX,
		LANE_Y + 0.06,
		pedZ,
		P.dark,
		MAT.Marble,
		{ collide = true, query = true, touch = true }
	)
	ringXZ(
		decoFolder,
		"PedestalDaisRing",
		CX,
		LANE_Y + 0.17,
		pedZ,
		5.4,
		0.45,
		0.06,
		P.accent,
		MAT.Neon,
		{ transparency = 0.15 },
		16
	)
	local nestX = CX + 22
	cylY(decoFolder, "GuardianNestDisc", 8.6, 0.06, nestX, LANE_Y + 0.05, gz - 8, P.dark, MAT.SmoothPlastic, {
		transparency = 0.1,
		collide = false,
		query = false,
		touch = false,
		shadow = false,
	})
	ringXZ(
		decoFolder,
		"GuardianNestRing",
		nestX,
		LANE_Y + 0.08,
		gz - 8,
		4.4,
		0.55,
		0.06,
		P.accent,
		MAT.Neon,
		{ transparency = 0.2 },
		16
	)
	for k = 1, 6 do
		local a = (k - 1) / 6 * math.pi * 2
		deco(
			decoFolder,
			"GuardianNestSpike" .. k,
			0.4,
			1.2,
			0.4,
			nestX + math.cos(a) * 4.4,
			LANE_Y + 0.6,
			gz - 8 + math.sin(a) * 4.4,
			P.accent,
			MAT.Neon,
			{ transparency = 0.1 }
		)
	end

	-- Rubble ring around the buried card spot.
	local rubble = freshFolder(decoFolder, "BuriedRubble")
	local rnd = rngFrom(z.n * 997 + 13)
	for i = 1, 8 do
		local a = (i - 1) / 8 * math.pi * 2 + rnd() * 0.5
		local r = 2.5 + rnd() * 1.0
		local w, h, d = 1.1 + rnd() * 0.9, 0.6 + rnd() * 0.7, 0.9 + rnd() * 0.7
		addPart(
			rubble,
			"CardRubble_" .. i,
			v3(w, h, d),
			cf(
				-175.5 + math.cos(a) * r,
				LANE_Y + h * 0.42,
				cardZ + math.sin(a) * r,
				(rnd() - 0.5) * 18,
				rnd() * 180,
				(rnd() - 0.5) * 18
			),
			(i % 2 == 0) and C.rubble or C.rubbleDark,
			MAT.Slate,
			{
				collide = false,
				query = false,
				touch = false,
			}
		)
	end
	for i = 1, 3 do
		local a = (i - 1) / 3 * math.pi * 2 + 0.8
		addPart(
			rubble,
			"CardShard_" .. i,
			v3(0.4, 1.0 + rnd() * 0.6, 0.4),
			cf(
				-175.5 + math.cos(a) * 3.0,
				LANE_Y + 0.65,
				cardZ + math.sin(a) * 3.0,
				(rnd() - 0.5) * 24,
				rnd() * 180,
				(rnd() - 0.5) * 24
			),
			P.accent,
			MAT.Neon,
			{
				collide = false,
				query = false,
				touch = false,
				shadow = false,
			}
		)
	end

	-- Sign pylons flanking the zone sign.
	for _, sx in ipairs({ -1, 1 }) do
		local px = CX + sx * 19.8
		box(
			decoFolder,
			"SignPylon" .. sx,
			2.2,
			15,
			2.2,
			px,
			LANE_Y + 7.5,
			gz - 76,
			P.wall,
			MAT.SmoothPlastic,
			{ collide = true, query = true, touch = true }
		)
		box(
			decoFolder,
			"SignPylonCap" .. sx,
			2.8,
			0.8,
			2.8,
			px,
			LANE_Y + 15.4,
			gz - 76,
			P.dark,
			MAT.SmoothPlastic,
			{ collide = true }
		)
		ball(decoFolder, "SignPylonOrb" .. sx, 1.5, px, LANE_Y + 16.6, gz - 76, P.accent, MAT.Neon, {})
		deco(
			decoFolder,
			"SignPylonGlow" .. sx,
			0.25,
			10,
			0.5,
			px - sx * 1.1,
			LANE_Y + 7.6,
			gz - 76,
			P.accent,
			MAT.Neon,
			{ transparency = 0.1 }
		)
	end

	restyleZoneSign(z, gz, Signs)
	restyleGate(z, gz, Gates)
	zoneWalls(decoFolder, z, gz)
	local landmarkZ = gz - 146
	if z.n == 1 then
		buildPortal(decoFolder, landmarkZ, P)
	elseif z.n == 2 then
		buildTower(decoFolder, landmarkZ, P)
	elseif z.n == 3 then
		buildBook(decoFolder, landmarkZ, P)
	elseif z.n == 4 then
		buildComicWall(decoFolder, landmarkZ, P)
	elseif z.n == 5 then
		buildMirror(decoFolder, landmarkZ, P)
	else
		buildSpire(decoFolder, landmarkZ, P)
	end
	zoneSideDecor(decoFolder, z, gz)
	restyleBuriedCard(z, gz)
	restylePedestal(z, pedZ)

	-- Stone threshold over the seam to the next lane.
	if z.n < 6 then
		local seamZ = gz - 189
		addPart(decoFolder, "LaneSeam", v3(162, 0.2, 2), cf(CX, LANE_Y - 0.1, seamZ), P.ground, MAT.SmoothPlastic, {
			collide = true,
			query = true,
			touch = true,
			shadow = false,
		})
		addPart(decoFolder, "LaneSeamRoad", v3(34, 0.08, 2), cf(CX, LANE_Y - 0.02, seamZ), P.road, MAT.Marble, {
			collide = true,
			query = true,
			touch = true,
			shadow = false,
		})
	end
end

-- ===== 9. Run =====
styleLighting()
restyleOldBase()
rebuildYard()
rebuildPaths()
rebuildPlots()
rebuildProps()
rebuildGreenery()
rebuildYardDeco()
rebuildTitleBanners()
for _, z in ipairs(ZONES) do
	buildZone(z)
	print("built zone " .. z.n .. " " .. z.title)
end

fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
