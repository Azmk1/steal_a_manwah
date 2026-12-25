--!strict
-- check_qcunitv81.luau: read-only proof for the Unit Look QC pass V81 stage 1 changes.
-- Run from the repo root:
--   lune run devtools/qcunitv81/check_qcunitv81.luau
--   lune run devtools/qcunitv81/check_qcunitv81.luau --place /tmp/Place_qcunit_test.rbxl
-- Reads the place and devtools/extracted/ only. Never writes Place1.rbxl.
-- Passes in both states: pending (no paint block) and applied (15 modules with the table + hook).
-- Proves: R15 rig table byte-identical, GameConfig.Version unchanged, every paint row matches the
-- data table, only the 15 stage 1 modules differ from the extracted originals.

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
local extractedDir = flag("--extracted") or "devtools/extracted"
if not fs.metadata("devtools") and fs.metadata("../devtools") then
	extractedDir = "../devtools/extracted"
	if flag("--data") == nil then
		dataPath = "devtools/qcunitv81/qcunit_v81.json"
		if not fs.metadata(dataPath) then
			dataPath = "../devtools/qcunitv81/qcunit_v81.json"
		end
	end
	if flag("--place") == nil then
		placePath = "../Place1.rbxl"
	end
end

local data: any = serde.decode("json", fs.readFile(dataPath))
local MARKER: string = data.marker
local MARKER_VALUE: string = data.markerValue
local BEGIN_MARK = "-- qcunitv81 begin"
local END_MARK = "-- qcunitv81 end"

local game = roblox.deserializePlace(fs.readFile(placePath))
local rep = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")

local passed, failed = 0, 0
local function check(cond: any, msg: string)
	if cond then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. msg)
	end
end
local function eq(actual: any, expected: any, label: string)
	check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
end

local function moduleNameOf(path: string): string
	local name = string.match(path, "([%w_]+)%.lua$")
	return name or ""
end

local function extractedSource(name: string): string?
	local path = extractedDir .. "/ServerStorage." .. name .. ".luau"
	if fs.metadata(path) then
		return fs.readFile(path)
	end
	return nil
end

local function hexToRgb(hex: string): (number, number, number)
	local h = string.upper(hex)
	return tonumber(string.sub(h, 2, 3), 16) :: number, tonumber(string.sub(h, 4, 5), 16) :: number, tonumber(string.sub(h, 6, 7), 16) :: number
end

local function countOf(hay: string, needle: string): number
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
	local b = string.find(src, "\n\taccessories = {", (a or 1), true)
	if a == nil or b == nil then
		return ""
	end
	return string.sub(src, a, b - 1)
end

-- strip the V81 block and the V81 hook to recover the original module source
local PAINT_HOOK = "\t\tlocal paint = UNIT.qcPaint[a.name]\n"
	.. "\t\tif paint then\n"
	.. "\t\t\tacc.Color = Color3.fromRGB(paint.tint[1], paint.tint[2], paint.tint[3])\n"
	.. "\t\t\tacc.Material = (Enum.Material :: any)[paint.material]\n"
	.. "\t\tend\n"
local function stripV81(src: string): string
	local b = string.find(src, BEGIN_MARK, 1, true)
	if b == nil then
		return src
	end
	local e = string.find(src, END_MARK, b, true)
	if e == nil then
		return src
	end
	-- include the newline after the end marker
	local nl = string.find(src, "\n", e, true)
	local out = string.sub(src, 1, b - 1) .. string.sub(src, e + #END_MARK + (if nl ~= nil then 1 else 0))
	local h = string.find(out, PAINT_HOOK, 1, true)
	if h ~= nil then
		out = string.sub(out, 1, h - 1) .. string.sub(out, h + #PAINT_HOOK)
	end
	return out
end

-- 1. data table facts
eq(#data.stage1Units, 15, "stage 1 character count")
eq(data.stage1ChangeCount, 60, "stage 1 change record count")
check(data.triCap == 3000, "accessory triangle cap is 3000")
check(data.bodyTriangles == 192, "standard R15 body triangles is 192")
check(data.rules.r15BodyUntouched == true and data.rules.standardR15Only == true, "R15 rule set")
check(data.rules.noPaidItems == true and data.rules.neverPublic == true, "locked rules set")

-- 2. state detection
local stage1Names: { [string]: boolean } = {}
local present = 0
for _, stage in ipairs(data.stage1Units) do
	local name = moduleNameOf(stage.module)
	stage1Names[name] = true
	local inst = serverStorage:FindFirstChild(name)
	check(inst ~= nil and inst:IsA("LuaSourceContainer"), "module exists: ServerStorage." .. name)
	if inst ~= nil and inst:IsA("LuaSourceContainer") then
		if string.find((inst :: any).Source, BEGIN_MARK, 1, true) ~= nil then
			present += 1
		end
	end
end
local marker = rep:GetAttribute(MARKER)
local applied = present == #data.stage1Units
check(present == 0 or applied, "place is pending (0 paint blocks) or fully applied (15), never partial")
if applied then
	eq(marker, MARKER_VALUE, "ReplicatedStorage marker")
else
	eq(marker, nil, "marker absent on pending place")
end

-- 3. per-character: R15 untouched + paint rows match data
for _, stage in ipairs(data.stage1Units) do
	local name = moduleNameOf(stage.module)
	local inst = serverStorage:FindFirstChild(name)
	if inst ~= nil and inst:IsA("LuaSourceContainer") then
		local src: string = (inst :: any).Source
		local orig = extractedSource(name)
		check(orig ~= nil, "extracted original exists: " .. name)
		if orig ~= nil then
			check(rigSlice(src) == rigSlice(orig), "R15 rig table byte-identical: " .. stage.unit)
			check(rigSlice(orig) ~= "", "rig table parsed: " .. stage.unit)
			check(string.find(orig, '\tkind = "unit",', 1, true) ~= nil, "module is a unit module: " .. stage.unit)
			if applied then
				eq(stripV81(src), orig, "only the V81 paint block and hook differ: " .. stage.unit)
				local _, b = string.find(src, BEGIN_MARK, 1, true)
				local e = string.find(src, END_MARK, (b or 1), true)
				local block = if b ~= nil and e ~= nil then string.sub(src, b, e + #END_MARK - 1) else ""
				local rows = 0
				for part, p in pairs(stage.paint) do
					local r, g, bl = hexToRgb(p.tint)
					local needle = string.format('%s = { tint = { %d, %d, %d }, material = "%s" },', part, r, g, bl, tostring(p.material))
					check(string.find(block, needle, 1, true) ~= nil, "paint row in module: " .. stage.unit .. " " .. part)
					rows += 1
				end
				-- no extra paint rows beyond the data table
				local listed = 0
				for line in string.gmatch(block, "[^\n]+") do
					if string.find(line, " = { tint = {", 1, true) ~= nil then
						listed += 1
					end
				end
				eq(listed, rows, "paint row count in module: " .. stage.unit)
				eq(countOf(src, "local paint = UNIT.qcPaint[a.name]"), 1, "paint hook count: " .. stage.unit)
				eq(countOf(src, "acc.Material = "), 1, "paint hook line count: " .. stage.unit)
			else
				eq(src, orig, "pending module equals extracted original: " .. stage.unit)
			end
		end
	end
end

-- 4. no other character module was touched
local othersChanged = 0
local checkedOthers = 0
for _, d in ipairs(serverStorage:GetChildren()) do
	if d:IsA("LuaSourceContainer") and (string.find(d.Name, "^Unit_") or string.find(d.Name, "^Guardian_")) then
		if not stage1Names[d.Name] then
			local orig = extractedSource(d.Name)
			if orig ~= nil then
				checkedOthers += 1
				if (d :: any).Source ~= orig then
					othersChanged += 1
					print("FAIL  other character module changed: " .. d.Name)
				end
			end
		end
	end
end
check(checkedOthers >= 40, "other character modules checked (" .. tostring(checkedOthers) .. ")")
eq(othersChanged, 0, "other character modules untouched")

-- 5. GameConfig source unchanged
local gameConfig = rep:FindFirstChild("GameConfig")
local gcExtractedPath = extractedDir .. "/ReplicatedStorage.GameConfig.luau"
if gameConfig ~= nil and gameConfig:IsA("LuaSourceContainer") and fs.metadata(gcExtractedPath) then
	check((gameConfig :: any).Source == fs.readFile(gcExtractedPath), "GameConfig source is unchanged (Version untouched)")
	check(string.find((gameConfig :: any).Source, "Version", 1, true) ~= nil, "GameConfig Version line present")
end

local state = if applied then "applied" else "pending"
print(string.format("QCUNIT V81 CHECK: %s (%d passed, %d failed, state=%s, place=%s)", if failed == 0 then "PASS" else "FAIL", passed, failed, state, placePath))
if failed > 0 then
	process.exit(1)
end
