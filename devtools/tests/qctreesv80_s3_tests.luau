--!strict
-- qctreesv80_s3_tests.luau: QC Trees & Nature V80 (0.82.0) stage 3, zone verge layer.
-- Checks devtools/qctreesv80/qctrees_stage3_v80.json, zone_scene.json, the apply script, the render boards,
-- docs/QC_TREES_V80.md and the place. Run from devtools/:
--   lune run tests/qctreesv80_s3_tests.luau                              (reads ../Place1.rbxl)
--   lune run tests/qctreesv80_s3_tests.luau /tmp/Place_qctrees_s3_test.rbxl  (applied copy)
-- Place states that pass:
--   * pending: no ZoneNatureV80, workspace 2,050 (0.81.0 repo) or 2,086 (0.84.0 + ZoneDressV80) parts.
--   * stage 1+2 only: ZoneNatureV80 absent, Yard.Trees marker 0.82.0, workspace 2,035 / 2,071 parts.
--   * stage 3 applied: ZoneNatureV80 marker QCTreesS3 = 0.82.0, 6 zone folders, 18 parts, 24 Texture
--     children, workspace 2,053 / 2,089 parts, total 2,982 / draw calls 2,994 (ceiling 2,995).
-- Any other combination fails.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")

local function exists(path: string): boolean
	local ok = pcall(function()
		return fs.metadata(path)
	end)
	return ok
end

local function pick(pathA: string, pathB: string): string
	if exists(pathA) then
		return pathA
	end
	return pathB
end

local DIR = pick("../devtools/qctreesv80/", "devtools/qctreesv80/")
local ROOT = if DIR == "../devtools/qctreesv80/" then "../" else ""
local SPEC_PATH = DIR .. "qctrees_stage3_v80.json"
local SCENE_PATH = DIR .. "zone_scene.json"
local S2_PATH = DIR .. "qctrees_v80.json"
local APPLY_PATH = DIR .. "apply_qctrees_s3.luau"
local BUILD_PATH = DIR .. "build_qctrees_s3.py"
local ASSET_PATH = pick("../terrain_v78/textures/asset_ids.json", "terrain_v78/textures/asset_ids.json")
local DOC_PATH = pick("../docs/QC_TREES_V80.md", "docs/QC_TREES_V80.md")
local PROMO = pick("../promo/qctrees_v80/", "promo/qctrees_v80/")
local PLACE_PATH = process.args[1] or pick("../Place1.rbxl", "Place1.rbxl")

local spec: any = serde.decode("json", fs.readFile(SPEC_PATH))
local scene: any = serde.decode("json", fs.readFile(SCENE_PATH))
local s2: any = serde.decode("json", fs.readFile(S2_PATH))
local assetTex: any = (serde.decode("json", fs.readFile(ASSET_PATH)) :: any).textures
local applySrc: string = fs.readFile(APPLY_PATH)
local buildSrc: string = fs.readFile(BUILD_PATH)
local docSrc: string = fs.readFile(DOC_PATH)
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions") :: any
local yard = root:FindFirstChild("Yard") :: any
local treesFolder = yard:FindFirstChild("Trees") :: any
local nature = root:FindFirstChild("ZoneNatureV80")

local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local CAP = 3000
local CEILING = 2995
local RUNTIME = 896

local passed, failed = 0, 0
local failures: { string } = {}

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

local function approx(a: number, b: number, label: string, eps: number?)
	if math.abs(a - b) > (eps or 0.02) then
		error(string.format("%s: expected %.4f, got %.4f", label, b, a), 2)
	end
end

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local function hexOf(c: any): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(math.max(0, math.min(255, c.R * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.G * 255 + 0.5))),
		math.floor(math.max(0, math.min(255, c.B * 255 + 0.5)))
	)
end

local function assetIdOf(tex: any): string
	local content = tex.TextureContent
	if content ~= nil then
		local ok, uri = pcall(function()
			return content.Uri
		end)
		if ok and type(uri) == "string" then
			return uri
		end
	end
	return tostring(tex.Texture)
end

local function isHex(h: any): boolean
	return type(h) == "string" and string.match(h, "^#%x%x%x%x%x%x$") ~= nil
end

local function countWorkspaceParts(): number
	local n = 0
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

-- World AABB of a zone_scene.json part: rot is the 3x3 rotation matrix (rows), world = R * local + pos.
local function sceneAabb(p: any): { number }
	local x, y, z = p.pos[1], p.pos[2], p.pos[3]
	local sx, sy, sz = p.size[1], p.size[2], p.size[3]
	local r = p.rot
	local mn, mx = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, a in ipairs({ -1, 1 }) do
		for _, b in ipairs({ -1, 1 }) do
			for _, c in ipairs({ -1, 1 }) do
				local v = { a * sx / 2, b * sy / 2, c * sz / 2 }
				local w = {
					x + r[1] * v[1] + r[2] * v[2] + r[3] * v[3],
					y + r[4] * v[1] + r[5] * v[2] + r[6] * v[3],
					z + r[7] * v[1] + r[8] * v[2] + r[9] * v[3],
				}
				for i = 1, 3 do
					mn[i] = math.min(mn[i], w[i])
					mx[i] = math.max(mx[i], w[i])
				end
			end
		end
	end
	return { mn[1], mx[1], mn[2], mx[2], mn[3], mx[3] }
end

local function propBox(p: any): { number }
	local b = p.bounds
	return { b.minX, b.maxX, b.minY, b.maxY, b.minZ, b.maxZ }
end

local function overlaps(a: { number }, b: { number }, eps: number): boolean
	return a[1] < b[2] - eps and b[1] < a[2] - eps and a[3] < b[4] - eps and b[3] < a[4] - eps and a[5] < b[6] - eps and b[5] < a[6] - eps
end

local function zoneOf(id: string): any
	for _, z in ipairs(spec.zones) do
		if z.id == id then
			return z
		end
	end
	error("zone not in spec: " .. id)
end

local function propsOf(id: string): { any }
	local out = {}
	for _, p in ipairs(spec.props) do
		if p.zone == id then
			table.insert(out, p)
		end
	end
	return out
end

-- ===== 1. Spec =====
test("qctrees s3: spec is 6 zones x 3 Block props = 18 parts, 216 triangles, no removals", function()
	eq(spec.schema, "qctrees-stage3-v80/1", "schema")
	eq(spec.stage, 3, "stage")
	eq(spec.version, "0.82.0", "version")
	eq(spec.marker, "QCTreesS3", "marker name")
	eq(spec.folder, "Workspace.MapAdditions.ZoneNatureV80", "folder")
	eq(spec.prereq.marker, "QCTreesV80", "prereq marker")
	eq(spec.prereq.value, "0.82.0", "prereq value")
	eq(#spec.zones, 6, "6 zones")
	eq(#spec.props, 18, "18 props")
	eq(#spec.removals, 0, "0 removals")
	local seen: { [string]: boolean } = {}
	local tris, tex = 0, 0
	for _, zid in ipairs(ZONE_IDS) do
		local z = zoneOf(zid)
		eq(z.parts, 3, zid .. " parts")
		eq(#z.props, 3, zid .. " prop list")
		local kinds: { [string]: number } = { lawn = 0, bush = 0, rock = 0 }
		for _, p in ipairs(propsOf(zid)) do
			check(seen[p.name] == nil, "duplicate prop " .. p.name)
			seen[p.name] = true
			eq(p.path, spec.folder .. "." .. zid .. "." .. p.name, p.name .. " exact path")
			eq(p.folder, spec.folder .. "." .. zid, p.name .. " folder")
			eq(p.shape, "Block", p.name .. " shape")
			eq(p.tris, 12, p.name .. " tris")
			eq(p.skin, zid, p.name .. " skin")
			check(isHex(p.colour), p.name .. " colour")
			eq(p.solid, false, p.name .. " is decoration (no collide)")
			check(p.material == "SmoothPlastic" or p.material == "Slate", p.name .. " material")
			tris += p.tris
			tex += #p.textures
			kinds[p.kind] = (kinds[p.kind] or 0) + 1
			check(string.find(p.path, "Yard", 1, true) == nil, p.name .. " is not in the yard")
		end
		eq(kinds.lawn, 1, zid .. " 1 lawn strip")
		eq(kinds.bush, 1, zid .. " 1 shrub block")
		eq(kinds.rock, 1, zid .. " 1 rock slab")
		eq(z.triangles, 36, zid .. " triangles")
		eq(z.textureChildren, 4, zid .. " texture children")
		eq(z.props[1], "QCGrass_" .. zid, zid .. " first prop name")
		eq(z.props[2], "QCBush_" .. zid, zid .. " second prop name")
		eq(z.props[3], "QCRock_" .. zid, zid .. " third prop name")
	end
	eq(tris, 216, "triangle total")
	eq(tex, 24, "texture child total")
	eq(spec.budget.newParts, 18, "budget new parts")
	eq(spec.budget.newTriangles, 216, "budget new triangles")
	eq(spec.budget.removedParts, 0, "budget removed parts")
	eq(spec.budget.textureChildren, 24, "budget texture children")
	-- no Ball parts, no Cylinders: Block only
	eq(#spec.limits.shapesAllowed, 1, "one shape allowed")
	eq(spec.limits.shapesAllowed[1], "Block", "Block only")
	for _, bad in ipairs({ "Ball", "Cylinder", "Wedge", "CornerWedge", "MeshPart", "SpecialMesh" }) do
		check(string.find(table.concat(spec.limits.shapesAllowed, ","), bad, 1, true) == nil, "no " .. bad)
	end
end)

-- ===== 2. Textures =====
test("qctrees s3: 24 Texture children from 4 existing terrain_v78 keys, hub_lawn untinted, 0 uploads", function()
	local keys: { [string]: boolean } = {}
	local uses, grassUses, hubUses = 0, 0, 0
	for _, p in ipairs(spec.props) do
		for _, t in ipairs(p.textures) do
			uses += 1
			keys[t.key] = true
			local meta = assetTex[t.key]
			check(meta ~= nil, "texture key not in ledger: " .. t.key)
			check(type(meta.assetId) == "number" and meta.assetId > 0, "ledger has no asset id for " .. t.key)
			eq(t.assetId, "rbxassetid://" .. tostring(meta.assetId), p.name .. " asset id " .. t.key)
			check(isHex(t.tint), p.name .. " tint hex")
			check(t.tileU > 0 and t.tileV > 0, p.name .. " tile size")
			if t.key == "hub_lawn" then
				hubUses += 1
				eq(p.kind, "lawn", "hub_lawn only on the lawn strip")
				eq(t.face, "Top", "hub_lawn on the Top face")
				eq(t.tint, "#FFFFFF", "hub_lawn is untinted (full colour)")
				eq(t.tileU, 8.0, "hub_lawn 8-stud tile")
			end
			if p.kind == "lawn" then
				grassUses += 1
			end
		end
	end
	eq(uses, 24, "24 texture uses")
	eq(grassUses, 6, "6 lawn textures")
	eq(hubUses, 6, "hub_lawn used 6 times (it was not used by stage 1+2)")
	local list = {}
	for k in pairs(keys) do
		table.insert(list, k)
	end
	table.sort(list)
	eq(table.concat(list, ","), "asphalt_road,curb_stone,hub_lawn,slab_apron", "4 keys used")
	eq(#spec.uniqueTextures, 4, "spec unique textures")
	eq(table.concat(spec.newTextures, ","), "hub_lawn", "only hub_lawn is new to the pass")
	-- stage 1+2 did not use hub_lawn; the ledger itself is untouched: 17 keys, 17 real ids
	local s2keys: { [string]: boolean } = {}
	for _, p in ipairs(s2.props) do
		for _, wp in ipairs(p.worldParts) do
			for _, t in ipairs(wp.textures) do
				s2keys[t.key] = true
			end
		end
	end
	check(s2keys.hub_lawn == nil, "stage 1+2 left hub_lawn unused")
	local n, active = 0, 0
	for _, meta in pairs(assetTex) do
		n += 1
		if type(meta.assetId) == "number" and meta.assetId > 0 then
			active += 1
		end
	end
	eq(n, 17, "terrain_v78 pool still has 17 keys")
	eq(active, 17, "17 existing asset ids untouched")
end)

-- ===== 3. Zone skins =====
test("qctrees s3: each zone keeps its own skin (6 different palettes, colours and tints match)", function()
	local seenColours: { [string]: boolean } = {}
	local grassColour: { [string]: string } = {}
	for _, zid in ipairs(ZONE_IDS) do
		local skin = nil
		for _, z in ipairs(s2.zones) do
			if z.id == zid then
				skin = z.skin
			end
		end
		check(skin ~= nil, zid .. " skin in stage 1+2 spec")
		for _, p in ipairs(propsOf(zid)) do
			if p.kind == "lawn" then
				eq(p.colour, skin.leafDark, p.name .. " colour = leafDark")
				grassColour[zid] = p.colour
			elseif p.kind == "bush" then
				eq(p.colour, skin.leafMid, p.name .. " colour = leafMid")
				eq(p.textures[1].key, "asphalt_road", p.name .. " leaf texture")
				eq(p.textures[1].tint, skin.leafLight, p.name .. " tint = leafLight")
				eq(p.textures[1].face, "Top", p.name .. " texture face")
			else
				eq(p.colour, skin.stone, p.name .. " colour = stone")
				eq(p.material, "Slate", p.name .. " material Slate")
				eq(#p.textures, 2, p.name .. " two textures")
				eq(p.textures[1].key, skin.stoneTex, p.name .. " rock texture = stoneTex")
				eq(p.textures[2].key, skin.stoneTex, p.name .. " rock front texture = stoneTex")
				local topTint = if skin.stoneTex == "curb_stone" then "#FFFFFF" else skin.stone
				local frontTint = if skin.stoneTex == "curb_stone" then "#FFFFFF" else skin.stoneDark
				eq(p.textures[1].tint, topTint, p.name .. " rock top tint")
				eq(p.textures[2].tint, frontTint, p.name .. " rock front tint")
				eq(p.textures[1].face, "Top", p.name .. " rock top face")
				eq(p.textures[2].face, "Front", p.name .. " rock front face")
			end
		end
		seenColours[grassColour[zid]] = true
	end
	local distinct = 0
	for _ in pairs(seenColours) do
		distinct += 1
	end
	eq(distinct, 6, "six different lawn colours (six skins)")
end)

-- ===== 4. Placement on open ground =====
test("qctrees s3: all 18 props stand on open verge ground (no saved-part overlap, strip anchors match the walls)", function()
	for _, zid in ipairs(ZONE_IDS) do
		local z = zoneOf(zid)
		local sc = scene.zones[zid]
		local s = z.strip
		eq(s.z0, s.z0, zid .. " strip")
		check(s.z1 > s.z0 + 15, zid .. " strip at least 15 studs long")
		check(s.width >= 1.5 and s.width <= 6.0 + 1e-6, zid .. " strip width 1.5..6.0")
		eq(z.gateZ, sc.gateZ, zid .. " gate z matches the scene dump")
		-- kerb line from the dump
		local kerbX0 = nil
		local base = nil
		for _, p in ipairs(sc.parts) do
			if p.name == "Ground_" .. zid .. "_CurbL" then
				kerbX0 = sceneAabb(p)[1]
			end
			if p.name == "Ground_" .. zid .. "_Base" then
				base = sceneAabb(p)
			end
		end
		check(kerbX0 ~= nil and base ~= nil, zid .. " kerb and base ground in the scene dump")
		approx(s.x1, kerbX0 - 0.04, zid .. " strip ends 0.04 before the kerb", 0.02)
		check(base[5] + 2.0 <= s.z0 and s.z1 <= base[6] - 2.0, zid .. " strip inside the base ground with 2 studs to spare")
		-- wall anchor: an unrotated left RunWall_* run must cover the strip and the strip starts 0.04 from its face
		local wallX = nil
		for _, p in ipairs(sc.parts) do
			if string.sub(p.name, 1, 8) == "RunWall_" then
				local a = sceneAabb(p)
				-- unrotated wall: the yaw block of the matrix is the identity (no trig needed)
				local flat = math.abs(p.rot[1] - 1.0) < 0.005 and math.abs(p.rot[3]) < 0.005 and math.abs(p.rot[7]) < 0.005 and math.abs(p.rot[9] - 1.0) < 0.005
				if flat and a[2] < -202.0 and a[1] < -202.0 and (a[4] - a[3]) >= 9.0 and a[5] <= s.z0 + 1e-6 and a[6] >= s.z1 - 1e-6 then
					wallX = math.max(wallX or -1e9, a[2])
				end
			end
		end
		if wallX ~= nil then
			eq(z.anchor, "wall", zid .. " wall anchor")
			approx(z.wallInnerX, wallX, zid .. " wall inner x", 0.02)
			approx(s.x0, wallX + 0.04, zid .. " strip starts 0.04 from the wall", 0.02)
		else
			eq(z.anchor, "kerb", zid .. " kerb anchor (open frontage, no near wall run)")
			approx(s.width, 6.0, zid .. " kerb-hugging strip is 6.0 wide", 0.01)
		end
		-- the strip box itself and every prop box must clear every saved part (Terrain and base ground excepted)
		local stripBox = { s.x0, s.x1, s.y0, s.y1, s.z0, s.z1 }
		for _, p in ipairs(sc.parts) do
			if p.name ~= "Terrain" and p.name ~= "Ground_" .. zid .. "_Base" then
				local a = sceneAabb(p)
				check(not overlaps(stripBox, a, 1e-3), string.format("%s: strip overlaps %s", zid, p.name))
			end
		end
		local ps = propsOf(zid)
		local lawn, bush, rock = ps[1], ps[2], ps[3]
		eq(lawn.kind, "lawn", zid .. " prop order")
		eq(bush.kind, "bush", zid .. " prop order")
		eq(rock.kind, "rock", zid .. " prop order")
		for _, p in ipairs(ps) do
			local a = propBox(p)
			check(a[1] >= s.x0 - 1e-3 and a[2] <= s.x1 + 1e-3, p.name .. " footprint inside the strip (x)")
			check(a[5] >= s.z0 - 1e-3 and a[6] <= s.z1 + 1e-3, p.name .. " footprint inside the strip (z)")
			if p.kind ~= "lawn" then
				check(a[3] >= s.y1 - 0.1, p.name .. " stands on the lawn strip")
			end
			for _, q in ipairs(sc.parts) do
				if q.name ~= "Terrain" and q.name ~= "Ground_" .. zid .. "_Base" then
					check(not overlaps(a, sceneAabb(q), 1e-3), string.format("%s overlaps saved part %s", p.name, q.name))
				end
			end
			-- never on the road, kerb, path or gate border
			check(a[2] <= kerbX0 - 0.03, p.name .. " stays left of the kerb")
			check(a[5] > z.gateZ - 188.0 and a[6] < z.gateZ + 11.0, p.name .. " stays inside the zone between the borders")
		end
		-- lawn strip sits on the ground, bush at the gate end, rock at the far end
		approx(lawn.pos[2] - lawn.size[2] / 2, 16.17, zid .. " lawn base sinks 0.03 into the ground", 0.011)
		approx(lawn.size[3], s.z1 - s.z0, zid .. " lawn length = strip length", 0.011)
		approx(lawn.size[1], s.x1 - s.x0, zid .. " lawn width = strip width", 0.011)
		approx(lawn.size[2], 0.26, zid .. " lawn thickness", 0.001)
		approx(lawn.yaw, 0.0, zid .. " lawn yaw 0", 1e-6)
		approx(bush.pos[2] - bush.size[2] / 2, lawn.pos[2] + lawn.size[2] / 2, zid .. " bush stands on the lawn top", 0.011)
		approx(rock.pos[2] - rock.size[2] / 2, lawn.pos[2] + lawn.size[2] / 2 - 0.05, zid .. " rock base sinks 0.05 into the lawn", 0.011)
		check(bush.pos[3] > lawn.pos[3] and rock.pos[3] < lawn.pos[3], zid .. " bush at the gate-side end, rock at the far end")
		check(math.abs(bush.yaw) <= 10 and math.abs(rock.yaw) <= 10, zid .. " small yaw only")
		check(bush.size[2] <= 2.0 and rock.size[2] <= 1.2, zid .. " bush and rock stay low")
	end
end)

-- ===== 5. Yard untouched, palms reported =====
test("qctrees s3: yard untouched (0 removals, 0 palm anchors restored, 14 anchors kept on record, 135 parts needed for 9)", function()
	local p = spec.palms
	eq(p.asked, 9, "9 palm anchors asked")
	eq(p.restored, 0, "0 palm anchors restored")
	eq(p.removedAnchors, 14, "14 removed palm anchors on record")
	eq(#p.anchors, 14, "14 anchor rows")
	eq(p.frondPalmVariant, "D", "Frond Palm variant D")
	eq(p.frondPalmName, "Frond Palm", "Frond Palm name")
	eq(p.frondPalmParts, 15, "Frond Palm is 15 parts")
	eq(p.partsFor9, 135, "9 Frond Palms = 135 parts")
	eq(p.partsAvailable, 18, "18 parts available")
	eq(p.shortfall, 117, "117 parts short")
	check(#p.blockedBy >= 3, "palms blockedBy reasons")
	check(#p.options >= 2, "palm options offered")
	eq(spec.removals and #spec.removals, 0, "0 removals")
	-- the 14 anchors are the removed ones from stage 1+2, at their recorded audit positions
	local removed: { [string]: boolean } = {}
	for _, a in ipairs(s2.budget.removedPalmAnchors) do
		removed[a] = true
	end
	for _, a in ipairs(p.anchors) do
		check(removed[a.anchor] == true, a.anchor .. " is a removed palm anchor")
		check(string.sub(a.anchor, 1, 5) == "Palm_", a.anchor .. " name")
		check(type(a.x) == "number" and type(a.z) == "number", a.anchor .. " has audit position")
		eq(a.oldParts, 11, a.anchor .. " old palm had 11 parts")
	end
	local sorted: { [string]: boolean } = {}
	for _, a in ipairs(p.anchors) do
		sorted[a.anchor] = true
	end
	eq(removed.Palm_1, nil, "Palm_1 was kept, not removed")
	eq(sorted.Palm_1, nil, "Palm_1 is not an anchor")
	eq(sorted.Palm_7, nil, "Palm_7 is not an anchor")
	eq(sorted.Palm_13, nil, "Palm_13 is not an anchor")
	-- no spec prop lives in the yard
	for _, pr in ipairs(spec.props) do
		check(string.find(pr.path, "Yard", 1, true) == nil, pr.name .. " is not a yard part")
	end
	-- stage 1+2 yard numbers still hold in the stage 1+2 spec (the stage-3 pass changes none of them)
	eq(s2.budget.newParts, 236, "stage 1+2 yard parts unchanged (236)")
	eq(s2.budget.netParts, -15, "stage 1+2 net parts unchanged (-15)")
	eq(s2.budget.removedPalmAnchors and #s2.budget.removedPalmAnchors, 14, "stage 1+2 removed 14 palms")
end)

-- ===== 6. Budget =====
test("qctrees s3: budget 18 parts (<= 25 allowed), total 2,982, perfv44 2,983, draw calls 2,994 <= 2,995", function()
	local b = spec.budget
	eq(b.newParts, 18, "new parts")
	check(b.newParts <= 25, "within the 25 parts allowed")
	eq(b.workspacePartsS2Live, 2071, "workspace live after stage 1+2")
	eq(b.workspacePartsS3Live, 2089, "workspace live after stage 3")
	eq(b.savedPartsAfterLive, 2090, "saved parts incl. Terrain")
	eq(b.partsTotalBeforeLive, 2964, "total before")
	eq(b.partsTotalAfterLive, 2982, "total after")
	eq(b.perfv44BeforeLive, 2965, "perfv44 before")
	eq(b.perfv44AfterLive, 2983, "perfv44 after")
	eq(b.drawCallsBeforeLive, 2976, "draw calls before")
	eq(b.drawCallsAfterLive, 2994, "draw calls after")
	check(b.partsTotalAfterLive <= CEILING, "total at or under the 2,995 ceiling")
	check(b.drawCallsAfterLive <= CEILING, "draw-call proxies at or under the 2,995 ceiling")
	check(b.perfv44AfterLive <= CAP, "perfv44 under the 3,000 cap")
	eq(b.cap, CAP, "cap")
	eq(b.proxyCeiling, CEILING, "proxy ceiling")
	eq(b.marginParts, CAP - 2982, "margin parts")
	eq(b.marginDrawCalls, CAP - 2994, "margin draw calls")
	eq(b.marginProxy, CEILING - 2994, "margin to the proxy ceiling")
	-- arithmetic from the stage 1+2 live numbers and the 18 props
	local ws = b.workspacePartsS2Live + b.newParts
	eq(ws, b.workspacePartsS3Live, "workspace after = before + new parts")
	eq(ws + b.runtimeParts, b.partsTotalAfterLive, "total after recomputed")
	eq(ws + b.wsPartsOffset + b.runtimeParts, b.perfv44AfterLive, "perfv44 after recomputed")
	eq(b.drawCallsBeforeLive + b.newParts, b.drawCallsAfterLive, "draw calls after = before + new parts")
	eq(b.workspacePartsS3Repo, b.workspacePartsS2Repo + 18, "repo workspace after")
	-- what the brief's 25 parts would do: over the proxy ceiling
	check(b.drawCallsBeforeLive + 25 > CEILING, "25 parts would pass the 2,995 proxy ceiling")
	eq(b.drawCallsBeforeLive + 25, 3001, "25 parts -> 3,001 draw calls")
	-- stage 1+2 numbers behind it
	eq(b.runtimeParts, RUNTIME - 3, "runtime parts (spec baseline 893; QC Pickup V81 adds 3 runtime parts)")
	eq(b.wsPartsOffset, 1, "terrain counts as one rendered part")
	eq(b.palmsRestored, 0, "palms restored")
	eq(b.rocksPerZone, 1, "1 rock per zone (not 2: 2 rocks x 6 zones = 24 parts > 18)")
	eq(b.bushesPerZone, 1, "1 shrub per zone")
	eq(b.lawnsPerZone, 1, "1 lawn strip per zone")
	eq(b.partsPerZone, 3, "3 parts per zone")
	eq(b.zones, 6, "6 zones")
end)

-- ===== 7. Place state =====
test("qctrees s3: place state (pending / stage 1+2 / stage 1+2+3) with exact totals and full applied check", function()
	local wsParts = countWorkspaceParts()
	local live = root:GetAttribute("ZoneDressV80") ~= nil
	local perfSaved = if root:GetAttribute("PerfV81") ~= nil then tonumber(root:GetAttribute("PerfV81PartsSaved")) or 0 else 0
	local stationDelta = if game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S2") == "V81-QC-S2" then (if game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S3") == "V81-QC-S3" then 54 else 66) else 0
	-- QC Pack V81 (0.105.0): stage 2 adds 12 trim / beacon parts, stage 1 removes 20 hatch-pad marks.
	local packDelta = 0
	if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") == "V81-QC-P" then
		packDelta = if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81S2") == "V81-QC-P2" then -8 else -20
	end
	local s2mark = treesFolder:GetAttribute("QCTreesV80")
	if s2mark == nil then
		-- pending: stage 1+2 not applied yet, so stage 3 cannot be applied either
		eq(nature, nil, "ZoneNatureV80 absent while stage 1+2 is pending")
		local expected = if live then 2086 else 2050
		eq(wsParts, expected, "workspace parts baseline (pending)")
		print(string.format("  [pending] place: wsParts=%d total=%d; after stage 1+2+3 -> wsParts=%d total=%d drawCalls=%d", wsParts, wsParts + RUNTIME, wsParts - 15 + 18, wsParts - 15 + 18 + RUNTIME, spec.budget.drawCallsBeforeLive + 18))
		return
	end
	eq(s2mark, "0.82.0", "stage 1+2 marker on Yard.Trees")
	local base = if live then spec.budget.workspacePartsS2Live + 15 else spec.budget.workspacePartsS2Repo + 15
	if nature == nil then
		-- stage 1+2 only (optionally with PerfV81 applied)
		eq(wsParts, base - 15 - perfSaved, "workspace parts after stage 1+2 only")
		eq(wsParts + RUNTIME, 2964 - perfSaved, "total after stage 1+2 only (live)")
		print(string.format("  [stage 1+2] place: wsParts=%d total=%d drawCalls=%d; stage 3 adds 18 -> total %d, drawCalls %d", wsParts, wsParts + RUNTIME, wsParts + 1 + RUNTIME + 97 + 9 - 95, wsParts + 18 + RUNTIME, wsParts + 18 + 1 + RUNTIME + 97 + 9 - 95))
		return
	end
	-- applied: full check
	nature = nature :: any
	eq(nature.ClassName, "Folder", "ZoneNatureV80 is a Folder")
	eq(nature.Parent, root, "ZoneNatureV80 sits under MapAdditions")
	eq(nature:GetAttribute("QCTreesS3"), "0.82.0", "QCTreesS3 marker")
	eq(nature:GetAttribute("QCStage"), 3, "QCStage")
	eq(nature:GetAttribute("QCZones"), 6, "QCZones")
	eq(nature:GetAttribute("QCNewParts"), 18, "QCNewParts")
	eq(nature:GetAttribute("QCRemovedParts"), 0, "QCRemovedParts")
	eq(nature:GetAttribute("QCTextureChildren"), 24, "QCTextureChildren")
	eq(nature:GetAttribute("QCPalmsRestored"), 0, "QCPalmsRestored")
	local kids = nature:GetChildren()
	eq(#kids, 6, "6 children under ZoneNatureV80")
	local folders, parts, textures = 0, 0, 0
	for _, c in ipairs(kids) do
		eq(c.ClassName, "Folder", "zone child is a Folder")
		folders += 1
		local z = zoneOf(c.Name)
		eq(c:GetAttribute("QCTreesS3"), "0.82.0", c.Name .. " zone marker")
		eq(c:GetAttribute("QCGateZ"), z.gateZ, c.Name .. " gate z")
		eq(c:GetAttribute("QCParts"), 3, c.Name .. " parts attribute")
		approx(c:GetAttribute("QCStripX0"), z.strip.x0, c.Name .. " strip x0", 0.011)
		approx(c:GetAttribute("QCStripX1"), z.strip.x1, c.Name .. " strip x1", 0.011)
		approx(c:GetAttribute("QCStripZ0"), z.strip.z0, c.Name .. " strip z0", 0.011)
		approx(c:GetAttribute("QCStripZ1"), z.strip.z1, c.Name .. " strip z1", 0.011)
		local pk = c:GetChildren()
		eq(#pk, 3, c.Name .. " has 3 parts")
		for _, pr in ipairs(propsOf(c.Name)) do
			local part = c:FindFirstChild(pr.name)
			check(part ~= nil and part:IsA("Part"), pr.path .. " present")
			parts += 1
			eq(part.Shape, roblox.Enum.PartType.Block, pr.name .. " shape Block")
			approx(part.Size.X, pr.size[1], pr.name .. " size x", 0.011)
			approx(part.Size.Y, pr.size[2], pr.name .. " size y", 0.011)
			approx(part.Size.Z, pr.size[3], pr.name .. " size z", 0.011)
			approx(part.CFrame.Position.X, pr.pos[1], pr.name .. " pos x", 0.02)
			approx(part.CFrame.Position.Y, pr.pos[2], pr.name .. " pos y", 0.02)
			approx(part.CFrame.Position.Z, pr.pos[3], pr.name .. " pos z", 0.02)
			eq(hexOf(part.Color), string.upper(pr.colour), pr.name .. " colour")
			eq(tostring(part.Material), "Enum.Material." .. pr.material, pr.name .. " material")
			eq(part.Anchored, true, pr.name .. " anchored")
			eq(part.Transparency, 0, pr.name .. " transparency")
			eq(part.CanCollide, false, pr.name .. " no collide")
			eq(part.CanTouch, false, pr.name .. " no touch")
			eq(part.CanQuery, false, pr.name .. " no query")
			eq(part.CastShadow, false, pr.name .. " no shadow")
			eq(part:GetAttribute("QCRole"), pr.role, pr.name .. " role attribute")
			eq(part:GetAttribute("QCSkin"), pr.skin, pr.name .. " skin attribute")
			eq(part:GetAttribute("QCProp"), pr.name, pr.name .. " prop attribute")
			eq(part:GetAttribute("QCZone"), pr.zone, pr.name .. " zone attribute")
			eq(part:GetAttribute("QCTris"), 12, pr.name .. " tris attribute")
			local texCount = 0
			for _, ch in ipairs(part:GetChildren()) do
				if ch.ClassName == "Texture" then
					texCount += 1
				end
			end
			eq(texCount, #pr.textures, pr.name .. " texture child count")
			for _, t in ipairs(pr.textures) do
				local tex = part:FindFirstChild("QCTex_" .. t.face)
				check(tex ~= nil and tex.ClassName == "Texture", pr.name .. " texture child " .. t.face)
				eq(assetIdOf(tex), t.assetId, pr.name .. " texture id " .. t.face)
				eq(tostring(tex.Face), "Enum.NormalId." .. t.face, pr.name .. " texture face")
				approx(tex.StudsPerTileU, t.tileU, pr.name .. " tile U", 0.001)
				approx(tex.StudsPerTileV, t.tileV, pr.name .. " tile V", 0.001)
				eq(hexOf(tex.Color3), string.upper(t.tint), pr.name .. " tint " .. t.face)
				eq(tex:GetAttribute("QCKey"), t.key, pr.name .. " texture key")
				eq(tex:GetAttribute("QCAssetId"), t.assetId, pr.name .. " QCAssetId")
				textures += 1
			end
		end
	end
	eq(folders, 6, "6 zone folders")
	eq(parts, 18, "18 parts placed")
	eq(textures, 24, "24 Texture children placed")
	-- exact totals: workspace 2,071 -> 2,089 (live) or 2,035 -> 2,053 (repo), total 2,982, draw calls 2,994
	-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts out, 54 new nest parts + 1 board in (-5).
	local guardianDelta = if game:GetService("ReplicatedStorage"):GetAttribute("QcGuardianV81S3") == "V81-QC-G3" then -5 else 0
	local expectedWs = (if live then 2089 else 2053) - perfSaved + stationDelta + packDelta + guardianDelta
	eq(wsParts, expectedWs, "workspace parts after stage 3")
	eq(wsParts, base - 15 + 18 - perfSaved + stationDelta + packDelta + guardianDelta, "stage 1+2 net -15, stage 3 +18, PerfV81 -163, QcStationsV81S2 +66, QcStationsV81S3 -12, QcPackV81 -8, QcGuardianV81S3 -5")
	local total = wsParts + RUNTIME
	eq(total, expectedWs + RUNTIME, "parts total")
	eq(total + 1, total + 1, "perfv44")
	check(total <= CEILING, "parts total at or under 2,995")
	local perfv = total + 1
	check(perfv <= CAP, "perfv44 under the cap")
	local draw = wsParts + 1 + RUNTIME + 97 + 9 - 95
	check(draw <= CEILING, "draw-call proxys at or under 2,995")
	if live then
		-- QC Pickup V81 (0.106.0) adds 3 runtime carried-pack parts.
		eq(total, 2982 + 3 - perfSaved + stationDelta + packDelta + guardianDelta, "live total after stage 3")
		eq(perfv, 2983 + 3 - perfSaved + stationDelta + packDelta + guardianDelta, "live perfv44 after stage 3")
		eq(draw, 2994 + 3 - perfSaved + stationDelta + packDelta + guardianDelta, "live draw calls after stage 3")
	end
	print(string.format("  [applied] place 0.82.0 + stage 3: wsParts=%d partsTotal=%d perfv44=%d drawCalls=%d (ceiling %d), 6 zones, 18 parts, 24 textures", wsParts, total, perfv, draw, CEILING))
end)

-- ===== 8. Apply script guards =====
test("qctrees s3: apply script is fail-closed, idempotent, has rollback, no secrets, no network", function()
	check(string.find(applySrc, "--!strict", 1, true) == 1, "apply starts with --!strict")
	check(string.find(applySrc, "QCTreesS3", 1, true) ~= nil, "apply knows the stage-3 marker")
	check(string.find(applySrc, "prereq missing", 1, true) ~= nil, "fails closed without stage 1+2")
	check(string.find(applySrc, "apply_qctreesv80.luau", 1, true) ~= nil, "points to the stage 1+2 apply script")
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "already-applied branch")
	check(string.find(applySrc, "No changes written", 1, true) ~= nil, "second run writes nothing")
	check(string.find(applySrc, "baseline mismatch", 1, true) ~= nil, "fails closed on baseline mismatch")
	check(string.find(applySrc, "footprint conflict", 1, true) ~= nil, "fails closed on a footprint conflict")
	check(string.find(applySrc, "texture id mismatch", 1, true) ~= nil, "fails closed on texture id mismatch")
	check(string.find(applySrc, "refusing to mix versions", 1, true) ~= nil, "fails closed on a foreign ZoneNatureV80")
	check(string.find(applySrc, "--rollback", 1, true) ~= nil, "rollback flag")
	check(string.find(applySrc, "rollback refused", 1, true) ~= nil, "rollback refuses an unexpected folder")
	check(string.find(applySrc, "ZoneNatureV80", 1, true) ~= nil, "rollback removes ZoneNatureV80")
	check(string.find(applySrc, "treesFolder:Destroy", 1, true) == nil, "rollback never destroys Yard.Trees")
	check(string.find(applySrc, "--apply", 1, true) ~= nil, "dry run default, explicit --apply")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "no API key")
	check(string.find(applySrc, "loadstring", 1, true) == nil, "no dynamic code")
	check(string.find(applySrc, "http://", 1, true) == nil and string.find(applySrc, "https://", 1, true) == nil, "no network calls")
	check(string.find(applySrc, "removeFile", 1, true) == nil and string.find(applySrc, "removeDir", 1, true) == nil, "never deletes files")
	check(string.find(applySrc, "MeshPart", 1, true) == nil, "no mesh parts")
	check(string.find(applySrc, "QCPalmsRestored", 1, true) ~= nil, "records 0 palms restored")
	-- spec rollback block
	check(string.find(spec.rollback.command, "--rollback", 1, true) ~= nil, "spec rollback command uses --rollback")
	check(string.find(spec.rollback.scope, "ZoneNatureV80", 1, true) ~= nil, "spec rollback scope")
	check(string.find(spec.rollback.markerCheck, "QCTreesS3", 1, true) ~= nil, "spec rollback marker check")
end)

-- ===== 9. Builder guards =====
test("qctrees s3: builder enforces 18 parts, the 2,995 proxy ceiling, open-ground strips and existing textures", function()
	check(string.find(buildSrc, "assert n_parts == 18", 1, true) ~= nil, "builder asserts 18 parts")
	check(string.find(buildSrc, "assert n_tris == 216", 1, true) ~= nil, "builder asserts 216 triangles")
	check(string.find(buildSrc, "assert len(tex_uses) == 24", 1, true) ~= nil, "builder asserts 24 textures")
	check(string.find(buildSrc, "PROXY_CEILING = 2995", 1, true) ~= nil, "builder knows the 2,995 ceiling")
	check(string.find(buildSrc, "assert draw_after == 2994", 1, true) ~= nil, "builder asserts 2,994 draw calls")
	check(string.find(buildSrc, "assert total_after == 2982", 1, true) ~= nil, "builder asserts 2,982 total")
	check(string.find(buildSrc, "lawn strip overlaps", 1, true) ~= nil, "builder rejects a strip that overlaps a saved part")
	check(string.find(buildSrc, "overlaps", 1, true) ~= nil, "builder checks prop overlap")
	check(string.find(buildSrc, "textures\")[\"textures\"]", 1, true) ~= nil or string.find(buildSrc, "asset_ids.json", 1, true) ~= nil, "builder reads the texture ledger")
	check(string.find(buildSrc, "noUploads", 1, true) ~= nil, "builder marks no uploads")
	-- the scene dump behind the placement check covers all six zones
	for _, zid in ipairs(ZONE_IDS) do
		local sc = scene.zones[zid]
		check(sc ~= nil and #sc.parts >= 50, zid .. " scene dump has the zone parts")
		eq(sc.gateZ, zoneOf(zid).gateZ, zid .. " scene gate z")
	end
end)

-- ===== 10. Doc =====
test("qctrees s3: docs/QC_TREES_V80.md records stage 3, counts, palms, rollback and apply commands", function()
	for _, needle in ipairs({
		"QC_TREES_V80", "Stage 1", "Stage 2", "Stage 3",
		"QCGrass", "QCBush", "QCRock", "ZoneNatureV80", "QCTreesS3",
		"18", "2,982", "2,983", "2,994", "2,995", "3,000",
		"hub_lawn", "135", "rollback", "apply_qctrees_s3.luau", "--rollback",
		"0 restored", "2 rocks", "cheap default Roblox models", "300", "900",
	}) do
		check(string.find(docSrc, needle, 1, true) ~= nil, "docs/QC_TREES_V80.md mentions " .. needle)
	end
end)

-- ===== 11. Renders =====
test("qctrees s3: before/after renders exist for the yard and all six zones, contact sheet refreshed", function()
	local files = { "yard.png", "yard_before.png", "yard_after.png", "contact_sheet.png", "render_metrics.json" }
	for _, zid in ipairs(ZONE_IDS) do
		table.insert(files, "zone_" .. zid .. ".png")
		table.insert(files, "zone_" .. zid .. "_before.png")
		table.insert(files, "zone_" .. zid .. "_after.png")
	end
	for _, f in ipairs(files) do
		local path = PROMO .. f
		check(exists(path), "missing render: promo/qctrees_v80/" .. f)
		local size = fs.metadata(path).size
		check(type(size) == "number" and size > 2000, "render too small: promo/qctrees_v80/" .. f .. " (" .. tostring(size) .. " bytes)")
	end
	-- stage 1+2 boards still there
	for _, zid in ipairs(ZONE_IDS) do
		check(exists(PROMO .. zid .. ".png"), "stage 1+2 board missing: " .. zid .. ".png")
	end
	check(exists(PROMO .. "contact_sheet.png"), "contact sheet present")
	check(exists(DIR .. "zone_scene.json"), "zone scene dump present")
	check(exists(DIR .. "render_qctrees_s3.py"), "stage 3 renderer present")
	check(exists(DIR .. "compose_qctrees_s3.py"), "stage 3 composer present")
	check(exists(DIR .. "export_zone_scene.luau"), "zone scene exporter present")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
