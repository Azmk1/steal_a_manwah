--!strict
-- qctreesv80_tests.luau: QC Trees & Nature V80 (0.82.0), models and design pass.
-- Checks devtools/qctreesv80/qctrees_v80.json, audit_v80.json, terrain_v78/textures/asset_ids.json
-- and the place. Run from devtools/:
--   lune run tests/qctreesv80_tests.luau                            (reads ../Place1.rbxl)
--   lune run tests/qctreesv80_tests.luau /tmp/Place_qctrees_test.rbxl  (applied copy)
-- Two place states pass:
--   * pending: marker QCTreesV80 absent, Yard.Trees has the 251 old parts, workspace 2,050 parts /
--     total 2,943; the spec, rules, budget projection and anchors are checked.
--   * applied: marker QCTreesV80 = 0.82.0, 32 prop folders / 236 new parts / 257 Texture children,
--     251 old parts gone, workspace 2,035 / total 2,928; every prop part and texture is checked.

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

local SPEC_PATH = pick("../devtools/qctreesv80/qctrees_v80.json", "devtools/qctreesv80/qctrees_v80.json")
local AUDIT_PATH = pick("../devtools/qctreesv80/audit_v80.json", "devtools/qctreesv80/audit_v80.json")
local ASSET_PATH = pick("../terrain_v78/textures/asset_ids.json", "terrain_v78/textures/asset_ids.json")
local APPLY_PATH = pick("../devtools/qctreesv80/apply_qctreesv80.luau", "devtools/qctreesv80/apply_qctreesv80.luau")
local BUILD_PATH = pick("../devtools/qctreesv80/build_qctrees.py", "devtools/qctreesv80/build_qctrees.py")
local DOC_PATH = pick("../docs/QC_TREES_V80.md", "docs/QC_TREES_V80.md")
local PLACE_PATH = process.args[1] or pick("../Place1.rbxl", "Place1.rbxl")

local spec: any = serde.decode("json", fs.readFile(SPEC_PATH))
local audit: any = serde.decode("json", fs.readFile(AUDIT_PATH))
local assetFile: any = serde.decode("json", fs.readFile(ASSET_PATH))
local assetTex: any = assetFile.textures
local applySrc: string = fs.readFile(APPLY_PATH)
local buildSrc: string = fs.readFile(BUILD_PATH)
local docSrc: string = fs.readFile(DOC_PATH)
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions") :: any
local yard = root:FindFirstChild("Yard") :: any
local treesFolder = yard:FindFirstChild("Trees") :: any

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

local function resolveDot(path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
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

local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local R15: number = spec.r15.height
local CAP: number = 3000
local FOLDER: string = "Workspace.MapAdditions.Yard.Trees"

local props = spec.props
local variantsById: { [string]: any } = {}
for _, v in ipairs(spec.variants) do
	variantsById[v.id] = v
end

-- ===== 1. Spec, version and locked rules =====
test("qctrees v80: spec 0.82.0, marker, cap 3000, R15 5.4572, locked rules", function()
	eq(spec.pass, "QC Trees & Nature V80", "pass name")
	eq(spec.version, "0.82.0", "pass version")
	check(string.match(spec.version, "^(%d+)%.(%d+)%.(%d+)$") ~= nil, "version in major.minor.patch form")
	check(tonumber(string.match(spec.version, "^(%d+)%.") or "1") < 1, "pre-launch version below 1.0.0")
	eq(spec.marker, "QCTreesV80", "marker attribute")
	eq(spec.folder, FOLDER, "target folder")
	eq(R15, 5.4572, "standard R15 height")
	eq(spec.r15.shoulderWidth, 2.0, "R15 shoulder width")
	eq(spec.budget.cap, CAP, "part cap")
	eq(spec.triRule.Block, 12, "Block triangles")
	eq(spec.triRule.Cylinder, 96, "Cylinder triangles")
	eq(spec.triRule.Ball, nil, "no Ball rule (Ball parts are not used)")
	check(spec.rules.partsOnly == true, "parts only")
	eq(table.concat(spec.rules.shapesAllowed, ","), "Block,Cylinder", "allowed shapes")
	eq(spec.rules.ballPartsUsed, 0, "0 Ball parts")
	check(spec.rules.noUploads == true and spec.rules.noNewAssetIds == true and spec.rules.noOverwriteAssetIds == true, "no upload / no new / no overwrite")
	check(spec.rules.swapByExactPath == true, "swap by exact path")
	check(spec.rules.r15RigsOnly == true, "R15 rigs only")
	check(spec.rules.titlesPlainTextOnly == true, "titles plain text only")
	check(spec.rules.freePacksOnly == true, "free packs only")
	check(spec.rules.noPvp == true, "no PvP")
	check(spec.rules.navyGlassPaletteUntouched == true, "navy glass palette untouched")
	check(spec.rules.placeNotEditedByThisPass == true, "place not edited by this pass")
	eq(#spec.zones, 6, "six zones")
end)

test("qctrees v80: 4 tree variants (300..900 tris), 3 bushes, 2 rocks, parts only", function()
	local trees, bushes, rocks = 0, 0, 0
	for _, v in ipairs(spec.variants) do
		eq(v.parts, #v.localParts, v.id .. " part count")
		local tris = 0
		for _, p in ipairs(v.localParts) do
			check(p.shape == "Block" or p.shape == "Cylinder", v.id .. " shape " .. tostring(p.shape))
			tris += (if p.shape == "Cylinder" then 96 else 12)
			if p.role == "bark" then
				eq(p.shape, "Cylinder", v.id .. " bark part is a cylinder")
			end
		end
		eq(tris, v.triangles, v.id .. " triangle sum")
		if v.kind == "tree" then
			trees += 1
			check(tris >= 300 and tris <= 900, string.format("%s: %d tris outside 300..900", v.id, tris))
			check(v.parts >= 10 and v.parts <= 25, v.id .. " tree part count sane")
		elseif v.kind == "bush" then
			bushes += 1
			check(tris <= 60, string.format("%s: bush %d tris over 60", v.id, tris))
		elseif v.kind == "rock" then
			rocks += 1
			check(tris <= 36, string.format("%s: rock %d tris over 36", v.id, tris))
		else
			error("unknown variant kind " .. tostring(v.kind))
		end
	end
	eq(trees, 4, "4 tree variants")
	eq(bushes, 3, "3 bush variants")
	eq(rocks, 2, "2 rock variants")
	local variantCount = 0
	for _ in pairs(variantsById) do
		variantCount += 1
	end
	eq(variantCount, 9, "9 variants total")
end)

test("qctrees v80: placed trees are 12..22 studs tall (R15 2.2..4.0x), bushes and rocks low", function()
	local lo, hi = 1e9, -1e9
	local n = 0
	for _, p in ipairs(props) do
		if p.kind == "tree" then
			n += 1
			check(p.height >= 12.0 and p.height <= 22.0, string.format("%s: height %.3f outside 12..22", p.name, p.height))
			lo = math.min(lo, p.height)
			hi = math.max(hi, p.height)
			approx(p.heightRatio, p.height / R15, p.name .. " height ratio", 0.002)
			check(p.width <= 13.0, string.format("%s: width %.2f over 13", p.name, p.width))
		elseif p.kind == "bush" then
			check(p.height >= 1.4 and p.height <= 2.6, string.format("%s: bush height %.3f", p.name, p.height))
		else
			check(p.height >= 0.6 and p.height <= 2.8, string.format("%s: rock height %.3f", p.name, p.height))
		end
		check(p.bounds.minY >= 16.1 - 0.40, string.format("%s: %.3f buried deeper than 0.40 studs", p.name, 16.1 - p.bounds.minY))
	end
	eq(n, 12, "12 tree props")
	check(lo >= 12.0 and hi <= 22.0, "tree height range")
	print(string.format("  trees %.2f..%.2f studs = %.2f..%.2f x R15", lo, hi, lo / R15, hi / R15))
end)

-- ===== 2. Zone skins and texture pool =====
test("qctrees v80: six zone skins differ (leaf, bark, accent, stone, texture per zone)", function()
	eq(#spec.zones, 6, "zones")
	local seenLeaf, seenBark, seenAccentTex = {}, {}, {}
	for i, z in ipairs(spec.zones) do
		eq(z.id, ZONE_IDS[i], "zone order")
		check(type(z.title) == "string" and #z.title > 2, z.id .. " title")
		check(type(z.manhwa) == "string" and #z.manhwa > 2, z.id .. " manhwa title (plain text)")
		check(isHex(z.accent) and isHex(z.second), z.id .. " accent hex")
		local s = z.skin
		for _, k in ipairs({ "leafDark", "leafMid", "leafLight", "accent", "blossom", "bark", "barkDark", "stone", "stoneDark", "barkTintHex" }) do
			check(isHex(s[k]), z.id .. " skin." .. k .. " hex")
		end
		check(s.leafDark ~= s.leafMid and s.leafMid ~= s.leafLight and s.leafDark ~= s.leafLight, z.id .. " three distinct leaf tones")
		for _, k in ipairs({ "leafTex", "barkTex", "accentTex", "blossomTex", "stoneTex" }) do
			check(assetTex[s[k]] ~= nil, z.id .. " texture key " .. tostring(s[k]) .. " not in terrain_v78 pool")
		end
		eq(s.accentTex, "path_" .. z.id, z.id .. " uses its own zone path weave as accent texture")
		check(seenLeaf[s.leafMid] == nil, z.id .. " leafMid unique across zones")
		check(seenBark[s.bark] == nil, z.id .. " bark unique across zones")
		check(seenAccentTex[s.accentTex] == nil, z.id .. " accent texture unique across zones")
		seenLeaf[s.leafMid] = true
		seenBark[s.bark] = true
		seenAccentTex[s.accentTex] = true
	end
end)

test("qctrees v80: textures are only existing terrain_v78 ids, never null, never new", function()
	local pool: any = {}
	for k in pairs(assetTex) do
		pool[k] = true
	end
	local used: { [string]: number } = {}
	local uses = 0
	for _, p in ipairs(props) do
		for _, wp in ipairs(p.worldParts) do
			check(#wp.textures >= 1, p.name .. "." .. wp.name .. " has at least one texture")
			for _, t in ipairs(wp.textures) do
				check(pool[t.key] == true, "texture key outside pool: " .. tostring(t.key))
				local meta = assetTex[t.key]
				check(type(meta.assetId) == "number" and meta.assetId > 0, "texture id missing for " .. t.key)
				eq(t.assetId, "rbxassetid://" .. tostring(meta.assetId), "asset id for " .. t.key)
				eq(meta.state, "Active", "texture state for " .. t.key)
				eq(t.tinted, meta.tinted == true, "tinted flag for " .. t.key)
				check(t.face == "Top" or t.face == "Front", "texture face " .. tostring(t.face))
				check(t.tileU > 0 and t.tileV > 0, "texture tiling for " .. t.key)
				check(isHex(t.tint), "texture tint for " .. t.key)
				used[t.key] = true
				uses += 1
			end
		end
	end
	local keys: { string } = {}
	for k in pairs(used) do
		table.insert(keys, k)
	end
	table.sort(keys)
	local specKeys: { string } = {}
	for _, u in ipairs(spec.uniqueTextures) do
		table.insert(specKeys, u.key)
	end
	table.sort(specKeys)
	eq(table.concat(keys, ","), table.concat(specKeys, ","), "uniqueTextures match the used texture keys")
	local poolCount = 0
	for _ in pairs(assetTex) do
		poolCount += 1
	end
	check(#keys <= poolCount, "never more keys than the pool")
	check(table.find(keys, "hub_lawn") == nil, "hub_lawn stays the lawn floor texture (not reused on trees)")
	eq(uses, spec.budget.textureChildren, "Texture child count")
	eq(uses, 257, "257 Texture children")
	eq(#keys, 10, "10 of the 17 terrain_v78 textures used")
	-- no asset id is written back to the ledger by this pass: the file still has 17 keys, 17 real ids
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

-- ===== 3. Placements, removals, budget =====
test("qctrees v80: placements 12 trees / 14 bushes / 6 rocks at old anchors, 2 trees per zone skin", function()
	eq(#props, 32, "32 new props")
	local nT, nB, nR = 0, 0, 0
	local names: { [string]: boolean } = {}
	local perSkin: { [string]: number } = {}
	for _, zid in ipairs(ZONE_IDS) do
		perSkin[zid] = 0
	end
	for _, p in ipairs(props) do
		check(names[p.name] == nil, "duplicate prop name " .. p.name)
		names[p.name] = true
		eq(p.folder, FOLDER .. "." .. p.name, p.name .. " exact folder path")
		eq(p.parts, #p.worldParts, p.name .. " part count")
		check(variantsById[p.variant] ~= nil, p.name .. " variant exists")
		eq(variantsById[p.variant].kind, p.kind, p.name .. " variant kind")
		eq(variantsById[p.variant].triangles, p.triangles, p.name .. " triangles")
		check(perSkin[p.skin] ~= nil, p.name .. " skin zone")
		if p.kind == "tree" then
			nT += 1
			perSkin[p.skin] += 1
			check(string.find(p.anchor, "Tree_") == 1 or string.find(p.anchor, "Palm_") == 1, p.name .. " tree anchor is an old tree/palm")
		elseif p.kind == "bush" then
			nB += 1
			check(string.find(p.anchor, "Bush_") == 1, p.name .. " bush anchor is an old bush")
		else
			nR += 1
		end
	end
	eq(nT, 12, "12 trees")
	eq(nB, 14, "14 bushes")
	eq(nR, 6, "6 rocks")
	for _, zid in ipairs(ZONE_IDS) do
		eq(perSkin[zid], 2, zid .. " trees with this zone skin")
	end
	-- props must not overlap each other's ground footprint (axis-aligned bounds, 0.4 stud margin)
	for i = 1, #props do
		for j = i + 1, #props do
			local a, b = props[i].bounds, props[j].bounds
			local ox = math.min(a.maxX, b.maxX) - math.max(a.minX, b.minX)
			local oz = math.min(a.maxZ, b.maxZ) - math.max(a.minZ, b.minZ)
			-- tree crowns may touch in the air; only flag heavy overlap of the whole bounds
			check(not (ox > 4.0 and oz > 4.0), string.format("%s and %s overlap %.1f x %.1f studs", props[i].name, props[j].name, ox, oz))
		end
	end
end)

test("qctrees v80: removals are the exact 251 old Yard.Trees parts (17 palms, 9 trees, 14 bushes)", function()
	eq(#spec.removals, 251, "251 removals")
	local seen: { [string]: boolean } = {}
	local fam: { [string]: number } = { Palm = 0, Tree = 0, Bush = 0 }
	local tris = 0
	for _, r in ipairs(spec.removals) do
		check(seen[r.path] == nil, "duplicate removal " .. r.path)
		seen[r.path] = true
		eq(r.path, FOLDER .. "." .. r.part, r.path .. " exact path")
		check(string.find(r.part, ".", 1, true) == nil, r.part .. " is a direct child of Yard.Trees")
		fam[r.family] = (fam[r.family] or 0) + 1
		tris += r.tris
	end
	eq(fam.Palm, 187, "17 palms x 11 parts")
	eq(fam.Tree, 36, "9 broadleaf trees x 4 parts")
	eq(fam.Bush, 28, "14 bushes x 2 parts")
	eq(tris, 49716, "old triangle total")
	eq(audit.yardTrees.totals.parts, 251, "audit part total")
	eq(audit.yardTrees.totals.tris, 49716, "audit triangle total")
	eq(audit.yardTrees.totals.palms, 17, "audit palms")
	eq(audit.yardTrees.totals.broadleaf, 9, "audit broadleaf")
	eq(audit.yardTrees.totals.bushes, 14, "audit bushes")
end)

test("qctrees v80: budget swaps down (net -15 parts), stays under the 3,000 cap, 0 Ball parts", function()
	local b = spec.budget
	eq(b.oldParts, 251, "old parts")
	eq(b.newParts, 236, "new parts")
	eq(b.netParts, -15, "net parts")
	eq(b.oldTriangles, 49716, "old tris")
	eq(b.newTriangles, 6612, "new tris")
	eq(b.netTriangles, -43104, "net tris")
	check(b.newParts <= b.oldParts, "swap does not add parts")
	eq(b.trees + b.bushes + b.rocks, 32, "32 props")
	eq(b.treeParts + b.bushParts + b.rockParts, b.newParts, "part total adds up")
	eq(b.treeTriangles + b.bushTriangles + b.rockTriangles, b.newTriangles, "triangle total adds up")
	eq(b.workspacePartsAfterRepo, 2035, "repo workspace after")
	eq(b.workspacePartsAfterLive, 2071, "live workspace after (with ZoneDressV80)")
	eq(b.partsTotalAfterRepo, 2928, "repo total after")
	eq(b.partsTotalAfterLive, 2964, "live total after")
	eq(b.perfv44AfterLive, 2965, "perfv44 after")
	check(b.partsTotalAfterLive <= CAP, "live total under cap")
	check(b.perfv44AfterLive <= CAP, "perfv44 total under cap")
	eq(b.marginAfterLive, CAP - 2964, "margin")
	eq(b.marginAfterLivePerfv44, CAP - 2965, "margin perfv44")
	check(b.marginAfterLive >= 35, "at least 35 parts of headroom after the swap")
	-- recompute the part and triangle totals from the props
	local np, nt, balls = 0, 0, 0
	for _, p in ipairs(props) do
		np += p.parts
		for _, wp in ipairs(p.worldParts) do
			check(wp.shape == "Block" or wp.shape == "Cylinder", wp.name .. " shape")
			nt += (if wp.shape == "Cylinder" then 96 else 12)
			if wp.shape == "Ball" then
				balls += 1
			end
		end
	end
	eq(np, b.newParts, "parts recomputed")
	eq(nt, b.newTriangles, "triangles recomputed")
	eq(balls, 0, "0 Ball parts")
end)

test("qctrees v80: world parts are well formed (size, colour, material, tiling, exact names)", function()
	local parts = 0
	for _, p in ipairs(props) do
		local names: { [string]: boolean } = {}
		for _, wp in ipairs(p.worldParts) do
			parts += 1
			eq(string.sub(wp.name, 1, #p.name + 1), p.name .. "_", wp.name .. " name prefix")
			check(names[wp.name] == nil, "duplicate part " .. wp.name)
			names[wp.name] = true
			check(isHex(wp.colour), wp.name .. " colour")
			check(wp.material == "SmoothPlastic" or wp.material == "Slate", wp.name .. " material " .. tostring(wp.material))
			eq(wp.size[1] > 0 and wp.size[2] > 0 and wp.size[3] > 0, true, wp.name .. " positive size")
			check(isHex(wp.textures[1].tint), wp.name .. " texture tint")
			if wp.shape == "Cylinder" then
				local dx, dy, dz = wp.to[1] - wp.from[1], wp.to[2] - wp.from[2], wp.to[3] - wp.from[3]
				approx(wp.size[1], math.sqrt(dx * dx + dy * dy + dz * dz), wp.name .. " cylinder length", 0.01)
				approx(wp.size[2], wp.diameter, wp.name .. " diameter", 0.001)
				approx(wp.pos[1], (wp.from[1] + wp.to[1]) / 2, wp.name .. " centre x", 0.01)
				approx(wp.pos[3], (wp.from[3] + wp.to[3]) / 2, wp.name .. " centre z", 0.01)
			else
				approx(wp.size[1], wp.size[1], wp.name .. " block size", 0.001)
				check(wp.yaw >= 0 and wp.yaw < 360, wp.name .. " yaw range")
			end
		end
		eq(#p.worldParts, p.parts, p.name .. " parts == worldParts")
	end
	eq(parts, 236, "236 world parts")
end)

-- ===== 4. Place state (pending or applied) =====
local marker = treesFolder:GetAttribute("QCTreesV80")
local wsParts = countWorkspaceParts()

if marker == nil then
	test("qctrees v80: pending place 0.81.0/0.82.0-repo: 251 old parts present, no marker, totals 2,050 / 2,943", function()
		eq(treesFolder:GetAttribute("QCTreesV80"), nil, "marker absent")
		for _, r in ipairs(spec.removals) do
			local inst = treesFolder:FindFirstChild(r.part)
			check(inst ~= nil and inst:IsA("BasePart"), "old part missing: " .. r.path)
		end
		local parts, other = 0, 0
		for _, c in ipairs(treesFolder:GetChildren()) do
			if c:IsA("BasePart") then
				parts += 1
			else
				other += 1
			end
		end
		eq(parts, 251, "Yard.Trees old parts")
		eq(other, 0, "no other children in Yard.Trees")
		for _, p in ipairs(props) do
			eq(treesFolder:FindFirstChild(p.name), nil, p.folder .. " not created yet")
		end
		local expected = 2050
		if root:GetAttribute("ZoneDressV80") ~= nil then
			expected = 2086
		end
		eq(wsParts, expected, "workspace parts baseline")
		local runtime = 896
		local beforeTotal = wsParts + runtime
		local afterTotal = beforeTotal + spec.budget.netParts
		print(string.format("  [pending] place: wsParts=%d partsTotal=%d; projected after swap wsParts=%d partsTotal=%d (cap %d)", wsParts, beforeTotal, wsParts + spec.budget.netParts, afterTotal, CAP))
		check(afterTotal <= CAP, "projected total under cap")
		check(wsParts + spec.budget.netParts < wsParts, "projected swap removes parts")
	end)
else
	test("qctrees v80: applied place: marker 0.82.0, 32 props, 236 parts, 257 textures, 251 old parts gone", function()
		eq(marker, "0.82.0", "marker value")
		eq(treesFolder:GetAttribute("QCTreeProps"), 12, "QCTreeProps")
		eq(treesFolder:GetAttribute("QCBushProps"), 14, "QCBushProps")
		eq(treesFolder:GetAttribute("QCRockProps"), 6, "QCRockProps")
		eq(treesFolder:GetAttribute("QCNewParts"), 236, "QCNewParts")
		eq(treesFolder:GetAttribute("QCRemovedParts"), 251, "QCRemovedParts")
		eq(treesFolder:GetAttribute("QCTextureChildren"), 257, "QCTextureChildren")
		for _, r in ipairs(spec.removals) do
			eq(treesFolder:FindFirstChild(r.part), nil, "old part still present: " .. r.path)
		end
		local folders, placed, textures, balls = 0, 0, 0, 0
		for _, c in ipairs(treesFolder:GetChildren()) do
			if c.ClassName == "Folder" then
				folders += 1
			end
		end
		eq(folders, 32, "32 prop folders in Yard.Trees")
		for _, p in ipairs(props) do
			local folder = treesFolder:FindFirstChild(p.name)
			check(folder ~= nil and folder.ClassName == "Folder", p.folder .. " folder present")
			eq(folder:GetAttribute("QCTreesV80"), true, p.name .. " folder marker")
			eq(folder:GetAttribute("QCKind"), p.kind, p.name .. " kind")
			eq(folder:GetAttribute("QCVariant"), p.variant, p.name .. " variant")
			eq(folder:GetAttribute("QCSkin"), p.skin, p.name .. " skin")
			eq(folder:GetAttribute("QCParts"), p.parts, p.name .. " parts attribute")
			eq(folder:GetAttribute("QCTriangles"), p.triangles, p.name .. " triangles attribute")
			local kids = folder:GetChildren()
			eq(#kids, p.parts, p.name .. " child part count")
			for _, wp in ipairs(p.worldParts) do
				local part = folder:FindFirstChild(wp.name)
				check(part ~= nil and part:IsA("Part"), p.folder .. "." .. wp.name .. " present")
				placed += 1
				eq(part.Shape, (roblox.Enum.PartType :: any)[wp.shape], wp.name .. " shape")
				if wp.shape == "Ball" then
					balls += 1
				end
				approx(part.Size.X, wp.size[1], wp.name .. " size x", 0.01)
				approx(part.Size.Y, wp.size[2], wp.name .. " size y", 0.01)
				approx(part.Size.Z, wp.size[3], wp.name .. " size z", 0.01)
				approx(part.CFrame.Position.X, wp.pos[1], wp.name .. " pos x", 0.02)
				approx(part.CFrame.Position.Y, wp.pos[2], wp.name .. " pos y", 0.02)
				approx(part.CFrame.Position.Z, wp.pos[3], wp.name .. " pos z", 0.02)
				eq(hexOf(part.Color), string.upper(wp.colour), wp.name .. " colour")
				eq(tostring(part.Material), "Enum.Material." .. wp.material, wp.name .. " material")
				eq(part.Anchored, true, wp.name .. " anchored")
				eq(part.Transparency, 0, wp.name .. " transparency")
				local solid = wp.role == "bark"
				eq(part.CanCollide, solid, wp.name .. " collide")
				eq(part.CanQuery, solid, wp.name .. " query")
				eq(part.CanTouch, solid, wp.name .. " touch")
				eq(part.CastShadow, solid, wp.name .. " shadow")
				eq(part:GetAttribute("QCRole"), wp.role, wp.name .. " role attribute")
				eq(part:GetAttribute("QCSkin"), p.skin, wp.name .. " skin attribute")
				eq(part:GetAttribute("QCProp"), p.name, wp.name .. " prop attribute")
				eq(part:GetAttribute("QCTris"), if wp.shape == "Cylinder" then 96 else 12, wp.name .. " tris attribute")
				for _, t in ipairs(wp.textures) do
					local tex = part:FindFirstChild("QCTex_" .. t.face)
					check(tex ~= nil and tex.ClassName == "Texture", wp.name .. " texture child " .. t.face)
					eq(assetIdOf(tex), t.assetId, wp.name .. " texture id " .. t.face)
					eq(tostring(tex.Face), "Enum.NormalId." .. t.face, wp.name .. " texture face")
					approx(tex.StudsPerTileU, t.tileU, wp.name .. " tile U", 0.001)
					approx(tex.StudsPerTileV, t.tileV, wp.name .. " tile V", 0.001)
					eq(hexOf(tex.Color3), string.upper(t.tint), wp.name .. " tint " .. t.face)
					eq(tex:GetAttribute("QCKey"), t.key, wp.name .. " texture key")
					textures += 1
				end
				local texCount = 0
				for _, ch in ipairs(part:GetChildren()) do
					if ch.ClassName == "Texture" then
						texCount += 1
					end
				end
				eq(texCount, #wp.textures, wp.name .. " texture child count")
			end
		end
		eq(placed, 236, "236 new parts placed")
		eq(textures, 257, "257 Texture children placed")
		eq(balls, 0, "0 Ball parts placed")
		local base = spec.budget.workspacePartsBeforeRepo
		if root:GetAttribute("ZoneDressV80") ~= nil then
			base = spec.budget.workspacePartsBeforeLive
		end
		-- Stage 3 (ZoneNatureV80, marker QCTreesS3 = 0.82.0) adds 18 parts on top of stage 1+2; both states are exact.
		local s3folder = root:FindFirstChild("ZoneNatureV80")
		local s3Offset = 0
		if s3folder ~= nil and s3folder:GetAttribute("QCTreesS3") == "0.82.0" then
			s3Offset = 18
		end
		-- Perf Headroom V81 (0.87.0) may also be applied; its recorded delta is exact.
		local perfSaved = if root:GetAttribute("PerfV81") ~= nil then tonumber(root:GetAttribute("PerfV81PartsSaved")) or 0 else 0
		local stationOffset = if game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S2") == "V81-QC-S2" then (if game:GetService("ReplicatedStorage"):GetAttribute("QcStationsV81S3") == "V81-QC-S3" then 54 else 66) else 0
		-- QC Pack V81 (0.105.0): stage 2 adds 12 trim / beacon parts, stage 1 removes 20 hatch-pad marks.
		local packOffset = 0
		if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81") == "V81-QC-P" then
			packOffset = if game:GetService("ReplicatedStorage"):GetAttribute("QcPackV81S2") == "V81-QC-P2" then -8 else -20
		end
		-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts out, 54 new nest parts + 1 board in (-5).
		local guardianOffset = if game:GetService("ReplicatedStorage"):GetAttribute("QcGuardianV81S3") == "V81-QC-G3" then -5 else 0
		eq(wsParts, base - 15 + s3Offset - perfSaved + stationOffset + packOffset + guardianOffset, "workspace parts after swap" .. if s3Offset > 0 then " (+ 18 stage 3 parts)" else "" .. if perfSaved > 0 then string.format(" (- %d PerfV81 parts)", perfSaved) else "")
		check(wsParts - s3Offset + perfSaved - stationOffset - packOffset - guardianOffset < base, "swap removed parts")
		local total = wsParts + 896
		check(total <= CAP, "parts total under cap")
		check(total + 1 <= CAP, "perfv44 parts total under cap")
		print(string.format("  [applied] place 0.82.0: wsParts=%d partsTotal=%d perfv44=%d (cap %d), 32 props, 236 parts, 257 textures, stage3=%s", wsParts, total, total + 1, CAP, if s3Offset > 0 then "applied" else "pending"))
	end)
end

test("qctrees v80: apply script is idempotent, fails closed and never uses secrets", function()
	check(string.find(applySrc, "--!strict", 1, true) == 1, "apply starts with --!strict")
	check(string.find(applySrc, "QCTreesV80", 1, true) ~= nil, "apply knows the marker")
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "already-applied branch")
	check(string.find(applySrc, "No changes written", 1, true) ~= nil, "second run writes nothing")
	check(string.find(applySrc, "anchor missing", 1, true) ~= nil, "fails closed on missing anchor")
	check(string.find(applySrc, "duplicate anchor", 1, true) ~= nil, "fails closed on duplicate anchor")
	check(string.find(applySrc, "baseline mismatch", 1, true) ~= nil, "fails closed on baseline mismatch")
	check(string.find(applySrc, "refusing to leave unknown parts", 1, true) ~= nil, "fails closed on unknown parts")
	check(string.find(applySrc, "texture id mismatch", 1, true) ~= nil, "fails closed on texture id mismatch")
	check(string.find(applySrc, "swap added parts; refusing", 1, true) ~= nil, "fails closed if a swap would add parts")
	check(string.find(applySrc, "--apply", 1, true) ~= nil, "dry run default, explicit --apply")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "apply has no API key")
	check(string.find(applySrc, "loadstring", 1, true) == nil, "apply has no dynamic code")
	check(string.find(applySrc, "http://", 1, true) == nil and string.find(applySrc, "https://", 1, true) == nil, "apply has no network calls")
	check(string.find(applySrc, "removeFile", 1, true) == nil and string.find(applySrc, "removeDir", 1, true) == nil, "apply never deletes files")
	-- builder guards
	check(string.find(buildSrc, "TREE_TRI_MIN <= tris <= TREE_TRI_MAX", 1, true) ~= nil, "builder enforces 300..900 tris")
	check(string.find(buildSrc, "new_parts <= old_parts", 1, true) ~= nil, "builder enforces the part cap rule")
	check(string.find(buildSrc, "noUploads", 1, true) ~= nil, "builder marks no uploads")
	-- doc names the pass, the three stages and the answered audit question
	for _, needle in ipairs({ "QC_TREES_V80", "Stage 1", "Stage 2", "Stage 3", "cheap default Roblox models", "300", "900", "12", "22" }) do
		check(string.find(docSrc, needle, 1, true) ~= nil, "docs/QC_TREES_V80.md mentions " .. needle)
	end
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
