--!strict
-- export_render_parts.luau: writes promo/scale_v80/scene_parts.json for the 0.82.0 renders.
--
-- Run from devtools/:
--   lune run scalev80/export_render_parts.luau
--
-- Read-only on Place1.rbxl. Reads the part tables of the runtime models (Pack_* parts, Unit_* rig)
-- plus the targets in scalev80/ScaleV80.luau, and writes per-family "before" (0.81.0 runtime size)
-- and "after" (target size) box lists with scene positions. Bench, zone sign and crate stack are
-- box proxies from the spec numbers (their assets load at runtime and are not in the place file);
-- the R15 dummy is the real R15 rig table of a unit (HumanoidRootPart hidden).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local PLACE = "../Place1.rbxl"
local SPEC = "scalev80/ScaleV80.luau"
local OUT = "../promo/scale_v80/scene_parts.json"

local place = roblox.deserializePlace(fs.readFile(PLACE))
local spec: any = luau.load(fs.readFile(SPEC), { debugName = "ScaleV80" })()
local serverStorage = place:GetService("ServerStorage")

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

local function moduleTable(moduleName: string): { any }
	local module = serverStorage:FindFirstChild(moduleName)
	if not module then
		error("missing module: ServerStorage." .. moduleName)
	end
	local src = module.Source
	local marker = if string.find(src, "\n\tparts = {", 1, true) then "\n\tparts = {" else "\n\trig = {"
	return luau.load("return " .. tableAfter(src, marker), { debugName = moduleName })()
end

local function minY(parts: { any }): number
	local m = 1e9
	for _, p in ipairs(parts) do
		m = math.min(m, p.center[2] - p.size[2] / 2)
	end
	return m
end

-- Normalise a model part table to render entries; skips the invisible HumanoidRootPart.
local function norm(parts: { any }, f: number, shiftY: number): { any }
	local out = {}
	for _, p in ipairs(parts) do
		if p.name ~= "HumanoidRootPart" then
			local entry: any = {
				n = p.name,
				s = { p.size[1] * f, p.size[2] * f, p.size[3] * f },
				c = { p.center[1] * f, p.center[2] * f + shiftY, p.center[3] * f },
			}
			if p.material then
				entry.m = p.material
			end
			if p.transparency and p.transparency > 0 then
				entry.t = p.transparency
			end
			table.insert(out, entry)
		end
	end
	return out
end

-- Uniform scale about the ground centre: sizes x f, feet moved to y = 0.
local function scaled(parts: { any }, f: number, minYValue: number): { any }
	return norm(parts, f, -(minYValue * f))
end

local function bounds(parts: { any }): { number }
	local mn = { 1e9, 1e9, 1e9 }
	local mx = { -1e9, -1e9, -1e9 }
	for _, p in ipairs(parts) do
		for a = 1, 3 do
			mn[a] = math.min(mn[a], p.c[a] - p.s[a] / 2)
			mx[a] = math.max(mx[a], p.c[a] + p.s[a] / 2)
		end
	end
	return { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
end

-- ===== Model part tables =====
local mdl: any = {}
mdl.r15 = moduleTable("Unit_121916668186891")
mdl.helper_intern = moduleTable("Unit_131820464673726")
mdl.helper_editor = moduleTable("Unit_72667551717722")
mdl.helper_producer = moduleTable("Unit_126150266012387")
mdl.treadmill = moduleTable("Pack_85881484877404")
mdl.rebirth_altar = moduleTable("Pack_113303151954593")
mdl.manhwa_stall = moduleTable("Pack_136120127217502")
mdl.lamp_post = moduleTable("Pack_125774386499533")
mdl.upgrade_board = moduleTable("Pack_81008801146116")

-- Bench box proxy from the bench spec: 3.60 x 1.97 x 1.30; seat top 1.30, backrest top 1.97.
local BENCH = {
	{ name = "BenchLeg_L", size = { 0.4, 1.08, 1.2 }, center = { -1.5, 0.54, 0 } },
	{ name = "BenchLeg_R", size = { 0.4, 1.08, 1.2 }, center = { 1.5, 0.54, 0 } },
	{ name = "BenchBaseBeam", size = { 3.1, 0.3, 1.1 }, center = { 0, 0.85, 0 } },
	{ name = "BenchSeat", size = { 3.6, 0.22, 1.3 }, center = { 0, 1.19, 0 } },
	{ name = "BenchBackrest", size = { 3.6, 0.67, 0.22 }, center = { 0, 1.635, 0.54 } },
	{ name = "BenchAccent_Seat", size = { 3.2, 0.05, 0.03 }, center = { 0, 1.19, -0.635 }, material = "Neon", transparency = 0 },
	{ name = "BenchAccent_Back", size = { 3.2, 0.3, 0.04 }, center = { 0, 1.6, 0.63 }, material = "Neon", transparency = 0 },
}
-- Zone sign box proxy from its spec size 4.40 x 5.73 x 1.36.
local ZONE_SIGN = {
	{ name = "SignPost", size = { 0.6, 5.0, 0.6 }, center = { 0, 2.5, 0 } },
	{ name = "SignBody", size = { 4.4, 2.6, 1.36 }, center = { 0, 3.5, 0 } },
	{ name = "SignCap", size = { 4.4, 0.6, 1.0 }, center = { 0, 5.43, 0 } },
	{ name = "SignNeon", size = { 3.2, 0.9, 0.06 }, center = { 0, 3.5, -0.655 }, material = "Neon", transparency = 0 },
}
-- Market crate stack box proxy from its spec size 2.46 x 2.78 x 2.43.
local CRATE_STACK = {
	{ name = "Crate_1", size = { 2.46, 1.0, 2.43 }, center = { 0, 0.5, 0 } },
	{ name = "Crate_2", size = { 1.9, 0.95, 1.9 }, center = { 0, 1.475, 0.05 } },
	{ name = "Crate_3", size = { 1.3, 0.83, 1.4 }, center = { 0, 2.365, 0 } },
}
mdl.bench = BENCH
mdl.zone_sign = ZONE_SIGN
mdl.market_crate_stack = CRATE_STACK

-- ===== Static safe-zone props (Workspace BaseParts read from the place) =====
local workspace = place:GetService("Workspace")
local function staticGroup(folderPath: { string }, prefix: string)
	local inst: any = workspace
	for _, n in ipairs(folderPath) do
		inst = inst:FindFirstChild(n)
	end
	if not inst then
		error("missing folder: " .. table.concat(folderPath, "."))
	end
	local parts: { any } = {}
	for _, part in ipairs(inst:GetChildren()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, #prefix) == prefix then
			local cf = part.CFrame
			table.insert(parts, {
				name = part.Name,
				size = { part.Size.X, part.Size.Y, part.Size.Z },
				center = { cf.Position.X, cf.Position.Y, cf.Position.Z },
				material = (if string.find(tostring(part.Material), "Neon", 1, true) then "Neon" else nil),
			})
		end
	end
	return parts
end

-- Same rule as apply_scale_v80.luau: Size x scale, centre moved away from the group's ground anchor.
local function staticPair(folderPath: { string }, prefix: string, row: any, anchorKind: string)
	local parts = staticGroup(folderPath, prefix)
	local base = { 1e9, 1e9, 1e9 }
	local top = { -1e9, -1e9, -1e9 }
	for _, p in ipairs(parts) do
		for a = 1, 3 do
			base[a] = math.min(base[a], p.center[a] - p.size[a] / 2)
			top[a] = math.max(top[a], p.center[a] + p.size[a] / 2)
		end
	end
	local bcx, bcz, by0 = (base[1] + top[1]) / 2, (base[3] + top[3]) / 2, base[2]
	local ax = if anchorKind == "minX" then base[1] elseif anchorKind == "maxZ" then bcx else bcx
	local az = if anchorKind == "maxZ" then top[3] elseif anchorKind == "minX" then bcz else bcz
	local before, after = {}, {}
	for _, p in ipairs(parts) do
		local lc = { p.center[1] - bcx, p.center[2] - by0, p.center[3] - bcz }
		local entryB: any = { n = p.name, s = p.size, c = lc }
		local entryA: any = {
			n = p.name,
			s = { p.size[1] * row.scale, p.size[2] * row.scale, p.size[3] * row.scale },
			c = {
				(ax + (p.center[1] - ax) * row.scale) - bcx,
				(by0 + (p.center[2] - by0) * row.scale) - by0,
				(az + (p.center[3] - az) * row.scale) - bcz,
			},
		}
		if p.material then
			entryB.m = p.material
			entryA.m = p.material
		end
		table.insert(before, entryB)
		table.insert(after, entryA)
	end
	return before, after
end

-- ===== Before / after part lists per actor =====
local zs = spec.ZoneArt.bench.scale
local function propScale(name: string): number
	return spec.Props[name].scale
end

local actorParts: any = {}
local function defineActor(actor: string, before: { any }, after: { any })
	actorParts[actor] = { before = before, after = after }
end

local r15Parts = norm(mdl.r15, 1, 0)
defineActor("r15", r15Parts, r15Parts)
for _, name in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
	local row = spec.Helpers[name]
	defineActor(name, scaled(mdl[name], 1, minY(mdl[name])), scaled(mdl[name], row.scale, minY(mdl[name])))
end
for _, name in ipairs({ "treadmill", "rebirth_altar", "manhwa_stall" }) do
	local row = spec.Props[name]
	defineActor(name, scaled(mdl[name], 1, minY(mdl[name])), scaled(mdl[name], row.scale, minY(mdl[name])))
end
defineActor("bench", scaled(BENCH, 1, 0), scaled(BENCH, zs, 0))
for _, name in ipairs({ "upgrade_board", "lamp_post" }) do
	local p = scaled(mdl[name], 1, 0)
	defineActor(name, p, p)
end
local zoneSignParts = norm(ZONE_SIGN, 1, 0)
local crateParts = norm(CRATE_STACK, 1, 0)
defineActor("zone_sign", zoneSignParts, zoneSignParts)
defineActor("market_crate_stack", crateParts, crateParts)
local benchFolder = { "MapAdditions", "SectionsV78", "SafeZone", "Benches" }
local binsFolder = { "MapAdditions", "SectionsV78", "SafeZone", "Bins" }
local sbBefore, sbAfter = staticPair(benchFolder, "Bench2_", spec.StaticProps.benches, "maxZ")
defineActor("safe_bench", sbBefore, sbAfter)
local snBefore, snAfter = staticPair(binsFolder, "Bin1_", spec.StaticProps.bins, "center")
defineActor("safe_bin", snBefore, snAfter)

-- ===== Scene layouts (Roblox x, z offsets in studs; y is ground) =====
local function actor(actorName: string, x: number, z: number)
	local def = actorParts[actorName]
	return { actor = actorName, x = x, z = z, before = def.before, after = def.after }
end

local families: { any } = {}

-- Helper stand: stall centre at origin, helpers on the real GUIDE_SPOTS, R15 dummy beside the stall.
table.insert(families, {
	name = "helper_stand",
	before = {
		actor("manhwa_stall", 0, 0),
		actor("helper_intern", -2.9, -2.6),
		actor("helper_editor", 0, -2.8),
		actor("helper_producer", 2.9, -2.6),
		actor("r15", 6.4, 0.8),
	},
	after = {
		actor("manhwa_stall", 0, 0),
		actor("helper_intern", -3.3, -4.16),
		actor("helper_editor", 0, -4.48),
		actor("helper_producer", 3.3, -4.16),
		actor("r15", 6.4, 0.8),
	},
})
table.insert(families, {
	name = "treadmill",
	before = { actor("treadmill", 0, 0), actor("r15", 4.9, -0.4) },
	after = { actor("treadmill", 0, 0), actor("r15", 4.9, -0.4) },
})
table.insert(families, {
	name = "rebirth_altar",
	before = { actor("rebirth_altar", 0, 0), actor("r15", 7.0, -0.6) },
	after = { actor("rebirth_altar", 0, 0), actor("r15", 7.0, -0.6) },
})
table.insert(families, {
	name = "manhwa_stall",
	before = { actor("manhwa_stall", 0, 0), actor("r15", 6.0, -1.0) },
	after = { actor("manhwa_stall", 0, 0), actor("r15", 6.0, -1.0) },
})
table.insert(families, {
	name = "bench",
	before = { actor("bench", 0, 0), actor("r15", 4.4, -0.3) },
	after = { actor("bench", 0, 0), actor("r15", 4.4, -0.3) },
})
table.insert(families, {
	name = "safe_zone",
	before = { actor("safe_bench", 0, 0), actor("safe_bin", 4.6, -0.4), actor("r15", 8.0, -0.6) },
	after = { actor("safe_bench", 0, 0), actor("safe_bin", 4.6, -0.4), actor("r15", 8.0, -0.6) },
})
table.insert(families, {
	name = "kept_lineup",
	single = true,
	after = {
		actor("upgrade_board", -9.6, 0),
		actor("lamp_post", -4.6, 0),
		actor("zone_sign", 0.6, 0),
		actor("market_crate_stack", 4.8, 0),
		actor("r15", 8.6, -0.3),
	},
})

local report: any = { r15 = r15Parts, families = families }
fs.writeFile(OUT, serde.encode("json", report, true))

for _, fam in ipairs(families) do
	for _, frame in ipairs({ "before", "after" }) do
		local list = fam[frame]
		if list then
			local txt = {}
			for _, a in ipairs(list) do
				local b = bounds(a[frame])
				table.insert(txt, string.format("%s %.3f x %.3f x %.3f", a.actor, b[1], b[2], b[3]))
			end
			print(string.format("%-14s %-6s  %s", fam.name, frame, table.concat(txt, " | ")))
		end
	end
end
print("wrote " .. OUT)
