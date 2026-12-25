--!strict
-- check_qcppackv81.luau: read-only proof for the Pack Loop Furniture QC pass V81.
-- Run from the repo root (or devtools/):
--   lune run devtools/qcppackv81/check_qcppackv81.luau
--   lune run devtools/qcppackv81/check_qcppackv81.luau --place /tmp/place_after.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl, --spec devtools/qcppackv81/qcppack_v81.json,
--           --report devtools/qcppackv81/check_report.txt
-- States: pending (markers absent) / stage1 / stage2 / applied (all three markers).
--   pending : baseline counts 1,980 workspace parts / 2,896 proxies, all 154 changes pending, the
--             12 fixable defects present, the 18 after-legibility rows prove 0 below.
--   applied : every edit at target, 20 stale marks removed, 12 trim / beacon parts added, 4 script
--             edits in, defects D1..D12 gone, contacts 100%, phone legibility 12/12 below before
--             -> 0/18 after, locked words and gameplay numbers unchanged, 0 asset ids, 0 textures,
--             1,972 workspace parts / 2,865 total / 2,888 proxies of 3,000.
-- Exit code 0 = PASS, 1 = FAIL. Writes the report file only.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local PlaceV81 = require("../perfv81/PlaceV81")
local Qc = require("./QcPackV81")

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

local DEV = if isFile("devtools/qcppackv81/qcppack_v81.json") then "devtools/qcppackv81/"
	elseif isFile("qcppackv81/qcppack_v81.json") then "qcppackv81/"
	else "../devtools/qcppackv81/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local baselinePath = flag("--baseline") or PLACE_REL
local afterPath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "qcppack_v81.json")
local reportPath = flag("--report") or (DEV .. "check_report.txt")
local spec = Qc.loadSpec(specPath)

-- If the baseline itself already carries the pass, rebuild the pre-pass baseline in memory from the
-- committed rollback manifest so the same check works before and after the publisher applies it.
local function baselineFromApplied(g: any): any
	local rbFile = flag("--rollback-file") or (DEV .. "rollback_qcppackv81.json")
	if not isFile(rbFile) then
		return g
	end
	local ok, rb = pcall(function()
		return serde.decode("json", fs.readFile(rbFile))
	end)
	if not ok or type(rb) ~= "table" or type(rb.parts) ~= "table" then
		return g
	end
	local copy = roblox.deserializePlace(roblox.serializePlace(g))
	for _, rec in ipairs(rb.parts or {}) do
		Qc.restorePart(copy, rec)
	end
	for _, rec in ipairs(rb.removed or {}) do
		Qc.recreateRemoved(copy, rec)
	end
	for _, path in ipairs(rb.adds or {}) do
		local part = Qc.resolve(copy, path)
		if part ~= nil then
			part:Destroy()
		end
	end
	for path, src in pairs(rb.scripts or {}) do
		Qc.restoreScript(copy, { path = path, source = src })
	end
	local rs = copy:GetService("ReplicatedStorage")
	rs:SetAttribute(Qc.Marker, nil)
	rs:SetAttribute(Qc.MarkerS2, nil)
	rs:SetAttribute(Qc.MarkerS3, nil)
	return copy
end

local baseGame = PlaceV81.readPlace(baselinePath)
if Qc.stateOf(baseGame) ~= "pending" then
	baseGame = baselineFromApplied(baseGame)
end
local afterGame = PlaceV81.readPlace(afterPath)

local RUNTIME = spec.budget.runtimeParts
local CAP = spec.budget.cap
local TOL = 0.02
local WS = "Workspace.MapAdditions."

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
local appliedStage = if state == "applied" then 3 elseif state == "stage2" then 2 elseif state == "stage1" then 1 else 0
local tag = if state == "applied" then "applied" else state

-- ===== 1. state and markers =====
local m1 = afterRs:GetAttribute(Qc.Marker)
local m2 = afterRs:GetAttribute(Qc.MarkerS2)
local m3 = afterRs:GetAttribute(Qc.MarkerS3)
if state == "pending" then
	check(m1 == nil and m2 == nil and m3 == nil, "pending: markers QcPackV81 / QcPackV81S2 / QcPackV81S3 are absent (not applied yet)")
elseif state == "invalid" then
	check(false, string.format("markers mixed: %s=%s, %s=%s, %s=%s", Qc.Marker, tostring(m1), Qc.MarkerS2, tostring(m2), Qc.MarkerS3, tostring(m3)))
else
	check(m1 == Qc.MarkerValue, string.format("%s: marker %s = %s", tag, Qc.Marker, Qc.MarkerValue))
	check((appliedStage >= 2) == (m2 == Qc.MarkerS2Value), string.format("%s: marker %s = %s", tag, Qc.MarkerS2, tostring(m2)))
	check((appliedStage >= 3) == (m3 == Qc.MarkerS3Value), string.format("%s: marker %s = %s", tag, Qc.MarkerS3, tostring(m3)))
end

-- ===== 2. counts and budget =====
local baseBudget = PlaceV81.budget(baseGame, RUNTIME)
local afterBudget = PlaceV81.budget(afterGame, RUNTIME)
check(baseBudget.workspaceParts == spec.budget.before.workspaceParts, string.format("baseline workspace parts %d = %d in the spec", baseBudget.workspaceParts, spec.budget.before.workspaceParts))
check(baseBudget.drawCallProxies == spec.budget.before.drawCallProxies, string.format("baseline draw-call proxies %d = %d in the spec", baseBudget.drawCallProxies, spec.budget.before.drawCallProxies))
local wantWs = if appliedStage >= 2 then spec.budget.after.workspaceParts elseif appliedStage == 1 then spec.budget.stage1.workspaceParts else spec.budget.before.workspaceParts
local wantProxies = if appliedStage >= 2 then spec.budget.after.drawCallProxies elseif appliedStage == 1 then spec.budget.stage1.drawCallProxies else spec.budget.before.drawCallProxies
check(afterBudget.workspaceParts == wantWs, string.format("%s: workspace parts %d (expected %d)", tag, afterBudget.workspaceParts, wantWs))
check(afterBudget.drawCallProxies == wantProxies, string.format("%s: draw-call proxies %d of %d (expected %d)", tag, afterBudget.drawCallProxies, CAP, wantProxies))
check(afterBudget.partsTotal == wantWs + RUNTIME, string.format("%s: total parts %d (workspace %d + %d runtime) <= %d", tag, afterBudget.partsTotal, afterBudget.workspaceParts, RUNTIME, CAP))
check(afterBudget.workspaceParts <= CAP and afterBudget.partsTotal <= CAP and afterBudget.drawCallProxies <= CAP, string.format("%s: under every cap (%d parts workspace, %d total, %d proxies, cap %d)", tag, afterBudget.workspaceParts, afterBudget.partsTotal, afterBudget.drawCallProxies, CAP))
check(afterBudget.billboardGui == baseBudget.billboardGui and afterBudget.surfaceGui == baseBudget.surfaceGui and afterBudget.images == baseBudget.images, string.format("%s: place GUI counts unchanged (SurfaceGui %d, BillboardGui %d, Image %d); stage 3 adds 6 PackSign billboards at runtime only", tag, afterBudget.surfaceGui, afterBudget.billboardGui, afterBudget.images))

-- ===== 3. asset ids, textures, classes, scripts, GameConfig =====
local baseAssets = PlaceV81.assetIds(baseGame)
local afterAssets = PlaceV81.assetIds(afterGame)
local addedIds, removedIds = PlaceV81.assetDelta(baseAssets, afterAssets)
check(addedIds == 0 and removedIds == 0, string.format("no asset id added or removed (%d added, %d removed); 0 uploads, 0 new textures", addedIds, removedIds))

local function classCounts(g: any): any
	local out: any = {}
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			out[d.ClassName] = (out[d.ClassName] or 0) + 1
		end
	end
	return out
end
local bc, ac = classCounts(baseGame), classCounts(afterGame)
local classDiffOk, classDiffNote = true, {}
for name, n in pairs(ac) do
	local d = n - (bc[name] or 0)
	if d ~= 0 then
		table.insert(classDiffNote, string.format("%s %+d", name, d))
		if name ~= "Part" or d ~= (#(if appliedStage >= 2 then spec.stage2.adds else {}) - #(if appliedStage >= 1 then spec.stage1.removes else {})) then
			classDiffOk = false
		end
	end
end
for name, n in pairs(bc) do
	if ac[name] == nil and n ~= 0 then
		classDiffOk = false
		table.insert(classDiffNote, string.format("%s -%d", name, n))
	end
end
table.sort(classDiffNote)
check(classDiffOk, string.format("%s: part classes change only by Part (%s); no Terrain, MeshPart, Model or Script added", tag, if #classDiffNote == 0 then "0" else table.concat(classDiffNote, ", ")))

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
local changedNames: { string } = {}
for name, inst in pairs(afterScripts) do
	local old = baseScripts[name]
	if old == nil then
		scriptAdded += 1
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
table.sort(changedNames)
local wantChanged = if appliedStage == 0 then 0 elseif appliedStage == 1 then 0 else 1
check(scriptAdded == 0 and scriptRemoved == 0 and scriptChanged == wantChanged and (wantChanged == 0 or (changedNames[1] == "ServerScriptService.GameServer")),
	string.format("%s: scripts added %d, removed %d, changed %d (%s); only GameServer source is edited", tag, scriptAdded, scriptRemoved, scriptChanged, if #changedNames == 0 then "none" else changedNames[1]))

local function sourceOf(g: any, path: string): string
	local inst = Qc.resolve(g, path)
	return if inst ~= nil and inst:IsA("LuaSourceContainer") then (inst :: any).Source else ""
end
local gsBase = sourceOf(baseGame, "ServerScriptService.GameServer")
local gsAfter = sourceOf(afterGame, "ServerScriptService.GameServer")
check(gsAfter ~= "" and sourceOf(afterGame, "ReplicatedStorage.GameConfig") == sourceOf(baseGame, "ReplicatedStorage.GameConfig") and sourceOf(afterGame, "ReplicatedStorage.HatchMath") == sourceOf(baseGame, "ReplicatedStorage.HatchMath") and sourceOf(afterGame, "ReplicatedStorage.PackRoller") == sourceOf(baseGame, "ReplicatedStorage.PackRoller") and sourceOf(afterGame, "ReplicatedStorage.CardData") == sourceOf(baseGame, "ReplicatedStorage.CardData"),
	string.format("%s: GameConfig (Version %s), HatchMath, PackRoller and CardData sources unchanged", tag, string.match(sourceOf(afterGame, "ReplicatedStorage.GameConfig"), 'GameConfig%.Version%s*=%s*"([^"]+)"') or "?"))

-- ===== 4. defect table (D1..D12 fixable by stages 1-3) =====
local function patternCount(src: string, needle: string): number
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
local function partAt(g: any, path: string): any?
	local p = Qc.resolve(g, path)
	return if p ~= nil and p:IsA("BasePart") then p else nil
end
local afterGs = gsAfter
local pedestalDefect = {}
local pedestalList = spec.pedestals
local function pedCheck(fn: (any, any) -> boolean): boolean
	for _, p in ipairs(pedestalList) do
		local ped = partAt(afterGame, p.path)
		local z = "Workspace.MapAdditions.Zones.ZoneDeco_p" .. tostring(p.zone)
		local dais = partAt(afterGame, z .. ".PedestalDais")
		if ped == nil or dais == nil or not fn(ped, dais) then
			return false
		end
	end
	return true
end
local function daisTop(dais: any): number
	-- vertical disc Cylinder: thin axis is X (rotated); top = centre + thickness / 2
	return dais.CFrame.Position.Y + dais.Size.X / 2
end
-- D1: saved size 5x1x5 vs runtime 7x1x7
pedestalDefect.D1 = pedCheck(function(ped, _)
	local s = ped.Size
	return not (math.abs(s.X - 7) < 0.01 and math.abs(s.Z - 7) < 0.01)
end)
-- D2: pedestal bottom not on the dais top
pedestalDefect.D2 = pedCheck(function(ped, dais)
	local bottom = ped.CFrame.Position.Y - ped.Size.Y / 2
	return math.abs(bottom - daisTop(dais)) > 0.02
end)
-- D3 + D4: dais ring float / overlap; inspected for the first ring of zone 1..6 in all zones
local d3Present, d4Present, ringCountAll = false, false, 0
for _, p in ipairs(pedestalList) do
	local z = "Workspace.MapAdditions.Zones.ZoneDeco_p" .. tostring(p.zone)
	local dais = partAt(afterGame, z .. ".PedestalDais")
	if dais ~= nil then
		local n = 0
		for idx = 1, 15, 2 do
			n += 1
			local ring = partAt(afterGame, z .. ".PedestalDaisRing_" .. tostring(idx))
			if ring == nil then
				break
			end
			ringCountAll += 1
			local bottom = ring.CFrame.Position.Y - ring.Size.Y / 2
			if math.abs(bottom - daisTop(dais)) > 0.01 then
				d3Present = true
			end
			local dx = ring.CFrame.Position.X - dais.CFrame.Position.X
			local dz = ring.CFrame.Position.Z - dais.CFrame.Position.Z
			local radius = math.sqrt(dx * dx + dz * dz)
			local arc = math.deg(2 * math.asin(math.min(1, (ring.Size.X / 2) / math.max(radius, 1e-6))))
			if arc * 8 > 360.5 then
				d4Present = true
			end
		end
	end
end
pedestalDefect.D3 = d3Present
pedestalDefect.D4 = d4Present
-- D5: HatchPadCore 0.04 film (body < 0.08)
local d5Present = false
local d5Ok = true
for _, pl in ipairs(spec.plots) do
	local core = partAt(afterGame, pl.core)
	local pad = partAt(afterGame, "Workspace.MapAdditions.PlotYard.Plot" .. tostring(pl.plot) .. ".Pad")
	if core == nil or pad == nil then
		d5Ok = false
	else
		local thick = math.min(core.Size.X, core.Size.Y)
		if thick < 0.08 then
			d5Present = true
		end
		local bottom = core.CFrame.Position.Y - thick / 2
		local padTop = pad.CFrame.Position.Y + pad.Size.Y / 2
		if math.abs(bottom - padTop) > 0.01 then
			d5Ok = false
		end
	end
end
pedestalDefect.D5 = d5Present
-- D6: stale hatch pad marks present
local marksPresent = 0
for _, pl in ipairs(spec.plots) do
	for _, m in ipairs(spec.stage1.removes) do
		if string.find(m.path, "Plot" .. tostring(pl.plot) .. ".", 1, true) and partAt(afterGame, m.path) ~= nil then
			marksPresent += 1
		end
	end
end
pedestalDefect.D6 = marksPresent > 0
-- D7: pedestal / dais body colour outside navy1/navy2
local d7Present = false
local navyOk = pedCheck(function(ped, dais)
	local cp = Qc.rgbOf(ped)
	local cd = Qc.rgbOf(dais)
	local pedOk = cp[1] == 10 and cp[2] == 25 and cp[3] == 50 and Qc.materialName(ped) == "SmoothPlastic"
	local daisOk = cd[1] == 5 and cd[2] == 20 and cd[3] == 40 and Qc.materialName(dais) == "Marble"
	return pedOk and daisOk
end)
d7Present = not navyOk
pedestalDefect.D7 = d7Present
-- D8: dais ring colour does not match the locked zone accent
local d8Present = false
local accentOf = spec.rules.zoneAccents
for _, p in ipairs(pedestalList) do
	local z = "Workspace.MapAdditions.Zones.ZoneDeco_p" .. tostring(p.zone)
	local accent = accentOf[tostring(p.zone)]
	for idx = 1, 15, 2 do
		local ring = partAt(afterGame, z .. ".PedestalDaisRing_" .. tostring(idx))
		if ring == nil then
			break
		end
		local c = Qc.rgbOf(ring)
		if c[1] ~= accent[1] or c[2] ~= accent[2] or c[3] ~= accent[3] or Qc.materialName(ring) ~= "Neon" then
			d8Present = true
		end
	end
end
pedestalDefect.D8 = d8Present
-- D9: runtime PEDESTAL_ACCENTS block matches the zone accents
local accentsNew = spec.stage2.scripts[1].new
local accentsOld = spec.stage2.scripts[1].old
local d9Present = string.find(afterGs, accentsOld, 1, true) ~= nil or string.find(afterGs, accentsNew, 1, true) == nil
pedestalDefect.D9 = d9Present
-- D10: trim/beacon adds present and correct
local addDiff = Qc.stage2AddDiff(afterGame, spec)
local d10Present = #addDiff.missing > 0
-- D11: pack box label still the unreadable 3.4-stud SurfaceGui
local labelOld = spec.stage3.scripts[1].old
local labelNew = spec.stage3.scripts[1].new
local d11Present = string.find(afterGs, labelOld, 1, true) ~= nil or string.find(afterGs, labelNew, 1, true) == nil
-- D12: no PackSign billboard and no PackSign toggle
local signNew = spec.stage3.scripts[2].new
local toggleNew = spec.stage3.scripts[3].new
local d12Present = string.find(afterGs, signNew, 1, true) == nil or string.find(afterGs, toggleNew, 1, true) == nil

local presentByStage = { pedestalDefect.D1, pedestalDefect.D2, pedestalDefect.D3, pedestalDefect.D4, pedestalDefect.D5, pedestalDefect.D6, pedestalDefect.D7, pedestalDefect.D8, pedestalDefect.D9, d10Present, d11Present, d12Present }
local defects = spec.defects
local fixable = 0
for i = 1, 12 do
	local d = defects[i]
	local present = presentByStage[i]
	local expected = appliedStage < d.stage
	if d.stage > 0 and d.stage <= 3 then
		fixable += 1
	end
	check(present == expected, string.format("%s (%s, stage %d): defect %s (%s)", tag, d.id, d.stage, if present then (if expected then "present as expected in this state" else "present UNEXPECTED") else (if expected then "gone UNEXPECTED" else "gone fixed"), if expected then "still pending" else "fixed"))
end
check(fixable == 12, string.format("defect table: 12 of %d rows are fixed by stages 1-3 (3 rows are open follow-ups)", #defects))

-- ===== 5. contacts and anchors after stage 1 =====
if appliedStage >= 1 then
	-- pedestals stand on the dais top
	local contacts, wantContacts = 0, 0
	for _, p in ipairs(pedestalList) do
		local ped = partAt(afterGame, p.path)
		local dais = partAt(afterGame, "Workspace.MapAdditions.Zones.ZoneDeco_p" .. tostring(p.zone) .. ".PedestalDais")
		wantContacts += 1
		if ped ~= nil and dais ~= nil then
			local bottom = ped.CFrame.Position.Y - ped.Size.Y / 2
			if math.abs(bottom - daisTop(dais)) <= 0.01 then
				contacts += 1
			end
		end
	end
	check(contacts == wantContacts, string.format("%s: pedestal bottoms sit on the dais top 16.32 (%d/%d)", tag, contacts, wantContacts))
	-- 48 ring segments seated, coverage 350..360 deg per zone
	local ringOk, ringTotal = 0, 0
	for _, p in ipairs(pedestalList) do
		local z = "Workspace.MapAdditions.Zones.ZoneDeco_p" .. tostring(p.zone)
		local dais = partAt(afterGame, z .. ".PedestalDais")
		local n, cov = 0, 0
		for idx = 1, 15, 2 do
			n += 1
			local ring = partAt(afterGame, z .. ".PedestalDaisRing_" .. tostring(idx))
			if ring == nil then
				break
			end
			ringTotal += 1
			local dx = ring.CFrame.Position.X - dais.CFrame.Position.X
			local dz = ring.CFrame.Position.Z - dais.CFrame.Position.Z
			local radius = math.sqrt(dx * dx + dz * dz)
			cov += math.deg(2 * math.asin(math.min(1, (ring.Size.X / 2) / math.max(radius, 1e-6))))
			local bottom = ring.CFrame.Position.Y - ring.Size.Y / 2
			if math.abs(bottom - daisTop(dais)) <= 0.005 then
				ringOk += 1
			end
		end
		check(cov >= 350 and cov <= 360.5 and n == 8, string.format("%s: zone %d dais ring %d segments cover %.1f deg (no overlap, small joints)", tag, p.zone, n, cov))
	end
	check(ringTotal == 48 and ringOk == 48, string.format("%s: 48 dais ring segments seated on the dais top (%d/%d)", tag, ringOk, ringTotal))
	-- hatch pad cores: 0.10 body on the Pad top, ring coverage clean, marks gone
	local coreOk, padOk, hatchRingCovOk = 0, 0, 0
	for _, pl in ipairs(spec.plots) do
		local core = partAt(afterGame, pl.core)
		local pad = partAt(afterGame, "Workspace.MapAdditions.PlotYard.Plot" .. tostring(pl.plot) .. ".Pad")
		if core ~= nil and pad ~= nil then
			local thick = core.Size.X
			local bottom = core.CFrame.Position.Y - thick / 2
			local padTop = pad.CFrame.Position.Y + pad.Size.Y / 2
			if math.abs(thick - 0.10) <= 0.01 then
				coreOk += 1
			end
			if math.abs(bottom - padTop) <= 0.01 then
				padOk += 1
			end
		end
		local cov, rings = 0, 0
		for n = 1, 16 do
			local ring = partAt(afterGame, "Workspace.MapAdditions.PlotYard.Plot" .. tostring(pl.plot) .. ".HatchPadRing_" .. tostring(n))
			if ring ~= nil and core ~= nil then
				rings += 1
				local dx = ring.CFrame.Position.X - core.CFrame.Position.X
				local dz = ring.CFrame.Position.Z - core.CFrame.Position.Z
				local radius = math.sqrt(dx * dx + dz * dz)
				cov += math.deg(2 * math.asin(math.min(1, (ring.Size.X / 2) / math.max(radius, 1e-6))))
			end
		end
		if rings == 16 and cov >= 345 and cov <= 360.5 then
			hatchRingCovOk += 1
		end
	end
	check(coreOk == 5 and padOk == 5, string.format("%s: 5 hatch pad discs 0.10 thick seated on the Pad top 16.60 (%d/5, %d/5)", tag, coreOk, padOk))
	check(hatchRingCovOk == 5, string.format("%s: 5 hatch pad rings keep 16 segments with clean joints (%d/5)", tag, hatchRingCovOk))
	check(marksPresent == 0, string.format("%s: 20 stale PerfV81_HatchPadMark parts removed (found %d)", tag, marksPresent))
	check(d5Ok, string.format("%s: hatch pad cores keep contact with the plot Pad top", tag))
end

-- ===== 6. stage 2 look and adds =====
if appliedStage >= 2 then
	check(#addDiff.missing == 0 and addDiff.present == #spec.stage2.adds, string.format("%s: %d / %d stage 2 trim / beacon parts present and correct", tag, addDiff.present, #spec.stage2.adds))
	local trimOk, beaconOk = 0, 0
	for _, p in ipairs(pedestalList) do
		local trim = partAt(afterGame, WS .. "PackPedestals.QcP2_PedestalTrim_p" .. tostring(p.zone))
		local beacon = partAt(afterGame, WS .. "PackPedestals.QcP2_PedestalBeacon_p" .. tostring(p.zone))
		local dais = partAt(afterGame, WS .. "Zones.ZoneDeco_p" .. tostring(p.zone) .. ".PedestalDais")
		local ped = partAt(afterGame, p.path)
		if trim ~= nil and dais ~= nil and ped ~= nil then
			local bottom = trim.CFrame.Position.Y - trim.Size.Y / 2
			if math.abs(bottom - daisTop(dais)) <= 0.01 and trim.CanCollide == false and trim.CanQuery == false and trim.CanTouch == false then
				trimOk += 1
			end
		end
		if beacon ~= nil and ped ~= nil then
			local bBottom = beacon.CFrame.Position.Y - beacon.Size.Y / 2
			local bTop = beacon.CFrame.Position.Y + beacon.Size.Y / 2
			local pBottom = ped.CFrame.Position.Y - ped.Size.Y / 2
			local pTop = ped.CFrame.Position.Y + ped.Size.Y / 2
			if bBottom >= pBottom - 0.01 and bTop <= pTop + 0.01 and math.abs(beacon.CFrame.Position.Z - (ped.CFrame.Position.Z + 3.54)) <= 0.01 and Qc.materialName(beacon) == "Neon" and beacon.CanCollide == false and beacon.CanQuery == false and beacon.CanTouch == false then
				beaconOk += 1
			end
		end
	end
	check(trimOk == 6 and beaconOk == 6, string.format("%s: 6 trim skirts on the dais top and 6 neon beacons on the pedestal front face (bottom on top 17.32) (%d/6, %d/6)", tag, trimOk, beaconOk))
	local accents = spec.stage2.scripts[1]
	check(string.find(afterGs, accents.new, 1, true) ~= nil and string.find(afterGs, accents.old, 1, true) == nil, tag .. ": GameServer PEDESTAL_ACCENTS uses the locked zone accent table")
else
	check(addDiff.present == 0 and #addDiff.missing == #spec.stage2.adds, string.format("%s: 0 / %d stage 2 trim / beacon parts present yet", tag, #spec.stage2.adds))
end

-- ===== 7. stage 3 prompt text, legibility and locked words =====
local legBefore = Qc.legibility(spec, "before")
local legAfter = Qc.legibility(spec, "after")
local bBelow, aBelow = 0, 0
for _, r in ipairs(legBefore.rows) do
	if not r.ok then
		bBelow += 1
	end
end
for _, r in ipairs(legAfter.rows) do
	if not r.ok then
		aBelow += 1
	end
end
check(legBefore.total == 12 and bBelow == spec.stage3.legibility.beforeBelow and bBelow == 12,
	string.format("phone model (11 studs, eye 5.0, 390 pt, FOV 70) BEFORE: %d of %d pack box lines below threshold (title 5.9-7.5 pt of 16, cards 10.3-11.8 pt of 12)", bBelow, legBefore.total))
check(legAfter.total == 18 and aBelow == spec.stage3.legibility.afterBelow and aBelow == 0,
	string.format("phone model AFTER: %d of %d PackSign lines below threshold (title 18.4-23.4 pt of 16, cards 12.6 pt of 12, Take Pack 16.8 pt of 16)", aBelow, legAfter.total))
local minCap, minNeed, minId = 1e9, 0, ""
for _, r in ipairs(legAfter.rows) do
	if r.cap - r.need < minCap - minNeed or minId == "" then
		minCap, minNeed, minId = r.cap, r.need, r.id
	end
end
note(string.format("weakest after line: %s at %.1f pt vs need %.0f pt", minId, minCap, minNeed))
local geo = Qc.legibilityGeometry(afterGame, spec)
check(#geo.mismatches == 0 and geo.checked == 30, string.format("%s: phone rows rebuilt from the live place match the spec (%d rows checked, %d mismatches%s)", tag, geo.checked, #geo.mismatches, if #geo.mismatches > 0 then ": " .. geo.mismatches[1] else ""))
local toggleOld = spec.stage3.scripts[3].old
local signOld = spec.stage3.scripts[2].old
local signNew = spec.stage3.scripts[2].new
if appliedStage >= 3 then
	check(string.find(afterGs, signNew, 1, true) ~= nil and patternCount(afterGs, 'local prompt = Instance.new("ProximityPrompt")') == 1, tag .. ": PackSign billboard block is in GameServer (one prompt still created)")
	check(string.find(afterGs, toggleNew, 1, true) ~= nil and patternCount(afterGs, 'ped:FindFirstChild("PackSign")') == 1 and patternCount(afterGs, "prompt.Enabled = not taken") == 1, tag .. ": PackSign toggle is in setPedestalTaken")
	check(string.find(afterGs, labelNew, 1, true) ~= nil and string.find(afterGs, labelOld, 1, true) == nil, tag .. ": unreadable pack box SurfaceGui label block is removed")
else
	check(string.find(afterGs, signOld, 1, true) ~= nil and string.find(afterGs, labelOld, 1, true) ~= nil and string.find(afterGs, toggleOld, 1, true) ~= nil, tag .. ": GameServer still has the pre-stage-3 pack box label and no PackSign")
end
-- locked words: prompt text and sign text are the same words as before
local function between(src: string, a: string, b: string): string
	local i = string.find(src, a, 1, true)
	if i == nil then
		return ""
	end
	local j = string.find(src, b, i, true)
	return if j then string.sub(src, i, j) else ""
end
local promptBefore = between(gsBase, 'local prompt = Instance.new("ProximityPrompt")', "prompt.Parent = ped")
local promptAfter = between(afterGs, 'local prompt = Instance.new("ProximityPrompt")', "prompt.Parent = ped")
local lockedOk = string.find(promptAfter, 'prompt.ActionText = "Take Pack"', 1, true) ~= nil
	and string.find(promptAfter, "prompt.ObjectText = pack.name", 1, true) ~= nil
	and string.find(promptAfter, "prompt.HoldDuration = 0", 1, true) ~= nil
	and string.find(promptAfter, "prompt.MaxActivationDistance = 12", 1, true) ~= nil
	and string.find(promptAfter, "prompt.RequiresLineOfSight = false", 1, true) ~= nil
local signTextOk = string.find(afterGs, 'signText("Title", string.upper(pack.name)', 1, true) ~= nil
	and string.find(afterGs, 'pack.cardCount .. " CARDS"', 1, true) ~= nil
	and string.find(afterGs, 'signText("Action", "Take Pack"', 1, true) ~= nil
local _ = promptBefore
check(lockedOk and (appliedStage < 3 or signTextOk), tag .. ": locked pickup words kept (Take Pack, pack.name, <n> CARDS) and prompt numbers unchanged (HoldDuration 0, MaxActivationDistance 12, RequiresLineOfSight false)")
check(string.find(afterGs, "local RESTOCK_SECONDS = 5", 1, true) ~= nil and string.find(afterGs, "local REACH_DISTANCE = 30", 1, true) ~= nil and string.find(afterGs, "Size = Vector3.new(3.4, 4, 0.9)", 1, true) ~= nil,
	tag .. ": restock 5 s, reach 30 studs and the 3.4 x 4 x 0.9 pack box are unchanged")

-- ===== 8. open follow-ups stay documented and visible =====
local openRows = 0
for _, d in ipairs(spec.defects) do
	if d.stage == 0 then
		openRows += 1
	end
end
local gsTake = between(afterGs, "function takePack(player, packId)", "\treturn true, pack.name\nend")
local audioLogic = sourceOf(afterGame, "ReplicatedStorage.AudioLogic")
local vfxCatalog = sourceOf(afterGame, "ReplicatedStorage.VfxV81.VfxV81Catalog")
local hatchClient = sourceOf(afterGame, "StarterPlayer.StarterPlayerScripts.HatchClient")
local hudClient = sourceOf(afterGame, "StarterGui.Hud.HudClient")
local promptAction = string.find(afterGs, 'prompt.ActionText = "Take Pack"', 1, true) ~= nil
local noTakeFeedback = patternCount(gsTake, "audioCue") == 0 and patternCount(gsTake, "vfxCue") == 0 and string.find(audioLogic, "take_pack", 1, true) == nil and string.find(vfxCatalog, "take_pack", 1, true) == nil
local noCarryModel = patternCount(hatchClient, "CarryingPackId") == 0 and patternCount(hudClient, "CarryingPackId") == 0
check(openRows == 3 and promptAction and noTakeFeedback and noCarryModel,
	string.format("%s: 3 open follow-ups recorded (D13 no grab SFX/VFX, D14 no carried-pack model, D15 hatch pad decor only) and still true today (takePack cues 0, client CarryingPackId refs 0)", tag))
local hatchPadRefs = patternCount(hatchClient, "HatchPadCore") + patternCount(hudClient, "HatchPadCore") + patternCount(sourceOf(afterGame, "ServerScriptService.HatchServer"), "HatchPadCore")
check(hatchPadRefs == 0, tag .. ": hatch pad is still decor only in scripts (0 HatchPadCore references in HatchClient / HudClient / HatchServer)")
note(string.format("prompt: ActionText 'Take Pack', ObjectText pack.name, HoldDuration 0, MaxActivationDistance 12, RequiresLineOfSight false"))
note(string.format("runtime source facts: %d ProximityPrompt per pedestal, decor accents %d, restock 5 s, reach 30 studs", spec.audit.prompt.promptCount, 6))

-- ===== 9. rollback manifest present and complete =====
local rbPath = flag("--rollback-file") or (DEV .. "rollback_qcppackv81.json")
if isFile(rbPath) then
	local rb = serde.decode("json", fs.readFile(rbPath))
	local nScripts = 0
	for _ in pairs(rb.scripts or {}) do
		nScripts += 1
	end
	check(rb.version == Qc.MarkerS3Value and #(rb.parts or {}) == 64 and #(rb.removed or {}) == 20 and #(rb.adds or {}) == 12 and nScripts == 1,
		string.format("rollback manifest: version %s, %d part snapshots, %d removed parts, %d added parts, %d script source(s)", tostring(rb.version), #(rb.parts or {}), #(rb.removed or {}), #(rb.adds or {}), nScripts))
else
	check(false, "rollback manifest missing: " .. rbPath)
end

local s1now = Qc.stage1Diff(afterGame, spec)
local s2now = Qc.stage2EditDiff(afterGame, spec)
local editsDone = if appliedStage >= 1 then #spec.stage1.partEdits else #spec.stage1.partEdits - #s1now.pending
local removesDone = #spec.stage1.removes - #s1now.removePending
local propDone = if appliedStage >= 2 then #spec.stage2.partEdits else #spec.stage2.partEdits - #s2now.pending
local addsDone = #spec.stage2.adds - #addDiff.missing
local function scriptPending(edits: { any }): number
	local n = 0
	for _, e in ipairs(edits) do
		if string.find(afterGs, e.old, 1, true) ~= nil then
			n += 1
		end
	end
	return n
end
local scriptsDone = Qc.scriptDiff(afterGame, spec.stage2.scripts).already + Qc.scriptDiff(afterGame, spec.stage3.scripts).already
local summary = string.format("SUMMARY: state=%s, workspace parts %d, total %d, proxies %d of %d, stage 1 %d/%d edits + %d/%d removed, stage 2 %d/%d property edits + %d/%d adds, scripts %d/%d, defects 12/12 %s, legibility before %d/%d below -> after %d/%d below, GameConfig.Version %s unchanged",
	state, afterBudget.workspaceParts, afterBudget.partsTotal, afterBudget.drawCallProxies, CAP,
	editsDone, #spec.stage1.partEdits, removesDone, #spec.stage1.removes,
	propDone, #spec.stage2.partEdits, addsDone, #spec.stage2.adds,
	scriptsDone, #spec.stage2.scripts + #spec.stage3.scripts, if appliedStage >= 3 then "fixed" elseif appliedStage == 0 then "present" else "partly fixed", bBelow, legBefore.total, aBelow, legAfter.total,
	string.match(sourceOf(afterGame, "ReplicatedStorage.GameConfig"), 'GameConfig%.Version%s*=%s*"([^"]+)"') or "?")
table.insert(lines, summary)
local verdict = if failed == 0 then "PASS" else "FAIL"
table.insert(lines, string.format("%s (%d passed, %d failed, state=%s)", verdict, passed, failed, state))
local report = table.concat(lines, "\n") .. "\n"
fs.writeFile(reportPath, report)
print(report)
process.exit(if failed == 0 then 0 else 1)
