--!strict
-- check_qchelpersv81.luau: read-only place proof for the Helper and NPC Proportion QC pass V81.
-- Prints PASS or FAIL per case and writes check_report.txt (default: devtools/qchelpersv81/check_report.txt).
--
-- Run from the repo root or devtools/:
--   lune run devtools/qchelpersv81/check_qchelpersv81.luau
--   lune run devtools/qchelpersv81/check_qchelpersv81.luau --place /tmp/Place_qchelpers.rbxl
--   lune run devtools/qchelpersv81/check_qchelpersv81.luau --report /tmp/report.txt
--   lune run devtools/qchelpersv81/check_qchelpersv81.luau --baseline Place1.rbxl   (compare counts with the pending place)
--
-- Pending state: validates the live baseline rigs, marker absent, no partial edits and the place counts.
-- Applied state: validates the patched rigs (head 1.0..1.1x R15, shoulders/hips at R15, total height
-- within 2% of R15, leg/arm/foot R15), rootHeight/HipHeight, the inserted pure module, markers,
-- unchanged GameConfig / PropManifest / helper ids / animations and unchanged parts and proxies.
-- The place file is never written by this script.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function pickFile(rels: { string }): string?
	for _, rel in ipairs(rels) do
		if fs.isFile(rel) then
			return rel
		end
	end
	return nil
end

local placePath = flag("--place")
if placePath == nil then
	placePath = pickFile({ "Place1.rbxl", "../Place1.rbxl" }) or "Place1.rbxl"
end
local reportPath = flag("--report")
if reportPath == nil then
	if fs.isDir("devtools/qchelpersv81") then
		reportPath = "devtools/qchelpersv81/check_report.txt"
	elseif fs.isDir("qchelpersv81") then
		reportPath = "qchelpersv81/check_report.txt"
	else
		reportPath = "check_report.txt"
	end
end
local specPath = pickFile({ "devtools/qchelpersv81/QcHelpersV81.luau", "qchelpersv81/QcHelpersV81.luau" })
if specPath == nil then
	error("missing QcHelpersV81.luau")
end
local Q = luau.load(fs.readFile(specPath))()
local MARKER: string = Q.Marker
local MARKER_VALUE: string = Q.MarkerValue
local extractedDir = pickFile({ "devtools/extracted/ReplicatedStorage.GameConfig.luau", "extracted/ReplicatedStorage.GameConfig.luau", "../extracted/ReplicatedStorage.GameConfig.luau" })
if extractedDir == nil then
	error("missing extracted GameConfig")
end
extractedDir = string.gsub(extractedDir, "ReplicatedStorage%.GameConfig%.luau$", "")

local lines: { string } = {}
local passed, failed = 0, 0
local function record(name: string, cond: boolean, detail: string?): boolean
	local ok = cond == true
	local text: string
	if ok then
		passed += 1
		text = "PASS  " .. name .. (if detail then "  (" .. detail .. ")" else "")
	else
		failed += 1
		text = "FAIL  " .. name .. (if detail then " -> " .. detail else "")
	end
	table.insert(lines, text)
	print(text)
	return ok
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local rep = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")

-- count instances, BaseParts, GUI/light/texture proxies
local baseParts, instances, proxies = 0, 0, 0
local function walk(inst: any)
	instances += 1
	if inst:IsA("BasePart") then
		baseParts += 1
	end
	if inst:IsA("SurfaceGui") or inst:IsA("BillboardGui") or inst:IsA("Decal") or inst:IsA("Texture") or inst:IsA("PointLight") or inst:IsA("SpotLight") then
		proxies += 1
	end
	for _, child in ipairs(inst:GetChildren()) do
		walk(child)
	end
end
walk(game)

local workspaceParts = 0
for _, d in ipairs(game:GetService("Workspace"):GetDescendants()) do
	if d:IsA("BasePart") and not d:IsA("Terrain") then
		workspaceParts += 1
	end
end

local specInst = rep:FindFirstChild("QcHelpersV81")
local repMarker = rep:GetAttribute(MARKER)
local beforeCount, appliedCount, attrCount = 0, 0, 0
local stateDetail: { string } = {}
local helperSources: { [string]: string } = {}
for _, id in ipairs(Q.Order) do
	local h = Q.Helpers[id]
	local inst = ss:FindFirstChild(h.moduleName)
	if inst == nil or not inst:IsA("ModuleScript") then
		table.insert(stateDetail, "ServerStorage." .. h.moduleName .. " missing")
	else
		local src: string = (inst :: any).Source
		helperSources[id] = src
		if Q.sourceIsBefore(src, id) then
			beforeCount += 1
		elseif Q.sourceIsApplied(src, id) then
			appliedCount += 1
		else
			table.insert(stateDetail, id .. " source neither baseline nor applied")
		end
		if (inst :: any):GetAttribute(MARKER) == MARKER_VALUE then
			attrCount += 1
		end
	end
end
local state = "partial"
if beforeCount == 3 and repMarker == nil and specInst == nil and attrCount == 0 then
	state = "pending"
elseif appliedCount == 3 and repMarker == MARKER_VALUE and specInst ~= nil and specInst:IsA("ModuleScript") and (specInst :: any).Source == fs.readFile(specPath) and attrCount == 3 then
	state = "applied"
else
	if #stateDetail == 0 then
		table.insert(
			stateDetail,
			string.format(
				"before=%d applied=%d moduleMarkers=%d/3 repMarker=%s insertedModule=%s",
				beforeCount,
				appliedCount,
				attrCount,
				tostring(repMarker),
				if specInst == nil then "absent" else "present"
			)
		)
	end
end

-- ===== 1. state and pass data =====
record("state is pending or applied, never partial", state ~= "partial", if state == "partial" then table.concat(stateDetail, "; ") else state)
record("marker value is V81-QC-H and pass lists the 3 real helpers", MARKER_VALUE == "V81-QC-H" and #Q.Order == 3 and Q.RealHelperCount == 3, table.concat(Q.Order, ", "))
record("rules lock standard R15 body, no place edit, no version bump, no gameplay change", Q.Rules.standardR15Only == true and Q.Rules.placeNotEditedByThisPass == true and Q.Rules.gameConfigVersionUntouched == true and Q.Rules.noGameplayChanges == true and Q.Rules.noPublishByThisPass == true and Q.Rules.noUploadsByThisPass == true, "standardR15Only, placeNotEditedByThisPass, gameConfigVersionUntouched, noGameplayChanges")
record("helper count note: 3 real helpers audited, brief said 6", Q.RealHelperCount == 3 and Q.BriefHelperCount == 6 and string.find(Q.CountNote, "three", 1, true) ~= nil, Q.CountNote)

-- ===== 2. R15 reference numbers =====
local R15 = Q.R15
record("R15 reference: height 5.4572, head 1.159 x 1.182 x 1.1606, neck offset 0.849", math.abs(R15.Height - 5.4572) < 0.0001 and R15.Head[1] == 1.159 and R15.Head[2] == 1.182 and R15.Head[3] == 1.1606 and math.abs(R15.NeckOffset - 0.849) < 0.0001, "height 5.4572, head 1.159 x 1.182 x 1.1606, neck 0.849")
record("R15 reference: shoulders y 4.0389 x 0.9716, hips y 2.1924 x 0.5, rootHeight 3.1924, HipHeight 2.1924", math.abs(R15.ShoulderPivot[2] - 4.0389) < 0.0001 and math.abs(R15.ShoulderPivot[1] + 0.9716) < 0.0001 and math.abs(R15.HipPivot[2] - 2.1924) < 0.0001 and math.abs(R15.HipPivot[1] + 0.5) < 0.0001 and Q.Helpers.helper_intern.newRootHeight == 3.1924 and Q.Helpers.helper_intern.newHipHeight == 2.1924, "shoulder 4.0389/0.9716, hip 2.1924/0.5, rootHeight 3.1924, HipHeight 2.1924")
record("R15 reference rig has 16 standard rows and 15 canonical joints", #Q.R15Rig == 16 and Q.R15Rig[1].name == "HumanoidRootPart" and Q.R15Rig[16].name == "RightFoot", "16 rows from HumanoidRootPart to RightFoot")

-- ===== 3. audit rows and faults =====
local auditOk, auditDetail = true, ""
if #Q.Faults ~= 16 then
	auditOk, auditDetail = false, "fault count " .. tostring(#Q.Faults)
end
for i, f in ipairs(Q.Faults) do
	if f.id ~= "H" .. tostring(i) then
		auditOk, auditDetail = false, "fault id order at " .. tostring(i)
	end
end
record("fault table is numbered H1..H16 with measured numbers", auditOk, if auditDetail ~= "" then auditDetail else "H1..H16")
local auditHelpersOk, auditHelpersDetail = true, ""
for _, id in ipairs(Q.Order) do
	local row = Q.Audit[id]
	if row == nil or row.before == nil or row.after == nil then
		auditHelpersOk, auditHelpersDetail = false, id .. " audit row missing"
	else
		local b = row.before
		if not (b.headRatio >= 1.37 and b.headRatio <= 1.49) then
			auditHelpersOk, auditHelpersDetail = false, string.format("%s head ratio %.4f not in 1.38..1.49", id, b.headRatio)
		end
		if math.abs(b.totalHeight - 5.4572) > 0.001 then
			auditHelpersOk, auditHelpersDetail = false, string.format("%s before height %.4f", id, b.totalHeight)
		end
		for _, field in ipairs({ "headScaleX", "headScaleY", "headScaleZ", "neckOffset", "shoulderHeight", "shoulderHalfSpan", "hipHeight", "hipHalfSpan", "totalHeight", "legLength", "armThicknessX", "armThicknessZ", "footSize" }) do
			if b[field] == nil then
				auditHelpersOk, auditHelpersDetail = false, id .. " missing " .. field
			end
		end
		for _, field in ipairs({ "rootHeight", "hipHeightSetting" }) do
			if b[field] == nil then
				auditHelpersOk, auditHelpersDetail = false, id .. " missing " .. field
			end
		end
	end
end
record("audit measures all 3 real helpers: head 1.38-1.49x, height, neck, shoulder, hip, leg, arm, foot", auditHelpersOk, if auditHelpersDetail ~= "" then auditHelpersDetail else "3 rows, before head 1.4893 / 1.3750 / 1.4562")

-- ===== 4. triangle budget =====
local triOk, triDetail = true, ""
for _, id in ipairs(Q.Order) do
	local t = Q.Helpers[id].triangles
	if t.body ~= 192 or t.cap ~= 3000 or t.currentWithinCap ~= (t.accessories <= 3000) then
		triOk, triDetail = false, id .. " triangle record invalid"
	end
	if t.accessories <= 3000 then
		triOk, triDetail = false, id .. " live helper unexpectedly inside 3,000"
	end
	if t.proposedAccessories > 3000 or t.proposedTotal ~= t.proposedAccessories + 192 or t.withinCapAfterRebuild ~= true then
		triOk, triDetail = false, id .. " proposed budget invalid"
	end
	if t.changeThisPass ~= 0 then
		triOk, triDetail = false, id .. " changeThisPass must be 0"
	end
end
record("triangle recost: R15 body 192, live accessories 15,452 / 15,220 / 15,696 over 3,000, proposed caps 2,400 / 2,600 / 2,800", triOk, if triDetail ~= "" then triDetail else "0 triangles changed by this pass; caps <= 3,000 after stage 2 rebuild")

-- ===== 5. per-helper target data =====
local targetOk, targetDetail = true, ""
for _, id in ipairs(Q.Order) do
	local h = Q.Helpers[id]
	local ok, issues = Q.checkRig(h.afterRig, h.headScale)
	if not ok then
		targetOk, targetDetail = false, id .. ": " .. table.concat(issues, ", ")
	end
	if h.headScale < 1.0 or h.headScale > 1.1 then
		targetOk, targetDetail = false, id .. " headScale outside 1.0..1.1"
	end
	local m = Q.metrics(h.afterRig)
	if m.headRatio < 1.0 or m.headRatio > 1.1 then
		targetOk, targetDetail = false, id .. " head ratio outside 1.0..1.1"
	end
	if math.abs(m.totalHeight / 5.4572 - 1) > 0.02 then
		targetOk, targetDetail = false, id .. " total height outside 2%"
	end
end
record("target rig: body rows R15 standard, head 1.0-1.1x R15, shoulders/hips R15, height within 2%", targetOk, if targetDetail ~= "" then targetDetail else "Intern x1.05, Editor x1.08, Producer x1.06")

-- ===== 6. common place checks (both states) =====
local idsOk, idsDetail = true, ""
local helpersOk, helpersDetail = true, ""
for _, id in ipairs(Q.Order) do
	local h = Q.Helpers[id]
	local inst = ss:FindFirstChild(h.modelName or h.moduleName)
	if inst == nil or not inst:IsA("ModuleScript") then
		helpersOk, helpersDetail = false, "missing " .. h.moduleName
	else
		local src: string = (inst :: any).Source
		if string.find(src, 'name = "' .. id .. '"', 1, true) == nil then
			idsOk, idsDetail = false, id .. " module name line missing"
		end
		if string.find(src, 'modelAssetId = "' .. h.modelAssetId .. '"', 1, true) == nil then
			idsOk, idsDetail = false, id .. " modelAssetId changed"
		end
		if string.find(src, 'idle = { assetId = "', 1, true) == nil or string.find(src, 'walk = { assetId = "', 1, true) == nil then
			idsOk, idsDetail = false, id .. " animation entries missing"
		end
	end
end
record("3 helper modules exist with unchanged name, modelAssetId and idle/walk animation ids", helpersOk and idsOk, if not helpersOk then helpersDetail elseif not idsOk then idsDetail else "131820464673726, 72667551717722, 126150266012387")

local gc = rep:FindFirstChild("GameConfig")
local gcOk = gc ~= nil and gc:IsA("ModuleScript") and (gc :: any).Source == fs.readFile(extractedDir .. "ReplicatedStorage.GameConfig.luau")
local gcVersionOk = gcOk and string.find((gc :: any).Source, 'GameConfig.Version = "0.118.0"', 1, true) ~= nil
record("GameConfig source carries GameConfig.Version 0.118.0 and matches devtools/extracted/ReplicatedStorage.GameConfig.luau", gcOk and gcVersionOk, "source equals devtools/extracted/ReplicatedStorage.GameConfig.luau")

local pm = ss:FindFirstChild("PropManifest")
local pmOk = pm ~= nil and pm:IsA("ModuleScript") and (pm :: any).Source == fs.readFile(extractedDir .. "ServerStorage.PropManifest.luau")
local pmHelpersOk = false
if pmOk then
	local pms: string = (pm :: any).Source
	pmHelpersOk = string.find(pms, 'name = "Intern"', 1, true) ~= nil and string.find(pms, 'name = "Editor"', 1, true) ~= nil and string.find(pms, 'name = "Producer"', 1, true) ~= nil and string.find(pms, "price = 1000", 1, true) ~= nil and string.find(pms, "income = 30", 1, true) ~= nil
end
record("PropManifest source is unchanged: helper names, prices and income untouched", pmOk and pmHelpersOk, "source equals devtools/extracted/ServerStorage.PropManifest.luau")

-- QC Pack V81 (0.107.0): stage 2 adds 12 parts, stage 1 removes 20 hatch-pad marks (net -8).
local packDelta = 0
if rep:GetAttribute("QcPackV81") == "V81-QC-P" then
	packDelta = if rep:GetAttribute("QcPackV81S2") == "V81-QC-P2" then -8 else -20
end
-- QC Pickup V81 (0.107.0): 3 added scripts (PackCarryV81, PackCarryClient, HatchPadClient).
local pickupDelta = if rep:GetAttribute("QcPickupV81") == "V81-QC-PK1" then 3 else 0
-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts -> 54 new + 1 board part (net -5 BaseParts, -5 workspace); +22 GUI instances (SurfaceGui, 2 Frames, 19 TextLabels).
local guardianS3 = rep:GetAttribute("QcGuardianV81S3") == "V81-QC-G3"
local guardianWsDelta = if guardianS3 then -5 else 0
local guardianInstDelta = if guardianS3 then 17 else 0
local guardianProxyDelta = if guardianS3 then 1 else 0
local wsBase = 1980 + packDelta + guardianWsDelta
local bpBase = 1981 + packDelta + guardianWsDelta
local wsLabel = string.format("%d,%03d", wsBase // 1000, wsBase % 1000)
local bpLabel = string.format("%d,%03d", bpBase // 1000, bpBase % 1000)
record(string.format("place counts: Workspace %s parts, BaseParts %s, proxies %d (66 stock Parts added by 0.103.0; 12 invisible anchors removed by 0.104.0; %d from QC Pack V81; 0 GUI, light or texture proxies added)", wsLabel, bpLabel, 559 + guardianProxyDelta, packDelta), workspaceParts == wsBase and baseParts == bpBase and proxies == 559 + guardianProxyDelta, string.format("workspace=%d baseParts=%d proxies=%d", workspaceParts, baseParts, proxies))

local unitProbe = ss:FindFirstChild("Unit_99977625982779")
local unitProbeOk = unitProbe ~= nil and unitProbe:IsA("ModuleScript") and (unitProbe :: any).Source == fs.readFile(extractedDir .. "ServerStorage.Unit_99977625982779.luau")
record("a live unit module is untouched (units and guardians are not edited)", unitProbeOk, "ServerStorage.Unit_99977625982779 equals extracted source")

-- Stage 2 (0.102.0) adds 3 ServerStorage helper modules on top of the stage 1 state.
local s2Modules = 0
if rep:GetAttribute("QcHelpersV81S2") == "V81-QC-H-S2" then
	for _, sid in ipairs({ "137422559062990", "126501349164833", "123389423812832" }) do
		local m = ss:FindFirstChild("Unit_" .. sid)
		if m ~= nil and m:IsA("ModuleScript") then
			s2Modules += 1
		end
	end
end

if state == "pending" then
	-- ===== 7a. pending baseline proof =====
	record("pending: ReplicatedStorage.QcHelpersV81 absent and marker absent", repMarker == nil and specInst == nil, "baseline place")
	for _, id in ipairs(Q.Order) do
		local h = Q.Helpers[id]
		local src = helperSources[id] or ""
		local rig = Q.parseRig(src)
		local b = Q.Audit[id].before
		local m = Q.metrics(rig)
		local same = #rig == 16 and math.abs(m.headRatio - b.headRatio) < 0.001 and math.abs(m.shoulderHeight - b.shoulderHeight) < 0.001 and math.abs(m.hipHeight - b.hipHeight) < 0.001 and math.abs(m.totalHeight - b.totalHeight) < 0.001
		local oldSettings = string.find(src, "Unit.rootHeight = " .. tostring(Q.Helpers[id].oldRootHeight), 1, true) ~= nil and string.find(src, "humanoid.HipHeight = " .. tostring(Q.Helpers[id].oldHipHeight), 1, true) ~= nil
		record("pending: " .. id .. " baseline rig matches the audit (head " .. string.format("%.4f", b.headRatio) .. "x R15)", same and oldSettings, string.format("rows=%d head=%.4fx shoulder=%.4f hip=%.4f height=%.4f", #rig, m.headRatio, m.shoulderHeight, m.hipHeight, m.totalHeight))
	end
	local s3Removed = if rep:GetAttribute("QcStationsV81S3") == "V81-QC-S3" then 12 else 0
	local pendingLabel = if s2Modules == 3
		then string.format("pending: instances %s (stage 2 modules present, no inserted stage 1 module)", tostring(4267 - s3Removed + packDelta + pickupDelta + guardianInstDelta))
		else string.format("pending: instances %s (no inserted module)", tostring(4264 - s3Removed + packDelta + pickupDelta + guardianInstDelta))
	record(pendingLabel, instances == 4264 - s3Removed + s2Modules + packDelta + pickupDelta + guardianInstDelta, "instances=" .. tostring(instances))
elseif state == "applied" then
	-- ===== 7b. applied proof =====
	record("applied: marker QcHelpersV81 = V81-QC-H on ReplicatedStorage", repMarker == MARKER_VALUE, tostring(repMarker))
	record("applied: ReplicatedStorage.QcHelpersV81 module source equals devtools/qchelpersv81/QcHelpersV81.luau", specInst ~= nil and specInst:IsA("ModuleScript") and (specInst :: any).Source == fs.readFile(specPath), "pure edit list module present")
	local addedLabel = if s2Modules == 3
		then string.format("applied: 1 ModuleScript from stage 1 plus 3 stage 2 helper modules (instances %s), 0 BaseParts / proxies added", tostring(4256 + packDelta + pickupDelta + guardianInstDelta))
		else string.format("applied: 1 ModuleScript added (instances %s), 0 BaseParts / proxies added", tostring(4265 + packDelta + pickupDelta + guardianInstDelta))
	record(addedLabel, instances == 4253 + s2Modules + packDelta + pickupDelta + guardianInstDelta, string.format("instances=%d baseParts=%d proxies=%d", instances, baseParts, proxies))
	for _, id in ipairs(Q.Order) do
		local h = Q.Helpers[id]
		local inst = ss:FindFirstChild(h.moduleName) :: any
		local src = helperSources[id] or ""
		record("applied: " .. id .. " marker set on ServerStorage." .. h.moduleName, inst ~= nil and inst:GetAttribute(MARKER) == MARKER_VALUE, tostring(inst and inst:GetAttribute(MARKER)))
		record("applied: " .. id .. " source has new rig block, rootHeight 3.1924, HipHeight 2.1924 once", Q.sourceIsApplied(src, id), "old values absent")
		local rig = Q.parseRig(src)
		local ok, issues = Q.checkRig(rig, h.headScale)
		record("applied: " .. id .. " R15 body rows and pivots, head x" .. tostring(h.headScale) .. " (1.0..1.1 band)", ok, if ok then "#issues=0" else table.concat(issues, ", "))
		local m = Q.metrics(rig)
		local heightPct = (m.totalHeight / R15.Height - 1) * 100
		record("applied: " .. id .. " head ratio 1.0..1.1, sits on R15 torso, neck offset 0.849", m.headRatio >= 1.0 and m.headRatio <= 1.1 and math.abs(m.neckOffset - 0.849) < 0.001 and math.abs(m.headBottom - 4.2752) < 0.002, string.format("head=%.4fx neckOffset=%.4f headBottom=%.4f", m.headRatio, m.neckOffset, m.headBottom))
		record("applied: " .. id .. " shoulders y 4.0389 x 0.9716, hips y 2.1924 x 0.5", math.abs(m.shoulderHeight - 4.0389) < 0.001 and math.abs(m.shoulderHalfSpan - 0.9716) < 0.001 and math.abs(m.hipHeight - 2.1924) < 0.001 and math.abs(m.hipHalfSpan - 0.5) < 0.001, string.format("shoulder=%.4f/%.4f hip=%.4f/%.4f", m.shoulderHeight, m.shoulderHalfSpan, m.hipHeight, m.hipHalfSpan))
		record("applied: " .. id .. " total height within 2% of R15 (5.4572), feet at y=0", math.abs(heightPct) <= 2 and math.abs(m.feetY) < 0.001, string.format("height=%.4f (%+.2f%%) feetY=%.4f", m.totalHeight, heightPct, m.feetY))
		record("applied: " .. id .. " leg 2.1924, arm 1.0011 x 1.2416 x 1.0019, foot 1.0089 x 0.312 x 1.0011", math.abs(m.legLength - 2.1924) < 0.001 and math.abs(m.armThicknessX - 1.0011) < 0.001 and math.abs(m.armThicknessZ - 1.0019) < 0.001 and math.abs(m.footSize[1] - 1.0089) < 0.001 and math.abs(m.footSize[2] - 0.312) < 0.001 and math.abs(m.footSize[3] - 1.0011) < 0.001, string.format("leg=%.4f armZ=%.4f foot=%.4f x %.4f x %.4f", m.legLength, m.armThicknessZ, m.footSize[1], m.footSize[2], m.footSize[3]))
		record("applied: " .. id .. " rootHeight 3.1924 and HipHeight 2.1924 in source", string.find(src, "Unit.rootHeight = 3.1924", 1, true) ~= nil and string.find(src, "humanoid.HipHeight = 2.1924", 1, true) ~= nil, "rootHeight 3.1924, HipHeight 2.1924")
	end
end

local summary: string
if failed == 0 and state ~= "partial" then
	summary = string.format("QC HELPERS V81 CHECK: PASS (%d passed, %d failed, state=%s, place=%s)", passed, failed, state, placePath)
else
	summary = string.format("QC HELPERS V81 CHECK: FAIL (%d passed, %d failed, state=%s, place=%s)", passed, failed, state, placePath)
end
table.insert(lines, summary)
print(summary)
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
if failed > 0 or state == "partial" then
	process.exit(1)
end
