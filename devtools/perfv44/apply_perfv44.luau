--!strict
-- apply_perfv44.luau: 0.44.0 (Roblox v44) performance guard pass.
-- Run from devtools/: lune run perfv44/apply_perfv44.luau [placePath] [--apply]
-- Dry run by default; --apply writes Place1.rbxl. Safe to run again: a second run changes nothing.
--
-- What it does:
--   1. Writes the 0.44.0 scripts from devtools/perfv44/ into the place:
--        ReplicatedStorage.PerfLogic (new ModuleScript)
--        ReplicatedStorage.AudioController, FeelController, GameConfig (Version 0.44.0)
--        ServerScriptService.ZoneArtServer
--        StarterPlayer.StarterPlayerScripts.AmbientWind, TreadmillClient, HatchClient,
--        SlowModeClient, PerfStartupGuard (new LocalScript)
--        StarterGui.Hud.HudClient (FPS meter in SETTINGS + auto SLOW MODE hint)
--   2. Merges the small decorative ring segments in each zone into half as many parts:
--      pedestal dais rings (16 -> 8), guardian nest rings (16 -> 8), p3 lamp rings (10 -> 5),
--      p5 halo ring (36 -> 18). Each kept segment doubles its tangent length so the ring keeps
--      its radius, colour, material, height and arc coverage. Marks each zone folder with
--      PerfV44RingMerge = true.
--   3. Checks that no other Workspace part moved or changed size, and prints the part cut.
-- Gameplay, economy, layout, gate positions, HUD look, unit/guardian models and R15 rigs
-- are not changed. No paid items.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function ensureScript(parent: any, className: string, name: string): any
	local existing = parent:FindFirstChild(name)
	if existing then
		if not existing:IsA(className) then
			error(tostring(parent:GetFullName()) .. "." .. name .. " is not a " .. className)
		end
		return existing
	end
	if not apply then
		return nil
	end
	local inst = roblox.Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

local changes = 0
local function writeSource(inst: any, path: string)
	local source = fs.readFile(path)
	if inst == nil then
		changes += 1
		print((if apply then "created " else "would create ") .. path)
		return
	end
	if inst.Source == source then
		return
	end
	changes += 1
	print((if apply then "wrote " else "would write ") .. inst:GetFullName() .. " <- " .. path)
	if apply then
		inst.Source = source
	end
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")
local Hud = mustFind(StarterGui, "Hud")
local MovementVfx = mustFind(StarterPlayerScripts, "MovementVfx")
local AmbientWind = mustFind(MovementVfx, "AmbientWind")

-- ===== 1. Scripts =====
local perfLogic = ensureScript(ReplicatedStorage, "ModuleScript", "PerfLogic")
if perfLogic == nil and not apply then
	changes += 1
	print("would create ReplicatedStorage.PerfLogic")
end
writeSource(perfLogic, "perfv44/PerfLogic.luau")
writeSource(mustFind(ReplicatedStorage, "AudioController"), "perfv44/ReplicatedStorage.AudioController.luau")
writeSource(mustFind(ReplicatedStorage, "FeelController"), "perfv44/ReplicatedStorage.FeelController.luau")
writeSource(mustFind(ReplicatedStorage, "GameConfig"), "perfv44/ReplicatedStorage.GameConfig.luau")
writeSource(mustFind(ServerScriptService, "ZoneArtServer"), "perfv44/ServerScriptService.ZoneArtServer.luau")
writeSource(AmbientWind, "perfv44/StarterPlayer.StarterPlayerScripts.AmbientWind.luau")
writeSource(mustFind(StarterPlayerScripts, "TreadmillClient"), "perfv44/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
writeSource(mustFind(StarterPlayerScripts, "HatchClient"), "perfv44/StarterPlayer.StarterPlayerScripts.HatchClient.luau")
writeSource(mustFind(StarterPlayerScripts, "SlowModeClient"), "perfv44/StarterPlayer.StarterPlayerScripts.SlowModeClient.luau")
local guardScript = ensureScript(StarterPlayerScripts, "LocalScript", "PerfStartupGuard")
if guardScript == nil and not apply then
	changes += 1
	print("would create StarterPlayerScripts.PerfStartupGuard")
end
writeSource(guardScript, "perfv44/PerfStartupGuard.luau")
writeSource(mustFind(Hud, "HudClient"), "perfv44/StarterGui.Hud.HudClient.luau")

-- ===== 2. Zone ring merge =====
local Workspace = mustFind(game, "Workspace")
local Zones = mustFind(mustFind(Workspace, "MapAdditions"), "Zones")

local function partKey(inst: any): string
	local cframe = inst.CFrame
	local pos = cframe.Position
	local size = inst.Size
	return string.format("%s|%.2f,%.2f,%.2f|%.2f,%.2f,%.2f", inst.Name, pos.X, pos.Y, pos.Z, size.X, size.Y, size.Z)
end

-- Snapshot every Workspace part so the world check proves nothing else moved or resized.
local beforeParts: { [string]: boolean } = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		beforeParts[partKey(d)] = true
	end
end

local removedTotal = 0
local zoneReport: { { name: string, before: number, after: number, removed: number } } = {}

for _, zoneFolder in ipairs(Zones:GetChildren()) do
	if not zoneFolder:IsA("Folder") or not string.find(zoneFolder.Name, "^ZoneDeco_p%d+$") then
		continue
	end
	local isMerged = zoneFolder:GetAttribute("PerfV44RingMerge") == true
	local parts: { any } = {}
	for _, d in ipairs(zoneFolder:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local beforeCount = #parts
	if not isMerged then
		-- Group ring segments by name without the trailing _N index.
		local groups: { [string]: { any } } = {}
		for _, part in ipairs(parts) do
			local base = string.match(part.Name, "^(.-)_%d+$")
			if base and (string.find(base, "Ring") or string.find(base, "Halo")) then
				local list = groups[base] or {}
				table.insert(list, part)
				groups[base] = list
			end
		end
		for base, list in pairs(groups) do
			local count = #list
			if count >= 8 and count % 2 == 0 then
				-- Order around the ring centre.
				local cx, cz = 0, 0
				for _, part in ipairs(list) do
					local p = part.CFrame.Position
					cx += p.X
					cz += p.Z
				end
				cx /= count
				cz /= count
				table.sort(list, function(a, b)
					local pa, pb = a.CFrame.Position, b.CFrame.Position
					local aa = math.atan2(pa.Z - cz, pa.X - cx)
					local ab = math.atan2(pb.Z - cz, pb.X - cx)
					if aa == ab then
						return a.Name < b.Name
					end
					return aa < ab
				end)
				local keepHalf = {}
				for index = 1, count, 2 do
					table.insert(keepHalf, list[index])
				end
				for _, part in ipairs(keepHalf) do
					local size = part.Size
					if size.X >= size.Z then
						part.Size = roblox.Vector3.new(size.X * 2, size.Y, size.Z)
					else
						part.Size = roblox.Vector3.new(size.X, size.Y, size.Z * 2)
					end
				end
				for index = 2, count, 2 do
					local part = list[index]
					if apply then
						part:Destroy()
					end
					removedTotal += 1
				end
				print(string.format("  %s %s: %d -> %d segments", zoneFolder.Name, base, count, count // 2))
			end
		end
		if apply then
			zoneFolder:SetAttribute("PerfV44RingMerge", true)
		end
		changes += 1
	end
	if apply then
		local after = 0
		for _, d in ipairs(zoneFolder:GetDescendants()) do
			if d:IsA("BasePart") then
				after += 1
			end
		end
		table.insert(zoneReport, { name = zoneFolder.Name, before = beforeCount, after = after, removed = beforeCount - after })
	end
end

if apply then
	-- World check: every surviving original part still exists at the same place and size.
	local afterParts: { [string]: boolean } = {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") then
			afterParts[partKey(d)] = true
		end
	end
	for key in pairs(afterParts) do
		if not beforeParts[key] then
			-- Allowed: a kept ring segment doubled its length.
			local name = string.match(key, "^([^|]+)|")
			if not (name and (string.find(name, "Ring") or string.find(name, "Halo"))) then
				error("Unexpected new or changed Workspace part: " .. key)
			end
		end
	end
	for key in pairs(beforeParts) do
		if not afterParts[key] then
			-- Fine only if removed or resized ring/halo part, or a part under a destroyed ring.
			local base = string.match(key, "^([^|]+)|")
			if not (base and (string.find(base, "Ring") or string.find(base, "Halo"))) then
				-- Check it is a surviving-but-resized ring sibling (our doubled part).
				local found = false
				for _, d in ipairs(Workspace:GetDescendants()) do
					if d:IsA("BasePart") and d.Name == base then
						found = true
						break
					end
				end
				if not found then
					error("Workspace part disappeared: " .. key)
				end
			end
		end
	end
end

print(string.format("ring merge: %d parts removed; %d change(s); %s", removedTotal, changes, if apply then "APPLIED" else "DRY RUN"))
if apply then
	for _, z in ipairs(zoneReport) do
		print(string.format("  %s parts %d -> %d (-%d)", z.name, z.before, z.after, z.removed))
	end
	if changes > 0 then
		fs.writeFile(placePath, roblox.serializePlace(game))
		print("saved " .. placePath)
	else
		print("no changes; place not rewritten")
	end
end
