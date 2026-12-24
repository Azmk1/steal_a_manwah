--!strict
-- PerfStartupGuard: 0.44.0 startup self-check.
-- Checks the GUI objects, map folders and remotes the active scripts need. A missing object
-- logs one warning and is skipped; this script never errors. Nothing here runs per frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PerfLogic = require(ReplicatedStorage:WaitForChild("PerfLogic"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local mapAdditions = Workspace:FindFirstChild("MapAdditions")

local missing: { string } = {}

local function log(message: string)
	table.insert(missing, message)
	if warn ~= nil then
		warn(message)
	end
end

local function guard(parent: Instance?, name: string, className: string?): Instance?
	if parent == nil then
		log("[StartupGuard] missing parent for " .. name .. ", skipped")
		return nil
	end
	return PerfLogic.guardChild(parent, name, className, log)
end

-- GUI objects (the four ScreenGuis the active client scripts use).
local guiChecks = {
	{ parent = playerGui, name = "Hud", class = "ScreenGui" },
	{ parent = playerGui, name = "HatchGui", class = "ScreenGui" },
	{ parent = playerGui, name = "MovementGui", class = "ScreenGui" },
	{ parent = playerGui, name = "TreadmillGui", class = "ScreenGui" },
}
for _, check in ipairs(guiChecks) do
	local gui = guard(check.parent, check.name, check.class)
	if gui then
		local client = PerfLogic.guardChild(gui, "HudClient", nil, log)
		local _ = client
	end
end

-- Map folders the active client and server scripts read.
local mapChecks = { "ZoneArt", "ZoneDetail", "BuriedCards", "Hatches", "Units", "PlotYard", "Gates" }
for _, name in ipairs(mapChecks) do
	guard(mapAdditions, name, "Folder")
end

-- Remotes folder and the remotes used by HUD and zone loading.
local remotes = guard(ReplicatedStorage, "Remotes", "Folder")
if remotes then
	for _, name in ipairs({ "GetState", "StateChanged", "SetSlowMode", "AudioCue" }) do
		guard(remotes, name, nil)
	end
end

-- Models and catalogs referenced by the performance pass.
guard(ReplicatedStorage, "PerfLogic", "ModuleScript")
guard(ReplicatedStorage, "ZoneArtCatalog", "ModuleScript")
guard(ReplicatedStorage, "ZoneDetailCatalog", "ModuleScript")
guard(ReplicatedStorage, "SlowModeLogic", "ModuleScript")

if #missing > 0 then
	if warn ~= nil then
		warn(string.format("[StartupGuard] %d missing object(s) skipped", #missing))
	end
end
