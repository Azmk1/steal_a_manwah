-- apply_movement.luau: writes the movement system into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run apply_movement.luau
-- It is safe to run again: it replaces its own scripts and GUI, and patches GameServer once.
--
-- Inserts:
--   ReplicatedStorage.MovementMath              (ModuleScript)
--   StarterPlayer.StarterPlayerScripts.MovementClient (LocalScript)
--   ServerScriptService.MovementGuard           (Script)
--   StarterGui.MovementGui                      (ScreenGui: SPRINT, SLIDE, DODGE buttons)
-- Patches ServerScriptService.GameServer:
--   requires MovementMath, publishes BaseWalkSpeed, blocks the guardian catch during dodge i-frames.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local srcDir = process.args[2] or "movement"

local game = roblox.deserializePlace(fs.readFile(placePath))

local function findChild(parent, name)
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			return child
		end
	end
	return nil
end

local function mustFind(parent, name)
	local child = findChild(parent, name)
	if not child then
		error("Missing " .. parent:GetFullName() .. "." .. name)
	end
	return child
end

local ReplicatedStorage = mustFind(game, "ReplicatedStorage")
local ServerScriptService = mustFind(game, "ServerScriptService")
local StarterPlayer = mustFind(game, "StarterPlayer")
local StarterPlayerScripts = mustFind(StarterPlayer, "StarterPlayerScripts")
local StarterGui = mustFind(game, "StarterGui")

local function replaceScript(parent, name, className, source)
	local old = parent:FindFirstChild(name)
	if old and not old:IsA(className) then
		error(parent:GetFullName() .. "." .. name .. " exists but is a " .. old.ClassName)
	end
	local inst = old or roblox.Instance.new(className)
	inst.Name = name
	inst.Source = source
	inst.Parent = parent
	return inst
end

local function readSource(name)
	return fs.readFile(srcDir .. "/" .. name)
end

-- ===== 1. MovementMath =====
replaceScript(ReplicatedStorage, "MovementMath", "ModuleScript", readSource("MovementMath.luau"))
print("applied ReplicatedStorage.MovementMath")

-- ===== 2. MovementClient =====
replaceScript(StarterPlayerScripts, "MovementClient", "LocalScript", readSource("MovementClient.luau"))
print("applied StarterPlayer.StarterPlayerScripts.MovementClient")

-- ===== 3. MovementGuard =====
replaceScript(ServerScriptService, "MovementGuard", "Script", readSource("MovementGuard.luau"))
print("applied ServerScriptService.MovementGuard")

-- ===== 4. MovementGui (touch only: SPRINT, SLIDE, DODGE; no JUMP button) =====
local oldGui = StarterGui:FindFirstChild("MovementGui")
if oldGui then
	oldGui:Destroy()
end

local gui = roblox.Instance.new("ScreenGui")
gui.Name = "MovementGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
gui.Enabled = false -- MovementClient turns it on for touch devices only
gui.Parent = StarterGui

local function makeButton(name, text, offsetX, color)
	local button = roblox.Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = roblox.Vector2.new(1, 1)
	button.Position = roblox.UDim2.new(1, offsetX, 1, -170)
	button.Size = roblox.UDim2.fromOffset(86, 86)
	button.BackgroundColor3 = color
	button.BackgroundTransparency = 0.1
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = roblox.Color3.fromRGB(255, 255, 255)
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Active = true
	button.Parent = gui
	local corner = roblox.Instance.new("UICorner")
	corner.CornerRadius = roblox.UDim.new(1, 0)
	corner.Parent = button
	return button
end

makeButton("DodgeButton", "DODGE", -310, roblox.Color3.fromRGB(28, 32, 46))
makeButton("SlideButton", "SLIDE", -215, roblox.Color3.fromRGB(28, 32, 46))
makeButton("SprintButton", "SPRINT", -120, roblox.Color3.fromRGB(28, 32, 46))
print("applied StarterGui.MovementGui (SPRINT, SLIDE, DODGE)")

-- ===== 5. Patch GameServer =====
local gameServer = mustFind(ServerScriptService, "GameServer")
local serverSource = gameServer.Source

local function replaceOnce(src, old, new, label)
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("GameServer: could not find " .. label)
	end
	return string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
end

if string.find(serverSource, "MovementMath", 1, true) then
	print("GameServer already patched for movement")
else
	local requireOld = 'local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))\n'
	local requireNew = requireOld
		.. 'local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))\n'
	serverSource = replaceOnce(serverSource, requireOld, requireNew, "the GameLogic require line")

	local speedOld = '\thum.WalkSpeed = speed\nend\n'
	local speedNew = '\tplayer:SetAttribute("BaseWalkSpeed", speed)\n\thum.WalkSpeed = speed\nend\n'
	serverSource = replaceOnce(serverSource, speedOld, speedNew, "updateWalkSpeed")

	local catchOld = "\t\t\t\t\tlocal dx = targetPos.X - newPos.X\n"
		.. "\t\t\t\t\tlocal dz = targetPos.Z - newPos.Z\n"
		.. "\t\t\t\t\tif math.sqrt(dx * dx + dz * dz) <= GameConfig.GuardianCatchRadius then\n"
		.. "\t\t\t\t\t\tguardianCatch(g, p)\n"
		.. "\t\t\t\t\tend\n"
	local catchNew = "\t\t\t\t\tlocal dx = targetPos.X - newPos.X\n"
		.. "\t\t\t\t\tlocal dz = targetPos.Z - newPos.Z\n"
		.. "\t\t\t\t\tlocal catchDistance = math.sqrt(dx * dx + dz * dz)\n"
		.. '\t\t\t\t\tlocal invulnerable = MovementMath.isDodgeInvulnerable(p:GetAttribute("DodgeIFrameStart"), now)\n'
		.. "\t\t\t\t\tif MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable) then\n"
		.. "\t\t\t\t\t\tguardianCatch(g, p)\n"
		.. "\t\t\t\t\tend\n"
	serverSource = replaceOnce(serverSource, catchOld, catchNew, "the guardian catch check")

	gameServer.Source = serverSource
	print("patched ServerScriptService.GameServer (BaseWalkSpeed + dodge i-frames)")
end

-- ===== 6. Save =====
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
