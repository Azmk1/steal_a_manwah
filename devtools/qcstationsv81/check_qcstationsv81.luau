--!strict
-- check_qcstationsv81.luau: read-only proof for the Stations and Signs QC pass V81.
-- Run from the repo root (or devtools/):
--   lune run devtools/qcstationsv81/check_qcstationsv81.luau --baseline Place1.rbxl --place /tmp/place_after.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl, --spec devtools/qcstationsv81/qcstations_v81.json,
--           --report devtools/qcstationsv81/check_report.txt
-- Prints PASS/FAIL with the applied state (pending / stage1 / applied):
--   pending : markers absent, baseline counts 1,926 workspace parts / 2,830 proxies, all 222 + 131 + 66
--             changes still pending, every known defect still present (so a partial state FAILS)
--   stage1  : stage 1 marker, stage 1 edits at target, stage 2 still pending
--   applied : both markers, every stage 1 edit at target, every stage 2 colour / material at target,
--             66 new parts present and correct, contact invariants (bottom on support, no floats or
--             sinks), 0 parts removed, workspace 1,992 parts / proxies 2,896, 0 textures, 0 asset ids,
--             0 scripts added or edited, GameConfig unchanged, 8 station models keep PropReplaced = true
--   stage3  : adds marker QcStationsV81S3 = V81-QC-S3. Same checks with the stage 3 overlay (stage 1
--             and stage 2 targets read at their stage 3 values), workspace 1,980 / total 2,873 /
--             proxies 2,884, the 12 invisible anchor parts removed and no other baseline part, the
--             34 defects gone, four extra stage 3 checks: phone legibility 64/64 (0 below, was 21 on
--             the reverted copy), locked words unchanged (0 Text edits), Front/Back labels equal,
--             stage 3 rollback manifest complete. Exit code 0 = PASS, 1 = FAIL.
-- Exit code 0 = PASS, 1 = FAIL. Writes the report file only.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PlaceV81 = require("../perfv81/PlaceV81")
local Qc = require("./QcStationsV81")
local QcPack = require("../qcppackv81/QcPackV81")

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

local DEV = if isFile("devtools/qcstationsv81/qcstations_v81.json") then "devtools/qcstationsv81/" elseif isFile("qcstationsv81/qcstations_v81.json") then "qcstationsv81/" else "../devtools/qcstationsv81/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local baselinePath = flag("--baseline") or PLACE_REL
local afterPath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "qcstations_v81.json")
local reportPath = flag("--report") or (DEV .. "check_report.txt")

local spec = Qc.loadSpec(specPath)
local function baselineFromApplied(g: any): any
	-- The repo place can already carry the pass (or the GameConfig bump); rebuild the
	-- pre-pass baseline in memory from the rollback manifest so the same check works
	-- before and after the publisher applies the pass.
	local rbFile = flag("--rollback-file") or (DEV .. "rollback_qcstationsv81.json")
	if not isFile(rbFile) then
		return g
	end
	local ok, rb = pcall(function()
		return PlaceV81.readJson(rbFile)
	end)
	if not ok or type(rb) ~= "table" or type(rb.parts) ~= "table" then
		return g
	end
	local copy = roblox.deserializePlace(roblox.serializePlace(g))
	-- If the place already carries stage 3 (0.104.0), undo stage 3 first with its own manifest,
	-- so restoring stages 1 + 2 starts from the stage 2 (0.103.0) state.
	if Qc.stateOf(copy) == "stage3" then
		local rbS3File = flag("--rollback-stage3-file") or (DEV .. "rollback_stage3_qcstationsv81.json")
		local ok3, rb3 = pcall(function()
			return PlaceV81.readJson(rbS3File)
		end)
		if ok3 and type(rb3) == "table" and rb3.version == Qc.MarkerS3Value then
			for _, rec in ipairs(rb3.parts or {}) do
				Qc.restorePart(copy, rec)
			end
			for _, rec in ipairs(rb3.removed or {}) do
				Qc.recreateRemoved(copy, rec)
			end
			for _, rec in ipairs(rb3.guis or {}) do
				local inst = Qc.resolveGui(copy, { path = rec.path, altPath = rec.altPath, className = rec.className, face = rec.face, text = rec.text })
				if inst ~= nil then
					for prop, want in pairs(rec.props) do
						Qc.writeGuiProp(copy, inst, prop, want)
					end
				end
			end
			copy:GetService("ReplicatedStorage"):SetAttribute(Qc.MarkerS3, nil)
		end
	end
	for _, rec in ipairs(rb.parts) do
		Qc.restorePart(copy, rec)
	end
	for _, path in ipairs(rb.adds or {}) do
		local part = Qc.resolve(copy, path)
		if part ~= nil then
			part:Destroy()
		end
	end
	local copyRs = copy:GetService("ReplicatedStorage")
	copyRs:SetAttribute(Qc.Marker, nil)
	copyRs:SetAttribute(Qc.MarkerS2, nil)
	return copy
end
-- If the place already carries the 0.106.0 pack podium pass (QC Pack V81), undo it in memory with
-- its own rollback manifest, so every station count and diff below reads the 0.104.0 station baseline.
local function stripPackPass(g: any): any
	local rs = g:GetService("ReplicatedStorage")
	if rs:GetAttribute(QcPack.Marker) == nil then
		return g
	end
	local packFile = flag("--pack-rollback-file") or (string.gsub(DEV, "qcstationsv81/$", "qcppackv81/") .. "rollback_qcppackv81.json")
	if not isFile(packFile) then
		error("QC Pack V81 is applied but its rollback manifest is missing: " .. packFile)
	end
	local rb = PlaceV81.readJson(packFile)
	local copy = roblox.deserializePlace(roblox.serializePlace(g))
	for _, rec in ipairs(rb.parts or {}) do
		QcPack.restorePart(copy, rec)
	end
	for _, rec in ipairs(rb.removed or {}) do
		QcPack.recreateRemoved(copy, rec)
	end
	for _, path in ipairs(rb.adds or {}) do
		local part = QcPack.resolve(copy, path)
		if part ~= nil then
			part:Destroy()
		end
	end
	for path, src in pairs(rb.scripts or {}) do
		QcPack.restoreScript(copy, { path = path, source = src })
	end
	local crs = copy:GetService("ReplicatedStorage")
	crs:SetAttribute(QcPack.Marker, nil)
	crs:SetAttribute(QcPack.MarkerS2, nil)
	crs:SetAttribute(QcPack.MarkerS3, nil)
	return copy
end

local baseGame = stripPackPass(PlaceV81.readPlace(baselinePath))
if Qc.stateOf(baseGame) ~= "pending" then
	baseGame = baselineFromApplied(baseGame)
end
local afterGame = stripPackPass(PlaceV81.readPlace(afterPath))

local RUNTIME = 893
local CAP = spec.budget.cap
local TOL = 0.02
local WS = "Workspace.MapAdditions."
local HELPER = WS .. "HelperStand"
local ALTAR = WS .. "RebirthAltar"
local UPGRADE = WS .. "Yard.Props.UpgradeBoardModel"
local STATIONS = WS .. "SectionsV78.Stations"
local SPAWN = WS .. "SectionsV78.SafeZone.SpawnFrame"
local PLOT_ROOT = WS .. "PlotYard.Plot"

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

local state = Qc.stateOf(afterGame)
local afterRs = afterGame:GetService("ReplicatedStorage")
local baseRs = baseGame:GetService("ReplicatedStorage")

-- ===== 1. state and markers =====
local m1 = afterRs:GetAttribute(Qc.Marker)
local m2 = afterRs:GetAttribute(Qc.MarkerS2)
if state == "pending" then
	check(m1 == nil and m2 == nil, "pending: markers " .. Qc.Marker .. " and " .. Qc.MarkerS2 .. " are absent (not applied yet)")
elseif state == "stage1" then
	check(m1 == Qc.MarkerValue, string.format("stage1: marker %s = %s on ReplicatedStorage", Qc.Marker, Qc.MarkerValue))
	check(m2 == nil, "stage1: stage 2 marker is absent")
elseif state == "applied" or state == "stage3" then
	local tag = if state == "stage3" then "stage3" else "applied"
	check(m1 == Qc.MarkerValue, string.format("%s: marker %s = %s on ReplicatedStorage", tag, Qc.Marker, Qc.MarkerValue))
	check(m2 == Qc.MarkerS2Value, string.format("%s: marker %s = %s on ReplicatedStorage", tag, Qc.MarkerS2, Qc.MarkerS2Value))
	if state == "stage3" then
		local m3 = afterRs:GetAttribute(Qc.MarkerS3)
		check(m3 == Qc.MarkerS3Value, string.format("stage3: marker %s = %s on ReplicatedStorage", Qc.MarkerS3, Qc.MarkerS3Value))
	end
else
	check(false, string.format("markers mixed: %s=%s, %s=%s, %s=%s", Qc.Marker, tostring(m1), Qc.MarkerS2, tostring(m2), Qc.MarkerS3, tostring(afterRs:GetAttribute(Qc.MarkerS3))))
end
local stage3on = state == "stage3"
local appliedTag = if stage3on then "state=stage3" else "applied"
local appliedStage = if state == "stage3" then 3 elseif state == "applied" then 2 elseif state == "stage1" then 1 else 0

-- ===== 2. counts and budget =====
local baseBudget = PlaceV81.budget(baseGame, RUNTIME)
local afterBudget = PlaceV81.budget(afterGame, RUNTIME)
check(baseBudget.workspaceParts == spec.budget.before.workspaceParts, string.format("baseline workspace parts %d = %d in the spec", baseBudget.workspaceParts, spec.budget.before.workspaceParts))
check(baseBudget.drawCallProxies == spec.budget.before.drawCallProxies, string.format("baseline draw-call proxies %d = %d in the spec", baseBudget.drawCallProxies, spec.budget.before.drawCallProxies))
local wantWs = if appliedStage == 3 then spec.budget.stage3.after.workspaceParts elseif appliedStage == 2 then spec.budget.after.workspaceParts else spec.budget.before.workspaceParts
local wantProxies = if appliedStage == 3 then spec.budget.stage3.after.drawCallProxies elseif appliedStage == 2 then spec.budget.after.drawCallProxies else spec.budget.before.drawCallProxies
local wantStage = (if state == "stage1" then "stage1" else string.format("state=%s", state))
check(afterBudget.workspaceParts == wantWs, string.format("%s: workspace parts %d (expected %d)", wantStage, afterBudget.workspaceParts, wantWs))
check(afterBudget.drawCallProxies == wantProxies, string.format("%s: draw-call proxies %d of %d (expected %d)", wantStage, afterBudget.drawCallProxies, CAP, wantProxies))
check(afterBudget.partsTotal == wantWs + RUNTIME, string.format("%s: total parts %d (workspace %d + %d runtime) <= %d", wantStage, afterBudget.partsTotal, afterBudget.workspaceParts, RUNTIME, CAP))
check(afterBudget.workspaceParts <= CAP and afterBudget.partsTotal <= CAP and afterBudget.drawCallProxies <= CAP, string.format("%s: under every cap (%d parts workspace, %d total, %d proxies, cap %d)", wantStage, afterBudget.workspaceParts, afterBudget.partsTotal, afterBudget.drawCallProxies, CAP))
if appliedStage >= 2 then
	check(afterBudget.surfaceGui == baseBudget.surfaceGui and afterBudget.billboardGui == baseBudget.billboardGui and afterBudget.images == baseBudget.images,
		string.format("%s: GUI counts unchanged (SurfaceGui %d, BillboardGui %d, Image %d); 0 new draw-call GUI", appliedTag, afterBudget.surfaceGui, afterBudget.billboardGui, afterBudget.images))
end

-- ===== 3. asset ids, textures, classes, scripts =====
local baseAssets = PlaceV81.assetIds(baseGame)
local afterAssets = PlaceV81.assetIds(afterGame)
local addedIds, removedIds = PlaceV81.assetDelta(baseAssets, afterAssets)
check(addedIds == 0 and removedIds == 0, string.format("no asset id added or removed (%d added, %d removed); 0 uploads, 0 new textures", addedIds, removedIds))

local function classCounts(game: any): { [string]: number }
	local out: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		local key = if d:IsA("LuaSourceContainer") then "LuaSourceContainer" else d.ClassName
		out[key] = (out[key] or 0) + 1
	end
	return out
end
local baseClasses = classCounts(baseGame)
local afterClasses = classCounts(afterGame)
local classDiff: { string } = {}
for cls, n in pairs(afterClasses) do
	if (baseClasses[cls] or 0) ~= n then
		table.insert(classDiff, string.format("%s %d->%d", cls, baseClasses[cls] or 0, n))
	end
end
for cls, n in pairs(baseClasses) do
	if afterClasses[cls] == nil then
		table.insert(classDiff, string.format("%s %d->0", cls, n))
	end
end
table.sort(classDiff)
local wantAdds = if appliedStage >= 2 then #spec.stage2.adds else 0
local wantRemoves = if appliedStage == 3 then #spec.stage3.removes else 0
if appliedStage >= 2 then
	check(#classDiff == 1 and classDiff[1] == string.format("Part %d->%d", baseClasses.Part or 0, (baseClasses.Part or 0) + wantAdds - wantRemoves),
		string.format("%s: only class change is Part %+d (%s); no Texture, Decal, MeshPart, SpecialMesh, GUI or LuaSourceContainer class changed", appliedTag, wantAdds - wantRemoves, table.concat(classDiff, ", ")))
else
	check(#classDiff == 0, string.format("%s: no instance class added or removed (%s)", wantStage, table.concat(classDiff, ", ")))
end

local baseScripts: { [string]: string } = {}
for _, d in ipairs(baseGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		baseScripts[d:GetFullName()] = d.Source
	end
end
local changedScripts = 0
for _, d in ipairs(afterGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		local before = baseScripts[d:GetFullName()]
		if before ~= nil and before ~= d.Source then
			changedScripts += 1
			table.insert(lines, "      unexpected script change: " .. d:GetFullName())
		end
	end
end
check(changedScripts == 0, string.format("%s: 0 script sources changed (0 script edits in this pass); gameplay scripts untouched", wantStage))
local pml = Qc.resolve(afterGame, "ReplicatedStorage.PlotMachineLogic")
local pmlSrc = if pml ~= nil and pml:IsA("LuaSourceContainer") then pml.Source else ""
check(string.find(pmlSrc, "\tFloorY = 16.1,", 1, true) ~= nil and string.find(pmlSrc, "\t\tBaseY = 16.6,", 1, true) ~= nil and string.find(pmlSrc, "\t\tTopY = 17.1,", 1, true) ~= nil and string.find(pmlSrc, "\t\tBackPanelY = 18.3,", 1, true) ~= nil,
	"PlotMachineLogic.Layout unchanged (FloorY 16.1, BaseY 16.6, TopY 17.1, BackPanelY 18.3): matches YardFloor 16.10 and the HelperStation 16.10..17.10")
local baseCfg = Qc.resolve(baseGame, "ReplicatedStorage.GameConfig")
local afterCfg = Qc.resolve(afterGame, "ReplicatedStorage.GameConfig")
local baseCfgSrc = if baseCfg ~= nil then baseCfg.Source else ""
local afterCfgSrc = if afterCfg ~= nil then afterCfg.Source else ""
local versionLine = string.match(afterCfgSrc, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"
check(baseCfgSrc == afterCfgSrc, string.format("GameConfig source and Version %s unchanged (no release bump, gameplay numbers frozen)", versionLine))

-- ===== 4. stage 1 and stage 2 edits =====
local s1 = Qc.stage1Diff(afterGame, spec, { stage3 = stage3on })
local s2 = Qc.stage2EditDiff(afterGame, spec)
local ad = Qc.stage2AddDiff(afterGame, spec, { stage3 = stage3on })
local wantS1Pending = if appliedStage >= 1 then 0 else #spec.stage1.partEdits
local wantS2Pending = if appliedStage >= 2 then 0 else #spec.stage2.partEdits
local wantAddsMissing = if appliedStage >= 2 then 0 else #spec.stage2.adds
check(s1.missing == 0 and #s1.pending == wantS1Pending, string.format("%s: stage 1 part edits at target %d/%d (pending %d)", wantStage, #spec.stage1.partEdits - #s1.pending, #spec.stage1.partEdits, #s1.pending))
check(#s1.pending == 0 or appliedStage == 0, string.format("%s: stage 1 edit state is all-or-nothing", wantStage))
check(s2.missing == 0 and #s2.pending == wantS2Pending, string.format("%s: stage 2 colour / material edits at target %d/%d (pending %d)", wantStage, #spec.stage2.partEdits - #s2.pending, #spec.stage2.partEdits, #s2.pending))
check(ad.present == #spec.stage2.adds - #ad.missing and #ad.missing == wantAddsMissing, string.format("%s: stage 2 new parts present and correct %d/%d (missing %d)", wantStage, #spec.stage2.adds - #ad.missing, #spec.stage2.adds, #ad.missing))

local function countBy(list: { any }, key: string): { [string]: number }
	local out: { [string]: number } = {}
	for _, e in ipairs(list) do
		out[e[key]] = (out[e[key]] or 0) + 1
	end
	return out
end
local s1By = countBy(spec.stage1.partEdits, "family")
local s2By = countBy(spec.stage2.partEdits, "family")
local addBy = countBy(spec.stage2.adds, "family")
check(s1By.helper_stand == 2 and s1By.rebirth_altar == 6 and s1By.upgrade_board == 4 and s1By.plot_yard == 150 and s1By.gates == 60, "plan: stage 1 = 2 helper stand + 6 altar + 4 upgrade board + 150 plot yard + 60 gates = 222 part edits, 0 parts added or removed, 0 scripts")
check(s2By.helper_stand == 2 and s2By.rebirth_altar == 2 and s2By.upgrade_board == 1 and s2By.plot_yard == 110 and s2By.gates == 12 and s2By.plot_dividers == 4, "plan: stage 2 = 131 colour / material edits")
check(addBy.helper_stand == 8 and addBy.rebirth_altar == 5 and addBy.upgrade_board == 4 and addBy.plot_yard == 10 and addBy.gates == 12 and addBy.zone_labels == 24 and addBy.spawn_sign == 3 and (addBy.plot_dividers or 0) == 0,
	"plan: stage 2 = 66 new parts (8 helper stand, 5 altar, 4 upgrade, 10 treadmill console, 12 gate, 24 zone sign, 3 spawn), 0 textures, 0 asset ids, 0 scripts")

if stage3on then
	local p3By = countBy(spec.stage3.partEdits, "family")
	local g3By = countBy(spec.stage3.guiEdits, "family")
	local r3By = countBy(spec.stage3.removes, "family")
	check(#spec.stage3.partEdits == 32 and #spec.stage3.guiEdits == 103 and #spec.stage3.removes == 12
			and p3By.helper_stand == 10 and p3By.rebirth_altar == 2 and p3By.spawn_sign == 2 and p3By.gates == 6 and p3By.zone_labels == 12
			and g3By.gates == 30 and g3By.zone_labels == 30 and g3By.rebirth_altar == 2 and g3By.upgrade_board == 1 and g3By.spawn_sign == 6 and g3By.helper_stand == 34
			and r3By.gates == 6 and r3By.zone_labels == 6,
		"plan: stage 3 = 32 part edits + 103 GUI edits + 12 anchor parts removed (6 SpeedReqAnchor, 6 ZoneLabel_pN), 0 parts added, 0 textures, 0 asset ids, 0 scripts, 0 uploads")
end

-- no part removed (stages 1 + 2): every baseline part path still exists after apply.
-- stage 3 removes exactly the 12 invisible anchor parts listed in spec.stage3.removes.
if appliedStage >= 2 then
	local missingParts = 0
	local removedSet: { [string]: boolean } = {}
	for _, r in ipairs(spec.stage3.removes) do
		removedSet[r.path] = true
	end
	local removedOk, removedOther = 0, 0
	for _, d in ipairs(baseGame:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			local full = Qc.fullName(baseGame, d)
			if Qc.resolve(afterGame, full) == nil then
				missingParts += 1
				if stage3on and removedSet[full] then
					removedOk += 1
				else
					removedOther += 1
				end
			end
		end
	end
	if stage3on then
		check(removedOk == #spec.stage3.removes and removedOther == 0 and missingParts == #spec.stage3.removes,
			string.format("state=stage3: %d of the %d baseline parts removed, exactly the %d stage-3 anchors; 0 other baseline parts removed, 0 parts added", removedOk, baseBudget.workspaceParts, #spec.stage3.removes))
	else
		check(missingParts == 0, string.format("applied: 0 of the %d baseline parts removed", baseBudget.workspaceParts))
	end
	-- StationsV80 prop swap guard: the 8 swappable station models must keep PropReplaced = true so
	-- PropServer never replaces the parts this pass fixes at runtime.
	local guardPaths = { HELPER, ALTAR, UPGRADE, PLOT_ROOT .. "1.Treadmill", PLOT_ROOT .. "2.Treadmill", PLOT_ROOT .. "3.Treadmill", PLOT_ROOT .. "4.Treadmill", PLOT_ROOT .. "5.Treadmill" }
	local guardOk = 0
	for _, gp in ipairs(guardPaths) do
		local m = Qc.resolve(afterGame, gp)
		if m ~= nil and m:GetAttribute("PropReplaced") == true and m:GetAttribute("StationsV80") == "0.80.0" then
			guardOk += 1
		end
	end
	check(guardOk == 8, string.format("%s: all 8 station models keep PropReplaced = true and StationsV80 = 0.80.0 (%d/8); PropServer does not swap the fixed parts at runtime", appliedTag, guardOk))
end

-- ===== 5. geometry: contact invariants (nothing floats, nothing sunk, no z-fighting edge) =====
local function part(game: any, path: string): any?
	local i = Qc.resolve(game, path)
	if i ~= nil and i:IsA("BasePart") then
		return i
	end
	return nil
end
local function aabb(p: any): any
	local cf = p.CFrame
	local s = p.Size
	local r = { cf:GetComponents() }
	local cx, cy, cz = r[1], r[2], r[3]
	local ex = 0.5 * (math.abs(r[4]) * s.X + math.abs(r[5]) * s.Y + math.abs(r[6]) * s.Z)
	local ey = 0.5 * (math.abs(r[7]) * s.X + math.abs(r[8]) * s.Y + math.abs(r[9]) * s.Z)
	local ez = 0.5 * (math.abs(r[10]) * s.X + math.abs(r[11]) * s.Y + math.abs(r[12]) * s.Z)
	return { minX = cx - ex, maxX = cx + ex, minY = cy - ey, maxY = cy + ey, minZ = cz - ez, maxZ = cz + ez }
end
local function xzOverlap(a: any, b: any): boolean
	return math.min(a.maxX, b.maxX) - math.max(a.minX, b.minX) > 0.05 and math.min(a.maxZ, b.maxZ) - math.max(a.minZ, b.minZ) > 0.05
end

local contactTotal, contactBad = 0, 0
local badLines: { string } = {}
local function isS2(pathAny: any): boolean
	return type(pathAny) == "string" and string.find(pathAny, "QcS2_", 1, true) ~= nil
end
local function checkContact(game: any, pathA: string, support: any, gap: number, label: string)
	if appliedStage < 1 then
		-- pending: only count for the INFO line
		return
	end
	if appliedStage < 2 and (isS2(pathA) or isS2(support)) then
		-- stage 1 state: stage 2 trim / plate contacts do not exist yet
		return
	end
	contactTotal += 1
	local a = part(game, pathA)
	if a == nil then
		contactBad += 1
		table.insert(badLines, "missing part " .. pathA)
		return
	end
	local ba = aabb(a)
	local supTop: number
	local ok = true
	if type(support) == "number" then
		supTop = support
	else
		local b = part(game, support)
		if b == nil then
			contactBad += 1
			table.insert(badLines, "missing support " .. tostring(support) .. " for " .. pathA)
			return
		end
		local bb = aabb(b)
		supTop = bb.maxY
		if not xzOverlap(ba, bb) then
			ok = false
		end
	end
	if math.abs((ba.minY - supTop) - gap) > TOL then
		ok = false
	end
	if not ok then
		contactBad += 1
		table.insert(badLines, string.format("%s: %s bottom %.3f vs support top %.3f (want gap %.2f)", label, pathA, ba.minY, supTop, gap))
	end
end
local function checkMeet(game: any, pathA: string, pathB: string, label: string)
	if appliedStage < 1 then
		return
	end
	if appliedStage < 2 and (isS2(pathA) or isS2(pathB)) then
		return
	end
	contactTotal += 1
	local a, b = part(game, pathA), part(game, pathB)
	if a == nil or b == nil then
		contactBad += 1
		table.insert(badLines, "missing part for " .. label)
		return
	end
	local ba, bb = aabb(a), aabb(b)
	if math.abs(ba.maxY - bb.minY) > TOL or not xzOverlap(ba, bb) then
		contactBad += 1
		table.insert(badLines, string.format("%s: top %.3f vs bottom %.3f", label, ba.maxY, bb.minY))
	end
end

local GATES = {
	{ 1, "ZoneGate_1_The_Sound_of_Your_Heart", 366.0 },
	{ 2, "ZoneGate_2_Lookism", 166.0 },
	{ 3, "ZoneGate_3_Wind_Breaker", -34.0 },
	{ 4, "ZoneGate_4_Noblesse", -234.0 },
	{ 5, "ZoneGate_5_Tower_of_God", -434.0 },
	{ 6, "ZoneGate_6_Solo_Leveling", -634.0 },
}
local PLOTS = { { 1, -200.0 }, { 2, -152.0 }, { 3, -104.0 }, { 4, -56.0 }, { 5, -8.0 } }

-- helper stand
checkContact(afterGame, HELPER .. ".Counter", 16.16, 0, "helper")
checkContact(afterGame, HELPER .. ".CounterTop", HELPER .. ".Counter", 0, "helper")
checkContact(afterGame, HELPER .. ".Board", HELPER .. ".CounterTop", 0, "helper")
checkContact(afterGame, STATIONS .. ".HelperBeacon.HelperBeacon", HELPER .. ".Board", 0, "helper")
checkContact(afterGame, HELPER .. ".QcS2_StandPostL", 16.16, 0, "helper")
checkContact(afterGame, HELPER .. ".QcS2_StandPostR", 16.16, 0, "helper")
checkContact(afterGame, HELPER .. ".QcS2_StandRoof", HELPER .. ".QcS2_StandPostL", 0, "helper")
checkContact(afterGame, HELPER .. ".QcS2_StandFrameBottom", HELPER .. ".CounterTop", 0, "helper")
if stage3on then
	-- stage 3 widens the frame to the 12.6 board: the frame legs stand on the plaza ground 16.16
	checkContact(afterGame, HELPER .. ".QcS2_StandFrameL", 16.16, 0, "helper")
	checkContact(afterGame, HELPER .. ".QcS2_StandFrameR", 16.16, 0, "helper")
else
	checkContact(afterGame, HELPER .. ".QcS2_StandFrameL", HELPER .. ".CounterTop", 0, "helper")
	checkContact(afterGame, HELPER .. ".QcS2_StandFrameR", HELPER .. ".CounterTop", 0, "helper")
end

-- rebirth altar
checkContact(afterGame, ALTAR .. ".DaisStep1", 16.16, 0, "altar")
checkContact(afterGame, ALTAR .. ".AltarBowl", ALTAR .. ".DaisStep1", 0, "altar")
checkContact(afterGame, ALTAR .. ".CrystalOrb", ALTAR .. ".AltarBowl", 0.25, "altar hover")
checkContact(afterGame, STATIONS .. ".AltarFlames.AltarFlame_L", ALTAR .. ".DaisStep1", 0, "altar")
checkContact(afterGame, STATIONS .. ".AltarFlames.AltarFlame_R", ALTAR .. ".DaisStep1", 0, "altar")
checkContact(afterGame, ALTAR .. ".QcS2_AltarPlinthRing", 16.16, 0, "altar")
checkContact(afterGame, ALTAR .. ".QcS2_AltarSignPostL", 16.16, 0, "altar")
checkContact(afterGame, ALTAR .. ".QcS2_AltarSignPostR", 16.16, 0, "altar")
checkMeet(afterGame, ALTAR .. ".QcS2_AltarSignPostL", ALTAR .. ".QcS2_AltarSignPlate", "altar sign post L meets plate")
checkMeet(afterGame, ALTAR .. ".QcS2_AltarSignPostR", ALTAR .. ".QcS2_AltarSignPlate", "altar sign post R meets plate")
checkContact(afterGame, ALTAR .. ".QcS2_AltarSignFrameTop", ALTAR .. ".QcS2_AltarSignPlate", 0, "altar")

-- upgrade board
checkContact(afterGame, UPGRADE .. ".BoardPost", 16.16, 0, "upgrade")
checkContact(afterGame, UPGRADE .. ".BoardScreen", UPGRADE .. ".BoardPost", 0, "upgrade")
checkMeet(afterGame, UPGRADE .. ".QcS2_UpgradeFrameBottom", UPGRADE .. ".BoardScreen", "upgrade frame bottom meets screen bottom")
checkContact(afterGame, UPGRADE .. ".QcS2_UpgradeFrameTop", UPGRADE .. ".BoardScreen", 0, "upgrade")
checkContact(afterGame, STATIONS .. ".BoardFinial.BoardFinial", UPGRADE .. ".QcS2_UpgradeFrameTop", 0, "upgrade")

-- plots
for _, pl in ipairs(PLOTS) do
	local n = pl[1]
	local base = PLOT_ROOT .. n .. "."
	local tm = base .. "Treadmill."
	local tag = "plot" .. n
	-- yard floor 16.10: the treadmill, both step rings and the helper station stand in front of the pad (pad z >= 684.35)
	checkContact(afterGame, tm .. "TreadmillDeck", 16.10, 0, tag)
	checkContact(afterGame, tm .. "SideStripL", tm .. "TreadmillDeck", 0, tag)
	checkContact(afterGame, tm .. "SideStripR", tm .. "TreadmillDeck", 0, tag)
	checkContact(afterGame, tm .. "QcS2_TreadmillConsolePost", 16.10, 0, tag)
	checkContact(afterGame, base .. "SpeedRing.RingGlow", 16.10, 0, tag)
	checkContact(afterGame, base .. "SpeedRing.RingInner", base .. "SpeedRing.RingGlow", 0, tag)
	checkContact(afterGame, base .. "HelperRing.RingGlow", 16.10, 0, tag)
	checkContact(afterGame, base .. "HelperRing.RingInner", base .. "HelperRing.RingGlow", 0, tag)
	checkContact(afterGame, base .. "HelperStation.Base", 16.10, 0, tag)
	checkContact(afterGame, base .. "HelperStation.BackPanel", base .. "HelperStation.Base", 0, tag)
	checkContact(afterGame, base .. "HelperStation.BoothHood", base .. "HelperStation.BackPanel", 0, tag)
	for k = 1, 5 do
		checkContact(afterGame, base .. "PerfV81_FenceRail_Plot" .. n .. "_" .. k, base .. "Pad", 0, tag)
	end
	checkContact(afterGame, base .. "BoardPost", 16.10, 0, tag)
	checkContact(afterGame, base .. "BoardPostL", 16.10, 0, tag)
	checkContact(afterGame, base .. "BoardPostR", 16.10, 0, tag)
	checkContact(afterGame, base .. "BoardTop", base .. "Board", 0, tag)
	checkContact(afterGame, base .. "HatchPadCore", base .. "Pad", 0, tag)
	for k = 1, 16 do
		checkContact(afterGame, base .. "HatchPadRing_" .. k, base .. "Pad", 0, tag)
	end
	for k = 1, 4 do
		checkContact(afterGame, base .. "PerfV81_HatchPadMark_" .. k, base .. "Pad", 0, tag)
	end
	if appliedStage >= 2 then
		-- hatch ring: radius 6.20 and no segment overlap (joint)
		local ringBad = 0
		for k = 1, 16 do
			local p = part(afterGame, base .. "HatchPadRing_" .. k)
			if p == nil then
				ringBad += 1
			else
				local pos = p.CFrame.Position
				local dx, dz = pos.X - (pl[2]), pos.Z - 705.0
				if math.abs(math.sqrt(dx * dx + dz * dz) - 6.2) > 0.05 then
					ringBad += 1
				end
				local q = part(afterGame, base .. "HatchPadRing_" .. (k % 16 + 1))
				if q ~= nil then
					local d = (pos - q.CFrame.Position).Magnitude
					if d < 2.36 - 1e-6 then
						ringBad += 1
					end
				end
			end
		end
		if n == 1 then
			check(ringBad == 0, "plot hatch ring: 16 segments on radius 6.20, length 2.36, joint 0.07, no overlap")
		elseif ringBad > 0 then
			failed += 1
			table.insert(lines, "FAIL  " .. tag .. " hatch ring: " .. ringBad .. " bad segment(s)")
		end
	end
end

-- gates + zone signs
for _, gt in ipairs(GATES) do
	local n, gname, gz = gt[1], gt[2], gt[3]
	local gp = WS .. "Gates." .. gname .. "."
	local z0 = gz - 76.0
	local tag = "gate" .. n
	checkContact(afterGame, gp .. "PostL", 16.20, 0, tag)
	checkContact(afterGame, gp .. "PostR", 16.20, 0, tag)
	checkContact(afterGame, gp .. "GateXCapL", gp .. "PostL", 0, tag)
	checkContact(afterGame, gp .. "GateXCapR", gp .. "PostR", 0, tag)
	checkContact(afterGame, gp .. "GateXOrbL", gp .. "GateXCapL", 0, tag)
	checkContact(afterGame, gp .. "GateXOrbR", gp .. "GateXCapR", 0, tag)
	checkMeet(afterGame, gp .. "Banner", gp .. "TopBeam", tag .. " banner meets beam")
	checkMeet(afterGame, gp .. "QcS2_GateSpeedPlate", gp .. "Banner", tag .. " speed plate meets banner")
	checkContact(afterGame, WS .. "Zones.QcS2_ZoneSignPostL_" .. n, 16.22, 0, "zone" .. n)
	checkContact(afterGame, WS .. "Zones.QcS2_ZoneSignPostR_" .. n, 16.22, 0, "zone" .. n)
	checkContact(afterGame, WS .. "Zones.QcS2_ZoneSignTopBar_" .. n, WS .. "Zones.QcS2_ZoneSignPlate_" .. n, 0, "zone" .. n)
	if stage3on then
		-- stage 3: the invisible anchors are gone; both billboards hang off their plates
		contactTotal += 1
		local beam = part(afterGame, gp .. "TopBeam")
		local postL = part(afterGame, gp .. "PostL")
		local postR = part(afterGame, gp .. "PostR")
		local glow = part(afterGame, gp .. "GateXBeamGlow")
		local plate = part(afterGame, gp .. "QcS2_GateSpeedPlate")
		local trim = part(afterGame, gp .. "QcS2_GateTopTrim")
		local zplate = part(afterGame, WS .. "Zones.QcS2_ZoneSignPlate_" .. n)
		local ztop = part(afterGame, WS .. "Zones.QcS2_ZoneSignTopBar_" .. n)
		local banner = part(afterGame, gp .. "Banner")
		local speedBb = Qc.resolve(afterGame, gp .. "QcS2_GateSpeedPlate.Label")
		local zoneBb = Qc.resolve(afterGame, WS .. "Signs.Label_ZoneLabel_p" .. n)
		local ok = beam ~= nil and postL ~= nil and postR ~= nil and glow ~= nil and plate ~= nil and trim ~= nil and zplate ~= nil and ztop ~= nil
			and speedBb ~= nil and speedBb:IsA("BillboardGui") and zoneBb ~= nil and zoneBb:IsA("BillboardGui") and banner ~= nil
			and Qc.resolve(afterGame, gp .. "SpeedReqAnchor") == nil and part(afterGame, WS .. "Zones.ZoneLabel_p" .. n) == nil
		if ok then
			local bb = aabb(beam)
			local bl = aabb(postL)
			local br = aabb(postR)
			local ga = aabb(glow)
			local pa = aabb(plate)
			local ta = aabb(trim)
			local za = aabb(zplate)
			local zt = aabb(ztop)
			local bnr = aabb(banner)
			ok = math.abs(ga.minY - bb.minY) < TOL and math.abs(ga.minZ - bb.maxZ) < TOL and math.abs((ga.maxX - ga.minX) - 155.6) < TOL
				and math.abs(bb.minX - bl.minX) < TOL and math.abs(bb.maxX - br.maxX) < TOL
				and math.abs(ta.maxZ - (gz + 1.5)) < TOL and math.abs(ta.minZ - (gz + 1.4)) < TOL
				and math.abs(pa.maxY - bnr.minY) < TOL and math.abs(pa.minY - (bnr.minY - 2.4)) < TOL and math.abs((pa.maxX - pa.minX) - 17.6) < TOL
				and math.abs(za.minY - 18.6) < TOL and math.abs(za.maxY - 29.8) < TOL and math.abs((za.maxX - za.minX) - 29.0) < TOL
				and math.abs(zt.minY - za.maxY) < TOL and math.abs((zt.maxX - zt.minX) - 29.0) < TOL
			and speedBb.Adornee == plate and speedBb.Parent == plate
			local spp = plate.CFrame.Position + speedBb.StudsOffset
			ok = ok and math.abs(speedBb.StudsOffset.X) < TOL and math.abs(speedBb.StudsOffset.Y) < TOL and math.abs(speedBb.StudsOffset.Z - 0.25) < TOL
				and math.abs((speedBb.StudsOffsetWorldSpace - speedBb.StudsOffset).Magnitude) < TOL
				and math.abs(spp.Y - 32.1) < TOL and math.abs(spp.Z - (pa.maxZ + 0.10)) < TOL
				and math.abs(speedBb.Size.X.Scale - 16.4) < TOL and math.abs(speedBb.Size.Y.Scale - 2.0) < TOL
			local zbb = zplate.CFrame.Position + zoneBb.StudsOffset
			ok = ok and zoneBb.Adornee == zplate
				and math.abs(zoneBb.StudsOffset.X) < TOL and math.abs(zoneBb.StudsOffset.Y) < TOL and math.abs(zoneBb.StudsOffset.Z - 0.30) < TOL
				and math.abs((zoneBb.StudsOffsetWorldSpace - zoneBb.StudsOffset).Magnitude) < TOL
				and math.abs(zbb.Y - 24.2) < TOL and math.abs(zbb.Z - (z0 + 0.65)) < TOL
				and math.abs(zoneBb.Size.X.Scale - 28.0) < TOL and math.abs(zoneBb.Size.Y.Scale - 10.4) < TOL
		end
		if ok then
			-- guard above counts the contact
		else
			contactBad += 1
			table.insert(badLines, tag .. ": stage 3 beam / billboard / plate alignment")
		end
	elseif appliedStage >= 1 then
		-- beam width flush with posts, anchor on the speed plate, label on the sign plate
		local beam = part(afterGame, gp .. "TopBeam")
		local postL = part(afterGame, gp .. "PostL")
		local postR = part(afterGame, gp .. "PostR")
		local anchor = part(afterGame, gp .. "SpeedReqAnchor")
		local zl = part(afterGame, WS .. "Zones.ZoneLabel_p" .. n)
		if beam ~= nil and postL ~= nil and postR ~= nil and anchor ~= nil and zl ~= nil then
			local bb = aabb(beam)
			local bl = aabb(postL)
			local br = aabb(postR)
			local glow = part(afterGame, gp .. "GateXBeamGlow")
			local gok = false
			if glow ~= nil then
				local ga = aabb(glow)
				gok = math.abs(ga.minY - bb.minY) < TOL and math.abs(ga.minZ - bb.maxZ) < TOL and math.abs((ga.maxX - ga.minX) - 155.6) < TOL
			end
			local ok = gok and math.abs(bb.minX - bl.minX) < TOL and math.abs(bb.maxX - br.maxX) < TOL
				and math.abs(anchor.CFrame.Position.Z - (gz + 1.0)) < TOL
				and math.abs(zl.CFrame.Position.Y + 2.2 - 24.2) < TOL
				and math.abs(zl.CFrame.Position.Z - z0) < TOL
			if appliedStage >= 2 then
				local plate = part(afterGame, gp .. "QcS2_GateSpeedPlate")
				local trim = part(afterGame, gp .. "QcS2_GateTopTrim")
				local zplate = part(afterGame, WS .. "Zones.QcS2_ZoneSignPlate_" .. n)
				if plate == nil or trim == nil or zplate == nil then
					ok = false
				else
					local pa = aabb(plate)
					local ta = aabb(trim)
					local za = aabb(zplate)
					ok = ok
						and math.abs(anchor.CFrame.Position.Z - (pa.maxZ + 0.10)) < TOL
						and math.abs(anchor.CFrame.Position.Y - 32.1) < TOL
						and math.abs(ta.maxZ - (gz + 1.5)) < TOL
						and math.abs(ta.minZ - (gz + 1.4)) < TOL
						and math.abs(za.minY - 19.0) < TOL
						and zl.CFrame.Position.Y + 2.2 <= za.maxY and zl.CFrame.Position.Y + 2.2 >= za.minY
				end
			end
			if ok then
				contactTotal += 1
			else
				contactBad += 1
				contactTotal += 1
				table.insert(badLines, tag .. ": beam / anchor / plate alignment")
			end
		end
	end
end

-- spawn sign frame
checkContact(afterGame, SPAWN .. ".QcS2_SpawnRailE", SPAWN .. ".SpawnFrame_PostNE", 0, "spawn")
checkContact(afterGame, SPAWN .. ".QcS2_SpawnRailW", SPAWN .. ".SpawnFrame_PostNW", 0, "spawn")
checkContact(afterGame, SPAWN .. ".QcS2_SpawnHeaderGlow", SPAWN .. ".SpawnFrame_Header", 0, "spawn")
checkContact(afterGame, SPAWN .. ".SpawnFrame_PostNW", 16.16, 0, "spawn")
checkContact(afterGame, SPAWN .. ".SpawnFrame_Header", SPAWN .. ".SpawnFrame_PostSW", 0, "spawn header on posts")

if appliedStage >= 1 then
	if contactBad > 0 then
		for i = 1, math.min(#badLines, 12) do
			table.insert(lines, "      " .. badLines[i])
		end
	end
	check(contactBad == 0, string.format("%s: contact invariants %d/%d (bottom on support or documented hover, XZ overlap, tolerance %.2f)", wantStage, contactTotal - contactBad, contactTotal, TOL))
end

-- ===== 6. pending / stage 1 defect presence (failing-first pinning) =====
-- Each defect returns true when the OLD problem is still in the place. Stage 1 defects must be gone
-- after stage 1; stage 2 defects must be gone after stage 2.
local function pos(path: string): any
	return part(afterGame, path).CFrame.Position
end
local function rb(path: string): { number }
	return Qc.rgbOf(part(afterGame, path))
end
local defects: { any } = {
	{ stage = 1, label = "DaisStep1 stands as a 10-tall blade through the bowl and orb", fn = function()
		return part(afterGame, ALTAR .. ".DaisStep1").Size.X > 5
	end },
	{ stage = 1, label = "helper beacon floats above the Board", fn = function()
		return aabb(part(afterGame, STATIONS .. ".HelperBeacon.HelperBeacon")).minY - aabb(part(afterGame, HELPER .. ".Board")).maxY > 0.1
	end },
	{ stage = 1, label = "altar bowl floats 2.55 above the dais top 16.76", fn = function()
		return aabb(part(afterGame, ALTAR .. ".AltarBowl")).minY - 16.76 > 0.1
	end },
	{ stage = 1, label = "crystal orb floats above the bowl", fn = function()
		return aabb(part(afterGame, ALTAR .. ".CrystalOrb")).minY - aabb(part(afterGame, ALTAR .. ".AltarBowl")).maxY > 0.5
	end },
	{ stage = 1, label = "altar flames float 9.5 above ground", fn = function()
		return aabb(part(afterGame, STATIONS .. ".AltarFlames.AltarFlame_L")).minY - aabb(part(afterGame, ALTAR .. ".DaisStep1")).maxY > 0.1
	end },
	{ stage = 1, label = "altar sign anchor is bare at y 30.2", fn = function()
		return pos(ALTAR .. ".AltarSignAnchor").Y > 28
	end },
	{ stage = 1, label = "upgrade screen off-axis from the post", fn = function()
		return math.abs(pos(UPGRADE .. ".BoardScreen").X - pos(UPGRADE .. ".BoardPost").X) > 0.05
	end },
	{ stage = 1, label = "upgrade post sunk 0.06 in the pad", fn = function()
		return aabb(part(afterGame, UPGRADE .. ".BoardPost")).minY < 16.16 - 0.01
	end },
	{ stage = 1, label = "upgrade sign anchor floats at y 29.4", fn = function()
		return pos(UPGRADE .. ".BoardSign").Y > 27
	end },
	{ stage = 1, label = "side strip sits 0.11 inside the deck top, hidden (plot 1)", fn = function()
		return aabb(part(afterGame, PLOT_ROOT .. "1.Treadmill.SideStripL")).minY < aabb(part(afterGame, PLOT_ROOT .. "1.Treadmill.TreadmillDeck")).maxY - 0.02
	end },
	{ stage = 1, label = "step ring inner disc sits 0.03 inside the ring glow top (plot 1)", fn = function()
		return aabb(part(afterGame, PLOT_ROOT .. "1.SpeedRing.RingInner")).minY < aabb(part(afterGame, PLOT_ROOT .. "1.SpeedRing.RingGlow")).maxY - 0.005
	end },
	{ stage = 1, label = "plot fence rail floats 0.73 above the pad (plot 1)", fn = function()
		return aabb(part(afterGame, PLOT_ROOT .. "1.PerfV81_FenceRail_Plot1_1")).minY - 16.60 > 0.1
	end },
	{ stage = 1, label = "plot board posts float over the yard floor (plot 1)", fn = function()
		return aabb(part(afterGame, PLOT_ROOT .. "1.BoardPost")).minY - 16.10 > 0.1
	end },
	{ stage = 1, label = "plot board top overlaps the board top edge (plot 1)", fn = function()
		return math.abs(aabb(part(afterGame, PLOT_ROOT .. "1.BoardTop")).minY - aabb(part(afterGame, PLOT_ROOT .. "1.Board")).maxY) > 0.01
	end },
	{ stage = 1, label = "hatch ring sunk 0.005 in the pad and overlapping (plot 1)", fn = function()
		local p = part(afterGame, PLOT_ROOT .. "1.HatchPadRing_1")
		local q = part(afterGame, PLOT_ROOT .. "1.HatchPadRing_2")
		return aabb(p).minY < 16.60 - 0.002 or p.Size.X > 2.4 or (p.CFrame.Position - q.CFrame.Position).Magnitude < 2.37
	end },
	{ stage = 1, label = "gate posts sunk 0.10 in the ground (gate 1)", fn = function()
		return aabb(part(afterGame, WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart.PostL")).minY < 16.20 - 0.01
	end },
	{ stage = 1, label = "gate orbs float 0.30 over the caps (gate 1)", fn = function()
		local g = WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart."
		return aabb(part(afterGame, g .. "GateXOrbL")).minY - aabb(part(afterGame, g .. "GateXCapL")).maxY > 0.1
	end },
	{ stage = 1, label = "gate top beam overhangs the posts (168 wide)", fn = function()
		return part(afterGame, WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart.TopBeam").Size.X > 162.5
	end },
	{ stage = 1, label = "gate banner hangs 0.20 below the beam", fn = function()
		local g = WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart."
		return math.abs(aabb(part(afterGame, g .. "Banner")).maxY - aabb(part(afterGame, g .. "TopBeam")).minY) > 0.05
	end },
	{ stage = 1, label = "gate beam glow sits inside the solid beam", fn = function()
		local g = WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart."
		return math.abs(pos(g .. "GateXBeamGlow").Z - pos(g .. "TopBeam").Z) < 0.05
	end },
	{ stage = 1, label = "gate speed label floats bare at y 31 (gate 1)", fn = function()
		local a = part(afterGame, WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart.SpeedReqAnchor")
		return a ~= nil and a.CFrame.Position.Y < 32
	end },
	-- stage 2 defects
	{ stage = 2, label = "helper counter top is ice white (off palette)", fn = function()
		local c = rb(HELPER .. ".CounterTop")
		return c[1] > 200 and c[2] > 200 and c[3] > 200
	end },
	{ stage = 2, label = "plot fence rail is ice white (off palette)", fn = function()
		local c = rb(PLOT_ROOT .. "1.PerfV81_FenceRail_Plot1_1")
		return c[1] > 200 and c[2] > 200 and c[3] > 200
	end },
	{ stage = 2, label = "fence caps are not Neon (plot 1)", fn = function()
		return Qc.materialName(part(afterGame, PLOT_ROOT .. "1.FenceCap_1")) ~= "Neon"
	end },
	{ stage = 2, label = "plot paper board is not Neon (plot 1)", fn = function()
		return Qc.materialName(part(afterGame, PLOT_ROOT .. "1.BoardTop")) ~= "Neon"
	end },
	{ stage = 2, label = "divider path is off-palette slate", fn = function()
		local c = rb(WS .. "SectionsV78.PlotRow.PlotDividers.DividerPath_1")
		return not (c[1] == 20 and c[2] == 44 and c[3] == 86)
	end },
	{ stage = 2, label = "gate posts are off-palette #1c4a94 (gate 1)", fn = function()
		local c = rb(WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart.PostL")
		return not (c[1] == 20 and c[2] == 44 and c[3] == 86)
	end },
	{ stage = 2, label = "helper stand has no canopy or frame (8 trim parts missing)", fn = function()
		return Qc.resolve(afterGame, HELPER .. ".QcS2_StandRoof") == nil
	end },
	{ stage = 2, label = "altar sign has no plate or posts", fn = function()
		return Qc.resolve(afterGame, ALTAR .. ".QcS2_AltarSignPlate") == nil
	end },
	{ stage = 2, label = "upgrade board has no frame bars", fn = function()
		return Qc.resolve(afterGame, UPGRADE .. ".QcS2_UpgradeFrameL") == nil
	end },
	{ stage = 2, label = "treadmill has no console (plot 1)", fn = function()
		return Qc.resolve(afterGame, PLOT_ROOT .. "1.Treadmill.QcS2_TreadmillConsolePost") == nil
	end },
	{ stage = 2, label = "gate has no speed plate or lintel trim (gate 1)", fn = function()
		return Qc.resolve(afterGame, WS .. "Gates.ZoneGate_1_The_Sound_of_Your_Heart.QcS2_GateSpeedPlate") == nil
	end },
	{ stage = 2, label = "zone sign is a bare billboard with no plate or posts", fn = function()
		return Qc.resolve(afterGame, WS .. "Zones.QcS2_ZoneSignPlate_1") == nil
	end },
	{ stage = 2, label = "spawn frame has open sides and no header glow", fn = function()
		return Qc.resolve(afterGame, SPAWN .. ".QcS2_SpawnRailE") == nil
	end },
}
local s1DefectCount = 0
for _, d in ipairs(defects) do
	if d.stage == 1 then
		s1DefectCount += 1
	end
end
local defectsPresent, defectsExpected = 0, 0
local defectBad: { string } = {}
for _, d in ipairs(defects) do
	local present = d.fn()
	if d.stage > appliedStage then
		defectsExpected += 1
		if present then
			defectsPresent += 1
		else
			table.insert(defectBad, "expected defect gone too early: " .. d.label)
		end
	else
		if present then
			table.insert(defectBad, "defect still present: " .. d.label)
		end
	end
end
if #defectBad > 0 then
	for i = 1, math.min(#defectBad, 12) do
		table.insert(lines, "      " .. defectBad[i])
	end
end
if appliedStage == 0 then
	check(#defectBad == 0 and defectsPresent == #defects, string.format("pending: all %d audit defects are still present (%d/%d), so the baseline matches the audit", #defects, defectsPresent, #defects))
else
	check(#defectBad == 0, string.format("%s: %d audit defects gone (stage 1: %d, stage 2: %d); remaining expected for later stages: %d", wantStage, #defects - defectsExpected, s1DefectCount, #defects - s1DefectCount, defectsExpected))
end

-- ===== 7. rollback manifest (informational) =====
local rbPath = flag("--rollback-file") or (DEV .. "rollback_qcstationsv81.json")
if isFile(rbPath) then
	local okRb, rb = pcall(function()
		return PlaceV81.readJson(rbPath)
	end)
	if okRb and type(rb) == "table" then
		local nParts = #(rb.parts or {})
		local nAdds = #(rb.adds or {})
		local nScripts = #(rb.scripts or {})
		local uniqueAdds: { [string]: boolean } = {}
		local uniqueCount = 0
		for _, path in ipairs(rb.adds or {}) do
			if not uniqueAdds[path] then
				uniqueAdds[path] = true
				uniqueCount += 1
			end
		end
		if appliedStage == 2 then
			check(rb.version == Qc.MarkerS2Value and nParts > 0 and nAdds == #spec.stage2.adds and uniqueCount == nAdds and nScripts == 0,
				string.format("rollback manifest %s: %s, %d part snapshots, %d added parts, 0 script sources", rbPath, tostring(rb.version), nParts, nAdds))
		else
			note(string.format("rollback manifest %s present from an earlier apply (%d part snapshots, %d added parts, %d script source)", rbPath, nParts, nAdds, nScripts))
		end
	else
		note("rollback manifest not read: " .. rbPath)
	end
else
	note("no rollback manifest at " .. rbPath .. " (created by apply --apply)")
end
if stage3on then
	-- ===== 7b. stage 3: phone legibility, locked words, Front/Back parity, rollback manifest =====
	local L = Qc.legibility(afterGame, spec)
	local matched, specOk = 0, 0
	local minRatio, minId, minCap, minNeed = 999, "", 0, 0
	for i, r in ipairs(L.rows) do
		local sr = spec.stage3.legibility[i]
		if sr ~= nil and sr.id == r.id and r.text == sr.text then
			matched += 1
			if math.abs(r.cap - sr.after) <= 0.2 then
				specOk += 1
			end
		end
		local ratio = r.cap / r.need
		if ratio < minRatio then
			minRatio, minId, minCap, minNeed = ratio, r.id, r.cap, r.need
		end
	end
	check(L.total == 64 and L.below == 0 and matched == 64 and specOk == 64,
		string.format("state=stage3: phone legibility %d/%d text lines pass at 11 studs, eye 5.0 (0 below; weakest %s at %.1f pt vs need %.0f pt); caps match the spec", L.total - L.below, L.total, minId, minCap, minNeed))
	local rbS3File = flag("--rollback-stage3-file") or (DEV .. "rollback_stage3_qcstationsv81.json")
	local reverted: any = nil
	local rb3Manifest: any = nil
	if isFile(rbS3File) then
		local okRb, rb3 = pcall(function()
			return PlaceV81.readJson(rbS3File)
		end)
		if okRb and type(rb3) == "table" and rb3.version == Qc.MarkerS3Value then
			rb3Manifest = rb3
			local copy = roblox.deserializePlace(roblox.serializePlace(afterGame))
			for _, rec in ipairs(rb3.parts or {}) do
				Qc.restorePart(copy, rec)
			end
			for _, rec in ipairs(rb3.removed or {}) do
				Qc.recreateRemoved(copy, rec)
			end
			local guiOk = true
			for _, rec in ipairs(rb3.guis or {}) do
				local inst = Qc.resolveGui(copy, { path = rec.path, altPath = rec.altPath, className = rec.className, face = rec.face, text = rec.text })
				if inst == nil then
					guiOk = false
					break
				end
				for prop, want in pairs(rec.props) do
					if not Qc.writeGuiProp(copy, inst, prop, want) then
						guiOk = false
					end
				end
			end
			if guiOk then
				copy:GetService("ReplicatedStorage"):SetAttribute(Qc.MarkerS3, nil)
				reverted = copy
			end
		end
	end
	if reverted ~= nil then
		local Lb = Qc.legibility(reverted, spec)
		check(Qc.stateOf(reverted) == "applied" and Lb.total == 64 and Lb.below == spec.stage3.legibilityBeforeBelow,
			string.format("state=stage3: the 0.103.0 copy rebuilt from the stage-3 rollback manifest has %d of %d lines below threshold (state=applied), the applied place has %d: the polish is what fixes the sign text", Lb.below, Lb.total, L.below))
	else
		check(false, "stage 3 rollback manifest missing or incomplete: " .. rbS3File)
	end
	-- locked words: the multiset of TextLabel / TextButton Text is identical to the pre-pass baseline
	local function textCounts(g: any): (any, number)
		local t: { [string]: number } = {}
		local n = 0
		for _, d in ipairs(g:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				n += 1
				local k = d.Text
				t[k] = (t[k] or 0) + 1
			end
		end
		return t, n
	end
	local bt, bn = textCounts(baseGame)
	local at, an = textCounts(afterGame)
	local textDiff = 0
	for k, v in pairs(bt) do
		if (at[k] or 0) ~= v then
			textDiff += 1
			table.insert(lines, "      stage 3 text count differs: [" .. k .. "] " .. v .. " -> " .. tostring(at[k] or 0))
		end
	end
	for k, v in pairs(at) do
		if bt[k] == nil then
			textDiff += 1
			table.insert(lines, "      stage 3 new text: [" .. k .. "]")
		end
	end
	check(bn == an and textDiff == 0, string.format("state=stage3: locked words kept, %d of %d TextLabel/TextButton strings identical to the pre-pass baseline (0 Text edits)", an, bn))
	-- Front / Back label pairs carry the same values (gate banners, spawn header, helper board)
	local pairBad, frontEdits = 0, 0
	for _, ed in ipairs(spec.stage3.guiEdits) do
		if ed.face == "Front" then
			frontEdits += 1
			local front = Qc.resolveGui(afterGame, ed)
			local back = Qc.resolveGui(afterGame, { path = ed.path, className = ed.className, face = "Back", text = ed.text })
			if front == nil or back == nil then
				pairBad += 1
			else
				for prop, want in pairs(ed.props) do
					local gf = Qc.readGuiProp(afterGame, front, prop)
					local gb = Qc.readGuiProp(afterGame, back, prop)
					if not Qc.guiPropMatches(want.kind, gf, want) or not Qc.guiPropMatches(want.kind, gb, want) then
						pairBad += 1
						break
					end
				end
			end
		end
	end
	check(pairBad == 0, string.format("state=stage3: %d Front / Back label pairs carry the same target values (0 mismatches across %d GUI edits)", frontEdits, #spec.stage3.guiEdits))
	if rb3Manifest ~= nil then
		local rb3 = rb3Manifest
		check(rb3.version == Qc.MarkerS3Value and #(rb3.parts or {}) == #spec.stage3.partEdits and #(rb3.guis or {}) == #spec.stage3.guiEdits and #(rb3.removed or {}) == #spec.stage3.removes and #(rb3.removes or {}) == #spec.stage3.removes and #(rb3.adds or {}) == 0 and #(rb3.scripts or {}) == 0,
			string.format("stage 3 rollback manifest %s: %s, %d part snapshots, %d GUI anchors, %d removed anchors, 0 added parts, 0 scripts", rbS3File, tostring(rb3.version), #(rb3.parts or {}), #(rb3.guis or {}), #(rb3.removed or {})))
		if #(rb3.guis or {}) > 0 then
			local sample = rb3.guis[1]
			local nProps = 0
			for _ in pairs(sample.props or {}) do
				nProps += 1
			end
			note(string.format("stage 3 rollback manifest first GUI anchor: %s (%d props recorded)", tostring(sample.path), nProps))
		end
	end
end

-- ===== 8. summary =====

local summary = string.format("QC STATIONS V81 CHECK: %s (%d passed, %d failed, state=%s)", if failed == 0 then "PASS" else "FAIL", passed, failed, state)
table.insert(lines, "")
table.insert(lines, string.format("SUMMARY: state=%s, workspace parts %d, total %d, proxies %d of %d, stage 1 %d/%d, stage 2 %d/%d, new parts %d/%d, contacts %d/%d, GameConfig.Version %s unchanged",
	state, afterBudget.workspaceParts, afterBudget.partsTotal, afterBudget.drawCallProxies, CAP,
	#spec.stage1.partEdits - #s1.pending, #spec.stage1.partEdits, #spec.stage2.partEdits - #s2.pending, #spec.stage2.partEdits,
	#spec.stage2.adds - #ad.missing, #spec.stage2.adds, contactTotal - contactBad, contactTotal, versionLine))
table.insert(lines, summary)
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
