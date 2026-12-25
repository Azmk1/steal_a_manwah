--!strict
-- apply_qcunitv81.luau: Unit Look QC pass V81, stage 1 colour, material and part-swap changes.
-- Headless, no Studio. DESIGN AND MODELS ONLY: never edits Place1.rbxl unless --apply is given.
--
-- Run from the REPO ROOT:
--   lune run devtools/qcunitv81/apply_qcunitv81.luau                         -- dry run: validates and writes nothing
--   lune run devtools/qcunitv81/apply_qcunitv81.luau --apply                 -- writes Place1.rbxl + rollback_qcunitv81.json
--   lune run devtools/qcunitv81/apply_qcunitv81.luau --apply --place /tmp/Place_qcunit_test.rbxl
--   lune run devtools/qcunitv81/apply_qcunitv81.luau --rollback devtools/qcunitv81/rollback_qcunitv81.json --apply
-- Options: --place <path> (default Place1.rbxl), --data <path>, --rollback <json>, --rollback-file <json>
--
-- Reads devtools/qcunitv81/qcunit_v81.json (single source of truth, written by build_qcunitv81.py).
-- For each of the 15 stage 1 units it adds ONE paint table (Unit.qcPaint) and ONE tint hook in the
-- existing Acc_* welding loop of the ServerStorage Unit_<modelAssetId> ModuleScript:
--   * tint  : MeshPart.Color = Color3.fromRGB(tint) (multiplies the authored vertex colour)
--   * material: acc.Material = Enum.Material[..] (SmoothPlastic / Neon)
-- The R15 body table, the 15 Motor6D joints, the accessory list and GameConfig.Version are never
-- edited. Idempotent: ReplicatedStorage.QcUnitV81 = "V81-QC" plus a comment marker in each module.
-- Second --apply verifies the full state and writes nothing. Any partial state fails closed.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "Place1.rbxl"
local dataPath = flag("--data") or "devtools/qcunitv81/qcunit_v81.json"
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-file")
if rollbackOut == nil then
	if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl" then
		rollbackOut = "devtools/qcunitv81/rollback_qcunitv81.json"
	else
		rollbackOut = placePath .. ".rollback_qcunitv81.json"
	end
end
if not fs.metadata("devtools") and fs.metadata("../devtools") and flag("--rollback-file") == nil then
	rollbackOut = "../devtools/qcunitv81/rollback_qcunitv81.json"
end
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local MARKER: string = data.marker
local MARKER_VALUE: string = data.markerValue
local BEGIN_MARK = "-- qcunitv81 begin"
local END_MARK = "-- qcunitv81 end"
local RIG_ANCHOR = "\nlocal Unit = {}\n"
local FRAME_LINE = "\t\tacc.CFrame = CFrame.new(a.center[1], a.center[2], a.center[3])\n"
local PAINT_HOOK = "\t\tlocal paint = UNIT.qcPaint[a.name]\n"
	.. "\t\tif paint then\n"
	.. "\t\t\tacc.Color = Color3.fromRGB(paint.tint[1], paint.tint[2], paint.tint[3])\n"
	.. "\t\t\tacc.Material = (Enum.Material :: any)[paint.material]\n"
	.. "\t\tend\n"

local game = roblox.deserializePlace(fs.readFile(placePath))
local rep = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")

local function moduleNameOf(path: string): string
	local name = string.match(path, "([%w_]+)%.lua$")
	if name == nil then
		error("bad module path in data: " .. path)
	end
	return name :: string
end

local function hexToRgb(hex: string): (number, number, number)
	local h = string.upper(hex)
	local r = tonumber(string.sub(h, 2, 3), 16)
	local g = tonumber(string.sub(h, 4, 5), 16)
	local b = tonumber(string.sub(h, 6, 7), 16)
	if r == nil or g == nil or b == nil then
		error("bad hex in data: " .. tostring(hex))
	end
	return r :: number, g :: number, b :: number
end

local function paintBlock(stage: any): string
	local order: { string } = {}
	for part in pairs(stage.paint) do
		table.insert(order, part)
	end
	table.sort(order)
	local lines = { BEGIN_MARK .. " (" .. MARKER_VALUE .. ")", "UNIT.qcPaint = {" }
	for _, part in ipairs(order) do
		local p = stage.paint[part]
		local r, g, b = hexToRgb(p.tint)
		table.insert(
			lines,
			string.format('\t%s = { tint = { %d, %d, %d }, material = "%s" },', part, r, g, b, tostring(p.material))
		)
	end
	table.insert(lines, "}")
	table.insert(lines, END_MARK)
	return table.concat(lines, "\n") .. "\n"
end

local function countOccurrences(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local i = string.find(hay, needle, pos, true)
		if i == nil then
			break
		end
		n += 1
		pos = i + #needle
	end
	return n
end

local function rigSlice(src: string): string
	local a = string.find(src, "\trig = {", 1, true)
	if a == nil then
		error("rig table anchor missing")
	end
	local b = string.find(src, "\n\taccessories = {", a, true)
	if b == nil then
		error("accessories table anchor missing")
	end
	return string.sub(src, a, b - 1)
end

local function replaceOnce(src: string, needle: string, repl: string): string
	local i = string.find(src, needle, 1, true)
	if i == nil then
		error("anchor not found")
	end
	return string.sub(src, 1, i - 1) .. repl .. string.sub(src, i + #needle)
end

local function transformModule(src: string, stage: any): string
	local block = paintBlock(stage)
	if countOccurrences(src, RIG_ANCHOR) ~= 1 then
		error("anchor failure on " .. stage.unit .. ": local Unit = {} not found exactly once")
	end
	if countOccurrences(src, FRAME_LINE) ~= 1 then
		error("anchor failure on " .. stage.unit .. ": accessory CFrame line not found exactly once")
	end
	local out = replaceOnce(src, RIG_ANCHOR, "\n" .. block .. "local Unit = {}\n")
	out = replaceOnce(out, FRAME_LINE, FRAME_LINE .. PAINT_HOOK)
	-- guard: R15 body table must be byte-identical, and both inserted pieces must be present once
	if rigSlice(out) ~= rigSlice(src) then
		error("guard failure on " .. stage.unit .. ": rig table changed")
	end
	if countOccurrences(out, BEGIN_MARK) ~= 1 or countOccurrences(out, "local paint = UNIT.qcPaint[a.name]") ~= 1 then
		error("guard failure on " .. stage.unit .. ": paint hook not inserted exactly once")
	end
	return out
end

-- ---------------------------------------------------------------------------- rollback mode
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local marker = rep:GetAttribute(MARKER)
	if marker == nil and placePath ~= nil and #rb.modules > 0 then
		local first = serverStorage:FindFirstChild(moduleNameOf(rb.modules[1].module))
		if first == nil or string.find((first :: any).Source, BEGIN_MARK, 1, true) == nil then
			error("nothing to roll back: marker absent and no paint block present")
		end
	end
	local restored = 0
	for _, rec in ipairs(rb.modules) do
		local name = moduleNameOf(rec.module)
		local inst = serverStorage:FindFirstChild(name)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			error("rollback anchor missing: ServerStorage." .. name)
		end
		if type(rec.source) ~= "string" then
			error("rollback file invalid: missing source for " .. name)
		end
		local modInst = inst :: any
		modInst.Source = rec.source
		modInst:SetAttribute(MARKER, nil)
		restored += 1
	end
	if apply then
		rep:SetAttribute(MARKER, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("[qcunit_v81] ROLLBACK complete: %d module(s) restored, marker %s cleared, wrote %s", restored, MARKER, placePath))
	else
		print(string.format("[qcunit_v81] rollback DRY RUN: would restore %d module(s); dry run only: no file written. Re-run with --rollback %s --apply to restore.", restored, rollbackArg))
	end
	process.exit(0)
end

-- ---------------------------------------------------------------------------- applied / pending state
local sources: { [string]: string } = {}
local present, absent = 0, 0
for _, stage in ipairs(data.stage1Units) do
	local name = moduleNameOf(stage.module)
	local inst = serverStorage:FindFirstChild(name)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		error("anchor missing: ServerStorage." .. name)
	end
	local src: string = (inst :: any).Source
	sources[stage.unit] = src
	if string.find(src, BEGIN_MARK, 1, true) ~= nil then
		present += 1
	else
		absent += 1
	end
end
local marker = rep:GetAttribute(MARKER)
if present == #data.stage1Units and marker ~= nil then
	if marker ~= MARKER_VALUE then
		error(string.format("ReplicatedStorage has %s=%s but this script is %s; refusing to mix versions", MARKER, tostring(marker), MARKER_VALUE))
	end
	-- verify every paint row and the hook before saying "already applied"
	for _, stage in ipairs(data.stage1Units) do
		local src = sources[stage.unit]
		if countOccurrences(src, BEGIN_MARK) ~= 1 or countOccurrences(src, END_MARK) ~= 1 then
			error("marker present but paint block is damaged in " .. tostring(stage.unit))
		end
		if countOccurrences(src, "local paint = UNIT.qcPaint[a.name]") ~= 1 then
			error("marker present but paint hook is missing in " .. tostring(stage.unit))
		end
		local _, _, block = string.find(src, BEGIN_MARK, 1, true)
		local e = string.find(src, END_MARK, block :: number, true)
		_ = e
		for part, p in pairs(stage.paint) do
			local r, g, b = hexToRgb(p.tint)
			local needle = string.format('%s = { tint = { %d, %d, %d }, material = "%s" },', part, r, g, b, tostring(p.material))
			if string.find(src, needle, 1, true) == nil then
				error(string.format("marker present but paint row missing in %s: %s", tostring(stage.unit), needle))
			end
		end
	end
	print(string.format("[qcunit_v81] already applied (%s): %d stage 1 modules carry the paint table and hook, marker %s=%s. No changes written.", MARKER_VALUE, #data.stage1Units, MARKER, MARKER_VALUE))
	print(string.format("[qcunit_v81] place file untouched: %s", placePath))
	process.exit(0)
end
if present > 0 and absent > 0 then
	error(string.format("partial apply: %d module(s) carry the paint block, %d do not; restore Place1.rbxl from git before applying", present, absent))
end
if present == 0 and marker ~= nil then
	error(string.format("marker %s=%s present but no module has the paint block; run rollback first", MARKER, tostring(marker)))
end

-- ---------------------------------------------------------------------------- pending: validate and plan
local transformed: { [string]: string } = {}
local changeCount, paintRows = 0, 0
for _, stage in ipairs(data.stage1Units) do
	transformed[stage.unit] = transformModule(sources[stage.unit], stage)
	changeCount += #stage.edits
	local n = 0
	for _ in pairs(stage.paint) do
		n += 1
	end
	paintRows += n
end
if changeCount ~= data.stage1ChangeCount then
	error(string.format("edit count mismatch: data stage1ChangeCount=%d, stage records carry %d", data.stage1ChangeCount, changeCount))
end

print(string.format("[qcunit_v81] %s %s", MARKER_VALUE, if apply then "APPLY" else "DRY RUN"))
print(string.format("  PASS anchors : %d ServerStorage unit modules found, 0 paint blocks before apply", #data.stage1Units))
print(string.format("  PASS edits   : %d change records on %d part paint rows across %d characters", changeCount, paintRows, #data.stage1Units))
print(string.format("  PASS guards  : R15 rig table byte-identical on all %d, paint block and hook inserted once each", #data.stage1Units))
print("  UNTOUCHED    : GameConfig.Version, R15 body parts, Motor6D joints, accessory list, no upload, no publish")

if apply then
	local rb = { pass = data.pass, marker = MARKER, markerValue = MARKER_VALUE, modules = {} }
	for _, stage in ipairs(data.stage1Units) do
		local name = moduleNameOf(stage.module)
		local inst = serverStorage:FindFirstChild(name)
		table.insert(rb.modules, { unit = stage.unit, module = stage.module, name = name, source = sources[stage.unit] })
		local modInst = inst :: any
		modInst.Source = transformed[stage.unit]
		modInst:SetAttribute(MARKER, MARKER_VALUE)
	end
	rep:SetAttribute(MARKER, MARKER_VALUE)
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %d module(s), marker %s=%s on ReplicatedStorage and each module", #data.stage1Units, MARKER, MARKER_VALUE))
	print(string.format("  WROTE %s (rollback manifest)", rollbackOut))
	print(string.format("  WROTE %s", placePath))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
