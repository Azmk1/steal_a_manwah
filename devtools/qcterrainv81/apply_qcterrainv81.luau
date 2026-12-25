--!strict
-- apply_qcterrainv81.luau: Ground and Terrain QC pass V81, stage 1 apply and rollback.
-- Headless, no Studio. Run from the REPO ROOT:
--   lune run devtools/qcterrainv81/apply_qcterrainv81.luau                    -- dry run: validates all edits, writes nothing
--   lune run devtools/qcterrainv81/apply_qcterrainv81.luau --apply            -- writes Place1.rbxl + rollback json
--   lune run devtools/qcterrainv81/apply_qcterrainv81.luau --apply --place /tmp/Place_qct.rbxl
--   lune run devtools/qcterrainv81/apply_qcterrainv81.luau --rollback --apply
--   lune run devtools/qcterrainv81/apply_qcterrainv81.luau --rollback devtools/qcterrainv81/rollback_v81.json --apply
-- Options: --place <path> (default Place1.rbxl), --rollback [json], --rollback-file <json>.
--
-- Stage 1: property-only edits from QcTerrainV81.Edits. 0 parts added, 0 parts removed,
-- 0 children added. Idempotent: Workspace.MapAdditions gets attribute QcTerrainV81 = "V81-QC";
-- a second --apply prints "already applied" and writes nothing. Every anchor and old value is
-- checked before any write; any mismatch stops the run with nothing written.
-- --rollback restores every touched part to its exact original CFrame, Size and Texture
-- numbers and clears the marker; the place file returns byte-identical to the source
-- (verified by sha256 in the tests).
-- Never changes GameConfig.Version, never adds an asset id, never writes .env, never runs
-- publish.mjs, no network.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local QcTerrainV81 = require("./QcTerrainV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name and args[i + 1] ~= nil and string.sub(args[i + 1], 1, 2) ~= "--" then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "Place1.rbxl"
if not fs.metadata(placePath) then
	if flag("--place") == nil and fs.metadata("../Place1.rbxl") then
		placePath = "../Place1.rbxl"
	end
end
local apply = table.find(args, "--apply") ~= nil
local inDevtools = fs.metadata("devtools") == nil and fs.metadata("../devtools") ~= nil
local defaultRb = if inDevtools then "../devtools/qcterrainv81/rollback_v81.json" else "devtools/qcterrainv81/rollback_v81.json"
local rollbackOut = flag("--rollback-file") or (if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl" then defaultRb else placePath .. ".rollback_v81.json")
local rollbackArg: string? = nil
if table.find(args, "--rollback") ~= nil then
	rollbackArg = flag("--rollback") or defaultRb
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local workspace = game:GetService("Workspace")
local mapAdditions = workspace:FindFirstChild("MapAdditions")
if mapAdditions == nil then
	error("anchor invalid: Workspace.MapAdditions missing")
end

local function resolve(path: string): any
	local cur: any = workspace
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function mustPart(path: string): any
	local inst = resolve(path)
	if inst == nil then
		error("anchor invalid: missing " .. path)
	end
	if not inst:IsA("BasePart") then
		error("anchor invalid: " .. path .. " is not a BasePart")
	end
	return inst
end

local function mustTexture(path: string): any
	local part = mustPart(path)
	local found: any = nil
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") then
			if found ~= nil then
				error("anchor invalid: " .. path .. " has more than one Texture child")
			end
			found = child
		end
	end
	if found == nil then
		error("anchor invalid: " .. path .. " has no Texture child")
	end
	return found, part
end

local function cframeOf(part: any): { number }
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
	return { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
end

local function snapshotPart(part: any): any
	local rec: any = {
		cframe = cframeOf(part),
		size = { part.Size.X, part.Size.Y, part.Size.Z },
	}
	local tex = part:FindFirstChildWhichIsA("Texture")
	if tex ~= nil then
		rec.tex = { name = tex.Name, u = tex.StudsPerTileU, v = tex.StudsPerTileV, ou = tex.OffsetStudsU, ov = tex.OffsetStudsV }
	end
	return rec
end

local function currentValue(part: any, prop: string): number
	if prop == "PosX" then
		return part.CFrame.Position.X
	elseif prop == "PosY" then
		return part.CFrame.Position.Y
	elseif prop == "PosZ" then
		return part.CFrame.Position.Z
	elseif prop == "SizeX" then
		return part.Size.X
	elseif prop == "SizeY" then
		return part.Size.Y
	elseif prop == "SizeZ" then
		return part.Size.Z
	end
	local tex = part:FindFirstChildWhichIsA("Texture")
	if tex == nil then
		error("no Texture child on " .. part.Name)
	end
	if prop == "TexU" then
		return tex.StudsPerTileU
	elseif prop == "TexV" then
		return tex.StudsPerTileV
	elseif prop == "OffU" then
		return tex.OffsetStudsU
	elseif prop == "OffV" then
		return tex.OffsetStudsV
	end
	error("unknown property: " .. prop)
end

local function setValue(part: any, prop: string, value: number): ()
	if prop == "SizeX" or prop == "SizeY" or prop == "SizeZ" then
		local s = part.Size
		if prop == "SizeX" then
			part.Size = roblox.Vector3.new(value, s.Y, s.Z)
		elseif prop == "SizeY" then
			part.Size = roblox.Vector3.new(s.X, value, s.Z)
		else
			part.Size = roblox.Vector3.new(s.X, s.Y, value)
		end
		return
	end
	if prop == "PosX" or prop == "PosY" or prop == "PosZ" then
		local c = cframeOf(part)
		if prop == "PosX" then
			c[1] = value
		elseif prop == "PosY" then
			c[2] = value
		else
			c[3] = value
		end
		part.CFrame = roblox.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
		return
	end
	local tex = part:FindFirstChildWhichIsA("Texture")
	if tex == nil then
		error("no Texture child on " .. part.Name)
	end
	if prop == "TexU" then
		tex.StudsPerTileU = value
	elseif prop == "TexV" then
		tex.StudsPerTileV = value
	elseif prop == "OffU" then
		tex.OffsetStudsU = value
	elseif prop == "OffV" then
		tex.OffsetStudsV = value
	else
		error("unknown property: " .. prop)
	end
end

local function restorePart(path: string, rec: any): ()
	local part = mustPart(path)
	-- Restore only the fields the pass edited: re-setting an untouched CFrame through
	-- its 12 components can drift position by 1-2 float ulps, which would break the
	-- byte-identical rollback guarantee.
	if rec.cframeEdited and type(rec.cframe) == "table" and #rec.cframe == 12 then
		local c = rec.cframe
		part.CFrame = roblox.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
	end
	if rec.sizeEdited and type(rec.size) == "table" and #rec.size == 3 then
		part.Size = roblox.Vector3.new(rec.size[1], rec.size[2], rec.size[3])
	end
	if (rec.texUEdited or rec.texVEdited or rec.offUEdited or rec.offVEdited) and type(rec.tex) == "table" then
		local tex = part:FindFirstChild(rec.tex.name)
		if tex == nil or not tex:IsA("Texture") then
			error("rollback anchor invalid: Texture " .. tostring(rec.tex.name) .. " missing on " .. path)
		end
		-- Only re-set the texture fields the pass actually edited. Setting an untouched
		-- default-0 OffsetStuds back to 0 would serialise it explicitly and change the bytes.
		if rec.texUEdited then
			tex.StudsPerTileU = rec.tex.u
		end
		if rec.texVEdited then
			tex.StudsPerTileV = rec.tex.v
		end
		if rec.offUEdited then
			tex.OffsetStudsU = rec.tex.ou
		end
		if rec.offVEdited then
			tex.OffsetStudsV = rec.tex.ov
		end
	end
end

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local marker = mapAdditions:GetAttribute(QcTerrainV81.Marker)
	if marker == nil then
		print(string.format("[qcterrainv81] already rolled back: MapAdditions has no %s marker. No changes written.", QcTerrainV81.Marker))
		process.exit(0)
	end
	if marker ~= QcTerrainV81.MarkerValue or rb.version ~= QcTerrainV81.MarkerValue then
		error(string.format("marker mismatch: place %s=%s, rollback file %s", QcTerrainV81.Marker, tostring(marker), tostring(rb.version)))
	end
	for _, rec in ipairs(rb.parts) do
		mustPart(rec.path)
	end
	print(string.format("[qcterrainv81] %s ROLLBACK %s", QcTerrainV81.MarkerValue, if apply then "" else "DRY RUN "))
	print(string.format("  restore %d parts from %s", #rb.parts, rollbackArg))
	if apply then
		for i = #rb.parts, 1, -1 do
			restorePart(rb.parts[i].path, rb.parts[i])
		end
		mapAdditions:SetAttribute(QcTerrainV81.Marker, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback " .. rollbackArg .. " --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local marker = mapAdditions:GetAttribute(QcTerrainV81.Marker)
if marker ~= nil then
	if marker ~= QcTerrainV81.MarkerValue then
		error(string.format("MapAdditions has %s=%s but this script is %s; refusing to mix passes", QcTerrainV81.Marker, tostring(marker), QcTerrainV81.MarkerValue))
	end
	print(string.format("[qcterrainv81] already applied (%s): marker %s=%s. No changes written.", QcTerrainV81.MarkerValue, QcTerrainV81.Marker, QcTerrainV81.MarkerValue))
	print(string.format("[qcterrainv81] place file untouched: %s", placePath))
	process.exit(0)
end

local edits = QcTerrainV81.Edits
local counts = QcTerrainV81.editCounts(edits)
print(string.format("[qcterrainv81] %s %s", QcTerrainV81.MarkerValue, if apply then "APPLY" else "DRY RUN"))
print(string.format("  place        : %s", placePath))
print(string.format("  edits        : %d property edits on %d parts (0 parts added, 0 removed)", counts.total, counts.parts))

-- Pass 1: validate every anchor and every old value before any write.
local toApply, skipped = 0, 0
local touched: { [string]: any } = {}
local touchedOrder: { string } = {}
local touchedFlags: { [string]: { [string]: boolean } } = {}
local failures: { string } = {}
for _, e in ipairs(edits) do
	local part = resolve(e.path)
	if part == nil or not part:IsA("BasePart") then
		table.insert(failures, "anchor missing: Workspace." .. e.path)
	else
		local ok, cur = pcall(currentValue, part, e.prop)
		if not ok then
			table.insert(failures, "anchor invalid: Workspace." .. e.path .. "." .. e.prop .. " " .. tostring(cur))
		elseif math.abs(cur - e.new) <= 0.001 then
			skipped += 1
		elseif math.abs(cur - e.old) > 0.002 then
			table.insert(failures, string.format("%s.%s expected old %.4f, found %.4f", e.path, e.prop, e.old, cur))
		else
			toApply += 1
			if touched[e.path] == nil then
				touched[e.path] = snapshotPart(part)
				table.insert(touchedOrder, e.path)
			end
			local fl = touchedFlags[e.path]
			if fl == nil then
				fl = {}
				touchedFlags[e.path] = fl
			end
			fl[e.prop] = true
		end
	end
end
if #failures > 0 then
	for _, f in ipairs(failures) do
		print("  FAIL " .. f)
	end
	error(string.format("anchor failure: %d problem(s). Nothing written.", #failures))
end
print(string.format("  anchors      : OK, %d edits to apply, %d already at target", toApply, skipped))

-- Stage 1 summary (the new numbers).
print(string.format("  seams        : lanes p1..p5 198 -> 200 long (z gate-190..gate+10), p6 wall panel 196 -> 198, seam gap 2 studs closed at 5 seams"))
print(string.format("  path         : 6 x 140 -> 6 x 200 (p1..p5) / 6 x 198 (p6), z gate-190..gate+10; border exit z gate-186.4 -> gate-188.4 (p1..p5); p6 path tile V 20 -> 19.8"))
print(string.format("  curb         : x +-17.6 -> +-17.55 (inner face on road edge -200.5 / -166.5), tile V 8 -> %.4f (24 blocks)", QcTerrainV81.CurbTileV))
print(string.format("  nest         : disc y 16.25 -> 16.23, 8 rings y 16.28 -> 16.23 (one flush layer, bottom 16.20, top 16.26)"))
print(string.format("  plots        : pad 40 x 40 -> 40.9 x 41.3; 15 posts + 15 caps + pedestal + arch beam lowered 0.05"))
print(string.format("  p5 wall      : RunWall_8 family x -183.5 -> -195.5 (path x -186.5..-180.5 clear)"))
print(string.format("  textures     : base 16.2 x 12 tiles, road 12 tiles, yard 20 x 12, safe band 27, avenue 9"))
print("  not in S1   : Pave world-grid offset (default-0 prop, breaks byte-identical rollback) -> stage 2")

if apply and toApply > 0 then
	for _, e in ipairs(edits) do
		local part = resolve(e.path)
		if part ~= nil and math.abs(currentValue(part, e.prop) - e.new) > 0.001 then
			setValue(part, e.prop, e.new)
		end
	end
	mapAdditions:SetAttribute(QcTerrainV81.Marker, QcTerrainV81.MarkerValue)
	local partsRec: { any } = {}
	for _, path in ipairs(touchedOrder) do
		local fl = touchedFlags[path] or {}
		table.insert(partsRec, {
			path = path,
			cframe = touched[path].cframe,
			size = touched[path].size,
			tex = touched[path].tex,
			cframeEdited = fl.PosX == true or fl.PosY == true or fl.PosZ == true,
			sizeEdited = fl.SizeX == true or fl.SizeY == true or fl.SizeZ == true,
			texUEdited = fl.TexU == true,
			texVEdited = fl.TexV == true,
			offUEdited = fl.OffU == true,
			offVEdited = fl.OffV == true,
		})
	end
	local rb = {
		version = QcTerrainV81.MarkerValue,
		marker = QcTerrainV81.Marker,
		edits = #edits,
		parts = partsRec,
	}
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
	print(string.format("  WROTE %s (%d parts)", rollbackOut, #partsRec))
elseif apply then
	print("  nothing to apply: place already matches stage 1; no file written.")
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
