--!strict
-- apply_deeperchase_v121.luau: 0.121.0 Deeper Chase.
-- Run from devtools/:
--   lune run deeperchasev121/apply_deeperchase_v121.luau [placePath]           dry run (default)
--   lune run deeperchasev121/apply_deeperchase_v121.luau [placePath] --apply   write Place1.rbxl
--
-- Script sources plus the 6 existing buried card marker parts (and their Glow children) only.
-- No parts added or removed. Moves each buried card from Z gateZ - 21 to gateZ - 61, X -175.5 to
-- -195, off the stand-pack lane and clear of the gate, RunWalls and props.
-- Idempotent: a second run reports "no changes".
--   ReplicatedStorage.GameConfig
--   ServerScriptService.GameServer
--   Workspace.MapAdditions.BuriedCards.BuriedCard_p1..p6 + child Glow

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findPath(root: any, path: { string }): any
	local node = root
	for _, name in ipairs(path) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

local targets = {
	{ path = { "ReplicatedStorage", "GameConfig" }, file = "ReplicatedStorage.GameConfig.luau" },
	{ path = { "ServerScriptService", "GameServer" }, file = "ServerScriptService.GameServer.luau" },
}

local changes = 0
for _, target in ipairs(targets) do
	local inst = findPath(game, target.path)
	if not inst then
		error("Missing script " .. table.concat(target.path, "."))
	end
	local src = fs.readFile("deeperchasev121/" .. target.file)
	if inst.Source ~= src then
		changes += 1
		if apply then
			inst.Source = src
			print("wrote script: " .. table.concat(target.path, "."))
		end
	end
end

local buried = findPath(game, { "Workspace", "MapAdditions", "BuriedCards" })
if not buried then
	error("Missing Workspace.MapAdditions.BuriedCards")
end

local NEW_X = -195
local NEW_Z1 = 305
local GATE_Z1 = 366
local WANT_PAST_GATE = 61

local cardCount = 0
local glowCount = 0
local function moveTo(part: any, targetX: number, targetY: number, targetZ: number, label: string)
	local cf = part.CFrame
	local dx = targetX - cf.Position.X
	local dy = targetY - cf.Position.Y
	local dz = targetZ - cf.Position.Z
	if math.abs(dx) < 1e-4 and math.abs(dy) < 1e-4 and math.abs(dz) < 1e-4 then
		return
	end
	changes += 1
	if apply then
		part.CFrame = cf + roblox.Vector3.new(dx, dy, dz)
		print(string.format("moved %s to (%.1f, %.2f, %.1f)", label, targetX, targetY, targetZ))
	end
end

for i = 1, 6 do
	local name = "BuriedCard_p" .. tostring(i)
	local part = buried:FindFirstChild(name)
	if not part or not part:IsA("BasePart") then
		error("Missing buried card part " .. name)
	end
	cardCount += 1
	local targetZ = NEW_Z1 - (GATE_Z1 - (GATE_Z1 - (i - 1) * 200)) + (i - 1) * 200
	-- Zone i gate = GateZ1 - 200 * (i - 1); card Z = gate - 61.
	local gateZ = GATE_Z1 - 200 * (i - 1)
	targetZ = gateZ - WANT_PAST_GATE
	if gateZ - targetZ ~= 61 then
		error("bad target Z for " .. name)
	end
	local cf = part.CFrame
	moveTo(part, NEW_X, cf.Position.Y, targetZ, name)

	local glow = part:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glowCount += 1
		local gcf = glow.CFrame
		moveTo(glow, NEW_X, gcf.Position.Y, targetZ, name .. ".Glow")
	end
end
if cardCount ~= 6 then
	error("Expected 6 buried cards, found " .. tostring(cardCount))
end
if glowCount < 6 then
	error("Expected 6 buried card Glow children, found " .. tostring(glowCount))
end

if changes == 0 then
	print("no changes: scripts and buried cards already match deeperchasev121")
	return
end
if not apply then
	print(string.format("dry run: %d change(s) (%d scripts, %d buried card moves)", changes, #targets, changes - #targets))
	return
end
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("saved %s (%d change(s))", placePath, changes))
