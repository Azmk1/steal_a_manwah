-- vfxv81_tests.luau: tests for the VFX V81 stage 1, stage 2 and stage 3 effects.
-- Run from devtools/:  lune run vfxv81/vfxv81_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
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

-- ===== Load the 12 effect modules, the catalog and the player =====

local EFFECT_IDS = {
	"hatch_burst_v81",
	"hatch_land_ring_v81",
	"rare_flare_v81",
	"rare_sheen_v81",
	"guardian_wake_smoke_v81",
	"guardian_wake_ring_v81",
	"guardian_catch_snatch_v81",
	"dash_whip_v81",
	"sale_coin_spray_v81",
	"rebirth_pillar_v81",
	"rebirth_ring_v81",
	"station_train_spark_v81",
}

local EffectsById = {}
local EffectFiles = {}
for _, id in ipairs(EFFECT_IDS) do
	local file = "vfxv81/effects/" .. id .. ".luau"
	EffectFiles[id] = file
	EffectsById[id] = loadModule(file, sandbox({}))
end

local Catalog = loadModule("vfxv81/VfxV81Catalog.luau", sandbox({
	script = {
		Parent = {
			effects = {
				FindFirstChild = function(_, name)
					return name
				end,
				WaitForChild = function(_, name)
					return name
				end,
			},
		},
	},
	require = function(name)
		return EffectsById[name]
	end,
}))

local delays = {}
local fakeTask = {
	delay = function(seconds, fn)
		table.insert(delays, { seconds = seconds, fn = fn })
	end,
}

local Player = loadModule("vfxv81/VfxV81Player.luau", sandbox({
	Instance = roblox.Instance,
	CFrame = roblox.CFrame,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	Color3 = roblox.Color3,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	Enum = roblox.Enum,
	task = fakeTask,
	script = { Parent = { VfxV81Catalog = Catalog } },
	require = function(m)
		return m
	end,
}))

-- ===== Small test harness =====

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

local function near(actual, expected, tol, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.5f +/- %.5f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end

local function finite(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function runDelays()
	local list = table.clone(delays)
	table.clear(delays)
	for _, d in ipairs(list) do
		d.fn()
	end
	return #list
end

local function makeFakePlayer(slow)
	local listeners = {}
	local p = { slow = slow == true }
	function p:GetAttribute(name)
		if name == "SlowMode" then
			return self.slow
		end
		return nil
	end
	function p:GetAttributeChangedSignal(_name)
		return {
			Connect = function(_, fn)
				table.insert(listeners, fn)
				return { Disconnect = function() end }
			end,
		}
	end
	function p:SetSlow(value)
		self.slow = value
		for _, fn in ipairs(listeners) do
			fn()
		end
	end
	return p
end

local function newFolder()
	return roblox.Instance.new("Folder")
end

local function countParts(folder)
	local n = 0
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function childrenOfClass(inst, className)
	local out = {}
	for _, child in ipairs(inst:GetChildren()) do
		if child:IsA(className) then
			table.insert(out, child)
		end
	end
	return out
end

local function countClassDeep(inst, className)
	local n = 0
	for _, child in ipairs(inst:GetChildren()) do
		if child:IsA(className) then
			n += 1
		end
		n += countClassDeep(child, className)
	end
	return n
end

-- ===== Repo asset id maps (every texture id must exist in one of them) =====

local function readJson(path)
	return serde.decode("json", fs.readFile(path))
end

local textureSources = {}
local function addSource(name, idString)
	if type(idString) == "string" then
		textureSources[idString] = name
	end
end

do
	local vfxkit = readJson("../vfxkit/asset_ids.json")
	for key, rec in pairs(vfxkit.textures) do
		addSource("vfxkit:" .. key, rec.rbxassetid)
	end
	local hatch = readJson("../hatch/asset_ids.json")
	for key, rec in pairs(hatch.assets) do
		addSource("hatch:" .. key, rec.rbxAssetId)
	end
	local devvfx = readJson("vfx/asset_ids.json")
	for key, rec in pairs(devvfx) do
		addSource("devvfx:" .. key, rec.rbxassetid)
	end
	local terrain = readJson("../terrain_v78/textures/asset_ids.json")
	for key, rec in pairs(terrain.textures) do
		addSource("terrain:" .. key, rec.rbxassetid)
	end
end

local vfxkitIds = readJson("../vfxkit/asset_ids.json")

local ALLOWED_SHAPES = { Sphere = true, Box = true, Cylinder = true, Disc = true }
local ALLOWED_SHAPE_STYLES = { Volume = true, Surface = true }
local ALLOWED_SHAPE_IN_OUT = { Outward = true, Inward = true }
local ALLOWED_ORIENTATIONS = { FacingCamera = true, VelocityParallel = true, VelocityPerpendicular = true }
local ALLOWED_DIRECTIONS = { Top = true, Bottom = true, Left = true, Right = true, Front = true, Back = true }
local RARITIES = { "Rare", "Epic", "Legendary", "Mythic" }

-- ===== 1. Catalog data =====

test("catalog order: 12 effects, 4 in stage 1, 4 in stage 2, 4 in stage 3", function()
	local effects = Catalog.list()
	eq(#effects, 12, "effect count")
	eq(#Catalog.Order, 12, "order count")
	for i, id in ipairs(EFFECT_IDS) do
		eq(Catalog.Order[i], id, "order " .. i)
		eq(effects[i].id, id, "list " .. i)
	end
	for i = 1, 4 do
		eq(effects[i].stage, 1, "stage 1 at " .. i)
	end
	for i = 5, 8 do
		eq(effects[i].stage, 2, "stage 2 at " .. i)
	end
	for i = 9, 12 do
		eq(effects[i].stage, 3, "stage 3 at " .. i)
	end
end)

test("catalog ids unique and each id matches its module file name", function()
	local seen = {}
	for _, id in ipairs(Catalog.Order) do
		check(not seen[id], "duplicate id " .. id)
		seen[id] = true
		eq(EffectsById[id].id, id, "module id for " .. id)
	end
	for id in pairs(EffectsById) do
		check(seen[id], "module not in catalog: " .. id)
	end
end)

test("catalog metadata: version 0.0.0, 60 particle cap, 1 part cap, Slow Mode disables all", function()
	eq(Catalog.VersionLabel, "0.0.0", "version label")
	eq(Catalog.MaxParticlesPerEffect, 60, "particle cap")
	eq(Catalog.MaxPartsPerEffect, 1, "part cap")
	eq(Catalog.SlowModeDisablesAll, true, "slow mode flag")
	eq(#Catalog.BuiltStages, 3, "built stage count")
	eq(Catalog.BuiltStages[1], 1, "built stage 1")
	eq(Catalog.BuiltStages[2], 2, "built stage 2")
	eq(Catalog.BuiltStages[3], 3, "built stage 3")
	for stage = 1, 3 do
		check(type(Catalog.StageNames[stage]) == "string" and #Catalog.StageNames[stage] > 0, "stage name " .. stage)
	end
	eq(#Catalog.listStage(1), 4, "stage 1 list")
	eq(#Catalog.listStage(2), 4, "stage 2 list")
	eq(#Catalog.listStage(3), 4, "stage 3 list")
end)

test("every effect has the required fields with the right types", function()
	for _, effect in ipairs(Catalog.list()) do
		eq(type(effect.id), "string", effect.id .. " id")
		eq(type(effect.stage), "number", effect.id .. " stage")
		eq(type(effect.trigger), "string", effect.id .. " trigger")
		eq(type(effect.kind), "string", effect.id .. " kind")
		eq(type(effect.texture), "string", effect.id .. " texture")
		eq(type(effect.assetId), "string", effect.id .. " assetId")
		eq(type(effect.particleCount), "number", effect.id .. " particleCount")
		eq(type(effect.lifetime), "table", effect.id .. " lifetime")
		eq(type(effect.duration), "number", effect.id .. " duration")
		eq(type(effect.slowMode), "boolean", effect.id .. " slowMode")
		eq(type(effect.color), "table", effect.id .. " color")
		check(#effect.id > 0 and #effect.trigger > 0, effect.id .. " empty id or trigger")
		check(effect.kind == "ParticleEmitter" or effect.kind == "Beam", effect.id .. " kind")
		check(string.find(effect.assetId, "^rbxassetid://%d+$") ~= nil, effect.id .. " assetId format")
	end
end)

-- ===== 2. Particle caps and lifetimes =====

test("particle cap: every effect uses 60 particles or fewer", function()
	for _, effect in ipairs(Catalog.list()) do
		check(effect.particleCount <= 60, effect.id .. " over 60 particles: " .. effect.particleCount)
		check(effect.particleCount <= Catalog.MaxParticlesPerEffect, effect.id .. " over catalog cap")
		check(effect.particleCount >= 0, effect.id .. " negative particle count")
		eq(effect.particleCount, math.floor(effect.particleCount), effect.id .. " whole particles")
	end
end)

test("particle counts per kind: emitters emit 1..60, beams emit 0", function()
	for _, effect in ipairs(Catalog.list()) do
		if effect.kind == "ParticleEmitter" then
			check(effect.particleCount >= 1 and effect.particleCount <= 60, effect.id .. " emitter count")
		else
			eq(effect.particleCount, 0, effect.id .. " beam particle count")
		end
	end
end)

test("one emitter OR one beam per effect, matching its kind", function()
	for _, effect in ipairs(Catalog.list()) do
		if effect.kind == "ParticleEmitter" then
			check(type(effect.emitter) == "table", effect.id .. " needs emitter")
			eq(effect.beam, nil, effect.id .. " emitter effect must not have a beam")
		else
			check(type(effect.beam) == "table", effect.id .. " needs beam")
			eq(effect.emitter, nil, effect.id .. " beam effect must not have an emitter")
		end
	end
end)

test("lifetime: positive, ordered, short, and covered by the host duration", function()
	for _, effect in ipairs(Catalog.list()) do
		local life = effect.lifetime
		check(finite(life.min) and finite(life.max), effect.id .. " finite lifetime")
		check(life.min > 0, effect.id .. " lifetime.min > 0")
		check(life.max >= life.min, effect.id .. " lifetime.max >= min")
		check(life.max <= 1.5, effect.id .. " lifetime.max <= 1.5 s")
		check(finite(effect.duration), effect.id .. " finite duration")
		check(effect.duration >= life.max, effect.id .. " duration covers lifetime")
		check(effect.duration <= 2.0, effect.id .. " duration <= 2.0 s")
	end
end)

test("Slow Mode: every effect opts in to being disabled", function()
	for _, effect in ipairs(Catalog.list()) do
		eq(effect.slowMode, false, effect.id .. " slowMode flag (false = on in normal play)")
	end
	eq(Catalog.SlowModeDisablesAll, true, "catalog SlowModeDisablesAll")
end)

-- ===== 3. Textures =====

test("every texture id exists in a repo asset_ids map and matches its key", function()
	for _, effect in ipairs(Catalog.list()) do
		local source = textureSources[effect.assetId]
		check(source ~= nil, effect.id .. " texture id not found in repo asset maps: " .. effect.assetId)
	end
end)

test("every texture is a vfxkit Approved texture with a PNG file in the repo", function()
	for _, effect in ipairs(Catalog.list()) do
		local rec = vfxkitIds.textures[effect.texture]
		check(rec ~= nil, effect.id .. " texture key not in vfxkit: " .. effect.texture)
		eq("rbxassetid://" .. tostring(rec.assetId), effect.assetId, effect.id .. " assetId matches vfxkit")
		eq(rec.moderationState, "Approved", effect.id .. " texture moderation")
		eq(rec.state, "Active", effect.id .. " texture state")
		check(fs.isFile("../" .. rec.file), effect.id .. " texture PNG missing: " .. rec.file)
	end
end)

-- ===== 4. Emitter and beam settings =====

local function checkNumberSequence(steps, label, requireEndAtOne, maxValue)
	local upper = maxValue or 1
	check(type(steps) == "table" and #steps >= 2, label .. " needs at least 2 keypoints")
	eq(steps[1].t, 0, label .. " first keypoint at 0")
	eq(steps[#steps].t, 1, label .. " last keypoint at 1")
	for i, step in ipairs(steps) do
		check(finite(step.t) and finite(step.v), label .. " finite keypoint " .. i)
		check(step.v >= 0 and step.v <= upper, label .. " value in range at " .. i)
		if i > 1 then
			check(step.t > steps[i - 1].t, label .. " keypoint times increase at " .. i)
		end
	end
	if requireEndAtOne then
		eq(steps[#steps].v, 1, label .. " ends fully transparent")
	end
end

local function checkColorSteps(steps, label)
	check(type(steps) == "table" and #steps >= 1, label .. " needs colour keypoints")
	eq(steps[1].t, 0, label .. " first colour at 0")
	eq(steps[#steps].t, 1, label .. " last colour at 1")
	for i, step in ipairs(steps) do
		check(finite(step.t) and step.t >= 0 and step.t <= 1, label .. " colour t at " .. i)
		check(type(step.rgb) == "table" and #step.rgb == 3, label .. " rgb at " .. i)
		for c = 1, 3 do
			local v = step.rgb[c]
			check(finite(v) and v >= 0 and v <= 255 and v == math.floor(v), label .. " rgb channel at " .. i)
		end
		if i > 1 then
			check(step.t > steps[i - 1].t, label .. " colour times increase at " .. i)
		end
	end
end

test("particle emitter settings are valid in the type, enum and range checks", function()
	for _, effect in ipairs(Catalog.list()) do
		if effect.kind == "ParticleEmitter" then
			local e = effect.emitter
			check(e ~= nil, effect.id .. " emitter")
			check(ALLOWED_SHAPES[e.shape], effect.id .. " shape " .. tostring(e.shape))
			check(ALLOWED_SHAPE_STYLES[e.shapeStyle], effect.id .. " shapeStyle " .. tostring(e.shapeStyle))
			check(ALLOWED_SHAPE_IN_OUT[e.shapeInOut], effect.id .. " shapeInOut " .. tostring(e.shapeInOut))
			check(ALLOWED_ORIENTATIONS[e.orientation], effect.id .. " orientation " .. tostring(e.orientation))
			if e.emissionDirection ~= nil then
				check(ALLOWED_DIRECTIONS[e.emissionDirection], effect.id .. " emissionDirection")
			end
			check(finite(e.speed.min) and finite(e.speed.max), effect.id .. " speed finite")
			check(e.speed.min >= 0 and e.speed.max >= e.speed.min and e.speed.max <= 60, effect.id .. " speed range")
			check(e.spreadAngle.x >= 0 and e.spreadAngle.x <= 180, effect.id .. " spread x")
			check(e.spreadAngle.y >= 0 and e.spreadAngle.y <= 180, effect.id .. " spread y")
			check(finite(e.drag) and e.drag >= 0 and e.drag <= 10, effect.id .. " drag")
			check(finite(e.acceleration.x) and finite(e.acceleration.y) and finite(e.acceleration.z), effect.id .. " acceleration")
			check(e.lightEmission >= 0 and e.lightEmission <= 1, effect.id .. " lightEmission")
			check(e.lightInfluence >= 0 and e.lightInfluence <= 1, effect.id .. " lightInfluence")
			check(e.rotation.min <= e.rotation.max, effect.id .. " rotation range")
			check(e.rotSpeed.min <= e.rotSpeed.max, effect.id .. " rotSpeed range")
			check(finite(e.zOffset), effect.id .. " zOffset")
			checkNumberSequence(e.size, effect.id .. " size", false, 10)
			checkNumberSequence(e.transparency, effect.id .. " transparency", true)
			check(e.size[#e.size].v <= 0.25, effect.id .. " size shrinks small")
			for _, kp in ipairs(e.size) do
				check(kp.v < 10, effect.id .. " size keypoint in studs")
			end
			check(e.transparency[1].v < 0.5, effect.id .. " starts visible")
		end
	end
end)

test("beam settings are valid: two attachments, width, speed, segments, face camera", function()
	for _, effect in ipairs(Catalog.list()) do
		if effect.kind == "Beam" then
			local b = effect.beam
			check(b ~= nil, effect.id .. " beam")
			local dx = b.attachment1.x - b.attachment0.x
			local dy = b.attachment1.y - b.attachment0.y
			local dz = b.attachment1.z - b.attachment0.z
			local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
			check(dist > 0.5, effect.id .. " attachment distance > 0.5")
			check(b.width0 > 0 and b.width1 > 0, effect.id .. " width > 0")
			check(finite(b.textureSpeed), effect.id .. " textureSpeed")
			check(b.textureLength > 0, effect.id .. " textureLength > 0")
			check(b.segments >= 1 and b.segments == math.floor(b.segments), effect.id .. " segments")
			eq(type(b.faceCamera), "boolean", effect.id .. " faceCamera type")
			checkNumberSequence(b.transparency, effect.id .. " beam transparency", false)
		end
	end
end)

test("colour keypoints are valid for every effect, and rare effects have 4 rarity colours", function()
	for _, effect in ipairs(Catalog.list()) do
		checkColorSteps(effect.color, effect.id .. " color")
		if effect.trigger == "rare_hatch" or effect.trigger == "rare_reveal" then
			check(type(effect.rarityColors) == "table", effect.id .. " needs rarityColors")
			for _, rarity in ipairs(RARITIES) do
				checkColorSteps(effect.rarityColors[rarity], effect.id .. " " .. rarity)
			end
		end
	end
	-- The default colour of each rare effect differs from its Rare colour (the default is not a stub).
	check(
		EffectsById.rare_flare_v81.rarityColors.Rare[2].rgb[2] ~= EffectsById.rare_flare_v81.color[2].rgb[2]
			or EffectsById.rare_flare_v81.rarityColors.Rare[2].rgb[3] ~= EffectsById.rare_flare_v81.color[2].rgb[3],
		"rare_flare_v81 default colour must not equal the Rare colour"
	)
end)

test("stage 1 triggers: 2x hatch_complete, rare_hatch, rare_reveal", function()
	local counts = {}
	for _, effect in ipairs(Catalog.listStage(1)) do
		counts[effect.trigger] = (counts[effect.trigger] or 0) + 1
	end
	eq(counts.hatch_complete, 2, "hatch_complete effects")
	eq(counts.rare_hatch, 1, "rare_hatch effects")
	eq(counts.rare_reveal, 1, "rare_reveal effects")
end)

test("stage 2 triggers: 2x guardian_wake, guardian_catch, dash", function()
	local counts = {}
	for _, effect in ipairs(Catalog.listStage(2)) do
		counts[effect.trigger] = (counts[effect.trigger] or 0) + 1
	end
	eq(counts.guardian_wake, 2, "guardian_wake effects")
	eq(counts.guardian_catch, 1, "guardian_catch effects")
	eq(counts.dash, 1, "dash effects")
end)

test("stage 3 triggers: unit_sale, 2x rebirth, treadmill_train", function()
	local counts = {}
	for _, effect in ipairs(Catalog.listStage(3)) do
		counts[effect.trigger] = (counts[effect.trigger] or 0) + 1
	end
	eq(counts.unit_sale, 1, "unit_sale effects")
	eq(counts.rebirth, 2, "rebirth effects")
	eq(counts.treadmill_train, 1, "treadmill_train effects")
end)

test("stage 3 budget: 18 + 0 + 0 + 9 = 27 particles, train burst 0.25 s, pillar 1.2 s", function()
	local sale = Catalog.get("sale_coin_spray_v81")
	local pillar = Catalog.get("rebirth_pillar_v81")
	local ring = Catalog.get("rebirth_ring_v81")
	local train = Catalog.get("station_train_spark_v81")
	eq(sale.particleCount, 18, "sale particles")
	eq(pillar.particleCount, 0, "pillar particles")
	eq(ring.particleCount, 0, "ring particles")
	eq(train.particleCount, 9, "train particles")
	check(train.particleCount >= 8 and train.particleCount <= 10, "train particles in the 8..10 band")
	near(train.duration, 0.25, 0.0001, "train host duration")
	near(train.lifetime.max, 0.25, 0.0001, "train lifetime max")
	near(pillar.duration, 1.2, 0.0001, "pillar host duration")
	check(pillar.texture == "gate_flash", "pillar uses gate_flash")
	near(ring.beam.width0, 18, 0.0001, "ring width")
	eq(ring.beam.faceCamera, false, "ring is flat")
	eq(pillar.beam.faceCamera, true, "pillar faces camera")
	local total = 0
	for _, effect in ipairs(Catalog.listStage(3)) do
		total += effect.particleCount
	end
	eq(total, 27, "stage 3 particle total")
end)

test("catalog helpers: get, particleCount, colorSteps with rarity and fallback", function()
	eq(Catalog.get("hatch_burst_v81").particleCount, 28, "get hatch_burst_v81")
	eq(Catalog.get("missing_v81"), nil, "unknown effect is nil")
	eq(Catalog.particleCount("rare_flare_v81"), 36, "particleCount helper")
	eq(Catalog.particleCount("missing_v81"), 0, "particleCount unknown is 0")
	local flare = Catalog.get("rare_flare_v81")
	local rare = Catalog.colorSteps(flare, "Rare")
	eq(rare[2].rgb[2], 144, "Rare colour green channel")
	local mythic = Catalog.colorSteps(flare, "Mythic")
	eq(mythic[2].rgb[1], 255, "Mythic colour red channel")
	local unknown = Catalog.colorSteps(flare, "Common")
	eq(unknown, flare.color, "Common falls back to default colour")
	eq(Catalog.colorSteps(flare, nil), flare.color, "nil rarity falls back to default colour")
end)

-- ===== 5. Runtime player: Slow Mode, parts, emitters =====

test("Slow Mode ON: play() refuses every effect and adds nothing", function()
	local folder = newFolder()
	local slowPlayer = makeFakePlayer(true)
	local controller = Player.new(folder, slowPlayer)
	for _, id in ipairs(EFFECT_IDS) do
		eq(controller.play(id, roblox.Vector3.new(0, 5, 0)), false, "slow play " .. id)
	end
	eq(#folder:GetChildren(), 0, "no children under slow mode")
	eq(controller.activeCount(), 0, "no live effects under slow mode")
	eq(controller.lastPlay, nil, "no play record under slow mode")
	controller.destroy()
end)

test("Slow Mode ON while play is live stops every effect at once", function()
	local folder = newFolder()
	local player = makeFakePlayer(false)
	local controller = Player.new(folder, player)
	check(controller.play("hatch_burst_v81", roblox.Vector3.new(0, 5, 0)), "first play works")
	check(controller.play("dash_whip_v81", roblox.Vector3.new(0, 5, 0)), "second play works")
	eq(controller.activeCount(), 2, "two live effects")
	player:SetSlow(true)
	eq(controller.activeCount(), 0, "slow mode stops live effects")
	eq(countParts(folder), 0, "host parts removed when slow mode turns on")
	eq(controller.play("hatch_burst_v81", roblox.Vector3.new(0, 5, 0)), false, "slow mode refuses new play")
	player:SetSlow(false)
	check(controller.play("hatch_burst_v81", roblox.Vector3.new(0, 5, 0)), "play works again after slow mode off")
	eq(controller.activeCount(), 1, "one live effect after slow off")
	controller.destroy()
	eq(countParts(folder), 0, "destroy clears parts")
end)

test("every effect adds at most 1 part and exactly 1 emitter or beam", function()
	for _, id in ipairs(EFFECT_IDS) do
		table.clear(delays)
		local folder = newFolder()
		local controller = Player.new(folder, makeFakePlayer(false))
		local effect = Catalog.get(id)
		check(controller.play(id, roblox.Vector3.new(0, 5, 0)), "play " .. id)
		local parts = countParts(folder)
		check(parts <= 1, id .. " added " .. parts .. " parts (max 1)")
		eq(parts, 1, id .. " should add exactly 1 host part")
		if effect.kind == "ParticleEmitter" then
			eq(countClassDeep(folder, "ParticleEmitter"), 1, id .. " emitter count")
			eq(countClassDeep(folder, "Beam"), 0, id .. " no beam")
		else
			eq(countClassDeep(folder, "Beam"), 1, id .. " beam count")
			eq(countClassDeep(folder, "Attachment"), 2, id .. " beam attachments")
			eq(countClassDeep(folder, "ParticleEmitter"), 0, id .. " no emitter")
		end
		controller.destroy()
	end
end)

test("emitted particle count equals particleCount and never exceeds 60", function()
	for _, id in ipairs(EFFECT_IDS) do
		table.clear(delays)
		local folder = newFolder()
		local controller = Player.new(folder, makeFakePlayer(false))
		local effect = Catalog.get(id)
		check(controller.play(id, roblox.Vector3.new(0, 5, 0)), "play " .. id)
		local record = controller.lastPlay
		eq(record.effectId, id, id .. " lastPlay id")
		eq(record.kind, effect.kind, id .. " lastPlay kind")
		eq(record.particles, effect.particleCount, id .. " emitted particles")
		check(record.particles <= 60, id .. " emitted more than 60 particles")
		if effect.kind == "ParticleEmitter" then
			check(record.particles >= 1, id .. " emits at least 1 particle")
		else
			eq(record.particles, 0, id .. " beam emits no particles")
		end
		controller.destroy()
	end
end)

test("one emitter per effect at a time: a second play while live is refused", function()
	for _, id in ipairs(EFFECT_IDS) do
		table.clear(delays)
		local folder = newFolder()
		local controller = Player.new(folder, makeFakePlayer(false))
		check(controller.play(id, roblox.Vector3.new(0, 5, 0)), "first play " .. id)
		eq(controller.play(id, roblox.Vector3.new(2, 5, 0)), false, "second play refused " .. id)
		eq(countParts(folder), 1, id .. " still 1 part")
		local effect = Catalog.get(id)
		if effect.kind == "ParticleEmitter" then
			eq(countClassDeep(folder, "ParticleEmitter"), 1, id .. " still 1 emitter")
		else
			eq(countClassDeep(folder, "Beam"), 1, id .. " still 1 beam")
		end
		controller.destroy()
	end
end)

test("cleanup after the effect duration removes the host and allows a new play", function()
	table.clear(delays)
	local folder = newFolder()
	local controller = Player.new(folder, makeFakePlayer(false))
	check(controller.play("guardian_catch_snatch_v81", roblox.Vector3.new(0, 5, 0)), "first play")
	eq(#delays, 1, "one cleanup delay")
	near(delays[1].seconds, Catalog.get("guardian_catch_snatch_v81").duration, 0.0001, "delay equals duration")
	runDelays()
	eq(countParts(folder), 0, "host destroyed after delay")
	eq(controller.activeCount(), 0, "no live effects after delay")
	check(controller.play("guardian_catch_snatch_v81", roblox.Vector3.new(0, 5, 0)), "can play again after cleanup")
	eq(countParts(folder), 1, "new host part")
	controller.destroy()
end)

test("unknown effect id and bad position are refused without adding parts", function()
	table.clear(delays)
	local folder = newFolder()
	local controller = Player.new(folder, makeFakePlayer(false))
	eq(controller.play("no_such_effect", roblox.Vector3.new(0, 5, 0)), false, "unknown id refused")
	eq(controller.play("hatch_burst_v81", "not a vector"), false, "bad position refused")
	eq(controller.play("hatch_burst_v81", nil), false, "nil position refused")
	eq(#folder:GetChildren(), 0, "nothing added")
	controller.destroy()
end)

test("host part flags: anchored, invisible, no collide, touch, query or shadow", function()
	for _, id in ipairs(EFFECT_IDS) do
		table.clear(delays)
		local folder = newFolder()
		local controller = Player.new(folder, makeFakePlayer(false))
		check(controller.play(id, roblox.Vector3.new(0, 5, 0)), "play " .. id)
		local host = countParts(folder) == 1 and childrenOfClass(folder, "BasePart")[1]
		check(host ~= nil, id .. " host part")
		eq(host.Anchored, true, id .. " anchored")
		eq(host.CanCollide, false, id .. " no collide")
		eq(host.CanTouch, false, id .. " no touch")
		eq(host.CanQuery, false, id .. " no query")
		eq(host.CastShadow, false, id .. " no shadow")
		eq(host.Transparency, 1, id .. " invisible")
		eq(host.Name, "VfxV81_" .. id, id .. " host name")
		eq(host.Parent, folder, id .. " host parent")
		near(host.CFrame.Position.Y, 5, 0.001, id .. " host at play position")
		controller.destroy()
	end
end)

test("rare effect colour follows the rarity, unknown falls back, explicit colour overrides", function()
	table.clear(delays)
	local folder = newFolder()
	local controller = Player.new(folder, makeFakePlayer(false))
	check(controller.play("rare_flare_v81", roblox.Vector3.new(0, 5, 0), { rarity = "Rare" }), "play rare")
	local emitter = childrenOfClass(childrenOfClass(folder, "BasePart")[1], "ParticleEmitter")[1]
	check(emitter ~= nil, "emitter")
	near(emitter.Color.Keypoints[2].Value.G, 144 / 255, 0.01, "Rare colour G channel")
	controller.destroy()

	folder = newFolder()
	controller = Player.new(folder, makeFakePlayer(false))
	check(controller.play("rare_flare_v81", roblox.Vector3.new(0, 5, 0), { rarity = "Common" }), "play common")
	emitter = childrenOfClass(childrenOfClass(folder, "BasePart")[1], "ParticleEmitter")[1]
	near(emitter.Color.Keypoints[2].Value.R, 168 / 255, 0.01, "default colour R channel")
	controller.destroy()

	folder = newFolder()
	controller = Player.new(folder, makeFakePlayer(false))
	check(
		controller.play("rare_flare_v81", roblox.Vector3.new(0, 5, 0), { rarity = "Mythic", color = { 10, 200, 30 } }), "play override")
	emitter = childrenOfClass(childrenOfClass(folder, "BasePart")[1], "ParticleEmitter")[1]
	eq(#emitter.Color.Keypoints, 2, "override has 2 flat-colour keypoints")
	near(emitter.Color.Keypoints[1].Value.G, 200 / 255, 0.01, "override G channel")
	near(emitter.Color.Keypoints[2].Value.G, 200 / 255, 0.01, "override G channel at end")
	controller.destroy()
end)

test("emitter instance settings: off by default, rate 0, texture, lifetime, shape, sequences", function()
	for _, effect in ipairs(Catalog.list()) do
		if effect.kind == "ParticleEmitter" then
			table.clear(delays)
			local folder = newFolder()
			local controller = Player.new(folder, makeFakePlayer(false))
			check(controller.play(effect.id, roblox.Vector3.new(0, 5, 0)), "play " .. effect.id)
			local host = childrenOfClass(folder, "BasePart")[1]
			local emitter = childrenOfClass(host, "ParticleEmitter")[1]
			check(emitter ~= nil, effect.id .. " emitter")
			eq(emitter.Name, effect.id, effect.id .. " emitter name")
			eq(emitter.Texture, effect.assetId, effect.id .. " texture")
			eq(emitter.Enabled, false, effect.id .. " Enabled false (one-shot Emit only)")
			eq(emitter.Rate, 0, effect.id .. " Rate 0")
			near(emitter.Lifetime.Min, effect.lifetime.min, 0.001, effect.id .. " Lifetime.Min")
			near(emitter.Lifetime.Max, effect.lifetime.max, 0.001, effect.id .. " Lifetime.Max")
			eq(emitter.Color.Keypoints and #emitter.Color.Keypoints, #Catalog.colorSteps(effect, nil), effect.id .. " colour keypoints")
			eq(emitter.Transparency.Keypoints and #emitter.Transparency.Keypoints, #effect.emitter.transparency, effect.id .. " transparency keypoints")
			eq(emitter.Size.Keypoints and #emitter.Size.Keypoints, #effect.emitter.size, effect.id .. " size keypoints")
			eq(emitter.Orientation.Name, effect.emitter.orientation, effect.id .. " orientation")
			eq(emitter.Shape.Name, effect.emitter.shape, effect.id .. " shape")
			controller.destroy()
		end
	end
end)

test("beam instance settings: two attachments, widths, texture, camera and ring layout", function()
	for _, effect in ipairs(Catalog.list()) do
		if effect.kind == "Beam" then
			table.clear(delays)
			local folder = newFolder()
			local controller = Player.new(folder, makeFakePlayer(false))
			check(controller.play(effect.id, roblox.Vector3.new(0, 5, 0)), "play " .. effect.id)
			local host = childrenOfClass(folder, "BasePart")[1]
			local beam = childrenOfClass(host, "Beam")[1]
			check(beam ~= nil, effect.id .. " beam")
			eq(beam.Texture, effect.assetId, effect.id .. " texture")
			near(beam.Width0, effect.beam.width0, 0.001, effect.id .. " Width0")
			near(beam.Width1, effect.beam.width1, 0.001, effect.id .. " Width1")
			eq(beam.FaceCamera, effect.beam.faceCamera, effect.id .. " FaceCamera")
			eq(beam.Name, effect.id, effect.id .. " beam name")
			check(beam.Attachment0 ~= nil and beam.Attachment1 ~= nil, effect.id .. " attachments set")
			local a0 = childrenOfClass(host, "Attachment")[1]
			check(a0 ~= nil and a0.Position ~= nil, effect.id .. " attachment positions")
			controller.destroy()
		end
	end
	-- Ground rings lie flat (FaceCamera false); the card sweep faces the camera.
	eq(EffectsById.hatch_land_ring_v81.beam.faceCamera, false, "hatch ring flat")
	eq(EffectsById.guardian_wake_ring_v81.beam.faceCamera, false, "guardian ring flat")
	eq(EffectsById.rare_sheen_v81.beam.faceCamera, true, "card sheen faces camera")
	eq(EffectsById.rebirth_ring_v81.beam.faceCamera, false, "rebirth ring flat")
	eq(EffectsById.rebirth_pillar_v81.beam.faceCamera, true, "rebirth pillar faces camera")
end)

test("cframe option sets the host CFrame (for a dash facing direction)", function()
	table.clear(delays)
	local folder = newFolder()
	local controller = Player.new(folder, makeFakePlayer(false))
	local cf = roblox.CFrame.new(roblox.Vector3.new(4, 5, 6))
	check(controller.play("dash_whip_v81", roblox.Vector3.new(0, 0, 0), { cframe = cf }), "play with cframe")
	local host = childrenOfClass(folder, "BasePart")[1]
	near(host.CFrame.Position.X, 4, 0.001, "cframe X")
	near(host.CFrame.Position.Z, 6, 0.001, "cframe Z")
	controller.destroy()
end)

test("opts.parent overrides the default container", function()
	table.clear(delays)
	local folder = newFolder()
	local other = newFolder()
	local controller = Player.new(folder, makeFakePlayer(false))
	check(controller.play("dash_whip_v81", roblox.Vector3.new(0, 0, 0), { parent = other }), "play into other folder")
	eq(countParts(folder), 0, "default folder empty")
	eq(countParts(other), 1, "opts.parent got the host")
	controller.destroy()
end)

-- ===== 6. Source checks and previews =====

test("source checks: Slow Mode gate, task.delay cleanup, no per-frame loop, no 'any'", function()
	local playerSrc = fs.readFile("vfxv81/VfxV81Player.luau")
	local catalogSrc = fs.readFile("vfxv81/VfxV81Catalog.luau")
	check(string.find(playerSrc, "SlowMode", 1, true) ~= nil, "player checks SlowMode")
	check(string.find(playerSrc, "task%.delay") ~= nil, "player uses task.delay")
	check(string.find(playerSrc, "RenderStepped", 1, true) == nil, "no RenderStepped loop")
	check(string.find(playerSrc, "Heartbeat", 1, true) == nil, "no Heartbeat loop")
	check(string.find(playerSrc, "while true") == nil, "no while true loop")
	check(string.find(playerSrc, ":: any") == nil, "no any cast in player")
	check(string.find(playerSrc, ": any") == nil and string.find(playerSrc, "<any>") == nil, "no any type in player")
	check(string.find(playerSrc, "Emit(effect.particleCount)", 1, true) ~= nil, "emits the effect particle count")
	check(string.find(catalogSrc, "Instance.new", 1, true) == nil, "catalog is pure data (no Instance.new)")
	check(string.find(catalogSrc, ":: any") == nil, "no any cast in catalog")
	for _, file in pairs(EffectFiles) do
		local src = fs.readFile(file)
		check(string.find(src, "Instance.new", 1, true) == nil, file .. " is pure data")
	end
	eq(fs.readFile("vfxv81/VfxV81Player.luau"):sub(1, 9), "--!strict", "player starts with --!strict")
	eq(fs.readFile("vfxv81/VfxV81Catalog.luau"):sub(1, 9), "--!strict", "catalog starts with --!strict")
end)

test("previews: 12 contact sheets and 12 peak stills exist in promo/vfx_v81", function()
	for _, id in ipairs(EFFECT_IDS) do
		check(fs.isFile("../promo/vfx_v81/" .. id .. "_contact.png"), id .. " contact sheet missing")
		check(fs.isFile("../promo/vfx_v81/" .. id .. "_peak.png"), id .. " peak still missing")
	end
end)

test("docs/VFX_V81.md names every built effect and all three stages", function()
	local doc = fs.readFile("../docs/VFX_V81.md")
	for _, id in ipairs(EFFECT_IDS) do
		check(string.find(doc, id, 1, true) ~= nil, "doc missing effect " .. id)
	end
	check(string.find(doc, "Stage 1", 1, true) ~= nil, "doc missing Stage 1")
	check(string.find(doc, "Stage 2", 1, true) ~= nil, "doc missing Stage 2")
	check(string.find(doc, "Stage 3", 1, true) ~= nil, "doc missing Stage 3")
	check(string.find(doc, "sale_coin_spray_v81", 1, true) ~= nil, "doc missing stage 3 sale effect")
	check(string.find(doc, "rebirth_pillar_v81", 1, true) ~= nil, "doc missing stage 3 rebirth effect")
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  - " .. f)
	end
	process.exit(1)
end
