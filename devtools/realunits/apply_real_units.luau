-- apply_real_units.luau: puts the 55 real character unit models into Place1.rbxl (headless, no Studio).
-- Run from devtools/: lune run realunits/apply_real_units.luau [placePath] [unitDir] [srcDir]
-- Safe to run again: it replaces ServerStorage.UnitManifest + every ServerStorage.Unit_<id>,
-- ReplicatedStorage.UnitCatalog, ServerScriptService.HatchServer and the HudClient preview lookup.
--
-- Inserts:
--   ServerStorage.UnitManifest + 55 ServerStorage.Unit_<modelAssetId> (ModuleScripts from blender/ServerStorage)
--     (the old placeholder Unit_97788675523379 is removed; the part-built stand-in is the fallback)
--   ReplicatedStorage.UnitCatalog (ModuleScript, pure card id -> model id / clip helpers)
-- Patches ServerScriptService.HatchServer (lazy cached module load, fallback, per-card previews)
-- Patches StarterGui.Hud.HudClient (UNITS panel ViewportFrame picks each card's own preview model)

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local unitDir = process.args[2] or "../blender/ServerStorage"
local srcDir = process.args[3] or "realunits"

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
local ServerStorage = mustFind(game, "ServerStorage")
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

local function replaceOnce(src, old, new, label)
	local startIndex, endIndex = string.find(src, old, 1, true)
	if not startIndex then
		error("patch: could not find " .. label)
	end
	return string.sub(src, 1, startIndex - 1) .. new .. string.sub(src, endIndex + 1)
end

-- ===== 1. ServerStorage: UnitManifest + 55 Unit_<modelAssetId> ModuleScripts =====
local files = {}
for _, entry in ipairs(fs.readDir(unitDir)) do
	if string.sub(entry, -4) == ".lua" then
		table.insert(files, entry)
	end
end
table.sort(files)
local unitCount = 0
for _, entry in ipairs(files) do
	local scriptName = string.sub(entry, 1, -5)
	if scriptName == "UnitManifest" or string.match(scriptName, "^Unit_%d+$") then
		unitCount += 1
	else
		error("Unexpected file in " .. unitDir .. ": " .. entry)
	end
end
if unitCount < 56 then
	error("Expected at least 56 unit files (UnitManifest + 55 units, plus the R15 set when applied) in " .. unitDir .. ", found " .. unitCount)
end

local removed = 0
for _, child in ipairs(ServerStorage:GetChildren()) do
	if child.Name == "UnitManifest" or string.match(child.Name, "^Unit_%d+$") then
		child:Destroy()
		removed += 1
	end
end

local unitsInserted = 0
local manifestInserted = false
for _, entry in ipairs(files) do
	local scriptName = string.sub(entry, 1, -5)
	local inst = roblox.Instance.new("ModuleScript")
	inst.Name = scriptName
	inst.Source = fs.readFile(unitDir .. "/" .. entry)
	inst.Parent = ServerStorage
	if scriptName == "UnitManifest" then
		manifestInserted = true
	else
		unitsInserted += 1
	end
end
if not manifestInserted or unitsInserted < 55 then
	error("Insert failed: manifest=" .. tostring(manifestInserted) .. " units=" .. unitsInserted)
end
print(string.format("inserted ServerStorage.UnitManifest + %d Unit_<modelAssetId> ModuleScripts (removed %d old)", unitsInserted, removed))

-- Runtime-only preview folder: start clean if an old copy was ever saved into the place.
local oldPreviews = ReplicatedStorage:FindFirstChild("UnitPreviews")
if oldPreviews then
	oldPreviews:Destroy()
	print("removed old ReplicatedStorage.UnitPreviews")
end

-- ===== 2. ReplicatedStorage.UnitCatalog =====
replaceScript(ReplicatedStorage, "UnitCatalog", "ModuleScript", fs.readFile(srcDir .. "/UnitCatalog.luau"))
print("applied ReplicatedStorage.UnitCatalog")

-- ===== 3. ServerScriptService.HatchServer =====
replaceScript(ServerScriptService, "HatchServer", "ModuleScript", fs.readFile(srcDir .. "/HatchServer.luau"))
print("applied ServerScriptService.HatchServer (real unit manifest modules, lazy cache, per-card previews)")

-- ===== 4. Patch StarterGui.Hud.HudClient (per-card preview lookup) =====
local hudGui = mustFind(StarterGui, "Hud")
local hudClient = mustFind(hudGui, "HudClient")
local hcSrc = hudClient.Source
local hudChanged = false
if not string.find(hcSrc, "WaitForChild(\"UnitPreviews\"", 1, true) then
	hcSrc = replaceOnce(
		hcSrc,
		"local unitPreviewFolder = ReplicatedStorage:FindFirstChild(\"UnitPreviews\")\n",
		"local unitPreviewFolder = ReplicatedStorage:FindFirstChild(\"UnitPreviews\") or ReplicatedStorage:WaitForChild(\"UnitPreviews\", 5)\n",
		"HudClient UnitPreviews folder wait"
	)
	hudChanged = true
end
if string.find(hcSrc, "local function unitTemplate(cardId)", 1, true) then
	print("HudClient already uses per-card unit previews")
else
	hcSrc = replaceOnce(
		hcSrc,
		[=[
local function unitTemplate()
	if unitPreviewFolder then
		for _, c in ipairs(unitPreviewFolder:GetChildren()) do
			if c:IsA("Model") then
				return c
			end
		end
	end
	return nil
end
]=],
		[=[
-- The server publishes one template per card (attribute CardId) the first time that card is needed.
local function unitTemplate(cardId)
	if unitPreviewFolder and cardId then
		for _, c in ipairs(unitPreviewFolder:GetChildren()) do
			if c:IsA("Model") and c:GetAttribute("CardId") == cardId then
				return c
			end
		end
	end
	return nil
end
]=],
		"HudClient unitTemplate"
	)
	hcSrc = replaceOnce(
		hcSrc,
		"local template = unitTemplate()\n",
		"local template = unitTemplate(unit.cardId)\n",
		"HudClient unitTemplate call"
	)
	hcSrc = replaceOnce(
		hcSrc,
		[=[
		if spin.model and spin.model.Parent then
			spin.angle = (spin.angle + dt * 38) % 360
			spin.model:PivotTo(CFrame.new(spin.center) * CFrame.Angles(0, math.rad(spin.angle), 0))
		end
	end
end)
local panelSigNow = nil
]=],
		[=[
		if spin.model and spin.model.Parent then
			spin.angle = (spin.angle + dt * 38) % 360
			spin.model:PivotTo(CFrame.new(spin.center) * CFrame.Angles(0, math.rad(spin.angle), 0))
		end
	end
end)
if unitPreviewFolder then
	unitPreviewFolder.ChildAdded:Connect(function(child)
		if child:IsA("Model") and overlay.Visible and panelKind == "units" and unitsView.Visible then
			renderUnitsPanel(state)
		end
	end)
end
local panelSigNow = nil
]=],
		"HudClient UnitPreviews ChildAdded"
	)
	hudChanged = true
	print("patched StarterGui.Hud.HudClient (UNITS panel shows each card's own unit model)")
end
if hudChanged then
	hudClient.Source = hcSrc
end

-- ===== 5. Save =====
fs.writeFile(placePath, roblox.serializePlace(game))
print("saved " .. placePath)
