-- vfx_catalog_tests.luau: schema, budget and low-quality tests for VfxCatalog.
-- Loads ServerStorage/VfxCatalog.lua in a sandbox (like animation_tests.luau) and
-- cross-checks vfxkit/asset_ids.json and the PNG headers in vfxkit/textures/.
-- Run from devtools/:  lune run tests/vfx_catalog_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BASE = getfenv(0)

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

-- The module must load with no Roblox globals at all: the sandbox exposes only Lune/Luau basics.
local VfxCatalog = loadModule("../ServerStorage/VfxCatalog.lua", sandbox({}))

local passed, failed = 0, 0
local failures = {}

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(cond, label)
	if not cond then
		error(label, 2)
	end
end

local function near(actual, expected, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > 1e-9 * math.max(1, math.abs(expected)) then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function isInteger(value)
	return type(value) == "number" and value == math.floor(value) and value > -math.huge and value < math.huge
end

local function isPowerOfTwo(value)
	if not isInteger(value) or value <= 0 then
		return false
	end
	while value > 1 do
		if value % 2 ~= 0 then
			return false
		end
		value //= 2
	end
	return true
end

local function deepEqual(a, b)
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for key, value in pairs(a) do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function keysOf(tbl)
	local out = {}
	for key in pairs(tbl) do
		table.insert(out, tostring(key))
	end
	table.sort(out)
	return out
end

local EXPECTED = {
	"hatch_burst_2",
	"card_shine",
	"coin_pop",
	"gate_flash",
	"shadow_smoke",
	"spark_trail",
	"zone_mote_warm",
	"zone_mote_cool",
	"ripple_ring",
}

local SIZES = {
	hatch_burst_2 = { 512, 512 },
	card_shine = { 256, 256 },
	coin_pop = { 128, 128 },
	gate_flash = { 256, 512 },
	shadow_smoke = { 256, 256 },
	spark_trail = { 64, 64 },
	zone_mote_warm = { 32, 32 },
	zone_mote_cool = { 32, 32 },
	ripple_ring = { 512, 512 },
}

local KINDS = {
	hatch_burst_2 = "ParticleEmitter",
	card_shine = "Beam",
	coin_pop = "ParticleEmitter",
	gate_flash = "Beam",
	shadow_smoke = "ParticleEmitter",
	spark_trail = "ParticleEmitter",
	zone_mote_warm = "ParticleEmitter",
	zone_mote_cool = "ParticleEmitter",
	ripple_ring = "Beam",
}

local MAX_BYTES = 200 * 1024

local COMMON_KEYS = {
	rate = true,
	lifetime = true,
	size = true,
	transparency = true,
	color = true,
	lightEmission = true,
	lightInfluence = true,
	easing = true,
}

local EMITTER_KEYS = {
	speed = true,
	spreadAngle = true,
	rotation = true,
	rotSpeed = true,
	drag = true,
	acceleration = true,
	orientation = true,
	shape = true,
	zOffset = true,
}

local BEAM_KEYS = {
	textureSpeed = true,
	textureLength = true,
	textureMode = true,
	segments = true,
	faceCamera = true,
}

local EASING_STYLES = {
	Linear = true,
	Sine = true,
	Quad = true,
	Cubic = true,
	Quart = true,
	Back = true,
}

local EASING_DIRECTIONS = { ["In"] = true, Out = true, InOut = true }
local ORIENTATIONS = { FacingCamera = true, VelocityParallel = true, VelocityPerpendicular = true }
local SHAPES = { Box = true, Sphere = true }
local TEXTURE_MODES = { Wrap = true, Clamp = true }

local function allowedKeysFor(kind)
	local allowed = {}
	for key in pairs(COMMON_KEYS) do
		allowed[key] = true
	end
	local extra = if kind == "Beam" then BEAM_KEYS elseif kind == "ParticleEmitter" then EMITTER_KEYS else {}
	for key in pairs(extra) do
		allowed[key] = true
	end
	return allowed
end

local function checkKeypoints(list, label, valueCheck)
	check(type(list) == "table", label .. " must be a keypoint list")
	check(#list >= 2, label .. " needs at least 2 keypoints")
	eq(list[1].time, 0, label .. " first keypoint time")
	eq(list[#list].time, 1, label .. " last keypoint time")
	for index, kp in ipairs(list) do
		check(type(kp.time) == "number" and kp.time >= 0 and kp.time <= 1, label .. "[" .. index .. "] time in 0..1")
		if index > 1 then
			check(kp.time > list[index - 1].time, label .. " times must increase")
		end
		valueCheck(kp, label .. "[" .. index .. "]")
	end
end

local function checkRangePair(range, label, minAllowed)
	check(type(range) == "table", label .. " must be a table")
	check(type(range.min) == "number" and type(range.max) == "number", label .. " needs numeric min and max")
	check(range.min >= minAllowed, label .. ".min must be >= " .. tostring(minAllowed))
	check(range.min <= range.max, label .. ".min must be <= max")
end

local function checkPropertySet(kind, props, label)
	check(type(props) == "table", label .. " must be a table")
	local allowed = allowedKeysFor(kind)
	check(kind == "Beam" or kind == "ParticleEmitter", label .. ": unknown kind " .. tostring(kind))
	for key in pairs(props) do
		check(allowed[key] == true, label .. ": unexpected property " .. tostring(key) .. " for kind " .. kind)
	end
	for key in pairs(allowed) do
		check(props[key] ~= nil, label .. ": missing property " .. tostring(key))
	end

	check(type(props.rate) == "number" and props.rate > 0, label .. ".rate must be > 0")
	checkRangePair(props.lifetime, label .. ".lifetime", 1e-6)
	check(props.lifetime.min > 0, label .. ".lifetime.min must be > 0")

	checkKeypoints(props.size, label .. ".size", function(kp, kpLabel)
		check(type(kp.value) == "number" and kp.value > 0, kpLabel .. ".value must be > 0")
	end)
	checkKeypoints(props.transparency, label .. ".transparency", function(kp, kpLabel)
		check(type(kp.value) == "number" and kp.value >= 0 and kp.value <= 1, kpLabel .. ".value in 0..1")
	end)
	checkKeypoints(props.color, label .. ".color", function(kp, kpLabel)
		check(type(kp.color) == "string", kpLabel .. ".color must be a hex string")
		check(string.match(kp.color, "^#%x%x%x%x%x%x$") ~= nil, kpLabel .. ".color must look like #rrggbb")
	end)

	check(
		type(props.lightEmission) == "number" and props.lightEmission >= 0 and props.lightEmission <= 1,
		label .. ".lightEmission in 0..1"
	)
	check(
		type(props.lightInfluence) == "number" and props.lightInfluence >= 0 and props.lightInfluence <= 1,
		label .. ".lightInfluence in 0..1"
	)
	check(type(props.easing) == "table", label .. ".easing must be a table")
	check(EASING_STYLES[props.easing.style] == true, label .. ".easing.style invalid: " .. tostring(props.easing.style))
	check(
		EASING_DIRECTIONS[props.easing.direction] == true,
		label .. ".easing.direction invalid: " .. tostring(props.easing.direction)
	)

	if kind == "ParticleEmitter" then
		checkRangePair(props.speed, label .. ".speed", 0)
		check(type(props.spreadAngle) == "table", label .. ".spreadAngle must be a table")
		for _, axis in ipairs({ "x", "y" }) do
			local value = props.spreadAngle[axis]
			check(
				type(value) == "number" and value >= 0 and value <= 180,
				label .. ".spreadAngle." .. axis .. " in 0..180"
			)
		end
		checkRangePair(props.rotation, label .. ".rotation", -360)
		checkRangePair(props.rotSpeed, label .. ".rotSpeed", -720)
		check(type(props.drag) == "number" and props.drag >= 0, label .. ".drag must be >= 0")
		check(type(props.acceleration) == "table", label .. ".acceleration must be a table")
		for _, axis in ipairs({ "x", "y", "z" }) do
			check(type(props.acceleration[axis]) == "number", label .. ".acceleration." .. axis .. " must be a number")
		end
		check(ORIENTATIONS[props.orientation] == true, label .. ".orientation invalid: " .. tostring(props.orientation))
		check(SHAPES[props.shape] == true, label .. ".shape invalid: " .. tostring(props.shape))
		check(type(props.zOffset) == "number", label .. ".zOffset must be a number")
	end
	if kind == "Beam" then
		check(type(props.textureSpeed) == "number" and props.textureSpeed >= 0, label .. ".textureSpeed must be >= 0")
		check(type(props.textureLength) == "number" and props.textureLength > 0, label .. ".textureLength must be > 0")
		check(
			TEXTURE_MODES[props.textureMode] == true,
			label .. ".textureMode invalid: " .. tostring(props.textureMode)
		)
		check(isInteger(props.segments) and props.segments >= 1, label .. ".segments must be an integer >= 1")
		check(type(props.faceCamera) == "boolean", label .. ".faceCamera must be a boolean")
	end
end

-- ===== 1. Schema =====
test("order lists the nine textures and Effects has exactly those keys", function()
	eq(#VfxCatalog.Order, #EXPECTED, "Order length")
	local seen = {}
	for index, name in ipairs(EXPECTED) do
		eq(VfxCatalog.Order[index], name, "Order[" .. index .. "]")
		seen[name] = true
	end
	local count = 0
	for name in pairs(VfxCatalog.Effects) do
		count += 1
		check(seen[name] == true, "unexpected effect " .. tostring(name))
	end
	eq(count, #EXPECTED, "Effects key count")
	local copy = VfxCatalog.names()
	eq(#copy, #EXPECTED, "names() length")
	table.remove(copy)
	eq(#VfxCatalog.Order, #EXPECTED, "names() returns a copy")
end)

test("texture ids, asset strings, files and lookup helpers are well formed", function()
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		check(type(effect) == "table", name .. ": missing effect")
		eq(effect.name, name, name .. ".name")
		check(isInteger(effect.id) and effect.id >= 1e10, name .. ".id must be a numeric asset id")
		eq(effect.assetId, "rbxassetid://" .. tostring(effect.id), name .. ".assetId")
		eq(effect.file, "vfxkit/textures/" .. name .. ".png", name .. ".file")
		check(type(effect.where) == "string" and #effect.where > 20, name .. ".where must describe where it plays")
		eq(VfxCatalog.assetId(name), effect.assetId, name .. " assetId()")
		eq(VfxCatalog.numericId(name), effect.id, name .. " numericId()")
		eq(VfxCatalog.get("no_such_effect"), nil, "unknown get()")
		eq(VfxCatalog.assetId("no_such_effect"), nil, "unknown assetId()")
	end
end)

test("each effect uses the intended kind with a complete valid property set", function()
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		eq(effect.kind, KINDS[name], name .. ".kind")
		checkPropertySet(effect.kind, effect.properties, name .. ".properties")
	end
end)

test("catalog is pure data: no Roblox globals were needed to load it", function()
	eq(type(VfxCatalog.Effects), "table", "Effects table")
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		eq(type(effect.properties), "table", name .. ".properties")
		eq(type(effect.lowQuality), "table", name .. ".lowQuality")
	end
end)

-- ===== 2. Budgets =====
test("every effect has an integer budget between 1 and 8", function()
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		check(isInteger(effect.budget), name .. ".budget must be an integer")
		check(effect.budget >= 1, name .. ".budget must be >= 1")
		check(effect.budget <= 8, name .. ".budget must be <= 8 (phone cap)")
	end
end)

test("budget total can exceed the 12-effect low-quality limit", function()
	local total = 0
	for _, name in ipairs(EXPECTED) do
		total += VfxCatalog.get(name).budget
	end
	eq(VfxCatalog.LowQualityAliveLimit, 12, "LowQualityAliveLimit")
	check(total > VfxCatalog.LowQualityAliveLimit, "sum of budgets must be > 12, got " .. tostring(total))
	eq(total, 24, "budget total")
end)

test("worst-case particle load with every budget slot full stays phone-cheap", function()
	local fullTotal, lowTotal = 0, 0
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		local full = VfxCatalog.particleRate(name, false)
		local low = VfxCatalog.particleRate(name, true)
		fullTotal += effect.budget * full
		lowTotal += effect.budget * low
		if effect.kind == "Beam" then
			eq(full, 0, name .. " beam full particle rate")
			eq(low, 0, name .. " beam low particle rate")
		else
			near(low, full * 0.5, name .. " low particle rate is half")
		end
	end
	eq(VfxCatalog.particleRate("no_such_effect", false), 0, "unknown particleRate")
	eq(fullTotal, 356, "full budgeted particles per second")
	eq(lowTotal, 178, "low budgeted particles per second")
	check(fullTotal <= 400, "full budgeted particle rate must stay <= 400/s")
	check(lowTotal <= 200, "low budgeted particle rate must stay <= 200/s")
end)

-- ===== 3. Low-quality halving =====
test("lowQuality has the same keys as properties for every effect", function()
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		eq(
			table.concat(keysOf(effect.lowQuality), ","),
			table.concat(keysOf(effect.properties), ","),
			name .. " lowQuality keys"
		)
	end
end)

test("lowQuality halves rate and both lifetime bounds", function()
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		local full, low = effect.properties, effect.lowQuality
		near(low.rate, full.rate * 0.5, name .. " low rate")
		near(low.lifetime.min, full.lifetime.min * 0.5, name .. " low lifetime.min")
		near(low.lifetime.max, full.lifetime.max * 0.5, name .. " low lifetime.max")
	end
end)

test("lowQuality keeps every other property equal and independent", function()
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		local full, low = effect.properties, effect.lowQuality
		for key, value in pairs(full) do
			if key ~= "rate" and key ~= "lifetime" then
				check(deepEqual(low[key], value), name .. ".lowQuality." .. key .. " must equal the full value")
				if type(value) == "table" then
					check(low[key] ~= value, name .. ".lowQuality." .. key .. " must not share the full table")
				end
			end
		end
		check(low.lifetime ~= full.lifetime, name .. ".lowQuality.lifetime must be its own table")
		checkPropertySet(effect.kind, low, name .. ".lowQuality")
	end
end)

test("propertiesFor picks the right set and shouldUseLowQuality follows the rule", function()
	local full = VfxCatalog.propertiesFor("spark_trail", false)
	local low = VfxCatalog.propertiesFor("spark_trail", true)
	check(full == VfxCatalog.get("spark_trail").properties, "propertiesFor(false)")
	check(low == VfxCatalog.get("spark_trail").lowQuality, "propertiesFor(true)")
	check(VfxCatalog.propertiesFor("spark_trail") == full, "propertiesFor default is full")
	eq(VfxCatalog.propertiesFor("no_such_effect", true), nil, "unknown propertiesFor")

	eq(VfxCatalog.LowQualityAliveLimit, 12, "LowQualityAliveLimit")
	eq(VfxCatalog.shouldUseLowQuality(0, false), false, "0 alive, switch off")
	eq(VfxCatalog.shouldUseLowQuality(12, false), false, "12 alive, switch off")
	eq(VfxCatalog.shouldUseLowQuality(13, false), true, "13 alive, switch off")
	eq(VfxCatalog.shouldUseLowQuality(24, false), true, "24 alive, switch off")
	eq(VfxCatalog.shouldUseLowQuality(0, true), true, "0 alive, switch on")
	eq(VfxCatalog.shouldUseLowQuality(12, true), true, "12 alive, switch on")
end)

-- ===== 4. Uploaded ids and PNG files =====
local function loadAssetDoc()
	local raw = fs.readFile("../vfxkit/asset_ids.json")
	return serde.decode("json", raw)
end

local function be32(data, offset)
	return string.byte(data, offset) * 16777216
		+ string.byte(data, offset + 1) * 65536
		+ string.byte(data, offset + 2) * 256
		+ string.byte(data, offset + 3)
end

test("asset_ids.json matches the catalog: nine Image ids, all Approved", function()
	local doc = loadAssetDoc()
	eq(doc.pack, "vfx2", "pack")
	eq(doc.creatorGroupId, "5809182", "creatorGroupId")
	eq(doc.assetType, "Image", "assetType")
	eq(doc.maxBytes, MAX_BYTES, "maxBytes")
	eq(doc.count, #EXPECTED, "count")
	check(type(doc.textures) == "table", "textures table")
	local recorded = 0
	for _ in pairs(doc.textures) do
		recorded += 1
	end
	eq(recorded, #EXPECTED, "textures key count")
	for _, name in ipairs(EXPECTED) do
		local effect = VfxCatalog.get(name)
		local entry = doc.textures[name]
		check(type(entry) == "table", name .. ": missing asset_ids entry")
		eq(tostring(entry.assetId), tostring(effect.id), name .. ": asset id matches catalog")
		eq(entry.rbxassetid, effect.assetId, name .. ": rbxassetid matches catalog")
		eq(entry.file, effect.file, name .. ": file path matches catalog")
		eq(entry.assetType, "Image", name .. ": assetType")
		eq(entry.moderationState, "Approved", name .. ": moderationState must be Approved")
		check(type(entry.bytes) == "number" and entry.bytes < MAX_BYTES, name .. ": bytes under 200 KB")
		eq(entry.width, SIZES[name][1], name .. ": recorded width")
		eq(entry.height, SIZES[name][2], name .. ": recorded height")
	end
	for _, state in ipairs({ "Reviewing", "Rejected", "Moderated" }) do
		eq(doc.moderationCounts and doc.moderationCounts[state] or 0, 0, "moderationCounts." .. state)
	end
end)

test("every texture PNG exists, is RGBA with alpha, power-of-two and under 200 KB", function()
	local doc = loadAssetDoc()
	for _, name in ipairs(EXPECTED) do
		local rel = "../vfxkit/textures/" .. name .. ".png"
		check(fs.isFile(rel), rel .. ": missing")
		local data = fs.readFile(rel)
		local bytes = #data
		check(bytes < MAX_BYTES, rel .. ": " .. tostring(bytes) .. " bytes is not under 200 KB")
		eq(bytes, doc.textures[name].bytes, rel .. ": recorded byte count")
		eq(string.sub(data, 1, 8), "\137PNG\r\n\26\n", rel .. ": PNG signature")
		eq(string.sub(data, 13, 16), "IHDR", rel .. ": first chunk must be IHDR")
		local width = be32(data, 17)
		local height = be32(data, 21)
		local bitDepth = string.byte(data, 25)
		local colorType = string.byte(data, 26)
		eq(width, SIZES[name][1], rel .. ": width")
		eq(height, SIZES[name][2], rel .. ": height")
		eq(bitDepth, 8, rel .. ": bit depth")
		eq(colorType, 6, rel .. ": PNG color type 6 = truecolor with alpha")
		check(isPowerOfTwo(width), rel .. ": width must be power-of-two")
		check(isPowerOfTwo(height), rel .. ": height must be power-of-two")
		check(math.max(width, height) <= 512, rel .. ": must be at most 512 px")
		check(string.find(data, "IDAT", 1, true) ~= nil, rel .. ": missing IDAT chunk")
		check(string.find(data, "IEND", 1, true) ~= nil, rel .. ": missing IEND chunk")
	end
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
