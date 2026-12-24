-- apply_plotmachines.luau: idempotent 0.51.0 Plot Machines pass into Place1.rbxl.
-- Run from devtools/:  lune run plotmachines/apply_plotmachines.luau --write
-- Dry run prints what would change; add --write to save Place1.rbxl.
-- Writes:
--   ReplicatedStorage.PlotMachineLogic (new ModuleScript)
--   ReplicatedStorage.GameConfig (0.51.0 + helper prices/income)
--   ServerScriptService.GameServer (helper station attrs, HelperRing step-in, own machine attrs)
--   ServerScriptService.TreadmillServer (SpeedRing step-in)
--   StarterPlayer.StarterPlayerScripts.TreadmillClient (moved treadmill slats, ring + station plates)
--   Workspace.MapAdditions.PlotYard.Plot1..5.Treadmill (turned +90, moved to right front pocket)
--   Workspace.MapAdditions.PlotYard.Plot1..5.SpeedRing, HelperRing (lit floor rings)
--   Workspace.MapAdditions.PlotYard.Plot1..5.HelperStation (Base + BackPanel stand)
-- No new asset uploads: native parts and GUI only.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local PLACE_PATH = "../Place1.rbxl"
local WRITE = table.find(process.args, "--write") ~= nil
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))

local MAT = roblox.Enum.Material
local SHAPE = roblox.Enum.PartType

local function rgb(r, g, b)
	return roblox.Color3.fromRGB(r, g, b)
end

local C = {
	navy = rgb(5, 20, 40),
	navy2 = rgb(10, 25, 50),
	navy3 = rgb(20, 44, 86),
	cyan = rgb(0, 212, 255),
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

local function addPart(parent, name, size, cf, color, material, shape, opts)
	opts = opts or {}
	local p = roblox.Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or MAT.SmoothPlastic
	p.Shape = shape or SHAPE.Block
	p.TopSurface = roblox.Enum.SurfaceType.Smooth
	p.BottomSurface = roblox.Enum.SurfaceType.Smooth
	p.CanCollide = opts.collide == true
	p.CanQuery = opts.query == true
	p.CanTouch = opts.touch == true
	p.CastShadow = opts.shadow == true
	p.Parent = parent
	return p
end

local function flatDisc(x, y, z, height, diameter)
	return roblox.CFrame.new(x, y, z) * roblox.CFrame.Angles(0, 0, math.rad(90))
end

local function makeRing(plot, name, cx, x, z, floorY, radius)
	local existing = find(plot, name)
	if existing then
		existing:Destroy()
	end
	local model = roblox.Instance.new("Model")
	model.Name = name
	local glow = addPart(
		model,
		"RingGlow",
		roblox.Vector3.new(0.08, radius * 2, radius * 2),
		flatDisc(cx + x, floorY + 0.04, z, 0.08, radius * 2),
		C.cyan,
		MAT.Neon,
		SHAPE.Cylinder
	)
	local inner = addPart(
		model,
		"RingInner",
		roblox.Vector3.new(0.08, 2.3, 2.3),
		flatDisc(cx + x, floorY + 0.09, z, 0.08, 2.3),
		C.navy,
		MAT.SmoothPlastic,
		SHAPE.Cylinder
	)
	model.PrimaryPart = glow
	model.Parent = plot
	print("built " .. model:GetFullName() .. " (2 parts)")
	return model, glow, inner
end

-- ===== 1. Scripts and modules =====
local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local ServerStorage = mustFind(game, "ServerStorage")

setSource(ensureModule(ReplicatedStorage, "PlotMachineLogic"), "plotmachines/ReplicatedStorage.PlotMachineLogic.luau")
setSource(mustFind(ReplicatedStorage, "GameConfig"), "plotmachines/ReplicatedStorage.GameConfig.luau")
setSource(mustFind(ServerScriptService, "GameServer"), "plotmachines/ServerScriptService.GameServer.luau")
setSource(mustFind(ServerScriptService, "TreadmillServer"), "plotmachines/ServerScriptService.TreadmillServer.luau")
setSource(mustFind(StarterPlayerScripts, "TreadmillClient"), "plotmachines/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
setSource(mustFind(ServerStorage, "PropManifest"), "../propkit/ServerStorage/PropManifest.lua")

-- ===== 2. Plot front cluster =====
local mapAdditions = mustFind(mustFind(game, "Workspace"), "MapAdditions")
local plotYard = mustFind(mapAdditions, "PlotYard")

local FLOOR_Y = 16.1
local TREADMILL_X = 14.2
local TREADMILL_Z = 674.75
local TREADMILL_YAW = 90
local SPEED_RING_X = 11.85
local HELPER_RING_X = 16.9
local RING_Z = 680.35
local RING_RADIUS = 1.85
local HELPER_X = 16.9
local HELPER_Z = 683.4
local SLAT_Z = { -2.85, -0.95, 0.95, 2.85 }
local REMOVE_PARTS = { TreadmillSeat = true, TreadmillBelt = true, Slat5 = true, Slat6 = true, Slat7 = true, Slat8 = true }

local flippedSlats = 0
for i = 1, 5 do
	local plot = mustFind(plotYard, "Plot" .. i)
	if plot:GetAttribute("PlotMachinesRev") ~= 51 then
		local pad = mustFind(plot, "Pad")
		local cx = pad.CFrame.Position.X
		local treadmill = mustFind(plot, "Treadmill")
		local deck = mustFind(treadmill, "TreadmillDeck")
		local oldOrigin = roblox.CFrame.new(deck.CFrame.Position.X, deck.CFrame.Position.Y - deck.Size.Y / 2, deck.CFrame.Position.Z)
		local newOrigin = roblox.CFrame.new(cx + TREADMILL_X, FLOOR_Y, TREADMILL_Z) * roblox.CFrame.Angles(0, math.rad(TREADMILL_YAW), 0)
		for _, part in ipairs(treadmill:GetChildren()) do
			if part:IsA("BasePart") then
				if REMOVE_PARTS[part.Name] then
					part:Destroy()
				else
					local rel = oldOrigin:ToObjectSpace(part.CFrame)
					if part.Name == "Slat1" or part.Name == "Slat2" or part.Name == "Slat3" or part.Name == "Slat4" then
						local idx = tonumber(string.sub(part.Name, 5, 5))
						part.CFrame = newOrigin * roblox.CFrame.new(rel.Position.X, rel.Position.Y, SLAT_Z[idx])
					else
						part.CFrame = newOrigin * rel
					end
				end
			end
		end
		flippedSlats += 1

		makeRing(plot, "SpeedRing", cx, SPEED_RING_X, RING_Z, FLOOR_Y, RING_RADIUS)
		makeRing(plot, "HelperRing", cx, HELPER_RING_X, RING_Z, FLOOR_Y, RING_RADIUS)

		local oldStation = find(plot, "HelperStation")
		if oldStation then
			oldStation:Destroy()
		end
		local station = roblox.Instance.new("Model")
		station.Name = "HelperStation"
		local base = addPart(
			station,
			"Base",
			roblox.Vector3.new(3.8, 1.0, 1.8),
			roblox.CFrame.new(cx + HELPER_X, 16.6, HELPER_Z),
			C.navy2,
			MAT.SmoothPlastic,
			SHAPE.Block,
			{ collide = true, query = true, touch = true, shadow = true }
		)
		local backPanel = addPart(
			station,
			"BackPanel",
			roblox.Vector3.new(3.2, 2.4, 0.25),
			roblox.CFrame.new(cx + HELPER_X, 18.3, 684.1),
			C.navy3,
			MAT.SmoothPlastic,
			SHAPE.Block,
			{ collide = true, query = true, touch = true, shadow = true }
		)
		station.PrimaryPart = base
		station:SetAttribute("Tier", 0)
		station:SetAttribute("Income", 0)
		station:SetAttribute("HasOwner", false)
		station.Parent = plot
		plot:SetAttribute("PlotMachinesRev", 51)
		print(string.format("plot %d: treadmill moved to (%.2f, %.2f), rings + HelperStation built", i, cx + TREADMILL_X, TREADMILL_Z))
	end
end
print("plots updated: " .. flippedSlats)

if WRITE then
	fs.writeFile(PLACE_PATH, roblox.serializePlace(game))
	print("saved " .. PLACE_PATH)
else
	print("dry run: add --write to save " .. PLACE_PATH)
end
