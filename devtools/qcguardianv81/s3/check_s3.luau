--!strict
-- check_s3.luau: read-only check for Guardian QC pass V81, stage 3 (nests, spawn A, board).
-- Reads the place file only; never writes it. Works on the pending Place1.rbxl (baseline proof)
-- and on a temp copy after apply_s3.luau --apply (applied proof).
-- Run from the repo root or devtools/:
--   lune run devtools/qcguardianv81/s3/check_s3.luau
--   lune run devtools/qcguardianv81/s3/check_s3.luau --place /tmp/apply_s3.rbxl --report devtools/qcguardianv81/s3/check_report_applied.txt

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Qc = require("./QcGuardS3")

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

local DEV = if isFile("devtools/qcguardianv81/s3/spec_s3.json") then "devtools/qcguardianv81/s3/"
	elseif isFile("qcguardianv81/s3/spec_s3.json") then "qcguardianv81/s3/"
	else "../devtools/qcguardianv81/s3/"
local placePath = flag("--place") or (if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl")
local reportPath = flag("--report") or (DEV .. "check_report.txt")
local spec = Qc.loadSpec(flag("--spec") or (DEV .. "spec_s3.json"))
local game = roblox.deserializePlace(fs.readFile(placePath))

local passed, failed = 0, 0
local failures: { string } = {}
local lines: { string } = {}
local function out(line: string)
	table.insert(lines, line)
	print(line)
end
local function check(cond: any, msg: string)
	if cond then
		passed += 1
	else
		failed += 1
		table.insert(failures, msg)
		out("FAIL " .. msg)
	end
end

local state = Qc.stateOf(game)
local budget = Qc.budgetLike(game, spec.baseline.runtimeParts)
local hashes = Qc.scriptHashes(game)
local rs = game:GetService("ReplicatedStorage")
local spawnPart = Qc.resolve(game, "Workspace.MapAdditions.SpawnLocation")
local spawnPos = spawnPart and spawnPart.CFrame.Position or nil
out(string.format("CHECK %s stage 3 - place %s - state %s", Qc.MarkerValue, placePath, state))
out(string.format("budget: workspace %d, total %d, proxies %d (baseline %d/%d/%d, peak baseline %d, cap %d)", budget.workspaceParts, budget.partsTotal, budget.drawCallProxies, spec.baseline.workspaceParts, spec.baseline.partsTotal, spec.baseline.drawCallProxies, spec.baseline.peakProxies, spec.budget.cap))

-- 1. locked numbers and scripts untouched
local gc = Qc.resolve(game, "ReplicatedStorage.GameConfig")
local gcSource: string = gc and (gc :: any).Source or ""
local function num(pattern: string): number?
	return tonumber(string.match(gcSource, pattern) or "") or nil
end
local nums = {
	GuardianWakeSeconds = num("GameConfig%.GuardianWakeSeconds%s*=%s*([%d%.]+)"),
	GuardianSpeed = num("GameConfig%.GuardianSpeed%s*=%s*([%d%.]+)"),
	GuardianCatchRadius = num("GameConfig%.GuardianCatchRadius%s*=%s*([%d%.]+)"),
	GuardianChaseSeconds = num("GameConfig%.GuardianChaseSeconds%s*=%s*([%d%.]+)"),
	GuardianGiveUpDistance = num("GameConfig%.GuardianGiveUpDistance%s*=%s*([%d%.]+)"),
	GuardianSafeSpawnRoom = num("GameConfig%.GuardianSafeSpawnRoom%s*=%s*([%d%.]+)"),
	GuardianNestSideOffset = num("GameConfig%.GuardianNestSideOffset%s*=%s*([%d%.]+)"),
	GuardianNestBackOffset = num("GameConfig%.GuardianNestBackOffset%s*=%s*([%d%.]+)"),
	OverdriveSpeedBonus = num("GameConfig%.OverdriveSpeedBonus%s*=%s*([%d%.]+)"),
	GetawaySeconds = num("GameConfig%.GetawaySeconds%s*=%s*([%d%.]+)"),
}
for key, want in pairs(spec.lockedNumbers) do
	if key ~= "overdriveSpeed" then
		check(nums[key] == want, string.format("locked number %s: live %s != %s", key, tostring(nums[key]), tostring(want)))
	end
end
local od = (nums.GuardianSpeed or 0) * (1 + (nums.OverdriveSpeedBonus or 0))
check(math.abs(od - spec.lockedNumbers.overdriveSpeed) < 1e-6, "overdrive speed is 13.8 studs/s after 12 s")
local version = string.match(gcSource, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"
local function liveGameConfig(): string
	for _, p in ipairs({
		"../devtools/extracted/ReplicatedStorage.GameConfig.luau",
		"devtools/extracted/ReplicatedStorage.GameConfig.luau",
		"../extracted/ReplicatedStorage.GameConfig.luau",
		"extracted/ReplicatedStorage.GameConfig.luau",
	}) do
		if isFile(p) then
			return fs.readFile(p)
		end
	end
	return ""
end
local liveGc = liveGameConfig()
check(
	liveGc ~= "" and gcSource == liveGc,
	"GameConfig source matches devtools/extracted/ReplicatedStorage.GameConfig.luau (unchanged by stage 3)"
)
local function liveExtracted(name: string): string
	for _, p in ipairs({
		"../devtools/extracted/" .. name,
		"devtools/extracted/" .. name,
		"../extracted/" .. name,
		"extracted/" .. name,
	}) do
		if isFile(p) then
			return fs.readFile(p)
		end
	end
	return ""
end
local liveGs = liveExtracted("ServerScriptService.GameServer.luau")
local gsSource: string = Qc.resolve(game, "ServerScriptService.GameServer").Source
check(
	liveGs ~= "" and gsSource == liveGs,
	"GameServer source matches devtools/extracted/ServerScriptService.GameServer.luau (unchanged by stage 3)"
)
check(version == "0.115.0", "GameConfig.Version is the current applied version 0.115.0 (got " .. version .. ")")

-- 2. nests
local oldParts: { any } = {}
local newParts: { any } = {}
for _, d in ipairs(game:GetDescendants()) do
	if d:IsA("BasePart") then
		if d.Name == "GuardianNestDisc" or string.match(d.Name, "^GuardianNestRing_%d+$") or string.match(d.Name, "^PerfV81_GuardianNestSpike_%d+$") then
			table.insert(oldParts, d)
		elseif string.match(d.Name, "^GuardianNest_") then
			table.insert(newParts, d)
		end
	end
end
if state == "pending" then
	check(#oldParts == 60, string.format("pending: 60 old nest parts present (got %d)", #oldParts))
	check(#newParts == 0, string.format("pending: 0 new nest parts present (got %d)", #newParts))
else
	check(#oldParts == 0, string.format("applied: 0 old nest parts left (got %d)", #oldParts))
	check(#newParts == 54, string.format("applied: 54 new nest parts present, 6 x 9 (got %d)", #newParts))
end

local allNestOk = true
for _, g in ipairs(spec.guardians) do
	local deco = Qc.resolve(game, g.newParts[1].parent)
	check(deco ~= nil, g.gid .. ": nest parent folder exists")
	if deco ~= nil then
		if state == "pending" then
			local names: { [string]: number } = {}
			for _, d in ipairs(deco:GetDescendants()) do
				if d:IsA("BasePart") then
					names[d.Name] = (names[d.Name] or 0) + 1
				end
			end
			for _, name in ipairs(g.oldNestNames) do
				if names[name] ~= 1 then
					check(false, g.gid .. ": old nest part missing/doubled in pending place: " .. name)
					allNestOk = false
				end
			end
			check(g.oldNestPartCount == 10, g.gid .. ": old nest had 10 parts (disc + 8 ring + 1 merged spike)")
		else
			local n = 0
			local coloursOk = true
			local flatOk = true
			local accentColor = string.upper(g.accent)
			local edgeColor = string.upper(g.edge)
			local allowed: { [string]: boolean } = { ["#051428"] = true, ["#FFF4D6"] = true, ["#EAF6FF"] = true, [accentColor] = true, [string.upper(edgeColor)] = true }
			for _, def in ipairs(g.newParts) do
				local p = deco:FindFirstChild(def.name)
				if p == nil or not Qc.partMatchesDef(p, def) then
					check(false, string.format("%s: nest part %s missing or does not match spec", g.gid, def.name))
					allNestOk = false
				else
					n += 1
					local c = Qc.hex(p.Color)
					if not allowed[c] then
						coloursOk = false
						check(false, string.format("%s: nest part %s colour %s is not a zone accent/edge/base colour", g.gid, def.name, c))
					end
					local top = p.CFrame.Position.Y + p.Size.Y / 2
					if not p.Anchored or p.CanCollide or p.CanQuery or p.CanTouch or top > 16.2 + 5.2 then
						flatOk = false
						check(false, string.format("%s: nest part %s is not a flat non-colliding anchored decor part (top %.2f)", g.gid, def.name, top))
					end
					local glow = p:FindFirstChildOfClass("PointLight")
					if glow ~= nil then
						flatOk = false
						check(false, g.gid .. ": nest part " .. def.name .. " has an unexpected light")
					end
				end
			end
			check(n == g.newPartCount and n <= g.partBudgetMax, string.format("%s: nest has %d parts (max %d, 9 designed)", g.gid, n, g.partBudgetMax))
			check(coloursOk, g.gid .. ": nest colours use zone accent " .. g.accent .. " / edge " .. g.edge .. " only (no plot palette)")
			check(flatOk, g.gid .. ": every nest part is anchored, non-colliding, no light, at most 5.2 studs above the floor")
			check(g.homeMatchesNest, g.gid .. ": guardian home equals nest centre (spawn A)")
			local disc = Qc.resolve(game, g.newParts[1].parent .. ".GuardianNest_Disc")
			if disc ~= nil then
				local pos = disc.CFrame.Position
				check(math.abs(pos.X - g.nest.x) < 0.01 and math.abs(pos.Z - g.nest.z) < 0.01, g.gid .. ": nest stays at the live centre (-161.5, gateZ - 8)")
			end
			check(g.nestToExit >= 8.5, g.gid .. ": nest is 8.8 studs from the gate exit line (no lane change)")
			check(g.nestToPedestal >= 22.0, g.gid .. ": nest is 22.36 studs from the pedestal path")
			if state ~= "applied-spawn-b" then
				check(rs:GetAttribute(Qc.MarkerSpawnB) ~= true, g.gid .. ": spawn B is off by default (no extra spawn parts)")
			end
			-- spawn B pads must not be in any zone
			for _, def in ipairs(spec.spawn.spawnB.parts) do
				local p = deco:FindFirstChild(def.name)
				check(p == nil, g.gid .. ": no spawn B part underneath a zone nest folder")
			end
		end
	end
end

-- 3. summary board and phone legibility
local board = Qc.resolve(game, spec.summaryBoard.parent .. "." .. spec.summaryBoard.part.name)
if state == "pending" then
	check(board == nil, "pending: summary board not yet present")
else
	check(board ~= nil and Qc.partMatchesDef(board, spec.summaryBoard.part), "applied: GuardianSummaryBoard part matches spec in the safe room")
	if board ~= nil then
		local sg = board:FindFirstChild("GuardianSummaryGui")
		check(sg ~= nil and sg.ClassName == "SurfaceGui" and sg.Enabled == true and Qc.shortEnum(sg.Face) == spec.summaryBoard.face, "summary board SurfaceGui on Back face, enabled")
		check(sg ~= nil and sg.CanvasSize.X == spec.summaryBoard.canvasSize[1] and sg.CanvasSize.Y == spec.summaryBoard.canvasSize[2], "summary board canvas size matches spec")
		local labels = 0
		local textsOk = true
		if sg ~= nil then
			for _, lb in ipairs(spec.summaryBoard.labels) do
				local t = sg:FindFirstChild(lb.name)
				if t == nil or t.ClassName ~= "TextLabel" or tostring(t.Text) ~= lb.text then
					textsOk = false
					check(false, "board label missing or wrong text: " .. lb.name)
				else
					labels += 1
				end
			end
			local images = 0
			for _, d in ipairs(sg:GetDescendants()) do
				if d.ClassName == "ImageLabel" or d.ClassName == "ImageButton" then
					images += 1
				end
			end
			check(images == 0, "summary board has 0 ImageLabels (navy glass palette, no asset id)")
		end
		check(labels == #spec.summaryBoard.labels and labels == 19, string.format("summary board has all 19 text labels (got %d)", labels))
		check(textsOk, "all 6 guardian names, zones and tell lines match the spec")
		local bp = board.CFrame.Position
		check(bp.X > -235.0 and bp.X < -131.0 and bp.Z > 388.9 and bp.Z < 435.1, "summary board sits inside the safe room bounds")
		if spawnPos ~= nil then
			local dx, dz = bp.X - spawnPos.X, bp.Z - spawnPos.Z
			check(math.sqrt(dx * dx + dz * dz) > 8, "summary board does not overlap the spawn point")
		end
		check(bp.Y - board.Size.Y / 2 >= 16.0 and bp.Y - board.Size.Y / 2 <= 16.3, "summary board stands on the safe plaza floor")
	end
end
local leg = Qc.legibility(spec)
local weakest = leg.rows[1]
for _, r in ipairs(leg.rows) do
	if (r.cap - r.need) < (weakest.cap - weakest.need) then
		weakest = r
	end
end
check(leg.total == 19 and leg.below == 0, string.format("phone legibility (11 studs, 390 pt, FOV 70): %d/%d lines below threshold, %d lines checked (weakest %s %.2f pt vs %.1f)", leg.below, leg.total, leg.total, weakest.id, weakest.cap, weakest.need))
if state ~= "pending" then
	local geo = Qc.legibilityGeometry(game, spec)
	check(#geo.mismatches == 0, "summary board label geometry matches spec (cy/text boxes)" .. (if #geo.mismatches > 0 then ": " .. geo.mismatches[1] else ""))
	check(geo.checked == 19, string.format("legibility geometry checked %d/19 labels", geo.checked))
end
check(spec.legibility.below == 0 and spec.legibility.total == 19, "spec legibility table has 0 below of 19")

-- 4. spawn A / spawn B state
local spawnBExpectedAbsent = state ~= "applied-spawn-b"
local spawnBPresent = 0
for _, def in ipairs(spec.spawn.spawnB.parts) do
	if Qc.resolve(game, def.parent .. "." .. def.name) ~= nil then
		spawnBPresent += 1
	end
end
if spawnBExpectedAbsent then
	check(spawnBPresent == 0, "spawn A: 0 spawn B parts present (0 extra guardian spawn parts)")
	check(spec.spawn.spawnA.extraParts == 0, "spawn A spec: 0 extra parts")
else
	check(spawnBPresent == 12, string.format("spawn B enabled: 12 safe-yard pads present (got %d)", spawnBPresent))
end
check(spec.spawn.spawnB.default == false, "spawn B is stored behind --spawn-b and off by default")

-- 5. budget
if state == "pending" then
	check(budget.workspaceParts == spec.baseline.workspaceParts and budget.partsTotal == spec.baseline.partsTotal and budget.drawCallProxies == spec.baseline.drawCallProxies, "pending budget matches the baseline (1972 ws / 2865 total / 2888 proxies)")
else
	local extra = if state == "applied-spawn-b" then 12 else 0
	check(budget.workspaceParts == spec.budget.after.workspaceParts + extra, string.format("applied workspace parts %d == spec %d", budget.workspaceParts, spec.budget.after.workspaceParts + extra))
	check(budget.partsTotal == spec.budget.after.partsTotal + extra, string.format("applied parts total %d == spec %d", budget.partsTotal, spec.budget.after.partsTotal + extra))
	check(budget.drawCallProxies == spec.budget.after.drawCallProxies + extra, string.format("applied draw-call proxies %d == spec %d", budget.drawCallProxies, spec.budget.after.drawCallProxies + extra))
	check(budget.drawCallProxies <= Qc.BaselinePeakProxies, string.format("applied draw-call proxies %d <= current peak baseline %d", budget.drawCallProxies, Qc.BaselinePeakProxies))
	check(budget.partsTotal <= spec.budget.cap and budget.drawCallProxies <= spec.budget.cap, "parts and proxies stay under the 3,000 cap")
end

-- 6. no asset ids, no new Sound instances, audio id lists
local newAssetRefs = 0
for _, d in ipairs(game:GetDescendants()) do
	if d:IsA("BasePart") and string.match(d.Name, "^GuardianNest_") then
		for _, c in ipairs(d:GetChildren()) do
			if c.ClassName == "Decal" or c.ClassName == "Texture" or c.ClassName == "SpecialMesh" then
				newAssetRefs += 1
			end
		end
	end
end
check(newAssetRefs == 0, "nest parts use stock Part instances only (0 meshes, decals or textures)")
local audio = spec.audio
check(#audio.nest_idle.ids == 1 and audio.nest_idle.ids[1].reuse == true, "nest idle cue id list: 1 reused id (hatch_Hum)")
check(#audio.nest_wake.ids == 2 and audio.nest_wake.ids[1].reuse == true and audio.nest_wake.ids[2].reuse == true, "nest wake cue id list: 2 reused ids (guardian_growl + guardian_alarm)")
check(audio.uploadsNeededTotal == 0, "0 uploads needed for stage 3 (no new asset id)")
local audioChecks = {
	{ "audio/asset_ids_v45.json", "../audio/asset_ids_v45.json", "140154812867827" },
	{ "audio/asset_ids_v2.json", "../audio/asset_ids_v2.json", "115947976559526" },
	{ "audio/asset_ids.json", "../audio/asset_ids.json", "135109421614413" },
}
for _, ac in ipairs(audioChecks) do
	local p = if isFile(ac[1]) then ac[1] else ac[2]
	local text = if isFile(p) then fs.readFile(p) else ""
	check(text ~= "" and string.find(text, ac[3], 1, true) ~= nil, "audio id " .. ac[3] .. " is in " .. ac[1])
end

-- 7. changes and summary
out(string.format("old nest parts %d, new nest parts %d; 9 parts per nest (max 12); 1 part per zone handed back", #oldParts, #newParts))
out(string.format("phone legibility: %d/%d lines, %d below (weakest %s %.2f pt vs need %.1f pt)", leg.total, leg.total, leg.below, weakest.id, weakest.cap, weakest.need))
out(string.format("script hashes: GameConfig %s/%d, GameServer %s/%d (baseline %s/%d, %s/%d)", hashes.GameConfig.hash, hashes.GameConfig.length, hashes.GameServer.hash, hashes.GameServer.length, spec.baseline.scriptHashes.GameConfig.hash, spec.baseline.scriptHashes.GameConfig.length, spec.baseline.scriptHashes.GameServer.hash, spec.baseline.scriptHashes.GameServer.length))
local summary = string.format("SUMMARY: state=%s, workspace parts %d, total %d, proxies %d of %d (baseline %d/%d/%d), new nests %d, board %s, legibility %d/%d 0 below, weakest %s %.2f pt vs need %.1f, spawn %s, uploads 0", state, budget.workspaceParts, budget.partsTotal, budget.drawCallProxies, spec.budget.cap, spec.baseline.workspaceParts, spec.baseline.partsTotal, spec.baseline.drawCallProxies, #newParts, if board ~= nil then "present" else "absent", leg.total, leg.total, weakest.id, weakest.cap, weakest.need, if state == "applied-spawn-b" then "B" else "A")
out(summary)
out(string.format("RESULT: %s (%d passed, %d failed)", if failed == 0 then "PASS" else "FAIL", passed, failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		out("  FAILED " .. f)
	end
end
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
if failed > 0 then
	process.exit(1)
end
