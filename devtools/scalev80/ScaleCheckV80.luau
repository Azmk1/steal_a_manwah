--!strict
-- ScaleCheckV80.luau: headless checker for the 0.82.0 model scale pass (SCALE_V80).
-- Used by check_scale_v80.luau (CLI) and scalev80_tests.luau. Reads a place file only.
--
-- Checks, for every rescaled model: final bounding box, feet height above the ground plane,
-- rig/part integrity, rootHeight + HipHeight, accessory hosts + weld code (units, guardians,
-- helpers), head size ratio against the R15 head, zone art scale hook, PropServer anchors,
-- part / instance caps from docs/PERF_V67.md (3,000 parts) and untouched data.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local ScaleCheckV80 = {}

local RUNTIME_PARTS = 893 -- docs/PERF_V67.md runtime estimate (zone detail + art + prop swap + helpers)
local PARTS_CAP = 3000

local BODY_PARTS = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
	HumanoidRootPart = true,
}

local function tableAfter(src: string, marker: string): string
	local startIdx = string.find(src, marker, 1, true)
	if not startIdx then
		error("table marker not found: " .. marker)
	end
	local open = string.find(src, "{", startIdx, true) :: number
	local depth = 0
	local k = open
	local inStr = false
	while k <= #src do
		local c = string.sub(src, k, k)
		if inStr then
			if c == '"' then
				inStr = false
			end
		elseif c == '"' then
			inStr = true
		elseif c == "{" then
			depth += 1
		elseif c == "}" then
			depth -= 1
			if depth == 0 then
				break
			end
		end
		k += 1
	end
	return string.sub(src, open, k)
end

local function loadModuleSource(src: string, name: string): any
	local ok, chunk = pcall(function()
		return luau.load(src, { debugName = name })
	end)
	if not ok then
		return nil
	end
	local ok2, value = pcall(chunk)
	if ok2 then
		return value
	end
	return nil
end

local function rigFromSource(src: string): { any }?
	local ok, rig = pcall(function()
		return luau.load("return " .. tableAfter(src, "\n\trig = {"), { debugName = "rig" })()
	end)
	if ok and type(rig) == "table" then
		return rig
	end
	return nil
end

local function partsFromSource(src: string): { any }?
	local ok, parts = pcall(function()
		return luau.load("return " .. tableAfter(src, "\n\tparts = {"), { debugName = "parts" })()
	end)
	if ok and type(parts) == "table" then
		return parts
	end
	return nil
end

local function boundsOf(items: { any })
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

local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

local function near3(a: { number }, b: { number }, tol: number): boolean
	return near(a[1], b[1], tol) and near(a[2], b[2], tol) and near(a[3], b[3], tol)
end

local function fmt3(v: { number }): string
	return string.format("%.3f x %.3f x %.3f", v[1], v[2], v[3])
end

-- Returns the AABB of a part list { size, center } with optional scale s about ground origin (x/z centre).
local function findByPath(root: any, path: string): any
	local current = root
	for part in string.gmatch(path, "[^%.]+") do
		local child = current:FindFirstChild(part)
		if not child then
			return nil
		end
		current = child
	end
	return current
end

local function countBaseParts(inst: any): number
	local n = 0
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	if inst:IsA("BasePart") then
		n += 1
	end
	return n
end

local function countInstances(inst: any): number
	local n = 0
	for _, d in ipairs(inst:GetDescendants()) do
		local _ = d
		n += 1
	end
	return n + (if inst:IsA("DataModel") then 0 else 1)
end

local function assetIds(place: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, d in ipairs(place:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			local src = d.Source
			for id in string.gmatch(src, "rbxassetid://(%d+)") do
				set[id] = true
			end
			for id in string.gmatch(src, "modelAssetId = \"(%d+)\"") do
				set[id] = true
			end
			for id in string.gmatch(src, "assetId = \"(%d+)\"") do
				set[id] = true
			end
		end
	end
	return set
end

function ScaleCheckV80.run(placePath: string, baselinePath: string?): any
	local checks: { any } = {}
	local function add(name: string, ok: boolean, detail: string?)
		table.insert(checks, { name = name, ok = ok, detail = detail or "" })
	end

	local specSource = fs.readFile("scalev80/ScaleV80.luau")
	local spec: any = loadModuleSource(specSource, "ScaleV80")
	local r15json: any = serde.decode("json", fs.readFile("../blender/r15_accessories_v78.json"))
	local tol = spec.Tolerance
	local R15 = spec.R15

	-- ===== 1. Spec and R15 reference =====
	add(
		"spec R15 reference",
		near(R15.Height, 5.4572, 0.0001)
			and near(R15.Head[1], 1.159, 0.0001)
			and near(R15.Head[2], 1.182, 0.0001)
			and near(R15.Head[3], 1.1606, 0.0001)
			and near(R15.HeadRatio, 0.2166, 0.0001)
			and near(R15.HipHeight, 2.1924, 0.0001),
		"height 5.4572, head 1.159 x 1.182 x 1.1606, hip 2.1924"
	)

	local helperRules = true
	for _, name in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
		local row = spec.Helpers[name]
		if not near(row.from[2] * row.scale, R15.Height, 0.002) then
			helperRules = false
		end
	end
	local propRules = near(2.55 * spec.Props.treadmill.scale, 4.08, 0.001)
		and near(spec.Props.treadmill.to[2], 3.92, 0.001)
		and near(spec.Props.rebirth_altar.to[2], 5.37 * 1.6, 0.001)
		and near(spec.Props.manhwa_stall.to[2], 4.635 * 1.6, 0.001)
		and near(spec.ZoneArt.bench.from[2] * spec.ZoneArt.bench.scale, 2.5, 0.001)
	add("spec target rules", helperRules and propRules, "helper heights -> 5.4572, bench -> 2.5, treadmill console -> 3..4.5")

	local game = roblox.deserializePlace(fs.readFile(placePath))
	local serverStorage = game:GetService("ServerStorage")
	local replicatedStorage = game:GetService("ReplicatedStorage")
	local serverScriptService = game:GetService("ServerScriptService")
	local workspace = game:GetService("Workspace")

	-- ===== 2. Helpers =====
	for _, name in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
		local row = spec.Helpers[name]
		local module = serverStorage:FindFirstChild("Unit_" .. row.assetId)
		if not module or not module:IsA("ModuleScript") then
			add("helper " .. name, false, "module missing: ServerStorage.Unit_" .. row.assetId)
			continue
		end
		local src = module.Source
		local rig = rigFromSource(src)
		if not rig then
			add("helper " .. name, false, "rig table missing or invalid")
			continue
		end
		local mn, mx = boundsOf(rig)
		local size = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
		local partsOk = #rig == 16
		local joints = 0
		local head, hrp
		for _, p in ipairs(rig) do
			if p.parent ~= nil and p.joint ~= nil then
				joints += 1
				if not BODY_PARTS[p.name] or not BODY_PARTS[p.parent] then
					partsOk = false
				end
			end
			if p.name == "Head" then
				head = p
			end
			if p.name == "HumanoidRootPart" then
				hrp = p
			end
		end
		partsOk = partsOk and joints == 15 and head ~= nil and hrp ~= nil
		add(
			"helper " .. name .. " rig",
			partsOk,
			string.format("%d parts, %d joints, 15 R15 body names", #rig, joints)
		)
		add(
			"helper " .. name .. " size",
			near3(size, row.to, tol),
			fmt3(size) .. " vs target " .. fmt3(row.to)
		)
		add("helper " .. name .. " feet", near(mn[2], 0, 0.001), string.format("min y = %.4f (target 0)", mn[2]))
		local rootLine = string.match(src, "\nUnit%.rootHeight = ([%d%.]+)")
		local hipLine = string.match(src, "\n\thumanoid%.HipHeight = ([%d%.]+)")
		local hrpSizeY = hrp.size[2]
		local expectHip = row.rootHeight - hrpSizeY / 2
		add(
			"helper " .. name .. " rootHeight",
			rootLine ~= nil
				and hipLine ~= nil
				and near(tonumber(rootLine) or -1, row.rootHeight, 0.001)
				and near(tonumber(hipLine) or -1, row.hipHeight, 0.001)
				and near(tonumber(hipLine) or -1, expectHip, 0.002),
			string.format(
				"rootHeight %s (want %.4f), HipHeight %s (want %.4f = root - HRP half %.4f)",
				tostring(rootLine),
				row.rootHeight,
				tostring(hipLine),
				row.hipHeight,
				hrpSizeY / 2
			)
		)
		-- Head ratio against the R15 head: helpers are a documented FLAG (chibi kit), report it and
		-- require that it equals the documented number (not silently different).
		local headRatio = head.size[2] / size[2]
		local headVsR15 = head.size[2] / R15.Head[2]
		add(
			"helper " .. name .. " head flag",
			near(headRatio, row.headRatio, 0.002) and headRatio > R15.HeadRatio * 1.3,
			string.format(
				"head ratio %.4f (R15 %.4f), head %.3f x %.3f x %.3f = %.2fx R15 head height -> FLAGGED: %s",
				headRatio,
				R15.HeadRatio,
				head.size[1],
				head.size[2],
				head.size[3],
				headVsR15,
				row.flag
			)
		)
		local marker = string.find(src, "-- scale_v80: " .. name, 1, true) ~= nil
		local attr = module:GetAttribute("ScaleV80")
		add(
			"helper " .. name .. " marker",
			marker and attr == row.scale,
			string.format("marker=%s attribute=%s", tostring(marker), tostring(attr))
		)
	end

	-- ===== 3. Prop-kit models (rescaled) =====
	for _, name in ipairs({ "treadmill", "rebirth_altar", "manhwa_stall" }) do
		local row = spec.Props[name]
		local module = serverStorage:FindFirstChild("Pack_" .. row.assetId)
		if not module or not module:IsA("ModuleScript") then
			add("prop " .. name, false, "module missing: ServerStorage.Pack_" .. row.assetId)
			continue
		end
		local src = module.Source
		local parts = partsFromSource(src)
		if not parts then
			add("prop " .. name, false, "parts table missing or invalid")
			continue
		end
		local mn, mx = boundsOf(parts)
		local size = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
		add("prop " .. name .. " parts", #parts == row.parts, string.format("%d parts (want %d)", #parts, row.parts))
		add("prop " .. name .. " size", near3(size, row.to, 0.01), fmt3(size) .. " vs target " .. fmt3(row.to))
		add("prop " .. name .. " feet", near(mn[2], 0, 0.001), string.format("min y = %.4f (target 0)", mn[2]))
		local marker = string.find(src, "-- scale_v80: " .. name, 1, true) ~= nil
		local attr = module:GetAttribute("ScaleV80")
		add("prop " .. name .. " marker", marker and attr == row.scale, string.format("marker=%s attribute=%s", tostring(marker), tostring(attr)))
	end

	-- ===== 4. Kept prop-kit models =====
	for _, name in ipairs({ "upgrade_board", "lamp_post" }) do
		local row = spec.KeptProps[name]
		local module = serverStorage:FindFirstChild("Pack_" .. row.assetId)
		if not module then
			add("kept " .. name, false, "module missing")
			continue
		end
		local parts = partsFromSource(module.Source)
		local okSize = false
		local detail = "parts table invalid"
		if parts then
			local mn, mx = boundsOf(parts)
			local size = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
			okSize = near3(size, row.size, 0.01)
			detail = fmt3(size) .. " vs kept " .. fmt3(row.size)
		end
		local untouched = string.find(module.Source, "-- scale_v80:", 1, true) == nil and module:GetAttribute("ScaleV80") == nil
		add("kept " .. name, okSize and untouched, detail .. (if untouched then ", untouched" else ", CHANGED"))
	end

	-- ===== 4b. Static safe-zone props (Workspace BaseParts) =====
	for _, kind in ipairs({ "benches", "bins" }) do
		local row = spec.StaticProps[kind]
		local folder = findByPath(game, row.folder)
		local ok = folder ~= nil and folder:GetAttribute("ScaleV80") == row.scale
		local details: { string } = {}
		if folder then
			for _, group in ipairs(row.groups) do
				local items: { any } = {}
				for _, part in ipairs(folder:GetChildren()) do
					if part:IsA("BasePart") and string.sub(part.Name, 1, #group.prefix) == group.prefix then
						local pos = part.CFrame.Position
						table.insert(items, { size = { part.Size.X, part.Size.Y, part.Size.Z }, center = { pos.X, pos.Y, pos.Z } })
					end
				end
				local mn, mx = boundsOf(items)
				local size = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
				local groupOk = #items == group.parts and near3(size, group.to, 0.05) and near(mn[2], group.feetY, 0.02)
				if not groupOk then
					ok = false
				end
				table.insert(details, string.format("%s %d parts %.3f x %.3f x %.3f, feet y %.2f", string.sub(group.prefix, 1, #group.prefix - 1), #items, size[1], size[2], size[3], mn[2]))
			end
		end
		add("static " .. kind .. " size", ok, string.format("%s  x%s, attribute %s  [%s]", row.folder, tostring(row.scale), tostring(if folder then folder:GetAttribute("ScaleV80") else nil), table.concat(details, "; ")))
	end

	-- ===== 5. Zone art (runtime) =====
	local scaleModule = replicatedStorage:FindFirstChild("ScaleV80")
	local moduleOk = scaleModule ~= nil and scaleModule:IsA("ModuleScript") and scaleModule.Source == specSource
	add(
		"ScaleV80 module in place",
		moduleOk and replicatedStorage:GetAttribute("ScaleV80") == spec.Version,
		"ReplicatedStorage.ScaleV80 == scalev80/ScaleV80.luau, attribute " .. tostring(replicatedStorage:GetAttribute("ScaleV80"))
	)
	local zoneArtServer = serverScriptService:FindFirstChild("ZoneArtServer")
	local zas = if zoneArtServer then zoneArtServer.Source else ""
	local hookOk = string.find(zas, "-- scale-v80-begin", 1, true) ~= nil
		and string.find(zas, "-- scale-v80-end", 1, true) ~= nil
		and string.find(zas, 'WaitForChild("ScaleV80")', 1, true) ~= nil
		and pcall(luau.compile, zas)
		and zoneArtServer:GetAttribute("ScaleV80") == spec.Id
	add("ZoneArtServer scale hook", hookOk, "placeEntry uniform scale block + require ScaleV80 + attribute")

	-- Zone art checks: catalogs from the place, scale from the spec, must be active in the place.
	local zoneArtCatalog = loadModuleSource(replicatedStorage:FindFirstChild("ZoneArtCatalog").Source, "ZoneArtCatalog")
	local zoneDetailCatalog = loadModuleSource(replicatedStorage:FindFirstChild("ZoneDetailCatalog").Source, "ZoneDetailCatalog")
	local placements: { any } = {}
	for _, entry in ipairs(zoneArtCatalog.placements()) do
		table.insert(placements, { key = tostring(entry.key), model = entry.model, where = "ZoneArtCatalog" })
	end
	for _, zone in ipairs(zoneDetailCatalog.ZoneList or {}) do
		for _, entry in ipairs(zone.repeatProps or {}) do
			table.insert(placements, { key = tostring(entry.key), model = entry.model, where = "ZoneDetailCatalog" })
		end
	end
	local function baseOf(p: any): string
		return string.gsub(tostring(p.model or p.key), "_p[1-6]$", "")
	end
	local benchCount, otherCount = 0, 0
	local scalesOk = hookOk and moduleOk
	local unknownModels: { string } = {}
	for _, p in ipairs(placements) do
		local s = spec.zoneArtScale(p)
		local base = baseOf(p)
		if base == "bench" then
			benchCount += 1
			if not near(s, spec.ZoneArt.bench.scale, 0.0001) then
				scalesOk = false
			end
		else
			otherCount += 1
			if s ~= 1 then
				scalesOk = false
			end
			if not spec.ZoneArt[base] then
				table.insert(unknownModels, base)
			end
		end
	end
	add(
		"zone art scales active",
		scalesOk and benchCount == 12 and otherCount == 57 and #unknownModels == 0,
		string.format("bench placements %d (x%.5f -> height %.3f), other placements %d at x1, unknown [%s]", benchCount, spec.ZoneArt.bench.scale, spec.ZoneArt.bench.from[2] * spec.ZoneArt.bench.scale, otherCount, table.concat(unknownModels, ","))
	)
	-- Final runtime bounding boxes after the hook (spec from x effective scale) against owner targets.
	local benchFinal = {
		spec.ZoneArt.bench.from[1] * spec.ZoneArt.bench.scale,
		spec.ZoneArt.bench.from[2] * spec.ZoneArt.bench.scale,
		spec.ZoneArt.bench.from[3] * spec.ZoneArt.bench.scale,
	}
	local targetOk = near(benchFinal[2], 2.5, 0.005)
	for _, key in ipairs({ "bin", "planter", "market_crate_stack" }) do
		local h = spec.ZoneArt[key].from[2] * spec.ZoneArt[key].scale
		targetOk = targetOk and h >= 2.0 and h <= 3.0
	end
	for _, key in ipairs({ "market_sandwich_board" }) do
		local h = spec.ZoneArt[key].from[2] * spec.ZoneArt[key].scale
		targetOk = targetOk and h >= 3.0 and h <= 5.0
	end
	local lampH = spec.ZoneArt.lamp_post.from[2] * spec.ZoneArt.lamp_post.scale
	targetOk = targetOk and lampH >= 6.0 and lampH <= 8.0
	for _, key in ipairs({ "landmark_p1", "landmark_p2", "landmark_p3", "landmark_p4", "landmark_p5", "landmark_p6" }) do
		local h = spec.Landmarks[key][2]
		targetOk = targetOk and h >= 12.0 and h <= 26.0
	end
	add(
		"zone art final sizes in target",
		targetOk and scalesOk,
		string.format("bench %.3f x %.3f x %.3f (target 2.5 tall), bins/planters/crates 2..3, sandwich board 3..5, lamp %.2f (6..8), landmarks 13.05..25.94", benchFinal[1], benchFinal[2], benchFinal[3], lampH)
	)

	-- ===== 6. PropServer anchors =====
	local propServer = serverScriptService:FindFirstChild("PropServer")
	local ps = if propServer then propServer.Source else ""
	local plateOk = string.find(ps, "PLATE_ANCHOR_OFFSET = Vector3.new(0, 8.32, -0.32)", 1, true) ~= nil
		and string.find(ps, "-- scale-v80: treadmill", 1, true) ~= nil
	add("PropServer plate anchor", plateOk, "PLATE_ANCHOR_OFFSET (0, 5.2, -0.2) -> (0, 8.32, -0.32)")
	local altarOk = string.find(ps, "signAnchor.CFrame = cf * CFrame.new(0, 12.16, 0)", 1, true) ~= nil
		and string.find(ps, "-- scale-v80: altar", 1, true) ~= nil
	add("PropServer altar sign anchor", altarOk, "altar sign anchor y 7.6 -> 12.16")
	local spotX = spec.AnchorPatches.GuideSpotX
	local guideOk = string.find(ps, "offset = Vector3.new(-" .. string.format("%.1f", spotX) .. ", 0, -4.16)", 1, true) ~= nil
		and string.find(ps, "offset = Vector3.new(0, 0, -4.48)", 1, true) ~= nil
		and string.find(ps, "offset = Vector3.new(" .. string.format("%.1f", spotX) .. ", 0, -4.16)", 1, true) ~= nil
	-- Clearance: each helper body stays in front of the 1.6x stall roof front edge and does not overlap its neighbour.
	local stall = spec.Props.manhwa_stall
	local roofFrontZ = -stall.to[3] / 2
	local halfDepths = { spec.Helpers.helper_intern.to[3] / 2, spec.Helpers.helper_editor.to[3] / 2, spec.Helpers.helper_producer.to[3] / 2 }
	local spotsZ = { spec.AnchorPatches.GuideSpotsZ.intern, spec.AnchorPatches.GuideSpotsZ.editor, spec.AnchorPatches.GuideSpotsZ.producer }
	local clearance = 99
	for i = 1, 3 do
		clearance = math.min(clearance, roofFrontZ - (spotsZ[i] + halfDepths[i]))
	end
	local gapLeft = spotX - (spec.Helpers.helper_intern.to[1] / 2 + spec.Helpers.helper_editor.to[1] / 2)
	local gapRight = spotX - (spec.Helpers.helper_editor.to[1] / 2 + spec.Helpers.helper_producer.to[1] / 2)
	add(
		"PropServer guide spots",
		guideOk and clearance >= 0.5 and gapLeft >= 0.2 and gapRight >= 0.2,
		string.format("spots x +-%.1f, z -4.16 / -4.48 / -4.16; helper front-of-roof clearance %.2f studs; neighbour gaps %.2f / %.2f", spotX, clearance, gapLeft, gapRight)
	)
	add(
		"PropServer compiles + marker",
		pcall(luau.compile, ps) and propServer:GetAttribute("ScaleV80") == spec.Id,
		"compiles, attribute " .. tostring(propServer:GetAttribute("ScaleV80"))
	)

	-- ===== 7. Units (55) + guardians (6): R15 body, accessories welded, tri budget =====
	local function checkCharacters(jsonKey: string, where: string, expectHeadScale: boolean)
		local group = r15json[jsonKey] or {}
		local count, okAll, worstAcc, worstBody, counted = 0, true, 0, 0, 0
		local moduleNameFor = function(id: string, entry: any): string
			if jsonKey == "units" then
				return "Unit_" .. tostring(entry.modelAssetId)
			end
			return "Guardian_" .. tostring(entry.modelAssetId)
		end
		for id, entry in pairs(group) do
			local _ = id
			count += 1
			if entry.withinBudget ~= true or entry.bodyTriangles ~= 192 or entry.accessoryTriangles > 3000 then
				okAll = false
			end
			worstAcc = math.max(worstAcc, entry.accessoryTriangles)
			worstBody = math.max(worstBody, entry.bodyTriangles)
			local module = serverStorage:FindFirstChild(moduleNameFor(id, entry))
			if not module or not module:IsA("ModuleScript") then
				okAll = false
				continue
			end
			local src = module.Source
			local rig = rigFromSource(src)
			if not rig or #rig ~= 16 then
				okAll = false
				continue
			end
			local mn, mx = boundsOf(rig)
			local height = mx[2] - mn[2]
			local head, accCount, badHost, weldCode = nil, 0, false, true
			for _, p in ipairs(rig) do
				if p.name == "Head" then
					head = p
				end
			end
			-- accessory entries: name starts with Acc_, host is a valid R15 body part (not the root)
			for name, host in string.gmatch(src, "\n\t{ name = \"(Acc_[^\"]+)\", host = \"([^\"]+)\"") do
				local _ = name
				accCount += 1
				if not BODY_PARTS[host] or host == "HumanoidRootPart" then
					badHost = true
				end
			end
			local weldCodeOk = string.find(src, 'Instance.new("WeldConstraint")', 1, true) ~= nil
				and string.find(src, "weld.Part0 = host", 1, true) ~= nil
				and string.find(src, "weld.Part1 = acc", 1, true) ~= nil
				and string.find(src, "acc.Anchored = false", 1, true) ~= nil
				and string.find(src, "acc.Parent = rig", 1, true) ~= nil
				and string.find(src, "local host = parts[a.host]", 1, true) ~= nil
			local scale = entry.scale or 1
			local headOk = head ~= nil
				and near(head.size[2], R15.Head[2] * scale, 0.01)
				and near(head.size[1], R15.Head[1] * scale, 0.01)
				and near(head.size[3], R15.Head[3] * scale, 0.01)
			local heightOk = near(height, entry.heightStuds or R15.Height, 0.02)
			local feetOk = mn[2] >= -0.01 and mn[2] <= 0.01
			local accOk = accCount == entry.accessoryCount and not badHost and weldCode and weldCodeOk
			if expectHeadScale and (not headOk or not heightOk or not feetOk or not accOk) then
				okAll = false
			end
			if accOk then
				counted += 1
			end
		end
		add(
			where,
			okAll and count > 0,
			string.format("%d models, all within accessory budget (worst %d / 3000), body %d tris, %d with valid hosts + weld code", count, worstAcc, worstBody, counted)
		)
	end
	checkCharacters("units", "units 55 R15 + accessories", true)
	checkCharacters("guardians", "guardians 6 R15 + accessories", true)

	-- ===== 8. Caps and untouched data =====
	local wsParts = countBaseParts(workspace)
	local partsTotal = wsParts + RUNTIME_PARTS
	add(
		"part cap",
		partsTotal <= PARTS_CAP,
		string.format("Workspace BaseParts %d + runtime %d = %d / %d (docs/PERF_V67.md)", wsParts, RUNTIME_PARTS, partsTotal, PARTS_CAP)
	)
	local gameConfig = replicatedStorage:FindFirstChild("GameConfig")
	local gc = if gameConfig then gameConfig.Source else ""
	-- Before the publisher bump the place keeps the base label (0.81.0); after the bump it carries
	-- the pass label (0.82.0) or a later published label (0.83.0+). Any other value fails.
	local gcMajor, gcMinor, gcPatch = string.match(gc, 'GameConfig%.Version = "(%d+)%.(%d+)%.(%d+)"')
	local specMajor, specMinor, specPatch = string.match(spec.Version, "^(%d+)%.(%d+)%.(%d+)$")
	local gcNum = tonumber(gcMajor or "0") * 1000000 + tonumber(gcMinor or "0") * 1000 + tonumber(gcPatch or "0")
	local specNum = tonumber(specMajor or "0") * 1000000 + tonumber(specMinor or "0") * 1000 + tonumber(specPatch or "0")
	add(
		"GameConfig version untouched",
		string.find(gc, 'GameConfig.Version = "' .. spec.BaseVersion .. '"', 1, true) ~= nil or gcNum >= specNum,
		"GameConfig.Version stays " .. spec.BaseVersion .. " before the publisher bump or " .. spec.Version .. " and later after it"
	)

	local baseline: any = nil
	if baselinePath then
		baseline = roblox.deserializePlace(fs.readFile(baselinePath))
		local baseParts = countBaseParts(baseline)
		local nowParts = countBaseParts(game)
		add("no BasePart added or removed", baseParts == nowParts, string.format("before %d, after %d", baseParts, nowParts))
		local baseInst = countInstances(baseline)
		local nowInst = countInstances(game)
		add("instances added = 1 ModuleScript", nowInst == baseInst + 1, string.format("before %d, after %d", baseInst, nowInst))
		local idsBefore = assetIds(baseline)
		local idsAfter = assetIds(game)
		local newIds, removedIds = 0, 0
		for id in pairs(idsAfter) do
			if not idsBefore[id] then
				newIds += 1
			end
		end
		for id in pairs(idsBefore) do
			if not idsAfter[id] then
				removedIds += 1
			end
		end
		add("asset ids unchanged", newIds == 0 and removedIds == 0, string.format("new %d, removed %d", newIds, removedIds))
	end

	local failed = 0
	for _, c in ipairs(checks) do
		if not c.ok then
			failed += 1
		end
	end
	return {
		place = placePath,
		checks = checks,
		passed = #checks - failed,
		failed = failed,
		total = #checks,
		partsTotal = partsTotal,
		wsParts = wsParts,
	}
end

return ScaleCheckV80
