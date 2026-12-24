-- apply_socialv50.luau: idempotent 0.50.0 leaderboard + base showcase pass into Place1.rbxl.
-- Run from devtools/:  lune run socialv50/apply_socialv50.luau
-- Writes:
--   ReplicatedStorage.SocialLogic, NetGuard, GameConfig, GuiLayout
--   ReplicatedStorage.Remotes.GetLeaderboard (RemoteFunction, created if missing)
--   ServerScriptService.GameServer (ordered score store, base board, throttled writes)
--   ServerScriptService.HatchServer (best unit pedestal on each plot)
--   StarterGui.Hud.HudClient (LEADERBOARD button + panel)
--   Workspace.MapAdditions.SocialBoard (top 10 base board near spawn)
--   Workspace.MapAdditions.PlotYard.Plot1..5.Pedestal (+ PedestalLabel billboard)
-- No new asset uploads: board and pedestals are native parts/GUI only.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local PLACE_PATH = "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local MAT = roblox.Enum.Material
local FONT = { Gotham = "Gotham", GothamBold = "GothamBold", GothamBlack = "GothamBlack" }
local NORMAL = roblox.Enum.NormalId
local SURFSIZE = roblox.Enum.SurfaceGuiSizingMode
local TXALIGN = roblox.Enum.TextXAlignment

local function rgb(r, g, b)
	return roblox.Color3.fromRGB(r, g, b)
end

local C = {
	navy = rgb(5, 20, 40),
	navy2 = rgb(10, 25, 50),
	navy3 = rgb(20, 44, 86),
	darkScreen = rgb(4, 14, 30),
	blue = rgb(30, 144, 255),
	cyan = rgb(0, 212, 255),
	cyanSoft = rgb(120, 226, 255),
	green = rgb(120, 230, 140),
	white = rgb(240, 248, 255),
	muted = rgb(142, 172, 208),
}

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
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function ensureModule(parent, name)
	local child = parent:FindFirstChild(name)
	if not child then
		child = roblox.Instance.new("ModuleScript")
		child.Name = name
		child.Parent = parent
	end
	return child
end

local function setSource(inst, path)
	local source = fs.readFile(path)
	if inst.Source ~= source then
		inst.Source = source
		print("wrote " .. inst:GetFullName() .. " <- " .. path)
	end
end

local function v3(x, y, z)
	return roblox.Vector3.new(x, y, z)
end

local function cf(x, y, z, rx, ry, rz)
	return roblox.CFrame.new(x, y, z) * roblox.CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local function addPart(parent, name, size, cframe, color, material, opts)
	opts = opts or {}
	local p = roblox.Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or MAT.SmoothPlastic
	p.TopSurface = roblox.Enum.SurfaceType.Smooth
	p.BottomSurface = roblox.Enum.SurfaceType.Smooth
	p.Transparency = opts.transparency or 0
	p.CanCollide = opts.collide == true
	p.CanQuery = opts.query == true
	p.CanTouch = opts.touch == true
	p.CastShadow = opts.shadow ~= false and opts.collide == true
	p.Parent = parent
	return p
end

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
	f.ZIndex = opts.zindex or 1
	f.ClipsDescendants = opts.clips == true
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
	t.TextXAlignment = opts.xalign or TXALIGN.Center
	t.TextYAlignment = opts.yalign or roblox.Enum.TextYAlignment.Center
	if opts.stroke then
		t.TextStrokeColor3 = opts.stroke
		t.TextStrokeTransparency = opts.strokeTransparency or 0.2
	end
	if opts.wrap then
		t.TextWrapped = true
	end
	if opts.zindex then
		t.ZIndex = opts.zindex
	end
	t.Parent = parent
	return t
end

local function glass(parent, name, pos, size, accent, cornerPx, strokePx, opacity)
	local f = frame(parent, name, pos, size, C.navy2, { transparency = opacity or 0.06 })
	addCorner(f, cornerPx or 6)
	addStroke(f, accent or C.cyan, strokePx or 2, 0.1)
	addGradient(f, rgb(13, 32, 64), rgb(5, 18, 38), 90)
	return f
end

-- ===== 1. Scripts and modules =====
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")

setSource(ensureModule(ReplicatedStorage, "SocialLogic"), "socialv50/ReplicatedStorage.SocialLogic.luau")
setSource(mustFind(ReplicatedStorage, "NetGuard"), "socialv50/ReplicatedStorage.NetGuard.luau")
setSource(mustFind(ReplicatedStorage, "GameConfig"), "socialv50/ReplicatedStorage.GameConfig.luau")
setSource(mustFind(ReplicatedStorage, "GuiLayout"), "socialv50/ReplicatedStorage.GuiLayout.luau")
setSource(mustFind(ServerScriptService, "GameServer"), "socialv50/ServerScriptService.GameServer.luau")
setSource(mustFind(ServerScriptService, "HatchServer"), "socialv50/ServerScriptService.HatchServer.luau")
setSource(mustFind(Hud, "HudClient"), "socialv50/StarterGui.Hud.HudClient.luau")

local Remotes = mustFind(ReplicatedStorage, "Remotes")
if not find(Remotes, "GetLeaderboard") then
	local remote = roblox.Instance.new("RemoteFunction")
	remote.Name = "GetLeaderboard"
	remote.Parent = Remotes
	print("created ReplicatedStorage.Remotes.GetLeaderboard")
end

-- ===== 2. Base top 10 board near spawn =====
local Workspace = mustFind(game, "Workspace")
local MapAdditions = mustFind(Workspace, "MapAdditions")

local oldBoard = find(MapAdditions, "SocialBoard")
if oldBoard then
	oldBoard:Destroy()
end

local board = roblox.Instance.new("Model")
board.Name = "SocialBoard"
board.Parent = MapAdditions

local SPAWN = v3(-188, 16.6, 416)
local BOARD_POS = v3(-146, 23.6, 416)
local boardCF = roblox.CFrame.lookAt(BOARD_POS, v3(SPAWN.X, BOARD_POS.Y, SPAWN.Z))

-- Backing slab, screen, plinth and posts.
local boardBack = addPart(
	board,
	"BoardBack",
	v3(11.6, 12.74, 0.6),
	boardCF * roblox.CFrame.new(0, -1.07, 0.35),
	C.navy2,
	MAT.SmoothPlastic,
	{ collide = true, query = true }
)
boardBack.Shape = roblox.Enum.PartType.Block
local boardScreen = addPart(
	board,
	"BoardScreen",
	v3(11, 10, 0.3),
	boardCF,
	C.darkScreen,
	MAT.SmoothPlastic,
	{ collide = false, query = true }
)
addPart(
	board,
	"BoardPlinth",
	v3(12, 0.6, 3.2),
	boardCF * roblox.CFrame.new(0, -7.14, 0.25),
	C.navy2,
	MAT.SmoothPlastic,
	{ collide = true, query = true }
)
-- Cyan neon top trim strip on the board frame.
addPart(
	board,
	"BoardTopGlow",
	v3(11.8, 0.22, 0.8),
	boardCF * roblox.CFrame.new(0, 5.32, 0.35),
	C.cyan,
	MAT.Neon,
	{ collide = false }
)

local boardGui = roblox.Instance.new("SurfaceGui")
boardGui.Name = "BoardGui"
boardGui.Face = NORMAL.Front
boardGui.SizingMode = SURFSIZE.FixedSize
boardGui.CanvasSize = roblox.Vector2.new(605, 550)
boardGui.LightInfluence = 0
boardGui.ClipsDescendants = true
boardGui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
boardGui.Parent = boardScreen

local backdrop =
	frame(boardGui, "Backdrop", roblox.UDim2.fromOffset(0, 0), roblox.UDim2.fromOffset(605, 550), C.darkScreen, {
		transparency = 0,
		zindex = 1,
	})
addGradient(backdrop, rgb(10, 28, 56), rgb(4, 14, 30), 90)
addStroke(backdrop, C.cyan, 2, 0.55)
addCorner(backdrop, 4)
label(backdrop, "Title", "LEADERBOARD", roblox.UDim2.fromOffset(24, 16), roblox.UDim2.fromOffset(557, 52), C.white, {
	font = FONT.GothamBlack,
	xalign = TXALIGN.Left,
	stroke = C.navy,
	strokeTransparency = 0.25,
	zindex = 2,
})
frame(backdrop, "TitleRule", roblox.UDim2.fromOffset(24, 76), roblox.UDim2.fromOffset(557, 3), C.cyan, {
	transparency = 0,
	zindex = 2,
})
label(
	backdrop,
	"Subtitle",
	"TOP 10 · INCOME PER SECOND",
	roblox.UDim2.fromOffset(24, 84),
	roblox.UDim2.fromOffset(557, 22),
	C.cyanSoft,
	{
		font = FONT.GothamBold,
		fixedSize = 17,
		xalign = TXALIGN.Left,
		zindex = 2,
	}
)

-- Ten fixed rows. The server shows/hides them and updates Rank, Name and Income.
for i = 1, 10 do
	local rowY = 118 + (i - 1) * 39
	local row =
		frame(backdrop, "Row_" .. i, roblox.UDim2.fromOffset(24, rowY), roblox.UDim2.fromOffset(557, 34), C.navy2, {
			transparency = 0.25,
			zindex = 2,
		})
	addCorner(row, 3)
	addStroke(row, if i % 2 == 1 then C.blue else C.cyan, 1, 0.72)
	row.Visible = false
	label(row, "Rank", "#" .. i, roblox.UDim2.fromOffset(10, 0), roblox.UDim2.fromOffset(48, 34), C.cyan, {
		font = FONT.GothamBold,
		fixedSize = 21,
		xalign = TXALIGN.Left,
		zindex = 3,
	})
	label(row, "Name", "Player", roblox.UDim2.fromOffset(62, 0), roblox.UDim2.fromOffset(310, 34), C.white, {
		font = FONT.Gotham,
		xalign = TXALIGN.Left,
		zindex = 3,
	})
	label(row, "Income", "+$0/s", roblox.UDim2.fromOffset(380, 0), roblox.UDim2.fromOffset(165, 34), C.green, {
		font = FONT.GothamBold,
		fixedSize = 21,
		xalign = TXALIGN.Right,
		zindex = 3,
	})
end

local emptyBox =
	frame(backdrop, "EmptyBox", roblox.UDim2.fromOffset(70, 214), roblox.UDim2.fromOffset(465, 128), C.navy, {
		transparency = 1,
		zindex = 2,
	})
label(emptyBox, "Empty", "NO SCORES YET", roblox.UDim2.fromOffset(0, 0), roblox.UDim2.fromOffset(465, 54), C.white, {
	font = FONT.GothamBlack,
	zindex = 3,
})
label(
	emptyBox,
	"EmptySub",
	"EARN INCOME TO APPEAR ON THE BOARD",
	roblox.UDim2.fromOffset(0, 62),
	roblox.UDim2.fromOffset(465, 40),
	C.muted,
	{
		font = FONT.GothamBold,
		fixedSize = 16,
		zindex = 3,
	}
)
label(
	backdrop,
	"Footer",
	"UPDATES EVERY 15s · SERVER SCORES ONLY",
	roblox.UDim2.fromOffset(24, 520),
	roblox.UDim2.fromOffset(557, 18),
	C.muted,
	{
		font = FONT.Gotham,
		fixedSize = 13,
		xalign = TXALIGN.Left,
		zindex = 2,
	}
)
print("built MapAdditions.SocialBoard at (-146, 23.6, 416)")

-- ===== 3. Best unit pedestal on each plot =====
local plotYard = mustFind(MapAdditions, "PlotYard")
local PAD_TOP = 16.65
for i = 1, 5 do
	local plot = mustFind(plotYard, "Plot" .. i)
	local cx = -200 + (i - 1) * 48
	local px, pz = cx - 13, 716
	for _, name in ipairs({ "Pedestal", "PedestalTrim" }) do
		local old = plot:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local pedestal = addPart(
		plot,
		"Pedestal",
		v3(6, 1, 6),
		cf(px, PAD_TOP + 0.5, pz),
		C.navy2,
		MAT.SmoothPlastic,
		{ collide = true, query = true, touch = true }
	)
	local bb = roblox.Instance.new("BillboardGui")
	bb.Name = "PedestalLabel"
	bb.Adornee = pedestal
	bb.Size = roblox.UDim2.fromScale(4.6, 1.28)
	bb.StudsOffset = v3(0, 7.4, 0)
	bb.MaxDistance = 50
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.ClipsDescendants = false
	bb.Enabled = false
	bb.Parent = pedestal
	local card = glass(bb, "Card", roblox.UDim2.fromScale(0, 0), roblox.UDim2.fromScale(1, 1), C.cyan, 8, 2, 0.06)
	label(
		card,
		"UnitName",
		"NO UNIT YET",
		roblox.UDim2.new(0.05, 0, 0.05, 0),
		roblox.UDim2.new(0.9, 0, 0.5, 0),
		C.white,
		{
			font = FONT.GothamBlack,
			xalign = TXALIGN.Left,
			stroke = C.navy,
			strokeTransparency = 0.25,
		}
	)
	label(
		card,
		"UnitInfo",
		"COMMON · +$0/s",
		roblox.UDim2.new(0.05, 0, 0.56, 0),
		roblox.UDim2.new(0.9, 0, 0.34, 0),
		C.cyanSoft,
		{
			font = FONT.GothamBold,
			xalign = TXALIGN.Left,
		}
	)
end
print("built Plot1..5.Pedestal with PedestalLabel")

fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
print("APPLIED 0.50.0 leaderboard + base showcase to " .. PLACE_PATH)
