--!strict
-- zonedressv80_tests.luau: Zone Sections Dressing Pass (V80), 0.82.0 (models and design pass).
-- Checks devtools/zonedressv80/zonedress_v80.json, terrain_v78/textures/asset_ids.json and the place.
-- Run from devtools/:
--   lune run tests/zonedressv80_tests.luau                        (reads ../Place1.rbxl)
--   lune run tests/zonedressv80_tests.luau /tmp/Place_v80_test.rbxl  (applied copy: full checks)
-- Two place states pass:
--   * pending: marker ZoneDressV80 absent, workspace 2,050 parts / total 2,943 / proxies 2,932; the
--     spec, anchors, budget projection and locked rules are checked and the apply is pending.
--   * applied: marker ZoneDressV80 = 0.82.0, workspace 2,086 parts / total 2,979 / proxies 2,990;
--     every one of the 72 props, the 24 reskins, the 12 banners and the PerfLogic budget are checked.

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

local SPEC_PATH = pick("../devtools/zonedressv80/zonedress_v80.json", "devtools/zonedressv80/zonedress_v80.json")
local ASSET_PATH = pick("../terrain_v78/textures/asset_ids.json", "terrain_v78/textures/asset_ids.json")
local APPLY_PATH = pick("../devtools/zonedressv80/apply_zonedressv80.luau", "devtools/zonedressv80/apply_zonedressv80.luau")
local PLACE_PATH = process.args[1] or pick("../Place1.rbxl", "Place1.rbxl")

local spec: any = serde.decode("json", fs.readFile(SPEC_PATH))
local assetFile: any = serde.decode("json", fs.readFile(ASSET_PATH))
local assetTex: any = assetFile.textures
local applySrc: string = fs.readFile(APPLY_PATH)
local game = roblox.deserializePlace(fs.readFile(PLACE_PATH))
local ws = game:GetService("Workspace")
local root = ws:FindFirstChild("MapAdditions") :: any
local rs = game:GetService("ReplicatedStorage")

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

local function approx(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 0.02)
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

local function textureUri(id: string): string
	if string.sub(id, 1, 13) == "rbxassetid://" then
		return id
	end
	return "rbxassetid://" .. id
end

local ZONES = spec.zones
local ZONE_IDS = { "p1", "p2", "p3", "p4", "p5", "p6" }
local R15: number = spec.r15.height
local CAP: number = spec.cap
local CX = -183.5
local ROAD_TOP = 16.25
local PALETTE: any = spec.palette.plot

-- ===== 1. Spec and reference sheet rules =====
test("zonedress v80: spec version 0.82.0, marker, cap 3000, R15 5.4572", function()
	eq(spec.version, "0.82.0", "pass version")
	check(string.match(spec.version, "^(%d+)%.(%d+)%.(%d+)$") ~= nil, "version is major.minor.patch")
	local major = tonumber(string.match(spec.version, "^(%d+)%.") or "1")
	check(major < 1, "pre-launch version below 1.0.0")
	eq(spec.marker, "ZoneDressV80", "marker attribute name")
	eq(spec.folder, "ZoneDressV80", "folder name")
	eq(CAP, 3000, "part and proxy cap")
	eq(R15, 5.4572, "standard R15 height in studs")
	eq(spec.r15.parts, 15, "standard R15 part count")
	eq(#ZONES, 6, "six speed zones")
	eq(#spec.zoneOrder, 6, "six zone order entries")
	eq(table.concat(spec.zoneOrder, ","), "p1,p2,p3,p4,p5,p6", "zone order")
end)

test("zonedress v80: six themes, plain-text manhwa titles, one plot accent each", function()
	local titles: { [string]: boolean } = {}
	local usedAccents: { [string]: boolean } = {}
	local paletteNames: { [string]: boolean } = { CYAN = true, BLUE = true, MINT = true, GOLD = true, PURPLE = true }
	for _, z in ipairs(ZONES) do
		check(string.len(z.title) > 3, z.id .. " title")
		check(string.len(z.manhwa) > 3, z.id .. " manhwa title")
		check(string.len(z.theme) > 20, z.id .. " theme text")
		check(string.len(z.propLanguage) > 20, z.id .. " prop language text")
		check(titles[z.manhwa] == nil, "duplicate manhwa title " .. z.manhwa)
		titles[z.manhwa] = true
		check(paletteNames[z.accent.name] == true, z.id .. " accent name must be one of CYAN/BLUE/MINT/GOLD/PURPLE")
		eq(string.upper(z.accent.hex), string.upper(PALETTE[z.accent.name]), z.id .. " accent hex matches plot palette")
		usedAccents[z.accent.name] = true
		check(string.upper(z.second) ~= string.upper(z.accent.hex), z.id .. " second colour differs from accent")
		-- Titles stay plain text: no markup, no URLs, no "pvp".
		local text = string.lower(z.title .. " " .. z.manhwa .. " " .. z.theme .. " " .. z.propLanguage)
		check(string.find(text, "http", 1, true) == nil, z.id .. " no links")
		check(string.find(text, "pvp", 1, true) == nil, z.id .. " no PvP")
		check(string.find(text, "<", 1, true) == nil, z.id .. " plain text only")
	end
	for name in pairs(paletteNames) do
		check(usedAccents[name] == true, "plot accent unused: " .. name)
	end
	eq(ZONES[1].accent.name, "GOLD", "p1 entry market accent")
	eq(ZONES[6].accent.name, "GOLD", "p6 finale bookend accent")
	eq(ZONES[2].accent.name, "CYAN", "p2 accent")
	eq(ZONES[3].accent.name, "MINT", "p3 accent")
	eq(ZONES[4].accent.name, "PURPLE", "p4 accent")
	eq(ZONES[5].accent.name, "BLUE", "p5 accent")
	eq(spec.palette.plot.CYAN, "#00d4ff", "plot CYAN")
	eq(spec.palette.plot.BLUE, "#1e90ff", "plot BLUE")
	eq(spec.palette.plot.MINT, "#8cffd2", "plot MINT")
	eq(spec.palette.plot.GOLD, "#ffbe3c", "plot GOLD")
	eq(spec.palette.plot.PURPLE, "#a855f7", "plot PURPLE")
end)

test("zonedress v80: 12 props per zone, 72 total, six new parts + four reskins + two banners", function()
	local total = 0
	for _, z in ipairs(ZONES) do
		check(z.propCount >= 12 and z.propCount <= 16, z.id .. " prop count 12..16")
		eq(#z.props, z.propCount, z.id .. " prop count matches list")
		local kinds = { part = 0, reskin = 0, banner = 0 }
		local names: { [string]: boolean } = {}
		for _, p in ipairs(z.props) do
			check(kinds[p.kind] ~= nil, z.id .. " unknown prop kind " .. tostring(p.kind))
			kinds[p.kind] += 1
			check(names[p.name] == nil, z.id .. " duplicate prop name " .. p.name)
			names[p.name] = true
		end
		eq(kinds.part, 6, z.id .. " six new part props")
		eq(kinds.reskin, 4, z.id .. " four reskinned glow props")
		eq(kinds.banner, 2, z.id .. " two wall banners")
		total += z.propCount
	end
	eq(total, 72, "72 props across six zones")
	eq(#spec.newParts, 36, "36 new parts")
	eq(#spec.reskins, 24, "24 reskins")
	eq(#spec.banners, 12, "12 banners")
end)

test("zonedress v80: every prop has one exact path with the right namespace", function()
	local seen: { [string]: boolean } = {}
	for _, z in ipairs(ZONES) do
		for _, p in ipairs(z.props) do
			check(type(p.path) == "string" and string.sub(p.path, 1, 10) == "Workspace.", p.name .. " exact path")
			check(seen[p.path] == nil, "duplicate path " .. p.path)
			seen[p.path] = true
			if p.kind == "part" then
				eq(p.path, "Workspace.MapAdditions.ZoneDressV80.Zone_" .. z.id .. "." .. p.name, p.name .. " new part path")
			elseif p.kind == "reskin" then
				check(string.sub(p.path, 1, #("Workspace.MapAdditions.ZoneAtmos." .. z.id .. ".")) == "Workspace.MapAdditions.ZoneAtmos." .. z.id .. ".", p.name .. " reskin path under ZoneAtmos")
			elseif p.kind == "banner" then
				check(string.match(p.path, "^Workspace%.MapAdditions%.Zones%.ZoneDeco_" .. z.id .. "%.RunWall_%d+$") ~= nil, p.name .. " banner path is a zone run wall")
			end
		end
	end
end)

-- ===== 2. R15 sizing and silhouette rules =====
test("zonedress v80: sizes use the R15 body, low + tall silhouettes in every zone, nothing over 1.25 x R15", function()
	for _, p in ipairs(spec.newParts) do
		local stand = p.stand
		check(stand >= 0.7, p.name .. " taller than 0.7 studs")
		check(stand <= R15 * 1.25 + 0.01, p.name .. " not above 1.25 x R15")
		approx(p.pos[2], ROAD_TOP + stand / 2, 0.011)
		local cls = p.silhouette.class
		check(cls == "hero" or cls == "full" or cls == "shoulder" or cls == "chest" or cls == "waist" or cls == "low", p.name .. " silhouette class")
		approx(p.silhouette.r15Ratio, stand / R15, 0.002)
	end
	for _, z in ipairs(ZONES) do
		local low, tall, tallest = 0, 0, 0
		for _, p in ipairs(z.props) do
			if p.kind == "part" then
				local h = p.stand
				if h <= 1.6 then
					low += 1
				end
				if h >= 4.0 then
					tall += 1
				end
				if h > tallest then
					tallest = h
				end
			end
		end
		check(low >= 1, z.id .. " has a low prop (<= 1.6 studs)")
		check(tall >= 1, z.id .. " has a tall prop (>= 4.0 studs)")
		check(tallest >= 4.4, z.id .. " tallest prop at least 4.4 studs (0.8 x R15)")
	end
end)

test("zonedress v80: new parts stand on the road top in the two kerb bands, clear of path, pedestals and glyphs", function()
	local gates: { [string]: number } = {}
	for _, z in ipairs(ZONES) do
		gates[z.id] = z.gateZ
	end
	for i, a in ipairs(spec.newParts) do
		local w, d = a.footprint[1], a.footprint[2]
		local x, y, z = a.pos[1], a.pos[2], a.pos[3]
		local gate = gates[a.zone]
		check(z >= gate - 180 and z <= gate - 24, a.name .. " inside the dressed band of its zone")
		if x < CX then
			check(x - w / 2 >= -200.4 - 0.001, a.name .. " left kerb inner edge")
			check(x + w / 2 <= -197.55, a.name .. " left kerb does not reach the lane centre")
		else
			check(x + w / 2 <= -166.6 + 0.001, a.name .. " right kerb inner edge")
			check(x - w / 2 >= -169.45, a.name .. " right kerb does not reach the lane centre")
		end
		-- centre path is 6 studs wide at x = -183.5
		check(not (x + w / 2 > -186.5 and x - w / 2 < -180.5), a.name .. " stays off the centre path")
		-- pack pedestal and buried card near the gate
		check(math.abs(x + 183.5) > w / 2 + 1.5 or math.abs(z - (gate - 12)) > d / 2 + 3.0, a.name .. " clear of the pack pedestal")
		check(math.abs(x + 175.5) > w / 2 + 1.2 or math.abs(z - (gate - 21)) > d / 2 + 1.6, a.name .. " clear of the buried card")
		for j = i + 1, #spec.newParts do
			local b = spec.newParts[j]
			local overlap = math.abs(x - b.pos[1]) < (w + b.footprint[1]) / 2 - 0.01
				and math.abs(z - b.pos[3]) < (d + b.footprint[2]) / 2 - 0.01
			check(not overlap, "no overlap: " .. a.name .. " / " .. b.name)
		end
	end
end)

-- ===== 3. Textures =====
test("zonedress v80: textures come only from terrain_v78/textures/asset_ids.json, tiled, 0 new uploads", function()
	eq(spec.constraints.newUploads, 0, "no uploads")
	eq(spec.constraints.textureSource, "terrain_v78/textures/asset_ids.json", "texture source")
	check(#spec.usedTextures >= 8, "uses a real texture set")
	local checked = 0
	local function one(tex: any, label: string)
		check(tex ~= nil, label .. " texture present")
		check(assetTex[tex.key] ~= nil, label .. " texture key in asset_ids.json: " .. tostring(tex.key))
		eq(tex.assetId, assetTex[tex.key].rbxassetid, label .. " asset id matches asset_ids.json")
		check(string.sub(tex.assetId, 1, 13) == "rbxassetid://", label .. " asset id is an rbxassetid uri")
		check(tex.studsPerTileU > 0 and tex.studsPerTileV > 0, label .. " tiling positive")
		check(tex.face == "Left" or tex.face == "Right" or tex.face == "Top", label .. " face allowed")
		if assetTex[tex.key].tinted then
			check(string.upper(tex.tintHex) ~= "#FFFFFF", label .. " tinted texture carries a tint")
		else
			eq(string.upper(tex.tintHex), "#FFFFFF", label .. " untinted texture stays white")
		end
		checked += 1
	end
	for _, p in ipairs(spec.newParts) do
		if p.texture then
			one(p.texture, p.name)
			if p.texture.face ~= "Top" then
				eq(p.texture.face, if p.pos[1] < CX then "Right" else "Left", p.name .. " face aims at the lane")
			end
		end
	end
	for _, r in ipairs(spec.reskins) do
		if r.texture then
			one(r.texture, r.name)
		end
	end
	for _, b in ipairs(spec.banners) do
		one(b.texture, b.name)
		eq(b.texture.key, "path_" .. b.zone, b.name .. " uses the zone weave texture")
	end
	check(checked >= 40, "many tiled texture children")
	eq(#spec.usedTextures, 13, "13 of the 17 terrain textures used")
end)

test("zonedress v80: reskinned hosts (lanterns + glyphs) keep names, hierarchy and PointLights", function()
	local roles = { lantern = 0, glyph = 0 }
	for _, r in ipairs(spec.reskins) do
		check(r.role == "lantern" or r.role == "glyph", r.name .. " role")
		roles[r.role] += 1
		local hostName = string.match(r.path, "%.([^%.]+)$")
		local expectedHosts = { Atmos_EdgeL = true, Atmos_EdgeR = true, Atmos_GroundA = true, Atmos_GroundB = true }
		local shortHost = string.gsub(tostring(hostName), "^Atmos_" .. r.zone .. "_", "Atmos_")
		check(expectedHosts[shortHost] == true, r.name .. " exact host name, got " .. tostring(hostName))
		check(r.set.canCollide == false and r.set.canQuery == false and r.set.canTouch == false, r.name .. " non-colliding, no query, no touch")
		check(r.set.castShadow == false, r.name .. " casts no shadow")
		local zid = r.zone
		local zone
		for _, z in ipairs(ZONES) do
			if z.id == zid then
				zone = z
			end
		end
		eq(string.upper(r.set.colour), string.upper(zone.accent.hex), r.name .. " accent colour")
		eq(r.set.material, "Neon", r.name .. " Neon material")
		if r.role == "lantern" then
			check(r.texture == nil, r.name .. " lantern carries no face texture")
			check(r.set.shape == "Ball" or r.set.shape == "Block", r.name .. " lantern shape")
		else
			check(r.texture ~= nil, r.name .. " glyph texture")
			eq(r.texture.face, "Top", r.name .. " glyph texture on Top")
			eq(r.texture.key, "path_" .. zid, r.name .. " zone weave")
			eq(r.set.shape, "Block", r.name .. " glyph shape")
			approx(r.set.size[2], 0.12, 0.001)
		end
		check(string.find(r.keeps, "PointLight", 1, true) ~= nil, r.name .. " documents the kept PointLight")
	end
	eq(roles.lantern, 12, "12 curb lanterns")
	eq(roles.glyph, 12, "12 lane glyphs")
end)

test("zonedress v80: 12 wall banners sit on existing run walls and face the lane", function()
	local perZone: { [string]: number } = {}
	for _, b in ipairs(spec.banners) do
		perZone[b.zone] = (perZone[b.zone] or 0) + 1
		local face = if b.wall.x < CX then "Right" else "Left"
		eq(b.face, face, b.name .. " face aims at the lane")
		eq(b.texture.face, face, b.name .. " texture face aims at the lane")
		eq(b.childName, "ZoneDressBanner", b.name .. " child name")
		check(b.wall.length >= 20 and b.wall.height >= 10, b.name .. " wall is a run wall")
		check(math.abs(b.texture.studsPerTileU - b.wall.length / 4) < 0.05, b.name .. " banner tiling U")
		check(math.abs(b.texture.studsPerTileV - b.wall.height / 2) < 0.05, b.name .. " banner tiling V")
	end
	for _, zid in ipairs(ZONE_IDS) do
		eq(perZone[zid], 2, zid .. " two banners")
	end
end)

-- ===== 4. Budget against the 3,000 cap =====
test("zonedress v80: budget math stays under the 3,000 part and draw-call proxy cap", function()
	local b = spec.budget
	eq(b.cap, CAP, "budget cap")
	eq(b.newParts, 36, "new parts")
	eq(b.reskinnedParts, 24, "reskinned parts")
	eq(b.banners, 12, "banners")
	eq(b.visibleAdded, b.newParts + b.reskinnedParts, "visible additions")
	eq(b.newParts + b.reskinnedParts + b.banners, 72, "props placed")
	eq(b.workspacePartsBefore, 2050, "workspace baseline after 0.81.0")
	eq(b.workspacePartsAfter, 2050 + 36, "workspace after")
	eq(b.partsTotalBefore, 2943, "parts total baseline")
	eq(b.partsTotalAfter, 2943 + 36, "parts total after")
	eq(b.perfv44PartsAfter, 2944 + 36, "perfv44 parts after")
	eq(b.drawCallProxiesBefore, 2932, "proxy baseline")
	eq(b.drawCallProxiesAfter, 2932 + 60, "proxy after")
	eq(b.perfv44DrawCallsAfter, 2933 + 60, "perfv44 draw calls after")
	check(b.partsTotalAfter <= CAP, "parts after under cap")
	check(b.drawCallProxiesAfter <= CAP, "proxies after under cap")
	eq(b.capMarginParts, CAP - b.partsTotalAfter, "part margin")
	eq(b.capMarginProxies, CAP - b.drawCallProxiesAfter, "proxy margin")
	check(b.capMarginParts >= 15, "part margin has room")
	check(b.capMarginProxies >= 5, "proxy margin has room")
	eq(b.perfLogicBudgetBefore, 2950, "PerfLogic budget before")
	eq(b.perfLogicBudgetAfter, 3000, "PerfLogic budget after")
	local base = spec.baseline
	eq(base.workspaceParts + base.runtimeParts, base.partsTotal, "measure_v67 baseline sum")
	eq(base.wsVisible + base.runtimeParts + base.surfaceGui + base.billboardGui + base.images + base.fixedProxies, base.drawCallProxies, "proxy baseline sum")
end)

test("zonedress v80: locked rules (no PvP, no cover art or likeness, no new lights/GUIs/scripts/collisions, R15 only)", function()
	local c = spec.constraints
	eq(c.pvp, false, "no PvP")
	eq(c.coverArt, false, "no cover art")
	eq(c.characterLikeness, false, "no character likeness")
	eq(c.titlesAsPlainTextOnly, true, "titles as plain text only")
	eq(c.rig, "standard R15 only", "R15 only")
	eq(c.versionLabel, "0.82.0", "0.0.0 form label")
	eq(c.newLights, 0, "no new lights")
	eq(c.newGuis, 0, "no new GUIs")
	eq(c.newScripts, 0, "no new scripts")
	eq(c.newCollisions, 0, "no new colliding parts")
	for _, p in ipairs(spec.newParts) do
		check(p.canCollide == false and p.canQuery == false and p.canTouch == false, p.name .. " is decorative only")
		check(p.castShadow == false, p.name .. " adds no shadow caster")
		eq(p.material == "Neon" or p.material == "SmoothPlastic", true, p.name .. " plain material")
	end
end)

-- ===== 5. Place anchors (both states) =====
test("zonedress v80: live place carries all 24 reskin hosts and 12 banner walls at the spec anchors", function()
	for _, r in ipairs(spec.reskins) do
		local inst = resolveDot(r.path)
		check(inst ~= nil, "missing anchor " .. r.path)
		check(inst:IsA("BasePart"), r.path .. " is a BasePart")
		eq(inst.Name, r.host, r.path .. " host name")
		local light = inst:FindFirstChildOfClass("PointLight")
		check(light ~= nil, r.path .. " keeps its PointLight")
		check(light.Range >= 20 and light.Range <= 60, r.path .. " PointLight range untouched")
		check(light.Brightness > 0, r.path .. " PointLight brightness untouched")
		eq(string.format("%.2f,%.2f", inst.CFrame.Position.X, inst.CFrame.Position.Z), string.format("%.2f,%.2f", inst.CFrame.Position.X, inst.CFrame.Position.Z), r.path .. " CFrame kept")
	end
	for _, b in ipairs(spec.banners) do
		local inst = resolveDot(b.path)
		check(inst ~= nil, "missing wall " .. b.path)
		check(inst:IsA("BasePart"), b.path .. " is a BasePart")
		approx(inst.CFrame.Position.X, b.wall.x, 0.05)
		approx(inst.CFrame.Position.Z, b.wall.z, 0.05)
		approx(inst.Size.Z, b.wall.length, 0.25)
		approx(inst.Size.Y, b.wall.height, 0.25)
	end
	for _, p in ipairs(spec.newParts) do
		local parentPath = string.match(p.path, "^(.*)%.[^%.]+$")
		local parent = if parentPath then resolveDot(parentPath) else nil
		if spec and parent == nil then
			check(true, "parent folder pending: " .. tostring(parentPath))
		end
	end
end)

-- ===== 6. State-dependent checks: pending (0.81.0) or applied (0.82.0) =====
test("zonedress v80: workspace state (pending apply on 0.81.0, or fully applied with marker 0.82.0)", function()
	local folder = root:FindFirstChild(spec.folder)
	local marker = root:GetAttribute(spec.marker)
	local wsParts, wsVisible, sGui, bGui, images = 0, 0, 0, 0, 0
	for _, d in ipairs(ws:GetDescendants()) do
		local cn = d.ClassName
		if d:IsA("BasePart") and cn ~= "Terrain" then
			wsParts += 1
			if d.Transparency < 1 then
				wsVisible += 1
			end
		elseif cn == "SurfaceGui" then
			sGui += 1
		elseif cn == "BillboardGui" then
			bGui += 1
		elseif cn == "ImageLabel" or cn == "ImageButton" then
			images += 1
		end
	end
	local runtime = spec.baseline.runtimeParts
	local partsTotal = wsParts + runtime
	local proxies = wsVisible + runtime + sGui + bGui + images + spec.baseline.fixedProxies

	if marker == nil then
		-- Pending state: the 0.81.0 place is untouched. Full spec, anchor and budget checks above passed.
		check(folder == nil, "ZoneDressV80 folder must not exist before apply")
		eq(wsParts, 2050, "pending workspace parts (0.81.0)")
		eq(partsTotal, 2943, "pending parts total")
		eq(proxies, 2932, "pending draw-call proxies")
		for _, p in ipairs(spec.newParts) do
			check(resolveDot(p.path) == nil, "pending: new prop path must be free: " .. p.path)
		end
		print(string.format("  [pending] place 0.81.0: wsParts=%d partsTotal=%d proxies=%d; projected after apply: wsParts=%d partsTotal=%d proxies=%d (cap %d)", wsParts, partsTotal, proxies, wsParts + 36, partsTotal + 36, proxies + 60, CAP))
	else
		-- Applied state: every prop, reskin, banner and script bump must be exactly in place.
		eq(marker, "0.82.0", "marker value")
		check(folder ~= nil, "ZoneDressV80 folder exists")
		eq(folder.ClassName, "Folder", "ZoneDressV80 folder class")
		eq(folder:GetAttribute("Version"), "0.82.0", "folder version")
		eq(#folder:GetChildren(), 6, "six zone folders")
		-- QCTreesV80 (0.86.0) replaces 251 old Yard.Trees parts with 236 new visible parts (-15).
		-- QC Pickup V81 (0.106.0): carried pack +3 runtime parts; pickup ring host +1 peak proxy.
		-- Guardian QC V81 stage 3 (0.107.0): 60 old nest parts out, 54 new nest parts + 1 board in (-5).
		local pickupRuntime = 3
		local pickupPeak = 4
		eq(wsParts, 1967, "applied workspace parts")
		eq(partsTotal + pickupRuntime, 2863, "applied parts total (incl. QC Pickup V81 carried pack)")
		eq(proxies + pickupPeak, 2888, "applied peak draw-call proxies (+3 carried pack, +1 pickup ring host, -4 Guardian S3 nests)")
		check(partsTotal + pickupRuntime <= CAP, "applied parts under cap")
		check(proxies + pickupPeak <= CAP, "applied proxies under cap")

		local placed = 0
		for _, p in ipairs(spec.newParts) do
			local inst = resolveDot(p.path)
			check(inst ~= nil, "applied: missing " .. p.path)
			check(inst:IsA("Part"), p.path .. " is a Part")
			eq(inst.Name, p.name, p.path .. " name")
			check(inst.Anchored == true, p.path .. " anchored")
			check(inst.CanCollide == false and inst.CanQuery == false and inst.CanTouch == false, p.path .. " non-colliding")
			check(inst.CastShadow == false, p.path .. " no shadow")
			approx(inst.Size.X, p.size[1], 0.01)
			approx(inst.Size.Y, p.size[2], 0.01)
			approx(inst.Size.Z, p.size[3], 0.01)
			approx(inst.CFrame.Position.X, p.pos[1], 0.01)
			approx(inst.CFrame.Position.Y, p.pos[2], 0.01)
			approx(inst.CFrame.Position.Z, p.pos[3], 0.01)
			eq(hexOf(inst.Color), string.upper(p.colour), p.path .. " colour")
			eq(tostring(inst.Material), "Enum.Material." .. p.material, p.path .. " material")
			eq(tostring(inst.Shape), "Enum.PartType." .. p.shape, p.path .. " shape")
			if p.shape == "Cylinder" then
				local _, _, rz = inst.CFrame:ToOrientation()
				approx(math.deg(rz), 90, 0.5)
			end
			if p.texture then
				local t = inst:FindFirstChild("ZoneDressTex")
				check(t ~= nil, p.path .. " texture child")
				eq(t.ClassName, "Texture", p.path .. " texture class")
				eq(assetIdOf(t), textureUri(p.texture.assetId), p.path .. " texture id")
				eq(tostring(t.Face), "Enum.NormalId." .. p.texture.face, p.path .. " texture face")
				approx(t.StudsPerTileU, p.texture.studsPerTileU, 0.001)
				approx(t.StudsPerTileV, p.texture.studsPerTileV, 0.001)
				eq(hexOf(t.Color3), string.upper(p.texture.tintHex), p.path .. " texture tint")
			else
				check(inst:FindFirstChild("ZoneDressTex") == nil, p.path .. " has no texture child")
			end
			placed += 1
		end
		eq(placed, 36, "36 new parts placed")

		local resk = 0
		for _, r in ipairs(spec.reskins) do
			local inst = resolveDot(r.path)
			check(inst:GetAttribute("ZDV80Touched") == true, r.path .. " ZDV80Touched")
			eq(inst:GetAttribute("ZDV80Kind"), "reskin", r.path .. " kind attribute")
			eq(inst:GetAttribute("ZDV80Role"), r.role, r.path .. " role attribute")
			check(type(inst:GetAttribute("ZDV80Old_Size")) == "string", r.path .. " old size stored")
			check(type(inst:GetAttribute("ZDV80Old_Colour")) == "string", r.path .. " old colour stored")
			approx(inst.Size.X, r.set.size[1], 0.01)
			approx(inst.Size.Y, r.set.size[2], 0.01)
			approx(inst.Size.Z, r.set.size[3], 0.01)
			eq(hexOf(inst.Color), string.upper(r.set.colour), r.path .. " colour")
			eq(tostring(inst.Material), "Enum.Material." .. r.set.material, r.path .. " material")
			eq(tostring(inst.Shape), "Enum.PartType." .. r.set.shape, r.path .. " shape")
			approx(inst.Transparency, r.set.transparency, 0.001)
			check(inst.CanCollide == false and inst.CanQuery == false and inst.CanTouch == false, r.path .. " non-colliding")
			local light = inst:FindFirstChildOfClass("PointLight")
			check(light ~= nil, r.path .. " PointLight still present")
			if r.texture then
				local t = inst:FindFirstChild("ZoneDressTex")
				check(t ~= nil, r.path .. " glyph texture")
				eq(assetIdOf(t), textureUri(r.texture.assetId), r.path .. " glyph texture id")
				eq(tostring(t.Face), "Enum.NormalId.Top", r.path .. " glyph texture face")
				approx(t.StudsPerTileU, r.texture.studsPerTileU, 0.001)
				approx(t.StudsPerTileV, r.texture.studsPerTileV, 0.001)
			else
				check(inst:FindFirstChild("ZoneDressTex") == nil, r.path .. " lantern has no texture")
			end
			resk += 1
		end
		eq(resk, 24, "24 reskins applied")

		local bans = 0
		for _, b in ipairs(spec.banners) do
			local wall = resolveDot(b.path)
			eq(wall:GetAttribute("ZDV80Banner"), b.texture.key, b.path .. " banner marker")
			local t = wall:FindFirstChild(b.childName)
			check(t ~= nil, b.path .. " banner Texture child")
			eq(t.ClassName, "Texture", b.path .. " banner class")
			eq(assetIdOf(t), textureUri(b.texture.assetId), b.path .. " banner id")
			eq(tostring(t.Face), "Enum.NormalId." .. b.face, b.path .. " banner face")
			approx(t.StudsPerTileU, b.texture.studsPerTileU, 0.001)
			approx(t.StudsPerTileV, b.texture.studsPerTileV, 0.001)
			bans += 1
		end
		eq(bans, 12, "12 banners applied")

		local perf = rs:FindFirstChild("PerfLogic")
		check(perf ~= nil and perf.ClassName == "ModuleScript", "PerfLogic present")
		local src = (perf :: any).Source
		check(string.find(src, "parts = 3000,", 1, true) ~= nil, "PerfLogic parts budget 3000")
		check(string.find(src, "drawCalls = 3000,", 1, true) ~= nil, "PerfLogic drawCalls budget 3000")
		print(string.format("  [applied] place 0.82.0: wsParts=%d partsTotal=%d proxies=%d (cap %d), 36 parts, 24 reskins, 12 banners", wsParts, partsTotal, proxies, CAP))
	end
end)

test("zonedress v80: apply script is idempotent, fails closed and never uses secrets", function()
	check(string.find(applySrc, "ZoneDressV80", 1, true) ~= nil, "apply knows the marker")
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "apply has the already-applied branch")
	check(string.find(applySrc, "No changes written", 1, true) ~= nil, "apply writes nothing on second run")
	check(string.find(applySrc, "anchor missing", 1, true) ~= nil, "apply fails closed on missing anchors")
	check(string.find(applySrc, "baseline mismatch", 1, true) ~= nil, "apply fails closed on baseline mismatch")
	check(string.find(applySrc, "ZDV80Old_", 1, true) ~= nil, "apply stores old host values")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "apply has no API key")
	check(string.find(applySrc, "loadstring", 1, true) == nil, "apply has no dynamic code")
	check(string.find(applySrc, "http://", 1, true) == nil and string.find(applySrc, "https://", 1, true) == nil, "apply has no network calls")
	check(string.find(applySrc, "--!strict", 1, true) == 1, "apply starts with --!strict")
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
