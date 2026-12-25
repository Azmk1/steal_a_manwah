--!strict
-- export_movement_scene.luau: read-only scene and avatar proxy dump for the promo/qcmovev81
-- 390x844 software renders.
-- Run from the repo root (or devtools/):
--   lune run devtools/qcmovev81/export_movement_scene.luau before devtools/qcmovev81/render_before.json
--   lune run devtools/qcmovev81/export_movement_scene.luau after devtools/qcmovev81/render_after.json
-- Optional third arg: place path (default Place1.rbxl). Read-only: never writes the place.
-- Geometry comes from the real place lane p1 (Workspace ground and RunWall parts). The avatar
-- is a box proxy of an R15 character (about 5.46 studs tall); positions and timing come from
-- the real MovementMath numbers (live extracted source for "before", the QcMoveV81 transform
-- for "after").

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("../perfv81/PlaceV81")
local QcMoveV81 = require("./QcMoveV81")

local mode = process.args[1] or "before"
if mode ~= "before" and mode ~= "after" then
	error("mode must be before or after")
end
local outPath = process.args[2] or ("devtools/qcmovev81/render_" .. mode .. ".json")
local placePath = process.args[3] or PlaceV81.repoPath("Place1.rbxl")

local game = PlaceV81.readPlace(placePath)
local ws = game:GetService("Workspace")

-- ===== real lane geometry around p1 (from Place1.rbxl, read-only) =====
local CENTER_X, CENTER_Y, CENTER_Z = -183.5, 20.0, 280.0
local parts: { any } = {}
for _, d in ipairs(ws:GetDescendants()) do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" and d.Transparency < 1 then
		local p, s = d.CFrame.Position, d.Size
		local dx, dy, dz = p.X - CENTER_X, p.Y - CENTER_Y, p.Z - CENTER_Z
		if math.sqrt(dx * dx + dy * dy + dz * dz) <= 130 and p.Y > 8 and p.Y < 70 then
			local rx, ry, rz = d.CFrame:ToOrientation()
			table.insert(parts, {
				name = d.Name,
				x = p.X,
				y = p.Y,
				z = p.Z,
				sx = s.X,
				sy = s.Y,
				sz = s.Z,
				rx = math.deg(rx),
				ry = math.deg(ry),
				rz = math.deg(rz),
				colour = PlaceV81.hex(d.Color),
				mat = PlaceV81.shortEnum(d.Material),
				shape = if d:IsA("Part") then PlaceV81.shortEnum(d.Shape) else "Block",
				tr = d.Transparency,
			})
		end
	end
end

-- ===== MovementMath for the requested mode =====
local function exists(path: string): boolean
	local ok = pcall(function()
		return fs.metadata(path)
	end)
	return ok
end
local mathPath = if exists("devtools/extracted/ReplicatedStorage.MovementMath.luau")
	then "devtools/extracted/ReplicatedStorage.MovementMath.luau"
	else "../devtools/extracted/ReplicatedStorage.MovementMath.luau"
local clientPath = if exists("devtools/extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	then "devtools/extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau"
	else "../devtools/extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau"
local liveMathSrc = fs.readFile(mathPath)
local liveClientSrc = fs.readFile(clientPath)
local function loadMath(source: string): any
	local chunk, err = loadstring(source, "@render.MovementMath")
	if chunk == nil then
		error(tostring(err))
	end
	setfenv(chunk, setmetatable({}, { __index = getfenv(0) }))
	return chunk()
end
local state = QcMoveV81.stateOf(liveMathSrc, liveClientSrc)
local pendingSrc = liveMathSrc
if state == "applied" then
	-- reverse the MovementMath edits to recover the pending old numbers for a "before" render
	local out = liveMathSrc
	for _, stage in ipairs({ 2, 1 }) do
		local edits = QcMoveV81.editsFor(stage, "MovementMath")
		for i = #edits, 1, -1 do
			local e = edits[i]
			local hit = string.find(out, e.replacement, 1, true)
			if hit ~= nil then
				out = string.sub(out, 1, hit - 1) .. e.anchor .. string.sub(out, hit + #e.replacement)
			end
		end
	end
	pendingSrc = out
end
local afterSrc = select(1, QcMoveV81.transformTarget(pendingSrc, "MovementMath"))
local M = loadMath(if mode == "before" then pendingSrc else afterSrc)

-- ===== R15 box proxy (approximate standard R15 proportions, height 5.4572) =====
local GROUND_Y = 16.24
local START_Z = 318.0
local START_X = -183.5
local WALL_X = -164.2

local function avatarParts(x: number, y: number, z: number, yaw: number, squash: number, tr: number, pose: string): { any }
	local h = 5.4572 * squash
	local s = squash
	local colourTorso = "#1E90FF"
	local colourLeg = "#0B3D91"
	local colourArm = "#00D4FF"
	local colourHead = "#F2C14E"
	local list: { any } = {}
	local function box(name: string, ox: number, oy: number, oz: number, sx: number, sy: number, sz: number, colour: string)
		table.insert(list, {
			name = name,
			x = x + ox,
			y = y + oy,
			z = z + oz,
			sx = sx,
			sy = sy,
			sz = sz,
			rx = 0,
			ry = yaw,
			rz = 0,
			colour = colour,
			mat = "SmoothPlastic",
			shape = "Block",
			tr = tr,
		})
	end
	if pose == "slide" then
		-- low body: legs forward, torso leaned back (box proxy)
		box("SlideLegs", 0, 0.45 * s, 1.0, 0.95, 0.7 * s, 2.2, colourLeg)
		box("SlideTorso", 0, 1.15 * s, -0.35, 2.0, 1.5 * s, 1.0, colourTorso)
		box("SlideHead", 0, 2.35 * s, -0.55, 1.2, 1.1 * s, 1.1, colourHead)
		box("SlideArmL", -1.25, 1.15 * s, -0.2, 0.5, 1.2 * s, 0.6, colourArm)
		box("SlideArmR", 1.25, 1.15 * s, -0.2, 0.5, 1.2 * s, 0.6, colourArm)
	else
		-- standing R15 proxy, facing -Z (yaw 0 means +Z in the renderer, so use 180)
		box("LegL", -0.48 * s, 1.0 * h / 5.4572, 0, 0.85, 2.0 * s, 0.85, colourLeg)
		box("LegR", 0.48 * s, 1.0 * h / 5.4572, 0, 0.85, 2.0 * s, 0.85, colourLeg)
		box("Torso", 0, 3.0 * s, 0, 2.0, 2.0 * s, 1.0, colourTorso)
		box("Head", 0, 4.65 * s, 0, 1.2, 1.2 * s, 1.2, colourHead)
		box("ArmL", -1.3 * s, 3.1 * s, 0, 0.5, 2.0 * s, 0.6, colourArm)
		box("ArmR", 1.3 * s, 3.1 * s, 0, 0.5, 2.0 * s, 0.6, colourArm)
	end
	return list
end

local function integrateDash(t: number): number
	local steps = 200
	local dt = t / steps
	local dist = 0
	for i = 0, steps - 1 do
		dist += M.dashSpeedAt((i + 0.5) * dt) * dt
	end
	return dist
end

local function integrateSlide(entry: number, t: number): number
	local steps = 200
	local dt = t / steps
	local dist = 0
	for i = 0, steps - 1 do
		dist += M.slideSpeedAt(entry, (i + 0.5) * dt) * dt
	end
	return dist
end

local endT = M.DodgeDuration
local slideEnd = M.SlideDuration

-- Dash: ghost frames across the dash window, then the solid end pose.
local dashFrames = { 0, 0.15, 0.30, 0.45, endT }
local dashAvatars: { any } = {}
for i, t in ipairs(dashFrames) do
	local dist = integrateDash(t)
	local solid = i == #dashFrames
	local alpha = if solid then 1 else 0.28 + 0.1 * i
	for _, p in ipairs(avatarParts(START_X, GROUND_Y, START_Z - dist, 180, 1, 1 - alpha, "stand")) do
		table.insert(dashAvatars, p)
	end
end

-- Slide: entry from a 24 studs/s sprint, ghost at start, middle and end.
local slideFrames = { 0, slideEnd * 0.5, slideEnd }
local slideAvatars: { any } = {}
for i, t in ipairs(slideFrames) do
	local dist = integrateSlide(24, t)
	local solid = i == #slideFrames
	local alpha = if solid then 1 else 0.35 + 0.1 * i
	for _, p in ipairs(avatarParts(START_X, GROUND_Y, START_Z - dist, 180, 1, 1 - alpha, "slide")) do
		table.insert(slideAvatars, p)
	end
end

-- Landing dip: hard fall (30 studs/s) camera dip from landingDip(30).
local impactSpeed = 30
local dip = M.landingDip(impactSpeed)
local landingAvatar = avatarParts(START_X, GROUND_Y, 300, 180, 1 - 0.12 * (dip / 1.5), 0, "stand")

-- Wall run: enter near the right wall, run forward (-Z) for WallRunMaxTime.
local wallTime = M.WallRunMaxTime
local wallFrames = { 0, wallTime * 0.5, wallTime }
local wallAvatars: { any } = {}
for i, t in ipairs(wallFrames) do
	local z = 310 - M.WallRunSpeed * t
	local solid = i == #wallFrames
	local alpha = if solid then 1 else 0.32 + 0.12 * i
	for _, p in ipairs(avatarParts(WALL_X, GROUND_Y + 2.0, z, 180, 1, 1 - alpha, "stand")) do
		table.insert(wallAvatars, p)
	end
end

local wallDist = M.WallRunSpeed * M.WallRunMaxTime
local dashDist = integrateDash(endT)
local slideDist = integrateSlide(24, slideEnd)
local label = if mode == "before" then "BEFORE (live 0.79-0.87 numbers)" else "AFTER (V81 QC stage 1+2)"

local shots = {
	dash = {
		label = "DASH",
		number = string.format("%s: %.0f studs in %.2f s (launch %d, cruise %d, slide-out %d)",
			if mode == "before" then "before 50 / 0.50" else "after 60 / 0.60",
			dashDist,
			endT,
			M.DashLaunchSpeed,
			M.DashCruiseSpeed,
			M.DashSlideOutEndSpeed),
		cam = { pos = { START_X, 21.5, 345.0 }, target = { START_X, 19.0, 272.0 }, fov = 68.0 },
		avatars = dashAvatars,
	},
	slide = {
		label = "SLIDE",
		number = string.format("%s: speed %d studs/s, %.2f s, %.1f studs (entry 24)",
			if mode == "before" then "before 34 / 0.55" else "after 32 / 0.60",
			M.SlideSpeed,
			slideEnd,
			slideDist),
		cam = { pos = { START_X, 21.5, 345.0 }, target = { START_X, 18.6, 276.0 }, fov = 68.0 },
		avatars = slideAvatars,
	},
	landing_dip = {
		label = "LANDING DIP",
		number = string.format("%s: camera dip %.2f studs for %.2f s at 30 studs/s fall",
			if mode == "before" then "before 0.99 / 0.18" else "after 1.37 / 0.24",
			dip,
			M.LandingDipTime),
		cam = { pos = { START_X, 21.5 - dip, 345.0 }, target = { START_X, 19.0, 276.0 }, fov = 68.0 },
		avatars = landingAvatar,
	},
	wall_run = {
		label = "WALL RUN",
		number = string.format("%s: %d studs/s for %.2f s = %.1f studs (old 26 for 1.00 = 26.0)",
			if mode == "before" then "before 26 / 1.00" else "after 27 / 1.15",
			M.WallRunSpeed,
			wallTime,
			wallDist),
		cam = { pos = { -179.0, 21.5, 344.0 }, target = { -177.0, 20.0, 284.0 }, fov = 68.0 },
		avatars = wallAvatars,
	},
}

PlaceV81.writeJson(outPath, {
	mode = mode,
	label = label,
	softwareRender = true,
	note = "Box-proxy R15 avatar and real place geometry; software render only, not a Roblox Studio screenshot.",
	place = placePath,
	count = #parts,
	parts = parts,
	shots = shots,
})
print(string.format("movement render scene (%s): %d parts, dash %.2f studs, slide %.2f, dip %.3f, wall run %.2f studs -> %s",
	mode,
	#parts,
	dashDist,
	slideDist,
	dip,
	wallDist,
	outPath))
