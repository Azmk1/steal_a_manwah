--!strict
-- apply_qcstationsv81.luau: Stations and Signs QC pass V81, apply + rollback (headless, no Studio).
-- DESIGN AND TOOLS ONLY: run this only in the publisher chat. It writes the target place only
-- when --apply is given. It never bumps GameConfig.Version, never adds scripts, textures or asset
-- ids, never publishes.
--
-- Run from the repo root (or devtools/):
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau                    -- dry run: validates, writes nothing
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --apply            -- writes Place1.rbxl + rollback_qcstationsv81.json
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --apply --stage 1  -- stage 1 only
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --apply --stage 2  -- stage 2 only (needs stage 1 applied)
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --stage 3        -- stage 3 dry run (needs stages 1 + 2 applied)
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --stage 3 --apply -- writes Place1.rbxl + rollback_stage3_qcstationsv81.json
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --rollback devtools/qcstationsv81/rollback_stage3_qcstationsv81.json --apply
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --apply --place /tmp/Place_qcstations_test.rbxl
--   lune run devtools/qcstationsv81/apply_qcstationsv81.luau --rollback devtools/qcstationsv81/rollback_qcstationsv81.json --apply
-- Options: --place <path>, --stage all|1|2|3, --rollback <json>, --rollback-out <json>, --spec <path>.
--   --stage all stays stages 1 + 2. Stage 3 is opt in (--stage 3) and needs state "applied".
--
-- Stage 1: 252 anchored position / size edits on existing parts (helper stand, rebirth altar,
--   upgrade board, 5 plots, 6 zone gates). 0 parts added or removed, 0 scripts edited.
--   Marker QcStationsV81 = "V81-QC-S".
-- Stage 2: 131 colour / material edits + 66 new trim and sign-frame parts (workspace 1,926 ->
--   1,992, total 2,819 -> 2,885, draw-call proxies 2,830 -> 2,896 of 3,000; 0 textures, 0 asset
--   ids, 0 scripts). Marker QcStationsV81S2 = "V81-QC-S2".
-- Stage 3: 32 position / size edits + 103 GUI property edits (Size / Position / offsets / text
--   wrap / colours; no Text word changes) + 12 invisible 1x1x1 billboard anchor parts removed
--   after their billboards move onto the plates (workspace 1,992 -> 1,980, total 2,885 -> 2,873,
--   proxies 2,896 -> 2,884; 0 parts added, 0 textures, 0 asset ids, 0 scripts, 0 mesh uploads).
--   Marker QcStationsV81S3 = "V81-QC-S3". Its own manifest: rollback_stage3_qcstationsv81.json.
-- Idempotent: absolute edits; a second --apply writes nothing. Stage 1+2 rollback restores every
-- touched part, removes every added part, restores the PlotMachineLogic source and clears both
-- markers. Stage 3 rollback restores its part snapshots and GUI props, recreates the 12 removed
-- anchors and clears the stage 3 marker only (stages 1 + 2 stay applied).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local QcStationsV81 = require("./QcStationsV81")

local Vector3 = roblox.Vector3
local Color3 = roblox.Color3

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

local DEV = if isFile("devtools/qcstationsv81/qcstations_v81.json") then "devtools/qcstationsv81/" elseif isFile("qcstationsv81/qcstations_v81.json") then "qcstationsv81/" else "../devtools/qcstationsv81/"
local PLACE_REL = if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl"

local apply = table.find(args, "--apply") ~= nil
local placePath = flag("--place") or PLACE_REL
local specPath = flag("--spec") or (DEV .. "qcstations_v81.json")
local stage = flag("--stage") or "all"
if stage ~= "all" and stage ~= "1" and stage ~= "2" and stage ~= "3" then
	error("--stage must be all, 1, 2 or 3")
end
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-out")
	or (if stage == "3" then
		(if placePath == PLACE_REL then DEV .. "rollback_stage3_qcstationsv81.json" else placePath .. ".rollback_stage3_qcstationsv81.json")
	else
		(if placePath == PLACE_REL then DEV .. "rollback_qcstationsv81.json" else placePath .. ".rollback_qcstationsv81.json"))

local spec = QcStationsV81.loadSpec(specPath)
local game = roblox.deserializePlace(fs.readFile(placePath))
local rs = game:GetService("ReplicatedStorage")

local function countParts(game_: any): number
	local n = 0
	for _, d in ipairs(game_:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not isFile(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local state = QcStationsV81.stateOf(game)
	if state == "pending" then
		print(string.format("[qcstationsv81] already rolled back: ReplicatedStorage has no %s / %s marker. No changes written.", QcStationsV81.Marker, QcStationsV81.MarkerS2))
		process.exit(0)
	end
	if state == "invalid" then
		error(string.format("marker mismatch: %s=%s, %s=%s, %s=%s; refusing to roll back", QcStationsV81.Marker, tostring(rs:GetAttribute(QcStationsV81.Marker)), QcStationsV81.MarkerS2, tostring(rs:GetAttribute(QcStationsV81.MarkerS2)), QcStationsV81.MarkerS3, tostring(rs:GetAttribute(QcStationsV81.MarkerS3))))
	end
	if rb.version == QcStationsV81.MarkerS3Value then
		-- ===== stage 3 rollback: parts + GUI props + the 12 removed anchors; stage 3 marker only =====
		if state == "applied" then
			print("[qcstationsv81] stage 3 is not applied (state=applied): nothing to roll back. No changes written.")
			process.exit(0)
		end
		for _, rec in ipairs(rb.parts or {}) do
			local part = QcStationsV81.resolve(game, rec.path)
			if part == nil or not part:IsA("BasePart") then
				error("stage 3 rollback anchor missing: " .. tostring(rec.path))
			end
		end
		for _, rec in ipairs(rb.guis or {}) do
			local inst = QcStationsV81.resolveGui(game, { path = rec.path, altPath = rec.altPath, className = rec.className, face = rec.face, text = rec.text })
			if inst == nil then
				error("stage 3 rollback anchor missing (GUI): " .. tostring(rec.path))
			end
		end
		for _, rec in ipairs(rb.removed or {}) do
			if QcStationsV81.resolve(game, rec.parent) == nil then
				error("stage 3 rollback anchor missing (parent of removed part): " .. tostring(rec.parent))
			end
			if QcStationsV81.resolve(game, rec.path) ~= nil then
				error("stage 3 rollback target already exists: " .. tostring(rec.path))
			end
		end
		for _, p in ipairs(rb.removes or {}) do
			if QcStationsV81.resolve(game, p) ~= nil then
				error("stage 3 rollback: anchor part still present (stage 3 not fully applied): " .. p)
			end
		end
		print(string.format("[qcstationsv81] %s ROLLBACK%s", QcStationsV81.MarkerS3Value, if apply then "" else " (DRY RUN)"))
		print(string.format("  restore %d part snapshots, restore %d GUI anchors, recreate %d removed anchors, clear the stage 3 marker only", #(rb.parts or {}), #(rb.guis or {}), #(rb.removed or {})))
		if apply then
			for _, rec in ipairs(rb.parts or {}) do
				QcStationsV81.restorePart(game, rec)
			end
			-- the removed anchors come back before the GUI props because a gate speed billboard
			-- moves back under its SpeedReqAnchor part (Parent) and adornee (Adornee)
			local recreated = 0
			for _, rec in ipairs(rb.removed or {}) do
				if QcStationsV81.recreateRemoved(game, rec) ~= nil then
					recreated += 1
				end
			end
			for _, rec in ipairs(rb.guis or {}) do
				local inst = QcStationsV81.resolveGui(game, { path = rec.path, altPath = rec.altPath, className = rec.className, face = rec.face, text = rec.text })
				for prop, want in pairs(rec.props) do
					if not QcStationsV81.writeGuiProp(game, inst, prop, want) then
						error("stage 3 rollback target missing for " .. tostring(prop) .. ": " .. tostring(want.v))
					end
				end
			end
			rs:SetAttribute(QcStationsV81.MarkerS3, nil)
			fs.writeFile(placePath, roblox.serializePlace(game))
			print(string.format("  recreated %d anchors, restored %d GUI anchors; workspace parts now %d", recreated, #(rb.guis or {}), countParts(game)))
			print(string.format("  WROTE %s (stage 3 rolled back; markers %s=%s, %s=%s kept)", placePath, QcStationsV81.Marker, tostring(rs:GetAttribute(QcStationsV81.Marker)), QcStationsV81.MarkerS2, tostring(rs:GetAttribute(QcStationsV81.MarkerS2))))
		else
			print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
		end
		process.exit(0)
	end
	if state == "stage3" then
		error("stage 3 is applied (V81-QC-S3): roll back with rollback_stage3_qcstationsv81.json first")
	end
	local restored, missingParts = 0, 0
	for _, rec in ipairs(rb.parts or {}) do
		local part = QcStationsV81.resolve(game, rec.path)
		if part == nil or not part:IsA("BasePart") then
			missingParts += 1
		else
			restored += 1
		end
	end
	for _, rec in ipairs(rb.scripts or {}) do
		local inst = QcStationsV81.resolve(game, rec.path)
		if inst == nil or not inst:IsA("LuaSourceContainer") or type(rec.source) ~= "string" then
			error("rollback anchor missing: " .. tostring(rec.path))
		end
	end
	if missingParts > 0 then
		error(string.format("rollback anchor missing: %d part snapshot(s) not found in the place", missingParts))
	end
	print(string.format("[qcstationsv81] %s ROLLBACK%s", QcStationsV81.MarkerS2Value, if apply then "" else " (DRY RUN)"))
	print(string.format("  restore %d part snapshots, remove %d added parts, restore %d script source(s), clear both markers", restored, #(rb.adds or {}), #(rb.scripts or {})))
	if apply then
		for _, rec in ipairs(rb.parts or {}) do
			QcStationsV81.restorePart(game, rec)
		end
		local removed = 0
		for _, path in ipairs(rb.adds or {}) do
			local part = QcStationsV81.resolve(game, path)
			if part ~= nil then
				part:Destroy()
				removed += 1
			end
		end
		for _, rec in ipairs(rb.scripts or {}) do
			QcStationsV81.resolve(game, rec.path).Source = rec.source
		end
		rs:SetAttribute(QcStationsV81.Marker, nil)
		rs:SetAttribute(QcStationsV81.MarkerS2, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  removed %d added parts; workspace parts now %d", removed, countParts(game)))
		print(string.format("  WROTE %s (rolled back, both markers cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local state = QcStationsV81.stateOf(game)
if state == "invalid" then
	error(string.format("ReplicatedStorage markers are mixed (%s=%s, %s=%s, %s=%s); refusing to continue", QcStationsV81.Marker, tostring(rs:GetAttribute(QcStationsV81.Marker)), QcStationsV81.MarkerS2, tostring(rs:GetAttribute(QcStationsV81.MarkerS2)), QcStationsV81.MarkerS3, tostring(rs:GetAttribute(QcStationsV81.MarkerS3))))
end
if stage == "3" and (state == "pending" or state == "stage1") then
	error(string.format("stage 3 needs stages 1 + 2 applied first (state=%s, %s=%s, %s=%s); run --stage all first", state, QcStationsV81.Marker, tostring(rs:GetAttribute(QcStationsV81.Marker)), QcStationsV81.MarkerS2, tostring(rs:GetAttribute(QcStationsV81.MarkerS2))))
end
if (stage == "1" and state ~= "pending") or (stage == "2" and state ~= "stage1" and state ~= "applied") then
	print(string.format("[qcstationsv81] already applied (state=%s): stage %s has nothing to do. No changes written.", state, stage))
	print(string.format("[qcstationsv81] place file untouched: %s", placePath))
	process.exit(0)
end
if stage == "3" and state == "stage3" then
	print(string.format("[qcstationsv81] already applied (%s): markers %s=%s, %s=%s, %s=%s. No changes written.", QcStationsV81.MarkerS3Value, QcStationsV81.Marker, QcStationsV81.MarkerValue, QcStationsV81.MarkerS2, QcStationsV81.MarkerS2Value, QcStationsV81.MarkerS3, QcStationsV81.MarkerS3Value))
	print(string.format("[qcstationsv81] place file untouched: %s", placePath))
	process.exit(0)
end
if stage == "all" and (state == "applied" or state == "stage3") then
	print(string.format("[qcstationsv81] already applied (%s): markers %s=%s, %s=%s%s. No changes written.", QcStationsV81.MarkerS2Value, QcStationsV81.Marker, QcStationsV81.MarkerValue, QcStationsV81.MarkerS2, QcStationsV81.MarkerS2Value, if state == "stage3" then ", stage 3 applied (" .. QcStationsV81.MarkerS3Value .. ")" else ""))
	print(string.format("[qcstationsv81] place file untouched: %s", placePath))
	process.exit(0)
end

local gameConfig = rs:FindFirstChild("GameConfig")
local versionLine = "unknown"
if gameConfig ~= nil and gameConfig:IsA("LuaSourceContainer") then
	versionLine = string.match(gameConfig.Source, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"
end

local doS1 = stage == "all" or stage == "1"
local doS2 = stage == "all" or stage == "2"
local doS3 = stage == "3"
if stage == "2" and state == "pending" then
	error("stage 2 needs stage 1 applied first (ReplicatedStorage." .. QcStationsV81.Marker .. " is missing); run --stage 1 or --stage all")
end

local partsBefore = countParts(game)
print(string.format("[qcstationsv81] %s %s (stage %s)", if doS3 then QcStationsV81.MarkerS3Value else QcStationsV81.MarkerS2Value, if apply then "APPLY" else "DRY RUN", stage))
print(string.format("  place        : %s (GameConfig.Version stays %s, not a release)", placePath, versionLine))

local s1 = if doS1 then QcStationsV81.stage1Diff(game, spec) else { pending = {}, already = 0, missing = 0 }
if s1.missing > 0 then
	error(string.format("stage 1 anchors missing: %d part(s) not found", s1.missing))
end
local sd = { pending = {}, already = 0, missing = 0 }
local s2 = if doS2 then QcStationsV81.stage2EditDiff(game, spec) else { pending = {}, already = 0, missing = 0 }
if s2.missing > 0 then
	error(string.format("stage 2 anchors missing: %d part(s) not found", s2.missing))
end
local ad = if doS2 then QcStationsV81.stage2AddDiff(game, spec) else { missing = {}, present = 0 }
local p3 = if doS3 then QcStationsV81.stage3PartDiff(game, spec) else { pending = {}, already = 0, missing = 0 }
if p3.missing > 0 then
	error(string.format("stage 3 anchors missing: %d part(s) not found", p3.missing))
end
local g3 = if doS3 then QcStationsV81.stage3GuiDiff(game, spec) else { pending = {}, already = 0, missing = {} }
if #g3.missing > 0 then
	error(string.format("stage 3 GUI anchors missing: %d of %d (first: %s)", #g3.missing, #spec.stage3.guiEdits, tostring(g3.missing[1].path)))
end
local r3 = if doS3 then QcStationsV81.stage3RemoveDiff(game, spec) else { pending = {}, already = 0 }

local changes = #s1.pending + #s2.pending + #ad.missing + #p3.pending + #g3.pending + #r3.pending
local needMarker1 = doS1 and rs:GetAttribute(QcStationsV81.Marker) ~= QcStationsV81.MarkerValue
local needMarker2 = doS2 and rs:GetAttribute(QcStationsV81.MarkerS2) ~= QcStationsV81.MarkerS2Value
local needMarker3 = doS3 and rs:GetAttribute(QcStationsV81.MarkerS3) ~= QcStationsV81.MarkerS3Value
if changes == 0 and not needMarker1 and not needMarker2 and not needMarker3 then
	print("  changes      : 0 (every edit is already in place)")
	print("  dry run only: no file written; nothing to apply.")
	process.exit(0)
end

if doS3 then
	print(string.format("  stage 3      : %d / %d part edits to apply (%d already), %d / %d GUI property edits to apply (%d already, %d missing), %d / %d anchor parts to remove (%d already)",
		#p3.pending, #spec.stage3.partEdits, p3.already, #g3.pending, #spec.stage3.guiEdits, g3.already, #g3.missing, #r3.pending, #spec.stage3.removes, r3.already))
	print(string.format("  changes      : %d (%d stage 3 part edits, %d stage 3 GUI edits, %d anchor parts removed)", #p3.pending + #g3.pending + #r3.pending, #p3.pending, #g3.pending, #r3.pending))
else
	print(string.format("  stage 1      : %d / %d part edits to apply (%d already), 0 script edits, 0 parts added or removed",
		#s1.pending, #spec.stage1.partEdits, s1.already))
	print(string.format("  stage 2      : %d / %d colour-material edits to apply (%d already), %d / %d new parts to add (%d already)",
		#s2.pending, #spec.stage2.partEdits, s2.already, #ad.missing, #spec.stage2.adds, ad.present))
	print(string.format("  changes      : %d (%d stage 1 part edits, %d stage 2 property edits, %d new parts)", changes, #s1.pending, #s2.pending, #ad.missing))
end

-- Guard: budget and no textures / scripts added. Stage 3 only removes parts (never adds).
local partsAfter = partsBefore + #ad.missing - #r3.pending
if partsAfter > spec.budget.cap then
	error(string.format("guard failed: workspace parts %d would exceed the cap %d", partsAfter, spec.budget.cap))
end
local expectedAfter = partsBefore + (if doS2 then #spec.stage2.adds else 0) - (if doS3 then #spec.stage3.removes else 0)
if partsAfter ~= expectedAfter then
	error("guard failed: workspace part count does not match the plan")
end
if doS3 and partsAfter >= partsBefore then
	error("guard failed: stage 3 must not grow the part count")
end

if not apply then
	print("  dry run only: no file written. Re-run with --apply to write the place.")
	process.exit(0)
end

-- ===== build the rollback record BEFORE changing anything =====
local rb: any = { version = QcStationsV81.MarkerS2Value, marker = QcStationsV81.Marker, markerS2 = QcStationsV81.MarkerS2, markerS3 = QcStationsV81.MarkerS3, gameConfigVersionAtApply = versionLine, parts = {}, scripts = {}, adds = {} }
if doS3 then
	-- stage 3 has its own manifest: nothing from stages 1 + 2, so undoing stage 3 never touches them
	rb.version = QcStationsV81.MarkerS3Value
	rb.marker = QcStationsV81.MarkerS3
	rb.guis = {}
	rb.removes = {}
	rb.removed = {}
end
if isFile(rollbackOut) and state == "stage1" then
	-- merge with an earlier stage 1 manifest so one rollback always undoes the whole pass.
	-- A pending place starts from a fresh manifest so a committed applied-state manifest
	-- can never duplicate the added parts on a clean re-apply.
	local ok, prev = pcall(function()
		return serde.decode("json", fs.readFile(rollbackOut))
	end)
	if ok and type(prev) == "table" and prev.version == QcStationsV81.MarkerS2Value then
		rb.parts = prev.parts or {}
		rb.scripts = prev.scripts or {}
		rb.adds = prev.adds or {}
	end
end
local seenPart: { [string]: boolean } = {}
for _, rec in ipairs(rb.parts) do
	seenPart[rec.path] = true
end
local seenAdd: { [string]: boolean } = {}
for _, path in ipairs(rb.adds) do
	seenAdd[path] = true
end
local function snap(e: any)
	local part = QcStationsV81.resolve(game, e.path)
	if part == nil then
		error("snapshot anchor missing: " .. e.path)
	end
	if not seenPart[e.path] then
		seenPart[e.path] = true
		table.insert(rb.parts, QcStationsV81.snapshotPart(game, part))
	end
end

-- ===== stage 1: position / size edits =====
if doS1 then
	for _, e in ipairs(s1.pending) do
		snap(e)
	end
	for _, e in ipairs(s1.pending) do
		local part = QcStationsV81.resolve(game, e.path)
		if e.pos ~= nil then
			part.CFrame = QcStationsV81.position(part, e.pos)
		end
		if e.size ~= nil then
			part.Size = Vector3.new(e.size[1], e.size[2], e.size[3])
		end
	end
end

-- ===== stage 2: colour / material edits, then new parts =====
if doS2 then
	for _, e in ipairs(s2.pending) do
		snap(e)
	end
	for _, e in ipairs(s2.pending) do
		local part = QcStationsV81.resolve(game, e.path)
		if e.rgb ~= nil then
			part.Color = Color3.fromRGB(e.rgb[1], e.rgb[2], e.rgb[3])
		end
		if e.material ~= nil then
			part.Material = (roblox.Enum.Material :: any)[e.material]
		end
	end
	for _, a in ipairs(ad.missing) do
		if QcStationsV81.createAdd(game, a) == nil then
			error("stage 2 add parent missing: " .. a.parent)
		end
		local addPath = QcStationsV81.addPath(a)
		if not seenAdd[addPath] then
			seenAdd[addPath] = true
			table.insert(rb.adds, addPath)
		end
	end
end

-- ===== stage 3: snapshots first, then part / GUI edits, then the anchor removals =====
if doS3 then
	for _, e in ipairs(p3.pending) do
		snap(e)
	end
	for _, ed in ipairs(g3.pending) do
		local inst = QcStationsV81.resolveGui(game, ed)
		if inst == nil then
			error("stage 3 GUI snapshot anchor missing: " .. ed.path)
		end
		local oldProps: any = {}
		for prop in pairs(ed.props) do
			oldProps[prop] = QcStationsV81.captureGuiProp(game, inst, prop)
		end
		table.insert(rb.guis, { path = ed.path, altPath = ed.altPath, className = ed.className, face = ed.face, text = ed.text, props = oldProps })
	end
	for _, r in ipairs(r3.pending) do
		local part = QcStationsV81.resolve(game, r.path)
		if part == nil then
			error("stage 3 removed-anchor snapshot missing: " .. r.path)
		end
		table.insert(rb.removes, r.path)
		table.insert(rb.removed, QcStationsV81.snapshotRemoved(game, part))
	end
	for _, e in ipairs(p3.pending) do
		local part = QcStationsV81.resolve(game, e.path)
		if e.pos ~= nil then
			part.CFrame = QcStationsV81.position(part, e.pos)
		end
		if e.size ~= nil then
			part.Size = Vector3.new(e.size[1], e.size[2], e.size[3])
		end
		if e.rgb ~= nil then
			part.Color = Color3.fromRGB(e.rgb[1], e.rgb[2], e.rgb[3])
		end
		if e.material ~= nil then
			part.Material = (roblox.Enum.Material :: any)[e.material]
		end
	end
	for _, ed in ipairs(g3.pending) do
		if not QcStationsV81.applyGuiEdit(game, ed) then
			error("stage 3 GUI edit failed to apply: " .. ed.path)
		end
	end
	for _, r in ipairs(r3.pending) do
		local part = QcStationsV81.resolve(game, r.path)
		if part ~= nil then
			part:Destroy()
		end
	end
end

-- ===== markers =====
if doS1 then
	rs:SetAttribute(QcStationsV81.Marker, QcStationsV81.MarkerValue)
end
if doS2 then
	rs:SetAttribute(QcStationsV81.MarkerS2, QcStationsV81.MarkerS2Value)
end
if doS3 then
	rs:SetAttribute(QcStationsV81.MarkerS3, QcStationsV81.MarkerS3Value)
end

local finalParts = countParts(game)
fs.writeFile(rollbackOut, serde.encode("json", rb, true))
fs.writeFile(placePath, roblox.serializePlace(game))
if doS3 then
	print(string.format("  workspace    : %d -> %d parts (%d base parts, %d cap); stage 3 rollback manifest %d part snapshots, %d GUI anchors, %d removed anchors",
		partsBefore, finalParts, finalParts, spec.budget.cap, #rb.parts, #rb.guis, #rb.removed))
else
	print(string.format("  workspace    : %d -> %d parts (%d base parts, %d cap); rollback manifest %d part snapshots, %d added parts, %d script source(s)",
		partsBefore, finalParts, finalParts, spec.budget.cap, #rb.parts, #rb.adds, #rb.scripts))
end
print(string.format("  WROTE %s", placePath))
print(string.format("  WROTE %s", rollbackOut))
process.exit(0)
