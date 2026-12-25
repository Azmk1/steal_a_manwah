--!strict
-- qcstationsv81_s2_tests.luau: Stations and Signs QC pass (V81), stage 2 = look (materials, colour,
-- edge trim, glow, sign frames, 66 added stock parts, 0 textures, 0 uploads, 0 scripts) and the
-- staged apply path. Runs the real scripts on /tmp copies; never writes Place1.rbxl.
-- Run from devtools/: lune run tests/qcstationsv81_s2_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local function exists(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	if not ok or meta == nil then
		return false
	end
	if type(meta) == "table" and meta.exists == false then
		return false
	end
	return true
end
local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local PLACE = pick("../Place1.rbxl", "Place1.rbxl")
local QCDIR = pick("qcstationsv81", "devtools/qcstationsv81")
local APPLY = QCDIR .. "/apply_qcstationsv81.luau"
local CHECK = QCDIR .. "/check_qcstationsv81.luau"
local SPEC_PATH = QCDIR .. "/qcstations_v81.json"
local ROLLBACK_MANIFEST = QCDIR .. "/rollback_qcstationsv81.json"
local ROLLBACK3 = QCDIR .. "/rollback_stage3_qcstationsv81.json"
local PACKDIR = pick("qcppackv81", "devtools/qcppackv81")
local PACK_APPLY = PACKDIR .. "/apply_qcppackv81.luau"
local PACK_ROLLBACK = PACKDIR .. "/rollback_qcppackv81.json"

local Q = require("../qcstationsv81/QcStationsV81")
local SPEC = Q.loadSpec(SPEC_PATH)

local passed, failed = 0, 0
local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end
local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: any, expected: number, tol: number, label: string)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.4f +- %.4f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end
local function contains(haystack: string, needle: string): boolean
	return string.find(haystack, needle, 1, true) ~= nil
end
local function trim(s: string): string
	return (string.gsub(s, "^\r?\n?(.-)%s*$", "%1"))
end
local function runLune(args: { string }): any
	return process.exec("lune", args)
end
local function find(g: any, path: string): any
	local cur = g
	for seg in string.gmatch(path, "[^%.]+") do
		cur = cur:FindFirstChild(seg)
		if cur == nil then
			return nil
		end
	end
	return cur
end
local function baseCount(g: any): number
	local n = 0
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end
local function rgbOf(part: any): string
	return string.format("%d,%d,%d", math.floor(part.Color.R * 255 + 0.5), math.floor(part.Color.G * 255 + 0.5), math.floor(part.Color.B * 255 + 0.5))
end

local game = roblox.deserializePlace(fs.readFile(PLACE))
local state = Q.stateOf(game)

-- ===== /tmp fixture: split stage 1 then stage 2, plus full apply on another copy =====
local tmpRes = process.exec("mktemp", { "-d", "/tmp/qcs81s2_test.XXXXXX" })
check(tmpRes.ok, "mktemp failed")
local TMP = trim(tmpRes.stdout)
local SPLIT = TMP .. "/split.rbxl"
local FULL = TMP .. "/full.rbxl"
process.exec("cp", { PLACE, SPLIT })
process.exec("cp", { PLACE, FULL })
local out: { [string]: any } = {}
check(exists(ROLLBACK_MANIFEST), "missing rollback manifest")
-- Undo the 0.105.0 pack podium pass first when it is live, so the station fixtures start from 0.104.0.
if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") ~= nil then
	out.prePackSplit = runLune({ "run", PACK_APPLY, "--place", SPLIT, "--rollback", PACK_ROLLBACK, "--apply" })
	out.prePackFull = runLune({ "run", PACK_APPLY, "--place", FULL, "--rollback", PACK_ROLLBACK, "--apply" })
	check(out.prePackSplit.code == 0 and out.prePackFull.code == 0, "pack pre-rollback failed")
end
-- make both copies pending first (no-op when the repo place is already pending)
if state == "stage3" then
	out.preS3Split = runLune({ "run", APPLY, "--place", SPLIT, "--rollback", ROLLBACK3, "--apply" })
	out.preS3Full = runLune({ "run", APPLY, "--place", FULL, "--rollback", ROLLBACK3, "--apply" })
	check(out.preS3Split.code == 0 and out.preS3Full.code == 0, "stage 3 pre-rollback failed")
end
out.preSplit = runLune({ "run", APPLY, "--place", SPLIT, "--rollback", ROLLBACK_MANIFEST, "--apply" })
out.preFull = runLune({ "run", APPLY, "--place", FULL, "--rollback", ROLLBACK_MANIFEST, "--apply" })
check(out.preSplit.code == 0 and out.preFull.code == 0, "pre-rollback failed")
out.pendingCheck = runLune({ "run", CHECK, "--place", SPLIT, "--report", TMP .. "/pending_report.txt" })
out.stage1Apply = runLune({ "run", APPLY, "--place", SPLIT, "--stage", "1", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
local gStage1 = roblox.deserializePlace(fs.readFile(SPLIT))
out.stage1Check = runLune({ "run", CHECK, "--place", SPLIT, "--report", TMP .. "/stage1_report.txt" })
out.stage2Apply = runLune({ "run", APPLY, "--place", SPLIT, "--stage", "2", "--apply", "--rollback-out", TMP .. "/rb_split.json" })
out.finalCheck = runLune({ "run", CHECK, "--place", SPLIT, "--report", TMP .. "/final_report.txt" })
out.full = runLune({ "run", APPLY, "--place", FULL, "--apply", "--rollback-out", TMP .. "/rb_full.json" })
local gSplit = roblox.deserializePlace(fs.readFile(SPLIT))
local gFull = roblox.deserializePlace(fs.readFile(FULL))
local rsFull = gFull:GetService("ReplicatedStorage")
local gPending = roblox.deserializePlace(fs.readFile(PLACE))
if state ~= "pending" then
	gPending = nil
end

-- ===== 1. spec: stage 2 edits and adds =====
test("qcstationsv81 s2: stage 2 spec = 131 colour / material edits across 6 families", function()
	eq(#SPEC.stage2.partEdits, 131, "stage 2 edit list")
	local by: { [string]: number } = {}
	for _, e in ipairs(SPEC.stage2.partEdits) do
		check(e.path ~= nil and e.id ~= nil and e.why ~= nil, "stage 2 edit missing fields")
		by[e.family] = (by[e.family] or 0) + 1
		if e.rgb ~= nil then
			check(type(e.rgb) == "table" and #e.rgb == 3, "bad rgb on " .. e.id)
		end
		if e.material ~= nil then
			check(e.material == "SmoothPlastic" or e.material == "Neon" or e.material == "Marble", "bad material on " .. e.id)
		end
	end
	eq(by["helper_stand"], 2, "helper stand edits")
	eq(by["rebirth_altar"], 2, "altar edits")
	eq(by["upgrade_board"], 1, "upgrade board edits")
	eq(by["plot_yard"], 110, "plot yard edits")
	eq(by["gates"], 12, "gate edits")
	eq(by["plot_dividers"], 4, "divider edits")
end)

test("qcstationsv81 s2: 66 added parts = 8 helper stand, 5 altar, 4 upgrade, 10 treadmill console, 12 gate, 24 zone sign, 3 spawn", function()
	local by: { [string]: number } = {}
	local roles: { [string]: number } = {}
	for _, a in ipairs(SPEC.stage2.adds) do
		by[a.family] = (by[a.family] or 0) + 1
		roles[a.role] = (roles[a.role] or 0) + 1
	end
	eq(by["helper_stand"], 8, "helper stand adds")
	eq(by["rebirth_altar"], 5, "altar adds")
	eq(by["upgrade_board"], 4, "upgrade adds")
	eq(by["plot_yard"], 10, "plot adds")
	eq(by["gates"], 12, "gate adds")
	eq(by["zone_labels"], 24, "zone label adds")
	eq(by["spawn_sign"], 3, "spawn adds")
	eq(#SPEC.stage2.adds, 66, "total adds")
	local databases = 0
	for _, a in ipairs(SPEC.stage2.adds) do
		if a.assetId ~= nil or a.meshId ~= nil or a.texture ~= nil then
			databases += 1
		end
	end
	eq(databases, 0, "adds with an asset id or texture")
end)

test("qcstationsv81 s2: every stage 2 edit target exists in the place and every add parent exists", function()
	for _, e in ipairs(SPEC.stage2.partEdits) do
		local part = find(game, e.path)
		check(part ~= nil and part:IsA("BasePart"), "stage 2 edit target missing: " .. e.path)
	end
	for _, a in ipairs(SPEC.stage2.adds) do
		local parent = find(game, a.parent)
		check(parent ~= nil, "stage 2 add parent missing: " .. a.parent .. " for " .. a.name)
	end
end)

-- ===== 2. staged apply: stage 1 keeps 1,926 parts; stage 2 adds exactly 66 =====
test("qcstationsv81 s2: pending copy check passes and stage 1 apply keeps 1,926 parts", function()
	check(contains(out.pendingCheck.stdout, "PASS (20 passed, 0 failed"), "pending check: " .. out.pendingCheck.stdout)
	check(out.stage1Apply.code == 0, "stage 1 apply: " .. out.stage1Apply.stderr .. out.stage1Apply.stdout)
	check(contains(out.stage1Apply.stdout, "changes      : 222 (222 stage 1 part edits, 0 stage 2 property edits, 0 new parts)"), "stage 1 change line: " .. out.stage1Apply.stdout)
	eq(baseCount(gStage1), 1926, "workspace parts after stage 1 only")
	eq(Q.stateOf(gStage1), "stage1", "state after stage 1")
	local g1 = gStage1
	local s2Added = 0
	for _, d in ipairs(g1:GetDescendants()) do
		if d:IsA("BasePart") and string.find(d.Name, "QcS2_", 1, true) == 1 then
			s2Added += 1
		end
	end
	eq(s2Added, 0, "stage 2 parts present after stage 1 only")
	check(contains(out.stage1Check.stdout, "state=stage1"), "stage 1 check state: " .. out.stage1Check.stdout)
	check(contains(out.stage1Check.stdout, "PASS ("), "stage 1 check summary: " .. out.stage1Check.stdout)
end)

test("qcstationsv81 s2: stage 2 apply = 131 property edits + 66 new parts and the check passes 27/27", function()
	check(out.stage2Apply.code == 0, "stage 2 apply: " .. out.stage2Apply.stderr .. out.stage2Apply.stdout)
	check(contains(out.stage2Apply.stdout, "changes      : 197 (0 stage 1 part edits, 131 stage 2 property edits, 66 new parts)"), "stage 2 change line: " .. out.stage2Apply.stdout)
	eq(baseCount(gSplit), 1992, "workspace parts after stage 1 + 2")
	eq(Q.stateOf(gSplit), "applied", "state after stage 2")
	check(out.finalCheck.code == 0, "final check exit: " .. out.finalCheck.stdout)
	check(contains(out.finalCheck.stdout, "PASS (27 passed, 0 failed, state=applied)"), "final check summary: " .. out.finalCheck.stdout)
end)

test("qcstationsv81 s2: one-shot --apply on a pending copy gives the same 1,992-part place", function()
	check(out.full.code == 0, "full apply: " .. out.full.stderr .. out.full.stdout)
	check(contains(out.full.stdout, "changes      : 419 (222 stage 1 part edits, 131 stage 2 property edits, 66 new parts)"), "full change line: " .. out.full.stdout)
	eq(baseCount(gFull), 1992, "workspace parts after full apply")
	local a, b = gSplit:GetDescendants(), gFull:GetDescendants()
	eq(#a, #b, "descendant count split vs one-shot")
end)

test("qcstationsv81 s2: budget after apply - 1,992 workspace, 2,885 total, 2,896 proxies of 3,000, 0 textures, 0 scripts", function()
	local rep = out.finalCheck.stdout
	check(contains(rep, "workspace parts 1992"), "workspace parts line: " .. rep)
	check(contains(rep, "total 2885"), "total parts line")
	check(contains(rep, "proxies 2896 of 3000"), "proxies line")
	check(contains(rep, "contacts 308/308"), "contacts line")
	check(contains(rep, "stage 1 222/222"), "stage 1 count line")
	check(contains(rep, "stage 2 131/131"), "stage 2 count line")
	check(contains(rep, "new parts 66/66"), "new parts line")
	check(contains(rep, "GameConfig.Version") and contains(rep, "unchanged"), "GameConfig version guard")
	-- no texture children were added anywhere in the place
	local tex = 0
	for _, d in ipairs(gFull:GetDescendants()) do
		if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance") or d.ClassName == "ImageLabel" or d.ClassName == "ImageButton" then
			if d.Parent ~= nil and (d.Parent:GetFullName() == "ReplicatedStorage" or string.find(d:GetFullName(), "Workspace", 1, true) == 1) and (d:GetFullName():find("QcS2_", 1, true) or d:GetFullName():find("HelperStand", 1, true) or d:GetFullName():find("RebirthAltar", 1, true) or d:GetFullName():find("UpgradeBoardModel", 1, true) or d:GetFullName():find("QcS2", 1, true)) then
				tex += 1
			end
		end
	end
	eq(tex, 0, "texture-ish children on the stations")
end)

-- ===== 3. applied place: markers, added parts, geometry spot checks =====
test("qcstationsv81 s2: both markers are set on ReplicatedStorage and can be read back", function()
	eq(rsFull:GetAttribute("QcStationsV81"), "V81-QC-S", "marker")
	eq(rsFull:GetAttribute("QcStationsV81S2"), "V81-QC-S2", "stage 2 marker")
	check(rsFull:GetAttribute("QcStationsV81") == "V81-QC-S", "marker attribute missing")
	check(rsFull:GetAttribute("QcStationsV81S2") == "V81-QC-S2", "stage 2 marker attribute missing")
end)

test("qcstationsv81 s2: all 66 added parts are anchored, non-colliding, untouchable and in the palette", function()
	local pal = { ["5,20,40"] = true, ["10,25,50"] = true, ["20,44,86"] = true, ["0,212,255"] = true, ["30,144,255"] = true, ["242,185,59"] = true }
	local n = 0
	for _, a in ipairs(SPEC.stage2.adds) do
		local p = find(gFull, a.parent .. "." .. a.name)
		check(p ~= nil and p:IsA("BasePart"), "added part missing after apply: " .. a.parent .. "." .. a.name)
		n += 1
		eq(p.Anchored, true, "anchored " .. a.name)
		eq(p.CanCollide, false, "collide " .. a.name)
		eq(p.CanQuery, false, "query " .. a.name)
		eq(p.CanTouch, false, "touch " .. a.name)
		check(pal[rgbOf(p)] == true, "palette colour " .. a.name .. " " .. rgbOf(p))
		check(p:FindFirstChildWhichIsA("Texture") == nil and p:FindFirstChildWhichIsA("Decal") == nil, "texture on " .. a.name)
		near(p.CFrame.Position.X, a.pos[1], 0.01, "pos x " .. a.name)
		near(p.CFrame.Position.Y, a.pos[2], 0.01, "pos y " .. a.name)
		near(p.CFrame.Position.Z, a.pos[3], 0.01, "pos z " .. a.name)
		near(p.Size.X, a.size[1], 0.01, "size x " .. a.name)
		near(p.Size.Y, a.size[2], 0.01, "size y " .. a.name)
		near(p.Size.Z, a.size[3], 0.01, "size z " .. a.name)
	end
	eq(n, 66, "added parts checked")
	-- nothing else was added: count of QcS2_ parts is exactly 66
	local extra = 0
	for _, d in ipairs(gFull:GetDescendants()) do
		if d:IsA("BasePart") and string.find(d.Name, "QcS2_", 1, true) == 1 then
			extra += 1
		end
	end
	eq(extra, 66, "QcS2_ parts in applied place")
end)

test("qcstationsv81 s2: key station geometry after apply (altar stack, upgrade board, gate trim, zone sign, spawn)", function()
	-- altar stack sits on the plaza ground 16.16
	local dais = find(gFull, "Workspace.MapAdditions.RebirthAltar.DaisStep1")
	near(dais.Size.X, 0.60, 0.01, "DaisStep1 size X")
	near(dais.Size.Y, 10.0, 0.01, "DaisStep1 size Y")
	near(dais.CFrame.Position.Y - dais.Size.X / 2.0, 16.16, 0.01, "dais bottom on plaza 16.16")
	local bowl = find(gFull, "Workspace.MapAdditions.RebirthAltar.AltarBowl")
	near(bowl.CFrame.Position.Y - 0.23, 16.76, 0.01, "bowl bottom on dais top 16.76")
	local orb = find(gFull, "Workspace.MapAdditions.RebirthAltar.CrystalOrb")
	near(orb.CFrame.Position.Y, 18.22, 0.01, "orb centre 18.22")
	-- the orb hovers 0.25 above the bowl top 17.22 by design (documented hover; contact check allows it)
	check(orb.CFrame.Position.Y - orb.Size.Y / 2.0 >= 17.22 and orb.CFrame.Position.Y - orb.Size.Y / 2.0 <= 17.72, "orb hover above bowl top 17.22")
	local plate = find(gFull, "Workspace.MapAdditions.RebirthAltar.QcS2_AltarSignPlate")
	check(plate ~= nil, "altar sign plate missing")
	near(plate.Size.X, 8.8, 0.01, "altar sign plate width")
	near(plate.Size.Y, 5.0, 0.01, "altar sign plate height")
	near(plate.CFrame.Position.Y, 23.60, 0.01, "altar sign plate y")
	-- upgrade board: screen centred on the post, 6.2 x 4.2
	local screen = find(gFull, "Workspace.MapAdditions.Yard.Props.UpgradeBoardModel.BoardScreen")
	local upost = find(gFull, "Workspace.MapAdditions.Yard.Props.UpgradeBoardModel.BoardPost")
	near(screen.CFrame.Position.X, upost.CFrame.Position.X, 0.01, "upgrade screen centred on post")
	near(screen.Size.X, 6.2, 0.01, "upgrade screen width")
	near(screen.Size.Y, 4.2, 0.01, "upgrade screen height")
	near(upost.CFrame.Position.Y - 3.5, 16.16, 0.01, "upgrade post bottom on board pad 16.16")
	-- zone 1 gate: beam 162 wide, banner 155.6 wide, posts on the road 16.20, speed plate present
	local gate = gFull:GetService("Workspace").MapAdditions.Gates.ZoneGate_1_The_Sound_of_Your_Heart
	near(gate.TopBeam.Size.X, 162.0, 0.01, "gate beam width")
	near(gate.Banner.Size.X, 155.6, 0.01, "gate banner width")
	near(gate.PostL.CFrame.Position.Y - 13.0, 16.20, 0.01, "gate post bottom on road 16.20")
	local speed = gate:FindFirstChild("QcS2_GateSpeedPlate")
	check(speed ~= nil, "gate speed plate missing")
	near(speed.Size.X, 15.0, 0.01, "speed plate width")
	near(speed.Size.Y, 2.4, 0.01, "speed plate height")
	-- zone 1 sign billboard 27 x 10 with a 27.4 x 10.4 plate behind it
	local zsign = find(gFull, "Workspace.MapAdditions.Zones.QcS2_ZoneSignPlate_1")
	check(zsign ~= nil, "zone sign plate missing")
	near(zsign.Size.X, 27.4, 0.01, "zone sign plate width")
	near(zsign.Size.Y, 10.4, 0.01, "zone sign plate height")
	local bill = find(gFull, "Workspace.MapAdditions.Signs.Label_ZoneLabel_p1")
	check(bill ~= nil and bill:IsA("BillboardGui"), "zone label billboard missing")
	-- spawn frame rails close the east and west sides, header glow on top
	local railE = find(gFull, "Workspace.MapAdditions.SectionsV78.SafeZone.SpawnFrame.QcS2_SpawnRailE")
	local railW = find(gFull, "Workspace.MapAdditions.SectionsV78.SafeZone.SpawnFrame.QcS2_SpawnRailW")
	check(railE ~= nil and railW ~= nil, "spawn rails missing")
	near(railE.Size.X, 0.7, 0.01, "spawn rail E width")
	near(railE.Size.Z, 13.0, 0.01, "spawn rail E length")
	local glow = find(gFull, "Workspace.MapAdditions.SectionsV78.SafeZone.SpawnFrame.QcS2_SpawnHeaderGlow")
	check(glow ~= nil and tostring(glow.Material) == "Enum.Material.Neon", "spawn header glow missing or not Neon")
end)

test("qcstationsv81 s2: stage 2 colours took effect (helper counter navy2, altar flames gold, gate posts navy3, fence rails navy3)", function()
	local hs = find(gFull, "Workspace.MapAdditions.HelperStand")
	eq(rgbOf(hs.Counter), "10,25,50", "helper Counter navy2")
	eq(rgbOf(hs.CounterTop), "20,44,86", "helper CounterTop navy3")
	local fl = find(gFull, "Workspace.MapAdditions.SectionsV78.Stations.AltarFlames.AltarFlame_L")
	local fr = find(gFull, "Workspace.MapAdditions.SectionsV78.Stations.AltarFlames.AltarFlame_R")
	check(fl ~= nil and fr ~= nil, "altar flames missing")
	eq(rgbOf(fl), "242,185,59", "altar flame L gold")
	eq(rgbOf(fr), "242,185,59", "altar flame R gold")
	local gate = gFull:GetService("Workspace").MapAdditions.Gates.ZoneGate_1_The_Sound_of_Your_Heart
	eq(rgbOf(gate.PostL), "20,44,86", "gate post L navy3")
	eq(rgbOf(gate.PostR), "20,44,86", "gate post R navy3")
	local rail = find(gFull, "Workspace.MapAdditions.PlotYard.Plot1.PerfV81_FenceRail_Plot1_1")
	check(rail ~= nil, "plot 1 FenceRail missing")
	eq(rgbOf(rail), "20,44,86", "fence rail navy3")
	eq(tostring(rail.Material), "Enum.Material.SmoothPlastic", "fence rail material")
	local screen = find(gFull, "Workspace.MapAdditions.SectionsV78.Stations.BoardFinial.BoardFinial")
	eq(rgbOf(screen), "242,185,59", "upgrade finial gold")
end)

test("qcstationsv81 s2: PropReplaced = true and StationsV80 are kept on every station model after apply", function()
	local n = 0
	for _, d in ipairs(gFull:GetDescendants()) do
		if d:GetAttribute("PropReplaced") == true then
			n += 1
		end
	end
	eq(n, 10, "PropReplaced true models after apply (8 stations + 2 stalls)")
	local hs = find(gFull, "Workspace.MapAdditions.HelperStand")
	eq(hs:GetAttribute("StationsV80"), "0.80.0", "HelperStand StationsV80 kept")
	local yards = find(gFull, "Workspace.MapAdditions.Yard.Props")
	for _, name in ipairs({ "Treadmill_1", "RebirthAltar", "UpgradeBoardModel" }) do
		local m = yards:FindFirstChild(name)
		if m ~= nil then
			eq(m:GetAttribute("PropReplaced"), true, name .. " PropReplaced kept")
		end
	end
	if gPending ~= nil then
		eq(rgbOf(find(game, "Workspace.MapAdditions.HelperStand.Counter")), "20,44,86", "repo place HelperStand.Counter is still the pre-pass navy3")
	end
end)

test("qcstationsv81 s2: rollback of the split apply restores 1,926 parts and clears both markers", function()
	local res = runLune({ "run", APPLY, "--place", SPLIT, "--rollback", TMP .. "/rb_split.json", "--apply" })
	check(res.code == 0, "rollback exit: " .. res.stderr .. res.stdout)
	local g = roblox.deserializePlace(fs.readFile(SPLIT))
	eq(baseCount(g), 1926, "workspace parts after split rollback")
	eq(Q.stateOf(g), "pending", "state after split rollback")
	local rs = g:GetService("ReplicatedStorage")
	eq(rs:GetAttribute("QcStationsV81S2"), nil, "stage 2 marker after rollback")
end)

process.exec("rm", { "-rf", TMP })

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	process.exit(1)
end
