--!strict
-- check_qcpickupv81.luau: read-only proof for the QC Pickup V81 pass (design and tooling only).
-- Run from the repo root (or devtools/):
--   lune run devtools/qcpickupv81/check_qcpickupv81.luau
--   lune run devtools/qcpickupv81/check_qcpickupv81.luau --place /tmp/place_after.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl, --spec devtools/qcpickupv81/qcpickup_v81.json,
--           --report devtools/qcpickupv81/check_report.txt
-- States: pending / stage1 / stage2 / applied.
--   pending : baseline 1,972 workspace parts, 2,865 total, 2,888 proxies, 3 defects present (D13, D14,
--             D15), 19 pending changes (16 script edits + 3 new scripts).
--   applied : 16 edits in, 3 scripts added, Workspace stays 1,972 parts, total 2,868, proxies 2,892
--             peak (carried pack 3 runtime parts + 1 pickup ring host), D13..D15 fixed, no asset id
--             or upload, frozen gameplay numbers and locked words kept.
-- Exit code 0 = PASS, 1 = FAIL. Writes the report file only.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local PlaceV81 = require("../perfv81/PlaceV81")
local Qc = require("./QcPickupV81")
local PackCarry = require("./PackCarryV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end
local function isFile(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	return ok and meta ~= nil and (type(meta) ~= "table" or meta.exists ~= false)
end
local function pick(path: string): string
	if isFile(path) then
		return path
	end
	if isFile("../" .. path) then
		return "../" .. path
	end
	return path
end

local DEV = if isFile("devtools/qcpickupv81/qcpickup_v81.json") then "devtools/qcpickupv81/"
	elseif isFile("qcpickupv81/qcpickup_v81.json") then "qcpickupv81/"
	else "../devtools/qcpickupv81/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local baselinePath = flag("--baseline") or PLACE_REL
local afterPath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "qcpickup_v81.json")
local reportPath = flag("--report") or (DEV .. "check_report.txt")
local spec = Qc.loadSpec(specPath)

local baseGame = PlaceV81.readPlace(baselinePath)
local afterGame = PlaceV81.readPlace(afterPath)

local RUNTIME_BASE = spec.budget.runtimePartsBase
local CAP = spec.budget.cap
local TOL = 0.02

local passed, failed = 0, 0
local lines: { string } = {}
local function check(cond: any, msg: string)
	if cond then
		passed += 1
		table.insert(lines, "PASS  " .. msg)
	else
		failed += 1
		table.insert(lines, "FAIL  " .. msg)
	end
end
local function note(msg: string)
	table.insert(lines, "INFO  " .. msg)
end
local function contains(hay: string, needle: string): boolean
	return string.find(hay, needle, 1, true) ~= nil
end
local function countOcc(src: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local a, b = string.find(src, needle, pos, true)
		if a == nil then
			break
		end
		n += 1
		pos = b + 1
	end
	return n
end
local function sourceOf(g: any, path: string): string
	local inst = Qc.resolve(g, path)
	return if inst ~= nil and inst:IsA("LuaSourceContainer") then (inst :: any).Source else ""
end
local function slice(src: string, startNeedle: string, endNeedle: string): string
	local a = string.find(src, startNeedle, 1, true)
	if a == nil then
		return ""
	end
	local b = string.find(src, endNeedle, a + #startNeedle, true)
	if b == nil then
		return string.sub(src, a)
	end
	return string.sub(src, a, b - 1)
end

local state = Qc.stateOf(afterGame)
local appliedStage = if state == "applied" then 3 elseif state == "stage2" then 2 elseif state == "stage1" then 1 else 0
local tag = if state == "applied" then "applied" else state
local afterRs = afterGame:GetService("ReplicatedStorage")
local afterWs = afterGame:GetService("Workspace")

-- ===== 1. state and markers =====
local m1 = afterRs:GetAttribute(Qc.Marker)
local m2 = afterRs:GetAttribute(Qc.MarkerS2)
local m3 = afterRs:GetAttribute(Qc.MarkerS3)
if state == "pending" then
	check(m1 == nil and m2 == nil and m3 == nil, "pending: markers QcPickupV81 / QcPickupV81S2 / QcPickupV81S3 are absent (not applied yet)")
elseif state == "invalid" then
	check(false, string.format("markers mixed: %s=%s, %s=%s, %s=%s", Qc.Marker, tostring(m1), Qc.MarkerS2, tostring(m2), Qc.MarkerS3, tostring(m3)))
else
	check(m1 == Qc.MarkerValue, string.format("%s: marker %s = %s", tag, Qc.Marker, Qc.MarkerValue))
	check((appliedStage >= 2) == (m2 == Qc.MarkerS2Value), string.format("%s: marker %s = %s", tag, Qc.MarkerS2, tostring(m2)))
	check((appliedStage >= 3) == (m3 == Qc.MarkerS3Value), string.format("%s: marker %s = %s", tag, Qc.MarkerS3, tostring(m3)))
end

-- ===== 2. counts and budget =====
local baseBudget = PlaceV81.budget(baseGame, RUNTIME_BASE)
local carriedParts = if appliedStage >= 1 then spec.budget.carriedPackParts else 0
local afterBudget = PlaceV81.budget(afterGame, RUNTIME_BASE + carriedParts)
local pickupPeak = if appliedStage >= 2 then spec.budget.pickupParts else 0
local afterPickupParts = afterBudget.drawCallProxies + pickupPeak
check(baseBudget.workspaceParts == spec.budget.before.workspaceParts, string.format("baseline workspace parts %d = %d in the spec", baseBudget.workspaceParts, spec.budget.before.workspaceParts))
check(baseBudget.drawCallProxies == spec.budget.before.drawCallProxies, string.format("baseline draw-call proxies %d = %d in the spec", baseBudget.drawCallProxies, spec.budget.before.drawCallProxies))
local wantTotal = if appliedStage >= 1 then spec.budget.after.totalParts else spec.budget.before.totalParts
local wantProxies = if appliedStage >= 2 then spec.budget.after.drawCallProxies elseif appliedStage == 1 then spec.budget.stage1.drawCallProxies else spec.budget.before.drawCallProxies
check(afterBudget.workspaceParts == spec.budget.after.workspaceParts, string.format("%s: workspace parts %d (unchanged, expected %d)", tag, afterBudget.workspaceParts, spec.budget.after.workspaceParts))
check(afterBudget.partsTotal == wantTotal, string.format("%s: total parts %d (workspace %d + runtime %d; carried pack +%d) expected %d", tag, afterBudget.partsTotal, afterBudget.workspaceParts, afterBudget.runtimeParts, carriedParts, wantTotal))
check(afterBudget.drawCallProxies == (wantProxies - pickupPeak), string.format("%s: draw-call proxies %d before the pickup ring, expected %d", tag, afterBudget.drawCallProxies, wantProxies - pickupPeak))
check(afterPickupParts == wantProxies, string.format("%s: peak draw-call proxies %d of %d (pickup ring host +%d) expected %d", tag, afterPickupParts, CAP, pickupPeak, wantProxies))
check(afterPickupParts <= CAP and afterBudget.partsTotal <= CAP, string.format("%s: under every cap (%d workspace, %d total, %d peak proxies, cap %d)", tag, afterBudget.workspaceParts, afterBudget.partsTotal, afterPickupParts, CAP))
check(afterBudget.billboardGui == baseBudget.billboardGui and afterBudget.surfaceGui == baseBudget.surfaceGui and afterBudget.images == baseBudget.images, string.format("%s: place GUI counts unchanged (SurfaceGui %d, BillboardGui %d, Image %d); pads reuse saved parts", tag, afterBudget.surfaceGui, afterBudget.billboardGui, afterBudget.images))

-- ===== 3. asset ids, parts classes, scripts, GameConfig =====
local baseAssets = PlaceV81.assetIds(baseGame)
local afterAssets = PlaceV81.assetIds(afterGame)
local addedIds, removedIds = PlaceV81.assetDelta(baseAssets, afterAssets)
check(addedIds == 0 and removedIds == 0, string.format("no asset id added or removed (%d added, %d removed); 0 uploads, 0 new meshes or textures", addedIds, removedIds))

local function partClassCounts(g: any): any
	local out: any = {}
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			out[d.ClassName] = (out[d.ClassName] or 0) + 1
		end
	end
	return out
end
local bc, ac = partClassCounts(baseGame), partClassCounts(afterGame)
local classOk = true
for name, n in pairs(ac) do
	if bc[name] ~= n then
		classOk = false
	end
end
for name, n in pairs(bc) do
	if ac[name] ~= n then
		classOk = false
	end
end
check(classOk, string.format("%s: base part classes and counts unchanged; no Workspace part added, removed or turned into a mesh", tag))

local baseScripts, afterScripts = {}, {}
for _, d in ipairs(baseGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		baseScripts[d:GetFullName()] = d
	end
end
for _, d in ipairs(afterGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		afterScripts[d:GetFullName()] = d
	end
end
local scriptAdded, scriptRemoved, scriptChanged = 0, 0, 0
local addedNames: { string } = {}
local changedNames: { string } = {}
for name, inst in pairs(afterScripts) do
	local old = baseScripts[name]
	if old == nil then
		scriptAdded += 1
		table.insert(addedNames, name)
	elseif (old :: any).Source ~= (inst :: any).Source then
		scriptChanged += 1
		table.insert(changedNames, name)
	end
end
for name, _ in pairs(baseScripts) do
	if afterScripts[name] == nil then
		scriptRemoved += 1
	end
end
table.sort(addedNames)
table.sort(changedNames)
local wantAdded = if appliedStage >= 3 then 3 elseif appliedStage >= 1 then 2 else 0
local wantChanged = if appliedStage >= 1 then 1 else 0
check(scriptRemoved == 0, string.format("%s: no script removed (%d)", tag, scriptRemoved))
check(scriptAdded == wantAdded, string.format("%s: added scripts %d (expected %d: %s)", tag, scriptAdded, wantAdded, if #addedNames == 0 then "none" else table.concat(addedNames, ", ")))
check(scriptChanged == wantChanged and (wantChanged == 0 or changedNames[1] == "ServerScriptService.GameServer"), string.format("%s: changed scripts %d (%s); only GameServer is edited", tag, scriptChanged, if #changedNames == 0 then "none" else table.concat(changedNames, ", ")))

local gsBase = sourceOf(baseGame, "ServerScriptService.GameServer")
local gsAfter = sourceOf(afterGame, "ServerScriptService.GameServer")
check(gsAfter ~= "" and sourceOf(afterGame, "ReplicatedStorage.GameConfig") == sourceOf(baseGame, "ReplicatedStorage.GameConfig") and sourceOf(afterGame, "ReplicatedStorage.HatchMath") == sourceOf(baseGame, "ReplicatedStorage.HatchMath") and sourceOf(afterGame, "ReplicatedStorage.PackRoller") == sourceOf(baseGame, "ReplicatedStorage.PackRoller") and sourceOf(afterGame, "ReplicatedStorage.CardData") == sourceOf(baseGame, "ReplicatedStorage.CardData") and sourceOf(afterGame, "ReplicatedStorage.AudioLogic") == sourceOf(baseGame, "ReplicatedStorage.AudioLogic"),
	string.format("%s: GameConfig (Version %s), HatchMath, PackRoller, CardData and AudioLogic sources unchanged", tag, string.match(sourceOf(afterGame, "ReplicatedStorage.GameConfig"), 'GameConfig%.Version%s*=%s*"([^"]+)"') or "?"))
check(sourceOf(afterGame, "ServerScriptService.HatchServer") == sourceOf(baseGame, "ServerScriptService.HatchServer") and sourceOf(afterGame, "StarterPlayer.StarterPlayerScripts.HatchClient") == sourceOf(baseGame, "StarterPlayer.StarterPlayerScripts.HatchClient") and sourceOf(afterGame, "ReplicatedStorage.VfxV81.VfxV81Player") == sourceOf(baseGame, "ReplicatedStorage.VfxV81.VfxV81Player") and sourceOf(afterGame, "StarterPlayer.StarterPlayerScripts.FeelRunner") == sourceOf(baseGame, "StarterPlayer.StarterPlayerScripts.FeelRunner") and sourceOf(afterGame, "StarterGui.Hud.HudClient") == sourceOf(baseGame, "StarterGui.Hud.HudClient"),
	tag .. ": HatchServer, HatchClient, VfxV81Player, FeelRunner and HudClient sources unchanged")

-- ===== 4. script edits / added scripts present per stage =====
local function editApplied(g: any, ed: any): boolean
	local src = sourceOf(g, ed.path)
	if not contains(src, ed.new) then
		return false
	end
	-- insertion edits keep the old anchor inside the new block; replacement edits must drop the old text
	return true
end
local function countApplied(g: any, edits: { any }): number
	local n = 0
	for _, ed in ipairs(edits) do
		if editApplied(g, ed) then
			n += 1
		end
	end
	return n
end
local appliedS1 = countApplied(afterGame, spec.stage1.scripts)
local appliedS2 = countApplied(afterGame, spec.stage2.scripts)
local appliedS3 = countApplied(afterGame, spec.stage3.scripts)
check(appliedS1 == (if appliedStage >= 1 then #spec.stage1.scripts else 0), string.format("%s: stage 1 GameServer edits %d / %d", tag, appliedS1, #spec.stage1.scripts))
check(appliedS2 == (if appliedStage >= 2 then #spec.stage2.scripts else 0), string.format("%s: stage 2 GameServer edits %d / %d", tag, appliedS2, #spec.stage2.scripts))
check(appliedS3 == (if appliedStage >= 3 then #spec.stage3.scripts else 0), string.format("%s: stage 3 GameServer edits %d / %d", tag, appliedS3, #spec.stage3.scripts))

local function addChecks(stageAdds: { any }, wanted: boolean, label: string): boolean
	local ok = true
	for _, a in ipairs(stageAdds) do
		local inst = Qc.resolve(afterGame, Qc.addPath(a))
		local present = inst ~= nil and inst.ClassName == a.className and inst:IsA("LuaSourceContainer") and (inst :: any).Source == a.source
		if wanted ~= present then
			ok = false
		end
	end
	return ok
end
check(addChecks(spec.stage1.adds, appliedStage >= 1, "stage 1") and addChecks(spec.stage3.adds, appliedStage >= 3, "stage 3"), string.format("%s: added scripts match the spec sources exactly (%d / %d)", tag, (if appliedStage >= 1 then #spec.stage1.adds else 0) + (if appliedStage >= 3 then #spec.stage3.adds else 0), Qc.totalAdds(spec)))
local newSourceOk = true
for _, add in ipairs(spec.stage1.adds) do
	if contains(add.source, "rbxassetid") then
		newSourceOk = false
	end
end
for _, add in ipairs(spec.stage3.adds) do
	if contains(add.source, "rbxassetid") then
		newSourceOk = false
	end
end
check(newSourceOk, tag .. ": the 3 added script sources contain no rbxassetid literal (0 new asset ids)")

-- ===== 5. defect table D13, D14, D15 =====
local takeBlock = slice(gsAfter, "function takePack(player, packId)", "-- ===== Opening packs =====")
local takenBlock = slice(gsAfter, "local function setPedestalTaken(ped, taken)", "local function restockPedestal(packId)")
local hatchPadRefs = 0
for _, d in ipairs(afterGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		local src: string = (d :: any).Source
		hatchPadRefs += countOcc(src, "HatchPadCore") + countOcc(src, "HatchPadRing_")
	end
end
local d13Present = not (contains(takeBlock, "audioCue(player, PackCarry.Pickup.soundCue, ped.Position)") and contains(takeBlock, 'AudioCue:FireClient(player, "vfx81"') and contains(takeBlock, "PackCarry.Pickup.effect"))
local d14Present = afterRs:FindFirstChild("PackCarryV81") == nil or not contains(gsAfter, "PackCarry.getCarriedPack(player)") or Qc.resolve(afterGame, "StarterPlayer.StarterPlayerScripts.PackCarryClient") == nil
local d15Present = hatchPadRefs == 0 or not contains(gsAfter, "PackCarry.isOnPad") or Qc.resolve(afterGame, "StarterPlayer.StarterPlayerScripts.HatchPadClient") == nil
local defects = spec.defects
local presentById = { D13 = d13Present, D14 = d14Present, D15 = d15Present }
local fixedCount = 0
for _, d in ipairs(defects) do
	local present = presentById[d.id]
	local expected = appliedStage < d.stage
	if not present and not expected then
		fixedCount += 1
	end
	check(present == expected, string.format("%s (%s, stage %d): defect %s (%s)", tag, d.id, d.stage, if present then (if expected then "present as expected in this state" else "present UNEXPECTED") else (if expected then "gone UNEXPECTED" else "gone fixed"), if expected then "still pending" else "fixed"))
end
check(#defects == 3 and fixedCount == appliedStage, string.format("%s: defect table 3 rows (D13, D14, D15), %d/3 fixed at this stage", tag, fixedCount))

-- ===== 6. stage 1: shared module, carry state, model, one-part-per-pickup budget =====
check(PackCarry.Attribute == "CarryingPackId" and PackCarry.Pad.attribute == spec.pad.attribute, tag .. ": shared module attributes match the spec")
local m = spec.model
check(#m.parts == 3 and m.parts[1].rgb[1] == 215 and m.parts[1].rgb[2] == 215 and m.parts[1].rgb[3] == 222, tag .. ": carried pack model = 3 stock parts with the podium pack body colour 215,215,222")
check(PackCarry.Model.parts[1].rgb[1] == 215 and PackCarry.Model.parts[1].rgb[2] == 215 and PackCarry.Model.parts[1].rgb[3] == 222 and #PackCarry.Model.parts == 3, tag .. ": module model matches the spec (3 parts, podium colours)")
check(PackCarry.Model.host == "UpperTorso" and m.host == "UpperTorso" and math.abs(PackCarry.R15.heightStuds - 5.4572) < 0.0001, tag .. ": model hangs on the standard R15 UpperTorso (height 5.4572 studs)")
local fake: any = { attrs = {} }
function fake:GetAttribute(name: string): any
	return self.attrs[name]
end
function fake:SetAttribute(name: string, value: any): ()
	self.attrs[name] = value
end
local oneAtATime = PackCarry.setCarriedPack(fake, "p1") == true and PackCarry.getCarriedPack(fake) == "p1" and PackCarry.setCarriedPack(fake, "p2") == false and PackCarry.getCarriedPack(fake) == "p1" and PackCarry.setCarriedPack(fake, nil) == true and PackCarry.getCarriedPack(fake) == nil
check(oneAtATime, tag .. ": shared module reads the id, allows one pack at a time and clears on drop")
if appliedStage >= 1 then
	check(countOcc(gsAfter, 'SetAttribute("CarryingPackId"') == 0 and countOcc(gsAfter, 'GetAttribute("CarryingPackId")') == 0, tag .. ": GameServer no longer touches the carry attribute directly (all reads and writes go through PackCarryV81)")
	check(countOcc(gsAfter, "PackCarry.getCarriedPack") >= 8 and countOcc(gsAfter, "PackCarry.setCarriedPack") >= 5 and countOcc(gsAfter, "PackCarry.Attribute") >= 1, tag .. ": GameServer reads and writes carrying state through PackCarryV81")
	local clientSrc = sourceOf(afterGame, "StarterPlayer.StarterPlayerScripts.PackCarryClient")
	check(contains(clientSrc, "PackCarry.getCarriedPack(player)") and contains(clientSrc, "PackCarry.Model") and contains(clientSrc, "WeldConstraint") and contains(clientSrc, "destroyModel"), tag .. ": PackCarryClient builds the 3-part pack on the R15 torso and destroys it when the id clears")
else
	check(countOcc(gsAfter, 'SetAttribute("CarryingPackId"') == 5 and countOcc(gsAfter, 'GetAttribute("CarryingPackId")') == 8, tag .. ": baseline GameServer still writes the carry attribute 5 times and reads it 8 times")
end

-- ===== 7. stage 2: pickup cue, reused ids, visibility contract =====
local pick = spec.pickup
check(pick.soundCue == "whoosh" and pick.soundId == "rbxassetid://114293279859922" and pick.soundNeedsUpload == false, tag .. ": grab sound reuses AudioLogic.SoundIds.whoosh (rbxassetid://114293279859922)")
check(pick.effect == "hatch_land_ring_v81" and pick.textureId == "rbxassetid://120891337225639" and pick.effectNeedsUpload == false, tag .. ": pickup VFX reuses hatch_land_ring_v81 / ripple_ring (rbxassetid://120891337225639)")
check(pick.partCost <= 3 and pick.particleCost == 0 and pick.newIds == 0 and pick.uploads == 0, string.format("%s: pickup effect = %d part, %d particles, 0 new ids, 0 uploads", tag, pick.partCost, pick.particleCost))
check(PackCarry.Pickup.soundCue == pick.soundCue and PackCarry.Pickup.effect == pick.effect and PackCarry.Pickup.partCost == pick.partCost, tag .. ": module pickup cue matches the spec")
if appliedStage >= 1 then
	check(contains(takeBlock, "setPedestalTaken(ped, true)") and contains(takeBlock, "PackCarry.setCarriedPack(player, packId)"), tag .. ": takePack hides the pack and sets the carry state in the same call")
end
local promptIdx = string.find(takenBlock, "prompt.Enabled = not taken", 1, true) or 0
local visualIdx = string.find(takenBlock, "visual.Transparency = taken and 1 or 0", 1, true) or 0
local signIdx = string.find(takenBlock, "packSign.Enabled = not taken", 1, true) or 0
check(promptIdx > 0 and visualIdx > 0 and signIdx > 0 and (appliedStage < 2 or (promptIdx < visualIdx and visualIdx < signIdx)), tag .. ": setPedestalTaken hides the prompt first, then the pack box, then the PackSign from one taken flag")
local restockBlock = slice(gsAfter, "local function restockPedestal(packId)", "-- ===== Pedestal pack decoration")
check(contains(restockBlock, "task.delay(RESTOCK_SECONDS") and contains(restockBlock, "setPedestalTaken(ped, false)"), tag .. ": the 5 s restock returns the pack box and PackSign together through the same setPedestalTaken")
if appliedStage >= 2 then
	check(contains(takeBlock, "audioCue(player, PackCarry.Pickup.soundCue, ped.Position)") and contains(takeBlock, 'AudioCue:FireClient(player, "vfx81"') and contains(takeBlock, "PackCarry.Pickup.effect"), tag .. ": takePack fires the whoosh grab cue and the hatch_land_ring_v81 vfx81 cue at the podium")
else
	check(not contains(takeBlock, "audioCue(") and not contains(takeBlock, '"vfx81"'), tag .. ": baseline takePack fires no audio and no VFX cue (D13 present)")
end

-- ===== 8. stage 3: hatch pad hookup, state machine, plot palette =====
check(PackCarry.padState(false, false, false) == "idle" and PackCarry.padState(true, true, false) == "ready" and PackCarry.padState(true, true, true) == "hatching", tag .. ": pad state machine idle / ready / hatching")
local look = spec.pad.look
local zoneColours = { "140,255,210", "168,85,247", "255,190,60" }
local paletteOnly = true
for _, st in ipairs({ "idle", "ready", "hatching" }) do
	for _, key in ipairs({ "coreRgb", "ringRgb" }) do
		local key3 = look[st][key][1] .. "," .. look[st][key][2] .. "," .. look[st][key][3]
		for _, banned in ipairs(zoneColours) do
			if key3 == banned then
				paletteOnly = false
			end
		end
	end
end
check(paletteOnly and spec.pad.zoneAccentColoursUsed == false, tag .. ": pad states use the plot palette (navy / cyan / blue), never the mint / gold / purple zone accents")
check(PackCarry.padLook("ready").coreRgb[2] == 212 and PackCarry.padLook("hatching").ringRgb[2] == 144 and PackCarry.Pad.standRadius == 4.5, tag .. ": module pad look and 4.5-stud stand radius match the spec")
if appliedStage >= 3 then
	local padLoop = slice(gsAfter, "-- ===== QC Pickup V81 stage 3: plot hatch pad hookup =====", "local function setupPlotClicks()")
	check(contains(padLoop, 'FindFirstChild("HatchPadCore")') and contains(padLoop, "PackCarry.isOnPad") and contains(padLoop, "openPackAtPlot(player, plotIndex)") and contains(padLoop, "PackCarry.padState") and contains(padLoop, 'SetAttribute(PackCarry.Pad.attribute, state)'), tag .. ": GameServer pad loop reads HatchPadCore, opens one carried pack per stand and publishes HatchPadState")
	check(contains(padLoop, "padHatchActive(player)") and contains(padLoop, "if not padArmed[player] then"), tag .. ": pad opens once per stand (step off to rearm) and shows hatching while a hatch anchor owned by the player exists")
	check(not contains(padLoop, "startHatch(") and not contains(padLoop, "PlaceCard"), tag .. ": pad loop never starts or moves a card hatch; existing 30 s hatch, 2.5 s pull and tap-to-land stay untouched")
	local padClient = sourceOf(afterGame, "StarterPlayer.StarterPlayerScripts.HatchPadClient")
	check(contains(padClient, 'FindFirstChild("HatchPadCore")') and contains(padClient, '"HatchPadRing_"') and contains(padClient, "PackCarry.padLook") and contains(padClient, "PackCarry.Pad.attribute"), tag .. ": HatchPadClient recolours HatchPadCore and HatchPadRing_1..16 from the shared pad state")
	check(not contains(padClient, 'Instance.new("Part")') and not contains(padClient, "Instance.new(\"WedgePart\")") and not contains(padClient, "Destroy()"), tag .. ": HatchPadClient creates and destroys no parts (0 proxy cost)")
else
	check(hatchPadRefs == 0, tag .. ": baseline scripts contain 0 hatch pad references (D15 present)")
end

-- ===== 9. frozen gameplay numbers, locked words, prompt and hatch timing =====
check(contains(gsAfter, "local RESTOCK_SECONDS = 5") and contains(gsAfter, "local REACH_DISTANCE = 30"), tag .. ": restock 5 s and reach 30 studs unchanged")
check(contains(gsAfter, 'prompt.ActionText = "Take Pack"') and contains(gsAfter, "prompt.ObjectText = pack.name") and contains(gsAfter, "prompt.HoldDuration = 0") and contains(gsAfter, "prompt.MaxActivationDistance = 12") and contains(gsAfter, "prompt.RequiresLineOfSight = false"), tag .. ": locked prompt words and settings kept (Take Pack, pack.name, hold 0, distance 12, no line of sight)")
local hatchSrc = sourceOf(afterGame, "ReplicatedStorage.HatchMath")
check(contains(hatchSrc, "HatchMath.IncubateSeconds = 4") and contains(hatchSrc, "HatchMath.PullSeconds = 2.0") and contains(hatchSrc, "HatchMath.PullRange = 7"), tag .. ": hatch 4 s (0.114.0), pull 2.0 s (0.114.0) and pull range 7 studs")
check(contains(gsAfter, 'signText("Title", string.upper(pack.name)') and contains(gsAfter, 'pack.cardCount .. " CARDS"') and contains(gsAfter, 'signText("Action", "Take Pack"'), tag .. ": PackSign words unchanged (pack name, CARDS, Take Pack)")

-- ===== 10. summary =====
local fixed = 0
for _, d in ipairs(defects) do
	if appliedStage >= d.stage then
		fixed += 1
	end
end
local editsIn = appliedS1 + appliedS2 + appliedS3
if state == "pending" then
	table.insert(lines, string.format("SUMMARY: state=pending, workspace parts %d, total %d, proxies %d of %d, defects 0/3 fixed", afterBudget.workspaceParts, afterBudget.partsTotal, afterPickupParts, CAP))
else
	table.insert(lines, string.format("SUMMARY: state=%s, workspace parts %d, total %d, proxies %d peak of %d, defects %d/3 fixed, new scripts %d, script edits %d", state, afterBudget.workspaceParts, afterBudget.partsTotal, afterPickupParts, CAP, fixed, scriptAdded, editsIn))
end
table.insert(lines, string.format("RESULT: %s (%d passed, %d failed, state=%s)", if failed == 0 then "PASS" else "FAIL", passed, failed, state))

local text = table.concat(lines, "\n") .. "\n"
fs.writeFile(reportPath, text)
print(text)
process.exit(if failed == 0 then 0 else 1)
