--!strict
-- export_guardian_scene.luau: read-only export for the guardian QC renders.
-- Run from the repo root (or devtools/):
--   lune run devtools/qcguardv81/export_guardian_scene.luau
-- Reads Place1.rbxl (read-only) + QcGuardV81 and writes devtools/qcguardv81/render_scene.json.
-- Writes nothing to Place1.rbxl.

local fs = require("@lune/fs")
local process = require("@lune/process")

local PlaceV81 = require("../perfv81/PlaceV81")
local QcGuardV81 = require("./QcGuardV81")

local args = process.args
local function pick(path: string): string
	if fs.metadata(path) then
		return path
	end
	if fs.metadata("../" .. path) then
		return "../" .. path
	end
	return path
end

local placePath = args[1] or pick("Place1.rbxl")
local outPath = pick("devtools/qcguardv81") .. "/render_scene.json"

local game = PlaceV81.readPlace(placePath)
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions")
if root == nil then
	error("anchor missing: Workspace.MapAdditions")
end

local function partPos(d: any): any?
	local ok, cf = pcall(function()
		return d.CFrame.Position
	end)
	if ok and cf ~= nil then
		return { x = cf.X, y = cf.Y, z = cf.Z }
	end
	return nil
end

-- ===== Place geometry per zone (read-only) =====
local zonesGeo: { any } = {}
for _, zone in ipairs(QcGuardV81.Zones) do
	local deco = root:FindFirstChild("Zones") and root.Zones:FindFirstChild("ZoneDeco_p" .. tostring(zone.zone))
	local walls: { any } = {}
	local rings: { any } = {}
	local spikes: { any } = {}
	local nestDisc: any = nil
	local pedestalDais: any = nil
	if deco ~= nil then
		for _, d in ipairs(deco:GetDescendants()) do
			if d:IsA("BasePart") then
				local pos = partPos(d)
				if pos ~= nil then
					if string.match(d.Name, "^RunWall_%d+$") then
						table.insert(walls, {
							name = d.Name,
							x = pos.x,
							z = pos.z,
							sx = d.Size.X,
							sz = d.Size.Z,
							sy = d.Size.Y,
						})
					elseif string.match(d.Name, "^GuardianNestRing_") then
						table.insert(rings, { x = pos.x, z = pos.z, sx = d.Size.X, sz = d.Size.Z })
					elseif string.match(d.Name, "^GuardianNestSpike%d+$") then
						table.insert(spikes, { x = pos.x, z = pos.z, colour = PlaceV81.hex(d.Color), material = PlaceV81.shortEnum(d.Material) })
					elseif d.Name == "GuardianNestDisc" then
						nestDisc = { x = pos.x, y = pos.y, z = pos.z, sx = d.Size.X, sz = d.Size.Z, colour = PlaceV81.hex(d.Color) }
					elseif d.Name == "PedestalDais" then
						pedestalDais = { x = pos.x, y = pos.y, z = pos.z, sx = d.Size.X, sz = d.Size.Z, colour = PlaceV81.hex(d.Color) }
					end
				end
			end
		end
	end
	local gate = root:FindFirstChild("Gates") and root.Gates:FindFirstChild("ZoneGate_" .. tostring(zone.zone) .. "_" .. zone.manhwa:gsub("%s", "_"))
	local gatePosts: { any } = {}
	if gate ~= nil then
		for _, d in ipairs(gate:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "PostL" or d.Name == "PostR") then
				local pos = partPos(d)
				if pos ~= nil then
					table.insert(gatePosts, { name = d.Name, x = pos.x, z = pos.z, sx = d.Size.X, sz = d.Size.Z })
				end
			end
		end
	end
	table.insert(zonesGeo, {
		zone = zone.zone,
		gid = zone.gid,
		runWalls = walls,
		nestRings = rings,
		nestSpikes = spikes,
		nestDisc = nestDisc,
		pedestalDais = pedestalDais,
		gatePosts = gatePosts,
	})
end

-- ===== Fairness before/after numbers =====
local simRows: { any } = {}
for _, pname in ipairs({ "before", "after" }) do
	local profile = QcGuardV81.Profiles[pname]
	for _, zone in ipairs(QcGuardV81.Zones) do
		for _, pickup in ipairs({ "pedestal", "buried" }) do
			for _, route in ipairs({ "top", "forward" }) do
				local clean = QcGuardV81.simulate(zone.zone, route, "nodash", { profile = profile, pickup = pickup })
				local slow = QcGuardV81.simulate(zone.zone, route, "nodash", { profile = profile, pickup = pickup, reactDelay = 0.5 })
				local latest = QcGuardV81.latestSafeReaction(zone.zone, pickup, route, profile)
				table.insert(simRows, {
					profile = pname,
					gid = zone.gid,
					zone = zone.zone,
					pickup = pickup,
					route = route,
					clean = clean,
					slow = slow,
					latestSafeReaction = latest,
				})
			end
		end
	end
end

-- Traces for the chase diagrams: before (0.5 s read delay, forward), after (0.5 s, forward),
-- after with a dash at 0.5 s away.
local traceRows: { any } = {}
for _, zone in ipairs(QcGuardV81.Zones) do
	for _, pname in ipairs({ "before", "after" }) do
		for _, mode in ipairs({ "nodash", "dash" }) do
			local collect: { any } = {}
			local result = QcGuardV81.simulate(zone.zone, "forward", mode, {
				profile = pname,
				pickup = "pedestal",
				reactDelay = 0.5,
				dashAt = if mode == "dash" then 0.5 else nil,
				collect = collect,
			})
			table.insert(traceRows, {
				gid = zone.gid,
				zone = zone.zone,
				profile = pname,
				mode = mode,
				result = result,
				points = collect,
			})
		end
	end
end

local data = {
	pass = QcGuardV81.PassName,
	generatedBy = "devtools/qcguardv81/export_guardian_scene.luau",
	place = placePath,
	view = { fovDeg = 70, width = 390, height = 844 },
	zones = QcGuardV81.Zones,
	profiles = {
		before = { name = "before", wakeDelay = QcGuardV81.Profiles.before.wakeDelay, speed = QcGuardV81.Profiles.before.speed, catchRadius = QcGuardV81.Profiles.before.catchRadius, chaseSeconds = 0, giveUpDistance = 0, overdriveBonus = 0.15 },
		after = { name = "after", wakeDelay = QcGuardV81.Profiles.after.wakeDelay, speed = QcGuardV81.Profiles.after.speed, catchRadius = QcGuardV81.Profiles.after.catchRadius, chaseSeconds = QcGuardV81.Profiles.after.chaseSeconds, giveUpDistance = QcGuardV81.Profiles.after.giveUpDistance, overdriveBonus = 0.15, safeSpawnRoom = QcGuardV81.Profiles.after.safeSpawnRoom },
	},
	live = QcGuardV81.Live,
	stage2 = QcGuardV81.Stage2,
	zoneGeo = zonesGeo,
	sim = simRows,
	traces = traceRows,
	pixels = (function()
		local out: { any } = {}
		for _, zone in ipairs(QcGuardV81.Zones) do
			out[zone.gid] = {
				at20 = QcGuardV81.pixelHeight(zone.heightStuds, 20),
				at60 = QcGuardV81.pixelHeight(zone.heightStuds, 60),
				pxPerStudAt20 = QcGuardV81.pixelPerStud(20),
				pxPerStudAt60 = QcGuardV81.pixelPerStud(60),
			}
		end
		return out
	end)(),
}

fs.writeFile(outPath, string.format("%s\n", require("@lune/serde").encode("json", data, true)))
print(string.format("EXPORT OK: %s (%d zones, %d sim rows, %d traces)", outPath, #zonesGeo, #simRows, #traceRows))
process.exit(0)
