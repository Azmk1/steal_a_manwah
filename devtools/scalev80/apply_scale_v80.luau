--!strict
-- apply_scale_v80.luau: 0.82.0 model scale pass place patch (SCALE_V80; base place 0.81.0).
--
-- Run from devtools/:
--   lune run scalev80/apply_scale_v80.luau                 -- dry run (default, writes nothing)
--   lune run scalev80/apply_scale_v80.luau --apply         -- write ../Place1.rbxl (owner only)
--   lune run scalev80/apply_scale_v80.luau --place <path>  -- other place file (tests use /tmp copies)
--   lune run scalev80/apply_scale_v80.luau --rollback scalev80/rollback_v80.json [--place <path>] [--apply]
--
-- Changes only these exact paths (idempotent: a second --apply prints "no changes" and writes nothing):
--   ServerStorage.Unit_131820464673726  helper_intern    uniform x1.18622 -> R15 height 5.4572, feet y = 0
--   ServerStorage.Unit_72667551717722   helper_editor    uniform x1.09155 -> R15 height 5.4572, feet y = 0
--   ServerStorage.Unit_126150266012387  helper_producer  uniform x1.05986 -> R15 height 5.4572, feet y = 0
--   ServerStorage.Pack_85881484877404   treadmill        parts table uniform x1.6, feet y = 0 (was 0.10)
--   ServerStorage.Pack_113303151954593  rebirth_altar    parts table uniform x1.6
--   ServerStorage.Pack_136120127217502  manhwa_stall     parts table uniform x1.6
--   ReplicatedStorage.ScaleV80                            target table module (scalev80/ScaleV80.luau)
--   ServerScriptService.ZoneArtServer                     placeEntry scale hook (bench x1.26904, ground centred)
--   ServerScriptService.PropServer                        plate anchor (treadmill), altar sign anchor, guide spots z
--
-- Not changed: asset ids, prices, income, save fields, part counts, model topology, GameConfig.Version,
-- units (55), guardians (6), upgrade_board (4.14 tall), lamp_post (6.04 tall), trees, structures and catalogs.
-- --apply writes rollback JSON (default scalev80/rollback_v80.json) with the old sources.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local SPEC_PATH = "scalev80/ScaleV80.luau"
local placePath = "../Place1.rbxl"
local rollbackOut = "scalev80/rollback_v80.json"
local rollbackIn: string? = nil
local apply = false

local args = process.args
local i = 1
while i <= #args do
	local arg = args[i]
	if arg == "--apply" then
		apply = true
	elseif arg == "--place" then
		i += 1
		placePath = args[i] or error("--place needs a path")
	elseif arg == "--rollback" then
		i += 1
		rollbackIn = args[i] or error("--rollback needs a json path")
	elseif arg == "--rollback-out" then
		i += 1
		rollbackOut = args[i] or error("--rollback-out needs a json path")
	elseif arg == "--spec" then
		i += 1
		SPEC_PATH = args[i] or error("--spec needs a path")
	elseif string.sub(arg, 1, 2) == "--" then
		error("unknown flag " .. arg)
	else
		placePath = arg
	end
	i += 1
end

local function sha256(data: string): string
	local ok, crypto = pcall(require, "@lune/crypto")
	if ok and type(crypto) == "table" and type(crypto.hash) == "function" then
		local hashOk, digest = pcall(crypto.hash, "sha256", data)
		if hashOk and type(digest) == "string" then
			return digest
		end
	end
	return "unavailable"
end

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if not child then
		error("Missing " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	return child
end

local function findByPath(root: any, path: string): any
	local current = root
	for part in string.gmatch(path, "[^%.]+") do
		local child = current:FindFirstChild(part)
		if not child then
			error("Path not found in place: " .. path .. " (at " .. part .. ")")
		end
		current = child
	end
	return current
end

local function fmt(x: number): string
	local r = math.floor(x * 10000 + 0.5) / 10000
	if r == 0 then
		return "0"
	end
	local s = string.format("%.4f", r)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function fmtVec(v: { number }): string
	return "{ " .. fmt(v[1]) .. ", " .. fmt(v[2]) .. ", " .. fmt(v[3]) .. " }"
end

local function fmtSize(v: { number }): string
	return fmt(v[1]) .. " x " .. fmt(v[2]) .. " x " .. fmt(v[3])
end

-- Round half away from zero to 4 decimals, for stored numbers.
local function round4(x: number): number
	local r = math.floor(x * 10000 + 0.5) / 10000
	if r == 0 then
		return 0
	end
	return r
end

local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

local function near3(a: { number }, b: { number }, tol: number): boolean
	return near(a[1], b[1], tol) and near(a[2], b[2], tol) and near(a[3], b[3], tol)
end

local function boundsOf(items: { any }): ({ number }, { number })
	local mn = { 1e9, 1e9, 1e9 }
	local mx = { -1e9, -1e9, -1e9 }
	for _, p in ipairs(items) do
		for a = 1, 3 do
			mn[a] = math.min(mn[a], p.center[a] - p.size[a] / 2)
			mx[a] = math.max(mx[a], p.center[a] + p.size[a] / 2)
		end
	end
	return mn, mx
end

-- Returns the slice of src that starts at the line `\t<key> = {` and ends at its `\t},` line.
local function tableSlice(src: string, key: string): (number, number)
	local marker = "\n\t" .. key .. " = {\n"
	local first = string.find(src, marker, 1, true)
	if not first then
		error("table slice not found: " .. key)
	end
	local startIdx = first + 1
	local closing = "\n\t},\n"
	local closeIdx = string.find(src, closing, startIdx, true)
	if not closeIdx then
		error("table slice end not found: " .. key)
	end
	local endIdx = closeIdx + #closing - 2
	if string.find(src, marker, endIdx + 1, true) then
		error("table slice found twice: " .. key)
	end
	return startIdx, endIdx
end

local RIG_KEYS = { name = true, parent = true, joint = true, size = true, center = true, pivot = true }
local PART_KEYS = { name = true, size = true, center = true, material = true, transparency = true }

local function serializeRig(rig: { any }): string
	local lines = { "\trig = {" }
	for _, p in ipairs(rig) do
		for k in pairs(p) do
			if not RIG_KEYS[k] then
				error("unexpected rig field: " .. tostring(k))
			end
		end
		local parent = if p.parent == nil then "nil" else string.format("%q", p.parent)
		local joint = if p.joint == nil then "nil" else string.format("%q", p.joint)
		table.insert(
			lines,
			"\t\t{ name = "
				.. string.format("%q", p.name)
				.. ", parent = "
				.. parent
				.. ", joint = "
				.. joint
				.. ", size = "
				.. fmtVec(p.size)
				.. ", center = "
				.. fmtVec(p.center)
				.. ", pivot = "
				.. fmtVec(p.pivot)
				.. " },"
		)
	end
	table.insert(lines, "\t},")
	return table.concat(lines, "\n")
end

local function serializeParts(parts: { any }): string
	local lines = { "\tparts = {" }
	for _, p in ipairs(parts) do
		for k in pairs(p) do
			if not PART_KEYS[k] then
				error("unexpected part field: " .. tostring(k))
			end
		end
		local line = "\t\t{ name = "
			.. string.format("%q", p.name)
			.. ", size = "
			.. fmtVec(p.size)
			.. ", center = "
			.. fmtVec(p.center)
		if p.material ~= nil then
			line ..= ", material = " .. string.format("%q", p.material)
		end
		if p.transparency ~= nil then
			line ..= ", transparency = " .. fmt(p.transparency)
		end
		line ..= " },"
		table.insert(lines, line)
	end
	table.insert(lines, "\t},")
	return table.concat(lines, "\n")
end

local function replaceAllOnce(src: string, old: string, new: string, label: string): string
	local first = string.find(src, old, 1, true)
	if not first then
		error(label .. ": anchor not found")
	end
	local second = string.find(src, old, first + #old, true)
	if second then
		error(label .. ": anchor found twice")
	end
	return string.sub(src, 1, first - 1) .. new .. string.sub(src, first + #old)
end

local function checkCompiles(source: string, label: string)
	local ok, err = pcall(luau.compile, source)
	if not ok then
		error(label .. " does not compile: " .. tostring(err))
	end
end

local function markerLine(text: string): string
	return "-- scale_v80: " .. text .. "\n"
end

local function addMarker(source: string, text: string): string
	local header = "--!strict\n"
	if string.sub(source, 1, #header) == header then
		return header .. markerLine(text) .. string.sub(source, #header + 1)
	end
	return markerLine(text) .. source
end

local game = roblox.deserializePlace(fs.readFile(placePath))

-- ===== Rollback mode =====
if rollbackIn then
	local data = serde.decode("json", fs.readFile(rollbackIn)) :: any
	if data.id ~= "scale_v80" then
		error("not a scale_v80 rollback file: " .. rollbackIn)
	end
	local restored = 0
	for _, entry in ipairs(data.sources) do
		local inst = findByPath(game, entry.path)
		if inst.Source ~= entry.old then
			inst.Source = entry.old
			restored += 1
			print("restored source " .. entry.path)
		end
	end
	for _, attr in ipairs(data.attributes or {}) do
		local inst = findByPath(game, attr.path)
		if inst:GetAttribute(attr.name) ~= attr.old then
			if attr.old == nil then
				inst:SetAttribute(attr.name, nil)
			else
				inst:SetAttribute(attr.name, attr.old)
			end
			restored += 1
		end
	end
	local Vector3 = roblox.Vector3
	local CFrame = roblox.CFrame
	for _, entry in ipairs(data.parts or {}) do
		local part = findByPath(game, entry.path)
		local oldSize = entry.oldSize
		local m = entry.oldCFrame
		local sizeVec = Vector3.new(oldSize[1], oldSize[2], oldSize[3])
		local oldCF = CFrame.new(m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
		if part.Size ~= sizeVec or part.CFrame ~= oldCF then
			part.Size = sizeVec
			part.CFrame = oldCF
			restored += 1
			print("restored part " .. entry.path)
		end
	end
	local replicatedStorage = mustFind(game, "ReplicatedStorage")
	local scaleModule = replicatedStorage:FindFirstChild("ScaleV80")
	if scaleModule then
		if data.scaleModuleCreated then
			scaleModule:Destroy()
			print("removed ReplicatedStorage.ScaleV80")
			restored += 1
		elseif data.scaleModuleOldSource ~= nil and scaleModule.Source ~= data.scaleModuleOldSource then
			scaleModule.Source = data.scaleModuleOldSource
			print("restored ReplicatedStorage.ScaleV80 source")
			restored += 1
		end
	end
	if restored == 0 then
		print("no changes")
		return
	end
	if not apply then
		print("rollback dry run: " .. tostring(restored) .. " item(s). Re-run with --apply to write " .. placePath)
		return
	end
	fs.writeFile(placePath, roblox.serializePlace(game))
	print("rolled back " .. placePath .. " (" .. tostring(restored) .. " item(s))")
	return
end

-- ===== Normal mode =====
local specSource = fs.readFile(SPEC_PATH)
checkCompiles(specSource, SPEC_PATH)
local spec = luau.load(specSource, { debugName = "ScaleV80" })() :: any
local R15 = spec.R15

local replicatedStorage = mustFind(game, "ReplicatedStorage")
local serverStorage = mustFind(game, "ServerStorage")
local serverScriptService = mustFind(game, "ServerScriptService")

local changes = 0
local plan: { string } = {}
local oldSources: { any } = {}
local attributeChanges: { any } = {}
local partEdits: { any } = {}

local function addOldSource(inst: any)
	local path = inst:GetFullName()
	for _, entry in ipairs(oldSources) do
		if entry.path == path then
			return
		end
	end
	table.insert(oldSources, { path = path, old = inst.Source })
end

local function recordAttribute(inst: any, name: string, value: any)
	local current = inst:GetAttribute(name)
	if current == value then
		return
	end
	local old = current
	table.insert(attributeChanges, { path = inst:GetFullName(), name = name, old = old, new = value })
	changes += 1
	if apply then
		inst:SetAttribute(name, value)
	end
end

-- 1. Helpers: uniform rig scale to R15 height, feet at y = 0.
for _, name in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
	local row = spec.Helpers[name]
	local module = mustFind(serverStorage, "Unit_" .. row.assetId)
	local source = module.Source
	local marker = "-- scale_v80:"
	if string.find(source, marker, 1, true) then
		table.insert(plan, name .. ": already applied (marker present)")
	else
		local startIdx, endIdx = tableSlice(source, "rig")
		local literal = string.sub(source, startIdx, endIdx)
		local eq = string.find(literal, "{", 1, true) :: number
		local rig = luau.load("return " .. string.sub(literal, eq, #literal - 1), { debugName = name .. ".rig" })()
		local oldMn, oldMx = boundsOf(rig)
		local height = oldMx[2] - oldMn[2]
		local s = R15.Height / height
		local mnY = oldMn[2]
		local newRig = {}
		local rootHeight, hipHeight, hrpY, hrpSizeY
		for _, p in ipairs(rig) do
			local q = {
				name = p.name,
				parent = p.parent,
				joint = p.joint,
				size = { round4(p.size[1] * s), round4(p.size[2] * s), round4(p.size[3] * s) },
				center = { round4(p.center[1] * s), round4((p.center[2] - mnY) * s), round4(p.center[3] * s) },
				pivot = { round4(p.pivot[1] * s), round4((p.pivot[2] - mnY) * s), round4(p.pivot[3] * s) },
			}
			if p.name == "HumanoidRootPart" then
				rootHeight = q.center[2]
				hrpY = rootHeight
				hrpSizeY = q.size[2]
			end
			table.insert(newRig, q)
		end
		assert(rootHeight and hrpSizeY)
		hipHeight = round4(rootHeight - hrpSizeY / 2)
		local newLiteral = serializeRig(newRig)
		local newSource = string.sub(source, 1, startIdx - 1) .. newLiteral .. string.sub(source, endIdx + 1)
		local oldRootLine = string.match(source, "\nUnit%.rootHeight = ([%d%.]+)") :: string
		local newRootLine = "\nUnit.rootHeight = " .. fmt(rootHeight)
		newSource = replaceAllOnce(newSource, "\nUnit.rootHeight = " .. oldRootLine, newRootLine, name .. " rootHeight")
		newSource = replaceAllOnce(
			newSource,
			"\n\thumanoid.HipHeight = 2\n",
			"\n\thumanoid.HipHeight = " .. fmt(hipHeight) .. " -- scale_v80: R15 foot height (root centre - root half height)\n",
			name .. " HipHeight"
		)
		newSource = addMarker(
			newSource,
			`{name} uniform x{string.format("%.5f", s)}, R15 height {fmt(R15.Height)}, feet y=0, rootHeight {fmt(rootHeight)}, HipHeight {fmt(hipHeight)}`
		)
		checkCompiles(newSource, name)
		local newMn, newMx = boundsOf(newRig)
		table.insert(
			plan,
			string.format(
				"%s  %s  x%.5f  %s -> %s  rootHeight %s -> %s  HipHeight 2 -> %s  feet %s -> 0",
				name,
				module:GetFullName(),
				s,
				fmtSize({ oldMx[1] - oldMn[1], height, oldMx[3] - oldMn[3] }),
				fmtSize({ newMx[1] - newMn[1], newMx[2] - newMn[2], newMx[3] - newMn[3] }),
				oldRootLine,
				fmt(rootHeight),
				fmt(hipHeight),
				fmt(mnY)
			)
		)
		changes += 1
		if apply then
			addOldSource(module)
			module.Source = newSource
		end
	end
	recordAttribute(module, "ScaleV80", row.scale)
end

-- 2. Prop-kit models: uniform parts-table scale about the ground centre, feet at y = 0.
local PROP_ORDER = { "treadmill", "rebirth_altar", "manhwa_stall" }
for _, name in ipairs(PROP_ORDER) do
	local row = spec.Props[name]
	local module = mustFind(serverStorage, "Pack_" .. row.assetId)
	local source = module.Source
	local marker = "-- scale_v80:"
	if string.find(source, marker, 1, true) then
		table.insert(plan, name .. ": already applied (marker present)")
	else
		local startIdx, endIdx = tableSlice(source, "parts")
		local literal = string.sub(source, startIdx, endIdx)
		local eq = string.find(literal, "{", 1, true) :: number
		local parts = luau.load("return " .. string.sub(literal, eq, #literal - 1), { debugName = name .. ".parts" })()
		local oldMn, oldMx = boundsOf(parts)
		local s = row.scale
		local mnY = oldMn[2]
		local newParts = {}
		for _, p in ipairs(parts) do
			local q: any = {
				name = p.name,
				size = { round4(p.size[1] * s), round4(p.size[2] * s), round4(p.size[3] * s) },
				center = { round4(p.center[1] * s), round4((p.center[2] - mnY) * s), round4(p.center[3] * s) },
			}
			if p.material ~= nil then
				q.material = p.material
			end
			if p.transparency ~= nil then
				q.transparency = p.transparency
			end
			table.insert(newParts, q)
		end
		local newLiteral = serializeParts(newParts)
		local newSource = string.sub(source, 1, startIdx - 1) .. newLiteral .. string.sub(source, endIdx + 1)
		newSource = addMarker(
			newSource,
			string.format(
				"%s parts uniform x%s, feet shift %s (old feet y %s -> 0), new bounds %s",
				name,
				fmt(s),
				fmt(round4((0 - mnY) * s)),
				fmt(mnY),
				fmtSize({ (oldMx[1] - oldMn[1]) * s, (oldMx[2] - oldMn[2]) * s, (oldMx[3] - oldMn[3]) * s })
			)
		)
		checkCompiles(newSource, name)
		local newMn, newMx = boundsOf(newParts)
		table.insert(
			plan,
			string.format(
				"%s  %s  x%s  %s -> %s  feet %s -> 0  parts %d",
				name,
				module:GetFullName(),
				fmt(s),
				fmtSize({ oldMx[1] - oldMn[1], oldMx[2] - oldMn[2], oldMx[3] - oldMn[3] }),
				fmtSize({ newMx[1] - newMn[1], newMx[2] - newMn[2], newMx[3] - newMn[3] }),
				fmt(mnY),
				#parts
			)
		)
		changes += 1
		if apply then
			addOldSource(module)
			module.Source = newSource
		end
	end
	recordAttribute(module, "ScaleV80", row.scale)
end

-- 3. ReplicatedStorage.ScaleV80 module (target table read by ZoneArtServer).
local scaleModule = replicatedStorage:FindFirstChild("ScaleV80")
local scaleModuleOldSource = nil
if not scaleModule then
	changes += 1
	table.insert(plan, "ReplicatedStorage.ScaleV80  create ModuleScript <- " .. SPEC_PATH)
	if apply then
		local inst = roblox.Instance.new("ModuleScript")
		inst.Name = "ScaleV80"
		inst.Source = specSource
		inst.Parent = replicatedStorage
	end
else
	if scaleModule.Source ~= specSource then
		changes += 1
		scaleModuleOldSource = scaleModule.Source
		table.insert(plan, "ReplicatedStorage.ScaleV80  update source <- " .. SPEC_PATH)
		if apply then
			scaleModule.Source = specSource
		end
	else
		table.insert(plan, "ReplicatedStorage.ScaleV80  already current")
	end
end

-- 4. ZoneArtServer: uniform scale hook in placeEntry (before PivotTo / bottomCentre grounding).
local zoneArtServer = mustFind(serverScriptService, "ZoneArtServer")
do
	local source = zoneArtServer.Source
	local beginMarker = "-- scale-v80-begin"
	if string.find(source, beginMarker, 1, true) then
		if not string.find(source, 'WaitForChild("ScaleV80")', 1, true) then
			error("ZoneArtServer: scale-v80 block present but ScaleV80 require is missing")
		end
		table.insert(plan, "ServerScriptService.ZoneArtServer  already patched")
	else
		local newSource = replaceAllOnce(
			source,
			'local catalog = require(ReplicatedStorage:WaitForChild("ZoneArtCatalog")) :: any\n',
			'local catalog = require(ReplicatedStorage:WaitForChild("ZoneArtCatalog")) :: any\n'
				.. 'local ScaleV80 = require(ReplicatedStorage:WaitForChild("ScaleV80")) :: any -- scale-v80\n',
			"ZoneArtServer require"
		)
		local anchor = "\tloadedInstance:Destroy()\n\n\tlocal target = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, math.rad(entry.yaw), 0)\n"
		local block = table.concat({
			"\tloadedInstance:Destroy()",
			"",
			"\t-- scale-v80-begin: uniform scale about the ground centre (factors: ReplicatedStorage.ScaleV80)",
			"\tlocal artScale = 1",
			"\tlocal scaleOk, scaleValue = pcall(function()",
			"\t\treturn ScaleV80.zoneArtScale(entry)",
			"\tend)",
			'\tif scaleOk and typeof(scaleValue) == "number" and scaleValue ~= 1 then',
			"\t\tartScale = scaleValue",
			"\tend",
			"\tif artScale ~= 1 then",
			"\t\tlocal base = bottomCenter(model)",
			"\t\tfor _, part in ipairs(parts) do",
			"\t\t\tpart.Size = part.Size * artScale",
			"\t\t\tpart.Position = base + (part.Position - base) * artScale",
			"\t\tend",
			"\tend",
			"\t-- scale-v80-end",
			"",
			"\tlocal target = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, math.rad(entry.yaw), 0)",
			"",
		}, "\n")
		newSource = replaceAllOnce(newSource, anchor, block, "ZoneArtServer placeEntry")
		newSource = addMarker(
			newSource,
			"placeEntry scales ZoneArtCatalog / ZoneDetailCatalog models by ReplicatedStorage.ScaleV80 about the ground centre"
		)
		checkCompiles(newSource, "ZoneArtServer")
		changes += 1
		table.insert(plan, "ServerScriptService.ZoneArtServer  add scale hook in placeEntry (require ScaleV80)")
		if apply then
			addOldSource(zoneArtServer)
			zoneArtServer.Source = newSource
		end
	end
	recordAttribute(zoneArtServer, "ScaleV80", spec.Id)
end

-- 5. PropServer anchors that are offsets from a prop foot CFrame.
local propServer = mustFind(serverScriptService, "PropServer")
do
	local source = propServer.Source
	local newSource = source
	local treadMarker = "-- scale-v80: treadmill"
	local altarMarker = "-- scale-v80: altar"
	if string.find(source, treadMarker, 1, true) then
		table.insert(plan, "ServerScriptService.PropServer  plate anchor already patched")
	else
		newSource = replaceAllOnce(
			newSource,
			"local PLATE_ANCHOR_OFFSET = Vector3.new(0, 5.2, -0.2)",
			"local PLATE_ANCHOR_OFFSET = Vector3.new(0, 8.32, -0.32) -- scale-v80: treadmill x1.6 (was 0, 5.2, -0.2)",
			"PropServer PLATE_ANCHOR_OFFSET"
		)
		changes += 1
		table.insert(plan, "ServerScriptService.PropServer  PLATE_ANCHOR_OFFSET (0, 5.2, -0.2) -> (0, 8.32, -0.32)")
	end
	if string.find(source, altarMarker, 1, true) then
		table.insert(plan, "ServerScriptService.PropServer  altar sign anchor already patched")
	else
		newSource = replaceAllOnce(
			newSource,
			"signAnchor.CFrame = cf * CFrame.new(0, 7.6, 0)",
			"signAnchor.CFrame = cf * CFrame.new(0, 12.16, 0) -- scale-v80: altar x1.6 (was 7.6)",
			"PropServer altar sign anchor"
		)
		changes += 1
		table.insert(plan, "ServerScriptService.PropServer  altar sign anchor y 7.6 -> 12.16")
	end
	local guideMarker = "-- scale-v80: helper guide"
	if string.find(source, guideMarker, 1, true) then
		table.insert(plan, "ServerScriptService.PropServer  guide spots already patched")
	else
		newSource = replaceAllOnce(
			newSource,
			"\t{ key = \"helper_intern\", offset = Vector3.new(-2.9, 0, -2.6) },\n"
				.. "\t{ key = \"helper_editor\", offset = Vector3.new(0, 0, -2.8) },\n"
				.. "\t{ key = \"helper_producer\", offset = Vector3.new(2.9, 0, -2.6) },\n",
			"-- scale-v80: helper guide spots in front of the 1.6x stall (x 2.9 -> 3.3 for wider helpers, z offsets x1.6)\n"
				.. "\t{ key = \"helper_intern\", offset = Vector3.new(-3.3, 0, -4.16) },\n"
				.. "\t{ key = \"helper_editor\", offset = Vector3.new(0, 0, -4.48) },\n"
				.. "\t{ key = \"helper_producer\", offset = Vector3.new(3.3, 0, -4.16) },\n",
			"PropServer GUIDE_SPOTS"
		)
		changes += 1
		table.insert(plan, "ServerScriptService.PropServer  GUIDE_SPOTS x -2.9/+2.9 -> -3.3/+3.3, z -2.6/-2.8/-2.6 -> -4.16/-4.48/-4.16")
	end
	if newSource ~= source then
		newSource = addMarker(newSource, "PropServer anchors follow ScaleV80 (treadmill x1.6, altar x1.6, stall x1.6; guide spots z x1.6)")
		checkCompiles(newSource, "PropServer")
		if apply then
			addOldSource(propServer)
			propServer.Source = newSource
		end
	end
	recordAttribute(propServer, "ScaleV80", spec.Id)
end

-- 5b. Static safe-zone props (Workspace BaseParts): benches and bins.
-- Workspace.MapAdditions.SectionsV78.SafeZone.Benches / .Bins hold plain Parts added by the 0.80.0
-- world merge. They are not runtime modules, so the apply scales the parts in place: Size x scale,
-- centre moved away from the group's ground anchor (back-bottom edge for benches, bottom centre
-- for bins) so the back of a bench stays where it is and the bench grows into the open yard.
local WVector3 = roblox.Vector3
local WCFrame = roblox.CFrame
for _, kind in ipairs({ "benches", "bins" }) do
	local row = spec.StaticProps[kind]
	local folder = findByPath(game, row.folder)
	local doneAll = true
	local groupPlans: { string } = {}
	local groupEdits: { any } = {}
	for _, group in ipairs(row.groups) do
		local items: { any } = {}
		for _, part in ipairs(folder:GetChildren()) do
			if part:IsA("BasePart") and string.sub(part.Name, 1, #group.prefix) == group.prefix then
				-- GetComponents returns x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22.
				local comps = { part.CFrame:GetComponents() }
				if not (near(comps[4], 1, 1e-4) and near(comps[8], 1, 1e-4) and near(comps[12], 1, 1e-4)) then
					error("Static prop " .. part:GetFullName() .. " is rotated; the in-place scale expects axis-aligned parts")
				end
				table.insert(items, {
					part = part,
					comps = comps,
					center = { comps[1], comps[2], comps[3] },
					size = { part.Size.X, part.Size.Y, part.Size.Z },
				})
			end
		end
		if #items ~= group.parts then
			error(string.format("Expected %d parts for %s in %s, found %d", group.parts, group.prefix, row.folder, #items))
		end
		local mn, mx = boundsOf(items)
		local size = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
		if near3(size, group.to, 0.03) and near(mn[2], group.feetY, 0.01) then
			-- already scaled
		elseif near3(size, group.from, 0.03) and near(mn[2], group.feetY, 0.01) then
			doneAll = false
			local anchorX = if group.anchor == "minX" then mn[1] elseif group.anchor == "maxX" then mx[1] else (mn[1] + mx[1]) / 2
			local anchorZ = if group.anchor == "minZ" then mn[3] elseif group.anchor == "maxZ" then mx[3] else (mn[3] + mx[3]) / 2
			local anchor = { anchorX, mn[2], anchorZ }
			for _, it in ipairs(items) do
				local newSize = { it.size[1] * row.scale, it.size[2] * row.scale, it.size[3] * row.scale }
				local newCenter = {
					anchor[1] + (it.center[1] - anchor[1]) * row.scale,
					anchor[2] + (it.center[2] - anchor[2]) * row.scale,
					anchor[3] + (it.center[3] - anchor[3]) * row.scale,
				}
				table.insert(groupEdits, { it = it, newSize = newSize, newCenter = newCenter })
			end
			table.insert(groupPlans, string.format("%s (%d parts) %s -> %s", string.sub(group.prefix, 1, #group.prefix - 1), #items, fmtSize(size), fmtSize(group.to)))
		else
			error(string.format("Unexpected size for %s: %s (feet y %.3f)", group.prefix, fmtSize(size), mn[2]))
		end
	end
	if not doneAll then
		table.insert(plan, string.format("%s  %s x%s  %s", row.folder, kind, fmt(row.scale), table.concat(groupPlans, "; ")))
		for _, edit in ipairs(groupEdits) do
			local it = edit.it
			changes += 1
			if apply then
				table.insert(partEdits, {
					path = it.part:GetFullName(),
					oldSize = it.size,
					oldCFrame = it.comps,
				})
				local comps = it.comps
				it.part.Size = WVector3.new(edit.newSize[1], edit.newSize[2], edit.newSize[3])
				local dx = edit.newCenter[1] - it.center[1]
				local dy = edit.newCenter[2] - it.center[2]
				local dz = edit.newCenter[3] - it.center[3]
				it.part.CFrame = WCFrame.new(comps[1] + dx, comps[2] + dy, comps[3] + dz, comps[4], comps[5], comps[6], comps[7], comps[8], comps[9], comps[10], comps[11], comps[12])
			end
		end
		recordAttribute(folder, "ScaleV80", row.scale)
	end
end

-- 6. Place-level marker.
recordAttribute(replicatedStorage, "ScaleV80", spec.Version)

-- ===== Report =====
print("SCALE V80 apply: " .. (if apply then "APPLY" else "DRY RUN") .. "  place=" .. placePath .. "  spec=" .. SPEC_PATH)
for _, line in ipairs(plan) do
	print("  " .. line)
end

if changes == 0 then
	print("no changes")
	return
end
if not apply then
	print("dry run: " .. tostring(changes) .. " change(s). Re-run with --apply to write " .. placePath)
	return
end

local beforeData = fs.readFile(placePath)
local beforeHash = sha256(beforeData)
local afterData = roblox.serializePlace(game)
fs.writeFile(placePath, afterData)
local afterHash = sha256(afterData)

-- Rollback JSON: the exact old sources + attributes needed to undo this apply.
local rollback: any = {
	id = "scale_v80",
	version = spec.Version,
	place = placePath,
	sha256Before = beforeHash,
	sha256After = afterHash,
	scaleModuleCreated = scaleModule == nil,
	scaleModuleOldSource = scaleModuleOldSource,
	sources = oldSources,
	attributes = attributeChanges,
	parts = partEdits,
}
fs.writeFile(rollbackOut, serde.encode("json", rollback, true))
print("saved " .. placePath .. " (" .. tostring(changes) .. " change(s)); rollback written to " .. rollbackOut)
