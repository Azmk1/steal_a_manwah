--!strict
-- HatchPadClient: paints the local plot hatch pad in the shared three-state look (idle, ready,
-- hatching) from PackCarryV81.Pad. It recolours only the saved HatchPadCore and HatchPadRing_N
-- parts (plot palette navy / cyan / blue, never the zone accents) and creates no parts.
-- Applied to StarterPlayer.StarterPlayerScripts as a LocalScript by apply_qcpickupv81.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PackCarry = require(ReplicatedStorage:WaitForChild("PackCarryV81"))

local player = Players.LocalPlayer
local plotYard = Workspace:WaitForChild("MapAdditions"):WaitForChild("PlotYard")

local padParts: { BasePart } = {}
local cachedPlot = -1
local cachedState: string? = nil

local function collectPad(plotIndex: number)
	if cachedPlot == plotIndex and #padParts > 0 and padParts[1].Parent ~= nil then
		return
	end
	table.clear(padParts)
	cachedPlot = plotIndex
	local model = plotYard:FindFirstChild("Plot" .. tostring(plotIndex))
	if model == nil then
		return
	end
	local core = model:FindFirstChild("HatchPadCore")
	if core ~= nil and core:IsA("BasePart") then
		table.insert(padParts, core)
	end
	for i = 1, 16 do
		local ring = model:FindFirstChild("HatchPadRing_" .. tostring(i))
		if ring ~= nil and ring:IsA("BasePart") then
			table.insert(padParts, ring)
		end
	end
end

local function applyLook(state: string)
	if #padParts == 0 then
		return
	end
	local look = PackCarry.padLook(state)
	for i, part in ipairs(padParts) do
		local rgb = if i == 1 then look.coreRgb else look.ringRgb
		local transparency = if i == 1 then look.coreTransparency else look.ringTransparency
		part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		part.Transparency = transparency
	end
end

task.spawn(function()
	while true do
		local plotIndex = player:GetAttribute("PlotIndex")
		if type(plotIndex) == "number" and plotIndex > 0 then
			collectPad(plotIndex)
			local raw = player:GetAttribute(PackCarry.Pad.attribute)
			local state = if type(raw) == "string" then raw else "idle"
			if state ~= cachedState then
				cachedState = state
				applyLook(state)
			end
		end
		task.wait(0.2)
	end
end)
